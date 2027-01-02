class_name WardHospitalBuilder
extends RefCounted

var host: Node3D
var floor_y: float = 0.0
var floor_id: String = ""
var mats: Dictionary = {}
var _walls: Dictionary = {}
var _serial: int = 0
var _sample_counts: Dictionary = {}

const _EMPTY: Array[Dictionary] = []
const HorrorScareTriggerScript := preload("res://scripts/horror_scare_trigger.gd")
const ScarePresentationScript := preload("res://scripts/scare_presentation.gd")

const SCARE_WIRE: Dictionary = {
	"SC_1F_01": {"floor": "1F", "room": &"1F_RECEPTION", "stage": 1, "pre": 0.35, "db": -12.0, "evidence": "", "flag": ""},
	"SC_1F_02": {"floor": "1F", "room": &"1F_SECURITY", "stage": 2, "pre": 0.20, "db": -13.0, "evidence": "camera_gap", "flag": ""},
	"SC_1F_03": {"floor": "1F", "room": &"1F_CLINICS", "stage": 2, "pre": 0.40, "db": -12.0, "evidence": "", "flag": ""},
	"SC_B1_01": {"floor": "B1", "room": &"B1_GENERATOR_ROOM", "stage": 2, "pre": 0.40, "db": -11.0, "evidence": "", "flag": ""},
	"SC_B1_02": {"floor": "B1", "room": &"B1_MORGUE", "stage": 3, "pre": 0.25, "db": -12.0, "evidence": "electric_plan", "flag": ""},
	"SC_S09_01": {"floor": "S-09", "room": &"B1_S09", "stage": 4, "pre": 0.70, "db": -11.0, "evidence": "", "flag": "hidden_sector"},
	"SC_2F_01": {"floor": "2F", "room": &"2F_WARD9", "stage": 2, "pre": 0.35, "db": -13.0, "evidence": "", "flag": ""},
	"SC_2F_02": {"floor": "2F", "room": &"2F_NURSE_STATION", "stage": 2, "pre": 0.00, "db": -12.0, "evidence": "", "flag": ""},
	"SC_2F_03": {"floor": "2F", "room": &"2F_DR_HASSAN_OFFICE", "stage": 3, "pre": 0.45, "db": -13.0, "evidence": "doctor_signature", "flag": ""},
	"SC_3F_01": {"floor": "3F", "room": &"3F_XRAY", "stage": 3, "pre": 0.25, "db": -14.0, "evidence": "", "flag": ""},
	"SC_3F_02": {"floor": "3F", "room": &"3F_OPERATING_ROOM", "stage": 3, "pre": 0.00, "db": -12.0, "evidence": "", "flag": ""},
	"SC_3F_03": {"floor": "3F", "room": &"3F_ISOLATION", "stage": 3, "pre": 0.50, "db": -12.0, "evidence": "shift_schedule", "flag": ""},
}


static func build_floor(target: Node3D, id: String, y_level: float) -> void:
	var builder := WardHospitalBuilder.new()
	builder.host = target
	builder.floor_id = id
	builder.floor_y = y_level
	builder._construct_floor()


static func build_vertical_core(target: Node3D) -> void:
	var builder := WardHospitalBuilder.new()
	builder.host = target
	builder.floor_id = "CORE"
	builder.floor_y = 0.0
	builder._construct_core()


func _construct_floor() -> void:
	_make_materials()
	_add_shell()
	_add_voids()
	_queue_floor_rooms()
	_flush_walls()
	_add_shaft()
	_add_story_hooks()
	_add_phase16c_stains()
	_add_call_button()
	_add_shaft_marker()
	_add_corridor_probes()


func _construct_core() -> void:
	_make_materials()
	_add_stairs()
	_add_elevator_cab()


func _make_materials() -> void:
	mats["floor"] = _make_floor_material()
	mats["wall"] = _make_wall_material()
	mats["ceiling"] = _mat(Color(0.7, 0.7, 0.69), 0.95, 0.0, 1.0)
	mats["door"] = _mat(Color(0.46, 0.47, 0.49), 0.58, 0.35, 1.0)
	mats["glass"] = _mat(Color(0.62, 0.68, 0.7), 0.12, 0.05, 0.28)
	mats["frost"] = _mat(Color(0.78, 0.8, 0.82), 0.35, 0.0, 0.55)
	mats["metal"] = _mat(Color(0.4, 0.41, 0.43), 0.4, 0.62, 1.0)
	mats["step"] = _mat(Color(0.5, 0.5, 0.51), 0.84, 0.04, 1.0)
	mats["rail"] = _mat(Color(0.38, 0.39, 0.4), 0.45, 0.5, 1.0)


func _make_floor_material() -> ShaderMaterial:
	var shader: Shader = load("res://assets/materials/shaders/hospital_floor_tile.gdshader") as Shader
	var material := ShaderMaterial.new()
	material.shader = shader
	var tint := Color(0.72, 0.74, 0.73, 1.0)
	var grime := 0.35
	if floor_id == "B1":
		tint = Color(0.38, 0.39, 0.39, 1.0)
		grime = 0.50
	material.set_shader_parameter("base_tint", tint)
	material.set_shader_parameter("grime_amount", grime)
	material.set_shader_parameter("grout_width", 0.005)
	return material


func _make_wall_material() -> ShaderMaterial:
	var shader: Shader = load("res://assets/materials/shaders/hospital_wall_triplanar.gdshader") as Shader
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wall_tint", Color(0.72, 0.74, 0.73, 1.0))
	material.set_shader_parameter("lower_band_tint", Color(0.46, 0.50, 0.51, 1.0))
	material.set_shader_parameter("damp_amount", 0.35)
	material.set_shader_parameter("floor_y", floor_y)
	return material


