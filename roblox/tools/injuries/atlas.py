#!/usr/bin/env python3
"""Packs the injury drawings (roblox/assets/injuries/*.png, 256 px) into 1024 px sheets of 4 x 4 cells and
rewrites the Images table in SpellData.lua (name -> sheet, column, row). Normal (_n) and roughness (_r) maps
are packed into matching sheets InjurySheet<N>_n / _r, cell for cell.

    python3 roblox/tools/injuries/atlas.py [outdir]
"""
import os
import re
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.environ.get("INJURY_SRC") or os.path.join(HERE, "..", "..", "assets", "injuries")
DATA = os.path.join(HERE, "..", "..", "src", "shared", "SpellData.lua")
GRID, CELL = 4, 256


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else SRC
    # colour drawings only; each one's normal (_n) and roughness (_r) maps go to matching sheets in the same cells
    names = sorted(f[:-4] for f in os.listdir(SRC) if f.endswith(".png") and not f.startswith("InjurySheet") and not f.endswith(("_n.png", "_r.png")))
    per = GRID * GRID
    cells = {}
    for start in range(0, len(names), per):
        number = start // per + 1
        for suffix, mode, empty in (("", "RGBA", (0, 0, 0, 0)), ("_n", "RGB", (128, 128, 255)), ("_r", "L", 255)):
            sheet = Image.new(mode, (GRID * CELL, GRID * CELL), empty)
            for i, name in enumerate(names[start:start + per]):
                col, row = i % GRID, i // GRID
                path = os.path.join(SRC, name + suffix + ".png")
                if os.path.exists(path):
                    sheet.paste(Image.open(path).convert(mode), (col * CELL, row * CELL))
                cells[name] = (number, col, row)
            sheet.save(os.path.join(out, "InjurySheet%d%s.png" % (number, suffix)))
    lines = ["\tImages = {"]
    row = []
    for name in names:
        row.append("%s = { %d, %d, %d }" % ((name,) + cells[name]))
        if len(row) == 4:
            lines.append("\t\t" + ", ".join(row) + ",")
            row = []
    if row:
        lines.append("\t\t" + ", ".join(row) + ",")
    lines.append("\t} :: { [string]: { number } },")
    with open(DATA, encoding="utf-8") as f:
        text = f.read()
    text, count = re.subn(r"\tImages = \{.*?\n\t\} :: \{ \[string\]: [^\n]*\n", "\n".join(lines) + "\n", text, count=1, flags=re.S)
    assert count == 1, "Images table not found in SpellData.lua"
    with open(DATA, "w", encoding="utf-8") as f:
        f.write(text)
    print("sheets:", (len(names) + per - 1) // per, "images:", len(names))


if __name__ == "__main__":
    main()
