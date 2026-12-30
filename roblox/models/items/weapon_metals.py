"""Trial of per-metal weapons: three shapes in three crafts (metalwork.py).

Purpose: builds "<Weapon><Metal>" models for review. Dependencies: weapons.py, metalwork.py.
Public API: ITEMS, WORKSHOP. Usage: python build.py weapon_metals <out> --only LongswordCopper
"""
import sculpt
from weapons import METAL_ITEMS as ITEMS  # noqa: F401

WORKSHOP = sculpt