func _mat(color: Color, rough: float, metal: float, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.roughness = rough
	mat.metallic = metal
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _add_shell() -> void:
	var rects: Array[Dictionary] = [{"x0": -32.0, "z0": -26.0, "x1": 32.0, "z1": 26.0}]
	rects = _subtract_all(rects)
	_tile_rects(rects, floor_y - 0.175, 0.35, mats["floor"], _groups(["hospital_solid", "hospital_floor_slab"]))
	_tile_rects(rects, floor_y + WardHospitalLayout.CEILING_HEIGHT + 0.04, 0.08, mats["ceiling"], _groups(["hospital_solid", "hospital_ceiling"]))
	if floor_id == "3F":
		_tile_rects(rects, floor_y + 4.025, 0.35, mats["ceiling"], _groups(["hospital_solid", "hospital_roof"]))
	var south_openings: Array[Dictionary] = []
	if floor_id == "1F":
		south_openings.append(_opening(0.0, 2.4, 2.5, 0.0, "entrance"))
	_emit_fixed_wall("z", -32.0, -26.0, 26.0, _EMPTY, 0.3)
	_emit_fixed_wall("z", 32.0, -26.0, 26.0, _EMPTY, 0.3)
	_emit_fixed_wall("x", -26.0, -32.0, 32.0, _EMPTY, 0.3)
	_emit_fixed_wall("x", 26.0, -32.0, 32.0, south_openings, 0.3)


func _subtract_all(rects: Array[Dictionary]) -> Array[Dictionary]:
	var holes: Array[Dictionary] = [
		{"x0": WardHospitalLayout.SHAFT_HOLE_X0, "z0": WardHospitalLayout.SHAFT_HOLE_Z0, "x1": WardHospitalLayout.SHAFT_HOLE_X1, "z1": WardHospitalLayout.SHAFT_HOLE_Z1},
		{"x0": -10.0, "z0": -19.0, "x1": -4.0, "z1": -9.5},
		{"x0": 23.5, "z0": -4.95, "x1": 29.34, "z1": -2.45},
	]
	var current := rects
	for hole: Dictionary in holes:
		current = _subtract_hole(current, hole)
	return current


func _subtract_hole(rects: Array[Dictionary], hole: Dictionary) -> Array[Dictionary]:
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


func _tile_rects(rects: Array[Dictionary], y_center: float, thick: float, mat: Material, groups: PackedStringArray) -> void:
	for rect: Dictionary in rects:
		var x0 := float(rect["x0"])
		var z0 := float(rect["z0"])
		var x1 := float(rect["x1"])
		var z1 := float(rect["z1"])
		var cursor_x := x0
		while cursor_x < x1 - 0.01:
			var next_x := minf(cursor_x + 4.0, x1)
			var cursor_z := z0
			while cursor_z < z1 - 0.01:
				var next_z := minf(cursor_z + 4.0, z1)
				_solid(Vector3((cursor_x + next_x) * 0.5, y_center, (cursor_z + next_z) * 0.5), Vector3(next_x - cursor_x, thick, next_z - cursor_z), mat, groups, 0.0)
				cursor_z = next_z
			cursor_x = next_x


func _add_voids() -> void:
	_void_box("VoidShaft", Vector3(7.0, floor_y + 1.6, -6.125), Vector3(3.5, 3.2, 3.25))
	_void_box("VoidMainStair", Vector3(-7.0, floor_y + 1.6, -14.25), Vector3(6.0, 3.2, 9.5))
	_void_box("VoidEmergencyStair", Vector3(26.42, floor_y + 1.6, -3.7), Vector3(5.84, 3.2, 2.5))


func _void_box(node_name: String, center: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = center
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	area.add_to_group("hospital_void")
	area.set_meta("box_size", size)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	area.add_child(shape_node)
	host.add_child(area)


func _queue_floor_rooms() -> void:
	if floor_id == "B1":
		_room(-29, -22, -13, -6, _EMPTY, _one(_opening(-14, 1.2, 2.2, 0, "door")), _EMPTY, _one(_opening(-21, 1.2, 2.2, 0, "door")))
		_room(13, -22, 29, -6, _one(_opening(-14, 1.2, 2.2, 0, "door")), _EMPTY, _EMPTY, _one(_opening(21, 1.2, 2.2, 0, "door")))
		_room(3, -18, 10, -8, _one(_opening(-13, 1.0, 2.2, 0, "door")), _EMPTY, _EMPTY, _one(_opening(7.0, 4.4, 3.5, 0.0, "open")))
		_room(-29, 6, -13, 14, _EMPTY, _one(_opening(10, 1.2, 2.2, 0, "door")), _one(_opening(-21, 1.0, 2.2, 0, "door")), _one(_opening(-20, 1.0, 2.2, 0, "door")))
		_room(-29, 14, -13, 22, _EMPTY, _one(_opening(18, 1.2, 2.2, 0, "door")), _one(_opening(-20, 1.0, 2.2, 0, "door")), _EMPTY)
		_room(-10, 6, -2, 22, _one(_opening(14, 1.2, 2.2, 0, "door")), _EMPTY, _one(_opening(-6, 1.2, 2.2, 0, "door")), _EMPTY)
		_room(2, 6, 10, 22, _EMPTY, _one(_opening(14, 1.2, 2.2, 0, "door")), _one(_opening(6, 1.2, 2.2, 0, "door")), _EMPTY)
		_room(13, 6, 29, 22, _one(_opening(14, 1.2, 2.2, 0, "door")), _EMPTY, _one(_opening(21, 1.2, 2.2, 0, "door")), _EMPTY)
	elif floor_id == "1F":
		_room(-29, -22, -13, -6, _EMPTY, _one(_opening(-14, 1.0, 2.2, 0, "door")), _EMPTY, _one(_opening(-21, 1.0, 2.2, 0, "door")))
		_room(13, -22, 29, -6, _one(_opening(-14, 1.0, 2.2, 0, "door")), _EMPTY, _EMPTY, _one(_opening(21, 1.0, 2.2, 0, "door")))
		var security_north: Array[Dictionary] = [_opening(-18, 1.0, 2.2, 0, "door"), _opening(-24, 1.8, 1.2, 1.05, "glass")]
		_room(-29, 6, -13, 22, _EMPTY, _one(_opening(16, 1.2, 2.2, 0, "door")), security_north, _EMPTY)
		var reception_north: Array[Dictionary] = [_opening(0, 6.0, 2.5, 0, "entrance"), _opening(-7.2, 1.8, 1.2, 1.05, "glass")]
		var reception_south: Array[Dictionary] = [_opening(0.0, 6.0, 2.5, 0.0, "entrance")]
		_room(-10, 6, 10, 22, _one(_opening(16, 1.2, 2.2, 0, "door")), _one(_opening(16, 1.0, 2.2, 0, "door")), reception_north, reception_south)
		_room(13, 6, 29, 22, _one(_opening(14, 1.0, 2.2, 0, "door")), _EMPTY, _one(_opening(21, 1.0, 2.2, 0, "door")), _EMPTY)
	elif floor_id == "2F":
		_room(-29, -22, -13, -6, _EMPTY, _one(_opening(-14, 1.0, 2.2, 0, "door")), _EMPTY, _one(_opening(-21, 1.0, 2.2, 0, "door")))
		var ward_west: Array[Dictionary] = [_opening(-18, 1.0, 2.2, 0, "door"), _opening(-14, 1.8, 2.2, 0, "door")]
		_room(13, -22, 29, -6, ward_west, _EMPTY, _EMPTY, _one(_opening(22, 1.0, 2.2, 0, "door")))
		var north_doors: Array[Dictionary] = [_opening(16.1, 1.0, 2.2, 0, "door"), _opening(22.3, 1.0, 2.2, 0, "door")]
		_queue_wall("x", -15.5, 13.0, 25.5, north_doors)
		_queue_wall("x", -12.5, 13.0, 25.5, north_doors)
		_queue_wall("z", 19.2, -22.0, -15.4, _EMPTY)
		_queue_wall("z", 19.2, -12.6, -6.0, _EMPTY)
		var patient_wall: Array[Dictionary] = [_opening(-14, 1.0, 2.2, 0, "door"), _opening(-18, 2.0, 1.2, 1.05, "glass")]
		_queue_wall("z", 25.5, -22.0, -6.0, patient_wall)
		_room(3, -18, 10, -8, _one(_opening(-13, 1.0, 2.2, 0, "door")), _one(_opening(-12, 1.2, 2.2, 0, "door")), _EMPTY, _one(_opening(7.0, 4.4, 3.5, 0.0, "open")))
		_room(-29, 6, -13, 22, _EMPTY, _one(_opening(14, 1.0, 2.2, 0, "door")), _one(_opening(-21, 1.0, 2.2, 0, "door")), _EMPTY)
		_room(-10, 6, -2, 22, _one(_opening(14, 1.2, 2.2, 0, "door")), _EMPTY, _one(_opening(-6, 1.0, 2.2, 0, "door")), _EMPTY)
		_room(2, 6, 10, 22, _EMPTY, _one(_opening(14, 1.2, 2.2, 0, "door")), _one(_opening(6, 1.0, 2.2, 0, "door")), _EMPTY)
		var patient_north: Array[Dictionary] = [_opening(16, 1.0, 2.2, 0, "door"), _opening(24, 1.0, 2.2, 0, "door")]
		_room(13, 6, 29, 22, _one(_opening(16, 1.0, 2.2, 0, "door")), _EMPTY, patient_north, _EMPTY)
		_queue_wall("z", 21.0, 6.0, 22.0, _EMPTY)
	elif floor_id == "3F":
		var xray_east: Array[Dictionary] = [_opening(-10, 1.2, 2.2, 0, "door"), _opening(-16, 1.8, 1.2, 1.05, "glass")]
		_room(-29, -22, -13, -6, _EMPTY, xray_east, _EMPTY, _one(_opening(-21, 1.0, 2.2, 0, "door")))
		var sterile_west: Array[Dictionary] = [_opening(-11, 1.0, 2.2, 0, "door"), _opening(-15, 1.8, 1.2, 1.05, "glass")]
		_room(3, -18, 10, -8, sterile_west, _one(_opening(-12, 1.0, 2.2, 0, "door")), _EMPTY, _one(_opening(7.0, 4.4, 3.5, 0.0, "open")))
		var or_south: Array[Dictionary] = [_opening(16, 1.2, 2.2, 0, "door"), _opening(22, 1.8, 1.2, 1.05, "glass")]
		_room(13, -22, 29, -6, _one(_opening(-14, 1.2, 2.2, 0, "door")), _EMPTY, _EMPTY, or_south)
		_room(-29, 6, -13, 22, _EMPTY, _one(_opening(14, 1.0, 2.2, 0, "door")), _one(_opening(-20, 1.0, 2.2, 0, "door")), _EMPTY)
		_room(-10, 6, -2, 22, _one(_opening(14, 1.0, 2.2, 0, "door")), _EMPTY, _one(_opening(-6, 1.0, 2.2, 0, "door")), _EMPTY)
		_room(2, 6, 10, 22, _EMPTY, _one(_opening(14, 1.0, 2.2, 0, "door")), _one(_opening(6, 1.0, 2.2, 0, "door")), _EMPTY)
		var iso_north: Array[Dictionary] = [
			_opening(15, 1.2, 2.2, 0, "door"),
			_opening(19, 1.6, 1.2, 1.05, "frost"),
			_opening(23, 1.6, 1.2, 1.05, "frost"),
			_opening(27, 1.6, 1.2, 1.05, "frost"),
		]
		_room(13, 6, 29, 22, _one(_opening(16, 1.0, 2.2, 0, "door")), _EMPTY, iso_north, _EMPTY)


func _add_story_hooks() -> void:
	_add_lobby()
	_add_horror_zones()
	_add_investigation_points()
	_add_scare_anchors()
	_add_case_anchors()
	_add_gaslight_targets()


func _add_lobby() -> void:
	var y0 := floor_y
	var y1 := floor_y + WardHospitalLayout.CEILING_HEIGHT
	var groups := _groups(["hospital_solid", "hospital_wall"])
	_span("z", 4.1, -3.95, -2.15, y0, y1, mats["wall"], groups, 0.2)
	_span("z", 9.9, -3.95, -2.15, y0, y1, mats["wall"], groups, 0.2)
	var area := Area3D.new()
	area.name = "ElevatorLobby"
	area.position = Vector3(WardHospitalLayout.SHAFT_CENTER_X, floor_y + 1.2, -3.05)
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	area.add_to_group("hospital_elevator_lobby")
	area.set_meta("box_size", Vector3(6.0, 1.6, 1.9))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.0, 1.6, 1.9)
	shape_node.shape = shape
	area.add_child(shape_node)
	host.add_child(area)


func _add_horror_zones() -> void:
	var y := floor_y + 1.6
	if floor_id == "B1":
		_zone("b1_boiler", "B1_BOILER", Vector3(-21.0, y, -14.0))
		_zone("b1_generator", "B1_GENERATOR_ROOM", Vector3(21.0, y, -14.0))
		_zone("b1_power", "power", Vector3(6.5, y, -13.0))
		_zone("b1_morgue", "B1_MORGUE", Vector3(-21.0, y, 10.0))
		_zone("b1_s09", "B1_S09", Vector3(-21.0, y, 18.0))
		_zone("b1_maintenance", "B1_MAINTENANCE", Vector3(-6.0, y, 14.0))
		_zone("b1_storage", "storage", Vector3(18.0, y, 14.0))
	elif floor_id == "1F":
		_zone("f1_clinics", "1F_CLINICS", Vector3(-21.0, y, -14.0))
		_zone("f1_admission", "1F_ADMISSION_RECORDS", Vector3(21.0, y, -14.0))
		_zone("f1_security", "1F_SECURITY", Vector3(-21.0, y, 14.0))
		_zone("f1_reception", "1F_RECEPTION", Vector3(0.0, y, 14.0))
		_zone("f1_pharmacy", "pharmacy", Vector3(21.0, y, 14.0))
	elif floor_id == "2F":
		_zone("f2_ward", "general_ward", Vector3(-21.0, y, -14.0))
		_zone("f2_ward9", "2F_WARD9", Vector3(21.0, y, -14.0))
		_zone("f2_nurse", "2F_NURSE_STATION", Vector3(6.5, y, -13.0))
		_zone("f2_hassan", "2F_DR_HASSAN_OFFICE", Vector3(-21.0, y, 14.0))
		_zone("f2_linen", "2F_LINEN_SUPPLY", Vector3(-6.0, y, 14.0))
		_zone("f2_patients", "patients", Vector3(18.0, y, 14.0))
	elif floor_id == "3F":
		_zone("f3_xray", "3F_XRAY", Vector3(-21.0, y, -14.0))
		_zone("f3_sterile", "sterile", Vector3(6.5, y, -13.0))
		_zone("f3_or", "3F_OPERATING_ROOM", Vector3(21.0, y, -14.0))
		_zone("f3_preop", "preop", Vector3(-21.0, y, 14.0))
		_zone("f3_recovery", "3F_RECOVERY", Vector3(-2.0, y, 14.0))
		_zone("f3_isolation", "3F_ISOLATION", Vector3(21.0, y, 14.0))


func _zone(zone_id: String, room_id: String, center: Vector3) -> void:
	var area := Area3D.new()
	area.name = "HorrorZone_" + zone_id
	area.position = center
	area.set_script(load("res://scripts/hospital_horror_zone.gd") as Script)
	area.set("floor_id", floor_id)
	area.set("room_id", room_id)
	area.set("zone_id", zone_id)
	host.add_child(area)


func _add_investigation_points() -> void:
	if floor_id == "1F":
		_point("INV_1F_FILES", "Reception files drawer", "درج ملفات الاستقبال", Vector3(-6.2, 0.9, 16.4))
		_point("INV_1F_CCTV", "Security CCTV monitor", "شاشة مراقبة الأمن", Vector3(-24.6, 1.45, 17.2))
	elif floor_id == "B1":
		_point("INV_B1_GENERATOR", "Generator panel", "لوحة المولد", Vector3(24.2, -3.3, -15.5))
		_point("INV_B1_TRACKS", "Morgue trolley tracks", "آثار عجلات نقالة المشرحة", Vector3(-22.4, -3.5, 10.2))
		_point("INV_B1_PIPES", "Metal pipes", "مواسير معدنية", Vector3(-20.5, -2.7, -15.0))
	elif floor_id == "2F":
		_point("INV_2F_CURTAINS", "Patient curtains", "ستائر المرضى", Vector3(23.4, 5.5, -16.8))
		_point("INV_2F_BELL", "Nurse station bell", "جرس محطة التمريض", Vector3(8.0, 5.05, -15.0))
		_point("INV_2F_CHART", "Patient chart board", "لوحة ملفات المرضى", Vector3(17.2, 5.55, 13.4))
	elif floor_id == "3F":
		_point("INV_3F_LIGHTBOX", "X-Ray lightbox", "صندوق أشعة", Vector3(-22.6, 9.7, -15.2))
		_point("INV_3F_SURGICAL", "Surgical light", "كشاف الجراحة", Vector3(23.2, 10.4, -14.2))
		_point("INV_3F_FROST", "Isolation frosted glass", "زجاج العزل المصنفر", Vector3(21.5, 9.7, 12.5))


func _point(point_id: String, title_en: String, title_ar: String, point: Vector3) -> void:
	var area := Area3D.new()
	area.name = point_id
	area.position = point
	area.set_script(load("res://scripts/hospital_investigation_point.gd") as Script)
	area.set("point_id", point_id)
	area.set("title_en", title_en)
	area.set("title_ar", title_ar)
	host.add_child(area)
	_visual_only(point, Vector3(0.42, 0.28, 0.12), mats["metal"])


func _add_scare_anchors() -> void:
	var rows: Array = []
	if floor_id == "1F":
		rows = [
			["SC_1F_01", Vector3(2.0, 1.1, 12.0), Vector3(-7.0, 1.6, 15.0), Vector3(-6.2, 1.15, 16.4)],
			["SC_1F_02", Vector3(-20.0, 1.1, 10.0), Vector3(-26.0, 2.1, 17.0), Vector3(-25.4, 1.7, 18.2)],
			["SC_1F_03", Vector3(-20.0, 1.1, -8.0), Vector3(-26.0, 1.5, -18.0), Vector3(-25.2, 1.35, -16.8)],
		]
	elif floor_id == "B1":
		rows = [
			["SC_B1_01", Vector3(18.0, -3.1, -9.0), Vector3(27.0, -2.0, -18.0), Vector3(25.2, -2.5, -16.6)],
			["SC_B1_02", Vector3(-17.0, -3.1, 8.0), Vector3(-26.0, -2.6, 12.0), Vector3(-24.4, -3.05, 11.4)],
			["SC_S09_01", Vector3(-20.0, -3.1, 17.0), Vector3(-26.0, -2.8, 20.0), Vector3(-24.6, -3.1, 19.4)],
		]
	elif floor_id == "2F":
		rows = [
			["SC_2F_01", Vector3(18.0, 5.3, -8.0), Vector3(27.0, 6.0, -17.0), Vector3(24.2, 5.55, -16.4)],
			["SC_2F_02", Vector3(6.0, 5.3, -12.0), Vector3(9.0, 5.5, -16.0), Vector3(7.8, 5.1, -15.2)],
			["SC_2F_03", Vector3(-18.0, 5.3, 8.0), Vector3(-26.0, 6.0, 18.0), Vector3(-24.2, 5.6, 16.6)],
		]
	elif floor_id == "3F":
		rows = [
			["SC_3F_01", Vector3(-18.0, 9.5, -8.0), Vector3(-26.0, 10.0, -17.0), Vector3(-23.4, 9.7, -15.4)],
			["SC_3F_02", Vector3(18.0, 9.5, -8.0), Vector3(27.0, 10.0, -17.0), Vector3(24.0, 10.2, -14.6)],
			["SC_3F_03", Vector3(18.0, 9.5, 9.0), Vector3(27.0, 10.0, 18.0), Vector3(23.6, 9.7, 15.8)],
		]
	if rows.is_empty():
		return
	var root_node := Node3D.new()
	root_node.name = "ScareAnchors"
	root_node.add_to_group("hospital_scare_anchors")
	host.add_child(root_node)
	for row: Array in rows:
		var scare_id := str(row[0])
		_scare_marker(root_node, scare_id + "_Trigger", row[1], scare_id)
		_scare_marker(root_node, scare_id + "_Source", row[2], scare_id)
		_scare_marker(root_node, scare_id + "_Visual", row[3], scare_id)
		if scare_id in ["SC_1F_01", "SC_1F_02", "SC_3F_01", "SC_2F_01", "SC_3F_03"]:
			_mount_scare_fixture(root_node, scare_id, row[3])
		_wire_horror_scare(root_node, scare_id)


func _wire_horror_scare(parent_node: Node3D, scare_id: String) -> void:
	var spec: Variant = SCARE_WIRE.get(scare_id, null)
	if not (spec is Dictionary):
		push_warning("WardHospitalBuilder: missing scare wire %s" % scare_id)
		return
	var wire: Dictionary = spec
	var source := parent_node.get_node_or_null("%s_Source" % scare_id) as Marker3D
	var visual := parent_node.get_node_or_null("%s_Visual" % scare_id) as Marker3D
	var trigger_marker := parent_node.get_node_or_null("%s_Trigger" % scare_id) as Marker3D
	if source == null or visual == null or trigger_marker == null:
		push_warning("WardHospitalBuilder: scare anchors missing for %s" % scare_id)
		return
	var trigger := HorrorScareTriggerScript.new() as HorrorScareTrigger
	trigger.name = "%s_Zone" % scare_id
	trigger.position = trigger_marker.position
	trigger.collision_layer = 0
	trigger.collision_mask = 1
	trigger.monitoring = true
	trigger.monitorable = false
	trigger.add_to_group("hospital_horror_scare")
	trigger.scare_id = StringName(scare_id)
	trigger.floor_id = str(wire["floor"])
	trigger.room_id = StringName(wire["room"])
	trigger.minimum_stage = int(wire["stage"])
	trigger.trigger_mode = HorrorScareTrigger.TriggerMode.ON_ENTER
	trigger.minimum_room_visits = 1
	trigger.pre_silence_duration = float(wire["pre"])
	trigger.base_volume_db = float(wire["db"])
	trigger.payload_id = StringName(scare_id)
	trigger.source_marker = source
	trigger.visual_marker = visual
	var evidence: Array[StringName] = []
	var evidence_id := str(wire["evidence"])
	if not evidence_id.is_empty():
		evidence.append(StringName(evidence_id))
	trigger.required_evidence = evidence
	var flags: Array[StringName] = []
	var flag_id := str(wire["flag"])
	if not flag_id.is_empty():
		flags.append(StringName(flag_id))
	trigger.required_flags = flags

	var presentation := ScarePresentationScript.new() as ScarePresentation
	presentation.name = "Presentation"
	var payloads: Dictionary[StringName, AudioStream] = {}
	var audio_path := "res://assets/audio/scares/%s.wav" % scare_id
	if ResourceLoader.exists(audio_path):
		var stream := load(audio_path) as AudioStream
		if stream != null:
			payloads[StringName(scare_id)] = stream
		else:
			push_warning("WardHospitalBuilder: scare audio failed %s" % audio_path)
	else:
		push_warning("WardHospitalBuilder: scare audio missing %s" % audio_path)
	presentation.payloads = payloads
	presentation.background_bus = &"Ambience"
	var fixture := parent_node.get_node_or_null("%s_Fixture" % scare_id) as Node3D
	if fixture != null:
		var visual_mesh := fixture.get_node_or_null("ShaderFixture") as Node3D
		presentation.visual_target = visual_mesh if visual_mesh != null else fixture
		presentation.animation_player = fixture.get_node_or_null("ScareAnimation") as AnimationPlayer
		presentation.animation_name = &"scare"
		presentation.hide_visual_until_snap = false
	trigger.presentation = presentation
	var shape_node := CollisionShape3D.new()
	shape_node.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 2.4, 3.4)
	shape_node.shape = box
	trigger.add_child(shape_node)
	trigger.add_child(presentation)
	parent_node.add_child(trigger)


