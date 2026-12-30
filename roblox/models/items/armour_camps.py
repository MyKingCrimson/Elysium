"""Armour of Lumengard's camps: the paladins of six faiths who supply the Wall, and the Inquisition that watches them. His seven sets.

Purpose: each set is one idea taken from its camp's work (sketch sheet 2, owner's yes of Dec 30); hers are in armour_ladies_camps.py.
Dependencies: camps_kit.py, plate.py, armour_regalia.py, armour_cuts.py, armour_hunt.py, armour_shapes.py, armour_smith.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_hunt as H
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import camps_forge as F
import camps_steel as T
import camps_weave as V
import plate as K
from armour_cuts import plate, shade
from armour_hunt import cloth, leather
from armour_smith import FULL, border, near
from camps_kit import BREAK, RULE, SLATE, SLATE_DARK, SLATE_PALE, VIOLET, bare, names_ink, names_rows, split, tablet, wall_stone
from plate import disc, groove, limb, noise, panel, ribbon, ridge, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py

# ===================================================================================== The wall of names (Thanatos)
NA_STRAP = leather("#2B2730")
NAMES = G.look(SLATE, SLATE_DARK, SLATE_PALE, VIOLET, NA_STRAP, "spire", bare()["relief"], 4)


def names_helm():
    """A gravestone worn as a helm: one thick slab with a pointed head, running back to the ears. One name stands under the slit, two lines wait."""
    SHOULDER, APEX, FOOT, BOW = 0.40, 1.20, -0.64, 0.14  # a rounded front, not a board
    lay = dict(level=-0.29, rows=1, empty=0, seed=9, high=0.17, margin=0.0, top=0.0)

    def cut(c):  # the slit and the waiting lines
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.slit = np.maximum(a - 0.46, np.abs(z - 0.085) - 0.045)
        c.wait = np.maximum(smooth(0.010, 0.004, np.abs(z + 0.38)), smooth(0.010, 0.004, np.abs(z + 0.48))) * smooth(0.40, 0.39, a)
        worn = smooth(0.075, 0.0, c.e) * smooth(0.40, 0.62, noise(c.P[..., 0], c.P[..., 2], 3.4, 21))  # corners the weather took
        return split(c, 9)[0] - 0.050 * worn - 0.045 * smooth(0.006, -0.006, c.slit) - 0.006 * c.wait + names_rows(c, **lay) * (a < 0.42)
    ink = lambda c: [(m * (np.abs(c.P[..., 0]) < 0.42), t) for m, t in names_ink(c, **lay)]
    half = lambda z: np.interp(z, [FOOT, -0.44, -0.12, SHOULDER], [0.47, 0.60, 0.685, 0.69])  # it narrows to the chin
    crest = lambda s: SHOULDER + (APEX - SHOULDER) * np.clip(1 - np.abs(s), 0, 1) ** 0.62  # a pointed arch
    lean = lambda z: np.interp(z, [FOOT, -0.1, SHOULDER, APEX], [-0.67, -0.715, -0.70, -0.74])
    rise, across = [0, 0.19, 0.49, 0.75, 1], [0, 0.05, 0.14, 0.31, 0.5, 0.69, 0.86, 0.95, 1]

    def front(u, v):
        s, up = 2 * u - 1, FOOT + (SHOULDER - FOOT) * v
        foot = FOOT - 0.06 * (1 - s ** 2)
        z = foot + (crest(s) - foot) * v
        return np.stack([s * half(up), lean(z) - BOW * (1 - s ** 2) * np.interp(z, [SHOULDER, APEX], [1, 0.35]), z], -1)
    ups = np.array(rise[:-1])
    outline = np.concatenate([front(0 * ups, ups), front(np.array(across), np.ones(len(across))), front(0 * ups + 1, ups[::-1])])
    stations = np.linspace(0, 1, len(outline))

    def side(u, v):  # the thickness of the stone: round its outline, from the face back to the ears, where it is as wide as the hood
        x, y, z = (np.interp(u, stations, outline[:, k]) for k in range(3))
        far = np.interp(z, [FOOT, 0, SHOULDER, APEX], [-0.06, -0.06, -0.08, -0.12])
        wide = np.sign(x) * np.maximum(np.abs(x), 0.70 * smooth(SHOULDER + 0.25, SHOULDER, z))
        return np.stack([x + (wide - x) * v, y + (far - y) * v, z - 0.24 * v * smooth(SHOULDER + 0.1, APEX, z)], -1)  # its head slopes back onto the hood
    face = K.surface("Mask", front, across, rise, SLATE_PALE, rims="", weight=1.5, relief=cut,
                     layers=lambda c, h: [(0.5 * split(c, 9)[1], BREAK)] + ink(c) + [(0.8 * c.wait, RULE), (smooth(0.004, -0.004, c.slit), A.BLACK)])
    walls = K.surface("Stone", side, stations, 3, SLATE, thick=0.06, rims="t", back=True, **bare(14, "bt"))
    hood = [(-0.72, 0.80, 0.88), (-0.40, 0.765, 0.80), (0.02, 0.76, 0.77), (0.36, 0.755, 0.77), (0.64, 0.63, 0.69), (0.86, 0.36, 0.44), (0.99, 0.004, 0.004)]
    fall = lambda c: 0.034 * np.abs(np.sin(c.u * np.pi * 13 + 0.7 * np.sin(c.y * 2.2))) ** 1.5 * smooth(0.78, 0.35, c.v) - 0.010 * smooth(0.07, 0.05, c.eb)
    cowl = limb("Cowl", hood, FULL, 2.8, us=[-180, -156, -132, -110, -94, -78, -60, -48, 0, 48, 60, 78, 94, 110, 132, 156, 180], vs=8, tone=replace(VIOLET, streak=0.02), rims="b", back=True, thick=0.045, relief=fall,
                low=lambda th: 0.90 * smooth(60, 48, near(th, 0)) - 0.10 * np.clip(1 - near(th, 180) / 60, 0, 1), bulge=lambda th, z: -0.14 * A.window(th, 0, 76, 16) * smooth(0.90, 0.60, z), layers=lambda c, h: [(0.8 * smooth(0.06, 0.05, c.eb), shade(VIOLET, 0.6))])  # one cloth from crown to shoulders, cut open for the stone
    down = [limb("Row", [(-0.68, 0.84, 0.945), (-0.26, 0.80, 0.855)], (155, 205), 2.8, us=3, vs=2, tone=SLATE, rims="btlr", back=True, thick=0.045, **tablet(0, 23, 0.17, 0.05, 0.05))]
    return [cowl] + down + A.visor(face, walls)


def hips(tone):
    """Cloth over the hips, where the skirt lifts in a run and the underarmour would show."""
    return [limb("Hips", [(-1.42, 1.0, 0.515), (-0.56, 1.0, 0.52)], FULL, 18, us=G.TORSO_US, vs=2, tone=tone, rims="", relief=G.folds(14, 0.02))]


def thigh(tone):
    """Cloth to the very top of the leg: in a sprint its corner swings out behind the hip."""
    return G.thigh(tone, G.folds(12, 0.03)) + [limb("Top", [(0.40, 0.518, 0.518), (0.62, 0.518, 0.518), (0.66, 0.40, 0.40), (0.665, 0.004, 0.004)], FULL, 16, us=A.BOX, vs=4, tone=tone, rims="")]


def slab(name, x, foot, top, half, y, point=0.0, lean=0.0, seed=1, empty=0, bow=0.03, thick=0.10, **kw):
    """One stone of the wall, standing free of what is behind it."""
    return panel(name, (x, 0, 0), [(foot, half, y), ((foot + top) / 2, half, y - 0.015), (top, half, y + lean)], SLATE, us=5, vs=3, bow=bow, back=True, thick=thick, high=(lambda s: point * (1 - np.abs(s))) if point else None, **{"weight": 1.8, **tablet(empty, seed), **kw})


def names_torso():
    back = tablet(2, 31)
    parts = G.robe(NAMES, G.folds(14, 0.02)) + hips(VIOLET) + [G.shell(SLATE_DARK, back["relief"], back["layers"], keel=0.0)]
    parts += [slab(f"Slab{s}", s * 0.685, -0.50, 0.66, 0.285, -0.70, lean=0.03, seed=12 + s) for s in (-1, 1)]
    middle = tablet(0, 17, 0.19, level=-0.50, rows=3)
    parts += [slab("SlabMiddle", 0, -0.50, 0.64, 0.40, -0.765, 0.21, 0.02, **middle)] + wall_stone((0, -0.812, 0.43), r=0.15)
    parts += K.turned([slab("SlabBack", 0, -0.50, 0.70, 0.84, -0.68, 0.0, 0.10, bow=0.05, **tablet(2, 31, top=0.09))], 180)
    parts += G.belt(NA_STRAP, SLATE_PALE, segs=4, clasp=False)
    parts += [panel("Buckle", (0, 0, 0), [(-0.72, 0.13, -0.665), (-0.50, 0.13, -0.665)], SLATE_PALE, us=3, bow=0.0, thick=0.04, relief=lambda c: ridge(c.e - 0.03, 0.022, 0.014))]
    for k, (x, half, y) in enumerate(((0, 0.36, -0.70), (0.62, 0.22, -0.63), (-0.62, 0.22, -0.63))):  # the first tablet of each hanging row; the cloth carries the rest
        parts.append(slab(f"Hang{k}", x, -1.20, -0.74, half, y, seed=40 + k, thick=0.06))
        parts += [roll(f"Loop{k}{s}", [(x + s * half * 0.6, y + 0.0, -0.66), (x + s * half * 0.6, y - 0.055, -0.72), (x + s * half * 0.6, y - 0.045, -0.80)], 0.026, NA_STRAP, us=3, sides=5) for s in (-1, 1)]
    return parts


def names_pauldron():
    """An end post of the wall: two courses of tablets under a pointed coping."""
    out = (0.10, 0)
    course = lambda name, foot, top, r, seed: limb(name, [(foot, r, r + 0.02), (top, r, r + 0.02)], FULL, 9, us=A.BOX, vs=2, tone=SLATE, rims="bt", back=True, thick=0.06, at=out, **tablet(0, seed, 0.19, 0.05, 0.03, sides="bt"))
    coping = limb("Coping", [(0.44, 0.76, 0.80), (0.53, 0.76, 0.80), (0.63, 0.63, 0.67), (1.00, 0.003, 0.003)], FULL, 9, us=A.BOX, vs=[0, 0.09, 0.30, 1], tone=SLATE_DARK, rims="b", back=True, thick=0.05, at=out, **bare(20, "b"))
    return [G.arm(VIOLET, G.folds(12, 0.03)), course("Lower", -0.20, 0.13, 0.655, 18), course("Upper", 0.11, 0.46, 0.71, 19), coping]


def names_bracer():
    return G.low_sleeve(NA_STRAP) + [G.vambrace(SLATE, **tablet(0, 14, 0.19, 0.05, 0.05, sides="bt"), high=lambda th: 0.0 * th)]


def names_greave():
    return G.greave(SLATE, **tablet(2, 11, sides="bt"), joint=NA_STRAP)


# ===================================================================================== What the other camps' breasts and helms share
def on_chest(x, z, out=0.0, keel=0.05):
    """A point `out` studs off the front of his breast, x from the middle, z from the middle of the torso."""
    zs, a, b = zip(*G.CHEST)
    a, b = float(np.interp(z, zs, a)), float(np.interp(z, zs, b))
    y = b * (1 - min(abs(x) / a, 0.985) ** 5) ** 0.2
    lift = keel * max(0.0, 1 - math.degrees(math.atan2(abs(x), y)) / 45) * float(smooth(0.8, 0.4, np.float64(z)))
    return (x, -(y + lift + out), z)


HEART = (0.0, 0.44)  # every camp carries its stone at the same height


def heart(out=0.03, r=0.15, seat=SLATE_DARK):
    return wall_stone(on_chest(*HEART, out), r=r, seat=seat)


def helm_of(rows, split_at, tone, half=62, n=2.6, relief=None, layers=None, mask=None, mask_layers=None, us=17, seam=None, extra=(), bulge=None):
    """A whole helm from one outline: its face lifts, its back and crown stay. relief and layers dress both; mask and mask_layers only the face."""
    at = lambda z: tuple(float(np.interp(z, [r[0] for r in rows], [r[k] for r in rows])) for k in (1, 2))
    lower = [r for r in rows if r[0] < split_at - 0.02] + [(split_at, *at(split_at))]
    upper = [(split_at - 0.02, *at(split_at - 0.02))] + [r for r in rows if r[0] > split_at]
    base = relief or (lambda c: 0.0 * c.x)
    under = layers or (lambda c, h: [])
    front = limb("Mask", lower, (-half, half), n, us=[-half, -half * 0.72, -26, -10, 0, 10, 26, half * 0.72, half], vs=len(lower) + 1, tone=tone, rims="blr", thick=0.055, weight=1.4, bulge=bulge, relief=lambda c: base(c) + (mask(c) if mask else 0), layers=lambda c, h: under(c, h) + (mask_layers(c, h) if mask_layers else []))
    back = limb("Back", lower, (half - 2, 362 - half), n, us=13, vs=len(lower) + 1, tone=tone, rims="blr", back=True, thick=0.05, relief=base, layers=under)
    crown = limb("Crown", upper, FULL, n, us=us, vs=len(upper), tone=tone, rims="b", thick=0.04, relief=base, layers=under)
    return [back, crown] + A.visor(front, *extra)


def opening(c, x0, x1, z0, z1):
    """Studs from a square hole in a face plate, the same left and right."""
    a, z = np.abs(c.P[..., 0]), c.P[..., 2]
    return np.maximum(np.maximum(x0 - a, a - x1), np.maximum(z0 - z, z - z1))


hole = lambda d: smooth(0.004, -0.004, d)
lipped = lambda d, high=0.014: ridge(d - 0.022, 0.018, high) - 0.045 * smooth(0.006, -0.006, d)


# ===================================================================================== The furnace (Agni)
FU_PITCH = leather("#33241E")
FURNACE = G.look(F.IRON, F.IRON, F.IRON_WORN, F.HIDE, FU_PITCH, "shield", G.edged(), 4)
on_stove = lambda rows, n: (lambda x, z, out: (x, -(float(np.interp(z, [r[0] for r in rows], [r[2] for r in rows])) * (1 - min(abs(x) / float(np.interp(z, [r[0] for r in rows], [r[1] for r in rows])), 0.985) ** n) ** (1 / n) + out), z))


def furnace_helm():
    """The hood of a stove: riveted iron, a square flue on top, and the grate he looks through."""
    rows = [(-0.62, 0.735, 0.775), (-0.10, 0.735, 0.775), (0.34, 0.715, 0.755), (0.58, 0.60, 0.64), (0.70, 0.47, 0.50), (0.76, 0.46, 0.49), (0.77, 0.40, 0.43), (0.775, 0.004, 0.004)]
    half, foot, spring = 0.44, -0.44, 0.02

    def mouth(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        return np.where(z > spring, np.hypot(a, (z - spring) * 1.15) - half, np.maximum(a - half, foot - z))
    at = on_stove(rows, 3.2)
    bars = []
    for i, x in enumerate((-0.30, -0.10, 0.10, 0.30)):
        top = spring + math.sqrt(half ** 2 - x ** 2) / 1.15 + 0.02
        bars.append(roll(f"Bar{i}", [at(x, foot - 0.03, 0.02), at(x, (foot + top) / 2, 0.030), at(x, top, 0.02)], 0.028, F.IRON_WORN, us=3, sides=5))
    bars.append(roll("Cross", [at(-half - 0.02, -0.12, 0.045), at(-0.2, -0.12, 0.060), at(0.2, -0.12, 0.060), at(half + 0.02, -0.12, 0.045)], 0.026, F.IRON_WORN, us=4, sides=5))
    iron = F.riveted(0.26, 0.070, "b", 0.026)
    parts = helm_of(rows, 0.42, F.IRON, 60, 3.2, iron["relief"], iron["layers"], lambda c: 1.6 * lipped(mouth(c), 0.016), lambda c, h: [(hole(mouth(c)), F.SOOT), (0.7 * smooth(0.040, 0.030, np.abs(mouth(c) - 0.022) * 2), F.IRON_WORN)], extra=bars)
    bolts = lambda c: 0.034 * smooth(0.042, 0.020, np.hypot(((c.u * 9) % 1 - 0.5) * c.width / 9, c.eb - 0.085))
    brow = limb("Brow", [(0.42, 0.785, 0.835), (0.54, 0.745, 0.79), (0.66, 0.60, 0.64)], (-78, 78), 3.2, us=[-78, -58, -44, -28, -12, 0, 12, 28, 44, 58, 78], vs=4, tone=F.IRON, rims="btlr", back=True, thick=0.09, low=lambda th: -0.30 * smooth(26, 62, near(th, 0)), relief=lambda c: border(c, 0.036, 0.022, 0.014)[0] + bolts(c), layers=lambda c, h: [(smooth(0.006, 0.016, bolts(c)), F.IRON_WORN)])
    return parts + [brow, limb("Flue", [(0.69, 0.50, 0.53), (0.80, 0.50, 0.53)], FULL, 3.2, us=13, vs=2, tone=F.IRON_WORN, rims="bt", back=True, thick=0.05)]


def furnace_back():
    """Behind, the flue climbs in brick between two iron straps."""
    flue = panel("Chimney", (0, 0, 0), [(-0.52, 0.30, -0.665), (0.30, 0.26, -0.70), (0.80, 0.22, -0.60)], F.BRICK, us=5, vs=4, bow=0.03, back=True, thick=0.08, **F.courses(0.135, 0.29))
    straps = [panel(f"Strap{i}", (0, 0, 0), [(z - 0.05, 0.60, -0.70), (z + 0.05, 0.60, -0.70)], F.IRON_WORN, us=7, vs=2, bow=0.10, back=True, thick=0.03, **F.riveted(0.30, 0.050, "b", 0.022)) for i, z in enumerate((-0.26, 0.26))]
    return K.turned([flue, *straps], 180)


def furnace_torso():
    iron = F.riveted(0.30, 0.070, "bt", 0.028)
    parts = G.robe(FURNACE, G.folds(12, 0.02)) + hips(shade(F.HIDE, 0.7)) + [G.shell(F.IRON, iron["relief"], iron["layers"], keel=0.05)]
    parts += F.arch(on_chest, 0.40, -0.50, -0.09, 0.035, wide=0.17, bars=4, stones=13)
    parts += heart(0.05) + furnace_back()
    parts += G.belt(FU_PITCH, F.IRON_WORN, segs=4)
    parts += [plate(FURNACE, f"Hip{s}", [(-1.26, 1.10, 0.70), (-0.94, 1.08, 0.68), (-0.64, 1.02, 0.62)], s * 74, 30, n=5, tone=F.IRON, belly=0.03, thick=0.05, **F.riveted(0.22, 0.070, "b", 0.026)) for s in (-1, 1)]
    return parts


def furnace_pauldron():
    """A cast box with its lid, standing on one course of fire brick, a flue at the outer corner."""
    out = (0.09, 0)
    brick = limb("Course", [(-0.12, 0.665, 0.67), (0.18, 0.665, 0.67)], FULL, 9, us=A.BOX, vs=2, tone=F.BRICK, rims="b", back=True, thick=0.06, at=out, **F.courses(0.15, 0.30))
    box = limb("Box", [(0.14, 0.735, 0.74), (0.40, 0.735, 0.74), (0.60, 0.70, 0.71), (0.74, 0.56, 0.60), (0.80, 0.30, 0.34), (0.805, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=6, tone=F.IRON, rims="b", back=True, thick=0.05, at=out, **F.riveted(0.30, 0.075, "b", 0.028))
    pipe = disc("Pipe", (0.36, 0.0, 0.74), (0.12, 0, 1), 0.19, [(1, -0.10), (1, 0.13), (0.78, 0.13), (0.74, 0.04), (0, 0.04)], F.IRON_WORN, 10, layers=lambda c, h: [(c.v > 0.66, F.SOOT)])
    return [G.arm(shade(F.HIDE, 0.85), G.folds(10, 0.02)), brick, box, pipe]


def furnace_bracer():
    """Long gauntlets of red hide; three iron rings over them, one in the other like a stove pipe."""
    hide = T.stitched(0.05, shade(F.HIDE, 1.6), "bt")
    rings = [limb(f"Ring{i}", [(z, 0.655 - 0.012 * i, 0.655 - 0.012 * i), (z + 0.21, 0.625 - 0.012 * i, 0.625 - 0.012 * i)], FULL, 6, us=A.BOX, vs=2, tone=F.IRON_WORN if i % 2 else F.IRON, rims="b", back=True, thick=0.04, relief=lambda c: 0.012 * smooth(0.030, 0.018, c.eb)) for i, z in enumerate((-0.10, 0.08, 0.26))]
    return G.low_sleeve(shade(F.HIDE, 0.7), G.folds(8, 0.01)) + [limb("Gauntlet", [(-0.52, 0.645, 0.645), (-0.30, 0.61, 0.61), (0.02, 0.60, 0.60)], FULL, 5.5, us=A.BOX, vs=3, tone=F.HIDE, rims="b", back=True, thick=0.045, **hide)] + rings


def furnace_greave():
    """Fire brick to the knee; a plate there would tear the apron at every step."""
    brick = F.courses(0.150, 0.30)
    return G.greave(F.BRICK, brick["relief"], brick["layers"], FU_PITCH)


# ===================================================================================== The bells (Asthopholes)
BE_WHITE = replace(cloth("#D9D5CA"), streak=0.02)
BE_BLUE = cloth("#5F6F86")
BE_LEATHER = leather("#6F6A62")
BELLS = G.look(T.SILVER, T.SILVER, T.STEEL, BE_WHITE, BE_LEATHER, "lancet", T.steel_edge(), 8)


def lancet(c, half, foot, spring, top, front=True):
    """Studs from the line of a pointed arch drawn on a breast."""
    x, z = c.P[..., 0], c.P[..., 2]
    r = (half ** 2 + (top - spring) ** 2) / (2 * half)  # two arcs that meet in a point
    side = np.abs(x)
    d = np.where(z > spring, np.hypot(side + r - half, z - spring) - r, side - half)
    return np.where((z > foot) & ((c.P[..., 1] < 0) == front), d, 9.0)


def moulding(c, zs, wide=0.030, high=0.018):
    """Rounded bands run round a bell at the heights zs."""
    z = c.P[..., 2]
    return np.sum([ridge(z - k, wide, high) - 0.006 * smooth(0.012, 0.004, np.abs(np.abs(z - k) - wide * 1.1)) for k in zs], axis=0)


def bells_helm():
    """The great bell itself: loop, shoulder, waist and flared lip, and its clapper guards his nose."""
    rows = [(-0.60, 0.90, 0.945), (-0.52, 0.875, 0.92), (-0.36, 0.785, 0.83), (-0.05, 0.725, 0.77), (0.30, 0.69, 0.735), (0.56, 0.61, 0.65), (0.75, 0.42, 0.45), (0.84, 0.18, 0.20), (0.855, 0.004, 0.004)]
    bands = lambda c: moulding(c, (-0.40, 0.33, 0.41)) + 0.010 * smooth(0.02, 0.0, np.abs(c.P[..., 2] + 0.575))
    slits = lambda c: opening(c, 0.09, 0.50, 0.015, 0.105)
    breath = lambda c: np.min([opening(c, x - 0.014, x + 0.014, -0.30, -0.16) for x in (0.18, 0.28, 0.38)], axis=0)
    clapper = roll("Clapper", [(0, -0.775, 0.26), (0, -0.815, 0.02), (0, -0.850, -0.22), (0, -0.935, -0.40), (0, -0.985, -0.50)], lambda u: np.interp(u, [0, 0.62, 0.80, 0.92, 1], [0.040, 0.050, 0.088, 0.080, 0.015]), T.STEEL, us=[0, 0.3, 0.6, 0.78, 0.92, 1], sides=7)
    parts = helm_of(rows, 0.37, T.SILVER, 60, 2.6, bands, None, lambda c: lipped(slits(c), 0.012) - 0.03 * hole(breath(c)), lambda c, h: [(np.maximum(hole(slits(c)), hole(breath(c))), A.BLACK)], extra=[clapper])
    loop = [(0.13 * math.sin(a), 0, 0.93 - 0.13 * math.cos(a)) for a in np.linspace(0.5, 2 * math.pi - 0.5, 9)]
    return parts + [disc("Crown2", (0, 0, 0.82), (0, -0.01, 1), 0.24, [(1, 0.0), (0.9, 0.045), (0, 0.06)], T.STEEL, 12), roll("Loop", loop, 0.045, T.STEEL, us=9, sides=6)]


def bells_torso():
    """The window of the High Hall drawn on the breast, prayers cut beside it; under the belt the plate opens like a bell's mouth."""
    def lines(c):
        f = [lancet(c, w, -0.48, -0.02, t, True) for w, t in ((0.60, 0.80), (0.50, 0.66))]
        b = [lancet(c, w, -0.48, -0.02, t, False) for w, t in ((0.60, 0.80), (0.50, 0.66))]
        return ridge(np.minimum(f[0], b[0]), 0.034, 0.024) + groove(np.minimum(f[1], b[1]), 0.014, 0.010)

    def sides_only(c):
        return smooth(0.02, 0.05, np.minimum(lancet(c, 0.60, -0.48, -0.02, 0.80, True), lancet(c, 0.60, -0.48, -0.02, 0.80, False))) * (c.P[..., 2] < 0.42) * (np.abs(c.P[..., 0]) < 0.94)
    cut = lambda c: T.prayers(c, 0.17, 5)
    parts = G.robe(BELLS, G.folds(14, 0.02)) + hips(BE_WHITE)
    parts += [G.shell(T.SILVER, lambda c: lines(c) + cut(c)[0] * sides_only(c) + border(c, 0.045, 0.026, 0.014, "bt")[0], lambda c, h: [(m * sides_only(c), t) for m, t in cut(c)[1]], keel=0.07)]
    back = panel("BackArch", (0, 0, 0), [(-0.46, 0.40, -0.655), (0.10, 0.40, -0.69), (0.36, 0.40, -0.665)], T.SILVER, us=5, vs=4, bow=0.03, high=lambda s: 0.36 * (1 - np.abs(s) ** 1.6), back=True, thick=0.05, relief=lambda c: border(c, 0.036, 0.020, 0.012)[0] + cut(c)[0], layers=lambda c, h: cut(c)[1])
    parts += K.turned([back], 180) + heart(0.035, seat=T.STEEL)
    parts += G.belt(BE_LEATHER, T.STEEL, segs=4, z=-0.58, wide=0.075)
    for i, (z0, z1, r0, r1) in enumerate(((-0.92, -0.62, 1.12, 1.03),)):
        parts.append(limb(f"Hoop{i}", [(z0, r0, r0 * 0.77), (z1, r1, r1 * 0.66)], FULL, 5, us=G.TORSO_US, vs=2, tone=T.SILVER, rims="b", back=True, thick=0.05, relief=lambda c: ridge(c.eb - 0.055, 0.026, 0.020) + 0.012 * smooth(0.025, 0.012, c.eb)))
    return parts


