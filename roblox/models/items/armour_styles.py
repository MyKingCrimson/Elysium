"""Forged armour in every combat style: each smithing metal in Dexterity and Arcane cuts.

Purpose: the metal sets in armour_forged.py are the Strength cut (heavy plate). This adds, for
every metal, a Dexterity cut (light duelist's kit: leather and brigandine with metal where it
counts, an open half helm and a face wrap) and an Arcane cut (a spellward's robe under a metal
gorget and rune cuffs, a mask helm under a circlet, a focus stone over the heart). Each keeps
its metal's colours and the motif of its culture (leaves for Mithral, thorns for Crimson Steel,
the sun for Gold...), so a Steel duelist and a Steel knight read as one smithy.
Set names are <Metal>Dex and <Metal>Arcane. Runes and focus stones are the tinted Gem mesh.
Dependencies: forge.py, armour_forged.py (shapes, metal palettes), armour_kit.py, fitting.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS, DRAPES, METALS.
"""
from __future__ import annotations

import inspect
import math

import armour_forged
import armour_kit as kit
import fitting
import forge
from armour_fantasy import wall
from armour_forged import (ARCH, BLACK, GEM, R, band, boot, dome, glove, lame, rib, shell, socket, sunburst, thorns, vambrace)
from armour_gothic import H

FRONT, BACK = -(H + 0.03), H + 0.03
F = R + 0.03
LEAFISH = [(-0.5, 0.0), (0.0, 0.016), (0.5, 0.0), (0.0, -0.012)]

# metal: (plate family, trim family, leather, cloth colour, motif)
METALS = {
    "Copper": ("Copper", "Brass", "Leather#7A5A40", "#8A4A2E", "disc"),
    "Iron": ("Iron", "Iron#5A5A5E", "Leather#5E4632", "#5A5248", "rivets"),
    "Steel": ("Steel", "Brass", "Leather#4A3A2E", "#2A3A5A", "cross"),
    "ColdIron": ("ColdIron", "Silver", "Leather#5E6E80", "#7888A0", "shards"),  # blue-grey wool
    "CrimsonSteel": ("CrimsonSteel#C8484C", "Iron#3A2A2C", "Leather#4A1A1E", "#4A0E14", "thorns"),  # oxblood
    "Mithral": ("Silver#E0F0FF", "Gold", "Leather#56685C", "#5A7A6A", "leaves"),  # grey-green
    "Adamantine": ("Steel#3E5C4A", "Brass#B8A070", "Leather#34503C", "#3E5A46", "horns"),  # deep green, pale bronze trim
    "Silver": ("Silver", "Gold", "Leather#1E2A44", "#1E2A44", "crescent"),  # navy
    "Gold": ("Gold", "Brass#8A6A30", "Leather#B8A47C", "#E8E0C8", "sun"),  # cream
    "Obsidian": ("Obsidian", "Silver#8A8494", "Leather#5A585E", "#6A6870", "shards"),  # ash grey, violet lining
    "Platinum": ("Platinum", "Brass", "Leather#9C9C98", "#D8D0C0", "filigree"),  # pale grey
}
# Eight bodies, not twenty-two (design thread, Dec 16): four families of metals, each with its own
# Dexterity and Arcane body; the metal's colours, tints and motif then set the eleven apart.
FAMILY = {"Copper": "common", "Iron": "common", "Steel": "common", "ColdIron": "dark", "Obsidian": "dark", "Adamantine": "dark",
          "Silver": "noble", "Gold": "noble", "Platinum": "noble", "CrimsonSteel": "exotic", "Mithral": "exotic"}
GLOW = {"Copper": "#FFB070", "Iron": "#FF8A4A", "Steel": "#8EC8FF", "ColdIron": "#BFE8FF", "CrimsonSteel": "#FF3A4A", "Mithral": "#B8F0D0",
        "Adamantine": "#7AFFB0", "Silver": "#D8E4FF", "Gold": "#FFE6A0", "Obsidian": "#C070FF", "Platinum": "#FFF4D8"}


def cloth(colour: str) -> str:
    return "Cloth" + colour


