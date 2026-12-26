#!/usr/bin/env python3
"""Draws the card back and the app icon. Needs Pillow.   build_art.py -> assets/back.png, icon.png"""
from math import cos, pi, sin
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
BACK, LINE, BRASS, IVORY = (30, 58, 74), (62, 94, 110), (201, 168, 106), (247, 243, 234)
S = 3                                  # drawn this much larger, then reduced


def curve(d, centre, radius, petals, depth, turn, color, width):
    """One closed line of an engraved rosette."""
    pts = []
    for i in range(721):
        a = 2 * pi * i / 720
        r = radius * (1 + depth * cos(petals * a + turn))
        pts.append((centre[0] + r * cos(a), centre[1] + r * sin(a)))
    d.line(pts, fill=color, width=width, joint="curve")


def back(w=800, h=600):
    im = Image.new("RGB", (w * S, h * S), BACK)
    d = ImageDraw.Draw(im)
    step = 25 * S
    for y in range(0, h * S + step, step):          # a lattice of small diamonds
        for x in range(0, w * S + step, step):
            d.line([(x - step, y), (x, y - step), (x + step, y), (x, y + step), (x - step, y)], fill=LINE, width=S)
            d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=LINE)
    c = (w * S / 2, h * S / 2)
    R = 165 * S
    d.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], fill=BACK, outline=BRASS, width=3 * S)
    R *= .94
    d.ellipse([c[0] - R, c[1] - R, c[0] + R, c[1] + R], outline=BRASS, width=S)
    for k in range(12):
        curve(d, c, 118 * S, 12, .24, k * pi / 6, BRASS, S)
    for k in range(6):
        curve(d, c, 58 * S, 8, .3, k * pi / 3, BRASS, S)
    return im.resize((w, h), Image.LANCZOS)


def card(face, w):
    """An ivory card around a picture, with room left for its shadow."""
    m = w // 22
    face = face.resize((w - 2 * m, (w - 2 * m) * 3 // 4), Image.LANCZOS)
    im = Image.new("RGBA", (w, face.height + 2 * m))
    ImageDraw.Draw(im).rounded_rectangle([0, 0, w - 1, im.height - 1], w // 20, fill=IVORY)
    im.paste(face, (m, m))
    return im


def icon():
    n = 1024
    im = Image.new("RGBA", (n * 2, n * 2))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([200, 200, 1848, 1848], 370, fill=(31, 61, 51))
    d.rounded_rectangle([240, 240, 1808, 1808], 332, outline=BRASS, width=7)
    for face, at, tilt in ((BACK_IMAGE, (870, 800), 8), (Image.open(ROOT / "assets/animals/lion.jpg"), (1150, 1230), -5)):
        c = card(face, 1060).rotate(tilt, Image.BICUBIC, expand=True)
        x, y = at[0] - c.width // 2, at[1] - c.height // 2
        shade = Image.new("RGBA", im.size)
        shade.paste((0, 0, 0, 150), (x, y + 22), c)
        im.alpha_composite(shade.filter(ImageFilter.GaussianBlur(26)))
        im.alpha_composite(c, (x, y))
    return im.resize((n, n), Image.LANCZOS)


BACK_IMAGE = back()
BACK_IMAGE.save(ROOT / "assets" / "back.png")
icon().save(ROOT / "icon.png")
