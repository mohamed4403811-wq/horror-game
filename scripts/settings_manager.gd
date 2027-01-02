extends Node

const SETTINGS_PATH := "user://settings.cfg"
const Lang = preload("res://scripts/lang.gd")

const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2
const QUALITY_ULTRA := 3

const LOOK_BASE := 0.0022
const FPS_OPTIONS: Array[int] = [30, 60, 90, 120, 144, 0]

signal settings_changed

var quality: int = QUALITY_HIGH
var fps_limit: int = 60
var vsync: bool = true
var show_fps: bool = false
var fullscreen: bool = false
var master_volume: float = 0.85
var mouse_sensitivity: float = 1.0
var reduced_sudden_audio: bool = false

var _fps_layer: CanvasLayer
var _fps_label: Label
var _env_baseline: Dictionary = {}

func _ready() -> void:
	_load_or_seed()
	_apply_runtime()
	_ensure_fps_overlay()
	var tree := get_tree()
	if tree != null and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	_apply_world_environments.call_deferred()
	_propagate_reduced_sudden_audio.call_deferred()

func _process(_delta: float) -> void:
	if not show_fps:
		return
	if _fps_label == null or not is_instance_valid(_fps_label):
		return
	_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func get_mouse_sensitivity() -> float:
	return mouse_sensitivity

func get_look_sensitivity() -> float:
	return LOOK_BASE * mouse_sensitivity

func set_quality(value: int) -> void:
	quality = clampi(value, QUALITY_LOW, QUALITY_ULTRA)
	_apply_viewport()
	_apply_world_environments()
	_commit()

func cycle_quality() -> void:
	set_quality((quality + 1) % 4)

func set_fps_limit(value: int) -> void:
	fps_limit = _sanitize_fps(value)
	_apply_display()
	_commit()

func cycle_fps_limit() -> void:
	var idx := FPS_OPTIONS.find(fps_limit)
	if idx < 0:
		idx = 0
	set_fps_limit(FPS_OPTIONS[(idx + 1) % FPS_OPTIONS.size()])

func set_vsync(enabled: bool) -> void:
	vsync = enabled
	_apply_display()
	_commit()

func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	_ensure_fps_overlay()
	if _fps_label != null and is_instance_valid(_fps_label):
		_fps_label.visible = show_fps
		if show_fps:
			_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_commit()

func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_display()
	_commit()

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_audio()
	_commit()

func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.2, 2.5)
	_commit()

func set_reduced_sudden_audio(enabled: bool) -> void:
	reduced_sudden_audio = enabled
	_propagate_reduced_sudden_audio()
	_commit()

func _propagate_reduced_sudden_audio() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var director: Node = tree.root.get_node_or_null(^"HorrorDirector")
	if director == null:
		return
	if director.has_method(&"set_reduced_sudden_audio"):
		director.call(&"set_reduced_sudden_audio", reduced_sudden_audio)
		return
	if &"reduced_sudden_audio" in director:
		director.set(&"reduced_sudden_audio", reduced_sudden_audio)

func _commit() -> void:
	_sync_lang()
	_save()
	settings_changed.emit()

func _load_or_seed() -> void:
	Lang.ensure_loaded()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		master_volume = clampf(Lang.master_volume, 0.0, 1.0)
		var raw := Lang.mouse_sensitivity
		if raw > 0.0:
			mouse_sensitivity = clampf(raw / LOOK_BASE, 0.2, 2.5)
		reduced_sudden_audio = false
		_sync_lang()
		_save()
		return
	quality = clampi(_cfg_int(cfg, "video", "quality", QUALITY_HIGH), QUALITY_LOW, QUALITY_ULTRA)
	fps_limit = _sanitize_fps(_cfg_int(cfg, "video", "fps_limit", 60))
	vsync = _cfg_bool(cfg, "video", "vsync", true)
	show_fps = _cfg_bool(cfg, "video", "show_fps", false)
	fullscreen = _cfg_bool(cfg, "video", "fullscreen", false)
	master_volume = clampf(_cfg_float(cfg, "audio", "master_volume", 0.85), 0.0, 1.0)
	mouse_sensitivity = clampf(_cfg_float(cfg, "controls", "mouse_sensitivity", 1.0), 0.2, 2.5)
	reduced_sudden_audio = _cfg_bool(cfg, "audio", "reduced_sudden_audio", false)
	_sync_lang()

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "reduced_sudden_audio", reduced_sudden_audio)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.save(SETTINGS_PATH)

