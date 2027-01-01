extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")
const LORE_TAPE_BUS: StringName = &"LoreTape"
const VOICE_EXTENSIONS: PackedStringArray = ["ogg", "wav", "mp3"]

@export_range(1, 4, 1) var note_id: int = 1

var _active_player: Node3D = null
var _canvas: CanvasLayer = null
var _panel: Control = null
var _is_open: bool = false
var _is_closing: bool = false
var _voice_player: AudioStreamPlayer = null


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false
	set_process(true)
	set_process_input(true)
	_build_paper()


func _exit_tree() -> void:
	_stop_voiceover()


func _process(_delta: float) -> void:
	if not _is_open or not is_instance_valid(_active_player):
		return
	if bool(_active_player.get("is_dead")) or bool(_active_player.get("is_won")):
		_close_for_terminal_state()


func _build_paper() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.48, 0.62, 0.055)
	shape.shape = box
	shape.position = Vector3(0.0, 1.02, 0.0)
	add_child(shape)

	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.72, 0.69, 0.58, 1.0)
	paper_mat.roughness = 0.94
	paper_mat.emission_enabled = true
	paper_mat.emission = Color(0.11, 0.095, 0.065, 1.0)
	paper_mat.emission_energy_multiplier = 0.22

	var sheet := MeshInstance3D.new()
	var sheet_mesh := BoxMesh.new()
	sheet_mesh.size = Vector3(0.44, 0.58, 0.025)
	sheet.mesh = sheet_mesh
	sheet.material_override = paper_mat
	sheet.position = Vector3(0.0, 1.02, 0.0)
	add_child(sheet)

	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_color = Color(0.16, 0.12, 0.09, 1.0)
	ink_mat.emission_enabled = true
	ink_mat.emission = Color(0.025, 0.018, 0.012, 1.0)
	ink_mat.emission_energy_multiplier = 0.18
	for line_index: int in range(5):
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.31 if line_index < 4 else 0.19, 0.009, 0.004)
		line.mesh = line_mesh
		line.material_override = ink_mat
		line.position = Vector3(-0.015, 1.19 - float(line_index) * 0.075, -0.015)
		add_child(line)


func get_prompt(_player: Node3D) -> String:
	var note_data: Dictionary = _note_copy()
	var title_text: String = str(note_data.get("title", ""))
	if title_text.is_empty():
		return ""
	return Lang.t("read_note") % title_text


func interact(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	if _is_open:
		_begin_close()
		return
	if player.get("_reading_note") == true:
		return
	_active_player = player
	_play_paper_sound()
	_open_reader()


func _play_paper_sound() -> void:
	var stream: AudioStream = HorrorSFX.load_audio_by_name("paper")
	if stream == null:
		stream = HorrorSFX.create_paper_sound()
	var sound := AudioStreamPlayer3D.new()
	sound.stream = stream
	sound.volume_db = -8.0
	sound.max_distance = 12.0
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()


func _open_reader() -> void:
	if not is_instance_valid(_active_player):
		return
	var note_data: Dictionary = _note_copy()
	var title_text: String = str(note_data.get("title", ""))
	var body_text: String = str(note_data.get("body", ""))
	if title_text.is_empty() or body_text.is_empty():
		_active_player = null
		return

	_active_player.set("_reading_note", true)
	_active_player.set("_current_interactable", null)
	_active_player.set("current_noise_level", 0.0)

	_canvas = CanvasLayer.new()
	_canvas.name = "WARD9LoreReader"
	_canvas.layer = 30
	_canvas.visible = true
	_active_player.add_child(_canvas)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.02, 0.03, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_child(backdrop)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -330.0
	card.offset_top = -220.0
	card.offset_right = 330.0
	card.offset_bottom = 220.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.055, 0.065, 0.98)
	style.border_color = Color(0.42, 0.34, 0.22, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	style.content_margin_top = 30.0
	style.content_margin_bottom = 26.0
	card.add_theme_stylebox_override("panel", style)
	backdrop.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 22)
	card.add_child(content)

	var heading := Label.new()
	heading.text = title_text
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 25)
	heading.add_theme_color_override("font_color", Color(0.83, 0.72, 0.49, 1.0))
	content.add_child(heading)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.35, 0.29, 0.2, 0.8)
	content.add_child(divider)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 19)
	body.add_theme_color_override("font_color", Color(0.78, 0.81, 0.8, 1.0))
	content.add_child(body)

	var close_hint := Label.new()
	close_hint.text = Lang.t("close_note")
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_hint.add_theme_font_size_override("font_size", 15)
	close_hint.add_theme_color_override("font_color", Color(0.55, 0.59, 0.58, 1.0))
	content.add_child(close_hint)

	var rtl := Lang.is_rtl()
	var direction := Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	var layout := Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	card.layout_direction = layout
	content.layout_direction = layout
	var labels: Array[Label] = [heading, body, close_hint]
	for label: Label in labels:
		label.layout_direction = layout
		label.text_direction = direction
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_panel = backdrop
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_is_open = true
	_is_closing = false
	backdrop.modulate.a = 0.0
	var fade_in: Tween = create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(backdrop, "modulate:a", 1.0, 0.2)
	_play_voiceover()
	_register_case_evidence()


