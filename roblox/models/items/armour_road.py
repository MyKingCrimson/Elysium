"""The first armours of the road, redrawn in the plate kit: Wayfarer, Warden, Vanguard and Warlord.

Purpose: the four sets that wore the December 13 models get the finish of every other set (names, stats and texts stay in EquipmentData).
Dependencies: plate.py, armour_regalia.py, armour_realms.py, armour_legend.py, armour_cuts.py, armour_hunt.py, armour_smith.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_hunt as H
import armour_irons as I
import armour_noble as N
import armour_realms as R
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_cuts import plate, stone
from armour_hunt import cloth, hair, leather
from armour_legend import metal, rad, round_head
from armour_regalia import edged, horn, look
from armour_smith import BOX, FULL, border, near
from plate import Tone, disc, groove, limb, noise, ribbon, ridge, rivets, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
trim = R.trim
BIG_DOME = [(0.14, 0.72, 0.71), (0.46, 0.74, 0.73), (0.68, 0.61, 0.61), (0.84, 0.30, 0.30), (0.875, 0.004, 0.004)]  # wide enough for the corners of the sleeve under it


def linked(c, w=0.088):
    """Riveted mail: rows of rings, each hung through two of the row above."""
    best = np.zeros_like(c.x)
    for k in (0.0, 0.5):
        x, y = ((c.x / w + k) % 1 - 0.5) * w, ((c.y / (w * 0.86) + k) % 1 - 0.5) * w * 0.86
        best = np.maximum(best, ridge(np.hypot(x, y * 0.92) - w * 0.36, w * 0.17) * (0.75 + 0.25 * np.sign(x) * np.sign(k - 0.25)))
    c.link = best
    return 0.020 * best


def links(tone):
    """Mail as (relief, layers): dark between the rings."""
    return dict(relief=linked, layers=lambda c, h: [(0.85 * smooth(0.35, 0.05, c.link), A.BLACK)])


def stitched(c, inset=0.05):
    """Two needle rows along every edge of a leather piece."""
    return groove(c.e - inset, 0.012, 0.009) + 0.008 * ((np.abs(c.e - inset - 0.026) < 0.008) & (((c.x + c.y) % 0.07) < 0.04))


def lacing(name, at, tone, cord, high=0.60, wide=0.10, count=5, out=(0, -1, 0)):
    """A cord crossed through two rows of holes; `at` = its middle, on a side or a front."""
    o = np.array(out, float) / np.linalg.norm(out)
    w = np.cross((0, 0, 1), o)
    p = lambda x, z, d=0.0: tuple(np.array(at) + w * x + np.array((0, 0, z)) + o * d)
    parts = []
    for i in range(count):
        z0, z1 = -high / 2 + high * i / count, -high / 2 + high * (i + 1) / count
        parts += [roll(f"{name}{i}{s}", [p(-s * wide, z0), p(0, (z0 + z1) / 2, 0.02 + 0.012 * s), p(s * wide, z1)], 0.017, cord, us=3, sides=5) for s in (-1, 1)]
    return parts


# ===================================================================================== Wayfarer: what the Carriage hands you
WA_COAT, WA_TRIM, WA_WOOL = leather("#7E5534"), leather("#46301F"), replace(cloth("#6E6C56"), streak=0.0)
WA_FIT, WA_CORD = metal("#8A6E48", A.ST, rough=0.42), cloth("#B49E74")
WAYFARER = H.Pelt(WA_COAT, WA_TRIM, WA_WOOL, hair("#B8A688"), hair("#E6DCC6"), WA_FIT, ())


def wayfarer_helm():
    """An oiled hood pulled up over a wool lining that shows round the face."""
    soft = lambda c: 0.045 * (noise(c.x, c.y * 0.7, 1.5, 4) - 0.5) + groove(np.abs(c.u - 0.5) * c.width, 0.018, 0.012) + groove(np.abs(c.u - 0.5) * c.width - 0.06, 0.010, 0.007)
    rows = [(-0.62, 0.80, 0.82), (-0.36, 0.735, 0.775), (-0.05, 0.705, 0.755), (0.24, 0.70, 0.75), (0.50, 0.68, 0.73), (0.72, 0.54, 0.62), (0.87, 0.28, 0.38), (0.93, 0.004, 0.06)]
    opening = lambda th: 0.90 * smooth(56, 34, near(th, 0))  # one piece of leather, cut open round the face
    peak = lambda th, z: 0.13 * np.clip(1 - near(th, 0) / 55, 0, 1) * smooth(0.75, 0.35, z) + 0.20 * np.clip(1 - near(th, 180) / 55, 0, 1) * smooth(0.0, 0.62, z) * smooth(0.95, 0.80, z)
    around = [-180, -155, -130, -105, -80, -60, -50, -40, -30, -15, 0, 15, 30, 40, 50, 60, 80, 105, 130, 155, 180]
    parts = [limb("Hood", rows, FULL, 2.5, us=around, vs=[0, 0.16, 0.34, 0.52, 0.68, 0.82, 0.93, 1], tone=WA_COAT, rims="b", back=True, thick=0.055, bulge=peak, low=opening, relief=lambda c: soft(c) + groove(c.eb - 0.05, 0.012, 0.009) + 0.008 * ((np.abs(c.eb - 0.076) < 0.008) & ((c.x % 0.07) < 0.04))),
             limb("Lining", [(-0.60, 0.70, 0.72), (-0.20, 0.655, 0.70), (0.26, 0.655, 0.70)], (38, 322), 2.6, us=13, vs=3, tone=WA_WOOL, rims="lr", back=True, thick=0.06, relief=lambda c: 0.014 * np.abs(np.sin(c.y * 40)))]
    brow = limb("LiningBrow", [(0.17, 0.668, 0.735), (0.24, 0.69, 0.765), (0.32, 0.68, 0.75)], (-46, 46), 2.6, us=7, vs=3, tone=WA_WOOL, rims="b", back=True, thick=0.05, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 40)))
    return parts + [brow] + [disc(f"Toggle{s}", (s * 0.60, -0.50, -0.36), (s * 0.8, -1, 0), 0.055, [(1, 0), (0.9, 0.03), (0, 0.045)], WA_FIT, 8) for s in (-1, 1)]


def wide_belt(tone, fit, z=-0.62, segs=4):
    """A belt over the breast piece, not under it."""
    return [limb("Belt", [(z - 0.09, 1.045, 0.690), (z, 1.05, 0.700), (z + 0.09, 1.045, 0.690)], FULL, 5, us=15, vs=2, tone=tone, rims="bt", back=True, thick=0.035, relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.062, 0.009, 0.007)),
            disc("Buckle", (0, -0.725, z), (0, -1, 0), 0.14, [(1, -0.02), (0.96, 0.035), (0.62, 0.04), (0.55, 0.015), (0, 0.03)], fit, segs)]


def cowl(tone, lining):
    """The hood's own collar lying round the shoulders."""
    return [limb("Cowl", [(0.50, 1.02, 0.665), (0.66, 1.00, 0.66), (0.84, 0.86, 0.68), (0.93, 0.74, 0.66)], FULL, 3.6, us=21, vs=4, tone=tone, rims="b", back=True, thick=0.045, low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 55, 0, 1) - 0.12 * np.clip(1 - near(th, 180) / 60, 0, 1),
                 relief=lambda c: 0.05 * np.abs(np.sin(c.v * 4 + 0.8 * noise(c.x, c.y, 1.2, 3))) * smooth(0.10, 0.25, c.v) + groove(c.eb - 0.05, 0.012, 0.009)),
            limb("CowlLining", [(0.90, 0.75, 0.665), (0.955, 0.70, 0.62), (0.93, 0.62, 0.54)], FULL, 3.2, us=17, vs=3, tone=lining, rims="", relief=lambda c: 0.012 * np.abs(np.sin(c.x * 40)))]