func _sync_lang() -> void:
	Lang.ensure_loaded()
	Lang.master_volume = master_volume
	Lang.mouse_sensitivity = get_look_sensitivity()
	Lang.save_settings()

func _apply_runtime() -> void:
	_apply_display()
	_apply_viewport()
	_apply_audio()
	_apply_world_environments()

func _apply_display() -> void:
	Engine.max_fps = fps_limit
	if DisplayServer.get_name() == "headless":
		return
	var vsync_mode := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)
	var win_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(win_mode)

func _apply_audio() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx < 0:
		return
	var vol := clampf(master_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(idx, vol <= 0.001)

func _apply_viewport() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var vp := tree.root
	var scale := _scale_for(quality)
	var msaa := _msaa_for(quality)
	var shadows := _shadow_for(quality)
	vp.scaling_3d_scale = scale
	vp.msaa_3d = msaa
	vp.positional_shadow_atlas_size = shadows
	if "directional_shadow_size" in vp:
		vp.set("directional_shadow_size", shadows)
	if "use_taa" in vp:
		vp.use_taa = quality >= QUALITY_ULTRA
	if "screen_space_aa" in vp:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	ProjectSettings.set_setting("rendering/scaling_3d/scale", scale)
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", msaa as int)
	ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/size", shadows)
	ProjectSettings.set_setting("rendering/lights_and_shadows/positional_shadow/atlas_size", shadows)
	RenderingServer.directional_shadow_atlas_set_size(shadows, true)

func _apply_world_environments() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	_visit_for_env(tree.root)

func _visit_for_env(node: Node) -> void:
	if node is WorldEnvironment:
		var world_env := node as WorldEnvironment
		if world_env != null and world_env.environment != null:
			_tune_environment(world_env.environment, quality)
	for child in node.get_children():
		_visit_for_env(child)

func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		var world_env := node as WorldEnvironment
		if world_env != null and world_env.environment != null:
			_tune_environment(world_env.environment, quality)

func _tune_environment(env: Environment, level: int) -> void:
	var id := env.get_instance_id()
	if not _env_baseline.has(id):
		_env_baseline[id] = {
			"fog_enabled": env.fog_enabled,
			"fog_density": env.fog_density,
			"volumetric_fog_enabled": env.volumetric_fog_enabled,
			"volumetric_fog_density": env.volumetric_fog_density,
			"glow_enabled": env.glow_enabled,
			"glow_intensity": env.glow_intensity,
			"glow_strength": env.glow_strength,
			"ssao_enabled": env.ssao_enabled,
			"ssao_intensity": env.ssao_intensity,
			"ssao_radius": env.ssao_radius,
			"ssil_enabled": env.ssil_enabled,
		}
	var base: Dictionary = _env_baseline[id]
	var fog_density := _as_float(base.get("fog_density", 0.05), 0.05)
	var vol_on := _as_bool(base.get("volumetric_fog_enabled", false), false)
	var vol_density := _as_float(base.get("volumetric_fog_density", 0.0), 0.0)
	var glow_on := _as_bool(base.get("glow_enabled", false), false)
	var glow_intensity := _as_float(base.get("glow_intensity", 0.8), 0.8)
	var glow_strength := _as_float(base.get("glow_strength", 1.0), 1.0)
	var ssao_on := _as_bool(base.get("ssao_enabled", false), false)
	var ssao_intensity := _as_float(base.get("ssao_intensity", 1.0), 1.0)
	var ssao_radius := _as_float(base.get("ssao_radius", 1.0), 1.0)
	var _ssil_on := _as_bool(base.get("ssil_enabled", false), false)
	var effective_glow_intensity := glow_intensity if glow_on and glow_intensity > 0.05 else 0.8

	env.fog_enabled = true
	env.fog_density = fog_density
	env.ssao_radius = ssao_radius if ssao_radius > 0.05 else 1.0

	if level <= QUALITY_LOW:
		env.glow_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false
		env.fog_density = maxf(fog_density * 0.8, 0.01)
	elif level == QUALITY_MEDIUM:
		env.glow_enabled = true
		env.glow_intensity = effective_glow_intensity * 0.75
		env.glow_strength = glow_strength if glow_on else 1.0
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.volumetric_fog_enabled = false
	elif level == QUALITY_HIGH:
		env.glow_enabled = true
		env.glow_intensity = effective_glow_intensity
		env.glow_strength = glow_strength if glow_on else 1.0
		env.ssao_enabled = true
		env.ssao_intensity = ssao_intensity if ssao_on and ssao_intensity > 0.05 else 1.0
		env.ssao_radius = ssao_radius if ssao_radius > 0.05 else 1.0
		env.ssil_enabled = true
		if _ssil_on:
			env.ssil_radius = env.ssil_radius
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = vol_density if vol_on and vol_density > 0.0 else 0.03
	else:
		env.glow_enabled = true
		env.glow_intensity = glow_intensity if glow_intensity > 0.05 else 0.55
		env.glow_strength = maxf(glow_strength, 0.65)
		env.ssao_enabled = true
		env.ssao_intensity = ssao_intensity if ssao_intensity > 0.05 else 1.1
		env.ssao_radius = ssao_radius if ssao_radius > 0.05 else 1.0
		env.ssil_enabled = true
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = vol_density if vol_on and vol_density > 0.0 else 0.03

func _ensure_fps_overlay() -> void:
	if _fps_layer != null and is_instance_valid(_fps_layer):
		return
	_fps_layer = CanvasLayer.new()
	_fps_layer.name = "FpsOverlay"
	_fps_layer.layer = 128
	add_child(_fps_layer)

	var root_ctrl := Control.new()
	root_ctrl.name = "FpsRoot"
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_layer.add_child(root_ctrl)

	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_label.offset_left = -150.0
	_fps_label.offset_top = 10.0
	_fps_label.offset_right = -14.0
	_fps_label.offset_bottom = 36.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.82, 0.9, 0.86, 0.92))
	_fps_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_fps_label.add_theme_constant_override("shadow_offset_x", 1)
	_fps_label.add_theme_constant_override("shadow_offset_y", 1)
	_fps_label.visible = show_fps
	_fps_label.text = "0 FPS"
	root_ctrl.add_child(_fps_label)

