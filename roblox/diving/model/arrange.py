#!/usr/bin/env python3
"""Writes what the import into Studio needs, from the finished models:
  python3 arrange.py MODELS_DIR OUT_DIR   ->  OUT_DIR/arrange_models.lua, OUT_DIR/tex-roblox/*.png
Corner colours are stored divided by 1.6 (a corner cannot be brighter than 1), so the pictures for Roblox are 1.6 times brighter, in light and not in numbers."""
import glob, json, os, struct, sys
import numpy as np
from PIL import Image

src, out = sys.argv[1:3]; os.makedirs(f"{out}/tex-roblox", exist_ok=True)
used = set()
for f in glob.glob(f"{src}/*.glb"):
    b = open(f, "rb").read(); used |= {m["name"] for m in json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])["materials"]}
seen = {}
for f in sorted(glob.glob(f"{src}/tex/*.png")):  # the same picture under two names goes up once; what shines by itself needs none
    if os.path.basename(f)[:-4] in used - {"glow"}: seen.setdefault(np.asarray(Image.open(f).convert("RGB")).tobytes(), []).append(os.path.basename(f)[:-4])
pictures = {n: names[0] for names in seen.values() for n in names}
for n in sorted(set(pictures.values())):
    a = np.arange(256) / 255; light = np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4) * 1.6
    light = np.where(light > .7, .7 + .3 * np.tanh((light - .7) / .3), light)  # the brightest run in softly instead of breaking off
    table = np.round(np.where(light <= .0031308, light * 12.92, 1.055 * light ** (1 / 2.4) - .055) * 255).clip(0, 255).astype(np.uint8)
    Image.fromarray(table[np.asarray(Image.open(f"{src}/tex/{n}.png").convert("RGB"))]).save(f"{out}/tex-roblox/dive_{n}.png")
files = []
for f in sorted(glob.glob(f"{src}/*.glb")):
    b = open(f, "rb").read(); j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]]); rows = []
    for m in j["meshes"]:
        p = m["primitives"][0]; q = j["accessors"][p["attributes"]["POSITION"]]; lo, hi = np.array(q["min"]), np.array(q["max"]); mat = j["materials"][p["material"]]["name"]
        rows.append('\t\t{ "%s", "%s", %s },' % (m["name"], mat, ", ".join(f"{v:.3f}" for v in [*(lo + hi) / 2, *(hi - lo)])))
    files.append("\t%s = {\n%s\n\t}," % (os.path.basename(f)[:-4], "\n".join(rows)))
here = os.path.dirname(os.path.abspath(__file__))
text = open(f"{here}/arrange_models.lua.txt").read()
text = text.replace("--[[FILES]]", "\n".join(files)).replace("--[[PICTURES]]", "\n".join(f'\t{n} = "", -- dive_{n}.png' for n in sorted(set(pictures.values())))).replace("--[[SAME]]", ", ".join(f'{a} = "{b}"' for a, b in pictures.items() if a != b))
open(f"{out}/arrange_models.lua", "w").write(text); print(len(text), "characters,", len(set(pictures.values())), "pictures,", sum(t.count("\n\t\t{") for t in files), "meshes in", len(files), "files")
