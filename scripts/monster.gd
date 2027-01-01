extends CharacterBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

enum State { PATROL, INVESTIGATE, CHASE, ATTACK }

@export var patrol_speed: float = 2.1
@export var investigate_speed: float = 3.3
@export var chase_speed: float = 4.55
@export var vision_range_dark: float = 9.5
@export var vision_range_flashlight: float = 16.5
@export var fov_degrees: float = 115.0
@export var catch_distance: float = 1.45
@export var waypoints_node_path: NodePath = NodePath("../PatrolWaypoints")
@export var custom_model_scene: PackedScene
@export var model_scale: Vector3 = Vector3.ONE
@export var model_yaw_offset_deg: float = 0.0

var state: State = State.PATROL
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _base_patrol_speed: float = 2.1
var _base_chase_speed: float = 4.55
var _player: Node3D
var _astar: AStar3D = AStar3D.new()
var _waypoint_positions: Array[Vector3] = []
var _loop_count: int = 0
var _current_path: PackedVector3Array = PackedVector3Array()
var _path_index: int = 0
var _patrol_index: int = 0

var _last_known_pos: Vector3 = Vector3.ZERO
var _known_hiding_locker: Node3D = null
var _lose_sight_timer: float = 0.0
var _investigate_wait: float = 0.0
var _repath_timer: float = 0.0
var _step_timer: float = 0.0
var _anim_time: float = 0.0

var _visual_root: Node3D
var _head_node: Node3D
var _anim_player: AnimationPlayer
var _eye_light: OmniLight3D
var _step_audio: AudioStreamPlayer3D
var _roar_audio: AudioStreamPlayer3D

func _ready() -> void:
	Lang.ensure_loaded()
	add_to_group("monster")

	# Apply Difficulty Preset (Easy / Normal / Nightmare)
	if Lang.difficulty == 0:
		patrol_speed *= 0.82
		investigate_speed *= 0.84
		chase_speed *= 0.84
		vision_range_dark *= 0.8
		vision_range_flashlight *= 0.82
	elif Lang.difficulty == 2:
		patrol_speed *= 1.18
		investigate_speed *= 1.16
		chase_speed *= 1.12
		vision_range_dark *= 1.2
		vision_range_flashlight *= 1.18

	_base_patrol_speed = patrol_speed
	_base_chase_speed = chase_speed
	_setup_visuals()
	_setup_audio()
	_build_waypoint_graph()
	call_deferred("_find_player")

func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		_player = players[0] as Node3D

func hear_distraction(sound_pos: Vector3) -> void:
	if state == State.ATTACK:
		return
	if state == State.CHASE and _can_see_player():
		return
	_known_hiding_locker = null
	_enter_investigate(sound_pos)

func set_aggression(keys_count: int, roar_now: bool = false) -> void:
	patrol_speed = _base_patrol_speed + keys_count * 0.25
	chase_speed = _base_chase_speed + keys_count * 0.24
	if roar_now:
		_roar_audio.play()
		if _player and state != State.CHASE:
			_enter_investigate(_player.global_position)

func notify_player_hid(locker: Node3D) -> void:
	if state == State.CHASE and _can_see_player():
		_known_hiding_locker = locker
		_last_known_pos = locker.call("get_exit_position")
		_compute_path_to(_last_known_pos)
	else:
		_known_hiding_locker = null

func _setup_audio() -> void:
	_step_audio = AudioStreamPlayer3D.new()
	var step_stream := HorrorSFX.load_audio_by_name("monster_step")
	_step_audio.stream = step_stream if step_stream else HorrorSFX.create_monster_step_sound()
	_step_audio.max_distance = 24.0
	_step_audio.unit_size = 3.5
	add_child(_step_audio)

	_roar_audio = AudioStreamPlayer3D.new()
	var roar_stream := HorrorSFX.load_audio_by_name("monster_roar")
	_roar_audio.stream = roar_stream if roar_stream else HorrorSFX.create_monster_roar_sound()
	_roar_audio.max_distance = 32.0
	_roar_audio.volume_db = 3.0
	add_child(_roar_audio)

