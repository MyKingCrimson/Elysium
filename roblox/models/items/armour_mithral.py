"""Mithral as a pair: the heavy set with richer leaves, and its female version, an elven glade-warden (owner, Dec 22).

Purpose: thin leaves of mithral, veined, shaded from sage at the root to bright silver at the point, tips curled up, bound with wire.
His = the approved outline of armour_cast.py with that detail on it. Hers = leaf rows that shrink to a narrow wired waist and grow again
over the hips, a surplice breast of two leaves, a laurel over open hair, petals of cloth instead of a gown.
Dependencies: plate.py, armour_smith.py, armour_cast.py (tones, bound, boot), armour_lady.py (the female outline), petal_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py.
"""
from __future__ import annotations

import math
import sys
from dataclasses import replace
from pathlib import Path

import numpy as np

import armour_cast as C
import armour_lady as L
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_smith import BOX, FULL, heading, near, window
from plate import disc, limb, noise, ridge, roll, shard, smooth

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cloth"))
import petal_cloths  # noqa: E402,F401  (adds LeafPetals to cloth_meshes)

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
MI, DEEP, WIRE, SAGE = C.MI, C.MI_DEEP, C.MI_WIRE, C.SAGE
PALE = replace(MI, base="#E9F0EE", rough=0.24)  # turned edges, rubbed bright
ROOT = replace(MI, base="#6E8D77", light="#C4DAC6", dark="#263A2E", rough=0.40)  # the green the metal takes near the root
SHADE = replace(ROOT, base="#3C5145", dark="#1C2A22", light="#6E8A78")  # the gap between two leaves
MOSS = replace(SAGE, base="#5C7359", light="#94AC8C", dark="#24301F")
WEAVE = replace(SAGE, base="#B9C8AC", light="#E2EBD6", dark="#75876A")
BERRY = replace(A.GEM, base="#E9F2EE", light="#FFFFFF", dark="#8FA8A0", family="Steel")


# ===================================================================================== leaf work
def veined(c, x, y, edge, pitch=0.16, veins=True):
    """A leaf drawn on a surface: x = studs from its rib, y = studs up from its point, edge = studs to its outline.
    Sets c.rib (the fine side veins, running outward to the point) and c.bright (the rib and the turned edge, rubbed silver)."""
    a = np.abs(x)
    side = np.abs(((y + 1.15 * a) / pitch) % 1 - 0.5) * pitch
    off = smooth(0.02, 0.05, a) * smooth(0.035, 0.11, edge) * veins
    c.bright = np.maximum(smooth(0.028, 0.017, edge), 0.75 * smooth(0.014, 0.006, a))
    c.rib = smooth(0.011, 0.004, side) * off
    return 0.024 * smooth(0.032, 0.0, a) - 0.0045 * smooth(0.014, 0.0, side) * off + ridge(edge - 0.013, 0.016, 0.014) + 0.012 * np.clip(1 - a / 0.30, 0, 1)


def leaf_paint(c, h, tall=None):
    """Bright silver at the point, the green of the glade toward the root."""
    tall = tall or c.height
    y = c.leaf_y if hasattr(c, "leaf_y") else c.y
    return [(0.90 * smooth(0.36 * tall, 1.0 * tall, y), ROOT), (0.32 * c.rib, ROOT), (c.bright, PALE)]


def middle(c):
    """Studs from the line halfway between a plate's two side edges: near a corner of the body that is not where u is a half."""
    return c.x - (c.x[:1] + c.x[-1:]) / 2


RING = [-180, -142, -128, -90, -52, -38, 0, 38, 52, 90, 128, 142, 180]  # enough stations for a wire round a boxy limb
LEAF = dict(relief=lambda c: veined(c, middle(c), c.y, np.minimum(c.es, c.eb)), layers=leaf_paint)


def angles_of(rows, n, shares, span=FULL):
    s, th = K._angles(max(r[1] for r in rows), max(r[2] for r in rows), n, *span)
    return list(np.interp(shares, s, th)), (lambda q: np.interp(q, th, s))


def leaf_ring(name, rows, count, deep, tone=MI, phase=0.5, n=5.0, vs=3, curl=0.0, low=None, high=None, span=FULL, steps=4, tall=None, pitch=0.14, veins=True, line=1.0, seams=True, blunt=1.35, **kw):
    """A band of leaves worked from one sheet: the foot is cut into leaf points, seams run up between them, and the points lift by `curl`."""
    k = np.arange(0, count * steps + 1) / (count * steps)
    stations, share = angles_of(rows, n, k, span)
    off = lambda u: np.abs((u * count + phase) % 1 - 0.5) * 2  # 0 on a rib, 1 on a seam
    foot = lambda th: -deep * (1 - off(share(th)) ** blunt) + (low(th) if low else 0)
    top = foot if high == "same" else high
    z0 = rows[0][0]

    def relief(c):
        q = (c.u * count + phase) % 1 - 0.5
        wide = c.width / count
        x = q * wide
        seam = (0.5 - np.abs(q)) * wide
        c.leaf_y = c.y
        edge = np.minimum(c.eb * 0.80, np.maximum(seam, smooth(0.35, 0.8, c.y / c.height) * 9)) if seams else c.eb * 0.80
        return veined(c, x, c.y, edge / line, pitch, veins) - 0.030 * seams * smooth(0.022, 0.0, seam) * smooth(0.0, 0.05, c.eb)

    def layers(c, h):
        seam = (0.5 - np.abs((c.u * count + phase) % 1 - 0.5)) * c.width / count
        return leaf_paint(c, h, tall) + [(0.85 * seams * smooth(0.012, 0.004, seam), SHADE)]
    bulge = (lambda th, z: curl * smooth(z0 + 0.10, z0 - deep, z) * (1 - off(share(th)))) if curl else None
    kw.setdefault("rims", "b")
    kw.setdefault("thick", 0.03)
    return limb(name, rows, span, n, us=stations, vs=vs, tone=tone, relief=relief, layers=layers, low=foot, high=top, bulge=bulge, **kw)