def motif(prefix, metal, at, size=1.0, facing="front"):
    """The metal's emblem, small, on a flat surface facing front (or out)."""
    plate, trim, _, _, kind = METALS[metal]
    x, y, z = at
    out = facing == "out"
    if kind == "disc":
        return [dome(prefix, plate, at, 0.09 * size, facing, 0.03, 12), dome(prefix + "Boss", trim, (x + 0.02 * out, y - 0.02 * (not out), z), 0.035 * size, facing, 0.02, 8)]
    if kind == "rivets":
        return kit.rivets(prefix, trim, [(x + dx * size, y, z + dz * size) for dx, dz in ((-0.06, 0.06), (0.06, 0.06), (-0.06, -0.06), (0.06, -0.06))], 0.02, facing)
    if kind == "cross":
        return kit.cross(prefix, trim, at, 0.12 * size)
    if kind == "thorns":
        return thorns(prefix, trim, [(x + dx * size, y, z) for dx in (-0.08, 0.0, 0.08)], 0.05 * size, (1, 0, 0) if out else (0, -1, 0))
    if kind == "shards":
        return [forge.sweep(f"{prefix}{i}", GEM if metal == "ColdIron" else plate, kit.chamf(0.5), [(x + dx * size, y, z), (x + dx * size * 1.4, y - (0 if out else 0.03), z + h * size)],
                            [(0.03, 0.02), (0.0, 0.0)], side=(1, 0, 0)) for i, (dx, h) in enumerate(((-0.06, 0.1), (0.0, 0.15), (0.06, 0.1)))]
    if kind == "leaves":
        return [forge.sweep(f"{prefix}{s}", plate, [(-0.5, 0.0), (0.0, 0.016), (0.5, 0.0), (0.0, -0.012)], [(x, y, z), (x + s * 0.1 * size, y, z + 0.03), (x + s * 0.18 * size, y, z + 0.1 * size)],
                            [(0.05, 1), (0.07, 1.2), (0.0, 0.0)], side=(0, 1, 0)) for s in (-1, 1)]
    if kind == "horns":
        return [forge.sweep(f"{prefix}{s}", "Bone#B0A890", kit.chamf(0.4), [(x + s * 0.03, y, z), (x + s * 0.1 * size, y - 0.03, z + 0.05 * size), (x + s * 0.12 * size, y - 0.02, z - 0.03 * size)],
                            [(0.03, 0.03), (0.022, 0.022), (0.005, 0.005)], side=(0, 1, 0)) for s in (-1, 1)]
    if kind == "crescent":
        return [forge.place(forge.arc(prefix, trim, 0.09 * size, -130, 130, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.025), (-0.012, 0.025)], 12), at=at, rot=(0, 90, 90) if out else (90, 0, 0))]
    if kind == "sun":
        return [dome(prefix, trim, at, 0.06 * size, facing, 0.03, 10)] + sunburst(prefix + "Ray", plate, at, 0.06 * size, 0.13 * size, 10, "side" if out else "front")
    # filigree
    return [kit.conduit(f"{prefix}{s}", [(x, y - 0.005, z + 0.06 * size), (x + s * 0.1 * size, y - 0.005, z + 0.04 * size), (x + s * 0.08 * size, y - 0.005, z - 0.04 * size), (x, y - 0.005, z - 0.02 * size)],
                        radius=0.01, family=trim) for s in (-1, 1)]


def rune_line(name, points):
    """A rune channel: a thin glowing groove (Gem) along points on a surface."""
    return forge.sweep(name, GEM, [(-0.008, -0.004), (0.008, -0.004), (0.008, 0.004), (-0.008, 0.004)], points, side=(1, 0, 0) if abs(points[-1][0] - points[0][0]) < 0.05 else (0, 0, 1))


# =====================================================================================
# DEXTERITY: the duelist. A half helm with a face wrap, a leather jerkin under a brigandine half
# breast, one strapped shoulder cop, light vambraces, fingerless gloves, knee cops and splints.
# =====================================================================================
DEX_HELM = {"Copper": "wrap", "CrimsonSteel": "wrap", "Obsidian": "wrap", "Iron": "burgonet", "Steel": "burgonet", "Adamantine": "burgonet",
            "Gold": "coif", "Silver": "coif", "Platinum": "coif", "ColdIron": "halfmask", "Mithral": "halfmask"}
HALF_MASK = [(-0.5, F, F - 0.01), (-0.26, F + 0.05, F), (-0.04, F + 0.015, F - 0.01)]


def brim(name, family, z, reach, droop=0.04, segments=20):
    """A hat brim: a thin ring round the head at height z."""
    return forge.lathe(name, family, [(R - 0.02, z + 0.01), (R + reach, z - droop), (R + reach, z - droop - 0.022), (R - 0.02, z - 0.02)], segments)


