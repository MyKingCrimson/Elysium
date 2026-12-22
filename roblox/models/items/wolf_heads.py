"""The wolves' headgear: a whole pelt drawn over the head, nose to nape, in one sweep.

Purpose: build the Wolf and Alpha Wolf heads as flowing fur (loft along the spine, combed locks lying over each other).
Dependencies: plate.py (surfaces), numpy, scipy.
Public API: fur(), pelt_head(), mouthguard().
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np
from scipy.ndimage import gaussian_filter1d

import plate as K
from plate import Tone, disc, groove, noise, ridge, roll, smooth, surface

BONE = Tone("#C9BB9A", "#EFE6CC", "#6A583C", rough=0.5, metal=0.0, streak=0.06, mottle=0.12, shine=0.1, edge=0.5)
NOSE = Tone("#15110F", "#3A3431", "#060505", rough=0.7, metal=0.0, streak=0.0, mottle=0.10, shine=0.1, edge=0.4)
AMBER = Tone("#C08A2C", "#F2CE74", "#5A3408", rough=0.25, metal=0.0, streak=0.0, mottle=0.12, shine=0.1, edge=0.5)  # glass eyes


def soft(tone):
    """A hair tone without painted glints: light and dark come from the locks themselves."""
    return replace(tone, rough=0.95, metal=0.0, streak=0.0, mottle=0.16, edge=0.10, hollow=0.75, shine=0.0)


# ===================================================================================== fur
def fur(tip, dark=None, size=0.17, deep=0.045, seed=3, saddle=None, pale=None, even=False, long=2.0):
    """Shaggy hair: pointed locks in three overlapping coats, each lock casting a shadow on the one below it: (relief, layers).
    saddle(c), pale(c) = 0..1 where the coat is dark or light; even = comb straight down, whatever the torn outline does;
    long = how quickly a strand breaks along the hair (high = short broken strokes)."""
    tip = soft(tip)

    def field(c):
        c.cx, c.cy = c.x, c.y
        if even:  # measured along the middle of the band, not along its torn foot
            tall = gaussian_filter1d(c.y[:, -1], len(c.y) / 12, mode="nearest")
            c.cx, c.cy = np.broadcast_to(c.x[:, c.x.shape[1] // 2][:, None], c.x.shape), c.v * tall[:, None]
        x = c.cx + 0.10 * (noise(c.x, c.y, 2.1, seed) - 0.5) + 0.05 * (noise(c.x, c.y, 5.3, seed + 1) - 0.5)
        y = c.cy + 0.06 * (noise(c.x, c.y, 3.1, seed + 2) - 0.5)
        top, along = np.zeros_like(x), np.zeros_like(x)
        for k in range(4):  # the coat with the higher roof here is the one we see
            wide, long = size * (0.80 + 0.13 * k), size * (2.3 + 0.35 * k)
            column = x / wide + 0.41 * k
            n = np.floor(column)
            dice = np.sin(n * 12.9898 + k * 78.233 + seed) * 43758.5453 % 1
            row = y / long + dice + 0.29 * k
            t = row % 1  # 0 at the lock's point, 1 at its root
            bend = 0.30 * np.sin(2.4 * t + 6.3 * dice) * (1 - t)
            s = np.abs(column % 1 - 0.5 + bend * 0.5) * 2
            body = np.clip((0.06 + 1.05 * np.clip(t, 0, 0.75) ** 0.6 - s) / 0.42, 0, 1)
            roof = body * (1.0 - 0.72 * t)
            along = np.where(roof > top, t, along)
            top = np.maximum(top, roof)
        return top, along

    def relief(c):
        c.lock, c.along = field(c)
        c.strand = 0.5 * noise((c.cx + 0.05 * noise(c.cx, c.cy, 3, seed)) * 40, c.cy * long, 1.0, seed + 5) + 0.5 * noise((c.cx + 0.05 * noise(c.cx, c.cy, 3, seed)) * 95, c.cy * long * 1.5, 1.0, seed + 6)
        return deep * c.lock ** 0.8 + 0.010 * c.strand

    def layers(c, h):
        out = []
        if saddle:
            out.append((np.clip(saddle(c) * (0.75 + 0.5 * c.strand), 0, 0.95), soft(dark)))
        light = 0.50 * smooth(0.60, 0.05, c.along) * smooth(0.10, 0.55, c.lock) + 0.42 * (c.strand - 0.45) + 0.20 * (noise(c.x, c.y, 1.7, seed + 8) - 0.4)
        if pale:
            light = light + 0.80 * pale(c)
        if saddle:
            light = light * (1 - 0.72 * np.clip(saddle(c), 0, 1))
        under = 0.45 * smooth(0.30, 0.05, c.lock) + 0.35 * smooth(0.55, 1.0, c.along)
        return out + ([(np.clip(under, 0, 0.8), soft(dark))] if dark else []) + [(np.clip(light, 0, 0.92), tip)]
    return dict(relief=relief, layers=layers)


def tier(name, base, start, end, lift, p, dark, us=25, seed=0, ragged=0.055, size=0.17, frost=0.0, last=False, tint=None):
    """One layer of the mane: a band of the pelt lying over the next, its foot torn into long uneven locks that swing free."""
    k = np.arange(us)
    dice = lambda a, b: np.sin(k * a + seed * 40.0 + b) * 43758.5453 % 1
    foot = np.where(k % 2 == 1, 0.35 + 1.0 * dice(5.17, 0.0) ** 1.3, -0.15 - 0.45 * dice(3.3, 2.0)) * ragged  # points, and the gaps between them

    def shape(u, v):
        q = np.interp(u, np.linspace(0, 1, us), foot)
        q = q * (0.55 + 0.45 * np.sin(np.pi * u))  # the long tips hang behind, the short ones by the cheek
        w = end - q * (1 - v) + (start - end) * v
        c = base(u, np.clip(w, 0, 1))
        beyond = np.clip(-w, 0, None)  # past the hem the hair simply hangs on
        out = c * np.array((1, 1, 0.0)) - np.array((0, 0.15, 0))
        out = out / (np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9)
        swell = lift * np.sin(np.pi * np.clip(1.0 - v, 0, 1) * 0.55) - 0.012 * v ** 6 + 0.05 * np.clip(np.interp(u, np.linspace(0, 1, us), foot) / ragged, 0, 1) * (1 - v) ** 3
        return c + out * swell[..., None] + np.stack([0 * w, 0.4 * beyond, -2.4 * beyond], -1)
    saddle = lambda c: 0.60 * (1 - 0.75 * frost) * smooth(0.50, 1.0, c.v)
    pale = tint or (lambda c: 0.75 * frost * smooth(1.10, 0.35, c.v) + 0.55 * smooth(0.22, 0.0, c.v) * smooth(0.1, 0.6, c.strand))
    return surface(name, shape, us, (0, 0.18, 0.45, 0.75, 1), soft(p.fur), rims="", back=last, flip=True, seed=seed, **fur(p.tip, dark, size, 0.050, 3 + seed, None if tint else saddle, pale, True))


# ===================================================================================== the pelt
# nose to nape: (ridge y, ridge z, half width, edge y, edge z); studs from the middle of the head (1.2 studs wide and tall)
SPINE = [
    (-1.400, 0.500, 0.030, -1.400, 0.440), (-1.375, 0.620, 0.150, -1.360, 0.350), (-1.200, 0.655, 0.205, -1.170, 0.285), (-0.990, 0.690, 0.255, -0.960, 0.250),
    (-0.840, 0.800, 0.400, -0.850, 0.215), (-0.640, 0.930, 0.580, -0.750, 0.190), (-0.320, 1.010, 0.720, -0.650, -0.110), (0.060, 0.995, 0.775, -0.510, -0.420),
    (0.380, 0.870, 0.810, -0.320, -0.640), (0.660, 0.620, 0.830, -0.090, -0.740), (0.830, 0.250, 0.840, 0.140, -0.800), (0.920, -0.200, 0.840, 0.340, -0.850), (1.010, -0.700, 0.800, 0.520, -0.900)]


def loft(rows, n=2.5):
    """base(u, v): arches over the head, v = 1 at the nose and v = 0 at the nape, so hair runs from nose to nape."""
    mid = np.array([[0, (r[0] + r[3]) / 2, (r[1] + r[4]) / 2] for r in rows], float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1) + 0.04)])
    t = 1 - t / t[-1]
    f = [K.PchipInterpolator(t[::-1], [r[k] for r in rows][::-1]) for k in range(5)]

    def base(u, v):
        a = (u - 0.5) * math.pi
        side, up = np.sign(a) * np.abs(np.sin(a)) ** (2 / n), np.abs(np.cos(a)) ** (2 / n)
        cy, cz, w, ey, ez = (k(v) for k in f)
        return np.stack([w * side, ey + up * (cy - ey), ez + up * (cz - ez)], -1)
    return base, t


def pelt_head(p, rows=SPINE, teeth=True, grow=1.0, name="Pelt", mane=3, size=0.17, frost=0.0):
    """The wolf's own head and neck worn as a headdress: muzzle over the brow, cheek fur framing the face, mane down the back."""
    base, t = loft([(a * grow, b * grow, w * grow, c * grow, d * grow) for a, b, w, c, d in rows])
    dark = soft(replace(p.fur, base=p.fur.dark, light=p.fur.base))
    G = grow

    def eye(c):  # the brow over the eye, slanting up and back
        x, y = np.abs(c.P[..., 0]) / G, c.P[..., 1] / G
        k = (x - 0.215) * 0.86 + (y + 0.80) * 0.50
        q = (x - 0.215) * -0.50 + (y + 0.80) * 0.86
        return k, q

    saddle = lambda c: smooth(0.34, 0.10, np.abs(c.P[..., 0]) / G + 0.14 * (noise(c.x, c.y, 4, 9) - 0.5)) * smooth(-1.20, -0.72, c.P[..., 1] / G) * 0.85
    pale = lambda c: 0.95 * frost * smooth(-0.95, -0.55, c.P[..., 1] / G) * smooth(0.12, 0.42, np.abs(c.P[..., 0]) / G) + smooth(0.15, 0.03, c.es) * 0.6 + smooth(0.10, -0.35, c.P[..., 2] / G) * smooth(0.25, -0.25, c.P[..., 1] / G) + 0.75 * smooth(0.10, 0.17, np.abs(c.P[..., 0]) / G) * smooth(-0.86, -0.98, c.P[..., 1] / G)
    long, short = fur(p.tip, dark, size, 0.050, 3, saddle, pale), fur(p.tip, dark, size * 0.42, 0.014, 5, saddle, pale, long=9.0)

    def relief(c):
        c.face = smooth(-0.62, -0.84, c.P[..., 1] / G) * smooth(0.10, 0.30, c.P[..., 2] / G)  # short hair on the wolf's face
        a = long["relief"](c)
        keep = c.lock, c.along, c.strand
        b = short["relief"](c)
        c.lock, c.along, c.strand = (k * (1 - c.face) + q * c.face for k, q in zip(keep, (c.lock, c.along, c.strand)))
        k, q = eye(c)
        x = np.abs(c.P[..., 0]) / G
        lid = np.exp(-((k / 0.075) ** 2 + (q / 0.034) ** 2))
        c.slit = np.exp(-(((x - 0.235) / 0.115) ** 2 + ((c.P[..., 1] / G + 0.800 - 0.35 * (x - 0.235)) / 0.060) ** 2) ** 1.5) * c.face  # dark hair round the eye
        brow = np.exp(-((k / 0.12) ** 2 + ((q - 0.070) / 0.035) ** 2))
        c.lip = smooth(0.050, 0.036, c.es) * c.face * smooth(-0.80, -0.90, c.P[..., 1] / G)
        bone = 0.045 * brow + 0.012 * lid - 0.030 * c.slit - 0.018 * np.exp(-((x / 0.05) ** 2)) * smooth(-1.0, -0.8, c.P[..., 1] / G)
        return a * (1 - c.face) + (b + bone) * c.face * (1 - c.lip) + 0.020 * c.lip

    ink = soft(p.trim)
    layers = lambda c, h: long["layers"](c, h) + [(np.clip(1.3 * c.slit, 0, 0.92), soft(dark)), (np.maximum(c.lip, 0), ink), (smooth(-1.300, -1.345, c.P[..., 1] / G), NOSE)]
    us = [0, 0.10, 0.20, 0.30, 0.40, 0.5, 0.60, 0.70, 0.80, 0.90, 1]
    parts = [surface(name, base, us, sorted(t), soft(p.fur), relief=relief, layers=layers, rims="blr", back=True, flip=True, thick=0.045, weight=1.6)]
    parts.append(disc("Nose", (0, -1.405 * G, 0.560 * G), (0, -1, 0.45), 0.125 * G, [(1, -0.05), (0.88, 0.014), (0.5, 0.024), (0, 0.022)], NOSE, 10,
                      relief=lambda c: -0.026 * np.exp(-(((np.abs(c.P[..., 0]) - 0.036) / 0.016) ** 2 + ((c.P[..., 2] - 0.560 * G) / 0.014) ** 2)) + groove(c.P[..., 0], 0.008, 0.010) * (c.P[..., 2] < 0.565 * G)))
    for s in (-1, 1):
        parts += ear(p, s, G)
        parts += eyeball(p, base, t, s, G)
        if teeth:
            for i, (v, drop, r) in enumerate(((1, 0.165, 0.036), (1.45, 0.070, 0.020), (1.95, 0.085, 0.024), (2.45, 0.075, 0.024), (2.95, 0.065, 0.022))):
                k = np.interp(v, range(len(t)), t)
                x, y, z = base(np.array(0.0 if s < 0 else 1.0), np.array(k))
                x -= s * 0.022
                parts.append(roll(f"Fang{s}{i}", [(x, y, z + 0.03), (x * 0.99, y - 0.12 * drop, z - 0.45 * drop), (x * 0.95, y + 0.10 * drop, z - drop)], lambda u, r=r: r * (1.02 - u) ** 0.65, BONE, us=4, sides=5 if i else 6, thick=0))
    # the face's own fur runs on over the first of the mane in long tufts, in the face's colours
    parts += [tier(f"Cheek{i}", base, a, b, lift * G, p, dark, us, 7 + i, 0.085, size, frost, tint=lambda c: 0.6 * pale(c) * smooth(-0.1, 0.4, c.v) + 0.35 * frost) for i, (a, b, lift, us) in enumerate(((0.80, 0.575, 0.075, 19), (0.68, 0.485, 0.085, 21)))]
    if mane:
        for i, (start, end, lift) in enumerate(((0.60, 0.36, 0.055), (0.44, 0.17, 0.085), (0.24, -0.01, 0.115), (0.10, -0.13, 0.150))[:mane]):
            parts.append(tier(f"Mane{i}", base, start, end, lift * G, p, dark, 23, i, 0.075, size, frost, i == mane - 1))
    return parts


