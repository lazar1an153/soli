#!/usr/bin/env python3
"""Draws the landscapes. Each is an SVG, 1600 x 1000, with everything that
matters inside the middle 1000 x 1000, which is what a card shows.

  build_scenes.py <folder>     writes <folder>/<name>.svg

render_scenes.js turns them into assets/scenes (cards) and assets/wide
(backdrops). Only needed to change the art; the results are committed.
"""
import math, random, sys
from pathlib import Path

W, H = 1600, 1000
R = random.Random(1)
_ids = 0


def grad(stops, horizontal=False):
    """A gradient, as (definition, reference)."""
    global _ids
    _ids += 1
    n = len(stops) - 1
    end = 'x2="1" y2="0"' if horizontal else 'x2="0" y2="1"'
    body = "".join(f'<stop offset="{i / n:.3f}" stop-color="{c}"/>' for i, c in enumerate(stops))
    return f'<linearGradient id="g{_ids}" x1="0" y1="0" {end}>{body}</linearGradient>', f"url(#g{_ids})"


def paint(color):
    if isinstance(color, (list, tuple)):
        return grad(color)
    return "", color


def path(d, color, extra=""):
    a, b = paint(color)
    return f'{a}<path d="{d}" fill="{b}" {extra}/>'


def line(d, color, width, extra=""):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round" {extra}/>'


def rect(x, y, w, h, color, extra=""):
    a, b = paint(color)
    return f'{a}<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{b}" {extra}/>'


def oval(x, y, rx, ry, color, extra=""):
    a, b = paint(color)
    return f'{a}<ellipse cx="{x:.1f}" cy="{y:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{b}" {extra}/>'