def dex_helm(metal):
    """Four duelist's heads, shared out by metal: a steel cap over a face wrap with tails, an open
    burgonet with a straight peak and cheek plates, a metal half mask shaped to the jaw under a
    cloth coif, and an open mail coif under a brow band."""
    plate, trim, leather, colour, _ = METALS[metal]
    kind = DEX_HELM[metal]
    if kind == "wrap":
        parts = [kit.helm_dome("Cap", plate, 0.22, 0.68, low=0.16), kit.hband("Rim", trim, 0.19, R + 0.014, 0.045),
                 wall("Nape", cloth(colour), 78, 282, -0.5, 0.18, R - 0.01, 12), wall("Wrap", cloth(colour), -78, 78, -0.5, -0.06, R + 0.005, 12),
                 wall("WrapFold", cloth(colour), -84, 84, -0.13, -0.05, R + 0.03, 12), wall("WrapFold2", cloth(colour), -84, 84, -0.3, -0.24, R + 0.022, 12),
                 kit.block("Knot", cloth(colour), (0.16, R + 0.03, -0.02), (0.24, R + 0.03, -0.1), (0.05, 0.03), side=(1, 0, 0), c=0.3)]
        for i, (dx, drop) in enumerate(((0.0, 0.36), (0.09, 0.28))):  # the wrap's tails hang behind the right ear
            parts.append(kit.block(f"Tail{i}", cloth(colour), (0.18 + dx, R + 0.035, -0.1), (0.2 + dx * 1.6, R + 0.05, -0.1 - drop), (0.04, 0.012), (0.03, 0.008), side=(1, 0, 0), c=0.2))
        return parts + motif("Badge", metal, (0, -(R + 0.02), 0.36), 0.7)
    if kind == "burgonet":
        parts = [kit.helm_dome("Skull", plate, 0.24, 0.7, low=0.1), wall("Back", plate, 66, 294, -0.5, 0.12, R, 24), wall("Base", trim, 66, 294, -0.5, -0.44, R + 0.014, 14),
                 kit.block("RigidPeak", plate, (0, -(R - 0.06), 0.27), (0, -(R + 0.26), 0.21), (0.5, 0.016), (0.3, 0.012), side=(1, 0, 0), c=0.2),
                 kit.hband("Brow", trim, 0.3, R + 0.016, 0.04),
                 rib("Comb", plate, [(0, -0.5, 0.42), (0, -0.3, 0.63), (0, 0.0, 0.72), (0, 0.3, 0.63), (0, 0.5, 0.42)], out=(0, 0, 1)),
                 wall("CheekL", plate, 30, 66, -0.46, 0.12, R + 0.012, 5, flare=[0.4, 0.75, 1, 1, 1, 1]),
                 wall("CheekR", plate, 294, 330, -0.46, 0.12, R + 0.012, 5, flare=[1, 1, 1, 1, 0.75, 0.4])]
        return parts
    if kind == "coif":
        parts = [kit.helm_dome("SoftCoif", "Mail", 0.2, 0.7, 3.0, low=-0.02, segments=24), wall("Aventail", "Mail", 52, 308, -0.5, 0.0, R + 0.004, 24), wall("Chin", "Mail", -52, 52, -0.5, -0.24, R + 0.004, 10),
                 kit.hband("Band", plate, 0.24, R + 0.02, 0.09), kit.hband("BandEdge", trim, 0.3, R + 0.026, 0.02), kit.hband("BandEdge2", trim, 0.18, R + 0.026, 0.02)]
        return parts + motif("Badge", metal, (0, -(R + 0.04), 0.24), 0.6)
    cuts = [(-0.38, -0.2, s * (12 + 8 * i) - 1.6, s * (12 + 8 * i) + 1.6) for s in (-1, 1) for i in range(3)]
    parts = kit.cloth_cap(cloth(colour), a=62) + [kit.hband("SoftCirclet", trim, 0.2, R + 0.012, 0.035)] + kit.face("Mask", plate, 62, HALF_MASK, 1.3, cuts)
    return parts + motif("Badge", metal, (0, -(R + 0.02), 0.38), 0.6)


DARK_STRAP = "Leather#3A2C22"
DARK_CORD = "Leather#2A2018"


def emblems(metal, z, y):
    """The metal's motif large on the chest (about 40% of its width) and small on the belt's end."""
    return motif("Emblem", metal, (0, y, z), 2.0) + motif("BeltEmblem", metal, (0.3, FRONT - 0.04, -0.38), 0.6)


def bandolier(parts, leather, trim):
    """One bandolier of throwing knives slung from the right shoulder to the left hip."""
    a, b = (-0.44, FRONT - 0.03, 0.44), (0.44, FRONT - 0.03, -0.3)
    parts.append(forge.sweep("Bandolier", DARK_STRAP, [(-0.04, -0.012), (0.04, -0.012), (0.04, 0.012), (-0.04, 0.012)], [a, b], side=(0.64, 0, 0.77)))
    parts.append(kit.block("BandolierBack", DARK_STRAP, (-0.44, BACK + 0.012, 0.44), (0.44, BACK + 0.012, -0.3), (0.04, 0.01), side=(0, 1, 0)))
    for i in range(3):  # knives sheathed along it, grips up
        t = 0.3 + i * 0.2
        x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
        parts.append(kit.block(f"Sheath{i}", leather, (x, FRONT - 0.05, z + 0.03), (x, FRONT - 0.05, z - 0.13), (0.026, 0.01), (0.012, 0.008), side=(1, 0, 0), c=0.3))
        parts.append(kit.block(f"KnifeGrip{i}", trim, (x, FRONT - 0.05, z + 0.12), (x, FRONT - 0.05, z + 0.03), (0.014, 0.012), side=(1, 0, 0), c=0.4))


def hip_plate(parts, plate, trim, side=1):
    """One plate hung from the belt over the leading hip."""
    x = side * (H + 0.035)
    parts.append(kit.block("HipPlate", plate, (x, -0.02, -0.34), (x, -0.02, -0.5), (0.3, 0.014), (0.24, 0.012), side=(0, 1, 0), c=0.2))
    parts.append(kit.block("HipPlateEdge", trim, (x + side * 0.006, -0.02, -0.47), (x + side * 0.006, -0.02, -0.5), (0.25, 0.012), side=(0, 1, 0), c=0.2))


