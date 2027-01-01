extends Node3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

@export var open_angle_deg: float = 92.0

var is_open: bool = false
var _is_moving: bool = false
var _pivot: Node3D

func _ready() -> void:
	add_to_group("interactive_door")
	_build_door()

func _build_door() -> void:
	_pivot = Node3D.new()
	_pivot.position = Vector3(-0.68, 0.0, 0.0)
	add_child(_pivot)

	var body := StaticBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 1
	_pivot.add_child(body)

	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(1.36, 2.38, 0.1)
	col.shape = bshape
	col.position = Vector3(0.68, 1.19, 0.0)
	body.add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.82, 0.8, 1.0)
	mat.metallic = 0.45
	mat.roughness = 0.65
	if ResourceLoader.exists("res://assets/textures/metal_door.png"):
		mat.albedo_texture = load("res://assets/textures/metal_door.png")

	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.36, 2.38, 0.09)
	mesh.mesh = bm
	mesh.material_override = mat
	mesh.position = Vector3(0.68, 1.19, 0.0)
	body.add_child(mesh)

	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.75, 0.72, 0.55, 1.0)
	hmat.metallic = 0.85
	hmat.roughness = 0.3
	for side_z in [-0.07, 0.07]:
		var handle := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.16, 0.04, 0.06)
		handle.mesh = hm
		handle.material_override = hmat
		handle.position = Vector3(1.18, 1.05, side_z)
		body.add_child(handle)

func get_prompt(_player: Node3D) -> String:
	return Lang.t("close_door") if is_open else Lang.t("open_door")

func interact(_player: Node3D) -> void:
	if _is_moving:
		return
	_toggle_door(not is_open, 0.48)

func force_open_by_monster() -> void:
	if is_open or _is_moving:
		return
	_toggle_door(true, 0.2)

func _toggle_door(opening: bool, duration: float) -> void:
	_is_moving = true
	is_open = opening

	var stream := HorrorSFX.load_audio_by_name("door_open")
	if stream == null:
		stream = HorrorSFX.create_door_creak_sound()
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.max_distance = 18.0
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	var target_rot := open_angle_deg if is_open else 0.0
	var tween := create_tween()
	tween.tween_property(_pivot, "rotation_degrees:y", target_rot, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	_is_moving = false