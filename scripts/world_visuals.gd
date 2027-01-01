extends Node3D

func _ready() -> void:
	_apply_pbr_materials()
	_build_hospital_props()
	_build_decals_and_posters()

func _make_pbr_mat(tex_path: String, tint: Color, roughness: float, metallic: float, triplanar_scale: float, bump: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)

	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex:
			mat.albedo_texture = tex

	if bump > 0.0:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.06
		noise.fractal_octaves = 3
		var ntex := NoiseTexture2D.new()
		ntex.width = 256
		ntex.height = 256
		ntex.seamless = true
		ntex.as_normal_map = true
		ntex.bump_strength = bump
		ntex.noise = noise
		mat.normal_enabled = true
		mat.normal_texture = ntex
	return mat

func _apply_pbr_materials() -> void:
	var wall_mat := _make_pbr_mat("res://assets/textures/wall_hospital.png", Color(0.82, 0.86, 0.82, 1.0), 0.88, 0.05, 0.36, 4.0)
	var floor_mat := _make_pbr_mat("res://assets/textures/floor_tiles.png", Color(0.76, 0.78, 0.78, 1.0), 0.42, 0.12, 0.48, 3.0)
	var ceil_mat := _make_pbr_mat("res://assets/textures/ceiling_tiles.png", Color(0.7, 0.72, 0.7, 1.0), 0.94, 0.0, 0.45, 2.5)
	var wood_mat := _make_pbr_mat("res://assets/textures/wood_desk.png", Color(0.85, 0.78, 0.72, 1.0), 0.72, 0.08, 0.8, 3.0)
	var door_mat := _make_pbr_mat("res://assets/textures/metal_door.png", Color(0.85, 0.82, 0.8, 1.0), 0.65, 0.45, 0.55, 4.5)

	var corridor := get_node_or_null("Corridor")
	if corridor:
		for child in corridor.get_children():
			if child is CSGBox3D:
				var n := child.name.to_lower()
				if "floor" in n:
					child.material = floor_mat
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

func _build_hospital_props() -> void:
	var deco := Node3D.new()
	deco.name = "HospitalDeco"
	add_child(deco)

	# 1. Overhead rusted pipes down West & North corridors
	var pipe_mat := StandardMaterial3D.new()
	pipe_mat.albedo_color = Color(0.18, 0.14, 0.12, 1.0)
	pipe_mat.metallic = 0.72
	pipe_mat.roughness = 0.52
	_add_pipe(deco, Vector3(-1.75, 2.95, -10.0), 22.0, Vector3(90.0, 0.0, 0.0), pipe_mat)
	_add_pipe(deco, Vector3(-1.55, 2.95, -10.0), 22.0, Vector3(90.0, 0.0, 0.0), pipe_mat)
	_add_pipe(deco, Vector3(7.0, 2.95, -21.65), 16.0, Vector3(0.0, 0.0, 90.0), pipe_mat)

	# 2. Hospital Bed + IV Stand inside Exam Room (-5.6, 0, -16.1)
	_build_hospital_bed(deco, Vector3(-5.6, 0.0, -16.1), 0.0)
	_build_iv_stand(deco, Vector3(-4.1, 0.0, -15.6))

	# 3. Security Office CCTV Monitor Desk (7.5, 0.8, -26.5)
	_build_cctv_monitors(deco, Vector3(7.5, 0.84, -26.6))

	# 4. Eerie Room Lights
	_add_room_light(deco, Vector3(-5.2, 2.85, -17.5), Color(0.68, 0.95, 0.82, 1.0), 1.05, 8.0)
	_add_room_light(deco, Vector3(7.5, 2.85, -24.8), Color(0.45, 0.68, 1.0, 1.0), 0.95, 8.0)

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

