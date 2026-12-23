"""Copper, Iron, Cold Iron and Crimson, the female versions: one wearer, one silhouette each (owner, Dec 22).

Purpose: Copper = a caravan guard, one great shell on the shoulder, scarf and short tunic over full trousers; Iron = a village smith in a
split apron of plates; Cold Iron = a sentinel of the snow line, faceted plate under a long open coat with a fur collar; Crimson = a
duellist, short coat, cuffed boots, half a cape of poured drops over the sword arm.
Dependencies: lady_kit.py (the shared cloth, caps and breast), panel_cloths.py (their cloths), armour_smith.py, armour_irons.py, armour_cast.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
import sys
from dataclasses import replace
from pathlib import Path

import numpy as np

import armour_cast as C
import armour_hunt as H
import armour_irons as I
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
from armour_shapes import lobe
from armour_smith import BOX, FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth, whorl

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cloth"))
import panel_cloths  # noqa: E402,F401  (adds the panel cloths to cloth_meshes)

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
WAIST = Y.WAIST


def thread(tone):
    """Two lines of stitching along the foot of a piece of cloth or leather."""
    return lambda c, h: [(0.8 * smooth(0.010, 0.004, np.abs(np.minimum(c.eb, c.et) - 0.045)) * (np.abs(c.x / 0.05 % 1 - 0.5) < 0.33), tone)]


# ===================================================================================== Copper: a caravan guard who mends her own kit
CU, WIRE = A.CU, A.WIRE
SCARF = replace(A.WOOL, base="#4E7A62", light="#94BCA2", dark="#1C3026")
OCHRE = replace(A.OCHRE, base="#B08646")
CANVAS = replace(A.WOOL, base="#8C7254", light="#C2A684", dark="#3C2C1E")


def coiled(c, spots, turns=2.2):
    """Raised spirals at (x, height, radius) on beaten copper. Sets c.coil, painted as brass wire."""
    d = np.minimum.reduce([whorl(c.x, c.y, x, y, r, turns, 1 if k % 2 else -1) for k, (x, y, r) in enumerate(spots)])
    c.coil = smooth(0.016, 0.009, d)
    return A.beaten(c, 5) + 0.018 * smooth(0.022, 0.0, d) - 0.008 * smooth(0.012, 0.0, np.abs(d - 0.030))


def small_coil(name, at, out, r=0.085):
    return A.bowl(name, at, out, r, 0.03, rings=(), tone=CU, segs=12, boss=0.3)


def shell(name, at, reach, turns=1.9, us=34):
    """A spiral drawn out like a snail's shell: the coil thickens to the rim and its last turn stands clear, so the edge shows."""
    path, thick = [], lambda u: 0.040 + 0.195 * np.asarray(u) ** 1.25
    for k in np.linspace(0, 1, us):
        a = math.radians(200) + turns * 2 * math.pi * k
        r = 0.02 + (reach - 0.02) * k ** 1.05
        path.append((at[0] + 0.17 * (1 - k) ** 0.8 - 0.05 * k, at[1] + r * math.sin(a), at[2] + r * math.cos(a)))
    lines = lambda c: 0.012 * np.abs(np.sin(c.y * 24)) + 0.012 * smooth(0.10, 0.0, np.abs(c.u - 0.5)) + 0.4 * A.beaten(c, 9)
    return roll(name, path, thick, CU, us=us, sides=9, relief=lines, layers=lambda c, h: [(smooth(0.93, 0.96, c.v), WIRE), (0.6 * smooth(0.45, 0.30, np.abs(np.sin(c.y * 24))), A.CU_DEEP)])


def copper_helm():
    """A headscarf knotted behind, held by a copper band with a coil at the brow and one on each temple."""
    folds = lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 7 + c.v * 2.4)) ** 0.7 * smooth(1.0, 0.6, c.v) + 0.01 * (noise(c.x, c.y, 2.2, 4) - 0.5)
    parts = [Y.cap("Scarf", SCARF, rows=[(0.27, 0.755, 0.702), (0.40, 0.742, 0.690), (0.53, 0.660, 0.625), (0.63, 0.470, 0.450), (0.68, 0.004, 0.004)], relief=folds, layers=lambda c, h: [(0.9 * smooth(0.012, 0.006, np.abs(c.eb - 0.05)), OCHRE)]),
             Y.circlet("Band", CU, tall=0.10, relief=lambda c: 0.35 * A.beaten(c, 3) + ridge(np.minimum(c.eb, c.et) - 0.012, 0.018, 0.010), layers=lambda c, h: [(smooth(0.024, 0.018, np.minimum(c.eb, c.et)), WIRE)])]
    parts.append(small_coil("Brow", (0, -0.628, 0.292), (0, -1, 0.05), 0.085))
    parts += [small_coil(f"Temple{s}", (s * 0.690, -0.245, 0.275), (s, -0.45, 0), 0.085) for s in (-1, 1)]
    # the end of the scarf is wound into a coil high at the back, the same shell she carries on her shoulder
    out, side, up = np.array((0, 0.80, 0.60)), np.array((1.0, 0, 0)), np.array((0, -0.60, 0.80))
    coil = []
    heart = np.array((0, 0.60, 0.46))
    for k in np.linspace(0, 1, 34):
        q, r = 2 * math.pi * 2.1 * k - 0.6, 0.03 + 0.315 * k
        coil.append(tuple(heart + out * (0.36 - 0.26 * k ** 1.3) + side * r * math.sin(q) + up * r * math.cos(q)))
    parts.append(roll("Coil", coil, lambda u: 0.003 + (0.058 + 0.075 * np.asarray(u)) * smooth(1.0, 0.90, np.asarray(u)), SCARF, us=24, sides=5, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 13 + c.u * 6)), layers=lambda c, h: [(0.85 * smooth(0.035, 0.022, np.abs(c.u - 0.50)), OCHRE)]))
    parts.append(small_coil("CoilPin", tuple(heart + out * 0.42), tuple(out), 0.110))
    parts.append(disc("Knot", (0.10, 0.86, 0.10), (0.1, 1, 0.1), 0.13, [(1, -0.06), (0.8, 0.05), (0, 0.09)], SCARF, 8, relief=lambda c: 0.02 * np.abs(np.sin(c.u * 19))))
    for i, (tip, wide) in enumerate((((0.34, 0.98, -0.42), 0.20), ((0.02, 1.02, -0.30), 0.17))):
        parts.append(shard(f"End{i}", (0.10, 0.90, 0.08), tip, wide, SCARF, (0.1, 1, 0.2), thick=0.035, belly=0.75, curl=0.03, blunt=0.7, back=True, rims="btlr", relief=lambda c: 0.012 * np.sin(c.x * 40), layers=lambda c, h: [(smooth(0.86, 0.90, c.v) * smooth(0.97, 0.94, c.v), OCHRE)]))
    return parts


