"""Head armour: plate helm with a visor, nasal helm, mail coif, leather hood.

Purpose: helmets modelled around a unit head (a 1 x 1 x 1 box at the origin,
face towards -Y), so the game sizes each mesh from the wearer's own Head part
and one model fits every race. Moving pieces are separate meshes with a hinge.
Dependencies: forge.py. Public API: ITEMS, UNIT_OF, HINGES.
"""
from __future__ import annotations

import math

import forge

R = 0.6  # shell radius around a unit head
FACE = 52  # half angle of the face opening, degrees
WALL = 0.035


def skull(family: str, brow: float = 0.1, top: float = 0.66, point: float = 0.0):
    profile = [(R, brow), (R * 0.97, brow + 0.18), (R * 0.84, brow + 0.36), (R * 0.6, top - 0.1 + point * 0.4),
               (R * 0.28, top - 0.02 + point * 0.8), (0, top + point)]
    return forge.lathe("Skull", family, profile, 20)


def wall(name: str, family: str, a0: float, a1: float, z0: float, z1: float, radius: float = R, segments: int = 12, flare=None):
    section = [(z0, -WALL), (z1, -WALL), (z1, 0.0), (z0, 0.0)]
    return forge.arc(name, family, radius, a0, a1, section, segments, flare)


def band(name: str, family: str, z: float, height: float = 0.09, radius: float = R + 0.012):
    return forge.lathe(name, family, [(radius - 0.03, z - height / 2 - 0.01), (radius, z - height / 2), (radius, z + height / 2), (radius - 0.03, z + height / 2 + 0.01)], 20)


def plate_helm():
    """Closed helm. The visor swings up on the temples; open, it shows the face."""
    visor = "Metal@Visor"
    parts = [skull("Metal"), wall("Back", "Metal", FACE, 360 - FACE, -0.56, 0.12, segments=16),
             band("Brow", "Brass", 0.12), band("Rim", "Brass", -0.54, 0.06, R + 0.006)]
    upper = wall("VisorBrow", visor, -FACE - 4, FACE + 4, 0.0, 0.11, R + 0.03)
    lower = wall("VisorFace", visor, -FACE - 4, FACE + 4, -0.5, -0.07, R + 0.03)
    parts += [upper, lower]
    for i, a in enumerate((-FACE - 4, FACE - 6)):
        parts.append(wall(f"VisorCheek{i}", visor, a, a + 10, -0.08, 0.01, R + 0.03, segments=2))
    snout = forge.sweep("VisorRidge", visor, [(-0.025, -0.02), (0.025, -0.02), (0.025, 0.02), (-0.025, 0.02)],
                        [(0, -(R + 0.04), -0.5), (0, -(R + 0.1), -0.3), (0, -(R + 0.04), -0.07)], side=(1, 0, 0))
    parts.append(snout)
    for i, x in enumerate((-1, 1)):
        pivot = forge.lathe(f"Pivot{i}", "Brass@Visor", [(0, -0.02), (0.05, -0.012), (0.05, 0.012), (0, 0.02)], 8)
        parts.append(forge.place(pivot, at=(x * (R + 0.035) * math.sin(math.radians(FACE + 2)), -(R + 0.035) * math.cos(math.radians(FACE + 2)), 0.06), rot=(0, 90, 0)))
    crest = forge.sweep("Crest", "Cloth#8A3A3A", [(-0.035, -0.09), (0.035, -0.09), (0.02, 0.09), (-0.02, 0.09)],
                        [(0, R * 0.95 * math.sin(a), 0.1 + 0.58 * math.cos(a)) for a in (math.radians(d) for d in (-50, -25, 0, 25, 50, 75))],
                        [(1, 0.4), (1, 0.9), (1, 1), (1, 1), (1, 0.8), (1, 0.3)], side=(1, 0, 0))
    return parts + [crest]


def nasal_helm():
    parts = [skull("Metal", brow=0.0, top=0.7, point=0.04), band("Brow", "Iron", 0.02, 0.12)]
    strap = [(-0.04, -0.012), (0.04, -0.012), (0.04, 0.012), (-0.04, 0.012)]
    ribs = [(R, 0.0), (R * 0.97, 0.18), (R * 0.84, 0.36), (R * 0.6, 0.616), (R * 0.28, 0.712), (0, 0.75)]
    for i in range(4):
        rib = forge.sweep(f"Rib{i}", "Iron", strap, [(0, -(r + 0.01), z) for r, z in ribs], side=(1, 0, 0))
        parts.append(forge.place(rib, rot=(0, 0, 45 + 90 * i)))
    parts.append(forge.sweep("Nasal", "Iron", [(-0.045, -0.014), (0.045, -0.014), (0.045, 0.014), (-0.045, 0.014)],
                             [(0, -(R + 0.02), 0.06), (0, -(R + 0.035), -0.12), (0, -(R + 0.03), -0.36)], [(1, 1), (0.9, 1), (1.3, 0.9)], side=(1, 0, 0)))
    for i in range(10):
        a = math.radians(18 + 36 * i)
        rivet = forge.lathe(f"Rivet{i}", "Brass", [(0, -0.018), (0.025, -0.006), (0.025, 0.006), (0, 0.018)], 6)
        parts.append(forge.place(rivet, at=((R + 0.012) * math.cos(a), (R + 0.012) * math.sin(a), 0.02), rot=(0, 90, math.degrees(a))))
    return parts


def soft_cap(family: str, trim: str, mantle: bool, point: float):
    parts = [skull(family, brow=0.16, top=0.62, point=point), wall("Back", family, FACE, 360 - FACE, -0.52, 0.18, segments=16),
             wall("Edge", trim, FACE - 3, FACE + 5, -0.52, 0.18, R + 0.01, segments=2),
             wall("Edge2", trim, 360 - FACE - 5, 360 - FACE + 3, -0.52, 0.18, R + 0.01, segments=2),
             wall("BrowEdge", trim, -FACE, FACE, 0.14, 0.2, R + 0.01)]
    if mantle:  # falls to the shoulders
        parts.append(forge.lathe("Mantle", family, [(R - 0.03, -0.5), (R + 0.02, -0.52), (R + 0.2, -0.78), (R + 0.24, -0.9), (R + 0.2, -0.9), (R - 0.03, -0.6)], 20))
    return parts


def mail_coif():
    return soft_cap("Mail", "Cloth#4A3A2C", mantle=True, point=0.0)


def leather_hood():
    return soft_cap("Leather", "Leather", mantle=True, point=0.1)


ITEMS = {"PlateHelm": plate_helm, "NasalHelm": nasal_helm, "MailCoif": mail_coif, "LeatherHood": leather_hood}
UNIT_OF = {name: "Head" for name in ITEMS}  # body part whose size scales the mesh
HINGES = {"PlateHelm": {"piece": "Visor", "pivot": (0, 0, 0.06), "axis": "X", "open": -70}}
