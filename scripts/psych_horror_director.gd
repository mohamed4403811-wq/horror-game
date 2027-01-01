extends Node
## Phase 9E psychological-horror director.
## Six investigation-gated events, each once per run. No damage, no chase,
## no forced movement, and no door locking. The monster stays disabled.

const Lang = preload("res://scripts/lang.gd")
const CaseFile = preload("res://scripts/investigation_manager.gd")
const ScareScript = preload("res://scripts/scare_trigger.gd")
const CRT_SHADER_PATH := "res://shaders/crt_cctv.gdshader"
const TENSION_SHADER_PATH := "res://shaders/psych_tension_overlay.gdshader"

const COOLDOWN_SEC := 8.0
const DUCK_DB := 8.0
const DUCK_FADE_SEC := 0.35
const GLITCH_SEC := 0.8
const SILHOUETTE_SEC := 0.8

const EVENT_ORDER: PackedStringArray = [
	"event_01_nurse",
	"event_02_lock",
	"event_03_cctv",
	"event_04_pen",
	"event_05_doctor",
	"event_06_patient",
]

const ZONE_NAMES: Dictionary = {
	"event_01_nurse": "TriggerEvent01Nurse",
	"event_02_lock": "TriggerEvent02Lock",
	"event_03_cctv": "TriggerEvent03CCTV",
	"event_04_pen": "TriggerEvent04PenClock",
	"event_05_doctor": "TriggerEvent05Doctor",
	"event_06_patient": "TriggerEvent06Patient09",
}

const EVENT_AUDIO: Dictionary = {
	"event_01_nurse": "res://assets/audio/events/event_01_nurse.ogg",
	"event_02_lock": "res://assets/audio/events/event_02_lock.wav",
	"event_03_cctv": "res://assets/audio/events/event_03_cctv_glitch.wav",
	"event_04_pen": "res://assets/audio/events/event_04_pen_clock.wav",
	"event_05_doctor": "res://assets/audio/events/event_05_doctor.ogg",
	"event_06_patient": "res://assets/audio/events/event_06_patient09.ogg",
}

const EVENT_POS: Dictionary = {
	"event_01_nurse": Vector3(-7.60, 2.00, -16.40),
	"event_02_lock": Vector3(7.50, 1.30, -22.30),
	"event_03_cctv": Vector3(7.50, 1.30, -26.20),
	"event_04_pen": Vector3(8.80, 1.30, -9.50),
	"event_05_doctor": Vector3(15.55, 1.50, -14.80),
	"event_06_patient": Vector3(15.00, 1.80, -20.00),
}

const SUBTITLE_AR: Dictionary = {
	"event_01_nurse": "«إنت لسه هنا؟ المفروض تكون مشيت من زمان.»",
	"event_05_doctor": "«مش كل حاجة مكتوبة في سجلات المستشفى حقيقية.»",
	"event_06_patient": "«إنت وصلت... بس السؤال، هتصدق مين؟»",
}

const SUBTITLE_EN: Dictionary = {
	"event_01_nurse": "You're still here? You were supposed to leave a long time ago.",
	"event_05_doctor": "Not everything written in the hospital records is true.",
	"event_06_patient": "You've made it... but the question is, whom will you believe?",
}

var _fired_events: Dictionary = {}
var _occupied: Dictionary = {}
var _active_event_id: String = ""
var _active_time_left: float = 0.0
var _cooldown_left: float = 0.0
var _audio_player: Node = null
var _subtitle_layer: CanvasLayer = null
var _subtitle_label: Label = null
var _subtitle_event: String = ""
var _subtitle_lang: String = ""
var _tension_layer: CanvasLayer = null
var _tension_material: ShaderMaterial = null
var _tension_start: float = 0.0
var _tension_target: float = 0.0
var _tension_elapsed: float = 0.0
var _tension_duration: float = 0.0
var _tension_active: bool = false

var _ambience_base_db: float = 0.0
var _ambience_have_rest: bool = false
var _duck_current: float = 0.0
var _duck_target: float = 0.0
var _duck_hold: float = 0.0
var _duck_releasing: bool = false