def blade(name, root, tip, width, out, tone=MI, curl=0.05, thick=0.05, belly=0.42, vs=(0, 0.2, 0.45, 0.72, 1), us=3, back=True, **kw):
    """A free leaf, seen from both sides, its point curling away."""
    long = float(np.linalg.norm(np.subtract(tip, root)))
    return shard(name, root, tip, width, tone, out, thick=thick, belly=belly, curl=curl, us=us, vs=vs, rims="btlr", back=back, blunt=0.04,
                 relief=lambda c: veined(c, c.x, c.height - c.y, np.minimum(c.es, c.et + 0.01), 0.14), layers=lambda c, h: [(0.8 * smooth(0.75 * long, 0.0, c.y), ROOT), (0.55 * c.rib, ROOT), (c.bright, PALE)], **kw)


def berries(name, spots, r=0.040):
    return [disc(f"{name}{i}", at, out, r, [(1, -0.01), (0.75, 0.030), (0, 0.042)], BERRY, 6) for i, (at, out) in enumerate(spots)]


def brooch(at, out, r=0.085):
    """The set's stone in a four-leaved wire collar."""
    four = lambda a: 1 + 0.38 * np.abs(np.cos(np.radians(a))) ** 6
    o = np.array(out, float) / np.linalg.norm(out)
    return [disc("GemRim", at, out, r * 1.5, [(1, -0.05), (0.95, 0.03), (0.7, 0.04), (0, 0.01)], WIRE, 8, edge=four), disc("Gem", tuple(np.array(at) + 0.012 * o), out, r, [(1, 0.0), (0.7, 0.045), (0, 0.06)], A.GEM, 8, edge=four)]


def cloth_leaves(c, tone=MOSS, scale=1.35):
    """Little woven leaves on the pale sage cloth."""
    x, y = c.x * 4.6 * scale, c.y * 3.4 * scale
    row = np.floor(y)
    a, b = (x + 0.5 * (row % 2)) % 1 - 0.5, y % 1 - 0.5
    lean = np.where(row % 2 == 0, 0.5, -0.5)
    p, q = a - lean * b, b
    leaf = np.abs(p) / (0.17 * np.clip(1 - (q / 0.34) ** 2, 0.001, 1) ** 0.8)
    mark = smooth(1.05, 0.90, leaf) * (np.abs(q) < 0.34) * smooth(0.02, 0.035, np.abs(p))
    return [(0.42 * mark, tone)]


def bend(z, wide=0.535, n=8):
    """A drum of cloth round the hinge at height z, a little wider than the limb: a bent elbow or knee opens on cloth, never on the body."""
    r = wide - 0.003
    return limb("Bend", [(z + r * math.sin(math.radians(a)), wide - 0.05 * math.sin(math.radians(max(a, 0))) ** 2, max(r * math.cos(math.radians(max(a, 0))), 0.012)) for a in (-30, 0, 32, 62, 90)], FULL, n, us=[-180, -140, -128, -52, -40, 40, 52, 128, 140, 180], vs=5, tone=SAGE, rims="", relief=lambda c: 0.020 * (noise(c.x * 0.5, c.y * 2.4, 3.0, 6) - 0.5))


# ===================================================================================== her
WAIST, BODICE, girth = L.WAIST, L.BODICE, L.girth


SNUG = (0, 0.10)  # middle of an open cap: the hair is thinner over the brow than behind


def her_helm():
    """A bud about to open: leaves close over a light cap from the brow and lift behind into three curled points. The face and the hair stay free.
    It sits on the head by SNUG: a finger outside the hair, nothing standing out over the face."""
    back = lambda th: -0.13 * np.clip(1 - near(th, 180) / 80, 0, 1)
    parts = [leaf_ring("Cap", [(0.27, 0.755, 0.702), (0.44, 0.745, 0.695), (0.62, 0.660, 0.620), (0.74, 0.455, 0.440), (0.800, 0.004, 0.004)], 9, 0.08, DEEP, phase=0.5, n=2.2, vs=5, curl=0.0, low=back, tall=0.95, steps=2, back=True, thick=0.035, pitch=0.17, at=SNUG)]
    parts.append(bud_leaf("Mid", (10, 128), 0, 0.56, 0.054, 0.22, MI))
    for s in (-1, 1):
        parts += [bud_leaf(f"In{s}", (8, 134), s * 33, 0.54, 0.036, 0.15, MI), bud_leaf(f"Out{s}", (4, 142), s * 64, 0.50, 0.046, 0.07, MI)]
        parts.append(blade(f"Ear{s}", (s * 0.690, -0.265, 0.27), (s * 0.655, -0.225, -0.19), 0.18, (s, -0.55, 0.05), curl=0.0, back=False))  # one leaf lies on each temple, before the ear
        parts.append(blade(f"Brow{s}", (s * 0.04, -0.622, 0.265), (s * 0.40, -0.548, 0.45), 0.15, (s * 0.35, -1, 0.15), curl=0.0, vs=(0, 0.3, 0.65, 1), back=False))  # two small leaves close over the brow
        parts += berries(f"Bud{s}", [((s * 0.735, -0.265, 0.285), (s, -0.55, 0))], 0.042)
    drop = lambda th: back(th) - 0.03 * np.clip(1 - near(th, 0) / 20, 0, 1)
    parts.append(limb("Circlet", [(0.245, 0.768, 0.712), (0.285, 0.788, 0.732), (0.325, 0.768, 0.712)], FULL, 2.2, us=17, vs=3, tone=WIRE, rims="bt", thick=0.03, at=SNUG, low=drop, high=drop, relief=lambda c: 0.35 * A.roped(c.y - c.height / 2, c.x, 0.05, 0.05, 0.10)))
    return parts + brooch((0, -0.630, 0.265), (0, -1, 0.05), 0.042)


