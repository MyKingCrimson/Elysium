"""Armour style studies: samurai, Roman and rounded Italian plate, beside the Gothic set.

Purpose: four different real armours as starting points, for the owner to
choose a direction. Each study replaces the pieces that carry a style's look
(helm, torso, skirt, shoulder); limbs fall back to the Gothic plates.
Dependencies: forge.py, armour_gothic.py. Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE.
"""
from __future__ import annotations

import math

import forge
from armour_gothic import BOXY, GILT, H, STEEL, STRAP, border, flute, lame, shell

LACQUER, LACE, WINE, WOOL = "ColdIron", "Cloth#8A3A3A", "Cloth#7A2E2E", "Cloth#3E3A34"
R = 0.57  # helm radius around a unit head


def laced_rows(prefix: str, z_top: float, z_bottom: float, rows: int, r_top: float, r_bottom: float):
    """Lamellar: rows of lacquered plates, each tied to the next with silk lacing."""
    parts, step = [], (z_top - z_bottom) / rows
    for i in range(rows):
        z = z_top - i * step
        r = r_top + (r_bottom - r_top) * i / max(rows - 1, 1)
        parts.append(lame(f"{prefix}Row{i}", z, z - step * 0.8, r, r + 0.012, LACQUER))
        parts.append(shell(f"{prefix}Lace{i}", LACE, [(r - 0.01, z - step * 0.76), (r + 0.004, z - step * 0.78), (r + 0.004, z - step * 1.0), (r - 0.01, z - step * 1.02)]))
    return parts


# --- Samurai: lamellar do, hanging skirt panels, broad sode, kabuto with crest ---
def samurai_torso():
    parts = laced_rows("Do", 0.34, -0.5, 5, H + 0.012, H + 0.02)
    parts += [shell("Breast", LACQUER, [(H + 0.005, 0.3), (H + 0.012, 0.34), (0.49, 0.44), (0.36, 0.5)]),
              border("Top", 0.34, H + 0.012, 0.03), shell("Collar", WOOL, [(0.3, 0.46), (0.36, 0.48), (0.34, 0.62), (0.28, 0.62)])]
    return parts


def samurai_skirt():
    parts = [shell("Sash", WINE, [(H, 0.1), (H + 0.03, 0.14), (H + 0.03, 0.46), (H, 0.5)])]
    panel = [(-0.2, -0.012), (0.2, -0.012), (0.2, 0.012), (-0.2, 0.012)]
    for i, (x, y) in enumerate(((-0.26, -1), (0.26, -1), (-0.26, 1), (0.26, 1))):  # kusazuri: separate panels, so the legs move free
        for row in range(4):
            z = 0.1 - row * 0.62
            depth = y * (H + 0.04 + row * 0.012)
            fam = LACQUER if row % 1 == 0 else LACE
            parts.append(forge.sweep(f"Panel{i}_{row}", fam, panel, [(x, depth, z), (x, depth + y * 0.012, z - 0.5)], side=(1, 0, 0)))
            parts.append(forge.sweep(f"PanelLace{i}_{row}", LACE, panel, [(x, depth, z - 0.5), (x, depth, z - 0.62)], [(0.96, 0.6), (0.96, 0.6)], side=(1, 0, 0)))
    return parts


def samurai_pauldron():
    """Sode: a broad laced shield hanging from the shoulder."""
    parts = [shell("Sleeve", WOOL, [(H - 0.01, -0.5), (H, 0.0), (H, 0.44), (0.4, 0.52)])]
    plate = [(-0.46, -0.014), (0.46, -0.014), (0.46, 0.014), (-0.46, 0.014)]
    for row in range(5):
        z = 0.56 - row * 0.2
        x = H + 0.05 + row * 0.006
        parts.append(forge.sweep(f"Sode{row}", LACQUER, plate, [(x, 0, z), (x + 0.006, 0, z - 0.16)], side=(0, 1, 0)))
        parts.append(forge.sweep(f"SodeLace{row}", LACE, plate, [(x, 0, z - 0.16), (x, 0, z - 0.2)], [(0.97, 0.6), (0.97, 0.6)], side=(0, 1, 0)))
    parts.append(forge.sweep("SodeTop", GILT, plate, [(H + 0.05, 0, 0.6), (H + 0.05, 0, 0.56)], [(1.02, 1.4), (1.02, 1.4)], side=(0, 1, 0)))
    return parts


