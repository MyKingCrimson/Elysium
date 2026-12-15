"""Lore armour: sets worn by the orders, cities and peoples of the sourcebook.

Purpose: armour that tells you where its wearer stands. Wall paladins with
gold-light reservoirs, Inquisitors, Viatic road priests, Siren's End leviathan
bone, StormWall's copper-rodded guard, Astorre's dwarven plate, Kairos's
fell-legion, Vessina's veiled courtiers, Arrendell's trained wood, the Aesir and
Auramvale's gladiators. Each piece straps over the drawn underarmour; "Gem"
faces are the tinted mesh (reservoir light, fell-fire, stained glass).
Dependencies: forge.py, armour_forged.py, armour_fantasy.py, fitting.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS, GLOW.
"""
from __future__ import annotations

import math

import fitting
import forge
from armour_fantasy import ARCH, tatters, tufts, wall
from armour_forged import (BLACK, DARK, GEM, LEATHER, LINEN, R, STRAPS, WINE, band, boot, dome, gauntlet, glove, helm_skull, lame, neck, rib,
                           shell, shin, spike, strap_x, vambrace)
from armour_gothic import H

# The colour the game gives each set's tinted ("Gem") faces.
GLOW = {"WallPaladin": "#FFE6A0", "Inquisitor": "#C8223A", "Viatic": "#E8C070", "Leviathan": "#7FD0D8", "StormWall": "#BFE8FF",
        "Astorre": "#FF9A3C", "FellLegion": "#5CFF8A", "Vessina": "#B01830", "Arrendell": "#9AD86A", "Aesir": "#8EC8FF", "Gladiator": "#E3B23C"}


def vial(name, at, height=0.16, radius=0.05, facing="front"):
    """A small glass reservoir in a brass cage: the light is the tinted mesh."""
    glass = forge.lathe(name, GEM, [(0, -height / 2), (radius, -height / 2 + 0.02), (radius, height / 2 - 0.02), (0, height / 2)], 8)
    cage = forge.lathe(name + "Cage", "Brass", [(radius + 0.012, -height / 2 - 0.01), (radius + 0.02, -height / 2), (radius + 0.02, -height / 2 + 0.02), (radius + 0.012, -height / 2 + 0.03)], 8)
    cap = forge.lathe(name + "Cap", "Brass", [(radius + 0.012, height / 2 - 0.03), (radius + 0.02, height / 2 - 0.02), (radius + 0.02, height / 2), (0, height / 2 + 0.02)], 8)
    rot = {"front": (0, 0, 0), "out": (0, 0, 0)}[facing]
    return [forge.place(o, at=at, rot=rot) for o in (glass, cage, cap)]


# ---------- Wall paladin (Lumengard): knights cased in moving gold light ----------
WP, WG = "Steel#E8E0D0", "Gold"


def wallpaladin_helm():
    parts = [helm_skull("Skull", WP), wall("Face", WP + "@Visor", -58, 58, -0.5, 0.16, R + 0.025, 10, flare=[0.96, 1, 1.04, 1.08, 1.1, 1.1, 1.1, 1.08, 1.04, 1, 0.96]),
             wall("Slit", BLACK + "@Visor", -38, 38, 0.0, 0.04, R + 0.065, 8), wall("Back", WP, 58, 302, -0.5, -0.02, R, 14), neck("Gorget", WP, R + 0.04),
             rib("Comb", WG, [(0, -(R * 0.9), 0.4), (0, -0.2, 0.76), (0, 0.3, 0.72), (0, R * 0.95, 0.3)], out=(0, 0, 1))]
    halo = forge.lathe("Halo", WG, [(0.5, -0.012), (0.56, -0.012), (0.56, 0.012), (0.5, 0.012)], 24)
    parts.append(forge.place(halo, at=(0, 0.42, 0.62), rot=(70, 0, 0)))  # a ring of gold behind the crown
    return parts


def wallpaladin_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", WP, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             band("Waist", WG, -0.44, 0.525, 0.05), rib("Keel", WG, [(0, front - 0.01, -0.4), (0, front - 0.03, 0.0), (0, front + 0.01, 0.4)])]
    for x in (-0.24, 0.24):  # two reservoirs on the breast, three on the back
        parts += vial(f"Vial{x}", (x, front - 0.04, 0.12), 0.26, 0.06)
    for x in (-0.25, 0.0, 0.25):
        parts += vial(f"Back{x}", (x, -front + 0.05, 0.1), 0.34, 0.07)
    parts += tatters("Tabard", "Cloth#E8E0C8", -(H + 0.05), -0.38, [1.6, 1.8, 1.6], width=0.5)
    return parts


def wallpaladin_pauldron():
    return [shell("Cap", WP, [(0.2, 0.62), (0.44, 0.58), (H + 0.06, 0.44), (H + 0.08, 0.28), (H + 0.05, 0.26)]), lame("Lame", WP, 0.28, 0.06, H + 0.05, H + 0.065),
            band("Edge", WG, 0.28, H + 0.08, 0.03)] + vial("Vial", (H + 0.1, 0, 0.36), 0.16, 0.045)


