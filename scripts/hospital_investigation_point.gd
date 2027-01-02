extends Area3D

const LangScript = preload("res://scripts/lang.gd")

@export var point_id: String = ""
@export var title_en: String = ""
@export var title_ar: String = ""


func _ready() -> void:
	add_to_group("hospital_investigation_point")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
	if get_node_or_null("HitShape") == null:
		var shape_node := CollisionShape3D.new()
		shape_node.name = "HitShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.42, 0.36, 0.28)
		shape_node.shape = shape
		add_child(shape_node)


func get_prompt(_player: Node3D) -> String:
	if LangScript.current_lang == "ar":
		return title_ar
	return title_en


func interact(player: Node3D) -> void:
	if player != null and player.has_method("show_notification"):
		player.call("show_notification", get_prompt(player), 3.6)
