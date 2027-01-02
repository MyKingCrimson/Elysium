"""The camp set, carved: campfire, pot on three poles, spit, ladle, bowl, trophy post with pelt or wrapped heart, group banner.

Purpose: worn and real, a fire you are glad to reach; sizes are those of the stand-ins in progression/server CampModels and CookModels (PR 81).
Dependencies: carve.py, weapons_grand.py (materials), weapons_grand_dark.py (wood).
Public API: WEAPONS (name -> parts), SIZES (texture). x right, y away, z up, ground at 0. Run: python3 camp_set.py <out> <Name,Name>
"""
from __future__ import annotations

import math
import sys
from dataclasses import replace
from pathlib import Path

import numpy as np

import carve as C
from carve import Part, Sheet, Spot, box, cells, curve, ellipsoid, fbm, hammered, mix, noise, rod, section, smooth_max, smooth_min, spline, step
from weapons_grand import A, cord, iron, lay, leather, rgb, twine
from weapons_grand_dark import wood

RIM, WIDE, APEX, POLES, TURNED, FORKS = 2.05, 0.95, 4.7, 2.05, (82, -38, -158), 1.75  # CookConfig.Scene
SIZES = {"Campfire": 1024, "PotRack": 1024, "Spit": 512, "Ladle": 256, "Bowl": 512, "Stew": 512, "TrophyPost": 512, "Pelt": 512, "Heart": 256, "Banner": 512, "BannerCloth": 512}


# ---------------------------------------------------------------- shared
def along(p, a, b):
    """The same place seen from a bar between two points: Z runs along it from a, X and Y across it."""
    a, b = A(a, np.float32), A(b, np.float32)
    z = (b - a) / np.linalg.norm(b - a)
    x = np.cross(z, A([0, 1, 0]) if abs(z[1]) < 0.9 else A([1, 0, 0]))
    x /= np.linalg.norm(x)
    return ((p - a) @ np.stack([x, np.cross(z, x), z], -1)).astype(np.float32)


def branch(name, a, b, r0, r1, bow=0.04, seed=0, tone="3b3025", bark=0.6, tris=300, voxel=0.014, weight=0.8, twigs=(), touches=(), char=None):
    """A cut branch: bark left in places, knots, an axe-cut end."""
    a, b = A(a, np.float32), A(b, np.float32)
    far = float(np.linalg.norm(b - a))
    lo, hi = np.minimum(a, b) - max(r0, r1) - bow - 0.06, np.maximum(a, b) + max(r0, r1) + bow + 0.06
    for q, _, _ in twigs:
        q = np.atleast_2d(np.array(q, np.float32))
        lo, hi = np.minimum(lo, q.min(0) - 0.15), np.maximum(hi, q.max(0) + 0.15)

    def own(p):
        q = along(p, a, b)
        q[:, 0] += bow * np.sin(q[:, 2] / far * math.pi * 1.3 + seed) - bow * math.sin(seed)
        q[:, 1] += 0.6 * bow * np.sin(q[:, 2] / far * math.pi * 2.1 + seed * 2) - 0.6 * bow * math.sin(seed * 2)
        return q

    def solid(p):
        q = own(p)
        r = r0 + (r1 - r0) * np.clip(q[:, 2] / far, 0, 1)
        d = smooth_max(np.hypot(q[:, 0], q[:, 1]) - r, np.maximum(-q[:, 2] + 0.5 * q[:, 0], q[:, 2] - far - 0.6 * q[:, 1]), 0.02)
        for end, t, r_ in twigs:
            limb = np.vstack([a + (b - a) * t, np.atleast_2d(np.array(end, np.float32))])
            d = smooth_min(d, rod(p, limb, np.interp(np.linspace(0, 1, len(limb)), (0, 0.3, 1), (r_ * 1.25, r_ * 1.15, r_ * 0.85)))[0], 0.05)
        return d

    def skin(q):
        return step(-0.05, 0.08, fbm(q, 2.2, 3, seed + 3, (1, 1, 0.5)) + bark - 0.5)

    def detail(p, d):
        q = own(p)
        on = skin(q)
        ridge = np.abs(fbm(q, 9, 3, seed, (1, 1, 0.25)))
        knot, _ = cells(q, 0.8, seed + 5)
        return d - on * (0.018 - 0.11 * ridge) + 0.006 * fbm(q, 22, 3, seed + 1, (1, 1, 0.06)) * (1 - on) + 0.016 * fbm(q, 2.4, 3, seed + 2) - 0.03 * step(0.16, 0.04, knot)

    def paint(s):
        q = own(s.p)
        on = skin(q)
        c, r, m = wood(s, "6b5b45", seed)
        rough = fbm(q, 9, 3, seed, (1, 1, 0.25))
        dark = rgb(tone)[None] * (1 + 0.8 * fbm(s.p, 3, 3, seed + 6) + 1.1 * rough)[:, None]
        dark = lay(dark, rgb("14100c"), step(0.15, 0.8, s.hollow) * 0.8)
        c = mix(c, dark, on[:, None])
        c = lay(c, rgb("545a3a"), step(0.25, 0.5, fbm(s.p, 2.6, 4, seed + 8)) * on * 0.5)  # moss and lichen
        c = lay(c, rgb("2a221a"), step(0.5, 0.0, s.p[:, 2]) * 0.55)  # damp from the ground
        r = 0.86 + 0.1 * rough
        if char:
            c, r = char(s, c, r)
        return c, r, 0 * r
    return Part(name, tuple(lo), tuple(hi), solid, detail, paint, tris, voxel, weight, touches)


def moved(part, scale, old, new):
    """The same part, `scale` times as big, with the place `old` brought to `new`."""
    old, new = A(old, np.float32), A(new, np.float32)
    back = lambda p: ((p - new) / scale + old).astype(np.float32)
    return replace(part, lo=tuple((A(part.lo) - old) * scale + new), hi=tuple((A(part.hi) - old) * scale + new), voxel=part.voxel * scale,
                   base=lambda p: part.base(back(p)) * scale, detail=lambda p, d: part.detail(back(p), d / scale) * scale, paint=lambda s: part.paint(replace(s, p=back(s.p))))


def wedged(at, seed, size=1.0):
    """Stones jammed round the foot of a post, earth trodden between them."""
    rng = np.random.default_rng(seed)
    rocks = [(a + rng.uniform(-0.3, 0.3), rng.uniform(0.2, 0.34) * size, rng.uniform(0.09, 0.22) * size) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]

    def pile(p):
        q = p - A([*at, 0], np.float32)
        d = ellipsoid(q, (0, 0, -0.03), (0.42 * size, 0.42 * size, 0.13 * size))
        for a, r, big in rocks:
            d = np.minimum(d, ellipsoid(q, (r * math.cos(a), r * math.sin(a), big * 0.45), (big * 1.25, big, big * 0.85)))
        return np.maximum(d, -0.02 - p[:, 2])

    def stone(s):
        big, small = fbm(s.p, 3, 4, 2), fbm(s.p, 26, 3, 3)
        c = rgb("67635a")[None] * (1 + 0.6 * big + 0.4 * small)[:, None]
        c = lay(c, rgb("4a5232"), step(0.0, 0.25, big) * 0.6)
        c = lay(c, rgb("2c241b"), step(0.13, 0.05, s.p[:, 2]) * 0.8)
        return lay(c, rgb("1d1914"), step(0.2, 0.8, s.hollow) * 0.75), 0.88 + 0 * big, 0 * big
    w = 0.68 * size
    return Part(f"Rocks{seed}", (at[0] - w, at[1] - w, -0.03), (at[0] + w, at[1] + w, 0.42 * size), pile, lambda p, d: d + 0.04 * size * fbm(p, 4, 4, 5) + 0.01 * fbm(p, 16, 3, 6), stone, int(260 * size), 0.0115, 0.9)


