"""The second cuts: every armour's sister version, with its own silhouette (owner, Dec 22: beautiful, never sexualised, not all dresses).

Purpose: same metal, same cover and strength as the first cut; shape comes from shoulders, collar, belt, hem and one bold asymmetry.
Dependencies: plate.py, armour_cuts.py, armour_regalia.py, armour_hunt.py, armour_legend.py, armour_smith.py, armour_cast.py, armour_noble.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cast as C
import armour_cuts as Q
import armour_hunt as H
import armour_legend as L
import armour_noble as N
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
from armour_cuts import shade, stone
from armour_regalia import edged, rim_of
from armour_smith import FULL, border, heading, near, window
from plate import disc, groove, limb, noise, ribbon, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
rad = math.radians
STEEL, CRIMSON, MITHRAL, GOLD = (Q.SMITHS[k] for k in ("Steel", "CrimsonSteel", "Mithral", "Gold"))
DEER = H.PELTS["Deer"]


def at(t, r, z, deep=1.028):
    """The point at angle t (0 = front) and radius r round the head."""
    return (math.sin(rad(t)) * r, -math.cos(rad(t)) * r * deep, z)


def fan(c, foot, count, height=0.022):
    """Flutes opening like a fan from a point low on the middle line."""
    turn = np.arctan2(c.P[..., 0], np.maximum(c.P[..., 2] - foot, 0.02))
    return height * np.abs(np.sin(turn * count)) ** 0.7


def basque(tone, relief, layers=None, top=-0.36, point=0.34, name="Basque", rims="tb"):
    """A close waist that ends in a point before and behind."""
    return limb(name, [(-0.92, 1.02, 0.60), (-0.66, 1.005, 0.605), (top, 1.01, 0.62)], FULL, 5, us=G.TORSO_US, vs=4, tone=tone, rims=rims, thick=0.045, relief=relief, layers=layers,
                low=lambda th: -point * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 46, 0, 1) + 0.08 * window(th, 90, 20, 30) + 0.08 * window(th, -90, 20, 30))


def gorget(tone, relief=None, layers=None, high=0.98, flare=0.06):
    """A collar plate standing close round the throat."""
    return limb("Gorget", [(0.60, 0.98, 0.60), (0.78, 0.90, 0.66), (0.88, 0.80, 0.70), (high, 0.80 + flare, 0.72 + flare)], FULL, 3.4, us=17, vs=5, tone=tone, rims="tb", back=True, thick=0.04, low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=relief or (lambda c: border(c, 0.034, 0.02, 0.012, "bt")[0]), layers=layers)


# ===================================================================================== Steel: a tourney knight
def pleat(name, centre, half, top, foot, tone, out=0.0, **kw):
    """One tasset that widens downward, fluted like the cloth under it."""
    w = lambda k: 1.01 + out + 0.17 * k
    d = lambda k: 0.60 + out + 0.17 * k
    return limb(name, [(foot, w(1), d(1)), ((top + foot) / 2, w(0.45), d(0.45)), (top, w(0), d(0))], (centre - half, centre + half), 5, us=7, vs=4, tone=tone, rims="btlr", thick=0.045, back=True,
                sides=lambda v: half * 0.34 * v, low=lambda th: 0.13 * (near(th, centre) / half) ** 2,
                relief=lambda c: 0.026 * np.abs(np.sin((c.u - 0.5) * math.pi * 3)) * smooth(0.0, 0.10, c.e) + border(c, 0.036, 0.02, 0.013)[0], layers=lambda c, h: [(rim_of(c, 0.036), A.GILT)], **kw)


def steel_helm():
    """A close tourney helm: flutes run up into a low crest, a gilt torse holds a blue mantling that falls behind."""
    crest = lambda c: fan(c, 0.10, 7, 0.024) * smooth(0.96, 0.6, c.v)
    rows = [(0.08, 0.70, 0.72), (0.36, 0.71, 0.74), (0.60, 0.62, 0.68), (0.80, 0.36, 0.44), (0.90, 0.10, 0.16), (0.905, 0.004, 0.004)]
    parts = [limb("Skull", rows, FULL, 2.5, us=17, vs=8, tone=A.ST, rims="b", thick=0.045, relief=crest)]
    parts += G.face(A.ST, ((0.06, 0.010, 0.012), (0.28, 0.000, 0.026), (0.52, 0.055, 0.010)), lambda a, z, c: 0.020 * np.abs(np.sin(np.arctan2(a, z + 0.72) * 9)) * smooth(-0.08, -0.16, z), None, rows=[(-0.62, 0.62, 0.66), (-0.36, 0.69, 0.745), (-0.05, 0.715, 0.775), (0.20, 0.715, 0.745)], half=70, chin=0.20, bulge=0.09, rim=A.GILT, high=lambda th: 0.13 * np.clip(1 - near(th, 0) / 34, 0, 1))
    parts.append(roll("Torse", [at(t, 0.745, 0.235 + 0.10 * math.cos(rad(t)) * (abs(t) < 90)) for t in range(-180, 180, 24)] + [at(180, 0.745, 0.235)], 0.058, STEEL.cloth, us=31, sides=7, relief=lambda c: 0.018 * np.sin(c.v * 150 + c.u * 6.3), layers=lambda c, h: [(smooth(0.1, 0.5, np.sin(c.v * 75 + c.u * 6.3)), A.GILT)]))
    parts.append(limb("Mantling", [(-0.88, 0.90, 1.02), (-0.50, 0.82, 0.90), (-0.10, 0.74, 0.79), (0.22, 0.71, 0.74)], (76, 284), 2.6, us=25, vs=5, tone=STEEL.cloth, rims="blr", back=True, thick=0.04, low=lambda th: -0.20 * np.abs(np.sin(np.radians(np.asarray(th) - 76) * 2.6)), relief=G.folds(11, 0.05), layers=lambda c, h: [(rim_of(c, 0.036, "blr"), A.GILT)]))
    plume = [(-0.0, -0.10, 0.88), (0, 0.18, 1.18), (0, 0.62, 1.12), (0, 0.98, 0.66)]
    return parts + [roll("Plume", plume, lambda u: 0.145 * np.sin(np.pi * np.clip(0.14 + 0.86 * u, 0, 1)) ** 0.7, H.hair("#3A568F"), us=15, sides=8, thick=0, **H.tufts(H.hair("#A9BCE0"), 0.17, 0.05))]


def steel_torso():
    """One smooth breast whose flutes rise from the belt, and tassets that carry them on into the skirt."""
    parts = G.robe(STEEL)
    parts.append(G.shell(A.ST, lambda c: fan(c, -0.95, 9, 0.026) * smooth(0.02, 0.12, np.minimum(c.eb, c.et)) + border(c, 0.045, 0.026, 0.015, "bt")[0], lambda c, h: [(rim_of(c, 0.045, "bt"), A.GILT)], keel=0.08, low=lambda th: 0.10 * window(th, 90, 20, 40) + 0.10 * window(th, -90, 20, 40), high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 36, 0, 1)))
    parts.append(gorget(A.ST, layers=lambda c, h: [(rim_of(c, 0.034, "bt"), A.GILT)]))
    parts += [pleat(f"Low{t}", t, 27, -0.74, -1.62, A.ST, 0.02) for t in (-116, -68, 68, 116)] + [pleat(f"High{t}", t, 25, -0.62, -1.36, A.ST, 0.055) for t in (-140, -94, -50, 50, 94, 140)] + [pleat(f"Fore{t}", t, 15, -0.66, -1.22, A.ST, 0.030) for t in (-17, 17)]
    parts.append(basque(STEEL.leather, lambda c: groove(c.et - 0.06, 0.01, 0.008) + groove(c.eb - 0.06, 0.01, 0.008), lambda c, h: [(rim_of(c, 0.03, "bt"), A.GILT)], -0.46, 0.20))
    return parts + stone(STEEL, (0, -0.70, -0.66), (0, -1, 0), 0.095)


def steel_pauldron():
    """A small fluted cap and three narrow lames: shoulders that let the sword arm rise."""
    ribs = lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 14)) * smooth(0.95, 0.6, c.v)
    gilt = lambda c, h: [(rim_of(c, 0.034, "b"), A.GILT)]
    return [G.arm(STEEL.cloth), G.dome(A.ST, edged(ribs, sides="b"), gilt)] + G.lames(A.ST, ((-0.34, 0.700, 0.27), (-0.14, 0.715, 0.27), (0.04, 0.730, 0.28)), edged(ribs, sides="b"), gilt, half=80, low=lambda th: -0.07 * np.clip(1 - near(th, 90) / 40, 0, 1))


def steel_greave():
    """The first cut's greave without the fan beside the knee: it would poke through the gown."""
    return [p for p in STEEL.heavy["Greave"]() if p.name != "KneeFan"]


