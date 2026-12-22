"""The wolves' headgear: a skinned wolf's head, its hide laced over the old skull, worn over the wearer's.

Purpose: build the Wolf and Alpha Wolf heads (hard snout, brow and teeth in front, layered fur behind the ears).
Dependencies: plate.py (surfaces), numpy, scipy.
Public API: fur(), tuft(), trophy_head(), ruff_locks(), trophy(), BONE, NOSE, AMBER (Steelmaw).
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


# ===================================================================================== the trophy head
# back of the skull to the nose: (depth, half width, top, underside, how narrow the top is against the lip)
SKULL = [(0.86, 0.30, 0.90, 0.30, 1.0), (0.74, 0.56, 1.06, 0.12, 1.0), (0.46, 0.78, 1.20, 0.08, 0.96), (0.14, 0.82, 1.25, 0.16, 0.92), (-0.20, 0.79, 1.24, 0.24, 0.88), (-0.46, 0.73, 1.17, 0.28, 0.84),
         (-0.62, 0.64, 1.06, 0.29, 0.80), (-0.76, 0.51, 0.93, 0.29, 0.74), (-0.96, 0.385, 0.84, 0.28, 0.68), (-1.20, 0.345, 0.79, 0.27, 0.66), (-1.44, 0.315, 0.745, 0.28, 0.68), (-1.60, 0.245, 0.69, 0.33, 0.74), (-1.68, 0.12, 0.62, 0.42, 0.8)]


def trophy_head(p, grow=1.0, frost=0.0, scars=False, bare=0.0):
    """A skinned wolf's head worked by a hunter: the dry hide is laced with cord over the old skull, which holds the fierce shape of brow
    and snout over the wearer's forehead. bare 0 = only the jaw shows as bone, 1 = the whole face is skull and the hide starts behind the brow."""
    dark = soft(replace(p.fur, base=p.fur.dark, light=p.fur.base))
    rows = np.array(SKULL)
    at = np.linspace(0, 1, len(rows))
    wide, top, foot, pinch = (K.PchipInterpolator(at, rows[:, k]) for k in (1, 2, 3, 4))
    deep = K.PchipInterpolator(at, rows[:, 0])
    size = lambda q: np.stack([q[..., 0] * grow, (q[..., 1] - 0.2) * grow + 0.2, (q[..., 2] - 0.45) * grow + 0.45], -1)

    def base(u, v):
        t, n = 2 * math.pi * u, 2.5
        s, c = np.sin(t), -np.cos(t)
        x, z = np.sign(s) * np.abs(s) ** (2 / n), np.sign(c) * np.abs(c) ** (2 / n)
        y, high = deep(v), (z + 1) / 2
        half = wide(v) * (1 + (pinch(v) - 1) * high)
        q = np.stack([x * half, y, foot(v) + (top(v) - foot(v)) * high], -1)
        a, h = np.abs(q[..., 0]), q[..., 2]
        side = np.sign(q[..., 0])
        brow = (0.085 + 0.045 * bare) * np.exp(-((a - 0.34) / (0.20 + 0.06 * bare)) ** 2) * np.exp(-((y + 0.63) / 0.11) ** 2) * smooth(0.80, 0.96, h)  # a hard ridge over each eye
        socket = (0.10 + 0.12 * bare) * np.exp(-((a - 0.33) / 0.12) ** 2 - ((y + 0.76) / 0.10) ** 2) * smooth(0.60, 0.70, h)
        cheek = 0.060 * np.exp(-((y + 0.36) / 0.20) ** 2 - ((h - 0.58) / 0.16) ** 2) * (a > 0.3)
        furrow = 0.050 * np.exp(-(a / 0.10) ** 2) * np.exp(-((y + 0.42) / 0.22) ** 2) * (h > 0.7)  # the line between the brows
        lip = 0.045 * np.exp(-((y + 1.12) / 0.24) ** 2) * (h < 0.55) * (a > 0.1)  # the lip drawn up over the long teeth
        q = q + np.stack([side * (0.4 * brow + cheek - 0.9 * socket), -0.9 * brow + 0.7 * socket, brow - furrow + lip], -1)
        return size(q)

    def marks(c):
        q = c.P
        c.a, c.y3, c.z3 = np.abs(q[..., 0]) / grow, (q[..., 1] - 0.2) / grow + 0.2, (q[..., 2] - 0.45) / grow + 0.45
        c.front = smooth(-0.10, -0.42, c.y3)  # 1 = the bare, short-haired face
        c.lip = smooth(0.42, 0.36, c.z3) * smooth(-0.55, -0.75, c.y3)
        c.gum = smooth(0.325, 0.312, c.z3) * smooth(-0.40, -0.60, c.y3) * smooth(0.10, 0.02, np.abs(c.u - 0.5) * 0)
        wave = 0.030 * np.sin(c.y3 * 11 + 1.0) + 0.012 * np.sin(c.y3 * 27)
        jaw = smooth(0.465, 0.445, c.z3 + wave) * smooth(-0.40, -0.44, c.y3)  # the upper jaw, always bare
        edge = -0.36 - 0.13 * smooth(0.20, 0.0, c.a) + 0.035 * np.sin(c.P[..., 0] * 17) + 0.10 * smooth(0.75, 0.45, c.z3)
        c.skull = np.maximum(jaw, bare * smooth(edge, edge - 0.02, c.y3))
        c.hem = (np.exp(-((c.y3 - edge - 0.012) / 0.020) ** 2) if bare else np.exp(-((c.z3 + wave - 0.475) / 0.016) ** 2) * smooth(-0.40, -0.46, c.y3))  # the hide's thick turned edge
        c.eye = np.exp(-(((c.a - 0.345) / 0.135) ** 2 + ((c.y3 + 0.795) / 0.115) ** 2 + ((c.z3 - 0.805 - 0.40 * (c.a - 0.345)) / 0.065) ** 2) ** 1.6)
        c.hole = np.exp(-((c.a / 0.095) ** 2 + ((c.z3 - 0.60) / 0.075) ** 2) ** 2) * smooth(-1.54, -1.60, c.y3) * bare
        c.seam = np.exp(-(c.a / 0.012) ** 2) * (c.z3 > 0.62) * smooth(-0.30, -0.36, c.y3) * smooth(-1.56, -1.50, c.y3)
        c.crack = 0.6 * smooth(0.010, 0.003, np.abs(c.a - 0.16 - 0.035 * np.sin(c.y3 * 13) - 0.16 * (c.y3 + 1.1))) * smooth(-0.80, -0.90, c.y3) * smooth(-1.45, -1.30, c.y3)
        cut = np.abs((c.P[..., 0] / grow - 0.30) - 0.35 * (c.y3 + 0.80) - 0.02 * np.sin(c.y3 * 30))
        c.scar = (smooth(0.062, 0.036, cut) + smooth(0.044, 0.022, np.abs(cut - 0.16)) * smooth(-1.05, -0.95, c.y3)) * smooth(-1.25, -1.10, c.y3) * smooth(-0.18, -0.30, c.y3) * (c.z3 > 0.55) if scars else 0 * c.a
    saddle = lambda c: (1 - 0.65 * frost) * np.clip(0.95 * smooth(0.20, 0.07, c.a + 0.10 * (noise(c.x, c.y, 4, 9) - 0.5)) * smooth(0.55, 0.70, c.z3) + 0.55 * (1 - c.front), 0, 1)
    pale = lambda c: 0.85 * smooth(0.66, 0.46, c.z3) * c.front + 0.55 * np.exp(-(((c.a - 0.34) / 0.10) ** 2 + ((c.y3 + 0.54) / 0.07) ** 2)) * (c.z3 > 0.8) + 0.50 * frost
    long, short = fur(p.tip, dark, 0.27, 0.060, 3, saddle, pale, long=1.2), fur(p.tip, dark, 0.20, 0.018, 5, saddle, pale, long=1.6)  # big clear strokes, no fine hairs

    def relief(c):
        marks(c)
        a = long["relief"](c)
        keep = c.lock, c.along, c.strand
        b = short["relief"](c)
        c.lock, c.along, c.strand = (k * (1 - c.front) + q * c.front for k, q in zip(keep, (c.lock, c.along, c.strand)))
        hide = a * (1 - c.front) + b * c.front - 0.030 * c.scar - 0.020 * c.seam * (1 - bare)
        grain = 0.014 * (noise(c.x, c.y, 2.2, 7) - 0.5) - 0.012 * c.crack
        return hide * (1 - c.skull) + (grain - 0.030) * c.skull + 0.034 * c.hem - (0.030 + 0.040 * bare) * c.eye - 0.05 * c.hole
    old = replace(BONE, base="#C8BDA4", light="#EAE3D0", dark="#756850", rough=0.85, streak=0.0, shine=0.0)
    age = lambda c: 0.55 * smooth(0.45, 0.75, noise(c.x, c.y, 1.6, 12)) * smooth(-1.0, -0.4, c.y3) + 0.5 * smooth(0.36, 0.30, c.z3) + 0.8 * c.crack
    layers = lambda c, h: long["layers"](c, h) + [(0.90 * c.scar, soft(Tone("#3E3C3C", "#5E5B5A", "#1C1B1B"))), (0.8 * c.seam * (1 - bare), dark), (c.skull, old), (np.clip(age(c), 0, 0.6) * c.skull, replace(old, base="#958467", light="#B0A084", dark="#5A4C36")),
                                                  (np.clip(1.2 * c.hem, 0, 0.95), soft(p.trim)), (smooth(0.30, 0.62, c.eye), soft(NOSE)), (smooth(0.25, 0.6, c.hole), soft(NOSE))]
    vs = [float(np.interp(-y, -rows[:, 0], at)) for y in (0.86, 0.74, 0.46, 0.14, -0.20, -0.42, -0.54, -0.63, -0.70, -0.78, -0.88, -1.02, -1.20, -1.40, -1.56, -1.64, -1.68)]
    us = [0, 0.07, 0.14, 0.19, 0.24, 0.29, 0.335, 0.375, 0.41, 0.445, 0.475, 0.5, 0.525, 0.555, 0.59, 0.625, 0.665, 0.71, 0.76, 0.81, 0.86, 0.93, 1]
    parts = [K.surface("Head", base, us, vs, soft(p.fur), relief=relief, layers=layers, closed=True, rims="", weight=1.5)]
    spot = lambda x, y, z: tuple(size(np.array((x, y, z), float)))
    cord = replace(p.trim, base="#6E5034", light="#9A764E", dark="#38261A")
    thong = lambda name, path, r=0.017: roll(name, [spot(*q) for q in path], grow * r, cord, us=5, sides=5, thick=0)
    if not bare:
        parts.append(disc("NosePad", spot(0, -1.640, 0.600), (0, -1, 0.40), 0.130 * grow, [(1, -0.07), (0.92, 0.0), (0.6, 0.012), (0, 0.014)], replace(cord, base="#4A3626", light="#6E5238", dark="#261A12", rough=0.9), 9, edge=lambda d: 1 - 0.18 * np.abs(np.cos(np.radians(d)))))
        for i, y in enumerate((-1.44, -1.28, -1.12, -0.98)):  # the seam down the snout, drawn shut with cord
            z = float(np.interp(-y, [0.96, 1.20, 1.44], [0.862, 0.812, 0.765]))
            parts.append(thong(f"Stitch{i}", [(-0.055, y - 0.03, z - 0.012), (0, y, z + 0.012), (0.055, y + 0.03, z - 0.012)]))
    for s in (-1, 1):
        parts += proud_ear(p, s, spot, frost)
        big = 1 + 0.35 * bare  # an empty eye: a dry dark hollow under the brow
        parts.append(K.shard(f"Hollow{s}", spot(s * (0.235 - 0.02 * bare), -0.925, 0.760), spot(s * (0.475 + 0.04 * bare), -0.715, 0.875), 0.150 * grow * big, soft(NOSE), (s * 0.50, -1.0, 0.16), thick=0.012, belly=0.50, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="", back=True, blunt=0.25))
        if bare:
            for i, (x, y, z, dx, dy, dz) in enumerate(((0.10, -0.47, 1.170, 0, 0.13, 0.030), (0.30, -0.42, 1.165, 0.01, 0.13, 0.030), (0.50, -0.37, 1.085, 0.03, 0.12, 0.030), (0.665, -0.33, 0.93, 0.04, 0.12, 0.0), (0.715, -0.29, 0.75, 0.03, 0.13, 0.0))):  # the hide laced to the skull
                parts.append(thong(f"Lace{s}{i}", [(s * x, y - 0.13, z - 0.045), (s * (x + dx / 2 + 0.012), y - 0.02, z + 0.030), (s * (x + dx), y + dy - 0.03, z + dz)], 0.020))
        else:
            for i, k in enumerate((0.0, 0.5, 1.0)):  # the empty eye sewn over with three crossed thongs
                x, y, z = 0.255 + 0.18 * k, -0.905 + 0.17 * k, 0.775 + 0.085 * k
                parts.append(thong(f"EyeStitch{s}{i}", [(s * (x - 0.025), y + 0.005, z + 0.080), (s * x, y - 0.035, z), (s * (x + 0.030), y - 0.010, z - 0.085)], 0.015))
            for i, (y, x) in enumerate(((-1.42, 0.325), (-1.22, 0.350), (-1.02, 0.388), (-0.82, 0.480), (-0.64, 0.620))):  # the hide laced to the jaw
                parts.append(thong(f"JawLace{s}{i}", [(s * (x - 0.015), y - 0.03, 0.555), (s * (x + 0.018), y, 0.475), (s * (x + 0.004), y + 0.03, 0.400)], 0.017))
        if not bare:  # on the bare skull the ridge over the eye is part of the bone
            brow = [spot(s * 0.11, -0.925, 0.850), spot(s * 0.27, -0.860, 0.915), spot(s * 0.44, -0.735, 0.990), spot(s * 0.60, -0.55, 1.01)]
            parts.append(roll(f"Brow{s}", brow, lambda u: grow * 0.080 * np.sin(np.pi * np.clip(0.18 + 0.74 * u, 0, 1)) ** 0.6, dark, us=9, sides=6, thick=0, **fur(p.tip, None, 0.10, 0.016, 6)))
        teeth = ((0.055, -1.60, 0.10, 0.026), (0.120, -1.575, 0.12, 0.030), (0.262, -1.440, 0.25, 0.062), (0.292, -1.27, 0.12, 0.036), (0.318, -1.12, 0.14, 0.040), (0.350, -0.96, 0.16, 0.044), (0.410, -0.80, 0.13, 0.042))
        for i, (x, y, drop, r) in enumerate(teeth):  # the long tooth third
            parts.append(roll(f"Tooth{s}{i}", [spot(s * x, y, 0.37), spot(s * (x + (0.050 if i == 2 else 0.012)), y - (0.05 if i == 2 else 0.01), 0.335 - 0.45 * drop), spot(s * (x + (0.075 if i == 2 else -0.004)), y + (0.05 if i == 2 else 0.01), 0.325 - drop)], lambda u, r=r: grow * r * (1.02 - u) ** 0.6, BONE, us=5, sides=6, thick=0))
    return parts