var _dim_light: OmniLight3D = null
var _dim_base: float = 0.0
var _dim_time: float = 0.0
var _dim_hold: float = 0.45
var _dim_active: bool = false

var _pulse_glow: OmniLight3D = null
var _pulse_glow_base: float = 0.0
var _pulse_mats: Array[StandardMaterial3D] = []
var _pulse_bases: Array[float] = []
var _pulse_time: float = 0.0
var _pulse_active: bool = false

var _glitch_meshes: Array[MeshInstance3D] = []
var _glitch_originals: Array[Material] = []
var _glitch_mats: Array[StandardMaterial3D] = []
var _crt_meshes: Array[MeshInstance3D] = []
var _crt_materials: Array[ShaderMaterial] = []
var _glitch_left: float = 0.0
var _glitch_elapsed: float = 0.0
var _silhouette: MeshInstance3D = null
var _silhouette_left: float = 0.0
var _suppress_audio_finish: bool = false


func _ready() -> void:
	call_deferred("_initialize_after_world_ready")


func _initialize_after_world_ready() -> void:
	_build_subtitle_layer()
	_build_tension_overlay()
	_bind_zones()
	var case_file := _case()
	if case_file != null and not case_file.investigation_updated.is_connected(_on_investigation_updated):
		case_file.investigation_updated.connect(_on_investigation_updated)


func _exit_tree() -> void:
	_stop_playback_only()
	_clear_subtitle()
	_cancel_dim()
	_cancel_pulse()
	_restore_screens()
	_clear_silhouette()
	_restore_ambience_immediately()
	_reset_tension_immediately()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		if _ending_visible():
			_restore_ambience_immediately()
		_reset_tension_immediately()


func _process(delta: float) -> void:
	if is_modal_interaction_open():
		_reset_tension_immediately()
	else:
		_tick_tension_overlay(delta)
	_tick_duck(delta)
	_tick_dim(delta)
	_tick_pulse(delta)
	_tick_glitch(delta)
	_tick_silhouette(delta)
	_refresh_subtitle_language()
	if _active_event_id != "":
		_active_time_left -= delta
		if _active_time_left <= 0.0:
			_finish_active_event()
		return
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(_cooldown_left - delta, 0.0)
		if _cooldown_left > 0.0:
			return
	if is_modal_interaction_open():
		return
	_try_dispatch()


func is_event_active() -> bool:
	return _active_event_id != ""


func active_event_id() -> String:
	return _active_event_id


func has_fired(event_id: String) -> bool:
	return _fired_events.has(event_id)


func fired_count() -> int:
	return _fired_events.size()


func cooldown_remaining() -> float:
	return _cooldown_left


func subtitle_text() -> String:
	if _subtitle_label == null or not _subtitle_label.visible:
		return ""
	return _subtitle_label.text


func active_audio_bus() -> String:
	if _audio_player == null or not is_instance_valid(_audio_player):
		return ""
	if _audio_player is AudioStreamPlayer3D:
		return (_audio_player as AudioStreamPlayer3D).bus
	if _audio_player is AudioStreamPlayer:
		return (_audio_player as AudioStreamPlayer).bus
	return ""


func active_audio_is_3d() -> bool:
	return _audio_player is AudioStreamPlayer3D


func is_modal_interaction_open() -> bool:
	var tree := get_tree()
	if tree != null and tree.paused:
		return true
	var player := _player()
	if player != null:
		if bool(player.get("_reading_note")) or bool(player.get("_map_open")):
			return true
		if bool(player.get("is_hidden")) or bool(player.get("is_dead")) or bool(player.get("is_won")):
			return true
	var journal := _scene_node("CaseJournal")
	if journal != null and journal.has_method("is_open") and bool(journal.call("is_open")):
		return true
	var terminal := _scene_node("SecurityTerminal")
	if terminal != null and terminal.has_method("is_open") and bool(terminal.call("is_open")):
		return true
	var panel := _scene_node("HiddenSectorPanel")
	if panel != null and panel.has_method("is_log_open") and bool(panel.call("is_log_open")):
		return true
	return _ending_visible()


