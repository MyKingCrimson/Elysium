"""Her headpieces: eleven metals, eleven kinds of thing on the head (owner, Dec 23: the round caps "feel uninspired and all very samey").

Purpose: Steel = open tourney helm with great wings; Mithral = a crown of twigs; Adamantine = a helm like a hall gate; Crimson = a mask whose
folds run into the ponytail; Obsidian = wrap, veil and glass splinters; Gold = the sun behind the head; Platinum = a tilted helm with one long
plume; Silver = a deep star hood; Cold Iron = a fur hat with slit goggles; Iron = a smith's face shield pushed up; Copper = a scarf between two spirals.
Dependencies: plate.py, lady_kit.py (Y), armour_ladies.py (L), armour_ladies_noble.py (Q), armour_raised.py (R), armour_adamant.py, armour_mithral.py, armour_lady.py.
Public API: HELMS {set name: builder}, HAIR {set name: "all" | "cap"} = all the hair shows, or only what is below the band; EARS_HIDDEN;
RINGS = the silver rings round a tiefling's horns on the Platinum helm, one piece per horn shape.
Space: as armour_smith.py; the face is a cylinder of radius 0.60 in front of the middle, the hair reaches Y.SNUG +- 0.75. Nothing stands
out over the forehead by more than its own thickness.
"""
from __future__ import annotations

import math
from dataclasses import replace
from functools import partial

import numpy as np
from scipy.interpolate import PchipInterpolator

import armour_head_fit
import armour_adamant as D
import armour_cast as C
import armour_ladies as L
import armour_ladies_noble as Q
import armour_lady as T
import armour_mithral as M
import armour_noble as N
import armour_raised as R
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_smith import FULL, border, near
from plate import disc, limb, noise, ridge, roll, shard, smooth

SNUG = Y.SNUG


# ===================================================================================== shared shapes
def skin(theta, z, off=0.0):
    """A point on the head and its hair: theta = degrees round Z (0 front, 90 outward)."""
    zs, a, b = zip(*[(-0.6, 0.755, 0.702), *Y.CAP])
    ha, hb = (np.maximum(PchipInterpolator(zs, k)(np.clip(z, -0.6, 0.75)), 1e-3) for k in (a, b))
    r = np.radians(theta)
    k = (np.abs(np.sin(r) / ha) ** 2.2 + np.abs(np.cos(r) / hb) ** 2.2) ** (-1 / 2.2) + off
    return np.stack([k * np.sin(r), SNUG[1] - k * np.cos(r), z + 0 * k], -1)


def ribbon(name, path, tone, us=3, count=9, swell=0.03, **kw):
    """A band laid over the head. path = [(theta, z, studs off the head, width)]; swell lifts its middle line."""
    t = np.linspace(0, 1, len(path))
    th, z, off, wide = (PchipInterpolator(t, [p[k] for p in path]) for k in range(4))

    def base(u, v):
        p, q = (skin(th(np.clip(v + e, 0, 1)), z(np.clip(v + e, 0, 1)), off(v)) for e in (-0.01, 0.01))
        mid, along = (p + q) / 2, q - p
        out = mid - np.array([0, SNUG[1], 0.10])
        side = np.cross(along, out)
        side /= np.linalg.norm(side, axis=-1, keepdims=True) + 1e-9
        out = np.cross(side, along)
        out /= np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9
        s = 2 * u - 1
        return mid - side * (s * wide(v) / 2)[..., None] + out * (swell * (1 - s * s) - 0.10 * (s * wide(v) / 2) ** 2 / 0.7)[..., None]
    kw.setdefault("rims", "btlr")
    return K.surface(name, base, us, count, tone, flip=True, back=kw.pop("back", True), thick=kw.pop("thick", 0.035), **kw)


def opened(half, top, foot, drop=0.0):
    """The foot of a hood or helm: up to `top` over the face, down at `foot` beside and behind it. half = degrees to the side of the opening."""
    return lambda th: np.where(near(th, 0) < half, top - foot - drop * (near(th, 0) / half) ** 2, 0.0)


def mouth(half, steps=7):
    """Stations round a head with an opening of `half` degrees to each side."""
    inner = list(np.linspace(-half + 1.5, half - 1.5, steps))
    side = [half + 1.5, *np.linspace(half + 1.5, 180, 6)[1:-1]]
    return [-180, *(-k for k in reversed(side)), *inner, *side, 180]


def rim_path(part, half, off=0.0, n=25, steps=6):
    """Points along the edge of an opening, out from one foot, over the brow and down to the other."""
    us = [u for u, th in _stations(part) if abs(th) <= half + 2]
    pts = [np.ravel(part.base(np.array([[u]]), np.array([[0.0]]))) for u in us]
    out = []
    for a, b in zip(pts, pts[1:]):
        k = max(1, int(np.ceil(np.linalg.norm(b - a) / 0.16)))
        out += [a + (b - a) * i / k for i in range(k)]
    out.append(pts[-1])
    mid = np.array([0, SNUG[1], 0])
    return [tuple(p + off * (p - mid) * (1, 1, 0) / np.linalg.norm((p - mid)[:2])) for p in out]


def _stations(part):
    p = part.base(np.asarray(part.us)[:, None], np.ones((len(part.us), 1)) * 0.0)[:, 0]
    return [(u, math.degrees(math.atan2(q[0], -(q[1] - SNUG[1])))) for u, q in zip(part.us, p)][1:-1]


def spiral_disc(name, at, out, r, tone, turns=2.3, wire=0.05, deep=0.10, hand=1, up=(0, 0, 1), us=30):
    """A great wound spiral of wire, its middle standing out."""
    o = np.array(out, float) / np.linalg.norm(out)
    w = np.array(up, float) - o * (np.array(up, float) @ o)
    w /= np.linalg.norm(w)
    side = np.cross(o, w) * hand
    path = []
    for k in np.linspace(0, 1, 40):
        a, q = 2 * math.pi * turns * (1 - k), 0.02 + (r - 0.02) * (1 - k)
        path.append(tuple(np.array(at) + o * deep * k ** 0.8 + side * q * math.sin(a) + w * q * math.cos(a)))
    return roll(name, path, lambda u: wire * (0.35 + 0.65 * np.sin(np.pi * np.clip(0.12 + 0.76 * np.asarray(u), 0, 1))), tone, us=us, sides=5, relief=lambda c: 0.008 * np.abs(np.sin(c.y * 22)))


def feather(name, spine, wide, tone, out, us=5, count=10, curl=0.05, dark=None, light=None, thick=0.03):
    """One long feather along a curved spine; out = the way its face looks."""
    pts = np.array(spine, float)
    t = np.linspace(0, 1, len(pts))
    f = PchipInterpolator(t, pts)
    d = f.derivative()
    o = np.array(out, float)

    def base(u, v):
        s, along = 2 * u - 1, d(v)
        side = np.cross(along, np.broadcast_to(o, along.shape))
        side /= np.linalg.norm(side, axis=-1, keepdims=True) + 1e-9
        face = np.cross(side, along)
        face /= np.linalg.norm(face, axis=-1, keepdims=True) + 1e-9
        half = wide / 2 * np.interp(v, [0, 0.12, 0.4, 0.8, 0.94, 1], [0.25, 0.7, 1.0, 0.92, 0.6, 0.06])
        return f(v) + side * (s * half)[..., None] + face * (0.03 * (1 - np.abs(s)) - curl * s * s)[..., None]
    barbs = lambda c: 0.014 * np.abs(np.sin((c.y - np.abs(c.x) * 0.9) * 46)) * smooth(0.015, 0.04, np.abs(c.x)) + ridge(np.abs(c.x), 0.016, 0.016)
    paint = lambda c, h: ([(smooth(0.35, 0.0, c.v), dark)] if dark else []) + ([(0.8 * smooth(0.72, 1.0, c.v), light)] if light else [])
    return K.surface(name, base, us, count, tone, relief=barbs, layers=paint, thick=thick, rims="btlr", back=True)


