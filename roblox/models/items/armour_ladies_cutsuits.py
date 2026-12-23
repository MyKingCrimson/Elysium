"""The suits of her Light and Mystic versions: every metal has a cut of its own, so no two are the same garment in another colour.

Purpose: one group of builders per metal and version (critic, Dec 23: a jacket recoloured eleven times is one jacket). The metal sits somewhere
else on every suit: a chain of discs, a hem of scales, one epaulette, a girdle, both shoulders. Headpieces stay in armour_ladies_cuts.py.
Dependencies: armour_cuts.py (plates, signs and dyes of a metal), lady_kit.py, armour_ladies_hunt.py (a fitted coat), plate.py.
Public API: SUITS[(metal, "Dex" | "Arcane")] = {piece: build(m)}, dark, ruffled, edged.
Space: as armour_smith.py.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as CU
import armour_ladies as LC
import armour_ladies_hunt as L
import armour_ladies_noble as Q
import armour_lady_helms as W
import armour_noble as N
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_cuts import bright, shade
from armour_ladies_legend import body, cap, forearm, rad
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, roll, shard, smooth


# ===================================================================================== shared
def dark(m, k=0.72):
    return shade(m.leather, k)


def yoke(tone, **kw):
    """The cloth between belt and skirt, far enough out to clear her hips behind."""
    return Y.yoke(tone, 0.054, **kw)


def ruffled(count, deep=0.02):
    """Cloth drawn into close upright folds."""
    return lambda c: deep * np.abs(np.sin(c.u * math.pi * count + 0.5 * np.sin(c.v * 5)))


def edged(tone, wide=0.036, sides="b"):
    """A narrow band of the metal sewn along an edge: (relief, layers)."""
    at = lambda c: smooth(wide + 0.005, wide - 0.003, np.min([dict(b=c.eb, t=c.et, s=c.es)[k] for k in sides], axis=0))
    return lambda c: 0.010 * at(c), lambda c, h: [(at(c), tone)]


def woven_edge(tone, thread, wide=0.10, sides="bs"):
    """A broad woven border with a row of small diamonds between two threads: (relief, layers)."""
    def far(c):
        return np.min([dict(b=c.eb, t=c.et, s=c.es)[k] for k in sides], axis=0)

    def lines(c):
        d = far(c)
        along = np.where(c.eb <= c.es, c.x, c.y) if "s" in sides else c.x
        q = np.abs((along / 0.13) % 1 - 0.5) * 0.13
        return np.maximum.reduce([smooth(0.010, 0.005, np.abs(d - 0.012)), smooth(0.010, 0.005, np.abs(d - wide + 0.012)), smooth(0.007, 0.0, q + np.abs(d - wide / 2) - 0.026)])
    return lambda c: 0.012 * smooth(wide + 0.004, wide - 0.004, far(c)) + 0.006 * lines(c), lambda c, h: [(smooth(wide + 0.004, wide - 0.004, far(c)), tone), (lines(c), thread)]


def open_coat(name, tone, out, foot, top, bottom_gap, top_gap, relief=None, layers=None, **kw):
    """A coat's body that stands open in front: so many degrees to each side of the middle at its foot and at its top."""
    gap = min(bottom_gap, top_gap)
    us = [gap, *[t for t in (45, 62, 90, 118, 149, 180, 211, 242, 270, 298, 315) if t > gap + 6 and t < 354 - gap], 360 - gap]
    zs = [foot, *[z for z in (-0.40, -0.18, 0.02, 0.20, 0.40, 0.62) if foot + 0.06 < z < top - 0.05], top]
    return limb(name, [(z, Y.girth(z, 1, out), Y.girth(z, 2, out)) for z in zs], (gap, 360 - gap), L.N, us=us, vs=len(zs), tone=tone, relief=relief or CU.seams, layers=layers, bulge=L.swell, sides=lambda v: bottom_gap - gap + (top_gap - bottom_gap) * v ** 1.4,
                rims=kw.pop("rims", "blr"), back=True, thick=kw.pop("thick", 0.045), **kw)


def wrapped_waist(name, foot, tall, out, tone, turns=4, **kw):
    """A long cloth wound round the waist."""
    return Y.ring(name, foot, tall, out, tone, lip=0.0, rims="bt", back=True, relief=lambda c: 0.030 * np.abs(np.sin(c.v * math.pi * turns + 1.3 * np.sin(c.u * 6.28) + 0.5 * noise(c.x, c.y, 1.0, 3))), **kw)


def wound(pitch, deep=0.022):
    """A strap or cloth wound up a limb."""
    def relief(c):
        k = (c.y / pitch + c.u) % 1
        return deep * k + groove(np.minimum(k, 1 - k) * pitch, 0.010, 0.010)
    return relief


def corded(tone, pitch=0.30, thick=0.020, slope=1.0):
    """Cords wound crosswise round a limb: (relief, layers)."""
    def cord(c):
        turn = np.arctan2(c.P[..., 0], -c.P[..., 1]) / (2 * math.pi) * 4 * pitch * slope  # four crossings round the limb
        d = np.min([np.abs(((c.P[..., 2] + s * turn) / pitch) % 1 - 0.5) * pitch for s in (-1, 1)], axis=0)
        return np.sqrt(np.clip(1 - (d / (thick * 1.25)) ** 2, 0, 1))
    return lambda c: thick * cord(c), lambda c, h: [(smooth(0.05, 0.25, cord(c)), tone)]


def legs(tone, boots, top=0.12, relief=None, layers=None, fold=None):
    """Close hose and a riding boot: (cuisse, greave)."""
    def cuisse(m):
        return [Y.hose(tone(m), relief=relief, layers=layers)]

    def greave(m):
        made = L.boot(boots(m), top, relief=lambda c: CU.seams(c) * 0.6)
        if fold:
            made.append(limb("Fold", [(top - 0.20, 0.612, 0.626), (top - 0.02, 0.600, 0.612), (top + 0.03, 0.570, 0.580)], FULL, 14, us=BOX, vs=3, tone=fold(m), rims="b", back=True, thick=0.035, relief=lambda c: 0.010 * smooth(0.036, 0.028, c.eb), layers=lambda c, h: [(smooth(0.030, 0.024, c.eb), m.rim)]))
        return [Y.hose(tone(m), True, relief=relief, layers=layers), Y.drum(A.KNEE, tone(m)), *made]
    return dict(Cuisse=cuisse, Greave=greave)


