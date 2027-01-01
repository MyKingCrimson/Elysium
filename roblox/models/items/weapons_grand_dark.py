"""The other five dark fantasy weapons, carved (second round): Drakespine, GraveScythe, Doubletide, Battleaxe, Gatekey.

Purpose: as weapons_grand.py, whose materials and joints it shares. Dependencies: carve.py, weapons_grand.py.
Public API: WEAPONS. Run: python3 weapons_grand_dark.py <out> <Name>
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

import carve as C
from carve import Part, Sheet, Spot, box, cells, curve, ellipsoid, fbm, hammered, mix, noise, rod, section, smooth_max, smooth_min, spline, step
from weapons_grand import A, cord, iron, lay, leather, rgb, twine, wrap

NOTHING = lambda p: 0 * p[:, 0]


# ---------------------------------------------------------------- shared
def honed(s: Spot, c, r, m, e, width, seed=0, lo="77756f", hi="a9a7a1", stretch=(0.4, 1, 6)):
    """Lays ground steel over a surface: a band `width` from the edge (e = distance to it), brightest on the edge itself."""
    scratch = 0.35 * fbm(s.p, 22, 3, seed, stretch) + 0.55 * fbm(s.p, 5, 3, seed + 1)
    ground = step(width * 1.1, width * 0.8, e + 0.1 * width * fbm(s.p, 6, 2, seed + 2) * 2)
    c = lay(c, mix(rgb(lo)[None], rgb(hi)[None], np.clip(0.5 + scratch * 1.6, 0, 1)[:, None]), ground * 0.9)
    keen = step(0.034, 0.014, e)
    return lay(c, rgb("cbcac6"), keen * 0.8), r * (1 - ground) + ground * (0.38 + 0.25 * scratch) - 0.1 * keen, np.maximum(m, ground)


def wood(s: Spot, tone="33281c", seed=0, polish=0.0):
    """A haft that has been handled for years: open grain, dirt in it, a shine where hands slide."""
    big, grain = fbm(s.p, 2.2, 3, seed, (1, 1, 0.4)), fbm(s.p, 42, 3, seed + 1, (1, 1, 0.05))
    c = rgb(tone)[None] * (1 + 0.7 * big + 0.9 * grain)[:, None]
    c = lay(c, rgb("17110c"), step(0.12, 0.34, fbm(s.p, 20, 3, seed + 9, (1, 1, 0.035))) * 0.75)
    c = lay(c, rgb(tone) * 1.5, step(0.25, 0.9, s.edge) * 0.5)
    c = lay(c, rgb("17110c"), step(0.15, 0.9, s.hollow + 0.7 * s.joint) * 0.85)
    return c, 0.68 - 0.24 * polish + 0.15 * grain, 0 * big


def haft(z0, z1, radius, centre=None, tone="33281c", squash=0.88, tris=420, seed=0, hands=(0.0,), weight=0.62, touches=()):
    """A shaft along Z. radius and centre are functions of z."""
    centre = centre or (lambda z: 0 * z)
    place = lambda p: (p[:, 0] - centre(p[:, 2]), p[:, 1])
    reach = float(np.max(np.abs(centre(np.linspace(z0, z1, 60)))))
    wide = float(np.max(radius(np.linspace(z0, z1, 60)))) * 1.2

    def solid(p):
        x, y = place(p)
        r = radius(p[:, 2])
        return smooth_max(section(x, y, r, r * squash), np.maximum(p[:, 2] - z1, z0 - p[:, 2]), 0.015)

    def detail(p, d):
        grain = fbm(p, 40, 3, seed + 1, (1, 1, 0.05))
        knot, _ = cells(p, 0.9, seed + 5, (1, 1, 0.8))
        nick = np.clip(fbm(p, 11, 2, seed + 7, (1, 1, 1.6)) - 0.33, 0, 1)
        return d + 0.006 * grain + 0.012 * step(0.14, 0.34, fbm(p, 20, 3, seed + 10, (1, 1, 0.035))) + 0.016 * fbm(p, 2.4, 3, seed) - 0.014 * step(0.14, 0.04, knot) + 0.045 * nick

    def paint(s):
        held = sum(step(0.55, 0.1, np.abs(s.p[:, 2] - h)) for h in hands)
        return wood(s, tone, seed, np.clip(held, 0, 1))
    return Part("Haft", (-wide - reach, -wide, z0 - 0.02), (wide + reach, wide, z1 + 0.02), solid, detail, paint, tris, 0.0075, weight, touches, True)


def sleeve(name, z0, z1, radius, centre=None, kind="strap", tone="3a2c22", squash=0.88, tris=220, over=0.014, pitch=0.16, weight=0.8):
    """A binding round a shaft: a lapped strap, tight twine, or strips of old linen."""
    centre = centre or (lambda z: 0 * z)
    mid = lambda p: np.stack([p[:, 0] - centre(p[:, 2]), p[:, 1], p[:, 2]], -1)
    xs = centre(np.linspace(z0, z1, 20))
    wide = float(np.max(radius(np.linspace(z0, z1, 20)))) * max(1, squash) + over + (0.05 if kind != "twine" else 0.06 + pitch * 2)

    luck = np.random.default_rng(sum(map(ord, name)) + int(z0 * 100))
    turn, slope, loose = luck.uniform(3.9, 5.5), luck.uniform(0.25, 0.6), luck.uniform(0.12, 0.3)
    at, size = (z0 + z1) / 2, pitch * 0.5
    front = (float(radius(np.array([at]))[0]) + over + size * 0.55) if kind == "twine" else 0

    def solid(p):
        q, r = mid(p), radius(p[:, 2]) + over
        a = np.arctan2(q[:, 1], q[:, 0])
        if kind != "twine":
            return np.maximum(section(q[:, 0], q[:, 1], r, r * squash), np.maximum(p[:, 2] - z1, z0 - p[:, 2]))
        r = r + 0.35 * size * np.sin((p[:, 2] - z0) / (z1 - z0) * math.pi) + 0.3 * size * np.sin(a * 2 + turn)
        d = np.maximum(section(q[:, 0], q[:, 1], r, r * squash), np.maximum(p[:, 2] - z1 + 0.5 * pitch * np.sin(a + turn), z0 - p[:, 2] + 0.5 * pitch * np.sin(a + 2 * turn)))
        over_ = np.abs(q[:, 2] - at - slope * (z1 - z0) * np.sin(a - turn)) * 0.8  # one turn thrown across the others, its knot and its loose end
        d = smooth_min(d, np.hypot(over_, np.hypot(q[:, 0], q[:, 1] / squash) - r - 0.3 * size) * 0.8 - size * 0.75, 0.006)
        x, y = front * math.cos(turn), front * squash * math.sin(turn)
        d = smooth_min(d, ellipsoid(q, (x, y, at), (size * 1.5, size * 1.5, size * 1.3)), 0.006)
        tail = [(x, y, at), (x * 1.16, y * 1.16, at - size), (x * 1.12 + 0.02, y * 1.12, at - loose * 0.6), (x * 1.08 + 0.05, y * 1.1, at - loose)]
        return np.minimum(d, rod(q, tail, [size * 0.8, size * 0.8, size * 0.75, size * 0.6])[0])

    def detail(p, d):
        q = mid(p)
        if kind == "twine":
            return twine(q + A([0, 0, 1], np.float32) * (0.3 * pitch * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 2 + turn))[:, None], d, pitch, pitch * 0.42)
        d = wrap(q, d, pitch, 0.014, 0.16)
        if kind == "linen":
            weave = np.sin(q[:, 2] * 260) * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 30) * 0.0016
            return d + weave + 0.012 * fbm(p, 9, 3, 4, (1, 1, 2.2))
        return d + 0.005 * fbm(p, 18, 3, 1)
    paint = (lambda s: cord(s, tone, 2)) if kind != "strap" else (lambda s: leather(s, tone, 2, 0.6))
    return Part(name, (float(xs.min()) - wide, -wide, z0 - (0.02 if kind != "twine" else 0.34)), (float(xs.max()) + wide, wide, z1 + 0.05), solid, detail, paint, int(tris * (1 if kind != "twine" else 1.5)), 0.006, weight, (), True)


def rings(p, d, *at, width=0.014, height=0.014):
    for z in at:
        d = d - height * np.exp(-((p[:, 2] - z) / width) ** 2)
    return d


def scales(x, z, wide, tall):
    """Overlapping scales that point along +z: height 0 to 1."""
    out = 0 * x
    for par in (0, 1):
        k = z / tall - par
        local = k - 2 * np.floor(k / 2)
        a = (x / wide + par / 2) % 1 - 0.5
        rim = 1.05 + 0.95 * np.sqrt(np.clip(1 - (2.05 * a) ** 2, 0, 1))
        out = np.maximum(out, np.where(local < rim, 0.25 + 0.75 * local / 2 - 0.5 * a * a, 0))
    return out


def crossed(p, rx, ry, pitch, seed=0):
    """Flat cord crossed over a grip so that diamonds stay open: height 0 to 1."""
    side = np.clip(p[:, 0] / rx, -1, 1)
    z = p[:, 2] / pitch
    bands = []
    for sign in (1, -1):
        k = (z + sign * 0.5 * side * np.sign(p[:, 1] + 1e-6)) % 1 - 0.5
        bands.append(np.sqrt(np.clip(1 - (k / 0.3) ** 4, 0, 1)) * (0.82 + 0.18 * np.cos(k * 40) ** 2))
    return np.maximum(bands[0], bands[1] * 0.8)


# ================================================================ Drakespine
def drakespine():
    """The back of a drake in steel: a row of swept spines down the spine of the blade, real scales on its flats, one bare wet edge."""
    c = curve((0.3, 0.02), (1.5, 0.0), (2.8, -0.1), (4.0, -0.32), (5.05, -0.66))
    right = curve((0.3, 0.12), (1.0, 0.13), (3.2, 0.14), (4.3, 0.11), (4.8, 0.06), (5.05, 0.0))
    left = curve((0.3, 0.13), (1.0, 0.13), (3.2, 0.1), (4.3, 0.07), (5.05, 0.0))
    deep = curve((0.3, 0.07), (2.5, 0.058), (4.4, 0.036), (5.05, 0.014))
    fins = Sheet(-0.9, 0.3, 0.2, 5.2)
    for z, high, rise, w, whole in ((0.78, 0.24, 0.3, 0.2, 1.0), (1.75, 0.5, 0.78, 0.36, 1.0), (2.85, 0.42, 0.5, 0.3, 0.36), (3.62, 0.26, 0.62, 0.2, 1.0)):  # no two alike; the third broke off long ago
        t = np.linspace(0, whole, 14)
        mid_ = np.stack([-0.02 - high * np.sin(t * math.pi / 2), z + rise * t ** 1.7], -1)
        run = np.gradient(mid_, axis=0)
        run /= np.linalg.norm(run, axis=1, keepdims=True)
        side_ = np.stack([-run[:, 1], run[:, 0]], -1) * (w / 2 * (1 - t ** 1.15) + 0.004)[:, None]
        over, under_ = mid_ - side_, mid_ + side_
        stump = [] if whole == 1 else [tuple(over[-1] * 0.65 + under_[-1] * 0.35 + run[-1] * 0.05), tuple(over[-1] * 0.4 + under_[-1] * 0.6 - run[-1] * 0.03)]
        fins.shape([tuple(q) for q in over] + stump + [tuple(q) for q in under_[::-1]])
    fins = fins.distance()

    def parts(p):
        x = p[:, 0] - c(p[:, 2])
        return x, right(p[:, 2]) - x, x + left(p[:, 2])

    def solid(p):
        x, e, b = parts(p)
        y, z = np.abs(p[:, 1]), p[:, 2]
        t = np.minimum(np.minimum(deep(z), 0.004 + 0.48 * np.clip(e, 0, 1)), 0.018 + 0.6 * np.clip(b, 0, 1))
        blade = np.maximum(y - t, -np.minimum(np.minimum(e, b), z - 0.25) * 0.96)
        f = fins(x, z)
        thorn = np.maximum((y - 0.004 - 0.42 * np.clip(-f, 0, 0.13)) * 0.94, f * 0.9)
        d = smooth_min(blade, thorn, 0.025)
        u, v = (x + 0.15) * 0.87 - (z - 1.83) * 0.5, (x + 0.15) * 0.5 + (z - 1.83) * 0.87  # a smith's plate holds the great spine on
        d = smooth_min(d, np.maximum(np.maximum(np.abs(v) - 0.085 - 0.02 * np.sin(u * 14), np.abs(u) - 0.2), y - 0.088), 0.006)
        for du in (-0.13, 0.12):
            d = smooth_min(d, np.sqrt((u - du) ** 2 + v ** 2 + ((y - 0.088) * 1.5) ** 2) - 0.034, 0.006)
        return d

    edge_line = lambda p, e: e - 0.085 - 0.012 * np.sin(p[:, 2] * 9) - 0.03 * fbm(p, 5, 2, 3)

    def detail(p, d):
        x, e, b = parts(p)
        z = p[:, 2]
        on = step(0.0, 0.02, edge_line(p, e)) * step(-0.06, 0.0, b) * step(4.75, 4.4, z)
        grown = 0.15 - 0.021 * z  # large at the grip, small at the tip
        up = -np.log(np.clip(0.15 - 0.021 * z, 0.03, 1)) / 0.021
        wob = 0.35 * fbm(p, 3, 2, 21)
        s = scales(x / grown + wob + 0.1 * np.sin(up * 0.9), up + 0.5 * wob, 1.0, 0.72) * (0.75 + 0.9 * noise(p, 7, 22))
        worn = step(0.0, 0.1, edge_line(p, e) + 0.07 * fbm(p, 4, 2, 23)) * (0.35 + 0.65 * step(0.5, 0.2, fbm(p, 1.6, 3, 24)))
        d = d - 0.19 * grown * s * on * worn + 0.008 * on
        f = fins(x, z)
        d = d + 0.008 * fbm(p, 7, 3, 9) * step(0.02, -0.04, b) + 0.004 * fbm(p, 22, 3, 1)
        for at, r in ((1.35, 0.028), (2.2, 0.02), (3.1, 0.03), (3.74, 0.018)):
            d = smooth_max(d, r - np.sqrt(e ** 2 + ((z - at) * 0.6) ** 2), 0.006)
        return d

    def paint(s):
        x, e, b = parts(s.p)
        col, r, m = iron(s, 3, 0.25, 0.95, "34373d")
        col = lay(col, rgb("23262c"), step(0.05, 0.6, s.hollow) * 0.6)
        col = lay(col, rgb("7f868e"), step(0.35, 1.0, s.edge) * 0.55)
        col, r, m = honed(s, col, r, m, edge_line(s.p, e) + 0.085, 0.09, 4, "6f757c", "aab0b6")
        return col, r - 0.1, m

    def claws(p):  # two heavy ones; the left was worn down to a stump
        d = smooth_max(section(p[:, 0], p[:, 1], 0.15, 0.115), np.abs(p[:, 2] - 0.27) - 0.1, 0.03)
        long_ = rod(p, spline([(0.05, 0, 0.24), (0.24, 0, 0.2), (0.4, 0, 0.27), (0.5, 0, 0.42), (0.53, 0, 0.6)], 16), np.interp(np.linspace(0, 1, 16), (0, 0.3, 0.7, 1), (0.09, 0.092, 0.06, 0.008)), 0.85)[0]
        short = rod(p, spline([(-0.05, 0, 0.24), (-0.2, 0, 0.2), (-0.3, 0, 0.23), (-0.36, 0, 0.3)], 10), np.interp(np.linspace(0, 1, 10), (0, 0.5, 1), (0.09, 0.09, 0.055)), 0.85)[0]
        short = smooth_max(short, -p[:, 0] - 0.335 + 0.3 * (p[:, 2] - 0.25), 0.02)
        return smooth_min(smooth_min(d, long_, 0.05), short, 0.05)

    def hide(s):
        on = crossed(s.p, 0.1, 0.08, 0.19) > 0.25
        a, b = cord(s, "33302f", 3), iron(s, 5, 0.1, 0.6, "3a3a3c")
        a = lay(a[0], rgb("6a625a"), step(0.3, 0.9, s.edge) * 0.4), a[1] - 0.12, a[2]
        return np.where(on[:, None], a[0], b[0] * 0.8), np.where(on, a[1], 0.6), 0 * s.edge

    wide = curve((-1.16, 0.95), (-0.55, 0.9), (0.2, 1.08))
    grip = lambda p: np.maximum(section(p[:, 0], p[:, 1], 0.098 * wide(p[:, 2]), 0.08 * wide(p[:, 2])), np.maximum(p[:, 2] - 0.2, -1.16 - p[:, 2]))
    grip_detail = lambda p, d: d - 0.022 * crossed(p, 0.1, 0.08, 0.19) - 0.007 * scales(np.arctan2(p[:, 1], p[:, 0]) * 0.09, p[:, 2], 0.05, 0.035)
    claw = spline([(0, 0, -1.1), (0.0, 0, -1.28), (-0.03, 0, -1.42), (-0.11, 0, -1.56), (-0.24, 0, -1.66)], 14)
    horn = lambda p: smooth_min(rod(p, claw, np.interp(np.linspace(0, 1, 14), (0, 0.25, 0.6, 1), (0.1, 0.115, 0.07, 0.008)))[0], np.maximum(section(p[:, 0], p[:, 1], 0.115, 0.098), np.abs(p[:, 2] + 1.16) - 0.045), 0.012)
    horn_detail = lambda p, d: d + 0.006 * np.sin((p[:, 2] * 1 + 0.6 * p[:, 0]) * 90) * step(-1.24, -1.3, p[:, 2]) + 0.004 * fbm(p, 24, 3, 2)
    return C.fit([Part("Blade", (-1.0, -0.12, 0.24), (0.2, 0.12, 5.08), solid, detail, paint, 1900, 0.0062, 1.0, ("Guard",)),
            Part("Guard", (-0.5, -0.42, 0.13), (0.5, 0.42, 0.72), claws, lambda p, d: d + 0.004 * fbm(p, 20, 3, 2) + hammered(p, 0.09, 0.006, 4), lambda s: iron(s, 7, 0.25, 1.0, "3a3d43"), 1000, 0.0062, 1.0, ("Blade",)),
            Part("Grip", (-0.15, -0.13, -1.18), (0.15, 0.13, 0.22), grip, grip_detail, hide, 420, 0.0052, 1.1, ("Guard", "Claw"), True),
            Part("Claw", (-0.28, -0.13, -1.7), (0.14, 0.13, -1.08), horn, horn_detail, lambda s: iron(s, 9, 0.2, 1.0, "2e2f33"), 300, 0.006, 1.0, ("Grip",))], 1.05, (-1.66, -1.7), (-1.1, -1.12), (0.13, 0.54), (0.72, 1.13), (5.05, 5.1))


# ================================================================ Grave scythe
def grave_scythe():
    """The scythe of those who keep the names: a bent yew haft, a pitted crescent on a riveted collar, a scratch for every name."""
    bow = lambda z: (0.16 * np.sin((z + 2.4) / 6.9 * math.pi * 1.5) - 0.02).astype(np.float32) if hasattr(z, "astype") else 0.16 * math.sin((z + 2.4) / 6.9 * math.pi * 1.5) - 0.02
    x0 = float(bow(4.35))
    t = np.linspace(0, 1, 50)
    back = np.stack([x0 - 0.1 + 3.0 * t, 4.66 + 0.62 * np.sin(t * math.pi * 0.66) - 2.1 * t ** 2.25], -1)
    wide = np.interp(t, (0, 0.1, 0.3, 0.6, 0.85, 1), (0.52, 0.66, 0.68, 0.5, 0.25, 0.0))
    lean = 0.18 + 0.62 * t
    edge = np.stack([back[:, 0] - lean * wide, back[:, 1] - np.sqrt(np.clip(1 - lean ** 2 * 0.8, 0, 1)) * wide], -1)
    frame = (-0.9, 3.2, 2.0, 5.6)
    plate = Sheet(*frame).shape([tuple(q) for q in back] + [tuple(q) for q in edge[::-1]]).distance()
    to_edge, to_back = Sheet(*frame).line([tuple(q) for q in edge[3:]]), Sheet(*frame).line([tuple(q) for q in back])
    names, rng = Sheet(*frame), np.random.default_rng(5)
    along = 0.15
    while along < 0.8:  # tallies in fives, cut by many hands
        for k in range(5):
            if along > 0.8:
                break
            i = along * 49
            a, b = back[int(i)], edge[int(i)]
            n = (b - a) / np.linalg.norm(b - a)
            f = np.array([n[1], -n[0]]) * -1
            deep = rng.uniform(0.17, 0.25)
            start, stop = a + n * 0.13, a + n * (0.13 + deep)
            if k == 4:
                start, stop = a + n * 0.16 - f * 0.1, a + n * 0.3 + f * 0.01
            w = f * 0.015
            names.shape([tuple(start - w), tuple(start + w), tuple(stop + w * 0.3), tuple(stop - w * 0.3)])
            along += 0.021
        along += 0.03
    names = names.relief(0.006)
    beak = Sheet(*frame).shape([(x0 - 0.05, 4.62), (x0 - 0.3, 4.66), (x0 - 0.62, 4.5), (x0 - 0.74, 4.28), (x0 - 0.5, 4.38), (x0 - 0.26, 4.36), (x0 - 0.05, 4.24)]).distance()

    def solid(p):
        x, y, z = p[:, 0], np.abs(p[:, 1]), p[:, 2]
        e, b = to_edge(x, z), to_back(x, z)
        out = plate(x, z)
        rib = 0.042 * np.sqrt(np.clip(1 - ((b - 0.05) / 0.065) ** 2, 0, 1))
        t_ = np.minimum(0.034 + rib, 0.004 + 0.17 * e)
        blade = np.maximum((y - t_) * 0.96, out)
        r = np.hypot(x - bow(z), p[:, 1] * 1.08)
        collar = np.maximum(r - 0.158 + 0.02 * np.abs(z - 4.42) / 0.3, np.abs(z - 4.42) - 0.33)
        b2 = beak(x, z)
        hook = np.maximum((y - 0.012 - 0.42 * np.clip(-b2, 0, 0.2)) * 0.92, b2)
        d = smooth_min(smooth_min(blade, collar, 0.09), hook, 0.05)
        for rz in (4.24, 4.6):
            d = smooth_min(d, np.sqrt((x - bow(z)) ** 2 + (y - 0.15) ** 2 + (z - rz) ** 2) - 0.045, 0.01)
        return d

    def detail(p, d):
        x, z = p[:, 0], p[:, 2]
        e = to_edge(x, z)
        ground = step(0.13, 0.09, e + 0.03 * fbm(p, 5, 2, 2)) * step(0.02, 0.0, plate(x, z))
        near, _ = cells(p, 0.07, 3)
        pits = np.clip(1 - near / 0.42, 0, 1) * step(0.45, 0.62, noise(p, 3.4, 11))
        d = d + hammered(p, 0.24, 0.007, 2) * (1 - ground) + 0.009 * np.sqrt(pits) * (1 - ground) + 0.005 * fbm(p, 20, 3, 3)
        d = d + 0.018 * names(x, z) * step(0.1, 0.06, np.abs(p[:, 1]))
        for i, r in ((14, 0.05), (21, 0.03), (27, 0.06), (36, 0.03)):
            d = smooth_max(d, r - np.hypot(x - edge[i][0], z - edge[i][1]), 0.006)
        d = d + 0.011 * step(0.04, 0, e) * np.clip(fbm(p, 15, 2, 8), 0, 1) * 1.5
        return d + 0.01 * np.exp(-((np.abs(z - 4.42) - 0.25) / 0.012) ** 2) * step(0.2, 0.17, np.hypot(x - bow(z), p[:, 1]))

    def paint(s):
        x, z = s.p[:, 0], s.p[:, 2]
        c, r, m = iron(s, 5, 0.75, 0.75, "3c3a38")
        c = lay(c, rgb("8f8b84"), names(x, z) * 0.55 * step(0.1, 0.06, np.abs(s.p[:, 1])))  # the newest cuts still shine
        e = np.where(plate(x, z) < 0.02, to_edge(x, z), 9)
        return honed(s, c, r, m, e, 0.115, 3, "6c6a65", "a19f99", (5, 1, 1.2))

    radius = curve((-2.25, 0.1), (-1.9, 0.088), (0, 0.098), (3, 0.095), (4.9, 0.1))
    splint = lambda p: rod(p, [(float(bow(h)) + sx, -0.13, h) for h, sx in ((1.53, 0.03), (1.9, 0.0), (2.4, 0.015), (2.9, 0.0), (3.2, -0.02))], [0.034, 0.062, 0.056, 0.064, 0.03])[0]  # the haft split once: a branch and some cord
    spike = lambda p: smooth_min(rod(p, [(float(bow(-2.2)), 0, -2.02), (float(bow(-2.2)), 0, -2.24), (float(bow(-2.2)), 0, -2.58)], [0.112, 0.118, 0.012])[0], np.maximum(np.hypot(p[:, 0] - float(bow(-2.1)), p[:, 1]) - 0.13, np.abs(p[:, 2] + 2.1) - 0.05), 0.01)
    return [Part("Blade", (-0.8, -0.24, 2.9), (3.05, 0.24, 5.36), solid, detail, paint, 2100, 0.0082, 1.0, ("Haft",)),
            haft(-2.25, 4.92, radius, bow, "352b20", tris=460, hands=(0.1, -1.25), touches=("Blade",)),
            Part("Splint", (-0.3, -0.3, 1.5), (0.35, 0.0, 3.25), splint, lambda p, d: d + 0.005 * fbm(p, 34, 3, 5, (1, 1, 0.05)) + 0.02 * fbm(p, 4, 3, 6), lambda s: wood(s, "4a3f30", 9), 240, 0.0075, 0.7, (), True),
            sleeve("TieLow", 1.72, 1.98, lambda z: radius(z) + 0.075, lambda z: bow(z), "twine", "6b5c42", squash=1.15, over=0.02, pitch=0.052, tris=170),
            sleeve("TieHigh", 2.72, 3.04, lambda z: radius(z) + 0.075, lambda z: bow(z), "twine", "6b5c42", squash=1.15, over=0.02, pitch=0.052, tris=170),
            sleeve("HandHigh", -0.35, 0.5, radius, bow, "strap", "33281f", tris=240),
            sleeve("HandLow", -1.65, -0.85, radius, bow, "strap", "33281f", tris=240),
            Part("Spike", (-0.2, -0.16, -2.62), (0.14, 0.16, -1.98), spike, lambda p, d: d + hammered(p, 0.1, 0.008, 1), lambda s: iron(s, 2, 0.6), 220, 0.0065, 0.9, ("Haft",))]


# ================================================================ Doubletide
def doubletide():
    """Two blades, one wave: folded steel with the sea's own lines in it, each end breaking the other way from a driftwood grip."""
    t = np.linspace(0, 1, 60)
    z = 0.9 + 3.55 * t
    c = 0.36 * np.sin(t * math.pi * 1.02) - 0.34 * t ** 2.4
    right = np.interp(t, (0, 0.1, 0.45, 0.72, 0.9, 1), (0.09, 0.15, 0.23, 0.2, 0.1, 0.0))
    left = np.interp(t, (0, 0.1, 0.5, 0.9, 1), (0.09, 0.1, 0.1, 0.05, 0.0))
    frame = (-0.75, 0.85, 0.7, 4.6)
    edge, spine = np.stack([c + right, z], -1), np.stack([c - left, z], -1)
    flat = lambda *q: [(float(a), float(b)) for a, _, b in spline([(x_, 0, z_) for x_, z_ in q], 30)]
    crest = flat((-0.06, 0.95), (-0.03, 1.15), (-0.05, 1.36), (-0.13, 1.56), (-0.25, 1.74), (-0.37, 1.9), (-0.42, 2.1)) + flat((-0.42, 2.1), (-0.35, 1.99), (-0.25, 1.93), (-0.13, 1.96), (-0.02, 2.08), (0.1, 2.32), (0.2, 2.66)) + [(0.3, 2.6), (0.25, 1.6), (0.06, 0.95)]  # the wave that breaks off the back
    shape = Sheet(*frame).shape([tuple(q) for q in edge] + [tuple(q) for q in spine[::-1]]).shape(crest).distance()
    to_edge = Sheet(*frame).line([tuple(q) for q in edge])
    mid = curve(*[(float(a), float(b)) for a, b in zip(z, c)])

    def fold(p):  # the lower half is the upper one turned half round
        down = np.where(p[:, 2] < 0, -1, 1).astype(np.float32)
        return p * np.stack([down, np.ones_like(down), down], -1)

    def solid(p):
        q = fold(p)
        x, y, z_ = q[:, 0], np.abs(q[:, 1]), q[:, 2]
        out, e = shape(x, z_), to_edge(x, z_)
        t_ = np.minimum(np.minimum(0.062 - 0.008 * z_, 0.004 + 0.3 * e), 0.006 + 0.5 * np.clip(-out, 0, 1))
        return np.maximum(np.maximum((y - t_) * 0.95, out), 0.82 - z_)

    flow = lambda q: fbm(q, 1.6, 2, 4, (1, 1, 0.4)) * 0.35 + to_edge(q[:, 0], q[:, 2]) * 7

    def detail(p, d):
        q = fold(p)
        e = to_edge(q[:, 0], q[:, 2])
        line = np.abs((flow(q) % 1) - 0.5) * 2
        d = d + 0.003 * step(0.86, 0.96, line) * step(0.05, 0.08, e) + 0.0025 * fbm(p, 22, 3, 1)
        for at, r in ((1.9, 0.022), (2.75, 0.03), (3.4, 0.018)):
            d = smooth_max(d, r - np.sqrt(e ** 2 + ((q[:, 2] - at) * 0.6) ** 2), 0.006)
        return d

    def paint(s):
        q = fold(s.p)
        line = np.abs((flow(q) % 1) - 0.5) * 2
        big, small = fbm(s.p, 2.5, 4, 2), fbm(s.p, 30, 3, 3)
        c_ = mix(rgb("7c7e7e")[None], rgb("46494a")[None], (step(0.86, 0.96, line + 0.02 * small) * 0.7)[:, None])
        c_ = c_ * (1 + 0.18 * big)[:, None]
        salt = step(0.22, 0.5, big + 0.5 * small + 0.25 * step(1.7, 0.9, q[:, 2]))
        c_ = lay(c_, rgb("646b60"), salt * 0.18)
        c_ = lay(c_, rgb("1f2425"), step(0.3, 1, s.hollow + 0.7 * s.joint) * 0.8)
        c_ = lay(c_, rgb("bdbdb6"), step(0.35, 1, s.edge) * 0.55)
        return honed(s, c_, 0.34 + 0.2 * salt + 0.1 * small, 1 - 0.25 * salt, to_edge(q[:, 0], q[:, 2]), 0.085, 2, "93948f", "c2c2bb")

    radius = curve((-0.78, 0.1), (-0.4, 0.088), (0, 0.108), (0.4, 0.088), (0.78, 0.1))

    def grip(p):
        return np.maximum(section(p[:, 0] - 0.018 * np.sin(p[:, 2] * 5), p[:, 1], radius(p[:, 2]), radius(p[:, 2]) * 0.86), np.abs(p[:, 2]) - 0.8)

    def ferrule(p):
        q = np.abs(p[:, 2])
        r = np.interp(q, (0.72, 0.78, 0.92, 1.02, 1.16), (0.125, 0.14, 0.126, 0.15, 0.088)).astype(np.float32)
        return np.maximum(section(p[:, 0], p[:, 1], r, r * 0.84) * 0.93, np.maximum(q - 1.16, 0.72 - q))
    verdigris = lambda s: bronze_old(s)
    return [Part("Blades", (-0.8, -0.1, -4.5), (0.8, 0.1, 4.5), solid, detail, paint, 2000, 0.0066, 1.0, ("Ferrules",)),
            Part("Ferrules", (-0.18, -0.16, -1.19), (0.18, 0.16, 1.19), ferrule, lambda p, d: rings(p * A([1, 1, 1]), d, 0.8, 0.97, -0.8, -0.97) + hammered(p, 0.08, 0.006, 3) + 0.003 * fbm(p, 24, 3, 1), verdigris, 420, 0.0062, 1.0, ("Grip", "Blades")),
            Part("Grip", (-0.17, -0.15, -0.8), (0.17, 0.15, 0.8), grip, lambda p, d: wrap(p, d, 0.17, 0.016, 0.16) + 0.005 * fbm(p, 18, 3, 1), lambda s: leather(s, "33281f", 2, 0.6), 460, 0.0055, 1.1, ("Ferrules",), True),
            sleeve("Mend", 0.3, 0.66, curve((0.3, 0.118), (0.7, 0.122)), None, "twine", "6b5c42", tris=200, over=0.014, pitch=0.05)]  # the net wore through here


