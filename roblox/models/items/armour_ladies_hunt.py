"""The hunters' leathers, the female versions: her Hare, Deer, Boar, Bear and Moonmarked.

Purpose: each hunted pelt gets a wearer of her own (owner, Dec 22), headpiece included; no head repeats another and no two share a cut.
Hare = a rider: a cropped jacket open over a buttoned waistcoat, short tails behind, wide riding breeches, a close bonnet whose two long ears hang to the collar.
Deer = a stalker: a knee-long suede tunic with a fringed hem, a fawn's spotted hide over one shoulder, a soft cap whose long tail falls beside the face.
Boar = a beater: a short double-breasted jacket under a thick padded collar, a belt of tusks; two great tusks curve up beside her cheeks, a mane of bristles behind.
Bear = the whole beast worn as a mantle, its hood with the round ears, over a slim wool coat: wide above, narrow below.
Moonmarked = a coat belted high whose hem is cut like a crescent, and a hat whose brim is the same moon, wide on one side and gone on the other.
Dependencies: lady_kit.py (the shared cloth), panel_cloths.py (their cloths), armour_hunt.py (pelts and colours of the male sets), armour_ladies_road.py (stitching).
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
import armour_lady_helms as W
import armour_ladies_road as R
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_shapes import lobe
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, roll, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
HARE, DEER, BOAR, BEAR, MOON = (H.PELTS[k] for k in ("Hare", "Deer", "Boar", "Bear", "Moonmarked"))
BEAR = replace(BEAR, wild=True, tip=H.hair("#7A5638"))  # shaggy as the wolves: sleek locks this large read as carved wood
HORN = H.HORN
N = 7  # how square the chest is, as in lady_kit.bodice


# ===================================================================================== shared by the five
def swell(th, z):
    """The breast in one curve, as on lady_kit.breast()."""
    return 0.085 * np.exp(-((z - 0.20) / 0.24) ** 2) * Y.near_smooth(th, 0)


def chest(x, z, out=0.05):
    """A point on the front of a fitted coat, `out` studs off the body."""
    a, b = Y.girth(z, 1, out), Y.girth(z, 2, out)
    th = math.degrees(math.atan2(abs(x), b))
    return (x, -(b * (1 - min(abs(x / a), 0.98) ** N) ** (1 / N) + float(swell(th, z))), z)


def fitted(name, tone, out=0.05, foot=-0.60, top=0.80, relief=None, layers=None, span=FULL, **kw):
    """A coat's body cut close: one piece from the shoulders to the hips."""
    zs = [foot, *[z for z in (-0.40, -0.18, 0.02, 0.20, 0.40, 0.62) if foot + 0.06 < z < top - 0.05], top]
    kw.setdefault("us", [k for k in (-180, -149, -118, -90, -62, -45, -30, -15, 0, 15, 30, 45, 62, 90, 118, 149, 180) if span[0] <= k <= span[1]])
    kw.setdefault("rims", "b")
    return limb(name, [(z, Y.girth(z, 1, out), Y.girth(z, 2, out)) for z in zs], span, N, vs=len(zs), tone=tone, relief=relief or R.sewn, layers=layers, bulge=swell, thick=kw.pop("thick", 0.045), **kw)


def tailored(edge=0.0, side=1):
    """Leather sewn from long panels, one side lapped over the other at x = edge: (relief, layers)."""
    def relief(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        a = np.abs(x)
        dart = np.where(front, np.abs(a - 0.52 - 0.10 * smooth(-0.45, 0.35, z)), np.minimum(a, np.abs(a - 0.48 - 0.12 * smooth(-0.45, 0.35, z))))  # the seams that shape it
        lap = front * smooth(edge - 0.006, edge + 0.006, x * side)
        own = np.where(front & (np.abs(x * side - edge) < 0.09), np.abs(x * side - edge - 0.045), 9.0)
        d = np.minimum(np.minimum(np.abs(dart - 0.025), own), np.abs(c.eb - 0.05))
        c.stitch = smooth(0.011, 0.006, d) * (np.abs((x + z) / 0.060 % 1 - 0.5) < 0.32)
        return groove(dart, 0.016, 0.012) + 0.030 * lap + 0.010 * c.stitch + 0.020 * (noise(c.x, c.y, 1.5, 5) - 0.5)
    return dict(relief=relief, layers=R.SEWN)


def buttons(spots, tone, out=0.05, r=0.040, segs=8):
    """Domed buttons on a fitted coat; spots = [(x, z)]."""
    made = []
    for i, (x, z) in enumerate(spots):
        p = np.array(chest(x, z, out + 0.034))
        o = np.array((x * 0.35, -1, 0.0))
        made.append(disc(f"Button{i}", tuple(p), tuple(o), r, [(1, -0.02), (0.88, 0.020), (0.55, 0.014), (0, 0.026)], tone, segs))
    return made


def folded(count=6, deep=0.024, turn=0.5):
    """Folds of a wound cloth."""
    return lambda c: deep * np.abs(np.sin(c.v * math.pi * count / 2 + turn * np.sin(c.u * 19) + 0.8 * noise(c.x, c.y, 1.4, 3))) ** 0.8


def sash(tone, foot=-0.60, tall=0.30, out=0.075, name="Sash", **kw):
    return Y.ring(name, foot, tall, out, tone, lip=0.0, rims="bt", back=True, vs=4, relief=folded(), **kw)


def soft_collar(tone, r=0.095, at=0.885, wide=0.66, deep=(0.555, 0.465), lift=0.03, name="Scarf", us=21, sides=7):
    ring = [(wide * math.sin(t), (-deep[0] if math.cos(t) > 0 else -deep[1]) * math.cos(t), at - lift * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 21)]
    return roll(name, ring, r, tone, us=us, sides=sides, relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 3 + 2.0 * c.y + 0.9 * noise(c.x, c.y, 1.4, 3))))


def down(tip, lift=0.35):
    """Short soft hair without strokes, for small parts: (relief, layers)."""
    soft = lambda c: noise(c.x * 13, c.y * 5, 1.0, 4)
    return dict(relief=lambda c: 0.016 * soft(c) + 0.012 * noise(c.x * 4, c.y * 2, 1.0, 8), layers=lambda c, h: [(np.clip(lift * (0.3 + 1.1 * (soft(c) - 0.3)), 0, 0.7), tip)])


def fringe_of(name, way, thick, tone, tip, us=21, sides=8, wide=0.10):
    """A thick edge of winter fur along a path."""
    fur = H.tufts(tip, wide, 0.034)
    return roll(name, way, thick, tone, us=us, sides=sides, relief=lambda c: fur["relief"](c) + 0.020 * noise(c.x * 9, c.y * 9, 1.0, 5), layers=fur["layers"])


def spotted(p, size=0.30, r=0.046, seed=0.0):
    """A fawn's coat: short hair, pale spots in loose rows."""
    fur = down(p.tip, 0.30)

    def layers(c, h):
        d = np.min([np.hypot(((c.x + o + 0.04 * np.sin(c.y * 9)) % size) - size / 2, ((c.y + o * 0.8) % (size * 0.86)) - size * 0.43) for o in (seed, seed + size / 2)], axis=0)
        return [*fur["layers"](c, h), (0.92 * smooth(r + 0.010, r - 0.008, d + 0.010 * (noise(c.x * 20, c.y * 6, 1, 3) - 0.5)), p.tip)]
    return dict(relief=fur["relief"], layers=layers)


def leather_sleeve(tone, foot=-0.62):
    return Y.sleeve(tone, relief=lambda c: H.seams(c) * 0.6 + 0.020 * (noise(c.x * 0.6, c.y * 2, 2.0, 5) - 0.5))


CLEAR = lambda th: 0.30 * A.window(th, -90, 50, 24)  # nothing hangs into the armpit


def shoulder(name, tone, foot=0.28, out=0.0, **kw):
    """A small sleeve head that stays on the shoulder."""
    kw.setdefault("rims", "b")
    kw.setdefault("low", CLEAR)
    return limb(name, [(foot, 0.635 + out, 0.630 + out), (0.46, 0.625 + out, 0.622 + out), (0.655, 0.603 + out, 0.603 + out), (0.735, 0.44 + out, 0.44 + out), (0.770 + out, 0.004, 0.004)], FULL, 5, us=BOX, vs=5, tone=tone, back=True, thick=0.04, **kw)


def boot(tone, top, wide=0.0, laces=0, relief=None, layers=None):
    """A tall riding boot up to `top`."""
    parts = [limb("Shaft", [(-0.60, 0.530, 0.535), (min(-0.10, (top - 0.60) / 2), 0.548 + wide * 0.5, 0.562 + wide * 0.5), (top, 0.562 + wide, 0.580 + wide)], FULL, 14, us=BOX, vs=3, tone=tone, rims="t", back=True, thick=0.04, relief=relief or (lambda c: H.seams(c) * 0.7), layers=layers)]
    for i in range(laces):
        z = -0.52 + 0.145 * i
        y = 0.575 + wide * 0.6 + 0.012 * i
        parts += [roll(f"Lace{i}{s}", [(-s * 0.13, -y, z), (0, -y - 0.018, z + 0.06), (s * 0.13, -y - 0.003, z + 0.12)], 0.016, R.CORD, us=3, sides=4) for s in (-1, 1)]
    return parts


# ===================================================================================== Hare: the rider
LINEN = replace(R.OAT, base="#D9CDB2")
SNOW = replace(HARE.tip, dark="#A09276")  # winter fur: a dark this pale keeps the locks from turning into stripes