def bells_pauldron():
    """One bell to each shoulder, a line of prayer round its lip."""
    rows = [(-0.18, 0.84, 0.84), (-0.11, 0.81, 0.81), (0.02, 0.735, 0.735), (0.24, 0.695, 0.69), (0.50, 0.655, 0.65), (0.70, 0.50, 0.50), (0.81, 0.22, 0.22), (0.83, 0.004, 0.004)]
    lay = dict(high=0.17, seed=8, level=0.06, rows=1, margin=0.0, top=0.0)
    parts = [G.arm(BE_WHITE, G.folds(12, 0.03)), limb("Bell", rows, FULL, 3.2, us=[-180, -149, -121, -90, -59, -31, 0, 31, 59, 90, 121, 149, 180], vs=8, tone=T.SILVER, rims="b", back=True, thick=0.055, at=(0.05, 0), low=lambda th: 0.30 * A.window(th, -90, 38, 24), weight=1.4,
                  relief=lambda c: moulding(c, (0.03, 0.27, 0.54)) + T.prayers(c, **lay)[0], layers=lambda c, h: T.prayers(c, **lay)[1])]
    return parts + [disc("Knob", (0.05, 0, 0.80), (0, -0.01, 1), 0.13, [(1, 0.0), (0.92, 0.05), (0.5, 0.09), (0, 0.10)], T.STEEL, 10)]


