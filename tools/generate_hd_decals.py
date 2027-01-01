#!/usr/bin/env python3
"""Generate WARD 9 signage and horror decals into assets/hd/decals/ (Python 3.10+).

Requires: pip install pillow numpy
Arabic without libraqm also needs: pip install arabic-reshaper python-bidi
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

try:
    import numpy as np
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, features
except ImportError as exc:
    sys.exit(f"Missing dependency ({exc.name}). Run: py -m pip install pillow numpy")

OUT = Path(__file__).resolve().parent.parent / "assets" / "hd" / "decals"
FONT_DIRS = [Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts",
             Path("/usr/share/fonts/truetype/dejavu"), Path("/System/Library/Fonts/Supplemental")]
FONT_NAMES = ["arialbd.ttf", "tahomabd.ttf", "arial.ttf", "tahoma.ttf", "segoeui.ttf",
              "DejaVuSans-Bold.ttf", "DejaVuSans.ttf", "Arial Bold.ttf"]


def find_font() -> Path | None:
    for name in FONT_NAMES:
        for folder in FONT_DIRS:
            if (folder / name).is_file():
                return folder / name
    return None


FONT = find_font()


def arabic_mode() -> str:
    """'raqm', 'reshaper' or 'none'. Never draw unshaped (disconnected) Arabic."""
    if FONT is None:
        return "none"
    if features.check("raqm"):
        return "raqm"
    try:
        import arabic_reshaper  # noqa: F401
        from bidi.algorithm import get_display  # noqa: F401
        return "reshaper"
    except ImportError:
        return "none"


ARABIC = arabic_mode()


def text_mask(size: tuple[int, int], text: str, centre: tuple[int, int], px: int,
              max_width: int, arabic: bool = False) -> Image.Image:
    mask = Image.new("L", size, 0)
    kwargs: dict = {}
    engine = None
    if arabic and ARABIC == "raqm":
        kwargs = {"direction": "rtl", "language": "ar"}
    elif arabic:
        import arabic_reshaper
        from bidi.algorithm import get_display
        text = get_display(arabic_reshaper.reshape(text))
        engine = ImageFont.Layout.BASIC
    draw = ImageDraw.Draw(mask)
    while True:
        if FONT is None:
            font = ImageFont.load_default(size=px)
            text = text.encode("ascii", "replace").decode()
        else:
            font = ImageFont.truetype(str(FONT), px, layout_engine=engine)
        box = draw.textbbox((0, 0), text, font=font, **kwargs)
        if box[2] - box[0] <= max_width or px <= 24:
            break
        px -= 6
    pos = (centre[0] - (box[0] + box[2]) / 2, centre[1] - (box[1] + box[3]) / 2)
    draw.text(pos, text, font=font, fill=255, **kwargs)
    return mask


def noise(size: tuple[int, int], cell: int, seed: int) -> np.ndarray:
    """Smooth multi-octave value noise in 0..1, shape (height, width)."""
    rng = np.random.default_rng(seed)
    total = np.zeros((size[1], size[0]), np.float32)
    weight, amp = 0.0, 1.0
    for _ in range(4):
        small = rng.random((size[1] // cell + 2, size[0] // cell + 2), dtype=np.float32)
        layer = Image.fromarray((small * 255).astype(np.uint8)).resize(size, Image.Resampling.BICUBIC)
        total += np.asarray(layer, np.float32) / 255 * amp
        weight += amp
        amp *= 0.5
        cell = max(cell // 2, 2)
    return total / weight


def step(x: np.ndarray, low: float, high: float) -> np.ndarray:
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def rgba(color: np.ndarray, alpha: np.ndarray) -> Image.Image:
    data = np.dstack([np.clip(color, 0, 255), np.clip(alpha * 255, 0, 255)])
    return Image.fromarray(data.astype(np.uint8))


def flat(size: tuple[int, int], rgb: tuple[int, int, int]) -> np.ndarray:
    return np.full((size[1], size[0], 3), rgb, np.float32)


def paint(color: np.ndarray, mask: Image.Image | np.ndarray, rgb: tuple[int, int, int], opacity: float = 1.0) -> None:
    m = np.asarray(mask, np.float32) / 255 if isinstance(mask, Image.Image) else mask
    m = (m * opacity)[..., None]
    color[:] = color * (1 - m) + np.array(rgb, np.float32) * m


def sign(english: str, arabic: str, ink: tuple[int, int, int], base: tuple[int, int, int], seed: int) -> Image.Image:
    size = (2048, 1024)
    color = flat(size, base)
    color *= (0.8 + 0.4 * noise(size, 300, seed))[..., None]
    plate = Image.new("L", size, 0)
    ImageDraw.Draw(plate).rounded_rectangle((20, 20, 2027, 1003), radius=55, fill=255)
    rim = np.asarray(plate, np.float32) / 255
    inner = Image.new("L", size, 0)
    ImageDraw.Draw(inner).rounded_rectangle((90, 90, 1957, 933), radius=30, fill=255)
    rim = rim * (1 - np.asarray(inner, np.float32) / 255)
    paint(color, rim, (91, 54, 32))
    paint(color, rim * step(noise(size, 60, seed + 1), 0.45, 0.65), (142, 72, 31))

    two_lines = ARABIC != "none"
    letters = text_mask(size, english, (1024, 360 if two_lines else 512), 230, 1740)
    if two_lines:
        letters = ImageChops.lighter(letters, text_mask(size, arabic, (1024, 680), 220, 1740, True))
    paint(color, letters, ink, 0.95)

    # Peeling paint exposes primer and metal; kept light over the lettering for legibility.
    text_zone = np.asarray(letters.filter(ImageFilter.MaxFilter(9)), np.float32) / 255
    peel = step(noise(size, 170, seed + 2), 0.64, 0.68) * (1 - 0.75 * text_zone)
    paint(color, peel, (112, 101, 86))
    paint(color, peel * step(noise(size, 40, seed + 3), 0.52, 0.6), (105, 55, 30))
    paint(color, step(noise(size, 420, seed + 4), 0.45, 0.85), (52, 40, 26), 0.55)

    rng = np.random.default_rng(seed)
    streaks = Image.new("L", size, 0)
    draw = ImageDraw.Draw(streaks)
    for x, y in [(125, 125), (1922, 125), (125, 898), (1922, 898)]:
        draw.ellipse((x - 22, y - 22, x + 22, y + 22), fill=255)
        draw.line((x, y, x + rng.integers(-8, 9), y + rng.integers(90, 260)), fill=150, width=14)
    paint(color, streaks.filter(ImageFilter.GaussianBlur(4)), (83, 44, 22))
    alpha = np.asarray(plate, np.float32) / 255
    return rgba(color, alpha)


def water_leak() -> Image.Image:
    size = (2048, 2048)
    y, x = np.mgrid[0:2048, 0:2048].astype(np.float32)
    wobble = (noise(size, 260, 101) - 0.5) * 420
    width = 170 + 330 * (y / 2048) ** 2
    body = np.exp(-(((x - 1024 + wobble) / width) ** 2))
    drips = Image.fromarray((noise((256, 4), 2, 102) * 255).astype(np.uint8)).resize(size, Image.Resampling.BICUBIC)
    drips = step(np.asarray(drips, np.float32) / 255, 0.5, 0.75)
    alpha = body * (0.35 + 0.65 * drips) * (0.55 + 0.7 * noise(size, 90, 103))
    alpha *= step(x, 0, 250) * (1 - step(x, 1798, 2047))
    color = flat(size, (55, 45, 29))
    paint(color, step(noise(size, 200, 104), 0.5, 0.7), (26, 30, 20))
    return rgba(color, np.clip(alpha, 0, 0.88))


def cracks(size: tuple[int, int], seed: int, count: int) -> Image.Image:
    rng = np.random.default_rng(seed)
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    for _ in range(count):
        point = np.array([size[0] / 2, size[1] / 2]) + rng.normal(0, size[0] / 12, 2)
        angle = rng.uniform(0, 2 * np.pi)
        for i in range(28):
            angle += rng.normal(0, 0.4)
            end = point + np.array([np.cos(angle), np.sin(angle)]) * rng.uniform(14, 34)
            draw.line([tuple(point), tuple(end)], fill=230, width=max(1, 7 - i // 5))
            point = end
    return mask


def floor_grime() -> Image.Image:
    size = (2048, 2048)
    y, x = np.mgrid[0:2048, 0:2048].astype(np.float32)
    radius = np.hypot(x - 1024, y - 1024) / 1000 + (noise(size, 320, 201) - 0.5) * 0.9
    fade = 1 - step(np.hypot(x - 1024, y - 1024), 800, 1010)
    stain = (1 - step(radius, 0.35, 0.85)) * fade
    alpha = stain * (0.25 + 0.75 * noise(size, 110, 202))
    color = flat(size, (43, 35, 24))
    paint(color, step(noise(size, 240, 203), 0.53, 0.66), (105, 53, 24))
    paint(color, step(noise(size, 300, 204), 0.55, 0.68), (12, 11, 10))
    line = np.asarray(cracks(size, 205, 11), np.float32) / 255 * fade
    paint(color, line, (8, 7, 6))
    return rgba(color, np.clip(np.maximum(alpha, line * 0.9), 0, 0.92))


def scratch_mask(size: tuple[int, int], seed: int, groups: int) -> Image.Image:
    rng = np.random.default_rng(seed)
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    w, h = size
    for _ in range(groups):
        start = np.array([rng.uniform(0.18, 0.82) * w, rng.uniform(0.08, 0.55) * h])
        length = rng.uniform(0.18, 0.4) * h
        lean = rng.normal(0, 0.25)
        for finger in range(int(rng.integers(3, 5))):
            point = start + [finger * rng.uniform(38, 58), rng.uniform(-30, 30)]
            for i in range(24):
                end = point + [lean * length / 24 + rng.normal(0, 3.5), length / 24]
                draw.line([tuple(point), tuple(end)], fill=int(245 - i * 6), width=max(2, int(13 - i * 0.45)))
                point = end
    return mask


def etched(size: tuple[int, int], mask: Image.Image, seed: int) -> Image.Image:
    """Pale gouge with a dark lower lip, broken up like a hand-scratched line."""
    core = np.asarray(mask, np.float32) / 255 * (0.35 + 0.65 * step(noise(size, 14, seed), 0.3, 0.6))
    shadow = np.roll(np.roll(core, 6, axis=0), 4, axis=1)
    color = flat(size, (24, 20, 16))
    paint(color, core, (188, 178, 158))
    return rgba(color, np.maximum(core * 0.9, shadow * 0.65))


def wall_note() -> Image.Image:
    size = (2048, 1024)
    mask = text_mask(size, "HE ERASED THE LOGS \u2014 S-09", (1024, 380), 160, 1850)
    if ARABIC != "none":
        arabic = text_mask(size, "\u0645\u0633\u062d \u0627\u0644\u0633\u062c\u0644\u0627\u062a", (1024, 650), 150, 1500, True)
        mask = ImageChops.lighter(mask, arabic.point(lambda v: v * 3 // 4))
    else:  # abstract marks in place of Arabic
        marks = scratch_mask(size, 301, 2).resize((1200, 300))
        lower = Image.new("L", size, 0)
        lower.paste(marks, (424, 560))
        mask = ImageChops.lighter(mask, lower)
    # Small horizontal jitter makes the lettering look scratched rather than typeset.
    data = np.asarray(mask)
    shift = ((noise(size, 18, 302) - 0.5) * 18).astype(np.int32)
    rows, cols = np.indices(data.shape)
    jittered = data[rows, np.clip(cols + shift, 0, size[0] - 1)]
    return etched(size, Image.fromarray(jittered), 303)


ASSETS = {
    "sign_ward9.png": ((2048, 1024), lambda: sign("WARD 9", "\u0627\u0644\u0639\u0646\u0628\u0631 \u0669", (28, 48, 44), (184, 176, 151), 1)),
    "sign_security.png": ((2048, 1024), lambda: sign("SECURITY", "\u063a\u0631\u0641\u0629 \u0627\u0644\u0623\u0645\u0646", (26, 38, 62), (178, 175, 158), 11)),
    "sign_exam.png": ((2048, 1024), lambda: sign("EXAMINATION", "\u063a\u0631\u0641\u0629 \u0627\u0644\u0641\u062d\u0635", (28, 55, 38), (188, 181, 160), 21)),
    "sign_s09_warning.png": ((2048, 1024), lambda: sign("RESTRICTED \u2014 SECTOR S-09", "\u0642\u0637\u0627\u0639 \u0645\u062d\u0638\u0648\u0631", (112, 20, 16), (188, 154, 62), 31)),
    "decal_water_leak.png": ((2048, 2048), water_leak),
    "decal_floor_grime.png": ((2048, 2048), floor_grime),
    "decal_scratch_marks.png": ((2048, 2048), lambda: etched((2048, 2048), scratch_mask((2048, 2048), 401, 7), 402)),
    "decal_s09_wall_note.png": ((2048, 1024), wall_note),
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate WARD 9 HD decals and signs.")
    parser.add_argument("--dry-run", action="store_true", help="list outputs, write nothing")
    args = parser.parse_args()
    print(f"font: {FONT or 'Pillow default'} | Arabic: {ARABIC}")
    if ARABIC == "none":
        print("WARNING: Arabic omitted. Run: py -m pip install arabic-reshaper python-bidi")

    manifest_path = OUT / "manifest.json"
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        manifest = {}
    if not args.dry_run:
        OUT.mkdir(parents=True, exist_ok=True)
    failed = 0
    for index, (name, (size, build)) in enumerate(ASSETS.items(), 1):
        print(f"[{index}/{len(ASSETS)}] {name} {size[0]}x{size[1]}", end="", flush=True)
        if args.dry_run:
            print(" (dry run)")
            continue
        try:
            path = OUT / name
            temp = path.with_suffix(".tmp")
            build().save(temp, format="PNG")
            os.replace(temp, path)
            manifest[name] = {"width": size[0], "height": size[1], "bytes": path.stat().st_size,
                              "source": "procedural", "arabic": ARABIC}
            manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
            print(f" -> {path.stat().st_size / 1e6:.1f} MB")
        except Exception as exc:
            failed += 1
            print(f" FAILED: {exc}")
    print(f"done, {failed} failed. Output: {OUT}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
