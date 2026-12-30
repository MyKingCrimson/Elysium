"""Armour of the realms: the eleven older lore sets, rebuilt in the plate kit's finish.

Purpose: each set shows its city or order at a glance (names, stats and descriptions stay in tools/make_armour_items.py).
Dependencies: plate.py, armour_regalia.py, armour_legend.py, armour_cuts.py, armour_hunt.py, armour_smith.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as Q
import armour_hunt as H
import armour_irons as I
import armour_legend as L
import armour_noble as N
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_cuts import hemmed, plate, shade, stone
from armour_hunt import cloth, hair, leather
from armour_legend import metal, rad, round_head
from armour_regalia import edged, horn, look, runes, shingle
from armour_smith import FULL, GEM, GEM_DIM, border, heading, near
from plate import Tone, disc, groove, limb, noise, panel, ribbon, ridge, rivets, roll, shard, smooth, whorl

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
GOLDEN = metal("#C09A4A", N.GO)


def trim(tone, sides="btlr", wide=0.036):
    """Layers that paint a plate's raised border."""
    return lambda c, h: [(G.rim_of(c, wide, sides=sides), tone)]


def ringed(name, tone, radius, inner, at, segs=33, relief=None, layers=None):
    """A flat ring standing upright, with a front and a back."""
    out = []
    for f in (-1, 1):
        def base(u, v, f=f):
            a, r = 2 * math.pi * u, radius + (inner - radius) * v
            return np.stack([at[0] + f * np.sin(a) * r, at[1] + 0.022 * f + f * 0.018 * np.sin(math.pi * v), at[2] + np.cos(a) * r], -1)
        out.append(K.surface(f"{name}{f}", base, np.linspace(0, 1, segs), 3, tone, closed=True, rims="bt", thick=0.035, relief=relief, layers=layers))
    return out


# ===================================================================================== Wall Paladin (Lumengard)
WP_STEEL, WP_GOLD, WP_CREAM = metal("#5C6066", A.ST, light="#D6DADC", dark="#1C1E24"), GOLDEN, cloth("#C8BC9C")
IVORY = Tone("#C9B78F", "#E8DCBC", "#6A5432", rough=0.6, metal=0.0, streak=0.10, mottle=0.16, shine=0.05, edge=0.5)
PALADIN = look(WP_STEEL, WP_STEEL, WP_GOLD, WP_CREAM, leather("#4A3626"), "shield", edged(), 12, layers=trim(WP_GOLD))


def scroll(name, a, b, r=0.075):
    """A scroll case of old ivory in two brass caps, a brass band round its middle."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    parts = [roll(name, [a, b], r, IVORY, us=2, sides=8)]
    for i, (k, q, wide) in enumerate(((-0.02, 0.14, 1.28), (0.86, 1.02, 1.28), (0.46, 0.54, 1.16))):
        parts.append(roll(f"{name}Cap{i}", [a + k * d, a + q * d], r * wide, WP_GOLD, us=2, sides=8))
    return parts


def paladin_helm():
    """A templar's helm with a cross for its sight, and the ring of the Wall behind it."""
    bars = lambda a, z: smooth(0.012, 0.0, np.maximum(a - 0.050, np.abs(z + 0.10) - 0.30)) + smooth(0.012, 0.0, np.maximum(np.abs(z - 0.03 - 0.10 * a) - 0.022, 0)) * (a > 0.05)
    holes = lambda a, z: smooth(0.010, 0.002, Q.dots(a, z, [(x, h, 0.013) for x in (0.20, 0.30, 0.40) for h in (-0.27, -0.37, -0.47)]))
    parts = G.skull(WP_STEEL, lambda c: 0.030 * smooth(0.04, 0.0, np.abs(c.P[..., 0])), [(0.06, 0.70, 0.73), (0.42, 0.71, 0.74), (0.68, 0.58, 0.61), (0.82, 0.32, 0.34), (0.86, 0.004, 0.004)])
    parts += G.face(WP_STEEL, ((0.08, -0.045, 0.016), (0.28, -0.045, 0.018), (0.50, -0.045, 0.016)), lambda a, z, c: 0.035 * np.clip(bars(a, z), 0, 1), holes, rim=WP_GOLD, nose=0.0, lit=GEM)
    parts += [ribbon("CrossDown", [(0, -0.835, 0.17), (0, -0.865, -0.10), (0, -0.80, -0.50)], 0.085, WP_GOLD, across=(1, 0, 0), us=5, vs=3, bow=0.02, thick=0.03, rims="btlr", flip=True)]
    A.visor(parts[-1])
    ticks = lambda c: smooth(0.030, 0.020, np.abs(((c.u * 16) % 1 - 0.5) / 16 * 2 * math.pi * 0.8)) * smooth(0.045, 0.055, np.minimum(c.eb, c.et))
    return parts + ringed("Halo", WP_GOLD, 0.92, 0.70, (0, 0.70, 0.34), relief=lambda c: border(c, 0.035, 0.02, 0.012, "bt")[0] - 0.012 * ticks(c), layers=lambda c, h: [(ticks(c), A.BLACK)]) + [G.ring("Band", WP_GOLD, 0.185, 0.05)] + stone(PALADIN, (0, -0.81, 0.20), (0, -1, 0), 0.08)


def lappet(tone, rim):
    """A short pointed flap hung from the belt over the head of the cloth tabard, which starts lower down."""
    return panel("Lappet", (0, -0.70, 0), [(-1.26, 0.04, -0.16), (-1.08, 0.46, -0.13), (-0.80, 0.46, -0.09), (-0.60, 0.44, 0.02)], replace(tone, streak=0, mottle=0.05), us=5, bow=0.02, back=True, thick=0.03,
                 relief=lambda c: border(c, 0.034, 0.018, 0.012)[0] + 0.022 * (0.5 + 0.5 * np.cos(2 * math.pi * 3 * c.u)) * smooth(0.05, 0.09, c.e), layers=lambda c, h: [(G.rim_of(c, 0.034), rim)])


def paladin_torso():
    rays = lambda c: 0.022 * np.abs(np.sin(np.arctan2(c.P[..., 0], c.P[..., 2] - 0.18) * 9)) * smooth(0.30, 0.42, np.hypot(c.P[..., 0], c.P[..., 2] - 0.18)) * (np.abs(c.P[..., 1]) > 0.4)
    parts = G.robe(PALADIN) + [G.shell(WP_STEEL, lambda c: rays(c) + border(c, 0.045, 0.028, 0.014, "bt")[0], trim(WP_GOLD, "bt", 0.045), keel=0.08)]
    parts += ringed("Seal", WP_GOLD, 0.34, 0.24, (0, -0.79, 0.18), 25, lambda c: border(c, 0.028, 0.016, 0.010, "bt")[0])[:1] + [disc("SealFloor", (0, -0.775, 0.18), (0, -1, 0), 0.26, [(1, 0.0), (0, 0.02)], WP_CREAM, 16)] + stone(PALADIN, (0, -0.80, 0.18), (0, -1, 0), 0.135, 1.3)
    parts += [q for s in (-1, 1) for q in scroll(f"Scroll{s}", (s * 0.66, -0.74, -0.30), (s * 0.66, -0.76, 0.46), 0.070)]
    parts += [plate(PALADIN, f"Fauld{t}", [(-1.12, 1.06, 0.70), (-0.84, 1.05, 0.69), (-0.56, 1.02, 0.63)], t, 23, n=5, belly=0.03) for t in (-84, 84)]
    parts.append(ribbon("Prayer", [(-0.34, -0.80, -0.34), (-0.35, -0.80, -0.66), (-0.33, -0.76, -0.94)], 0.11, WP_CREAM, across=(1, 0, 0), us=4, vs=2, thick=0.02, rims="btlr", back=True, flip=True, relief=lambda c: 0.0 * c.x))
    parts.append(disc("Wax", (-0.34, -0.83, -0.32), (0, -1, 0), 0.075, [(1, 0), (0.9, 0.035), (0.5, 0.025), (0, 0.03)], Tone("#8C2A22", "#C86050", "#3A100C", rough=0.4, metal=0.0, streak=0, mottle=0.05, edge=0.3), 9))
    return parts + [lappet(WP_CREAM, WP_GOLD)] + G.belt(PALADIN.leather, WP_GOLD)


def paladin_pauldron():
    return [G.arm(WP_CREAM), G.dome(WP_STEEL, edged(sides="b"), trim(WP_GOLD, "b"))] + G.lames(WP_STEEL, ((-0.26, 0.735, 0.32), (-0.03, 0.745, 0.32)), edged(), trim(WP_GOLD)) + scroll("Scroll", (0.70, -0.24, 0.56), (0.70, 0.24, 0.56), 0.062)


def paladin_bracer():
    return G.low_sleeve(WP_CREAM) + [G.vambrace(WP_STEEL, edged(), trim(WP_GOLD))] + scroll("Scroll", (0.68, 0, -0.30), (0.68, 0, 0.18), 0.055)


def battlement(c):
    """Studs above (+) or below (-) the city's battlements, which run round the shin."""
    return c.P[..., 2] + 0.16 - 0.13 * (np.abs(((c.u * 14) % 1) - 0.5) < 0.27)


def paladin_greave():
    wall = lambda c: 0.030 * smooth(0.010, -0.010, battlement(c)) + edged(sides="bt")(c)
    gold = lambda c, h: [(np.maximum(smooth(0.020, 0.012, np.abs(battlement(c))), G.rim_of(c, 0.036, sides="bt")), WP_GOLD)]
    return G.greave(WP_STEEL, wall, gold, WP_CREAM)


# ===================================================================================== Inquisitor
IQ_BLACK, IQ_IRON, IQ_RED = leather("#232022"), metal("#57555A", I.IR, rough=0.4), cloth("#7A1F2A")
INQUISITOR = look(IQ_IRON, IQ_IRON, IQ_IRON, cloth("#2C282C"), leather("#17151A"), "shield", edged(), 8)
IQ_COAT = H.Pelt(IQ_BLACK, leather("#19171A"), IQ_RED, hair("#333333"), hair("#666666"), IQ_IRON, ())


def seal_of(name, at, out, r=0.17):
    """The iron seal: an eye in a nailed ring."""
    eye = lambda c: _eye(c, r)
    return disc(name, at, out, r, [(1, -0.03), (0.96, 0.04), (0.76, 0.045), (0.70, 0.015), (0, 0.02)], IQ_IRON, 12, relief=lambda c: 0.024 * eye(c), layers=lambda c, h: [((eye(c) < 0.3) * smooth(0.28, 0.32, c.v) * 0.8, A.BLACK)])


def _eye(c, r):
    a, k = 2 * math.pi * c.u, r * (1 - c.v)
    x, y = np.sin(a) * k, np.cos(a) * k
    lid = np.abs(np.abs(y) - 0.42 * r * (1 - (x / (0.60 * r)) ** 2))
    return np.maximum(smooth(0.016, 0.006, lid) * (np.abs(x) < 0.60 * r), smooth(0.20 * r, 0.14 * r, np.hypot(x, y)))


def inquisitor_helm():
    """A tall black hat and an iron grille. It is meant to be seen arriving."""
    parts = [H.crown(IQ_COAT, IQ_BLACK, [(0.20, 0.68, 0.70), (0.55, 0.62, 0.64), (0.98, 0.54, 0.56), (1.04, 0.48, 0.50), (1.05, 0.004, 0.004)], lambda c: 0.03 * (noise(c.x, c.y, 1.4, 6) - 0.5)), H.brim(IQ_COAT, IQ_BLACK, 1.14, 0.05, 0.23, wave=0.04), G.ring("HatCord", IQ_RED, 0.32, 0.05, 0.675, lambda c: 0.012 * np.sin(c.u * 130 + c.v * 5))]
    parts += [seal_of("HatSeal", (0, -0.74, 0.40), (0, -1, 0.14), 0.13), H.nape(IQ_COAT, IQ_BLACK, -0.58, 60)]
    bars = lambda a, z: smooth(0.022, 0.012, np.abs(((a / 0.105) % 1) - 0.5) * 0.105) * smooth(-0.19, -0.205, z) * smooth(-0.51, -0.495, z) * (a < 0.47)
    return parts + G.face(IQ_IRON, ((0.08, -0.050, 0.014), (0.28, -0.045, 0.026), (0.50, -0.020, 0.012)), lambda a, z, c: -0.02 * bars(a, z) + 0.02 * smooth(0.012, 0.0, np.abs(z + 0.155)), bars, rows=[(-0.60, 0.60, 0.65), (-0.36, 0.685, 0.735), (-0.05, 0.70, 0.745), (0.14, 0.69, 0.72)], rim=IQ_IRON, nose=0.03)