# ===================================================================================== Copper: a caravan guard
def copper_helm():
    """Two great copper spirals over the ears, a green scarf wound between them and falling behind, a string of coins over the brow."""
    folds = lambda c: 0.034 * np.abs(np.sin((c.P[..., 2] * 1.5 + 0.55 * np.abs(c.P[..., 0])) * 9)) ** 0.7 * smooth(0.42, 0.20, c.P[..., 2]) + 0.020 * np.abs(np.sin(c.P[..., 0] * 9 + 1.6 * c.P[..., 1])) * smooth(0.40, 0.60, c.P[..., 2])
    fall = lambda th: -0.78 * smooth(70, 104, near(th, 0))
    hem = lambda c, h: [(0.9 * smooth(0.012, 0.006, np.abs(c.eb - 0.06)), L.OCHRE)]
    parts = [limb("Scarf", [(0.24, 0.758, 0.706), (0.42, 0.765, 0.722), (0.60, 0.690, 0.655), (0.76, 0.485, 0.470), (0.830, 0.004, 0.004)], FULL, 2.2, us=21, vs=[0, 0.16, 0.32, 0.48, 0.64, 0.82, 1], tone=L.SCARF, at=SNUG, back=True, rims="b", thick=0.035,
                  low=fall, bulge=lambda th, z: -0.040 * smooth(98, 70, near(th, 0)) * smooth(0.55, 0.42, z) + (0.08 + 0.13 * smooth(60, 10, near(th, 180))) * smooth(0.20, -0.25, z) + 0.025 * np.sin(np.radians(th) * 13) * smooth(0.2, -0.5, z), relief=folds, layers=hem)]
    # crossed over the brow, the end tucked in on the left
    for s, foot in ((1, 0.245), (-1, 0.265)):
        parts.append(ribbon(f"Cross{s}", [(-92 * s, foot, 0.01, 0.20), (-40 * s, foot + 0.07, 0.0, 0.20), (0, foot + 0.13, -0.010 + 0.006 * s, 0.19), (40 * s, foot + 0.22, 0.005, 0.20), (92 * s, foot + 0.20, 0.005, 0.16)], L.SCARF, us=5, count=9, swell=0.034, back=False, rims="tb", relief=lambda c: 0.012 * np.abs(np.sin((c.u + 0.10 * np.sin(c.v * 7)) * 9.4))))
    for s in (-1, 1):
        at, out = np.array((s * 0.800, 0.095, 0.13)), np.array((s, -0.06, 0.05))
        parts.append(disc(f"Plate{s}", tuple(at - out * 0.03), tuple(out), 0.455, [(1, -0.06), (0.98, 0.005), (0.80, 0.015), (0, 0.025)], A.CU_DEEP, 16, back=True, relief=lambda c: 0.5 * A.beaten(c, 3)))
        parts.append(spiral_disc(f"Spiral{s}", at + out * 0.040, out, 0.405, A.CU, 2.6, 0.060, 0.035, hand=s))
        parts.append(disc(f"Heart{s}", tuple(at + out * 0.095), tuple(out), 0.085, [(1, -0.05), (0.8, 0.025), (0, 0.045)], A.WIRE, 8))
        parts.append(roll(f"Chain{s}", [tuple(at + out * 0.05 + (0, -0.24, 0.32)), tuple(skin(s * 38, 0.285, 0.040)), tuple(skin(s * 2, 0.235, 0.020))], 0.020, A.WIRE, us=9, sides=4, relief=lambda c: 0.010 * np.abs(np.sin(c.y * 60))))
        for i, z in enumerate((-0.42, -0.56)):  # two coins swing under each spiral
            parts.append(disc(f"Drop{s}{i}", tuple(at + out * 0.03 + (0, -0.10 + 0.20 * i, z + 0.10 * i)), tuple(out), 0.070, [(1, -0.012), (0.85, 0.014), (0.5, 0.006), (0, 0.014)], A.WIRE, 8))
    for i, th in enumerate((-36, -18, 0, 18, 36)):
        parts.append(disc(f"Coin{i}", tuple(skin(th, 0.215 + 0.0011 * abs(th), 0.018)), tuple(skin(th, 0, 1) * (1, 1, 0) - (0, SNUG[1], 0)), 0.062 if th else 0.082, [(1, -0.012), (0.85, 0.014), (0.5, 0.006), (0, 0.014)], A.WIRE, 8))
    parts.append(disc("Gem", tuple(skin(0, 0.215, 0.030)), (0, -1, 0), 0.040, [(1, 0), (0.7, 0.025), (0, 0.035)], A.GEM, 8))
    return parts


# ===================================================================================== Iron: a village smith
def iron_helm():
    """Her face shield stands pushed up over a red headscarf: one bent sheet with a sight slit, on two great rivets."""
    folds = lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 6 + c.v * 1.8)) ** 0.7 * smooth(1.0, 0.6, c.v) + 0.01 * (K.noise3(c.P, 3, 4) - 0.5)
    parts = [Y.cap("Kerchief", L.KERCHIEF, rows=[(0.24, 0.755, 0.702), (0.42, 0.745, 0.692), (0.56, 0.670, 0.632), (0.665, 0.480, 0.460), (0.710, 0.004, 0.004)], deep=0.10, relief=folds)]
    lift = math.radians(-68)
    pivot = np.array((0, 0.26, 0.24))

    def up(p):  # turned up about the rivets
        q = p - pivot
        y, z = q[..., 1], q[..., 2]
        return np.stack([p[..., 0], pivot[1] + y * math.cos(lift) - z * math.sin(lift), pivot[2] + y * math.sin(lift) + z * math.cos(lift)], -1)

    def sheet(c):
        c.slit = K.sdf(c.x, c.y, [(-0.40, 0.43), (0.40, 0.43), (0.40, 0.53), (-0.40, 0.53)])
        frame = ridge(c.slit - 0.035, 0.035, 0.022)
        bars = smooth(0.012, 0.006, np.abs(np.abs(c.x) - 0.12)) * (c.slit < 0)
        return R.struck(c, 3, 1.1) + border(c, 0.036, 0.024, 0.016)[0] + frame - 0.035 * smooth(0.004, -0.004, c.slit) + 0.03 * bars + R.headed(c.x, c.y, [(s * x, y) for s in (-1, 1) for x, y in ((0.10, 0.10), (0.30, 0.13), (0.50, 0.22), (0.66, 0.40), (0.66, 0.60))])
    rows = [(-0.40, 0.690, 0.640), (-0.18, 0.780, 0.720), (0.06, 0.830, 0.765), (0.32, 0.840, 0.775)]
    chin = lambda th: 0.30 * (np.clip(near(th, 0) / 93, 0, 1)) ** 2.6 * 1.3
    shield = limb("Shield", rows, (-93, 93), 2.6, us=15, vs=[0, 0.2, 0.4, 0.6, 0.8, 1], tone=L.IR, at=(0, 0.21), rims="btlr", back=True, thick=0.055, low=chin, relief=sheet, layers=lambda c, h: [(smooth(0.004, -0.004, c.slit), A.BLACK), (0.5 * smooth(0.5, 1.0, K.noise3(c.P, 2.2, 8)), R.SOOT)])
    shield.moves.append(up)
    parts.append(shield)
    # the strap that carries it lies on the brow
    parts.append(limb("Strap", [(0.205, 0.772, 0.718), (0.265, 0.782, 0.728), (0.325, 0.772, 0.718)], FULL, 2.2, us=17, vs=3, tone=A.HIDE, at=SNUG, rims="bt", back=True, thick=0.035, low=Y.nape(0.10), high=Y.nape(0.10), relief=lambda c: 0.012 * R.punched(c.x, c.y - c.height / 2, 0.10, 0.04)))
    for s in (-1, 1):
        at = (s * 0.845, 0.26, 0.24)
        parts.append(disc(f"Hinge{s}", at, (s, 0, 0), 0.165, [(1, -0.06), (0.95, 0.03), (0.6, 0.045), (0.45, 0.02), (0, 0.02)], L.IR, 10, relief=lambda c: 0.6 * R.struck(c, 5)))
        parts.append(disc(f"Pin{s}", (s * 0.865, 0.26, 0.24), (s, 0, 0), 0.075, [(1, -0.02), (0.8, 0.05), (0, 0.075)], L.IR, 6))
        parts.append(shard(f"Tail{s}", (s * 0.03, 0.80, 0.16), (s * 0.26, 0.96, -0.30 - 0.06 * s), 0.22, L.KERCHIEF, (0, 1, 0.2), thick=0.035, belly=0.72, curl=0.03, blunt=0.6, back=True, rims="btlr", relief=lambda c: 0.012 * np.sin(c.x * 40)))
    parts.append(disc("Knot", (0, 0.835, 0.17), (0, 1, 0.1), 0.105, [(1, -0.06), (0.8, 0.05), (0, 0.08)], L.KERCHIEF, 8, relief=lambda c: 0.02 * np.abs(np.sin(c.u * 19))))
    return parts


