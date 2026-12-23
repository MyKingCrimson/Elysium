"""Adamantine, the female version: a dwarven hall champion, carved like a tower (owner, Dec 22).

Purpose: square blocks ground out of adamantine, stepped inward to a narrow belted waist and outward again to the knee; a clan band
cut round the wide faces and laid with bronze; a stepped crown over two thick braids. No skirt, no cloth that moves.
Dependencies: plate.py, armour_smith.py, armour_cast.py (tones, ground, key, boot), armour_lady.py (the female outline), armour_mithral.py (bend).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py.
Reach: no plate is wider than the arms' inner face above the hands, no thigh plate crosses the line between the legs, and the knee
plates are open behind, so hands, legs and a bent knee never cut into them.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cast as C
import armour_lady as L
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_shapes import small
from armour_smith import BOX, FULL
from plate import disc, limb, noise, panel, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
AD, KEY, EARTH = C.AD, C.AD_KEY, C.EARTH
BRONZE = replace(A.BRASS, base="#9C7440", light="#E8C084", dark="#38240F", rough=0.42)
STRAP = replace(EARTH, base="#4A3425", light="#8A6A50", dark="#1C110A", rough=0.80)
girth = L.girth


# ===================================================================================== block work
def outline(a, front, back, cut, fx=(), sy=()):
    """A rectangle with its corners struck off, from the middle of the back round by the left (x < 0) and the front.
    fx, sy = where a foot steps, on the front and back faces and on the sides."""
    right = [(x, -front) for x in (0, *fx)] + [(a - cut, -front), (a, -front + cut)] + [(a, -y) for y in sy[::-1]] + [(a, y) for y in sy] + [(a, back - cut), (a - cut, back)] + [(x, back) for x in fx[::-1]] + [(0, back)]
    left = [(-x, y) for x, y in right[::-1]]
    return np.array(left + right[1:])


def block(name, rows, tone, cut=0.13, fx=(), sy=(), span=None, foot=None, at=0.0, **kw):
    """A block with flat faces. rows = [(z, half width, front, back)] foot to top; foot(x, y) moves only the lowest edge;
    span = headings kept (0 front, 90 outward), a plate instead of a ring; at = studs shifted outward."""
    pairs = [k for x in fx for k in (x - 0.003, x + 0.003)]
    rings = [outline(a, f, b, min(cut, 0.45 * min(a, f, b)), pairs if a > max(pairs, default=0) + cut else [a * 0.3 * k / max(pairs) for k in pairs], sy) for _, a, f, b in rows]
    grid = np.stack([np.concatenate([ring, np.full((len(ring), 1), z)], 1) for ring, (z, *_) in zip(rings, rows)], 1)  # stations round, rows up, xyz
    if rows[-1][1] < 0.01:  # a lid that closes in its middle: the mottling would run round it like the rings of a tree
        tone = replace(tone, mottle=0.0)
    if foot:
        grid[:, 0, 2] += [foot(x, y) for x, y in grid[:, 0, :2]]
    if span:
        turn = np.degrees(np.arctan2(grid[:, 0, 0], -grid[:, 0, 1]))
        turn[0] = -180
        keep = [i for i in range(len(turn)) if span[0] <= turn[i] <= span[1]]
        wrap = [i for i in range(1, len(turn)) if span[1] > 180 and turn[i] + 360 <= span[1]]
        grid = grid[keep + wrap]
    grid[..., 0] += at
    lengths = lambda g, axis: np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(g, axis=axis), axis=-1).max(1 - axis))])
    us, vs = (q / q[-1] for q in (lengths(grid, 0), lengths(grid, 1)))

    def base(u, v):
        i, j = np.clip(np.searchsorted(us, u, "right") - 1, 0, len(us) - 2), np.clip(np.searchsorted(vs, v, "right") - 1, 0, len(vs) - 2)
        s, t = ((u - us[i]) / (us[i + 1] - us[i]))[..., None], ((v - vs[j]) / (vs[j + 1] - vs[j]))[..., None]
        return (grid[i, j] * (1 - s) + grid[i + 1, j] * s) * (1 - t) + (grid[i, j + 1] * (1 - s) + grid[i + 1, j + 1] * s) * t
    kw.setdefault("rims", "b" if not span else "blr")
    kw.setdefault("thick", 0.06)
    kw.setdefault("relief", lambda c: C.ground(c, 0.045, 0.020, "blr"))
    return K.surface(name, base, us, vs, tone, closed=not span, **kw)


def slab(z0, z1, a, front, back, lid=0.30, bevel=0.045):
    """Rows of a block standing upright with a ground upper edge and a flat top running in."""
    return [(z0, a, front, back), (z1 - bevel, a, front, back), (z1, a - bevel, front - bevel, back - bevel), (z1 + 0.004, *((0.003,) * 3 if lid > 0.95 * a else (a - lid, front - min(lid, front * 0.7), back - min(lid, back * 0.7))))]


def stairs(*steps, back=True):
    """A foot that goes down in square steps toward the middle: (within this far of the middle, studs down)."""
    def foot(x, y):
        if y > 0 and not back:
            return 0.0
        return -sum(down for reach, down in steps if abs(x) < reach) if abs(y) > 0.3 else 0.0
    return foot


def fret(c, z, tall=0.15, long=0.30):
    """The clan band: a square stepped line that never ends, a small lozenge in every bend. z = studs from the middle of the band.
    Sets c.inlay (bronze) and returns the relief."""
    x = c.x % long / long
    h = tall / 2
    path = [(-0.02, -1), (0.12, -1), (0.12, -0.33), (0.25, -0.33), (0.25, 0.33), (0.38, 0.33), (0.38, 1), (0.62, 1), (0.62, 0.33), (0.75, 0.33), (0.75, -0.33), (0.88, -0.33), (0.88, -1), (1.02, -1)]
    d = K.line(x * long, z, [(p * long, q * h * 0.62) for p, q in path])
    for at, up in ((0.5, -0.30), (0.0, 0.30), (1.0, 0.30)):
        d = np.minimum(d, np.maximum(np.abs(x - at) * long + np.abs(z - up * h) - 0.018, 0) + 0.002)
    rails = np.minimum(np.abs(z - h), np.abs(z + h))
    c.inlay = np.maximum(smooth(0.0125, 0.007, d), smooth(0.009, 0.004, rails)) * smooth(0.02, 0.035, c.es)
    return -0.016 * smooth(0.020, 0.010, np.minimum(d, rails + 0.004)) * smooth(0.02, 0.035, c.es) + 0.006 * c.inlay


def band(middle, tall=0.15, long=0.30, bevel="blr"):
    """Relief and paint of a block with the clan band round it at a height."""
    return dict(relief=lambda c: C.ground(c, 0.045, 0.020, bevel) + fret(c, c.P[..., 2] - middle, tall, long), layers=lambda c, h: [(c.inlay, BRONZE)])


def hide(tone=EARTH, stitch=0.0):
    return dict(tone=tone, rims="", relief=lambda c: 0.016 * (noise(c.x * 0.8, c.y * 1.4, 2.2, 4) - 0.5) - 0.006 * smooth(0.010, 0.0, np.abs((c.x + c.y) % 0.24 - 0.12)) - 0.006 * smooth(0.010, 0.0, np.abs((c.x - c.y) % 0.24 - 0.12)))


def drum(z):
    part = M.bend(z, 0.518, 14)
    part.tone = STRAP
    return part


def gem(at, out, r=0.10):
    """The set's stone, cut square and set in a square bronze frame."""
    o = np.array(out, float)
    up = (1, 0, 1) if abs(o[1]) >= abs(o[0]) else (0, 1, 1)
    return [disc("GemFrame", at, out, r * 1.45, [(1, -0.04), (0.92, 0.030), (0.72, 0.036), (0, 0.0)], BRONZE, 4, up=up), disc("Gem", tuple(np.array(at) + 0.012 * o), out, r, [(1, 0.0), (0.66, 0.050), (0, 0.050)], A.GEM, 4, up=up)]


