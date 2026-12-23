"""The legends, the female versions, first part: Uruk, the Long Grudge, the Mourner of the Wastes, the Appointed Hour.

Purpose: each lore armour of armour_legend.py cut anew for a woman who could have worn it; the same story, a silhouette of its own.
Uruk = a queen of the river cities: lapis scales, a fleece skirt in tiers, a fringed shawl on one shoulder, thin gold leaves over loose hair.
Long Grudge = the knight who came back: heavy rusted plate, a broken chain for a sash, a cloak mended over and over, half a visor left.
Mourner = a thin veil under a crown of dead twigs, a bodice of charred bark, a cloak of dead leaves almost to the ground.
Appointed Hour = a severe straight coat to the ankle, ruled like a ledger, eleven buttons and the thread of a twelfth, the broken ring of hours.
Dependencies: armour_legend.py (tones and motifs), armour_ladies_hunt.py (shared tailoring), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_head_fit
import armour_cuts as Q
import armour_hunt as H
import armour_ladies_hunt as L
import armour_lady_helms as W
import armour_legend as G
import armour_mithral as M
import armour_noble as N
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_regalia import cuneiform, fringe, shingle
from armour_smith import BOX, FULL, border, near
from plate import disc, groove, limb, noise, ribbon, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG
shade = Q.shade
rad = math.radians


# ===================================================================================== shared
def body(x, z, out=0.06, back=False):
    """A point `out` studs off a fitted body, in front (with the breast) or behind."""
    if not back:
        return L.chest(x, z, out)
    a, b = Y.girth(z, 1, out), Y.girth(z, 2, out)
    return (x, b * (1 - min(abs(x / a), 0.98) ** L.N) ** (1 / L.N), z)


def arm_plate(name, tone, rows, relief=None, layers=None, low=None, half=None, **kw):
    """A plate round the outside of the upper arm, or all round it when half is None."""
    span = FULL if half is None else (90 - half, 90 + half)
    return limb(name, rows, span, 5, us=BOX if half is None else 13, vs=len(rows), tone=tone, rims="b" if half is None else "btlr", back=True, thick=0.045, relief=relief, layers=layers, low=low or (L.CLEAR if half is None else None), **kw)


def flat_top(paint, z=0.735):
    """A pattern that runs up the sides of a shoulder would close in rings on its top; there it is laid flat, running on from the outer side."""
    if paint is None:
        return None

    def laid(c, *rest):
        top = c.P[..., 2] > z
        x, y = c.x, c.y
        c.x, c.y = np.where(top, c.P[..., 1], x), np.where(top, 0.95 + 0.55 - c.P[..., 0], y)
        out = paint(c, *rest)
        c.x, c.y = x, y
        return out
    return laid


def cap(tone, relief=None, layers=None, foot=0.28, out=0.02, name="Cap", **kw):
    relief, layers = flat_top(relief), flat_top(layers)
    return L.shoulder(name, tone, foot, out, relief=relief, layers=layers, **kw)


def forearm(tone, relief=None, layers=None, high=0.18, name="Guard", rows=((-0.46, 0.560, 0.560), (-0.14, 0.588, 0.588), (0.10, 0.606, 0.612)), **kw):
    return limb(name, list(rows), FULL, 14, us=BOX, vs=kw.pop("vs", 4), tone=tone, rims="bt", back=True, thick=0.045, high=lambda th: high * np.clip(1 - near(th, 90) / 52, 0, 1), relief=relief, layers=layers, **kw)


def shin(tone, relief=None, layers=None, high=0.12, name="Shin", **kw):
    """A slim closed greave ending under the knee, pointed in front."""
    return limb(name, [(-0.58, 0.556, 0.560), (-0.10, 0.574, 0.592), (0.18, 0.584, 0.604)], FULL, 13, us=[-180, -146, -124, -108, -90, -72, -56, -34, -16, 0, 16, 34, 56, 72, 90, 108, 124, 146, 180], vs=4, tone=tone, rims="bt", back=True, thick=0.04,
                high=lambda th: high * np.clip(1 - near(th, 0) / 36, 0, 1), bulge=lambda th, z: 0.030 * np.exp(-(near(th, 0) / 16) ** 2), relief=relief, layers=layers, **kw)


def front_buttons(line, tone, out=0.05, r=0.034):
    return L.buttons(line, tone, out, r, 8)


# ===================================================================================== Uruk: the queen of the river cities
GOLD, LAPIS, IVORY, RED = G.UR_GOLD, G.UR_LAPIS, G.UR_IVORY, G.URUK.cloth


def lapis_scales(c):
    c.s = shingle(c, 0.150, 0.075, 0.9)
    return 0.030 * c.s


def bead_string(name, pts, r=0.026, us=41, step=0.11, tone=LAPIS):
    """Lapis and gold beads on one thread."""
    return roll(name, pts, r, tone, us=us, sides=5, relief=lambda c: 0.012 * np.abs(np.sin(c.y / step * math.pi)), layers=lambda c, h: [((c.y / step).astype(int) % 3 == 0, GOLD)])


def uruk_helm():
    """No cap: three wreaths of thin gold leaves on beaded threads over loose hair, great crescent earrings, and a comb with five golden flowers behind."""
    parts = []
    vein = lambda c: 0.012 * smooth(0.10, 0.0, np.abs(c.u - 0.5)) + 0.006 * np.abs(np.sin(c.v * 22))
    for row, (z, count, long, wide) in enumerate(((0.620, 12, 0.20, 0.150), (0.475, 17, 0.20, 0.145), (0.330, 21, 0.165, 0.130))):
        ring = [tuple(W.skin(t, z - (0.05 * smooth(60, 170, near(np.array(float(t)), 0))), 0.022)) for t in np.linspace(-180, 180, 25)]
        parts.append(bead_string(f"Thread{row}", ring, 0.024, 33))
        for i in range(count):
            t = -180 + 360 * (i + 0.5 * (row % 2)) / count
            if row == 2 and near(np.array(float(t)), 180) < 40:
                continue
            drop = 0.05 * float(smooth(60, 170, near(np.array(float(t)), 0)))
            reach = long * (0.86 if i % 2 else 1.0)
            root, tip = W.skin(t, z - drop, 0.024), W.skin(t * 1.01, z - drop - reach, 0.030 if row == 2 else 0.040)
            o = (math.sin(rad(t)), -math.cos(rad(t)), 0.15)
            parts.append(shard(f"Leaf{row}{i}", tuple(root), tuple(tip), wide, GOLD, o, thick=0.020, belly=0.45, us=3, vs=(0, 0.45, 1), rims="", back=True, relief=vein))
    for p in parts:  # drawn in beside and behind the head, where the hair is thinner than W.skin()
        p.moves.append(lambda q: q - np.stack([q[..., 0], q[..., 1] - Y.SNUG[1], 0 * q[..., 2]], -1) * (0.085 * smooth(20, 75, np.degrees(np.arctan2(np.abs(q[..., 0]), -(q[..., 1] - Y.SNUG[1])))))[..., None])
    # the comb: a gold plate behind the crown, five stems, five flowers
    foot = np.array((0, 0.62, 0.50))
    parts.append(K.panel("Comb", tuple(foot), [(-0.20, 0.20, 0.10), (0.05, 0.23, 0.08), (0.26, 0.32, 0.06)], GOLD, us=7, bow=0.02, rims="btlr", back=True, thick=0.05, relief=lambda c: border(c, 0.030, 0.014, 0.010)[0] + 0.010 * np.sin(c.y * 60) * (c.e > 0.04)))
    for i, (turn, long) in enumerate(((-58, 0.60), (-30, 0.74), (0, 0.82), (30, 0.74), (58, 0.60))):
        way = np.array((math.sin(rad(turn)), 0.10, math.cos(rad(turn))))
        a, b = foot + (0.42 * math.sin(rad(turn)) * 0.6, 0.06, 0.20), foot + (0, 0.06, 0.06) + way * long
        parts.append(roll(f"Stem{i}", [tuple(a), tuple((a + b) / 2 + (0, 0.02, 0)), tuple(b)], 0.026, GOLD, us=4, sides=5))
        parts.append(G.rosette(f"Flower{i}", tuple(b + (0, -0.02, 0)), (0.12 * math.sin(rad(turn)), -1, 0.1), 0.150, 8))
        parts.append(disc(f"FlowerBack{i}", tuple(b + (0, 0.015, 0)), (0, 1, 0), 0.140, [(1, 0.0), (0.7, 0.03), (0, 0.04)], GOLD, 16))
        parts.append(disc(f"FlowerEye{i}", tuple(b + (0, -0.095, 0.008)), (0, -1, 0.1), 0.042, [(1, 0), (0, 0.02)], LAPIS, 8))
    for s in (-1, 1):  # double crescents at the ears
        at = W.skin(s * 78, -0.05, 0.075)
        parts.append(roll(f"Hook{s}", [tuple(W.skin(s * 78, 0.22, 0.05)), tuple(at + (s * 0.015, 0, 0.12)), tuple(at + (0, 0, -0.02))], 0.018, GOLD, us=4, sides=5))
        for k in (0, 1):
            parts.append(Q.crescent(f"Moon{s}{k}", GOLD, 0.125, 60, 0.060, tuple(at + (s * 0.03 * k, -0.05 + 0.09 * k, -0.17)), (s * 0.55, -1, 0) if k == 0 else (s, -0.35, 0), back=True))
    # the willow leaf on the brow
    parts.append(G.rosette("Brow", tuple(W.skin(0, 0.345, 0.045)), (0, -1, 0.05), 0.100, 8))
    return parts


def shawl(c):
    return 0.026 * np.abs(np.sin(c.y * 15 + 0.4 * np.sin(c.x * 3))) + 0.012 * smooth(0.050, 0.042, c.eb)


def uruk_torso():
    """Lapis scales under a red shawl that runs from the left shoulder round the waist."""
    parts = [Y.bodice(IVORY), Y.neck(IVORY, 0.84)]
    trim = lambda c: smooth(0.062, 0.054, np.minimum(c.eb, c.et))
    parts.append(L.fitted("Scales", LAPIS, 0.055, -0.62, 0.80, relief=lambda c: lapis_scales(c) * (1 - trim(c)) + 0.022 * trim(c), layers=lambda c, h: [(0.95 * smooth(0.90, 0.98, c.s) * (1 - trim(c)), GOLD), (trim(c), GOLD)]))
    # a collar of beads lying on the breast
    for i, (z, r) in enumerate(((0.66, 0.0), (0.56, 0.02), (0.46, 0.04))):
        xs = np.linspace(-1, 1, 15) * (0.44 + 0.05 * i)
        parts.append(bead_string(f"Collar{i}", [tuple(np.array(body(x, z + 0.55 * x * x, 0.090))) for x in xs], 0.032, 29, 0.10, LAPIS if i % 2 == 0 else GOLD))
    lines = {0: [(0.80, 0.66), (0.52, 0.44), (0.14, 0.12), (-0.28, -0.18), (-0.66, -0.44)], 1: [(0.80, 0.66), (0.50, 0.42), (0.06, 0.08), (-0.36, -0.22), (-0.70, -0.46)]}
    for k, way in lines.items():
        path = [body(x, z, 0.115, k == 1) for x, z in way]
        parts.append(ribbon(f"Shawl{k}", path[::-1] if k else path, lambda u: np.interp(u, [0, 1], [0.44, 0.30] if not k else [0.30, 0.44]), RED, across=(0.60, 0, -0.80), us=11, vs=5, bow=0.05, thick=0.045, rims="bt", back=True, relief=shawl, layers=lambda c, h: [(smooth(0.055, 0.046, np.minimum(c.eb, c.et)), GOLD)]))
    pin = body(0.40, 0.36, 0.185)
    parts += [G.rosette("Star", pin, (0.25, -1, 0.05), 0.200, 12), disc("StarEye", (pin[0], pin[1] - 0.10, pin[2]), (0.25, -1, 0.05), 0.050, [(1, 0), (0, 0.025)], LAPIS, 10)]
    parts.append(Y.yoke(IVORY))
    parts.append(Y.ring("Belt", -0.60, 0.22, 0.085, GOLD, lip=0.0, rims="bt", back=True, thick=0.05, relief=lambda c: border(c, 0.024, 0.012, 0.010, "bt")[0], layers=lambda c, h: [(((c.x % 0.22) < 0.11) * smooth(0.036, 0.042, np.minimum(c.eb, c.et)), LAPIS)]))
    # the shawl's loose end on the right hip, its fringe cut long
    end = [body(-0.62, -0.44, 0.150), (-0.72, -0.72, -0.72), (-0.74, -0.77, -1.02)]
    parts.append(ribbon("ShawlEnd", end, lambda u: np.interp(u, [0, 1], [0.24, 0.36]), RED, across=(1, 0.30, 0), us=6, vs=4, bow=0.05, thick=0.04, rims="btlr", back=True, relief=lambda c: 0.022 * np.abs(np.sin(c.x * 17)), layers=lambda c, h: [(np.maximum(smooth(0.045, 0.036, np.minimum(c.eb, c.et)), smooth(0.90, 0.93, c.u)), GOLD)]))
    return parts


def weave(c, step=0.24):
    """Lozenges and thin lines woven in gold thread."""
    x, y = np.abs((c.x / step) % 1 - 0.5) * step, np.abs((c.y / (step * 1.25)) % 1 - 0.5) * step * 1.25
    d = x + 0.9 * y
    return np.maximum(np.maximum(smooth(0.030, 0.022, d), smooth(0.009, 0.005, np.abs(d - 0.066))), smooth(0.009, 0.005, np.abs(y - 0.143))) * smooth(0.11, 0.13, c.eb)


def uruk_arm(left=False):
    if not left:  # the free arm: a small golden cap over a short pleated sleeve
        sun = lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 26)) * smooth(0.02, 0.10, c.eb)
        return [Y.sleeve(IVORY, relief=lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 22))), cap(LAPIS, lambda c: lapis_scales(c) + 0.020 * smooth(0.055, 0.046, c.eb), lambda c, h: [(0.95 * smooth(0.90, 0.98, c.s), GOLD), (smooth(0.055, 0.046, c.eb), GOLD)]), G.rosette("Boss", (0.655, 0, 0.50), (1, 0, 0.25), 0.150, 8), bead_string("Armlet", [(0.555 * a, 0.555 * b, -0.10) for a, b in _square(21)], 0.030, 31)]
    lay = [(-0.10, 0.690, 0.675), (0.20, 0.690, 0.675), (0.48, 0.665, 0.655), (0.68, 0.585, 0.580), (0.80, 0.33, 0.33), (0.835, 0.004, 0.004)]
    return [Y.sleeve(IVORY, relief=lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 22))),
            limb("Shawl", lay, FULL, 4.4, us=21, vs=7, tone=RED, rims="b", back=True, thick=0.045, low=lambda th: 0.34 * A.window(th, -90, 50, 24), relief=flat_top(lambda c: 0.012 * weave(c) + 0.034 * smooth(0.098, 0.088, c.eb) + 0.014 * np.abs(np.sin(c.x * 30)) * smooth(0.078, 0.070, c.eb) * smooth(0.020, 0.028, c.eb)), layers=flat_top(lambda c, h: [(0.85 * weave(c), GOLD), (smooth(0.098, 0.088, c.eb), GOLD)])),
            fringe("Fringe", IVORY, [(-0.40, 0.705, 0.690), (-0.06, 0.680, 0.665)], (-38, 218), 4.4, 29, 0.08), G.rosette("Boss", (0.705, 0, 0.30), (1, 0, 0.10), 0.160, 8)]


def _square(count, n=8):
    """Unit directions round a square limb."""
    out = []
    for t in np.linspace(0, 2 * math.pi, count):
        k = (abs(math.sin(t)) ** n + abs(math.cos(t)) ** n) ** (-1 / n)
        out.append((math.sin(t) * k, -math.cos(t) * k))
    return out


def uruk_bracer():
    press = lambda c: cuneiform(c, 0.13) * smooth(0.075, 0.095, np.minimum(c.eb, c.et))
    return [*Y.under(IVORY), Y.drum(A.ELBOW, IVORY), forearm(GOLD, lambda c: border(c, 0.045, 0.018, 0.012, "bt")[0] - 0.016 * press(c), lambda c, h: [(press(c), A.BLACK), (smooth(0.060, 0.052, np.minimum(c.eb, c.et)) * smooth(0.014, 0.022, np.minimum(c.eb, c.et)), LAPIS)], 0.10), G.rosette("Wrist", (0.625, 0, -0.16), (1, 0, 0), 0.130, 8)]


def uruk_cuisse():
    return [Y.hose(IVORY, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 20)))]


def uruk_greave():
    """Greaves of golden scales with a lapis edge above and below, a star under the knee."""
    rim = lambda c: smooth(0.066, 0.058, np.minimum(c.eb, c.et))

    def scales(c):
        c.s = shingle(c, 0.170, 0.080, 0.9)
        return 0.032 * c.s * (1 - rim(c)) + 0.022 * rim(c) + border(c, 0.030, 0.010, 0.008, "bt")[0]
    return [Y.hose(IVORY, True), Y.drum(A.KNEE, IVORY), shin(GOLD, scales, lambda c, h: [(0.55 * smooth(0.30, 0.12, c.s) * (1 - rim(c)), shade(GOLD, 0.45)), (rim(c) * smooth(0.012, 0.018, np.minimum(c.eb, c.et)), LAPIS)], 0.13), G.rosette("Star", (0, -0.655, 0.10), (0, -1, 0.05), 0.140, 8)]


# ===================================================================================== the Long Grudge: the knight who came back
IRON, RUST, BROWN, LINK, RIM = G.TH_IRON, G.TH_RUST, G.TH_BROWN, G.TH_LINK, G.THANE.rim


def worn(c, sides="b"):
    """Rusted plate with a rolled edge."""
    return G.eaten(c) + border(c, 0.036, 0.018, 0.012, sides)[0]


def grudge_helm():
    """A great helm the last blow took half of: the right half of the visor still rides before her eye, the left is gone and her hair falls out."""
    def foot(th):
        th = np.asarray(th, float)
        bite = 0.035 * np.sin(th * 0.9) + 0.030 * np.sin(th * 0.37 + 1)
        open_ = smooth(-4, 2, th) * smooth(66, 58, th)  # the broken side
        return -0.80 + 0.17 * smooth(60, 20, near(th, 0)) * (th < 0) + open_ * (0.83 + bite) + 0.28 * smooth(58, 66, th) * smooth(118, 106, th) + 0.10 * smooth(110, 150, near(th, 0))
    crack = lambda c: smooth(0.020, 0.006, np.abs(c.P[..., 0] - 0.18 - 0.07 * np.sin(c.P[..., 2] * 11) - 0.04 * np.sin(c.P[..., 2] * 27))) * (c.P[..., 1] < 0.1) * (c.P[..., 2] > 0.2)

    def slot(c):
        x, z = c.P[..., 0], c.P[..., 2]
        front = c.P[..., 1] < -0.3
        eye = smooth(0.050, 0.040, np.abs(z - 0.055)) * smooth(-0.07, -0.09, x) * smooth(-0.52, -0.50, x) * front
        holes = front * np.max([smooth(0.030, 0.022, np.hypot(x + a, z - b)) for a in (0.16, 0.27, 0.38) for b in (-0.18, -0.28, -0.38)], axis=0)
        return eye, holes

    def relief(c):
        eye, holes = slot(c)
        x, z = c.P[..., 0], c.P[..., 2]
        lip = smooth(0.085, 0.060, np.abs(z - 0.055)) * smooth(-0.04, -0.06, x) * (c.P[..., 1] < -0.3)
        return worn(c) - 0.035 * crack(c) + 0.022 * lip - 0.050 * eye - 0.030 * holes
    us = [-180, -150, -120, -95, -75, -60, -48, -36, -24, -12, -4, 2, 10, 18, 26, 34, 42, 50, 58, 66, 78, 95, 120, 150, 180]
    rows = [(0.200, 0.795, 0.735), (0.38, 0.795, 0.740), (0.56, 0.735, 0.690), (0.69, 0.560, 0.530), (0.765, 0.300, 0.290), (0.785, 0.004, 0.004)]
    parts = [limb("Helm", rows, FULL, 2.4, us=us, vs=[0, 0.12, 0.24, 0.38, 0.52, 0.66, 0.80, 0.90, 1], tone=IRON, at=SNUG, rims="b", back=True, thick=0.05, low=foot, relief=relief, layers=lambda c, h: [*G.rusted(c, h), (crack(c), A.BLACK), (np.maximum(*slot(c)), A.BLACK)])]
    # the crack is held by three iron staples
    for i, z in enumerate((0.36, 0.50, 0.63)):
        t = [math.degrees(math.asin(np.clip((0.18 + 0.07 * math.sin(z * 11) + d) / 0.76, -1, 1))) for d in (-0.13, 0, 0.13)]
        parts.append(roll(f"Staple{i}", [tuple(W.skin(k, z, 0.075)) for k in t], 0.030, RIM, us=4, sides=5))
    comb = [(0, -0.50, 0.66), (0, -0.25, 0.80), (0, 0.10, 0.83), (0, 0.45, 0.74), (0, 0.66, 0.52)]
    parts.append(roll("Ridge", comb, 0.045, RIM, us=9, sides=6, relief=lambda c: 1.0 * G.eaten(c)))
    # a chain riveted at the temple still hangs down beside her face
    at = W.skin(70, 0.10, 0.10)
    parts += [disc("Rivet", tuple(at), (1, -0.4, 0), 0.080, [(1, -0.03), (0.9, 0.035), (0, 0.055)], RIM, 10), *G.links("Chain", [tuple(at + (0.03, -0.03, -0.04)), tuple(at + (0.05, -0.05, -0.34)), tuple(at + (0.03, -0.06, -0.62))], 5, LINK, 0.070, True)]
    return parts


def grudge_torso():
    """A breastplate that lay in chains for ages; the longest chain is now her sash."""
    parts = [Y.bodice(BROWN), Y.neck(BROWN, 0.84)]
    stain = lambda c, h: [*G.rusted(c, h), (0.85 * G.runs(c.P[..., 0], 0.66 * c.P[..., 0] + 0.10 - c.P[..., 2], 0.42, 7) * (c.P[..., 1] < 0), RUST)]
    parts.append(L.fitted("Plate", IRON, 0.060, -0.42, 0.78, relief=lambda c: worn(c, "bt") + 0.018 * smooth(0.05, 0.0, np.abs(c.P[..., 0])), layers=stain))
    for i, (z, out) in enumerate(((-0.52, 0.100), (-0.70, 0.130), (-0.88, 0.165))):  # three narrow hoops over the hips
        parts.append(Y.ring(f"Hoop{i}", z, 0.215, out, IRON, lip=0.03, rims="bt", back=True, thick=0.045, relief=worn, layers=G.rusted, low=lambda th: -0.05 * np.clip(1 - near(th, 0) / 45, 0, 1)))
    # where the blade went in: a plate riveted over the scar
    seat = body(0.30, 0.40, 0.085)
    parts.append(K.panel("Mend", (0.30, seat[1] + 0.03, 0.30), [(-0.17, 0.15, 0.0), (0.0, 0.18, 0.0), (0.17, 0.14, 0.02)], RIM, us=5, bow=0.05, rims="btlr", back=True, thick=0.04, lean=(0.06, 0), relief=lambda c: G.eaten(c) + 0.020 * np.max([smooth(0.030, 0.012, np.hypot(c.x - a * c.width, c.y - b * c.height)) for a in (0.13, 0.87) for b in (0.14, 0.86)], axis=0)))
    line = lambda back: [body(x, 0.10 + 0.62 * x, 0.140, back) for x in np.linspace(-0.80, 0.86, 9)]
    parts += G.links("Sash", line(False), 10, LINK, 0.105)
    parts += G.links("SashBack", line(True), 9, LINK, 0.105)
    hang = body(-0.80, -0.40, 0.150)
    parts += G.links("Loose", [hang, (-0.90, -0.62, -0.72), (-0.86, -0.66, -1.10)], 5, LINK, 0.105, True)
    parts.append(Y.yoke(BROWN))
    parts.append(limb("Gorget", [(0.72, 0.760, 0.600), (0.86, 0.700, 0.590), (1.00, 0.710, 0.640)], FULL, 2.8, us=17, vs=4, tone=IRON, rims="bt", back=True, thick=0.045, relief=lambda c: worn(c, "bt"), layers=G.rusted))
    return parts


def grudge_pauldron():
    """Three heavy lames; the lowest has lost a corner."""
    parts = [Y.sleeve(BROWN)]
    for i, (z, r) in enumerate(((-0.22, 0.655), (-0.02, 0.672), (0.18, 0.688))):
        gone = (lambda th: 0.16 * smooth(30, 8, np.abs(np.asarray(th) - 138))) if i == 0 else None
        parts.append(arm_plate(f"Lame{i}", IRON, [(z, r + 0.02, r + 0.01), (z + 0.14, r + 0.004, r - 0.006), (z + 0.26, r - 0.02, r - 0.03)], lambda c: worn(c, "blr"), G.rusted, gone, 84))
    return parts + [cap(IRON, lambda c: worn(c) + 0.020 * smooth(0.035, 0.0, np.abs(c.P[..., 1])), G.rusted, 0.36, 0.075), roll("Ring", [(0.735 + 0.060 * math.sin(t), 0.085 * math.cos(t), 0.36 + 0.085 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 11)], 0.022, LINK, us=11, sides=5, closed=True)]


def grudge_bracer():
    return [*Y.under(BROWN), Y.drum(A.ELBOW, BROWN), forearm(IRON, lambda c: worn(c, "bt") + groove(np.abs(c.y - 0.20), 0.012, 0.012), G.rusted, 0.24), *[roll(f"Strap{i}", [(0.590 * a, 0.590 * b, z) for a, b in _square(17)], 0.022, G.THANE.leather, us=17, sides=5) for i, z in enumerate((-0.30, -0.08))]]


def grudge_cuisse():
    return [Y.hose(BROWN), limb("Tasset", [(-0.30, 0.590, 0.600), (0.10, 0.590, 0.605), (0.42, 0.575, 0.590)], (-62, 100), 10, us=[-62, -52, -40, -16, 8, 40, 54, 72, 90, 100], vs=4, tone=IRON, rims="btlr", back=True, thick=0.045, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=lambda c: worn(c, "blr"), layers=G.rusted)]


def grudge_greave():
    knee = limb("Knee", [(0.16, 0.590, 0.620), (0.34, 0.605, 0.665), (0.50, 0.580, 0.625)], (-58, 58), 7, us=9, vs=5, tone=IRON, rims="btlr", back=True, thick=0.045, high=lambda th: 0.05 * np.clip(1 - near(th, 0) / 30, 0, 1), relief=lambda c: worn(c, "btlr") + 0.03 * smooth(0.06, 0.0, np.abs(c.P[..., 0])), layers=G.rusted)
    return [Y.hose(BROWN, True), Y.drum(A.KNEE, BROWN), shin(IRON, lambda c: worn(c, "bt"), G.rusted, 0.0), knee]


# ===================================================================================== the Mourner of the Wastes
ASH, COAL, PALE = G.AS_GREY, G.AS_COAL, G.AS_PALE
VEIL = shade(PALE, 0.86)


def mourner_helm():
    """A thin mourning veil set back on her hair, spread in loose folds over both shoulders; a crown of many short dead twigs holds it, one leaf of them green."""
    ahead = rad(20)  # the veil's crown point lies a little before the top of the head, so its two edges fall like a mantilla

    def fall(u, v):
        s = 2 * u - 1
        th = np.pi + s * rad(118)  # behind her, from ear to ear
        flat = np.stack([-np.sin(th), -np.cos(th), 0 * u], -1)
        up = np.array((0, -math.sin(ahead), math.cos(ahead)))
        k = np.clip(v / 0.36, 0, 1)
        d = up * np.cos(k * np.pi / 2)[..., None] + flat * np.sin(k * np.pi / 2)[..., None]
        rho = (np.abs(d[..., 0] / 0.788) ** 2.5 + np.abs(d[..., 1] / 0.742) ** 2.5 + np.abs(d[..., 2] / 0.790) ** 2.5) ** (-1 / 2.5)
        dome = d * rho[..., None] + np.array((0, SNUG[1], 0))
        w = np.clip((v - 0.36) / 0.64, 0, 1)  # from the ears down it hangs free
        deep = 0.074 * smooth(0.0, 0.7, w) * (np.cos(s * 9.5 * np.pi + 1.1 * np.sin(s * 5 + 0.6) + 0.5 * w) + 0.45 * np.cos(s * 5.3 * np.pi + 1.0)) / 1.2
        side = np.abs(flat[..., 0]) ** 1.4
        wide = 0.50 * smooth(0.38, 1.0, w) * side + 0.28 * w * np.clip(flat[..., 1], 0, 1) + 0.075 * smooth(0.0, 0.35, w)
        foot = 0.94 + 0.42 * np.clip(flat[..., 1], 0, 1) ** 1.5 + 0.10 * np.sin(s * 7 + 0.8) + 0.05 * np.sin(s * 17)
        return dome + flat * (wide + deep)[..., None] + np.stack([0 * u, 0 * u, -foot * w], -1)
    seam = lambda c: np.minimum(c.eb, c.es)

    def sewn(c):  # a hem turned over once and sewn down by hand
        d, along = seam(c), np.where(c.eb < c.es, c.x, c.y)
        c.hem, c.thread = smooth(0.078, 0.070, d), smooth(0.012, 0.007, np.abs((along / 0.085 + d * 5) % 1 - 0.5) * 0.085) * smooth(0.030, 0.036, d) * smooth(0.098, 0.090, d)
        return 0.012 * c.hem + 0.010 * c.thread
    parts = [K.surface("Veil", fall, 49, [0, 0.12, 0.24, 0.36, 0.48, 0.61, 0.74, 0.87, 1], VEIL, thick=0.014, rims="blr", back=True, flip=True, relief=lambda c: sewn(c) + 0.006 * noise(c.x, c.y, 3, 4), layers=lambda c, h: [(0.28 * c.hem, ASH), (0.9 * c.thread, COAL)])]
    parts.append(limb("Under", [(0.22, 0.735, 0.704), (0.42, 0.728, 0.712), (0.55, 0.640, 0.700), (0.64, 0.490, 0.570), (0.70, 0.260, 0.320), (0.725, 0.004, 0.004)], (-84, 84), 2.2, us=13, vs=6, tone=replace(H.leather("#2A2628"), rough=0.9), at=SNUG, rims="", relief=lambda c: 0.010 * np.sin(c.u * 2 * math.pi * 26)))  # a close linen cap, all her hair gathered under it
    # the crown: three thin branches twisted together, short twigs standing out of them all the way round, no two alike
    rough = lambda c: 0.010 * np.sin(c.y * 40 + 3 * np.sin(c.u * 2 * math.pi)) + 0.008 * noise(c.x, c.y, 8, 3)
    around = lambda t, z, off: W.skin(t, z, 0.020 + off)  # pressed on the forehead in front, on the veil behind
    for k in range(3):
        parts.append(roll(f"Bind{k}", [tuple(around(t, 0.40 + 0.050 * math.sin(rad(t) * 5 + k * 2.1), 0.022 * math.cos(rad(t) * 5 + k * 2.1))) for t in np.linspace(-180, 180, 41)], 0.034, COAL, us=41, sides=5, closed=True, relief=rough))
    dice = lambda i, a: math.sin(i * a + 0.7) * 43758.5453 % 1
    count = 34
    for i in range(count):
        t = -180 + 360 * (i + 0.7 * dice(i, 3.1)) / count
        tall, lean, out = 0.22 + 0.40 * dice(i, 5.3), 26 * (dice(i, 7.7) - 0.5), 0.02 + 0.10 * dice(i, 2.3)
        if near(np.array(t), 0) < 40:
            tall, out = min(tall, 0.40), 0.0  # over the forehead they stand straight up
        a, m, b = (np.array(around(t + lean * k, 0.40, out * k)) + (0, 0, tall * k) for k in (0, 0.5, 1))
        m += np.array(around(t + 90, 0, 0)) * 0.035 * (1 if i % 2 else -1)
        parts.append(G.horn(f"Twig{i}", [tuple(a), tuple(m), tuple(b)], 0.030 + 0.012 * dice(i, 9.1), COAL, 5, 4, relief=rough))
        if i % 2 == 0:
            way = 1 if dice(i, 4.4) > 0.5 else -1
            parts.append(G.horn(f"Fork{i}", [tuple(m), tuple((m + b) / 2 + np.array(around(t + 90, 0, 0)) * 0.09 * way), tuple(b + np.array(around(t + 90, 0, 0)) * 0.17 * way + (0, 0, -0.06 * dice(i, 6.1)))], 0.022, COAL, 4, 4))
    for i, (t, to, z) in enumerate(((-58, -34, 0.36), (-36, -11, 0.40), (36, 11, 0.40), (58, 34, 0.36))):  # burnt leaves lying flat along the brow
        o = (math.sin(rad((t + to) / 2)), -math.cos(rad((t + to) / 2)), 0.0)
        parts.append(G.jungle(f"Leaf{i}", tuple(around(t, z, 0.040)), tuple(around(to, z - 0.05, 0.034)), 0.17, o))
    parts.append(shard("Green", tuple(around(-9, 0.46, 0.046)), tuple(around(9, 0.33, 0.046)), 0.15, GREEN, (0, -1, 0), thick=0.022, us=3, rims="btlr", back=True))  # the one leaf the fire missed
    return parts


GREEN = K.Tone("#4E7A3A", "#8FBF6A", "#1E3216", rough=0.6, metal=0.0, streak=0, mottle=0.1, edge=0.3)


def mourner_torso():
    """A bodice of charred bark over grey linen, its leaves lying outward from the throat; an ash rope wound twice round the waist."""
    linen = shade(ASH, 0.85)
    parts = [Y.bodice(linen), Y.neck(linen, 0.84)]
    parts.append(L.fitted("Bark", COAL, 0.052, -0.60, 0.46, relief=G.bark, layers=G.ASHY, high=lambda th: 0.16 * np.abs(np.sin(np.radians(th) * 3.5)) - 0.12 * smooth(26, 0, near(th, 0)), rims="bt"))
    parts.append(L.fitted("Shift", linen, 0.030, 0.10, 0.82, relief=lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 24)) * smooth(0, 0.3, c.v)))
    for i, (x, z, tx, tz, w) in enumerate(((0.34, 0.74, 0.92, 0.50, 0.34), (0.28, 0.66, 0.74, 0.24, 0.34), (0.16, 0.60, 0.40, 0.08, 0.32), (0.05, 0.58, 0.10, 0.02, 0.30))):
        for s in (-1, 1):
            for back in (False, True):
                if back and (i == 0 or i == 3 and s > 0):  # behind, the veil lies where the outer leaves would stand
                    continue
                a, b = np.array(body(s * x, z, 0.075 + 0.016 * (3 - i), back)), np.array(body(s * min(tx, 0.86), tz, 0.100 + 0.020 * (3 - i), back))
                parts.append(G.jungle(f"Leaf{i}{s}{int(back)}", tuple(a), tuple(b), w, (s * 0.2, 1 if back else -1, 0.1)))
    rope = lambda c: 0.022 * np.sin(c.u * 2 * math.pi * 2 + c.y * 30)
    parts += [Y.roll_round("Rope0", -0.46, 0.095, 0.050, PALE, relief=rope), Y.roll_round("Rope1", -0.56, 0.100, 0.050, PALE, relief=rope)]
    for s, long in ((-1, 0.62), (1, 0.80)):
        parts.append(roll(f"End{s}", [(0.16 + 0.04 * s, -0.66, -0.50), (0.18 + 0.07 * s, -0.72, -0.50 - long * 0.5), (0.18 + 0.09 * s, -0.75, -0.50 - long)], lambda u: np.interp(u, [0, 0.88, 0.92, 1], [0.034, 0.034, 0.055, 0.030]), PALE, us=8, sides=6, relief=rope))
    parts.append(disc("Knot", (0.16, -0.68, -0.51), (0, -1, 0), 0.090, [(1, -0.05), (0.8, 0.03), (0, 0.06)], PALE, 9, relief=lambda c: 0.012 * np.sin(c.u * 19 + c.v * 9)))
    return parts + [Y.yoke(linen)]


def mourner_pauldron():
    """A thin grey sleeve under four dead leaves folded over the shoulder."""
    linen = shade(ASH, 0.85)
    parts = [Y.sleeve(linen, relief=lambda c: 0.020 * np.abs(np.sin(c.u * math.pi * 15 + np.sin(c.v * 5)))), cap(COAL, lambda c: G.bark(c) * smooth(0.62, 0.40, c.v), G.ASHY, 0.44, 0.0)]
    for i, (t, foot, w) in enumerate(((90, -0.30, 0.44), (48, -0.14, 0.40), (132, -0.14, 0.40), (14, 0.08, 0.32), (150, 0.10, 0.30))):
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(G.jungle(f"Leaf{i}", (0.46 * s, 0.46 * k, 0.735 + 0.02 * (i == 0)), (0.735 * s, 0.735 * k, foot + 0.10), w, (s, k, 0.45)))
    return parts


def mourner_bracer():
    linen = shade(ASH, 0.85)
    wide = limb("Bell", [(-0.42, 0.700, 0.690), (-0.12, 0.620, 0.615), (0.08, 0.560, 0.560)], FULL, 6, us=21, vs=4, tone=ASH, rims="b", back=True, thick=0.03, low=lambda th: -0.05 * np.abs(np.sin(np.radians(th) * 4)) - 0.14 * A.window(th, 90, 60, 40), relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 14)) * (1 - 0.6 * c.v), layers=lambda c, h: [(0.7 * smooth(0.11, 0.0, c.eb), COAL)])
    return [*Y.under(linen), Y.drum(A.ELBOW, linen), wide, limb("Bark", [(-0.50, 0.552, 0.552), (-0.30, 0.566, 0.566)], FULL, 14, us=BOX, vs=2, tone=COAL, rims="bt", back=True, thick=0.04, relief=G.bark, layers=G.ASHY)]


def mourner_cuisse():
    return [Y.hose(shade(ASH, 0.7), relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 15)))]


def mourner_greave():
    grey = shade(ASH, 0.7)
    bind = lambda c: 0.022 * np.abs(np.sin((c.y / 0.13 + 0.5 * c.u) * math.pi)) ** 0.7
    return [Y.hose(grey, True), Y.drum(A.KNEE, grey), shin(shade(ASH, 0.9), bind, lambda c, h: [(0.45 * smooth(0.010, 0.0, bind(c)), COAL)], 0.0, "Wraps"), limb("Bark", [(-0.46, 0.590, 0.606), (0.0, 0.602, 0.626), (0.24, 0.600, 0.626)], (-36, 36), 13, us=7, vs=4, tone=COAL, rims="btlr", back=True, thick=0.045, high=lambda th: 0.16 * np.abs(np.sin(np.radians(np.asarray(th) + 7) * 6)), relief=G.bark, layers=G.ASHY)]


# ===================================================================================== the Appointed Hour
BLACK, BONE, SILVER = G.DE_BLACK, G.DE_BONE, G.DE_SILVER


def ruled(c, step=0.085, y=None):
    """The fine lines of an empty ledger."""
    y = c.y if y is None else y
    return smooth(0.0085, 0.0045, np.abs((y / step) % 1 - 0.5) * step)


def hour_helm():
    """A pleated black cap, one piece with the cloth behind her head, a broad flap folded across its front and pinned; behind it the ring of hours, broken where the twelfth stood."""
    pleat = lambda c: 0.016 * np.abs(np.sin(c.u * math.pi * 24)) * smooth(0.02, 0.08, c.et)
    rows = [(0.265, 0.796, 0.746), (0.45, 0.786, 0.736), (0.62, 0.728, 0.684), (0.76, 0.610, 0.575), (0.865, 0.430, 0.410), (0.925, 0.210, 0.205), (0.938, 0.004, 0.004)]

    def on_hat(th, z, off):
        a, b = (K.PchipInterpolator([r[0] for r in rows], [r[k] for r in rows])(z) + off for k in (1, 2))
        r = np.radians(th)
        k = (np.abs(np.sin(r) / a) ** 2.4 + np.abs(np.cos(r) / b) ** 2.4) ** (-1 / 2.4)
        return np.stack([k * np.sin(r), SNUG[1] - k * np.cos(r), z + 0 * k], -1)
    upright = lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 36)) * smooth(1.0, 0.62, c.v) * smooth(0.02, 0.07, c.eb)
    parts = [limb("Cap", rows, FULL, 2.4, us=25, vs=[0, 0.20, 0.42, 0.60, 0.76, 0.90, 1], tone=BLACK, at=SNUG, rims="b", back=True, thick=0.04, relief=upright, layers=lambda c, h: [(smooth(0.026, 0.018, c.eb), SILVER)])]
    # the flap: broad over her right side, gathered under the pin, its end falling loose over the left temple
    along = np.array([0, 0.25, 0.5, 0.74, 0.86, 1.0])
    curve = lambda ys: K.PchipInterpolator(along, ys)
    turn, middle, half, lift = curve([-128, -82, -34, 22, 40, 60]), curve([0.500, 0.535, 0.535, 0.470, 0.400, 0.290]), curve([0.200, 0.215, 0.180, 0.085, 0.130, 0.185]), curve([0.020, 0.040, 0.042, 0.024, 0.040, 0.060])

    def flap(u, v):
        s = 2 * v - 1
        loose = 0.020 * np.sin(v * math.pi * 3.2 + 0.4) * smooth(0.05, 0.4, u)
        return on_hat(turn(u) + 5 * s * u, middle(u) + half(u) * s, lift(u) + 0.022 * (1 - s * s) + loose)
    drawn = lambda c: 0.024 * np.abs(np.sin(c.v * math.pi * 4 + 0.8 * np.sin(c.u * 5))) * smooth(0.10, 0.55, c.u) * smooth(0.02, 0.07, np.minimum(c.eb, c.et))
    hem = lambda c: np.minimum(np.minimum(c.eb, c.et), (1 - c.u) * c.width)
    parts.append(K.surface("Flap", flap, 17, 7, replace(BLACK, base="#2C2A30", light="#56535C"), thick=0.045, rims="btr", back=True, relief=drawn, layers=lambda c, h: [(smooth(0.024, 0.017, hem(c)), SILVER)]))
    at, o = on_hat(np.array(22.0), np.array(0.470), 0.080), np.array((0.40, -1.0, 0.25))
    parts += [roll("Pin", [tuple(at + (-0.10, -0.004, -0.17)), tuple(at), tuple(at + (0.10, 0.030, 0.17))], lambda u: 0.015 + 0.005 * u, SILVER, us=4, sides=5), disc("PinHead", tuple(at), tuple(o), 0.075, [(1, -0.02), (0.85, 0.026), (0.5, 0.020), (0, 0.034)], SILVER, 12)]
    # the white band: flat on forehead and cheeks
    way = [(-56, -0.54), (-59, -0.28), (-58, 0.00), (-50, 0.135), (-30, 0.195), (0, 0.205)]
    way += [(-t, z) for t, z in way[-2::-1]]

    def band(u, v):
        n = np.linspace(0, 1, len(way))
        go = lambda q: (K.PchipInterpolator(n, [w[0] for w in way])(np.clip(q, 0, 1)), K.PchipInterpolator(n, [w[1] for w in way])(np.clip(q, 0, 1)))
        (t0, z0), (t1, z1), (t, z) = go(v - 0.01), go(v + 0.01), go(v)
        dx, dz = rad(1) * 0.60 * (t1 - t0), z1 - z0
        long = np.hypot(dx, dz) + 1e-9
        w = (u - 0.5) * 0.135
        t, z = np.radians(t) + w * dz / long / 0.60, z - w * dx / long
        r = 0.608 + 0.010 * (1 - (2 * u - 1) ** 2)
        return np.stack([r * np.sin(t), -r * np.cos(t), z], -1)
    parts.append(K.surface("Band", band, 3, 25, replace(BONE, base="#E6E0D2", light="#FFFCF4", dark="#8A8070"), thick=0.012, rims="lr", relief=lambda c: 0.004 * np.abs(np.sin(c.y * 40)), layers=lambda c, h: [(smooth(0.020, 0.013, c.es), BLACK)]))
    coif = limb("Coif", [(-0.66, 0.800, 0.775), (-0.30, 0.795, 0.755), (0.32, 0.785, 0.735)], (62, 298), 2.2, us=19, vs=4, tone=BLACK, at=SNUG, rims="blr", back=True, thick=0.03, low=lambda th: -0.24 * smooth(90, 180, near(th, 0)), relief=pleat, layers=lambda c, h: [(smooth(0.026, 0.018, c.eb), SILVER)])

    def close(q):  # its front edges come in to meet the cheeks
        a = np.arctan2(q[..., 0], -q[..., 1])
        k = smooth(88, 68, np.degrees(np.abs(a)))[..., None]
        return q * (1 - k) + np.stack([0.645 * np.sin(a), -0.645 * np.cos(a), q[..., 2]], -1) * k
    coif.moves.append(close)
    parts.append(coif)
    # the hours
    mid, y, r = np.array((0.0, 0.0, 0.30)), 0.74, 1.06
    spot = lambda hour, k: (mid[0] + math.sin(rad(hour * 30)) * k, y, mid[2] + math.cos(rad(hour * 30)) * k)
    parts.append(roll("Ring", [spot(0.55 + 10.62 * k / 32, r) for k in range(33)], 0.030, SILVER, us=33, sides=6))
    parts.append(roll("RingInner", [spot(0.90 + 10.0 * k / 28, r - 0.13) for k in range(29)], 0.014, SILVER, us=29, sides=4))
    for h in range(1, 12):
        long = 0.20 if h % 3 == 0 else 0.11
        parts.append(roll(f"Hour{h}", [spot(h, r - 0.14), spot(h, r + 0.02), spot(h, r + long)], lambda u, k=0.034 if h % 3 == 0 else 0.022: k * (1.15 - 0.75 * u), SILVER, us=3, sides=4))
    # the piece that broke out hangs by a thread
    parts.append(roll("Thread", [spot(11.17, r), (spot(11.17, r)[0] + 0.06, y, spot(11.17, r)[2] - 0.14), (spot(11.17, r)[0] + 0.07, y - 0.01, spot(11.17, r)[2] - 0.30)], 0.008, SILVER, us=4, sides=4))
    parts.append(roll("Twelfth", [(spot(11.17, r)[0] + 0.07 + 0.02 * k, y - 0.01, spot(11.17, r)[2] - 0.30 - 0.055 * k) for k in range(5)], lambda u: 0.030 * (1.1 - 0.7 * u), SILVER, us=5, sides=5))
    parts += [roll(f"Arm{s}", [(s * 0.40, 0.60, 0.36), (s * 0.62, 0.72, 0.36 + s * 0.10), spot(3 if s > 0 else 9, r - 0.12)], 0.022, SILVER, us=5, sides=5) for s in (-1, 1)]
    return parts


def hour_torso():
    """A narrow black coat, shut to the chin. Eleven small buttons run down it; the twelfth is only a loose silver thread."""
    parts = [Y.bodice(BLACK), Y.neck(BLACK, 0.84)]

    def coat(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        a = np.abs(x)
        c.line = ruled(c, 0.115, z + 2) * smooth(0.10, 0.12, a) * (z < 0.62)
        c.line = np.maximum(c.line * front, smooth(0.010, 0.006, np.abs(a - 0.105)) * front)
        dart = np.where(front, np.abs(a - 0.50 - 0.10 * smooth(-0.45, 0.35, z)), np.minimum(a, np.abs(a - 0.48 - 0.12 * smooth(-0.45, 0.35, z))))
        return groove(dart, 0.012, 0.010) + 0.024 * smooth(0.105, 0.095, a) * front + 0.006 * c.line
    parts.append(L.fitted("Coat", BLACK, 0.048, -0.62, 0.84, relief=coat, layers=lambda c, h: [(0.85 * c.line, SILVER)]))
    parts += L.buttons([(0.0, z) for z in np.linspace(0.70, -0.42, 11)], SILVER, 0.060, 0.034, 8)
    end = L.chest(0.0, -0.53, 0.105)
    parts.append(roll("LostButton", [end, (0.03, end[1] - 0.02, -0.60), (0.01, end[1] - 0.015, -0.70), (0.05, end[1] - 0.01, -0.78)], 0.010, SILVER, us=7, sides=4))
    parts.append(limb("Collar", [(0.80, 0.670, 0.585), (0.89, 0.645, 0.615), (0.965, 0.650, 0.640)], FULL, 2.4, us=21, vs=3, tone=BLACK, rims="bt", back=True, thick=0.045, relief=lambda c: 0.012 * smooth(0.030, 0.022, c.et), layers=lambda c, h: [(np.maximum(smooth(0.026, 0.018, c.et), 0.8 * smooth(0.008, 0.004, np.abs(c.et - 0.050))), SILVER)]))
    parts.append(Y.yoke(BLACK))
    parts.append(Y.ring("Belt", -0.60, 0.115, 0.072, SILVER, lip=0.0, rims="bt", back=True, thick=0.04, relief=lambda c: border(c, 0.018, 0.010, 0.008, "bt")[0] + 0.010 * ((c.x % 0.18) < 0.10)))
    # the scales hang level from her belt, one pan on each side
    for s in (-1, 1):
        at = np.array((s * 0.52, -0.70, -0.98))
        parts += [roll(f"Cord{s}{k}", [(s * 0.52, -0.66, -0.54), tuple(at + (k * 0.115, 0, 0.10))], 0.010, SILVER, us=2, sides=4) for k in (-1, 1)]
        parts.append(limb(f"Pan{s}", [(0.0, 0.003, 0.003), (0.02, 0.09, 0.075), (0.085, 0.140, 0.105), (0.088, 0.115, 0.080), (0.05, 0.004, 0.004)], FULL, 2, us=11, vs=5, tone=SILVER, rims="", at=(at[0], at[1])))
        K.shifted(parts[-1], (0, 0, at[2]))
    return parts


def hour_pauldron():
    """A plain close sleeve set in high at the shoulder, a silver sickle pinned on it."""
    line = lambda c: ruled(c, 0.115) * smooth(0.06, 0.10, c.eb)
    return [Y.sleeve(BLACK, relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5)),
            limb("Head", [(0.10, 0.590, 0.585), (0.40, 0.640, 0.635), (0.62, 0.635, 0.630), (0.76, 0.50, 0.50), (0.815, 0.26, 0.26), (0.825, 0.004, 0.004)], FULL, 4.4, us=21, vs=7, tone=BLACK, rims="b", back=True, thick=0.045, low=L.CLEAR, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 14)) * smooth(0.95, 0.5, c.v) * smooth(0.0, 0.25, c.v), layers=lambda c, h: [(smooth(0.034, 0.026, c.eb), SILVER)]),
            Q.crescent("Sickle", SILVER, 0.135, 110, 0.044, (0.690, 0, 0.38), (1, 0, 0.05), back=True)]


def hour_bracer():
    """A deep cuff, written full: one line for every day."""
    page = lambda c: G.lines(c, 0.070)
    return [*Y.under(BLACK), Y.drum(A.ELBOW, BLACK), forearm(BLACK, lambda c: border(c, 0.030, 0.014, 0.010, "bt")[0], lambda c, h: [(smooth(0.032, 0.025, np.minimum(c.eb, c.et)), SILVER)], 0.20), limb("Page", [(-0.42, 0.590, 0.590), (0.02, 0.622, 0.622)], (52, 128), 14, us=[52, 60, 75, 90, 105, 120, 128], vs=3, tone=BONE, rims="btlr", back=True, thick=0.03, relief=lambda c: -0.004 * page(c), layers=lambda c, h: [(0.9 * page(c), A.BLACK)])]


def hour_cuisse():
    return [Y.hose(BLACK)]


def hour_greave():
    seam = [disc(f"Stud{i}", (0.578 + 0.010 * i, 0, z), (1, 0, 0), 0.030, [(1, -0.01), (0.8, 0.018), (0, 0.026)], SILVER, 7) for i, z in enumerate((-0.44, -0.28, -0.12, 0.04))]
    return [Y.hose(BLACK, True), Y.drum(A.KNEE, BLACK), shin(replace(H.leather("#1E1A1C"), rough=0.45), lambda c: groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010) + 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5), lambda c, h: [(smooth(0.024, 0.017, c.et), SILVER)], 0.10, "Boot"), *seam]


# =====================================================================================
def shoes(tone):
    return lambda: H.shoes(replace(H.PELTS["Boar"], coat=tone, trim=tone))


BUILDERS = {
    "UrukLady": dict(Helm=uruk_helm, Torso=uruk_torso, Pauldron=uruk_arm, PauldronL=lambda: uruk_arm(True), Bracer=uruk_bracer, Glove=L.gloved(G.URUK.leather), Cuisse=uruk_cuisse, Greave=uruk_greave, Boot=shoes(G.URUK.leather)),
    "ThaneLady": dict(Helm=grudge_helm, Torso=grudge_torso, Pauldron=grudge_pauldron, Bracer=grudge_bracer, Glove=L.gloved(G.THANE.leather), Cuisse=grudge_cuisse, Greave=grudge_greave, Boot=shoes(G.THANE.leather)),
    "MournerLady": dict(Helm=mourner_helm, Torso=mourner_torso, Pauldron=mourner_pauldron, Bracer=mourner_bracer, Glove=L.gloved(G.MOURNER.leather), Cuisse=mourner_cuisse, Greave=mourner_greave, Boot=shoes(G.MOURNER.leather)),
    "LedgerLady": dict(Helm=hour_helm, Torso=hour_torso, Pauldron=hour_pauldron, Bracer=hour_bracer, Glove=L.gloved(G.LEDGER.leather), Cuisse=hour_cuisse, Greave=hour_greave, Boot=shoes(G.LEDGER.leather)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"UrukLady": [("FleeceSkirt", "#FFFFFF")], "ThaneLady": [("GrudgeSkirt", "#FFFFFF"), ("MendedCloak", "#FFFFFF")], "MournerLady": [("AshRobe", "#FFFFFF"), ("LeafCloak", "#FFFFFF")], "LedgerLady": [("HourCoat", "#FFFFFF")]}
HAIR = {"UrukLady": "all", "ThaneLady": "deep", "MournerLady": "none", "LedgerLady": "none"}
EARS_HIDDEN = ("ThaneLady", "MournerLady", "LedgerLady")
EARS_ONLY = ("UrukLady",)
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
