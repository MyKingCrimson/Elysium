"""Fantasy armour studies: ashen knight, paladin, ranger, warlord.

Purpose: four original sets in the spirit of dark and high fantasy, for the
owner to choose a direction. Each study gives a helm, torso, skirt and
shoulders (a left shoulder of its own where the set is lopsided); limbs fall
back to a plainer set. Every piece is modelled around a unit body part.
Dependencies: forge.py, armour_gothic.py. Public API: ITEMS, UNIT_OF, MAP_SIZE.
"""
from __future__ import annotations

import math

import forge
from armour_gothic import GILT, H, STEEL, STRAP, border, cop, flute, lame, shell

R = 0.57  # helm radius around a unit head
ASH, WINE, MOSS, FUR, BLACK = "Cloth#4A4640", "Cloth#7A2E2E", "Cloth#4E5A46", "Cloth#3A2E24", "Cloth#262220"
PLATE = [(-0.5, -0.012), (0.5, -0.012), (0.5, 0.012), (-0.5, 0.012)]


def tatters(prefix: str, family: str, y: float, z_top: float, lengths: list[float], width: float = 1.0):
    """Torn cloth: strips of uneven length hanging side by side at depth y."""
    parts, n = [], len(lengths)
    for i, length in enumerate(lengths):
        x = (i + 0.5) / n * width - width / 2
        lean = 0.03 * math.sin(i * 2.3)
        parts.append(forge.sweep(f"{prefix}{i}", family, PLATE, [(x, y, z_top), (x + lean, y * 1.03, z_top - length * 0.6), (x + lean * 2, y * 1.05, z_top - length)],
                                 [(width / n * 0.98, 1), (width / n * 0.9, 1), (width / n * 0.35, 1)], side=(1, 0, 0)))
    return parts


def tufts(prefix: str, family: str, ring_radius: float, z: float, count: int, size: float, a0: float = 0, a1: float = 360):
    """A fur trim: a ring of rough lumps."""
    parts = []
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * i / count)
        lump = forge.rock(f"{prefix}{i}", family, (size, size, size * 0.8), seed=i + 1, rough=0.5, detail=2)
        parts.append(forge.place(lump, at=(ring_radius * math.sin(a), -ring_radius * math.cos(a), z + 0.02 * math.sin(i * 1.7)), rot=(i * 37, i * 53, 0)))
    return parts


def spike(name: str, family: str, at, rot, length: float = 0.3, base: float = 0.07):
    return forge.place(forge.lathe(name, family, [(base, 0), (base * 0.8, length * 0.3), (base * 0.3, length * 0.8), (0, length)], 6), at=at, rot=rot)


def wall(name: str, family: str, a0: float, a1: float, z0: float, z1: float, r: float = R, segments: int = 12, flare=None):
    return forge.arc(name, family, r, a0, a1, [(z0, -0.035), (z1, -0.035), (z1, 0.0), (z0, 0.0)], segments, flare)


# --- Ashen knight: a tall worn helm, torn surcoat over old plate, fur at the neck ---
def ashen_helm():
    skull = forge.lathe("Skull", STEEL, [(R, -0.1), (R * 1.0, 0.3), (R * 0.93, 0.52), (R * 0.7, 0.66), (R * 0.3, 0.72), (0, 0.73)], 16)
    parts = [skull, wall("Back", STEEL, 40, 320, -0.6, -0.08, R, 16),
             wall("JawL", STEEL, 6, 40, -0.6, -0.08, R + 0.004, 3), wall("JawR", STEEL, 320, 354, -0.6, -0.08, R + 0.004, 3),
             wall("Brow", STEEL, -40, 40, 0.06, 0.2, R + 0.02, 6),  # a heavy brow over the T-shaped sight
             flute("Crest", [(0, -(R + 0.03), 0.16), (0, -0.25, 0.73), (0, 0.3, 0.71), (0, R, 0.2)], out=(0, 0, 1)),
             forge.lathe("Aventail", "Mail", [(R - 0.02, -0.5), (R + 0.03, -0.56), (R + 0.16, -0.82), (R + 0.2, -0.95), (R + 0.15, -0.95)], 16)]
    return parts


