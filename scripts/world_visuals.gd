extends Node3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const WET_FLOOR_SHADER_PATH := "res://shaders/wet_puddle_floor.gdshader"
const HD_DECAL_ROOT := "res://assets/hd/decals/"

var _room_lights: Array[OmniLight3D] = []
var _emergency_lights: Array[OmniLight3D] = []
var _blackout_active: bool = false
var _blackout_time: float = 0.0
var _alarm_player: AudioStreamPlayer
var _ambience_wait: float = 0.0
var _noise_cache: Dictionary = {}
var _pbr_cache: Dictionary = {}
var _wet_floor_material: ShaderMaterial

func _ready() -> void:
	_apply_pbr_materials()
	_build_hospital_props()
	_build_decals_and_posters()
	_build_hd_decals()
	_build_hd_extra_dressing()
	_build_lore_notes()
	_setup_emergency_lights()
	_polish_modular_props()
	_ambience_wait = randf_range(18.0, 35.0)

func _cached_noise(cache_key: String, frequency: float, as_normal: bool, bump: float, ramp_dark: float, ramp_light: float) -> NoiseTexture2D:
	if _noise_cache.has(cache_key):
		return _noise_cache[cache_key] as NoiseTexture2D
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump
	else:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(ramp_dark, ramp_dark, ramp_dark, 1.0))
		gradient.set_color(1, Color(ramp_light, ramp_light, ramp_light, 1.0))
		tex.color_ramp = gradient
	_noise_cache[cache_key] = tex
	return tex


func _make_pbr_mat(tex_path: String, tint: Color, roughness: float, metallic: float, triplanar_scale: float, bump: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)

	if tex_path != "" and ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex:
			mat.albedo_texture = tex

	if bump > 0.0:
		var bump_used := 0.18 if clampf(bump, 0.15, 0.35) < 0.24 else 0.28
		mat.normal_enabled = true
		mat.normal_scale = 1.0
		mat.normal_texture = _cached_noise("bump_%.2f" % bump_used, 0.07, true, bump_used, 0.0, 1.0)
		mat.roughness_texture = _cached_noise("roughness", 0.045, false, 0.0, 0.86, 1.0)
		mat.ao_enabled = true
		mat.ao_texture = _cached_noise("grime", 0.03, false, 0.0, 0.74, 1.0)
		mat.ao_light_affect = 0.28
	return mat

func _apply_pbr_materials() -> void:
	var wall_fallback: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wall_hospital.png", Color(0.82, 0.86, 0.82, 1.0), 0.9, 0.04, 0.36, 0.28)
	var floor_fallback: StandardMaterial3D = _make_pbr_mat("res://assets/textures/floor_tiles.png", Color(0.76, 0.78, 0.78, 1.0), 0.8, 0.06, 0.48, 0.22)
	var tile_fallback: StandardMaterial3D = _make_pbr_mat("res://assets/textures/floor_tiles.png", Color(0.76, 0.78, 0.78, 1.0), 0.8, 0.06, 0.48, 0.22)
	var ceil_mat := _make_pbr_mat("res://assets/textures/ceiling_tiles.png", Color(0.7, 0.72, 0.7, 1.0), 0.94, 0.0, 0.45, 0.2)
	var wood_fallback: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_desk.png", Color(0.85, 0.78, 0.72, 1.0), 0.82, 0.04, 0.8, 0.26)
	var door_mat := _make_pbr_mat("res://assets/textures/metal_door.png", Color(0.85, 0.82, 0.8, 1.0), 0.58, 0.72, 0.55, 0.18)
	var wall_mat: Material = _make_clinical_wall_material(0.0)
	var floor_mat: Material = _make_clinical_floor_material(Color(0.72, 0.74, 0.73, 1.0), 0.35)
	var tile_mat: Material = floor_mat
	var wood_mat: StandardMaterial3D = HDAssetLoader.try_load_hd_material("dark_wood", wood_fallback, Vector3.ONE * 0.8)
	_wet_floor_material = _create_wet_floor_material(floor_fallback.albedo_color)

	var corridor := get_node_or_null("Corridor")
	if corridor:
		for child in corridor.get_children():
			if child is CSGBox3D:
				var n := child.name.to_lower()
				if "floor" in n:
					var floor_box := child as CSGBox3D
					floor_box.material = tile_mat if n == "floorexam" else floor_mat
				elif "ceil" in n:
					child.material = ceil_mat
				else:
					child.material = wall_mat

	var props := get_node_or_null("Props")
	if props:
		for child in props.get_children():
			if child is CSGBox3D:
				child.material = wood_mat

	var doorway := get_node_or_null("Doorway")
	if doorway:
		for child in doorway.get_children():
			if child is CSGBox3D:
				child.material = wall_mat
		var leaf := doorway.get_node_or_null("DoorPivot/DoorLeaf") as CSGBox3D
		if leaf:
			leaf.material = door_mat


