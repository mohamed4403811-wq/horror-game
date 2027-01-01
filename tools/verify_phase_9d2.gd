extends SceneTree
## Headless Phase 9D-2 checks. Not part of the shipping gameplay loop.

const Lang = preload("res://scripts/lang.gd")
const CaseScript = preload("res://scripts/investigation_manager.gd")

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_scripts_parse()
	if _failures.is_empty():
		_check_terminal_rules()
		_check_exit_authority()
		_check_endings()
		_check_sector_and_lockers()
		await _check_scenes()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	if _failures.is_empty():
		print("PHASE9D2_OK")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		print("PHASE9D2_FAIL: ", failure)
	quit(1)


func _fail(message: String) -> void:
	_failures.append(message)
	print("FAIL: ", message)


func _check_scripts_parse() -> void:
	var paths: PackedStringArray = [
		"res://scenes/main_menu.tscn",
		"res://scenes/main.tscn",
		"res://scripts/security_terminal.gd",
		"res://scripts/ending_screen.gd",
		"res://scripts/hidden_sector_panel.gd",
		"res://scripts/exit_door.gd",
		"res://scripts/hiding_locker.gd",
		"res://scripts/investigation_manager.gd",
		"res://scripts/player.gd",
		"res://scripts/lang.gd",
	]
	for path: String in paths:
		var loaded: Resource = load(path)
		if loaded == null:
			_fail("parse/load failed: %s" % path)


func _check_terminal_rules() -> void:
	_calm()
	Lang.ensure_loaded()
	_case().reset()
	var term := _spawn("res://scripts/security_terminal.gd")
	if not bool(term.call("buttons_are_unfocused")):
		_fail("terminal buttons are not FOCUS_NONE")
	_expect_labels(term, "ar")
	_expect_labels(term, "en")
	if bool(term.call("confirm_decision", "the_truth")) or bool(term.call("confirm_decision", "the_last_recording")) or bool(term.call("confirm_decision", "the_escape")):
		_fail("confirm_decision ran while not confirming")
	if _case().has_locked_ending():
		_fail("unguarded confirm_decision locked an ending")
	if not bool(term.call("is_decision_unlocked", "the_escape")):
		_fail("the_escape should start unlocked")
	_case().discover_evidence("note_2")
	if not bool(term.call("is_decision_unlocked", "the_last_recording")):
		_fail("note_2 should unlock the_last_recording")
	if bool(term.call("is_decision_unlocked", "the_truth")):
		_fail("the_truth unlocked before deductions")
	Lang.current_lang = "ar"
	var truth_locked: String = str(term.call("decision_button_text", "the_truth"))
	if truth_locked.contains("حسن") or truth_locked.contains("Hassan"):
		_fail("locked the_truth label spoils Hassan: %s" % truth_locked)
	Lang.current_lang = "en"
	var recording_open: String = str(term.call("decision_button_text", "the_last_recording"))
	if recording_open != "Accept Dr. Hassan's Account & Close the Case Against Patient 09":
		_fail("recording unlocked label: %s" % recording_open)
	_unlock_all_deductions()
	if not bool(term.call("is_decision_unlocked", "the_truth")):
		_fail("the_truth stayed locked after 3 deductions")
	Lang.current_lang = "en"
	var truth_open: String = str(term.call("decision_button_text", "the_truth"))
	if truth_open != "Expose the Truth & Submit Dr. Hassan's Case File":
		_fail("truth unlocked label: %s" % truth_open)
	Lang.current_lang = "ar"
	if str(term.call("header_text")) != "نظام غرفة الأمن — القضية رقم 09\nتم الوصول إلى أرشيف التحقيق. يمكنك مراجعة الأدلة والاستنتاجات المسجلة قبل تحديد الإجراء النهائي. يرجى اختيار القرار بعناية، فلا يمكن التراجع عنه بعد التأكيد.":
		_fail("arabic header drifted")
	var summary: String = str(term.call("summary_text"))
	if not summary.contains("الأدلة المسترجعة: [8/8]") or not summary.contains("الاستنتاجات المكتملة: [3/3]") or not summary.contains("تم الاستماع"):
		_fail("arabic summary drifted: %s" % summary)
	if not bool(term.call("try_open")) or not bool(term.call("is_open")) or not paused:
		_fail("terminal did not open and pause")
	if not bool(term.call("begin_confirmation", "the_escape")) or not bool(term.call("is_confirming")):
		_fail("confirmation did not open")
	_tap_escape(term)
	if not bool(term.call("is_open")) or bool(term.call("is_confirming")):
		_fail("Esc should close confirmation before the terminal")
	_tap_escape(term)
	if bool(term.call("is_open")) or paused:
		_fail("Esc should close the terminal and unpause")
	Lang.current_lang = "ar"
	if Lang.t("exit_toast_case") != "تم فتح بوابة الخروج — توجه للخروج من العنبر":
		_fail("arabic exit toast drifted")
	Lang.current_lang = "en"
	if Lang.t("exit_toast_case") != "Exit gate unlocked — leave Ward 9":
		_fail("english exit toast drifted")
	if Lang.t("exit_sealed_case") != "Exit gate is electronically sealed — use the Security Room terminal":
		_fail("english sealed gate text drifted")
	_free(term)
	_check_open_blockers()