func _setup_visuals() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	var scene_to_use: PackedScene = custom_model_scene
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
			inst.scale = model_scale
			if model_yaw_offset_deg != 0.0:
				inst.rotate_y(deg_to_rad(model_yaw_offset_deg))
			_visual_root.add_child(inst)
			var aps := inst.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				_anim_player = aps[0] as AnimationPlayer
	else:
		_build_creepy_procedural_monster()

	_eye_light = OmniLight3D.new()
	_eye_light.position = Vector3(0.0, 2.05, -0.35)
	_eye_light.light_color = Color(1.0, 0.12, 0.08, 1.0)
	_eye_light.light_energy = 0.65
	_eye_light.omni_range = 4.0
	add_child(_eye_light)

func _build_creepy_procedural_monster() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.11, 0.095, 0.09, 1.0)
	skin.roughness = 0.65

	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.32, 0.28, 0.24, 1.0)
	bone.roughness = 0.78

	var blood := StandardMaterial3D.new()
	blood.albedo_color = Color(0.28, 0.02, 0.02, 1.0)
	blood.roughness = 0.25

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.23
	tm.height = 0.96
	torso.mesh = tm
	torso.material_override = skin
	torso.position = Vector3(0.0, 1.44, -0.04)
	torso.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	_visual_root.add_child(torso)

	for r in range(4):
		var rib := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.42 - r * 0.03, 0.04, 0.26)
		rib.mesh = rm
		rib.material_override = bone
		rib.position = Vector3(0.0, 1.62 - r * 0.11, -0.06)
		_visual_root.add_child(rib)

	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var am := CapsuleMesh.new()
		am.radius = 0.055
		am.height = 1.15
		arm.mesh = am
		arm.material_override = skin
		arm.position = Vector3(side * 0.34, 1.24, -0.18)
		arm.rotation_degrees = Vector3(-28.0, 0.0, side * 8.0)
		_visual_root.add_child(arm)

		var claw := MeshInstance3D.new()
		var cm := PrismMesh.new()
		cm.size = Vector3(0.08, 0.24, 0.08)
		claw.mesh = cm
		claw.material_override = blood
		claw.position = Vector3(side * 0.38, 0.68, -0.45)
		claw.rotation_degrees = Vector3(-125.0, 0.0, 0.0)
		_visual_root.add_child(claw)

		var leg := MeshInstance3D.new()
		var lm := CapsuleMesh.new()
		lm.radius = 0.075
		lm.height = 1.12
		leg.mesh = lm
		leg.material_override = skin
		leg.position = Vector3(side * 0.15, 0.56, 0.0)
		_visual_root.add_child(leg)

	_head_node = Node3D.new()
	_head_node.position = Vector3(0.0, 2.02, -0.14)
	_visual_root.add_child(_head_node)

	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.42
	skull.mesh = sm
	skull.material_override = bone
	_head_node.add_child(skull)

	var jaw := MeshInstance3D.new()
	var jm := BoxMesh.new()
	jm.size = Vector3(0.18, 0.15, 0.16)
	jaw.mesh = jm
	jaw.material_override = blood
	jaw.position = Vector3(0.0, -0.15, -0.06)
	_head_node.add_child(jaw)

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.18, 0.1, 1.0)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.15, 0.08, 1.0)
	eye_mat.emission_energy_multiplier = 6.0
	for side in [-0.065, 0.065]:
		var eye := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.026
		sp.height = 0.052
		eye.mesh = sp
		eye.material_override = eye_mat
		eye.position = Vector3(side, 0.04, -0.16)
		_head_node.add_child(eye)

func _build_waypoint_graph() -> void:
	var wp_parent := get_node_or_null(waypoints_node_path)
	if wp_parent == null:
		return
	var loop_ids: Array[int] = []
	var branch_ids: Array[int] = []
	var idx := 0
	for child in wp_parent.get_children():
		if child is Node3D:
			var pos := (child as Node3D).global_position
			_waypoint_positions.append(pos)
			_astar.add_point(idx, pos)
			if child.name.begins_with("Room"):
				branch_ids.append(idx)
			else:
				loop_ids.append(idx)
			idx += 1

	_loop_count = loop_ids.size()
	if _loop_count >= 2:
		for i in range(_loop_count):
			_astar.connect_points(loop_ids[i], loop_ids[(i + 1) % _loop_count], true)

	for bid in branch_ids:
		var bpos := _waypoint_positions[bid]
		var best_lid := -1
		var best_d := 9999.0
		for lid in loop_ids:
			var d := bpos.distance_to(_waypoint_positions[lid])
			if d < best_d:
				best_d = d
				best_lid = lid
		if best_lid >= 0:
			_astar.connect_points(bid, best_lid, true)

	if _loop_count > 0:
		_patrol_index = 0