def bud_leaf(name, back, side, wide, lift, rise, tone):
    """A leaf from the brow back over the cap, its last third lifting off into a curled point; back = degrees over the top, side = degrees off the middle."""
    at, share = [0, 0.14, 0.36, 0.60, 0.82, 1], [0.44, 0.86, 1.0, 0.80, 0.40, 0.03]

    def base(u, v):
        b, f = np.radians(back[0] + (back[1] - back[0]) * v), np.radians(side * (1 - 0.35 * v) + (2 * u - 1) * np.degrees(np.interp(v, at, share) * wide / 2 / 0.74))
        d = np.stack([np.sin(f), -np.cos(f) * np.cos(b), np.cos(f) * np.sin(b)], -1)
        k = (np.abs(d) ** 2.2).sum(-1) ** (-1 / 2.2)
        off = lift * np.interp(v, [0, 0.45], [0.25, 1]) + 0.030 * np.interp(u, [0, 0.5, 1], [0, 1, 0])  # flat on the brow, lifting only further back
        p = np.array([0, SNUG[1], 0.24]) + d * (k[..., None] * np.array([0.752, 0.688, 0.575]) + off[..., None])
        t = np.clip((v - 0.45) / 0.55, 0, 1)
        return p + np.stack([0 * t, 0.16 * t ** 1.5, rise * t ** 1.8], -1)
    return K.surface(name, base, [0, 0.5, 1], at, tone, relief=lambda c: veined(c, c.x, c.height - c.y, np.minimum(c.es, c.et), 0.17), layers=lambda c, h: [(0.85 * smooth(0.70 * c.height, 0.0, c.y), ROOT), (0.32 * c.rib, ROOT), (c.bright, PALE)], thick=0.03, rims="lrbt", back=True)


def surplice(c):
    """The breast is two great leaves, the left one closing over the right in one long curve from shoulder to waist."""
    x, z = c.P[..., 0], c.P[..., 2]
    fold = 0.34 - 0.72 * smooth(0.95, -0.45, z)  # x of the edge
    d = (x - fold) * 0.86
    over = smooth(-0.006, 0.006, d)
    c.leaf_y = z
    # each side has its own rib, following its outer curve; veins leave it upward
    rib_l, rib_r = 0.52 - 0.40 * smooth(0.75, -0.30, z), -0.44 + 0.30 * smooth(0.60, -0.30, z)
    p = np.where(d > 0, x - rib_l, x - rib_r)
    edge = np.minimum(np.where(d > 0, d, 9.0), c.e)
    h = veined(c, p, z + 3, edge, 0.24)
    c.shadow = smooth(0.0, -0.006, d) * smooth(-0.07, -0.01, d)
    return 0.030 * over + h


def breast(name, centre, out):
    front = centre == 0

    def back(c):
        c.leaf_y = c.P[..., 2]
        c.shadow = 0 * c.x
        return veined(c, c.P[..., 0], c.P[..., 2] + 3, c.e, 0.24)
    return limb(name, [(-0.10, 0.990 + out, 0.565 + out), (0.08, 1.010 + out, 0.585 + out), (0.24, 1.022 + out, 0.595 + out), (0.46, 1.018 + out, 0.572 + out), (0.74, 0.990 + out, 0.525 + out)], (centre - 74, centre + 74), 5, us=13 if front else 9, vs=7 if front else 5, tone=MI, rims="btlr", thick=0.045,
                sides=lambda v: 14 * (1 - min(v / 0.35, 1)) ** 1.5 + 24 * max(0, (v - 0.70) / 0.30) ** 1.6, low=lambda th: 0.15 - 0.20 * np.clip(1 - near(th, centre) / 60, 0, 1), high=lambda th: (-0.20 if front else -0.06) * np.clip(1 - near(th, centre) / 40, 0, 1),
                bulge=lambda th, z: (0.085 * np.exp(-((z - 0.20) / 0.24) ** 2) if front else 0.0) * smooth(70, 25, near(th, centre)), relief=surplice if front else back,
                layers=lambda c, h: [(0.85 * smooth(0.52, -0.20, c.leaf_y), ROOT), (0.55 * c.rib, ROOT), (0.8 * c.shadow, replace(ROOT, base="#3C5145")), (c.bright, PALE)])


def waist_row(i):
    """Three rows of broad leaves, each smaller and closer than the one above it, down to the wire at the narrowest point.
    Their sides are full, or the edges of two rows would cross into a lattice; only their feet are rubbed bright and each row is dark under the one above, so the rows can be counted from afar."""
    foot, tall, out, deep = ((0.000, 0.27, 0.074, 0.150), (-0.165, 0.25, 0.056, 0.140), (-0.315, 0.23, 0.040, 0.120))[i]
    dip = lambda th: -0.13 * np.clip(1 - near(th, 0) / 70, 0, 1) ** 1.2 - 0.08 * np.clip(1 - near(th, 180) / 70, 0, 1) ** 1.2
    rows = [(z, girth(z, 1, out + 0.016 * lip), girth(z, 2, out + 0.026 * lip)) for z, lip in ((foot, 1.0), (foot + tall * 0.45, 0.2), (foot + tall, -1.6))]
    return leaf_ring(f"Waist{i}", rows, 9, deep, MI, phase=0.5 * (i % 2), vs=2, curl=0.034, low=dip, high=dip, tall=0.22, veins=False, line=1.3, seams=False, blunt=2.6)


