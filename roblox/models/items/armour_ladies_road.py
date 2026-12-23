"""The first armours of the road, the female versions: her Wayfarer, Warden, Vanguard and Warlord.

Purpose: each set of the road gets a wearer of her own (owner, Dec 22), headpiece included, and no head repeats one of the eleven metals.
Wayfarer = a traveller dressed for the rain: a hat turned up over the brow, a mantle cut into leaves, a riding skirt, tall laced boots.
Warden = she walks the Gilded Path: its paving stands as a comb on her sallet, across her breast as a sash and down the front of her surcoat, on mail.
Vanguard = the first over the wall: an open helm with a crimson crest standing across it, plates drawn to points like feathers, red strips with gilt tongues.
Warlord = her own standard: two tall horns that close like a lyre over a flat black crown, laced black lacquer, a grey wolf on one shoulder.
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

import armour_head_fit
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
    crown = limb("Crown", [(0.25, 0.790, 0.730), (0.40, 0.790, 0.732), (0.58, 0.735, 0.680), (0.735, 0.610, 0.575), (0.835, 0.400, 0.390), (0.870, 0.004, 0.004)], FULL, 2.2, us=21, vs=[0, 0.15, 0.3, 0.45, 0.6, 0.73, 0.86, 1], tone=replace(COAT, edge=0.0), at=Y.SNUG, rims="b", thick=0.045,
                 relief=lambda c: 0.034 * (K.noise3(c.P, 1.4, 4) - 0.5) * smooth(0.92, 0.80, c.v))

    def worn(p):  # old felt: the crown leans back a little and has sunk along the middle, where a hand always takes it
        k = np.clip((p[..., 2] - 0.42) / 0.45, 0, 1)
        dent = 0.085 * np.exp(-(p[..., 0] / 0.21) ** 2) * smooth(0.55, 0.85, p[..., 2]) * smooth(0.62, 0.20, np.abs(p[..., 1] - Y.SNUG[1]))
        return p + np.stack([0 * k, 0.07 * k, -dent], -1)
    crown.moves.append(worn)
    pinned = lambda th: smooth(78, 30, near(th, -14))  # 1 where the brim is turned up: the brow, a little more to her right
    notch = lambda th: np.exp(-(np.minimum(near(th, 122), near(th, -122)) / 21.0) ** 2)  # a shallow curve where a ram's horns come down past the brim
    lengths = lambda th: 0.40 + 0.26 * smooth(70, 170, near(th, 0)) - 0.02 * pinned(th) - 0.21 * notch(th)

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
    around = sorted({*np.linspace(0, 1, 31), *[(k + s * t) / 360 for k, s in ((180, 1), (180, -1)) for t in (98, 110, 122, 134, 146)]})
    rim = K.surface("Brim", brim, around, [0, 0.14, 0.4, 0.72, 1], COAT, closed=True, rims="t", back=True, thick=0.045, flip=False, relief=line, layers=lambda c, h: [(0.9 * c.stitch, OAT)])
    band = limb("Band", [(0.335, 0.800, 0.742), (0.40, 0.812, 0.754), (0.465, 0.792, 0.736)], (24, 316), 2.3, us=15, vs=3, tone=DARK, at=Y.SNUG, rims="bt", back=True, thick=0.03, relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.035, 0.010, 0.007))
    parts = [lining, crown, rim, band]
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
    ring = [(0.655 * math.sin(t), (-0.540 if math.cos(t) > 0 else -0.455) * math.cos(t), 0.900 - 0.035 * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 21)]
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
             limb("Cap", [(0.24, 0.625, 0.625), (0.46, 0.605, 0.605), (0.655, 0.612, 0.612), (0.725, 0.45, 0.45), (0.755, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=COAT, rims="b", thick=0.045, low=clear, relief=lambda c: sewn_edge(c, "b"), layers=SEWN)]

    def vein(c):
        h = sewn(c)
        x = np.abs(c.x)
        c.vein = np.maximum(smooth(0.012, 0.005, x), 0.6 * smooth(0.010, 0.004, np.abs(((c.y - x * 0.9) / 0.15) % 1 - 0.5) * 0.15) * smooth(0.06, 0.09, c.e)) * smooth(0.02, 0.06, c.e)
        return h - 0.014 * c.vein + 0.03 * smooth(0.25, 0.0, x)
    parts.append(lobe("Leaf", [(-0.20, 0.690, 0.66), (0.10, 0.665, 0.64), (0.42, 0.625, 0.60), (0.64, 0.47, 0.47)], 90, 50, "drop", COAT, n=5, us=7, belly=0.03, thick=0.04, back=True, relief=vein, layers=lambda c, h: [(0.55 * c.vein, DARK), (0.9 * c.stitch, OAT)]))
    return parts


def wayfarer_bracer():
    """A long riding cuff laced on the outside, its wool lining turned over at the elbow."""
    lace = [roll(f"Lace{i}{s}", [(0.630, -s * 0.085, z), (0.655, 0, z + 0.055), (0.640, s * 0.085, z + 0.11)], 0.015, CORD, us=3, sides=4) for i, z in enumerate((-0.38, -0.28, -0.18)) for s in (-1, 1)]
    return [*Y.under(MOSS), Y.drum(A.ELBOW, MOSS), limb("Cuff", [(-0.46, 0.560, 0.560), (-0.18, 0.580, 0.592), (0.02, 0.600, 0.620)], FULL, 16, us=BOX, vs=3, tone=COAT, rims="b", thick=0.045, relief=lambda c: sewn_edge(c, "b"), layers=SEWN),
            limb("Tongue", [(-0.38, 0.592, 0.592), (-0.15, 0.606, 0.606), (0.0, 0.622, 0.622)], (74, 106), 7, us=4, vs=3, tone=DARK, rims="btlr", thick=0.02), *lace,
            limb("Turned", [(-0.09, 0.628, 0.645), (0.0, 0.640, 0.655), (0.085, 0.590, 0.600)], FULL, 6, us=BOX, vs=3, tone=OAT, rims="bt", back=True, thick=0.045, relief=ribbed(44, 0.014))]


def wayfarer_glove():
    return [Y.glove(DARK), Y.wrist(DARK)]


def wayfarer_cuisse():
    """Wool breeches with a sewn riding patch."""
    return [Y.full("Breeches", [(-0.60, 0.505, 0.505), (-0.30, 0.560, 0.585), (0.12, 0.545, 0.565), (0.58, 0.495, 0.505)], MOSS, at=0.04, vs=5, count=9, depth=0.028),
            lobe("Patch", [(-0.50, 0.600, 0.640), (-0.10, 0.590, 0.635), (0.24, 0.565, 0.600)], 40, 50, "shield", DARK, n=6, us=7, thick=0.03, relief=sewn, layers=SEWN)]


def wayfarer_greave():
    """Tall riding boots laced up the front, a wool sock turned over the edge, a leaf of hide on the knee."""
    parts = [Y.hose(MOSS, True), Y.drum(A.KNEE, MOSS), limb("Shaft", [(-0.60, 0.530, 0.535), (-0.10, 0.545, 0.560), (0.22, 0.565, 0.585)], FULL, 14, us=BOX, vs=3, tone=DARK, rims="", thick=0.04, relief=lambda c: H.seams(c) * 0.6),
             limb("Turned", [(0.12, 0.605, 0.625), (0.24, 0.622, 0.642), (0.37, 0.585, 0.600)], FULL, 9, us=BOX, vs=3, tone=OAT, rims="bt", back=True, thick=0.05, relief=ribbed(44, 0.014)),
             limb("Tongue", [(-0.58, 0.560, 0.568), (-0.10, 0.572, 0.592), (0.14, 0.585, 0.612)], (-17, 17), 7, us=3, vs=3, tone=COAT, rims="blr", thick=0.025)]
    for i, z in enumerate((-0.50, -0.36, -0.22, -0.08)):
        y = float(np.interp(z, [-0.58, -0.10, 0.14], [0.568, 0.592, 0.612])) + 0.034
        parts += [roll(f"Lace{i}{s}", [(-s * 0.13, -y, z), (0, -y - 0.016, z + 0.06), (s * 0.13, -y - 0.003, z + 0.12)], 0.016, CORD, us=3, sides=4) for s in (-1, 1)]
    parts.append(S.poleyn("Knee", [(0.28, 0.565, 0.600), (0.56, 0.575, 0.640), (0.86, 0.530, 0.570)], "shield", COAT, half=29, keel=0.07, edge=lambda c: sewn(c), layers=SEWN))
    return parts


# ===================================================================================== Warden: she walks the Gilded Path
MAIL, STEEL, SAGE = O.WD_IRON, replace(O.WD_STEEL, base="#9A9FA2"), replace(O.WD_SAGE, base="#7A907A", light="#BECDB6", dark="#2E3C30")
GOLD, HIDE = O.WD_GOLD, O.WD_HIDE
mail = lambda: O.links(MAIL)


def gilt(inset=0.030, sides="btlr"):
    """A raised gilt lip along the named edges, as (relief, layer) for other drawings to build on."""
    def d(c):
        out = np.full_like(c.x, 9.0)
        for k, v in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
            if k in sides:
                out = np.minimum(out, v)
        return out
    return (lambda c: 0.018 * smooth(inset + 0.006, inset - 0.006, d(c)) - 0.008 * smooth(0.012, 0.0, np.abs(d(c) - inset - 0.010))), (lambda c: (smooth(inset + 0.004, inset - 0.004, d(c)), GOLD))


def gilded(tone=STEEL, sides="btlr", inset=0.030, more=None, **kw):
    """Plain bright plate with a gilt lip."""
    lip, paint = gilt(inset, sides)
    return dict(tone=tone, relief=lambda c: lip(c) + 0.010 * (noise(c.x, c.y, 2.2, 4) - 0.5) + (more(c) if more else 0), layers=lambda c, h: [paint(c)], **kw)


def warden_helm():
    """A sallet pushed back from the face, its sides and tail flared wide; the paving of the Gilded Path stands up as a comb from the brow to the end of the tail, and mail hangs beside the cheeks."""
    rows = [(0.215, 0.800, 0.738), (0.34, 0.806, 0.746), (0.54, 0.755, 0.705), (0.72, 0.600, 0.570), (0.84, 0.360, 0.350), (0.885, 0.004, 0.004)]

    def sweep(p):  # the foot runs out into a wide skirt at the sides and a long tail behind
        y = p[..., 1] - Y.SNUG[1]
        low = smooth(0.62, 0.08, p[..., 2]) ** 1.5
        k, side = np.clip(y / 0.75, 0, 1) ** 1.6 * low, smooth(-0.30, 0.25, y) * low
        return p + np.stack([0.42 * p[..., 0] * side, 0.46 * k, -0.17 * k - 0.05 * side], -1)
    flutes = lambda c: 0.018 * smooth(0.040, 0.028, c.eb) + 0.022 * np.abs(np.cos(c.u * math.pi * 12)) ** 0.6 * smooth(0.20, 0.28, np.abs(c.P[..., 0])) * smooth(0.05, 0.14, c.eb) * smooth(0.80, 0.55, c.v)
    skull = limb("Sallet", rows, FULL, 2.2, us=25, vs=[0, 0.12, 0.26, 0.42, 0.6, 0.8, 1], tone=STEEL, at=Y.SNUG, rims="b", back=True, thick=0.022,
                 low=lambda th: 0.055 * smooth(60, 20, near(th, 0)) - 0.10 * smooth(80, 180, near(th, 0)), relief=flutes, layers=lambda c, h: [(smooth(0.034, 0.026, c.eb), GOLD)])
    skull.moves.append(sweep)

    # the comb follows the middle line of the skull: up the brow, over the top, down the tail
    z_, _, d_ = (np.array(q) for q in zip(*rows))
    up = np.linspace(0.315, 0.884, 30)
    down = np.linspace(0.884, 0.125, 40)
    line = np.concatenate([np.stack([0 * up, Y.SNUG[1] - np.interp(up, z_, d_), up], -1), np.stack([0 * down, Y.SNUG[1] + np.interp(down, z_, d_), down], -1)[1:]])
    line = sweep(line)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=-1))])
    soft = np.linspace(0, 1, 25)
    mid = K.PchipInterpolator(soft, np.stack([np.interp(soft, run / run[-1], line[:, k]) for k in range(3)], -1))
    STONES = 13

    def comb(u, v):
        q = v * STONES
        gap = np.minimum(q % 1, 1 - q % 1)
        high = np.interp(v, [0, 0.225, 0.245, 0.32, 0.45, 0.80, 1], [0.030, 0.034, 0.075, 0.150, 0.185, 0.165, 0.075]) * np.interp(gap, [0, 0.10, 0.16], [0.70, 0.74, 1.0])
        wide = np.interp(v, [0, 0.2, 0.7, 1], [0.090, 0.125, 0.140, 0.085]) * np.interp(gap, [0, 0.10, 0.16], [0.86, 0.88, 1.0])
        p, t = mid(v), mid(v, 1)
        out = np.stack([0 * t[..., 0], -t[..., 2], t[..., 1]], -1)
        out /= np.linalg.norm(out, axis=-1, keepdims=True)
        x = np.interp(u, [0, 0.30, 0.38, 0.5, 0.62, 0.70, 1], [-1.25, -1, -0.80, 0, 0.80, 1, 1.25])
        h = np.interp(u, [0, 0.30, 0.38, 0.5, 0.62, 0.70, 1], [-0.25, 0.86, 1, 1.05, 1, 0.86, -0.25])
        return p + out * (h * high)[..., None] + np.stack([x * wide, 0 * x, 0 * x], -1)
    vs = sorted({0.0, 1.0, *[(i + k) / STONES for i in range(STONES) for k in (0.12, 0.88)], *[i / STONES for i in range(1, STONES)]})
    worn = lambda c: 0.014 * (K.noise3(c.P, 5, 3) - 0.5) - 0.010 * smooth(0.10, 0.0, np.minimum(c.v * STONES % 1, 1 - c.v * STONES % 1))
    parts_comb = K.surface("Comb", comb, [0, 0.30, 0.38, 0.5, 0.62, 0.70, 1], vs, GOLD, rims="", relief=worn, layers=lambda c, h: [(smooth(0.11, 0.05, np.minimum(c.v * STONES % 1, 1 - c.v * STONES % 1)), HIDE)])
    lip, paint = gilt(0.028, "blr")
    parts = [skull, parts_comb]
    for s in (-1, 1):  # mail from the temple to the jaw, ending in a point; the hair is gathered at the nape
        a, b = sorted((s * 44, s * 112))
        m = mail()
        parts.append(limb(f"Curtain{s}", [(-0.46, 0.840, 0.800), (-0.20, 0.812, 0.758), (0.27, 0.790, 0.730)], (a, b), 2.2, us=8, vs=5, tone=MAIL, at=Y.SNUG, rims="blr", back=True, thick=0.03, low=lambda th: -0.20 * np.clip(1 - near(th, s * 74) / 34, 0, 1),
                          relief=lambda c, m=m: m["relief"](c) * smooth(0.02, 0.04, np.minimum(c.eb, c.es)) + lip(c), layers=lambda c, h, m=m: m["layers"](c, h) + [paint(c)]))
        parts.append(disc(f"Hinge{s}", tuple(W.skin(s * 74, 0.285, 0.085)), tuple(W.skin(s * 74, 0, 1) * (1, 1, 0) - (0, Y.SNUG[1], 0)), 0.095, [(1, -0.04), (0.94, 0.026), (0.62, 0.030), (0.50, 0.012), (0, 0.040)], GOLD, 10, edge=lambda q: 0.86 + 0.14 * np.abs(np.cos(np.radians(np.asarray(q) * 2.5)))))
    return parts


def warden_torso():
    """Mail from neck to hip under a sage tunic, steel round the waist, and the Gilded Path laid over one shoulder as a sash."""
    m = mail()
    parts = [Y.bodice(MAIL, relief=m["relief"], layers=m["layers"]), Y.neck(MAIL, 0.80)]
    lip, paint = gilt(0.030)
    fold = lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 9 + 0.5 * np.sin(c.y * 4))) ** 0.8 * smooth(0.03, 0.12, c.e)
    for name, centre, out in (("Tunic", 0, 0.0), ("TunicBack", 180, -0.01)):
        parts.append(Y.breast(name, centre, tone=SAGE, relief=lambda c: fold(c) + lip(c), layers=lambda c, h: [paint(c)], out=out))
    for i, (foot, out) in enumerate(((0.0, 0.074), (-0.145, 0.056), (-0.29, 0.038))):
        dip = lambda th, k=i: -0.09 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.06 * np.clip(1 - near(th, 180) / 50, 0, 1)
        parts.append(Y.ring(f"Waist{i}", foot, 0.185, out, low=dip, high=dip, **gilded(sides="b", more=lambda c: 0.018 * np.abs(np.cos(c.u * math.pi * 20)) * smooth(0.04, 0.09, c.eb))))
    parts.append(Y.yoke(SAGE))
    parts.append(Y.ring("Belt", -0.555, 0.17, 0.052, HIDE, lip=0.0, rims="bt", relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.056, 0.010, 0.007)))
    parts += [disc("Buckle", (0, -0.535, -0.470), (0, -1, 0), 0.130, [(1, -0.03), (0.95, 0.030), (0.72, 0.030), (0.66, 0.008), (0, 0.030)], GOLD, 10, relief=lambda c: 0.010 * np.abs(np.cos(c.u * math.pi * 5)) * (c.v > 0.4))]

    # the sash: paving stones and kerbs, from the left shoulder over the breast to the right hip and back up behind
    def road(c):
        O.paved(c, c.y - c.height / 2, c.x, 0.095)
        c.gold = np.maximum(c.stone, c.kerb)
        return 0.022 * c.gold
    front = [(0.62, 0.02, 0.905), (0.58, -0.500, 0.800), (0.40, -0.690, 0.520), (0.10, -0.775, 0.230), (-0.26, -0.735, 0.010), (-0.62, -0.610, -0.200), (-0.88, -0.360, -0.350)]
    behind = [(0.62, 0.02, 0.905), (0.56, 0.500, 0.790), (0.34, 0.660, 0.480), (0.0, 0.690, 0.180), (-0.38, 0.655, -0.060), (-0.72, 0.520, -0.250), (-0.90, 0.300, -0.350)]
    for name, way, flip in (("Sash", front, True), ("SashBack", behind, False)):
        parts.append(K.ribbon(name, way, 0.285, HIDE, across=(-0.66, 0.0, 0.75), us=13, vs=3, thick=0.035, rims="bt", flip=flip, back=True, relief=road, layers=lambda c, h: [(c.gold, GOLD)]))
    parts.append(limb("Collar", [(0.70, 0.86, 0.570), (0.80, 0.730, 0.580), (0.945, 0.745, 0.640)], (26, 334), 3, us=15, vs=3, rims="btlr", back=True, thick=0.04, **gilded(SAGE, "tlr", 0.036)))
    return parts


def warden_pauldron():
    """A bell of mail over a mail sleeve, its hem cut in points, under a small steel leaf."""
    m = mail()
    lip, paint = gilt(0.026, "b")
    clear = lambda th: 0.30 * A.window(th, -90, 50, 24)
    bell = limb("Bell", [(-0.16, 0.715, 0.690), (0.08, 0.660, 0.640), (0.38, 0.618, 0.612), (0.655, 0.600, 0.600), (0.725, 0.44, 0.44), (0.755, 0.004, 0.004)], FULL, 4.5, us=[-180, -160, -135, -112, -90, -68, -45, -22, 0, 22, 45, 68, 90, 112, 135, 158, 180], vs=6, tone=MAIL, rims="b", back=True, thick=0.03,
                low=lambda th: clear(th) - np.where(np.round((np.asarray(th) + 180) / 22.5).astype(int) % 2 == 0, 0.10, 0.0), relief=lambda c: m["relief"](c) * smooth(0.02, 0.04, c.eb) + lip(c), layers=lambda c, h: m["layers"](c, h) + [paint(c)])
    leaf = lobe("Leaf", [(0.06, 0.715, 0.690), (0.26, 0.685, 0.670), (0.48, 0.655, 0.645), (0.70, 0.50, 0.50)], 90, 42, "drop", n=4.5, us=7, belly=0.04, thick=0.045, back=True, **{k: v for k, v in gilded(inset=0.032, more=lambda c: 0.04 * smooth(0.22, 0.0, np.abs(c.x)) + 0.010 * np.abs(np.sin((c.y - np.abs(c.x)) * 16)) * smooth(0.05, 0.10, c.e)).items()})
    return [Y.sleeve(MAIL, relief=m["relief"], layers=m["layers"]), bell, leaf, disc("Boss", (0.745, 0, 0.42), (1, 0, 0.22), 0.075, [(1, -0.03), (0.85, 0.028), (0, 0.045)], GOLD, 10)]


def warden_bracer():
    """Steel splints on hide over the mail sleeve, a point of steel at the elbow."""
    point = lambda th: 0.20 * np.clip(1 - near(th, 90) / 50, 0, 1)
    return [*Y.under(MAIL, **mail()), Y.drum(A.ELBOW, MAIL, **mail()), limb("Splints", [(-0.46, 0.550, 0.550), (-0.08, 0.572, 0.600), (0.24, 0.600, 0.650)], FULL, 14, us=BOX, vs=4, rims="bt", back=True, thick=0.04, high=point, **gilded(sides="bt", more=lambda c: 0.026 * np.abs(np.cos(c.u * math.pi * 16)) ** 0.7 * smooth(0.04, 0.08, np.minimum(c.eb, c.et)))),
            limb("Strap", [(-0.30, 0.600, 0.612), (-0.20, 0.604, 0.624)], FULL, 14, us=BOX, vs=2, tone=HIDE, rims="bt", thick=0.025)]


def warden_glove():
    return [Y.glove(HIDE), Y.wrist(HIDE), lobe("Back", [(-0.15, 0.532, 0.532), (0.0, 0.546, 0.546), (0.13, 0.546, 0.546)], 90, 34, "shield", n=8, us=3, thick=0.03, **gilded(inset=0.026))]


def warden_cuisse():
    """Mail to the knee, a steel leaf on the thigh."""
    m = mail()
    return [Y.hose(MAIL, relief=m["relief"], layers=m["layers"]), lobe("Thigh", [(-0.46, 0.555, 0.590), (-0.04, 0.550, 0.585), (0.40, 0.520, 0.545)], 14, 44, "shield", n=7, us=5, belly=0.02, thick=0.04, **gilded(more=lambda c: 0.022 * np.abs(np.cos(c.x * 11)) ** 0.7 * smooth(0.05, 0.09, c.e)))]


def warden_greave():
    """A riding boot under a fluted shin; the knee is a small leaf of its own."""
    m = mail()
    return [Y.hose(MAIL, True, relief=m["relief"], layers=m["layers"]), Y.drum(A.KNEE, MAIL, **mail()), limb("Shaft", [(-0.60, 0.525, 0.530), (-0.05, 0.545, 0.560), (0.30, 0.560, 0.580)], FULL, 8, us=BOX, vs=3, tone=HIDE, rims="t", back=True, thick=0.045, at=(0.01, 0), relief=lambda c: H.seams(c) * 0.6),
            lobe("Shin", [(-0.56, 0.555, 0.575), (-0.10, 0.570, 0.605), (0.26, 0.580, 0.625)], 0, 42, "shield", n=6, us=7, belly=0.035, thick=0.045, **gilded(more=lambda c: 0.022 * np.abs(np.cos(c.x * 11)) ** 0.7 * smooth(0.05, 0.09, c.e))),
            S.poleyn("Knee", [(0.26, 0.565, 0.610), (0.56, 0.575, 0.650), (0.88, 0.530, 0.575)], "drop", STEEL, half=31, keel=0.08, edge=lambda c: gilt(0.028)[0](c), layers=lambda c, h: [gilt(0.028)[1](c)])]


# ===================================================================================== Vanguard: the first over the wall
VAN, GILT, RED, KID = O.VG_STEEL, replace(O.VG_GILT, base="#CDA24C"), replace(O.VG_RED, base="#7E1C2C", light="#B85A66", dark="#2C070D"), O.VG_HIDE


def rays(c, x, z, step=0.15, rise=0.75, wide=0.014):
    """Gilt chevrons pointing down the middle line, 0..1."""
    return smooth(wide + 0.004, wide - 0.004, np.abs(((z - rise * np.abs(x)) / step) % 1 - 0.5) * step)


def armoury(sides="btlr", inset=0.030, step=0.17, **kw):
    """Bright plate of the Auramvale armouries: a gilt lip and fine gilt chevrons."""
    lip, paint = gilt(inset, sides)

    def relief(c):
        c.ray = rays(c, c.x, c.y, step) * smooth(inset + 0.035, inset + 0.050, c.e)
        k = ((c.y - 0.75 * np.abs(c.x)) / step + 0.5) % 1
        return lip(c) + 0.020 * k * smooth(inset + 0.02, inset + 0.05, c.e) + 0.010 * c.ray + 0.022 * smooth(0.12, 0.0, np.abs(c.x))
    return dict(tone=VAN, relief=relief, layers=lambda c, h: [(c.ray, GILT), (paint(c)[0], GILT)], **kw)


def crest(name, rows, thick, tone, y, z=0.10, count=49):
    """Horsehair along the curve of the head from temple to temple, cut uneven, in a gilt strip. rows = [(degrees from upright, inner radius, height)], one side; the other mirrors it."""
    rows = [(-a, r, h) for a, r, h in rows[:0:-1]] + rows
    t = np.linspace(0, 1, len(rows))
    ang, inner, high = (K.PchipInterpolator(t, [q[k] for q in rows]) for k in range(3))
    lock = lambda v: np.interp(np.asarray(v) * (count - 1), np.arange(count), 0.78 + 0.22 * (np.sin(np.arange(count) * 5.17 + 1) * 43758.5453 % 1) + 0.07 * (np.arange(count) % 2))
    shut = lambda v: np.interp(np.minimum(v, 1 - v), [0, 0.021, 0.042], [0, 0.8, 1])  # closed at both ends
    end = lambda v: np.abs(2 * np.asarray(v) - 1) ** 2

    def hair_(u, v):  # u runs round the cross section, v from her right side to her left
        q = 2 * math.pi * u
        tip = 0.5 - 0.5 * np.cos(q)
        a = np.radians(ang(v))
        out = inner(v) + high(v) * tip * (1 + (lock(v) - 1) * tip)
        side = thick * np.sin(q) * (0.55 + 0.45 * np.cos(q / 2) ** 2) * shut(v)
        return np.stack([out * np.sin(a), y + side + (0.05 + 0.20 * end(v)) * tip, z + out * np.cos(a)], -1)  # it falls back, most at the ends

    def strip_(u, v):
        q = 2 * math.pi * u
        a = np.radians(ang(v) * 1.03)
        out = inner(v) + 0.035 + 0.050 * np.sign(np.cos(q)) * np.abs(np.cos(q)) ** 0.5 * shut(v)
        return np.stack([out * np.sin(a), y + 0.02 * end(v) - thick * 1.20 * np.sign(np.sin(q)) * np.abs(np.sin(q)) ** 0.5 * shut(v), z + out * np.cos(a)], -1)
    rim = lambda c: np.minimum(c.u, 1 - c.u)
    strand = lambda c: np.abs(np.sin(c.v * 250 + 5 * noise(c.x, c.y, 1.2, 3) + 3 * rim(c))) ** 0.6
    return [K.surface(name, hair_, 9, count, tone, closed=True, rims="", relief=lambda c: 0.022 * strand(c) + 0.018 * noise(c.x, c.y, 5, 4), layers=lambda c, h: [(0.35 * smooth(0.36, 0.49, rim(c)) * strand(c), replace(RED, base="#B04450"))]),
            K.surface(name + "Strip", strip_, 9, 25, GILT, closed=True, rims="")]


def vanguard_helm():
    """An open helm of the old armouries: a pointed brow, shaped cheek plates, and a crimson crest standing across the head from temple to temple."""
    flute = lambda c: 0.022 * np.abs(np.cos(c.u * math.pi * 14)) ** 0.7 * smooth(0.05, 0.16, c.eb) * smooth(0.85, 0.5, c.v) + 0.016 * smooth(0.034, 0.026, c.eb)
    skull = limb("Skull", [(0.20, 0.798, 0.738), (0.38, 0.800, 0.740), (0.60, 0.715, 0.672), (0.78, 0.500, 0.480), (0.86, 0.250, 0.250), (0.885, 0.004, 0.004)], FULL, 2.2, us=23, vs=7, tone=VAN, at=Y.SNUG, rims="b", back=True, thick=0.03,
                 low=lambda th: 0.045 * smooth(60, 20, near(th, 0)) - 0.22 * smooth(105, 180, near(th, 0)), bulge=lambda th, z: 0.09 * smooth(120, 180, near(th, 0)) * smooth(0.18, 0.0, z), relief=flute, layers=lambda c, h: [(smooth(0.032, 0.026, c.eb), GILT)])
    lip, paint = gilt(0.028)

    def brow(c):
        c.ray = rays(c, c.x, -c.y, 0.115, 0.55, 0.012) * smooth(0.05, 0.07, c.e)
        return lip(c) + 0.012 * c.ray
    parts = [skull, limb("Brow", [(0.215, 0.814, 0.752), (0.31, 0.818, 0.756), (0.40, 0.812, 0.750)], (-88, 88), 2.2, us=17, vs=4, tone=VAN, at=Y.SNUG, rims="btlr", back=True, thick=0.035,
                          high=lambda th: 0.17 * np.clip(1 - near(th, 0) / 42, 0, 1) - 0.06 * smooth(45, 88, near(th, 0)), low=lambda th: 0.030 * smooth(50, 15, near(th, 0)) - 0.055 * np.clip(1 - near(th, 0) / 11, 0, 1), bulge=lambda th, z: -0.33 * np.clip(z - 0.39, 0, 1), relief=brow, layers=lambda c, h: [(c.ray, GILT), paint(c)])]
    for s in (-1, 1):  # cheek plates cut in two curves, as on the old statues
        cut = lambda v: np.interp(v, [0, 0.12, 0.30, 0.48, 0.62, 0.80, 1.0], [17, 9, 3, 5, 9, 4, 0])
        a, b = sorted((s * 44, s * 92))
        parts.append(limb(f"Cheek{s}", [(-0.43, 0.835, 0.785), (-0.15, 0.830, 0.765), (0.22, 0.822, 0.755)], (a, b), 2.2, us=7, vs=[0, 0.12, 0.3, 0.48, 0.62, 0.8, 1], at=Y.SNUG, rims="btlr", back=True, thick=0.035, sides=cut, **armoury(step=0.14, inset=0.026)))
        parts.append(disc(f"Sun{s}", tuple(W.skin(s * 80, 0.285, 0.105)), tuple((W.skin(s * 80, 0, 1) - (0, Y.SNUG[1], 0)) * (1, 1, 0)), 0.130, [(1, -0.03), (0.70, 0.020), (0.46, 0.024), (0, 0.055)], GILT, 24, edge=lambda q: 0.72 + 0.28 * np.abs(np.cos(np.radians(np.asarray(q) * 6)))))
    parts += crest("Crest", [(0, 0.770, 0.34), (18, 0.785, 0.335), (34, 0.825, 0.29), (47, 0.850, 0.22), (58, 0.855, 0.13)], 0.115, RED, Y.SNUG[1] + 0.02)
    at = W.skin(0, 0.330, 0.058)
    return parts + [disc("SunRim", tuple(at), (0, -1, 0.05), 0.110, [(1, -0.02), (0.72, 0.012), (0.50, 0.014), (0, 0.0)], GILT, 24, edge=lambda q: 0.72 + 0.28 * np.abs(np.cos(np.radians(np.asarray(q) * 6)))), disc("Gem", tuple(at + (0, -0.006, 0)), (0, -1, 0.05), 0.050, [(1, 0), (0.7, 0.016), (0, 0.022)], A.GEM, 8)]


def vanguard_torso():
    """Breast and back drawn to a point, then four pointed plates that close toward the belt like the feathers of a wing."""
    quilt = lambda c: 0.022 * np.minimum(np.abs(np.sin((c.x + c.y) * 11)), np.abs(np.sin((c.x - c.y) * 11))) ** 0.6
    parts = [Y.bodice(RED, relief=quilt), Y.neck(RED, 0.80)]
    for name, centre, out in (("Breast", 0, 0.0), ("Backplate", 180, -0.01)):
        parts.append(Y.breast(name, centre, out=out, point=0.26, **armoury(step=0.21, inset=0.036)))
    for i, (foot, out) in enumerate(((0.02, 0.086), (-0.095, 0.070), (-0.21, 0.054), (-0.325, 0.038))):
        dip = lambda th: -0.15 * np.clip(1 - near(th, 0) / 58, 0, 1) - 0.10 * np.clip(1 - near(th, 180) / 58, 0, 1)
        lip, paint = gilt(0.026, "b")
        parts.append(Y.ring(f"Plume{i}", foot, 0.18, out, VAN, low=dip, high=dip, relief=lambda c, lip=lip: lip(c) + 0.022 * smooth(c.height, 0, c.y), layers=lambda c, h, paint=paint: [paint(c)]))
    parts.append(Y.yoke(RED, relief=quilt))
    parts.append(Y.ring("Belt", -0.560, 0.15, 0.052, KID, lip=0.0, rims="bt", relief=lambda c: 0.010 * smooth(0.024, 0.016, np.minimum(c.eb, c.et)), layers=lambda c, h: [(smooth(0.022, 0.016, np.minimum(c.eb, c.et)), GILT)]))
    sun = lambda q: 0.70 + 0.30 * np.abs(np.cos(np.radians(np.asarray(q) * 6)))
    parts += [disc("SunRim", (0, -0.555, -0.490), (0, -1, 0), 0.175, [(1, -0.04), (0.72, 0.026), (0.50, 0.032), (0, 0.0)], GILT, 24, edge=sun), disc("Sun", (0, -0.565, -0.490), (0, -1, 0), 0.082, [(1, 0), (0.7, 0.035), (0, 0.05)], A.GEM, 10)]
    lip, paint = gilt(0.030, "tlr")
    parts.append(limb("Gorget", [(0.62, 0.95, 0.610), (0.76, 0.800, 0.590), (0.955, 0.780, 0.680)], (20, 340), 3, us=17, vs=4, tone=VAN, rims="btlr", back=True, thick=0.045, low=lambda th: -0.05 * np.clip(1 - near(th, 90) / 40, 0, 1) - 0.05 * np.clip(1 - near(th, 270) / 40, 0, 1), relief=lambda c: lip(c) + 0.014 * np.abs(np.cos(c.u * math.pi * 16)) * smooth(0.05, 0.10, c.et), layers=lambda c, h: [paint(c)]))
    return parts


def vanguard_pauldron():
    """Four narrow plates laid over each other down the arm, each drawn to a point; the armoury's sun on the topmost."""
    clear = lambda th: 0.30 * A.window(th, -90, 50, 24)
    m = mail()
    parts = [Y.sleeve(MAIL, relief=m["relief"], layers=m["layers"])]
    stations = [-34, 0, 31, 45, 59, 90, 121, 135, 149, 180, 214]
    for i in range(3):
        z, r_ = -0.27 + 0.18 * i, 0.664 - 0.012 * i
        lip, paint = gilt(0.028, "blr")
        parts.append(limb(f"Lame{i}", [(z, r_ + 0.020, r_), (z + 0.14, r_, r_ - 0.015), (z + 0.30, r_ - 0.055, r_ - 0.060)], (-34, 214), 5, us=stations, vs=3, tone=VAN, rims="blr", back=True, thick=0.04, low=lambda th: -0.16 * np.clip(1 - near(th, 90) / 52, 0, 1), relief=lambda c, lip=lip: lip(c) + 0.020 * smooth(c.height, 0, c.y), layers=lambda c, h, paint=paint: [paint(c)]))
    lip, paint = gilt(0.030, "b")

    def rayed(c):  # rays run out over the shoulder from where it meets the neck
        x, y = c.P[..., 0] + 0.75, c.P[..., 1]
        a = np.degrees(np.arctan2(y, x)) / 13
        c.ray = smooth(0.016, 0.009, np.abs(a % 1 - 0.5) / 4.4 * np.hypot(x, y)) * smooth(0.05, 0.08, c.eb) * smooth(0.35, 0.60, np.hypot(x, y))
        return lip(c) + 0.020 * np.abs(a % 1 - 0.5) + 0.012 * c.ray
    parts.append(limb("Cap", [(0.24, 0.655, 0.645), (0.46, 0.640, 0.632), (0.655, 0.605, 0.605), (0.735, 0.44, 0.44), (0.775, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=VAN, rims="b", back=True, thick=0.045, low=lambda th: clear(th) - 0.17 * np.clip(1 - near(th, 90) / 52, 0, 1), relief=rayed, layers=lambda c, h: [(c.ray, GILT), paint(c)]))
    return parts + [disc("ArmSun", (0.665, 0, 0.40), (1, 0, 0.08), 0.155, [(1, -0.03), (0.70, 0.022), (0.46, 0.026), (0, 0.060)], GILT, 24, edge=lambda q: 0.70 + 0.30 * np.abs(np.cos(np.radians(np.asarray(q) * 6))))]


def vanguard_bracer():
    point = lambda th: 0.24 * np.clip(1 - near(th, 90) / 52, 0, 1)
    plate_ = armoury("bt", 0.028, 0.16)
    base = plate_.pop("relief")

    def relief(c):  # the chevrons follow the outer side of the arm
        x = c.x
        c.x = (np.degrees(np.arctan2(c.P[..., 0], -c.P[..., 1])) - 90) / 57.3 * 0.55
        c.x = np.where(np.abs(c.x) > 0.62, 9.0, c.x)
        h = base(c)
        c.ray = c.ray * (np.abs(c.x) < 0.5)
        c.x = x
        return h
    return [*Y.under(MAIL, **mail()), Y.drum(A.ELBOW, MAIL, **mail()), limb("Vambrace", [(-0.46, 0.562, 0.550), (-0.14, 0.602, 0.590), (0.13, 0.626, 0.632)], FULL, 14, us=BOX, vs=4, rims="bt", back=True, thick=0.04, high=point, relief=relief, **plate_)]


def vanguard_glove():
    return [Y.glove(KID), Y.wrist(KID), lobe("Back", [(-0.15, 0.532, 0.532), (0.0, 0.546, 0.546), (0.13, 0.546, 0.546)], 90, 36, "shield", n=8, us=5, thick=0.03, **armoury(inset=0.024, step=0.12))]


def vanguard_cuisse():
    quilt = lambda c: 0.018 * np.minimum(np.abs(np.sin((c.x + c.y) * 11)), np.abs(np.sin((c.x - c.y) * 11))) ** 0.6
    return [Y.hose(RED, relief=quilt), lobe("Thigh", [(-0.50, 0.560, 0.600), (-0.04, 0.555, 0.595), (0.42, 0.522, 0.550)], 14, 50, "shield", n=7, us=7, belly=0.02, thick=0.04, **armoury(step=0.18))]


def vanguard_greave():
    """A closed greave to the knee, chevrons down the shin; the knee plate rises to a point."""
    lip, paint = gilt(0.030, "t")

    def shin(c):
        front = (c.P[..., 1] < 0) * smooth(0.48, 0.44, np.abs(c.P[..., 0]))
        c.ray = rays(c, c.P[..., 0], c.P[..., 2], 0.17) * front * smooth(0.04, 0.07, np.minimum(c.eb, c.et))
        flutes = 0.020 * np.abs(np.cos(c.u * math.pi * 22)) ** 0.6 * (1 - front) * smooth(0.04, 0.08, c.et)
        return lip(c) + 0.010 * c.ray + 0.03 * smooth(0.14, 0.0, np.abs(c.P[..., 0])) * (c.P[..., 1] < 0) + flutes
    knee, edge = gilt(0.028), None
    return [Y.hose(RED, True), Y.drum(A.KNEE, RED), limb("Greave", [(-0.60, 0.540, 0.545), (-0.12, 0.558, 0.580), (0.28, 0.570, 0.600)], FULL, 12, us=[-180, -146, -124, -56, -34, -17, 0, 17, 34, 56, 124, 146, 180], vs=4, tone=VAN, rims="t", back=True, thick=0.04, at=(0.01, 0), high=lambda th: 0.07 * np.clip(1 - near(th, 0) / 40, 0, 1), relief=shin, layers=lambda c, h: [(c.ray, GILT), paint(c)]),
            S.poleyn("Knee", [(0.26, 0.570, 0.620), (0.58, 0.580, 0.660), (0.94, 0.530, 0.575)], "lancet", VAN, half=32, keel=0.10, edge=lambda c: knee[0](c), layers=lambda c, h: [knee[1](c)])]


# ===================================================================================== Warlord: she is the standard
INK, BRASS, WINE, NIGHT = replace(O.WL_BLACK, base="#3A3A42", light="#A2A2B0"), replace(O.WL_BRASS, base="#B48A44"), replace(O.WL_WINE, base="#5E1E30", light="#A85A6A", dark="#220810"), O.WL_HIDE
LACE = replace(WINE, base="#6C1E30", light="#9A4456", dark="#220810")
WOLF = H.Pelt(NIGHT, NIGHT, WINE, H.hair("#6A6460"), H.hair("#B9B0A4"), BRASS, (), True)
rings_ = lambda: O.links(replace(O.WL_BLACK, base="#4A4A52", light="#A8A8B4"))
HORN = replace(O.WL_BONE, base="#2E2A2C", light="#8A827C", dark="#0E0C0E")
RINGS = replace(O.WL_BLACK, base="#4A4A52", light="#A8A8B4")


def brassed(inset=0.030, sides="btlr"):
    """As gilt(), in brass."""
    lip, paint = gilt(inset, sides)
    return lip, (lambda c: (paint(c)[0], BRASS))


def lamellar(tone=INK, row=0.150, wide=0.105, sides="btlr", inset=0.028, around=None, **kw):
    """Small lacquered plates laid in rows, every row over the one above it, laced with wine cord."""
    lip, paint = brassed(inset, sides)

    def relief(c):
        k = c.y / row
        x = (np.degrees(np.arctan2(c.P[..., 0], -c.P[..., 1])) / 57.3 * around if around else c.x) / wide
        q, up = x % 1 - 0.5, k % 1
        keep = smooth(inset + 0.004, inset + 0.018, np.minimum.reduce([v for n, v in (("b", c.eb), ("t", c.et), ("l", c.es)) if n in sides] or [np.full_like(c.x, 9.0)]))
        foot = 0.10 + 0.14 * (2 * np.abs(q)) ** 2.5  # each plate has a round foot
        c.lace = keep * smooth(0.020, 0.012, np.abs(np.abs(q) - 0.17) * wide) * smooth(0.40, 0.46, up) * smooth(0.86, 0.80, up)
        gap = smooth(0.012, 0.004, (0.5 - np.abs(q)) * wide)
        return lip(c) + keep * (0.034 * smooth(foot - 0.03, foot + 0.03, up) * (1 - 0.65 * up) - 0.012 * gap + 0.010 * c.lace)
    return dict(tone=tone, relief=relief, layers=lambda c, h: [(0.95 * c.lace, LACE), paint(c)], **kw)


def fangs(c, d, deep=0.075, wide=0.085, x=None):
    """A row of brass teeth standing on an edge; d = the distance from it."""
    q = np.abs(((c.x if x is None else x) / wide) % 1 - 0.5) * 2
    return smooth(0.0, 0.10, (1 - d / deep) - q)


def strands(c):
    """Horsehair along a roll."""
    return 0.024 * np.abs(np.sin(c.u * math.pi * 11 + 0.8 * np.sin(c.y * 5))) ** 0.7


def warlord_helm():
    """Two tall horns rise from the temples and close toward each other like a lyre; between them a low crown of black lames laid flat over the head, and a horsetail bound at the back: her army rallies to it, so she is her own standard."""
    rows = [(0.20, 0.802, 0.740), (0.38, 0.806, 0.748), (0.53, 0.770, 0.720), (0.645, 0.665, 0.625), (0.705, 0.480, 0.460), (0.725, 0.004, 0.004)]

    def lames(c):  # long plates from brow to nape, each lying over the next one outward
        k = np.abs(c.P[..., 0]) / 0.155
        c.seam = smooth(0.16, 0.08, np.minimum(k % 1, 1 - k % 1) * (k > 0.5) + (k <= 0.5)) * smooth(0.40, 0.44, c.P[..., 2])
        return 0.040 * (1 - k % 1) * smooth(0.38, 0.46, c.P[..., 2])
    skull = limb("Crown", rows, FULL, 2.2, us=25, vs=[0, 0.15, 0.32, 0.5, 0.7, 0.86, 1], tone=INK, at=Y.SNUG, rims="b", back=True, thick=0.03, relief=lames, layers=lambda c, h: [(0.9 * c.seam, BRASS)])
    lip, paint = brassed(0.024, "bt")

    def band(c):
        c.tooth = fangs(c, c.eb - 0.030, 0.105, 0.105) * (c.eb > 0.028)
        return lip(c) + 0.014 * c.tooth
    parts = [skull, limb("Brow", [(0.215, 0.824, 0.762), (0.30, 0.830, 0.768), (0.39, 0.824, 0.764)], FULL, 2.2, us=21, vs=3, tone=WINE, at=Y.SNUG, rims="bt", back=True, thick=0.035, low=lambda th: 0.030 * smooth(50, 15, near(th, 0)) - 0.050 * smooth(90, 180, near(th, 0)), high=lambda th: 0.10 * np.clip(1 - near(th, 0) / 26, 0, 1),
                          relief=band, layers=lambda c, h: [(c.tooth, BRASS), paint(c)])]
    for s in (-1, 1):  # black horn, ringed, tipped with brass
        way = [(s * 0.62, -0.10, 0.44), (s * 0.92, -0.10, 0.66), (s * 1.06, -0.08, 1.02), (s * 1.00, -0.03, 1.42), (s * 0.78, 0.04, 1.76), (s * 0.60, 0.10, 1.98)]
        parts.append(O.horn(f"Horn{s}", way, 0.200, HORN, 13, 9, relief=lambda c: 0.022 * np.abs(np.sin(c.y * 19)) * smooth(0.80, 0.55, c.v), layers=lambda c, h: [(smooth(0.80, 0.82, c.v), BRASS)]))
        parts.append(roll(f"HornCollar{s}", [(s * 0.655, -0.10, 0.465), (s * 0.80, -0.10, 0.560)], 0.232, BRASS, us=3, sides=12, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 12))))
    # the horsetail, bound with brass at the back of the crown
    y0 = Y.SNUG[1]
    tail = [(0, y0 + 0.50, 0.66), (0, y0 + 0.72, 0.84), (0.02, y0 + 0.98, 0.78), (0.05, y0 + 1.12, 0.48), (0.08, y0 + 1.14, 0.12), (0.10, y0 + 1.18, -0.20)]
    parts.append(roll("Horsetail", tail, lambda u: np.interp(u, [0, 0.12, 0.40, 0.70, 0.90, 1.0], [0.075, 0.115, 0.165, 0.165, 0.095, 0.012]), LACE, us=12, sides=10, relief=strands))
    parts.append(roll("Binding", [(0, y0 + 0.50, 0.65), (0, y0 + 0.625, 0.775)], 0.112, BRASS, us=3, sides=10))
    for s in (-1, 1):  # three laced lames beside each cheek
        a, b = sorted((s * 47, s * 98))
        parts.append(limb(f"Cheek{s}", [(-0.40, 0.838, 0.790), (-0.10, 0.830, 0.765), (0.24, 0.816, 0.748)], (a, b), 2.2, us=7, vs=4, at=Y.SNUG, rims="blr", back=True, thick=0.03, low=lambda th: -0.10 * np.clip(1 - near(th, s * 70) / 26, 0, 1), **lamellar(sides="blr", inset=0.024, row=0.165)))
        parts.append(disc(f"Boss{s}", tuple(W.skin(s * 72, 0.300, 0.100)), tuple((W.skin(s * 72, 0, 1) - (0, Y.SNUG[1], 0)) * (1, 1, 0)), 0.105, [(1, -0.04), (0.94, 0.024), (0.66, 0.028), (0.56, 0.010), (0, 0.045)], BRASS, 12))
    parts.append(limb("Nape", [(-0.20, 1.040, 1.060), (0.02, 0.900, 0.890), (0.24, 0.806, 0.744)], (100, 260), 2.2, us=13, vs=4, at=Y.SNUG, rims="blr", back=True, thick=0.03, **lamellar(sides="blr", inset=0.024, row=0.150)))
    at = W.skin(0, 0.350, 0.082)
    return parts + [disc("GemRim", tuple(at), (0, -1, 0.06), 0.085, [(1, -0.03), (0.95, 0.024), (0.70, 0.028), (0, 0.0)], BRASS, 6), disc("Gem", tuple(at + (0, -0.008, 0)), (0, -1, 0.06), 0.055, [(1, 0), (0.7, 0.028), (0, 0.040)], replace(A.GEM, base="#A8303E"), 6)]


