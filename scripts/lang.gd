extends RefCounted

const SETTINGS_PATH := "user://ward9_settings.cfg"

static var current_lang: String = "ar"
static var master_volume: float = 0.85
static var mouse_sensitivity: float = 0.0022
static var difficulty: int = 1 # 0 = Easy, 1 = Normal, 2 = Nightmare
static var _loaded: bool = false
static var _cached_theme: Theme = null

const TEXTS := {
	"ar": {
		"title": "العنبر ٩",
		"subtitle": "اعثر على ٣ مفاتيح.. اختبئ في الدواليب.. اهرب حياً",
		"play": "ابدأ اللعب",
		"settings": "الإعدادات",
		"settings_title": "الإعدادات",
		"quality": "الجودة",
		"quality_0": "منخفض",
		"quality_1": "متوسط",
		"quality_2": "عالي",
		"quality_3": "فائق",
		"fps_limit": "حد الإطارات",
		"fps_unlimited": "غير محدود",
		"vsync": "المزامنة العمودية",
		"show_fps": "عرض الإطارات",
		"fullscreen": "ملء الشاشة",
		"opt_on": "تشغيل",
		"opt_off": "إيقاف",
		"controls": "التحكم",
		"quit": "خروج",
		"back": "رجوع",
		"language_btn": "اللغة: العربية",
		"diff_0": "الصعوبة: سهل",
		"diff_1": "الصعوبة: عادي",
		"diff_2": "الصعوبة: كابوس",
		"volume_lbl": "مستوى الصوت: %d%%",
		"sens_lbl": "حساسية الماوس: %d%%",
		"controls_text": "WASD حركة | Shift جري | Ctrl انحناء (لتجاوز الزجاج)\nF كشاف | E تفاعل وأبواب | G رمي زجاجة تشتيت | M خريطة الجناح | J/TAB ملف القضية | ESC إيقاف",
		"hud_hints": "WASD حركة | Shift جري | Ctrl انحناء | F كشاف | E تفاعل | G رمي زجاجة | M خريطة | J/TAB ملف القضية | ESC إيقاف",
		"flashlight_on": "الكشاف [مفتوح]: %d%%",
		"flashlight_off": "الكشاف [مغلق]: %d%%",
		"bottles_hud": "الزجاجات [G للرمي]: %d / 3",
		"stealth_hidden": "مخفي",
		"stealth_quiet": "هادئ",
		"stealth_loud": "صاخب",
		"stealth_flashlight": "الكشاف مرئي",
		"adrenaline_pickup": "[E] حقنة أدرينالين",
		"adrenaline_used": "الأدرينالين نشط — لا استنزاف للطاقة لمدة 10 ثوانٍ",
		"obj_keys": "المفاتيح: %d / %d",
		"obj_escape": "انقطاع الكهرباء! اجرِ لباب الهروب الأخضر!",
		"hiding_hint": "أنت مختبئ — اضغط [E] للخروج من الدولاب",
		"paused": "اللعبة متوقفة",
		"resume": "استئناف اللعب",
		"restart": "إعادة المحاولة",
		"main_menu": "القائمة الرئيسية",
		"you_died": "لقد قُتلت",
		"press_r": "اضغط [R] للمحاولة مجدداً",
		"restart_now": "إعادة الآن",
		"you_escaped": "نجوت وهربت من العنبر ٩!",
		"escape_time": "وقت الهروب: %02d:%02d",
		"escape_rank": "التقييم النهائي: %s",
		"play_again": "العب مجدداً",
		"close_note": "اضغط [E] أو [ESC] لإغلاق المذكرة",
		"map_title": "مخطط العنبر ٩  —  اضغط [M] للإغلاق",
		"map_legend": "أنت (سهم أبيض)   |   باب الهروب (نقطة خضراء/حمراء)",
		"pickup_key": "[E] التقط %s",
		"pickup_battery": "[E] التقط بطارية (+%d%%)",
		"pickup_bottle": "[E] التقط زجاجة فارغة (للتشتيت)",
		"bottle_full": "معك الحد الأقصى من الزجاجات (3/3)",
		"bottle_got": "التقطت زجاجة — اضغط [G] لرميها وتشتيت الوحش",
		"no_bottles": "لا توجد زجاجات معك لرميها!",
		"glass_step": "دست على زجاج مكسور! الوحش سمعك — انحنِ [Ctrl] فوق الزجاج!",
		"alarm_prompt": "[E] تشغيل إنذار التشتيت في الممر الشرقي",
		"alarm_wait": "جهاز الإنذار يعيد الشحن (%d ثانية)...",
		"alarm_fired": "تم تشغيل الإنذار! الوحش يتجه للممر الشرقي الآن!",
		"battery_notif": "تم شحن الكشاف (+%d%%)",
		"key_notif": "حصلت على %s (%d/%d)",
		"all_keys_notif": "انقطعت الكهرباء! معك الـ ٣ مفاتيح — اجرِ لباب الهروب الأخضر!",
		"hide_locker": "[E] اختبئ داخل الدولاب",
		"exit_locker": "[E] اخرج من الدولاب",
		"read_note": "[E] اقرأ المذكرة: %s",
		"open_door": "[E] افتح الباب",
		"close_door": "[E] أغلق الباب",
		"exit_unlock": "[E] افتح باب الهروب وانجُ بحياتك",
		"exit_locked": "باب الهروب مغلق — تحتاج %d/%d مفاتيح",
		"exit_locked_notif": "الباب مغلق! اعثر على المفاتيح الثلاثة أولاً (%d/%d)",
		"exit_sealed_case": "بوابة الخروج مغلقة إلكترونياً — استخدم كمبيوتر غرفة الأمن",
		"exit_toast_case": "تم فتح بوابة الخروج — توجه للخروج من العنبر",
		"inspect_locker": "[E] فحص الدولاب",
		"key_ward": "مفتاح العنبر",
		"key_security": "مفتاح غرفة الأمن",
		"key_morgue": "مفتاح غرفة الفحص",
		"note1_title": "العنبر ٩ — مذكرة الأمن",
		"note1_body": "تم تفعيل الإغلاق التام. المفاتيح الثلاثة ما زالت داخل الجناح.\n\nتحذير: الكائن ٠٩ يصطاد بالصوت والضوء.\n- أطفئ كشافك [F] وانحنِ [Ctrl] فوق الزجاج المكسور.\n- التقط الزجاجات الفارغة وارمِها بـ [G] لتشتيته، وافتح الخريطة بـ [M].",
		"note2_title": "آخر تسجيل للدكتور حسن",
		"note2_body": "في كل مرة يُؤخذ فيها مفتاح، يزداد الكائن غضباً وسرعة.\n\nغرفة الأمن فيها كاميرات مراقبة حية وجهاز إنذار لتشتيت الكائن! وعند أخذ المفتاح الثالث ستنقطع الكهرباء وتعمل صفارة الطوارئ.. لا تنظر خلفك!",
		"note3_title": "تقرير المريض رقم ٠٩",
		"note3_body": "حاولنا إغلاق أبواب الغرف في وجهه.. لكن الأبواب لا توقفه إن سمعك أو رآك تدخل.\n\nاختبئ في الدواليب [E] فقط وهو لا يراك، واستعمل الزجاجات لتفريغ طريقك.",
		"onboard_investigator": "أنت هنا للتحقيق في اختفاءات العنبر 9. افحص المكان، اقرأ المذكرات، واجمع الأدلة. اضغط J أو TAB لفتح ملف القضية وربط الأدلة.",
	},
	"en": {
		"title": "WARD 9",
		"subtitle": "Find 3 Keys. Hide in Lockers. Escape Alive.",
		"play": "PLAY",
		"settings": "SETTINGS",
		"settings_title": "SETTINGS",
		"quality": "Quality",
		"quality_0": "Low",
		"quality_1": "Medium",
		"quality_2": "High",
		"quality_3": "Ultra",
		"fps_limit": "FPS Limit",
		"fps_unlimited": "Unlimited",
		"vsync": "VSync",
		"show_fps": "Show FPS",
		"fullscreen": "Fullscreen",
		"opt_on": "ON",
		"opt_off": "OFF",
		"controls": "CONTROLS",
		"quit": "QUIT",
		"back": "BACK",
		"language_btn": "Language: English",
		"diff_0": "Difficulty: Easy",
		"diff_1": "Difficulty: Normal",
		"diff_2": "Difficulty: Nightmare",
		"volume_lbl": "Master Volume: %d%%",
		"sens_lbl": "Mouse Sensitivity: %d%%",
		"controls_text": "WASD Move | Shift Sprint | Ctrl Crouch (Silent on Glass)\nF Flashlight | E Interact/Doors | G Throw Bottle | M Ward Map | J/TAB Case File | ESC Pause",
		"hud_hints": "WASD Move | Shift Sprint | Ctrl Crouch | F Light | E Interact | G Throw | M Map | J/TAB Case File | ESC Pause",
		"flashlight_on": "Flashlight [ON]: %d%%",
		"flashlight_off": "Flashlight [OFF]: %d%%",
		"bottles_hud": "Bottles [G to Throw]: %d / 3",
		"stealth_hidden": "Hidden",
		"stealth_quiet": "Quiet",
		"stealth_loud": "Loud",
		"stealth_flashlight": "Flashlight Visible",
		"adrenaline_pickup": "[E] Adrenaline Syringe",
		"adrenaline_used": "Adrenaline active — no stamina drain for 10s",
		"obj_keys": "KEYS: %d / %d",
		"obj_escape": "POWER OUT! RUN to the Green Exit Door!",
		"hiding_hint": "HIDING — Press [E] to Exit Locker",
		"paused": "PAUSED",
		"resume": "Resume",
		"restart": "Restart",
		"main_menu": "Main Menu",
		"you_died": "YOU DIED",
		"press_r": "Press [R] to Try Again",
		"restart_now": "Restart Now",
		"you_escaped": "YOU ESCAPED WARD 9",
		"escape_time": "Escape Time: %02d:%02d",
		"escape_rank": "Final Rank: %s",
		"play_again": "Play Again",
		"close_note": "Press [E] or [ESC] to close",
		"map_title": "WARD 9 BLUEPRINT  —  Press [M] to Close",
		"map_legend": "You (White Arrow)   |   Exit Door (Red/Green Dot)",
		"pickup_key": "[E] Pick up %s",
		"pickup_battery": "[E] Pick up Battery (+%d%%)",
		"pickup_bottle": "[E] Pick up Empty Bottle (Distraction)",
		"bottle_full": "Bottles full (3/3)",
		"bottle_got": "Got bottle — Press [G] to throw & distract the monster",
		"no_bottles": "No bottles to throw!",
		"glass_step": "Stepped on broken glass! It heard you — Crouch [Ctrl]!",
		"alarm_prompt": "[E] Trigger East Corridor Alarm Decoy",
		"alarm_wait": "Alarm recharging (%ds)...",
		"alarm_fired": "Alarm triggered! The monster is heading East!",
		"battery_notif": "Battery Recharged (+%d%%)",
		"key_notif": "Picked up %s (%d/%d)",
		"all_keys_notif": "POWER OUTAGE! All 3 keys found — RUN to the Green Exit Door!",
		"hide_locker": "[E] Hide in Locker",
		"exit_locker": "[E] Exit Locker",
		"read_note": "[E] Read Note: %s",
		"open_door": "[E] Open Door",
		"close_door": "[E] Close Door",
		"exit_unlock": "[E] Unlock & Escape Ward 9",
		"exit_locked": "EXIT LOCKED — Need %d/%d Keys",
		"exit_locked_notif": "Locked! Find all keys first (%d/%d).",
		"exit_sealed_case": "Exit gate is electronically sealed — use the Security Room terminal",
		"exit_toast_case": "Exit gate unlocked — leave Ward 9",
		"inspect_locker": "[E] Inspect Locker",
		"key_ward": "Ward Key",
		"key_security": "Security Key",
		"key_morgue": "Exam Room Key",
		"note1_title": "WARD 9 - SECURITY MEMO",
		"note1_body": "Lockdown active. All 3 master keys remain inside the wing.\n\nWARNING: Subject 09 hunts by light and sound.\n- Turn OFF your flashlight [F] and crouch [Ctrl] over broken glass.\n- Throw empty bottles [G] to lure it away, and press [M] for the Ward Map.",
		"note2_title": "DR. HASSAN'S LAST LOG",
		"note2_body": "Every time a key is taken, it gets faster and angrier.\n\nThe North Security Office has LIVE CCTV monitors and an Alarm Decoy! Taking the 3rd key triggers a total blackout — do not look back.",
		"note3_title": "PATIENT 09 FILE",
		"note3_body": "We tried closing the room doors on it... Doors will NOT stop it if it hears you or sees you run inside.\n\nHide in lockers [E] only when unseen, and throw bottles to clear your path.",
		"onboard_investigator": "You are here to investigate the disappearances in Ward 9. Inspect the area, read the notes, and collect evidence. Press J or TAB to open the case file and connect clues.",
	}
}