def copper_torso():
    parts = [Y.bodice(OCHRE, layers=lambda c, h: [(0.7 * smooth(0.012, 0.006, np.abs(np.abs(c.x % 0.26 - 0.13) - 0.02)), SCARF)])]
    parts.append(Y.breast("Breast", 0, relief=lambda c: coiled(c, ((0.0, 0.40, 0.235), (-0.47, 0.52, 0.13), (0.47, 0.52, 0.13)), 2.4) + border(c)[0], tone=CU, layers=A.wired("bts", 0.034, more=lambda c, h: [(c.coil, WIRE)])))
    parts.append(Y.breast("Backplate", 180, relief=lambda c: coiled(c, ((0.0, 0.42, 0.24),), 2.6) + border(c)[0], tone=A.CU_DEEP, layers=A.wired("bts", 0.034, more=lambda c, h: [(c.coil, WIRE)]), out=-0.01))
    # three hammered bands, each closer than the last; each ends in a small coil, the coils running down to the belt
    for i, (foot, out) in enumerate(((0.005, 0.070), (-0.135, 0.054), (-0.275, 0.038))):
        lean = lambda th, k=i: 0.045 * np.sin(np.radians(th - 20))
        parts.append(Y.ring(f"Waist{i}", foot, 0.165, out, CU if i != 1 else A.CU_DEEP, low=lean, high=lean, relief=lambda c: 0.8 * A.beaten(c, 7) + border(c, 0.028, 0.018, 0.012, "b")[0], layers=A.wired("b", 0.026)))
        x = -0.30 + 0.17 * i
        parts.append(small_coil(f"Coil{i}", (x, -Y.girth(foot + 0.05, 2, out + 0.050), foot + 0.05), (0, -1, 0), 0.090))
    parts.append(Y.yoke(OCHRE))
    parts.append(Y.ring("Belt", -0.545, 0.165, 0.050, A.TAN, lip=0.0, rims="bt", relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.052, 0.010, 0.007) + 0.4 * A.beaten(c, 11), layers=thread(OCHRE)))
    parts.append(small_coil("Buckle", (0.06, -0.525, -0.465), (0, -1, 0), 0.115))
    parts.append(limb("Pouch", [(-0.98, 0.10, 0.06), (-0.94, 0.155, 0.095), (-0.70, 0.150, 0.090), (-0.60, 0.115, 0.055), (-0.595, 0.003, 0.003)], FULL, 4, us=9, vs=5, at=(-0.52, -0.60), tone=A.TAN, rims="", relief=lambda c: groove(np.abs(c.P[..., 2] + 0.76) - 0.0, 0.012, 0.010)))
    # the long scarf, wound twice round the neck over the shoulders
    for i, (z, a, b, r) in enumerate(((0.70, 0.78, 0.565, 0.115), (0.80, 0.66, 0.545, 0.095))):
        ring_ = [(a * math.sin(t), -b * math.cos(t) + 0.02, z + 0.05 * math.sin(t + 1.5 * i) - 0.03 * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 21)]
        parts.append(roll(f"Wrap{i}", ring_, r, SCARF, us=18, sides=6, relief=lambda c: 0.016 * np.abs(np.sin(c.u * 16 + c.y * 5)), layers=lambda c, h: [(0.85 * smooth(0.035, 0.022, np.abs(c.u - 0.62)), OCHRE)]))
    return parts


def copper_shoulder():
    """Her shield arm: the caravan's great shell."""
    return [Y.sleeve(OCHRE), limb("Cap", [(-0.02, 0.575, 0.590), (0.40, 0.575, 0.585), (0.59, 0.565, 0.570), (0.68, 0.38, 0.38), (0.73, 0.004, 0.004)], FULL, 5, us=13, vs=5, low=lambda th: 0.30 * A.window(th, -90, 44, 24), rims="b", thick=0.045, tone=A.CU_DEEP, relief=lambda c: A.beaten(c, 5) + border(c, 0.034, 0.020, 0.014, "b")[0], layers=A.wired("b", 0.034)),
            shell("Shell", (0.62, 0.02, 0.32), 0.57)]


def copper_arm():
    """The other arm: leather and three small lames."""
    clear = lambda th: 0.24 * A.window(th, -90, 44, 24)
    parts = [Y.sleeve(OCHRE)]
    for i, (foot, a) in enumerate(((-0.16, 0.545), (0.06, 0.560), (0.28, 0.575))):
        top = [(foot + 0.24, a - 0.01, a - 0.01)] if i < 2 else [(0.46, a, a), (0.60, 0.57, 0.57), (0.69, 0.36, 0.36), (0.72, 0.004, 0.004)]
        parts.append(limb(f"Lame{i}", [(foot, a + 0.012, a + 0.012)] + top, FULL, 6, us=BOX, vs=2 if i < 2 else 5, tone=CU if i != 1 else A.CU_DEEP, rims="b", thick=0.04, low=clear if i == 2 else None, relief=lambda c: A.beaten(c, 5) + border(c, 0.030, 0.018, 0.012, "b")[0], layers=A.wired("b", 0.028)))
    return parts


def copper_bracer():
    """A drawn bar of copper wound round the forearm, both ends turned into coils."""
    path = []  # two points at every corner of the arm, so the bar lies on the sleeve all the way round
    turns = [90 + 360 * n + q for n in range(3) for q in (0, 39, 51, 90, 129, 141, 180, 219, 231, 270, 309, 321)] + [90 + 360 * 3]
    for k, a in zip(np.linspace(0, 1, len(turns)), np.radians(turns)):
        q = (abs(math.sin(a)) ** 14 + abs(math.cos(a)) ** 14) ** (-1 / 14) * 0.545
        path.append((q * math.sin(a), -q * math.cos(a), -0.34 + 0.56 * k))
    return [*Y.under(A.TAN, layers=thread(OCHRE)), Y.drum(A.ELBOW, OCHRE), roll("Wound", path, lambda u: 0.058 - 0.012 * np.abs(2 * np.asarray(u) - 1), CU, us=37, sides=6, relief=lambda c: 0.3 * A.beaten(c, 3)),
            small_coil("Low", (0.555, 0, -0.34), (1, 0, 0), 0.125), small_coil("High", (0.560, 0, 0.24), (1, 0, 0), 0.125)]