func _on_investigation_updated() -> void:
	if _case_is_fresh():
		_reset_run_state()
	if _active_event_id != "" or _cooldown_left > 0.0 or is_modal_interaction_open():
		return
	_try_dispatch()


func _case_is_fresh() -> bool:
	var case_file := _case()
	if case_file == null:
		return false
	return case_file.get_discovered_count() == 0 and case_file.get_unlocked_deduction_count() == 0 and not case_file.has_locked_ending()


func _reset_run_state() -> void:
	_fired_events.clear()
	_active_event_id = ""
	_active_time_left = 0.0
	_cooldown_left = 0.0
	_subtitle_event = ""
	_stop_playback_only()
	_clear_subtitle()
	_restore_ambience_immediately()
	_cancel_dim()
	_cancel_pulse()
	_restore_screens()
	_clear_silhouette()
	_reset_tension_immediately()


func _bind_zones() -> void:
	for event_id: String in EVENT_ORDER:
		var zone_name := str(ZONE_NAMES[event_id])
		var zone := get_node_or_null(zone_name) as Area3D
		if zone == null:
			continue
		zone.collision_layer = 0
		zone.collision_mask = 1
		zone.monitoring = true
		zone.monitorable = false
		if bool(zone.get_meta("psych_zone_bound", false)):
			continue
		zone.set_meta("psych_zone_bound", true)
		zone.body_entered.connect(_on_zone_body_entered.bind(event_id))
		zone.body_exited.connect(_on_zone_body_exited.bind(event_id))


func _on_zone_body_entered(body: Node3D, event_id: String) -> void:
	if not _is_player_body(body):
		return
	_occupied[event_id] = true
	if _active_event_id != "" or _cooldown_left > 0.0 or is_modal_interaction_open():
		return
	_try_dispatch()


func _on_zone_body_exited(body: Node3D, event_id: String) -> void:
	if not _is_player_body(body):
		return
	_occupied[event_id] = false


func _try_dispatch() -> void:
	if _active_event_id != "" or _cooldown_left > 0.0 or is_modal_interaction_open():
		return
	if not _can_start_event():
		return
	for event_id: String in EVENT_ORDER:
		if not bool(_occupied.get(event_id, false)):
			continue
		if _fired_events.has(event_id):
			continue
		if not _condition_met(event_id):
			continue
		_start_event(event_id)
		return


func _can_start_event() -> bool:
	return not ScareScript.is_any_scare_active()


func _condition_met(event_id: String) -> bool:
	var case_file := _case()
	if case_file == null:
		return false
	match event_id:
		"event_01_nurse":
			return case_file.has_evidence("note_1")
		"event_02_lock":
			return case_file.has_deduction("timeline_forgery")
		"event_03_cctv":
			return case_file.has_evidence("camera_gap")
		"event_04_pen":
			return case_file.has_evidence("doctor_signature")
		"event_05_doctor":
			return case_file.has_deduction("doctor_culpability")
		"event_06_patient":
			if not case_file.has_evidence("note_3"):
				return false
			if case_file.has_locked_ending():
				return true
			return _other_event_fired("event_06_patient")
		_:
			return false


func _other_event_fired(except_id: String) -> bool:
	for event_id: String in EVENT_ORDER:
		if event_id == except_id:
			continue
		if _fired_events.has(event_id):
			return true
	return false


func _start_event(event_id: String) -> void:
	if _fired_events.has(event_id) or _active_event_id != "":
		return
	if not _can_start_event():
		return
	_fired_events[event_id] = true
	_active_event_id = event_id
	_play_event_audio(event_id)
	_show_subtitle(event_id)
	_play_event_visual(event_id)
	_tween_tension(0.50 if event_id == "event_02_lock" or event_id == "event_03_cctv" else 0.42, 0.22)
	if _is_voice(event_id):
		_begin_duck(-1.0)
	elif event_id == "event_02_lock":
		_begin_duck(0.7)


