# WARD 9 — تنضيف نصوص الوحش والمطاردة (PR 17)

الفحص على `main` عند `8ba9844`. أرقام السطور ممكن تتحرك بعد دمج Phase 15 و16.
النصوص الجديدة: عامية مصرية + English.

**اللي طلع نضيف:** الأدلة الـ 8، الاستنتاجات الـ 3، النهايات الـ 3، نصوص التسجيلات الصوتية في `tools/generate_ward9_audio.py` (ملفات الصوت نفسها ما اتسمعتش).

## 1) ظاهر للاعب (أولوية)

كل المفاتيح في `scripts/lang.gd` (سطر عربي / سطر إنجليزي).

| المفتاح | السطور | البديل المصري | English |
|---|---|---|---|
| `subtitle` | 15 / 105 | دوّر.. اقرا.. وقرّر هتصدّق مين | Search. Read. Decide whom to believe. |
| `hud_hints` | 41 / 131 | WASD حركة \| Shift جري \| Ctrl انحناء \| F كشاف \| E فحص \| M خريطة \| J/TAB ملف القضية \| ESC إيقاف | WASD Move \| Shift Sprint \| Ctrl Crouch \| F Light \| E Inspect \| M Map \| J/TAB Case File \| ESC Pause |
| `bottles_hud` | 44 / 134 | الإزازات: %d / 3 | Bottles: %d / 3 |
| `stealth_hidden` | 45 / 135 | جوه الدولاب | Inside the locker |
| `stealth_quiet` | 46 / 136 | (يتشال من الـ HUD) | (remove from HUD) |
| `stealth_loud` | 47 / 137 | (يتشال من الـ HUD) | (remove from HUD) |
| `stealth_flashlight` | 48 / 138 | (يتشال من الـ HUD) | (remove from HUD) |
| `hiding_hint` | 53 / 143 | إنت جوه الدولاب — [E] عشان تطلع | Inside the locker — [E] to step out |
| `hide_locker` | 81 / 171 | [E] بص جوه الدولاب | [E] Look inside the locker |
| `exit_locker` | 82 / 172 | [E] اطلع من الدولاب | [E] Step out |
| `map_legend` | 67 / 157 | إنت (سهم أبيض)   \|   بوابة الخروج (نقطة خضرا/حمرا) | You (White Arrow)   \|   Exit Gate (Green/Red Dot) |
| `pickup_bottle` | 70 / 160 | [E] خد الإزازة الفاضية | [E] Take the empty bottle |
| `bottle_full` | 71 / 161 | معاك ٣ إزازات، مش هتشيل أكتر | You can't carry more than 3 bottles |
| `bottle_got` | 72 / 162 | خدت إزازة فاضية. الليبل متقشّر. | Empty bottle taken. The label is peeled off. |
| `no_bottles` | 73 / 163 | مفيش إزازات معاك | You have no bottles |
| `glass_step` | 74 / 164 | دوست على إزاز مكسور. الصوت رنّ في الطرقة كلها. | Broken glass. The sound rang down the whole corridor. |
| `alarm_prompt` | 75 / 165 | [E] شغّل جرس الممر الشرقي | [E] Ring the East Corridor bell |
| `alarm_wait` | 76 / 166 | الجرس لسه بيفصل (%d ثانية)... | The bell is resetting (%ds)... |
| `alarm_fired` | 77 / 167 | الجرس رن في الناحية الشرقية. محدش جه يسكّته. | The bell rang in the east wing. No one came to silence it. |

ملحوظة: `controls_text` (سطر 40 / 130) مش مستخدم حالياً، بس يتعدل بنفس نص `hud_hints`.

## 2) نصوص ميتة أو احتياطية (تتشال أو تتبدل)

ملقتش في الكود الحالي طريق بيعرضها. التأكيد النهائي وقت التشغيل.

