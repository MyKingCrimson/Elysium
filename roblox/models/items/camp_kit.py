"""Lumengard's shared camp kit: tent, supply wagon, crane, scaffold, stacks, fire basket, weapon rack, banner.

Purpose: one set for all six camps. In studs, standing on z = 0, front = -Y (a person is 5.4 tall).
Cloth that carries a faith's colour is its own pale mesh, <Model>_Trim: the game tints it through SurfaceAppearance.Color.
Moving pieces are meshes of their own: WagonWheel is separate (see WAGON), <Wagon>_Shaft turns with the front axle, <PostCrane>_Load swings.
Dependencies: sculpt.py, forge.py, workplaces.py (building blocks, crate). Public API: ITEMS, MAP_SIZE, WORKSHOP, WAGON, FLAME, SCAFFOLD_STEP.
"""
from __future__ import annotations

import math

import numpy as np

import sculpt as S
import workplaces as W
from workplaces import IRON, IRON_DARK, OAK, OAK_DARK, OAK_DARK_UP, OAK_PALE, OAK_UP, box, fine_box, moved, planks, pole

WORKSHOP = S

CANVAS, CANVAS_WORN, CANVAS_PATCH = "Cloth#D9D0BE~s0.5", "Cloth#A79C88~s0.5", "Cloth#BFAF93~s0.8"
TRIM, TRIM_WORN = "Cloth#FFFFFF~s0.5@Trim", "Cloth#C6C6C6~s0.5@Trim"
ROPE = "Leather#C9AE7E~s3"
ASH = "Timber#E2C9A4~s0.9~g"
BLADE = "Steel#C2C0BC~r0.6~h0.2"

# Where the loose pieces go, for the map and for whoever harnesses the horses (studs, model space: right, back, up).
WAGON = {"wheels": {"rear": ((3.35, 3.7, 2.2), 1.1), "front": ((3.35, -3.9, 1.7), 0.85)},  # hub centre (mirrored on the left), scale of WagonWheel
         "shaft_pivot": (0, -3.9, 1.7), "hitch": (0, -16.0, 2.9), "horse_middle": ((2.0, -11.0), (-2.0, -11.0)), "driver": (0, -5.0, 5.15), "load_floor": 3.2}
FLAME = (0, 0, 3.75)  # the fire basket's flame
SCAFFOLD_STEP = 9.0  # one bay stands on the next


def rope(points, radius: float = 0.05, family: str = ROPE, name: str = "Rope") -> list:
    return S.bar(name, family, points, [(radius, radius)] * len(points), segs=4, side=(0.3, 0.9, 0.2), twist=len(points) * 1.5)


def hanging(a, b, sag: float, count: int = 5) -> list:
    a, b = np.array(a, float), np.array(b, float)
    return [tuple(a + (b - a) * t - np.array([0, 0, sag * 4 * t * (1 - t)])) for t in np.linspace(0, 1, count)]


def lashing(at, radius: float, axis=(0, 0, 0)) -> list:
    """Rope wound round a joint."""
    return S.turned("Lashing", ROPE, [(radius * 0.6, -0.2), (radius, -0.2), (radius * 1.1, 0), (radius, 0.2), (radius * 0.6, 0.2)], 7, at=at, rot=axis,
                    fine_profile=[(radius * 0.6, -0.2)] + [(radius * (1 + 0.07 * abs(math.sin(k * 0.7))), -0.2 + 0.4 * k / 24) for k in range(25)] + [(radius * 0.6, 0.2)])


def barrel(at=(0, 0, 0), rot=(0, 0, 0), high: float = 2.9, wide: float = 1.02) -> list:
    belly = [(0, 0), (0.82, 0), (0.93, 0.2), (1.0, 0.5), (0.93, 0.8), (0.82, 1.0), (0.74, 1.0), (0.72, 0.96), (0, 0.96)]
    parts = [S.turned("Staves", OAK_DARK_UP, [(r * wide, z * high) for r, z in belly], 12)]
    for z, r in ((0.09, 0.885), (0.3, 0.975), (0.7, 0.975), (0.91, 0.885)):
        parts.append(S.detail(S.lathe("Hoop", IRON, [(r * wide - 0.05, z * high - 0.09), (r * wide + 0.035, z * high - 0.09), (r * wide + 0.035, z * high + 0.09), (r * wide - 0.05, z * high + 0.09)], 40)))
    parts += [fine_box("Timber#3A2C20", (0.985 * wide * math.cos(a), 0.985 * wide * math.sin(a), high / 2), (0.03, 0.012, high * 0.2), (0, 0, math.degrees(a))) for a in np.arange(12) * math.pi / 6]
    return moved(parts, at, rot)


