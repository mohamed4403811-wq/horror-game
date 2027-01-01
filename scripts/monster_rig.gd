extends Node3D
## Procedural articulated horror body. Visual only — no AI, hearing, or navigation.

enum Pose {
	IDLE,
	WALK,
	CHASE,
	ATTACK,
}

const HIP_Y: float = 1.0425
const THIGH_LEN: float = 0.50
const SHIN_LEN: float = 0.48
const UPPER_LEN: float = 0.46
const FORE_LEN: float = 0.42

var head: Node3D

var _hips: Node3D
var _spine: Node3D
var _ribcage: Node3D
var _chest: Node3D
var _neck: Node3D
var _jaw: Node3D
var _l_upper: Node3D
var _l_fore: Node3D
var _l_claws: Node3D
var _r_upper: Node3D
var _r_fore: Node3D
var _r_claws: Node3D
var _l_thigh: Node3D
var _l_shin: Node3D
var _r_thigh: Node3D
var _r_shin: Node3D

var _phase: float = 0.0
var _time: float = 0.0
var _attack_t: float = 0.0
var _twitch_timer: float = 2.3
var _twitch_hold: float = 0.0
var _twitch_pitch: float = 0.0
var _twitch_yaw: float = 0.0
var _twitch_roll: float = 0.0
var _jaw_open: float = 7.0
var _l_claw_base: Vector3 = Vector3(-10.0, 0.0, 0.0)
var _r_claw_base: Vector3 = Vector3(-10.0, 0.0, 0.0)

func _init() -> void:
	name = "ProceduralMonsterRig"
	_build()
	_apply_pose(1.0, Pose.IDLE)

func advance(delta: float, next_pose: Pose) -> void:
	var step := delta
	if step < 0.0:
		step = 0.0
	_time += step
	if next_pose == Pose.ATTACK:
		_attack_t += step
	else:
		_attack_t = lerpf(_attack_t, 0.0, clampf(5.0 * step, 0.0, 1.0))
	var rate := 0.92
	if next_pose == Pose.CHASE:
		rate = 2.2
	elif next_pose == Pose.ATTACK:
		rate = 1.15
	elif next_pose == Pose.IDLE:
		rate = 0.28
	_phase += step * rate * TAU
	_update_twitch(step, next_pose)
	_apply_pose(step, next_pose)

func _update_twitch(delta: float, next_pose: Pose) -> void:
	if next_pose == Pose.IDLE:
		_twitch_timer -= delta
		if _twitch_timer <= 0.0:
			_twitch_timer = randf_range(2.2, 4.8)
			_twitch_pitch = randf_range(-28.0, 16.0)
			_twitch_yaw = randf_range(-34.0, 34.0)
			_twitch_roll = randf_range(-22.0, 22.0)
			_twitch_hold = 0.08
	else:
		_twitch_timer = maxf(_twitch_timer, 1.4)
	if _twitch_hold > 0.0:
		_twitch_hold = maxf(0.0, _twitch_hold - delta)
	else:
		var recover := clampf(7.5 * delta, 0.0, 1.0)
		_twitch_pitch = lerpf(_twitch_pitch, 0.0, recover)
		_twitch_yaw = lerpf(_twitch_yaw, 0.0, recover)
		_twitch_roll = lerpf(_twitch_roll, 0.0, recover)

