extends Area3D
## Sector S-09 auxiliary panel. Stays sealed until the hidden_sector deduction.

const Lang = preload("res://scripts/lang.gd")

var _revealed: bool = false
var _log_open: bool = false
var _paused_by_log: bool = false
var _last_feedback: String = ""
var _seen_lang: String = ""

var _cover_pivot: Node3D
var _led_mat: StandardMaterial3D
var _led_light: OmniLight3D
var _layer: CanvasLayer
var _log_label: Label
var _log_hint: Label
var _close_button: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false
	add_to_group("hidden_sector_panel")
	_build_prop()
	_build_log()
	call_deferred("_restore_activated_state")


func _process(_delta: float) -> void:
	if not _log_open:
		return
	Lang.ensure_loaded()
	if Lang.current_lang != _seen_lang:
		_seen_lang = Lang.current_lang
		_refresh_log()


func get_prompt(_player: Node3D) -> String:
	if Lang.is_rtl():
		return "[E] لوحة القطاع S-09"
	return "[E] Sector S-09 Panel"


func interact(player: Node3D) -> void:
	if _log_open or _overlay_blocked():
		return
	if not InvestigationManager.is_deduction_unlocked("hidden_sector"):
		_last_feedback = _sealed_text()
		_toast(player, _last_feedback)
		return
	_reveal()
	_last_feedback = _log_text()
	_open_log()


func is_revealed() -> bool:
	return _revealed or BasementSession.s09_panel_activated


func is_log_open() -> bool:
	return _log_open


func get_last_feedback() -> String:
	return _last_feedback


func close_log() -> void:
	if not _log_open:
		return
	_log_open = false
	if _layer != null:
		_layer.visible = false
	var tree := get_tree()
	if _paused_by_log and tree != null:
		tree.paused = false
	_paused_by_log = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _input(event: InputEvent) -> void:
	if not _log_open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.shift_pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code != KEY_ESCAPE and code != KEY_E:
		return
	close_log()
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()



func _restore_activated_state() -> void:
	if not BasementSession.s09_panel_activated or _revealed:
		return
	_revealed = true
	if _led_mat != null:
		_led_mat.albedo_color = Color(0.15, 0.95, 0.42, 1.0)
		_led_mat.emission = Color(0.2, 1.0, 0.45, 1.0)
	if _led_light != null:
		_led_light.light_color = Color(0.2, 1.0, 0.45, 1.0)
		_led_light.light_energy = 0.55
	if _cover_pivot != null:
		_cover_pivot.rotation_degrees.y = -78.0

func _reveal() -> void:
	if _revealed:
		return
	_revealed = true
	BasementSession.mark_s09_panel_activated()
	if _led_mat != null:
		_led_mat.albedo_color = Color(0.15, 0.95, 0.42, 1.0)
		_led_mat.emission = Color(0.2, 1.0, 0.45, 1.0)
	if _led_light != null:
		_led_light.light_color = Color(0.2, 1.0, 0.45, 1.0)
		_led_light.light_energy = 0.55
	if _cover_pivot != null:
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(_cover_pivot, "rotation_degrees:y", -78.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _build_prop() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.14, 0.36, 0.12)
	shape.shape = box
	add_child(shape)

	var housing := StandardMaterial3D.new()
	housing.albedo_color = Color(0.22, 0.24, 0.26, 1.0)
	housing.metallic = 0.62
	housing.roughness = 0.48
	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(0.1, 0.34, 0.16)
	shell.mesh = shell_mesh
	shell.material_override = housing
	add_child(shell)

	_cover_pivot = Node3D.new()
	_cover_pivot.position = Vector3(-0.02, 0.0, -0.08)
	add_child(_cover_pivot)
	var cover_mat := StandardMaterial3D.new()
	cover_mat.albedo_color = Color(0.34, 0.28, 0.12, 1.0)
	cover_mat.metallic = 0.4
	cover_mat.roughness = 0.55
	var cover := MeshInstance3D.new()
	var cover_mesh := BoxMesh.new()
	cover_mesh.size = Vector3(0.02, 0.3, 0.14)
	cover.mesh = cover_mesh
	cover.material_override = cover_mat
	cover.position = Vector3(0.0, 0.0, 0.07)
	_cover_pivot.add_child(cover)

	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.85, 0.45, 0.08, 1.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.5, 0.1, 1.0)
	_led_mat.emission_energy_multiplier = 1.4
	var led := MeshInstance3D.new()
	var led_mesh := BoxMesh.new()
	led_mesh.size = Vector3(0.03, 0.03, 0.02)
	led.mesh = led_mesh
	led.material_override = _led_mat
	led.position = Vector3(-0.04, 0.12, -0.07)
	add_child(led)

	_led_light = OmniLight3D.new()
	_led_light.position = Vector3(-0.08, 0.12, -0.1)
	_led_light.light_color = Color(1.0, 0.5, 0.12, 1.0)
	_led_light.light_energy = 0.18
	_led_light.omni_range = 0.7
	_led_light.shadow_enabled = false
	add_child(_led_light)


