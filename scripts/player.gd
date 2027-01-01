extends CharacterBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.75
@export var crouch_speed: float = 1.6
@export var mouse_sensitivity: float = 0.0022
@export var max_stamina: float = 100.0
@export var stamina_drain_rate: float = 23.0
@export var stamina_regen_rate: float = 16.0
@export var max_battery: float = 100.0
@export var battery_drain_rate: float = 0.85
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
@onready var stamina_bar: ProgressBar = $HUD/StaminaBar
@onready var battery_label: Label = $HUD/BatteryLabel

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var stamina: float = 100.0
var stamina_exhausted: bool = false
var battery: float = 100.0
var flashlight_on: bool = true
var current_noise_level: float = 0.0
var keys_collected: int = 0
var is_hidden: bool = false
var is_dead: bool = false
var is_won: bool = false

var _elapsed_time: float = 0.0
var _bob_time: float = 0.0
var _step_played_this_cycle: bool = false
var _sway_target: Vector2 = Vector2.ZERO
var _base_flashlight_energy: float = 4.5
var _shake_strength: float = 0.0
var _shake_decay: float = 6.0
var _flashlight_glitch_timer: float = 0.0

var _current_locker: Node3D = null
var _hide_base_yaw: float = 0.0
var _hide_yaw_offset: float = 0.0
var _reading_note: bool = false
var _current_interactable: Node = null

var _footstep_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _footstep_streams: Array[AudioStream] = []
var _heartbeat_timer: float = 0.0

var _danger_tint: ColorRect
var _locker_overlay: Control
var _crosshair: ColorRect
var _prompt_label: Label
var _objective_label: Label
var _notif_label: Label
var _notif_timer: float = 0.0
var _note_panel: ColorRect
var _note_title_label: Label
var _note_body_label: Label
var _pause_panel: ColorRect
var _death_panel: ColorRect
var _win_panel: ColorRect
var _win_time_label: Label

