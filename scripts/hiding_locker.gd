extends StaticBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

const DOOR_OPEN_ANGLE: float = 1.65
const DOOR_SWING_SPEED: float = 9.0
const DOOR_OPEN_HOLD_TIME: float = 0.42
const DOOR_EPSILON: float = 0.001

var _door_pivot: Node3D = null
var _door_open_timer: float = 0.0
var _door_target_angle: float = 0.0
var _last_inspection: String = ""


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
		var locker_texture := load("res://assets/textures/locker_metal.png") as Texture2D
		if locker_texture != null:
			metal_mat.albedo_texture = locker_texture

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.025, 0.03, 0.034, 1.0)
	dark_mat.roughness = 0.94

	# Locker shell: sides, top, bottom and rear. The front stays open for the hinged door.
	_add_locker_box(self, Vector3(-0.43, 1.1, 0.0), Vector3(0.09, 2.2, 0.78), metal_mat)
	_add_locker_box(self, Vector3(0.43, 1.1, 0.0), Vector3(0.09, 2.2, 0.78), metal_mat)
	_add_locker_box(self, Vector3(0.0, 2.155, 0.0), Vector3(0.95, 0.09, 0.78), metal_mat)
	_add_locker_box(self, Vector3(0.0, 0.045, 0.0), Vector3(0.95, 0.09, 0.78), metal_mat)
	_add_locker_box(self, Vector3(0.0, 1.1, 0.345), Vector3(0.95, 2.2, 0.09), metal_mat)

	# Dark inner rear panel makes the locker cavity readable when the door swings open.
	_add_locker_box(self, Vector3(0.0, 1.1, 0.292), Vector3(0.75, 2.02, 0.018), dark_mat)

	# Door hinge is on the left edge of the locker, looking at its front.
	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_door_pivot.position = Vector3(-0.43, 0.0, -0.415)
	add_child(_door_pivot)

	_add_locker_box(_door_pivot, Vector3(0.44, 1.1, -0.015), Vector3(0.88, 2.12, 0.055), metal_mat)

	# Four dark ventilation slots on the swinging door.
	for i in range(4):
		_add_locker_box(
			_door_pivot,
			Vector3(0.44, 1.72 - i * 0.09, -0.052),
			Vector3(0.56, 0.045, 0.012),
			dark_mat
		)

	# Vertical handle and three hinge plates.
	_add_locker_box(_door_pivot, Vector3(0.73, 1.12, -0.058), Vector3(0.04, 0.22, 0.055), dark_mat)
	for hinge_y in [0.28, 1.1, 1.92]:
		_add_locker_box(_door_pivot, Vector3(0.0, hinge_y, -0.015), Vector3(0.045, 0.14, 0.075), dark_mat)


func _add_locker_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	mesh_instance.position = pos
	parent.add_child(mesh_instance)


func get_prompt(player: Node3D) -> String:
	if _monster_hunt_active():
		if player != null and player.get("is_hidden") == true:
			return Lang.t("exit_locker")
		return Lang.t("hide_locker")
	return Lang.t("inspect_locker")


func interact(player: Node3D) -> void:
	if _monster_hunt_active():
		_play_locker_sound()
		if player != null and player.has_method("toggle_hide_in_locker"):
			_door_target_angle = DOOR_OPEN_ANGLE
			_door_open_timer = DOOR_OPEN_HOLD_TIME
			player.call("toggle_hide_in_locker", self)
		return

	_play_locker_sound()
	_door_target_angle = DOOR_OPEN_ANGLE
	_door_open_timer = 1.6
	_last_inspection = _inspection_text()
	if player != null and player.has_method("show_notification"):
		player.call("show_notification", _last_inspection, 5.2)


func get_last_inspection() -> String:
	return _last_inspection


func _monster_hunt_active() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var nodes: Array[Node] = tree.get_nodes_in_group("monster")
	for node: Node in nodes:
		var flag: Variant = node.get("monster_enabled")
		if flag is bool and flag:
			return true
	return false


func _inspection_text() -> String:
	var rtl := Lang.is_rtl()
	if name == "LockerWest":
		if rtl:
			return "جدار الدولاب من الداخل مخدوش بعلامات أظافر، وبطاقة ممرضة ممزقة معلّقة على الخطاف."
		return "The inside wall is scored with nail marks, and a torn nurse ID tag hangs from the hook."
	if rtl:
		return "في القاع شريط سجل مستشفى مُهمل، ومعطف بارد مبلل ما زال يحتفظ بالرطوبة."
	return "A discarded hospital log strip lies at the bottom, next to a cold, damp coat."


func _play_locker_sound() -> void:
	var stream := HorrorSFX.load_audio_by_name("locker")
	if stream == null:
		stream = HorrorSFX.create_locker_sound()
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.max_distance = 16.0
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()


func _process(delta: float) -> void:
	if _door_open_timer > 0.0:
		_door_open_timer -= delta
		if _door_open_timer <= 0.0:
			_door_open_timer = 0.0
			_door_target_angle = 0.0

	if _door_pivot == null or not is_instance_valid(_door_pivot):
		_door_pivot = null
		return

	var current_angle: float = _door_pivot.rotation.y
	var weight: float = clampf(delta * DOOR_SWING_SPEED, 0.0, 1.0)
	var next_angle: float = lerpf(current_angle, _door_target_angle, weight)
	_door_pivot.rotation.y = next_angle

	if absf(next_angle - _door_target_angle) < DOOR_EPSILON:
		_door_pivot.rotation.y = _door_target_angle


func get_inside_position() -> Vector3:
	return to_global(Vector3(0.0, 0.05, -0.18))


func get_exit_position() -> Vector3:
	return to_global(Vector3(0.0, 0.05, -1.05))


func get_facing_yaw() -> float:
	var fwd := -global_transform.basis.z
	return atan2(-fwd.x, -fwd.z)