def lashing(name, a, b, radius, squash=1.0, pitch=0.06, tone="6b5c42", tris=200, voxel=0.009, weight=1.0, lumpy=0.02, seed=4):
    """Cord wound round something, along the bar from a to b."""
    a, b = A(a, np.float32), A(b, np.float32)
    far, mid = float(np.linalg.norm(b - a)), (a + b) / 2
    reach = far / 2 + radius + 0.05

    def own(p):
        return along(p, a, b)
    own.frame = along(np.eye(3, dtype=np.float32) + a, a, b)

    def solid(p):
        q = own(p)
        ring = np.arctan2(q[:, 1], q[:, 0])
        r = radius + lumpy * np.sin(q[:, 2] / far * 9) * np.cos(ring * 2) + lumpy * np.sin(q[:, 2] / far * math.pi)
        d = np.maximum(section(q[:, 0], q[:, 1], r, r * squash), np.abs(q[:, 2] - far / 2 + 0.4 * pitch * np.sin(ring + seed)) - far / 2)
        size, turn = pitch * 0.5, seed * 1.3
        thrown = np.abs(q[:, 2] - far / 2 - 0.4 * far * np.sin(ring - turn)) * 0.8
        d = smooth_min(d, np.hypot(thrown, np.hypot(q[:, 0], q[:, 1] / squash) - r - 0.3 * size) * 0.8 - size * 0.75, 0.006)
        x, y = (radius + size) * math.cos(turn), (radius + size) * squash * math.sin(turn)
        d = smooth_min(d, ellipsoid(q, (x, y, far / 2), (size * 1.6, size * 1.6, size * 1.4)), 0.006)
        end = mid + (own.frame @ A([x, y, 0]))
        tail = [tuple(end), tuple(end + A([0.02, -0.03, -0.1])), tuple(end + A([0.05, -0.02, -0.24])), tuple(end + A([0.03, 0.0, -0.38]))]
        return np.minimum(d, rod(p, tail, [size * 0.8, size * 0.8, size * 0.75, size * 0.55])[0])
    return Part(name, tuple(mid - reach - A([0.05, 0.1, 0.4])), tuple(mid + reach + 0.05), solid, lambda p, d: twine(own(p), d, pitch, pitch * 0.42) + 0.01 * fbm(p, 7, 2, 2), lambda s: cord(s, tone, 3), tris, voxel, weight, (), True)


