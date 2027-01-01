extends Area3D
## Secret S-09 file. Lore only — never registered as case evidence.

const Lang = preload("res://scripts/lang.gd")
const S09Strings = preload("res://scripts/s09_strings.gd")

const PAGE_KEYS: PackedStringArray = ["s09_page1", "s09_page2", "s09_page3"]

var _open: bool = false
var _paused_by_reader: bool = false
var _page: int = 0
var _seen_lang: String = ""

var _layer: CanvasLayer
var _title: Label
var _body: Label
var _hint: Label
var _prev: Button
var _next: Button
var _close: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group("s09_dossier")
	_build_reader()


func _process(_delta: float) -> void:
	if not _open:
		return
	Lang.ensure_loaded()
	if Lang.current_lang != _seen_lang:
		_seen_lang = Lang.current_lang
		_refresh()


func get_prompt(_player: Node3D) -> String:
	return S09Strings.t(Lang.current_lang, "s09_dossier_prompt")


func interact(player: Node3D) -> void:
	if _open or player == null or _blocked(player):
		return
	if player.has_method(&"close_ward_map"):
		player.call(&"close_ward_map")
	_open_reader()


func is_open() -> bool:
	return _open


func close_reader() -> void:
	if not _open:
		return
	_open = false
	if _layer != null:
		_layer.visible = false
	var tree: SceneTree = get_tree()
	if _paused_by_reader and tree != null:
		tree.paused = false
	_paused_by_reader = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.shift_pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == KEY_ESCAPE or code == KEY_E:
		close_reader()
	elif code == KEY_RIGHT or code == KEY_DOWN:
		_set_page(_page + 1)
	elif code == KEY_LEFT or code == KEY_UP:
		_set_page(_page - 1)
	else:
		return
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _open_reader() -> void:
	_open = true
	_page = 0
	_seen_lang = Lang.current_lang
	BasementSession.mark_s09_dossier_read()
	if _layer != null:
		_layer.visible = true
	_refresh()
	var tree: SceneTree = get_tree()
	_paused_by_reader = tree != null and not tree.paused
	if _paused_by_reader and tree != null:
		tree.paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _set_page(index: int) -> void:
	_page = clampi(index, 0, PAGE_KEYS.size() - 1)
	_refresh()


func _build_reader() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "S09DossierLayer"
	_layer.layer = 46
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.visible = false
	add_child(_layer)

	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	Lang.apply_theme_to(root)

	var backdrop: ColorRect = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.01, 0.008, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420.0
	panel.offset_top = -250.0
	panel.offset_right = 420.0
	panel.offset_bottom = 250.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.055, 0.04, 0.98)
	style.border_color = Color(0.55, 0.42, 0.24, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	_title = _label(28, Color(0.93, 0.84, 0.62, 1.0))
	box.add_child(_title)
	_body = _label(18, Color(0.9, 0.86, 0.78, 1.0))
	box.add_child(_body)
	_hint = _label(15, Color(0.7, 0.62, 0.5, 1.0))
	box.add_child(_hint)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	_prev = _button(_on_prev)
	_next = _button(_on_next)
	_close = _button(close_reader)
	row.add_child(_prev)
	row.add_child(_close)
	row.add_child(_next)


func _label(size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.focus_mode = Control.FOCUS_NONE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(callback: Callable) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(160, 42)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	return button


func _on_prev() -> void:
	_set_page(_page - 1)


func _on_next() -> void:
	_set_page(_page + 1)


func _refresh() -> void:
	if _title == null:
		return
	var rtl: bool = Lang.is_rtl()
	var lang: String = "ar" if rtl else "en"
	var page_key: String = PAGE_KEYS[_page]
	_title.text = S09Strings.t(lang, "s09_dossier_title")
	_body.text = "%s\n\n%s" % [S09Strings.t(lang, page_key + "_title"), S09Strings.t(lang, page_key + "_body")]
	if rtl:
		_hint.text = "صفحة %d / %d" % [_page + 1, PAGE_KEYS.size()]
		_prev.text = "السابق"
		_next.text = "التالي"
		_close.text = "إغلاق"
	else:
		_hint.text = "Page %d / %d" % [_page + 1, PAGE_KEYS.size()]
		_prev.text = "Previous"
		_next.text = "Next"
		_close.text = "Close"
	var direction: Control.TextDirection = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	var align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	for label: Label in [_title, _body, _hint]:
		label.text_direction = direction
		label.horizontal_alignment = align
	_prev.focus_mode = Control.FOCUS_NONE
	_next.focus_mode = Control.FOCUS_NONE
	_close.focus_mode = Control.FOCUS_NONE
	_prev.disabled = _page <= 0
	_next.disabled = _page >= PAGE_KEYS.size() - 1


func _blocked(player: Node) -> bool:
	if _flag(player, "is_dead") or _flag(player, "is_won") or _flag(player, "_reading_note"):
		return true
	var pause_panel: Variant = player.get("_pause_panel")
	if pause_panel is CanvasItem and (pause_panel as CanvasItem).visible:
		return true
	return false


func _flag(node: Node, prop: StringName) -> bool:
	var value: Variant = node.get(prop)
	return value is bool and bool(value)


func _exit_tree() -> void:
	if not _paused_by_reader:
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	_paused_by_reader = false
