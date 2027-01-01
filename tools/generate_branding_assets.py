#!/usr/bin/env python3
"""Generate WARD 9 icon (.png/.ico) and boot splash into assets/branding/ (Python 3.10+).

Requires: pip install pillow numpy
Arabic without libraqm also needs: pip install arabic-reshaper python-bidi
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont, features
except ImportError as exc:
    sys.exit(f"Missing dependency ({exc.name}). Run: py -m pip install pillow numpy")

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "branding"
WIN = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts"
LINUX = Path("/usr/share/fonts/truetype/dejavu")
ICO_SIZES = [256, 128, 64, 48, 32, 16]
EDGE = (9, 11, 12)  # #090B0C
AMBER, TEAL, BONE = (214, 147, 62), (58, 128, 120), (205, 199, 180)


def first_font(*paths: Path) -> Path | None:
    return next((p for p in paths if p.is_file()), None)


LATIN = first_font(WIN / "impact.ttf", WIN / "arialbd.ttf", WIN / "tahomabd.ttf", LINUX / "DejaVuSans-Bold.ttf")
ARAB = first_font(ROOT / "assets" / "fonts" / "arabic_font.ttf", WIN / "tahomabd.ttf",
                  WIN / "arialbd.ttf", LINUX / "DejaVuSans-Bold.ttf")


def arabic_mode() -> str:
    if ARAB is None:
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


def text_mask(size: tuple[int, int], text: str, centre: tuple[float, float], px: int,
              max_width: int, arabic: bool = False, stroke: int = 0) -> np.ndarray:
    kwargs: dict = {}
    engine = None
    if arabic and ARABIC == "raqm":
        kwargs = {"direction": "rtl", "language": "ar"}
    elif arabic:
        import arabic_reshaper
        from bidi.algorithm import get_display
        text = get_display(arabic_reshaper.reshape(text))
        engine = ImageFont.Layout.BASIC
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    path = ARAB if arabic else LATIN
    while True:
        font = ImageFont.truetype(str(path), px, layout_engine=engine) if path else ImageFont.load_default(size=px)
        box = draw.textbbox((0, 0), text, font=font, stroke_width=stroke, **kwargs)
        if box[2] - box[0] <= max_width or px <= 10:
            break
        px = int(px * 0.95)
    pos = (centre[0] - (box[0] + box[2]) / 2, centre[1] - (box[1] + box[3]) / 2)
    draw.text(pos, text, font=font, fill=255, stroke_width=stroke, stroke_fill=255, **kwargs)
    return np.asarray(mask, np.float32) / 255


def noise(size: tuple[int, int], cell: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    total = np.zeros((size[1], size[0]), np.float32)
    weight, amp = 0.0, 1.0
    for _ in range(4):
        small = rng.integers(0, 256, (size[1] // cell + 2, size[0] // cell + 2), dtype=np.uint8)
        total += np.asarray(Image.fromarray(small).resize(size, Image.Resampling.BICUBIC), np.float32) / 255 * amp
        weight += amp
        amp *= 0.5
        cell = max(cell // 2, 2)
    return total / weight


def blend(img: np.ndarray, mask: np.ndarray, rgb: tuple[int, int, int], opacity: float = 1.0) -> None:
    m = (mask * opacity)[..., None]
    img[:] = img * (1 - m) + np.array(rgb, np.float32) * m


def glow(mask: np.ndarray, radius: float) -> np.ndarray:
    img = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(img, np.float32) / 255


def icon(small: bool = False) -> Image.Image:
    size = (1024, 1024)
    y, x = np.mgrid[0:1024, 0:1024].astype(np.float32)
    dist = np.hypot(x - 512, y - 470) / 640
    img = np.zeros((1024, 1024, 3), np.float32) + (24, 30, 31)
    img *= (0.75 + 0.5 * noise(size, 190, 3))[..., None]
    blend(img, np.clip(1 - dist, 0, 1), TEAL, 0.55)
    rust = np.clip((dist - 0.45) * 2.2, 0, 1) * np.clip((noise(size, 120, 4) - 0.4) * 5, 0, 1)
    blend(img, rust, (102, 52, 24), 0.9)

    frame = Image.new("L", size, 0)
    ImageDraw.Draw(frame).rounded_rectangle((52, 52, 971, 971), radius=96, outline=255, width=46 if small else 28)
    frame_mask = np.asarray(frame, np.float32) / 255
    blend(img, frame_mask, (150, 112, 70))

    if small:
        digits = text_mask(size, "09", (512, 512), 640, 780, stroke=10)
    else:
        digits = text_mask(size, "09", (512, 430), 530, 740, stroke=4)
        caption = text_mask(size, "WARD 9", (512, 812), 150, 700)
        blend(img, caption, BONE, 0.95)
    blend(img, glow(digits, 34), AMBER, 0.8)
    wear = 1.0 if small else 1 - 0.55 * np.clip((noise(size, 26, 5) - 0.66) * 9, 0, 1)
    blend(img, digits * wear, (240, 218, 172))
    if not small:
        img += ((noise(size, 3, 6) - 0.5) * 18)[..., None]

    alpha = Image.new("L", size, 0)
    ImageDraw.Draw(alpha).rounded_rectangle((16, 16, 1007, 1007), radius=128, fill=255)
    rgb = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    rgb.putalpha(alpha)
    return rgb


def splash() -> Image.Image:
    w, h = 1920, 1080
    size = (w, h)
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    focus = np.clip(1 - np.hypot((x - w / 2) / 760, (y - h * 0.45) / 430), 0, 1)
    light = focus * focus * (3 - 2 * focus)
    img = np.zeros((h, w, 3), np.float32) + EDGE
    blend(img, light * (0.5 + noise(size, 260, 11)), (25, 52, 50), 0.8)

    title = text_mask(size, "WARD 9", (w / 2, 450), 260, 1200)
    blend(img, glow(title, 28), TEAL, 0.6)
    wear = 1 - 0.6 * np.clip((noise(size, 20, 12) - 0.64) * 8, 0, 1)
    blend(img, title * wear, BONE)
    if ARABIC != "none":
        blend(img, text_mask(size, "\u0627\u0644\u0639\u0646\u0628\u0631 \u0669", (w / 2, 665), 110, 900, True), AMBER, 0.85)
    blend(img, text_mask(size, "GODOT 4.8", (170, 1010), 26, 300), (86, 96, 96))
    blend(img, text_mask(size, "LOADING...", (w - 170, 1010), 26, 300), (86, 96, 96))

    border = np.clip(np.minimum.reduce([x, w - 1 - x, y, h - 1 - y]) / 220, 0, 1)
    img *= 1 - (0.14 * (y % 4 < 2) * light)[..., None]
    img += ((noise(size, 3, 13) - 0.5) * 9 * border * light)[..., None]
    return Image.fromarray(np.clip(np.round(img), 0, 255).astype(np.uint8))


def save_atomic(img: Image.Image, path: Path, fmt: str, **options) -> None:
    tmp = path.with_name(path.name + ".tmp")
    img.save(tmp, format=fmt, **options)
    os.replace(tmp, path)
    print(f"  {path.name:18} {path.stat().st_size / 1024:8.1f} KB")


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate WARD 9 branding assets.")
    parser.add_argument("--dry-run", action="store_true", help="list outputs, write nothing")
    args = parser.parse_args()
    print(f"font: {LATIN or 'Pillow default'} | Arabic: {ARABIC}")
    if args.dry_run:
        print(f"would write to {OUT}")
        return 0
    OUT.mkdir(parents=True, exist_ok=True)
    large, simple = icon(), icon(small=True)
    save_atomic(large, OUT / "ward9_icon.png", "PNG", optimize=True)
    frames = [(large if s > 48 else simple).resize((s, s), Image.Resampling.LANCZOS) for s in ICO_SIZES]
    save_atomic(frames[0], OUT / "ward9_icon.ico", "ICO",
                sizes=[(s, s) for s in ICO_SIZES], append_images=frames[1:])
    save_atomic(splash(), OUT / "ward9_splash.png", "PNG", optimize=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
