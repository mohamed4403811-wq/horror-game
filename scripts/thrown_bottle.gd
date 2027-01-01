extends RigidBody3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")

var _shattered: bool = false
var _life: float = 4.5

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	contact_monitor = true
	max_contacts_reported = 4
	mass = 0.4

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.06
	cyl.height = 0.24
	col.shape = cyl
	add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.58, 0.34, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.12
	mat.metallic = 0.15

	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.055
	cm.height = 0.24
	mesh.mesh = cm
	mesh.material_override = mat
	add_child(mesh)

	body_entered.connect(_on_hit)

func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0 and not _shattered:
		_shatter()

func _on_hit(body: Node) -> void:
	if _shattered:
		return
	if body.is_in_group("player"):
		return
	_shatter()

func _shatter() -> void:
	_shattered = true
	var hit_pos := global_position

	var stream := HorrorSFX.load_audio_by_name("glass_shatter")
	if stream == null:
		stream = HorrorSFX.create_glass_shatter_sound()
	var sfx := AudioStreamPlayer3D.new()
	sfx.stream = stream
	sfx.volume_db = 3.5
	sfx.max_distance = 32.0
	get_tree().current_scene.add_child(sfx)
	sfx.global_position = hit_pos
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	# Alert all monsters to investigate the impact point!
	for m in get_tree().get_nodes_in_group("monster"):
		if m.has_method("hear_distraction"):
			m.call("hear_distraction", hit_pos)

	queue_free()