# ===================================================================================== Cold Iron: a sentinel of the snow line
def coldiron_helm():
    """A broad fur hat with ear flaps under a faceted iron crown, slit snow goggles pushed up on the fur."""
    COLD, SNOW = R.COLD, R.SNOW
    rows = [(0.36, 0.720, 0.650), (0.58, 0.742, 0.668), (0.84, 0.540, 0.515), (1.06, 0.250, 0.240), (1.15, 0.004, 0.004)]
    parts = [L.I.cut(limb("Crown", rows, FULL, 2.4, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], tone=COLD, at=SNUG, rims="", relief=lambda c: 0.004 * (K.noise3(c.P, 5, 2) - 0.5),
                          layers=lambda c, h: [(0.9 * np.maximum.reduce([R.fern(((c.u * 8 + 0.5) % 1 - 0.5) * c.width / 8, c.y, (0, 0.16), (0, 0.62), 0.7)]), R.FROST)]))]
    parts.append(R.fur("Fur", [(0.18, 0.735, 0.680), (0.21, 0.775, 0.700), (0.34, 0.810, 0.715), (0.50, 0.810, 0.715), (0.60, 0.770, 0.690), (0.66, 0.620, 0.580)], 5, 0.05, n=2.3, at=SNUG, bulge=lambda th, z: -0.030 * smooth(62, 44, near(th, 0)) * smooth(0.22, 0.32, z)))
    for s in (-1, 1):
        flap = lambda name, out, tall, half, tone, **kw: limb(name, [(0.26, 0.760 + out, 0.710 + out), (0.0, 0.770 + out, 0.718 + out), (-0.30, 0.780 + out, 0.725 + out), (-0.30 - tall, 0.800 + out, 0.745 + out)], (s * 97 - half, s * 97 + half), 2.3, tone=tone, at=SNUG, back=True, rims="btlr", sides=lambda v: half * 0.62 * smooth(0.62, 1.0, v) ** 1.5, **kw)
        parts.append(flap(f"Flap{s}", 0.0, 0.30, 36, SNOW, us=7, vs=[0, 0.25, 0.5, 0.75, 0.9, 1], thick=0.06, flip=True, **R.SOFT))
        parts.append(L.I.cut(flap(f"Cheek{s}", 0.085, 0.19, 25, COLD, us=3, vs=[0, 0.45, 0.8, 1], thick=0.04, flip=True, relief=lambda c: border(c, 0.03, 0.02, 0.012)[0], layers=lambda c, h: [(0.95 * R.fern(c.x, c.y, (0, 0.08), (0, 0.60), 0.6), R.FROST)])))

    def goggles(c):
        a = np.abs(c.x)
        lens = K.sdf(a, c.y, [(0.075, 0.105), (0.16, 0.045), (0.40, 0.045), (0.50, 0.13), (0.42, 0.225), (0.15, 0.235), (0.075, 0.18)])
        c.slit = np.maximum(np.abs(c.y - 0.140 - 0.03 * (a - 0.27)) - 0.020, np.abs(a - 0.285) - 0.155)
        return 0.040 * smooth(0.012, -0.012, lens) - 0.045 * smooth(0.005, -0.005, c.slit) + ridge(lens - 0.012, 0.018, 0.014) + border(c, 0.02, 0.014, 0.008)[0]
    nose = lambda th: 0.085 * np.clip(1 - near(th, 0) / 9, 0, 1)
    parts.append(limb("Goggles", [(0.275, 0.826, 0.726), (0.42, 0.844, 0.744), (0.61, 0.806, 0.712)], (-47, 47), 2.3, us=13, vs=4, tone=R.COLD_DEEP, at=SNUG, rims="btlr", back=True, thick=0.06, low=nose, relief=goggles, layers=lambda c, h: [(smooth(0.005, -0.005, c.slit), A.BLACK)]))
    parts.append(limb("Strap", [(0.38, 0.856, 0.758), (0.49, 0.856, 0.758)], (46, 314), 2.3, us=13, vs=2, tone=A.HIDE, at=SNUG, rims="bt", thick=0.03))
    parts += [disc("GemRim", tuple(skin(0, 0.665, 0.105)), (0, -1, 0.35), 0.085, [(1, -0.05), (0.95, 0.03), (0.7, 0.03), (0, 0.0)], COLD, 6), disc("Gem", tuple(skin(0, 0.665, 0.115)), (0, -1, 0.35), 0.058, [(1, 0), (0.7, 0.03), (0, 0.045)], A.GEM, 6)]
    return parts


# ===================================================================================== Crimson: a duellist
def crimson_helm():
    """A fencer's mask: folds of the pour run from the bridge of the nose over and under the eyes, sweep back over the temples and close round the ponytail."""
    lit = replace(C.CR, base="#93282E")
    grain = lambda c: C.lip(c, "lr", 0.010) + 0.014 * np.abs(np.sin(c.u * math.pi * 2)) ** 0.8
    line_ = lambda c, h: [(0.8 * smooth(0.010, 0.004, np.abs(c.es - 0.052)), R.CR_INK)]
    parts = []
    for s in (-1, 1):
        fold = lambda name, path, tone, swell=0.035, **kw: parts.append(ribbon(f"{name}{s}", [(s * a, z, o, w) for a, z, o, w in path], tone, us=5, count=11, swell=swell, thick=0.04, relief=grain, layers=line_, **kw))
        fold("Under", [(3, 0.02, 0.022, 0.08), (18, -0.150, 0.0, 0.12), (40, -0.175, -0.055, 0.15), (68, 0.03, -0.060, 0.20), (120, 0.24, -0.015, 0.17), (166, 0.44, 0.0, 0.06)], C.CR)
        fold("Brow", [(0, 0.12, 0.025, 0.12), (16, 0.245, 0.010, 0.12), (40, 0.285, -0.030, 0.15), (70, 0.225, -0.030, 0.24), (118, 0.40, 0.005, 0.20), (166, 0.53, 0.010, 0.06)], lit)
        fold("High", [(2, 0.27, 0.03, 0.10), (18, 0.38, 0.020, 0.15), (44, 0.44, 0.005, 0.19), (84, 0.46, 0.010, 0.20), (128, 0.54, 0.030, 0.14), (164, 0.58, 0.040, 0.05)], C.CR)
        # the crests of the folds run past the temples and lift free
        for i, (root, tip, w) in enumerate((((0.67, -0.06, 0.27), (1.02, 0.84, 0.44), 0.29), ((0.67, 0.00, 0.10), (0.96, 0.72, 0.13), 0.23), ((0.62, -0.06, 0.43), (0.94, 0.82, 0.76), 0.26))):
            parts.append(shard(f"Crest{s}{i}", (s * root[0], *root[1:]), (s * tip[0], *tip[1:]), w, (lit, C.CR, C.CR)[i], (s, -0.1, 0.35), thick=0.05, belly=0.30, curl=0.06, us=5, vs=(0, 0.2, 0.45, 0.75, 1), rims="btlr", back=True, relief=grain, layers=line_))
    parts.append(shard("Nose", (0, -0.640, 0.24), (0, -0.665, -0.13), 0.15, lit, (0, -1, 0), thick=0.05, belly=0.35, us=3, vs=(0, 0.3, 0.7, 1), blunt=0.35, rims="btlr"))
    parts.append(disc("Gem", tuple(skin(0, 0.265, 0.075)), (0, -1, 0.1), 0.066, [(1, -0.03), (0.75, 0.035), (0, 0.055)], A.GEM, 8, edge=lambda a: 1 + 0.45 * np.clip(np.cos(np.radians(a)), 0, 1) ** 4))
    return parts


