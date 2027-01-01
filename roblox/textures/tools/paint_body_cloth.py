"""Paints the clothing sheets that BodyCloth draws straight onto a character's body.
Dependencies: numpy, Pillow. Layout: Roblox classic clothing template, 585 x 559.
Usage: python paint_body_cloth.py <out-dir> [--preview sheet.png]

Painted look: the designs are drawn as bold shapes (seams, folds, fittings), then realise()
softens them and paints form, hanging folds and weave over the top. Cloth is pale and neutral, because the game tints the sheet with the
item's own colour (Shirt.Color3 / Pants.Color3); leather and brass carry a little hue.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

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
    """Kept for the callers: the shading itself is painted softly over the whole strip in realise()."""
    return


def fold(d, x, y, length, lean=6, width=7):
    """Kept for the callers: folds are painted over the whole strip in realise()."""
    return


def zigzag(d, w, y, step=6, height=3, fill=LINE):
    points = [(x, y + (height if (x // step) % 2 else 0)) for x in range(0, w + step, step)]
    d.line(points, fill=fill, width=1)


def cross_stitch(d, x, y, size=3, fill=LINE):
    d.line([x - size, y - size, x + size, y + size], fill=fill, width=2)
    d.line([x - size, y + size, x + size, y - size], fill=fill, width=2)


RNG = np.random.default_rng(11)


def soft_noise(w, h, cell_x, cell_y):
    """Smooth noise in -1..1, stretched by its cell size (tall cells give hanging drapery)."""
    grid = RNG.random((max(2, h // cell_y + 2), max(2, w // cell_x + 2))) * 255
    image = Image.fromarray(grid.astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(image).astype(float) / 127.5 - 1.0


# How strongly each painted effect shows, by what the strip is made of.
FINISH = {
    "cloth": dict(edge=0.34, crest=0.13, valley=0.24, pull=1.0, bend=0.16, crumple=0.07, weave=0.03, gleam=0.0, scratch=0.0),
    "mail": dict(edge=0.36, crest=0.05, valley=0.10, pull=0.3, bend=0.10, crumple=0.05, weave=0.0, gleam=0.10, scratch=0.0),
    "plate": dict(edge=0.30, crest=0.0, valley=0.0, pull=0.0, bend=0.0, crumple=0.04, weave=0.0, gleam=0.22, scratch=0.05),
}
KIND = ["cloth"]   # the finish put() uses; a builder sets it for its sheet


def realise(image, faces, kind="cloth"):
    """Turns the flat drawing into a painted surface: softened lines, rounded form on every face,
    folds and weave for cloth, a gleam and scratches for metal, dirt low down. Alpha is kept as drawn."""
    f = FINISH[kind]
    w, h = image.size
    alpha = np.asarray(image)[..., 3]
    big = image.convert("RGB").resize((w * 3, h * 3), Image.NEAREST).filter(ImageFilter.GaussianBlur(2.2 if kind == "cloth" else 1.5))
    rgb = np.asarray(big.resize((w, h), Image.LANCZOS)).astype(float)
    shade = np.ones((h, w))
    x = 0
    for fw in faces:                                   # each face turns away at its edges
        u = np.linspace(-1, 1, fw)
        form = 1.0 - f["edge"] * np.abs(u) ** 2.0 + 0.05 * (-u)
        form += f["gleam"] * np.exp(-((u + 0.38) / 0.20) ** 2)      # metal catches the light left of centre
        shade[:, x:x + fw] *= form[None, :]
        x += fw
    yy, xx = np.mgrid[0:h, 0:w]
    v = np.linspace(0, 1, h)[:, None]
    # hanging folds: ridged noise gives a thin lit crest with a deep shadow beside it
    hang = soft_noise(w, h, 10, 220)
    crest = np.clip(1.0 - np.abs(hang) * 3.0, 0, 1) ** 2 * (0.35 + 0.65 * np.clip(soft_noise(w, h, 30, 40) + 0.5, 0, 1))
    valley = np.clip(np.roll(crest, 3, axis=1), 0, 1)
    shade *= 1.0 + f["crest"] * crest - f["valley"] * valley
    # pulled folds: the same, sheared, as cloth drags toward the armpit and the belt
    wide = soft_noise(w + h, h, 16, 200)
    drag = np.stack([np.roll(wide[y], -int(y * 0.55))[:w] for y in range(h)])
    pull = np.clip(1.0 - np.abs(drag) * 3.2, 0, 1) ** 2 * np.clip(soft_noise(w, h, 40, 30) + 0.2, 0, 1)
    shade *= 1.0 + f["pull"] * (0.08 * pull - 0.16 * np.roll(pull, 3, axis=1))
    # bunching where the body bends: short creases across the middle of the strip
    bend = np.exp(-((v - 0.48) / 0.10) ** 2)
    shade *= 1.0 - f["bend"] * bend * np.clip(soft_noise(w, h, 14, 4), 0, 1)
    shade *= 1.0 + f["crumple"] * soft_noise(w, h, 22, 18)
    shade *= 1.0 + f["scratch"] * np.clip(soft_noise(w, h, 3, 40) - 0.55, 0, 1) * 4   # fine vertical scratches
    shade *= 1.00 - 0.20 * v ** 1.4                    # light falls from above
    shade *= 1.0 - 0.18 * np.clip(1 - v * 8, 0, 1)     # shadow under the collar and shoulder seam
    grime = np.clip(soft_noise(w, h, 16, 12) + 0.2, 0, 1)
    shade *= 1.0 - 0.22 * grime * np.clip((v - 0.55) * 2.4, 0, 1)   # dirt gathers low
    shade *= 0.94 + f["weave"] * np.sin(xx * np.pi / 1.5) * np.sin(yy * np.pi / 1.5) + 0.022 * RNG.standard_normal((h, w))
    rgb = np.clip(rgb * shade[..., None], 0, 255)
    return Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA")


def put(sheet, rects, wrap, image):
    image = realise(image, [rects[face][2] for face in wrap], KIND[0])
    x = 0
    for face in wrap:
        fx, fy, fw, fh = rects[face]
        sheet.paste(image.crop((x, 0, x + fw, fh)), (fx, fy))
        x += fw


def cap(sheet, rect, fill):
    fx, fy, fw, fh = rect
    sheet.paste(Image.new("RGBA", (fw, fh), fill + (255,)), (fx, fy))


def shoulder(sheet, rect, cloth, trim, seam=True):
    """The top of a sleeve or of the torso (playtest Dec 17: it was a flat fill and read as untextured).
    cloth = the garment's own patterned cloth, cropped to the face; a trim edge where it meets the sides,
    a stitched seam along the top of the arm, then the same painted finish as the rest of the sheet."""
    fx, fy, fw, fh = rect
    image = cloth.convert("RGBA").resize((fw, fh), Image.NEAREST) if cloth.size != (fw, fh) else cloth.copy()
    d = ImageDraw.Draw(image)
    d.rectangle([0, 0, fw - 1, fh - 1], outline=trim, width=5)
    d.rectangle([4, 4, fw - 5, fh - 5], outline=LINE, width=1)
    if seam:
        d.line([fw // 2, 6, fw // 2, fh - 7], fill=LINE, width=2)
        for y in range(9, fh - 9, 7):
            d.line([fw // 2 - 3, y, fw // 2 + 3, y + 3], fill=trim, width=1)
    sheet.paste(realise(image, [fw], KIND[0]), (fx, fy))


def cloth_patch(w, h, fill, pattern=None):
    """A piece of the garment's cloth for a top face: its fill and its pattern, nothing at the edges."""
    image, d = strip(w, h, fill=fill)
    if pattern:
        pattern(d, w, 0, h)
    return image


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
    shoulder(sheet, TORSO["up"], image.crop((192, 34, 320, 98)), SHADE, seam=False)
    cap(sheet, TORSO["down"], DEEP)
    sleeve = linen_sleeve()
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, sleeve)
        shoulder(sheet, rects["up"], sleeve.crop((0, 14, 64, 78)), SHADE)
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
    shoulder(sheet, TORSO["up"], image.crop((192, 20, 320, 84)), LEATHER, seam=False)
    cap(sheet, TORSO["down"], DEEP)
    sleeve = quilted_sleeve()
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, sleeve)
        shoulder(sheet, rects["up"], sleeve.crop((0, 14, 64, 78)), LEATHER)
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