var _death_look_target: Vector3 = Vector3.ZERO
var _has_death_target: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	add_to_group("player")
	_setup_input_actions()
	_setup_audio()
	_setup_overlay_ui()
	stamina = max_stamina
	battery = max_battery
	_base_flashlight_energy = flashlight.light_energy
	_update_objective_text()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _setup_overlay_ui() -> void:
	# 1. Danger red tint
	_danger_tint = ColorRect.new()
	_danger_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_tint.color = Color(0.55, 0.02, 0.02, 0.0)
	hud.add_child(_danger_tint)

	# 2. Locker vent peek overlay
	_locker_overlay = Control.new()
	_locker_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_locker_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locker_overlay.visible = false
	hud.add_child(_locker_overlay)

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

	var hide_hint := Label.new()
	hide_hint.text = "HIDING â€” Press [E] to Exit Locker"
	hide_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hide_hint.offset_top = -64.0
	hide_hint.offset_bottom = -28.0
	hide_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hide_hint.add_theme_font_size_override("font_size", 20)
	hide_hint.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95, 0.9))
	_locker_overlay.add_child(hide_hint)

	# 3. Objective label (Top-Right)
	_objective_label = Label.new()
	_objective_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_objective_label.offset_left = -360.0
	_objective_label.offset_top = 18.0
	_objective_label.offset_right = -20.0
	_objective_label.offset_bottom = 52.0
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective_label.add_theme_font_size_override("font_size", 20)
	_objective_label.add_theme_color_override("font_color", Color(0.96, 0.85, 0.45, 1.0))
	hud.add_child(_objective_label)

	# 4. Crosshair (Center)
	_crosshair = ColorRect.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -3.0
	_crosshair.offset_top = -3.0
	_crosshair.offset_right = 3.0
	_crosshair.offset_bottom = 3.0
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.color = Color(1.0, 1.0, 1.0, 0.55)
	hud.add_child(_crosshair)

	# 5. Interaction prompt (Below Center)
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_label.offset_left = -260.0
	_prompt_label.offset_top = 24.0
	_prompt_label.offset_right = 260.0
	_prompt_label.offset_bottom = 58.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 19)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82, 1.0))
	_prompt_label.visible = false
	hud.add_child(_prompt_label)

	# 6. Notification toast (Top Center)
	_notif_label = Label.new()
	_notif_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_notif_label.offset_top = 74.0
	_notif_label.offset_bottom = 112.0
	_notif_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notif_label.add_theme_font_size_override("font_size", 21)
	_notif_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65, 1.0))
	_notif_label.visible = false
	hud.add_child(_notif_label)

	# 7. Readable Note Panel
	_note_panel = ColorRect.new()
	_note_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_note_panel.color = Color(0.0, 0.0, 0.0, 0.72)
	_note_panel.visible = false
	hud.add_child(_note_panel)

	var paper := ColorRect.new()
	paper.set_anchors_preset(Control.PRESET_CENTER)
	paper.offset_left = -260.0
	paper.offset_top = -180.0
	paper.offset_right = 260.0
	paper.offset_bottom = 180.0
	paper.color = Color(0.87, 0.82, 0.69, 1.0)
	_note_panel.add_child(paper)

	var note_box := VBoxContainer.new()
	note_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	note_box.offset_left = 26.0
	note_box.offset_top = 24.0
	note_box.offset_right = -26.0
	note_box.offset_bottom = -20.0
	note_box.add_theme_constant_override("separation", 14)
	paper.add_child(note_box)

	_note_title_label = Label.new()
	_note_title_label.add_theme_font_size_override("font_size", 24)
	_note_title_label.add_theme_color_override("font_color", Color(0.28, 0.05, 0.05, 1.0))
	note_box.add_child(_note_title_label)

	_note_body_label = Label.new()
	_note_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_note_body_label.add_theme_font_size_override("font_size", 18)
	_note_body_label.add_theme_color_override("font_color", Color(0.12, 0.1, 0.09, 1.0))
	note_box.add_child(_note_body_label)

	var note_close := Label.new()
	note_close.text = "Press [E] or [ESC] to close"
	note_close.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_close.add_theme_font_size_override("font_size", 15)
	note_close.add_theme_color_override("font_color", Color(0.32, 0.28, 0.24, 1.0))
	note_box.add_child(note_close)

	# 8. Pause Menu Panel
	_pause_panel = ColorRect.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.color = Color(0.02, 0.02, 0.03, 0.78)
	_pause_panel.visible = false
	hud.add_child(_pause_panel)

	var pbox := VBoxContainer.new()
	pbox.set_anchors_preset(Control.PRESET_CENTER)
	pbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	pbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pbox.add_theme_constant_override("separation", 14)
	_pause_panel.add_child(pbox)

	var ptitle := Label.new()
	ptitle.text = "PAUSED"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 42)
	pbox.add_child(ptitle)

	pbox.add_child(_make_button("Resume", _resume_game))
	pbox.add_child(_make_button("Restart", _restart_scene))
	pbox.add_child(_make_button("Main Menu", _go_main_menu))
	pbox.add_child(_make_button("Quit", func(): get_tree().quit()))

	# 9. Death Panel
	_death_panel = ColorRect.new()
	_death_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_panel.color = Color(0.05, 0.0, 0.0, 0.85)
	_death_panel.visible = false
	hud.add_child(_death_panel)

	var dbox := VBoxContainer.new()
	dbox.set_anchors_preset(Control.PRESET_CENTER)
	dbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	dbox.alignment = BoxContainer.ALIGNMENT_CENTER
	dbox.add_theme_constant_override("separation", 16)
	_death_panel.add_child(dbox)

	var dtitle := Label.new()
	dtitle.text = "YOU DIED"
	dtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dtitle.add_theme_font_size_override("font_size", 56)
	dtitle.add_theme_color_override("font_color", Color(0.88, 0.08, 0.08, 1.0))
	dbox.add_child(dtitle)

	var dsub := Label.new()
	dsub.text = "Press [R] to Try Again"
	dsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dsub.add_theme_font_size_override("font_size", 20)
	dbox.add_child(dsub)

	dbox.add_child(_make_button("Restart Now", _restart_scene))
	dbox.add_child(_make_button("Main Menu", _go_main_menu))

	# 10. Victory Panel
	_win_panel = ColorRect.new()
	_win_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_win_panel.color = Color(0.01, 0.04, 0.02, 0.88)
	_win_panel.visible = false
	hud.add_child(_win_panel)

	var wbox := VBoxContainer.new()
	wbox.set_anchors_preset(Control.PRESET_CENTER)
	wbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	wbox.alignment = BoxContainer.ALIGNMENT_CENTER
	wbox.add_theme_constant_override("separation", 16)
	_win_panel.add_child(wbox)

	var wtitle := Label.new()
	wtitle.text = "YOU ESCAPED WARD 9"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_font_size_override("font_size", 46)
	wtitle.add_theme_color_override("font_color", Color(0.32, 0.96, 0.45, 1.0))
	wbox.add_child(wtitle)

	_win_time_label = Label.new()
	_win_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_time_label.add_theme_font_size_override("font_size", 22)
	wbox.add_child(_win_time_label)

	wbox.add_child(_make_button("Play Again", _restart_scene))
	wbox.add_child(_make_button("Main Menu", _go_main_menu))