def wayfarer_torso():
    """Boiled leather front and back over a wool shirt, laced at both sides so it fits anyone."""
    boiled = lambda c: stitched(c) + 0.030 * (noise(c.x, c.y, 1.3, 5) - 0.5) + groove(np.abs(c.P[..., 0]) * (c.P[..., 1] < 0) + 9 * (c.P[..., 1] > 0), 0.014, 0.012)
    parts = G.robe(look(WA_FIT, WA_FIT, WA_FIT, WA_WOOL, WA_TRIM, "shield", edged()), G.folds(14, 0.035), collar=False) + cowl(WA_COAT, WA_WOOL)
    rows = [(-0.84, 1.035, 0.655), (-0.62, 1.02, 0.63), (-0.20, 1.03, 0.65), (0.25, 1.03, 0.665), (0.62, 1.0, 0.62), (0.80, 0.86, 0.53)]
    for name, span in (("Front", (-72, 72)), ("Back", (108, 252))):
        parts.append(limb(name, rows, span, 5, us=11, vs=6, tone=WA_COAT, rims="btlr", back=True, thick=0.05, relief=boiled, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 60, 0, 1)))
    yoke = limb("Yoke", [(0.30, 1.055, 0.70), (0.58, 1.03, 0.665), (0.80, 0.90, 0.56)], (112, 248), 5, us=9, vs=3, tone=WA_TRIM, rims="btlr", back=True, thick=0.03, relief=stitched)
    for s in (-1, 1):
        parts += lacing(f"Lace{s}", (s * 1.045, 0, -0.20), WA_TRIM, WA_CORD, 0.90, 0.20, 3, (s, 0, 0))
    parts += [yoke] + wide_belt(WA_TRIM, WA_FIT)
    parts += Q.pouch((-0.66, -0.74, -0.80), WA_TRIM, WA_FIT, 0.19, -10) + Q.pouch((0.66, -0.72, -0.76), WA_COAT, WA_FIT, 0.14, 10)
    parts += [roll("Blanket", [(-0.62, 0.80, -0.42), (0, 0.84, -0.42), (0.62, 0.80, -0.42)], 0.155, WA_WOOL, us=9, sides=10, relief=lambda c: 0.012 * np.sin(c.x * 30))]
    parts += [disc(f"BlanketEnd{s}", (s * 0.63, 0.80, -0.42), (s, 0, 0), 0.155, [(1, 0), (0, 0.02)], WA_WOOL, 12, relief=lambda c: 0.022 * np.abs(np.sin(c.v * 9 + c.u * 3.14))) for s in (-1, 1)]
    return parts + [roll(f"BlanketStrap{s}", [(s * 0.34, 0.825 + 0.165 * math.sin(a), -0.42 + 0.165 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 11)], 0.026, WA_TRIM, us=11, sides=5) for s in (-1, 1)]


def wayfarer_pauldron(left=False):
    """Soft caps; the left one was torn once and carries a sewn patch."""
    parts = [limb("CoatSleeve", [(-0.60, 0.56, 0.56), (-0.42, 0.595, 0.595), (-0.10, 0.58, 0.58), (0.36, 0.575, 0.575)], FULL, 5, us=BOX, vs=5, tone=WA_WOOL, rims="b", thick=0.05, relief=G.folds(12, 0.035)), G.dome(WA_COAT, lambda c: groove(c.eb - 0.045, 0.012, 0.009) + groove(c.eb - 0.08, 0.010, 0.007) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), None, BIG_DOME)]
    parts.append(limb("Guard", [(-0.14, 0.74, 0.73), (0.16, 0.765, 0.755), (0.44, 0.765, 0.755)], (10, 170), 3.4, us=9, vs=3, tone=WA_TRIM, rims="btlr", back=True, thick=0.04, sides=lambda v: 12 * (1 - v) ** 2, relief=stitched))
    if left:
        parts.append(limb("Patch", [(0.02, 0.790, 0.780), (0.16, 0.800, 0.790), (0.32, 0.800, 0.790)], (68, 122), 3.4, us=5, vs=3, tone=leather("#9A7048"), rims="btlr", thick=0.022, relief=lambda c: 0.016 * ((c.e < 0.05) & (((c.x + c.y) % 0.08) < 0.03))))
    return parts