def inquisitor_torso():
    parts = [H.core(IQ_COAT, "double"), H.stand(IQ_COAT, 1.20, 40), H.capelet(IQ_COAT, IQ_BLACK, 0.16, 0.12)] + H.buttons(IQ_COAT, (-0.24, 0.24), (0.02, -0.16, -0.34), 0.045) + H.belt(IQ_COAT)
    parts.append(ribbon("Sash", [(0.78, -0.36, 0.86), (0.66, -0.66, 0.62), (0.30, -0.735, 0.27), (-0.20, -0.73, -0.14), (-0.74, -0.68, -0.52), (-1.03, -0.36, -0.66)], 0.19, IQ_RED, across=(0.6, 0, -0.8), us=11, vs=3, bow=0.03, thick=0.03, rims="bt", back=True, relief=lambda c: 0.024 * np.abs(np.sin(c.y * 24))))
    parts += [seal_of("Seal", (0.18, -0.80, 0.18), (0, -1, 0), 0.24)] + L.links("Chain", [(-0.60, -0.72, 0.52), (-0.24, -0.78, 0.30), (0.10, -0.80, 0.34)], 6, IQ_IRON, 0.055) + stone(INQUISITOR, (0.18, -0.83, 0.18), (0, -1, 0), 0.055)
    for t in (-1, 1):  # two dark buckles hold the cape under the collar
        parts += [disc(f"CapeBuckle{t}", (t * 0.46, 0.87, 0.68), (0, 1, 0.1), 0.125, [(1, -0.05), (0.94, 0.035), (0.62, 0.04), (0.54, 0.005), (0, 0.005)], IQ_IRON, 4, up=(1, 0, 1)), roll(f"CapeTongue{t}", [(t * 0.46, 0.89, 0.77), (t * 0.46, 0.915, 0.68), (t * 0.46, 0.89, 0.59)], 0.018, IQ_IRON, us=4, sides=5)]
    return parts + L.book((-0.72, -0.70, -0.80), 10, leather("#3A1418")) + [roll(f"Cord{i}", [(0.58 + 0.10 * i, -0.68, -0.62), (0.60 + 0.11 * i, -0.72, -0.90), (0.57 + 0.12 * i, -0.72, -1.16)], lambda u: 0.026 + 0.018 * (u > 0.8), IQ_RED, us=7, sides=5) for i in range(2)]


def inquisitor_pauldron():
    rows = [(-0.12, 0.765, 0.75), (0.40, 0.72, 0.71), (0.66, 0.58, 0.58), (0.82, 0.29, 0.29), (0.855, 0.004, 0.004)]
    return [H.arm(IQ_COAT), G.dome(IQ_BLACK, lambda c: groove(c.eb - 0.05, 0.012, 0.009) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), lambda c, h: [(smooth(0.036, 0.028, c.eb), IQ_RED)], rows), plate(INQUISITOR, "IronCap", [(0.32, 0.755, 0.74), (0.56, 0.71, 0.70), (0.80, 0.40, 0.40)], 90, 46, n=3.2, us=7, belly=0.03)]


def inquisitor_bracer():
    return H.cuffed(IQ_COAT, 0.42, 3)


# ===================================================================================== Viatic Pilgrim
VI_SAND, VI_BROWN, VI_BRASS = cloth("#8E7450"), leather("#5C4028"), metal("#A88038", N.GO)
VIATIC = look(VI_BRASS, VI_BRASS, VI_BRASS, VI_SAND, VI_BROWN, "round", edged(), 10)
VI_COAT = H.Pelt(leather("#7A5836"), VI_BROWN, cloth("#5E6B58"), hair("#8A7A5A"), hair("#D8C8A0"), VI_BRASS, ())
CHARMS = (0, 1, 2, 0, 2, 1, 0, 1)


def charm(name, kind, at, string=0.16):
    """A keepsake from one waystation: a coin, a bell or a carved leaf, hung on a thread."""
    x, y, z = at
    parts = [roll(name + "Thread", [(x, y, z), (x, y, z - string)], 0.010, A.CORD, us=2, sides=4)]
    if kind == 0:
        parts.append(L.coin(name, (x, y - 0.01, z - string - 0.05), (0, -1, 0), 0.075, 1))
    elif kind == 1:
        parts.append(limb(name, [(-0.14, 0.080, 0.080), (-0.05, 0.062, 0.062), (0.0, 0.004, 0.004)], FULL, 2, at=(x, y), us=9, vs=3, tone=VI_BRASS, rims="b", back=True, thick=0.015))
        parts[-1].moves.append(lambda q: q + np.array([0, 0, z - string]))
    else:
        parts.append(shard(name, (x, y, z - string + 0.02), (x, y - 0.01, z - string - 0.19), 0.12, Tone("#8A6A44", "#C8A878", "#3A2814", rough=0.7, metal=0.0, streak=0.1, mottle=0.1, edge=0.5), (0, -1, 0), thick=0.02, rims="btlr", back=True))
    return parts


def straw(c):
    """Plaited straw: narrow rounds, the plait leaning one way in one and the other way in the next."""
    row = c.y / 0.062
    k = np.floor(row)
    return 0.012 * np.sin(math.pi * (row - k)) ** 0.6 + 0.006 * np.sin(2 * math.pi * (c.u * 60 + (row - k) * np.where(k % 2, 0.9, -0.9)))


def viatic_helm():
    """A wide straw-pale hat hung with charms; the face is open, as the road is."""
    parts = [H.crown(VI_COAT, shade(VI_SAND, 1.1), H.HAT, straw), limb("Brim", [(0.12, 1.24, 1.26), (0.19, 0.98, 1.0), (0.27, 0.69, 0.71)], FULL, 2.1, us=25, vs=4, tone=shade(VI_SAND, 1.1), rims="b", back=True, thick=0.045, relief=lambda c: straw(c) + groove(c.eb - 0.05, 0.012, 0.010)), H.hatband(VI_COAT, VI_COAT.lining)]
    for i, t in enumerate((-158, -112, -84, -56, 56, 84, 112, 158)):
        parts += charm(f"Charm{i}", CHARMS[i], round_head(t, 1.18, 0.13, 1.01), 0.10 + 0.05 * (i % 3))
    parts += [disc("Badge", (0, -0.76, 0.40), (0, -1, 0.12), 0.13, [(1, -0.02), (0.92, 0.035), (0.7, 0.035), (0.62, 0.015), (0, 0.03)], VI_BRASS, 12)] + stone(VIATIC, (0, -0.785, 0.40), (0, -1, 0.12), 0.05)
    return parts + [H.nape(VI_COAT, VI_COAT.lining, -0.55, 70)]


def viatic_torso():
    parts = G.robe(VIATIC, G.folds(14, 0.045), VI_SAND, collar=False) + [H.scarf(VI_COAT)]
    parts += [G.mantle(VI_COAT.coat, VI_BRASS, 0.22, 0.12, 13, lambda c: groove(c.eb - 0.05, 0.012, 0.009) + 0.030 * (noise(c.x * 0.8, c.y * 0.4, 2.0, 6) - 0.5), lambda c, h: [(smooth(0.032, 0.024, c.eb), VI_BRASS)])]
    # coins sewn along the shoulder cape's hem, one from every waystation
    parts += [L.coin(f"HemCoin{i}", (math.copysign(abs(math.sin(rad(a))) ** 0.45, math.sin(rad(a))) * 1.13, -math.copysign(abs(math.cos(rad(a))) ** 0.45, math.cos(rad(a))) * 0.80, 0.24), (math.sin(rad(a)), -math.cos(rad(a)), 0), 0.062, i) for i, a in enumerate((-172, -160, -146, -130, 130, 146, 160, 172))]
    path = lambda c: smooth(0.030, 0.016, np.abs(c.x - 0.05 * np.sin(c.y * 9))) * smooth(0.05, 0.08, c.eb)
    parts.append(panel("Stole", (0, -0.70, 0), [(-1.20, 0.22, -0.13), (-0.60, 0.21, -0.04), (0.0, 0.20, 0.0), (0.24, 0.18, 0.0)], VI_COAT.lining, us=5, bow=0.02, back=True, thick=0.03, relief=lambda c: border(c, 0.03, 0.014, 0.010)[0] + 0.014 * path(c), layers=lambda c, h: [(np.maximum(path(c), G.rim_of(c, 0.03)), VI_BRASS)]))
    parts += [disc("Way", (0, -0.76, 0.28), (0, -1, 0), 0.19, [(1, -0.03), (0.95, 0.04), (0.7, 0.045), (0.64, 0.02), (0, 0.03)], VI_BRASS, 14)] + stone(VIATIC, (0, -0.785, 0.28), (0, -1, 0), 0.085)
    parts += G.belt(VI_BROWN, VI_BRASS, clasp=False) + Q.pouch((-0.66, -0.70, -0.74), VI_BROWN, VI_BRASS, 0.17, -8) + Q.pouch((-0.98, -0.34, -0.74), VI_BROWN, VI_BRASS, 0.17, -64)
    for i, x in enumerate((0.44, 0.60, 0.76)):
        parts += charm(f"Belt{i}", (1, 0, 2)[i], (x, -0.69, -0.62), 0.12 + 0.06 * i)
    # the road's bedroll at the small of the back
    return parts + [roll("Bedroll", [(-0.66, 0.80, -0.42), (0, 0.84, -0.44), (0.66, 0.80, -0.42)], 0.185, shade(VI_COAT.lining, 0.9), us=5, sides=9, relief=lambda c: 0.012 * np.sin(c.y * 20))] + [roll(f"RollStrap{s}", [(s * 0.38, 0.60, -0.30), (s * 0.38, 0.82, -0.21), (s * 0.38, 1.04, -0.42), (s * 0.38, 0.84, -0.65), (s * 0.38, 0.60, -0.56)], 0.030, VI_BROWN, us=9, sides=5) for s in (-1, 1)]


def viatic_pauldron():
    return [G.arm(VI_SAND, G.folds(10, 0.04)), G.dome(VI_COAT.coat, lambda c: groove(c.eb - 0.05, 0.012, 0.009) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), lambda c, h: [(smooth(0.032, 0.024, c.eb), VI_BRASS)], [(0.0, 0.745, 0.73), (0.42, 0.715, 0.70), (0.66, 0.57, 0.57), (0.81, 0.28, 0.28), (0.845, 0.004, 0.004)])] + [q for i, y in enumerate((-0.28, 0.0, 0.28)) for q in charm(f"Charm{i}", i, (0.77 - 0.3 * y * y, y, 0.06), 0.10)]


def viatic_bracer():
    return [G.bell(VI_SAND, VI_COAT.lining, 0.76, 11)] + G.low_sleeve(shade(VI_SAND, 0.8), G.folds(10, 0.03)) + [limb("Wrap", [(-0.50, 0.58, 0.58), (-0.30, 0.585, 0.585)], FULL, 5.5, us=A.BOX, vs=2, tone=VI_BROWN, rims="bt", thick=0.03, relief=lambda c: 0.02 * ((c.y / 0.07 + c.u) % 1))]


# ===================================================================================== Leviathan Bone (Siren's End)
LE_BONE, LE_HIDE, LE_ROPE = Tone("#C2B596", "#EFE6CE", "#5C4E36", rough=0.55, metal=0.0, streak=0.10, mottle=0.16, shine=0.1, edge=0.6), leather("#2F4E50"), Tone("#8C7450", "#C8B084", "#3A2C1A", rough=0.9, metal=0.0, streak=0.03, mottle=0.12, shine=0, edge=0.6)


def boned(c):
    return 0.012 * noise(c.x * 0.4, c.y * 1.4, 7, 5) - 0.018 * smooth(0.72, 0.95, noise(c.x, c.y, 6, 9))


LEVIATHAN = look(LE_BONE, LE_BONE, LE_ROPE, LE_HIDE, LE_HIDE, "round", lambda c: boned(c) + border(c, 0.05, 0.016, 0.02)[0], 8)


def rope(name, path, r=0.036, us=10, closed=False):
    return roll(name, path, r, LE_ROPE, us=us, sides=6, closed=closed, relief=lambda c: 0.010 * np.sin(c.y * 60 + c.u * 2 * math.pi * 2))


def socket(c):
    """Studs from the rim of the calf's eye sockets, below 0 inside: long almonds, slanting down to the snout."""
    a, z = (np.abs(near(heading(c), 0)) - 52) * 0.013, c.P[..., 2] - 0.44
    return np.hypot(a * 0.72, (z - 0.35 * a) * 1.35) - 0.12


def leviathan_helm():
    """A leviathan calf's skull: its snout juts over the brow, its teeth hang in front of the eyes' edge."""
    snout = lambda th, z: 0.34 * np.exp(-(near(th, 0) / 30) ** 2) * smooth(0.62, 0.30, z)
    parts = [limb("Skull", [(0.17, 0.74, 0.78), (0.36, 0.76, 0.80), (0.60, 0.65, 0.69), (0.78, 0.36, 0.39), (0.83, 0.004, 0.004)], FULL, 2.5, us=[-180, -150, -120, -90, -64, -44, -28, -14, 0, 14, 28, 44, 64, 90, 120, 150, 180], vs=6, tone=LE_BONE, rims="b", back=True, thick=0.06, bulge=snout, relief=lambda c: boned(c) + groove(np.abs(c.P[..., 0]), 0.014, 0.014) * smooth(0.0, 0.1, c.v) - 0.06 * smooth(-0.01, -0.05, socket(c)) + 0.030 * smooth(0.05, 0.0, np.abs(socket(c) - 0.02)),
                  layers=lambda c, h: [(smooth(-0.01, -0.04, socket(c)), A.BLACK)])]
    parts += [limb("Nape", [(-0.60, 0.79, 0.83), (-0.28, 0.73, 0.76), (0.22, 0.70, 0.72)], (62, 298), 2.6, us=13, vs=4, tone=LE_HIDE, rims="blr", back=True, thick=0.04, relief=lambda c: 0.030 * shingle(c, 0.16, 0.07))]
    for i, t in enumerate((-62, -46, -31, -17, 17, 31, 46, 62)):
        r = 0.74 + 0.30 * math.exp(-(t / 30) ** 2)
        parts.append(H.tusk(f"Tooth{i}", [round_head(t, r, 0.20), round_head(t, r + 0.005, 0.12), round_head(t, r - 0.02, 0.05 - 0.05 * (i in (0, 7)))], 0.034, LE_BONE))
    parts += [limb(f"JawBone{s}", [(-0.54, 0.72, 0.76), (-0.20, 0.745, 0.78), (0.20, 0.74, 0.775)], (s * 84 - 24, s * 84 + 24), 2.6, us=5, vs=4, tone=LE_BONE, rims="btlr", back=True, thick=0.05, sides=lambda v: 13 * (1 - v), relief=lambda c: boned(c) + border(c, 0.045, 0.016, 0.02)[0]) for s in (-1, 1)]
    parts += [horn(f"Fin{i}", [(0, y, z), (0, y + 0.10, z + 0.12), (0, y + 0.24, z + 0.18)], 0.055, LE_BONE, 5, 6) for i, (y, z) in enumerate(((-0.10, 0.80), (0.18, 0.76), (0.44, 0.62)))]
    return parts + [rope("Lash", [round_head(t, 0.775, 0.20 + 0.02 * math.sin(t)) for t in range(-180, -59, 20)] + [round_head(-62, 0.76, 0.17)], 0.028, 8), rope("LashR", [round_head(t, 0.775, 0.20) for t in range(180, 59, -20)] + [round_head(62, 0.76, 0.17)], 0.028, 8)] + stone(LEVIATHAN, (0, -1.10, 0.36), (0, -1, 0.35), 0.075)


