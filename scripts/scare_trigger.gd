extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")

enum ScareType { LIGHT_BLOWOUT, DOOR_SLAM, SHADOW_FLASH }

@export var scare_type: ScareType = ScareType.LIGHT_BLOWOUT
@export var target_path: NodePath
@export var custom_sound: AudioStream
@export var custom_shadow_scene: PackedScene
@export var shadow_scale: Vector3 = Vector3.ONE
@export var model_yaw_offset_deg: float = 0.0
@export var shake_intensity: float = 0.1
@export var shadow_start_offset: Vector3 = Vector3(0.0, 0.0, -1.7)
@export var shadow_end_offset: Vector3 = Vector3(0.0, 0.0, 1.7)
@export var shadow_duration: float = 0.48

var _triggered: bool = false
var _pending_player: Node3D = null
var _scare_locked: bool = false

static var _active_scares: int = 0


static func is_any_scare_active() -> bool:
	return _active_scares > 0


func _acquire_scare() -> void:
	if _scare_locked:
		return
	_scare_locked = true
	_active_scares += 1


func _release_scare() -> void:
	if not _scare_locked:
		return
	_scare_locked = false
	_active_scares = maxi(_active_scares - 1, 0)


func _exit_tree() -> void:
	_release_scare()

func _ready() -> void:
	if name == "ScareShadowFlash":
		monitoring = false
		monitorable = false
	body_entered.connect(_on_body_entered)
	set_process(false)


func _process(_delta: float) -> void:
	if _triggered or _pending_player == null or not is_instance_valid(_pending_player):
		_pending_player = null
		set_process(false)
		return
	if _psych_event_active():
		return
	var player := _pending_player
	_pending_player = null
	set_process(false)
	_on_body_entered(player)


func _on_body_entered(body: Node3D) -> void:
	if _triggered or name == "ScareShadowFlash" or not monitoring:
		return
	if not (body.is_in_group("player") or body.name == "Player"):
		return
	if _psych_event_active():
		_pending_player = body
		set_process(true)
		return

	_triggered = true
	match scare_type:
		ScareType.LIGHT_BLOWOUT:
			_run_light_blowout(body)
		ScareType.DOOR_SLAM:
			_run_door_slam(body)
		ScareType.SHADOW_FLASH:
			_run_shadow_flash(body)

func _resolve_sound(file_key: String, fallback: AudioStream) -> AudioStream:
	if custom_sound:
		return custom_sound
	var loaded := HorrorSFX.load_audio_by_name(file_key)
	return loaded if loaded else fallback

func _run_light_blowout(player: Node3D) -> void:
	_acquire_scare()
	var target := get_node_or_null(target_path)
	var sfx := _resolve_sound("spark", HorrorSFX.create_spark_sound())
	_play_sound(sfx, target.global_position if target is Node3D else global_position, 0.0)

	if target is Light3D:
		target.light_energy = 7.5
		await get_tree().create_timer(0.08).timeout
		if target.has_method("blow_out"):
			target.blow_out()
		else:
			target.visible = false

	_trigger_player_fx(player, shake_intensity * 0.75, 0.35)
	_release_scare()


func _psych_event_active() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var director := tree.current_scene.get_node_or_null("PsychHorrorDirector")
	if director == null or not director.has_method("is_event_active"):
		return false
	return bool(director.call("is_event_active"))