def kabuto():
    bowl = forge.lathe("Bowl", LACQUER, [(R, 0.08), (R * 0.97, 0.26), (R * 0.82, 0.46), (R * 0.5, 0.62), (R * 0.16, 0.68), (0, 0.69)], 20)
    parts = [bowl, forge.lathe("Tehen", GILT, [(0.07, 0.67), (0.08, 0.7), (0.03, 0.72)], 8),
             forge.lathe("Brow", GILT, [(R - 0.02, 0.05), (R + 0.01, 0.06), (R + 0.01, 0.11), (R - 0.02, 0.12)], 20)]
    for i in range(8):  # ribbed bowl
        a = math.radians(22.5 + 45 * i)
        rib = flute(f"Rib{i}", [(0, -(R * 0.98), 0.14), (0, -(R * 0.86), 0.44), (0, -(R * 0.3), 0.67)], LACQUER)
        parts.append(forge.place(rib, rot=(0, 0, math.degrees(a))))
    peak = [(-0.03, 0.0), (0.03, 0.12), (0.045, 0.12), (-0.015, 0.0)]  # mabizashi
    parts.append(forge.arc("Peak", LACQUER, R, -50, 50, [(0.02, 0.0), (0.06, 0.0), (0.0, 0.14), (-0.02, 0.14)], 8))
    for i in range(3):  # shikoro: the neck guard sweeps out in laced rows
        z = 0.06 - i * 0.2
        out = 0.03 + i * 0.09
        parts.append(forge.arc(f"Shikoro{i}", LACQUER, R + out, 62, 298, [(z - 0.2, 0.09), (z, -0.02), (z, 0.0), (z - 0.2, 0.11)], 14))
        parts.append(forge.arc(f"ShikoroLace{i}", LACE, R + out + 0.095, 62, 298, [(z - 0.24, 0.0), (z - 0.2, 0.0), (z - 0.2, 0.02), (z - 0.24, 0.02)], 14))
    crest = forge.sweep("Maedate", GILT, [(-0.035, -0.008), (0.035, -0.008), (0.035, 0.008), (-0.035, 0.008)],
                        [(0.42 * math.cos(a), -(R + 0.02), 0.5 + 0.42 * math.sin(a)) for a in (math.radians(d) for d in (150, 180, 210, 240, 270, 300, 330, 360, 390))],
                        [(0.2, 1), (0.6, 1), (0.9, 1), (1, 1), (1.1, 1), (1, 1), (0.9, 1), (0.6, 1), (0.2, 1)], side=(0, 1, 0))
    return parts + [crest]


# --- Roman: banded lorica, shoulder strips, studded apron, crested galea ---
def roman_torso():
    parts = [shell("Tunic", WINE, [(0.3, 0.62), (0.36, 0.5), (0.49, 0.46), (H - 0.012, 0.3), (H - 0.012, -0.5)])]
    for i in range(5):  # girdle hoops, each overlapping the one below
        z = 0.1 - i * 0.125
        parts.append(lame(f"Hoop{i}", z, z - 0.15, H + 0.004, H + 0.016))
        parts.append(forge.place(forge.lathe(f"Tie{i}", GILT, [(0, 0.012), (0.022, 0.006), (0.022, -0.004), (0, -0.004)], 6), at=(0, -(H + 0.02), z - 0.07), rot=(90, 0, 0)))
    parts += [lame("Breast", 0.34, 0.08, H + 0.008, H + 0.02), lame("Collar", 0.48, 0.32, 0.47, H + 0.012)]
    return parts


