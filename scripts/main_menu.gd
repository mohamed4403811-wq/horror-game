extends Control

var _title_label: Label
var _controls_panel: ColorRect
var _time: float = 0.0

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.015, 0.022, 1.0)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "WARD 9"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 74)
	_title_label.add_theme_color_override("font_color", Color(0.86, 0.1, 0.1, 1.0))
	vbox.add_child(_title_label)

	var sub := Label.new()
	sub.text = "Find 3 Keys. Hide in Lockers. Escape Alive."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Color(0.68, 0.72, 0.76, 1.0))
	vbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	vbox.add_child(spacer)

	var play_btn := Button.new()
	play_btn.text = "PLAY"
	play_btn.custom_minimum_size = Vector2(240, 50)
	play_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	vbox.add_child(play_btn)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "CONTROLS"
	ctrl_btn.custom_minimum_size = Vector2(240, 46)
	ctrl_btn.pressed.connect(func(): _controls_panel.visible = not _controls_panel.visible)
	vbox.add_child(ctrl_btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT"
	quit_btn.custom_minimum_size = Vector2(240, 46)
	quit_btn.pressed.connect(func(): get_tree().quit())
	vbox.add_child(quit_btn)

	_controls_panel = ColorRect.new()
	_controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_controls_panel.offset_top = -120.0
	_controls_panel.offset_bottom = -20.0
	_controls_panel.color = Color(0.06, 0.06, 0.08, 0.92)
	_controls_panel.visible = false
	add_child(_controls_panel)

	var ctext := Label.new()
	ctext.set_anchors_preset(Control.PRESET_FULL_RECT)
	ctext.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctext.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ctext.text = "WASD: Move  |  Shift: Sprint (Loud)  |  Ctrl: Crouch (Quiet)\nF: Flashlight (Monster sees light!)  |  E: Pick up / Hide / Read  |  ESC: Pause"
	ctext.add_theme_font_size_override("font_size", 17)
	_controls_panel.add_child(ctext)

func _process(delta: float) -> void:
	_time += delta
	if randf() < 0.03:
		_title_label.modulate.a = randf_range(0.35, 1.0)
	else:
		_title_label.modulate.a = lerpf(_title_label.modulate.a, 0.92 + sin(_time * 2.0) * 0.08, 8.0 * delta)