def hip_row(i):
    """Below the wire the leaves grow again: two rows over the hips, the lower one finer, open before the thighs."""
    count, foot, top, out, deep = ((8, -0.84, -0.52, 0.088, 0.24), (13, -1.10, -0.76, 0.058, 0.23))[i]
    gap = (17, 25)[i]
    lift = lambda th: (0.26 + 0.10 * i) * smooth(95, 20, near(th, 0))
    rows = [(foot, girth(foot, 1, out + 0.085 + 0.030 * i), girth(foot, 2, out + 0.095 + 0.040 * i)), ((foot + top) / 2, girth((foot + top) / 2, 1, out + 0.035), girth((foot + top) / 2, 2, out + 0.040)), (top, girth(top, 1, out - 0.01), girth(top, 2, out - 0.01))]
    return leaf_ring(f"Hip{i}", rows, count, deep, MI if i == 0 else DEEP, phase=0.5, vs=3 if i == 0 else 2, curl=0.06, low=lift, span=(gap, 360 - gap), steps=4 if i == 0 else 2, tall=top - foot + deep, pitch=(0.17, 0.13)[i], rims="blr")


def her_torso():
    """Sage cloth, two leaves closed over the breast, three shrinking rows of leaves, a narrow belt of wire, then leaves growing over the hips."""
    parts = [limb("Bodice", BODICE, FULL, 7, us=L.G.TORSO_US, vs=8, tone=WEAVE, rims="", relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5),
                  layers=lambda c, h: cloth_leaves(c) + [(0.92 * smooth(0.50, 0.78, np.abs(c.P[..., 0])) * smooth(0.30, 0.0, c.P[..., 2]) * smooth(-0.95, -0.70, c.P[..., 2]), replace(MOSS, base="#2C3A28", light="#4A5C44", dark="#141C12"))])]
    parts += [breast("Breast", 0, 0.0), breast("Backplate", 180, -0.01)] + [waist_row(i) for i in range(3)] + [hip_row(i) for i in range(2)]
    # the collar: small leaves standing round the neck, open before the throat
    parts.append(leaf_ring("Collar", [(0.90, 0.715, 0.655), (0.82, 0.74, 0.625), (0.74, 0.86, 0.575), (0.66, 0.95, 0.545)], 9, 0.10, MI, phase=0.5, n=2.8, vs=4, span=(62, 298), tall=0.40, veins=False, steps=2, back=True, rims="blr", thick=0.03, flip=True))
    parts.append(limb("Neck", [(0.62, 0.82, 0.530), (0.74, 0.66, 0.525), (0.785, 0.54, 0.47)], FULL, 2.6, us=13, vs=3, tone=MOSS, rims="t", thick=0.03, relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.u * math.pi * 20)))))
    # a vine clasps the collar over the throat
    for s in (-1, 1):
        parts.append(roll(f"Vine{s}", [(s * 0.66, -0.52, 0.74), (s * 0.44, -0.62, 0.66), (s * 0.20, -0.665, 0.585), (0, -0.675, 0.55)], lambda u: 0.024 + 0.006 * np.sin(u * 40), WIRE, us=7, sides=5, thick=0))
        parts += [blade(f"VineLeaf{s}{i}", root, tip, 0.13, (0, -1, 0.1), curl=0.02, vs=(0, 0.35, 0.7, 1), back=False, thick=0.03) for i, (root, tip) in enumerate((((s * 0.44, -0.635, 0.66), (s * 0.50, -0.68, 0.46)), ((s * 0.24, -0.675, 0.60), (s * 0.40, -0.70, 0.76)), ((s * 0.14, -0.69, 0.57), (s * 0.22, -0.72, 0.38))))]
    parts += brooch((0, -0.705, 0.545), (0, -1, 0.1), 0.062)
    dip = lambda th: -0.12 * np.clip(1 - near(th, 0) / 36, 0, 1)
    parts.append(limb("Girdle", [(WAIST - 0.13, 0.862, 0.480), (WAIST - 0.06, 0.850, 0.476), (WAIST + 0.01, 0.856, 0.480)], FULL, 5, us=L.G.TORSO_US, vs=3, tone=WIRE, rims="tb", thick=0.045, low=dip, high=dip, relief=lambda c: 0.016 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * 5)))))
    parts += [blade(f"Clasp{s}", (s * 0.05, -0.545, WAIST - 0.15), (s * 0.40, -0.575, WAIST - 0.02), 0.17, (0, -1, 0), curl=0.03, vs=(0, 0.35, 0.7, 1), back=False) for s in (-1, 1)]
    parts += brooch((0, -0.555, WAIST - 0.17), (0, -1, 0), 0.080)
    parts.append(blade("Front", (0, -0.565, WAIST - 0.16), (0, -0.70, -1.08), 0.46, (0, -1, 0.1), curl=0.05))  # one leaf hangs from the clasp between the petals
    return parts


SLEEVE = dict(relief=lambda c: 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5), layers=lambda c, h: cloth_leaves(c))


