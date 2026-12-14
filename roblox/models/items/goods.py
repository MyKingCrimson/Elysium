"""Carried goods: consumables, bags, jewellery, worn accessories and a saddle.

Purpose: the remaining item kinds of ItemData and EquipmentData. Bands and
stones are pale and tinted in game, so every ring shares one mesh.
Dependencies: forge.py, parts.py. Public API: ITEMS, UNIT_OF, MAP_SIZE.
"""
from __future__ import annotations

import math

import forge
import parts as P

LINEN, WOOL, FEY = "Cloth#D8CFBC", "Cloth#5E5A4E", "Cloth#5A4A72"
BOXY = 5.0


def bandage():
    roll = forge.place(forge.lathe("Roll", LINEN, [(0.1, -0.3), (0.3, -0.3), (0.31, -0.26), (0.31, 0.26), (0.3, 0.3), (0.1, 0.3)], 14), rot=(90, 0, 0))
    tail = forge.sweep("Tail", LINEN, [(-0.28, -0.012), (0.28, -0.012), (0.28, 0.012), (-0.28, 0.012)],
                       [(0.3, 0, -0.05), (0.34, 0, -0.26), (0.5, 0, -0.31), (0.8, 0, -0.3)], side=(0, 1, 0))
    return [roll, tail]


def ration():
    loaf = forge.lathe("Loaf", "Food#B98A52", [(0, -0.2), (0.3, -0.18), (0.42, -0.02), (0.36, 0.14), (0.18, 0.22), (0, 0.24)], 12, squash=0.62)
    cuts = [forge.place(forge.sweep(f"Cut{i}", "Food#8A6238", [(-0.02, -0.015), (0.02, -0.015), (0.02, 0.015), (-0.02, 0.015)],
                                    [(-0.16, 0, 0.0), (0, 0, 0.03), (0.16, 0, 0.0)], side=(0, 1, 0)), at=(0, (i - 1) * 0.11, 0.2), rot=(0, 0, 25)) for i in range(3)]
    apple = forge.place(forge.lathe("Apple", "Food#9A5A48", [(0, -0.07), (0.12, -0.06), (0.15, 0), (0.12, 0.06), (0, 0.05)], 10), at=(0.5, -0.1, -0.12))
    return [loaf, apple] + cuts


def flask():
    glass = forge.lathe("Glass", "Gem", [(0, -0.34), (0.2, -0.33), (0.3, -0.18), (0.3, 0.0), (0.2, 0.16), (0.09, 0.26), (0.09, 0.4), (0.11, 0.42)], 12)
    cork = forge.lathe("Cork", "Timber", [(0.085, 0.4), (0.1, 0.42), (0.11, 0.52), (0, 0.53)], 8)
    cord = forge.lathe("Cord", "Leather", [(0.095, 0.28), (0.115, 0.29), (0.115, 0.33), (0.095, 0.34)], 8)
    return [glass, cork, cord]


def bag(body: str, buckle: str):
    def build():
        sack = forge.lathe("Sack", body, [(0.3, -0.42), (0.46, -0.36), (0.5, -0.1), (0.46, 0.2), (0.4, 0.3), (0.2, 0.34)], 14, squash=0.55, square=4)
        flap = forge.lathe("Flap", body, [(0.42, 0.0), (0.5, 0.04), (0.5, 0.26), (0.43, 0.36), (0.2, 0.38)], 14, squash=0.6, square=4)
        clasp = forge.place(forge.lathe("Clasp", buckle, [(0, -0.02), (0.07, -0.02), (0.08, 0), (0.07, 0.02), (0, 0.02)], 8), at=(0, -0.31, 0.04), rot=(90, 0, 0))
        strap = forge.sweep("Strap", "Leather", [(-0.04, -0.012), (0.04, -0.012), (0.04, 0.012), (-0.04, 0.012)],
                            [(0.46 * math.cos(a), 0, 0.3 + 0.5 * math.sin(a)) for a in (math.radians(d) for d in range(0, 181, 30))], side=(0, 1, 0), cap=False)
        return [sack, flap, clasp, strap]
    return build


def ring():
    hoop = forge.sweep("Band", "Metal", [(-0.035, -0.05), (0.035, -0.05), (0.045, 0), (0.035, 0.05), (-0.035, 0.05)],
                       [(0.2 * math.cos(a), 0, 0.2 * math.sin(a)) for a in (math.radians(d) for d in range(0, 361, 30))], side=(0, 1, 0), cap=False)
    stone = forge.place(forge.lathe("Stone", "Gem", [(0, -0.05), (0.07, 0.0), (0.045, 0.05), (0, 0.05)], 8), at=(0, 0, 0.27))
    return [hoop, stone]


def pendant():
    cord = forge.sweep("Cord", "Leather", [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)],
                       [(0.32 * math.cos(a), 0, 0.5 + 0.42 * math.sin(a)) for a in (math.radians(d) for d in range(-90, 271, 30))], side=(0, 1, 0), cap=False)
    disc = forge.place(forge.lathe("Disc", "Metal", [(0, -0.025), (0.15, -0.025), (0.17, 0), (0.15, 0.025), (0, 0.025)], 12), at=(0, 0, -0.08), rot=(90, 0, 0))
    stone = forge.place(forge.lathe("Stone", "Gem", [(0, -0.03), (0.07, 0), (0, 0.03)], 8), at=(0, -0.03, -0.08), rot=(90, 0, 0))
    return [cord, disc, stone]