# ===================================================================================== Crimson: a duellist
def drop_row(prefix, z, r, long, turns, wide, tone=C.CR):
    """A row of poured drops, each lapping the next."""
    skin = CRIMSON.skin["relief"]
    return [limb(f"{prefix}{t}", [(z - long, r + 0.10, r + 0.09), (z - long * 0.4, r + 0.06, r + 0.05), (z, r - 0.02, r - 0.03)], (t - wide, t + wide), 3.4, us=5, vs=4, tone=tone, rims="blr", back=True, thick=0.05, sides=lambda v: wide * 0.30 * abs(2 * v - 0.9), low=lambda th, t=t: 0.20 * long * (near(th, t) / wide) ** 2 * 2, relief=skin) for t in turns]


def crimson_helm():
    """An open fencer's helm poured back from the brow, a blade of a crest, cheeks that sweep to the jaw."""
    pour = lambda c: C.runs(c, 5, 0.9, 0.030) * smooth(0.0, 0.10, c.eb)
    rows = [(0.16, 0.70, 0.72), (0.42, 0.705, 0.735), (0.64, 0.60, 0.65), (0.80, 0.33, 0.40), (0.86, 0.004, 0.004)]
    parts = [limb("Skull", rows, FULL, 2.5, us=17, vs=6, tone=C.CR, rims="b", back=True, thick=0.05, relief=pour, low=lambda th: -0.13 * np.clip(1 - near(th, 0) / 24, 0, 1) + 0.07 * np.exp(-((near(th, 0) - 38) / 15) ** 2))]
    parts.append(limb("Nape", [(-0.26, 0.76, 0.80), (-0.05, 0.735, 0.77), (0.22, 0.70, 0.725)], (62, 298), 2.6, us=15, vs=4, tone=C.CR, rims="blr", back=True, thick=0.045, relief=pour, low=lambda th: 0.10 * np.clip((near(th, 180) - 60) / 58, 0, 1)))
    for s in (-1, 1):
        parts.append(shard(f"Cheek{s}", (s * 0.735, -0.18, 0.24), (s * 0.40, -0.72, -0.50), 0.34, C.CR, (s, -0.55, 0), thick=0.06, belly=0.45, curl=0.05, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="btlr", back=True, relief=lambda c: C.runs(c, 1.5, 0.6, 0.02)))
        for i in range(2):  # drops thrown back from the temples
            parts.append(shard(f"Wing{s}{i}", (s * 0.70, -0.24 + 0.06 * i, 0.36 - 0.15 * i), (s * (0.74 + 0.05 * i), 0.98 - 0.12 * i, 0.60 - 0.34 * i), 0.27, C.CR, (s, 0, 0.2), thick=0.05, belly=0.25, curl=0.05, us=3, rims="btlr", back=True))
    return parts + [shard("Crest", (0, -0.62, 0.52), (0, 1.02, 1.00), 0.30, C.CR, (1, 0, 0), thick=0.06, belly=0.60, us=5, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), rims="btlr", back=True, relief=lambda c: C.runs(c, 1.5, 0.6, 0.02))] + stone(CRIMSON, (0, -0.80, 0.24), (0, -1, 0.1), 0.075)


