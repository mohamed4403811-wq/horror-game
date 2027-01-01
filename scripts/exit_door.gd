extends StaticBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")
const EndingScreenScript = preload("res://scripts/ending_screen.gd")

@export var required_keys: int = 3

var _is_opened: bool = false
var _terminal_unlocked: bool = false
var _status_light: OmniLight3D
var _status_mat: StandardMaterial3D
var _door_pivot: Node3D
var _gate_message: String = ""

func _ready() -> void:
	add_to_group("exit_door")
	collision_layer = 3
	collision_mask = 1
	_build_door()
	if _terminal_unlocked:
		set_unlocked_ready()

func _build_door() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.7, 0.35)
	col.shape = box
	col.position = Vector3(0.0, 1.35, 0.0)
	add_child(col)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.12, 0.13, 0.14, 1.0)
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.55

	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.55, 0.14, 0.14, 1.0)
	door_mat.metallic = 0.52
	door_mat.roughness = 0.58
	if ResourceLoader.exists("res://assets/textures/metal_door.png"):
		door_mat.albedo_texture = load("res://assets/textures/metal_door.png")

	_door_pivot = Node3D.new()
	_door_pivot.position = Vector3(-0.78, 0.0, 0.0)
	add_child(_door_pivot)

	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.56, 2.48, 0.12)
	panel.mesh = pm
	panel.material_override = door_mat
	panel.position = Vector3(0.78, 1.24, 0.0)
	_door_pivot.add_child(panel)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.08, 0.14)
	bar.mesh = bm
	bar.material_override = frame_mat
	bar.position = Vector3(0.78, 1.12, -0.07)
	_door_pivot.add_child(bar)

	_status_mat = StandardMaterial3D.new()
	_status_mat.albedo_color = Color(1.0, 0.12, 0.1, 1.0)
	_status_mat.emission_enabled = true
	_status_mat.emission = Color(1.0, 0.12, 0.1, 1.0)
	_status_mat.emission_energy_multiplier = 3.5

	var lamp := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.7, 0.18, 0.12)
	lamp.mesh = lm
	lamp.material_override = _status_mat
	lamp.position = Vector3(0.0, 2.68, -0.1)
	add_child(lamp)

	_status_light = OmniLight3D.new()
	_status_light.position = Vector3(0.0, 2.65, -0.45)
	_status_light.light_color = Color(1.0, 0.12, 0.1, 1.0)
	_status_light.light_energy = 1.65
	_status_light.omni_range = 7.0
	add_child(_status_light)

func set_unlocked_ready() -> void:
	if _status_mat == null or _status_light == null:
		return
	_status_mat.albedo_color = Color(0.15, 1.0, 0.3, 1.0)
	_status_mat.emission = Color(0.15, 1.0, 0.3, 1.0)
	_status_light.light_color = Color(0.15, 1.0, 0.3, 1.0)

func is_terminal_unlocked() -> bool:
	return _terminal_unlocked

func get_gate_message() -> String:
	return _gate_message

func unlock_from_terminal() -> void:
	_terminal_unlocked = true
	set_unlocked_ready()
	_mark_ward_map_unlocked()
	var stream := HorrorSFX.load_audio_by_name("door_unlock")
	if stream == null:
		stream = HorrorSFX.create_unlock_sound()
	_play_3d(stream, -8.0)


func _mark_ward_map_unlocked() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var pending: Array[Node] = [tree.root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node == null or not is_instance_valid(node):
			continue
		var script_variant: Variant = node.get_script()
		if script_variant is Script:
			var map_script := script_variant as Script
			if map_script.resource_path == "res://scripts/ward_map.gd":
				node.set(&"exit_unlocked", true)
				if node.has_method(&"queue_redraw"):
					node.call(&"queue_redraw")
		for child: Node in node.get_children():
			pending.append(child)

func get_prompt(_player: Node3D) -> String:
	if _ending_already_open():
		return ""
	if _terminal_unlocked:
		if Lang.is_rtl():
			return "[E] غادر العنبر"
		return "[E] Leave Ward 9"
	if Lang.is_rtl():
		return "[E] بوابة الخروج مغلقة"
	return "[E] Exit gate sealed"

func interact(player: Node3D) -> void:
	if _ending_already_open():
		return
	if not _terminal_unlocked:
		_gate_message = Lang.t("exit_sealed_case")
		var locked_sfx := HorrorSFX.load_audio_by_name("door_locked")
		if locked_sfx == null:
			locked_sfx = HorrorSFX.create_locked_door_sound()
		_play_3d(locked_sfx, -4.0)
		if player != null and player.has_method("show_notification"):
			player.show_notification(_gate_message, 4.2)
		return

	_gate_message = ""
	if not _is_opened:
		_is_opened = true
		var unlock_sfx := HorrorSFX.load_audio_by_name("door_unlock")
		if unlock_sfx == null:
			unlock_sfx = HorrorSFX.create_unlock_sound()
		_play_3d(unlock_sfx, -6.0)
		if _door_pivot != null:
			var tween := create_tween()
			tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tween.tween_property(_door_pivot, "rotation_degrees:y", 85.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if player != null:
		player.set("is_won", true)
		player.set("velocity", Vector3.ZERO)
	_present_ending()

func _present_ending() -> void:
	var ending_id := InvestigationManager.get_locked_ending_id()
	if ending_id.is_empty():
		return
	var host: Node = self
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		host = tree.current_scene
	elif tree != null and tree.root != null:
		host = tree.root
	var existing := host.get_node_or_null("EndingScreen")
	var screen: Node = existing
	if screen == null or not screen.has_method("present"):
		screen = EndingScreenScript.new()
		screen.name = "EndingScreen"
		host.add_child(screen)
	screen.call("present", ending_id)

func _ending_already_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var nodes: Array[Node] = tree.get_nodes_in_group("ending_screen")
	for node: Node in nodes:
		if not node.has_method("is_open"):
			continue
		var state: Variant = node.call("is_open")
		if state is bool and state:
			return true
	return false

func _play_3d(stream: AudioStream, volume_db: float = 0.0) -> void:
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.max_distance = 18.0
	sfx.volume_db = volume_db
	sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
