"""The wolves' headgear: a whole pelt drawn over the head, nose to nape, in one piece.

Purpose: build the Wolf and Alpha Wolf heads as flowing fur (one heavy hide, combed locks lying over each other).
Dependencies: plate.py (surfaces), numpy, scipy.
Public API: fur(), draped_hide().
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np
from scipy.ndimage import gaussian_filter1d

import plate as K
from plate import Tone, disc, noise, roll, smooth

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


# ===================================================================================== the draped hide
# foot to crown: (height, half width, half depth); it bunches at the neck and lies heavy on the crown
HIDE = [(-1.42, 0.99, 1.16), (-1.05, 0.98, 1.10), (-0.72, 0.97, 1.03), (-0.42, 0.93, 0.98), (-0.12, 0.90, 0.94), (0.16, 0.87, 0.90), (0.40, 0.82, 0.86), (0.60, 0.71, 0.75), (0.76, 0.48, 0.52), (0.86, 0.20, 0.22), (0.87, 0.004, 0.004)]
ROUND = [-180, -164, -148, -132, -117, -103, -90, -79, -69, -60, -51, -42, -33, -25, -18, -11, 0, 11, 18, 25, 33, 42, 51, 60, 69, 79, 90, 103, 117, 132, 148, 164, 180]


def draped_hide(p, size=0.19, frost=0.0, snout=1.0, seed=2):
    """A whole wolfskin worn over the head, in one piece: its face lies on the wearer's brow, the muzzle hangs between the eyes,
    the neck bunches at the nape and the skin runs on over the shoulders and down the back."""
    near = lambda th, k=0: np.abs((np.asarray(th, float) - k + 180) % 360 - 180)
    dark = soft(replace(p.fur, base=p.fur.dark, light=p.fur.base))

    def low(th):
        a = near(th)
        k = np.round(np.interp(np.asarray(th, float), ROUND, np.arange(len(ROUND))))
        dice = np.sin(k * 12.9898 + seed * 40.0) * 43758.5453 % 1
        brow = 1.60 + 0.05 * np.exp(-((a - 33) / 9) ** 2) - 0.36 * snout * np.exp(-(a / 15) ** 4)  # up over each eye, down along the muzzle
        fall = 0.36 + 0.55 * np.exp(-((a - 96) / 24) ** 2)  # two long falls before the shoulders, lifted where the arms swing
        fall = np.where(a > 112, 0.30 * smooth(170, 112, a), fall)
        ragged = np.where(k % 2 == 1, -0.05 - 0.17 * dice, 0.05 * dice)
        return np.where(a < 47, brow, fall + ragged)

    def swell(th, z):
        a = near(th)
        muzzle = 0.36 * snout * np.exp(-(a / 17.5) ** 4) * np.interp(z, [-0.35, -0.10, 0.12, 0.36, 0.58, 0.74], [0.74, 0.92, 1.0, 0.62, 0.22, 0.0])
        brows = 0.115 * np.exp(-((a - 27) / 11) ** 2) * np.exp(-((z - 0.47) / 0.12) ** 2)
        cheeks = 0.075 * np.exp(-((a - 58) / 18) ** 2) * np.exp(-((z - 0.10) / 0.30) ** 2)
        sag = 0.13 * smooth(100, 165, a) * np.exp(-((z + 0.02) / 0.24) ** 2) - 0.05 * smooth(100, 165, a) * np.exp(-((z + 0.44) / 0.15) ** 2)  # the loose neck hangs in a bag
        folds = 0.022 * smooth(62, 90, a) * np.sin(z * 11 + 1.6 * np.cos(np.radians(a * 2))) * smooth(0.45, 0.15, z)
        return muzzle + brows + cheeks + sag + folds

    def marks(c):
        a, z, y = np.abs(c.P[..., 0]), c.P[..., 2], c.P[..., 1]
        c.face = smooth(-0.42, -0.66, y) * smooth(-0.40, -0.25, z)
        c.shut = np.exp(-(((a - 0.36) / 0.125) ** 2 + ((z - 0.335 - 0.42 * (a - 0.34) + 0.9 * (a - 0.36) ** 2) / 0.020) ** 2) ** 1.4) * c.face  # closed eyes
        c.lip = smooth(0.060, 0.040, c.eb) * smooth(0.30, 0.22, a) * c.face
    saddle = lambda c: 0.80 * (1 - 0.7 * frost) * (smooth(0.24, 0.06, np.abs(c.P[..., 0]) + 0.10 * (noise(c.x, c.y, 4, 9) - 0.5)) * c.face * smooth(-0.05, 0.25, c.P[..., 2]) + (1 - c.face) * smooth(0.45, 0.10, np.abs(c.P[..., 0])) * (c.P[..., 1] > -0.2))
    pale = lambda c: 0.75 * smooth(0.14, 0.24, np.abs(c.P[..., 0])) * smooth(0.30, 0.06, c.P[..., 2]) * c.face + 0.55 * smooth(0.22, 0.02, c.eb) * (1 - c.face) + 0.45 * frost
    long, short = fur(p.tip, dark, size, 0.060, 3, saddle, pale, True), fur(p.tip, dark, size * 0.42, 0.014, 5, saddle, pale, True, 9.0)

    def relief(c):
        marks(c)
        a = long["relief"](c)
        keep = c.lock, c.along, c.strand
        b = short["relief"](c)
        c.lock, c.along, c.strand = (k * (1 - c.face) + q * c.face for k, q in zip(keep, (c.lock, c.along, c.strand)))
        x = np.abs(c.P[..., 0])
        return a * (1 - c.face) + b * c.face - 0.040 * c.shut + 0.020 * c.lip - 0.020 * np.exp(-(x / 0.035) ** 2) * c.face * smooth(0.62, 0.40, c.P[..., 2])
    layers = lambda c, h: long["layers"](c, h) + [(np.clip(1.2 * c.shut, 0, 0.95), soft(NOSE)), (np.maximum(c.lip, 0), soft(p.trim))]
    vs = (0, 0.12, 0.25, 0.38, 0.50, 0.61, 0.71, 0.80, 0.88, 0.95, 1)
    slump = lambda q: q + np.stack([0 * q[..., 0], 0.16 * smooth(0.45, 0.9, q[..., 2]), -0.05 * smooth(0.55, 0.9, q[..., 2])], -1)  # the crown sinks back under the weight
    hide = K.limb("Hide", HIDE, (-180, 180), 2.6, us=ROUND, vs=vs, tone=soft(p.fur), low=low, bulge=swell, relief=relief, layers=layers, rims="b", back=True, thick=0.075, weight=1.6)
    hide.moves.append(slump)
    foot = 0.22 - 0.36 * snout
    parts = [hide, disc("Nose", (0, -1.215 * (0.75 + 0.25 * snout), foot + 0.045), (0, -1, 0.10), 0.115, [(1, -0.06), (0.86, 0.018), (0.5, 0.030), (0, 0.026)], NOSE, 10, edge=lambda d: 1 - 0.20 * np.abs(np.cos(np.radians(d))),
                        relief=lambda c: -0.024 * np.exp(-(((np.abs(c.P[..., 0]) - 0.040) / 0.016) ** 2 + ((c.P[..., 2] - foot - 0.035) / 0.014) ** 2)))]
    for s in (-1, 1):
        parts += heavy_ear(p, s) + licks(p, s)
        for i, (t, y, drop, r) in enumerate(((9.5, -1.13, 0.19, 0.036), (14.5, -1.02, 0.10, 0.026), (18.5, -0.93, 0.085, 0.024))):  # the upper teeth, still in the lip
            x = s * math.tan(math.radians(t)) * -y
            z = 0.18 - 0.36 * snout * math.exp(-(t / 15) ** 4) + 0.03
            parts.append(roll(f"Tooth{s}{i}", [(x, y, z + 0.03), (x * 1.02, y - 0.02, z - 0.45 * drop), (x * 0.98, y + 0.02, z - drop)], lambda u, r=r: r * (1.02 - u) ** 0.65, BONE, us=5, sides=6, thick=0))
    return parts


def tuft(name, root, tip, wide, p, out, thick=0.05, curl=0.05):
    """One loose lock of fur growing out of the hide: thin, bent, the coat's own colour, a little paler toward the point."""
    hair = lambda c: noise(c.x * 34, c.y * 3, 1.0, 4)
    return K.shard(name, root, tip, wide, soft(p.fur), out, thick=thick, belly=0.22, curl=curl, us=3, vs=(0, 0.35, 1), rims="lr", back=True, relief=lambda c: 0.030 * hair(c),
                   layers=lambda c, h: [(np.clip(0.10 + 0.55 * smooth(0.1, 1.0, c.v) * (0.3 + 1.1 * hair(c)) + 0.45 * (hair(c) - 0.4), 0, 0.75), soft(p.tip))])