def eyeball(p, base, t, s, G):
    """A glass eye set in the pelt, slanting up toward the ear, under a brow drawn down over it."""
    v, target = float(np.interp(4.25, range(len(t)), t)), 0.255 * G
    us = np.linspace(0.5, 1.0, 400)
    u = float(us[np.argmin(np.abs(base(us, np.full(400, v))[:, 0] - target))])
    at = lambda a, b: base(np.array(a), np.array(b))
    unit = lambda q: q / np.linalg.norm(q)
    n = np.cross(at(u + 0.01, v) - at(u - 0.01, v), at(u, v + 0.01) - at(u, v - 0.01))
    n = unit(n) * (1 if n[1] < 0 else -1)
    k = np.array((s, 1, 1))
    along = np.array((0.80, 0.30, 0.52))  # from the bridge of the nose out and up
    along = unit(along - n * along.dot(n))
    up = np.cross(along, n)
    up = up * np.sign(up[2])
    eye = at(u, v)
    ball = disc(f"Eye{s}", (eye + n * 0.012) * k, (n + np.array((0.15, -0.35, 0))) * k, 0.138 * G, [(1, -0.03), (0.88, 0.010), (0.5, 0.026), (0, 0.032)], NOSE, 10, up=tuple(up * k),
                edge=lambda deg: 1 - 0.46 * np.abs(np.cos(np.radians(deg))), layers=lambda c, h: [(smooth(0.30, 0.38, c.v), AMBER), (smooth(0.82, 0.88, c.v), NOSE)])
    path = [(eye + (along * a + up * b + n * c) * G) * k for a, b, c in ((-0.185, 0.000, -0.010), (-0.075, 0.062, 0.030), (0.065, 0.088, 0.028), (0.200, 0.080, -0.020))]
    brow = roll(f"Brow{s}", path, lambda w: 0.050 * G * np.sin(np.pi * np.clip(0.10 + 0.84 * w, 0, 1)) ** 0.7, soft(replace(p.fur, base=p.fur.dark, light=p.fur.base)), us=6, sides=6, thick=0)
    return [ball, brow]


