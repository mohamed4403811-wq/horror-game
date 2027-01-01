extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

var _collected: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.36
	col.shape = sp
	add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.65, 0.38, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.14
	mat.emission_enabled = true
	mat.emission = Color(0.14, 0.45, 0.25, 1.0)
	mat.emission_energy_multiplier = 0.35

	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.048
	bm.bottom_radius = 0.052
	bm.height = 0.17
	body.mesh = bm
	body.material_override = mat
	body.position = Vector3(0.0, 0.085, 0.0)
	add_child(body)

	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.02
	nm.bottom_radius = 0.032
	nm.height = 0.09
	neck.mesh = nm
	neck.material_override = mat
	neck.position = Vector3(0.0, 0.21, 0.0)
	add_child(neck)

func get_prompt(_player: Node3D) -> String:
	return Lang.t("pickup_bottle")

func interact(player: Node3D) -> void:
	if _collected:
		return
	if player.has_method("add_bottle"):
		if not player.call("add_bottle"):
			return
	_collected = true

	var sfx := AudioStreamPlayer.new()
	sfx.stream = HorrorSFX.create_pickup_sound()
	sfx.volume_db = -3.0
	get_tree().current_scene.add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
	queue_free()