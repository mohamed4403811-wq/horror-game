extends Node3D
## Basement S-09 dressing: optional HD surfaces, CRT, wet concrete, and room tone.

const HDAssetLoader = preload("res://scripts/hd_asset_loader.gd")
const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const S09Strings = preload("res://scripts/s09_strings.gd")

const WET_SHADER: String = "res://shaders/wet_puddle_floor.gdshader"
const CRT_SHADER: String = "res://shaders/crt_cctv.gdshader"
const DRIP_AUDIO: String = "res://assets/audio/events/basement_water_drip.wav"
const WALL_NOTE: String = "res://assets/hd/decals/decal_s09_wall_note.png"
const SCRATCHES: String = "res://assets/hd/decals/decal_scratch_marks.png"
const WATER_LEAK: String = "res://assets/hd/decals/decal_water_leak.png"
const ARABIC_FONT: String = "res://assets/fonts/arabic_font.ttf"


func _ready() -> void:
	_dress_wet_floor()
	_dress_crt()
	_dress_group("mat_medical_steel", "medical_steel")
	_dress_group("mat_hospital_wall", "hospital_wall")
	_dress_audio()
	_dress_decals()
	_dress_engraving_label()
	_add_tape_recorder()


func _add_tape_recorder() -> void:
	if get_node_or_null("TapeRecorder") != null:
		return
	var point := Area3D.new()
	point.name = "TapeRecorder"
	point.position = Vector3(8.4, 0.95, 1.15)
	point.set_script(load("res://scripts/hospital_investigation_point.gd") as Script)
	point.set("point_id", "INV_S09_TAPE")
	point.set("title_en", "Tape recorder")
	point.set("title_ar", "مسجل الشريط")
	add_child(point)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.28, 0.12, 0.18)
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.3, 0.28, 1.0)
	material.roughness = 0.62
	material.metallic = 0.35
	mesh_instance.material_override = material
	point.add_child(mesh_instance)


func _dress_wet_floor() -> void:
	var floor_mesh: MeshInstance3D = get_node_or_null("StaticGeometry/Zone1_TransformerCorridor/Zone1_Floor") as MeshInstance3D
	if floor_mesh == null or not ResourceLoader.exists(WET_SHADER):
		return
	var shader: Shader = ResourceLoader.load(WET_SHADER) as Shader
	if shader == null:
		return
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("puddle_coverage", 0.50)
	material.set_shader_parameter("wet_darkening", 0.35)
	material.set_shader_parameter("ripple_strength", 0.32)
	material.set_shader_parameter("fallback_color", Color(0.16, 0.15, 0.14, 1.0))
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color(0.2, 0.19, 0.18, 1.0)
	fallback.roughness = 0.9
	var hd: StandardMaterial3D = HDAssetLoader.try_load_hd_material("basement_wet_concrete", fallback, Vector3(0.5, 0.5, 0.5))
	if hd != null and hd.albedo_texture != null:
		material.set_shader_parameter("albedo_tex", hd.albedo_texture)
		if hd.normal_texture != null:
			material.set_shader_parameter("normal_tex", hd.normal_texture)
		if hd.roughness_texture != null:
			material.set_shader_parameter("roughness_tex", hd.roughness_texture)
	floor_mesh.material_override = material


func _dress_crt() -> void:
	var screen: MeshInstance3D = get_node_or_null("StaticGeometry/Zone2_HassanOffice/CRTScreen") as MeshInstance3D
	if screen == null or not ResourceLoader.exists(CRT_SHADER):
		return
	var shader: Shader = ResourceLoader.load(CRT_SHADER) as Shader
	if shader == null:
		return
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("seed", 9.0)
	material.set_shader_parameter("glitch_intensity", 0.12)
	material.set_shader_parameter("emission_strength", 0.55)
	screen.material_override = material