def ear(p, s, G=1.0):
    """Ears laid back, furred outside, pale and hollow in front."""
    root, tip = np.array((s * 0.40, -0.06, 0.80)) * G, np.array((s * 0.60, 0.34, 1.26)) * G
    out = np.array((s * 0.42, -1.0, 0.42))
    hair = lambda c: noise(c.x * 40, c.y * 5, 1.0, 4)
    shell = K.shard(f"Ear{s}", root, tip, 0.40 * G, soft(p.fur), tuple(out), thick=-0.105, belly=0.40, curl=-0.09, us=5, vs=(0, 0.25, 0.5, 0.78, 1), rims="btlr", back=True,
                    relief=lambda c: 0.016 * hair(c), layers=lambda c, h: [(0.9 * smooth(0.028, 0.060, c.e) * (0.55 + 0.6 * hair(c)), soft(p.tip))])
    tufts = []
    for i, (side, long, wide) in enumerate(((-0.13, 0.26, 0.17), (0.02, 0.34, 0.20), (0.15, 0.24, 0.17))):  # fur growing up over the ear's foot
        foot = root + np.array((s * side, -0.10, -0.075)) * G
        point = foot + (tip - root) * long / 0.72 + np.array((s * side * 0.5, -0.035, 0)) * G
        tufts.append(K.shard(f"EarFur{s}{i}", foot, point, wide * G, soft(p.fur), tuple(out), thick=-0.03, belly=0.20, curl=0.03, us=3, vs=(0, 0.4, 0.75, 1), rims="", back=True,
                             relief=lambda c: 0.016 * hair(c), layers=lambda c, h: [(np.clip(0.75 * smooth(0.2, 1.0, c.v) * (0.4 + 0.8 * hair(c)), 0, 0.9), soft(p.tip))]))
    return [shell] + tufts


