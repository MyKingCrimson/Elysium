"""Shared pieces for the lore armours: bodies, faces, shoulders, limbs and surfaces that armour_legend.py and armour_realms.py build on.

Purpose: a lore set needs its own silhouette, but its coat, joints, boots and slits must fit the body like every other set's, so they live here once.
Dependencies: plate.py, armour_smith.py, armour_cuts.py, armour_hunt.py, armour_shapes.py.
Public API: look, face, skull, veil, robe, shell, mantle, shoulder, sleeve, vambrace, gauntlet, legs, boots, shingle, runes, star, fringe, tables.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_hunt as H
import armour_shapes as S
import armour_smith as A
from armour_cuts import Smith, folds, hemmed, plate, shade, stone
from armour_smith import BOX, ELBOW, FULL, GEM, GEM_DIM, KNEE, border, heading, near
from plate import Tone, disc, groove, limb, noise, panel, ribbon, ridge, rivets, roll, shard, smooth, whorl

TORSO_US = [-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180]


def look(main, deep, rim, cloth, leather, shape, relief, segs=10, flat=False, layers=None):
    """A lore set's own smith: the same fields the metals use, without a heavy set behind it."""
    return Smith({}, main, deep, rim, cloth, leather, shape, dict(relief=relief, **({"layers": layers} if layers else {})), (), (), (), flat=flat, segs=segs)


# ===================================================================================== surfaces
def shingle(c, w, h, square=1.0):
    """Overlapping round scales, w wide and h of each showing: 1 at a scale's lower edge, falling to its root."""
    best = np.zeros_like(c.x)
    for k in (0.0, 0.5):
        y = c.y / (2 * h) + k
        ly, lx = (y % 1) * 2 * h, np.abs(((c.x / w + k) % 1) - 0.5) * w
        arc = square * (w / 2 - np.sqrt(np.clip((w / 2) ** 2 - lx ** 2, 0, None)))
        best = np.maximum(best, np.where(ly > arc, 1 - 0.8 * (ly - arc) / (2 * h), 0) * smooth(0.0, 0.012, ly - arc))
    return best


def edged(relief=None, wide=0.036, high=0.022, sides="btlr"):
    return lambda c: (relief(c) if relief else 0) + border(c, wide, high, 0.014, sides)[0]


def rim_of(c, inset=0.034, sides="btlr"):
    """0..1 on the rolled rim of a plate (the band that border() raises), for painting it in another metal."""
    return smooth(inset * 1.25, inset * 1.05, border(c, inset, sides=sides)[1])


def strokes_of(c, lines, wide=0.012):
    """0..1 where a set of strokes ((x0, z0, x1, z1) in studs on the front) runs."""
    x, z = c.P[..., 0], c.P[..., 2]
    return smooth(wide, wide * 0.4, np.min([Q.stroke(x, z, *k) for k in lines], axis=0))


RUNES = {  # upright strokes in a cell one wide and two high
    0: ((0, 0, 0, 2), (0, 2, 0.8, 1.4), (0, 1.3, 0.8, 0.7)), 1: ((0, 0, 0, 2), (0, 1, 0.8, 1.8), (0, 1, 0.8, 0.2)), 2: ((0, 0, 0.4, 2), (0.4, 2, 0.8, 0)),
    3: ((0.4, 0, 0.4, 2), (0, 1.4, 0.4, 2), (0.8, 1.4, 0.4, 2)), 4: ((0, 0, 0, 2), (0.8, 0, 0.8, 2), (0, 1.4, 0.8, 0.6)), 5: ((0, 0, 0.8, 2), (0, 2, 0.8, 0)), 6: ((0.4, 0, 0.4, 2), (0, 0.6, 0.8, 1.4)),
}