# ================================================================ Campfire
def campfire():
    """River stones black on the inside, logs burnt from the middle out, a bed of ash with coals still alive in it."""
    rng = np.random.default_rng(8)
    stones = []
    for i in range(9):
        a = (i + rng.uniform(-0.16, 0.16)) / 9 * 2 * math.pi
        big = (1.2, 0.72, 1.0, 1.28, 0.66, 1.05, 0.8, 1.22, 0.9)[i]
        size = A([0.42 * big, 0.32 * big ** 0.6, 0.27 * big ** 1.2]) * rng.uniform(0.94, 1.06, 3)
        stones.append((a, 1.42 + rng.uniform(-0.05, 0.08), size, rng.uniform(-0.35, 0.35), rng.uniform(-0.18, 0.18), i))

    def each(p):
        for a, r, size, turn, tip, i in stones:
            c, s = math.cos(a), math.sin(a)
            q = np.stack([-(p[:, 0] * s) + p[:, 1] * c, p[:, 0] * c + p[:, 1] * s - r, p[:, 2] - size[2] * 0.62], -1)
            c, s = math.cos(turn), math.sin(turn)
            q = np.stack([q[:, 0] * c - q[:, 1] * s, q[:, 0] * s + q[:, 1] * c, q[:, 2] + tip * q[:, 0]], -1).astype(np.float32)
            yield q, size, i

    def ring(p):
        d = np.full(len(p), 9, np.float32)
        for q, size, i in each(p):
            k = np.abs(q) / size
            body = ((k ** 2.5).sum(1) ** (1 / 2.5) - 1) * size.min() * 0.9
            flat = A([math.cos(i * 2.1), math.sin(i * 2.1), 0.5])  # one worn or broken face each
            body = smooth_max(body, q @ (flat / np.linalg.norm(flat)) - size.min() * 0.8, 0.05)
            d = np.minimum(d, body)
        return np.maximum(d, -0.02 - p[:, 2])

    def ring_detail(p, d):
        d = d + 0.05 * fbm(p, 2.2, 3, 4) + 0.014 * fbm(p, 9, 4, 5)
        near, _ = cells(p, 0.09, 6)
        return d + 0.012 * step(0.4, 0.1, near) * step(0.48, 0.6, noise(p, 2, 7)) + 0.012 * np.abs(fbm(p, 5, 4, 9))  # pits and rough, weathered skin

    def ring_paint(s):
        a = np.arctan2(s.p[:, 1], s.p[:, 0]) % (2 * math.pi)
        which = np.round(a / (2 * math.pi) * 9).astype(int) % 9
        tint = rgb("6e6a61")[None] * np.array([1.0, 0.82, 1.12, 0.9, 0.76, 1.08, 0.88, 1.0, 0.94], np.float32)[which][:, None] * np.stack([1 + 0.05 * np.sin(which * 2.0), 1 + 0 * which, 1 - 0.07 * np.sin(which * 2.0)], -1)
        big, small = fbm(s.p, 2.4, 4, 2), fbm(s.p, 26, 3, 3)
        c = tint * (1 + 0.55 * big + 0.4 * small)[:, None]
        c = lay(c, rgb("a09a8c"), step(0.3, 1.0, s.edge) * 0.4)
        out = np.hypot(s.p[:, 0], s.p[:, 1])
        inward = -(s.n[:, 0] * s.p[:, 0] + s.n[:, 1] * s.p[:, 1]) / np.maximum(out, 0.1)
        soot = step(1.68, 1.34, out + 0.3 * big - 0.14 * inward + 0.1 * np.sin(which * 2.6))
        moss = step(0.05, 0.3, big + 0.2 * small) * step(1.45, 1.65, out) * step(0.45, 0.12, s.p[:, 2])
        c = lay(c, rgb("4a5232"), moss * 0.75)
        c = lay(c, rgb("14120f"), soot * 0.9)
        c = lay(c, rgb("8d8981"), step(0.2, 0.42, fbm(s.p, 7, 3, 12)) * soot * step(0.3, 0.05, s.p[:, 2]) * 0.6)  # blown ash at the foot
        return lay(c, rgb("1d1914"), step(0.25, 0.9, s.hollow) * 0.7), 0.82 + 0.1 * small + 0.08 * soot, 0 * big

    def check(p):
        """Charcoal splits: long ones with the grain (towards the middle), short ones across it."""
        a, out = np.arctan2(p[:, 1], p[:, 0]), np.hypot(p[:, 0], p[:, 1])
        q = np.stack([a * out, p[:, 2], out], -1).astype(np.float32)
        long = step(0.05, 0.008, np.abs(fbm(q, 9, 2, 31, (1, 1, 0.13))))
        across = step(0.045, 0.008, np.abs(fbm(q, 7, 2, 32, (0.3, 0.3, 1)))) * step(0.42, 0.52, noise(p, 5, 34))
        return np.maximum(long, 0.8 * across)

    def burnt(s, c, r):
        out = np.hypot(s.p[:, 0], s.p[:, 1])
        crack = check(s.p)
        line = out + 0.16 * fbm(s.p, 3, 3, 30)
        black = step(1.05, 0.82, line)
        c = lay(c, rgb("4a3322"), step(1.25, 1.0, line) * 0.7)
        c = lay(c, rgb("0b0a0a"), black * 0.97)
        pale = step(0.5, 0.28, line) * (1 - crack)
        c = lay(c, rgb("6f6c68"), pale * step(0.0, 0.3, fbm(s.p, 9, 3, 33)) * 0.6)  # ash skin on the ends
        glow = crack * step(0.62, 0.36, line)
        c = lay(c, rgb("ff7a1e"), glow * 0.9)
        return c, r * (1 - black) + 0.72 * black

    def crackle(log):
        was = log.detail

        def detail(p, d):
            out = np.hypot(p[:, 0], p[:, 1])
            black = step(1.05, 0.82, out + 0.16 * fbm(p, 3, 3, 30))
            return was(p, d) * (1 - black) + black * (d + 0.022 * check(p) + 0.03 * fbm(p, 5, 3, 4) + 0.01 * fbm(p, 20, 3, 5))
        log.detail = detail
        return log
    logs = []
    for i, (turn, start, high, r, past) in enumerate(((0.35, 1.42, 0.34, 0.19, 0.1), (1.85, 1.0, 0.42, 0.115, 0.14), (2.85, 1.5, 0.3, 0.2, 0.06), (4.5, 1.14, 0.4, 0.13, 0.02))):
        c, s = math.cos(turn), math.sin(turn)
        logs.append(crackle(branch(f"Log{i}", (c * start, s * start, 0.17 + r * 0.4), (-c * past, -s * past, high + 0.2), r, r * 0.72, 0.02, i * 2 + 1, "33291f", 0.75, 200, 0.0105, 1.1, char=burnt)))
    # the fifth burnt through: its end has dropped into the coals
    logs.append(crackle(branch("Stump", (0.98, -0.86, 0.3), (0.5, -0.5, 0.19), 0.15, 0.14, 0.01, 3, "33291f", 0.7, 130, 0.0105, 1.1, char=burnt)))
    logs.append(crackle(branch("Fallen", (0.52, -0.16, 0.2), (-0.22, -0.52, 0.24), 0.125, 0.1, 0.03, 8, "1b1613", 0.3, 130, 0.0105, 1.1, char=burnt)))

    def bed(p):
        out = np.hypot(p[:, 0], p[:, 1])
        top = 0.17 * np.exp(-(out / 0.75) ** 2) + 0.03
        return np.maximum((p[:, 2] - top) * 0.9, np.maximum(out - 1.24 - 0.07 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 5), -0.05 - p[:, 2]))

    lumps = []  # broken charcoal, thick in the middle, a few rolled outwards
    for i in range(34):
        r, t = 0.08 + 0.95 * (i / 34) ** 0.8, i * 2.39996 + rng.uniform(-0.3, 0.3)
        turn = np.linalg.qr(rng.normal(size=(3, 3)) + 1.6 * np.eye(3))[0].astype(np.float32)
        half = A([rng.uniform(0.07, 0.13), rng.uniform(0.045, 0.075), rng.uniform(0.04, 0.06)]) * (1.1 - 0.3 * r)
        lumps.append((A([math.cos(t) * r, math.sin(t) * r, 0.17 * math.exp(-(r / 0.75) ** 2) + 0.045]), turn, half))

    def coal(p):
        d = np.full(len(p), 9, np.float32)
        q = p + 0.03 * np.stack([fbm(p, 7, 2, 61), fbm(p, 7, 2, 62), fbm(p, 7, 2, 63)], -1).astype(np.float32)
        for at, turn, half in lumps:
            k = np.abs((q - at) @ turn) - half
            d = np.minimum(d, np.linalg.norm(np.maximum(k, 0), axis=1) + np.minimum(k.max(1), 0) - 0.012)
        return d

    def heap(p):
        return np.minimum(bed(p), np.maximum(coal(p), -0.05 - p[:, 2]))

    def bed_detail(p, d):
        return d + 0.03 * fbm(p, 4, 3, 53) + 0.012 * fbm(p, 24, 3, 56)

    def bed_paint(s):
        black = step(0.02, 0.0, coal(s.p))
        near = step(0.11, 0.0, coal(s.p))
        big, small = fbm(s.p, 2.2, 3, 54), fbm(s.p, 30, 3, 55)
        out = np.hypot(s.p[:, 0], s.p[:, 1])
        c = mix(rgb("4a4641")[None], rgb("7d7973")[None], np.clip(0.5 + big + 0.6 * small, 0, 1)[:, None])
        c = lay(c, rgb("24201c"), step(0.05, 0.3, fbm(s.p, 9, 3, 57)) * 0.55)
        c = lay(c, rgb("0c0b0b"), black * 0.95)
        c = lay(c, rgb("8b8781"), black * step(0.35, 0.8, s.edge + 0.5 * small) * 0.55)  # ash on their edges
        heat = step(0.8, 0.3, out + 0.35 * big)
        glow = heat * np.maximum(near * (1 - black), black * step(0.1, 0.5, s.hollow + 0.5 * small))
        c = lay(c, rgb("e2500e"), glow * 0.95)
        c = lay(c, rgb("ffae42"), step(0.7, 1.0, glow) * step(-0.05, 0.25, small))
        return lay(c, rgb("1d1813"), step(0.85, 1.2, out + 0.3 * big) * 0.9), 0.94 + 0 * big, 0 * big
    return [Part("Ring", (-2.0, -2.0, -0.03), (2.0, 2.0, 0.78), ring, ring_detail, ring_paint, 1100, 0.0125, 1.0),
            Part("Bed", (-1.34, -1.34, -0.06), (1.34, 1.34, 0.36), heap, bed_detail, bed_paint, 620, 0.0125, 0.9), *logs]


