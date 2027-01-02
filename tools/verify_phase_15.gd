extends SceneTree
## Headless Phase 15 hospital vertical-architecture checks.

const FLOOR_SCENES: Array[Dictionary] = [
	{"path": "res://scenes/hospital/floor_b1.tscn", "id": "B1", "y": -4.2},
	{"path": "res://scenes/hospital/floor_1f.tscn", "id": "1F", "y": 0.0},
	{"path": "res://scenes/hospital/floor_2f.tscn", "id": "2F", "y": 4.2},
	{"path": "res://scenes/hospital/floor_3f.tscn", "id": "3F", "y": 8.4},
]
const CORE_SCENE := "res://scenes/hospital/vertical_core.tscn"
const MAIN_SCENE := "res://scenes/main.tscn"
const STOP_Y: PackedFloat32Array = [-4.2, 0.0, 4.2, 8.4]

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var orphan_baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var holder := Node3D.new()
	holder.name = "HospitalRig"
	root.add_child(holder)
	for spec: Dictionary in FLOOR_SCENES:
		var packed := load(str(spec["path"])) as PackedScene
		if packed == null:
			_fail("missing floor scene %s" % str(spec["path"]))
			continue
		holder.add_child(packed.instantiate())
	var core_packed := load(CORE_SCENE) as PackedScene
	if core_packed == null:
		_fail("missing vertical core")
	else:
		holder.add_child(core_packed.instantiate())
	for _frame in 4:
		await physics_frame
	if _failures.is_empty():
		_check_floors(holder)
		_check_corridors(holder)
		_check_shaft(holder)
		_check_navigation(holder)
		_check_hides(holder)
		_check_materials(holder)
		_check_steps_have_no_collision(holder)
		await _check_stairs(holder)
		await _check_elevator(holder)
	holder.free()
	await _check_main_scene()
	_check_tracked_uids()
	for _frame in 3:
		await process_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > orphan_baseline:
		_fail("ObjectDB orphan nodes %d > baseline %d" % [orphans, orphan_baseline])
	if _failures.is_empty():
		print("PHASE15_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		print("PHASE15_FAIL: ", failure)
	quit(1)


func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL: ", message)


func _check_floors(holder: Node) -> void:
	var seen: Dictionary = {}
	for floor_node: Node in holder.get_children():
		if not floor_node.is_in_group("hospital_floor"):
			continue
		var floor_id := str(floor_node.get("floor_id"))
		var finished := float(floor_node.get("finished_floor_y"))
		var ceiling := float(floor_node.get("ceiling_height"))
		seen[floor_id] = finished
		if not is_equal_approx(ceiling, 3.5):
			_fail("%s ceiling height %s" % [floor_id, ceiling])
		var expected := -999.0
		for spec: Dictionary in FLOOR_SCENES:
			if str(spec["id"]) == floor_id:
				expected = float(spec["y"])
		if not is_equal_approx(expected, finished):
			_fail("%s finished floor %s != %s" % [floor_id, finished, expected])
		var space := (holder as Node3D).get_world_3d().direct_space_state
		var hit_y := _ray_y(space, Vector3(0.0, finished + 0.4, 0.0), Vector3(0.0, finished + 4.2, 0.0))
		if absf(hit_y - (finished + 3.5)) > 0.08:
			_fail("%s clear ceiling ray hit %s" % [floor_id, hit_y])
	for spec: Dictionary in FLOOR_SCENES:
		if not seen.has(str(spec["id"])):
			_fail("floor %s was not instanced" % str(spec["id"]))


func _check_corridors(holder: Node) -> void:
	var probes := holder.get_tree().get_nodes_in_group("hospital_corridor_probe")
	if probes.size() < 8:
		_fail("expected corridor probes on 4 floors, got %d" % probes.size())
	for probe: Node in probes:
		if not probe.has_meta("box_size"):
			_fail("corridor probe missing size")
			continue
		var probe_size: Vector3 = probe.get_meta("box_size")
		if str(probe.name) == "MainEWCorridor" and probe_size.z < 4.0:
			_fail("E-W corridor probe is narrower than 4m")
		if str(probe.name) == "MainNSCorridor" and probe_size.x < 4.0:
			_fail("N-S corridor probe is narrower than 4m")
	var bands: Array[AABB] = [
		AABB(Vector3(-30.0, 0.0, -2.0), Vector3(60.0, 0.0, 4.0)),
		AABB(Vector3(-2.0, 0.0, -24.0), Vector3(4.0, 0.0, 15.5)),
		AABB(Vector3(-2.0, 0.0, -3.5), Vector3(4.0, 0.0, 27.5)),
	]
	for body: Node in holder.get_tree().get_nodes_in_group("hospital_solid"):
		var solid := body as StaticBody3D
		if solid == null or not solid.has_meta("box_size"):
			continue
		var box := _aabb_of(solid)
		for spec: Dictionary in FLOOR_SCENES:
			var finished := float(spec["y"])
			if box.position.y > finished + 2.4 or box.position.y + box.size.y < finished + 0.45:
				continue
			for band: AABB in bands:
				if _xz_overlap(box, band) > 0.03:
					_fail("corridor blocked on %s by %s at %s" % [str(spec["id"]), solid.name, solid.global_position])
					return


func _check_shaft(holder: Node) -> void:
	var markers := holder.get_tree().get_nodes_in_group("hospital_shaft_marker")
	if markers.size() != 4:
		_fail("elevator shaft markers %d != 4" % markers.size())
		return
	var anchor := (markers[0] as Node3D).global_position
	for marker: Node in markers:
		var point := (marker as Node3D).global_position
		if absf(point.x - anchor.x) > 0.01 or absf(point.z - anchor.z) > 0.01:
			_fail("shaft markers are not vertically aligned")
		if absf(point.x) > 0.01 or absf(point.z + 6.0) > 0.01:
			_fail("shaft marker drifted to %s" % point)
	var space := (holder as Node3D).get_world_3d().direct_space_state
	for spec: Dictionary in FLOOR_SCENES:
		var finished := float(spec["y"])
		if not _sphere_clear(space, Vector3(0.0, finished + 1.15, 0.0), 0.55):
			_fail("crossroads (0,0) blocked on %s" % str(spec["id"]))


func _check_navigation(holder: Node) -> void:
	var regions := holder.get_tree().get_nodes_in_group("hospital_navigation")
	if regions.size() != 4:
		_fail("NavigationRegions %d != 4" % regions.size())
		return
	var covered: Dictionary = {}
	for region_node: Node in regions:
		var region := region_node as NavigationRegion3D
		if region == null or region.navigation_mesh == null:
			_fail("NavigationRegion missing mesh")
			continue
		var mesh := region.navigation_mesh
		if mesh.get_polygon_count() < 200:
			_fail("navmesh too small: %d" % mesh.get_polygon_count())
		var floor_root := region.get_parent()
		var finished := float(floor_root.get("finished_floor_y")) if floor_root != null else 0.0
		covered[finished] = true
		var origin_clear := false
		for vertex: Vector3 in mesh.vertices:
			if absf(vertex.x) <= 0.55 and absf(vertex.z) <= 0.55 and absf(vertex.y - (finished + 0.05)) < 0.2:
				origin_clear = true
				break
		if not origin_clear:
			_fail("navmesh misses open crossroads at y %s" % finished)
	for spec: Dictionary in FLOOR_SCENES:
		if not covered.has(float(spec["y"])):
			_fail("no navmesh for %s" % str(spec["id"]))


func _check_hides(holder: Node) -> void:
	var hides := holder.get_tree().get_nodes_in_group("hospital_hide_spot")
	if hides.is_empty():
		_fail("no hide spots")
		return
	var space := (holder as Node3D).get_world_3d().direct_space_state
	var floors_with_hide: Dictionary = {}
	for hide: Node in hides:
		var room_tag := str(hide.get_meta("room_tag", ""))
		var finished := float(hide.get_meta("floor_y", 999.0))
		if room_tag == "generator":
			_fail("hide spot placed in generator room")
		floors_with_hide[finished] = true
		var entry := hide.get_node_or_null("EntryMarker") as Node3D
		var exit_marker := hide.get_node_or_null("ExitMarker") as Node3D
		if entry == null or exit_marker == null:
			_fail("hide %s missing entry/exit" % hide.name)
			continue
		var span := entry.global_position.distance_to(exit_marker.global_position)
		if span < 0.45 or span > 6.0:
			_fail("hide %s entry/exit span %s" % [hide.name, span])
		for marker: Node3D in [entry, exit_marker]:
			if not _sphere_clear(space, marker.global_position, 0.25):
				_fail("hide %s marker blocked at %s" % [hide.name, marker.global_position])
			if is_equal_approx(finished, -4.2) and _in_generator(marker.global_position):
				_fail("B1 hide marker falls inside the generator room")
	for spec: Dictionary in FLOOR_SCENES:
		if not floors_with_hide.has(float(spec["y"])):
			_fail("no hide spot on %s" % str(spec["id"]))


func _check_materials(holder: Node) -> void:
	for mesh_node: Node in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		var material := mesh_instance.material_override as StandardMaterial3D
		if material == null:
			continue
		var color := material.albedo_color
		if color.g > color.r + 0.12 and color.g > color.b + 0.12:
			_fail("non-neutral material on %s %s" % [mesh_instance.name, color])
			return


func _check_steps_have_no_collision(holder: Node) -> void:
	var visuals := 0
	for mesh_node: Node in holder.find_children("Visual_*", "MeshInstance3D", true, false):
		visuals += 1
		if mesh_node.get_parent() is CollisionObject3D:
			_fail("visual stair piece has collision: %s" % mesh_node.name)
			return
	if visuals < 100:
		_fail("visual stair steps missing (%d)" % visuals)


func _check_stairs(holder: Node) -> void:
	var grouped: Dictionary = {}
	for marker: Node in holder.get_tree().get_nodes_in_group("hospital_stair_sample"):
		var stair_id := str(marker.get_meta("stair_id", ""))
		if not grouped.has(stair_id):
			grouped[stair_id] = []
		(grouped[stair_id] as Array).append(marker)
	for stair_id: String in ["main", "emergency"]:
		if not grouped.has(stair_id):
			_fail("missing %s stair samples" % stair_id)
			continue
		var samples: Array = grouped[stair_id]
		samples.sort_custom(func(left: Node, right: Node) -> bool:
			return int(left.get_meta("order", 0)) < int(right.get_meta("order", 0))
		)
		var space := (holder as Node3D).get_world_3d().direct_space_state
		var previous := Vector3.INF
		for sample: Node in samples:
			var point := (sample as Node3D).global_position
			var hit_y := _ray_y(space, point + Vector3(0.0, 0.4, 0.0), point + Vector3(0.0, -0.55, 0.0))
			if absf(hit_y - point.y) > 0.14:
				_fail("%s stair sample missed surface at %s hit %s" % [stair_id, point, hit_y])
				return
			if previous != Vector3.INF:
				var horiz := Vector2(point.x - previous.x, point.z - previous.z).length()
				var vert := absf(point.y - previous.y)
				if horiz > 0.72 or vert > 0.45:
					_fail("%s stair gap horiz %s vert %s at %s" % [stair_id, horiz, vert, point])
					return
			previous = point
		var first := (samples[0] as Node3D).global_position.y
		var last := (samples[samples.size() - 1] as Node3D).global_position.y
		if absf(first + 4.2) > 0.05 or absf(last - 8.4) > 0.05:
			_fail("%s stair does not connect B1 to 3F (%s -> %s)" % [stair_id, first, last])
	await process_frame


func _check_elevator(holder: Node) -> void:
	var elev := holder.get_tree().get_first_node_in_group("hospital_elevator")
	if elev == null or not elev.has_method("request_stop"):
		_fail("elevator cab missing")
		return
	var heights: PackedFloat32Array = elev.call("get_stop_heights")
	if heights.size() != 4:
		_fail("elevator stops %d" % heights.size())
		return
	for index in 4:
		if not is_equal_approx(float(heights[index]), float(STOP_Y[index])):
			_fail("elevator stop %d is %s" % [index, heights[index]])
	var counts: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0}
	for button: Node in holder.get_tree().get_nodes_in_group("hospital_elevator_call"):
		var stop_index := int(button.get("stop_index"))
		if counts.has(stop_index):
			counts[stop_index] = int(counts[stop_index]) + 1
		if button.get_node_or_null("HitShape") == null:
			_fail("elevator button has no interaction shape")
	for index in 4:
		if int(counts[index]) < 2:
			_fail("stop %d is missing a call or cab button" % index)
	elev.set("travel_speed", 72.0)
	for index in 4:
		elev.call("request_stop", index)
		for _frame in 25:
			await physics_frame
		if absf(elev.global_position.y - float(STOP_Y[index])) > 0.08:
			_fail("elevator did not reach %s (y=%s)" % [STOP_Y[index], elev.global_position.y])
			return
	var ramp_count := holder.get_tree().get_nodes_in_group("hospital_stair_ramp").size()
	if ramp_count < 24:
		_fail("sloped ramp colliders missing (%d)" % ramp_count)