def sack(at, rot=(0, 0, 0), half=(1.0, 0.68, 0.42), seed: int = 0) -> list:
    """A filled grain sack lying down, its mouth sewn shut."""
    def surf(u, v):
        a, b = np.pi * (np.clip(u, 1e-3, 1 - 1e-3) - 0.5), -2 * np.pi * v
        c, s = np.cos(b), np.sin(b)
        rim = np.cos(a) ** 0.55
        x = half[0] * np.sin(a) * (1 + 0.1 * np.abs(s) * np.abs(np.sin(a)) ** 6)
        y = half[1] * rim * np.sign(s) * np.abs(s) ** 0.8
        z = half[2] * rim * np.sign(c) * np.abs(c) ** 0.75
        return x, y + 0.03 * np.sin(5 * x + seed), z + 0.05 * np.sin(3 * x + 2 * y + seed) - 0.05 * np.cos(9 * y) * np.abs(np.sin(a)) ** 4
    return moved([S.skin("Sack", "Cloth#C7AE86~s1.4", surf, np.linspace(0, 1, 7), np.linspace(0, 1, 9))], at, rot)


# --------------------------------------------------------------------------
# The ridge tent: 14 wide, 20 long, 11.5 high
# --------------------------------------------------------------------------
_HALF = np.array([[7.0, 0.12], [6.75, 1.2], [6.55, 2.45], [5.0, 3.95], [3.35, 5.75], [1.7, 8.05], [0.0, 10.95]])  # one side, ground to ridge: the slope sags


def _roof(u, inset: float = 0.0):
    """u 0..1 from the left ground over the ridge to the right ground."""
    along = np.linspace(0, 0.5, len(_HALF))
    k = np.minimum(u, 1 - u)
    return np.sign(u - 0.5) * (np.interp(k, along, _HALF[:, 0]) - inset), np.interp(k, along, _HALF[:, 1]) - inset * 0.8


def _roof_x(z):
    return np.interp(z, _HALF[:, 1], _HALF[:, 0])