func _add_case_anchors() -> void:
	var evidence: Array = []
	var progress: Array = []
	if floor_id == "1F":
		evidence = [
			["note_1", Vector3(6.40, 0.92, 14.20)],
			["shift_schedule", Vector3(22.00, 0.94, -14.00)],
			["camera_gap", Vector3(-24.00, 0.92, 17.00)],
		]
		progress = [
			["PROG_01", Vector3(1.20, 1.45, 15.40)],
			["PROG_02", Vector3(-23.50, 1.50, 16.20)],
			["PROG_03", Vector3(21.20, 1.40, -15.20)],
		]
	elif floor_id == "2F":
		evidence = [
			["note_2", Vector3(-15.50, 5.02, 17.00)],
			["note_3", Vector3(15.50, 5.02, -15.50)],
			["doctor_signature", Vector3(-26.00, 5.05, 11.50)],
		]
		progress = [
			["PROG_05", Vector3(22.40, 5.70, -16.20)],
			["PROG_06", Vector3(7.40, 5.55, -14.60)],
		]
	elif floor_id == "B1":
		evidence = [
			["note_4", Vector3(7.00, -3.38, 18.00)],
			["electric_plan", Vector3(-23.00, -3.38, -14.00)],
		]
		progress = [
			["PROG_04", Vector3(22.40, -2.70, -15.40)],
			["PROG_08", Vector3(-20.00, -2.65, 13.92)],
		]
	elif floor_id == "3F":
		progress = [
			["PROG_07", Vector3(22.20, 9.80, 14.20)],
		]
	for row: Array in evidence:
		_case_marker("EvidenceAnchor_%s" % str(row[0]), row[1], "hospital_evidence_anchor", "evidence_id", str(row[0]))
	for row: Array in progress:
		_case_marker("ProgressAnchor_%s" % str(row[0]), row[1], "hospital_progress_anchor", "progress_id", str(row[0]))


