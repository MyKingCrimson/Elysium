"""Every weapon model of the game, by its model name in ReplicatedStorage.Weapons.

Purpose: one builder per weapon, each returning the parts of the item.
Dependencies: forge.py, parts.py. Sizes follow WeaponModels.lua (combat thread),
so hand positions, reach and trails stay as they are.
Public API: ITEMS (name -> builder).
"""
from __future__ import annotations

import math

import forge
import parts as P

# Dyes are plant and mineral (2-textures.md, Cloth): madder, woad, walnut.
MADDER, WOAD, WALNUT = "Cloth#8A3A3A", "Cloth#3F5F8A", "Cloth#4A3A2C"


def dagger():
    return [P.blade("Blade", 0.24, 1.15, 0.1, 0.035), P.guard("Guard", 0.22, 0.3, thick=0.045, sweep_up=0.03),
            P.grip("Grip", -0.42, 0.18, 0.075), P.pommel("Pommel", -0.52, 0.1, wheel=False)]


def karambit():
    hook = P.blade("Blade", 0.2, 0.95, 0.1, 0.03, single_edge=True, curve=0.45, fuller=False, steps=5)
    ring = forge.place(forge.sweep("Ring", "Iron", [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)],
                                   [(0.13 * math.cos(a), 0, 0.13 * math.sin(a)) for a in (math.radians(30 * i) for i in range(13))],
                                   side=(0, 1, 0), cap=False), at=(0, 0, -0.5))
    return [hook, ring, P.grip("Grip", -0.34, 0.16, 0.075)]


def sword():
    return [P.blade("Blade", 0.3, 3.1, 0.15), P.guard("Guard", 0.3, 0.62), P.grip("Grip", -0.7, 0.24),
            P.pommel("Pommel", -0.86)]


def rapier():
    cup = forge.place(forge.lathe("Cup", "Brass", [(0.04, 0.0), (0.2, 0.03), (0.27, 0.12), (0.28, 0.2), (0.25, 0.2), (0.18, 0.06), (0.04, 0.04)], 14), at=(0, 0, 0.12))
    knuckle = forge.sweep("Knuckle", "Brass", [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)],
                          [(0.27, 0, 0.22), (0.33, 0, 0.0), (0.3, 0, -0.3), (0.12, 0, -0.42), (0.0, 0, -0.42)], side=(0, 1, 0))
    return [P.blade("Blade", 0.3, 3.7, 0.045, 0.03, fuller=False, taper=0.6), cup, knuckle,
            P.guard("Quillons", 0.16, 0.45, "Brass", thick=0.03, sweep_up=0.0, flare=1.6),
            P.grip("Grip", -0.34, 0.1, 0.07, WALNUT), P.pommel("Pommel", -0.44, 0.1, "Brass", wheel=False)]


def longsword():
    return [P.blade("Blade", 0.36, 3.9, 0.14, 0.042), P.guard("Guard", 0.34, 0.6, sweep_up=0.04),
            P.grip("Grip", -0.82, 0.28, 0.085), P.pommel("Pommel", -0.98, 0.14, wheel=False)]


def katana():
    tsuba = forge.place(forge.lathe("Tsuba", "Brass", [(0, -0.02), (0.2, -0.02), (0.21, 0), (0.2, 0.02), (0, 0.02)], 12, squash=0.85), at=(0, 0, 0.3))
    collar = forge.lathe("Habaki", "Brass", [(0.09, 0.32), (0.095, 0.33), (0.095, 0.46), (0.085, 0.47)], 8, squash=0.45)
    return [P.blade("Blade", 0.32, 3.3, 0.085, 0.032, single_edge=True, curve=0.26, fuller=False, taper=0.8, tip=0.12, steps=8),
            tsuba, collar, P.grip("Grip", -0.7, 0.27, 0.078, WALNUT, turns=11, squash=0.7),
            forge.lathe("Kashira", "Iron", [(0, -0.76), (0.075, -0.75), (0.08, -0.7), (0.07, -0.69)], 8, squash=0.7)]


def saya():
    section = [(-0.11, -0.05), (0.0, -0.065), (0.11, -0.05), (0.11, 0.05), (0.0, 0.065), (-0.11, 0.05)]
    stations = [0.0, 0.6, 1.2, 1.8, 2.4, 3.0, 3.35]
    sheath = forge.sweep("Scabbard", "Obsidian", section, [(-0.26 * (s / 3.35) ** 2, 0, s) for s in stations],
                         [(1, 1)] * 5 + [(0.9, 1), (0.6, 0.9)], side=(1, 0, 0))
    mouth = forge.sweep("Koiguchi", "Brass", section, [(0, 0, -0.02), (0, 0, 0.1)], [(1.12, 1.15), (1.12, 1.15)], side=(1, 0, 0))
    return [sheath, mouth]


