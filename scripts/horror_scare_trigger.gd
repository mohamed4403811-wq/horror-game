class_name HorrorScareTrigger
extends Area3D
## Zone that asks HorrorDirector for one localized scare.

enum TriggerMode { ON_ENTER, ON_RETURN, ON_LOOK, INTERACTION }

@export var scare_id: StringName = &""
@export_enum("1F", "B1", "2F", "3F", "S-09") var floor_id: String = "1F"
@export var room_id: StringName = &""
@export_range(0, 4) var minimum_stage: int = 0
@export var trigger_mode: TriggerMode = TriggerMode.ON_ENTER
@export var required_evidence: Array[StringName] = []
@export var required_flags: Array[StringName] = []
@export_range(1, 10) var minimum_room_visits: int = 1
@export_range(0.0, 0.70, 0.01) var pre_silence_duration: float = 0.5
@export var source_marker: Marker3D
@export var visual_marker: Marker3D
@export var payload_id: StringName = &""
@export_range(-24.0, -3.0, 0.5) var base_volume_db: float = -12.0
@export var presentation: ScarePresentation
## Only used by ON_LOOK: half angle of the view cone towards visual_marker.
@export_range(5.0, 60.0) var look_angle_degrees: float = 20.0

var _player: Node3D = null
var _armed: bool = false
var _entries: int = 0


func _ready() -> void:
	collision_layer = 0
	monitoring = true
	monitorable = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(false)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	HorrorDirector.case_reset.connect(_on_case_reset)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_disarm()
	elif _armed and not HorrorDirector.is_ui_blocked() and (trigger_mode != TriggerMode.ON_LOOK or _is_looking()):
		_try_fire()


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	_player = body
	HorrorDirector.set_floor(StringName(floor_id))
	HorrorDirector.enter_room(room_id)
	match trigger_mode:
		TriggerMode.ON_ENTER:
			_armed = true
			_try_fire()
		TriggerMode.ON_RETURN:
			_entries += 1
			var visits: int = HorrorDirector.get_room_visits(room_id) if room_id != &"" else _entries
			if visits >= maxi(2, minimum_room_visits):
				_armed = true
				_try_fire()
		TriggerMode.ON_LOOK:
			_armed = true
			set_process(true)


func _on_body_exited(body: Node3D) -> void:
	if body != _player:
		return
	HorrorDirector.leave_room(room_id)
	HorrorDirector.cancel_pending(scare_id)
	_disarm()


## INTERACTION mode: call from the interactable (CCTV, nurse bell, X-ray, recorder).
## A scare blocked by UI waits only if the player is standing inside this zone.
func trigger_from_interaction() -> void:
	if trigger_mode != TriggerMode.INTERACTION:
		return
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	if _player == null:
		return
	HorrorDirector.set_floor(StringName(floor_id))
	HorrorDirector.enter_room(room_id)
	_armed = true
	_try_fire()


func _try_fire() -> void:
	if not _conditions_met():
		_disarm()
		return
	match HorrorDirector.request_localized_scare(scare_id):
		HorrorDirector.RequestResult.STARTED:
			_disarm()
			var source: Vector3 = source_marker.global_position if source_marker != null else global_position
			var visual: Vector3 = visual_marker.global_position if visual_marker != null else source
			presentation.play(scare_id, payload_id, source, visual, pre_silence_duration, base_volume_db)
		HorrorDirector.RequestResult.DEFERRED:
			if trigger_mode == TriggerMode.INTERACTION and not overlaps_body(_player):
				HorrorDirector.cancel_pending(scare_id)
				_disarm()
			else:
				set_process(true)
		HorrorDirector.RequestResult.REJECTED:
			# No queueing: the player has to walk in again.
			_disarm()


func _conditions_met() -> bool:
	if presentation == null or presentation.is_playing():
		return false
	if HorrorDirector.get_stage() < minimum_stage:
		return false
	if room_id != &"" and HorrorDirector.get_room_visits(room_id) < minimum_room_visits:
		return false
	for evidence: StringName in required_evidence:
		if not HorrorDirector.has_evidence(evidence):
			return false
	for flag: StringName in required_flags:
		if not HorrorDirector.has_flag(flag):
			return false
	return true


func _is_looking() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or visual_marker == null:
		return false
	var to_target: Vector3 = camera.global_position.direction_to(visual_marker.global_position)
	var forward: Vector3 = -camera.global_transform.basis.z
	return forward.angle_to(to_target) <= deg_to_rad(look_angle_degrees)


func _disarm() -> void:
	_armed = false
	set_process(false)


func _on_case_reset() -> void:
	_player = null
	_entries = 0
	_disarm()
	# Re-evaluate overlaps so a player spawned inside the zone still counts.
	set_deferred(&"monitoring", false)
	set_deferred(&"monitoring", true)