# ===================================================================================== Copper
CREAM = replace(LC.LINEN, base="#CDBB96", light="#F0E4C8", dark="#6E5C3E")
SASH = LC.SCARF


def copper_light_torso(m):
    """The caravan guard at rest: an open waistcoat over a loose blouse, a green sash wound round the waist, three rows of copper discs on the breast."""
    trim, paint = woven_edge(SASH, m.rim, 0.105, "s")
    slit = lambda c: (c.P[..., 1] < 0) * smooth(0.012, 0.0, np.abs(c.P[..., 0]) - 0.055 * smooth(0.30, 0.78, c.P[..., 2])) * (c.P[..., 2] > 0.28)
    parts = [Y.bodice(m.leather), L.fitted("Blouse", CREAM, 0.038, -0.62, 0.83, relief=lambda c: ruffled(27, 0.026)(c) * (1 - slit(c)) - 0.02 * slit(c), layers=lambda c, h: [(0.8 * slit(c), shade(m.cloth, 0.6))]),
             limb("Frill", [(0.78, 0.66, 0.55), (0.86, 0.68, 0.575), (0.92, 0.72, 0.61)], FULL, 2.6, us=25, vs=3, tone=CREAM, rims="t", back=True, thick=0.025, relief=ruffled(21, 0.030)),
             open_coat("Waistcoat", m.leather, 0.082, -0.66, 0.80, 27, 34, relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint)]
    for i, (z, sag, count) in enumerate(((0.60, 0.13, 5), (0.44, 0.16, 5), (0.27, 0.17, 5))):  # chains hung across the opening, a disc at every link
        path = []
        for q in np.linspace(-1, 1, 13):
            path.append(L.chest(0.47 * q, z - sag * (1 - q * q), 0.125 - 0.035 * q ** 6))
        parts.append(roll(f"Chain{i}", path, 0.016, m.rim, us=13, sides=4))
        for k in range(count):
            q = (k - (count - 1) / 2) / (count / 2) * 0.86
            p = L.chest(0.49 * q, z - sag * (1 - q * q) - 0.045, 0.142)
            parts.append(disc(f"Coin{i}{k}", p, (0.35 * q, -1, 0.05), 0.078 if k != count // 2 else 0.100, [(1, -0.012), (0.90, 0.018), (0.50, 0.010), (0, 0.028)], m.main, 9))
    parts.append(wrapped_waist("Sash", -0.62, 0.42, 0.125, SASH, 4, layers=lambda c, h: [(0.9 * smooth(0.012, 0.006, np.abs(c.eb - 0.05)), m.rim)]))
    p = np.array(L.chest(0.46, -0.42, 0.18))
    parts += [disc("Knot", tuple(p), (0.35, -1, 0.0), 0.150, [(1, -0.06), (0.78, 0.05), (0.35, 0.085), (0, 0.07)], SASH, 12, relief=lambda c: 0.016 * np.sin(c.u * 19 + c.v * 9)), yoke(m.leather, relief=lambda c: 0.4 * CU.seams(c))]
    return parts


def copper_light_arm(m):
    """A full blouse sleeve under the narrow shoulder of the waistcoat."""
    puff = limb("Puff", [(-0.62, 0.575, 0.575), (-0.40, 0.665, 0.655), (-0.05, 0.670, 0.660), (0.30, 0.625, 0.618), (0.58, 0.575, 0.575), (0.72, 0.43, 0.43), (0.755, 0.004, 0.004)], FULL, 4, us=25, vs=9, tone=CREAM, rims="b", back=True, thick=0.03, low=lambda th: 0.16 * A.window(th, -90, 50, 24), relief=ruffled(13, 0.040))
    trim, paint = woven_edge(SASH, m.rim, 0.085, "b")
    return [Y.sleeve(CREAM), puff, cap(m.leather, lambda c: 0.5 * CU.seams(c) + trim(c), paint, 0.44, 0.0)]


def copper_light_forearm(m):
    """The sleeve gathers into a long coil of copper."""
    parts = [*Y.under(CREAM), Y.drum(A.ELBOW, CREAM), Y.full("Blouse", [(-0.14, 0.530, 0.530), (0.02, 0.620, 0.615), (0.26, 0.625, 0.620), (0.44, 0.560, 0.560)], CREAM, 0.02, 11, 0.040), limb("Band", [(-0.48, 0.548, 0.548), (-0.10, 0.560, 0.560)], FULL, 14, us=BOX, vs=2, tone=m.leather, rims="bt", back=True, thick=0.03)]
    for i in range(4):
        z = -0.43 + 0.095 * i
        parts.append(limb(f"Coil{i}", [(z - 0.036, 0.570, 0.570), (z, 0.598, 0.598), (z + 0.036, 0.572, 0.572)], FULL, 11, us=BOX, vs=3, tone=m.main, rims="", low=lambda th: 0.03 * np.sin(np.radians(th)), high=lambda th: 0.03 * np.sin(np.radians(th)), relief=lambda c: 0.006 * np.abs(np.sin(c.x * 26))))
    return parts + [W.spiral_disc("End", (0.610, 0.0, 0.06), (1, 0, 0), 0.150, m.main, 2.2, 0.040, 0.03, us=26)]


def full_trousers(tone):
    """Wide trousers gathered into the boot."""
    return (lambda m: [Y.hose(tone(m)), Y.full("Trouser", [(-0.60, 0.585, 0.605), (-0.30, 0.600, 0.632), (0.10, 0.572, 0.600), (0.58, 0.500, 0.510)], tone(m), at=0.055, vs=6, depth=0.040)],
            lambda m: [Y.hose(tone(m), True), Y.full("Trouser", [(-0.16, 0.535, 0.540), (0.00, 0.598, 0.620), (0.30, 0.595, 0.620), (0.60, 0.560, 0.575)], tone(m), at=0.055, vs=6, depth=0.050), Y.drum(A.KNEE, tone(m)), *L.boot(m.leather, -0.08, relief=lambda c: CU.seams(c) * 0.6)])


def copper_mystic_torso(m):
    """A robe wrapped deep across the body, its green lapel running from the shoulder to the hip; copper discs on a chain round the hips, a coil at the neck."""
    robe, deep = shade(m.cloth, 0.95), shade(m.cloth, 0.62)

    def lapel(c):
        x, z = c.P[..., 0], c.P[..., 2]
        front = c.P[..., 1] < 0
        a = x - (0.50 - 1.02 * np.clip((z + 0.42) / 1.22, 0, 1))
        b = -x - (0.10 - 0.62 * np.clip((z - 0.20) / 0.60, 0, 1))
        c.lap = front * np.maximum(smooth(0.105, 0.098, np.abs(a + 0.105)) * (a < 0), smooth(0.075, 0.068, np.abs(b + 0.075)) * (a > 0) * (z > 0.20))
        c.thread = front * np.maximum(smooth(0.011, 0.005, np.abs(np.abs(a + 0.105) - 0.088)) * (a < 0), smooth(0.007, 0.0, np.abs((z / 0.13) % 1 - 0.5) * 0.13 + np.abs(a + 0.105) - 0.030) * (a < 0))
        c.under = front & (a > 0)
        fold = 0.022 * np.abs(np.sin(np.where(front, a * 8, x * 9))) ** 0.8
        return fold * (1 - c.lap) + 0.034 * front * smooth(0.006, -0.006, a) + 0.016 * c.lap + 0.008 * c.thread
    parts = [Y.bodice(deep), Y.neck(deep, 0.84), L.fitted("Robe", robe, 0.042, -0.62, 0.82, relief=lapel, layers=lambda c, h: [(c.lap, SASH), (c.thread, m.rim)])]
    parts.append(wrapped_waist("Obi", -0.50, 0.38, 0.078, SASH, 3))
    parts.append(yoke(robe, relief=ruffled(22, 0.016)))
    ring_ = lambda th, z, out: (Y.girth(z, 1, out) * math.sin(rad(th)) * (abs(math.sin(rad(th))) ** 5 + abs(math.cos(rad(th))) ** 5) ** (-1 / 5), -Y.girth(z, 2, out) * math.cos(rad(th)) * (abs(math.sin(rad(th))) ** 5 + abs(math.cos(rad(th))) ** 5) ** (-1 / 5), z)
    hang = lambda th: -0.56 - 0.13 * math.sin(rad(th)) - 0.03 * abs(math.sin(rad(th) * 6))
    parts.append(roll("HipChain", [ring_(t, hang(t), 0.105) for t in np.linspace(-180, 180, 37)], 0.026, m.rim, us=25, sides=4, relief=lambda c: 0.008 * np.abs(np.sin(c.y * 40))))
    for i in range(12):
        t = -180 + 30 * i + 15
        if abs(t - 30) < 28:
            continue
        p = np.array(ring_(t, hang(t) - 0.075, 0.120))
        parts.append(disc(f"Disc{i}", tuple(p), (p[0], p[1] * 1.6, 0), 0.120, [(1, -0.014), (0.92, 0.020), (0.72, 0.006), (0.40, 0.018), (0, 0.032)], m.main, 12))
    q = np.array(ring_(24, -0.72, 0.200))
    parts += [disc("GreatDisc", tuple(q), (0.25, -1, 0), 0.290, [(1, -0.02), (0.95, 0.018), (0, 0.030)], m.deep, 18), W.spiral_disc("GreatCoil", tuple(q + np.array((0.010, -0.040, 0))), (0.25, -1, 0), 0.270, m.main, 3.0, 0.042, 0.05, us=30)]
    for i in range(3):  # what hangs from the great coil
        s = np.array((1, 0.25, 0)) * (0.12 * (i - 1))
        a = q + s + np.array((0.01, -0.03, -0.25 + 0.05 * abs(i - 1)))
        b = a + np.array((0.02, -0.10, -0.30 + 0.08 * abs(i - 1)))
        parts += [roll(f"Drop{i}", [tuple(a), tuple(b)], 0.016, m.rim, us=3, sides=4), disc(f"Bell{i}", tuple(b), (0.25, -1, 0), 0.058, [(1, -0.02), (0.8, 0.02), (0, 0.035)], m.main, 8)]
    for i, (r, z) in enumerate(((0.70, 0.835), (0.79, 0.790))):  # the neck ring, open in front, its ends wound up
        way = [(r * math.sin(rad(t)), -(r - 0.10) * math.cos(rad(t)), z + 0.05 * (1 - math.cos(rad(t)))) for t in np.linspace(24, 336, 21)]
        parts.append(roll(f"Torc{i}", way, 0.042 - 0.006 * i, m.main, us=19, sides=5, relief=lambda c: 0.008 * np.sin(c.y * 30 + c.x * 12)))
    parts += [W.spiral_disc(f"TorcEnd{s}", (s * 0.29, -0.655, 0.72), (s * 0.15, -1, 0.15), 0.120, m.main, 2.2, 0.036, 0.03, s, us=19) for s in (-1, 1)]
    return parts


def copper_mystic_arm(m):
    """The robe falls smooth from the shoulder, one woven band round the arm."""
    robe = shade(m.cloth, 0.95)
    at = lambda c: smooth(0.075, 0.068, np.abs(c.P[..., 2] + 0.02))
    thread = lambda c: np.maximum(smooth(0.011, 0.005, np.abs(np.abs(c.P[..., 2] + 0.02) - 0.060)), smooth(0.007, 0.0, np.abs((c.x / 0.13) % 1 - 0.5) * 0.13 + np.abs(c.P[..., 2] + 0.02) - 0.028))
    drop = limb("Drop", [(-0.62, 0.640, 0.630), (-0.25, 0.605, 0.600), (0.20, 0.592, 0.592), (0.63, 0.594, 0.594), (0.715, 0.582, 0.582), (0.785, 0.48, 0.48), (0.812, 0.004, 0.004)], FULL, 9, us=21, vs=8, tone=robe, rims="b", back=True, thick=0.03, low=lambda th: 0.20 * A.window(th, -90, 50, 24),
                relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 6 + 0.4)) * smooth(0.42, 0.12, c.v) * (1 - at(c)) + 0.014 * at(c), layers=lambda c, h: [(at(c), SASH), (thread(c), m.rim)])
    coil = W.spiral_disc("ShoulderCoil", (0.625, 0.0, 0.40), (1, 0, 0), 0.215, m.main, 2.4, 0.040, 0.03, us=24)
    return [Y.sleeve(shade(m.cloth, 0.62)), drop, disc("CoilBed", (0.592, 0.0, 0.40), (1, 0, 0), 0.250, [(1, -0.02), (0.94, 0.022), (0, 0.026)], m.deep, 14), coil]