func _case_marker(node_name: String, point: Vector3, group_name: String, meta_key: String, meta_value: String) -> void:
	var marker := Marker3D.new()
	marker.name = node_name
	marker.position = point
	marker.add_to_group(group_name)
	marker.set_meta(meta_key, meta_value)
	host.add_child(marker)


func _add_gaslight_targets() -> void:
	var rows: Array = []
	if floor_id == "1F":
		rows = [
			["GL_1F_01", "1F_RECEPTION", Vector3(0.80, 1.35, 15.60), "nudge"],
			["GL_1F_02", "1F_SECURITY", Vector3(-22.40, 1.55, 15.40), "nudge"],
			["GL_1F_03", "1F_CLINICS", Vector3(-22.20, 1.40, -15.80), "nudge"],
		]
	elif floor_id == "B1":
		rows = [
			["GL_B1_01", "B1_GENERATOR_ROOM", Vector3(23.20, -2.60, -15.20), "nudge"],
			["GL_B1_02", "B1_MORGUE", Vector3(-22.40, -2.55, 12.40), "nudge"],
			["GL_B1_03", "B1_BOILER", Vector3(-22.00, -2.50, -15.60), "nudge"],
		]
	elif floor_id == "2F":
		rows = [
			["GL_2F_01", "2F_WARD9", Vector3(23.00, 5.60, -15.80), "nudge"],
			["GL_2F_02", "2F_NURSE_STATION", Vector3(8.20, 5.50, -14.40), "nudge"],
			["GL_2F_03", "2F_DR_HASSAN_OFFICE", Vector3(-23.40, 5.55, 15.20), "nudge"],
		]
	elif floor_id == "3F":
		rows = [
			["GL_3F_01", "3F_XRAY", Vector3(-23.40, 10.10, -15.40), "xray"],
			["GL_3F_02", "3F_OPERATING_ROOM", Vector3(23.40, 10.20, -15.20), "nudge"],
			["GL_3F_03", "3F_ISOLATION", Vector3(22.60, 9.90, 14.80), "nudge"],
		]
	for row: Array in rows:
		_add_gaslight_mesh(str(row[0]), str(row[1]), row[2], str(row[3]))


