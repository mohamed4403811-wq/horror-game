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
		_check_lobby(holder)
		_check_no_pursuit(holder)
		_check_story_hooks(holder)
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
		if absf(point.x - 7.0) > 0.01 or absf(point.z + 6.0) > 0.01:
			_fail("shaft marker drifted to %s" % point)
	var space := (holder as Node3D).get_world_3d().direct_space_state
	for spec: Dictionary in FLOOR_SCENES:
		var finished := float(spec["y"])
		if not _sphere_clear(space, Vector3(0.0, finished + 1.15, 0.0), 0.55):
			_fail("crossroads (0,0) blocked on %s" % str(spec["id"]))


func _check_lobby(holder: Node) -> void:
	var lobbies := holder.get_tree().get_nodes_in_group("hospital_elevator_lobby")
	if lobbies.size() != 4:
		_fail("elevator lobbies %d != 4" % lobbies.size())
		return
	var space := (holder as Node3D).get_world_3d().direct_space_state
	for lobby: Node in lobbies:
		var area := lobby as Area3D
		if area == null or not area.has_meta("box_size"):
			_fail("lobby probe missing")
			continue
		var probe_size: Vector3 = area.get_meta("box_size")
		var point := area.global_position
		if absf(point.x - 7.0) > 0.05 or absf(point.z + 3.05) > 0.05:
			_fail("lobby drifted to %s" % point)
		if probe_size.x < 5.9 or probe_size.z < 1.8:
			_fail("lobby size %s" % probe_size)
		var finished := point.y - 1.2
		if not _sphere_clear(space, Vector3(7.0, finished + 1.15, -3.05), 0.35):
			_fail("elevator lobby blocked at y %s" % finished)


func _check_no_pursuit(holder: Node) -> void:
	if not holder.get_tree().get_nodes_in_group("monster").is_empty():
		_fail("monster group still present")
	if not holder.get_tree().get_nodes_in_group("hospital_hide_spot").is_empty():
		_fail("hide spots still present")
	if not holder.get_tree().get_nodes_in_group("hospital_navigation").is_empty():
		_fail("enemy navigation still present")
	if holder.find_child("*", true, false) != null and not holder.find_children("*", "NavigationRegion3D", true, false).is_empty():
		_fail("NavigationRegion3D still present")
	if not holder.find_children("*", "NavigationAgent3D", true, false).is_empty():
		_fail("NavigationAgent3D still present")
	if ResourceLoader.exists("res://scripts/monster.gd") or ResourceLoader.exists("res://scenes/monster.tscn"):
		_fail("monster scene or script still exists")
	var player_src := FileAccess.get_file_as_string("res://scripts/player.gd")
	if player_src.contains("toggle_hide_in_locker") or player_src.contains("die_by_monster") or player_src.contains("func _update_monster_proximity"):
		_fail("player still contains hide or chase logic")