# ===================================================================================== the pieces
def helm():
    """A stepped crown like the top of a tower, snug on the head and open at the face; it steps down before the ears, hair and braids stay free."""
    def foot(x, y):  # down past the temples, up again behind them where the braids leave
        return 0.0 if y < -0.40 else (-0.22 if y < 0.12 else -0.08)
    parts = [block("Base", slab(0.25, 0.47, 0.765, 0.608, 0.800, lid=0.24), AD, cut=0.30, sy=(0.12,), foot=foot, back=True, thick=0.045, **band(0.350, 0.12, 0.25)),
             block("Mid", slab(0.45, 0.64, 0.665, 0.535, 0.690, lid=0.22, bevel=0.035), AD, cut=0.24, thick=0.04, relief=lambda c: C.ground(c, 0.03, 0.010, "b") - 0.018 * smooth(0.012, 0.0, np.abs(c.x % 0.34 - 0.17)) * (c.P[..., 2] < 0.60)),
             block("Top", slab(0.62, 0.79, 0.515, 0.445, 0.530, lid=0.512, bevel=0.035), KEY, cut=0.17, thick=0.04)]
    # the keystone rises over the brow in the same steps
    parts.append(panel("Keystone", (0, -0.604, 0), [(0.215, 0.08, 0.0), (0.25, 0.125, -0.016), (0.50, 0.125, -0.016), (0.525, 0.090, 0.04), (0.70, 0.090, 0.11), (0.74, 0.05, 0.13)], KEY, us=2, bow=0.0, vs=6, thick=0.10, rims="btlr", back=True, relief=lambda c: C.ground(c, 0.024, 0.010)))
    return parts + gem((0, -0.628, 0.375), (0, -1, 0), 0.055)


