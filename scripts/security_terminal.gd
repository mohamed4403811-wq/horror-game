extends Area3D
## Security Room terminal. Locks one irreversible Case 09 decision.

const Lang = preload("res://scripts/lang.gd")

var _open: bool = false
var _paused_by_terminal: bool = false
var _confirming: bool = false
var _pending_id: String = ""
var _seen_lang: String = ""

var _layer: CanvasLayer
var _root: Control
var _header: Label
var _summary: Label
var _chosen: Label
var _hint: Label
var _truth_button: Button
var _recording_button: Button
var _escape_button: Button
var _confirm_root: Control
var _confirm_label: Label
var _confirm_yes: Button
var _confirm_no: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group("security_terminal")
	_build_prop()
	_build_ui()
	if not InvestigationManager.investigation_updated.is_connected(_on_investigation_updated):
		InvestigationManager.investigation_updated.connect(_on_investigation_updated)
	_refresh_ui()


func _process(_delta: float) -> void:
	Lang.ensure_loaded()
	if not _open:
		return
	var code := Lang.current_lang
	if code != _seen_lang:
		_seen_lang = code
		_refresh_ui()


func get_prompt(_player: Node3D) -> String:
	if Lang.is_rtl():
		return "[E] كمبيوتر غرفة الأمن"
	return "[E] Security Room Terminal"


func interact(_player: Node3D) -> void:
	try_open()


func is_open() -> bool:
	return _open


func is_confirming() -> bool:
	return _confirming


func try_open() -> bool:
	if _open or _overlay_blocked():
		return false
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"close_ward_map"):
		player.call(&"close_ward_map")
	_open = true
	_confirming = false
	_pending_id = ""
	_seen_lang = Lang.current_lang
	_layer.visible = true
	_confirm_root.visible = false
	var tree := get_tree()
	_paused_by_terminal = tree != null and not tree.paused
	if _paused_by_terminal and tree != null:
		tree.paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh_ui()
	return true


func close_terminal() -> void:
	if not _open:
		return
	_open = false
	_confirming = false
	_pending_id = ""
	if _layer != null:
		_layer.visible = false
	if _confirm_root != null:
		_confirm_root.visible = false
	var tree := get_tree()
	if _paused_by_terminal and tree != null:
		tree.paused = false
	_paused_by_terminal = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func is_decision_unlocked(ending_id: String) -> bool:
	return InvestigationManager.is_ending_eligible(ending_id)


func decision_button_text(ending_id: String) -> String:
	var rtl := Lang.is_rtl()
	var done := InvestigationManager.get_unlocked_deduction_count()
	var total := InvestigationManager.get_total_deduction_count()
	if ending_id == "the_truth":
		if is_decision_unlocked(ending_id):
			if rtl:
				return "كشف الحقيقة وإرسال ملف إدانة دكتور حسن"
			return "Expose the Truth & Submit Dr. Hassan's Case File"
		if rtl:
			return "تقرير التحقيق الكامل — مغلق (يتطلب إكمال الاستنتاجات [%d/%d])" % [done, total]
		return "Full Investigation Report — Locked (Requires all deductions [%d/%d])" % [done, total]
	if ending_id == "the_last_recording":
		if is_decision_unlocked(ending_id):
			if rtl:
				return "اعتماد رواية دكتور حسن وإغلاق القضية ضد المريض 09"
			return "Accept Dr. Hassan's Account & Close the Case Against Patient 09"
		if rtl:
			return "اعتماد التسجيل الرسمي — مغلق (يتطلب الاستماع لتسجيل دكتور حسن)"
		return "Accept Official Recording — Locked (Requires listening to Dr. Hassan's recording)"
	if ending_id == "the_escape":
		if rtl:
			return "فتح بوابة الخروج والمغادرة دون إرسال تقرير"
		return "Unlock the Exit & Leave Without Submitting a Report"
	return ""


