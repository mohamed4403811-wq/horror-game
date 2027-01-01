extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

var _cooldown: float = 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false
	monitoring = true

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.45, 1.6)
	col.shape = box
	col.position = Vector3(0.0, 0.2, 0.0)
	add_child(col)

	_build_glass_shards()
	body_entered.connect(_on_body_entered)

func _build_glass_shards() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.92, 0.88, 0.65)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.12
	mat.metallic = 0.25

	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(global_position.x * 13.0 + global_position.z * 29.0)) + 7
	for _i in range(18):
		var shard := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(rng.randf_range(0.07, 0.22), 0.015, rng.randf_range(0.06, 0.18))
		shard.mesh = pm
		shard.material_override = mat
		shard.position = Vector3(rng.randf_range(-0.95, 0.95), 0.012, rng.randf_range(-0.65, 0.65))
		shard.rotation_degrees = Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0)
		add_child(shard)

func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta

func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if not (body.is_in_group("player") or body.name == "Player"):
		return
	if body.get("is_hidden") == true or body.get("is_dead") == true:
		return

	# Crouching lets you cross broken glass silently!
	if Input.is_action_pressed("crouch"):
		return

	_cooldown = 3.2
	var stream := HorrorSFX.load_audio_by_name("glass_step")
	if stream == null:
		stream = HorrorSFX.create_glass_shatter_sound()
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.volume_db = 2.0
	sfx.max_distance = 26.0
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	if body.has_method("trigger_camera_shake"):
		body.trigger_camera_shake(0.06)
	if body.has_method("show_notification"):
		body.show_notification(Lang.t("glass_step"), 3.2)

	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("hear_distraction"):
			m.call("hear_distraction", global_position)