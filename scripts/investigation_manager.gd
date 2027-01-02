extends Node
## Case 09 runtime investigation state.
## Evidence, profiles, and deductions live here. lock_ending() records the
## player's irreversible Phase 9D-2 decision. It never writes settings and
## never triggers the escape win by itself. evaluate_ending() stays a
## read-only suggestion and does not overwrite a locked choice.

signal evidence_discovered(evidence_id: String)
signal deduction_unlocked(deduction_id: String)
signal investigation_updated()

const CASE_ID := "case_09"

const EVIDENCE_ORDER: PackedStringArray = [
	"note_1",
	"note_2",
	"note_3",
	"note_4",
	"shift_schedule",
	"camera_gap",
	"doctor_signature",
	"electric_plan",
]

const CHARACTER_ORDER: PackedStringArray = [
	"nurse",
	"doctor",
	"electrician",
	"patient_09",
]

const DEDUCTION_ORDER: PackedStringArray = [
	"timeline_forgery",
	"doctor_culpability",
	"hidden_sector",
]

const CHARACTERS: Dictionary = {
	"nurse": {
		"name_ar": "الممرضة",
		"name_en": "The Nurse",
		"role_ar": "ممرضة الجناح",
		"role_en": "Ward Nurse",
	},
	"doctor": {
		"name_ar": "دكتور حسن",
		"name_en": "Dr. Hassan",
		"role_ar": "الطبيب المناوب",
		"role_en": "Attending Physician",
	},
	"electrician": {
		"name_ar": "فني الكهرباء",
		"name_en": "The Electrician",
		"role_ar": "فني الصيانة",
		"role_en": "Maintenance Electrician",
	},
	"patient_09": {
		"name_ar": "المريض ٠٩",
		"name_en": "Patient 09",
		"role_ar": "نزيل العنبر ٩",
		"role_en": "Ward 9 Patient",
	},
}