func _apply_pose(delta: float, next_pose: Pose) -> void:
	if _hips == null or head == null or _jaw == null or _chest == null:
		return
	var strike := 0.0
	var windup := 0.0
	if next_pose == Pose.ATTACK:
		if _attack_t < 0.13:
			windup = clampf(_attack_t / 0.13, 0.0, 1.0)
		else:
			var u := clampf((_attack_t - 0.13) / 0.27, 0.0, 1.0)
			var inv := 1.0 - u
			strike = 1.0 - inv * inv * inv
			windup = 1.0 - strike

	var breath_rate := 2.15
	var breath_amp := 2.2
	var breath_scale := 0.018
	var thigh_amp := 0.0
	var arm_amp := 0.0
	var knee := -11.0
	var hunch := -14.0
	var hip_y := HIP_Y
	var hip_z := 0.0
	var blend := 8.0
	var rib_extra := 0.0
	if next_pose == Pose.IDLE:
		breath_rate = 1.42
		breath_amp = 7.2
		breath_scale = 0.06
		knee = -10.0
		hunch = -13.0
		blend = 7.0
	elif next_pose == Pose.WALK:
		breath_rate = 2.3
		breath_amp = 2.0
		breath_scale = 0.02
		thigh_amp = 22.0
		arm_amp = 15.0
		knee = -13.0
		hunch = -17.0
		blend = 11.0
	elif next_pose == Pose.CHASE:
		breath_rate = 5.6
		breath_amp = 2.6
		breath_scale = 0.03
		thigh_amp = 34.0
		arm_amp = 40.0
		knee = -22.0
		hunch = -30.0
		rib_extra = -12.0
		hip_y = HIP_Y - 0.05
		blend = 26.0
	else:
		breath_rate = 3.1
		breath_amp = 1.0
		breath_scale = 0.012
		knee = -18.0
		hunch = -16.0
		rib_extra = -14.0 * strike
		blend = 24.0

	var breath := sin(_time * breath_rate)
	var stride := sin(_phase)
	var sway := cos(_phase)
	if next_pose == Pose.WALK:
		hip_y = HIP_Y + (1.0 - absf(stride)) * 0.032
		hip_z = stride * 0.018
	elif next_pose == Pose.CHASE:
		hip_y = HIP_Y - 0.05 + (1.0 - absf(stride)) * 0.05
		hip_z = stride * 0.02
	elif next_pose == Pose.IDLE:
		hip_y = HIP_Y + breath * 0.012
	elif next_pose == Pose.ATTACK:
		hip_y = HIP_Y - 0.06 * windup + 0.03 * strike

	var root_pos := Vector3.ZERO
	var root_rot := Vector3.ZERO
	if next_pose == Pose.ATTACK:
		var decay := 1.0 - clampf((_attack_t - 0.13) / 0.75, 0.0, 1.0)
		var shake := sin(_attack_t * 46.0) * 4.2 * strike * decay
		root_pos = Vector3(shake * 0.004, -0.06 * windup + 0.07 * strike, 0.08 * windup - 0.64 * strike)
		root_rot = Vector3(6.0 * windup - 11.0 * strike, 0.0, shake)
	elif next_pose == Pose.CHASE:
		root_pos = Vector3(0.0, -0.015, -0.02)
	elif next_pose == Pose.IDLE:
		root_pos = Vector3(0.0, breath * 0.006, 0.0)
	_seek_pos(self, root_pos, delta, blend)
	_seek_rot(self, root_rot, delta, blend)

	var l_thigh_x := stride * thigh_amp
	var r_thigh_x := -stride * thigh_amp
	if next_pose == Pose.ATTACK:
		l_thigh_x = 8.0 * windup - 22.0 * strike
		r_thigh_x = -6.0 * windup + 28.0 * strike
	elif next_pose == Pose.IDLE:
		l_thigh_x = sin(_time * 0.52) * 2.0
		r_thigh_x = -sin(_time * 0.52) * 2.0
	var l_knee := knee - maxf(l_thigh_x, 0.0) * 0.82
	var r_knee := knee - maxf(r_thigh_x, 0.0) * 0.82

	var spine_x := hunch
	var spine_y := 0.0
	var spine_z := 0.0
	if next_pose == Pose.WALK:
		spine_x = hunch + breath * 1.2
		spine_y = stride * 6.5
		spine_z = stride * 2.6
	elif next_pose == Pose.CHASE:
		spine_x = hunch + breath * 0.8
		spine_y = stride * 10.0
		spine_z = stride * 4.5
	elif next_pose == Pose.IDLE:
		spine_x = hunch + breath * 2.4
		spine_z = sin(_time * 0.42) * 1.3
	else:
		spine_x = hunch + 8.0 * windup - 28.0 * strike
		spine_y = sin(_attack_t * 22.0) * 3.0 * strike
		spine_z = sin(_attack_t * 36.0) * 3.5 * strike

	var hip_rot := Vector3(0.0, -spine_y * 0.4, 0.0)
	if next_pose == Pose.WALK:
		hip_rot.z = stride * 3.2
	elif next_pose == Pose.CHASE:
		hip_rot.z = stride * 5.0
	elif next_pose == Pose.IDLE:
		hip_rot.z = sin(_time * 0.52) * 1.3
	_seek_pos(_hips, Vector3(0.0, hip_y, hip_z), delta, blend)
	_seek_rot(_hips, hip_rot, delta, blend)
	_seek_rot(_spine, Vector3(spine_x, spine_y, spine_z), delta, blend)

	var rib_x := rib_extra
	if next_pose == Pose.ATTACK:
		rib_x = -4.0 * windup - 14.0 * strike
	_seek_rot(_ribcage, Vector3(rib_x, 0.0, 0.0), delta, blend)
	var chest_pitch := breath * breath_amp
	if next_pose == Pose.ATTACK:
		chest_pitch = breath * 1.4
	_seek_rot(_chest, Vector3(chest_pitch, 0.0, 0.0), delta, blend)
	var pulse := 1.0 + breath * breath_scale
	_seek_scale(_chest, Vector3(pulse, 1.0 + breath * breath_scale * 1.35, 1.0 + breath * breath_scale * 0.4), delta, blend)

	var neck_x := -spine_x * 0.18
	var neck_y := -spine_y * 0.15
	if next_pose == Pose.CHASE:
		neck_x = 6.0
	elif next_pose == Pose.ATTACK:
		neck_x = -4.0 * windup + 18.0 * strike
		neck_y = 0.0
	_seek_rot(_neck, Vector3(neck_x, neck_y, 0.0), delta, blend)

	var head_speed := blend
	if _twitch_hold > 0.0 and next_pose == Pose.IDLE:
		head_speed = 46.0
	var head_x := -7.0
	var head_y := 0.0
	var head_z := 0.0
	if next_pose == Pose.IDLE:
		head_x = -6.0
		head_y = sin(_time * 0.31) * 4.5
	elif next_pose == Pose.WALK:
		head_x = -10.0
		head_y = stride * 3.5
		head_z = -stride * 2.4
	elif next_pose == Pose.CHASE:
		head_x = -20.0 + sin(_time * 7.2) * 2.2
		head_z = stride * 4.0
	else:
		head_x = -4.0 * windup - 22.0 * strike
		head_y = sin(_attack_t * 30.0) * 5.0 * strike
		head_z = sin(_attack_t * 42.0) * 8.0 * strike
	head_x += _twitch_pitch
	head_y += _twitch_yaw
	head_z += _twitch_roll
	_seek_rot(head, Vector3(head_x, head_y, head_z), delta, head_speed)

	var jaw_target := 8.0
	if next_pose == Pose.IDLE:
		jaw_target = 6.5
		if _twitch_hold > 0.0:
			jaw_target += 8.0
	elif next_pose == Pose.WALK:
		jaw_target = 9.0
	elif next_pose == Pose.CHASE:
		jaw_target = 46.0
	else:
		jaw_target = 14.0 * windup + 64.0 * strike
	var jaw_speed := blend
	if next_pose == Pose.CHASE or next_pose == Pose.ATTACK:
		jaw_speed = 20.0
	_jaw_open = lerpf(_jaw_open, jaw_target, clampf(jaw_speed * delta, 0.0, 1.0))
	var chatter := 0.0
	if next_pose == Pose.CHASE:
		chatter = sin(_time * 9.0) * 7.5
	elif next_pose == Pose.IDLE:
		chatter = breath * 1.3
	_set_rot(_jaw, Vector3(-(_jaw_open + chatter), 0.0, 0.0))

	var arm_base := 12.0
	var l_arm_z := -15.0
	var r_arm_z := 18.0
	var l_arm_y := 6.0
	var r_arm_y := -5.0
	if next_pose == Pose.IDLE:
		arm_base = 8.0 + sin(_time * 1.42) * 3.0
		l_arm_z = -14.0 + sin(_time * 1.15) * 2.5
		r_arm_z = 19.0 + sin(_time * 1.15 + 0.7) * 2.5
	elif next_pose == Pose.WALK:
		arm_base = 14.0
		l_arm_z = -14.0 + sway * 6.0
		r_arm_z = 16.0 - sway * 6.0
	elif next_pose == Pose.CHASE:
		arm_base = 30.0
		l_arm_z = -28.0 + sin(_phase * 2.0) * 10.0
		r_arm_z = 32.0 - sin(_phase * 2.0) * 10.0
		l_arm_y = 12.0
		r_arm_y = -10.0
	else:
		arm_base = 8.0 - 36.0 * windup + 78.0 * strike
		l_arm_z = lerpf(-20.0, -5.0, strike)
		r_arm_z = lerpf(24.0, 5.0, strike)
	var l_arm_x := arm_base - stride * arm_amp
	var r_arm_x := arm_base + stride * arm_amp
	if next_pose == Pose.ATTACK:
		l_arm_x = arm_base
		r_arm_x = arm_base + 4.0 * strike
	_seek_rot(_l_upper, Vector3(l_arm_x, l_arm_y, l_arm_z), delta, blend)
	_seek_rot(_r_upper, Vector3(r_arm_x, r_arm_y, r_arm_z), delta, blend)

	var fore := -28.0
	if next_pose == Pose.WALK:
		fore = -34.0 + sway * 5.0
	elif next_pose == Pose.CHASE:
		fore = -14.0 + sin(_phase * 2.0) * 24.0
	elif next_pose == Pose.ATTACK:
		fore = -46.0 * windup + lerpf(-8.0, -2.0, strike)
	else:
		fore = -26.0 + sin(_time * 1.42) * 2.0
	_seek_rot(_l_fore, Vector3(fore, 0.0, 5.0), delta, blend)
	_seek_rot(_r_fore, Vector3(fore - 4.0, 0.0, -6.0), delta, blend)

	var claw_target := Vector3(-10.0, 0.0, 0.0)
	var flail := 0.0
	var flail_z := 0.0
	var osc_phase := _phase
	if next_pose == Pose.WALK:
		claw_target = Vector3(-12.0, 0.0, 0.0)
		flail = 6.0
		flail_z = 4.0
	elif next_pose == Pose.CHASE:
		claw_target = Vector3(-4.0, 0.0, 0.0)
		flail = 36.0
		flail_z = 24.0
		osc_phase = _time * 16.5
	elif next_pose == Pose.ATTACK:
		claw_target = Vector3(-8.0 * windup - 30.0 * strike, 0.0, 0.0)
		flail = 22.0 * maxf(strike, windup * 0.35)
		flail_z = 16.0 * strike
		osc_phase = _time * 23.0
	_l_claw_base = _seek_vec(_l_claw_base, claw_target, delta, blend + 4.0)
	_r_claw_base = _seek_vec(_r_claw_base, claw_target, delta, blend + 4.0)
	var osc := sin(osc_phase) * flail
	var osc_z := sin(osc_phase + 1.15) * flail_z
	_set_rot(_l_claws, _l_claw_base + Vector3(osc, 0.0, osc_z))
	_set_rot(_r_claws, _r_claw_base + Vector3(osc, 0.0, -osc_z))

	_seek_rot(_l_thigh, Vector3(l_thigh_x, 0.0, 2.0), delta, blend)
	_seek_rot(_r_thigh, Vector3(r_thigh_x, 0.0, -2.2), delta, blend)
	_seek_rot(_l_shin, Vector3(l_knee, 0.0, 0.0), delta, blend)
	_seek_rot(_r_shin, Vector3(r_knee, 0.0, 0.0), delta, blend)

