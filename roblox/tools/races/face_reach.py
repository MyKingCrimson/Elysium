"""How far away does each face layer still change the picture? Sets RaceBodies.CFG.SeenTo.
A head is composited from the real face pictures and dyes, shrunk to the size it has on screen at each distance
(1440 lines, 70 degrees), with and without a layer; the layer counts as seen while any pixel moves more than LIMIT
(CIE76, about what an eye notices between two frames). Run: python3 tools/races/face_reach.py"""
import math
import pathlib
import re

import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
PICS = ROOT / "assets/races/faces"
LOOK = (ROOT / "src/shared/RaceLookData.lua").read_text()
HEAD, LINES, FOV, LIMIT = 1.2, 1440, 70, 6.0
DISTANCES = [30, 45, 60, 75, 90, 110, 130, 160, 200, 250, 300]


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def lin(c):
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def lab(c):
    xyz = c @ np.array([[.4124, .2126, .0193], [.3576, .7152, .1192], [.1805, .0722, .9505]]) / np.array([.9505, 1, 1.089])
    f = np.where(xyz > .008856, np.cbrt(np.maximum(xyz, 1e-9)), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


cache = {}


def picture(name):
    if name not in cache:
        p = PICS / f"{name}.png"
        cache[name] = np.asarray(Image.open(p).convert("RGBA").resize((512, 512), Image.BOX)) / 255 if p.exists() else None
    return cache[name]


def stack(skin, layers):
    img = np.broadcast_to(lin(skin), (512, 512, 3)).copy()
    for pic, dye in layers:
        a = pic[..., 3:]
        img = img * (1 - a) + lin(pic[..., :3] * dye) * a
    return img


def shrink(img, n):
    """area average over n x n pixels, at the least lucky of a few pixel offsets handled by the caller"""
    e = np.linspace(0, 512, n + 1).round().astype(int)
    e = np.maximum.accumulate(np.maximum(e, np.arange(n + 1)))
    s = np.add.reduceat(np.add.reduceat(img, e[:-1], 0), e[:-1], 1)
    d = np.diff(e)
    return s / (d[:, None, None] * d[None, :, None])


def block(name):
    i = LOOK.index(f"\t\t{name} = {{\n\t\t\tbuild")
    return LOOK[i:LOOK.index("\n\t\t},", i)]


def colours(text, key):
    m = re.search(r"\n\t\t\t%s = \{(.*?)\n\t\t\t\}" % key, text, re.S)
    return [rgb(h) for h in re.findall(r'fromHex\("(#\w+)"\)', m[1])] if m else []


STYLES = [(m[1], m[0]) for m in re.findall(r'(\{ id = "(\w+)", name = "[^"]*", grade[^\n]*)', LOOK)]
result = {}
rng = np.random.default_rng(7)
for people in "Human Dwarf Vampire Werewolf HighElf WoodElf Tiefling Orc Aesir Vanir".split():
    b = block(people)
    skins, eyes, brows, marks = (colours(b, k) for k in ("skins", "eyes", "brows", "marks"))
    faces = re.findall(r'\{ layer = "(\w+)", name = "(\w+)"(.*?) \}', b)
    for sid, line in STYLES:
        skin = skins[rng.integers(len(skins))]
        dyes = {"eye": eyes[rng.integers(len(eyes))], "brow": brows[rng.integers(len(brows))], "mark": (marks or [np.ones(3)])[0]}
        layers = []
        for layer, name, rest in faces:
            own = re.search(r'own = "(\w+)"', rest)
            n = f"Face2_{sid}_{own[1] if own and 'ownEyes' in line else name}" if "style = true" in rest else name
            t = re.search(r'tint = "(\w+)"', rest)
            pic = picture(n)
            if pic is None or (layer == "Iris" and "noIris" in line):
                continue
            layers.append((layer, pic, dyes[t[1]] if t else np.ones(3)))
        full = stack(skin, [l[1:] for l in layers])
        kinds = [l[0] for l in layers]
        cases = {k: stack(skin, [l[1:] for l in layers if l[0] != k]) for k in kinds}
        cases["Iris+Brows"] = stack(skin, [l[1:] for l in layers if l[0] not in ("Iris", "Brows")])
        cases["all"] = np.broadcast_to(lin(skin), full.shape)
        for k, other in cases.items():
            for d in DISTANCES:
                n = max(1, round(HEAD * LINES / 2 / math.tan(math.radians(FOV / 2)) / d))
                de = np.linalg.norm(lab(shrink(full, n)) - lab(shrink(other, n)), axis=-1).max()
                result.setdefault((people if k == "Marks" else "", k), {}).setdefault(d, []).append(de)
extras = sorted(PICS.glob("Extra2_*.png"))
for p in extras:
    for skin in ("#eadfd6", "#c58f6c", "#664430"):
        full, bare = stack(rgb(skin), [(picture(p.stem), np.ones(3))]), stack(rgb(skin), [])
        for d in DISTANCES:
            n = max(1, round(HEAD * LINES / 2 / math.tan(math.radians(FOV / 2)) / d))
            result.setdefault((p.stem, "Extra"), {}).setdefault(d, []).append(np.linalg.norm(lab(shrink(full, n)) - lab(shrink(bare, n)), axis=-1).max())
print("studs".ljust(26), *(f"{d:5}" for d in DISTANCES), "  (95th percentile of the largest colour step; seen above", LIMIT, ")")
for (who, k), row in result.items():
    print(f"{k} {who}".ljust(26), *(f"{np.percentile(row[d], 95):5.1f}" for d in DISTANCES))