const EVIDENCE: Dictionary = {
	"note_1": {
		"kind": "lore_note",
		"note_id": 1,
		"character_id": "nurse",
		"reserved": false,
		"title_ar": "مذكرة الممرضة",
		"title_en": "Nurse's Note",
		"clue_ar": "الدكتور حسن قالّي أسيب خانة وقت الخروج فاضية، وقال إنه هيظبط الورق بنفسه آخر الوردية. بس أنا مش مرتاحة... أنا لسه في العنبر، ومع ذلك سمعت إن اسمي اتسجل إني مشيت.",
		"clue_en": "Dr. Hassan told me to leave my exit time blank. He said he'd fix the records later. But I'm still in the ward, and somehow the log says I've already left.",
		"tag_ar": "الممرضة",
		"tag_en": "The Nurse",
	},
	"note_2": {
		"kind": "lore_note",
		"note_id": 2,
		"character_id": "doctor",
		"reserved": false,
		"title_ar": "تقرير دكتور حسن",
		"title_en": "Dr. Hassan's Report",
		"clue_ar": "لازم أوضح نقطة مهمة: المريض 09 مش شاهد موثوق. عنده عادة غريبة إنه يكرر أصوات الطاقم اللي بيسمعها من السماعات. لو سمعتوا صوتي أو صوت الممرضة بعد فصل الكهرباء، ما تعتمدوش عليه. ممكن يكون تسجيل قديم. وبالمناسبة، السجل الإلكتروني بيتقفل تلقائي ومحدش يقدر يغيّر بياناته.",
		"clue_en": "Patient 09 is not a reliable witness. He imitates staff voices heard through the speakers. Any voice heard after the blackout may be an old recording. Electronic records lock automatically and cannot be altered.",
		"tag_ar": "دكتور حسن",
		"tag_en": "Dr. Hassan",
	},
	"note_3": {
		"kind": "lore_note",
		"note_id": 3,
		"character_id": "patient_09",
		"reserved": false,
		"title_ar": "إفادة المريض ٠٩",
		"title_en": "Patient 09's Statement",
		"clue_ar": "أنا ما خرجتش من الأوضة... والله ما خرجت. في حد فتح الباب من برّه وقال لي: استنى هنا ومتردش على حد. وبعدها سمعت صوت الدكتور من السماعة بيقول إن أنا هربت. هو ليه بيقول كده؟",
		"clue_en": "I never left the room. Someone opened the door from outside and told me to stay quiet. Then I heard the doctor announce that I had escaped. Why would he say that?",
		"tag_ar": "المريض ٠٩",
		"tag_en": "Patient 09",
	},
	"note_4": {
		"kind": "lore_note",
		"note_id": 4,
		"character_id": "electrician",
		"reserved": false,
		"title_ar": "ملاحظة فني الكهرباء",
		"title_en": "Electrician's Note",
		"clue_ar": "أنا راجعت لوحة B-3 قبل ما النور يقطع. فيه خط كهربا مكمل شغال لوحده، ومش ظاهر في المخطط الرسمي. الخط نازل لمكان مش موجود في خرائط المستشفى. سألت عنه، واتقال لي ما أقربش منه تاني.",
		"clue_en": "I checked panel B-3 before the blackout. One circuit stays powered independently, but it isn't on the official plan. It leads somewhere missing from the hospital maps. I was told to leave it alone.",
		"tag_ar": "فني الكهرباء",
		"tag_en": "The Electrician",
	},
	"shift_schedule": {
		"kind": "physical",
		"note_id": 0,
		"character_id": "nurse",
		"reserved": true,
		"title_ar": "صورة جدول المناوبات",
		"title_en": "Shift Schedule",
		"clue_ar": "جدول الوردية الأصلي: الممرضة حتى 00:00، فني الكهرباء حتى 00:30، دكتور حسن تصريح إغلاق ومتابعة حتى 01:30. تحت الجدول ورقة حركة ملحقة مكتوبة بخط واحد: 22:40، 23:05، و23:52. وفي خانة دكتور حسن: آخر ظهور 00:20.",
		"clue_en": "Original shift roster: Nurse until 00:00, Electrician until 00:30, Dr. Hassan authorized until 01:30. An attached movement sheet lists earlier departures (22:40, 23:05, 23:52) and reports Hassan missing at 00:20.",
		"tag_ar": "الممرضة",
		"tag_en": "The Nurse",
	},
	"camera_gap": {
		"kind": "physical",
		"note_id": 0,
		"character_id": "nurse",
		"reserved": true,
		"title_ar": "تسجيل كاميرا ناقص",
		"title_en": "Missing Camera Log",
		"clue_ar": "ملف كاميرا الممر C-2 ناقص بالكامل من 23:16 إلى 23:51. النسخ الاحتياطية المستقلة لسه موجودة: A-1 الممرضة 23:18، B-3 فني الكهرباء 23:42، غرفة A9 المريض 09 00:07، بوابة الخدمة دكتور حسن 01:12.",
		"clue_en": "Camera C-2 footage is missing from 23:16 to 23:51. Independent backups remain: Nurse at 23:18 (A-1), Electrician at 23:42 (B-3), Patient 09 at 00:07 (Room A9), and Dr. Hassan at the service gate at 01:12.",
		"tag_ar": "الممرضة · خط الأمن الزمني",
		"tag_en": "The Nurse · Security Timeline",
	},
	"doctor_signature": {
		"kind": "physical",
		"note_id": 0,
		"character_id": "doctor",
		"reserved": true,
		"title_ar": "توقيع دكتور حسن",
		"title_en": "Dr. Hassan's Signature",
		"clue_ar": "طلب تفعيل صلاحية التعديل اليدوي لسجل الدخول والخروج — الساعة 00:34. اعتماد المسؤول: د. حسن. ملاحظة بخط اليد: يُسمح بإدخال التوقيتات بأثر رجعي.",
		"clue_en": "Manual override request for entry and exit records — 00:34. Authorized by Dr. Hassan. Handwritten note: Retrospective time entries permitted.",
		"tag_ar": "دكتور حسن",
		"tag_en": "Dr. Hassan",
	},
	"electric_plan": {
		"kind": "physical",
		"note_id": 0,
		"character_id": "electrician",
		"reserved": true,
		"title_ar": "مخطط الكهرباء",
		"title_en": "Hidden Wiring Plan",
		"clue_ar": "النسخة الرسمية من مخطط B-3 مفيهاش أي توصيلات إضافية. تحت طبقة تصحيح قديمة ظهر مسار كهرباء احتياطي متصل بلوحة B-3 وواصل لقطاع مكتوب عليه S-09، مش موجود في مخطط المستشفى الحالي.",
		"clue_en": "The official B-3 plan shows no extra circuits. Beneath an old correction layer is a backup power route leading to Sector S-09, a section absent from the current hospital maps.",
		"tag_ar": "فني الكهرباء",
		"tag_en": "The Electrician",
	},
}