func _add_gaslight_mesh(change_id: String, room_name: String, point: Vector3, kind: String) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = change_id
	mesh_instance.position = point
	if change_id == "GL_3F_01":
		mesh_instance.position.y = 10.10
	mesh_instance.add_to_group("gaslight_target")
	mesh_instance.set_meta("change_id", change_id)
	mesh_instance.set_meta("room_id", room_name)
	var box := BoxMesh.new()
	box.size = Vector3(0.42, 0.28, 0.04)
	mesh_instance.mesh = box
	if kind == "xray":
		var shader_path := "res://assets/scares/shaders/xray_lightbox.gdshader"
		if ResourceLoader.exists(shader_path):
			var shader := load(shader_path) as Shader
			if shader != null:
				var material := ShaderMaterial.new()
				material.shader = shader
				material.set_shader_parameter("backlight_energy", 0.85)
				material.set_shader_parameter("anomaly_reveal", 0.0)
				mesh_instance.material_override = material
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.45, 0.46, 0.47, 1.0)
		mesh_instance.material_override = material
	host.add_child(mesh_instance)


func _scare_marker(parent_node: Node3D, node_name: String, point: Vector3, scare_id: String) -> void:
	var marker := Marker3D.new()
	marker.name = node_name
	marker.position = point
	marker.add_to_group("hospital_scare_anchor")
	marker.set_meta("scare_id", scare_id)
	parent_node.add_child(marker)