static func _read_float_setting(raw: Variant, fallback: float) -> float:
	if raw is float:
		return raw
	if raw is int:
		var whole: int = raw
		return float(whole)
	return fallback

static func _read_int_setting(raw: Variant, fallback: int) -> int:
	if raw is int:
		return raw
	if raw is float:
		var as_float: float = raw
		return int(as_float)
	return fallback

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		current_lang = str(cfg.get_value("general", "lang", "ar"))
		master_volume = _read_float_setting(cfg.get_value("audio", "volume", 0.85), 0.85)
		mouse_sensitivity = _read_float_setting(cfg.get_value("controls", "sensitivity", 0.0022), 0.0022)
		difficulty = clampi(_read_int_setting(cfg.get_value("general", "difficulty", 1), 1), 0, 2)
	if current_lang != "ar" and current_lang != "en":
		current_lang = "ar"
	apply_audio_volume()

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "lang", current_lang)
	cfg.set_value("general", "difficulty", difficulty)
	cfg.set_value("audio", "volume", master_volume)
	cfg.set_value("controls", "sensitivity", mouse_sensitivity)
	cfg.save(SETTINGS_PATH)

static func apply_audio_volume() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(master_volume, 0.0001)))
		AudioServer.set_bus_mute(idx, master_volume <= 0.01)

