#!/usr/bin/env python3
"""Downloads and crops the photos listed in photos.json and cars.json.

  fetch_photos.py <download folder>  -> assets/<set>/*.jpg, assets/PHOTOS.md and assets/credits.txt

They are from Google's Open Images set: Flickr photos under CC BY 2.0. `box` is
where the subject is, as fractions of the photo; without one the middle is used.
Only needed to add or change photos; the results are committed. Keys have to
match scripts/pictures.gd.
"""
import json, sys, urllib.request
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent / "assets"
SOURCE = "https://open-images-dataset.s3.amazonaws.com/train/%s.jpg"
SETS = {"animals": "Wildlife", "places": "Landscapes", "landmarks": "Landmarks", "flowers": "Flowers", "cars": "Classic cars"}
LARGE = ["places", "landmarks"]        # shown one at a time in Grand Tour


def crop(im, box, air):
    """The 4:3 part of a photo around its subject, with a little air."""
    W, H = im.size
    if box is None:
        box, air = [0, 0, 1, 1], 1
        w = min(W, H * 4 / 3)
        h = w * 3 / 4
    else:
        w, h = (box[2] - box[0]) * W * air, (box[3] - box[1]) * H * air
        w, h = max(w, h * 4 / 3), max(h, w * 3 / 4)
        s = min(1, W / w, H / h)
        w, h = w * s, h * s
    x = min(max((box[0] + box[2]) / 2 * W - w / 2, 0), W - w)
    y = min(max((box[1] + box[3]) / 2 * H - h / 2, 0), H - h)
    return im.crop((int(x), int(y), int(x + w), int(y + h)))


photos = json.loads((HERE / "photos.json").read_text())
for car in json.loads((HERE / "cars.json").read_text()):
    for n, p in enumerate(car["photos"], 1):
        photos.append(p | {"set": "cars", "key": f"{car['key']}_{n}"})

cache = Path(sys.argv[1])
cache.mkdir(parents=True, exist_ok=True)
table = ["# Photos", "",
         "All of these are under [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/), found through",
         "[Open Images](https://storage.googleapis.com/openimages/web/index.html). Each was cropped and resized.", "",
         "| File | Photo | Photographer |", "| --- | --- | --- |"]
text = """Soli Memory. No ads, no accounts, no network.

Fonts: EB Garamond by the EB Garamond Project Authors and Source Sans 3 by
Adobe, SIL Open Font License 1.1.
Engine: Godot Engine, MIT licence, godotengine.org/license.
Sounds, card backs and everything else: made for this game.

The photographs, all cropped, are under Creative Commons Attribution 2.0
(creativecommons.org/licenses/by/2.0).
"""
for name, title in SETS.items():
    text += f"\n\n{title.upper()}\n\n"
    (ASSETS / name).mkdir(parents=True, exist_ok=True)
    for p in (p for p in photos if p["set"] == name):
        raw = cache / (p["id"] + ".jpg")
        if not raw.exists():
            raw.write_bytes(urllib.request.urlopen(SOURCE % p["id"], timeout=60).read())
        size = (960, 720) if name in LARGE else (640, 480)
        cut = crop(Image.open(raw).convert("RGB"), p.get("box"), 1.08 if name == "cars" else 1.25)
        cut.resize(size, Image.LANCZOS).save(ASSETS / name / f"{p['key']}.jpg", quality=88)
        safe = p["title"].replace("|", "/").replace("[", "(").replace("]", ")")
        table.append(f"| `{name}/{p['key']}.jpg` | [{safe}]({p['page']}) | {p['author'].replace('|', '/')} |")
        text += f"{p['title']}, by {p['author']}\n    {p['page'].replace('https://www.', '')}\n"
(ASSETS / "PHOTOS.md").write_text("\n".join(table) + "\n")
(ASSETS / "credits.txt").write_text(text)
