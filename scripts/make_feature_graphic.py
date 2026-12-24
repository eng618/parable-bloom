#!/usr/bin/env python3
"""Generate the Google Play feature graphic (1024x500) for Parable Bloom.

Composition ("Icon + gameplay"): watercolor-wash background sampled from the
brand palette, circular branded-icon hero on the left, stacked serif title +
tagline center, full-height gameplay screenshot bleeding off the right edge.

Usage:
    python3 scripts/make_feature_graphic.py [--out PATH] [--christmas] [--site] [--bundle]

Outputs:
    apps/parable-bloom/assets/images/feature-graphic-1024x500.png
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from zipfile import ZipFile

from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
ART = REPO_ROOT / "apps/parable-bloom/assets/art/app_icon_branded.png"
CAPTURES = (
    REPO_ROOT
    / "apps/parable-bloom/android/fastlane/screenshots/en-US"
)
DEFAULT_OUT = (
    REPO_ROOT
    / "apps/parable-bloom/assets/images/feature-graphic-1024x500.png"
)

W, H = 1024, 500

# Brand palette (cream/sage wash + deep garden green from site theme #177245)
BG_TOP = (251, 248, 241)
BG_BOTTOM = (214, 228, 203)
BLOB = (183, 205, 168)
TITLE_GREEN = (16, 96, 58)
TAGLINE_SLATE = (46, 59, 51)
SUBLINE_SAGE = (61, 92, 72)
WHITE = (255, 255, 255)

# GitHub's Linux runners use the game's bundled display typeface.
FONTS = REPO_ROOT / "apps/parable-bloom/assets/fonts"
SYSTEM_FONTS = Path("/System/Library/Fonts/Supplemental")


def listing_font(system_name: str, weight: str, size: int) -> ImageFont.FreeTypeFont:
    font = SYSTEM_FONTS / system_name
    if not font.is_file():
        font = FONTS / f"ParableDisplay-{weight}.ttf"
    return ImageFont.truetype(str(font), size)


def luminance(rgb: tuple[int, int, int]) -> float:
    def ch(c: int) -> float:
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (ch(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def vertical_gradient(size: tuple[int, int], top: tuple, bottom: tuple) -> Image.Image:
    w, h = size
    img = Image.new("RGB", size)
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        px_line = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = px_line
    return img


def soft_blob(base: Image.Image, center: tuple[int, int], radius: int,
              color: tuple[int, int, int], opacity: int = 60) -> Image.Image:
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x, y = center
    d.ellipse([x - radius, y - radius, x + radius, y + radius],
              fill=color + (opacity,))
    layer = layer.filter(ImageFilter.GaussianBlur(radius // 3))
    return Image.alpha_composite(base.convert("RGBA"), layer)


def circle_crop(img: Image.Image, size: int) -> Image.Image:
    img = img.convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, size, size], fill=255)
    img.putalpha(mask)
    return img


def round_left_corners(img: Image.Image, radius: int) -> Image.Image:
    """Round top-left + bottom-left corners, keep right edge square (bleed)."""
    img = img.convert("RGBA")
    w, h = img.size
    mask = Image.new("L", (w, h), 255)
    corner = Image.new("L", (radius * 2, radius * 2), 0)
    ImageDraw.Draw(corner).ellipse([0, 0, radius * 2, radius * 2], fill=255)
    mask.paste(corner.crop((0, 0, radius, radius)), (0, 0))  # TL
    mask.paste(corner.crop((0, radius, radius, radius * 2)), (0, h - radius))  # BL
    img.putalpha(mask)
    return img


def draw_text_with_halo(base: Image.Image, pos: tuple[int, int], text: str,
                        font: ImageFont.FreeTypeFont,
                        fill: tuple[int, int, int]) -> None:
    d = ImageDraw.Draw(base)
    x, y = pos
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            if dx or dy:
                d.text((x + dx, y + dy), text, font=font, fill=WHITE + (220,))
    d.text((x, y), text, font=font, fill=fill + (255,))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path)
    ap.add_argument("--christmas", action="store_true")
    ap.add_argument("--bundle", action="store_true", help="Package an eight-shot Play listing")
    ap.add_argument("--site", action="store_true", help="Also export the website gallery")
    ap.add_argument("--device", default="emulator_5554", help="Fastlane filename prefix")
    args = ap.parse_args()

    # The reviewed JPEGs are also the release masters. Only --site reads
    # raw device captures, so rebuilding the listings requires no emulator.
    gallery = {
        "home-welcome": "01_home_light",
        "home-dark": "01_home_dark",
        "gameplay-garden": "02_gameplay_light",
        "gameplay-ethereal": "06_tutorial_dark",
        "gameplay-tutorial": "06_tutorial_light",
        "level-complete": "03_win_light",
        "level-complete-dark": "03_win_dark",
        "journal": "04_journal_dark",
        "christmas-home": "01_home_christmas_light",
        "christmas-home-dark": "01_home_christmas_dark",
        "christmas-day": "02_gameplay_christmas_light",
        "christmas-evergreen": "02_gameplay_christmas_dark",
    }
    site = REPO_ROOT / "apps/parable-bloom-site/public/screenshots"
    if args.site:
        for name, scene in gallery.items():
            source = CAPTURES / f"{args.device}_{scene}.png"
            with Image.open(source) as frame:
                frame.convert("RGB").save(site / f"{name}.jpg", quality=94, optimize=True)

    scenes = ["gameplay-garden", "home-welcome", "level-complete", "journal"]
    if args.christmas:
        scenes = ["christmas-evergreen", "christmas-home", "christmas-day", "christmas-home-dark"] + scenes
    else:
        scenes += ["gameplay-ethereal", "home-dark", "level-complete-dark", "gameplay-tutorial"]
    screenshot = site / f"{scenes[0]}.jpg"
    for path in (ART, screenshot):
        if not path.exists():
            print(f"missing input: {path}", file=sys.stderr)
            return 1

    canvas = vertical_gradient((W, H), BG_TOP, BG_BOTTOM).convert("RGBA")
    # Watercolor blobs: sage wash top-right, soft green bottom-left
    canvas = soft_blob(canvas, (880, 90), 220, BLOB, 70)
    canvas = soft_blob(canvas, (140, 470), 200, BLOB, 55)
    canvas = soft_blob(canvas, (520, 250), 260, WHITE, 40)

    # --- Icon hero: 280px circle, left, vertically centered ---
    icon = circle_crop(Image.open(ART), 280)
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse([60 + 6, 110 + 10, 60 + 280 + 6, 110 + 280 + 10], fill=(60, 80, 60, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.alpha_composite(icon, (60, 110))
    # Thin white ring to delineate the wash-on-wash edge
    ring = ImageDraw.Draw(canvas)
    ring.ellipse([60, 110, 60 + 280, 110 + 280], outline=WHITE + (200,), width=5)

    # --- Screenshot card: full-height, bleeds off right edge ---
    shot = Image.open(screenshot).convert("RGB")
    sw, sh = shot.size
    target_ratio = 300 / 500
    crop_h = int(sw / target_ratio)
    crop_y = (sh - crop_h) // 2
    shot = shot.crop((0, crop_y, sw, crop_y + crop_h)).resize((300, 500), Image.LANCZOS)
    shot = round_left_corners(shot, 30)
    card_shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    cd = ImageDraw.Draw(card_shadow)
    cd.rounded_rectangle([724 + 8, 0, 724 + 300 + 8, 500], radius=30, fill=(60, 80, 60, 100))
    card_shadow = card_shadow.filter(ImageFilter.GaussianBlur(12))
    canvas = Image.alpha_composite(canvas, card_shadow)
    canvas.alpha_composite(shot, (724, 0))
    edge = ImageDraw.Draw(canvas)
    edge.line([(724, 30), (724, 470)], fill=WHITE + (230,), width=5)

    # --- Title block (stacked serif, center-left) ---
    title_font = listing_font("Georgia Bold.ttf", "Bold", 76)
    draw_text_with_halo(canvas, (378, 84), "Parable", title_font, TITLE_GREEN)
    draw_text_with_halo(canvas, (378, 168), "Bloom", title_font, TITLE_GREEN)
    tag_font = listing_font("Arial.ttf", "Regular", 30)
    tagline = "Christmas Evergreen" if args.christmas else "Find peace in puzzles."
    draw_text_with_halo(canvas, (382, 272), tagline, tag_font, TAGLINE_SLATE)
    sub_font = listing_font("Arial Bold.ttf", "Bold", 22)
    subtitle = "Pine, holly and starlight" if args.christmas else "504 offline puzzles"
    color = (132, 42, 42) if args.christmas else SUBLINE_SAGE
    draw_text_with_halo(canvas, (382, 322), subtitle, sub_font, color)

    # --- Contrast self-check (title green vs nearby background, off-glyph) ---
    flat = canvas.convert("RGB")
    # Draw text onto a copy first? No — sample points known to be background:
    # right of "Parable"/"Bloom" (text ends ~x680), and the gap above tagline.
    bg_points = [(700, 110), (700, 210), (390, 262), (660, 300)]
    ratios = []
    for pt in bg_points:
        bg_sample = flat.getpixel(pt)
        # Skip pixels that are themselves text/edge (near title green or white edge)
        if bg_sample[:3] == TITLE_GREEN or bg_sample[:3] == (254, 254, 254):
            continue
        ratios.append(contrast(TITLE_GREEN, bg_sample))
    ratio = min(ratios) if ratios else 0
    print(f"title contrast vs local bg: {ratio:.2f} (need >= 4.5)")
    if ratio < 4.5:
        print("contrast check FAILED", file=sys.stderr)
        return 1

    out = args.out or (
        DEFAULT_OUT.with_name("feature-graphic-christmas-1024x500.png")
        if args.christmas else DEFAULT_OUT
    )
    out.parent.mkdir(parents=True, exist_ok=True)
    flat.save(out, "PNG", optimize=True)
    print(f"wrote {out} ({out.stat().st_size // 1024} KB)")
    if args.bundle:
        app = REPO_ROOT / "apps/parable-bloom"
        season = "christmas" if args.christmas else "garden"
        archive = app / f"build/play-{season}.zip"
        archive.parent.mkdir(parents=True, exist_ok=True)
        with ZipFile(archive, "w") as bundle:
            for copy in (app / "android/fastlane/metadata/en-US").glob("*.txt"):
                bundle.write(copy, copy.name)
            bundle.write(out, "images/featureGraphic.png")
            for index, scene in enumerate(scenes, 1):
                bundle.write(site / f"{scene}.jpg", f"images/phoneScreenshots/{index}_{scene}.jpg")
        print(f"wrote {archive}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