def copper_mystic_forearm(m):
    """A bell sleeve as wide as a basket, green at the mouth."""
    robe, deep = shade(m.cloth, 0.95), shade(m.cloth, 0.62)
    trim, paint = woven_edge(SASH, m.rim, 0.13, "b")
    bell = limb("Bell", [(-0.56, 0.880, 0.860), (-0.34, 0.790, 0.775), (-0.06, 0.690, 0.685), (0.18, 0.620, 0.618), (0.32, 0.580, 0.580)], FULL, 5, us=25, vs=6, tone=robe, rims="b", back=True, thick=0.03, low=lambda th: -0.13 * A.window(th, 90, 60, 40) + 0.10 * A.window(th, -90, 50, 30), relief=lambda c: 0.034 * np.abs(np.sin(c.u * math.pi * 7)) * smooth(1.0, 0.2, c.v) * smooth(0.10, 0.18, c.eb) + trim(c), layers=paint)
    return [*Y.under(SASH, relief=wound(0.15)), Y.drum(A.ELBOW, deep), bell]


# ===================================================================================== Crimson Steel
RED = replace(N.PLUM, base="#7A2430", light="#C06A6E", dark="#2A0A10")


def scale(m, name, z, t, half, long, out, n=6, **kw):
    """One scale of a hem, its point down."""
    rows = [(z - long, Y.girth(z - long, 1, out + 0.03), Y.girth(z - long, 2, out + 0.03)), (z - long * 0.4, Y.girth(z - long * 0.4, 1, out + 0.015), Y.girth(z - long * 0.4, 2, out + 0.015)), (z, Y.girth(z, 1, out - 0.01), Y.girth(z, 2, out - 0.01))]
    return CU.plate(m, name, rows, t, half, "drop", n=n, us=3, belly=0.02, thick=0.03, **kw)


