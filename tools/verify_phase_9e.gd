extends SceneTree
## Headless Phase 9E / 10 checks. Not part of the shipping gameplay loop.

const Lang = preload("res://scripts/lang.gd")
const CaseScript = preload("res://scripts/investigation_manager.gd")
const ScareScript = preload("res://scripts/scare_trigger.gd")
const PsychScript = preload("res://scripts/psych_horror_director.gd")

const AUDIO := {
	"event_01_nurse": "res://assets/audio/events/event_01_nurse.ogg",
	"event_02_lock": "res://assets/audio/events/event_02_lock.wav",
	"event_03_cctv": "res://assets/audio/events/event_03_cctv_glitch.wav",
	"event_04_pen": "res://assets/audio/events/event_04_pen_clock.wav",
	"event_05_doctor": "res://assets/audio/events/event_05_doctor.ogg",
	"event_06_patient": "res://assets/audio/events/event_06_patient09.ogg",
}

const ZONES := {
	"event_01_nurse": "TriggerEvent01Nurse",
	"event_02_lock": "TriggerEvent02Lock",
	"event_03_cctv": "TriggerEvent03CCTV",
	"event_04_pen": "TriggerEvent04PenClock",
	"event_05_doctor": "TriggerEvent05Doctor",
	"event_06_patient": "TriggerEvent06Patient09",
}

