extends CanvasLayer
## Case 09 dossier. Instanced only from scenes/main.tscn.
## Pauses the tree while open and restores the captured mouse on close.

const Lang = preload("res://scripts/lang.gd")

const COL_GOLD := Color(0.86, 0.74, 0.48, 1.0)
const COL_BODY := Color(0.78, 0.81, 0.8, 1.0)
const COL_DIM := Color(0.55, 0.57, 0.56, 1.0)
const COL_LOCKED := Color(0.46, 0.44, 0.42, 1.0)
const COL_BLOOD := Color(0.55, 0.12, 0.12, 0.95)

var _open: bool = false
var _paused_by_journal: bool = false
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _tab: int = 0
var _seen_lang: String = ""
var _toast_time: float = 0.0
var _toast_count: int = 0
var _toast_total: int = 8

var _dossier: Control
var _backdrop: ColorRect
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _close_label: Label
var _tab_row: HBoxContainer
var _tab_buttons: Array[Button] = []
var _list: VBoxContainer
var _toast: PanelContainer
var _toast_label: Label
var _chip: Label
var _pair_a: String = ""
var _pair_b: String = ""
var _pair_feedback: String = ""
var _pair_success: bool = false
var _rebuild_queued: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	if not InvestigationManager.evidence_discovered.is_connected(_on_evidence_discovered):
		InvestigationManager.evidence_discovered.connect(_on_evidence_discovered)
	if not InvestigationManager.investigation_updated.is_connected(_on_investigation_updated):
		InvestigationManager.investigation_updated.connect(_on_investigation_updated)
	if BasementSession.preserve_case_on_next_load:
		BasementSession.preserve_case_on_next_load = false
	else:
		InvestigationManager.reset_case()
	_apply_language()


func _exit_tree() -> void:
	if not _paused_by_journal:
		return
	var tree := get_tree()
	if tree != null:
		tree.paused = false
	_paused_by_journal = false


func is_open() -> bool:
	return _open


func _process(delta: float) -> void:
	Lang.ensure_loaded()
	var code := Lang.current_lang
	if code != _seen_lang:
		_seen_lang = code
		_apply_language()
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time < 0.55:
			_toast.modulate.a = clampf(_toast_time / 0.55, 0.0, 1.0)
		if _toast_time <= 0.0:
			_toast.visible = false
			_toast.modulate.a = 1.0
	if _open and _must_force_close():
		_close_journal()
		return
	if not _open and _chip != null:
		_chip.visible = _can_open()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.shift_pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if _open:
		if code == KEY_ESCAPE or code == KEY_J or code == KEY_TAB:
			_close_journal()
			_mark_handled()
		return
	var wants_journal := code == KEY_J or (code == KEY_TAB and _tab_is_free())
	if not wants_journal:
		return
	if not _can_open():
		return
	_open_journal()
	_mark_handled()