def sabre():
    knuckle = forge.sweep("Knuckle", "Brass", [(-0.02, -0.035), (0.02, -0.035), (0.02, 0.035), (-0.02, 0.035)],
                          [(0.3, 0, 0.28), (0.36, 0, 0.05), (0.3, 0, -0.3), (0.08, 0, -0.42)], side=(0, 1, 0))
    return [P.blade("Blade", 0.3, 3.1, 0.1, 0.035, single_edge=True, curve=0.5, fuller=False, steps=8, tip=0.15),
            P.guard("Guard", 0.26, 0.32, "Brass", thick=0.04, sweep_up=0.0), knuckle,
            P.grip("Grip", -0.34, 0.2, 0.08), P.pommel("Pommel", -0.42, 0.1, "Brass", wheel=False)]


def gladius():
    return [P.blade("Blade", 0.34, 1.95, 0.16, 0.045, fuller=False, taper=0.95, tip=0.3),
            forge.lathe("Guard", "Timber", [(0.1, 0.18), (0.24, 0.22), (0.24, 0.3), (0.12, 0.34)], 10, squash=0.5),
            P.grip("Grip", -0.3, 0.16, 0.08, "Bone", turns=4), P.pommel("Pommel", -0.44, 0.15, "Timber", wheel=False)]


def scutum():
    arc = [math.radians(a) for a in (-50, -35, -18, 0, 18, 35, 50)]
    section = [(-1.65, -0.035), (1.65, -0.035), (1.65, 0.035), (-1.65, 0.035)]
    board = forge.sweep("Board", MADDER, section, [(1.35 * math.sin(a), 1.35 * math.cos(a) - 1.47, 0) for a in arc], side=(0, 0, 1))
    spine = forge.sweep("Spine", "Brass", [(-0.05, -0.03), (0.05, -0.03), (0.05, 0.03), (-0.05, 0.03)], [(0, -0.16, -1.5), (0, -0.16, 1.5)], side=(1, 0, 0))
    rim = [forge.sweep(f"Rim{i}", "Brass", [(-0.05, -0.05), (0.05, -0.05), (0.05, 0.05), (-0.05, 0.05)],
                       [(1.35 * math.sin(a), 1.35 * math.cos(a) - 1.47, z) for a in arc], side=(0, 0, 1)) for i, z in enumerate((-1.65, 1.65))]
    return [board, spine, P.boss("Boss", 0.26, "Brass", y=-0.16)] + rim


def greatsword():
    lugs = P.guard("Lugs", 1.05, 0.3, "Metal", thick=0.035, sweep_up=0.06, flare=1.0)
    return [P.blade("Blade", 0.4, 4.7, 0.19, 0.05), lugs, P.guard("Guard", 0.36, 0.8, sweep_up=0.0, thick=0.06),
            P.grip("Grip", -1.18, 0.3, 0.09), P.pommel("Pommel", -1.34, 0.16, wheel=False)]


def spearhead(z: float, length: float, half_width: float, family: str = "Metal"):
    return [P.socket("Socket", z - 0.45, z + 0.05, 0.085, 0.06, family),
            P.blade("Head", z, length, half_width, 0.04, family, fuller=False, taper=0.9, tip=0.5, steps=3)]


def spear():
    return [P.shaft("Shaft", -3.2, 4.2, 0.075)] + spearhead(4.2, 0.9, 0.13) + [
        forge.lathe("Butt", "Iron", [(0, -3.5), (0.05, -3.35), (0.085, -3.2), (0.09, -3.0), (0.08, -2.98)], 8)]


def qiang():
    tassel = forge.lathe("Tassel", MADDER, [(0.07, 4.95), (0.2, 4.8), (0.22, 4.6), (0.15, 4.45), (0.07, 4.5)], 10)
    return [P.shaft("Shaft", -3.0, 5.0, 0.065, family="Bone")] + spearhead(5.0, 0.8, 0.1) + [tassel]


def dory():
    return [P.shaft("Shaft", -2.7, 3.95, 0.07)] + spearhead(3.95, 0.7, 0.13) + [
        forge.lathe("Sauroter", "Brass", [(0, -3.2), (0.04, -3.0), (0.085, -2.75), (0.09, -2.6), (0.075, -2.58)], 8)]


def aspis():
    return [P.disc("Face", 1.5, "Brass", dome=0.42, segments=24),
            forge.place(forge.lathe("Rim", "Brass", [(1.4, -0.06), (1.58, -0.05), (1.58, 0.05), (1.4, 0.06)], 24), rot=(90, 0, 0))]


def bo():
    return [P.shaft("Staff", -3.2, 3.2, 0.07, family="Timber"),
            forge.lathe("CapA", "Iron", [(0.078, 2.9), (0.085, 2.92), (0.085, 3.2), (0, 3.22)], 8),
            forge.lathe("CapB", "Iron", [(0, -3.22), (0.085, -3.2), (0.085, -2.92), (0.078, -2.9)], 8)]


def greataxe():
    return [P.shaft("Haft", -2.0, 3.0, 0.08, swell=1.25, squash=0.8), P.grip("Wrap", -1.7, -0.9, 0.09),
            P.socket("Eye", 2.4, 2.98, 0.11, 0.1), P.axe_bit("Bit", 2.7, 0.95, 1.5, thick=0.085)]