func _play_event_audio(event_id: String) -> void:
	var path := str(EVENT_AUDIO[event_id])
	var stream := _load_stream(path)
	var bus_name := "EventVoice" if _is_voice(event_id) else "EventSFX"
	if stream == null:
		_active_time_left = 0.8
		return
	var length := stream.get_length()
	_active_time_left = maxf(length, 0.45)
	var raw_pos: Variant = EVENT_POS[event_id]
	var pos := raw_pos as Vector3
	_play_stream(stream, pos, bus_name)


func _load_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is AudioStream:
		return res as AudioStream
	return null


func _play_stream(stream: AudioStream, pos: Vector3, bus_name: String) -> void:
	_stop_playback_only()
	if _channel_count(stream) <= 1:
		var player3d := AudioStreamPlayer3D.new()
		player3d.name = "PsychEventAudio"
		player3d.stream = stream
		player3d.bus = bus_name
		player3d.max_distance = 16.0
		player3d.unit_size = 3.0
		player3d.volume_db = -2.0
		add_child(player3d)
		player3d.global_position = pos
		player3d.finished.connect(_on_event_audio_finished)
		_suppress_audio_finish = true
		player3d.play()
		_suppress_audio_finish = false
		_audio_player = player3d
		return
	var player2d := AudioStreamPlayer.new()
	player2d.name = "PsychEventAudio"
	player2d.stream = stream
	player2d.bus = bus_name
	player2d.volume_db = -2.0
	add_child(player2d)
	player2d.finished.connect(_on_event_audio_finished)
	_suppress_audio_finish = true
	player2d.play()
	_suppress_audio_finish = false
	_audio_player = player2d


func _channel_count(stream: AudioStream) -> int:
	if stream is AudioStreamWAV:
		return 2 if (stream as AudioStreamWAV).stereo else 1
	if stream is AudioStreamMP3:
		return 2 if (stream as AudioStreamMP3).stereo else 1
	var path := stream.resource_path
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 2
	var data := file.get_buffer(mini(4096, int(file.get_length())))
	file.close()
	var marker := "vorbis".to_utf8_buffer()
	var idx := _index_of_bytes(data, marker)
	if idx <= 0 or data[idx - 1] != 1:
		return 2
	var channel_index := idx + 10
	if channel_index >= data.size():
		return 2
	return int(data[channel_index])


func _index_of_bytes(data: PackedByteArray, needle: PackedByteArray) -> int:
	if needle.is_empty() or data.size() < needle.size():
		return -1
	var last := data.size() - needle.size()
	for start in range(last + 1):
		var matched := true
		for offset in needle.size():
			if data[start + offset] != needle[offset]:
				matched = false
				break
		if matched:
			return start
	return -1


func _on_event_audio_finished() -> void:
	if _suppress_audio_finish:
		return
	_finish_active_event()


func _finish_active_event() -> void:
	if _active_event_id == "":
		return
	_active_event_id = ""
	_active_time_left = 0.0
	_subtitle_event = ""
	_stop_playback_only()
	_clear_subtitle()
	_release_duck()
	_tween_tension(0.0, 0.45)
	_cooldown_left = COOLDOWN_SEC


func _stop_playback_only() -> void:
	if _audio_player == null or not is_instance_valid(_audio_player):
		_audio_player = null
		return
	if _audio_player is AudioStreamPlayer3D:
		var spatial := _audio_player as AudioStreamPlayer3D
		if spatial.finished.is_connected(_on_event_audio_finished):
			spatial.finished.disconnect(_on_event_audio_finished)
		spatial.stop()
		spatial.stream = null
	elif _audio_player is AudioStreamPlayer:
		var flat := _audio_player as AudioStreamPlayer
		if flat.finished.is_connected(_on_event_audio_finished):
			flat.finished.disconnect(_on_event_audio_finished)
		flat.stop()
		flat.stream = null
	_audio_player.queue_free()
	_audio_player = null


func _is_voice(event_id: String) -> bool:
	return event_id == "event_01_nurse" or event_id == "event_05_doctor" or event_id == "event_06_patient"


