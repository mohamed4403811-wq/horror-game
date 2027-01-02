extends SceneTree

const MANIFEST_PATH: String = "res://assets/hospital_pack/unified/manifest.json"
const SCARE_PATH: String = "res://assets/scares/scare_manifest.json"
const CATALOG_PATH: String = "res://assets/hospital_pack/unified/catalog.generated.json"

var _approved_slots: PackedStringArray = PackedStringArray([
	"ARCH_WALL_STRAIGHT", "ARCH_WALL_CORNER", "ARCH_FLOOR_TILE", "ARCH_CEILING",
	"ARCH_DOOR_MEDICAL", "ARCH_DOOR_FIRE", "ARCH_GLASS_PANEL", "ARCH_ELEVATOR",
	"FURN_RECEPTION_DESK", "FURN_SECURITY_DESK", "MED_EXAM_BED",
	"MED_PHARMACY_SHELF", "MED_PATIENT_BED", "MED_NURSE_STATION", "MED_LOCKER",
	"MED_DOCTOR_DESK", "MED_XRAY_MACHINE", "MED_OPERATION_TABLE",
	"MED_SURGICAL_LIGHT", "MED_ISOLATION_PANEL", "B1_GENERATOR", "B1_PIPES",
	"B1_MORGUE_STORAGE", "B1_METAL_GATE", "B1_CONTROL_PANEL",
])


func _initialize() -> void:
	var manifest: Dictionary = _load_json(MANIFEST_PATH)
	if manifest.is_empty():
		_finish(false)
		return
	var slots: Variant = manifest.get("asset_slots", null)
	if not (slots is Array) or (slots as Array).size() != 25:
		_finish(false)
		return
	var found_slots: Dictionary = {}
	for entry: Variant in (slots as Array):
		if entry is Dictionary:
			var slot: Dictionary = entry as Dictionary
			var slot_id: String = str(slot.get("id", ""))
			found_slots[slot_id] = true
	for slot_id: String in _approved_slots:
		if not found_slots.has(slot_id):
			_finish(false)
			return
	if float(manifest.get("reference_door_height_m", 0.0)) != 2.2:
		_finish(false)
		return
	var pbr: Variant = manifest.get("pbr_tile_defaults", null)
	if not (pbr is Dictionary):
		_finish(false)
		return
	var pbr_data: Dictionary = pbr as Dictionary
	if float(pbr_data.get("width_m", 0.0)) != 0.6 or float(pbr_data.get("length_m", 0.0)) != 0.6 or float(pbr_data.get("roughness", 0.0)) != 0.75:
		_finish(false)
		return

	var scare: Dictionary = _load_json(SCARE_PATH)
	var scare_entries: Variant = scare.get("scares", null)
	if not (scare_entries is Array) or (scare_entries as Array).size() != 12:
		_finish(false)
		return
	var seen_scare_ids: Dictionary = {}
	for entry: Variant in (scare_entries as Array):
		if not (entry is Dictionary):
			_finish(false)
			return
		var scare_entry: Dictionary = entry as Dictionary
		var scare_id: String = str(scare_entry.get("id", ""))
		if scare_id.is_empty() or seen_scare_ids.has(scare_id):
			_finish(false)
			return
		seen_scare_ids[scare_id] = true
		if str(scare_entry.get("audio_path", "")).is_empty():
			_finish(false)
			return

	var root: Node3D = Node3D.new()
	root.name = "GroundingVerifier"
	root_add(root)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "RotatedScaledMesh"
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	mesh.mesh = box
	mesh.position = Vector3(2.0, 3.0, -4.0)
	mesh.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(31.0), deg_to_rad(27.0))
	mesh.scale = Vector3(1.4, 0.6, 1.1)
	root.add_child(mesh)
	if not AssetGrounding.ground_hierarchy(root, -1.0):
		root.queue_free()
		_finish(false)
		return
	var y_min: float = AssetGrounding.world_y_min(root)
	if absf(y_min - -0.998) > 0.02:
		root.queue_free()
		_finish(false)
		return
	root.queue_free()

	var loader: HospitalPackLoader = HospitalPackLoader.new()
	if not loader.manifest.is_empty() and loader.get_slot("ARCH_WALL_STRAIGHT").is_empty():
		_finish(false)
		return
	var fallback: MeshInstance3D = loader.create_fallback_box("ARCH_WALL_STRAIGHT")
	if fallback == null or fallback.mesh == null:
		_finish(false)
		return
	fallback.queue_free()

	_finish(true)


static func _load_json(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	var resource: Resource = ResourceLoader.load(path)
	if resource is JSON:
		var json_resource: JSON = resource as JSON
		var data: Variant = json_resource.data
		if data is Dictionary:
			return data as Dictionary
	return {}


func root_add(node: Node) -> void:
	root.add_child(node)


func _finish(success: bool) -> void:
	if success:
		print("PHASE16A_OK")
		quit(0)
	else:
		push_error("PHASE16A_FAIL")
		quit(1)