def bells_bracer():
    arch = lambda c: np.where(np.abs(c.P[..., 1]) < 0.0, 9.0, 9.0)
    return G.low_sleeve(BE_WHITE, G.folds(10, 0.02)) + [G.vambrace(T.SILVER, lambda c: T.steel_edge()(c) + moulding(c, (0.12,), 0.024, 0.014), rows=((-0.46, 0.625, 0.625), (-0.30, 0.60, 0.60), (0.30, 0.62, 0.62)))]


def bells_greave():
    return G.greave(T.SILVER, lambda c: T.steel_edge()(c) + moulding(c, (-0.40,), 0.024, 0.014), None, BE_WHITE)


# ===================================================================================== The wheel (the Warden of the Way)
WH_BLUE, WH_BOOT = replace(cloth("#35548C"), streak=0.02), leather("#3D2A1E")
WHEEL = G.look(T.STEEL, T.STEEL, T.TYRE, WH_BLUE, WH_BOOT, "shield", T.steel_edge(), 4)


def cowl_of(tone, foot=-0.72, open_=62, n=2.6, crown=None, seed=0.0):
    """A hood of cloth lying close to the head, open for the face."""
    rows = crown or [(foot, 0.80, 0.86), (-0.40, 0.735, 0.775), (0.02, 0.695, 0.72), (0.36, 0.69, 0.715), (0.62, 0.575, 0.61), (0.80, 0.33, 0.36), (0.865, 0.004, 0.004)]
    fall = lambda c: 0.030 * np.abs(np.sin(c.u * np.pi * 11 + 0.7 * np.sin(c.y * 2.2 + seed))) ** 1.5 * smooth(0.78, 0.35, c.v)
    return limb("Cowl", rows, FULL, n, us=[-180, -150, -120, -94, -open_ - 12, -open_, -30, 0, 30, open_, open_ + 12, 94, 120, 150, 180], vs=8, tone=tone, rims="b", back=True, thick=0.045, relief=fall, low=lambda th: (0.32 - rows[0][0]) * smooth(open_ + 12, open_, near(th, 0)))