def torso():
    parts = [limb("Bodice", L.BODICE, FULL, 7, us=L.G.TORSO_US, vs=8, **hide())]
    chest = [(0.10, 0.985, 0.605, 0.560), (0.24, 1.010, 0.665, 0.590), (0.42, 1.015, 0.655, 0.600), (0.64, 1.000, 0.585, 0.580), (0.735, 0.930, 0.530, 0.535), (0.775, 0.80, 0.45, 0.46)]
    parts.append(block("Cuirass", chest, AD, cut=0.17, fx=(0.24, 0.50), foot=stairs((0.50, 0.08), (0.24, 0.08)), thick=0.07,
                       relief=lambda c: C.ground(c, 0.05, 0.022, "b") + fret(c, c.P[..., 2] - 0.535, 0.13, 0.27) * (c.P[..., 2] > 0.44) - 0.018 * smooth(0.012, 0.0, np.abs(c.P[..., 0])) * (c.P[..., 2] < 0.45), layers=lambda c, h: [(c.inlay * (c.P[..., 2] > 0.44), BRONZE)]))
    parts += small([C.key("Heart", 0.15, 0.26, 0.05)], (0, -0.672, 0.27)) + small([C.key("Spine", 0.15, 0.26, 0.05)], (0, 0.600, 0.24), 180)
    # each block under the breast is cut in a little further, down to the belt
    for i, (z, out) in enumerate(((-0.02, 0.092), (-0.13, 0.066), (-0.24, 0.040))):
        size = lambda k, more=0.0: (girth(k, 1, out + more), girth(k, 2, out + 0.02 + more), girth(k, 2, out + 0.01 + more))
        parts.append(block(f"Waist{i}", [(z - 0.03, *size(z)), (z + 0.13, *size(z + 0.10)), (z + 0.17, *size(z + 0.10, -0.05))], KEY if i == 1 else AD, cut=0.12, fx=(0.22, 0.46), foot=stairs((0.46, 0.07), (0.22, 0.07)), thick=0.045,
                           relief=lambda c: C.ground(c, 0.030, 0.016, "b")))
    # the belt: a broad hide strap with four plates, the buckle as large as a hand
    parts.append(limb("Belt", [(-0.665, 0.880, 0.490), (-0.64, 0.905, 0.510), (-0.37, 0.880, 0.490), (-0.345, 0.855, 0.470)], FULL, 7, us=L.G.TORSO_US, vs=4, tone=STRAP, rims="tb", thick=0.05,
                      relief=lambda c: -0.008 * smooth(0.010, 0.0, np.abs(np.minimum(c.eb, c.et) - 0.045)) + fret(c, c.P[..., 2] + 0.505, 0.12, 0.25), layers=lambda c, h: [(c.inlay, BRONZE)]))
    plate = lambda name, wide, tall: panel(name, (0, 0, 0), [(-tall / 2, wide - 0.05, -0.02), (-tall / 2 + 0.05, wide, -0.05), (tall / 2 - 0.05, wide, -0.05), (tall / 2, wide - 0.05, -0.02)], AD, us=2, bow=0.0, vs=4, thick=0.07, rims="btlr", relief=lambda c: C.ground(c, 0.035, 0.016) - 0.012 * smooth(0.012, 0.0, np.abs(c.e - 0.075)), layers=lambda c, h: [(smooth(0.012, 0.006, np.abs(c.e - 0.075)), BRONZE)])
    parts += small([plate("Buckle", 0.29, 0.44)], (0, -0.515, -0.505)) + small([plate("Rear", 0.24, 0.38)], (0, 0.515, -0.505), 180)
    for s in (-1, 1):
        parts += small([plate(f"Hold{s}", 0.17, 0.36)], (s * 0.55, -0.500, -0.505)) + small([plate(f"Side{s}", 0.17, 0.36)], (s * 0.900, 0, -0.505), s * 90)
    parts += gem((0, -0.575, -0.505), (0, -1, 0), 0.105)
    # and below it the tower widens again: two steps over the hips, lifted before and behind so a thigh can rise
    parts.append(block("Hip0", [(-0.90, 1.010, 0.640, 0.620), (-0.70, 1.000, 0.625, 0.605), (-0.645, 0.94, 0.55, 0.54)], AD, cut=0.16, thick=0.05, **band(-0.795, 0.12, 0.28, "b")))
    parts.append(block("Hip1", [(-0.985, 1.030, 0.715, 0.690), (-0.88, 1.025, 0.705, 0.680), (-0.845, 0.98, 0.64, 0.62)], KEY, cut=0.17, sy=(0.22,), foot=lambda x, y: -0.26 if abs(x) > 0.9 and abs(y) < 0.3 else 0.0, thick=0.05, relief=lambda c: C.ground(c, 0.030, 0.016, "b")))
    parts.append(panel("Tongue", (0, -0.700, 0), [(-1.27, 0.075, -0.02), (-1.20, 0.135, -0.04), (-1.02, 0.135, -0.04), (-1.02, 0.185, -0.04), (-0.80, 0.185, -0.03)], AD, us=2, bow=0.0, vs=5, thick=0.06, rims="btlr", back=True, relief=lambda c: C.ground(c, 0.035, 0.016)))
    # a square gorget, open at the throat
    parts.append(block("Gorget", [(0.70, 0.86, 0.565, 0.545), (0.78, 0.80, 0.560, 0.555), (0.93, 0.76, 0.600, 0.640)], AD, cut=0.20, fx=(0.30,), span=(22, 338), thick=0.05, back=True, rims="btlr", relief=lambda c: C.ground(c, 0.035, 0.014, "tlr")))
    parts.append(limb("Neck", [(0.62, 0.80, 0.50), (0.76, 0.66, 0.51), (0.82, 0.54, 0.47)], FULL, 2.6, us=13, vs=3, tone=STRAP, rims="t", thick=0.03, relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.u * math.pi * 20)))))
    return parts