def tuft(name, root, tip, wide, p, out, thick=0.05, curl=0.05, glow=0.55):
    """One loose lock of fur growing out of the hide: thin, bent, the coat's own colour, a little paler toward the point."""
    hair = lambda c: noise(c.x * 34, c.y * 3, 1.0, 4)
    return K.shard(name, root, tip, wide, soft(p.fur), out, thick=thick, belly=0.22, curl=curl, us=3, vs=(0, 0.35, 1), rims="lr", back=True, relief=lambda c: 0.030 * hair(c),
                   layers=lambda c, h: [(np.clip(0.10 + glow * smooth(0.1, 1.0, c.v) * (0.3 + 1.1 * hair(c)) + 0.45 * (hair(c) - 0.4), 0, 0.75), soft(p.tip))])


def proud_ear(p, s, spot, frost=0.0):
    """An upright ear turned forward, thick and furred, its hollow dark."""
    hair = lambda c: noise(c.x * 34, c.y * 4, 1.0, 4)
    root, tip = np.array(spot(s * 0.48, -0.10, 1.02)), np.array(spot(s * 0.60, -0.02, 1.74))
    out = np.array((s * 0.36, -1.0, 0.10))
    shape = dict(belly=0.36, us=7, vs=(0, 0.2, 0.4, 0.6, 0.8, 1), back=True, blunt=0.08)
    parts = [K.shard(f"Ear{s}", root, tip, 0.50, soft(p.fur), tuple(out), thick=-0.12, curl=-0.05, rims="btlr", relief=lambda c: 0.024 * hair(c), **shape,
                     layers=lambda c, h: [(np.clip(0.95 * smooth(0.15, 0.05, c.e) * (0.45 + 0.9 * hair(c)), 0, 0.85), soft(p.tip)), (0.92 * smooth(0.075, 0.14, c.e), soft(replace(p.fur, base=p.fur.dark, light=p.fur.dark)))]),
             K.shard(f"EarBack{s}", root + np.array((0, 0.08, 0)), tip + np.array((0, 0.05, -0.02)), 0.49, soft(p.fur), tuple(-out), thick=0.19, curl=0.02, rims="", relief=lambda c: 0.030 * hair(c), layers=lambda c, h: [(np.clip((0.5 + 0.4 * frost) * hair(c), 0, 0.7), soft(p.tip))], **shape)]
    for i, (x, y, z, lean) in enumerate(((0.30, -0.24, 1.17, 0.10), (0.50, -0.30, 1.10, 0.14), (0.70, -0.16, 1.02, 0.20), (0.74, 0.10, 1.00, 0.24), (0.42, 0.16, 1.18, 0.12))):  # fur closing round the root, combed back
        parts.append(tuft(f"EarFur{s}{i}", spot(s * x, y - 0.04, z), spot(s * (x + 0.4 * lean), y + 0.36, z - lean), 0.26, p, (s * x, -0.2, 1.0), 0.06, 0.04))
    return parts


