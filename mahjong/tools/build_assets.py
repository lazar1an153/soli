#!/usr/bin/env python3
"""Rebuilds assets/tiles from the open-source originals. Only needed if you
want to change the art; the results are committed.

  build_assets.py mesh  <mahjong-model-dir with scene.gltf>   -> tile.obj
  build_assets.py maps  <atlas.png>                          -> normal map
  build_assets.py wrong <out.wav>                            -> wrong-move sound
  build_assets.py effects <out folder>                       -> the other effects

Sources and licences are listed in ../CREDITS.md. The face atlases come from
build_faces.js.
"""
import json, struct, sys
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "assets" / "tiles"


def mesh(src):
    src = Path(src)
    g = json.loads((src / "scene.gltf").read_text())
    blob = (src / g["buffers"][0]["uri"]).read_bytes()

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        fmt = {5126: "f", 5125: "I", 5123: "H"}[a["componentType"]]
        size = n * struct.calcsize(fmt)
        stride = v.get("byteStride", size)
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return [struct.unpack_from("<%d%s" % (n, fmt), blob, off + k * stride)
                for k in range(a["count"])]

    # The model is a whole set; every tile is the same three meshes: bone
    # body, backing, and an inset face panel. One tile is enough.
    out = ["# Based on 'Mahjong' by tsutomu.saito, CC BY 4.0. See CREDITS.md.",
           "o tile"]
    base = 1
    for mi, name in ((0, "body"), (1, "back"), (2, "face")):
        p = g["meshes"][mi]["primitives"][0]
        pos = read(p["attributes"]["POSITION"])
        nor = read(p["attributes"]["NORMAL"])
        idx = [i[0] for i in read(p["indices"])]
        # Model space has the face pointing up +z. Godot: face up is +y and the
        # top of the picture points to -z. One tile becomes 1 x 0.8 x 1.3.
        for x, y, z in pos:
            out.append("v %.5f %.5f %.5f" % (x * .5, (z + .619) * .5, -y * .5))
        for x, y, z in pos:
            out.append("vt %.5f %.5f" % ((x + .962) / 1.924, (y + 1.262) / 2.524))
        for x, y, z in nor:
            out.append("vn %.4f %.4f %.4f" % (x, z, -y))
        out.append("usemtl " + name)
        for k in range(0, len(idx), 3):
            out.append("f " + " ".join("%d/%d/%d" % ((i + base,) * 3) for i in idx[k:k + 3]))
        base += len(pos)
    (OUT / "tile.obj").write_text("\n".join(out) + "\n")


def maps(atlas):
    """Turns the painted areas into shallow engraving, like a real tile."""
    import numpy as np
    from PIL import Image, ImageFilter
    im = Image.open(atlas).convert("RGB")
    a = np.asarray(im).astype("int16")
    ink = np.abs(a - a[2, 2]).max(axis=2) > 40
    depth = Image.fromarray((ink * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(2))
    h = np.asarray(depth).astype("float32") / 255
    dy, dx = np.gradient(-h)
    s = 3.0
    n = np.dstack([-dx * s, dy * s, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * .5 + .5) * 255).astype("uint8")).save(Path(atlas).with_name(Path(atlas).stem + "_normal.png"))


def wrong(out):
    """Two falling knocks on hollow wood: clearly a "no", but not a buzzer."""
    import wave
    import numpy as np
    rate = 44100
    t = np.arange(int(rate * .42)) / rate
    mix = np.zeros_like(t)
    noise = np.random.default_rng(3).normal(size=t.size)
    for start, hz, vol in ((0.0, 311, .8), (.115, 220, 1.0)):
        u = np.clip(t - start, 0, None)
        on = t >= start
        bend = hz * (1 + .12 * np.exp(-u * 60))          # a tap starts slightly sharp
        phase = 2 * np.pi * np.cumsum(bend * on) / rate
        knock = (np.sin(phase) * np.exp(-u * 17) + .45 * np.sin(phase * 2.74) * np.exp(-u * 42)
                 + .35 * np.sin(phase * .5) * np.exp(-u * 13) + .22 * noise * np.exp(-u * 420))
        mix += vol * knock * on * np.minimum(u * 1500, 1)
    mix *= np.minimum((t[-1] - t) * 60, 1) * .6 / np.abs(mix).max()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes((mix * 32767).astype("<i2").tobytes())


def effects(folder):
    """Chime, callout sparkle, blast, fanfare and the losing phrase."""
    import wave
    import numpy as np
    rate = 44100
    rng = np.random.default_rng(5)

    def bell(hz, length, decay, bright=1.0):
        t = np.arange(int(rate * length)) / rate
        out = sum(v * np.sin(2 * np.pi * hz * m * t) * np.exp(-t * decay * d)
                  for m, v, d in ((1, 1, 1), (2.0, .35 * bright, 1.8), (3.93, .3 * bright, 3.2), (9.2, .1 * bright, 7)))
        return out * np.minimum(t * 900, 1)

    def mix(length, parts):
        out = np.zeros(int(rate * length))
        for start, sig, vol in parts:
            i = int(start * rate)
            sig = sig[:max(0, out.size - i)]
            out[i:i + sig.size] += sig * vol
        tail = int(rate * .04)
        out[-tail:] *= np.linspace(1, 0, tail)
        return out

    def noise(length, low, high, decay):
        n = int(rate * length)
        spec = np.fft.rfft(rng.normal(size=n))
        f = np.fft.rfftfreq(n, 1 / rate)
        spec *= np.exp(-(f / high) ** 2) * (1 - np.exp(-(f / low) ** 2))
        x = np.fft.irfft(spec, n)
        t = np.arange(n) / rate
        return x / np.abs(x).max() * np.exp(-t * decay)

    def note(n):
        return 440 * 2 ** ((n - 69) / 12)

    t = np.arange(int(rate * .9)) / rate
    boom = np.sin(2 * np.pi * np.cumsum(46 + 130 * np.exp(-t * 17)) / rate) * np.exp(-t * 6)
    sounds = {
        # The game raises the chime's pitch as a combo grows.
        "chime": mix(.6, [(0, bell(note(72), .6, 9), 1), (.03, bell(note(79), .5, 11), .35)]),
        "callout": mix(.75, [(i * .055, bell(note(n), .5, 9, .7), .8) for i, n in enumerate((79, 84, 88, 91))]
                       + [(0, noise(.5, 5000, 12000, 9), .12)]),
        "blast": mix(1.1, [(0, boom, 1), (0, noise(.7, 200, 3500, 9), .6)]
                     + [(.1 + i * .06, bell(note(n), .6, 7, .6), .32) for i, n in enumerate((84, 88, 91, 96, 100))]),
        "fanfare": mix(1.9, [(a, bell(note(n), 1.2, 3.6, .8), v) for a, n, v in (
            (0, 67, .8), (.13, 72, .8), (.26, 76, .8), (.39, 79, 1), (.62, 76, .7), (.75, 84, 1), (.75, 79, .6), (.75, 72, .6))]),
        "lose": mix(1.3, [(a, bell(note(n), .9, 5, .4), .9) for a, n in ((0, 67), (.2, 64), (.4, 60), (.66, 55))]),
    }
    for name, x in sounds.items():
        x = x * .62 / np.abs(x).max()
        with wave.open(str(Path(folder) / (name + ".wav")), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(rate)
            w.writeframes((x * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    {"mesh": mesh, "maps": maps, "wrong": wrong, "effects": effects}[sys.argv[1]](sys.argv[2])
