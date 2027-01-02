class_name HospitalPackLoader
extends RefCounted

const MANIFEST_PATH: String = "res://assets/hospital_pack/unified/manifest.json"
const CATALOG_PATH: String = "res://assets/hospital_pack/unified/catalog.generated.json"

var manifest: Dictionary = {}
var catalog: Dictionary = {}


func _init() -> void:
	manifest = _load_json_dictionary(MANIFEST_PATH)
	catalog = _load_json_dictionary(CATALOG_PATH)


func has_pack_assets() -> bool:
	var models: Variant = catalog.get("models", null)
	var textures: Variant = catalog.get("textures", null)
	if models is Dictionary and (models as Dictionary).size() > 0:
		return true
	if textures is Dictionary and (textures as Dictionary).size() > 0:
		return true
	return false


func get_slot(slot_id: String) -> Dictionary:
	var slots: Variant = manifest.get("asset_slots", null)
	if slots is Array:
		for item: Variant in (slots as Array):
			if item is Dictionary:
				var slot: Dictionary = item as Dictionary
				if str(slot.get("id", "")) == slot_id:
					return slot
	return {}


func list_slot_paths(slot_id: String) -> Array[String]:
	var paths: Array[String] = []
	var models: Variant = catalog.get("models", null)
	if not (models is Dictionary):
		return paths
	var model_map: Dictionary = models as Dictionary
	var entries: Variant = model_map.get(slot_id, null)
	if entries is Array:
		for entry: Variant in (entries as Array):
			var path: String = str(entry)
			if ResourceLoader.exists(path):
				paths.append(path)
	return paths


func load_first_model(slot_id: String) -> Node3D:
	for path: String in list_slot_paths(slot_id):
		if not ResourceLoader.exists(path):
			continue
		var resource: Resource = ResourceLoader.load(path)
		if resource is PackedScene:
			var scene: PackedScene = resource as PackedScene
			var instance: Node = scene.instantiate()
			var model: Node3D = instance as Node3D
			if model != null:
				return model
			instance.free()
	return null


func create_fallback_box(slot_id: String) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "Fallback_" + slot_id
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.9, 1.0, 0.9)
	mesh_instance.mesh = box
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.30, 0.32, 0.31, 1.0)
	material.roughness = 0.75
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mesh_instance.material_override = material
	return mesh_instance


func load_slot(slot_id: String) -> Node3D:
	var model: Node3D = load_first_model(slot_id)
	if model != null:
		return model
	return create_fallback_box(slot_id)


static func _load_json_dictionary(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var resource: Resource = ResourceLoader.load(path)
	if resource is JSON:
		var json_resource: JSON = resource as JSON
		var data: Variant = json_resource.data
		if data is Dictionary:
			return data as Dictionary
	return {}