const DEDUCTIONS: Dictionary = {
	"timeline_forgery": {
		"a": "shift_schedule",
		"b": "camera_gap",
		"title_ar": "تزوير التسلسل الزمني",
		"title_en": "Falsified Timeline",
		"body_ar": "المناوبات كانت لسه مستمرة بعد أوقات الخروج المكتوبة، والنسخ الاحتياطية أثبتت إن الشخصيات الأربعة ظهروا بعد الأوقات المسجلة. يبقى سجل الحركة اتزوّر عشان يغيّر ترتيب الأحداث ويخفي اللي حصل فعلًا.",
		"body_en": "Shifts were still active after the written departure times, and backups prove all four appeared later. The movement log was forged to cover up what actually happened.",
	},
	"doctor_culpability": {
		"a": "note_2",
		"b": "doctor_signature",
		"title_ar": "تورط دكتور حسن",
		"title_en": "Dr. Hassan's Cover-Up",
		"body_ar": "حسن أكد إن السجل الإلكتروني مستحيل يتعدل، لكن توقيعه الساعة 00:34 — بعد اختفائه المزعوم بـ14 دقيقة — بيثبت إنه اعتمد صلاحية التعديل اليدوي بنفسه. تحذيره من المريض 09 كان وسيلة لتشكيك أي حد يحقق في الشاهد الوحيد.",
		"body_en": "Hassan claimed electronic logs cannot be altered, yet his signature at 00:34—14 minutes after his claimed disappearance—authorized manual overrides. His warning about Patient 09 aimed to discredit the only witness.",
	},
	"hidden_sector": {
		"a": "note_4",
		"b": "electric_plan",
		"title_ar": "القطاع المخفي",
		"title_en": "The Hidden Sector",
		"body_ar": "فني الكهرباء اكتشف خط شغال رغم فصل النور، والمخطط كشف إن الخط ده رايح لقطاع S-09 المخفي. يبقى فيه جزء من المستشفى كان شغال بعيد عن الأنظمة الرسمية، وده المكان المرتبط ببرنامج المراقبة غير المصرح بيه.",
		"body_en": "The electrician found a powered line during the blackout, and the hidden blueprint traces it to Sector S-09—an off-record section tied to the unauthorized surveillance program.",
	},
}

const ESCAPE_S09_AR: String = "نزلتَ إلى القطاع S-09 ورأيت الحقيقة في الأسفل: غرفةً قالوا إنها غير موجودة، وملفًا كُتب عليه ألا يُؤرشف، وجملةً على الجدار تقول إن أحدهم لم يخرج. ثم صعدتَ وفتحت البوابة وخرجتَ دون أن تكتب التقرير. ظل المريض 09 متهماً، وبقي القطاع خارج كل الخرائط. أُغلقت الأبواب خلفك لا لأن الحقيقة وصلت إلى أحد، بل لأنك اخترت أن تمشي وأنت تعرفها."
const ESCAPE_S09_EN: String = "You descended into Sector S-09 and saw the truth below: a room they insisted did not exist, a file marked do not archive, and a sentence on the wall saying someone never left. Then you climbed back, opened the gate, and walked out without filing the report. Patient 09 remained the accused, and the sector stayed off every map. The doors closed behind you—not because the truth had been delivered, but because you chose to leave knowing it."

