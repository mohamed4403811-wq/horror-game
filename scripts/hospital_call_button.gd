extends Area3D

const LangScript = preload("res://scripts/lang.gd")

@export var stop_index: int = 0
@export var stop_caption: String = ""


func _ready() -> void:
	add_to_group("hospital_elevator_call")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
	if get_node_or_null("HitShape") == null:
		var shape_node := CollisionShape3D.new()
		shape_node.name = "HitShape"
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.28, 0.42, 0.14)
		shape_node.shape = shape
		add_child(shape_node)


func get_prompt(_player: Node3D) -> String:
	if LangScript.current_lang == "ar":
		return "المصعد: " + stop_caption
	return "Elevator: " + stop_caption


func interact(_player: Node3D) -> void:
	var elev := get_tree().get_first_node_in_group("hospital_elevator")
	if elev != null and elev.has_method("request_stop"):
		elev.call("request_stop", stop_index)
