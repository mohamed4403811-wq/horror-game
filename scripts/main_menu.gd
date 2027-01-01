extends Control

const Lang = preload("res://scripts/lang.gd")

const BG_CANDIDATES: PackedStringArray = [
	"res://assets/textures/ui/main_menu_bg.jpg",
	"res://assets/textures/ui/main_menu_bg.png",
]

var _bg_root: Control
var _bg_image: TextureRect
var _bg_fallback: TextureRect
var _flicker: ColorRect
var _vignette: TextureRect
var _title_slot: Control
var _title_label: Label
var _title_glow: Label
var _sub_label: Label
var _play_btn: Button
var _settings_btn: Button
var _lang_btn: Button
var _quit_btn: Button
var _menu_column: Control
var _poly_haven_credit: Label

var _settings_root: Control
var _settings_title: Label
var _quality_btn: Button
var _fps_btn: Button
var _vsync_btn: Button
var _show_fps_btn: Button
var _fullscreen_btn: Button
var _vol_label: Label
var _sens_label: Label
var _back_btn: Button
var _vol_slider: HSlider
var _sens_slider: HSlider

var _ambient: AudioStreamPlayer
var _time: float = 0.0
var _flicker_hold: float = 0.0
var _flicker_alpha: float = 0.0

func _ready() -> void:
	Lang.ensure_loaded()
	Lang.apply_theme_to(self)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_background()
	_build_menu()
	_build_settings()
	_poly_haven_credit = get_node_or_null("PolyHavenCredit") as Label
	if _poly_haven_credit != null:
		_poly_haven_credit.z_index = 1
		_poly_haven_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_try_ambient()
	if not SettingsManager.settings_changed.is_connected(_refresh_texts):
		SettingsManager.settings_changed.connect(_refresh_texts)
	_refresh_texts()

func _exit_tree() -> void:
	if _ambient != null and is_instance_valid(_ambient):
		_ambient.stop()

func _process(delta: float) -> void:
	_time += delta
	_animate_background(delta)
	_animate_title()

func _play_game() -> void:
	InvestigationManager.reset_case()
	if _ambient != null and is_instance_valid(_ambient):
		_ambient.stop()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _toggle_language() -> void:
	Lang.toggle_language()
	_refresh_texts()

func _open_settings() -> void:
	_settings_root.visible = true
	_menu_column.visible = false
	if _poly_haven_credit != null:
		_poly_haven_credit.visible = false
	_refresh_texts()

func _close_settings() -> void:
	_settings_root.visible = false
	_menu_column.visible = true
	if _poly_haven_credit != null:
		_poly_haven_credit.visible = true

func _build_background() -> void:
	_bg_root = Control.new()
	_bg_root.name = "Background"
	_bg_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_root.clip_contents = true
	_bg_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_root)

	_bg_fallback = TextureRect.new()
	_bg_fallback.name = "FallbackGradient"
	_bg_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_fallback.offset_left = -48.0
	_bg_fallback.offset_top = -48.0
	_bg_fallback.offset_right = 48.0
	_bg_fallback.offset_bottom = 48.0
	_bg_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_fallback.stretch_mode = TextureRect.STRETCH_SCALE
	_bg_fallback.texture = _make_fallback_gradient()
	_bg_root.add_child(_bg_fallback)

	_bg_image = TextureRect.new()
	_bg_image.name = "MenuPhoto"
	_bg_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_image.offset_left = -56.0
	_bg_image.offset_top = -56.0
	_bg_image.offset_right = 56.0
	_bg_image.offset_bottom = 56.0
	_bg_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var photo := _load_background()
	_bg_image.texture = photo
	_bg_image.visible = photo != null
	_bg_root.add_child(_bg_image)

	_flicker = ColorRect.new()
	_flicker.name = "FluorescentFlicker"
	_flicker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flicker.color = Color(0.72, 0.9, 0.84, 0.0)
	_flicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_root.add_child(_flicker)

	_vignette = TextureRect.new()
	_vignette.name = "BloodVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.texture = _make_vignette()
	add_child(_vignette)