func _play_event_visual(event_id: String) -> void:
	match event_id:
		"event_01_nurse":
			_flicker_exam_light()
			_shake(0.015)
		"event_02_lock":
			_begin_dim_path("HospitalProps/SecurityConsole/MonitorGlow", 0.42)
		"event_03_cctv":
			_begin_screen_glitch()
		"event_04_pen":
			_begin_dim_path("HospitalProps/DoctorOffice/DeskLampLight", 0.36)
		"event_05_doctor":
			_begin_panel_pulse()
		"event_06_patient":
			_play_patient_visual()
		_:
			pass


func _flicker_exam_light() -> void:
	var world := _world()
	if world == null:
		return
	var light := world.get_node_or_null("ExamFlickerLight")
	if light != null and light.has_method("trigger_soft_flicker"):
		light.call("trigger_soft_flicker", 0.9)


func _play_patient_visual() -> void:
	# Leave the exit gate alone. Do not override emergency lamps while the ward is dark.
	if _blackout_active():
		_shake(0.016)
		return
	_shake(0.018)


func _shake(amount: float) -> void:
	var player := _player()
	if player == null or not player.has_method("trigger_camera_shake"):
		return
	player.call("trigger_camera_shake", minf(amount, 0.02))


func _begin_dim_path(path: String, hold: float) -> void:
	var world := _world()
	if world == null:
		return
	var node := world.get_node_or_null(path)
	if not (node is OmniLight3D):
		return
	_cancel_dim()
	_dim_light = node as OmniLight3D
	_dim_base = _dim_light.light_energy
	_dim_time = 0.0
	_dim_hold = hold
	_dim_active = true


func _tick_dim(delta: float) -> void:
	if not _dim_active or _dim_light == null or not is_instance_valid(_dim_light):
		_dim_active = false
		return
	_dim_time += delta
	var fade_in := 0.12
	var fade_out := 0.28
	var low := _dim_base * 0.18
	if _dim_time >= fade_in + _dim_hold + fade_out:
		_dim_light.light_energy = _dim_base
		_dim_active = false
		return
	if _dim_time < fade_in:
		_dim_light.light_energy = lerpf(_dim_base, low, _dim_time / fade_in)
	elif _dim_time < fade_in + _dim_hold:
		_dim_light.light_energy = low
	else:
		var out_u := (_dim_time - fade_in - _dim_hold) / fade_out
		_dim_light.light_energy = lerpf(low, _dim_base, out_u)


func _cancel_dim() -> void:
	if _dim_active and _dim_light != null and is_instance_valid(_dim_light):
		_dim_light.light_energy = _dim_base
	_dim_active = false
	_dim_light = null


func _begin_screen_glitch() -> void:
	_restore_screens()
	_clear_silhouette()
	var world := _world()
	if world == null:
		return
	var console := world.get_node_or_null("HospitalProps/SecurityConsole")
	if console == null:
		return
	for index in range(3):
		var mesh := console.get_node_or_null("Screen%d" % index) as MeshInstance3D
		if mesh == null:
			continue
		var original: Material = mesh.material_override
		if original is ShaderMaterial:
			var shader_material := original as ShaderMaterial
			if shader_material.shader != null and shader_material.shader.resource_path == CRT_SHADER_PATH:
				_crt_meshes.append(mesh)
				_crt_materials.append(shader_material)
				shader_material.set_shader_parameter("glitch_intensity", 0.001)
				shader_material.set_shader_parameter("silhouette_alpha", 0.001 if index == 1 else 0.0)
			continue
		if original == null:
			original = StandardMaterial3D.new()
		var dup := _duplicate_standard(mesh)
		if dup == null:
			continue
		_glitch_meshes.append(mesh)
		_glitch_originals.append(original)
		_glitch_mats.append(dup)
	_glitch_left = GLITCH_SEC
	if not _glitch_mats.is_empty():
		var fallback_screen := console.get_node_or_null("Screen1") as MeshInstance3D
		if fallback_screen != null and not (fallback_screen.material_override is ShaderMaterial):
			_spawn_silhouette(fallback_screen)
	if not _crt_materials.is_empty():
		_glitch_left = GLITCH_SEC
		_glitch_elapsed = 0.0


