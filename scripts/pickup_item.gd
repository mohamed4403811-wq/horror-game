extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

enum ItemType { KEY, BATTERY }

@export var item_type: ItemType = ItemType.KEY
@export var item_name_key: String = "key_ward"
@export var battery_amount: float = 45.0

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
	sphere.radius = 0.44
	col.shape = sphere
	add_child(col)

	_visual = Node3D.new()
	add_child(_visual)
	_build_visual()
	_base_y = _visual.position.y

func _build_visual() -> void:
	var light := OmniLight3D.new()
	light.omni_range = 2.6
	light.light_energy = 0.72

	if item_type == ItemType.KEY:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.78, 0.25, 1.0)
		mat.metallic = 0.9
		mat.roughness = 0.22
		mat.emission_enabled = true
		mat.emission = Color(0.85, 0.62, 0.12, 1.0)
		mat.emission_energy_multiplier = 0.95

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.045
		torus.outer_radius = 0.085
		ring.mesh = torus
		ring.material_override = mat
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.position = Vector3(-0.08, 0.0, 0.0)
		_visual.add_child(ring)

		var shaft := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.24, 0.028, 0.028)
		shaft.mesh = box
		shaft.material_override = mat
		shaft.position = Vector3(0.08, 0.0, 0.0)
		_visual.add_child(shaft)

		for tooth_x in [0.14, 0.19]:
			var tooth := MeshInstance3D.new()
			var tbox := BoxMesh.new()
			tbox.size = Vector3(0.026, 0.06, 0.026)
			tooth.mesh = tbox
			tooth.material_override = mat
			tooth.position = Vector3(tooth_x, -0.035, 0.0)
			_visual.add_child(tooth)

		light.light_color = Color(1.0, 0.82, 0.3, 1.0)
	else:
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color(0.12, 0.55, 0.28, 1.0)
		body_mat.metallic = 0.4
		body_mat.roughness = 0.35
		body_mat.emission_enabled = true
		body_mat.emission = Color(0.1, 0.65, 0.3, 1.0)
		body_mat.emission_energy_multiplier = 0.5

		var cap_mat := StandardMaterial3D.new()
		cap_mat.albedo_color = Color(0.85, 0.85, 0.88, 1.0)
		cap_mat.metallic = 0.85
		cap_mat.roughness = 0.2

		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.055
		cm.height = 0.18
		cyl.mesh = cm
		cyl.material_override = body_mat
		_visual.add_child(cyl)

		var cap := MeshInstance3D.new()
		var capm := CylinderMesh.new()
		capm.top_radius = 0.025
		capm.bottom_radius = 0.025
		capm.height = 0.03
		cap.mesh = capm
		cap.material_override = cap_mat
		cap.position = Vector3(0.0, 0.1, 0.0)
		_visual.add_child(cap)

		light.light_color = Color(0.25, 0.95, 0.45, 1.0)

	_visual.add_child(light)

func _process(delta: float) -> void:
	if _collected:
		return
	_time += delta
	_visual.rotation.y += delta * 1.6
	_visual.position.y = _base_y + sin(_time * 2.6) * 0.05

func get_prompt(_player: Node3D) -> String:
	if item_type == ItemType.KEY:
		return Lang.t("pickup_key") % Lang.t(item_name_key)
	return Lang.t("pickup_battery") % int(battery_amount)

func interact(player: Node3D) -> void:
	if _collected:
		return
	_collected = true

	var stream := HorrorSFX.load_audio_by_name("key_pickup" if item_type == ItemType.KEY else "battery_pickup")
	if stream == null:
		stream = HorrorSFX.create_pickup_sound()
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.volume_db = -1.0
	get_tree().current_scene.add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	if item_type == ItemType.KEY and player.has_method("collect_key"):
		player.collect_key(Lang.t(item_name_key))
	elif item_type == ItemType.BATTERY and player.has_method("add_battery"):
		player.add_battery(battery_amount)

	queue_free()