func _build_menu() -> void:
	_menu_column = MarginContainer.new()
	_menu_column.name = "MenuColumn"
	_menu_column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_menu_column.offset_left = 64.0
	_menu_column.offset_top = 72.0
	_menu_column.offset_right = 560.0
	_menu_column.offset_bottom = -48.0
	_menu_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu_column)

	var vbox := VBoxContainer.new()
	vbox.name = "MenuButtons"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_column.add_child(vbox)

	_title_slot = Control.new()
	_title_slot.custom_minimum_size = Vector2(460, 108)
	_title_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title_slot)

	_title_glow = Label.new()
	_title_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_glow.add_theme_font_size_override("font_size", 78)
	_title_glow.add_theme_color_override("font_color", Color(0.62, 0.0, 0.04, 0.55))
	_title_glow.add_theme_color_override("font_outline_color", Color(0.45, 0.0, 0.02, 0.85))
	_title_glow.add_theme_constant_override("outline_size", 16)
	_title_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_slot.add_child(_title_glow)

	_title_label = Label.new()
	_title_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_label.add_theme_font_size_override("font_size", 74)
	_title_label.add_theme_color_override("font_color", Color(0.86, 0.08, 0.09, 1.0))
	_title_label.add_theme_color_override("font_outline_color", Color(0.18, 0.0, 0.02, 0.95))
	_title_label.add_theme_constant_override("outline_size", 6)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_slot.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.custom_minimum_size = Vector2(420, 52)
	_sub_label.add_theme_font_size_override("font_size", 18)
	_sub_label.add_theme_color_override("font_color", Color(0.72, 0.74, 0.73, 0.92))
	vbox.add_child(_sub_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(spacer)

	_play_btn = _make_button(_play_game)
	vbox.add_child(_play_btn)
	_settings_btn = _make_button(_open_settings)
	vbox.add_child(_settings_btn)
	_lang_btn = _make_button(_toggle_language)
	vbox.add_child(_lang_btn)
	_quit_btn = _make_button(func() -> void: get_tree().quit())
	vbox.add_child(_quit_btn)

func _build_settings() -> void:
	_settings_root = Control.new()
	_settings_root.name = "SettingsModal"
	_settings_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_root.visible = false
	_settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_settings_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.012, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 56.0
	panel.offset_top = -280.0
	panel.offset_right = 520.0
	panel.offset_bottom = 280.0
	panel.add_theme_stylebox_override("panel", _panel_style())
	_settings_root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	_settings_title = Label.new()
	_settings_title.add_theme_font_size_override("font_size", 32)
	_settings_title.add_theme_color_override("font_color", Color(0.86, 0.12, 0.12, 1))
	box.add_child(_settings_title)

	_quality_btn = _make_button(func() -> void: SettingsManager.cycle_quality())
	box.add_child(_quality_btn)
	_fps_btn = _make_button(func() -> void: SettingsManager.cycle_fps_limit())
	box.add_child(_fps_btn)
	_vsync_btn = _make_button(func() -> void: SettingsManager.set_vsync(not SettingsManager.vsync))
	box.add_child(_vsync_btn)
	_show_fps_btn = _make_button(func() -> void: SettingsManager.set_show_fps(not SettingsManager.show_fps))
	box.add_child(_show_fps_btn)
	_fullscreen_btn = _make_button(func() -> void: SettingsManager.set_fullscreen(not SettingsManager.fullscreen))
	box.add_child(_fullscreen_btn)

	_vol_label = Label.new()
	_vol_label.add_theme_font_size_override("font_size", 18)
	_vol_label.add_theme_color_override("font_color", Color(0.82, 0.82, 0.8, 1))
	box.add_child(_vol_label)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.01
	_vol_slider.value = SettingsManager.master_volume
	_vol_slider.custom_minimum_size = Vector2(380, 28)
	_vol_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.set_master_volume(v)
		_vol_label.text = Lang.t("volume_lbl") % int(round(v * 100.0))
	)
	box.add_child(_vol_slider)

	_sens_label = Label.new()
	_sens_label.add_theme_font_size_override("font_size", 18)
	_sens_label.add_theme_color_override("font_color", Color(0.82, 0.82, 0.8, 1))
	box.add_child(_sens_label)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.2
	_sens_slider.max_value = 2.5
	_sens_slider.step = 0.05
	_sens_slider.value = SettingsManager.mouse_sensitivity
	_sens_slider.custom_minimum_size = Vector2(380, 28)
	_sens_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.set_mouse_sensitivity(v)
		_sens_label.text = Lang.t("sens_lbl") % int(round(v * 100.0))
	)
	box.add_child(_sens_slider)

	_back_btn = _make_button(_close_settings)
	box.add_child(_back_btn)

