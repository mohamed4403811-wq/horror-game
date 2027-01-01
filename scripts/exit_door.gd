extends StaticBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

@export var required_keys: int = 3

var _is_opened: bool = false
var _status_light: OmniLight3D
var _status_mat: StandardMaterial3D
var _door_pivot: Node3D

func _ready() -> void:
	add_to_group("exit_door")
	collision_layer = 3
	collision_mask = 1
	_build_door()

func _build_door() -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.7, 0.35)
	col.shape = box
	col.position = Vector3(0.0, 1.35, 0.0)
	add_child(col)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.12, 0.13, 0.14, 1.0)
	frame_mat.metallic = 0.65
	frame_mat.roughness = 0.55

	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_color = Color(0.55, 0.14, 0.14, 1.0)
	door_mat.metallic = 0.52
	door_mat.roughness = 0.58
	if ResourceLoader.exists("res://assets/textures/metal_door.png"):
		door_mat.albedo_texture = load("res://assets/textures/metal_door.png")

	_door_pivot = Node3D.new()
	_door_pivot.position = Vector3(-0.78, 0.0, 0.0)
	add_child(_door_pivot)

	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.56, 2.48, 0.12)
	panel.mesh = pm
	panel.material_override = door_mat
	panel.position = Vector3(0.78, 1.24, 0.0)
	_door_pivot.add_child(panel)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, 0.08, 0.14)
	bar.mesh = bm
	bar.material_override = frame_mat
	bar.position = Vector3(0.78, 1.12, -0.07)
	_door_pivot.add_child(bar)

	_status_mat = StandardMaterial3D.new()
	_status_mat.albedo_color = Color(1.0, 0.12, 0.1, 1.0)
	_status_mat.emission_enabled = true
	_status_mat.emission = Color(1.0, 0.12, 0.1, 1.0)
	_status_mat.emission_energy_multiplier = 3.5

	var lamp := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.7, 0.18, 0.12)
	lamp.mesh = lm
	lamp.material_override = _status_mat
	lamp.position = Vector3(0.0, 2.68, -0.1)
	add_child(lamp)

	_status_light = OmniLight3D.new()
	_status_light.position = Vector3(0.0, 2.65, -0.45)
	_status_light.light_color = Color(1.0, 0.12, 0.1, 1.0)
	_status_light.light_energy = 1.65
	_status_light.omni_range = 7.0
	add_child(_status_light)

func set_unlocked_ready() -> void:
	_status_mat.albedo_color = Color(0.15, 1.0, 0.3, 1.0)
	_status_mat.emission = Color(0.15, 1.0, 0.3, 1.0)
	_status_light.light_color = Color(0.15, 1.0, 0.3, 1.0)

func get_prompt(player: Node3D) -> String:
	if _is_opened:
		return ""
	var keys_raw: Variant = player.get("keys_collected")
	var keys := 0
	if keys_raw is int:
		keys = keys_raw
	elif keys_raw is float:
		var keys_as_float: float = keys_raw
		keys = int(keys_as_float)
	if keys >= required_keys:
		return Lang.t("exit_unlock")
	return Lang.t("exit_locked") % [keys, required_keys]

func interact(player: Node3D) -> void:
	if _is_opened:
		return
	var keys_raw: Variant = player.get("keys_collected")
	var keys := 0
	if keys_raw is int:
		keys = keys_raw
	elif keys_raw is float:
		var keys_as_float: float = keys_raw
		keys = int(keys_as_float)
	if keys < required_keys:
		var locked_sfx := HorrorSFX.load_audio_by_name("door_locked")
		if locked_sfx == null:
			locked_sfx = HorrorSFX.create_locked_door_sound()
		_play_3d(locked_sfx)
		if player.has_method("show_notification"):
			player.show_notification(Lang.t("exit_locked_notif") % [keys, required_keys])
		return

	_is_opened = true
	var unlock_sfx := HorrorSFX.load_audio_by_name("door_unlock")
	if unlock_sfx == null:
		unlock_sfx = HorrorSFX.create_unlock_sound()
	_play_3d(unlock_sfx)

	var tween := create_tween()
	tween.tween_property(_door_pivot, "rotation_degrees:y", 85.0, 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished

	if player.has_method("win_game"):
		player.win_game()

func _play_3d(stream: AudioStream) -> void:
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.max_distance = 18.0
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