def lop_ear(s, p):
    """One long soft ear. The left one folds over at once and hangs beside the face down to the collar; the right one is pricked up
    and only its last quarter tips forward: a hare that has heard something."""
    if s > 0:
        way = [(0.34, -0.06, 0.70), (0.52, -0.09, 0.82), (0.74, -0.14, 0.80), (0.90, -0.20, 0.58), (0.965, -0.27, 0.22), (0.970, -0.33, -0.14), (0.945, -0.38, -0.46), (0.915, -0.40, -0.70), (0.900, -0.41, -0.84)]
        wide, face, thick, bow, inside = [0.20, 0.25, 0.36, 0.47, 0.45, 0.31, 0.06], (0.84, -0.54, 0.0), 0.11, 0.085, (-0.030, -0.050, -0.045)  # turned half forward, so the hollow shows
    else:
        way = [(-0.34, 0.10, 0.62), (-0.38, 0.14, 0.84), (-0.43, 0.16, 1.06), (-0.48, 0.13, 1.26), (-0.53, 0.03, 1.40), (-0.57, -0.11, 1.40), (-0.60, -0.20, 1.28), (-0.61, -0.22, 1.14)]
        wide, face, thick, bow, inside = [0.18, 0.27, 0.38, 0.42, 0.36, 0.22, 0.04], (1.0, 0.0, 0.15), 0.05, 0.060, (0.0, -0.045, -0.02)
    across = lambda u: np.interp(u, [0, 0.12, 0.30, 0.52, 0.76, 0.92, 1.0], wide)
    fur, rose = down(p.tip, 0.55), H.hair("#D9A894")
    hollow = lambda c: smooth(0.02, 0.09, np.minimum(c.eb, c.et)) * smooth(0.10, 0.24, c.u) * smooth(0.98, 0.88, c.u)
    path = K.PchipInterpolator(np.linspace(0, 1, len(way)), np.array(way))
    dense = [tuple(path(t)) for t in np.linspace(0, 1, 25)]
    us = [0, 0.05, 0.11, 0.17, 0.23, 0.29, 0.36, 0.46, 0.57, 0.68, 0.79, 0.88, 0.95, 1] if s > 0 else [0, 0.15, 0.30, 0.42, 0.50, 0.56, 0.62, 0.68, 0.74, 0.82, 0.91, 1]
    out = K.ribbon(f"Ear{s}", dense, across, p.fur, across=face, us=us, vs=5, bow=bow, rims="bt", thick=thick, back=True, relief=fur["relief"], layers=lambda c, h: [*fur["layers"](c, h), (0.6 * smooth(0.86, 1.0, c.u), p.tip)])
    inner = K.ribbon(f"EarInner{s}", [np.array(q) + np.array(inside) * (1, min(1, i / 6), (i < 7) * (s > 0)) for i, q in enumerate(dense)], lambda u: across(u) * 0.86, p.tip, across=face, us=us, vs=3, bow=bow * 0.6, rims="", flip=s > 0, back=True, layers=lambda c, h: [(0.95 * hollow(c), rose)])
    return [out, inner]


def on_face(th, z, off=0.0):
    """A point on the face itself, a cylinder that lies closer than the hair W.skin() follows."""
    r = math.radians(th)
    return np.array(((0.60 + off) * math.sin(r), -(0.60 + off) * math.cos(r), z))


def hare_helm():
    """A rider's close bonnet, sewn from six panels and edged with white winter fur; the hare's ears hang from it like ribbons."""
    p = HARE
    gore = lambda c: groove(np.abs(((c.u * 6) % 1) - 0.5) * c.width / 6 * smooth(1.0, 0.8, c.v), 0.014, 0.012)

    def relief(c):
        d = np.abs(((c.u * 6) % 1) - 0.5) * c.width / 6 * (1 - 0.7 * c.v)
        c.stitch = smooth(0.011, 0.006, np.abs(d - 0.035)) * (np.abs(c.y / 0.060 % 1 - 0.5) < 0.32) * smooth(0.92, 0.80, c.v)
        return groove(d, 0.016, 0.014) * smooth(0.98, 0.85, c.v) + 0.010 * c.stitch + 0.018 * (K.noise3(c.P, 1.6, 4) - 0.5)
    bonnet = limb("Bonnet", [(0.26, 0.780, 0.722), (0.42, 0.775, 0.720), (0.58, 0.705, 0.665), (0.71, 0.515, 0.495), (0.785, 0.004, 0.004)], FULL, 2.2, us=19, vs=6, tone=p.coat, at=Y.SNUG, rims="b", thick=0.04, low=lambda th: Y.nape(0.62)(th) + 0.10 * np.clip(1 - near(th, 0) / 60, 0, 1), relief=relief, layers=R.SEWN)
    arch = [(62, -0.58), (66, -0.30), (64, 0.0), (54, 0.24), (36, 0.36), (18, 0.395), (0, 0.405)]  # white winter fur round the whole face
    way = [tuple(on_face(-t, z, 0.030 + 0.025 * t / 60)) for t, z in arch] + [tuple(on_face(t, z, 0.030 + 0.025 * t / 60)) for t, z in arch[-2::-1]]
    rim = fringe_of("Rim", way, lambda u: np.interp(np.minimum(u, 1 - u), [0, 0.03, 0.12, 0.5], [0.01, 0.110, 0.115, 0.066]), SNOW, LINEN, 25, 8)

    def pressed(q):  # over the brow the fur is brushed flat against the forehead
        r = np.hypot(q[..., 0], q[..., 1])
        k = 1 - (1 - np.clip((0.655 + 0.34 * (r - 0.655)) / np.maximum(r, 1e-6), 0, 1)) * smooth(0.16, 0.34, q[..., 2]) * smooth(0.60, 0.44, np.abs(q[..., 0])) * (q[..., 1] < 0)
        return q * np.stack([k, k, np.ones_like(k)], -1)
    rim.moves.append(pressed)
    parts = [bonnet, rim]
    for s in (-1, 1):
        parts += lop_ear(s, p)
        a, b = sorted((s * 48, s * 118))
        parts.append(limb(f"Flap{s}", [(-0.52, 0.775, 0.735), (-0.20, 0.800, 0.745), (0.28, 0.790, 0.728)], (a, b), 2.2, us=6, vs=4, tone=p.coat, at=Y.SNUG, rims="blr", back=True, thick=0.04, sides=lambda v: 13 * (1 - v) ** 2, relief=R.sewn, layers=R.SEWN))
    return parts


def hare_torso():
    """A cropped jacket worn open over a linen waistcoat; a green sash wound twice round the waist, breeches buttoned high."""
    p = HARE
    check = lambda c: 0.010 * np.minimum(np.abs(np.sin((c.x + c.y) * 14)), np.abs(np.sin((c.x - c.y) * 14))) ** 0.5
    parts = [Y.bodice(LINEN, relief=check), Y.neck(LINEN, 0.80)]
    vest = lambda c: check(c) + 0.024 * smooth(-0.006, 0.006, c.P[..., 0]) + groove(np.abs(c.eb - 0.05), 0.012, 0.008)
    parts.append(fitted("Waistcoat", LINEN, 0.030, -0.46, 0.80, relief=vest, layers=lambda c, h: [(0.35 * smooth(0.012, 0.004, check(c)), p.lining)], span=(-62, 62)))
    parts += buttons([(0.035, z) for z in (0.36, 0.20, 0.04, -0.12, -0.27)], p.fit, 0.030, 0.034)
    # the jacket stops above the waist and swings away from the middle in a curve
    cut = lambda v: 62 * (1 - v) ** 1.6 * 0 + np.interp(v, [0, 0.25, 0.55, 0.80, 1], [16, 6, 2, 5, 12])
    lines = tailored(-9)
    for s, span in ((1, (22, 180)), (-1, (-180, -22))):
        front = 22 * s
        parts.append(limb(f"Jacket{s}", [(z, Y.girth(z, 1, 0.060 + max(0, -z) * 0.05), Y.girth(z, 2, 0.060 + max(0, -z) * 0.05)) for z in (-0.16, 0.02, 0.20, 0.40, 0.62, 0.82)], span, N, us=[k for k in (-180, -149, -118, -90, -62, -45, -34, -22, 22, 34, 45, 62, 90, 118, 149, 180) if span[0] <= k <= span[1]], vs=6, tone=p.coat,
                          low=lambda th: 0.16 * np.clip(1 - near(th, 0) / 60, 0, 1) - 0.13 * np.clip(1 - near(th, 180) / 60, 0, 1), rims="blr", back=True, thick=0.05, bulge=swell, relief=lines["relief"], layers=lines["layers"]))
        # the lapel, turned out in white fur
        way = [chest(s * x, z, 0.105) for x, z in ((0.30, -0.02), (0.235, 0.16), (0.24, 0.36), (0.32, 0.56), (0.44, 0.74))]
        parts.append(roll(f"Lapel{s}", way, lambda u: 0.030 + 0.045 * np.sin(math.pi * np.clip(u, 0.02, 0.98)) ** 0.6, SNOW, us=9, sides=7, **{k: v for k, v in H.tufts(LINEN, 0.11, 0.030).items()}))
    parts.append(sash(p.lining, -0.56, 0.24, 0.056))
    parts.append(sash(H.dyed("#66764C", p.lining), -0.62, 0.15, 0.080, "SashLow"))
    knot = chest(-0.44, -0.46, 0.115)
    parts.append(roll("Knot", [(knot[0] - 0.09, knot[1] + 0.03, knot[2] + 0.03), knot, (knot[0] + 0.09, knot[1], knot[2] - 0.03)], lambda u: 0.055 + 0.045 * np.sin(math.pi * u), p.lining, us=5, sides=7, relief=folded(5, 0.02)))
    for i, (dx, long, w) in enumerate(((-0.05, 0.46, 0.15), (0.07, 0.36, 0.13))):
        x, y, z = knot
        parts.append(K.ribbon(f"SashEnd{i}", [(x + dx * 0.4, y + 0.02, z - 0.03), (x + dx, y - 0.045, z - 0.20), (x + dx * 1.6, y - 0.06, z - long)], lambda u, w=w: w * (0.55 + 0.55 * u), p.lining, across=(1, 0.18, 0.05), us=4, vs=3, bow=0.02, rims="blr", thick=0.03, back=True, flip=True,
                              relief=lambda c: 0.012 * np.abs(np.sin(c.v * math.pi * 3)), layers=lambda c, h: [(0.8 * smooth(0.012, 0.006, np.abs(c.es - 0.06)), LINEN)]))
    parts.append(Y.yoke(H.dyed("#6E6248", p.lining), 0.045))
    parts.append(soft_collar(p.lining, 0.100, 0.870, 0.66))
    parts.append(roll("ScarfKnot", [(-0.10, -0.62, 0.86), (0, -0.665, 0.82), (0.10, -0.63, 0.77)], lambda u: 0.060 + 0.045 * np.sin(math.pi * u), p.lining, us=5, sides=7, relief=folded(5, 0.02)))
    # a satchel strap across the breast, two pouches at the back of the hip
    parts += Q.pouch((0.62, -0.58, -0.76), p.trim, p.fit, 0.14, 14)
    return parts + [H.ear("LuckyFoot", (0.42, -0.62, -0.62), (0.43, -0.66, -0.96), 0.12, p)]