const ENDING_ORDER: PackedStringArray = [
	"the_truth",
	"the_escape",
	"the_last_recording",
]

const ENDINGS: Dictionary = {
	"the_truth": {
		"title_ar": "الحقيقة الكاملة",
		"title_en": "The Truth",
		"body_ar": "حين اجتمعت الأدلة، انهارت الرواية التي أراد المستشفى أن يصدقها الجميع. كشف مسار الطاقة المخفي أن القطاع S-09 لم يكن مجرد غرفة منسية، بل مكاناً أُخفي عمداً عن السجلات. كان دكتور حسن وراء برنامج المراقبة والاختفاءات، ثم دبّر اختفاءه ليهرب من المحاسبة. أما المريض 09 فلم يكن الجاني؛ كان الضحية والشاهد الذي حاولوا إسكاته. للمرة الأولى، خرجت القضية رقم 09 من الظلام.",
		"body_en": "When the clues finally came together, the hospital's official story began to collapse. The hidden power line revealed that Sector S-09 was no forgotten room, but a place deliberately erased from the records. Dr. Hassan had orchestrated the surveillance program and the disappearances, then staged his own disappearance to escape accountability. Patient 09 was never the culprit; he was the victim and the witness they tried to silence. For the first time, Case 09 emerged from the dark.",
	},
	"the_escape": {
		"title_ar": "الخروج بدون الحقيقة",
		"title_en": "The Escape",
		"body_ar": "فتحت البوابة وغادرت المستشفى قبل أن تكتمل الصورة. لم تكتب تقريراً، ولم تربط السجلات بالمخطط الذي يقود إلى S-09. ظل المريض 09 متهماً، وظل القطاع المخفي خارج خرائط المستشفى. أُغلقت الأبواب خلفك، لا لأن الحقيقة انكشفت، بل لأنك اخترت الرحيل. وفي أعماق العنبر، بقي السر كما كان: مدفوناً، ومنتظراً.",
		"body_en": "You opened the gate and left the hospital before the picture was complete. You filed no report and never connected the records to the hidden route leading to S-09. Patient 09 remained the accused, while the hidden sector stayed outside the hospital maps. The doors closed behind you—not because the truth had been uncovered, but because you chose to leave. Deep inside the ward, the secret remained buried, waiting.",
	},
	"the_last_recording": {
		"title_ar": "آخر تسجيل",
		"title_en": "The Last Recording",
		"body_ar": "اخترت أن تصدّق رواية دكتور حسن؛ كان صوته هادئاً، وكلماته بدت أكثر إقناعاً من الأدلة المتناثرة. أُغلقت القضية باسم المريض 09، وبقي توقيع حسن وسجلات التعديل بلا تفسير. غادرت العنبر مقتنعاً أنك وصلت إلى الحقيقة، وأنك أنهيت ما جئت من أجله. لكن حسن كان قد سبقك إلى الخارج، حاملاً معه سره الأخير. وبقي التسجيل وحده شاهداً على الحقيقة التي لم ترغب في رؤيتها.",
		"body_en": "You chose to believe Dr. Hassan's account; his calm voice seemed more convincing than the scattered evidence. The case was closed with Patient 09 named as the culprit, while Hassan's signature and the altered records remained unexplained. You left the ward certain that you had found the truth and finished the investigation. But Hassan had already made his escape, taking his final secret with him. Only the recording remained—a witness to the truth you chose not to see.",
	},
}

var _discovered: Dictionary = {}
var _unlocked: Dictionary = {}
var _locked_ending_id: String = ""