func _check_main_scene() -> void:
	var packed := load(MAIN_SCENE) as PackedScene
	if packed == null:
		_fail("main scene failed to load")
		return
	var main := packed.instantiate()
	root.add_child(main)
	for _frame in 3:
		await physics_frame
	var floor_west := main.get_node_or_null("Corridor/FloorWest") as CSGBox3D
	if floor_west == null:
		_fail("legacy FloorWest is no longer a CSGBox3D")
	elif main.get_node_or_null("HospitalArchitecture") == null:
		_fail("HospitalArchitecture was not mounted in Main")
	var monster := main.get_node_or_null("Monster")
	if monster != null and bool(monster.get("monster_enabled")):
		_fail("monster_enabled was turned on")
	if main.get_node_or_null("Player") == null:
		_fail("player missing from main")
	_stop_audio(main)
	main.free()
	await process_frame


func _check_tracked_uids() -> void:
	var output: Array = []
	var code := OS.execute("git", PackedStringArray(["ls-files", "*.uid"]), output, true)
	if code != 0:
		_fail("git ls-files *.uid failed")
		return
	var tracked := ""
	for line: Variant in output:
		tracked += str(line)
	if not tracked.strip_edges().is_empty():
		_fail("tracked uid files: %s" % tracked.strip_edges())