func _make_clinical_floor_material(tint: Color, grime: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	if ResourceLoader.exists("res://assets/materials/shaders/hospital_floor_tile.gdshader"):
		material.shader = load("res://assets/materials/shaders/hospital_floor_tile.gdshader") as Shader
		material.set_shader_parameter("base_tint", tint)
		material.set_shader_parameter("grime_amount", grime)
	return material


func _make_clinical_wall_material(floor_y: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	if ResourceLoader.exists("res://assets/materials/shaders/hospital_wall_triplanar.gdshader"):
		material.shader = load("res://assets/materials/shaders/hospital_wall_triplanar.gdshader") as Shader
		material.set_shader_parameter("wall_tint", Color(0.72, 0.74, 0.73, 1.0))
		material.set_shader_parameter("lower_band_tint", Color(0.46, 0.50, 0.51, 1.0))
		material.set_shader_parameter("damp_amount", 0.35)
		material.set_shader_parameter("floor_y", floor_y)
	return material


func _create_wet_floor_material(fallback_color: Color) -> ShaderMaterial:
	if not ResourceLoader.exists(WET_FLOOR_SHADER_PATH):
		return null
	var shader: Shader = ResourceLoader.load(WET_FLOOR_SHADER_PATH) as Shader
	if shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("fallback_color", fallback_color)
	material.set_shader_parameter("puddle_coverage", 0.23)
	material.set_shader_parameter("wet_darkening", 0.28)
	material.set_shader_parameter("ripple_strength", 0.2)
	var texture_folder := "res://assets/hd/textures/concrete_floor/"
	_set_optional_shader_texture(material, "albedo_tex", texture_folder + "albedo")
	_set_optional_shader_texture(material, "normal_tex", texture_folder + "normal_gl")
	_set_optional_shader_texture(material, "roughness_tex", texture_folder + "roughness")
	return material


func _set_optional_shader_texture(material: ShaderMaterial, parameter: StringName, base_path: String) -> void:
	for extension: String in [".png", ".jpg"]:
		var path: String = base_path + extension
		if not ResourceLoader.exists(path):
			continue
		var texture: Texture2D = ResourceLoader.load(path) as Texture2D
		if texture != null:
			material.set_shader_parameter(parameter, texture)
			return


func _build_hd_decals() -> void:
	var decals := Node3D.new()
	decals.name = "HDPuddleDecals"
	add_child(decals)
	var wall_size := Vector3(1.2, 0.5, 0.75)
	var leak_size := Vector3(0.8, 0.35, 1.5)
	var floor_size := Vector3(1.5, 0.35, 1.5)

	_spawn_hd_decal(decals, "sign_ward9.png", Vector3(0.0, 1.72, 1.98), Vector3(-90.0, 0.0, 0.0), wall_size)
	_spawn_hd_decal(decals, "sign_security.png", Vector3(9.25, 2.25, -21.96), Vector3(-90.0, 180.0, 0.0), wall_size)
	_spawn_hd_decal(decals, "sign_exam.png", Vector3(-1.96, 2.18, -19.1), Vector3(-90.0, -90.0, 0.0), wall_size)
	_spawn_hd_decal(decals, "sign_s09_warning.png", Vector3(15.96, 2.2, -12.0), Vector3(-90.0, 90.0, 0.0), wall_size)

	for leak_spot: Vector3 in [
		Vector3(15.96, 1.45, -9.4),
		Vector3(15.96, 1.5, -18.2),
		Vector3(-1.96, 1.45, -10.2),
	]:
		var leak_yaw := 90.0 if leak_spot.x > 0.0 else -90.0
		_spawn_hd_decal(decals, "decal_water_leak.png", leak_spot, Vector3(-90.0, leak_yaw, 0.0), leak_size)

	for grime_spot: Vector3 in [
		Vector3(1.0, 0.12, -6.0),
		Vector3(8.0, 0.12, -10.0),
		Vector3(11.0, 0.12, -19.2),
	]:
		_spawn_hd_decal(decals, "decal_floor_grime.png", grime_spot, Vector3.ZERO, floor_size)

	_spawn_hd_decal(decals, "decal_scratch_marks.png", Vector3(-1.96, 1.2, -13.8), Vector3(-90.0, -90.0, 0.0), Vector3(1.0, 0.35, 0.4))


func _build_hd_extra_dressing() -> void:
	var parent := Node3D.new()
	parent.name = "HDExtraDressing"
	add_child(parent)
	var slots: Array[Dictionary] = [
		{"pos": Vector3(-1.55, 0.0, -5.2), "yaw": 180.0, "max_height": 0.9, "max_footprint": 0.8, "prefer": PackedStringArray(["crate", "box"]), "allow_upscale": true},
		{"pos": Vector3(-1.55, 0.0, -8.8), "yaw": 180.0, "max_height": 1.0, "max_footprint": 0.9, "prefer": PackedStringArray(["cabinet", "shelf"]), "allow_upscale": false},
		{"pos": Vector3(-1.55, 0.0, -16.0), "yaw": 180.0, "max_height": 0.7, "max_footprint": 0.7, "prefer": PackedStringArray(["bucket", "crate"]), "allow_upscale": true},
		{"pos": Vector3(1.55, 0.0, -3.8), "yaw": 0.0, "max_height": 0.8, "max_footprint": 0.8, "prefer": PackedStringArray(["barrel", "bucket"]), "allow_upscale": true},
		{"pos": Vector3(1.55, 0.0, -15.9), "yaw": 0.0, "max_height": 1.0, "max_footprint": 0.9, "prefer": PackedStringArray(["locker", "cabinet"]), "allow_upscale": false},
		{"pos": Vector3(10.2, 0.0, -18.9), "yaw": 90.0, "max_height": 0.7, "max_footprint": 0.7, "prefer": PackedStringArray(["pipe", "crate"]), "allow_upscale": true},
		{"pos": Vector3(1.1, 0.0, -11.1), "yaw": 270.0, "max_height": 0.8, "max_footprint": 0.8, "prefer": PackedStringArray(["crate", "box"]), "allow_upscale": true},
	]
	HDExtraDressing.populate_slots(parent, slots, 13, false)


func _spawn_hd_decal(parent: Node3D, filename: String, pos: Vector3, rot_deg: Vector3, decal_size: Vector3) -> void:
	var path: String = HD_DECAL_ROOT + filename
	if not ResourceLoader.exists(path):
		return
	var texture: Texture2D = ResourceLoader.load(path) as Texture2D
	if texture == null:
		return
	var decal := Decal.new()
	decal.name = filename.get_basename().capitalize()
	decal.texture_albedo = texture
	decal.size = decal_size
	decal.cull_mask = 1
	decal.position = pos
	decal.rotation_degrees = rot_deg
	parent.add_child(decal)

func _build_hospital_props() -> void:
	var deco := Node3D.new()
	deco.name = "HospitalDeco"
	add_child(deco)

	# 1. Overhead rusted pipes
	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.18, 0.14, 0.12, 1.0)
	pipe_mat.metallic = 0.72
	pipe_mat.roughness = 0.52
	_add_pipe(deco, Vector3(-1.75, 2.95, -10.0), 22.0, Vector3(90.0, 0.0, 0.0), pipe_mat)
	_add_pipe(deco, Vector3(-1.55, 2.95, -10.0), 22.0, Vector3(90.0, 0.0, 0.0), pipe_mat)
	_add_pipe(deco, Vector3(7.0, 2.95, -21.65), 16.0, Vector3(0.0, 0.0, 90.0), pipe_mat)

	# Phase 9D packed scenes replace the old bed, IV stand, and CCTV monitors.
	# Keeping these builders would stack a second bed, stand, and monitor set.

	# Eerie static radio on the south table.
	_build_static_radio(deco, Vector3(4.5, 0.86, -11.55))

	# Faint security-room wash. Monitor emission in security_console.tscn carries the CCTV glow.
	_add_room_light(deco, Vector3(7.5, 2.85, -24.8), Color(0.32, 0.55, 0.62, 1.0), 0.28, 7.0)
	_build_phase7_horror_props(deco)

func _build_static_radio(parent: Node3D, pos: Vector3) -> void:
	var radio := Node3D.new()
	radio.position = pos
	parent.add_child(radio)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.11, 0.1, 1.0)
	mat.roughness = 0.7
	_add_box(radio, Vector3.ZERO, Vector3(0.32, 0.16, 0.14), mat)

	var dial := StandardMaterial3D.new()
	dial.albedo_color = Color(0.85, 0.55, 0.15, 1.0)
	dial.emission_enabled = true
	dial.emission = Color(0.85, 0.5, 0.1, 1.0)
	dial.emission_energy_multiplier = 1.6
	_add_box(radio, Vector3(0.0, 0.01, 0.072), Vector3(0.22, 0.04, 0.01), dial)

	var sfx := AudioStreamPlayer3D.new()
	var st := HorrorSFX.load_audio_by_name("radio_static")
	sfx.stream = st if st else HorrorSFX.create_radio_static_sound()
	sfx.volume_db = -14.0
	sfx.max_distance = 11.0
	if AudioServer.get_bus_index("Ambience") != -1:
		sfx.bus = "Ambience"
	radio.add_child(sfx)
	sfx.play()