# ===================================================================================== Silver: she keeps the night watch
def silver_helm():
    """A deep hood of star cloth that runs out over the collar, its edge a wide silver rim on which the moon grows to full over the brow and wanes again."""
    rows = [(-0.66, 0.930, 0.900), (-0.40, 0.830, 0.780), (-0.10, 0.790, 0.735), (0.24, 0.780, 0.712), (0.50, 0.735, 0.690), (0.78, 0.560, 0.550), (1.06, 0.290, 0.290), (1.36, 0.110, 0.110), (1.46, 0.004, 0.004)]
    half = 52

    def stars(c, h):
        out, th, z = np.zeros_like(c.x), np.degrees(np.arctan2(c.P[..., 0], -(c.P[..., 1] - SNUG[1]))), c.P[..., 2]
        for i, (level, count, r) in enumerate(((-0.52, 18, 0.055), (-0.34, 18, 0.035), (-0.16, 16, 0.060), (0.04, 16, 0.036), (0.22, 14, 0.058), (0.40, 14, 0.036), (0.55, 10, 0.055), (0.70, 7, 0.036))):
            p = ((th / 360 * count + 0.5 * (i % 2)) % 1 - 0.5) * 2 * math.pi / count * np.hypot(c.P[..., 0], c.P[..., 1] - SNUG[1])
            out = np.maximum(out, smooth(1.0, 0.9, (np.abs(p) / r) ** 0.55 + (np.abs(z - level) / r) ** 0.55))
        return [(out * smooth(0.80, 0.74, c.v), Q.SI)]

    def back(p):  # the crown leans back into a soft point
        k = np.clip((p[..., 2] - 0.50) / 0.96, 0, 1)
        return p + np.stack([0.62 * k ** 2.2, 0.52 * k ** 1.6, -0.32 * k ** 3], -1)
    hood = limb("Hood", rows, FULL, 2.3, us=mouth(half), vs=[0, 0.12, 0.24, 0.36, 0.47, 0.57, 0.67, 0.77, 0.87, 0.95, 1], tone=Q.NIGHT, at=SNUG, rims="b", back=True, thick=0.04, low=opened(half, 0.29, -0.66, 0.30),
                bulge=lambda th, z: 0.030 * np.sin(np.radians(th) * 11) * smooth(-0.15, -0.60, z) - 0.024 * smooth(48, 20, near(th, 0)) * np.exp(-((z - 0.32) / 0.11) ** 2), relief=lambda c: 0.010 * (K.noise3(c.P, 3, 4) - 0.5) + 0.020 * np.abs(np.sin((c.P[..., 1] * 0.9 - c.P[..., 2] * 0.5 + 0.5 * np.abs(c.P[..., 0])) * 8)) ** 0.8 * smooth(-0.2, 0.3, c.P[..., 1]), layers=stars)
    def close(p):  # the opening draws in along the cheeks toward the chin, as the face does
        k = 0.20 * smooth(0.12, -0.62, p[..., 2]) * smooth(0.10, -0.25, p[..., 1])
        return p * np.stack([1 - k, 1 + 0 * k, 1 + 0 * k], -1)
    path = [tuple(close(np.array(q))) for q in rim_path(hood, half, 0.004)]
    hood.moves += [close, back]
    parts = [hood]
    # the rim: a flat silver band standing round the opening
    pts = np.array(path)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    f = PchipInterpolator(t / t[-1], pts)

    def band(u, v):
        p, along = f(v), f(np.clip(v + 0.02, 0, 1)) - f(np.clip(v - 0.02, 0, 1))
        out = (p - np.array([0, SNUG[1], 0])) * (1, 1, 0)
        out /= np.linalg.norm(out, axis=-1, keepdims=True)
        side = np.cross(along, out)
        side /= np.linalg.norm(side, axis=-1, keepdims=True) + 1e-9
        s = 2 * u - 1
        return p - side * (0.060 + s * 0.108)[..., None] + out * (0.014 - 0.012 * s * s)[..., None]
    parts.append(K.surface("Rim", band, 4, 27, Q.SI, thick=0.035, rims="btlr", back=True, flip=True, relief=lambda c: C.lip(c, "lr", 0.010), layers=lambda c, h: [(0.9 * smooth(0.008, 0.004, np.abs(c.es - 0.036)), Q.NIELLO)]))
    for i, v in enumerate((0.5, 0.405, 0.595, 0.32, 0.68, 0.235, 0.765)):
        p = band(np.array(0.5), np.array(v))
        out = (p - np.array([0, SNUG[1], 0])) * (1, 1, 0) + (0, 0, 0.02)
        out /= np.linalg.norm(out)
        r = (0.135, 0.092, 0.092, 0.084, 0.084, 0.078, 0.078)[i]
        bite, way = (9, 1.60, 1.60, 1.15, 1.15, 0.72, 0.72)[i], 1 if v < 0.5 else -1
        lit = lambda c, h, r=r, bite=bite, way=way: [((bite < 9) * smooth(0.004, -0.004, np.hypot(np.sin(2 * math.pi * c.u) * (1 - c.v) * r + way * bite * r, np.cos(2 * math.pi * c.u) * (1 - c.v) * r) - r * 0.95), Q.NIELLO)]
        parts.append(disc(f"Moon{i}", tuple(p + out * 0.022), tuple(out), r, [(1, -0.02), (0.94, 0.012), (0.5, 0.018), (0, 0.020)], replace(Q.SI, base="#E6EAF0"), 12, layers=lit))
    parts.append(disc("Gem", tuple(band(np.array(0.5), np.array(0.5)) + (0, -0.036, 0)), (0, -1, 0.02), 0.055, [(1, 0), (0.7, 0.014), (0, 0.020)], A.GEM, 8))
    return parts