func discover_evidence(id: String) -> bool:
	if not EVIDENCE.has(id) or _discovered.has(id):
		return false
	_discovered[id] = true
	evidence_discovered.emit(id)
	investigation_updated.emit()
	return true


func has_evidence(id: String) -> bool:
	return _discovered.has(id)


func get_evidence_display(evidence_id: String) -> Dictionary:
	if not EVIDENCE.has(evidence_id):
		return {}
	var spec: Dictionary = EVIDENCE[evidence_id]
	return {
		"id": evidence_id,
		"title_ar": str(spec["title_ar"]),
		"title_en": str(spec["title_en"]),
		"clue_ar": str(spec["clue_ar"]),
		"clue_en": str(spec["clue_en"]),
		"tag_ar": str(spec["tag_ar"]),
		"tag_en": str(spec["tag_en"]),
		"character_id": str(spec["character_id"]),
	}


func try_deduction(id_a: String, id_b: String) -> String:
	if id_a.is_empty() or id_b.is_empty() or id_a == id_b:
		return ""
	if not has_evidence(id_a) or not has_evidence(id_b):
		return ""
	var wanted := _pair_key(id_a, id_b)
	for deduction_id: String in DEDUCTION_ORDER:
		var spec: Dictionary = DEDUCTIONS[deduction_id]
		if _pair_key(str(spec["a"]), str(spec["b"])) != wanted:
			continue
		if not _unlocked.has(deduction_id):
			_unlocked[deduction_id] = true
			deduction_unlocked.emit(deduction_id)
			investigation_updated.emit()
		return deduction_id
	return ""


func get_discovered_count() -> int:
	return _discovered.size()


func get_total_evidence_count() -> int:
	return EVIDENCE_ORDER.size()


func get_unlocked_deduction_count() -> int:
	return _unlocked.size()


func get_total_deduction_count() -> int:
	return DEDUCTION_ORDER.size()


func get_deduction_requirements(deduction_id: String) -> PackedStringArray:
	if not DEDUCTIONS.has(deduction_id):
		return PackedStringArray()
	var spec: Dictionary = DEDUCTIONS[deduction_id]
	return PackedStringArray([str(spec["a"]), str(spec["b"])])


func reset() -> void:
	reset_case()


func reset_case() -> void:
	_discovered.clear()
	_unlocked.clear()
	_locked_ending_id = ""
	investigation_updated.emit()
	_reset_basement_session()
	_reset_horror_director()


func _reset_horror_director() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var director: Node = tree.root.get_node_or_null(^"HorrorDirector")
	if director != null and director.has_method(&"reset_case"):
		director.call(&"reset_case")


func is_deduction_unlocked(deduction_id: String) -> bool:
	return _unlocked.has(deduction_id)


func has_deduction(id: String) -> bool:
	return _unlocked.has(id)


func has_locked_ending() -> bool:
	return not _locked_ending_id.is_empty()


func get_locked_ending_id() -> String:
	return _locked_ending_id


## Requirement check only. A locked decision does not flip this back to false,
## so the terminal can still show the chosen action's player-facing label.
func is_ending_eligible(ending_id: String) -> bool:
	if ending_id == "the_truth":
		return get_total_deduction_count() > 0 and get_unlocked_deduction_count() == get_total_deduction_count()
	if ending_id == "the_last_recording":
		return has_evidence("note_2")
	if ending_id == "the_escape":
		return true
	return false


func can_lock_ending(ending_id: String) -> bool:
	if has_locked_ending():
		return false
	return is_ending_eligible(ending_id)


func lock_ending(ending_id: String) -> bool:
	if not can_lock_ending(ending_id):
		return false
	_locked_ending_id = ending_id
	investigation_updated.emit()
	return true


