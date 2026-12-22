# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy"]
# ///
"""Fetch the real photos (Wikimedia Commons) and animal sounds into the bundle.

  Animals/Resources/Photos/<id>.jpg    longest edge PHOTO_EDGE px
  Animals/Resources/Sounds/<id>.m4a    the loudest CLIP seconds, loudness-normalised
  Animals/Resources/credits.json       author, licence and source of every file above

tools/media_sources.json pins one file per animal; this script never picks files
itself, so a rerun produces the same app. A photo, and a sound given as a plain file
name, is a Commons file whose licence is read from Commons at fetch time. A sound given
as an object comes from elsewhere (Freesound, xeno-canto, Mixkit, archive.org,
SoundBible) and
carries its own url, page, title, author and licence.
Photos must be in ALLOWED: CC0, public domain, CC BY or CC BY-SA; GFDL-only is refused
(its full text would have to ship with every image). Sounds may also be under Mixkit's
licence, which allows use inside apps. Refused for both: NC and the BBC's RemArc
(personal, educational and research use only; an App Store app needs a licence to
publish, guideline 5.2.1), and ND (the clip is cut and loudness-normalised, an
adaptation).

Sounds: Commons recordings run from 1 s to minutes, with silence and handling noise.
The clip kept is the CLIP-second window with the most energy, unless the source pins
`start`/`length`; it gets short fades and EBU R128 loudness normalisation so no
animal is startlingly louder than the next.

Usage:
  uv run tools/media.py fetch          download, convert, write credits.json
  uv run tools/media.py review         write build/media-review.html to audition
Needs ffmpeg on PATH.
"""

from __future__ import annotations

import hashlib
import html
import io
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "tools" / "media_sources.json"
CATALOG = ROOT / "Animals" / "Resources" / "animals.json"
PHOTOS = ROOT / "Animals" / "Resources" / "Photos"
SOUNDS = ROOT / "Animals" / "Resources" / "Sounds"
CREDITS = ROOT / "Animals" / "Resources" / "credits.json"
# Downloads are kept so a rerun (or one cut short by rate limiting) resumes.
CACHE = ROOT / "build" / "media-cache"
API = "https://commons.wikimedia.org/w/api.php"
# Wikimedia asks automated clients for a descriptive User-Agent.
UA = {"User-Agent": "AnimalsAppAssetFetcher/1.0 (offline children's picture-card app)"}
ALLOWED = re.compile(r"^(CC0( 1\.0)?|Public domain|CC BY(-SA)? [1-4]\.\d?( [a-z-]+)?)$")
SOUND_ALLOWED = re.compile(r"^(CC0( 1\.0)?|Public domain|CC BY(-SA)? [1-4]\.\d?( [a-z-]+)?"
                           r"|Mixkit Sound Effects Free License)$")
PHOTO_EDGE = 1600
CLIP = 3.0
RATE = 22050


def download(url: str) -> bytes:
    cached = CACHE / hashlib.sha256(url.encode()).hexdigest()
    if cached.exists():
        return cached.read_bytes()
    data = request(url)
    CACHE.mkdir(parents=True, exist_ok=True)
    cached.write_bytes(data)
    # upload.wikimedia.org rate-limits bursts; one file every couple of seconds is fine.
    time.sleep(2)
    return data


def request(url: str) -> bytes:
    for attempt in range(8):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as response:
                return response.read()
        except urllib.error.HTTPError as error:
            if error.code != 429:
                raise
            time.sleep(30 * (attempt + 1))
    raise SystemExit(f"rate limited: {url}")


