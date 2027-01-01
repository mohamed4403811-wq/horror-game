class_name S09Strings
extends RefCounted
## Optional Phase 12 lore and prompts. Adds no evidence, deduction or ending.

const TEXTS: Dictionary = {
	"ar": {
		"s09_dossier_title": "ملف القطاع S-09 — لا يُؤرشف",
		"s09_page1_title": "١. قطاعٌ لا وجود له",
		"s09_page1_body": "لن توافق أيُّ لجنة على ما أريد أن أراه: ماذا يفعل العقل حين يسمع صوتًا يعرفه في مكانٍ يُفترض أنه خالٍ؟ لذلك لن أسأل أحدًا. مُسِح القطاع من المخطط بطبقة تصحيح واحدة، ووُصِلت كهرباؤه بلوحة B-3 في خطٍّ لا ينطفئ. كاميرات لا تُسجَّل في الأرشيف، وسماعات لا يعرف أحدٌ من أين تتكلم. ما لا يظهر على الورق لا يُفتَّش.",
		"s09_page2_title": "٢. نقل المريض ٠٩",
		"s09_page2_body": "رأى الأوقات تُكتب قبل أن يغادر أصحابها، وظل يكررها بدقةٍ مزعجة. قلتُ للطاقم إنه يقلّد ما يسمعه، فصدّقوني لأن تصديقي أسهل. سيقال إنه هرب. وسيُنقل الليلة إلى غرفة العزل في الأسفل، حيث لا يسأله أحدٌ عمّا رأى. قال لي وأنا أغلق الباب: «أنا لم أخرج». قلتُ: أعرف. وهذا هو المطلوب.",
		"s09_page3_title": "٣. القيد الأخير — ٠٠:٥٨",
		"s09_page3_body": "فُتحت صلاحية التعديل اليدوي. سيقول السجل إنني اختفيت في الثانية عشرة وعشرين دقيقة، وسيبحثون عن ضحيةٍ أخرى لا عن رجلٍ خرج من بوابة الخدمة. بقي أن أطفئ المصباح وأترك الملف حيث لا خريطة تدلّ عليه. غير أن السماعة تحدثت الآن بصوتي، ونطقت جملةً لم أقلها بعد: «لا تنظر خلفك يا حسن».",
		"s09_door_locked": "الباب موصد — لا كهرباء ولا سبب معروف لفتحه",
		"s09_door_descend": "[E] النزول إلى القطاع S-09",
		"s09_door_return": "[E] العودة إلى العنبر ٩",
		"s09_dossier_prompt": "[E] فحص الملف السري",
		"s09_wall_caption": "أنا ما خرجتش من هنا",
	},
	"en": {
		"s09_dossier_title": "SECTOR S-09 FILE — DO NOT ARCHIVE",
		"s09_page1_title": "1. A Sector That Does Not Exist",
		"s09_page1_body": "No committee would approve what I need to see: what does a mind do when it hears a familiar voice in a place that should be empty? So I will ask no one. One correction layer removed the sector from the plan, and its power runs from panel B-3 on a line that never goes dark. Cameras that reach no archive, and speakers no one can trace. What is not on paper is never inspected.",
		"s09_page2_title": "2. Transfer of Patient 09",
		"s09_page2_body": "He saw the times being written before their owners had left, and he kept repeating them with tiresome accuracy. I told the staff he only imitates what he hears. They believed me, because believing me was easier. It will be said that he escaped. Tonight he goes to the isolation cell below, where no one will ask what he saw. As I shut the door he said, \"I never left.\" I know, I told him. That is the point.",
		"s09_page3_title": "3. Final Entry — 00:58",
		"s09_page3_body": "Manual override is open. The record will say I vanished at twenty past twelve, and they will look for another victim, not for a man leaving by the service gate. All that remains is to switch off the lamp and leave this file where no map leads. But the speaker has just used my voice, to say something I have not said yet: \"Don't look behind you, Hassan.\"",
		"s09_door_locked": "Sealed — no power, and no known reason to open it",
		"s09_door_descend": "[E] Descend to Sector S-09",
		"s09_door_return": "[E] Return to Ward 9",
		"s09_dossier_prompt": "[E] Inspect Secret Dossier",
		"s09_wall_caption": "I NEVER LEFT THIS ROOM",
	},
}


static func t(lang: String, key: String) -> String:
	var table: Dictionary = TEXTS.get(lang, TEXTS["ar"])
	return str(table.get(key, key))