def crimson_torso():
    """A short fitted coat closing on one side under a single poured breast, a high collar and a knotted sash."""
    coat = lambda c: Q.seams(c)
    parts = G.robe(CRIMSON, coat, collar=False)
    parts.append(G.shell(C.CR, lambda c: C.runs(c, 4, 0.9, 0.034) * smooth(0.03, 0.12, np.minimum(c.eb, c.et)) + 0.034 * smooth(0.012, -0.012, c.P[..., 0] - 0.34 + 0.42 * (0.70 - c.P[..., 2])) * (near(heading(c), 0) < 80) + border(c, 0.045, 0.026, 0.015, "bt")[0], None, keel=0.07, low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 50, 0, 1) + 0.10 * window(th, 90, 20, 40) + 0.10 * window(th, -90, 20, 40), high=lambda th: -0.22 * smooth(110, 140, near(th, 0))))
    for i, (x, z) in enumerate(((0.10, 0.34), (-0.04, 0.10), (-0.17, -0.14))):
        parts.append(disc(f"Clasp{i}", (x, -0.775 + 0.02 * i, z), (0, -1, 0), 0.050, [(1, -0.02), (0.8, 0.03), (0, 0.04)], CRIMSON.leather, 8))
    parts.append(limb("HighCollar", [(0.62, 1.00, 0.62), (0.80, 0.88, 0.70), (0.98, 0.83, 0.79), (1.20, 0.90, 0.92)], (30, 330), 2.9, us=17, vs=5, tone=CRIMSON.cloth, rims="tlr", back=True, thick=0.05, high=lambda th: -0.20 * np.clip((near(th, 180) - 90) / 60, 0, 1), relief=lambda c: 0.02 * (noise(c.x, c.y, 1.5, 3) - 0.5) + border(c, 0.04, 0.024, 0.014, "tlr")[0], layers=lambda c, h: [(rim_of(c, 0.04, "tlr"), C.CR)]))
    sash = shade(C.CR_COAT, 1.9)
    parts.append(basque(replace(sash, base="#6A1F28", light="#9A3A42", dark="#2E0C12"), lambda c: 0.03 * np.abs(np.sin(c.y * 24 + 1.2 * np.sin(c.u * 6))), None, -0.40, 0.10, "Sash", "tb"))
    for i, (x, z) in enumerate(((0.62, -1.62), (0.82, -1.44))):
        parts.append(ribbon(f"SashEnd{i}", [(0.60, -0.66, -0.62), (x, -0.76, -0.95), (x + 0.04, -0.78, z)], 0.20, replace(sash, base="#6A1F28", light="#9A3A42", dark="#2E0C12"), across=(1, 0.25, 0), us=6, vs=3, bow=0.03, thick=0.03, rims="btlr", back=True, relief=lambda c: 0.03 * np.cos(c.y / c.height * 4 * math.pi)))
    parts += [limb(f"Skirt{t}", [(-1.22, 1.10, 0.68), (-0.98, 1.05, 0.645), (-0.72, 1.01, 0.61)], (t - 30, t + 30), 5, us=7, vs=3, tone=C.CR, rims="blr", back=True, thick=0.045, sides=lambda v: 9 * v, low=lambda th, t=t: 0.16 * (near(th, t) / 30) ** 2, relief=CRIMSON.skin["relief"]) for t in (-98, -46, 46, 98)]
    return parts


def crimson_pauldron():
    """The sword arm: a half cape of overlapping drops down to the elbow."""
    rows = [("A", -0.18, 0.745, 0.60, (28, 90, 152), 36), ("B", 0.10, 0.745, 0.58, (0, 60, 120, 180), 36), ("C", 0.36, 0.725, 0.52, (28, 90, 152), 38)]
    parts = [G.arm(CRIMSON.cloth, Q.seams)]
    for row in rows:
        parts += drop_row(*row)
    return parts + [G.dome(C.CR, lambda c: C.runs(c, 5, 0.9, 0.030) + border(c, 0.036, 0.02, 0.012, "b")[0], rows=[(0.24, 0.735, 0.725), (0.48, 0.73, 0.72), (0.68, 0.60, 0.60), (0.82, 0.30, 0.30), (0.86, 0.004, 0.004)])]


def crimson_off_shoulder():
    """The other arm keeps to the coat, with one small cap."""
    return [G.arm(CRIMSON.cloth, Q.seams), G.dome(C.CR, lambda c: C.runs(c, 4, 0.9, 0.028) + border(c, 0.036, 0.02, 0.012, "b")[0], rows=[(0.34, 0.66, 0.65), (0.52, 0.655, 0.645), (0.70, 0.52, 0.52), (0.82, 0.24, 0.24), (0.845, 0.004, 0.004)])]