# ---------------------------------------------------------------------------
# The wider wardrobe: one builder, many garments. A pattern fills the cloth,
# then neck, front, hem and sleeves are drawn over it.
# ---------------------------------------------------------------------------
def pat_rings(d, w, y0, y1):
    """Mail: rows of chunky half rings, every other row shifted."""
    for row, y in enumerate(range(y0, y1, 6)):
        for x in range(-4 + (row % 2) * 4, w, 8):
            d.arc([x, y, x + 8, y + 8], 180, 360, fill=LINE, width=2)
            d.point((x + 4, y + 1), fill=LIGHT)


def pat_scales(d, w, y0, y1):
    for row, y in enumerate(range(y0 - 6, y1, 10)):
        for x in range(-8 + (row % 2) * 8, w, 16):
            d.pieslice([x, y - 8, x + 16, y + 12], 0, 180, fill=BASE if (x // 16 + row) % 3 else LIGHT, outline=LINE, width=2)


def pat_stripes(d, w, y0, y1):
    for y in range(y0 + 4, y1, 16):
        d.rectangle([0, y, w, y + 7], fill=DEEP)


def pat_brocade(d, w, y0, y1):
    for row, y in enumerate(range(y0 + 10, y1 - 4, 20)):
        for x in range(10 + (row % 2) * 12, w, 24):
            d.polygon([(x, y - 7), (x + 6, y), (x, y + 7), (x - 6, y)], outline=BRASS, fill=SHADE)
            d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=BRASS)


def pat_runes(d, w, y0, y1):
    """A band of stitched marks round the chest and a second at the waist."""
    for y in (y0 + 34, y1 - 40):
        d.line([0, y - 9, w, y - 9], fill=LINE, width=1)
        d.line([0, y + 9, w, y + 9], fill=LINE, width=1)
        for i, x in enumerate(range(8, w, 16)):
            kind = i % 4
            if kind == 0: d.line([x, y - 6, x, y + 6, x + 5, y], fill=BRASS, width=2)
            elif kind == 1: d.line([x - 3, y + 6, x + 1, y - 6, x + 5, y + 6], fill=BRASS, width=2)
            elif kind == 2: d.line([x - 3, y - 6, x + 4, y, x - 3, y + 6], fill=BRASS, width=2)
            else: d.ellipse([x - 3, y - 4, x + 4, y + 4], outline=BRASS, width=2)


def pat_panels(d, w, y0, y1):
    """Leather cut in big stitched panels."""
    for x in range(0, w, 32):
        d.line([x, y0, x, y1], fill=LINE, width=2)
        for y in range(y0 + 4, y1, 7):
            d.point((x + 3, y), fill=LIGHT)
            d.point((x - 3, y), fill=LIGHT)
    for y in (y0 + (y1 - y0) // 3, y0 + 2 * (y1 - y0) // 3):
        d.line([0, y, w, y], fill=LINE, width=2)
        d.line([0, y + 2, w, y + 2], fill=LIGHT, width=1)


def pat_tatters(d, w, y0, y1):
    for x in range(6, w, 22):
        fold(d, x, y0 + 30 + (x * 7) % 20, 44, lean=4, width=5)
    for x in range(14, w, 38):
        d.rectangle([x, y0 + 60 + (x * 5) % 24, x + 10, y0 + 70 + (x * 5) % 24], fill=SHADE, outline=LINE)
        cross_stitch(d, x + 5, y0 + 65 + (x * 5) % 24, 2)


def pat_fur(d, w, y0, y1):
    for x in (18, 92, 150, 214, 286, 340):
        if x < w: fold(d, x, y0 + 50, 36)


def pat_folds(d, w, y0, y1):
    for x in range(18, w, 64):
        fold(d, x, y0 + 50, 34)
        fold(d, x + 30, y0 + 60, 22, lean=-5)


def pat_wraps(d, w, y0, y1):
    """Bandage: slanting bands with a dark under-edge."""
    for i, y in enumerate(range(y0, y1 + 12, 12)):
        tilt = 5 if i % 2 else -5
        d.polygon([(0, y), (w, y + tilt), (w, y + tilt + 11), (0, y + 11)], fill=BASE if i % 2 else LIGHT)
        d.line([0, y + 11, w, y + tilt + 11], fill=LINE, width=2)


PLATE, PLATE_HI, PLATE_SH = (214, 216, 220), (250, 250, 252), (150, 153, 160)


def rivet(d, x, y):
    d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=LINE)
    d.point((x - 1, y - 1), fill=PLATE_HI)


def plate(d, x0, y0, x1, y1, ridge=False, rivets=True):
    """One steel plate: dark edge, lit top and left, shaded bottom and right."""
    d.rectangle([x0, y0, x1, y1], fill=PLATE, outline=LINE, width=2)
    d.line([x0 + 2, y0 + 2, x1 - 2, y0 + 2], fill=PLATE_HI, width=1)
    d.line([x0 + 2, y1 - 3, x1 - 2, y1 - 3], fill=PLATE_SH, width=2)
    if ridge:
        mid = (x0 + x1) // 2
        d.line([mid, y0 + 3, mid, y1 - 3], fill=PLATE_SH, width=2)
        d.line([mid - 2, y0 + 3, mid - 2, y1 - 3], fill=PLATE_HI, width=1)
    if rivets and x1 - x0 > 16:
        rivet(d, x0 + 5, y0 + 6)
        rivet(d, x1 - 5, y0 + 6)


def lames(d, x0, x1, y0, y1, count):
    """Overlapping bands of plate, as on a fauld, a pauldron or a sabaton."""
    step = (y1 - y0) / count
    for i in range(count):
        plate(d, x0, int(y0 + i * step), x1, int(y0 + (i + 1) * step), rivets=(i == 0))


def strap(d, x0, x1, y):
    d.rectangle([x0, y, x1, y + 6], fill=LEATHER, outline=LINE)
    d.rectangle([(x0 + x1) // 2 - 3, y - 1, (x0 + x1) // 2 + 3, y + 7], fill=BRASS, outline=LINE)


def pat_lamellar(d, w, y0, y1):
    """Small upright plates laced in rows, each row overlapping the one below."""
    for row, y in enumerate(range(y0, y1, 13)):
        for x in range(-4 + (row % 2) * 4, w, 8):
            d.rectangle([x, y, x + 7, y + 14], fill=PLATE, outline=LINE)
            d.line([x + 2, y + 2, x + 2, y + 11], fill=PLATE_HI)
            d.point((x + 4, y + 3), fill=LEATHER_DARK)
            d.point((x + 4, y + 9), fill=LEATHER_DARK)


def pat_brig(d, w, y0, y1):
    """Brigandine: cloth over hidden plates, each plate held by a trio of rivets."""
    for x in range(0, w, 16):
        d.line([x, y0, x, y1], fill=DEEP, width=1)
    for row, y in enumerate(range(y0 + 8, y1, 14)):
        for x in range(8, w, 16):
            for dx in (-4, 0, 4):
                d.rectangle([x + dx - 1, y - 1, x + dx + 1, y + 1], fill=LIGHT, outline=None)
                d.point((x + dx + 1, y + 1), fill=LINE)


def pat_plain(d, w, y0, y1):
    return


# Plain cloth for ordinary trousers: quiet weaves that only show up close, so the dye does the talking.
def pat_linen(d, w, y0, y1):
    for k, y in enumerate(range(y0 + 3, y1, 4)):                  # slubs: short thicker threads in the weave
        for x in range((k * 37) % 53, w, 53):
            d.line([x, y, x + 9 + (k * 7) % 12, y], fill=BASE, width=1)


def pat_twill(d, w, y0, y1):
    for x in range(-(y1 - y0), w, 5):
        d.line([x, y1, x + (y1 - y0), y0], fill=SHADE, width=1)


def pat_cord(d, w, y0, y1):
    for x in range(0, w, 4):
        d.line([x, y0, x, y1], fill=DEEP, width=1)


def pat_canvas(d, w, y0, y1):
    for x in range(0, w, 128):                                    # felled seams: two lines of stitches
        for at in (x - 3, x + 3):
            for y in range(y0, y1, 6):
                d.line([at, y, at, y + 3], fill=DEEP, width=1)


PATTERNS = {"linen": pat_linen, "twill": pat_twill, "cord": pat_cord, "canvas": pat_canvas, "rings": pat_rings, "scales": pat_scales, "stripes": pat_stripes, "brocade": pat_brocade, "runes": pat_runes,
            "panels": pat_panels, "tatters": pat_tatters, "fur": pat_fur, "folds": pat_folds, "wraps": pat_wraps, "quilt": quilt,
            "lamellar": pat_lamellar, "brig": pat_brig, "plain": pat_plain}


def fur_edge(d, w, y, fill=LIGHT, depth=9):
    """A ruff of fur: a row of pale tufts."""
    for x in range(-4, w, 8):
        d.polygon([(x, y), (x + 8, y), (x + 5, y + depth), (x + 2, y + depth - 3)], fill=fill, outline=LINE)


def jag_edge(d, w, y, bottom=128):
    """A torn hem: bites of nothing cut into the cloth."""
    for x in range(0, w, 14):
        d.polygon([(x, bottom), (x + 7, y + (x * 3) % 9), (x + 14, bottom)], fill=CLEAR)


GOLD, BONE, BLOOD, INK = (206, 170, 92), (226, 216, 196), (132, 36, 34), (34, 30, 32)


def emblem(d, kind, cx, cy, colour):
    """A faction's mark, about 30 px across, stitched on the chest or back."""
    c = colour
    if kind == "road":            # the Gilded Path: a ring with the road through it
        d.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], outline=c, width=3)
        d.line([cx, cy - 18, cx, cy + 18], fill=c, width=3)
    elif kind == "flame":
        d.polygon([(cx, cy - 16), (cx + 9, cy + 2), (cx + 5, cy + 13), (cx - 5, cy + 13), (cx - 9, cy + 2)], fill=c, outline=LINE)
        d.polygon([(cx, cy - 4), (cx + 4, cy + 6), (cx, cy + 11), (cx - 4, cy + 6)], fill=LINE)
    elif kind == "eye":
        d.polygon([(cx - 16, cy), (cx, cy - 9), (cx + 16, cy), (cx, cy + 9)], outline=c, fill=INK)
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=c)
    elif kind == "eyeblade":      # the Shuddering Order: the eye, and the sword through it
        emblem(d, "eye", cx, cy, c)
        d.line([cx, cy - 18, cx, cy + 18], fill=PLATE, width=3)
        d.line([cx - 6, cy - 11, cx + 6, cy - 11], fill=PLATE, width=2)
    elif kind == "wail":          # the Echo's Wail: an open mouth
        d.ellipse([cx - 9, cy - 15, cx + 9, cy + 15], fill=INK, outline=c, width=3)
        for x in (-5, 0, 5):
            d.line([cx + x, cy - 13, cx + x, cy - 8], fill=c, width=2)
    elif kind == "grape":
        for row, n in enumerate((3, 2, 1)):
            for i in range(n):
                x, y = cx + (i - (n - 1) / 2) * 9, cy - 4 + row * 8
                d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=c, outline=LINE)
        d.line([cx, cy - 9, cx + 4, cy - 17], fill=c, width=2)
    elif kind == "blade":
        d.polygon([(cx, cy - 18), (cx + 4, cy + 8), (cx - 4, cy + 8)], fill=PLATE, outline=LINE)
        d.line([cx - 9, cy + 8, cx + 9, cy + 8], fill=c, width=3)
        d.line([cx, cy + 8, cx, cy + 17], fill=c, width=3)
    elif kind == "claw":
        for x in (-9, 0, 9):
            d.line([cx + x - 4, cy - 15, cx + x + 4, cy + 15], fill=c, width=4)
    elif kind == "gear":
        d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], outline=c, width=4)
        for k in range(8):
            ang = k * np.pi / 4
            d.line([cx + 11 * np.cos(ang), cy + 11 * np.sin(ang), cx + 16 * np.cos(ang), cy + 16 * np.sin(ang)], fill=c, width=4)
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=c)
    elif kind == "coin":
        d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=c, outline=LINE, width=2)
        d.rectangle([cx - 4, cy - 4, cx + 4, cy + 4], outline=LINE, width=2)
    elif kind == "leaf":
        d.polygon([(cx, cy - 16), (cx + 10, cy), (cx, cy + 16), (cx - 10, cy)], fill=c, outline=LINE)
        d.line([cx, cy - 12, cx, cy + 18], fill=LINE, width=1)
    elif kind == "ribs":          # leviathan ribs, sewn across the chest
        d.line([cx, cy - 20, cx, cy + 22], fill=c, width=4)
        for i, y in enumerate(range(-16, 20, 9)):
            reach = 30 - abs(i - 1.5) * 5
            d.arc([cx - reach, cy + y - 6, cx + reach, cy + y + 10], 180, 360, fill=c, width=3)
    elif kind == "bolt":
        d.polygon([(cx + 4, cy - 18), (cx - 8, cy + 2), (cx - 1, cy + 2), (cx - 5, cy + 18), (cx + 9, cy - 4), (cx + 1, cy - 4)], fill=c, outline=LINE)
    elif kind == "hand":          # a handprint in ash
        d.ellipse([cx - 9, cy - 4, cx + 9, cy + 16], fill=c)
        for i, x in enumerate((-9, -4, 1, 6)):
            d.rectangle([cx + x, cy - 18 + abs(i - 1.5) * 3, cx + x + 3, cy], fill=c)
        d.polygon([(cx + 8, cy + 2), (cx + 16, cy - 4), (cx + 17, cy), (cx + 9, cy + 9)], fill=c)
    elif kind == "bloom":         # Amaria: six petals round an eye
        for k in range(6):
            ang = k * np.pi / 3
            x, y = cx + 10 * np.cos(ang), cy + 10 * np.sin(ang)
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=c, outline=LINE)
        d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=INK)
    elif kind == "wave":
        for y in (-8, 0, 8):
            d.line([(cx - 18 + i * 6, cy + y + (3 if i % 2 else -3)) for i in range(7)], fill=c, width=3)
    elif kind == "root":          # Tyrraxiel's shamans paint Vore's root down the body
        d.line([cx, cy - 22, cx - 3, cy - 6, cx + 2, cy + 8, cx, cy + 26], fill=c, width=4)
        for y, dx in ((-10, -14), (-2, 13), (8, -12), (16, 10)):
            d.line([cx, cy + y, cx + dx, cy + y + 9], fill=c, width=3)
    elif kind == "fang":
        for x in (-7, 7):
            d.polygon([(cx + x - 5, cy - 12), (cx + x + 5, cy - 12), (cx + x, cy + 14)], fill=c, outline=LINE)
        d.line([cx - 16, cy - 13, cx + 16, cy - 13], fill=c, width=3)
    elif kind == "scales":        # a balance: beam, post and two pans
        d.line([cx, cy - 14, cx, cy + 16], fill=c, width=3)
        d.line([cx - 15, cy - 10, cx + 15, cy - 10], fill=c, width=3)
        for x in (-15, 15):
            d.line([cx + x, cy - 10, cx + x, cy + 2], fill=c, width=1)
            d.chord([cx + x - 8, cy - 6, cx + x + 8, cy + 8], 0, 180, fill=c)
        d.line([cx - 7, cy + 16, cx + 7, cy + 16], fill=c, width=3)
    elif kind == "book":
        d.polygon([(cx - 16, cy - 10), (cx, cy - 6), (cx, cy + 12), (cx - 16, cy + 8)], fill=c, outline=LINE)
        d.polygon([(cx + 16, cy - 10), (cx, cy - 6), (cx, cy + 12), (cx + 16, cy + 8)], fill=c, outline=LINE)
        for y in (-3, 2):
            d.line([cx - 12, cy + y, cx - 4, cy + y + 2], fill=LINE)
            d.line([cx + 12, cy + y, cx + 4, cy + y + 2], fill=LINE)
    elif kind == "drop":
        d.polygon([(cx, cy - 17), (cx + 9, cy + 3), (cx - 9, cy + 3)], fill=c)
        d.ellipse([cx - 10, cy - 6, cx + 10, cy + 14], fill=c)
        d.ellipse([cx - 5, cy + 1, cx - 1, cy + 6], fill=LIGHT)
    elif kind == "goblet":
        d.chord([cx - 11, cy - 22, cx + 11, cy + 2], 0, 180, fill=c, outline=LINE)
        d.line([cx - 11, cy - 10, cx + 11, cy - 10], fill=c, width=3)
        d.line([cx, cy + 2, cx, cy + 13], fill=c, width=3)
        d.line([cx - 8, cy + 14, cx + 8, cy + 14], fill=c, width=3)
    elif kind == "anchor":
        d.line([cx, cy - 14, cx, cy + 14], fill=c, width=3)
        d.line([cx - 8, cy - 8, cx + 8, cy - 8], fill=c, width=3)
        d.ellipse([cx - 4, cy - 20, cx + 4, cy - 12], outline=c, width=2)
        d.arc([cx - 14, cy - 6, cx + 14, cy + 16], 0, 180, fill=c, width=3)
    elif kind == "lens":          # the naturalist's glass
        d.ellipse([cx - 12, cy - 15, cx + 8, cy + 5], outline=c, width=3)
        d.line([cx + 5, cy + 3, cx + 15, cy + 16], fill=c, width=4)
    elif kind == "harpoon":       # the Titan Houses were each founded on a leviathan kill
        d.line([cx - 14, cy + 16, cx + 12, cy - 14], fill=c, width=3)
        d.polygon([(cx + 16, cy - 19), (cx + 4, cy - 14), (cx + 12, cy - 6)], fill=c, outline=LINE)
        d.line([cx - 4, cy + 12, cx - 12, cy + 6], fill=c, width=2)
    elif kind == "crown":         # the Kairos rebellion: the lich's crown, broken
        d.line([cx - 14, cy + 8, cx - 14, cy - 6, cx - 7, cy + 2, cx - 2, cy - 12], fill=c, width=3)
        d.line([cx + 4, cy - 9, cx + 8, cy + 2, cx + 14, cy - 6, cx + 14, cy + 8], fill=c, width=3)
        d.line([cx - 14, cy + 8, cx - 3, cy + 8], fill=c, width=3)
        d.line([cx + 3, cy + 10, cx + 14, cy + 10], fill=c, width=3)