def leviathan_torso():
    """The ribs of the calf closed round the chest and roped together the way they rig their bone ships."""
    parts = G.robe(LEVIATHAN, lambda c: 0.034 * shingle(c, 0.18, 0.08), LE_HIDE)
    for i, z in enumerate((0.50, 0.26, 0.02, -0.22)):
        for s in (-1, 1):
            parts.append(roll(f"Rib{i}{s}", [(s * 0.10, 0.66, z + 0.14), (s * 0.70, 0.67, z + 0.12), (s * 1.04, 0.30, z + 0.06), (s * 1.05, -0.26, z), (s * 0.72, -0.68, z - 0.05), (s * 0.12, -0.72, z - 0.13)], lambda u: 0.085 - 0.022 * u, LE_BONE, us=11, sides=7, relief=boned))
    parts += [plate(LEVIATHAN, "Sternum", [(-0.48, 1.0, 0.74), (0.10, 1.0, 0.78), (0.66, 0.98, 0.72)], 0, 12, "lancet", n=5, us=5, belly=0.02)]
    parts += [disc(f"Vertebra{i}", (0, 0.72, z), (0, 1, 0.1), 0.15, [(1, -0.04), (0.9, 0.05), (0.5, 0.09), (0, 0.06)], LE_BONE, 6, relief=boned) for i, z in enumerate((0.62, 0.36, 0.10, -0.16, -0.42))]
    for i, z in enumerate((0.42, 0.18, -0.06, -0.30)):
        parts += [rope(f"Hitch{i}{s}", [(s * 0.20, -0.84, z + 0.05), (0, -0.88, z - 0.02), (-s * 0.20, -0.84, z - 0.10)], 0.022, 4) for s in (-1, 1)]
    parts += stone(LEVIATHAN, (0, -0.84, 0.54), (0, -1, 0), 0.10, 1.2) + G.belt(LE_ROPE, LE_BONE, relief=lambda c: 0.022 * np.sin(c.x * 34 + c.v * 6), clasp=False)
    parts += [H.tusk(f"Tooth{i}", [(x, -0.69, -0.64), (x, -0.72, -0.80), (x * 1.02, -0.69, -0.98 - 0.05 * (i % 2))], 0.055, LE_BONE) for i, x in enumerate((-0.62, -0.42, 0.42, 0.62))]
    return parts


def leviathan_pauldron():
    big = limb("Blade", [(-0.26, 0.77, 0.75), (0.16, 0.785, 0.765), (0.50, 0.73, 0.715), (0.82, 0.36, 0.36)], (-10, 190), 3.2, us=13, vs=5, tone=LE_BONE, rims="btlr", back=True, thick=0.06, sides=lambda v: 34 * (1 - v) ** 2, relief=lambda c: boned(c) + ridge(np.abs(c.u - 0.5) * c.width, 0.05, 0.05) + border(c, 0.05, 0.016, 0.02)[0])
    return [G.arm(LE_HIDE, lambda c: 0.034 * shingle(c, 0.18, 0.08)), G.dome(LE_HIDE, lambda c: 0.034 * shingle(c, 0.18, 0.08)), big] + [rope(f"Lash{i}", [(0.40, -0.72, z), (0.78, -0.40, z + 0.02), (0.84, 0, z), (0.78, 0.40, z - 0.02), (0.40, 0.72, z)], 0.024, 9) for i, z in enumerate((0.20, 0.12))] + [horn(f"Spur{i}", [(0.62, y, 0.66), (0.80, y * 1.3, 0.80), (0.84, y * 1.5, 1.0)], 0.062, LE_BONE, 5, 7) for i, y in enumerate((-0.22, 0.22))]


def leviathan_bracer():
    parts = G.low_sleeve(LE_HIDE, lambda c: 0.034 * shingle(c, 0.18, 0.08))
    parts += [limb(f"Bone{i}", [(-0.42, 0.61, 0.61), (0.0, 0.63, 0.63), (0.40, 0.62, 0.62)], (t - 24, t + 24), 5, us=5, vs=4, tone=LE_BONE, rims="btlr", thick=0.055, sides=lambda v: 8 * np.sin(np.asarray(v) * math.pi), relief=lambda c: boned(c) + border(c, 0.05, 0.016, 0.02)[0]) for i, t in enumerate((36, 90, 144))]
    return parts + [limb(f"Lash{i}", [(z, 0.655, 0.655), (z + 0.05, 0.675, 0.675), (z + 0.10, 0.655, 0.655)], FULL, 5, us=A.BOX, vs=3, tone=LE_ROPE, rims="", relief=lambda c: 0.012 * np.sin(c.x * 44 + c.v * 6)) for i, z in enumerate((-0.32, 0.18))]


def leviathan_greave():
    return [limb("Shaft", [(-0.60, 0.56, 0.57), (-0.1, 0.565, 0.575), (0.36, 0.56, 0.565)], FULL, 6, us=A.BOX, vs=3, tone=LE_HIDE, rims="", relief=lambda c: 0.034 * shingle(c, 0.18, 0.08)), A.joint(LE_HIDE, A.KNEE), plate(LEVIATHAN, "Shin", [(-0.54, 0.60, 0.64), (0.0, 0.605, 0.66), (0.86, 0.585, 0.63)], 0, 30, "lancet", n=4.5, us=7, belly=0.07),
            limb("Lash", [(-0.10, 0.625, 0.70), (-0.05, 0.64, 0.715), (0.0, 0.625, 0.70)], FULL, 4, us=A.BOX, vs=3, tone=LE_ROPE, rims="", relief=lambda c: 0.012 * np.sin(c.x * 44 + c.v * 6))]


# ===================================================================================== StormWall Guard
SW_STONE, SW_COPPER, SW_RED = metal("#565B62", A.ST, light="#B9C0C8", dark="#1C1F24", rough=0.5), metal("#4E8A74", A.ST, metal=0.35, light="#A8DCC4", dark="#1C3A30", rough=0.6), metal("#A8603A", A.CU)


def granite(c):
    return 0.012 * noise(c.x, c.y, 3.5, 3) + border(c, 0.036, 0.022, 0.014)[0]


def tiled(c):
    """Copper roof tiles."""
    c.s = shingle(c, 0.17, 0.10, 0.35)
    return 0.045 * c.s


STORMWALL = look(SW_STONE, SW_COPPER, SW_RED, cloth("#2F4844"), leather("#3A3430"), "arch", granite, 8)


def blocks(c):
    """Courses of cut stone."""
    return groove(np.minimum(np.abs(((c.y / 0.24) % 1) - 0.5) * 0.24, np.abs(((c.x / 0.42 + 0.5 * np.floor(c.y / 0.24 + 0.5)) % 1) - 0.5) * 0.42), 0.012, 0.014)


def stormwall_helm():
    """A guard's helm roofed in green copper; a short rod stands on it, as on every roof."""
    parts = [limb("Skull", [(0.06, 0.70, 0.72), (0.20, 0.71, 0.73), (0.32, 0.70, 0.72)], FULL, 2.6, us=15, vs=3, tone=SW_STONE, rims="b", thick=0.045, relief=granite),
             limb("Roof", [(0.22, 0.90, 0.93), (0.40, 0.82, 0.845), (0.62, 0.68, 0.70), (0.88, 0.30, 0.31), (0.97, 0.12, 0.12), (0.98, 0.004, 0.004)], FULL, 2.2, us=17, vs=5, tone=SW_COPPER, rims="b", back=True, thick=0.05, relief=tiled, layers=lambda c, h: [(smooth(0.040, 0.030, c.eb), SW_RED)]),
             limb("Nape", [(-0.60, 0.84, 0.88), (-0.30, 0.74, 0.77), (0.10, 0.70, 0.72)], (60, 300), 2.6, us=13, vs=4, tone=SW_STONE, rims="blr", back=True, thick=0.045, relief=lambda c: granite(c) + 0.03 * ((c.y / 0.17) % 1))]
    parts += [roll("Rod", [(0, 0, 0.92), (0, 0, 1.20)], 0.026, SW_RED, us=2, sides=6), disc("RodBall", (0, 0, 1.21), (0, 0, 1), 0.055, [(1, -0.05), (0.9, 0.0), (0, 0.05)], SW_RED, 8, up=(0, 1, 0)), limb("RodCup", [(0.95, 0.14, 0.14), (1.01, 0.07, 0.07), (1.05, 0.004, 0.004)], FULL, 2, us=9, vs=3, tone=SW_RED, rims="")]
    bolt = lambda a, z: smooth(0.016, 0.006, np.min([Q.stroke(a, z, 0.30, -0.13, 0.20, -0.27), Q.stroke(a, z, 0.20, -0.27, 0.36, -0.30), Q.stroke(a, z, 0.36, -0.30, 0.26, -0.48)], axis=0))
    return parts + G.face(SW_STONE, ((0.06, -0.040, 0.018), (0.28, -0.045, 0.026), (0.50, -0.030, 0.016)), None, bolt, SW_RED, rim=SW_RED) + stone(STORMWALL, (0, -0.86, 0.32), (0, -1, 0.4), 0.065)


def stormwall_torso():
    flash = lambda c: smooth(0.050, 0.030, np.min([Q.stroke(c.P[..., 0], c.P[..., 2], *q) for q in ((0.20, 0.62, -0.10, 0.18), (-0.10, 0.18, 0.12, 0.14), (0.12, 0.14, -0.20, -0.42))], axis=0)) * (c.P[..., 1] < 0)
    parts = G.robe(STORMWALL) + [G.shell(SW_STONE, lambda c: granite(c) + blocks(c) * smooth(0.10, 0.14, np.abs(c.P[..., 0])) + 0.040 * flash(c), lambda c, h: [(np.maximum(flash(c), G.rim_of(c, 0.036, sides="bt")), SW_RED)], keel=0.07)]
    parts += stone(STORMWALL, (0.02, -0.78, 0.18), (0, -1, 0), 0.10, 1.2)
    parts += [limb("RoofCollar", [(0.50, 1.045, 0.69), (0.72, 1.01, 0.64), (0.88, 0.76, 0.54)], FULL, 5, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=4, tone=SW_COPPER, rims="b", back=True, thick=0.05, low=lambda th: 0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=tiled, layers=lambda c, h: [(smooth(0.036, 0.028, c.eb), SW_RED)])]
    parts += [limb(f"Fauld{i}", [(z - 0.16, 1.07 - 0.01 * i, 0.70), (z + 0.06, 1.03, 0.65)], (-172, 172), 5, us=15, vs=2, tone=SW_COPPER, rims="blr", back=True, thick=0.045, relief=tiled, layers=lambda c, h: [(smooth(0.030, 0.022, c.eb), SW_RED)]) for i, z in enumerate((-0.94, -0.74))]
    for t in (-1, 1):  # copper clamps bite over the cape's upper edge
        parts += [ribbon(f"Clamp{t}", [(t * 0.50, 0.70, 0.86), (t * 0.50, 0.86, 0.87), (t * 0.50, 0.965, 0.76), (t * 0.50, 0.955, 0.50)], 0.20, SW_RED, across=(1, 0, 0), us=7, vs=3, bow=0.02, thick=0.045, rims="btlr", back=True, relief=lambda c: border(c, 0.030, 0.014, 0.010)[0]),
                  disc(f"ClampBolt{t}", (t * 0.50, 0.98, 0.62), (0, 1, 0), 0.055, [(1, -0.03), (0.9, 0.03), (0, 0.045)], SW_STONE, 6)]
    return parts + G.belt(STORMWALL.leather, SW_RED, segs=4)


def stormwall_pauldron():
    roofs = [limb(f"Roof{i}", [(z, r, r - 0.01), (z + 0.20, r - 0.05, r - 0.06), (z + 0.36, r - 0.17, r - 0.18)], (-6, 186), 3.0, us=13, vs=3, tone=SW_COPPER, rims="blr", back=True, thick=0.05, relief=tiled, layers=lambda c, h: [(smooth(0.036, 0.028, c.eb), SW_RED)]) for i, (z, r) in enumerate(((-0.20, 0.82), (0.08, 0.83), (0.36, 0.80)))]
    return [G.arm(STORMWALL.cloth), G.dome(SW_STONE, granite)] + roofs + [roll("Rod", [(0.44, 0, 0.72), (0.50, 0, 1.06)], 0.026, SW_RED, us=2, sides=6), disc("Ball", (0.503, 0, 1.07), (0.15, 0, 1), 0.050, [(1, -0.05), (0.9, 0.0), (0, 0.05)], SW_RED, 8, up=(0, 1, 0))]


