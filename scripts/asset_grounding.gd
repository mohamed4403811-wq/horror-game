class_name AssetGrounding
extends RefCounted


static func ground_mesh(mesh: MeshInstance3D, surface_y: float) -> bool:
	if mesh == null or mesh.mesh == null:
		return false
	var world_y_min: float = INF
	var found: bool = false
	var local_aabb: AABB = mesh.get_aabb()
	var corners: Array[Vector3] = _local_aabb_corners(local_aabb)
	var mesh_transform: Transform3D = _world_transform_without_tree(mesh)
	for corner: Vector3 in corners:
		var world_corner: Vector3 = mesh_transform * corner
		world_y_min = minf(world_y_min, world_corner.y)
		found = true
	if not found:
		return false
	var delta: float = surface_y - world_y_min + 0.002
	var root: Node3D = mesh
	root.global_position.y += delta
	return true


static func ground_hierarchy(root: Node3D, surface_y: float) -> bool:
	if root == null:
		return false
	var result: Dictionary = _collect_world_y_min_output(root)
	if not bool(result["found"]):
		return false
	var y_min: float = float(result["y_min"])
	root.position.y += surface_y - y_min + 0.002
	return true


static func ground_hierarchy_bounds(root: Node3D, surface_y: float) -> bool:
	return ground_hierarchy(root, surface_y)


static func calculate_ground_delta(root: Node3D, surface_y: float) -> float:
	if root == null:
		return 0.0
	var result: Dictionary = _collect_world_y_min_output(root)
	if not bool(result["found"]):
		return 0.0
	var y_min: float = float(result["y_min"])
	return surface_y - y_min + 0.002


static func _collect_world_y_min(node: Node, parent_transform: Transform3D, result: Dictionary) -> void:
	var node_3d: Node3D = node as Node3D
	if node_3d == null:
		return
	var cumulative: Transform3D = parent_transform * node_3d.transform
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		var corners: Array[Vector3] = _local_aabb_corners(mesh.get_aabb())
		for corner: Vector3 in corners:
			var world_corner: Vector3 = cumulative * corner
			result["y_min"] = minf(float(result["y_min"]), world_corner.y)
			result["found"] = true
	for child: Node in node_3d.get_children():
		_collect_world_y_min(child, cumulative, result)


static func _collect_world_y_min_output(root: Node3D) -> Dictionary:
	var result: Dictionary = {"y_min": INF, "found": false}
	_collect_world_y_min(root, Transform3D.IDENTITY, result)
	return result


static func _world_transform_without_tree(node: Node3D) -> Transform3D:
	var chain: Array[Node3D] = []
	var current: Node = node
	while current is Node3D:
		var current_3d: Node3D = current as Node3D
		chain.append(current_3d)
		current = current_3d.get_parent()
	var transform: Transform3D = Transform3D.IDENTITY
	for index: int in range(chain.size() - 1, -1, -1):
		transform = transform * chain[index].transform
	return transform


static func world_y_min(root: Node3D) -> float:
	if root == null:
		return INF
	var result: Dictionary = _collect_world_y_min_output(root)
	if not bool(result["found"]):
		return INF
	return float(result["y_min"])


static func _local_aabb_corners(aabb: AABB) -> Array[Vector3]:
	var corners: Array[Vector3] = [
		Vector3(aabb.position.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.position.x + aabb.size.x, aabb.position.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.position.y + aabb.size.y, aabb.position.z),
		Vector3(aabb.position.x, aabb.position.y, aabb.position.z + aabb.size.z),
		Vector3(aabb.position.x + aabb.size.x, aabb.position.y + aabb.size.y, aabb.position.z),
		Vector3(aabb.position.x + aabb.size.x, aabb.position.y, aabb.position.z + aabb.size.z),
		Vector3(aabb.position.x, aabb.position.y + aabb.size.y, aabb.position.z + aabb.size.z),
		Vector3(aabb.position.x + aabb.size.x, aabb.position.y + aabb.size.y, aabb.position.z + aabb.size.z),
	]
	return corners
