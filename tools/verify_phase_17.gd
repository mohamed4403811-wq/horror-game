extends SceneTree
## Headless Phase 17 horror-director integration checks.

const FLOOR_SCENES: Array[Dictionary] = [
	{"path": "res://scenes/hospital/floor_b1.tscn", "id": "B1"},
	{"path": "res://scenes/hospital/floor_1f.tscn", "id": "1F"},
	{"path": "res://scenes/hospital/floor_2f.tscn", "id": "2F"},
	{"path": "res://scenes/hospital/floor_3f.tscn", "id": "3F"},
]
const ROOM_IDS: PackedStringArray = [
	"1F_RECEPTION", "1F_SECURITY", "1F_CLINICS", "1F_ADMISSION_RECORDS",
	"B1_GENERATOR_ROOM", "B1_BOILER", "B1_MAINTENANCE", "B1_MORGUE",
	"2F_WARD9", "2F_NURSE_STATION", "2F_DR_HASSAN_OFFICE", "2F_LINEN_SUPPLY",
	"3F_XRAY", "3F_OPERATING_ROOM", "3F_ISOLATION", "3F_RECOVERY",
]
const EVIDENCE_ANCHORS: Dictionary = {
	"note_1": Vector3(6.40, 0.92, 14.20),
	"note_2": Vector3(-15.50, 5.02, 17.00),
	"note_3": Vector3(15.50, 5.02, -15.50),
	"note_4": Vector3(7.00, -3.38, 18.00),
	"shift_schedule": Vector3(22.00, 0.94, -14.00),
	"camera_gap": Vector3(-24.00, 0.92, 17.00),
	"doctor_signature": Vector3(-26.00, 5.05, 11.50),
	"electric_plan": Vector3(-23.00, -3.38, -14.00),
}
const PROGRESS_IDS: PackedStringArray = [
	"PROG_01", "PROG_02", "PROG_03", "PROG_04", "PROG_05", "PROG_06", "PROG_07", "PROG_08",
]
const BUSES: PackedStringArray = ["Master", "Ambience", "LoreTape", "EventVoice", "EventSFX", "UI", "SFX", "SFX_Scare"]

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var orphan_baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check_wiring()
	_check_player_text()
	var holder := Node3D.new()
	holder.name = "Phase17Rig"
	root.add_child(holder)
	for spec: Dictionary in FLOOR_SCENES:
		var packed := load(str(spec["path"])) as PackedScene
		if packed == null:
			_fail("missing floor %s" % str(spec["path"]))
			continue
		holder.add_child(packed.instantiate())
	for _frame in 4:
		await process_frame
	if _failures.is_empty():
		_check_rooms()
		_check_anchors(holder)
		_check_scares(holder)
		await _check_gaslight(holder)
	holder.free()
	for _frame in 4:
		await process_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > orphan_baseline:
		_fail("ObjectDB orphan nodes %d > baseline %d" % [orphans, orphan_baseline])
	_check_tracked_uids()
	_finish()


func _check_wiring() -> void:
	var autoload := str(ProjectSettings.get_setting("autoload/HorrorDirector", ""))
	if not autoload.contains("horror_director.gd"):
		_fail("HorrorDirector autoload missing")
	var director := root.get_node_or_null(^"HorrorDirector")
	if director == null:
		_fail("HorrorDirector node missing")
	elif not director.has_method(&"reset_case") or not director.has_method(&"try_gaslight"):
		_fail("HorrorDirector API missing")
	for bus_name: String in BUSES:
		if AudioServer.get_bus_index(bus_name) < 0:
			_fail("audio bus missing %s" % bus_name)
	if not ResourceLoader.exists("res://scripts/scare_trigger.gd"):
		_fail("legacy scare_trigger.gd was removed")
	if not ResourceLoader.exists("res://scripts/horror_scare_trigger.gd"):
		_fail("horror_scare_trigger.gd missing")
	if not FileAccess.file_exists("res://docs/ward9_narrative.md"):
		_fail("narrative doc missing")
	var settings := root.get_node_or_null(^"SettingsManager")
	if settings == null or not settings.has_method(&"set_reduced_sudden_audio"):
		_fail("SettingsManager.set_reduced_sudden_audio missing")
	elif director != null:
		settings.call(&"set_reduced_sudden_audio", true)
		if bool(director.get(&"reduced_sudden_audio")) != true:
			_fail("reduced_sudden_audio did not propagate")
		settings.call(&"set_reduced_sudden_audio", false)
		if bool(director.get(&"reduced_sudden_audio")) != false:
			_fail("reduced_sudden_audio did not clear")


