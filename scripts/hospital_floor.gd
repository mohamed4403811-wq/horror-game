extends Node3D

@export var floor_id: String = "1F"
@export var finished_floor_y: float = 0.0
@export var ceiling_height: float = 3.5

const _CELL := 0.5
const _X0 := -32.0
const _Z0 := -26.0
const _X_COUNT := 128
const _Z_COUNT := 104


func _ready() -> void:
	add_to_group("hospital_floor")
	WardHospitalBuilder.build_floor(self, floor_id, finished_floor_y)
	_build_navigation()


func _build_navigation() -> void:
	var solids: Array[AABB] = []
	var voids: Array[AABB] = []
	_collect_volumes(self, solids, voids)
	var region := NavigationRegion3D.new()
	region.name = "FloorNavigation"
	region.add_to_group("hospital_navigation")
	add_child(region)
	var blocked := PackedByteArray()
	blocked.resize(_X_COUNT * _Z_COUNT)
	blocked.fill(0)
	for void_box: AABB in voids:
		_paint(blocked, void_box, 0.0)
	for box: AABB in solids:
		if _chest_hits(box):
			_paint(blocked, box, 0.18)
	var navmesh := NavigationMesh.new()
	navmesh.agent_height = 1.7
	navmesh.agent_radius = 0.2
	navmesh.cell_size = _CELL
	navmesh.cell_height = 0.25
	var vertices := PackedVector3Array()
	var polygons: Array[PackedInt32Array] = []
	var walk_y := finished_floor_y + 0.05
	for ix in _X_COUNT:
		var x_cursor := _X0 + float(ix) * _CELL
		for iz in _Z_COUNT:
			if blocked[ix * _Z_COUNT + iz] != 0:
				continue
			var z_cursor := _Z0 + float(iz) * _CELL
			var base := vertices.size()
			vertices.append(Vector3(x_cursor, walk_y, z_cursor))
			vertices.append(Vector3(x_cursor, walk_y, z_cursor + _CELL))
			vertices.append(Vector3(x_cursor + _CELL, walk_y, z_cursor + _CELL))
			vertices.append(Vector3(x_cursor + _CELL, walk_y, z_cursor))
			polygons.append(PackedInt32Array([base, base + 1, base + 2, base + 3]))
	navmesh.vertices = vertices
	for poly: PackedInt32Array in polygons:
		navmesh.add_polygon(poly)
	region.navigation_mesh = navmesh


func _paint(blocked: PackedByteArray, box: AABB, inflate: float) -> void:
	var min_x := box.position.x - inflate
	var max_x := box.position.x + box.size.x + inflate
	var min_z := box.position.z - inflate
	var max_z := box.position.z + box.size.z + inflate
	var ix0 := clampi(int(floorf((min_x - _X0) / _CELL)), 0, _X_COUNT - 1)
	var ix1 := clampi(int(floorf((max_x - _X0 - 0.001) / _CELL)), 0, _X_COUNT - 1)
	var iz0 := clampi(int(floorf((min_z - _Z0) / _CELL)), 0, _Z_COUNT - 1)
	var iz1 := clampi(int(floorf((max_z - _Z0 - 0.001) / _CELL)), 0, _Z_COUNT - 1)
	for ix in range(ix0, ix1 + 1):
		var cx := _X0 + float(ix) * _CELL + _CELL * 0.5
		if cx < min_x or cx > max_x:
			continue
		for iz in range(iz0, iz1 + 1):
			var cz := _Z0 + float(iz) * _CELL + _CELL * 0.5
			if cz < min_z or cz > max_z:
				continue
			blocked[ix * _Z_COUNT + iz] = 1


func _collect_volumes(node: Node, solids: Array[AABB], voids: Array[AABB]) -> void:
	if node is Node3D and node.has_meta("box_size"):
		var spatial := node as Node3D
		var size: Vector3 = spatial.get_meta("box_size")
		var box := AABB(spatial.global_position - size * 0.5, size)
		if node is Area3D and node.is_in_group("hospital_void"):
			voids.append(box)
		elif node is StaticBody3D:
			solids.append(box)
	for child: Node in node.get_children():
		_collect_volumes(child, solids, voids)


func _chest_hits(box: AABB) -> bool:
	var y0 := box.position.y
	var y1 := y0 + box.size.y
	return y1 >= finished_floor_y + 0.45 and y0 <= finished_floor_y + 2.4