# ===================================================================================== the mouthguard
def mouthguard(p):
    """A leather half mask shaped like a snarl: low on the face, its folds running back into the cheek fur."""
    def base(u, v):
        a = (u - 0.5) * math.radians(196)
        k = np.abs(2 * u - 1)
        top, foot = -0.135 - 0.05 * np.sin(np.clip(k, 0, 1) * math.pi) - 0.02 * k, -0.60 + 0.22 * k ** 2.2
        z = foot + v * (top - foot)
        r = 0.655 / (np.abs(np.sin(a)) ** 4 + np.abs(np.cos(a)) ** 4) ** 0.25
        push = np.exp(-(k / 0.26) ** 2) * (0.24 * np.interp(v, [0, 0.35, 0.62, 0.86, 1], [0.40, 0.72, 1.0, 0.80, 0.25]))
        return np.stack([r * np.sin(a) * (1 - 0.10 * np.exp(-(k / 0.3) ** 2)), -r * np.cos(a) - push, z], -1)

    def relief(c):
        k, z = np.abs(2 * c.u - 1), c.v
        gape = 0.36 + 0.30 * k ** 1.3  # the mouth line, rising toward the ears
        c.mouth = smooth(0.070, 0.045, np.abs(z - gape) * (1 + 1.2 * k)) * smooth(0.66, 0.56, k)
        folds = np.zeros_like(k)
        for i in range(4):  # the lip drawn up into folds that sweep back over the cheek
            d = z - gape - 0.115 - 0.085 * i - 0.10 * k * (i - 1)
            folds = folds + 0.022 * np.exp(-(d / 0.026) ** 2) * smooth(0.86, 0.60, k) * smooth(0.02, 0.12, k)
        return folds - 0.035 * c.mouth + ridge(np.abs(np.abs(z - gape) - 0.085), 0.026, 0.022) * smooth(0.70, 0.60, k) + groove(c.e - 0.030, 0.012, 0.010) + 0.02 * (noise(c.x, c.y, 2.2, 6) - 0.5)
    layers = lambda c, h: [(c.mouth, NOSE), (smooth(0.024, 0.016, c.e), replace(p.trim, base=p.trim.dark))]
    fangs = []
    for i, (u, v0, v1, r) in enumerate(((0.385, 0.53, 0.10, 0.036), (0.615, 0.53, 0.10, 0.036), (0.445, 0.27, 0.56, 0.027), (0.555, 0.27, 0.56, 0.027), (0.30, 0.60, 0.33, 0.024), (0.70, 0.60, 0.33, 0.024))):
        a, b, c = (base(np.array(u + d), np.array(v)) for d, v in ((0, v0), (0, (v0 + v1) / 2), (0, v1)))
        push = lambda q, k: q * np.array((1 + k, 1 + k, 1))
        fangs.append(roll(f"Fang{i}", [push(a, 0.0), push(b, 0.055), push(c, 0.045)], lambda w, r=r: r * (1.02 - w) ** 0.65, BONE, us=5, sides=6, thick=0))
    return fangs + [surface("Snarl", base, 15, 7, p.trim, relief=relief, layers=layers, rims="btlr", back=True, thick=0.045)]