def dyed(tone, dye):
    return tuple(int(tone[k] * dye[k] / 255) for k in range(3))


def garment(spec):
    """Paints one shirt. A spec with a "dye" carries its own colours (lore pieces): the cloth tones are
    dyed while it is painted, and the game leaves the sheet untinted."""
    global LIGHT, BASE, SHADE, DEEP
    keep = (LIGHT, BASE, SHADE, DEEP)
    dye = spec.get("dye")
    if dye:
        LIGHT, BASE, SHADE, DEEP = (dyed(tone, dye) for tone in keep)
        spec = dict(spec)
        for key in ("fill", "trim"):
            if spec.get(key) in ("LIGHT", "BASE", "SHADE", "DEEP"):
                spec[key] = {"LIGHT": LIGHT, "BASE": BASE, "SHADE": SHADE, "DEEP": DEEP}[spec[key]]
            elif key == "trim" and key not in spec:
                spec[key] = dyed(keep[3], spec.get("dye2", dye))
    try:
        return paint_garment(spec)
    finally:
        LIGHT, BASE, SHADE, DEEP = keep


def paint_garment(spec):
    """Paints one shirt from a spec: fill, pattern, neck, front, hem, sleeve, trim."""
    sheet = Image.new("RGBA", (W, H), CLEAR)
    fill, trim = spec.get("fill", BASE), spec.get("trim", DEEP)
    pattern = PATTERNS[spec.get("pattern", "folds")]
    top = 0 if spec.get("cover", "full") == "full" else 34       # "chest": the shoulders stay bare
    KIND[0] = spec.get("finish", "cloth")
    image, d = strip(384, fill=fill)
    pattern(d, 384, 8, 104)
    face_shading(d, [128, 64, 128, 64])
    hem = spec.get("hem", "band")
    if hem == "band":
        band(d, 384, 104, 127, trim)
        zigzag(d, 384, 113, step=8, height=5, fill=spec.get("stitch", LINE))
    elif hem == "fur":
        fur_edge(d, 384, 108, depth=14)
    elif hem == "torn":
        jag_edge(d, 384, 104)
    elif hem == "dags":
        for x in range(0, 384, 16):
            d.polygon([(x, 104), (x + 16, 104), (x + 8, 127)], fill=trim, outline=LINE)
        d.rectangle([0, 105, 384, 128], fill=CLEAR) if False else None
    neck = spec.get("neck", "round")
    if neck == "laced":
        d.polygon([(48, 0), (80, 0), (64, 46)], fill=CLEAR)
        d.line([(48, 0), (64, 46), (80, 0)], fill=LINE, width=3)
        for y in (10, 20, 30):
            half = 13 - y // 3
            d.line([64 - half, y, 64 + half, y + 6], fill=LEATHER_DARK, width=2)
            d.line([64 + half, y, 64 - half, y + 6], fill=LEATHER_DARK, width=2)
    elif neck == "round":
        d.pieslice([44, -18, 84, 18], 0, 180, fill=CLEAR)
        d.arc([42, -20, 86, 20], 0, 180, fill=LINE, width=3)
        band(d, 384, 0, 4, trim, outline=False)
        d.rectangle([47, 0, 81, 4], fill=CLEAR)
    elif neck == "wrap":
        d.polygon([(40, 0), (88, 0), (60, 40)], fill=CLEAR)
        d.line([(88, 0), (20, 104)], fill=LINE, width=3)          # the front crosses over, right on left
        d.line([(92, 0), (26, 104)], fill=trim, width=6)
        d.line([(40, 0), (60, 40)], fill=trim, width=6)
    elif neck == "collar":
        band(d, 384, 0, 10, trim)
    elif neck == "fur":
        fur_edge(d, 384, 0, depth=12)
    front = spec.get("front")
    if front == "toggles":
        d.rectangle([54, 10, 74, 104], fill=SHADE, outline=LINE)
        for y in (20, 40, 60, 80):
            d.rectangle([46, y, 82, y + 6], fill=LEATHER_DARK, outline=LINE)
            d.rectangle([61, y + 1, 67, y + 5], fill=BRASS)
    elif front == "points":                                       # arming points: pairs of laces to tie plate to
        d.line([64, 10, 64, 104], fill=LINE, width=2)
        for y in range(18, 100, 12):
            d.rectangle([59, y, 61, y + 3], fill=BRASS)
            d.rectangle([67, y, 69, y + 3], fill=BRASS)
        for x in (12, 116, 204, 308):
            d.line([x, 12, x - 3, 26], fill=LEATHER, width=2)
            d.line([x + 4, 12, x + 7, 26], fill=LEATHER, width=2)
    elif front == "belt":
        band(d, 384, 84, 96, LEATHER)
        d.rectangle([56, 82, 72, 98], fill=BRASS, outline=LINE)
        d.rectangle([60, 86, 68, 94], fill=LEATHER_DARK)
    elif front == "sash":
        band(d, 384, 80, 98, trim)
        d.polygon([(30, 98), (44, 98), (40, 124), (28, 120)], fill=trim, outline=LINE)
    elif front == "strap":                                        # a baldric from the right shoulder to the left hip
        d.line([(100, 0), (10, 104)], fill=LEATHER, width=9)
        d.line([(200, 0), (310, 104)], fill=LEATHER, width=9)
        d.rectangle([48, 44, 58, 54], fill=BRASS, outline=LINE)
    if spec.get("plates") == "harness":                           # breast and back plate over the cloth or mail
        band(d, 384, 0, 9, PLATE)
        plate(d, 14, 11, 114, 74, ridge=True)
        d.arc([20, 2, 62, 44], 20, 110, fill=PLATE_SH, width=2)   # the swell of the chest, either side of the ridge
        d.arc([66, 2, 108, 44], 70, 160, fill=PLATE_SH, width=2)
        lames(d, 20, 108, 74, 104, 3)
        plate(d, 206, 11, 306, 68, ridge=True)
        lames(d, 212, 300, 68, 104, 3)
        for x0 in (128, 320):                                     # side straps hold the two halves together
            strap(d, x0 + 2, x0 + 62, 30)
            strap(d, x0 + 2, x0 + 62, 60)
        lames(d, 0, 384, 106, 127, 2)
    if spec.get("emblem"):
        d_colour = spec.get("emblem_colour", GOLD)
        emblem(d, spec["emblem"], 64 if spec.get("front") not in ("toggles", "points") else 96, spec.get("emblem_y", 52), d_colour)
        if spec.get("emblem_back", True):
            emblem(d, spec["emblem"], 256, 50, d_colour)
    if top:
        d.rectangle([0, 0, 384, top - 1], fill=CLEAR)
        d.line([0, top, 384, top], fill=LINE, width=2)
    put(sheet, TORSO, TORSO_WRAP, image)
    if not top: shoulder(sheet, TORSO["up"], cloth_patch(128, 64, fill, pattern), trim, seam=False)
    cap(sheet, TORSO["down"], DEEP)

    sleeve = spec.get("sleeve", "long")
    if sleeve != "bare":
        image, d = strip(256, fill=fill)
        cuff = 128 - HAND_PX
        if sleeve == "wraps":                                     # bare arm, bound forearm
            d.rectangle([0, 0, 256, 128], fill=CLEAR)
            image2, d2 = strip(256, fill=LIGHT)
            pat_wraps(d2, 256, 0, 128)
            face_shading(d2, [64] * 4)
            image.paste(image2.crop((0, 62, 256, cuff)), (0, 62))
            d.line([0, 62, 256, 62], fill=LINE, width=2)
        else:
            pattern(d, 256, 12, cuff - 12)
            face_shading(d, [64] * 4)
            band(d, 256, 0, 12, trim)
            end = cuff if sleeve == "long" else 46
            if spec.get("cuff") == "fur":
                fur_edge(d, 256, end - 12, depth=12)
            else:
                band(d, 256, end - 12, end, trim)
                if spec.get("studs"):
                    for x in range(10, 256, 20):
                        d.rectangle([x, end - 8, x + 3, end - 5], fill=BRASS)
            arm = spec.get("arm")
            if arm == "harness":                                  # pauldron, elbow cop, vambrace
                lames(d, 0, 256, 0, 36, 3)
                plate(d, 0, 50, 256, 66, rivets=False)
                for x in range(32, 256, 64):
                    d.ellipse([x - 9, 47, x + 9, 69], fill=PLATE, outline=LINE, width=2)
                    d.ellipse([x - 4, 52, x + 2, 58], fill=PLATE_HI)
                for x in range(0, 256, 64):
                    plate(d, x, 72, x + 63, cuff, ridge=True)
            elif arm == "splints":                                # strips of steel riveted down the forearm
                for x in range(4, 256, 16):
                    plate(d, x, 66, x + 9, cuff - 2, rivets=False)
                    rivet(d, x + 5, 70)
                    rivet(d, x + 5, cuff - 7)
                strap(d, 0, 256, 78)
            d.rectangle([0, end + 1, 256, 128], fill=CLEAR)
        for rects in (LIMB_R, LIMB_L):
            put(sheet, rects, LIMB_WRAP, image)
            if sleeve != "wraps": shoulder(sheet, rects["up"], cloth_patch(64, 64, fill, pattern), trim)
    return sheet