def tall_boot(tone, rim):
    """A riding boot turned over below the knee."""
    return [limb("Shaft", [(-0.60, 0.56, 0.575), (-0.1, 0.565, 0.58), (0.40, 0.575, 0.585)], FULL, 6, us=A.BOX, vs=3, tone=tone, rims="", relief=lambda c: groove(np.abs(c.P[..., 0]), 0.012, 0.010) * (near(heading(c), 180) < 40) + 0.03 * (noise(c.x, c.y, 1.3, 4) - 0.5)),
            limb("Turn", [(0.18, 0.64, 0.665), (0.38, 0.655, 0.68), (0.56, 0.615, 0.635)], FULL, 5.5, us=A.BOX, vs=3, tone=rim, rims="b", back=True, thick=0.04, low=lambda th: -0.12 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: groove(c.eb - 0.035, 0.012, 0.009)), A.joint(tone, G.KNEE)]


def duel_boot():
    """The riding boot under one long poured shin drop, its cuff edged in the metal."""
    pour = lambda c: C.runs(c, 2, 0.8, 0.026) + border(c, 0.034, 0.02, 0.012)[0]
    shin = limb("Shin", [(-0.52, 0.60, 0.63), (-0.10, 0.62, 0.66), (0.34, 0.68, 0.73), (0.66, 0.66, 0.72)], (-46, 46), 5, us=7, vs=6, tone=C.CR, rims="btlr", back=True, thick=0.05, sides=lambda v: 46 * (0.10 + 0.42 * (1 - min(v / 0.55, 1)) + 0.88 * max(0, (v - 0.50) / 0.50)), relief=pour)
    return tall_boot(CRIMSON.leather, CRIMSON.cloth) + [shin]


# ===================================================================================== Mithral: a glade-warden
def leaf_tier(prefix, turns, half, top, foot, out, tone=C.MI, wide=1.0):
    return [limb(f"{prefix}{t}", [(foot, 1.03 + out + 0.15, 0.62 + out + 0.17), ((top + foot) / 2, 1.02 + out + 0.07, 0.61 + out + 0.08), (top, 1.0 + out, 0.60 + out)], (t - half, t + half), 5, us=5, vs=5, tone=tone, rims="blr", back=True, thick=0.045,
                 sides=lambda v: half * (0.95 * (1 - min(v / 0.55, 1)) ** 1.7 + 0.28 * max(0, (v - 0.55) / 0.45)), relief=lambda c: C.vein(c)) for t in turns]


def mithral_helm():
    """Leaves laid back from the brow like hair in the wind; the face is free."""
    rows = [(0.20, 0.69, 0.71), (0.44, 0.69, 0.715), (0.65, 0.58, 0.61), (0.80, 0.33, 0.36), (0.85, 0.004, 0.004)]
    parts = [limb("Skull", rows, FULL, 2.5, us=15, vs=6, tone=C.MI_DEEP, rims="b", thick=0.045, relief=lambda c: C.vein(c))]
    for s in (-1, 1):
        for i, (t, z, tip, w) in enumerate(((22, 0.23, (0.42, 0.70, 0.98), 0.34), (48, 0.21, (0.74, 0.86, 0.66), 0.36), (66, 0.10, (0.88, 0.88, 0.22), 0.36), (74, -0.12, (0.82, 0.78, -0.30), 0.34))):
            root = np.array(at(s * t, 0.70, z))
            parts.append(shard(f"Leaf{s}{i}", tuple(root), (s * tip[0], tip[1], tip[2]), w, C.MI, (s, -0.05, 0.35), thick=0.055, belly=0.42, curl=0.02, us=5, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), rims="btlr", back=True, relief=lambda c: C.vein(c)))
        parts.append(shard(f"Cheek{s}", (s * 0.70, -0.24, 0.20), (s * 0.56, -0.62, -0.42), 0.26, C.MI, (s, -0.4, 0), thick=0.05, belly=0.5, us=5, vs=(0, 0.3, 0.6, 1), rims="btlr", back=True, relief=lambda c: C.vein(c)))
    parts.append(shard("BrowLeaf", (0, -0.775, 0.08), (0, -0.52, 0.92), 0.36, C.MI, (0, -1, 0.3), thick=0.06, belly=0.40, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="btlr", back=True, relief=lambda c: C.vein(c)))
    parts.append(limb("NapeLeaves", [(-0.62, 0.80, 0.88), (-0.25, 0.735, 0.77), (0.24, 0.69, 0.71)], (78, 282), 2.6, us=21, vs=4, tone=C.MI_DEEP, rims="blr", back=True, thick=0.045, low=lambda th: -0.20 * np.abs(np.cos(np.radians(np.asarray(th) - 180) * 3.5)), relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 6))))
    return parts + [G.ring("Vine", C.MI_WIRE, 0.215, 0.030, 0.715, relief=lambda c: 0.014 * np.sin(c.u * 90 + c.v * 5))] + stone(MITHRAL, (0, -0.815, 0.24), (0, -1, 0.1), 0.070)


