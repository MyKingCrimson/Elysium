"""Quest objects that stand in the world or are carried in a bag, never worn.

Purpose: the Brewham road fund's chest (quest second_pour; item RoadFundChest).
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_brewham.py (box helper). Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import forge
import sculpt as S
from npc_brewham import IRON, OAK, _box

WORKSHOP = S


def road_fund_chest():
    """Small, iron-bound, two locks and a slot in the lid. In studs, standing on its base."""
    body = [_box("Chest", "Timber", OAK, (0, 0, 0.32), (0.56, 0.36, 0.3)), _box("Lid", "Timber", OAK, (0, 0, 0.72), (0.59, 0.385, 0.11))]
    bands = [_box(f"Band{x}", "Iron", IRON, (x, 0, 0.42), (0.055, 0.395, 0.425)) for x in (-0.36, 0.36)]
    corners = [_box(f"Foot{x}{y}", "Iron", IRON, (x, y, 0.07), (0.07, 0.07, 0.07)) for x in (-0.5, 0.5) for y in (-0.31, 0.31)]
    slot = [_box("SlotPlate", "Iron", IRON, (0, 0, 0.835), (0.2, 0.08, 0.015)), _box("Slot", "Iron", "Iron#24211E~r1.3", (0, 0, 0.85), (0.13, 0.016, 0.006))]
    locks = [_box(f"Lock{x}", "Iron", "Iron#A8A49C~r1~w0.6~h0.2", (x, -0.385, 0.52), (0.09, 0.03, 0.12)) for x in (-0.15, 0.15)]
    holes = [S.stud((x, -0.42, 0.5), 0.028, "Iron#24211E~r1.3", 0) for x in (-0.15, 0.15)]
    rivets = [S.stud((x, y * 0.4, z), 0.024, IRON, 0 if y < 0 else 180) for x in (-0.36, 0.36) for y in (-1, 1) for z in (0.16, 0.36, 0.72)]
    rings = [S.bar(f"Grip{x}", "Iron", [(x, -0.14, 0.44), (x * 1.1, -0.12, 0.3), (x * 1.1, 0.12, 0.3), (x, 0.14, 0.44)], [(0.022, 0.022)] * 4, segs=5, square=2, side=(1, 0, 0), fine_family=IRON) for x in (-0.57, 0.57)]
    return [body, bands, corners, slot, locks, holes, rivets, rings]


ITEMS = {"RoadFundChest": road_fund_chest}
MAP_SIZE = {"RoadFundChest": 256}
S.CAGE_OF["RoadFundChest"] = 0.06