def wayfarer_bracer():
    """A leather guard round the forearm, held by two straps."""
    guard = limb("Guard", [(-0.42, 0.590, 0.590), (0.0, 0.605, 0.605), (0.34, 0.600, 0.600)], FULL, 5.5, us=BOX, vs=3, tone=WA_COAT, rims="bt", back=True, thick=0.045, high=lambda th: 0.12 * A.window(th, 90, 12, 50), relief=stitched)
    straps = [limb(f"Strap{i}", [(z - 0.045, 0.632, 0.632), (z + 0.045, 0.637, 0.637)], FULL, 5.5, us=BOX, vs=2, tone=WA_TRIM, rims="bt", thick=0.035) for i, z in enumerate((-0.26, 0.10))]
    studs = [disc(f"GuardStud{i}", (0.665, 0, z), (1, 0, 0), 0.055, [(1, 0), (0.95, 0.03), (0.6, 0.03), (0.5, 0.005), (0, 0.0)], WA_FIT, 4) for i, z in enumerate((-0.26, 0.10))]
    return G.low_sleeve(WA_WOOL, G.folds(12, 0.03)) + [guard] + straps + studs


def wayfarer_greave():
    """Wool to the knee, a leather knee laced on, and a boot that has been resoled more than once."""
    return H.tall_boot(replace(WAYFARER, trim=WA_TRIM), 2) + [G.knee_guard(WA_COAT, "shield", 0.34, 0.86, 30, stitched)]


# ===================================================================================== Warden of the Gilded Path
WD_IRON, WD_STEEL, WD_SAGE = metal("#6C6C6E", A.ST, rough=0.40), metal("#8A8E90", A.ST, light="#E2E6E6", dark="#2A2C30"), replace(cloth("#66785E"), streak=0.0)
WD_GOLD, WD_HIDE = metal("#B8924A", N.GO), leather("#4E3826")
WARDEN = look(WD_STEEL, WD_STEEL, WD_GOLD, WD_SAGE, WD_HIDE, "shield", edged(), 10, layers=trim(WD_GOLD))


def paved(c, x, z, half=0.17):
    """The Gilded Path itself: paving stones running up the cloth, 0..1 on the joints and the kerbs."""
    row = z / 0.15
    k = np.floor(row)
    joint = np.minimum(np.abs((row % 1) - 0.5 * 0 - 0.0), 1 - (row % 1)) * 0.15
    side = np.abs(((x / (half * 0.95) + 0.5 * (k % 2)) % 1) - 0.5) * half * 0.95
    inside = np.abs(x) < half
    c.kerb = smooth(0.030, 0.020, np.abs(np.abs(x) - half - 0.030))
    c.stone = inside * np.clip(1 - smooth(0.014, 0.006, np.minimum(joint, side)), 0, 1)
    return c


def warden_helm():
    """A mail hood over an arming cap, a steel brow band with the Path's mark, a mail collar across the throat."""
    mail = links(WD_IRON)
    parts = [limb("Coif", [(0.12, 0.66, 0.685), (0.40, 0.675, 0.695), (0.64, 0.565, 0.585), (0.79, 0.32, 0.33), (0.84, 0.004, 0.004)], FULL, 2.6, us=17, vs=5, tone=WD_IRON, rims="b", back=True, thick=0.04, **mail),
             limb("CoifFall", [(-0.64, 0.84, 0.86), (-0.40, 0.73, 0.75), (-0.10, 0.68, 0.70), (0.18, 0.662, 0.687)], (46, 314), 2.6, us=17, vs=5, tone=WD_IRON, rims="blr", back=True, thick=0.04, **mail),
             limb("ArmingEdge", [(-0.44, 0.70, 0.715), (-0.10, 0.650, 0.675), (0.18, 0.645, 0.67)], (41, 319), 2.6, us=15, vs=3, tone=WD_HIDE, rims="lr", back=True, thick=0.05, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 40))),
             limb("Throat", [(-0.64, 0.84, 0.86), (-0.52, 0.76, 0.78), (-0.40, 0.70, 0.72)], (-50, 50), 2.6, us=9, vs=3, tone=WD_IRON, rims="bt", back=True, thick=0.04, high=lambda th: -0.05 * np.clip(1 - near(th, 0) / 40, 0, 1), **mail)]
    band = limb("BrowBand", [(0.14, 0.685, 0.705), (0.24, 0.71, 0.73), (0.36, 0.70, 0.72)], FULL, 2.6, us=19, vs=3, tone=WD_STEEL, rims="bt", back=True, thick=0.045, high=lambda th: 0.16 * np.clip(1 - near(th, 0) / 26, 0, 1), relief=edged(sides="bt"), layers=trim(WD_GOLD, "bt"))
    ridges = [ribbon(f"Rib{i}", [round_head(t, 0.70, 0.34), round_head(t, 0.60, 0.66), round_head(t, 0.33, 0.83), (0, 0, 0.875)], lambda u: 0.13 - 0.05 * u, WD_STEEL, across=(math.cos(rad(t)), math.sin(rad(t)), 0), us=5, vs=3, bow=0.025, thick=0.03, rims="lr", flip=True, relief=lambda c: rivets(c.x % 0.22 - 0.11, c.y - c.height / 2, [(0, 0)], 0.022, 0.016)) for i, t in enumerate((0, 180))]
    return parts + [band] + ridges + stone(WARDEN, (0, -0.765, 0.33), (0, -1, 0.08), 0.062)