def copper_glove():
    return [Y.glove(A.TAN), Y.wrist(A.TAN)]


def copper_cuisse():
    return [Y.full("Trouser", [(-0.60, 0.585, 0.605), (-0.30, 0.590, 0.625), (0.10, 0.555, 0.585), (0.58, 0.490, 0.500)], CANVAS, at=0.06, vs=5, depth=0.026)]


def copper_greave():
    """Full trousers gathered into the boot; one copper plate on the shin with a coil in it."""
    parts = [Y.full("Trouser", [(-0.06, 0.525, 0.530), (0.06, 0.575, 0.600), (0.32, 0.585, 0.610), (0.60, 0.560, 0.575)], CANVAS, at=0.06, vs=5, depth=0.055), Y.drum(A.KNEE, CANVAS),
             limb("Shaft", [(-0.60, 0.520, 0.530), (-0.20, 0.535, 0.545), (0.06, 0.560, 0.575)], FULL, 8, us=BOX, vs=3, tone=A.TAN, rims="t", thick=0.04, at=(0.02, 0), relief=lambda c: groove(np.abs(c.et - 0.08) - 0.03, 0.010, 0.007) + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5), layers=thread(OCHRE))]
    parts.append(lobe("Shin", [(-0.52, 0.545, 0.552), (-0.10, 0.555, 0.570), (0.20, 0.590, 0.625)], 0, 33, "shield", CU, n=7, us=5, thick=0.045, belly=0.03, relief=lambda c: coiled(c, ((0, 0.46, 0.15),), 2.2) + border(c, 0.030, 0.018, 0.012)[0], layers=A.wired("bts", 0.030, more=lambda c, h: [(c.coil, WIRE)])))
    return parts


# ===================================================================================== Iron: the village smith, called to fight
IR, BAND = I.IR, I.IR_BAND
LINEN = replace(A.WOOL, base="#9A8A74", light="#CFC0A8", dark="#463A2C")
APRON = replace(A.HIDE, base="#6A4A34", light="#A47C5A", dark="#2A1A10")
KERCHIEF = I.MADDER
TWILL = replace(A.WOOL, base="#4A4038", light="#85766A", dark="#1E1814")


def forged(c, seed=3, pitch=0.24, sides="btlr"):
    """Drawn iron with a flat hammered edge and rivets that do not quite line up."""
    d = np.full_like(c.x, 9.0)
    for k, v in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if k in sides:
            d = np.minimum(d, v)
    along = np.where(c.eb < 0.12, c.x, c.y)
    off = 0.018 * np.sin(np.round(along / pitch) * 2.4 + seed)
    return 0.45 * I.drawn(c, seed, 0.15, 20) + 0.012 * smooth(0.10, 0.09, d) - 0.008 * smooth(0.012, 0.0, np.abs(d - 0.105)) + 0.024 * np.clip((1 - np.maximum(np.abs(along / pitch - np.round(along / pitch)) * pitch, np.abs(d - 0.052 + off)) / 0.030) * 2.0, 0, 1)


def iron_helm():
    """A red kerchief tied over the hair with its two ends standing up in front, one riveted plate across the brow. The bun stays free behind."""
    folds = lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 5 + c.v * 1.8)) ** 0.7 * smooth(1.0, 0.6, c.v) + 0.01 * (noise(c.x, c.y, 2.2, 4) - 0.5)
    up = [(0.30, 0.755, 0.702), (0.42, 0.745, 0.692), (0.55, 0.670, 0.632), (0.655, 0.480, 0.460), (0.700, 0.004, 0.004)]
    parts = [Y.cap("Kerchief", KERCHIEF, rows=up, deep=0.03, relief=folds, layers=lambda c, h: [(0.7 * smooth(0.024, 0.016, np.hypot(((c.u * 20 + 0.5 * np.floor(c.y / 0.13)) % 1 - 0.5) * c.width / 20 * np.interp(c.v, [0, 0.35, 1], [1, 1, 0.1]), c.y % 0.13 - 0.065)) * smooth(0.60, 0.55, c.v), LINEN)])]
    crest = lambda th: 0.07 * np.clip(1 - near(th, 0) / 40, 0, 1)
    parts.append(limb("Brow", [(0.225, 0.768, 0.712), (0.31, 0.778, 0.722), (0.40, 0.768, 0.714)], (-98, 98), 2.2, us=[-98, -72, -48, -24, 0, 24, 48, 72, 98], vs=3, tone=IR, rims="btlr", back=True, thick=0.045, at=Y.SNUG, high=crest, relief=lambda c: forged(c, 5, 0.21, "t") + border(c, 0.024, 0.016, 0.010, "b")[0]))
    # tied in front, over the brow, as one does with both hands free: the two ends stand up
    parts.append(disc("Knot", (0.13, -0.480, 0.575), (0.1, -0.75, 0.65), 0.120, [(1, -0.05), (0.8, 0.055), (0, 0.090)], KERCHIEF, 8, relief=lambda c: 0.02 * np.abs(np.sin(c.u * 19))))
    for s, tip in ((-1, (-0.27, -0.50, 0.93)), (1, (0.50, -0.42, 0.98))):
        parts.append(shard(f"Tail{s}", (0.13 + s * 0.04, -0.485, 0.590), tip, 0.27, KERCHIEF, (s * 0.15, -1, 0.35), thick=0.035, belly=0.72, curl=0.02, blunt=0.55, back=True, rims="btlr", relief=lambda c: 0.012 * np.sin(c.x * 40)))
    return parts


def stamp(c, x, y):
    """The maker's stamp: a hammer in a sunk square."""
    p, q = np.abs(c.x - x), c.y - y
    box = np.maximum(p, np.abs(q)) - 0.115
    mark = np.minimum(np.maximum(p - 0.070, np.abs(q - 0.045) - 0.026), np.maximum(p - 0.014, np.abs(q + 0.020) - 0.062))
    return -0.020 * smooth(0.004, -0.004, box) + 0.020 * smooth(0.004, -0.004, mark)