def tent():
    def sheet(u, v, lift=0.0):
        x, z = _roof(u)
        slope = np.clip((np.minimum(u, 1 - u) - 0.16) / 0.34, 0, 1)
        belly = np.sin(np.pi * slope) * 0.32 * np.abs(np.sin(2 * np.pi * v)) ** 1.5  # hangs between the ridge's ends and the middle seam
        ridge = 0.3 * np.sin(np.pi * v) * slope ** 2
        folds = 0.05 * np.sin(26 * v + 5 * u) * np.sin(np.pi * slope) + 0.09 * np.sin(np.pi * v * 14) * (1 - np.clip(np.minimum(u, 1 - u) / 0.16, 0, 1))
        return x + np.sign(x) * (folds * 0.6 + lift), -9.5 + 19 * v, z - belly - ridge + folds * 0.5 + lift

    seams = lambda u, v: np.where((np.abs((v * 6 + 0.5) % 1 - 0.5) < 0.012) | (np.abs(np.minimum(u, 1 - u) - 0.165) < 0.006) | (np.minimum(u, 1 - u) < 0.02), 1,
                                  np.where((np.abs(u - 0.31) < 0.045) & (np.abs(v - 0.62) < 0.06), 2, 0))
    across = np.concatenate([np.linspace(0, 0.5, 7), np.linspace(0.5, 1, 7)[1:]])
    parts = [S.skin("Roof", CANVAS, sheet, across, np.linspace(0, 1, 7), 0.07, families=[CANVAS, CANVAS_WORN, CANVAS_PATCH], region=seams,
                    relief=lambda u, v: 0.025 * (np.abs((v * 6 + 0.5) % 1 - 0.5) < 0.02), fine=(200, 200))]

    def flap(side):
        def surf(u, v):  # u down from the top, v left to right
            z = 10.75 * (1 - u) + 0.1
            edge = _roof_x(z) - 0.12
            tied = np.interp(z, [0.1, 2.2, 3.6, 7.0, 10.8], [3.6, 4.05, 4.5, 1.5, 0.05])  # drawn aside and tied at chest height
            inner = np.minimum(tied, edge - 0.02)
            w = v if side > 0 else 1 - v
            x = inner + (edge - inner) * w
            gather = np.clip(1.3 - np.abs(z - 3.4) / 4, 0.15, 1)
            y = -9.42 - 0.17 * np.sin(w * 11) * gather * (1 - w) - 0.35 * (1 - w) * np.clip(1 - z / 11, 0, 1)
            return side * x, y, z
        return surf
    for side in (-1, 1):
        parts.append(S.skin("Flap", CANVAS, flap(side), [0, 0.25, 0.45, 0.62, 0.7, 0.82, 1], np.linspace(0, 1, 5), 0.06, families=[CANVAS, CANVAS_WORN], region=lambda u, v: (u > 0.975).astype(int)))
        parts.append(rope([(side * 4.3, -9.75, 3.45), (side * 5.6, -9.62, 3.5)], 0.06))

    def back(u, v):  # u up, v left to right
        z = 0.1 + 10.7 * u
        edge = _roof_x(z) - 0.08
        x = -edge + 2 * edge * v
        return x, 9.35 + 0.12 * np.sin(x * 1.7) * (1 - u) + 0.05 * np.sin(6 * x), z * np.ones_like(x)
    parts.append(S.skin("Back", CANVAS, back, [0, 0.22, 0.5, 0.75, 1], np.linspace(0, 1, 5), 0.06, families=[CANVAS, CANVAS_WORN], region=lambda u, v: ((np.abs(v - 0.5) < 0.008) | (u < 0.03)).astype(int)))

    for side in (-1, 1):  # the faith's colour: a dagged band under the eaves and a border down the front edge
        def band(u, v, side=side):
            z = 2.62 - u * (1.05 + 0.32 * (1 - np.abs((v * 12) % 1 * 2 - 1)))
            at = np.interp(z, _HALF[:, 1], _HALF[:, 0]) + 0.13 + 0.04 * np.sin(np.pi * v * 14)
            return side * at, (-9.45 + 18.9 * v) * (-side), z
        parts.append(S.skin("Band", TRIM, band, [0, 0.5, 1], np.linspace(0, 1, 25), 0.04, families=[TRIM, TRIM_WORN], region=lambda u, v: (u < 0.07).astype(int)))

        def border(u, v, side=side):
            k = 0.165 + 0.325 * u
            across_u = k if side < 0 else 1 - k
            w = v if side < 0 else 1 - v
            x, y, z = sheet(across_u, 0.035 * w, 0.07)
            return x, y, z
        parts.append(S.skin("Border", TRIM, border, np.linspace(0, 1, 5), [0, 1], 0.03, families=[TRIM, TRIM_WORN], region=lambda u, v: ((v < 0.12) | (v > 0.88)).astype(int)))

    parts += [pole(OAK_DARK, (0, -11.2, 11.02), (0, 10.6, 11.02), 0.17, segs=6), pole(OAK_DARK_UP, (0, -9.75, 0), (0, -9.75, 11.6), 0.19, segs=6), pole(OAK_DARK_UP, (0, 9.6, 0), (0, 9.6, 11.6), 0.19, segs=6),
              lashing((0, -9.75, 11.05), 0.3), lashing((0, 9.6, 11.05), 0.3)]
    for side in (-1, 1):
        for y in (-8.8, 0, 8.8):
            parts += [rope([(side * 6.6, y, 2.5), (side * 8.9, y * 1.05, 0.12)], 0.045), pole(OAK_UP, (side * 8.75, y * 1.05, 0.5), (side * 9.0, y * 1.05, -0.2), 0.1, segs=4)]
    return parts