def poly(points, color, extra=""):
    return path("M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in points) + " Z", color, extra)


def sky(*colors):
    return rect(0, 0, W, H, list(colors))


def sun(x, y, r, color="#fff3c4", glow="#ffe08a"):
    return "".join(oval(x, y, r * k, r * k, glow, f'opacity="{o}"') for k, o in ((3.2, .10), (2.2, .16), (1.5, .28))) + oval(x, y, r, r, color)


def smooth(points):
    """A soft curve through points."""
    d = f"M{points[0][0]:.1f},{points[0][1]:.1f}"
    for i in range(len(points) - 1):
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        d += f" C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p2[0]:.1f},{p2[1]:.1f}"
    return d


def hills(y, amp, color, seed, step=200):
    """Rolling ground from y to the bottom of the picture."""
    r = random.Random(seed)
    pts = [(x, y + r.uniform(-amp, amp)) for x in range(-step, W + step * 2, step)]
    return path(smooth(pts) + f" L{W + step},{H} L{-step},{H} Z", color)


def peak(x, y, w, h, color, shade, snow="", cap=.3):
    """A mountain with a lit side, a shaded side and maybe a snow cap."""
    left, right, top = (x - w / 2, y + h), (x + w / 2, y + h), (x, y)
    ridge = [top, (x + w * .05, y + h * .25), (x - w * .03, y + h * .5), (x + w * .06, y + h * .75), (x + w * .01, y + h)]
    out = poly([left, top, right], color) + poly(ridge + [right], shade)
    if snow:
        a = cap
        out += poly([top, (x - w / 2 * a, y + h * a), (x - w * a * .27, y + h * a * .8), (x - w * a * .1, y + h * a * 1.15),
                     (x + w * a * .08, y + h * a * .8), (x + w * a * .25, y + h * a * 1.1), (x + w / 2 * a, y + h * a)], snow)
        out += poly([top, (x + w * .05 * a, y + h * a * .5), (x + w * a * .08, y + h * a * .8), (x + w * a * .25, y + h * a * 1.1), (x + w / 2 * a, y + h * a)], "#9db7d6", 'opacity=".55"')
    return out


def cloud(x, y, s, color="#ffffff", opacity=.9):
    parts = [(0, 0, 90, 34), (-52, -14, 42, 34), (4, -34, 54, 46), (56, -12, 40, 32)]
    return f'<g opacity="{opacity}">' + "".join(oval(x + a * s, y + b * s, c * s, d * s, color) for a, b, c, d in parts) + "</g>"


def stars(n, low, seed, color="#ffffff"):
    r = random.Random(seed)
    return "".join(oval(r.uniform(0, W), r.uniform(0, low), k, k, color, f'opacity="{r.uniform(.5, 1):.2f}"') for k in [r.uniform(1.5, 4.5) for _ in range(n)])


def ripples(y0, y1, n, color, seed, opacity=.5):
    r = random.Random(seed)
    out = ""
    for _ in range(n):
        y = r.uniform(y0, y1)
        k = (y - y0) / (y1 - y0)
        w = 30 + 110 * k * r.uniform(.6, 1.2)
        x = r.uniform(0, W)
        out += line(f"M{x:.0f},{y:.0f} h{w:.0f}", color, 3 + 5 * k)
    return f'<g opacity="{opacity}">{out}</g>'


def shadow(x, y, rx, ry=None):
    return oval(x, y, rx, ry or rx * .22, "#000000", 'opacity=".16"')


def tree(x, y, s, leaf="#4c9a4a", light="#6fb85f", trunk="#7a5236"):
    """A round leafy tree standing at (x, y)."""
    return (shadow(x, y, 70 * s) + path(f"M{x - 13 * s},{y} L{x - 8 * s},{y - 120 * s} H{x + 8 * s} L{x + 13 * s},{y} Z", trunk)
            + oval(x, y - 170 * s, 86 * s, 92 * s, leaf) + oval(x - 48 * s, y - 128 * s, 52 * s, 48 * s, leaf) + oval(x + 50 * s, y - 130 * s, 50 * s, 46 * s, leaf)
            + oval(x - 26 * s, y - 200 * s, 46 * s, 42 * s, light, 'opacity=".75"'))


def pine(x, y, s, color="#2f6b52", light="#3f8465", snow=""):
    out = shadow(x, y, 56 * s) + rect(x - 9 * s, y - 40 * s, 18 * s, 42 * s, "#6b4a34")
    for k, w in ((0, 74), (1, 60), (2, 44)):
        b = y - 30 * s - k * 62 * s
        out += poly([(x - w * s, b), (x, b - 112 * s), (x + w * s, b)], color) + poly([(x - w * s, b), (x, b - 112 * s), (x - w * .1 * s, b)], light)
        if snow:
            out += poly([(x - w * .42 * s, b - 64 * s), (x, b - 112 * s), (x + w * .42 * s, b - 64 * s), (x + w * .1 * s, b - 76 * s), (x - w * .1 * s, b - 60 * s)], snow)
    return out


def gum(x, y, s, leaf="#6f9c74", light="#93b98c"):
    """A eucalypt: pale leaning trunk, leaves in clumps."""
    out = shadow(x, y, 80 * s)
    out += line(f"M{x},{y} C{x + 10 * s},{y - 160 * s} {x - 30 * s},{y - 240 * s} {x + 12 * s},{y - 400 * s}", "#e9ddcb", 34 * s)
    out += line(f"M{x + 9 * s},{y} C{x + 19 * s},{y - 160 * s} {x - 21 * s},{y - 240 * s} {x + 21 * s},{y - 400 * s}", "#c9b49b", 10 * s)
    out += line(f"M{x - 6 * s},{y - 220 * s} C{x - 60 * s},{y - 270 * s} {x - 90 * s},{y - 320 * s} {x - 110 * s},{y - 380 * s}", "#dccbb5", 17 * s)
    out += line(f"M{x - 4 * s},{y - 270 * s} C{x + 50 * s},{y - 310 * s} {x + 90 * s},{y - 340 * s} {x + 105 * s},{y - 400 * s}", "#dccbb5", 15 * s)
    for a, b, w, h in ((-115, -400, 92, 56), (110, -415, 88, 54), (5, -470, 118, 66), (-50, -440, 70, 44)):
        out += oval(x + a * s, y + b * s, w * s, h * s, leaf) + oval(x + (a - 18) * s, y + (b - 18) * s, w * .6 * s, h * .5 * s, light, 'opacity=".8"')
    return out


def palm(x, y, s, lean=60, leaf="#2f8f5b", light="#54b06f"):
    tx, ty = x + lean * s, y - 330 * s
    out = shadow(x, y, 50 * s) + line(f"M{x},{y} Q{x + lean * .15 * s},{y - 190 * s} {tx},{ty}", "#8a6243", 24 * s)
    out += line(f"M{x - 4 * s},{y} Q{x + lean * .12 * s},{y - 190 * s} {tx - 4 * s},{ty}", "#a97d57", 8 * s)
    for k, a in enumerate((200, 168, 235, 340, 12, 305, 270)):
        dx, dy = math.cos(math.radians(a)), math.sin(math.radians(a))
        ex, ey = tx + dx * 165 * s, ty + dy * 105 * s + 62 * s
        mx, my = tx + dx * 95 * s, ty + dy * 115 * s - 32 * s
        out += path(f"M{tx:.1f},{ty:.1f} Q{mx:.1f},{my - 22 * s:.1f} {ex:.1f},{ey:.1f} Q{mx:.1f},{my + 34 * s:.1f} {tx:.1f},{ty:.1f} Z", light if k % 2 else leaf)
    return out + "".join(oval(tx + a * s, ty + 12 * s, 13 * s, 13 * s, "#6b4630") for a in (-13, 12))


def flower(x, y, s, color, middle="#ffd54f", stem="#3e8a45"):
    out = line(f"M{x},{y} V{y - 60 * s}", stem, 6 * s)
    for k in range(6):
        a = k * math.pi / 3
        out += oval(x + math.cos(a) * 17 * s, y - 60 * s + math.sin(a) * 17 * s, 13 * s, 13 * s, color)
    return out + oval(x, y - 60 * s, 11 * s, 11 * s, middle)


def grass(y0, y1, n, color, seed, h=26):
    r = random.Random(seed)
    out = ""
    for _ in range(n):
        x, y = r.uniform(0, W), r.uniform(y0, y1)
        k = h * (.6 + .8 * (y - y0) / (y1 - y0))
        out += line(f"M{x:.0f},{y:.0f} l{-k * .35:.0f},{-k:.0f} M{x:.0f},{y:.0f} l0,{-k * 1.25:.0f} M{x:.0f},{y:.0f} l{k * .35:.0f},{-k:.0f}", color, 4)
    return out


def birds(x, y, s, color="#3b4a5a"):
    return "".join(line(f"M{x + a * s},{y + b * s} q{12 * s},{-14 * s} {24 * s},0 q{12 * s},{-14 * s} {24 * s},0", color, 5 * s) for a, b in ((0, 0), (70, -34), (120, 14)))


# --- The places ---------------------------------------------------------------

def desert():
    s = sky("#f9b46b", "#fdd79a", "#ffeccb") + sun(1010, 250, 82)
    s += hills(560, 40, ["#eaa05a", "#d98645"], 3, 330) + hills(680, 60, ["#f3b869", "#e39a4d"], 8, 380)
    s += path("M-20,840 C300,640 620,700 830,860 C1080,740 1350,720 1640,820 V1000 H-20 Z", ["#ffd083", "#efae5d"])
    s += path("M830,860 C700,800 520,760 400,745 C560,820 620,900 600,1000 H1000 C960,930 900,890 830,860 Z", "#dc9850", 'opacity=".55"')
    for x, y, k in ((560, 770, 1.25), (1130, 800, .85)):
        s += shadow(x, y, 80 * k) + line(f"M{x},{y} V{y - 270 * k}", "#3f8f5f", 62 * k)
        s += line(f"M{x},{y - 100 * k} h{-82 * k} v{-80 * k} M{x},{y - 140 * k} h{80 * k} v{-78 * k}", "#3f8f5f", 40 * k)
        s += line(f"M{x - 12 * k},{y - 14 * k} V{y - 270 * k} M{x + 12 * k},{y - 14 * k} V{y - 270 * k}", "#63b07c", 5 * k)
    return s


def ice():
    s = sky("#9fd0f2", "#cfe9fb", "#f1faff") + cloud(520, 170, 1.1) + cloud(1130, 120, .8)
    s += poly([(330, 560), (430, 330), (520, 270), (610, 380), (690, 350), (800, 560)], ["#ffffff", "#c9e5f7"])
    s += poly([(520, 270), (610, 380), (590, 560), (500, 560)], "#a9d1ec", 'opacity=".7"')
    s += poly([(930, 560), (1010, 420), (1100, 380), (1210, 560)], ["#ffffff", "#bfdff4"]) + poly([(1100, 380), (1210, 560), (1090, 560)], "#a3cce9", 'opacity=".7"')
    s += poly([(-10, 560), (60, 440), (200, 400), (280, 560)], ["#ffffff", "#c9e5f7"]) + poly([(1330, 560), (1430, 350), (1610, 420), (1610, 560)], ["#ffffff", "#c9e5f7"])
    s += rect(0, 555, W, 445, ["#3f94c9", "#256c9f"]) + ripples(580, 760, 26, "#bfe3f7", 4)
    s += path("M-20,800 C200,730 420,760 640,745 C900,730 1200,780 1640,740 V1000 H-20 Z", ["#ffffff", "#d3e9f8"])
    s += path("M-20,830 C300,850 600,800 900,850 C1200,880 1400,830 1640,850 V1000 H-20 Z", "#e9f5fd")
    for x, y, w in ((760, 670, 130), (1010, 640, 80), (450, 650, 70)):
        s += oval(x, y + 12, w, 22, "#1f5f8d", 'opacity=".5"') + oval(x, y, w, 20, "#f5fbff")
    return s


def beach():
    s = sky("#59b9ec", "#a9ddf6", "#e2f5fb") + sun(1090, 190, 72) + cloud(480, 200, 1.0) + cloud(850, 130, .6)
    s += rect(0, 470, W, 400, ["#1f8fc0", "#3cb7cf", "#8fe0dc"]) + ripples(490, 700, 24, "#ffffff", 7)
    s += poly([(860, 440), (860, 330), (960, 440)], "#ffffff") + poly([(850, 440), (850, 350), (790, 440)], "#ff7b5a") + path("M780,452 H970 L940,490 H810 Z", "#7a4a35")
    s += path("M-20,800 C300,700 700,790 1000,730 C1250,690 1450,730 1640,700 V1000 H-20 Z", "#ffffff", 'opacity=".85"')
    s += path("M-20,825 C300,725 700,815 1000,755 C1250,715 1450,755 1640,725 V1000 H-20 Z", ["#fbe2a8", "#f0c67d"])
    s += palm(440, 880, 1.35, 90) + shadow(960, 900, 150)
    s += line("M960,900 L930,640", "#f4f0e6", 14) + path("M740,690 C770,540 1060,500 1110,650 Z", "#ffffff")
    s += path("M740,690 C770,540 1060,500 1110,650 L1030,662 C1010,580 950,560 915,565 C870,580 840,620 830,678 Z", "#f0573f")
    return s


def farm():
    s = sky("#7cc6ef", "#bfe4f7", "#eef8f2") + cloud(500, 170, 1.0) + cloud(1120, 210, .8)
    s += hills(560, 30, ["#a7cf72", "#8dbd5c"], 5, 300) + hills(660, 26, ["#8cc05a", "#6fa646"], 9, 360)
    for k in range(-6, 7):
        s += line(f"M{800 + k * 40},770 L{800 + k * 175},1010", "#c99a4f" if k % 2 else "#e3bf6a", 34)
    s += path("M-20,770 C400,730 1100,730 1640,770 V785 C1100,750 400,750 -20,785 Z", "#6fa646")
    s += rect(850, 500, 300, 240, ["#d9483b", "#b93329"]) + poly([(820, 510), (890, 400), (1000, 340), (1110, 400), (1180, 510)], "#7c2b26") + poly([(850, 510), (908, 418), (1000, 368), (1092, 418), (1150, 510)], "#d9483b")
    s += rect(940, 590, 120, 150, "#8f2a22") + line("M940,590 L1060,740 M1060,590 L940,740 M940,590 h120 v150 h-120 Z", "#ffffff", 9) + rect(970, 430, 60, 56, "#fff3d6")
    s += rect(700, 440, 92, 300, ["#cfd8dd", "#a9b7bf"]) + path("M700,442 a46,46 0 0 1 92,0 Z", "#8b9aa3") + line("M700,520 h92 M700,600 h92 M700,680 h92", "#92a2ab", 5)
    s += tree(470, 760, 1.15)
    s += "".join(rect(x, 760, 16, 80, "#ffffff") for x in range(20, 700, 74)) + rect(0, 778, 700, 12, "#ffffff") + rect(0, 808, 700, 12, "#ffffff")
    return s


def reef():
    s = sky("#2aa7d6", "#1a7fb8", "#0f5488")
    s += "".join(poly([(x, -10), (x + 90, -10), (x + 330, 1000), (x + 60, 1000)], "#ffffff", 'opacity=".08"') for x in (150, 480, 720, 1050, 1330))
    s += hills(700, 60, "#15689c", 4, 260) + hills(860, 24, ["#ecd9a0", "#cfb377"], 6, 300)

    def branch(x, y, n, a, length, color, w):
        ex, ey = x + math.cos(a) * length, y + math.sin(a) * length
        out = line(f"M{x:.0f},{y:.0f} L{ex:.0f},{ey:.0f}", color, w)
        if n:
            out += branch(ex, ey, n - 1, a - .45, length * .76, color, w * .8) + branch(ex, ey, n - 1, a + .4, length * .74, color, w * .8)
        return out
    s += branch(480, 890, 3, -1.6, 130, "#ff6f61", 34) + branch(1120, 900, 3, -1.5, 110, "#ff9ecb", 30) + branch(210, 900, 3, -1.55, 100, "#ffb347", 26) + branch(1430, 900, 3, -1.6, 120, "#b07bea", 30)
    s += oval(780, 880, 150, 105, "#f7b733") + "".join(line(f"M{780 + dx},{880 + dy} q14,-10 28,0", "#d98f1f", 7) for dx, dy in ((-100, -20), (-50, -60), (10, -70), (60, -30), (-20, -10), (-70, 20), (40, 14)))
    for x, c in ((640, "#2fa36b"), (940, "#3cb878"), (1290, "#2fa36b"), (340, "#3cb878")):
        s += line(f"M{x},910 q-40,-70 0,-140 q40,-70 0,-140 q-20,-40 6,-80", c, 20)
    r = random.Random(3)
    s += "".join(oval(r.uniform(350, 1250), r.uniform(80, 560), k, k, "#ffffff", 'opacity=".45"') for k in [r.uniform(6, 17) for _ in range(20)])
    return s


def pond():
    s = sky("#bfe6cf", "#e4f4dc") + hills(300, 34, "#8cc690", 3, 240) + hills(380, 24, "#5ea56d", 5, 200)
    s += "".join(tree(x, 420, k, "#3f8a55", "#5aa669") for x, k in ((120, .9), (360, .8), (640, .7), (1000, .85), (1290, .8), (1500, 1)))
    s += rect(0, 410, W, 590, ["#7fd0c4", "#3a9c9f", "#24777f"]) + ripples(440, 960, 26, "#d9fbf0", 8, .35)

    def pad(x, y, k):
        return (oval(x, y + 9 * k, 118 * k, 44 * k, "#1a5a55", 'opacity=".5"') + oval(x, y, 118 * k, 44 * k, "#5fb25a") + oval(x - 8 * k, y - 5 * k, 96 * k, 33 * k, "#7cc96e")
                + poly([(x, y), (x + 108 * k, y - 26 * k), (x + 125 * k, y + 4 * k)], "#3a9c9f"))

    def lily(x, y, k):
        out = ""
        for a, c in ((-62, "#f48fb1"), (62, "#f48fb1"), (-34, "#f8b3cb"), (34, "#f8b3cb"), (0, "#fde0ea")):
            out += oval(x, y - 42 * k, 21 * k, 48 * k, c, f'transform="rotate({a} {x} {y})"')
        return out + oval(x, y - 10 * k, 20 * k, 11 * k, "#ffd54f")
    for x, y, k in ((520, 570, .8), (1010, 540, .75), (770, 690, 1.15), (1200, 740, 1.15), (400, 800, 1.4), (930, 890, 1.6), (180, 620, 1), (1440, 600, 1), (90, 920, 1.3), (1480, 900, 1.3)):
        s += pad(x, y, k)
    s += lily(770, 680, 1.5) + lily(400, 790, 1.7) + lily(1010, 535, 1) + lily(1480, 890, 1.6)
    for x in (1290, 1330, 1375, 230, 270):
        s += line(f"M{x},720 q8,-160 0,-290", "#3f7f48", 9) + rect(x - 14, 380, 28, 86, "#7a4b2c", 'rx="14"')
    return s


def savanna():
    s = sky("#f2743f", "#f9a452", "#ffd98c") + sun(720, 470, 150, "#fff0b8", "#ffd36b")
    s += hills(600, 16, "#b8763a", 3, 280) + hills(660, 22, ["#e3a94a", "#c98a34"], 7, 330)

    def acacia(x, y, k):
        out = shadow(x, y, 120 * k) + line(f"M{x},{y} C{x - 6 * k},{y - 130 * k} {x + 10 * k},{y - 180 * k} {x - 70 * k},{y - 290 * k} M{x},{y - 130 * k} C{x + 20 * k},{y - 200 * k} {x + 60 * k},{y - 230 * k} {x + 95 * k},{y - 290 * k}", "#5b3a29", 24 * k)
        for a, b, w, h in ((-80, -310, 170, 40), (90, -318, 160, 38), (0, -350, 190, 44)):
            out += oval(x + a * k, y + b * k, w * k, h * k, "#55702f") + oval(x + a * k, y + (b - 12) * k, w * .8 * k, h * .55 * k, "#7a9440")
        return out
    s += acacia(1060, 770, 1.35) + acacia(420, 700, .75) + acacia(120, 690, .5) + acacia(1480, 690, .6)
    s += path("M-20,860 C300,800 900,900 1640,830 V1000 H-20 Z", ["#d99a3e", "#b87a2c"]) + grass(780, 1000, 90, "#8f5f22", 4, 40) + birds(560, 260, 1.1, "#7a3a22")
    return s


def outback():
    s = sky("#3f9bd8", "#8cc8ea", "#fbe3c4") + cloud(1060, 150, .8) + cloud(430, 220, .55)
    s += rect(0, 600, W, 400, ["#d9743c", "#b9502a"])
    s += path("M300,620 C330,480 370,400 470,385 C620,350 700,368 830,360 C980,345 1080,380 1150,420 C1220,470 1250,540 1280,620 Z", ["#e2653a", "#a83d24"])
    s += "".join(line(f"M{x},{y} C{x + d},{y + 90} {x - d},{y + 150} {x + d},{620}", "#8c2f1d", w, 'opacity=".55"') for x, y, d, w in ((440, 410, 12, 9), (560, 385, -14, 12), (690, 380, 12, 9), (820, 376, -12, 13), (960, 376, 14, 9), (1070, 405, -12, 11), (1170, 465, 10, 9)))
    s += path("M-20,690 C400,660 900,700 1640,670 V1000 H-20 Z", ["#dd6d38", "#b34a26"]) + path("M700,1000 C720,880 800,800 790,690 L815,690 C850,800 890,880 960,1000 Z", "#f0a068", 'opacity=".8"')
    r = random.Random(5)
    for _ in range(46):
        x, y = r.uniform(0, W), r.uniform(700, 980)
        if abs(x - 820) < 150:
            continue
        k = .5 + (y - 700) / 280
        s += oval(x, y + 6 * k, 46 * k, 10 * k, "#7a2c17", 'opacity=".4"') + "".join(oval(x + a * k, y - b * k, 24 * k, 20 * k, c) for a, b, c in ((-20, 6, "#8a9a4c"), (20, 6, "#8a9a4c"), (0, 18, "#a9b765")))
    return s


def gum_forest():
    s = sky("#c9e7ea", "#eef5dc") + hills(420, 40, "#a9cbb9", 3, 240) + hills(520, 40, "#8fb79c", 6, 260)
    s += "".join(gum(x, 690, .8, "#8db396", "#a9c9a9") for x in (180, 560, 830, 1190, 1450))
    s += hills(690, 18, ["#c8c27c", "#a9a75f"], 8, 300) + gum(420, 850, 1.55) + gum(1130, 870, 1.65) + gum(60, 860, 1.5) + gum(1560, 880, 1.5)
    s += grass(760, 990, 90, "#7f8a45", 5, 34) + "".join(flower(x, y, .8, "#f2c230", "#d99a1e", "#7f8a45") for x, y in ((700, 900), (770, 960), (860, 910), (610, 960), (980, 965)))
    return s


def jungle():
    s = sky("#a8e0b0", "#5cb27c", "#2f7d58")
    r = random.Random(12)
    for y, c, k in ((330, "#4aa36f", 1), (460, "#36895a", 1.2), (600, "#266f49", 1.4)):
        s += "".join(oval(x + r.uniform(-30, 30), y + r.uniform(-50, 40), 120 * k, 100 * k, c) for x in range(-50, 1700, 130)) + rect(0, y, W, H - y, c)
    s += line("M330,1000 C350,600 300,400 340,-20", "#4f3726", 74) + line("M1290,1000 C1260,650 1310,350 1270,-20", "#4f3726", 84)
    s += line("M335,60 C520,300 700,330 800,240 C940,120 1130,190 1275,40", "#6d8f3a", 13) + line("M340,200 C480,420 560,430 640,380", "#6d8f3a", 10)
    s += "".join(path(f"M{x},{y} q-24,28 0,62 q24,-34 0,-62 Z", "#8fc04d") for x, y in ((470, 235), (590, 300), (720, 288), (860, 200), (990, 158), (1140, 128), (470, 368), (560, 410)))

    def leaf(x, y, a, k, c, v):
        return f'<g transform="translate({x} {y}) rotate({a}) scale({k})">' + path("M0,0 C-90,-90 -80,-240 0,-330 C80,-240 90,-90 0,0 Z", c) + line("M0,0 V-300 M0,-70 l-44,-40 M0,-70 l44,-40 M0,-140 l-52,-44 M0,-140 l52,-44 M0,-210 l-38,-36 M0,-210 l38,-36", v, 6) + "</g>"
    for x, spread in ((120, 1), (520, 1.05), (820, .8), (1100, 1.1), (1500, 1)):
        for a, c in ((-68, "#2f9a55"), (66, "#2f9a55"), (-34, "#3fb566"), (33, "#3fb566"), (0, "#57c878")):
            s += leaf(x, 1030, a, spread, c, "#24804a")
    s += "".join(flower(x, y, 1.5, "#ff5d5d", "#ffd54f", "#24804a") for x, y in ((690, 960), (970, 930)))
    return s


def mountains():
    s = sky("#5ea9e4", "#a8d5f3", "#e6f4fa") + cloud(1130, 200, .9) + cloud(420, 160, .7)
    s += peak(180, 330, 700, 420, "#8aa5c4", "#6f8bad", "#ffffff") + peak(1420, 300, 760, 450, "#8aa5c4", "#6f8bad", "#ffffff")
    s += peak(560, 260, 720, 500, "#7d97b8", "#5f7a9d", "#ffffff", .34) + peak(970, 170, 860, 600, "#6d88ab", "#4e698d", "#ffffff", .36)
    s += hills(700, 30, ["#78b26a", "#5b9853"], 3, 280)
    s += "".join(pine(x, y, k) for x, y, k in ((370, 780, .9), (460, 810, 1.1), (1220, 800, 1), (1130, 780, .8), (90, 800, 1.1), (200, 830, 1.2), (1400, 820, 1.2), (1530, 800, 1)))
    return s + hills(870, 16, ["#6fae5d", "#4f8d47"], 6, 320) + "".join(flower(x, y, .8, "#ffffff") for x, y in ((560, 960), (640, 930), (800, 965), (930, 935), (1060, 970), (720, 985)))


def meadow():
    s = sky("#78c9f2", "#c2e8f8", "#f3fbef") + sun(480, 200, 66) + cloud(1000, 190, 1.1) + hills(520, 40, ["#a8d977", "#8cc75f"], 3, 340) + hills(620, 30, ["#8fce62", "#6db548"], 9, 300) + tree(1130, 640, .9)
    r = random.Random(21)
    spots = sorted((r.uniform(700, 1010), r.uniform(0, W)) for _ in range(120))
    for y, x in spots:
        k = .5 + (y - 700) / 210
        s += flower(x, y, k, r.choice(["#ff6b81", "#ffffff", "#b388eb", "#ffb02e", "#ff8fab"]), "#ffd54f" if r.random() > .3 else "#ff9f1c")
    return s


def cave():
    s = sky("#8fd3f0", "#dff3ec") + hills(560, 30, "#6fae7a", 3, 260) + rect(0, 0, W, H, "#4a3f55", 'opacity="0"')
    s += '<path fill-rule="evenodd" fill="#4b3f58" d="M0,0 H1600 V1000 H0 Z M470,800 C430,600 470,380 620,270 C760,180 960,190 1070,310 C1180,430 1190,640 1130,800 Z"/>'
    s += '<path fill-rule="evenodd" fill="#64567a" d="M470,800 C430,600 470,380 620,270 C760,180 960,190 1070,310 C1180,430 1190,640 1130,800 L1210,800 C1290,600 1260,360 1120,230 C960,100 720,90 560,210 C400,340 350,600 390,800 Z"/>'
    s += rect(0, 790, W, 210, ["#5b4d6c", "#382f45"]) + oval(800, 870, 300, 46, "#6fb9cf") + oval(800, 866, 230, 28, "#a5dcea")
    for x, l in ((330, 260), (410, 170), (560, 200), (690, 130), (850, 160), (1000, 140), (1130, 220), (1240, 180), (1330, 280), (120, 240), (210, 180), (1470, 230)):
        s += poly([(x - 38, -5), (x + 38, -5), (x + 4, l)], "#3b3148") + poly([(x - 38, -5), (x - 12, -5), (x + 2, l)], "#75668c")
    for x, l in ((340, 200), (430, 120), (1190, 150), (1300, 240), (140, 190), (1460, 170)):
        s += poly([(x - 48, 860), (x + 48, 860), (x, 860 - l)], "#3b3148") + poly([(x - 48, 860), (x - 14, 860), (x, 860 - l)], "#75668c")
    return s


def river():
    s = sky("#82c8ee", "#d3edf6") + cloud(640, 150, .9) + hills(380, 50, "#8dbf9b", 3, 260) + hills(470, 40, "#67a878", 5, 280) + hills(540, 20, ["#7dbd62", "#5da04a"], 7, 300)
    s += path("M800,520 C760,580 1010,600 960,680 C900,780 560,760 520,1000 H1240 C1230,850 1130,790 1090,690 C1060,600 850,590 860,520 Z", ["#8fd6ee", "#3d9fd0"])
    s += line("M900,640 q50,10 70,40 M700,850 q50,-30 130,-34 M860,930 q70,-24 150,-10 M980,740 q50,4 80,30", "#e6f8ff", 9)
    s += "".join(pine(x, y, k) for x, y, k in ((390, 640, .85), (490, 660, 1), (1180, 650, .9), (1290, 700, 1.2), (330, 760, 1.4), (90, 700, 1.1), (210, 730, 1.3), (1430, 720, 1.2), (1550, 700, 1.1)))
    for x, y, k in ((720, 900, 1), (1060, 860, .8), (900, 800, .6)):
        s += oval(x, y + 12 * k, 82 * k, 26 * k, "#2f86b5") + oval(x, y - 6 * k, 74 * k, 40 * k, "#8d98a3") + oval(x - 16 * k, y - 20 * k, 42 * k, 18 * k, "#b4bec7")
    return s


def lighthouse():
    s = sky("#f58d6e", "#fbb98a", "#fde6c0") + sun(450, 500, 66) + cloud(560, 210, .8, "#ffe9dc") + rect(0, 560, W, 440, ["#3b7fa6", "#1f5377"]) + ripples(580, 960, 30, "#ffd9b8", 5, .5)
    s += path("M760,760 C800,640 900,610 1040,620 C1250,600 1450,620 1640,600 V1000 H700 C690,900 720,840 760,760 Z", ["#7a8f63", "#4f5a4a"]) + path("M700,1000 C690,900 720,840 760,760 C800,800 790,860 850,900 C900,940 900,980 920,1000 Z", "#3d4540")
    s += path("M940,640 L970,270 H1070 L1100,640 Z", "#fdf7ee") + path("M947,560 L954,470 H1086 L1093,560 Z", "#e2493d") + path("M961,390 L968,300 H1072 L1079,390 Z", "#e2493d") + path("M1040,270 H1070 L1100,640 H1050 Z", "#000000", 'opacity=".12"')
    s += rect(950, 256, 140, 16, "#3a3f4a") + rect(980, 180, 80, 78, "#ffe58a") + line("M1020,180 v78 M980,180 v78 M1060,180 v78", "#3a3f4a", 7) + path("M966,184 L1020,120 L1074,184 Z", "#b8332a")
    s += poly([(980, 195), (980, 245), (200, 330), (200, 60)], "#fff3b8", 'opacity=".35"') + rect(1000, 590, 40, 52, "#6b4630")
    s += rect(1130, 570, 130, 72, "#fdf7ee") + poly([(1115, 575), (1195, 515), (1275, 575)], "#b8332a") + rect(1175, 595, 32, 32, "#6fa9c4")
    return s


def volcano():
    s = sky("#3a2b57", "#a5446a", "#f58a55") + stars(40, 300, 6)
    for x, y, k in ((800, 210, 1.5), (880, 130, 1.8), (1010, 70, 2.1), (720, 260, 1)):
        s += cloud(x, y, k, "#5b4668", .9)
    s += path("M250,780 C480,700 600,480 690,330 H910 C1000,480 1120,700 1350,780 Z", ["#6b4256", "#3b2a3c"]) + path("M690,330 C740,360 860,360 910,330 C880,300 720,300 690,330 Z", "#ff9b3d")
    s += path("M760,345 C740,470 800,520 770,640 C750,720 700,740 690,790 H800 C800,720 840,640 830,540 C822,470 860,420 850,345 Z", ["#ffd23f", "#ff6b2c", "#e23b22"]) + path("M880,345 C900,440 950,480 960,580 C970,660 1040,700 1060,790 H990 C980,720 920,660 915,580 C905,490 860,430 862,345 Z", ["#ffc23f", "#f2502a"])
    s += "".join(oval(x, y, k, k, "#ffd23f") for x, y, k in ((690, 230, 10), (740, 180, 8), (900, 240, 11), (830, 220, 8), (960, 260, 8), (650, 280, 7)))
    s += path("M-20,790 C400,750 1200,750 1640,790 V1000 H-20 Z", ["#2f6a55", "#1c463c"]) + "".join(palm(x, 930, k, l, "#1f5a45", "#2f7a58") for x, k, l in ((390, .85, 60), (1210, .95, -60), (100, .9, 50), (1500, .9, -50)))
    return s


def aurora():
    s = sky("#0b1440", "#173a6b", "#2c6a83") + stars(110, 560, 9)
    for y, c, o in ((210, "#5dffb0", .5), (290, "#63e6ff", .38), (150, "#b98cff", .4)):
        for k in range(7):
            s += line(f"M-20,{y + k * 17} C300,{y - 150 + k * 17} 520,{y + 170 + k * 17} 820,{y + k * 17} C1080,{y - 150 + k * 17} 1300,{y + 130 + k * 17} 1640,{y - 60 + k * 17}", c, 34, f'opacity="{o * (1 - k / 7) * .62:.2f}"')
    s += peak(420, 470, 700, 300, "#3b5c86", "#2b4870", "#dcecff", .4) + peak(1090, 430, 860, 340, "#3b5c86", "#2b4870", "#dcecff", .4)
    s += hills(740, 22, ["#dcecff", "#a9c6e6"], 4, 300) + "".join(pine(x, y, k, "#1f4a55", "#2b6069", "#e8f3ff") for x, y, k in ((420, 830, 1), (520, 860, 1.25), (1230, 850, 1.2), (80, 850, 1.2), (1450, 840, 1.1)))
    s += rect(820, 740, 190, 110, "#6b4531") + poly([(795, 745), (915, 660), (1035, 745)], "#f3f9ff") + rect(850, 775, 44, 40, "#ffd76a") + rect(930, 770, 46, 80, "#4a2e20") + rect(960, 660, 26, 50, "#574b52")
    return s


def waterfall():
    s = sky("#8fd4f0", "#dff4ee") + hills(230, 30, "#7fbf8c", 3, 220)
    s += path("M-20,260 C200,230 400,270 600,250 V760 H-20 Z", ["#8a7f78", "#5f5753"]) + path("M1000,250 C1200,270 1400,230 1640,260 V760 H1000 Z", ["#8a7f78", "#5f5753"]) + rect(590, 262, 420, 500, "#4a4a50")
    s += rect(610, 250, 380, 540, ["#ffffff", "#bfe8f7"]) + "".join(line(f"M{x},262 V760", "#7cc8e6", w, 'opacity=".7"') for x, w in ((660, 10), (720, 16), (790, 9), (850, 18), (920, 10), (960, 12)))
    r = random.Random(8)
    s += "".join(line(f"M{x:.0f},{y:.0f} l{r.uniform(-20, 20):.0f},{r.uniform(50, 100):.0f}", "#4b4441", 9, 'opacity=".6"') for x, y in [(r.choice([r.uniform(20, 570), r.uniform(1030, 1580)]), r.uniform(300, 640)) for _ in range(30)])
    s += "".join(oval(x, 252 + (x * 7 % 23), 78, 44, "#4f9f5b") for x in list(range(-20, 600, 90)) + list(range(1020, 1640, 90)))
    s += rect(0, 745, W, 255, ["#5fc0de", "#2c86b2"]) + "".join(oval(x, 770, 74, 38, "#ffffff", 'opacity=".9"') for x in range(620, 1000, 60)) + ripples(810, 980, 22, "#e6f8ff", 6)
    s += "".join(oval(x, y, 90 * k, 60 * k, c) for x, y, k, c in ((390, 850, 1.2, "#3f8f55"), (300, 890, 1.5, "#4fa564"), (1230, 860, 1.3, "#3f8f55"), (1320, 900, 1.6, "#4fa564"), (100, 900, 1.8, "#3f8f55"), (1520, 910, 1.8, "#3f8f55")))
    return s


def city():
    s = sky("#141a45", "#3a2f6e", "#8a4f86") + stars(70, 420, 4) + oval(1080, 190, 62, 62, "#fff6d5") + oval(1056, 176, 52, 52, "#1f2150")
    r = random.Random(14)
    for base, c, lo, hi, w in ((720, "#352f68", 200, 380, 110), (760, "#1d1d47", 160, 480, 140)):
        x = -20
        while x < W:
            ww, h = w * r.uniform(.75, 1.15), r.uniform(lo, hi)
            s += rect(x, base - h, ww, h, c)
            if c == "#1d1d47":
                for yy in range(int(base - h + 22), base - 20, 40):
                    for xx in range(int(x + 16), int(x + ww - 24), 32):
                        if r.random() < .62:
                            s += rect(xx, yy, 16, 22, r.choice(["#ffd76a", "#ffe9a8", "#ffb45c"]))
            x += ww + r.uniform(4, 16)
    s += rect(690, 170, 150, 590, "#262560") + poly([(690, 172), (765, 60), (840, 172)], "#262560") + line("M765,70 V10", "#8f8cd0", 7) + "".join(rect(xx, yy, 18, 24, "#ffe07a") for yy in range(200, 740, 42) for xx in (710, 742, 774, 806))
    s += rect(0, 755, W, 245, ["#2b2a66", "#14163c"]) + "".join(line(f"M{r.uniform(0, W):.0f},{r.uniform(780, 980):.0f} h{r.uniform(30, 120):.0f}", r.choice(["#ffd76a", "#ff9f6b", "#a78bfa"]), 7, 'opacity=".6"') for _ in range(60))
    return s


def vineyard():
    s = sky("#8ccbee", "#d9eff5", "#fdf3d8") + cloud(480, 170, .9) + hills(400, 50, "#9fb9c9", 3, 280) + hills(480, 34, "#7fae7a", 6, 300) + rect(0, 560, W, 440, ["#cfa365", "#b58546"])
    for k in range(-9, 10):
        for j in range(16):
            t = (j / 15) ** 1.8
            y, x = 575 + 430 * t, 800 + k * (52 + 190 * t)
            q = .16 + .95 * t
            if -120 < x < W + 120:
                s += oval(x, y, 62 * q, 52 * q, "#4d8a3c") + oval(x - 12 * q, y - 16 * q, 38 * q, 26 * q, "#76b352")
                if j > 9:
                    s += "".join(oval(x + a * q, y + b * q, 11 * q, 11 * q, "#6b3a86") for a, b in ((8, 16), (24, 16), (16, 30), (-24, 22), (-12, 32)))
    s += rect(900, 440, 190, 120, "#f6e3c0") + poly([(880, 446), (995, 370), (1110, 446)], "#c4603c") + rect(935, 480, 34, 40, "#7a5236") + rect(1010, 480, 40, 80, "#7a5236") + "".join(oval(x, 500, 18, 72, "#3e6b46") for x in (850, 1130, 1168))
    return s


def autumn():
    s = sky("#f7d9a8", "#fdf0d5") + hills(420, 40, "#d9a066", 3, 240)
    r = random.Random(4)
    leafs = [("#d9512c", "#ee7a3f"), ("#e58a26", "#f7b045"), ("#c23b2e", "#e0573f"), ("#e8b32c", "#f8d15c")]
    for y, k, n in ((560, .85, 12), (680, 1.25, 8)):
        for i in range(n):
            a, b = leafs[(i * 3 + n) % 4]
            s += tree(W / n * (i + .5) + r.uniform(-25, 25), y + r.uniform(-14, 14), k, a, b, "#5e3d2a")
    s += path("M-20,680 C400,640 1200,650 1640,680 V1000 H-20 Z", ["#d98f3f", "#b06a2b"]) + path("M560,1000 C620,860 840,800 790,668 L840,668 C930,800 960,880 1080,1000 Z", "#f3d9a4")
    for _ in range(90):
        x, y = r.uniform(0, W), r.uniform(700, 990)
        s += oval(x, y, 15, 8, r.choice(["#d9512c", "#f7b045", "#c23b2e", "#f8d15c"]), f'transform="rotate({r.uniform(0, 180):.0f} {x:.0f} {y:.0f})"')
    return s + tree(350, 930, 2.1, "#d9512c", "#f08a4a", "#5e3d2a") + tree(1270, 950, 2.2, "#e8a62c", "#f8d15c", "#5e3d2a")


def canyon():
    s = sky("#4fb0e6", "#b5e0f2", "#fdebd0") + cloud(800, 150, .9)
    bands = ["#e58b52", "#d06d3c", "#eda263", "#bd5631", "#dc7f48", "#a94a2b"]
    for side in (0, 1):
        for i, c in enumerate(bands):
            top, edge = 260 + i * 105, 640 - i * 58
            xs = [(-20, top), (edge - 80, top - 12), (edge, top + 14), (edge - 26, top + 60), (edge + 14, top + 118), (-20, top + 130)]
            s += poly([(x, y) if side == 0 else (W - x, y + 26) for x, y in xs], c)
    s += path("M-20,1000 V880 C200,850 300,840 420,820 C640,800 960,800 1180,820 C1300,840 1400,850 1640,880 V1000 Z", ["#d98a4e", "#b96437"])
    s += path("M770,650 C740,720 900,760 860,830 C820,900 640,920 620,1000 H1010 C1010,930 1010,880 980,820 C950,760 810,720 830,650 Z", ["#7fd3cf", "#2f9aa5"])
    s += poly([(700, 812), (690, 540), (740, 500), (800, 520), (850, 505), (890, 560), (880, 812)], ["#e08a52", "#b9583a"]) + "".join(line(f"M694,{y} H884", "#a94a2b", 9, 'opacity=".6"') for y in (590, 660, 730))
    s += path("M770,812 C760,850 900,840 870,900 C840,950 650,940 640,1000 H1000 C1010,940 1010,880 960,812 Z", ["#7fd3cf", "#2f9aa5"])
    return s


def blossom():
    s = sky("#bfe3f5", "#fbe6ee") + peak(800, 250, 1100, 400, "#8fa9cf", "#7a95be", "#ffffff", .38) + hills(620, 20, ["#a7d08a", "#86b96c"], 5, 300)
    s += rect(0, 700, W, 300, ["#8fd0e0", "#5aa9c6"]) + ripples(720, 980, 20, "#ffffff", 9, .5)
    s += path("M420,760 C600,600 1000,600 1180,760 H1120 C980,650 620,650 480,760 Z", "#c8372d") + line("M430,720 C610,560 990,560 1170,720", "#e25548", 14) + "".join(line(f"M{x},{y} v-52", "#e25548", 12) for x, y in ((520, 700), (620, 658), (720, 636), (800, 632), (880, 636), (980, 658), (1080, 700)))

    def cherry(x, y, k, flip):
        out = line(f"M{x},{y} C{x + 10 * flip},{y - 180 * k} {x - 20 * flip},{y - 280 * k} {x + 90 * flip * k},{y - 420 * k} M{x},{y - 230 * k} C{x + 60 * flip},{y - 300 * k} {x + 150 * flip * k},{y - 320 * k} {x + 250 * flip * k},{y - 330 * k}", "#5b3b36", 38 * k)
        for a, b, w in ((-70, -430, 120), (60, -500, 140), (190, -430, 120), (290, -350, 95), (0, -390, 100), (130, -370, 90)):
            out += oval(x + a * flip * k, y + b * k, w * k, w * .72 * k, "#f7a8c4") + oval(x + (a - 22) * flip * k, y + (b - 24) * k, w * .62 * k, w * .4 * k, "#fdd0de")
        return out
    s += path("M-20,860 C200,800 380,830 470,1000 H-20 Z", "#7fb563") + path("M1640,850 C1400,810 1220,840 1130,1000 H1640 Z", "#7fb563") + cherry(290, 900, 1.15, 1) + cherry(1340, 910, 1.05, -1)
    r = random.Random(2)
    return s + "".join(oval(r.uniform(200, 1400), r.uniform(420, 980), 10, 6, "#fbc0d3") for _ in range(50))


def island():
    s = sky("#36b3e6", "#9fe0f2", "#e8fbf6") + sun(470, 190, 60) + cloud(1050, 180, .9) + rect(0, 520, W, 480, ["#1787bd", "#22b3c4", "#6fe0d3"]) + ripples(540, 960, 34, "#ffffff", 13, .55)
    s += oval(800, 800, 480, 112, "#a8f0e2", 'opacity=".8"') + oval(800, 780, 380, 82, ["#fdeab5", "#eec981"]) + oval(810, 742, 220, 48, "#6fbf62")
    return s + palm(760, 760, 1.35, -110) + palm(850, 765, 1.55, 100) + oval(640, 800, 32, 20, "#d9483b") + birds(1060, 340, 1, "#2d5a72")


def night_lake():
    s = sky("#101b4d", "#29407f", "#5d6fae") + stars(90, 480, 15) + oval(800, 230, 95, 95, "#fff6d5") + oval(800, 230, 150, 150, "#fff6d5", 'opacity=".14"') + oval(770, 210, 18, 18, "#e8dcb0") + oval(830, 260, 24, 24, "#e8dcb0")
    s += peak(380, 420, 720, 230, "#2d3f74", "#223260") + peak(1180, 390, 800, 260, "#2d3f74", "#223260") + rect(0, 640, W, 360, ["#3f5796", "#18265a"])
    s += "".join(line(f"M{800 - w},{y} h{2 * w}", "#fff6d5", 10, 'opacity=".7"') for y, w in ((670, 50), (705, 76), (742, 58), (785, 96), (830, 66), (880, 110)))
    s += "".join(pine(x, y, k, "#13224f", "#1c2e63") for x, y, k in ((330, 720, 1.3), (430, 690, 1), (1210, 700, 1.1), (1310, 740, 1.4), (60, 720, 1.4), (180, 740, 1.6), (1450, 730, 1.5), (1560, 720, 1.3)))
    return s + path("M600,880 C680,930 900,930 980,880 L940,950 H640 Z", "#7a4a35") + line("M700,870 L560,960", "#c99a6b", 10)


def snow_village():
    s = sky("#b9cdea", "#e9e3f2", "#fdeee6") + peak(420, 260, 900, 440, "#a7b9d8", "#8ea3c8", "#ffffff", .5) + peak(1190, 300, 900, 400, "#a7b9d8", "#8ea3c8", "#ffffff", .5) + hills(640, 24, ["#ffffff", "#dfe8f5"], 4, 280)
    for x, y, k, c in ((470, 760, 1, "#d9583f"), (760, 720, .85, "#e0a33c"), (1090, 770, 1.05, "#4f86b8")):
        s += rect(x - 95 * k, y - 130 * k, 190 * k, 130 * k, c) + poly([(x - 125 * k, y - 120 * k), (x, y - 235 * k), (x + 125 * k, y - 120 * k)], "#ffffff") + poly([(x - 95 * k, y - 122 * k), (x, y - 206 * k), (x + 95 * k, y - 122 * k)], c)
        s += rect(x - 66 * k, y - 95 * k, 42 * k, 44 * k, "#ffe08a") + rect(x + 26 * k, y - 95 * k, 42 * k, 44 * k, "#ffe08a") + rect(x - 18 * k, y - 66 * k, 36 * k, 66 * k, "#6b4531")
    s += hills(790, 18, ["#ffffff", "#e3ecf8"], 9, 260) + "".join(pine(x, y, k, "#3f7a68", "#55937f", "#ffffff") for x, y, k in ((350, 870, 1.2), (930, 850, .9), (1260, 880, 1.3), (90, 860, 1.4), (1480, 870, 1.4)))
    r = random.Random(3)
    return s + "".join(oval(r.uniform(0, W), r.uniform(0, 960), k, k, "#ffffff", 'opacity=".9"') for k in [r.uniform(4, 9) for _ in range(110)])


def tulip_field():
    s = sky("#7cc4ee", "#cfeaf6", "#f6faf0") + cloud(500, 180, .9) + cloud(1140, 240, .7) + hills(560, 12, "#7fb56a", 3, 300)
    rows = ["#e8443a", "#ffcb2e", "#f27aa6", "#8c5bc4", "#ff8a3c", "#e8443a", "#ffcb2e"]
    y = 575.0
    for i, c in enumerate(rows):
        h = 26 + i * 13
        s += rect(0, y, W, h + 2, c) + "".join(oval(x, y, h * .42, h * .34, c) for x in range(-10, W + 20, int(h * .8))) + rect(0, y + h * .74, W, h * .3, "#3f8a45")
        y += h
    s += path("M850,590 L885,300 H985 L1020,590 Z", ["#fdf3e1", "#e0c9a6"]) + path("M878,305 C890,250 980,250 992,305 Z", "#7a4a35") + rect(912, 510, 46, 82, "#7a4a35") + rect(915, 380, 40, 46, "#7fb0c9")
    for a in (28, 118, 208, 298):
        s += f'<g transform="translate(935 300) rotate({a})">' + line("M0,0 H240", "#6b4531", 12) + rect(56, 4, 184, 48, "#ffffff", 'stroke="#6b4531" stroke-width="6"') + line("M102,4 v48 M148,4 v48 M194,4 v48 M56,28 h184", "#6b4531", 4) + "</g>"
    return s + oval(935, 300, 18, 18, "#3a2a22")


SCENES = {f.__name__: f for f in (
    desert, ice, beach, farm, reef, pond, savanna, outback, gum_forest, jungle, mountains, meadow, cave, river,
    lighthouse, volcano, aurora, waterfall, city, vineyard, autumn, canyon, blossom, island, night_lake, snow_village, tulip_field)}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, make in SCENES.items():
        (out / f"{name}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">{make()}</svg>')
    print(len(SCENES), "scenes")