IRON, DARK = (206, 208, 212), (168, 164, 160)
WARDROBE = {
    "WoolTunic": dict(pattern="folds", neck="round", front="belt", sleeve="short"),
    "PilgrimWrap": dict(pattern="folds", neck="wrap", front="sash", trim=SHADE),
    "LeatherJack": dict(pattern="panels", neck="collar", front="toggles", trim=LEATHER_DARK, fill=SHADE, studs=True),
    "MailShirt": dict(pattern="rings", neck="round", fill=IRON, trim=LEATHER, hem="dags", sleeve="short"),
    "ArmingDoublet": dict(pattern="quilt", neck="collar", front="points", trim=LEATHER, studs=True),
    "Wardweave": dict(pattern="runes", neck="laced", trim=SHADE, stitch=BRASS),
    "FighterWraps": dict(pattern="wraps", cover="chest", sleeve="wraps", hem="none", fill=LIGHT),
    "DeckhandStripes": dict(pattern="stripes", neck="round", sleeve="short", trim=DEEP, fill=LIGHT),
    "Brocade": dict(pattern="brocade", neck="collar", front="sash", trim=BRASS, studs=True),
    "Shroud": dict(pattern="tatters", neck="laced", hem="torn", fill=DARK, trim=DEEP),
    "ScaleVest": dict(pattern="scales", neck="collar", sleeve="bare", trim=LEATHER, front="strap"),
    "FurTunic": dict(pattern="fur", neck="fur", hem="fur", cuff="fur", front="belt", trim=LEATHER),
}