def mithral_torso():
    """A breast of two great leaves closing over each other, and a skirt of leaves that grow finer toward the hem."""
    parts = G.robe(MITHRAL, G.folds(16, 0.035))
    ribs = lambda c: 0.030 * np.abs(np.sin(np.arctan2(c.P[..., 0], c.P[..., 2] + 1.1) * 8)) ** 0.8 + groove(np.abs(c.P[..., 0] - 0.10 * np.sin(c.P[..., 2] * 3)), 0.014, 0.018)
    parts.append(G.shell(C.MI, lambda c: ribs(c) * smooth(0.02, 0.1, np.minimum(c.eb, c.et)) + border(c, 0.036, 0.022, 0.014, "bt")[0], lambda c, h: [(rim_of(c, 0.036, "bt"), C.MI_WIRE)], keel=0.06, low=lambda th: -0.20 * np.clip(1 - near(th, 0) / 46, 0, 1) + 0.12 * window(th, 90, 16, 40) + 0.12 * window(th, -90, 16, 40), high=lambda th: -0.20 * np.clip(1 - near(th, 0) / 30, 0, 1)))
    for t, half, top, foot, out in ((-58, 36, 0.76, -0.42, 0.030), (58, 36, 0.76, -0.42, 0.030), (0, 34, 0.66, -0.62, 0.065)):  # three great leaves laid over the breast
        parts.append(limb(f"Breast{t}", [(foot, 1.0 + out, 0.62 + out), (0.10, 1.03 + out, 0.665 + out), (0.42, 1.03 + out, 0.67 + out), (top, 0.985 + out, 0.59 + out)], (t - half, t + half), 5, us=7, vs=7, tone=C.MI, rims="btlr", thick=0.045,
                          sides=lambda v, h=half: h * (0.92 * (1 - min(v / 0.5, 1)) ** 1.6 + 0.60 * max(0, (v - 0.6) / 0.4) ** 1.4), relief=lambda c: C.vein(c, 0.17, 0.016)))
    parts += leaf_tier("Fine", (-150, -122, -94, -66, 66, 94, 122, 150), 17, -0.86, -2.02, 0.02, C.MI_DEEP)
    parts += leaf_tier("Mid", (-136, -106, -78, -50, 50, 78, 106, 136), 19, -0.72, -1.70, 0.055)
    parts += leaf_tier("Great", (-148, -114, -80, -48, -16, 16, 48, 80, 114, 148, 180), 22, -0.52, -1.30, 0.085)
    parts.append(basque(MITHRAL.leather, lambda c: 0.016 * np.sin(c.u * 150 + c.y * 24), lambda c, h: [(rim_of(c, 0.03, "bt"), C.MI_WIRE)], -0.44, 0.12, "Girdle"))
    return parts + stone(MITHRAL, (0, -0.70, -0.62), (0, -1, 0), 0.085)


def mithral_pauldron():
    """Three leaves folded over the shoulder, the longest outside."""
    parts = [G.arm(MITHRAL.cloth, G.folds(14, 0.035)), G.dome(C.MI_DEEP, lambda c: C.vein(c), rows=[(0.34, 0.66, 0.65), (0.52, 0.655, 0.645), (0.70, 0.52, 0.52), (0.82, 0.24, 0.24), (0.845, 0.004, 0.004)])]
    for i, (t, foot, r) in enumerate(((38, -0.26, 0.70), (142, -0.26, 0.70), (90, -0.50, 0.735))):
        parts.append(limb(f"Leaf{i}", [(foot, r + 0.04, r + 0.03), (foot + 0.45, r + 0.02, r + 0.01), (0.50, r - 0.02, r - 0.02), (0.72, 0.52, 0.52), (0.86, 0.12, 0.12)], (t - 46, t + 46), 3.2, us=7, vs=7, tone=C.MI if i == 2 else C.MI_DEEP, rims="blr", back=True, thick=0.05, sides=lambda v: 44 * (1 - min(v / 0.42, 1)) ** 1.5, relief=lambda c: C.vein(c)))
    return parts


# ===================================================================================== Gold: a temple champion
RAYED = lambda c, h: [(np.maximum(smooth(0.10, 0.45, np.sin((c.u - 0.5) * c.turns)), rim_of(c, 0.036)), N.GO)]


def rayed(turns):
    def relief(c):
        c.turns = turns
        return 0.018 * smooth(0.10, 0.45, np.sin((c.u - 0.5) * turns)) + border(c, 0.036, 0.022, 0.014)[0]
    return dict(relief=relief, layers=RAYED)


def gold_helm():
    """A calm gilt mask under an ivory veil, rays standing in a half ring behind the head."""
    parts = [G.hood_cap(N.IVORY), G.veil(N.IVORY, N.GO, -0.86, 60, 0.92, 13)]
    parts += G.face(N.GO, ((0.09, -0.030, 0.012), (0.28, -0.040, 0.026), (0.48, -0.020, 0.010)), None, None, nose=0.032, lip=0.010)
    parts += [G.ring("Fillet", N.UNDER, 0.215, 0.060, 0.715, **rayed(150))]
    for i in range(-5, 6):  # the rising sun
        t = i * 15.5
        root = (math.sin(rad(t)) * 0.52, 0.14, 0.36 + math.cos(rad(t)) * 0.40)
        long = 1.18 if i % 2 == 0 else 0.98
        parts.append(shard(f"Ray{i}", root, (math.sin(rad(t)) * long, 0.22, 0.36 + math.cos(rad(t)) * long), 0.17, N.GO, (0, -1, 0), thick=0.05, belly=0.12, us=3, vs=(0, 0.3, 0.7, 1), rims="btlr", back=True))
    parts.append(roll("Horizon", [(math.sin(rad(t)) * 0.70, 0.13, 0.36 + math.cos(rad(t)) * 0.70) for t in range(-96, 97, 16)], 0.036, N.GO, us=21, sides=6))
    return parts + stone(GOLD, (0, -0.80, 0.25), (0, -1, 0.05), 0.085)