func _setup_emergency_lights() -> void:
	var holder := Node3D.new()
	holder.name = "EmergencyLights"
	add_child(holder)

	for p in [Vector3(0.0, 2.9, -12.0), Vector3(7.0, 2.9, -20.0), Vector3(14.0, 2.9, -14.0), Vector3(7.0, 2.9, -10.0)]:
		var el := OmniLight3D.new()
		el.position = p
		el.light_color = Color(1.0, 0.08, 0.06, 1.0)
		el.light_energy = 0.0
		el.omni_range = 10.5
		el.visible = false
		holder.add_child(el)
		_emergency_lights.append(el)

func is_blackout_active() -> bool:
	return _blackout_active


func trigger_final_blackout() -> void:
	if _blackout_active:
		return
	_blackout_active = true
	_blackout_time = 0.0

	# Shut down normal lights
	for n in ["FlickerLight", "SouthDimLight", "ExamFlickerLight"]:
		var l := get_node_or_null(n)
		if l:
			if l.has_method("blow_out"):
				l.call("blow_out")
			elif l is Light3D:
				l.visible = false
	for rl in _room_lights:
		if is_instance_valid(rl):
			rl.visible = false

	# Power down boom + distant emergency siren
	var pd := AudioStreamPlayer.new()
	pd.stream = HorrorSFX.create_power_down_sound()
	pd.volume_db = 2.0
	add_child(pd)
	pd.finished.connect(pd.queue_free)
	pd.play()

	_alarm_player = AudioStreamPlayer.new()
	_alarm_player.stream = HorrorSFX.create_alarm_siren_sound()
	_alarm_player.volume_db = -14.0
	add_child(_alarm_player)
	_alarm_player.play()

	for el in _emergency_lights:
		el.visible = true

