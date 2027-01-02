class_name ScarePresentation
extends Node3D
## Five step scare: pre-cue, visual snap, 3D impact, light pulse, recovery.

const TOTAL_SECONDS: float = 1.75
const PULSE_SECONDS: float = 0.12
const LIGHT_DIM: float = 0.15
const FLASHLIGHT_DIM: float = 0.08
const DUCK_DB: float = -18.0

@export var payloads: Dictionary[StringName, AudioStream] = {}
@export var visual_target: Node3D
@export var hide_visual_until_snap: bool = true
@export var animation_player: AnimationPlayer
@export var animation_name: StringName = &""
@export var room_lights: Array[Light3D] = []
@export var background_bus: StringName = &"Ambience"
@export_range(0.30, 0.45, 0.01) var recovery_duration: float = 0.38

var _audio: AudioStreamPlayer3D = null
var _tween: Tween = null
var _scare_id: StringName = &""
var _saved_transform: Transform3D
var _saved_visible: bool = true
var _bus_index: int = -1
var _bus_base_db: float = 0.0
var _light_base: Dictionary[Light3D, float] = {}
var _flashlight: SpotLight3D = null
var _flash_base: float = 0.0
var _flash_written: float = -1.0
var _pulsing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	# Run after the player, which rewrites flashlight energy every frame.
	process_priority = 100
	process_physics_priority = 100
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX_Scare" if AudioServer.get_bus_index(&"SFX_Scare") >= 0 else &"Master"
	_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_audio.unit_size = 4.0
	_audio.max_distance = 20.0
	_audio.max_polyphony = 1
	_audio.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(_audio)
	if visual_target != null and hide_visual_until_snap:
		visual_target.visible = false
	set_process(false)
	HorrorDirector.case_reset.connect(cancel_and_restore)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		cancel_and_restore()


func _exit_tree() -> void:
	cancel_and_restore()


func _process(_delta: float) -> void:
	if HorrorDirector.is_ui_blocked():
		cancel_and_restore()
		return
	if _pulsing and is_instance_valid(_flashlight):
		# A value we did not write is the player's new base; avoids compounding.
		if not is_equal_approx(_flashlight.light_energy, _flash_written):
			_flash_base = _flashlight.light_energy
		_flash_written = _flash_base * (1.0 - FLASHLIGHT_DIM)
		_flashlight.light_energy = _flash_written


func is_playing() -> bool:
	return _scare_id != &""


func play(scare_id: StringName, payload_id: StringName, source: Vector3, visual: Vector3, pre_silence: float, base_volume_db: float = -12.0) -> void:
	if is_playing():
		HorrorDirector.abort_localized_scare(scare_id)
		return
	_scare_id = scare_id
	var pre: float = clampf(pre_silence, 0.0, 0.70)
	var hold: float = TOTAL_SECONDS - pre - recovery_duration
	_capture()
	_audio.stream = payloads.get(payload_id)
	_audio.global_position = source
	var reduced: bool = HorrorDirector.reduced_sudden_audio
	_audio.volume_db = base_volume_db - (6.0 if reduced else 0.0)
	_audio.max_db = -9.0 if reduced else -3.0
	set_process(true)

	# No pre-cue means no ducking, so there is nothing to fade back either.
	var duck: bool = pre > 0.0 and _bus_index >= 0
	_tween = create_tween()
	if pre <= 0.0:
		_impact(visual)
	else:
		# Reduced mode fades over the whole pre-cue instead of cutting to silence.
		var fade: float = pre if reduced else minf(0.08, pre)
		if duck:
			_tween.tween_method(_set_bus_db, _bus_base_db, _bus_base_db + DUCK_DB, fade)
			if pre > fade:
				_tween.tween_interval(pre - fade)
		else:
			_tween.tween_interval(pre)
		_tween.tween_callback(_impact.bind(visual))
	_tween.tween_interval(PULSE_SECONDS)
	_tween.tween_callback(_end_pulse)
	_tween.tween_interval(hold - PULSE_SECONDS)
	_tween.tween_callback(_restore_visual)
	if duck:
		_tween.tween_method(_set_bus_db, _bus_base_db + DUCK_DB, _bus_base_db, recovery_duration)
	else:
		_tween.tween_interval(recovery_duration)
	_tween.tween_callback(_complete)


func cancel_and_restore() -> void:
	if not is_playing():
		return
	var id: StringName = _scare_id
	_restore_all()
	HorrorDirector.abort_localized_scare(id)


func _capture() -> void:
	_bus_index = AudioServer.get_bus_index(background_bus)
	if _bus_index >= 0:
		_bus_base_db = AudioServer.get_bus_volume_db(_bus_index)
	if is_instance_valid(visual_target):
		_saved_transform = visual_target.global_transform
		_saved_visible = visual_target.visible


func _impact(visual: Vector3) -> void:
	if is_instance_valid(visual_target):
		visual_target.global_position = visual
		visual_target.visible = true
	if animation_player != null and animation_player.has_animation(animation_name):
		animation_player.play(animation_name)
	if _audio.stream != null:
		_audio.play()
	_light_base.clear()
	for light: Light3D in room_lights:
		if is_instance_valid(light):
			_light_base[light] = light.light_energy
			light.light_energy *= 1.0 - LIGHT_DIM
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player != null:
		_flashlight = player.get_node_or_null(^"Head/Camera3D/FlashlightPivot/SpotLight3D") as SpotLight3D
	_flash_written = -1.0
	_pulsing = true


func _end_pulse() -> void:
	if not _pulsing:
		return
	_pulsing = false
	for light: Light3D in _light_base:
		if is_instance_valid(light):
			light.light_energy = _light_base[light]
	_light_base.clear()
	if is_instance_valid(_flashlight) and is_equal_approx(_flashlight.light_energy, _flash_written):
		_flashlight.light_energy = _flash_base


func _restore_visual() -> void:
	if animation_player != null and animation_player.is_playing():
		animation_player.stop()
	if is_instance_valid(visual_target) and visual_target.is_inside_tree():
		visual_target.global_transform = _saved_transform
		visual_target.visible = _saved_visible


func _restore_all() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	set_process(false)
	_audio.stop()
	_end_pulse()
	_restore_visual()
	if _bus_index >= 0:
		_set_bus_db(_bus_base_db)
	_scare_id = &""


func _set_bus_db(value: float) -> void:
	AudioServer.set_bus_volume_db(_bus_index, value)


func _complete() -> void:
	var id: StringName = _scare_id
	# The impact sound may ring out past the sequence; let it finish.
	_tween = null
	set_process(false)
	_scare_id = &""
	HorrorDirector.finish_localized_scare(id)