TUCKED = [(-0.56, 0.665, 0.70), (-0.34, 0.69, 0.725), (0.02, 0.695, 0.72), (0.36, 0.69, 0.715), (0.62, 0.575, 0.61), (0.78, 0.33, 0.36), (0.835, 0.004, 0.004)]  # a hood whose foot goes into a scarf


def scarf(tone, high=1.12):
    """Two turns of a scarf round the neck, over the edge of the collar."""
    return [limb(f"Scarf{i}", [(z, r, r * 0.98), (z + 0.10, r + 0.03, (r + 0.03) * 0.99), (z + 0.21, r - 0.03, (r - 0.03) * 0.99)], FULL, 3.0, us=17, vs=4, tone=t, rims="bt", back=True, thick=0.05, low=lambda th, k=k: k * np.cos(np.radians(th)), relief=lambda c: 0.022 * np.abs(np.sin(c.v * 9 + 2.2 * np.sin(c.u * 7)))) for i, (z, r, t, k) in enumerate(((high - 0.32, 0.76, tone, -0.05), (high - 0.19, 0.735, shade(tone, 0.85), 0.03)))]


def gorget(tone=T.STEEL):
    """The issued collar."""
    return limb("Gorget", [(0.60, 0.93, 0.64), (0.76, 0.84, 0.585), (0.92, 0.70, 0.60), (1.00, 0.69, 0.60)], FULL, 4, us=G.TORSO_US, vs=4, tone=tone, rims="bt", back=True, thick=0.05, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: border(c, 0.036, 0.020, 0.012, "bt")[0])


def wheel_helm():
    """A kettle hat: a steel skull with three ribs, and for a brim a wheel's rim, oak held in its iron tyre."""
    ribs = lambda c: 0.022 * smooth(0.10, 0.03, np.abs(((c.u * 8 + 0.5) % 1) - 0.5) * 2) * smooth(0.97, 0.80, c.v)
    skull = limb("Skull", [(0.20, 0.735, 0.76), (0.42, 0.72, 0.745), (0.66, 0.59, 0.615), (0.83, 0.33, 0.35), (0.885, 0.004, 0.004)], FULL, 2.6, us=17, vs=6, tone=T.STEEL, rims="b", back=True, thick=0.05, relief=ribs)
    rays = lambda c: smooth(0.09, 0.04, np.abs(((c.u * 16) % 1) - 0.5) * 2)
    wood = lambda c, h: [(0.85 * rays(c), T.OAK_DARK), (0.4 * smooth(0.55, 0.8, noise(c.u * 90, c.v * 2, 1.0, 4)), T.OAK_DARK)]
    brim = limb("Brim", [(0.17, 1.13, 1.16), (0.25, 0.92, 0.95), (0.30, 0.72, 0.745)], FULL, 2.3, us=25, vs=3, tone=T.OAK, rims="", back=True, thick=0.045, relief=lambda c: -0.014 * rays(c), layers=wood)
    tyre = limb("Tyre", [(0.115, 1.165, 1.195), (0.225, 1.165, 1.195)], FULL, 2.3, us=25, vs=2, tone=T.TYRE, rims="bt", back=True, thick=0.05, relief=lambda c: 0.018 * smooth(0.026, 0.012, np.hypot(((c.u * 12) % 1 - 0.5) * c.width / 12, c.y - c.height / 2)))
    return [cowl_of(WH_BLUE, crown=TUCKED), skull, limb("Band", [(0.26, 0.755, 0.78), (0.35, 0.755, 0.78)], FULL, 2.6, us=17, vs=2, tone=T.TYRE, rims="bt", thick=0.03), brim, tyre]


def boards(tone=T.OAK, turn=0):
    """The side boards of a wagon across the breast, two iron straps holding them."""
    rows = [(-0.50, 0.80, -0.715), (0.10, 0.82, -0.745), (0.56, 0.78, -0.715)]
    parts = [panel("Boards", (0, 0, 0), rows, tone, us=7, vs=4, bow=0.07, back=True, thick=0.07, **T.planks(0.265, nails=(0.045, 0.955)))]
    for s in (-1, 1):
        parts.append(ribbon(f"Iron{s}", [(s * 0.56, -0.725, -0.52), (s * 0.57, -0.765, 0.10), (s * 0.54, -0.735, 0.58)], 0.13, T.TYRE, across=(1, 0, 0), us=5, vs=3, thick=0.03, rims="btlr", flip=True, relief=lambda c: 0.020 * smooth(0.026, 0.012, np.hypot(c.x, ((c.y / 0.265) % 1 - 0.5) * 0.265))))
    return K.turned(parts, turn) if turn else parts


def strap(name, path, side, wide=0.17):
    return ribbon(name, path, wide, T.STRAP, across=(-0.55 * side, 0, 0.55), us=9, vs=3, thick=0.04, bow=0.02, rims="btlr", back=True, flip=True, **T.stitched(0.032))


def wheel_torso():
    parts = G.robe(WHEEL, G.folds(12, 0.02)) + hips(shade(WH_BLUE, 0.7)) + [G.shell(T.STEEL, T.steel_edge()), gorget()] + boards() + boards(turn=180) + scarf(WH_BLUE)
    for s in (-1, 1):  # a draught horse's breast harness: two straps to the ring, one to the girth
        parts.append(strap(f"Trace{s}", [(s * 0.80, -0.60, 0.74), (s * 0.48, -0.78, 0.62), (s * 0.14, -0.84, HEART[1] + 0.02)][::s], s))
        parts += K.turned([strap(f"Rein{s}", [(s * 0.80, -0.60, 0.74), (s * 0.44, -0.78, 0.44), (s * 0.02, -0.82, 0.06)][::s], s)], 180)
    band = lambda y, z0, z1: ribbon("Girth", [(0, y, z1), (0, y - 0.03, (z0 + z1) / 2), (0, y + 0.02, z0)], 0.17, T.STRAP, across=(1, 0, 0), us=4, vs=3, thick=0.04, bow=0.02, rims="btlr", back=True, flip=True, **T.stitched(0.032))
    ring_ = lambda z, y, r: disc("Ring", (0, y, z), (0, -1, 0), r, [(1, -0.04), (0.96, 0.035), (0.74, 0.035), (0.70, 0.0), (0, 0.0)], T.TYRE, 16)
    parts += [band(-0.80, -0.54, 0.34), ring_(HEART[1], -0.845, 0.25)] + wall_stone((0, -0.865, HEART[1]), r=0.15, seat=T.TYRE)
    back = band(-0.79, -0.54, 0.04)
    parts += K.turned([replace(back, name="GirthBack"), ring_(0.04, -0.82, 0.19)], 180)
    return parts + G.belt(WH_BOOT, T.TYRE, segs=4)