func _seek_rot(bone: Node3D, target_deg: Vector3, delta: float, speed: float) -> void:
	if bone == null:
		return
	var weight := clampf(speed * delta, 0.0, 1.0)
	var cur := bone.rotation_degrees
	bone.rotation_degrees = Vector3(
		lerpf(cur.x, target_deg.x, weight),
		lerpf(cur.y, target_deg.y, weight),
		lerpf(cur.z, target_deg.z, weight)
	)

func _seek_pos(bone: Node3D, target: Vector3, delta: float, speed: float) -> void:
	if bone == null:
		return
	var weight := clampf(speed * delta, 0.0, 1.0)
	var cur := bone.position
	bone.position = Vector3(
		lerpf(cur.x, target.x, weight),
		lerpf(cur.y, target.y, weight),
		lerpf(cur.z, target.z, weight)
	)

func _seek_scale(bone: Node3D, target: Vector3, delta: float, speed: float) -> void:
	if bone == null:
		return
	var weight := clampf(speed * delta, 0.0, 1.0)
	var cur := bone.scale
	bone.scale = Vector3(
		lerpf(cur.x, target.x, weight),
		lerpf(cur.y, target.y, weight),
		lerpf(cur.z, target.z, weight)
	)

func _seek_vec(current: Vector3, target: Vector3, delta: float, speed: float) -> Vector3:
	var weight := clampf(speed * delta, 0.0, 1.0)
	return Vector3(
		lerpf(current.x, target.x, weight),
		lerpf(current.y, target.y, weight),
		lerpf(current.z, target.z, weight)
	)

