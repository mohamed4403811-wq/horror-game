extends SceneTree
## Headless Phase 11 checks for optional HD wiring and visual effects.

const PROP_SCENES: PackedStringArray = [
	"res://scenes/props/doctor_office.tscn",
	"res://scenes/props/electrical_panel_s09.tscn",
	"res://scenes/props/exam_bed.tscn",
	"res://scenes/props/hospital_gurney.tscn",
	"res://scenes/props/instrument_trolley.tscn",
	"res://scenes/props/iv_stand.tscn",
	"res://scenes/props/nurse_station.tscn",
	"res://scenes/props/overturned_guard_chair.tscn",
	"res://scenes/props/security_console.tscn",
	"res://scenes/props/shift_roster_board.tscn",
]
const SHADERS: PackedStringArray = [
	"res://shaders/crt_cctv.gdshader",
	"res://shaders/wet_puddle_floor.gdshader",
	"res://shaders/psych_tension_overlay.gdshader",
]
const HD_ASSET_LOADER := preload("res://scripts/hd_asset_loader.gd")

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_source_parsing()
	_check_prop_scenes()
	_check_menu_credit()
	if _failures.is_empty():
		await _check_main_scene()
	if _failures.is_empty():
		print("PHASE11_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		print("PHASE11_FAIL: ", failure)
	quit(1)


func _fail(message: String) -> void:
	_failures.append(message)


func _check_source_parsing() -> void:
	var paths: Array[String] = [
		"res://scenes/main_menu.tscn",
		"res://scenes/main.tscn",
	]
	_collect_gd_paths("res://scripts", paths)
	_collect_gd_paths("res://tools", paths)
	for path: String in paths:
		var resource: Resource = ResourceLoader.load(path)
		if resource == null:
			_fail("failed to load %s" % path)
		elif path.ends_with(".gd"):
			var script := resource as GDScript
			if script == null or not script.can_instantiate():
				_fail("script failed to compile: %s" % path)
	for shader_path: String in SHADERS:
		var shader_resource: Resource = ResourceLoader.load(shader_path)
		if not (shader_resource is Shader):
			_fail("shader failed to load: %s" % shader_path)


func _collect_gd_paths(directory_path: String, paths: Array[String]) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		_fail("failed to open source directory: %s" % directory_path)
		return
	directory.list_dir_begin()
	var entry: String = directory.get_next()
	while not entry.is_empty():
		var entry_path: String = directory_path.path_join(entry)
		if directory.current_is_dir():
			_collect_gd_paths(entry_path, paths)
		elif entry.ends_with(".gd"):
			paths.append(entry_path)
		entry = directory.get_next()
	directory.list_dir_end()


func _check_prop_scenes() -> void:
	for scene_path: String in PROP_SCENES:
		var resource: Resource = ResourceLoader.load(scene_path)
		var packed := resource as PackedScene
		if packed == null:
			_fail("prop scene failed to load: %s" % scene_path)
			continue
		var instance := packed.instantiate()
		var root := instance as Node3D
		if root == null:
			_fail("prop root is not Node3D: %s" % scene_path)
			instance.free()
			continue
		var mount_script := root.get_script() as Script
		if mount_script == null or mount_script.resource_path != "res://scripts/hd_prop_mount.gd":
			_fail("prop mount script missing: %s" % scene_path)
		if str(root.get("prop_id")).is_empty():
			_fail("empty HD prop_id: %s" % scene_path)
		var target_height := float(root.get("target_height"))
		if target_height <= 0.0:
			_fail("invalid target_height: %s" % scene_path)
		var boxes: Array[AABB] = []
		HD_ASSET_LOADER._collect_bounds(root, Transform3D.IDENTITY, boxes)
		if not boxes.is_empty():
			var bounds := boxes[0]
			for box_index in range(1, boxes.size()):
				bounds = bounds.merge(boxes[box_index])
			if absf(bounds.size.y - target_height) > 0.03:
				_fail("target_height does not match procedural bounds: %s" % scene_path)
		instance.free()


func _check_menu_credit() -> void:
	var packed := ResourceLoader.load("res://scenes/main_menu.tscn") as PackedScene
	if packed == null:
		_fail("main menu failed to load")
		return
	var menu := packed.instantiate()
	var credit := menu.get_node_or_null("PolyHavenCredit") as Label
	if credit == null or credit.text != "Powered by Poly Haven":
		_fail("Poly Haven credit missing from main_menu.tscn")
	menu.free()


func _check_main_scene() -> void:
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("main scene failed to load")
		return
	var main := packed.instantiate() as Node3D
	if main == null:
		_fail("main scene root is not Node3D")
		return
	root.add_child(main)
	await process_frame
	await process_frame

	var monster := main.get_node_or_null("Monster")
	if monster == null or bool(monster.get("monster_enabled")):
		_fail("monster must remain disabled")
	var console := main.get_node_or_null("HospitalProps/SecurityConsole")
	if console == null:
		_fail("security console missing")
	else:
		_check_console(console)
	_check_keep_node(main, "HospitalProps/DoctorOffice/DeskLampLight")
	_check_keep_node(main, "HospitalProps/ElectricalPanelS09/IndicatorGlow")
	_check_keep_node(main, "HospitalProps/ElectricalPanelS09/Led0")
	_check_keep_node(main, "HospitalProps/ElectricalPanelS09/Led1")
	_check_roomtone_audio(main)
	_check_floor_shader(main)
	_check_tension_overlay(main)
	_check_quality_presets(main)
	await _check_event_effects(main)
	var director := main.get_node_or_null("PsychHorrorDirector")
	if director != null:
		director.call("_reset_run_state")
	_stop_audio_players(main)
	main.free()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout


func _stop_audio_players(node: Node) -> void:
	if node is AudioStreamPlayer:
		var player := node as AudioStreamPlayer
		player.stop()
		player.stream = null
	elif node is AudioStreamPlayer3D:
		var player_3d := node as AudioStreamPlayer3D
		player_3d.stop()
		player_3d.stream = null
	for child: Node in node.get_children():
		_stop_audio_players(child)


func _check_console(console: Node) -> void:
	var seeds: Array[float] = []
	var materials: Array[ShaderMaterial] = []
	for index in range(3):
		var screen := console.get_node_or_null("Screen%d" % index) as MeshInstance3D
		if screen == null:
			_fail("Screen%d missing from security console" % index)
			continue
		if not screen.is_in_group("hd_keep"):
			_fail("Screen%d groups: %s" % [index, str(screen.get_groups())])
			continue
		var material := screen.material_override as ShaderMaterial
		if material == null or material.shader == null or material.shader.resource_path != SHADERS[0]:
			_fail("Screen%d missing crt_cctv shader" % index)
			continue
		materials.append(material)
		seeds.append(float(material.get_shader_parameter("seed")))
	if materials.size() != 3:
		return
	if materials[0] == materials[1] or materials[0] == materials[2] or materials[1] == materials[2]:
		_fail("CRT screens must use unique ShaderMaterials")
	if seeds[0] == seeds[1] or seeds[0] == seeds[2] or seeds[1] == seeds[2]:
		_fail("CRT screen seeds are not distinct")
	var glow := console.get_node_or_null("MonitorGlow")
	if glow == null or not glow.is_in_group("hd_keep"):
		_fail("MonitorGlow missing from hd_keep")


func _check_keep_node(main: Node, node_path: String) -> void:
	var node := main.get_node_or_null(node_path)
	if node == null:
		_fail("%s does not resolve" % node_path)
	elif not node.is_in_group("hd_keep"):
		_fail("%s groups: %s" % [node_path, str(node.get_groups())])


func _check_roomtone_audio(main: Node) -> void:
	var player := main.get_node_or_null("Player")
	var ambience := player.get("_ambience_player") as AudioStreamPlayer if player != null else null
	if ambience == null or ambience.stream == null:
		_fail("main ward ambience player did not initialize")
		return
	if AudioServer.get_bus_index("Ambience") >= 0 and ambience.bus != "Ambience":
		_fail("main ward ambience is not routed to the Ambience bus")
	var hd_path := "res://assets/hd/audio/ward_roomtone_hq.wav"
	var hd_stream := ResourceLoader.load(hd_path) as AudioStream if ResourceLoader.exists(hd_path) else null
	if hd_stream != null:
		if ambience.stream != hd_stream or not is_equal_approx(ambience.volume_db, -22.0):
			_fail("HD room tone was not selected and attenuated to -22 dB")
	elif not is_equal_approx(ambience.volume_db, -14.0):
		_fail("fallback ambience volume changed without an HD room tone")


func _check_floor_shader(main: Node) -> void:
	var corridor := main.get_node_or_null("Corridor")
	if corridor == null:
		_fail("corridor missing")
		return
	for floor_name: String in ["FloorWest", "FloorNorth", "FloorSecurity", "FloorEast", "FloorSouth"]:
		var floor := corridor.get_node_or_null(floor_name) as CSGBox3D
		var material := floor.material_override as ShaderMaterial if floor != null else null
		if material == null or material.shader == null or material.shader.resource_path != SHADERS[1]:
			_fail("%s missing wet floor shader" % floor_name)


func _check_tension_overlay(main: Node) -> void:
	var director := main.get_node_or_null("PsychHorrorDirector")
	if director == null:
		_fail("PsychHorrorDirector missing")
		return
	var layer := director.get_node_or_null("PsychTensionLayer") as CanvasLayer
	var overlay := director.get_node_or_null("PsychTensionLayer/PsychTensionOverlay") as ColorRect
	if layer == null or layer.layer >= 50 or overlay == null:
		_fail("tension overlay missing or above subtitles")
		return
	var hud := main.get_node_or_null("Player/HUD") as CanvasLayer
	if hud == null or layer.layer >= hud.layer:
		_fail("tension overlay is not below the HUD")
	if overlay.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_fail("tension overlay intercepts mouse input")
	var material := overlay.material as ShaderMaterial
	if material == null or material.shader == null or material.shader.resource_path != SHADERS[2]:
		_fail("tension overlay shader missing")
	elif not is_zero_approx(float(material.get_shader_parameter("tension_level"))):
		_fail("tension overlay did not start at zero")


func _check_quality_presets(main: Node) -> void:
	var env_node := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		_fail("WorldEnvironment missing")
		return
	var environment := env_node.environment
	var settings_manager := root.get_node_or_null("SettingsManager")
	if settings_manager == null:
		_fail("SettingsManager autoload missing")
		return
	var original_quality: int = int(settings_manager.get("quality"))
	settings_manager.call("set_quality", 0)
	if environment.glow_enabled or environment.ssao_enabled or environment.ssil_enabled or environment.volumetric_fog_enabled or not environment.fog_enabled:
		_fail("quality Low flags are incorrect")
	settings_manager.call("set_quality", 1)
	var medium_glow_intensity := environment.glow_intensity
	if not environment.glow_enabled or environment.ssao_enabled or environment.ssil_enabled or environment.volumetric_fog_enabled:
		_fail("quality Medium flags are incorrect")
	settings_manager.call("set_quality", 2)
	var high_glow_intensity := environment.glow_intensity
	var high_ssao_intensity := environment.ssao_intensity
	var high_volumetric_density := environment.volumetric_fog_density
	if not environment.glow_enabled or not environment.ssao_enabled or not environment.ssil_enabled or not environment.volumetric_fog_enabled:
		_fail("quality High flags are incorrect")
	if not is_equal_approx(medium_glow_intensity, high_glow_intensity * 0.75):
		_fail("quality Medium glow does not scale from baseline")
	settings_manager.call("set_quality", 3)
	if not environment.glow_enabled or not environment.ssao_enabled or not environment.ssil_enabled or not environment.volumetric_fog_enabled:
		_fail("quality Ultra flags are incorrect")
	settings_manager.call("set_quality", 2)
	if not is_equal_approx(environment.glow_intensity, high_glow_intensity) or not is_equal_approx(environment.ssao_intensity, high_ssao_intensity) or not is_equal_approx(environment.volumetric_fog_density, high_volumetric_density):
		_fail("quality settings drifted after cycling")
	settings_manager.call("set_quality", original_quality)


func _check_event_effects(main: Node) -> void:
	var director := main.get_node_or_null("PsychHorrorDirector")
	var console := main.get_node_or_null("HospitalProps/SecurityConsole")
	if director == null or console == null:
		return
	director.call("_start_event", "event_03_cctv")
	for index in range(3):
		var screen := console.get_node("Screen%d" % index) as MeshInstance3D
		var screen_material := screen.material_override as ShaderMaterial
		if screen_material != null and float(screen_material.get_shader_parameter("glitch_intensity")) <= 0.0:
			_fail("Event 03 did not activate Screen%d glitch" % index)
	var silhouette_material := (console.get_node("Screen1") as MeshInstance3D).material_override as ShaderMaterial
	if silhouette_material != null and float(silhouette_material.get_shader_parameter("silhouette_alpha")) <= 0.0:
		_fail("Event 03 did not activate silhouette uniform")
	director.call("_process", 0.8)
	for index in range(3):
		var screen := console.get_node("Screen%d" % index) as MeshInstance3D
		var screen_material_reset := screen.material_override as ShaderMaterial
		if screen_material_reset != null and (not is_zero_approx(float(screen_material_reset.get_shader_parameter("glitch_intensity"))) or not is_zero_approx(float(screen_material_reset.get_shader_parameter("silhouette_alpha")))):
			_fail("Event 03 uniforms did not reset at 0.8s on Screen%d" % index)

	director.call("_reset_run_state")
	director.call("_start_event", "event_01_nurse")
	await create_timer(0.12).timeout
	var layer := director.get_node_or_null("PsychTensionLayer") as CanvasLayer
	var overlay := layer.get_node_or_null("PsychTensionOverlay") as ColorRect if layer != null else null
	var overlay_shader_material := overlay.material as ShaderMaterial if overlay != null else null
	if overlay_shader_material == null or float(overlay_shader_material.get_shader_parameter("tension_level")) <= 0.0:
		var level := float(overlay_shader_material.get_shader_parameter("tension_level")) if overlay_shader_material != null else -1.0
		_fail("event did not raise tension overlay: active=%s modal=%s level=%s" % [str(director.call("active_event_id")), str(director.call("is_modal_interaction_open")), str(level)])
	director.call("_reset_run_state")
	if overlay_shader_material != null and not is_zero_approx(float(overlay_shader_material.get_shader_parameter("tension_level"))):
		_fail("case reset did not clear tension overlay")
	director.call("_start_event", "event_01_nurse")
	await create_timer(0.12).timeout
	paused = true
	director.call("_notification", Node.NOTIFICATION_PAUSED)
	paused = false
	if overlay_shader_material != null and not is_zero_approx(float(overlay_shader_material.get_shader_parameter("tension_level"))):
		_fail("pause/modal did not clear tension overlay")
	director.call("_begin_screen_glitch")
	var screen := console.get_node("Screen0") as MeshInstance3D
	var teardown_material := screen.material_override as ShaderMaterial
	if teardown_material == null or float(teardown_material.get_shader_parameter("glitch_intensity")) <= 0.0:
		_fail("teardown check could not activate CRT shader")
	director.call("_exit_tree")
	if overlay_shader_material != null and not is_zero_approx(float(overlay_shader_material.get_shader_parameter("tension_level"))):
		_fail("tension overlay did not reset on teardown")
	if teardown_material != null and (not is_zero_approx(float(teardown_material.get_shader_parameter("glitch_intensity"))) or not is_zero_approx(float(teardown_material.get_shader_parameter("silhouette_alpha")))):
		_fail("teardown did not reset CRT uniforms")
