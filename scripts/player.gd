extends CharacterBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const HDAssetLoader = preload("res://scripts/hd_asset_loader.gd")
const Lang = preload("res://scripts/lang.gd")
const ThrownBottleScript = preload("res://scripts/thrown_bottle.gd")
const WardMapScript = preload("res://scripts/ward_map.gd")

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.75
@export var crouch_speed: float = 1.6
@export var max_stamina: float = 100.0
@export var stamina_drain_rate: float = 23.0
@export var stamina_regen_rate: float = 16.0
@export var max_battery: float = 100.0
@export var battery_drain_rate: float = 0.8
@export var bob_frequency: float = 9.0
@export var bob_amplitude: float = 0.045
@export var total_keys_needed: int = 3
@export var custom_footsteps: Array[AudioStream] = []
@export var custom_ambience: AudioStream

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var flashlight_pivot: Node3D = $Head/Camera3D/FlashlightPivot
@onready var flashlight: SpotLight3D = $Head/Camera3D/FlashlightPivot/SpotLight3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var hud: CanvasLayer = $HUD
@onready var hint_label: Label = $HUD/HintLabel
@onready var stamina_bar: ProgressBar = $HUD/StaminaBar
@onready var battery_label: Label = $HUD/BatteryLabel

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var stamina: float = 100.0
var stamina_exhausted: bool = false
var battery: float = 100.0
var flashlight_on: bool = true
var current_noise_level: float = 0.0
var adrenaline_time: float = 0.0
var keys_collected: int = 0
var bottles_count: int = 0
var is_hidden: bool = false
var is_dead: bool = false
var is_won: bool = false
var case_exit_ready: bool = false

var _elapsed_time: float = 0.0
var _bob_time: float = 0.0
var _step_played_this_cycle: bool = false
var _sway_target: Vector2 = Vector2.ZERO
var _base_flashlight_energy: float = 4.6
var _shake_strength: float = 0.0
var _shake_decay: float = 6.0
var _flashlight_glitch_timer: float = 0.0
var _pant_timer: float = 0.0
var _current_danger: float = 0.0

var _current_locker: Node3D = null
var _hide_base_yaw: float = 0.0
var _hide_yaw_offset: float = 0.0
var _reading_note: bool = false
var _map_open: bool = false
var _current_interactable: Node = null

var _footstep_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _pant_player: AudioStreamPlayer
var _footstep_streams: Array[AudioStream] = []
var _heartbeat_timer: float = 0.0

var _ui_root: Control
var _grain_mat: ShaderMaterial
var _locker_overlay: Control
var _hide_hint_label: Label
var _crosshair: ColorRect
var _prompt_label: Label
var _objective_label: Label
var _bottles_label: Label
var _stealth_label: Label
var _notif_label: Label
var _notif_timer: float = 0.0
var _onboard_panel: ColorRect
var _onboard_label: Label
var _onboard_time: float = 0.0
const _ONBOARD_SECONDS := 10.0
const _ONBOARD_FADE := 2.4
var _note_panel: ColorRect
var _note_title_label: Label
var _note_body_label: Label
var _note_close_label: Label

var _map_panel: ColorRect
var _map_canvas: Control
var _map_title_label: Label
var _map_legend_label: Label

var _pause_panel: ColorRect
var _pause_title: Label
var _btn_resume: Button
var _btn_restart: Button
var _btn_lang: Button
var _btn_quality: Button
var _btn_menu: Button
var _btn_quit: Button
var _vol_label: Label
var _sens_label: Label

var _death_panel: ColorRect
var _death_title: Label
var _death_sub: Label
var _death_restart_btn: Button
var _death_menu_btn: Button

var _win_panel: ColorRect
var _win_title: Label
var _win_time_label: Label
var _win_rank_label: Label
var _win_again_btn: Button
var _win_menu_btn: Button

var _death_look_target: Vector3 = Vector3.ZERO
var _has_death_target: bool = false
var _flashlight_lens_mat: StandardMaterial3D

func _ready() -> void:
	Lang.ensure_loaded()
	if Lang.difficulty == 0:
		battery_drain_rate = 0.5
	elif Lang.difficulty == 2:
		battery_drain_rate = 1.15
	else:
		battery_drain_rate = 0.8

	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	add_to_group("player")
	_setup_input_actions()
	_setup_audio()
	_build_3d_flashlight_model()
	_configure_flashlight()
	_build_dust_particles()
	_setup_overlay_ui()
	stamina = max_stamina
	battery = max_battery
	_refresh_language_texts()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_apply_pending_basement_snapshot()

func _build_dust_particles() -> void:
	var dust := CPUParticles3D.new()
	dust.position = Vector3(0.0, 1.5, 0.0)
	dust.amount = 42
	dust.lifetime = 4.5
	dust.preprocess = 2.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(4.5, 1.3, 4.5)
	dust.gravity = Vector3(0.0, -0.025, 0.0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.07

	var bm := BoxMesh.new()
	bm.size = Vector3(0.016, 0.016, 0.016)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.78, 0.74, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.material = mat
	dust.mesh = bm
	add_child(dust)

func _build_3d_flashlight_model() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.11, 0.12, 0.13, 1.0)
	body_mat.metallic = 0.78
	body_mat.roughness = 0.35

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.05, 0.05, 0.06, 1.0)
	grip_mat.roughness = 0.9

	_flashlight_lens_mat = StandardMaterial3D.new()
	_flashlight_lens_mat.albedo_color = Color(1.0, 0.95, 0.85, 1.0)
	_flashlight_lens_mat.emission_enabled = true
	_flashlight_lens_mat.emission = Color(1.0, 0.92, 0.78, 1.0)
	_flashlight_lens_mat.emission_energy_multiplier = 3.0

	var handle := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.024
	hc.bottom_radius = 0.022
	hc.height = 0.24
	handle.mesh = hc
	handle.material_override = grip_mat
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.position = Vector3(0.0, 0.0, 0.06)
	flashlight_pivot.add_child(handle)

	var head_cyl := MeshInstance3D.new()
	var headm := CylinderMesh.new()
	headm.top_radius = 0.038
	headm.bottom_radius = 0.026
	headm.height = 0.08
	head_cyl.mesh = headm
	head_cyl.material_override = body_mat
	head_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_cyl.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	head_cyl.position = Vector3(0.0, 0.0, -0.09)
	flashlight_pivot.add_child(head_cyl)

	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.033
	lm.bottom_radius = 0.033
	lm.height = 0.01
	lens.mesh = lm
	lens.material_override = _flashlight_lens_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lens.position = Vector3(0.0, 0.0, -0.132)
	flashlight_pivot.add_child(lens)