func _build_hospital_bed(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var root := StaticBody3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(2.1, 1.1, 1.0)
	col.shape = cbox
	col.position = Vector3(0.0, 0.55, 0.0)
	root.add_child(col)

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.35, 0.36, 1.0)
	metal.metallic = 0.75
	metal.roughness = 0.45

	var sheet := StandardMaterial3D.new()
	sheet.albedo_color = Color(0.55, 0.54, 0.48, 1.0)
	sheet.roughness = 0.95

	var stain := StandardMaterial3D.new()
	stain.albedo_color = Color(0.28, 0.04, 0.04, 1.0)
	stain.roughness = 0.6

	# Frame & Mattress
	_add_box(root, Vector3(0.0, 0.45, 0.0), Vector3(2.05, 0.08, 0.95), metal)
	_add_box(root, Vector3(0.0, 0.62, 0.0), Vector3(1.96, 0.24, 0.9), sheet)
	_add_box(root, Vector3(-0.72, 0.78, 0.0), Vector3(0.38, 0.12, 0.68), sheet)
	_add_box(root, Vector3(0.15, 0.745, 0.05), Vector3(0.62, 0.01, 0.44), stain)
	# Headboard, Footboard & 4 legs
	_add_box(root, Vector3(-1.02, 0.65, 0.0), Vector3(0.06, 1.15, 0.96), metal)
	_add_box(root, Vector3(1.02, 0.52, 0.0), Vector3(0.06, 0.88, 0.96), metal)

func _build_iv_stand(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.52, 0.56, 0.58, 1.0)
	chrome.metallic = 0.85
	chrome.roughness = 0.3

	_add_box(root, Vector3(0.0, 0.05, 0.0), Vector3(0.45, 0.04, 0.45), chrome)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.018
	pm.bottom_radius = 0.022
	pm.height = 1.95
	pole.mesh = pm
	pole.material_override = chrome
	pole.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(pole)
	_add_box(root, Vector3(0.0, 1.92, 0.0), Vector3(0.34, 0.025, 0.025), chrome)

func _build_cctv_monitors(parent: Node3D, pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var case_mat := StandardMaterial3D.new()
	case_mat.albedo_color = Color(0.08, 0.09, 0.1, 1.0)
	case_mat.roughness = 0.6

	var scr_mat := StandardMaterial3D.new()
	scr_mat.albedo_color = Color(0.18, 0.45, 0.65, 1.0)
	scr_mat.emission_enabled = true
	scr_mat.emission = Color(0.16, 0.55, 0.82, 1.0)
	scr_mat.emission_energy_multiplier = 1.8

	for sx in [-0.55, 0.55]:
		_add_box(root, Vector3(sx, 0.25, 0.0), Vector3(0.58, 0.38, 0.12), case_mat)
		_add_box(root, Vector3(sx, 0.25, 0.065), Vector3(0.5, 0.3, 0.01), scr_mat)

func _add_room_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	parent.add_child(l)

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

	# Quarantine Posters on Corridor Walls
	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(-1.97, 1.72, -1.6), Vector3(0.0, 90.0, 0.0), Vector2(0.72, 0.92), false)
	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(1.97, 1.72, -14.8), Vector3(0.0, -90.0, 0.0), Vector2(0.72, 0.92), false)
	_add_decal(decals, "res://assets/textures/poster_ward9.png", Vector3(7.5, 1.75, -27.17), Vector3(0.0, 0.0, 0.0), Vector2(0.85, 1.08), false)

	# Blood Writing on Walls ("DON'T LOOK BACK")
	_add_decal(decals, "res://assets/textures/wall_blood_msg.png", Vector3(7.0, 1.68, -12.02), Vector3(0.0, 0.0, 0.0), Vector2(2.6, 1.25), true)
	_add_decal(decals, "res://assets/textures/wall_blood_msg.png", Vector3(-7.97, 1.7, -17.5), Vector3(0.0, 90.0, 0.0), Vector2(2.2, 1.05), true)

	# Blood Puddles on Floor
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