def hare_pauldron():
    """The jacket's sleeve, gathered at the shoulder, with a cuff of winter fur above the elbow."""
    p = HARE
    return [leather_sleeve(p.coat), Y.full("Puff", [(-0.10, 0.545, 0.545), (0.10, 0.585, 0.585), (0.36, 0.603, 0.600), (0.60, 0.603, 0.600), (0.72, 0.48, 0.48), (0.765, 0.004, 0.004)], p.coat, at=0.01, count=6, depth=0.014, vs=6, rims=""),
            H.pelt("SleeveFur", [(-0.22, 0.575, 0.575), (-0.13, 0.625, 0.625), (-0.03, 0.585, 0.585)], FULL, p, us=25, n=6, ragged=0.03, size=0.13, tone=SNOW, tip=LINEN)]


def hare_bracer():
    p = HARE
    lace = [roll(f"Lace{i}{s}", [(0.622, -s * 0.085, z), (0.648, 0, z + 0.055), (0.634, s * 0.085, z + 0.11)], 0.015, R.CORD, us=3, sides=4) for i, z in enumerate((-0.36, -0.25, -0.14)) for s in (-1, 1)]
    return [*Y.under(p.coat), Y.drum(A.ELBOW, p.coat), limb("Guard", [(-0.46, 0.560, 0.560), (-0.10, 0.590, 0.590), (0.10, 0.605, 0.610)], FULL, 14, us=BOX, vs=3, tone=p.trim, rims="bt", back=True, thick=0.045, high=lambda th: 0.16 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=R.sewn, layers=R.SEWN), *lace,
            H.pelt("CuffFur", [(-0.50, 0.580, 0.580), (-0.43, 0.620, 0.620), (-0.35, 0.580, 0.580)], FULL, p, us=25, n=7, ragged=0.02, size=0.12, tone=SNOW, tip=LINEN)]


def hare_cuisse():
    """Riding breeches: full over the thigh, close at the knee, a sewn patch of hide on the inside."""
    wool = H.dyed("#6E6248", HARE.lining)
    return [Y.hose(wool), Y.full("Breeches", [(-0.62, 0.520, 0.520), (-0.42, 0.550, 0.545), (-0.10, 0.625, 0.560), (0.22, 0.650, 0.560), (0.50, 0.570, 0.540), (0.62, 0.500, 0.500)], wool, at=0.105, vs=8, count=9, depth=0.022),
            *[disc(f"KneeButton{i}", (0.625 + 0.045 * i, -0.02, -0.52 + 0.115 * i), (1, 0, -0.45), 0.034, [(1, -0.02), (0.88, 0.020), (0, 0.024)], HARE.fit, 7) for i in range(3)]]


def hare_greave():
    p = HARE
    wool = H.dyed("#6E6248", p.lining)
    return [Y.hose(wool, True), Y.drum(A.KNEE, wool), *boot(p.trim, 0.20, 0.02, 4), H.pelt("BootFur", [(0.10, 0.630, 0.650), (0.22, 0.645, 0.665), (0.34, 0.585, 0.600)], FULL, p, us=25, n=6.0, ragged=0.05, size=0.15, tone=SNOW, tip=LINEN),
            limb("BootStrap", [(-0.13, 0.572, 0.590), (-0.04, 0.578, 0.598)], FULL, 14, us=BOX, vs=2, tone=p.coat, rims="bt", thick=0.022), disc("StrapBuckle", (0.600, 0, -0.085), (1, 0, 0), 0.062, [(1, 0), (0.95, 0.03), (0.62, 0.03), (0.5, 0.005), (0, 0.0)], p.fit, 4)]


# ===================================================================================== Deer: the stalker
SUEDE = H.dyed("#A0713F", DEER.coat)
FERN = DEER.lining


def deer_helm():
    """The hood of a fawn drawn on as a soft cap: it slumps to her left and its long tail hangs beside the face; two young tines are pushed through the fold."""
    p = DEER
    dapple = spotted(p, 0.27, 0.040)

    def slump(q):  # the soft crown leans over her left ear and a little back
        k = np.clip((q[..., 2] - 0.40) / 0.62, 0, 1)
        return q + np.stack([0.46 * k ** 1.3, 0.20 * k, -0.10 * k ** 2], -1)
    crown = limb("Crown", [(0.24, 0.785, 0.726), (0.40, 0.835, 0.775), (0.58, 0.810, 0.760), (0.76, 0.660, 0.640), (0.90, 0.400, 0.400), (0.955, 0.004, 0.004)], FULL, 2.2, us=23, vs=8, tone=p.fur, at=Y.SNUG, rims="", back=True, thick=0.04, low=Y.nape(0.16),
                 relief=lambda c: dapple["relief"](c) + 0.050 * (K.noise3(c.P, 1.8, 4) - 0.5), layers=dapple["layers"])
    crown.moves.append(slump)
    y0 = Y.SNUG[1]
    way = [(0.20, y0 + 0.14, 0.62), (0.46, y0 + 0.16, 0.76), (0.76, y0 + 0.17, 0.72), (0.96, y0 + 0.13, 0.46), (1.00, y0 + 0.06, 0.08), (0.96, y0 - 0.04, -0.34), (0.90, y0 - 0.13, -0.74), (0.86, y0 - 0.17, -0.98)]
    tail = roll("Tail", way, lambda u: np.interp(u, [0, 0.10, 0.25, 0.5, 0.78, 0.94, 1], [0.05, 0.22, 0.225, 0.155, 0.110, 0.085, 0.020]), p.fur, us=16, sides=10, relief=lambda c: 0.030 * noise(c.x * 1.5, c.y * 1.6, 1, 3) + dapple["relief"](c), layers=dapple["layers"])
    tie = [roll("TailCord", [(0.905, y0 - 0.12, -0.70), (0.893, y0 - 0.14, -0.78)], 0.108, p.trim, us=3, sides=9), *[H.tusk(f"TailTooth{i}", [(0.885 + dx, y0 - 0.15 + dy, -0.96), (0.875 + dx * 1.6, y0 - 0.16 + dy * 1.6, -1.08), (0.865 + dx * 1.4, y0 - 0.16 + dy, -1.20)], 0.030) for i, (dx, dy) in enumerate(((-0.05, 0), (0.05, 0.02), (0, -0.05)))]]

    def turned(c):
        return R.sewn_edge(c, "t")
    fold = limb("Fold", [(0.190, 0.795, 0.735), (0.285, 0.835, 0.772), (0.380, 0.862, 0.798)], FULL, 2.2, us=23, vs=3, tone=SUEDE, at=Y.SNUG, rims="bt", back=True, thick=0.045, low=Y.nape(0.13), high=lambda th: 0.10 * np.clip(1 - near(th, -55) / 60, 0, 1) - 0.13 * np.clip(1 - near(th, 180) / 80, 0, 1), relief=turned, layers=R.SEWN)
    parts = [crown, tail, *tie, fold]
    # two young tines pinned on her right, lying along the crown
    at = W.skin(-62, 0.36, 0.10)
    parts.append(K.shard("Leaf0", tuple(at), tuple(at + (-0.02, 0.24, 0.20)), 0.15, FERN, (-1, -0.4, 0.2), curl=0.03, thick=0.02, vs=(0, 0.4, 1), rims="", back=True))
    parts.append(K.shard("Leaf1", tuple(at), tuple(at + (0.05, -0.16, 0.22)), 0.13, FERN, (-1, -0.6, 0.2), curl=0.03, thick=0.02, vs=(0, 0.4, 1), rims="", back=True))
    parts.append(H.tusk("Beam", [tuple(at + q) for q in ((0.03, -0.02, -0.03), (-0.07, 0.08, 0.17), (-0.09, 0.26, 0.36), (-0.04, 0.42, 0.62))], 0.052))
    parts.append(H.tusk("Prong", [tuple(at + q) for q in ((-0.06, 0.06, 0.14), (-0.13, 0.00, 0.28), (-0.13, -0.02, 0.44))], 0.038))
    parts.append(disc("Pin", tuple(at + (-0.025, -0.02, 0.01)), (-1, -0.55, 0.1), 0.085, [(1, -0.03), (0.92, 0.026), (0.60, 0.020), (0.5, 0.034), (0, 0.040)], HORN, 9))
    return parts