WARDROBE.update({
    "MailHauberk": dict(pattern="rings", neck="round", fill=IRON, trim=LEATHER, hem="dags", finish="mail"),
    "Brigandine": dict(pattern="brig", neck="collar", front="belt", trim=LEATHER, fill=SHADE, studs=True),
    "PlateHarness": dict(pattern="rings", neck="collar", fill=IRON, trim=PLATE, hem="none", plates="harness", arm="harness", finish="plate"),
    "LamellarCorselet": dict(pattern="lamellar", neck="collar", front="sash", fill=IRON, trim=LEATHER, sleeve="short", finish="plate"),
    "SplintedGambeson": dict(pattern="quilt", neck="collar", front="belt", trim=LEATHER, arm="splints"),
})
WARDROBE["MailShirt"]["finish"] = "mail"
WARDROBE["ScaleVest"]["finish"] = "mail"


LORE = {
    "ViaticCoat": dict(dye=(168, 138, 88), pattern="folds", neck="collar", front="sash", trim=GOLD, emblem="road"),
    "InquisitorCassock": dict(dye=(52, 44, 48), dye2=(150, 40, 40), pattern="plain", neck="collar", front="toggles", emblem="flame", emblem_colour=(206, 120, 52)),
    "VigilShirt": dict(dye=(160, 160, 166), pattern="folds", neck="laced", emblem="eye", emblem_colour=(196, 196, 204), emblem_back=False),
    "ShudderingCoat": dict(dye=(70, 82, 104), pattern="quilt", neck="collar", front="points", trim=LEATHER, studs=True, emblem="eyeblade", emblem_colour=BONE),
    "WailRags": dict(dye=(66, 50, 78), pattern="tatters", neck="laced", hem="torn", emblem="wail", emblem_colour=BONE, emblem_y=70),
    "SangiovessaDoublet": dict(dye=(110, 30, 44), pattern="brocade", neck="collar", front="sash", trim=GOLD, studs=True, emblem="grape", emblem_y=44),
    "SyrahvorraJack": dict(dye=(84, 52, 72), pattern="panels", neck="collar", front="strap", trim=LEATHER_DARK, studs=True, emblem="blade", emblem_colour=GOLD, emblem_back=True),
    "BelethHides": dict(dye=(128, 100, 74), pattern="fur", neck="fur", hem="fur", cuff="fur", sleeve="short", trim=LEATHER, emblem="claw", emblem_colour=BLOOD),
    "AesirWeave": dict(dye=(96, 120, 146), pattern="runes", neck="collar", trim=PLATE, stitch=PLATE, emblem="gear", emblem_colour=PLATE, emblem_y=64),
    "GuildLivery": dict(dye=(40, 96, 100), pattern="brocade", neck="collar", front="belt", trim=GOLD, emblem="coin", emblem_y=44),
    "GreenGuildSmock": dict(dye=(88, 122, 72), pattern="folds", neck="round", front="belt", sleeve="short", emblem="leaf", emblem_colour=(190, 200, 120), emblem_y=46),
    "SwampbornWrap": dict(dye=(86, 96, 70), pattern="tatters", neck="wrap", front="sash", hem="torn", sleeve="wraps"),
    "ShipwrightRig": dict(dye=(110, 100, 92), pattern="panels", neck="round", trim=LEATHER_DARK, sleeve="short", emblem="ribs", emblem_colour=BONE, emblem_y=50),
    "StormwallOilskin": dict(dye=(76, 92, 104), pattern="plain", neck="collar", front="toggles", trim=LEATHER_DARK, emblem="bolt", emblem_colour=(226, 214, 130)),
    "AshMournerShift": dict(dye=(150, 146, 140), pattern="tatters", neck="round", hem="torn", emblem="hand", emblem_colour=(54, 50, 50), emblem_y=56),
    "ShamanBindings": dict(dye=(196, 182, 160), pattern="wraps", cover="chest", sleeve="wraps", hem="none", fill="LIGHT", emblem="root", emblem_colour=BLOOD, emblem_y=74),
    "RebelCoat": dict(dye=(104, 92, 80), pattern="tatters", neck="collar", front="belt", trim=LEATHER, emblem="crown", emblem_colour=(196, 160, 90), emblem_back=True, emblem_y=44),
    "ValleyVestment": dict(dye=(150, 70, 110), pattern="brocade", neck="wrap", front="sash", hem="torn", trim=(206, 150, 170), emblem="bloom", emblem_colour=(236, 190, 206), emblem_y=58),
    "Tidecloth": dict(dye=(40, 96, 110), pattern="scales", neck="round", front="sash", trim=(150, 200, 200), sleeve="short", emblem="wave", emblem_colour=(190, 226, 220), emblem_y=40, finish="mail"),
    "Emberwrap": dict(dye=(150, 84, 44), pattern="folds", neck="wrap", front="sash", trim=(60, 40, 36), emblem="flame", emblem_colour=(240, 170, 70), emblem_back=True, emblem_y=64),
}
LORE.update({
    "AglioneroDoublet": dict(dye=(46, 34, 40), dye2=(140, 30, 34), pattern="brocade", neck="collar", front="sash", studs=True, emblem="fang", emblem_colour=BONE, emblem_y=44),
    "BarolerisCoat": dict(dye=(120, 60, 50), pattern="plain", neck="collar", front="toggles", trim=LEATHER_DARK, emblem="scales", emblem_colour=GOLD),
    "AmarantisRobe": dict(dye=(142, 56, 96), pattern="folds", neck="wrap", front="sash", trim=GOLD, emblem="book", emblem_colour=BONE, emblem_y=62),
    "BrunelciaVest": dict(dye=(96, 50, 40), pattern="quilt", neck="collar", front="belt", trim=LEATHER_DARK, sleeve="short", emblem="goblet", emblem_colour=GOLD, emblem_y=50),
    "MontefalcorTunic": dict(dye=(132, 70, 54), pattern="folds", neck="round", front="belt", sleeve="short", emblem="leaf", emblem_colour=GOLD, emblem_y=46),
    "NebbiarnoHabit": dict(dye=(112, 104, 124), pattern="runes", neck="laced", stitch=BLOOD, emblem="drop", emblem_colour=BLOOD, emblem_y=70, emblem_back=True),
    "MalbecariSilks": dict(dye=(84, 44, 110), pattern="stripes", neck="wrap", front="sash", trim=GOLD, fill="LIGHT", emblem="goblet", emblem_colour=GOLD, emblem_y=64),
    "TempranissioCoat": dict(dye=(150, 40, 48), pattern="panels", neck="collar", front="belt", trim=LEATHER, studs=True, emblem="gear", emblem_colour=GOLD, emblem_y=46),
    "LevitharCoat": dict(dye=(52, 62, 70), pattern="panels", neck="collar", front="strap", trim=BONE, studs=True, emblem="harpoon", emblem_colour=BONE),
    "NoNameWaistcoat": dict(dye=(72, 70, 74), pattern="stripes", neck="collar", front="toggles", sleeve="short", trim=INK),
    "CaptainsCoat": dict(dye=(44, 58, 92), pattern="plain", neck="collar", front="toggles", trim=GOLD, studs=True, emblem="anchor", emblem_colour=GOLD),
    "NaturalistCoat": dict(dye=(160, 138, 104), pattern="panels", neck="collar", front="belt", trim=LEATHER, emblem="lens", emblem_colour=INK, emblem_y=46),
})
WARDROBE.update(LORE)