def charm():
    tooth = forge.lathe("Tooth", "Bone", [(0, -0.4), (0.05, -0.2), (0.09, 0.05), (0.07, 0.16), (0, 0.18)], 8)
    cap = forge.lathe("Cap", "Brass", [(0.075, 0.1), (0.085, 0.11), (0.085, 0.2), (0.03, 0.23)], 8)
    cord = forge.sweep("Cord", "Leather", [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)],
                       [(0.2 * math.cos(a), 0, 0.42 + 0.2 * math.sin(a)) for a in (math.radians(d) for d in range(-90, 271, 30))], side=(0, 1, 0), cap=False)
    return [tooth, cap, cord]


def cloak():
    """Around a unit UpperTorso: a shoulder mantle and a fall down the back."""
    mantle = forge.lathe("Mantle", WOOL, [(0.3, 0.6), (0.5, 0.56), (0.66, 0.36), (0.68, 0.2), (0.62, 0.2)], 16, square=BOXY)
    section = [(-0.62, -0.02), (0.62, -0.02), (0.62, 0.02), (-0.62, 0.02)]
    fall = forge.sweep("Fall", WOOL, section, [(0, 0.58, 0.4), (0, 0.62, -0.2), (0, 0.66, -1.0), (0, 0.72, -1.7)],
                       [(0.95, 1), (1, 1), (1.1, 1), (1.18, 1)], side=(1, 0, 0))
    brooch = forge.place(forge.lathe("Brooch", "Brass", [(0, -0.02), (0.07, -0.02), (0.08, 0), (0.07, 0.02), (0, 0.02)], 8), at=(0.2, -0.56, 0.44), rot=(90, 0, 0))
    return [mantle, fall, brooch]


def belt():
    """Around a unit LowerTorso."""
    strap = forge.lathe("Strap", "Leather", [(0.53, -0.3), (0.56, -0.28), (0.56, 0.28), (0.53, 0.3)], 16, square=BOXY)
    buckle = forge.sweep("Buckle", "Brass", [(-0.012, -0.03), (0.012, -0.03), (0.012, 0.03), (-0.012, 0.03)],
                         [(0.06 * math.cos(a), -0.58, 0.36 * math.sin(a)) for a in (math.radians(d) for d in range(0, 361, 45))], side=(0, 1, 0), cap=False)
    return [strap, buckle]


def saddle():
    seat = forge.sweep("Seat", "Leather", [(-0.5, -0.06), (-0.3, 0.05), (0.3, 0.05), (0.5, -0.06), (0.42, -0.14), (-0.42, -0.14)],
                       [(0, -0.9, 0.2), (0, -0.6, 0.02), (0, 0, -0.04), (0, 0.6, 0.06), (0, 0.9, 0.3)],
                       [(0.55, 1.2), (0.9, 1), (1, 1), (0.95, 1), (0.7, 1.3)], side=(1, 0, 0))
    flaps = [forge.place(forge.sweep(f"Flap{i}", "Leather", [(-0.42, -0.02), (0.42, -0.02), (0.42, 0.02), (-0.42, 0.02)],
                                     [(0, 0, -0.1), (0, 0, -0.5), (0, 0, -0.95)], [(1, 1), (1, 1), (0.8, 1)], side=(0, 1, 0)), at=(x, 0, 0), rot=(0, x * -22, 0)) for i, x in enumerate((-0.5, 0.5))]
    blanket = forge.sweep("Blanket", WOOL, [(-0.62, -0.02), (0, 0.04), (0.62, -0.02), (0.62, -0.06), (0, 0.0), (-0.62, -0.06)],
                          [(0, -1.0, -0.12), (0, 1.0, -0.12)], side=(1, 0, 0))
    horn = forge.place(forge.lathe("Pommel", "Brass", [(0.05, 0), (0.07, 0.1), (0.1, 0.14), (0, 0.17)], 8), at=(0, -0.86, 0.3))
    stirrups = [forge.place(forge.sweep(f"Stirrup{i}", "Iron", [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)],
                                        [(0.14 * math.cos(a), 0, 0.16 * math.sin(a)) for a in (math.radians(d) for d in range(0, 361, 45))], side=(0, 1, 0), cap=False),
                            at=(x * 0.86, -0.1, -1.25), rot=(0, 0, 90)) for i, x in enumerate((-1, 1))]
    return [seat, blanket, horn] + flaps + stirrups


ITEMS = {"Bandage": bandage, "Ration": ration, "Flask": flask, "Satchel": bag("Leather", "Brass"),
         "BagOfHolding": bag(FEY, "Silver"), "Ring": ring, "Pendant": pendant, "Charm": charm, "Cloak": cloak,
         "Belt": belt, "Saddle": saddle}
UNIT_OF = {"Cloak": "UpperTorso", "Belt": "LowerTorso"}
MAP_SIZE = {name: 256 for name in ITEMS if name not in ("Cloak", "Saddle")}  # small props
