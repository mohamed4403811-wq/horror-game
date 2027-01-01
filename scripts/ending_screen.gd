extends CanvasLayer
## Bilingual Case 09 ending. Replay and the main menu both reset the case.

const Lang = preload("res://scripts/lang.gd")

var _open: bool = false
var _paused_by_screen: bool = false
var _ending_id: String = ""
var _seen_lang: String = ""

var _root: Control
var _title: Label
var _body: Label
var _stats: Label
var _replay: Button
var _menu: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ending_screen")
	visible = false
	_build_ui()


func _process(_delta: float) -> void:
	if not _open:
		return
	Lang.ensure_loaded()
	if Lang.current_lang != _seen_lang:
		_seen_lang = Lang.current_lang
		_refresh()


func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code != KEY_ESCAPE:
		return
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func is_open() -> bool:
	return _open


func get_presented_ending_id() -> String:
	return _ending_id


func visible_title() -> String:
	if _title == null:
		return ""
	return _title.text


func visible_body() -> String:
	if _body == null:
		return ""
	return _body.text


func visible_stats() -> String:
	if _stats == null:
		return ""
	return _stats.text


func replay_button_ready() -> bool:
	return _replay != null and _replay.focus_mode == Control.FOCUS_NONE and _replay.pressed.is_connected(_on_replay)


func menu_button_ready() -> bool:
	return _menu != null and _menu.focus_mode == Control.FOCUS_NONE and _menu.pressed.is_connected(_on_main_menu)


func present(ending_id: String) -> void:
	_ending_id = ending_id
	_open = true
	visible = true
	_seen_lang = Lang.current_lang
	_refresh()
	var tree := get_tree()
	_paused_by_screen = tree != null and not tree.paused
	if _paused_by_screen and tree != null:
		tree.paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	Lang.apply_theme_to(_root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.012, 0.016, 0.92)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 460)
	panel.offset_left = -400.0
	panel.offset_top = -250.0
	panel.offset_right = 400.0
	panel.offset_bottom = 250.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.03, 0.034, 0.98)
	style.border_color = Color(0.55, 0.16, 0.16, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 32.0
	style.content_margin_right = 32.0
	style.content_margin_top = 26.0
	style.content_margin_bottom = 22.0
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(box)

	_title = _make_label(34, Color(0.93, 0.84, 0.62, 1.0))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)
	_body = _make_label(18, Color(0.84, 0.86, 0.84, 1.0))
	box.add_child(_body)
	_stats = _make_label(16, Color(0.66, 0.78, 0.74, 1.0))
	box.add_child(_stats)

	_replay = _make_button(_on_replay)
	_menu = _make_button(_on_main_menu)
	box.add_child(_replay)
	box.add_child(_menu)


func _make_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(callback: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 48)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	return button


func _refresh() -> void:
	if _title == null:
		return
	var rtl := Lang.is_rtl()
	var data := InvestigationManager.get_ending_data(_ending_id)
	if data.is_empty():
		_title.text = "تعذّر فتح ملف النهاية." if rtl else "The ending file could not be opened."
		_body.text = ""
	else:
		_title.text = str(data["title_ar"]) if rtl else str(data["title_en"])
		_body.text = str(data["body_ar"]) if rtl else str(data["body_en"])
	var found := InvestigationManager.get_discovered_count()
	var evidence_total := InvestigationManager.get_total_evidence_count()
	var done := InvestigationManager.get_unlocked_deduction_count()
	var deduction_total := InvestigationManager.get_total_deduction_count()
	if rtl:
		_stats.text = "الأدلة المسترجعة: %d/%d\nالاستنتاجات المكتملة: %d/%d" % [found, evidence_total, done, deduction_total]
		_replay.text = "إعادة"
		_menu.text = "القائمة الرئيسية"
	else:
		_stats.text = "Evidence recovered: %d/%d\nDeductions completed: %d/%d" % [found, evidence_total, done, deduction_total]
		_replay.text = "Replay"
		_menu.text = "Main Menu"
	for label: Label in [_title, _body, _stats]:
		label.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_replay.focus_mode = Control.FOCUS_NONE
	_menu.focus_mode = Control.FOCUS_NONE


func _on_replay() -> void:
	_reset_for_leave()
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		tree.reload_current_scene()


func _on_main_menu() -> void:
	_reset_for_leave()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var tree := get_tree()
	if tree != null and tree.current_scene != null and ResourceLoader.exists("res://scenes/main_menu.tscn"):
		tree.change_scene_to_file("res://scenes/main_menu.tscn")


func _reset_for_leave() -> void:
	InvestigationManager.reset()
	_release_pause()


func _release_pause() -> void:
	_open = false
	visible = false
	var tree := get_tree()
	if _paused_by_screen and tree != null:
		tree.paused = false
	_paused_by_screen = false


func _exit_tree() -> void:
	if not _paused_by_screen:
		return
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	_paused_by_screen = false