def crimson_light_torso(m):
    """The duellist's short jacket: closed to one side with red cords, a hem of crimson scales just under the ribs, the hips free under two wound cords."""
    coat, hide = m.cloth, dark(m, 0.8)
    line = lambda z: 0.34 - 0.10 * smooth(-0.30, 0.62, z)

    def lap(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        d = x - line(z)
        c.pipe = np.maximum(front * smooth(0.020, 0.013, np.abs(d)), smooth(0.018, 0.012, np.abs(c.et - 0.03)))
        dart = np.where(front, np.abs(np.abs(x) - 0.60), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.52)))
        return 0.034 * front * smooth(0.006, -0.006, d) + 0.014 * c.pipe + groove(dart, 0.014, 0.012) + 0.014 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [Y.bodice(shade(coat, 0.75)), L.fitted("Jacket", coat, 0.066, -0.30, 0.83, relief=lap, layers=lambda c, h: [(c.pipe, RED)])]
    for i, z in enumerate((0.60, 0.40, 0.20, 0.0)):  # frogs: a cord looped from the lap to a red toggle
        a, b = line(z) - 0.32, line(z) + 0.09
        for s in (-1, 1):
            parts.append(roll(f"Frog{i}{s}", [L.chest(a, z, 0.120), L.chest((a + b) / 2, z + s * 0.045, 0.128), L.chest(b, z, 0.128)], 0.017, RED, us=7, sides=4))
        parts.append(disc(f"Toggle{i}", L.chest(b, z, 0.135), (0.3, -1, 0), 0.052, [(1, -0.02), (0.8, 0.022), (0, 0.040)], m.main, 8))
    for i in range(12):  # the hem, two rows
        parts.append(scale(m, f"HemLow{i}", -0.26, -180 + 30 * i, 15.5, 0.36, 0.075, 5))
    for i in range(12):
        parts.append(scale(m, f"HemHigh{i}", -0.08, -180 + 30 * i + 15, 15.5, 0.36, 0.100, 5))
    collar = limb("Collar", [(0.70, 0.800, 0.620), (0.82, 0.730, 0.590), (0.98, 0.735, 0.610)], (20, 340), 2.8, us=21, vs=3, tone=coat, rims="tlr", back=True, thick=0.035, relief=lambda c: 0.012 * smooth(0.040, 0.032, np.minimum(c.et, c.es)), layers=lambda c, h: [(smooth(0.036, 0.028, np.minimum(c.et, c.es)), RED)])
    parts += [collar, yoke(hide, relief=lambda c: 0.5 * CU.seams(c)), Y.ring("Belt", -0.80, 0.13, 0.060, hide, lip=0.0, rims="bt", back=True)]
    slant = lambda th, z, k: z + k * math.sin(rad(th))
    for i, (z, k) in enumerate(((-0.70, 0.10), (-0.78, -0.09))):
        path = []
        for t in np.linspace(-180, 180, 29):
            zz = slant(t, z, k)
            a, b = Y.girth(zz, 1, 0.105), Y.girth(zz, 2, 0.105)
            r = (abs(math.sin(rad(t)) / a) ** 6 + abs(math.cos(rad(t)) / b) ** 6) ** (-1 / 6)
            path.append((r * math.sin(rad(t)), -r * math.cos(rad(t)), zz))
        parts.append(roll(f"Cord{i}", path, 0.036, RED, us=25, sides=5, relief=lambda c: 0.010 * np.sin(c.y * 34 + c.x * 14)))
    knot = np.array((-0.40, -0.60, -0.76))
    parts.append(disc("Knot", tuple(knot), (-0.25, -1, 0), 0.105, [(1, -0.05), (0.75, 0.05), (0, 0.075)], RED, 10, relief=lambda c: 0.012 * np.sin(c.u * 25 + c.v * 9)))
    for i in range(2):
        end = knot + np.array((-0.03 - 0.10 * i, -0.10, -0.52 - 0.12 * i))
        parts += [roll(f"Tail{i}", [tuple(knot), tuple(knot + (-0.02 - 0.05 * i, -0.09, -0.24)), tuple(end)], 0.030, RED, us=7, sides=5, relief=lambda c: 0.008 * np.sin(c.y * 34 + c.x * 14)), shard(f"Tip{i}", tuple(end + (0, 0, 0.03)), tuple(end + (-0.01, -0.02, -0.20)), 0.10, m.main, (0, -1, 0), thick=0.035, rims="btlr", back=True)]
    return parts