# ================================================================ Pot on three poles
def pot_rack():
    """A soot-black pot with a riveted patch, hung on a chain under three poles that were cut from the nearest wood."""
    top = A([0, 0, APEX])
    poles, heads = [], []
    for i, turn in enumerate(TURNED):
        t = math.radians(turn)
        foot = A([-math.sin(t) * POLES, math.cos(t) * POLES, -0.05])
        side = A([math.cos(t), math.sin(t), 0]) * 0.085  # they lean past each other, not through
        way = (top + side - foot) / np.linalg.norm(top + side - foot)
        poles.append(branch(f"Pole{i}", foot, top + side + way * (0.5 + 0.16 * i), 0.125, 0.085, 0.045, 3 * i + 2, "40352a", 0.62, 260, 0.0145, 0.6))
    knot = lashing("Knot", (0, 0, APEX - 0.26), (0, 0, APEX + 0.2), 0.235, 1.0, 0.07, "6b5c42", 260, 0.0095, 0.9, 0.03)
    drop = curve((-1.12, 0.0), (-1.1, 0.3), (-1.02, 0.55), (-0.84, 0.8), (-0.55, 0.955), (-0.3, 0.95), (-0.12, 0.89), (0.0, 0.91), (0.05, 0.95))

    def pot(p):
        out, z = np.hypot(p[:, 0], p[:, 1]), p[:, 2] - RIM
        r = drop(np.clip(z, -1.12, 0.05)) * WIDE / 0.95
        body = np.maximum((out - r) * 0.72, np.maximum(z - 0.03, -1.1 - z))
        inside = np.maximum((out - r + 0.075) * 0.72, -0.46 - z)
        d = smooth_max(body, -inside, 0.02)
        lip = np.hypot(out - 0.925, z) - 0.052
        d = smooth_min(d, lip, 0.03)
        for a in (0.5, 2.6, 4.7):  # three stub feet: it stands by itself too
            d = smooth_min(d, ellipsoid(p, (0.5 * math.cos(a), 0.5 * math.sin(a), RIM - 1.08), (0.075, 0.075, 0.1)), 0.04)
        for side in (-1, 1):
            d = smooth_min(d, rod(p, [(side * 0.88, 0, RIM - 0.14), (side * 1.03, 0, RIM - 0.05), (side * 1.05, 0, RIM + 0.1), (side * 0.96, 0, RIM + 0.17)], [0.05, 0.05, 0.046, 0.04])[0], 0.03)
        u, v = p[:, 0] * 0.93 + 0.37 * p[:, 1] - 0.1, z + 0.52  # the patch, on the cook's off side
        patch = np.maximum(np.maximum(np.abs(u + 0.3 * v) - 0.24, np.abs(v) - 0.17 - 0.05 * u), p[:, 1] + 0.3)
        d = smooth_min(d, np.maximum(d - 0.022, patch), 0.004)
        for du, dv in ((-0.15, 0.1), (0.1, 0.11), (-0.1, -0.1), (0.17, -0.1)):
            x = (du + 0.1) * 0.93
            y = -np.sqrt(max(0.95 ** 2 - x * x, 0.01))
            d = smooth_min(d, ellipsoid(p, (x, y, RIM - 0.52 + dv), (0.036, 0.04, 0.036)), 0.008)
        return d

    def pot_detail(p, d):
        return d + hammered(p, 0.16, 0.014, 3) + 0.006 * fbm(p, 14, 3, 2)

    def pot_paint(s):
        c, r, m = iron(s, 4, 0.55, 0.5, "262422")
        z = s.p[:, 2] - RIM
        soot = step(-0.25, -0.7, z + 0.25 * fbm(s.p, 2, 3, 6))
        c = lay(c, rgb("100f0e"), soot * 0.85)
        spill = step(0.28, 0.5, fbm(s.p, 3.2, 3, 8, (1, 1, 0.25))) * step(-0.55, -0.1, z) * step(0.1, 0.02, z)
        c = lay(c, rgb("5b4630"), spill * 0.45)  # where broth ran over
        rim = step(0.03, 0.06, z + 0.02) * 0.6
        return lay(c, rgb("8b8782"), rim), np.clip(r + 0.25 * soot, 0, 0.95), m * (1 - 0.7 * soot)
    bail = spline([(-1.0, 0, RIM + 0.08), (-0.97, 0, RIM + 0.3), (-0.7, 0, RIM + 0.72), (-0.22, 0, RIM + 0.93), (0, 0, RIM + 0.95), (0.22, 0, RIM + 0.93), (0.7, 0, RIM + 0.72), (0.97, 0, RIM + 0.3), (1.0, 0, RIM + 0.08)], 30)
    links = []
    z, k = RIM + 0.93, 0
    while z < APEX - 0.25:
        links.append((z + 0.13, k % 2))
        z, k = z + 0.2, k + 1

    def metal(p):
        d = rod(p, bail, np.full(30, 0.04))[0]
        for at, flat in links:
            a, b = (p[:, 0], p[:, 1]) if flat else (p[:, 1], p[:, 0])
            d = np.minimum(d, np.hypot(np.hypot(np.maximum(np.abs(p[:, 2] - at) - 0.065, 0), a) - 0.066, b) - 0.027)
        return d
    return [*poles, knot, Part("Pot", (-1.14, -1.06, RIM - 1.22), (1.14, 1.06, RIM + 0.22), pot, pot_detail, pot_paint, 1100, 0.0125, 1.15),
            Part("Chain", (-1.08, -0.12, RIM), (1.08, 0.12, APEX - 0.02), metal, lambda p, d: d + 0.006 * fbm(p, 12, 3, 2), lambda s: iron(s, 2, 0.7, 0.9), 620, 0.0095, 0.7)]


# ================================================================ Spit
def spit():
    """Two forked sticks and an iron bar with a bent end to turn it by."""
    high = RIM + 0.2

    def fork(side):
        x, foot = side * FORKS, side * (FORKS + 0.07)
        post = branch(f"Fork{side}", (foot, 0.02, -0.1), (x, 0, high - 0.1), 0.125, 0.1, 0.02, 5 + side, "40352a", 0.7, 420, 0.0115, 0.9,
                      [([(x, 0.13, high + 0.02), (x + 0.02, 0.27, high + 0.24), (x, 0.33, high + 0.5 + 0.1 * side)], 0.94, 0.072), ([(x, -0.13, high + 0.02), (x - 0.02, -0.29, high + 0.22), (x + 0.03, -0.35, high + 0.42 - 0.12 * side)], 0.94, 0.066)])
        was, paint = post.base, post.paint
        groove = lambda p: rod(p, [(x - 0.5, 0, high + 0.012), (x + 0.5, 0, high + 0.012)], [0.058, 0.058])[0]

        def dark(s):
            c, r, m = paint(s)
            rubbed = step(0.05, 0.0, groove(s.p))
            c = lay(c, rgb("15110e"), step(high - 0.75, high + 0.1, s.p[:, 2] + 0.5 * fbm(s.p, 3, 3, 4)) * step(0.2, -0.9, side * s.n[:, 0]) * 0.85)  # smoke on the side of the fire
            return lay(c, rgb("7d6a50"), rubbed * 0.8), r - 0.3 * rubbed, m
        return replace(post, base=lambda p: smooth_max(was(p), -groove(p), 0.01), paint=dark)
    forks = [f for side in (-1, 1) for f in (fork(side), wedged((side * (FORKS + 0.07), 0.02), 11 + side, 0.85))]
    bar_ = spline([(-2.38, 0, high), (-2.0, 0, high - 0.01), (0, 0, high - 0.03), (2.05, 0, high), (2.25, 0, high), (2.3, 0, high - 0.05), (2.31, 0, high - 0.33), (2.36, 0, high - 0.38), (2.62, 0, high - 0.38)], 40)
    bar = lambda p: rod(p, bar_, np.interp(np.linspace(0, 1, 40), (0, 0.06, 1), (0.008, 0.045, 0.045)))[0]

    def sooty(s):
        c, r, m = iron(s, 7, 0.5, 0.8, "2c2a28")
        black = step(1.35, 0.5, np.abs(s.p[:, 0]) + 0.5 * fbm(s.p, 4, 3, 8))
        return lay(c, rgb("0e0d0c"), black * 0.85), r + (0.9 - r) * black * 0.7, m * (1 - 0.8 * black)
    return [*forks, Part("Bar", (-2.44, -0.08, high - 0.48), (2.7, 0.08, high + 0.08), bar, lambda p, d: d + hammered(p, 0.09, 0.007, 2) + 0.004 * fbm(p, 20, 3, 1), sooty, 360, 0.009, 0.8)]