# ===================================================================================== Gold: a temple champion
def gold_helm():
    """The sun stands behind her head: a ribbed gold disc with long rays; a slim diadem holds it and long strings of beads fall beside the face."""
    centre = np.array((0, 0.36, 0.22))
    arc = 122
    parts = []

    def sun(face, y):
        def base(u, v):
            a, r = np.radians(arc * (2 * u - 1)), 0.52 + 0.46 * v
            return centre + np.stack([r * np.sin(a), y + 0.05 * v, r * np.cos(a)], -1)

        def rays(c):
            k = np.abs((c.u * 34) % 1 - 0.5) * 2
            c.ink = smooth(0.30, 0.18, k) * smooth(0.10, 0.16, c.v) * smooth(0.80, 0.74, c.v)
            return -0.018 * c.ink + N.beads(c.u * 2 * math.radians(arc) * 0.92, (c.v - 0.885) * 0.46, 0.062, 0.024) + 0.018 * smooth(0.96, 1.0, c.v)
        return K.surface(face, base, 21, [0, 0.4, 0.8, 1], Q.GO, relief=rays, layers=lambda c, h: [(c.ink, R.LAPIS)], thick=0.05, rims="btlr", back=True)
    parts.append(sun("Sun", 0.0))
    # five rays over the crown and five at each side; the two openings between them let a tiefling's horns through
    for i, turn in enumerate((-114, -101, -88, -75, -62, -24, -12, 0, 12, 24, 62, 75, 88, 101, 114)):
        a = math.radians(turn)
        way, long = np.array((math.sin(a), 0.03, math.cos(a))), i % 5 % 2 == 0
        root, tip = centre + way * 0.96 + (0, 0.04, 0), centre + way * (1.46 if long else 1.20) + (0, 0.06, 0)
        parts.append(shard(f"Ray{i}", tuple(root), tuple(tip), 0.165 if long else 0.150, Q.GO if long else replace(Q.GO, base="#B98A30"), (0, -1, 0.02), thick=0.045, belly=0.10, us=3, vs=(0, 0.12, 0.6, 1), rims="btlr", back=True, relief=lambda c: 0.022 * np.clip(1 - np.abs(c.u - 0.5) * 2, 0, 1)))
    for s in (-1, 1):  # a bead in each opening
        parts.append(disc(f"Opening{s}", tuple(centre + (s * 0.965 * math.sin(math.radians(43)), -0.02, 0.965 * math.cos(math.radians(43)))), (0, -1, 0.02), 0.080, [(1, -0.03), (0.92, 0.035), (0.66, 0.040), (0.55, 0.020), (0, 0.055)], Q.GO, 12, layers=lambda c, h: [(smooth(0.50, 0.60, c.v), R.LAPIS)]))
    peak = lambda th: 0.17 * np.clip(1 - near(th, 0) / 34, 0, 1) ** 1.3
    parts.append(limb("Diadem", [(0.235, 0.775, 0.718), (0.285, 0.790, 0.732), (0.335, 0.778, 0.722)], (-106, 106), 2.2, us=[-106, -80, -56, -34, -17, 0, 17, 34, 56, 80, 106], vs=3, tone=Q.GO, at=SNUG, rims="btlr", back=True, thick=0.04, high=peak, relief=lambda c: N.beads(c.x, c.eb - 0.030, 0.055, 0.020) + border(c, 0.014, 0.012, 0.010, "t")[0]))
    parts += [disc("GemRim", tuple(skin(0, 0.345, 0.035)), (0, -1, 0.05), 0.100, [(1, -0.02), (0.98, 0.03), (0.72, 0.035), (0, 0.0)], Q.GO, 12), disc("Gem", tuple(skin(0, 0.345, 0.045)), (0, -1, 0.05), 0.070, [(1, 0.0), (0.75, 0.035), (0, 0.05)], A.GEM, 10)]
    for s in (-1, 1):
        at = skin(s * 80, 0.27, 0.05)
        parts.append(Q.star(f"Temple{s}", tuple(at), (s, -0.25, 0), 0.170, Q.GO))
        for i, (dy, long) in enumerate(((-0.10, 0.62), (-0.01, 0.78), (0.08, 0.62))):
            top = at + (s * 0.02, dy, -0.06)
            parts.append(roll(f"Beads{s}{i}", [tuple(top), tuple(top + (s * 0.05, -0.01, -long * 0.5)), tuple(top + (s * 0.07, -0.01, -long))], lambda u, n=round(long / 0.075): 0.010 + 0.030 * np.abs(np.sin(np.pi * n * np.asarray(u))), Q.GO, us=2 * round(long / 0.075) + 1, sides=5, layers=lambda c, h, n=round(long / 0.075): [((np.floor(c.v * n) % 3 == 1) * 1.0, R.LAPIS)]))
    return parts


# ===================================================================================== Platinum: an officer of the court
def platinum_helm():
    """A slim smooth helm worn a little to one side, one very long plume from its left, the pearl net falling on the right."""
    rows = [(0.250, 0.778, 0.722), (0.38, 0.780, 0.724), (0.55, 0.710, 0.665), (0.67, 0.530, 0.505), (0.735, 0.270, 0.265), (0.750, 0.004, 0.004)]
    def foot(th):  # high over the brow, short on her left, long over the right ear
        return 0.05 * np.clip(1 - near(th, 0) / 22, 0, 1) - 0.42 * smooth(40, 74, near(th, 0)) * smooth(142, 106, near(th, 0)) * (np.asarray(th) < 0) - 0.17 * smooth(30, 80, near(th, 0)) * (np.asarray(th) > 0) - 0.12 * smooth(120, 165, near(th, 180) * 0 + near(th, 0)) * (np.asarray(th) < 0)
    stripes = lambda c, h: [(np.maximum(smooth(0.010, 0.005, np.abs(c.eb - 0.125)), smooth(0.011, 0.006, np.abs(np.abs(c.P[..., 0]) - 0.075)) * smooth(0.13, 0.15, c.eb)), Q.PL_LINE), (0.8 * getattr(c, "ink", 0 * c.x), Q.PL_LINE)]

    def edge(c):
        h = N.lattice(c, 0.085, 0.016, "b") * smooth(0.115, 0.105, c.eb)
        c.ink = c.ink * smooth(0.112, 0.100, c.eb)
        return h + 0.050 * np.exp(-(c.P[..., 0] / 0.050) ** 2) * smooth(0.10, 0.20, c.eb) + border(c, 0.014, 0.012, 0.012, "b")[0]
    helm = [limb("Helm", rows, FULL, 2.2, us=25, vs=[0, 0.16, 0.32, 0.50, 0.68, 0.85, 1], tone=Q.PL, at=SNUG, rims="b", back=True, thick=0.045, low=foot, relief=edge, layers=stripes)]

    # the net: real cords with a pearl at every knot, open between them
    sheet = limb("Net", [(0.10, 0.800, 0.745), (-0.10, 0.835, 0.790), (-0.36, 0.865, 0.840), (-0.62, 0.905, 0.895)], (-170, -66), 2.3, us=15, vs=5, at=SNUG, tone=Q.PL_RIM)
    knots = lambda i, j: tuple(np.ravel(sheet.base(np.array([[np.clip(i / 9 + 0.10 * (j / 5) * (1 - 2 * i / 9), 0, 1)]]), np.array([[1 - j / 5]]))) + np.array((0, 0, 0.16 * (i / 9) * (j / 5))))
    for way in (1, -1):
        for start in range(-5, 10) if way == 1 else range(0, 15):
            run = [(start + way * j, j) for j in range(6) if 0 <= start + way * j <= 9]
            if len(run) > 1:
                helm.append(roll(f"Cord{way}{start}", [knots(*k) for k in run], 0.011, Q.PL_RIM, us=len(run), sides=3))
    for i in range(0, 10):
        helm += [disc(f"Pearl{i}{j}", knots(i, j), tuple(np.array(knots(i, j)) - (0, SNUG[1], knots(i, j)[2])), 0.026, [(1, -0.010), (0.7, 0.014), (0, 0.022)], Q.PL_RIM, 5) for j in range(1 + i % 2, 6, 2)]
    helm.append(roll("Hem", [knots(i, 5) for i in range(10)], 0.020, Q.PL_RIM, us=10, sides=4, relief=lambda c: 0.008 * np.abs(np.sin(c.y * 40))))
    helm.append(disc("Clasp", (0.775, 0.360, 0.330), (1, 0.28, 0.1), 0.150, [(1, -0.03), (0.95, 0.03), (0.72, 0.035), (0.64, 0.012), (0, 0.012)], Q.PL_RIM, 14))
    helm.append(disc("ClaspGem", (0.790, 0.365, 0.330), (1, 0.28, 0.1), 0.088, [(1, 0), (0.7, 0.03), (0, 0.045)], A.GEM, 8))
    pale, plum = replace(N.IVORY, base="#E9E2E4"), replace(N.PLUM, base="#6B4672", light="#B48EBC")
    root = np.array((0.775, 0.390, 0.40))  # behind the ear, where a Vanir's branches leave it free
    for i, (tone, pts, wide) in enumerate(((plum, ((0, 0, 0), (0.05, 0.16, 0.52), (0.04, 0.62, 0.86), (0.02, 1.16, 0.70), (0.0, 1.46, 0.10), (-0.02, 1.42, -0.62)), 0.42),
                                           (pale, ((0.05, -0.02, 0), (0.12, 0.10, 0.40), (0.14, 0.48, 0.66), (0.12, 0.94, 0.50), (0.10, 1.20, 0.02), (0.08, 1.20, -0.40)), 0.33),
                                           (plum, ((0.08, -0.03, -0.02), (0.17, 0.10, 0.24), (0.20, 0.40, 0.40), (0.18, 0.72, 0.22), (0.16, 0.90, -0.14)), 0.24))):
        helm.append(feather(f"Plume{i}", [tuple(root + np.array(p) * (1, 0.86, 1)) for p in pts], wide, tone, (1, -0.75, 0.25), us=5, count=12, light=pale if tone is plum else None, dark=None))
    helm.append(disc("Gem", tuple(skin(0, 0.365, 0.035)), (0, -1, 0.05), 0.062, [(1, -0.02), (0.7, 0.03), (0, 0.045)], A.GEM, 8, edge=lambda a: 1 + 0.35 * np.abs(np.cos(np.radians(a)))))
    a, mid = math.radians(12), np.array((0, 0, 0.28))

    def tilt(p):
        q = p - mid
        return mid + np.stack([q[..., 0] * math.cos(a) - q[..., 2] * math.sin(a), q[..., 1], q[..., 0] * math.sin(a) + q[..., 2] * math.cos(a)], -1)
    for part in helm:
        part.moves.append(tilt)
    return helm