def file_info(names: list[str], thumb_width: int | None) -> dict[str, dict]:
    """Commons title (spaces, no prefix) → url, thumb url, licence metadata."""
    info = {}
    for i in range(0, len(names), 40):
        params = {"action": "query", "format": "json", "prop": "imageinfo",
                  "iiprop": "url|extmetadata|size", "titles": "|".join("File:" + n for n in names[i:i + 40])}
        if thumb_width:
            params["iiurlwidth"] = thumb_width
        data = json.loads(request(API + "?" + urllib.parse.urlencode(params)))["query"]
        for page in data["pages"].values():
            if "missing" in page:
                raise SystemExit(f"not on Commons: {page['title']}")
            ii = page["imageinfo"][0]
            meta = {k: v.get("value", "") for k, v in ii.get("extmetadata", {}).items()}
            info[page["title"][5:]] = {
                "url": ii["url"], "thumb": ii.get("thumburl", ii["url"]), "page": ii["descriptionurl"],
                "width": ii.get("width"), "license": meta.get("LicenseShortName", ""),
                "licenseUrl": meta.get("LicenseUrl", ""),
                "author": plain(meta.get("Artist", "")) or plain(meta.get("Credit", "")),
            }
        time.sleep(1)
    return info


def plain(markup: str) -> str:
    text = html.unescape(re.sub(r"<[^>]+>", "", markup))
    return re.sub(r"\s+", " ", text).strip()


def title(name: str) -> str:
    return name.replace("_", " ")


def photo(data: bytes, out: Path) -> None:
    image = Image.open(io.BytesIO(data))
    image = image.convert("RGB")
    image.thumbnail((PHOTO_EDGE, PHOTO_EDGE), Image.LANCZOS)
    image.save(out, "JPEG", quality=82, optimize=True, progressive=True)


def sound(data: bytes, out: Path, start: float | None, length: float | None) -> None:
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "src"
        src.write_bytes(data)
        pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", str(src), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                             check=True, capture_output=True).stdout
        samples = np.frombuffer(pcm, dtype=np.float32)
        duration = len(samples) / RATE
        length = min(length or CLIP, duration)
        if start is None:
            # Loudest window by running energy over 10 ms frames.
            frame = RATE // 100
            energy = np.add.reduceat(samples ** 2, np.arange(0, len(samples), frame))
            span = max(1, int(length * 100))
            sums = np.convolve(energy, np.ones(span), mode="valid")
            start = float(np.argmax(sums)) / 100
        fade = min(0.08, length / 4)
        filters = (f"atrim={start:.3f}:{start + length:.3f},asetpts=PTS-STARTPTS,"
                   f"afade=t=in:d={fade},afade=t=out:st={length - fade:.3f}:d={fade},"
                   "loudnorm=I=-16:TP=-1.5:LRA=11")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-af", filters, "-ac", "1", "-ar", "44100",
                        "-c:a", "aac", "-b:a", "80k", str(out)], check=True)


