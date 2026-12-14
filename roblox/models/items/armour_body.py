"""Body armour: torso, arms, hands, legs and feet in cloth, leather, mail and plate.

Purpose: every piece is modelled around a unit body part (a 1 x 1 x 1 box at
the origin, front towards -Y), so the game sizes the mesh from the wearer's own
part and one model fits every race. A set is the same shapes in another family.
Dependencies: forge.py. Public API: ITEMS, UNIT_OF.
"""
from __future__ import annotations

import forge

STYLES = {  # style -> (main family, trim family)
    "Cloth": ("Cloth", "Leather"), "Leather": ("Leather", "Brass"),
    "Mail": ("Mail", "Leather"), "Plate": ("Metal", "Brass"),
}
OVER = 0.56  # half width of a shell around a unit part: a little proud of the body


BOXY = 14.0  # R15 limbs are square boxes, so the plates are square with a small chamfered corner


def tube(name: str, family: str, profile: list[tuple[float, float]], squash: float = 1.0, segments: int = 16):
    """A shell around a unit part. The part is already 1 x 1 x 1 here, so no
    squash is needed for a wide torso: the game's sizing stretches it."""
    return forge.lathe(name, family, profile, 16, square=BOXY)


def torso(main: str, trim: str, plate: bool):
    """Chest piece around the UpperTorso: breast, collar, hem."""
    body = tube("Breast", main, [(OVER * 0.92, -0.52), (OVER, -0.3), (OVER * 1.06, 0.1), (OVER * 1.02, 0.36), (OVER * 0.72, 0.5), (OVER * 0.5, 0.52)], squash=0.62, segments=14)
    parts = [body, tube("Hem", trim, [(OVER * 0.9, -0.56), (OVER * 0.98, -0.54), (OVER * 0.98, -0.46), (OVER * 0.9, -0.44)], squash=0.62, segments=14),
             tube("Collar", trim, [(OVER * 0.48, 0.48), (OVER * 0.56, 0.5), (OVER * 0.56, 0.58), (OVER * 0.48, 0.6)], squash=0.7)]
    if plate:  # a keel down the breastplate
        parts.append(forge.sweep("Keel", main, [(-0.03, -0.02), (0.03, -0.02), (0.012, 0.03), (-0.012, 0.03)],
                                 [(0, -OVER * 0.64, -0.4), (0, -OVER * 0.7, 0.0), (0, -OVER * 0.64, 0.38)], side=(1, 0, 0)))
    return parts


def skirt(main: str, trim: str, plate: bool):
    """Around the LowerTorso: belt line and a skirt over the thighs."""
    parts = [tube("Skirt", main, [(OVER * 0.95, 0.5), (OVER * 1.0, 0.2), (OVER * 1.12, -0.5), (OVER * 1.16, -0.9), (OVER * 1.1, -0.9)], squash=0.62, segments=14),
             tube("Belt", trim, [(OVER * 0.97, 0.22), (OVER * 1.06, 0.24), (OVER * 1.06, 0.44), (OVER * 0.97, 0.46)], squash=0.62, segments=14)]
    return parts


def pauldron(main: str, trim: str, plate: bool):
    """Sits on the UpperArm: a shoulder cap and a sleeve."""
    parts = [tube("Sleeve", main, [(OVER * 0.95, -0.5), (OVER, 0.0), (OVER * 0.98, 0.42), (OVER * 0.6, 0.52)], segments=10)]
    if plate:
        for i, (z, r) in enumerate(((0.36, 1.22), (0.16, 1.14), (-0.02, 1.08))):  # three lames
            parts.append(tube(f"Lame{i}", main, [(OVER * r * 0.7, z + 0.2), (OVER * r, z + 0.08), (OVER * r, z - 0.06), (OVER * r * 0.94, z - 0.08)], segments=10))
    else:
        parts.append(tube("Cuff", trim, [(OVER * 0.94, -0.54), (OVER * 1.03, -0.52), (OVER * 1.03, -0.44), (OVER * 0.94, -0.42)], segments=10))
    return parts