def stormwall_bracer():
    return G.low_sleeve(STORMWALL.cloth) + [G.vambrace(SW_STONE, lambda c: granite(c) + blocks(c), trim(SW_RED)), plate(STORMWALL, "Tile", [(-0.34, 0.65, 0.65), (0.0, 0.66, 0.66), (0.34, 0.68, 0.68)], 90, 36, "block", SW_COPPER, n=5, us=7, belly=0.02, relief=tiled)]


def stormwall_greave():
    return G.greave(SW_STONE, lambda c: granite(c) + blocks(c), trim(SW_RED, "bt"), STORMWALL.cloth) + [limb("Eave", [(0.44, 0.71, 0.76), (0.60, 0.66, 0.70), (0.78, 0.585, 0.62)], (-64, 64), 4.5, us=11, vs=3, tone=SW_COPPER, rims="blr", back=True, thick=0.05, relief=tiled, layers=lambda c, h: [(smooth(0.036, 0.028, c.eb), SW_RED)])]


# ===================================================================================== Astorre Deepguard
AR_IRON, AR_GOLD, AR_STONE = metal("#4C4A50", I.IR, rough=0.42), metal("#B07A34", N.GO), metal("#6E5A44", A.ST, light="#C0A078", dark="#2A2018", rough=0.5)
ASTORRE = look(AR_STONE, AR_IRON, AR_GOLD, cloth("#5A3326"), leather("#3E2A1E"), "block", lambda c: 0.008 * noise(c.x, c.y, 6, 4) + border(c, 0.045, 0.026, 0.016)[0], 6, layers=trim(AR_GOLD, wide=0.045))


def carved(y, high=0.17, seed=0):
    """(relief, layers) of a rune band at height y."""
    cut = lambda c: runes(c, y, high, seed)
    return cut


def braid_of(name, path, r, tone):
    """A braided strand, forged."""
    return roll(name, path, lambda u: r * (1 - 0.35 * u), tone, us=9, sides=7, relief=lambda c: 0.30 * r * np.abs(np.sin(c.y * 15 + np.sin(c.u * 2 * math.pi) * 1.4)))


def astorre_helm():
    """A dwarven king-guard's mask, its beard forged in braids; the brow is a terrace of the mountain."""
    parts = [S.blockish("Skull", [(0.06, 0.72, 0.74), (0.30, 0.72, 0.74), (0.40, 0.70, 0.72), (0.405, 0.004, 0.004)], AR_STONE, vs=5, relief=ASTORRE.skin["relief"], rims="b", thick=0.05, n=3.4),
             S.blockish("Neck", [(-0.60, 0.80, 0.84), (-0.24, 0.755, 0.785), (0.10, 0.725, 0.745)], AR_STONE, span=(38, 322), us=[38, 62, 90, 118, 149, 180, 211, 242, 270, 298, 322], vs=3, relief=ASTORRE.skin["relief"], rims="blr", back=True, thick=0.05, n=3.4)]
    rune = lambda name, rows, span, seed, us: (lambda cut: limb(name, rows, span, 3.2, us=us, vs=4, tone=AR_IRON, rims="btlr" if span != FULL else "bt", back=span != FULL, thick=0.045, relief=lambda c: 0.016 * smooth(0.035, 0.03, np.minimum(c.eb, c.et)) - 0.018 * cut(c), layers=lambda c, h: [(smooth(0.034, 0.028, np.minimum(c.eb, c.et)), AR_GOLD), (cut(c), AR_GOLD)]))(carved(0.05, 0.13, seed))
    parts += [rune("RuneBand", [(0.12, 0.745, 0.765), (0.20, 0.765, 0.785), (0.30, 0.765, 0.785), (0.36, 0.745, 0.765)], FULL, 3, 17), rune("NapeRunes", [(-0.38, 0.795, 0.83), (-0.32, 0.815, 0.85), (-0.20, 0.800, 0.835), (-0.14, 0.775, 0.81)], (66, 294), 8, 13)]
    # three steps of the mountain, each smaller than the one below: solid blocks with a gilded edge
    for i, (z, r) in enumerate(((0.38, 0.655), (0.55, 0.475), (0.72, 0.295))):
        parts.append(S.blockish(f"Step{i}", [(z, r, r + 0.02), (z + 0.125, r, r + 0.02), (z + 0.165, r - 0.03, r - 0.01), (z + 0.17, 0.004, 0.004)], AR_STONE if i % 2 else AR_IRON, vs=[0, 0.30, 0.42, 1], n=3.6, rims="b", thick=0.04, layers=lambda c, h, z=z: [(smooth(0.052, 0.044, np.abs(c.P[..., 2] - z - 0.150)) * smooth(0.10, 0.09, c.v - 0.40), AR_GOLD)]))
    waves = lambda a, z: smooth(0.012, 0.004, np.abs(((a + 0.10 * (z + 0.3)) / 0.10) % 1 - 0.5) * 0.10) * (z < -0.24 + 0.25 * np.clip(a - 0.2, 0, 1))
    brow = lambda a, z, c: 0.05 * smooth(0.055, 0.0, np.abs(z - 0.045 - 0.05 * a)) + 0.022 * (z < -0.24 + 0.25 * np.clip(a - 0.2, 0, 1))
    parts += G.face(AR_GOLD, ((0.08, -0.060, 0.012), (0.28, -0.050, 0.028), (0.48, -0.025, 0.012)), brow, waves, rim=AR_IRON, nose=0.06)
    braids = [braid_of(f"Braid{i}", [(x * 0.7, -0.80 + 0.35 * x * x, -0.36), (x, -0.86 + 0.35 * x * x, -0.46), (x * 1.05, -0.84 + 0.35 * x * x, -0.60)], 0.070, AR_GOLD) for i, x in enumerate((-0.38, -0.13, 0.13, 0.38))]
    A.visor(*braids)
    return parts + braids + stone(ASTORRE, (0, -0.83, 0.245), (0, -1, 0), 0.085)


def astorre_torso():
    """Terraces of plate like the halls' stepped balconies, a rune band round each."""
    parts = G.robe(ASTORRE)
    parts.append(G.shell(AR_STONE, lambda c: 0.008 * noise(c.x, c.y, 6, 4) + border(c, 0.045, 0.026, 0.016, "bt")[0], trim(AR_GOLD, "bt", 0.045), keel=0, n=7))
    for i, (z, out, seed) in enumerate(((0.42, 0.05, 1), (0.10, 0.035, 4), (-0.22, 0.02, 7))):
        cut = carved(0.055, 0.14, seed)
        parts.append(limb(f"Terrace{i}", [(z, 1.045 + out, 0.70 + out), (z + 0.03, 1.055 + out, 0.71 + out), (z + 0.22, 1.055 + out, 0.71 + out), (z + 0.26, 1.02 + out, 0.675 + out)], FULL, 7, us=[-180, -122, -90, -58, -26, 0, 26, 58, 90, 122, 180], vs=4, tone=AR_IRON, rims="bt", back=True, thick=0.05, relief=lambda c, cut=cut: 0.016 * smooth(0.035, 0.03, np.minimum(c.eb, c.et)) - 0.020 * cut(c), layers=lambda c, h, cut=cut: [(np.maximum(cut(c), smooth(0.036, 0.030, np.minimum(c.eb, c.et))), AR_GOLD)]))
    parts += [disc("Forge", (0, -0.80, 0.20), (0, -1, 0), 0.30, [(1, -0.04), (0.97, 0.07), (0.72, 0.09), (0.64, 0.04), (0, 0.04)], AR_GOLD, 6, relief=lambda c: 0.0 * c.x)] + stone(ASTORRE, (0, -0.85, 0.20), (0, -1, 0), 0.135, 1.2)
    parts += [plate(ASTORRE, f"Fauld{t}", [(-1.14, 1.07, 0.71), (-0.84, 1.06, 0.70), (-0.56, 1.03, 0.64)], t, 22, n=6, belly=0.02) for t in (-136, -86, -42, 42, 86, 136, 180)]
    return parts + [lappet(ASTORRE.cloth, AR_GOLD)] + G.belt(AR_IRON, AR_GOLD, relief=lambda c: border(c, 0.024, 0.014, 0.010)[0], layers=trim(AR_GOLD, "bt", 0.026), segs=6)


def astorre_pauldron():
    steps = []
    for i, (z, r, h) in enumerate(((-0.14, 0.775, 0.26), (0.12, 0.76, 0.26), (0.38, 0.73, 0.24))):
        cut = carved(0.055, 0.13, 2 * i + 1)
        steps.append(limb(f"Step{i}", [(z, r, r - 0.01), (z + 0.03, r + 0.012, r), (z + h - 0.05, r + 0.012, r), (z + h, r - 0.03, r - 0.04)], (-8, 188), 5, us=[-8, 26, 48, 70, 90, 110, 132, 154, 188], vs=4, tone=AR_IRON if i % 2 == 0 else AR_STONE, rims="btlr", back=True, thick=0.05, relief=lambda c, cut=cut: 0.016 * smooth(0.032, 0.026, c.e) - 0.018 * cut(c), layers=lambda c, h, cut=cut: [(np.maximum(cut(c), smooth(0.032, 0.026, c.e)), AR_GOLD)]))
    cap = S.blockish("Cap", [(0.20, 0.70, 0.69), (0.60, 0.70, 0.69), (0.80, 0.46, 0.46), (0.84, 0.004, 0.004)], AR_STONE, vs=4, n=4.2, rims="b", back=True, thick=0.05, relief=lambda c: border(c, 0.045, 0.026, 0.016, "b")[0], low=G.INNER)
    return [G.arm(ASTORRE.cloth), cap] + steps + stone(ASTORRE, (0.56, 0, 0.74), (0.7, 0, 1), 0.085)


def astorre_bracer():
    cut = carved(0.36, 0.18, 5)
    return G.low_sleeve(ASTORRE.cloth) + [G.vambrace(AR_STONE, lambda c: border(c, 0.045, 0.026, 0.016)[0] - 0.02 * cut(c), lambda c, h: [(np.maximum(cut(c), G.rim_of(c, 0.045)), AR_GOLD)], rows=((-0.46, 0.63, 0.63), (-0.05, 0.64, 0.64), (0.34, 0.66, 0.66)), high=lambda th: 0.0 * np.asarray(th))]


def astorre_greave():
    cut = carved(0.16, 0.18, 2)
    return G.greave(AR_STONE, lambda c: border(c, 0.045, 0.026, 0.016, "bt")[0] - 0.02 * cut(c), lambda c, h: [(np.maximum(cut(c), G.rim_of(c, 0.045, sides="bt")), AR_GOLD)], ASTORRE.cloth) + [G.knee_guard(AR_IRON, "anvil", 0.26, 0.90, 33, layers=trim(AR_GOLD))]


# ===================================================================================== Fell-Legion (City of Kairos)
FE_BLACK, FE_BONE, FE_EDGE = metal("#2C302E", I.IR, rough=0.40, light="#87958C", dark="#0C0F0E"), Tone("#8E9084", "#D2D4C4", "#363A34", rough=0.5, metal=0.2, streak=0.06, mottle=0.14, shine=0.1, edge=0.6), metal("#5E6A62", A.ST)
FELL = look(FE_BLACK, FE_BLACK, FE_EDGE, cloth("#262D2A"), leather("#1C1F1D"), "lancet", edged(), 6)


def fell_helm():
    """A skull beaten in black iron. Fell-fire burns behind it."""
    teeth = lambda a, z: smooth(0.010, 0.003, np.abs(((a / 0.085) % 1) - 0.5) * 0.085) * (z < -0.33) * (z > -0.50) * (a < 0.36)
    nose = lambda a, z: smooth(0.010, -0.005, np.maximum(a - 0.055 - 0.22 * (-0.17 - z), np.maximum(z + 0.15, -0.27 - z)))
    parts = G.skull(FE_BLACK, lambda c: 0.030 * smooth(0.05, 0.0, np.abs(c.P[..., 0])) + 0.010 * noise(c.x, c.y, 5, 2), [(0.06, 0.70, 0.72), (0.40, 0.72, 0.74), (0.66, 0.63, 0.65), (0.82, 0.36, 0.38), (0.88, 0.004, 0.004)])
    parts += G.face(FE_BONE, ((0.11, -0.085, 0.012), (0.27, -0.050, 0.050), (0.45, 0.005, 0.016)), lambda a, z, c: 0.045 * smooth(0.09, 0.0, np.abs(np.hypot(a - 0.28, z + 0.05) - 0.17)) * (z > -0.10) + 0.040 * smooth(0.07, 0.0, np.hypot((a - 0.44) * 0.6, z + 0.20)) - 0.03 * smooth(0.12, 0.0, np.hypot(a - 0.44, z + 0.38)) + 0.02 * (z < -0.33) * (a < 0.36), lambda a, z: np.maximum(teeth(a, z), np.maximum(nose(a, z), smooth(0.010, 0.003, np.abs(z + 0.41)) * (a < 0.36))), rim=FE_BLACK, nose=0.0)
    parts += [shard(f"Point{t}", round_head(t, 0.725, 0.12), round_head(t, 0.80, 0.12 + h), 0.19, FE_BLACK, (math.sin(rad(t)), -math.cos(rad(t)), 0), thick=0.045, belly=0.3, us=3, vs=(0, 0.4, 0.75, 1), rims="btlr", back=True, layers=lambda c, h_: [(smooth(0.024, 0.014, c.e), FE_EDGE)]) for t, h in ((0, 0.52), (-34, 0.40), (34, 0.40), (-70, 0.46), (70, 0.46), (-108, 0.36), (108, 0.36), (-146, 0.32), (146, 0.32))]
    return parts + [G.ring("Circlet", FE_BLACK, 0.18, 0.05, relief=lambda c: 0.0 * c.x)] + stone(FELL, (0, -0.80, 0.24), (0, -1, 0), 0.07)