def her_pauldron():
    """Leaves close on the arm: a cap, one row under it, and one long leaf over the outside whose point curls away."""
    clear = lambda th: 0.26 * window(th, -90, 44, 24)
    parts = [limb("Sleeve", [(-0.62, 0.530, 0.530), (-0.20, 0.508, 0.508), (0.28, 0.490, 0.490)], FULL, 16, us=BOX, vs=3, tone=WEAVE, rims="", **SLEEVE),
             leaf_ring("Row", [(-0.10, 0.560, 0.556), (0.26, 0.525, 0.521)], 8, 0.18, DEEP, phase=0.0, n=8, vs=2, curl=0.035, low=clear, tall=0.46, pitch=0.13),
             leaf_ring("Cap", [(0.20, 0.590, 0.586), (0.44, 0.575, 0.571), (0.590, 0.500, 0.497), (0.700, 0.003, 0.003)], 8, 0.18, MI, phase=0.5, n=6, vs=4, curl=0.040, low=clear, tall=0.62, pitch=0.15)]
    long = [(-0.46, 0.665, 0.60), (-0.10, 0.625, 0.60), (0.22, 0.630, 0.60), (0.50, 0.580, 0.56), (0.68, 0.36, 0.36), (0.735, 0.10, 0.10)]
    parts.append(limb("Long", long, (56, 124), 5, us=3, vs=[0, 0.16, 0.36, 0.60, 0.80, 1], tone=MI, rims="blr", back=True, thick=0.035, sides=lambda v: 34 * (1 - np.interp(v, [0, 0.16, 0.36, 0.60, 0.80, 1], [0.03, 0.50, 0.92, 1.0, 0.80, 0.55])),
                      bulge=lambda th, z: 0.04 * np.clip(1 - near(th, 90) / 34, 0, 1) + 0.12 * smooth(-0.15, -0.46, z), relief=lambda c: veined(c, middle(c), c.y, np.minimum(c.es, c.eb), 0.17), layers=leaf_paint))
    return parts + [disc("Knot", (0.10, 0, 0.735), (0.25, 0, 1), 0.13, [(1, -0.03), (0.8, 0.03), (0, 0.035)], WIRE, 8, relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.v * math.pi * 4))))] + berries("Bud", [((0.11, 0, 0.765), (0.25, 0, 1))], 0.060)


def fist(tone):
    """The top of a hand, closed corner to corner, and a rounded end that stays inside the sleeve: a bent wrist shows cloth all round."""
    return limb("Wrist", [(0.09, 0.503, 0.503), (0.154, 0.503, 0.503), (0.160, 0.440, 0.440), (0.30, 0.340, 0.340), (0.385, 0.004, 0.004)], FULL, 40, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], vs=5, tone=tone, rims="")


def her_bracer():
    """One closed plate round the forearm, drawn as leaves that wrap it, a point over the hand and a free leaf over the elbow."""
    point = lambda th: np.clip(1 - near(th, 90) / 62, 0, 1)
    parts = [A.lining(WEAVE, wide=0.513), limb("Under", [(-0.52, 0.482, 0.482), (0.53, 0.497, 0.497)], FULL, 16, us=BOX, vs=2, tone=WEAVE, rims="", **SLEEVE),
             leaf_ring("Vambrace", [(-0.32, 0.545, 0.545), (-0.05, 0.530, 0.530), (0.24, 0.552, 0.552)], 6, 0.13, MI, phase=0.0, n=9, vs=2, low=lambda th: -0.10 * point(th), high=lambda th: 0.10 * point(th), tall=0.80, pitch=0.16, curl=0.03, rims="bt"),
             bend(A.ELBOW, 0.518, 14)]
    parts.append(limb("Elbow", [(-0.22, 0.575, 0.56), (0.10, 0.590, 0.56), (0.42, 0.640, 0.57), (0.66, 0.70, 0.58)], (58, 122), 6, us=3, vs=[0, 0.2, 0.45, 0.7, 0.88, 1], tone=MI, rims="btlr", back=True, thick=0.035, sides=lambda v: 32 * (1 - np.interp(v, [0, 0.2, 0.45, 0.7, 0.88, 1], [0.55, 0.9, 1.0, 0.80, 0.42, 0.03])), bulge=lambda th, z: 0.03 * np.clip(1 - near(th, 90) / 32, 0, 1),
                      relief=lambda c: veined(c, c.x, c.height - c.y, np.minimum(c.es, c.et), 0.16), layers=lambda c, h: [(0.8 * smooth(0.6 * c.height, 0.0, c.y), ROOT), (0.55 * c.rib, ROOT), (c.bright, PALE)]))
    parts.append(limb("Wire", [(-0.20, 0.568, 0.568), (-0.10, 0.566, 0.566)], FULL, 9, us=BOX, vs=2, tone=WIRE, rims="bt", thick=0.03, relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * 3)))))
    return parts + berries("Bud", [((0.625, 0.0, -0.15), (1, 0, 0))], 0.060)


def her_glove():
    tone = replace(A.TAN, base="#46503E", light="#7C8A6C", dark="#1E241A", streak=0.0, mottle=0.06)
    return [fist(tone), limb("Glove", [(-0.186, 0.004, 0.004), (-0.182, 0.512, 0.512), (-0.12, 0.512, 0.512), (0.10, 0.508, 0.508), (0.19, 0.504, 0.504)], FULL, 40, us=BOX, vs=5, tone=tone, rims="", relief=lambda c: 0.5 * A.fingers(c) * smooth(-0.181, -0.170, c.P[..., 2]))]