# ===================================================================================== Obsidian: a walker of the glass desert
def obsidian_helm(tusks=False):
    """A thick wound head cloth, a veil under the eyes and a crest of black glass splinters over the left temple. The veil is closed; only wearers with tusks get the slits."""
    parts = [Y.cap("Wrap", Q.WRAP, rows=[(0.24, 0.755, 0.702), (0.42, 0.760, 0.710), (0.62, 0.690, 0.655), (0.80, 0.460, 0.445), (0.88, 0.004, 0.004)], relief=lambda c: 0.02 * (K.noise3(c.P, 3, 4) - 0.5))]
    fold = lambda c: 0.014 * np.abs(np.sin((c.u - 0.5) * 7 + 0.8 * np.sin(c.v * 11)))
    for i, (s, z0, z1, off, w) in enumerate(((1, 0.20, 0.45, -0.020, 0.25), (-1, 0.27, 0.45, -0.005, 0.25), (1, 0.44, 0.58, 0.0, 0.25))):  # wound round and round, crossing over the brow
        parts.append(ribbon(f"Wind{i}", [(s * t, z0 + (z1 - z0) * (0.5 - 0.5 * math.cos(math.radians(t + 180))), off - (0.06 if abs(t) > 180 else 0.0), w) for t in (-190, -135, -90, -45, 0, 45, 90, 135, 190)], Q.WRAP, us=6, count=17, swell=0.050, back=False, rims="", relief=fold))
    def slits(c):  # two stitched slits where an orc's tusks come through
        x, z = np.abs(c.P[..., 0]) - 0.275, c.P[..., 2] + 0.395
        along, off = 0.77 * x + 0.64 * z, np.abs(-0.64 * x + 0.77 * z)
        c.cut = smooth(1.05, 0.85, np.hypot(along / 0.115, off / 0.040))
        c.sewn = smooth(0.010, 0.005, np.abs(np.hypot(along / 0.150, off / 0.072) - 1) * 0.08) * (np.abs((np.arctan2(off, along) * 4) % 1 - 0.5) < 0.30)

    def veil(c):
        if tusks:
            slits(c)
        else:
            c.cut = c.sewn = 0 * c.x
        return 0.022 * np.abs(np.sin(c.P[..., 0] * 7 + c.y * 5)) ** 0.7 + 0.010 * smooth(0.03, 0.02, c.et) - 0.020 * c.cut + 0.008 * c.sewn
    parts.append(limb("Veil", [(-0.70, 0.815, 0.785), (-0.46, 0.765, 0.735), (-0.18, 0.690, 0.665), (-0.02, 0.690, 0.660)], (-82, 82), 2.1, us=17, vs=5, tone=replace(Q.WRAP, base="#4A4456"), at=(0, 0.045), rims="btlr", back=True, thick=0.03, high=lambda th: -0.045 * np.clip(1 - near(th, 0) / 80, 0, 1) + 0.20 * smooth(48, 80, near(th, 0)) - 0.02, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 45, 0, 1),
                      bulge=lambda th, z: 0.025 * np.cos(np.radians(th) * 11) * smooth(-0.2, -0.65, z), relief=veil, layers=lambda c, h: [(c.cut, A.BLACK), (0.9 * c.sewn, A.CORD), (0.85 * smooth(0.014, 0.007, np.abs(c.et - 0.050)), A.CORD), (0.85 * smooth(0.010, 0.005, np.abs(c.eb - 0.07)), A.CORD)]))
    parts.append(Y.circlet("Cord", A.SOOT, z=0.250, tall=0.080, out=0.004, relief=lambda c: 0.026 * np.abs(np.sin((c.x + c.y * 0.9) * 34)), layers=lambda c, h: [(0.95 + 0 * c.x, A.CORD)]))
    for i, (th, long, wide, lean) in enumerate(((50, 0.60, 0.32, 0.06), (66, 0.98, 0.37, 0.14), (84, 1.18, 0.41, 0.20), (103, 0.84, 0.37, 0.22), (121, 0.52, 0.32, 0.20))):
        root = skin(th, 0.29, 0.045)
        tip = root + np.array((lean, 0.20 + 0.10 * long, long)) - (root - (0, SNUG[1], root[2])) * 0.10
        mid = (root * 0.55 + tip * 0.45) + (root - (0, SNUG[1], root[2])) * 0.05
        spire = roll(f"Splinter{i}", [tuple(root - (0, 0, 0.06)), tuple(root * 0.8 + tip * 0.2), tuple(mid), tuple(tip)], lambda u, w=wide: w * np.interp(np.asarray(u), [0, 0.22, 0.5, 1], [0.26, 0.46, 0.40, 0.02]), A.OB, us=[0, 0.22, 0.5, 1], sides=5, relief=lambda c, n=i: 0.010 * (K.noise3(c.P, 5, n) - 0.5),
                     layers=lambda c, h: [(0.85 * smooth(0.020, 0.006, np.minimum((c.u * 5) % 1, 1 - (c.u * 5) % 1) * 0.12), A.LIP), (0.7 * smooth(0.80, 1.0, c.v), A.CHIP)])
        parts.append(L.I.cut(spire))
    parts += [disc("GemRim", tuple(skin(0, 0.250, 0.030)), (0, -1, 0.05), 0.085, [(1, -0.04), (1, 0.03), (0.72, 0.035), (0, 0.0)], A.SOOT, 8), disc("Gem", tuple(skin(0, 0.250, 0.040)), (0, -1, 0.05), 0.060, [(1, 0), (0.7, 0.035), (0, 0.05)], A.GEM, 6)]
    return parts