def warden_torso():
    """Mail to the thigh under a sage surcoat; the Gilded Path climbs the front of it."""
    mail = links(WD_IRON)
    rows = [(-1.30, 1.06, 0.62), (-0.62, 1.01, 0.575), (-0.2, 1.01, 0.575), (0.3, 1.01, 0.58), (0.62, 1.005, 0.565), (0.80, 0.985, 0.53), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Jack", rows, FULL, 7, us=G.TORSO_US, vs=8, tone=WD_IRON, rims="b", **mail)]
    fold = G.folds(9, 0.030)

    def road(c):
        paved(c, c.P[..., 0], c.P[..., 2] - 0.02 * noise(c.x, c.y, 1.0, 2))
        front = (c.P[..., 1] < 0) * smooth(0.60, 0.52, c.P[..., 2])
        c.gold = front * np.maximum(c.stone, c.kerb)
        return fold(c) * (1 - 0.7 * c.gold) + 0.014 * c.gold + border(c, 0.050, 0.014, 0.012)[0]
    cut = [(-0.86, 1.02, 0.665), (-0.62, 0.99, 0.645), (-0.20, 0.99, 0.65), (0.30, 0.98, 0.665), (0.66, 0.94, 0.62), (0.84, 0.74, 0.50)]
    for name, span in (("SurcoatFront", (-60, 60)), ("SurcoatBack", (120, 240))):
        parts.append(limb(name, cut, span, 5, us=13, vs=6, tone=WD_SAGE, rims="btlr", back=True, thick=0.04, relief=road, bulge=lambda th, z: -0.03 * A.window(th, 180, 44, 14), layers=lambda c, h: [(G.rim_of(c, 0.046), WD_GOLD), (c.gold, WD_GOLD)]))
    collar = limb("Gorget", [(0.60, 0.90, 0.655), (0.74, 0.84, 0.66), (0.88, 0.755, 0.65), (0.98, 0.76, 0.68)], FULL, 3.2, us=19, vs=4, tone=WD_STEEL, rims="bt", back=True, thick=0.045, low=lambda th: -0.13 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=edged(sides="bt"), layers=trim(WD_GOLD, "bt"))
    parts += [collar] + wide_belt(WD_HIDE, WD_GOLD, -0.62, 10)
    parts += [plate(WARDEN, f"Hip{t}", [(-1.10, 1.09, 0.72), (-0.84, 1.07, 0.70), (-0.58, 1.02, 0.64)], t, 17, n=5, belly=0.03) for t in (-90, 90)]
    return parts + Q.pouch((0.60, -0.79, -0.80), WD_HIDE, WD_GOLD, 0.15, 10)


def warden_pauldron():
    mail = links(WD_IRON)
    flutes = lambda c: edged(sides="b")(c) + 0.020 * np.abs(np.cos(c.u * math.pi * 12)) * smooth(0.95, 0.45, c.v) * smooth(0.08, 0.16, c.eb)
    return [limb("CoatSleeve", [(-0.62, 0.575, 0.575), (-0.42, 0.595, 0.595), (-0.10, 0.585, 0.585), (0.36, 0.575, 0.575)], FULL, 5, us=BOX, vs=5, tone=WD_IRON, rims="b", back=True, thick=0.045, **mail),
            G.dome(WD_STEEL, flutes, trim(WD_GOLD, "b"), BIG_DOME)] + G.lames(WD_STEEL, ((-0.20, 0.755, 0.30), (0.00, 0.770, 0.30)), edged(), trim(WD_GOLD), low=lambda th: -0.07 * np.clip(1 - near(th, 90) / 34, 0, 1)) + \
        [disc("RoadStone", (0.775, 0, 0.32), (1, 0, 0.12), 0.13, [(1, -0.03), (0.94, 0.035), (0.72, 0.04), (0.62, 0.012), (0, 0.03)], WD_GOLD, 10)]


def warden_bracer():
    mail = links(WD_IRON)
    sleeve = limb("Sleeve", [(-0.50, 0.55, 0.55), (0.0, 0.56, 0.56), (0.44, 0.55, 0.55)], FULL, 6, us=BOX, vs=4, tone=WD_IRON, rims="", **mail)
    ribs = lambda c: 0.030 * np.abs(np.cos(c.u * math.pi * 14)) * smooth(0.03, 0.07, c.e)
    splints = [G.vambrace(WD_STEEL, lambda c: edged(sides="bt")(c) + ribs(c), trim(WD_GOLD, "bt"))]
    bands = [limb(f"Strap{i}", [(z - 0.045, 0.650, 0.650), (z + 0.045, 0.655, 0.655)], FULL, 5.5, us=BOX, vs=2, tone=WD_HIDE, rims="bt", back=True, thick=0.030) for i, z in enumerate((-0.27, 0.12))]
    return [sleeve, A.joint(replace(WD_IRON, base="#55555A"), A.ELBOW)] + splints + bands


def warden_glove():
    """A mail mitten on a leather glove, a steel plate over the knuckles."""
    return [S.glove(WD_HIDE), limb("Cuff", [(0.02, 0.60, 0.60), (0.14, 0.615, 0.615), (0.24, 0.62, 0.62)], FULL, 5.5, us=BOX, vs=3, tone=WD_IRON, rims="tb", back=True, thick=0.035, **links(WD_IRON)),
            plate(WARDEN, "Back", [(-0.17, 0.59, 0.59), (0.0, 0.605, 0.605), (0.14, 0.60, 0.60)], 90, 36, tone=WD_STEEL, belly=0.02, thick=0.04, us=5)]


def warden_greave():
    """A riding boot with a steel shin."""
    boot = H.tall_boot(H.Pelt(WD_HIDE, WD_HIDE, WD_SAGE, hair("#333333"), hair("#666666"), WD_GOLD, ()), 0)
    shin = plate(WARDEN, "Shin", [(-0.56, 0.62, 0.65), (-0.26, 0.625, 0.67), (0.05, 0.62, 0.665)], 0, 31, "shield", n=5, belly=0.06)
    return boot + [shin, G.knee_guard(WD_STEEL, "arch", 0.26, 0.90, 31, layers=trim(WD_GOLD))]


# ===================================================================================== Vanguard (the armouries of Auramvale)
VG_STEEL, VG_GILT, VG_RED = metal("#C2C8D0", A.ST, light="#FFFFFF", dark="#4A505A", rough=0.30), metal("#C89C46", N.GO), cloth("#7E1F2C")
VG_HIDE = leather("#3A2420")
VANGUARD = look(VG_STEEL, VG_STEEL, VG_GILT, VG_RED, VG_HIDE, "lancet", edged(), 14, layers=trim(VG_GILT))


def prow(c, x, z, lift=0.0):
    """Chevrons meeting on the middle line like the bow of a ship: 0..1 on their gilt lines."""
    k = (z - 0.75 * np.abs(x) - lift) / 0.30
    return smooth(0.030, 0.018, np.abs((k % 1) - 0.5) * 0.30)


def vanguard_helm():
    """A closed helm drawn forward to a prow, with a gilt comb and a crimson plume laid back over it."""
    flute = lambda c: 0.022 * np.abs(np.cos(c.u * math.pi * 10)) * smooth(0.95, 0.5, c.v) * smooth(0.02, 0.12, c.eb)
    parts = G.skull(VG_STEEL, flute, [(0.06, 0.70, 0.73), (0.40, 0.71, 0.74), (0.66, 0.60, 0.63), (0.82, 0.33, 0.35), (0.87, 0.004, 0.004)], -0.60, 58, trim(VG_GILT, "b"))
    breath = lambda a, z: smooth(0.012, 0.005, np.abs(((z + 0.75 * a + 0.02) / 0.075) % 1 - 0.5) * 0.075) * (a > 0.10) * (a < 0.34) * smooth(-0.50, -0.48, z) * smooth(-0.21, -0.23, z)
    parts += G.face(VG_STEEL, ((0.06, -0.085, 0.012), (0.28, -0.040, 0.024), (0.52, 0.02, 0.012)), lambda a, z, c: 0.10 * np.clip(1 - a / 0.34, 0, 1) * smooth(-0.62, -0.30, z) * smooth(0.16, -0.10, z), breath, rim=VG_GILT, nose=0.02, bulge=0.09)
    parts += [G.ring("Band", VG_GILT, 0.19, 0.045)]
    for s in (-1, 1):  # gilt wings swept back from the hinge, the armoury's mark
        parts.append(disc(f"Hinge{s}", (s * 0.735, -0.02, 0.10), (s, 0, 0), 0.13, [(1, -0.03), (0.94, 0.04), (0.66, 0.045), (0.56, 0.015), (0, 0.045)], VG_GILT, 12))
        for i, (y, z, w) in enumerate(((0.62, 0.30, 0.17), (0.66, 0.50, 0.17), (0.60, 0.70, 0.16))):
            parts.append(shard(f"Wing{s}{i}", (s * 0.75, 0.02, 0.12 + 0.04 * i), (s * (0.80 + 0.02 * i), y, z), w, VG_GILT, (s, 0, 0.05), thick=0.035, belly=0.55, us=3, vs=(0, 0.35, 0.7, 1), rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 26 + 5 * np.abs(c.u - 0.5)))))
    spine = [(0, -0.72, 0.42), (0, -0.56, 0.72), (0, -0.16, 0.92), (0, 0.32, 0.86), (0, 0.66, 0.54), (0, 0.76, 0.20)]
    parts.append(roll("Comb", spine, lambda u: 0.070 - 0.02 * np.abs(2 * np.asarray(u) - 1), VG_GILT, us=13, sides=6, relief=lambda c: 0.012 * np.sin(c.x * 36)))
    for i, (w, up, back) in enumerate(((0.30, 0.20, 0.30), (0.26, 0.10, 0.46), (0.22, 0.00, 0.60))):
        path = [(0, -0.34 + 0.10 * i, 0.90 + 0.02 * i), (0, 0.02 + 0.08 * i, 1.12 - 0.05 * i + up * 0.4), (0, 0.52 + 0.06 * i, 1.02 - 0.12 * i + up * 0.3), (0, 0.86 + back * 0.12, 0.56 - 0.16 * i), (0, 0.92 + back * 0.10, 0.10 - 0.20 * i)]
        parts.append(roll(f"Plume{i}", path, lambda u, w=w: w * 0.55 * np.sin(np.clip(0.18 + 0.86 * np.asarray(u), 0, 1) * math.pi) ** 0.8 + 0.012, VG_RED, us=13, sides=8, relief=lambda c: 0.034 * np.abs(np.sin(c.x * 26 + 2.0 * noise(c.x, c.y, 1.4, 3)))))
    return parts


