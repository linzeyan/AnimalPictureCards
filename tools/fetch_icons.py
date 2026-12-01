# /// script
# requires-python = ">=3.11"
# ///
"""Fetch the grid icons into the app bundle.

  Animals/Resources/Icons/<code points>.png   Noto Emoji 2D, 512² RGBA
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

Usage: uv run tools/fetch_icons.py
"""

from __future__ import annotations

import json
import shutil
import struct
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "Animals" / "Resources" / "animals.json"
OUT = ROOT / "Animals" / "Resources" / "Icons"
NOTO_COMMIT = "99701e07d3d1fe1bdbcdb14964547f0fd592966f"
RAW = f"https://raw.githubusercontent.com/googlefonts/noto-emoji/{NOTO_COMMIT}/"
SIZE = 512


def code_points(emoji: str) -> list[str]:
    return [f"{ord(c):x}" for c in emoji if ord(c) != 0xFE0F]


def fetch(path: str) -> bytes:
    with urllib.request.urlopen(RAW + path, timeout=60) as response:
        return response.read()


def main() -> int:
    emoji = [a["emoji"] for a in json.loads(CATALOG.read_text(encoding="utf-8"))]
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
    (OUT / "LICENSE").write_bytes(fetch("LICENSE"))
    print(f"{len(emoji)} icons → {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
