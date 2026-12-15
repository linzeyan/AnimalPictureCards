# /// script
# requires-python = ">=3.11"
# ///
"""Fetch the grid icons into the app bundle.

  Animals/Resources/Icons/<code points>.png   Noto Emoji 2D, 512² RGBA
  Animals/Resources/Icons/<id>.png            animals with no emoji: tools/icons/<id>.svg,
                                              drawn for this app in Noto's style, or
                                              tools/icons/<id>.png, redrawn from the
                                              animal's photo by tools/stylize_icons.py
  Animals/Resources/Icons/roar.png            BUTTONS, drawn the same way, on the call switch
  Animals/Resources/Icons/<flag code points>.png  FLAGS, Noto's waved flags (public domain),
                                              on the language switches
  Animals/Resources/Icons/LICENSE             its license (SIL OFL 1.1), shipped with the app

Pictures, not the system's Apple emoji: Apple emoji may not be embedded in an app's
content (App Review Guidelines 5.2.5). The repo's LICENSE has been OFL 1.1 since
2024-07-29 (commit 254596e "Update LICENSE to OFL"); the README's "images are Apache
2.0" line predates that switch. OFL allows bundling with software as long as the
license text travels with it, hence the copied LICENSE.

The emoji list is read from Animals/Resources/animals.json, the one source of truth. A
file is named by the emoji's code points in hex, VS16 (FE0F) dropped, joined by "-":
the name `Animal.iconFileName` looks up. The commit is pinned so a rerun fetches the
same pictures; bump NOTO_COMMIT to take new artwork.

Usage: uv run tools/fetch_icons.py     (needs rsvg-convert for the drawn icons)
"""

from __future__ import annotations

import json
import shutil
import struct
import subprocess
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "Animals" / "Resources" / "animals.json"
OUT = ROOT / "Animals" / "Resources" / "Icons"
DRAWN = ROOT / "tools" / "icons"
# The flag of each voice's region, in PlaybackStep order after the call: zh-TW,
# en-US, ja-JP, pt-BR, fr-FR, es-ES, ko-KR. Must match PlaybackStep.iconFileName.
FLAGS = ["🇹🇼", "🇺🇸", "🇯🇵", "🇧🇷", "🇫🇷", "🇪🇸", "🇰🇷"]
# Drawn button pictures that are not animals: the call switch's roaring lion.
# Must match PlaybackStep.iconFileName.
BUTTONS = ["roar"]
NOTO_COMMIT = "99701e07d3d1fe1bdbcdb14964547f0fd592966f"
RAW = f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{NOTO_COMMIT}/"
SIZE = 512


def code_points(emoji: str) -> list[str]:
    return [f"{ord(c):x}" for c in emoji if ord(c) != 0xFE0F]


def fetch(path: str) -> bytes:
    with urllib.request.urlopen(RAW + path, timeout=60) as response:
        return response.read()


def main() -> int:
    animals = json.loads(CATALOG.read_text(encoding="utf-8"))
    emoji = [a["emoji"] for a in animals if a["emoji"]]
    drawn = [a["id"] for a in animals if not a["emoji"]]
    missing = [i for i in drawn if not (DRAWN / f"{i}.svg").exists() and not (DRAWN / f"{i}.png").exists()]
    if missing:
        print(f"no emoji and no tools/icons/<id>.svg or .png: {' '.join(missing)}", file=sys.stderr)
        return 1
    upstream = {e: f"2D/png/{SIZE}/emoji_u{'_'.join(code_points(e))}.png" for e in emoji}
    with ThreadPoolExecutor(8) as pool:
        data = list(pool.map(lambda e: fetch(upstream[e]), emoji))
    wrong = [e for e, png in zip(emoji, data)
             if png[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", png[16:24]) != (SIZE, SIZE)]
    if wrong:
        print(f"not a {SIZE}² PNG: {' '.join(wrong)}", file=sys.stderr)
        return 1
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    for e, png in zip(emoji, data):
        (OUT / f"{'-'.join(code_points(e))}.png").write_bytes(png)
    for flag in FLAGS:
        svg = fetch(f"third_party/region-flags/waved-svg/emoji_u{'_'.join(code_points(flag))}.svg")
        subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-a", "-o",
                        str(OUT / f"{'-'.join(code_points(flag))}.png")], input=svg, check=True)
    for i in drawn + BUTTONS:
        if (DRAWN / f"{i}.png").exists():
            shutil.copyfile(DRAWN / f"{i}.png", OUT / f"{i}.png")
            continue
        subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", str(OUT / f"{i}.png"),
                        str(DRAWN / f"{i}.svg")], check=True)
    (OUT / "LICENSE").write_bytes(fetch("LICENSE"))
    print(f"{len(emoji)} Noto + {len(drawn)} drawn icons + {len(FLAGS)} flags → {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
