extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

@export var evidence_id: String = ""

var _active_player: Node3D = null
var _canvas: CanvasLayer = null
var _panel: Control = null
var _is_open: bool = false
var _is_closing: bool = false
var _paused_by_reader: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group(&"evidence_item")
	set_process(true)
	set_process_input(true)
	_build_prop()


func _exit_tree() -> void:
	if not _paused_by_reader:
		return
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	_paused_by_reader = false


func is_document_open() -> bool:
	return _is_open


func _process(_delta: float) -> void:
	if not _is_open or not is_instance_valid(_active_player):
		return
	if bool(_active_player.get("is_dead")) or bool(_active_player.get("is_won")):
		_close_for_terminal_state()


func get_prompt(_player: Node3D) -> String:
	var copy := _display_copy()
	var title_text := str(copy.get("title", ""))
	if title_text.is_empty():
		return ""
	return Lang.t("read_note") % title_text


func interact(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	if _is_open:
		_begin_close()
		return
	if _blocked(player):
		return
	var copy := _display_copy()
	if str(copy.get("title", "")).is_empty() or str(copy.get("body", "")).is_empty():
		return
	_active_player = player
	_play_paper_sound()
	_open_reader(copy)


func _build_prop() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.7, 0.08)
	shape.shape = box
	shape.position = Vector3(0.0, 1.08, 0.0)
	add_child(shape)

	var kind := evidence_id
	if kind == "camera_gap":
		_build_binder()
	elif kind == "doctor_signature":
		_build_folder()
	elif kind == "electric_plan":
		_build_panel()
	else:
		_build_clipboard()
	_add_cue_light()


func _build_clipboard() -> void:
	var board := _mat(Color(0.18, 0.13, 0.09, 1.0), Color(0.12, 0.08, 0.04), 0.25, 0.55)
	var paper := _mat(Color(0.72, 0.68, 0.56, 1.0), Color(0.22, 0.18, 0.1), 0.45, 0.92)
	var clip := _mat(Color(0.45, 0.46, 0.48, 1.0), Color(0.2, 0.2, 0.18), 0.35, 0.4)
	_add_box(Vector3(0.0, 1.08, 0.012), Vector3(0.42, 0.58, 0.02), board)
	_add_box(Vector3(0.0, 1.06, -0.004), Vector3(0.34, 0.46, 0.008), paper)
	_add_box(Vector3(0.0, 1.32, -0.01), Vector3(0.16, 0.05, 0.012), clip)


func _build_binder() -> void:
	var cover := _mat(Color(0.08, 0.09, 0.11, 1.0), Color(0.05, 0.02, 0.02), 0.3, 0.62)
	var page := _mat(Color(0.62, 0.6, 0.54, 1.0), Color(0.16, 0.14, 0.1), 0.35, 0.9)
	var led := _mat(Color(0.45, 0.05, 0.04, 1.0), Color(0.85, 0.08, 0.05), 1.1, 0.35)
	_add_box(Vector3(0.0, 1.08, 0.01), Vector3(0.4, 0.52, 0.045), cover)
	_add_box(Vector3(0.03, 1.08, -0.016), Vector3(0.3, 0.44, 0.008), page)
	_add_box(Vector3(-0.14, 1.28, -0.02), Vector3(0.045, 0.045, 0.012), led)


func _build_folder() -> void:
	var folder := _mat(Color(0.55, 0.42, 0.24, 1.0), Color(0.2, 0.12, 0.05), 0.4, 0.78)
	var sheet := _mat(Color(0.78, 0.74, 0.64, 1.0), Color(0.18, 0.15, 0.09), 0.32, 0.9)
	_add_box(Vector3(0.02, 1.02, 0.012), Vector3(0.46, 0.34, 0.02), folder)
	_add_box(Vector3(-0.03, 1.14, 0.0), Vector3(0.44, 0.32, 0.016), folder)
	_add_box(Vector3(0.0, 1.2, -0.012), Vector3(0.36, 0.22, 0.006), sheet)


