extends Node
## Case 09 runtime investigation state.
## Evidence, profiles, and deductions live here. This autoload never writes
## settings and never triggers the escape win (see evaluate_ending).

signal evidence_discovered(evidence_id: String)
signal deduction_unlocked(deduction_id: String)
signal investigation_updated()

const CASE_ID := "case_09"
const ENDING_ID := "case_09_truth"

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
		"clue_ar": "تحذير الوردية الأخيرة: الصوت والضوء يكشفان مكان من يتحرك داخل العنبر.",
		"clue_en": "Last-shift warning: sound and light give away anyone moving inside the ward.",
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
		"clue_ar": "تقرير سري بلهجة سريرية. يصف كائنًا يبحث عن الضوء إذا غاب الصوت، وعن الصوت إذا انطفأت الأنوار.",
		"clue_en": "A confidential report in a clinical tone. It describes a subject that searches for light when sound is gone, and for sound when the lights die.",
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
		"clue_ar": "إفادة بضمير المتكلم. طُلب منه ألا يتحرك وألا ينظر إلى الممر، ثم سمع شيئًا يجرّ قدميه.",
		"clue_en": "A first-person statement. He was told not to move and not to look into the corridor, then heard something dragging its feet.",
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
		"clue_ar": "قبل الإغلاق: المصابيح الاحتياطية وانعكاس الضوء، ثم اندفاع نحو صوت أدوات سقطت.",
		"clue_en": "Before lockdown: backup lamps and reflected light, then a rush toward the sound of dropped tools.",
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
		"clue_ar": "صورة لجدول المناوبات. وقت خروج الممرضة المكتوب لا يستقيم مع بقية الخانات.",
		"clue_en": "A photograph of the shift board. The nurse's written departure time does not line up with the rest of the grid.",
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
		"clue_ar": "سجل أمن ناقص. الدقائق التي تغطي مخرج الجناح مقطوعة، والشريط يقفز إلى الأمام.",
		"clue_en": "A broken security log. The minutes covering the ward exit are missing, and the tape jumps forward.",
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
		"clue_ar": "توقيع دكتور حسن بخط يده على ورقة إدارية من العنبر ٩.",
		"clue_en": "Dr. Hassan's signature, in his own hand, on an administrative sheet from Ward 9.",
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
		"clue_ar": "مخطط تمديدات لا يطابق خريطة الجناح المعلّقة. دائرة واحدة داخل العنبر ٩ بلا غرفة معلنة.",
		"clue_en": "A wiring plan that does not match the posted ward map. One circuit inside Ward 9 has no listed room.",
		"tag_ar": "فني الكهرباء",
		"tag_en": "The Electrician",
	},
}

const DEDUCTIONS: Dictionary = {
	"timeline_forgery": {
		"a": "shift_schedule",
		"b": "camera_gap",
		"title_ar": "تزوير الخط الزمني",
		"title_en": "Timeline Forgery",
		"body_ar": "جدول المناوبات وتسجيل الكاميرا معًا يثبتان أن سجلات المغادرة زُوِّرت.",
		"body_en": "The shift schedule and the missing camera log together prove the departure logs were falsified.",
	},
	"doctor_culpability": {
		"a": "note_2",
		"b": "doctor_signature",
		"title_ar": "مسؤولية دكتور حسن",
		"title_en": "Dr. Hassan's Culpability",
		"body_ar": "تقرير دكتور حسن وتوقيعه يكشفان رواية مضلِّلة ومسؤوليته المباشرة: دبّر اختفاءه وغطّى قضية المريض ٠٩.",
		"body_en": "Dr. Hassan's report and his signature expose a misleading narrative and his direct responsibility: he staged his own disappearance and covered up Patient 09's case.",
	},
	"hidden_sector": {
		"a": "note_4",
		"b": "electric_plan",
		"title_ar": "القطاع المخفي",
		"title_en": "Hidden Sector",
		"body_ar": "ملاحظة الفني ومخطط الكهرباء يثبتان وجود غرفة مخفية غير مرسومة داخل العنبر ٩.",
		"body_en": "The electrician's note and the wiring plan prove an unmapped hidden room exists inside Ward 9.",
	},
}

var _discovered: Dictionary = {}
var _unlocked: Dictionary = {}


func discover_evidence(id: String) -> bool:
	if not EVIDENCE.has(id) or _discovered.has(id):
		return false
	_discovered[id] = true
	evidence_discovered.emit(id)
	investigation_updated.emit()
	return true


func has_evidence(id: String) -> bool:
	return _discovered.has(id)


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


func reset_case() -> void:
	_discovered.clear()
	_unlocked.clear()
	investigation_updated.emit()


func get_case_snapshot() -> Dictionary:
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
		"ending": evaluate_ending(),
	}


## Read-only helper for Phase 9D. Does not change win state or settings.
func evaluate_ending() -> Dictionary:
	var evidence_complete := get_discovered_count() == get_total_evidence_count()
	var deductions_complete := get_unlocked_deduction_count() == get_total_deduction_count()
	var ending_id := ENDING_ID if deductions_complete else ""
	return {
		"case_id": CASE_ID,
		"ending_id": ending_id,
		"ending_ready": deductions_complete,
		"evidence_complete": evidence_complete,
		"deductions_complete": deductions_complete,
		"discovered_count": get_discovered_count(),
		"unlocked_deduction_count": get_unlocked_deduction_count(),
		"mutates_win_state": false,
	}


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