func _build_ui() -> void:
	_dossier = Control.new()
	_dossier.name = "Dossier"
	_dossier.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dossier.visible = false
	_dossier.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dossier)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.015, 0.012, 0.014, 0.86)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_dossier.add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 34.0
	_panel.offset_top = 26.0
	_panel.offset_right = -34.0
	_panel.offset_bottom = -26.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dossier.add_child(_panel)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	_panel.add_child(inner)

	_title = _make_label("", 30, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	inner.add_child(_title)
	_subtitle = _make_label("", 15, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	inner.add_child(_subtitle)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0.0, 2.0)
	rule.color = COL_BLOOD
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(rule)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	inner.add_child(_tab_row)
	for index in range(3):
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.pressed.connect(_on_tab_pressed.bind(index))
		_tab_row.add_child(btn)
		_tab_buttons.append(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	inner.add_child(scroll)

	_list = VBoxContainer.new()
	_list.name = "JournalList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	_close_label = _make_label("", 14, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	inner.add_child(_close_label)

	_chip = _make_label("", 15, Color(0.72, 0.64, 0.46, 0.9), HORIZONTAL_ALIGNMENT_RIGHT)
	_chip.name = "JournalChip"
	_chip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_chip.offset_left = -340.0
	_chip.offset_top = -46.0
	_chip.offset_right = -18.0
	_chip.offset_bottom = -16.0
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip)

	_toast = PanelContainer.new()
	_toast.name = "EvidenceToast"
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toast.offset_left = 18.0
	_toast.offset_top = -92.0
	_toast.offset_right = 520.0
	_toast.offset_bottom = -46.0
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)
	_toast_label = _make_label("", 18, COL_GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_child(_toast_label)

	Lang.apply_theme_to(_dossier)
	Lang.apply_theme_to(_chip)
	Lang.apply_theme_to(_toast)
	_style_panel()


func _style_panel() -> void:
	var panel_style := _flat(Color(0.045, 0.05, 0.058, 0.98), Color(0.46, 0.36, 0.22, 0.95), 6, 18.0)
	panel_style.border_width_top = 2
	panel_style.border_width_bottom = 2
	_panel.add_theme_stylebox_override("panel", panel_style)
	var toast_style := _flat(Color(0.05, 0.04, 0.045, 0.94), Color(0.55, 0.18, 0.14, 0.9), 4, 12.0)
	_toast.add_theme_stylebox_override("panel", toast_style)


func _apply_language() -> void:
	Lang.ensure_loaded()
	var rtl := Lang.is_rtl()
	var layout := Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	var text_dir := Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	_dossier.layout_direction = layout
	_toast.layout_direction = layout
	_title.text = _tx("القضية ٠٩", "CASE 09")
	_title.text_direction = text_dir
	_subtitle.text = _tx("ملف تحقيق — جناح ٩", "Investigation dossier — Ward 9")
	_subtitle.text_direction = text_dir
	_close_label.text = _close_hint()
	_close_label.text_direction = text_dir
	_chip.text = _chip_text()
	_chip.text_direction = text_dir
	_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _toast.visible:
		_toast_label.text = _toast_message(_toast_count, _toast_total)
		_toast_label.text_direction = text_dir
		_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_refresh_tab_labels()
	if _open:
		_rebuild_list()


func _refresh_tab_labels() -> void:
	var discovered := InvestigationManager.get_discovered_count()
	var evidence_total := InvestigationManager.get_total_evidence_count()
	var unlocked := InvestigationManager.get_unlocked_deduction_count()
	var deduction_total := InvestigationManager.get_total_deduction_count()
	var labels: PackedStringArray = [
		"%s  %d / %d" % [_tx("الأدلة", "Evidence"), discovered, evidence_total],
		_tx("الشخصيات", "Characters"),
		"%s  %d / %d" % [_tx("الاستنتاجات", "Deductions"), unlocked, deduction_total],
	]
	for index in _tab_buttons.size():
		var btn := _tab_buttons[index]
		btn.text = labels[index]
		_style_tab(btn, index == _tab)


func _rebuild_list() -> void:
	_clear(_list)
	var snapshot := InvestigationManager.get_case_snapshot()
	var align := HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT
	if _tab == 0:
		var evidence_rows: Array = snapshot["evidence"]
		var slot := 1
		for row_v in evidence_rows:
			var row: Dictionary = row_v
			_list.add_child(_evidence_card(row, slot, align))
			slot += 1
	elif _tab == 1:
		var character_rows: Array = snapshot["characters"]
		for row_v in character_rows:
			var row: Dictionary = row_v
			_list.add_child(_character_card(row, align))
	else:
		_list.add_child(_pairing_panel(snapshot, align))
		var deduction_rows: Array = snapshot["deductions"]
		for row_v in deduction_rows:
			var row: Dictionary = row_v
			_list.add_child(_deduction_card(row, align))


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild_deferred.call_deferred()


func _rebuild_deferred() -> void:
	_rebuild_queued = false
	if _open:
		_rebuild_list()


func _pairing_panel(snapshot: Dictionary, align: HorizontalAlignment) -> PanelContainer:
	var card := _card(true)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := _card_box()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	box.add_child(_make_label(_tx("ربط الأدلة", "Connect Clues"), 20, COL_GOLD, align))
	var clue_a := _clue_title(_pair_a, snapshot)
	var clue_b := _clue_title(_pair_b, snapshot)
	var empty := _tx("— فاضي —", "— empty —")
	if clue_a.is_empty():
		clue_a = empty
	if clue_b.is_empty():
		clue_b = empty
	box.add_child(_make_label(_tx("الدليل أ: %s", "Clue A: %s") % clue_a, 15, COL_BODY, align))
	box.add_child(_make_label(_tx("الدليل ب: %s", "Clue B: %s") % clue_b, 15, COL_BODY, align))

	var clues := _discovered_clues(snapshot)
	if clues.is_empty():
		box.add_child(_make_label(_tx("لسه مفيش أدلة مكتشفة.", "No discovered clues yet."), 15, COL_DIM, align))
	else:
		for row: Dictionary in clues:
			var evidence_id := str(row["id"])
			var button := Button.new()
			button.focus_mode = Control.FOCUS_NONE
			button.mouse_filter = Control.MOUSE_FILTER_STOP
			button.alignment = align
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size = Vector2(0.0, 36.0)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var prefix := ""
			if evidence_id == _pair_a:
				prefix = "A  "
			elif evidence_id == _pair_b:
				prefix = "B  "
			button.text = prefix + _tx(str(row["title_ar"]), str(row["title_en"]))
			_style_clue_button(button, evidence_id == _pair_a or evidence_id == _pair_b)
			button.pressed.connect(_on_clue_picked.bind(evidence_id))
			box.add_child(button)

	var connect_button := Button.new()
	connect_button.focus_mode = Control.FOCUS_NONE
	connect_button.mouse_filter = Control.MOUSE_FILTER_STOP
	connect_button.custom_minimum_size = Vector2(0.0, 42.0)
	connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_button.text = _tx("ربط الأدلة", "Connect")
	_style_clue_button(connect_button, true)
	connect_button.pressed.connect(_on_connect_pressed)
	box.add_child(connect_button)

	var feedback_color := COL_DIM
	if not _pair_feedback.is_empty():
		feedback_color = Color(0.55, 0.78, 0.58, 1.0) if _pair_success else COL_BLOOD
	box.add_child(_make_label(_pair_feedback, 15, feedback_color, align))
	return card


func _discovered_clues(snapshot: Dictionary) -> Array[Dictionary]:
	var clues: Array[Dictionary] = []
	var evidence_rows: Array = snapshot["evidence"]
	for row_v in evidence_rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		if bool(row.get("discovered", false)):
			clues.append(row)
	return clues


func _clue_title(evidence_id: String, snapshot: Dictionary) -> String:
	if evidence_id.is_empty():
		return ""
	for row: Dictionary in _discovered_clues(snapshot):
		if str(row["id"]) == evidence_id:
			return _tx(str(row["title_ar"]), str(row["title_en"]))
	return ""


func _on_clue_picked(evidence_id: String) -> void:
	if evidence_id == _pair_a:
		_pair_a = ""
	elif evidence_id == _pair_b:
		_pair_b = ""
	elif _pair_a.is_empty():
		_pair_a = evidence_id
	elif _pair_b.is_empty():
		_pair_b = evidence_id
	else:
		_pair_b = evidence_id
	_queue_rebuild()


func _on_connect_pressed() -> void:
	if _pair_a.is_empty() or _pair_b.is_empty() or _pair_a == _pair_b:
		_pair_success = false
		_pair_feedback = _tx("اختار دليلين مختلفين الأول.", "Select two different clues first.")
		_queue_rebuild()
		return
	var before := InvestigationManager.get_unlocked_deduction_count()
	var result := InvestigationManager.try_deduction(_pair_a, _pair_b)
	var after := InvestigationManager.get_unlocked_deduction_count()
	if not result.is_empty() and after > before:
		var title := _deduction_title(result)
		_pair_a = ""
		_pair_b = ""
		_pair_success = true
		_pair_feedback = _tx("تم الربط: %s", "Connected: %s") % title
	elif not result.is_empty():
		_pair_success = false
		_pair_feedback = _tx("الربط ده مفتوح قبل كده.", "This pairing is already unlocked.")
	else:
		_pair_success = false
		_pair_feedback = _tx("الدليلين دول مش بيرتبطوا.", "These clues do not connect.")
	_queue_rebuild()


func _deduction_title(deduction_id: String) -> String:
	var snapshot := InvestigationManager.get_case_snapshot()
	var rows: Array = snapshot["deductions"]
	for row_v in rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		if str(row.get("id", "")) == deduction_id:
			return _tx(str(row.get("title_ar", "")), str(row.get("title_en", "")))
	return deduction_id


func _style_clue_button(button: Button, selected: bool) -> void:
	var bg := Color(0.16, 0.12, 0.08, 1.0) if selected else Color(0.05, 0.055, 0.06, 1.0)
	var border := Color(0.68, 0.52, 0.28, 0.95) if selected else Color(0.28, 0.26, 0.22, 0.8)
	button.add_theme_stylebox_override("normal", _flat(bg, border, 3, 8.0))
	button.add_theme_stylebox_override("hover", _flat(bg.lightened(0.08), border, 3, 8.0))
	button.add_theme_stylebox_override("pressed", _flat(bg.darkened(0.08), border, 3, 8.0))
	button.add_theme_stylebox_override("focus", _flat(bg, border, 3, 8.0))
	button.add_theme_color_override("font_color", COL_GOLD if selected else COL_BODY)
	button.add_theme_color_override("font_hover_color", COL_GOLD)
	button.add_theme_color_override("font_pressed_color", COL_GOLD)
	button.add_theme_font_size_override("font_size", 15)


func _evidence_card(row: Dictionary, slot: int, align: HorizontalAlignment) -> PanelContainer:
	var discovered := bool(row["discovered"])
	var card := _card(discovered)
	var box := _card_box()
	card.add_child(box)
	if not discovered:
		box.add_child(_make_label("%02d  —  %s" % [slot, _tx("غير مكتشف", "Undiscovered")], 18, COL_LOCKED, align))
		return card
	var title := _tx(str(row["title_ar"]), str(row["title_en"]))
	var tag := _tx(str(row["tag_ar"]), str(row["tag_en"]))
	var clue := _tx(str(row["clue_ar"]), str(row["clue_en"]))
	box.add_child(_make_label(title, 20, COL_GOLD, align))
	box.add_child(_make_label(tag, 14, Color(0.74, 0.62, 0.4, 1.0), align))
	box.add_child(_make_label(clue, 16, COL_BODY, align))
	return card


func _character_card(row: Dictionary, align: HorizontalAlignment) -> PanelContainer:
	var revealed := bool(row["revealed"])
	var card := _card(revealed)
	var box := _card_box()
	card.add_child(box)
	if not revealed:
		box.add_child(_make_label(_tx("غير مكتشف", "Undiscovered"), 18, COL_LOCKED, align))
		box.add_child(_make_label(_tx(str(row["summary_ar"]), str(row["summary_en"])), 15, COL_DIM, align))
		return card
	box.add_child(_make_label(_tx(str(row["name_ar"]), str(row["name_en"])), 20, COL_GOLD, align))
	box.add_child(_make_label(_tx(str(row["role_ar"]), str(row["role_en"])), 14, Color(0.74, 0.62, 0.4, 1.0), align))
	box.add_child(_make_label(_tx(str(row["summary_ar"]), str(row["summary_en"])), 16, COL_BODY, align))
	return card


func _deduction_card(row: Dictionary, align: HorizontalAlignment) -> PanelContainer:
	var unlocked := bool(row["unlocked"])
	var card := _card(unlocked)
	var box := _card_box()
	card.add_child(box)
	var index := int(row["index"])
	if not unlocked:
		box.add_child(_make_label("%02d  —  %s" % [index, _tx("تناقض مقفل", "Locked Contradiction")], 18, COL_LOCKED, align))
		box.add_child(_make_label(
			_tx("خانة مختومة. اختار دليلين مكتشفين واضغط ربط الأدلة.", "Sealed slot. Select two discovered clues and press Connect."),
			15,
			COL_DIM,
			align
		))
		return card
	box.add_child(_make_label(_tx(str(row["title_ar"]), str(row["title_en"])), 20, COL_GOLD, align))
	box.add_child(_make_label(_tx("تم الحل", "Resolved"), 14, Color(0.55, 0.78, 0.58, 1.0), align))
	box.add_child(_make_label(_tx(str(row["body_ar"]), str(row["body_en"])), 16, COL_BODY, align))
	return card


func _card(active: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := Color(0.07, 0.075, 0.082, 1.0) if active else Color(0.035, 0.035, 0.04, 1.0)
	var border := Color(0.42, 0.34, 0.22, 0.85) if active else Color(0.22, 0.2, 0.2, 0.7)
	card.add_theme_stylebox_override("panel", _flat(bg, border, 4, 12.0))
	return card


func _card_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


func _on_tab_pressed(index: int) -> void:
	_tab = clampi(index, 0, 2)
	_refresh_tab_labels()
	if _open:
		_rebuild_list()


func _on_evidence_discovered(_evidence_id: String) -> void:
	_toast_count = InvestigationManager.get_discovered_count()
	_toast_total = InvestigationManager.get_total_evidence_count()
	_toast_label.text = _toast_message(_toast_count, _toast_total)
	_toast_label.text_direction = Control.TEXT_DIRECTION_RTL if Lang.is_rtl() else Control.TEXT_DIRECTION_LTR
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT
	_toast.modulate.a = 1.0
	_toast.visible = true
	_toast_time = 3.2
	if _open:
		_refresh_tab_labels()
		_queue_rebuild()


func _on_investigation_updated() -> void:
	_refresh_tab_labels()
	if _open:
		_queue_rebuild()


func _open_journal() -> void:
	if _open or not _can_open():
		return
	var player: Node = _player()
	if player != null and player.has_method(&"close_ward_map"):
		player.call(&"close_ward_map")
	_mouse_before = Input.get_mouse_mode()
	_open = true
	_dossier.visible = true
	_chip.visible = false
	_apply_language()
	var tree := get_tree()
	_paused_by_journal = tree != null and not tree.paused
	if _paused_by_journal:
		tree.paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _close_journal() -> void:
	if not _open:
		return
	var terminal := _must_force_close()
	_open = false
	_dossier.visible = false
	if _paused_by_journal:
		var tree := get_tree()
		if tree != null:
			tree.paused = false
		_paused_by_journal = false
	if terminal:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_chip.visible = false
	else:
		_restore_mouse()
		_chip.visible = _can_open()


func _restore_mouse() -> void:
	Input.set_mouse_mode(_gameplay_mouse_mode(_mouse_before))


static func _gameplay_mouse_mode(previous: Input.MouseMode) -> Input.MouseMode:
	if previous == Input.MOUSE_MODE_CAPTURED or previous == Input.MOUSE_MODE_CONFINED or previous == Input.MOUSE_MODE_CONFINED_HIDDEN:
		return previous
	return Input.MOUSE_MODE_CAPTURED


func _can_open() -> bool:
	if _open:
		return false
	var tree := get_tree()
	if tree == null or tree.paused:
		return false
	var player := _player()
	if player == null:
		return false
	if bool(player.get("is_dead")) or bool(player.get("is_won")):
		return false
	if bool(player.get("_reading_note")):
		return false
	if _pause_menu_visible(player):
		return false
	if _lore_reader_open():
		return false
	if _evidence_document_open():
		return false
	return true


func _must_force_close() -> bool:
	var player := _player()
	if player == null:
		return false
	if bool(player.get("is_dead")) or bool(player.get("is_won")):
		return true
	if bool(player.get("_reading_note")):
		return true
	if _evidence_document_open():
		return true
	return _lore_reader_open()


func _pause_menu_visible(player: Node) -> bool:
	var panel: Variant = player.get("_pause_panel")
	if panel is CanvasItem:
		return (panel as CanvasItem).visible
	return false


func _lore_reader_open() -> bool:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return false
	var reader := tree.root.find_child("WARD9LoreReader", true, false)
	if reader is CanvasLayer:
		return (reader as CanvasLayer).visible
	elif reader is CanvasItem:
		return (reader as CanvasItem).visible
	return false


func _evidence_document_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var nodes: Array[Node] = tree.get_nodes_in_group(&"evidence_item")
	for node: Node in nodes:
		if not node.has_method(&"is_document_open"):
			continue
		var state: Variant = node.call(&"is_document_open")
		if state is bool and state:
			return true
	return false


func _player() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("player")


func _tab_is_free() -> bool:
	var actions: Array[StringName] = InputMap.get_actions()
	for action: StringName in actions:
		var action_name := String(action)
		if action_name.begins_with("ui_"):
			continue
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		for ev: InputEvent in events:
			if not (ev is InputEventKey):
				continue
			var key := ev as InputEventKey
			if key.physical_keycode == KEY_TAB or key.keycode == KEY_TAB:
				return false
	return true


func _toast_message(current: int, total: int) -> String:
	var pattern := "تم تسجيل دليل جديد (%d/%d)" if Lang.is_rtl() else "New Evidence Logged (%d/%d)"
	return pattern % [current, total]


func _close_hint() -> String:
	if _tab_is_free():
		return _tx("J أو Tab أو ESC للإغلاق", "[J] / [Tab] / [ESC] to close")
	return _tx("J أو ESC للإغلاق", "[J] / [ESC] to close")


func _chip_text() -> String:
	if _tab_is_free():
		return _tx("[J/Tab] ملف القضية", "[J/Tab] Case File")
	return _tx("[J] ملف القضية", "[J] Case File")


func _tx(ar_text: String, en_text: String) -> String:
	if Lang.is_rtl():
		return ar_text
	return en_text


func _mark_handled() -> void:
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _clear(container: Node) -> void:
	var kids: Array[Node] = container.get_children()
	for child: Node in kids:
		container.remove_child(child)
		child.free()


func _make_label(text: String, size: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = align
	label.text_direction = Control.TEXT_DIRECTION_RTL if Lang.is_rtl() else Control.TEXT_DIRECTION_LTR
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _flat(bg: Color, border: Color, radius: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin
	style.content_margin_right = margin
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	return style


func _style_tab(btn: Button, selected: bool) -> void:
	var bg := Color(0.2, 0.15, 0.1, 1.0) if selected else Color(0.06, 0.065, 0.072, 1.0)
	var border := Color(0.68, 0.52, 0.28, 0.95) if selected else Color(0.28, 0.26, 0.22, 0.75)
	var fg := COL_GOLD if selected else COL_DIM
	btn.add_theme_stylebox_override("normal", _flat(bg, border, 3, 6.0))
	btn.add_theme_stylebox_override("hover", _flat(bg.lightened(0.08), border, 3, 6.0))
	btn.add_theme_stylebox_override("pressed", _flat(bg.darkened(0.06), border, 3, 6.0))
	btn.add_theme_stylebox_override("focus", _flat(bg, border, 3, 6.0))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_font_size_override("font_size", 15)