def ruff_locks(p, s, spot, glow=0.55):
    """The cheek ruff: big locks swept back from behind the jaw, each root under the lock before it."""
    made = []
    for i, (t, z, r, long, w) in enumerate(((46, 0.52, 0.76, 0.46, 0.30), (50, 0.34, 0.79, 0.52, 0.32), (52, 0.14, 0.80, 0.56, 0.32), (54, -0.08, 0.82, 0.58, 0.32), (57, -0.30, 0.86, 0.56, 0.30),
                                            (74, 0.70, 0.84, 0.52, 0.34), (78, 0.44, 0.90, 0.58, 0.36), (82, 0.16, 0.94, 0.60, 0.36), (86, -0.12, 0.98, 0.58, 0.34))):
        a, b = math.radians(t) * s, math.radians(t + 21) * s
        made.append(tuft(f"Ruff{s}{i}", spot(math.sin(a) * r, -math.cos(a) * r, z), spot(math.sin(b) * (r + 0.20), -math.cos(b) * (r + 0.20), z - long), w, p, (math.sin(a), -math.cos(a), 0.25), 0.07, 0.03, glow))
    return made


def trophy(p, pelt, grow=1.0, frost=0.0, scars=False, bare=0.0):
    """Head, cheek ruffs and the fur of the neck in three uneven falls."""
    size = lambda x, y, z: (x * grow, (y - 0.2) * grow + 0.2, (z - 0.45) * grow + 0.45)
    wander = lambda th, z: 0.035 * np.sin(np.radians(np.asarray(th)) * 13) + 0.022 * np.sin(np.radians(np.asarray(th)) * 29)
    fall = lambda name, rows, span, us, ragged, wide: pelt(name, [(z, a * grow, b * grow) for z, a, b in rows], span, p, us=us, n=2.5, ragged=ragged, size=wide, bulge=wander)
    parts = trophy_head(p, grow, frost, scars, bare)
    parts += [fall("Neck", [(-1.10, 0.92, 1.10), (-0.60, 0.92, 1.06), (-0.10, 0.84, 0.96), (0.30, 0.72, 0.80)], (52, 308), 33, 0.26, 0.27),
              fall("Scruff", [(-0.56, 1.00, 1.16), (-0.12, 0.96, 1.12), (0.30, 0.88, 1.02), (0.62, 0.74, 0.84)], (66, 294), 31, 0.24, 0.25),
              fall("Nape", [(0.02, 0.96, 1.14), (0.44, 0.93, 1.12), (0.84, 0.82, 0.98), (1.10, 0.60, 0.70), (1.20, 0.40, 0.44)], (86, 274), 25, 0.24, 0.24)]
    for i, (t, z, r, long) in enumerate(((122, 0.42, 1.06, 0.60), (150, 0.52, 1.10, 0.66), (178, 0.40, 1.14, 0.70), (206, 0.54, 1.10, 0.62), (236, 0.40, 1.06, 0.62), (108, -0.14, 1.04, 0.60), (136, -0.20, 1.12, 0.66), (165, -0.10, 1.16, 0.74), (193, -0.22, 1.16, 0.68), (222, -0.12, 1.12, 0.66), (250, -0.18, 1.04, 0.60))):
        a, b = math.radians(t), math.radians(t + 9 * (-1) ** i)  # loose locks across the falls, so no row shows an edge
        parts.append(tuft(f"Loose{i}", size(math.sin(a) * r, -math.cos(a) * r, z), size(math.sin(b) * (r + 0.15), -math.cos(b) * (r + 0.15), z - long), 0.24, p, (math.sin(a), -math.cos(a), 0.25), 0.045, 0.02, 0.22 + 0.5 * frost))
    cord = replace(p.trim, base="#6E5034", light="#9A764E", dark="#38261A")
    if bare:
        down = lambda i: (0.86 - 0.27 * i, 0.84 + 0.17 * math.sin(max(min(i, 3), 0) / 3 * 1.4))  # height and depth along the mane
        parts.append(roll("SpineCord", [size(0, down(i)[1] + 0.13, down(i)[0]) for i in np.linspace(-0.7, 5.9, 12)], grow * 0.034, cord, us=23, sides=5, thick=0, relief=lambda c: 0.008 * np.sin(c.y * 90 + c.u * 6.3)))
        for i in range(6):  # the backbone strung on one cord down the mane
            z, y = down(i)
            w = 0.135 - 0.010 * i
            parts.append(roll(f"Vertebra{i}", [size(-w, y + 0.10, z), size(-w * 0.45, y + 0.17, z + 0.015), size(w * 0.45, y + 0.17, z + 0.015), size(w, y + 0.10, z)], lambda u: grow * (0.050 + 0.030 * np.abs(2 * u - 1) ** 2), BONE, us=7, sides=6, thick=0))
            parts.append(K.shard(f"Spine{i}", size(0, y + 0.16, z + 0.05), size(0, y + 0.40, z - 0.13), 0.12 * grow, BONE, (1, 0, 0), thick=0.045, belly=0.3, us=3, vs=(0, 0.4, 1), rims="lr", back=True, blunt=0.3))
    for i in range(9 if bare else 5):  # the wolf's own teeth on a cord across the brow of the hide
        k = (i - (4 if bare else 2)) / (4 if bare else 2)
        t = math.radians(180 + 74 * k)
        at = size(math.sin(t) * 1.02, -math.cos(t) * 1.20, 0.10 - 0.16 * (1 - k * k))
        parts.append(roll(f"CordTooth{i}", [at, (at[0] * 1.03, at[1] * 1.03, at[2] - 0.10), (at[0] * 1.01, at[1] * 1.01, at[2] - 0.22)], lambda u: grow * 0.042 * (1.02 - u) ** 0.6, BONE, us=4, sides=5, thick=0))
    parts.append(roll("ToothCord", [size(math.sin(math.radians(180 + 82 * k)) * 1.02, -math.cos(math.radians(180 + 82 * k)) * 1.20, 0.13 - 0.16 * (1 - k * k)) for k in np.linspace(-1, 1, 9)], 0.022, cord, us=17, sides=5, thick=0, relief=lambda c: 0.006 * np.sin(c.y * 90 + c.u * 6.3)))
    for s in (-1, 1):
        parts += ruff_locks(p, s, size, 0.55 + 0.7 * frost)
    return parts