def gold_torso():
    """A broad collar of rays over black breast and pleated ivory; the belt sits high, the panels fall long."""
    parts = G.robe(GOLD, G.folds(20, 0.045))
    parts.append(G.shell(N.UNDER, lambda c: 0.018 * smooth(0.10, 0.45, np.sin(np.arctan2(c.P[..., 0], c.P[..., 2] + 0.75) * 22)) + border(c, 0.045, 0.026, 0.015, "bt")[0], lambda c, h: [(np.maximum(smooth(0.10, 0.45, np.sin(np.arctan2(c.P[..., 0], c.P[..., 2] + 0.75) * 22)), rim_of(c, 0.045, "bt")), N.GO)], [(-0.40, 0.99, 0.605), (-0.10, 1.01, 0.63), (0.30, 1.02, 0.65), (0.70, 1.0, 0.60), (0.83, 0.80, 0.50)]))
    for i, (foot, top, w, tone, n) in enumerate(((0.16, 0.66, 1.09, N.UNDER, 110), (0.36, 0.78, 1.075, N.GO, 0), (0.54, 0.88, 1.06, N.UNDER, 90))):  # three rings of the collar
        skin = rayed(n) if n else dict(relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 30)) + border(c, 0.03, 0.02, 0.012)[0])
        parts.append(limb(f"Collar{i}", [(foot, w, w * 0.70), ((foot + top) / 2, w * 0.985, w * 0.68), (top, w * (0.95 - 0.07 * i), w * (0.62 - 0.03 * i))], FULL, 3.8, us=25, vs=3, tone=tone, rims="b", back=True, thick=0.045, low=lambda th: -0.10 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 60, 0, 1), **skin))
    parts.append(basque(N.UNDER, **{k: v for k, v in rayed(170).items()}, top=-0.34, point=0.16, name="Girdle"))
    for t in (-94, 94):
        parts.append(limb(f"Hip{t}", [(-1.40, 1.13, 0.72), (-1.05, 1.07, 0.665), (-0.70, 1.02, 0.62)], (t - 34, t + 34), 5, us=9, vs=4, tone=N.UNDER, rims="btlr", back=True, thick=0.045, sides=lambda v: 8 * v, low=lambda th, t=t: 0.16 * (near(th, t) / 34) ** 2, **rayed(26)))
    return parts + stone(GOLD, (0, -0.71, -0.60), (0, -1, 0), 0.11, 1.2)


def gold_pauldron():
    """The collar's rays run on over the arm; pleated ivory falls to the elbow under them."""
    return [G.arm(GOLD.cloth, G.folds(16, 0.04)), G.fall(N.IVORY, N.GO, -0.52, 0.79, 15), G.dome(N.UNDER, lambda c: rayed(90)["relief"](c), RAYED, rows=[(0.10, 0.735, 0.72), (0.42, 0.72, 0.71), (0.66, 0.59, 0.59), (0.81, 0.29, 0.29), (0.85, 0.004, 0.004)], low=lambda th: -0.12 * np.clip(1 - near(th, 90) / 60, 0, 1))]


# ===================================================================================== Deer: a huntress in the brush
def deer_helm():
    """A soft hat pinned up on one side, a long tail feather laid back along it."""
    p = DEER
    up = lambda th: 0.30 * np.exp(-(near(th, 78) / 44) ** 2) - 0.10 * np.exp(-(near(th, -20) / 60) ** 2)
    parts = [H.crown(p, p.coat, H.HAT, lambda c: 0.05 * (noise(c.x, c.y, 1.1, 5) - 0.5) - 0.06 * smooth(0.22, 0.0, np.abs(c.P[..., 0] + 0.10)) * smooth(0.62, 0.8, c.P[..., 2])), H.brim(p, p.coat, 1.12, 0.05, wave=0.05, up=up), H.hatband(p, p.lining)]
    plume = lambda c: 0.012 * np.abs(np.sin(c.y * 46 + np.abs(c.u - 0.5) * 30)) + ridge(np.abs(c.u - 0.5) * c.width, 0.012, 0.016)
    for i, (tip, w, tone) in enumerate((((0.92, 1.30, 0.62), 0.24, H.hair("#8A6A48")), ((0.80, 1.02, 0.86), 0.18, H.hair("#D8C8A4")))):
        parts.append(shard(f"Feather{i}", (0.70, -0.14, 0.34), tip, w, tone, (0.8, 0, 0.6), thick=0.02, belly=0.55, curl=-0.10, us=5, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), rims="btlr", back=True, relief=plume, layers=lambda c, h: [(smooth(0.80, 0.88, c.v), H.hair("#3A2A1E"))]))
    return parts + [disc("Pin", (0.74, -0.18, 0.33), (1, -0.3, 0.1), 0.075, [(1, -0.02), (0.8, 0.03), (0, 0.04)], p.fit, 9)]


