# WARD 9 Copilot Instructions

## Engine and GDScript
- This project uses **Godot 4.8** in Forward Plus mode. Keep strict GDScript typing in every new or edited script: typed variables, parameters, returns, arrays, dictionaries, and casts.
- Never access `.visible` directly through an untyped `Node`; narrow it to `Node3D`, `CanvasItem`, or another typed control class first.
- For every `res://` resource check, use `ResourceLoader.exists("res://...")`. Never use `FileAccess.file_exists()` for imported or `res://` assets.
- Preserve Arabic RTL with `Lang.is_rtl()` and English LTR alignment. Do not break existing labels or theme direction.

## WARD 9 canon
- Investigation Case 09 has exactly **8 evidence items**, **3 deductions**, and **3 terminal-driven endings**.
- The endings are `the_truth`, `the_escape`, and `the_last_recording`.
- `monster_enabled` must remain `false`; WARD 9 has no active monster or chase.
- Security terminal decisions remain the only terminal-driven ending flow. Keep exit unlocking and Ward Map state consistent with the terminal.

## Local HD asset pipeline
- `assets/hd/` is optional and gitignored. CI and normal play must fall back silently when the directory is absent.
- Keep interactive screens, lights, and LEDs in the `hd_keep` group. Preserve the exact Phase 9D/9E NodePaths:
  - `HospitalProps/SecurityConsole/Screen0`, `Screen1`, `Screen2`, and `MonitorGlow`
  - `HospitalProps/DoctorOffice/DeskLampLight`
  - `HospitalProps/ElectricalPanelS09/IndicatorGlow`, `Led0`, and `Led1`
- When wiring `ward_roomtone_hq.wav` (mastered to `-14 LUFS`), attenuate its player to approximately `-22 dB` on the `Ambience` bus so dialogue and footsteps stay clear. Attenuate other `-14 LUFS` HQ room-tone WAVs to approximately `-16` through `-20 dB`; never use the raw master at game ambience level.
- Include `"Powered by Poly Haven"` in the game credits whenever HD assets are wired or downloaded.
- Use `tools/fetch_hd_assets.py` as the only local HD asset fetcher. Preserve `--dry-run`, `--override`, `--texture-format`, `--variants`, and `--extra-models`.