def wheel_pauldron():
    """His right shoulder: three wagon boards one over the other, under an iron cap."""
    out = (0.08, 0)
    parts = [G.arm(WH_BLUE, G.folds(12, 0.03))]
    for i, (z, r) in enumerate(((-0.22, 0.76), (0.06, 0.735), (0.34, 0.71))):
        parts.append(limb(f"Board{i}", [(z, r, r), (z + 0.31, r - 0.035, r - 0.035)], (-20, 200), 8, us=[-20, 0, 31, 45, 59, 90, 121, 135, 149, 180, 200], vs=2, tone=T.OAK, rims="blr", back=True, thick=0.06, at=out, **T.planks(0.40, seed=4 + i, nails=(0.05, 0.36, 0.64, 0.95))))
    return parts + [limb("Cap", [(0.58, 0.70, 0.70), (0.68, 0.68, 0.68), (0.77, 0.52, 0.54), (0.80, 0.004, 0.004)], FULL, 6, us=A.BOX, vs=4, tone=T.TYRE, rims="b", back=True, thick=0.05, at=(0.05, 0), relief=lambda c: border(c, 0.05, 0.02, 0.012, "b")[0])]


def wheel_pauldron_left():
    """His left shoulder: a small wheel worn dished, its rim round the arm, its spokes the ribs of the plate and air between them."""
    o = np.array((0.42, -0.30, 0.86))
    o /= np.linalg.norm(o)
    at, r = np.array((0.13, -0.04, 0.565)), 0.80
    w = np.array((0.0, 1.0, 0.0)) - o * o[1]
    w /= np.linalg.norm(w)
    side = np.cross(o, w)
    lay = dict(up=tuple(w))
    point = lambda t, k, h: tuple(at + (side * math.sin(t) + w * math.cos(t)) * k * r + o * h)
    joints = lambda c: smooth(0.020, 0.008, np.abs(((c.u * 5) % 1) - 0.5) / 5 * 2 * math.pi * r)
    parts = [G.arm(WH_BLUE, G.folds(12, 0.03)),
             disc("Pad", tuple(at), tuple(o), r, [(0.90, -0.10), (0.88, 0.0), (0.74, 0.16), (0.58, 0.27), (0.28, 0.325), (0, 0.33)], shade(WH_BLUE, 0.6), 20, relief=lambda c: 0.012 * (noise(c.x, c.y, 2.4, 5) - 0.5), **lay),
             disc("Felloe", tuple(at), tuple(o), r, [(1.00, -0.070), (1.00, 0.050), (0.965, 0.085), (0.765, 0.330), (0.735, 0.250)], T.OAK, 24, rings=5, relief=lambda c: -0.016 * joints(c), layers=lambda c, h: [(0.8 * joints(c), T.OAK_DARK)], **lay),
             disc("Tyre", tuple(at), tuple(o), r, [(1.01, -0.095), (1.065, -0.085), (1.055, 0.075), (0.985, 0.090)], T.TYRE, 24, rings=4, back=True, **lay)]
    for i in range(8):
        t = 2 * math.pi * (i + 0.5) / 8
        parts.append(V.bar(f"Spoke{i}", [point(t, 0.80, 0.265), point(t, 0.52, 0.425), point(t, 0.22, 0.475)], 0.055, T.OAK, us=3, sides=5))
    return parts + [disc("Hub", tuple(at + o * 0.42), tuple(o), 0.205, [(1, -0.10), (1, 0.090), (0.80, 0.130), (0, 0.130)], T.OAK, 12, **lay), disc("Cap", tuple(at + o * 0.54), tuple(o), 0.120, [(1, 0.0), (0.90, 0.040), (0, 0.055)], T.TYRE, 10, **lay)]


def girded(z, r=0.63, name="Strap"):
    """A harness strap round a limb, with its buckle."""
    return [limb(name, [(z, r, r), (z + 0.13, r, r)], FULL, 5.5, us=A.BOX, vs=2, tone=T.STRAP, rims="bt", back=True, thick=0.035, **T.stitched(0.026, sides="bt"))]


def wheel_bracer():
    return G.low_sleeve(WH_BLUE, G.folds(10, 0.02)) + [G.vambrace(T.STEEL, T.steel_edge())] + girded(-0.14, 0.635)


def wheel_greave():
    """Issued shins and two straps of harness."""
    return G.greave(T.STEEL, T.steel_edge(), None, WH_BLUE) + girded(-0.46, 0.64, "StrapLow") + girded(-0.10, 0.655, "StrapHigh")


# ===================================================================================== The garden (Aranyi)
GA_GREEN, GA_DARK, GA_LEATHER = replace(cloth("#4B6B38"), streak=0.02), replace(cloth("#35522B"), streak=0.02), leather("#573A26")
HAMES, WHEAT, WHEAT_DARK = T.matte("#6E8078", "#A3B4AB", "#35423D", rough=0.55), T.matte("#BE9A4E", "#E2C684", "#6E5220"), V.flat("#7A5A1C")
GARDEN = G.look(T.STEEL, T.STEEL, T.TYRE, GA_GREEN, GA_LEATHER, "lancet", T.steel_edge(), 4)


def around(rx, ry, n=5.0, count=17):
    """Points of a closed ring round the body, seen from above."""
    out = []
    for t in np.linspace(-math.pi, math.pi, count):
        s, c = math.sin(t), math.cos(t)
        k = (abs(s / rx) ** n + abs(c / ry) ** n) ** (-1 / n)
        out.append((k * s, -k * c))
    return out


def ring_rope(name, z, rx, ry, r, tone=V.ROPE, n=5.0, count=17, at=(0, 0), **kw):
    return V.rope(name, [(x + at[0], y + at[1], z) for x, y in around(rx, ry, n, count)], r, tone, us=count, turn=0.15, **kw)


def over_chest(z0, z1, out, step=3):
    """Rows for a second layer that lies `out` studs over the breastplate."""
    zs, a, b = zip(*G.CHEST)
    return [(z, float(np.interp(z, zs, a)) + out, float(np.interp(z, zs, b)) + out) for z in np.linspace(z0, z1, step)]


def ear(name, at, way, long=0.34, r=0.052):
    """An ear of wheat on the end of its stalk."""
    at, way = np.array(at, float), np.array(way, float) / np.linalg.norm(way)
    grains = lambda c: np.abs(np.sin(c.y * 34 + 1.6 * np.sign(np.sin(2 * np.pi * c.u * 2))))
    return roll(name, [tuple(at + way * long * k) for k in (0, 0.24, 0.42, 0.68, 1)], lambda u: r * np.interp(u, [0, 0.22, 0.42, 0.68, 1], [0.40, 0.45, 1.0, 0.88, 0.10]), WHEAT, us=[0, 0.24, 0.42, 0.68, 1], sides=5, relief=lambda c: 0.010 * grains(c), layers=lambda c, h: [(0.6 * smooth(0.45, 0.10, grains(c)), WHEAT_DARK)])


def garden_helm():
    """A horse's browplate on a gardener's hood, and from brow to nape a mane of wheat, cut short as they cut the king's horses'."""
    low = lambda th: 0.36 * smooth(7, 15, near(th, 0)) + 0.06 * smooth(30, 70, near(th, 0))
    high = lambda th: -0.24 * smooth(20, 66, near(th, 0))
    d = lambda c: np.abs(c.P[..., 0]) / 0.105 + np.abs(c.P[..., 2] - 0.50) / 0.165
    edge = lambda c: border(c, 0.036, 0.022, 0.014)[0] + ridge(d(c) - 1.12, 0.10, 0.016)
    brow = limb("Brow", [(-0.13, 0.735, 0.775), (0.30, 0.735, 0.775), (0.52, 0.690, 0.73), (0.80, 0.46, 0.50)], (-70, 70), 2.6, us=[-70, -48, -30, -15, -7, 0, 7, 15, 30, 48, 70], vs=6, tone=T.STEEL, rims="btlr", back=True, thick=0.05, weight=1.6, low=low, high=high, bulge=lambda th, z: -0.105 * smooth(24, 9, near(th, 0)) * smooth(0.30, 0.02, z), relief=edge, layers=lambda c, h: [(smooth(1.02, 0.94, d(c)), GA_GREEN)])
    parts = [cowl_of(GA_GREEN, crown=TUCKED), brow]
    for s in (-1, 1):
        parts.append(limb(f"Cheek{s}", [(-0.56, 0.775, 0.82), (-0.10, 0.735, 0.775), (0.30, 0.730, 0.765)], (54, 68) if s > 0 else (-68, -54), 2.6, us=3, vs=4, tone=GA_LEATHER, rims="lr", thick=0.035, back=True))
        parts.append(disc(f"Boss{s}", (s * 0.695, -0.385, 0.30), (s * 0.88, -0.5, 0.05), 0.115, [(1, -0.02), (0.92, 0.030), (0.62, 0.034), (0.50, 0.016), (0, 0.045)], HAMES, 12))
    skin = lambda a, k=0.0: np.array([0.0, (0.70 + k) * math.sin(math.radians(a)), 0.16 + (0.70 + k) * math.cos(math.radians(a))])
    parts.append(ribbon("Roach", [tuple(skin(a, 0.045)) for a in range(-54, 126, 20)], 0.17, GA_LEATHER, across=(1, 0, 0), us=10, vs=3, thick=0.05, bow=0.02, rims="btlr", back=True, flip=True))
    for i, a in enumerate(range(-50, 112, 14)):
        for s in (-1, 0, 1):
            b = a + 7 * (s != 0)
            parts.append(ear(f"Ear{i}{s}", skin(b, 0.045) + np.array([s * 0.05, 0, 0]), skin(b) - np.array([0, 0, 0.16]) + np.array([s * 0.20, 0.14, 0]), 0.38 - 0.06 * abs(s), 0.066))
    return parts