func _check_story_hooks(holder: Node) -> void:
	var zones_by_floor: Dictionary = {}
	for zone: Node in holder.get_tree().get_nodes_in_group("hospital_horror_zone"):
		var floor_id := str(zone.get("floor_id"))
		var room_id := str(zone.get("room_id"))
		var zone_id := str(zone.get("zone_id"))
		if floor_id.is_empty() or room_id.is_empty() or zone_id.is_empty():
			_fail("HorrorZone missing ids on %s" % zone.name)
			continue
		zones_by_floor[floor_id] = int(zones_by_floor.get(floor_id, 0)) + 1
	for spec: Dictionary in FLOOR_SCENES:
		if int(zones_by_floor.get(str(spec["id"]), 0)) < 5:
			_fail("HorrorZone coverage short on %s" % str(spec["id"]))
	var expected_points: PackedStringArray = [
		"INV_1F_FILES", "INV_1F_CCTV",
		"INV_B1_GENERATOR", "INV_B1_TRACKS", "INV_B1_PIPES",
		"INV_2F_CURTAINS", "INV_2F_BELL", "INV_2F_CHART",
		"INV_3F_LIGHTBOX", "INV_3F_SURGICAL", "INV_3F_FROST",
	]
	var found_points: Dictionary = {}
	for point: Node in holder.get_tree().get_nodes_in_group("hospital_investigation_point"):
		found_points[str(point.get("point_id"))] = true
		if point.get_node_or_null("HitShape") == null:
			_fail("investigation point %s has no interaction shape" % point.name)
	for point_id: String in expected_points:
		if not found_points.has(point_id):
			_fail("missing investigation point %s" % point_id)
	var basement_packed := load("res://scenes/basement_s09.tscn") as PackedScene
	if basement_packed == null:
		_fail("basement scene missing")
	else:
		var basement := basement_packed.instantiate()
		holder.add_child(basement)
		var tape := basement.find_child("TapeRecorder", true, false)
		if tape == null or str(tape.get("point_id")) != "INV_S09_TAPE":
			_fail("S-09 tape recorder missing")
		basement.free()
	var expected_scares: Array[Dictionary] = [
		{"id": "SC_1F_01", "trigger": Vector3(2, 1.1, 12), "source": Vector3(-7, 1.6, 15)},
		{"id": "SC_1F_02", "trigger": Vector3(-20, 1.1, 10), "source": Vector3(-26, 2.1, 17)},
		{"id": "SC_1F_03", "trigger": Vector3(-20, 1.1, -8), "source": Vector3(-26, 1.5, -18)},
		{"id": "SC_B1_01", "trigger": Vector3(18, -3.1, -9), "source": Vector3(27, -2.0, -18)},
		{"id": "SC_B1_02", "trigger": Vector3(-17, -3.1, 8), "source": Vector3(-26, -2.6, 12)},
		{"id": "SC_S09_01", "trigger": Vector3(-20, -3.1, 17), "source": Vector3(-26, -2.8, 20)},
		{"id": "SC_2F_01", "trigger": Vector3(18, 5.3, -8), "source": Vector3(27, 6.0, -17)},
		{"id": "SC_2F_02", "trigger": Vector3(6, 5.3, -12), "source": Vector3(9, 5.5, -16)},
		{"id": "SC_2F_03", "trigger": Vector3(-18, 5.3, 8), "source": Vector3(-26, 6.0, 18)},
		{"id": "SC_3F_01", "trigger": Vector3(-18, 9.5, -8), "source": Vector3(-26, 10.0, -17)},
		{"id": "SC_3F_02", "trigger": Vector3(18, 9.5, -8), "source": Vector3(27, 10.0, -17)},
		{"id": "SC_3F_03", "trigger": Vector3(18, 9.5, 9), "source": Vector3(27, 10.0, 18)},
	]
	var anchor_count := 0
	for scare: Dictionary in expected_scares:
		var scare_id := str(scare["id"])
		for suffix: String in ["Trigger", "Source", "Visual"]:
			var node_name := "%s_%s" % [scare_id, suffix]
			var marker := holder.find_child(node_name, true, false) as Marker3D
			if marker == null:
				_fail("missing scare anchor %s" % node_name)
				continue
			anchor_count += 1
			if marker.get_child_count() > 0:
				_fail("scare anchor %s blocks movement" % node_name)
			if suffix == "Visual":
				continue
			var expected: Vector3 = scare["trigger"] if suffix == "Trigger" else scare["source"]
			if marker.global_position.distance_to(expected) > 0.05:
				_fail("%s at %s != %s" % [node_name, marker.global_position, expected])
	if anchor_count != 36:
		_fail("scare anchors %d != 36" % anchor_count)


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
	if absf(elev.global_position.x - 7.0) > 0.05 or absf(elev.global_position.z + 5.4) > 0.05:
		_fail("elevator cab drifted to %s" % elev.global_position)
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
	if main.get_node_or_null("Monster") != null or not main.find_children("*", "NavigationAgent3D", true, false).is_empty():
		_fail("main still contains a monster or enemy agent")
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