func _make_button(label_text: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(220, 44)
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
	var amb := custom_ambience if custom_ambience else HorrorSFX.load_audio_by_name("ambience")
	_ambience_player.stream = amb if amb else HorrorSFX.create_ambience_drone()
	_ambience_player.volume_db = -14.0
	add_child(_ambience_player)
	_ambience_player.play()

	_heartbeat_player = AudioStreamPlayer.new()
	var hb := HorrorSFX.load_audio_by_name("heartbeat")
	_heartbeat_player.stream = hb if hb else HorrorSFX.create_heartbeat_sound()
	add_child(_heartbeat_player)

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

func show_notification(msg: String, duration: float = 3.2) -> void:
	_notif_label.text = msg
	_notif_label.visible = true
	_notif_timer = duration

func _update_objective_text() -> void:
	if keys_collected >= total_keys_needed:
		_objective_label.text = "OBJECTIVE: Unlock the Green Exit Door!"
		_objective_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.45, 1.0))
	else:
		_objective_label.text = "KEYS: %d / %d" % [keys_collected, total_keys_needed]

func collect_key(key_name: String) -> void:
	keys_collected += 1
	_update_objective_text()

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("set_aggression"):
			m.set_aggression(keys_collected, keys_collected >= total_keys_needed)

	if keys_collected >= total_keys_needed:
		show_notification("Got %s! All keys found â€” RUN to the Exit Door!" % key_name, 4.5)
		for d in get_tree().get_nodes_in_group("exit_door"):
			if d.has_method("set_unlocked_ready"):
				d.set_unlocked_ready()
	else:
		show_notification("Picked up %s (%d/%d)" % [key_name, keys_collected, total_keys_needed])

func add_battery(amount: float) -> void:
	battery = min(max_battery, battery + amount)
	show_notification("Battery Recharged (+%d%%)" % int(amount))

func open_note(title_text: String, body_text: String) -> void:
	_reading_note = true
	_note_title_label.text = title_text
	_note_body_label.text = body_text
	_note_panel.visible = true
	_prompt_label.visible = false
	current_noise_level = 0.0

func close_note() -> void:
	_reading_note = false
	_note_panel.visible = false

func toggle_hide_in_locker(locker: Node3D) -> void:
	if is_hidden:
		force_exit_locker()
		return

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("notify_player_hid"):
			m.notify_player_hid(locker)

	is_hidden = true
	_current_locker = locker
	velocity = Vector3.ZERO
	current_noise_level = 0.0
	flashlight_on = false
	flashlight.visible = false
	collision_shape.disabled = true
	global_position = locker.call("get_inside_position")
	_hide_base_yaw = float(locker.call("get_facing_yaw"))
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
	is_dead = true
	current_noise_level = 0.0
	velocity = Vector3.ZERO
	_death_look_target = monster_face_pos
	_has_death_target = true
	trigger_camera_shake(0.24, 2.2)
	trigger_flashlight_glitch(1.2)
	_danger_tint.color = Color(0.7, 0.02, 0.02, 0.45)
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
	current_noise_level = 0.0
	velocity = Vector3.ZERO
	_prompt_label.visible = false
	_danger_tint.color.a = 0.0
	var mins := int(_elapsed_time) / 60
	var secs := int(_elapsed_time) % 60
	_win_time_label.text = "Escape Time: %02d:%02d" % [mins, secs]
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