func _expect_labels(term: Node, lang: String) -> void:
	Lang.current_lang = lang
	var truth: String = str(term.call("decision_button_text", "the_truth"))
	var recording: String = str(term.call("decision_button_text", "the_last_recording"))
	var escape_text: String = str(term.call("decision_button_text", "the_escape"))
	if lang == "ar":
		if truth != "تقرير التحقيق الكامل — مغلق (يتطلب إكمال الاستنتاجات [0/3])":
			_fail("AR truth locked label: %s" % truth)
		if recording != "اعتماد التسجيل الرسمي — مغلق (يتطلب الاستماع لتسجيل دكتور حسن)":
			_fail("AR recording locked label: %s" % recording)
		if escape_text != "فتح بوابة الخروج والمغادرة دون إرسال تقرير":
			_fail("AR escape label: %s" % escape_text)
	else:
		if truth != "Full Investigation Report — Locked (Requires all deductions [0/3])":
			_fail("EN truth locked label: %s" % truth)
		if recording != "Accept Official Recording — Locked (Requires listening to Dr. Hassan's recording)":
			_fail("EN recording locked label: %s" % recording)
		if escape_text != "Unlock the Exit & Leave Without Submitting a Report":
			_fail("EN escape label: %s" % escape_text)
	if truth.contains("حسن") or truth.contains("Hassan"):
		_fail("initial the_truth label mentions Hassan in %s" % lang)


func _check_open_blockers() -> void:
	_calm()
	var journal := _node_with_source("extends Node\nfunc is_open() -> bool:\n\treturn true\n", "CaseJournal")
	var term := _spawn("res://scripts/security_terminal.gd")
	if bool(term.call("try_open")):
		_fail("terminal opened while the case journal was open")
	_free(journal)
	var evidence := _node_with_source("extends Node\nfunc is_document_open() -> bool:\n\treturn true\nfunc _ready() -> void:\n\tadd_to_group(\"evidence_item\")\n", "EvidenceDoc")
	if bool(term.call("try_open")):
		_fail("terminal opened while an evidence document was open")
	_free(evidence)
	var ending := _node_with_source("extends Node\nfunc is_open() -> bool:\n\treturn true\nfunc _ready() -> void:\n\tadd_to_group(\"ending_screen\")\n", "EndingBlock")
	if bool(term.call("try_open")):
		_fail("terminal opened while the ending screen was open")
	_free(ending)
	var lore := CanvasLayer.new()
	lore.name = "WARD9LoreReader"
	lore.visible = true
	root.add_child(lore)
	if bool(term.call("try_open")):
		_fail("terminal opened while a lore note was open")
	_free(lore)
	var pause_player := _node_with_source("extends Node3D\nvar _pause_panel: CanvasItem\nvar is_dead: bool = false\nvar is_won: bool = false\nvar _reading_note: bool = false\nfunc _ready() -> void:\n\tadd_to_group(\"player\")\n", "PausePlayer")
	var pause_panel := ColorRect.new()
	pause_panel.visible = true
	pause_player.add_child(pause_panel)
	pause_player.set("_pause_panel", pause_panel)
	if bool(term.call("try_open")):
		_fail("terminal opened while the pause menu was open")
	_free(pause_player)
	_free(term)