def her_cuisse():
    """Hose under two rows of leaves over the front and outside of the thigh."""
    span = (-58, 148)
    parts = [limb("Hose", [(-0.60, 0.530, 0.530), (-0.10, 0.500, 0.500), (0.58, 0.486, 0.486)], FULL, 16, us=BOX, vs=3, tone=WEAVE, rims="", **SLEEVE)]
    parts.append(leaf_ring("Low", [(-0.38, 0.535, 0.545), (-0.10, 0.516, 0.526), (0.14, 0.502, 0.508)], 5, 0.16, DEEP, phase=0.0, n=9, vs=2, curl=0.005, span=span, tall=0.6, steps=2, rims="blr"))
    parts.append(leaf_ring("High", [(-0.02, 0.528, 0.545), (0.20, 0.518, 0.535), (0.44, 0.505, 0.520)], 5, 0.16, MI, phase=0.5, n=9, vs=2, curl=0.02, span=span, tall=0.6, rims="btlr"))
    return parts


def her_greave():
    """A slim closed greave: one long leaf up the shin to a point over the knee, the others wrapped behind it."""
    def shin(c):
        x = near(heading(c), 0) / 57 * 0.55 * np.sign(c.P[..., 0])
        z = c.P[..., 2]
        half = np.interp(z, [-0.62, -0.35, 0.0, 0.35, 0.62], [0.30, 0.41, 0.44, 0.30, 0.02])
        d = half - np.abs(x)
        c.front = smooth(-0.004, 0.004, d)
        q = ((heading(c) + 180) / 60) % 1 - 0.5
        px, edge = np.where(d > 0, x, q * 0.62), np.where(d > 0, d * 0.9, np.minimum(9.0, c.et))
        h = veined(c, px, np.where(d > 0, 2 - z, z + 2), np.minimum(edge, c.eb * 0.8), 0.18)
        c.leaf_y = np.where(d > 0, 0.62 - z, z + 0.62)
        return 0.022 * c.front + h - 0.014 * smooth(0.0, -0.03, d) * smooth(-0.06, -0.03, d)
    parts = [limb("Hose", [(-0.60, 0.494, 0.494), (0.58, 0.500, 0.500)], FULL, 16, us=BOX, vs=2, tone=WEAVE, rims="", **SLEEVE), bend(A.KNEE, 0.518, 14),
             limb("Greave", [(-0.60, 0.520, 0.525), (-0.1, 0.530, 0.545), (0.38, 0.534, 0.548)], FULL, 10, us=BOX, vs=4, tone=MI, rims="tb", back=True, thick=0.035, high=lambda th: 0.24 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=shin,
                  layers=lambda c, h: [(0.75 * smooth(0.35, 1.15, c.leaf_y), ROOT), (0.55 * c.rib, ROOT), (c.bright, PALE)])]
    parts.append(limb("Wire", [(-0.47, 0.550, 0.560), (-0.37, 0.550, 0.562)], FULL, 10, us=BOX, vs=2, tone=WIRE, rims="bt", thick=0.03, relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * 3)))))
    parts.append(blade("Side", (0.545, 0.02, -0.34), (0.600, 0.04, 0.44), 0.40, (1, 0, 0), DEEP, curl=0.03, vs=(0, 0.2, 0.45, 0.75, 1)))
    return parts


# ===================================================================================== him: the approved outline, worked as finely as hers
def lifted(surf, by):
    """Curls the point of a leaf away from the body."""
    flat = surf.base

    def base(u, v):
        p = flat(u, v)
        out = p[..., :2] / (np.linalg.norm(p[..., :2], axis=-1, keepdims=True) + 1e-6)
        k = by * smooth(0.34, 0.0, v)[..., None]
        return np.concatenate([p[..., :2] + out * k, p[..., 2:]], -1)
    surf.base = base
    return surf


def worked(parts, curl=0.045):
    """The first cut's leaves with ribs, fine veins, a green root, a rubbed edge and a curled point."""
    for part in K._list([parts]):
        if part.relief is C.vein:
            part.relief, part.layers = LEAF["relief"], leaf_paint
            lifted(part, curl)
        elif part.name.startswith("Crown"):  # these lie the other way round: root in front, point behind
            part.relief = lambda c: veined(c, c.x, c.height - c.y, np.minimum(c.es, c.et), 0.17)
            part.layers = lambda c, h: [(0.85 * smooth(0.65 * c.height, 0.0, c.y), ROOT), (0.32 * c.rib, ROOT), (c.bright, PALE)]
    return parts


def named(parts, *names):
    return [p for p in parts if p.name in names]


def vined(c, d, along):
    """A vine engraved along d = 0 of a smooth sheet, its leaves green."""
    c.vine = A.tendrils(d, along, 0.030, 0.30, 0.012)
    return -0.008 * c.vine


def clasp(z, y, wide):
    """A living vine closes the collar: two stems, six leaves, a stone between them."""
    parts = []
    for s in (-1, 1):
        parts.append(roll(f"Vine{s}", [(s * wide, y + 0.17, z + 0.02), (s * wide * 0.66, y + 0.06, z + 0.04), (s * wide * 0.30, y + 0.015, z + 0.03), (0, y, z)], lambda u: 0.026 + 0.006 * np.sin(u * 40), WIRE, us=6, sides=5, thick=0))
        spots = (((0.66, 0.055, 0.04), (0.74, 0.03, -0.16)), ((0.36, 0.0, 0.04), (0.60, 0.03, 0.09)), ((0.22, -0.01, 0.02), (0.36, -0.04, -0.18)))
        parts += [blade(f"VineLeaf{s}{i}", (s * wide * a[0], y + a[1], z + a[2]), (s * wide * b[0], y + b[1], z + b[2]), 0.14, (0, -1, 0.1), curl=0.02, vs=(0, 0.35, 0.7, 1), back=False, thick=0.03) for i, (a, b) in enumerate(spots)]
    return parts + brooch((0, y - 0.005, z), (0, -1, 0.1), 0.066)


