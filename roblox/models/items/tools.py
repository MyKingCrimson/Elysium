"""Forged tools: pickaxe, smithing hammer, hatchet (CraftConfig.Smithing.Types).

Purpose: one model per tool type; the head is neutral metal, tinted in game by
the bar it was forged from, so all tiers share one mesh and one map set.
Dependencies: forge.py, parts.py. Public API: ITEMS (name -> builder).
"""
from __future__ import annotations

import forge
import parts as P


def pickaxe():
    xs = [-1.25, -1.05, -0.7, -0.3, 0, 0.3, 0.7, 1.05, 1.22]
    head = forge.sweep("Head", "Metal", [(-0.085, -0.085), (0.085, -0.085), (0.085, 0.085), (-0.085, 0.085)],
                       [(x, 0, 1.14 - 0.3 * (x / 1.2) ** 2) for x in xs],
                       [(0, 0), (0.4, 0.4), (0.8, 0.85), (1.15, 1.2), (1.5, 1.7), (1.15, 1.2), (0.85, 0.8), (1.0, 0.35), (1.15, 0.1)],
                       side=(0, 1, 0))
    collar = forge.lathe("Collar", "Metal", [(0.13, 0.9), (0.17, 0.94), (0.17, 1.0), (0.13, 1.02)], 10, squash=0.85)
    return [P.shaft("Haft", -1.7, 1.36, 0.09, swell=1.25, squash=0.78), P.grip("Wrap", -1.55, -0.95, 0.105), head, collar]


def hammer():
    section = [(-0.16, -0.14), (0.16, -0.14), (0.16, 0.14), (-0.16, 0.14)]
    head = forge.sweep("Head", "Metal", section, [(x, 0, 0.95) for x in (-0.42, -0.38, -0.12, 0.12, 0.3, 0.44)],
                       [(0.85, 0.85), (1, 1), (0.9, 0.9), (0.9, 0.9), (0.7, 0.8), (0.12, 0.75)], side=(0, 1, 0))  # flat face and cross peen
    return [P.shaft("Haft", -0.9, 1.12, 0.075, swell=1.2, squash=0.8), P.grip("Wrap", -0.8, -0.3, 0.085), head]


def hatchet():
    return [P.shaft("Haft", -0.9, 1.15, 0.075, swell=1.3, squash=0.75), P.grip("Wrap", -0.8, -0.35, 0.085),
            P.socket("Eye", 0.78, 1.12, 0.1, 0.09), P.axe_bit("Bit", 0.95, 0.55, 0.6, beard=0.2)]


ITEMS = {"Pickaxe": pickaxe, "Hammer": hammer, "Hatchet": hatchet}