func _refresh_texts() -> void:
	var rtl := Lang.is_rtl()
	var align := HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_title_label.text = Lang.t("title")
	_title_glow.text = Lang.t("title")
	_title_label.horizontal_alignment = align
	_title_glow.horizontal_alignment = align
	_sub_label.text = Lang.t("subtitle")
	_sub_label.horizontal_alignment = align
	_play_btn.text = Lang.t("play")
	_settings_btn.text = Lang.t("settings")
	_lang_btn.text = Lang.t("language_btn")
	_quit_btn.text = Lang.t("quit")
	if _poly_haven_credit != null:
		_poly_haven_credit.horizontal_alignment = align
		_poly_haven_credit.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
		_poly_haven_credit.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	var menu_buttons: Array[Button] = [_play_btn, _settings_btn, _lang_btn, _quit_btn]
	for btn in menu_buttons:
		btn.alignment = align

	_settings_title.text = Lang.t("settings_title")
	_settings_title.horizontal_alignment = align
	_quality_btn.text = "%s: %s" % [Lang.t("quality"), Lang.t("quality_%d" % SettingsManager.quality)]
	var fps_value := Lang.t("fps_unlimited")
	if SettingsManager.fps_limit > 0:
		fps_value = str(SettingsManager.fps_limit)
	_fps_btn.text = "%s: %s" % [Lang.t("fps_limit"), fps_value]
	_vsync_btn.text = "%s: %s" % [Lang.t("vsync"), Lang.t("opt_on") if SettingsManager.vsync else Lang.t("opt_off")]
	_show_fps_btn.text = "%s: %s" % [Lang.t("show_fps"), Lang.t("opt_on") if SettingsManager.show_fps else Lang.t("opt_off")]
	_fullscreen_btn.text = "%s: %s" % [Lang.t("fullscreen"), Lang.t("opt_on") if SettingsManager.fullscreen else Lang.t("opt_off")]
	_vol_label.text = Lang.t("volume_lbl") % int(round(SettingsManager.master_volume * 100.0))
	_sens_label.text = Lang.t("sens_lbl") % int(round(SettingsManager.mouse_sensitivity * 100.0))
	_vol_label.horizontal_alignment = align
	_sens_label.horizontal_alignment = align
	_back_btn.text = Lang.t("back")
	var settings_buttons: Array[Button] = [_quality_btn, _fps_btn, _vsync_btn, _show_fps_btn, _fullscreen_btn, _back_btn]
	for settings_btn in settings_buttons:
		settings_btn.alignment = align
	_vol_slider.set_value_no_signal(SettingsManager.master_volume)
	_sens_slider.set_value_no_signal(SettingsManager.mouse_sensitivity)

func _animate_background(delta: float) -> void:
	var zoom := 1.06 + sin(_time * 0.055) * 0.035
	var drift := Vector2(sin(_time * 0.031) * 22.0, cos(_time * 0.024) * 14.0)
	_apply_ken(zoom, drift)
	_flicker_hold -= delta
	if _flicker_hold <= 0.0:
		_flicker_hold = randf_range(0.04, 0.55)
		if randf() < 0.18:
			_flicker_alpha = randf_range(0.05, 0.16)
		elif randf() < 0.08:
			_flicker_alpha = randf_range(0.18, 0.34)
		else:
			_flicker_alpha = randf_range(0.0, 0.035)
	var shown := lerpf(_flicker.color.a, _flicker_alpha, clampf(delta * 14.0, 0.0, 1.0))
	_flicker.color.a = shown
	var pulse := 0.78 + sin(_time * 1.35) * 0.08
	if randf() < 0.01:
		pulse *= randf_range(0.55, 0.8)
	_vignette.modulate = Color(1, 1, 1, pulse)

func _apply_ken(zoom: float, drift: Vector2) -> void:
	var targets: Array[TextureRect] = [_bg_fallback]
	if _bg_image.visible:
		targets.append(_bg_image)
	for item in targets:
		item.scale = Vector2(zoom, zoom)
		item.pivot_offset = item.size * 0.5
		item.offset_left = -56.0 + drift.x
		item.offset_top = -56.0 + drift.y
		item.offset_right = 56.0 + drift.x
		item.offset_bottom = 56.0 + drift.y