func _check_endings() -> void:
	_play_ending("the_escape", false, false, "en")
	_play_ending("the_last_recording", true, false, "ar")
	_play_ending("the_truth", true, true, "en")
	_check_menu_leave()


func _play_ending(ending_id: String, with_note: bool, with_all: bool, lang: String) -> void:
	_calm()
	Lang.current_lang = lang
	_case().reset()
	if with_all:
		_unlock_all_deductions()
	elif with_note:
		_case().discover_evidence("note_2")
	var term := _spawn("res://scripts/security_terminal.gd")
	var door := _spawn("res://scripts/exit_door.gd")
	var player := _player_stub()
	door.call("interact", player)
	if bool(door.call("is_terminal_unlocked")):
		_fail("exit opened before %s was confirmed" % ending_id)
	if str(player.call("last_note")) != Lang.t("exit_sealed_case"):
		_fail("sealed gate message drifted for %s: %s" % [ending_id, str(player.call("last_note"))])
	if not bool(term.call("try_open")) or not bool(term.call("is_open")):
		_fail("terminal did not open before %s" % ending_id)
	if not bool(term.call("begin_confirmation", ending_id)) or not bool(term.call("is_confirming")):
		_fail("confirmation did not open for %s" % ending_id)
	if not bool(term.call("confirm_decision", ending_id)):
		_fail("could not confirm %s" % ending_id)
	if _case().get_locked_ending_id() != ending_id:
		_fail("locked id mismatch for %s" % ending_id)
	if not bool(door.call("is_terminal_unlocked")):
		_fail("exit door stayed sealed after %s" % ending_id)
	var other := "the_escape" if ending_id != "the_escape" else "the_last_recording"
	if bool(term.call("confirm_decision", other)):
		_fail("second decision was accepted after %s" % ending_id)
	door.call("interact", player)
	var screen := root.find_child("EndingScreen", true, false)
	if screen == null or not bool(screen.call("is_open")):
		_fail("ending screen missing for %s" % ending_id)
		_free(term)
		_stop_audio_players(door)
		_free(door)
		_stop_audio_players(player)
		_free(player)
		return
	if str(screen.call("get_presented_ending_id")) != ending_id:
		_fail("ending screen presented the wrong ending for %s" % ending_id)
	var title := str(screen.call("visible_title"))
	var body := str(screen.call("visible_body"))
	if title == ending_id or title.contains("the_truth") or title.contains("the_escape") or title.contains("the_last_recording"):
		_fail("ending title leaked an internal id: %s" % title)
	if body.contains("the_truth") or body.contains("the_escape") or body.contains("the_last_recording"):
		_fail("ending body leaked an internal id")
	var line_count := body.split("\n", false).size()
	var sentence_marks := body.count(".") + body.count("۔")
	if line_count < 3 and sentence_marks < 3:
		_fail("epilogue for %s is shorter than 3 lines" % ending_id)
	var stats := str(screen.call("visible_stats"))
	if lang == "en" and not stats.begins_with("Evidence recovered:"):
		_fail("english ending stats drifted: %s" % stats)
	if lang == "ar" and not stats.begins_with("الأدلة المسترجعة:"):
		_fail("arabic ending stats drifted: %s" % stats)
	if not bool(screen.call("replay_button_ready")) or not bool(screen.call("menu_button_ready")):
		_fail("ending buttons are not wired")
	screen.call("_on_replay")
	if _case().has_locked_ending() or bool(screen.call("is_open")) or paused:
		_fail("replay did not reset %s" % ending_id)
	_free(screen)
	_free(term)
	_stop_audio_players(door)
	_free(door)
	_stop_audio_players(player)
	_free(player)


