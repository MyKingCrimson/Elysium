"""The first armours of the road, the female versions: her Wayfarer (Warden, Vanguard and Warlord follow here).

Purpose: each set of the road gets a wearer of her own (owner, Dec 22), headpiece included, and no head repeats one of the eleven metals.
Wayfarer = a traveller dressed for the rain: a hat turned up over the brow, a mantle cut into leaves, a riding skirt, tall laced boots.
Dependencies: lady_kit.py (the shared cloth and breast), panel_cloths.py (their cloths), armour_road.py (the colours of the male sets), armour_lady_helms.py (skin).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
import sys
from dataclasses import replace
from pathlib import Path

import numpy as np

import armour_cuts as Q
import armour_hunt as H
import armour_lady_helms as W
import armour_mithral as M
import armour_road as O
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_shapes import lobe
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, ridge, roll, smooth

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cloth"))
import panel_cloths  # noqa: E402,F401  (adds the panel cloths to cloth_meshes)

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True

# ===================================================================================== Wayfarer: dressed for the rain
COAT, DARK, FIT = O.WA_COAT, O.WA_TRIM, O.WA_FIT
MOSS, OAT = replace(O.WA_WOOL, base="#66694F"), replace(O.WA_WOOL, base="#CDBD9A", light="#EFE4C8", dark="#6E5F44")
CORD = O.WA_CORD
PETAL, HEART = replace(OAT, base="#EBC9C4", light="#FFF2EC", dark="#A8686C"), replace(OAT, base="#D8A640")
LEAF = replace(MOSS, base="#6F7E4A", light="#A9B87C", dark="#2E381C")


def sewn(c, inset=0.045):
    """One row of saddle stitch along every edge, in a pressed line."""
    c.stitch = smooth(0.011, 0.006, np.abs(c.e - inset)) * (np.abs((c.x + c.y) / 0.060 % 1 - 0.5) < 0.32)
    return groove(c.e - inset, 0.018, 0.008) + 0.010 * c.stitch + 0.018 * (noise(c.x, c.y, 1.4, 5) - 0.5)


SEWN = lambda c, h: [(0.9 * c.stitch, OAT)]
ribbed = lambda count, deep=0.016: (lambda c: deep * np.abs(np.sin(c.u * math.pi * count)))


def blossom(name, at, out, r=0.10, turn=0.0):
    """One flower of the orchard road: five petals round a golden heart."""
    five = lambda a: 0.62 + 0.38 * np.abs(np.cos(np.radians(np.asarray(a) * 2.5 + turn))) ** 0.7
    o = np.array(out, float) / np.linalg.norm(out)
    return [disc(f"{name}Petals", at, out, r, [(1, 0.0), (0.55, 0.016), (0, 0.020)], PETAL, 20, edge=five, layers=lambda c, h: [(0.6 * smooth(0.55, 0.9, c.v), replace(PETAL, base="#C77E84"))]),
            disc(f"{name}Heart", tuple(np.array(at) + o * 0.018), out, r * 0.30, [(1, 0), (0.7, 0.022), (0, 0.030)], HEART, 7)]


def leaves(name, rows, count, deep, tone, shift=0.0, span=FULL, n=3.6, curl=0.05, steps=4):
    """A mantle cut into leaves: every tongue ends in a soft point, with a sewn edge and a pressed vein."""
    us = np.linspace(0, 1, count * steps + 1)
    s, th = K._angles(max(r[1] for r in rows), max(r[2] for r in rows), n, *span)
    share = lambda q: np.interp(q, th, s)
    off = lambda u: np.abs((u * count + shift) % 1 - 0.5) * 2  # 0 on the vein, 1 between two leaves
    drop = lambda k: 1 - np.interp(k, [0, 0.10, 0.45, 0.80, 1.0], [0, 0.10, 0.34, 0.62, 1.0])

    def relief(c):
        q = (c.u * count + shift) % 1 - 0.5
        w = c.width / count
        edge = np.minimum(c.eb, (0.5 - np.abs(q)) * w + 0.6 * np.clip(c.y - deep * 0.9, 0, 9))
        c.stitch = smooth(0.011, 0.006, np.abs(edge - 0.045)) * (np.abs((c.y * 1.0 + np.abs(q) * w * 0.8) / 0.060 % 1 - 0.5) < 0.32)
        c.vein = smooth(0.012, 0.005, np.abs(q) * w) * smooth(0.02, 0.07, c.eb) * smooth(c.height * 0.95, c.height * 0.6, c.y)
        side = np.abs(((c.y + np.abs(q) * w * 1.1) / 0.13) % 1 - 0.5) * 0.13
        c.vein = np.maximum(c.vein, 0.6 * smooth(0.010, 0.004, side) * smooth(0.0, 0.03, edge - 0.07) * smooth(c.height * 0.95, c.height * 0.6, c.y))
        return 0.030 * np.sqrt(np.clip(1 - (np.abs(q) * 2) ** 2.4, 0, 1)) - 0.013 * c.vein + 0.010 * c.stitch - 0.008 * smooth(0.018, 0.0, np.abs(edge - 0.045))
    return limb(name, rows, span, n, us=list(np.interp(us, s, th)), vs=3, tone=tone, relief=relief, layers=lambda c, h: [(0.55 * c.vein, DARK), (0.9 * c.stitch, OAT)], low=lambda q: -deep * drop(off(share(q))),
                bulge=lambda q, z: curl * smooth(rows[0][0] + 0.10, rows[0][0] - deep, z) * (1 - 1.6 * smooth(70, 40, near(q, 180))) - 0.085 * smooth(70, 40, near(q, 180)) * smooth(rows[-1][0], rows[0][0], z), rims="b", back=True, thick=0.04)


def wayfarer_helm():
    """The oiled hood of the road worn as a rain hat over loose hair: a leather crown lined with wool, whose brim is pinned up over the brow with a pressed coin and falls long behind."""
    lining = limb("Lining", [(0.185, 0.775, 0.718), (0.245, 0.800, 0.740), (0.31, 0.785, 0.725)], FULL, 2.3, us=17, vs=3, tone=OAT, at=Y.SNUG, rims="b", back=True, thick=0.04, low=Y.nape(0.05), relief=ribbed(60, 0.012))
    crown = limb("Crown", [(0.25, 0.790, 0.730), (0.42, 0.785, 0.728), (0.64, 0.720, 0.660), (0.82, 0.600, 0.545), (0.925, 0.340, 0.310), (0.935, 0.004, 0.004)], FULL, 2.3, us=19, vs=8, tone=COAT, at=Y.SNUG, rims="b", back=True, thick=0.045,
                 bulge=lambda th, z: -0.10 * np.exp(-(near(th, 38) / 26) ** 2) * smooth(0.50, 0.80, z) - 0.10 * np.exp(-(near(th, -38) / 26) ** 2) * smooth(0.50, 0.80, z), relief=lambda c: 0.030 * (K.noise3(c.P, 1.6, 4) - 0.5) + groove(np.abs(c.P[..., 0]), 0.018, 0.012) * smooth(0.97, 0.90, c.v))

    def tip_back(p):  # the crown leans back, so the hat sits on the head instead of standing on it
        k = np.clip((p[..., 2] - 0.42) / 0.5, 0, 1)
        return p + np.stack([0 * k, 0.12 * k, 0 * k], -1)
    crown.moves.append(tip_back)
    pinned = lambda th: smooth(78, 30, near(th, -14))  # 1 where the brim is turned up: the brow, a little more to her right
    lengths = lambda th: 0.40 + 0.26 * smooth(70, 170, near(th, 0)) - 0.02 * pinned(th)

    def brim(u, v):
        th = u * 360 - 180
        up, long = pinned(th), lengths(th)
        flat = -0.16 - 0.40 * smooth(100, 180, near(th, 0)) + 0.24 * np.exp(-((near(th, 95)) / 34) ** 2)
        root = W.skin(th, 0.285, 0.030)
        out = (root - (0, Y.SNUG[1], 0)) * (1, 1, 0)
        out /= np.linalg.norm(out, axis=-1, keepdims=True)
        # turned up, the brim runs a finger's breadth out and then lies against the crown
        r = (1 - up) * long * v * np.cos(flat + 0.25 * v) + up * (0.050 * np.sin(np.minimum(v * 3.2, 1) * math.pi / 2) - 0.055 * np.clip(v - 0.35, 0, 1))
        z = (1 - up) * long * v * np.sin(flat + 0.30 * v) + up * long * (v ** 1.15)
        return root + out * r[..., None] + np.stack([0 * z, 0 * z, z], -1)
    line = lambda c: sewn_edge(c, "t")
    rim = K.surface("Brim", brim, 31, [0, 0.14, 0.4, 0.72, 1], COAT, closed=True, rims="t", back=True, thick=0.045, flip=False, relief=line, layers=lambda c, h: [(0.9 * c.stitch, OAT)])
    band = limb("Band", [(0.335, 0.800, 0.742), (0.40, 0.812, 0.754), (0.465, 0.792, 0.736)], (24, 316), 2.3, us=15, vs=3, tone=DARK, at=Y.SNUG, rims="bt", back=True, thick=0.03, relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.035, 0.010, 0.007))
    parts = [lining, crown, rim, band, disc("Button", (0, Y.SNUG[1] + 0.12, 0.955), (0, 0.05, 1), 0.085, [(1, -0.05), (0.85, 0.025), (0, 0.045)], DARK, 9, up=(0, 1, 0))]
    for s in (-1, 1):  # the chin cord, slack, drawn together by a bead
        parts.append(roll(f"Cord{s}", [tuple(W.skin(s * 58, 0.24, 0.00)), tuple(W.skin(s * 56, -0.05, 0.010)), (s * 0.44, -0.585, -0.42), (0.0, -0.665, -0.665)], 0.017, CORD, us=9, sides=4))
    parts.append(disc("Bead", (0, -0.680, -0.665), (0, -1, 0), 0.050, [(1, -0.03), (0.8, 0.03), (0, 0.045)], FIT, 7))
    # the pin: the coin the Carriage gives to everyone it brings, and a sprig from the orchards along the road
    face = lambda th, z: brim(np.array((th + 180) / 360), np.array(z))
    at = face(-14, 0.55)
    way = (at - np.array([0, Y.SNUG[1], 0])) * (1, 1, 0) + np.array((0, 0, 0.06))
    way /= np.linalg.norm(way)
    parts += [disc("Coin", tuple(at + way * 0.022), tuple(way), 0.120, [(1, -0.02), (0.96, 0.026), (0.78, 0.026), (0.72, 0.012), (0, 0.016)], replace(FIT, base="#B08A48"), 14, relief=lambda c: 0.016 * smooth(0.010, 0.0, np.abs(np.hypot(np.sin(2 * math.pi * c.u) * (1 - c.v), np.cos(2 * math.pi * c.u) * (1 - c.v) * 0.6) - 0.34)))]
    for i, (th, v, r) in enumerate(((10, 0.46, 0.115), (24, 0.72, 0.100), (33, 0.40, 0.085))):
        p = face(th, v)
        o = (p - np.array([0, Y.SNUG[1], 0])) * (1, 1, 0) + np.array((0, 0, 0.12))
        o /= np.linalg.norm(o)
        parts += blossom(f"Blossom{i}", tuple(p + o * 0.045), tuple(o), r, 20 * i)
        for s, lean in ((-1, 0.16), (1, 0.10)):
            q = np.cross(o, (0, 0, 1)) * s
            parts.append(K.shard(f"Sprig{i}{s}", tuple(p + o * 0.028), tuple(p + o * 0.050 + q * 0.17 + np.array((0, 0, lean))), 0.085, LEAF, tuple(o), curl=0.02, thick=0.02, vs=(0, 0.4, 1), rims=""))
    return parts


def sewn_edge(c, side):
    """Oiled hide with a double row of stitches along one edge."""
    d = c.et if side == "t" else c.eb
    c.stitch = np.maximum(smooth(0.011, 0.006, np.abs(d - 0.045)), smooth(0.011, 0.006, np.abs(d - 0.085))) * (np.abs(c.x / 0.060 % 1 - 0.5) < 0.32)
    return 0.010 * c.stitch + 0.024 * (noise(c.x, c.y, 1.5, 7) - 0.5) + 0.014 * smooth(0.03, 0.0, d)


def wayfarer_torso():
    """A fitted jerkin of boiled leather in three wrapped bands, laced down the front, under a mantle of two rows of leaves."""
    parts = [Y.bodice(MOSS), Y.neck(OAT, 0.82)]
    for name, centre, out in (("Breast", 0, 0.0), ("Backplate", 180, -0.01)):
        parts.append(Y.breast(name, centre, tone=COAT, relief=lambda c: sewn(c), layers=SEWN, out=out))
    for i, (foot, out) in enumerate(((0.0, 0.070), (-0.145, 0.054), (-0.29, 0.038))):
        dip = lambda th, k=i: -0.08 * np.clip(1 - near(th, 0) / 55, 0, 1) - 0.05 * np.clip(1 - near(th, 180) / 55, 0, 1)
        parts.append(Y.ring(f"Wrap{i}", foot, 0.18, out, COAT if i != 1 else DARK, low=dip, high=dip, relief=lambda c: sewn_edge(c, "b"), layers=SEWN))
    parts.append(Y.yoke(MOSS))
    parts.append(Y.ring("Belt", -0.560, 0.18, 0.052, DARK, lip=0.0, rims="bt", relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.060, 0.010, 0.007)))
    # the lacing: a cord crossed between horn studs, from the breast down to the belt
    rows = [(0.20, 0.700), (0.03, 0.690), (-0.12, 0.635), (-0.27, 0.590), (-0.40, 0.555)]
    for i, ((z0, y0), (z1, y1)) in enumerate(zip(rows, rows[1:])):
        for s in (-1, 1):
            parts.append(roll(f"Lace{i}{s}", [(-s * 0.105, -y0, z0), (0, -(y0 + y1) / 2 - 0.030 - 0.010 * s, (z0 + z1) / 2), (s * 0.105, -y1, z1)], 0.017, CORD, us=3, sides=4))
    parts += [disc(f"Stud{i}{s}", (s * 0.115, -y - 0.002, z), (0, -1, 0), 0.034, [(1, -0.02), (0.8, 0.02), (0, 0.028)], FIT, 7) for i, (z, y) in enumerate(rows) for s in (-1, 1)]
    parts.append(disc("Buckle", (0, -0.545, -0.475), (0, -1, 0), 0.115, [(1, -0.03), (0.95, 0.030), (0.70, 0.030), (0.64, 0.008), (0, 0.016)], replace(FIT, base="#B08A48"), 14))
    # the mantle: two rows of leaves round the shoulders and a rolled wool collar
    parts.append(leaves("MantleLow", [(0.56, 1.060, 0.745), (0.70, 1.010, 0.700), (0.82, 0.880, 0.630)], 14, 0.26, COAT, 0.0))
    parts.append(leaves("MantleHigh", [(0.72, 0.985, 0.735), (0.82, 0.900, 0.690), (0.91, 0.740, 0.610)], 12, 0.20, DARK, 0.5, curl=0.03))
    ring = [(0.655 * math.sin(t), -0.560 * math.cos(t) + 0.02, 0.900 - 0.035 * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 21)]
    parts.append(roll("Collar", ring, 0.090, OAT, us=17, sides=6, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 30))))
    # what a traveller carries: a satchel strap across the breast, a pouch, a bedroll low on the back
    parts += Q.pouch((-0.60, -0.62, -0.70), DARK, FIT, 0.18, -12) + Q.pouch((0.62, -0.60, -0.68), COAT, FIT, 0.13, 12)
    parts.append(roll("Blanket", [(-0.60, 0.68, -0.42), (0, 0.71, -0.42), (0.60, 0.68, -0.42)], 0.150, OAT, us=5, sides=9, relief=lambda c: 0.012 * np.sin(c.x * 30), layers=lambda c, h: [(smooth(0.030, 0.022, np.abs(np.abs(c.y / c.height - 0.5) * c.height - 0.42)), LEAF), (smooth(0.012, 0.006, np.abs(np.abs(c.y / c.height - 0.5) * c.height - 0.35)), LEAF)]))
    parts += [disc(f"BlanketEnd{s}", (s * 0.60, 0.68, -0.42), (s, 0, 0), 0.150, [(1, 0), (0, 0.02)], OAT, 12, relief=lambda c: 0.022 * np.abs(np.sin(c.v * 9 + c.u * 3.14))) for s in (-1, 1)]
    parts += [roll(f"BlanketStrap{s}", [(s * 0.27, 0.70 + 0.160 * math.sin(a), -0.42 + 0.160 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 11)], 0.024, DARK, us=11, sides=5) for s in (-1, 1)]
    return parts


def wayfarer_pauldron():
    """A full wool sleeve gathered into a leather band above the elbow, and one large leaf of hide over the shoulder."""
    clear = lambda th: 0.26 * A.window(th, -90, 44, 24)
    parts = [Y.sleeve(MOSS), Y.full("Puff", [(-0.36, 0.545, 0.545), (-0.22, 0.625, 0.630), (0.02, 0.605, 0.610), (0.22, 0.490, 0.490)], MOSS, at=0.04, count=9, depth=0.045, vs=5, rims="b"),
             limb("Band", [(-0.47, 0.560, 0.560), (-0.33, 0.565, 0.565)], FULL, 8, us=BOX, vs=2, tone=DARK, rims="bt", thick=0.035, relief=lambda c: sewn(c, 0.030), layers=SEWN),
             limb("Cap", [(0.24, 0.625, 0.625), (0.46, 0.605, 0.605), (0.62, 0.618, 0.618), (0.70, 0.45, 0.45), (0.74, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=COAT, rims="b", thick=0.045, low=clear, relief=lambda c: sewn_edge(c, "b"), layers=SEWN)]

    def vein(c):
        h = sewn(c)
        x = np.abs(c.x)
        c.vein = np.maximum(smooth(0.012, 0.005, x), 0.6 * smooth(0.010, 0.004, np.abs(((c.y - x * 0.9) / 0.15) % 1 - 0.5) * 0.15) * smooth(0.06, 0.09, c.e)) * smooth(0.02, 0.06, c.e)
        return h - 0.014 * c.vein + 0.03 * smooth(0.25, 0.0, x)
    parts.append(lobe("Leaf", [(-0.20, 0.690, 0.66), (0.10, 0.665, 0.64), (0.42, 0.625, 0.60), (0.64, 0.47, 0.47)], 90, 50, "drop", COAT, n=5, us=7, belly=0.03, thick=0.04, back=True, relief=vein, layers=lambda c, h: [(0.55 * c.vein, DARK), (0.9 * c.stitch, OAT)]))
    return parts


def wayfarer_bracer():
    """A long riding cuff laced on the outside, its wool lining turned over at the elbow."""
    lace = [roll(f"Lace{i}{s}", [(0.615, -s * 0.085, z), (0.640, 0, z + 0.055), (0.622, s * 0.085, z + 0.11)], 0.015, CORD, us=3, sides=4) for i, z in enumerate((-0.32, -0.21, -0.10, 0.01)) for s in (-1, 1)]
    return [*Y.under(MOSS), Y.drum(A.ELBOW, MOSS), limb("Cuff", [(-0.46, 0.550, 0.550), (-0.10, 0.565, 0.565), (0.20, 0.625, 0.625)], FULL, 7, us=BOX, vs=3, tone=COAT, rims="b", thick=0.045, relief=lambda c: sewn_edge(c, "b"), layers=SEWN),
            limb("Tongue", [(-0.36, 0.585, 0.585), (0.0, 0.592, 0.592), (0.16, 0.612, 0.612)], (74, 106), 7, us=4, vs=3, tone=DARK, rims="btlr", thick=0.02), *lace,
            limb("Turned", [(0.12, 0.655, 0.655), (0.21, 0.665, 0.665), (0.31, 0.620, 0.620)], FULL, 6, us=BOX, vs=3, tone=OAT, rims="bt", back=True, thick=0.045, relief=ribbed(44, 0.014))]


def wayfarer_glove():
    return [Y.glove(DARK), Y.wrist(DARK)]


def wayfarer_cuisse():
    """Wool breeches with a sewn riding patch."""
    return [Y.full("Breeches", [(-0.60, 0.555, 0.565), (-0.25, 0.565, 0.590), (0.12, 0.545, 0.565), (0.58, 0.495, 0.505)], MOSS, at=0.04, vs=5, count=9, depth=0.028),
            lobe("Patch", [(-0.50, 0.600, 0.640), (-0.10, 0.590, 0.635), (0.24, 0.565, 0.600)], 40, 50, "shield", DARK, n=6, us=7, thick=0.03, relief=sewn, layers=SEWN)]


def wayfarer_greave():
    """Tall riding boots laced up the front, a wool sock turned over the edge, a leaf of hide on the knee."""
    parts = [Y.hose(MOSS, True), Y.drum(A.KNEE, MOSS), limb("Shaft", [(-0.60, 0.530, 0.535), (-0.10, 0.545, 0.560), (0.22, 0.565, 0.585)], FULL, 8, us=BOX, vs=3, tone=DARK, rims="", thick=0.04, relief=lambda c: H.seams(c) * 0.6),
             limb("Turned", [(0.14, 0.600, 0.620), (0.23, 0.612, 0.632), (0.33, 0.575, 0.590)], FULL, 6, us=BOX, vs=3, tone=OAT, rims="bt", back=True, thick=0.05, relief=ribbed(44, 0.014)),
             limb("Tongue", [(-0.58, 0.560, 0.568), (-0.10, 0.572, 0.592), (0.14, 0.585, 0.612)], (-17, 17), 7, us=3, vs=3, tone=COAT, rims="blr", thick=0.025)]
    for i, z in enumerate((-0.50, -0.36, -0.22, -0.08)):
        y = float(np.interp(z, [-0.58, -0.10, 0.14], [0.568, 0.592, 0.612])) + 0.034
        parts += [roll(f"Lace{i}{s}", [(-s * 0.13, -y, z), (0, -y - 0.016, z + 0.06), (s * 0.13, -y - 0.003, z + 0.12)], 0.016, CORD, us=3, sides=4) for s in (-1, 1)]
    parts.append(S.poleyn("Knee", [(0.28, 0.565, 0.600), (0.56, 0.575, 0.640), (0.86, 0.530, 0.570)], "shield", COAT, half=29, keel=0.07, edge=lambda c: sewn(c), layers=SEWN))
    return parts


# =====================================================================================
BUILDERS = {
    "WayfarerLady": dict(Helm=M.woven(wayfarer_helm), Torso=M.woven(wayfarer_torso), Pauldron=M.woven(wayfarer_pauldron), Bracer=M.woven(wayfarer_bracer), Glove=wayfarer_glove, Cuisse=M.woven(wayfarer_cuisse), Greave=M.woven(wayfarer_greave), Boot=lambda: H.shoes(O.WAYFARER)),
}
DRAPES = {"WayfarerLady": [("RidingSkirt", "#FFFFFF")]}
HAIR, EARS_HIDDEN = {"WayfarerLady": "cap"}, ()
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