def his_helm():
    parts = worked(C.mithral_helm(), 0.05)
    skull, band = named(parts, "Skull")[0], named(parts, "Band")[0]
    skull.relief = lambda c: veined(c, ((c.u * 12) % 1 - 0.5) * c.width / 12, c.y, np.full_like(c.x, 9.0), 0.12)
    skull.layers = lambda c, h: [(0.75, ROOT), (0.6 * c.rib, DEEP), (0.5 * c.bright, DEEP)]
    band.relief = lambda c: 0.35 * A.roped(c.y - c.height / 2, c.x, 0.06, 0.05, 0.10)
    for s in (-1, 1):  # small leaves and buds where the band passes the temples
        a = math.radians(40)
        at = (s * 0.735 * math.sin(a) * 1.06, -0.755 * math.cos(a) * 1.06, 0.20)
        parts.append(blade(f"Temple{s}", (s * 0.10, -0.775, 0.235), (s * 0.45, -0.70, 0.33), 0.15, (s * 0.3, -1, 0.1), curl=0.03, vs=(0, 0.35, 0.7, 1), back=False, thick=0.03))
        parts += berries(f"Bud{s}", [(at, (s * math.sin(a), -math.cos(a), 0))], 0.045)
    return parts


def his_torso():
    parts = worked(C.mithral_torso(), 0.05)
    waist = named(parts, "Waist")[0]
    waist.relief = lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.y / c.height * math.pi * 6))) * (np.abs(c.y / c.height - 0.5) > 0.18) + 0.35 * A.roped(c.y - c.height / 2, c.x, 0.034, 0.05, 0.10)
    for s in (-1, 1):  # leaves of wire beside the clasp
        parts.append(blade(f"Clasp{s}", (s * 0.06, -0.71, -0.50), (s * 0.44, -0.67, -0.40), 0.18, (0, -1, 0), curl=0.03, vs=(0, 0.35, 0.7, 1), back=False))
        parts += berries(f"Bud{s}", [((s * 0.52, -0.645, -0.52), (s * 0.2, -1, 0))], 0.048)
    pouch = named(parts, "SeedPouch")[0]
    pouch.layers = lambda c, h: cloth_leaves(c, scale=1.6)
    return parts + clasp(0.70, -0.665, 0.62)


def rosette(c):
    """One leaf of the ring: a broad rib in the middle and a gap at both sides, in shares of its width, so they narrow toward the button."""
    q = np.abs(c.u - 0.5)
    c.leaf_y = c.y
    c.gap = smooth(0.40, 0.49, q)
    c.bright = np.maximum(smooth(0.036, 0.014, c.eb), 0.7 * smooth(0.11, 0.03, q))
    return 0.022 * smooth(0.16, 0.0, q) - 0.022 * c.gap + ridge(c.eb - 0.013, 0.016, 0.014)


def his_pauldron():
    parts = worked(C.mithral_pauldron(), 0.05)
    cap = named(parts, "Cap")[0]  # almost hidden now, so a coarse one will do
    parts[parts.index(cap)] = limb("Cap", [(-0.04, 0.60, 0.60), (0.46, 0.605, 0.605), (0.74, 0.30, 0.30)], FULL, 3.8, us=9, vs=3, tone=DEEP, rims="b", thick=0.04, low=lambda th: 0.34 * (1 - window(th, -90, 50, 20)), layers=lambda c, h: [(0.8, ROOT)])
    for i, centre in enumerate((-50, -94, -138)):  # shorter leaves close the row beside the neck
        parts += worked([C.leaf(f"Inner{i}", [(0.30, 0.645, 0.665), (0.52, 0.635, 0.645), (0.74, 0.30, 0.30)], centre, 27, MI, n=3.6, us=3, belly=0.045)], 0.03)
    for i, centre in enumerate((-27, 207)):  # and one more on each corner toward the chest and the back
        parts += worked([C.leaf(f"Corner{i}", [(0.0, 0.665, 0.700), (0.26, 0.650, 0.675), (0.52, 0.60, 0.60)], centre, 25, DEEP, n=3.6, us=3, belly=0.045)], 0.04)
    # a rosette of small leaves runs up to the button, seen when the arm swings
    rows = [(0.60, 0.700, 0.700), (0.725, 0.51, 0.51), (0.815, 0.10, 0.10)]
    cuts = angles_of(rows, 3.6, np.arange(10) / 9)[0]
    for i, span in enumerate(zip(cuts, cuts[1:])):  # leaf by leaf: as one flat cone the ribs unrolled to slivers and came out saw-toothed
        leaf = leaf_ring(f"Rosette{i}", rows, 1, 0.09, MI, phase=0, n=3.6, vs=3, curl=0.02, steps=2, veins=False, tall=0.5, span=span)
        leaf.relief, leaf.layers = rosette, lambda c, h: [(0.90 * smooth(0.18, 0.5, c.y), ROOT), (c.bright, PALE), (0.7 * c.gap, SHADE)]
        parts.append(leaf)
    def closer(p):  # the leaves over the front of the arm lie flatter, or their points come through a fist raised in a sprint
        y = p[..., 1:2]
        return np.concatenate([p[..., :1], np.where(y < -0.62, -0.62 + 0.35 * (y + 0.62), y), p[..., 2:]], -1)
    for part in parts:
        part.moves.append(closer)
    lean(named(parts, "CoatSleeve")[0])
    knot = named(parts, "Knot")[0]
    parts[parts.index(knot)] = disc("Knot", (0, 0, 0.800), (0, 0.02, 1), 0.17, [(1, -0.03), (0.8, 0.04), (0, 0.05)], WIRE, 8, relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.v * math.pi * 4))))
    return parts + berries("Bud", [((0, 0, 0.840), (0, -0.15, 1))], 0.075)