func _input(event: InputEvent) -> void:
	if not _is_open or _is_closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E or event.physical_keycode == KEY_ESCAPE:
			_begin_close()
			get_viewport().set_input_as_handled()


func _begin_close() -> void:
	close_note()


func close_note() -> void:
	_stop_voiceover()
	if not _is_open or _is_closing:
		return
	_is_closing = true
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fade_out: Tween = create_tween()
		fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_out.tween_property(_panel, "modulate:a", 0.0, 0.16)
		fade_out.tween_callback(_finish_close)
	else:
		_finish_close()


func _close_for_terminal_state() -> void:
	_stop_voiceover()
	_is_closing = true
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_canvas):
		_canvas.visible = false
	_finish_close()


func _finish_close() -> void:
	_is_open = false
	_is_closing = false
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_active_player):
		_active_player.set("_reading_note", false)
	if is_instance_valid(_canvas):
		_canvas.visible = false
		_canvas.queue_free()
	_canvas = null
	_panel = null
	_active_player = null


func _play_voiceover() -> void:
	var audio_path: String = _find_voiceover_path()
	if audio_path.is_empty():
		return
	var loaded: Resource = ResourceLoader.load(audio_path)
	if loaded == null or not (loaded is AudioStream):
		return
	var stream: AudioStream = loaded as AudioStream
	if stream == null:
		return
	_ensure_lore_tape_bus()
	var player: AudioStreamPlayer = _ensure_voice_player()
	player.stream = stream
	player.play()


func _find_voiceover_path() -> String:
	var stem: String = "res://assets/audio/lore/note_" + str(note_id) + "."
	for extension: String in VOICE_EXTENSIONS:
		var audio_path: String = stem + extension
		if ResourceLoader.exists(audio_path):
			return audio_path
	return ""


func _ensure_voice_player() -> AudioStreamPlayer:
	if is_instance_valid(_voice_player):
		_voice_player.bus = LORE_TAPE_BUS
		return _voice_player
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "LoreVoice"
	player.bus = LORE_TAPE_BUS
	add_child(player)
	_voice_player = player
	return player


func _ensure_lore_tape_bus() -> void:
	if AudioServer.get_bus_index("LoreTape") != -1:
		return
	var bus_index: int = AudioServer.bus_count
	AudioServer.add_bus(bus_index)
	AudioServer.set_bus_name(bus_index, "LoreTape")
	AudioServer.set_bus_send(bus_index, &"Master")

	var high_pass: AudioEffectHighPassFilter = AudioEffectHighPassFilter.new()
	high_pass.cutoff_hz = 280.0
	AudioServer.add_bus_effect(bus_index, high_pass)

	var low_pass: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	low_pass.cutoff_hz = 3400.0
	AudioServer.add_bus_effect(bus_index, low_pass)

	var grit: AudioEffectDistortion = AudioEffectDistortion.new()
	grit.mode = AudioEffectDistortion.MODE_OVERDRIVE
	grit.drive = 0.12
	AudioServer.add_bus_effect(bus_index, grit)

	var room: AudioEffectReverb = AudioEffectReverb.new()
	room.wet = 0.18
	room.room_size = 0.35
	AudioServer.add_bus_effect(bus_index, room)


func _stop_voiceover() -> void:
	if not is_instance_valid(_voice_player):
		return
	_voice_player.stop()


func _note_copy() -> Dictionary:
	var fallback: Dictionary = Lang.ward9_note(note_id)
	var tree := get_tree()
	if tree == null or tree.root == null:
		return fallback
	var manager := tree.root.get_node_or_null("InvestigationManager")
	if manager == null or not manager.has_method("get_evidence_display"):
		return fallback
	var raw: Variant = manager.call("get_evidence_display", "note_%d" % note_id)
	if not (raw is Dictionary):
		return fallback
	var spec: Dictionary = raw
	if spec.is_empty():
		return fallback
	var use_ar := Lang.is_rtl()
	var title_text := str(spec["title_ar"] if use_ar else spec["title_en"])
	var body_text := str(spec["clue_ar"] if use_ar else spec["clue_en"])
	if title_text.is_empty() or body_text.is_empty():
		return fallback
	return {"title": title_text, "body": body_text}


func _register_case_evidence() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var manager := tree.root.get_node_or_null("InvestigationManager")
	if manager == null or not manager.has_method("discover_evidence"):
		return
	manager.call("discover_evidence", "note_%d" % note_id)