def bronze_old(s: Spot):
    from weapons_grand import bronze
    return bronze(s, 0 * s.edge, 6, 1.25)


# ================================================================ Battleaxe
def battleaxe():
    """One huge bearded bit for the blow, a hooked back bit for the return; steel edges welded into a black iron head, pinned with langets."""
    b = lambda *q: [tuple(r) for r in spline([(x, 0, z) for x, z in q], 30)[:, (0, 2)]]
    top, edge, under = b((0.08, 3.0), (0.3, 2.99), (0.58, 3.14), (0.86, 3.5)), b((0.86, 3.5), (1.06, 3.1), (1.13, 2.62), (1.08, 2.1), (0.9, 1.6), (0.66, 1.26)), b((0.66, 1.26), (0.62, 1.7), (0.5, 2.1), (0.3, 2.34), (0.08, 2.4))
    top2, edge2, under2 = b((-0.08, 2.98), (-0.28, 2.96), (-0.46, 3.06), (-0.66, 3.3)), b((-0.66, 3.3), (-0.79, 2.95), (-0.8, 2.6), (-0.7, 2.2), (-0.5, 1.92)), b((-0.5, 1.92), (-0.48, 2.16), (-0.4, 2.34), (-0.25, 2.44), (-0.08, 2.44))
    frame = (-0.95, 1.3, 1.1, 3.7)
    shape = Sheet(*frame).shape(top + edge + under).shape(top2 + edge2 + under2).distance()
    keen = Sheet(*frame)
    one = keen.line(edge)
    both = Sheet(*frame)
    both.line(edge)
    to_edge = both.line(edge2)
    eye = lambda p, r: section(p[:, 0], p[:, 1], 0.15 * r, 0.155 * r, 2.6)

    def solid(p):
        x, y, z = np.abs(p[:, 0]), np.abs(p[:, 1]), p[:, 2]
        e, out = to_edge(p[:, 0], z), shape(p[:, 0], z)
        t = np.interp(x, (0.1, 0.24, 0.42, 1.0), (0.13, 0.085, 0.058, 0.05)).astype(np.float32)
        t = np.minimum(np.minimum(t, 0.004 + 0.27 * e), 0.02 + 0.55 * np.clip(-out, 0, 1))
        bits = np.maximum((y - t) * 0.95, out)
        peak = 0.36 - 0.55 * np.clip(x / 0.15, 0, 1) * 0.16 + 0.1 * np.clip(1 - x / 0.07, 0, 1)
        socket = np.maximum(eye(p, 1.0), np.abs(z - 2.7) - peak)
        strap = np.maximum(np.maximum(np.abs(p[:, 0]) - 0.062, np.abs(y - 0.1) - 0.02), np.maximum(z - 2.5, 1.42 + 0.3 * np.abs(p[:, 0]) - z))
        d = smooth_min(smooth_min(bits, socket, 0.07), strap, 0.006)
        for rz in (1.52, 1.84, 2.14):
            d = smooth_min(d, np.sqrt(x ** 2 + ((y - 0.118) * 1.3) ** 2 + (z - rz) ** 2) - 0.042, 0.004)
        return d

    weld = lambda p, e: e - 0.2 - 0.06 * fbm(p, 1.5, 2, 6) - 0.035 * fbm(p, 16, 4, 7) + 0.05 * np.exp(-((p[:, 2] - 2.45) / 0.3) ** 2) * (p[:, 0] > 0)  # ground back where it strikes

    def detail(p, d):
        z, e = p[:, 2], to_edge(p[:, 0], p[:, 2])
        w = weld(p, e)
        black = step(-0.01, 0.02, w) * step(2.14, 2.3, z + 9 * (np.abs(p[:, 0]) > 0.14))
        d = d + black * (hammered(p, 0.17, 0.015, 3) + 0.007 * fbm(p, 13, 4, 2)) + 0.012 * np.exp(-(w / 0.009) ** 2) * step(0.12, 0.2, np.abs(p[:, 0]))
        x = np.abs(p[:, 0])
        for at in (0.235, 0.27):
            d = d + 0.011 * np.exp(-((x - at) / 0.007) ** 2) * step(0.02, -0.01, shape(p[:, 0], z))
        for at, r in ((3.3, 0.012), (2.66, 0.05), (2.55, 0.03), (2.37, 0.06), (2.2, 0.026)):
            d = smooth_max(d, r - np.sqrt(e ** 2 + ((z - at) * 0.65) ** 2) - 0.03 * (p[:, 0] < 0), 0.007)
        return d + 0.014 * step(0.05, 0, e) * np.clip(fbm(p, 14, 2, 8), 0, 1)

    def paint(s):
        e = to_edge(s.p[:, 0], s.p[:, 2])
        c, r, m = iron(s, 8, 0.6, 0.75)
        return honed(s, c, r, m, np.where(shape(s.p[:, 0], s.p[:, 2]) < 0.02, weld(s.p, e) + 0.2, 9) * 0 + np.where(weld(s.p, e) < 0, e, 9), 0.34, 3, "66645f", "a3a19b", (6, 1, 1))

    radius = curve((-2.0, 0.125), (-1.8, 0.1), (-0.4, 0.092), (1.2, 0.098), (3.2, 0.088))
    sway = lambda z: 0.035 * np.sin((z + 2) * 1.15)* np.clip((2.0 - z) / 1.5, 0, 1)
    wedge_iron = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 0.07, np.abs(p[:, 1]) - 0.016), np.abs(p[:, 2] - 3.2) - 0.05)
    cap = lambda p: np.maximum(np.hypot(p[:, 0] - sway(p[:, 2]), p[:, 1] * 1.1) - np.interp(p[:, 2], (-2.14, -2.06, -1.92, -1.84), (0.1, 0.142, 0.14, 0.118)).astype(np.float32), np.maximum(p[:, 2] + 1.84, -2.14 - p[:, 2]))
    return [Part("Head", (-0.85, -0.2, 1.2), (1.18, 0.2, 3.54), solid, detail, paint, 2100, 0.0068, 1.0, ("Haft",)),
            haft(-2.05, 3.2, radius, sway, "30251a", tris=420, hands=(0.0, -1.1), weight=0.7, touches=("Head", "Cap")),
            Part("Wedge", (-0.1, -0.04, 3.1), (0.1, 0.04, 3.28), wedge_iron, lambda p, d: d + hammered(p, 0.06, 0.008, 1), lambda s: iron(s, 3, 0.5), 60, 0.006, 0.7),
            sleeve("HandHigh", -0.3, 0.7, radius, sway, "strap", "3a2a20", tris=260, pitch=0.18),
            sleeve("HandLow", -1.7, -0.75, radius, sway, "strap", "3a2a20", tris=260, pitch=0.18),
            sleeve("Hide", 1.02, 1.4, radius, sway, "twine", "4c4030", tris=200, over=0.02, pitch=0.055),
            Part("Cap", (-0.2, -0.17, -2.17), (0.2, 0.17, -1.81), cap, lambda p, d: rings(p, d, -1.9) + hammered(p, 0.09, 0.009, 1), lambda s: iron(s, 2, 0.6), 200, 0.0065, 0.9, ("Haft",))]