func _configure_flashlight() -> void:
	# Spot stays just in front of the lens. Shadows stay on so walls and doors
	# block the beam; the held meshes do not cast, so the light is not self-occluded.
	flashlight.position = Vector3(0.0, 0.0, -0.18)
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.06
	flashlight.light_color = Color(1.0, 0.93, 0.76, 1.0)
	flashlight.light_energy = 12.0
	flashlight.light_indirect_energy = 1.0
	flashlight.light_volumetric_fog_energy = 2.6
	flashlight.light_specular = 0.35
	flashlight.spot_range = 16.0
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 0.75
	flashlight.light_cull_mask = 1048575
	flashlight_on = true
	flashlight.visible = true
	_base_flashlight_energy = flashlight.light_energy
	if _flashlight_lens_mat != null:
		_flashlight_lens_mat.emission_enabled = true
	_suppress_flashlight_self_shadow()


func _suppress_flashlight_self_shadow() -> void:
	_disable_mesh_shadows(flashlight_pivot)
	for child in get_children():
		var sibling := child as Node
		if sibling == head or sibling == hud or sibling == collision_shape:
			continue
		_disable_mesh_shadows(sibling)
	for child in head.get_children():
		var head_child := child as Node
		if head_child == camera:
			continue
		_disable_mesh_shadows(head_child)