func _mount_scare_fixture(parent_node: Node3D, scare_id: String, point: Vector3) -> void:
	var keyframes: Dictionary = _load_phase16_keyframes()
	var spec: Variant = keyframes.get(scare_id, null)
	if not (spec is Dictionary):
		return
	var spec_data := spec as Dictionary
	var shader_name := str(spec_data.get("shader", ""))
	var shader_path := "res://assets/scares/shaders/%s.gdshader" % shader_name
	if not ResourceLoader.exists(shader_path):
		return
	var shader: Shader = load(shader_path) as Shader
	if shader == null:
		return

	var fixture := Node3D.new()
	fixture.name = "%s_Fixture" % scare_id
	fixture.position = point
	fixture.set_meta("scare_id", scare_id)
	fixture.add_to_group("phase16c_scare_fixture")
	parent_node.add_child(fixture)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "ShaderFixture"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 0.75)
	mesh_instance.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = shader
	mesh_instance.material_override = material
	fixture.add_child(mesh_instance)

	var animation := AnimationPlayer.new()
	animation.name = "ScareAnimation"
	fixture.add_child(animation)
	var library := AnimationLibrary.new()
	var animation_data := Animation.new()
	animation_data.length = 1.0
	animation_data.loop_mode = Animation.LOOP_NONE
	var times: Array = spec_data.get("times", []) as Array
	var uniforms: Dictionary = spec_data.get("uniforms", {}) as Dictionary
	for uniform_name: Variant in uniforms.keys():
		var track_index := animation_data.add_track(Animation.TYPE_VALUE)
		animation_data.track_set_path(track_index, NodePath("ShaderFixture:material_override:shader_parameter/%s" % str(uniform_name)))
		var values: Array = uniforms[uniform_name] as Array
		for time_index: int in range(times.size()):
			if time_index >= values.size():
				break
			animation_data.track_insert_key(track_index, float(times[time_index]), values[time_index])
	library.add_animation("scare", animation_data)
	animation.add_animation_library("", library)


func _load_phase16_keyframes() -> Dictionary:
	var path := "res://assets/scares/shaders/keyframes.json"
	if not ResourceLoader.exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data as Dictionary
	return {}


func _add_phase16c_stains() -> void:
	if not ResourceLoader.exists("res://assets/scares/shaders/hospital_stain_decal.gdshader"):
		return
	var shader: Shader = load("res://assets/scares/shaders/hospital_stain_decal.gdshader") as Shader
	if shader == null:
		return
	var spots: Array[Vector3] = [
		Vector3(0.0, floor_y + 0.003, -14.0),
		Vector3(-18.0, floor_y + 0.003, 2.0),
		Vector3(22.0, floor_y + 0.003, 14.0),
	]
	for index: int in range(spots.size()):
		var decal := MeshInstance3D.new()
		decal.name = "HospitalStainDecal_%s_%d" % [floor_id, index]
		decal.position = spots[index]
		decal.rotation_degrees = Vector3(-90.0, 0.0, float(index) * 37.0)
		var quad := QuadMesh.new()
		quad.size = Vector2(1.2, 0.8)
		decal.mesh = quad
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("stain_seed", 1.0 + float(index))
		material.set_shader_parameter("opacity", 0.85)
		decal.material_override = material
		decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(decal)


func _add_call_button() -> void:
	var button := Area3D.new()
	button.name = "ElevatorCall"
	button.position = Vector3(8.35, floor_y + 1.15, -3.55)
	button.set_script(load("res://scripts/hospital_call_button.gd") as Script)
	var index := WardHospitalLayout.FLOOR_IDS.find(floor_id)
	button.set("stop_index", index)
	button.set("stop_caption", floor_id)
	host.add_child(button)
	var pad := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.22, 0.34, 0.06)
	pad.mesh = mesh
	pad.material_override = mats["metal"]
	button.add_child(pad)


func _add_shaft_marker() -> void:
	var marker := Marker3D.new()
	marker.name = "ElevatorShaftMarker"
	marker.position = Vector3(WardHospitalLayout.SHAFT_CENTER_X, floor_y, WardHospitalLayout.SHAFT_CENTER_Z)
	marker.add_to_group("hospital_shaft_marker")
	host.add_child(marker)


func _add_corridor_probes() -> void:
	_probe("MainEWCorridor", Vector3(56.0, 1.6, 4.2))
	_probe("MainNSCorridor", Vector3(4.0, 1.6, 44.0))


