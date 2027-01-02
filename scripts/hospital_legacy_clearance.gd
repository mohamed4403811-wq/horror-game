extends Node3D

const LEGACY := AABB(Vector3(-9.0, -0.55, -28.2), Vector3(26.6, 4.35, 31.6))


func _ready() -> void:
	var parent_node := get_parent()
	if parent_node == null or parent_node.name != "Main":
		return
	_clear_overlapping_solids()
	_bridge_legacy_shaft()


func _clear_overlapping_solids() -> void:
	var bodies: Array[StaticBody3D] = []
	_gather(self, bodies)
	for body: StaticBody3D in bodies:
		if not body.has_meta("box_size"):
			continue
		var box := _world_aabb(body)
		if not box.intersects(LEGACY):
			continue
		var slab := body.is_in_group("hospital_floor_slab") or body.is_in_group("hospital_ceiling")
		_disable_body(body)
		if slab and _is_axis_aligned(body):
			_spawn_outside_legacy(body)


func _bridge_legacy_shaft() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var slab := parent_node.get_node_or_null("Corridor/FloorWest") as CSGBox3D
	if slab == null:
		return
	var center := slab.global_position
	var size := slab.size
	var rects: Array[Dictionary] = [{
		"x0": center.x - size.x * 0.5,
		"z0": center.z - size.z * 0.5,
		"x1": center.x + size.x * 0.5,
		"z1": center.z + size.z * 0.5,
	}]
	var hole := {
		"x0": WardHospitalLayout.SHAFT_X0,
		"z0": WardHospitalLayout.SHAFT_Z0,
		"x1": WardHospitalLayout.SHAFT_X1,
		"z1": WardHospitalLayout.SHAFT_Z1,
	}
	rects = _subtract(rects, hole)
	var bridge := Node3D.new()
	bridge.name = "LegacyCorridorFloor"
	add_child(bridge)
	for rect: Dictionary in rects:
		_add_collision_box(bridge, rect, center.y, size.y, false)
	var slot := {
		"x0": -1.08,
		"z0": -6.58,
		"x1": 1.08,
		"z1": -4.22,
	}
	var hole_rect: Array[Dictionary] = [{
		"x0": float(hole["x0"]),
		"z0": float(hole["z0"]),
		"x1": float(hole["x1"]),
		"z1": float(hole["z1"]),
	}]
	var ring := _subtract(hole_rect, slot)
	for rect: Dictionary in ring:
		_add_collision_box(bridge, rect, center.y, size.y, false)
	var hatch := StaticBody3D.new()
	hatch.name = "ShaftHatch"
	hatch.collision_layer = 1
	hatch.collision_mask = 1
	hatch.add_to_group("hospital_shaft_hatch")
	hatch.position = Vector3(0.0, center.y, (float(slot["z0"]) + float(slot["z1"])) * 0.5)
	var shape_node := CollisionShape3D.new()
	shape_node.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(slot["x1"]) - float(slot["x0"]), size.y, float(slot["z1"]) - float(slot["z0"]))
	shape_node.shape = shape
	hatch.add_child(shape_node)
	bridge.add_child(hatch)
	slab.use_collision = false


func _gather(node: Node, bodies: Array[StaticBody3D]) -> void:
	if node is StaticBody3D:
		bodies.append(node as StaticBody3D)
	for child: Node in node.get_children():
		_gather(child, bodies)


func _world_aabb(body: StaticBody3D) -> AABB:
	var size: Vector3 = body.get_meta("box_size")
	var xf := body.global_transform
	var half := size * 0.5
	var min_corner := Vector3(INF, INF, INF)
	var max_corner := Vector3(-INF, -INF, -INF)
	for ix in [-1, 1]:
		for iy in [-1, 1]:
			for iz in [-1, 1]:
				var point := xf * Vector3(half.x * float(ix), half.y * float(iy), half.z * float(iz))
				min_corner.x = minf(min_corner.x, point.x)
				min_corner.y = minf(min_corner.y, point.y)
				min_corner.z = minf(min_corner.z, point.z)
				max_corner.x = maxf(max_corner.x, point.x)
				max_corner.y = maxf(max_corner.y, point.y)
				max_corner.z = maxf(max_corner.z, point.z)
	return AABB(min_corner, max_corner - min_corner)