def runes(c, y, high, seed=0, gap=1.9):
    """0..1 on a line of runes, its foot at height y of the plate, letters `high` studs tall."""
    s = high / 2
    k = np.floor(c.x / (s * gap)).astype(int)
    lx, ly = (c.x - k * s * gap) / s - 0.4, (c.y - y) / s
    out = np.full_like(c.x, 9.0)
    which = (k * 5 + seed + (k // 3)) % len(RUNES)
    for r, lines in RUNES.items():
        d = np.min([Q.stroke(lx, ly, *line) for line in lines], axis=0)
        out = np.where(which == r, d, out)
    return smooth(0.22, 0.10, out)


def cuneiform(c, high=0.13, seed=1):
    """0..1 on rows of pressed wedges."""
    row = np.floor(c.y / high)
    cell = np.floor(c.x / (high * 0.62) + 0.4 * row)
    lx, ly = (c.x / (high * 0.62) + 0.4 * row) % 1 - 0.5, (c.y / high) % 1 - 0.5
    kind = (cell * 7 + row * 3 + seed) % 4
    up = np.maximum(np.abs(lx) - 0.05 - 0.22 * np.clip(ly * 2.4 - 0.2, 0, 1), np.abs(ly) - 0.34)
    side = np.maximum(np.abs(ly - 0.12) - 0.05 - 0.16 * np.clip(-lx * 2.4 - 0.2, 0, 1), np.abs(lx) - 0.36)
    hook = np.maximum(np.abs(np.abs(ly) - 0.5 * np.clip(lx + 0.25, 0, 1)) - 0.07, np.abs(lx) - 0.26)
    return smooth(0.05, -0.02, np.select([kind == 0, kind == 1, kind == 2], [up, side, hook], 9.0))


def star(name, at, out, r, tone, points=8, inner=0.45, high=0.05, tone_mid=None, **kw):
    """A star with a ridge along every ray."""
    edge = lambda deg: np.where(np.round(deg / (180 / points)).astype(int) % 2, inner, 1.0)
    return disc(name, at, out, r, [(1, 0.0), (0.98, 0.012), (0.3, high), (0, high)], tone, points * 2, edge=edge, relief=kw.pop("relief", lambda c: 0.030 * np.abs(np.cos(c.u * math.pi * points)) * smooth(0.95, 0.4, c.v)), rims="b", thick=0.03, **kw)


# ===================================================================================== heads
SKULL = [(0.06, 0.69, 0.71), (0.36, 0.70, 0.72), (0.62, 0.59, 0.61), (0.79, 0.33, 0.35), (0.85, 0.004, 0.004)]


def skull(tone, relief=None, rows=SKULL, foot=-0.55, span=60, layers=None, n=2.6, low=None, neck=True, flat=False, us=15):
    """A whole helmet without its face: crown and nape."""
    parts = [limb("Skull", rows, FULL, n, us=us, vs=len(rows), tone=tone, rims="b", thick=0.045, relief=relief, layers=layers, low=low)]
    if neck:
        parts.append(limb("Neck", [(foot, 0.74, 0.77), (-0.30, 0.71, 0.735), (rows[0][0] + 0.06, 0.695, 0.715)], (span, 360 - span), n, us=11, vs=4, tone=tone, rims="blr", back=True, thick=0.045, relief=relief, layers=layers))
    return [Q.I.cut(p) for p in parts] if flat else parts


def veil(tone, rim, foot=-0.62, span=58, wide=0.80, count=11):
    return limb("Veil", [(foot, wide, wide + 0.06), (-0.35, 0.745, 0.785), (0.14, 0.675, 0.695)], (span, 360 - span), 2.6, us=17, vs=4, tone=tone, rims="blr", back=True, thick=0.035, **hemmed(count, rim, 0.045, 0.06))


def hood_cap(tone):
    crown = [(0.06, 0.66, 0.675), (0.36, 0.67, 0.69), (0.62, 0.57, 0.59), (0.80, 0.33, 0.35), (0.86, 0.004, 0.004)]
    return limb("Cap", crown, FULL, 2.6, us=15, vs=5, tone=tone, rims="b", thick=0.04, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(0.95, 0.5, c.v))


EYES = ((0.08, -0.036, 0.013), (0.28, -0.058, 0.028), (0.50, -0.015, 0.014))  # (distance from the middle, height, half opening)


def face(tone, eyes=EYES, relief=None, ink=None, ink_tone=A.BLACK, rows=None, half=62, chin=0.14, lit=GEM_DIM, bulge=0.07, nose=0.035, lip=0.014, rim=None, high=None):
    """A mask on a hinge. relief(a, z, c) -> studs and ink(a, z) -> 0..1 use a = distance from the middle and z = height; `lit` = the eyes' tint."""
    rows = rows or [(-0.60, 0.60, 0.65), (-0.36, 0.685, 0.735), (-0.05, 0.71, 0.755), (0.18, 0.70, 0.73)]
    line = [(x, z - k) for x, z, k in eyes] + [(x, z + k) for x, z, k in eyes[::-1]]

    def shape(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.slit = A.sdf(a, z, line)
        c.ink = np.clip(ink(a, z), 0, 1) if ink else np.zeros_like(a)
        return nose * smooth(0.06, 0.0, a) * smooth(-0.40, -0.28, z) * smooth(0.10, 0.0, z) + (relief(a, z, c) if relief else 0) - 0.014 * c.ink + ridge(c.slit - lip - 0.004, 0.016, lip) - 0.03 * smooth(0.0, -0.01, c.slit) + border(c, 0.034, 0.02, 0.013, "blr")[0]
    layers = lambda c, h: ([(smooth(0.030, 0.024, np.minimum(c.eb, np.minimum(c.u, 1 - c.u) * c.width)), rim)] if rim else []) + [(c.ink, ink_tone), (smooth(0.0, -0.01, c.slit), A.BLACK)]
    mask = limb("Mask", rows, (-half, half), 2.5, us=[-half, -half * 0.75, -28, -10, 0, 10, 28, half * 0.75, half], vs=6, tone=tone, relief=shape, rims="btlr", thick=0.055, bulge=lambda th, z: bulge * np.clip(1 - (near(th, 0) / 50) ** 2, 0, 1),
                low=lambda th: chin * smooth(10, half, near(th, 0)), high=high, layers=layers)
    deep = lambda x: -float(np.interp(x, [0, 0.09, 0.28, 0.47, 0.60], [0.845, 0.835, 0.79, 0.675, 0.52])) - (bulge - 0.07)
    path = [(x, deep(x), z) for x, z, k in eyes]
    wide = 2 * max(k for _, _, k in eyes)
    glow = [ribbon(f"Eye{s}", [(s * x, y, z) for x, y, z in path][::s], lambda u: wide + 0 * u, lit, us=3, vs=2, rims="") for s in (-1, 1)] if lit else []
    return A.visor(mask, *glow)


def ring(name, tone, z=0.205, half=0.055, r=0.71, relief=None, layers=None, out=0.022):
    return limb(name, [(z - half, r, r * 1.028), (z, r + out, r * 1.028 + out), (z + half, r, r * 1.028)], FULL, 2.6, us=17, vs=3, tone=tone, rims="bt", thick=0.04, relief=relief, layers=layers)


# ===================================================================================== bodies
def robe(m, relief=None, tone=None, layers=None, collar=True, top=None):
    """The cloth or leather the armour lies on, from neck to skirt; `top` = its colour on the shoulders, where it shows beside the neck."""
    if top:
        under = layers or (lambda c, h: [])
        layers = lambda c, h: under(c, h) + [(smooth(0.74, 0.77, c.P[..., 2]), top)]
    rows = [(-1.22, 1.0, 0.555), (-0.62, 1.0, 0.56), (-0.2, 1.01, 0.565), (0.3, 1.01, 0.57), (0.62, 1.005, 0.555), (0.80, 0.985, 0.525), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Jack", rows, FULL, 7, us=TORSO_US, vs=8, tone=tone or m.cloth, relief=relief or A.quilt, layers=layers or (None if relief else A.stitches(m.cloth)), rims="")]
    return parts + ([Q.collar(shade(m.cloth, 0.8), 0.91)] if collar else [])


CHEST = [(-0.52, 0.985, 0.60), (-0.24, 1.01, 0.62), (0.10, 1.03, 0.66), (0.42, 1.03, 0.665), (0.70, 1.0, 0.61), (0.83, 0.80, 0.50)]


def shell(tone, relief=None, layers=None, rows=CHEST, low=None, high=None, keel=0.05, name="Breast", span=FULL, n=5.0, rims="bt", us=None):
    """A whole breast and back in one, keeled in front."""
    calm = (lambda c: relief(c) * (1 - 0.6 * A.window(heading(c), 180, 44, 14))) if relief else None  # flat where a cape and long hair lie
    return limb(name, rows, span, n, us=us or TORSO_US, vs=6, tone=tone, relief=calm, layers=layers, low=low, high=high, rims=rims, thick=0.05, bulge=lambda th, z: keel * np.clip(1 - near(th, 0) / 45, 0, 1) * smooth(0.8, 0.4, z) - (0.055 + 0.030 * smooth(0.66, 0.45, z)) * A.window(th, 180, 44, 14))


def mantle(tone, rim, foot=0.34, point=0.22, count=15, relief=None, layers=None, wide=0.0):
    made = hemmed(count, rim, 0.03, 0.055)
    return limb("Mantle", [(foot, 1.035 + wide, 0.68 + wide), (0.56, 1.03 + wide, 0.675 + wide), (0.78, 0.99, 0.62), (0.87, 0.74, 0.50)], FULL, 5, us=[-180, -149, -118, -90, -62, -40, -20, 0, 20, 40, 62, 90, 118, 149, 180], vs=4, tone=tone, rims="b", back=True, thick=0.045,
                low=lambda th: -point * np.clip(1 - near(th, 0) / 40, 0, 1), bulge=lambda th, z: -0.05 * A.window(th, 180, 42, 18), relief=relief or made["relief"], layers=layers or made["layers"])


def cape_seat(tint):
    """The yoke a cape is gathered into, turned over across the back between the shoulders."""
    tone = replace(shade(H.cloth(tint), 0.66), streak=0, mottle=0.06)  # streaks read as wood on a flat band
    return [limb("CapeSeat", [(0.31, 1.0, 0.675), (0.62, 1.0, 0.66), (0.76, 0.96, 0.605), (0.84, 0.80, 0.52)], (126, 234), 5, us=[126, 140, 153, 166, 180, 194, 207, 220, 234], vs=4, tone=tone, rims="btlr", back=True, thick=0.045, low=lambda th: -0.13 * np.clip(1 - near(th, 180) / 45, 0, 1),
                 relief=lambda c: 0.016 * (noise(c.x, c.y, 1.6, 4) - 0.5) + border(c, 0.034, 0.016, 0.012, "blr")[0], layers=lambda c, h: [(rim_of(c, 0.034, "blr"), shade(tone, 1.7))])]


def seated(builders, drapes, but=()):
    """Gives every set that wears a folded cape the band that holds it."""
    for name, cloths in drapes.items():
        tint = dict(cloths).get("FoldedCape") or dict(cloths).get("TornCape")
        if tint and name not in but:
            builders[name]["Torso"] = lambda torso=builders[name]["Torso"], tint=tint: torso() + cape_seat(tint)


def fringe(name, tone, rows, span=FULL, n=5, us=33, deep=0.10, at=(0, 0)):
    """A hanging fringe of threads."""
    a0, a1 = span
    return limb(name, rows, span, n, us=us, vs=2, tone=tone, rims="b", back=True, thick=0.03, at=at, low=lambda th: np.where(np.round((np.asarray(th) - a0) / (a1 - a0) * (us - 1)).astype(int) % 2, -deep, 0.0), relief=lambda c: 0.030 * np.abs(np.sin(c.x * 26)))


def belt(tone, rim, z=-0.61, wide=0.085, relief=None, layers=None, clasp=True, segs=8):
    parts = [limb("Belt", [(z - wide, 1.0, 0.60), (z, 1.0, 0.635), (z + wide, 1.0, 0.60)], FULL, 5, us=13, vs=3, tone=tone, rims="bt", thick=0.03, relief=relief or (lambda c: groove(np.abs(c.y - c.height / 2) - wide * 0.62, 0.009, 0.007)), layers=layers)]
    return parts + ([disc("Buckle", (0, -0.64, z), (0, -1, 0), 0.14, [(1, -0.02), (0.96, 0.035), (0.62, 0.04), (0.55, 0.015), (0, 0.05)], rim, segs)] if clasp else [])


# ===================================================================================== limbs
def arm(tone, relief=None, layers=None):
    """The upper sleeve under the shoulder."""
    return limb("CoatSleeve", [(-0.60, 0.56, 0.56), (-0.42, 0.595, 0.595), (-0.10, 0.58, 0.58), (0.36, 0.575, 0.575)], FULL, 5.0, us=BOX, vs=5, tone=tone, rims="b", thick=0.05, relief=relief or A.quilt, layers=layers or (None if relief else A.stitches(tone)))


DOME = [(0.18, 0.69, 0.68), (0.46, 0.70, 0.69), (0.66, 0.58, 0.58), (0.81, 0.29, 0.29), (0.845, 0.004, 0.004)]
INNER = lambda th: 0.40 * A.window(th, -90, 38, 24)  # the cap stays clear of the neck


def dome(tone, relief=None, layers=None, rows=DOME, low=None, name="Cap", us=17, flat=False):
    made = limb(name, rows, FULL, 3.4, us=us, vs=5, tone=tone, rims="b", back=True, thick=0.05, low=lambda th: INNER(th) + (low(th) if low else 0), relief=relief, layers=layers)
    return Q.I.cut(made) if flat else made


def lames(tone, spec, relief=None, layers=None, half=88, trim=10, us=11, low=None):
    """Plates hanging down the outer arm: spec = [(foot, radius, height)] lowest first."""
    return [limb(f"Lame{i}", [(z, r, r - 0.01), (z + h * 0.55, r - 0.005, r - 0.015), (z + h, r - 0.07, r - 0.08)], (90 - half, 90 + half), 3.4, us=us, vs=3, tone=tone, rims="blr", back=True, thick=0.05, sides=lambda v: trim * (1 - v) ** 2, low=low, relief=relief, layers=layers) for i, (z, r, h) in enumerate(spec)]


def fall(tone, rim, foot=-0.40, wide=0.74, count=13):
    """Cloth falling from the shoulder to the elbow."""
    return limb("Fall", [(foot, wide, wide - 0.02), (-0.05, 0.69, 0.68), (0.34, 0.655, 0.65), (0.60, 0.56, 0.56)], FULL, 3.6, us=17, vs=4, tone=tone, rims="b", back=True, thick=0.04, low=lambda th: 0.24 * A.window(th, -90, 50, 30), **hemmed(count, rim, 0.05, 0.05))


def bell(tone, rim, wide=0.80, count=13):
    """A wide sleeve over the lower arm."""
    return limb("Bell", [(-0.42, wide, wide), (-0.10, 0.70, 0.70), (0.24, 0.62, 0.62), (0.46, 0.58, 0.58)], FULL, 4, us=BOX, vs=4, tone=tone, rims="b", back=True, thick=0.04, low=lambda th: -0.10 * np.clip(1 - near(th, 180) / 70, 0, 1), **hemmed(count, rim, 0.05, 0.06))


def low_sleeve(tone, relief=None, layers=None, joint=None):
    return [limb("Sleeve", [(-0.50, 0.545, 0.545), (0.0, 0.555, 0.555), (0.44, 0.545, 0.545)], FULL, 6, us=BOX, vs=4, tone=tone, relief=relief or A.quilt, layers=layers or (None if relief else A.stitches(tone)), rims=""), A.joint(joint or tone, ELBOW)]


def vambrace(tone, relief=None, layers=None, span=FULL, rows=((-0.46, 0.60, 0.60), (-0.05, 0.60, 0.60), (0.30, 0.63, 0.63)), high=None, flat=False, name="Vambrace"):
    """A plate tube round the lower arm, rising to a point over the elbow."""
    made = limb(name, list(rows), span, 5.5, us=BOX if span == FULL else 9, vs=4, tone=tone, relief=relief, layers=layers, rims="btlr", back=True, thick=0.045, high=high or (lambda th: 0.16 * A.window(th, 90, 10, 50)))
    return Q.I.cut(made) if flat else made


def gauntlet(m, glove=None, relief=None):
    """A leather glove with a flared cuff and a plate on the back of the hand."""
    return [S.glove(glove or m.leather), limb("Cuff", [(0.02, 0.60, 0.60), (0.16, 0.625, 0.625), (0.28, 0.67, 0.67)], FULL, 5, us=BOX, vs=3, tone=m.deep, rims="tb", back=True, thick=0.04, relief=relief or (lambda c: border(c, 0.032, 0.018, 0.012, "t")[0])),
            plate(m, "Back", [(-0.17, 0.59, 0.59), (0.0, 0.60, 0.60), (0.14, 0.60, 0.60)], 90, 34, tone=m.deep, belly=0.02, thick=0.04, us=5)]


def soft_glove(tone, cuff=None):
    return [S.glove(tone), limb("Cuff", [(0.02, 0.585, 0.585), (0.12, 0.60, 0.60), (0.22, 0.60, 0.60)], FULL, 5.5, us=BOX, vs=3, tone=cuff or shade(tone, 0.72), rims="tb", back=True, thick=0.03, relief=lambda c: groove(c.y - c.height / 2, 0.012, 0.009))]


def thigh(tone, relief=None, layers=None):
    return [limb("Quilt", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.50, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=tone, relief=relief or A.quilt, layers=layers or (None if relief else A.stitches(tone)), rims="")]


def greave(tone, relief=None, layers=None, joint=None, flat=False, rows=((-0.60, 0.585, 0.60), (-0.05, 0.60, 0.63), (0.40, 0.585, 0.60))):
    """A closed greave with a crest down the shin."""
    made = limb("Greave", list(rows), FULL, 5.5, us=BOX, vs=4, tone=tone, relief=relief, layers=layers, rims="bt", thick=0.045, bulge=lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 30, 0, 1))
    return [Q.I.cut(made) if flat else made, A.joint(joint or A.HIDE, KNEE)]


def knee(tone, shape="lancet", edge=None, **kw):
    return S.poleyn("Knee", [(0.30, 0.60, 0.65), (0.62, 0.605, 0.665), (0.98, 0.585, 0.62)], shape, tone, n=4.5, edge=edge or (lambda c: border(c, 0.030, 0.018, 0.012)[0]), **kw)


S.OUTLINE.update({
    "ziggurat": ([0, 0.24, 0.26, 0.49, 0.51, 0.74, 0.76, 1], [1.0, 1.0, 0.76, 0.76, 0.50, 0.50, 0.26, 0.26]),
    "spire": ([0, 0.05, 0.50, 0.70, 0.86, 1], [0.86, 1.0, 1.0, 0.78, 0.42, 0.03]),
    "anvil": ([0, 0.18, 0.20, 0.34, 0.60, 0.62, 1], [0.92, 0.92, 0.62, 0.46, 0.56, 1.0, 1.0]),
    "diamond": ([0, 0.5, 1], [0.03, 1.0, 0.03]),
})


def knee_guard(tone, shape, foot=0.30, top=0.98, half=29, edge=None, **kw):
    """A knee plate in a set's own outline, at its own height."""
    rows = [(foot, 0.60, 0.65), (foot + (top - foot) * 0.47, 0.605, 0.665), (top, 0.585, 0.62)]
    return S.poleyn("Knee", rows, shape, tone, half, n=4.5, edge=edge or (lambda c: border(c, 0.030, 0.018, 0.012)[0]), **kw)


def wraps(tone, joint=None):
    def wound(c):
        k = (c.y / 0.17 + c.u) % 1
        return 0.024 * k + groove(np.minimum(k, 1 - k) * 0.17, 0.010, 0.010)
    return [limb("Wrap", [(-0.60, 0.56, 0.57), (-0.1, 0.57, 0.58), (0.42, 0.565, 0.575)], FULL, 6, us=BOX, vs=4, tone=tone, rims="", relief=wound), A.joint(joint or tone, KNEE)]


def shoe(tone, sole=None, relief=None, plates=None):
    """A shoe; `plates` = a metal toe over it."""
    parts = S.sole(sole or tone, relief or (lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + groove(np.abs(c.P[..., 1] + 0.42), 0.014, 0.010)))
    if plates:
        toe = [(0.10, 0.60, 0.465), (-0.42, 0.60, 0.42), (-0.70, 0.555, 0.335), (-0.89, 0.41, 0.235), (-0.965, 0.27, 0.10)]
        parts += A.shoe("Toe", plates, toe, lambda c: border(c, 0.036, 0.022, 0.014, "b")[0] + groove(((c.y / 0.26) % 1 - 0.5) * 0.26, 0.014, 0.012), us=[0.06, 0.2, 0.36, 0.5, 0.64, 0.8, 0.94])
        parts[-1].rims, parts[-1].thick = "lrbt", 0.04
    return parts


def horn(name, path, r, tone=H.HORN, us=8, sides=8, **kw):
    """A tapering horn, tusk, branch or coral arm along a path."""
    return roll(name, path, lambda u: r * (1.02 - u) ** 0.6, tone, us=us, sides=sides, **kw)
