extends Area3D

const HorrorSFX = preload("res://scripts/horror_sfx.gd")
const Lang = preload("res://scripts/lang.gd")

@export var title_key: String = "note1_title"
@export var body_key: String = "note1_body"

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitorable = true
	monitoring = false

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.55, 0.35, 0.55)
	col.shape = box
	add_child(col)

	var paper_mat := StandardMaterial3D.new()
	paper_mat.albedo_color = Color(0.88, 0.84, 0.72, 1.0)
	paper_mat.roughness = 0.85
	paper_mat.emission_enabled = true
	paper_mat.emission = Color(0.45, 0.42, 0.32, 1.0)
	paper_mat.emission_energy_multiplier = 0.38

	var sheet := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.32, 0.015, 0.42)
	sheet.mesh = sm
	sheet.material_override = paper_mat
	add_child(sheet)

func get_prompt(_player: Node3D) -> String:
	return Lang.t("read_note") % Lang.t(title_key)

func interact(player: Node3D) -> void:
	var stream := HorrorSFX.load_audio_by_name("paper")
	if stream == null:
		stream = HorrorSFX.create_paper_sound()
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	get_tree().current_scene.add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()

	if player.has_method("open_note"):
		player.open_note(Lang.t(title_key), Lang.t(body_key))