func _duplicate_standard(mesh: MeshInstance3D) -> StandardMaterial3D:
	var current: Material = mesh.material_override
	var dup: StandardMaterial3D
	if current is StandardMaterial3D:
		dup = (current as StandardMaterial3D).duplicate() as StandardMaterial3D
	else:
		dup = StandardMaterial3D.new()
		dup.albedo_color = Color(0.04, 0.08, 0.08, 1.0)
	dup.emission_enabled = true
	mesh.material_override = dup
	return dup


func _tick_glitch(delta: float) -> void:
	if _glitch_left <= 0.0:
		return
	_glitch_left = maxf(_glitch_left - delta, 0.0)
	_glitch_elapsed = minf(_glitch_elapsed + delta, GLITCH_SEC)
	var progress := clampf(_glitch_elapsed / GLITCH_SEC, 0.0, 1.0)
	var envelope := progress * 2.0 if progress < 0.5 else (1.0 - progress) * 2.0
	for index in _crt_materials.size():
		var material := _crt_materials[index]
		if material == null or not is_instance_valid(material):
			continue
		material.set_shader_parameter("glitch_intensity", 0.85 * envelope)
		material.set_shader_parameter("silhouette_alpha", 0.90 * envelope if index == 1 else 0.0)
	var flick := 0.15 + 0.85 * absf(sin(_glitch_left * 46.0))
	for mat: StandardMaterial3D in _glitch_mats:
		if mat == null:
			continue
		mat.albedo_color = Color(0.02, 0.02, 0.025).lerp(Color(0.72, 0.76, 0.74), flick)
		mat.emission = Color(0.62, 0.68, 0.66)
		mat.emission_energy_multiplier = flick * 1.5
	if _glitch_left <= 0.0:
		_restore_screens()


func _restore_screens() -> void:
	for material: ShaderMaterial in _crt_materials:
		if material != null and is_instance_valid(material):
			material.set_shader_parameter("glitch_intensity", 0.0)
			material.set_shader_parameter("silhouette_alpha", 0.0)
	_crt_meshes.clear()
	_crt_materials.clear()
	for index in _glitch_meshes.size():
		var mesh := _glitch_meshes[index]
		if is_instance_valid(mesh):
			mesh.material_override = _glitch_originals[index]
	_glitch_meshes.clear()
	_glitch_originals.clear()
	_glitch_mats.clear()
	_glitch_left = 0.0
	_glitch_elapsed = 0.0


func _spawn_silhouette(screen: MeshInstance3D) -> void:
	var sil := MeshInstance3D.new()
	sil.name = "PsychFlatSilhouette"
	var box := BoxMesh.new()
	box.size = Vector3(0.08, 0.18, 0.003)
	sil.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.012, 0.012, 0.015, 1.0)
	sil.material_override = mat
	sil.position = Vector3(0.0, -0.01, 0.012)
	screen.add_child(sil)
	_silhouette = sil
	_silhouette_left = SILHOUETTE_SEC


func _tick_silhouette(delta: float) -> void:
	if _silhouette_left <= 0.0:
		return
	_silhouette_left = maxf(_silhouette_left - delta, 0.0)
	if _silhouette_left <= 0.0:
		_clear_silhouette()


func _clear_silhouette() -> void:
	_silhouette_left = 0.0
	if _silhouette != null and is_instance_valid(_silhouette):
		var parent := _silhouette.get_parent()
		if parent != null:
			parent.remove_child(_silhouette)
		_silhouette.free()
	_silhouette = null


func _begin_panel_pulse() -> void:
	_cancel_pulse()
	var world := _world()
	if world == null:
		return
	var panel := world.get_node_or_null("HospitalProps/ElectricalPanelS09")
	if panel == null:
		return
	var glow := panel.get_node_or_null("IndicatorGlow") as OmniLight3D
	if glow != null:
		_pulse_glow = glow
		_pulse_glow_base = glow.light_energy
	for led_name: String in ["Led0", "Led1"]:
		var mesh := panel.get_node_or_null(led_name) as MeshInstance3D
		if mesh == null:
			continue
		var dup := _duplicate_standard(mesh)
		if dup == null:
			continue
		_pulse_mats.append(dup)
		_pulse_bases.append(dup.emission_energy_multiplier)
	_pulse_time = 0.0
	_pulse_active = true


