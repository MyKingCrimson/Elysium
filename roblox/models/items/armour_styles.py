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

import math

import armour_kit as kit
import fitting
import forge
from armour_fantasy import wall
from armour_forged import (BLACK, GEM, R, band, boot, dome, gauntlet, glove, helm_skull, lame, neck, rib, shell, shin, socket, strap_x,
                           sunburst, thorns, vambrace)
from armour_gothic import H

FRONT, BACK = -(H + 0.03), H + 0.03
LEAFISH = [(-0.5, 0.0), (0.0, 0.016), (0.5, 0.0), (0.0, -0.012)]

# metal: (plate family, trim family, leather, cloth colour, motif)
METALS = {
    "Copper": ("Copper", "Brass", "Leather#7A5A40", "#8A4A2E", "disc"),
    "Iron": ("Iron", "Iron#5A5A5E", "Leather#5E4632", "#5A5248", "rivets"),
    "Steel": ("Steel", "Brass", "Leather#4A3A2E", "#2A3A5A", "cross"),
    "ColdIron": ("ColdIron", "Silver", "Leather#4A4A50", "#C8D0D8", "shards"),
    "CrimsonSteel": ("CrimsonSteel#C8484C", "Iron#3A2A2C", "Leather#2A1E1E", "#4A0E14", "thorns"),
    "Mithral": ("Silver#E0F0FF", "Gold", "Leather#4A4A3A", "#5A7A6A", "leaves"),
    "Adamantine": ("Steel#3E5C4A", "Brass#8A7A50", "Leather#2E2A24", "#2E3A30", "horns"),
    "Silver": ("Silver", "Gold", "Leather#2A2A36", "#1E2A44", "crescent"),
    "Gold": ("Gold", "Brass#8A6A30", "Leather#5A2A22", "#E8E0C8", "sun"),
    "Obsidian": ("Obsidian", "Leather#2A2626", "Leather#2A2626", "#1A1A20", "shards"),
    "Platinum": ("Platinum", "Brass", "Leather#3A3430", "#D8D0C0", "filigree"),
}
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
            "Gold": "hat", "Silver": "hat", "Platinum": "hat", "ColdIron": "halfmask", "Mithral": "halfmask"}
HALF_MASK = [(-0.5, R + 0.04, R + 0.02), (-0.2, R + 0.075, R + 0.025), (-0.04, R + 0.05, R + 0.02)]


def brim(name, family, z, reach, droop=0.04, segments=20):
    """A hat brim: a thin ring round the head at height z."""
    return forge.lathe(name, family, [(R - 0.02, z + 0.01), (R + reach, z - droop), (R + reach, z - droop - 0.022), (R - 0.02, z - 0.02)], segments)


def dex_helm(metal):
    """Four duelist's heads, shared out by metal so no two neighbours match: a steel cap over a
    face wrap, an open burgonet with a peak and cheek plates, a brimmed hat with a metal band,
    and a cloth coif over a metal half mask."""
    plate, trim, leather, colour, _ = METALS[metal]
    kind = DEX_HELM[metal]
    if kind == "wrap":
        parts = [helm_skull("Cap", plate, low=0.16), kit.hband("Rim", trim, 0.18, R + 0.012, 0.04),
                 wall("Nape", cloth(colour), 78, 282, -0.5, 0.18, R - 0.01, 12), wall("Wrap", cloth(colour), -78, 78, -0.5, -0.06, R + 0.005, 12),
                 wall("WrapFold", cloth(colour), -84, 84, -0.12, -0.05, R + 0.028, 12)]
        return parts + motif("Badge", metal, (0, -(R + 0.02), 0.34), 0.7)
    if kind == "burgonet":
        parts = [helm_skull("Skull", plate, low=0.1), wall("Back", plate, 66, 294, -0.46, 0.12, R, 14), neck("Collar", leather, R + 0.02),
                 forge.sweep("Peak", plate, kit.chamf(0.2), [(0, -(R - 0.04), 0.25), (0, -(R + 0.2), 0.17)], [(0.4, 0.014), (0.26, 0.01)], side=(1, 0, 0)),
                 kit.hband("Brow", trim, 0.24, R + 0.014, 0.035),
                 rib("Comb", plate, [(0, -(R * 0.9), 0.36), (0, -0.2, 0.77), (0, 0.3, 0.72), (0, R * 0.95, 0.3)], out=(0, 0, 1)),
                 wall("CheekL", plate, 30, 66, -0.44, 0.12, R + 0.012, 5, flare=[0.4, 0.75, 1, 1, 1, 1]),
                 wall("CheekR", plate, 294, 330, -0.44, 0.12, R + 0.012, 5, flare=[1, 1, 1, 1, 0.75, 0.4])]
        return parts
    if kind == "hat":
        felt = "Leather#2E2A2A" if metal != "Gold" else "Leather#4A2A22"
        parts = [helm_skull("Crown", felt, top=0.72, low=0.2), brim("Brim", felt, 0.24, 0.3), kit.hband("Band", plate, 0.3, R + 0.014, 0.07),
                 wall("Coif", cloth(colour), 60, 300, -0.5, 0.22, R - 0.015, 14),
                 forge.sweep("Feather", cloth(colour), LEAFISH, [(R + 0.02, -0.1, 0.3), (R + 0.12, 0.2, 0.52), (R + 0.1, 0.56, 0.5)], [(0.05, 1), (0.09, 1), (0.0, 0.0)], side=(0, 0, 1))]
        return parts + motif("Badge", metal, (0, -(R + 0.03), 0.3), 0.6)
    parts = [helm_skull("Coif", cloth(colour), top=0.74), wall("Drape", cloth(colour), 62, 298, -0.5, 0.0, R + 0.004, 14),
             kit.hband("Circlet", trim, 0.26, R + 0.014, 0.03),
             kit.visor("Mask", plate, 62, HALF_MASK, 1.3)]
    for s in (-1, 1):
        for i in range(3):
            parts.append(kit.visor(f"Breath{s}{i}", BLACK, 62, HALF_MASK, 1.3, 0.006, zs=[-0.36, -0.2], span=(s * (12 + 8 * i) - 1.6, s * (12 + 8 * i) + 1.6), thick=0.02, n=2))
    return parts + motif("Badge", metal, (0, -(R + 0.02), 0.36), 0.6)