def fell_torso():
    """Ribs forged over the breast with green fire between them."""
    def ribs(c):
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        k = (z + 0.26 * x + 0.06) / 0.19
        c.gap = smooth(0.30, 0.18, np.abs((k % 1) - 0.5)) * smooth(0.09, 0.12, x) * smooth(0.64, 0.58, x) * (np.floor(k) >= -1) * (np.floor(k) <= 3) * (c.P[..., 1] < 0)
        return -0.050 * c.gap + 0.03 * smooth(0.09, 0.05, x) * (c.P[..., 1] < 0) + border(c, 0.04, 0.026, 0.014, "bt")[0]
    parts = G.robe(FELL, G.folds(12, 0.04)) + [G.shell(FE_BLACK, ribs, lambda c, h: [(c.gap, A.BLACK), (G.rim_of(c, 0.04, sides="bt"), FE_EDGE)], keel=0.06)]
    for s in (-1, 1):
        for k in range(5):  # the fire itself: thin tinted slips lying in the gaps
            z = (k - 1 + 0.5) * 0.19 - 0.06
            pts = [(s * x, -float(np.interp(x, [0, 0.3, 0.62], [0.735, 0.712, 0.668])) + (0.03 if z > 0.55 else 0) + 0.10 * max(z - 0.45, 0) + 0.10 * max(-z - 0.05, 0), z - 0.26 * x) for x in (0.13, 0.32, 0.56)]
            parts.append(ribbon(f"Fire{s}{k}", pts[::s], 0.050, GEM_DIM, across=(0, 0, 1), us=3, vs=2, rims=""))
    parts += [disc("Heart", (0, -0.78, 0.36), (0, -1, 0), 0.19, [(1, -0.04), (0.96, 0.05), (0.72, 0.055), (0.62, 0.0), (0, 0.0)], FE_BLACK, 8)] + stone(FELL, (0, -0.79, 0.36), (0, -1, 0), 0.105, 1.2)
    parts += [plate(FELL, f"Fauld{t}", [(-1.18, 1.06, 0.70), (-0.84, 1.05, 0.69), (-0.56, 1.02, 0.63)], t, 20, n=5, belly=0.04, layers=trim(FE_EDGE)) for t in (-90, -44, 44, 90)]
    return parts + G.belt(FELL.leather, FE_BONE, segs=6)


def fell_pauldron():
    return [G.arm(FELL.cloth, G.folds(12, 0.04)), G.dome(FE_BLACK, edged(sides="b"), trim(FE_EDGE, "b"))] + G.lames(FE_BLACK, ((-0.30, 0.745, 0.32), (-0.08, 0.755, 0.32), (0.14, 0.745, 0.30)), edged(), trim(FE_EDGE), low=lambda th: -0.09 * np.clip(1 - near(th, 90) / 30, 0, 1)) + [horn(f"Finger{i}", [(0.40, y, 0.76), (0.66, y * 1.15, 0.88), (0.80, y * 1.2, 0.70), (0.83, y * 1.2, 0.50)], 0.058, FE_BONE, 8, 6) for i, y in enumerate((-0.33, -0.11, 0.11, 0.33))]


def fell_bracer():
    return G.low_sleeve(FELL.cloth, G.folds(12, 0.03)) + [G.vambrace(FE_BLACK, edged(), trim(FE_EDGE))] + [horn(f"Bone{i}", [(0.655, y, -0.38), (0.685, y * 0.9, 0.0), (0.68, y, 0.38)], 0.050, FE_BONE, 5, 6) for i, y in enumerate((-0.12, 0.12))]


def fell_greave():
    return G.greave(FE_BLACK, edged(sides="bt"), trim(FE_EDGE, "bt"), FELL.cloth) + [roll(f"KneeRib{s}{i}", [(s * w, -0.60, z + 0.09), (s * w * 0.80, -0.67, z + 0.05), (s * 0.07, -0.72, z - 0.05)], lambda u: 0.050 * (1 - 0.45 * u), FE_BONE, us=6, sides=6) for s in (-1, 1) for i, (z, w) in enumerate(((0.46, 0.40), (0.62, 0.44), (0.78, 0.38)))] + [roll(f"ShinBone{i}", [(x, -0.655, -0.50), (x * 0.8, -0.70, -0.22), (x, -0.665, 0.06)], lambda u: 0.036 + 0.020 * np.abs(2 * u - 1) ** 3, FE_BONE, us=9, sides=6) for i, x in enumerate((-0.10, 0.10))]


# ===================================================================================== Vessina Veil
VE_WINE, VE_BLACK, VE_IRON, VE_LACE = cloth("#5A1C2C"), leather("#241A1E"), metal("#3A363A", I.IR, rough=0.35), cloth("#2A1A22")
VESSINA = look(VE_IRON, VE_IRON, GOLDEN, VE_WINE, VE_BLACK, "arch", edged(), 10)
VE_COAT = H.Pelt(VE_WINE, VE_BLACK, cloth("#B9A68A"), hair("#333"+"333"), hair("#666666"), GOLDEN, ())
GLASS = lambda h: Tone(h, "#F0E0E0", h, rough=0.12, metal=0.0, streak=0.0, mottle=0.12, shine=0.35, edge=0.1)
PANES = (GLASS("#8C1E34"), GLASS("#2E4E86"), GLASS("#B8862E"), GLASS("#3C7A5A"))


def lace(c, size=0.13):
    """0..1 on the threads of black lace."""
    x, y = ((c.x / size) % 1 - 0.5) * size, ((c.y / size) % 1 - 0.5) * size
    net = np.minimum(np.abs(np.abs(x) + np.abs(y) - size * 0.5), np.abs(np.hypot(x, y) - size * 0.22))
    return smooth(0.012, 0.004, net)


def vessina_helm():
    """A courtier's wide hat, and a veil against the sun that shows only the eyes."""
    parts = [H.crown(VE_COAT, VE_WINE, [(0.22, 0.68, 0.70), (0.48, 0.66, 0.68), (0.66, 0.60, 0.62), (0.70, 0.004, 0.004)], lambda c: 0.02 * (noise(c.x, c.y, 1.4, 6) - 0.5)),
             H.brim(VE_COAT, VE_WINE, 1.18, 0.02, 0.24, up=lambda th: 0.30 * A.window(th, -78, 26, 50)), G.ring("HatBand", VE_BLACK, 0.33, 0.055, 0.675)]
    veiled = lambda c: lace(c)
    parts += [limb("Veil", [(-0.62, 0.92, 0.96), (-0.30, 0.82, 0.86), (0.20, 0.72, 0.74)], (50, 310), 2.5, us=19, vs=4, tone=VE_LACE, rims="blr", back=True, thick=0.03, relief=lambda c: 0.035 * np.cos(c.u * 2 * math.pi * 9) + 0.010 * lace(c), layers=lambda c, h: [(0.7 * lace(c), VE_WINE), (smooth(0.05, 0.04, c.eb), GOLDEN)])]
    front = limb("FaceVeil", [(-0.60, 0.74, 0.80), (-0.30, 0.73, 0.775), (-0.13, 0.71, 0.745)], (-66, 66), 2.5, us=11, vs=4, tone=VE_LACE, rims="btlr", back=True, thick=0.03, low=lambda th: 0.16 * near(th, 0) / 66, bulge=lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: 0.022 * np.cos(c.u * 2 * math.pi * 5) + 0.010 * veiled(c), layers=lambda c, h: [(0.7 * veiled(c), VE_WINE), (smooth(0.034, 0.026, np.minimum(c.eb, c.et)), GOLDEN)])
    parts += A.visor(front)
    # a glass rose on the band and two long feathers
    parts += [disc("Rose", (-0.40, -0.66, 0.40), (-0.5, -0.85, 0.1), 0.15, [(1, -0.02), (0.9, 0.04), (0.5, 0.07), (0, 0.05)], PANES[0], 10, relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 5 + c.v * 5)))] + stone(VESSINA, (-0.44, -0.73, 0.41), (-0.5, -0.85, 0.1), 0.05)
    parts += [shard(f"Feather{i}", (-0.52, -0.40 + 0.1 * i, 0.40), (-0.86 + 0.16 * i, 0.72, 0.72 + 0.10 * i), 0.24, VE_BLACK if i else VE_WINE, (-1, 0, 0.4), thick=0.03, belly=0.6, us=5, vs=(0, 0.25, 0.5, 0.75, 1), curl=0.10, rims="btlr", back=True, relief=lambda c: 0.014 * np.abs(np.sin((c.v * 16 + np.abs(c.u - 0.5) * 5) * math.pi))) for i in range(2)]
    return parts


def glass_window(name, at, r):
    """A pane of house glass in black iron: a rose of coloured lights."""
    lead = lambda c: np.maximum(smooth(0.014, 0.006, (0.5 - np.abs(((c.u * 8) % 1) - 0.5)) * 2 * math.pi * r * (1 - c.v) / 8), smooth(0.016, 0.006, np.abs(c.v - 0.50) * r))
    cell = lambda c: np.floor(c.u * 8).astype(int)
    return [disc(name, at, (0, -1, 0), r, [(1, 0.0), (0.98, 0.012), (0.5, 0.035), (0, 0.045)], PANES[0], 16, relief=lambda c: 0.014 * lead(c), layers=lambda c, h: [(((cell(c) + (c.v > 0.5)) % 4 == k) * 1.0, PANES[k]) for k in (1, 2, 3)] + [(lead(c), VE_IRON)])] + ringed(name + "Frame", VE_IRON, r * 1.16, r * 0.94, (at[0], at[1] - 0.015, at[2]), 25, lambda c: border(c, 0.018, 0.012, 0.008, "bt")[0])[:1]


def vessina_torso():
    parts = [H.core(VE_COAT, "double")] + H.lapels(VE_COAT, 0.10) + H.buttons(VE_COAT, (-0.30, 0.30), (-0.08, -0.24, -0.40), 0.045)
    parts += [limb("Ruffle", [(0.74, 0.70, 0.58), (0.86, 0.80, 0.68), (0.96, 0.72, 0.68)], (18, 342), 3, us=33, vs=3, tone=VE_COAT.lining, rims="tb", back=True, thick=0.03, bulge=lambda th, z: 0.045 * np.where(np.round((np.asarray(th) - 18) / 324 * 32).astype(int) % 2, 1, -1), relief=lambda c: 0.012 * np.sin(c.y * 40))]
    parts += [ribbon("Jabot", [(0.0, -0.70, 0.70), (0.01, -0.80, 0.52), (-0.01, -0.77, 0.24)], lambda u: 0.14 + 0.18 * u, VE_COAT.lining, across=(1, 0, 0), us=7, vs=5, bow=0.05, thick=0.03, rims="btlr", back=True, flip=True, relief=lambda c: 0.030 * np.cos(c.v * 2 * math.pi * 2.5))]
    parts += glass_window("HouseGlass", (0.42, -0.70, 0.24), 0.25)
    chain = [(0.40, -0.75, 0.50), (0.16, -0.77, 0.36), (-0.16, -0.76, 0.34), (-0.52, -0.70, 0.52)]
    parts.append(roll("Chain", chain, 0.020, GOLDEN, us=13, sides=5, relief=lambda c: 0.010 * np.sin(c.y * 70)))
    parts += stone(VESSINA, (0.0, -0.80, 0.62), (0, -1, 0), 0.075)
    corset = limb("Corset", [(-0.74, 1.01, 0.60), (-0.52, 0.985, 0.60), (-0.26, 1.0, 0.62)], FULL, 6, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=3, tone=VE_BLACK, rims="bt", thick=0.035, high=lambda th: -0.10 * np.clip(1 - near(th, 0) / 30, 0, 1), relief=lambda c: 0.022 * np.abs(np.cos(c.u * math.pi * 24)) + border(c, 0.024, 0.014, 0.010, "bt")[0], layers=trim(GOLDEN, "bt", 0.024))
    return parts + [corset]


def vessina_pauldron():
    puff = limb("Puff", [(-0.36, 0.60, 0.60), (-0.10, 0.76, 0.75), (0.30, 0.79, 0.775), (0.62, 0.66, 0.66), (0.82, 0.32, 0.32), (0.86, 0.004, 0.004)], FULL, 3.0, us=17, vs=6, tone=VE_WINE, rims="b", back=True, thick=0.04, low=lambda th: 0.16 * A.window(th, -90, 38, 24), bulge=lambda th, z: -0.10 * A.window(th, -90, 38, 24) * smooth(0.80, 0.55, z),
                relief=lambda c: 0.045 * np.abs(np.cos(c.u * math.pi * 9)) ** 0.7 * smooth(1.0, 0.75, c.v), layers=lambda c, h: [(smooth(0.020, 0.008, h) * smooth(0.88, 0.72, c.v), VE_COAT.lining)])
    return [H.arm(VE_COAT), puff, limb("Band", [(-0.44, 0.61, 0.61), (-0.38, 0.625, 0.625), (-0.32, 0.61, 0.61)], FULL, 5, us=A.BOX, vs=3, tone=GOLDEN, rims="bt", thick=0.03)]


