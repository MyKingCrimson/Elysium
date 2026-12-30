"""What is woven or twisted on Lumengard's armour, his and hers: willow, net, rope, cork and tin scales.

Purpose: Aranyi's garden and Thalasys's nets, both halves, from one basket and one rope walk.
Dependencies: plate.py.
Public API: WILLOW, BARK, ROPE, CORK, TIN, OAK, TAR, flat, wicker, netted, tin, staves, bar, rope, cork.
"""
from __future__ import annotations

import math

import numpy as np

import plate as K
from plate import Tone, noise, roll, smooth

WILLOW = Tone("#B98A4C", "#E3BE84", "#5E3F1C", rough=0.80, metal=0.0, streak=0.04, mottle=0.16, shine=0.08, edge=0.4)
BARK = Tone("#6E4A2C", "#99704A", "#38230F", rough=0.85, metal=0.0, streak=0.06, mottle=0.18, edge=0.4)
ROPE = Tone("#B79A66", "#DCC596", "#5E4A28", rough=0.88, metal=0.0, streak=0.0, mottle=0.10, edge=0.3)
CORK = Tone("#B0693A", "#D39764", "#643518", rough=0.90, metal=0.0, streak=0.0, mottle=0.30, edge=0.3)
TIN = Tone("#8D9CA3", "#CFDADE", "#424E55", rough=0.46, metal=0.85, streak=0.0, mottle=0.14, shine=0.16)
OAK = Tone("#8F6238", "#C0925E", "#4A2E16", rough=0.75, metal=0.0, streak=0.05, mottle=0.14, shine=0.10, edge=0.4)
TAR = Tone("#4A3222", "#6E4E38", "#22150C", rough=0.80, metal=0.0, streak=0.0, mottle=0.14)


def flat(colour, metal=0.0):
    """One colour, for painting over another tone."""
    return Tone(colour, colour, colour, rough=0.8, metal=metal, streak=0.0, mottle=0.06, edge=0.0)


def wicker(stake=0.19, high=0.072, sides="", x=None, y=None):
    """dict(relief=, layers=): withies woven over and under upright stakes. sides = the edges that end in a thick border."""
    def parts(c):
        px, py = c.x if x is None else x(c), c.y if y is None else y(c)
        row = np.floor(py / high)
        wave = np.cos(math.pi * (px / stake + row))  # +1 in front of the stake, -1 behind it
        return wave, np.sin(math.pi * (py / high - row)), (np.sin(row * 47.1) * 43758.5) % 1

    def height(c):
        wave, round_, one = parts(c)
        return (0.62 + 0.38 * wave) * np.maximum(round_, 0) ** 0.6

    def relief(c):
        return 0.032 * height(c) + 0.006 * (noise(c.x * 2, c.y * 9, 3, 5) - 0.5)
    return dict(relief=relief, layers=lambda c, h: [(0.80 * smooth(0.42, 0.12, height(c)), flat(WILLOW.dark)), (0.30 * (parts(c)[2] > 0.72), BARK)])


def netted(step=0.26, thick=0.018, over=None):
    """dict(relief=, layers=): a net of knotted cord lying on whatever the plate is made of. over(c) 0..1 = where it lies."""
    def lines(c):
        a, b = (c.x + c.y) / step, (c.x - c.y) / step
        da, db = np.abs(a - np.round(a)) * step * 0.7071, np.abs(b - np.round(b)) * step * 0.7071
        cord = smooth(thick, thick * 0.35, np.minimum(da, db))
        knot = smooth(thick * 2.0, thick * 1.2, np.hypot(da, db))
        return np.maximum(cord, knot) * (1.0 if over is None else over(c)), knot
    return dict(relief=lambda c: 0.020 * lines(c)[0] + 0.012 * lines(c)[1] * lines(c)[0], layers=lambda c, h: [(lines(c)[0], ROPE)])