# --------------------------------------------------------------------------
# The supply wagon: bed 5.6 x 12, floor at 3.2
# --------------------------------------------------------------------------
def wagon():
    parts = [planks((0, 0, 3.1), (2.7, 6.0, 0.1), 7, "y", seed=5)]
    for side in (-1, 1):
        parts += [planks((side * 2.92, 0, 4.12), (5.95, 0.96, 0.09), 3, "x", seed=9 + side, rot=(90 + side * 7, 0, 90)),
                  [S.bar("Stave", OAK_DARK_UP, [(side * 2.86, y, 2.75), (side * 3.14, y, 5.35)], [(0.15, 0.09)] * 2, side=(0, 1, 0)) for y in (-5.6, -2.0, 1.8, 5.6)],
                  box(OAK_DARK, OAK_DARK, (side * 2.35, 0, 2.86), (0.2, 6.1, 0.16))]
        parts += [S.stud((side * (3.05 + 0.05 * (z - 4)), y, z), 0.055, IRON, 90 * side) for y in (-5.6, -2.0, 1.8, 5.6) for z in (3.5, 4.12, 4.74)]
        parts.append(rope(hanging((side * 2.95, 6.1, 4.85), (side * 2.6, 6.35, 3.7), 0.15, 4), 0.05, IRON, "Chain"))
    parts += [planks((0, 6.02, 4.0), (2.75, 0.85, 0.09), 3, "x", seed=21, rot=(90, 0, 0)), [box(OAK_DARK, OAK_DARK_UP, (x, 6.13, 4.0), (0.14, 0.05, 0.85)) for x in (-1.7, 1.7)],
              planks((0, -5.95, 3.75), (2.75, 0.6, 0.09), 2, "x", seed=22, rot=(90, 0, 0)), planks((0, -5.0, 5.02), (3.0, 0.62, 0.1), 2, "x", (OAK, OAK_PALE), 23),
              planks((0, -6.55, 3.05), (2.4, 0.5, 0.07), 2, "x", seed=24, rot=(-28, 0, 0))]  # the driver's seat and foot board
    for y, z in ((3.7, 2.2), (-3.9, 1.7)):  # axles, their iron ends, the bolsters above
        parts += [box(OAK_DARK, OAK_DARK, (0, y, z), (2.75, 0.24, 0.26)), pole(IRON_DARK, (-3.75, y, z), (3.75, y, z), 0.15, segs=6)]
    parts += [box(OAK_DARK, OAK_DARK, (0, 3.7, 2.58), (2.2, 0.26, 0.16)), box(OAK_DARK, OAK_DARK, (0, -3.9, 2.56), (2.2, 0.26, 0.16)), S.turned("Turntable", IRON, [(0, -0.14), (0.85, -0.14), (0.85, 0.12), (0, 0.12)], 12, at=(0, -3.9, 2.24)),
              S.bar("Reach", OAK_DARK, [(0, 3.7, 2.1), (0, -3.9, 1.95)], [(0.15, 0.15)] * 2, side=(1, 0, 0))]
    piece = "@Shaft"
    wood, iron = OAK_DARK + piece, IRON + piece
    parts += [S.bar("Pole", wood, [(0, -4.0, 1.7), (0, -7.5, 1.9), (0, -16.2, 2.9)], [(0.2, 0.2), (0.19, 0.19), (0.13, 0.13)], side=(1, 0, 0), square=8), S.bar("Tree", wood, [(-3.0, -7.4, 2.12), (3.0, -7.4, 2.12)], [(0.14, 0.16)] * 2, side=(0, 0, 1)),
              S.turned("Tip", iron, [(0.08, -0.35), (0.19, -0.35), (0.17, 0.3), (0, 0.36)], 8, at=(0, -16.1, 2.89), rot=(83, 0, 0)),
              S.loop("HitchRing", iron, lambda u: (0.24 * np.cos(2 * np.pi * u), -16.0 * np.ones_like(u), 2.5 + 0.24 * np.sin(2 * np.pi * u)), (0.05, 0.05), 8, 4)]
    for side in (-1, 1):
        parts += [S.bar("Hound", wood, [(side * 1.1, -4.0, 1.75), (side * 0.16, -6.9, 1.88)], [(0.12, 0.12)] * 2, side=(0, 0, 1)), S.bar("Swingle", wood, [(side * 0.9, -7.85, 2.12), (side * 3.0, -7.85, 2.12)], [(0.09, 0.09)] * 2, side=(0, 0, 1), square=8, segs=4),
                  rope([(side * 1.95, -7.4, 2.12), (side * 1.95, -7.85, 2.12)], 0.05, iron, "Link")]
    return parts


def wagon_wheel(radius: float = 2.0, spokes: int = 12):
    """Oak felloes in an iron tyre, twelve spokes, a banded hub. The axle runs along X, outside = +X; radius 2."""
    ring = lambda a, b, w, bulge=0.0: [(a, -w), (b, -w), (b + bulge, 0), (b, w), (a, w), (a, -w)]
    parts = [S.turned("Felloe", OAK_DARK, ring(radius - 0.36, radius - 0.07, 0.17), 18), S.turned("Tyre", IRON_DARK, ring(radius - 0.08, radius, 0.19), 18),
             S.turned("Hub", OAK_DARK, [(0, -0.42), (0.3, -0.42), (0.36, 0), (0.28, 0.5), (0, 0.5)], 10), S.turned("Cap", IRON, [(0, 0.45), (0.19, 0.45), (0.16, 0.68), (0, 0.72)], 8)]
    parts += [S.detail(S.lathe("Band", IRON, [(0.25, z - 0.05), (r, z - 0.05), (r, z + 0.05), (0.25, z + 0.05)], 32)) for z, r in ((-0.34, 0.35), (0.38, 0.33))]
    for a in np.arange(spokes) * 2 * math.pi / spokes:
        c, s = math.cos(a), math.sin(a)
        parts.append(S.bar("Spoke", OAK, [(0.3 * c, 0.3 * s, 0.06), ((radius - 0.33) * c, (radius - 0.33) * s, 0)], [(0.1, 0.07), (0.075, 0.06)], side=(0, 0, 1), square=6))
        parts.append(fine_box("Timber#3A2C20", ((radius - 0.2) * math.cos(a + 0.26), (radius - 0.2) * math.sin(a + 0.26), 0), (0.15, 0.012, 0.176), (0, 0, math.degrees(a + 0.26))) if int(a * 10) % 2 == 0 else [])
    return moved(parts, (0, 0, 0), (0, 90, 0))