SLEEVE = [(-0.62, 0.522, 0.522), (0.28, 0.490, 0.490)]


def pauldron():
    """Two square steps, the upper one standing out over the arm like the head of a tower."""
    around = (-62, 242)
    parts = [limb("Sleeve", SLEEVE, FULL, 16, us=BOX, vs=2, **hide()),
             block("Lame", [(-0.28, 0.540, 0.570, 0.570), (0.02, 0.535, 0.560, 0.560)], KEY, cut=0.12, span=around, at=0.02, thick=0.045, relief=lambda c: C.ground(c, 0.030, 0.014, "blr")),
             block("Low", [(-0.06, 0.570, 0.605, 0.605), (0.48, 0.565, 0.595, 0.595), (0.58, 0.48, 0.50, 0.50)], AD, cut=0.13, span=around, at=0.045, **band(0.245, 0.17, 0.30)),
             block("Head", slab(0.50, 0.80, 0.625, 0.670, 0.670, lid=0.22, bevel=0.06), AD, cut=0.15, at=0.115, thick=0.07, relief=lambda c: C.ground(c, 0.05, 0.022, "b")),
             block("Crown", slab(0.795, 0.875, 0.40, 0.44, 0.44, lid=0.398, bevel=0.035), KEY, cut=0.10, at=0.115)]
    return parts + small([C.key("Key", 0.13, 0.24, 0.045)], (0.742, 0, 0.635), 90)


def bracer():
    parts = [A.lining(EARTH, wide=0.513), limb("Under", [(-0.52, 0.482, 0.482), (0.53, 0.497, 0.497)], FULL, 16, us=BOX, vs=2, **hide()), drum(A.ELBOW),
             block("Wrist", [(-0.46, 0.535, 0.545, 0.545), (-0.43, 0.555, 0.565, 0.565), (-0.14, 0.555, 0.565, 0.565), (-0.10, 0.50, 0.51, 0.51)], KEY, cut=0.12, at=0.01, thick=0.045, relief=lambda c: C.ground(c, 0.03, 0.012, "b")),
             block("Fore", [(-0.18, 0.590, 0.615, 0.615), (0.24, 0.600, 0.625, 0.625), (0.29, 0.545, 0.57, 0.57), (0.294, 0.49, 0.49, 0.49)], AD, cut=0.13, at=0.045, **band(0.035, 0.17, 0.30, "b"))]
    parts.append(block("Cop", [(0.27, 0.600, 0.36, 0.36), (0.36, 0.650, 0.38, 0.38), (0.58, 0.650, 0.38, 0.38), (0.68, 0.590, 0.34, 0.34)], AD, cut=0.14, span=(40, 140), at=0.02, thick=0.05, rims="btlr", back=True, relief=lambda c: C.ground(c, 0.045, 0.020)))
    return parts + small([C.key("Key", 0.10, 0.18, 0.04)], (0.672, 0, 0.47), 90)