def garden_torso():
    """Plain steel under a waist of basketwork, and round his neck the stuffed collar of a draught horse."""
    parts = G.robe(GARDEN, G.folds(12, 0.02)) + hips(GA_GREEN) + [G.shell(T.STEEL, T.steel_edge()), gorget()]
    parts += [limb("Weave", over_chest(-0.52, 0.10, 0.065), FULL, 5, us=G.TORSO_US, vs=3, tone=V.WILLOW, rims="", back=True, thick=0.05, **V.wicker(0.19, 0.080))]
    top = over_chest(0.10, 0.12, 0.085, 2)[0]
    parts.append(ring_rope("WeaveRim", 0.115, top[1], top[2], 0.050, V.BARK))
    half = [(0, -0.86, 0.08), (0.32, -0.84, 0.18), (0.60, -0.76, 0.44), (0.78, -0.62, 0.74), (0.84, -0.20, 0.96), (0.74, 0.36, 0.94), (0.42, 0.72, 0.82), (0, 0.78, 0.76)]
    loop = [(-x, y, z) for x, y, z in half[::-1]] + half[1:]
    seam = lambda c: 0.012 * np.abs(np.sin(c.y * 11)) - 0.010 * smooth(0.02, 0.0, np.abs(c.u - 0.5))
    parts.append(roll("Collar", loop, 0.165, GA_LEATHER, us=17, sides=8, relief=seam))
    for s in (-1, 1):  # the hames, in one curve with the collar
        way = [(s * x, y - 0.150, z + 0.060) for x, y, z in half[:5]]
        parts.append(roll(f"Hame{s}", [(s * 0.05, -1.015, 0.15)] + way[1:] + [(s * 0.90, -0.34, 1.06)], lambda u: 0.036 + 0.018 * smooth(0.90, 1.0, u), HAMES, us=8, sides=6))
        parts.append(roll(f"Tie{s}", [(s * 0.40, -0.70, 0.36), (s * 0.44, -0.985, 0.30), (s * 0.50, -0.90, 0.16)], 0.030, GA_LEATHER, us=5, sides=5))
    parts += heart(0.045, seat=T.TYRE)
    parts += [ring_rope("Belt0", -0.645, 1.02, 0.66, 0.062), ring_rope("Belt1", -0.535, 1.03, 0.67, 0.062)]
    root = np.array([0.60, -0.76, -0.62])
    for i, a in enumerate((-0.42, -0.20, 0.0, 0.20, 0.42)):  # a small sheaf in the belt
        parts.append(ear(f"Sheaf{i}", root + np.array([a * 0.10, -0.015 * (i % 2), 0.0]), (a, -0.10, 1.0), 0.50 + 0.05 * (i % 2), 0.055))
        parts.append(roll(f"Straw{i}", [tuple(root + np.array([a * 0.10, 0, 0.02])), tuple(root + np.array([-a * 0.34, -0.03, -0.30]))], 0.017, WHEAT, us=2, sides=4))
    parts.append(V.rope("SheafTie", [tuple(root + np.array([0.10 * math.cos(t), -0.02 + 0.07 * math.sin(t), 0.02])) for t in np.linspace(0, 2 * math.pi, 9)], 0.030, us=9))
    return parts


def garden_pauldron():
    """A garden basket turned over each shoulder, its rim plaited."""
    wall = lambda c: np.where(c.P[..., 2] < 0.70, 1.0, 0.75)
    weave = V.wicker(0.19, 0.082)
    basket = limb("Basket", [(-0.14, 0.725, 0.725), (0.16, 0.735, 0.735), (0.46, 0.700, 0.700), (0.68, 0.565, 0.565), (0.79, 0.30, 0.30), (0.805, 0.004, 0.004)], FULL, 3.6, us=17, vs=7, tone=V.WILLOW, rims="", back=True, thick=0.05, at=(0.06, 0), low=lambda th: 0.30 * A.window(th, -90, 38, 24), relief=lambda c: weave["relief"](c) * wall(c), layers=weave["layers"])
    rim = V.rope("Rim", [(x + 0.06, y, -0.13 + 0.30 * float(A.window(np.array(math.degrees(math.atan2(x, -y))), -90, 38, 24))) for x, y in around(0.735, 0.735, 3.6, 17)], 0.070, V.BARK, us=17, turn=0.17)
    foot = disc("Base", (0.06, 0, 0.775), (0, -0.01, 1), 0.27, [(1, -0.02), (0.94, 0.045), (0.80, 0.045), (0.72, 0.02), (0, 0.02)], V.BARK, 14)
    return [G.arm(GA_GREEN, G.folds(12, 0.03)), basket, rim, foot]


def garden_bracer():
    return G.low_sleeve(GA_GREEN, G.folds(10, 0.02)) + [G.vambrace(T.STEEL, T.steel_edge())] + girded(-0.14, 0.635)


def garden_greave():
    """Issued shins, and over them the guards a hedger ties on."""
    guard = limb("Guard", [(-0.42, 0.64, 0.69), (0.02, 0.655, 0.71), (0.34, 0.65, 0.70)], (-64, 64), 5, us=[-64, -45, -30, 0, 30, 45, 64], vs=3, tone=V.WILLOW, rims="lr", back=True, thick=0.05, **V.wicker(0.19, 0.080))
    ends = lambda z, rx, ry, k: V.rope(f"Edge{k}", [(x, y, z) for x, y in around(rx, ry, 5, 25)][5:20], 0.045, V.BARK, us=11, turn=0.15)
    return G.greave(T.STEEL, T.steel_edge(), None, GA_GREEN) + [guard, ends(-0.42, 0.66, 0.71, 0), ends(0.34, 0.67, 0.72, 1)]


# ===================================================================================== The nets (Thalasys)
NE_TEAL, NE_SAIL = replace(cloth("#23665F"), streak=0.02), replace(cloth("#BDB08F"), streak=0.02)
NETS = G.look(T.STEEL, V.TIN, T.TYRE, NE_TEAL, V.TAR, "shield", T.steel_edge(), 4)


def nets_helm():
    """A storm helm of old tin: ridged skull, a peak against the spray, one bar for the nose, scales on the cheeks and a lobster's tail for the neck."""
    ribs = lambda c: 0.024 * smooth(0.22, 0.06, np.abs(((c.u * 10 + 0.5) % 1) - 0.5) * 2) * smooth(0.98, 0.82, c.v)
    skull = limb("Skull", [(0.17, 0.745, 0.785), (0.42, 0.73, 0.765), (0.66, 0.61, 0.64), (0.83, 0.34, 0.36), (0.885, 0.004, 0.004)], FULL, 2.6, us=21, vs=6, tone=V.TIN, rims="b", back=True, thick=0.05, relief=ribs)
    comb = ribbon("Comb", [(0, -0.80, 0.24), (0, -0.70, 0.62), (0, -0.36, 0.89), (0, 0, 0.935), (0, 0.36, 0.89), (0, 0.70, 0.62), (0, 0.80, 0.24)], 0.13, T.TYRE, across=(1, 0, 0), us=9, vs=3, thick=0.04, bow=0.03, rims="btlr", back=True, flip=True, relief=lambda c: 0.014 * smooth(0.026, 0.012, np.hypot(c.x, ((c.y / 0.22) % 1 - 0.5) * 0.22)))
    peak = limb("Peak", [(0.13, 0.86, 1.02), (0.22, 0.79, 0.90), (0.30, 0.755, 0.795)], (-84, 84), 2.4, us=11, vs=4, tone=T.STEEL, rims="blr", back=True, thick=0.045, low=lambda th: 0.10 * smooth(40, 84, near(th, 0)), relief=lambda c: border(c, 0.036, 0.020, 0.012, "b")[0])
    nose = panel("Nose", (0, 0, 0), [(-0.22, 0.075, -0.80), (-0.10, 0.045, -0.825), (0.24, 0.045, -0.86), (0.34, 0.075, -0.83)], T.STEEL, us=3, vs=4, bow=0.02, back=True, thick=0.05)
    parts = [cowl_of(V.TAR, crown=TUCKED), skull, comb, peak, nose]
    scale = V.tin(0.19, 0.135)
    for s in (-1, 1):
        a, b = (50, 108) if s > 0 else (-108, -50)
        parts.append(limb(f"Cheek{s}", [(-0.50, 0.725, 0.775), (-0.12, 0.755, 0.80), (0.21, 0.755, 0.80)], (a, b), 2.6, us=5, vs=4, tone=V.TIN, rims="blr", back=True, thick=0.045, low=lambda th: 0.05 * smooth(74, 104, near(th, 0)) + 0.12 * smooth(62, 50, near(th, 0)), **scale))
    for i in range(4):  # the lobster's tail
        z, k = 0.10 - 0.165 * i, 0.028 * i
        parts.append(limb(f"Tail{i}", [(z - 0.13, 0.810 + k, 0.860 + k), (z + 0.09, 0.780 + k, 0.825 + k)], (97, 263), 2.6, us=9, vs=2, tone=V.TIN, rims="blr", back=True, thick=0.045, low=lambda th: -0.05 * np.clip(1 - near(th, 180) / 50, 0, 1), relief=lambda c: border(c, 0.034, 0.018, 0.010, "b")[0] + 0.016 * smooth(0.028, 0.014, np.hypot(np.abs(c.x) - c.width * 0.42, c.y - 0.06))))
    return parts


