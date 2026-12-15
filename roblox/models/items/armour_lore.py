"""Lore armour: sets worn by the orders, cities and peoples of the sourcebook.

Purpose: armour that tells you where its wearer stands, each set finished to the Wall Paladin's
standard: its own silhouette, a centrepiece on the breast, a back piece, layered and trimmed
plates, and a light of its own (the tinted "Gem" mesh). Flowing cloth is never modelled here:
DRAPES names the real cloth (ClothWear kinds) each set's chest piece hangs in the game.
Every helm also has a hooded version (<Set>HoodedHelm), a cowl worn over it.
Dependencies: forge.py, armour_kit.py, armour_forged.py, armour_fantasy.py, fitting.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS, GLOW, DRAPES, HOODS.
"""
from __future__ import annotations

import math

import fitting
import forge
from armour_fantasy import ARCH, spike, wall
from armour_forged import BLACK, DARK, GEM, R, band, boot, dome, gauntlet, glove, helm_skull, lame, neck, rib, shell, shin, strap_x, vambrace
from armour_gothic import H
from armour_kit import block, buckle_belt, cell, chamf, conduit, cross, hband, hooded, pauldron, plackart, pouch, rivets, seal, tassets

FRONT, BACK = -(H + 0.03), H + 0.03

# The colour the game gives each set's tinted ("Gem") faces.
GLOW = {"WallPaladin": "#FFE6A0", "Inquisitor": "#C8223A", "Viatic": "#FFC870", "Leviathan": "#5FE0E0", "StormWall": "#BFE8FF",
        "Astorre": "#FF8A2C", "FellLegion": "#5CFF8A", "Vessina": "#C0182E", "Arrendell": "#B8E060", "Aesir": "#7EC0FF", "Gladiator": "#E3B23C"}
# The real cloth each set's chest piece wears (ClothData kinds): (kind, colour).
DRAPES = {
    "WallPaladin": [("Tabard", "#E8E0C8"), ("BackTabard", "#E8E0C8")],
    "Inquisitor": [("CoatSkirt", "#2A2624")],
    "Viatic": [("Tabard", "#B08A58"), ("BackTabard", "#8A6E4A")],
    "Leviathan": [("Tabard", "#B8B09A"), ("BackTabard", "#5E6A64")],
    "StormWall": [("Tabard", "#3E5A50"), ("BackTabard", "#3E5A50")],
    "Astorre": [("Tabard", "#5A4030")],
    "FellLegion": [("Cape", "#1E2622"), ("Tabard", "#1A1E1C")],
    "Vessina": [("CoatSkirt", "#5A1A24"), ("Cape", "#1A1416")],
    "Arrendell": [("Tabard", "#4A5E34"), ("BackTabard", "#3E4A2C")],
    "Aesir": [("Cape", "#34466A"), ("Tabard", "#4A3A2A")],
    "Gladiator": [("Tabard", "#8A2A22"), ("Cape", "#7A221C")],
}
# The cowl of each hooded helm: (cloth family, hem trim or None).
HOODS = {"WallPaladin": ("Cloth#E8E0C8", "Gold"), "Inquisitor": ("Cloth#22201E", "Cloth#6E1A1A"), "Viatic": ("Cloth#8A7458", "Brass"),
         "StormWall": ("Cloth#3E4A50", "Copper#7AC0A8"), "Astorre": ("Cloth#5A4030", "Brass"),
         "FellLegion": ("Cloth#1E2420", None), "Vessina": ("Cloth#3A0E16", "Gold"), "Arrendell": ("Cloth#4A5E34", None),
         "Aesir": ("Cloth#5A4A3A", "Gold"), "Gladiator": ("Cloth#7A221C", "Gold")}