func _scale_for(level: int) -> float:
	match level:
		QUALITY_LOW:
			return 0.5
		QUALITY_MEDIUM:
			return 0.75
		QUALITY_ULTRA:
			return 1.0
		_:
			return 1.0

func _msaa_for(level: int) -> Viewport.MSAA:
	match level:
		QUALITY_LOW:
			return Viewport.MSAA_DISABLED
		QUALITY_MEDIUM:
			return Viewport.MSAA_2X
		QUALITY_ULTRA:
			return Viewport.MSAA_4X
		_:
			return Viewport.MSAA_2X

func _shadow_for(level: int) -> int:
	match level:
		QUALITY_LOW:
			return 1024
		QUALITY_MEDIUM:
			return 2048
		QUALITY_ULTRA:
			return 8192
		_:
			return 4096

func _sanitize_fps(value: int) -> int:
	for option in FPS_OPTIONS:
		if option == value:
			return value
	return 60

func _cfg_float(cfg: ConfigFile, section: String, key: String, fallback: float) -> float:
	return _as_float(cfg.get_value(section, key, fallback), fallback)

func _cfg_int(cfg: ConfigFile, section: String, key: String, fallback: int) -> int:
	return _as_int(cfg.get_value(section, key, fallback), fallback)

func _cfg_bool(cfg: ConfigFile, section: String, key: String, fallback: bool) -> bool:
	return _as_bool(cfg.get_value(section, key, fallback), fallback)

func _as_float(raw: Variant, fallback: float) -> float:
	if raw is float:
		return raw
	if raw is int:
		return float(raw)
	return fallback

func _as_int(raw: Variant, fallback: int) -> int:
	if raw is int:
		return raw
	if raw is float:
		return int(raw)
	return fallback

func _as_bool(raw: Variant, fallback: bool) -> bool:
	if raw is bool:
		return raw
	return fallback