def wagon_cover():
    """Canvas over five ash hoops, set on the wagon's sides; its lower hem carries the colour."""
    hoops = np.linspace(0.04, 0.96, 5)

    def surf(u, v, lift=0.0):
        a = np.pi * np.clip(u, 1e-3, 1 - 1e-3)
        near = np.min(np.abs(v[..., None] - hoops), -1) / 0.115
        sink = 1 - 0.055 * np.sin(np.pi / 2 * np.clip(near, 0, 1)) * np.sin(a) ** 0.5
        x = -np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.8 * (3.12 + lift) * sink
        z = 4.75 + (4.9 + lift) * np.sin(a) ** 0.85 * sink
        y = -5.9 + 11.8 * v + 0.3 * (v - 0.5) * np.sin(a)
        return x + 0.02 * np.sin(17 * v + 9 * u), y, z + 0.03 * np.sin(23 * v)
    seams = lambda u, v: ((np.min(np.abs(v[..., None] - hoops), -1) < 0.006) | (np.minimum(v, 1 - v) < 0.012)).astype(int)
    parts = [S.skin("Cover", CANVAS, surf, np.linspace(0, 1, 11), np.concatenate([[0], hoops, (hoops[1:] + hoops[:-1]) / 2, [1]])[np.argsort(np.concatenate([[0], hoops, (hoops[1:] + hoops[:-1]) / 2, [1]]))], 0.06, families=[CANVAS, CANVAS_WORN], region=seams, fine=(140, 200))]
    for side in (-1, 1):
        def hem(u, v, side=side):
            k = 0.115 - 0.13 * u
            x = -side * 0 + side * (3.16 + 0.03 * np.sin(20 * v) + 0.02 * np.clip(-k, 0, 1))
            z = 5.75 - u * (1.2 + 0.18 * np.abs(np.sin(np.pi * v * 10)))
            return x * np.ones_like(z), (-5.95 + 11.9 * v) * (-side), z
        parts.append(S.skin("Hem", TRIM, hem, [0, 1], np.linspace(0, 1, 11), 0.04, families=[TRIM, TRIM_WORN], region=lambda u, v: (u < 0.08).astype(int)))
    for h in hoops[[0, 4]]:  # only the end hoops are ever seen
        parts.append(S.bar("Hoop", ASH, [(-3.0 * math.copysign(abs(math.cos(a)) ** 0.8, math.cos(a)), -5.9 + 11.8 * h, 4.65 + 4.8 * math.sin(a) ** 0.85) for a in np.linspace(0, math.pi, 9)], [(0.12, 0.05)] * 9, side=(0, 1, 0)))
    return parts


