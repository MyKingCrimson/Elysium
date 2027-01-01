"""The four other real swords, carved (second round): Rapier, Sabre, Katana, Greatsword.

Purpose: after real ones: a swept hilt of about 1600, the British light cavalry sabre of 1796, a shinogi-zukuri katana, a landsknecht's two-hander.
Dependencies: carve.py, weapons_grand.py (materials, joints), weapons_grand_dark.py (sleeve, crossed).
Public API: WEAPONS. Run: python3 weapons_grand_real.py <out> <Name>
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

import carve as C
from carve import Part, Sheet, Spot, box, cells, curve, ellipsoid, fbm, hammered, mix, noise, rod, section, smooth_max, smooth_min, spline, step
from weapons_grand import A, bronze, cord, iron, lay, leather, rgb, steel, twine, wrap
from weapons_grand_dark import crossed, rings, sleeve


# ---------------------------------------------------------------- blades
class Blade:
    """A forged blade as a lofted skin. back(u) and edge(u) are its two outlines in x, half(t, u) is half its thickness; t runs from back (0) to edge (1)."""

    def __init__(self, z0, length, back, edge, half, knots=(), nicks=(), stations=1500):
        self.z0, self.length, self.back, self.edge, self.half = z0, length, back, edge, half
        self.nicks, self.stations = nicks, stations
        t = np.concatenate([np.linspace(0, 1, 70), np.linspace(0.93, 1, 8), np.linspace(0, 0.05, 5)] + [np.array([k - 0.004, k, k + 0.004]) for k in knots])
        self.t = np.unique(np.round(np.clip(t, 0, 1), 4))

    def place(self, p):
        """u along the blade, t across it, and the distance to the edge."""
        u = np.clip((p[:, 2] - self.z0) / self.length, 0, 1)
        b, e = self.back(u), self.edge(u)
        return u, np.clip((p[:, 0] - b) / np.maximum(e - b, 1e-3), 0, 1), e - p[:, 0]

    def mesh(self):
        us, t = np.linspace(0, 1, self.stations), np.concatenate([self.t, self.t[::-1]])
        face = np.concatenate([np.ones(len(self.t)), -np.ones(len(self.t))])
        u, q = np.meshgrid(us, t, indexing="ij")
        sign = np.broadcast_to(face, u.shape)
        fu, fq = u.ravel(), q.ravel()
        b, e = self.back(fu), self.edge(fu)
        chip = sum(np.exp(-((fu - at) * self.length / 0.02) ** 2) * dp for at, dp in self.nicks) * np.clip((fq - 0.8) / 0.2, 0, 1) if self.nicks else 0 * fu
        p = np.stack([b + (e - b) * fq - chip, sign.ravel() * np.maximum(self.half(fq, fu), 0.0012), self.z0 + fu * self.length], -1).astype(np.float32)
        p[:, 1] += sign.ravel() * (0.0008 * fbm(p, 5, 3, 2) + 0.0002 * fbm(p, 40, 2, 1, (0.3, 1, 3)))
        m, n = u.shape
        i, j = np.meshgrid(np.arange(m - 1), np.arange(n), indexing="ij")
        k = lambda a_, b_: (a_ * n + b_ % n).ravel()
        quads = np.stack([k(i, j), k(i, j + 1), k(i + 1, j + 1), k(i + 1, j)], -1)
        faces = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
        fine = (np.where((fq > 0.99) | (fq < 0.01), 1.2, 0) - 3 * chip / 0.01).astype(np.float32)
        return p, faces, np.tile(A([0, 0, 1], np.float32), (len(p), 1)), fine, fine * 0.3

    def part(self, paint, triangles, weight=1.0):
        def near(p):  # only for the dirt where other parts touch it
            return np.maximum(np.maximum(self.back(0 * p[:, 2]) - p[:, 0], p[:, 0] - self.edge(0 * p[:, 2])), np.abs(p[:, 1]) - 0.04)
        return Part("Blade", (0, 0, 0), (0, 0, 0), near, None, paint, triangles, weight=weight, mesh=self.mesh)


def polish(s: Spot, e, keen=0.02, seed=0, lo="9b9da0", hi="bcbec0", along=False, age=1.0):
    """Steel that is looked after: calm and bright, a little oil, a few brown freckles, a keen line at the edge (e = distance to it)."""
    across = fbm(s.p, 30, 3, seed + 1, (7, 1, 0.16) if along else (0.16, 1, 7))
    cloud, spots = fbm(s.p, 2.4, 4, seed + 3, (1, 1, 0.6)), fbm(s.p, 55, 3, seed + 5)
    c = mix(rgb(lo)[None], rgb(hi)[None], np.clip(0.5 + 0.12 * across + 0.6 * cloud, 0, 1)[:, None])
    oil = step(0.12, 0.5, cloud + 0.35 * spots)
    c = lay(c, rgb("66686c"), oil * 0.3)
    freckle = step(0.44, 0.64, spots + 0.5 * cloud) * age
    c = lay(c, rgb("4a4038"), freckle * 0.55)
    line = step(keen * 1.25, keen * 0.9, e)
    c = lay(c, rgb("d2d4d6"), line * 0.85)
    return c, 0.21 + 0.035 * across + 0.12 * oil + 0.35 * freckle - 0.1 * line, 1 - 0.6 * freckle


def bars(p, *paths):
    """Several forged bars welded into one hilt: (points, radius or radii, squash)."""
    d = None
    for points, r, squash in paths:
        q = spline(points, 40)
        radii = np.interp(np.linspace(0, 1, 40), np.linspace(0, 1, len(r)), r) if hasattr(r, "__len__") else np.full(40, r)
        one, _ = rod(p, q, radii, squash)
        d = one if d is None else smooth_min(d, one, 0.03)
    return d


def dull(s: Spot):
    """Hilt iron left dark, so that only the blade shines; hands keep its edges grey."""
    c, r, m = steel(s)
    return lay(c * 0.36, rgb("7b7c7e"), step(0.3, 0.9, s.edge) * 0.55), np.clip(r + 0.14, 0, 1), m


fine_steel = lambda p, d: d + 0.0022 * fbm(p, 14, 3, 1) + 0.001 * fbm(p, 60, 2, 2)


# ================================================================ Rapier
def rapier():
    """A swept hilt of about 1600: two tiers of rings round a blunt ricasso, arms, a knuckle bow, one long straight quillon, wire on the grip."""
    w = curve((0, 0.062), (0.13, 0.062), (0.15, 0.055), (0.9, 0.028), (0.975, 0.014), (1, 0.001))
    deep = curve((0, 0.044), (0.15, 0.04), (0.5, 0.03), (0.95, 0.018), (1, 0.001))

    def half(t, u):
        a = np.abs(2 * t - 1)
        blunt = step(0.16, 0.125, u)
        diamond = np.interp(a, (0, 0.05, 0.75, 1), (1, 0.93, 0.34, 0.03))
        groove = 0.5 * np.sqrt(np.clip(1 - (a / 0.3) ** 2, 0, 1)) * step(0.02, 0.05, u) * step(0.36, 0.3, u)
        return deep(u) * (diamond * (1 - blunt) + blunt * np.interp(a, (0, 0.8, 1), (0.85, 0.8, 0.4)) - groove)
    blade = Blade(0.58, 3.47, lambda u: -w(u), w, half, (0.35, 0.5, 0.65), ((0.44, 0.006), (0.58, 0.004), (0.71, 0.005)))

    def paint(s):
        u, t, e = blade.place(s.p)
        edge = np.where(u > 0.15, np.minimum(e, 2 * w(u) - e), 9)
        c, r, m = polish(s, edge, 0.008, 2)
        c = lay(c, rgb("35302b"), step(0.66, 0.34, np.abs(2 * t - 1) * 2.4) * step(0.36, 0.32, u) * 0.55)  # old dirt sleeps in the groove
        return lay(c, rgb("2b2724"), step(0.1, 0.0, s.p[:, 2] - 0.62) * 0.5), r, m

    def hilt(p):
        q = p.copy()
        q[:, 1] = np.abs(q[:, 1])
        k = p.copy()
        k[:, 0] = np.abs(k[:, 0])
        d = bars(p, ([(-0.76, 0, 0.215), (-0.5, 0, 0.18), (-0.2, 0, 0.15), (0, 0, 0.15), (0.2, 0, 0.15), (0.34, 0, 0.1), (0.4, 0, -0.06), (0.37, 0, -0.24), (0.22, 0, -0.4), (0.05, 0, -0.45)], (0.036, 0.03, 0.033, 0.045, 0.036, 0.03, 0.036, 0.04, 0.032, 0.024), 1.0))
        d = smooth_min(d, bars(k, ([(0.19, 0, 0.15), (0.235, 0, 0.3), (0.18, 0, 0.45), (0.05, 0, 0.5)], 0.028, 1.0)), 0.014)
        d = smooth_min(d, bars(q, ([(-0.2, 0.0, 0.16), (-0.17, 0.22, 0.17), (0, 0.33, 0.18), (0.17, 0.22, 0.17), (0.2, 0.0, 0.16)], (0.026, 0.028, 0.036, 0.028, 0.026), 1.0),
                               ([(-0.2, 0.0, 0.41), (-0.14, 0.16, 0.4), (0, 0.235, 0.385), (0.14, 0.16, 0.4), (0.2, 0.0, 0.41)], (0.024, 0.025, 0.031, 0.025, 0.024), 1.0)), 0.014)
        one = bars(p, ([(0.2, 0.02, 0.16), (0.3, 0.19, 0.04), (0.38, 0.05, -0.12)], 0.024, 1.0), ([(-0.19, -0.02, 0.17), (-0.02, -0.26, 0.05), (0.24, -0.2, -0.05), (0.38, -0.03, -0.14)], 0.024, 1.0))  # the two sides differ: thumb and fingers
        d = smooth_min(d, one, 0.014)
        d = smooth_min(d, ellipsoid(p, (-0.79, 0, 0.222), (0.062, 0.052, 0.052)), 0.02)
        for y, z, r in ((0.33, 0.18, 0.05), (0.235, 0.385, 0.042)):
            d = smooth_min(d, ellipsoid(q, (0, y, z), (r * 1.3, r, r)), 0.012)
        return smooth_min(d, box(p, (0, 0, 0.155), (0.085, 0.062, 0.05), 0.02), 0.02)

    def hilt_detail(p, d):
        q = np.abs(p[:, 1])
        for x in (0.085, -0.085):
            d = d + 0.008 * np.exp(-((p[:, 0] - x) / 0.007) ** 2) * (q > 0.15)
        for x in (-0.7, -0.67):
            d = d + 0.01 * np.exp(-((p[:, 0] - x) / 0.006) ** 2)
        return fine_steel(p, d)
    width = curve((-0.44, 0.052), (-0.12, 0.08), (0.12, 0.058))
    grip = lambda p: np.maximum(section(p[:, 0], p[:, 1], width(p[:, 2]), width(p[:, 2]) * 0.86), np.maximum(p[:, 2] - 0.12, -0.44 - p[:, 2]))

    def wire(s):
        c, r, m = dull(s)
        return lay(c * 1.1, rgb("1d1a18"), step(0.1, 0.7, s.hollow)), r + 0.06, m

    def pommel(p):
        a, r = np.arctan2(p[:, 1], p[:, 0]), np.hypot(p[:, 0], p[:, 1])
        size = curve((-0.7, 0.0), (-0.69, 0.032), (-0.655, 0.036), (-0.63, 0.09), (-0.56, 0.122), (-0.49, 0.09), (-0.45, 0.05), (-0.42, 0.058))(p[:, 2])
        flute = 0.012 * np.abs(np.cos(a * 5 + p[:, 2] * 6)) * step(-0.65, -0.6, p[:, 2]) * step(-0.47, -0.5, p[:, 2])
        return np.maximum((r - size + flute) * 0.75, np.maximum(p[:, 2] + 0.42, -0.7 - p[:, 2]))
    return C.fit([blade.part(paint, 560),
            Part("Hilt", (-0.88, -0.4, -0.5), (0.46, 0.4, 0.56), hilt, hilt_detail, dull, 2900, 0.0055, 1.1, ("Grip",)),
            Part("Grip", (-0.11, -0.1, -0.46), (0.11, 0.1, 0.14), grip, lambda p, d: rings(p, twine(p, d, 0.027, 0.0125), -0.415, 0.09, width=0.012, height=0.02), wire, 260, 0.0036, 1.2, ("Hilt", "Pommel"), True),
            Part("Pommel", (-0.14, -0.14, -0.73), (0.14, 0.14, -0.41), pommel, fine_steel, dull, 420, 0.0045, 1.1, ("Grip",))], 1.3, (-0.7, -0.88), (-0.42, -0.52), (0.06, 0.48), (0.15, 0.6))


# ================================================================ Sabre
def sabre():
    """The light cavalry sabre of 1796: a blade that widens to a hatchet point, one broad fuller, an iron stirrup hilt, a ribbed leather grip."""
    c = lambda u: -0.56 * np.clip(u, 0, 1) ** 1.9
    right = curve((0, 0.11), (0.5, 0.112), (0.74, 0.13), (0.87, 0.142), (0.94, 0.118), (0.98, 0.052), (1, -0.07))
    left = curve((0, 0.11), (0.5, 0.105), (0.85, 0.1), (1, 0.075))

    def half(t, u):
        thin = np.interp(u, (0, 0.6, 0.9, 1), (0.05, 0.036, 0.022, 0.006))
        wedge = np.interp(t, (0, 0.02, 0.1, 0.62, 0.94, 1), (0.82, 1, 1, 0.72, 0.16, 0.02))
        scoop = 0.52 * np.sqrt(np.clip(1 - ((t - 0.35) / 0.25) ** 2, 0, 1)) * step(0.05, 0.085, u) * step(0.86, 0.78, u)
        return thin * (wedge - scoop)
    blade = Blade(0.6, 2.87, lambda u: c(u) - left(u), lambda u: c(u) + right(u), half, (0.1, 0.6, 0.94), ((0.52, 0.008), (0.63, 0.012), (0.66, 0.006), (0.78, 0.009)))

    def paint(s):
        u, t, e = blade.place(s.p)
        col, r, m = polish(s, np.where(u > 0.1, e, 9), 0.016, 5)
        groove = step(0.25, 0.19, np.abs(t - 0.35)) * step(0.06, 0.1, u) * step(0.85, 0.78, u)
        col = lay(col, rgb("5b5a5a"), groove * 0.35)
        return lay(col, rgb("2b2724"), step(0.12, 0.0, s.p[:, 2] - 0.64) * 0.6), r + 0.08 * groove, m

    def hilt(p):
        d = bars(p, ([(-0.05, 0, 0.27), (0.1, 0, 0.275), (0.26, 0, 0.265), (0.385, 0, 0.19), (0.42, 0, 0.0), (0.36, 0, -0.24), (0.17, 0, -0.45), (-0.04, 0, -0.5)], (0.03, 0.03, 0.029, 0.029, 0.028, 0.026, 0.025, 0.026), 1.75),
                    ([(0.05, 0, 0.27), (-0.16, 0, 0.265), (-0.29, 0, 0.19), (-0.32, 0, 0.09), (-0.25, 0, 0.045)], (0.032, 0.03, 0.03, 0.034, 0.014), 1.4),
                    ([(-0.06, 0, 0.24), (-0.105, 0, 0.0), (-0.1, 0, -0.2), (-0.14, 0, -0.38), (-0.1, 0, -0.5)], (0.026, 0.026, 0.028, 0.05, 0.05), 1.9))
        y = np.abs(p[:, 1])
        tall = np.hypot(p[:, 0] * 1.0, np.maximum(np.abs(p[:, 2] - 0.28) - 0.15, 0)) - 0.072 + 0.018 * np.abs(p[:, 2] - 0.28) / 0.2
        d = smooth_min(d, np.maximum(np.abs(y - 0.082) - 0.016, tall), 0.012)
        return smooth_min(d, box(p, (0, 0, 0.27), (0.12, 0.085, 0.032), 0.015), 0.015)
    def hilt_detail(p, d):
        tall = np.hypot(p[:, 0], np.maximum(np.abs(p[:, 2] - 0.28) - 0.15, 0)) - 0.072 + 0.018 * np.abs(p[:, 2] - 0.28) / 0.2
        on = step(0.09, 0.094, np.abs(p[:, 1]))
        d = d + 0.006 * np.exp(-((tall + 0.02) / 0.005) ** 2) * on  # a line cut round the langet, and the maker's wedge
        mark = np.maximum(np.abs(p[:, 0]) - 0.014 * np.clip((p[:, 2] - 0.3) / 0.07, 0, 1), np.abs(p[:, 2] - 0.335) - 0.035)
        return fine_steel(p, d) + hammered(p, 0.12, 0.0025, 2) + 0.007 * step(0.004, -0.004, mark) * on
    mid = lambda z: -0.02 - 0.06 * np.clip(-z - 0.12, 0, 1)
    shift = lambda p: np.stack([p[:, 0] - mid(p[:, 2]), p[:, 1], p[:, 2]], -1)
    width = curve((-0.46, 0.078), (-0.12, 0.094), (0.24, 0.078))
    grip = lambda p: np.maximum(section(shift(p)[:, 0], p[:, 1], width(p[:, 2]), width(p[:, 2]) * 0.84), np.maximum(p[:, 2] - 0.25, -0.46 - p[:, 2]))

    def ribs(p, d):
        k = np.abs(((p[:, 2] + 0.12 * p[:, 0]) / 0.088) % 1 - 0.5) * 2
        return d - 0.016 * np.sqrt(np.clip(1 - k ** 2, 0, 1)) + 0.0035 * fbm(p, 20, 3, 1) + 0.004 * np.clip(fbm(p, 9, 2, 3), 0, 1)
    knot = lambda p: np.stack([(p[:, 0] - 0.4) * 1.0 + 0.1 * (p[:, 2] + 0.1), p[:, 1], p[:, 2]], -1)
    strap = lambda p: np.maximum(section(knot(p)[:, 0], p[:, 1], 0.045, 0.066, 2.6), np.abs(p[:, 2] + 0.05) - 0.085)
    return C.fit([blade.part(paint, 760),
            Part("Hilt", (-0.4, -0.13, -0.58), (0.48, 0.13, 0.54), hilt, hilt_detail, steel, 1500, 0.0055, 1.1, ("Grip", "Strap")),
            Part("Grip", (-0.18, -0.12, -0.48), (0.12, 0.12, 0.27), grip, ribs, lambda s: leather(s, "241d1a", 2, step(0.4, 0.1, np.abs(s.p[:, 2] + 0.1))), 420, 0.0048, 1.2, ("Hilt",), True),
            Part("Strap", (0.3, -0.1, -0.16), (0.5, 0.1, 0.06), strap, lambda p, d: wrap(knot(p), d, 0.06, 0.012, 0.1) + 0.004 * fbm(p, 20, 3, 2), lambda s: leather(s, "3a2a20", 4), 180, 0.0045, 1.0, (), True)], 1.25, (-0.58, -0.72), (-0.46, -0.57), (0.2, 0.51), (0.27, 0.6))


# ================================================================ Katana
def katana():
    """Shinogi-zukuri: a true ridge line, a crisp point, a clouded temper line, silk over ray skin, a lobed iron tsuba."""
    bend = lambda u: -0.36 * np.clip(u, 0, 1) ** 1.9
    wide = lambda u: 0.084 * (1 - 0.22 * u)

    def edge(u):
        tip = np.clip((u - 0.945) / 0.055, 0, 1)
        return bend(u) + wide(u) * (1 - 1.96 * tip ** 2.1)

    def half(t, u):
        tip = np.clip((1 - u) / 0.055, 0, 1)
        body = np.interp(t, (0, 0.06, 0.34, 0.97, 1), (0.1, 0.74, 1, 0.07, 0.02))
        flat = np.interp(t, (0, 0.08, 0.3, 1), (0.1, 0.8, 0.95, 0.02))
        on = step(1.0, 0.94, tip)
        groove = 0.22 * np.clip(1 - ((t - 0.2) / 0.065) ** 2, 0, 1) * step(0.72, 0.7, u)
        return 0.043 * (1 - 0.3 * u) * ((body - groove) * (1 - on) + flat * on * np.sqrt(tip))
    blade = Blade(0.64, 3.04, lambda u: bend(u) - wide(u), edge, half, (0.06, 0.135, 0.265, 0.34), ((0.48, 0.004), (0.69, 0.005)), 1800)

    def paint(s):
        u, t, e = blade.place(s.p)
        col, r, m = polish(s, np.where(u > 0.04, e, 9), 0.006, 7, "84878b", "a3a6aa", True, 0.0)
        grain = fbm(s.p, 26, 4, 11, (1, 1, 0.16))
        col = col * (1 + 0.1 * grain * (t > 0.34))[:, None]
        wave = 0.043 + 0.014 * np.sin(u * 61) * np.sin(u * 23 + 1) + 0.008 * np.sin(u * 143 + 1) + 0.03 * (noise(s.p, 5, 9) - 0.5) + 0.006 * fbm(s.p, 34, 3, 4)
        hard = step(0.004, -0.004, e - wave) * step(0.02, 0.05, u)
        mist = np.exp(-((e - wave) / 0.007) ** 2) * step(0.02, 0.05, u)
        col = lay(lay(col, rgb("c9cbcc"), hard * 0.65), rgb("e4e5e5"), mist * 0.7)  # the temper line: white, cloudy, a bright rim
        r = r * (1 - hard) + hard * 0.4
        burnished = step(0.35, 0.33, t) * (u < 0.945)
        col, r = lay(col, rgb("6f7379"), burnished * 0.5), r * (1 - burnished) + 0.12 * burnished
        col = lay(col, rgb("4a4b4e"), step(0.07, 0.03, np.abs(t - 0.2)) * step(0.72, 0.7, u) * 0.5)
        r = r + 0.14 * step(0.07, 0.03, np.abs(t - 0.2)) * step(0.72, 0.7, u)
        line = np.exp(-((u - 0.945) / 0.0009) ** 2) * (t > 0.3)
        return lay(col, rgb("dadcde"), line * 0.8), r, m

    def tsuba(p):
        a, r = np.arctan2(p[:, 1] * 1.08, p[:, 0]), np.hypot(p[:, 0], p[:, 1] * 1.08)
        rim = 0.245 + 0.022 * np.abs(np.cos(2 * a + math.pi / 2)) ** 0.5
        y = np.abs(p[:, 2] - 0.262)
        lip = 0.012 * step(-0.034, -0.024, r - rim)
        d = np.maximum(r - rim, y - 0.019 - lip)
        for side, x, w in ((1, 0.155, 0.05), (-1, 0.158, 0.038)):  # two openings: the small knife on one side, the pin on the other
            hole = np.hypot((p[:, 0] - side * x) * 1.9, np.maximum(np.abs(p[:, 1]) - w * 0.7, 0)) - 0.045
            d = smooth_max(d, -hole, 0.006)
        return d

    def tsuba_detail(p, d):
        r = np.hypot(p[:, 0], p[:, 1])
        return d + 0.006 * np.abs(fbm(p, 15, 3, 4)) + hammered(p, 0.06, 0.003, 2) + 0.004 * np.exp(-((r - 0.14) / 0.005) ** 2)

    def brass(s):
        return bronze(s, 0.4 + 0 * s.edge, 4, 0.35)
    habaki = lambda p: np.maximum(section(p[:, 0], p[:, 1], 0.1, 0.055, 3.2), np.maximum(0.27 - p[:, 2], p[:, 2] - 0.375 + 0.2 * np.clip(-p[:, 0], 0, 1)))
    collar = lambda p: smooth_min(np.maximum(section(p[:, 0], p[:, 1], 0.118, 0.078, 2.4), np.abs(p[:, 2] - 0.262) - 0.034), np.maximum(section(p[:, 0], p[:, 1], 0.108, 0.072, 2.4), np.abs(p[:, 2] - 0.2) - 0.045), 0.006)
    mid = lambda z: -0.012 - 0.05 * np.clip(-z, 0, 1) ** 2
    shift = lambda p: np.stack([p[:, 0] - mid(p[:, 2]), p[:, 1], p[:, 2]], -1)
    width = curve((-0.76, 0.09), (-0.25, 0.082), (0.18, 0.096))
    grip = lambda p: np.maximum(section(shift(p)[:, 0], p[:, 1], width(p[:, 2]), width(p[:, 2]) * 0.72, 2.3), np.maximum(p[:, 2] - 0.18, -0.74 - p[:, 2]))
    silk = lambda p: crossed(shift(p), 0.1, 0.07, 0.235)

    def grip_detail(p, d):
        on = silk(p)
        near, _ = cells(p, 0.017, 3)
        fray = np.clip(fbm(p, 16, 2, 6) - 0.3, 0, 1) * 0.02
        return d - 0.024 * np.sqrt(np.clip(on, 0, 1)) - 0.005 * np.sqrt(np.clip(1 - (near / 0.5) ** 2, 0, 1)) * (on < 0.05) + fray * (on > 0.2)

    def grip_paint(s):
        on = step(0.12, 0.3, silk(s.p))
        a, sheen = cord(s, "24262c", 3), fbm(s.p, 70, 2, 5)
        worn = step(0.25, 0.9, s.edge) * step(0.45, 0.1, np.abs(s.p[:, 2] + 0.05))
        a = lay(a[0], rgb("5a5b60"), worn * 0.45)
        skin_ = mix(rgb("a39b87")[None], rgb("c9c1ab")[None], np.clip(0.5 + 0.2 * sheen + 0.5 * s.edge, 0, 1)[:, None])
        skin_ = lay(skin_, rgb("3a3329"), step(0.1, 0.8, s.hollow) * 0.8)
        return mix(skin_, a, on[:, None]), 0.5 + 0.3 * on, 0 * on

    def cap(p):
        q = shift(p)
        return np.maximum(section(q[:, 0], q[:, 1], 0.104, 0.076, 2.4) + 0.5 * np.clip(-0.78 - p[:, 2], 0, 1) ** 1.0, np.maximum(p[:, 2] + 0.7, -0.825 - p[:, 2]))
    dark = lambda s: iron(s, 6, 0.55, 0.35, "1f1f21")
    return C.fit([blade.part(paint, 900),
            Part("Tsuba", (-0.3, -0.28, 0.21), (0.3, 0.28, 0.31), tsuba, tsuba_detail, dark, 760, 0.005, 1.1, ("Collars",)),
            Part("Collars", (-0.14, -0.1, 0.14), (0.14, 0.1, 0.49), lambda p: np.minimum(habaki(p), collar(p)), lambda p, d: fine_steel(p, d) + 0.004 * np.exp(-((p[:, 2] - 0.35) / 0.004) ** 2), brass, 260, 0.0045, 1.0, ("Tsuba", "Blade")),
            Part("Grip", (-0.19, -0.11, -0.76), (0.13, 0.11, 0.2), grip, grip_detail, grip_paint, 520, 0.0042, 1.3, ("Collars", "Cap"), True),
            Part("Cap", (-0.18, -0.1, -0.84), (0.1, 0.1, -0.68), cap, lambda p, d: fine_steel(p, d) + hammered(p, 0.06, 0.003, 2), dark, 200, 0.0045, 1.0, ("Grip",))], 1.12, (-0.84, -0.78), (-0.7, -0.62), (0.18, 0.5), (0.262, 0.6))


# ================================================================ Greatsword
def greatsword():
    """The landsknecht's two-hander: a broad parallel blade, a leathered ricasso between guard and parrying lugs, side rings, curled quillons."""
    maker = Sheet(-0.3, 0.3, 1.5, 2.5, 0.002)  # the smith's name in wedges
    for at, far, turn in (((-0.07, 1.86), 0.15, 0.0), ((0.0, 1.86), 0.15, 0.0), ((-0.1, 1.68), 0.17, math.pi / 2), ((0.07, 1.8), 0.11, 0.7), ((-0.03, 1.64), 0.1, 0.0), ((0.045, 1.64), 0.1, -0.5)):
        maker.shape(C.wedge((at[0], at[1] + 0.3), far, turn, 0.062))
    maker = maker.relief(0.012)
    w = curve((0, 0.13), (0.14, 0.13), (0.165, 0.19), (0.6, 0.18), (0.88, 0.166), (0.93, 0.142), (0.965, 0.1), (0.988, 0.048), (1, 0.001))
    deep = curve((0, 0.07), (0.3, 0.058), (0.9, 0.034), (1, 0.003))

    def half(t, u):
        a = np.abs(2 * t - 1)
        bevel = np.interp(a, (0, 0.6, 0.96, 1), (1, 0.9, 0.14, 0.02))
        two = np.sqrt(np.clip(1 - ((a - 0.24) / 0.15) ** 2, 0, 1)) * 0.46 * step(0.27, 0.3, u) * step(0.56, 0.51, u)
        mark = 0.1 * maker((2 * t - 1) * w(u), 0.62 + 4.52 * u) * (np.abs(2 * t - 1) < 0.9)
        return deep(u) * (bevel - two - mark)
    blade = Blade(0.62, 4.52, lambda u: -w(u), w, half, (0.2, 0.305, 0.455, 0.5, 0.545, 0.695, 0.8), ((0.36, 0.01), (0.58, 0.01), (0.63, 0.022), (0.66, 0.012), (0.69, 0.026), (0.705, 0.012), (0.75, 0.017), (0.81, 0.009)))

    def paint(s):
        u, t, e = blade.place(s.p)
        c, r, m = polish(s, np.where(u > 0.17, np.minimum(e, 2 * w(u) - e), 9), 0.02, 9, "8b8d90", "b1b3b5")
        groove = step(0.17, 0.12, np.abs(np.abs(2 * t - 1) - 0.24)) * step(0.27, 0.3, u) * step(0.56, 0.52, u)
        struck = np.exp(-((u - 0.69) / 0.09) ** 2) * step(0.09, 0.0, np.minimum(e, 2 * w(u) - e))
        hacked = step(0.1, 0.3, fbm(s.p, 24, 3, 31, (0.5, 1, 2.6))) * struck
        c, r = lay(c, rgb("5f6062"), hacked * 0.7), r + 0.2 * hacked
        c = lay(c, rgb("2a2623"), maker(s.p[:, 0], s.p[:, 2]) * 0.85)
        return lay(c, rgb("45413d"), groove * 0.5), r + 0.1 * groove, m
    frame = (-0.65, 0.65, 0.85, 1.65)
    lug = Sheet(*frame)
    for side in (1, -1):
        tall = 1.0 if side > 0 else 0.84  # one lug lost its tip and was filed clean again
        lug.shape([(side * float(x), float(z)) for x, _, z in spline([(x, 0, z) for x, z in ((0.0, 0.98), (0.14, 1.0), (0.3, 1.06), (0.12 + 0.4 * tall, 1.14 + 0.34 * (tall - 0.5)), (0.1 + 0.36 * tall, 1.2 + 0.24 * tall), (0.33, 1.235), (0.2, 1.25), (0.15, 1.34), (0.0, 1.34))], 60)])
    lug = lug.distance()

    def lugs(p):
        f = lug(p[:, 0], p[:, 2])
        y = np.abs(p[:, 1])
        d = np.maximum((y - 0.012 - 0.42 * np.clip(-f, 0, 0.14)) * 0.92, f)
        d = np.maximum(d, y - 0.078)
        seat = smooth_max(section(p[:, 0], p[:, 1], 0.2, 0.088, 3.0), np.abs(p[:, 2] - 1.13) - 0.13 - 0.05 * np.clip(1 - np.abs(p[:, 0]) / 0.2, 0, 1), 0.02)
        return smooth_min(d, seat, 0.05)
    fold_ = lambda p: p * A([1, 0, 1], np.float32) + np.stack([0 * p[:, 0], np.abs(p[:, 1]), 0 * p[:, 0]], -1)

    def guard(p):
        k, q = p.copy(), fold_(p)
        k[:, 0] = np.abs(k[:, 0])
        d = bars(k, ([(0, 0, 0.35), (0.35, 0, 0.34), (0.68, 0, 0.33), (0.88, 0, 0.37), (0.98, 0, 0.44), (1.02, 0, 0.54), (0.99, 0, 0.64), (0.91, 0, 0.69), (0.83, 0, 0.67), (0.79, 0, 0.6), (0.82, 0, 0.535), (0.88, 0, 0.54)], (0.07, 0.05, 0.046, 0.046, 0.044, 0.042, 0.038, 0.034, 0.031, 0.028, 0.025, 0.028), 0.9))
        d = smooth_min(d, bars(q, ([(-0.27, 0.0, 0.345), (-0.22, 0.26, 0.34), (0, 0.39, 0.335), (0.22, 0.26, 0.34), (0.27, 0.0, 0.345)], (0.034, 0.035, 0.044, 0.035, 0.034), 1.0)), 0.016)
        d = smooth_min(d, ellipsoid(q, (0, 0.395, 0.335), (0.075, 0.055, 0.055)), 0.014)
        return smooth_min(d, box(p, (0, 0, 0.35), (0.17, 0.11, 0.075), 0.03), 0.03)

    def guard_detail(p, d):
        x = np.abs(p[:, 0])
        for at in (0.18, 0.205, 0.5, 0.53, 0.56):
            d = d + 0.01 * np.exp(-((x - at) / 0.008) ** 2) * (np.abs(p[:, 1]) < 0.08)
        return fine_steel(p, d) + hammered(p, 0.1, 0.003, 3)
    width = curve((-1.3, 0.07), (-0.9, 0.088), (-0.5, 0.104), (-0.1, 0.096), (0.3, 0.08))

    def pommel(p):
        a, r = np.arctan2(p[:, 1], p[:, 0]), np.hypot(p[:, 0], p[:, 1])
        k = (a / (math.pi / 4) + 0.5) % 1 - 0.5
        size = curve((-1.62, 0.0), (-1.61, 0.035), (-1.57, 0.042), (-1.545, 0.1), (-1.45, 0.168), (-1.37, 0.15), (-1.29, 0.085), (-1.26, 0.08))(p[:, 2])
        return np.maximum((r * np.cos(k * math.pi / 4) - size) * 0.72, np.maximum(p[:, 2] + 1.26, -1.62 - p[:, 2]))
    flat = curve((0.4, 0.152), (1.1, 0.152))
    return C.fit([blade.part(paint, 760),
            Part("Lugs", (-0.6, -0.12, 0.92), (0.6, 0.12, 1.52), lugs, lambda p, d: fine_steel(p, d) + hammered(p, 0.11, 0.004, 5), steel, 640, 0.0062, 1.0, ("Blade",)),
            sleeve("Ricasso", 0.42, 1.0, flat, None, "strap", "35261d", squash=0.6, tris=260, over=0.012, pitch=0.16, weight=1.0),
            Part("Guard", (-1.1, -0.48, 0.24), (1.1, 0.48, 0.72), guard, guard_detail, steel, 2300, 0.0068, 1.05, ("GripHigh", "Ricasso")),
            sleeve("GripHigh", -0.5, 0.3, width, None, "twine", "3a3022", tris=300, over=0.014, pitch=0.05, weight=1.0),
            sleeve("GripLow", -1.28, -0.5, width, None, "strap", "2c211b", tris=300, over=0.012, pitch=0.15, weight=1.0),
            Part("Ring", (-0.17, -0.15, -0.56), (0.17, 0.15, -0.44), lambda p: np.maximum(np.hypot(p[:, 0], p[:, 1] / 0.9) - 0.135, np.abs(p[:, 2] + 0.5) - 0.032), lambda p, d: rings(p, d, -0.5), steel, 120, 0.0055, 1.0, ("GripHigh", "GripLow")),
            Part("Pommel", (-0.2, -0.2, -1.66), (0.2, 0.2, -1.24), pommel, lambda p, d: fine_steel(p, d), steel, 340, 0.0055, 1.0, ("GripLow",))], 1.04, (-1.62, -1.64), (-1.26, -1.27), (0.28, 0.54), (0.35, 0.62))


WEAPONS = {"Rapier": rapier, "Sabre": sabre, "Katana": katana, "Greatsword": greatsword}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    for name in sys.argv[2].split(","):
        print(name, C.build(name, WEAPONS[name](), out), "triangles", flush=True)