func get_case_snapshot() -> Dictionary:
	var committed := get_locked_ending_id() if has_locked_ending() else evaluate_ending()
	return {
		"case_id": CASE_ID,
		"discovered_count": get_discovered_count(),
		"total_evidence": get_total_evidence_count(),
		"unlocked_deduction_count": get_unlocked_deduction_count(),
		"total_deductions": get_total_deduction_count(),
		"discovered_ids": _ids_in_order(EVIDENCE_ORDER, _discovered),
		"unlocked_ids": _ids_in_order(DEDUCTION_ORDER, _unlocked),
		"evidence": _evidence_rows(),
		"characters": _character_rows(),
		"deductions": _deduction_rows(),
		"ending": committed,
		"locked_ending": get_locked_ending_id(),
	}


## Read-only helper for Phase 9D. Does not change win state or settings.
## the_truth wins once every deduction is unlocked. Otherwise a trusted
## doctor narrative is the_last_recording, and every other state is the_escape.
func evaluate_ending(trusted_doctor_narrative: bool = false) -> String:
	if get_unlocked_deduction_count() == get_total_deduction_count():
		return "the_truth"
	if trusted_doctor_narrative:
		return "the_last_recording"
	return "the_escape"


func get_ending_data(ending_id: String) -> Dictionary:
	if not ENDING_ORDER.has(ending_id) or not ENDINGS.has(ending_id):
		return {}
	var spec: Dictionary = ENDINGS[ending_id]
	var body_ar: String = str(spec["body_ar"])
	var body_en: String = str(spec["body_en"])
	if ending_id == "the_escape" and _visited_s09():
		body_ar = ESCAPE_S09_AR
		body_en = ESCAPE_S09_EN
	return {
		"id": ending_id,
		"title_ar": str(spec["title_ar"]),
		"title_en": str(spec["title_en"]),
		"body_ar": body_ar,
		"body_en": body_en,
	}


func _visited_s09() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return false
	var session: Node = tree.root.get_node_or_null("BasementSession")
	if session == null:
		return false
	return bool(session.get("visited_basement"))


func _reset_basement_session() -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var session: Node = tree.root.get_node_or_null("BasementSession")
	if session != null and session.has_method("reset_session"):
		session.call("reset_session")