func confirmation_text(ending_id: String) -> String:
	var rtl := Lang.is_rtl()
	if ending_id == "the_truth":
		if rtl:
			return "هل تؤكد إرسال ملف القضية وكشف تورط دكتور حسن؟"
		return "Confirm submission of the case file and exposure of Dr. Hassan's involvement?"
	if ending_id == "the_last_recording":
		if rtl:
			return "هل تؤكد اعتماد التسجيل وإغلاق القضية ضد المريض 09؟"
		return "Confirm acceptance of the recording and closure of the case against Patient 09?"
	if ending_id == "the_escape":
		if rtl:
			return "هل تريد فتح بوابة الخروج ومغادرة العنبر دون تقديم تقرير؟"
		return "Are you sure you want to unlock the exit and leave without submitting a report?"
	return ""


func header_text() -> String:
	if Lang.is_rtl():
		return "نظام غرفة الأمن — القضية رقم 09\nتم الوصول إلى أرشيف التحقيق. يمكنك مراجعة الأدلة والاستنتاجات المسجلة قبل تحديد الإجراء النهائي. يرجى اختيار القرار بعناية، فلا يمكن التراجع عنه بعد التأكيد."
	return "SECURITY SYSTEM — CASE 09\nInvestigation archive accessed. You may review the collected evidence and recorded deductions before selecting a final action. Choose carefully. This action cannot be reversed once confirmed."


func summary_text() -> String:
	var found := InvestigationManager.get_discovered_count()
	var evidence_total := InvestigationManager.get_total_evidence_count()
	var done := InvestigationManager.get_unlocked_deduction_count()
	var deduction_total := InvestigationManager.get_total_deduction_count()
	var played := InvestigationManager.has_evidence("note_2")
	var rtl := Lang.is_rtl()
	var evidence_line := "الأدلة المسترجعة: [%d/%d]" % [found, evidence_total] if rtl else "Evidence recovered: [%d/%d]" % [found, evidence_total]
	var deduction_line := "الاستنتاجات المكتملة: [%d/%d]" % [done, deduction_total] if rtl else "Deductions completed: [%d/%d]" % [done, deduction_total]
	var heard := ""
	if rtl:
		heard = "تم الاستماع" if played else "لم يتم"
	else:
		heard = "Played" if played else "Not played"
	var recording_line := "تسجيل دكتور حسن: [%s]" % heard if rtl else "Dr. Hassan's recording: [%s]" % heard
	var status_line := ""
	if InvestigationManager.has_locked_ending():
		status_line = "تم اعتماد القرار — بوابة الخروج مفتوحة" if rtl else "Decision locked — Exit unlocked"
	else:
		status_line = "حالة القضية: قيد المراجعة" if rtl else "Case status: Under review"
	return "%s\n%s\n%s\n%s" % [evidence_line, deduction_line, recording_line, status_line]


func begin_confirmation(ending_id: String) -> bool:
	if not _open or InvestigationManager.has_locked_ending():
		return false
	if not is_decision_unlocked(ending_id):
		return false
	_pending_id = ending_id
	_confirming = true
	_confirm_label.text = confirmation_text(ending_id)
	_apply_label(_confirm_label)
	_confirm_root.visible = true
	return true


func cancel_confirmation() -> void:
	_confirming = false
	_pending_id = ""
	if _confirm_root != null:
		_confirm_root.visible = false


func confirm_decision(ending_id: String) -> bool:
	if not _confirming or ending_id != _pending_id:
		return false
	if not InvestigationManager.lock_ending(ending_id):
		return false
	_unlock_exit_doors()
	cancel_confirmation()
	if _open:
		close_terminal()
	_notify_exit_unlocked()
	return true


func buttons_are_unfocused() -> bool:
	var buttons: Array[Button] = [_truth_button, _recording_button, _escape_button, _confirm_yes, _confirm_no]
	for button: Button in buttons:
		if button == null or button.focus_mode != Control.FOCUS_NONE:
			return false
	return true