def vanguard_torso():
    """Breast and back drawn to a prow, chevrons of gilt climbing it, the armoury's sun over the heart."""
    def bow(c):
        front = c.P[..., 1] < 0
        c.gilt = front * prow(c, c.P[..., 0], c.P[..., 2], 0.02) * smooth(0.60, 0.50, c.P[..., 2]) * smooth(0.90, 0.70, np.abs(c.P[..., 0]))
        k = (c.P[..., 2] - 0.75 * np.abs(c.P[..., 0]) - 0.02) / 0.30
        return front * 0.030 * ((k + 0.5) % 1) * smooth(0.72, 0.60, c.P[..., 2]) + 0.012 * c.gilt + border(c, 0.046, 0.028, 0.014, "bt")[0]
    parts = G.robe(VANGUARD) + [G.shell(VG_STEEL, bow, lambda c, h: [(c.gilt, VG_GILT), (G.rim_of(c, 0.046, "bt"), VG_GILT)], keel=0.13)]
    parts += [limb("Gorget", [(0.56, 0.96, 0.72), (0.74, 0.86, 0.69), (0.90, 0.76, 0.67), (1.02, 0.79, 0.72)], FULL, 3.2, us=21, vs=4, tone=VG_STEEL, rims="bt", back=True, thick=0.05, low=lambda th: -0.20 * np.clip(1 - near(th, 0) / 42, 0, 1), bulge=lambda th, z: -0.06 * A.window(th, 180, 44, 14) * smooth(0.9, 0.7, z), relief=edged(sides="bt", wide=0.042), layers=trim(VG_GILT, "bt", 0.042))]
    parts += [G.star("Sun", (0, -0.835, 0.30), (0, -1, 0.05), 0.20, VG_GILT, 12, 0.62, 0.05)] + stone(VANGUARD, (0, -0.875, 0.30), (0, -1, 0.05), 0.085, 1.2)
    for i, (z, w) in enumerate(((-0.80, 1.04), (-0.98, 1.075), (-1.16, 1.11))):  # a lamed fauld, each lame pointed like the breast
        parts.append(limb(f"Fauld{i}", [(z - 0.10, w, w - 0.36), (z + 0.03, w - 0.01, w - 0.37), (z + 0.14, w - 0.05, w - 0.41)], (-42, 42), 5, us=9, vs=3, tone=VG_STEEL, rims="btlr", back=True, thick=0.045, low=lambda th: -0.09 * np.clip(1 - near(th, 0) / 30, 0, 1), relief=edged(), layers=trim(VG_GILT)))
    parts += [plate(VANGUARD, f"Tasset{t}", [(-1.24, 1.10, 0.74), (-0.88, 1.08, 0.72), (-0.58, 1.02, 0.64)], t, 22, n=5, belly=0.05) for t in (-84, 84)]
    return parts + G.belt(VG_HIDE, VG_GILT, -0.62, 0.08, segs=12)


