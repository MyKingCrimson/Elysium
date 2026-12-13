"""Gothic plate: a fantasy harness after late 15th century German armour.

Purpose: the plate set (Vanguard, and forged cuirass, gauntlets and greaves).
Marks of the style: fluted breast with a plackart, layered pauldrons, bell
gauntlets, winged couters and poleyns, pointed sabatons, sallet with bevor.
Each piece is modelled around a unit body part (1 x 1 x 1, front towards -Y),
so the game sizes it from the wearer and it fits every race.
Dependencies: forge.py. Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE.
"""
from __future__ import annotations

import math

import forge

STEEL, GILT, STRAP = "Metal", "Brass", "Leather"
H = 0.525  # half width of a plate shell around a unit part: close to the body
BOXY = 14.0  # R15 limbs are square boxes, so the plates are square with a small chamfered corner
RIDGE = [(-0.018, -0.01), (0.018, -0.01), (0.005, 0.02), (-0.005, 0.02)]  # a raised flute, crest outwards


COVER = 0.508  # a plate over the limb itself never sits inside the limb's surface


def shell(name: str, family: str, profile: list[tuple[float, float]], segments: int = 16):
    covered = [(max(r, COVER) if r > 0.4 and -0.5 <= z <= 0.5 else r, z) for r, z in profile]
    return forge.lathe(name, family, covered, segments, square=BOXY)


def lame(name: str, z_top: float, z_bottom: float, r_top: float, r_bottom: float, family: str = STEEL):
    """One overlapping plate: tucked under the one above, flared at its lower edge."""
    return shell(name, family, [(r_top - 0.03, z_top), (r_top, z_top - 0.02), (r_bottom, z_bottom + 0.02), (r_bottom - 0.015, z_bottom), (r_bottom - 0.04, z_bottom)])


def border(name: str, z: float, r: float, height: float = 0.05):
    return shell(name, GILT, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)])


def flute(name: str, points: list[tuple[float, float, float]], family: str = STEEL, out=(0, -1, 0), scales=None):
    """A raised rib along a path on a plate; `out` is the way the crest points."""
    ox, oy, oz = out
    side = (oy * 0 - oz * 0, 0, 0)  # placeholder, replaced below
    first, last = points[0], points[-1]
    along = (last[0] - first[0], last[1] - first[1], last[2] - first[2])
    side = (along[1] * oz - along[2] * oy, along[2] * ox - along[0] * oz, along[0] * oy - along[1] * ox)
    return forge.sweep(name, family, RIDGE, points, scales or [(0.6, 0.5)] + [(1, 1)] * (len(points) - 2) + [(0.6, 0.5)], side=side)


def cop(name: str, at: tuple[float, float, float], radius: float, out: str, wing: float = 0.0):
    """A domed joint plate (elbow, knee) facing -Y or +Y, with a fluted wing on the outer side."""
    dome = forge.lathe(name, STEEL, [(0, 0.08), (radius * 0.5, 0.07), (radius * 0.9, 0.03), (radius, 0.0), (radius * 0.9, -0.02), (0, -0.02)], 10)
    parts = [forge.place(dome, at=at, rot=(90 if out == "front" else -90, 0, 0))]
    if wing:
        fan = forge.lathe(name + "Wing", STEEL, [(0, 0.03), (wing * 0.6, 0.05), (wing, 0.0), (wing * 0.6, -0.015), (0, -0.015)], 8)
        parts.append(forge.place(fan, at=(at[0] + H + 0.02, at[1] * 0.3, at[2]), rot=(0, 90, 0)))
    return parts