def deer_torso():
    """A suede tunic laced at the breast; the spotted hide of a fawn lies over her left shoulder and is caught under the belt."""
    p = DEER
    parts = [Y.bodice(FERN), Y.neck(FERN, 0.82)]
    lines = tailored(-9)

    def suede(c):
        h = lines["relief"](c)
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.slit = (c.P[..., 1] < 0) * smooth(0.0, 0.02, 0.070 * smooth(0.02, 0.62, z) - x) * (z > 0.04)
        return h - 0.030 * c.slit
    parts.append(fitted("Tunic", SUEDE, 0.050, -0.62, 0.82, relief=suede, layers=lambda c, h: [(0.9 * c.slit, FERN), *lines["layers"](c, h)]))
    rows = [(0.62, 0.100), (0.47, 0.090), (0.32, 0.080), (0.17, 0.070), (0.05, 0.055)]
    for i, ((z0, x0), (z1, x1)) in enumerate(zip(rows, rows[1:])):
        for s in (-1, 1):
            a, b = chest(-s * x0, z0, 0.072), chest(s * x1, z1, 0.072)
            parts.append(roll(f"Lace{i}{s}", [a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 0.018 - 0.008 * s, (a[2] + b[2]) / 2), b], 0.017, R.CORD, us=3, sides=4))
    # the fawn's hide: from the left shoulder over the breast to the right hip, and down the back
    dapple = spotted(p, 0.30, 0.046)
    for name, way, flip in (("Hide", [(0.70, 0.02, 0.885), (0.62, -0.50, 0.80), (0.40, -0.700, 0.52), (0.08, -0.780, 0.22), (-0.28, -0.700, -0.04), (-0.58, -0.580, -0.26), (-0.72, -0.480, -0.42)], True),
                            ("HideBack", [(0.70, 0.02, 0.885), (0.60, 0.50, 0.80), (0.38, 0.655, 0.50), (0.04, 0.670, 0.18), (-0.34, 0.610, -0.08), (-0.62, 0.500, -0.30), (-0.74, 0.420, -0.42)], False)):
        parts.append(K.ribbon(name, way, lambda u: np.interp(u, [0, 0.2, 0.5, 0.8, 1], [0.50, 0.56, 0.50, 0.36, 0.26]) + 0.035 * np.sin(u * 23), p.fur, across=(-0.66, 0.0, 0.75), us=13, vs=4, thick=0.045, rims="bt", flip=flip, back=True, relief=dapple["relief"], layers=dapple["layers"]))
    parts.append(H.tusk("Toggle", [(-0.66, -0.60, -0.10), (-0.50, -0.665, -0.13), (-0.30, -0.735, -0.10)], 0.045))
    parts.append(roll("ToggleLoop", [(-0.42, -0.72, -0.02), (-0.47, -0.72, -0.12), (-0.52, -0.67, -0.20)], 0.024, p.trim, us=5, sides=5))
    # a braided belt, wound twice, its ends hanging
    braid = lambda c: 0.030 * np.abs(np.sin(c.x * 17 + 6 * np.abs(c.v - 0.5))) ** 0.7
    parts.append(Y.ring("Belt", -0.50, 0.13, 0.078, p.trim, lip=0.0, rims="bt", back=True, relief=braid))
    parts.append(Y.ring("BeltLow", -0.63, 0.10, 0.085, p.trim, low=lambda th: -0.10 * np.clip(1 - near(th, 20) / 60, 0, 1), high=lambda th: -0.10 * np.clip(1 - near(th, 20) / 60, 0, 1), lip=0.0, rims="bt", back=True, relief=braid))
    parts.append(Y.yoke(SUEDE))
    parts += [disc("Rosette", (0.02, -0.605, -0.440), (0, -1, 0), 0.120, [(1, -0.03), (0.92, 0.030), (0.62, 0.022), (0.5, 0.042), (0, 0.048)], HORN, 12, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 12)) * (c.v < 0.45))]
    parts += [K.ribbon(f"BeltEnd{i}", [(0.10 + 0.07 * i, -0.590, -0.60), (0.13 + 0.09 * i, -0.665, -0.80), (0.14 + 0.10 * i, -0.720, -1.06 - 0.12 * i)], 0.050, p.trim, across=(1, 0.1, 0), us=4, vs=2, rims="lr", thick=0.025, back=True, flip=True) for i in range(2)]
    parts += Q.pouch((-0.62, -0.60, -0.78), p.trim, p.fit, 0.15, -14)
    parts.append(soft_collar(FERN, 0.090, 0.880, 0.655))
    return parts


def deer_arm(left=False):
    """A suede sleeve with a fringe down the outside; the fawn's hide covers the left shoulder."""
    p = DEER
    parts = [leather_sleeve(SUEDE), shoulder("Cap", SUEDE, relief=lambda c: R.sewn_edge(c, "b"), layers=R.SEWN)]
    comb = lambda th: np.where(np.round((np.asarray(th) + 10) / 200 * 22).astype(int) % 2, -0.13, 0.03)
    parts.append(limb("Fringe", [(-0.16, 0.655, 0.650), (0.06, 0.640, 0.636), (0.26, 0.625, 0.622)], (-10, 190), 5, us=23, vs=3, tone=p.trim, rims="b", back=True, thick=0.03, low=comb, relief=lambda c: groove(np.abs(((c.u * 11) % 1) - 0.5) * c.width / 11, 0.020, 0.016) * smooth(0.02, 0.10, c.et)))
    if left:
        dapple = spotted(p, 0.28, 0.044, 0.07)
        uneven = lambda th: 0.24 * A.window(th, -90, 50, 24) - 0.10 * np.abs(np.sin(np.radians(np.asarray(th)) * 2.5 + 0.6))
        parts.append(limb("Hide", [(0.06, 0.740, 0.725), (0.36, 0.700, 0.690), (0.60, 0.650, 0.645), (0.76, 0.48, 0.48), (0.815, 0.004, 0.004)], FULL, 4.5, us=19, vs=6, tone=p.fur, rims="b", back=True, thick=0.05, low=uneven, **dapple))
    return parts


def deer_bracer():
    p = DEER
    straps = [limb(f"Strap{i}", [(z - 0.035, 0.600 + 0.022 * i, 0.600 + 0.022 * i), (z + 0.035, 0.606 + 0.022 * i, 0.606 + 0.022 * i)], FULL, 14, us=BOX, vs=2, tone=p.trim, rims="bt", thick=0.022) for i, z in enumerate((-0.32, -0.08))]
    pins = [H.tusk(f"Pin{i}", [(0.640 + 0.022 * i, -0.10, z), (0.662 + 0.022 * i, 0.0, z + 0.01), (0.640 + 0.022 * i, 0.12, z)], 0.032) for i, z in enumerate((-0.32, -0.08))]
    return [*Y.under(FERN), Y.drum(A.ELBOW, FERN), limb("Guard", [(-0.46, 0.560, 0.560), (-0.10, 0.594, 0.594), (0.12, 0.612, 0.618)], FULL, 14, us=BOX, vs=3, tone=SUEDE, rims="bt", back=True, thick=0.045, high=lambda th: 0.12 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=R.sewn, layers=R.SEWN), *straps, *pins]


def deer_cuisse():
    return [Y.hose(FERN, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 40)))]


def deer_greave():
    """Soft moccasin boots tied crosswise up the shin, a fringe at the knee."""
    p = DEER
    wind = []
    for i in range(4):
        z = -0.50 + 0.17 * i
        for s in (-1, 1):
            wind.append(limb(f"Tie{i}{s}", [(z - 0.022, 0.566, 0.578), (z + 0.022, 0.568, 0.580)], FULL, 14, us=BOX, vs=2, tone=p.trim, rims="", low=lambda th, s=s: 0.075 * s * np.cos(np.radians(th)), high=lambda th, s=s: 0.075 * s * np.cos(np.radians(th)), relief=lambda c: 0.022 * np.sin(math.pi * np.clip(c.v, 0, 1))))
    comb = lambda th: np.where(np.round((np.asarray(th) + 180) / 360 * 28).astype(int) % 2, -0.12, 0.02)
    return [Y.hose(FERN, True, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 40))), Y.drum(A.KNEE, FERN), *boot(SUEDE, 0.24), *wind,
            limb("Fringe", [(0.04, 0.625, 0.645), (0.18, 0.615, 0.635), (0.30, 0.585, 0.600)], FULL, 9, us=29, vs=3, tone=p.trim, rims="b", back=True, thick=0.03, low=comb, relief=lambda c: groove(np.abs(((c.u * 14) % 1) - 0.5) * c.width / 14, 0.020, 0.016) * smooth(0.02, 0.10, c.et))]


# ===================================================================================== Boar: the beater
OXBLOOD, BRISTLE = BOAR.coat, H.Pelt(BOAR.coat, BOAR.trim, BOAR.lining, H.hair("#2E2622"), H.hair("#8A7460"), BOAR.fit, ())
QUILTED = replace(BOAR.lining, base="#6A5844", light="#A8947A", dark="#2A2018")


def diamonds(w=0.24, deep=0.030):
    return lambda c: deep * np.clip(np.minimum(np.abs(np.sin((c.x + c.y) * math.pi / w)), np.abs(np.sin((c.x - c.y) * math.pi / w))), 0, 1) ** 0.6