def fetch() -> int:
    sources = {k: v for k, v in json.loads(SOURCES.read_text(encoding="utf-8")).items() if not k.startswith("_")}
    ids = [a["id"] for a in json.loads(CATALOG.read_text(encoding="utf-8"))]
    if set(ids) != set(sources):
        print(f"media_sources.json and animals.json disagree: {sorted(set(ids) ^ set(sources))}", file=sys.stderr)
        return 1
    photos = file_info([title(s["photo"]) for s in sources.values()], PHOTO_EDGE)
    sounds = file_info([title(s["sound"]) for s in sources.values() if isinstance(s.get("sound"), str)], None)
    for s in sources.values():
        if isinstance(s.get("sound"), dict):
            d = s["sound"]
            sounds[d["url"]] = {"url": d["url"], "page": d["page"], "license": d["license"],
                                  "licenseUrl": d.get("licenseUrl", ""), "author": d.get("author", "")}
    refused = [f"{n}: {i['license'] or 'no licence'}" for n, i in photos.items() if not ALLOWED.match(i["license"])]
    refused += [f"{n}: {i['license'] or 'no licence'}" for n, i in sounds.items() if not SOUND_ALLOWED.match(i["license"])]
    if refused:
        print("licence not allowed:\n  " + "\n  ".join(refused), file=sys.stderr)
        return 1

    for folder in (PHOTOS, SOUNDS):
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir(parents=True)
    # Converting is cheap and deterministic; only the downloads are cached.
    credits = []
    for animal in ids:
        source = sources[animal]
        p = photos[title(source["photo"])]
        photo(download(p["thumb"]), PHOTOS / f"{animal}.jpg")
        credits.append(credit(animal, "photo", source["photo"], p, source.get("photoAuthor")))
        s = None
        if "sound" in source:
            pinned = source["sound"]
            name, s = (pinned, sounds[title(pinned)]) if isinstance(pinned, str) else (pinned["title"], sounds[pinned["url"]])
            sound(download(s["url"]), SOUNDS / f"{animal}.m4a", source.get("start"), source.get("length"))
            credits.append(credit(animal, "sound", name, s, source.get("soundAuthor")))
        print(f"{animal:13} photo {p['license']:16} sound {s['license'] if s else '-'}", flush=True)
    CREDITS.write_text(json.dumps(credits, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"{len(ids)} photos, {sum('sound' in s for s in sources.values())} sounds → {CREDITS.relative_to(ROOT)}")
    return 0


def credit(animal: str, kind: str, name: str, info: dict, author: str | None) -> dict:
    # `author` overrides the Commons Artist field where that is a sentence or a URL
    # rather than a name ("This picture was realized by …").
    return {"id": animal, "kind": kind, "title": title(name), "author": author or info["author"],
            "license": info["license"], "licenseUrl": info["licenseUrl"], "source": info["page"]}


def review() -> int:
    """A page to look at every photo and listen to every sound in one place. Each sound
    has a 「聽不出來」 box: a call a grown-up can't place teaches a child nothing, so the
    ticked ids, copied with the button, are the sounds to drop from media_sources.json."""
    animals = json.loads(CATALOG.read_text(encoding="utf-8"))
    credits = json.loads(CREDITS.read_text(encoding="utf-8"))
    by = {(c["id"], c["kind"]): c for c in credits}
    rows = []
    for a in animals:
        p, s = by.get((a["id"], "photo")), by.get((a["id"], "sound"))
        audio = (f'<audio controls preload="none" src="{(SOUNDS / (a["id"] + ".m4a")).as_uri()}"></audio>'
                 f'<label><input type="checkbox" value="{a["id"]}"> 聽不出來</label>'
                 f'<small>{html.escape(s["title"])}<br>{html.escape(s["license"])}</small>') if s else "<small>（無叫聲）</small>"
        rows.append(f'<div class="c"><img src="{(PHOTOS / (a["id"] + ".jpg")).as_uri()}"><b>{a["zh"]} {a["en"]}</b>'
                    f'<small>{html.escape(p["author"])} · {html.escape(p["license"])}</small>{audio}</div>')
    page = ("<!doctype html><meta charset=utf-8><title>Animals media review</title><style>"
            "body{font:14px -apple-system;padding:16px}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(260px,1fr));gap:16px}"
            ".c{display:flex;flex-direction:column;gap:4px}img{width:100%;aspect-ratio:4/3;object-fit:cover;border-radius:12px}"
            "audio{width:100%}header{position:sticky;top:0;background:#fff;padding:8px 0;z-index:1}</style>"
            "<header><button id=copy>複製勾選的 id</button> <span id=n></span></header><main>" + "".join(rows) + "</main>"
            "<script>const boxes=[...document.querySelectorAll('input[type=checkbox]')];"
            "const count=()=>n.textContent=boxes.filter(b=>b.checked).length+' 個';"
            "boxes.forEach(b=>b.onchange=count);count();"
            "copy.onclick=()=>navigator.clipboard.writeText(JSON.stringify(boxes.filter(b=>b.checked).map(b=>b.value)));"
            "document.addEventListener('play',e=>document.querySelectorAll('audio').forEach(x=>x!==e.target&&x.pause()),true);"
            "</script>")
    out = ROOT / "build" / "media-review.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text(page, encoding="utf-8")
    print(out)
    return 0


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else ""
    sys.exit({"fetch": fetch, "review": review}.get(command, lambda: (print(__doc__), 2)[1])())
