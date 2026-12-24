#!/usr/bin/env python3
"""Rebuilds assets/tiles from the open-source originals. Only needed if you
want to change the art; the results are committed.

  build_assets.py mesh  <mahjong-model-dir with scene.gltf>   -> tile.obj
  build_assets.py maps  <atlas.png>                          -> normal map
  build_assets.py wrong <out.wav>                            -> wrong-move sound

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


if __name__ == "__main__":
    {"mesh": mesh, "maps": maps, "wrong": wrong}[sys.argv[1]](sys.argv[2])
