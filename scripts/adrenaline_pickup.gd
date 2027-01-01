extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

var _visual: Node3D
var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.34
	col.shape = sphere
	add_child(col)

	_visual = Node3D.new()
	add_child(_visual)
	_build_visual()
	_base_y = _visual.position.y

func _build_visual() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 0.95, 0.55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.12
	glass.emission_enabled = true
	glass.emission = Color(0.55, 0.85, 0.95, 1.0)
	glass.emission_energy_multiplier = 0.45

	var fluid := StandardMaterial3D.new()
	fluid.albedo_color = Color(0.85, 0.12, 0.16, 0.92)
	fluid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fluid.emission_enabled = true
	fluid.emission = Color(0.9, 0.08, 0.1, 1.0)
	fluid.emission_energy_multiplier = 0.7

	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.028
	cyl.bottom_radius = 0.028
	cyl.height = 0.11
	barrel.mesh = cyl
	barrel.material_override = glass
	barrel.position = Vector3(0.0, 0.1, 0.0)
	_visual.add_child(barrel)

	var fill := MeshInstance3D.new()
	var fill_mesh := CylinderMesh.new()
	fill_mesh.top_radius = 0.02
	fill_mesh.bottom_radius = 0.02
	fill_mesh.height = 0.07
	fill.mesh = fill_mesh
	fill.material_override = fluid
	fill.position = Vector3(0.0, 0.09, 0.0)
	_visual.add_child(fill)

	var needle := MeshInstance3D.new()
	var needle_mesh := CylinderMesh.new()
	needle_mesh.top_radius = 0.004
	needle_mesh.bottom_radius = 0.006
	needle_mesh.height = 0.07
	needle.mesh = needle_mesh
	needle.material_override = fluid
	needle.position = Vector3(0.0, 0.19, 0.0)
	_visual.add_child(needle)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.25, 0.28, 1.0)
	light.light_energy = 0.45
	light.omni_range = 1.8
	_visual.add_child(light)

func _process(delta: float) -> void:
	if _collected:
		return
	_time += delta
	_visual.rotation.y += delta * 1.4
	_visual.position.y = _base_y + sin(_time * 2.4) * 0.04

func get_prompt(_player: Node3D) -> String:
	return Lang.t("adrenaline_pickup")

func interact(player: Node3D) -> void:
	if _collected:
		return
	_collected = true
	if player.has_method("apply_adrenaline"):
		player.call("apply_adrenaline")

	var sfx := AudioStreamPlayer.new()
	sfx.stream = HorrorSFX.create_pickup_sound()
	sfx.volume_db = -2.0
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(sfx)
		sfx.finished.connect(sfx.queue_free)
		sfx.play()
	queue_free()