def roman_skirt():
    parts = [shell("Tunic", WINE, [(H - 0.01, 0.5), (H, 0.3), (H + 0.03, -1.2), (H + 0.04, -2.1), (H + 0.0, -2.1)]),
             shell("Cingulum", STRAP, [(H, 0.1), (H + 0.03, 0.12), (H + 0.03, 0.44), (H, 0.46)])]
    strip = [(-0.035, -0.01), (0.035, -0.01), (0.035, 0.01), (-0.035, 0.01)]
    for i, x in enumerate((-0.2, -0.12, -0.04, 0.04, 0.12, 0.2)):  # the studded apron
        parts.append(forge.sweep(f"Strap{i}", STRAP, strip, [(x, -(H + 0.045), 0.1), (x, -(H + 0.06), -1.5)], side=(1, 0, 0)))
        for j, z in enumerate((-0.2, -0.6, -1.0, -1.45)):
            stud = forge.lathe(f"Stud{i}_{j}", GILT, [(0, 0.012), (0.02, 0.004), (0.02, -0.004), (0, -0.004)], 6)
            parts.append(forge.place(stud, at=(x, -(H + 0.062), z), rot=(90, 0, 0), scale=(1, 1, 1)))
    parts.append(forge.place(forge.lathe("Buckle", GILT, [(0, 0.014), (0.05, 0.008), (0.05, -0.004), (0, -0.004)], 8), at=(0, -(H + 0.04), 0.28), rot=(90, 0, 0), scale=(1, 2.2, 1)))
    return parts


def roman_pauldron():
    parts = [shell("Sleeve", WINE, [(H - 0.01, -0.1), (H, 0.1), (H, 0.44), (0.4, 0.52)])]
    for i in range(4):  # shoulder strips
        z = 0.56 - i * 0.14
        parts.append(lame(f"Strip{i}", z, z - 0.17, H + 0.006 + (3 - i) * 0.008, H + 0.02 + (3 - i) * 0.008))
    return parts


def galea():
    bowl = forge.lathe("Bowl", STEEL, [(R, 0.06), (R * 0.98, 0.24), (R * 0.84, 0.44), (R * 0.56, 0.6), (R * 0.2, 0.67), (0, 0.68)], 20)
    parts = [bowl, forge.lathe("Brow", GILT, [(R - 0.02, 0.04), (R + 0.012, 0.05), (R + 0.012, 0.11), (R - 0.02, 0.12)], 20),
             forge.arc("BrowGuard", STEEL, R + 0.02, -55, 55, [(0.13, 0.0), (0.17, 0.0), (0.16, 0.06), (0.14, 0.06)], 8),
             forge.arc("Back", STEEL, R, 70, 290, [(-0.26, -0.03), (0.06, -0.03), (0.06, 0.0), (-0.26, 0.0)], 12),
             forge.arc("NeckGuard", STEEL, R, 80, 280, [(-0.3, 0.0), (-0.26, -0.03), (-0.25, 0.0), (-0.33, 0.2)], 12)]
    for i, (a0, a1) in enumerate(((38, 78), (282, 322))):  # hinged cheek pieces
        parts.append(forge.arc(f"Cheek{i}", STEEL, R + 0.005, a0, a1, [(-0.52, -0.03), (0.04, -0.03), (0.04, 0.0), (-0.52, 0.0)], 4, flare=[0.55, 0.9, 1, 0.9, 0.7]))
        parts.append(forge.arc(f"CheekEdge{i}", GILT, R + 0.012, a0, a1, [(0.0, -0.012), (0.04, -0.012), (0.04, 0.008), (0.0, 0.008)], 4))
    crest = forge.sweep("Crest", "Cloth#8A3A3A", [(-0.035, -0.13), (0.035, -0.13), (0.02, 0.13), (-0.02, 0.13)],
                        [(0, R * 1.04 * math.sin(a), 0.1 + 0.7 * math.cos(a)) for a in (math.radians(d) for d in (-70, -45, -20, 5, 30, 55, 80))],
                        [(1, 0.5), (1, 1), (1, 1.15), (1, 1.2), (1, 1.15), (1, 1), (1, 0.5)], side=(1, 0, 0))
    holder = flute("CrestBox", [(0, -(R * 0.9), 0.3), (0, 0, 0.69), (0, R * 0.9, 0.3)], GILT, out=(0, 0, 1))
    return parts + [crest, holder]