def bracer(main: str, trim: str, plate: bool):
    """Around the LowerArm."""
    return [tube("Bracer", main, [(OVER * 0.9, -0.5), (OVER * 0.95, -0.2), (OVER * 1.05, 0.3), (OVER * 1.0, 0.5)], segments=10),
            tube("Wrist", trim, [(OVER * 0.9, -0.54), (OVER * 0.99, -0.52), (OVER * 0.99, -0.42), (OVER * 0.9, -0.4)], segments=10)]


def glove(main: str, trim: str, plate: bool):
    """Around the Hand: a cuff and a mitten or plated back."""
    parts = [tube("Hand", main, [(OVER * 0.6, -0.56), (OVER * 0.98, -0.4), (OVER * 1.02, 0.1), (OVER * 0.95, 0.5)], squash=0.8, segments=10),
             tube("Cuff", trim if not plate else main, [(OVER * 1.0, 0.3), (OVER * 1.22, 0.62), (OVER * 1.16, 0.62), (OVER * 0.96, 0.36)], segments=10)]
    return parts


def thigh(main: str, trim: str, plate: bool):
    return [tube("Thigh", main, [(OVER * 0.9, -0.5), (OVER * 0.98, -0.2), (OVER * 1.04, 0.3), (OVER * 1.0, 0.5)], segments=10)]


def greave(main: str, trim: str, plate: bool):
    """Around the LowerLeg, with a knee cop on plate and mail."""
    parts = [tube("Shin", main, [(OVER * 0.88, -0.5), (OVER * 0.96, -0.1), (OVER * 1.04, 0.3), (OVER * 0.98, 0.5)], segments=10)]
    if plate:
        knee = forge.lathe("Knee", main, [(0, -0.16), (0.2, -0.12), (0.26, 0), (0.2, 0.12), (0, 0.16)], 10)
        parts.append(forge.place(knee, at=(0, -OVER * 0.9, 0.5), rot=(90, 0, 0)))
    else:
        parts.append(tube("Garter", trim, [(OVER * 0.96, 0.36), (OVER * 1.05, 0.38), (OVER * 1.05, 0.46), (OVER * 0.96, 0.48)], segments=10))
    return parts


def boot(main: str, trim: str, plate: bool):
    """Around the Foot: sole, upper and toe."""
    upper = forge.sweep("Upper", main, [(-OVER, -0.42), (OVER, -0.42), (OVER * 0.9, 0.5), (-OVER * 0.9, 0.5)],
                        [(0, 0.56, 0), (0, 0.2, 0), (0, -0.4, -0.084), (0, -0.78, -0.23)], [(0.9, 1), (1, 1), (0.95, 0.8), (0.6, 0.45)], side=(1, 0, 0))
    sole = forge.sweep("Sole", "Leather", [(-OVER * 1.03, -0.56), (OVER * 1.03, -0.56), (OVER * 1.03, -0.42), (-OVER * 1.03, -0.42)],
                       [(0, 0.58, 0), (0, -0.4, 0), (0, -0.8, 0)], [(0.9, 1), (1, 1), (0.65, 1)], side=(1, 0, 0))
    return [upper, sole, tube("Top", trim, [(OVER * 0.84, 0.44), (OVER * 0.95, 0.46), (OVER * 0.95, 0.56), (OVER * 0.84, 0.58)], squash=1.0, segments=10)]


PIECES = {"Torso": (torso, "UpperTorso"), "Skirt": (skirt, "LowerTorso"), "Pauldron": (pauldron, "UpperArm"),
          "Bracer": (bracer, "LowerArm"), "Glove": (glove, "Hand"), "Thigh": (thigh, "UpperLeg"),
          "Greave": (greave, "LowerLeg"), "Boot": (boot, "Foot")}

ITEMS, UNIT_OF = {}, {}
for style, (main, trim) in STYLES.items():
    for piece, (builder, body_part) in PIECES.items():
        ITEMS[style + piece] = (lambda b=builder, m=main, t=trim, s=style: b(m, t, s == "Plate"))
        UNIT_OF[style + piece] = body_part
MAP_SIZE = {name: 256 for name in ITEMS}  # eight pieces a set: small maps keep a full kit near one 512 set