func _set_rot(bone: Node3D, rot_deg: Vector3) -> void:
	if bone == null:
		return
	bone.rotation_degrees = rot_deg

func _build() -> void:
	var skin := _make_mat(Color(0.11, 0.088, 0.08, 1.0), 0.62, 0.02, 0.0, Color(0.0, 0.0, 0.0, 1.0))
	skin.rim_enabled = true
	skin.rim = 0.34
	skin.rim_tint = 0.18
	var skin_dark := _make_mat(Color(0.055, 0.045, 0.042, 1.0), 0.48, 0.04, 0.0, Color(0.0, 0.0, 0.0, 1.0))
	var bone_mat := _make_mat(Color(0.46, 0.41, 0.34, 1.0), 0.58, 0.0, 0.0, Color(0.0, 0.0, 0.0, 1.0))
	var blood := _make_mat(Color(0.28, 0.015, 0.015, 1.0), 0.22, 0.12, 0.28, Color(0.55, 0.0, 0.0, 1.0))
	var claw_mat := _make_mat(Color(0.07, 0.06, 0.055, 1.0), 0.32, 0.22, 0.0, Color(0.0, 0.0, 0.0, 1.0))
	var tooth := _make_mat(Color(0.84, 0.8, 0.7, 1.0), 0.38, 0.05, 0.15, Color(0.9, 0.86, 0.75, 1.0))
	var eye_mat := _make_mat(Color(1.0, 0.16, 0.07, 1.0), 0.18, 0.0, 6.0, Color(1.0, 0.12, 0.05, 1.0))
	var socket := _make_mat(Color(0.015, 0.008, 0.008, 1.0), 0.7, 0.0, 0.0, Color(0.0, 0.0, 0.0, 1.0))

	_hips = _pivot(self, "Hips", Vector3(0.0, HIP_Y, 0.0))
	_add_sphere(_hips, skin_dark, 0.15, 0.22, Vector3(0.0, -0.02, 0.0), 10)

	_spine = _pivot(_hips, "Spine", Vector3(0.0, 0.06, 0.01))
	_add_capsule(_spine, skin_dark, 0.11, 0.34, Vector3(0.0, 0.14, -0.02), Vector3.ZERO, 10)
	for i in 4:
		var y := 0.05 + float(i) * 0.07
		_add_sphere(_spine, bone_mat, 0.04, 0.07, Vector3(0.0, y, 0.015), 8)
		if i < 3:
			_add_prism(_spine, bone_mat, Vector3(0.035, 0.11, 0.035), Vector3(0.0, y + 0.02, 0.07), Vector3(-28.0, 0.0, 0.0))

	_ribcage = _pivot(_spine, "Ribcage", Vector3(0.0, 0.36, -0.05))
	_chest = _pivot(_ribcage, "Chest", Vector3(0.0, 0.04, -0.02))
	_add_capsule(_chest, skin, 0.155, 0.4, Vector3(0.0, 0.02, 0.0), Vector3(10.0, 0.0, 0.0), 10)
	_add_box(_chest, bone_mat, Vector3(0.055, 0.26, 0.035), Vector3(0.0, 0.02, -0.145), Vector3.ZERO)
	_add_box(_chest, blood, Vector3(0.1, 0.14, 0.025), Vector3(0.05, -0.02, -0.155), Vector3(0.0, 8.0, 0.0))
	_add_box(_chest, skin_dark, Vector3(0.12, 0.05, 0.02), Vector3(-0.06, 0.08, -0.15), Vector3(0.0, 0.0, 12.0))
	for i in 5:
		var idx := float(i)
		var rib_y := 0.14 - idx * 0.055
		var rib_w := 0.38 - idx * 0.03
		_add_rib(_chest, bone_mat, rib_y, rib_w, -1.0)
		_add_rib(_chest, bone_mat, rib_y, rib_w, 1.0)
	_add_box(_ribcage, bone_mat, Vector3(0.44, 0.028, 0.05), Vector3(0.0, 0.2, -0.02), Vector3(0.0, 0.0, 6.0))

	_neck = _pivot(_ribcage, "Neck", Vector3(0.0, 0.28, -0.05))
	_add_cylinder(_neck, skin_dark, 0.05, 0.075, 0.16, Vector3(0.0, 0.08, 0.0), 8)
	_add_sphere(_neck, bone_mat, 0.055, 0.07, Vector3(0.0, 0.0, 0.0), 8)

	head = _pivot(_neck, "Head", Vector3(0.0, 0.17, -0.04))
	_add_sphere(head, bone_mat, 0.115, 0.32, Vector3(0.0, 0.04, -0.01), 12)
	_add_box(head, bone_mat, Vector3(0.2, 0.035, 0.08), Vector3(0.0, 0.07, -0.1), Vector3(14.0, 0.0, 0.0))
	_add_sphere(head, blood, 0.045, 0.07, Vector3(0.0, -0.045, -0.1), 8)
	_add_eye(head, eye_mat, socket, -1.0)
	_add_eye(head, eye_mat, socket, 1.0)
	_add_box(head, socket, Vector3(0.035, 0.05, 0.02), Vector3(-0.075, -0.02, -0.12), Vector3.ZERO)
	_add_box(head, socket, Vector3(0.035, 0.05, 0.02), Vector3(0.075, -0.015, -0.125), Vector3.ZERO)
	_add_teeth(head, tooth, 7, -0.02, -0.145, 0.0)

	_jaw = _pivot(head, "LowerJaw", Vector3(0.0, -0.045, -0.02))
	_add_box(_jaw, bone_mat, Vector3(0.15, 0.045, 0.16), Vector3(0.0, -0.03, -0.08), Vector3.ZERO)
	_add_box(_jaw, blood, Vector3(0.1, 0.02, 0.08), Vector3(0.0, -0.02, -0.1), Vector3.ZERO)
	_add_teeth(_jaw, tooth, 6, -0.045, -0.13, 1.0)

	_build_arm(-1.0, skin, skin_dark, bone_mat, claw_mat, blood)
	_build_arm(1.0, skin, skin_dark, bone_mat, claw_mat, blood)
	_build_leg(-1.0, skin, bone_mat, blood)
	_build_leg(1.0, skin, bone_mat, blood)