def crimson_light_arm(m):
    """A close sleeve, cords wound crosswise under a padded shoulder."""
    relief, layers = corded(RED, 0.40, 0.022)
    trim, paint = edged(RED, 0.030)
    return [Y.sleeve(m.cloth, relief=relief, layers=layers), cap(m.cloth, lambda c: 0.030 * np.abs(np.sin(c.v * math.pi * 4.5)) * smooth(0.62, 0.52, c.v) + trim(c), paint, 0.20, 0.0)]


def crimson_light_forearm(m):
    """Three crimson scales one over the other from the elbow to the back of the hand."""
    hide = dark(m, 0.8)
    parts = [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), limb("Wrap", [(-0.50, 0.546, 0.546), (0.20, 0.566, 0.566)], FULL, 14, us=BOX, vs=3, tone=hide, rims="bt", back=True, thick=0.03, relief=wound(0.14))]
    for i in range(3):
        z = -0.50 + 0.20 * i
        parts.append(CU.plate(m, f"Scale{i}", [(z, 0.605 + 0.016 * i, 0.605 + 0.016 * i), (z + 0.18, 0.612 + 0.016 * i, 0.612 + 0.016 * i), (z + 0.36, 0.596 + 0.012 * i, 0.596 + 0.012 * i)], 90, 50, "drop", n=10, us=7, belly=0.02, thick=0.035))
    return parts


def crimson_mystic_torso(m):
    """A narrow coat drawn to points: two long pointed lapels, a pointed plate over the waist, a column of chevrons down the front."""
    coat, deep = m.cloth, shade(m.cloth, 0.68)

    def cut(c):
        x, z, front = np.abs(c.P[..., 0]), c.P[..., 2], c.P[..., 1] < 0
        c.vee = front * smooth(0.006, -0.006, x - 0.36 * np.clip((z - 0.02) / 0.80, 0, 1))
        c.pipe = front * smooth(0.018, 0.011, np.abs(x - 0.36 * np.clip((z - 0.02) / 0.80, 0, 1))) * (z > 0.0)
        dart = np.where(front, np.abs(x - 0.56 - 0.10 * smooth(-0.45, 0.35, z)), np.minimum(x, np.abs(x - 0.46 - 0.14 * smooth(-0.45, 0.35, z))))
        return groove(dart, 0.014, 0.014) * (1 - c.vee) - 0.022 * c.vee + 0.014 * c.pipe + 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5) + 0.014 * c.vee * np.abs(np.sin((z - x) * 22))
    parts = [Y.bodice(deep), Y.neck(RED, 0.86), L.fitted("Coat", coat, 0.046, -0.62, 0.82, relief=cut, layers=lambda c, h: [(c.vee, RED), (c.pipe, m.main)])]
    for s in (-1, 1):  # the lapels run out past the breast into points
        root, tip = np.array(L.chest(s * 0.13, 0.12, 0.085)), None
        path = [L.chest(s * 0.16, 0.10, 0.080), L.chest(s * 0.36, 0.40, 0.095), L.chest(s * 0.62, 0.66, 0.095)]
        parts.append(K.ribbon(f"Lapel{s}", path, lambda u: 0.02 + 0.40 * np.clip(u, 0, 1) ** 0.8, coat, across=(s * 0.75, 0, -0.55), us=7, vs=5, bow=0.02 * s, thick=0.035, rims="btlr", back=True, flip=s > 0, relief=lambda c: 0.012 * smooth(0.036, 0.028, c.e), layers=lambda c, h: [(smooth(0.032, 0.024, c.e), RED)]))
    parts.append(limb("Collar", [(0.72, 0.800, 0.620), (0.84, 0.730, 0.590), (0.97, 0.750, 0.625)], (26, 334), 2.8, us=21, vs=3, tone=coat, rims="tlr", back=True, thick=0.035, high=lambda th: 0.13 * np.clip(1 - near(th, 38) / 24, 0, 1) + 0.13 * np.clip(1 - near(th, -38) / 24, 0, 1), relief=lambda c: 0.012 * smooth(0.040, 0.032, np.minimum(c.et, c.es)), layers=lambda c, h: [(smooth(0.036, 0.028, np.minimum(c.et, c.es)), RED)]))
    rows = [(-0.92, 0.985, 0.655), (-0.50, Y.girth(-0.50, 1, 0.11), Y.girth(-0.50, 2, 0.11)), (-0.10, Y.girth(-0.10, 1, 0.09), Y.girth(-0.10, 2, 0.09))]
    parts.append(CU.plate(m, "Plackart", rows, 0, 46, "drop", n=5, us=9, belly=0.03, thick=0.045))
    parts.append(Y.ring("Belt", -0.46, 0.12, 0.080, dark(m, 0.7), lip=0.0, rims="bt", back=True, span=(40, 320), relief=lambda c: 0.010 * smooth(0.028, 0.020, np.minimum(c.eb, c.et)), us=[40, 62, 90, 118, 149, 180, 211, 242, 270, 298, 320]))
    parts.append(yoke(coat, relief=lambda c: 0.4 * CU.seams(c)))
    return parts + CU.stone(m, (0, -0.655, -0.30), (0, -1, 0), 0.075, 0.9)


def crimson_mystic_arm(m):
    """A narrow sleeve; one long blade of crimson lies over the shoulder and ends in a point down the arm."""
    parts = [Y.sleeve(m.cloth, relief=lambda c: groove(np.abs(np.abs(c.P[..., 1]) - 0.24), 0.014, 0.012) + 0.012 * (noise(c.x, c.y, 1.6, 4) - 0.5)), cap(m.cloth, lambda c: 0.5 * CU.seams(c), None, 0.30, 0.0)]
    for i, (foot, half, out) in enumerate(((-0.40, 40, 0.0), (0.02, 58, 0.030))):
        parts.append(CU.plate(m, f"Blade{i}", [(foot, 0.660 + out, 0.640 + out), (foot + 0.40, 0.690 + out, 0.675 + out), (0.66, 0.625 + out, 0.625 + out), (0.84 + out, 0.24, 0.24)], 90, half, "drop", n=4.4, us=9, belly=0.03, thick=0.045, back=True))
    return parts