def deer_torso():
    """A wrapped suede coat, closed across the body and tied at the hip, under a green scarf."""
    p = DEER
    edge = lambda c: c.P[..., 0] - 0.46 + 0.62 * (0.72 - c.P[..., 2])  # the wrap runs from one shoulder to the other hip
    wrap = lambda c: Q.seams(c) * 0.6 + (near(heading(c), 0) < 78) * (0.045 * smooth(0.012, -0.012, edge(c)) + ridge(np.abs(edge(c) + 0.05), 0.030, 0.016))
    rows = [(-1.30, 1.03, 0.60), (-1.05, 1.0, 0.565), (-0.45, 1.01, 0.57), (0.0, 1.02, 0.585), (0.35, 1.02, 0.59), (0.62, 1.01, 0.575), (0.80, 0.985, 0.535), (0.845, 0.82, 0.43), (0.85, 0.45, 0.25)]
    parts = [limb("Wrap", rows, FULL, 7, us=G.TORSO_US, vs=8, tone=p.coat, relief=wrap, rims="", layers=lambda c, h: [((near(heading(c), 0) < 78) * smooth(0.052, 0.040, np.abs(edge(c) + 0.05)), p.trim)]), H.scarf(p)]
    parts.append(basque(p.trim, lambda c: 0.020 * np.abs(np.sin(c.y * 20)) + groove(c.et - 0.05, 0.01, 0.008), None, -0.42, 0.06, "Sash"))
    parts.append(limb("Knot", [(-0.10, 0.06, 0.05), (0.0, 0.135, 0.09), (0.10, 0.06, 0.05)], FULL, 2.4, at=(-0.62, -0.68), us=9, vs=3, tone=p.trim, rims=""))
    parts[-1].moves.append(lambda q: q + np.array([0, 0, -0.64]))
    parts += [ribbon(f"Tie{i}", [(-0.62, -0.68, -0.66), (x, -0.76, -0.95), (x - 0.03, -0.77, z)], 0.12, p.trim, across=(1, 0.2, 0), us=5, vs=2, thick=0.03, rims="btlr", back=True) for i, (x, z) in enumerate(((-0.58, -1.42), (-0.76, -1.30)))]
    return parts + [H.tusk("Toggle", [(0.16, -0.70, 0.46), (0.36, -0.72, 0.50), (0.54, -0.68, 0.56)], 0.045)]


def spots(c, h):
    d = np.min([np.hypot(((c.x + o) % 0.34) - 0.17, ((c.y + o * 0.7) % 0.30) - 0.15) for o in (0.0, 0.17)], axis=0)
    return [(smooth(0.052, 0.036, d), DEER.tip)]


def deer_shoulder(left=False):
    """The spotted hide hangs from one shoulder down past the elbow; the bow arm stays clear."""
    p = DEER
    if not left:
        return [H.arm(p), H.cap(p, p.coat)]
    hide = limb("Hide", [(-0.62, 0.90, 0.88), (-0.30, 0.83, 0.81), (0.10, 0.755, 0.74), (0.46, 0.725, 0.71), (0.68, 0.59, 0.59), (0.82, 0.29, 0.29), (0.86, 0.004, 0.004)], FULL, 3.2, us=21, vs=8, tone=p.fur, rims="b", back=True, thick=0.05, low=lambda th: 0.95 * window(th, -90, 44, 34) - 0.16 * np.clip(1 - near(th, 118) / 60, 0, 1) + 0.03 * np.sin(np.radians(np.asarray(th)) * 9),
                relief=lambda c: 0.030 * np.sin(c.u * math.pi * 14 + 0.8 * np.sin(c.y * 3)) * smooth(0.8, 0.2, c.v) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), layers=spots)
    return [H.arm(p), hide]


# ===================================================================================== the Drowning Light: a sea queen
def fin(name, centre, half, top, foot, out, tone, ribs=5, bend=0.0):
    """One long fin of the skirt: ribbed from the belt, its edge set with pearl."""
    rays = lambda c: 0.034 * np.abs(np.cos((c.u - 0.5) * math.pi * ribs)) ** 0.8 * smooth(0.0, 0.06, c.eb)
    return limb(name, [(foot, 1.05 + out + 0.26, 0.64 + out + 0.28), (foot * 0.6 + top * 0.4, 1.04 + out + 0.12, 0.63 + out + 0.13), (top, 1.0 + out, 0.60 + out)], (centre - half, centre + half), 4.6, us=2 * ribs + 1, vs=6, tone=tone, rims="blr", back=True, thick=0.045,
                sides=lambda v: half * 0.52 * v ** 0.8, low=lambda th: -0.07 * np.abs(np.sin((np.asarray(th) - centre + half) / (2 * half) * ribs * math.pi)) + 0.22 * (near(th, centre) / half) ** 2 + bend, relief=rays,
                layers=lambda c, h: [(0.55 * smooth(0.7, 0.0, c.v), L.SEA_DEEP if tone is L.SEA_SHELL else L.SEA_SHELL), (smooth(0.040, 0.030, c.eb), L.SEA_PEARL)])