func _build_log() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "SectorS09Log"
	_layer.layer = 44
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.visible = false
	add_child(_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	Lang.apply_theme_to(root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.012, 0.014, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -340.0
	panel.offset_top = -150.0
	panel.offset_right = 340.0
	panel.offset_bottom = 150.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.045, 0.04, 0.98)
	style.border_color = Color(0.45, 0.62, 0.32, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_log_label = Label.new()
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.focus_mode = Control.FOCUS_NONE
	_log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_label.add_theme_font_size_override("font_size", 18)
	_log_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.82, 1.0))
	box.add_child(_log_label)
	_log_hint = Label.new()
	_log_hint.focus_mode = Control.FOCUS_NONE
	_log_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_hint.add_theme_font_size_override("font_size", 15)
	_log_hint.add_theme_color_override("font_color", Color(0.62, 0.7, 0.6, 1.0))
	box.add_child(_log_hint)

	var close_button := Button.new()
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(180, 40)
	close_button.pressed.connect(close_log)
	box.add_child(close_button)
	_close_button = close_button


func _open_log() -> void:
	var player: Node = get_tree().get_first_node_in_group(&"player")
	if player != null and player.has_method(&"close_ward_map"):
		player.call(&"close_ward_map")
	_log_open = true
	_seen_lang = Lang.current_lang
	_layer.visible = true
	_refresh_log()
	var tree := get_tree()
	_paused_by_log = tree != null and not tree.paused
	if _paused_by_log and tree != null:
		tree.paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _refresh_log() -> void:
	if _log_label == null:
		return
	var rtl := Lang.is_rtl()
	_log_label.text = _log_text()
	_log_hint.text = "E أو ESC للإغلاق" if rtl else "[E] / [ESC] to close"
	if _close_button != null:
		_close_button.text = "إغلاق" if rtl else "Close"
		_close_button.focus_mode = Control.FOCUS_NONE
	var direction := Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	var align := HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_log_label.text_direction = direction
	_log_hint.text_direction = direction
	_log_label.horizontal_alignment = align
	_log_hint.horizontal_alignment = align


func _sealed_text() -> String:
	if Lang.is_rtl():
		return "لوحة طوارئ مقفولة بقفل إلكتروني — خط الطاقة المخفي ما زال يعمل لكنك تحتاج لفهم مصدره أولاً"
	return "Electronically sealed auxiliary panel — an unlisted power line is still active, but you need to deduce its source first"


func _log_text() -> String:
	if Lang.is_rtl():
		return "الغطاء انفك بهدوء.\nخلية احتجاز سفلية غير مسجّلة تحت القطاع S-09 ما زالت على الخط.\nرمز التجاوز مكتوب بخط دكتور حسن — التشغيل غير مصرح به."
	return "The cover gives way.\nAn unlisted basement holding cell under Sector S-09 is still on the line.\nThe override code is in Dr. Hassan's hand — the feed was never authorized."


func _toast(player: Node, message: String) -> void:
	if player != null and player.has_method("show_notification"):
		player.call("show_notification", message, 5.5)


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
	var journal := tree.root.find_child("CaseJournal", true, false)
	if journal != null and journal.has_method(&"is_open"):
		var journal_state: Variant = journal.call(&"is_open")
		if journal_state is bool and journal_state:
			return true
	var reader := tree.root.find_child("WARD9LoreReader", true, false)
	if reader is CanvasLayer and (reader as CanvasLayer).visible:
		return true
	if reader is CanvasItem and (reader as CanvasItem).visible:
		return true
	var evidence: Array[Node] = tree.get_nodes_in_group(&"evidence_item")
	for node: Node in evidence:
		if not node.has_method(&"is_document_open"):
			continue
		var state: Variant = node.call(&"is_document_open")
		if state is bool and state:
			return true
	var endings: Array[Node] = tree.get_nodes_in_group(&"ending_screen")
	for ending: Node in endings:
		if not ending.has_method(&"is_open"):
			continue
		var ending_state: Variant = ending.call(&"is_open")
		if ending_state is bool and ending_state:
			return true
	var terminals: Array[Node] = tree.get_nodes_in_group(&"security_terminal")
	for terminal: Node in terminals:
		if not terminal.has_method(&"is_open"):
			continue
		var terminal_state: Variant = terminal.call(&"is_open")
		if terminal_state is bool and terminal_state:
			return true
	return false