def crimson_mystic_forearm(m):
    """The sleeve stays close and ends in a long red-edged point over the back of the hand."""
    at = lambda c: smooth(0.044, 0.036, c.eb)
    sleeve = limb("Close", [(-0.44, 0.585, 0.585), (-0.20, 0.562, 0.562), (0.16, 0.560, 0.560), (0.30, 0.545, 0.545)], FULL, 12, us=[-180, -140, -128, -90, -52, -40, 0, 40, 52, 72, 90, 108, 128, 140, 180], vs=5, tone=m.cloth, rims="b", back=True, thick=0.035, low=lambda th: -0.34 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=lambda c: 0.012 * at(c) + groove(np.abs(c.P[..., 1]), 0.012, 0.010) * (c.P[..., 0] > 0), layers=lambda c, h: [(at(c), RED)])
    beads = [disc(f"Button{i}", (0.572, 0.0, 0.18 - 0.13 * i), (1, 0, 0), 0.036, [(1, -0.02), (0.8, 0.018), (0, 0.034)], m.main, 8) for i in range(5)]
    return [*Y.under(shade(m.cloth, 0.68)), Y.drum(A.ELBOW, m.cloth), sleeve, *beads]


# ===================================================================================== Platinum
LILAC = Q.NET
LACE = replace(N.IVORY, base="#E2DAE2", light="#FFFFFF", dark="#8E7E94")
COURT = Q.PLUM


def lattice(c, w=0.17):
    """The metal's diamonds as a woven pattern."""
    d = np.minimum(np.abs(((c.x + c.y) / w) % 1 - 0.5), np.abs(((c.x - c.y) / w) % 1 - 0.5)) * w
    return smooth(0.010, 0.004, d)


def lace_frill(name, rows, count=13, n=5, **kw):
    """Starched lace: folds, a scalloped edge and small holes near it."""
    def eyes(c):
        q = np.abs((c.u * count) % 1 - 0.5) * 2
        return smooth(0.30, 0.18, np.hypot(q * 0.8, (c.eb - 0.060) / 0.050 * 0.5)) + 0.7 * smooth(0.008, 0.004, np.abs(c.eb - 0.115))
    return limb(name, rows, FULL, n, us=2 * count + 1, vs=len(rows), tone=LACE, rims="", back=True, thick=0.02, low=lambda th: 0.045 * np.abs(np.sin(np.radians(np.asarray(th) + 180) * count / 2)), relief=lambda c: 0.034 * np.abs(np.sin(c.u * math.pi * count)) * smooth(1.0, 0.2, c.v) - 0.010 * np.clip(eyes(c), 0, 1), layers=lambda c, h: [(0.8 * np.clip(eyes(c), 0, 1), shade(COURT, 0.8))], **kw)


def platinum_light_torso(m):
    """The duellist at court: a plum tailcoat cut away over a waistcoat of silver-threaded lilac, two rows of pearl buttons, lace at the throat."""
    parts = [Y.bodice(LILAC), L.fitted("Waistcoat", LILAC, 0.036, -0.70, 0.80, relief=lambda c: 0.010 * lattice(c) + groove(np.abs(c.P[..., 0]), 0.012, 0.012) * (c.P[..., 1] < 0), layers=lambda c, h: [(0.85 * lattice(c), m.rim)], low=lambda th: -0.10 * np.clip(1 - near(th, 14) / 14, 0, 1) - 0.10 * np.clip(1 - near(th, -14) / 14, 0, 1))]
    trim, paint = edged(m.rim, 0.034, "bs")
    parts.append(open_coat("Tailcoat", COURT, 0.088, -0.46, 0.82, 40, 15, relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint, low=lambda th: -0.22 * smooth(70, 150, near(th, 0))))
    for s in (-1, 1):
        parts.append(K.ribbon(f"Lapel{s}", [L.chest(s * 0.34, 0.06, 0.120), L.chest(s * 0.36, 0.36, 0.135), L.chest(s * 0.33, 0.70, 0.125)], lambda u: 0.05 + 0.20 * np.sin(np.pi * np.clip(0.10 + 0.80 * u, 0, 1)), shade(COURT, 0.72), across=(s, 0, 0.1), us=7, vs=4, bow=0.02 * s, thick=0.03, rims="btlr", back=True, flip=s < 0, relief=lambda c: 0.010 * smooth(0.028, 0.020, c.e), layers=lambda c, h: [(smooth(0.024, 0.018, c.e), m.rim)]))
    parts += L.buttons([(s * (0.115 + 0.02 * (z > 0)), z) for z in (0.26, 0.10, -0.06, -0.22, -0.38) for s in (-1, 1)], m.rim, 0.036, 0.040)
    for i, z in enumerate((0.40, 0.55, 0.70)):  # the jabot, tier over tier
        parts.append(limb(f"Jabot{i}", [(z - 0.17, 0.92, 0.700 + 0.012 * i), (z, 0.90, 0.640)], (-15 + 2 * i, 15 - 2 * i), L.N, us=15, vs=3, tone=LACE, rims="blr", back=True, thick=0.02, bulge=L.swell, low=lambda th: 0.035 * np.abs(np.sin(np.radians(th) * 24)), relief=lambda c: 0.040 * np.abs(np.sin(c.u * math.pi * 5)) * smooth(1.0, 0.2, c.v)))
    parts.append(limb("Stock", [(0.72, 0.72, 0.56), (0.82, 0.665, 0.550), (0.93, 0.655, 0.550)], FULL, 2.6, us=17, vs=3, tone=LACE, rims="t", back=True, thick=0.03, relief=lambda c: 0.016 * np.abs(np.sin(c.v * math.pi * 3))))
    parts.append(limb("Collar", [(0.70, 0.84, 0.66), (0.84, 0.79, 0.64), (0.96, 0.82, 0.68)], (48, 312), 2.8, us=17, vs=3, tone=COURT, rims="tlr", back=True, thick=0.035, relief=lambda c: 0.012 * smooth(0.040, 0.032, np.minimum(c.et, c.es)), layers=lambda c, h: [(smooth(0.034, 0.026, np.minimum(c.et, c.es)), m.rim)]))
    parts += disc("Pin", L.chest(0, 0.74, 0.115), (0, -1, 0.15), 0.070, [(1, -0.02), (0.9, 0.026), (0.6, 0.02), (0, 0.045)], m.rim, 10),
    return parts + [yoke(LILAC, relief=lambda c: 0.4 * CU.seams(c))]