def leggings(spec):
    """Paints one pair of legs. A spec with a "dye" carries its own colours, as a lore shirt does."""
    global LIGHT, BASE, SHADE, DEEP
    keep = (LIGHT, BASE, SHADE, DEEP)
    dye = spec.get("dye")
    if dye:
        LIGHT, BASE, SHADE, DEEP = (dyed(tone, dye) for tone in keep)
        spec = dict(spec)
        spec["fill"] = {"LIGHT": LIGHT, "BASE": BASE, "SHADE": SHADE, "DEEP": DEEP}[spec.get("fill", "SHADE")]
        spec.setdefault("trim", dyed(keep[3], spec.get("dye2", dye)))
    try:
        return paint_leggings(spec)
    finally:
        LIGHT, BASE, SHADE, DEEP = keep


def paint_leggings(spec):
    """Paints one pair of legs from a spec: fill, pattern, knee, shin, plates."""
    sheet = Image.new("RGBA", (W, H), CLEAR)
    fill, trim = spec.get("fill", SHADE), spec.get("trim", DEEP)
    pattern = PATTERNS[spec.get("pattern", "plain")]
    KIND[0] = spec.get("finish", "cloth")
    plates = spec.get("plates")
    image, d = strip(384, fill=fill)
    top = 128 - WAIST_PX
    pattern(d, 384, top, 128)
    band(d, 384, top, top + 10, trim)
    if plates == "harness":                                       # tassets hang from the belt, front and back
        for x in (4, 68, 196, 260):
            plate(d, x, top + 12, x + 56, 127)
    d.rectangle([0, 0, 384, top - 1], fill=CLEAR)
    put(sheet, TORSO, TORSO_WRAP, image)
    cap(sheet, TORSO["down"], DEEP)

    image, d = strip(256, fill=fill)
    hem = 128 - FOOT_PX
    pattern(d, 256, 0, 128)
    if plates == "harness":                                       # cuisse, poleyn, greave, sabaton
        for x in (0, 64, 192):
            plate(d, x + 2, 3, x + 61, 44, ridge=(x == 0))
        strap(d, 128, 192, 12)
        strap(d, 128, 192, 30)
        plate(d, 0, 46, 256, 68, rivets=False)
        d.ellipse([16, 42, 48, 72], fill=PLATE, outline=LINE, width=2)
        d.ellipse([24, 48, 34, 58], fill=PLATE_HI)
        d.polygon([(64, 50), (84, 57), (64, 64)], fill=PLATE, outline=LINE)      # the wings of the knee
        d.polygon([(256, 50), (236, 57), (256, 64)], fill=PLATE, outline=LINE)
        for x in range(0, 256, 64):
            plate(d, x, 70, x + 63, hem, ridge=(x == 0))
        strap(d, 128, 192, 82)
        lames(d, 0, 256, hem, 127, 2)
    else:
        if spec.get("knee") == "cop":                             # a steel knee cup on a leather strap
            strap(d, 64, 256, 54)
            d.ellipse([14, 42, 50, 72], fill=PLATE, outline=LINE, width=2)
            d.ellipse([22, 48, 32, 58], fill=PLATE_HI)
        elif spec.get("knee") == "patch":
            d.rectangle([14, 44, 50, 74], fill=BASE, outline=LINE, width=2)
            for x, y in ((19, 49), (45, 49), (19, 69), (45, 69)):
                cross_stitch(d, x, y, 2)
        shin = spec.get("shin")
        if shin == "splints":
            for x in range(4, 256, 16):
                plate(d, x, 76, x + 9, hem - 2, rivets=False)
                rivet(d, x + 5, 80)
                rivet(d, x + 5, hem - 7)
            strap(d, 0, 256, 92)
        elif shin == "band":
            band(d, 256, hem - 12, hem, trim)
        elif shin == "garters":
            band(d, 256, hem - 34, hem, DEEP)
            for x in range(-34, 256, 32):
                d.line([x, hem - 32, x + 34, hem - 2], fill=LEATHER, width=4)
                d.line([x + 34, hem - 32, x, hem - 2], fill=LEATHER, width=4)
        elif shin == "rolled":                                    # turned up twice, the paler wrong side out
            band(d, 256, hem - 20, hem - 9, LIGHT)
            band(d, 256, hem - 10, hem, BASE)
        elif shin == "hem":                                       # a turned hem and its stitches
            d.line([0, hem - 9, 256, hem - 9], fill=DEEP, width=1)
            d.line([0, hem, 256, hem], fill=LINE, width=2)
        elif shin == "buttoned":                                  # a slit at the outside of the ankle, three horn buttons
            d.line([0, hem, 256, hem], fill=LINE, width=2)
            d.line([96, hem - 26, 96, hem], fill=LINE, width=2)
            for y in (hem - 22, hem - 14, hem - 6):
                d.ellipse([99, y - 2, 103, y + 2], fill=BRASS, outline=LINE)
        elif shin == "tied":                                      # gathered at the ankle with a cord
            band(d, 256, hem - 16, hem - 12, DEEP, outline=False)
            for x in range(4, 256, 11):
                d.line([x, hem - 12, x - 2, hem], fill=SHADE, width=2)
                d.line([x, hem - 16, x + 1, hem - 25], fill=SHADE, width=2)
        if spec.get("knee") == "double":                          # the same cloth laid double where it wears through first
            d.rounded_rectangle([5, 34, 58, 84], 5, outline=DEEP, width=2)
        d.line([128, 0, 128, 72], fill=LINE, width=1)             # outer seam
        d.rectangle([0, hem + 1, 256, 128], fill=CLEAR)
    for rects in (LIMB_R, LIMB_L):
        put(sheet, rects, LIMB_WRAP, image)
        cap(sheet, rects["up"], trim)
        if plates == "harness":
            cap(sheet, rects["down"], PLATE_SH)
    return sheet