# ================================================================ Ladle and bowl
def ladle():
    """Carved from one piece: the scoop lies at the middle of the world, the stem rises from it along Z to the hand."""
    stem = spline([(0.17, 0, 0.0), (0.16, 0, 0.22), (0.05, 0, 0.55), (0.0, 0, 0.95), (0.02, 0, 1.4), (-0.03, 0, 1.52), (-0.1, 0, 1.5)], 30)

    def solid(p):
        cup = ellipsoid(p, (0, 0, 0), (0.2, 0.2, 0.16))
        hollow = ellipsoid(p, (-0.03, 0, 0.055), (0.165, 0.168, 0.15))
        d = smooth_max(cup, -hollow, 0.012)
        return smooth_min(d, np.maximum(rod(p, stem, np.interp(np.linspace(0, 1, 30), (0, 0.2, 0.7, 1), (0.04, 0.042, 0.05, 0.03)), 0.8)[0], -hollow), 0.025)

    def paint(s):
        c, r, m = wood(s, "5a4530", 3, 0.5 * step(0.7, 1.1, s.p[:, 2]))
        wet = step(0.35, 0.05, s.p[:, 2])
        return lay(c, rgb("2a1c12"), wet * 0.6), r - 0.2 * wet, m  # years of broth
    return [Part("Ladle", (-0.24, -0.23, -0.19), (0.25, 0.23, 1.58), solid, lambda p, d: d + 0.005 * fbm(p, 20, 3, 2, (1, 1, 0.1)) + hammered(p, 0.07, 0.005, 3), paint, 420, 0.0065, 1.0)]


def bowl():
    """A turned bowl, cracked once and sewn up with two stitches. Its middle is at 0: foot at -0.28, rim at 0.15."""
    wall = curve((-0.28, 0.24), (-0.24, 0.25), (-0.2, 0.28), (-0.08, 0.385), (0.05, 0.42), (0.15, 0.425))

    def split(p):
        return np.abs(p[:, 0] - 0.12 - 0.03 * np.sin(p[:, 2] * 30)) + 9 * (p[:, 1] > 0)

    def solid(p):
        out, z = np.hypot(p[:, 0], p[:, 1]), p[:, 2]
        r = wall(z)
        d = np.maximum((out - r) * 0.85, np.maximum(z - 0.15 - 0.012 * np.sin(np.arctan2(p[:, 1], p[:, 0]) * 2 + 1), -0.28 - z))
        return smooth_max(d, -np.maximum((out - r + 0.045) * 0.85, -0.19 - z), 0.018)

    def detail(p, d):
        d = d + 0.0011 * np.sin(p[:, 2] * 210) * noise(p, 5, 9) + 0.006 * fbm(p, 9, 3, 2) + 0.016 * step(0.008, 0.0, split(p)) * step(-0.14, -0.06, p[:, 2])
        for z in (0.06, -0.02):  # the stitches
            d = d - 0.016 * np.sqrt(np.clip(1 - ((p[:, 2] - z - 0.1 * (p[:, 0] - 0.12)) / 0.014) ** 2, 0, 1)) * step(0.065, 0.055, split(p))
        return d

    def paint(s):
        c, r, m = wood(s, "624a31", 6, 0.4)
        sewn = sum(step(0.016, 0.01, np.abs(s.p[:, 2] - z - 0.1 * (s.p[:, 0] - 0.12))) for z in (0.06, -0.02)) * step(0.068, 0.06, split(s.p))
        c = lay(c, rgb("a8946c"), np.clip(sewn, 0, 1) * 0.9)
        inside = step(0.02, -0.02, np.hypot(s.p[:, 0], s.p[:, 1]) - wall(s.p[:, 2]) + 0.03)
        return lay(c, rgb("2c1e13"), inside * 0.5), r - 0.1 * inside, m
    return [Part("Bowl", (-0.47, -0.47, -0.3), (0.47, 0.47, 0.19), solid, detail, paint, 760, 0.0065, 1.0)]


def stew():
    """What is in the pot: thick broth with pieces of root, herbs and small rings of fat. Pale enough to take a colour; smaller, it fills the bowl."""
    rng = np.random.default_rng(12)
    lumps = []
    for i in range(17):
        r, t = 0.68 * math.sqrt((i + 0.6) / 17), i * 2.39996 + rng.uniform(-0.4, 0.4)
        turn = np.linalg.qr(rng.normal(size=(3, 3)) + 1.2 * np.eye(3))[0].astype(np.float32)
        kind = i % 3
        half = A([(0.1, 0.085, 0.06)[kind], (0.045, 0.07, 0.055)[kind], (0.04, 0.05, 0.05)[kind]]) * rng.uniform(0.8, 1.3)
        lumps.append((A([math.cos(t) * r, math.sin(t) * r, -0.012]), turn, half, kind))

    def each(p):
        for at, turn, half, kind in lumps:
            yield box((p - at) @ turn, (0, 0, 0), half, 0.022), kind

    def solid(p):
        out = np.hypot(p[:, 0], p[:, 1])
        d = np.maximum((p[:, 2] - 0.008 * fbm(p, 5, 3, 3) - 0.02 * step(0.72, 0.8, out)) * 0.9, np.maximum(out - 0.8, -0.05 - p[:, 2]))
        for lump, _ in each(p):
            d = smooth_min(d, lump, 0.018)  # the broth climbs a little up each piece
        return np.maximum(d, -0.05 - p[:, 2])
    fat = [(rng.uniform(-0.62, 0.62), rng.uniform(-0.62, 0.62), rng.uniform(0.018, 0.05)) for _ in range(46)]

    def paint(s):
        out, big, small = np.hypot(s.p[:, 0], s.p[:, 1]), fbm(s.p, 3, 4, 2), fbm(s.p, 24, 3, 3)
        c = mix(rgb("7a4d28")[None], rgb("a06c3a")[None], np.clip(0.5 + 1.3 * big, 0, 1)[:, None]) * (1 + 0.25 * small)[:, None]
        c = lay(c, rgb("2e1a0e"), step(0.6, 0.79, out + 0.06 * big) * 0.85)
        gloss = np.zeros(len(out), np.float32)
        for x, y, r in fat:
            k = np.hypot(s.p[:, 0] - x, s.p[:, 1] - y)
            gloss = np.maximum(gloss, step(0.009, 0.0, np.abs(k - r)) + 0.35 * step(r, r * 0.8, k))
        c = lay(c, rgb("d8a85c"), np.clip(gloss, 0, 1) * 0.55)
        herb, _ = cells(s.p, 0.055, 9, (1, 1, 0.2))
        leaf = step(0.24, 0.16, herb) * (noise(s.p, 6, 4) > 0.52)
        c = lay(c, rgb("45562a"), leaf * 0.9)
        solid_ = np.zeros(len(out), np.float32)
        for lump, kind in each(s.p):
            on = step(0.006, -0.006, lump)
            c = lay(c, rgb(("b9692c", "c9b384", "8f6a4a")[kind]) * (1 + 0.5 * small + 0.5 * big)[:, None], on * 0.92)
            solid_ = np.maximum(solid_, on)
        return lay(c, rgb("24150b"), step(0.25, 0.9, s.hollow) * 0.5), 0.3 + 0.35 * solid_ + 0.3 * leaf - 0.1 * np.clip(gloss, 0, 1), 0 * out
    return [Part("Stew", (-0.83, -0.83, -0.06), (0.83, 0.83, 0.14), solid, lambda p, d: d + 0.004 * fbm(p, 16, 3, 5), paint, 1000, 0.0085, 1.0)]