func _check_exit_authority() -> void:
	_calm()
	_case().reset()
	Lang.current_lang = "en"
	var player_res: Resource = load("res://scenes/player.tscn")
	if not (player_res is PackedScene):
		_fail("player.tscn did not load")
		return
	var player := (player_res as PackedScene).instantiate()
	root.add_child(player)
	var door := _spawn("res://scripts/exit_door.gd")
	var map := _find_ward_map()
	if map == null:
		_fail("WardMap node missing from the player")
	player.call("collect_key", "Ward")
	player.call("collect_key", "Security")
	player.call("collect_key", "Exam")
	if int(player.get("keys_collected")) != 3:
		_fail("expected 3 keys, got %s" % str(player.get("keys_collected")))
	if bool(door.call("is_terminal_unlocked")):
		_fail("collecting 3 keys set ExitDoor._terminal_unlocked")
	if map != null and bool(map.get("exit_unlocked")):
		_fail("collecting 3 keys set WardMap.exit_unlocked")
	if _exit_light_is_green(door):
		_fail("collecting 3 keys turned the exit light green")
	var notif: Variant = player.get("_notif_label")
	if notif is Label:
		var note := (notif as Label).text
		if note != "Review your evidence and finalize your decision at the Security Room terminal":
			_fail("english 3-key hint drifted: %s" % note)
		if note.contains("Green Exit") or note.contains("POWER OUT"):
			_fail("3-key hint still sends the player to the exit")
	else:
		_fail("player notification label missing")
	Lang.current_lang = "ar"
	player.call("_update_objective_text")
	var objective: Variant = player.get("_objective_label")
	if objective is Label:
		var arabic := (objective as Label).text
		if arabic != "تأكد من مراجعة الأدلة وتحديد قرارك في كمبيوتر غرفة الأمن":
			_fail("arabic 3-key hint drifted: %s" % arabic)
	else:
		_fail("player objective label missing")
	var term := _spawn("res://scripts/security_terminal.gd")
	if bool(term.call("confirm_decision", "the_escape")) or _case().has_locked_ending():
		_fail("confirm_decision was not ignored while _confirming == false")
	if bool(door.call("is_terminal_unlocked")) or (map != null and bool(map.get("exit_unlocked"))):
		_fail("ignored confirm_decision unlocked the exit")
	if not bool(term.call("try_open")) or not bool(term.call("begin_confirmation", "the_escape")):
		_fail("could not arm the escape confirmation")
	if bool(term.call("confirm_decision", "the_truth")) or _case().has_locked_ending():
		_fail("confirm_decision accepted an id that does not match _pending_id")
	if not bool(term.call("confirm_decision", "the_escape")):
		_fail("matching Security Terminal confirmation was rejected")
	if not bool(door.call("is_terminal_unlocked")):
		_fail("confirmed decision left ExitDoor._terminal_unlocked false")
	if map != null and not bool(map.get("exit_unlocked")):
		_fail("confirmed decision left WardMap.exit_unlocked false")
	if not _exit_light_is_green(door):
		_fail("confirmed decision did not turn the exit light green")
	_free(term)
	_stop_audio_players(door)
	_free(door)
	_free(player)
	_case().reset()
	paused = false


func _find_ward_map() -> Node:
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node == null or not is_instance_valid(node):
			continue
		var script_variant: Variant = node.get_script()
		if script_variant is Script and (script_variant as Script).resource_path == "res://scripts/ward_map.gd":
			return node
		for child: Node in node.get_children():
			pending.append(child)
	return null


func _exit_light_is_green(door: Node) -> bool:
	var light_v: Variant = door.get("_status_light")
	if not (light_v is OmniLight3D):
		_fail("exit status light missing")
		return false
	var color := (light_v as OmniLight3D).light_color
	var mat_v: Variant = door.get("_status_mat")
	if mat_v is StandardMaterial3D:
		var emission := (mat_v as StandardMaterial3D).emission
		if emission.g < 0.75 or emission.r > 0.4:
			return false
	return color.g > 0.75 and color.r < 0.4