LORE_LEGS = {
    "ViaticBreeches": dict(dye=(150, 122, 80), pattern="folds", knee="patch", shin="garters"),
    "InquisitorHose": dict(dye=(50, 44, 48), dye2=(150, 40, 40), pattern="plain", shin="band"),
    "VessinaHose": dict(dye=(96, 30, 42), pattern="brocade", shin="band", trim=GOLD),
    "BelethLegwraps": dict(dye=(118, 92, 68), pattern="fur", shin="garters", trim=LEATHER),
    "DeckSlops": dict(dye=(170, 176, 186), pattern="stripes", fill="LIGHT", shin="band"),
    "AshLegBindings": dict(dye=(146, 142, 136), pattern="wraps", fill="LIGHT", shin="band"),
    "AesirGreaveweave": dict(dye=(90, 112, 138), pattern="runes", shin="splints", knee="cop", trim=PLATE, finish="mail"),
    "SwampbornLegwraps": dict(dye=(82, 92, 66), pattern="tatters", shin="garters"),
}

LEGWEAR = {
    "PaddedHose": dict(pattern="quilt", fill=BASE, trim=LEATHER, shin="band"),
    "LeatherBreeches": dict(pattern="panels", fill=SHADE, trim=LEATHER_DARK, knee="patch", shin="garters"),
    "SplintedLeggings": dict(pattern="panels", fill=SHADE, trim=LEATHER_DARK, knee="cop", shin="splints"),
    "MailChausses": dict(pattern="rings", fill=IRON, trim=LEATHER, shin="band", finish="mail"),
    "PlatedLegs": dict(pattern="rings", fill=IRON, trim=LEATHER, plates="harness", finish="plate"),
}