def vanguard_pauldron():
    """A deep fluted cap with the sun on it, and three swept lames."""
    ray = lambda c: edged(sides="b")(c) + 0.026 * np.abs(np.cos(c.u * math.pi * 9)) * smooth(0.98, 0.5, c.v) * smooth(0.06, 0.16, c.eb)
    return [G.arm(VG_RED), G.dome(VG_STEEL, ray, trim(VG_GILT, "b"), BIG_DOME)] + \
        G.lames(VG_STEEL, ((-0.38, 0.745, 0.32), (-0.18, 0.760, 0.32), (0.02, 0.770, 0.32)), edged(), trim(VG_GILT), 92, low=lambda th: -0.12 * np.clip(1 - near(th, 90) / 40, 0, 1)) + [G.star("ArmSun", (0.765, 0, 0.46), (1, 0, 0.22), 0.16, VG_GILT, 12, 0.62, 0.05)]


def vanguard_bracer():
    chev = lambda c: smooth(0.018, 0.010, np.abs(((c.y - 0.5 * np.abs(c.u - 0.75) * c.width) / 0.20) % 1 - 0.5) * 0.20)
    couter = S.poleyn("Couter", [(0.10, 0.625, 0.635), (0.34, 0.645, 0.655), (0.60, 0.60, 0.61)], "lancet", VG_STEEL, 34, n=4.5, edge=lambda c: border(c, 0.030, 0.018, 0.012)[0], layers=trim(VG_GILT))
    return G.low_sleeve(VG_RED) + [G.vambrace(VG_STEEL, lambda c: edged()(c) + 0.010 * chev(c) * smooth(0.05, 0.08, c.e), lambda c, h: [(chev(c) * smooth(0.05, 0.08, c.e), VG_GILT), (G.rim_of(c, 0.036), VG_GILT)])] + K.turned([couter], 90)


def vanguard_greave():
    chev = lambda c: smooth(0.018, 0.010, np.abs(((c.P[..., 2] - 0.7 * np.abs(c.P[..., 0])) / 0.24) % 1 - 0.5) * 0.24) * (c.P[..., 1] < 0) * smooth(0.50, 0.46, np.abs(c.P[..., 0]))
    return G.greave(VG_STEEL, lambda c: edged(sides="bt")(c) + 0.010 * chev(c), lambda c, h: [(chev(c) * smooth(0.05, 0.08, np.minimum(c.eb, c.et)), VG_GILT), (G.rim_of(c, 0.036, "bt"), VG_GILT)], VG_RED) + [G.knee_guard(VG_STEEL, "spire", 0.28, 0.98, 30, layers=trim(VG_GILT))]


# ===================================================================================== Warlord
WL_BLACK, WL_BRASS, WL_WINE = metal("#34343A", I.IR, rough=0.40, light="#8E8E9A", dark="#0E0E12"), metal("#A07C3E", N.GO, dark="#2E200C"), cloth("#4A1826")
WL_HIDE, WL_BONE = leather("#221C1E"), Tone("#4A4442", "#9C948A", "#1A1614", rough=0.45, metal=0.1, streak=0.12, mottle=0.12, shine=0.2, edge=0.7)
WARLORD = look(WL_BLACK, WL_BLACK, WL_BRASS, WL_WINE, WL_HIDE, "spire", edged(), 6, layers=trim(WL_BRASS))
WL_PELT = H.Pelt(WL_HIDE, WL_HIDE, WL_WINE, hair("#2A2628"), hair("#6E6468"), WL_BRASS, (), True)