func _process(delta: float) -> void:
	_ambience_wait -= delta
	if _ambience_wait <= 0.0:
		_ambience_wait = randf_range(18.0, 35.0)
		_play_distant_ambience()
	if not _blackout_active:
		return
	_blackout_time += delta
	var pulse := 0.25 + 1.45 * (0.5 + 0.5 * sin(_blackout_time * 5.2))
	for el in _emergency_lights:
		el.light_energy = pulse

func _play_distant_ambience() -> void:
	var spots: Array[Vector3] = [
		Vector3(-1.2, 1.5, -9.0),
		Vector3(14.0, 1.5, -13.0),
		Vector3(-5.0, 1.4, -18.4),
		Vector3(7.4, 1.6, -23.5),
		Vector3(3.2, 1.3, -8.2),
	]
	var spot: Vector3 = spots[randi() % spots.size()]
	HorrorSFX.play_distant_horror(self, spot, randi() % 3)

func _add_pipe(parent: Node3D, pos: Vector3, length: float, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.055
	cyl.bottom_radius = 0.055
	cyl.height = length
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)

func _add_room_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	parent.add_child(l)
	_room_lights.append(l)

func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

func _build_decals_and_posters() -> void:
	var decals := Node3D.new()
	decals.name = "HorrorDecals"
	add_child(decals)

	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(-1.97, 1.72, -1.6), Vector3(0.0, 90.0, 0.0), Vector2(0.72, 0.92), false)
	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(1.97, 1.72, -14.8), Vector3(0.0, -90.0, 0.0), Vector2(0.72, 0.92), false)
	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(7.5, 1.75, -27.17), Vector3(0.0, 0.0, 0.0), Vector2(0.85, 1.08), false)

	_add_decal(decals, "res://assets/textures/wall_blood_msg.png", Vector3(7.0, 1.68, -12.02), Vector3(0.0, 0.0, 0.0), Vector2(2.6, 1.25), true)
	_add_decal(decals, "res://assets/textures/wall_blood_msg.png", Vector3(-7.97, 1.7, -17.5), Vector3(0.0, 90.0, 0.0), Vector2(2.2, 1.05), true)

	_add_decal(decals, "res://assets/textures/blood_floor.png", Vector3(0.1, 0.015, -15.2), Vector3(-90.0, 0.0, 0.0), Vector2(1.9, 1.9), true)
	_add_decal(decals, "res://assets/textures/blood_floor.png", Vector3(-5.5, 0.015, -17.6), Vector3(-90.0, 35.0, 0.0), Vector2(1.7, 1.7), true)
	_add_decal(decals, "res://assets/textures/blood_floor.png", Vector3(13.8, 0.015, -14.5), Vector3(-90.0, 80.0, 0.0), Vector2(1.6, 1.6), true)

