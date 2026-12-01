# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""Render the app icon: the home grid in miniature, four habitat-tinted tiles holding
Noto Emoji animals (land, sea, air), so the icon looks like the first screen.

  Animals/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png   1024², RGB

RGB without alpha: App Store Connect rejects an icon with an alpha channel even when
it is fully opaque. The corners stay square; iOS applies its own mask. The emoji are
rendered from Noto's SVGs (same pinned commit as tools/fetch_icons.py) so they stay
sharp at 1024 px.

Usage: uv run tools/make_icon.py     (needs rsvg-convert)
"""

import io
import subprocess
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Animals" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
NOTO = "https://raw.githubusercontent.com/googlefonts/noto-emoji/99701e07d3d1fe1bdbcdb14964547f0fd592966f/2D/svg/"
SIZE = 1024
BACKGROUND = (255, 244, 226)
# (emoji code point, tile tint) in reading order; tints match Theme.tint.
TILES = [("1f981", (255, 227, 189)), ("1f433", (199, 235, 255)),
         ("1f989", (227, 222, 255)), ("1f43c", (255, 227, 189))]
# Tight margins: at home-screen size every pixel of animal counts.
MARGIN, GAP, RADIUS, INSET = 80, 32, 104, 34


def emoji(code: str, size: int) -> Image.Image:
    svg = urllib.request.urlopen(f"{NOTO}emoji_u{code}.svg", timeout=60).read()
    png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size)], input=svg,
                         check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def main() -> None:
    icon = Image.new("RGB", (SIZE, SIZE), BACKGROUND)
    draw = ImageDraw.Draw(icon)
    tile = (SIZE - 2 * MARGIN - GAP) // 2
    for index, (code, tint) in enumerate(TILES):
        x = MARGIN + (index % 2) * (tile + GAP)
        y = MARGIN + (index // 2) * (tile + GAP)
        draw.rounded_rectangle((x, y, x + tile, y + tile), RADIUS, fill=tint)
        picture = emoji(code, tile - 2 * INSET)
        icon.paste(picture, (x + INSET, y + INSET), picture)
    icon.save(OUT)
    print(OUT.relative_to(ROOT))


if __name__ == "__main__":
    main()