func _check_menu_leave() -> void:
	_calm()
	_case().lock_ending("the_escape")
	var screen := _spawn("res://scripts/ending_screen.gd")
	screen.call("present", "the_escape")
	if not paused:
		_fail("ending screen did not pause")
	screen.call("_on_main_menu")
	if _case().has_locked_ending() or bool(screen.call("is_open")) or paused:
		_fail("main menu leave did not reset and unpause")
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_fail("main menu leave left the mouse hidden")
	_free(screen)


func _check_sector_and_lockers() -> void:
	_calm()
	_case().reset()
	Lang.current_lang = "ar"
	var panel := _spawn("res://scripts/hidden_sector_panel.gd")
	var player := _player_stub()
	panel.call("interact", player)
	if bool(panel.call("is_revealed")):
		_fail("S-09 revealed before the deduction")
	if str(panel.call("get_last_feedback")) != "لوحة طوارئ مقفولة بقفل إلكتروني — خط الطاقة المخفي ما زال يعمل لكنك تحتاج لفهم مصدره أولاً":
		_fail("S-09 sealed Arabic text drifted")
	Lang.current_lang = "en"
	panel.call("interact", player)
	if str(panel.call("get_last_feedback")) != "Electronically sealed auxiliary panel — an unlisted power line is still active, but you need to deduce its source first":
		_fail("S-09 sealed English text drifted")
	if bool(panel.call("is_log_open")):
		_fail("S-09 log opened before the deduction")
	_case().discover_evidence("note_4")
	_case().discover_evidence("electric_plan")
	if _case().try_deduction("note_4", "electric_plan") != "hidden_sector":
		_fail("hidden_sector deduction did not unlock")
	panel.call("interact", player)
	if not bool(panel.call("is_revealed")) or not bool(panel.call("is_log_open")):
		_fail("S-09 did not open after the deduction")
	var log_text: String = str(panel.call("get_last_feedback"))
	if not log_text.contains("S-09") or not log_text.contains("Hassan") or not log_text.contains("holding cell"):
		_fail("S-09 log drifted: %s" % log_text)
	panel.call("close_log")
	if bool(panel.call("is_log_open")) or paused:
		_fail("S-09 log did not close cleanly")
	_free(panel)

	Lang.current_lang = "en"
	var west := _spawn("res://scripts/hiding_locker.gd")
	west.name = "LockerWest"
	var east := _spawn("res://scripts/hiding_locker.gd")
	east.name = "LockerEast"
	if not str(west.call("get_prompt", player)).contains("Inspect Locker"):
		_fail("LockerWest prompt is not inspection")
	west.call("interact", player)
	east.call("interact", player)
	west.call("interact", null)
	east.call("get_prompt", null)
	var west_text: String = str(west.call("get_last_inspection"))
	var east_text: String = str(east.call("get_last_inspection"))
	if not west_text.contains("nail") or not east_text.contains("coat"):
		_fail("locker inspection copy drifted")
	if bool(player.call("did_hide")):
		_fail("inspection mode hid the player")
	Lang.current_lang = "ar"
	if not str(east.call("get_prompt", player)).contains("فحص الدولاب"):
		_fail("Arabic locker prompt drifted")
	west.call("interact", player)
	if not str(west.call("get_last_inspection")).contains("أظافر"):
		_fail("LockerWest Arabic inspection drifted")
	var quiet := _node_with_source("extends Node\nvar monster_enabled: bool = false\nfunc _ready() -> void:\n\tadd_to_group(\"monster\")\n", "QuietMonster")
	if not str(west.call("get_prompt", player)).contains("فحص الدولاب"):
		_fail("disabled monster forced hiding")
	_free(quiet)
	var hunter := _node_with_source("extends Node\nvar monster_enabled: bool = true\nfunc _ready() -> void:\n\tadd_to_group(\"monster\")\n", "ActiveMonster")
	Lang.current_lang = "en"
	if str(west.call("get_prompt", player)) != Lang.t("hide_locker"):
		_fail("active monster did not restore hiding prompt")
	west.call("interact", player)
	if not bool(player.call("did_hide")):
		_fail("active monster did not hide")
	_free(hunter)
	_free(west)
	_free(east)
	_free(player)


