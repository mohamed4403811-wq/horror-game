extends SceneTree
## Headless Phase 12 checks. Not part of the shipping gameplay loop.

const Lang = preload("res://scripts/lang.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const BASEMENT_SCENE: String = "res://scenes/basement_s09.tscn"
const ESCAPE_AR: String = "فتحت البوابة وغادرت المستشفى قبل أن تكتمل الصورة. لم تكتب تقريراً، ولم تربط السجلات بالمخطط الذي يقود إلى S-09. ظل المريض 09 متهماً، وظل القطاع المخفي خارج خرائط المستشفى. أُغلقت الأبواب خلفك، لا لأن الحقيقة انكشفت، بل لأنك اخترت الرحيل. وفي أعماق العنبر، بقي السر كما كان: مدفوناً، ومنتظراً."
const ESCAPE_EN: String = "You opened the gate and left the hospital before the picture was complete. You filed no report and never connected the records to the hidden route leading to S-09. Patient 09 remained the accused, while the hidden sector stayed outside the hospital maps. The doors closed behind you—not because the truth had been uncovered, but because you chose to leave. Deep inside the ward, the secret remained buried, waiting."

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_project_flag()
	_check_buses_and_audio()
	_check_escape_copy()
	if _failures.is_empty():
		await _check_scene_structure()
	if _failures.is_empty():
		await _check_quality_presets()
	if _failures.is_empty():
		await _check_door_persistence()
	if _failures.is_empty():
		await _check_round_trips()
	await _silence_and_release()
	if _failures.is_empty():
		print("PHASE12_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		print("PHASE12_FAIL: ", failure)
	quit(1)



func _case() -> Node:
	return root.get_node("InvestigationManager")


func _session() -> Node:
	return root.get_node("BasementSession")


func _silence_and_release() -> void:
	_stop_audio_players(root)
	var scene: Node = current_scene
	if scene != null and is_instance_valid(scene):
		scene.free()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout


func _stop_audio_players(node: Node) -> void:
	if node is AudioStreamPlayer3D:
		var player_3d: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		player_3d.stop()
		player_3d.stream = null
	elif node is AudioStreamPlayer:
		var player: AudioStreamPlayer = node as AudioStreamPlayer
		player.stop()
		player.stream = null
	for child: Node in node.get_children():
		_stop_audio_players(child)


func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL: ", message)


func _check_project_flag() -> void:
	var flag: Variant = ProjectSettings.get_setting("rendering/textures/vram_compression/import_s3tc_bptc", false)
	if flag != true:
		_fail("import_s3tc_bptc is not enabled")


func _check_buses_and_audio() -> void:
	if AudioServer.get_bus_index("Ambience") < 0:
		_fail("Ambience bus missing")
	if AudioServer.get_bus_index("EventSFX") < 0:
		_fail("EventSFX bus missing")
	for path: String in ["res://assets/audio/events/s09_iron_door.wav", "res://assets/audio/events/basement_water_drip.wav"]:
		if not ResourceLoader.exists(path):
			_fail("missing audio %s" % path)
			continue
		var stream: Resource = ResourceLoader.load(path)
		if not (stream is AudioStream):
			_fail("audio did not load %s" % path)
	var drip: AudioStream = ResourceLoader.load("res://assets/audio/events/basement_water_drip.wav") as AudioStream
	var wav: AudioStreamWAV = drip as AudioStreamWAV
	if wav == null or wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		_fail("basement drip did not import as a looping WAV")


func _check_escape_copy() -> void:
	var previous: bool = bool(_session().get("visited_basement"))
	_session().set("visited_basement", false)
	var calm: Dictionary = _case().call("get_ending_data", "the_escape")
	if str(calm.get("body_ar", "")) != ESCAPE_AR or str(calm.get("body_en", "")) != ESCAPE_EN:
		_fail("default the_escape epilogue drifted")
	if str(calm.get("title_ar", "")) != "الخروج بدون الحقيقة" or str(calm.get("title_en", "")) != "The Escape":
		_fail("the_escape title drifted")
	_session().set("visited_basement", true)
	var variant: Dictionary = _case().call("get_ending_data", "the_escape")
	if str(variant.get("body_ar", "")) == ESCAPE_AR or str(variant.get("body_en", "")) == ESCAPE_EN:
		_fail("visited basement did not change the_escape copy")
	if not str(variant.get("body_en", "")).contains("Sector S-09") or not str(variant.get("body_en", "")).contains("without filing the report"):
		_fail("english S-09 epilogue does not acknowledge the descent")
	if not str(variant.get("body_ar", "")).contains("S-09") or not str(variant.get("body_ar", "")).contains("دون أن تكتب التقرير"):
		_fail("arabic S-09 epilogue does not acknowledge the descent")
	if str(variant.get("title_en", "")) != "The Escape" or str(variant.get("title_ar", "")) != "الخروج بدون الحقيقة":
		_fail("S-09 epilogue changed the ending title")
	var truth: Dictionary = _case().call("get_ending_data", "the_truth")
	if str(truth.get("body_en", "")).contains("without filing the report"):
		_fail("basement visit changed a non-escape ending")
	_session().set("visited_basement", previous)


func _check_scene_structure() -> void:
	var main: Node = _spawn(MAIN_SCENE)
	if main == null:
		return
	await process_frame
	if main.get_node_or_null("WorldEnvironment") == null:
		_fail("main WorldEnvironment missing")
	if main.get_node_or_null("BasementAccessDoor/InteractionArea") == null:
		_fail("basement access area missing")
	if main.get_node_or_null("BasementMainReturnMarker") == null:
		_fail("return marker missing")
	if main.get_node_or_null("Corridor/WallEastInnerNorth") == null or main.get_node_or_null("Corridor/WallEastInnerSouth") == null:
		_fail("east inner wall was not split around the service door")
	if main.get_node_or_null("Corridor/WallEastInner") != null:
		_fail("old WallEastInner is still present")
	_assert_environment(main)
	_free_node(main)

	var basement: Node = _spawn(BASEMENT_SCENE)
	if basement == null:
		return
	await process_frame
	for path: String in [
		"WorldEnvironment",
		"LightmapGI",
		"StaticGeometry/Stairwell",
		"StaticGeometry/Zone1_TransformerCorridor",
		"StaticGeometry/Zone2_HassanOffice",
		"StaticGeometry/Zone3_IsolationCell",
		"Interactables/BasementReturnDoor",
		"Interactables/S09Dossier",
		"Interactables/IsolationWallEngraving",
		"Audio/BasementHum",
		"Audio/ElectricalBuzz",
		"Audio/WaterDrip",
		"Markers/BasementEntryMarker",
		"Player",
	]:
		if basement.get_node_or_null(path) == null:
			_fail("basement missing %s" % path)
	var players: Array[Node] = []
	_collect_named(basement, "Player", players)
	if players.size() != 1:
		_fail("basement player count %d" % players.size())
	if _monster_count(basement) != 0:
		_fail("basement contains a monster")
	var lightmap: LightmapGI = basement.get_node_or_null("LightmapGI") as LightmapGI
	if lightmap == null or not lightmap.directional or lightmap.bounces != 2 or not is_equal_approx(lightmap.texel_scale, 0.75) or int(lightmap.generate_probes_subdiv) != 2 or not lightmap.use_denoiser:
		_fail("LightmapGI baseline is wrong")
	_assert_environment(basement)
	var floor: MeshInstance3D = basement.get_node_or_null("StaticGeometry/Zone1_TransformerCorridor/Zone1_Floor") as MeshInstance3D
	var wet: ShaderMaterial = floor.material_override as ShaderMaterial if floor != null else null
	if wet == null or wet.shader == null or wet.shader.resource_path != "res://shaders/wet_puddle_floor.gdshader":
		_fail("zone 1 floor is not using the wet shader")
	elif not is_equal_approx(float(wet.get_shader_parameter("puddle_coverage")), 0.5) or not is_equal_approx(float(wet.get_shader_parameter("wet_darkening")), 0.35) or not is_equal_approx(float(wet.get_shader_parameter("ripple_strength")), 0.32):
		_fail("wet floor uniforms drifted")
	var screen: MeshInstance3D = basement.get_node_or_null("StaticGeometry/Zone2_HassanOffice/CRTScreen") as MeshInstance3D
	var crt: ShaderMaterial = screen.material_override as ShaderMaterial if screen != null else null
	if crt == null or crt.shader == null or crt.shader.resource_path != "res://shaders/crt_cctv.gdshader":
		_fail("CRT screen shader missing")
	elif not is_equal_approx(float(crt.get_shader_parameter("seed")), 9.0) or not is_equal_approx(float(crt.get_shader_parameter("glitch_intensity")), 0.12) or not is_equal_approx(float(crt.get_shader_parameter("emission_strength")), 0.55):
		_fail("CRT uniforms drifted")
	var dossier: Node = basement.get_node_or_null("Interactables/S09Dossier")
	if dossier == null or not dossier.has_method("is_open") or bool(dossier.call("is_open")):
		_fail("S09Dossier is not a closed reader")
	var label: Label3D = basement.get_node_or_null("Interactables/IsolationWallEngraving/EngravingLabel") as Label3D
	if label == null or not label.text.contains("أنا ما خرجتش من هنا") or not label.text.contains("I NEVER LEFT THIS ROOM"):
		_fail("isolation engraving label missing")
	var hum: AudioStreamPlayer = basement.get_node_or_null("Audio/BasementHum") as AudioStreamPlayer
	var buzz: AudioStreamPlayer3D = basement.get_node_or_null("Audio/ElectricalBuzz") as AudioStreamPlayer3D
	var drip_player: AudioStreamPlayer3D = basement.get_node_or_null("Audio/WaterDrip") as AudioStreamPlayer3D
	if hum == null or hum.bus != "Ambience" or not is_equal_approx(hum.volume_db, -27.0):
		_fail("basement hum bus or level is wrong")
	if buzz == null or buzz.bus != "Ambience" or not is_equal_approx(buzz.volume_db, -30.0) or not is_equal_approx(buzz.max_distance, 7.0):
		_fail("electrical buzz is wrong")
	if drip_player == null or drip_player.bus != "Ambience" or not is_equal_approx(drip_player.volume_db, -18.0) or not is_equal_approx(drip_player.max_distance, 10.0):
		_fail("water drip player is wrong")
	_free_node(basement)


func _check_quality_presets() -> void:
	var settings: Node = root.get_node_or_null("SettingsManager")
	if settings == null:
		_fail("SettingsManager missing")
		return
	var original: int = int(settings.get("quality"))
	for scene_path: String in [MAIN_SCENE, BASEMENT_SCENE]:
		var scene: Node = _spawn(scene_path)
		if scene == null:
			continue
		await process_frame
		var env_node: WorldEnvironment = scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if env_node == null or env_node.environment == null:
			_fail("quality scene has no environment %s" % scene_path)
			_free_node(scene)
			continue
		var environment: Environment = env_node.environment
		settings.call("set_quality", 0)
		if environment.glow_enabled or environment.ssao_enabled or environment.ssil_enabled or environment.volumetric_fog_enabled or not environment.fog_enabled:
			_fail("quality Low flags are incorrect for %s" % scene_path)
		settings.call("set_quality", 1)
		var medium_glow: float = environment.glow_intensity
		if not environment.glow_enabled or environment.ssao_enabled or environment.ssil_enabled or environment.volumetric_fog_enabled:
			_fail("quality Medium flags are incorrect for %s" % scene_path)
		settings.call("set_quality", 2)
		var high_glow: float = environment.glow_intensity
		var high_ssao: float = environment.ssao_intensity
		var high_fog: float = environment.volumetric_fog_density
		if not environment.glow_enabled or not environment.ssao_enabled or not environment.ssil_enabled or not environment.volumetric_fog_enabled:
			_fail("quality High flags are incorrect for %s" % scene_path)
		if not is_equal_approx(medium_glow, high_glow * 0.75):
			_fail("quality Medium glow does not scale for %s" % scene_path)
		settings.call("set_quality", 3)
		if not environment.glow_enabled or not environment.ssao_enabled or not environment.ssil_enabled or not environment.volumetric_fog_enabled:
			_fail("quality Ultra flags are incorrect for %s" % scene_path)
		settings.call("set_quality", 2)
		if not is_equal_approx(environment.glow_intensity, high_glow) or not is_equal_approx(environment.ssao_intensity, high_ssao) or not is_equal_approx(environment.volumetric_fog_density, high_fog):
			_fail("quality settings drifted for %s" % scene_path)
		_free_node(scene)
	settings.call("set_quality", original)


func _check_door_persistence() -> void:
	_case().call("reset_case")
	var packed: PackedScene = ResourceLoader.load(MAIN_SCENE) as PackedScene
	if packed == null:
		_fail("main scene failed to load for the door test")
		return
	var first: Node = packed.instantiate()
	root.add_child(first)
	await process_frame
	var door: Node = first.get_node_or_null("BasementAccessDoor")
	var panel: Node = first.get_node_or_null("Interactables/HiddenSectorPanel")
	if door == null or panel == null:
		_fail("door or panel missing")
		_free_node(first)
		return
	if bool(door.call("is_unlocked")) or bool(panel.call("is_revealed")):
		_fail("basement door started unlocked")
	_case_hidden_sector()
	if bool(door.call("is_unlocked")):
		_fail("deduction alone unlocked the basement door")
	var player: Node3D = first.get_node_or_null("Player") as Node3D
	panel.call("interact", player)
	await process_frame
	if not bool(panel.call("is_revealed")) or not bool(panel.call("is_log_open")):
		_fail("panel reveal did not open")
	panel.call("close_log")
	if not bool(door.call("is_unlocked")) or not bool(_session().get("s09_panel_activated")):
		_fail("panel reveal did not unlock the basement door")
	var led_energy: float = _panel_led_energy(panel)
	if led_energy < 0.4:
		_fail("revealed panel light stayed dim")
	_session().set("preserve_case_on_next_load", true)
	_free_node(first)
	var second: Node = packed.instantiate()
	root.add_child(second)
	await process_frame
	await process_frame
	var door_again: Node = second.get_node_or_null("BasementAccessDoor")
	var panel_again: Node = second.get_node_or_null("Interactables/HiddenSectorPanel")
	if door_again == null or not bool(door_again.call("is_unlocked")):
		_fail("basement unlock did not survive reloading main.tscn")
	if panel_again == null or not bool(panel_again.call("is_revealed")) or _panel_led_energy(panel_again) < 0.4:
		_fail("panel reveal did not survive reloading main.tscn")
	if int(_case().call("get_total_evidence_count")) != 8 or int(_case().call("get_total_deduction_count")) != 3:
		_fail("canonical case counts changed")
	_free_node(second)


func _check_round_trips() -> void:
	await _trip("the_escape", false)
	if not _failures.is_empty():
		return
	await _trip("the_last_recording", false)
	if not _failures.is_empty():
		return
	await _trip("the_truth", false)


func _trip(ending_id: String, _unused: bool) -> void:
	_case().call("reset_case")
	var err: Error = change_scene_to_file(MAIN_SCENE)
	if err != OK:
		_fail("could not open main for %s" % ending_id)
		return
	if not await _wait_for_scene(MAIN_SCENE):
		_fail("main did not become current for %s" % ending_id)
		return
	await process_frame
	_prepare_ending(ending_id)
	var case_id: int = _case().get_instance_id()
	var before: String = var_to_str(_case().call("get_case_snapshot"))
	var main: Node = current_scene
	var player: CharacterBody3D = main.get_node_or_null("Player") as CharacterBody3D
	if player == null:
		_fail("player missing before travel")
		return
	_prime_player(player, true)
	var snap_on: Dictionary = player.call("capture_transition_snapshot")
	player.call("apply_transition_snapshot", {"flashlight_on": false, "battery": 10.0, "stamina": 10.0, "stamina_exhausted": false, "keys_collected": 0, "bottles_count": 0, "case_exit_ready": false, "elapsed_time": 1.0, "player_rotation_y": 0.0, "head_rotation": Vector3.ZERO, "flashlight_pivot_rotation": Vector3.ZERO})
	var light: SpotLight3D = player.get_node_or_null("Head/Camera3D/FlashlightPivot/SpotLight3D") as SpotLight3D
	if light == null or light.visible:
		_fail("flashlight stayed visible when switched off")
	player.call("apply_transition_snapshot", snap_on)
	if light == null or not light.visible or not is_equal_approx(player.battery, 43.5):
		_fail("flashlight snapshot did not restore battery 43.5")
	if player.is_dead:
		player.is_dead = false
	player.is_dead = true
	if _session().call("enter_basement", player):
		_fail("transition started while the player was dead")
	player.is_dead = false
	var journal: Node = main.get_node_or_null("CaseJournal")
	if journal != null:
		journal.call("_open_journal")
		if _session().call("enter_basement", player):
			_fail("transition started while CaseJournal was open")
		journal.call("_close_journal")
	if paused:
		paused = false
	var started: bool = _session().call("enter_basement", player)
	var overlapped: bool = _session().call("enter_basement", player)
	if not started or overlapped:
		_fail("overlap guard failed for %s" % ending_id)
		return
	if not await _wait_idle():
		return
	if current_scene == null or current_scene.scene_file_path != BASEMENT_SCENE:
		_fail("did not arrive in S-09")
		return
	if _case().get_instance_id() != case_id:
		_fail("InvestigationManager instance changed on the way down")
	if var_to_str(_case().call("get_case_snapshot")) != before:
		_fail("case snapshot changed on the way down")
	if int(_case().call("get_total_evidence_count")) != 8 or int(_case().call("get_total_deduction_count")) != 3:
		_fail("canonical counts changed in the basement")
	if _monster_count(current_scene) != 0:
		_fail("a monster appeared in S-09")
	var downstairs: CharacterBody3D = current_scene.get_node_or_null("Player") as CharacterBody3D
	if downstairs == null:
		_fail("basement player missing")
		return
	var entry: Node3D = current_scene.get_node_or_null("Markers/BasementEntryMarker") as Node3D
	if entry == null or downstairs.global_position.distance_to(entry.global_position) > 0.2:
		_fail("player was not placed on BasementEntryMarker")
	var down_light: SpotLight3D = downstairs.get_node_or_null("Head/Camera3D/FlashlightPivot/SpotLight3D") as SpotLight3D
	if down_light == null or not down_light.visible or not downstairs.flashlight_on or absf(downstairs.battery - 43.5) > 1.0:
		_fail("flashlight on-state did not survive the descent")
	if downstairs.keys_collected != 2 or downstairs.bottles_count != 2 or not downstairs.case_exit_ready:
		_fail("inventory did not survive the descent")
	var discovered: int = int(_case().call("get_discovered_count"))
	var dossier: Node = current_scene.get_node_or_null("Interactables/S09Dossier")
	if dossier == null:
		_fail("dossier missing during the trip")
		return
	dossier.call("interact", downstairs)
	await process_frame
	if not bool(dossier.call("is_open")) or not bool(_session().get("s09_dossier_read")):
		_fail("dossier did not open")
	if int(_case().call("get_discovered_count")) != discovered:
		_fail("dossier was added to canonical evidence")
	if _session().call("return_to_main", downstairs):
		_fail("return started while the dossier was open")
	dossier.call("close_reader")
	if paused:
		paused = false
	downstairs.flashlight_on = false
	downstairs.battery = 43.5
	if down_light != null:
		down_light.visible = false
	if not _session().call("return_to_main", downstairs):
		_fail("return to Ward 9 was refused")
		return
	if _session().call("return_to_main", downstairs):
		_fail("second return overlapped the first")
	if not await _wait_idle():
		return
	if current_scene == null or current_scene.scene_file_path != MAIN_SCENE:
		_fail("did not return to Ward 9")
		return
	if _case().get_instance_id() != case_id or var_to_str(_case().call("get_case_snapshot")) != before:
		_fail("case changed on the way back")
	if str(_case().call("get_locked_ending_id")) != ending_id:
		_fail("locked ending %s did not survive the round trip" % ending_id)
	var returned: CharacterBody3D = current_scene.get_node_or_null("Player") as CharacterBody3D
	var marker: Node3D = current_scene.get_node_or_null("BasementMainReturnMarker") as Node3D
	if returned == null or marker == null:
		_fail("return player or marker missing")
		return
	if returned.global_position.distance_to(marker.global_position) > 2.5:
		_fail("return position is far from BasementMainReturnMarker")
	if returned.global_position.distance_to(Vector3(0.0, 0.05, 0.0)) < 1.0:
		_fail("player fell back to the default spawn")
	var back_light: SpotLight3D = returned.get_node_or_null("Head/Camera3D/FlashlightPivot/SpotLight3D") as SpotLight3D
	if returned.flashlight_on or back_light == null or back_light.visible or absf(returned.battery - 43.5) > 1.0:
		_fail("flashlight off-state did not survive the return")
	if returned.keys_collected != 2 or returned.bottles_count != 2 or not returned.case_exit_ready:
		_fail("inventory did not survive the return")
	if absf(returned.rotation.y - 0.75) > 0.05:
		_fail("return yaw was not restored")
	var head: Node3D = returned.get_node_or_null("Head") as Node3D
	if head == null or absf(head.rotation.x - (-0.33)) > 0.05:
		_fail("head pitch was not restored")
	if absf(float(returned.get("_elapsed_time")) - 91.0) > 0.75:
		_fail("elapsed time was not restored")
	if not returned.stamina_exhausted or returned.stamina < 10.0 or returned.stamina > 20.0:
		_fail("stamina was not restored")


func _prepare_ending(ending_id: String) -> void:
	if ending_id == "the_escape":
		_case().call("lock_ending", "the_escape")
		return
	if ending_id == "the_last_recording":
		_case().call("discover_evidence", "note_2")
		_case().call("lock_ending", "the_last_recording")
		return
	_case_hidden_sector()
	_case().call("discover_evidence", "shift_schedule")
	_case().call("discover_evidence", "camera_gap")
	_case().call("try_deduction", "shift_schedule", "camera_gap")
	_case().call("discover_evidence", "note_2")
	_case().call("discover_evidence", "doctor_signature")
	_case().call("try_deduction", "note_2", "doctor_signature")
	_case().call("lock_ending", "the_truth")


func _case_hidden_sector() -> void:
	_case().call("discover_evidence", "note_4")
	_case().call("discover_evidence", "electric_plan")
	_case().call("try_deduction", "note_4", "electric_plan")


func _prime_player(player: CharacterBody3D, light_on: bool) -> void:
	player.global_position = Vector3(12.4, 0.05, -17.3)
	player.rotation.y = 0.75
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if head != null:
		head.rotation.x = -0.33
	var pivot: Node3D = player.get_node_or_null("Head/Camera3D/FlashlightPivot") as Node3D
	if pivot != null:
		pivot.rotation = Vector3(0.04, -0.07, 0.0)
	player.flashlight_on = light_on
	player.battery = 43.5
	player.stamina = 12.0
	player.stamina_exhausted = true
	player.keys_collected = 2
	player.bottles_count = 2
	player.case_exit_ready = true
	player.set("_elapsed_time", 91.0)
	var spot: SpotLight3D = player.get_node_or_null("Head/Camera3D/FlashlightPivot/SpotLight3D") as SpotLight3D
	if spot != null:
		spot.visible = light_on


func _wait_for_scene(path: String) -> bool:
	for _frame: int in 20:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			return true
	return false


func _wait_idle() -> bool:
	var waited: float = 0.0
	while bool(_session().get("is_transitioning")) and waited < 8.0:
		await create_timer(0.05).timeout
		waited += 0.05
	if bool(_session().get("is_transitioning")):
		_fail("basement transition timed out")
		return false
	await process_frame
	return true


func _spawn(path: String) -> Node:
	var packed: PackedScene = ResourceLoader.load(path) as PackedScene
	if packed == null:
		_fail("failed to load %s" % path)
		return null
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	return scene


func _free_node(node: Node) -> void:
	if node != null and is_instance_valid(node):
		_stop_audio_players(node)
		node.free()


func _assert_environment(scene: Node) -> void:
	var env_node: WorldEnvironment = scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node == null or env_node.environment == null:
		_fail("WorldEnvironment missing")
		return
	var environment: Environment = env_node.environment
	if environment.tonemap_mode != Environment.TONE_MAPPER_ACES:
		_fail("tonemap is not ACES")
	if not is_equal_approx(environment.tonemap_exposure, 1.0) or not is_equal_approx(environment.tonemap_white, 6.0):
		_fail("tonemap exposure baseline drifted")
	if not environment.fog_enabled or not environment.ssao_enabled or not environment.ssil_enabled or not environment.glow_enabled or not environment.volumetric_fog_enabled:
		_fail("cinematic features are not enabled on the scene resource")


func _panel_led_energy(panel: Node) -> float:
	var lights: Array[Node] = panel.find_children("*", "OmniLight3D", true, false)
	if lights.is_empty():
		return -1.0
	var light: OmniLight3D = lights[0] as OmniLight3D
	return light.light_energy if light != null else -1.0


func _monster_count(node: Node) -> int:
	var count: int = 0
	if node.name == "Monster" or node.is_in_group("monster"):
		count += 1
	var script: Script = node.get_script() as Script
	if script != null and script.resource_path.ends_with("monster.gd"):
		count += 1
	for child: Node in node.get_children():
		count += _monster_count(child)
	return count


func _collect_named(node: Node, wanted: String, found: Array[Node]) -> void:
	if node.name == wanted:
		found.append(node)
	for child: Node in node.get_children():
		_collect_named(child, wanted, found)