def cloth_sheet(paint):
    def run():
        KIND[0] = "cloth"
        return paint()
    return run


SHEETS = {"LinenShirt": cloth_sheet(linen_shirt), "QuiltedShirt": cloth_sheet(quilted_shirt), "ClothTrousers": cloth_sheet(trousers)}
for _name, _spec in WARDROBE.items():
    SHEETS[_name] = (lambda spec=_spec: garment(spec))
PLAIN_LEGS = {
    "PlainLinen": dict(pattern="linen", fill=LIGHT, trim=BASE, shin="tied"),
    "PlainWool": dict(pattern="twill", fill=BASE, trim=SHADE, shin="buttoned"),
    "PlainCord": dict(pattern="cord", fill=BASE, trim=SHADE, shin="hem"),
    "PlainCanvas": dict(pattern="canvas", fill=BASE, trim=SHADE, knee="double", shin="rolled"),
}

LEGWEAR.update(LORE_LEGS)
LEGWEAR.update(PLAIN_LEGS)  # last, so the painted noise of the older sheets stays as it was uploaded
for _name, _spec in LEGWEAR.items():
    SHEETS[_name] = (lambda spec=_spec: leggings(spec))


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
    return body.resize((int(256 * scale), int(330 * scale)), Image.BICUBIC)


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    sheets = {name: paint() for name, paint in SHEETS.items()}
    for name, sheet in sheets.items():
        sheet.save(out / f"{name}.png")
    if "--preview" in sys.argv:
        wool = (96, 84, 72)
        dyes = {'LinenShirt': (176, 166, 146), 'QuiltedShirt': (150, 128, 96), 'WoolTunic': (92, 100, 78), 'PilgrimWrap': (160, 150, 136), 'LeatherJack': (118, 86, 62), 'MailShirt': (124, 128, 134), 'ArmingDoublet': (118, 46, 44), 'Wardweave': (70, 84, 106), 'FighterWraps': (188, 178, 160), 'DeckhandStripes': (150, 156, 164), 'Brocade': (96, 34, 46), 'Shroud': (62, 58, 70), 'ScaleVest': (84, 106, 92), 'FurTunic': (126, 102, 80)}
        dyes.update({"MailHauberk": (128, 132, 138), "Brigandine": (92, 44, 42), "PlateHarness": (150, 154, 160),
                     "LamellarCorselet": (138, 132, 122), "SplintedGambeson": (120, 104, 82)})
        leg_dyes = {"ClothTrousers": wool, "PaddedHose": (140, 122, 96), "LeatherBreeches": (104, 78, 58),
                    "SplintedLeggings": (110, 88, 70), "MailChausses": (128, 132, 138), "PlatedLegs": (150, 154, 160)}
        legs_for = {"MailHauberk": "MailChausses", "MailShirt": "MailChausses", "PlateHarness": "PlatedLegs",
                    "Brigandine": "SplintedLeggings", "LamellarCorselet": "SplintedLeggings", "SplintedGambeson": "PaddedHose",
                    "LeatherJack": "LeatherBreeches", "ArmingDoublet": "PaddedHose", "FurTunic": "LeatherBreeches"}
        dyes.update({name: (255, 255, 255) for name in LORE})
        leg_dyes.update({name: (255, 255, 255) for name in LORE_LEGS})
        legs_for.update({"ViaticCoat": "ViaticBreeches", "InquisitorCassock": "InquisitorHose", "SangiovessaDoublet": "VessinaHose",
                         "AglioneroDoublet": "VessinaHose", "BelethHides": "BelethLegwraps", "CaptainsCoat": "DeckSlops",
                         "AshMournerShift": "AshLegBindings", "AesirWeave": "AesirGreaveweave", "SwampbornWrap": "SwampbornLegwraps",
                         "LevitharCoat": "DeckSlops", "ShamanBindings": "BelethLegwraps"})
        legs_for.update({"InquisitorCassock": "LeatherBreeches", "ShudderingCoat": "PaddedHose", "SyrahvorraJack": "LeatherBreeches",
                         "BelethHides": "LeatherBreeches", "AesirWeave": "SplintedLeggings", "ShipwrightRig": "LeatherBreeches"})
        only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
        names = only or [n for n in sheets if n in dyes]
        cols = min(7, len(names))
        rows = (len(names) + cols - 1) // cols
        board = Image.new("RGB", (cols * 400 + 20, rows * 520 + 20), (38, 34, 32))
        for i, name in enumerate(names):
            legs = legs_for.get(name, "ClothTrousers")
            fig = figure(sheets[name], sheets[legs], dyes[name], leg_dyes[legs], scale=1.5)
            if "--back" in sys.argv:
                fig = figure(sheets[name], sheets[legs], dyes[name], leg_dyes[legs], scale=1.5, back=True)
            board.paste(fig, (20 + (i % cols) * 400, 20 + (i // cols) * 520), fig)
        board.save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()