def bearded_axe():
    return [P.shaft("Haft", -0.55, 1.95, 0.075, swell=1.25, squash=0.8), P.socket("Eye", 1.5, 1.93, 0.1, 0.09),
            P.axe_bit("Bit", 1.72, 0.7, 0.75, beard=0.55)]


def round_shield():
    board = P.disc("Board", 1.3, "Timber", thick=0.08, dome=0.06)
    rim = forge.place(forge.lathe("Rim", "Leather", [(1.25, -0.065), (1.34, -0.055), (1.34, 0.055), (1.25, 0.065)], 20), rot=(90, 0, 0))
    return [board, rim, P.boss("Boss", 0.26, "Iron", y=-0.1)]


def mace():
    head = forge.lathe("Head", "Metal", [(0.06, 1.72), (0.2, 1.8), (0.24, 2.05), (0.2, 2.3), (0.06, 2.36), (0, 2.5)], 8)
    flanges = []
    for i in range(6):
        fin = forge.sweep(f"Flange{i}", "Metal", [(-0.025, -0.3), (0.025, -0.3), (0.025, 0.3), (-0.025, 0.3)],
                          [(0.18, 0, 2.05), (0.3, 0, 2.05), (0.4, 0, 2.05)], [(1, 0.9), (0.8, 1), (0.3, 0.45)], side=(0, 1, 0))
        flanges.append(forge.place(fin, rot=(0, 0, 60 * i)))
    return [P.shaft("Haft", -0.5, 1.75, 0.065, family="Iron"), P.grip("Grip", -0.42, 0.3, 0.078), head] + flanges


def kali_stick():
    return [P.shaft("Stick", -0.4, 2.0, 0.062, family="Bone"), P.grip("Wrap", -0.3, 0.2, 0.068, "Leather")]


def willow_blade():
    tassel = forge.lathe("Tassel", MADDER, [(0.02, -0.5), (0.06, -0.6), (0.07, -0.9), (0.02, -1.0)], 8)
    return [P.blade("Blade", 0.24, 2.45, 0.085, 0.03, single_edge=True, curve=0.22, fuller=False),
            P.guard("Guard", 0.22, 0.25, "Brass", thick=0.04, sweep_up=0.0), P.grip("Grip", -0.34, 0.18, 0.075, MADDER),
            P.pommel("Pommel", -0.42, 0.09, "Brass", wheel=False), tassel]


def twinsun():
    """Iconic: one accent only (worn gilt), no glow parts; the suns are inlay."""
    sun_a = forge.place(forge.lathe("SunA", "Gold", [(0, -0.07), (0.24, -0.07), (0.26, 0), (0.24, 0.07), (0, 0.07)], 14), at=(0, 0, 1.2), rot=(90, 0, 0))
    sun_b = forge.place(forge.lathe("SunB", "Copper", [(0, -0.07), (0.17, -0.07), (0.19, 0), (0.17, 0.07), (0, 0.07)], 14), at=(0, 0, 2.1), rot=(90, 0, 0))
    return [P.blade("Blade", 0.4, 5.0, 0.31, 0.055, "Electrum", single_edge=True, curve=0.12, fuller=False, taper=0.95, tip=0.14),
            sun_a, sun_b, P.guard("Guard", 0.36, 0.6, "Brass", sweep_up=0.0), P.grip("Grip", -1.18, 0.3, 0.09),
            P.pommel("Pommel", -1.32, 0.15, "Brass", wheel=False)]


def moonglaive():
    """Iconic: the one material no one else has is the silver crescent."""
    crescent = forge.sweep("Crescent", "Silver", [(-0.04, -0.2), (0.04, -0.2), (0.04, 0.2), (-0.04, 0.2)],
                           [(0.75 * math.cos(a) - 0.55, 0, 4.9 + 0.95 * math.sin(a)) for a in (math.radians(d) for d in (-80, -50, -20, 10, 40, 70, 95))],
                           [(0.3, 0.15), (0.8, 0.7), (1, 1), (1, 1.1), (0.9, 0.9), (0.6, 0.5), (0.2, 0.1)], side=(0, 1, 0))
    return [P.shaft("Shaft", -2.6, 4.4, 0.07, family="Obsidian"), P.socket("Socket", 4.1, 4.6, 0.09, 0.07, "Brass"), crescent,
            forge.lathe("Butt", "Brass", [(0, -2.8), (0.09, -2.7), (0.09, -2.5), (0.075, -2.48)], 8)]


ITEMS = {
    "Dagger": dagger, "Karambit": karambit, "Sword": sword, "Rapier": rapier, "Longsword": longsword,
    "Katana": katana, "Saya": saya, "Sabre": sabre, "Gladius": gladius, "Scutum": scutum, "Greatsword": greatsword,
    "Spear": spear, "Qiang": qiang, "Dory": dory, "Aspis": aspis, "Bo": bo, "Greataxe": greataxe,
    "BeardedAxe": bearded_axe, "RoundShield": round_shield, "Mace": mace, "KaliStick": kali_stick,
    "WillowBlade": willow_blade, "Twinsun": twinsun, "Moonglaive": moonglaive,
}
