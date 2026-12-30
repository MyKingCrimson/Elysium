"""Armour of Lumengard's camps: the paladins of six faiths who supply the Wall, and the Inquisition that watches them. His seven sets.

Purpose: each set is one idea taken from its camp's work (sketch sheet 2, owner's yes of Dec 30); hers are in armour_ladies_camps.py.
Dependencies: camps_kit.py, plate.py, armour_regalia.py, armour_cuts.py, armour_hunt.py, armour_shapes.py, armour_smith.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

from dataclasses import replace

import numpy as np

import armour_hunt as H
import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_cuts import shade
from armour_hunt import leather
from armour_smith import FULL, border, near
from camps_kit import BREAK, RULE, SLATE, SLATE_DARK, SLATE_PALE, VIOLET, bare, names_ink, names_rows, split, tablet, wall_stone
from plate import disc, groove, limb, panel, ridge, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py

# ===================================================================================== The wall of names (Thanatos)
NA_STRAP = leather("#2B2730")
NAMES = G.look(SLATE, SLATE_DARK, SLATE_PALE, VIOLET, NA_STRAP, "spire", bare()["relief"], 4)


def names_helm():
    """A gravestone worn as a helm: one thick slab with a pointed head, running back to the ears. One name stands under the slit, two lines wait."""
    HALF, SHOULDER, APEX, FOOT, FRONT = 0.72, 0.60, 1.22, -0.62, -0.80
    lay = dict(level=-0.29, rows=1, empty=0, seed=9, high=0.17, margin=0.0, top=0.0)

    def cut(c):  # the slit and the waiting lines
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.slit = np.maximum(a - 0.46, np.abs(z - 0.085) - 0.045)
        c.wait = np.maximum(smooth(0.010, 0.004, np.abs(z + 0.38)), smooth(0.010, 0.004, np.abs(z + 0.48))) * smooth(0.40, 0.39, a)
        return split(c, 9)[0] - 0.045 * smooth(0.006, -0.006, c.slit) - 0.006 * c.wait + names_rows(c, **lay) * (a < 0.42)
    ink = lambda c: [(m * (np.abs(c.P[..., 0]) < 0.42), t) for m, t in names_ink(c, **lay)]
    outline = np.array([(-HALF + 0.04, FOOT), (-HALF, 0.0), (-HALF, SHOULDER), (0, APEX), (HALF, SHOULDER), (HALF, 0.0), (HALF - 0.04, FOOT)])
    stations = np.array([0, 0.16, 0.32, 0.5, 0.68, 0.84, 1])

    def side(u, v):  # the thickness of the stone: round its outline, from the face back to the ears
        x, z = np.interp(u, stations, outline[:, 0]), np.interp(u, stations, outline[:, 1])
        deep = np.interp(z, [FOOT, 0, SHOULDER, APEX], [FRONT + 0.05, FRONT, FRONT + 0.02, FRONT - 0.03])
        far = np.interp(z, [FOOT, 0, SHOULDER, APEX], [-0.06, -0.06, -0.08, -0.34])
        return np.stack([x, deep + (far - deep) * v, z], -1)

    def front(u, v):  # the same outline, filled
        z = FOOT + (SHOULDER + (APEX - SHOULDER) * (1 - np.abs(2 * u - 1)) - FOOT) * v
        half = np.interp(z, [FOOT, 0, SHOULDER], [HALF - 0.04, HALF, HALF])
        return np.stack([(2 * u - 1) * half, np.interp(z, [FOOT, 0, SHOULDER, APEX], [FRONT + 0.05, FRONT, FRONT + 0.02, FRONT - 0.03]) - 0.05 * (1 - (2 * u - 1) ** 2) * smooth(APEX, SHOULDER - 0.2, z), z], -1)
    face = K.surface("Mask", front, [0, 0.12, 0.31, 0.5, 0.69, 0.88, 1], [0, 0.22, 0.45, 0.7, 1], SLATE_PALE, rims="", weight=1.5, relief=cut,
                     layers=lambda c, h: [(0.5 * split(c, 9)[1], BREAK)] + ink(c) + [(0.8 * c.wait, RULE), (smooth(0.004, -0.004, c.slit), A.BLACK)])
    walls = K.surface("Stone", side, stations, 3, SLATE, thick=0.06, rims="t", back=True, **bare(14, "bt"))
    hood = [(-0.72, 0.80, 0.88), (-0.40, 0.765, 0.80), (0.02, 0.76, 0.77), (0.36, 0.755, 0.77), (0.64, 0.63, 0.69), (0.86, 0.36, 0.44), (0.99, 0.004, 0.004)]
    fall = lambda c: 0.034 * np.abs(np.sin(c.u * np.pi * 13 + 0.7 * np.sin(c.y * 2.2))) ** 1.5 * smooth(0.78, 0.35, c.v) - 0.010 * smooth(0.07, 0.05, c.eb)
    cowl = limb("Cowl", hood, FULL, 2.8, us=[-180, -156, -132, -110, -94, -84, -60, -30, 0, 30, 60, 84, 94, 110, 132, 156, 180], vs=8, tone=replace(VIOLET, streak=0.02), rims="b", back=True, thick=0.045, relief=fall,
                low=lambda th: 0.90 * smooth(94, 84, near(th, 0)) - 0.10 * np.clip(1 - near(th, 180) / 60, 0, 1), bulge=lambda th, z: -0.14 * A.window(th, 0, 76, 16) * smooth(0.90, 0.60, z), layers=lambda c, h: [(0.8 * smooth(0.06, 0.05, c.eb), shade(VIOLET, 0.6))])  # one cloth from crown to shoulders, cut open for the stone
    down = [limb("Row", [(-0.68, 0.84, 0.945), (-0.26, 0.80, 0.855)], (155, 205), 2.8, us=3, vs=2, tone=SLATE, rims="btlr", back=True, thick=0.045, **tablet(0, 23, 0.17, 0.05, 0.05))]
    return [cowl] + down + A.visor(face, walls)


def hips(tone):
    """Cloth over the hips, where the skirt lifts in a run and the underarmour would show."""
    return [limb("Hips", [(-1.42, 0.985, 0.525), (-1.16, 1.005, 0.56)], FULL, 7, us=G.TORSO_US, vs=2, tone=tone, rims="", relief=G.folds(14, 0.02))]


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


BUILDERS = {
    "NamesPaladin": dict(Helm=names_helm, Torso=names_torso, Pauldron=names_pauldron, Bracer=names_bracer, Glove=lambda: G.gauntlet(NAMES), Cuisse=lambda: G.thigh(shade(VIOLET, 0.8), G.folds(12, 0.03)), Greave=names_greave, Boot=lambda: G.shoe(NA_STRAP, plates=SLATE_DARK)),
}
DRAPES = {"NamesPaladin": [("NamesSkirt", "#FFFFFF")]}  # drawn in ../cloth/panel_cloths.py
HINGES = {name + "Helm": A.hinge(0.14) for name in BUILDERS}
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
ITEMS = {name: K.thrift(build) for name, build in ITEMS.items()}
