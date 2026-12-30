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


# =====================================================================================
BUILDERS = {
    "NamesPaladinLady": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=L.gloved(PITCH), Cuisse=names_cuisse, Greave=names_greave, Boot=shoes(PITCH)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NamesPaladinLady": [("NamesLadySkirt", "#FFFFFF")]}
HAIR = {"NamesPaladinLady": "none"}
EARS_HIDDEN = ("NamesPaladinLady",)
EARS_ONLY = ()
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