func _add_decal(parent: Node3D, tex_path: String, pos: Vector3, rot_deg: Vector3, sz: Vector2, transparent: bool) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = sz
	mi.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.35 if transparent else 0.78
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)


func _build_phase7_horror_props(parent: Node3D) -> void:
	_build_abandoned_wheelchair(parent, Vector3(-7.08, 0.0, -17.65))
	_build_rusted_medical_cart(parent, Vector3(-3.15, 0.0, -17.95))
	_build_quarantine_cage(parent, Vector3(9.55, 0.0, -25.2))
	_build_emergency_exit_sign(parent, Vector3(7.5, 2.62, -21.98))


func _build_abandoned_wheelchair(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "AbandonedWheelchair"
	root.position = pos
	root.rotation_degrees.y = -13.0
	parent.add_child(root)

	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.16, 0.18, 0.18, 1.0)
	frame.metallic = 0.78
	frame.roughness = 0.42

	var seat_mat := StandardMaterial3D.new()
	seat_mat.albedo_color = Color(0.12, 0.105, 0.09, 1.0)
	seat_mat.roughness = 0.96

	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.025, 0.028, 0.03, 1.0)
	rubber.roughness = 0.98

	_add_box(root, Vector3(0.0, 0.68, -0.015), Vector3(0.62, 0.09, 0.62), seat_mat)
	_add_box(root, Vector3(0.0, 1.08, -0.285), Vector3(0.62, 0.78, 0.09), seat_mat)
	_add_box(root, Vector3(-0.34, 0.98, -0.005), Vector3(0.09, 0.07, 0.62), frame)
	_add_box(root, Vector3(0.34, 0.98, -0.005), Vector3(0.09, 0.07, 0.62), frame)

	for side in [-1.0, 1.0]:
		_p7_add_rod(root, Vector3(side * 0.30, 0.68, -0.24), Vector3(side * 0.30, 1.48, -0.30), 0.025, frame)
		_p7_add_rod(root, Vector3(side * 0.30, 1.48, -0.30), Vector3(side * 0.30, 1.58, -0.30), 0.03, frame)
		_p7_add_rod(root, Vector3(side * 0.30, 0.68, 0.22), Vector3(side * 0.30, 0.14, 0.35), 0.024, frame)
		_p7_add_rod(root, Vector3(side * 0.30, 0.68, -0.22), Vector3(side * 0.42, 0.43, 0.0), 0.024, frame)
		_p7_add_wheel(root, Vector3(side * 0.43, 0.43, 0.0), 0.335, rubber)
		_p7_add_wheel(root, Vector3(side * 0.27, 0.14, 0.39), 0.105, rubber)

	_add_box(root, Vector3(0.0, 0.12, 0.47), Vector3(0.48, 0.055, 0.22), frame)
	_p7_add_rod(root, Vector3(-0.27, 0.17, 0.38), Vector3(0.27, 0.17, 0.38), 0.018, frame)