func _add_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
			_restart_scene()
		return

	if is_won:
		return

	# Close Note first
	if _reading_note:
		if event is InputEventKey and event.pressed and (event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_E):
			close_note()
		return

	# Toggle Pause Menu with ESC
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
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
		if is_hidden:
			_hide_yaw_offset = clampf(_hide_yaw_offset - event.relative.x * mouse_sensitivity, deg_to_rad(-36.0), deg_to_rad(36.0))
			rotation.y = _hide_base_yaw + _hide_yaw_offset
			head.rotate_x(-event.relative.y * mouse_sensitivity)
			head.rotation.x = clamp(head.rotation.x, deg_to_rad(-24.0), deg_to_rad(24.0))
		else:
			rotate_y(-event.relative.x * mouse_sensitivity)
			head.rotate_x(-event.relative.y * mouse_sensitivity)
			head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))
			_sway_target = Vector2(
				clamp(-event.relative.x * 0.004, -0.14, 0.14),
				clamp(-event.relative.y * 0.004, -0.12, 0.12)
			)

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
			if not target.has_method("interact") and target.get_parent() and target.get_parent().has_method("interact"):
				target = target.get_parent()
			if target.has_method("interact"):
				_current_interactable = target

	if _current_interactable:
		var prompt_text := "[E] Interact"
		if _current_interactable.has_method("get_prompt"):
			prompt_text = str(_current_interactable.get_prompt(self))
		_prompt_label.text = prompt_text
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

	var danger := clampf(1.0 - (min_dist - 2.0) / 11.0, 0.0, 1.0)
	_danger_tint.color.a = lerpf(_danger_tint.color.a, danger * 0.28, 5.0 * delta)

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
	if get_tree().paused:
		return

	if _notif_timer > 0.0:
		_notif_timer -= delta
		if _notif_timer <= 0.0:
			_notif_label.visible = false

	if is_dead:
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
		return

	_elapsed_time += delta
	_update_monster_proximity(delta)
	_update_interaction_ray()

	if is_hidden or _reading_note:
		stamina = min(max_stamina, stamina + stamina_regen_rate * delta)
		stamina_bar.value = (stamina / max_stamina) * 100.0
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var is_crouching := Input.is_action_pressed("crouch")
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var is_moving := direction.length() > 0.1

	var wants_sprint := Input.is_action_pressed("sprint") and is_moving and not is_crouching
	var is_sprinting := wants_sprint and not stamina_exhausted and stamina > 0.0

	if is_sprinting:
		stamina = max(0.0, stamina - stamina_drain_rate * delta)
		if stamina <= 0.0:
			stamina_exhausted = true
	else:
		stamina = min(max_stamina, stamina + stamina_regen_rate * delta)
		if stamina_exhausted and stamina >= 25.0:
			stamina_exhausted = false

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
	camera.position.y = lerp(camera.position.y, bob_y, 10.0 * delta) + shake_offset.y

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
		elif _flashlight_glitch_timer > 0.0:
			flashlight.light_energy = _base_flashlight_energy * (0.0 if randf() < 0.45 else randf_range(0.2, 1.1))
		elif battery < 15.0:
			flashlight.light_energy = _base_flashlight_energy * randf_range(0.3, 1.0)
		else:
			flashlight.light_energy = _base_flashlight_energy

	stamina_bar.value = (stamina / max_stamina) * 100.0
	var state_text := "ON" if flashlight_on else "OFF"
	battery_label.text = "Flashlight [%s]: %d%%" % [state_text, int(ceil(battery))]