func _disable_mesh_shadows(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_mesh_shadows(child as Node)


func _setup_overlay_ui() -> void:
	Lang.apply_theme_to(hint_label)
	Lang.apply_theme_to(battery_label)
	Lang.apply_theme_to(stamina_bar)

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Lang.apply_theme_to(_ui_root)
	hud.add_child(_ui_root)

	# 1. Vignette + Film Grain + Danger Overlay Shader
	var fx_rect := ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.055;
uniform float vignette_strength : hint_range(0.0, 1.5) = 0.62;
uniform float danger_level : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float dist = length(uv * vec2(1.15, 1.0));
	float vig = smoothstep(0.32, 0.85, dist) * vignette_strength;
	float noise = fract(sin(dot(UV * vec2(12.9898, 78.233) + fract(TIME * 3.7), vec2(12.9898, 78.233))) * 43758.5453);
	float grain = (noise - 0.5) * grain_strength;
	float red_edge = smoothstep(0.24, 0.78, dist) * danger_level * 0.62;
	vec3 col = mix(vec3(0.02, 0.02, 0.03), vec3(0.58, 0.02, 0.02), clamp(danger_level * 1.15, 0.0, 1.0));
	float alpha = clamp(vig + red_edge + abs(grain), 0.0, 0.82);
	COLOR = vec4(col + vec3(grain), alpha);
}
"""
	_grain_mat = ShaderMaterial.new()
	_grain_mat.shader = sh
	fx_rect.material = _grain_mat
	_ui_root.add_child(fx_rect)

	# 2. Locker Vent Peek Overlay
	_locker_overlay = Control.new()
	_locker_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_locker_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locker_overlay.visible = false
	_ui_root.add_child(_locker_overlay)

	var top_bar := ColorRect.new()
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.3
	top_bar.color = Color(0.01, 0.01, 0.015, 0.96)
	_locker_overlay.add_child(top_bar)

	var bottom_bar := ColorRect.new()
	bottom_bar.anchor_top = 0.7
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.color = Color(0.01, 0.01, 0.015, 0.96)
	_locker_overlay.add_child(bottom_bar)

	for slat_y in [0.4, 0.52, 0.63]:
		var slat := ColorRect.new()
		slat.anchor_top = slat_y
		slat.anchor_right = 1.0
		slat.anchor_bottom = slat_y + 0.045
		slat.color = Color(0.01, 0.01, 0.015, 0.94)
		_locker_overlay.add_child(slat)

	_hide_hint_label = Label.new()
	_hide_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hide_hint_label.offset_top = -64.0
	_hide_hint_label.offset_bottom = -28.0
	_hide_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hide_hint_label.add_theme_font_size_override("font_size", 21)
	_hide_hint_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96, 0.95))
	_locker_overlay.add_child(_hide_hint_label)

	# 3. Objective + Bottles HUD
	_objective_label = Label.new()
	_objective_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_objective_label.offset_left = -460.0
	_objective_label.offset_top = 18.0
	_objective_label.offset_right = -20.0
	_objective_label.offset_bottom = 56.0
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective_label.add_theme_font_size_override("font_size", 22)
	_objective_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45, 1.0))
	_ui_root.add_child(_objective_label)

	_bottles_label = Label.new()
	_bottles_label.offset_left = 18.0
	_bottles_label.offset_top = 116.0
	_bottles_label.offset_right = 320.0
	_bottles_label.offset_bottom = 144.0
	_bottles_label.add_theme_font_size_override("font_size", 17)
	_bottles_label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.72, 1.0))
	_ui_root.add_child(_bottles_label)

	_stealth_label = Label.new()
	_stealth_label.offset_left = 18.0
	_stealth_label.offset_top = 148.0
	_stealth_label.offset_right = 460.0
	_stealth_label.offset_bottom = 176.0
	_stealth_label.add_theme_font_size_override("font_size", 18)
	_stealth_label.add_theme_color_override("font_color", Color(0.72, 0.9, 0.78, 1.0))
	_ui_root.add_child(_stealth_label)

	# 4. Crosshair
	_crosshair = ColorRect.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -3.0
	_crosshair.offset_top = -3.0
	_crosshair.offset_right = 3.0
	_crosshair.offset_bottom = 3.0
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.55)
	_ui_root.add_child(_crosshair)

	# 5. Interaction Prompt
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.offset_left = -340.0
	_prompt_label.offset_top = 24.0
	_prompt_label.offset_right = 340.0
	_prompt_label.offset_bottom = 62.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 21)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
	_prompt_label.visible = false
	_ui_root.add_child(_prompt_label)

	# 6. Notification Toast
	_notif_label = Label.new()
	_notif_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_notif_label.offset_top = 74.0
	_notif_label.offset_bottom = 114.0
	_notif_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notif_label.add_theme_font_size_override("font_size", 22)
	_notif_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65, 1.0))
	_notif_label.visible = false
	_ui_root.add_child(_notif_label)

	_onboard_panel = ColorRect.new()
	_onboard_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_onboard_panel.offset_left = 36.0
	_onboard_panel.offset_right = -36.0
	_onboard_panel.offset_top = -176.0
	_onboard_panel.offset_bottom = -68.0
	_onboard_panel.color = Color(0.012, 0.014, 0.018, 0.62)
	_onboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_onboard_panel)

	_onboard_label = Label.new()
	_onboard_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_onboard_label.offset_left = 18.0
	_onboard_label.offset_right = -18.0
	_onboard_label.offset_top = 8.0
	_onboard_label.offset_bottom = -8.0
	_onboard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onboard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_onboard_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_onboard_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_onboard_label.add_theme_font_size_override("font_size", 18)
	_onboard_label.add_theme_color_override("font_color", Color(0.93, 0.92, 0.86, 0.96))
	_onboard_panel.add_child(_onboard_label)

	# 7. Blueprint Map Panel [M]
	_map_panel = ColorRect.new()
	_map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_panel.color = Color(0.0, 0.0, 0.0, 0.55)
	_map_panel.visible = false
	_ui_root.add_child(_map_panel)

	_map_canvas = Control.new()
	_map_canvas.set_script(WardMapScript)
	_map_canvas.set_anchors_preset(Control.PRESET_CENTER)
	_map_canvas.offset_left = -250.0
	_map_canvas.offset_top = -245.0
	_map_canvas.offset_right = 250.0
	_map_canvas.offset_bottom = 245.0
	_map_canvas.set("player_ref", self)
	_map_panel.add_child(_map_canvas)

	_map_title_label = Label.new()
	_map_title_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_map_title_label.offset_top = 12.0
	_map_title_label.offset_bottom = 44.0
	_map_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_title_label.add_theme_font_size_override("font_size", 20)
	_map_title_label.add_theme_color_override("font_color", Color(0.75, 0.94, 1.0, 1.0))
	_map_canvas.add_child(_map_title_label)

	_map_legend_label = Label.new()
	_map_legend_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_map_legend_label.offset_top = -38.0
	_map_legend_label.offset_bottom = -10.0
	_map_legend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_legend_label.add_theme_font_size_override("font_size", 15)
	_map_legend_label.add_theme_color_override("font_color", Color(0.75, 0.88, 0.92, 0.92))
	_map_canvas.add_child(_map_legend_label)

	# 8. Readable Note Panel
	_note_panel = ColorRect.new()
	_note_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_note_panel.color = Color(0.0, 0.0, 0.0, 0.72)
	_note_panel.visible = false
	_ui_root.add_child(_note_panel)

	var paper := ColorRect.new()
	paper.set_anchors_preset(Control.PRESET_CENTER)
	paper.offset_left = -280.0
	paper.offset_top = -195.0
	paper.offset_right = 280.0
	paper.offset_bottom = 195.0
	paper.color = Color(0.87, 0.82, 0.69, 1.0)
	_note_panel.add_child(paper)

	var note_box := VBoxContainer.new()
	note_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	note_box.offset_left = 28.0
	note_box.offset_top = 24.0
	note_box.offset_right = -28.0
	note_box.offset_bottom = -20.0
	note_box.add_theme_constant_override("separation", 14)
	paper.add_child(note_box)

	_note_title_label = Label.new()
	_note_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_title_label.add_theme_font_size_override("font_size", 25)
	_note_title_label.add_theme_color_override("font_color", Color(0.32, 0.05, 0.05, 1.0))
	note_box.add_child(_note_title_label)

	_note_body_label = Label.new()
	_note_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_note_body_label.add_theme_font_size_override("font_size", 19)
	_note_body_label.add_theme_color_override("font_color", Color(0.12, 0.1, 0.09, 1.0))
	note_box.add_child(_note_body_label)

	_note_close_label = Label.new()
	_note_close_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_close_label.add_theme_font_size_override("font_size", 16)
	_note_close_label.add_theme_color_override("font_color", Color(0.32, 0.28, 0.24, 1.0))
	note_box.add_child(_note_close_label)

	# 9. Pause & Settings Panel
	_pause_panel = ColorRect.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.color = Color(0.02, 0.02, 0.03, 0.82)
	_pause_panel.visible = false
	_ui_root.add_child(_pause_panel)

	var pbox := VBoxContainer.new()
	pbox.set_anchors_preset(Control.PRESET_CENTER)
	pbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	pbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pbox.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pbox)

	_pause_title = Label.new()
	_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title.add_theme_font_size_override("font_size", 42)
	pbox.add_child(_pause_title)

	_vol_label = Label.new()
	_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pbox.add_child(_vol_label)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.0
	vol_slider.step = 0.05
	vol_slider.value = SettingsManager.master_volume
	vol_slider.custom_minimum_size = Vector2(260, 24)
	vol_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.set_master_volume(v)
		_vol_label.text = Lang.t("volume_lbl") % int(round(v * 100.0))
	)
	pbox.add_child(vol_slider)

	_sens_label = Label.new()
	_sens_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pbox.add_child(_sens_label)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.2
	sens_slider.max_value = 2.5
	sens_slider.step = 0.05
	sens_slider.value = SettingsManager.mouse_sensitivity
	sens_slider.custom_minimum_size = Vector2(260, 24)
	sens_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.set_mouse_sensitivity(v)
		_sens_label.text = Lang.t("sens_lbl") % int(round(v * 100.0))
	)
	pbox.add_child(sens_slider)

	_btn_quality = _make_button("", func():
		SettingsManager.set_quality((SettingsManager.quality + 1) % 4)
		_refresh_language_texts()
	)
	pbox.add_child(_btn_quality)
	_btn_lang = _make_button("", func():
		Lang.toggle_language()
		_refresh_language_texts()
	)
	pbox.add_child(_btn_lang)
	_btn_resume = _make_button("", _resume_game)
	pbox.add_child(_btn_resume)
	_btn_restart = _make_button("", _restart_scene)
	pbox.add_child(_btn_restart)
	_btn_menu = _make_button("", _go_main_menu)
	pbox.add_child(_btn_menu)
	_btn_quit = _make_button("", func(): get_tree().quit())
	pbox.add_child(_btn_quit)

	# 10. Death Panel
	_death_panel = ColorRect.new()
	_death_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_panel.color = Color(0.05, 0.0, 0.0, 0.86)
	_death_panel.visible = false
	_ui_root.add_child(_death_panel)

	var dbox := VBoxContainer.new()
	dbox.set_anchors_preset(Control.PRESET_CENTER)
	dbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	dbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dbox.add_theme_constant_override("separation", 16)
	_death_panel.add_child(dbox)

	_death_title = Label.new()
	_death_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_title.add_theme_font_size_override("font_size", 56)
	_death_title.add_theme_color_override("font_color", Color(0.88, 0.08, 0.08, 1.0))
	dbox.add_child(_death_title)

	_death_sub = Label.new()
	_death_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_sub.add_theme_font_size_override("font_size", 21)
	dbox.add_child(_death_sub)

	_death_restart_btn = _make_button("", _restart_scene)
	dbox.add_child(_death_restart_btn)
	_death_menu_btn = _make_button("", _go_main_menu)
	dbox.add_child(_death_menu_btn)

	# 11. Victory Panel with Rank
	_win_panel = ColorRect.new()
	_win_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_win_panel.color = Color(0.01, 0.04, 0.02, 0.88)
	_win_panel.visible = false
	_ui_root.add_child(_win_panel)

	var wbox := VBoxContainer.new()
	wbox.set_anchors_preset(Control.PRESET_CENTER)
	wbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	wbox.alignment = BoxContainer.ALIGNMENT_CENTER
	wbox.add_theme_constant_override("separation", 16)
	_win_panel.add_child(wbox)

	_win_title = Label.new()
	_win_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_title.add_theme_font_size_override("font_size", 46)
	_win_title.add_theme_color_override("font_color", Color(0.32, 0.96, 0.45, 1.0))
	wbox.add_child(_win_title)

	_win_time_label = Label.new()
	_win_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_time_label.add_theme_font_size_override("font_size", 22)
	wbox.add_child(_win_time_label)

	_win_rank_label = Label.new()
	_win_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_rank_label.add_theme_font_size_override("font_size", 32)
	_win_rank_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25, 1.0))
	wbox.add_child(_win_rank_label)

	_win_again_btn = _make_button("", _restart_scene)
	wbox.add_child(_win_again_btn)
	_win_menu_btn = _make_button("", _go_main_menu)
	wbox.add_child(_win_menu_btn)

func _apply_bidi(label: Label, alignment: HorizontalAlignment) -> void:
	if label == null:
		return
	var rtl := Lang.is_rtl()
	label.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	label.text_direction = Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	label.horizontal_alignment = alignment


func _refresh_language_texts() -> void:
	var rtl := Lang.is_rtl()
	var dir := Control.TEXT_DIRECTION_RTL if rtl else Control.TEXT_DIRECTION_LTR
	_note_body_label.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_note_body_label.text_direction = dir
	_note_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT
	_note_title_label.layout_direction = _note_body_label.layout_direction
	_note_title_label.text_direction = dir
	_note_close_label.layout_direction = _note_body_label.layout_direction
	_note_close_label.text_direction = dir

	hint_label.text = Lang.t("hud_hints")
	_apply_bidi(hint_label, HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT)
	_hide_hint_label.text = Lang.t("hiding_hint")
	_apply_bidi(_hide_hint_label, HORIZONTAL_ALIGNMENT_CENTER)
	_note_close_label.text = Lang.t("close_note")
	_apply_bidi(_note_close_label, HORIZONTAL_ALIGNMENT_CENTER)
	_map_title_label.text = Lang.t("map_title")
	_apply_bidi(_map_title_label, HORIZONTAL_ALIGNMENT_CENTER)
	_map_legend_label.text = Lang.t("map_legend")
	_apply_bidi(_map_legend_label, HORIZONTAL_ALIGNMENT_CENTER)
	_apply_bidi(_objective_label, HORIZONTAL_ALIGNMENT_RIGHT)
	_apply_bidi(_bottles_label, HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT)
	_apply_bidi(_stealth_label, HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT)
	_apply_bidi(_prompt_label, HORIZONTAL_ALIGNMENT_CENTER)
	_apply_bidi(_notif_label, HORIZONTAL_ALIGNMENT_CENTER)
	_apply_bidi(battery_label, HORIZONTAL_ALIGNMENT_RIGHT if rtl else HORIZONTAL_ALIGNMENT_LEFT)
	if _onboard_label != null:
		_onboard_label.text = Lang.t("onboard_investigator")
		_apply_bidi(_onboard_label, HORIZONTAL_ALIGNMENT_CENTER)
	_pause_title.text = Lang.t("paused")
	_vol_label.text = Lang.t("volume_lbl") % int(round(SettingsManager.master_volume * 100.0))
	_sens_label.text = Lang.t("sens_lbl") % int(round(SettingsManager.mouse_sensitivity * 100.0))
	_btn_quality.text = "%s: %s" % [Lang.t("quality"), Lang.t("quality_%d" % SettingsManager.quality)]
	_btn_quality.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	_btn_quality.text_direction = dir
	_btn_lang.text = Lang.t("language_btn")
	_btn_resume.text = Lang.t("resume")
	_btn_restart.text = Lang.t("restart")
	_btn_menu.text = Lang.t("main_menu")
	_btn_quit.text = Lang.t("quit")
	_death_title.text = Lang.t("you_died")
	_death_sub.text = Lang.t("press_r")
	_death_restart_btn.text = Lang.t("restart_now")
	_death_menu_btn.text = Lang.t("main_menu")
	_win_title.text = Lang.t("you_escaped")
	_win_again_btn.text = Lang.t("play_again")
	_win_menu_btn.text = Lang.t("main_menu")
	if case_exit_ready and _notif_label.visible:
		_notif_label.text = Lang.t("exit_toast_case")
		_apply_bidi(_notif_label, HORIZONTAL_ALIGNMENT_CENTER)
	_update_objective_text()
	_update_bottles_text()
	_update_stealth_hud()

func _make_button(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(260, 44)
	btn.pressed.connect(cb)
	return btn

func _resume_game() -> void:
	_pause_panel.visible = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _restart_scene() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _go_main_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if ResourceLoader.exists("res://scenes/main_menu.tscn"):
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	else:
		get_tree().reload_current_scene()

func _setup_audio() -> void:
	_footstep_player = AudioStreamPlayer.new()
	add_child(_footstep_player)

	if custom_footsteps.size() > 0:
		_footstep_streams = custom_footsteps
	else:
		_footstep_streams = HorrorSFX.load_folder_streams("res://assets/audio/footsteps")
		if _footstep_streams.is_empty():
			var single := HorrorSFX.load_audio_by_name("footstep")
			if single:
				_footstep_streams.append(single)
			else:
				_footstep_streams.append(HorrorSFX.create_footstep_sound())

	_ambience_player = AudioStreamPlayer.new()
	var amb: AudioStream = custom_ambience if custom_ambience else HorrorSFX.load_audio_by_name("ambience")
	if amb == null:
		amb = HorrorSFX.create_ambience_drone()
	var selected_ambience: AudioStream = HDAssetLoader.try_load_hd_audio("ward_roomtone_hq", amb)
	_ambience_player.stream = selected_ambience
	_ambience_player.volume_db = -22.0 if selected_ambience != amb else -14.0
	if AudioServer.get_bus_index("Ambience") != -1:
		_ambience_player.bus = "Ambience"
	add_child(_ambience_player)
	_ambience_player.play()

	_heartbeat_player = AudioStreamPlayer.new()
	var hb := HorrorSFX.load_audio_by_name("heartbeat")
	_heartbeat_player.stream = hb if hb else HorrorSFX.create_heartbeat_sound()
	add_child(_heartbeat_player)

	_pant_player = AudioStreamPlayer.new()
	var pt := HorrorSFX.load_audio_by_name("panting")
	_pant_player.stream = pt if pt else HorrorSFX.create_panting_sound()
	_pant_player.volume_db = -6.0
	add_child(_pant_player)

func _play_footstep(is_sprinting: bool, is_crouching: bool) -> void:
	if _footstep_streams.is_empty():
		return
	_footstep_player.stream = _footstep_streams[randi() % _footstep_streams.size()]
	if is_crouching:
		_footstep_player.volume_db = -15.0
		_footstep_player.pitch_scale = randf_range(0.82, 0.94)
	elif is_sprinting:
		_footstep_player.volume_db = -1.5
		_footstep_player.pitch_scale = randf_range(1.04, 1.18)
	else:
		_footstep_player.volume_db = -6.5
		_footstep_player.pitch_scale = randf_range(0.9, 1.08)
	_footstep_player.play()

func show_notification(msg: String, duration: float = 3.5) -> void:
	_notif_label.text = msg
	_apply_bidi(_notif_label, HORIZONTAL_ALIGNMENT_CENTER)
	_notif_label.visible = true
	_notif_timer = duration

func mark_exit_unlocked() -> void:
	case_exit_ready = true
	show_notification(Lang.t("exit_toast_case"), 6.5)
	_update_objective_text()

func _update_objective_text() -> void:
	_apply_bidi(_objective_label, HORIZONTAL_ALIGNMENT_RIGHT)
	if case_exit_ready:
		_objective_label.text = Lang.t("exit_toast_case")
		_objective_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.45, 1.0))
		return
	if keys_collected >= total_keys_needed:
		_objective_label.text = _security_review_hint()
		_objective_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45, 1.0))
	else:
		_objective_label.text = Lang.t("obj_keys") % [keys_collected, total_keys_needed]
		_objective_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45, 1.0))

func _update_bottles_text() -> void:
	_bottles_label.text = Lang.t("bottles_hud") % bottles_count
	_apply_bidi(_bottles_label, HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT)

func add_bottle() -> bool:
	if bottles_count >= 3:
		show_notification(Lang.t("bottle_full"), 2.4)
		return false
	bottles_count += 1
	_update_bottles_text()
	show_notification(Lang.t("bottle_got"), 3.2)
	return true

func _throw_bottle() -> void:
	if bottles_count <= 0:
		show_notification(Lang.t("no_bottles"), 2.0)
		return
	bottles_count -= 1
	_update_bottles_text()

	var bottle := RigidBody3D.new()
	bottle.set_script(ThrownBottleScript)
	get_tree().current_scene.add_child(bottle)
	var fwd := -camera.global_transform.basis.z
	bottle.global_position = camera.global_position + fwd * 0.65
	bottle.add_collision_exception_with(self)
	bottle.linear_velocity = fwd * 11.5 + Vector3(0.0, 2.3, 0.0)
	bottle.angular_velocity = Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))

func collect_key(key_name: String) -> void:
	keys_collected += 1
	_update_objective_text()

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("set_aggression"):
			m.set_aggression(keys_collected, keys_collected >= total_keys_needed)

	if keys_collected >= total_keys_needed:
		show_notification(_security_review_hint(), 5.2)
		trigger_camera_shake(0.14, 3.5)
		trigger_flashlight_glitch(0.8)
		var root_scene := get_tree().current_scene
		if root_scene and root_scene.has_method("trigger_final_blackout"):
			root_scene.call("trigger_final_blackout")
	else:
		show_notification(Lang.t("key_notif") % [key_name, keys_collected, total_keys_needed])


func _security_review_hint() -> String:
	if Lang.is_rtl():
		return "تأكد من مراجعة الأدلة وتحديد قرارك في كمبيوتر غرفة الأمن"
	return "Review your evidence and finalize your decision at the Security Room terminal"

func apply_adrenaline() -> void:
	stamina = max_stamina
	stamina_exhausted = false
	adrenaline_time = 10.0
	show_notification(Lang.t("adrenaline_used"), 3.2)

func _update_stealth_hud() -> void:
	if _stealth_label == null:
		return
	var key := "stealth_quiet"
	var col := Color(0.82, 0.88, 0.78, 1.0)
	if is_hidden:
		key = "stealth_hidden"
		col = Color(0.55, 0.82, 0.62, 1.0)
	elif current_noise_level >= 0.9:
		key = "stealth_loud"
		col = Color(1.0, 0.42, 0.32, 1.0)
	elif flashlight_on:
		key = "stealth_flashlight"
		col = Color(1.0, 0.86, 0.42, 1.0)
	_stealth_label.text = Lang.t(key)
	_stealth_label.add_theme_color_override("font_color", col)
	_apply_bidi(_stealth_label, HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT)

func add_battery(amount: float) -> void:
	battery = min(max_battery, battery + amount)
	show_notification(Lang.t("battery_notif") % int(amount))

func open_note(title_text: String, body_text: String) -> void:
	close_ward_map()
	_reading_note = true
	_note_title_label.text = title_text
	_note_body_label.text = body_text
	_note_panel.visible = true
	_prompt_label.visible = false
	current_noise_level = 0.0

func close_ward_map() -> void:
	_map_open = false
	if _map_panel != null:
		_map_panel.visible = false

func close_note() -> void:
	_reading_note = false
	_note_panel.visible = false

func toggle_hide_in_locker(locker: Node3D) -> void:
	if is_hidden:
		force_exit_locker()
		return

	_map_open = false
	_map_panel.visible = false

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("notify_player_hid"):
			m.notify_player_hid(locker)

	is_hidden = true
	_current_locker = locker
	velocity = Vector3.ZERO
	current_noise_level = 0.0
	flashlight_on = false
	flashlight.visible = false
	flashlight_pivot.visible = false
	collision_shape.disabled = true
	global_position = locker.call("get_inside_position")
	var yaw_raw: Variant = locker.call("get_facing_yaw")
	if yaw_raw is float:
		_hide_base_yaw = yaw_raw
	elif yaw_raw is int:
		var yaw_whole: int = yaw_raw
		_hide_base_yaw = float(yaw_whole)
	else:
		_hide_base_yaw = 0.0
	_hide_yaw_offset = 0.0
	rotation.y = _hide_base_yaw
	head.position.y = 1.52
	head.rotation.x = 0.0
	_locker_overlay.visible = true
	_prompt_label.visible = false

func force_exit_locker() -> void:
	if not is_hidden:
		return
	is_hidden = false
	_locker_overlay.visible = false
	flashlight_pivot.visible = true
	if _current_locker and is_instance_valid(_current_locker):
		global_position = _current_locker.call("get_exit_position")
	_current_locker = null
	collision_shape.disabled = false

func trigger_camera_shake(intensity: float = 0.09, decay: float = 6.0) -> void:
	_shake_strength = max(_shake_strength, intensity)
	_shake_decay = decay

func trigger_flashlight_glitch(duration: float = 0.45) -> void:
	_flashlight_glitch_timer = max(_flashlight_glitch_timer, duration)

func die_by_monster(monster_face_pos: Vector3) -> void:
	if is_dead or is_won:
		return
	if is_hidden:
		force_exit_locker()
	close_note()
	_map_open = false
	_map_panel.visible = false
	is_dead = true
	current_noise_level = 0.0
	velocity = Vector3.ZERO
	_death_look_target = monster_face_pos
	_has_death_target = true
	trigger_camera_shake(0.24, 2.2)
	trigger_flashlight_glitch(1.2)
	_current_danger = 1.0
	_grain_mat.set_shader_parameter("danger_level", 1.0)
	_prompt_label.visible = false

	var scream := HorrorSFX.load_audio_by_name("jumpscare")
	if scream == null:
		scream = HorrorSFX.create_monster_roar_sound()
	var sfx := AudioStreamPlayer.new()
	sfx.stream = scream
	sfx.volume_db = 4.0
	add_child(sfx)
	sfx.play()

	await get_tree().create_timer(0.85).timeout
	_death_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func win_game() -> void:
	if is_dead or is_won:
		return
	is_won = true
	_map_open = false
	_map_panel.visible = false
	current_noise_level = 0.0
	velocity = Vector3.ZERO
	_prompt_label.visible = false
	_current_danger = 0.0
	_grain_mat.set_shader_parameter("danger_level", 0.0)
	var mins := int(floor(_elapsed_time / 60.0))
	var secs := int(_elapsed_time) % 60
	_win_time_label.text = Lang.t("escape_time") % [mins, secs]

	var rank := "C"
	if _elapsed_time <= 120.0:
		rank = "S+"
	elif _elapsed_time <= 190.0:
		rank = "A"
	elif _elapsed_time <= 280.0:
		rank = "B"
	_win_rank_label.text = Lang.t("escape_rank") % rank

	_win_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _setup_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("crouch", KEY_CTRL)
	_add_key_action("toggle_flashlight", KEY_F)
	_add_key_action("interact", KEY_E)
	_add_key_action("throw_bottle", KEY_G)
	_add_key_action("toggle_map", KEY_M)

func _add_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)

func _unhandled_input(event: InputEvent) -> void:
	if BasementSession.is_transitioning:
		return

	if is_dead:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
			_restart_scene()
		return

	if is_won:
		return

	if _reading_note:
		if event is InputEventKey and event.pressed and (event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_E):
			close_note()
		return

	if event.is_action_pressed("toggle_map") and not get_tree().paused and not is_hidden:
		_map_open = not _map_open
		_map_panel.visible = _map_open
		if _map_open:
			_map_canvas.queue_redraw()
		return

	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if _map_open:
			_map_open = false
			_map_panel.visible = false
			return
		if get_tree().paused:
			_resume_game()
		else:
			get_tree().paused = true
			_pause_panel.visible = true
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		return

	if get_tree().paused:
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var sens := SettingsManager.get_look_sensitivity()
		if is_hidden:
			_hide_yaw_offset = clampf(_hide_yaw_offset - event.relative.x * sens, deg_to_rad(-36.0), deg_to_rad(36.0))
			rotation.y = _hide_base_yaw + _hide_yaw_offset
			head.rotate_x(-event.relative.y * sens)
			head.rotation.x = clamp(head.rotation.x, deg_to_rad(-24.0), deg_to_rad(24.0))
		else:
			rotate_y(-event.relative.x * sens)
			head.rotate_x(-event.relative.y * sens)
			head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))
			_sway_target = Vector2(
				clamp(-event.relative.x * 0.004, -0.14, 0.14),
				clamp(-event.relative.y * 0.004, -0.12, 0.12)
			)

	if event.is_action_pressed("throw_bottle") and not is_hidden:
		_throw_bottle()
		return

	if event.is_action_pressed("interact"):
		if is_hidden:
			if _current_locker and _current_locker.has_method("interact"):
				_current_locker.interact(self)
			else:
				force_exit_locker()
		elif _current_interactable and _current_interactable.has_method("interact"):
			_current_interactable.interact(self)
		return

	if event.is_action_pressed("toggle_flashlight") and not is_hidden:
		if battery > 0.0:
			flashlight_on = not flashlight_on
			flashlight.visible = flashlight_on
			flashlight.shadow_enabled = true
			flashlight.shadow_bias = 0.06
			if flashlight_on:
				flashlight.light_energy = _base_flashlight_energy
			_flashlight_lens_mat.emission_enabled = flashlight_on

func _update_interaction_ray() -> void:
	if is_hidden or _reading_note or is_dead or is_won:
		_current_interactable = null
		_prompt_label.visible = false
		_crosshair.visible = false
		return

	_crosshair.visible = true
	_current_interactable = null
	if interact_ray.is_colliding():
		var col := interact_ray.get_collider()
		if col is Node:
			var target: Node = col
			for _depth in range(3):
				if target.has_method("interact"):
					_current_interactable = target
					break
				if target.get_parent() == null:
					break
				target = target.get_parent()

	if _current_interactable:
		var prompt_text := "[E]"
		if _current_interactable.has_method("get_prompt"):
			prompt_text = str(_current_interactable.get_prompt(self))
		_prompt_label.text = prompt_text
		_apply_bidi(_prompt_label, HORIZONTAL_ALIGNMENT_CENTER)
		_prompt_label.visible = prompt_text != ""
		_crosshair.color = Color(1.0, 0.88, 0.4, 0.95)
		_crosshair.offset_left = -5.0
		_crosshair.offset_top = -5.0
		_crosshair.offset_right = 5.0
		_crosshair.offset_bottom = 5.0
	else:
		_prompt_label.visible = false
		_crosshair.color = Color(1.0, 1.0, 1.0, 0.5)
		_crosshair.offset_left = -3.0
		_crosshair.offset_top = -3.0
		_crosshair.offset_right = 3.0
		_crosshair.offset_bottom = 3.0

func _update_monster_proximity(delta: float) -> void:
	var monsters := get_tree().get_nodes_in_group("monster")
	var min_dist := 999.0
	for m in monsters:
		if m is Node3D:
			var d := global_position.distance_to(m.global_position)
			if d < min_dist:
				min_dist = d

	var danger := clampf(1.0 - (min_dist - 2.0) / 11.5, 0.0, 1.0)
	_current_danger = lerpf(_current_danger, danger, 5.0 * delta)
	_grain_mat.set_shader_parameter("danger_level", _current_danger)

	if danger > 0.05:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			_heartbeat_player.volume_db = lerpf(-20.0, 1.5, danger)
			_heartbeat_player.pitch_scale = lerpf(0.92, 1.25, danger)
			_heartbeat_player.play()
			_heartbeat_timer = lerpf(1.05, 0.36, danger)
		if danger > 0.65 and not is_hidden and randf() < 0.05:
			trigger_flashlight_glitch(0.12)
	else:
		_heartbeat_timer = 0.0

func _physics_process(delta: float) -> void:
	if BasementSession.is_transitioning:
		velocity = Vector3.ZERO
		return
	if get_tree().paused:
		return
	_tick_onboarding(delta)

	if _notif_timer > 0.0:
		_notif_timer -= delta
		if _notif_timer <= 0.0:
			_notif_label.visible = false

	if _map_open:
		_map_canvas.queue_redraw()

	if is_dead:
		_update_stealth_hud()
		if _has_death_target and camera.global_position.distance_to(_death_look_target) > 0.05:
			camera.look_at(_death_look_target, Vector3.UP)
		if _shake_strength > 0.001:
			camera.position = Vector3(
				randf_range(-_shake_strength, _shake_strength),
				randf_range(-_shake_strength, _shake_strength),
				0.0
			)
			_shake_strength = lerp(_shake_strength, 0.0, _shake_decay * delta)
		return

	if is_won:
		_update_stealth_hud()
		return

	_elapsed_time += delta
	_update_monster_proximity(delta)
	_update_interaction_ray()

	if is_hidden or _reading_note:
		if adrenaline_time > 0.0:
			adrenaline_time = maxf(0.0, adrenaline_time - delta)
			stamina = max_stamina
			stamina_exhausted = false
		else:
			stamina = minf(max_stamina, stamina + stamina_regen_rate * delta)
		stamina_bar.value = (stamina / max_stamina) * 100.0
		camera.rotation.z = lerpf(camera.rotation.z, 0.0, 8.0 * delta)
		_update_stealth_hud()
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var is_crouching := Input.is_action_pressed("crouch")
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var is_moving := direction.length() > 0.1

	var wants_sprint := Input.is_action_pressed("sprint") and is_moving and not is_crouching
	var is_sprinting := wants_sprint and not stamina_exhausted and stamina > 0.0

	if adrenaline_time > 0.0:
		adrenaline_time = maxf(0.0, adrenaline_time - delta)
		stamina = max_stamina
		stamina_exhausted = false
	elif is_sprinting:
		stamina = maxf(0.0, stamina - stamina_drain_rate * delta)
		if stamina <= 0.0:
			stamina_exhausted = true
	else:
		stamina = minf(max_stamina, stamina + stamina_regen_rate * delta)
		if stamina_exhausted and stamina >= 28.0:
			stamina_exhausted = false

	if stamina_exhausted:
		_pant_timer -= delta
		if _pant_timer <= 0.0:
			_pant_player.pitch_scale = randf_range(0.92, 1.08)
			_pant_player.play()
			_pant_timer = 0.72
	else:
		_pant_timer = 0.0

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed
		current_noise_level = 0.2 if is_moving else 0.0
	elif is_sprinting:
		target_speed = sprint_speed
		current_noise_level = 1.0
	else:
		current_noise_level = 0.5 if is_moving else 0.0

	if is_moving:
		velocity.x = lerp(velocity.x, direction.x * target_speed, 10.0 * delta)
		velocity.z = lerp(velocity.z, direction.z * target_speed, 10.0 * delta)
	else:
		velocity.x = lerp(velocity.x, 0.0, 12.0 * delta)
		velocity.z = lerp(velocity.z, 0.0, 12.0 * delta)

	move_and_slide()

	var target_head_y := 1.0 if is_crouching else 1.6
	head.position.y = lerp(head.position.y, target_head_y, 8.0 * delta)
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		var target_h := 1.2 if is_crouching else 1.8
		capsule.height = lerp(capsule.height, target_h, 8.0 * delta)
		collision_shape.position.y = capsule.height * 0.5

	var bob_y := 0.0
	if is_on_floor() and is_moving:
		var bob_mult := 1.38 if is_sprinting else (0.62 if is_crouching else 1.0)
		_bob_time += delta * bob_frequency * bob_mult
		var bob_sin := sin(_bob_time)
		bob_y = bob_sin * bob_amplitude * bob_mult
		if bob_sin < -0.82 and not _step_played_this_cycle:
			_play_footstep(is_sprinting, is_crouching)
			_step_played_this_cycle = true
		elif bob_sin > 0.0:
			_step_played_this_cycle = false
	else:
		_bob_time = 0.0
		_step_played_this_cycle = false

	var shake_offset := Vector2.ZERO
	if _shake_strength > 0.001:
		shake_offset = Vector2(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength, _shake_strength)
		)
		_shake_strength = lerp(_shake_strength, 0.0, _shake_decay * delta)
	else:
		_shake_strength = 0.0

	camera.position.x = shake_offset.x
	camera.position.y = lerpf(camera.position.y, bob_y, 10.0 * delta) + shake_offset.y
	var strafe_tilt := deg_to_rad(-input_dir.x * 2.0)
	camera.rotation.z = lerpf(camera.rotation.z, strafe_tilt, 7.0 * delta)

	flashlight_pivot.rotation.y = lerp(flashlight_pivot.rotation.y, _sway_target.x, 7.0 * delta)
	flashlight_pivot.rotation.x = lerp(flashlight_pivot.rotation.x, _sway_target.y, 7.0 * delta)
	_sway_target = _sway_target.lerp(Vector2.ZERO, 8.0 * delta)

	if _flashlight_glitch_timer > 0.0:
		_flashlight_glitch_timer = max(0.0, _flashlight_glitch_timer - delta)

	if flashlight_on and battery > 0.0:
		battery = max(0.0, battery - battery_drain_rate * delta)
		if battery <= 0.0:
			flashlight_on = false
			flashlight.visible = false
			_flashlight_lens_mat.emission_enabled = false
		elif _flashlight_glitch_timer > 0.0:
			flashlight.light_energy = _base_flashlight_energy * (0.0 if randf() < 0.45 else randf_range(0.2, 1.1))
		elif battery < 15.0:
			flashlight.light_energy = _base_flashlight_energy * randf_range(0.3, 1.0)
		else:
			flashlight.light_energy = _base_flashlight_energy

	stamina_bar.value = (stamina / max_stamina) * 100.0
	_update_stealth_hud()
	var bkey := "flashlight_on" if flashlight_on else "flashlight_off"
	battery_label.text = Lang.t(bkey) % int(ceil(battery))
	_apply_bidi(battery_label, HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT)


func _tick_onboarding(delta: float) -> void:
	if _onboard_panel == null or not _onboard_panel.visible:
		return
	_onboard_time += delta
	var fade_start := _ONBOARD_SECONDS - _ONBOARD_FADE
	if _onboard_time >= _ONBOARD_SECONDS:
		_onboard_panel.visible = false
		return
	if _onboard_time > fade_start:
		var fade_u := clampf(1.0 - (_onboard_time - fade_start) / _ONBOARD_FADE, 0.0, 1.0)
		_onboard_panel.modulate.a = fade_u
	else:
		_onboard_panel.modulate.a = 1.0

func capture_transition_snapshot() -> Dictionary:
	return {
		"player_rotation_y": rotation.y,
		"head_rotation": head.rotation,
		"flashlight_pivot_rotation": flashlight_pivot.rotation,
		"flashlight_on": flashlight_on,
		"battery": battery,
		"stamina": stamina,
		"stamina_exhausted": stamina_exhausted,
		"keys_collected": keys_collected,
		"bottles_count": bottles_count,
		"case_exit_ready": case_exit_ready,
		"elapsed_time": _elapsed_time,
	}


func apply_transition_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	rotation.y = float(snapshot.get("player_rotation_y", rotation.y))
	var head_rot: Variant = snapshot.get("head_rotation", head.rotation)
	if head_rot is Vector3:
		head.rotation = head_rot as Vector3
	var pivot_rot: Variant = snapshot.get("flashlight_pivot_rotation", flashlight_pivot.rotation)
	if pivot_rot is Vector3 and flashlight_pivot != null:
		flashlight_pivot.rotation = pivot_rot as Vector3
	flashlight_on = bool(snapshot.get("flashlight_on", flashlight_on))
	battery = float(snapshot.get("battery", battery))
	stamina = float(snapshot.get("stamina", stamina))
	stamina_exhausted = bool(snapshot.get("stamina_exhausted", stamina_exhausted))
	keys_collected = int(snapshot.get("keys_collected", keys_collected))
	bottles_count = int(snapshot.get("bottles_count", bottles_count))
	case_exit_ready = bool(snapshot.get("case_exit_ready", case_exit_ready))
	_elapsed_time = float(snapshot.get("elapsed_time", _elapsed_time))
	_sync_transition_hud()


func _apply_pending_basement_snapshot() -> void:
	var pending: Dictionary = BasementSession.pending_player_snapshot
	if pending.is_empty():
		return
	apply_transition_snapshot(pending)
	BasementSession.pending_player_snapshot = {}


func _sync_transition_hud() -> void:
	var light_on: bool = flashlight_on and battery > 0.0
	if flashlight != null:
		flashlight.visible = light_on
		if light_on:
			flashlight.light_energy = _base_flashlight_energy
	if _flashlight_lens_mat != null:
		_flashlight_lens_mat.emission_enabled = light_on
	if stamina_bar != null:
		stamina_bar.value = (stamina / max_stamina) * 100.0
	_update_bottles_text()
	_update_objective_text()
	if battery_label != null:
		var bkey: String = "flashlight_on" if flashlight_on else "flashlight_off"
		battery_label.text = Lang.t(bkey) % int(ceil(battery))
		_apply_bidi(battery_label, HORIZONTAL_ALIGNMENT_RIGHT if Lang.is_rtl() else HORIZONTAL_ALIGNMENT_LEFT)