| المكان | السطور | البديل المصري | English |
|---|---|---|---|
| `diff_2` | 37 / 127 | الصعوبة: صعب | Difficulty: Hard |
| `obj_escape` | 52 / 142 | النور قطع. ارجع لغرفة الأمن. | Power's out. Return to the Security Room. |
| `you_died` | 58 / 148 | (يتشال: مفيش موت) | (remove: no death) |
| `press_r`, `restart_now` | 59–60 / 149–150 | (يتشالوا) | (remove) |
| `you_escaped` | 61 / 151 | خرجت من العنبر ٩ | You left Ward 9 |
| `escape_time` | 62 / 152 | مدة التحقيق: %02d:%02d | Investigation time: %02d:%02d |
| `escape_rank` | 63 / 153 | (يتشال) | (remove) |
| `all_keys_notif` | 80 / 170 | النور قطع. المفاتيح التلاتة معاك. | Power's out. You have all three keys. |
| `exit_unlock` | 86 / 176 | [E] افتح البوابة | [E] Open the gate |
| `adrenaline_pickup` | 49 / 139 | [E] خد الحقنة | [E] Take the syringe |
| `adrenaline_used` | 50 / 140 | نَفَسك اتظبط لمدة ١٠ ثواني | Your breathing steadies for 10s |
| `note1_title` | 95 / 185 | مذكرة الأمن | Security Memo |
| `note1_body` | 96 / 186 | الجناح مقفول بأمر الإدارة. أي حركة بعد ١٢ تتسجل. متعتمدش على السجل لوحده. | The wing is closed by order of management. Log all movement after midnight. Do not rely on the log alone. |
| `note2_title` | 97 / 187 | ورقة دكتور حسن | Dr. Hassan's Slip |
| `note2_body` | 98 / 188 | كاميرا الممر بتفصل لوحدها. متكتبش ده في التقرير، أنا هتصرف. | The corridor camera cuts out on its own. Leave it out of the report. I'll handle it. |
| `note3_title` | 99 / 189 | ورقة من المريض ٠٩ | A Page from Patient 09 |
| `note3_body` | 100 / 190 | بيقولوا الباب كان مفتوح. أنا سمعت القفل. | They say the door was open. I heard it lock. |

### ملاحظات `ward9_note()` الاحتياطية — `scripts/lang.gd` سطور 288–294

دي أوضح بقايا للوحش (كائن بيتتبع الصوت والضوء). بتظهر بس لو `InvestigationManager` مش متاح.
**البديل:** متتكتبش نصوص جديدة. خلي الدالة ترجع `title_ar/en` و`clue_ar/en` من `note_1`…`note_4` في `investigation_manager.gd`، عشان يبقى فيه مصدر واحد للقصة.

## 3) ملفات التعليمات والتصميم

| الملف | السطر | البديل |
|---|---|---|
| `HOW_TO_PLAY_WARD9.txt` | 18 | (يتشال سطر G لو الإزازات اتشالت) |
| `HOW_TO_PLAY_WARD9.txt` | 61 | (نفس الكلام) |
| `README.md` | 22 | (نفس الكلام) |
| `horror-spec.md` | كذا سطر | وثيقة تصميم قديمة: يتكتب في أولها «قديمة — اللعبة بقت من غير وحش» / `Outdated: the game no longer has a monster.` |

جملة «مفيش مطاردة وحش» في `README.md` و`HOW_TO_PLAY_WARD9.txt` صح وتفضل.

## 4) تعديل النص لوحده مش كفاية

دي آليات لسه شغالة في المرحلة ومعناها كان مرتبط بالوحش: ٣ دواليب، ٣ إزازات ورميها، فخّين إزاز، جهاز الإنذار، ومؤشر التخفّي. وفيه node للوحش في `main.tscn` متعطّل (`monster_enabled = false`).
الاقتراح: شيل الرمي والتخفّي، وخلي الدولاب نقطة فحص بس. ده قرار تصميم ومحتاج تعديل `.gd` و`.tscn`.

## 5) إعداد `Reduced Sudden Audio`

| المفتاح المقترح | عربي | English |
|---|---|---|
| `reduced_sudden_audio` | تخفيف المفاجآت الصوتية | Reduced Sudden Audio |
| `reduced_sudden_audio_desc` | بيوطّي صوت الخضات، وبيخلي الهدوء ييجي بالتدريج بدل ما يقطع فجأة. | Lowers scare volume and fades into silence instead of cutting to it. |

القيم: `opt_on` / `opt_off` الموجودين.

للتوصيل: القيمة تتحفظ في `settings_manager.gd` وتتنقل لـ `HorrorDirector.reduced_sudden_audio`. الإعداد حالياً بيأثر على نظام الخضات الجديد بس، مش `scare_trigger.gd` القديم ولا `PsychHorrorDirector`.
