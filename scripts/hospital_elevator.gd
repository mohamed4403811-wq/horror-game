extends AnimatableBody3D

const STOP_HEIGHTS: PackedFloat32Array = [-4.2, 0.0, 4.2, 8.4]
const CAPTIONS: PackedStringArray = ["B1", "1F", "2F", "3F"]

var travel_speed: float = 2.4
var _target_index: int = 0
var _built: bool = false


func _ready() -> void:
	add_to_group("hospital_elevator")
	collision_layer = 1
	collision_mask = 1
	sync_to_physics = true
	_target_index = 0
	if not _built:
		_build_cab()
		_built = true


func get_stop_heights() -> PackedFloat32Array:
	return STOP_HEIGHTS


func request_stop(index: int) -> void:
	_target_index = clampi(index, 0, STOP_HEIGHTS.size() - 1)


func _physics_process(delta: float) -> void:
	var target_y := float(STOP_HEIGHTS[_target_index])
	var cab_y := global_position.y
	var step := travel_speed * delta
	if absf(target_y - cab_y) <= step:
		global_position.y = target_y
	else:
		global_position.y += signf(target_y - cab_y) * step
	_update_hatch()


func _update_hatch() -> void:
	var hatch := get_tree().get_first_node_in_group("hospital_shaft_hatch") as Node3D
	if hatch == null:
		return
	var cab_y := global_position.y
	var passing := cab_y > -2.9 and cab_y < 0.25
	var shape := hatch.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.disabled = passing


func _build_cab() -> void:
	var shell := _mat(Color(0.42, 0.43, 0.45), 0.42, 0.55)
	var floor_mat := _mat(Color(0.5, 0.5, 0.52), 0.86, 0.08)
	_box(Vector3(0.0, -0.05, 0.0), Vector3(1.95, 0.1, 2.15), floor_mat, true)
	_box(Vector3(0.0, 1.15, -1.05), Vector3(1.95, 2.3, 0.08), shell, true)
	_box(Vector3(-0.98, 1.15, 0.0), Vector3(0.08, 2.3, 2.15), shell, true)
	_box(Vector3(0.98, 1.15, 0.0), Vector3(0.08, 2.3, 2.15), shell, true)
	_box(Vector3(0.0, 2.28, 0.0), Vector3(1.95, 0.06, 2.15), shell, false)
	var button_script := load("res://scripts/hospital_call_button.gd") as Script
	for index in STOP_HEIGHTS.size():
		var button := Area3D.new()
		button.name = "CabButton%d" % index
		button.position = Vector3(-0.6 + float(index) * 0.4, 1.25, -0.98)
		button.set_script(button_script)
		button.set("stop_index", index)
		button.set("stop_caption", CAPTIONS[index])
		add_child(button)
		var pad := MeshInstance3D.new()
		var pad_mesh := BoxMesh.new()
		pad_mesh.size = Vector3(0.18, 0.18, 0.04)
		pad.mesh = pad_mesh
		pad.material_override = _mat(Color(0.75, 0.75, 0.73), 0.55, 0.2)
		button.add_child(pad)


func _box(center: Vector3, size: Vector3, mat: Material, blocking: bool) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	mesh_instance.position = center
	mesh_instance.name = "Visual"
	add_child(mesh_instance)
	if not blocking:
		return
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position = center
	add_child(shape_node)


func _mat(color: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	return mat