def lean(part):
    """A lining hardly seen: the four stations beside its corners go."""
    part.us = np.delete(part.us, (1, 7, 9, 15))
    return part


def ribbed(c):
    return -0.008 * smooth(0.006, 0.0, np.abs(c.y % 0.12 - 0.06))


def his_bracer():
    parts = K._list([worked(C.mithral_bracer(), 0.045)])

    def shorter(p):  # the points end above the wrist, or a bent hand comes up through them
        return np.concatenate([p[..., :2], np.where(p[..., 2:] < 0.2, 0.2 - (0.2 - p[..., 2:]) * 0.80, p[..., 2:])], -1)
    for part in parts:
        if part.name.startswith("Leaf"):
            part.moves.append(shorter)
    parts = [A.lining(SAGE), limb("Sleeve", [(-0.50, 0.535, 0.535), (0.54, 0.555, 0.555)], FULL, 7, us=BOX, vs=2, tone=SAGE, rims="", relief=ribbed, layers=lambda c, h: cloth_leaves(c, scale=1.6)), bend(A.ELBOW)] + [p for p in K._list(parts) if not p.name.startswith(("Wire", "Sleeve", "Joint"))] + [C.bound("WireTop", 0.14, 0.645, 0.645, 3, us=RING)]  # the lower wire is the cuff, see his_glove
    return parts + berries("Bud", [((0.665, 0.0, 0.14), (1, 0, 0)), ((0.635, 0.0, -0.26), (1, 0, 0))], 0.055)


def his_glove():
    return [C.bound("Cuff", 0.30, 0.612, 0.612, 5, us=RING) if p.name == "Cuff" else p for p in K._list([worked(C.mithral_glove(), 0.03)])]


def his_cuisse():
    parts = worked(C.mithral_cuisse(), 0.045)
    return [lean(p) if p.name == "Quilt" else p for p in parts]


def his_greave():
    """The first cut's four leaves, bound close to the sock: standing off it, the tall one looked like a loose rod on a bent knee."""
    sock = limb("Sock", [(-0.60, 0.545, 0.545), (0.58, 0.555, 0.555)], FULL, 7, us=BOX, vs=2, tone=SAGE, rims="", relief=ribbed, layers=lambda c, h: cloth_leaves(c, scale=1.6))
    parts = [C.leaf(f"Leaf{centre}", [(top, 0.578, 0.580 if centre == 0 else 0.575), (0.1, 0.585, 0.588 if centre == 0 else 0.578), (-0.56, 0.570, 0.572)], centre, half, MI if centre == 0 else DEEP, n=6.5, us=5 if centre == 0 else 3, flip=True, belly=0.022) for centre, half, top in ((180, 34, 0.30), (92, 32, 0.36), (-92, 32, 0.36), (0, 52, 0.57))]
    parts = [sock, bend(A.KNEE)] + worked(parts[:3], 0.03) + worked(parts[3:], 0.0)
    parts += [C.bound("WireLow", -0.44, 0.603, 0.606, 4, us=RING), C.bound("WireTop", 0.12, 0.618, 0.626, 3, us=RING)]
    return parts + berries("Bud", [((0, -0.648, 0.12), (0, -1, 0))], 0.055)


def boot():
    """The first cut's shoe: its toe one veined leaf, a line of stitching round the sole."""
    parts = C.mithral_boot()
    toe = [p for p in parts if p.name == "Toe"][0]
    toe.relief = lambda c: veined(c, c.P[..., 0], c.P[..., 1] + 3, np.minimum(np.minimum(c.es, c.eb), c.et), 0.15)
    toe.layers = lambda c, h: [(0.85 * smooth(-0.55, 0.0, c.P[..., 1]), ROOT), (0.32 * c.rib, ROOT), (c.bright, PALE)]
    return parts


def woven(build, metal=False):
    """A builder whose cloth and leather lose the brushed grain: on wide plain sleeves it reads as wood. metal = the metal too, for flat lids."""
    def made():
        parts = K._list([build()])
        for part in parts:
            if metal or part.tone.metal == 0:
                part.tone = replace(part.tone, streak=0.0, mottle=part.tone.mottle * (1.0 if part.tone.metal else 0.4))
        return parts
    return made


HIS = {"Helm": his_helm, "Torso": his_torso, "Pauldron": his_pauldron, "Bracer": his_bracer, "Glove": his_glove, "Cuisse": his_cuisse, "Greave": his_greave, "Boot": boot}
HER = {"Helm": her_helm, "Torso": her_torso, "Pauldron": her_pauldron, "Bracer": her_bracer, "Glove": her_glove, "Cuisse": her_cuisse, "Greave": her_greave, "Boot": boot}
BUILDERS = {name: {piece: woven(build) for piece, build in pieces.items()} for name, pieces in (("Mithral", HIS), ("MithralLady", HER))}
DRAPES = {"Mithral": [("ArmingSkirtVine", "#B4C4A8")], "MithralLady": [("LeafPetals", "#FFFFFF")]}
HINGES = {}
_T = S.tables(BUILDERS, DRAPES)
_T.size.update(MithralLadyHelm=1024, MithralHelm=1024)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