def spike(name, a, b, r, tone=None):
    """A forged spike on a collar."""
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    return [roll(name, [a, a + (b - a) * 0.5, b], lambda u: r * (1.02 - np.asarray(u)) ** 0.85, tone or WL_BLACK, us=3, sides=6), roll(name + "Collar", [a - d * 0.02, a + d * 0.05], r * 1.45, WL_BRASS, us=2, sides=6)]


def warlord_helm():
    """Horns bowed forward over a mask of iron teeth. The mask lifts; nobody has been glad of it."""
    parts = G.skull(WL_BLACK, lambda c: 0.045 * np.abs(np.cos(c.u * math.pi * 7)) ** 3 * smooth(0.98, 0.6, c.v), [(0.06, 0.71, 0.74), (0.40, 0.73, 0.76), (0.66, 0.62, 0.65), (0.82, 0.34, 0.36), (0.88, 0.004, 0.004)], -0.62, 58, trim(WL_BRASS, "b"))
    teeth = lambda a, z: smooth(0.012, 0.004, np.abs(((a + 0.06) / 0.12) % 1 - 0.5) * 0.12 - 0.030 * np.clip((-0.22 - z) / 0.26, 0, 1)) * smooth(-0.20, -0.23, z) * smooth(-0.53, -0.50, z) * (a < 0.42)
    parts += G.face(WL_BLACK, ((0.10, -0.115, 0.010), (0.28, -0.050, 0.030), (0.50, 0.040, 0.014)), lambda a, z, c: 0.050 * smooth(0.06, 0.0, np.abs(z - 0.02 - 0.42 * a + 0.02)) * (a < 0.52) - 0.015 * teeth(a, z) + 0.025 * smooth(0.02, 0.0, np.abs(z + 0.20)), teeth, rim=WL_BRASS, nose=0.05, bulge=0.085)
    for s in (-1, 1):
        parts += [horn(f"Horn{s}", [(s * 0.60, -0.10, 0.42), (s * 0.96, -0.02, 0.50), (s * 1.18, -0.16, 0.78), (s * 1.12, -0.42, 1.10), (s * 0.94, -0.58, 1.30)], 0.185, WL_BONE, 10, 8, relief=lambda c: 0.022 * np.abs(np.sin(c.x * 21)) * smooth(1.0, 0.5, c.u)), roll(f"HornCollar{s}", [(s * 0.63, -0.095, 0.425), (s * 0.77, -0.065, 0.455)], 0.215, WL_BRASS, us=2, sides=9)]
    parts += [shard(f"Crown{t}", round_head(t, 0.72, 0.14), round_head(t, 0.80, 0.14 + h), 0.17, WL_BLACK, (math.sin(rad(t)), -math.cos(rad(t)), 0), thick=0.045, belly=0.3, us=3, vs=(0, 0.4, 0.75, 1), rims="btlr", back=True, layers=lambda c, h_: [(smooth(0.026, 0.016, c.e), WL_BRASS)]) for t, h in ((0, 0.58), (-26, 0.36), (26, 0.36))]
    return parts + [G.ring("Band", WL_BRASS, 0.17, 0.05)] + stone(WARLORD, (0, -0.80, 0.27), (0, -1, 0), 0.075)


def warlord_torso():
    """Bands of black plate closed over each other like ribs, a pelt behind the neck, chains across the wound in the middle."""
    def ribbed(c):
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        k = (z + 0.34 * x + 0.10) / 0.205
        c.seam = smooth(0.018, 0.006, np.minimum(k % 1, 1 - k % 1) * 0.205) * smooth(0.66, 0.60, z)
        return 0.058 * (1 - k % 1) * smooth(0.72, 0.62, z) + border(c, 0.045, 0.028, 0.014, "bt")[0]
    parts = G.robe(WARLORD, G.folds(12, 0.04)) + [G.shell(WL_BLACK, ribbed, lambda c, h: [(c.seam, A.BLACK), (G.rim_of(c, 0.045, "bt"), WL_BRASS)], keel=0.09)]
    parts.append(H.pelt("Ruff", [(0.46, 1.06, 0.74), (0.68, 1.03, 0.75), (0.86, 0.90, 0.77), (0.97, 0.80, 0.74)], (24, 336), WL_PELT, us=25, n=4.0, ragged=0.13, size=0.22, sides=H.parted(40)))
    parts += [disc("Boss", (0, -0.80, 0.12), (0, -1, 0), 0.22, [(1, -0.04), (0.95, 0.05), (0.72, 0.06), (0.62, 0.02), (0, 0.05)], WL_BRASS, 6, relief=lambda c: 0.018 * np.abs(np.cos(c.u * math.pi * 6)) * (c.v > 0.3))] + stone(WARLORD, (0, -0.85, 0.12), (0, -1, 0), 0.095, 1.2)
    chain = lambda c: 0.020 * np.sin(c.x * 60) + 0.010 * np.sin(c.y * 40)
    parts += [roll(f"Chain{s}{i}", [(s * 0.17, -0.815, 0.12 + dz), (s * 0.44, -0.785, 0.16 + 2.0 * dz), (s * 0.70, -0.72, 0.34 + 2.6 * dz)], 0.030, WL_BRASS, us=9, sides=5, relief=chain) for s in (-1, 1) for i, dz in enumerate((0.06, -0.10))]
    parts += [plate(WARLORD, f"Fauld{t}", [(-1.26, 1.10, 0.75), (-0.88, 1.08, 0.73), (-0.56, 1.02, 0.64)], t, 21, n=5, belly=0.05) for t in (-88, -40, 0, 40, 88)]
    return parts + G.belt(WL_HIDE, WL_BRASS, -0.60, 0.09, segs=6)


