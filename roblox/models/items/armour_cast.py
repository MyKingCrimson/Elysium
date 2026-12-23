"""Crimson, Mithral and Adamantine, worked in the plate kit.

Purpose: Crimson = poured in one piece, flowing ribs that run together into drops; Mithral = thin leaves laid over each
other and bound with wire; Adamantine = ground out of the block in a few wide bevels, held by dovetail keys.
Dependencies: plate.py, armour_smith.py, armour_irons.py, armour_shapes.py.
Public API: ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math

import numpy as np

import armour_irons as I
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_shapes import blockish, coat_arm, coat_leg, lobe, small
from armour_smith import BLACK, BOX, ELBOW, FULL, GEM, GEM_DIM, HIPS, KNEE, WORKSHOP, heading, near, roped  # noqa: F401
from plate import Tone, disc, groove, limb, line, noise, panel, ribbon, ridge, roll, shard, smooth

CR = Tone("#7C2026", "#E08478", "#180406", rough=0.33, streak=0.0, mottle=0.10, edge=0.55, hollow=1.0)
CR_BLACK = Tone("#3E3C42", "#B4B0B8", "#141216", rough=0.42, streak=0.0, mottle=0.12, edge=0.7)  # as it leaves the crucible
CR_COAT = Tone("#322A2E", "#6E6268", "#0F0B0D", rough=0.92, metal=0.0, streak=0.08, mottle=0.12, shine=0, edge=0.4)
MI = Tone("#D3DCDD", "#FFFFFF", "#6F7F82", rough=0.32, metal=0.65, streak=0.0, mottle=0.05)
MI_DEEP = Tone("#B4C1C1", "#F4FBFA", "#56666A", rough=0.36, metal=0.65, streak=0.0, mottle=0.06)
MI_WIRE = Tone("#9FB3AE", "#F2FFFB", "#3E4E4C", rough=0.3, mottle=0.05)
SAGE = Tone("#94A488", "#CAD6BE", "#3E4A38", rough=0.93, metal=0.0, streak=0.08, mottle=0.10, shine=0, edge=0.4)
AD = Tone("#2C4A40", "#8FC4AC", "#0B1512", rough=0.50, streak=0.0, mottle=0.08, shine=0.30, edge=0.9)
AD_KEY = Tone("#4E6E60", "#B8E0CC", "#14221D", rough=0.40, streak=0.0, mottle=0.08, shine=0.2)
EARTH = Tone("#6E5038", "#AC8A68", "#28190E", rough=0.92, metal=0.0, streak=0.08, mottle=0.12, shine=0, edge=0.4)


# ===================================================================================== Crimson
def runs(c, folds, lean=0.9, height=0.05):
    """The folds of the pour, all sweeping one way: each swells slowly to a sharp crest and falls away behind it.
    folds = how many across the plate, lean = how many of them it slips sideways from top to foot."""
    f = (c.u * folds + lean * (1 - c.v)) % 1
    return height * np.where(f < 0.86, (f / 0.86) ** 2.6, 1 - smooth(0.86, 1.0, f))


def lip(c, sides="b", height=0.022):
    """The thick round lip a casting keeps at its edge."""
    d = np.full_like(c.x, 9.0)
    for key, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if key in sides:
            d = np.minimum(d, value)
    return height * np.sqrt(np.clip(1 - ((d - 0.03) / 0.035) ** 2, 0, 1))


def almond(a, z, inner, outer, wide):
    """Distance below 0 inside a drop lying on its side, point toward the nose."""
    p, q = np.array(inner), np.array(outer)
    d = q - p
    t = np.clip(((a - p[0]) * d[0] + (z - p[1]) * d[1]) / (d @ d), 0, 1)
    return np.hypot(a - p[0] - t * d[0], z - p[1] - t * d[1]) - wide * np.interp(t, [0, 0.55, 1], [0.12, 1.0, 0.85])


def comb(name, back, height, wide, tone, n=2.6, size=(0.70, 0.72, 0.71), foot=0.14):
    """A sharp ridge over the middle of a skull; back = degrees over the top, front first."""
    def base(u, v):
        b = np.radians(back[0] + (back[1] - back[0]) * v)
        d = np.stack([0 * b, -np.cos(b), np.sin(b)], -1)
        k = (np.abs(d) ** n).sum(-1) ** (-1 / n)
        swell = np.interp(v, [0, 0.35, 0.7, 1], [0.25, 1.0, 0.85, 0.1])
        out = -0.03 + (0.03 + height * swell) * np.interp(u, [0, 0.5, 1], [0, 1, 0])
        p = np.array([0, 0, foot]) + d * (k[..., None] * np.array(size) + out[..., None])
        p[..., 0] = (2 * u - 1) * wide * (0.35 + 0.65 * swell)
        return p
    return K.surface(name, base, [0, 0.5, 1], 8, tone, rims="")


def crimson_helm():
    """One casting from crown to chin: a sharp ridge over the skull, folds sweeping back from it, two drops for eyes."""
    rows = [(-0.62, 0.655, 0.67), (-0.40, 0.70, 0.72), (-0.05, 0.715, 0.735), (0.32, 0.705, 0.725), (0.60, 0.60, 0.62), (0.79, 0.34, 0.36), (0.85, 0.003, 0.003)]

    def skin(c):
        th, z = heading(c), c.P[..., 2]
        a, side = np.abs(c.P[..., 0]), near(th, 0)
        c.eye = np.where(side < 80, almond(a, z, (0.10, -0.055), (0.47, 0.055), 0.072), 9)
        f = (side / 180 * 4.0 + 1.1 * (z - 0.1)) % 1  # swept back on both sides
        fold = 0.052 * np.where(f < 0.86, (f / 0.86) ** 2.6, 1 - smooth(0.86, 1.0, f)) * smooth(34, 62, side) * smooth(176, 160, side) * smooth(0.80, 0.55, z)
        mouth = 0.03 * np.exp(-(a / 0.055) ** 2) * smooth(88, 70, side) * smooth(-0.05, -0.2, z)
        return fold * smooth(0.02, 0.16, c.eye) * smooth(0.02, 0.10, c.eb) + mouth + ridge(c.eye - 0.022, 0.026, 0.024) - 0.04 * smooth(0.0, -0.012, c.eye) + lip(c)
    low = lambda th: 0.20 * smooth(35, 95, near(th, 0)) - 0.06 * np.clip(1 - near(th, 0) / 30, 0, 1) - 0.10 * np.clip(1 - near(th, 180) / 45, 0, 1)
    swell = lambda th, z: 0.11 * np.clip(1 - near(th, 0) / 42, 0, 1) * smooth(0.45, -0.25, z)
    # the face is a second pour that lifts: the skull stops at the brow in front, both follow the same folds
    parts = [limb("Cast", rows, FULL, 2.6, us=[-180, -150, -120, -92, -70, -69, -44, -20, 0, 20, 44, 69, 70, 92, 120, 150, 180], vs=8, tone=CR, relief=skin, rims="b", thick=0.06,
                  low=lambda th: np.where(near(th, 0) < 69.5, 0.80, low(th)), bulge=swell)]
    parts += A.visor(limb("Face", rows[:3] + [(0.24, 0.708, 0.728)], (-70, 70), 2.6, us=[-70, -44, -20, 0, 20, 44, 70], vs=6, tone=CR, relief=skin, rims="btlr", thick=0.05, low=low,
                          bulge=lambda th, z: 0.012 + swell(th, z), layers=lambda c, h: [(smooth(0.0, -0.012, c.eye), BLACK)]))
    parts.append(comb("Comb", (22, 176), 0.15, 0.13, CR))
    parts.append(lobe("Brow", [(0.12, 0.70, 0.795), (0.32, 0.72, 0.81), (0.54, 0.64, 0.70)], 0, 17, "drop", CR, n=2.6, us=5, belly=0.05, relief=lambda c: lip(c, "blr", 0.014)))
    parts.append(disc("Gem", (0, -0.855, 0.25), (0, -1, 0.05), 0.066, [(1, -0.02), (0.75, 0.035), (0, 0.055)], GEM, 8, edge=lambda a: 1 + 0.45 * np.clip(np.cos(np.radians(a)), 0, 1) ** 4))
    return parts


def crimson_torso():
    """A breast that pours from the collarbones into one drop, five great drops for a skirt."""
    parts = I.coat(CR_COAT)

    def breast(c):
        return runs(c, 5, 1.5, 0.058) * smooth(0.03, 0.12, c.e) + lip(c, "btlr")
    rows = [(-0.52, 0.97, 0.56), (-0.25, 0.995, 0.64), (0.10, 1.0, 0.71), (0.42, 0.985, 0.69), (0.74, 0.93, 0.565)]
    parts.append(limb("Breast", rows, (-70, 70), 4.2, us=[-70, -56, -40, -22, 0, 22, 40, 56, 70], vs=6, tone=CR, relief=breast, rims="btlr", thick=0.055,
                      low=lambda th: 0.30 * smooth(0, 62, near(th, 0)), high=lambda th: -0.12 * np.clip(1 - near(th, 0) / 34, 0, 1)))
    parts.append(lobe("Heart", [(0.02, 0.9, 0.75), (0.30, 0.9, 0.765), (0.60, 0.88, 0.70)], 0, 11, "drop", CR, n=4, us=5, belly=0.05, relief=lambda c: lip(c, "blr", 0.014)))
    parts.append(disc("Gem", (0, -0.805, 0.19), (0, -1, 0), 0.092, [(1, -0.03), (0.75, 0.035), (0, 0.06)], GEM, 10, edge=lambda a: 1 + 0.45 * np.clip(np.cos(np.radians(a)), 0, 1) ** 4))
    parts.append(limb("Back", [(-0.44, 0.985, 0.575), (0.1, 1.0, 0.60), (0.64, 0.98, 0.575)], (112, 248), 5.5, us=[112, 134, 156, 180, 204, 226, 248], vs=4, tone=CR, thick=0.035,
                      relief=lambda c: runs(c, 4, 1.2, 0.042) * smooth(0.02, 0.1, c.e) + lip(c, "btlr", 0.014)))
    for s in (-1, 1):
        path = [(s * 0.60, -0.585, 0.62), (s * 0.62, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.59, 0.58)]
        parts.append(ribbon(f"Strap{s}", path, 0.24, CR, across=(1, 0, 0), us=7, vs=3, bow=-0.02, thick=0.035, rims="bt", flip=True))
    parts.append(limb("Belt", [(-0.80, 1.0, 0.62), (-0.68, 1.02, 0.655), (-0.54, 1.0, 0.61)], FULL, 5, us=HIPS, vs=3, tone=CR, rims="bt", thick=0.05, relief=lambda c: 0.02 * np.cos((c.y / c.height - 0.5) * math.pi) + lip(c, "bt", 0.014)))
    for centre, half, foot, out in ((112, 30, -1.52, 0.0), (-112, 30, -1.52, 0.0), (62, 34, -1.66, 0.04), (-62, 34, -1.66, 0.04), (180, 40, -1.70, 0.05), (0, 38, -1.78, 0.07)):
        rows = [(foot, 1.04 + out, 0.83 + out), ((foot - 0.66) / 2, 1.03 + out, 0.77 + out), (-0.62, 1.0, 0.65)]
        parts.append(lobe(f"Drop{centre}", rows, centre, half, "drop", CR, us=7, belly=0.075, thick=0.06, relief=lambda c: runs(c, 2.5, 0.8, 0.045) * smooth(0.05, 0.16, c.es) * smooth(0.02, 0.12, c.eb) + lip(c, "blr", 0.022)))
    # the first drop of the pour, kept unwashed on a cord for luck: a red one would read as blood
    parts.append(roll("PourCord", [(-0.50, -0.66, -0.62), (-0.52, -0.80, -0.74), (-0.52, -0.865, -0.92)], 0.018, A.CORD, sides=5))
    parts.append(limb("FirstPour", [(-1.20, 0.004, 0.004), (-1.18, 0.07, 0.07), (-1.10, 0.095, 0.095), (-1.0, 0.055, 0.055), (-0.90, 0.02, 0.02)], FULL, 2, at=(-0.52, -0.885), us=9, vs=5, tone=CR_BLACK, rims=""))
    return parts


def crimson_pauldron():
    """Three great drops poured one over the other, the last hanging to the elbow."""
    parts = [limb("Cap", [(0.10, 0.63, 0.63), (0.44, 0.66, 0.655), (0.66, 0.54, 0.54), (0.80, 0.26, 0.26), (0.835, 0.004, 0.004)], FULL, 3.2, us=17, vs=5, tone=CR, rims="b", thick=0.05, low=lambda th: 0.44 * A.window(th, -90, 38, 24), relief=lambda c: lip(c)), coat_arm(CR_COAT)]
    for name, centre, half, foot, out in (("Fore", 14, 50, -0.12, 0.0), ("Hind", 166, 50, -0.12, 0.0), ("Great", 90, 58, -0.52, 0.055)):
        rows = [(foot, 0.70 + out, 0.70 + out), (0.16, 0.715 + out, 0.71 + out), (0.52, 0.65 + out, 0.65 + out), (0.80, 0.30 + out, 0.30 + out)]
        parts.append(lobe(name, rows, centre, half, "drop", CR, n=3.2, us=7, belly=0.06, thick=0.06, relief=lambda c: runs(c, 3, 0.9, 0.055) * smooth(0.05, 0.16, c.es) * smooth(0.02, 0.14, c.eb) + lip(c, "blr", 0.024)))
    return parts


def crimson_bracer():
    def arm(c):
        return runs(c, 7, 1.2, 0.045) * smooth(0.03, 0.12, c.eb) * smooth(0.02, 0.12, c.et) + lip(c, "bt", 0.018)
    parts = [limb("Arm", [(-0.50, 0.575, 0.575), (-0.1, 0.60, 0.60), (0.34, 0.63, 0.63)], FULL, 4.6, us=BOX, vs=4, tone=CR, relief=arm, rims="t", thick=0.05, high=lambda th: 0.30 * np.clip(1 - near(th, 90) / 55, 0, 1) ** 1.2)]
    return parts + [A.joint(CR_COAT, ELBOW)]


def crimson_glove():
    return [S.glove(CR_COAT), limb("Cuff", [(0.02, 0.60, 0.60), (0.20, 0.65, 0.65), (0.34, 0.70, 0.70)], FULL, 4.4, us=BOX, vs=3, tone=CR, rims="tb", back=True, thick=0.035, relief=lambda c: lip(c, "tb", 0.016)),
            lobe("Back", [(-0.17, 0.59, 0.59), (-0.02, 0.605, 0.605), (0.12, 0.60, 0.60)], 90, 34, "drop", CR, belly=0.03, thick=0.035)]


def crimson_cuisse():
    return [coat_leg(CR_COAT), lobe("Thigh", [(-0.44, 0.575, 0.60), (-0.05, 0.59, 0.63), (0.34, 0.57, 0.585)], 6, 50, "drop", CR, n=5, us=[-44, -26, 6, 38, 56], belly=0.03, relief=lambda c: runs(c, 3, 0.9, 0.045) * smooth(0.04, 0.14, c.es) + lip(c, "blr", 0.018))]


def crimson_greave():
    def shin(c):
        return runs(c, 7, 1.2, 0.045) * smooth(0.03, 0.12, c.eb) + lip(c, "b", 0.018)
    parts = [limb("Greave", [(-0.60, 0.585, 0.59), (-0.15, 0.605, 0.625), (0.42, 0.58, 0.60)], FULL, 5, us=BOX, vs=4, tone=CR, relief=shin, rims="")]
    parts.append(S.poleyn("Knee", [(-0.06, 0.60, 0.635), (0.50, 0.61, 0.665), (0.98, 0.585, 0.61)], "kite", CR, n=4.5, thick=0.055, edge=lambda c: lip(c, "btlr", 0.016)))
    return parts + [A.joint(CR_COAT, KNEE)]


def crimson_boot():
    return S.sole(CR, lambda c: runs(c, 3, 1.0, 0.030) * smooth(0.0, 0.15, c.P[..., 2] + 0.05), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)], square=2.8)


# ===================================================================================== Mithral
def vein(c, rows=0.15, depth=0.012):
    """The rib of a leaf and its side veins, and a turned-up edge."""
    a = np.abs(c.x)
    side = np.abs(((c.y - 0.9 * a) / rows) % 1 - 0.5) * rows
    return 0.024 * smooth(0.028, 0.0, a) - depth * 0.7 * smooth(0.014, 0.0, side) * smooth(0.03, 0.06, a) * smooth(0.02, 0.05, c.es) + ridge(np.minimum(c.es, c.eb) - 0.012, 0.014, 0.010)


def leaf(name, rows, centre, half, tone=MI, n=5.0, us=3, belly=0.05, **kw):
    kw.setdefault("relief", vein)
    kw.setdefault("thick", 0.03)
    return lobe(name, rows, centre, half, "leaf", tone, n=n, us=us, belly=belly, **kw)


def bound(name, z, a, b, turns=4, span=FULL, us=None, n=5.0):
    """Fine wire wound several times round, holding the roots of the leaves."""
    h = 0.032 * turns
    return limb(name, [(z - h / 2, a, b), (z + h / 2, a, b)], span, n, us=us or BOX, vs=2, tone=MI_WIRE, rims="bt", thick=0.03, relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * turns))))


def mithral_helm():
    """Leaves folded round an open face: one on the brow, one on each cheek, the rest swept back."""
    rows = [(0.10, 0.665, 0.68), (0.36, 0.67, 0.69), (0.62, 0.56, 0.58), (0.78, 0.30, 0.32), (0.83, 0.004, 0.004)]
    parts = [limb("Skull", rows, FULL, 2.6, us=13, vs=5, tone=MI_DEEP, rims="b", thick=0.04, relief=lambda c: -0.010 * smooth(0.014, 0.0, np.abs(c.u * 12 % 1 - 0.5) * c.width / 12))]
    for k, (centre, tilt) in enumerate(((180, 0), (128, 0), (-128, 0))):
        parts.append(leaf(f"Nape{k}", [(-0.60, 0.72, 0.79), (-0.2, 0.71, 0.745), (0.24, 0.69, 0.71)], centre, 36, MI if k == 0 else MI_DEEP, n=2.6, us=5))
    for s in (-1, 1):
        parts.append(leaf(f"Cheek{s}", [(-0.60, 0.66, 0.72), (-0.25, 0.71, 0.755), (0.26, 0.69, 0.715)], s * 66, 31, n=2.6, us=5))
        # crown leaves lie back over the skull, their tips past the nape
        parts.append(crown_leaf(f"Crown{s}", (14, 158), s * 38, 46, 0.03))
    parts.append(crown_leaf("CrownMid", (16, 166), 0, 50, 0.06))
    # a short leaf on the brow only: the drawn eyes sit close together, just under it
    parts.append(leaf("Brow", [(0.10, 0.655, 0.665), (0.26, 0.685, 0.715), (0.46, 0.64, 0.665)], 0, 17, n=2.6, us=3, belly=0.03))
    parts.append(bound("Band", 0.20, 0.705, 0.725, 3, n=2.6, us=17))
    parts.append(disc("Gem", (0, -0.755, 0.27), (0, -1, 0.05), 0.060, [(1, -0.02), (0.7, 0.03), (0, 0.045)], GEM, 8, edge=lambda a: 1 + 0.35 * np.abs(np.cos(np.radians(a))) ** 6))
    return parts


def crown_leaf(name, back, side, wide, lift):
    """A leaf lying on the skull; back = degrees over the top from its root in front to its tip, side = degrees off the middle."""
    at, share = [0, 0.18, 0.45, 0.75, 1], [0.35, 0.8, 1.0, 0.7, 0.04]

    def base(u, v):
        b, f = np.radians(back[0] + (back[1] - back[0]) * v), np.radians(side + (2 * u - 1) * np.interp(v, at, share) * wide / 2)
        d = np.stack([np.sin(f), -np.cos(f) * np.cos(b), np.cos(f) * np.sin(b)], -1)
        k = (np.abs(d) ** 2.6).sum(-1) ** (-1 / 2.6)  # the skull is a rounded box, not a ball
        out = lift + 0.04 * np.interp(u, [0, 0.5, 1], [0, 1, 0]) + 0.06 * v ** 3
        return np.array([0, 0, 0.14]) + d * (k[..., None] * np.array([0.69, 0.71, 0.70]) + out[..., None])

    def relief(c):
        a = np.abs(c.x)
        return 0.022 * smooth(0.026, 0.0, a) - 0.008 * smooth(0.014, 0.0, np.abs(((c.y + 0.9 * a) / 0.15) % 1 - 0.5) * 0.15) * smooth(0.03, 0.06, a) + ridge(c.es - 0.012, 0.014, 0.010)
    return K.surface(name, base, [0, 0.5, 1], at, MI, relief=relief, thick=0.03, rims="lrbt")


def mithral_torso():
    """Slim: seven leaves fan over the ribs from a wired waist, two rows of long leaves below it."""
    parts = I.coat(SAGE)
    chest = lambda out: [(-0.46, 0.985, 0.565 + out), (0.05, 1.0, 0.60 + out), (0.70, 0.95, 0.545 + out)]
    for centre, half, out in ((60, 24, 0.0), (-60, 24, 0.0), (33, 25, 0.022), (-33, 25, 0.022), (0, 28, 0.045)):
        # turned upside down: root at the waist, tip at the collarbone
        rows = chest(out)[::-1]
        parts.append(leaf(f"Rib{centre}", rows, centre, half, MI if centre == 0 else MI_DEEP if abs(centre) > 50 else MI, us=5 if centre == 0 else 3, flip=True))
    for centre, half in ((142, 26), (-142, 26), (180, 32)):
        parts.append(leaf(f"Back{centre}", [(0.62, 0.985, 0.55), (0.0, 1.0, 0.565), (-0.46, 0.99, 0.56)], centre, half, MI if centre == 180 else MI_DEEP, us=3, belly=0.02, flip=True))
    for s in (-1, 1):
        path = [(s * 0.60, -0.56, 0.58), (s * 0.62, -0.49, 0.82), (s * 0.63, 0.0, 0.87), (s * 0.62, 0.49, 0.83), (s * 0.60, 0.565, 0.56)]
        parts.append(ribbon(f"Strap{s}", path, 0.13, MI_WIRE, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * 3)))))
    parts.append(bound("Waist", -0.52, 1.0, 0.60, 6, us=HIPS))
    low = [(-1.58, 1.04, 0.80), (-1.1, 1.02, 0.72), (-0.60, 0.99, 0.585)]
    for k, centre in enumerate((25, -25, 72, -72, 110, -110, 155, -155)):
        parts.append(leaf(f"Low{centre}", low, centre, 19, MI_DEEP, us=3))
    high = [(-1.24, 1.05, 0.76), (-0.9, 1.03, 0.69), (-0.52, 1.0, 0.615)]
    for centre in (0, 48, -48, 91, -91, 132, -132, 180):
        parts.append(leaf(f"High{centre}", high, centre, 20, MI, us=3))
    parts.append(disc("GemRim", (0, -0.72, -0.50), (0, -1, 0), 0.115, [(1, -0.05), (0.95, 0.03), (0.7, 0.04), (0, 0.01)], MI_WIRE, 8, edge=lambda a: 1 + 0.35 * np.abs(np.cos(np.radians(a))) ** 6))
    parts.append(disc("Gem", (0, -0.735, -0.50), (0, -1, 0), 0.078, [(1, 0.0), (0.7, 0.045), (0, 0.06)], GEM, 8, edge=lambda a: 1 + 0.35 * np.abs(np.cos(np.radians(a))) ** 6))
    # a seed pouch of sage cloth, tied with the same wire
    parts.append(limb("SeedPouch", [(-1.06, 0.03, 0.02), (-1.03, 0.15, 0.10), (-0.88, 0.17, 0.12), (-0.74, 0.07, 0.06), (-0.66, 0.11, 0.09), (-0.655, 0.003, 0.003)], FULL, 2.4, at=(-0.62, -0.80), us=9, vs=6, tone=SAGE, rims="", relief=lambda c: 0.012 * np.cos(c.u * 2 * math.pi * 7) * smooth(0.0, 0.2, c.y)))
    parts.append(limb("PouchTie", [(-0.765, 0.08, 0.07), (-0.72, 0.08, 0.07)], FULL, 2.4, at=(-0.62, -0.80), us=9, vs=2, tone=MI_WIRE, rims="bt", thick=0.02))
    return parts


def mithral_pauldron():
    """Three rows of leaves falling from a small wired cap: narrow, close to the arm."""
    parts = [limb("Cap", [(-0.04, 0.60, 0.60), (0.30, 0.61, 0.61), (0.54, 0.60, 0.60), (0.70, 0.44, 0.44), (0.77, 0.004, 0.004)], FULL, 3.8, us=13, vs=5, tone=MI_DEEP, rims="b", thick=0.04, low=lambda th: 0.34 * (1 - A.window(th, -90, 50, 20))), coat_arm(SAGE)]
    for t, (rows, half) in enumerate((([(-0.24, 0.70, 0.70), (0.05, 0.665, 0.665), (0.34, 0.61, 0.61)], 25), ([(0.0, 0.725, 0.725), (0.26, 0.69, 0.69), (0.52, 0.60, 0.60)], 25), ([(0.24, 0.735, 0.735), (0.50, 0.66, 0.66), (0.74, 0.30, 0.30)], 27))):
        heads = (20, 66, 112, 158) if t % 2 else (-4, 43, 90, 137, 184)
        for centre in heads:
            parts.append(leaf(f"Leaf{t}_{centre}", rows, centre, half, MI if t % 2 == 0 else MI_DEEP, n=3.6, us=3, belly=0.045))
    parts.append(disc("Knot", (0, 0, 0.75), (0, 0, 1), 0.17, [(1, -0.03), (0.9, 0.03), (0.5, 0.045), (0, 0.05)], MI_WIRE, 10, up=(0, 1, 0), relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.v * math.pi * 4)))))
    return parts


def mithral_bracer():
    parts = [limb("Sleeve", [(-0.50, 0.535, 0.535), (0.42, 0.55, 0.55)], FULL, 6, us=BOX, vs=2, tone=SAGE, rims="", relief=lambda c: groove(np.abs(c.y % 0.12 - 0.06), 0.008, 0.006))]
    for centre, half, top in ((90, 40, 0.70), (12, 36, 0.40), (168, 36, 0.40), (-90, 34, 0.30)):
        parts.append(leaf(f"Leaf{centre}", [(top, 0.63, 0.63), (0.0, 0.60, 0.60), (-0.46, 0.565, 0.565)], centre, half, MI if centre == 90 else MI_DEEP, us=5 if centre == 90 else 3, flip=True, belly=0.03))
    parts += [bound("WireLow", -0.38, 0.605, 0.605, 4), bound("WireTop", 0.14, 0.645, 0.645, 3)]
    return parts + [A.joint(SAGE, ELBOW)]


def mithral_glove():
    return [S.glove(A.TAN), bound("Cuff", 0.10, 0.595, 0.595, 5), leaf("Back", [(-0.19, 0.59, 0.59), (0.0, 0.60, 0.60), (0.22, 0.61, 0.61)], 90, 32, us=5, belly=0.03)]


def mithral_cuisse():
    return [coat_leg(SAGE)] + [leaf(f"Thigh{centre}", [(-0.50, 0.585, 0.60), (0.0, 0.585, 0.595), (0.38, 0.56, 0.565)], centre, 30, MI if centre == 0 else MI_DEEP, us=3, belly=0.03) for centre in (52, -46, 0)]


def mithral_greave():
    parts = [limb("Sock", [(-0.60, 0.545, 0.545), (0.42, 0.55, 0.55)], FULL, 6, us=BOX, vs=2, tone=SAGE, rims="", relief=lambda c: groove(np.abs(c.y % 0.12 - 0.06), 0.008, 0.006))]
    for centre, half, top in ((180, 34, 0.30), (92, 32, 0.36), (-92, 32, 0.36), (0, 40, 0.88)):
        parts.append(leaf(f"Leaf{centre}", [(top, 0.60, 0.64 if centre == 0 else 0.60), (0.1, 0.61, 0.645 if centre == 0 else 0.60), (-0.56, 0.58, 0.585)], centre, half, MI if centre == 0 else MI_DEEP, us=5 if centre == 0 else 3, flip=True, belly=0.035))
    parts += [bound("WireLow", -0.44, 0.615, 0.62, 4), bound("WireTop", 0.12, 0.645, 0.685, 3)]
    return parts + [A.joint(SAGE, KNEE)]


def mithral_boot():
    toe = [(-0.02, 0.60, 0.455), (-0.36, 0.60, 0.42), (-0.68, 0.55, 0.335), (-0.88, 0.40, 0.23), (-0.98, 0.10, 0.10)]
    parts = S.sole(SAGE, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012))
    parts += A.shoe("Toe", MI, toe, lambda c: ridge(np.abs(c.P[..., 0]), 0.03, 0.022) - 0.010 * smooth(0.014, 0.0, np.abs(((c.y + 0.7 * np.abs(c.P[..., 0])) / 0.17) % 1 - 0.5) * 0.17), us=[0.1, 0.25, 0.5, 0.75, 0.9])
    parts[-1].rims, parts[-1].thick = "lrbt", 0.035
    return parts


# ===================================================================================== Adamantine
def ground(c, width=0.10, height=0.045, sides="btlr"):
    """A wide bevel ground into the block, crisp where it meets the face."""
    d = np.full_like(c.x, 9.0)
    for key, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if key in sides:
            d = np.minimum(d, value)
    return -height * np.clip(1 - d / width, 0, 1) + 0.0015 * (K.noise3(c.P, 40, 5) - 0.5)


def key(name, wide=0.15, tall=0.26, deep=0.05):
    """A dovetail key let in across a joint: two wedges point to point."""
    return panel(name, (0, 0, 0), [(-tall / 2, wide, -deep), (0, wide * 0.42, -deep), (tall / 2, wide, -deep)], AD_KEY, us=2, bow=0.0, thick=deep + 0.02, rims="btlr", relief=lambda c: ground(c, 0.026, 0.012))


def adamantine_helm():
    """A block with its corners struck off, a heavy brow and one slot shaped like a T."""
    rows = [(-0.62, 0.67, 0.70), (-0.42, 0.72, 0.755), (0.44, 0.715, 0.745), (0.74, 0.50, 0.53), (0.86, 0.22, 0.24), (0.865, 0.004, 0.004)]

    def face(c):
        a, z, front = np.abs(c.P[..., 0]), c.P[..., 2], near(heading(c), 0) < 80
        bar = np.maximum(np.abs(z - 0.035) - 0.042, a - 0.50)
        stem = np.maximum(a - 0.048, np.abs(z + 0.22) - 0.26)
        c.slot = np.where(front, np.minimum(bar, stem), 9)
        return -0.05 * smooth(0.0, -0.01, c.slot) - 0.026 * smooth(0.055, 0.0, c.slot) + ground(c, 0.07, 0.03, "b")
    keel = lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 32, 0, 1)
    parts = [blockish("Block", rows, AD, n=3.4, us=[-180, -148, -122, -59, -58, -32, 0, 32, 58, 59, 122, 148, 180], relief=lambda c: ground(c, 0.07, 0.03, "b") * (near(heading(c), 0) > 59), rims="b", thick=0.06, bulge=keel,
                      low=lambda th: np.where(near(th, 0) < 58.5, 0.76, 0.0))]
    # the front is a slab of its own, hung under the brow, that lifts
    parts += A.visor(blockish("Face", rows[:2] + [(0.17, 0.718, 0.749)], AD, span=(-59, 59), us=[-59, -32, 0, 32, 59], n=3.4, relief=face, rims="btlr", thick=0.05, layers=lambda c, h: [(smooth(0.0, -0.01, c.slot), BLACK)],
                              bulge=lambda th, z: 0.012 + keel(th, z)))
    parts.append(blockish("Brow", [(0.10, 0.74, 0.79), (0.19, 0.765, 0.83), (0.36, 0.755, 0.815), (0.45, 0.70, 0.735)], AD, span=(-122, 122), us=[-122, -58, -32, 0, 32, 58, 122], n=3.4, rims="btlr", thick=0.06, relief=lambda c: ground(c, 0.03, 0.012, "lr"), bulge=lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 32, 0, 1)))
    for s in (-1, 1):
        parts += small([key(f"Key{s}", 0.09, 0.22)], (s * 0.735, 0.30, 0.10), s * 90)
    parts.append(disc("Gem", (0, -0.875, 0.275), (0, -1, 0), 0.085, [(1, -0.02), (0.72, 0.04), (0, 0.04)], GEM, 4, edge=lambda a: 1 + 0 * a, up=(1, 0, 1)))
    return parts


def adamantine_torso():
    """Two blocks for a chest keyed together down the middle, four for the hips."""
    parts = I.coat(EARTH)
    front = [(-0.46, 0.97, 0.62), (-0.30, 1.0, 0.70), (0.34, 1.0, 0.72), (0.70, 0.93, 0.585)]
    for s, span, us in ((1, (1.5, 68), [1.5, 32, 50, 68]), (-1, (-68, -1.5), [-68, -50, -32, -1.5])):
        parts.append(blockish(f"Half{s}", front, AD, span=span, us=us, n=6, rims="btlr", thick=0.08, relief=lambda c: ground(c, 0.09, 0.036)))
    parts += small([key("KeyTop", 0.17, 0.30, 0.055)], (0, -0.725, 0.42)) + small([key("KeyLow", 0.17, 0.30, 0.055)], (0, -0.70, -0.20))
    parts.append(disc("Gem", (0, -0.735, 0.11), (0, -1, 0), 0.125, [(1, -0.03), (0.72, 0.055), (0, 0.055)], GEM, 4, up=(1, 0, 1)))
    parts.append(blockish("Back", [(-0.46, 0.985, 0.57), (-0.3, 1.0, 0.61), (0.42, 1.0, 0.61), (0.64, 0.97, 0.57)], AD, span=(112, 248), us=[112, 130, 148, 212, 230, 248], n=6, rims="btlr", thick=0.04, relief=lambda c: ground(c, 0.10, 0.03) - 0.02 * smooth(0.012, 0.0, np.abs(c.x))))
    for s in (-1, 1):
        path = [(s * 0.62, -0.58, 0.60), (s * 0.63, -0.52, 0.86), (s * 0.63, 0.52, 0.86), (s * 0.62, 0.58, 0.58)]
        parts.append(ribbon(f"Strap{s}", path, 0.30, AD, across=(1, 0, 0), us=[0, 0.2, 0.8, 1], vs=2, thick=0.045, rims="bt", flip=True, relief=lambda c: ground(c, 0.05, 0.018, "bt")))
    parts.append(blockish("Belt", [(-0.82, 1.0, 0.66), (-0.72, 1.02, 0.70), (-0.56, 1.0, 0.64)], AD_KEY, n=6, rims="bt", thick=0.05))
    hip = [(-1.50, 1.04, 0.80), (-1.36, 1.06, 0.835), (-0.92, 1.04, 0.78), (-0.72, 1.0, 0.68)]
    for name, span, us in (("FrontL", (2, 58), [2, 34, 58]), ("FrontR", (-58, -2), [-58, -34, -2]), ("SideL", (62, 118), [62, 118]), ("SideR", (-118, -62), [-118, -62]), ("Rear1", (122, 178), [122, 146, 178]), ("Rear2", (182, 238), [182, 214, 238])):
        drop = 0.0 if "Front" in name else 0.22
        parts.append(blockish(name, [(z + drop * (z < -1), a, b) for z, a, b in hip], AD, span=span, us=us, n=6, rims="btlr", thick=0.07, relief=lambda c: ground(c, 0.085, 0.032)))
    parts += small([key("HipKey", 0.16, 0.26, 0.055)], (0, -0.80, -1.06)) + small([key("RearKey", 0.16, 0.26, 0.05)], (0, 0.80, -1.0), 180)
    # the quarryman's plumb bob, to see that every block stands true
    parts.append(roll("PlumbCord", [(-0.66, -0.70, -0.70), (-0.68, -0.86, -0.80), (-0.68, -0.90, -1.02)], 0.018, A.CORD, sides=5))
    parts.append(limb("PlumbBob", [(-1.33, 0.004, 0.004), (-1.14, 0.085, 0.085), (-1.05, 0.085, 0.085), (-1.03, 0.045, 0.045), (-0.98, 0.045, 0.045), (-0.975, 0.004, 0.004)], FULL, 2, at=(-0.68, -0.905), us=7, vs=6, tone=A.BRASS, rims=""))
    return parts


def adamantine_pauldron():
    """One great cube with its edges ground off, standing out square from the shoulder."""
    rows = [(-0.06, 0.62, 0.62), (0.08, 0.685, 0.67), (0.60, 0.685, 0.67), (0.82, 0.49, 0.48), (0.825, 0.004, 0.004)]
    cube = blockish("Cube", rows, AD, n=6, rims="b", thick=0.07, low=lambda th: 0.62 * A.window(th, -90, 40, 22), relief=lambda c: 0.0015 * (K.noise3(c.P, 40, 5) - 0.5) - 0.018 * smooth(0.012, 0.0, np.abs(near(heading(c), 90) / 57 * 0.8)) * smooth(0.75, 0.70, c.y))
    return [cube] + small([key("Key", 0.17, 0.28, 0.05)], (0.685, 0, 0.34), 90) + [
        blockish("Lame", [(-0.24, 0.625, 0.625), (-0.14, 0.66, 0.655), (0.06, 0.65, 0.645)], AD_KEY, span=(-34, 214), us=[-34, 34, 56, 124, 146, 214], n=6, rims="blr", thick=0.05), coat_arm(EARTH)]


def adamantine_bracer():
    rows = [(-0.52, 0.575, 0.575), (-0.40, 0.655, 0.655), (0.22, 0.675, 0.675), (0.36, 0.60, 0.60)]
    parts = [blockish("Block", rows, AD, n=6, rims="tb", thick=0.05, relief=lambda c: -0.018 * smooth(0.012, 0.0, np.abs(near(heading(c), 90) / 57 * 0.66)))]
    parts += small([key("Key", 0.14, 0.24, 0.045)], (0.665, 0, -0.08), 90)
    parts.append(blockish("Cop", [(0.36, 0.61, 0.58), (0.46, 0.72, 0.62), (0.60, 0.70, 0.60), (0.70, 0.60, 0.56)], AD_KEY, span=(52, 128), us=[52, 66, 114, 128], n=6, rims="btlr", thick=0.05))
    return parts + [A.joint(EARTH, ELBOW)]


def adamantine_glove():
    return [S.glove(A.PITCH), blockish("Cuff", [(0.0, 0.60, 0.60), (0.10, 0.66, 0.66), (0.26, 0.66, 0.66), (0.32, 0.60, 0.60)], AD, n=6, rims="tb", back=True, thick=0.035),
            blockish("Back", [(-0.17, 0.58, 0.58), (-0.12, 0.62, 0.62), (0.02, 0.62, 0.62)], AD_KEY, span=(56, 124), us=[56, 66, 114, 124], n=6, rims="btlr", thick=0.04)]


def adamantine_cuisse():
    return [coat_leg(EARTH), blockish("Thigh", [(-0.42, 0.565, 0.58), (-0.30, 0.60, 0.65), (0.20, 0.60, 0.65), (0.32, 0.565, 0.58)], AD, span=(-52, 124), us=[-52, -34, 34, 56, 124], n=6, rims="btlr", thick=0.05)]


def adamantine_greave():
    parts = [blockish("Shin", [(-0.60, 0.58, 0.60), (-0.48, 0.625, 0.67), (0.20, 0.625, 0.67), (0.34, 0.58, 0.59)], AD, n=6, rims="", relief=lambda c: -0.018 * smooth(0.012, 0.0, np.abs(near(heading(c), 180) / 57 * 0.6)))]
    parts += small([key("Key", 0.15, 0.26, 0.045)], (0, -0.665, -0.16))
    parts.append(blockish("Knee", [(0.30, 0.60, 0.64), (0.42, 0.65, 0.78), (0.70, 0.65, 0.78), (0.86, 0.59, 0.64)], AD, span=(-62, 62), us=[-62, -52, -30, 30, 52, 62], n=6, rims="btlr", thick=0.06))
    return parts + [A.joint(EARTH, KNEE)]


def adamantine_boot():
    shoe = [(0.57, 0.42, 0.02), (0.565, 0.55, 0.30), (0.50, 0.60, 0.42), (-0.30, 0.61, 0.40), (-0.72, 0.60, 0.26), (-0.92, 0.50, 0.17), (-0.96, 0.46, 0.002)]
    return [I.cut(s) for s in A.shoe("Boot", AD, shoe, lambda c: -0.016 * smooth(0.012, 0.0, np.abs(c.P[..., 1] + 0.30)), lambda c, h: [(smooth(-0.078, -0.084, c.P[..., 2]), A.PITCH)], us=[0, 0.12, 0.30, 0.70, 0.88, 1], square=5, closed=True)]


# =====================================================================================
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
BUILDERS = {
    "CrimsonSteel": dict(Helm=crimson_helm, Torso=crimson_torso, Pauldron=crimson_pauldron, Bracer=crimson_bracer, Glove=crimson_glove, Cuisse=crimson_cuisse, Greave=crimson_greave, Boot=crimson_boot),
    "Mithral": dict(Helm=mithral_helm, Torso=mithral_torso, Pauldron=mithral_pauldron, Bracer=mithral_bracer, Glove=mithral_glove, Cuisse=mithral_cuisse, Greave=mithral_greave, Boot=mithral_boot),
    "Adamantine": dict(Helm=adamantine_helm, Torso=adamantine_torso, Pauldron=adamantine_pauldron, Bracer=adamantine_bracer, Glove=adamantine_glove, Cuisse=adamantine_cuisse, Greave=adamantine_greave, Boot=adamantine_boot),
}
DRAPES = {"CrimsonSteel": [("ArmingSkirt", "#40363A")], "Mithral": [("ArmingSkirt", "#B4C4A8")], "Adamantine": [("ArmingSkirt", "#86634A")]}
HINGES = {"CrimsonSteelHelm": A.hinge(0.16), "AdamantineHelm": A.hinge(0.14)}  # Mithral is open already
_T = S.tables(BUILDERS)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