def dex_torso(metal):
    """A leather jerkin under a short breastplate that stops at the ribs, one bandolier of
    throwing knives slung across it, a belt with a pouch."""
    plate, trim, leather, colour, _ = METALS[metal]
    dark = "Leather#3A2C22"
    parts = [shell("Jerkin", leather, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Breast", plate, [(H + 0.012, 0.04), (H + 0.03, 0.1), (H + 0.03, 0.3), (0.5, 0.43), (0.36, 0.5)]),
             band("BreastEdge", trim, 0.06, H + 0.022, 0.03),
             rib("Keel", plate, [(0, FRONT - 0.012, 0.08), (0, FRONT - 0.028, 0.42)])]
    a, b = (-0.44, FRONT - 0.03, 0.44), (0.44, FRONT - 0.03, -0.3)
    parts.append(forge.sweep("Bandolier", dark, [(-0.04, -0.012), (0.04, -0.012), (0.04, 0.012), (-0.04, 0.012)], [a, b], side=(0.64, 0, 0.77)))
    parts.append(kit.block("BandolierBack", dark, (-0.44, BACK + 0.012, 0.44), (0.44, BACK + 0.012, -0.3), (0.04, 0.01), side=(0, 1, 0)))
    for i in range(3):  # knives sheathed along the bandolier, grips up
        t = 0.3 + i * 0.2
        x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t
        parts.append(kit.block(f"Sheath{i}", leather, (x, FRONT - 0.05, z + 0.03), (x, FRONT - 0.05, z - 0.13), (0.026, 0.01), (0.012, 0.008), side=(1, 0, 0), c=0.3))
        parts.append(kit.block(f"KnifeGrip{i}", trim, (x, FRONT - 0.05, z + 0.12), (x, FRONT - 0.05, z + 0.03), (0.014, 0.012), side=(1, 0, 0), c=0.4))
    parts += kit.buckle_belt("Belt", dark, trim)
    parts += kit.pouch("Pouch", leather, (-0.3, FRONT - 0.04, -0.3), flap=dark)
    return parts + motif("Badge", metal, (0.24, FRONT - 0.045, 0.32), 0.7) + socket("Gem", trim, (0, FRONT - 0.04, 0.16), 0.03)


def dex_pauldron(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return [lame("Pad", leather, 0.62, 0.16, 0.42, H + 0.03), dome("Cop", plate, (H + 0.05, 0, 0.42), 0.26, "out", 0.08, 12),
            band("Strap", "Leather#3A2C22", 0.0, H + 0.035, 0.05)] + motif("Badge", metal, (H + 0.13, 0, 0.42), 0.5, "out")


def dex_bracer(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return [shell("Wrap", leather, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]),
            kit.block("Splint", plate, (H + 0.01, 0, -0.36), (H + 0.03, 0, 0.24), (0.16, 0.015), (0.12, 0.015), side=(0, 1, 0), c=0.3),
            band("Buckle1", "Leather#3A2C22", -0.2, H + 0.02, 0.04), band("Buckle2", "Leather#3A2C22", 0.1, H + 0.02, 0.04)]


def dex_glove(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return glove(leather, 0.8) + [kit.block("Knuckles", plate, (-0.3, -(H + 0.01), -0.12), (0.3, -(H + 0.01), -0.12), (0.06, 0.016), side=(0, 0, 1), c=0.3)]


def dex_greave(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return [shell("Legging", leather, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]),
            kit.block("Shin", plate, (0, -(H + 0.012), 0.36), (0, -(H + 0.004), -0.42), (0.26, 0.014), (0.17, 0.012), side=(1, 0, 0), c=0.2),
            rib("ShinRidge", plate, [(0, -(H + 0.02), 0.34), (0, -(H + 0.012), -0.4)]),
            dome("Knee", plate, (0, -H - 0.02, 0.42), 0.12, "front", 0.04, 10),
            band("Tie", "Leather#3A2C22", 0.2, H, 0.04), band("Tie2", "Leather#3A2C22", -0.24, H - 0.01, 0.04)]


def dex_boot(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return boot(leather, "Leather#2A2018", point=0.06) + [band("Cuff", leather, 0.42, H + 0.02, 0.08)]


# =====================================================================================
# ARCANE: the spellward. A smooth mask under a circlet with a focus stone, a robe under a metal
# gorget and collar plates, rune channels that glow, a focus over the heart, a tome on the belt,
# layered mantles with a small rune cop, rune cuffs, soft boots.
# =====================================================================================
ARCANE_HELM = {"Steel": "mask", "Obsidian": "mask", "ColdIron": "mask", "Mithral": "diadem", "Silver": "diadem", "Platinum": "diadem",
               "Copper": "hat", "Iron": "hat", "Adamantine": "hat", "Gold": "brow", "CrimsonSteel": "brow"}
SPELL_MASK = [(-0.48, R + 0.04, R + 0.02), (-0.1, R + 0.07, R + 0.025), (0.22, R + 0.04, R + 0.02)]


def arcane_helm(metal):
    """Four spellward's heads by metal: a faceless mask with one upright seam of light, an open
    diadem over a veil, a wide hat with a rune band, and a rune-cut brow plate and jaw guard over a veil."""
    plate, trim, leather, colour, _ = METALS[metal]
    kind = ARCANE_HELM[metal]
    coif = [helm_skull("Coif", cloth(colour), top=0.74), wall("Veil", cloth(colour), 60, 300, -0.5, 0.0, R + 0.004, 14)]
    if kind == "mask":
        parts = coif + [kit.hband("Circlet", trim, 0.25, R + 0.02, 0.04), kit.visor("Mask", plate + "@Visor", 60, SPELL_MASK, 1.4), neck("Gorget", plate, R + 0.04),
                        kit.visor("SeamBed", BLACK + "@Visor", 60, SPELL_MASK, 1.4, 0.005, zs=[-0.4, 0.16], span=(-5.5, 5.5), thick=0.02, n=2),
                        kit.visor("Seam", GEM + "@Visor", 60, SPELL_MASK, 1.4, 0.01, zs=[-0.36, 0.12], span=(-2.6, 2.6), thick=0.02, n=2)]
        return parts + socket("Gem", trim, (0, -(R + 0.04), 0.26), 0.026)
    if kind == "diadem":
        parts = coif + [kit.hband("Diadem", plate, 0.24, R + 0.02, 0.05),
                        kit.block("Peak", plate, (0, -(R + 0.03), 0.22), (0, -(R + 0.015), 0.44), (0.1, 0.012), (0.02, 0.01), side=(1, 0, 0), c=0.3),
                        wall("CheekL", plate, 40, 62, -0.3, 0.22, R + 0.014, 3, flare=[0.5, 0.9, 1, 1]), wall("CheekR", plate, 298, 320, -0.3, 0.22, R + 0.014, 3, flare=[1, 1, 0.9, 0.5]),
                        wall("Chin", cloth(colour), -60, 60, -0.5, -0.24, R + 0.002, 10)]
        return parts + socket("Gem", trim, (0, -(R + 0.045), 0.29), 0.034)
    if kind == "hat":
        felt = cloth(colour)
        parts = [helm_skull("Crown", felt, top=0.8, low=0.2), brim("Brim", felt, 0.23, 0.36, droop=0.06), kit.hband("Band", plate, 0.3, R + 0.014, 0.08),
                 wall("Veil", cloth(colour), 60, 300, -0.5, 0.22, R - 0.015, 14),
                 kit.hband("BandRune", GEM, 0.3, R + 0.02, 0.016)]
        return parts + socket("Gem", trim, (0, -(R + 0.035), 0.3), 0.034)
    brow = [(0.1, R + 0.03, R + 0.02), (0.26, R + 0.05, R + 0.025), (0.42, R + 0.02, R + 0.01)]
    parts = coif + [kit.visor("BrowPlate", plate, 62, brow, 1.3), kit.hband("Brow", trim, 0.1, R + 0.022, 0.03),
                    kit.visor("BrowRune", GEM, 62, brow, 1.3, 0.008, zs=[0.2, 0.235], span=(-34, 34), thick=0.02, n=8),
                    wall("Chin", cloth(colour), -62, 62, -0.5, -0.2, R + 0.002, 10),
                    kit.visor("Jaw", plate, 62, [(-0.5, R + 0.04, R + 0.02), (-0.34, R + 0.05, R + 0.02)], 1.3)]
    return parts + socket("Gem", trim, (0, -(R + 0.058), 0.34), 0.03)


def arcane_torso(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    robe = cloth(colour)
    parts = [shell("Robe", robe, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Collar", plate, [(0.36, 0.5), (0.5, 0.46), (H + 0.04, 0.34), (H + 0.03, 0.26), (H + 0.01, 0.24)])]
    # the focus: a framed stone over the heart, rune channels running out of it
    parts += [dome("FocusFrame", plate, (0, FRONT - 0.01, 0.1), 0.17, "front", 0.04, 8)] + socket("Focus", trim, (0, FRONT - 0.05, 0.1), 0.07)
    for s in (-1, 1):  # a stole: two bands from the collar to the sash, rune marks down each
        parts.append(kit.block(f"Stole{s}", "Cloth#1E1A22" if colour != "#1A1A20" else "Cloth#4A4658", (s * 0.3, FRONT - 0.012, 0.44), (s * 0.3, FRONT - 0.012, -0.34), (0.075, 0.01), side=(1, 0, 0), c=0.1))
        for k, z in enumerate((0.3, 0.12, -0.06, -0.24)):
            parts.append(kit.block(f"StoleRune{s}{k}", GEM, (s * 0.3, FRONT - 0.024, z + 0.04), (s * 0.3, FRONT - 0.024, z - 0.04), (0.008 + 0.022 * (k % 2), 0.004), side=(1, 0, 0), c=0.3))
    parts += kit.buckle_belt("Sash", robe, trim, height=0.12)
    parts.append(kit.block("Tome", leather, (-0.32, FRONT - 0.07, -0.48), (-0.32, FRONT - 0.07, -0.26), (0.11, 0.05), side=(1, 0, 0), c=0.15))
    parts.append(kit.block("TomeClasp", trim, (-0.32, FRONT - 0.125, -0.4), (-0.32, FRONT - 0.125, -0.34), (0.03, 0.01), side=(1, 0, 0)))
    parts += kit.cell("Phial", (0.3, FRONT - 0.07, -0.36), 0.12, 0.035, cage=trim)
    parts += [rune_line("SpineRune", [(0, BACK + 0.012, 0.4), (0, BACK + 0.012, -0.2)])]
    return parts


def arcane_pauldron(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    robe = cloth(colour)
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


# The real cloth each cut's chest piece wears: duelists a short cape, spellwards a robe skirt and a cape.
DRAPES = {}
for _metal, (_plate, _trim, _leather, _colour, _kind) in METALS.items():
    DRAPES[_metal + "Dex"] = [("Cape", _colour)]
    DRAPES[_metal + "Arcane"] = [("CoatSkirt", _colour), ("Cape", _colour)]

PIECES = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
BUILDERS = {"Dex": {"Helm": dex_helm, "Torso": dex_torso, "Pauldron": dex_pauldron, "Bracer": dex_bracer, "Glove": dex_glove, "Greave": dex_greave, "Boot": dex_boot},
            "Arcane": {"Helm": arcane_helm, "Torso": arcane_torso, "Pauldron": arcane_pauldron, "Bracer": arcane_bracer, "Glove": arcane_glove, "Greave": arcane_greave, "Boot": arcane_boot}}
SETS = [metal + cut for metal in METALS for cut in BUILDERS]
ITEMS, UNIT_OF = {}, {}
for _metal in METALS:
    for _cut, _pieces in BUILDERS.items():
        for _piece, _part in PIECES.items():
            _build = (lambda f=_pieces[_piece], m=_metal: f(m))
            if _piece == "Helm":
                _build = kit.squared(_build)
            ITEMS[_metal + _cut + _piece], UNIT_OF[_metal + _cut + _piece] = _build, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
HINGES = {_metal + "ArcaneHelm": {"piece": "Visor", "pivot": (0, 0, 0.22), "axis": "X", "open": -78} for _metal in METALS if ARCANE_HELM[_metal] == "mask"}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
