extends SceneTree

const MAIN_SCENE := "res://scenes/main.tscn"

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var orphan_baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var shader_paths: PackedStringArray = PackedStringArray([
		"res://assets/materials/shaders/hospital_floor_tile.gdshader",
		"res://assets/materials/shaders/hospital_wall_triplanar.gdshader",
		"res://assets/materials/shaders/flashlight_lens.gdshader",
	])
	for shader_path: String in shader_paths:
		if not ResourceLoader.exists(shader_path):
			_fail("missing shader %s" % shader_path)
			continue
		var shader: Shader = load(shader_path) as Shader
		if shader == null:
			_fail("shader failed to load %s" % shader_path)
			continue
		var material := ShaderMaterial.new()
		material.shader = shader

	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	if main_packed == null:
		_fail("missing main scene")
		_finish()
		return
	var main := main_packed.instantiate()
	root.add_child(main)
	await process_frame

	var environment_node := main.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if environment_node == null or environment_node.environment == null:
		_fail("WorldEnvironment missing")
	elif int(environment_node.environment.tonemap_mode) != 3:
		_fail("WorldEnvironment is not AGX")

	var player := main.find_child("Player", true, false) as CharacterBody3D
	if player == null:
		_fail("Player missing")
	else:
		var lens := player.find_child("FlashlightLens", true, false) as MeshInstance3D
		if lens == null or lens.mesh == null:
			_fail("flashlight lens mesh missing")
		var spot := player.find_child("SpotLight3D", true, false) as SpotLight3D
		if spot == null:
			_fail("flashlight SpotLight3D missing")

	var fixtures: Array[Node] = main.find_children("*", "Node3D", true, false)
	var fixture_count := 0
	var animation_count := 0
	for node: Node in fixtures:
		if node.is_in_group("phase16c_scare_fixture"):
			fixture_count += 1
			var animation := node.find_child("ScareAnimation", true, false) as AnimationPlayer
			if animation != null:
				animation_count += 1
	if fixture_count != 5:
		_fail("scare fixtures %d != 5" % fixture_count)
	if animation_count != 5:
		_fail("scare animation players %d != 5" % animation_count)

	var scare_names: PackedStringArray = PackedStringArray([
		"metallic_knock", "muffled_glass_tap", "distant_pipe_clang",
		"cctv_static_burst", "nurse_bell_chime", "fluorescent_hum",
		"cold_hospital_ambience",
	])
	for scare_name: String in scare_names:
		var path := "res://assets/audio/scares/%s.wav" % scare_name
		if not ResourceLoader.exists(path):
			_fail("missing wav %s" % scare_name)
			continue
		var stream: AudioStreamWAV = load(path) as AudioStreamWAV
		if stream == null:
			_fail("invalid AudioStreamWAV %s" % scare_name)

	var manifest: Array[String] = [
		"SC_1F_01", "SC_1F_02", "SC_1F_03", "SC_B1_01", "SC_B1_02", "SC_S09_01",
		"SC_2F_01", "SC_2F_02", "SC_2F_03", "SC_3F_01", "SC_3F_02", "SC_3F_03",
	]
	for scare_id: String in manifest:
		var wav_path := "res://assets/audio/scares/%s.wav" % scare_id
		if not ResourceLoader.exists(wav_path):
			_fail("missing scare wav %s" % scare_id)
		elif load(wav_path) as AudioStreamWAV == null:
			_fail("invalid scare wav %s" % scare_id)

	main.queue_free()
	await process_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > orphan_baseline:
		_fail("ObjectDB orphan nodes %d > baseline %d" % [orphans, orphan_baseline])
	_check_tracked_uids()
	_finish()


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


func _finish() -> void:
	if _failures.is_empty():
		print("PHASE16C_OK")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		print("PHASE16C_FAIL")
		quit(1)