def nets_torso():
    """The cooper's staves over plain steel, and across them a net slung from his right shoulder to the left hip, corks along its edge."""
    parts = G.robe(NETS, G.folds(12, 0.02)) + hips(NE_SAIL) + [G.shell(T.STEEL, T.steel_edge()), gorget()] + scarf(NE_TEAL)
    boards_ = V.staves(0.21, x=lambda c: np.arctan2(c.P[..., 0], -np.abs(c.P[..., 1])) * 0.80)
    parts.append(limb("Barrel", over_chest(-0.52, 0.24, 0.070, 4), FULL, 5, us=G.TORSO_US, vs=4, tone=V.OAK, rims="t", back=True, thick=0.06, **boards_))
    for i, z in enumerate((0.06, -0.38)):
        parts.append(limb(f"Hoop{i}", over_chest(z, z + 0.10, 0.092, 2), FULL, 5, us=G.TORSO_US, vs=2, tone=T.TYRE, rims="bt", back=True, thick=0.03, relief=lambda c: 0.020 * smooth(0.028, 0.012, np.hypot(((c.u * 8) % 1 - 0.5) * c.width / 8, c.y - 0.05))))
    parts += heart(0.045, seat=T.TYRE)

    def sash(name, side):  # side = 1 in front; behind it is drawn in front and turned round
        line = [(-0.84, 0.80), (-0.66, 0.58), (-0.36, 0.30), (0.02, 0.02), (0.44, -0.24), (0.86, -0.44)]
        mid = [np.array(on_chest(side * x, z, 0.150 if z < 0.50 else 0.09 + 0.06 * (0.84 - abs(x)))) for x, z in line]
        d = np.array([0.52 * side, 0, 0.84]) * 0.185
        net = ribbon(name, [tuple(p) for p in mid], 0.37, V.flat("#17403C"), across=(0.52 * side, 0, 0.84), us=9, vs=3, thick=0.05, bow=0.03, rims="btlr", back=True, flip=side > 0, **V.netted(0.145, 0.016))
        out = [net] + [V.rope(f"{name}Edge{k}", [tuple(p + k * d - np.array([0, 0.02, 0])) for p in mid], 0.036, us=9) for k in (-1, 1)]
        return out + [V.cork(f"{name}Cork{i}", tuple(p - d - np.array([0, 0.055, 0])), 0.074, (0.84 * side, 0, -0.52)) for i, p in enumerate(mid[1:])]
    parts += sash("Net", 1) + K.turned(sash("NetBack", -1), 180)
    parts += [ring_rope("Belt0", -0.645, 1.02, 0.66, 0.066), ring_rope("Belt1", -0.530, 1.04, 0.68, 0.066)]
    x, y, z = -0.42, -0.79, -0.59
    parts.append(V.rope("Knot", [(x + 0.105 * math.cos(t), y - 0.02, z + 0.095 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)], 0.050, us=9))
    parts += [V.rope(f"End{i}", [(x, y, z), (x + dx, y - 0.05, z - 0.20), (x + dx * 1.5, y - 0.06, z - long)], 0.044, us=5) for i, (dx, long) in enumerate(((-0.08, 0.46), (0.07, 0.58)))]
    return parts


def nets_pauldron():
    """Tin cut into scales, nailed on in rows over a roll of tarred rope."""
    rows, up = V.tin(0.24, 0.165), lambda c: 1.0 * (c.P[..., 2] < 0.74)
    cap = limb("Tin", [(-0.02, 0.715, 0.715), (0.30, 0.725, 0.725), (0.54, 0.665, 0.665), (0.72, 0.50, 0.50), (0.81, 0.24, 0.24), (0.83, 0.004, 0.004)], FULL, 3.8, us=17, vs=7, tone=V.TIN, rims="b", back=True, thick=0.05, at=(0.05, 0), low=lambda th: 0.22 * A.window(th, -90, 38, 24), relief=lambda c: rows["relief"](c) * up(c), layers=lambda c, h: [(m * up(c), t) for m, t in rows["layers"](c, h)])
    lift = lambda x, y: 0.26 * float(A.window(np.array(math.degrees(math.atan2(x, -y))), -90, 38, 24))
    coil = [V.rope(f"Coil{i}", [(x + 0.05, y, z + lift(x, y)) for x, y in around(r, r, 3.8, 17)], 0.078, us=17, turn=0.17) for i, (z, r) in enumerate(((-0.08, 0.68), (-0.21, 0.655)))]
    return [G.arm(NE_TEAL, G.folds(12, 0.03)), cap] + coil


def nets_bracer():
    return G.low_sleeve(NE_TEAL, G.folds(10, 0.02)) + [G.vambrace(T.STEEL, T.steel_edge())] + [ring_rope(f"Bind{i}", z, 0.645, 0.645, 0.045, n=5.5) for i, z in enumerate((-0.13, -0.04))]


def nets_greave():
    return G.greave(T.STEEL, T.steel_edge(), None, V.TAR) + [ring_rope("Bind", -0.44, 0.635, 0.65, 0.045, n=5.5)]


# ===================================================================================== The keep (the Inquisition)
KE_STONE, KE_DARK = T.matte("#7E8084", "#C2C4C6", "#4A4B4F", rough=0.90, mottle=0.12, ), T.matte("#4C4E53", "#777A80", "#27282C", rough=0.90, mottle=0.12)
KE_PALE = T.matte("#B9BABB", "#D6D7D7", "#8E8F92", rough=0.92, edge=0)  # where weather and shoulders have rubbed the stone
KE_CLOTH, KE_IRON = replace(cloth("#26282C"), streak=0.02), K.Tone("#35373C", "#747880", "#16171A", rough=0.55, metal=0.70, streak=0.0, mottle=0.14, shine=0.10, edge=0.7)
KEEP = G.look(KE_STONE, KE_DARK, KE_IRON, KE_CLOTH, leather("#36373B"), "anvil", G.edged(), 4)


def dressed(high=0.27, wide=0.62, seed=1, sides="bt", lid=9.0):
    """dict(relief=, layers=): large dressed stones laid dry, their joints thin and dark."""
    def joint(c):
        row = np.floor(c.y / high)
        p = c.x / wide + 0.5 * (row % 2) + 0.13 * seed
        d = np.minimum(np.minimum(p - np.floor(p), np.ceil(p) - p) * wide, np.minimum(c.y / high - row, row + 1 - c.y / high) * high)
        flat = c.P[..., 2] < lid
        return smooth(0.014, 0.004, d) * flat, flat * (np.sin(np.floor(p) * 12.9 + row * 78.2 + seed) * 43758.5) % 1
    return dict(relief=lambda c: -0.022 * joint(c)[0] + 0.007 * joint(c)[1] - 0.016 * smooth(0.028, 0.0, border(c, sides=sides)[1]) + 0.006 * (noise(c.x, c.y, 8, 3) - 0.5) * (c.P[..., 2] < lid),
                layers=lambda c, h: [(0.75 * smooth(0.040, 0.012, border(c, sides=sides)[1] + 0.045 * (noise(c.x, c.y, 4, 6) - 0.5)), KE_PALE), (0.85 * joint(c)[0], KE_DARK), (0.22 * smooth(0.55, 0.95, joint(c)[1]), KE_DARK)])


def keep_helm():
    """A watch house: walls that narrow to the chin and come forward round one plain slit, under a steep roof with short eaves."""
    rows = [(-0.62, 0.635, 0.685), (-0.32, 0.690, 0.735), (0.08, 0.735, 0.775), (0.46, 0.715, 0.755), (0.62, 0.69, 0.73), (0.64, 0.004, 0.004)]
    slit = lambda c: opening(c, -1, 0.42, 0.035, 0.115)
    stone_ = dressed(0.31, 0.60, 2, "b")
    brow = lambda th, z: 0.175 * np.clip(1 - near(th, 0) / 58, 0, 1) * np.interp(z, [-0.60, 0.02, 0.13, 0.40], [0.15, 1, 1, 0])
    parts = helm_of(rows, 0.42, KE_STONE, 60, 4.2, stone_["relief"], stone_["layers"], lambda c: 1.3 * lipped(slit(c), 0.014), lambda c, h: [(0.9 * smooth(0.050, 0.040, slit(c)), KE_IRON), (hole(slit(c)), A.BLACK)], bulge=brow)
    course = lambda c: ((c.P[..., 2] - 0.62) / 0.145) % 1  # stone slates in level courses, their joints broken
    joint = lambda c: np.abs(((c.u * 24 + 0.5 * (np.floor((c.P[..., 2] - 0.62) / 0.145) % 2)) % 1) - 0.5) * c.width / 24
    up = lambda c: (c.P[..., 2] > 0.63) * (c.P[..., 2] < 1.13)
    slabs = lambda c: up(c) * (0.014 * (1 - course(c)) - 0.014 * smooth(0.010, 0.004, joint(c)))
    roof = limb("Roof", [(0.54, 0.775, 0.825), (0.61, 0.775, 0.825), (0.83, 0.53, 0.57), (1.08, 0.23, 0.25), (1.20, 0.004, 0.004)], FULL, 11, us=A.BOX, vs=[0, 0.12, 0.45, 0.80, 1], tone=KE_DARK, rims="b", back=True, thick=0.06, relief=slabs, layers=lambda c, h: [(0.8 * up(c) * np.maximum(smooth(0.10, 0.03, course(c)), smooth(0.012, 0.005, joint(c))), T.matte("#26272B", "#2E2F33", "#1C1D20", edge=0))])
    return parts + [roof]