func _is_axis_aligned(body: StaticBody3D) -> bool:
	return body.global_transform.basis.is_equal_approx(Basis.IDENTITY)


func _disable_body(body: StaticBody3D) -> void:
	for child: Node in body.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null:
			shape_node.disabled = true
	var visual := body.get_node_or_null("Visual") as MeshInstance3D
	if visual != null and LEGACY.has_point(body.global_position):
		visual.visible = false


func _spawn_outside_legacy(body: StaticBody3D) -> void:
	var size: Vector3 = body.get_meta("box_size")
	var center := body.global_position
	var rects: Array[Dictionary] = [{
		"x0": center.x - size.x * 0.5,
		"z0": center.z - size.z * 0.5,
		"x1": center.x + size.x * 0.5,
		"z1": center.z + size.z * 0.5,
	}]
	var hole := {
		"x0": LEGACY.position.x,
		"z0": LEGACY.position.z,
		"x1": LEGACY.position.x + LEGACY.size.x,
		"z1": LEGACY.position.z + LEGACY.size.z,
	}
	rects = _subtract(rects, hole)
	var visual := body.get_node_or_null("Visual") as MeshInstance3D
	var mat: Material = visual.material_override if visual != null else null
	var parent_node := body.get_parent()
	if parent_node == null:
		return
	for rect: Dictionary in rects:
		var piece := _add_collision_box(parent_node, rect, center.y, size.y, true)
		if mat != null:
			var mesh_instance := piece.get_node_or_null("Visual") as MeshInstance3D
			if mesh_instance != null:
				mesh_instance.material_override = mat


func _add_collision_box(parent_node: Node, rect: Dictionary, y_center: float, y_size: float, with_mesh: bool) -> StaticBody3D:
	var x0 := float(rect["x0"])
	var z0 := float(rect["z0"])
	var x1 := float(rect["x1"])
	var z1 := float(rect["z1"])
	var body := StaticBody3D.new()
	body.name = "LegacyRemnant"
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = Vector3((x0 + x1) * 0.5, y_center, (z0 + z1) * 0.5)
	var size := Vector3(x1 - x0, y_size, z1 - z0)
	body.set_meta("box_size", size)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	if with_mesh:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Visual"
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh_instance.mesh = mesh
		body.add_child(mesh_instance)
	parent_node.add_child(body)
	return body


func _subtract(rects: Array[Dictionary], hole: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hx0 := float(hole["x0"])
	var hz0 := float(hole["z0"])
	var hx1 := float(hole["x1"])
	var hz1 := float(hole["z1"])
	for rect: Dictionary in rects:
		var x0 := float(rect["x0"])
		var z0 := float(rect["z0"])
		var x1 := float(rect["x1"])
		var z1 := float(rect["z1"])
		var ix0 := maxf(x0, hx0)
		var iz0 := maxf(z0, hz0)
		var ix1 := minf(x1, hx1)
		var iz1 := minf(z1, hz1)
		if ix0 >= ix1 or iz0 >= iz1:
			out.append(rect)
			continue
		if x0 < ix0:
			out.append({"x0": x0, "z0": z0, "x1": ix0, "z1": z1})
		if ix1 < x1:
			out.append({"x0": ix1, "z0": z0, "x1": x1, "z1": z1})
		if z0 < iz0:
			out.append({"x0": ix0, "z0": z0, "x1": ix1, "z1": iz0})
		if iz1 < z1:
			out.append({"x0": ix0, "z0": iz1, "x1": ix1, "z1": z1})
	return out
