"""Forged tools: pickaxe, smithing hammer, hatchet (CraftConfig.Smithing.Types).

Purpose: one model per tool type; the head is neutral metal, tinted in game by
the bar it was forged from, so all tiers share one mesh and one map set.
Dependencies: sculpt.py, weapon_kit.py, weapons.py (axe bit and eye).
Public API: ITEMS (name -> builder), WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np

import metalwork as M
import sculpt as S
import weapon_kit as K
from weapon_kit import curve
from weapons import _bit, _eye

WORKSHOP = S  # build.py and pack.py bake these through sculpt.py


def pickaxe():
    """A miner's pick: one spike, one chisel, drawn out of a square eye."""
    spike = S.bar("Spike", "Metal", [(-1.25, 0, 0.78), (-1.0, 0, 0.92), (-0.6, 0, 1.06), (-0.12, 0, 1.13)], [(0.006, 0.006), (0.04, 0.045), (0.065, 0.085), (0.1, 0.14)], fine_family=K.BODY)
    chisel = S.bar("Chisel", "Metal", [(0.12, 0, 1.13), (0.6, 0, 1.07), (0.98, 0, 0.93), (1.22, 0, 0.8)], [(0.1, 0.14), (0.08, 0.085), (0.11, 0.045), (0.13, 0.006)], fine_family=K.BODY)
    eye = S.bar("Eye", "Metal", [(-0.17, 0, 1.13), (-0.13, 0, 1.13), (0.13, 0, 1.13), (0.17, 0, 1.13)], [(0.11, 0.15), (0.145, 0.2), (0.145, 0.2), (0.11, 0.15)], fine_family=K.SUNK, square=6)
    for part in (spike[1], chisel[1]):
        part["head"] = True  # carries a metal's pattern, see metalwork.py
    wedges = [S.stud((0, y * 0.142, z), 0.03, "Metal#6A6664", 0 if y < 0 else 180) for y in (-1, 1) for z in (1.04, 1.22)]
    return [K.haft("Haft", -1.7, 1.42, curve((-1.7, 0.125), (-1.45, 0.1), (0.3, 0.092), (1.42, 0.1)), squash=0.8, stations=(-1.7, -1.45, 0.3, 1.42), wraps=((-1.5, -0.8),)),
            K.langets(0.55, 0.95, 0.072, rivets=2) if not M.current() else M.collar(0.7, 0.92, 0.1, 0.8), spike, chisel, eye, wedges]


def hammer():
    """A smith's cross-peen: a crowned square face, a wedge behind it, a waisted eye."""
    z = 0.95
    head = S.bar("Head", "Metal", [(x, 0, z) for x in (-0.46, -0.42, -0.24, -0.13, 0.13, 0.24, 0.44)],
                 [(0.14, 0.14), (0.175, 0.175), (0.17, 0.17), (0.125, 0.14), (0.125, 0.14), (0.13, 0.15), (0.15, 0.025)], fine_family=K.BODY, square=5)
    head[1]["head"] = True
    face = S.detail(S.forge.sweep("Face", K.EDGE, [(-0.13, -0.13), (0.13, -0.13), (0.13, 0.13), (-0.13, 0.13)], [(-0.475, 0, z), (-0.45, 0, z)], side=(0, 1, 0)))
    lines = [S.detail(S.forge.sweep(f"Line{i}", K.INK, [(-0.177, -0.177), (0.177, -0.177), (0.177, 0.177), (-0.177, 0.177)], [(x, 0, z), (x + 0.012, 0, z)], side=(0, 1, 0))) for i, x in enumerate((-0.36, -0.33))]
    return [K.haft("Haft", -0.9, 1.16, curve((-0.9, 0.105), (-0.65, 0.082), (0.3, 0.078), (1.16, 0.085)), squash=0.8, stations=(-0.9, -0.65, 0.3, 1.16), wraps=((-0.75, -0.2),)), M.collar(0.6, 0.78, 0.084, 0.8), head, face, lines]


def hatchet():
    """A woodsman's hatchet: a small bearded bit, a hammer poll, a fawn-foot haft."""
    m = S.Mask(400, 400)
    if not M.current():  # a metal's own pattern takes the mark's place
        m.wedge(0.3, 0.5, 0.26, 0.12, 90, 3)
    sway = lambda z: 0.07 * np.sin((z + 0.9) / 2.05 * 2 * math.pi)
    return [K.haft("Haft", -0.9, 1.18, curve((-0.9, 0.115), (-0.7, 0.085), (0.2, 0.082), (1.18, 0.085)), squash=0.75, stations=(-0.9, -0.76, -0.6, -0.4, -0.15, 0.1, 0.35, 0.6, 0.85, 1.18), wraps=((-0.68, -0.2),), centre=sway),
            _eye(0.78, 1.12, 0.17, 0.1), _bit(0.95, 0.34, 0.45, -0.42, 0.26, 0.07, 0.07, 0.03, 0.05, (0, 0.2, 0.5, 0.8, 1), (0, 0.3, 0.55, 0.78, 0.92, 1), m, beard=0.6, temper=0.07)]


ITEMS = {"Pickaxe": pickaxe, "Hammer": hammer, "Hatchet": hatchet}
METAL_ITEMS = {f"{name}{metal}": M.work(build, metal) for name, build in ITEMS.items() for metal in M.CRAFTS}  # see weapon_metals.py