def torso():
    front = -(H + 0.03)
    parts = [shell("Breast", STEEL, [(0.5, -0.5), (0.51, -0.3), (H + 0.015, 0.02), (H + 0.015, 0.26), (0.49, 0.42), (0.34, 0.5)]),
             lame("Plackart", 0.02, -0.52, H + 0.005, H + 0.025), border("PlackartEdge", 0.0, H + 0.02, 0.03),
             lame("GorgetLow", 0.56, 0.44, 0.3, 0.4), lame("GorgetHigh", 0.68, 0.54, 0.27, 0.33), border("Neck", 0.68, 0.275, 0.03),
             flute("Keel", [(0, front, -0.02), (0, front - 0.02, 0.2), (0, front + 0.03, 0.42)])]
    for i, x in enumerate((-0.4, -0.28, -0.15, 0.15, 0.28, 0.4)):  # flutes fan from the waist to the shoulders
        parts.append(flute(f"Flute{i}", [(x * 0.25, front + 0.005, 0.03), (x * 0.7, front, 0.22), (x, front + 0.03, 0.42)]))
    for i, x in enumerate((-0.2, -0.1, 0.1, 0.2)):  # and down the plackart
        parts.append(flute(f"Low{i}", [(x * 0.3, front - 0.01, -0.04), (x, front - 0.015, -0.46)]))
    for i, x in enumerate((-0.43, 0.43)):  # besagews guard the armpits
        disc = forge.lathe(f"Besagew{i}", GILT, [(0, 0.035), (0.05, 0.02), (0.085, 0.0), (0, -0.01)], 10)
        parts.append(forge.place(disc, at=(x, front + 0.01, 0.3), rot=(90, 0, 0), scale=(0.6, 1, 1)))
    return parts


def skirt():
    front = -(H + 0.06)
    parts = [shell("Belt", STRAP, [(H - 0.01, 0.2), (H + 0.015, 0.22), (H + 0.015, 0.46), (H - 0.01, 0.48)]),
             lame("Fauld1", 0.22, -0.2, H + 0.01, H + 0.025), lame("Fauld2", -0.12, -0.55, H + 0.02, H + 0.035),
             lame("Fauld3", -0.47, -0.9, H + 0.03, H + 0.05), border("FauldEdge", -0.88, H + 0.045, 0.04),
             shell("MailSkirt", "Mail", [(H + 0.0, -0.8), (H + 0.02, -0.9), (H + 0.035, -1.9), (H + 0.0, -1.9)]),
             shell("Sash", "Cloth#8A3A3A", [(H + 0.01, 0.28), (H + 0.025, 0.3), (H + 0.025, 0.4), (H + 0.01, 0.42)])]
    plate = [(-0.13, -0.01), (0.13, -0.01), (0.13, 0.01), (-0.13, 0.01)]
    for i, x in enumerate((-0.25, 0.25)):  # tassets hang over the thighs and end in a point
        parts.append(forge.sweep(f"Tasset{i}", STEEL, plate, [(x, front, -0.8), (x, front - 0.01, -1.4), (x, front - 0.005, -2.0), (x, front + 0.01, -2.4)],
                                 [(0.9, 1), (1, 1), (0.8, 1), (0.1, 1)], side=(1, 0, 0)))
        parts.append(flute(f"TassetFlute{i}", [(x, front - 0.012, -0.85), (x, front - 0.022, -1.5), (x, front - 0.01, -2.3)]))
    return parts


def pauldron():
    parts = [shell("Cap", STEEL, [(0.2, 0.6), (0.44, 0.57), (H + 0.04, 0.46), (H + 0.055, 0.34), (H + 0.03, 0.32)]),
             lame("Lame1", 0.36, 0.16, H + 0.04, H + 0.05), lame("Lame2", 0.2, 0.0, H + 0.03, H + 0.04),
             lame("Lame3", 0.04, -0.16, H + 0.02, H + 0.03), border("Edge", -0.15, H + 0.025, 0.03),
             shell("Rerebrace", STEEL, [(H - 0.03, -0.52), (H, -0.5), (H, -0.1), (H - 0.03, -0.08)]),
             flute("Comb", [(0, -H - 0.03, 0.4), (0, -0.3, 0.585), (0, 0.3, 0.585), (0, H + 0.03, 0.4)], out=(0, 0, 1))]
    return parts