def iron_torso():
    parts = [Y.bodice(LINEN, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 15 + 0.8 * np.sin(c.y * 5))) + 0.01 * (noise(c.x, c.y, 2, 4) - 0.5))]
    parts.append(Y.breast("Breast", 0, tone=IR, relief=lambda c: forged(c, 3, 0.26) + stamp(c, 0, c.height * 0.40)))
    parts.append(Y.breast("Backplate", 180, tone=IR, relief=lambda c: forged(c, 8, 0.26), out=-0.01))

    def crossed(c):  # riveted straps run slantwise from the breast to the belt and cross on the middle line
        x, z = c.P[..., 0], c.P[..., 2]
        h, c.band = I.drawn(c, 14, 0.13, 90), 0 * x
        for s in (-1, 1):
            for k in (-0.52, -0.17, 0.17, 0.52):
                d = np.abs(s * x - k - 0.85 * (z + 0.2)) / 1.31
                h = np.maximum(h, I.strap(d, 0.050, 0.022))
                c.band = np.maximum(c.band, smooth(0.052, 0.044, d))
        return h + border(c, 0.022, 0.014, 0.010, "b")[0]
    for i, (foot, out) in enumerate(((-0.02, 0.066), (-0.165, 0.050), (-0.31, 0.034))):
        dip = lambda th, k=i: -0.07 * np.clip(1 - near(th, 0) / 60, 0, 1)
        parts.append(Y.ring(f"Waist{i}", foot, 0.185, out, IR, low=dip, high=dip, relief=crossed, layers=lambda c, h: [(c.band, BAND)]))
    parts.append(Y.yoke(APRON, relief=lambda c: 0.012 * (noise(c.x, c.y, 2, 5) - 0.5)))
    parts.append(Y.ring("Belt", -0.585, 0.20, 0.052, APRON, lip=0.0, rims="bt", relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.066, 0.010, 0.007), layers=thread(LINEN)))
    parts.append(S.small([disc("Buckle", (0, 0, 0), (0, -1, 0), 0.155, [(1, -0.03), (0.95, 0.030), (0.66, 0.030), (0.62, 0.0), (0, 0.0)], BAND, 4, up=(1, 0, 1), layers=lambda c, h: [(smooth(0.58, 0.62, c.v), APRON)])], (0, -0.525, -0.485)))
    for s in (-1, 1):  # the apron's straps go up over the shoulders
        path = [(s * 0.52, -0.600, 0.56), (s * 0.56, -0.500, 0.83), (s * 0.57, 0.0, 0.875), (s * 0.56, 0.49, 0.835), (s * 0.52, 0.575, 0.56)]
        parts.append(A.K.ribbon(f"Strap{s}", path, 0.20, APRON, across=(1, 0, 0), us=7, vs=2, thick=0.04, rims="bt", flip=True, layers=thread(LINEN)))
        parts.append(disc(f"Stud{s}", (s * 0.52, -0.625, 0.60), (0, -1, 0.1), 0.055, [(1, -0.02), (0.7, 0.03), (0, 0.04)], BAND, 6))
    return parts + [Y.neck(KERCHIEF, 0.80), roll("Kerchief", [(0.66 * math.sin(t), -0.54 * math.cos(t), 0.755 - 0.05 * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 19)], 0.075, KERCHIEF, us=19, sides=6, relief=lambda c: 0.014 * np.abs(np.sin(c.u * 14 + c.y * 6)))]


