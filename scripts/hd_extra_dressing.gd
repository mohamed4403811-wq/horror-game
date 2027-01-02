class_name HDExtraDressing
extends RefCounted

const MANIFEST_PATH: String = "res://assets/hd/manifest.json"


static func populate_slots(parent: Node3D, slots: Array[Dictionary], seed_offset: int = 0, add_collision: bool = false) -> int:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return 0
	var parser: JSON = JSON.new()
	var parse_result: Error = parser.parse(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parse_result != OK:
		push_error("HDExtraDressing: invalid manifest JSON: " + parser.get_error_message())
		return 0
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		push_error("HDExtraDressing: manifest root must be a Dictionary.")
		return 0
	var manifest: Dictionary = parsed as Dictionary
	var assets: Variant = manifest.get("assets", null)
	if not (assets is Dictionary or assets is Array):
		push_error("HDExtraDressing: manifest assets must be a Dictionary or Array.")
		return 0
	if parent == null:
		push_error("HDExtraDressing: parent cannot be null when an HD manifest is present.")
		return 0

	var glb_paths: Array[String] = []
	var seen: Dictionary = {}
	if assets is Dictionary:
		var asset_map: Dictionary = assets as Dictionary
		for key: Variant in asset_map.keys():
			var value: Variant = asset_map[key]
			if not (value is Dictionary or value is Array):
				push_error("HDExtraDressing: manifest asset entry must be a Dictionary or Array: " + str(key))
				return 0
			var asset_key: String = str(key)
			if asset_key.ends_with(".glb"):
				_add_glb(asset_key, glb_paths, seen)
			_visit_extract(value, seen, glb_paths, asset_key.trim_prefix("/").trim_suffix("/") + "/")
	else:
		var asset_list: Array = assets as Array
		for entry: Variant in asset_list:
			if not (entry is Dictionary or entry is Array):
				push_error("HDExtraDressing: manifest asset list entries must be Dictionaries or Arrays.")
				return 0
			_visit_extract(entry, seen, glb_paths)

	var extra_paths: Array[String] = []
	var available: Array[String] = []
	for path: String in glb_paths:
		var resource_exists: bool = ResourceLoader.exists(path)
		if not _is_extra_model_path(path):
			continue
		extra_paths.append(path)
		if not resource_exists:
			push_error("HDExtraDressing: manifest extra model does not exist: " + path)
			return 0
		available.append(path)
	if extra_paths.is_empty():
		push_error("HDExtraDressing: manifest contains no models/extra/*.glb entries.")
		return 0
	if available.is_empty():
		return 0

	var spawned: int = 0
	for index: int in slots.size():
		var slot: Dictionary = slots[index]
		var pos: Variant = slot.get("pos", null)
		if not (pos is Vector3):
			continue
		var pos3: Vector3 = pos as Vector3
		var max_height: float = clampf(float(slot.get("max_height", 1.0)), 0.1, 1.2)
		var max_footprint: float = clampf(float(slot.get("max_footprint", 1.0)), 0.1, 1.5)
		var prefer: PackedStringArray = slot.get("prefer", PackedStringArray()) as PackedStringArray
		var allow_upscale: bool = bool(slot.get("allow_upscale", true))
		var path: String = _choose_path(available, prefer, index + seed_offset)
		var scene: PackedScene = ResourceLoader.load(path) as PackedScene
		if scene == null:
			continue
		var instance: Node = scene.instantiate()
		var model: Node3D = instance as Node3D
		if model == null:
			instance.free()
			continue

		parent.add_child(model)
		model.name = "ExtraDressing_%02d" % index
		var box: AABB = _true_aabb(model)
		if box.size == Vector3.ZERO:
			model.queue_free()
			continue
		var factor: float = 1.0
		if box.size.y > 0.0001:
			factor = minf(max_height / box.size.y, max_footprint / maxf(box.size.x, box.size.z))
		if not allow_upscale:
			factor = minf(factor, 1.0)
		factor = clampf(factor, 0.05, 10.0)
		model.scale = Vector3.ONE * factor

		var grounded: AABB = _true_aabb(model)
		model.position = pos3 - Vector3(0.0, grounded.position.y, 0.0)
		var yaw: float = float(slot.get("yaw", 0.0))
		model.rotation.y = deg_to_rad(yaw)
		if not add_collision:
			_disable_collisions(model)
		spawned += 1
	return spawned


static func _visit_extract(value: Variant, seen: Dictionary, found: Array[String], prefix: String = "") -> void:
	if value is String:
		var path: String = value as String
		if path.ends_with(".glb"):
			_add_glb(path, found, seen)
	elif value is Array:
		for item: Variant in (value as Array):
			_visit_extract(item, seen, found, prefix)
	elif value is Dictionary:
		var dict: Dictionary = value as Dictionary
		for key: Variant in dict.keys():
			var key_string: String = str(key)
			if key_string.ends_with(".glb"):
				_add_glb(prefix + key_string, found, seen)
			var nested: Variant = dict[key]
			if nested is Dictionary or nested is Array:
				_visit_extract(nested, seen, found, prefix + key_string.trim_prefix("/").trim_suffix("/") + "/")


static func _add_glb(path: String, found: Array[String], seen: Dictionary) -> void:
	var normalized: String = path
	if not normalized.begins_with("res://"):
		normalized = normalized.lstrip("/")
		if normalized.begins_with("assets/hd/"):
			normalized = "res://" + normalized
		elif normalized.begins_with("assets/"):
			normalized = "res://" + normalized
		else:
			normalized = "res://assets/hd/" + normalized
	elif normalized.begins_with("res://assets/hd/"):
		pass
	elif normalized.begins_with("res://assets/"):
		normalized = "res://assets/hd/" + normalized.trim_prefix("res://assets/")
	if seen.has(normalized):
		return
	seen[normalized] = true
	found.append(normalized)


static func _is_extra_model_path(path: String) -> bool:
	return path.begins_with("res://assets/hd/models/extra/") and path.ends_with(".glb")


static func _choose_path(paths: Array[String], prefer: PackedStringArray, choice_seed: int) -> String:
	if not prefer.is_empty():
		for preferred: String in prefer:
			for path: String in paths:
				if path.to_lower().contains(preferred.to_lower()):
					return path
	var index: int = abs(choice_seed) % paths.size()
	return paths[index]


static func _true_aabb(model: Node3D) -> AABB:
	var boxes: Array[AABB] = []
	_collect_mesh_bounds(model, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		return AABB()
	var bounds: AABB = boxes[0]
	for index: int in range(1, boxes.size()):
		bounds = bounds.merge(boxes[index])
	return bounds


static func _collect_mesh_bounds(node: Node, parent_xform: Transform3D, boxes: Array[AABB]) -> void:
	var xform: Transform3D = parent_xform
	var spatial: Node3D = node as Node3D
	if spatial != null:
		xform = parent_xform * spatial.transform
	var mesh_node: MeshInstance3D = node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		boxes.append(xform * mesh_node.get_aabb())
	for child: Node in node.get_children():
		_collect_mesh_bounds(child, xform, boxes)


static func _disable_collisions(node: Node) -> void:
	var collision: CollisionObject3D = node as CollisionObject3D
	if collision != null:
		collision.collision_layer = 0
		collision.collision_mask = 0
	var rigid: RigidBody3D = node as RigidBody3D
	if rigid != null:
		rigid.freeze = true
		rigid.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	var shape: CollisionShape3D = node as CollisionShape3D
	if shape != null:
		shape.disabled = true
	for child: Node in node.get_children():
		_disable_collisions(child)
