"""Paints the clothing sheets that BodyCloth draws straight onto a character's body.
Dependencies: numpy, Pillow. Layout: Roblox classic clothing template, 585 x 559.
Usage: python paint_body_cloth.py <out-dir> [--preview sheet.png]

Stylised on purpose: flat tones in three steps, thick dark seams, big simple folds,
chunky fittings. Cloth is pale and neutral, because the game tints the sheet with the
item's own colour (Shirt.Color3 / Pants.Color3); leather and brass carry a little hue.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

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


# Tones. Cloth is neutral; the dye comes from the game's tint.
LIGHT, BASE, SHADE, DEEP, LINE = (250, 248, 244), (226, 222, 214), (188, 183, 174), (150, 145, 137), (74, 68, 64)
LEATHER, LEATHER_DARK, BRASS = (150, 112, 82), (104, 76, 58), (214, 186, 120)
CLEAR = (0, 0, 0, 0)


def strip(w, h=128, fill=BASE):
    image = Image.new("RGBA", (w, h), fill + (255,))
    return image, ImageDraw.Draw(image)


def band(d, w, y0, y1, fill, outline=True):
    d.rectangle([0, y0, w, y1], fill=fill)
    if outline:
        d.line([0, y0, w, y0], fill=LINE, width=2)
        d.line([0, y1, w, y1], fill=LINE, width=2)


def face_shading(d, faces, h=128, y0=0):
    """Block shading: every face gets a light left edge and a shaded right edge, so the body reads as carved."""
    x = 0
    for fw in faces:
        d.rectangle([x, y0, x + 3, h], fill=LIGHT)
        d.rectangle([x + fw - 7, y0, x + fw - 1, h], fill=SHADE)
        x += fw


def fold(d, x, y, length, lean=6, width=7):
    """One painted fold: a shaded wedge with a light edge beside it."""
    d.polygon([(x, y), (x + width, y), (x + lean, y + length)], fill=SHADE)
    d.line([(x - 2, y + 2), (x + lean - 3, y + length - 4)], fill=LIGHT, width=2)


def zigzag(d, w, y, step=6, height=3, fill=LINE):
    points = [(x, y + (height if (x // step) % 2 else 0)) for x in range(0, w + step, step)]
    d.line(points, fill=fill, width=1)


def cross_stitch(d, x, y, size=3, fill=LINE):
    d.line([x - size, y - size, x + size, y + size], fill=fill, width=2)
    d.line([x - size, y + size, x + size, y - size], fill=fill, width=2)


def put(sheet, rects, wrap, image):
    x = 0
    for face in wrap:
        fx, fy, fw, fh = rects[face]
        sheet.paste(image.crop((x, 0, x + fw, fh)), (fx, fy))
        x += fw


def cap(sheet, rect, fill):
    fx, fy, fw, fh = rect
    sheet.paste(Image.new("RGBA", (fw, fh), fill + (255,)), (fx, fy))


def linen_sleeve():
    image, d = strip(256)
    face_shading(d, [64] * 4)
    band(d, 256, 0, 12, SHADE)                       # dropped shoulder seam
    zigzag(d, 256, 5)
    for x in (14, 78, 142, 206):                     # elbow folds
        fold(d, x, 50, 22)
        fold(d, x + 26, 58, 16, lean=-5)
    cuff = 128 - HAND_PX
    band(d, 256, cuff - 16, cuff, DEEP)              # rolled cuff
    for x in range(8, 256, 16):
        d.line([x, cuff - 14, x, cuff - 2], fill=LINE, width=1)
    d.rectangle([0, cuff + 1, 256, 128], fill=CLEAR)
    return image


def linen_shirt():
    sheet = Image.new("RGBA", (W, H), CLEAR)
    image, d = strip(384)
    face_shading(d, [128, 64, 128, 64])
    # wide collar and a deep laced neck: skin shows in the slit
    d.polygon([(34, 0), (94, 0), (64, 20)], fill=SHADE, outline=LINE)
    d.polygon([(48, 0), (80, 0), (64, 46)], fill=CLEAR)
    d.line([(48, 0), (64, 46), (80, 0)], fill=LINE, width=3)
    for y in (10, 20, 30):
        half = 13 - y // 3
        d.line([64 - half, y, 64 + half, y + 6], fill=LEATHER_DARK, width=2)
        d.line([64 + half, y, 64 - half, y + 6], fill=LEATHER_DARK, width=2)
    band(d, 384, 0, 5, DEEP, outline=False)
    d.rectangle([49, 0, 79, 5], fill=CLEAR)
    d.line([192, 6, 320, 6], fill=LINE, width=2)     # yoke across the back
    d.polygon([(192, 6), (320, 6), (256, 30)], fill=SHADE, outline=LINE)
    for x in (18, 92, 150, 214, 286, 340):           # hanging folds
        fold(d, x, 56, 40)
    band(d, 384, 104, 127, SHADE)                    # deep hem
    zigzag(d, 384, 113, step=8, height=5)
    put(sheet, TORSO, TORSO_WRAP, image)
    cap(sheet, TORSO["up"], SHADE)
    cap(sheet, TORSO["down"], DEEP)
    sleeve = linen_sleeve()
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, sleeve)
        cap(sheet, rects["up"], SHADE)
    return sheet


def quilt(d, w, y0, y1, pitch=16):
    """Diamond quilting: thick seams, a light pip on the top of every pad."""
    for x in range(-y1, w + y1, pitch):
        d.line([x, y0, x + (y1 - y0), y1], fill=DEEP, width=2)
        d.line([x, y1, x + (y1 - y0), y0], fill=DEEP, width=2)
    for row, y in enumerate(range(y0 + pitch // 2, y1, pitch // 2)):
        for x in range((row % 2) * (pitch // 2), w, pitch):
            d.rectangle([x - 1, y - 4, x + 1, y - 3], fill=LIGHT)


def quilted_sleeve():
    image, d = strip(256)
    quilt(d, 256, 12, 128 - HAND_PX - 12)
    face_shading(d, [64] * 4)
    band(d, 256, 0, 12, LEATHER)                     # shoulder binding
    cuff = 128 - HAND_PX
    band(d, 256, cuff - 12, cuff, LEATHER)
    for x in range(10, 256, 20):
        d.rectangle([x, cuff - 8, x + 3, cuff - 5], fill=BRASS)
    d.rectangle([0, cuff + 1, 256, 128], fill=CLEAR)
    return image


def quilted_shirt():
    sheet = Image.new("RGBA", (W, H), CLEAR)
    image, d = strip(384)
    quilt(d, 384, 10, 100)
    face_shading(d, [128, 64, 128, 64], y0=10)
    band(d, 384, 0, 10, LEATHER)                     # stand collar
    d.rectangle([54, 10, 74, 100], fill=SHADE, outline=LINE)   # front placket
    for y in (20, 40, 60, 80):                       # toggles
        d.rectangle([46, y, 82, y + 6], fill=LEATHER_DARK, outline=LINE)
        d.rectangle([61, y + 1, 67, y + 5], fill=BRASS)
    band(d, 384, 100, 127, SHADE)                    # skirt of the coat
    for x in range(0, 384, 32):
        d.line([x, 100, x, 127], fill=LINE, width=2)
        d.rectangle([x + 3, 103, x + 5, 127], fill=LIGHT)
    put(sheet, TORSO, TORSO_WRAP, image)
    cap(sheet, TORSO["up"], LEATHER)
    cap(sheet, TORSO["down"], DEEP)
    sleeve = quilted_sleeve()
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, sleeve)
        cap(sheet, rects["up"], LEATHER)
    return sheet


def trouser_leg():
    image, d = strip(256, fill=SHADE)
    face_shading(d, [64] * 4)
    d.rectangle([60, 0, 63, 128], fill=DEEP)
    d.line([128, 0, 128, 128], fill=LINE, width=2)   # outer seam
    d.rectangle([14, 44, 50, 74], fill=BASE, outline=LINE, width=2)   # knee patch, front
    for x, y in ((19, 49), (45, 49), (19, 69), (45, 69)):
        cross_stitch(d, x, y, 2)
    fold(d, 150, 20, 26)
    fold(d, 214, 30, 22, lean=-5)
    hem = 128 - FOOT_PX
    top = hem - 34                                   # cross-gartered shin
    band(d, 256, top, hem, DEEP)
    for x in range(-34, 256, 32):
        d.line([x, top + 2, x + 34, hem - 2], fill=LEATHER, width=4)
        d.line([x + 34, top + 2, x, hem - 2], fill=LEATHER, width=4)
    d.line([0, top, 256, top], fill=LINE, width=2)
    d.line([0, hem, 256, hem], fill=LINE, width=2)
    d.rectangle([0, hem + 1, 256, 128], fill=CLEAR)
    return image


def trousers():
    sheet = Image.new("RGBA", (W, H), CLEAR)
    image, d = strip(384, fill=SHADE)
    top = 128 - WAIST_PX
    face_shading(d, [128, 64, 128, 64], y0=top)
    d.rectangle([0, 0, 384, top - 1], fill=CLEAR)
    band(d, 384, top, top + 10, DEEP)                # waistband
    d.line([64, top + 10, 64, 128], fill=LINE, width=2)
    for x in (58, 70):                               # laced fly
        for y in (top + 16, top + 24):
            d.rectangle([x - 1, y, x + 1, y + 2], fill=LINE)
    d.line([256, top + 10, 256, 128], fill=LINE, width=2)
    put(sheet, TORSO, TORSO_WRAP, image)
    cap(sheet, TORSO["down"], DEEP)
    leg = trouser_leg()
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, leg)
        cap(sheet, rects["up"], SHADE)
    return sheet


SHEETS = {"LinenShirt": linen_shirt, "QuiltedShirt": quilted_shirt, "ClothTrousers": trousers}


def figure(shirt_sheet, pants_sheet, shirt_tint, pants_tint, skin=(214, 178, 150), scale=3, back=False):
    """A flat front (or back) view of a block body wearing the sheets."""
    face = "back" if back else "front"
    body = Image.new("RGBA", (256, 330), (0, 0, 0, 0))

    def layer(sheet, rect, tint):
        fx, fy, fw, fh = rect
        crop = np.asarray(sheet.crop((fx, fy, fx + fw, fy + fh))).astype(float)
        crop[..., :3] *= np.array(tint)[None, None, :] / 255.0
        return Image.fromarray(crop.astype(np.uint8), "RGBA")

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
        sheet.save(out / f"{name}.png")
    if "--preview" in sys.argv:
        linen, quilt, wool = (216, 204, 178), (185, 162, 124), (122, 108, 92)
        looks = [("LinenShirt", linen, False), ("LinenShirt", linen, True), ("QuiltedShirt", quilt, False),
                 ("QuiltedShirt", quilt, True), ("LinenShirt", (110, 60, 66), False)]
        board = Image.new("RGB", (len(looks) * 540 + 40, 720), (38, 34, 32))
        for i, (name, tint, back) in enumerate(looks):
            fig = figure(sheets[name], sheets["ClothTrousers"], tint, wool, scale=2, back=back)
            board.paste(fig, (40 + i * 540, 30), fig)
        board.save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