def iron_pauldron():
    """A thick forge sleeve; two short iron plates at its top."""
    clear = lambda th: 0.26 * A.window(th, -90, 44, 24)
    return [Y.sleeve(APRON), Y.full("Forge", [(-0.60, 0.565, 0.565), (-0.48, 0.615, 0.620), (-0.10, 0.600, 0.605), (0.26, 0.540, 0.545)], APRON, at=0.05, count=7, depth=0.040, vs=4, rims="b"),
            limb("Lame", [(0.02, 0.610, 0.615), (0.32, 0.590, 0.595)], FULL, 6, us=BOX, vs=2, tone=BAND, rims="b", thick=0.045, at=(0.03, 0), low=clear, relief=lambda c: forged(c, 4, 0.25, "b")),
            limb("Cap", [(0.24, 0.600, 0.605), (0.46, 0.590, 0.595), (0.60, 0.572, 0.575), (0.70, 0.38, 0.38), (0.735, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=IR, rims="b", thick=0.05, at=(0.03, 0), low=clear, relief=lambda c: forged(c, 6, 0.25, "b"))]


def iron_bracer():
    """A smith's gauntlet, wide at the elbow, with iron splints riveted down it."""
    def splint(c):
        q = (c.u * 9) % 1 - 0.5
        w = c.width / 9
        d = 0.36 * w - np.abs(q) * w
        c.iron = smooth(-0.004, 0.004, d) * smooth(0.05, 0.06, c.e)
        rivet = np.maximum(np.abs(q) * w, np.minimum(np.abs(c.eb - 0.11), np.abs(c.et - 0.11)))
        return 0.026 * c.iron + 0.022 * np.clip((1 - rivet / 0.030) * 2, 0, 1) + 0.4 * I.drawn(c, 21, 0.12)
    return [*Y.under(LINEN), Y.drum(A.ELBOW, APRON), limb("Gauntlet", [(-0.50, 0.545, 0.545), (-0.10, 0.575, 0.575), (0.24, 0.625, 0.625), (0.32, 0.630, 0.630)], FULL, 7, us=BOX, vs=4, at=(0.03, 0), tone=APRON, rims="bt", back=True, thick=0.05, relief=splint, layers=lambda c, h: [(c.iron, IR)]),
            limb("Strap", [(-0.40, 0.590, 0.590), (-0.30, 0.595, 0.595)], FULL, 7, us=BOX, vs=2, at=(0.02, 0), tone=BAND, rims="bt", thick=0.03, relief=lambda c: border(c, 0.016, 0.012, 0.008, "bt")[0])]


def iron_glove():
    return [Y.glove(APRON), Y.wrist(APRON), lobe("Back", [(-0.14, 0.535, 0.535), (0.0, 0.548, 0.548), (0.12, 0.548, 0.548)], 90, 34, "shield", IR, n=8, us=3, thick=0.03, relief=lambda c: 0.5 * forged(c, 2, 0.2))]


def iron_cuisse():
    return [Y.full("Trouser", [(-0.60, 0.545, 0.550), (-0.10, 0.545, 0.550), (0.58, 0.490, 0.495)], TWILL, at=0.03, count=8, depth=0.03, vs=4)]


def iron_greave():
    parts = [Y.hose(TWILL, True), Y.drum(A.KNEE, TWILL), limb("Shaft", [(-0.60, 0.520, 0.525), (0.0, 0.540, 0.550), (0.34, 0.560, 0.575)], FULL, 8, us=BOX, vs=3, tone=APRON, rims="t", thick=0.045, at=(0.02, 0), relief=lambda c: groove(np.abs((c.y - 0.12) % 0.30 - 0.15) - 0.045, 0.010, 0.007), layers=thread(LINEN))]
    parts.append(lobe("Shin", [(-0.56, 0.555, 0.575), (-0.05, 0.570, 0.595), (0.30, 0.585, 0.620)], 0, 46, "shield", IR, n=7, us=5, thick=0.05, belly=0.03, relief=lambda c: forged(c, 9, 0.23)))
    parts.append(limb("Knee", [(0.26, 0.565, 0.585), (0.42, 0.575, 0.625), (0.66, 0.570, 0.625), (0.80, 0.540, 0.575)], (-56, 56), 6, us=[-56, -40, -20, 0, 20, 40, 56], vs=4, tone=BAND, rims="btlr", back=True, thick=0.045, relief=lambda c: forged(c, 11, 0.24)))
    return parts


# ===================================================================================== Cold Iron: a sentinel of the snow line
CI, CI_DEEP = I.CI, I.CI_DEEP
WOOLEN = replace(A.WOOL, base="#5E6C7C", light="#9AA8B8", dark="#242C36")
FUR = replace(I.FLEECE, base="#D6D0C4", light="#FBF8F0", dark="#7A7468")
ICE = replace(CI, base="#C6D4DE", light="#FFFFFF", dark="#5A6C7C", rough=0.55)
SIDES = [-180, -146, -112, -78, -45, -22, 0, 22, 45, 78, 112, 146, 180]


SOFT = H.tufts(replace(FUR, base="#FBF8F0"), 0.22, 0.060)  # long uneven locks, paling toward their points


def ruff(name, rows, us=25, span=FULL, n=3.0, ragged=0.07, **kw):
    """A band of fur with a soft ragged foot."""
    loose = lambda th: -ragged * (0.5 + 0.5 * np.sin(np.radians(th) * 9 + 2 * np.sin(np.radians(th) * 4))) * np.where(np.abs(th) > 179, 0.5, 1)
    return limb(name, rows, span, n, us=us, vs=len(rows), tone=FUR, low=loose, **SOFT, rims=kw.pop("rims", "b"), back=True, thick=0.05, **kw)


def ice(c, sides="btlr", seed=0):
    """Split ice: flat faces of different slope, meeting in crisp straight lines, frost along the edge."""
    k = 1.25
    p = np.stack([c.x * math.cos(a) + c.y * math.sin(a) for a in (0.35 + seed, 1.45 + seed, 2.50 + seed)])
    tri = np.abs((p * k + 0.3 * seed) % 1 - 0.5)
    c.frost = np.maximum(smooth(0.09, 0.0, c.e) * noise(c.x, c.y, 9, 5), 0.0)
    return 0.034 * tri.min(0) * 2 + 0.012 * tri[0] + I.bevel(c, 0.045, 0.014, sides)


def icy(tone=CI, sides="btlr", seed=0, **kw):
    return dict(tone=tone, relief=lambda c: ice(c, sides, seed), layers=lambda c, h: [(0.8 * c.frost, ICE)], **kw)


def coldiron_helm():
    """A steep cap of flat plates running up to a point, its brim a soft roll of fur."""
    rows = [(0.29, 0.755, 0.705), (0.38, 0.750, 0.700), (0.50, 0.680, 0.645), (0.72, 0.470, 0.460), (0.94, 0.235, 0.235), (1.13, 0.004, 0.004)]
    parts = [I.cut(limb("Cap", rows, FULL, 2.2, us=SIDES, vs=6, at=Y.SNUG, low=Y.nape(0.13), rims="b", back=True, thick=0.035, **icy(sides="b", seed=0.2)))]
    parts.append(limb("Brim", [(0.17, 0.750, 0.692), (0.21, 0.800, 0.742), (0.29, 0.815, 0.757), (0.37, 0.790, 0.732), (0.43, 0.690, 0.635)], FULL, 2.2, us=25, vs=5, tone=FUR, at=Y.SNUG, low=Y.nape(0.13), high=Y.nape(0.13), rims="", **SOFT))
    return parts


def coldiron_torso():
    parts = [Y.bodice(WOOLEN)]
    for name, centre, out in (("Breast", 0, 0.0), ("Backplate", 180, -0.01)):
        parts.append(I.cut(Y.breast(name, centre, us=[centre - 74, centre - 50, centre - 22, centre, centre + 22, centre + 50, centre + 74], vs=5, out=out, n=4.2, **icy(seed=0.0 if centre else 0.4))))
    # plates split like ice: every foot runs in sharp points, each row closer to the body
    peaks = [-180, -158, -135, -112, -90, -68, -45, -22, 0, 22, 45, 68, 90, 112, 135, 158, 180]
    for i, (foot, out) in enumerate(((0.01, 0.078), (-0.145, 0.058), (-0.30, 0.038))):
        jag = lambda th, k=i: np.where(np.round((np.asarray(th) + 180) / 22.5).astype(int) % 2 == k % 2, -0.075, 0.015) - 0.05 * np.clip(1 - near(th, 0) / 50, 0, 1)
        parts.append(I.cut(Y.ring(f"Waist{i}", foot, 0.18, out, us=peaks, low=jag, lip=0.026, **icy(CI if i != 1 else CI_DEEP, "b", 0.3 * i))))
    parts.append(Y.ring("Belt", -0.545, 0.17, 0.050, replace(A.HIDE, base="#3C4048", light="#7C8490", dark="#16181E"), lip=0.0, rims="bt", relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.056, 0.010, 0.007)))
    parts += [I.staple("Clasp", (0, -0.505, -0.46), (0, -1, 0), wide=0.15), I.staple("ClaspLow", (0, -0.505, -0.52), (0, -1, 0), wide=0.11)]
    # the coat's fronts, open over the breast, and the deep fur collar: few soft locks of uneven length
    for s in (-1, 1):
        parts.append(limb(f"Front{s}", [(-0.62, 0.925, 0.520), (-0.42, 0.890, 0.505), (-0.10, 0.990, 0.585), (0.24, 1.030, 0.665), (0.60, 1.015, 0.620)], (32, 88) if s > 0 else (-88, -32), 5, us=5, vs=5, tone=WOOLEN, rims="blr", back=True, thick=0.045, relief=Y.cloth(0.02), layers=lambda c, h: [(smooth(0.075, 0.055, c.es), FUR)]))
    parts.append(ruff("Collar", [(0.40, 1.000, 0.655), (0.58, 1.040, 0.720), (0.78, 0.985, 0.760), (0.93, 0.865, 0.760), (0.96, 0.760, 0.680)], us=[24, 38, 54, 70, 90, 110, 128, 146, 163, 180, 197, 214, 232, 250, 270, 290, 306, 322, 336], span=(24, 336), n=3.4, ragged=0.11, rims="blrt", high=lambda th: -0.24 * np.clip(1 - near(th, 180) / 70, 0, 1), bulge=lambda th, z: -0.13 * smooth(80, 30, near(th, 180))))
    return parts + [Y.neck(replace(WOOLEN, base="#3E4854"))]


def coldiron_pauldron():
    clear = lambda th: 0.26 * A.window(th, -90, 44, 24)
    cap = [-180, -146, -124, -90, -56, -34, 0, 34, 56, 90, 124, 146, 180]
    return [Y.sleeve(WOOLEN), I.cut(limb("Low", [(-0.24, 0.580, 0.580), (0.14, 0.545, 0.545)], FULL, 6, us=cap, vs=2, rims="b", thick=0.04, low=lambda th: clear(th) - 0.12 * np.clip(1 - near(th, 90) / 60, 0, 1), **icy(CI_DEEP, "b", 0.5))),
            I.cut(limb("Cap", [(0.10, 0.610, 0.610), (0.40, 0.595, 0.595), (0.60, 0.575, 0.575), (0.71, 0.36, 0.36), (0.76, 0.004, 0.004)], FULL, 5, us=cap, vs=5, rims="b", thick=0.045, low=lambda th: clear(th) - 0.14 * np.clip(1 - near(th, 90) / 60, 0, 1), **icy(CI, "b", 0.1)))]


def coldiron_bracer():
    """A faceted vambrace over the coat sleeve, fur at the cuff."""
    cap = [-180, -146, -124, -90, -56, -34, 0, 34, 56, 90, 124, 146, 180]
    point = lambda th: 0.16 * np.clip(1 - near(th, 90) / 60, 0, 1)
    return [*Y.under(WOOLEN), Y.drum(A.ELBOW, WOOLEN), I.cut(limb("Vambrace", [(-0.30, 0.545, 0.545), (-0.02, 0.560, 0.560), (0.28, 0.575, 0.575)], FULL, 7, us=cap, vs=3, rims="bt", thick=0.04, high=point, **icy(CI, "bt", 0.7))),
            ruff("Cuff", [(-0.48, 0.555, 0.555), (-0.38, 0.605, 0.605), (-0.27, 0.590, 0.590), (-0.24, 0.53, 0.53)], n=6, us=BOX, ragged=0.03)]


def coldiron_glove():
    glove = replace(A.HIDE, base="#3C4048", light="#7C8490", dark="#16181E")
    return [Y.glove(glove), Y.wrist(glove)]


def coldiron_cuisse():
    parts = [Y.hose(replace(WOOLEN, base="#4A5460"))]
    for i, (foot, top, a, b) in enumerate(((-0.46, 0.10, 0.535, 0.570), (-0.02, 0.42, 0.522, 0.560))):
        parts.append(I.cut(limb(f"Thigh{i}", [(foot, a + 0.012, b + 0.012), ((foot + top) / 2, a, b), (top, a - 0.014, b - 0.03)], (-52, 128), 7, us=[-52, -34, 0, 34, 56, 90, 128], vs=3, rims="blr", thick=0.04, low=lambda th: -0.13 * np.clip(1 - near(th, 0) / 40, 0, 1), **icy(CI if i else CI_DEEP, "blr", 0.4 * i))))
    return parts


def coldiron_greave():
    cap = [-180, -146, -124, -90, -56, -34, 0, 34, 56, 90, 124, 146, 180]
    parts = [Y.hose(replace(WOOLEN, base="#4A5460"), True), Y.drum(A.KNEE, replace(WOOLEN, base="#4A5460"))]
    parts.append(I.cut(limb("Greave", [(-0.60, 0.535, 0.545), (-0.10, 0.545, 0.570), (0.30, 0.545, 0.565)], FULL, 7, us=cap, vs=3, rims="t", thick=0.04, at=(0.01, 0), **icy(CI, "bt", 0.9))))
    parts.append(ruff("Top", [(0.18, 0.565, 0.585), (0.27, 0.605, 0.630), (0.37, 0.590, 0.612), (0.41, 0.53, 0.55)], n=6, us=BOX, ragged=0.04, at=(0.02, 0)))
    parts.append(I.cut(limb("Knee", [(0.32, 0.560, 0.610), (0.56, 0.580, 0.720), (0.86, 0.540, 0.600)], (-50, 50), 5, us=[-50, -26, 0, 26, 50], vs=3, rims="btlr", back=True, thick=0.045, **icy(CI, "btlr", 0.2))))
    return parts


# ===================================================================================== Crimson: a duellist
CR = C.CR
COAT = replace(C.CR_COAT, base="#3A2A2E", light="#7A6268", dark="#120C0E")
BLACKED = replace(A.HIDE, base="#2C2024", light="#6E565C", dark="#100A0C", rough=0.52)
LIT = replace(CR, base="#A02A32", light="#F0A096")


def poured(c, folds=5, lean=1.2, height=0.040, sides="btlr"):
    """Folds that run together one way, an engraved line in every valley, a thick lip at the edge. Sets c.dark."""
    f = (c.u * folds + lean * (1 - c.v)) % 1
    c.dark = smooth(0.10, 0.02, np.minimum(f, 1 - f)) * smooth(0.03, 0.08, c.e)
    return C.runs(c, folds, lean, height) * smooth(0.02, 0.12, c.e) + C.lip(c, sides, 0.018)


DEEP = lambda c, h: [(0.75 * c.dark, replace(CR, base="#3C0C12"))]


def drops(name, rows, count, deep, span, tone=CR, shift=0.0, n=4.0, curl=0.05, steps=6):
    """A row of poured drops hanging from one lip: each foot is round and heavy, a sharp valley runs up between two."""
    us = np.linspace(0, 1, count * steps + 1)
    s, th = A.K._angles(max(r[1] for r in rows), max(r[2] for r in rows), n, *span)
    stations = list(np.interp(us, s, th))
    share = lambda q: np.interp(q, th, s)
    off = lambda u: np.abs((u * count + shift) % 1 - 0.5) * 2
    foot = lambda q: -deep * np.sqrt(np.clip(1 - off(share(q)) ** 2.6, 0, 1))

    def relief(c):
        q = (c.u * count + shift) % 1 - 0.5
        w = c.width / count
        seam = (0.5 - np.abs(q)) * w
        low = smooth(c.height * 0.85, c.height * 0.30, c.y)
        c.dark = smooth(0.030, 0.008, seam) * low
        return 0.045 * np.sqrt(np.clip(1 - (np.abs(q) * 2) ** 2.2, 0, 1)) * low + 0.016 * ridge(c.eb - 0.024, 0.026, 1.0) - 0.020 * c.dark + 0.010 * smooth(0.25, 0.0, np.abs(q + 0.12)) * low
    return limb(name, rows, span, n, us=stations, vs=3, tone=tone, relief=relief, layers=DEEP, low=foot, bulge=lambda q, z: curl * smooth(rows[0][0] + 0.12, rows[0][0] - deep, z), rims="blr", back=True, thick=0.045)


def crimson_helm():
    """No cap: a poured diadem across the brow, its drops swept back into the hair, so the high tail swings free."""
    parts = [limb("Band", [(0.245, 0.768, 0.712), (0.29, 0.786, 0.730), (0.335, 0.768, 0.712)], (-128, 128), 2.2, us=17, vs=3, tone=CR, at=Y.SNUG, rims="btlr", back=True, thick=0.035, relief=lambda c: C.lip(c, "bt", 0.012))]
    for i, (side, long, wide) in enumerate(((0, 0.60, 0.24), (24, 0.50, 0.20), (-24, 0.50, 0.20), (47, 0.42, 0.18), (-47, 0.42, 0.18), (70, 0.34, 0.16), (-70, 0.34, 0.16))):
        a = math.radians(side)
        root = np.array([0.785 * math.sin(a), 0.10 - 0.735 * math.cos(a), 0.30])
        tip = np.array([0.785 * math.sin(a) * 0.90, 0.10 - 0.735 * math.cos(a) * 0.72, 0.30 + long]) + np.array([0, 0.18, -0.05])
        parts.append(shard(f"Drop{i}", tuple(root), tuple(tip), wide, CR if i % 2 == 0 else LIT, (math.sin(a), -math.cos(a), 0.5), thick=0.05, belly=0.24, curl=-0.02, us=5, vs=(0, 0.2, 0.45, 0.75, 1), rims="btlr", back=True, relief=lambda c: 0.030 * np.clip(1 - np.abs(c.u - 0.5) * 2, 0, 1) ** 0.6 + C.lip(c, "lr", 0.008)))
    parts.append(disc("Gem", (0, -0.645, 0.29), (0, -1, 0.05), 0.062, [(1, -0.02), (0.75, 0.035), (0, 0.055)], A.GEM, 8, edge=lambda a: 1 + 0.45 * np.clip(np.cos(np.radians(a)), 0, 1) ** 4))
    return parts


def crimson_torso():
    """A short fitted coat; on it a breast poured in one, and folded plates that all wrap to her left hip."""
    piping = replace(CR, base="#A8323A", metal=0.0, rough=0.8)
    parts = [Y.bodice(COAT, layers=lambda c, h: [(0.8 * smooth(0.014, 0.008, np.abs(np.abs(c.P[..., 0]) - 0.72)), piping)])]
    parts.append(Y.breast("Breast", 0, tone=CR, relief=lambda c: poured(c, 6, 1.6, 0.040), layers=DEEP))
    parts.append(Y.breast("Backplate", 180, tone=CR, relief=lambda c: poured(c, 5, 1.4, 0.034), layers=DEEP, out=-0.01))
    for i, (foot, out) in enumerate(((0.03, 0.082), (-0.085, 0.068), (-0.20, 0.054), (-0.315, 0.040))):
        wrap = lambda th, k=i: -0.13 * np.sin(np.radians(np.asarray(th))) * np.clip(np.cos(np.radians(np.asarray(th))) + 0.55, 0.15, 1)  # each lies higher on the right and sweeps down to the left
        parts.append(Y.ring(f"Fold{i}", foot, 0.17, out, CR if i % 2 == 0 else LIT, low=wrap, high=wrap, lip=0.026, vs=3, relief=lambda c: 0.028 * smooth(c.height, 0.0, c.y) ** 1.6 + C.lip(c, "b", 0.018), layers=lambda c, h: [(0.7 * smooth(0.10, 0.02, c.et), replace(CR, base="#3C0C12"))]))
    parts.append(Y.ring("Belt", -0.555, 0.15, 0.048, BLACKED, lip=0.0, rims="bt", relief=lambda c: C.lip(c, "bt", 0.010)))
    heart = lambda a: 1 + 0.45 * np.clip(np.cos(np.radians(a)), 0, 1) ** 4
    parts += [disc("ClaspRim", (0.44, -0.500, -0.475), (0.35, -1, 0), 0.150, [(1, -0.04), (0.95, 0.03), (0.66, 0.035), (0, 0.0)], CR, 12, edge=heart), disc("Clasp", (0.444, -0.512, -0.475), (0.35, -1, 0), 0.088, [(1, 0), (0.7, 0.04), (0, 0.055)], A.GEM, 10, edge=heart)]
    parts.append(limb("Collar", [(0.66, 0.90, 0.555), (0.80, 0.755, 0.585), (0.99, 0.790, 0.690)], (28, 332), 3, us=15, vs=3, tone=COAT, rims="btlr", back=True, thick=0.04, layers=lambda c, h: [(smooth(0.040, 0.028, np.minimum(c.et, c.es)), piping)]))
    return parts + [Y.neck(COAT)]


def crimson_cape():
    """Her sword arm: half a cape of drops, four rows poured one over the other down to the elbow."""
    span = (-44, 224)
    parts = [Y.sleeve(COAT)]
    for i, (foot, top, low, high, count, deep) in enumerate(((-0.44, -0.10, 0.800, 0.665, 6, 0.24), (-0.20, 0.14, 0.755, 0.640, 6, 0.24), (0.04, 0.38, 0.710, 0.610, 5, 0.24), (0.28, 0.56, 0.665, 0.545, 5, 0.22))):
        parts.append(drops(f"Row{i}", [(foot, low, low), ((foot + top) / 2, (low + high) / 2 + 0.015, (low + high) / 2 + 0.015), (top, high, high)], count, deep, span, CR if i % 2 else LIT, 0.5 * (i % 2)))
    parts.append(limb("Cap", [(0.44, 0.620, 0.620), (0.60, 0.588, 0.588), (0.72, 0.34, 0.34), (0.77, 0.004, 0.004)], FULL, 4, us=17, vs=4, tone=CR, rims="b", thick=0.045, low=lambda th: 0.10 * A.window(th, -90, 44, 24), relief=lambda c: poured(c, 9, 0.8, 0.026, "b"), layers=DEEP))
    return parts


def crimson_pauldron():
    clear = lambda th: 0.26 * A.window(th, -90, 44, 24)
    return [Y.sleeve(COAT), limb("Cap", [(0.14, 0.590, 0.590), (0.44, 0.580, 0.580), (0.60, 0.565, 0.565), (0.69, 0.37, 0.37), (0.73, 0.004, 0.004)], FULL, 5, us=17, vs=5, tone=CR, rims="b", thick=0.045, low=clear, relief=lambda c: poured(c, 9, 1.0, 0.030, "b"), layers=DEEP),
            lobe("Drop", [(-0.34, 0.625, 0.60), (0.04, 0.625, 0.60), (0.40, 0.600, 0.58), (0.62, 0.45, 0.45)], 90, 40, "drop", LIT, n=5, us=7, belly=0.04, thick=0.045, relief=lambda c: poured(c, 2.5, 0.8, 0.034, "blr"), layers=DEEP)]


def crimson_bracer():
    point = lambda th: 0.24 * np.clip(1 - near(th, 90) / 55, 0, 1) ** 1.2
    return [*Y.under(COAT), Y.drum(A.ELBOW, COAT), limb("Arm", [(-0.44, 0.535, 0.535), (-0.08, 0.545, 0.545), (0.26, 0.570, 0.570)], FULL, 7, us=BOX, vs=4, tone=CR, rims="bt", thick=0.04, high=point, relief=lambda c: poured(c, 7, 1.2, 0.034, "bt"), layers=DEEP)]


def crimson_glove():
    return [Y.glove(BLACKED), Y.wrist(BLACKED), lobe("Back", [(-0.15, 0.530, 0.530), (0.0, 0.545, 0.545), (0.13, 0.545, 0.545)], 90, 32, "drop", CR, n=8, us=5, belly=0.02, thick=0.03)]


def crimson_cuisse():
    """The boot is so tall that its turned cuff sits on the thigh, open behind the knee."""
    parts = [Y.hose(COAT)]
    parts.append(lobe("Thigh", [(-0.20, 0.545, 0.570), (0.14, 0.535, 0.560), (0.44, 0.510, 0.535)], 6, 46, "drop", CR, n=7, us=[-40, -24, 6, 36, 52], belly=0.02, thick=0.04, relief=lambda c: poured(c, 3, 0.9, 0.034, "blr"), layers=DEEP))
    parts.append(limb("Cuff", [(-0.62, 0.560, 0.610), (-0.40, 0.590, 0.655), (-0.16, 0.640, 0.725)], (-58, 130), 5, us=[-58, -38, -18, 0, 18, 38, 56, 78, 102, 130], vs=3, tone=BLACKED, rims="btlr", back=True, thick=0.045, at=(0.05, 0), high=lambda th: 0.10 * np.clip(1 - near(th, 30) / 60, 0, 1), relief=lambda c: 0.012 * (noise(c.x, c.y, 2, 5) - 0.5) + C.lip(c, "t", 0.014), layers=lambda c, h: [(smooth(0.060, 0.048, c.et), LIT)]))
    return parts


def crimson_greave():
    parts = [Y.hose(BLACKED, True), Y.drum(A.KNEE, BLACKED), limb("Shaft", [(-0.60, 0.520, 0.525), (-0.05, 0.535, 0.550), (0.40, 0.535, 0.550)], FULL, 9, us=BOX, vs=3, tone=BLACKED, rims="t", thick=0.035, relief=lambda c: 0.014 * (noise(c.x, c.y * 2, 2, 5) - 0.5))]
    parts.append(lobe("Shin", [(-0.56, 0.550, 0.570), (0.0, 0.565, 0.595), (0.52, 0.560, 0.640)], 0, 44, "drop", CR, n=7, us=7, belly=0.035, thick=0.045, relief=lambda c: poured(c, 3, 1.0, 0.036), layers=DEEP))
    parts.append(disc("Spur", (0.560, 0.0, -0.40), (1, 0, 0), 0.085, [(1, -0.02), (0.7, 0.03), (0, 0.045)], BLACKED, 10))
    return parts


# =====================================================================================
BUILDERS = {
    "CopperLady": dict(Helm=copper_helm, Torso=copper_torso, **Y.two_sided(copper_arm, copper_shoulder), Bracer=copper_bracer, Glove=copper_glove, Cuisse=copper_cuisse, Greave=copper_greave, Boot=A.copper_boot),
    "IronLady": dict(Helm=iron_helm, Torso=iron_torso, Pauldron=iron_pauldron, Bracer=iron_bracer, Glove=iron_glove, Cuisse=iron_cuisse, Greave=iron_greave, Boot=I.iron_boot),
    "ColdIronLady": dict(Helm=coldiron_helm, Torso=coldiron_torso, Pauldron=coldiron_pauldron, Bracer=coldiron_bracer, Glove=coldiron_glove, Cuisse=coldiron_cuisse, Greave=coldiron_greave, Boot=I.coldiron_boot),
    "CrimsonSteelLady": dict(Helm=crimson_helm, Torso=crimson_torso, **Y.two_sided(crimson_cape, crimson_pauldron), Bracer=crimson_bracer, Glove=crimson_glove, Cuisse=crimson_cuisse, Greave=crimson_greave, Boot=C.crimson_boot),
}
DRAPES = {"CopperLady": [("CaravanTunic", "#FFFFFF"), ("ScarfCape", "#FFFFFF")], "IronLady": [("SmithApron", "#FFFFFF")], "ColdIronLady": [("SentinelCoat", "#FFFFFF")], "CrimsonSteelLady": [("DuellistCoat", "#FFFFFF")]}
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
