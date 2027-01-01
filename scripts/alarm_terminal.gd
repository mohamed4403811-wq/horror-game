extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

@export var decoy_target_pos: Vector3 = Vector3(14.0, 0.5, -10.5)
@export var cooldown_seconds: float = 25.0

var _cooldown: float = 0.0
var _btn_mat: StandardMaterial3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.65, 0.45, 0.5)
	col.shape = box
	add_child(col)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.14, 0.16, 0.18, 1.0)
	base_mat.metallic = 0.6
	base_mat.roughness = 0.5

	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.1, 0.24)
	base.mesh = bm
	base.material_override = base_mat
	add_child(base)

	_btn_mat = StandardMaterial3D.new()
	_btn_mat.albedo_color = Color(0.15, 0.95, 0.35, 1.0)
	_btn_mat.emission_enabled = true
	_btn_mat.emission = Color(0.15, 0.95, 0.35, 1.0)
	_btn_mat.emission_energy_multiplier = 2.8

	var btn := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.06
	cm.height = 0.05
	btn.mesh = cm
	btn.material_override = _btn_mat
	btn.position = Vector3(0.0, 0.07, 0.0)
	add_child(btn)

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)
		if _cooldown <= 0.0:
			_btn_mat.albedo_color = Color(0.15, 0.95, 0.35, 1.0)
			_btn_mat.emission = Color(0.15, 0.95, 0.35, 1.0)

func get_prompt(_player: Node3D) -> String:
	if _cooldown > 0.0:
		return Lang.t("alarm_wait") % int(ceil(_cooldown))
	return Lang.t("alarm_prompt")

func interact(player: Node3D) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = cooldown_seconds
	_btn_mat.albedo_color = Color(0.95, 0.15, 0.12, 1.0)
	_btn_mat.emission = Color(0.95, 0.15, 0.12, 1.0)

	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = HorrorSFX.create_alarm_siren_sound()
	sfx.max_distance = 36.0
	sfx.volume_db = 2.0
	get_tree().current_scene.add_child(sfx)
	sfx.global_position = decoy_target_pos
	sfx.play()

	if player.has_method("show_notification"):
		player.show_notification(Lang.t("alarm_fired"), 3.8)

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("hear_distraction"):
			m.call("hear_distraction", decoy_target_pos)

	await get_tree().create_timer(3.2).timeout
	if is_instance_valid(sfx):
		sfx.stop()
		sfx.queue_free()