def warlord_torso():
    """Laced lacquer from the breast to the waist, black hoops below it, a chain of office from shoulder to shoulder."""
    parts = [Y.bodice(WINE), Y.neck(WINE, 0.82)]
    for name, centre, out in (("Breast", 0, 0.0), ("Backplate", 180, -0.01)):
        parts.append(Y.breast(name, centre, out=out, point=0.10, **lamellar()))
    for i, (foot, out) in enumerate(((-0.015, 0.082), (-0.155, 0.062), (-0.295, 0.042))):
        dip = lambda th, k=i: 0.10 * np.clip(1 - near(th, 0) / 45, 0, 1) - 0.05 * np.clip(1 - near(th, 180) / 50, 0, 1)
        lip, paint = brassed(0.026, "b")
        parts.append(Y.ring(f"Hoop{i}", foot, 0.18, out, INK, low=dip, high=dip, relief=lambda c, lip=lip: lip(c) + 0.024 * smooth(c.height, 0, c.y), layers=lambda c, h, paint=paint: [paint(c)]))
    parts.append(Y.yoke(WINE))

    def girdle(c):
        c.tooth = fangs(c, c.eb - 0.024, 0.115, 0.100) * (c.eb > 0.022)
        return 0.014 * c.tooth + 0.012 * smooth(0.026, 0.018, np.minimum(c.eb, c.et))
    parts.append(Y.ring("Girdle", -0.565, 0.20, 0.056, NIGHT, lip=0.0, rims="bt", relief=girdle, layers=lambda c, h: [(np.maximum(c.tooth, smooth(0.024, 0.018, np.minimum(c.eb, c.et))), BRASS)]))
    parts += [disc("Buckle", (0, -0.560, -0.470), (0, -1, 0), 0.165, [(1, -0.04), (0.95, 0.034), (0.70, 0.038), (0.62, 0.010), (0, 0.045)], BRASS, 6)]
    # the chain of office: brass links from shoulder to shoulder, a wolf's tooth of brass at its middle
    way = [(-0.70, -0.42, 0.80), (-0.52, -0.660, 0.58), (-0.24, -0.790, 0.38), (0, -0.815, 0.31), (0.24, -0.790, 0.38), (0.52, -0.660, 0.58), (0.70, -0.42, 0.80)]
    parts.append(roll("Chain", way, 0.040, BRASS, us=29, sides=6, relief=lambda c: 0.030 * np.abs(np.sin(c.x * 24)) ** 0.6))
    parts += [disc("Pendant", (0, -0.845, 0.25), (0, -1, 0.05), 0.120, [(1, -0.03), (0.94, 0.026), (0.66, 0.030), (0.58, 0.006), (0, 0.040)], BRASS, 6)] + O.spike("Tooth", (0, -0.850, 0.17), (0, -0.815, -0.06), 0.050, BRASS)
    parts.append(limb("Collar", [(0.70, 0.90, 0.590), (0.80, 0.755, 0.590), (0.98, 0.800, 0.700)], (34, 326), 3, us=17, vs=3, tone=INK, rims="btlr", back=True, thick=0.045, **{k: v for k, v in lamellar(sides="btlr", inset=0.034, row=0.14).items() if k != "tone"}))
    return parts


