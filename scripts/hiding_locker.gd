extends StaticBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

func _ready() -> void:
	collision_layer = 3
	collision_mask = 1
	_build_locker()

func _build_locker() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.95, 2.2, 0.78)
	col.shape = box
	col.position = Vector3(0.0, 1.1, 0.0)
	add_child(col)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.75, 0.82, 0.86, 1.0)
	metal_mat.metallic = 0.58
	metal_mat.roughness = 0.55
	if ResourceLoader.exists("res://assets/textures/locker_metal.png"):
		metal_mat.albedo_texture = load("res://assets/textures/locker_metal.png")

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.035, 0.04, 1.0)
	dark_mat.roughness = 0.9

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 2.2, 0.76)
	body.mesh = bm
	body.material_override = metal_mat
	body.position = Vector3(0.0, 1.1, 0.0)
	add_child(body)

	for i in range(4):
		var vent := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.56, 0.045, 0.04)
		vent.mesh = vm
		vent.material_override = dark_mat
		vent.position = Vector3(0.0, 1.72 - i * 0.09, -0.37)
		add_child(vent)

	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.04, 0.22, 0.06)
	handle.mesh = hm
	handle.material_override = dark_mat
	handle.position = Vector3(0.32, 1.12, -0.4)
	add_child(handle)

func get_prompt(player: Node3D) -> String:
	if player.get("is_hidden") == true:
		return Lang.t("exit_locker")
	return Lang.t("hide_locker")

func interact(player: Node3D) -> void:
	var stream := HorrorSFX.load_audio_by_name("locker")
	if stream == null:
		stream = HorrorSFX.create_locker_sound()
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.max_distance = 16.0
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	if player.has_method("toggle_hide_in_locker"):
		player.toggle_hide_in_locker(self)

func get_inside_position() -> Vector3:
	return to_global(Vector3(0.0, 0.05, -0.18))

func get_exit_position() -> Vector3:
	return to_global(Vector3(0.0, 0.05, -1.05))

func get_facing_yaw() -> float:
	var fwd := -global_transform.basis.z
	return atan2(-fwd.x, -fwd.z)