def platinum_light_arm(m, left=False):
    """A coat sleeve set full at the shoulder. The left one carries the metal: a scaled epaulette with a fringe of silver cord."""
    head = lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(0.35, 0.75, c.v) * smooth(1.0, 0.85, c.v)
    sleeve = [Y.sleeve(COURT, relief=lambda c: 0.5 * CU.seams(c)), limb("Head", [(-0.02, 0.550, 0.550), (0.20, 0.590, 0.585), (0.50, 0.605, 0.600), (0.68, 0.50, 0.50), (0.76, 0.004, 0.004)], FULL, 5, us=21, vs=7, tone=COURT, rims="", relief=head)]
    if not left:
        cords = [roll(f"Cord{i}", [(-0.30, -0.52, 0.62), (0.10, -0.655 - 0.02 * i, 0.30 - 0.10 * i), (0.46, -0.60, 0.16 - 0.14 * i), (0.665, -0.20, 0.32 - 0.10 * i), (0.60, 0.10, 0.60)], 0.026, m.rim, us=17, sides=5, relief=lambda c: 0.008 * np.sin(c.y * 40 + c.x * 14)) for i in range(2)]
        return sleeve + cords
    board = CU.plate(m, "Epaulette", [(0.36, 0.735, 0.720), (0.60, 0.665, 0.665), (0.86, 0.260, 0.260)], 90, 84, n=4, us=13, belly=0.02, thick=0.05, back=True)
    fringe = limb("Fringe", [(0.00, 0.730, 0.715), (0.20, 0.735, 0.720), (0.42, 0.700, 0.690)], (6, 174), 4, us=17, vs=3, tone=m.rim, rims="blr", back=True, thick=0.03, relief=lambda c: 0.026 * np.abs(np.sin(c.x * 40)), layers=lambda c, h: [(0.6 * smooth(0.35, 0.0, np.abs(np.sin(c.x * 40))), Q.PL_LINE)])
    rim = roll("Edge", [(0.715 * math.sin(rad(t)) * (abs(math.sin(rad(t))) ** 4 + abs(math.cos(rad(t))) ** 4) ** -0.25, -0.70 * math.cos(rad(t)) * (abs(math.sin(rad(t))) ** 4 + abs(math.cos(rad(t))) ** 4) ** -0.25, 0.42) for t in np.linspace(6, 174, 19)], 0.036, m.rim, us=19, sides=6, relief=lambda c: 0.010 * np.sin(c.y * 36 + c.x * 14))
    return sleeve + [board, fringe, rim]


def platinum_light_forearm(m):
    """A turned-back cuff with pearl buttons, and lace falling out of it over the hand."""
    trim, paint = edged(m.rim, 0.032, "bt")
    cuff = limb("Turned", [(-0.36, 0.615, 0.615), (-0.10, 0.640, 0.640), (0.06, 0.650, 0.650)], FULL, 10, us=BOX, vs=3, tone=shade(COURT, 0.72), rims="bt", back=True, thick=0.04, high=lambda th: 0.10 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=trim, layers=paint)
    return [*Y.under(COURT), Y.drum(A.ELBOW, COURT), cuff, lace_frill("Lace", [(-0.70, 0.735, 0.725), (-0.52, 0.660, 0.655), (-0.32, 0.575, 0.575)]), *[disc(f"Pearl{i}", (0.665, 0.17 * (i - 1), -0.10), (1, 0, 0), 0.040, [(1, -0.02), (0.8, 0.018), (0, 0.036)], m.rim, 8) for i in range(3)]]


def platinum_mystic_torso(m):
    """A closed court gown, a panel of silver-threaded lilac down its middle, a wide girdle of the metal's scales, a tall collar standing open at the throat."""
    deep = shade(COURT, 0.70)

    def cut(c):
        x, z, front = np.abs(c.P[..., 0]), c.P[..., 2], c.P[..., 1] < 0
        side = 0.16 + 0.26 * smooth(-0.35, 0.75, z)
        c.mid = front * smooth(0.006, -0.006, x - side)
        c.pipe = front * smooth(0.022, 0.015, np.abs(x - side))
        c.net = c.mid * lattice(c)
        dart = np.where(front, 9.0, np.minimum(x, np.abs(x - 0.46 - 0.14 * smooth(-0.45, 0.35, z))))
        return -0.012 * c.mid + 0.016 * c.pipe + 0.008 * c.net + groove(dart, 0.014, 0.012) + 0.010 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [Y.bodice(deep), Y.neck(LILAC, 0.86), L.fitted("Gown", COURT, 0.042, -0.62, 0.82, relief=cut, layers=lambda c, h: [(c.mid, LILAC), (0.9 * c.net, m.rim), (c.pipe, m.rim)])]
    dip = lambda th: -0.24 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.10 * np.clip(1 - near(th, 180) / 60, 0, 1)
    peak = lambda th: 0.13 * np.clip(1 - near(th, 0) / 44, 0, 1)
    parts.append(Y.ring("Girdle", -0.46, 0.30, 0.074, m.main, low=dip, high=peak, lip=0.02, rims="bt", back=True, **N.laced(0.13, 0.045, "bt")))
    p = L.chest(0, -0.30, 0.10)
    parts += [disc("Setting", (0, p[1] - 0.01, -0.30), (0, -1, 0), 0.120, [(1, -0.02), (0.92, 0.030), (0.66, 0.034), (0, 0.0)], m.rim, 8), *CU.stone(m, (0, p[1] - 0.030, -0.30), (0, -1, 0), 0.075, 0.9)]
    parts.append(limb("HighCollar", [(0.66, 0.880, 0.680), (0.80, 0.765, 0.630), (0.96, 0.775, 0.660), (1.10, 0.840, 0.735)], (34, 326), 2.8, us=23, vs=5, tone=COURT, rims="tlr", back=True, thick=0.035, high=lambda th: -0.20 * np.clip(1 - near(th, 0) / 80, 0, 1), relief=lambda c: 0.014 * smooth(0.044, 0.036, np.minimum(c.et, c.es)) + 0.014 * np.abs(np.sin(c.u * math.pi * 9)), layers=lambda c, h: [(smooth(0.040, 0.032, np.minimum(c.et, c.es)), m.rim)]))
    for i in range(7):  # pearls round the foot of the collar
        t = -48 + 16 * i
        q = L.chest(0.62 * math.sin(rad(t)) * 1.05, 0.70 - 0.10 * math.cos(rad(t * 1.6)), 0.075)
        parts.append(disc(f"Pearl{i}", q, (math.sin(rad(t)), -1, 0.2), 0.046 if i != 3 else 0.070, [(1, -0.02), (0.7, 0.030), (0, 0.046)], m.rim, 8))
    return parts + [yoke(COURT, relief=ruffled(20, 0.014))]