def vessina_bracer():
    ruffle = limb("Ruffle", [(-0.56, 0.74, 0.74), (-0.42, 0.66, 0.66), (-0.30, 0.61, 0.61)], FULL, 4.5, us=33, vs=3, tone=VE_COAT.lining, rims="b", back=True, thick=0.03, bulge=lambda th, z: 0.035 * np.where(np.round((np.asarray(th) + 180) / 360 * 32).astype(int) % 2, 1, -1), relief=lambda c: 0.012 * np.sin(c.y * 40))
    cuff = limb("Cuff", [(-0.36, 0.625, 0.625), (-0.10, 0.65, 0.65), (0.10, 0.68, 0.68)], FULL, 5.5, us=A.BOX, vs=3, tone=VE_BLACK, rims="bt", back=True, thick=0.035, high=lambda th: 0.12 * A.window(th, 90, 10, 40), relief=lambda c: border(c, 0.03, 0.016, 0.012, "bt")[0], layers=trim(GOLDEN, "bt", 0.03))
    return H.cuffed(VE_COAT, 0.0001)[:2] + [ruffle, cuff] + [disc(f"Stud{i}", (0.665 + 0.01 * i, 0, -0.24 + 0.13 * i), (1, 0, 0), 0.04, [(1, 0), (0.9, 0.025), (0, 0.035)], GOLDEN, 8) for i in range(3)]


# ===================================================================================== Arrendell Grownwood
AD_WOOD, AD_PALE, AD_LEAF, AD_MOSS = Tone("#5E4430", "#A88460", "#241710", rough=0.8, metal=0.0, streak=0.14, mottle=0.14, shine=0.04, edge=0.6), Tone("#8E7048", "#CDB07C", "#3E2C18", rough=0.75, metal=0.0, streak=0.12, mottle=0.12, shine=0.05, edge=0.5), Tone("#5A7F36", "#A8CC70", "#22361A", rough=0.65, metal=0.0, streak=0.0, mottle=0.14, shine=0.05, edge=0.4), Tone("#54702E", "#9ABF58", "#1E2C12", rough=0.95, metal=0.0, streak=0.0, mottle=0.3, shine=0, edge=0.3)


def grain(c):
    """Living wood: long grain that bends round knots."""
    y = c.y * 0.35 + 0.05 * noise(c.x, c.y * 0.4, 2.2, 5)
    x = c.x
    for kx, ky in ((-0.22, 0.30), (0.26, 0.62)):
        px, py = x - kx * c.width, c.y - ky * c.height
        x = x + 0.06 * px / (0.10 + 8 * (px * px + py * py))
    return 0.011 * smooth(0.25, 0.85, noise(c.x * 1.4, c.y * 0.5, 2.6, 12)) * np.sin((x + y * 0.5) * 30 + 11.0 * noise(c.x * 0.7, c.y * 0.25, 2.2, 6)) * smooth(0.0, 0.04, c.e) + 0.012 * noise(c.x, c.y * 0.3, 6, 2)


mossy = lambda c, h: [(0.95 * smooth(0.35, 0.75, noise(c.x, c.y, 2.0, 21) + 0.9 * smooth(0.12, 0.0, c.et) - 0.35), AD_MOSS)]
ARRENDELL = look(AD_WOOD, AD_PALE, AD_PALE, cloth("#46552E"), leather("#4A3826"), "leaf", lambda c: grain(c) + border(c, 0.04, 0.018, 0.018)[0], 8, layers=mossy)


def leaf(name, at, tip, width, out, tone=AD_LEAF):
    return shard(name, at, tip, width, tone, out, thick=0.03, belly=0.42, us=5, vs=(0, 0.25, 0.5, 0.75, 1), curl=0.06, rims="btlr", back=True, relief=lambda c: 0.014 * np.abs(np.sin((c.v * 7 + np.abs(c.u - 0.5) * 5) * math.pi)) - 0.016 * smooth(0.03, 0.0, np.abs(c.u - 0.5)))


def branch(name, path, r, tone=AD_WOOD, us=9):
    return horn(name, path, r, tone, us, 7, relief=lambda c: 0.16 * r * np.sin(c.y * 40 + 4 * np.sin(c.u * 2 * math.pi)))


def arrendell_helm():
    """A face the tree grew by itself, crowned with its own young branches."""
    whorls = lambda a, z: smooth(0.010, 0.004, np.min([np.abs(np.hypot((a - 0.28) * 0.9, z + 0.045) - r - 0.012 * np.sin(9 * np.arctan2(z + 0.045, a - 0.28))) for r in (0.15, 0.20, 0.26, 0.33)], axis=0)) * (a > 0.05) + smooth(0.012, 0.004, np.abs(z + 0.45 - 0.05 * np.sin(a * 8))) * (a < 0.20)
    parts = G.skull(AD_WOOD, grain, layers=mossy) + G.face(AD_PALE, ((0.12, -0.055, 0.018), (0.28, -0.050, 0.036), (0.45, -0.020, 0.016)), lambda a, z, c: 0.008 * np.sin(a * 60 + z * 8), whorls, shade(AD_WOOD, 0.4), rim=AD_WOOD, nose=0.05)
    for s in (-1, 1):
        parts += [branch(f"Bough{s}", [(s * 0.46, -0.36, 0.50), (s * 0.70, -0.22, 0.74), (s * 0.74, 0.04, 1.00), (s * 0.92, 0.14, 1.22)], 0.080), branch(f"Twig{s}0", [(s * 0.69, -0.20, 0.74), (s * 0.90, -0.24, 0.86), (s * 1.02, -0.20, 1.02)], 0.045), branch(f"Twig{s}1", [(s * 0.74, 0.02, 0.98), (s * 0.62, 0.14, 1.16), (s * 0.64, 0.22, 1.28)], 0.040)]
        parts += [leaf(f"Leaf{s}{i}", a, b, 0.17, (s * 0.3, -1, 0.3), AD_LEAF) for i, (a, b) in enumerate((((s * 1.01, -0.20, 1.00), (s * 1.16, -0.24, 1.18)), ((s * 0.90, 0.13, 1.18), (s * 1.10, 0.10, 1.30)), ((s * 0.86, -0.22, 0.83), (s * 1.06, -0.28, 0.78)), ((s * 0.72, -0.02, 0.92), (s * 0.90, -0.12, 0.98)), ((s * 0.64, 0.20, 1.24), (s * 0.50, 0.14, 1.40))))]
    parts += [leaf(f"Wreath{i}", round_head(t, 0.72, 0.18), round_head(t + 16, 0.82, 0.38 - 0.10 * (i % 2)), 0.20, (math.sin(rad(t)), -math.cos(rad(t)), 0.4)) for i, t in enumerate(range(-168, 180, 24))]
    return parts + stone(ARRENDELL, (0, -0.80, 0.24), (0, -1, 0.05), 0.085)


def arrendell_torso():
    """Grown plates lapping down the chest like shelf fungus, roots gripping the sides."""
    parts = G.robe(ARRENDELL, G.folds(12, 0.04)) + [G.shell(AD_WOOD, lambda c: grain(c) + border(c, 0.04, 0.018, 0.018, "bt")[0], mossy, keel=0.06, low=lambda th: -0.08 * np.abs(np.sin(np.radians(th) * 2.5)))]
    for i, (z, half) in enumerate(((0.34, 47), (0.06, 41), (-0.22, 34))):
        for side in (0, 180):
            parts.append(limb(f"Shelf{i}{side}", [(z - 0.16, 1.0, 0.76 - 0.01 * i), (z, 1.01, 0.755 - 0.01 * i), (z + 0.28, 1.0, 0.69)], (side - half, side + half), 5, us=9, vs=3, tone=AD_WOOD if i % 2 else AD_PALE, rims="blr", back=True, thick=0.06, sides=lambda v, half=half: half * 0.35 * (1 - v) ** 2, relief=lambda c: grain(c) + 0.02 * np.sin(c.y * 40) * smooth(0.14, 0.05, c.eb), layers=mossy))
    for s in (-1, 1):
        parts += [branch(f"Root{s}{i}", [(s * 0.98, 0.10, z + 0.10), (s * 1.02, -0.36, z), (s * 0.70, -0.76, z - 0.10), (s * 0.42, -0.80, z - 0.05), (s * 0.24, -0.80, z - 0.14)], 0.062, AD_PALE, 11) for i, z in enumerate((0.52, 0.10, -0.26))]
    parts += [disc("Knot", (0, -0.79, 0.26), (0, -1, 0), 0.22, [(1, -0.05), (0.92, 0.05), (0.72, 0.06), (0.55, 0.0), (0, 0.0)], AD_PALE, 11, edge=lambda d: 1 + 0.10 * np.sin(np.radians(d) * 3), relief=lambda c: 0.014 * np.sin(c.v * 40 + np.sin(c.u * 12)))] + stone(ARRENDELL, (0, -0.79, 0.26), (0, -1, 0), 0.115, 1.2)
    parts += [leaf(f"Sprig{i}", a, b, w, (0, -1, 0.2)) for i, (a, b, w) in enumerate((((-0.60, -0.76, 0.56), (-0.40, -0.84, 0.72), 0.20), ((-0.62, -0.76, 0.54), (-0.84, -0.74, 0.64), 0.18), ((0.50, -0.79, -0.06), (0.70, -0.82, 0.06), 0.16), ((0.48, -0.79, -0.08), (0.58, -0.84, -0.26), 0.15)))]
    parts += [plate(ARRENDELL, f"Hip{t}", [(-1.18, 1.06, 0.70), (-0.84, 1.05, 0.69), (-0.56, 1.02, 0.63)], t, 22, n=5, belly=0.05, tone=AD_LEAF if t in (-40, 40, 180) else AD_WOOD, relief=L.C_vein, layers=None) for t in (-140, -90, -40, 40, 90, 140, 180)]
    return parts + G.belt(AD_PALE, AD_PALE, relief=lambda c: 0.024 * np.sin(c.x * 26 + c.v * 6), clasp=False)


def arrendell_pauldron():
    parts = [G.arm(ARRENDELL.cloth, G.folds(12, 0.04)), G.dome(AD_WOOD, grain, mossy)]
    for i, (z, r, h) in enumerate(((-0.30, 0.775, 0.36), (0.02, 0.785, 0.36), (0.34, 0.74, 0.34))):
        parts.append(limb(f"Shelf{i}", [(z, r + 0.02, r + 0.01), (z + 0.10, r + 0.02, r + 0.01), (z + h, r - 0.10, r - 0.11)], (4 + 6 * i, 176 - 6 * i), 3.0, us=11, vs=3, tone=AD_PALE if i % 2 else AD_WOOD, rims="blr", back=True, thick=0.06, sides=lambda v: 26 * (1 - v) ** 2, relief=lambda c: grain(c) + 0.02 * np.sin(c.y * 40) * smooth(0.14, 0.05, c.eb), layers=mossy))
    parts += [branch("Bough", [(0.40, 0.10, 0.76), (0.56, 0.16, 0.94), (0.58, 0.30, 1.14)], 0.060)] + [leaf(f"Leaf{i}", a, b, 0.20, (0.5, -0.4, 1)) for i, (a, b) in enumerate((((0.56, 0.28, 1.10), (0.72, 0.20, 1.26)), ((0.54, 0.16, 0.92), (0.76, 0.04, 1.02)), ((0.50, 0.14, 0.88), (0.40, 0.36, 1.02)), ((0.50, -0.20, 0.74), (0.72, -0.36, 0.86))))]
    return parts


def arrendell_bracer():
    vine = [(0.62 * math.sin(rad(t)) * 1.06, -0.62 * math.cos(rad(t)) * 1.06, -0.40 + 0.80 * k / 8) for k, t in enumerate(range(-150, 215, 45))]
    guard = plate(ARRENDELL, "Guard", [(-0.42, 0.61, 0.61), (0.0, 0.64, 0.64), (0.50, 0.63, 0.63)], 90, 58, n=5, us=9, belly=0.04)
    return G.low_sleeve(ARRENDELL.cloth, G.folds(12, 0.03)) + [guard] + [roll(f"Vine{i}", [(0.40, -0.63, z), (0.66, -0.42, z + 0.06), (0.71, 0, z + 0.10), (0.66, 0.42, z + 0.14), (0.40, 0.63, z + 0.20)], 0.032, AD_PALE, us=9, sides=6, relief=lambda c: 0.006 * np.sin(c.y * 50)) for i, z in enumerate((-0.34, 0.06))] + [leaf("VineLeaf", (0.70, -0.10, -0.24), (0.76, -0.30, -0.10), 0.15, (1, 0, 0))]


def arrendell_greave():
    return G.wraps(shade(ARRENDELL.leather, 0.9), ARRENDELL.cloth) + [plate(ARRENDELL, "Shin", [(-0.54, 0.60, 0.63), (0.0, 0.605, 0.65), (0.94, 0.585, 0.62)], 0, 33, "lancet", n=4.5, us=7, belly=0.07), roll("Vine", [(0.40, -0.60, -0.44), (0.10, -0.76, -0.20), (-0.30, -0.70, 0.04), (-0.06, -0.78, 0.30), (0.26, -0.72, 0.50)], 0.028, AD_PALE, us=10, sides=6)]


# ===================================================================================== Aesir Runescale
AE_BRONZE, AE_STEEL, AE_BLUE = metal("#A8743A", N.GO, light="#F0C27A", dark="#3E2410"), metal("#6A7078", A.ST), cloth("#2E3E5E")
AESIR = look(AE_BRONZE, AE_STEEL, AE_BRONZE, AE_BLUE, leather("#4A3222"), "shield", edged(), 8)
AE_FUR = H.Pelt(leather("#4A3222"), leather("#3A281C"), AE_BLUE, hair("#6E6254"), hair("#D8CEBC"), AE_BRONZE, ())


def runescale(c):
    c.s = shingle(c, 0.23, 0.115)
    k = 0.5
    y, x = c.y / 0.23 + k, c.x / 0.23 + k
    lx, ly = (x % 1) - 0.5, (y % 1)
    mark = np.minimum(np.maximum(np.abs(lx) - 0.02, np.abs(ly - 0.52) - 0.20), np.abs(np.abs(lx) - (0.72 - ly) * 0.8) + 9.0 * ((ly < 0.5) | (ly > 0.72)))
    c.mark = smooth(0.05, 0.01, mark) * ((np.floor(x) * 3 + np.floor(y) * 5) % 4 == 0)
    return 0.050 * c.s - 0.012 * c.mark


