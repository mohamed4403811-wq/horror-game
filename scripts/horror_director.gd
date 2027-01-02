extends Node
## Autoload "HorrorDirector": tension, stages, pacing, room memory and scare registry.

signal tension_updated(score: float)
signal stage_changed(previous_stage: int, new_stage: int)
signal localized_scare_started(scare_id: StringName)
signal localized_scare_finished(scare_id: StringName)
signal localized_scare_aborted(scare_id: StringName)
signal scare_state_changed(scare_id: StringName, state: ScareState)
signal breathing_room_started(duration: float)
signal breathing_room_finished
signal gaslight_requested(room_id: StringName, change_id: StringName)
signal case_reset

enum ScareState { AVAILABLE, PENDING, PLAYING, FIRED, SUPPRESSED, ABORTED }
enum RequestResult { STARTED, DEFERRED, REJECTED }

class RoomState:
	var visits: int = 0
	var applied_changes: Array[StringName] = []
	var last_gaslight_visit: int = 0

const FULL_ACTIVE_TIME: float = 2400.0
const EVIDENCE_TOTAL: int = 8
const WINDOW_SECONDS: float = 300.0
const WINDOW_LIMIT: int = 2
const STAGE_THRESHOLDS: Array[float] = [0.0, 20.0, 40.0, 60.0, 80.0]
const BREATHING: Array[float] = [65.0, 60.0, 55.0, 50.0, 45.0]
const MIN_INTERVAL: Array[float] = [180.0, 150.0, 120.0, 90.0, 75.0]
const FLOOR_PROGRESS: Dictionary[StringName, float] = {&"1F": 0.0, &"B1": 25.0, &"2F": 50.0, &"3F": 75.0, &"S-09": 100.0}
const STAGE_GATE: Dictionary[StringName, int] = {&"1F": 2, &"B1": 3, &"2F": 3, &"3F": 3, &"S-09": 4}
const SCARE_IDS: Array[StringName] = [
	&"SC_1F_01", &"SC_1F_02", &"SC_1F_03", &"SC_B1_01", &"SC_B1_02", &"SC_S09_01",
	&"SC_2F_01", &"SC_2F_02", &"SC_2F_03", &"SC_3F_01", &"SC_3F_02", &"SC_3F_03",
]
## Reversible environmental changes. Evidence, progress, collision and navigation are never targets.
const GASLIGHTS: Dictionary = {
	&"GL_1F_01": {"room": &"1F_RECEPTION", "stage": 1, "visits": 2, "kind": &"nudge"},
	&"GL_1F_02": {"room": &"1F_SECURITY", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_1F_03": {"room": &"1F_CLINICS", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_B1_01": {"room": &"B1_GENERATOR_ROOM", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_B1_02": {"room": &"B1_MORGUE", "stage": 3, "visits": 2, "kind": &"nudge"},
	&"GL_B1_03": {"room": &"B1_BOILER", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_2F_01": {"room": &"2F_WARD9", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_2F_02": {"room": &"2F_NURSE_STATION", "stage": 2, "visits": 2, "kind": &"nudge"},
	&"GL_2F_03": {"room": &"2F_DR_HASSAN_OFFICE", "stage": 3, "visits": 2, "kind": &"nudge"},
	&"GL_3F_01": {"room": &"3F_XRAY", "stage": 3, "visits": 2, "kind": &"xray"},
	&"GL_3F_02": {"room": &"3F_OPERATING_ROOM", "stage": 3, "visits": 2, "kind": &"nudge"},
	&"GL_3F_03": {"room": &"3F_ISOLATION", "stage": 3, "visits": 2, "kind": &"nudge"},
}
## Nodes in the current scene whose UI blocks scares, with the method that reports "open".
const SCENE_UI: Dictionary[String, StringName] = {"CaseJournal": &"is_open", "SecurityTerminal": &"is_open", "HiddenSectorPanel": &"is_log_open"}
const GROUP_UI: Dictionary[StringName, StringName] = {&"evidence_item": &"is_document_open", &"s09_dossier": &"is_open", &"ending_screen": &"is_open"}

## Accessibility preference. Deliberately survives reset_case().
var reduced_sudden_audio: bool = false

var _active_time: float = 0.0
var _score: float = 0.0
var _stage: int = 0
var _floor: StringName = &"1F"
var _room: StringName = &""
var _seed: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _evidence: Dictionary[StringName, bool] = {}
var _flags: Dictionary[StringName, bool] = {}
var _rooms: Dictionary[StringName, RoomState] = {}
var _scares: Dictionary[StringName, ScareState] = {}
var _history: Array[float] = []
var _breathing_left: float = 0.0
var _playing: StringName = &""
var _ui_locks: Dictionary[StringName, bool] = {}
var _gaslight_snapshots: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var case_file: Node = get_node_or_null(^"/root/InvestigationManager")
	if case_file != null:
		if not case_file.is_connected(&"evidence_discovered", _on_evidence_discovered):
			case_file.connect(&"evidence_discovered", _on_evidence_discovered)
		if case_file.has_signal(&"deduction_unlocked") and not case_file.is_connected(&"deduction_unlocked", _on_deduction_unlocked):
			case_file.connect(&"deduction_unlocked", _on_deduction_unlocked)
	var settings: Node = get_node_or_null(^"/root/SettingsManager")
	if settings != null and (&"reduced_sudden_audio" in settings):
		reduced_sudden_audio = bool(settings.get(&"reduced_sudden_audio"))
	reset_case()


func _process(delta: float) -> void:
	if get_tree().get_first_node_in_group(&"player") == null or is_ui_blocked():
		return
	_active_time += delta
	if _breathing_left > 0.0:
		_breathing_left = maxf(_breathing_left - delta, 0.0)
		if _breathing_left == 0.0:
			breathing_room_finished.emit()
	_recalculate()


func reset_case(new_seed: int = 0) -> void:
	_restore_gaslights()
	_active_time = 0.0
	_score = 0.0
	_floor = &"1F"
	_room = &""
	_breathing_left = 0.0
	_playing = &""
	_evidence.clear()
	_flags.clear()
	_rooms.clear()
	_history.clear()
	_ui_locks.clear()
	for id: StringName in SCARE_IDS:
		_set_state(id, ScareState.AVAILABLE)
	if new_seed == 0:
		_rng.randomize()
		_seed = _rng.randi()
	else:
		_seed = new_seed
	_rng.seed = _seed
	var previous: int = _stage
	_stage = 0
	if previous != 0:
		stage_changed.emit(previous, 0)
	tension_updated.emit(0.0)
	# Presentations and triggers restore themselves on this signal.
	case_reset.emit()


func register_evidence(evidence_id: StringName) -> void:
	if evidence_id == &"" or _evidence.has(evidence_id):
		return
	_evidence[evidence_id] = true
	_recalculate()


func has_evidence(evidence_id: StringName) -> bool:
	return _evidence.has(evidence_id)


func set_flag(flag: StringName, value: bool = true) -> void:
	_flags[flag] = value


func has_flag(flag: StringName) -> bool:
	return _flags.get(flag, false)


func set_floor(floor_id: StringName) -> void:
	if not FLOOR_PROGRESS.has(floor_id):
		push_warning("HorrorDirector: unknown floor %s" % floor_id)
		return
	_floor = floor_id
	_recalculate()


func get_tension() -> float:
	return _score


func get_stage() -> int:
	return _stage


func get_seed() -> int:
	return _seed


## For UI the director cannot detect by itself (dialogue, cutscenes).
func push_ui_block(source: StringName) -> void:
	_ui_locks[source] = true


func pop_ui_block(source: StringName) -> void:
	_ui_locks.erase(source)


func is_ui_blocked() -> bool:
	var tree: SceneTree = get_tree()
	if tree.paused or not _ui_locks.is_empty():
		return true
	var player: Node = tree.get_first_node_in_group(&"player")
	if player != null:
		for property: StringName in [&"_reading_note", &"_map_open", &"is_dead", &"is_won"]:
			var value: Variant = player.get(property)
			if value is bool and value:
				return true
	var scene: Node = tree.current_scene
	if scene != null:
		for node_name: String in SCENE_UI:
			if _reports_true(scene.get_node_or_null(node_name), SCENE_UI[node_name]):
				return true
	for group: StringName in GROUP_UI:
		for node: Node in tree.get_nodes_in_group(group):
			if _reports_true(node, GROUP_UI[group]):
				return true
	return false


func enter_room(room_id: StringName) -> void:
	if room_id == &"" or room_id == _room:
		return
	_room = room_id
	_room_state(room_id).visits += 1


func leave_room(room_id: StringName) -> void:
	if _room == room_id:
		_room = &""


func get_room_visits(room_id: StringName) -> int:
	return _room_state(room_id).visits


func set_reduced_sudden_audio(enabled: bool) -> void:
	reduced_sudden_audio = enabled


## Applies one unused change, at most once per visit and once per case.
## Respects min_visits and each change's minimum_stage. Missing targets are logged and skipped.
func try_gaslight(room_id: StringName, change_ids: Array[StringName], min_visits: int = 2) -> StringName:
	var room: RoomState = _room_state(room_id)
	if room.visits < min_visits or room.last_gaslight_visit == room.visits or is_ui_blocked():
		return &""
	var unused: Array[StringName] = []
	for change: StringName in change_ids:
		if room.applied_changes.has(change):
			continue
		if not _gaslight_allowed(room_id, change, room.visits, min_visits):
			continue
		unused.append(change)
	if unused.is_empty():
		return &""
	var order: Array[StringName] = unused.duplicate()
	for index: int in range(order.size() - 1, 0, -1):
		var swap: int = _rng.randi_range(0, index)
		var held: StringName = order[index]
		order[index] = order[swap]
		order[swap] = held
	for chosen: StringName in order:
		if not _apply_gaslight(room_id, chosen):
			continue
		room.applied_changes.append(chosen)
		room.last_gaslight_visit = room.visits
		gaslight_requested.emit(room_id, chosen)
		print("HorrorDirector gaslight %s room %s" % [chosen, room_id])
		return chosen
	return &""


func get_scare_state(scare_id: StringName) -> ScareState:
	return _scares.get(scare_id, ScareState.SUPPRESSED)


func suppress_scare(scare_id: StringName) -> void:
	if _scares.has(scare_id) and scare_id != _playing:
		_set_state(scare_id, ScareState.SUPPRESSED)


func request_localized_scare(scare_id: StringName) -> RequestResult:
	if not _scares.has(scare_id):
		push_warning("HorrorDirector: unknown scare %s" % scare_id)
		return RequestResult.REJECTED
	var state: ScareState = _scares[scare_id]
	if state in [ScareState.PLAYING, ScareState.FIRED, ScareState.SUPPRESSED, ScareState.ABORTED]:
		return RequestResult.REJECTED
	if is_ui_blocked():
		_set_state(scare_id, ScareState.PENDING)
		return RequestResult.DEFERRED
	if not _pacing_allows():
		_set_state(scare_id, ScareState.AVAILABLE)
		return RequestResult.REJECTED
	_playing = scare_id
	_history.append(_active_time)
	_set_state(scare_id, ScareState.PLAYING)
	localized_scare_started.emit(scare_id)
	return RequestResult.STARTED


func cancel_pending(scare_id: StringName) -> void:
	if get_scare_state(scare_id) == ScareState.PENDING:
		_set_state(scare_id, ScareState.AVAILABLE)


func finish_localized_scare(scare_id: StringName) -> void:
	if scare_id != _playing:
		return
	_playing = &""
	_set_state(scare_id, ScareState.FIRED)
	localized_scare_finished.emit(scare_id)
	_breathing_left = BREATHING[_stage]
	breathing_room_started.emit(_breathing_left)


## An aborted scare stays unavailable until reset_case(); it still counts towards pacing.
func abort_localized_scare(scare_id: StringName) -> void:
	if scare_id != _playing:
		return
	_playing = &""
	_set_state(scare_id, ScareState.ABORTED)
	localized_scare_aborted.emit(scare_id)


func _pacing_allows() -> bool:
	if _playing != &"" or _breathing_left > 0.0:
		return false
	var scene: Node = get_tree().current_scene
	if scene != null and _reports_true(scene.get_node_or_null(^"PsychHorrorDirector"), &"is_event_active"):
		return false
	if _history.is_empty():
		return true
	var since_last: float = _active_time - _history[-1]
	if since_last < MIN_INTERVAL[_stage]:
		return false
	var recent: int = 0
	for start: float in _history:
		if _active_time - start < WINDOW_SECONDS:
			recent += 1
	return recent < WINDOW_LIMIT


func _recalculate() -> void:
	var a: float = minf(_active_time / FULL_ACTIVE_TIME, 1.0) * 100.0
	var e: float = minf(float(_evidence.size()) / float(EVIDENCE_TOTAL), 1.0) * 100.0
	var calculated: float = 0.35 * a + 0.25 * e + 0.40 * FLOOR_PROGRESS[_floor]
	if calculated > _score:
		var changed: bool = floori(calculated) != floori(_score)
		_score = minf(calculated, 100.0)
		if changed:
			tension_updated.emit(_score)
	var raw_stage: int = 0
	for index: int in STAGE_THRESHOLDS.size():
		if _score >= STAGE_THRESHOLDS[index]:
			raw_stage = index
	var gated: int = mini(raw_stage, STAGE_GATE[_floor])
	if gated != _stage:
		var previous: int = _stage
		_stage = gated
		stage_changed.emit(previous, gated)


func _set_state(scare_id: StringName, state: ScareState) -> void:
	if _scares.get(scare_id, -1) == state:
		return
	_scares[scare_id] = state
	scare_state_changed.emit(scare_id, state)


func _room_state(room_id: StringName) -> RoomState:
	if not _rooms.has(room_id):
		_rooms[room_id] = RoomState.new()
	return _rooms[room_id]


func _reports_true(node: Node, method: StringName) -> bool:
	if node == null or not node.has_method(method):
		return false
	var value: Variant = node.call(method)
	return value is bool and value


func _on_evidence_discovered(evidence_id: String) -> void:
	register_evidence(StringName(evidence_id))


func _on_deduction_unlocked(deduction_id: String) -> void:
	set_flag(StringName(deduction_id))


func _gaslight_allowed(room_id: StringName, change_id: StringName, visits: int, min_visits: int) -> bool:
	if not GASLIGHTS.has(change_id):
		return false
	var spec: Dictionary = GASLIGHTS[change_id]
	if spec["room"] != room_id:
		return false
	var needed: int = maxi(min_visits, int(spec["visits"]))
	if visits < needed or _stage < int(spec["stage"]):
		return false
	return true


func _apply_gaslight(room_id: StringName, change_id: StringName) -> bool:
	var target := _find_gaslight_target(change_id)
	if target == null:
		push_warning("HorrorDirector: skipping missing gaslight target %s" % change_id)
		return false
	if _is_protected_target(target):
		push_warning("HorrorDirector: skipping protected gaslight target %s" % change_id)
		return false
	var spec: Dictionary = GASLIGHTS[change_id]
	var snapshot: Dictionary = {"id": change_id, "room": room_id, "node": target, "transform": target.global_transform}
	var kind: StringName = spec["kind"]
	if kind == &"xray":
		var mesh := target as MeshInstance3D
		var material := mesh.material_override as ShaderMaterial if mesh != null else null
		if material == null:
			push_warning("HorrorDirector: skipping xray gaslight without shader %s" % change_id)
			return false
		var original: float = float(material.get_shader_parameter(&"anomaly_reveal"))
		snapshot["material"] = material
		snapshot["anomaly"] = original
		# Height is the corrected rest pose (Y = 10.10). The change only reveals the film.
		if not is_equal_approx(target.global_position.y, 10.10):
			var corrected := target.global_position
			corrected.y = 10.10
			target.global_position = corrected
		var tween := create_tween()
		tween.tween_method(_set_anomaly.bind(material), original, 1.0, 0.8)
		snapshot["tween"] = tween
	else:
		var nudged := target.global_position
		nudged.x += 0.18
		target.global_position = nudged
	_gaslight_snapshots.append(snapshot)
	return true


func _find_gaslight_target(change_id: StringName) -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	for node: Node in tree.get_nodes_in_group(&"gaslight_target"):
		if node is Node3D and StringName(str(node.get_meta(&"change_id", ""))) == change_id:
			return node as Node3D
	return null


func _is_protected_target(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current.is_in_group(&"evidence_item") or current.is_in_group(&"hospital_evidence_anchor") or current.is_in_group(&"hospital_progress_anchor"):
			return true
		if current is CollisionObject3D or current is NavigationRegion3D or current is NavigationAgent3D:
			return true
		current = current.get_parent()
	return false


func _set_anomaly(value: float, material: ShaderMaterial) -> void:
	if is_instance_valid(material):
		material.set_shader_parameter(&"anomaly_reveal", value)


func _restore_gaslights() -> void:
	for snapshot: Dictionary in _gaslight_snapshots:
		var tween: Variant = snapshot.get("tween", null)
		if tween is Tween and (tween as Tween).is_valid():
			(tween as Tween).kill()
		var node: Variant = snapshot.get("node", null)
		if node is Node3D and is_instance_valid(node):
			(node as Node3D).global_transform = snapshot["transform"]
		var material: Variant = snapshot.get("material", null)
		if material is ShaderMaterial and is_instance_valid(material):
			(material as ShaderMaterial).set_shader_parameter(&"anomaly_reveal", float(snapshot.get("anomaly", 0.0)))
	_gaslight_snapshots.clear()