def boar_helm():
    """The boar's own arms: two great tusks rise from her jaw and curve up beside the cheeks; a mane of black bristles stands from the crown down the neck."""
    p = BRISTLE
    y0 = Y.SNUG[1]
    cap_ = limb("Hide", [(0.24, 0.782, 0.724), (0.42, 0.780, 0.724), (0.58, 0.705, 0.665), (0.71, 0.510, 0.490), (0.780, 0.004, 0.004)], FULL, 2.2, us=19, vs=6, tone=p.fur, at=Y.SNUG, rims="b", back=True, thick=0.04, low=Y.nape(0.60), **down(p.tip, 0.55))
    band = limb("Brow", [(0.205, 0.800, 0.738), (0.285, 0.812, 0.750), (0.365, 0.806, 0.746)], FULL, 2.2, us=21, vs=3, tone=OXBLOOD, at=Y.SNUG, rims="bt", back=True, thick=0.04, low=Y.nape(0.13), high=Y.nape(0.13), relief=lambda c: groove(np.abs(np.abs(c.y - c.height / 2) - 0.050), 0.010, 0.008))
    parts = [cap_, band] + [disc(f"BrowStud{i}", tuple(W.skin(t, 0.285, 0.075)), tuple((W.skin(t, 0, 1) - (0, y0, 0)) * (1, 1, 0)), 0.036, [(1, -0.01), (0.85, 0.020), (0, 0.032)], p.fit, 7) for i, t in enumerate((-54, -36, -18, 0, 18, 36, 54))]
    # the mane: rows of stiff bristles over the middle of the head
    t = np.linspace(0, 1, 11)
    for i, k in enumerate(t):
        a = math.radians(-28 + 168 * k)  # 0 = the top of the head, 90 = behind
        r = 0.72 if a < 1.57 else 0.70
        root = np.array((0, y0 + r * math.sin(a), 0.10 + 0.66 * math.cos(a)))
        if a > 1.57:
            root = np.array((0, y0 + 0.72, 0.10 - 0.70 * (a - 1.57)))
        out = np.array((0, math.sin(min(a, 1.75)), math.cos(min(a, 1.75))))
        back = np.array((0, math.cos(min(a, 1.75)), -math.sin(min(a, 1.75))))
        long = 0.38 + 0.12 * math.sin(math.pi * k) + 0.03 * (i % 2)
        for s, lean in ((-1, 0.20), (0, 0.0), (1, 0.20)):
            tip = root + out * (long if s == 0 else long * 0.80) + back * (0.24 + 0.05 * (i % 3)) + np.array((s * lean, 0, 0))
            foot = root + (s * 0.075, 0, -0.03) - out * 0.02
            parts.append(roll(f"Bristle{i}{s}", [tuple(foot), tuple(foot * 0.45 + tip * 0.55 + out * 0.03), tuple(tip)], lambda u: 0.085 * (1 - u) ** 0.8 + 0.001, p.fur, us=4, sides=5, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 7)) * smooth(1.0, 0.5, c.v), layers=lambda c, h: [(smooth(0.45, 0.95, c.v) * 0.85, p.tip)]))
    for s in (-1, 1):
        # the cheek of thick hide that holds the tusk
        a, b = sorted((s * 60, s * 112))
        parts.append(limb(f"Cheek{s}", [(-0.50, 0.800, 0.760), (-0.18, 0.822, 0.762), (0.26, 0.800, 0.738)], (a, b), 2.2, us=6, vs=4, tone=OXBLOOD, at=Y.SNUG, rims="blr", back=True, thick=0.045, sides=lambda v: 9 * (1 - v) ** 2, relief=R.sewn, layers=R.SEWN))
        way = [(s * 0.86, y0 + 0.02, -0.36), (s * 0.98, y0 - 0.20, -0.42), (s * 1.06, y0 - 0.42, -0.28), (s * 1.08, y0 - 0.55, 0.02), (s * 1.02, y0 - 0.57, 0.34), (s * 0.92, y0 - 0.50, 0.60)]
        parts.append(roll(f"Tusk{s}", way, lambda u: 0.128 * (1.02 - u) ** 0.55, HORN, us=13, sides=9, relief=lambda c: 0.010 * np.abs(np.sin(c.u * math.pi * 6 + 0.6 * np.sin(c.y * 6))), layers=lambda c, h: [(0.55 * smooth(0.30, 0.05, c.v), H.dyed("#6A5238", HORN)), (0.5 * smooth(0.010, 0.004, np.abs(noise(c.x * 2, c.y * 0.6, 2.0, 8) - 0.5) * 0.2), H.dyed("#6A5238", HORN))]))
        parts.append(roll(f"TuskRing{s}", [way[0], tuple(np.array(way[0]) * 0.45 + np.array(way[1]) * 0.55)], 0.150, p.fit, us=3, sides=11, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 11))))
        # a boar's small pointed ear, laid back
        root = W.skin(s * 100, 0.46, 0.03)
        parts.append(K.shard(f"Ear{s}", tuple(root), tuple(root + (s * 0.26, 0.40, 0.20)), 0.30, p.fur, (s * 0.8, -1, 0.3), thick=-0.05, belly=0.42, us=5, vs=(0, 0.25, 0.5, 0.78, 1), rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 60)), layers=lambda c, h: [(0.8 * smooth(0.030, 0.055, c.e), H.hair("#5A3A34"))]))
    return parts


def boar_torso():
    """A short jacket buttoned in two rows, a collar as thick as a horse's, and the hunt's tusks on the belt."""
    p = BOAR
    parts = [Y.bodice(QUILTED), Y.neck(QUILTED, 0.80)]
    lines = tailored(0.30)
    parts.append(fitted("Jacket", OXBLOOD, 0.055, -0.60, 0.82, relief=lines["relief"], layers=lines["layers"]))
    # a front of thick quilted hide between the buttons
    quilt = diamonds(0.20, 0.034)
    parts.append(fitted("Plastron", BOAR.trim, 0.088, -0.36, 0.58, span=(-34, 34), us=9, rims="btlr", sides=lambda v: 14 * (1 - v) ** 1.2 + 4 * smooth(0.8, 1, v), relief=lambda c: quilt(c) * smooth(0.05, 0.09, c.e) + 0.020 * smooth(0.050, 0.035, c.e)))
    parts += buttons([(s * x, z) for x, z in ((0.350, 0.44), (0.335, 0.24), (0.290, 0.04), (0.235, -0.16)) for s in (-1, 1)], p.fit, 0.118, 0.048)
    # the padded collar: three fat rolls, open before the throat
    for i, (r, z, w, d0, d1) in enumerate(((0.150, 0.795, 0.80, 0.60, 0.52), (0.135, 0.955, 0.76, 0.58, 0.60))):
        way = [(w * math.sin(t), (-d0 if math.cos(t) > 0 else -d1) * math.cos(t) - 0.02, z - 0.10 * max(0, math.cos(t)) ** 2) for t in np.radians(np.linspace(15 + 12 * i, 345 - 12 * i, 19))]
        shut = lambda u, r=r: r * np.sin(np.pi * np.clip(0.5 - np.abs(u - 0.5), 0, 0.06) / 0.12) ** 0.5
        parts.append(roll(f"Padding{i}", way, shut, QUILTED, us=19, sides=9, relief=lambda c: 0.030 * np.abs(np.sin(c.y * math.pi / 0.27)) ** 0.4 + 0.012 * noise(c.x, c.y, 2.0, 4) - 0.02, layers=lambda c, h: [(0.6 * smooth(0.16, 0.06, np.abs(np.sin(c.y * math.pi / 0.27))), BOAR.trim)]))
    parts.append(Y.yoke(QUILTED))
    parts.append(Y.ring("Belt", -0.635, 0.26, 0.082, BOAR.trim, lip=0.0, rims="bt", back=True, thick=0.055, relief=lambda c: groove(np.abs(np.abs(c.y - c.height / 2) - 0.095), 0.012, 0.010) + 0.02 * (noise(c.x, c.y, 1.6, 3) - 0.5)))
    # boar tusks set on the belt in pairs, closing like brackets
    for i, x in enumerate((-0.66, -0.42, -0.19, 0.19, 0.42, 0.66)):
        s = 1 if x > 0 else -1
        y = -(Y.girth(-0.51, 2, 0.115) * (1 - abs(x / Y.girth(-0.51, 1, 0.115)) ** 6) ** (1 / 6)) - 0.030
        parts.append(H.tusk(f"BeltTusk{i}", [(x - s * 0.035, y, -0.665), (x + s * 0.045, y - 0.025, -0.54), (x + s * 0.035, y - 0.020, -0.40), (x - s * 0.045, y - 0.005, -0.27)], 0.052))
        parts.append(disc(f"BeltCap{i}", (x - s * 0.030, y - 0.040, -0.655), (0.3 * x, -1, 0), 0.056, [(1, -0.04), (0.9, 0.022), (0, 0.036)], p.fit, 7))
    parts += [disc("Buckle", (0, -0.625, -0.505), (0, -1, 0), 0.130, [(1, -0.04), (0.94, 0.036), (0.68, 0.040), (0.58, 0.008), (0, 0.030)], p.fit, 6)]
    return parts


def boar_arm(left=False):
    """A sleeve quilted to the elbow; the left shoulder carries three lames of thick hide under a brush of bristles."""
    p = BRISTLE
    quilt = diamonds(0.21, 0.030)
    parts = [Y.sleeve(QUILTED, relief=lambda c: quilt(c) * 0.7), limb("CoatSleeve", [(-0.30, 0.600, 0.596), (0.0, 0.612, 0.608), (0.30, 0.612, 0.610)], FULL, 6, us=BOX, vs=3, tone=OXBLOOD, rims="b", back=True, thick=0.045, low=lambda th: 0.0 * th, relief=lambda c: R.sewn_edge(c, "b"), layers=R.SEWN)]
    parts.append(shoulder("Cap", p.fur if left else OXBLOOD, relief=lambda c: R.sewn_edge(c, "b"), layers=R.SEWN))
    if not left:
        return parts + [disc("Stud", (0.660, 0, 0.42), (1, 0, 0.12), 0.095, [(1, -0.02), (0.9, 0.03), (0.6, 0.02), (0, 0.055)], p.fit, 6)]
    for i, (z, r) in enumerate(((-0.10, 0.690), (0.10, 0.695), (0.30, 0.690))):
        parts.append(limb(f"Lame{i}", [(z, r + 0.018, r), (z + 0.14, r, r - 0.014), (z + 0.30, r - 0.055, r - 0.060)], (-20, 200), 5, us=13, vs=3, tone=BOAR.trim, rims="blr", back=True, thick=0.05, low=lambda th: -0.07 * np.clip(1 - near(th, 90) / 60, 0, 1), relief=lambda c: groove(c.eb - 0.045, 0.012, 0.009) + 0.026 * (((c.x % 0.26 - 0.13) ** 2 + (c.y - 0.09) ** 2) < 0.0008)))
    parts.append(H.pelt("Bristles", [(0.44, 0.680, 0.675), (0.62, 0.660, 0.655), (0.77, 0.47, 0.47), (0.825, 0.004, 0.004)], FULL, p, us=25, n=4.5, ragged=0.09, size=0.17, low=lambda th: 0.10 * A.window(th, -90, 50, 24)))
    return parts


def boar_bracer():
    p = BOAR
    quilt = diamonds(0.21, 0.030)
    fold = limb("TurnedCuff", [(-0.44, 0.585, 0.585), (-0.24, 0.610, 0.610), (-0.10, 0.650, 0.650)], FULL, 14, us=BOX, vs=3, tone=OXBLOOD, rims="bt", back=True, thick=0.05, high=lambda th: 0.10 * A.window(th, 90, 30, 30), relief=lambda c: R.sewn_edge(c, "t"), layers=R.SEWN)
    return [*Y.under(QUILTED, relief=lambda c: quilt(c) * 0.5), Y.drum(A.ELBOW, QUILTED), limb("Sleeve", [(-0.30, 0.560, 0.560), (0.0, 0.580, 0.580), (0.22, 0.585, 0.590)], FULL, 12, us=BOX, vs=3, tone=QUILTED, rims="t", back=True, thick=0.035, relief=quilt), fold] + \
        [disc(f"CuffStud{i}", (0.632 + 0.010 * i, 0, -0.37 + 0.12 * i), (1, 0, 0), 0.045, [(1, -0.01), (0.9, 0.025), (0, 0.038)], p.fit, 8) for i in range(3)]