func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.shift_pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code != KEY_ESCAPE:
		return
	if _confirming:
		cancel_confirmation()
	else:
		close_terminal()
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _build_prop() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 0.28, 0.08)
	shape.shape = box
	add_child(shape)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.16, 0.14, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.85, 0.7, 1.0)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.35
	var screen := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.36, 0.24, 0.02)
	screen.mesh = mesh
	screen.material_override = mat
	screen.position = Vector3(0.0, 0.0, 0.02)
	add_child(screen)


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "SecurityTerminalUI"
	_layer.layer = 46
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.visible = false
	add_child(_layer)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.focus_mode = Control.FOCUS_NONE
	_layer.add_child(_root)
	Lang.apply_theme_to(_root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.012, 0.016, 0.018, 0.9)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 48.0
	panel.offset_top = 36.0
	panel.offset_right = -48.0
	panel.offset_bottom = -36.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.045, 0.05, 0.98)
	style.border_color = Color(0.28, 0.62, 0.55, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 28.0
	style.content_margin_right = 28.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(box)

	_header = _make_label(20, Color(0.78, 0.93, 0.88, 1.0))
	box.add_child(_header)
	_summary = _make_label(18, Color(0.8, 0.84, 0.82, 1.0))
	box.add_child(_summary)
	_chosen = _make_label(16, Color(0.55, 0.9, 0.62, 1.0))
	box.add_child(_chosen)

	_truth_button = _make_button(_on_truth_pressed)
	_recording_button = _make_button(_on_recording_pressed)
	_escape_button = _make_button(_on_escape_pressed)
	box.add_child(_truth_button)
	box.add_child(_recording_button)
	box.add_child(_escape_button)

	_hint = _make_label(15, Color(0.62, 0.7, 0.68, 1.0))
	box.add_child(_hint)

	_confirm_root = ColorRect.new()
	_confirm_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_root.color = Color(0.0, 0.0, 0.0, 0.62)
	_confirm_root.visible = false
	_confirm_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_confirm_root)

	var confirm_panel := PanelContainer.new()
	confirm_panel.set_anchors_preset(Control.PRESET_CENTER)
	confirm_panel.offset_left = -360.0
	confirm_panel.offset_top = -130.0
	confirm_panel.offset_right = 360.0
	confirm_panel.offset_bottom = 130.0
	var confirm_style := StyleBoxFlat.new()
	confirm_style.bg_color = Color(0.04, 0.05, 0.06, 0.98)
	confirm_style.border_color = Color(0.72, 0.58, 0.28, 0.95)
	confirm_style.set_border_width_all(2)
	confirm_style.set_corner_radius_all(6)
	confirm_style.content_margin_left = 22.0
	confirm_style.content_margin_right = 22.0
	confirm_style.content_margin_top = 18.0
	confirm_style.content_margin_bottom = 16.0
	confirm_panel.add_theme_stylebox_override("panel", confirm_style)
	_confirm_root.add_child(confirm_panel)

	var confirm_box := VBoxContainer.new()
	confirm_box.add_theme_constant_override("separation", 14)
	confirm_panel.add_child(confirm_box)
	_confirm_label = _make_label(20, Color(0.94, 0.9, 0.78, 1.0))
	confirm_box.add_child(_confirm_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	confirm_box.add_child(row)
	_confirm_yes = _make_button(_on_confirm_pressed)
	_confirm_no = _make_button(cancel_confirmation)
	row.add_child(_confirm_yes)
	row.add_child(_confirm_no)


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
	button.custom_minimum_size = Vector2(0, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(callback)
	return button


func _refresh_ui() -> void:
	if _header == null:
		return
	var rtl := Lang.is_rtl()
	_header.text = header_text()
	_summary.text = summary_text()
	_apply_label(_header)
	_apply_label(_summary)
	_apply_label(_chosen)
	_apply_label(_hint)
	_apply_label(_confirm_label)
	_truth_button.text = decision_button_text("the_truth")
	_recording_button.text = decision_button_text("the_last_recording")
	_escape_button.text = decision_button_text("the_escape")
	var locked := InvestigationManager.has_locked_ending()
	_truth_button.disabled = locked or not is_decision_unlocked("the_truth")
	_recording_button.disabled = locked or not is_decision_unlocked("the_last_recording")
	_escape_button.disabled = locked or not is_decision_unlocked("the_escape")
	var buttons: Array[Button] = [_truth_button, _recording_button, _escape_button, _confirm_yes, _confirm_no]
	for button: Button in buttons:
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	if locked:
		var chosen_id := InvestigationManager.get_locked_ending_id()
		var chosen_label := decision_button_text(chosen_id)
		_chosen.text = chosen_label
		_chosen.visible = not chosen_label.is_empty()
	else:
		_chosen.text = ""
		_chosen.visible = false
	_hint.text = "ESC للإغلاق" if rtl else "ESC to close"
	_confirm_yes.text = "تأكيد" if rtl else "Confirm"
	_confirm_no.text = "رجوع" if rtl else "Back"
	if _confirming:
		_confirm_label.text = confirmation_text(_pending_id)


func _apply_label(label: Label) -> void:
	if label == null:
		return
	var rtl := Lang.is_rtl()
	label.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT


func _on_truth_pressed() -> void:
	begin_confirmation("the_truth")


func _on_recording_pressed() -> void:
	begin_confirmation("the_last_recording")


func _on_escape_pressed() -> void:
	begin_confirmation("the_escape")


func _on_confirm_pressed() -> void:
	if _pending_id.is_empty():
		return
	confirm_decision(_pending_id)


func _on_investigation_updated() -> void:
	if _open:
		_refresh_ui()


func _unlock_exit_doors() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var nodes: Array[Node] = tree.get_nodes_in_group("exit_door")
	for node: Node in nodes:
		if node.has_method("unlock_from_terminal"):
			node.call("unlock_from_terminal")


func _notify_exit_unlocked() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var player := tree.get_first_node_in_group("player")
	if player == null:
		return
	if player.has_method("mark_exit_unlocked"):
		player.call("mark_exit_unlocked")
	elif player.has_method("show_notification"):
		player.call("show_notification", Lang.t("exit_toast_case"), 6.5)


func _overlay_blocked() -> bool:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return true
	var player := tree.get_first_node_in_group("player")
	if player != null:
		if bool(player.get("is_dead")) or bool(player.get("is_won")):
			return true
		if bool(player.get("_reading_note")):
			return true
		var pause_panel: Variant = player.get("_pause_panel")
		if pause_panel is CanvasItem and (pause_panel as CanvasItem).visible:
			return true
		var win_panel: Variant = player.get("_win_panel")
		if win_panel is CanvasItem and (win_panel as CanvasItem).visible:
			return true
	var journal := tree.root.find_child("CaseJournal", true, false)
	if journal != null and journal.has_method(&"is_open"):
		var journal_state: Variant = journal.call(&"is_open")
		if journal_state is bool and journal_state:
			return true
	if _lore_reader_open(tree):
		return true
	if _evidence_open(tree):
		return true
	if _ending_open(tree):
		return true
	if _sector_log_open(tree):
		return true
	return false


func _lore_reader_open(tree: SceneTree) -> bool:
	var reader := tree.root.find_child("WARD9LoreReader", true, false)
	if reader is CanvasLayer:
		return (reader as CanvasLayer).visible
	if reader is CanvasItem:
		return (reader as CanvasItem).visible
	return false


func _evidence_open(tree: SceneTree) -> bool:
	var nodes: Array[Node] = tree.get_nodes_in_group(&"evidence_item")
	for node: Node in nodes:
		if not node.has_method(&"is_document_open"):
			continue
		var state: Variant = node.call(&"is_document_open")
		if state is bool and state:
			return true
	return false


func _ending_open(tree: SceneTree) -> bool:
	var nodes: Array[Node] = tree.get_nodes_in_group(&"ending_screen")
	for node: Node in nodes:
		if node == self or not node.has_method(&"is_open"):
			continue
		var state: Variant = node.call(&"is_open")
		if state is bool and state:
			return true
	return false


func _sector_log_open(tree: SceneTree) -> bool:
	var nodes: Array[Node] = tree.get_nodes_in_group(&"hidden_sector_panel")
	for node: Node in nodes:
		if not node.has_method(&"is_log_open"):
			continue
		var state: Variant = node.call(&"is_log_open")
		if state is bool and state:
			return true
	return false