func _tick_pulse(delta: float) -> void:
	if not _pulse_active:
		return
	_pulse_time += delta
	var period := 0.28
	var total := period * 2.0
	if _pulse_time >= total:
		_cancel_pulse()
		return
	var phase := fmod(_pulse_time, period) / period
	var wave := sin(phase * PI)
	if _pulse_glow != null and is_instance_valid(_pulse_glow):
		_pulse_glow.light_energy = _pulse_glow_base + 0.28 * wave
	for index in _pulse_mats.size():
		var mat := _pulse_mats[index]
		if mat == null:
			continue
		mat.emission_energy_multiplier = _pulse_bases[index] + 1.1 * wave


func _cancel_pulse() -> void:
	if _pulse_glow != null and is_instance_valid(_pulse_glow):
		_pulse_glow.light_energy = _pulse_glow_base
	for index in _pulse_mats.size():
		var mat := _pulse_mats[index]
		if mat != null:
			mat.emission_energy_multiplier = _pulse_bases[index]
	_pulse_glow = null
	_pulse_mats.clear()
	_pulse_bases.clear()
	_pulse_active = false


func _begin_duck(hold_seconds: float) -> void:
	var idx := AudioServer.get_bus_index("Ambience")
	if idx == -1:
		return
	if not _ambience_have_rest:
		_ambience_base_db = AudioServer.get_bus_volume_db(idx)
		_duck_current = _ambience_base_db
		_ambience_have_rest = true
	_duck_target = _ambience_base_db - DUCK_DB
	_duck_hold = hold_seconds
	_duck_releasing = false


func _release_duck() -> void:
	if not _ambience_have_rest:
		return
	_duck_releasing = true
	_duck_hold = 0.0
	_duck_target = _ambience_base_db


func _restore_ambience_immediately() -> void:
	var idx := AudioServer.get_bus_index("Ambience")
	if _ambience_have_rest and idx != -1:
		AudioServer.set_bus_volume_db(idx, _ambience_base_db)
	_duck_current = _ambience_base_db
	_duck_target = _ambience_base_db
	_duck_hold = 0.0
	_duck_releasing = false
	_ambience_have_rest = false


func _tick_duck(delta: float) -> void:
	if not _ambience_have_rest:
		return
	var idx := AudioServer.get_bus_index("Ambience")
	if idx == -1:
		return
	if _duck_hold > 0.0 and not _duck_releasing:
		_duck_hold = maxf(_duck_hold - delta, 0.0)
		if _duck_hold <= 0.0:
			_release_duck()
	var step := (DUCK_DB / DUCK_FADE_SEC) * delta
	_duck_current = move_toward(_duck_current, _duck_target, step)
	AudioServer.set_bus_volume_db(idx, _duck_current)
	if _duck_releasing and absf(_duck_current - _ambience_base_db) <= 0.05:
		AudioServer.set_bus_volume_db(idx, _ambience_base_db)
		_ambience_have_rest = false
		_duck_releasing = false


func _build_subtitle_layer() -> void:
	if _subtitle_layer != null:
		return
	_subtitle_layer = CanvasLayer.new()
	_subtitle_layer.name = "PsychSubtitleLayer"
	_subtitle_layer.layer = 50
	add_child(_subtitle_layer)
	_subtitle_label = Label.new()
	_subtitle_label.name = "PsychSubtitle"
	_subtitle_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_label.offset_left = 72.0
	_subtitle_label.offset_right = -72.0
	_subtitle_label.offset_top = -168.0
	_subtitle_label.offset_bottom = -108.0
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.add_theme_font_size_override("font_size", 22)
	_subtitle_label.add_theme_color_override("font_color", Color(0.94, 0.93, 0.88, 0.96))
	_subtitle_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_subtitle_label.add_theme_constant_override("outline_size", 6)
	_subtitle_label.visible = false
	_subtitle_layer.add_child(_subtitle_label)