def boar_cuisse():
    """Quilted breeches with a strip of oxblood hide down the outer seam."""
    quilt = diamonds(0.24, 0.026)
    return [Y.hose(QUILTED, relief=quilt), limb("Stripe", [(-0.58, 0.548, 0.548), (0.0, 0.546, 0.546), (0.56, 0.536, 0.536)], (72, 108), 12, us=4, vs=3, tone=OXBLOOD, rims="lr", thick=0.03, relief=R.sewn, layers=R.SEWN),
            *[disc(f"SeamStud{i}", (0.560, 0, z), (1, 0, 0), 0.036, [(1, -0.01), (0.9, 0.02), (0, 0.030)], BOAR.fit, 7) for i, z in enumerate((-0.40, -0.18, 0.04))]]


def boar_greave():
    p = BRISTLE
    straps = [limb(f"BootStrap{i}", [(z - 0.045, 0.566 + 0.010 * i, 0.580 + 0.012 * i), (z + 0.045, 0.572 + 0.010 * i, 0.586 + 0.012 * i)], FULL, 14, us=BOX, vs=2, tone=BOAR.trim, rims="bt", thick=0.024) for i, z in enumerate((-0.44, -0.24, -0.04))]
    studs = [disc(f"BootBuckle{i}", (0.592 + 0.010 * i, 0, z), (1, 0, 0), 0.058, [(1, 0), (0.95, 0.03), (0.62, 0.03), (0.5, 0.005), (0, 0.0)], p.fit, 4) for i, z in enumerate((-0.44, -0.24, -0.04))]
    return [Y.hose(QUILTED, True), Y.drum(A.KNEE, QUILTED), *boot(OXBLOOD, 0.24), *straps, *studs, S.poleyn("Knee", [(0.18, 0.572, 0.610), (0.44, 0.575, 0.625), (0.68, 0.530, 0.560)], "shield", BOAR.trim, half=34, keel=0.05, edge=lambda c: R.sewn(c), layers=R.SEWN)]


# ===================================================================================== Bear: the great mantle
PINE = replace(BEAR.lining, base="#2F5048", light="#7E9C90", dark="#122420")
CLAW = H.dyed("#4A4038", HORN)


def felt(c):
    return 0.018 * (noise(c.x, c.y, 1.4, 4) - 0.5) + 0.004 * np.sin(c.x * 60) * np.sin(c.y * 60)


def bear_helm():
    """The bear's own scalp as a deep hood: round ears, thick fur round the whole face, its claws on a cord over the brow."""
    p = BEAR
    y0 = Y.SNUG[1]
    wander = lambda th, z: 0.028 * np.sin(np.radians(np.asarray(th)) * 11) * smooth(0.30, 0.0, z)
    lie = lambda th, z: wander(th, z) - 0.115 * smooth(75, 30, near(th, 0)) * smooth(0.95, 0.45, z) + 0.17 * smooth(0.40, -0.90, z)  # close to the forehead, wide over the shoulders
    long_ = lambda th: -1.02 * smooth(44, 60, near(th, 0))
    # one hide from the brow over the head to the shoulders, so nothing steps
    hood = H.pelt("Hood", [(0.27, 0.935, 0.840), (0.36, 0.930, 0.840), (0.48, 0.915, 0.845), (0.62, 0.855, 0.815), (0.76, 0.720, 0.715), (0.88, 0.530, 0.545), (0.96, 0.280, 0.290), (0.985, 0.004, 0.004)], FULL, p, us=35, n=2.3, ragged=0.10, size=0.27, at=Y.SNUG, bulge=lie, low=long_)
    hood.vs = np.array([0, 0.18, 0.34, 0.48, 0.60, 0.70, 0.80, 0.90, 1.0])
    lining = limb("HoodLining", [(-0.70, 0.900, 0.860), (-0.30, 0.860, 0.820), (0.24, 0.800, 0.735)], (54, 306), 2.3, us=15, vs=3, tone=H.hair("#7A5A3E"), at=Y.SNUG, rims="", back=True, thick=0.03, relief=lambda c: 0.02 * noise(c.x * 14, c.y * 3, 1, 3))
    parts = [hood, lining]
    for s in (-1, 1):  # a thick lock of fur framing the face
        way = [tuple(W.skin(s * t, z, off)) for t, z, off in ((46, 0.24, 0.020), (54, 0.12, 0.070), (60, -0.12, 0.130), (62, -0.44, 0.145), (60, -0.74, 0.150), (57, -0.96, 0.130))]
        parts.append(roll(f"Edge{s}", way, lambda u: np.interp(u, [0, 0.12, 0.30, 0.55, 0.85, 1], [0.010, 0.045, 0.100, 0.130, 0.110, 0.012]), p.fur, us=11, sides=8, **H.coat_of(p, p.tip, 0.20)))
        at = np.array((s * 0.68, y0 - 0.02, 0.92))
        ragged = lambda q, s=s: 0.92 + 0.12 * (np.sin(np.round(np.asarray(q) / 20) * 5.17 + s) * 43758.5453 % 1)
        coat = down(H.hair("#8E6A48"), 0.7)
        parts.append(disc(f"Ear{s}", tuple(at), (s * 0.35, -1, 0.10), 0.285, [(1, -0.12), (1.0, 0.0), (0.80, 0.055), (0.56, 0.030), (0, 0.0)], p.fur, 18, edge=ragged, relief=lambda c, coat=coat: 2.2 * coat["relief"](c), layers=lambda c, h, coat=coat: [(0.8 * smooth(0.35, 0.60, c.v), H.hair("#7A5A40")), *coat["layers"](c, h)]))
        parts.append(disc(f"EarBack{s}", tuple(at + (0, 0.05, 0)), (-s * 0.35, 1, 0.0), 0.292, [(1, 0.0), (0.88, 0.12), (0, 0.18)], p.fur, 18, edge=ragged, relief=lambda c, coat=coat: 2.2 * coat["relief"](c), layers=down(p.tip)["layers"]))
    # five claws on a cord across the brow, lying flat
    parts.append(roll("ClawCord", [tuple(W.skin(t, 0.315 - 0.00010 * t * t, 0.045)) for t in np.linspace(-46, 46, 11)], 0.026, BEAR.trim, us=11, sides=5))
    for i, t in enumerate((-34, -17, 0, 17, 34)):
        z = 0.315 - 0.00010 * t * t
        long = 0.21 if i == 2 else 0.18 if i in (1, 3) else 0.15
        parts.append(H.tusk(f"Claw{i}", [tuple(W.skin(t, z + 0.045, 0.040)), tuple(W.skin(t, z - 0.06, 0.042)), tuple(W.skin(t * 1.02, z - long, 0.018))], 0.046, CLAW))
    return parts


