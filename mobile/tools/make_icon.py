#!/usr/bin/env python3
"""Generates the CRM app icon set (Android, iOS, web) from one drawing.

Design: four overlapping red discs on white (top, right, bottom, left in
layer order) leaving a small white diamond at the centre. Run from anywhere:

    python mobile/tools/make_icon.py

Outputs are written into the Flutter project (android res, ios assets, web
icons) plus the 1024px source at app/assets/icon/app_icon.png.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent / "app"
SIZE = 1024

# (centre-x, centre-y, radius, RGBA) as fractions of the canvas, layer order:
# left salmon first, then dark bottom, bright top, saturated right on top.
CIRCLES = [
    (0.29, 0.50, 0.180, (255, 79, 75, 255)),
    (0.50, 0.71, 0.180, (200, 0, 0, 255)),
    (0.50, 0.29, 0.180, (255, 56, 51, 255)),
    (0.71, 0.50, 0.180, (255, 33, 33, 255)),
]


def render_base(size=SIZE, transparent=False):
    """The full-bleed artwork (white field), or just the discs when transparent."""
    bg = (0, 0, 0, 0) if transparent else (255, 255, 255, 255)
    img = Image.new("RGBA", (size, size), bg)
    draw = ImageDraw.Draw(img)
    for cx, cy, r, colour in CIRCLES:
        x, y, rad = cx * size, cy * size, r * size
        draw.ellipse([x - rad, y - rad, x + rad, y + rad], fill=colour)
    return img if transparent else img.convert("RGB")


def save_resized(base, path, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    base.resize((size, size), Image.LANCZOS).save(path)


def main():
    base = render_base()
    (ROOT / "assets/icon").mkdir(parents=True, exist_ok=True)
    base.save(ROOT / "assets/icon/app_icon.png")

    # Android legacy mipmaps.
    densities = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, px in densities.items():
        save_resized(base, ROOT / f"android/app/src/main/res/mipmap-{name}/ic_launcher.png", px)

    # Android adaptive icon: transparent foreground (discs in the safe zone)
    # over a white background.
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    glyph = render_base(432, transparent=True)
    fg.paste(glyph.resize((288, 288), Image.LANCZOS), (72, 72), glyph.resize((288, 288), Image.LANCZOS))
    fg_dir = ROOT / "android/app/src/main/res/mipmap-xxxhdpi"
    fg.save(fg_dir / "ic_launcher_foreground.png")
    anydpi = ROOT / "android/app/src/main/res/mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<adaptive-icon xmlns:android=\"http://schemas.android.com/apk/res/android\">\n"
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    values = ROOT / "android/app/src/main/res/values/ic_launcher_background.xml"
    values.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n    <color name="ic_launcher_background">#FFFFFF</color>\n</resources>\n'
    )

    # iOS: one PNG per Contents.json entry (size * scale).
    ios_dir = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ios_dir / "Contents.json").read_text())
    for entry in contents["images"]:
        filename = entry.get("filename")
        if not filename:
            continue
        size_pt = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        save_resized(base, ios_dir / filename, int(size_pt * scale))

    # Web / PWA icons (maskable: discs padded into the safe zone on white).
    web = ROOT / "web/icons"
    save_resized(base, web / "Icon-192.png", 192)
    save_resized(base, web / "Icon-512.png", 512)
    maskable = Image.new("RGB", (512, 512), (255, 255, 255))
    maskable.paste(base.resize((410, 410), Image.LANCZOS), (51, 51))
    maskable.save(web / "Icon-maskable-512.png")
    maskable.resize((192, 192), Image.LANCZOS).save(web / "Icon-maskable-192.png")

    print("icon set written")


if __name__ == "__main__":
    main()