# ===================================================================================== Adamantine: a champion of the dwarven halls
def adamantine_helm():
    """A helm like the gate of a hall: two square posts, a lintel with the clan band, a stepped gable with the keystone; the braids run through heavy rings."""
    half = 47
    def posts(c):  # a sunk square field on each side and a smaller one inside it
        th, z = near(np.degrees(np.arctan2(c.P[..., 0], -(c.P[..., 1] - SNUG[1]))), 90), c.P[..., 2]
        box = lambda side, tall: np.maximum(th / 57.3 * 0.8 - side, np.abs(z + 0.13) - tall)
        behind = near(np.degrees(np.arctan2(c.P[..., 0], -(c.P[..., 1] - SNUG[1]))), 180)
        th = np.where(behind < 45, behind, th)
        c.inlay = smooth(0.012, 0.006, np.abs(box(0.40, 0.20))) + smooth(0.010, 0.005, np.abs(box(0.22, 0.09)))
        return C.ground(c, 0.045, 0.018, "b") - 0.022 * smooth(0.008, -0.008, box(0.46, 0.26)) + 0.008 * c.inlay
    wall = limb("Wall", [(-0.50, 0.800, 0.700), (0.0, 0.790, 0.690), (0.30, 0.790, 0.690)], (half, 360 - half), 5.0, at=SNUG, back=True, us=[half, 52, 90, 135, 180, 225, 270, 308, 360 - half], tone=D.AD, rims="blr", thick=0.05, relief=posts, layers=lambda c, h: [(c.inlay, D.BRONZE)])
    parts = [wall]
    # each course of the gable stands back from the one below it
    courses = (((0.25, 0.50), 0.980, 0.735, 0), ((0.48, 0.71), 0.740, 0.610, 1), ((0.69, 0.92), 0.500, 0.470, 0), ((0.90, 1.10), 0.270, 0.300, 1))
    for i, ((z0, z1), a, b, key_) in enumerate(courses):
        rows = [(z0, a, b), (z1 - 0.04, a, b), (z1, a - 0.04, b - 0.04), (z1 + 0.003, 0.24 if i < 3 else 0.004, 0.24 if i < 3 else 0.004)]
        kw = D.band((z0 + z1) / 2 - 0.02, 0.12, 0.25) if i == 0 else dict(relief=lambda c: C.ground(c, 0.03, 0.010, "b"))
        parts.append(limb(f"Course{i}", rows, FULL, 5.0, us=[-180, -135, -90, -45, 0, 45, 90, 135, 180], tone=D.KEY if key_ else D.AD, at=SNUG, rims="b", back=i == 0, thick=0.05, **kw))
    for s in (-1, 1):  # the posts of the gate stand before the cheeks, bronze shod
        at = (s * 0.545, 0, 0)
        parts.append(panel_block(f"Post{s}", at, [(-0.56, 0.115), (0.27, 0.115)], -0.615, 0.22, D.KEY))
        parts.append(panel_block(f"Foot{s}", at, [(-0.62, 0.145), (-0.50, 0.145)], -0.640, 0.26, D.BRONZE))
        parts.append(panel_block(f"Head{s}", at, [(0.17, 0.140), (0.27, 0.150)], -0.640, 0.24, D.BRONZE))
        ring = [(s * 0.27 + 0.135 * math.cos(t), 0.900 + 0.135 * math.sin(t), -0.44 - 0.05 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 13)]
        parts.append(roll(f"Ring{s}", ring, 0.046, D.BRONZE, us=13, sides=6, closed=True))
        parts.append(disc(f"Mount{s}", (s * 0.27, 0.790, -0.400), (0, 1, 0), 0.115, [(1, -0.03), (0.95, 0.045), (0.6, 0.065), (0, 0.065)], D.BRONZE, 4, up=(1, 0, 1)))
    parts.append(K.panel("Keystone", (0, -0.665, 0), [(0.205, 0.10, 0.0), (0.24, 0.150, -0.012), (0.52, 0.175, -0.012), (0.55, 0.140, 0.105), (0.73, 0.140, 0.110), (0.76, 0.110, 0.245), (0.94, 0.110, 0.250), (0.97, 0.075, 0.415), (1.14, 0.070, 0.420)], D.KEY, us=2, bow=0.0, thick=0.10, rims="btlr", back=True, relief=lambda c: C.ground(c, 0.024, 0.010)))
    return parts + D.gem((0, -0.690, 0.370), (0, -1, 0), 0.070)


def panel_block(name, at, rows, y, deep, tone):
    """A square post: front and both sides in one bent sheet. rows = [(z, half width)]."""
    x, side = at[0], [0, 0.32, 0.36, 0.64, 0.68, 1]
    z0, z1 = rows[0][0], rows[-1][0]

    def base(u, v):
        px, py = np.interp(u, side, [-1, -1, -0.86, 0.86, 1, 1]), np.interp(u, side, [deep, 0.03, 0, 0, 0.03, deep])
        return np.stack([x + px * np.interp(v, [0, 1], [r[1] for r in rows]), y + py, z0 + (z1 - z0) * v], -1)
    return K.surface(name, base, side, 2, tone, rims="bt", thick=0.06, relief=lambda c: C.ground(c, 0.022, 0.010, "bt"))


# ===================================================================================== Mithral: a warden of the glades
def mithral_helm():
    """No cap: a crown of silver twigs wound round loose hair, shoots with young leaves standing from it, more leaves braided in behind."""
    parts = []
    dip = lambda th: 0.265 - 0.10 * smooth(100, 180, near(np.array(float(th)), 0)) + 0.0
    for k, (r, wave) in enumerate(((0.036, 0.0), (0.030, 2.1), (0.026, 4.2))):  # three twigs wound round each other
        ring = []
        for th in np.linspace(-180, 180, 31):
            a = math.radians(th) * 7 + wave
            ring.append(tuple(skin(th, dip(th) + 0.042 * math.sin(a), 0.018 + 0.032 * math.cos(a))))
        parts.append(roll(f"Twig{k}", ring, r, M.WIRE if k else M.MI, us=31, sides=5, closed=True, relief=lambda c: 0.008 * noise(c.x, c.y, 9, 3)))
    # shoots: tallest beside the temples, each with a bend, a point and leaves
    for i, (th, long, out) in enumerate(((13, 0.34, 0.02), (32, 0.56, 0.06), (52, 0.86, 0.14), (74, 0.66, 0.20), (98, 0.48, 0.22), (126, 0.34, 0.20))):
        for s in (-1, 1):
            root = skin(s * th, dip(th), 0.02)
            way = (root - (0, SNUG[1], root[2])) / np.linalg.norm((root - (0, SNUG[1], root[2])))
            at = lambda k: root + way * out * k ** 1.3 + np.array((0, 0.34 * k ** 1.5 * long, long * k)) + np.array((s * 0.035 * math.sin(k * 7 + i), 0, 0))
            parts.append(roll(f"Shoot{i}{s}", [tuple(at(k)) for k in (0, 0.25, 0.5, 0.75, 1)], lambda u: 0.042 * (1 - 0.86 * np.asarray(u)) + 0.002, M.MI, us=6, sides=5, relief=lambda c: 0.006 * noise(c.x, c.y, 9, 3)))
            for j, (k, side) in enumerate(((0.30, 1), (0.55, -1), (0.78, 1))[:2 if long < 0.5 else 3]):
                p = at(k)
                across = np.cross(way, (0, 0, 1)) * side
                size = 0.38 * (1 - 0.35 * k) * (0.75 + 0.4 * long)
                parts.append(M.blade(f"Leaf{i}{s}{j}", tuple(p), tuple(p + across * size * 0.62 + np.array((0, 0.06, size * 0.80)) + way * 0.05), size * 0.50, tuple(way + (0, 0, 0.2)), curl=0.03, thick=0.03, vs=(0, 0.35, 0.7, 1)))
    for s in (-1, 1):  # over the brow the leaves lie flat; behind the ears they hang into the hair
        parts.append(M.blade(f"Brow{s}", tuple(skin(s * 4, 0.25, 0.050)), tuple(skin(s * 34, 0.36, 0.060)), 0.16, tuple(skin(s * 18, 0, 1) - (0, SNUG[1], 0)), curl=0.0, vs=(0, 0.35, 0.7, 1), back=False))
        for j, (th, z, w) in enumerate(((112, 0.16, 0.17), (122, -0.06, 0.16), (114, -0.27, 0.14), (124, -0.46, 0.12))):
            p, q = skin(s * th, z, 0.10), skin(s * (th + (14 if j % 2 else -14)), z - 0.24, 0.15)
            parts.append(M.blade(f"Fall{s}{j}", tuple(p), tuple(q), w, tuple(p - (0, SNUG[1], z)), curl=0.03, thick=0.03, vs=(0, 0.35, 0.7, 1)))
        parts += M.berries(f"Bud{s}", [(tuple(skin(s * 40, 0.285, 0.095)), tuple(skin(s * 40, 0, 1) * (1, 1, 0))), (tuple(skin(s * 86, 0.265, 0.095)), (s, 0, 0))], 0.046)
    return parts + M.brooch(tuple(skin(0, 0.262, 0.060)), (0, -1, 0.05), 0.055)