def warlord_arm(left=False):
    """Laced lames over fine mail. A grey wolf lies over her left shoulder; the right one bears three brass teeth."""
    m = rings_()
    clear = lambda th: 0.30 * A.window(th, -90, 50, 24)
    skirt = lambda th: -0.06 * np.clip(1 - near(th, 90) / 60, 0, 1)
    parts = [Y.sleeve(RINGS, relief=m["relief"], layers=m["layers"]),
             limb("Lames", [(-0.27, 0.690, 0.672), (0.02, 0.665, 0.650), (0.34, 0.628, 0.620)], (-38, 218), 5, us=[-38, -20, 0, 31, 45, 59, 90, 121, 135, 149, 180, 200, 218], vs=4, rims="blr", back=True, thick=0.04, low=skirt, **lamellar(sides="blr"))]
    lip, paint = brassed(0.034, "b")

    def cap(c):
        c.tooth = fangs(c, c.eb - 0.036, 0.125, 0.125) * (c.eb > 0.034)
        return lip(c) + 0.014 * c.tooth
    parts.append(limb("Cap", [(0.30, 0.672, 0.660), (0.48, 0.650, 0.642), (0.655, 0.607, 0.607), (0.735, 0.44, 0.44), (0.775, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=INK, rims="b", back=True, thick=0.045, low=clear, relief=cap, layers=lambda c, h: [(c.tooth, BRASS), paint(c)]))
    if left:
        parts.append(H.pelt("Wolf", [(0.16, 0.775, 0.755), (0.40, 0.735, 0.720), (0.64, 0.680, 0.675), (0.80, 0.50, 0.50), (0.845, 0.004, 0.004)], FULL, WOLF, us=25, n=4.5, ragged=0.13, size=0.22, low=lambda th: 0.22 * A.window(th, -90, 50, 24)))
        parts.append(disc("Clasp", (0.40, -0.700, 0.50), (0.35, -1, 0.1), 0.115, [(1, -0.04), (0.94, 0.030), (0.66, 0.034), (0.56, 0.010), (0, 0.045)], BRASS, 6))
    else:
        for i, (y, z, r_) in enumerate(((-0.27, 0.30, 0.060), (0.0, 0.34, 0.078), (0.27, 0.30, 0.060))):
            parts += O.spike(f"Tooth{i}", (0.60, y, z + 0.22), (0.80 if i != 1 else 0.86, y * 1.1, z + 0.44 + 0.04 * (i == 1)), r_, BRASS)
    return parts


def warlord_bracer():
    m = rings_()
    lip, paint = brassed(0.026, "bt")
    return [*Y.under(RINGS, relief=m["relief"], layers=m["layers"]), Y.drum(A.ELBOW, RINGS, **m), limb("Vambrace", [(-0.46, 0.562, 0.550), (-0.14, 0.602, 0.594), (0.13, 0.626, 0.636)], FULL, 14, us=BOX, vs=4, tone=INK, rims="bt", back=True, thick=0.04, high=lambda th: 0.22 * np.clip(1 - near(th, 90) / 52, 0, 1),
            relief=lambda c: lip(c) + 0.034 * (1 - (c.y / 0.15) % 1) * smooth(0.03, 0.06, np.minimum(c.eb, c.et)), layers=lambda c, h: [paint(c)]), limb("Cord", [(-0.27, 0.616, 0.608), (-0.18, 0.628, 0.616)], FULL, 14, us=BOX, vs=2, tone=LACE, rims="bt", thick=0.022, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 34 + c.y * 26)))]