func _check_player_text() -> void:
	var files: PackedStringArray = [
		"res://scripts/lang.gd",
		"res://scripts/case_journal.gd",
		"res://scripts/ending_screen.gd",
		"res://scripts/investigation_manager.gd",
		"res://scripts/main_menu.gd",
		"res://scripts/s09_strings.gd",
		"res://HOW_TO_PLAY_WARD9.txt",
		"res://README.md",
	]
	var banned: PackedStringArray = ["monster", "chase", "hiding", "hide in", "اختب", "وحش", "مطارد", "يصطاد"]
	for path: String in files:
		var text := FileAccess.get_file_as_string(path)
		if path.ends_with("lang.gd"):
			text = text.replace("hiding_hint", "hint_key")
		var lowered := text.to_lower()
		for word: String in banned:
			if lowered.contains(word) or text.contains(word):
				_fail("player-facing text still has '%s' in %s" % [word, path])
				break


func _check_rooms() -> void:
	var found: Dictionary = {}
	for zone: Node in get_nodes_in_group("hospital_horror_zone"):
		found[str(zone.get("room_id"))] = true
	for room_id: String in ROOM_IDS:
		if not found.has(room_id):
			_fail("room_id missing %s" % room_id)


func _check_anchors(holder: Node) -> void:
	var evidence_found: Dictionary = {}
	for marker: Node in get_nodes_in_group("hospital_evidence_anchor"):
		var evidence_id := str(marker.get_meta("evidence_id", ""))
		evidence_found[evidence_id] = marker
		if not (marker is Marker3D):
			_fail("evidence anchor %s is not a marker" % evidence_id)
			continue
		var expected: Vector3 = EVIDENCE_ANCHORS[evidence_id]
		if (marker as Node3D).global_position.distance_to(expected) > 0.02:
			_fail("evidence anchor %s at %s" % [evidence_id, (marker as Node3D).global_position])
	if evidence_found.size() != 8:
		_fail("evidence anchors %d != 8" % evidence_found.size())
	var progress_found: Dictionary = {}
	for marker: Node in get_nodes_in_group("hospital_progress_anchor"):
		var progress_id := str(marker.get_meta("progress_id", ""))
		progress_found[progress_id] = marker
	for progress_id: String in PROGRESS_IDS:
		if not progress_found.has(progress_id):
			_fail("progress anchor missing %s" % progress_id)
	var prog_08 := holder.find_child("ProgressAnchor_PROG_08", true, false) as Marker3D
	if prog_08 == null:
		_fail("PROG_08 missing")
	elif prog_08.global_position.distance_to(Vector3(-20.00, -2.65, 13.92)) > 0.02:
		_fail("PROG_08 at %s" % prog_08.global_position)
	if get_nodes_in_group("hospital_scare_anchor").size() != 36:
		_fail("scare anchors drifted from 36")


func _check_scares(holder: Node) -> void:
	var triggers: Array = get_nodes_in_group("hospital_horror_scare")
	if triggers.size() != 12:
		_fail("horror scare triggers %d != 12" % triggers.size())
	for node: Node in triggers:
		var volume := float(node.get("base_volume_db"))
		if volume < -24.0 or volume > -3.0:
			_fail("base_volume_db out of range on %s" % node.name)
		var presentation := node.get_node_or_null("Presentation")
		if presentation == null:
			_fail("presentation missing on %s" % node.name)
			continue
		var scare_id := StringName(str(node.get("scare_id")))
		var payloads: Variant = presentation.get("payloads")
		if not (payloads is Dictionary) or not (payloads as Dictionary).has(scare_id):
			_fail("scare payload missing %s" % scare_id)
	var xray := holder.find_child("GL_3F_01", true, false) as MeshInstance3D
	if xray == null:
		_fail("GL_3F_01 missing")
	elif absf(xray.global_position.y - 10.10) > 0.02:
		_fail("GL_3F_01 height %s" % xray.global_position.y)
	elif xray.material_override is ShaderMaterial:
		var material := xray.material_override as ShaderMaterial
		if material.shader == null or not str(material.shader.resource_path).contains("xray_lightbox"):
			_fail("GL_3F_01 is not using xray_lightbox")
	else:
		_fail("GL_3F_01 has no shader material")
	var director_src := FileAccess.get_file_as_string("res://scripts/horror_director.gd")
	var builder_src := FileAccess.get_file_as_string("res://scripts/hospital_builder.gd")
	if director_src.contains("xray_alt") or builder_src.contains("xray_alt"):
		_fail("external xray_alt image is still referenced")


