New-Item -ItemType Directory -Force -Path "scenes", "scripts" | Out-Null
$utf8NoBom = New-Object System.Text.UTF8Encoding $false

# 1. Player Script (GDScript 2.0)
[System.IO.File]::WriteAllText("$PWD\scripts\player.gd", @'
extends CharacterBody3D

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
var _sway_target: Vector2 = Vector2.ZERO
var _base_flashlight_energy: float = 4.5

func _ready() -> void:
	_setup_input_actions()
	stamina = max_stamina
	battery = max_battery
	_base_flashlight_energy = flashlight.light_energy
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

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

	# Stamina & Sprint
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

	# Speed & Noise level (used by Monster AI in Phase 3)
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

	# Smooth Crouch Camera & Capsule
	var target_head_y := 1.0 if is_crouching else 1.6
	head.position.y = lerp(head.position.y, target_head_y, 8.0 * delta)
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		var target_h := 1.2 if is_crouching else 1.8
		capsule.height = lerp(capsule.height, target_h, 8.0 * delta)
		collision_shape.position.y = capsule.height * 0.5

	# Subtle Head Bob
	if is_on_floor() and is_moving:
		var bob_mult := 1.35 if is_sprinting else (0.6 if is_crouching else 1.0)
		_bob_time += delta * bob_frequency * bob_mult
		camera.position.y = lerp(camera.position.y, sin(_bob_time) * bob_amplitude * bob_mult, 10.0 * delta)
	else:
		_bob_time = 0.0
		camera.position.y = lerp(camera.position.y, 0.0, 8.0 * delta)

	# Flashlight Sway & Battery Drain
	flashlight_pivot.rotation.y = lerp(flashlight_pivot.rotation.y, _sway_target.x, 7.0 * delta)
	flashlight_pivot.rotation.x = lerp(flashlight_pivot.rotation.x, _sway_target.y, 7.0 * delta)
	_sway_target = _sway_target.lerp(Vector2.ZERO, 8.0 * delta)

	if flashlight_on and battery > 0.0:
		battery = max(0.0, battery - battery_drain_rate * delta)
		if battery <= 0.0:
			flashlight_on = false
			flashlight.visible = false
		elif battery < 15.0:
			flashlight.light_energy = _base_flashlight_energy * randf_range(0.3, 1.0)
		else:
			flashlight.light_energy = _base_flashlight_energy

	# Update HUD
	stamina_bar.value = (stamina / max_stamina) * 100.0
	var state_text := "ON" if flashlight_on else "OFF"
	battery_label.text = "Flashlight [%s]: %d%%" % [state_text, int(ceil(battery))]
'@, $utf8NoBom)

# 2. Flickering Overhead Fluorescent Light Script
[System.IO.File]::WriteAllText("$PWD\scripts\flicker_light.gd", @'
extends OmniLight3D

@export var base_energy: float = 1.9
@export var min_energy: float = 0.05
@export var flicker_speed: float = 16.0

var _time: float = 0.0
var _blackout_timer: float = 0.0

func _process(delta: float) -> void:
	_time += delta * flicker_speed
	if _blackout_timer > 0.0:
		_blackout_timer -= delta
		light_energy = min_energy
		return

	if randf() < 0.014:
		_blackout_timer = randf_range(0.05, 0.28)
		light_energy = min_energy
		return

	var wave := sin(_time) * 0.18 + sin(_time * 2.9) * 0.12
	light_energy = clamp(base_energy + wave, min_energy, base_energy + 0.35)
'@, $utf8NoBom)

# 3. Player Scene (res://scenes/player.tscn)
[System.IO.File]::WriteAllText("$PWD\scenes\player.tscn", @'
[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/player.gd" id="1_player"]

[sub_resource type="CapsuleShape3D" id="CapsuleShape3D_1"]
radius = 0.35
height = 1.8

[node name="Player" type="CharacterBody3D"]
script = ExtResource("1_player")

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.9, 0)
shape = SubResource("CapsuleShape3D_1")

[node name="Head" type="Node3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.6, 0)

[node name="Camera3D" type="Camera3D" parent="Head"]
fov = 72.0

[node name="FlashlightPivot" type="Node3D" parent="Head/Camera3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0.22, -0.18, -0.25)

[node name="SpotLight3D" type="SpotLight3D" parent="Head/Camera3D/FlashlightPivot"]
light_color = Color(1, 0.95, 0.86, 1)
light_energy = 4.5
shadow_enabled = true
spot_range = 24.0
spot_attenuation = 1.15
spot_angle = 32.0

[node name="HUD" type="CanvasLayer" parent="."]

[node name="HintLabel" type="Label" parent="HUD"]
offset_left = 18.0
offset_top = 16.0
offset_right = 560.0
offset_bottom = 44.0
text = "WASD: Move | Shift: Sprint | Ctrl: Crouch | F: Flashlight | ESC: Mouse"

[node name="BatteryLabel" type="Label" parent="HUD"]
offset_left = 18.0
offset_top = 50.0
offset_right = 260.0
offset_bottom = 76.0
text = "Flashlight [ON]: 100%"

[node name="StaminaBar" type="ProgressBar" parent="HUD"]
offset_left = 18.0
offset_top = 82.0
offset_right = 220.0
offset_bottom = 100.0
value = 100.0
show_percentage = false
'@, $utf8NoBom)

# 4. Main Dark L-Shaped Corridor Scene (res://scenes/main.tscn)
[System.IO.File]::WriteAllText("$PWD\scenes\main.tscn", @'
[gd_scene load_steps=8 format=3]

[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="1_player"]
[ext_resource type="Script" path="res://scripts/flicker_light.gd" id="2_flicker"]

[sub_resource type="Environment" id="Environment_1"]
background_mode = 1
background_color = Color(0.01, 0.01, 0.015, 1)
ambient_light_source = 2
ambient_light_color = Color(0.025, 0.03, 0.04, 1)
ambient_light_energy = 0.25
tonemap_mode = 2
fog_enabled = true
fog_light_color = Color(0.015, 0.02, 0.025, 1)
fog_density = 0.06
volumetric_fog_enabled = true
volumetric_fog_density = 0.035
volumetric_fog_albedo = Color(0.05, 0.06, 0.08, 1)

[sub_resource type="StandardMaterial3D" id="Mat_Wall"]
albedo_color = Color(0.18, 0.2, 0.19, 1)
roughness = 0.9

[sub_resource type="StandardMaterial3D" id="Mat_Floor"]
albedo_color = Color(0.1, 0.11, 0.12, 1)
roughness = 0.7

[sub_resource type="StandardMaterial3D" id="Mat_Ceiling"]
albedo_color = Color(0.12, 0.12, 0.13, 1)
roughness = 0.95

[sub_resource type="StandardMaterial3D" id="Mat_Lamp"]
albedo_color = Color(0.85, 0.95, 0.9, 1)
emission_enabled = true
emission = Color(0.75, 0.95, 0.88, 1)
emission_energy_multiplier = 2.0

[node name="Main" type="Node3D"]

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_1")

[node name="Corridor" type="Node3D" parent="."]

[node name="Floor1" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.2, -8)
use_collision = true
size = Vector3(4.4, 0.4, 20.4)
material = SubResource("Mat_Floor")

[node name="Ceiling1" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 3.4, -8)
use_collision = true
size = Vector3(4.4, 0.4, 20.4)
material = SubResource("Mat_Ceiling")

[node name="WallBack" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.6, 2.2)
use_collision = true
size = Vector3(4.4, 3.2, 0.4)
material = SubResource("Mat_Wall")

[node name="WallLeft" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, -2.2, 1.6, -8)
use_collision = true
size = Vector3(0.4, 3.2, 20.4)
material = SubResource("Mat_Wall")

[node name="WallRight1" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.2, 1.6, -6)
use_collision = true
size = Vector3(0.4, 3.2, 16)
material = SubResource("Mat_Wall")

[node name="Floor2" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 9, -0.2, -16)
use_collision = true
size = Vector3(14.4, 0.4, 4.4)
material = SubResource("Mat_Floor")

[node name="Ceiling2" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 9, 3.4, -16)
use_collision = true
size = Vector3(14.4, 0.4, 4.4)
material = SubResource("Mat_Ceiling")

[node name="WallNorth" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7, 1.6, -18.2)
use_collision = true
size = Vector3(18.8, 3.2, 0.4)
material = SubResource("Mat_Wall")

[node name="WallSouth2" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 9.2, 1.6, -13.8)
use_collision = true
size = Vector3(14.4, 3.2, 0.4)
material = SubResource("Mat_Wall")

[node name="WallEastEnd" type="CSGBox3D" parent="Corridor"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 16.2, 1.6, -16)
use_collision = true
size = Vector3(0.4, 3.2, 4.4)
material = SubResource("Mat_Wall")

[node name="FlickerLight" type="OmniLight3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 2.95, -7.5)
light_color = Color(0.8, 0.96, 0.92, 1)
light_energy = 1.9
shadow_enabled = true
omni_range = 9.5
script = ExtResource("2_flicker")

[node name="LampBar" type="CSGBox3D" parent="FlickerLight"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.2, 0)
size = Vector3(1.2, 0.08, 0.22)
material = SubResource("Mat_Lamp")

[node name="ExitGlow" type="OmniLight3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 15.2, 2.6, -16)
light_color = Color(0.9, 0.1, 0.08, 1)
light_energy = 1.1
omni_range = 7.0

[node name="Player" parent="." instance=ExtResource("1_player")]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.05, 0)
'@, $utf8NoBom)

# 5. Set main.tscn as main_scene in project.godot safely
$projPath = "$PWD\project.godot"
if (Test-Path $projPath) {
    $content = [System.IO.File]::ReadAllText($projPath)
    if ($content -match '(?m)^run/main_scene=.*$') {
        $content = [regex]::Replace($content, '(?m)^run/main_scene=.*$', 'run/main_scene="res://scenes/main.tscn"')
    } elseif ($content -match '\[application\]') {
        $content = $content -replace '\[application\]', "[application]`r`n`r`nrun/main_scene=`"res://scenes/main.tscn`""
    }
    [System.IO.File]::WriteAllText($projPath, $content, $utf8NoBom)
}

Write-Host "Phase 1 files created successfully!" -ForegroundColor Green
