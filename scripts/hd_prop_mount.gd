extends Node3D

const HDAssetLoader = preload("res://scripts/hd_asset_loader.gd")

@export var prop_id: String = ""
@export var target_height: float = -1.0


func _ready() -> void:
	if not prop_id.is_empty():
		HDAssetLoader.try_mount_hd_prop(self, prop_id, self, target_height)