def feather_wing(name, s, at, count=5, long=0.70, tone=AE_BRONZE):
    """A wing of bronze feathers, swept back and up."""
    x, y, z = at
    return [shard(f"{name}{s}{i}", (x, y + 0.03 * i, z - 0.05 * i), (x + s * (0.20 - 0.02 * i), y + long * (0.70 + 0.10 * i), z + long * (0.86 - 0.20 * i)), 0.19, tone, (s, -0.25, 0), thick=0.035, belly=0.55, us=3, vs=(0, 0.3, 0.65, 0.9, 1), blunt=0.25, rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin((c.v * 14 + np.abs(c.u - 0.5) * 4) * math.pi))) for i in range(count)]


def aesir_helm():
    """The winged helm: bronze goggles of a brow, a nose guard, mail falling to the neck."""
    parts = [limb("Skull", [(0.10, 0.70, 0.72), (0.40, 0.70, 0.72), (0.64, 0.58, 0.60), (0.80, 0.32, 0.34), (0.86, 0.004, 0.004)], FULL, 2.6, us=15, vs=5, tone=AE_STEEL, rims="b", thick=0.045, relief=lambda c: 0.008 * noise(c.x, c.y, 6, 3))]
    rows = [(0.12, 0.72, 0.74), (0.40, 0.722, 0.742), (0.64, 0.602, 0.622), (0.80, 0.342, 0.362), (0.875, 0.003, 0.003)]
    parts += [limb(f"Strap{t}", rows, (t - 13, t + 13), 2.6, us=5, vs=5, tone=AE_BRONZE, rims="lr", thick=0.045, relief=lambda c: border(c, 0.022, 0.012, 0.008, "lr")[0] - 0.014 * runes(c, 0.16, 0.13, 1), layers=lambda c, h: [(runes(c, 0.16, 0.13, 1), A.BLACK)]) for t in (0, 90, 180, 270)]
    band = lambda c: runes(c, 0.035, 0.10, 6)
    parts += [limb("Brow", [(0.10, 0.725, 0.75), (0.16, 0.745, 0.77), (0.24, 0.745, 0.77), (0.29, 0.725, 0.75)], FULL, 2.6, us=17, vs=4, tone=AE_BRONZE, rims="bt", thick=0.045, relief=lambda c: 0.012 * smooth(0.028, 0.022, np.minimum(c.eb, c.et)) - 0.014 * band(c), layers=lambda c, h: [(band(c), A.BLACK)])]
    spect = lambda a, z: np.hypot(a - 0.27, (z + 0.05 - 0.18 * (a - 0.27)) * 1.75) - 0.205

    def goggle(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.hole = smooth(0.0, -0.012, spect(a, z) + 0.055)
        return ridge(spect(a, z) + 0.022, 0.030, 0.020) - 0.02 * c.hole
    guard = limb("Spectacles", [(-0.30, 0.71, 0.77), (-0.05, 0.725, 0.79), (0.14, 0.72, 0.765)], (-52, 52), 2.5, us=[-52, -40, -26, -12, 0, 12, 26, 40, 52], vs=5, tone=AE_BRONZE, rims="btlr", thick=0.045, low=lambda th: 0.10 * np.clip(1 - near(th, 0) / 12, 0, 1) - 0.20 * np.clip(1 - near(th, 0) / 7, 0, 1), relief=goggle, layers=lambda c, h: [(c.hole, A.BLACK)])
    eyes = [ribbon(f"Eye{s}", [(s * x, y, -0.045 + 0.02 * k) for k, (x, y) in enumerate(((0.17, -0.795), (0.27, -0.76), (0.37, -0.705)))][::s], 0.060, GEM_DIM, us=3, vs=2, rims="") for s in (-1, 1)]
    parts += A.visor(guard, *eyes)
    parts += [limb("Mail", [(-0.50, 0.78, 0.82), (-0.28, 0.735, 0.77), (0.14, 0.70, 0.72)], (48, 312), 2.6, us=15, vs=4, tone=AE_STEEL, rims="blr", back=True, thick=0.035, relief=lambda c: 0.024 * shingle(c, 0.085, 0.045))]
    return parts + [q for s in (-1, 1) for q in feather_wing("Wing", s, (s * 0.74, -0.28, 0.26))] + stone(AESIR, (0, -0.80, 0.195), (0, -1, 0), 0.065)


def aesir_torso():
    parts = G.robe(AESIR) + [G.shell(AE_BRONZE, lambda c: runescale(c) + border(c, 0.045, 0.026, 0.014, "bt")[0], lambda c, h: [(0.6 * smooth(0.45, 0.15, c.s), metal("#3E2410", N.GO)), (c.mark, A.BLACK)])]
    parts += [H.pelt("Ruff", [(0.40, 1.06, 0.72), (0.66, 1.04, 0.74), (0.86, 0.90, 0.77), (0.98, 0.80, 0.75)], (30, 330), AE_FUR, us=33, n=4.0, ragged=0.12, size=0.28)]
    parts += [L.disc(f"Clasp{s}", (s * 0.52, -0.80, 0.56), (s * 0.1, -1, 0.1), 0.15, [(1, -0.04), (0.95, 0.04), (0.72, 0.045), (0.62, 0.01), (0, 0.05)], AE_BRONZE, 10, relief=lambda c: 0.012 * np.sin(c.u * 2 * math.pi * 8) * (c.v < 0.4)) for s in (-1, 1)]
    parts.append(roll("ClaspChain", [(-0.48, -0.83, 0.54), (-0.22, -0.86, 0.42), (0, -0.87, 0.39), (0.22, -0.86, 0.42), (0.48, -0.83, 0.54)], 0.024, AE_BRONZE, us=13, sides=5, relief=lambda c: 0.011 * np.sin(c.y * 70)))
    parts += [disc("SunWheel", (0, -0.78, 0.12), (0, -1, 0), 0.27, [(1, -0.04), (0.97, 0.045), (0.78, 0.05), (0.72, 0.02), (0, 0.03)], AE_BRONZE, 16, relief=lambda c: 0.030 * smooth(0.030, 0.018, np.abs(((c.u * 8) % 1) - 0.5) * 2 * math.pi * 0.27 * (1 - c.v) / 8) * (c.v > 0.26))] + stone(AESIR, (0, -0.81, 0.12), (0, -1, 0), 0.10, 1.2)
    parts += [limb("ScaleSkirt", [(-1.16, 1.07, 0.70), (-0.80, 1.05, 0.68), (-0.56, 1.02, 0.63)], FULL, 5, us=25, vs=3, tone=AE_BRONZE, rims="b", back=True, thick=0.045, low=lambda th: np.where(np.round((np.asarray(th) + 180) / 360 * 24).astype(int) % 2, -0.08, 0.0), relief=runescale, layers=lambda c, h: [(0.6 * smooth(0.45, 0.15, c.s), metal("#3E2410", N.GO)), (c.mark, A.BLACK)])]
    return parts + G.belt(AESIR.leather, AE_BRONZE)


def aesir_pauldron():
    return [G.arm(AE_BLUE), G.dome(AE_BRONZE, runescale, lambda c, h: [(0.6 * smooth(0.45, 0.15, c.s), metal("#3E2410", N.GO))], [(-0.16, 0.735, 0.72), (0.40, 0.72, 0.705), (0.66, 0.58, 0.58), (0.81, 0.29, 0.29), (0.845, 0.004, 0.004)]),
            H.pelt("ShoulderFur", [(0.22, 0.76, 0.75), (0.42, 0.77, 0.76), (0.64, 0.64, 0.63), (0.83, 0.35, 0.35), (0.90, 0.004, 0.004)], FULL, AE_FUR, us=25, n=3.2, ragged=0.10, size=0.28, low=G.INNER)]


def aesir_bracer():
    cut = lambda c: runes(c, 0.36, 0.17, 3)
    return G.low_sleeve(AE_BLUE) + [G.vambrace(AE_BRONZE, lambda c: edged()(c) - 0.016 * cut(c), lambda c, h: [(cut(c), A.BLACK)]), H.pelt("CuffFur", [(0.26, 0.655, 0.655), (0.38, 0.685, 0.685), (0.50, 0.64, 0.64)], FULL, AE_FUR, us=25, n=4.5, ragged=0.06, size=0.20)]


def aesir_greave():
    cut = lambda c: runes(c, 0.44, 0.17, 5)
    return G.greave(AE_BRONZE, lambda c: edged(sides="bt")(c) - 0.016 * cut(c), lambda c, h: [(cut(c), A.BLACK)], AE_BLUE) + [plate(AESIR, "Knee", [(0.40, 0.58, 0.62), (0.66, 0.585, 0.63), (0.92, 0.565, 0.60)], 0, 30, "shield", AE_STEEL, n=4.5, us=7, belly=0.02)] + [H.pelt("BootFur", [(-0.60, 0.665, 0.70), (-0.46, 0.675, 0.71), (-0.34, 0.62, 0.65)], FULL, AE_FUR, us=25, n=4.5, ragged=0.06, size=0.20)]


# ===================================================================================== Auramvale Gladiator
GD_BRONZE, GD_RED, GD_LEATHER = metal("#A47A40", N.GO, light="#F2D090", dark="#3C260E"), cloth("#8A2A22"), leather("#6A4026")
GLADIATOR = look(GD_BRONZE, GD_BRONZE, GOLDEN, GD_RED, GD_LEATHER, "arch", edged(), 12)


def gladiator_helm():
    """The great crested helm of the sand: a wide brim, a grille, a red comb of horsehair."""
    parts = [limb("Skull", [(0.10, 0.70, 0.72), (0.42, 0.70, 0.72), (0.66, 0.57, 0.59), (0.81, 0.31, 0.33), (0.86, 0.004, 0.004)], FULL, 2.5, us=15, vs=5, tone=GD_BRONZE, rims="b", thick=0.045, relief=lambda c: 0.022 * smooth(0.020, 0.0, np.abs(np.hypot(near(heading(c), 0) * 0.0125 - 0.60, c.P[..., 2] - 0.45) - 0.14))),
             limb("Brim", [(0.13, 1.02, 1.08), (0.19, 0.88, 0.92), (0.27, 0.70, 0.72)], FULL, 2.2, us=19, vs=3, tone=GD_BRONZE, rims="b", back=True, thick=0.045, low=lambda th: 0.10 * A.window(th, 180, 60, 50) * -1.6 + 0.05 * np.clip(1 - near(th, 0) / 50, 0, 1), relief=lambda c: border(c, 0.045, 0.024, 0.014, "b")[0], layers=trim(GOLDEN, "b", 0.045)),
             limb("Nape", [(-0.58, 0.80, 0.84), (-0.28, 0.73, 0.76), (0.14, 0.70, 0.72)], (56, 304), 2.6, us=13, vs=4, tone=GD_BRONZE, rims="blr", back=True, thick=0.045, relief=edged())]
    holes = lambda a, z: smooth(0.034, 0.028, np.hypot(((a / 0.095) % 1 - 0.5) * 0.095, (((z + 0.52) / 0.095) % 1 - 0.5) * 0.095)) * (z < 0.08) * (z > -0.26) * (a > 0.045) * (a < 0.50)
    face = G.face(GD_BRONZE, EYES_NONE, lambda a, z, c: 0.030 * smooth(0.03, 0.0, np.abs(a - 0.0)) + 0.024 * smooth(0.022, 0.0, np.abs(z + 0.30)) - 0.02 * holes(a, z) + 0.028 * smooth(0.10, 0.0, np.hypot(a - 0.30, z + 0.42)), holes, rim=GOLDEN, nose=0.0, lit=None, lip=0.0)
    parts += face
    rail = K.PchipInterpolator(np.linspace(0, 1, 6), np.array([(0, -0.74, 0.46), (0, -0.54, 0.70), (0, -0.08, 0.88), (0, 0.38, 0.80), (0, 0.64, 0.52), (0, 0.74, 0.22)]))
    parts.append(roll("CombBase", [tuple(rail(k)) for k in np.linspace(0, 1, 11)], 0.085, GOLDEN, us=13, sides=6, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 16))))
    long = (0.34, 0.41, 0.31, 0.38, 0.43, 0.33, 0.40, 0.30)
    for i in range(16):  # red feathers in two leaning rows, no two neighbours of one length
        for s in (-1, 1):
            k = 0.03 + 0.060 * i + 0.030 * (s > 0)
            q, along = rail(k), rail.derivative()(k)
            along = along / np.linalg.norm(along)
            up = np.cross((1, 0, 0), along)
            up = up if up @ (q - np.array((0, 0, 0.2))) > 0 else -up
            tip = q + up * long[(i * 3 + (s > 0) * 2) % 8] * (0.72 + 0.28 * math.sin(math.pi * min(k, 1))) + along * 0.16 + np.array((s * (0.05, 0.12, 0.08)[i % 3], 0, 0))
            parts.append(shard(f"Plume{i}{s}", tuple(q + (s * 0.03, 0, 0)), tuple(tip), 0.170, GD_RED, (s, 0, 0.15), thick=0.024, belly=0.6, us=3, vs=(0, 0.35, 0.75, 1), blunt=0.25, rims="", back=True, relief=lambda c: 0.012 * np.abs(np.sin((c.v * 9 + np.abs(c.u - 0.5) * 5) * math.pi)), layers=lambda c, h: [(0.7 * smooth(0.05, 0.02, np.abs(c.u - 0.5)), shade(GD_RED, 0.5)), (0.55 * smooth(0.82, 0.96, c.v), shade(GD_RED, 1.5))]))
    return parts + stone(GLADIATOR, (0, -0.76, 0.40), (0, -1, 0.15), 0.075)