func _build_tension_overlay() -> void:
	if not ResourceLoader.exists(TENSION_SHADER_PATH):
		return
	var shader := ResourceLoader.load(TENSION_SHADER_PATH) as Shader
	if shader == null:
		return
	_tension_layer = CanvasLayer.new()
	_tension_layer.name = "PsychTensionLayer"
	_tension_layer.layer = 5
	add_child(_tension_layer)
	var overlay := ColorRect.new()
	overlay.name = "PsychTensionOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tension_material = ShaderMaterial.new()
	_tension_material.shader = shader
	_tension_material.set_shader_parameter("tension_level", 0.0)
	overlay.material = _tension_material
	_tension_layer.add_child(overlay)


func _tween_tension(target: float, duration: float) -> void:
	if _tension_material == null:
		return
	_tension_start = float(_tension_material.get_shader_parameter("tension_level"))
	_tension_target = target
	_tension_elapsed = 0.0
	_tension_duration = maxf(duration, 0.001)
	_tension_active = true


func _set_tension_level(value: float) -> void:
	if _tension_material != null:
		_tension_material.set_shader_parameter("tension_level", value)


func _tick_tension_overlay(delta: float) -> void:
	if not _tension_active:
		return
	_tension_elapsed = minf(_tension_elapsed + delta, _tension_duration)
	var progress := clampf(_tension_elapsed / _tension_duration, 0.0, 1.0)
	var eased := progress * progress * (3.0 - 2.0 * progress)
	_set_tension_level(lerpf(_tension_start, _tension_target, eased))
	if _tension_elapsed >= _tension_duration:
		_tension_active = false
		_set_tension_level(_tension_target)


func _reset_tension_immediately() -> void:
	_tension_active = false
	_tension_start = 0.0
	_tension_target = 0.0
	_tension_elapsed = 0.0
	_tension_duration = 0.0
	_set_tension_level(0.0)


func _show_subtitle(event_id: String) -> void:
	_subtitle_event = event_id
	if _subtitle_label == null:
		return
	var ar := str(SUBTITLE_AR.get(event_id, ""))
	var en := str(SUBTITLE_EN.get(event_id, ""))
	if ar.is_empty() and en.is_empty():
		_clear_subtitle()
		return
	Lang.ensure_loaded()
	var rtl := Lang.is_rtl()
	_subtitle_lang = Lang.current_lang
	_subtitle_label.text = ar if rtl else en
	_subtitle_label.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	_subtitle_label.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.visible = true


func _refresh_subtitle_language() -> void:
	if _subtitle_event == "" or _subtitle_label == null or not _subtitle_label.visible:
		return
	Lang.ensure_loaded()
	if Lang.current_lang == _subtitle_lang:
		return
	_show_subtitle(_subtitle_event)


func _clear_subtitle() -> void:
	if _subtitle_label == null:
		return
	_subtitle_label.visible = false
	_subtitle_label.text = ""


func _blackout_active() -> bool:
	var world := _world()
	if world == null or not world.has_method("is_blackout_active"):
		return false
	return bool(world.call("is_blackout_active"))


func _world() -> Node:
	return get_parent()


func _player() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	var grouped := tree.get_first_node_in_group("player")
	if grouped != null:
		return grouped
	var world := _world()
	if world == null:
		return null
	return world.get_node_or_null("Player")


func _scene_node(node_name: String) -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	if tree.current_scene != null:
		var direct := tree.current_scene.get_node_or_null(node_name)
		if direct != null:
			return direct
	if tree.root == null:
		return null
	return tree.root.find_child(node_name, true, false)


func _ending_visible() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var nodes: Array[Node] = tree.get_nodes_in_group("ending_screen")
	for node: Node in nodes:
		if node is CanvasLayer and (node as CanvasLayer).visible:
			return true
		if node is CanvasItem and (node as CanvasItem).visible:
			return true
	return false


func _case() -> CaseFile:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return null
	var node := tree.root.get_node_or_null("InvestigationManager")
	if node is CaseFile:
		return node as CaseFile
	return null


func _is_player_body(body: Node) -> bool:
	return body.is_in_group("player") or body.name == "Player"