def warlord_glove():
    return [Y.glove(NIGHT), Y.wrist(NIGHT), lobe("Back", [(-0.15, 0.532, 0.532), (0.0, 0.546, 0.546), (0.13, 0.546, 0.546)], 90, 36, "shield", n=8, us=5, thick=0.03, **lamellar(row=0.10, wide=0.09, inset=0.022))]


def warlord_cuisse():
    return [Y.hose(WINE), lobe("Thigh", [(-0.50, 0.560, 0.600), (-0.04, 0.555, 0.595), (0.42, 0.522, 0.550)], 14, 50, "shield", n=7, us=7, belly=0.02, thick=0.04, **lamellar())]


def warlord_greave():
    """Black hoops down the shin, wolf fur over the edge of the boot, a brass-edged point on the knee."""
    lip, paint = brassed(0.028, "bt")
    knee = brassed(0.030)
    return [Y.hose(WINE, True), Y.drum(A.KNEE, WINE), limb("Shin", [(-0.60, 0.540, 0.545), (-0.12, 0.556, 0.576), (0.16, 0.566, 0.590)], FULL, 12, us=[-180, -146, -124, -56, -34, -17, 0, 17, 34, 56, 124, 146, 180], vs=4, tone=INK, rims="t", back=True, thick=0.04, at=(0.01, 0),
            relief=lambda c: lip(c) + 0.034 * (1 - ((c.y + 0.25 * np.abs(c.P[..., 0]) * (c.P[..., 1] < 0)) / 0.17) % 1) * smooth(0.03, 0.06, np.minimum(c.eb, c.et)), layers=lambda c, h: [paint(c)]),
            H.pelt("BootFur", [(0.10, 0.630, 0.655), (0.22, 0.640, 0.665), (0.33, 0.590, 0.605)], FULL, WOLF, us=17, n=6.0, ragged=0.06, size=0.20),
            S.poleyn("Knee", [(0.28, 0.570, 0.625), (0.58, 0.580, 0.665), (0.96, 0.530, 0.580)], "spire", INK, half=32, keel=0.10, edge=lambda c: knee[0](c), layers=lambda c, h: [knee[1](c)])]