func _ids_in_order(order: PackedStringArray, bag: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for item_id: String in order:
		if bag.has(item_id):
			ids.append(item_id)
	return ids


func _pair_key(id_a: String, id_b: String) -> String:
	if id_a < id_b:
		return id_a + "\n" + id_b
	return id_b + "\n" + id_a


func _evidence_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for evidence_id: String in EVIDENCE_ORDER:
		var spec: Dictionary = EVIDENCE[evidence_id]
		var found := _discovered.has(evidence_id)
		rows.append({
			"id": evidence_id,
			"discovered": found,
			"kind": str(spec["kind"]),
			"note_id": int(spec["note_id"]),
			"character_id": str(spec["character_id"]),
			"reserved": bool(spec["reserved"]),
			"title_ar": str(spec["title_ar"]) if found else "",
			"title_en": str(spec["title_en"]) if found else "",
			"clue_ar": str(spec["clue_ar"]) if found else "",
			"clue_en": str(spec["clue_en"]) if found else "",
			"tag_ar": str(spec["tag_ar"]) if found else "",
			"tag_en": str(spec["tag_en"]) if found else "",
		})
	return rows


func _deduction_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var index := 1
	for deduction_id: String in DEDUCTION_ORDER:
		var spec: Dictionary = DEDUCTIONS[deduction_id]
		var unlocked := _unlocked.has(deduction_id)
		rows.append({
			"id": deduction_id,
			"index": index,
			"unlocked": unlocked,
			"title_ar": str(spec["title_ar"]) if unlocked else "",
			"title_en": str(spec["title_en"]) if unlocked else "",
			"body_ar": str(spec["body_ar"]) if unlocked else "",
			"body_en": str(spec["body_en"]) if unlocked else "",
		})
		index += 1
	return rows


func _character_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for character_id: String in CHARACTER_ORDER:
		var ident: Dictionary = CHARACTERS[character_id]
		var copy := _character_copy(character_id)
		var revealed := bool(copy["revealed"])
		rows.append({
			"id": character_id,
			"revealed": revealed,
			"stage": str(copy["stage"]),
			"name_ar": str(ident["name_ar"]) if revealed else "",
			"name_en": str(ident["name_en"]) if revealed else "",
			"role_ar": str(ident["role_ar"]) if revealed else "",
			"role_en": str(ident["role_en"]) if revealed else "",
			"summary_ar": str(copy["summary_ar"]),
			"summary_en": str(copy["summary_en"]),
		})
	return rows


func _found_for(character_id: String) -> Dictionary:
	var found: Dictionary = {}
	for evidence_id: String in EVIDENCE_ORDER:
		var spec: Dictionary = EVIDENCE[evidence_id]
		if str(spec["character_id"]) != character_id:
			continue
		if _discovered.has(evidence_id):
			found[evidence_id] = true
	return found


func _character_copy(character_id: String) -> Dictionary:
	var found := _found_for(character_id)
	match character_id:
		"nurse":
			return _nurse_copy(found)
		"doctor":
			return _doctor_copy(found)
		"electrician":
			return _electrician_copy(found)
		"patient_09":
			return _patient_copy(found)
		_:
			return _sealed_copy()


func _nurse_copy(found: Dictionary) -> Dictionary:
	if _unlocked.has("timeline_forgery"):
		return _copy(
			"exposed",
			"سجلات المغادرة زُوِّرت. الممرضة لم تغادر في الوقت المكتوب على الجدول.",
			"The departure logs were falsified. The nurse did not leave at the time written on the board."
		)
	if found.has("shift_schedule") and found.has("camera_gap"):
		return _copy(
			"conflict",
			"الجدول والكاميرا لا يتفقان على لحظة خروجها. السجل مكسور، ولم يُحسم بعد.",
			"The board and the camera disagree about the moment she left. The log is broken, and it is not settled yet."
		)
	if found.has("note_1") and found.has("shift_schedule"):
		return _copy(
			"partial",
			"تركت تحذير الوردية الأخيرة، وجدول المناوبات يكتب لها وقت خروج لا يطابق بقية الخانات.",
			"She left a last-shift warning, and the shift board gives her a departure time that does not match the rest of the grid."
		)
	if found.has("note_1") and found.has("camera_gap"):
		return _copy(
			"partial",
			"تركت تحذير الوردية الأخيرة، وسجل الكاميرا يبتلع لحظة خروجها.",
			"She left a last-shift warning, and the camera log swallows the moment she left."
		)
	if found.has("shift_schedule"):
		return _copy(
			"partial",
			"صورتها في جدول المناوبات. وقت الخروج المكتوب لا يستقيم مع بقية الخانات.",
			"She shows up on a photographed shift board. The written departure time does not fit the rest of the grid."
		)
	if found.has("camera_gap"):
		return _copy(
			"partial",
			"سجل الكاميرا يقفز فوق الدقائق التي يُفترض أنها غادرت فيها.",
			"The camera log jumps over the minutes she was supposed to leave."
		)
	if found.has("note_1"):
		return _copy(
			"noted",
			"ممرضة الوردية الأخيرة. حذّرت أن الصوت والضوء يكشفان من يتحرك داخل العنبر.",
			"Nurse on the last shift. She warned that sound and light give away anyone moving inside the ward."
		)
	return _sealed_copy()


func _doctor_copy(found: Dictionary) -> Dictionary:
	if _unlocked.has("doctor_culpability"):
		return _copy(
			"exposed",
			"التقرير رواية مضلِّلة، وهو مسؤول مباشرة. دكتور حسن دبّر اختفاءه وغطّى قضية المريض ٠٩.",
			"The report is a misleading narrative, and he is directly responsible. Dr. Hassan staged his own disappearance and covered up Patient 09's case."
		)
	if found.has("note_2") and found.has("doctor_signature"):
		return _copy(
			"conflict",
			"التقرير والتوقيع لا يجتمعان بهدوء. روايته ناقصة، والتناقض ما زال مفتوحًا.",
			"The report and the signature do not sit quietly together. His account is incomplete, and the contradiction is still open."
		)
	if found.has("note_2"):
		return _copy(
			"noted",
			"كتب تقريرًا سريًا بلهجة سريرية عن كائن يتبع الصوت ثم الضوء. يقدّم نفسه كمن يوثّق الحالة فحسب.",
			"He filed a confidential clinical report about a subject that follows sound, then light. He presents himself only as the one documenting the case."
		)
	if found.has("doctor_signature"):
		return _copy(
			"partial",
			"توقيعه بخط يده على ورقة إدارية من العنبر ٩. الورقة وحدها لا تقول ماذا فعل.",
			"His own signature is on an administrative sheet from Ward 9. The sheet alone does not say what he did."
		)
	return _sealed_copy()


func _electrician_copy(found: Dictionary) -> Dictionary:
	if _unlocked.has("hidden_sector"):
		return _copy(
			"exposed",
			"داخل العنبر ٩ غرفة مخفية غير مرسومة على خريطة الجناح.",
			"An unmapped hidden room exists inside Ward 9."
		)
	if found.has("note_4") and found.has("electric_plan"):
		return _copy(
			"conflict",
			"ملاحظته والمخطط يشيران إلى دائرة بلا غرفة. الخريطة ناقصة، والثغرة لم تُسمَّ بعد.",
			"His note and the plan point to a circuit with no room. The map is incomplete, and the gap has not been named yet."
		)
	if found.has("electric_plan"):
		return _copy(
			"partial",
			"مخطط تمديدات لا يطابق الخريطة المعلّقة. دائرة داخل العنبر ٩ بلا غرفة معلنة.",
			"A wiring plan that does not match the posted map. One circuit inside Ward 9 has no listed room."
		)
	if found.has("note_4"):
		return _copy(
			"noted",
			"قبل الإغلاق حذّر من المصابيح الاحتياطية قرب العنبر ٩. الضوء المنعكس وصوت الأدوات سحبا ما في الممر.",
			"Before lockdown he warned against the backup lamps near Ward 9. Reflected light and the sound of tools drew in whatever walks the corridor."
		)
	return _sealed_copy()


func _patient_copy(found: Dictionary) -> Dictionary:
	var exposed := _unlocked.has("doctor_culpability")
	var has_note := found.has("note_3")
	if exposed and has_note:
		return _copy(
			"exposed",
			"إفادته تبقى شهادة شاهد. قضيته غُطّيت. المريض ٠٩ ضحية وشاهد، وليس ما يمشي في الممر.",
			"His statement still reads as testimony. His case was covered up. Patient 09 is a victim and a witness, not the presence in the corridor."
		)
	if exposed:
		return _copy(
			"exposed",
			"قضيته غُطّيت. المريض ٠٩ ضحية وشاهد، وليس ما يمشي في الممر.",
			"His case was covered up. Patient 09 is a victim and a witness, not the presence in the corridor."
		)
	if has_note:
		return _copy(
			"noted",
			"ترك إفادة مكتوبة. أُمر ألا يتحرك وألا ينظر إلى الممر، ثم سمع شيئًا يجرّ قدميه. شاهد لما جرى، لا حكم بعد.",
			"He left a written statement. He was told not to move and not to look into the corridor, then heard something dragging its feet. A witness to what happened, not a verdict yet."
		)
	return _sealed_copy()


func _sealed_copy() -> Dictionary:
	return _copy("sealed", "لا أدلة كافية في هذا الملف.", "Not enough evidence in this file.")


func _copy(stage: String, summary_ar: String, summary_en: String) -> Dictionary:
	return {
		"stage": stage,
		"summary_ar": summary_ar,
		"summary_en": summary_en,
		"revealed": stage != "sealed",
	}
