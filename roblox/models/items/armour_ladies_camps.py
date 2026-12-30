"""Lumengard's paladins and the Inquisition, the female versions: one idea for each camp of the war city (owner, Dec 30).

Purpose: the pairs to armour_camps.py. The six camps share the city's stone, set flush in the breast, dull and unlit; the Inquisition has none.
The wall of names (Thanatos) = tablets of slate cut with the names of the dead over violet cloth, the wall itself across her brow; the lowest rows still wait.
Dependencies: camps_kit.py (tones, names, stone; shared with his), armour_ladies_legend.py, armour_ladies_hunt.py, armour_ladies_myth.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import copy
import math
from dataclasses import replace

import numpy as np

import armour_head_fit
import armour_ladies_hunt as L
import armour_lady_helms as W
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import camps_forge as F
import camps_kit as C
import camps_steel as T
import camps_weave as V
import lady_kit as Y
import plate as K
from armour_cuts import shade
from armour_ladies_legend import arm_plate, body, forearm, shin, shoes
from armour_ladies_myth import rim_of
from armour_ladies_realms import to_cheeks
from armour_smith import FULL, near
from plate import disc, limb, noise, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG

# ===================================================================================== The wall of names, Thanatos
SLATE, DARK, LIGHT, VIOLET = C.SLATE, C.SLATE_DARK, C.SLATE_PALE, C.VIOLET
PITCH = A.PITCH
IRON, WOOD = K.Tone("#7E8288", "#C4C8CC", "#33363A", rough=0.45), K.Tone("#7A5E42", "#A5865F", "#3E2D1E", rough=0.7, metal=0.0, streak=0.06)
HIGH = 0.20  # studs a row: lower ones close up into brickwork at a few steps' distance


def hewn(empty=0, seed=1, high=HIGH, field=None, **kw):
    """The kit's tablet; field(c) 0..1 keeps the writing to a part of the plate."""
    made = C.tablet(empty=empty, seed=seed, high=high, **kw)
    if field is None:
        return made
    paint, bare = made["layers"], C.tablet(empty=99, seed=seed, high=high, **kw)["relief"]
    return dict(relief=lambda c: bare(c) + (made["relief"](c) - bare(c)) * field(c), layers=lambda c, h: [(m * field(c), tone) for m, tone in paint(c, h)])


def standing(name, t, half, foot, tall, off, tone, seed, point=0.0, lean=0.26, empty=0, **kw):
    """A slab standing upright on the brow, turned to face away from the head at angle t; point = studs its middle rises over its shoulders."""
    a = math.radians(t)
    root = W.skin(np.array(float(t)), np.array(foot), off)
    across, way = np.array((math.cos(a), math.sin(a), 0.0)), np.array((-math.sin(a) * lean, math.cos(a) * lean, 1.0))  # it leans back with the hood

    whole = tall + point
    knee = tall / whole  # a row of its own where the gable starts, so the writing below it is not pulled askew

    def base(u, v):
        s = 2 * u - 1
        z = np.minimum(v, knee) * whole + np.maximum(v - knee, 0) * whole * (1 - np.abs(s) ** 1.7)  # a worn, round-shouldered point
        bow = 0.16 * half * s ** 2  # and a face that follows her brow
        return root + (s * half)[..., None] * across + z[..., None] * way + bow[..., None] * np.array((-math.sin(a), math.cos(a), 0.0))
    made = hewn(empty, seed, 0.17, margin=0.040, top=0.030, field=lambda c: 1.0 * (c.v < knee + 0.01))
    return K.surface(name, base, 7, [0, knee, 1] if point else 2, tone, thick=0.060, rims="btlr", back=True, **made, **kw)