func _build_arm(side: float, skin: Material, skin_dark: Material, bone_mat: Material, claw_mat: Material, blood: Material) -> void:
	var shoulder := Vector3(side * 0.25, 0.12, -0.03)
	var upper_name := "LeftUpperArm"
	var fore_name := "LeftForearm"
	var claw_name := "LeftClaws"
	if side > 0.0:
		shoulder.y += 0.035
		shoulder.z -= 0.025
		upper_name = "RightUpperArm"
		fore_name = "RightForearm"
		claw_name = "RightClaws"
	_add_sphere(_ribcage, bone_mat, 0.055, 0.1, shoulder, 8)
	var upper := _pivot(_ribcage, upper_name, shoulder)
	_add_cylinder(upper, skin, 0.05, 0.038, UPPER_LEN, Vector3(0.0, -UPPER_LEN * 0.5, 0.0), 8)
	_add_sphere(upper, bone_mat, 0.042, 0.08, Vector3(0.0, -UPPER_LEN, 0.0), 8)
	var fore := _pivot(upper, fore_name, Vector3(0.0, -UPPER_LEN, 0.0))
	_add_cylinder(fore, skin_dark, 0.036, 0.024, FORE_LEN, Vector3(0.0, -FORE_LEN * 0.5, 0.0), 7)
	var claws := _pivot(fore, claw_name, Vector3(0.0, -FORE_LEN, -0.01))
	_add_box(claws, claw_mat, Vector3(0.1, 0.035, 0.07), Vector3(0.0, -0.015, -0.01), Vector3.ZERO)
	_add_claws(claws, claw_mat, blood)
	if side < 0.0:
		_l_upper = upper
		_l_fore = fore
		_l_claws = claws
	else:
		_r_upper = upper
		_r_fore = fore
		_r_claws = claws

