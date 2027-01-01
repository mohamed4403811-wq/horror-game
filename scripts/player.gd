extends CharacterBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.6
@export var crouch_speed: float = 1.6
@export var mouse_sensitivity: float = 0.0022
@export var max_stamina: float = 100.0
@export var stamina_drain_rate: float = 24.0
@export var stamina_regen_rate: float = 15.0
@export var max_battery: float = 100.0
@export var battery_drain_rate: float = 1.2
@export var bob_frequency: float = 9.0
@export var bob_amplitude: float = 0.045
@export var custom_footsteps: Array[AudioStream] = []
@export var custom_ambience: AudioStream

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var flashlight_pivot: Node3D = $Head/Camera3D/FlashlightPivot
@onready var flashlight: SpotLight3D = $Head/Camera3D/FlashlightPivot/SpotLight3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var stamina_bar: ProgressBar = $HUD/StaminaBar
@onready var battery_label: Label = $HUD/BatteryLabel

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var stamina: float = 100.0
var stamina_exhausted: bool = false
var battery: float = 100.0
var flashlight_on: bool = true
var current_noise_level: float = 0.0

var _bob_time: float = 0.0
var _step_played_this_cycle: bool = false
var _sway_target: Vector2 = Vector2.ZERO
var _base_flashlight_energy: float = 4.5
var _shake_strength: float = 0.0
var _shake_decay: float = 6.0
var _flashlight_glitch_timer: float = 0.0
var _footstep_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _footstep_streams: Array[AudioStream] = []

func _ready() -> void:
	add_to_group("player")
	_setup_input_actions()
	_setup_audio()
	stamina = max_stamina
	battery = max_battery
	_base_flashlight_energy = flashlight.light_energy
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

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

func trigger_camera_shake(intensity: float = 0.09, decay: float = 6.0) -> void:
	_shake_strength = max(_shake_strength, intensity)
	_shake_decay = decay

func trigger_flashlight_glitch(duration: float = 0.45) -> void:
	_flashlight_glitch_timer = max(_flashlight_glitch_timer, duration)

func _setup_input_actions() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("sprint", KEY_SHIFT)
	_add_key_action("crouch", KEY_CTRL)
	_add_key_action("toggle_flashlight", KEY_F)

func _add_key_action(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
		var ev := InputEventKey.new()
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))
		_sway_target = Vector2(
			clamp(-event.relative.x * 0.004, -0.14, 0.14),
			clamp(-event.relative.y * 0.004, -0.12, 0.12)
		)

	if event.is_action_pressed("toggle_flashlight"):
		if battery > 0.0:
			flashlight_on = not flashlight_on
			flashlight.visible = flashlight_on

func _physics_process(delta: float) -> void:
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

	# Head Bob + Synced Footsteps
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