def dex_torso(metal):
    """Common: a leather jerkin under a short breastplate that stops at the ribs, a bandolier of
    throwing knives, a hip plate. Dark: a brigandine coat, riveted plates under leather, a plate
    yoke over the shoulders and a metal placket; its split skirt is the cloth system's."""
    plate, trim, leather, colour, _ = METALS[metal]
    parts = [shell("Jerkin", leather, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    if FAMILY[metal] == "dark":
        parts += [shell("Yoke", plate, [(H + 0.012, 0.2), (H + 0.03, 0.25), (0.5, 0.43), (0.36, 0.5)]),
                  kit.block("YokeEdge", trim, (-0.5, FRONT - 0.022, 0.215), (0.5, FRONT - 0.022, 0.215), (0.016, 0.01), side=(0, 0, 1)),
                  kit.block("Placket", plate, (0, FRONT - 0.02, 0.2), (0, FRONT - 0.02, -0.32), (0.06, 0.014), side=(1, 0, 0), c=0.2)]
        parts += kit.rivets("Brig", trim, [(x, FRONT - 0.012, z) for x in (-0.38, -0.24, 0.24, 0.38) for z in (0.14, 0.0, -0.14, -0.28)], 0.02)
        parts += kit.rivets("BrigBack", trim, [(x, BACK + 0.012, z) for x in (-0.3, -0.1, 0.1, 0.3) for z in (0.14, -0.04, -0.22)], 0.02, "back")
        parts += kit.rivets("PlacketStud", trim, [(0, FRONT - 0.04, z) for z in (0.18, 0.0, -0.18)], 0.026)
        parts += kit.buckle_belt("Belt", DARK_STRAP, trim) + kit.tassets("Tasset", plate, trim, rows=1)
        return parts + emblems(metal, 0.36, FRONT - 0.045) + socket("Gem", trim, (0, FRONT - 0.045, 0.44), 0.026)
    parts += [shell("Breast", plate, [(H + 0.012, 0.04), (H + 0.03, 0.1), (H + 0.03, 0.3), (0.5, 0.43), (0.36, 0.5)]),
              kit.block("BreastEdge", trim, (-0.5, FRONT - 0.026, 0.075), (0.5, FRONT - 0.026, 0.075), (0.016, 0.01), side=(0, 0, 1)),
              rib("Keel", plate, [(0, FRONT - 0.012, 0.08), (0, FRONT - 0.028, 0.42)])]
    bandolier(parts, leather, trim)
    parts += kit.buckle_belt("Belt", DARK_STRAP, trim)
    hip_plate(parts, plate, trim)
    parts += kit.pouch("Pouch", leather, (-0.3, FRONT - 0.04, -0.3), flap=DARK_STRAP)
    return parts + emblems(metal, 0.3, FRONT - 0.045) + socket("Gem", trim, (0, FRONT - 0.045, 0.45), 0.026)


def dex_pauldron(metal):
    """The armoured shoulder: layered plates a third larger than a plain cop, the metal's motif on its cap."""
    plate, trim, leather, _, _ = METALS[metal]
    dark = FAMILY[metal] == "dark"
    parts = kit.pauldron("P", plate, trim, layers=3 if dark else 2, reach=0.17 if dark else 0.14, drop=0.19)
    return parts + motif("Badge", metal, (H + (0.22 if dark else 0.19), 0, 0.46), 0.9, "out")


def dex_pauldron_left(metal):
    """The off arm stays light and clearly narrower: a thin leather cap and a strap."""
    plate, trim, leather, _, _ = METALS[metal]
    return [lame("Cap", leather, 0.6, 0.36, 0.42, H + 0.012), band("Strap", DARK_STRAP, 0.3, H + 0.006, 0.04)]


def dex_bracer(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return vambrace(plate) + [band("Edge", trim, 0.26, H, 0.03), band("Buckle1", DARK_STRAP, -0.2, H + 0.004, 0.04), band("Buckle2", DARK_STRAP, 0.06, H + 0.012, 0.04)]


def dex_glove(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return glove(leather, 0.8) + [kit.block("Knuckles", plate, (-0.3, -(H + 0.01), -0.12), (0.3, -(H + 0.01), -0.12), (0.06, 0.016), side=(0, 0, 1), c=0.3)]


def dex_greave(metal):
    """A full greave, knee to ankle: a front plate with returns round both sides of the shin,
    tied behind with straps, under a small knee cap."""
    plate, trim, leather, _, _ = METALS[metal]
    parts = [shell("Legging", leather, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]),
             kit.block("Shin", plate, (0, -(H + 0.016), 0.38), (0, -(H + 0.008), -0.46), (0.5, 0.016), (0.47, 0.014), side=(1, 0, 0), c=0.08),
             rib("ShinRidge", plate, [(0, -(H + 0.026), 0.36), (0, -(H + 0.018), -0.44)]),
             dome("Knee", plate, (0, -H - 0.026, 0.42), 0.14, "front", 0.045, 10),
             band("Tie", DARK_STRAP, 0.16, H - 0.004, 0.04), band("Tie2", DARK_STRAP, -0.3, H - 0.012, 0.04)]
    for s in (-1, 1):
        parts.append(kit.block(f"ShinSide{s}", plate, (s * (H + 0.016), -0.28, 0.36), (s * (H + 0.008), -0.3, -0.46), (0.26, 0.014), (0.22, 0.012), side=(0, 1, 0), c=0.1))
        parts.append(kit.block(f"ShinSideEdge{s}", trim, (s * (H + 0.02), -0.05, 0.34), (s * (H + 0.012), -0.1, -0.44), (0.016, 0.012), side=(0, 1, 0), c=0.2))
    return parts


def dex_boot(metal):
    plate, trim, leather, _, _ = METALS[metal]
    stations = [(-0.5, 0.97, 0.82), (-0.85, 0.83, 0.58), (-0.97, 0.53, 0.33), (-1.02, 0, 0)]
    toe = forge.sweep("ToeCap", plate, ARCH, [(0, y, -0.5 * (1 - sz)) for y, _, sz in stations], [(sx, sz) for _, sx, sz in stations], side=(1, 0, 0))
    return boot(leather, "Leather#2A2018", point=0.0) + [toe, band("Cuff", leather, 0.42, H + 0.02, 0.08)]


# =====================================================================================
# ARCANE: the spellward. A smooth mask under a circlet with a focus stone, a robe under a metal
# gorget and collar plates, rune channels that glow, a focus over the heart, a tome on the belt,
# layered mantles with a small rune cop, rune cuffs, soft boots.
# =====================================================================================
ARCANE_HELM = {"Obsidian": "mask", "ColdIron": "circlet", "Mithral": "circlet", "Silver": "circlet", "Platinum": "circlet",
               "Copper": "hat", "Iron": "hat", "Steel": "hat", "Adamantine": "hat", "Gold": "veil", "CrimsonSteel": "veil"}  # the one closed mask is Obsidian's
SPELL_MASK = [(-0.5, F, F - 0.01), (-0.1, F + 0.04, F), (0.24, F, F - 0.01)]


def arcane_helm(metal):
    """Four spellward's heads by metal: a faceless mask with one deep seam of light, a low
    rune-banded hat with a folded crown, an open circlet over a cloth cap, and a veiled circlet."""
    plate, trim, leather, colour, _ = METALS[metal]
    kind = ARCANE_HELM[metal]
    cap = kit.cloth_cap(cloth(colour))
    if kind == "mask":
        parts = cap + [kit.hband("Circlet", trim, 0.24, R + 0.036, 0.045)]
        parts += kit.face("Mask", plate + "@Visor", 62, SPELL_MASK, 1.4, [(-0.42, 0.17, -5, 5)], back=GEM)
        return parts + socket("Gem", trim, (0, -(R + 0.05), 0.26), 0.026)
    if kind == "hat":
        felt = cloth(colour)
        parts = [kit.helm_dome("SoftCrown", felt, 0.3, 0.8, 2.4, low=0.18, segments=24, lean=0.08, radius=R - 0.005),  # a soft crown bent back
                 brim("SoftBrim", felt, 0.22, 0.34, droop=0.07), kit.hband("SoftBand", plate, 0.29, R + 0.008, 0.08),
                 forge.arc("SoftFall", felt, R - 0.015, 100, 260, [(-0.5, -0.03), (0.2, -0.03), (0.2, 0.0), (-0.5, 0.0)], 10), kit.hband("SoftBandEdge", trim, 0.335, R + 0.012, 0.014)]
        for ang in range(30, 360, 30):  # rune marks round the band
            t = math.radians(ang)
            x, y = math.sin(t) * (R + 0.02), -math.cos(t) * (R + 0.02)
            parts.append(kit.block(f"SoftRune{ang}", GEM, (x, y, 0.265), (x, y, 0.315), (0.012 + 0.012 * (ang // 30 % 2), 0.006), side=(math.cos(t), math.sin(t), 0), c=0.3))
        return parts + socket("Gem", trim, (0, -(R + 0.035), 0.29), 0.034)
    parts = cap + [kit.hband("SoftCirclet", plate, 0.22, R + 0.04, 0.07), kit.hband("SoftCircletEdge", trim, 0.265, R + 0.045, 0.018), kit.hband("SoftCircletEdge2", trim, 0.175, R + 0.045, 0.018)]
    if kind == "veil":  # the lower face behind a cloth veil hung from a fine chain
        parts += [wall("SoftFaceVeil", cloth(colour), -64, 64, -0.5, 0.0, R + 0.03, 12)]
    return parts + socket("Gem", trim, (0, -(R + 0.065), 0.22), 0.05)


def pectoral(metal, z=0.2):
    """The spellward's focus: a small sunk core of light in a framed plate, the plate shaped by the
    metal's motif (crescent, sun, lozenge, shard, cross...)."""
    plate, trim, _, _, kind = METALS[metal]
    y = FRONT - 0.014
    core = [dome("FocusBed", BLACK, (0, y - 0.03, z), 0.05, "front", 0.004, 10), dome("Focus", GEM, (0, y - 0.034, z), 0.036, "front", 0.012, 10)]
    if kind == "crescent":
        return [kit.crescent("PectoralMoon", trim, (0, y - 0.02, z + 0.06), radius=0.14, width=0.06, depth=0.03, span=120), dome("Pectoral", plate, (0, y, z), 0.09, "front", 0.03, 12)] + core
    if kind == "sun":
        return [dome("Pectoral", plate, (0, y, z), 0.1, "front", 0.03, 12)] + sunburst("PectoralRay", trim, (0, y, z), 0.09, 0.17, 12, "front") + core
    if kind in ("filigree", "shards"):  # a lozenge, or a longer shard of glass or rime
        tall = 0.16 if kind == "filigree" else 0.22
        pts = [(0.0, tall), (0.11, 0.0), (0.0, -tall), (-0.11, 0.0)]
        plate_obj = forge.sweep("Pectoral", plate, pts, [(0, y, z), (0, y - 0.03, z)], [(1, 1), (0.8, 0.8)], side=(1, 0, 0))
        return [plate_obj, forge.sweep("PectoralFrame", trim, pts, [(0, y + 0.004, z), (0, y - 0.012, z)], [(1.18, 1.14), (1.18, 1.14)], side=(1, 0, 0))] + core
    shield = [kit.block("Pectoral", plate, (0, y - 0.01, z + 0.14), (0, y - 0.01, z - 0.14), (0.15, 0.016), (0.09, 0.016), side=(1, 0, 0), c=0.25),
              kit.block("PectoralFrame", trim, (0, y, z + 0.155), (0, y, z - 0.155), (0.17, 0.01), (0.105, 0.01), side=(1, 0, 0), c=0.25)]
    return shield + core


def arcane_torso(metal):
    """Common: a robe under a metal collar, a stole whose two bands each carry one sunk slit of
    light, the pectoral focus, a tome and a phial on the sash. Dark: a long coat worn open over a
    dark tunic, plate lapel edges, talismans hanging from the sash; its skirt is the cloth system's."""
    plate, trim, leather, colour, _ = METALS[metal]
    robe = cloth(colour)
    dark = "Cloth#3A2A4E" if metal == "Obsidian" else "Cloth#1E1A22"  # Obsidian's lining is violet
    parts = [shell("Robe", robe, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Collar", plate, [(0.36, 0.5), (0.5, 0.46), (H + 0.04, 0.34), (H + 0.03, 0.26), (H + 0.01, 0.24)])]
    if FAMILY[metal] == "dark":
        parts.append(kit.block("Tunic", dark, (0, FRONT - 0.008, 0.44), (0, FRONT - 0.008, -0.5), (0.13, 0.008), (0.2, 0.008), side=(1, 0, 0), c=0.05))
        for s in (-1, 1):  # the coat's front edges, bound in metal
            parts.append(kit.block(f"CoatEdge{s}", trim, (s * 0.14, FRONT - 0.016, 0.42), (s * 0.21, FRONT - 0.016, -0.5), (0.022, 0.012), side=(1, 0, 0), c=0.2))
        parts += kit.buckle_belt("Sash", dark, trim, height=0.1)
        for i, (x, drop) in enumerate(((-0.34, 0.1), (-0.24, 0.05), (0.3, 0.08))):  # talismans on cords
            parts.append(kit.conduit(f"Cord{i}", [(x, FRONT - 0.03, -0.36), (x, FRONT - 0.035, -0.4 - drop * 0.4)], radius=0.008, family=DARK_CORD))
            parts.append(kit.block(f"Talisman{i}", plate, (x, FRONT - 0.035, -0.39 - drop * 0.4), (x, FRONT - 0.035, -0.47 - drop * 0.3), (0.034, 0.008), (0.022, 0.008), side=(1, 0, 0), c=0.3))
        parts += [shell("Mantle", robe, [(H + 0.02, 0.16), (H + 0.055, 0.2), (H + 0.055, 0.36), (0.5, 0.45), (0.36, 0.5)]), band("MantleEdge", trim, 0.18, H + 0.045, 0.024)]
        parts += pectoral(metal, 0.3)
        return parts + [rune_line("SpineRune", [(0, BACK + 0.012, 0.4), (0, BACK + 0.012, -0.2)])]
    for s in (-1, 1):  # a stole: two bands from the collar to the sash, one sunk slit of light down each
        parts.append(kit.block(f"Stole{s}", dark, (s * 0.3, FRONT - 0.012, 0.44), (s * 0.3, FRONT - 0.012, -0.34), (0.075, 0.01), side=(1, 0, 0), c=0.1))
        parts.append(kit.block(f"StoleSlitBed{s}", BLACK, (s * 0.3, FRONT - 0.02, 0.3), (s * 0.3, FRONT - 0.02, -0.22), (0.022, 0.004), side=(1, 0, 0), c=0.3))
        parts.append(kit.block(f"StoleSlit{s}", GEM, (s * 0.3, FRONT - 0.023, 0.28), (s * 0.3, FRONT - 0.023, -0.2), (0.008, 0.003), side=(1, 0, 0), c=0.3))
    parts += kit.buckle_belt("Sash", robe, trim, height=0.12)
    parts.append(kit.block("Tome", leather, (-0.32, FRONT - 0.07, -0.48), (-0.32, FRONT - 0.07, -0.26), (0.11, 0.05), side=(1, 0, 0), c=0.15))
    parts.append(kit.block("TomeClasp", trim, (-0.32, FRONT - 0.125, -0.4), (-0.32, FRONT - 0.125, -0.34), (0.03, 0.01), side=(1, 0, 0)))
    parts += kit.cell("Phial", (0.3, FRONT - 0.07, -0.36), 0.12, 0.035, cage=trim)
    parts += pectoral(metal, 0.2)
    return parts + [rune_line("SpineRune", [(0, BACK + 0.012, 0.4), (0, BACK + 0.012, -0.2)])]


def arcane_pauldron(metal):
    """Common: two cloth mantles under a small rune cop. Dark: a deep shoulder mantle in three
    layers, clasped with the metal's motif."""
    plate, trim, leather, colour, _ = METALS[metal]
    robe = cloth(colour)
    if FAMILY[metal] == "dark":  # the torso's mantle carries on over the shoulders as one draped piece
        return [lame("Mantle", robe, 0.66, 0.2, 0.44, H + 0.06), band("MantleEdge", trim, 0.21, H + 0.05, 0.024)]
    parts = [lame("Mantle", robe, 0.64, 0.1, 0.44, H + 0.05), lame("Mantle2", robe, 0.4, -0.06, H + 0.05, H + 0.07),
             shell("Cop", plate, [(0.2, 0.66), (0.44, 0.62), (H + 0.06, 0.5), (H + 0.08, 0.36), (H + 0.05, 0.34)]), band("CopEdge", trim, 0.36, H + 0.08, 0.025)]
    parts.append(rune_line("Rune", [(H + 0.085, -0.2, 0.44), (H + 0.085, 0.2, 0.44)]))
    return parts


def arcane_bracer(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    return [shell("Sleeve", cloth(colour), [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]),
            shell("Cuff", plate, [(H, -0.42), (H + 0.03, -0.36), (H + 0.03, -0.06), (H, 0.0)]), band("CuffEdge", trim, -0.04, H + 0.03, 0.025),
            rune_line("Rune", [(H + 0.035, 0, -0.34), (H + 0.035, 0, -0.1)])]


def arcane_glove(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return glove(leather, 0.85) + [band("Ring1", trim, -0.3, H + 0.005, 0.03), band("Ring2", plate, 0.6, H + 0.035, 0.05)]


def arcane_greave(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    return [shell("Trouser", cloth(colour), [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), dome("Knee", plate, (0, -H - 0.02, 0.46), 0.13, "front", 0.04, 10),
            band("Wrap", leather, -0.3, H - 0.01, 0.06)]


def arcane_boot(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return boot(leather, "Leather#2A2018", point=0.12) + [band("Ankle", trim, 0.2, H + 0.015, 0.035)]


# Metals rebuilt to their own smithing technique (armour_forged.py, design thread Dec 16): their
# Dexterity and Arcane cuts are the Strength set's own parts at a lighter coverage, built by the
# metal's builders with cut="Dex" / "Arc" ("DexOff" = the plain off shoulder). The rest still use
# the shared bodies above until their turn comes.
OWN_CUT = {"Dex": "Dex", "Arcane": "Arc"}


def own_builder(metal, cut, piece):
    """The metal's own builder for a piece of a cut, or None while it still shares a body."""
    name = f"{metal.lower()}_{'pauldron' if piece == 'PauldronL' else piece.lower()}"
    builder = getattr(armour_forged, name, None)
    if builder is None or "cut" not in inspect.signature(builder).parameters:
        return None
    arg = "DexOff" if piece == "PauldronL" else OWN_CUT[cut]
    if cut == "Arcane":  # the metal's Dexterity core under an over-robe, with its metal's mystic kit (armour_forged ARCANA)
        core = "Dex" if piece in armour_forged.ARCANE_CORE else arg
        return lambda: builder(cut=core) + armour_forged.arcana(metal, piece)
    return lambda: builder(cut=arg)


OWN = [metal for metal in METALS if own_builder(metal, "Dex", "Torso")]
# The cloth and the suggested drawn underarmour belong to the metal, not to the cut:
# cut: (drapes, "shirt#tint+trousers#tint").
OWN_WEAR = {
    "Copper": {"": "QuiltedShirt#B08A60+PaddedHose#8A5A3A", "Dex": ([("Cape", "#8A4A2E")], "LeatherJack#A0603C+LeatherBreeches#7A4A32"), "Arcane": ([("CoatSkirt", "#8A4A2E")], "WoolTunic#8A4A2E+ClothTrousers#6A4030")},
    "Iron": {"": "SplintedGambeson#6A6258+SplintedLeggings#5A5248", "Dex": ([], "Brigandine#6A5038+LeatherBreeches#4A3A2E"), "Arcane": ([("Tabard", "#5A5248"), ("BackTabard", "#5A5248")], "PilgrimWrap#5A5248+ClothTrousers#4A443C")},
    "Steel": {"": "MailHauberk#ffffff+MailChausses#ffffff", "Dex": ([("Cape", "#2A3A5A")], "ArmingDoublet#3A4A6E+PaddedHose#2A3450"), "Arcane": ([("CoatSkirt", "#2A3A5A")], "Wardweave#2A3A5A+ClothTrousers#28324A")},
    "ColdIron": {"": "FurTunic#C8D0D8+PaddedHose#3E4854", "Dex": ([("Cape", "#D8DCE0")], "LeatherJack#5E6E80+LeatherBreeches#4A5868"), "Arcane": ([("CoatSkirt", "#7888A0"), ("Tabard", "#D8DCE0")], "NebbiarnoHabit#7888A0+ClothTrousers#5A6678")},
    "CrimsonSteel": {"": "ArmingDoublet#4A0E14+PaddedHose#2A0A0E", "Dex": ([("Cape", "#3A0E12")], "LeatherJack#5A2026+LeatherBreeches#3A1418"), "Arcane": ([("CoatSkirt", "#4A0E14"), ("Cape", "#3A0E12")], "Wardweave#4A0E14+ClothTrousers#2A0A0E")},
    "Mithral": {"": "MailHauberk#F0F8FF+MailChausses#F0F8FF", "Dex": ([("Cape", "#C8D8D0")], "ArmingDoublet#C8D8D0+PaddedHose#A8C0B0"), "Arcane": ([("CoatSkirt", "#A8C0B0"), ("Cape", "#E4E0D8")], "Tidecloth#A8C0B0+ClothTrousers#8AA296")},
    "Adamantine": {"": "ArmingDoublet#2E3A34+PaddedHose#26302C", "Dex": ([], "LeatherJack#3A4640+LeatherBreeches#2E3834"), "Arcane": ([("CoatSkirt", "#3E5A46")], "PilgrimWrap#34423A+ClothTrousers#2A342E")},
    "Silver": {"": "MailShirt#D8DCE0+PaddedHose#1A1A1E", "Dex": ([("Cape", "#C8CCD0")], "ArmingDoublet#2A2A2E+LeatherBreeches#1A1A1E"), "Arcane": ([("CoatSkirt", "#1A1A1E"), ("Cape", "#C8CCD0")], "Wardweave#1A1A1E+ClothTrousers#141416")},
    "Gold": {"": "ArmingDoublet#F0E8D0+PaddedHose#D8CCA8", "Dex": ([("Cape", "#E8E0C8")], "LeatherJack#B8A47C+LeatherBreeches#9A8660"), "Arcane": ([("CoatSkirt", "#E8E0C8"), ("Cape", "#A07820")], "Brocade#E8E0C8+ClothTrousers#C8BC98")},
    "Platinum": {"": "Brocade#5A2A4A+PaddedHose#4A2440", "Dex": ([("Cape", "#5A2A4A")], "ArmingDoublet#5A2A4A+LeatherBreeches#4A2440"), "Arcane": ([("CoatSkirt", "#5A2A4A"), ("Cape", "#D8D0C0")], "Brocade#5A2A4A+ClothTrousers#4A2440")},
    "Obsidian": {"": "LeatherJack#2A2630+LeatherBreeches#2A2630", "Dex": ([], "FighterWraps#3A363E+LeatherBreeches#2A2630"), "Arcane": ([("Tabard", "#34303C"), ("BackTabard", "#4A2A6A")], "Shroud#34303C+ClothTrousers#4A2A6A")},
}

# The real cloth each cut's chest piece wears. Duelists: a short cape (the old dark family: the
# brigandine coat's front and back skirts). Spellwards: a robe skirt and a cape.
DRAPES = {}
for _metal, (_plate, _trim, _leather, _colour, _kind) in METALS.items():
    _hide = "#" + _leather.partition("#")[2]
    DRAPES[_metal + "Dex"] = [("Tabard", _hide), ("BackTabard", _hide)] if FAMILY[_metal] == "dark" and _metal not in OWN else [("Cape", _colour)]
    DRAPES[_metal + "Arcane"] = [("CoatSkirt", _colour), ("Cape", _colour)]
for _metal, _wear in OWN_WEAR.items():
    DRAPES[_metal + "Dex"], DRAPES[_metal + "Arcane"] = _wear["Dex"][0], _wear["Arcane"][0]

PIECES = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "PauldronL": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
BUILDERS = {"Dex": {"Helm": dex_helm, "Torso": dex_torso, "Pauldron": dex_pauldron, "PauldronL": dex_pauldron_left, "Bracer": dex_bracer, "Glove": dex_glove,
                    "Greave": dex_greave, "Boot": dex_boot},
            "Arcane": {"Helm": arcane_helm, "Torso": arcane_torso, "Pauldron": arcane_pauldron, "Bracer": arcane_bracer, "Glove": arcane_glove, "Greave": arcane_greave, "Boot": arcane_boot}}
SETS = [metal + cut for metal in METALS for cut in BUILDERS]
ITEMS, UNIT_OF = {}, {}
for _metal in METALS:
    for _cut, _pieces in BUILDERS.items():
        for _piece, _builder in _pieces.items():
            _own = own_builder(_metal, _cut, _piece)
            _build = _own or (lambda f=_builder, m=_metal: f(m))
            if _piece == "Helm":
                _spec = armour_forged.SHELLS.get(_metal, {}) if _own else {}
                _build = kit.squared(_build, _spec.get("square", 3.0), _spec.get("taper", 1.0), _spec.get("width", 1.0))
            ITEMS[_metal + _cut + _piece], UNIT_OF[_metal + _cut + _piece] = _build, PIECES[_piece]
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
HINGES = {_metal + "ArcaneHelm": {"piece": "Visor", "pivot": (0, 0, 0.22), "axis": "X", "open": -78} for _metal in METALS if ARCANE_HELM[_metal] == "mask" and _metal not in OWN}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY = [name for name in ITEMS if name.endswith("PauldronL")]
MIRRORED = [name for name in ITEMS if name.endswith(("Bracer", "Glove", "Greave")) or (name.endswith("Pauldron") and name + "L" not in ITEMS)]
