#!/usr/bin/env python3
"""Downloads and crops the classic car photos listed in cars.json.

  fetch_cars.py <download folder>    -> assets/cars/*.jpg and assets/cars/CREDITS.md

The photos are from Google's Open Images set: Flickr photos under CC BY 2.0.
`box` is where the car is, as fractions of the photo. Only needed to add or
change cars; the results are committed. Names have to match scripts/pictures.gd.
"""
import json, sys, urllib.request
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "cars"
SOURCE = "https://open-images-dataset.s3.amazonaws.com/train/%s.jpg"
SIZE = (480, 360)


def crop(im, box):
    """A 4:3 cut around the car, with a little air."""
    W, H = im.size
    x0, y0, x1, y1 = box[0] * W, box[1] * H, box[2] * W, box[3] * H
    w, h = (x1 - x0) * 1.08, (y1 - y0) * 1.08
    if w / h < 4 / 3:
        w = h * 4 / 3
    else:
        h = w * 3 / 4
    s = min(1, W / w, H / h)
    w, h = w * s, h * s
    x = min(max((x0 + x1) / 2 - w / 2, 0), W - w)
    y = min(max((y0 + y1) / 2 - h / 2, 0), H - h)
    return im.crop((int(x), int(y), int(x + w), int(y + h))).resize(SIZE, Image.LANCZOS)


cache = Path(sys.argv[1])
cache.mkdir(parents=True, exist_ok=True)
OUT.mkdir(parents=True, exist_ok=True)
lines = ["# Classic car photos", "",
         "All of these are under [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/), found through",
         "[Open Images](https://storage.googleapis.com/openimages/web/index.html). Each was cropped and resized.", "",
         "| File | Photo | Photographer |", "| --- | --- | --- |"]
for car in json.loads((HERE / "cars.json").read_text()):
    for n, p in enumerate(car["photos"], 1):
        raw = cache / (p["id"] + ".jpg")
        if not raw.exists():
            raw.write_bytes(urllib.request.urlopen(SOURCE % p["id"], timeout=60).read())
        name = f"{car['key']}_{n}.jpg"
        crop(Image.open(raw).convert("RGB"), p["box"]).save(OUT / name, quality=88)
        title = p["title"].replace("|", "/").replace("[", "(").replace("]", ")")
        lines.append(f"| `{name}` | [{title}]({p['page']}) | {p['author'].replace('|', '/')} |")
(OUT / "CREDITS.md").write_text("\n".join(lines) + "\n")

# The same list in plain text, for the Credits window in the game.
text = """Soli Memory. No ads, no accounts, no network.

Animals, food and things: Fluent Emoji by Microsoft, MIT licence.
Font: Nunito by the Nunito Project Authors, SIL Open Font License 1.1.
Engine: Godot Engine, MIT licence, godotengine.org/license.
Landscapes, sounds and everything else: made for this game.

Classic car photos, all cropped, under Creative Commons Attribution 2.0
(creativecommons.org/licenses/by/2.0):

"""
for car in json.loads((HERE / "cars.json").read_text()):
    for p in car["photos"]:
        text += f"{p['title']}, by {p['author']}\n    {p['page'].replace('https://www.', '')}\n"
(OUT.parent / "credits.txt").write_text(text)
