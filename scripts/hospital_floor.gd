extends Node3D

@export var floor_id: String = "1F"
@export var finished_floor_y: float = 0.0
@export var ceiling_height: float = 3.5


func _ready() -> void:
	add_to_group("hospital_floor")
	WardHospitalBuilder.build_floor(self, floor_id, finished_floor_y)