func _build_rusted_medical_cart(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "RustedMedicalCart"
	root.position = pos
	root.rotation_degrees.y = 8.0
	parent.add_child(root)

	var dark_metal := StandardMaterial3D.new()
	dark_metal.albedo_color = Color(0.105, 0.12, 0.12, 1.0)
	dark_metal.metallic = 0.82
	dark_metal.roughness = 0.52

	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.34, 0.12, 0.055, 1.0)
	rust.metallic = 0.58
	rust.roughness = 0.88

	var tray_mat := StandardMaterial3D.new()
	tray_mat.albedo_color = Color(0.38, 0.39, 0.36, 1.0)
	tray_mat.metallic = 0.62
	tray_mat.roughness = 0.7

	_add_box(root, Vector3(0.0, 0.86, 0.0), Vector3(0.82, 0.075, 0.58), tray_mat)
	_add_box(root, Vector3(0.0, 0.38, 0.0), Vector3(0.82, 0.065, 0.58), tray_mat)
	for x in [-0.35, 0.35]:
		for z in [-0.23, 0.23]:
			_p7_add_rod(root, Vector3(x, 0.35, z), Vector3(x, 1.02, z), 0.028, dark_metal)

	_add_box(root, Vector3(0.0, 0.93, -0.27), Vector3(0.82, 0.12, 0.035), dark_metal)
	_add_box(root, Vector3(-0.39, 0.93, 0.0), Vector3(0.035, 0.12, 0.55), dark_metal)
	_add_box(root, Vector3(0.39, 0.93, 0.0), Vector3(0.035, 0.12, 0.55), dark_metal)
	_p7_add_rod(root, Vector3(-0.31, 1.0, -0.25), Vector3(-0.31, 1.18, -0.25), 0.025, dark_metal)
	_p7_add_rod(root, Vector3(0.31, 1.0, -0.25), Vector3(0.31, 1.18, -0.25), 0.025, dark_metal)
	_p7_add_rod(root, Vector3(-0.31, 1.18, -0.25), Vector3(0.31, 1.18, -0.25), 0.025, dark_metal)

	for x in [-0.32, 0.32]:
		for z in [-0.22, 0.22]:
			var caster := MeshInstance3D.new()
			var caster_mesh := TorusMesh.new()
			caster_mesh.inner_radius = 0.065
			caster_mesh.outer_radius = 0.115
			caster_mesh.rings = 18
			caster_mesh.ring_segments = 8
			caster.mesh = caster_mesh
			caster.material_override = rust
			caster.position = Vector3(x, 0.13, z)
			caster.rotation.z = PI / 2.0
			root.add_child(caster)
			_p7_add_rod(root, Vector3(x, 0.19, z), Vector3(x, 0.28, z), 0.022, dark_metal)