def tin(wide=0.23, high=0.17, x=None, y=None):
    """dict(relief=, layers=): old tin cut into plates and nailed on in rows, each row over the next like shingles on a boat house."""
    def at(c):
        across, up = c.x if x is None else x(c), c.eb if y is None else y(c)
        row = np.floor(up / high)
        px = (across / wide + 0.5 * (row % 2)) % 1 - 0.5
        t = up / high - row  # 0 at the foot of a plate
        round_ = 0.42 * (np.abs(px) * 2) ** 2.6
        return px, t, round_, (np.sin(np.floor(across / wide + 0.5 * (row % 2)) * 12.9 + row * 78.2) * 43758.5) % 1
    inside = lambda c: smooth(-0.05, 0.05, at(c)[1] - at(c)[2]) * smooth(0.5, 0.46, np.abs(at(c)[0]))
    return dict(relief=lambda c: 0.030 * inside(c) * (1 - 0.7 * at(c)[1]) + 0.007 * at(c)[3], layers=lambda c, h: [(0.85 * (1 - inside(c)), flat("#2B3338")), (0.22 * (at(c)[3] > 0.75), flat("#7A6A58")), (0.45 * smooth(0.20, 0.05, at(c)[1] - at(c)[2]) * inside(c), flat("#CFDADE"))])


def staves(wide=0.19, along="x", x=None):
    """dict(relief=, layers=): oak boards side by side, each its own shade, grain running along them. along = "x": upright boards. x(c) = own place across."""
    def at(c):
        a, b = (c.x if x is None else x(c), c.y) if along == "x" else (c.y, c.x)
        k = np.floor(a / wide)
        t = a / wide - k
        return np.minimum(t, 1 - t) * wide, (np.sin(k * 12.9 + 4.1) * 43758.5) % 1, noise(a * 3.2 + k * 1.7, b * 0.55, 5, 4)
    return dict(relief=lambda c: -0.024 * smooth(0.020, 0.006, at(c)[0]) + 0.010 * at(c)[1] + 0.010 * (at(c)[2] - 0.5), layers=lambda c, h: [(0.38 * at(c)[1], flat(OAK.dark)), (0.40 * smooth(0.60, 0.78, at(c)[2]), flat(OAK.dark)), (0.85 * smooth(0.018, 0.006, at(c)[0]), flat("#2A190C"))])


def bar(name, path, r, tone, us=None, **kw):
    """K.roll with closed ends: an open tube shows a black hole wherever its end is seen."""
    a, b = np.array(path[0], float), np.array(path[-1], float)
    if np.linalg.norm(a - b) < 1e-6:
        return roll(name, path, r, tone, us=us, **kw)
    count = len(path) if us is None else us
    at = np.concatenate([[0, 0.006], np.linspace(0, 1, count)[1:-1], [0.994, 1]])
    thick = r if callable(r) else (lambda u: np.full_like(u, r))
    return roll(name, path, lambda u: thick(u) * np.where((u < 0.003) | (u > 0.997), 0.02, 1.0), tone, us=at, **kw)


def rope(name, path, r=0.040, tone=ROPE, us=None, sides=6, turn=0.095, **kw):
    strands = lambda c: np.abs(np.sin(math.pi * (c.y / turn + c.u * 2)))
    return bar(name, path, r, tone, us=us, sides=sides, relief=lambda c: 0.35 * r * strands(c), layers=lambda c, h: [(0.75 * smooth(0.35, 0.05, strands(c)), flat(tone.dark))], **kw)


def cork(name, at, r=0.070, axis=(1, 0, 0), sides=7):
    """A float of cork on its cord."""
    a, d = np.array(at, float), np.array(axis, float) * r * 0.85
    return roll(name, [tuple(a - d), tuple(a - 0.6 * d), tuple(a), tuple(a + 0.6 * d), tuple(a + d)], lambda u: r * np.interp(u, [0, 0.12, 0.5, 0.88, 1], [0.25, 0.80, 1.0, 0.80, 0.25]), CORK, us=[0, 0.14, 0.5, 0.86, 1], sides=sides)