def ashen_torso():
    parts = [shell("Cuirass", STEEL, [(0.5, -0.5), (H, -0.3), (H + 0.012, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Surcoat", ASH, [(H + 0.014, -0.5), (H + 0.02, -0.2), (H + 0.022, 0.1), (H + 0.015, 0.16)]),
             shell("Rope", STRAP, [(H + 0.02, -0.44), (H + 0.04, -0.42), (H + 0.04, -0.34), (H + 0.02, -0.32)])]
    parts += tufts("Fur", FUR, 0.4, 0.5, 12, 0.11)
    parts += tatters("Cloak", ASH, H + 0.06, 0.4, [2.6, 3.1, 2.4, 3.3, 2.9, 2.2, 3.0], width=0.98)
    return parts


def ashen_skirt():
    parts = [shell("Mail", "Mail", [(H, 0.5), (H + 0.015, 0.3), (H + 0.03, -1.3), (H, -1.3)])]
    parts += tatters("Front", ASH, -(H + 0.045), 0.5, [2.3, 3.0, 2.6, 3.2, 2.1], width=0.9)
    return parts


def ashen_pauldron():
    return [lame("Cap", 0.6, 0.3, 0.4, H + 0.05), lame("Lame1", 0.34, 0.1, H + 0.035, H + 0.045), lame("Lame2", 0.14, -0.1, H + 0.02, H + 0.03),
            shell("Sleeve", "Mail", [(H, -0.5), (H + 0.008, -0.1), (H, -0.08)])]


def ashen_pauldron_left():
    """The shield arm carries a heavier, higher guard."""
    parts = ashen_pauldron()
    parts.append(forge.arc("Guard", STEEL, H + 0.05, 200, 340, [(0.5, -0.02), (0.95, -0.02), (1.0, 0.0), (0.5, 0.012)], 6, flare=[0.4, 0.8, 1, 1, 1, 0.8, 0.4]))
    return parts


# --- Paladin: bright plate with worn gilt, a winged helm, a sun on the breast ---
def paladin_helm():
    skull = forge.lathe("Skull", STEEL, [(R, 0.0), (R * 0.99, 0.22), (R * 0.86, 0.44), (R * 0.58, 0.62), (R * 0.2, 0.7), (0, 0.71)], 20)
    parts = [skull, wall("Back", STEEL, 50, 310, -0.58, 0.02, R, 16), forge.lathe("Brow", GILT, [(R - 0.02, 0.0), (R + 0.012, 0.01), (R + 0.012, 0.07), (R - 0.02, 0.08)], 20),
             wall("CheekL", STEEL, 24, 50, -0.58, 0.02, R + 0.004, 3), wall("CheekR", STEEL, 310, 336, -0.58, 0.02, R + 0.004, 3),
             forge.sweep("Nasal", GILT, [(-0.035, -0.012), (0.035, -0.012), (0.035, 0.012), (-0.035, 0.012)], [(0, -(R + 0.01), 0.04), (0, -(R + 0.02), -0.3)], side=(1, 0, 0)),
             flute("Crest", [(0, -(R * 0.95), 0.2), (0, -0.2, 0.71), (0, 0.3, 0.69), (0, R * 0.95, 0.2)], GILT, out=(0, 0, 1))]
    feather = [(-0.07, -0.008), (0.07, -0.008), (0.07, 0.008), (-0.07, 0.008)]
    for side in (-1, 1):  # wings sweep up and back from the temples
        for i, (length, lift) in enumerate(((0.75, 0.55), (0.62, 0.4), (0.48, 0.25))):
            x = side * (R + 0.02)
            parts.append(forge.sweep(f"Wing{side}_{i}", GILT, feather, [(x, 0.05 + i * 0.03, 0.12), (x * 1.3, 0.12 + length * 0.25, 0.12 + lift * 0.7), (x * 1.55, 0.15 + length * 0.5, 0.12 + lift * 1.3)],
                                     [(1, 1), (0.9, 1), (0.15, 1)], side=(0, -0.5, 1)))
    return parts


def paladin_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", STEEL, [(0.5, -0.5), (0.51, -0.3), (H + 0.015, 0.0), (H + 0.015, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             border("Waist", -0.48, 0.515, 0.04), border("Chest", 0.3, H + 0.012, 0.03),
             shell("Collar", STEEL, [(0.3, 0.46), (0.36, 0.5), (0.42, 0.78), (0.39, 0.78), (0.3, 0.52)]), border("CollarEdge", 0.77, 0.405, 0.03),
             forge.place(forge.lathe("Sun", GILT, [(0, 0.03), (0.07, 0.02), (0.1, 0.0), (0, 0.0)], 12), at=(0, front + 0.01, 0.06), rot=(90, 0, 0), scale=(0.55, 1, 1))]
    for i in range(8):  # rays
        a = math.radians(45 * i)
        dx, dz = math.sin(a) * 0.5, math.cos(a)
        parts.append(flute(f"Ray{i}", [(dx * 0.14, front, 0.06 + dz * 0.14), (dx * 0.34, front, 0.06 + dz * 0.34)], GILT))
    return parts


def paladin_skirt():
    parts = [shell("Belt", STRAP, [(H - 0.01, 0.2), (H + 0.015, 0.22), (H + 0.015, 0.46), (H - 0.01, 0.48)]),
             lame("Fauld1", 0.22, -0.3, H + 0.01, H + 0.03), lame("Fauld2", -0.2, -0.9, H + 0.02, H + 0.045), border("FauldEdge", -0.88, H + 0.04, 0.05)]
    cloth = [(-0.19, -0.01), (0.19, -0.01), (0.19, 0.01), (-0.19, 0.01)]
    for y in (-1, 1):
        parts.append(forge.sweep(f"Tabard{y}", WINE, cloth, [(0, y * (H + 0.055), 0.2), (0, y * (H + 0.07), -1.6), (0, y * (H + 0.075), -3.2)], side=(1, 0, 0)))
        parts.append(forge.sweep(f"Hem{y}", GILT, cloth, [(0, y * (H + 0.078), -3.1), (0, y * (H + 0.078), -3.26)], [(1.03, 1.3), (1.03, 1.3)], side=(1, 0, 0)))
    parts.append(forge.place(forge.lathe("Clasp", GILT, [(0, 0.02), (0.07, 0.01), (0.07, -0.004), (0, -0.004)], 8), at=(0, -(H + 0.03), 0.33), rot=(90, 0, 0), scale=(0.6, 1, 1)))
    return parts


def paladin_pauldron():
    parts = [shell("Cap", STEEL, [(0.2, 0.62), (0.44, 0.58), (H + 0.07, 0.44), (H + 0.1, 0.3), (H + 0.12, 0.2), (H + 0.09, 0.2)]),
             border("CapEdge", 0.22, H + 0.11, 0.04), lame("Lame1", 0.24, 0.02, H + 0.05, H + 0.07), border("Edge1", 0.03, H + 0.065, 0.03),
             lame("Lame2", 0.06, -0.16, H + 0.03, H + 0.045), border("Edge2", -0.15, H + 0.04, 0.03),
             shell("Rerebrace", STEEL, [(H - 0.02, -0.52), (H, -0.5), (H, -0.1), (H - 0.02, -0.08)])]
    return parts


# --- Ranger: hood and cowl, laced jerkin, bandolier, one leather spaulder ---
def ranger_hood():
    skull = forge.lathe("Hood", MOSS, [(R, 0.12), (R * 0.97, 0.3), (R * 0.8, 0.5), (R * 0.5, 0.64), (R * 0.2, 0.74), (0, 0.8)], 16)
    parts = [skull, wall("Back", MOSS, 46, 314, -0.55, 0.14, R, 16), wall("Peak", MOSS, -46, 46, 0.12, 0.26, R + 0.05, 8),
             forge.lathe("Cowl", MOSS, [(R - 0.03, -0.45), (R + 0.03, -0.5), (R + 0.22, -0.8), (R + 0.27, -0.98), (R + 0.22, -0.98)], 16),
             wall("Mask", BLACK + "@Visor", -50, 50, -0.55, -0.16, R - 0.02, 8)]  # a scarf drawn over nose and mouth
    tail = forge.sweep("Tail", MOSS, [(-0.14, -0.1), (0.14, -0.1), (0.1, 0.1), (-0.1, 0.1)], [(0, R * 0.7, 0.5), (0, R + 0.12, 0.3), (0, R + 0.2, -0.05)], [(1, 1), (0.8, 0.8), (0.2, 0.2)], side=(1, 0, 0))
    return parts + [tail]


def ranger_torso():
    front = -(H + 0.02)
    parts = [shell("Jerkin", STRAP, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             forge.sweep("Bandolier", STRAP, [(-0.05, -0.012), (0.05, -0.012), (0.05, 0.012), (-0.05, 0.012)],
                         [(-0.42, front - 0.012, 0.42), (0.0, front - 0.02, 0.0), (0.42, front - 0.012, -0.44)], side=(0.7, 0, 0.7))]
    for i, t in enumerate((0.25, 0.5, 0.75)):  # pouches along the strap
        x, z = -0.42 + 0.84 * t, 0.42 - 0.86 * t
        parts.append(forge.sweep(f"Pouch{i}", STRAP, [(-0.05, -0.03), (0.05, -0.03), (0.05, 0.03), (-0.05, 0.03)], [(x, front - 0.04, z + 0.07), (x, front - 0.045, z - 0.07)], side=(1, 0, 0)))
    for i, z in enumerate((-0.3, -0.12, 0.06, 0.24)):  # lacing down the front
        parts.append(forge.sweep(f"Lace{i}", "Cloth#C9BDA6", [(-0.008, -0.006), (0.008, -0.006), (0.008, 0.006), (-0.008, 0.006)], [(-0.05, front - 0.006, z), (0.05, front - 0.006, z + 0.07)], side=(0, 0, 1)))
    parts += tatters("Cloak", MOSS, H + 0.05, 0.42, [3.0, 3.2, 3.3, 3.2, 3.0], width=0.98)
    return parts


def ranger_skirt():
    parts = [shell("Belt", STRAP, [(H, 0.2), (H + 0.03, 0.22), (H + 0.03, 0.46), (H, 0.48)]),
             shell("Hem", STRAP, [(H + 0.005, 0.25), (H + 0.02, -0.9), (H + 0.03, -1.3), (H, -1.3)])]
    parts.append(forge.place(forge.lathe("Buckle", GILT, [(0, 0.02), (0.06, 0.01), (0.06, -0.004), (0, -0.004)], 8), at=(0, -(H + 0.035), 0.34), rot=(90, 0, 0), scale=(0.6, 1, 1)))
    parts.append(forge.sweep("Quiver", STRAP, [(-0.06, -0.14), (0.06, -0.14), (0.06, 0.14), (-0.06, 0.14)], [(0.2, H + 0.12, -0.6), (0.3, H + 0.14, 1.8)], side=(1, 0, 0)))
    return parts


def ranger_pauldron():
    return [shell("Sleeve", MOSS, [(H - 0.01, -0.5), (H, 0.0), (H, 0.44), (0.4, 0.52)])]


def ranger_pauldron_left():
    return ranger_pauldron() + [lame("Spaulder", 0.6, 0.2, 0.4, H + 0.04, STRAP), lame("Spaulder2", 0.26, 0.0, H + 0.025, H + 0.035, STRAP),
                                border("Edge", 0.01, H + 0.03, 0.03)]


# --- Warlord: horned and masked, blackened plate with spikes, fur at the hips ---
def warlord_helm():
    skull = forge.lathe("Skull", STEEL, [(R, -0.05), (R * 0.99, 0.2), (R * 0.87, 0.42), (R * 0.6, 0.6), (R * 0.24, 0.68), (0, 0.7)], 16)
    parts = [skull, wall("Back", STEEL, 44, 316, -0.6, -0.03, R, 16), wall("Mask", STEEL + "@Visor", -44, 44, -0.6, -0.14, R + 0.01, 8, flare=[0.8, 0.9, 1, 1.05, 1.1, 1.05, 1, 0.9, 0.8]),
             wall("Brow", STEEL, -44, 44, 0.0, 0.14, R + 0.03, 6), flute("Snout", [(0, -(R + 0.012), -0.56), (0, -(R + 0.06), -0.34), (0, -(R + 0.012), -0.14)], STEEL + "@Visor"),
             flute("Crest", [(0, -(R + 0.03), 0.1), (0, -0.25, 0.7), (0, 0.3, 0.68), (0, R, 0.2)], out=(0, 0, 1), scales=[(1, 1), (1.4, 2.4), (1.4, 2.4), (1, 1)])]
    ring = [(math.cos(a) * 0.09, math.sin(a) * 0.09) for a in (math.radians(60 * i) for i in range(6))]
    for side in (-1, 1):  # horns curl forward and up
        path = [(side * (R - 0.02), 0.0, 0.3), (side * (R + 0.22), 0.0, 0.42), (side * (R + 0.34), -0.1, 0.68), (side * (R + 0.26), -0.22, 0.95)]
        parts.append(forge.sweep(f"Horn{side}", "Bone", ring, path, [(1, 1), (0.85, 0.85), (0.55, 0.55), (0, 0)], side=(0, 1, 0)))
        parts.append(forge.place(forge.lathe(f"HornRing{side}", GILT, [(0.095, -0.03), (0.11, -0.02), (0.11, 0.02), (0.095, 0.03)], 8), at=(side * (R + 0.03), 0, 0.31), rot=(0, 90, 0)))
    return parts


def warlord_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", STEEL, [(0.5, -0.5), (0.51, -0.3), (H + 0.015, 0.0), (H + 0.015, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             flute("Spine", [(0, front, -0.46), (0, front - 0.02, 0.0), (0, front, 0.42)])]
    for i, z in enumerate((-0.32, -0.16, 0.0, 0.16)):  # ribs wrap from the spine line round the chest
        for side in (-1, 1):
            parts.append(flute(f"Rib{i}{side}", [(side * 0.02, front - 0.006, z + 0.05), (side * 0.2, front - 0.004, z), (side * 0.4, front, z + 0.03)]))
    parts += [lame("Gorget", 0.66, 0.46, 0.29, 0.4)]
    parts += tatters("Cape", WINE, H + 0.06, 0.42, [3.3, 2.8, 3.4, 3.0, 3.5, 2.7], width=0.98)
    return parts


def warlord_skirt():
    parts = [shell("Belt", STRAP, [(H, 0.16), (H + 0.03, 0.18), (H + 0.03, 0.48), (H, 0.5)]),
             lame("Fauld", 0.2, -0.5, H + 0.015, H + 0.035), shell("Mail", "Mail", [(H, -0.3), (H + 0.03, -0.5), (H + 0.04, -1.5), (H, -1.5)])]
    parts += tufts("Fur", FUR, H * 1.0, -0.6, 10, 0.16, 100, 260) + tufts("FurL", FUR, H, -0.6, 3, 0.16, 60, 100) + tufts("FurR", FUR, H, -0.6, 3, 0.16, 260, 300)
    parts.append(forge.place(forge.lathe("Buckle", GILT, [(0, 0.035), (0.1, 0.02), (0.13, 0.0), (0, 0.0)], 8), at=(0, -(H + 0.03), 0.32), rot=(90, 0, 0), scale=(0.55, 1, 1)))
    return parts


def warlord_pauldron():
    parts = [shell("Cap", STEEL, [(0.2, 0.62), (0.44, 0.58), (H + 0.07, 0.44), (H + 0.09, 0.28), (H + 0.06, 0.26)]),
             lame("Lame1", 0.3, 0.06, H + 0.05, H + 0.065), lame("Lame2", 0.1, -0.14, H + 0.03, H + 0.045),
             shell("Rerebrace", STEEL, [(H - 0.02, -0.52), (H, -0.5), (H, -0.1), (H - 0.02, -0.08)])]
    for i, (y, lean) in enumerate(((-0.3, -20), (0.0, 0), (0.3, 20))):  # a row of spikes along the crown
        parts.append(spike(f"Spike{i}", STEEL, (0.2, y, 0.56), (lean, 25, 0), length=0.36, base=0.08))
    return parts



# --- Limbs shared by the sets: each set passes its own materials and trim ---
ARCH = [(-H, -0.5), (H, -0.5), (H, 0.2), (H * 0.6, 0.55), (-H * 0.6, 0.55), (-H, 0.2)]  # foot section: flat sole, arched instep
DARK_LEATHER, HIDE, TROUSER = "Leather#6E5A48", "Leather#A08868", "Cloth#5A5248"


def vambrace(family: str = STEEL):
    return [shell("Vambrace", family, [(H - 0.04, -0.5), (H - 0.03, -0.3), (H + 0.005, 0.25), (H - 0.01, 0.5)])]


def gauntlet(family: str = STEEL, cuff_top: float = 1.1, flare: float = 0.03):
    """Plated hand with a short cuff that stays close to the forearm."""
    return [shell("Hand", family, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            lame("Knuckle1", -0.05, -0.3, H + 0.01, H + 0.02, family), lame("Knuckle2", 0.2, -0.08, H + 0.015, H + 0.025, family),
            shell("Cuff", family, [(H - 0.03, 0.4), (H + 0.01, 0.6), (H + 0.01 + flare, cuff_top), (H - 0.01 + flare, cuff_top), (H - 0.04, 0.6)])]


def blunt_boot(family: str = STEEL, sole: str = STRAP):
    """A round-toed boot; the path sinks as the section shrinks so the sole stays flat."""
    stations = [(0.58, 1, 1), (0.0, 1, 1), (-0.5, 0.95, 0.8), (-0.85, 0.8, 0.55), (-0.97, 0.5, 0.3), (-1.0, 0, 0)]
    upper = forge.sweep("Upper", family, ARCH, [(0, y, -0.5 * (1 - sz)) for y, _, sz in stations], [(sx, sz) for _, sx, sz in stations], side=(1, 0, 0))
    tread = forge.sweep("Sole", sole, [(-H, -0.58), (H, -0.58), (H, -0.5), (-H, -0.5)], [(0, 0.6, 0), (0, -0.5, 0), (0, -0.98, 0)], [(1.02, 1), (1, 1), (0.6, 1)], side=(1, 0, 0))
    return [upper, tread]


def cuisse(family: str = STEEL):
    return [shell("Cuisse", family, [(H - 0.04, -0.5), (H - 0.02, -0.2), (H + 0.005, 0.3), (H - 0.01, 0.5)])]


def shin(family: str = STEEL):
    return [shell("Greave", family, [(H - 0.06, -0.5), (H - 0.03, -0.25), (H + 0.01, 0.2), (H - 0.02, 0.5)])]


def wrap(name: str, family: str, z: float, r: float, height: float = 0.07):
    return shell(name, family, [(r - 0.01, z - height / 2), (r + 0.012, z - height / 2 + 0.01), (r + 0.012, z + height / 2 - 0.01), (r - 0.01, z + height / 2)])


# Ashen knight: bare, dented plate held together with rag bindings
def ashen_bracer():
    return vambrace() + cop("Couter", (0, H + 0.02, 0.5), 0.18, "back") + [wrap("Rag1", ASH, -0.3, H - 0.02, 0.12), wrap("Rag2", ASH, 0.2, H + 0.005, 0.08)]


def ashen_glove():
    return gauntlet(cuff_top=1.0, flare=0.02) + [wrap("Rag", ASH, 0.55, H + 0.01, 0.14)]


def ashen_thigh():
    return [shell("Mail", "Mail", [(H - 0.03, -0.5), (H - 0.01, 0.0), (H, 0.5)]), lame("Plate", 0.5, -0.1, H + 0.005, H + 0.02),
            flute("Ridge", [(0, -H - 0.02, -0.06), (0, -H - 0.03, 0.44)])]


def ashen_greave():
    return shin() + cop("Poleyn", (0, -H - 0.01, 0.5), 0.2, "front") + [flute("Ridge", [(0, -H + 0.05, -0.46), (0, -H - 0.02, 0.1), (0, -H, 0.4)]),
                                                                     wrap("Rag", ASH, -0.42, H - 0.04, 0.12)]


def ashen_boot():
    return blunt_boot() + [forge.sweep("Band", STRAP, ARCH, [(0, 0.1, 0.0), (0, -0.05, 0.0)], [(1.04, 1.04), (1.04, 1.04)], side=(1, 0, 0))]


# Paladin: polished plate, every edge bound in gilt
def paladin_bracer():
    return vambrace() + cop("Couter", (0, H + 0.02, 0.5), 0.2, "back", wing=0.15) + [border("Wrist", -0.46, H - 0.03, 0.05), border("Elbow", 0.36, H + 0.002, 0.04),
                                                                                flute("Ridge", [(0, H - 0.02, -0.4), (0, H + 0.015, 0.0), (0, H + 0.012, 0.3)], GILT, out=(0, 1, 0))]


def paladin_glove():
    return gauntlet(cuff_top=1.3, flare=0.04) + [border("CuffEdge", 1.27, H + 0.045, 0.1), border("Knuckle", -0.06, H + 0.015, 0.06)]


def paladin_thigh():
    return cuisse() + [border("Top", 0.46, H - 0.01, 0.05), border("Low", -0.44, H - 0.035, 0.04), flute("Ridge", [(0, -H + 0.03, -0.4), (0, -H - 0.02, 0.0), (0, -H - 0.02, 0.4)], GILT)]


def paladin_greave():
    return shin() + cop("Poleyn", (0, -H - 0.01, 0.5), 0.22, "front", wing=0.15) + [border("Ankle", -0.46, H - 0.05, 0.05), border("Knee", 0.3, H, 0.04),
                                                                                flute("Ridge", [(0, -H + 0.05, -0.4), (0, -H - 0.02, 0.1), (0, -H - 0.005, 0.26)])]


def paladin_boot():
    return blunt_boot() + [forge.sweep("Band", GILT, ARCH, [(0, 0.12, 0.0), (0, 0.0, 0.0)], [(1.04, 1.04), (1.04, 1.04)], side=(1, 0, 0)),
                           forge.sweep("ToeCap", GILT, ARCH, [(0, -0.6, -0.14), (0, -0.7, -0.17)], [(0.95, 0.74), (0.92, 0.68)], side=(1, 0, 0))]


# Ranger: soft leather and cloth, buckled straps, tall folded boots
def ranger_bracer():
    return vambrace(STRAP) + [wrap("Strap1", DARK_LEATHER, -0.3, H - 0.02, 0.09), wrap("Strap2", DARK_LEATHER, 0.0, H - 0.005, 0.09), wrap("Strap3", DARK_LEATHER, 0.3, H + 0.008, 0.09),
                              forge.place(forge.lathe("Buckle", GILT, [(0, 0.012), (0.035, 0.008), (0.035, -0.004), (0, -0.004)], 6), at=(H + 0.012, 0, 0.0), rot=(0, 90, 0))]


def ranger_glove():
    return [shell("Hand", DARK_LEATHER, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            shell("Cuff", DARK_LEATHER, [(H - 0.03, 0.4), (H + 0.01, 0.55), (H + 0.03, 0.95), (H + 0.01, 0.95), (H - 0.04, 0.55)]), wrap("Strap", STRAP, 0.3, H + 0.002, 0.12)]


def ranger_thigh():
    parts = [shell("Trouser", TROUSER, [(H - 0.03, -0.5), (H - 0.015, 0.0), (H - 0.01, 0.5)]), wrap("Strap1", DARK_LEATHER, 0.2, H - 0.008, 0.07), wrap("Strap2", DARK_LEATHER, -0.1, H - 0.012, 0.07)]
    sheath = forge.sweep("Sheath", DARK_LEATHER, [(-0.035, -0.07), (0.035, -0.07), (0.035, 0.07), (-0.035, 0.07)], [(H + 0.03, 0, 0.3), (H + 0.03, 0, -0.25), (H + 0.03, 0, -0.35)], [(1, 1), (0.9, 0.7), (0.5, 0.2)], side=(1, 0, 0))
    hilt = forge.sweep("Hilt", "Timber", [(-0.025, -0.035), (0.025, -0.035), (0.025, 0.035), (-0.025, 0.035)], [(H + 0.03, 0, 0.3), (H + 0.03, 0, 0.48)], side=(1, 0, 0))
    return parts + [sheath, hilt]


def ranger_greave():
    return [shell("Shaft", STRAP, [(H - 0.05, -0.5), (H - 0.03, -0.2), (H - 0.005, 0.3), (H, 0.42)]),
            shell("Fold", DARK_LEATHER, [(H, 0.22), (H + 0.03, 0.2), (H + 0.035, 0.44), (H - 0.01, 0.46)]),
            wrap("Strap", DARK_LEATHER, -0.3, H - 0.03, 0.08)] + cop("Knee", (0, -H - 0.005, 0.52), 0.17, "front")


def ranger_boot():
    return blunt_boot(STRAP, DARK_LEATHER) + [forge.sweep("Band", DARK_LEATHER, ARCH, [(0, 0.1, 0.0), (0, -0.02, 0.0)], [(1.04, 1.04), (1.04, 1.04)], side=(1, 0, 0))]


# Warlord: blackened plate that bristles with spikes, fur at the joints
def warlord_bracer():
    parts = vambrace() + cop("Couter", (0, H + 0.02, 0.5), 0.2, "back") + [lame("Guard", 0.3, -0.2, H + 0.01, H + 0.03)]
    for i, z in enumerate((-0.25, 0.0, 0.25)):  # a row of spikes along the outside of the forearm
        parts.append(spike(f"Spike{i}", STEEL, (H + 0.01, 0, z), (0, 65, 0), length=0.3, base=0.07))
    return parts


def warlord_glove():
    parts = gauntlet(cuff_top=1.2, flare=0.05)
    for i, y in enumerate((-0.3, 0.0, 0.3)):  # clawed knuckles
        parts.append(spike(f"Claw{i}", STEEL, (H + 0.01, y, -0.2), (0, 120, 0), length=0.3, base=0.08))
    return parts


def warlord_thigh():
    return cuisse() + [lame("Plate", 0.3, -0.2, H + 0.005, H + 0.03), flute("Ridge", [(0, -H - 0.02, -0.4), (0, -H - 0.03, 0.4)])] + tufts("Fur", FUR, H, 0.42, 8, 0.2)


def warlord_greave():
    parts = shin() + cop("Poleyn", (0, -H - 0.01, 0.5), 0.22, "front") + [lame("Plate", 0.3, -0.2, H + 0.0, H + 0.02), flute("Ridge", [(0, -H + 0.05, -0.46), (0, -H - 0.03, 0.2)])]
    parts.append(spike("KneeSpike", STEEL, (0, -H - 0.08, 0.5), (60, 0, 0), length=0.3, base=0.08))
    return parts


def warlord_boot():
    return blunt_boot() + [spike("ToeSpike", STEEL, (0, -0.85, -0.25), (80, 0, 0), length=0.5, base=0.16),
                           forge.sweep("Band", STRAP, ARCH, [(0, 0.12, 0.0), (0, 0.0, 0.0)], [(1.04, 1.04), (1.04, 1.04)], side=(1, 0, 0))]


SETS = {"Ashen": "Helm", "Paladin": "Helm", "Ranger": "Hood", "Warlord": "Helm"}
PART_OF = {"Helm": "Head", "Hood": "Head", "Torso": "UpperTorso", "Skirt": "LowerTorso", "Pauldron": "UpperArm", "PauldronL": "UpperArm",
           "Bracer": "LowerArm", "Glove": "Hand", "Thigh": "UpperLeg", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{'pauldron_left' if _piece == 'PauldronL' else _piece.lower()}")
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
# Face covers that move: the warlord's mask lifts, the ranger's scarf pulls down.
HINGES = {"WarlordHelm": {"piece": "Visor", "pivot": (0, 0, 0.06), "axis": "X", "open": -68},
          "RangerHood": {"piece": "Visor", "pivot": (0, 0, 0.0), "axis": "X", "open": 24}}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm", "Hood"))}
# Left-side geometry: a MeshPart cannot be mirrored in the game. LEFT_ONLY pieces are modelled
# as their right-hand twin and flipped at export; MIRRORED pieces are exported twice, the copy named <Name>L.
LEFT_ONLY = [name for name in ITEMS if name.endswith("PauldronL")]
MIRRORED = [name for name in ITEMS if name.endswith(("Bracer", "Glove", "Thigh", "Greave")) or (name.endswith("Pauldron") and name + "L" not in ITEMS)]
