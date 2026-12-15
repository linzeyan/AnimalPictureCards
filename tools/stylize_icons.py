# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""Grid icons for animals Noto has no emoji for, made from the animal's own photo.

  photo  Animals/Resources/Photos/<id>.jpg
  → cut out with Vision (tools/cutout.swift), centred on white
  → redrawn in a flat, cute Noto-like style by Qwen-Image-Edit-2511 (local, MLX)
  → cut out again, padded to a square
  → tools/icons/<id>.png  (512², RGBA), which tools/fetch_icons.py ships

Starting from the photo keeps the species right; a text-only prompt drifts. An animal
whose cut-out loses its body (the water strider's hair-thin legs) sets "wholePhoto" and
the model gets the uncut photo. The seed
per animal is pinned in tools/icon_styles.json so a rerun redraws the same picture.
Some seeds draw a sticker (a white rim with a dark edge around the animal) or a black
outline round the animal; an animal without a pinned seed gets seeds 1..MAX_SEEDS until
one has neither, and that seed is pinned. If every seed has one, the seed least over
either limit is pinned, every seed is kept in build/icon-variants/<id>/ to pick from by
hand, and the animal is listed at the end.

Usage:
  uv run tools/stylize_icons.py <id> [<id> ...] --variants 3   seeds 1..3 → build/icon-variants/<id>/
  uv run tools/stylize_icons.py [<id> ...]                     → tools/icons/<id>.png, pinned seed
                                                              or the first rimless one (no ids:
                                                              every pinned animal)
Needs: macOS 14+, mlxgen (uv tool) and the model under ~/git/mlx-dir/models; run
`make media` first so the photos exist. One GPU job at a time: the run holds
/tmp/smallgame-mlxgen.lock, shared with the other projects that use the GPU.
"""

from __future__ import annotations

import argparse
import fcntl
import json
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PHOTOS = ROOT / "Animals" / "Resources" / "Photos"
STYLES = ROOT / "tools" / "icon_styles.json"
ICONS = ROOT / "tools" / "icons"
VARIANTS = ROOT / "build" / "icon-variants"
CUTOUT = ROOT / "build" / "cutout"
MODEL = Path.home() / "git/mlx-dir/models/AbstractFramework/qwen-image-edit-2511-8bit"
LOCK = Path("/tmp/smallgame-mlxgen.lock")
CANVAS = 768
SIZE = 512
MAX_SEEDS = 4
RIM_LIMIT = 0.1
OUTLINE_LIMIT = 0.17


def build_cutout() -> None:
    source = ROOT / "tools" / "cutout.swift"
    if not CUTOUT.exists() or CUTOUT.stat().st_mtime < source.stat().st_mtime:
        CUTOUT.parent.mkdir(exist_ok=True)
        subprocess.run(["xcrun", "swiftc", "-O", "-o", str(CUTOUT), str(source)], check=True)


def cutout(src: Path, out: Path) -> Image.Image:
    subprocess.run([str(CUTOUT), str(src), str(out)], check=True)
    return Image.open(out).convert("RGBA")


def square(subject: Image.Image, side: int, fill: float, background) -> Image.Image:
    scale = side * fill / max(subject.size)
    subject = subject.resize((max(1, round(subject.width * scale)), max(1, round(subject.height * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", (side, side), background)
    canvas.alpha_composite(subject, ((side - subject.width) // 2, (side - subject.height) // 2))
    return canvas


def white_rim(icon: Image.Image) -> float:
    """How much whiter the band 2-15 px inside the outline is than the body inside it: a
    sticker rim is white all round, a white bird (egret, crane) is white throughout."""
    alpha = icon.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    core = alpha.filter(ImageFilter.MinFilter(31))
    band = ImageChops.subtract(alpha.filter(ImageFilter.MinFilter(5)), core)
    rgb = list(icon.convert("RGB").getdata())

    def white(mask: Image.Image) -> float:
        inside = [px for px, m in zip(rgb, mask.getdata()) if m]
        return sum(min(px) > 225 for px in inside) / max(len(inside), 1)

    return white(band) - white(core)


def dark_rim(icon: Image.Image) -> float:
    """How much darker the band 1-5 px inside the outline is than both the body and the band
    7-15 px in: a black line drawn round the animal (user, 2026-12-14: it looks odd), not a
    black animal or thin dark legs (tapir, warthog), which are dark in both bands."""
    alpha = icon.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    core = alpha.filter(ImageFilter.MinFilter(31))
    band = ImageChops.subtract(alpha.filter(ImageFilter.MinFilter(3)), alpha.filter(ImageFilter.MinFilter(11)))
    rgb = list(icon.convert("RGB").getdata())

    def dark(mask: Image.Image) -> float:
        inside = [px for px, m in zip(rgb, mask.getdata()) if m]
        return sum(max(px) < 80 for px in inside) / max(len(inside), 1)

    inner = ImageChops.subtract(alpha.filter(ImageFilter.MinFilter(15)), core)
    return dark(band) - max(dark(core), dark(inner))


def stylize(animal: str, seed: int, steps: int, prompt: str, out: Path, tmp: Path,
             whole: bool = False) -> tuple[float, float]:
    photo = PHOTOS / f"{animal}.jpg"
    subject = Image.open(photo).convert("RGBA") if whole else cutout(photo, tmp / "cut.png")
    source = square(subject, CANVAS, 1.0 if whole else 0.86, (255, 255, 255, 255))
    source.convert("RGB").save(tmp / "source.png")
    started = time.time()
    with LOCK.open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        subprocess.run(["mlxgen", "generate", "--model", str(MODEL), "--prompt", prompt, "--steps", str(steps),
                        "--seed", str(seed), "--width", str(CANVAS), "--height", str(CANVAS),
                        "--image-path", str(tmp / "source.png"), "--output", str(tmp / "drawn.png")],
                       check=True, stdout=subprocess.DEVNULL)
    icon = square(cutout(tmp / "drawn.png", tmp / "drawn-cut.png"), SIZE, 0.94, (0, 0, 0, 0))
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.parent.is_relative_to(VARIANTS):
        Image.open(tmp / "drawn.png").convert("RGB").resize((SIZE, SIZE)).save(out.with_suffix(".raw.jpg"))
    icon.save(out)
    rim, outline = white_rim(icon), dark_rim(icon)
    print(f"{animal:13} seed {seed}  rim {rim:.2f}  outline {outline:.2f}  {time.time() - started:5.0f}s"
          + (f" → {out.relative_to(ROOT)}" if out.is_relative_to(ROOT) else ""), flush=True)
    return rim, outline


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("ids", nargs="*")
    parser.add_argument("--variants", type=int, default=0)
    args = parser.parse_args()
    styles = json.loads(STYLES.read_text(encoding="utf-8"))
    pinned = {k: v for k, v in styles.items() if not k.startswith("_")}
    ids = args.ids or list(pinned)
    missing = [i for i in ids if not (PHOTOS / f"{i}.jpg").exists()]
    if missing:
        print(f"no photo (run make media): {' '.join(missing)}", file=sys.stderr)
        return 1
    build_cutout()
    outlined = []
    for animal in ids:
        entry = pinned.get(animal, {})
        prompt = entry.get("fullPrompt") or styles["_prompt"] + entry.get("prompt", "")
        whole = entry.get("wholePhoto", False)
        with tempfile.TemporaryDirectory() as tmp:
            if args.variants:
                for seed in range(1, args.variants + 1):
                    stylize(animal, seed, styles["_steps"], prompt, VARIANTS / animal / f"{seed}.png", Path(tmp), whole)
            elif "seed" in pinned.get(animal, {}):
                stylize(animal, pinned[animal]["seed"], styles["_steps"], prompt, ICONS / f"{animal}.png", Path(tmp), whole)
            else:
                tried = {}
                for n in range(1, MAX_SEEDS + 1):
                    rim, outline = stylize(animal, n, styles["_steps"], prompt, Path(tmp) / f"{n}.png", Path(tmp), whole)
                    tried[n] = max(rim / RIM_LIMIT, outline / OUTLINE_LIMIT)
                    if tried[n] < 1:
                        break
                seed = min(tried, key=tried.get)
                if tried[seed] >= 1:
                    outlined.append(f"{animal}:{seed}")
                    for n in tried:
                        (VARIANTS / animal).mkdir(parents=True, exist_ok=True)
                        shutil.copy(Path(tmp) / f"{n}.png", VARIANTS / animal / f"{n}.png")
                ICONS.mkdir(exist_ok=True)
                shutil.copy(Path(tmp) / f"{seed}.png", ICONS / f"{animal}.png")
                styles[animal] = {**styles.get(animal, {}), "seed": seed}
                STYLES.write_text(json.dumps(styles, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if outlined:
        print(f"every seed drew a sticker rim or a black outline, kept the closest, all seeds in build/icon-variants: {' '.join(outlined)}",
              file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