func _probe(node_name: String, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = Vector3(0.0, floor_y + 1.2, 0.0)
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	area.add_to_group("hospital_corridor_probe")
	area.set_meta("box_size", size)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	area.add_child(shape_node)
	host.add_child(area)


func _add_shaft() -> void:
	var y0 := floor_y
	var y1 := floor_y + WardHospitalLayout.CEILING_HEIGHT
	var groups := _groups(["hospital_solid", "hospital_shaft"])
	_span("z", 5.1, -7.8, -4.2, y0, y1, mats["wall"], groups, 0.2)
	_span("z", 8.9, -7.8, -4.2, y0, y1, mats["wall"], groups, 0.2)
	_span("x", -7.9, 5.2, 8.8, y0, y1, mats["wall"], groups, 0.2)
	var south: Array[Dictionary] = [_opening(7.0, 1.4, 2.2, 0.0, "door")]
	_emit_span_with_openings("x", -4.1, 5.2, 8.8, south, 0.2)


func _add_elevator_cab() -> void:
	var cab := AnimatableBody3D.new()
	cab.name = "ElevatorCab"
	cab.position = Vector3(WardHospitalLayout.SHAFT_CENTER_X, -4.2, -5.4)
	cab.set_script(load("res://scripts/hospital_elevator.gd") as Script)
	host.add_child(cab)


func _add_stairs() -> void:
	for base_y: float in [-4.2, 0.0, 4.2]:
		_main_flight(base_y)
		_emergency_flight(base_y)
		_solid(Vector3(26.42, base_y + 0.5, -2.48), Vector3(5.7, 1.0, 0.08), mats["rail"], _groups(["hospital_solid", "hospital_rail"]), 0.0)
	_solid(Vector3(26.42, 8.4 + 0.5, -2.48), Vector3(5.7, 1.0, 0.08), mats["rail"], _groups(["hospital_solid", "hospital_rail"]), 0.0)


func _main_flight(base_y: float) -> void:
	var rise := WardHospitalLayout.STAIR_RISE
	var run := WardHospitalLayout.STAIR_RUN
	var f1_start := Vector3(-9.15, base_y, -9.5)
	var f1_end := Vector3(-9.15, base_y + rise, -9.5 - run)
	var f2_start := Vector3(-4.85, base_y + rise, -13.84)
	var f2_end := Vector3(-4.85, base_y + rise * 2.0, -9.5)
	_ramp(f1_start, f1_end, 1.5)
	_ramp(f2_start, f2_end, 1.5)
	_landing(Vector3(-7.0, base_y + rise, -14.59), 5.8, 1.5)
	_steps(f1_start, f1_end, 1.5)
	_steps(f2_start, f2_end, 1.5)
	var top := base_y + rise * 2.0
	var path: Array[Vector3] = [
		Vector3(-7.0, base_y, -8.75),
		Vector3(-9.15, base_y, -9.2),
		f1_start.lerp(f1_end, 0.06),
		f1_start.lerp(f1_end, 0.94),
		Vector3(-8.7, base_y + rise, -14.25),
		Vector3(-7.0, base_y + rise, -14.59),
		Vector3(-5.3, base_y + rise, -14.25),
		f2_start.lerp(f2_end, 0.06),
		f2_start.lerp(f2_end, 0.94),
		Vector3(-5.6, top, -9.15),
		Vector3(-7.0, top, -8.75),
	]
	_commit_polyline("main", path)


func _emergency_flight(base_y: float) -> void:
	var rise := WardHospitalLayout.STAIR_RISE
	var run := WardHospitalLayout.STAIR_RUN
	var f1_start := Vector3(23.5, base_y, -4.325)
	var f1_end := Vector3(23.5 + run, base_y + rise, -4.325)
	var f2_start := Vector3(23.5 + run, base_y + rise, -3.075)
	var f2_end := Vector3(23.5, base_y + rise * 2.0, -3.075)
	_ramp(f1_start, f1_end, 1.25)
	_ramp(f2_start, f2_end, 1.25)
	_landing(Vector3(28.59, base_y + rise, -3.7), 1.5, 2.5)
	_steps(f1_start, f1_end, 1.25)
	_steps(f2_start, f2_end, 1.25)
	var top := base_y + rise * 2.0
	var path: Array[Vector3] = [
		Vector3(22.75, base_y, -3.7),
		Vector3(23.15, base_y, -4.05),
		f1_start.lerp(f1_end, 0.06),
		f1_start.lerp(f1_end, 0.94),
		Vector3(28.35, base_y + rise, -4.15),
		Vector3(28.7, base_y + rise, -3.7),
		Vector3(28.35, base_y + rise, -3.25),
		f2_start.lerp(f2_end, 0.06),
		f2_start.lerp(f2_end, 0.94),
		Vector3(23.15, top, -3.4),
		Vector3(22.75, top, -3.7),
	]
	_commit_polyline("emergency", path)


func _commit_polyline(stair_id: String, points: Array[Vector3]) -> void:
	if points.is_empty():
		return
	_add_sample(stair_id, points[0])
	for index in range(1, points.size()):
		var previous: Vector3 = points[index - 1]
		var nxt: Vector3 = points[index]
		var horiz := Vector2(nxt.x - previous.x, nxt.z - previous.z).length()
		var pieces := maxi(int(ceil(horiz / 0.5)), 1)
		for step_index in range(1, pieces + 1):
			_add_sample(stair_id, previous.lerp(nxt, float(step_index) / float(pieces)))


func _add_sample(stair_id: String, point: Vector3) -> void:
	var order := int(_sample_counts.get(stair_id, 0))
	var marker := Marker3D.new()
	marker.name = "StairSample_%s_%03d" % [stair_id, order]
	marker.position = point
	marker.add_to_group("hospital_stair_sample")
	marker.set_meta("stair_id", stair_id)
	marker.set_meta("order", order)
	marker.set_meta("surface_y", point.y)
	host.add_child(marker)
	_sample_counts[stair_id] = order + 1


func _ramp(start: Vector3, end: Vector3, width: float) -> void:
	var pieces := 4
	for piece in pieces:
		var t0 := float(piece) / float(pieces)
		var t1 := float(piece + 1) / float(pieces)
		_ramp_piece(start.lerp(end, t0), start.lerp(end, t1), width)
	_rail_piece(start, end, width, 1.0)
	_rail_piece(start, end, width, -1.0)


func _ramp_piece(start: Vector3, end: Vector3, width: float) -> void:
	var delta := end - start
	var length := delta.length()
	if length < 0.04:
		return
	var tangent := delta / length
	var side := Vector3(-tangent.z, 0.0, tangent.x)
	if side.length() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var normal := side.cross(tangent)
	if normal.y < 0.0:
		side = -side
		normal = side.cross(tangent)
	var x_axis := side
	var y_axis := normal.normalized()
	var z_axis := x_axis.cross(y_axis)
	if z_axis.dot(tangent) < 0.0:
		x_axis = -x_axis
		z_axis = -z_axis
	var thick := 0.12
	var center := (start + end) * 0.5 - y_axis * (thick * 0.5)
	var body := StaticBody3D.new()
	body.name = _next_name("Ramp")
	body.transform = Transform3D(Basis(x_axis, y_axis, z_axis).orthonormalized(), center)
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("hospital_solid")
	body.add_to_group("hospital_stair_ramp")
	body.set_meta("box_size", Vector3(width, thick, length))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thick, length)
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Visual"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, thick, length)
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mats["step"]
	body.add_child(mesh_instance)
	host.add_child(body)


func _rail_piece(start: Vector3, end: Vector3, width: float, side_sign: float) -> void:
	var delta := end - start
	var length := delta.length()
	var tangent := delta / length
	var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
	if side.cross(tangent).y < 0.0:
		side = -side
	var offset := side * (width * 0.5 * side_sign)
	_ramp_like_visual(start + offset, end + offset, 0.08, 0.9, true)


func _ramp_like_visual(start: Vector3, end: Vector3, width: float, height: float, blocking: bool) -> void:
	var delta := end - start
	var length := delta.length()
	if length < 0.04:
		return
	var tangent := delta / length
	var side := Vector3(-tangent.z, 0.0, tangent.x)
	if side.length() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var normal := side.cross(tangent)
	if normal.y < 0.0:
		side = -side
		normal = side.cross(tangent)
	normal = normal.normalized()
	var x_axis := side
	var z_axis := x_axis.cross(normal)
	if z_axis.dot(tangent) < 0.0:
		x_axis = -x_axis
		z_axis = -z_axis
	var center := (start + end) * 0.5 + normal * (height * 0.5)
	var body := StaticBody3D.new()
	body.name = _next_name("Rail")
	body.transform = Transform3D(Basis(x_axis, normal, z_axis).orthonormalized(), center)
	body.collision_layer = 1 if blocking else 0
	body.collision_mask = 1 if blocking else 0
	if blocking:
		body.add_to_group("hospital_solid")
		body.add_to_group("hospital_rail")
		body.set_meta("box_size", Vector3(width, height, length))
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, height, length)
		shape_node.shape = shape
		body.add_child(shape_node)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Visual"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, height, length)
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mats["rail"]
	body.add_child(mesh_instance)
	host.add_child(body)


func _landing(top_center: Vector3, size_x: float, size_z: float) -> void:
	_solid(top_center + Vector3(0, -0.06, 0), Vector3(size_x, 0.12, size_z), mats["step"], _groups(["hospital_solid", "hospital_stair_landing"]), 0.0)