func _build_panel() -> void:
	var metal := _mat(Color(0.16, 0.17, 0.18, 1.0), Color(0.08, 0.07, 0.04), 0.22, 0.48)
	var amber := _mat(Color(0.45, 0.28, 0.08, 1.0), Color(0.95, 0.55, 0.12), 0.85, 0.4)
	var ink := _mat(Color(0.1, 0.11, 0.12, 1.0), Color(0.15, 0.12, 0.05), 0.2, 0.7)
	_add_box(Vector3(0.0, 1.15, 0.02), Vector3(0.52, 0.7, 0.06), metal)
	_add_box(Vector3(0.0, 1.22, -0.016), Vector3(0.38, 0.42, 0.008), ink)
	_add_box(Vector3(-0.16, 0.82, -0.02), Vector3(0.08, 0.035, 0.01), amber)
	_add_box(Vector3(0.0, 0.82, -0.02), Vector3(0.08, 0.035, 0.01), amber)
	_add_box(Vector3(0.16, 0.82, -0.02), Vector3(0.08, 0.035, 0.01), amber)


func _add_cue_light() -> void:
	var glow := OmniLight3D.new()
	glow.shadow_enabled = false
	glow.light_color = Color(0.85, 0.62, 0.32, 1.0)
	glow.light_energy = 0.24
	glow.omni_range = 1.45
	glow.omni_attenuation = 1.6
	glow.position = Vector3(0.0, 1.1, -0.16)
	add_child(glow)


func _mat(albedo: Color, emission: Color, energy: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = roughness
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = energy
	return material


func _add_box(pos: Vector3, size: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)


func _display_copy() -> Dictionary:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return {}
	var manager := tree.root.get_node_or_null("InvestigationManager")
	if manager == null or not manager.has_method("get_evidence_display"):
		return {}
	var raw: Variant = manager.call("get_evidence_display", evidence_id)
	if not (raw is Dictionary):
		return {}
	var spec: Dictionary = raw
	if spec.is_empty():
		return {}
	var use_ar := Lang.is_rtl()
	return {
		"title": str(spec["title_ar"] if use_ar else spec["title_en"]),
		"tag": str(spec["tag_ar"] if use_ar else spec["tag_en"]),
		"body": str(spec["clue_ar"] if use_ar else spec["clue_en"]),
	}


func _blocked(player: Node) -> bool:
	if bool(player.get("is_dead")) or bool(player.get("is_won")):
		return true
	if bool(player.get("_reading_note")) or bool(player.get("_map_open")):
		return true
	var tree := get_tree()
	if tree != null and tree.paused:
		return true
	if _pause_menu_visible(player):
		return true
	if _journal_open():
		return true
	if _lore_reader_open():
		return true
	return _other_document_open()


func _pause_menu_visible(player: Node) -> bool:
	var panel: Variant = player.get("_pause_panel")
	if panel is CanvasItem:
		return (panel as CanvasItem).visible
	return false


func _journal_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var journal := tree.current_scene.get_node_or_null("CaseJournal")
	if journal == null or not journal.has_method(&"is_open"):
		return false
	var state: Variant = journal.call(&"is_open")
	return state is bool and state


func _lore_reader_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return false
	var reader := tree.root.find_child("WARD9LoreReader", true, false)
	if reader is CanvasLayer:
		return (reader as CanvasLayer).visible
	if reader is CanvasItem:
		return (reader as CanvasItem).visible
	return false


func _other_document_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var nodes: Array[Node] = tree.get_nodes_in_group(&"evidence_item")
	for node: Node in nodes:
		if node == self or not node.has_method(&"is_document_open"):
			continue
		var state: Variant = node.call(&"is_document_open")
		if state is bool and state:
			return true
	return false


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


func _open_reader(copy: Dictionary) -> void:
	if not is_instance_valid(_active_player):
		return
	_active_player.set("_reading_note", true)
	_active_player.set("_current_interactable", null)
	_active_player.set("current_noise_level", 0.0)

	_canvas = CanvasLayer.new()
	_canvas.name = "WARD9EvidenceReader"
	_canvas.layer = 32
	_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	_active_player.add_child(_canvas)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.015, 0.012, 0.014, 0.84)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.add_child(backdrop)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -340.0
	card.offset_top = -230.0
	card.offset_right = 340.0
	card.offset_bottom = 230.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.045, 0.05, 0.98)
	style.border_color = Color(0.46, 0.32, 0.16, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 32.0
	style.content_margin_right = 32.0
	style.content_margin_top = 26.0
	style.content_margin_bottom = 22.0
	card.add_theme_stylebox_override("panel", style)
	backdrop.add_child(card)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	card.add_child(content)

	var heading := Label.new()
	heading.text = str(copy.get("title", ""))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", Color(0.86, 0.74, 0.48, 1.0))
	content.add_child(heading)

	var tag := Label.new()
	tag.text = str(copy.get("tag", ""))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.add_theme_font_size_override("font_size", 15)
	tag.add_theme_color_override("font_color", Color(0.74, 0.58, 0.36, 1.0))
	content.add_child(tag)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.42, 0.28, 0.16, 0.85)
	content.add_child(divider)

	var body := Label.new()
	body.text = str(copy.get("body", ""))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("font_size", 18)
	body.add_theme_color_override("font_color", Color(0.8, 0.82, 0.8, 1.0))
	content.add_child(body)

	var close_hint := Label.new()
	close_hint.text = Lang.t("close_note")
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_hint.add_theme_font_size_override("font_size", 15)
	close_hint.add_theme_color_override("font_color", Color(0.55, 0.57, 0.56, 1.0))
	content.add_child(close_hint)

	Lang.apply_theme_to(backdrop)
	_panel = backdrop
	_is_open = true
	_is_closing = false
	backdrop.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(backdrop, "modulate:a", 1.0, 0.18)
	_capture_pause()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_register_evidence()