# ===================================================================================== Steel: a tourney knight
def steel_helm():
    """The fluted helm she was liked in, now a true open-faced helm: hinged cheek plates close beside the jaw, and the wings run back past the crown."""
    parts = [p for p in T.helm() if not p.name.startswith(("Wing", "Drop"))]
    def under(p):  # the foot of the skull goes in under the hair at the nape
        k = 0.12 * smooth(0.24, 0.0, p[..., 2]) * smooth(-0.05, 0.30, p[..., 1])
        return p * np.stack([1 - k, 1 - k, 1 + 0 * k], -1)
    for part in parts:
        if part.name == "Skull":
            part.moves.append(under)
    feathers = lambda c: 0.014 * np.abs(np.sin(c.v * 34 + np.abs(c.u - 0.5) * 9)) * smooth(0.02, 0.05, c.e) + ridge(np.abs(c.u - 0.5) * c.width, 0.012, 0.014)
    for s in (-1, 1):
        a, b = sorted((s * 40, s * 98))
        parts.append(limb(f"Cheek{s}", [(-0.32, 0.785, 0.722), (-0.06, 0.805, 0.735), (0.24, 0.812, 0.735)], (a, b), 2.15, us=7, vs=5, at=(0, 0.075), tone=T.SILVER, rims="btlr", back=True, thick=0.045,
                          sides=lambda v: 15 * (1 - np.clip(v / 0.30, 0, 1)) ** 1.4, low=lambda th: 0.13 * smooth(66, 98, near(th, 0)), relief=lambda c: border(c, 0.030, 0.018, 0.013)[0] + 0.016 * np.abs(np.sin(c.u * math.pi * 4)) * smooth(0.05, 0.12, c.e), layers=lambda c, h: [(T.rim_of(c, 0.030), A.GILT)]))
        for i, (z0, tip, w) in enumerate(((0.36, (1.00, 1.30, 1.22), 0.30), (0.30, (1.10, 1.44, 0.92), 0.29), (0.23, (1.14, 1.42, 0.62), 0.27), (0.16, (1.10, 1.26, 0.36), 0.24), (0.10, (1.02, 1.02, 0.16), 0.20))):
            parts.append(shard(f"Wing{s}{i}", (s * (0.815 + 0.012 * i), -0.20 + 0.02 * i, z0), (s * tip[0], tip[1], tip[2]), w, T.SILVER, (s, 0, 0.12), thick=0.045, belly=0.40, curl=0.05, us=3, vs=(0, 0.2, 0.45, 0.75, 1), rims="lr", back=True, relief=feathers, layers=lambda c, h: [(T.rim_of(c, 0.020), A.GILT)]))
        parts.append(disc(f"WingBoss{s}", (s * 0.850, -0.20, 0.225), (s, -0.15, 0), 0.135, [(1, -0.05), (0.88, 0.030), (0.55, 0.022), (0, 0.06)], A.GILT, 12))
    return parts


# Where a tiefling's horns leave the Platinum helm, per horn shape, measured on the race meshes: each ring is
# middle + a cos t + b sin t + c cos 2t + d sin 2t, so it follows the curve of the helm.
HORN_FEET = {
    "Ram": (((0.458, -0.362, 0.588), (-0.202, -0.178, -0.016), (0.083, -0.110, -0.178), (0.012, -0.011, 0.005), (0.003, 0.005, 0.005)),
            ((-0.433, -0.367, 0.530), (-0.162, 0.150, -0.012), (-0.156, -0.051, -0.133), (-0.008, -0.004, 0.001), (0.000, -0.006, -0.003))),
    "Swept": (((0.362, -0.471, 0.588), (-0.196, -0.076, 0.016), (0.049, -0.062, -0.109), (0.001, -0.003, 0.001), (0.004, -0.005, 0.004)),
            ((-0.333, -0.459, 0.552), (-0.171, 0.085, -0.021), (-0.066, -0.033, -0.058), (0.000, 0.001, -0.002), (0.001, -0.001, -0.001))),
    "Bull": (((0.555, -0.326, 0.511), (-0.147, -0.172, -0.001), (0.096, -0.066, -0.255), (0.008, -0.005, 0.017), (-0.002, -0.001, 0.006)),
            ((-0.530, -0.316, 0.463), (-0.083, 0.170, 0.045), (-0.093, -0.114, -0.183), (-0.011, -0.006, 0.011), (-0.015, -0.012, 0.009))),
    "Crown": (((0.267, -0.505, 0.610), (-0.167, -0.037, 0.007), (0.025, -0.050, -0.065), (0.000, 0.000, -0.000), (0.001, -0.003, 0.003)),
            ((0.554, -0.340, 0.607), (-0.109, -0.099, 0.019), (0.059, -0.018, -0.081), (0.001, -0.001, -0.001), (0.004, -0.002, 0.002)),
            ((0.737, 0.026, 0.562), (-0.014, -0.128, 0.010), (0.027, 0.010, -0.070), (0.002, -0.000, 0.001), (0.002, 0.000, 0.001)),
            ((-0.239, -0.479, 0.587), (-0.131, 0.053, -0.010), (-0.031, -0.023, -0.028), (0.000, 0.001, -0.001), (0.000, -0.000, 0.000)),
            ((-0.524, -0.312, 0.534), (-0.092, 0.076, -0.029), (-0.080, 0.009, -0.052), (-0.000, -0.000, -0.000), (0.002, 0.001, -0.002)),
            ((-0.704, 0.024, 0.471), (-0.017, 0.116, -0.010), (-0.060, 0.015, -0.066), (-0.004, 0.000, -0.000), (0.001, -0.001, -0.001))),
}


def platinum_rings(shape):
    """A beaded silver ring round the foot of every horn, so it does not simply break through the helm."""
    made = []
    turn = np.linspace(0, 2 * math.pi, 15)
    waves = np.stack([np.ones_like(turn), np.cos(turn), np.sin(turn), np.cos(2 * turn), np.sin(2 * turn)], axis=1)
    for i, foot in enumerate(np.array(HORN_FEET[shape])):
        made.append(roll(f"Ring{i}", [tuple(p) for p in waves @ foot], 0.032, Q.PL_RIM, us=15, sides=6, closed=True, relief=lambda c: 0.008 * np.abs(np.sin(c.y * 42))))
    return made


TUSKED = "ObsidianLadyTusks"  # the same headpiece with slits in the veil, for a wearer with tusks
HELMS = {name: M.woven(build) for name, build in {"SteelLady": steel_helm, "MithralLady": mithral_helm, "AdamantineLady": adamantine_helm, "CrimsonSteelLady": crimson_helm, "ObsidianLady": obsidian_helm, TUSKED: partial(obsidian_helm, True), "GoldLady": gold_helm,
         "PlatinumLady": platinum_helm, "SilverLady": silver_helm, "ColdIronLady": coldiron_helm, "IronLady": iron_helm, "CopperLady": copper_helm}.items()}
RINGS = {f"PlatinumLady{shape}Rings": partial(platinum_rings, shape) for shape in HORN_FEET}  # own pieces, worn with the Platinum helm by a tiefling with that horn shape
HAIR = {"SteelLady": "cap", "MithralLady": "all", "CrimsonSteelLady": "all", "GoldLady": "all"} | {k: "cap" for k in ("ObsidianLady", "PlatinumLady", "ColdIronLady", "IronLady", TUSKED)} | {k: "deep" for k in ("AdamantineLady", "SilverLady", "CopperLady")}
EARS_HIDDEN = ("SteelLady", "AdamantineLady", "ObsidianLady", "SilverLady", "ColdIronLady", "CopperLady", TUSKED)  # what covers the side of the head covers long ears too
# the armour modules hold no helm for these sets; pack the heads from here
BUILDERS = {name: {"Helm": build} for name, build in (HELMS | RINGS).items()}
WORKSHOP, OUTER_LEFT, DRAPES, HINGES = A.WORKSHOP, True, {}, {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))  # also makes the pieces known to the shared workshop
_T.size.update({name: 256 if "Rings" in name else 1024 for name in _T.items})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