def licks(p, s):
    """Loose fur falling round the face, so the hide has no cut edge there."""
    made = []
    for i in range(8):
        t, z = 49 + 4.5 * (i % 2) + i * 0.8, 0.26 - 0.135 * i
        r = 0.80 + 0.016 * i
        a, b = math.radians(t) * s, math.radians(t - 5 - 3 * (i % 3)) * s
        long = 0.34 + 0.07 * (i * 5 % 3)
        made.append(tuft(f"Lick{s}{i}", (math.sin(a) * r, -math.cos(a) * r, z), (math.sin(b) * (r + 0.13), -math.cos(b) * (r + 0.13), z - long), 0.20, p, (math.sin(a), -math.cos(a), 0.2)))
    return made


def tiers(p, pelt, span=(62, 298), grow=1.0, seed=0.0):
    """Two shaggy coats over the neck, each coming out of the hide above it along an uneven line."""
    g = grow
    wander = lambda th, z: 0.028 * np.sin(np.radians(np.asarray(th)) * 13 + seed * 50) + 0.018 * np.sin(np.radians(np.asarray(th)) * 29)
    return [pelt("Scruff", [(-0.76, 1.04 * g, 1.18 * g), (-0.46, 1.01 * g, 1.11 * g), (-0.22, 0.95 * g, 1.03 * g), (-0.04, 0.84, 0.90)], span, p, us=33, n=2.6, ragged=0.20 + seed, size=0.25, bulge=wander),
            pelt("ScruffTop", [(-0.30, 1.01 * g, 1.13 * g), (-0.06, 0.96 * g, 1.07 * g), (0.16, 0.88 * g, 0.97 * g), (0.36, 0.74, 0.80)], (span[0] + 8, span[1] - 8), p, us=31, n=2.6, ragged=0.18 + seed, size=0.23, bulge=wander)]