def glove():
    return [M.fist(STRAP), limb("Glove", [(-0.186, 0.003, 0.003), (-0.182, 0.512, 0.512), (-0.12, 0.512, 0.512), (0.10, 0.508, 0.508), (0.19, 0.504, 0.504)], FULL, 40, us=BOX, vs=5, tone=STRAP, rims="", relief=lambda c: 0.5 * A.fingers(c)),
            block("Back", [(-0.15, 0.525, 0.34, 0.34), (-0.11, 0.550, 0.37, 0.37), (0.12, 0.550, 0.37, 0.37)], KEY, cut=0.05, span=(35, 145), thick=0.035, relief=lambda c: C.ground(c, 0.03, 0.012))]


def cuisse():
    """Three steps from the hip to the knee, each standing further out before and, below the hand, further to the side."""
    parts = [limb("Hose", [(-0.60, 0.520, 0.520), (0.58, 0.488, 0.488)], FULL, 16, us=BOX, vs=2, **hide())]
    parts.append(block("Step0", [(0.16, 0.505, 0.600, 0.585), (0.48, 0.500, 0.570, 0.560), (0.54, 0.47, 0.50, 0.50)], AD, cut=0.12, at=0.015, thick=0.05, relief=lambda c: C.ground(c, 0.035, 0.016, "b")))
    parts.append(block("Step1", [(-0.10, 0.515, 0.690, 0.640), (0.20, 0.512, 0.675, 0.630), (0.245, 0.47, 0.60, 0.57)], KEY, cut=0.14, at=0.022, thick=0.05, relief=lambda c: C.ground(c, 0.035, 0.016, "b")))
    # over the knee: open behind, where the calf comes up
    knee = [(-0.72, 0.600, 0.735, 0.30), (-0.68, 0.618, 0.757, 0.32), (-0.13, 0.612, 0.742, 0.32), (-0.075, 0.56, 0.69, 0.27), (-0.071, 0.50, 0.52, 0.10)]
    parts.append(block("Step2", knee, AD, cut=0.17, span=(-42, 150), at=0.125, thick=0.07, back=True, rims="blr", **band(-0.42, 0.21, 0.34)))
    return parts + small([C.key("Key", 0.13, 0.20, 0.045)], (0.10, -0.700, 0.05))


def greave():
    """The foot of the tower: three steps growing down to the ankle."""
    parts = [limb("Hose", [(-0.60, 0.494, 0.494), (0.58, 0.500, 0.500)], FULL, 16, us=BOX, vs=2, **hide()), drum(A.KNEE),
             block("High", [(0.02, 0.525, 0.565, 0.550), (0.36, 0.525, 0.560, 0.545), (0.41, 0.49, 0.50, 0.50)], KEY, cut=0.12, at=0.02, thick=0.04, relief=lambda c: C.ground(c, 0.03, 0.012, "b")),
             block("Shin", slab(-0.36, 0.08, 0.545, 0.620, 0.590, lid=0.06, bevel=0.04), AD, cut=0.13, at=0.045, thick=0.05, **band(-0.145, 0.19, 0.31, "b")),
             block("Foot", slab(-0.60, -0.32, 0.570, 0.675, 0.640, lid=0.07, bevel=0.04), AD, cut=0.14, at=0.075, thick=0.05, relief=lambda c: C.ground(c, 0.04, 0.018, "b"))]
    return parts


HER = {"Helm": helm, "Torso": torso, "Pauldron": pauldron, "Bracer": bracer, "Glove": glove, "Cuisse": cuisse, "Greave": greave, "Boot": C.adamantine_boot}
BUILDERS = {"AdamantineLady": {piece: M.woven(build, True) for piece, build in HER.items()}}
DRAPES = {}
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update(AdamantineLadyHelm=1024)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
