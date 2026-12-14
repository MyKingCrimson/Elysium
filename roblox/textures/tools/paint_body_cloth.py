"""Paints the clothing sheets that BodyCloth draws straight onto a character's body.
Dependencies: numpy, Pillow. Layout: Roblox classic clothing template, 585 x 559.
Usage: python paint_body_cloth.py <out-dir> [--preview sheet.png]

Sheets are pale and neutral (value only): the game tints them with the item's
own colour through Shirt.Color3 / Pants.Color3, so one sheet serves every dye.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 585, 559
TORSO = {"up": (231, 8, 128, 64), "front": (231, 74, 128, 128), "down": (231, 204, 128, 64),
         "right": (165, 74, 64, 128), "left": (361, 74, 64, 128), "back": (427, 74, 128, 128)}
LIMB_R = {"up": (217, 289, 64, 64), "down": (217, 485, 64, 64),
          "left": (19, 355, 64, 128), "back": (85, 355, 64, 128), "right": (151, 355, 64, 128), "front": (217, 355, 64, 128)}
LIMB_L = {"up": (308, 289, 64, 64), "down": (308, 485, 64, 64),
          "front": (308, 355, 64, 128), "left": (374, 355, 64, 128), "back": (440, 355, 64, 128), "right": (506, 355, 64, 128)}
# Faces in the order they wrap round the body, so the weave runs unbroken over the corners.
TORSO_WRAP = ["front", "left", "back", "right"]
LIMB_WRAP = ["front", "left", "back", "right"]
HAND_PX = 20   # bottom of the arm strip that is the hand: left bare
FOOT_PX = 14   # bottom of the leg strip that is the foot: left bare
WAIST_PX = 34  # bottom of the torso strip that the lower torso takes

rng = np.random.default_rng(7)


def fbm(h, w, cell, octaves=3):
    """Soft value noise that tiles across the width (a wrap must close on itself)."""
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        gh, gw = max(2, h // cell + 1), max(2, w // cell)
        grid = rng.random((gh, gw))
        grid = np.concatenate([grid, grid[:, :1]], axis=1)
        ys, xs = np.linspace(0, gh - 1, h), np.linspace(0, gw, w, endpoint=False)
        y0, x0 = np.floor(ys).astype(int), np.floor(xs).astype(int)
        y1 = np.minimum(y0 + 1, gh - 1)
        fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        a = grid[y0][:, x0] * (1 - fx) + grid[y0][:, x0 + 1] * fx
        b = grid[y1][:, x0] * (1 - fx) + grid[y1][:, x0 + 1] * fx
        out += amp * (a * (1 - fy) + b * fy)
        total += amp
        amp *= 0.5
        cell = max(2, cell // 2)
    return out / total


def weave(h, w, pitch=2.0, depth=0.035):
    y, x = np.mgrid[0:h, 0:w]
    return depth * (np.sin(x * np.pi / pitch) * np.sin(y * np.pi / pitch))


def cloth(h, w, fold=0.07, pitch=2.0):
    """Value and alpha for a strip of plain cloth."""
    value = 0.84 + weave(h, w, pitch) + fold * (fbm(h, w, 28) - 0.5) * 2
    # long vertical folds, as hanging cloth has
    value += 0.03 * np.sin(np.linspace(0, 2 * np.pi * (w // 32), w, endpoint=False))[None, :] * (fbm(h, w, 40) - 0.2)
    return value, np.ones((h, w))


def line_h(value, y, strength=0.16, thick=1):
    value[max(0, y):y + thick, :] -= strength
    if y + thick < value.shape[0]:
        value[y + thick, :] += strength * 0.35  # the lit lip under a seam


def line_v(value, x, strength=0.13, thick=1):
    value[:, max(0, x):x + thick] -= strength


def stitches(value, y, pitch=5, strength=0.14):
    value[y, ::pitch] -= strength
    value[y, 1::pitch] -= strength


def shade_edges(value, top=0.0, bottom=0.0):
    h = value.shape[0]
    ramp = np.linspace(0, 1, h)[:, None]
    value -= top * np.clip(1 - ramp * 6, 0, 1) + bottom * np.clip((ramp - 0.8) * 5, 0, 1)


def put(sheet, rects, wrap, value, alpha):
    """Cuts a wrapped strip into its faces on the sheet."""
    x = 0
    for face in wrap:
        fx, fy, fw, fh = rects[face]
        v, a = value[:, x:x + fw], alpha[:, x:x + fw]
        sheet[fy:fy + fh, fx:fx + fw, 0] = v
        sheet[fy:fy + fh, fx:fx + fw, 1] = a
        x += fw


def cap(sheet, rect, value=0.8, alpha=1.0):
    fx, fy, fw, fh = rect
    v, _ = cloth(fh, fw, 0.04)
    sheet[fy:fy + fh, fx:fx + fw, 0] = v - (0.84 - value)
    sheet[fy:fy + fh, fx:fx + fw, 1] = alpha


def sleeve(quilted):
    v, a = cloth(128, 256)
    if quilted:
        for x in range(0, 256, 16):
            line_v(v, x, 0.12)
        v += 0.05 * np.abs(np.sin(np.arange(256) * np.pi / 16))[None, :]  # padded tubes catch light
        for y in (30, 62, 94):
            stitches(v, y, 4)
    else:
        line_v(v, 96, 0.08)                      # underarm seam, on the back-inner corner
        v[58:70, :] -= 0.05 * fbm(12, 256, 6)    # creases at the elbow
    cuff = 128 - HAND_PX
    line_h(v, cuff - 9, 0.14)
    v[cuff - 8:cuff, :] -= 0.05
    stitches(v, cuff - 4)
    a[cuff:, :] = 0
    shade_edges(v, top=0.05)
    return v, a


def shirt(quilted):
    sheet = np.zeros((H, W, 2))
    v, a = cloth(128, 384)
    if quilted:
        for x in range(0, 384, 16):
            line_v(v, x, 0.13)
        v += 0.06 * np.abs(np.sin(np.arange(384) * np.pi / 16))[None, :]
        for y in range(18, 128, 22):
            stitches(v, y, 4)
        # a row of toggles down the front
        for y in range(20, 120, 20):
            v[y:y + 3, 60:68] -= 0.22
        line_v(v, 64, 0.1)
    else:
        line_v(v, 128, 0.07)
        line_v(v, 319, 0.07)                     # side seams
        # laced neck slit: skin shows through, cord crosses it
        for i in range(30):
            half = max(0, 7 - i // 4)
            a[i, 64 - half:64 + half] = 0
            v[i, 64 - half - 2:64 - half] -= 0.12
            v[i, 64 + half:64 + half + 2] -= 0.12
        for y in (8, 16, 24):
            a[y:y + 2, 56:72] = 1
            v[y:y + 2, 56:72] = 0.55
    line_h(v, 4, 0.14)                           # collar band
    stitches(v, 2)
    line_h(v, 118, 0.12)                         # hem
    stitches(v, 122)
    shade_edges(v, bottom=0.04)
    put(sheet, TORSO, TORSO_WRAP, v, a)
    cap(sheet, TORSO["up"])
    cap(sheet, TORSO["down"], 0.74)
    for rects in (LIMB_R, LIMB_L):
        sv, sa = sleeve(quilted)
        put(sheet, rects, LIMB_WRAP, sv, sa)
        cap(sheet, rects["up"])
    return sheet


def trousers():
    sheet = np.zeros((H, W, 2))
    v, a = cloth(128, 384, 0.06, 2.5)
    top = 128 - WAIST_PX
    a[:top, :] = 0
    line_h(v, top, 0.18, 2)                      # waistband
    line_h(v, top + 8, 0.12)
    stitches(v, top + 4)
    line_v(v, 64, 0.1)                           # fly seam, front
    line_v(v, 256, 0.08)                         # seat seam, back
    put(sheet, TORSO, TORSO_WRAP, v, a)
    cap(sheet, TORSO["down"], 0.72)
    for rects in (LIMB_R, LIMB_L):
        lv, la = cloth(128, 256, 0.06, 2.5)
        line_v(lv, 64, 0.08)
        line_v(lv, 192, 0.08)                    # outer and inner leg seams
        lv[52:66, :64] -= 0.07 * fbm(14, 64, 5)  # worn knee
        line_h(lv, 50, 0.07)
        line_h(lv, 68, 0.07)
        hem = 128 - FOOT_PX
        for y in range(hem - 22, hem, 5):        # leg bindings above the ankle
            line_h(lv, y, 0.1)
        la[hem:, :] = 0
        shade_edges(lv, top=0.04)
        put(sheet, rects, LIMB_WRAP, lv, la)
        cap(sheet, rects["up"], 0.76)
    return sheet


SHEETS = {"LinenShirt": lambda: shirt(False), "QuiltedShirt": lambda: shirt(True), "ClothTrousers": trousers}


def save(sheet, path):
    v = np.clip(sheet[..., 0], 0, 1)
    rgba = np.dstack([v, v, v, sheet[..., 1]])
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(path)


def figure(shirt_sheet, pants_sheet, shirt_tint, pants_tint, skin=(214, 178, 150), scale=3, back=False):
    """A flat front (or back) view of a block body wearing the sheets."""
    face = "back" if back else "front"
    body = Image.new("RGBA", (256, 330), (0, 0, 0, 0))

    def layer(sheet, rect, tint):
        fx, fy, fw, fh = rect
        v = np.clip(sheet[fy:fy + fh, fx:fx + fw, 0], 0, 1)[..., None]
        a = sheet[fy:fy + fh, fx:fx + fw, 1][..., None]
        rgb = v * np.array(tint)[None, None, :]
        return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")

    spots = {"torso": (64, 64, TORSO[face]), "armA": (0, 64, (LIMB_L if back else LIMB_R)[face]),
             "armB": (192, 64, (LIMB_R if back else LIMB_L)[face]),
             "legA": (64, 192, (LIMB_L if back else LIMB_R)[face]), "legB": (128, 192, (LIMB_R if back else LIMB_L)[face])}
    body.paste(Image.new("RGBA", (64, 64), skin + (255,)), (96, 0))
    for key, (x, y, rect) in spots.items():
        body.paste(Image.new("RGBA", (rect[2], rect[3]), skin + (255,)), (x, y))
    for key, (x, y, rect) in spots.items():
        if key.startswith("leg") or key == "torso":
            body.alpha_composite(layer(pants_sheet, rect, pants_tint), (x, y))
    for key, (x, y, rect) in spots.items():
        if not key.startswith("leg"):
            body.alpha_composite(layer(shirt_sheet, rect, shirt_tint), (x, y))
    return body.resize((int(256 * scale), int(330 * scale)), Image.NEAREST)


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    sheets = {name: paint() for name, paint in SHEETS.items()}
    for name, sheet in sheets.items():
        save(sheet, out / f"{name}.png")
    if "--preview" in sys.argv:
        linen, quilt, wool = (216, 204, 178), (185, 162, 124), (122, 108, 92)
        looks = [("LinenShirt", linen, False), ("LinenShirt", linen, True), ("QuiltedShirt", quilt, False),
                 ("QuiltedShirt", quilt, True), ("LinenShirt", (110, 60, 66), False)]
        board = Image.new("RGB", (len(looks) * 420 + 40, 560), (38, 34, 32))
        for i, (name, tint, back) in enumerate(looks):
            fig = figure(sheets[name], sheets["ClothTrousers"], tint, wool, scale=1.5, back=back)
            board.paste(fig, (40 + i * 420, 30), fig)
        board.save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
