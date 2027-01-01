extends Node
## Persists the S-09 visit across scene changes. Reset only for a new case.

const FADE_SECONDS: float = 0.60
const RETURN_TOLERANCE: float = 2.5
const BASEMENT_SCENE: String = "res://scenes/basement_s09.tscn"
const MAIN_SCENE: String = "res://scenes/main.tscn"
const DOOR_AUDIO: String = "res://assets/audio/events/s09_iron_door.wav"

var s09_panel_activated: bool = false
var s09_dossier_read: bool = false
var visited_basement: bool = false
var has_return_transform: bool = false
var main_return_transform: Transform3D = Transform3D.IDENTITY
var pending_player_snapshot: Dictionary = {}
var is_transitioning: bool = false
var preserve_case_on_next_load: bool = false

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _door_player: AudioStreamPlayer
var _transition_token: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "BasementFade"
	_fade_layer.layer = 90
	_fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer.add_child(_fade_rect)

	_door_player = AudioStreamPlayer.new()
	_door_player.name = "IronDoorSFX"
	_door_player.bus = "EventSFX"
	_door_player.process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(DOOR_AUDIO):
		var stream: AudioStream = ResourceLoader.load(DOOR_AUDIO) as AudioStream
		if stream != null:
			_door_player.stream = stream
	add_child(_door_player)


func mark_s09_panel_activated() -> void:
	s09_panel_activated = true


func mark_s09_dossier_read() -> void:
	s09_dossier_read = true


func is_basement_unlocked() -> bool:
	return InvestigationManager.is_deduction_unlocked("hidden_sector") and s09_panel_activated


func reset_session() -> void:
	s09_panel_activated = false
	s09_dossier_read = false
	visited_basement = false
	has_return_transform = false
	main_return_transform = Transform3D.IDENTITY
	pending_player_snapshot = {}
	is_transitioning = false
	preserve_case_on_next_load = false
	_transition_token += 1
	if _fade_rect != null:
		_fade_rect.color.a = 0.0
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func enter_basement(player: Node3D) -> bool:
	if not _transition_allowed(player):
		return false
	is_transitioning = true
	var captured: Variant = player.call("capture_transition_snapshot")
	pending_player_snapshot = captured if captured is Dictionary else {}
	main_return_transform = player.global_transform
	has_return_transform = true
	visited_basement = true
	_play_door()
	_begin_transition(BASEMENT_SCENE, true)
	return true


func return_to_main(player: Node3D) -> bool:
	if not _transition_allowed(player):
		return false
	is_transitioning = true
	var captured: Variant = player.call("capture_transition_snapshot")
	pending_player_snapshot = captured if captured is Dictionary else {}
	preserve_case_on_next_load = true
	_play_door()
	_begin_transition(MAIN_SCENE, false)
	return true


func _begin_transition(scene_path: String, entering_basement: bool) -> void:
	_transition_token += 1
	var token: int = _transition_token
	_run_transition(scene_path, entering_basement, token)


func _run_transition(scene_path: String, entering_basement: bool, token: int) -> void:
	await _fade_to(1.0, token)
	if token != _transition_token:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		_abort_transition()
		return
	var err: Error = tree.change_scene_to_file(scene_path)
	if err != OK:
		_abort_transition()
		return
	var arrived: bool = false
	for _frame: int in 12:
		await tree.process_frame
		if token != _transition_token:
			return
		var current: Node = tree.current_scene
		if current != null and current.scene_file_path == scene_path:
			arrived = true
			break
	if not arrived:
		_abort_transition()
		return
	_place_player(tree.current_scene, entering_basement)
	await _fade_to(0.0, token)
	if token == _transition_token:
		is_transitioning = false


func _abort_transition() -> void:
	is_transitioning = false
	if _fade_rect != null:
		_fade_rect.color.a = 0.0
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _place_player(scene: Node, entering_basement: bool) -> void:
	if scene == null:
		return
	var player: Node3D = scene.get_node_or_null("Player") as Node3D
	if player == null:
		return
	if entering_basement:
		var entry: Node3D = scene.get_node_or_null("Markers/BasementEntryMarker") as Node3D
		if entry != null:
			player.global_transform = entry.global_transform
		return
	var target: Transform3D = main_return_transform
	var marker: Node3D = scene.get_node_or_null("BasementMainReturnMarker") as Node3D
	if marker != null:
		var far: bool = not has_return_transform
		if not far and main_return_transform.origin.distance_to(marker.global_position) > RETURN_TOLERANCE:
			far = true
		if far:
			target = marker.global_transform
	elif not has_return_transform:
		return
	player.global_transform = target


func _transition_allowed(player: Node3D) -> bool:
	if is_transitioning or player == null or not is_instance_valid(player):
		return false
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused:
		return false
	if _flag(player, "is_dead") or _flag(player, "is_won") or _flag(player, "is_hidden"):
		return false
	if _flag(player, "_reading_note") or _flag(player, "_map_open"):
		return false
	var pause_panel: Variant = player.get("_pause_panel")
	if pause_panel is CanvasItem and (pause_panel as CanvasItem).visible:
		return false
	return not _modal_open(tree)


func _flag(node: Node, prop: StringName) -> bool:
	var value: Variant = node.get(prop)
	return value is bool and bool(value)


func _modal_open(tree: SceneTree) -> bool:
	var root: Node = tree.root
	if root == null:
		return true
	var journal: Node = root.find_child("CaseJournal", true, false)
	if _calls_true(journal, "is_open"):
		return true
	if _group_open(tree, "security_terminal", "is_open"):
		return true
	if _group_open(tree, "hidden_sector_panel", "is_log_open"):
		return true
	if _group_open(tree, "s09_dossier", "is_open"):
		return true
	if _group_open(tree, "ending_screen", "is_open"):
		return true
	return false


func _group_open(tree: SceneTree, group_name: StringName, method_name: StringName) -> bool:
	var nodes: Array[Node] = tree.get_nodes_in_group(group_name)
	for node: Node in nodes:
		if _calls_true(node, method_name):
			return true
	return false


func _calls_true(node: Node, method_name: StringName) -> bool:
	if node == null or not node.has_method(method_name):
		return false
	var state: Variant = node.call(method_name)
	return state is bool and bool(state)


func _play_door() -> void:
	if _door_player != null and _door_player.stream != null:
		_door_player.play()


func _fade_to(alpha: float, token: int) -> void:
	if _fade_rect == null:
		return
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_fade_rect, "color:a", alpha, FADE_SECONDS)
	await tween.finished
	if token != _transition_token:
		return
	if _fade_rect != null and _fade_rect.color.a <= 0.01:
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