def sea_torso():
    """Scale close to the body, a great fin standing behind the neck, and a skirt that opens like fins."""
    parts = G.robe(L.TIDE, G.folds(14, 0.04), L.SEA_DEEP, collar=False)
    parts.append(G.shell(L.SEA_SHELL, lambda c: L.scaled(c) + border(c, 0.05, 0.03, 0.016, "bt")[0], lambda c, h: L.FISH(c, h) + [(rim_of(c, 0.05, "bt"), L.SEA_PEARL)], [(-0.62, 0.99, 0.60), (-0.24, 1.01, 0.62), (0.10, 1.03, 0.655), (0.42, 1.03, 0.66), (0.70, 1.0, 0.61), (0.83, 0.80, 0.50)]))
    ribs = lambda c: 0.034 * np.abs(np.cos((c.u - 0.5) * math.pi * 13)) ** 0.8
    parts.append(limb("NeckFin", [(0.60, 1.03, 0.68), (0.84, 0.98, 0.80), (1.10, 1.10, 1.00), (1.42, 1.34, 1.22)], (64, 296), 2.6, us=27, vs=5, tone=L.SEA_SHELL, rims="tlr", back=True, thick=0.045, high=lambda th: 0.13 * np.abs(np.cos((np.asarray(th) - 180) / 232 * 13 * math.pi)) - 0.55 * np.clip((near(th, 180) - 60) / 56, 0, 1) ** 1.4, relief=ribs, layers=lambda c, h: [(0.6 * smooth(0.3, 1.0, c.v), L.SEA_PEARL), (smooth(0.040, 0.030, c.et), L.SEA_PEARL)]))
    for i, (z, sag) in enumerate(((0.62, 0.10), (0.54, 0.26))):
        parts.append(roll(f"Pearls{i}", [(-0.64, -0.64, z), (-0.34, -0.74, z - sag * 0.7), (0, -0.765, z - sag), (0.34, -0.74, z - sag * 0.7), (0.64, -0.64, z)], lambda u: 0.028 + 0.020 * np.abs(np.sin(u * math.pi * 14)), L.SEA_PEARL, us=29, sides=6))
    parts += [fin(f"Low{t}", t, 34, -0.80, -2.02, 0.03, L.SEA_SHELL) for t in (-128, -76, 76, 128)]
    parts += [fin(f"High{t}", t, 32, -0.66, -1.52, 0.075, L.SEA_PEARL) for t in (-154, -102, -50, 50, 102, 154)]
    parts.append(basque(L.SEA_PEARL, lambda c: 0.022 * np.abs(np.sin(c.x * 20)), None, -0.48, 0.20, "Girdle"))
    return parts + [L.scallop("BeltShell", [(-0.98, 0.99, 0.72), (-0.76, 0.99, 0.74), (-0.52, 0.98, 0.68)], 0, 17, n=5, ribs=7)] + stone(L.TIDE, (0, -0.78, 0.36), (0, -1, 0.1), 0.11, 1.3)


def sea_pauldron():
    """A cap of scale and one long fin swept back off the shoulder."""
    rays = lambda c: 0.030 * np.abs(np.cos((c.u - 0.5) * math.pi * 9)) ** 0.8
    sweep = limb("SleeveFin", [(-0.58, 0.96, 0.94), (-0.20, 0.82, 0.80), (0.16, 0.72, 0.71), (0.40, 0.68, 0.67)], (28, 196), 3.2, us=19, vs=5, tone=L.SEA_SHELL, rims="blr", back=True, thick=0.045, low=lambda th: 0.42 * np.clip((126 - np.asarray(th)) / 98, 0, 1) - 0.07 * np.abs(np.sin((np.asarray(th) - 28) / 168 * 9 * math.pi)), relief=rays,
                 layers=lambda c, h: [(0.6 * smooth(0.7, 0.0, c.v), L.SEA_PEARL), (smooth(0.040, 0.030, c.eb), L.SEA_PEARL)])
    return [G.arm(L.SEA_DEEP, G.folds(12, 0.04)), sweep, G.dome(L.SEA_SHELL, edged(L.scaled, sides="b"), lambda c, h: L.FISH(c, h) + [(rim_of(c, sides="b"), L.SEA_PEARL)])] + stone(L.TIDE, (0.56, 0, 0.72), (0.7, 0, 1), 0.075)


# ===================================================================================== the sets
def shared(metal, *pieces):
    """Pieces the sister set wears unchanged from the first cut: the same meshes, no extra memory."""
    return {piece: metal[piece] for piece in pieces if piece in metal}


LIMBS = ("Bracer", "BracerL", "Glove", "GloveL", "Cuisse", "Greave", "Boot")
BUILDERS = {
    "SteelSister": {**shared(Q.SMITHS["Steel"].heavy, *LIMBS), "Greave": steel_greave, "Helm": steel_helm, "Torso": steel_torso, "Pauldron": steel_pauldron},
    "CrimsonSister": {**shared(Q.BUILDERS["CrimsonSteelMed"], *LIMBS), "Helm": crimson_helm, "Torso": crimson_torso, "Pauldron": crimson_pauldron, "PauldronL": crimson_off_shoulder, "Cuisse": lambda: G.thigh(CRIMSON.cloth, Q.seams), "Greave": duel_boot},
    "MithralSister": {**shared(Q.SMITHS["Mithral"].heavy, *LIMBS), "Helm": mithral_helm, "Torso": mithral_torso, "Pauldron": mithral_pauldron},
    "GoldSister": {**shared(Q.SMITHS["Gold"].heavy, *LIMBS), "Helm": gold_helm, "Torso": gold_torso, "Pauldron": gold_pauldron},
    "DeerSister": {**shared(H.BUILDERS["Deer"], *LIMBS), "Helm": deer_helm, "Torso": deer_torso, "Pauldron": deer_shoulder, "PauldronL": lambda: deer_shoulder(True)},
    "TideSister": {**shared(L.BUILDERS["Tide"], *LIMBS), "Helm": L.sea_helm, "Torso": sea_torso, "Pauldron": sea_pauldron},
}
DRAPES = {"SteelSister": [("GownSkirt", "#3C528A")], "CrimsonSister": [("CoatTails", "#6E2630")], "MithralSister": [("SweptSkirt", "#A8BCA0")],
          "GoldSister": [("GownSkirt", "#EADFC4"), ("FoldedTabard", "#D2A24A")], "DeerSister": [("SplitSkirtLong", "#9A6A40")], "TideSister": [("FinTrain", "#2A7C82")]}
HINGES = {"SteelSisterHelm": A.hinge(0.14), "GoldSisterHelm": A.hinge(0.14), "TideSisterHelm": A.hinge(0.14)}
_T = S.tables(BUILDERS)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