# --------------------------------------------------------------------------
# The post crane: 19.5 high, reaches 9.5
# --------------------------------------------------------------------------
def post_crane():
    parts = [box(OAK_DARK, OAK_DARK_UP, (0, 0, 8.4), (0.62, 0.62, 8.4)), S.turned("Cap", IRON, [(0.4, -0.2), (0.93, -0.2), (0.93, 0.12), (0, 0.42)], 4, at=(0, 0, 16.75), rot=(0, 0, 45))]
    parts += [box(OAK_DARK, OAK_DARK, (0, 0, 0.35), (3.6, 0.42, 0.35)), box(OAK, OAK, (0, 0, 0.75), (0.42, 3.6, 0.32))]
    parts += [S.bar("Brace", OAK, [(3.2 * x, 3.2 * y, 0.75), (0.45 * x, 0.45 * y, 4.6)], [(0.24, 0.24)] * 2, side=(y, -x, 0), square=10) for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    parts += [[box(IRON, IRON, (0, 0, z), (0.68, 0.68, 0.11))] for z in (5.2, 8.9, 15.6)]
    foot, tip = (0, -0.6, 8.8), (0, -9.5, 19.3)
    parts += [S.bar("Jib", OAK, [foot, tip], [(0.34, 0.36), (0.24, 0.26)], side=(1, 0, 0), square=12), S.bar("Strut", OAK_DARK, [(0, -0.6, 6.2), (0, -3.6, 12.1)], [(0.2, 0.2)] * 2, side=(1, 0, 0), square=10)]
    parts += [rope([(x, -0.4, 16.4), (x, -9.1, 18.95)], 0.07) for x in (-0.3, 0.3)]
    parts += [S.turned("Sheave", IRON_DARK, [(0, -0.12), (0.52, -0.12), (0.42, 0), (0.52, 0.12), (0, 0.12)], 10, at=(0, -9.55, 19.2), rot=(0, 90, 0)), [box(OAK_DARK, OAK_DARK, (x, -9.5, 19.2), (0.08, 0.5, 0.36)) for x in (-0.22, 0.22)]]
    # the winch at chest height, and its rope up the jib
    parts += [[box(OAK, OAK_UP, (x, 1.25, 4.05), (0.12, 0.85, 0.5)) for x in (-1.0, 1.0)], S.turned("Drum", ROPE, [(0, -0.9), (0.36, -0.9), (0.42, 0), (0.36, 0.9), (0, 0.9)], 9, at=(0, 1.5, 4.05), rot=(0, 90, 0), fine_profile=[(0, -0.9)] + [(0.37 + 0.05 * abs(math.sin(k * 0.8)), -0.9 + 1.8 * k / 60) for k in range(61)] + [(0, 0.9)]),
              pole(IRON_DARK, (-1.7, 1.5, 4.05), (1.7, 1.5, 4.05), 0.08, segs=5), [S.bar("Crank", IRON_DARK, [(x * 1.65, 1.5, 4.05), (x * 1.65, 1.5 + y, 4.05 + z), (x * 2.35, 1.5 + y, 4.05 + z)], [(0.07, 0.07)] * 3, side=(0, 1, 0)) for x, y, z in ((1, 0.2, 0.85), (-1, -0.2, -0.85))],
              rope([(0, 1.5, 4.45), (0, 0.68, 16.95), (0, -9.2, 19.75)], 0.06)]
    load = ROPE + "@Load"
    parts += [rope([(0, -10.05, 19.2), (0, -10.05, 7.4)], 0.07, load), S.turned("Block", OAK_DARK + "@Load", [(0, -0.5), (0.24, -0.45), (0.34, 0), (0.24, 0.45), (0, 0.5)], 8, at=(0, -10.05, 7.1)),
              S.bar("Hook", IRON + "@Load", [(0, -10.05, 6.7), (0, -10.05, 6.2), (0.32, -10.05, 5.85), (0.3, -10.05, 5.45), (0, -10.05, 5.28), (-0.3, -10.05, 5.5), (-0.34, -10.05, 5.75)], [(0.08, 0.08)] * 5 + [(0.07, 0.07), (0.02, 0.02)], side=(0, 1, 0), segs=5)]
    return parts


# --------------------------------------------------------------------------
# One scaffold bay: 10 x 5, 9 to the next
# --------------------------------------------------------------------------
def scaffold():
    rng = np.random.default_rng(6)
    corners = [(x, y) for x in (-5, 5) for y in (-2.5, 2.5)]
    parts = [pole(OAK_UP if x < 0 else OAK_DARK_UP, (x + 0.05 * y, y, 0), (x, y, 9.35), 0.2, segs=6) for x, y in corners]
    parts += [pole(OAK, (-5.8, y - 0.3 * np.sign(y) * -1, 7.95), (5.7, y - 0.3 * np.sign(y) * -1, 8.05), 0.16, segs=6) for y in (-2.5, 2.5)]
    parts += [pole(OAK_DARK, (x, -3.4, z), (x, 3.3, z), 0.15, segs=6) for x, z in ((-4.72, 8.32), (0, 8.32), (4.72, 8.32))]
    parts += [pole(OAK_DARK, (-5.0, 2.78, 0.9), (5.0, 2.78, 7.7), 0.13, segs=5), pole(OAK_DARK, (5.0, 2.98, 0.9), (-5.0, 2.98, 7.7), 0.13, segs=5)]
    parts += [lashing((x, y, 8.02), 0.32) for x, y in corners] + [lashing((0, 2.88, 4.3), 0.3, (90, 0, 0))]
    for i, y in enumerate(np.linspace(-1.95, 1.95, 5)):  # loose boards, none cut to the same length
        a, b = -5.5 + rng.uniform(-0.5, 0.4), 5.5 + rng.uniform(-0.4, 0.5)
        parts.append(box((OAK, OAK_PALE, OAK_DARK)[i % 3], (OAK, OAK_PALE, OAK_DARK)[i % 3], ((a + b) / 2, y, 8.56 + 0.02 * (i % 2)), ((b - a) / 2, 0.45, 0.09), (0, 0, rng.uniform(-0.5, 0.5))))
    for x in (2.2, 3.5):  # the ladder leans on the front
        parts.append(pole(OAK_PALE, (x, -4.9, 0), (x, -2.85, 10.4), 0.11, segs=5))
    parts += [pole(OAK, (2.1, -4.9 + 2.05 * z / 10.4, z), (3.6, -4.9 + 2.05 * z / 10.4, z), 0.075, segs=4) for z in np.arange(0.9, 9.9, 1.12)]
    return parts


# --------------------------------------------------------------------------
# Stacks, fire basket, weapon rack, banner
# --------------------------------------------------------------------------
def stack_crates():
    parts = [moved(W.crate(), (-1.5, 0.4, 0), (0, 0, 6), 1.15), moved(W.crate(), (1.45, 0.7, 0), (0, 0, -9), 0.95), moved(W.crate(), (-1.1, 0.5, 2.74), (0, 0, 24), 0.8)]
    parts += [sack((1.5, 0.6, 2.62), (0, 4, 15), seed=1), sack((0.7, -1.75, 0.42), (0, 0, 8), seed=2), sack((2.6, -1.45, 0.42), (0, 0, -30), seed=3), sack((1.5, -1.6, 1.15), (0, -4, -12), seed=4)]
    return parts


def stack_barrels():
    parts = [barrel((-1.15, 0.6, 0)), barrel((1.05, 0.85, 0), (0, 0, 40)), barrel((0.05, -1.15, 0), (0, 0, 15), 2.6, 0.95), barrel((-1.45, 0.95, 3.85), (0, 90, 8), 2.7, 0.93)]
    parts += [sack((2.35, -1.2, 0.42), (0, 0, 60), seed=5), sack((2.3, -1.1, 1.14), (0, 3, 35), seed=6)]
    coil = [(0.42 * math.cos(a) * (1 + 0.05 * math.sin(a * 0.7)), 0.42 * math.sin(a), 0.07 + 0.035 * a / math.pi) for a in np.linspace(0, 6 * math.pi, 25)]
    parts.append(moved([S.bar("Coil", ROPE, coil, [(0.09, 0.09)] * 25, segs=4, side=(0, 0, 1))], (0.05, -1.15, 2.5)))
    return parts


def fire_basket():
    """An iron cresset on three legs, 4 high, with logs and embers. The flame itself is the game's (FLAME)."""
    parts = []
    for a in np.arange(3) * 2 * math.pi / 3 + 0.5:
        c, s = math.cos(a), math.sin(a)
        parts.append(S.bar("Leg", IRON_DARK, [(1.35 * c, 1.35 * s, 0), (0.55 * c, 0.55 * s, 1.7), (0.95 * c, 0.95 * s, 3.1)], [(0.1, 0.1)] * 3, side=(-s, c, 0), square=8, smooth=2))
    for a in np.arange(9) * 2 * math.pi / 9:
        c, s = math.cos(a), math.sin(a)
        parts.append(S.bar("Rib", IRON, [(0.4 * c, 0.4 * s, 2.35), (0.98 * c, 0.98 * s, 2.75), (1.22 * c, 1.22 * s, 4.1)], [(0.065, 0.045)] * 3, side=(-s, c, 0)))
    parts += [S.turned("Ring", IRON, [(r - 0.05, z - 0.09), (r + 0.06, z - 0.09), (r + 0.06, z + 0.09), (r - 0.05, z + 0.09), (r - 0.05, z - 0.09)], 12, at=(0, 0, 0)) for r, z in ((1.02, 2.85), (1.21, 3.95), (0.56, 1.7))]
    parts.append(S.turned("Pan", IRON_DARK, [(0, 2.28), (0.5, 2.3), (0.96, 2.72), (0.9, 2.78), (0, 2.6)], 10))
    rng = np.random.default_rng(3)
    for i in range(5):
        a = i * 1.26 + 0.3
        c, s = math.cos(a), math.sin(a)
        parts.append(pole("Timber#6A5240~g", (0.75 * c, 0.75 * s, 2.8 + 0.1 * (i % 2)), (-0.45 * c, -0.45 * s, 3.85 + 0.12 * i), 0.17, "Coal#B8A898~s0.8", segs=6))
    parts += [W.boulder("Coal#FFFFFF~s1", (rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), 2.85), (0.3, 0.28, 0.22), 40 + i, count=9, cuts=2, soft=0.03) for i in range(4)]
    return parts