def clasp(name, x, z):
    """One of the twelve."""
    at = on_chest(x, z, 0.02)
    return panel(name, at, [(-0.045, 0.105, 0.0), (0.045, 0.105, 0.0)], KE_IRON, us=3, vs=2, bow=0.0, thick=0.045, back=False, relief=lambda c: 0.014 * smooth(0.030, 0.016, np.abs(np.abs(c.x) - 0.060)))


def ring_on(name, at, out, r, tone=KE_IRON):
    """The ring of the watch houses."""
    return disc(name, at, out, r, [(1, -0.02), (0.97, 0.045), (0.72, 0.045), (0.68, -0.02)], tone, 18, rings=[0, 0.3, 0.7, 1])


def keep_torso():
    """Breast and back of dressed stone, closed by twelve clasps. Where the paladins carry their stone, a shut iron door."""
    wall = dressed(0.27, 0.62, 1)
    parts = G.robe(KEEP, G.folds(12, 0.02)) + hips(KE_CLOTH) + [G.shell(KE_STONE, wall["relief"], wall["layers"], keel=0.02)]
    y = on_chest(0, HEART[1], 0.0)[1]
    parts += [panel("Frame", (0, y, 0.36), [(-0.34, 0.29, -0.03), (0.34, 0.29, 0.0)], KE_DARK, us=3, vs=2, bow=0.02, thick=0.06, back=True, relief=lambda c: border(c, 0.05, 0.02, 0.012)[0]),
              panel("Door", (0, y, 0.36), [(-0.27, 0.205, -0.075), (0.27, 0.205, -0.045)], KE_IRON, us=3, vs=2, bow=0.02, thick=0.05, relief=lambda c: 0.020 * smooth(0.045, 0.030, np.abs(np.abs(c.y - 0.27) - 0.155)) + 0.020 * smooth(0.024, 0.010, np.hypot(np.abs(c.x) - 0.15, np.abs(c.y - 0.27) - 0.155)) - 0.008 * smooth(0.008, 0.003, np.abs(np.abs(c.x) - 0.07)), layers=lambda c, h: [(0.7 * smooth(0.034, 0.042, np.abs(np.abs(c.y - 0.27) - 0.155)) * 0.6, KE_DARK)])]
    parts += [clasp(f"Clasp{s}{i}", s * 0.50, -0.44 + 0.20 * i) for s in (-1, 1) for i in range(6)]
    pier = panel("Pier", (0, 0, 0), [(-0.50, 0.24, -0.69), (0.30, 0.22, -0.70), (0.74, 0.18, -0.62)], KE_DARK, us=3, vs=4, bow=0.0, back=True, thick=0.08, **dressed(0.27, 0.90, 3, "btlr"))
    parts += K.turned([pier, ring_on("KeyRing", (0, -0.74, 0.30), (0, -1, 0), 0.15)], 180)
    return parts + G.belt(KEEP.leather, KE_IRON, segs=4)


def keep_pauldron(left=False):
    """Two square steps without an ornament. Only the left one bears the ring."""
    out = (0.10, 0)
    step_ = lambda name, foot, top, r, tone, seed, lid: limb(name, [(foot, r, r + 0.01), (top - 0.10, r, r + 0.01), (top, r - 0.09, r - 0.08)] + ([(top + 0.01, 0.004, 0.004)] if lid else []), FULL, 10, us=A.BOX, vs=4 if lid else 3, tone=tone, rims="b", back=True, thick=0.06, at=out, **dressed(0.30, 0.66, seed, "b", lid=0.72))
    parts = [G.arm(KE_CLOTH, G.folds(12, 0.03)), step_("Low", -0.20, 0.16, 0.655, KE_DARK, 4, False), step_("High", 0.10, 0.80, 0.735, KE_STONE, 5, True)]
    return parts + ([ring_on("Ring", (0.32, -0.755, 0.42), (0, -1, 0), 0.19)] if left else [])


def keep_bracer():
    studs = lambda c: 0.022 * smooth(0.030, 0.014, np.hypot(((c.u * 8) % 1 - 0.5) * c.width / 8, np.minimum(c.eb, c.et) - 0.075))
    return G.low_sleeve(KE_CLOTH, G.folds(10, 0.02)) + [G.vambrace(KE_STONE, lambda c: -0.016 * smooth(0.028, 0.0, np.minimum(c.eb, c.et)) - 0.020 * smooth(0.012, 0.004, np.abs(c.y - c.height * 0.5)) + studs(c), lambda c, h: [(smooth(0.010, 0.020, studs(c)), KE_IRON), (0.8 * smooth(0.012, 0.004, np.abs(c.y - c.height * 0.5)), KE_DARK)], high=lambda th: 0.0 * th)]


def keep_greave():
    wall = dressed(0.30, 0.70, 6)
    return G.greave(KE_STONE, wall["relief"], wall["layers"], KEEP.leather)


BUILDERS = {
    "NamesPaladin": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=lambda: G.gauntlet(NAMES), Cuisse=lambda: thigh(shade(VIOLET, 0.8)), Greave=names_greave, Boot=lambda: G.shoe(NA_STRAP, plates=SLATE_DARK)),
    "FurnacePaladin": dict(Helm=furnace_helm, Torso=furnace_torso, Pauldron=furnace_pauldron, Bracer=furnace_bracer, Glove=lambda: G.soft_glove(shade(F.HIDE, 0.6)), Cuisse=lambda: thigh(shade(F.HIDE, 0.6)), Greave=furnace_greave, Boot=lambda: G.shoe(FU_PITCH, plates=F.IRON)),
    "BellsPaladin": dict(Helm=bells_helm, Torso=bells_torso, Pauldron=bells_pauldron, Bracer=bells_bracer, Glove=lambda: G.gauntlet(BELLS), Cuisse=lambda: thigh(BE_WHITE), Greave=bells_greave, Boot=lambda: G.shoe(BE_LEATHER, plates=T.SILVER)),
    "WheelPaladin": dict(Helm=wheel_helm, Torso=wheel_torso, Pauldron=wheel_pauldron, PauldronL=wheel_pauldron_left, Bracer=wheel_bracer, Glove=lambda: G.soft_glove(WH_BOOT), Cuisse=lambda: thigh(shade(WH_BLUE, 0.7)), Greave=wheel_greave, Boot=lambda: G.shoe(WH_BOOT)),
    "GardenPaladin": dict(Helm=garden_helm, Torso=garden_torso, Pauldron=garden_pauldron, Bracer=garden_bracer, Glove=lambda: G.soft_glove(GA_LEATHER), Cuisse=lambda: thigh(shade(GA_GREEN, 0.7)), Greave=garden_greave, Boot=lambda: G.shoe(GA_LEATHER)),
    "NetsPaladin": dict(Helm=nets_helm, Torso=nets_torso, Pauldron=nets_pauldron, Bracer=nets_bracer, Glove=lambda: G.soft_glove(V.TAR), Cuisse=lambda: thigh(shade(NE_SAIL, 0.8)), Greave=nets_greave, Boot=lambda: G.shoe(V.TAR)),
    "KeepInquisitor": dict(Helm=keep_helm, Torso=keep_torso, Pauldron=keep_pauldron, PauldronL=lambda: keep_pauldron(True), Bracer=keep_bracer, Glove=lambda: G.gauntlet(KEEP), Cuisse=lambda: thigh(shade(KE_CLOTH, 0.8)), Greave=keep_greave, Boot=lambda: G.shoe(KEEP.leather, plates=KE_DARK)),
}
DRAPES = {"NamesPaladin": [("NamesSkirt", "#FFFFFF")], "FurnacePaladin": [("ForgeApron", "#FFFFFF")], "BellsPaladin": [("BellSkirt", "#FFFFFF")], "WheelPaladin": [("RoadCoat", "#FFFFFF")], "GardenPaladin": [("FurrowSkirt", "#FFFFFF")], "NetsPaladin": [("SailSkirt", "#FFFFFF")], "KeepInquisitor": [("KeepCoat", "#FFFFFF")]}  # drawn in ../cloth/panel_cloths.py
HINGES = {name + "Helm": A.hinge(0.14) for name in BUILDERS if name not in ("WheelPaladin", "GardenPaladin", "NetsPaladin")}
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
ITEMS = {name: K.thrift(build) for name, build in ITEMS.items()}