EYES_NONE = ((0.30, -2.0, 0.001), (0.31, -2.0, 0.001), (0.32, -2.0, 0.001))  # the grille is the sight: no slit


def gladiator_torso():
    """A muscled bronze breast over red cloth, straps crossing at a gold boss, the golden road round the belt."""
    def muscles(c):
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        front = c.P[..., 1] < 0
        chest = 0.030 * smooth(0.02, 0.10, x) * smooth(0.02, 0.10, z + 0.10 * np.clip(x - 0.3, -0.3, 0.4)) * smooth(0.66, 0.52, z)
        belly = 0.026 * np.abs(np.cos((z + 0.02) * math.pi / 0.18)) ** 0.6 * smooth(0.34, 0.28, x) * smooth(0.02, -0.04, z) * smooth(0.0, 0.05, x)
        return front * (chest + belly) + (~front) * (0.030 * smooth(0.40, 0.0, np.abs(x - 0.40)) * smooth(-0.3, 0.2, z)) + border(c, 0.045, 0.026, 0.014, "bt")[0]
    parts = G.robe(GLADIATOR, G.folds(14, 0.04)) + [G.shell(GD_BRONZE, muscles, trim(GOLDEN, "bt", 0.045), keel=0.0)]
    for s in (-1, 1):
        parts.append(ribbon(f"Cross{s}", [(s * 0.66, 0.40, 0.88), (s * 0.68, -0.10, 0.90), (s * 0.64, -0.60, 0.76), (s * 0.38, -0.765, 0.46), (0, -0.79, 0.14), (-s * 0.44, -0.755, -0.26), (-s * 0.80, -0.62, -0.54)], 0.15, GD_LEATHER, across=(0.72, 0, -s * 0.70), us=11, vs=2, thick=0.035, rims="bt", back=True, flip=False, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006) + rivets((c.x % 0.22) - 0.11, c.y - c.height / 2, [(0, 0)], 0.026, 0.018), layers=lambda c, h: [(np.hypot((c.x % 0.22) - 0.11, c.y - c.height / 2) < 0.028, GOLDEN)]))
    parts += [disc("Boss", (0, -0.825, 0.14), (0, -1, 0), 0.23, [(1, -0.04), (0.96, 0.045), (0.74, 0.055), (0.66, 0.025), (0, 0.06)], GOLDEN, 14, relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 14)) * (c.v > 0.30))] + stone(GLADIATOR, (0, -0.875, 0.14), (0, -1, 0), 0.085)
    road = lambda c: smooth(0.012, 0.005, np.minimum(np.abs(((c.y / 0.085) % 1) - 0.5) * 0.085, np.abs(((c.x / 0.15 + 0.5 * np.floor(c.y / 0.085 + 0.5)) % 1) - 0.5) * 0.15))
    parts += [limb("RoadBelt", [(-0.78, 1.02, 0.63), (-0.64, 1.04, 0.665), (-0.44, 1.02, 0.63)], FULL, 5, us=17, vs=3, tone=GOLDEN, rims="bt", thick=0.045, relief=lambda c: border(c, 0.03, 0.02, 0.012, "bt")[0] - 0.012 * road(c), layers=lambda c, h: [(0.8 * road(c), A.BLACK)])]
    parts += [limb(f"Pteruge{t}", [(-1.20, 1.09, 0.72), (-0.98, 1.08, 0.71), (-0.70, 1.03, 0.65)], (t - 8.5, t + 8.5), 5, us=3, vs=3, tone=GD_LEATHER, rims="blr", back=True, thick=0.035, relief=lambda c: border(c, 0.020, 0.010, 0.008, "blr")[0], layers=lambda c, h: [(smooth(0.075, 0.068, c.eb), GOLDEN)]) for t in range(-170, 180, 20)]
    return parts


def gladiator_pauldron(left=False):
    """The left is the fighting arm: a shoulder guard and lames down to the elbow. The right wears a strap and a disc."""
    if left:
        guard = limb("Galerus", [(0.30, 0.79, 0.77), (0.62, 0.78, 0.76), (0.86, 0.73, 0.71), (0.98, 0.75, 0.73)], (6, 174), 3.0, us=11, vs=4, tone=GD_BRONZE, rims="btlr", back=True, thick=0.05, relief=lambda c: border(c, 0.045, 0.026, 0.014)[0] + 0.030 * smooth(0.03, 0.0, np.abs(np.hypot(c.x, (c.y - c.height * 0.52)) - 0.20)), layers=trim(GOLDEN, wide=0.045))
        return [G.arm(GD_RED, G.folds(12, 0.03)), G.dome(GD_BRONZE, edged(sides="b"), trim(GOLDEN, "b")), guard] + G.lames(GD_BRONZE, ((-0.50, 0.70, 0.26), (-0.32, 0.72, 0.26), (-0.14, 0.735, 0.26), (0.04, 0.745, 0.26)), edged(), trim(GOLDEN), 100, 4)
    strap = limb("Strap", [(0.02, 0.62, 0.62), (0.12, 0.63, 0.63), (0.22, 0.62, 0.62)], FULL, 5, us=A.BOX, vs=3, tone=GD_LEATHER, rims="bt", thick=0.035, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006))
    return [G.arm(GD_RED, G.folds(12, 0.04)), G.dome(GD_LEATHER, lambda c: groove(c.eb - 0.045, 0.012, 0.009), lambda c, h: [(smooth(0.030, 0.022, c.eb), GOLDEN)]), strap, disc("Disc", (0.70, 0, 0.36), (1, 0, 0.12), 0.20, [(1, -0.03), (0.95, 0.04), (0.7, 0.05), (0, 0.06)], GOLDEN, 14, relief=lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 14)) * (c.v < 0.7))]


def gladiator_bracer():
    return G.low_sleeve(GD_RED, G.folds(12, 0.03)) + [G.vambrace(GD_BRONZE, lambda c: edged()(c) + 0.024 * ((c.y / 0.15) % 1) * smooth(0.04, 0.07, c.e), trim(GOLDEN))]


def gladiator_greave():
    def sun(c):
        """A sun hammered out of the shin, half risen over a ground line."""
        x, z = c.P[..., 0], c.P[..., 2] + 0.30
        r, a = np.hypot(x, z), np.arctan2(x, z)
        front = (c.P[..., 1] < 0) * (z > 0)
        return front * np.maximum(smooth(0.13, 0.115, r), smooth(0.018, 0.006, np.abs(np.sin(a * 6)) * r / 6) * (r > 0.165) * (r < 0.30 + 0.05 * np.cos(a * 12)))
    ground = lambda c: (c.P[..., 1] < 0) * smooth(0.016, 0.008, np.abs(c.P[..., 2] + 0.33)) * (np.abs(c.P[..., 0]) < 0.40)
    mark = lambda c: np.maximum(sun(c), ground(c))
    return G.greave(GD_BRONZE, lambda c: edged(sides="bt")(c) + 0.022 * mark(c), lambda c, h: [(np.maximum(mark(c), G.rim_of(c, 0.036, sides="bt")), GOLDEN)], GD_RED)


# =====================================================================================
_cloth_leg = lambda t: (lambda: G.thigh(t, G.folds(12, 0.03)))
_iron_shoe = lambda m, t: (lambda: G.shoe(m.leather, plates=t))
BUILDERS = {
    "WallPaladin": dict(Helm=paladin_helm, Torso=paladin_torso, Pauldron=paladin_pauldron, Bracer=paladin_bracer, Glove=lambda: G.gauntlet(PALADIN), Cuisse=lambda: G.thigh(WP_CREAM), Greave=paladin_greave, Boot=_iron_shoe(PALADIN, WP_STEEL)),
    "Inquisitor": dict(Helm=inquisitor_helm, Torso=inquisitor_torso, Pauldron=inquisitor_pauldron, Bracer=inquisitor_bracer, Glove=lambda: H.gloves(IQ_COAT), Cuisse=_cloth_leg(cloth("#2C282C")), Greave=lambda: H.tall_boot(IQ_COAT, 3), Boot=lambda: H.shoes(IQ_COAT)),
    "Viatic": dict(Helm=viatic_helm, Torso=viatic_torso, Pauldron=viatic_pauldron, Bracer=viatic_bracer, Glove=lambda: G.soft_glove(VI_BROWN), Cuisse=_cloth_leg(shade(VI_SAND, 0.8)), Greave=lambda: G.wraps(shade(VI_SAND, 0.75)), Boot=lambda: G.shoe(VI_BROWN)),
    "Leviathan": dict(Helm=leviathan_helm, Torso=leviathan_torso, Pauldron=leviathan_pauldron, Bracer=leviathan_bracer, Glove=lambda: G.soft_glove(LE_HIDE, LE_ROPE), Cuisse=lambda: G.thigh(LE_HIDE, lambda c: 0.034 * shingle(c, 0.18, 0.08)), Greave=leviathan_greave, Boot=lambda: G.shoe(LE_HIDE, plates=LE_BONE)),
    "StormWall": dict(Helm=stormwall_helm, Torso=stormwall_torso, Pauldron=stormwall_pauldron, Bracer=stormwall_bracer, Glove=lambda: G.gauntlet(STORMWALL), Cuisse=lambda: G.thigh(STORMWALL.cloth), Greave=stormwall_greave, Boot=_iron_shoe(STORMWALL, SW_STONE)),
    "Astorre": dict(Helm=astorre_helm, Torso=astorre_torso, Pauldron=astorre_pauldron, Bracer=astorre_bracer, Glove=lambda: G.gauntlet(ASTORRE), Cuisse=lambda: G.thigh(ASTORRE.cloth), Greave=astorre_greave, Boot=_iron_shoe(ASTORRE, AR_STONE)),
    "FellLegion": dict(Helm=fell_helm, Torso=fell_torso, Pauldron=fell_pauldron, Bracer=fell_bracer, Glove=lambda: G.gauntlet(FELL), Cuisse=_cloth_leg(FELL.cloth), Greave=fell_greave, Boot=_iron_shoe(FELL, FE_BLACK)),
    "Vessina": dict(Helm=vessina_helm, Torso=vessina_torso, Pauldron=vessina_pauldron, Bracer=vessina_bracer, Glove=lambda: H.gloves(VE_COAT), Cuisse=_cloth_leg(VE_LACE), Greave=lambda: H.tall_boot(VE_COAT, 2), Boot=lambda: H.shoes(VE_COAT)),
    "Arrendell": dict(Helm=arrendell_helm, Torso=arrendell_torso, Pauldron=arrendell_pauldron, Bracer=arrendell_bracer, Glove=lambda: G.soft_glove(ARRENDELL.leather), Cuisse=_cloth_leg(ARRENDELL.cloth), Greave=arrendell_greave, Boot=lambda: G.shoe(ARRENDELL.leather)),
    "Aesir": dict(Helm=aesir_helm, Torso=aesir_torso, Pauldron=aesir_pauldron, Bracer=aesir_bracer, Glove=lambda: G.gauntlet(AESIR), Cuisse=lambda: G.thigh(AE_BLUE), Greave=aesir_greave, Boot=_iron_shoe(AESIR, AE_BRONZE)),
    "Gladiator": dict(Helm=gladiator_helm, Torso=gladiator_torso, Pauldron=gladiator_pauldron, PauldronL=lambda: gladiator_pauldron(True), Bracer=gladiator_bracer, Glove=lambda: G.gauntlet(GLADIATOR), Cuisse=_cloth_leg(GD_RED), Greave=gladiator_greave, Boot=_iron_shoe(GLADIATOR, GD_BRONZE)),
}
DRAPES = {  # each has its own drawn cloth (../cloth/panel_cloths.py)
    "WallPaladin": [("SunSurcoat", "#FFFFFF"), ("SunCape", "#FFFFFF")],
    "Inquisitor": [("OathCoat", "#FFFFFF"), ("OathCape", "#FFFFFF")],
    "Viatic": [("CoinCoat", "#FFFFFF"), ("ArmCloakRoad", "#FFFFFF")],
    "Leviathan": [("RibCoat", "#FFFFFF"), ("ArmCloakRib", "#FFFFFF")],
    "StormWall": [("TileSkirt", "#FFFFFF"), ("StormCape", "#FFFFFF")],
    "Astorre": [("RuneApron", "#FFFFFF")],
    "FellLegion": [("BoneCoat", "#FFFFFF"), ("BoneCape", "#FFFFFF")],
    "Vessina": [("LaceCoat", "#FFFFFF"), ("ArmCloakLace", "#FFFFFF")],
    "Arrendell": [("LeafSkirt", "#FFFFFF"), ("ArmCloakLeaf", "#FFFFFF")],
    "Aesir": [("BronzeCoat", "#FFFFFF"), ("RuneCape", "#FFFFFF")],
    "Gladiator": [("TonguedKilt", "#FFFFFF"), ("LaurelCape", "#FFFFFF")],
}
HINGES = {name + "Helm": A.hinge(0.14) for name in BUILDERS if name not in ("Viatic", "Leviathan")}
for _name, _tint in (("WallPaladin", "#C8BC9C"), ("FellLegion", "#262D2A"), ("Gladiator", "#8A2A22")):  # the band that holds the cape; on the others fur, a collar or a capelet lies over it
    BUILDERS[_name]["Torso"] = lambda torso=BUILDERS[_name]["Torso"], tint=_tint: torso() + G.cape_seat(tint)
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
ITEMS = {name: K.thrift(build, leaf=3) if name.startswith("Arrendell") else K.thrift(build) for name, build in ITEMS.items()}