def weapon_rack():
    """Seven spears and three round shields on a trestle, 8 long. The shield faces carry the colour."""
    parts = []
    for x in (-4.0, 4.0):
        parts += [S.bar("Leg", OAK_DARK_UP, [(x, y, 0), (x, y * 0.12, 5.0)], [(0.16, 0.16)] * 2, side=(1, 0, 0), square=10) for y in (-1.45, 1.45)]
        parts += [box(OAK, OAK, (x, 0, 1.5), (0.12, 1.1, 0.14)), lashing((x, 0, 4.6), 0.34, (90, 0, 0))]
    parts += [pole(OAK, (-4.7, 0.05, 4.72), (4.7, 0.05, 4.72), 0.17, segs=6), pole(OAK, (-4.5, -0.55, 1.72), (4.5, -0.55, 1.72), 0.14, segs=6)]
    rng = np.random.default_rng(8)
    for i, x in enumerate(np.linspace(-3.3, 3.3, 7)):
        lean, high = rng.uniform(-0.18, 0.18), 9.2 + rng.uniform(-0.35, 0.35)
        foot, top = np.array([x - lean, -1.15, 0.05]), np.array([x + lean, 0.95, high])
        way = (top - foot) / np.linalg.norm(top - foot)
        parts += [pole(ASH, tuple(foot), tuple(top), 0.085, segs=5), S.bar("Head", BLADE, [tuple(top - way * 0.1), tuple(top + way * 0.35), tuple(top + way * 1.35)], [(0.09, 0.07), (0.24, 0.045), (0.015, 0.012)], side=(1, 0, 0), square=2)]
    for i, x in enumerate((-2.5, 0.05, 2.55)):
        shield = [S.turned("Face", "Timber#FFFFFF~s0.6@Trim", [(0, 0.24), (0.7, 0.16), (1.13, 0), (1.13, -0.08), (0, -0.02)][::-1], 14), S.turned("Rim", IRON, [(1.08, -0.1), (1.24, -0.1), (1.24, 0.07), (1.08, 0.07), (1.08, -0.1)], 14),
                  S.turned("Boss", IRON, [(0, 0.1), (0.34, 0.14), (0.26, 0.36), (0, 0.46)], 9)]
        shield += [S.stud((0.82 * math.cos(a), 0.82 * math.sin(a), 0.16), 0.05, IRON) for a in ()]
        parts.append(moved(shield, (x, -1.52, 1.2), (66, 0, i * 4 - 4)))
    return parts


