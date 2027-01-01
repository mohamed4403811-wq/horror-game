extends RefCounted

const SETTINGS_PATH := "user://ward9_settings.cfg"

static var current_lang: String = "ar"
static var master_volume: float = 0.85
static var mouse_sensitivity: float = 0.0022
static var _loaded: bool = false
static var _cached_theme: Theme = null

const TEXTS := {
	"ar": {
		"title": "العنبر ٩",
		"subtitle": "اعثر على ٣ مفاتيح.. اختبئ في الدواليب.. اهرب حياً",
		"play": "ابدأ اللعب",
		"settings": "الإعدادات",
		"controls": "التحكم",
		"quit": "خروج",
		"back": "رجوع",
		"language_btn": "اللغة: العربية",
		"volume_lbl": "مستوى الصوت: %d%%",
		"sens_lbl": "حساسية الماوس: %d%%",
		"controls_text": "WASD: حركة  |  Shift: جري (بصوت عالي)  |  Ctrl: انحناء (صامت)\nF: الكشاف (الوحش يرى النور!)  |  E: تفاعل / فتح أبواب / اختباء  |  ESC: إيقاف مؤقت",
		"hud_hints": "WASD حركة | Shift جري | Ctrl انحناء | F كشاف | E تفاعل | ESC إيقاف",
		"flashlight_on": "الكشاف [مفتوح]: %d%%",
		"flashlight_off": "الكشاف [مغلق]: %d%%",
		"obj_keys": "المفاتيح: %d / %d",
		"obj_escape": "المهمة: افتح باب الهروب الأخضر!",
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
		"play_again": "العب مجدداً",
		"close_note": "اضغط [E] أو [ESC] لإغلاق المذكرة",
		"pickup_key": "[E] التقط %s",
		"pickup_battery": "[E] التقط بطارية (+%d%%)",
		"battery_notif": "تم شحن الكشاف (+%d%%)",
		"key_notif": "حصلت على %s (%d/%d)",
		"all_keys_notif": "حصلت على %s! معك كل المفاتيح — اجرِ لباب الهروب الأخضر!",
		"hide_locker": "[E] اختبئ داخل الدولاب",
		"exit_locker": "[E] اخرج من الدولاب",
		"read_note": "[E] اقرأ المذكرة: %s",
		"open_door": "[E] افتح الباب",
		"close_door": "[E] أغلق الباب",
		"exit_unlock": "[E] افتح باب الهروب وانجُ بحياتك",
		"exit_locked": "باب الهروب مغلق — تحتاج %d/%d مفاتيح",
		"exit_locked_notif": "الباب مغلق! اعثر على المفاتيح الثلاثة أولاً (%d/%d)",
		"key_ward": "مفتاح العنبر",
		"key_security": "مفتاح غرفة الأمن",
		"key_morgue": "مفتاح غرفة الفحص",
		"note1_title": "العنبر ٩ — مذكرة الأمن",
		"note1_body": "تم تفعيل الإغلاق التام. المفاتيح الثلاثة ما زالت داخل الجناح.\n\nتحذير: الكائن ٠٩ يصطاد بالصوت والضوء.\n- أطفئ كشافك [F] وانحنِ [Ctrl] لتتسلل بجانبه.\n- استعمل الدواليب المعدنية [E] للاختباء، ولا تدخلها أبداً وهو يراك!",
		"note2_title": "آخر تسجيل للدكتور حسن",
		"note2_body": "في كل مرة يُؤخذ فيها مفتاح، يزداد الكائن غضباً وسرعة.\n\nتفقّد غرفة الأمن الشمالية وغرفة الفحص الغربية. أول ما تجمع ٣ مفاتيح، لمبة باب الهروب ستتحول للأخضر.. لا تنظر خلفك!",
		"note3_title": "تقرير المريض رقم ٠٩",
		"note3_body": "حاولنا إغلاق أبواب الغرف في وجهه.. لكن الأبواب لا توقفه إن سمعك أو رآك تدخل.\n\nابقَ صامتاً، وفر بطارية كشافك، واستخدم الممرات الدائرية للهروب من خط نظره."
	},
	"en": {
		"title": "WARD 9",
		"subtitle": "Find 3 Keys. Hide in Lockers. Escape Alive.",
		"play": "PLAY",
		"settings": "SETTINGS",
		"controls": "CONTROLS",
		"quit": "QUIT",
		"back": "BACK",
		"language_btn": "Language: English",
		"volume_lbl": "Master Volume: %d%%",
		"sens_lbl": "Mouse Sensitivity: %d%%",
		"controls_text": "WASD: Move  |  Shift: Sprint (Loud)  |  Ctrl: Crouch (Quiet)\nF: Flashlight (Monster sees light!)  |  E: Interact / Doors / Hide  |  ESC: Pause",
		"hud_hints": "WASD: Move | Shift: Sprint | Ctrl: Crouch | F: Light | E: Interact | ESC: Pause",
		"flashlight_on": "Flashlight [ON]: %d%%",
		"flashlight_off": "Flashlight [OFF]: %d%%",
		"obj_keys": "KEYS: %d / %d",
		"obj_escape": "OBJECTIVE: Unlock the Green Exit Door!",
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
		"play_again": "Play Again",
		"close_note": "Press [E] or [ESC] to close",
		"pickup_key": "[E] Pick up %s",
		"pickup_battery": "[E] Pick up Battery (+%d%%)",
		"battery_notif": "Battery Recharged (+%d%%)",
		"key_notif": "Picked up %s (%d/%d)",
		"all_keys_notif": "Got %s! All keys found — RUN to the Green Exit Door!",
		"hide_locker": "[E] Hide in Locker",
		"exit_locker": "[E] Exit Locker",
		"read_note": "[E] Read Note: %s",
		"open_door": "[E] Open Door",
		"close_door": "[E] Close Door",
		"exit_unlock": "[E] Unlock & Escape Ward 9",
		"exit_locked": "EXIT LOCKED — Need %d/%d Keys",
		"exit_locked_notif": "Locked! Find all keys first (%d/%d).",
		"key_ward": "Ward Key",
		"key_security": "Security Key",
		"key_morgue": "Exam Room Key",
		"note1_title": "WARD 9 - SECURITY MEMO",
		"note1_body": "Lockdown active. All 3 master keys remain inside the wing.\n\nWARNING: Subject 09 hunts by light and sound.\n- Turn OFF your flashlight [F] and crouch [Ctrl] to slip past it.\n- Hide in metal lockers [E], but NEVER enter while it is watching you!",
		"note2_title": "DR. HASSAN'S LAST LOG",
		"note2_body": "Every time a key is taken, it gets faster and angrier.\n\nCheck the North Security Office and the West Exam Room. Once you have all 3 keys, the Exit Door lamp turns GREEN. Do not look back.",
		"note3_title": "PATIENT 09 FILE",
		"note3_body": "We tried closing the room doors on it... Doors will NOT stop it if it hears you or sees you run inside.\n\nStay silent, conserve your battery, and use the looping corridors to break line of sight."
	}
}

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		current_lang = str(cfg.get_value("general", "lang", "ar"))
		master_volume = float(cfg.get_value("audio", "volume", 0.85))
		mouse_sensitivity = float(cfg.get_value("controls", "sensitivity", 0.0022))
	apply_audio_volume()

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("general", "lang", current_lang)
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