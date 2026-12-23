#!/usr/bin/env python3
"""Generates the CRM app icon set (Android, iOS, web) from one drawing.

Design: brand-indigo gradient field, three ascending white bars and a rising
accent dot/arrow — growth chart, no text. Run from anywhere:

    python mobile/tools/make_icon.py

Outputs are written into the Flutter project (android res, ios assets, web
icons) plus the 1024px source at app/assets/icon/app_icon.png.
"""

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent / "app"
SIZE = 1024
TOP = (61, 90, 254)      # brand #3D5AFE
BOTTOM = (76, 29, 149)   # deep violet
WHITE = (255, 255, 255)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def draw_glyph(draw, box):
    """White ascending bars + rising dot, drawn inside `box` (x0,y0,x1,y1)."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    heights = [0.34, 0.52, 0.74]
    gap = w * 0.07
    bar_w = (w - gap * (len(heights) - 1)) / len(heights)
    baseline = y0 + h * 0.86
    for i, frac in enumerate(heights):
        bx0 = x0 + i * (bar_w + gap)
        by0 = baseline - h * frac
        draw.rounded_rectangle([bx0, by0, bx0 + bar_w, baseline], radius=bar_w * 0.32, fill=WHITE)
    # Rising trend line above the bars (no arrowhead: bars carry the message).
    pts = [
        (x0 + bar_w * 0.5, baseline - h * heights[0] - h * 0.07),
        (x0 + bar_w + gap + bar_w * 0.5, baseline - h * heights[1] - h * 0.09),
        (x1 - bar_w * 0.5, baseline - h * heights[2] - h * 0.10),
    ]
    draw.line(pts, fill=WHITE, width=max(8, int(w * 0.045)), joint="curve")


def render_base(size=SIZE, inset=0.13):
    img = Image.new("RGB", (size, size), TOP)
    px = img.load()
    for y in range(size):
        row_color = lerp(TOP, BOTTOM, y / max(1, size - 1))
        for x in range(size):
            px[x, y] = row_color
    draw = ImageDraw.Draw(img)
    m = size * inset
    draw_glyph(draw, (m, m, size - m, size - m))
    return img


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

    # Android adaptive icon: glyph-only foreground (safe zone) on brand color.
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    glyph = render_base(432, inset=0.0).resize((288, 288), Image.LANCZOS)
    # Knock out the gradient field: keep only near-white glyph pixels.
    glyph = glyph.convert("RGBA")
    data = glyph.getdata()
    glyph.putdata([(255, 255, 255, 255) if (r > 235 and g > 235 and b > 235) else (255, 255, 255, 0) for r, g, b, *_ in data])
    fg.paste(glyph, (72, 72), glyph)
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
        '<resources>\n    <color name="ic_launcher_background">#3D5AFE</color>\n</resources>\n'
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

    # Web / PWA icons (maskable gets a padded variant).
    web = ROOT / "web/icons"
    save_resized(base, web / "Icon-192.png", 192)
    save_resized(base, web / "Icon-512.png", 512)
    maskable = Image.new("RGB", (512, 512), TOP)
    small = render_base(512, inset=0.16)
    maskable.paste(small.resize((410, 410), Image.LANCZOS), (51, 51))
    maskable.save(web / "Icon-maskable-192.png".replace("192", "512"))
    maskable.resize((192, 192), Image.LANCZOS).save(web / "Icon-maskable-192.png")

    print("icon set written")


if __name__ == "__main__":
    main()