func _build_quarantine_cage(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "QuarantineCage"
	root.position = pos
	root.rotation_degrees.y = -4.0
	parent.add_child(root)

	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.19, 0.2, 0.19, 1.0)
	frame.metallic = 0.78
	frame.roughness = 0.64

	var bars := StandardMaterial3D.new()
	bars.albedo_color = Color(0.29, 0.16, 0.105, 1.0)
	bars.metallic = 0.68
	bars.roughness = 0.84

	_add_box(root, Vector3(0.0, 0.08, 0.0), Vector3(1.15, 0.14, 0.92), frame)
	_add_box(root, Vector3(0.0, 1.98, 0.0), Vector3(1.15, 0.12, 0.92), frame)

	for x in [-0.54, 0.54]:
		for z in [-0.42, 0.42]:
			_p7_add_rod(root, Vector3(x, 0.13, z), Vector3(x, 1.98, z), 0.035, frame)

	for x in [-0.36, -0.12, 0.12, 0.36]:
		_p7_add_rod(root, Vector3(x, 0.15, -0.42), Vector3(x, 1.95, -0.42), 0.018, bars)
		_p7_add_rod(root, Vector3(x, 0.15, 0.42), Vector3(x, 1.95, 0.42), 0.018, bars)

	for z in [-0.2, 0.0, 0.2]:
		_p7_add_rod(root, Vector3(-0.54, 0.15, z), Vector3(-0.54, 1.95, z), 0.018, bars)
		_p7_add_rod(root, Vector3(0.54, 0.15, z), Vector3(0.54, 1.95, z), 0.018, bars)
	_add_box(root, Vector3(0.0, 1.12, -0.47), Vector3(0.22, 0.055, 0.045), frame)


func _build_emergency_exit_sign(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.name = "EmergencyExitSign"
	root.position = pos
	parent.add_child(root)

	var casing := StandardMaterial3D.new()
	casing.albedo_color = Color(0.035, 0.055, 0.045, 1.0)
	casing.metallic = 0.32
	casing.roughness = 0.55

	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.04, 0.32, 0.12, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.08, 1.0, 0.32, 1.0)
	glow.emission_energy_multiplier = 2.4
	glow.roughness = 0.38

	_add_box(root, Vector3.ZERO, Vector3(1.05, 0.32, 0.085), casing)
	_add_box(root, Vector3(0.0, 0.0, -0.048), Vector3(0.91, 0.22, 0.018), glow)

	var label := Label3D.new()
	label.name = "ExitLabel"
	label.text = "EXIT"
	label.font_size = 48
	label.pixel_size = 0.004
	label.modulate = Color(0.72, 1.0, 0.8, 1.0)
	label.outline_size = 5
	label.position = Vector3(0.0, 0.0, -0.062)
	label.rotation.y = PI
	root.add_child(label)