func _run_door_slam(player: Node3D) -> void:
	_acquire_scare()
	var door := get_node_or_null(target_path) as Node3D
	if door == null:
		_release_scare()
		return
	var tween := create_tween()
	tween.tween_property(door, "rotation_degrees:y", 0.0, 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	await tween.finished

	var sfx := _resolve_sound("door_slam", HorrorSFX.create_door_slam_sound())
	_play_sound(sfx, door.global_position, 3.0)
	_trigger_player_fx(player, shake_intensity * 1.35, 0.25)

	var bounce := create_tween()
	bounce.tween_property(door, "rotation_degrees:y", -3.0, 0.04)
	bounce.tween_property(door, "rotation_degrees:y", 0.0, 0.05)
	await bounce.finished
	_release_scare()

func _run_shadow_flash(player: Node3D) -> void:
	_acquire_scare()
	var anchor := get_node_or_null(target_path) as Node3D
	var origin := anchor.global_position if anchor else global_position

	var shadow := _spawn_shadow_entity()
	get_tree().current_scene.add_child(shadow)
	shadow.global_position = origin + shadow_start_offset
	shadow.look_at(origin + shadow_end_offset, Vector3.UP)
	if model_yaw_offset_deg != 0.0:
		shadow.rotate_y(deg_to_rad(model_yaw_offset_deg))

	var sfx := _resolve_sound("jumpscare", HorrorSFX.create_stinger_sound())
	_play_sound(sfx, origin, 2.5, true)
	_trigger_player_fx(player, shake_intensity * 1.5, 0.55)

	var tween := create_tween()
	tween.tween_property(shadow, "global_position", origin + shadow_end_offset, shadow_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	shadow.queue_free()
	_release_scare()

func _spawn_shadow_entity() -> Node3D:
	var scene_to_use: PackedScene = custom_shadow_scene
	if scene_to_use == null:
		for path in [
			"res://assets/models/monster.glb",
			"res://assets/models/monster.gltf",
			"res://assets/models/monster.fbx",
			"res://assets/models/monster.tscn"
		]:
			if ResourceLoader.exists(path):
				var res := load(path)
				if res is PackedScene:
					scene_to_use = res
					break

	if scene_to_use:
		var inst := scene_to_use.instantiate() as Node3D
		if inst:
			inst.scale = shadow_scale
			_play_first_animation(inst)
			return inst

	return _create_fallback_shadow()

func _play_first_animation(root: Node) -> void:
	var anim_players := root.find_children("*", "AnimationPlayer", true, false)
	if anim_players.is_empty():
		return
	var ap := anim_players[0] as AnimationPlayer
	var anims := ap.get_animation_list()
	if anims.is_empty():
		return
	var chosen := anims[0]
	for a in anims:
		var low := a.to_lower()
		if "run" in low or "sprint" in low or "walk" in low:
			chosen = a
			break
	ap.play(chosen)

func _create_fallback_shadow() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.025, 1.0)
	mat.roughness = 0.95

	var parts := [
		[Vector3(0.0, 1.35, 0.0), Vector3(0.38, 0.72, 0.22)],
		[Vector3(0.0, 1.92, -0.08), Vector3(0.24, 0.3, 0.26)],
		[Vector3(-0.28, 1.15, -0.1), Vector3(0.1, 0.85, 0.1)],
		[Vector3(0.28, 1.15, -0.1), Vector3(0.1, 0.85, 0.1)],
		[Vector3(-0.13, 0.5, 0.0), Vector3(0.13, 1.0, 0.13)],
		[Vector3(0.13, 0.5, 0.0), Vector3(0.13, 1.0, 0.13)],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = p[1]
		mi.mesh = box
		mi.material_override = mat
		mi.position = p[0]
		root.add_child(mi)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.92, 0.85, 1.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.25, 0.15, 1.0)
	eye_mat.emission_energy_multiplier = 4.5
	for side in [-0.06, 0.06]:
		var eye := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.022
		sp.height = 0.044
		eye.mesh = sp
		eye.material_override = eye_mat
		eye.position = Vector3(side, 1.95, -0.21)
		root.add_child(eye)

	return root

func _trigger_player_fx(player: Node3D, intensity: float, glitch_time: float) -> void:
	if player.has_method("trigger_camera_shake"):
		player.trigger_camera_shake(intensity)
	if player.has_method("trigger_flashlight_glitch"):
		player.trigger_flashlight_glitch(glitch_time)

func _play_sound(stream: AudioStream, pos: Vector3, volume_db: float = 0.0, is_2d: bool = false) -> void:
	if is_2d:
		var audio_2d := AudioStreamPlayer.new()
		audio_2d.stream = stream
		audio_2d.volume_db = volume_db
		add_child(audio_2d)
		audio_2d.finished.connect(audio_2d.queue_free)
		audio_2d.play()
	else:
		var audio_3d := AudioStreamPlayer3D.new()
		audio_3d.stream = stream
		audio_3d.volume_db = volume_db
		audio_3d.max_distance = 30.0
		get_tree().current_scene.add_child(audio_3d)
		audio_3d.global_position = pos
		audio_3d.finished.connect(audio_3d.queue_free)
		audio_3d.play()