# ================================================================ Trophy post
BOUGH = [(0.1, -0.02, 2.95), (0.3, -0.05, 3.6), (0.68, -0.08, 4.18), (1.2, -0.1, 4.52), (1.75, -0.1, 4.6), (2.2, -0.08, 4.5), (2.5, -0.06, 4.28)]


def trophy_post():
    """A young tree cut where it forks: one limb snapped off short, the other bends over and carries the trophy beside the trunk."""
    post = branch("Post", (0.1, 0.02, -0.1), (-0.06, 0, 2.5), 0.2, 0.17, 0.05, 4, "3b3025", 0.7, 760, 0.0135, 1.0,
                  [(spline(BOUGH, 12), 0.95, 0.105), ([(-0.3, 0.03, 3.1), (-0.52, 0.06, 3.7), (-0.58, 0.05, 4.02)], 0.95, 0.1)])
    was, paint = post.detail, post.paint
    cuts = lambda p: np.min([np.abs(p[:, 2] - z - 0.25 * (p[:, 0] - 0.0)) for z in (1.52, 1.66, 1.79, 1.94, 2.06)], axis=0) + 9 * (p[:, 1] > -0.02) + np.maximum(np.abs(p[:, 0] + 0.02) - 0.11, 0)
    post = replace(post, detail=lambda p, d: was(p, d) + 0.05 * step(0.032, 0.0, cuts(p)), paint=lambda s: (lay(paint(s)[0], rgb("9a8260"), step(0.03, 0.012, cuts(s.p)) * 0.75), *paint(s)[1:]))
    ring = lashing("Tie", (-0.05, 0, 2.28), (-0.05, 0, 2.42), 0.205, 1.0, 0.05, "6b5c42", 220, 0.0095, 0.9, 0.01, 5)
    # a cord of knuckle bones and three feathers, one for every hunt that went badly
    string = spline([(-0.24, -0.06, 2.36), (-0.17, -0.19, 2.2), (-0.04, -0.24, 2.12), (0.1, -0.2, 2.2), (0.15, -0.08, 2.36)], 16)
    hung = [(-0.19, -0.19, 2.2, 0.2, 0.3), (-0.1, -0.235, 2.14, 0.26, 0.1), (0.0, -0.245, 2.125, 0.17, -0.15), (0.09, -0.22, 2.17, 0.23, -0.3)]

    def bones(p):
        d = rod(p, string, np.full(16, 0.014))[0]
        for x, y, z, far, lean in hung:
            d = np.minimum(d, rod(p, [(x, y, z), (x + lean * far * 0.4, y - 0.01, z - far * 0.5), (x + lean * far, y, z - far)], [0.03, 0.021, 0.027])[0])
        return d

    def bone(s):
        on = step(0.02, 0.0, 2.1 - s.p[:, 2] + 0 * s.edge) * 0
        c = rgb("a89a7f")[None] * (1 + 0.5 * fbm(s.p, 12, 3, 2))[:, None]
        tied = step(0.018, 0.012, rod(s.p, string, np.full(16, 0.001))[0])
        c = lay(c, rgb("54462f"), np.clip(tied + on, 0, 1))
        return lay(c, rgb("2e2519"), step(0.1, 0.7, s.hollow) * 0.8), 0.7 + 0 * on, 0 * on
    plumes = [((-0.56, -0.05, 3.5), -0.16, 0.82, 0.075), ((-0.53, -0.1, 3.5), 0.05, 0.95, 0.085), ((-0.5, -0.06, 3.5), 0.24, 0.7, 0.07)]

    def local(p, at, lean):
        q = p - A(at, np.float32)
        return q[:, 0] * math.cos(lean) + q[:, 2] * math.sin(lean), q[:, 1], q[:, 0] * math.sin(lean) - q[:, 2] * math.cos(lean)

    def feathers(p):
        d = lash(p)
        for at, lean, far, wide in plumes:
            x, y, z = local(p, at, lean)
            x = x - 0.06 * np.sin(z / far * 2.5)
            w = wide * np.interp(z, (0.1 * far, 0.24 * far, 0.7 * far, far), (0.008, 0.8, 1.0, 0.1)) * (1 - 0.3 * (((z * 9 + np.abs(x) * 9) % 1) > 0.86))
            vane = np.maximum(section(x, y - 0.25 * np.abs(x) + 0.03 * np.sin(z * 4), w, 0.011), np.maximum(-z, z - far))
            d = np.minimum(d, vane * 0.6)
        return d

    def lash(p):
        q = p - A([-0.53, 0.05, 3.5], np.float32)
        return np.maximum(np.abs(np.hypot(q[:, 0], q[:, 1]) - 0.105) - 0.02, np.abs(q[:, 2] + 0.2 * q[:, 0]) - 0.07) 

    def plume(s):
        tied = step(0.025, 0.01, lash(s.p))
        c, r, m = cord(s, "6b5c42", 3)
        shade = np.zeros(len(s.p), np.float32)
        quill = shade.copy()
        for at, lean, far, wide in plumes:
            x, y, z = local(s.p, at, lean)
            near = (np.abs(x - 0.06 * np.sin(z / far * 2.5)) < wide * 1.2) & (z > 0) & (z < far)
            shade = np.where(near, z / far, shade)
            quill = np.where(near, step(0.012, 0.005, np.abs(x - 0.06 * np.sin(z / far * 2.5))), quill)
        grey = mix(rgb("8d867a")[None], rgb("211f1e")[None], step(0.5, 0.8, shade + 0.2 * np.sin(shade * 34))[:, None])
        grey = lay(grey, rgb("c2b79f"), quill * 0.8)
        return mix(grey, c, tied[:, None]), 0.75 + 0 * shade, 0 * shade
    return [post, ring, Part("Bones", (-0.34, -0.33, 1.8), (0.26, 0.0, 2.44), bones, lambda p, d: d + 0.004 * fbm(p, 20, 3, 1), bone, 300, 0.0068, 1.0),
            Part("Feathers", (-0.86, -0.2, 2.5), (-0.14, 0.24, 3.66), feathers, lambda p, d: d + 0.002 * np.sin((p[:, 2] + np.abs(p[:, 0])) * 160), plume, 420, 0.0068, 1.0), wedged((0.1, 0.02), 3, 1.15)]


def on_bough(x):
    path = spline(BOUGH, 40)
    return tuple(path[np.abs(path[:, 0] - x).argmin()])