def split_sleeve(rows, half, tone, trim, name="Split", n=5, us=19, vs=6, **kw):
    """An outer sleeve slit open down the front of the arm."""
    at = lambda c: smooth(0.050, 0.042, np.minimum(c.es, c.eb))
    return limb(name, rows, (half, 360 - half), n, us=us, vs=vs, tone=tone, rims="blr", back=True, thick=0.035, relief=lambda c: 0.012 * at(c) + 0.016 * np.abs(np.sin(c.u * math.pi * 7)) * (1 - at(c)), layers=lambda c, h: [(at(c), trim)], **kw)


def platinum_mystic_arm(m):
    """Plum on the outside, slit from the shoulder down; full lilac silk comes through."""
    silk = limb("Silk", [(-0.62, 0.560, 0.560), (-0.35, 0.625, 0.618), (0.10, 0.625, 0.618), (0.60, 0.585, 0.585), (0.72, 0.46, 0.46), (0.760, 0.004, 0.004)], FULL, 8, us=21, vs=7, tone=LILAC, rims="", relief=ruffled(13, 0.030))
    outer = split_sleeve([(-0.60, 0.680, 0.670), (-0.20, 0.668, 0.660), (0.26, 0.648, 0.642), (0.62, 0.612, 0.612), (0.75, 0.47, 0.47), (0.800, 0.03, 0.03)], 26, COURT, m.rim, n=8, vs=8, sides=lambda v: 10 * math.sin(math.pi * min(v * 1.15, 1.0)), low=lambda th: 0.16 * A.window(th, -90, 50, 24))
    ties = [roll(f"Tie{i}", [(-0.34 + 0.04 * i, -0.600, z), (0.0, -0.700, z - 0.02), (0.34 - 0.04 * i, -0.600, z)], 0.026, m.rim, us=7, sides=5) for i, z in enumerate((-0.26, 0.10, 0.42))]
    return [Y.sleeve(LILAC), silk, outer, *ties]


def platinum_mystic_forearm(m):
    """The slit sleeve hangs wide from the elbow, its lilac lining showing; a silk sleeve under it closes in a cuff of the metal."""
    outer = split_sleeve([(-0.62, 0.830, 0.840), (-0.34, 0.765, 0.775), (0.0, 0.680, 0.685), (0.26, 0.600, 0.605)], 38, COURT, m.rim, name="Hanging", vs=5, low=lambda th: -0.16 * np.clip(1 - near(th, 180) / 90, 0, 1))
    lining = limb("Lining", [(-0.58, 0.795, 0.805), (-0.34, 0.735, 0.745), (0.0, 0.650, 0.655), (0.24, 0.580, 0.585)], (40, 320), 5, us=19, vs=5, tone=LILAC, rims="", flip=True, low=lambda th: -0.16 * np.clip(1 - near(th, 180) / 90, 0, 1))
    silk = Y.full("SilkCuff", [(-0.30, 0.520, 0.520), (-0.14, 0.570, 0.565), (0.14, 0.565, 0.560), (0.36, 0.530, 0.530)], LILAC, 0.0, 11, 0.030)
    guard = limb("Guard", [(-0.50, 0.548, 0.548), (-0.24, 0.560, 0.560)], FULL, 14, us=BOX, vs=3, tone=m.main, rims="bt", back=True, thick=0.035, **N.laced(0.12, 0.040, "bt"))
    return [*Y.under(LILAC), Y.drum(A.ELBOW, LILAC), silk, guard, outer, lining]


_copper_legs, _copper_shins = full_trousers(lambda m: m.cloth)
_cross = corded(RED, 0.46, 0.026)
SUITS = {
    ("Copper", "Dex"): dict(Torso=copper_light_torso, Pauldron=copper_light_arm, Bracer=copper_light_forearm, Cuisse=_copper_legs, Greave=_copper_shins),
    ("Copper", "Arcane"): dict(Torso=copper_mystic_torso, Pauldron=copper_mystic_arm, Bracer=copper_mystic_forearm, **legs(lambda m: shade(m.cloth, 0.62), lambda m: dark(m, 0.8), -0.10, wound(0.17, 0.020))),
    ("CrimsonSteel", "Dex"): dict(Torso=crimson_light_torso, Pauldron=crimson_light_arm, Bracer=crimson_light_forearm, **legs(lambda m: m.cloth, lambda m: dark(m, 0.8), -0.22, *_cross)),
    ("CrimsonSteel", "Arcane"): dict(Torso=crimson_mystic_torso, Pauldron=crimson_mystic_arm, Bracer=crimson_mystic_forearm, **legs(lambda m: shade(m.cloth, 0.68), lambda m: dark(m, 0.7), 0.10)),
    ("Platinum", "Dex"): dict(Torso=platinum_light_torso, Pauldron=platinum_light_arm, PauldronL=lambda m: platinum_light_arm(m, True), Bracer=platinum_light_forearm, **legs(lambda m: LACE, lambda m: dark(m, 0.7), 0.20, lambda c: 0.5 * CU.seams(c), None, lambda m: shade(COURT, 0.72))),
    ("Platinum", "Arcane"): dict(Torso=platinum_mystic_torso, Pauldron=platinum_mystic_arm, Bracer=platinum_mystic_forearm, **legs(lambda m: LILAC, lambda m: dark(m, 0.7), -0.10, ruffled(15, 0.014))),
}