func _p7_add_wheel(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> void:
	var wheel := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.80
	torus.outer_radius = radius
	torus.rings = 24
	torus.ring_segments = 8
	wheel.mesh = torus
	wheel.material_override = mat
	wheel.position = pos
	wheel.rotation.z = PI / 2.0
	parent.add_child(wheel)


func _p7_add_rod(parent: Node3D, start: Vector3, finish: Vector3, radius: float, mat: Material) -> void:
	var axis := finish - start
	var length := axis.length()
	if length < 0.001:
		return

	var rod := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	rod.mesh = cylinder
	rod.material_override = mat
	rod.position = (start + finish) * 0.5
	rod.quaternion = Quaternion(Vector3.UP, axis / length)
	parent.add_child(rod)


func _polish_modular_props() -> void:
	var props := get_node_or_null("HospitalProps")
	if props != null:
		_polish_branch(props)
	var cabinet := get_node_or_null("Interactables/LockerSecurity")
	if cabinet != null:
		_polish_branch(cabinet)


func _polish_branch(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var source := mesh_instance.material_override as StandardMaterial3D
		if source != null:
			mesh_instance.material_override = _shared_surface_material(source)
	for child: Node in node.get_children():
		_polish_branch(child)


func _shared_surface_material(source: StandardMaterial3D) -> StandardMaterial3D:
	var bump := 0.28
	if source.roughness <= 0.42:
		bump = 0.16
	elif source.metallic >= 0.55:
		bump = 0.18
	var emission_key := "0"
	if source.emission_enabled:
		emission_key = "%.3f|%.3f|%.3f|%.2f" % [
			source.emission.r, source.emission.g, source.emission.b, source.emission_energy_multiplier
		]
	var key := "%.3f|%.3f|%.3f|%.2f|%.2f|%s" % [
		source.albedo_color.r, source.albedo_color.g, source.albedo_color.b,
		source.roughness, source.metallic, emission_key
	]
	if _pbr_cache.has(key):
		return _pbr_cache[key] as StandardMaterial3D
	var mat := _make_pbr_mat("", source.albedo_color, source.roughness, source.metallic, 1.15, bump)
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		mat.transparency = source.transparency
		mat.albedo_color.a = source.albedo_color.a
	if source.emission_enabled:
		mat.emission_enabled = true
		mat.emission = source.emission
		mat.emission_energy_multiplier = source.emission_energy_multiplier
		if source.roughness <= 0.42:
			mat.ao_enabled = false
			mat.normal_enabled = false
	var surface_id := _surface_id_for_material(source)
	if not surface_id.is_empty():
		mat = HDAssetLoader.try_load_hd_material(surface_id, mat, Vector3.ONE * 1.15)
	_pbr_cache[key] = mat
	return mat


func _surface_id_for_material(source: StandardMaterial3D) -> String:
	var color := source.albedo_color
	if source.metallic >= 0.55 and absf(color.r - color.g) < 0.16 and absf(color.g - color.b) < 0.16:
		return "medical_steel"
	if source.roughness >= 0.9 and color.r <= 0.68 and color.r >= 0.5 and color.g >= 0.45:
		return "dirty_fabric"
	if source.metallic < 0.15 and color.r > color.g * 1.25 and color.g > color.b * 1.2 and color.r < 0.5:
		return "dark_wood"
	return ""


func _build_lore_notes() -> void:
	# Wall-side placements keep the notes readable and clear of large set-piece props.
	var note_specs: Array[Dictionary] = [
		# Exam Room: mounted just inside the west wall, facing into the room.
		{"id": 1, "position": Vector3(-7.96, 0.0, -16.6), "yaw": -PI * 0.5},
		# Security Office: mounted just inside the west wall, clear of the desk and doorway.
		{"id": 2, "position": Vector3(4.54, 0.0, -25.1), "yaw": -PI * 0.5},
		# East Corridor: retained in its reachable corridor position.
		{"id": 3, "position": Vector3(14.55, 0.0, -18.2), "yaw": -PI * 0.5},
		# South Corridor: mounted on the north-side wall, away from the south table.
		{"id": 4, "position": Vector3(3.2, 0.0, -11.96), "yaw": PI}
	]
	var note_script: Script = load("res://scripts/lore_note.gd") as Script
	if note_script == null:
		push_warning("WARD 9 lore notes: lore_note.gd could not be loaded.")
		return
	for spec: Dictionary in note_specs:
		var note := Area3D.new()
		note.set_script(note_script)
		note.set("note_id", int(spec["id"]))
		note.position = spec["position"]
		note.rotation.y = float(spec["yaw"])
		add_child(note)
