class_name HDExtraDressing
extends RefCounted

const MANIFEST_PATH: String = "res://assets/hd/manifest.json"


static func populate_slots(parent: Node3D, slots: Array[Dictionary], seed_offset: int = 0, add_collision: bool = false) -> int:
	if parent == null or not FileAccess.file_exists(MANIFEST_PATH):
		return 0
	var text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		return 0
	var glb_paths: PackedStringArray = _extract_glb_paths(parsed)
	if glb_paths.is_empty():
		return 0
	var available: Array[String] = []
	for path: String in glb_paths:
		if path.ends_with(".glb") and ResourceLoader.exists(path):
			available.append(path)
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
		_disable_collisions(model)
		spawned += 1
	return spawned


static func _extract_glb_paths(parsed: Variant) -> PackedStringArray:
	var found: Array[String] = []
	var seen: Dictionary = {}
	# The recursive helper below is used directly because Callable self-recursion is unsafe in GDScript.
	if parsed is Dictionary:
		var dict: Dictionary = parsed as Dictionary
		var assets: Variant = dict.get("assets", null)
		if assets is Dictionary:
			for key: Variant in (assets as Dictionary).keys():
				if key is String:
					var key_string: String = key as String
					if key_string.ends_with(".glb"):
						_add_glb(key_string, found, seen)
		elif assets is Array:
			_walk_assets(assets as Array, found, seen)
		else:
			_walk_assets(dict, found, seen)
	else:
		_walk_assets(parsed, found, seen)
	return PackedStringArray(found)


static func _walk_assets(value: Variant, found: Array[String], seen: Dictionary) -> void:
	_visit_extract(value, seen, found)


static func _visit_extract(value: Variant, seen: Dictionary, found: Array[String]) -> void:
	if value is String:
		var path: String = value as String
		if path.ends_with(".glb"):
			_add_glb(path, found, seen)
	elif value is Array:
		for item: Variant in (value as Array):
			_visit_extract(item, seen, found)
	elif value is Dictionary:
		var dict: Dictionary = value as Dictionary
		for key: Variant in dict.keys():
			var key_string: String = str(key)
			if key_string.ends_with(".glb"):
				_add_glb(key_string, found, seen)
			var nested: Variant = dict[key]
			if nested is Dictionary or nested is Array or nested is String:
				_visit_extract(nested, seen, found)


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


static func _choose_path(paths: Array[String], prefer: PackedStringArray, seed: int) -> String:
	if not prefer.is_empty():
		for preferred: String in prefer:
			for path: String in paths:
				if path.to_lower().contains(preferred.to_lower()):
					return path
	var index: int = abs(seed) % paths.size()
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