def wallpaladin_bracer():
    return vambrace(WP) + [band("Edge", WG, 0.28, H, 0.03), dome("Couter", WP, (0, H + 0.02, 0.46), 0.17, "back")]


def wallpaladin_glove():
    return gauntlet(WP, cuff_top=1.05, flare=0.05) + [band("CuffEdge", WG, 1.0, H + 0.06, 0.05)]


def wallpaladin_greave():
    return shin(WP) + [dome("Poleyn", WP, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", WG, 0.32, H, 0.03)]


def wallpaladin_boot():
    return boot(WP, DARK, point=0.1)


# ---------- Inquisitor: capotain hat, long black coat, iron seal and red cord ----------
IQ, IQI = "Cloth#2A2624", "Iron"


def inquisitor_helm():
    crown = forge.lathe("Crown", IQ, [(R - 0.02, 0.12), (R + 0.01, 0.16), (R * 0.92, 0.55), (R * 0.86, 0.8), (R * 0.7, 0.86), (0, 0.88)], 16)
    brim = forge.lathe("Brim", IQ, [(R - 0.02, 0.12), (R + 0.3, 0.08), (R + 0.32, 0.11), (R + 0.28, 0.12), (R - 0.02, 0.17)], 20)
    return [crown, brim, band("Band", "Leather#3A2C22", 0.22, R + 0.0, 0.08), forge.place(forge.lathe("Buckle", IQI, [(0.04, -0.01), (0.07, -0.01), (0.07, 0.01), (0.04, 0.01)], 4), at=(0, -(R + 0.02), 0.22), rot=(90, 45, 0)),
            wall("Mask", "Cloth#1E1A18@Visor", -52, 52, -0.5, -0.14, R - 0.01, 8)]


def inquisitor_torso():
    front = -(H + 0.03)
    parts = [shell("Coat", IQ, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             band("Belt", "Leather#3A2C22", -0.36, H + 0.012, 0.1), dome("Seal", IQI, (0, front - 0.01, 0.12), 0.16, "front", 0.04, 12)]
    parts += [rib(f"Cord{s}", WINE, [(s * 0.3, front, 0.45), (s * 0.12, front - 0.01, 0.2), (0, front - 0.02, 0.12)]) for s in (-1, 1)]
    parts += [dome(f"Button{i}", IQI, (0.12, front - 0.005, -0.1 - i * 0.12), 0.03, "front", 0.02, 6) for i in range(3)]
    parts += tatters("Skirt", IQ, -(H + 0.03), -0.4, [2.2, 2.4, 2.4, 2.2], width=0.98) + tatters("Back", IQ, H + 0.03, -0.4, [2.4, 2.6, 2.4], width=0.98)
    return parts + vial("Phial", (-0.3, front - 0.03, -0.24), 0.14, 0.035)


def inquisitor_pauldron():
    return [lame("Cape", IQ, 0.62, 0.0, 0.42, H + 0.1)]


def inquisitor_bracer():
    return [shell("Cuff", IQ, [(H - 0.02, -0.42), (H + 0.03, -0.3), (H + 0.03, -0.1), (H - 0.01, -0.05)])]


def inquisitor_glove():
    return glove("Leather#2A2220", 0.9)


def inquisitor_greave():
    return [shell("Boot", "Leather#2A2220", [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.03, 0.42), (H + 0.01, 0.44)]), band("Strap", IQI, 0.1, H, 0.03)]


def inquisitor_boot():
    return boot("Leather#2A2220", DARK, point=0.12)


# ---------- Viatic road priest: wide pilgrim hat hung with charms, a short mantle, a satchel ----------
VI, VIH = "Cloth#8A7A5E", "Cloth#6A5A44"


def viatic_helm():
    crown = forge.lathe("Crown", VIH, [(R - 0.02, 0.1), (R + 0.005, 0.14), (R * 0.9, 0.48), (R * 0.6, 0.58), (0, 0.6)], 16)
    brim = forge.lathe("Brim", VIH, [(R - 0.02, 0.1), (R + 0.5, 0.0), (R + 0.52, 0.03), (R + 0.48, 0.04), (R - 0.02, 0.16)], 20)
    parts = [crown, brim, band("Cord", "Leather", 0.16, R, 0.05), neck("Hood", VI, R + 0.03)]
    for i, a in enumerate((-150, -90, 90, 150)):  # road charms hang from the brim
        x, y = math.sin(math.radians(a)) * (R + 0.4), -math.cos(math.radians(a)) * (R + 0.4)
        parts.append(forge.sweep(f"String{i}", "Leather", [(-0.006, -0.006), (0.006, -0.006), (0.006, 0.006), (-0.006, 0.006)], [(x, y, 0.02), (x, y, -0.16)], side=(1, 0, 0)))
        parts.append(forge.place(forge.lathe(f"Charm{i}", "Brass", [(0, 0.03), (0.035, 0.0), (0, -0.03)], 6), at=(x, y, -0.19)))
    return parts


def viatic_torso():
    front = -(H + 0.02)
    parts = [shell("Robe", VI, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), shell("Mantle", VIH, [(0.36, 0.5), (0.5, 0.48), (H + 0.05, 0.3), (H + 0.07, 0.02), (H + 0.04, 0.0)]),
             band("Rope", "Cloth#C8B890", -0.38, H + 0.012, 0.05)]
    parts.append(forge.sweep("Strap", "Leather", [(-0.04, -0.01), (0.04, -0.01), (0.04, 0.01), (-0.04, 0.01)], [(-0.42, front - 0.06, 0.42), (0.0, front - 0.06, 0.0), (0.42, front - 0.04, -0.44)], side=(0.7, 0, 0.7)))
    parts.append(forge.place(forge.lathe("Waymark", "Brass", [(0, 0.02), (0.08, 0.01), (0.08, -0.004), (0, -0.004)], 8), at=(0, front - 0.07, 0.24), rot=(90, 0, 0)))
    return parts


def viatic_pauldron():
    return [lame("Mantle", VIH, 0.6, 0.1, 0.42, H + 0.08)]


def viatic_bracer():
    return [band(f"Wrap{i}", VI, z, H - 0.01, 0.08) for i, z in enumerate((-0.3, -0.12, 0.06))] + [forge.place(forge.lathe("Bead", "Bone", [(0, 0.03), (0.03, 0.0), (0, -0.03)], 6), at=(H + 0.02, 0, -0.4))]


def viatic_glove():
    return glove("Leather#8A7060", 0.6)


def viatic_greave():
    return [band(f"Wrap{i}", VI, z, H - 0.02, 0.08) for i, z in enumerate((-0.35, -0.15, 0.05, 0.25))]


def viatic_boot():
    return boot("Leather#8A7060", DARK) + [band("Wrap", VI, 0.3, H + 0.005, 0.12)]


# ---------- Siren's End leviathan hunters: armour of leviathan bone, rope and harpoon iron ----------
BN, ROPE = "Bone#D8CCB0", "Cloth#A89470"


def leviathan_helm():
    parts = [helm_skull("Skull", BN, low=0.0), wall("Back", BN, 60, 300, -0.5, 0.0, R, 14), band("Brow", BN, 0.06, R + 0.03, 0.12)]
    for s in (-1, 1):  # cheek plates cut from a jaw, teeth along their edges
        parts.append(wall(f"Jaw{s}", BN, s * 25 if s > 0 else 335, s * 60 if s > 0 else 300, -0.5, 0.02, R + 0.02, 4))
        parts += [spike(f"Tooth{s}{i}", BN, (s * (0.32 + i * 0.05), -(R - 0.02 + i * 0.06) * 0.8, -0.45), (180, 0, 0), length=0.1, base=0.025) for i in range(3)]
    parts += [spike(f"Ridge{i}", BN, (0, -0.35 + i * 0.18, 0.72 - abs(i - 2) * 0.04), (-30 + i * 15, 0, 0), length=0.12, base=0.05) for i in range(5)]
    return parts


def leviathan_torso():
    front = -(H + 0.03)
    parts = [shell("Hide", "Vellum#6A7A7A", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             rib("Sternum", BN, [(0, front - 0.02, -0.42), (0, front - 0.04, 0.0), (0, front - 0.02, 0.42)], scales=[(2, 2), (2.4, 2.4), (2.4, 2.4), (2, 2)])]
    for i, z in enumerate((0.32, 0.16, 0.0, -0.16)):  # ribs of a leviathan calf, curving round the chest
        for s in (-1, 1):
            parts.append(rib(f"Rib{i}{s}", BN, [(s * 0.04, front - 0.03, z + 0.02), (s * 0.28, front - 0.02, z - 0.04), (s * 0.5, front + 0.12, z - 0.1)], scales=[(2, 2), (2.2, 2.2), (1.4, 1.4)]))
    parts.append(forge.sweep("Rope", ROPE, [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)], [(0.42, front - 0.02, 0.42), (0.0, front - 0.05, -0.05), (-0.42, front - 0.02, -0.4)], side=(0.7, 0, 0.7)))
    return parts


def leviathan_pauldron():
    return [lame("Scapula", BN, 0.62, 0.2, 0.42, H + 0.08)] + [forge.place(forge.lathe(f"Coil{i}", ROPE, [(0.3, -0.03), (0.36, -0.03), (0.36, 0.03), (0.3, 0.03)], 12), at=(0, 0, 0.0 - i * 0.07)) for i in range(3)]


def leviathan_bracer():
    return vambrace("Vellum#6A7A7A") + [rib(f"Bone{i}", BN, [(0, H + 0.01, -0.36 + i * 0.22), (0, H + 0.03, -0.2 + i * 0.22)], out=(0, 1, 0), scales=[(2, 2), (2, 2)]) for i in range(3)]


def leviathan_glove():
    return glove("Vellum#6A7A7A", 0.8) + [band("Rope", ROPE, 0.6, H + 0.03, 0.08)]


def leviathan_greave():
    return [shell("Wrap", "Vellum#6A7A7A", [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), lame("Shin", BN, 0.3, -0.4, H + 0.02, H + 0.03)]


def leviathan_boot():
    return boot("Vellum#5A6A6A", DARK) + [band("Rope", ROPE, 0.3, H + 0.01, 0.08)]


# ---------- StormWall: granite-grey steel, green copper fittings, a lightning rod on the crown ----------
SW, CU_GREEN = "Steel#9AA0A4", "Copper#7AC0A8"  # green copper: verdigris over the bronze


def stormwall_helm():
    parts = [helm_skull("Skull", SW), wall("Back", SW, 50, 310, -0.5, 0.0, R, 14), band("Brow", CU_GREEN, 0.04, R + 0.02, 0.1), neck("Neck", SW, R + 0.03),
             forge.lathe("Rod", CU_GREEN, [(0.04, 0.74), (0.025, 0.9), (0.02, 1.02), (0, 1.04)], 6)]
    for s in (-1, 1):
        parts.append(wall(f"Cheek{s}", SW, 20 if s > 0 else 304, 56 if s > 0 else 340, -0.5, 0.04, R + 0.02, 4))
    for a in (0, 120, 240):  # the rod's three copper guy fins
        parts.append(forge.sweep(f"Fin{a}", CU_GREEN, [(-0.008, -0.04), (0.008, -0.04), (0.008, 0.04), (-0.008, 0.04)], [(0, 0, 0.74), (math.sin(math.radians(a)) * 0.12, -math.cos(math.radians(a)) * 0.12, 0.68)], side=(math.cos(math.radians(a)), math.sin(math.radians(a)), 0)))
    return parts


def stormwall_torso():
    front = -(H + 0.03)
    parts = [shell("Oilskin", "Cloth#4A5A58", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]),
             shell("Breast", SW, [(H + 0.008, -0.12), (H + 0.018, 0.0), (H + 0.022, 0.3), (0.5, 0.42), (H + 0.008, 0.4)]), band("Belt", CU_GREEN, -0.36, H + 0.012, 0.08)]
    bolt = [(0, front - 0.01, 0.36), (-0.08, front - 0.012, 0.2), (0.05, front - 0.012, 0.18), (-0.04, front - 0.012, 0.0)]
    parts.append(forge.sweep("Bolt", CU_GREEN, [(-0.03, -0.01), (0.03, -0.01), (0.03, 0.01), (-0.03, 0.01)], bolt, [(1, 1), (1, 1), (1, 1), (0.2, 1)], side=(0, -1, 0)))
    return parts


def stormwall_pauldron():
    return [shell("Cap", SW, [(0.2, 0.62), (0.44, 0.58), (H + 0.05, 0.44), (H + 0.07, 0.28), (H + 0.04, 0.26)]), band("Edge", CU_GREEN, 0.28, H + 0.07, 0.03), lame("Lame", SW, 0.28, 0.06, H + 0.04, H + 0.055)]


def stormwall_bracer():
    return vambrace(SW) + [band("Edge", CU_GREEN, -0.4, H - 0.02, 0.04)]


def stormwall_glove():
    return gauntlet(SW, cuff_top=0.9, flare=0.03)


def stormwall_greave():
    return shin(SW) + [band("Knee", CU_GREEN, 0.3, H, 0.03)]


def stormwall_boot():
    return boot("Leather#3A3430", DARK) + [forge.sweep("ToeCap", CU_GREEN, ARCH, [(0, -0.6, -0.14), (0, -0.75, -0.18)], [(0.95, 0.72), (0.9, 0.64)], side=(1, 0, 0))]


# ---------- Astorre: dwarven plate, squared and rune-banded, a mask with a forged braid ----------
AS, ASB = "Iron#B0A090", "Brass"


def astorre_helm():
    skull = forge.lathe("Skull", AS, [(R + 0.03, -0.05), (R + 0.03, 0.3), (R * 0.96, 0.5), (R * 0.78, 0.66), (R * 0.4, 0.75), (0, 0.77)], 16, square=4)
    parts = [skull, wall("Mask", AS + "@Visor", -55, 55, -0.5, 0.0, R + 0.05, 10), wall("Eyes", BLACK + "@Visor", -36, 36, 0.06, 0.12, R + 0.07, 8),
             wall("Back", AS, 55, 305, -0.5, -0.05, R + 0.02, 14), band("Rune", ASB, 0.2, R + 0.05, 0.08)]
    for i, x in enumerate((-0.16, 0.0, 0.16)):  # a beard of forged braids, three plaits on the mask
        parts.append(forge.sweep(f"Braid{i}", ASB + "@Visor", [(-0.04, -0.02), (0.04, -0.02), (0.04, 0.02), (-0.04, 0.02)], [(x, -(R + 0.08), -0.1), (x * 1.1, -(R + 0.1), -0.32), (x * 1.2, -(R + 0.08), -0.48)], [(1, 1), (0.9, 1), (0.5, 1)], side=(1, 0, 0)))
    return parts


def astorre_torso():
    front = -(H + 0.05)
    parts = [shell("Breast", AS, [(0.5, -0.5), (0.52, -0.3), (H + 0.05, -0.05), (H + 0.05, 0.3), (0.52, 0.44), (0.34, 0.5)]),
             band("Rune1", ASB, 0.22, H + 0.06, 0.06), band("Rune2", ASB, -0.12, H + 0.06, 0.06), lame("Fauld", AS, -0.3, -0.52, H + 0.05, H + 0.07)]
    parts += [forge.sweep(f"Pillar{s}", AS, [(-0.04, -0.012), (0.04, -0.012), (0.04, 0.012), (-0.04, 0.012)], [(s * 0.28, front - 0.01, -0.3), (s * 0.28, front - 0.01, 0.4)], side=(1, 0, 0)) for s in (-1, 1)]
    return parts + [dome("Forge", "Brass", (0, front - 0.02, 0.05), 0.12, "front", 0.04, 8)]


def astorre_pauldron():
    return [shell("Cap", AS, [(0.2, 0.66), (0.48, 0.62), (H + 0.1, 0.44), (H + 0.12, 0.18), (H + 0.09, 0.16)], segments=12),
            band("Rune", ASB, 0.32, H + 0.12, 0.06), lame("Step", AS, 0.16, -0.06, H + 0.09, H + 0.11)]


def astorre_bracer():
    return [shell("Vambrace", AS, [(H - 0.01, -0.44), (H + 0.03, -0.3), (H + 0.04, 0.25), (H + 0.01, 0.38)]), band("Rune", ASB, 0.0, H + 0.045, 0.06)]


def astorre_glove():
    return gauntlet(AS, cuff_top=1.0, flare=0.08) + [band("Rune", ASB, 0.8, H + 0.07, 0.05)]


def astorre_greave():
    return [shell("Greave", AS, [(H - 0.02, -0.48), (H + 0.03, -0.3), (H + 0.05, 0.2), (H + 0.02, 0.42)]), band("Rune", ASB, 0.0, H + 0.05, 0.06)]


def astorre_boot():
    return boot(AS, DARK, toe=1.05)


# ---------- Kairos fell-legion: black iron, a fixed skull mask, green fell-fire in the seams ----------
FL = "Iron#4A4A4E"


def felllegion_helm():
    parts = [helm_skull("Skull", FL), wall("Mask", FL, -58, 58, -0.5, 0.2, R + 0.03, 10), wall("Back", FL, 58, 302, -0.5, -0.02, R, 14), neck("Neck", FL, R + 0.04)]
    for s in (-1, 1):  # eye sockets burn with fell-fire
        parts.append(dome(f"Eye{s}", GEM, (s * 0.18, -(R + 0.06), 0.06), 0.06, "front", 0.02, 8))
    parts += [rib(f"Tooth{i}", FL, [(x, -(R + 0.05), -0.32), (x, -(R + 0.06), -0.18)]) for i, x in enumerate((-0.15, -0.05, 0.05, 0.15))]
    parts.append(rib("Brow", FL, [(-0.34, -(R + 0.04), 0.18), (0, -(R + 0.07), 0.14), (0.34, -(R + 0.04), 0.18)]))
    return parts


def felllegion_torso():
    front = -(H + 0.03)
    parts = [shell("Breast", FL, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, z in enumerate((0.26, 0.1, -0.06, -0.22)):  # a carved ribcage with fire between the bars
        parts.append(rib(f"Rib{i}", FL, [(-0.4, front - 0.005, z - 0.04), (0, front - 0.02, z + 0.02), (0.4, front - 0.005, z - 0.04)]))
    parts.append(forge.sweep("Fire", GEM, [(-0.02, -0.006), (0.02, -0.006), (0.02, 0.006), (-0.02, 0.006)], [(0, front - 0.02, -0.3), (0, front - 0.022, 0.34)], side=(1, 0, 0)))
    parts += tatters("Shroud", "Cloth#2E3A30", H + 0.05, 0.44, [2.6, 3.0, 2.8, 3.1, 2.6], width=0.98)
    return parts


def felllegion_pauldron():
    return [shell("Cap", FL, [(0.2, 0.62), (0.44, 0.58), (H + 0.06, 0.44), (H + 0.08, 0.28), (H + 0.05, 0.26)]), lame("Lame", FL, 0.28, 0.06, H + 0.05, H + 0.065),
            dome("Ember", GEM, (H + 0.09, 0, 0.36), 0.05, "out", 0.02, 8)]


def felllegion_bracer():
    return vambrace(FL) + [rib("Fire", GEM, [(0, H + 0.01, -0.36), (0, H + 0.015, 0.24)], out=(0, 1, 0))]


def felllegion_glove():
    return gauntlet(FL, cuff_top=1.0, flare=0.05)


def felllegion_greave():
    return shin(FL) + [dome("Poleyn", FL, (0, -H - 0.01, 0.5), 0.18, "front")]


def felllegion_boot():
    return boot(FL, DARK)


# ---------- Vessina: veiled against the sun, wine coat, a stained-glass breast in an iron balcony frame ----------
VW, VI_IRON = "Cloth#5A1A24", "Iron#3A3434"


def vessina_helm():
    crown = forge.lathe("Crown", BLACK, [(R - 0.02, 0.12), (R + 0.005, 0.16), (R * 0.95, 0.46), (R * 0.75, 0.56), (0, 0.58)], 16)
    brim = forge.lathe("Brim", BLACK, [(R - 0.02, 0.12), (R + 0.38, 0.06), (R + 0.4, 0.09), (R + 0.36, 0.1), (R - 0.02, 0.18)], 20)
    veil = forge.lathe("Veil", "Cloth#1A1416@Visor", [(R + 0.38, 0.07), (R + 0.38, -0.2), (R + 0.3, -0.42), (R + 0.26, -0.5), (R + 0.24, -0.5), (R + 0.36, 0.07)], 20)
    return [crown, brim, veil, band("Band", WINE, 0.18, R + 0.0, 0.06)]


def vessina_torso():
    front = -(H + 0.03)
    parts = [shell("Coat", VW, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), band("Sash", BLACK, -0.38, H + 0.012, 0.1)]
    pane = forge.sweep("Glass", GEM, [(-0.18, -0.008), (0.18, -0.008), (0.18, 0.008), (-0.18, 0.008)], [(0, front - 0.01, -0.02), (0, front - 0.01, 0.34)], side=(1, 0, 0))
    parts.append(pane)
    for i, x in enumerate((-0.19, -0.06, 0.06, 0.19)):  # iron balcony bars over the glass
        parts.append(forge.sweep(f"Bar{i}", VI_IRON, [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], [(x, front - 0.025, -0.04), (x, front - 0.025, 0.36)], side=(1, 0, 0)))
    parts.append(forge.place(forge.arc("Arch", VI_IRON, 0.19, -90, 90, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.024), (-0.012, 0.024)], 10), at=(0, front - 0.02, 0.34), rot=(90, 0, 0)))
    parts += tatters("Tails", VW, H + 0.04, -0.3, [2.6, 2.8, 2.6], width=0.96)
    return parts


def vessina_pauldron():
    return [lame("Cap", VW, 0.6, 0.3, 0.42, H + 0.04), band("Trim", "Gold", 0.32, H + 0.04, 0.03)]


def vessina_bracer():
    return [shell("Cuff", VW, [(H - 0.02, -0.42), (H + 0.04, -0.32), (H + 0.04, -0.1), (H - 0.01, -0.05)]), band("Lace", "Cloth#D8CCB8", -0.44, H + 0.03, 0.04)]


def vessina_glove():
    return glove("Leather#2A2224", 0.7)


def vessina_greave():
    return [shell("Boot", "Leather#2A2224", [(H - 0.03, -0.5), (H - 0.01, 0.0), (H + 0.03, 0.42), (H + 0.01, 0.44)])]


def vessina_boot():
    return boot("Leather#2A2224", DARK, point=0.15) + [forge.sweep("Buckle", "Gold", ARCH, [(0, -0.2, 0.0), (0, -0.28, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0))]


# ---------- Arrendell: plates of trained living wood, bound with bark, moss in the joints ----------
WD, MOSS = "Timber#8A7050", "Cloth#5A7A40"


def arrendell_helm():
    parts = [helm_skull("Skull", WD), wall("Back", WD, 55, 305, -0.5, 0.0, R, 14), band("Bark", "Timber#5A4630", 0.05, R + 0.02, 0.1)]
    for i, a in enumerate((-50, -20, 20, 50)):  # small branches grown back over the crown
        x, y = math.sin(math.radians(a)) * R, -math.cos(math.radians(a)) * R
        parts.append(forge.sweep(f"Branch{i}", WD, [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)], [(x, y, 0.3), (x * 0.8, y * 0.5, 0.66), (x * 0.6, y * 0.1 + 0.2, 0.84)], [(1, 1), (0.7, 0.7), (0, 0)], side=(1, 0, 0)))
    return parts + tufts("Moss", MOSS, R - 0.05, 0.62, 6, 0.07, -60, 60)


def arrendell_torso():
    front = -(H + 0.03)
    parts = [shell("Bark", "Timber#5A4630", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for r, z in enumerate((0.3, 0.06, -0.18)):  # grown plates, overlapping like shelf fungus
        parts.append(forge.place(forge.lathe(f"Plate{r}", WD, [(0, 0.03), (0.3, 0.02), (0.36, 0.0), (0, -0.01)], 10), at=(0, front - 0.01, z), rot=(90, 0, 0), scale=(1.4 - r * 0.1, 1, 0.7)))
    return parts + tufts("Moss", MOSS, 0.46, 0.5, 10, 0.08) + [band("Vine", MOSS, -0.4, H + 0.012, 0.05)]


def arrendell_pauldron():
    return [forge.place(forge.lathe("Shelf", WD, [(0, 0.05), (0.36, 0.03), (0.44, 0.0), (0, -0.01)], 10), at=(0.25, 0, 0.56), rot=(0, 30, 0))] + tufts("Moss", MOSS, 0.4, 0.52, 5, 0.07, 200, 340)


def arrendell_bracer():
    return [shell("Bark", "Timber#5A4630", [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]), band("Vine", MOSS, -0.1, H + 0.005, 0.05)]


def arrendell_glove():
    return glove("Timber#5A4630", 0.7)


def arrendell_greave():
    return [shell("Bark", "Timber#5A4630", [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), lame("Plate", WD, 0.3, -0.3, H + 0.01, H + 0.02)]


def arrendell_boot():
    return boot("Timber#5A4630", DARK) + tufts("Moss", MOSS, H, 0.52, 6, 0.06)


# ---------- Aesir: rune-cut bronze scale, a spectacled open helm with small wings, fur at the shoulders ----------
AE, AER = "Copper#E0C090", "Gold"  # sun bronze


def aesir_helm():
    parts = [helm_skull("Skull", AE), band("Rune", AER, 0.06, R + 0.02, 0.1), neck("Neck", AE, R + 0.03),
             rib("Ridge", AER, [(0, -(R * 0.95), 0.2), (0, -0.25, 0.7), (0, 0.3, 0.68), (0, R * 0.95, 0.2)], out=(0, 0, 1))]
    feather = [(-0.05, -0.008), (0.05, -0.008), (0.05, 0.008), (-0.05, 0.008)]
    for s in (-1, 1):  # small wings laid back from the temples
        for i, (length, lift) in enumerate(((0.42, 0.24), (0.34, 0.16))):
            x = s * (R + 0.02)
            parts.append(forge.sweep(f"Wing{s}{i}", AER, feather, [(x, 0.08 + i * 0.05, 0.22), (x * 1.15, 0.2 + length * 0.4, 0.22 + lift * 0.6), (x * 1.22, 0.2 + length, 0.22 + lift)], [(1, 1), (0.9, 1), (0.1, 1)], side=(0, -0.5, 1)))
        eye = forge.lathe(f"Eye{s}", AE + "@Visor", [(0.1, -0.012), (0.14, -0.012), (0.14, 0.012), (0.1, 0.012)], 12)
        parts.append(forge.place(eye, at=(s * 0.19, -(R + 0.03), 0.0), rot=(90, 0, 0), scale=(1, 1, 0.8)))
    return parts + [dome("Rune", GEM, (0, -(R + 0.03), 0.3), 0.05, "front", 0.02, 6)]


def aesir_torso():
    front = -(H + 0.025)
    parts = [shell("Mail", "Mail", [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]), band("Belt", "Leather", -0.38, H + 0.012, 0.1)]
    for r in range(5):
        for i in range(6):
            x = (i + 0.5 + (r % 2) * 0.5) / 6 * 0.9 - 0.45
            if abs(x) > 0.45:
                continue
            parts.append(forge.place(forge.lathe(f"Scale{r}_{i}", AE, [(0, 0.02), (0.07, 0.015), (0.085, 0.0), (0, -0.004)], 6), at=(x, front - 0.004 * r, 0.36 - r * 0.13), rot=(80, 0, 0), scale=(0.85, 1.3, 1)))
    parts += tufts("Fur", "Cloth#8A7A66", 0.46, 0.56, 14, 0.15) + [dome("Rune", GEM, (0, front - 0.03, -0.24), 0.06, "front", 0.02, 6)]
    return parts


def aesir_pauldron():
    return [lame("Cap", AE, 0.6, 0.3, 0.42, H + 0.05), lame("Lame", AE, 0.3, 0.08, H + 0.04, H + 0.05)] + tufts("Fur", "Cloth#8A7A66", 0.42, 0.58, 6, 0.13, 200, 340)


def aesir_bracer():
    return vambrace(AE) + [band("Rune", AER, -0.1, H + 0.005, 0.06)]


def aesir_glove():
    return glove("Leather", 0.85) + [band("Ring", AE, 0.6, H + 0.03, 0.06)]


def aesir_greave():
    return [shell("Wrap", "Cloth#8A7A66", [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)])] + [forge.sweep(f"Cross{i}", "Leather", [(-0.02, -0.008), (0.02, -0.008), (0.02, 0.008), (-0.02, 0.008)], [(-0.3, -H - 0.01, -0.4 + i * 0.25), (0.3, -H - 0.01, -0.2 + i * 0.25)], side=(0, -1, 0)) for i in range(3)]


def aesir_boot():
    return boot("Leather", DARK) + tufts("Fur", "Cloth#8A7A66", H, 0.55, 10, 0.1)


# ---------- Auramvale gladiator: a crested galea, one great manica arm, the golden road on the belt ----------
GL, GLG = "Steel#D0C8B8", "Gold"


def gladiator_helm():
    parts = [helm_skull("Skull", GL), wall("Back", GL, 48, 312, -0.5, 0.0, R + 0.0, 14), wall("Grille", GL + "@Visor", -48, 48, -0.5, 0.18, R + 0.03, 10),
             forge.lathe("Brim", GL, [(R - 0.02, 0.18), (R + 0.16, 0.16), (R + 0.18, 0.19), (R + 0.14, 0.2), (R - 0.02, 0.24)], 20)]
    for i in range(6):  # the grille's eye holes
        for j in range(2):
            a = math.radians(-30 + 12 * i)
            parts.append(dome(f"Hole{i}{j}", BLACK + "@Visor", (math.sin(a) * (R + 0.04), -math.cos(a) * (R + 0.04), 0.02 - j * 0.1), 0.025, "front", 0.01, 6))
    crest = [(-0.03, -0.05), (0.03, -0.05), (0.03, 0.05), (-0.03, 0.05)]
    parts.append(forge.sweep("Crest", GLG, crest, [(0, -0.5, 0.36), (0, -0.2, 0.84), (0, 0.3, 0.84), (0, 0.55, 0.36)], [(0.5, 1), (1, 2.4), (1, 2.4), (0.5, 1)], side=(1, 0, 0)))
    return parts


def gladiator_torso():
    front = -(H + 0.03)
    parts = [shell("Belt", "Leather", [(H, -0.5), (H + 0.04, -0.46), (H + 0.04, -0.2), (H, -0.16)]), band("Road", GLG, -0.33, H + 0.05, 0.06)]
    parts += strap_x("Strap", "Leather", front + 0.02, 0.46, -0.16)
    parts.append(dome("Phalera", GLG, (0, front - 0.01, 0.16), 0.12, "front", 0.04, 10))
    return parts


def gladiator_pauldron():
    """The fighting arm wears a full manica of lames; the other (left) arm stays bare."""
    parts = [shell("Cap", GL, [(0.2, 0.66), (0.48, 0.62), (H + 0.1, 0.46), (H + 0.12, 0.26), (H + 0.09, 0.24)], segments=12)]
    for i in range(4):
        z = 0.26 - i * 0.18
        parts.append(lame(f"Lame{i}", GL, z, z - 0.2, H + 0.06 - i * 0.01, H + 0.07 - i * 0.01))
    return parts + [band("Edge", GLG, 0.26, H + 0.11, 0.03)]


def gladiator_bracer():
    return [lame(f"Lame{i}", GL, 0.3 - i * 0.2, 0.08 - i * 0.2, H + 0.03, H + 0.04) for i in range(4)]


def gladiator_glove():
    return glove("Leather", 0.6) + [band("Wrap", "Cloth#C8B890", 0.3, H + 0.02, 0.2)]


def gladiator_greave():
    return [shell("Ocrea", GL, [(H - 0.05, -0.46), (H - 0.02, -0.3), (H + 0.02, 0.0), (H + 0.005, 0.3), (H - 0.03, 0.44)]), dome("Knee", GLG, (0, -H - 0.02, 0.44), 0.12, "front", 0.04, 8)]


def gladiator_boot():
    return boot("Leather", DARK) + [forge.sweep(f"Strap{i}", "Leather#5A4632", ARCH, [(0, 0.2 - i * 0.2, 0.0), (0, 0.15 - i * 0.2, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0)) for i in range(3)]


SETS = list(GLOW)
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{_piece.lower()}")
        if _builder:
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
HINGES = {"WallPaladinHelm": {"piece": "Visor", "pivot": (0, 0, 0.12), "axis": "X", "open": -80},
          "InquisitorHelm": {"piece": "Visor", "pivot": (0, 0, 0.0), "axis": "X", "open": 24},
          "VessinaHelm": {"piece": "Visor", "pivot": (0, 0, 0.1), "axis": "X", "open": -60},
          "AstorreHelm": {"piece": "Visor", "pivot": (0, 0, 0.1), "axis": "X", "open": -75},
          "AesirHelm": {"piece": "Visor", "pivot": (0, 0, 0.06), "axis": "X", "open": -60},
          "GladiatorHelm": {"piece": "Visor", "pivot": (0, 0, 0.16), "axis": "X", "open": -85}}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