func _build_leg(side: float, skin: Material, bone_mat: Material, blood: Material) -> void:
	var origin := Vector3(side * 0.12, -0.03, 0.01)
	var thigh_name := "LeftThigh"
	var shin_name := "LeftShin"
	if side > 0.0:
		thigh_name = "RightThigh"
		shin_name = "RightShin"
	var thigh := _pivot(_hips, thigh_name, origin)
	_add_cylinder(thigh, skin, 0.072, 0.05, THIGH_LEN, Vector3(0.0, -THIGH_LEN * 0.5, 0.0), 8)
	_add_sphere(thigh, bone_mat, 0.048, 0.09, Vector3(0.0, -THIGH_LEN, 0.015), 8)
	var shin := _pivot(thigh, shin_name, Vector3(0.0, -THIGH_LEN, 0.0))
	_add_cylinder(shin, skin, 0.046, 0.03, SHIN_LEN, Vector3(0.0, -SHIN_LEN * 0.5, 0.0), 7)
	_add_box(shin, skin, Vector3(0.09, 0.045, 0.2), Vector3(0.0, -SHIN_LEN - 0.01, -0.05), Vector3.ZERO)
	_add_prism(shin, bone_mat, Vector3(0.04, 0.1, 0.04), Vector3(side * 0.01, -SHIN_LEN + 0.02, 0.06), Vector3(42.0, 0.0, 0.0))
	if side > 0.0:
		_add_box(shin, blood, Vector3(0.02, 0.18, 0.03), Vector3(0.03, -0.22, -0.02), Vector3.ZERO)
		_r_thigh = thigh
		_r_shin = shin
	else:
		_l_thigh = thigh
		_l_shin = shin