def bear_torso():
    """A slim coat of dark green felt, closed at one side with claws for toggles, under the shoulders of a whole bear."""
    p = BEAR
    parts = [Y.bodice(PINE), Y.neck(PINE, 0.84)]

    def coat(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        a = np.abs(x)
        line = 0.10 + 0.34 * smooth(-0.55, 0.65, z)
        lap = front * smooth(line - 0.006, line + 0.006, -x)
        c.braid = front * np.maximum(smooth(0.020, 0.012, np.abs(-x - line - 0.055)), 0) + smooth(0.016, 0.010, np.abs(c.eb - 0.05))
        dart = np.where(front, 9.0, np.abs(a - 0.42 - 0.12 * smooth(-0.45, 0.35, z)))
        return felt(c) + 0.030 * (1 - lap) * front + 0.014 * c.braid + groove(dart, 0.016, 0.010)
    parts.append(fitted("Coat", PINE, 0.050, -0.62, 0.84, relief=coat, layers=lambda c, h: [(0.9 * np.clip(c.braid, 0, 1), BEAR.trim)]))
    for i, z in enumerate((0.10, -0.08, -0.26)):
        x = -(0.10 + 0.34 * float(smooth(-0.55, 0.65, z))) - 0.02
        a, m, b = chest(x + 0.13, z + 0.01, 0.105), chest(x, z, 0.125), chest(x - 0.13, z - 0.02, 0.095)
        parts.append(H.tusk(f"Toggle{i}", [a, m, b], 0.040, CLAW))
        parts.append(roll(f"Loop{i}", [chest(x - 0.02, z + 0.055, 0.10), chest(x - 0.02, z, 0.165), chest(x - 0.02, z - 0.055, 0.10)], 0.015, BEAR.trim, us=5, sides=4))
    # the mantle, wide over the shoulders, open in front
    parted = lambda v: 9 * (1 - v) ** 1.2
    parts.append(H.pelt("Mantle", [(0.02, 1.065, 0.800), (0.30, 1.065, 0.800), (0.58, 1.040, 0.775), (0.80, 0.930, 0.720), (0.92, 0.780, 0.690)], (30, 330), p, us=33, n=4.4, ragged=0.15, size=0.30, sides=parted))
    parts[-1].rims = "blr"
    parts.append(H.pelt("MantleHigh", [(0.50, 1.020, 0.880), (0.72, 0.970, 0.840), (0.90, 0.830, 0.760), (1.02, 0.760, 0.740)], (38, 322), p, us=29, n=3.6, ragged=0.13, size=0.27, sides=parted, high=lambda th: -0.20 * smooth(95, 45, near(th, 0))))
    parts[-1].rims = "blr"
    # the great paws tied across the breast
    for s in (-1, 1):
        way = [(s * 0.62, -0.72, 0.70), (s * 0.42, -0.80, 0.52), (s * 0.22, -0.835, 0.36), (s * 0.10, -0.845, 0.25)] if s > 0 else [(s * 0.62, -0.72, 0.70), (s * 0.40, -0.79, 0.50), (s * 0.18, -0.815, 0.33), (s * 0.06, -0.80, 0.15)]
        parts.append(roll(f"Paw{s}", way, lambda u: np.interp(u, [0, 0.08, 0.5, 0.85, 0.97, 1], [0.01, 0.140, 0.110, 0.130, 0.095, 0.01]), p.fur, us=9, sides=9, **H.coat_of(p, p.tip, 0.17)))
        end = np.array(way[-1])
        for i, d in enumerate((-0.075, -0.025, 0.025, 0.075)):
            parts.append(H.tusk(f"PawClaw{s}{i}", [tuple(end + (d, -0.070, 0.03)), tuple(end + (d * 1.25, -0.115, -0.07)), tuple(end + (d * 1.25, -0.070, -0.18))], 0.028, CLAW))
    parts.append(Y.yoke(PINE, relief=felt))
    parts.append(Y.ring("Belt", -0.585, 0.20, 0.080, BEAR.trim, lip=0.0, rims="bt", back=True, thick=0.05, relief=lambda c: groove(np.abs(np.abs(c.y - c.height / 2) - 0.070), 0.012, 0.010) + 0.022 * np.clip(np.cos((c.x / 0.15) * 2 * math.pi), 0, 1) ** 2 * smooth(0.055, 0.03, np.abs(c.y - c.height / 2))))
    return parts + [disc("Buckle", (0, -0.590, -0.485), (0, -1, 0), 0.155, [(1, -0.04), (0.95, 0.038), (0.72, 0.042), (0.62, 0.008), (0, 0.012)], BEAR.fit, 12), H.tusk("BuckleClaw", [(-0.02, -0.625, -0.33), (0.02, -0.655, -0.48), (-0.03, -0.615, -0.64)], 0.045, CLAW)]


def bear_pauldron():
    """The mantle's fur runs on over the shoulder and down the arm."""
    p = BEAR
    return [Y.sleeve(PINE, relief=felt), H.pelt("FurLow", [(-0.14, 0.715, 0.700), (0.14, 0.730, 0.715), (0.40, 0.690, 0.680)], FULL, p, us=27, n=4.2, ragged=0.13, size=0.25, low=lambda th: 0.34 * A.window(th, -90, 50, 24)),
            H.pelt("Fur", [(0.24, 0.760, 0.745), (0.48, 0.730, 0.720), (0.68, 0.620, 0.615), (0.82, 0.42, 0.42), (0.870, 0.004, 0.004)], FULL, p, us=27, n=4.2, ragged=0.12, size=0.25, low=lambda th: 0.16 * A.window(th, -90, 50, 24))]


def bear_bracer():
    p = BEAR
    return [*Y.under(PINE, relief=felt), Y.drum(A.ELBOW, PINE), limb("Cuff", [(-0.46, 0.560, 0.560), (-0.14, 0.590, 0.590), (0.10, 0.606, 0.612)], FULL, 14, us=BOX, vs=3, tone=BEAR.trim, rims="bt", back=True, thick=0.045, high=lambda th: 0.20 * np.clip(1 - near(th, 90) / 52, 0, 1), relief=R.sewn, layers=R.SEWN),
            H.pelt("CuffFur", [(-0.49, 0.590, 0.590), (-0.38, 0.650, 0.650), (-0.24, 0.595, 0.595)], FULL, p, us=25, n=6, ragged=0.05, size=0.17), *[H.tusk(f"Claw{i}", [(0.625, y, 0.02), (0.655, y * 1.05, -0.09), (0.625, y, -0.21)], 0.036, CLAW) for i, y in enumerate((-0.15, 0.0, 0.15))]]


def bear_cuisse():
    return [Y.hose(BEAR.trim, relief=lambda c: 0.016 * (noise(c.x, c.y, 1.6, 4) - 0.5) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def bear_greave():
    p = BEAR
    return [Y.hose(BEAR.trim, True), Y.drum(A.KNEE, BEAR.trim), *boot(BEAR.coat, 0.22, 0.0, 4), H.pelt("BootFur", [(-0.02, 0.625, 0.645), (0.16, 0.655, 0.675), (0.34, 0.590, 0.605)], FULL, p, us=25, n=6.0, ragged=0.08, size=0.20)]


# ===================================================================================== Moonmarked: the crescent
NIGHT, FROST, TIN = MOON.lining, MOON.tip, replace(MOON.fit, base="#B4B8C2", light="#F2F6FF", dark="#4A4E5A")
DUSK, SLATE = H.dyed("#5E7086", MOON.coat), H.dyed("#3E4C60", MOON.coat)


def moon_disc(name, at, out, r, share, tone=None):
    """One phase of the moon in tin on blue; share = -1..1, how much of it is lit and from which side."""
    def lit(c):
        x, y = H._disc_xy(c, r * 0.80)
        edge = np.sqrt(np.clip((r * 0.80) ** 2 - y * y, 0, None))
        side = np.sign(share) or 1
        return smooth(-0.004, 0.004, side * x - edge * (1 - 2 * abs(share))) * (abs(share) > 0.02)
    return disc(name, at, out, r, [(1, -0.025), (0.93, 0.024), (0.80, 0.024), (0.76, 0.012), (0, 0.016)], NIGHT, 12, relief=lambda c: 0.010 * lit(c) * (c.v > 0.4), layers=lambda c, h: [(lit(c) * (c.v > 0.40), TIN), (smooth(0.45, 0.35, c.v), TIN)])


def starry(c, size=0.26, seed=2):
    """Small four-pointed stars pressed into leather, no two rows alike, 0..1."""
    gx, gy = np.floor(c.x / size), np.floor(c.y / size)
    dice = lambda k: np.sin(gx * 12.9898 + gy * 78.233 + k + seed) * 43758.5453 % 1
    px, py = np.abs((c.x / size) % 1 - 0.3 - 0.4 * dice(1)) * size, np.abs((c.y / size) % 1 - 0.3 - 0.4 * dice(2)) * size
    r = 0.030 + 0.032 * dice(3)
    return np.clip((1.0 - (px / r) ** 0.6 - (py / r) ** 0.6) / 0.15, 0, 1) * (dice(4) > 0.35)


def moon_helm():
    """A hat cut from the moon: the brim is one crescent, a hand wide over her left shoulder and gone over the right brow; the month hangs from its edge in tin."""
    y0 = Y.SNUG[1]
    crown = limb("Crown", [(0.40, 0.800, 0.742), (0.54, 0.795, 0.738), (0.67, 0.755, 0.705), (0.745, 0.640, 0.605), (0.775, 0.320, 0.310), (0.780, 0.004, 0.004)], FULL, 2.2, us=21, vs=7, tone=DUSK, at=Y.SNUG, rims="", thick=0.04, relief=lambda c: 0.024 * (K.noise3(c.P, 1.5, 4) - 0.5), layers=lambda c, h: [(starry(c) * smooth(0.80, 0.60, c.v), TIN)])
    way = math.radians(112)  # the heading of its widest place: her left, a little behind
    mid, big = 0.66, 1.36

    def reach(th):  # from the head to the rim of a circle whose middle lies beside the head
        a = np.radians(th) - way
        ray = mid * np.cos(a) + np.sqrt(np.clip(big ** 2 - (mid * np.sin(a)) ** 2, 0, None))
        return np.maximum(ray - np.linalg.norm((W.skin(th, 0.27, 0.0) - (0, y0, 0.27)), axis=-1), 0.030)

    def brim(u, v):
        th = u * 360 - 180
        root = W.skin(th, 0.270, 0.020) + (0, 0, 0.165)
        out = (root - (0, y0, 0)) * (1, 1, 0)
        out /= np.linalg.norm(out, axis=-1, keepdims=True)
        long = reach(th)
        return root + out * (long * v)[..., None] + np.stack([0 * v, 0 * v, long * (0.10 * np.sin(v * math.pi) - 0.30 * v * v)], -1)

    def silver(c):
        c.rim = smooth(0.085, 0.075, c.et)
        c.ring = smooth(0.010, 0.005, np.abs(c.et - 0.130)) * smooth(0.12, 0.2, c.eb)
        return 0.018 * c.rim + 0.008 * c.ring + 0.016 * (noise(c.x, c.y, 1.4, 6) - 0.5)
    rim = K.surface("Brim", brim, 37, [0, 0.35, 0.7, 1], DUSK, closed=True, rims="t", back=True, thick=0.045, relief=silver, layers=lambda c, h: [(c.rim, TIN), (0.8 * c.ring, TIN), (starry(c, 0.24, 5) * smooth(0.17, 0.20, c.et) * smooth(0.04, 0.08, c.eb), TIN)])
    band = limb("Band", [(0.185, 0.785, 0.724), (0.300, 0.802, 0.742), (0.450, 0.790, 0.732)], FULL, 2.2, us=21, vs=3, tone=NIGHT, at=Y.SNUG, low=Y.nape(0.12), rims="b", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.v * math.pi * 3)))
    parts = [crown, rim, band]
    # the lying moon over her right temple, where the brim is gone
    at = W.skin(-34, 0.330, 0.080)
    out = (at - (0, y0, 0)) * (1, 1, 0) + np.array((0, 0, 0.10))
    parts.append(Q.crescent("Moon", TIN, 0.215, 110, 0.075, tuple(at), tuple(out)))
    # the month: seven moons on short chains along the wide edge
    for i, th in enumerate((44, 68, 92, 116, 140, 164, 188)):
        q = brim(np.array(((th + 180) % 360) / 360), np.array(0.965))
        o = (q - np.array((0, y0, 0))) * (1, 1, 0)
        o /= np.linalg.norm(o)
        drop = 0.15 + 0.13 * math.sin(math.pi * i / 6)
        r = 0.070 + 0.034 * math.sin(math.pi * i / 6)
        parts.append(roll(f"Thread{i}", [tuple(q + (0, 0, -0.01)), tuple(q + (0, 0, -drop / 2)), tuple(q + (0, 0, -drop))], 0.011, TIN, us=3, sides=4, thick=0))
        share = (0.18, 0.5, 0.82, 1.0, -0.82, -0.5, -0.18)[i]
        for k in (1, -1):
            parts.append(moon_disc(f"Month{i}{k}", tuple(q + (0, 0, -drop - r) + o * 0.014 * k), tuple(o * k), r, share * k))
    return parts


def moon_torso():
    """A short bodice of blue leather under a wide crescent collar, belted high; the coat falls from the belt."""
    p = MOON
    parts = [Y.bodice(NIGHT), Y.neck(NIGHT, 0.84)]
    lines = tailored(-9)

    def moonlit(c):
        h = lines["relief"](c)
        z, x = c.P[..., 2], c.P[..., 0]
        c.tin = (c.P[..., 1] < 0) * smooth(0.012, 0.007, np.abs(np.hypot(x, (z - 0.92) * 1.05) - 1.04)) * (z < 0.2)
        return h + 0.010 * c.tin
    parts.append(fitted("Coat", DUSK, 0.050, -0.62, 0.84, relief=moonlit, layers=lambda c, h: [*lines["layers"](c, h), (0.9 * c.tin, TIN)]))
    # the belt sits high, three narrow straps laid over each other
    for i, (foot, tall, out, tone) in enumerate(((-0.42, 0.30, 0.066, SLATE), (-0.36, 0.09, 0.094, NIGHT), (-0.22, 0.09, 0.094, NIGHT))):
        parts.append(Y.ring(f"HighBelt{i}", foot, tall, out, tone, lip=0.0, rims="bt", back=True, relief=(lambda c: groove(np.abs(c.e - 0.03), 0.010, 0.008)) if i else (lambda c: folded(7, 0.018)(c))))
    for i, z in enumerate((-0.315, -0.175)):
        parts.append(Q.crescent(f"BeltMoon{i}", TIN, 0.090, 110, 0.036, (0, chest(0, z, 0.135)[1], z), (0, -1, 0)))
    # the collar: a crescent lying on the shoulders, its points meeting low on the back... and a second, smaller one above it
    horn = lambda th: np.clip(near(th, 0) / 180, 0, 1)
    for i, (rows, tone, deep) in enumerate((([(0.34, 1.055, 0.735), (0.56, 1.030, 0.700), (0.76, 0.930, 0.640), (0.90, 0.735, 0.590)], SLATE, 0.30), ([(0.56, 1.000, 0.735), (0.74, 0.930, 0.690), (0.90, 0.745, 0.635)], DUSK, 0.20))):
        def lit(c):
            c.tin = np.maximum(smooth(0.040, 0.032, np.minimum(c.eb, c.es)), 0.8 * smooth(0.010, 0.005, np.abs(np.minimum(c.eb, c.es) - 0.075)))
            return 0.014 * c.tin + 0.022 * (noise(c.x, c.y, 1.4, 6) - 0.5)
        parts.append(limb(f"Crescent{i}", rows, (12, 348), 4.6, us=23, vs=5, tone=tone, rims="blr", back=True, thick=0.045, sides=lambda v, i=i: (46 - 10 * i) * (1 - v) ** 1.7, low=lambda th, deep=deep: -deep * np.clip(1 - near(th, 180) / 95, 0, 1) ** 1.3, bulge=lambda th, z: 0.9 * swell(th, z), relief=lit, layers=lambda c, h: [(c.tin, TIN)]))
    parts += [moon_disc(f"Phase{i}", (x, chest(x, 0.60 - 0.34 * math.sqrt(1 - (x / 0.62) ** 2), 0.115)[1], 0.60 - 0.34 * math.sqrt(1 - (x / 0.62) ** 2)), (0.4 * x, -1, 0.15), r, share) for i, (x, r, share) in enumerate(((-0.45, 0.085, 0.18), (-0.24, 0.100, 0.5), (0.0, 0.125, 1.0), (0.24, 0.100, -0.5), (0.45, 0.085, -0.18)))]
    way = [(-0.52, -0.66, 0.60 - 0.34 * math.sqrt(1 - (0.52 / 0.62) ** 2) + 0.03), *[(x, chest(x, 0.60 - 0.34 * math.sqrt(1 - (x / 0.62) ** 2), 0.085)[1], 0.60 - 0.34 * math.sqrt(1 - (x / 0.62) ** 2)) for x in (-0.34, -0.12, 0.12, 0.34)], (0.52, -0.66, 0.60 - 0.34 * math.sqrt(1 - (0.52 / 0.62) ** 2) + 0.03)]
    parts.append(roll("PhaseChain", way, 0.018, TIN, us=15, sides=4, relief=lambda c: 0.010 * np.sin(c.y * 60)))
    parts.append(Y.yoke(DUSK))
    parts.append(soft_collar(NIGHT, 0.095, 0.885, 0.65))
    return parts


def moon_pauldron():
    """A close blue sleeve, a drape cut as a crescent from the shoulder, a tin moon on it."""
    def lit(c):
        c.tin = np.maximum(smooth(0.036, 0.028, c.eb), 0.8 * smooth(0.010, 0.005, np.abs(c.eb - 0.070)))
        return 0.014 * c.tin + 0.022 * (noise(c.x, c.y, 1.4, 6) - 0.5)
    drop = lambda th: -0.30 * np.clip(1 - near(th, 115) / 85, 0, 1) ** 0.8 + 0.16 * A.window(th, -90, 60, 24)
    return [leather_sleeve(SLATE), limb("Drape", [(0.16, 0.700, 0.685), (0.40, 0.665, 0.655), (0.655, 0.606, 0.606), (0.745, 0.44, 0.44), (0.790, 0.004, 0.004)], FULL, 4.8, us=19, vs=6, tone=DUSK, rims="b", back=True, thick=0.045, low=drop, relief=lit, layers=lambda c, h: [(c.tin, TIN)]), Q.crescent("ArmMoon", TIN, 0.150, 110, 0.050, (0.705, 0.03, 0.28), (1, 0.05, 0.10))]


def moon_bracer():
    """A long narrow cuff closed with small moons."""
    def lit(c):
        c.tin = smooth(0.036, 0.028, np.minimum(c.eb, c.et))
        return 0.014 * c.tin + 0.020 * (noise(c.x, c.y, 1.4, 6) - 0.5)
    return [*Y.under(SLATE), Y.drum(A.ELBOW, SLATE), limb("Cuff", [(-0.46, 0.560, 0.560), (-0.10, 0.592, 0.592), (0.12, 0.612, 0.618)], FULL, 14, us=BOX, vs=4, tone=DUSK, rims="bt", back=True, thick=0.045, high=lambda th: 0.18 * np.clip(1 - near(th, 90) / 56, 0, 1) ** 0.7, relief=lit, layers=lambda c, h: [(c.tin, TIN)]),
            *[moon_disc(f"Moon{i}", (0.622 + 0.024 * i, 0, z), (1, 0, 0), r, share) for i, (z, r, share) in enumerate(((-0.34, 0.060, 0.18), (-0.18, 0.074, 0.5), (0.03, 0.092, 1.0)))]]


def moon_cuisse():
    return [Y.hose(NIGHT, relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5))]