# =====================================================================================
BUILDERS = {
    "WayfarerLady": dict(Helm=M.woven(wayfarer_helm), Torso=M.woven(wayfarer_torso), Pauldron=M.woven(wayfarer_pauldron), Bracer=M.woven(wayfarer_bracer), Glove=wayfarer_glove, Cuisse=M.woven(wayfarer_cuisse), Greave=M.woven(wayfarer_greave), Boot=lambda: H.shoes(O.WAYFARER)),
    "WardenLady": dict(Helm=warden_helm, Torso=M.woven(warden_torso), Pauldron=M.woven(warden_pauldron), Bracer=M.woven(warden_bracer), Glove=warden_glove, Cuisse=warden_cuisse, Greave=M.woven(warden_greave), Boot=lambda: O.G.shoe(HIDE)),
    "VanguardLady": dict(Helm=M.woven(vanguard_helm), Torso=M.woven(vanguard_torso), Pauldron=M.woven(vanguard_pauldron), Bracer=M.woven(vanguard_bracer), Glove=vanguard_glove, Cuisse=M.woven(vanguard_cuisse), Greave=M.woven(vanguard_greave), Boot=O._iron_shoe(O.VANGUARD, VAN)),
    "WarlordLady": dict(Helm=M.woven(warlord_helm), Torso=M.woven(warlord_torso), Pauldron=M.woven(warlord_arm), PauldronL=M.woven(lambda: warlord_arm(True)), Bracer=M.woven(warlord_bracer), Glove=warlord_glove, Cuisse=M.woven(warlord_cuisse), Greave=M.woven(warlord_greave), Boot=O._iron_shoe(O.WARLORD, INK)),
}
DRAPES = {"WayfarerLady": [("RidingSkirt", "#FFFFFF")], "WardenLady": [("PathSurcoat", "#FFFFFF")], "VanguardLady": [("CrestCoat", "#FFFFFF")], "WarlordLady": [("BannerCoat", "#FFFFFF")]}
HAIR, EARS_HIDDEN = {"WayfarerLady": "cap", "WardenLady": "deep", "VanguardLady": "cap", "WarlordLady": "deep"}, ("WardenLady", "VanguardLady", "WarlordLady")
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
