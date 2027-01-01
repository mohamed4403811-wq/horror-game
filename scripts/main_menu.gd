extends Control

const Lang = preload("res://scripts/lang.gd")

var _title_label: Label
var _sub_label: Label
var _play_btn: Button
var _diff_btn: Button
var _settings_btn: Button
var _ctrl_btn: Button
var _quit_btn: Button
var _controls_panel: ColorRect
var _ctrl_label: Label

var _settings_panel: ColorRect
var _lang_btn: Button
var _vol_label: Label
var _sens_label: Label
var _back_btn: Button

var _time: float = 0.0

func _ready() -> void:
	Lang.ensure_loaded()
	Lang.apply_theme_to(self)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	_build_ui()
	_refresh_texts()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.015, 0.014, 0.02, 1.0)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 76)
	_title_label.add_theme_color_override("font_color", Color(0.88, 0.1, 0.1, 1.0))
	vbox.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_size_override("font_size", 20)
	_sub_label.add_theme_color_override("font_color", Color(0.72, 0.75, 0.78, 1.0))
	vbox.add_child(_sub_label)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(sp)

	_play_btn = _make_btn(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	vbox.add_child(_play_btn)

	_diff_btn = _make_btn(func():
		Lang.cycle_difficulty()
		_refresh_texts()
	)
	vbox.add_child(_diff_btn)

	_settings_btn = _make_btn(func():
		_controls_panel.visible = false
		_settings_panel.visible = true
	)
	vbox.add_child(_settings_btn)

	_ctrl_btn = _make_btn(func(): _controls_panel.visible = not _controls_panel.visible)
	vbox.add_child(_ctrl_btn)

	_quit_btn = _make_btn(func(): get_tree().quit())
	vbox.add_child(_quit_btn)

	_controls_panel = ColorRect.new()
	_controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_controls_panel.offset_top = -115.0
	_controls_panel.offset_bottom = -18.0
	_controls_panel.color = Color(0.06, 0.06, 0.08, 0.94)
	_controls_panel.visible = false
	add_child(_controls_panel)

	_ctrl_label = Label.new()
	_ctrl_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ctrl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ctrl_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ctrl_label.add_theme_font_size_override("font_size", 18)
	_controls_panel.add_child(_ctrl_label)

	_settings_panel = ColorRect.new()
	_settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_panel.color = Color(0.015, 0.015, 0.024, 0.95)
	_settings_panel.visible = false
	add_child(_settings_panel)

	var sbox := VBoxContainer.new()
	sbox.set_anchors_preset(Control.PRESET_CENTER)
	sbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	sbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sbox.add_theme_constant_override("separation", 16)
	_settings_panel.add_child(sbox)

	_lang_btn = _make_btn(func():
		Lang.toggle_language()
		_refresh_texts()
	)
	sbox.add_child(_lang_btn)

	_vol_label = Label.new()
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vol_label.add_theme_font_size_override("font_size", 19)
	sbox.add_child(_vol_label)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = Lang.master_volume
	vol_slider.custom_minimum_size = Vector2(280, 26)
	vol_slider.value_changed.connect(func(v: float):
		Lang.master_volume = v
		Lang.apply_audio_volume()
		Lang.save_settings()
		_vol_label.text = Lang.t("volume_lbl") % int(round(v * 100.0))
	)
	sbox.add_child(vol_slider)

	_sens_label = Label.new()
	_sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sens_label.add_theme_font_size_override("font_size", 19)
	sbox.add_child(_sens_label)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.0008
	sens_slider.max_value = 0.005
	sens_slider.step = 0.0002
	sens_slider.value = Lang.mouse_sensitivity
	sens_slider.custom_minimum_size = Vector2(280, 26)
	sens_slider.value_changed.connect(func(v: float):
		Lang.mouse_sensitivity = v
		Lang.save_settings()
		_sens_label.text = Lang.t("sens_lbl") % int(round((v / 0.005) * 100.0))
	)
	sbox.add_child(sens_slider)

	_back_btn = _make_btn(func(): _settings_panel.visible = false)
	sbox.add_child(_back_btn)

func _make_btn(cb: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(270, 46)
	btn.add_theme_font_size_override("font_size", 20)
	btn.pressed.connect(cb)
	return btn

func _refresh_texts() -> void:
	_title_label.text = Lang.t("title")
	_sub_label.text = Lang.t("subtitle")
	_play_btn.text = Lang.t("play")
	_diff_btn.text = Lang.get_difficulty_text()
	_settings_btn.text = Lang.t("settings")
	_ctrl_btn.text = Lang.t("controls")
	_quit_btn.text = Lang.t("quit")
	_ctrl_label.text = Lang.t("controls_text")
	_lang_btn.text = Lang.t("language_btn")
	_vol_label.text = Lang.t("volume_lbl") % int(round(Lang.master_volume * 100.0))
	_sens_label.text = Lang.t("sens_lbl") % int(round((Lang.mouse_sensitivity / 0.005) * 100.0))
	_back_btn.text = Lang.t("back")

func _process(delta: float) -> void:
	_time += delta
	if randf() < 0.03:
		_title_label.modulate.a = randf_range(0.35, 1.0)
	else:
		_title_label.modulate.a = lerpf(_title_label.modulate.a, 0.92 + sin(_time * 2.0) * 0.08, 8.0 * delta)