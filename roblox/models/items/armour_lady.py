"""The second cut of Steel, redrawn slim: a tourney lady in a fluted breast, a high girdle and a long embroidered gown (owner, Dec 22).

Purpose: close sleeves and thin vambraces, a drawn-in waist, hair and face free; same metal and cover of the body as the first cut.
Dependencies: plate.py, armour_smith.py (tones, masks), armour_regalia.py (stone, rims), armour_cuts.py (smiths), armour_shapes.py (tables).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
from armour_cuts import stone
from armour_regalia import rim_of
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
STEEL = Q.SMITHS["Steel"]
SILVER = replace(A.ST, base="#B2BAC6", light="#F2F5F9", dark="#525A66", rough=0.32, metal=0.75)
BREAST = replace(A.ST, base="#B2BCCA", light="#F2F5F9", dark="#5A6472", rough=0.38, metal=0.55)
SATIN = replace(STEEL.cloth, base="#31467C", light="#5B74B4", dark="#1B2747", rough=0.62)
rad = math.radians


def damask(c, scale=1.0):
    """Woven scrolls, a shade lighter than the satin they lie in."""
    x, y = c.x * 5.2 * scale, c.y * 4.0 * scale
    row = np.floor(y)
    a, b = (x + 0.5 * (row % 2)) % 1 - 0.5, y % 1 - 0.5
    leaf = np.abs(np.hypot(a * 1.25, b) - 0.27 - 0.07 * np.cos(4 * np.arctan2(b, a)))
    return np.maximum(smooth(0.055, 0.025, leaf), smooth(0.09, 0.05, np.hypot(a, b)))


def silk(c, h):
    return [(0.42 * damask(c), replace(SATIN, base="#8FA6D8", light="#B9CAEE", dark="#54699C"))]


def engraved(c):
    """Fine tendrils cut into the steel beside the rim."""
    d = np.abs(c.e - 0.085 - 0.018 * np.sin(c.x * 34 + c.y * 34))
    return smooth(0.010, 0.004, d)


# ===================================================================================== head
def helm():
    """A steel diadem rising to a point over the brow, slim wings laid back along the hair, a net of silver behind. The face and the hair are free."""
    r = 0.775
    front = lambda th: 0.30 * np.exp(-(near(th, 0) / 17) ** 2) + 0.07 * np.exp(-((near(th, 0) - 38) / 13) ** 2)
    band = limb("Diadem", [(0.20, r, r + 0.045), (0.285, r + 0.012, r + 0.057), (0.37, r, r + 0.045)], (-112, 112), 2.4, us=[-112, -84, -62, -48, -38, -28, -18, -9, 0, 9, 18, 28, 38, 48, 62, 84, 112], vs=4, tone=SILVER, rims="btlr", back=True, thick=0.045,
                 high=front, low=lambda th: -0.075 * np.exp(-(near(th, 0) / 15) ** 2), relief=lambda c: border(c, 0.026, 0.016, 0.012)[0] + 0.014 * np.abs(np.sin(c.x * 26)) * smooth(0.03, 0.06, c.e), layers=lambda c, h: [(rim_of(c, 0.026), A.GILT)])
    parts = [band]
    for s in (-1, 1):
        for i, (z0, tip, w) in enumerate(((0.33, (0.90, 0.74, 0.86), 0.25), (0.25, (0.97, 0.78, 0.55), 0.22), (0.18, (0.96, 0.70, 0.27), 0.18))):  # a wing of three feathers
            parts.append(shard(f"Wing{s}{i}", (s * 0.765, -0.24 + 0.03 * i, z0), (s * tip[0], tip[1], tip[2]), w, SILVER, (s, 0, 0.12), thick=0.045, belly=0.34, curl=0.03, us=5, vs=(0, 0.2, 0.45, 0.7, 1), rims="btlr", back=True,
                               relief=lambda c: 0.014 * np.abs(np.sin(c.v * 30 + np.abs(c.u - 0.5) * 9)) * smooth(0.02, 0.05, c.e) + ridge(np.abs(c.u - 0.5) * c.width, 0.012, 0.014), layers=lambda c, h: [(rim_of(c, 0.020), A.GILT)]))
        parts.append(disc(f"WingBoss{s}", (s * 0.815, -0.24, 0.265), (s, -0.15, 0), 0.085, [(1, -0.03), (0.85, 0.028), (0.5, 0.020), (0, 0.05)], A.GILT, 10))
        parts += [roll(f"Drop{s}", [(s * 0.80, -0.27, 0.17), (s * 0.80, -0.275, 0.06), (s * 0.80, -0.27, -0.06)], lambda u: 0.012 + 0.034 * np.exp(-((u - 0.82) / 0.14) ** 2) + 0.018 * np.exp(-((u - 0.35) / 0.08) ** 2), A.GILT, us=13, sides=6, thick=0)]
    gem = stone(STEEL, (0, -0.862, 0.335), (0, -1, 0.05), 0.070)
    return parts + gem + [disc("Pearl", (0, -0.862, 0.175), (0, -1, 0), 0.034, [(1, 0), (0.7, 0.03), (0, 0.042)], replace(SILVER, base="#E6E4EC", light="#FFFFFF", dark="#9A98A8"), 7)]


# ===================================================================================== body
WAIST = -0.40  # studs above the middle of the chest part: the girdle sits high, the line below it runs long
BODICE = [(-1.16, 1.0, 0.545), (-0.62, 0.995, 0.535), (-0.40, 0.99, 0.525), (-0.05, 1.0, 0.545), (0.35, 1.0, 0.555), (0.64, 0.995, 0.54), (0.80, 0.965, 0.505), (0.845, 0.80, 0.41), (0.85, 0.45, 0.25)]


def cuirass(name, centre, out):
    """One side of the cuirass: broad under the collarbones, drawn in to the girdle, smooth down the middle."""
    k = 1 if centre == 0 else -1
    flute = lambda c: 0.020 * np.abs(np.sin(np.arctan2(c.P[..., 0] * k, c.P[..., 2] + 1.25) * 15)) ** 0.8 * smooth(0.05, 0.12, c.e) * smooth(0.10, 0.22, np.abs(c.P[..., 0]))
    def relief(c):
        c.cut = engraved(c)
        return flute(c) * smooth(0.40, 0.05, c.P[..., 2] - 0.30) + border(c, 0.036, 0.020, 0.014)[0] - 0.008 * c.cut
    return limb(name, [(-0.46, 1.0 + out, 0.565 + out), (-0.10, 1.01 + out, 0.60 + out), (0.26, 1.01 + out, 0.625 + out), (0.52, 1.005 + out, 0.60 + out), (0.74, 0.985 + out, 0.545 + out)], (centre - 74, centre + 74), 5, us=13, vs=8, tone=BREAST, rims="btlr", thick=0.045,
                sides=lambda v: 40 * (1 - min(v / 0.50, 1)) ** 1.5 + 22 * max(0, (v - 0.70) / 0.30) ** 1.6, low=lambda th: -0.20 * np.clip(1 - near(th, centre) / 40, 0, 1), high=lambda th: (-0.17 if centre == 0 else -0.06) * np.clip(1 - near(th, centre) / 40, 0, 1),
                bulge=lambda th, z: (0.045 if centre == 0 else 0.0) * np.clip(1 - near(th, centre) / 48, 0, 1), relief=relief, layers=lambda c, h: [(0.8 * c.cut, A.ST_DEEP), (rim_of(c, 0.036), A.GILT)])


def petal(name, centre, half, foot, out, tone, flare=0.16, top=-0.56):
    """A long narrow tasset, pointed like a petal, lying out over the gown."""
    return limb(name, [(foot, 1.0 + out + flare, 0.545 + out + flare * 1.1), ((foot + top) / 2, 1.0 + out + flare * 0.42, 0.545 + out + flare * 0.5), (top, 0.995 + out, 0.54 + out)], (centre - half, centre + half), 5, us=7, vs=6, tone=tone, rims="blr", back=True, thick=0.04,
                sides=lambda v: half * (0.96 * (1 - min(v / 0.52, 1)) ** 1.7 + 0.18 * v), relief=lambda c: 0.018 * np.abs(np.sin((c.u - 0.5) * math.pi * 3)) * smooth(0.02, 0.07, c.e) + border(c, 0.028, 0.017, 0.012, "blr")[0], layers=lambda c, h: [(rim_of(c, 0.028, "blr"), A.GILT)])


def torso():
    """Blue damask drawn in by silver laces, a slender cuirass before and behind, a jewelled girdle and petals over the hips."""
    lace = lambda c: smooth(0.018, 0.009, np.abs(((c.P[..., 2] * 7 + np.abs(c.P[..., 1]) * 6) % 1) - 0.5) / 7) * (np.abs(c.P[..., 1]) < 0.17) * smooth(0.50, 0.40, c.P[..., 2]) * (c.P[..., 2] > WAIST)
    parts = [limb("Bodice", BODICE, FULL, 7, us=G.TORSO_US, vs=8, tone=SATIN, rims="", relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5) + 0.012 * lace(c), layers=lambda c, h: silk(c, h) + [(0.9 * lace(c), SILVER)])]
    parts += [cuirass("Breast", 0, 0.0), cuirass("Backplate", 180, -0.01)]
    # a standing collar, open at the throat and rising behind the hair like a fan
    ribs = lambda c: 0.022 * np.abs(np.sin((c.u - 0.5) * math.pi * 21)) ** 0.8 * smooth(0.02, 0.06, c.et)
    parts.append(limb("Collar", [(0.70, 0.93, 0.56), (0.86, 0.86, 0.66), (1.02, 0.90, 0.80), (1.20, 1.02, 0.95)], (46, 314), 2.8, us=23, vs=5, tone=SILVER, rims="tlr", back=True, thick=0.035, high=lambda th: -0.30 * np.clip((near(th, 180) - 74) / 60, 0, 1) + 0.035 * np.abs(np.sin(np.radians(np.asarray(th) - 46) * 180 / 268 * 11)), relief=ribs, layers=lambda c, h: [(smooth(0.036, 0.026, c.et), A.GILT)]))
    parts.append(limb("Neck", [(0.74, 0.74, 0.50), (0.88, 0.58, 0.52), (0.99, 0.56, 0.54)], FULL, 2.6, us=17, vs=4, tone=SATIN, rims="t", thick=0.03, layers=silk, relief=lambda c: groove(c.et - 0.03, 0.01, 0.008)))
    for i, (sag, w) in enumerate(((0.10, 0.44), (0.22, 0.56))):  # two fine chains and a drop at the throat
        parts.append(roll(f"Chain{i}", [(-w, -0.60, 0.74), (-w * 0.55, -0.655, 0.72 - sag * 0.7), (0, -0.68, 0.70 - sag), (w * 0.55, -0.655, 0.72 - sag * 0.7), (w, -0.60, 0.74)], lambda u: 0.014 + 0.012 * np.abs(np.sin(u * math.pi * 17)), A.GILT, us=19, sides=5, thick=0))
    parts += [petal(f"Under{t}", t, 17, -1.46, 0.035, BREAST, 0.20) for t in (-150, -118, -84, -50, 50, 84, 118, 150)] + [petal(f"Over{t}", t, 15, -1.16, 0.065, SILVER, 0.13) for t in (-168, -134, -101, -67, -34, 34, 67, 101, 134, 168)]
    girdle = limb("Girdle", [(WAIST - 0.20, 1.02, 0.585), (WAIST - 0.10, 1.025, 0.60), (WAIST + 0.0, 1.02, 0.585)], FULL, 5, us=G.TORSO_US, vs=4, tone=A.GILT, rims="tb", thick=0.045, low=lambda th: -0.22 * np.clip(1 - near(th, 0) / 34, 0, 1), high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 34, 0, 1),
                  relief=lambda c: border(c, 0.024, 0.014, 0.010, "tb")[0] + 0.022 * smooth(0.055, 0.02, np.hypot((c.x % 0.17) - 0.085, c.y - c.height / 2)), layers=lambda c, h: [(smooth(0.050, 0.035, np.hypot((c.x % 0.34) - 0.17, c.y - c.height / 2)), replace(SATIN, rough=0.2, shine=0.9))])
    parts.append(girdle)
    parts += stone(STEEL, (0, -0.70, WAIST - 0.20), (0, -1, 0), 0.085)
    drop = [(0, -0.73, WAIST - 0.33), (0, -0.77, -1.05), (0, -0.82, -1.42)]
    return parts + [roll("GirdleChain", drop, lambda u: 0.018 + 0.022 * np.abs(np.sin(u * math.pi * 6)) ** 2, A.GILT, us=25, sides=6, thick=0), disc("GirdleDrop", (0, -0.845, -1.50), (0, -1, 0), 0.085, [(1, -0.02), (0.85, 0.03), (0.5, 0.02), (0, 0.045)], A.GILT, 8)]


# ===================================================================================== arms
def pauldron():
    """A close damask sleeve; two small fluted petals lie over the point of the shoulder."""
    sleeve = [(-0.62, 0.446, 0.446), (0.0, 0.452, 0.452), (0.40, 0.458, 0.458), (0.55, 0.445, 0.445), (0.61, 0.38, 0.38), (0.625, 0.10, 0.10)]
    ribs = lambda c: 0.020 * np.abs(np.sin((c.u - 0.5) * math.pi * 9)) * smooth(0.02, 0.08, c.e) + border(c, 0.030, 0.018, 0.012, "blr")[0]
    gilt = lambda c, h: [(rim_of(c, 0.030, "blr"), A.GILT)]
    parts = [limb("Sleeve", sleeve, FULL, 9, us=A.BOX, vs=6, tone=SATIN, rims="", layers=silk, relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5))]
    for i, (foot, r, half, tone) in enumerate(((-0.16, 0.482, 84, BREAST), (0.14, 0.502, 92, SILVER))):
        parts.append(limb(f"Petal{i}", [(foot, r + 0.030, r + 0.025), (foot + 0.24, r + 0.010, r + 0.005), (0.44, r, r), (0.59, r - 0.05, r - 0.05), (0.655, 0.26, 0.26), (0.67, 0.03, 0.03)], (90 - half, 90 + half), 4.2, us=11, vs=7, tone=tone, rims="blr", back=True, thick=0.04, sides=lambda v, h=half: h * 0.62 * (1 - min(v / 0.55, 1)) ** 1.5, relief=ribs, layers=gilt))
    return parts + stone(STEEL, (0.527, 0, 0.44), (1, 0, 0.15), 0.052)


def bracer():
    """A thin fluted vambrace ending in a point over the hand, a small winged elbow."""
    ribs = lambda c: 0.016 * np.abs(np.sin((c.u - 0.5) * math.pi * 10)) * smooth(0.03, 0.09, c.e) + border(c, 0.028, 0.017, 0.012)[0]
    parts = [limb("Under", [(-0.53, 0.490, 0.490), (0.0, 0.492, 0.492), (0.53, 0.488, 0.488)], FULL, 10, us=A.BOX, vs=3, tone=SATIN, rims="", layers=silk),
             limb("Vambrace", [(-0.50, 0.500, 0.500), (0.0, 0.508, 0.508), (0.34, 0.514, 0.514)], (90 - 128, 90 + 128), 7, us=17, vs=7, tone=SILVER, rims="btlr", back=True, thick=0.035, low=lambda th: 0.16 - 0.24 * np.clip(1 - near(th, 90) / 74, 0, 1) ** 1.2, high=lambda th: 0.12 * np.clip(1 - near(th, 90) / 60, 0, 1), sides=lambda v: 46 * (2 * abs(v - 0.62)) ** 1.6, relief=ribs, layers=lambda c, h: [(rim_of(c, 0.028), A.GILT)]),
             A.joint(SATIN, 0.525, 0.44)]
    parts += [shard(f"Elbow{i}", (0.50, y0, 0.44), (0.60, y1, z1), 0.24, SILVER, (1, 0, 0), thick=0.04, belly=0.4, curl=0.02, us=5, vs=(0, 0.3, 0.6, 1), rims="btlr", back=True, layers=lambda c, h: [(rim_of(c, 0.020), A.GILT)]) for i, (y0, y1, z1) in enumerate(((0.10, -0.42, 0.62), (0.02, 0.50, 0.64)))]
    return parts + [disc("Cop", (0.535, 0.04, 0.43), (1, 0, 0), 0.115, [(1, -0.03), (0.86, 0.03), (0.5, 0.035), (0, 0.065)], SILVER, 10)]


def glove():
    return [limb("Glove", [(-0.176, 0.01, 0.01), (-0.172, 0.50, 0.50), (-0.12, 0.505, 0.505), (0.10, 0.505, 0.505), (0.16, 0.50, 0.50)], FULL, 12, us=A.BOX, vs=5, tone=replace(STEEL.leather, base="#2A3454", light="#4C5C88", dark="#161C30"), rims="")]


# ===================================================================================== legs
def cuisse():
    return [limb("Hose", [(-0.60, 0.478, 0.478), (0.0, 0.484, 0.484), (0.58, 0.478, 0.478)], FULL, 6, us=A.BOX, vs=3, tone=SATIN, rims="", layers=silk)]


def greave():
    """A slim fluted greave with a pointed knee."""
    ribs = lambda c: 0.016 * np.abs(np.sin((c.u - 0.5) * math.pi * 12)) * smooth(0.03, 0.09, c.e) + border(c, 0.030, 0.018, 0.012)[0]
    return [limb("Hose", [(-0.60, 0.482, 0.482), (0.55, 0.482, 0.482)], FULL, 6, us=A.BOX, vs=2, tone=SATIN, rims=""), A.joint(SATIN, 0.60, 0.44),
            limb("Greave", [(-0.60, 0.505, 0.51), (-0.1, 0.515, 0.525), (0.40, 0.510, 0.525)], FULL, 5.5, us=A.BOX, vs=4, tone=A.ST, rims="tb", back=True, thick=0.035, high=lambda th: 0.20 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=ribs, layers=lambda c, h: [(rim_of(c, 0.030, "tb"), A.GILT)])]


BUILDERS = {"SteelLady": {"Helm": helm, "Torso": torso, "Pauldron": pauldron, "Bracer": bracer, "Glove": glove, "Cuisse": cuisse, "Greave": greave, "Boot": STEEL.heavy["Boot"]}}
DRAPES = {"SteelLady": [("LadyGown", "#C4D0EA"), ("LadyOver", "#4E6CB8")]}
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update(SteelLadyHelm=1024)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