static func toggle_language() -> void:
	ensure_loaded()
	current_lang = "en" if current_lang == "ar" else "ar"
	save_settings()

static func cycle_difficulty() -> void:
	ensure_loaded()
	difficulty = (difficulty + 1) % 3
	save_settings()

static func get_difficulty_text() -> String:
	ensure_loaded()
	return t("diff_%d" % difficulty)

static func is_rtl() -> bool:
	ensure_loaded()
	return current_lang == "ar"

static func t(key: String) -> String:
	ensure_loaded()
	var dict: Dictionary = TEXTS.get(current_lang, TEXTS["ar"])
	return str(dict.get(key, key))

static func get_ui_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var theme := Theme.new()
	var font: Font = null
	if ResourceLoader.exists("res://assets/fonts/arabic_font.ttf"):
		font = load("res://assets/fonts/arabic_font.ttf") as Font
	if font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Tahoma", "Segoe UI", "Arial"])
		font = sf
	theme.default_font = font
	_cached_theme = theme
	return _cached_theme

static func apply_theme_to(ctrl: Control) -> void:
	if ctrl:
		ctrl.theme = get_ui_theme()


# Four discoverable story notes. Existing localization keys above remain untouched.
static func ward9_note(note_id: int) -> Dictionary:
	ensure_loaded()
	var is_ar: bool = current_lang == "ar"
	match note_id:
		1:
			return {"title": "مذكرة الممرضة — الوردية الأخيرة" if is_ar else "NURSE'S NOTE — LAST SHIFT", "body": "قالوا إن المريض ٠٩ لا يتحرك إلا عندما يسمع صوتًا، لكنني رأيت المصباح فوق سريره يومض كلما اقترب. لا تصفقوا الأبواب، ولا توجهوا الكشاف نحوه. الضوء يكشف مكانكم، والخطوات تخبره أين أنتم." if is_ar else "They said Patient 09 only moved when it heard a sound. But I watched the lamp above his bed flicker whenever it came closer. Do not slam the doors, and never point a flashlight at it. Light gives away your position; footsteps tell it where you are."}
		2:
			return {"title": "تقرير الدكتور حسن — ملاحظة سرية" if is_ar else "DR. HASSAN — CONFIDENTIAL REPORT", "body": "أثبتت التجارب أن الصمت وحده لا يكفي. حين يختفي الصوت، يبحث الكائن عن الضوء؛ وحين تنطفئ الأنوار، يتتبع أي حركة مسموعة. أطفئوا المصابيح، تحركوا بهدوء، ولا تفترضوا أن الظلام وحده سيحميكم." if is_ar else "The tests prove silence alone is not enough. When sound disappears, the subject searches for light; when the lights go out, it follows every audible movement. Keep the lamps off, move quietly, and never assume darkness by itself will protect you."}
		3:
			return {"title": "ملف المريض ٠٩ — إفادة مكتوبة" if is_ar else "PATIENT 09 — WRITTEN STATEMENT", "body": "كان الطبيب يطلب مني ألا أتحرك وألا أنظر إلى الممر. سمعت شيئًا يجر قدميه، ثم انطفأ المصباح. عندما أضاء ثانية، كان أقرب. لا أعرف أيهما يجذبه أكثر: صوتنا أم ضوءنا، لذلك لا تمنحوه أيًّا منهما." if is_ar else "The doctor told me not to move and not to look into the corridor. I heard something dragging its feet, then the lamp went dark. When it lit again, the thing was closer. I cannot tell which draws it more—our sound or our light—so give it neither."}
		4:
			return {"title": "ملاحظة فني الكهرباء — قبل الإغلاق" if is_ar else "ELECTRICIAN'S NOTE — BEFORE LOCKDOWN", "body": "الكشافات الاحتياطية تعمل، لكن لا تستخدموها قرب العنبر ٩. رأيت الكائن يلتفت إلى انعكاس الضوء على الزجاج، ثم اندفع نحو صوت سقوط الأدوات. إن اضطررتم للعبور، اتركوا الضوء مطفأً وتجنبوا أي ضجيج." if is_ar else "The backup lamps still work, but do not use them near Ward 9. I saw the subject turn toward light reflected in glass, then rush toward the sound of dropped tools. If you must cross, keep the light off and avoid making noise."}
		_:
			return {"title": "", "body": ""}
