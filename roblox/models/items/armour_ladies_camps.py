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


def standing(name, t, half, foot, tall, off, tone, seed, point=0.0, lean=0.14, **kw):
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
    made = hewn(0, seed, 0.17, margin=0.040, top=0.030, field=lambda c: 1.0 * (c.v < knee + 0.01))
    return K.surface(name, base, 3, [0, knee, 1] if point else 2, tone, thick=0.060, rims="btlr", back=True, **made, **kw)


def names_helm():
    """A close violet hood drawn up to a point, and the wall of names across her brow: a pointed tablet in the middle, two low wings."""
    pleat = lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 14)) * smooth(0.02, 0.16, c.eb) + 0.008 * (noise(c.x, c.y, 2.2, 5) - 0.5)
    side = to_cheeks(limb("Hood", [(-0.80, 0.860, 0.850), (-0.56, 0.790, 0.768), (-0.40, 0.740, 0.700), (-0.20, 0.730, 0.690)], (52, 308), 2.4, us=21, vs=5, tone=VIOLET, at=SNUG, rims="blr", back=True, thick=0.045, relief=pleat))
    chin = limb("Chin", [(-0.70, 0.680, 0.690), (-0.57, 0.660, 0.665), (-0.46, 0.645, 0.645)], (-66, 66), 2.2, us=11, vs=3, tone=VIOLET, rims="btlr", back=True, thick=0.035, relief=lambda c: 0.012 * np.abs(np.sin(c.v * 7)), high=lambda th: 0.10 * smooth(30, 60, near(th, 0)))
    # one cloth from the peak down to the nape; at the brow it is cut away for the face
    low = lambda th: 0.03 - 0.86 * smooth(47, 60, near(th, 0)) - 0.10 * smooth(110, 180, near(th, 0))
    top = limb("Crown", [(0.215, 0.778, 0.725), (0.46, 0.764, 0.712), (0.66, 0.640, 0.600), (0.86, 0.445, 0.430), (1.06, 0.255, 0.250), (1.24, 0.075, 0.075), (1.27, 0.004, 0.004)], FULL, 2.3, us=[-180, -158, -136, -114, -92, -75, -61, -46, -30, -15, 0, 15, 30, 46, 61, 75, 92, 114, 136, 158, 180], vs=[0, 0.30, 0.52, 0.66, 0.80, 0.94, 1], tone=VIOLET, at=SNUG, rims="b", back=True, thick=0.045, low=low, relief=pleat)
    wall = [standing("Middle", 0, 0.300, 0.250, 0.54, 0.048, SLATE, 3, point=0.26)]
    for s in (-1, 1):
        wall.append(standing(f"Wing{s}", s * 43, 0.255, 0.235, 0.40, 0.036, DARK, 5 + s))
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
    x = 0.62
    a = np.array(body(x, -0.60, 0.150))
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


# =====================================================================================
BUILDERS = {
    "NamesPaladinLady": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=L.gloved(PITCH), Cuisse=names_cuisse, Greave=names_greave, Boot=shoes(PITCH)),
    "FurnacePaladinLady": dict(Helm=furnace_helm, Torso=furnace_torso, Pauldron=furnace_pauldron, Bracer=furnace_bracer, Glove=L.gloved(shade(F.HIDE, 0.55)), Cuisse=furnace_cuisse, Greave=furnace_greave, Boot=shoes(PITCH)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NamesPaladinLady": [("NamesLadySkirt", "#FFFFFF")], "FurnacePaladinLady": [("FurnaceLadySkirt", "#FFFFFF")]}
HAIR = {"NamesPaladinLady": "none", "FurnacePaladinLady": "cap"}
EARS_HIDDEN = ("NamesPaladinLady", "FurnacePaladinLady")
EARS_ONLY = ()
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