const TRUTH_AR := "حين اجتمعت الأدلة، انهارت الرواية التي أراد المستشفى أن يصدقها الجميع. كشف مسار الطاقة المخفي أن القطاع S-09 لم يكن مجرد غرفة منسية، بل مكاناً أُخفي عمداً عن السجلات. كان دكتور حسن وراء برنامج المراقبة والاختفاءات، ثم دبّر اختفاءه ليهرب من المحاسبة. أما المريض 09 فلم يكن الجاني؛ كان الضحية والشاهد الذي حاولوا إسكاته. للمرة الأولى، خرجت القضية رقم 09 من الظلام."
const TRUTH_EN := "When the clues finally came together, the hospital's official story began to collapse. The hidden power line revealed that Sector S-09 was no forgotten room, but a place deliberately erased from the records. Dr. Hassan had orchestrated the surveillance program and the disappearances, then staged his own disappearance to escape accountability. Patient 09 was never the culprit; he was the victim and the witness they tried to silence. For the first time, Case 09 emerged from the dark."
const ESCAPE_AR := "فتحت البوابة وغادرت المستشفى قبل أن تكتمل الصورة. لم تكتب تقريراً، ولم تربط السجلات بالمخطط الذي يقود إلى S-09. ظل المريض 09 متهماً، وظل القطاع المخفي خارج خرائط المستشفى. أُغلقت الأبواب خلفك، لا لأن الحقيقة انكشفت، بل لأنك اخترت الرحيل. وفي أعماق العنبر، بقي السر كما كان: مدفوناً، ومنتظراً."
const ESCAPE_EN := "You opened the gate and left the hospital before the picture was complete. You filed no report and never connected the records to the hidden route leading to S-09. Patient 09 remained the accused, while the hidden sector stayed outside the hospital maps. The doors closed behind you—not because the truth had been uncovered, but because you chose to leave. Deep inside the ward, the secret remained buried, waiting."
const RECORD_AR := "اخترت أن تصدّق رواية دكتور حسن؛ كان صوته هادئاً، وكلماته بدت أكثر إقناعاً من الأدلة المتناثرة. أُغلقت القضية باسم المريض 09، وبقي توقيع حسن وسجلات التعديل بلا تفسير. غادرت العنبر مقتنعاً أنك وصلت إلى الحقيقة، وأنك أنهيت ما جئت من أجله. لكن حسن كان قد سبقك إلى الخارج، حاملاً معه سره الأخير. وبقي التسجيل وحده شاهداً على الحقيقة التي لم ترغب في رؤيتها."
const RECORD_EN := "You chose to believe Dr. Hassan's account; his calm voice seemed more convincing than the scattered evidence. The case was closed with Patient 09 named as the culprit, while Hassan's signature and the altered records remained unexplained. You left the ward certain that you had found the truth and finished the investigation. But Hassan had already made his escape, taking his final secret with him. Only the recording remained—a witness to the truth you chose not to see."

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_scripts_parse()
	_check_audio_and_buses()
	_check_epilogues()
	if _failures.is_empty():
		await _check_world()
	if _failures.is_empty():
		print("PHASE9E_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		print("PHASE9E_FAIL: ", failure)
	quit(1)


func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL: ", message)


func _check_scripts_parse() -> void:
	var paths: PackedStringArray = [
		"res://scenes/main_menu.tscn",
		"res://scenes/main.tscn",
		"res://scenes/player.tscn",
		"res://scripts/psych_horror_director.gd",
		"res://scripts/investigation_manager.gd",
		"res://scripts/security_terminal.gd",
		"res://scripts/hidden_sector_panel.gd",
		"res://scripts/ending_screen.gd",
		"res://scripts/world_visuals.gd",
		"res://scripts/flicker_light.gd",
		"res://scripts/lore_note.gd",
		"res://scripts/case_journal.gd",
		"res://scripts/player.gd",
		"res://scripts/scare_trigger.gd",
		"res://scripts/main_menu.gd",
		"res://scripts/exit_door.gd",
		"res://scripts/hiding_locker.gd",
		"res://default_bus_layout.tres",
	]
	for path: String in paths:
		var loaded: Resource = load(path)
		if loaded == null:
			_fail("parse/load failed: %s" % path)
			continue
		if path.ends_with(".gd"):
			var script := loaded as GDScript
			if script == null or not script.can_instantiate():
				_fail("script did not compile: %s" % path)
	var director_src := FileAccess.get_file_as_string("res://scripts/psych_horror_director.gd")
	if director_src.contains("monster.glb") or director_src.contains("monster_enabled = true"):
		_fail("director references an enabled monster")
	if director_src.contains("velocity"):
		_fail("director writes player velocity")
	if director_src.contains("EmergencyLights") or director_src.contains("ExitDoor") or director_src.contains("SecurityRoomDoor"):
		_fail("director touches a protected door or emergency light")
	if not director_src.contains("is_blackout_active"):
		_fail("director does not consult blackout state")
	var lore_src := FileAccess.get_file_as_string("res://scripts/lore_note.gd")
	if not lore_src.contains("layout_direction") or not lore_src.contains("text_direction"):
		_fail("lore note is missing explicit bidi direction")


func _check_audio_and_buses() -> void:
	var expected: PackedStringArray = ["Master", "Ambience", "LoreTape", "EventVoice", "EventSFX", "UI"]
	if AudioServer.bus_count < expected.size():
		_fail("bus count %d" % AudioServer.bus_count)
		return
	for index in expected.size():
		if AudioServer.get_bus_name(index) != expected[index]:
			_fail("bus %d is %s" % [index, AudioServer.get_bus_name(index)])
	var lore := AudioServer.get_bus_index("LoreTape")
	if AudioServer.get_bus_effect_count(lore) < 4:
		_fail("LoreTape cassette chain missing")
	for event_id: String in AUDIO.keys():
		var path := str(AUDIO[event_id])
		if not ResourceLoader.exists(path):
			_fail("missing audio %s" % path)
			continue
		var res: Resource = load(path)
		if not (res is AudioStream):
			_fail("audio did not load %s" % path)


func _check_epilogues() -> void:
	_expect_ending("the_truth", TRUTH_AR, TRUTH_EN)
	_expect_ending("the_escape", ESCAPE_AR, ESCAPE_EN)
	_expect_ending("the_last_recording", RECORD_AR, RECORD_EN)


func _expect_ending(ending_id: String, body_ar: String, body_en: String) -> void:
	var data: Dictionary = _case().get_ending_data(ending_id)
	if str(data.get("body_ar", "")) != body_ar:
		_fail("arabic epilogue drifted for %s" % ending_id)
	if str(data.get("body_en", "")) != body_en:
		_fail("english epilogue drifted for %s" % ending_id)


func _check_world() -> void:
	var packed: Resource = load("res://scenes/main.tscn")
	if not (packed is PackedScene):
		_fail("main.tscn did not load")
		return
	var main := (packed as PackedScene).instantiate()
	root.add_child(main)
	var director := main.get_node_or_null("PsychHorrorDirector")
	if director == null:
		_fail("PsychHorrorDirector missing")
		await _cleanup_world(main)
		return
	director.call("_initialize_after_world_ready")
	await process_frame
	var player := main.get_node_or_null("Player") as CharacterBody3D
	var monster := main.get_node_or_null("Monster")
	if player == null or monster == null:
		_fail("player or monster missing")
		await _cleanup_world(main)
		return
	if bool(monster.get("monster_enabled")):
		_fail("monster_enabled must stay false")
	var exam := main.get_node_or_null("ExamFlickerLight")
	if exam == null or not is_equal_approx(float(exam.get("base_energy")), 1.25):
		_fail("ExamFlickerLight.base_energy is not 1.25")
	var scare := main.get_node_or_null("ScareShadowFlash") as Area3D
	if scare == null or scare.monitoring:
		_fail("ScareShadowFlash is still monitoring")
	_check_zones(director)
	_check_hud(player)
	if not _failures.is_empty():
		await _cleanup_world(main)
		return
	await _check_events(main, director, player, monster)
	if bool(monster.get("monster_enabled")):
		_fail("an event enabled the monster")
	await _cleanup_world(main)


func _cleanup_world(main: Node) -> void:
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


func _check_zones(director: Node) -> void:
	var sizes := {
		"TriggerEvent01Nurse": Vector3(1.5, 1.8, 1.4),
		"TriggerEvent02Lock": Vector3(1.6, 1.8, 1.4),
		"TriggerEvent03CCTV": Vector3(2.2, 1.8, 1.2),
		"TriggerEvent04PenClock": Vector3(1.4, 1.8, 1.2),
		"TriggerEvent05Doctor": Vector3(1.6, 1.8, 1.4),
		"TriggerEvent06Patient09": Vector3(1.5, 1.8, 1.6),
	}
	for zone_name: String in sizes.keys():
		var area := director.get_node_or_null(zone_name) as Area3D
		if area == null:
			_fail("missing %s" % zone_name)
			continue
		if area.collision_layer != 0 or area.collision_mask != 1:
			_fail("%s collision layer/mask %d/%d" % [zone_name, area.collision_layer, area.collision_mask])
		if not area.monitoring or area.monitorable:
			_fail("%s monitoring flags drifted" % zone_name)
		var shape_node := area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			_fail("%s missing box" % zone_name)
			continue
		var box := shape_node.shape as BoxShape3D
		var expected: Vector3 = sizes[zone_name]
		if box.size.distance_to(expected) > 0.001:
			_fail("%s size %s" % [zone_name, box.size])


func _check_hud(player: CharacterBody3D) -> void:
	Lang.ensure_loaded()
	Lang.current_lang = "en"
	player.call("_refresh_language_texts")
	var hint := str(player.get_node("HUD/HintLabel").get("text"))
	if not hint.contains("J/TAB") or not hint.contains("Case File"):
		_fail("english HUD hint missing case file shortcut: %s" % hint)
	var onboard := player.get_node_or_null("HUD").find_child("Label", true, false)
	var onboard_label := _find_onboard(player)
	if onboard_label == null:
		_fail("onboarding label missing")
		return
	if onboard_label.text != Lang.t("onboard_investigator"):
		_fail("english onboarding drifted")
	if onboard_label.text_direction != Control.TEXT_DIRECTION_LTR:
		_fail("english onboarding text direction")
	if onboard_label.layout_direction != Control.LAYOUT_DIRECTION_LTR:
		_fail("english onboarding layout direction")
	Lang.current_lang = "ar"
	player.call("_refresh_language_texts")
	var hint_ar := str(player.get_node("HUD/HintLabel").get("text"))
	if not hint_ar.contains("J/TAB") or not hint_ar.contains("ملف القضية"):
		_fail("arabic HUD hint missing case file shortcut: %s" % hint_ar)
	var hint_label := player.get_node("HUD/HintLabel") as Label
	if hint_label.text_direction != Control.TEXT_DIRECTION_RTL or hint_label.layout_direction != Control.LAYOUT_DIRECTION_RTL:
		_fail("arabic HUD hint missing RTL direction")
	if onboard_label.text != "أنت هنا للتحقيق في اختفاءات العنبر 9. افحص المكان، اقرأ المذكرات، واجمع الأدلة. اضغط J أو TAB لفتح ملف القضية وربط الأدلة.":
		_fail("arabic onboarding drifted")
	if onboard_label.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		_fail("onboarding captures the mouse")
	if onboard != null:
		pass


func _find_onboard(player: Node) -> Label:
	var labels: Array[Node] = player.find_children("*", "Label", true, false)
	for node: Node in labels:
		var label := node as Label
		if label.text.contains("Ward 9") or label.text.contains("العنبر 9") or label.text.contains("Case File") or label.text.contains("ملف القضية"):
			if label.name != "HintLabel":
				return label
	return null


func _check_events(main: Node, director: Node, player: CharacterBody3D, monster: Node) -> void:
	_case().reset()
	_leave_all(director, player)
	if bool(director.call("is_event_active")):
		_fail("event active on a fresh case")
	director.call("_on_zone_body_entered", player, "event_01_nurse")
	if bool(director.call("is_event_active")):
		_fail("event 01 fired before note_1")
	player.set("_reading_note", true)
	_case().discover_evidence("note_1")
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while reading a note")
	player.set("_reading_note", false)
	player.set("_map_open", true)
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while the map is open")
	player.set("_map_open", false)
	player.set("is_hidden", true)
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while hiding")
	player.set("is_hidden", false)
	var journal := main.get_node("CaseJournal")
	journal.call("_open_journal")
	if not bool(journal.call("is_open")) or not paused:
		_fail("case journal did not open")
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while CaseJournal is open")
	journal.call("_close_journal")
	var terminal := main.get_node("Interactables/SecurityTerminal")
	if not bool(terminal.call("try_open")) or not bool(terminal.call("is_open")):
		_fail("security terminal did not open for the modal guard")
	_case().discover_evidence("note_4")
	_case().discover_evidence("electric_plan")
	if _case().try_deduction("note_4", "electric_plan") != "hidden_sector":
		_fail("hidden sector deduction did not unlock")
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while SecurityTerminal is open")
	terminal.call("close_terminal")
	var panel := main.get_node("Interactables/HiddenSectorPanel")
	panel.call("interact", player)
	if not bool(panel.call("is_log_open")):
		_fail("hidden sector log did not open")
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event started while HiddenSectorPanel log is open")
	panel.call("close_log")
	var ending_script: Resource = load("res://scripts/ending_screen.gd")
	var ending := (ending_script as Script).new() as Node
	root.add_child(ending)
	ending.call("present", "the_escape")
	if not bool(director.call("is_modal_interaction_open")):
		_fail("EndingScreen visible did not block events")
	ending.set("visible", false)
	ending.set("_open", false)
	ending.call("_release_pause")
	ending.free()
	if paused:
		paused = false
	if bool(director.call("is_modal_interaction_open")):
		_fail("a modal stayed open after the ending guard")
	var velocity_before := player.velocity
	director.call("_try_dispatch")
	if str(director.call("active_event_id")) != "event_01_nurse":
		_fail("event 01 did not fire inside its zone")
		return
	if player.velocity != velocity_before or bool(player.get("is_dead")) or bool(player.get("is_won")):
		_fail("event 01 changed player velocity or survival state")
	if bool(monster.get("monster_enabled")):
		_fail("event 01 enabled the monster")
	Lang.current_lang = "ar"
	director.call("_show_subtitle", "event_01_nurse")
	if str(director.call("subtitle_text")) != "«إنت لسه هنا؟ المفروض تكون مشيت من زمان.»":
		_fail("arabic nurse subtitle drifted")
	Lang.current_lang = "en"
	director.call("_show_subtitle", "event_01_nurse")
	if str(director.call("subtitle_text")) != "You're still here? You were supposed to leave a long time ago.":
		_fail("english nurse subtitle drifted")
	if str(director.call("active_audio_bus")) != "EventVoice" or not bool(director.call("active_audio_is_3d")):
		_fail("event 01 audio was not spatial EventVoice")
	director.call("_process", 0.4)
	if not bool(director.call("is_event_active")):
		_fail("event 01 ended during the voice duck")
	var ambience := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_volume_db(ambience) > -6.0:
		_fail("Ambience did not duck while EventVoice plays")
	director.call("_try_dispatch")
	if str(director.call("active_event_id")) != "event_01_nurse" or int(director.call("fired_count")) != 1:
		_fail("event 01 fired more than once")
	_cool_down(director)
	if bool(director.call("is_event_active")):
		_fail("event 01 restarted after cooldown")
	_expect_sfx_event(main, director, player, monster, "event_04_pen", "doctor_signature", "HospitalProps/DoctorOffice/DeskLampLight")
	_expect_cctv(main, director, player, monster)
	_case().discover_evidence("shift_schedule")
	if _case().try_deduction("shift_schedule", "camera_gap") != "timeline_forgery":
		_fail("timeline deduction did not unlock")
	if not _case().has_deduction("timeline_forgery"):
		_fail("has_deduction failed")
	var door := main.get_node("Interactables/SecurityRoomDoor") as Node3D
	var door_xform := door.global_transform
	_expect_start(director, player, "event_02_lock")
	if door.global_transform != door_xform:
		_fail("event 02 moved SecurityRoomDoor")
	if str(director.call("active_audio_bus")) != "EventSFX":
		_fail("event 02 was not EventSFX")
	if str(director.call("subtitle_text")) != "":
		_fail("event 02 showed a dialogue subtitle")
	director.call("_process", 0.2)
	if AudioServer.get_bus_volume_db(ambience) > -4.0:
		_fail("event 02 did not dip ambience")
	_cool_down(director)
	_case().discover_evidence("note_2")
	if _case().try_deduction("note_2", "doctor_signature") != "doctor_culpability":
		_fail("doctor deduction did not unlock")
	_expect_start(director, player, "event_05_doctor")
	Lang.current_lang = "en"
	director.call("_show_subtitle", "event_05_doctor")
	if str(director.call("subtitle_text")) != "Not everything written in the hospital records is true.":
		_fail("doctor subtitle drifted")
	if str(director.call("active_audio_bus")) != "EventVoice":
		_fail("event 05 was not EventVoice")
	_cool_down(director)
	_leave_all(director, player)
	_case().discover_evidence("note_3")
	director.call("_on_zone_body_entered", player, "event_06_patient")
	if not bool(director.call("is_event_active")):
		_fail("event 06 did not fire after another psychological event")
	var exit_door := main.get_node("ExitDoor") as Node3D
	var exit_xform := exit_door.global_transform
	if exit_door.global_transform != exit_xform:
		_fail("event 06 moved ExitDoor")
	Lang.current_lang = "ar"
	director.call("_show_subtitle", "event_06_patient")
	if str(director.call("subtitle_text")) != "«إنت وصلت... بس السؤال، هتصدق مين؟»":
		_fail("patient subtitle drifted")
	_cool_down(director)
	_check_blackout_guard(main, director, player, monster)
	_check_locked_only_patient(director, player)
	_check_scare_overlap(main, director, player)
	_check_ambience_restore()


func _expect_sfx_event(main: Node, director: Node, player: CharacterBody3D, monster: Node, event_id: String, evidence_id: String, light_path: String) -> void:
	_case().discover_evidence(evidence_id)
	var light := main.get_node_or_null(light_path) as OmniLight3D
	var energy_before := 0.0
	if light != null:
		energy_before = light.light_energy
	var velocity_before := player.velocity
	_expect_start(director, player, event_id)
	if player.velocity != velocity_before or bool(monster.get("monster_enabled")):
		_fail("%s changed locomotion or the monster" % event_id)
	if str(director.call("active_audio_bus")) != "EventSFX" or str(director.call("subtitle_text")) != "":
		_fail("%s audio/subtitle mismatch" % event_id)
	if light != null:
		director.call("_process", 0.2)
		if light.light_energy >= energy_before - 0.01:
			_fail("%s did not dim %s" % [event_id, light_path])
	_cool_down(director)


func _expect_cctv(main: Node, director: Node, player: CharacterBody3D, monster: Node) -> void:
	_case().discover_evidence("camera_gap")
	var console := main.get_node("HospitalProps/SecurityConsole")
	var tower := console.get_node("TowerLed") as MeshInstance3D
	var shared := tower.material_override as StandardMaterial3D
	var emission_before := shared.emission_energy_multiplier
	var screens: Array[MeshInstance3D] = []
	var crt_materials: Array[ShaderMaterial] = []
	for index in range(3):
		var screen := console.get_node("Screen%d" % index) as MeshInstance3D
		if screen == null:
			_fail("missing cctv Screen%d" % index)
			return
		screens.append(screen)
		var crt_material := screen.material_override as ShaderMaterial
		if crt_material == null or crt_material.shader == null or crt_material.shader.resource_path != "res://shaders/crt_cctv.gdshader":
			_fail("Screen%d is missing its CRT shader" % index)
			return
		crt_materials.append(crt_material)
	var velocity_before := player.velocity
	_expect_start(director, player, "event_03_cctv")
	if player.velocity != velocity_before or bool(monster.get("monster_enabled")):
		_fail("cctv event changed locomotion or the monster")
	if screens[0].material_override == shared:
		_fail("cctv glitch reused a shared screen material")
	if not is_equal_approx(shared.emission_energy_multiplier, emission_before):
		_fail("cctv glitch mutated a shared material")
	for index in range(3):
		if screens[index].material_override != crt_materials[index]:
			_fail("cctv glitch replaced Screen%d's CRT material" % index)
		if float(crt_materials[index].get_shader_parameter("glitch_intensity")) <= 0.0:
			_fail("cctv glitch intensity did not animate on Screen%d" % index)
	if float(crt_materials[1].get_shader_parameter("silhouette_alpha")) <= 0.0:
		_fail("cctv silhouette uniform did not animate")
	if str(director.call("active_audio_bus")) != "EventSFX" or str(director.call("subtitle_text")) != "":
		_fail("cctv audio/subtitle mismatch")
	director.call("_process", 0.8)
	for index in range(3):
		if screens[index].material_override != crt_materials[index]:
			_fail("cctv Screen%d lost its CRT material" % index)
		if not is_zero_approx(float(crt_materials[index].get_shader_parameter("glitch_intensity"))):
			_fail("cctv Screen%d glitch did not reset at 0.8s" % index)
		if not is_zero_approx(float(crt_materials[index].get_shader_parameter("silhouette_alpha"))):
			_fail("cctv Screen%d silhouette did not reset at 0.8s" % index)
	if not is_equal_approx(shared.emission_energy_multiplier, emission_before):
		_fail("cctv restore mutated a shared material")
	_cool_down(director)


func _expect_start(director: Node, player: Node, event_id: String) -> void:
	var zone := str(ZONES[event_id])
	director.call("_on_zone_body_exited", player, event_id)
	director.call("_on_zone_body_entered", player, event_id)
	if str(director.call("active_event_id")) != event_id:
		_fail("%s did not start (%s)" % [event_id, zone])


func _cool_down(director: Node) -> void:
	if bool(director.call("is_event_active")):
		director.call("_on_event_audio_finished")
	if float(director.call("cooldown_remaining")) < 7.5:
		_fail("cooldown was not 8 seconds")
		return
	var fired_before := int(director.call("fired_count"))
	director.call("_process", 7.9)
	if bool(director.call("is_event_active")):
		_fail("an event started during the global cooldown")
	director.call("_process", 0.2)
	if int(director.call("fired_count")) != fired_before and bool(director.call("is_event_active")):
		# A still-occupied eligible zone may start only after the cooldown ends.
		director.call("_on_event_audio_finished")
		director.call("_process", 8.0)


func _leave_all(director: Node, player: Node) -> void:
	for event_id: String in ZONES.keys():
		director.call("_on_zone_body_exited", player, event_id)


func _check_blackout_guard(main: Node, director: Node, player: Node, monster: Node) -> void:
	if not main.has_method("is_blackout_active"):
		_fail("world_visuals.is_blackout_active missing")
		return
	main.call("trigger_final_blackout")
	if not bool(main.call("is_blackout_active")):
		_fail("blackout did not activate")
	var holder := main.get_node_or_null("EmergencyLights")
	if holder == null:
		_fail("EmergencyLights missing")
		return
	var before: Array[float] = []
	for child: Node in holder.get_children():
		if child is OmniLight3D:
			before.append((child as OmniLight3D).light_energy)
	_case().reset()
	_leave_all(director, player)
	_case().discover_evidence("note_1")
	director.call("_on_zone_body_entered", player, "event_01_nurse")
	if not bool(director.call("is_event_active")):
		_fail("replay reset did not allow event 01 again")
	var index := 0
	for child: Node in holder.get_children():
		if child is OmniLight3D:
			if not is_equal_approx((child as OmniLight3D).light_energy, before[index]):
				_fail("an event overrode EmergencyLights during blackout")
			index += 1
	if bool(monster.get("monster_enabled")) or player.get("velocity") == null:
		_fail("blackout guard disturbed the monster or player")
	director.call("_on_event_audio_finished")


func _check_locked_only_patient(director: Node, player: Node) -> void:
	_case().reset()
	_leave_all(director, player)
	director.call("_process", 8.0)
	_case().discover_evidence("note_3")
	director.call("_on_zone_body_entered", player, "event_06_patient")
	if bool(director.call("is_event_active")):
		_fail("event 06 fired with no prior event and no locked decision")
	if not _case().lock_ending("the_escape"):
		_fail("could not lock the escape ending")
		return
	if str(director.call("active_event_id")) != "event_06_patient":
		director.call("_try_dispatch")
	if str(director.call("active_event_id")) != "event_06_patient":
		_fail("event 06 did not fire after the terminal decision locked")
	if int(director.call("fired_count")) != 1:
		_fail("locked-decision run fired extra events")
	director.call("_on_event_audio_finished")
	director.call("_process", 8.0)
	director.call("_try_dispatch")
	if bool(director.call("is_event_active")):
		_fail("event 06 fired twice")


func _check_scare_overlap(main: Node, director: Node, player: Node) -> void:
	_case().reset()
	_leave_all(director, player)
	director.call("_process", 8.0)
	_case().discover_evidence("note_1")
	var scare := main.get_node("ScareLightBlowout")
	scare.call("_acquire_scare")
	if not ScareScript.is_any_scare_active():
		_fail("legacy scare did not report active")
		scare.call("_release_scare")
		return
	director.call("_on_zone_body_entered", player, "event_01_nurse")
	if bool(director.call("is_event_active")):
		_fail("psych event started while a legacy scare was active")
		scare.call("_release_scare")
		return
	scare.call("_release_scare")
	if ScareScript.is_any_scare_active():
		_fail("legacy scare stayed active after it finished")
	director.call("_try_dispatch")
	if str(director.call("active_event_id")) != "event_01_nurse":
		_fail("psych event did not start after the legacy scare finished")
		return
	director.call("_on_event_audio_finished")
	director.call("_process", 8.0)


func _check_ambience_restore() -> void:
	var idx := AudioServer.get_bus_index("Ambience")
	if idx == -1:
		_fail("Ambience bus missing during restore check")
		return
	var baseline := AudioServer.get_bus_volume_db(idx)
	var temp: Node = PsychScript.new()
	temp.call("_begin_duck", -1.0)
	temp.call("_tick_duck", 0.4)
	if AudioServer.get_bus_volume_db(idx) > -6.0:
		_fail("throwaway director did not duck Ambience")
		temp.call("_exit_tree")
		temp.free()
		return
	temp.call("_exit_tree")
	if absf(AudioServer.get_bus_volume_db(idx) - baseline) > 0.05:
		_fail("exit_tree left Ambience ducked")
	temp.free()
	temp = PsychScript.new()
	temp.call("_begin_duck", -1.0)
	temp.call("_tick_duck", 0.4)
	temp.call("_reset_run_state")
	if absf(AudioServer.get_bus_volume_db(idx) - baseline) > 0.05:
		_fail("case reset left Ambience ducked")
	temp.free()


func _case() -> CaseScript:
	var node := root.get_node_or_null("InvestigationManager")
	return node as CaseScript
