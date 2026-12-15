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
def dex_helm(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    parts = [helm_skull("Cap", plate, top=0.66, low=0.14), kit.hband("Rim", trim, 0.16, R + 0.012, 0.035),
             wall("Nape", leather, 70, 290, -0.5, 0.16, R - 0.01, 12),
             wall("Wrap", cloth(colour), -78, 78, -0.5, -0.12, R + 0.005, 12, flare=[1.0, 1.01, 1.02, 1.03, 1.04, 1.05, 1.05, 1.05, 1.04, 1.03, 1.02, 1.01, 1.0]),
             wall("WrapFold", cloth(colour), -60, 60, -0.16, -0.1, R + 0.03, 10),
             kit.block("Nasal", plate, (0, -(R + 0.02), 0.18), (0, -(R + 0.03), -0.06), (0.035, 0.012), (0.024, 0.012), side=(1, 0, 0), c=0.3)]
    for s in (-1, 1):  # cheek plates on straps
        parts.append(wall(f"Cheek{s}", plate, (40 if s > 0 else 284), (76 if s > 0 else 320), -0.2, 0.16, R + 0.02, 4))
    return parts + motif("Badge", metal, (0, -(R + 0.02), 0.32), 0.7)


def dex_torso(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    parts = [shell("Jerkin", leather, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    # a brigandine half breast over the left side (the leading side in a duelist's stance), riveted
    parts.append(kit.block("Brigandine", plate, (0.14, FRONT - 0.005, 0.44), (0.14, FRONT - 0.03, -0.18), (0.3, 0.02), (0.26, 0.02), side=(1, 0, 0), c=0.2))
    parts += kit.rivets("Rivet", trim, [(x, FRONT - 0.035, z) for x in (-0.08, 0.14, 0.36) for z in (0.36, 0.16, -0.06)], 0.016)
    parts += strap_x("Strap", "Leather#3A2C22", FRONT - 0.03, 0.46, -0.32, 0.06)
    parts += kit.buckle_belt("Belt", "Leather#3A2C22", trim)
    for i in range(4):  # throwing knives along the belt
        x = -0.36 + i * 0.08
        parts.append(kit.block(f"Knife{i}", plate, (x, FRONT - 0.03, -0.34), (x, FRONT - 0.03, -0.54), (0.018, 0.006), (0.004, 0.004), side=(1, 0, 0), c=0.4))
        parts.append(kit.block(f"KnifeGrip{i}", "Leather#3A2C22", (x, FRONT - 0.03, -0.24), (x, FRONT - 0.03, -0.34), (0.014, 0.014), side=(1, 0, 0), c=0.4))
    parts += kit.pouch("Pouch", leather, (0.34, FRONT - 0.04, -0.3), flap="Leather#3A2C22")
    parts += [kit.block("Bandolier", "Leather#3A2C22", (-0.38, BACK + 0.01, 0.44), (0.36, BACK + 0.01, -0.3), (0.04, 0.01), side=(0, 1, 0))]
    return parts + motif("Badge", metal, (0.14, FRONT - 0.05, 0.3), 0.8) + socket("Gem", trim, (0.14, FRONT - 0.04, 0.06), 0.03)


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
    return [shell("Legging", leather, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), dome("Knee", plate, (0, -H - 0.02, 0.46), 0.15, "front", 0.05, 10),
            kit.block("Splint", plate, (0, -(H + 0.005), -0.4), (0, -(H + 0.02), 0.3), (0.12, 0.012), (0.1, 0.012), side=(1, 0, 0), c=0.3),
            band("Tie", "Leather#3A2C22", -0.1, H, 0.04)]


def dex_boot(metal):
    plate, trim, leather, _, _ = METALS[metal]
    return boot(leather, "Leather#2A2018", point=0.06) + [band("Cuff", leather, 0.42, H + 0.02, 0.08)]


# =====================================================================================
# ARCANE: the spellward. A smooth mask under a circlet with a focus stone, a robe under a metal
# gorget and collar plates, rune channels that glow, a focus over the heart, a tome on the belt,
# layered mantles with a small rune cop, rune cuffs, soft boots.
# =====================================================================================
def arcane_helm(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    parts = [helm_skull("Coif", cloth(colour), top=0.64), kit.hband("Circlet", trim, 0.26, R + 0.02, 0.04),
             wall("Mask", plate + "@Visor", -50, 50, -0.46, 0.22, R + 0.03, 10, flare=[0.98, 1.0, 1.02, 1.03, 1.04, 1.04, 1.04, 1.03, 1.02, 1.0, 0.98]),
             neck("Gorget", plate, R + 0.04)]
    for s in (-1, 1):  # sunk eyes with a faint rune light deep in them
        parts += [kit.block(f"Eye{s}", BLACK + "@Visor", (s * 0.06, -(R + 0.07), 0.06), (s * 0.24, -(R + 0.06), 0.08), (0.02, 0.01), side=(0, 0, 1), c=0.4),
                  kit.block(f"EyeLight{s}", GEM + "@Visor", (s * 0.1, -(R + 0.055), 0.07), (s * 0.2, -(R + 0.05), 0.075), (0.006, 0.004), side=(0, 0, 1), c=0.4)]
    parts.append(rune_line("Rune", [(0, -(R + 0.07), -0.02), (0, -(R + 0.075), -0.3)]))
    return parts + motif("Crest", metal, (0, -(R + 0.035), 0.36), 0.7) + socket("Gem", trim, (0, -(R + 0.04), 0.26), 0.026)


def arcane_torso(metal):
    plate, trim, leather, colour, _ = METALS[metal]
    robe = cloth(colour)
    parts = [shell("Robe", robe, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Collar", plate, [(0.36, 0.5), (0.5, 0.46), (H + 0.04, 0.34), (H + 0.03, 0.26), (H + 0.01, 0.24)])]
    # the focus: a framed stone over the heart, rune channels running out of it
    parts += [dome("FocusFrame", plate, (0, FRONT - 0.01, 0.1), 0.17, "front", 0.04, 8)] + socket("Focus", trim, (0, FRONT - 0.05, 0.1), 0.07)
    for s in (-1, 1):
        parts.append(rune_line(f"Rune{s}", [(s * 0.16, FRONT - 0.012, 0.1), (s * 0.3, FRONT - 0.012, 0.2), (s * 0.3, FRONT - 0.012, 0.32)]))
        parts.append(kit.block(f"Lapel{s}", robe, (s * 0.12, FRONT - 0.012, 0.3), (s * 0.24, FRONT - 0.012, -0.36), (0.06, 0.01), (0.1, 0.01), side=(1, 0, 0), c=0.15))
    parts += kit.buckle_belt("Sash", robe, trim, height=0.12)
    parts.append(kit.block("Tome", leather, (-0.32, FRONT - 0.07, -0.48), (-0.32, FRONT - 0.07, -0.26), (0.11, 0.05), side=(1, 0, 0), c=0.15))
    parts.append(kit.block("TomeClasp", trim, (-0.32, FRONT - 0.125, -0.4), (-0.32, FRONT - 0.125, -0.34), (0.03, 0.01), side=(1, 0, 0)))
    parts += kit.cell("Phial", (0.3, FRONT - 0.07, -0.36), 0.12, 0.035, cage=trim)
    parts += motif("Badge", metal, (0, FRONT - 0.04, 0.34), 0.8)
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
HINGES = {_metal + "ArcaneHelm": {"piece": "Visor", "pivot": (0, 0, 0.22), "axis": "X", "open": -78} for _metal in METALS}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