# --- Italian plate: smooth rounded surfaces, big plain pauldrons, armet, tabard ---
def italian_torso():
    globe = forge.lathe("Globe", STEEL, [(0, 0.085), (0.22, 0.075), (0.38, 0.04), (0.46, 0.0), (0, 0.0)], 14)
    parts = [shell("Breast", STEEL, [(0.5, -0.5), (0.51, -0.3), (H + 0.012, 0.02), (H + 0.012, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             forge.place(globe, at=(0, -(H + 0.008), 0.1), rot=(90, 0, 0), scale=(1.0, 0.72, 1)),
             lame("Plackart", -0.12, -0.52, H + 0.018, H + 0.03), border("Waist", -0.5, H + 0.028, 0.03),
             lame("Gorget", 0.64, 0.46, 0.28, 0.38), border("Neck", 0.64, 0.285, 0.03)]
    point = forge.sweep("PlackartPoint", STEEL, [(-0.1, -0.008), (0.1, -0.008), (0.1, 0.008), (-0.1, 0.008)],
                        [(0, -(H + 0.03), -0.14), (0, -(H + 0.032), 0.02), (0, -(H + 0.03), 0.16)], [(1, 1), (0.6, 1), (0.05, 1)], side=(1, 0, 0))
    return parts + [point]


def italian_skirt():
    parts = [shell("Belt", STRAP, [(H - 0.01, 0.2), (H + 0.015, 0.22), (H + 0.015, 0.46), (H - 0.01, 0.48)]),
             lame("Fauld1", 0.22, -0.2, H + 0.01, H + 0.025), lame("Fauld2", -0.12, -0.6, H + 0.02, H + 0.04),
             shell("Mail", "Mail", [(H, -0.5), (H + 0.02, -0.6), (H + 0.03, -1.5), (H, -1.5)])]
    cloth = [(-0.2, -0.01), (0.2, -0.01), (0.2, 0.01), (-0.2, 0.01)]
    for y in (-1, 1):  # a tabard in the house colour, front and back
        parts.append(forge.sweep(f"Tabard{y}", WINE, cloth, [(0, y * (H + 0.05), 0.2), (0, y * (H + 0.07), -1.5), (0, y * (H + 0.075), -3.0)], side=(1, 0, 0)))
        parts.append(forge.sweep(f"TabardHem{y}", GILT, cloth, [(0, y * (H + 0.078), -2.9), (0, y * (H + 0.078), -3.05)], [(1.02, 1.3), (1.02, 1.3)], side=(1, 0, 0)))
    return parts


def italian_pauldron():
    """Large, smooth and plain; the left would be larger still on a jousting harness."""
    ball = forge.lathe("Ball", STEEL, [(0.12, 0.64), (0.4, 0.6), (H + 0.07, 0.42), (H + 0.09, 0.2), (H + 0.07, 0.0), (H + 0.03, -0.1), (H, -0.1)], 16, square=3.2)
    return [ball, border("Rim", -0.08, H + 0.035, 0.03), shell("Rerebrace", STEEL, [(H - 0.02, -0.52), (H, -0.5), (H, -0.06), (H - 0.02, -0.04)]),
            flute("Ridge", [(0, -(H + 0.07), 0.1), (0, -0.3, 0.615), (0, 0.3, 0.615), (0, H + 0.07, 0.1)], out=(0, 0, 1))]


def armet():
    visor = STEEL + "@Visor"
    skull = forge.lathe("Skull", STEEL, [(R, 0.02), (R * 0.99, 0.2), (R * 0.88, 0.42), (R * 0.62, 0.6), (R * 0.28, 0.69), (0, 0.71)], 20)
    wall = lambda name, fam, a0, a1, z0, z1, r, seg=12: forge.arc(name, fam, r, a0, a1, [(z0, -0.035), (z1, -0.035), (z1, 0.0), (z0, 0.0)], seg)
    parts = [skull, wall("Back", STEEL, 58, 302, -0.56, 0.04, R, 16), wall("Chin", STEEL, -60, 60, -0.56, -0.3, R),
             forge.lathe("NeckRim", GILT, [(R - 0.02, -0.6), (R + 0.012, -0.59), (R + 0.012, -0.54), (R - 0.02, -0.53)], 20),
             flute("Comb", [(0, -(R * 0.95), 0.2), (0, -0.2, 0.7), (0, 0.3, 0.68), (0, R * 0.97, 0.2)], out=(0, 0, 1))]
    beak = []  # the "sparrow's beak" visor: a pointed prow with the sight above it
    for i in range(9):
        a = math.radians(-64 + 16 * i)
        reach = R + 0.03 + 0.2 * math.cos(a * 1.4) ** 2
        beak.append((reach * math.sin(a), -reach * math.cos(a), 0))
    parts.append(forge.sweep("VisorBeak", visor, [(-0.3, -0.03), (-0.06, -0.03), (-0.06, 0.0), (-0.3, 0.0)], beak, side=(0, 0, 1)))
    parts.append(wall("VisorBrow", visor, -64, 64, 0.0, 0.1, R + 0.03))
    for i, x in enumerate((-1, 1)):
        a = math.radians(62)
        pivot = forge.lathe(f"Pivot{i}", GILT + "@Visor", [(0, -0.02), (0.05, -0.012), (0.05, 0.012), (0, 0.02)], 8)
        parts.append(forge.place(pivot, at=(x * (R + 0.04) * math.sin(a), -(R + 0.04) * math.cos(a), 0.0), rot=(0, 90, 0)))
    plume = forge.sweep("Plume", "Cloth#8A3A3A", [(-0.05, -0.06), (0.05, -0.06), (0.03, 0.06), (-0.03, 0.06)],
                        [(0, 0.3, 0.7), (0, 0.42, 0.95), (0, 0.7, 1.0), (0, 0.95, 0.8), (0, 1.05, 0.5)], [(0.6, 0.6), (1, 1), (1.2, 1.2), (1, 1), (0.3, 0.3)], side=(1, 0, 0))
    return parts + [plume]


ITEMS = {"SamuraiTorso": samurai_torso, "SamuraiSkirt": samurai_skirt, "SamuraiPauldron": samurai_pauldron, "Kabuto": kabuto,
         "RomanTorso": roman_torso, "RomanSkirt": roman_skirt, "RomanPauldron": roman_pauldron, "Galea": galea,
         "ItalianTorso": italian_torso, "ItalianSkirt": italian_skirt, "ItalianPauldron": italian_pauldron, "Armet": armet}
UNIT_OF = {name: ("Head" if name in ("Kabuto", "Galea", "Armet") else {"Torso": "UpperTorso", "Skirt": "LowerTorso", "Pauldron": "UpperArm"}[name.replace("Samurai", "").replace("Roman", "").replace("Italian", "")])
           for name in ITEMS}
HINGES = {"Armet": {"piece": "Visor", "pivot": (0, 0, 0.0), "axis": "X", "open": -60}}
MAP_SIZE = {name: 256 for name in ITEMS if "Pauldron" in name or "Skirt" in name}