def moon_greave():
    """Tall blue boots whose tops are cut in a crescent, points up at both sides of the knee."""
    def lit(c):
        c.tin = np.maximum(smooth(0.034, 0.026, c.et), 0.8 * smooth(0.010, 0.005, np.abs(c.et - 0.065)))
        return 0.012 * c.tin + H.seams(c) * 0.5
    rise = lambda th: 0.40 * np.abs(np.sin(np.radians(th))) ** 1.5
    return [Y.hose(NIGHT, True), Y.drum(A.KNEE, NIGHT), limb("Shaft", [(-0.60, 0.530, 0.535), (-0.10, 0.548, 0.562), (0.12, 0.560, 0.578)], FULL, 14, us=[-180, -146, -124, -108, -90, -72, -56, -34, 0, 34, 56, 72, 90, 108, 124, 146, 180], vs=4, tone=SLATE, rims="t", back=True, thick=0.04, high=rise, bulge=lambda th, z: 0.05 * smooth(0.10, 0.45, z), relief=lit, layers=lambda c, h: [(c.tin, TIN)]),
            Q.crescent("ShinMoon", TIN, 0.120, 110, 0.044, (0, -0.605, -0.08), (0, -1, 0)), *[moon_disc(f"BootMoon{i}", (0.572 + 0.008 * i, 0, z), (1, 0, 0), 0.046, share) for i, (z, share) in enumerate(((-0.42, 0.18), (-0.26, 0.5), (-0.10, 1.0)))]]


# =====================================================================================
def gloved(tone):
    return lambda: [Y.glove(tone), Y.wrist(tone)]


BUILDERS = {
    "HareLady": dict(Helm=hare_helm, Torso=hare_torso, Pauldron=hare_pauldron, Bracer=hare_bracer, Glove=gloved(HARE.trim), Cuisse=hare_cuisse, Greave=hare_greave, Boot=lambda: H.shoes(HARE)),
    "DeerLady": dict(Helm=deer_helm, Torso=deer_torso, Pauldron=deer_arm, PauldronL=lambda: deer_arm(True), Bracer=deer_bracer, Glove=gloved(DEER.trim), Cuisse=deer_cuisse, Greave=deer_greave, Boot=lambda: H.shoes(DEER)),
    "BoarLady": dict(Helm=boar_helm, Torso=boar_torso, Pauldron=boar_arm, PauldronL=lambda: boar_arm(True), Bracer=boar_bracer, Glove=gloved(BOAR.trim), Cuisse=boar_cuisse, Greave=boar_greave, Boot=lambda: H.shoes(BOAR)),
    "BearLady": dict(Helm=bear_helm, Torso=bear_torso, Pauldron=bear_pauldron, Bracer=bear_bracer, Glove=gloved(BEAR.trim), Cuisse=bear_cuisse, Greave=bear_greave, Boot=lambda: H.shoes(BEAR)),
    "MoonmarkedLady": dict(Helm=moon_helm, Torso=moon_torso, Pauldron=moon_pauldron, Bracer=moon_bracer, Glove=gloved(MOON.trim), Cuisse=moon_cuisse, Greave=moon_greave, Boot=lambda: H.shoes(MOON)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"HareLady": [("RiderTails", "#FFFFFF")], "DeerLady": [("FawnTunic", "#FFFFFF")], "BoarLady": [("BeaterJacket", "#FFFFFF")], "BearLady": [("ClawCoat", "#FFFFFF"), ("BearPelt", "#FFFFFF")], "MoonmarkedLady": [("CrescentCoat", "#FFFFFF")]}
HAIR = {"HareLady": "deep", "DeerLady": "cap", "BoarLady": "deep", "BearLady": "deep", "MoonmarkedLady": "cap"}
EARS_HIDDEN = ("HareLady", "BoarLady", "BearLady")
EARS_ONLY = ("DeerLady", "MoonmarkedLady")  # long ears stay in sight, horns and branches do not
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