func _compute_path_to(target_pos: Vector3) -> void:
	if _waypoint_positions.is_empty():
		_current_path = PackedVector3Array([target_pos])
		_path_index = 0
		return
	var start_id := _astar.get_closest_point(global_position)
	var end_id := _astar.get_closest_point(target_pos)
	var pts := _astar.get_point_path(start_id, end_id)
	var full := PackedVector3Array()
	for p in pts:
		full.append(p)
	full.append(target_pos)
	_current_path = full
	_path_index = 0

func _can_see_player() -> bool:
	if _player == null or _player.get("is_dead") == true or _player.get("is_won") == true:
		return false
	if _player.get("is_hidden") == true:
		return false

	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	var fl_on := bool(_player.get("flashlight_on"))
	var max_range := vision_range_flashlight if fl_on else vision_range_dark
	if dist > max_range:
		return false

	if dist > 2.0:
		var forward := -global_transform.basis.z
		forward.y = 0.0
		var dir_flat := Vector3(to_player.x, 0.0, to_player.z)
		if forward.length_squared() > 0.001 and dir_flat.length_squared() > 0.001:
			var dot := forward.normalized().dot(dir_flat.normalized())
			if dot < cos(deg_to_rad(fov_degrees * 0.5)):
				return false

	var space := get_world_3d().direct_space_state
	var from_pos := global_position + Vector3(0.0, 1.65, 0.0)
	var to_pos := _player.global_position + Vector3(0.0, 1.3, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	return hit.collider == _player

func _can_hear_player() -> bool:
	if _player == null or _player.get("is_dead") == true or _player.get("is_won") == true or _player.get("is_hidden") == true:
		return false
	var noise_raw: Variant = _player.get("current_noise_level")
	var noise := 0.0
	if noise_raw is float:
		noise = noise_raw
	elif noise_raw is int:
		var noise_whole: int = noise_raw
		noise = float(noise_whole)
	if noise <= 0.05:
		return false
	var dist := global_position.distance_to(_player.global_position)
	if noise >= 0.9:
		return dist <= 16.0
	elif noise >= 0.4:
		return dist <= 6.5
	else:
		return dist <= 2.2

func _enter_chase() -> void:
	if state != State.CHASE:
		state = State.CHASE
		_roar_audio.play()
		_play_anim("run")
	_lose_sight_timer = 4.5
	_eye_light.light_energy = 1.75

func _enter_investigate(pos: Vector3) -> void:
	state = State.INVESTIGATE
	_last_known_pos = pos
	_investigate_wait = 0.0
	_compute_path_to(pos)
	_eye_light.light_energy = 1.0
	_play_anim("walk")

func _enter_patrol() -> void:
	state = State.PATROL
	_known_hiding_locker = null
	_eye_light.light_energy = 0.55
	_play_anim("walk")
	if _loop_count > 0:
		_patrol_index = (_patrol_index + 1) % _loop_count
		_compute_path_to(_waypoint_positions[_patrol_index])

func _play_anim(keyword: String) -> void:
	if _anim_player == null:
		return
	var anims := _anim_player.get_animation_list()
	if anims.is_empty():
		return
	var chosen := anims[0]
	for a in anims:
		if keyword in a.to_lower():
			chosen = a
			break
	if _anim_player.current_animation != chosen:
		_anim_player.play(chosen)

func _open_blocking_doors() -> void:
	if state != State.CHASE and state != State.INVESTIGATE:
		return
	for d in get_tree().get_nodes_in_group("interactive_door"):
		if d is Node3D and d.has_method("force_open_by_monster"):
			if _flat_dist(global_position, d.global_position) < 2.1:
				d.call("force_open_by_monster")

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _player == null:
		_find_player()
		return

	if _player.get("is_won") == true or state == State.ATTACK:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	_anim_time += delta * (9.5 if state == State.CHASE else 4.2)
	if _visual_root and _anim_player == null:
		_visual_root.position.y = absf(sin(_anim_time)) * (0.09 if state == State.CHASE else 0.04)
		_visual_root.rotation.z = sin(_anim_time * 0.5) * 0.045
		if _head_node and randf() < 0.04:
			_head_node.rotation_degrees.z = randf_range(-24.0, 24.0)
		elif _head_node:
			_head_node.rotation_degrees.z = lerpf(_head_node.rotation_degrees.z, 0.0, 6.0 * delta)

	_open_blocking_doors()

	if _known_hiding_locker != null:
		if _player.get("is_hidden") != true:
			_known_hiding_locker = null
		else:
			var exit_pt: Vector3 = _known_hiding_locker.call("get_exit_position")
			if _flat_dist(global_position, exit_pt) <= 1.65:
				state = State.ATTACK
				_known_hiding_locker = null
				if _player.has_method("die_by_monster"):
					_player.die_by_monster(global_position + Vector3(0.0, 1.95, 0.0))
				return

	var sees_player := _can_see_player()
	var hears_player := _can_hear_player()

	if sees_player:
		_last_known_pos = _player.global_position
		_known_hiding_locker = null
		_enter_chase()
	elif hears_player and state != State.CHASE:
		_enter_investigate(_player.global_position)

	if _player.get("is_dead") != true and _player.get("is_hidden") != true:
		var flat_dist := _flat_dist(global_position, _player.global_position)
		if flat_dist <= catch_distance and (sees_player or state == State.CHASE):
			state = State.ATTACK
			var face_dir := _player.global_position - global_position
			rotation.y = atan2(-face_dir.x, -face_dir.z)
			if _player.has_method("die_by_monster"):
				_player.die_by_monster(global_position + Vector3(0.0, 1.95, 0.0))
			return

	var move_speed := patrol_speed
	var target_point := global_position
	var should_move := true

	match state:
		State.PATROL:
			move_speed = patrol_speed
			if _current_path.is_empty() or _path_index >= _current_path.size():
				_enter_patrol()
			if _path_index < _current_path.size():
				target_point = _current_path[_path_index]
				if _flat_dist(global_position, target_point) < 0.75:
					_path_index += 1

		State.INVESTIGATE:
			move_speed = investigate_speed
			if _path_index < _current_path.size():
				target_point = _current_path[_path_index]
				if _flat_dist(global_position, target_point) < 0.85:
					_path_index += 1
			else:
				should_move = false
				_investigate_wait += delta
				rotation.y += sin(_investigate_wait * 2.5) * delta * 1.4
				if _investigate_wait >= 2.8:
					_enter_patrol()

		State.CHASE:
			move_speed = chase_speed
			if sees_player:
				target_point = _player.global_position
				_lose_sight_timer = 4.5
			else:
				_lose_sight_timer -= delta
				_repath_timer -= delta
				if _repath_timer <= 0.0:
					_compute_path_to(_last_known_pos)
					_repath_timer = 0.45
				if _path_index < _current_path.size():
					target_point = _current_path[_path_index]
					if _flat_dist(global_position, target_point) < 0.85:
						_path_index += 1
				if _lose_sight_timer <= 0.0:
					_enter_investigate(_last_known_pos)

	if should_move:
		var dir := target_point - global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			dir = dir.normalized()
			velocity.x = lerpf(velocity.x, dir.x * move_speed, 8.0 * delta)
			velocity.z = lerpf(velocity.z, dir.z * move_speed, 8.0 * delta)
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 8.0 * delta)

			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_audio.pitch_scale = randf_range(0.85, 1.08)
				_step_audio.volume_db = 2.5 if state == State.CHASE else -3.5
				_step_audio.play()
				_step_timer = 0.34 if state == State.CHASE else (0.5 if state == State.INVESTIGATE else 0.7)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)

	move_and_slide()

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