def warlord_pauldron():
    spikes = [q for i, (y, z, w, r) in enumerate(((-0.30, 0.56, 0.96, 0.085), (0.0, 0.62, 1.16, 0.105), (0.30, 0.56, 0.96, 0.085))) for q in spike(f"Spike{i}", (0.55, y, z + 0.06), (w, y * 1.25, z + 0.46), r)]
    return [G.arm(WL_WINE, G.folds(12, 0.035)), G.dome(WL_BLACK, edged(sides="b"), trim(WL_BRASS, "b"), BIG_DOME)] + \
        G.lames(WL_BLACK, ((-0.40, 0.745, 0.34), (-0.18, 0.765, 0.34), (0.04, 0.775, 0.32)), edged(), trim(WL_BRASS), 94, low=lambda th: -0.10 * np.abs(((np.asarray(th) - 90) / 31) % 1 - 0.5) * 2) + spikes


def warlord_bracer():
    fins = [shard(f"Fin{i}", (0.62, 0, -0.30 + 0.24 * i), (0.86, 0, -0.06 + 0.27 * i), 0.20, WL_BLACK, (0, -1, 0), thick=0.04, belly=0.35, us=3, rims="btlr", back=True, layers=lambda c, h: [(smooth(0.026, 0.016, c.e), WL_BRASS)]) for i in range(2)]
    return G.low_sleeve(WL_WINE, G.folds(12, 0.03)) + [G.vambrace(WL_BLACK, lambda c: edged()(c) + 0.036 * (1 - (c.y / 0.19) % 1) * smooth(0.04, 0.07, c.e), trim(WL_BRASS))] + fins


def warlord_glove():
    """Clawed at the knuckles."""
    claws = [roll(f"Claw{i}", [(0.60, y, -0.02), (0.70, y, -0.12), (0.68, y, -0.27)], lambda u: 0.055 * (1.02 - np.asarray(u)) ** 0.7, WL_BRASS, us=4, sides=5) for i, y in enumerate((-0.33, -0.11, 0.11, 0.33))]
    return G.gauntlet(WARLORD) + claws


def warlord_cuisse():
    """A black thigh plate over the wine cloth; the fur sits on the boot below it."""
    return G.thigh(WL_WINE, G.folds(12, 0.03)) + [limb("Plate", [(-0.44, 0.585, 0.61), (-0.10, 0.60, 0.635), (0.30, 0.59, 0.62)], (-52, 118), 5.5, us=9, vs=4, tone=WL_BLACK, rims="btlr", back=True, thick=0.045, relief=edged(), layers=trim(WL_BRASS))]


def warlord_greave():
    return G.greave(WL_BLACK, lambda c: edged(sides="bt")(c) + 0.034 * (1 - (c.y / 0.22) % 1) * smooth(0.05, 0.08, np.minimum(c.eb, c.et)), trim(WL_BRASS, "bt"), WL_WINE) + [G.knee_guard(WL_BLACK, "spire", 0.26, 0.92, 30, layers=trim(WL_BRASS))] + spike("KneeSpike", (0, -0.74, 0.58), (0, -1.04, 0.74), 0.080) + \
        [H.pelt("BootFur", [(0.16, 0.645, 0.665), (0.30, 0.655, 0.675), (0.42, 0.61, 0.62)], (40, 320), WL_PELT, us=15, n=5.0, ragged=0.07, size=0.20)]


def warlord_boot():
    return G.shoe(WL_HIDE, plates=WL_BLACK) + spike("ToeSpike", (0, -0.93, -0.03), (0, -1.16, 0.05), 0.065)


# =====================================================================================
_iron_shoe = lambda m, t: (lambda: G.shoe(m.leather, plates=t))
BUILDERS = {
    "Wayfarer": dict(Helm=wayfarer_helm, Torso=wayfarer_torso, Pauldron=wayfarer_pauldron, PauldronL=lambda: wayfarer_pauldron(True), Bracer=wayfarer_bracer, Glove=lambda: H.gloves(WAYFARER), Cuisse=lambda: H.breeches(WAYFARER), Greave=wayfarer_greave, Boot=lambda: H.shoes(WAYFARER)),
    "Warden": dict(Helm=warden_helm, Torso=warden_torso, Pauldron=warden_pauldron, Bracer=warden_bracer, Glove=warden_glove, Cuisse=lambda: G.thigh(WD_IRON, linked, links(WD_IRON)["layers"]), Greave=warden_greave, Boot=lambda: G.shoe(WD_HIDE)),
    "Vanguard": dict(Helm=vanguard_helm, Torso=vanguard_torso, Pauldron=vanguard_pauldron, Bracer=vanguard_bracer, Glove=lambda: G.gauntlet(VANGUARD), Cuisse=lambda: G.thigh(VG_RED), Greave=vanguard_greave, Boot=_iron_shoe(VANGUARD, VG_STEEL)),
    "Warlord": dict(Helm=warlord_helm, Torso=warlord_torso, Pauldron=warlord_pauldron, Bracer=warlord_bracer, Glove=warlord_glove, Cuisse=warlord_cuisse, Greave=warlord_greave, Boot=warlord_boot),
}
DRAPES = {
    "Wayfarer": [("SplitSkirtKnee", "#8A6240")],
    "Warden": [("ArmingSkirt", "#74876A"), ("FoldedTabard", "#74876A")],
    "Vanguard": [("ArmingSkirt", "#8E2636"), ("FoldedCape", "#8E2636")],
    "Warlord": [("ArmingSkirtLong", "#54202E"), ("TornCape", "#5E2232")],
}
HINGES = {"VanguardHelm": A.hinge(0.14), "WarlordHelm": A.hinge(0.14)}
G.seated(BUILDERS, DRAPES, ("Warlord",))  # its fur already covers the cape's top
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