def pelt():
    """A hide with its fur on, laced to the arm by the hind legs. Middle of the post at 0, as the trophy post."""
    frame = (-0.95, 0.95, 1.7, 4.3)
    half = [(0.0, 1.98), (0.1, 2.0), (0.17, 2.12), (0.2, 2.3), (0.34, 2.36), (0.52, 2.26), (0.66, 2.08), (0.74, 2.1), (0.72, 2.32), (0.6, 2.56), (0.5, 2.8), (0.47, 3.1), (0.52, 3.36), (0.62, 3.58), (0.74, 3.8), (0.72, 3.94), (0.6, 3.93), (0.46, 3.72), (0.3, 3.6), (0.12, 3.58), (0.07, 3.5), (0.0, 3.48)]
    hide = Sheet(*frame).shape([(x * (0.96 + 0.05 * math.sin(z * 7)), z) for x, z in half] + [(-x * (1.0 + 0.05 * math.sin(z * 5 + 1)), z - 0.03 * x) for x, z in half[::-1]]).distance()
    sag = lambda p: -0.2 - 0.07 * np.cos(p[:, 0] * 3.2) * step(3.9, 2.9, p[:, 2]) + 0.04 * np.sin(p[:, 0] * 9 + p[:, 2] * 2.3)

    def solid(p):
        f = hide(p[:, 0], p[:, 2]) + 0.03 * np.abs(((p[:, 0] * 11 + p[:, 2] * 9 + 2 * fbm(p, 2, 2, 31)) % 1) - 0.5)
        t = 0.018 + 0.045 * np.clip(-f / 0.16, 0, 1) ** 0.6
        return np.maximum((np.abs(p[:, 1] - sag(p)) - t) * 0.8, f * 0.9)

    def hair(p):  # locks that lie downwards and part over the back
        q = np.stack([p[:, 0] - 0.12 * np.sign(p[:, 0]) * (p[:, 2] - 3), p[:, 1], p[:, 2]], -1)
        return fbm(q, 13, 3, 4, (1, 0.4, 0.42)), fbm(q, 60, 2, 5, (1, 0.4, 0.16))

    def detail(p, d):
        lock, strand = hair(p)
        front = step(0.03, -0.02, p[:, 1] - sag(p))
        return d + front * (0.07 * lock + 0.022 * strand) + (1 - front) * 0.008 * fbm(p, 12, 3, 6)

    def paint(s):
        lock, strand = hair(s.p)
        front = step(0.03, -0.02, s.p[:, 1] - sag(s.p))
        back = np.exp(-(s.p[:, 0] / 0.2) ** 2)
        c = mix(rgb("6f6354")[None], rgb("2d2721")[None], np.clip(back * 0.85 + 0.2 + 0.9 * fbm(s.p, 2.2, 3, 7), 0, 1)[:, None])
        c = c * (1 + 0.45 * lock + 1.0 * strand)[:, None]
        c = lay(c, rgb("a59a87"), step(0.16, 0.02, -hide(s.p[:, 0], s.p[:, 2])) * 0.55 * np.clip(0.7 + 2 * strand, 0, 1))
        c = lay(c, rgb("17130f"), step(0.1, 0.8, s.hollow) * 0.6)
        raw, r, m = leather(s, "7a6549", 8)
        return mix(raw, c, front[:, None]), 0.9 - 0.06 * front, 0 * front

    big, at = 1.33, (1.35, 0.0, 2.55)  # the middle of the hide, beside the trunk

    def laces(p):
        d = np.full(len(p), 9, np.float32)
        for x, low in ((-0.66, 3.84), (-0.3, 3.56), (0.28, 3.56), (0.67, 3.84)):
            X, Z = x * big + at[0], (low - 3) * big + at[2]
            bx, by, bz = on_bough(X + (0.06 if x < 0 else -0.04))
            hook = [(X, -0.235, Z), (X, -0.33, Z + 0.12), (bx, by - 0.14, bz - 0.02), (bx, by, bz + 0.125), (bx, by + 0.12, bz - 0.02), (X, -0.13, Z + 0.12), (X, -0.235, Z)]
            d = np.minimum(d, rod(p, spline(hook, 18), np.full(18, 0.024))[0])
        return d
    return [moved(Part("Pelt", (-0.9, -0.42, 1.85), (0.9, -0.02, 4.02), solid, detail, paint, 900, 0.0105, 1.1, (), True), big, (0, 0, 3), at),
            Part("Laces", (0.3, -0.42, 3.15), (2.4, 0.12, 4.82), laces, lambda p, d: d + 0.005 * np.sin((p[:, 2] + p[:, 0]) * 130), lambda s: cord(s, "7a6a4c", 4), 300, 0.0078, 0.8)]


def heart():
    """What a great beast carried in its chest, wrapped in waxed cloth and corded shut: the group knows what is in it."""
    at = A([0.02, -0.2, 3.1])

    def solid(p):
        q = p - at
        r = np.interp(q[:, 2], (-0.52, -0.35, 0.0, 0.28, 0.42, 0.52, 0.66), (0.12, 0.3, 0.42, 0.34, 0.13, 0.11, 0.2)).astype(np.float32)
        a = np.arctan2(q[:, 1], q[:, 0])
        r = r * (1 + 0.1 * np.cos(a * 2 + 0.6) + 0.06 * np.sin(a * 3))
        r = r + 0.035 * np.sin(a * 9) * step(0.3, 0.42, q[:, 2])
        return np.maximum((np.hypot(q[:, 0], q[:, 1] * 1.25) - r) * 0.6, np.maximum(q[:, 2] - 0.62 - 0.05 * np.sin(a * 4), -0.52 - q[:, 2]))

    def bound(q):
        a = np.arctan2(q[:, 1], q[:, 0])
        lines = [np.abs(q[:, 2] - 0.12 * np.sin(a + 0.7) + 0.02), np.abs(q[:, 2] - 0.3 * np.sin(a * 1 + 2.4)) * 0.9, np.abs(np.hypot(q[:, 0], q[:, 1]) * np.sin(a - 0.9)) + 9 * (q[:, 2] > 0.42), np.abs(q[:, 2] - 0.45) * 0.55]
        return np.min(lines, axis=0)

    def detail(p, d):
        q = p - at
        k = bound(q)
        crease = fbm(p, 5, 4, 3, (1, 1, 0.5))
        return d + 0.05 * crease + 0.025 * step(0.09, 0.02, k) - 0.034 * np.sqrt(np.clip(1 - (k / 0.026) ** 2, 0, 1))

    def paint(s):
        q = s.p - at
        rope = step(0.03, 0.024, bound(q))
        c, r, m = leather(s, "2b2723", 5, 0.4)
        c = lay(c, rgb("4f473c"), step(0.05, 0.35, fbm(s.p, 2.5, 4, 6)) * 0.5)
        a, r2, _ = cord(s, "7d6c4c", 2)
        return mix(c, a, rope[:, None]), r * (1 - rope) + r2 * rope, m
    x, y, z = on_bough(1.45)
    top = 3.0 + 0.66 * 1.33
    hang = lambda p: np.minimum(rod(p, spline([(x, y, top - 0.1), (x + 0.02, y - 0.06, top + 0.25), (x + 0.01, y - 0.125, z - 0.03), (x, y, z + 0.125), (x, y + 0.125, z - 0.03), (x - 0.01, y + 0.04, top + 0.25), (x, y, top - 0.1)], 28), np.full(28, 0.027))[0], ellipsoid(p, (x, y, top + 0.2), (0.065, 0.08, 0.06)))
    return [moved(Part("Heart", (-0.52, -0.68, 2.54), (0.56, 0.28, 3.8), solid, detail, paint, 1100, 0.0085, 1.0), 1.33, at, (x, y, 3.0)),
            Part("Cord", (x - 0.14, y - 0.24, top - 0.16), (x + 0.16, y + 0.2, z + 0.18), hang, lambda p, d: d + 0.005 * np.sin(p[:, 2] * 140), lambda s: cord(s, "7a6a4c", 4), 160, 0.0068, 0.8)]