func _check_gaslight(holder: Node) -> void:
	var director := root.get_node_or_null(^"HorrorDirector")
	if director == null:
		_fail("director missing during gaslight")
		return
	director.call(&"reset_case", 17)
	director.set(&"_active_time", 2400.0)
	director.call(&"set_floor", &"3F")
	if int(director.call(&"get_stage")) < 3:
		_fail("stage %s never reached 3" % str(director.call(&"get_stage")))
		return
	var evidence_before := _anchor_positions("hospital_evidence_anchor")
	var progress_before := _anchor_positions("hospital_progress_anchor")
	var nudge := holder.find_child("GL_1F_01", true, false) as MeshInstance3D
	var xray := holder.find_child("GL_3F_01", true, false) as MeshInstance3D
	if nudge == null or xray == null:
		_fail("gaslight meshes missing")
		return
	var nudge_before := nudge.global_position
	var xray_before_y := xray.global_position.y
	_visit(director, &"1F_RECEPTION")
	var first := StringName(str(director.call(&"try_gaslight", &"1F_RECEPTION", _one(&"GL_1F_01"))))
	if first != &"GL_1F_01":
		_fail("try_gaslight returned %s" % first)
	var second := StringName(str(director.call(&"try_gaslight", &"1F_RECEPTION", _one(&"GL_1F_01"))))
	if second != &"":
		_fail("gaslight repeated inside one visit: %s" % second)
	if nudge.global_position.distance_to(nudge_before) < 0.05:
		_fail("gaslight did not move GL_1F_01")
	_visit(director, &"3F_XRAY")
	var revealed := StringName(str(director.call(&"try_gaslight", &"3F_XRAY", _one(&"GL_3F_01"))))
	if revealed != &"GL_3F_01":
		_fail("GL_3F_01 was not applied (%s)" % revealed)
	var scale_was := Engine.time_scale
	Engine.time_scale = 12.0
	var started := Time.get_ticks_msec()
	var revealed_value := 0.0
	while Time.get_ticks_msec() - started < 400:
		await process_frame
		var material := xray.material_override as ShaderMaterial
		if material != null:
			revealed_value = float(material.get_shader_parameter(&"anomaly_reveal"))
		if revealed_value > 0.45:
			break
	Engine.time_scale = scale_was
	if revealed_value <= 0.45:
		_fail("anomaly_reveal did not animate (%s)" % revealed_value)
	if absf(xray.global_position.y - 10.10) > 0.02:
		_fail("GL_3F_01 left Y = 10.10")
	var missing_node := holder.find_child("GL_1F_03", true, false)
	if missing_node != null:
		missing_node.free()
	_visit(director, &"1F_CLINICS")
	var skipped := StringName(str(director.call(&"try_gaslight", &"1F_CLINICS", _one(&"GL_1F_03"))))
	if skipped != &"":
		_fail("missing target was not skipped (%s)" % skipped)
	if not _same_positions(evidence_before, "hospital_evidence_anchor") or not _same_positions(progress_before, "hospital_progress_anchor"):
		_fail("gaslight moved evidence or progress anchors")
	director.call(&"reset_case", 17)
	if nudge.global_position.distance_to(nudge_before) > 0.02:
		_fail("gaslight did not restore GL_1F_01")
	var restored := xray.material_override as ShaderMaterial
	var restored_value := float(restored.get_shader_parameter(&"anomaly_reveal")) if restored != null else -1.0
	if restored_value > 0.01:
		_fail("anomaly_reveal was not restored (%s)" % restored_value)
	if absf(xray_before_y - 10.10) > 0.02 or absf(xray.global_position.y - 10.10) > 0.02:
		_fail("GL_3F_01 height changed across restore")
	director.set(&"_active_time", 2400.0)
	director.call(&"set_floor", &"3F")
	_visit(director, &"1F_RECEPTION")
	var again := StringName(str(director.call(&"try_gaslight", &"1F_RECEPTION", _one(&"GL_1F_01"))))
	if again != &"GL_1F_01":
		_fail("gaslight did not re-arm after reset_case")
	director.call(&"reset_case", 17)


func _one(change_id: StringName) -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.append(change_id)
	return ids


func _visit(director: Node, room_id: StringName) -> void:
	director.call(&"enter_room", room_id)
	director.call(&"leave_room", room_id)
	director.call(&"enter_room", room_id)


func _anchor_positions(group_name: String) -> Dictionary:
	var found: Dictionary = {}
	for marker: Node in get_nodes_in_group(group_name):
		if marker is Node3D:
			found[marker.name] = (marker as Node3D).global_position
	return found


func _same_positions(before: Dictionary, group_name: String) -> bool:
	var after := _anchor_positions(group_name)
	for key: Variant in before.keys():
		if not after.has(key):
			return false
		var left: Vector3 = before[key]
		var right: Vector3 = after[key]
		if left.distance_to(right) > 0.001:
			return false
	return true


func _check_tracked_uids() -> void:
	var output: Array = []
	var result := OS.execute("git", PackedStringArray(["ls-files", "*.uid"]), output, true)
	if result == 0 and output.size() > 0:
		for line: Variant in output:
			var text := str(line).strip_edges()
			if not text.is_empty():
				_fail("tracked stray uid: %s" % text)


func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL: ", message)


func _finish() -> void:
	if _failures.is_empty():
		print("PHASE17_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	print("PHASE17_FAIL")
	quit(1)
