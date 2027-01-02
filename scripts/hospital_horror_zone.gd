extends Area3D

@export var floor_id: String = ""
@export var room_id: String = ""
@export var zone_id: String = ""


func _ready() -> void:
	add_to_group("hospital_horror_zone")
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