func _ray_y(space: PhysicsDirectSpaceState3D, from_point: Vector3, to_point: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from_point, to_point)
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return 9999.0
	return float((hit["position"] as Vector3).y)


func _sphere_clear(space: PhysicsDirectSpaceState3D, point: Vector3, radius: float) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, point)
	query.collision_mask = 1
	return space.intersect_shape(query, 1).is_empty()


func _aabb_of(body: StaticBody3D) -> AABB:
	var box_size: Vector3 = body.get_meta("box_size")
	var xf := body.global_transform
	var half := box_size * 0.5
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


func _xz_overlap(box: AABB, band: AABB) -> float:
	var x0 := maxf(box.position.x, band.position.x)
	var x1 := minf(box.position.x + box.size.x, band.position.x + band.size.x)
	var z0 := maxf(box.position.z, band.position.z)
	var z1 := minf(box.position.z + box.size.z, band.position.z + band.size.z)
	return minf(x1 - x0, z1 - z0)


func _in_generator(point: Vector3) -> bool:
	return point.x >= 13.0 and point.x <= 29.0 and point.z >= -22.0 and point.z <= -6.0


func _stop_audio(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		var player_3d := node as AudioStreamPlayer3D
		player_3d.stop()
		player_3d.stream = null
	elif node is AudioStreamPlayer:
		var player := node as AudioStreamPlayer
		player.stop()
		player.stream = null
	for child: Node in node.get_children():
		_stop_audio(child)
