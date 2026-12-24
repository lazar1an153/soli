#!/usr/bin/env python3
"""Downloads the card pictures from Microsoft's Fluent Emoji (MIT licence).

  fetch_pictures.py      -> assets/pictures/*.png

Only needed to add or change pictures; the results are committed. The names
have to match scripts/pictures.gd.
"""
import sys, urllib.parse, urllib.request
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "pictures"
BASE = "https://raw.githubusercontent.com/microsoft/fluentui-emoji/main/assets/"
# our name: Fluent's name, where they differ
PICTURES = {
    # animals
    "koala": "", "kangaroo": "", "lion": "", "tiger": "Tiger face", "elephant": "", "giraffe": "",
    "zebra": "", "panda": "", "fox": "", "frog": "", "penguin": "", "owl": "", "duck": "",
    "rabbit": "Rabbit face", "hedgehog": "", "turtle": "", "dolphin": "", "octopus": "", "crab": "",
    "butterfly": "", "ladybird": "Lady beetle", "parrot": "", "flamingo": "", "peacock": "",
    "camel": "Two-hump camel", "cow": "Cow face", "pig": "Pig face", "horse": "Horse face",
    "monkey": "Monkey face", "bat": "", "sloth": "", "otter": "", "snail": "", "whale": "Spouting whale",
    "fish": "Tropical fish", "goat": "", "bee": "Honeybee", "beaver": "", "swan": "", "crocodile": "",
    # food
    "apple": "Red apple", "banana": "", "grapes": "", "strawberry": "", "watermelon": "", "pineapple": "",
    "cherries": "", "lemon": "", "avocado": "", "carrot": "", "corn": "Ear of corn", "broccoli": "",
    "mushroom": "", "bread": "", "cheese": "Cheese wedge", "pretzel": "", "pie": "", "cake": "Birthday cake",
    "ice cream": "Soft ice cream", "doughnut": "", "honey": "Honey pot", "egg": "Cooking", "pizza": "",
    "sandwich": "", "tea": "Teacup without handle", "popcorn": "", "croissant": "", "aubergine": "Eggplant",
    # things
    "guitar": "", "umbrella": "", "alarm clock": "", "bicycle": "", "sailboat": "", "balloon": "",
    "key": "Old key", "camera": "", "telescope": "", "kite": "", "trumpet": "", "violin": "", "teapot": "",
    "books": "", "train": "Locomotive", "tractor": "", "rocket": "", "crown": "", "top hat": "", "scissors": "",
    "football": "Soccer ball", "cricket": "Cricket game", "hammer": "", "light bulb": "", "gift": "Wrapped gift",
    "drum": "", "anchor": "", "boot": "Hiking boot",
}

missing = []
for name, source in PICTURES.items():
    out = OUT / (name.replace(" ", "_") + ".png")
    if out.exists():
        continue
    source = source or name.capitalize()
    url = BASE + urllib.parse.quote(source) + "/3D/" + source.lower().replace(" ", "_") + "_3d.png"
    try:
        out.write_bytes(urllib.request.urlopen(url, timeout=30).read())
    except Exception as e:
        missing.append((name, url, str(e)))
for m in missing:
    print(*m)
sys.exit(bool(missing))