func _check_scenes() -> void:
	_calm()
	_case().reset()
	var menu_res: Resource = load("res://scenes/main_menu.tscn")
	if not (menu_res is PackedScene):
		_fail("main_menu.tscn did not load")
		return
	var menu := (menu_res as PackedScene).instantiate()
	root.add_child(menu)
	_stop_audio_players(menu)
	_free(menu)
	var main_res: Resource = load("res://scenes/main.tscn")
	if not (main_res is PackedScene):
		_fail("main.tscn did not load")
		return
	var main := (main_res as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var term := main.find_child("SecurityTerminal", true, false) as Area3D
	var sector := main.find_child("HiddenSectorPanel", true, false) as Area3D
	var camera_gap := main.find_child("EvidenceCameraGap", true, false) as Node3D
	var plan := main.find_child("EvidenceElectricPlan", true, false) as Node3D
	var west := main.find_child("LockerWest", true, false)
	var east := main.find_child("LockerEast", true, false)
	if term == null or term.collision_layer != 2:
		_fail("SecurityTerminal missing or not on collision layer 2")
	elif camera_gap != null and term.global_position.distance_to(camera_gap.global_position) < 0.45:
		_fail("SecurityTerminal overlaps EvidenceCameraGap")
	if sector == null or sector.collision_layer != 2:
		_fail("HiddenSectorPanel missing or not on collision layer 2")
	elif plan != null and sector.global_position.distance_to(plan.global_position) < 0.35:
		_fail("HiddenSectorPanel overlaps EvidenceElectricPlan")
	var walker := _player_stub()
	if west != null:
		west.call("interact", walker)
		if str(west.call("get_last_inspection")).is_empty():
			_fail("LockerWest inspection returned empty in main.tscn")
	else:
		_fail("LockerWest missing")
	if east != null:
		east.call("interact", walker)
		if str(east.call("get_last_inspection")).is_empty():
			_fail("LockerEast inspection returned empty in main.tscn")
	else:
		_fail("LockerEast missing")
	_free(walker)
	_stop_audio_players(main)
	_free(main)
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	if paused:
		paused = false


func _unlock_all_deductions() -> void:
	for evidence_id: String in CaseScript.EVIDENCE_ORDER:
		_case().discover_evidence(evidence_id)
	_case().try_deduction("shift_schedule", "camera_gap")
	_case().try_deduction("note_2", "doctor_signature")
	_case().try_deduction("note_4", "electric_plan")


func _case():
	return root.get_node("InvestigationManager")


func _calm() -> void:
	paused = false
	_case().reset()


func _tap_escape(node: Node) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.echo = false
	event.physical_keycode = KEY_ESCAPE
	node.call("_input", event)


func _spawn(path: String) -> Node:
	var loaded: Resource = load(path)
	var node: Node = (loaded as GDScript).new()
	root.add_child(node)
	return node


func _player_stub() -> Node:
	return _node_with_source("extends Node3D\nvar hid: bool = false\nvar notes: Array[String] = []\nfunc show_notification(msg: String, _duration: float = 3.5) -> void:\n\tnotes.append(msg)\nfunc toggle_hide_in_locker(_locker: Node) -> void:\n\thid = true\nfunc last_note() -> String:\n\tif notes.is_empty():\n\t\treturn \"\"\n\treturn notes[notes.size() - 1]\nfunc did_hide() -> bool:\n\treturn hid\n", "CasePlayer")


func _node_with_source(source: String, node_name: String) -> Node:
	var script := GDScript.new()
	script.source_code = source
	var err := script.reload()
	if err != OK:
		_fail("stub failed to compile: %s (%s)" % [node_name, err])
	var node: Node
	if source.begins_with("extends Node3D"):
		node = Node3D.new()
	else:
		node = Node.new()
	node.name = node_name
	node.set_script(script)
	root.add_child(node)
	return node


func _free(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.free()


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