# ================================================================ Gatekey
def gatekey():
    """A warden's spear that is a key: the leaf opens men, the bit opens something in the Wall. Its bow is worn bright by belts and hands."""
    frame = (-0.6, 0.75, 3.5, 6.0)
    half = [(0.055, 4.72), (0.07, 4.8), (0.19, 4.93), (0.27, 5.1), (0.255, 5.27), (0.165, 5.5), (0.075, 5.69), (0.0, 5.84)]
    side = [tuple(q) for q in spline([(x, 0, z) for x, z in half], 40)[:, (0, 2)]]
    leaf = Sheet(*frame).shape(side + [(-x, z) for x, z in side[::-1]]).distance()
    bit = Sheet(*frame).shape([(0.0, 3.93), (0.56, 3.92), (0.575, 4.06), (0.27, 4.075), (0.27, 4.17), (0.41, 4.165), (0.415, 4.27), (0.27, 4.28), (0.27, 4.39), (0.33, 4.385), (0.315, 4.52), (0.345, 4.6), (0.27, 4.61), (0.0, 4.63)])  # a key's comb: one long tooth, one short, one snapped
    bit = bit.distance()

    def solid(p):
        x, y, z = p[:, 0], np.abs(p[:, 1]), p[:, 2]
        f = leaf(x, z)
        blade = np.maximum((y - np.minimum(0.05, 0.004 + 0.3 * np.clip(-f, 0, 1)) - 0.03 * np.clip(1 - np.abs(x) / 0.045, 0, 1) * step(5.75, 5.3, z)) * 0.94, f)
        stem = np.maximum(np.hypot(x, p[:, 1]) - np.interp(z, (3.3, 3.45, 3.9, 4.7, 4.95), (0.125, 0.118, 0.088, 0.072, 0.03)).astype(np.float32), np.maximum(3.3 - z, z - 4.95))
        wards = np.maximum(y - 0.05 + 0.03 * step(0.03, 0, -bit(x, z)) * 0.5, bit(x, z))
        d = smooth_min(smooth_min(blade, stem, 0.03), wards, 0.035)
        for at, r in ((3.78, 0.13), (3.88, 0.118), (4.7, 0.108)):
            d = smooth_min(d, np.sqrt((np.hypot(x, p[:, 1]) - r + 0.035) ** 2 + (z - at) ** 2) - 0.036, 0.012)
        return d

    def detail(p, d):
        x, z = p[:, 0], p[:, 2]
        f = leaf(x, z)
        flat = step(0.0, -0.05, bit(x, z))
        d = d + hammered(p, 0.1, 0.007, 3) * (z < 4.75) * (1 - flat * 0.6) + 0.006 * fbm(p, 16, 4, 2) * (z < 4.85)
        for at, r in ((5.2, 0.02), (5.42, 0.026)):
            d = smooth_max(d, r - np.sqrt(f ** 2 + ((z - at) * 0.6) ** 2), 0.006)
        return d

    def paint(s):
        x, z = s.p[:, 0], s.p[:, 2]
        c, r, m = iron(s, 4, 0.6, 0.9)
        turned_ = step(0.02, -0.02, bit(x, z)) * step(0.3, 0.55, np.abs(x)) * 0.6  # where it has turned in the lock
        c = lay(c, rgb("8b8883"), turned_ * (0.6 + noise(s.p, 20)))
        return honed(s, c, r - 0.15 * turned_, m, np.where(z > 4.8, np.abs(leaf(x, z)), 9), 0.09, 2, "716f6a", "a8a6a0")

    def bow(p):
        x, z = p[:, 0], p[:, 2]
        ring = np.sqrt(((np.hypot(x * 0.86, z + 2.98) - 0.215) * 1.0) ** 2 + (p[:, 1] * 1.25) ** 2) - 0.05
        cusp = ellipsoid(p, (0, 0, -3.13), (0.05, 0.045, 0.09))
        collar = np.maximum(np.hypot(x, p[:, 1]) - np.interp(z, (-2.8, -2.72, -2.6, -2.5, -2.42), (0.07, 0.085, 0.125, 0.115, 0.125)).astype(np.float32), np.maximum(z + 2.42, -2.8 - z))
        return smooth_min(smooth_min(ring, cusp, 0.03), collar, 0.03)

    def bow_paint(s):
        c, r, m = iron(s, 6, 0.5, 1.0)
        bright = step(0.1, 0.24, np.abs(np.hypot(s.p[:, 0] * 0.86, s.p[:, 2] + 2.98) - 0.15)) * step(-2.75, -2.95, s.p[:, 2]) * (0.35 + noise(s.p, 8))
        return lay(c, rgb("96938d"), bright * 0.7), r - 0.2 * bright, m

    def lash(p):  # the ring cracked, and somebody bound it
        x, z = p[:, 0] * 0.86, p[:, 2] + 2.98
        a = np.arctan2(z, x)
        return np.stack([np.hypot(x, z) - 0.215, p[:, 1], (a + 0.35) * 0.215], -1)
    bound = lambda p: np.maximum(np.hypot(lash(p)[:, 0], p[:, 1] * 1.1) - 0.068, np.abs(lash(p)[:, 2]) - 0.1)
    radius = curve((-2.6, 0.1), (0, 0.098), (2.5, 0.092), (3.6, 0.086))
    return [Part("Head", (-0.4, -0.17, 3.28), (0.6, 0.17, 5.86), solid, detail, paint, 1700, 0.0062, 1.15, ("Haft",)),
            haft(-2.5, 3.5, radius, None, "2b2420", tris=300, hands=(0.1, 1.7), weight=0.62, touches=("Head", "Bow")),
            sleeve("HandLow", -0.45, 0.5, radius, None, "strap", "30261f", tris=220, pitch=0.18),
            sleeve("HandHigh", 1.1, 2.4, radius, None, "strap", "30261f", tris=260, pitch=0.18),
            sleeve("Tie", 2.4, 2.54, radius, None, "twine", "4c4030", tris=130, over=0.02, pitch=0.045),
            Part("Bow", (-0.34, -0.15, -3.28), (0.34, 0.15, -2.4), bow, lambda p, d: rings(p, d, -2.46, -2.56) + hammered(p, 0.09, 0.006, 1) + 0.003 * fbm(p, 26, 3, 2), bow_paint, 620, 0.0062, 1.0, ("Haft",)),
            Part("Lash", (0.05, -0.1, -3.25), (0.37, 0.1, -2.85), bound, lambda p, d: twine(lash(p), d, 0.045, 0.019), lambda s: cord(s, "75664a", 2), 180, 0.0052, 0.9, (), True)]


WEAPONS = {"Drakespine": drakespine, "GraveScythe": grave_scythe, "Doubletide": doubletide, "Battleaxe": battleaxe, "Gatekey": gatekey}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    for name in sys.argv[2].split(","):
        print(name, C.build(name, WEAPONS[name](), out), "triangles", flush=True)