func _animate_title() -> void:
	var jitter := Vector2.ZERO
	var alpha := 0.94 + sin(_time * 2.4) * 0.05
	if randf() < 0.07:
		jitter = Vector2(randf_range(-1.8, 1.8), randf_range(-1.1, 1.1))
	if randf() < 0.035:
		alpha = randf_range(0.28, 0.62)
	_title_label.offset_left = jitter.x
	_title_label.offset_top = jitter.y
	_title_label.offset_right = jitter.x
	_title_label.offset_bottom = jitter.y
	_title_glow.offset_left = jitter.x + 1.5
	_title_glow.offset_top = jitter.y + 3.0
	_title_glow.offset_right = jitter.x + 1.5
	_title_glow.offset_bottom = jitter.y + 3.0
	_title_label.modulate.a = alpha
	_title_glow.modulate.a = 0.42 + sin(_time * 1.6) * 0.12

func _load_background() -> Texture2D:
	for path in BG_CANDIDATES:
		if not ResourceLoader.exists(path):
			continue
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null

func _try_ambient() -> void:
	var path := _find_ambient_path()
	if path == "":
		return
	if not ResourceLoader.exists(path):
		return
	var res: Resource = null
	if ResourceLoader.exists(path):
		res = load(path)
	if res == null or not (res is AudioStream):
		return
	var stream := res as AudioStream
	if "loop" in stream:
		stream.set("loop", true)
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_ambient = AudioStreamPlayer.new()
	_ambient.name = "MenuAmbient"
	_ambient.stream = stream
	_ambient.volume_db = linear_to_db(0.18)
	_ambient.bus = "Master"
	add_child(_ambient)
	_ambient.play()

func _find_ambient_path() -> String:
	var named: PackedStringArray = PackedStringArray([
		"res://assets/audio/menu_ambient.ogg",
		"res://assets/audio/menu_ambient.wav",
		"res://assets/audio/ambient_loop.ogg",
		"res://assets/audio/horror_ambient.ogg",
		"res://assets/audio/ambience.ogg",
		"res://assets/audio/ward_ambient.ogg",
	])
	for path in named:
		if ResourceLoader.exists(path):
			return path
	var dir := DirAccess.open("res://assets/audio")
	if dir == null:
		return ""
	var files := dir.get_files()
	for file_name in files:
		if file_name.begins_with("."):
			continue
		var lower := file_name.to_lower()
		var audio_file := lower.ends_with(".ogg") or lower.ends_with(".wav") or lower.ends_with(".mp3")
		var ambient_name := "ambient" in lower or "menu" in lower or "loop" in lower or "atmo" in lower
		if audio_file and ambient_name:
			return "res://assets/audio/%s" % file_name
	return ""

func _make_button(cb: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(390, 48)
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color(0.9, 0.88, 0.84, 1))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.92, 1))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.82, 0.8, 1))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.92, 1))
	var normal := _button_style(Color(0.03, 0.02, 0.025, 0.78), Color(0.42, 0.05, 0.07, 0.9))
	var hover := _button_style(Color(0.16, 0.02, 0.03, 0.9), Color(0.82, 0.08, 0.1, 1))
	var pressed := _button_style(Color(0.28, 0.02, 0.04, 0.95), Color(0.95, 0.16, 0.14, 1))
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.pressed.connect(cb)
	return btn

func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	style.corner_radius_top_left = 2
	style.corner_radius_top_right = 2
	style.corner_radius_bottom_left = 2
	style.corner_radius_bottom_right = 2
	return style

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.012, 0.018, 0.94)
	style.border_color = Color(0.55, 0.05, 0.07, 0.95)
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 16
	return style

func _make_vignette() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.25, 0.72, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.2, 0.0, 0.02, 0.0),
		Color(0.28, 0.0, 0.02, 0.28),
		Color(0.22, 0.0, 0.015, 0.78),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 512
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.48)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex

func _make_fallback_gradient() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.01, 0.012, 0.018, 1),
		Color(0.045, 0.008, 0.014, 1),
		Color(0.02, 0.012, 0.018, 1),
		Color(0.005, 0.004, 0.008, 1),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 8
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex
