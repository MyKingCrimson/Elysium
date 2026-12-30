"""Lumengard's paladins and the Inquisition, the female versions: one idea for each camp of the war city (owner, Dec 30).

Purpose: the pairs to armour_camps.py. The six camps share the city's stone, set flush in the breast, dull and unlit; the Inquisition has none.
The wall of names (Thanatos) = tablets of slate cut with the names of the dead over violet cloth, the wall itself across her brow; the lowest rows still wait.
Dependencies: camps_kit.py (tones, names, stone; shared with his), armour_ladies_legend.py, armour_ladies_hunt.py, armour_ladies_myth.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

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
        z = np.minimum(v, knee) * whole + np.maximum(v - knee, 0) * whole * (1 - np.abs(s))
        return root + (s * half)[..., None] * across + z[..., None] * way
    made = hewn(empty, seed, 0.17, margin=0.040, top=0.030, field=lambda c: 1.0 * (c.v < knee + 0.01))
    return K.surface(name, base, 3, [0, knee, 1] if point else 2, tone, thick=0.060, rims="btlr", back=True, **made, **kw)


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
        wall.append(standing(f"Wing{s}", s * 43, 0.255, 0.235, 0.41, 0.046, DARK, 5 + s, lean=0.16))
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
        parts.append(roll(f"Tong{s}", [tuple(a + (s * 0.055, 0, 0.20)), tuple(a + (s * 0.050, 0, 0.02)), tuple(a + (-s * 0.010, -0.01 * s, -0.08)), tuple(a + (-s * 0.055, 0, -0.17)), tuple(a + (-s * 0.012, 0, -0.26))], 0.020, F.IRON_WORN, us=6, sides=5))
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
CITY = K.Tone("#8E98A4", "#D5DBE2", "#474E58", rough=0.42, metal=0.95, streak=0.02, mottle=0.08, shine=0.18)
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
    """The gardener's carrying basket stands open behind her head like a tall collar; on her brow a plait of straw over a band of steel."""
    rows = [(-0.52, 0.800, 0.800), (-0.20, 0.800, 0.805), (0.20, 0.815, 0.820), (0.60, 0.870, 0.870), (0.92, 0.960, 0.950)]
    sides = lambda v: 16 * (1 - v)
    shell = limb("Basket", rows, (76, 284), 2.6, us=17, vs=5, tone=V.WILLOW, at=SNUG, rims="btlr", back=True, thick=0.045, sides=sides, **V.wicker(0.19, 0.085))

    def edge(z, t):
        a, b = (float(np.interp(z, [r[0] for r in rows], [r[k] for r in rows])) + 0.012 for k in (1, 2))
        r = math.radians(t)
        k = (abs(math.sin(r) / a) ** 2.6 + abs(math.cos(r) / b) ** 2.6) ** (-1 / 2.6)
        return k * math.sin(r), SNUG[1] - k * math.cos(r), z
    line = [edge(z, 76 + 16 * (1 - (z + 0.52) / 1.44)) for z in (-0.50, -0.20, 0.15, 0.50, 0.80)] + [edge(0.925, t) for t in (80, 100, 125, 152, 180, 208, 235, 260, 280)] + [edge(z, 284 - 16 * (1 - (z + 0.52) / 1.44)) for z in (0.80, 0.50, 0.15, -0.20, -0.50)]
    parts = [shell, V.rope("Rim", line, 0.052, V.BARK, us=25, turn=0.15)]
    parts.append(Y.circlet("Brow", CITY, 0.270, 0.100, 0.010, 0.10, relief=lambda c: 0.012 * rim_of(c, 0.018, "bt")))
    straw = [tuple(W.skin(np.array(float(t)), np.array(0.345 - 0.10 * max(0, (abs(t) - 100) / 80)), 0.030)) for t in np.linspace(-180, 180, 25)]
    parts.append(V.rope("Straw", straw, 0.045, V.WILLOW, us=25, turn=0.13))
    return parts


def stems(back=False):
    """Young trees trained up the basket, three stems from one foot."""
    out = []
    for i, line in enumerate((((0.02, -0.46), (-0.05, -0.20), (0.03, 0.05), (0.0, 0.32)), ((-0.12, -0.46), (-0.22, -0.22), (-0.16, 0.02), (-0.34, 0.30), (-0.52, 0.40)), ((0.14, -0.46), (0.24, -0.24), (0.17, 0.02), (0.32, 0.26), (0.54, 0.42)))):
        path = [body(x, z, 0.130 if z < 0.24 else 0.090, back) for x, z in line]
        out.append(roll(f"Stem{i}{'B' if back else ''}", path, lambda u: 0.036 - 0.016 * u, V.BARK, us=6, sides=5, relief=lambda c: 0.006 * (noise(c.x * 4, c.y, 5, 4) - 0.5)))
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
    """Old tin nailed on in rows, sailcloth piped along the top, a rope for the hem."""
    rows = V.tin(0.235, 0.165)
    up = lambda c: 1.0 * (c.P[..., 2] < 0.735)
    plate = limb("Tin", [(0.06, 0.668, 0.668), (0.36, 0.672, 0.672), (0.60, 0.650, 0.650), (0.745, 0.600, 0.600), (0.795, 0.480, 0.480), (0.80, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=[0, 0.25, 0.44, 0.58, 0.68, 1], tone=V.TIN, rims="b", back=True, thick=0.045, low=lambda th: 0.46 * A.window(th, -90, 50, 24), relief=lambda c: rows["relief"](c) * up(c), layers=lambda c, h: [(m * up(c), t) for m, t in rows["layers"](c, h)])
    pipe = limb("Sail", [(0.700, 0.650, 0.650), (0.800, 0.590, 0.590), (0.830, 0.440, 0.440), (0.832, 0.004, 0.004)], FULL, 6, us=A.BOX, vs=[0, 0.16, 0.36, 1], tone=SAIL, rims="b", back=True, thick=0.035, relief=lambda c: 0.012 * (noise(c.P[..., 0], c.P[..., 1], 2.2, 5) - 0.5) - 0.008 * _sewn(c))
    return [Y.sleeve(SAIL), plate, pipe, shoulder_edge("Hem", 0.07, 0.695)]


def nets_bracer():
    return steel_bracer(SAIL, V.rope("Bind", round_limb(0.14, 0.628, lift=0.06), 0.038, us=17), V.rope("Bind2", round_limb(-0.44, 0.590), 0.034, us=17))


def nets_cuisse():
    return [Y.hose(shade(V.TAR, 1.1))]


def nets_greave():
    return steel_greave(shade(V.TAR, 1.1), V.rope("Bind", round_limb(-0.30, 0.610), 0.038, us=17))


# =====================================================================================
BUILDERS = {
    "NamesPaladinLady": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=L.gloved(PITCH), Cuisse=names_cuisse, Greave=names_greave, Boot=shoes(PITCH)),
    "FurnacePaladinLady": dict(Helm=furnace_helm, Torso=furnace_torso, Pauldron=furnace_pauldron, Bracer=furnace_bracer, Glove=L.gloved(shade(F.HIDE, 0.55)), Cuisse=furnace_cuisse, Greave=furnace_greave, Boot=shoes(PITCH)),
    "GardenPaladinLady": dict(Helm=garden_helm, Torso=garden_torso, Pauldron=garden_pauldron, Bracer=garden_bracer, Glove=L.gloved(V.TAR), Cuisse=garden_cuisse, Greave=garden_greave, Boot=shoes(V.TAR)),
    "NetsPaladinLady": dict(Helm=nets_helm, Torso=nets_torso, Pauldron=nets_pauldron, Bracer=nets_bracer, Glove=L.gloved(V.TAR), Cuisse=nets_cuisse, Greave=nets_greave, Boot=shoes(V.TAR)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NamesPaladinLady": [("NamesLadySkirt", "#FFFFFF")], "FurnacePaladinLady": [("FurnaceLadySkirt", "#FFFFFF")], "GardenPaladinLady": [("GardenLadySkirt", "#FFFFFF")], "NetsPaladinLady": [("NetsLadySkirt", "#FFFFFF")]}
HAIR = {"NamesPaladinLady": "none", "FurnacePaladinLady": "cap", "GardenPaladinLady": "all", "NetsPaladinLady": "none"}
EARS_HIDDEN = ("NamesPaladinLady", "FurnacePaladinLady", "NetsPaladinLady")
EARS_ONLY = ()
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
