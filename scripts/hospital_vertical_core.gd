extends Node3D


func _ready() -> void:
	add_to_group("hospital_vertical_core")
	WardHospitalBuilder.build_vertical_core(self)