func _add_rib(parent: Node3D, mat: Material, y: float, width: float, side: float) -> void:
	_add_box(parent, mat, Vector3(width * 0.52, 0.022, 0.032), Vector3(side * width * 0.26, y, 0.0), Vector3(0.0, 0.0, side * -16.0))

func _add_eye(parent: Node3D, eye_mat: Material, socket_mat: Material, side: float) -> void:
	_add_sphere(parent, socket_mat, 0.028, 0.046, Vector3(side * 0.055, 0.02, -0.1), 8)
	_add_sphere(parent, eye_mat, 0.018, 0.034, Vector3(side * 0.058, 0.022, -0.128), 8)

func _add_teeth(parent: Node3D, mat: Material, count: int, y: float, z: float, flip: float) -> void:
	if count <= 1:
		return
	var span := 0.1
	for i in count:
		var t := float(i) / float(count - 1)
		var x := lerpf(-span, span, t)
		_add_prism(parent, mat, Vector3(0.015, 0.04, 0.015), Vector3(x, y, z), Vector3(180.0 * flip, 0.0, 0.0))

func _add_claws(parent: Node3D, claw_mat: Material, blood: Material) -> void:
	var spreads: Array[float] = [-0.046, -0.016, 0.016, 0.046]
	var lengths: Array[float] = [0.13, 0.2, 0.22, 0.14]
	for i in spreads.size():
		var length: float = lengths[i]
		var mat: Material = claw_mat
		if i == 1:
			mat = blood
		var pos := Vector3(spreads[i], -length * 0.32, -0.02)
		_add_prism(parent, mat, Vector3(0.02, length, 0.02), pos, Vector3(-102.0, 0.0, spreads[i] * 260.0))

func _pivot(parent: Node3D, bone_name: String, pos: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = bone_name
	joint.position = pos
	parent.add_child(joint)
	return joint

func _add_box(parent: Node3D, mat: Material, size: Vector3, pos: Vector3, rot_deg: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, mat, pos, rot_deg)

func _add_sphere(parent: Node3D, mat: Material, radius: float, height: float, pos: Vector3, segments: int) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = segments
	_add_mesh(parent, mesh, mat, pos, Vector3.ZERO)

func _add_capsule(parent: Node3D, mat: Material, radius: float, height: float, pos: Vector3, rot_deg: Vector3, segments: int) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	_add_mesh(parent, mesh, mat, pos, rot_deg)

func _add_cylinder(parent: Node3D, mat: Material, radius_top: float, radius_bottom: float, height: float, pos: Vector3, segments: int) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = segments
	_add_mesh(parent, mesh, mat, pos, Vector3.ZERO)

func _add_prism(parent: Node3D, mat: Material, size: Vector3, pos: Vector3, rot_deg: Vector3) -> void:
	var mesh := PrismMesh.new()
	mesh.size = size
	_add_mesh(parent, mesh, mat, pos, rot_deg)

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)

func _make_mat(albedo: Color, rough: float, metal: float, emit_energy: float, emit: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.metallic = metal
	if emit_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emit
		mat.emission_energy_multiplier = emit_energy
	return mat
