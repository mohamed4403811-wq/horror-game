\# Project Rules for Gemini CLI (Godot 4 Survival Horror)



\## Strict Engineering Rules

1\. \*\*Engine Version:\*\* Godot 4.x using GDScript 2.0 strictly (use `@export`, `@onready`, `CharacterBody3D`, `move\_and\_slide()` without arguments). NEVER use deprecated Godot 3 syntax.

2\. \*\*One Feature Per Session:\*\* Read `horror-spec.md`, find the FIRST unchecked `\[ ]` phase, and implement ONLY that phase. Do NOT jump ahead.

3\. \*\*Small Focused Edits:\*\* Keep changes modular and under 200 lines per script where possible. Never rewrite working unrelated scripts.

4\. \*\*Folder Structure:\*\*

&#x20;  - `res://scenes/` for `.tscn` files

&#x20;  - `res://scripts/` for `.gd` files

&#x20;  - `res://assets/audio/` for `.ogg` and `.wav` files (NEVER `.mp3` for loops)

&#x20;  - `res://assets/models/` for 3D meshes

5\. \*\*Valid Scene Files:\*\* When creating `.tscn` files directly, ensure all node paths, `ext\_resource` IDs, and `sub\_resource` IDs are strictly valid so Godot opens them with zero parser errors.

6\. \*\*Progress Tracking:\*\* Only after the user confirms a phase runs cleanly in Godot, mark its `\[ ]` checkbox as `\[x]` in `horror-spec.md`.