def banner_pole():
    """A 17 high pole with a swallow-tailed banner, 4.6 x 9; the faith's sign is laid on the cloth by the map."""
    parts = [pole(OAK_UP, (0, 0, 0), (0, 0, 16.7), 0.2, segs=7), S.turned("Finial", IRON, [(0.12, -0.3), (0.26, -0.2), (0.2, 0), (0.3, 0.3), (0, 1.25)], 8, at=(0, 0, 16.75)),
             pole(OAK_DARK, (-2.75, -0.3, 15.4), (2.75, -0.3, 15.4), 0.13, segs=6), lashing((0, -0.13, 15.4), 0.36, (90, 0, 0)), [S.turned("Knob", IRON, [(0, -0.2), (0.2, -0.1), (0.2, 0.1), (0, 0.2)], 7, at=(x, -0.3, 15.4), rot=(0, 90, 0)) for x in (-2.8, 2.8)]]
    parts += [box(OAK_DARK, OAK_DARK, (0, 0, 0.26), (1.7, 0.26, 0.26)), box(OAK, OAK, (0, 0, 0.3), (0.26, 1.7, 0.24)), [S.bar("Brace", OAK, [(1.4 * x, 1.4 * y, 0.45), (0.15 * x, 0.15 * y, 2.3)], [(0.13, 0.13)] * 2, side=(y, -x, 0)) for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1))]]
    parts += [W.boulder(W.STONE, (1.0 * x, 1.0 * y, 0.35), (0.55, 0.5, 0.42), 60 + i, count=12, cuts=3) for i, (x, y) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1)))]

    def cloth(u, v):  # u down, v left to right
        x = -2.3 + 4.6 * v
        tail = 1.5 * (1 - np.abs(2 * v - 1)) * np.clip((u - 0.75) / 0.25, 0, 1)
        z = 15.25 - 9.3 * u + tail
        wave = (0.1 + 0.22 * u) * np.sin(2 * np.pi * (1.35 * v + 0.35 * u) + 0.6)
        return x * (1 - 0.05 * u), -0.42 - wave - 0.25 * u ** 2, z * np.ones_like(x)
    border = lambda u, v: ((np.abs(np.minimum(v, 1 - v) - 0.07) < 0.014) | (np.abs(u - 0.05) < 0.007)).astype(int)
    parts.append(S.skin("Banner", TRIM, cloth, [0, 0.2, 0.4, 0.6, 0.78, 1], np.linspace(0, 1, 9), 0.05, families=[TRIM, TRIM_WORN], region=border))
    parts += [rope([(x, -0.3, 15.56), (x, -0.44, 15.2)], 0.05) for x in (-2.1, -1.05, 1.05, 2.1)]
    return parts


ITEMS = {"CampTent": tent, "SupplyWagon": wagon, "WagonWheel": wagon_wheel, "WagonCover": wagon_cover, "PostCrane": post_crane, "ScaffoldBay": scaffold,
         "StackCrates": stack_crates, "StackBarrels": stack_barrels, "FireBasket": fire_basket, "WeaponRack": weapon_rack, "BannerPole": banner_pole}
MAP_SIZE = {"CampTent": 1024, "SupplyWagon": 1024, "WagonWheel": 256, "FireBasket": 256}
for _name in ITEMS:
    S.CAGE_OF[_name] = 0.1
S.CAGE_OF["WagonWheel"] = S.CAGE_OF["FireBasket"] = 0.05
