"""Forged weapons and tools as each metal's own smith makes them (metalwork.py).

Purpose: one model "<Weapon><Metal>" for every forged type and metal, picked in
game by ItemModels.nameFor and named in CFG.Forged there.
Dependencies: weapons.py, tools.py, metalwork.py. Public API: ITEMS, WORKSHOP.
Usage: python build.py weapon_metals <out> --only SwordCopper
"""
import sculpt
import tools
import weapons

ITEMS = {**weapons.METAL_ITEMS, **tools.METAL_ITEMS}
WORKSHOP = sculpt