func _steps(start: Vector3, end: Vector3, width: float) -> void:
	var horiz := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var run_len := horiz.length()
	if run_len < 0.1:
		return
	var dir := horiz / run_len
	var along_x := absf(dir.x) > absf(dir.z)
	for tread in 14:
		var run_c := (float(tread) + 0.5) * 0.31
		var top_y := start.y + float(tread + 1) * 0.14
		var pos := Vector3(start.x, top_y + 0.02, start.z) + dir * run_c
		var tread_size := Vector3(0.31, 0.03, width * 0.9) if along_x else Vector3(width * 0.9, 0.03, 0.31)
		_visual_only(pos, tread_size, mats["step"])
	for riser in 15:
		var run_at := float(riser) * 0.31
		var mid_y := start.y + (float(riser) + 0.5) * 0.14
		var riser_pos := Vector3(start.x, mid_y, start.z) + dir * run_at
		var riser_size := Vector3(0.03, 0.14, width * 0.9) if along_x else Vector3(width * 0.9, 0.14, 0.03)
		_visual_only(riser_pos, riser_size, mats["step"])


func _room(x0: float, z0: float, x1: float, z1: float, west: Array[Dictionary], east: Array[Dictionary], north: Array[Dictionary], south: Array[Dictionary]) -> void:
	_queue_wall("z", x0, z0, z1, west)
	_queue_wall("z", x1, z0, z1, east)
	_queue_wall("x", z0, x0, x1, north)
	_queue_wall("x", z1, x0, x1, south)


func _queue_wall(axis: String, fixed: float, a: float, b: float, openings: Array[Dictionary]) -> void:
	var lo := minf(a, b)
	var hi := maxf(a, b)
	var key := "%s|%.3f|%.3f|%.3f" % [axis, fixed, lo, hi]
	if not _walls.has(key):
		_walls[key] = {"axis": axis, "fixed": fixed, "lo": lo, "hi": hi, "openings": []}
	var record: Dictionary = _walls[key]
	var bucket: Array = record["openings"]
	for opening: Dictionary in openings:
		bucket.append(opening)


func _flush_walls() -> void:
	for key: Variant in _walls.keys():
		var record: Dictionary = _walls[key]
		var axis := str(record["axis"])
		var fixed := _shift_circulation(axis, float(record["fixed"]))
		var openings: Array[Dictionary] = []
		var seen := {}
		for opening: Dictionary in record["openings"]:
			var sig := "%s|%.2f|%.2f" % [str(opening["kind"]), float(opening["at"]), float(opening["width"])]
			if seen.has(sig):
				continue
			seen[sig] = true
			openings.append(opening)
		_emit_span_with_openings(axis, fixed, float(record["lo"]), float(record["hi"]), openings, WardHospitalLayout.WALL_THICKNESS)


func _shift_circulation(axis: String, fixed: float) -> float:
	if axis != "z":
		return fixed
	if is_equal_approx(fixed, 2.0):
		return 2.1
	if is_equal_approx(fixed, -2.0):
		return -2.1
	if is_equal_approx(fixed, -13.0):
		return -13.1
	if is_equal_approx(fixed, -10.0):
		return -9.9
	if is_equal_approx(fixed, 10.0):
		return 9.9
	if is_equal_approx(fixed, 13.0):
		return 13.1
	return fixed


func _emit_fixed_wall(axis: String, fixed: float, a: float, b: float, openings: Array[Dictionary], thickness: float) -> void:
	_emit_span_with_openings(axis, fixed, minf(a, b), maxf(a, b), openings, thickness)


func _emit_span_with_openings(axis: String, fixed: float, lo: float, hi: float, openings: Array[Dictionary], thickness: float) -> void:
	var y0 := floor_y
	var y1 := floor_y + WardHospitalLayout.CEILING_HEIGHT
	var groups := _groups(["hospital_solid", "hospital_wall"])
	var ordered: Array[Dictionary] = openings.duplicate()
	ordered.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return float(left["at"]) < float(right["at"]))
	var cursor := lo
	for opening: Dictionary in ordered:
		var width := float(opening["width"])
		var at := float(opening["at"])
		var open_lo := maxf(lo, at - width * 0.5)
		var open_hi := minf(hi, at + width * 0.5)
		if open_hi - open_lo < 0.05:
			continue
		_span(axis, fixed, cursor, open_lo, y0, y1, mats["wall"], groups, thickness)
		var open_h := float(opening["height"])
		var sill := float(opening["sill"])
		var kind := str(opening["kind"])
		if sill > 0.02:
			_span(axis, fixed, open_lo, open_hi, y0, y0 + sill, mats["wall"], groups, thickness)
		if y0 + open_h < y1 - 0.02:
			_span(axis, fixed, open_lo, open_hi, y0 + open_h, y1, mats["wall"], groups, thickness)
		if kind == "glass" or kind == "frost":
			var glass_mat: Material = mats["frost"] if kind == "frost" else mats["glass"]
			_span(axis, fixed, open_lo, open_hi, y0 + sill, y0 + sill + open_h, glass_mat, groups, 0.06)
		elif kind == "door" or kind == "entrance":
			_door_leaf(axis, fixed, (open_lo + open_hi) * 0.5, open_hi - open_lo, open_h)
		cursor = open_hi
	_span(axis, fixed, cursor, hi, y0, y1, mats["wall"], groups, thickness)


func _door_leaf(axis: String, fixed: float, at: float, width: float, height: float) -> void:
	var center := Vector3(fixed, floor_y + height * 0.5, at) if axis == "x" else Vector3(at, floor_y + height * 0.5, fixed)
	var size := Vector3(width * 0.96, height * 0.96, 0.04) if axis == "x" else Vector3(0.04, height * 0.96, width * 0.96)
	_visual_only(center, size, mats["door"])


func _span(axis: String, fixed: float, c0: float, c1: float, y0: float, y1: float, mat: Material, groups: PackedStringArray, thickness: float) -> void:
	if c1 - c0 < 0.04 or y1 - y0 < 0.04:
		return
	var cursor := c0
	while cursor < c1 - 0.001:
		var nxt := minf(cursor + 4.0, c1)
		var center := Vector3((cursor + nxt) * 0.5, (y0 + y1) * 0.5, fixed) if axis == "x" else Vector3(fixed, (y0 + y1) * 0.5, (cursor + nxt) * 0.5)
		var size := Vector3(nxt - cursor, y1 - y0, thickness) if axis == "x" else Vector3(thickness, y1 - y0, nxt - cursor)
		_solid(center, size, mat, groups, 0.0)
		cursor = nxt


func _solid(center: Vector3, size: Vector3, mat: Material, groups: PackedStringArray, _yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = _next_name("Solid")
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("box_size", size)
	for group_name: String in groups:
		body.add_to_group(group_name)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Visual"
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	body.add_child(mesh_instance)
	host.add_child(body)
	return body


func _visual_only(center: Vector3, size: Vector3, mat: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = _next_name("Visual")
	mesh_instance.position = center
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	host.add_child(mesh_instance)


func _opening(at: float, width: float, height: float, sill: float, kind: String) -> Dictionary:
	return {"at": at, "width": width, "height": height, "sill": sill, "kind": kind}


func _one(opening: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	items.append(opening)
	return items


func _groups(names: Array) -> PackedStringArray:
	var packed := PackedStringArray()
	for entry: Variant in names:
		packed.append(str(entry))
	return packed


func _next_name(prefix: String) -> String:
	_serial += 1
	return "%s_%04d" % [prefix, _serial]
