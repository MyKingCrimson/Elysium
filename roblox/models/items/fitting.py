"""Keeps worn armour out of the body parts it is not strapped to.

Purpose: a piece is modelled around one unit body part, but R15 parts touch
(the head sits straight on the torso, the arms against its sides), so a collar,
an aventail or a breastplate's side would show through the neighbouring part.
fit() places the piece on the reference Human (mannequin.BODY), moves every
vertex that ends up inside another part out through that part's nearest face,
and returns the piece to unit space. Run on every armour builder via wrap().
Dependencies: bpy (vertex access), mannequin.BODY layout (copied here to avoid an import cycle).
Public API: fit(parts, part), wrap(items, unit_of).
"""
from __future__ import annotations

import bpy

# R15 Human: (width, depth, height) in studs and centre (x, z); sides mirrored. Same as mannequin.BODY.
BODY = {
    "Head": ((1.2, 1.2, 1.2), (0, 5.3)), "UpperTorso": ((2.0, 1.0, 1.6), (0, 3.9)), "LowerTorso": ((2.0, 1.0, 0.4), (0, 2.9)),
    "UpperArm": ((1.0, 1.0, 1.2), (1.5, 4.1)), "LowerArm": ((1.0, 1.0, 1.05), (1.5, 2.97)), "Hand": ((1.0, 1.0, 0.3), (1.5, 2.3)),
    "UpperLeg": ((1.0, 1.0, 1.2), (0.5, 2.1)), "LowerLeg": ((1.0, 1.0, 1.2), (0.5, 0.9)), "Foot": ((1.0, 1.0, 0.3), (0.5, 0.15)),
}
SIDED = {"UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot"}
CLEAR = 0.02  # studs left between the armour and a neighbouring part's surface
# Parts that swing past each other in motion, so their touching at rest is not worth a dent
# (a hand passes the thigh, a shin passes the other shin).
IGNORE = {("Hand", "UpperLeg"), ("Hand", "LowerTorso"), ("LowerArm", "LowerTorso"), ("LowerArm", "UpperLeg"),
          ("UpperLeg", "UpperLeg"), ("LowerLeg", "LowerLeg"), ("Foot", "Foot")}


def _neighbours(part: str):
    for other, (size, (px, pz)) in BODY.items():
        for side in ((-1, 1) if other in SIDED else (1,)):
            if other == part and (side == 1 or other not in SIDED):
                continue  # its own part (the right-hand copy is the modelled one)
            if (part, other) in IGNORE:
                continue
            yield (px * side, 0.0, pz), size


def fit(parts: list, part: str) -> list:
    size, (px, pz) = BODY[part]
    origin = (px, 0.0, pz)
    boxes = list(_neighbours(part))
    for obj in parts:
        bpy.context.view_layer.update()
        m, inv = obj.matrix_world, obj.matrix_world.inverted()
        for v in obj.data.vertices:
            w = m @ v.co
            p = [w.x * size[0] + origin[0], w.y * size[1], w.z * size[2] + origin[2]]
            moved = False
            for centre, bsize in boxes:
                depth = [bsize[i] / 2 + CLEAR - abs(p[i] - centre[i]) for i in range(3)]
                if min(depth) <= 0:
                    continue
                axis = min(range(3), key=lambda i: depth[i])  # out through the nearest face
                p[axis] = centre[axis] + (bsize[axis] / 2 + CLEAR) * (1 if p[axis] >= centre[axis] else -1)
                moved = True
            if moved:
                w.x, w.y, w.z = (p[0] - origin[0]) / size[0], p[1] / size[1], (p[2] - origin[2]) / size[2]
                v.co = inv @ w
    return parts


def wrap(items: dict, unit_of: dict) -> dict:
    """Every builder in `items` returns fitted parts."""
    return {name: (lambda b=builder, part=unit_of[name]: fit(b(), part)) for name, builder in items.items()}