def sunk_slit(name, at_angle, z, r, width=0.055, height=0.009, slant=0.18, socket=(0.065, 0.11), side=1):
    """An eye that burns: a dark socket sunk into a mask and a narrow glowing slit inside it."""
    a = math.radians(at_angle)
    nx, ny = math.sin(a), -math.cos(a)
    hole = [(zz * socket[0] + (-side * 0.3 * y * socket[1]), y * socket[1]) for zz, y in ((-1, -0.55), (-0.45, -1), (0.55, -1), (1, -0.4), (1, 0.4), (0.55, 1), (-0.45, 1), (-1, 0.55))]
    slit = [(zz * height + (-side * slant * y * width), y * width) for zz, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return [forge.sweep(name + "Socket", "Obsidian", hole, [(nx * (r - 0.03), ny * (r - 0.03), z), (nx * (r + 0.004), ny * (r + 0.004), z)], side=(0, 0, 1)),
            forge.sweep(name, GEM, slit, [(nx * (r - 0.01), ny * (r - 0.01), z), (nx * (r + 0.008), ny * (r + 0.008), z)], side=(0, 0, 1))]


def grate(prefix, metal, at, w=0.12, h=0.12, bars=4):
    """A glowing core behind a grate of bars (a furnace mouth, a storm cell, a heart)."""
    x, y, z = at
    parts = [block(prefix + "Glow", GEM, (x, y + 0.01, z - h), (x, y + 0.01, z + h), (w, 0.012), side=(1, 0, 0), c=0.2),
             block(prefix + "Frame", metal, (x, y - 0.005, z - h - 0.03), (x, y - 0.005, z + h + 0.03), (w + 0.03, 0.012), side=(1, 0, 0), c=0.15)]
    parts[-1].scale = (1, 1, 1)
    for i in range(bars):
        bx = x - w + (i + 0.5) * 2 * w / bars
        parts.append(block(f"{prefix}Bar{i}", metal, (bx, y - 0.02, z - h), (bx, y - 0.02, z + h), (0.012, 0.012), side=(1, 0, 0), c=0.3))
    return parts


# =====================================================================================
# WALL PALADIN (Lumengard): a holy templar in blackened plate, run on reliquary batteries.
# Elden Ring kin: the Haligtree knights' gilt over black. Black plate, gold trim, red seals,
# a reliquary pack of three cells feeding a sun-core and the halo through brass conduits.
# =====================================================================================
WP, WG = "Steel#5A5A64", "Gold"


def wallpaladin_helm():
    """A templar great helm: round skull, a face plate with a cross-shaped sight, a halo lit from the batteries."""
    parts = [helm_skull("Skull", WP), wall("Face", WP + "@Visor", -60, 60, -0.5, 0.18, R + 0.025, 10, flare=[0.96, 1, 1.04, 1.08, 1.1, 1.1, 1.1, 1.08, 1.04, 1, 0.96]),
             wall("Slit", BLACK + "@Visor", -42, 42, -0.01, 0.055, R + 0.068, 8),
             wall("SlitTop", WG + "@Visor", -46, 46, 0.06, 0.085, R + 0.072, 8), wall("SlitLow", WG + "@Visor", -46, 46, -0.04, -0.015, R + 0.072, 8),
             wall("Back", WP, 60, 300, -0.5, -0.02, R, 14), neck("Gorget", WP, R + 0.04),
             rib("Comb", WG, [(0, -(R * 0.9), 0.4), (0, -0.2, 0.76), (0, 0.3, 0.72), (0, R * 0.95, 0.3)], out=(0, 0, 1)),
             hband("Brow", WG, 0.2, R + 0.03, 0.035)]
    parts.append(forge.sweep("Sight", BLACK + "@Visor", [(-0.034, -0.012), (0.034, -0.012), (0.034, 0.012), (-0.034, 0.012)], [(0, -(R + 0.075), -0.3), (0, -(R + 0.075), 0.05)], side=(1, 0, 0)))
    halo = forge.arc("Halo", WG, 0.54, 0, 360, [(-0.016, -0.045), (0.016, -0.045), (0.016, 0.045), (-0.016, 0.045)], 32)
    light = forge.arc("HaloLight", GEM, 0.47, 0, 360, [(-0.022, -0.018), (0.022, -0.018), (0.022, 0.018), (-0.022, 0.018)], 32)
    parts += [forge.place(o, at=(0, 0.72, 0.5), rot=(82, 0, 0)) for o in (halo, light)]
    parts.append(conduit("HaloFeed", [(0, R * 0.95, 0.0), (0, R + 0.1, 0.06), (0, 0.72, -0.02)]))
    return parts


def wallpaladin_torso():
    parts = [shell("Breast", WP, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             rib("Keel", WG, [(0, FRONT - 0.01, -0.36), (0, FRONT - 0.03, -0.05)])]
    parts += plackart("Plackart", WP, WG, FRONT, 0.0, -0.34, 0.34)
    parts += buckle_belt("Belt", "Leather#3A2C22", WG)
    parts += cross("CoreCross", WG, (0, FRONT - 0.03, 0.2), 0.26, 0.03)
    parts += [dome("CoreRim", WG, (0, FRONT - 0.035, 0.24), 0.13, "front", 0.04, 12), dome("Core", GEM, (0, FRONT - 0.06, 0.24), 0.1, "front", 0.04, 12)]
    parts += seal("SealL", (-0.32, FRONT - 0.02, 0.32)) + seal("SealR", (0.3, FRONT - 0.02, -0.1), strips=3)
    pack = forge.lathe("Pack", WP, [(0.0, -0.2), (0.3, -0.2), (0.3, 0.42), (0.0, 0.42)], 4, square=12)
    parts.append(forge.place(pack, at=(0, BACK + 0.17, 0.0), scale=(1.25, 0.55, 1.0)))
    for i, x in enumerate((-0.24, 0.0, 0.24)):
        parts += cell(f"Cell{i}", (x, BACK + 0.36, 0.24 if i == 1 else 0.18), 0.4 if i == 1 else 0.32, 0.075)
    parts += cross("PackCross", WG, (0, BACK + 0.02, -0.05), 0.12)
    for s in (-1, 1):  # conduits from the pack over the shoulders to the core
        parts.append(conduit(f"Feed{s}", [(s * 0.2, BACK + 0.1, 0.36), (s * 0.22, 0.0, 0.56), (s * 0.18, FRONT - 0.02, 0.46), (s * 0.1, FRONT - 0.05, 0.3)]))
    return parts + tassets("Tasset", WP, WG, back=False)


def wallpaladin_pauldron():
    return pauldron("P", WP, WG, layers=2, reach=0.12) + \
        [forge.place(o, at=(H + 0.13, 0, 0.36), rot=(0, 0, 90)) for o in cross("Cross", WG, (0, 0, 0), 0.1, 0.02)] + \
        cell("Cell", (H + 0.1, 0.2, 0.36), 0.16, 0.04) + seal("Seal", (H + 0.06, -0.2, 0.42), strips=2)


def wallpaladin_bracer():
    return vambrace(WP) + [band("Edge", WG, 0.28, H, 0.03), dome("Couter", WP, (0, H + 0.02, 0.46), 0.17, "back")] + cell("Cell", (H + 0.06, 0, -0.08), 0.18, 0.04)


def wallpaladin_glove():
    return gauntlet(WP, cuff_top=1.05, flare=0.05) + [band("CuffEdge", WG, 1.0, H + 0.06, 0.05), dome("Knuckle", GEM, (0, -(H + 0.02), -0.05), 0.05, "front", 0.02, 8)]


def wallpaladin_greave():
    return shin(WP) + [dome("Poleyn", WP, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", WG, 0.32, H, 0.03)] + cross("Cross", WG, (0, -(H + 0.03), 0.02), 0.09, 0.015)


def wallpaladin_boot():
    return boot(WP, DARK, point=0.1) + [band("Cuff", WG, 0.4, H + 0.01, 0.03)]


# =====================================================================================
# INQUISITOR (the Asthopholean Inquisition): the witch-hunter who arrives first.
# Elden Ring kin: the Confessor and the Black Knife. Capotain hat with an iron band, an iron
# half-mask with a breathing grille, a long black coat (real cloth skirt), a bandolier of
# red phials, the iron seal of office on a chain, a bound writ-book at the hip.
# =====================================================================================
IQ, IQI, IQL = "Cloth#2A2624", "Iron#6A6A70", "Leather#2A2220"


def inquisitor_helm():
    crown = forge.lathe("Crown", IQ, [(R - 0.02, 0.12), (R + 0.01, 0.16), (R * 0.95, 0.5), (R * 0.9, 0.78), (R * 0.74, 0.86), (0, 0.88)], 16)
    brim = forge.lathe("Brim", IQ, [(R - 0.02, 0.12), (R + 0.26, 0.09), (R + 0.3, 0.12), (R + 0.26, 0.14), (R - 0.02, 0.17)], 20)
    parts = [crown, brim, hband("Band", IQI, 0.24, R * 0.99, 0.08), neck("Collar", IQ, R + 0.03),
             forge.place(forge.lathe("Buckle", "Silver", [(0.035, -0.012), (0.065, -0.012), (0.065, 0.012), (0.035, 0.012)], 4, square=12), at=(0, -(R + 0.02), 0.24), rot=(90, 0, 0))]
    # the half-mask: iron over mouth and nose, a grille of breathing slots, riveted at the cheeks (lifts on its hinge)
    parts.append(wall("Mask", IQI + "@Visor", -64, 64, -0.46, -0.06, R + 0.02, 12, flare=[1.0, 1.01, 1.02, 1.03, 1.04, 1.05, 1.05, 1.05, 1.04, 1.03, 1.02, 1.01, 1.0]))
    for i in range(5):
        a = math.radians(-24 + 12 * i)
        parts.append(forge.sweep(f"Slot{i}", BLACK + "@Visor", [(-0.012, -0.006), (0.012, -0.006), (0.012, 0.006), (-0.012, 0.006)],
                                 [(math.sin(a) * (R + 0.05), -math.cos(a) * (R + 0.05), -0.36), (math.sin(a) * (R + 0.05), -math.cos(a) * (R + 0.05), -0.18)], side=(math.cos(a), math.sin(a), 0)))
    parts += rivets("Rivet", "Silver@Visor", [(s * math.sin(math.radians(58)) * (R + 0.06), -math.cos(math.radians(58)) * (R + 0.06), z) for s in (-1, 1) for z in (-0.12, -0.38)], 0.02)
    return parts


def inquisitor_torso():
    parts = [shell("Coat", IQ, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Vest", IQL, [(H + 0.008, -0.34), (H + 0.016, -0.1), (H + 0.016, 0.3), (0.5, 0.42), (H + 0.01, 0.42)], segments=16)]
    parts += buckle_belt("Belt", IQL, IQI)
    for s in (-1, 1):  # two rows of iron buttons down the coat front
        parts += rivets(f"Button{s}", IQI, [(s * 0.16, FRONT - 0.005, 0.28 - i * 0.14) for i in range(5)], 0.03)
    # the seal of office on a chain, the Inquisition's cross cut into it
    parts += [dome("Seal", IQI, (0, FRONT - 0.03, 0.08), 0.15, "front", 0.04, 12), dome("SealRim", "Silver", (0, FRONT - 0.012, 0.08), 0.17, "front", 0.015, 12)]
    parts += cross("SealCross", "Cloth#6E1A1A", (0, FRONT - 0.075, 0.07), 0.07, 0.012)
    parts += [rib(f"Chain{s}", "Silver", [(s * 0.3, FRONT, 0.46), (s * 0.14, FRONT - 0.02, 0.26), (s * 0.04, FRONT - 0.03, 0.2)]) for s in (-1, 1)]
    # the bandolier of red phials, shoulder to hip
    sash = [(-0.44, FRONT - 0.03, 0.44), (0.0, FRONT - 0.05, -0.02), (0.44, FRONT - 0.03, -0.42)]
    parts.append(forge.sweep("Bandolier", IQL, [(-0.045, -0.012), (0.045, -0.012), (0.045, 0.012), (-0.045, 0.012)], sash, side=(0.7, 0, 0.7)))
    for i, t in enumerate((0.18, 0.34, 0.66, 0.82)):
        x, z = -0.44 + 0.88 * t, 0.44 - 0.86 * t
        parts += cell(f"Phial{i}", (x, FRONT - 0.1, z), 0.12, 0.03, cage=IQI)
    parts += pouch("Writ", IQL, (0.34, FRONT - 0.04, -0.3), (0.1, 0.05, 0.08), flap=IQI)
    return parts + seal("Writ", (-0.3, FRONT - 0.02, -0.26), strips=2, press="Silver")


def inquisitor_pauldron():
    """A layered leather capelet over the shoulder, edged in iron, a seal on the outside."""
    return pauldron("P", IQL, IQI, layers=2, reach=0.1, drop=0.2) + seal("Seal", (H + 0.11, 0, 0.22), facing="out", strips=1, press="Silver")


def inquisitor_bracer():
    return [shell("Cuff", IQL, [(H - 0.02, -0.44), (H + 0.04, -0.34), (H + 0.04, 0.1), (H - 0.01, 0.16)]), band("Edge", IQI, -0.34, H + 0.045, 0.03)] + \
        [band(f"Strap{i}", "Leather#4A3A2E", z, H + 0.045, 0.05) for i, z in enumerate((-0.18, -0.02))]


def inquisitor_glove():
    return glove(IQL, 0.9) + [block(f"Knuckle{i}", IQI, (-0.25 + i * 0.25, -(H + 0.02), -0.18), (-0.25 + i * 0.25, -(H + 0.02), -0.02), (0.1, 0.02), side=(1, 0, 0)) for i in range(3)]


def inquisitor_greave():
    return [shell("Boot", IQL, [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.04, 0.42), (H + 0.02, 0.46)]), band("Strap", IQI, 0.12, H + 0.01, 0.04), band("Strap2", IQI, -0.2, H - 0.005, 0.04)]


def inquisitor_boot():
    return boot(IQL, DARK, point=0.12) + [band("Buckle", "Silver", 0.3, H + 0.01, 0.03)]


# =====================================================================================
# VIATIC (road priests of the Gilded Path): the pilgrim who carries the light between waystations.
# Elden Ring kin: the Pilgrims and the Perfumers. A wide hat hung with charms, a layered
# mantle, a wooden reliquary frame on the back carrying the way-lantern, a rope belt with a
# gourd and a bell; real cloth sash front and back.
# =====================================================================================
VI, VIH, VIW = "Cloth#8A7A5E", "Cloth#6A5A44", "Timber#8A6A48"


def viatic_helm():
    crown = forge.lathe("Crown", VIH, [(R - 0.02, 0.1), (R + 0.005, 0.14), (R * 0.92, 0.46), (R * 0.66, 0.58), (0, 0.6)], 16)
    brim = forge.lathe("Brim", VIH, [(R - 0.02, 0.1), (R + 0.46, 0.0), (R + 0.48, 0.03), (R + 0.44, 0.04), (R - 0.02, 0.16)], 20)
    parts = [crown, brim, hband("Cord", "Leather", 0.16, R, 0.05), neck("Wrap", VI, R + 0.03),
             forge.place(forge.lathe("Waymark", "Brass", [(0, 0.02), (0.07, 0.01), (0.07, -0.004), (0, -0.004)], 8), at=(0, -(R + 0.02), 0.32), rot=(80, 0, 0))]
    for i, a in enumerate((-160, -120, -60, 60, 120, 160)):  # road charms hang from the brim
        x, y = math.sin(math.radians(a)) * (R + 0.38), -math.cos(math.radians(a)) * (R + 0.38)
        drop = 0.14 + 0.05 * (i % 2)
        parts.append(forge.sweep(f"String{i}", "Leather", [(-0.006, -0.006), (0.006, -0.006), (0.006, 0.006), (-0.006, 0.006)], [(x, y, 0.02), (x, y, -drop)], side=(1, 0, 0)))
        parts.append(forge.place(forge.lathe(f"Charm{i}", "Brass" if i % 2 else "Bone", [(0, 0.03), (0.035, 0.0), (0, -0.03)], 6), at=(x, y, -drop - 0.03)))
    return parts


def viatic_torso():
    parts = [shell("Robe", VI, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Mantle", VIH, [(0.36, 0.5), (0.5, 0.48), (H + 0.05, 0.3), (H + 0.07, 0.04), (H + 0.04, 0.02)]),
             band("Rope", "Cloth#C8B890", -0.38, H + 0.015, 0.05)]
    parts.append(forge.place(forge.lathe("Scallop", "Bone", [(0, 0.02), (0.09, 0.012), (0.1, -0.004), (0, -0.004)], 10), at=(0, FRONT - 0.07, 0.22), rot=(90, 0, 0)))
    parts += pouch("Satchel", "Leather", (-0.3, FRONT - 0.04, -0.3), (0.12, 0.05, 0.1))
    parts.append(forge.place(forge.lathe("Gourd", "Timber#B09060", [(0, -0.1), (0.06, -0.08), (0.07, -0.02), (0.04, 0.02), (0.05, 0.06), (0.03, 0.1), (0, 0.11)], 10), at=(0.34, FRONT - 0.06, -0.36)))
    parts.append(forge.place(forge.lathe("Bell", "Brass", [(0, 0.04), (0.02, 0.035), (0.035, 0.0), (0.045, -0.04), (0, -0.04)], 10), at=(0.12, FRONT - 0.04, -0.48)))
    # the reliquary frame: two uprights and crossbars of road wood, the way-lantern hung in it
    for s in (-1, 1):
        parts.append(block(f"Upright{s}", VIW, (s * 0.3, BACK + 0.08, -0.4), (s * 0.3, BACK + 0.1, 0.66), (0.03, 0.03), side=(1, 0, 0)))
    for i, z in enumerate((-0.3, 0.2, 0.6)):
        parts.append(block(f"Crossbar{i}", VIW, (-0.33, BACK + 0.1, z), (0.33, BACK + 0.1, z), (0.025, 0.025), side=(0, 0, 1)))
    parts.append(block("Lantern", "Brass", (0, BACK + 0.2, -0.06), (0, BACK + 0.2, 0.16), (0.1, 0.09), side=(1, 0, 0), c=0.3))
    parts += cell("WayLight", (0, BACK + 0.2, 0.05), 0.16, 0.07)
    parts.append(forge.place(forge.lathe("Roll", "Cloth#6A5A44", [(0.0, -0.32), (0.08, -0.32), (0.08, 0.32), (0.0, 0.32)], 10), at=(0, BACK + 0.14, 0.42), rot=(0, 90, 0)))
    for s in (-1, 1):  # shoulder straps
        parts.append(forge.sweep(f"Strap{s}", "Leather", [(-0.035, -0.01), (0.035, -0.01), (0.035, 0.01), (-0.035, 0.01)], [(s * 0.22, BACK, 0.4), (s * 0.24, 0.0, 0.54), (s * 0.22, FRONT - 0.07, 0.36), (s * 0.24, FRONT - 0.05, 0.0)], side=(1, 0, 0)))
    return parts


def viatic_pauldron():
    return [lame("Mantle", VIH, 0.62, 0.12, 0.42, H + 0.08), lame("Mantle2", VI, 0.2, -0.04, H + 0.08, H + 0.1), band("Hem", "Brass", -0.02, H + 0.1, 0.02),
            forge.place(forge.lathe("Charm", "Brass", [(0, 0.03), (0.04, 0.0), (0, -0.03)], 6), at=(H + 0.12, 0, 0.12))]


def viatic_bracer():
    return [band(f"Wrap{i}", VI, z, H - 0.01, 0.08) for i, z in enumerate((-0.32, -0.14, 0.04))] + \
        [forge.place(forge.lathe(f"Bead{i}", "Bone" if i % 2 else "Timber#5A4630", [(0, 0.025), (0.028, 0.0), (0, -0.025)], 6), at=(math.cos(i * 0.7) * (H + 0.02), math.sin(i * 0.7) * (H + 0.02), -0.42)) for i in range(9)]


def viatic_glove():
    return glove("Leather#8A7060", 0.6) + [band("Wrap", VI, 0.3, H + 0.02, 0.16)]


def viatic_greave():
    return [band(f"Wrap{i}", VI, z, H - 0.02, 0.08) for i, z in enumerate((-0.35, -0.15, 0.05, 0.25))] + [dome("Kneepad", "Leather", (0, -H - 0.01, 0.42), 0.15, "front")]


def viatic_boot():
    return boot("Leather#8A7060", DARK) + [band("Wrap", VI, 0.3, H + 0.005, 0.12), band("Wrap2", VI, 0.05, H + 0.005, 0.06)]


# =====================================================================================
# LEVIATHAN (Siren's End): armour cut from a leviathan calf by the bone-ship rigging crews.
# Elden Ring kin: the bone and the Dragon Communion. A faceted leviathan skull over the head with
# sunk glowing sockets and a jaw of teeth, a ribcage over sharkskin lashed with rigging rope,
# a harpoon slung across the back, glowing tide-nodules; sailcloth and net as real cloth.
# =====================================================================================
BN, ROPE, SKIN = "Bone#D8CCB0", "Cloth#A89470", "Vellum#5E6E6E"


def leviathan_helm():
    """A leviathan calf's skull worn over the head, cut in flat facets like the beast hoods: a long snout
    over the brow, its upper teeth framing the face, sunk glowing sockets, barnacles and a fin ridge."""
    s0 = R + 0.04
    parts = [forge.lathe("Skull", BN, [(R + 0.02, 0.1), (s0 + 0.02, 0.4), (s0 - 0.02, 0.62), (s0 - 0.16, 0.8), (0, 0.8)], 8, square=10),
             wall("Back", BN, 60, 300, -0.5, 0.1, R + 0.01, 14), neck("Hide", SKIN, R + 0.03)]
    under, bw, bh = 0.5, 0.4, 0.16
    path = [(0, -(s0 - 0.25), under + bh), (0, -s0 - 0.03, under + bh - 0.01), (0, -(s0 + 0.5), under + 0.1 - 0.12)]
    parts.append(forge.sweep("Snout", BN, chamf(0.3), path, [(bw, bh), (bw * 0.95, bh * 0.98), (0.12, 0.08)], side=(1, 0, 0)))
    parts.append(block("Brow", BN, (0, -s0 + 0.1, under + bh * 2 - 0.01), (0, -(s0 + 0.32), under + bh * 2 - 0.1), (bw * 0.6, 0.04), (0.1, 0.03), side=(1, 0, 0)))
    for s in (-1, 1):
        ey = -s0 - 0.02
        parts.append(block(f"Socket{s}", "Obsidian", (s * (bw - 0.02), ey + 0.06, under + bh * 1.2), (s * (bw + 0.01), ey - 0.1, under + bh * 1.15), (0.05, 0.02), side=(0, 0, 1), c=0.3))
        parts.append(block(f"Eye{s}", GEM, (s * (bw + 0.012), ey + 0.02, under + bh * 1.2), (s * (bw + 0.016), ey - 0.07, under + bh * 1.17), (0.012, 0.012), side=(0, 0, 1), c=0.3))
        for t in range(5):  # the upper teeth along the jaw
            f = (t + 1) / 6
            parts.append(spike(f"Tooth{s}{t}", BN, (s * (bw + (0.12 - bw) * f) * 0.8, -s0 - 0.04 - 0.46 * f, under + 0.02 - 0.12 * f), (180, 0, 0), length=0.07 + 0.03 * (t % 2), base=0.02))
        parts += [dome(f"Barnacle{s}{i}", "Rock", (s * (s0 - 0.05), -0.1 + i * 0.16, 0.5 + 0.06 * i), 0.04, "out" if s > 0 else "in", 0.03, 6) for i in range(3)]
        parts.append(wall(f"Jaw{s}", BN, 22 if s > 0 else 302, 58 if s > 0 else 338, -0.5, 0.1, R + 0.03, 4))
    parts += [block(f"Fin{i}", BN, (0, -0.3 + i * 0.22, 0.78), (0, -0.24 + i * 0.22, 0.9 - abs(i - 1.5) * 0.03), (0.025, 0.07), (0.01, 0.04), side=(1, 0, 0)) for i in range(4)]
    return parts


def leviathan_torso():
    parts = [shell("Hide", SKIN, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             rib("Sternum", BN, [(0, FRONT - 0.02, -0.42), (0, FRONT - 0.04, 0.0), (0, FRONT - 0.02, 0.42)], scales=[(2, 2), (2.4, 2.4), (2.4, 2.4), (2, 2)])]
    for i, z in enumerate((0.32, 0.16, 0.0, -0.16)):  # ribs curving round the chest from the sternum
        for s in (-1, 1):
            parts.append(rib(f"Rib{i}{s}", BN, [(s * 0.04, FRONT - 0.03, z + 0.02), (s * 0.28, FRONT - 0.02, z - 0.04), (s * 0.5, FRONT + 0.12, z - 0.1)], scales=[(2, 2), (2.2, 2.2), (1.4, 1.4)]))
    parts.append(forge.sweep("Rope", ROPE, [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)], [(0.42, FRONT - 0.04, 0.42), (0.0, FRONT - 0.07, -0.05), (-0.42, FRONT - 0.04, -0.4)], side=(0.7, 0, 0.7)))
    parts += buckle_belt("Belt", "Leather#3A3430", "Iron")
    parts += [dome(f"Nodule{i}", GEM, (x, FRONT - 0.05, z), 0.035, "front", 0.02, 6) for i, (x, z) in enumerate(((-0.2, 0.25), (0.22, 0.08), (-0.14, -0.08)))]
    # the back: a ridge of vertebrae and a harpoon slung across
    parts += [block(f"Vertebra{i}", BN, (0, BACK, 0.4 - i * 0.18), (0, BACK + 0.1, 0.36 - i * 0.18), (0.09, 0.06), (0.06, 0.04), side=(1, 0, 0)) for i in range(5)]
    parts.append(conduit("Shaft", [(-0.5, BACK + 0.16, -0.5), (0.6, BACK + 0.16, 0.66)], radius=0.03, family="Timber#6A5038"))
    parts.append(forge.sweep("Harpoon", "Iron", chamf(0.2), [(0.6, BACK + 0.16, 0.66), (0.78, BACK + 0.16, 0.92)], [(0.06, 0.02), (0.0, 0.0)], side=(0, 1, 0)))
    for s in (-1, 1):
        parts.append(forge.sweep(f"Barb{s}", "Iron", chamf(0.2), [(0.66, BACK + 0.16, 0.75), (0.66 + s * 0.06, BACK + 0.16, 0.66)], [(0.02, 0.012), (0.0, 0.0)], side=(0, 1, 0)))
    return parts + tassets("Tasset", BN, ROPE, rows=1)


def leviathan_pauldron():
    return [shell("Scapula", BN, [(0.2, 0.64), (0.46, 0.6), (H + 0.1, 0.44), (H + 0.12, 0.2), (H + 0.09, 0.16)], segments=10)] + \
        [band(f"Coil{i}", ROPE, 0.12 - i * 0.07, H + 0.02, 0.05) for i in range(3)] + \
        [block(f"Fin{i}", BN, (H + 0.1, -0.15 + i * 0.15, 0.5), (H + 0.2, -0.1 + i * 0.15, 0.5 - 0.04 * i), (0.02, 0.05), (0.006, 0.02), side=(0, 1, 0)) for i in range(3)]


def leviathan_bracer():
    return vambrace(SKIN) + [rib(f"Bone{i}", BN, [(0, H + 0.01, -0.36 + i * 0.22), (0, H + 0.03, -0.2 + i * 0.22)], out=(0, 1, 0), scales=[(2, 2), (2, 2)]) for i in range(3)] + [band("Rope", ROPE, -0.4, H + 0.01, 0.06)]


def leviathan_glove():
    return glove(SKIN, 0.8) + [band("Rope", ROPE, 0.6, H + 0.03, 0.08)] + [spike(f"Claw{i}", BN, (-0.25 + i * 0.25, -(H + 0.01), -0.55), (180, 0, 0), length=0.08, base=0.02) for i in range(3)]


def leviathan_greave():
    return [shell("Wrap", SKIN, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), lame("Shin", BN, 0.3, -0.4, H + 0.02, H + 0.03), band("Rope", ROPE, 0.36, H + 0.02, 0.06)]


def leviathan_boot():
    return boot("Vellum#4E5A5A", DARK) + [band("Rope", ROPE, 0.3, H + 0.01, 0.08)]


# =====================================================================================
# STORMWALL: the bluff-top city of granite and green copper where lightning is caught.
# Elden Ring kin: Stormveil's knights and Raya Lucaria's machinery. Granite-grey plate with
# verdigris trim, a grated close helm with a short coiled rod, a storm cell on the back wound
# in copper, cables to the gauntlets' charged knuckles; green tabards as real cloth.
# =====================================================================================
SW, CG = "Steel#9AA0A4", "Copper#7AC0A8"  # green copper: verdigris over the bronze


def stormwall_helm():
    parts = [helm_skull("Skull", SW), wall("Back", SW, 50, 310, -0.5, 0.0, R, 14), hband("Brow", CG, 0.12, R + 0.02, 0.06), neck("Neck", SW, R + 0.03),
             wall("Visor", SW + "@Visor", -56, 56, -0.46, 0.12, R + 0.04, 10)]
    for i in range(7):  # a grate of vertical bars over the eyes
        a = math.radians(-36 + 12 * i)
        parts.append(block(f"Grate{i}", BLACK + "@Visor", (math.sin(a) * (R + 0.075), -math.cos(a) * (R + 0.075), -0.08), (math.sin(a) * (R + 0.075), -math.cos(a) * (R + 0.075), 0.08), (0.014, 0.008), side=(math.cos(a), math.sin(a), 0)))
    parts.append(wall("VisorRim", CG + "@Visor", -56, 56, 0.09, 0.12, R + 0.045, 10))
    parts.append(forge.lathe("Rod", CG, [(0.045, 0.74), (0.03, 0.86), (0.022, 0.96), (0, 0.99)], 6))
    parts += [hband(f"Coil{i}", "Copper", 0.8 + i * 0.045, 0.045, 0.02, 8) for i in range(3)]
    for s in (-1, 1):  # copper fins over the ears, swept back
        parts.append(block(f"Fin{s}", CG, (s * (R + 0.01), 0.0, 0.2), (s * (R + 0.08), 0.3, 0.32), (0.012, 0.08), (0.006, 0.03), side=(0, 0, 1)))
    return parts


def stormwall_torso():
    parts = [shell("Oilskin", "Cloth#4A5A58", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Breast", SW, [(H + 0.008, -0.14), (H + 0.018, 0.0), (H + 0.022, 0.3), (0.5, 0.42), (H + 0.008, 0.4)])]
    parts += plackart("Plackart", SW, CG, FRONT, -0.02, -0.34, 0.34) + buckle_belt("Belt", "Leather#3A3430", CG)
    bolt = [(0.04, FRONT - 0.02, 0.38), (-0.08, FRONT - 0.025, 0.22), (0.05, FRONT - 0.025, 0.2), (-0.05, FRONT - 0.025, 0.02)]
    parts.append(forge.sweep("Bolt", CG, [(-0.035, -0.012), (0.035, -0.012), (0.035, 0.012), (-0.035, 0.012)], bolt, [(1, 1), (1, 1), (1, 1), (0.2, 1)], side=(0, -1, 0)))
    parts.append(forge.sweep("BoltGlow", GEM, [(-0.012, -0.006), (0.012, -0.006), (0.012, 0.006), (-0.012, 0.006)], [(x, y - 0.012, z) for x, y, z in bolt], side=(0, -1, 0)))
    # the storm cell: a glass drum wound in copper, two short rods, cables over the shoulders to the arms
    drum = forge.lathe("Drum", GEM, [(0.0, -0.26), (0.13, -0.26), (0.13, 0.26), (0.0, 0.26)], 12)
    parts.append(forge.place(drum, at=(0, BACK + 0.18, 0.08)))
    parts += [forge.place(hband(f"Winding{i}", "Copper", 0.0, 0.135, 0.04, 12), at=(0, BACK + 0.18, -0.18 + i * 0.09)) for i in range(6)]
    parts += [forge.place(forge.lathe(f"DrumCap{k}", SW, [(0.0, -0.03), (0.16, -0.03), (0.16, 0.03), (0.0, 0.03)], 12), at=(0, BACK + 0.18, 0.08 + k * 0.29)) for k in (-1, 1)]
    for s in (-1, 1):
        parts.append(forge.lathe(f"Rod{s}", CG, [(0.025, 0.0), (0.018, 0.2), (0, 0.26)], 6))
        parts[-1].location = (s * 0.1, BACK + 0.18, 0.4)
        parts.append(conduit(f"Cable{s}", [(s * 0.14, BACK + 0.18, 0.3), (s * 0.36, BACK + 0.06, 0.5), (s * 0.5, 0.0, 0.5)], radius=0.018, family="Copper"))
    return parts + tassets("Tasset", SW, CG)


def stormwall_pauldron():
    return pauldron("P", SW, CG, layers=3, reach=0.1) + [forge.place(forge.lathe("Rod", CG, [(0.02, 0.0), (0.012, 0.14), (0, 0.18)], 6), at=(0.3, 0.1, 0.62), rot=(0, 20, 0))]


def stormwall_bracer():
    return vambrace(SW) + [band("Edge", CG, -0.4, H - 0.02, 0.04), band("Coil", "Copper", 0.1, H + 0.01, 0.06)] + [conduit("Cable", [(H, 0.1, 0.3), (H + 0.03, 0.12, -0.3)], radius=0.015, family="Copper")]


def stormwall_glove():
    return gauntlet(SW, cuff_top=0.9, flare=0.03) + [dome(f"Stud{i}", GEM, (-0.25 + i * 0.25, -(H + 0.03), -0.1), 0.035, "front", 0.02, 6) for i in range(3)] + [band("Cuff", CG, 0.85, H + 0.04, 0.04)]


def stormwall_greave():
    return shin(SW) + [band("Knee", CG, 0.3, H, 0.03), dome("Poleyn", SW, (0, -H - 0.01, 0.48), 0.17, "front")]


def stormwall_boot():
    return boot("Leather#3A3430", DARK) + [forge.sweep("ToeCap", CG, ARCH, [(0, -0.6, -0.14), (0, -0.75, -0.18)], [(0.95, 0.72), (0.9, 0.64)], side=(1, 0, 0))]


# =====================================================================================
# ASTORRE DEEPGUARD: dwarven plate from the halls inside the Colum mountains.
# Elden Ring kin: the Crucible knights and the Fire Monks. Squared heavy plate on pillars,
# a mask forged as a braided beard, rune slits burning forge-orange, a furnace grate on the
# breast, chimney vents on the back; a leather forge apron as real cloth.
# =====================================================================================
AS, ASB = "Iron#B0A090", "Brass"


def astorre_helm():
    skull = forge.lathe("Skull", AS, [(R + 0.03, -0.05), (R + 0.03, 0.3), (R * 0.96, 0.5), (R * 0.78, 0.66), (R * 0.4, 0.75), (0, 0.77)], 16, square=4)
    parts = [skull, wall("Mask", AS + "@Visor", -55, 55, -0.5, 0.0, R + 0.05, 10), wall("Back", AS, 55, 305, -0.5, -0.05, R + 0.02, 14),
             hband("Rune", ASB, 0.2, R + 0.05, 0.08), neck("Neck", AS, R + 0.05)]
    for s in (-1, 1):
        parts += sunk_slit(f"Eye{s}", s * 18, 0.06, R + 0.06, width=0.07, height=0.012, slant=0.05, socket=(0.05, 0.12), side=s)
    parts += [block(f"RuneSlit{i}", GEM, (math.sin(math.radians(a)) * (R + 0.07), -math.cos(math.radians(a)) * (R + 0.07), 0.18), (math.sin(math.radians(a)) * (R + 0.07), -math.cos(math.radians(a)) * (R + 0.07), 0.22), (0.02, 0.006), side=(math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) for i, a in enumerate((-40, -20, 0, 20, 40))]
    for i, x in enumerate((-0.18, -0.06, 0.06, 0.18)):  # a beard of forged braids, rings at the ends
        braid = [(x, -(R + 0.08), -0.1), (x * 1.1, -(R + 0.1), -0.3), (x * 1.2, -(R + 0.09), -0.46)]
        parts.append(forge.sweep(f"Braid{i}", ASB + "@Visor", chamf(0.4), braid, [(0.04, 0.02), (0.036, 0.02), (0.02, 0.016)], side=(1, 0, 0)))
        parts.append(forge.place(hband(f"BraidRing{i}", "Gold@Visor", 0.0, 0.035, 0.03, 8), at=(x * 1.15, -(R + 0.095), -0.36)))
    return parts


def astorre_torso():
    front = -(H + 0.05)
    parts = [shell("Breast", AS, [(0.5, -0.5), (0.52, -0.3), (H + 0.05, -0.05), (H + 0.05, 0.3), (0.52, 0.44), (0.34, 0.5)]),
             band("Rune1", ASB, 0.36, H + 0.06, 0.06), band("Rune2", ASB, -0.2, H + 0.06, 0.06)]
    parts += [block(f"Pillar{s}", AS, (s * 0.3, front - 0.01, -0.3), (s * 0.3, front - 0.01, 0.42), (0.06, 0.03), side=(1, 0, 0), c=0.2) for s in (-1, 1)]
    parts += [block(f"Capital{s}", ASB, (s * 0.3, front - 0.02, 0.38), (s * 0.3, front - 0.02, 0.44), (0.09, 0.04), side=(1, 0, 0), c=0.2) for s in (-1, 1)]
    parts += grate("Furnace", ASB, (0, front - 0.02, 0.08), 0.14, 0.13, 5)
    parts += buckle_belt("Belt", "Leather#3A2C22", ASB, r=H + 0.06)
    for s in (-1, 1):  # chimney vents on the back, embers in their mouths
        parts.append(forge.lathe(f"Vent{s}", AS, [(0.08, 0.0), (0.08, 0.5), (0.1, 0.52), (0.1, 0.58), (0.07, 0.58), (0.07, 0.1)], 8))
        parts[-1].location = (s * 0.22, BACK + 0.12, -0.05)
        parts.append(forge.place(forge.lathe(f"Ember{s}", GEM, [(0.0, 0.0), (0.065, 0.0), (0.065, 0.02), (0.0, 0.02)], 8), at=(s * 0.22, BACK + 0.12, 0.48)))
    parts += rivets("Rivet", ASB, [(x, front - 0.01, z) for x in (-0.42, 0.42) for z in (0.3, 0.0, -0.3)], 0.025)
    return parts + tassets("Tasset", AS, ASB, rows=2)


def astorre_pauldron():
    """Terraced slabs like the halls' stepped balconies, a rune slit burning in each step."""
    parts = pauldron("P", AS, ASB, layers=3, reach=0.13, drop=0.16)
    return parts + [block(f"Rune{i}", GEM, (H + 0.14 - i * 0.012, -0.12, 0.2 - i * 0.13), (H + 0.14 - i * 0.012, 0.12, 0.2 - i * 0.13), (0.012, 0.006), side=(0, 0, 1)) for i in range(3)]


def astorre_bracer():
    return [shell("Vambrace", AS, [(H - 0.01, -0.44), (H + 0.03, -0.3), (H + 0.04, 0.25), (H + 0.01, 0.38)]), band("Rune", ASB, 0.0, H + 0.045, 0.06),
            block("RuneGlow", GEM, (H + 0.05, -0.1, -0.2), (H + 0.05, 0.1, -0.2), (0.012, 0.006), side=(0, 0, 1))]


def astorre_glove():
    return gauntlet(AS, cuff_top=1.0, flare=0.08) + [band("Rune", ASB, 0.8, H + 0.07, 0.05)] + rivets("Knuckle", ASB, [(-0.25 + i * 0.25, -(H + 0.03), -0.1) for i in range(3)], 0.04)


def astorre_greave():
    return [shell("Greave", AS, [(H - 0.02, -0.48), (H + 0.03, -0.3), (H + 0.05, 0.2), (H + 0.02, 0.42)]), band("Rune", ASB, 0.0, H + 0.05, 0.06), dome("Poleyn", AS, (0, -H - 0.03, 0.46), 0.19, "front")]


def astorre_boot():
    return boot(AS, DARK, toe=1.05) + [band("Rune", ASB, 0.35, H + 0.015, 0.04)]


# =====================================================================================
# KAIROS FELL-LEGION: the dead city's soldiers in black iron.
# Elden Ring kin: the Night's Cavalry and the Bloodhound knights. A skull helm with sunk
# burning eyes, a carved ribcage with fell-fire in the seams, a skull lantern at the belt,
# bladed layered pauldrons, chains; a ragged cape and tabard as real cloth.
# =====================================================================================
FL = "Iron#4A4A4E"


def felllegion_helm():
    r = R + 0.006
    parts = [helm_skull("Skull", FL), wall("Mask", FL, -60, 60, -0.5, 0.12, r, 12), wall("Back", FL, 60, 300, -0.5, -0.02, R, 14), neck("Neck", FL, R + 0.04)]
    for s in (-1, 1):
        parts += sunk_slit(f"Eye{s}", s * 19, 0.0, r, side=s)
        parts.append(rib(f"Brow{s}", FL, [(s * 0.04, -(r + 0.01), 0.1), (s * 0.18, -(r + 0.02), 0.11), (s * 0.32, -(r - 0.03), 0.08)]))
        parts.append(rib(f"Cheek{s}", FL, [(s * 0.1, -(r + 0.01), -0.11), (s * 0.3, -(r - 0.03), -0.08)]))
    parts += [rib(f"Tooth{i}", FL, [(x, -(r + 0.01), -0.34), (x, -(r + 0.015), -0.2)]) for i, x in enumerate((-0.15, -0.05, 0.05, 0.15))]
    parts.append(rib("Nose", FL, [(0, -(r + 0.02), 0.04), (0, -(r + 0.04), -0.12)]))
    parts.append(rib("Crest", FL, [(0, -(R * 0.7), 0.6), (0, -0.1, 0.8), (0, 0.4, 0.66)], out=(0, 0, 1), scales=[(1.5, 1.5), (2, 2.5), (1.5, 1.5)]))
    return parts


def felllegion_torso():
    parts = [shell("Breast", FL, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, z in enumerate((0.28, 0.12, -0.04)):  # a carved ribcage; fell-fire shows in the seams between the bars
        parts.append(rib(f"Rib{i}", FL, [(-0.42, FRONT - 0.005, z - 0.05), (0, FRONT - 0.03, z + 0.02), (0.42, FRONT - 0.005, z - 0.05)], scales=[(1.4, 1.4), (1.8, 1.8), (1.4, 1.4)]))
        parts.append(forge.sweep(f"Seam{i}", GEM, [(-0.008, -0.004), (0.008, -0.004), (0.008, 0.004), (-0.008, 0.004)], [(-0.36, FRONT - 0.004, z - 0.12), (0, FRONT - 0.02, z - 0.06), (0.36, FRONT - 0.004, z - 0.12)], side=(0, 0, 1)))
    parts.append(rib("Spine", FL, [(0, FRONT - 0.02, -0.3), (0, FRONT - 0.04, 0.36)], scales=[(2, 2), (2, 2)]))
    parts += buckle_belt("Belt", "Leather#2A2624", FL)
    # the skull lantern at the hip, fell-fire behind its teeth
    parts.append(forge.lathe("Lantern", FL, [(0.0, -0.08), (0.07, -0.07), (0.09, 0.0), (0.07, 0.08), (0.0, 0.1)], 8, square=4))
    parts[-1].location = (0.32, FRONT - 0.1, -0.5)
    parts += sunk_slit("LanternEye", 0, -0.48, 0.09, width=0.03, height=0.01, slant=0, socket=(0.03, 0.06))
    parts[-2].location = parts[-1].location = (0.32, FRONT - 0.1, 0.0)
    parts.append(rib("LanternChain", "Iron", [(0.3, FRONT - 0.02, -0.38), (0.32, FRONT - 0.08, -0.42)]))
    parts += [rib(f"Chain{s}", "Iron", [(s * 0.45, FRONT + 0.05, 0.44), (s * 0.2, FRONT - 0.03, -0.1), (s * 0.05, FRONT - 0.03, -0.36)]) for s in (-1, 1)]
    return parts + tassets("Tasset", FL, "Iron#2E2E32", rows=2, back=True)


def felllegion_pauldron():
    parts = pauldron("P", FL, "Iron#2E2E32", layers=3, reach=0.12, drop=0.17)
    return parts + [block(f"Blade{i}", FL, (H + 0.08, -0.2 + i * 0.2, 0.56), (H + 0.2, -0.22 + i * 0.2, 0.7), (0.02, 0.06), (0.004, 0.012), side=(0, 1, 0)) for i in range(3)] + \
        [forge.sweep(f"Seam{i}", GEM, [(-0.006, -0.004), (0.006, -0.004), (0.006, 0.004), (-0.006, 0.004)], [(H + 0.125 - i * 0.012, -0.2, 0.26 - i * 0.15), (H + 0.125 - i * 0.012, 0.2, 0.26 - i * 0.15)], side=(0, 0, 1)) for i in range(2)]


def felllegion_bracer():
    return vambrace(FL) + [forge.sweep("Fire", GEM, [(-0.006, -0.004), (0.006, -0.004), (0.006, 0.004), (-0.006, 0.004)], [(H + 0.01, 0, -0.36), (H + 0.015, 0, 0.24)], side=(0, 1, 0)), band("Edge", "Iron#2E2E32", 0.26, H + 0.01, 0.04)]


def felllegion_glove():
    return gauntlet(FL, cuff_top=1.0, flare=0.05) + [spike(f"Claw{i}", FL, (-0.25 + i * 0.25, -(H + 0.02), -0.56), (180, 0, 0), length=0.1, base=0.025) for i in range(3)]


def felllegion_greave():
    return shin(FL) + [dome("Poleyn", FL, (0, -H - 0.01, 0.5), 0.18, "front"), block("Spur", FL, (0, -H - 0.12, 0.5), (0, -H - 0.24, 0.44), (0.02, 0.05), (0.004, 0.01), side=(1, 0, 0))]


def felllegion_boot():
    return boot(FL, DARK, point=0.08)


# =====================================================================================
# VESSINA: the vampire Houses' courtiers, veiled against the sun.
# Elden Ring kin: the Carian royals and Godwyn's courtiers. A wine hood with a gold circlet and
# a veil, a coat with a pane of house glass over the heart in a black-iron balcony frame,
# a lace jabot, gold-scalloped pauldrons; the coat skirt and a short black cape as real cloth.
# =====================================================================================
VW, VI_IRON = "Cloth#5A1A24", "Iron#3A3434"


def vessina_helm():
    hood = forge.lathe("Hood", VW, [(R + 0.0, 0.1), (R + 0.01, 0.34), (R * 0.9, 0.56), (R * 0.6, 0.68), (0, 0.72)], 16)
    parts = [hood, wall("Drape", VW, 52, 308, -0.5, 0.12, R + 0.005, 14), neck("Collar", VW, R + 0.03),
             hband("Circlet", "Gold", 0.22, R + 0.015, 0.05), dome("Jewel", GEM, (0, -(R + 0.035), 0.22), 0.055, "front", 0.03, 8),
             dome("Drop", "Gold@Visor", (0, -(R + 0.05), -0.36), 0.03, "front", 0.02, 6)]
    path, sizes = [], []
    for i in range(17):  # one smooth sheet round the face, falling to a point under the chin
        a = math.radians(-62 + i * 124 / 16)
        h = 0.54 - 0.24 * abs(math.degrees(a)) / 62
        path.append((math.sin(a) * (R + 0.03), -math.cos(a) * (R + 0.03), 0.2 - h / 2))
        sizes.append((h / 2, 0.008))
    parts.append(forge.sweep("Veil", "Cloth#2A1A20@Visor", [(-1, -1), (1, -1), (1, 1), (-1, 1)], path, sizes, side=(0, 0, 1)))
    for s in (-1, 1):
        parts.append(dome(f"Pin{s}", "Gold", (s * math.sin(math.radians(60)) * (R + 0.04), -math.cos(math.radians(60)) * (R + 0.04), 0.2), 0.035, "front", 0.02, 6))
    return parts


def vessina_torso():
    parts = [shell("Coat", VW, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), band("Sash", BLACK, -0.38, H + 0.014, 0.1)]
    parts.append(forge.sweep("Glass", GEM, [(-0.18, -0.008), (0.18, -0.008), (0.18, 0.008), (-0.18, 0.008)], [(0, FRONT - 0.01, -0.06), (0, FRONT - 0.01, 0.3)], side=(1, 0, 0)))
    for i, x in enumerate((-0.19, -0.06, 0.06, 0.19)):  # black iron balcony bars over the glass
        parts.append(forge.sweep(f"Bar{i}", VI_IRON, [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], [(x, FRONT - 0.025, -0.08), (x, FRONT - 0.025, 0.32)], side=(1, 0, 0)))
    parts.append(forge.place(forge.arc("Arch", VI_IRON, 0.19, -90, 90, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.024), (-0.012, 0.024)], 10), at=(0, FRONT - 0.02, 0.3), rot=(90, 0, 0)))
    parts.append(block("Sill", VI_IRON, (-0.24, FRONT - 0.03, -0.08), (0.24, FRONT - 0.03, -0.08), (0.025, 0.03), side=(0, 0, 1)))
    for i in range(3):  # the lace jabot at the throat
        parts.append(block(f"Jabot{i}", "Cloth#E8E0D8", (0, FRONT - 0.02 - i * 0.012, 0.48 - i * 0.07), (0, FRONT - 0.03 - i * 0.012, 0.4 - i * 0.07), (0.09 - i * 0.015, 0.012), (0.12 - i * 0.015, 0.01), side=(1, 0, 0), c=0.4))
    parts += rivets("Button", "Gold", [(s * 0.3, FRONT - 0.005, z) for s in (-1, 1) for z in (0.2, 0.05, -0.1, -0.25)], 0.025)
    parts += [dome(f"Bat{s}", "Gold", (s * 0.34, FRONT - 0.01, 0.38), 0.05, "front", 0.015, 6) for s in (-1, 1)]
    return parts


def vessina_pauldron():
    parts = [lame("Cap", VW, 0.62, 0.3, 0.42, H + 0.05)]
    for i in range(5):  # gold scallops along the edge
        a = math.radians(-60 + 30 * i)
        parts.append(forge.place(forge.lathe(f"Scallop{i}", "Gold", [(0, 0.012), (0.06, 0.008), (0.07, 0.0), (0, -0.004)], 8), at=(H + 0.06, math.sin(a) * 0.36, 0.28), rot=(0, 90, 0)))
    return parts + [lame("Lace", "Cloth#E8E0D8", 0.3, 0.2, H + 0.055, H + 0.07), band("Trim", "Gold", 0.32, H + 0.055, 0.03)]


def vessina_bracer():
    return [shell("Sleeve", VW, [(H - 0.02, -0.42), (H, 0.0), (H + 0.01, 0.3)]), lame("Lace", "Cloth#E8E0D8", -0.3, -0.48, H + 0.02, H + 0.08), band("Cuff", "Gold", -0.28, H + 0.02, 0.03)]


def vessina_glove():
    return glove("Leather#2A1A1E", 0.8) + [dome("Ring", GEM, (0, -(H + 0.02), -0.2), 0.03, "front", 0.02, 6)]


def vessina_greave():
    return [shell("Boot", "Leather#2A1A1E", [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.03, 0.42), (H + 0.01, 0.44)]), band("Buckle", "Gold", 0.36, H + 0.03, 0.03)]


def vessina_boot():
    return boot("Leather#2A1A1E", DARK, point=0.14) + [band("Heel", "Gold", 0.3, H + 0.01, 0.02)]


# =====================================================================================
# ARRENDELL GROWNWOOD: plates of trained living wood from the stilt city over dark water.
# Elden Ring kin: the Tree Sentinels' gilt bark and the briar armour. Braided wood grown into
# plates, sap knots glowing like amber, moss in the joints, a woven branch round-shield grown
# on the back, a crown of low branches; moss tabards as real cloth.
# =====================================================================================
WD, BARK, MOSS = "Timber#8A7050", "Timber#5A4630", "Cloth#5A7A40"


def braid(prefix, family, a, b, n=3, r=0.03, twist=1.0):
    """Strands of trained wood twisted round each other from a to b."""
    parts = []
    for k in range(n):
        pts = []
        for t in range(7):
            f = t / 6
            ang = twist * f * 2 * math.pi + k * 2 * math.pi / n
            pts.append((a[0] + (b[0] - a[0]) * f + math.cos(ang) * r, a[1] + (b[1] - a[1]) * f + math.sin(ang) * r * 0.5, a[2] + (b[2] - a[2]) * f))
        parts.append(forge.sweep(f"{prefix}{k}", family, chamf(0.4), pts, [(r * 0.7, r * 0.7)] * 7, side=(0, 1, 0) if abs(b[2] - a[2]) > abs(b[0] - a[0]) else (0, 0, 1)))
    return parts


def arrendell_helm():
    parts = [helm_skull("Skull", WD), wall("Back", WD, 55, 305, -0.5, 0.0, R, 14), hband("Bark", BARK, 0.08, R + 0.02, 0.1), neck("Neck", BARK, R + 0.03),
             wall("Mask", WD + "@Visor", -52, 52, -0.42, 0.04, R + 0.03, 10)]
    for s in (-1, 1):
        parts += sunk_slit(f"Eye{s}", s * 18, -0.08, R + 0.04, width=0.05, height=0.012, slant=0.1, socket=(0.05, 0.09), side=s)
    for i, a in enumerate((-60, -30, 0, 30, 60)):  # a crown of low branches grown back over the skull
        x, y = math.sin(math.radians(a)) * R, -math.cos(math.radians(a)) * R
        parts.append(forge.sweep(f"Branch{i}", WD, chamf(0.4), [(x, y, 0.32), (x * 0.9, y * 0.6, 0.62), (x * 0.7, y * 0.1 + 0.25, 0.8)], [(0.035, 0.035), (0.025, 0.025), (0.004, 0.004)], side=(1, 0, 0)))
    parts += [dome(f"Sap{s}", GEM, (s * 0.36, -0.38, 0.4), 0.04, "front", 0.02, 6) for s in (-1, 1)]
    return parts + [dome(f"Moss{i}", MOSS, (math.sin(math.radians(a)) * R * 0.9, -math.cos(math.radians(a)) * R * 0.9, 0.5), 0.06, "up", 0.03, 6) for i, a in enumerate((-80, -40, 40, 80))]


def arrendell_torso():
    """Grown plates of living wood overlapping down the chest like shelf fungus, a braided keel,
    a heartknot of glowing sap, the woven round-shield grown on the back."""
    parts = [shell("Bark", BARK, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for i, z in enumerate((0.3, 0.1, -0.1)):
        y = FRONT - 0.015 - i * 0.008
        parts.append(block(f"Plate{i}", WD, (0, y, z - 0.13), (0, y - 0.03, z + 0.06), (0.4 - i * 0.03, 0.022), (0.42 - i * 0.03, 0.022), side=(1, 0, 0), c=0.5))
        parts += braid(f"Edge{i}", BARK, (-0.4 + i * 0.03, y - 0.03, z - 0.13), (0.4 - i * 0.03, y - 0.03, z - 0.13), n=2, r=0.018, twist=4)
    parts += braid("Keel", WD, (0, FRONT - 0.06, -0.36), (0, FRONT - 0.06, 0.44), n=3, r=0.03, twist=2)
    parts += [dome("Heartknot", WD, (0, FRONT - 0.07, 0.04), 0.12, "front", 0.06, 10), dome("Heart", GEM, (0, FRONT - 0.12, 0.04), 0.06, "front", 0.03, 8)]
    parts += buckle_belt("Belt", "Leather#4A3A2E", BARK)
    parts.append(forge.place(forge.arc("Rim", WD, 0.38, 0, 360, [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)], 20), at=(0, BACK + 0.06, 0.06), rot=(90, 0, 0)))
    for k in range(5):
        a = math.radians(k * 36)
        parts.append(block(f"Weave{k}", WD, (math.cos(a) * 0.36, BACK + 0.07, 0.06 + math.sin(a) * 0.36), (-math.cos(a) * 0.36, BACK + 0.07, 0.06 - math.sin(a) * 0.36), (0.025, 0.02), side=(0, 1, 0)))
    parts += [dome(f"Moss{i}", MOSS, (x, FRONT - 0.05, z), 0.06, "front", 0.03, 6) for i, (x, z) in enumerate(((-0.38, 0.4), (0.36, -0.06), (-0.22, -0.24)))]
    parts += [dome(f"Sap{i}", GEM, (x, FRONT - 0.05, z), 0.03, "front", 0.02, 6) for i, (x, z) in enumerate(((0.3, 0.3), (-0.3, 0.1)))]
    return parts + tassets("Tasset", WD, BARK, rows=2)


def arrendell_pauldron():
    parts = [shell("Cap", BARK, [(0.2, 0.62), (0.44, 0.58), (H + 0.06, 0.44), (H + 0.08, 0.26), (H + 0.05, 0.22)], segments=10)]
    for i in range(3):
        a = math.radians(-50 + 50 * i)
        parts += braid(f"Grow{i}", WD, (H + 0.06, math.sin(a) * 0.3, 0.6), (H + 0.1, math.sin(a) * 0.4, 0.2), n=2, r=0.025, twist=1.5)
    return parts + [dome("Sap", GEM, (H + 0.1, 0, 0.4), 0.035, "out", 0.02, 6), dome("Moss", MOSS, (0.2, 0, 0.62), 0.08, "up", 0.04, 6)]


def arrendell_bracer():
    return [shell("Bark", BARK, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)])] + braid("Grow", WD, (H + 0.02, 0, -0.4), (H + 0.02, 0, 0.28), n=3, r=0.03, twist=2)


def arrendell_glove():
    return glove(BARK, 0.7) + braid("Grow", WD, (0, -(H + 0.02), 0.6), (0, -(H + 0.02), -0.2), n=2, r=0.025, twist=1.5)


def arrendell_greave():
    return [shell("Bark", BARK, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)])] + braid("Grow", WD, (0, -(H + 0.02), -0.4), (0, -(H + 0.02), 0.4), n=3, r=0.035, twist=2) + [dome("Knee", WD, (0, -H - 0.02, 0.46), 0.15, "front", 0.06, 8)]


def arrendell_boot():
    return boot(BARK, DARK) + [dome("Moss", MOSS, (0.2, -0.3, 0.3), 0.06, "up", 0.03, 6)]


# =====================================================================================
# AESIR: the rune-folk of sun-bronze.
# Elden Ring kin: the Beast Champions and the Malenia's winged helm. A spectacle helm with swept
# wings and a rune on the brow, bronze scale over mail, rune slits glowing ice-blue, fur
# mantle cut in slabs, a round rune shield on the back; a blue cape as real cloth.
# =====================================================================================
AE, AER = "Brass#D0B890", "Gold"
FUR = "Cloth#8A7A66"


def aesir_helm():
    parts = [helm_skull("Skull", AE), hband("Rune", AER, 0.08, R + 0.02, 0.1), neck("Neck", "Mail", R + 0.03),
             rib("Ridge", AER, [(0, -(R * 0.95), 0.2), (0, -0.25, 0.7), (0, 0.3, 0.68), (0, R * 0.95, 0.2)], out=(0, 0, 1))]
    feather = [(-0.05, -0.008), (0.05, -0.008), (0.05, 0.008), (-0.05, 0.008)]
    for s in (-1, 1):  # wings laid back from the temples
        for i, (length, lift) in enumerate(((0.42, 0.2), (0.34, 0.12), (0.26, 0.05))):
            x = s * (R + 0.02)
            parts.append(forge.sweep(f"Wing{s}{i}", AER, feather, [(x, 0.06 + i * 0.05, 0.24 - i * 0.04), (x * 1.15, 0.2 + length * 0.4, 0.24 + lift * 0.6), (x * 1.22, 0.2 + length, 0.24 + lift)], [(1, 1), (0.9, 1), (0.1, 1)], side=(0, -0.5, 1)))
        eye = forge.lathe(f"Spectacle{s}", AE + "@Visor", [(0.09, -0.014), (0.14, -0.014), (0.14, 0.014), (0.09, 0.014)], 12)
        parts.append(forge.place(eye, at=(s * 0.18, -(R + 0.035), 0.0), rot=(90, 0, 0), scale=(1, 1, 0.8)))
    parts.append(block("Nasal", AE + "@Visor", (0, -(R + 0.04), 0.1), (0, -(R + 0.05), -0.2), (0.035, 0.015), (0.025, 0.015), side=(1, 0, 0)))
    return parts + [block("RuneBrow", GEM, (0, -(R + 0.035), 0.2), (0, -(R + 0.035), 0.3), (0.02, 0.006), side=(1, 0, 0))]


def aesir_torso():
    parts = [shell("Mail", "Mail", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for r in range(6):
        for i in range(7):
            x = (i + 0.5 + (r % 2) * 0.5) / 7 * 0.9 - 0.45
            if abs(x) > 0.45:
                continue
            parts.append(forge.place(forge.lathe(f"Scale{r}_{i}", AE, [(0, 0.02), (0.06, 0.015), (0.075, 0.0), (0, -0.004)], 10), at=(x, FRONT - 0.004 * r, 0.36 - r * 0.11), rot=(80, 0, 0), scale=(0.85, 1.3, 1)))
    parts += buckle_belt("Belt", "Leather", AER)
    parts += [block(f"Rune{i}", GEM, (x, FRONT - 0.035, -0.31), (x, FRONT - 0.035, -0.25), (0.012, 0.006), side=(1, 0, 0)) for i, x in enumerate((-0.3, -0.1, 0.1, 0.3))]
    for s in (-1, 1):  # a fur mantle on the shoulders, cut in slabs
        for k in range(4):
            x = s * (0.12 + k * 0.1)
            parts.append(block(f"Fur{s}{k}", FUR, (x, 0.0, 0.56), (x * 1.05, FRONT - 0.06, 0.38 - 0.03 * (k % 2)), (0.06, 0.04), (0.05, 0.02), side=(1, 0, 0)))
    parts.append(forge.place(forge.lathe("Shield", "Timber#6A5038", [(0.0, -0.02), (0.36, -0.02), (0.38, 0.0), (0.36, 0.02), (0.0, 0.03)], 16), at=(0, BACK + 0.06, 0.06), rot=(-90, 0, 0)))
    parts.append(forge.place(dome("Boss", AE, (0, 0, 0), 0.1, "up", 0.06, 10), at=(0, BACK + 0.1, 0.06), rot=(-90, 0, 0)))
    return parts + [forge.place(forge.arc("ShieldRim", AE, 0.37, 0, 360, [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)], 20), at=(0, BACK + 0.08, 0.06), rot=(90, 0, 0))]


def aesir_pauldron():
    return pauldron("P", AE, AER, layers=2, reach=0.08) + [block(f"Fur{k}", FUR, (0.1 + k * 0.12, -0.2 + k * 0.1, 0.68), (0.2 + k * 0.14, -0.1 + k * 0.1, 0.46), (0.06, 0.05), (0.04, 0.03), side=(0, 1, 0)) for k in range(3)] + \
        [block("Rune", GEM, (H + 0.1, -0.1, 0.12), (H + 0.1, 0.1, 0.12), (0.012, 0.006), side=(0, 0, 1))]


def aesir_bracer():
    return vambrace(AE) + [band("Rune", AER, -0.1, H + 0.005, 0.06), block("RuneGlow", GEM, (H + 0.02, -0.1, 0.1), (H + 0.02, 0.1, 0.1), (0.012, 0.006), side=(0, 0, 1))]


def aesir_glove():
    return glove("Leather", 0.85) + [band("Ring", AE, 0.6, H + 0.03, 0.06)]


def aesir_greave():
    return [shell("Wrap", FUR, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), lame("Shin", AE, 0.3, -0.4, H + 0.02, H + 0.03)] + \
        [forge.sweep(f"Cross{i}", "Leather", [(-0.02, -0.008), (0.02, -0.008), (0.02, 0.008), (-0.02, 0.008)], [(-0.3, -H - 0.04, -0.4 + i * 0.25), (0.3, -H - 0.04, -0.2 + i * 0.25)], side=(0, -1, 0)) for i in range(3)]


def aesir_boot():
    return boot("Leather", DARK) + [block(f"Fur{i}", FUR, (math.sin(a) * H, -math.cos(a) * H, 0.5), (math.sin(a) * (H + 0.05), -math.cos(a) * (H + 0.05), 0.3), (0.06, 0.04), side=(0, 0, 1)) for i, a in enumerate(math.radians(d) for d in range(0, 360, 45))]


# =====================================================================================
# AURAMVALE GLADIATOR: the Colosseum's champions on the golden roads.
# Elden Ring kin: the Colosseum's own champions and Radahn's war-kit. A crested galea with a
# grille, one great manica arm (left), a gold road-buckle and phalera, leather harness;
# the red loincloth and short cape as real cloth.
# =====================================================================================
GL, GLG = "Steel#D0C8B8", "Gold"


def gladiator_helm():
    parts = [helm_skull("Skull", GL), wall("Back", GL, 48, 312, -0.5, 0.0, R + 0.0, 14), wall("Grille", GL + "@Visor", -48, 48, -0.5, 0.18, R + 0.03, 10),
             forge.lathe("Brim", GL, [(R - 0.02, 0.18), (R + 0.16, 0.16), (R + 0.18, 0.19), (R + 0.14, 0.2), (R - 0.02, 0.24)], 20), hband("BrimEdge", GLG, 0.19, R + 0.17, 0.02)]
    for i in range(6):  # the grille: round eye holes
        for j in range(2):
            a = math.radians(-30 + 12 * i)
            parts.append(dome(f"Hole{i}{j}", BLACK + "@Visor", (math.sin(a) * (R + 0.04), -math.cos(a) * (R + 0.04), 0.02 - j * 0.1), 0.025, "front", 0.01, 6))
    crest = [(-0.03, -0.05), (0.03, -0.05), (0.03, 0.05), (-0.03, 0.05)]
    parts.append(forge.sweep("Crest", GLG, crest, [(0, -0.5, 0.36), (0, -0.2, 0.84), (0, 0.3, 0.84), (0, 0.55, 0.36)], [(0.5, 1), (1, 2.4), (1, 2.4), (0.5, 1)], side=(1, 0, 0)))
    parts.append(forge.sweep("Plume", "Cloth#8A2A22", crest, [(0, -0.45, 0.5), (0, -0.15, 0.94), (0, 0.3, 0.92), (0, 0.6, 0.5)], [(0.6, 0.6), (1.2, 1.4), (1.2, 1.4), (0.6, 0.6)], side=(1, 0, 0)))
    return parts


def gladiator_torso():
    parts = [shell("Belt", "Leather", [(H, -0.5), (H + 0.04, -0.46), (H + 0.04, -0.2), (H, -0.16)]), band("Road", GLG, -0.33, H + 0.05, 0.06)]
    parts += strap_x("Strap", "Leather", FRONT + 0.02, 0.46, -0.16)
    parts += [dome("Phalera", GLG, (0, FRONT - 0.01, 0.16), 0.12, "front", 0.04, 10), dome("PhaleraGem", GEM, (0, FRONT - 0.05, 0.16), 0.05, "front", 0.02, 8)]
    parts += [dome(f"Phalera{s}", GLG, (s * 0.3, FRONT - 0.01, 0.34), 0.06, "front", 0.02, 8) for s in (-1, 1)]
    parts += tassets("Pteruges", "Leather#7A4A30", GLG, z_top=-0.45, rows=2, back=True, step=0.11)
    return parts


def gladiator_pauldron():
    """The right shoulder: a leather strap and a small gold disc."""
    return [band("Strap", "Leather", 0.36, H + 0.01, 0.08), dome("Disc", GLG, (H + 0.02, 0, 0.36), 0.08, "out", 0.02, 8)]


def gladiator_pauldron_left():
    """The left (fighting) arm: a galerus shoulder guard over a manica of lames."""
    parts = [shell("Galerus", GL, [(0.2, 0.7), (0.5, 0.66), (H + 0.14, 0.5), (H + 0.16, 0.28), (H + 0.12, 0.24)], segments=12), band("GalerusEdge", GLG, 0.27, H + 0.16, 0.03)]
    parts.append(block("Guard", GL, (H + 0.12, 0.0, 0.44), (H + 0.16, 0.0, 0.84), (0.014, 0.3), (0.008, 0.26), side=(0, 1, 0)))
    parts.append(block("GuardEdge", GLG, (H + 0.16, 0.0, 0.82), (H + 0.165, 0.0, 0.86), (0.014, 0.27), side=(0, 1, 0)))
    for i in range(4):
        z = 0.24 - i * 0.18
        parts.append(lame(f"Lame{i}", GL, z, z - 0.2, H + 0.06 - i * 0.01, H + 0.07 - i * 0.01))
    return parts


def gladiator_bracer():
    return [lame(f"Lame{i}", GL, 0.3 - i * 0.2, 0.08 - i * 0.2, H + 0.03, H + 0.04) for i in range(4)]


def gladiator_glove():
    return glove("Leather", 0.6) + [band("Wrap", "Cloth#C8B890", 0.3, H + 0.02, 0.2)]


def gladiator_greave():
    return [shell("Ocrea", GL, [(H - 0.05, -0.46), (H - 0.02, -0.3), (H + 0.02, 0.0), (H + 0.005, 0.3), (H - 0.03, 0.44)]), dome("Knee", GLG, (0, -H - 0.02, 0.44), 0.12, "front", 0.04, 8)]


def gladiator_boot():
    return boot("Leather", DARK) + [forge.sweep(f"Strap{i}", "Leather#5A4632", ARCH, [(0, 0.2 - i * 0.2, 0.0), (0, 0.15 - i * 0.2, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0)) for i in range(3)]


# =====================================================================================
SETS = list(GLOW)
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "PauldronL": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{'pauldron_left' if _piece == 'PauldronL' else _piece.lower()}")
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
    if _style in HOODS:  # the Leviathan skull is a hood already
        _family, _trim = HOODS[_style]
        ITEMS[_style + "HoodedHelm"], UNIT_OF[_style + "HoodedHelm"] = hooded(ITEMS[_style + "Helm"], _family, _trim), "Head"
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
_VISORS = {"WallPaladin": (0.12, -80), "Inquisitor": (-0.06, 24), "Vessina": (0.1, -60), "Astorre": (0.1, -75), "Aesir": (0.06, -60),
           "Gladiator": (0.16, -85), "StormWall": (0.12, -80), "Arrendell": (0.04, -70)}
HINGES = {}
for _style, (_pivot, _open) in _VISORS.items():
    for _helm in (h for h in (_style + "Helm", _style + "HoodedHelm") if h in ITEMS):
        HINGES[_helm] = {"piece": "Visor", "pivot": (0, 0, _pivot), "axis": "X", "open": _open}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY = [name for name in ITEMS if name.endswith("PauldronL")]
MIRRORED = [name for name in ITEMS if name.endswith(("Bracer", "Glove", "Greave")) or (name.endswith("Pauldron") and name + "L" not in ITEMS)]
