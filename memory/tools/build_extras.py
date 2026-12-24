#!/usr/bin/env python3
"""Draws the card back emblem, the hiding bush and the app icon as SVG.

  build_extras.py <folder>     then: node render_extras.js <folder>
"""
import base64, math, sys
from pathlib import Path
from build_scenes import oval, path

HERE = Path(__file__).resolve().parent
out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)


def svg(name, w, h, body):
    (out / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {w} {h}" width="{w}" height="{h}">{body}</svg>')


def emblem(cx, cy, k):
    s = ""
    for ring, n, size, dist, color in ((0, 12, 46, 118, "#ffb59c"), (1, 8, 42, 72, "#ffe3d3"), (2, 1, 34, 0, "#ffc857")):
        for i in range(n):
            a = 360 / n * i + ring * 22.5
            s += f'<g transform="translate({cx} {cy}) rotate({a}) scale({k})">' + (path(f"M0,{-dist + size * .9} C{size * .62},{-dist} {size * .4},{-dist - size * .8} 0,{-dist - size} C{-size * .4},{-dist - size * .8} {-size * .62},{-dist} 0,{-dist + size * .9} Z", color) if dist else oval(0, 0, size, size, color)) + "</g>"
    return s


svg("emblem", 360, 360, emblem(180, 180, 1.05))

b = oval(200, 268, 176, 22, "#000000", 'opacity=".2"')
for x, y, r, c in ((82, 206, 70, "#2f7d46"), (318, 206, 70, "#2f7d46"), (140, 132, 82, "#37904f"), (262, 134, 80, "#37904f"), (200, 200, 100, "#3fa05a"), (200, 98, 66, "#3fa05a"),
                   (112, 190, 44, "#57b86f"), (176, 112, 46, "#57b86f"), (268, 172, 48, "#57b86f"), (206, 214, 40, "#6cc981")):
    b += oval(x, y, r, r * .92, c)
b = f'<clipPath id="c"><rect x="0" y="0" width="400" height="274"/></clipPath><g clip-path="url(#c)">{b}</g>'
for x, y in ((92, 150), (300, 120), (158, 236), (252, 230), (212, 70), (336, 214), (60, 226)):
    b += oval(x, y, 9, 9, "#ffd9e6") + oval(x, y, 4, 4, "#ffb02e")
svg("bush", 400, 296, b)

koala = base64.b64encode((HERE.parent / "assets/pictures/koala.png").read_bytes()).decode()
card = lambda x, y, a, fill, inner: f'<g transform="translate({x} {y}) rotate({a})"><rect x="-222" y="-276" width="444" height="560" rx="52" fill="#000" opacity=".22"/><rect x="-222" y="-290" width="444" height="560" rx="52" fill="#fffaf0"/><rect x="-194" y="-262" width="388" height="504" rx="34" fill="{fill}"/>{inner}</g>'
svg("icon", 1024, 1024, '<defs><linearGradient id="b" x2="0" y2="1"><stop stop-color="#3f86a8"/><stop offset="1" stop-color="#1d4566"/></linearGradient></defs>'
    '<rect x="100" y="100" width="824" height="824" rx="185" fill="url(#b)"/>'
    + card(400, 530, -11, "#f2704f", emblem(0, -10, 1.15))
    + card(620, 540, 9, "#bfe6d2", f'<image x="-172" y="-186" width="344" height="344" xlink:href="data:image/png;base64,{koala}"/>'))