func _capture_pause() -> void:
	var tree := get_tree()
	_paused_by_reader = tree != null and not tree.paused
	if _paused_by_reader and tree != null:
		tree.paused = true


func _input(event: InputEvent) -> void:
	if not _is_open or _is_closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_E or key.physical_keycode == KEY_ESCAPE:
			_begin_close()
			var viewport := get_viewport()
			if viewport != null:
				viewport.set_input_as_handled()


func _begin_close() -> void:
	if not _is_open or _is_closing:
		return
	_is_closing = true
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fade_out := create_tween()
		fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fade_out.tween_property(_panel, "modulate:a", 0.0, 0.14)
		fade_out.tween_callback(_finish_close)
	else:
		_finish_close()


func _close_for_terminal_state() -> void:
	_is_closing = true
	if is_instance_valid(_panel):
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_canvas):
		_canvas.visible = false
	_finish_close()


func _finish_close() -> void:
	_is_open = false
	_is_closing = false
	if is_instance_valid(_active_player):
		_active_player.set("_reading_note", false)
	if is_instance_valid(_canvas):
		_canvas.queue_free()
	_canvas = null
	_panel = null
	_active_player = null
	_release_pause()


func _release_pause() -> void:
	var terminal := false
	var player := _bound_player()
	if player != null and (bool(player.get("is_dead")) or bool(player.get("is_won"))):
		terminal = true
	if _paused_by_reader:
		var tree := get_tree()
		if tree != null:
			tree.paused = false
		_paused_by_reader = false
	if terminal or _pause_menu_visible_any():
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _pause_menu_visible_any() -> bool:
	var player := _bound_player()
	if player == null:
		return false
	return _pause_menu_visible(player)


func _bound_player() -> Node3D:
	if is_instance_valid(_active_player):
		return _active_player
	var tree := get_tree()
	if tree == null:
		return null
	var node := tree.get_first_node_in_group(&"player")
	if node is Node3D:
		return node as Node3D
	return null


func _register_evidence() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var manager := tree.root.get_node_or_null("InvestigationManager")
	if manager == null or not manager.has_method("discover_evidence"):
		return
	manager.call("discover_evidence", evidence_id)