# ================================================================ Banner
def banner():
    """The pole of a banner: a straight young ash, an iron leaf on top, a yard held by one lashing, pegged with stones."""
    pole = branch("Pole", (0, 0, -0.1), (0.02, 0, 8.72), 0.14, 0.085, 0.03, 6, "40352a", 0.35, 420, 0.0165, 0.7)
    yard = branch("Yard", (-1.32, -0.13, 8.26), (1.3, -0.13, 8.33), 0.075, 0.06, 0.02, 3, "40352a", 0.3, 200, 0.0115, 0.9)
    tie = lashing("Tie", (-0.13, -0.06, 8.16), (0.13, -0.06, 8.43), 0.15, 1.4, 0.055, "6b5c42", 200, 0.0095, 0.9)
    leaf = Sheet(-0.3, 0.3, 8.5, 9.4).shape([(0, 9.28), (0.1, 9.08), (0.13, 8.95), (0.09, 8.84), (0.035, 8.78), (-0.035, 8.78), (-0.09, 8.84), (-0.13, 8.95), (-0.1, 9.08)]).distance()

    def tip(p):
        f = leaf(p[:, 0], p[:, 2])
        blade = np.maximum((np.abs(p[:, 1]) - np.minimum(0.006 + 0.3 * np.clip(-f, 0, 1), 0.035)) * 0.94, f)
        socket = np.maximum(np.hypot(p[:, 0] - 0.01, p[:, 1]) - np.interp(p[:, 2], (8.5, 8.62, 8.84), (0.125, 0.11, 0.04)).astype(np.float32), np.maximum(8.5 - p[:, 2], p[:, 2] - 8.86))
        return smooth_min(blade, socket, 0.02)
    rocks = trophy_post()[4]
    return [pole, yard, tie, Part("Tip", (-0.17, -0.15, 8.48), (0.17, 0.15, 9.32), tip, lambda p, d: d + hammered(p, 0.07, 0.006, 1) + 0.003 * fbm(p, 20, 3, 2), lambda s: iron(s, 3, 0.5, 1.0), 180, 0.0078, 1.1), rocks]


def banner_cloth():
    """Undyed cloth, pale and grey so that a group's colour can be laid over it; hangs from the yard, torn at the foot, a woven row of wedges above the hem."""
    frame = (-1.3, 1.3, 3.5, 8.6)
    rng = np.random.default_rng(12)
    foot = [(x, 4.25 - 0.3 * (1 - abs(x) / 1.15) + rng.uniform(-0.17, 0.13)) for x in np.linspace(-1.12, 1.12, 21)]
    flag = Sheet(*frame).shape([(-1.15, 8.24), (1.15, 8.24), (1.14, 6.2)] + foot[::-1] + [(-1.14, 6.1)])
    for x, top, w in ((-0.62, 4.95, 0.03), (0.34, 4.7, 0.025), (0.88, 5.35, 0.035)):  # tears that run up from the hem
        flag.shape([(x - w, 3.6), (x + w * 1.4, 3.6), (x + 0.02, top)], 0)
    flag = flag.distance()
    mark = Sheet(*frame)
    for x, z, far, turn in ((-0.98, 5.2, 0.34, 0.0), (-0.8, 5.2, 0.34, 0.0), (-0.66, 5.05, 0.3, math.pi / 2), (-0.3, 5.22, 0.36, 0.5), (-0.1, 5.2, 0.2, 0.0), (-0.1, 4.98, 0.2, 0.0), (0.06, 5.12, 0.32, math.pi / 2), (0.06, 4.94, 0.32, math.pi / 2), (0.52, 5.2, 0.34, 0.0), (0.68, 5.22, 0.34, -0.5), (0.98, 5.2, 0.34, 0.0)):
        mark.shape(C.wedge((x, z), far, turn, 0.15))
    mark.shape([(-1.2, 5.32), (1.2, 5.32), (1.2, 5.29), (-1.2, 5.29)]).shape([(-1.2, 4.75), (1.2, 4.75), (1.2, 4.72), (-1.2, 4.72)])
    mark = mark.relief(0.02)

    def hang(p):
        down = np.clip((8.2 - p[:, 2]) / 4.2, 0, 1)
        fold = 0.11 * np.sin(p[:, 0] * 6.4 + 0.8 * np.sin(p[:, 2] * 0.9)) + 0.05 * np.sin(p[:, 0] * 13 + 1 + p[:, 2] * 0.5)
        return -0.21 - 0.05 * down + fold * (0.5 + 1.25 * down) - 0.12 * down * np.sin(p[:, 0] * 1.4 + 0.6)

    def solid(p):
        return np.maximum((np.abs(p[:, 1] - hang(p)) - 0.022) * 0.72, flag(p[:, 0], p[:, 2]))

    def detail(p, d):
        weave = np.sin(p[:, 0] * 190) * np.sin(p[:, 2] * 190) * 0.0012
        return d + weave + 0.016 * fbm(p, 4, 4, 2) - 0.006 * mark(p[:, 0], p[:, 2])

    def paint(s):
        big, small = fbm(s.p, 1.3, 4, 3), fbm(s.p, 22, 3, 4, (1, 1, 0.3))
        c = rgb("c9c5bd")[None] * (1 + 0.22 * big + 0.2 * small)[:, None]
        c = lay(c, rgb("6f6b64"), mark(s.p[:, 0], s.p[:, 2]) * 0.8)
        low = step(5.2, 4.0, s.p[:, 2] + 0.8 * big)
        c = lay(c, rgb("6e665b"), low * 0.7)  # mud and rain
        c = lay(c, rgb("8a857c"), step(0.06, 0.0, -flag(s.p[:, 0], s.p[:, 2])) * 0.6)
        return lay(c, rgb("57534d"), step(0.2, 0.9, s.hollow) * 0.6), 0.93 + 0 * big, 0 * big

    def loops(p):
        d = np.full(len(p), 9, np.float32)
        for x in (-1.02, -0.62, -0.24, 0.26, 0.64, 1.02):
            z = 8.295 + 0.027 * x
            ring = np.hypot(p[:, 1] + 0.13, p[:, 2] - z)
            d = np.minimum(d, np.maximum(np.abs(ring - 0.1) - 0.016, np.abs(p[:, 0] - x) - 0.06))
        return d
    return [Part("Cloth", (-1.22, -0.8, 3.75), (1.22, 0.36, 8.28), solid, detail, paint, 900, 0.0145, 1.0, (), True),
            Part("Loops", (-1.12, -0.27, 8.12), (1.12, 0.01, 8.47), loops, lambda p, d: d + 0.005 * fbm(p, 14, 3, 2), lambda s: (rgb("b5b0a6")[None] * (1 + 0.5 * fbm(s.p, 9, 3, 2) - 0.5 * s.hollow)[:, None], 0.93 + 0 * s.edge, 0 * s.edge), 300, 0.0085, 0.8)]


WEAPONS = {"Campfire": campfire, "PotRack": pot_rack, "Spit": spit, "Ladle": ladle, "Bowl": bowl, "Stew": stew, "TrophyPost": trophy_post, "Pelt": pelt, "Heart": heart, "Banner": banner, "BannerCloth": banner_cloth}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    for name in sys.argv[2].split(","):
        print(name, C.build(name, WEAPONS[name](), out, SIZES[name]), "triangles", flush=True)