func _dress_group(group_name: StringName, surface_id: String) -> void:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(group_name)
	for node: Node in nodes:
		if not node.is_inside_tree() or not is_ancestor_of(node):
			continue
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null:
			continue
		var current: StandardMaterial3D = mesh.material_override as StandardMaterial3D
		var fallback: StandardMaterial3D = current if current != null else StandardMaterial3D.new()
		var resolved: StandardMaterial3D = HDAssetLoader.try_load_hd_material(surface_id, fallback, Vector3(0.42, 0.42, 0.42))
		if resolved != null and resolved != fallback:
			mesh.material_override = resolved


func _dress_audio() -> void:
	var hum: AudioStreamPlayer = get_node_or_null("Audio/BasementHum") as AudioStreamPlayer
	if hum != null:
		var hum_fallback: AudioStream = HorrorSFX.create_ambience_drone()
		hum.stream = HDAssetLoader.try_load_hd_audio("basement_hum_hq", hum_fallback)
		hum.bus = "Ambience"
		hum.volume_db = -27.0
		if hum.stream != null:
			hum.play()
	var buzz: AudioStreamPlayer3D = get_node_or_null("Audio/ElectricalBuzz") as AudioStreamPlayer3D
	if buzz != null:
		var buzz_fallback: AudioStream = HorrorSFX.create_radio_static_sound()
		buzz.stream = HDAssetLoader.try_load_hd_audio("electrical_buzz_hq", buzz_fallback)
		buzz.bus = "Ambience"
		buzz.volume_db = -30.0
		buzz.max_distance = 7.0
		buzz.position = Vector3(5.5, 1.0, 1.55)
		if buzz.stream != null:
			buzz.play()
	var drip: AudioStreamPlayer3D = get_node_or_null("Audio/WaterDrip") as AudioStreamPlayer3D
	if drip != null and ResourceLoader.exists(DRIP_AUDIO):
		var stream: AudioStream = ResourceLoader.load(DRIP_AUDIO) as AudioStream
		drip.stream = stream
		drip.bus = "Ambience"
		drip.volume_db = -18.0
		drip.max_distance = 10.0
		drip.position = Vector3(3.4, 1.5, 0.2)
		if stream != null:
			drip.play()


func _dress_decals() -> void:
	_add_decal(WALL_NOTE, "StaticGeometry/Zone3_IsolationCell/WallNoteAnchor", Vector3(0.9, 0.55, 0.08))
	_add_decal(SCRATCHES, "StaticGeometry/Zone3_IsolationCell/ScratchAnchor", Vector3(1.1, 0.7, 0.08))
	_add_decal(WATER_LEAK, "StaticGeometry/Zone1_TransformerCorridor/LeakAnchor", Vector3(0.45, 0.9, 0.08))


func _add_decal(path: String, anchor_path: String, size: Vector3) -> void:
	if not ResourceLoader.exists(path):
		return
	var anchor: Node3D = get_node_or_null(anchor_path) as Node3D
	if anchor == null:
		return
	var texture: Texture2D = ResourceLoader.load(path) as Texture2D
	if texture == null:
		return
	var decal: Decal = Decal.new()
	decal.name = "OptionalDecal"
	decal.texture_albedo = texture
	decal.size = size
	decal.albedo_mix = 0.85
	if path == WALL_NOTE:
		decal.rotation.x = deg_to_rad(-90.0)
	anchor.add_child(decal)


func _dress_engraving_label() -> void:
	var label: Label3D = get_node_or_null("Interactables/IsolationWallEngraving/EngravingLabel") as Label3D
	if label == null:
		return
	label.text = "%s\n%s" % [S09Strings.t("ar", "s09_wall_caption"), S09Strings.t("en", "s09_wall_caption")]
	label.modulate = Color(0.42, 0.34, 0.28, 0.92)
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.0)
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	if ResourceLoader.exists(ARABIC_FONT):
		var font: Font = ResourceLoader.load(ARABIC_FONT) as Font
		if font != null:
			label.font = font
