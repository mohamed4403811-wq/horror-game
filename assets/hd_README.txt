WARD 9 - Local HD Asset Pipeline (Windows)

1. Install the optional Python dependency:
   py -m pip install numpy

2. Preview asset picks and expected size without downloading:
   py tools\fetch_hd_assets.py --dry-run

3. Download the HD pack:
   py tools\fetch_hd_assets.py
   Use --override <target>=<asset_id> to replace a selected asset.
   Use --texture-format png --variants --extra-models for larger 2-3+ GB builds.

The assets/hd/ directory is local-only and ignored by Git. Open the project once in
Godot 4.8 to import the local textures, models, and 48 kHz WAV files.

When HD assets are wired into the game, credits must include:
"Powered by Poly Haven"