def heavy_ear(p, s):
    """A thick ear leaning back and outward by its own weight, buried in fur at the foot."""
    hair = lambda c: noise(c.x * 34, c.y * 4, 1.0, 4)
    root, tip = np.array((s * 0.45, -0.12, 0.60)), np.array((s * 0.80, 0.20, 1.15))
    out = np.array((s * 0.45, -1.0, 0.40))
    parts = [K.shard(f"Ear{s}", root, tip, 0.54, soft(p.fur), tuple(out), thick=-0.13, belly=0.34, curl=-0.10, us=7, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), rims="btlr", back=True, blunt=0.07,
                     relief=lambda c: 0.030 * hair(c), layers=lambda c, h: [(np.clip(0.95 * smooth(0.17, 0.05, c.e) * (0.4 + 0.9 * hair(c)), 0, 0.85), soft(p.tip)), (0.8 * smooth(0.11, 0.18, c.e), soft(replace(p.fur, base=p.fur.dark)))])]
    back = K.shard(f"EarBack{s}", root + np.array((0, 0.06, 0)), tip * np.array((1, 1.05, 0.985)), 0.50, soft(p.fur), tuple(-out), thick=0.08, belly=0.34, curl=-0.03, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="", back=True, relief=lambda c: 0.030 * hair(c), layers=lambda c, h: [(np.clip(0.7 * hair(c), 0, 0.6), soft(p.tip))])
    parts.append(back)
    for i, (x, y, z, w) in enumerate(((0.26, -0.42, 0.76, 0.24), (0.44, -0.46, 0.70, 0.28), (0.62, -0.34, 0.62, 0.28), (0.72, -0.08, 0.58, 0.28), (0.66, 0.18, 0.62, 0.26))):  # the ear grows out of fur that falls away from it
        away = np.array((s * (0.05 + 0.18 * x), 0.42 * y, -0.30 - 0.05 * (i % 2)))
        parts.append(tuft(f"EarFur{s}{i}", tuple(np.array((s * x, y, z + 0.09))), tuple(np.array((s * x, y, z)) + away), w, p, (s * x, y, 0.8), 0.05, 0.02))
    return parts