def names_helm():
    """A close violet hood drawn up to a point, and the wall of names across her brow: a pointed tablet in the middle, two low wings."""
    pleat = lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 14)) * smooth(0.06, 0.34, c.eb) + 0.008 * (noise(c.x, c.y, 2.2, 5) - 0.5)
    side = to_cheeks(limb("Hood", [(-0.80, 0.860, 0.850), (-0.56, 0.790, 0.768), (-0.40, 0.740, 0.700), (-0.20, 0.730, 0.690)], (52, 308), 2.4, us=21, vs=5, tone=VIOLET, at=SNUG, rims="blr", back=True, thick=0.045, relief=pleat))
    chin = limb("Chin", [(-0.70, 0.680, 0.690), (-0.57, 0.660, 0.665), (-0.46, 0.645, 0.645)], (-66, 66), 2.2, us=11, vs=3, tone=VIOLET, rims="btlr", back=True, thick=0.035, relief=lambda c: 0.012 * np.abs(np.sin(c.v * 7)), high=lambda th: 0.10 * smooth(30, 60, near(th, 0)))
    # one cloth from the peak down to the nape; at the brow it is cut away for the face
    low = lambda th: 0.03 - 0.86 * smooth(47, 60, near(th, 0)) - 0.10 * smooth(110, 180, near(th, 0))
    top = limb("Crown", [(0.215, 0.778, 0.725), (0.46, 0.764, 0.712), (0.66, 0.640, 0.600), (0.86, 0.445, 0.430), (1.06, 0.255, 0.250), (1.24, 0.075, 0.075), (1.27, 0.004, 0.004)], FULL, 2.3, us=[-180, -158, -136, -114, -92, -75, -61, -46, -30, -15, 0, 15, 30, 46, 61, 75, 92, 114, 136, 158, 180], vs=[0, 0.30, 0.52, 0.66, 0.80, 0.94, 1], tone=VIOLET, at=SNUG, rims="b", back=True, thick=0.045, low=low, relief=pleat)
    wall = [standing("Middle", 0, 0.300, 0.250, 0.54, 0.030, SLATE, 3, point=0.26)]
    for s in (-1, 1):
        wall.append(standing(f"Wing{s}", s * 43, 0.255, 0.235, 0.345, 0.060, DARK, 5 + s, point=0.095, lean=0.16))
    # and the wall goes on behind her: three tablets down the back of the hood
    wall += [standing(f"Behind{i}", 180, 0.245, 0.215 - 0.285 * i, 0.255, 0.050, (SLATE, DARK, SLATE)[i], 31 + i, lean=0.0, empty=i // 2) for i in range(3)]
    return [side, chin, top, *wall]


def names_torso():
    """Her breast is one leaf of the wall: two columns of names, between them a bare strip with the stone of the city, ruled and waiting."""
    leaf = lambda c: c.P[..., 2] > 0.02
    column = lambda c: np.where(leaf(c), smooth(0.235, 0.255, np.abs(c.P[..., 0])), 1.0) * smooth(0.03, 0.06, np.abs(c.P[..., 2] - 0.02))
    cut = hewn(0, 11, 0.19, column, sides="b")

    def relief(c):
        x, front = np.abs(c.P[..., 0]), c.P[..., 1] < 0
        joint = np.minimum(np.where(c.P[..., 2] > 0.02, np.abs(x - 0.215), 9.0), np.abs(c.P[..., 2] - 0.02))
        rule = smooth(0.008, 0.003, np.abs((c.P[..., 2] / 0.115) % 1 - 0.5) * 0.115) * (x < 0.17) * front * (c.P[..., 2] > 0.06) * (c.P[..., 2] < 0.36)
        return cut["relief"](c) - 0.020 * smooth(0.014, 0.006, joint) - 0.008 * rule
    parts = [Y.bodice(VIOLET), Y.neck(VIOLET, 0.86), L.fitted("Leaf", SLATE, 0.056, -0.42, 0.77, relief=relief, layers=cut["layers"], us=[-180, -170, -160, -150, -138, -118, -90, -62, -45, -30, -15, 0, 15, 30, 45, 62, 90, 118, 138, 150, 160, 170, 180])]
    parts.append(L.soft_collar(VIOLET, 0.085, 0.875, 0.64))
    parts += C.wall_stone(L.chest(0, 0.44, 0.075), (0, -1, 0.05), 0.135)
    parts += [Y.yoke(VIOLET), Y.ring("Belt", -0.62, 0.20, 0.092, PITCH, lip=0.0, rims="bt", back=True, relief=lambda c: 0.010 * rim_of(c, 0.022, "bt"))]
    # the mason's chisel and her small mallet, short and blunt, in a loop at the left hip
    a = np.array(body(0.80, -0.60, 0.150))
    parts.append(roll("Chisel", [tuple(a + (-0.07, 0, 0.17)), tuple(a + (-0.07, 0, 0.13)), tuple(a + (-0.07, 0, -0.02)), tuple(a + (-0.07, 0, -0.16))], lambda u: np.interp(u, [0, 0.10, 0.5, 1], [0.040, 0.032, 0.028, 0.034]), IRON, us=5, sides=6))
    parts.append(roll("Haft", [tuple(a + (0.08, 0, 0.12)), tuple(a + (0.08, 0, -0.18))], 0.024, WOOD, us=3, sides=6))
    parts.append(roll("Mallet", [tuple(a + (-0.03, 0, 0.18)), tuple(a + (0.19, 0, 0.18))], 0.062, WOOD, us=3, sides=8))
    parts.append(K.panel("Loop", tuple(a + (0.0, -0.030, 0)), [(-0.065, 0.165, 0.0), (0.045, 0.165, 0.0)], PITCH, us=5, bow=0.030, vs=2, rims="btlr", back=True, thick=0.025, relief=lambda c: 0.008 * rim_of(c, 0.018, "bt")))
    return parts


def names_pauldron():
    """Three tablets laid over each other like courses of the wall, the middle one the broadest."""
    lift = lambda th: 0.10 * A.window(th, -90, 50, 24)
    around = [-14, 0, 31, 45, 59, 90, 121, 135, 149, 180, 194]
    foot = limb("Tablet0", [(-0.02, 0.605, 0.605), (0.30, 0.610, 0.610)], (-14, 194), 12, us=around, vs=2, tone=DARK, rims="blr", back=True, thick=0.045, **hewn(0, 14, 0.19, margin=0.06, top=0.0))
    wide = limb("Tablet1", [(0.270, 0.690, 0.685), (0.530, 0.690, 0.685), (0.545, 0.600, 0.600)], (-10, 190), 12, us=[-10, *around[1:-1], 190], vs=[0, 0.74, 1], tone=SLATE, rims="blr", back=True, thick=0.05, **hewn(0, 15, 0.19, margin=0.05, top=0.06))
    sides = hewn(0, 16, 0.19, margin=0.035)
    up = lambda c: 1.0 * (c.P[..., 2] < 0.735)  # no writing and no rules on its upper face: they would close in rings there
    top = limb("Tablet2", [(0.50, 0.622, 0.622), (0.735, 0.618, 0.618), (0.760, 0.585, 0.585), (0.770, 0.004, 0.004)], FULL, 12, us=A.BOX, vs=[0, 0.255, 0.30, 1], tone=LIGHT, rims="b", back=True, thick=0.045, low=lift, relief=lambda c: sides["relief"](c) * up(c) + 0.010 * K.noise3(c.P, 0.5, 3) * (1 - up(c)), layers=lambda c, h: [(m * up(c), t) for m, t in sides["layers"](c, h)])
    return [Y.sleeve(VIOLET), foot, wide, top]


def names_bracer():
    return [*Y.under(VIOLET), Y.drum(A.ELBOW, VIOLET), forearm(SLATE, high=0.10, **hewn(0, 21, 0.21))]


def names_cuisse():
    return [Y.hose(shade(VIOLET, 0.8))]


def names_greave():
    return [Y.hose(shade(VIOLET, 0.8), True), Y.drum(A.KNEE, shade(VIOLET, 0.8)), shin(SLATE, high=0.10, **hewn(1, 23, 0.21))]


# ===================================================================================== The furnace, Agni
def _sewn(c):
    """A line of stitches just inside every edge."""
    edge = np.minimum(np.minimum(c.eb, c.et), c.es)
    return smooth(0.010, 0.005, np.abs(edge - 0.045)) * (np.abs(((c.x + c.y) / 0.07) % 1 - 0.5) < 0.30)


def worn_hide(c):
    return 0.016 * (noise(c.x, c.y, 2.2, 5) - 0.5) - 0.008 * _sewn(c)


STITCH = lambda c, h: [(0.8 * _sewn(c), shade(F.HIDE, 1.55))]


def furnace_helm():
    """The bellows of the forge as a cap: red leather in deep folds from brow to nape, held between two iron boards that also guard her cheeks."""
    fold = lambda c: np.abs(np.sin(c.P[..., 0] * math.pi / 0.150)) ** 0.7  # the folds run from front to back
    cap_ = limb("Bellows", [(0.225, 0.758, 0.728), (0.44, 0.745, 0.722), (0.64, 0.665, 0.672), (0.80, 0.520, 0.545), (0.90, 0.300, 0.330), (0.93, 0.004, 0.004)], FULL, 2.5, us=25, vs=[0, 0.22, 0.44, 0.62, 0.82, 1], tone=F.HIDE, at=SNUG, rims="b", back=True, thick=0.045, low=Y.nape(0.34), relief=lambda c: 0.052 * fold(c), layers=lambda c, h: [(0.62 * smooth(0.42, 0.10, fold(c)), F.SOOT)])
    parts = [cap_]
    parts.append(Y.circlet("Brow", F.IRON, 0.270, 0.110, 0.075, 0.30, **F.riveted(0.22, 0.052, "", 0.020) | dict(relief=lambda c: 0.012 * rim_of(c, 0.018, "bt") + 0.022 * smooth(0.022, 0.010, np.hypot(((c.x / 0.24) % 1 - 0.5) * 0.24, c.eb - 0.055)))))
    zs = np.array([-0.50, -0.42, -0.10, 0.30, 0.60, 0.78, 0.86])
    front, back_ = np.array([-0.20, -0.33, -0.38, -0.38, -0.37, -0.32, -0.24]), np.array([0.10, 0.20, 0.30, 0.37, 0.38, 0.33, 0.24])
    wide = np.array([0.765, 0.775, 0.790, 0.796, 0.770, 0.700, 0.640])
    for s in (-1, 1):
        def board(u, v, s=s):
            z = zs[0] + (zs[-1] - zs[0]) * v
            y0, y1, x = (K.PchipInterpolator(zs, k)(z) for k in (front, back_, wide))
            t = u if s > 0 else 1 - u
            return np.stack([s * (x - 0.055 * (2 * u - 1) ** 2 + 0.010), SNUG[1] + 0.02 + y0 + (y1 - y0) * t, z], -1)
        parts.append(K.surface(f"Board{s}", board, 5, [0, 0.07, 0.30, 0.56, 0.78, 0.93, 1], F.IRON, thick=0.060, rims="btlr", back=True, relief=lambda c: 0.014 * rim_of(c, 0.030, "btlr") + 0.010 * (noise(c.x, c.y, 6, 3) - 0.5), layers=lambda c, h: [(0.6 * rim_of(c, 0.028, "btlr"), F.IRON_WORN)]))
        for i, z in enumerate((-0.30, 0.16, 0.60)):
            parts.append(disc(f"Nail{s}{i}", (s * (float(np.interp(z, zs, wide)) + 0.030), SNUG[1] + 0.02, z), (s, 0, 0.05), 0.052, [(1, -0.02), (0.85, 0.024), (0, 0.038)], F.IRON_WORN, 8))
    return parts


def furnace_torso():
    """Cast iron over grey linen, the stoke hole low in the middle of it: an arch of fire brick round a cold grate. Three turns of leather hold the waist."""
    cast = lambda c: 0.012 * (noise(c.x, c.y, 5, 4) - 0.5) - 0.014 * smooth(0.012, 0.005, np.abs(np.abs(c.P[..., 0]) - 0.60))
    parts = [Y.bodice(F.ASH), Y.neck(F.ASH, 0.86), L.fitted("Cast", F.IRON, 0.056, -0.40, 0.78, relief=cast)]
    parts += F.arch(L.chest, 0.330, -0.33, -0.02, 0.060, bars=5, stones=13)
    parts += C.wall_stone(L.chest(0, 0.395, 0.118), (0, -1, 0.05), 0.118)
    for i, (x, z) in enumerate(((-0.78, 0.60), (0.78, 0.60), (-0.76, 0.05), (0.76, 0.05))):
        parts.append(disc(f"Rivet{i}", L.chest(x, z, 0.066), (0.25 * np.sign(x), -1, 0), 0.045, [(1, -0.02), (0.85, 0.022), (0, 0.036)], F.IRON_WORN, 8))
    parts.append(L.soft_collar(F.HIDE, 0.115, 0.890, 0.68))
    parts.append(L.soft_collar(shade(F.HIDE, 0.85), 0.085, 0.780, 0.70, name="Scarf2"))
    parts += [Y.yoke(F.HIDE), *[Y.ring(f"Turn{i}", -0.66 + 0.115 * i, 0.150, 0.082 + 0.010 * (i % 2), shade(F.HIDE, (0.62, 0.78, 0.68)[i]), lip=0.0, rims="bt", back=True, relief=lambda c: worn_hide(c) + 0.010 * rim_of(c, 0.020, "bt")) for i in range(3)]]
    parts.append(K.panel("Buckle", body(0, -0.49, 0.128), [(-0.095, 0.115, 0.0), (0.095, 0.115, 0.0)], F.IRON_WORN, us=3, bow=0.0, vs=2, rims="btlr", back=True, thick=0.045, relief=lambda c: 0.020 * rim_of(c, 0.045, "btlr"), layers=lambda c, h: [(1 - rim_of(c, 0.045, "btlr"), F.SOOT)]))
    for s in (-1, 1):  # crossed straps behind
        parts.append(K.ribbon(f"Strap{s}", [body(s * x, z, 0.075, True) for x, z in ((0.74, 0.72), (0.40, 0.42), (0.0, 0.10), (-0.36, -0.20), (-0.60, -0.42))][::s], 0.135, F.HIDE, across=(0, 0, 1), us=9, vs=3, thick=0.03, bow=0.015, rims="bt", back=True, flip=True, relief=worn_hide, layers=STITCH))
    parts.append(disc("StrapRing", body(0, 0.10, 0.105, True), (0, 1, 0), 0.150, [(1, -0.03), (0.92, 0.030), (0.62, 0.030), (0.54, 0.0), (0, 0.0)], F.IRON_WORN, 14))
    # short tongs in a loop at the left hip
    a = np.array(body(0.62, -0.62, 0.150))
    for s in (-1, 1):
        parts.append(V.bar(f"Tong{s}", [tuple(a + (s * 0.055, 0, 0.20)), tuple(a + (s * 0.050, 0, 0.02)), tuple(a + (-s * 0.010, -0.01 * s, -0.08)), tuple(a + (-s * 0.055, 0, -0.17)), tuple(a + (-s * 0.012, 0, -0.26))], 0.020, F.IRON_WORN, us=6, sides=5))
    parts.append(K.panel("Loop", tuple(a + (0.0, -0.028, 0.03)), [(-0.055, 0.125, 0.0), (0.050, 0.125, 0.0)], PITCH, us=5, bow=0.030, vs=2, rims="btlr", back=True, thick=0.025))
    return parts


def furnace_pauldron():
    """The rings of a stove lid, the small one on the big one, over a course of fire brick."""
    around = [-14, 0, 31, 45, 59, 90, 121, 135, 149, 180, 194]
    lip = lambda c: 0.016 * rim_of(c, 0.034, "b") + 0.008 * (K.noise3(c.P, 6, 3) - 0.5)
    worn = lambda c, h: [(0.6 * rim_of(c, 0.032, "b"), F.IRON_WORN)]
    course = limb("Course", [(0.06, 0.612, 0.612), (0.33, 0.618, 0.618)], (-14, 194), 10, us=around, vs=2, tone=F.BRICK, rims="blr", back=True, thick=0.05, **F.courses(0.135, 0.29))
    big = limb("Lid0", [(0.280, 0.700, 0.695), (0.44, 0.690, 0.685), (0.575, 0.650, 0.650), (0.60, 0.560, 0.560)], (-10, 190), 8, us=[-10, *around[1:-1], 190], vs=[0, 0.44, 0.84, 1], tone=F.IRON, rims="blr", back=True, thick=0.05, **F.riveted(0.30, 0.070, "b", 0.026))
    small = limb("Lid1", [(0.555, 0.628, 0.628), (0.69, 0.618, 0.618), (0.765, 0.520, 0.520), (0.790, 0.004, 0.004)], FULL, 6, us=A.BOX, vs=[0, 0.16, 0.34, 1], tone=F.IRON_WORN, rims="b", back=True, thick=0.045, low=lambda th: 0.10 * A.window(th, -90, 50, 24), relief=lip, layers=worn)
    knob = disc("Knob", (0.0, 0.0, 0.795), (0, 0.02, 1), 0.200, [(1, -0.02), (0.92, 0.024), (0.55, 0.030), (0.45, 0.060), (0, 0.075)], F.IRON, 12)
    return [Y.sleeve(shade(F.ASH, 0.85)), course, big, small, knob]


def furnace_bracer():
    """Long gauntlets of red hide, two iron hoops shrunk on to them."""
    hoops = [limb(f"Hoop{i}", [(z, 0.618 + 0.012 * i, 0.618 + 0.012 * i), (z + 0.13, 0.622 + 0.012 * i, 0.622 + 0.012 * i)], FULL, 13, us=A.BOX, vs=2, tone=F.IRON_WORN, rims="bt", back=True, thick=0.035, relief=lambda c: 0.012 * rim_of(c, 0.022, "bt")) for i, z in enumerate((-0.26, -0.04))]
    return [*Y.under(shade(F.ASH, 0.85)), Y.drum(A.ELBOW, shade(F.ASH, 0.85)), forearm(F.HIDE, worn_hide, STITCH, 0.16), *hoops]


def furnace_cuisse():
    return [Y.hose(shade(F.ASH, 0.62))]


def furnace_greave():
    return [Y.hose(shade(F.ASH, 0.62), True), Y.drum(A.KNEE, shade(F.ASH, 0.62)), shin(F.IRON, high=0.10, **F.riveted(0.26, 0.075, "bt", 0.026))]


# ===================================================================================== What the garden, the nets and the wheel wear underneath: the city's plain steel
CITY = T.STEEL
LINEN = K.Tone("#CDBF9E", "#EEE4CC", "#85765A", rough=0.90, metal=0.0, streak=0.0, mottle=0.08, edge=0.2)


def plain(c):
    return 0.014 * rim_of(c, 0.028, "bt") + 0.006 * (noise(c.x, c.y, 4, 3) - 0.5)


def high_steel(foot=0.10):
    """Collar and breast, the same for every camp that carries its trade on top."""
    collar = lambda t, z, out: (0.66 * math.sin(t) * (1 + out), (-0.555 if math.cos(t) > 0 else -0.475) * math.cos(t) * (1 + out), z - 0.03 * math.cos(t))
    seam = lambda c: -0.014 * smooth(0.012, 0.005, np.abs(np.abs(c.P[..., 0]) - 0.52)) + 0.006 * (noise(c.x, c.y, 4, 3) - 0.5)
    return [L.fitted("Breast", CITY, 0.052, foot, 0.78, relief=seam),
            K.surface("Gorget", lambda u, v: np.moveaxis(np.array(np.vectorize(collar)((u - 0.5) * 2 * math.pi, 0.775 + 0.165 * v, 0.10 - 0.13 * v)), 0, -1), 21, 3, CITY, thick=0.035, rims="bt", back=True, flip=False, closed=True, relief=plain)]


def steel_bracer(sleeve, *more):
    return [*Y.under(sleeve), Y.drum(A.ELBOW, sleeve), forearm(CITY, plain, high=0.10), *more]


def steel_greave(hose, *more):
    return [Y.hose(hose, True), Y.drum(A.KNEE, hose), shin(CITY, plain, high=0.10), *more]


def round_limb(z, r, n=13, us=17, lift=0.0):
    """A closed path round a forearm or shin at height z."""
    out = []
    for th in np.linspace(-math.pi, math.pi, us):
        k = (abs(math.sin(th)) ** n + abs(math.cos(th)) ** n) ** (-1 / n) * r
        out.append((k * math.sin(th), -k * math.cos(th), z + lift * max(math.sin(th), 0)))
    return out


def by_top(z=0.735):
    """x and y for a pattern that runs up a shoulder's sides and straight across its flat top, so it never closes in rings there."""
    return dict(x=lambda c: np.where(c.P[..., 2] > z, c.P[..., 0], c.x), y=lambda c: np.where(c.P[..., 2] > z, c.P[..., 1] + 3, c.y))


AROUND = [-14, 0, 31, 45, 59, 90, 121, 135, 149, 180, 194]


def shoulder_edge(name, z, r, tone=None, thick=0.045, span=(-10, 190)):
    """A rope along the foot of a shoulder plate, open toward the neck."""
    path = []
    for t in np.linspace(*span, 13):
        a = math.radians(t)
        k = (abs(math.sin(a)) ** 9 + abs(math.cos(a)) ** 9) ** (-1 / 9) * r
        path.append((k * math.sin(a), -k * math.cos(a), z))
    return V.rope(name, path, thick, tone or V.ROPE, us=13)


# ===================================================================================== The garden, Aranyi
GREEN, POUCH = K.Tone("#4B6B38", "#83A266", "#26381B", rough=0.90, metal=0.0, streak=0.0, mottle=0.08, edge=0.2), LINEN


def garden_helm():
    """A low woven collar stands round the back of her head, highest just over the crown and falling to the cheeks; on her brow a plait of straw over a band of steel."""
    zs, wide, deep = (-0.52, -0.10, 0.35, 0.65, 0.84), (0.800, 0.812, 0.845, 0.850, 0.825), (0.800, 0.812, 0.840, 0.835, 0.800)
    top = lambda t: 0.84 - 0.86 * np.clip(np.abs(180 - t) / 112, 0, 1) ** 2.3

    def at(t, z, off=0.0):
        a, b, r = np.interp(z, zs, wide) + off, np.interp(z, zs, deep) + off, np.radians(t)
        k = (np.abs(np.sin(r) / a) ** 2.6 + np.abs(np.cos(r) / b) ** 2.6) ** (-1 / 2.6)
        return np.stack(np.broadcast_arrays(k * np.sin(r), SNUG[1] - k * np.cos(r), z), -1)

    def base(u, v):
        t = 68 + 224 * u
        return at(t, -0.52 + (top(t) + 0.52) * v)
    shell = K.surface("Collar", base, 17, 6, V.WILLOW, thick=0.045, rims="btlr", back=True, **V.wicker(0.19, 0.085))
    rim = [tuple(at(68.0, z, 0.010)) for z in (-0.50, -0.25)] + [tuple(at(float(t), float(top(t)) + 0.005, 0.010)) for t in np.linspace(68, 292, 17)] + [tuple(at(292.0, z, 0.010)) for z in (-0.25, -0.50)]
    parts = [shell, V.rope("Rim", rim, 0.050, V.BARK, us=25, turn=0.15)]
    parts.append(Y.circlet("Brow", CITY, 0.270, 0.100, 0.010, 0.10, relief=lambda c: 0.012 * rim_of(c, 0.018, "bt")))
    straw = [tuple(W.skin(np.array(float(t)), np.array(0.345 - 0.10 * max(0, (abs(t) - 100) / 80)), 0.030)) for t in np.linspace(-180, 180, 25)]
    parts.append(V.rope("Straw", straw, 0.045, V.WILLOW, us=25, turn=0.13))
    return parts


def stems(back=False):
    """Young trees trained up the basket, three stems from one foot."""
    out = []
    for i, line in enumerate((((0.02, -0.46), (-0.05, -0.20), (0.03, 0.05), (0.0, 0.32)), ((-0.12, -0.46), (-0.22, -0.22), (-0.16, 0.02), (-0.34, 0.30), (-0.52, 0.40)), ((0.14, -0.46), (0.24, -0.24), (0.17, 0.02), (0.32, 0.26), (0.54, 0.42)))):
        path = [body(x, z, 0.130 if z < 0.24 else 0.090, back) for x, z in line]
        out.append(V.bar(f"Stem{i}{'B' if back else ''}", path, lambda u: 0.036 - 0.016 * u, V.BARK, us=6, sides=5, relief=lambda c: 0.006 * (noise(c.x * 4, c.y, 5, 4) - 0.5)))
    return out


def garden_torso():
    """A bodice of woven willow over the city's steel, young stems trained up it; flowers in the mouth of her seed pouch."""
    curve = lambda th: 0.13 * np.exp(-((near(th, 0) - 40) / 26) ** 2) - 0.02
    basket = L.fitted("Weave", V.WILLOW, 0.080, -0.44, 0.16, high=curve, rims="bt", **V.wicker(0.19, 0.080))
    hem = [body(x, 0.165 + 0.13 * math.exp(-((math.degrees(math.atan2(abs(x), 0.62)) - 40) / 26) ** 2) - 0.02, 0.095) for x in (-0.92, -0.70, -0.45, -0.22, 0, 0.22, 0.45, 0.70, 0.92)]
    parts = [Y.bodice(GREEN), Y.neck(GREEN, 0.86), *high_steel(), basket, V.rope("Hem", hem, 0.036, V.BARK, us=13), V.rope("HemBack", [body(x, 0.150, 0.095, True) for x in (0.92, 0.6, 0.2, -0.2, -0.6, -0.92)], 0.036, V.BARK, us=7), *stems(), *stems(True)]
    parts += C.wall_stone(L.chest(0, 0.44, 0.075), (0, -1, 0.05), 0.135)
    parts += [Y.yoke(GREEN), Y.ring("Belt", -0.62, 0.16, 0.085, V.BARK, lip=0.0, rims="bt", back=True), Y.roll_round("BeltRope", -0.48, 0.115, 0.050, V.ROPE, relief=lambda c: 0.016 * np.abs(np.sin(math.pi * (c.y / 0.12 + c.u * 2))))]
    colours = [V.flat(t) for t in ("#8D74B8", "#EFE8DA", "#D9B648", "#8D74B8", "#EFE8DA")]
    for i, x in enumerate((-0.30, -0.15, 0.0, 0.15, 0.30)):
        z = -0.555 + 0.030 * (i % 2)
        petals = lambda a: 1 - 0.28 * np.abs(np.cos(np.radians(a) * 2.5))
        parts.append(disc(f"Flower{i}", body(x, z, 0.155), (0.15 * np.sign(x), -1, 0.35), 0.078, [(1, 0.010), (0.45, 0.022), (0.30, 0.030), (0, 0.036)], colours[i], 10, edge=petals, layers=lambda c, h, one=i: [(smooth(0.36, 0.28, np.hypot(c.P[..., 0] - body((-0.30, -0.15, 0.0, 0.15, 0.30)[one], 0)[0], c.P[..., 2] - (-0.555 + 0.030 * (one % 2))) / 0.078), V.flat("#C99A2E"))]))
    return parts


def garden_pauldron():
    """Two baskets set over each other, mouths down, the rims bound with bark."""
    low = limb("Low", [(0.02, 0.640, 0.640), (0.36, 0.612, 0.612)], (-14, 194), 9, us=AROUND, vs=2, tone=V.WILLOW, rims="blr", back=True, thick=0.045, **V.wicker(0.19, 0.080))
    top = limb("Top", [(0.36, 0.672, 0.672), (0.56, 0.655, 0.655), (0.735, 0.600, 0.600), (0.785, 0.480, 0.480), (0.79, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=[0, 0.22, 0.45, 0.60, 1], tone=V.WILLOW, rims="b", back=True, thick=0.045, low=lambda th: 0.16 * A.window(th, -90, 50, 24), **V.wicker(0.19, 0.080, **by_top()))
    return [Y.sleeve(shade(GREEN, 1.15)), low, top, shoulder_edge("Rim0", 0.03, 0.668, V.BARK), shoulder_edge("Rim1", 0.375, 0.700, V.BARK, span=(0, 180))]


def garden_bracer():
    return steel_bracer(shade(GREEN, 1.15), V.rope("Bind", round_limb(0.14, 0.628, lift=0.06), 0.034, V.BARK, us=17), V.rope("Bind2", round_limb(-0.44, 0.590), 0.030, V.BARK, us=17))


def garden_cuisse():
    return [Y.hose(shade(GREEN, 0.7))]


def garden_greave():
    return steel_greave(shade(GREEN, 0.7), V.rope("Bind", round_limb(-0.22, 0.612), 0.032, V.BARK, us=17), V.rope("Bind2", round_limb(-0.34, 0.608), 0.032, V.BARK, us=17))


# ===================================================================================== The nets, Thalasys
TEAL, SAIL = K.Tone("#23665F", "#55988F", "#0F3531", rough=0.88, metal=0.0, streak=0.0, mottle=0.08, edge=0.2), LINEN


def nets_helm():
    """A close cap of tarred hide with a net drawn over it, corks down both edges beside her face."""
    low = lambda th: -0.03 - 0.80 * smooth(50, 62, near(th, 0)) - 0.06 * smooth(120, 180, near(th, 0))
    cap_ = limb("Cap", [(0.250, 0.775, 0.722), (0.46, 0.765, 0.715), (0.66, 0.665, 0.625), (0.80, 0.480, 0.460), (0.875, 0.240, 0.235), (0.90, 0.004, 0.004)], FULL, 2.3, us=[-180, -158, -136, -114, -92, -76, -63, -50, -32, -15, 0, 15, 32, 50, 63, 76, 92, 114, 136, 158, 180], vs=[0, 0.34, 0.60, 0.76, 0.90, 1], tone=V.TAR, at=SNUG, rims="b", back=True, thick=0.045, low=low, **V.netted(0.25, 0.022))
    face = [tuple(W.skin(np.array(float(t)), np.array(z), 0.055)) for t, z in ((-61, -0.52), (-60, -0.25), (-58, 0.02), (-50, 0.20), (-32, 0.245), (0, 0.255), (32, 0.245), (50, 0.20), (58, 0.02), (60, -0.25), (61, -0.52))]
    parts = [cap_, V.rope("Edge", face, 0.042, us=19)]
    for s in (-1, 1):
        for i, z in enumerate((0.04, -0.14, -0.32, -0.50)):
            parts.append(V.cork(f"Cork{s}{i}", W.skin(np.array(s * 61.0), np.array(z), 0.085), 0.072, (0, 0, 1)))
    return parts


def nets_torso():
    """The cooper's half of the harbour: from the breast down she wears a barrel, staves and hoops, and the city's steel above it. A coil of line rides on her back."""
    parts = [Y.bodice(TEAL), Y.neck(TEAL, 0.86), *high_steel(), L.fitted("Barrel", V.OAK, 0.078, -0.46, 0.20, rims="bt", **V.staves(0.185, x=lambda c: np.arctan2(c.P[..., 0], -c.P[..., 1]) * 0.78))]
    for i, z in enumerate((0.08, -0.32)):
        parts.append(L.fitted(f"Hoop{i}", IRON, 0.098, z, z + 0.085, rims="bt", back=True, thick=0.025, relief=lambda c: 0.006 * rim_of(c, 0.018, "bt")))
    parts.append(L.soft_collar(TEAL, 0.095, 0.930, 0.63))
    parts += C.wall_stone(L.chest(0, 0.46, 0.075), (0, -1, 0.05), 0.135)
    twist = lambda c: 0.016 * np.abs(np.sin(math.pi * (c.y / 0.12 + c.u * 2)))
    parts += [Y.yoke(TEAL), Y.roll_round("Belt0", -0.60, 0.100, 0.055, V.ROPE, relief=twist), Y.roll_round("Belt1", -0.50, 0.100, 0.055, V.ROPE, relief=twist)]
    x, z = -0.26, -0.555
    knot = [body(x + 0.10 * math.cos(a), z + 0.085 * math.sin(a), 0.205) for a in np.linspace(0, 2 * math.pi, 9)]
    parts += [V.rope("Knot", knot, 0.045, us=9), V.rope("Knot2", [body(x - 0.09, z + 0.08, 0.235), body(x, z, 0.255), body(x + 0.09, z - 0.08, 0.235)], 0.045, us=5)]
    for i, (dx, long) in enumerate(((-0.07, 0.40), (0.06, 0.50))):
        parts.append(V.rope(f"End{i}", [body(x, z, 0.21), body(x + dx, z - 0.14, 0.215), tuple(np.array(body(x + dx * 1.3, z - 0.2, 0.225)) - (0, 0.02, long - 0.2))], 0.038, us=5))
    hub = np.array(body(0, 0.28, 0.120, True))
    for i, r in enumerate((0.40, 0.31, 0.22)):
        parts.append(V.rope(f"Coil{i}", [tuple(hub + (r * math.cos(a), 0.012 * i, r * 0.92 * math.sin(a))) for a in np.linspace(0, 2 * math.pi, 17)], 0.052, us=17))
    parts.append(V.rope("Tie", [tuple(hub + (0.0, 0.09, 0.12)), tuple(hub + (0.0, 0.11, 0.28)), tuple(hub + (0.0, 0.09, 0.43)), tuple(hub + (0.0, -0.04, 0.47))], 0.036, us=5))
    return parts


def nets_pauldron():
    """Old tin nailed on in rows right over the shoulder, a narrow roll of sailcloth at the neck, a rope for the hem."""
    plate = limb("Tin", [(0.06, 0.668, 0.668), (0.36, 0.672, 0.672), (0.60, 0.650, 0.650), (0.745, 0.600, 0.600), (0.805, 0.480, 0.480), (0.812, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=[0, 0.25, 0.44, 0.58, 0.68, 1], tone=V.TIN, rims="b", back=True, thick=0.045, low=lambda th: 0.46 * A.window(th, -90, 50, 24), **V.tin(0.235, 0.165, **by_top(0.77)))
    pad = V.bar("Pad", [(-0.585, -0.56, 0.60), (-0.560, -0.44, 0.735), (-0.560, 0.0, 0.775), (-0.560, 0.44, 0.735), (-0.585, 0.56, 0.60)], 0.062, SAIL, us=9, sides=7, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 22)))
    return [Y.sleeve(SAIL), plate, pad, shoulder_edge("Hem", 0.07, 0.695)]


def nets_bracer():
    return steel_bracer(SAIL, V.rope("Bind", round_limb(0.14, 0.628, lift=0.06), 0.038, us=17), V.rope("Bind2", round_limb(-0.44, 0.590), 0.034, us=17))


def nets_cuisse():
    return [Y.hose(shade(V.TAR, 1.1))]


def nets_greave():
    return steel_greave(shade(V.TAR, 1.1), V.rope("Bind", round_limb(-0.30, 0.610), 0.038, us=17))


# =====================================================================================
# ===================================================================================== The wheel, the Warden of the Way
BLUE, CANVAS = K.Tone("#35548C", "#6C88BA", "#192A4A", rough=0.88, metal=0.0, streak=0.0, mottle=0.08, edge=0.2), K.Tone("#94845F", "#BCAB82", "#584C33", rough=0.92, metal=0.0, streak=0.0, mottle=0.24, edge=0.25)
DOME = [(0.250, 0.775, 0.722), (0.46, 0.765, 0.715), (0.66, 0.690, 0.650), (0.80, 0.520, 0.500), (0.885, 0.270, 0.265), (0.91, 0.004, 0.004)]
DOME_US = [-180, -158, -136, -114, -92, -76, -63, -50, -32, -15, 0, 15, 32, 50, 63, 76, 92, 114, 136, 158, 180]


def coif(name, tone, side=0.80, brow=0.03, **kw):
    """A close cap open at the face, down over the ears and the nape."""
    low = lambda th: -brow - side * smooth(50, 62, near(th, 0)) - 0.06 * smooth(120, 180, near(th, 0))
    return limb(name, DOME, FULL, 2.3, us=DOME_US, vs=[0, 0.34, 0.60, 0.76, 0.90, 1], tone=tone, at=SNUG, rims="b", back=True, thick=0.045, low=low, **kw)


def over_head(y, off, foot=-0.45):
    """A hoop across the coif from ear to ear, y studs behind the middle of the head."""
    zs, a, b = (np.array(k) for k in zip((-0.60, 0.775, 0.722), *DOME))
    side = []
    for z in (foot, -0.20, 0.10, 0.35, 0.52, 0.64, 0.74, 0.82, 0.88):
        ha, hb = float(np.interp(z, zs, a)) + off, float(np.interp(z, zs, b)) + off
        if abs(y) < hb * 0.97:
            side.append((ha * (1 - abs(y / hb) ** 2.3) ** (1 / 2.3), SNUG[1] + y, z + off * smooth(0.4, 0.8, z)))
    x, _, z = side[-1]
    top = (0.0, SNUG[1] + y, z + 0.30 * x)
    return side + [top] + [(-p[0], *p[1:]) for p in side[::-1]]


FACE = ((-61, -0.52), (-60, -0.25), (-58, 0.02), (-50, 0.20), (-32, 0.245), (0, 0.255), (32, 0.245), (50, 0.20), (58, 0.02), (60, -0.25), (61, -0.52))


DUST = V.flat("#5E5036")


def lacing(c):
    """The cover is laced shut at the back, a cord crossing from hole to hole."""
    x, z = c.P[..., 0], c.P[..., 2]
    t = ((z + 0.02) / 0.17) % 1
    cross = np.minimum(np.abs(np.abs(x) - 0.115 * np.abs(2 * t - 1)), np.hypot(np.abs(x) - 0.115, (np.minimum(t, 1 - t)) * 0.17) - 0.012)
    return np.maximum(smooth(0.020, 0.010, cross) * (np.abs(x) < 0.14), 0.6 * smooth(0.010, 0.004, np.abs(x))) * (c.P[..., 1] > 0.2) * (z < 0.53) * (z > -0.70)


def way_helm():
    """The cover of the wagon as a hood: canvas stretched over bent ash hoops, the first hoop round her face."""
    sag = lambda c: 0.020 * np.abs(np.sin((c.P[..., 1] - SNUG[1] + 0.02) * math.pi / 0.34)) + 0.008 * (noise(c.x, c.y, 2.2, 5) - 0.5)
    parts = [coif("Cover", CANVAS, brow=0.105, relief=lambda c: 0.030 - sag(c), layers=lambda c, h: [(0.40 * smooth(0.45, 0.80, noise(c.x, c.y, 2.0, 9)) * smooth(0.55, 0.0, c.eb), DUST), (0.95 * lacing(c), T.STRAP)])]
    parts.append(V.bar("Hoop0", [tuple(W.skin(np.array(float(t)), np.array(z - 0.075 * (abs(t) < 55)), 0.065)) for t, z in FACE], 0.050, V.OAK, us=19, sides=6))
    for i, y in enumerate((-0.19, 0.15, 0.49)):
        parts.append(V.bar(f"Hoop{i + 1}", over_head(y, 0.036), 0.036, V.OAK, us=15, sides=5))
    return parts


def way_torso():
    """The side of a wagon for a breastplate: upright oak boards under the city's steel, held by a horse's harness that crosses at the stone."""
    boards = lambda c: np.arctan2(c.P[..., 0], -c.P[..., 1]) * 0.78
    parts = [Y.bodice(BLUE), Y.neck(BLUE, 0.86), *high_steel(), L.fitted("Boards", V.OAK, 0.078, -0.46, 0.18, rims="bt", **V.staves(0.215, x=boards)), L.fitted("Iron", T.TYRE, 0.096, 0.080, 0.180, rims="bt", back=True, thick=0.025, **F.riveted(0.24, 0.050, "", 0.02))]
    for back in (False, True):
        for s in (-1, 1):
            for name, line in (("Up", ((0.70, 0.76), (0.42, 0.62), (0.12, 0.46))), ("Down", ((0.12, 0.38), (0.42, 0.06), (0.62, -0.24), (0.74, -0.48)))):
                path = [body(s * x, z, 0.125 if z < 0.24 else 0.085, back) for x, z in line]
                parts.append(K.ribbon(f"{name}{s}{'B' if back else ''}", path[::-1] if (s > 0) == back else path, 0.125, T.STRAP, across=(0, 0, 1), us=7, vs=2, thick=0.030, rims="bt", back=True, **T.stitched(0.026, sides="bt")))
    parts.append(disc("RingB", body(0, 0.42, 0.105, True), (0, 1, 0), 0.170, [(1, -0.03), (0.95, 0.035), (0.70, 0.035), (0.62, 0.0), (0, 0.0)], T.TYRE, 14))
    parts += C.wall_stone(L.chest(0, 0.42, 0.105), (0, -1, 0.05), 0.135)
    parts.append(L.soft_collar(CANVAS, 0.100, 0.925, 0.63))
    for s in (-1, 1):  # the ends of a blue neckerchief under it
        parts.append(K.panel(f"Tie{s}", tuple(np.array(L.chest(s * 0.10, 0.66, 0.100))), [(-0.15, 0.030, 0.0), (0.0, 0.085, 0.0), (0.12, 0.045, 0.0)], BLUE, us=3, bow=0.02, vs=3, rims="btlr", back=True, thick=0.03))
    parts += [Y.yoke(BLUE), Y.ring("Belt", -0.62, 0.18, 0.090, T.STRAP, lip=0.0, rims="bt", back=True, **T.stitched(0.030, sides="bt"))]
    for s in (-1, 1):  # trace rings of a harness
        parts.append(disc(f"Trace{s}", body(s * 0.42, -0.53, 0.125), (0.25 * s, -1, 0), 0.090, [(1, -0.02), (0.94, 0.030), (0.62, 0.030), (0.52, 0.0), (0, 0.0)], T.TYRE, 12))
    return parts


def way_cover():
    """Her right shoulder: canvas over three hoops."""
    puff = lambda th, z: 0.040 * np.abs(np.sin((z - 0.03) / 0.235 * math.pi)) * (z < 0.74)
    cover = limb("Canvas", [(0.03, 0.655, 0.655), (0.14, 0.655, 0.655), (0.265, 0.655, 0.655), (0.38, 0.655, 0.655), (0.50, 0.650, 0.650), (0.62, 0.640, 0.640), (0.735, 0.600, 0.600), (0.79, 0.470, 0.470), (0.795, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=[0, 0.09, 0.18, 0.27, 0.36, 0.45, 0.55, 0.66, 1], tone=CANVAS, rims="b", back=True, thick=0.04, bulge=puff, low=lambda th: 0.46 * A.window(th, -90, 50, 24), relief=lambda c: 0.012 * (noise(c.x, c.y, 2.2, 5) - 0.5))
    return [Y.sleeve(BLUE), cover, *[shoulder_edge(f"Hoop{i}", z, 0.690 - 0.012 * i, V.OAK, 0.036) for i, z in enumerate((0.05, 0.268, 0.500))]]


def way_wheel():
    """Her left shoulder: a small wheel worn dished, its rim round the arm, its spokes the ribs of the plate."""
    o = np.array((0.42, -0.34, 0.84))
    o /= np.linalg.norm(o)
    at, r = np.array((0.13, -0.06, 0.565)), 0.78
    w = np.array((0.0, 1.0, 0.0)) - o * o[1]
    w /= np.linalg.norm(w)
    side = np.cross(o, w)
    point = lambda a, k, h: tuple(at + (side * math.sin(a) + w * math.cos(a)) * k * r + o * h)
    pad = disc("Pad", tuple(at), tuple(o), r, [(0.92, -0.06), (0.90, 0.06), (0.76, 0.25), (0.60, 0.385), (0.28, 0.430), (0, 0.435)], shade(BLUE, 0.75), 20, up=tuple(w), relief=lambda c: 0.012 * (noise(c.x, c.y, 2.4, 5) - 0.5))
    joints = lambda c: smooth(0.020, 0.008, np.abs(((c.u * 5) % 1) - 0.5) / 5 * 2 * math.pi * r)
    felloe = disc("Felloe", tuple(at), tuple(o), r, [(1.00, -0.070), (1.00, 0.050), (0.965, 0.085), (0.765, 0.330), (0.735, 0.270)], V.OAK, 24, up=tuple(w), rings=5, relief=lambda c: -0.016 * joints(c), layers=lambda c, h: [(0.8 * joints(c), T.OAK_DARK)])
    tyre = disc("Tyre", tuple(at), tuple(o), r, [(1.01, -0.095), (1.065, -0.085), (1.055, 0.075), (0.985, 0.090)], T.TYRE, 24, up=tuple(w), rings=4, back=True)
    parts = [Y.sleeve(BLUE), pad, felloe, tyre]
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        parts.append(V.bar(f"Spoke{i}", [point(a, 0.80, 0.265), point(a, 0.52, 0.425), point(a, 0.22, 0.475)], 0.050, V.OAK, us=3, sides=5))
    parts.append(disc("Hub", tuple(at + o * 0.42), tuple(o), 0.200, [(1, -0.02), (1, 0.090), (0.80, 0.130), (0, 0.130)], V.OAK, 12, up=tuple(w)))
    parts.append(disc("Cap", tuple(at + o * 0.54), tuple(o), 0.120, [(1, 0.0), (0.90, 0.040), (0, 0.055)], T.TYRE, 10, up=tuple(w)))
    return parts


def way_bracer():
    return steel_bracer(BLUE, roll("Bind", round_limb(0.12, 0.630, lift=0.06), 0.036, T.STRAP, us=17, sides=5), roll("Bind2", round_limb(-0.42, 0.592), 0.034, T.STRAP, us=17, sides=5))


def way_cuisse():
    return [Y.hose(shade(T.STRAP, 0.9))]


def way_greave():
    return steel_greave(shade(T.STRAP, 0.9), roll("Bind", round_limb(-0.26, 0.610), 0.034, T.STRAP, us=17, sides=5))


# ===================================================================================== The bells, Asthopholes
WOOL, SILVER = K.Tone("#D9D8D2", "#F6F5F0", "#8E9096", rough=0.88, metal=0.0, streak=0.0, mottle=0.06, edge=0.2), T.SILVER
GLASS = K.Tone("#5F82B4", "#90AED4", "#34507C", rough=0.62, metal=0.0, streak=0.0, mottle=0.22, shine=0.05, edge=0.2)
LEAD = V.flat("#C9D0D6", 0.6)


def gothic(s, half, spring, rise, foot):
    """A pointed arch: s = -1..1 from her right foot of it over the apex (0) to the left one."""
    t = 1 - np.abs(s)
    legs = (spring - foot) / (spring - foot + rise)
    k = np.clip((t - legs) / (1 - legs), 0, 1)
    return np.sign(s) * half * (1 - k ** 1.9), foot + np.minimum(t / legs, 1) * (spring - foot) + k * rise


def in_arch(a, z, half, spring, rise, foot):
    """Studs inside a pointed window (below 0 = outside)."""
    k = np.clip((z - spring) / rise, 0, 1.2)
    return np.minimum(half * (1 - k ** 1.9) - np.abs(a), z - foot)


def bells_helm():
    """A white coif, and behind the face a pointed window of the High Hall, blue glass in silver tracery, seen from the front and from behind."""
    parts = [coif("Coif", WOOL, relief=lambda c: 0.010 * (noise(c.x, c.y, 2.2, 5) - 0.5) + 0.010 * np.abs(np.sin(c.u * math.pi * 12)) * smooth(0.5, 0.2, c.v) + 0.010 * smooth(0.012, 0.005, np.abs(c.eb - 0.09)), layers=lambda c, h: [(0.9 * smooth(0.022, 0.014, np.abs(c.eb - 0.075)) * (np.abs(near(np.degrees(np.arctan2(c.P[..., 0], SNUG[1] - c.P[..., 1])), 180)) < 112), GLASS)])]
    parts.append(Y.circlet("Brow", SILVER, 0.285, 0.110, 0.035, 0.10, span=(-100, 100), rims="btlr", relief=lambda c: 0.012 * rim_of(c, 0.020, "bt")))
    y0 = SNUG[1] - 0.10
    inner, outer = (0.735, 0.26, 0.60, -0.40), (0.985, 0.26, 1.00, -0.46)

    def base(u, v):
        s = 1 - 2 * u
        (x0, z0), (x1, z1) = gothic(s, *inner), gothic(s, *outer)
        return np.stack([x0 + (x1 - x0) * v, y0 + 0.10 * v + 0 * x0, z0 + (z1 - z0) * v], -1)
    us = np.unique(np.concatenate([np.linspace(0, 1, 17), [0.5]]))
    bars = lambda c: np.maximum(smooth(0.024, 0.012, np.abs(((c.u * 14) % 1) - 0.5) / 14 * 3.6), smooth(0.022, 0.010, np.abs(c.v - 0.52) * 0.30))
    parts.append(K.surface("Glass", base, us, 3, GLASS, thick=0.050, rims="btlr", back=True, relief=lambda c: 0.022 * bars(c), layers=lambda c, h: [(bars(c), LEAD)]))
    close = (0.790, 0.26, 0.62, -0.46)  # where the vault lands on the coif, further back

    def vault(u, v):
        s = 1 - 2 * u
        (x0, z0), (x1, z1) = gothic(s, *outer), gothic(s, *close)
        k = v ** 1.6
        return np.stack([x0 + (x1 - x0) * k, y0 + 0.10 + 0.50 * v + 0 * x0, z0 + (z1 - z0) * k], -1)
    ribs = lambda c: smooth(0.020, 0.008, np.abs(((c.u * 14) % 1) - 0.5) / 14 * 3.6)
    parts.append(K.surface("Vault", vault, us, 4, SILVER, thick=0.045, rims="btlr", back=True, relief=lambda c: 0.016 * ribs(c) + 0.012 * rim_of(c, 0.030, "bt"), layers=lambda c, h: [(0.5 * ribs(c), LEAD)]))
    for name, arch_, y, r in (("Inner", inner, 0.0, 0.040), ("Outer", outer, 0.10, 0.052)):
        line = [(float(x), y0 + y, float(z)) for x, z in (gothic(np.array(s), *arch_) for s in np.linspace(-1, 1, 17))]
        parts.append(roll(name, line, r, SILVER, us=[0, 0.12, 0.24, 0.32, 0.39, 0.45, 0.485, 0.5, 0.515, 0.55, 0.61, 0.68, 0.76, 0.88, 1], sides=6))
    return parts


def bells_torso():
    """Silver steel with the seven prayers cut in it, and a cleric's white stole laid over both shoulders, crossed behind."""
    def rows(c):
        flat_ = copy.copy(c)
        flat_.x = c.P[..., 0]  # the rows run straight across, however the plate curves
        ink = T.prayers(flat_, 0.19, 41, level=-0.42, margin=0.05, top=0.06)
        off = smooth(0.34, 0.40, np.abs(c.P[..., 0])) * (c.P[..., 1] < 0) * smooth(0.02, -0.02, np.abs(c.P[..., 2] + 0.0) - 0.36)
        back = (c.P[..., 1] > 0) * smooth(0.0, 0.03, in_arch(c.P[..., 0], c.P[..., 2], 0.40, 0.18, 0.42, -0.36))
        return ink, off + back
    frame = lambda c: (c.P[..., 1] > 0) * smooth(0.026, 0.012, np.abs(in_arch(c.P[..., 0], c.P[..., 2], 0.46, 0.18, 0.46, -0.39)))
    parts = [Y.bodice(WOOL), Y.neck(WOOL, 0.86), L.fitted("Breast", SILVER, 0.056, -0.42, 0.78, relief=lambda c: rows(c)[0][0] * rows(c)[1] + 0.018 * frame(c), layers=lambda c, h: [(m * rows(c)[1], t) for m, t in rows(c)[0][1]], us=[-180, -170, -160, -150, -138, -118, -90, -62, -45, -30, -15, 0, 15, 30, 45, 62, 90, 118, 138, 150, 160, 170, 180])]
    parts += high_steel()[1:]
    parts[-1].tone = SILVER
    edge = lambda c: smooth(0.012, 0.005, np.abs(np.minimum(c.eb, c.et) - 0.030))
    for s in (-1, 1):
        path = [body(s * x, z, 0.095) for x, z in ((0.52, 0.84), (0.40, 0.62), (0.30, 0.34), (0.275, 0.05), (0.27, -0.22), (0.27, -0.50))]
        parts.append(K.ribbon(f"Stole{s}", path if s > 0 else path[::-1], 0.225, WOOL, across=(1, 0, 0), us=8, vs=3, thick=0.035, bow=0.012, rims="bt", back=True, relief=lambda c: 0.006 * edge(c), layers=lambda c, h: [(0.9 * edge(c), GLASS)]))
    parts += C.wall_stone(L.chest(0, 0.44, 0.075), (0, -1, 0.05), 0.135)
    parts.append(L.soft_collar(WOOL, 0.100, 0.925, 0.64))
    parts += [Y.yoke(WOOL), Y.ring("Belt", -0.62, 0.15, 0.115, SILVER, lip=0.0, rims="bt", back=True, relief=lambda c: 0.012 * rim_of(c, 0.026, "bt"))]
    return parts


def window(c, foot, half, spring, rise):
    """A pointed window on the front and the outer side of a limb: studs inside it."""
    a = np.where(np.abs(c.P[..., 1]) > np.abs(c.P[..., 0]), c.P[..., 0], c.P[..., 1])
    return in_arch(a, c.P[..., 2], half, spring, rise, foot)


def bells_pauldron():
    """A bell cote on each shoulder: a steep roof, and under it a blind pointed window on every side."""
    pane = lambda c: window(c, 0.12, 0.24, 0.30, 0.26)
    walls = limb("Cote", [(0.03, 0.665, 0.655), (0.30, 0.660, 0.650), (0.62, 0.650, 0.640)], (-14, 194), 11, us=AROUND, vs=3, tone=SILVER, rims="blr", back=True, thick=0.05, relief=lambda c: 0.014 * rim_of(c, 0.036, "b") + 0.020 * smooth(0.030, 0.014, np.abs(pane(c))) - 0.014 * smooth(0.0, 0.02, pane(c)), layers=lambda c, h: [(0.85 * smooth(0.012, 0.026, pane(c)), GLASS)])
    tiles = lambda c: smooth(0.016, 0.006, np.abs((c.P[..., 2] / 0.115) % 1 - 0.5) * 0.115) * (c.P[..., 2] > 0.66) * (c.P[..., 2] < 0.93)
    roof = limb("Roof", [(0.555, 0.735, 0.725), (0.625, 0.715, 0.705), (0.80, 0.430, 0.690), (0.955, 0.120, 0.670), (0.985, 0.030, 0.660), (0.987, 0.004, 0.004)], FULL, 11, us=A.BOX, vs=[0, 0.10, 0.42, 0.74, 0.82, 1], tone=SILVER, rims="b", back=True, thick=0.05, low=lambda th: 0.10 * A.window(th, -90, 50, 24), relief=lambda c: 0.012 * rim_of(c, 0.034, "b") - 0.012 * tiles(c))
    return [Y.sleeve(WOOL), walls, roof]


def bells_bracer():
    pane = lambda c: window(c, -0.34, 0.20, -0.14, 0.24)
    return [*Y.under(WOOL), Y.drum(A.ELBOW, WOOL), forearm(SILVER, lambda c: plain(c) + 0.018 * smooth(0.028, 0.012, np.abs(pane(c))), lambda c, h: [(0.85 * smooth(0.012, 0.026, pane(c)), GLASS)], high=0.10)]


def bells_cuisse():
    return [Y.hose(shade(WOOL, 0.72))]


def bells_greave():
    return [Y.hose(shade(WOOL, 0.72), True), Y.drum(A.KNEE, shade(WOOL, 0.72)), shin(SILVER, plain, high=0.10)]


# ===================================================================================== The keep, the Inquisition
GREY, WALL, SHUT = K.Tone("#5C5E63", "#888B91", "#303136", rough=0.90, metal=0.0, streak=0.0, mottle=0.08, edge=0.25), K.Tone("#7E8085", "#B2B4B9", "#424347", rough=0.66, metal=0.65, streak=0.0, mottle=0.08, shine=0.10, edge=0.8), K.Tone("#36373B", "#6B6D73", "#17181A", rough=0.60, metal=0.8, streak=0.0, mottle=0.12, shine=0.12)


def ashlar(c, high=0.300, wide=0.780):
    """Joints of big dressed blocks."""
    row = np.floor((c.eb - 0.04) / high)
    px = (c.x / wide + 0.5 * (row % 2)) % 1
    d = np.minimum(np.minimum(px, 1 - px) * wide, np.minimum(((c.eb - 0.04) / high) % 1, 1 - ((c.eb - 0.04) / high) % 1) * high)
    return smooth(0.016, 0.006, d)


def blocks(up=None):
    on = (lambda c: 1.0) if up is None else up
    return dict(relief=lambda c: 0.010 * rim_of(c, 0.028, "b") - 0.018 * ashlar(c) * on(c) + 0.008 * (noise(c.x, c.y, 6, 4) - 0.5) * on(c), layers=lambda c, h: [(0.7 * ashlar(c) * on(c), SHUT)])


def keep_helm():
    """A plain grey coif, an iron brow, and a shutter of iron slats over the mouth. Only the eyes are open."""
    parts = [coif("Coif", GREY, side=0.86, relief=lambda c: 0.010 * (noise(c.x, c.y, 2.2, 5) - 0.5) - 0.008 * smooth(0.012, 0.005, np.abs(c.P[..., 0]))),
             Y.circlet("Brow", WALL, 0.265, 0.130, 0.018, 0.10, us=21, rims="bt", **F.riveted(0.30, 0.060, "", 0.02))]
    slat = lambda c: (c.v * 4) % 1
    parts.append(limb("Shutter", [(-0.56, 0.650, 0.690), (-0.40, 0.725, 0.745), (-0.22, 0.765, 0.765), (-0.075, 0.755, 0.750)], (-66, 66), 2.2, us=13, vs=5, sides=lambda v: 15 * (1 - v) ** 1.3, tone=SHUT, at=SNUG, rims="btlr", back=True, thick=0.04, high=lambda th: 0.045 * np.exp(-(near(th, 0) / 16) ** 2), relief=lambda c: 0.034 * smooth(0.0, 0.75, slat(c)) * smooth(1.0, 0.90, slat(c)) * smooth(0.04, 0.07, c.es), layers=lambda c, h: [(0.9 * np.maximum(smooth(0.12, 0.03, slat(c)), 0) * (c.es > 0.06), F.SOOT), (0.5 * smooth(0.06, 0.03, c.es), WALL)]))
    for s in (-1, 1):
        for i, z in enumerate((-0.17, -0.40)):
            parts.append(disc(f"Pin{s}{i}", W.skin(np.array(s * (60.0 - 7 * i)), np.array(z), 0.105), (math.sin(math.radians(60)) * s, -0.5, 0), 0.044, [(1, -0.02), (0.82, 0.022), (0, 0.034)], WALL, 7))
    return parts


def clasp(name, at, tone=WALL):
    return [K.panel(name, at, [(-0.050, 0.125, 0.0), (0.050, 0.125, 0.0)], tone, us=5, bow=0.012, vs=2, rims="btlr", back=True, thick=0.040, relief=lambda c: 0.012 * smooth(0.030, 0.015, np.abs(np.abs(c.x) - 0.080)) - 0.012 * smooth(0.012, 0.005, np.abs(c.x)))]


def keep_torso():
    """A grey coat shut to the throat with the first six of twelve clasps, and on her heart, where a paladin has the stone, a small iron door, closed."""
    seam = lambda c: -0.014 * smooth(0.012, 0.005, np.abs(np.abs(c.P[..., 0]) - 0.58)) + 0.010 * (noise(c.x, c.y, 2.2, 5) - 0.5)
    parts = [Y.bodice(GREY), Y.neck(GREY, 0.86), L.fitted("Coat", GREY, 0.052, -0.46, 0.80, relief=seam)]
    parts.append(K.ribbon("Placket", [body(0, z, 0.080) for z in (0.76, 0.58, 0.40, 0.20, 0.0, -0.20, -0.44)], 0.34, shade(GREY, 0.80), across=(1, 0, 0), us=8, vs=3, thick=0.030, rims="bt", back=True))
    for i in range(6):
        parts += clasp(f"Clasp{i}", body(0, 0.66 - 0.205 * i, 0.108))
    # the door
    x, z = 0.500, 0.400
    at = np.array(L.chest(x, z, 0.075))
    lean = 0.10
    outline = [(-0.170, 0.135, 0.0), (0.050, 0.135, 0.0), (0.115, 0.112, 0.0), (0.160, 0.060, 0.0), (0.175, 0.012, 0.0)]
    straps = lambda c: np.maximum(smooth(0.030, 0.018, np.abs(c.P[..., 2] - z - 0.05)), smooth(0.030, 0.018, np.abs(c.P[..., 2] - z + 0.09)))
    parts.append(K.panel("Frame", tuple(at), [(a * 1.25, b * 1.28, d) for a, b, d in outline], WALL, us=5, bow=0.0, rims="btlr", back=True, thick=0.05))
    parts.append(K.panel("Door", tuple(at + (0, -0.035, 0)), outline, SHUT, us=5, bow=0.0, rims="btlr", back=True, thick=0.04, relief=lambda c: 0.018 * straps(c) - 0.008 * smooth(0.010, 0.004, np.abs(c.P[..., 0] - x)), layers=lambda c, h: [(0.8 * straps(c), WALL)]))
    parts.append(disc("Knob", tuple(at + (0.080, -0.060, -0.02)), (0, -1, 0), 0.030, [(1, -0.01), (0.8, 0.022), (0, 0.030)], WALL, 7))
    # behind: the ring, their only mark
    parts.append(disc("Ring", body(0, 0.24, 0.085, True), (0, 1, 0), 0.300, [(1, -0.03), (0.96, 0.034), (0.74, 0.034), (0.70, -0.03)], WALL, 20, rings=4))
    parts.append(L.soft_collar(GREY, 0.110, 0.905, 0.66))
    parts += [Y.yoke(GREY), Y.ring("Belt", -0.62, 0.17, 0.112, PITCH, lip=0.0, rims="bt", back=True, relief=lambda c: 0.010 * rim_of(c, 0.022, "bt"))]
    parts.append(K.panel("Buckle", body(0, -0.535, 0.150), [(-0.085, 0.100, 0.0), (0.085, 0.100, 0.0)], WALL, us=3, bow=0.0, vs=2, rims="btlr", back=True, thick=0.04, relief=lambda c: 0.018 * rim_of(c, 0.040, "btlr"), layers=lambda c, h: [(1 - rim_of(c, 0.040, "btlr"), F.SOOT)]))
    a = np.array(body(-0.40, -0.70, 0.150))
    parts.append(roll("KeyRing", [tuple(a + (0.085 * math.sin(t), 0, 0.085 * math.cos(t))) for t in np.linspace(0, 2 * math.pi, 11)], 0.017, WALL, us=11, sides=5))
    for s in (-1, 1):
        parts.append(V.bar(f"Key{s}", [tuple(a + (0.035 * s, -0.02, -0.07)), tuple(a + (0.055 * s, -0.025, -0.18)), tuple(a + (0.075 * s, -0.03, -0.30))], 0.020, WALL, us=3, sides=5))
        parts.append(K.panel(f"Bit{s}", tuple(a + (0.105 * s, -0.03, -0.265)), [(-0.035, 0.038, 0.0), (0.030, 0.038, 0.0)], WALL, us=2, bow=0.0, vs=2, rims="btlr", back=True, thick=0.025))
    return parts


def keep_pauldron():
    """Two courses of a tower, the upper with its battlements."""
    low = limb("Course", [(0.00, 0.640, 0.640), (0.33, 0.645, 0.645)], (-14, 194), 12, us=AROUND, vs=2, tone=WALL, rims="blr", back=True, thick=0.05, **blocks())
    up = lambda c: 1.0 * (c.P[..., 2] < 0.70)
    top = limb("Tower", [(0.300, 0.725, 0.720), (0.700, 0.715, 0.710), (0.725, 0.690, 0.690), (0.735, 0.560, 0.560), (0.737, 0.004, 0.004)], FULL, 12, us=A.BOX, vs=[0, 0.36, 0.40, 0.50, 1], tone=WALL, rims="b", back=True, thick=0.05, low=lambda th: 0.24 * A.window(th, -90, 50, 24), **blocks(up))
    parts = [Y.sleeve(GREY), low, top]
    half = 0.630
    for i, (x, y) in enumerate(((half, -half), (half, 0), (half, half), (0, -half), (0, half))):  # merlons, none beside her neck
        parts.append(limb(f"Merlon{i}", [(0.715, 0.115, 0.115), (0.830, 0.112, 0.112), (0.845, 0.095, 0.095), (0.846, 0.004, 0.004)], FULL, 14, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], vs=[0, 0.45, 0.55, 1], tone=WALL, rims="", at=(x - 0.03 * np.sign(x), y - 0.03 * np.sign(y))))
    return parts


def keep_bracer():
    return [*Y.under(GREY), Y.drum(A.ELBOW, GREY), forearm(WALL, high=0.0, **blocks())]


def keep_cuisse():
    return [Y.hose(shade(GREY, 0.6))]


def keep_greave():
    return [Y.hose(shade(GREY, 0.6), True), Y.drum(A.KNEE, shade(GREY, 0.6)), shin(WALL, high=0.06, **blocks())]


# =====================================================================================
BUILDERS = {
    "NamesPaladinLady": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=L.gloved(PITCH), Cuisse=names_cuisse, Greave=names_greave, Boot=shoes(PITCH)),
    "FurnacePaladinLady": dict(Helm=furnace_helm, Torso=furnace_torso, Pauldron=furnace_pauldron, Bracer=furnace_bracer, Glove=L.gloved(shade(F.HIDE, 0.55)), Cuisse=furnace_cuisse, Greave=furnace_greave, Boot=shoes(PITCH)),
    "GardenPaladinLady": dict(Helm=garden_helm, Torso=garden_torso, Pauldron=garden_pauldron, Bracer=garden_bracer, Glove=L.gloved(V.TAR), Cuisse=garden_cuisse, Greave=garden_greave, Boot=shoes(V.TAR)),
    "NetsPaladinLady": dict(Helm=nets_helm, Torso=nets_torso, Pauldron=nets_pauldron, Bracer=nets_bracer, Glove=L.gloved(V.TAR), Cuisse=nets_cuisse, Greave=nets_greave, Boot=shoes(V.TAR)),
    "WayPaladinLady": dict(Helm=way_helm, Torso=way_torso, Pauldron=way_cover, PauldronL=way_wheel, Bracer=way_bracer, Glove=L.gloved(T.STRAP), Cuisse=way_cuisse, Greave=way_greave, Boot=shoes(V.TAR)),
    "BellsPaladinLady": dict(Helm=bells_helm, Torso=bells_torso, Pauldron=bells_pauldron, Bracer=bells_bracer, Glove=L.gloved(shade(SILVER, 0.75)), Cuisse=bells_cuisse, Greave=bells_greave, Boot=shoes(shade(GLASS, 0.6))),
    "KeepInquisitorLady": dict(Helm=keep_helm, Torso=keep_torso, Pauldron=keep_pauldron, Bracer=keep_bracer, Glove=L.gloved(PITCH), Cuisse=keep_cuisse, Greave=keep_greave, Boot=shoes(PITCH)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NamesPaladinLady": [("NamesLadySkirt", "#FFFFFF")], "FurnacePaladinLady": [("FurnaceLadySkirt", "#FFFFFF")], "GardenPaladinLady": [("GardenLadySkirt", "#FFFFFF")], "NetsPaladinLady": [("NetsLadySkirt", "#FFFFFF")], "WayPaladinLady": [("WayLadySkirt", "#FFFFFF")], "BellsPaladinLady": [("BellsLadySkirt", "#FFFFFF")], "KeepInquisitorLady": [("KeepLadyCoat", "#FFFFFF")]}
HAIR = {"NamesPaladinLady": "none", "FurnacePaladinLady": "cap", "GardenPaladinLady": "all", "NetsPaladinLady": "none", "WayPaladinLady": "none", "BellsPaladinLady": "none", "KeepInquisitorLady": "none"}
EARS_HIDDEN = ("NamesPaladinLady", "FurnacePaladinLady", "NetsPaladinLady", "WayPaladinLady", "BellsPaladinLady", "KeepInquisitorLady")
EARS_ONLY = ()
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
