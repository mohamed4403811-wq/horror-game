# WARD 9 — العنبر ٩

**WARD 9** is a first-person psychological-horror investigation set inside a deserted hospital ward. Explore the ward, collect evidence, connect deductions, and decide what to do with the truth. It is an investigation—not a monster-chase or death game: there is no active monster chase or player-death loop, and there is no `R` retry key.

## Case 09

- **8 evidence items** and **3 deductions** form the case.
- **3 terminal-driven endings:** `the_truth`, `the_escape`, and `the_last_recording`.
- **Optional hidden Sector S-09** adds a basement exploration and dossier.

The project targets **Godot 4.8 Forward+**, uses ACES tonemapping, and includes Low, Medium, High, and Ultra graphics presets. Optional local HD content includes 4K PBR textures, CC0 GLB props, and 2K decals; the game falls back to its included assets when the optional `assets/hd/` directory is absent.

## Controls

| Action | Key |
| --- | --- |
| Move | W, A, S, D |
| Sprint | Shift |
| Crouch | Ctrl |
| Flashlight | F |
| Interact / use doors | E |
| Throw a distraction bottle | G |
| Ward map | M |
| Case file | J or Tab |
| Pause / resume | Esc |

## Build on Windows

Install Godot 4.8 and Python, then run from the repository root in PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_windows_full.ps1
```

The build produces `Build\WARD9.exe` and the separate `Build\WARD9.pck`. Keep both files together when distributing the game. The build script prepares optional HD assets and decals before exporting.

## Credits and asset attribution

Optional HD textures and models are sourced from **Poly Haven** under **CC0 1.0**. **Powered by Poly Haven**. See [CREDITS.md](CREDITS.md) for engine, shader, audio, font, and localization credits.

## ملخص بالعربي

**العنبر ٩** لعبة تحقيق ورعب نفسي من منظور الشخص الأول. استكشف الجناح، اجمع الأدلة واربط الاستنتاجات، وبعدها اختار نهاية القضية. مفيش مطاردة وحش أو نظام موت للاعب، ومفيش زر `R` لإعادة المحاولة.

القضية فيها **٨ أدلة و٣ استنتاجات و٣ نهايات** من خلال طرفية الأمن، مع استكشاف اختياري للقطاع S-09. اللعبة مبنية بـGodot 4.8 Forward+، وفيها إعدادات جودة من Low لحد Ultra. خامات PBR بدقة 4K ومجسمات GLB وملصقات 2K من Poly Haven اختيارية، ومش مطلوبة لتشغيل اللعبة.
