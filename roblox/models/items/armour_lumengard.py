"""The paladins of Lumengard, second design: one forged harness (camps_plate.py), finished by the smith of each camp. His sets.

Purpose: the owner found the first seven "too bricky"; here the faith is told in the metalwork, not in copied walls and ovens. First two camps, the others after the owner's yes.
Dependencies: camps_plate.py, armour_regalia.py, armour_shapes.py, armour_smith.py, plate.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_regalia as G
import armour_shapes as S
import armour_smith as A
import camps_plate as P
import plate as K
from armour_cuts import shade
from armour_hunt import cloth, leather
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ribbon, ridge, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
hole = lambda d: smooth(0.004, -0.004, d)

# ===================================================================================== The wall of names (Thanatos)
VIOLET = replace(cloth("#4C3668"), streak=0.02)
FRONT = lambda c: c.P[..., 1] < 0


def names_dress(where, sides):
    """Blued steel with the names of the fallen engraved along the edges: whoever wears it carries them back to the wall."""
    edge = P.rolled(sides)
    bands = {"cap": dict(seed=3, margin=0.09), "lame": None, "fauld": None, "vambrace": dict(seed=5, margin=0.085), "greave": dict(seed=9, margin=0.09), "tasset": None, "cuisse": None, "plackart": None,
             "breast": dict(seed=7, level=0.20, rows=2, high=0.155, where=lambda c: (np.abs(c.P[..., 0]) > 0.24) & (np.abs(c.P[..., 0]) < 0.80)), "back": dict(seed=11, level=0.02, rows=4, high=0.155, where=lambda c: (c.P[..., 1] > 0) & (np.abs(c.P[..., 0]) < 0.66))}
    band = bands.get(where)
    if not band:
        fine = lambda c: border(c, 0.085, 0.010, 0.0, "t")[1] if where == "plackart" else c.e
        return edge, lambda c, h: [(0.9 * smooth(0.010, 0.005, np.abs((c.et if where == "plackart" else c.eb) - 0.085)), P.SILVER_LINE)] if where in ("plackart", "lame", "fauld") else []
    relief, ink = P.names_band(**band)
    return (lambda c: edge(c) + relief(c)), ink


NAMES = P.Camp(P.BLUED, P.BLUED_DEEP, VIOLET, leather("#2B2730"), P.SILVER_LINE, names_dress, comb=0.075,
               crest=lambda th: 0.42 * np.clip(1 - near(th, 0) / 50, 0, 1) ** 0.75)


def names_helm():
    """A bascinet drawn up to a point; the visor pushed forward to a keel, one sight, and a single name under it."""
    rows = [(-0.56, 0.700, 0.745), (-0.28, 0.715, 0.765), (0.08, 0.715, 0.765), (0.36, 0.665, 0.710), (0.62, 0.520, 0.555), (0.86, 0.320, 0.340), (1.04, 0.140, 0.150), (1.15, 0.004, 0.004)]
    prow = lambda th, z: 0.17 * np.clip(1 - near(th, 0) / 56, 0, 1) ** 1.1 * np.interp(z, [-0.56, -0.18, 0.10, 0.30], [0.35, 1.0, 0.70, 0.10])
    x, z = (lambda c: np.abs(c.P[..., 0])), (lambda c: c.P[..., 2])
    sight = lambda c: np.maximum(np.maximum(0.045 - x(c), x(c) - 0.50), np.abs(z(c) - 0.115 - 0.05 * x(c)) - 0.034)
    breath = lambda c: np.min([np.hypot(x(c) - a, z(c) - b) - 0.020 for a, b in ((0.12, -0.10), (0.20, -0.07), (0.28, -0.10), (0.16, -0.17), (0.24, -0.17), (0.20, -0.24))], axis=0)
    write, ink = P.names_band(0.150, seed=9, level=-0.47, where=lambda c: x(c) < 0.42)
    visor = (lambda c: P.rolled("btlr", 0.040)(c) + P.slot(sight(c)) - 0.03 * hole(breath(c)) + write(c), lambda c, h: ink(c, h) + [(np.maximum(hole(sight(c)), hole(breath(c))), A.BLACK)])
    keel = lambda c: 0.030 * smooth(0.050, 0.0, x(c)) * (z(c) > 0.30) + P.rolled("b", 0.040)(c)
    parts = P.skull_and_visor(rows, 0.32, P.BLUED, P.BLUED_DEEP, 66, 2.5, prow, (keel, None), visor)
    write2, ink2 = P.names_band(0.145, margin=0.045, seed=13)
    parts.append(limb("BrowBand", [(0.30, 0.735, 0.785), (0.52, 0.640, 0.685)], (-74, 74), 2.5, us=11, vs=2, tone=P.BLUED, rims="btlr", back=True, thick=0.035, high=lambda th: 0.16 * np.clip(1 - near(th, 0) / 30, 0, 1), relief=lambda c: P.rolled("bt", 0.026)(c) + write2(c), layers=ink2))
    return parts + [P.mail("Aventail", [(-0.76, 0.860, 0.900), (-0.60, 0.790, 0.835), (-0.42, 0.735, 0.780)], n=2.7, us=19)]


def names_torso():
    parts = P.torso(NAMES)
    swag = [(-0.60, -0.795, 0.40), (-0.42, -0.850, 0.20), (-0.21, -0.905, 0.09), (0, -0.935, 0.05), (0.21, -0.905, 0.09), (0.42, -0.850, 0.20), (0.60, -0.795, 0.40)]
    parts.append(P.chain("Chain", swag, us=13))
    parts += [P.name_plate(f"Tag{i}", (x, y - 0.030, z - 0.01), seed=20 + i, out=-0.02) for i, (x, y, z) in enumerate(swag[1:-1])]
    return parts


# ===================================================================================== The furnace (Agni)
RED = replace(cloth("#7A2C20"), streak=0.02)
FU_HIDE = leather("#4A2A20")


def furnace_dress(where, sides):
    """Iron as it left the fire: scale on the broad plates, the colours of tempering run in from every edge. Nothing is gilt, nothing is painted."""
    edge, beat = P.rolled(sides), P.hammered(4, 0.012)
    return (lambda c: edge(c) + beat(c)), P.temper(sides, 1.15 if where in ("cap", "plackart", "tasset", "breast") else 0.80, 5)


def tongues(th):
    """Three tongues of flame, the middle one highest: the edge of the plackart cut by a smith who prays at a fire."""
    a = near(th, 0)
    return np.maximum(0.40 * np.clip(1 - a / 15, 0, 1) ** 0.8, 0.24 * np.clip(1 - np.abs(a - 31) / 14, 0, 1) ** 0.8)


FURNACE = P.Camp(P.SCALED, P.SCALED_DEEP, RED, FU_HIDE, P.MAIL, furnace_dress, crest=tongues, comb=0.0, lames=4)


def furnace_helm():
    """A barred helm, round as a pot so blows glance off: hot iron spits, so a smith of Agni sees through bars and not through a slit."""
    rows = [(-0.56, 0.715, 0.760), (-0.28, 0.730, 0.780), (0.10, 0.730, 0.780), (0.38, 0.690, 0.735), (0.62, 0.540, 0.575), (0.78, 0.320, 0.340), (0.850, 0.004, 0.004)]
    prow = lambda th, z: 0.10 * np.clip(1 - near(th, 0) / 60, 0, 1) * np.interp(z, [-0.56, -0.25, 0.10, 0.34], [0.6, 1.0, 0.8, 0.2])
    x, z = (lambda c: np.abs(c.P[..., 0])), (lambda c: c.P[..., 2])
    window = lambda c: (np.sqrt((x(c) / 0.52) ** 2.6 + (np.abs(z(c) - 0.05) / 0.245) ** 2.6) - 1) * 0.24
    paint = P.temper("btlr", 0.9, 8)
    visor = (lambda c: P.rolled("btlr", 0.040)(c) + ridge(window(c) - 0.030, 0.030, 0.022) - 0.05 * hole(window(c)) + P.hammered(4)(c) * (window(c) > 0.05), lambda c, h: paint(c, h) + [(hole(window(c)), A.BLACK)])
    bars = []
    skin = lambda a, h, out=0.0: (a, -(0.780 + 0.100 * (1 - abs(a) / 0.62)) * (1 - (abs(a) / 0.80) ** 2.6) ** (1 / 2.6) - out, h)
    for i, a in enumerate((-0.39, -0.26, -0.13, 0.0, 0.13, 0.26, 0.39)):
        tall = 0.245 * (1 - (abs(a) / 0.52) ** 2.6) ** (1 / 2.6)
        bars.append(roll(f"Bar{i}", [skin(a, 0.05 - tall - 0.03, 0.03), skin(a, 0.05 - tall * 0.4, 0.085), skin(a, 0.05 + tall * 0.4, 0.085), skin(a, 0.05 + tall + 0.03, 0.03)], 0.026, P.SCALED, us=5, sides=5, layers=lambda c, h: [(0.6 * smooth(0.30, 0.10, np.abs(c.v - 0.5)), P.BLUE_HEAT)]))
    bars.append(roll("Cross", [skin(a, 0.05, 0.115) for a in (-0.50, -0.26, 0, 0.26, 0.50)], 0.024, P.SCALED, us=5, sides=5))
    skull = furnace_dress("skull", "b")
    parts = P.skull_and_visor(rows, 0.36, P.SCALED, P.SCALED_DEEP, 66, 2.6, prow, skull, visor, extra=bars)
    comb = ribbon("Comb", [(0, -0.70, 0.46), (0, -0.52, 0.72), (0, -0.20, 0.895), (0, 0.15, 0.900), (0, 0.50, 0.74), (0, 0.72, 0.44), (0, 0.795, 0.10)], 0.11, P.SCALED_DEEP, across=(1, 0, 0), us=9, vs=3, thick=0.05, bow=0.055, rims="btlr", back=True, flip=True, relief=P.hammered(6), layers=P.temper("l", 0.35, 9))
    lames = [limb(f"Nape{i}", [(z0, a, b), (z0 + 0.17, a - 0.05, b - 0.05)], (80, 280), 2.6, us=13, vs=2, tone=P.SCALED_DEEP, rims="blr", back=True, thick=0.045, relief=P.rolled("b", 0.034), layers=P.temper("b", 0.7, 10 + i)) for i, (z0, a, b) in enumerate(((-0.62, 0.805, 0.865), (-0.76, 0.845, 0.915)))]
    return parts + [comb] + lames + [limb("Bevor", [(-0.80, 0.80, 0.90), (-0.60, 0.755, 0.850), (-0.46, 0.725, 0.810)], (-84, 84), 2.6, us=11, vs=3, tone=P.SCALED, rims="btlr", back=True, thick=0.045, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=P.rolled("bt", 0.036), layers=P.temper("b", 0.9, 12))]


def furnace_torso():
    return P.torso(FURNACE)


def his(m, helm, body):
    return dict(Helm=helm, Torso=body, Pauldron=lambda: P.pauldron(m), Bracer=lambda: P.bracer(m), Glove=lambda: P.glove(m), Cuisse=lambda: P.cuisse(m), Greave=lambda: P.greave(m), Boot=lambda: P.boot(m))


BUILDERS = {"NamesKnight": his(NAMES, names_helm, names_torso), "FurnaceKnight": his(FURNACE, furnace_helm, furnace_torso)}
DRAPES = {"NamesKnight": [("NamesCoat", "#FFFFFF")], "FurnaceKnight": [("SmelterCoat", "#FFFFFF")]}  # drawn in ../cloth/panel_cloths.py
HINGES = {name + "Helm": A.hinge(0.14) for name in BUILDERS}
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
ITEMS = {name: K.thrift(build) for name, build in ITEMS.items()}