def bracer():
    parts = [shell("Vambrace", STEEL, [(H - 0.04, -0.5), (H - 0.03, -0.3), (H + 0.005, 0.25), (H - 0.01, 0.5)]),
             border("Wrist", -0.48, H - 0.03, 0.04), flute("Ridge", [(0, H - 0.02, -0.45), (0, H + 0.015, 0.0), (0, H + 0.015, 0.4)], out=(0, 1, 0))]
    return parts + cop("Couter", (0, H + 0.02, 0.5), 0.2, "back", wing=0.15)


def glove():
    return [shell("Hand", STEEL, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            lame("Knuckle1", -0.05, -0.3, H + 0.01, H + 0.02), lame("Knuckle2", 0.2, -0.08, H + 0.015, H + 0.025),
            shell("Cuff", STEEL, [(H - 0.03, 0.4), (H + 0.01, 0.6), (H + 0.02, 1.2), (H + 0.045, 1.8), (H + 0.02, 1.8), (H - 0.04, 0.6)]),
            border("CuffEdge", 1.77, H + 0.04, 0.1), flute("CuffFlute", [(0, H + 0.02, 0.7), (0, H + 0.05, 1.7)], out=(0, 1, 0))]


def thigh():
    return [shell("Cuisse", STEEL, [(H - 0.04, -0.5), (H - 0.02, -0.2), (H + 0.005, 0.3), (H - 0.01, 0.5)]),
            flute("Ridge", [(0, -H + 0.03, -0.46), (0, -H - 0.02, 0.0), (0, -H - 0.02, 0.44)]), border("Top", 0.47, H - 0.01, 0.04)]


def greave():
    parts = [shell("Greave", STEEL, [(H - 0.06, -0.5), (H - 0.03, -0.25), (H + 0.01, 0.2), (H - 0.02, 0.5)]),
             flute("Ridge", [(0, -H + 0.05, -0.46), (0, -H - 0.02, 0.1), (0, -H, 0.4)]), border("Ankle", -0.47, H - 0.05, 0.04)]
    return parts + cop("Poleyn", (0, -H - 0.01, 0.5), 0.22, "front", wing=0.15)


def boot():
    """A sabaton of overlapping lames, drawn out to the pointed Gothic toe."""
    arch = [(-H, -0.5), (H, -0.5), (H, 0.2), (H * 0.6, 0.55), (-H * 0.6, 0.55), (-H, 0.2)]
    parts = [forge.sweep("Heel", STEEL, arch, [(0, 0.58, 0), (0, 0.1, 0)], side=(1, 0, 0))]
    stations = [(0.14, 1.03, 0.0), (-0.16, 0.98, -0.04), (-0.44, 0.9, -0.1), (-0.72, 0.76, -0.17)]
    for i, (y, s, drop) in enumerate(stations):
        parts.append(forge.sweep(f"Lame{i}", STEEL, arch, [(0, y, drop), (0, y - 0.34, drop - 0.04)], [(s, s), (s * 0.94, s * 0.9)], side=(1, 0, 0)))
    parts.append(forge.sweep("Toe", STEEL, arch, [(0, -1.0, -0.2), (0, -1.2, -0.26), (0, -1.42, -0.33)], [(0.7, 0.62), (0.42, 0.4), (0, 0)], side=(1, 0, 0)))
    parts.append(forge.sweep("Sole", STRAP, [(-H, -0.58), (H, -0.58), (H, -0.5), (-H, -0.5)], [(0, 0.58, 0), (0, -0.9, 0)], [(1, 1), (0.75, 1)], side=(1, 0, 0)))
    return parts


R = 0.57  # sallet radius around a unit head: close to the skull
FACE = 58


def sallet():
    """Sallet with a long tail and a visor; the bevor guards chin and throat."""
    visor = STEEL + "@Visor"
    skull = forge.lathe("Skull", STEEL, [(R, 0.06), (R * 0.98, 0.22), (R * 0.86, 0.42), (R * 0.6, 0.6), (R * 0.28, 0.7), (0, 0.73)], 20)
    brim = [(-0.3, 0.07), (0.08, -0.035), (0.08, 0.0), (-0.3, 0.105)]  # sweeps outwards as it falls
    tail = forge.arc("Tail", STEEL, R, FACE, 360 - FACE, brim, 16, flare=[1.0, 1.0, 1.0, 1.05, 1.15, 1.35, 1.6, 1.8, 1.9, 1.8, 1.6, 1.35, 1.15, 1.05, 1.0, 1.0, 1.0])
    comb = forge.sweep("Comb", STEEL, RIDGE, [(0, R * math.sin(a) * 0.98, 0.08 + 0.66 * math.cos(a)) for a in (math.radians(d) for d in (-70, -40, -10, 20, 50, 80))],
                       [(0.6, 0.6), (1, 1.4), (1, 1.6), (1, 1.6), (1, 1.2), (0.6, 0.6)], side=(1, 0, 0))
    parts = [skull, tail, comb, forge.lathe("Brow", GILT, [(R - 0.02, 0.03), (R + 0.012, 0.045), (R + 0.012, 0.1), (R - 0.02, 0.115)], 20)]
    wall = lambda name, a0, a1, z0, z1, r: forge.arc(name, visor, r, a0, a1, [(z0, -0.035), (z1, -0.035), (z1, 0.0), (z0, 0.0)], 12)
    parts += [wall("VisorBrow", -FACE - 4, FACE + 4, -0.02, 0.1, R + 0.035), wall("VisorFace", -FACE - 4, FACE + 4, -0.34, -0.09, R + 0.035),
              forge.arc("VisorCheekL", visor, R + 0.035, -FACE - 4, -FACE + 8, [(-0.1, -0.035), (-0.01, -0.035), (-0.01, 0.0), (-0.1, 0.0)], 2),
              forge.arc("VisorCheekR", visor, R + 0.035, FACE - 8, FACE + 4, [(-0.1, -0.035), (-0.01, -0.035), (-0.01, 0.0), (-0.1, 0.0)], 2),
              flute("VisorKeel", [(0, -(R + 0.035), -0.33), (0, -(R + 0.08), -0.2), (0, -(R + 0.04), -0.09)], visor)]
    for i, x in enumerate((-1, 1)):
        pivot = forge.lathe(f"Pivot{i}", GILT + "@Visor", [(0, -0.02), (0.05, -0.012), (0.05, 0.012), (0, 0.02)], 8)
        a = math.radians(FACE + 1)
        parts.append(forge.place(pivot, at=(x * (R + 0.04) * math.sin(a), -(R + 0.04) * math.cos(a), 0.04), rot=(0, 90, 0)))
    bevor = [(-0.86, 0.12), (-0.36, -0.035), (-0.36, 0.0), (-0.86, 0.155)]
    parts.append(forge.arc("Bevor", STEEL, R - 0.03, -80, 80, bevor, 12, flare=[0.75, 0.85, 0.95, 1, 1, 1, 1, 1, 1, 1, 0.95, 0.85, 0.75]))
    parts.append(forge.arc("BevorEdge", GILT, R - 0.02, -78, 78, [(-0.4, -0.02), (-0.35, -0.02), (-0.35, 0.012), (-0.4, 0.012)], 12))
    return parts


ITEMS = {"GothicTorso": torso, "GothicSkirt": skirt, "GothicPauldron": pauldron, "GothicBracer": bracer, "GothicGlove": glove,
         "GothicThigh": thigh, "GothicGreave": greave, "GothicBoot": boot, "GothicSallet": sallet}
UNIT_OF = {"GothicTorso": "UpperTorso", "GothicSkirt": "LowerTorso", "GothicPauldron": "UpperArm", "GothicBracer": "LowerArm",
           "GothicGlove": "Hand", "GothicThigh": "UpperLeg", "GothicGreave": "LowerLeg", "GothicBoot": "Foot", "GothicSallet": "Head"}
HINGES = {"GothicSallet": {"piece": "Visor", "pivot": (0, 0, 0.04), "axis": "X", "open": -65}}
MAP_SIZE = {name: 256 for name in ITEMS if name not in ("GothicTorso", "GothicSallet")}
