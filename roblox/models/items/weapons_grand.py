"""The dark fantasy weapons and the true swords, second round: carved as solids (carve.py).

Purpose: one clear shape per weapon, joints that could hold, wear where hands and blows really land.
Dependencies: carve.py. Public API: WEAPONS (name -> parts). Run: python3 weapons_grand.py <out> <Name>
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np

import carve as C
from carve import Part, Sheet, Spot, box, cells, curve, ellipsoid, fbm, hammered, mix, noise, rod, section, smooth_max, smooth_min, spline, step

A = np.array


def rgb(text: str):
    return A([int(text[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def lay(colour, other, mask):
    return mix(colour, other if getattr(other, "ndim", 1) > 1 else other[None], np.clip(mask, 0, 1)[:, None])


# ---------------------------------------------------------------- what things are made of
def iron(s: Spot, seed=0, rust=0.5, worn=0.75, dark="3a3836"):
    """Forged iron: a black scale skin, bare metal on what gets rubbed, brown where water sits."""
    big, small = fbm(s.p, 3.2, 4, seed), fbm(s.p, 30, 3, seed + 1)
    c = rgb(dark)[None] * (1 + 0.5 * big + 0.35 * small)[:, None]
    bare = step(0.25, 0.85, s.edge * worn + 0.5 * big + 0.25 * small)
    c = lay(c, rgb("8d8a86") * 1.0, bare * 0.85)
    brown = step(0.3, 0.9, s.hollow * 0.7 + 0.6 * s.joint + big * 0.9 + 0.2 * small) * rust
    c = lay(c, rgb("4d3a2c"), brown)
    c = lay(c, rgb("1d1a18"), step(0.35, 1, s.hollow) * 0.75)
    return c, 0.62 - 0.26 * bare + 0.28 * brown + 0.12 * small, 0.9 - 0.65 * brown


def bronze(s: Spot, bare, seed=0, green=1.0):
    """Bell metal: a brown skin from the mould, green where rain sat, pale gold only where it was ground or rubbed."""
    big, mid, small = fbm(s.p, 1.7, 4, seed, (1, 1, 0.45)), fbm(s.p, 9, 4, seed + 1, (1, 1, 0.5)), fbm(s.p, 48, 3, seed + 2)
    c = mix(rgb("2f2820")[None], rgb("54442f")[None], np.clip(0.5 + big + 0.5 * mid, 0, 1)[:, None])
    c = c * (1 + 0.3 * small)[:, None]
    wet = step(0.25, 0.75, 0.75 * s.hollow + 0.9 * big + 0.5 * mid + 0.26) * green
    crust = step(0.38, 0.8, 0.7 * s.hollow + 0.9 * big + 0.8 * mid + 0.3 * small) * green
    c = lay(c, rgb("50614f"), wet * 0.75)
    c = lay(c, rgb("7d9683"), crust * 0.8)
    rub = np.clip(step(0.45, 1.15, s.edge * 1.1 + 0.45 * mid + 0.3 * big) * 0.7 + bare, 0, 1)
    shine = mix(rgb("94794b")[None], rgb("c2a874")[None], np.clip(0.5 + small + mid, 0, 1)[:, None])
    c = lay(c, shine, rub)
    c = lay(c, rgb("1e1b16"), step(0.45, 1.1, s.hollow + 0.6 * s.joint) * 0.8 * (1 - 0.7 * bare))
    return c, 0.6 - 0.27 * rub + 0.25 * crust + 0.1 * small, 0.85 - 0.6 * np.clip(wet * 0.6 + crust, 0, 1) * (1 - rub)


def leather(s: Spot, tone="3b2a20", seed=0, polish=0.0):
    """Old hide: dark and shiny where the hand lives, pale and cracked on its edges."""
    big, grain = fbm(s.p, 5, 3, seed), fbm(s.p, 70, 2, seed + 1)
    c = rgb(tone)[None] * (1 + 0.45 * big + 0.35 * grain)[:, None]
    c = lay(c, rgb(tone) * 1.9 + 14, step(0.25, 0.95, s.edge + 0.4 * grain) * 0.6)
    c = lay(c, rgb("120d0a"), step(0.3, 1.0, s.hollow + 0.7 * s.joint) * 0.8)
    return c, 0.66 - 0.22 * polish + 0.15 * grain, 0 * big


def cord(s: Spot, tone="5d5240", seed=0):
    big, grain = fbm(s.p, 6, 3, seed), fbm(s.p, 60, 2, seed)
    c = rgb(tone)[None] * (1 + 0.5 * big + 0.5 * grain)[:, None]
    c = lay(c, rgb(tone) * 1.5, step(0.3, 0.9, s.edge) * 0.5)
    return lay(c, rgb("17130f"), step(0.15, 0.9, s.hollow + 0.5 * s.joint) * 0.85), 0.88 + 0 * big, 0 * big


def steel(s: Spot):
    """Filed and polished iron of a hilt: bright where hands rub it, brown in the corners."""
    big, across = fbm(s.p, 4, 4, 2), fbm(s.p, 34, 3, 4, (4, 1, 1))
    c = mix(rgb("8c8d90")[None], rgb("aeafb2")[None], np.clip(0.5 + 0.3 * across + 0.9 * big, 0, 1)[:, None])
    c = lay(c, rgb("c3c4c6"), step(0.3, 0.95, s.edge) * 0.75)
    c = lay(c, rgb("2e2a27"), step(0.2, 0.9, s.hollow + 0.7 * s.joint) * 0.85)
    brown = step(0.25, 0.5, big + 0.3 * s.hollow)
    return lay(c, rgb("50443a"), brown * 0.5), 0.24 + 0.08 * across + 0.3 * brown + 0.25 * s.hollow, 1 - 0.5 * brown


# ---------------------------------------------------------------- shared joints
def wrap(p, d, pitch, height, sway=0.0):
    """An overlapping strap wound round a grip: every turn rises and drops over the next."""
    turn = np.arctan2(p[:, 1], p[:, 0]) / (2 * math.pi)
    k = (p[:, 2] / pitch + turn + sway * fbm(p, 4, 2, 5)) % 1
    return d - height * k * step(1, 0.93, k) + 0.3 * height * (k > 0.97)


def twine(p, d, pitch, height):
    """Cord wound tight, each turn itself laid from strands."""
    a = np.arctan2(p[:, 1], p[:, 0]) / (2 * math.pi)
    k = (p[:, 2] / pitch + a) % 1 - 0.5
    strand = np.sin((a * 26 + k * 1.3) * 2 * math.pi) * 0.12 * height
    return d - height * np.sqrt(np.clip(1 - (k * 2.05) ** 2, 0, 1)) - strand


# ================================================================ Bellbreaker
def bellbreaker():
    """A shard of a great bell's wall, still thick at the lip that was struck. Its crown's loops guard the hand,
    the crack is stopped by a drilled hole and locked with iron keys let into the bronze; the clapper is its pommel."""
    rng = np.random.default_rng(12)
    right = curve((0.5, 0.27), (1.2, 0.31), (2.4, 0.36), (3.6, 0.47), (4.6, 0.7), (5.2, 0.95), (5.7, 1.2))
    left = curve((0.5, 0.27), (1.2, 0.32), (2.2, 0.35), (3.4, 0.38), (4.4, 0.45), (5.0, 0.53), (5.5, 0.6))
    lip = lambda x: 5.32 + 0.4 * x - 0.1 * x * x
    wall = lambda p: 0.46 * p[:, 0] ** 2 * step(0.5, 1.6, p[:, 2]) + 0.075 * np.clip(p[:, 2] - 3.9, 0, 3) ** 1.7 - 0.03  # hollow across, flaring to the lip

    # the drawing on the wall, in x and distance from the lip (as z downwards)
    frame = (-1.3, 1.3, -5.2, 0.1)
    letters, bands = Sheet(*frame), Sheet(*frame)
    for s0, w in ((0.66, 0.1), (1.72, 0.1), (3.42, 0.09)):
        bands.shape([(-1.3, -s0 - w / 2), (1.3, -s0 - w / 2), (1.3, -s0 + w / 2), (-1.3, -s0 + w / 2)])
    # one line of cuneiform: only wedges, each with its own head, pressed clear of one another
    signs = ([(0, 0, 0), (0.11, 0, 0), (0.055, -0.33, 0)], [(-0.02, -0.06, 90), (-0.02, -0.2, 90), (0.2, 0, 0)], [(0.03, -0.12, 45), (0.16, 0, 0), (0.16, -0.33, 0)],
             [(0, 0, 0), (0.08, -0.1, 90), (0.08, -0.25, 90), (0.08, -0.4, 90)], [(0.02, -0.1, 45), (0.02, -0.32, 45), (0.19, -0.02, 0)])
    x = -1.06
    for k in (0, 1, 3, 2, 4, 1, 0, 2):
        for dx, dz, turn in signs[k]:
            letters.shape(C.wedge((x + dx, -0.88 + dz), 0.27 if turn != 45 else 0.17, math.radians(turn), 0.1 if turn != 45 else 0.14))
        x += 0.315
    letters, bands = letters.relief(0.02), bands.relief(0.045)

    path = [(0.30, 5.6), (0.27, 5.2), (0.16, 4.93), (0.23, 4.62), (0.09, 4.3), (0.15, 3.95), (0.02, 3.6), (0.06, 3.3), (-0.02, 3.02)]
    fine, z = [], 0
    for (xa, za), (xb, zb) in zip(path, path[1:]):
        for t in np.linspace(0, 1, 7)[:-1]:
            fine.append((mix(xa, xb, t) + rng.normal(0, 0.011), mix(za, zb, t)))
    fine.append(path[-1])
    wide = lambda q: 0.008 + 0.021 * (q - 3.0) / 2.5
    flat = (-1.3, 1.3, 0.4, 5.8)
    crack = Sheet(*flat).shape([(x - wide(q), q) for x, q in fine] + [(x + wide(q), q) for x, q in fine[::-1]])
    keys = Sheet(*flat)
    for q, size, lean in ((4.78, 1.15, 0.12), (4.12, 1.0, -0.16), (3.47, 0.86, 0.2)):
        x = np.interp(q, [f[1] for f in fine[::-1]], [f[0] for f in fine[::-1]])
        c, s = math.cos(lean), math.sin(lean)
        shape = [(-0.25, 0.062), (-0.2, 0.066), (-0.12, 0.042), (0.12, 0.042), (0.2, 0.066), (0.25, 0.062), (0.25, -0.062), (0.2, -0.066), (0.12, -0.042), (-0.12, -0.042), (-0.2, -0.066), (-0.25, -0.062)]
        keys.shape([(x + (a * c - b * s) * size, q + (a * s + b * c) * size) for a, b in shape])
    crack, keys = crack.distance(), keys.distance()

    def outline(p):
        x, z = p[:, 0], p[:, 2]
        e = (right(z) - x) * 0.96
        b = x + left(z)
        top = (lip(x) - z) * 0.97
        # the corner that broke away: two rough facets
        bite = np.maximum((x + 0.06) * 0.8 - (z - 5.24) * 0.6, (x + 0.5) * 0.32 - (z - 4.72) * 0.95)
        return e, b, top, bite

    def blade(p):
        e, b, top, bite = outline(p)
        y = np.abs(p[:, 1] - wall(p)) / np.sqrt(1 + (0.92 * p[:, 0]) ** 2)
        bow = 0.13 * np.exp(-((top - 0.27) / 0.22) ** 2)
        t = 0.05 + 0.01 * np.clip(p[:, 2] - 0.6, 0, 9) + bow  # thin at the crown, thick at the lip
        t = np.minimum(t, 0.05 + 0.75 * np.clip(top, 0, 1))
        t = np.minimum(t, 0.007 + 0.33 * np.clip(e, 0, 1))
        rim = np.minimum(np.minimum(np.minimum(e, b), np.minimum(top, bite)), p[:, 2] - 0.5)
        return smooth_max((y - t) * 0.95, -rim, 0.02)

    def crown(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        d = ellipsoid(p, (0, 0, 0.6), (0.34, 0.17, 0.2))
        d = smooth_min(d, box(p, (0, 0, 0.47), (0.17, 0.135, 0.13), 0.05), 0.05)
        arch = spline([(0.16, 0, 0.66), (0.38, 0, 0.74), (0.58, 0, 0.64), (0.64, 0, 0.44), (0.55, 0, 0.28), (0.38, 0, 0.26), (0.22, 0, 0.36), (0.12, 0, 0.46)], 22)
        loop, along = rod(q, arch, np.interp(np.linspace(0, 1, 22), (0, 0.25, 0.6, 1), (0.105, 0.088, 0.082, 0.085)), 1.1)
        gone = (p[:, 0] > 0) * np.minimum(along - 0.3, 0.8 - along) + (p[:, 0] <= 0) * -1  # the loop on the edge side broke off long ago
        loop = smooth_max(loop, gone * 1.5 + 0.02 * np.sin(p[:, 1] * 60) + 0.016 * np.sin(p[:, 2] * 47), 0.012)
        return smooth_min(d, loop, 0.045), along, loop

    def body(p):
        return smooth_min(blade(p), crown(p)[0], 0.06)

    grinding = lambda p: step(0.33, 0.24, outline(p)[0] + 0.03 * fbm(p, 4, 2, 3))

    def detail(p, d):
        e, b, top, bite = outline(p)
        x, z = p[:, 0], p[:, 2]
        up = step(0.86, 1.02, z)
        ground = grinding(p) * up
        cast = (1 - ground) * step(0.03, 0.1, np.minimum(b, bite))
        raised = letters(x, -top) * 0.03 * step(0.3, 0.52, noise(p, 1.9, 4) + 0.1) + np.sqrt(bands(x, -top)) * 0.046 * step(0.16, 0.34, noise(p, 2.6, 2))
        d = d - raised * cast * up
        d = d + 0.007 * fbm(p, 6, 4, 2) * (1 - 0.8 * ground) + 0.0035 * fbm(p, 42, 3, 6) * (1 - 0.85 * ground)
        near, _ = cells(p, 0.075, 3)
        pits = np.clip(1 - near / (0.1 + 0.34 * np.clip(fbm(p, 3, 2, 9) + 0.1, 0, 1)), 0, 1) * (noise(p, 5, 11) > 0.45)
        d = d + 0.017 * np.sqrt(pits) * (1 - ground)
        # broken, not cut: grainy facets where the shard tore out of the bell
        torn = np.maximum(step(0.075, 0.0, b), step(0.07, 0.0, bite)) * up
        d = d + torn * (0.05 * np.abs(fbm(p, 5, 3, 14)) + 0.012 * fbm(p, 34, 3, 5))
        # blows along the edge: a few deep, many small
        for at, r, deep in ((1.75, 0.07, 0.032), (2.62, 0.05, 0.024), (3.05, 0.12, 0.05), (4.34, 0.08, 0.04), (4.9, 0.14, 0.05)):
            d = smooth_max(d, deep - np.sqrt((e * 1.0) ** 2 + ((z - at) * 0.42 * 0.13 / r) ** 2 + (p[:, 1] - wall(p)) ** 2 * 0.2), 0.008)
        d = d + 0.012 * step(0.05, 0, e) * np.clip(fbm(p, 16, 2, 8), 0, 1) * 2
        # the crack, its stop hole, and the iron keys in their beds
        k = keys(x, z)
        gap = np.minimum(crack(x, z), np.hypot(x + 0.02, z - 2.99) - 0.036)
        opened = gap - 0.022 * step(0.05, 0, np.abs(d))
        d = np.where(k > 0.012, smooth_max(d, -opened, 0.012), d)
        dome = -0.014 * step(0, 0.03, -k) + hammered(p, 0.08, 0.006, 4)
        d = np.where(k < 0, d + dome - raised * 0, d)
        return np.maximum(d, 0.03 - np.abs(k + 0.004) * 3.4)

    def paint(s):
        x, z = s.p[:, 0], s.p[:, 2]
        k = keys(x, z)
        bare = grinding(s.p) * step(0.86, 1.02, z)
        hand = step(0.3, 0.1, np.abs(z - 0.3)) * step(0.3, 0.12, np.abs(x)) * 0.3  # fingers polish the crown
        c, r, m = bronze(s, hand, 2, 1 - 0.9 * bare)
        # bare bronze: one calm colour, thin scratches from the stone and from use, dirt only in the chips
        q = s.p @ A([[0.94, 0, 0.34], [0, 1, 0], [-0.34, 0, 0.94]], np.float32)
        fine = step(0.27, 0.42, fbm(s.p, 30, 2, 2, (0.12, 1, 2.2))) + step(0.3, 0.45, fbm(q, 24, 2, 5, (2.4, 1, 0.1)))
        calm = fbm(s.p, 1.6, 3, 7)
        metal_ = mix(rgb("917348")[None], rgb("ab8c5e")[None], np.clip(0.5 + calm, 0, 1)[:, None])
        metal_ = lay(metal_, rgb("d9bd88"), fine * 0.5)
        metal_ = lay(metal_, rgb("3a2d1c"), step(0.25, 0.9, s.hollow) * 0.85)
        metal_ = lay(metal_, rgb("e2cda0"), step(0.03, 0.01, outline(s.p)[0]) * 0.6)
        c, r, m = lay(c, metal_, bare), mix(r, 0.27 + 0.1 * calm - 0.05 * fine, bare), mix(m, 1.0, bare)
        torn = step(0.05, 0.0, outline(s.p)[3]) * step(0.86, 1.02, z)
        c = lay(c, rgb("8a6f45") * 1.0, torn * 0.45)
        ci, ri, mi = iron(s, 4, 0.7)
        bleed = step(0.1, 0.0, k) * step(0, 0.5, fbm(s.p, 7, 3, 3, (1, 1, 0.3)) + 0.25)  # rust that ran out of the keys
        c = lay(c, rgb("4a3526"), bleed * 0.6)
        key = k < 0.002
        c = np.where(key[:, None], ci, c)
        return c, np.where(key, ri, r), np.where(key, mi, m)

    shell = Part("Bell", (-0.78, -0.34, 0.1), (1.24, 1.02, 5.72), body, detail, paint, 3500, 0.0078, 1.0, ("Ferrule",))
    return [shell, *long_grip(0.24, -1.2, 0.098, 0.082, "33241b", -0.5), *clapper(-1.2)]


def long_grip(top, bottom, rx, ry, tone, riser):
    """Two hands long: wood under a wound strap, cord ridges under the leather, an iron ferrule against the guard."""
    wide = curve((bottom, 0.9), (mix(bottom, riser, 0.5), 1.05), (riser, 0.94), (mix(riser, top, 0.5), 1.03), (top, 0.95))

    def core(p):
        w = wide(p[:, 2])
        return np.maximum(section(p[:, 0], p[:, 1], rx * w, ry * w), np.maximum(p[:, 2] - top, bottom - p[:, 2]))

    def detail(p, d):
        for z in (top - 0.1, riser - 0.035, riser + 0.035, bottom + 0.08):
            d = d - 0.017 * np.exp(-((p[:, 2] - z) / 0.018) ** 2)
        d = wrap(p, d, 0.155, 0.013, 0.1)
        press = step(0.24, 0.05, np.abs(p[:, 2] - (top + riser) / 2)) + step(0.24, 0.05, np.abs(p[:, 2] - (bottom + riser) / 2))
        return d + 0.004 * fbm(p, 20, 3, 1) + 0.005 * press * noise(p, 7, 2) + 0.0025 * np.clip(fbm(p, 55, 2, 3, (1, 1, 2)), 0, 1)

    def paint(s):
        held = step(0.3, 0.08, np.abs(s.p[:, 2] - (top + riser) / 2)) + step(0.3, 0.08, np.abs(s.p[:, 2] - (bottom + riser) / 2))
        return leather(s, tone, 3, np.clip(held, 0, 1))

    ring = lambda p: np.maximum(section(p[:, 0], p[:, 1], rx * 1.28, ry * 1.32), np.abs(p[:, 2] - top - 0.045) - 0.055)
    groove = lambda p, d: d + 0.012 * np.exp(-((p[:, 2] - top - 0.045) / 0.012) ** 2) + hammered(p, 0.06, 0.006, 2)
    r = rx * 1.4
    return [Part("Grip", (-r, -r, bottom - 0.02), (r, r, top + 0.02), core, detail, paint, 420, 0.006, 1.0, ("Ferrule", "Pommel")),
            Part("Ferrule", (-r, -r, top - 0.03), (r, r, top + 0.12), ring, groove, lambda s: iron(s, 1, 0.5), 140, 0.006, 1.0, ("Grip",))]


def clapper(top):
    """The bell's own tongue: a forged shank, a ball flattened where it struck for a hundred years, the small flight below."""
    def solid(p):
        shank, _ = rod(p, [(0, 0, top + 0.02), (0, 0, top - 0.1), (0, 0, top - 0.2)], [0.098, 0.07, 0.08])
        d = smooth_min(shank, ellipsoid(p, (0, 0, top - 0.3), (0.185, 0.18, 0.165)), 0.05)
        d = smooth_min(d, rod(p, [(0, 0, top - 0.42), (0, 0, top - 0.56)], [0.06, 0.078])[0], 0.05)
        return smooth_max(smooth_max(d, np.abs(p[:, 0]) - 0.165, 0.03), np.maximum(top - 0.6 - p[:, 2], p[:, 2] - top - 0.01), 0.02)

    def detail(p, d):
        return d + hammered(p, 0.085, 0.011, 1) + 0.005 * fbm(p, 24, 3, 2) + 0.012 * np.exp(-((p[:, 2] - top + 0.06) / 0.014) ** 2)

    def paint(s):
        c, r, m = iron(s, 2, 0.6)
        struck = step(0.15, 0.163, np.abs(s.p[:, 0])) * step(0.15, 0.06, np.abs(s.p[:, 2] - top + 0.3))
        return lay(c, rgb("8f8b84"), struck * 0.8), r - 0.25 * struck, m
    return [Part("Pommel", (-0.22, -0.22, top - 0.63), (0.22, 0.22, top + 0.04), solid, detail, paint, 520, 0.006, 1.0, ("Grip",))]


# ================================================================ Ribcleaver
def ribcleaver():
    """A leviathan's rib, used as it grew: the joint end guards the hand, the shaft carries one long iron edge.
    The iron sits in a groove under straps that go right round the bone. One strap broke; rope does its work now."""
    bow = curve((-1.3, -0.1), (-0.6, -0.01), (0.2, 0), (1.0, 0.06), (2.0, 0.2), (3.0, 0.24), (3.9, 0.1), (4.6, -0.16), (5.2, -0.5), (5.7, -0.88))
    half = curve((0.2, 0.12), (0.7, 0.13), (1.15, 0.17), (1.7, 0.25), (2.5, 0.31), (3.6, 0.35), (4.5, 0.33), (5.2, 0.26))
    thick = curve((0.2, 0.11), (0.7, 0.115), (1.3, 0.135), (2, 0.135), (3.6, 0.112), (5.2, 0.075))
    jut = curve((1.35, 0.0), (1.5, 0.1), (1.8, 0.14), (3, 0.18), (4.2, 0.24), (4.9, 0.28), (5.35, 0.2), (5.72, 0.02))
    wave = lambda z: 0.035 * np.sin(z * 1.1 + 0.4)

    def place(p):
        z = p[:, 2]
        slope = (bow(z + 0.02) - bow(z - 0.02)) / 0.04
        return (p[:, 0] - bow(z)) / np.sqrt(1 + slope ** 2), p[:, 1] - wave(z), z

    def shaft(p):
        u, y, z = place(p)
        h, t = half(z), thick(z)
        d = section(u, y, h, t * (1 - 0.22 * np.clip(u / h, -1, 1)), 2.3)
        end = (z - 4.93) * 0.8 + (u + 0.02) * 0.6 + 0.028 * np.sin(u * 34) + 0.016 * np.sin(u * 71 + y * 30)  # snapped, never sawn
        return smooth_max(smooth_max(d, end, 0.03), 0.66 - z, 0.03)

    def bone(p):
        d = shaft(p)
        x, y, z = p[:, 0] - bow(p[:, 2]), p[:, 1], p[:, 2]
        # the joint: the shaft spreads to both sides into two heads of unlike size, both snapped off
        rise = np.where(x < 0, 0.9, 1.02)
        spread_ = section(y, z - rise - 0.25 * np.abs(x), 0.165 - 0.05 * np.abs(x), 0.2 - 0.12 * np.abs(x), 2.4)
        torn = np.where(x < 0, -x - 0.4, x - 0.3) + 0.035 * np.sin(y * 31 + z * 9) + 0.03 * np.sin(z * 43 + 1) + 0.3 * (z - rise) * np.sign(x)
        return smooth_min(d, smooth_max(spread_, torn, 0.015), 0.13)

    def bone_detail(p, d):
        u, y, z = place(p)
        v = u / half(z)
        joint = step(0.2, 0.27, np.abs(p[:, 0] - bow(z))) * step(1.5, 1.2, z)
        d = d + 0.045 * np.exp(-((v + 0.3) / 0.2) ** 2) * (y > 0) * step(1.3, 1.9, z)  # the groove every rib carries
        d = d + 0.06 * fbm(p, 1.9, 3, 1, (1, 1, 0.5)) + 0.012 * fbm(p, 9, 3, 12, (1, 1, 0.3))
        d = d + 0.003 * fbm(p, 60, 2, 2, (1, 1, 0.5))
        # drying cracks run with the grain
        line = np.abs(fbm(p + A([0.03, 0, 0]) * np.sin(z * 9)[:, None], 7, 2, 7, (1, 1, 0.09)))
        open_ = step(0.36, 0.6, noise(p, 1.5, 9, (1, 1, 0.5)))
        d = d + 0.03 * step(0.05, 0.0, line) * open_ * (1 - joint)
        # pores: few on the shaft, a sponge on the joint and at the broken end
        end = -((z - 4.93) * 0.8 + (u + 0.02) * 0.6)
        sponge = np.maximum(step(0.07, 0.0, end), joint)
        near, _ = cells(p, 0.034, 5)
        d = d + 0.024 * sponge * step(0.62, 0.25, near) + 0.035 * step(0.05, 0, end) * fbm(p, 6, 3, 3)
        near, _ = cells(p, 0.03, 9, (1, 1, 0.6))  # fine pores, in patches
        d = d + 0.0075 * step(0.34, 0.1, near) * step(0.42, 0.66, noise(p, 2.6, 13))
        near, _ = cells(p, 0.2, 8, (1, 1, 0.5))
        d = d + 0.026 * step(0.13, 0.05, near) * (noise(p, 2.2, 6) > 0.45)
        # the lip of the slot is cut with a knife and rubbed round
        return d + 0.03 * np.exp(-((v - 0.97) / 0.06) ** 2) * step(1.45, 1.6, z)

    def bone_paint(s):
        u, y, z = place(s.p)
        big, spot = fbm(s.p, 1.5, 4, 1), fbm(s.p, 8, 3, 5)
        c = mix(rgb("81775f")[None], rgb("aba088")[None], np.clip(0.5 + 1.1 * big + 0.35 * spot, 0, 1)[:, None])
        c = lay(c, rgb("736c5c"), step(0.05, 0.5, fbm(s.p, 2.3, 3, 8)) * 0.5)
        low = (y > 0) * np.exp(-((u / half(z) + 0.3) / 0.28) ** 2) * step(1.3, 1.9, z)
        c = lay(c, rgb("77613a"), np.clip(low * 0.6 + step(0.05, 0.7, s.hollow + 0.3 * spot) * 0.75, 0, 0.9))  # old fat yellows the hollows
        near, _ = cells(s.p, 0.03, 9, (1, 1, 0.6))
        c = lay(c, rgb("5d4f38"), step(0.36, 0.12, near) * step(0.42, 0.66, noise(s.p, 2.6, 13)) * 0.7)
        held = step(1.55, 0.75, z + 0.35 * big) * (z > 0) + (z <= 0)
        c = lay(c, rgb("4c3c28"), np.clip(held * (0.62 + 0.5 * spot), 0, 0.8))  # hands and grease
        c = lay(c, rgb("c4b99e"), step(0.35, 1.0, s.edge) * 0.55 * (1 - 0.5 * held))
        c = lay(c, rgb("2a2116"), step(0.45, 1.1, s.hollow) * 0.85)
        close = np.exp(-np.clip(iron_field(s.p), 0, 1) / 0.055)
        stain = np.clip(close * 1.1 + step(0.45, 0.1, half(z) - u) * 0.35 * step(-0.1, 0.4, fbm(s.p, 6, 3, 4, (1, 1, 0.25))), 0, 1)
        c = lay(c, rgb("553f2b"), stain * 0.5)
        return c, 0.64 + 0.15 * spot - 0.24 * held, 0 * z

    # straps right round the bone: middle, half width, lean, where the rivets sit (share of the half width)
    straps = ((1.86, 0.105, 0.1, (-0.45, 0.35)), (2.72, 0.175, -0.06, (-0.55, -0.05, 0.45)), (4.22, 0.125, 0.14, (-0.35, 0.3)))
    stub = (3.5, 0.1)  # the fourth snapped; only its root on the edge side is left

    def strap_field(u, z):
        d = np.full_like(u, 9)
        for zc, w, lean, _ in straps:
            d = np.minimum(d, np.abs(z - zc - lean * u) - w - 0.012 * np.sin(u * 19 + zc * 5))
        torn = 0.17 - u + 0.02 * np.sin(z * 55) + 0.012 * np.sin(z * 117)
        return np.minimum(d, np.maximum(np.abs(z - stub[0] - 0.05 * u) - stub[1], torn))
    rivets = [(at * float(half(zc)), zc + lean * at * float(half(zc)) + 0.03 * (-1) ** i) for zc, w, lean, ats in straps for i, at in enumerate(ats)] + [(0.24, 3.52)]
    nicks = ((3.05, 0.018), (3.62, 0.04), (3.86, 0.022), (4.3, 0.05), (4.52, 0.02), (4.85, 0.032))  # where it strikes

    def rim(p):
        u, y, z = place(p)
        return half(z) + jut(z) - u, u, y, z

    def iron_field(p):
        e, u, y, z = rim(p)
        back = curve((1.35, 0.08), (2.0, 0.17), (4.2, 0.2), (4.6, 0.05), (4.85, -0.3), (5.1, -0.22), (5.4, 0.04), (5.72, 0.27))(z)  # past the bone the iron is a whole blade
        t = np.minimum(0.042, 0.005 + 0.21 * np.clip(e, 0, 1))
        plate = np.maximum(np.maximum(np.abs(y) - t, -e), np.maximum(back - u, np.maximum(1.45 - z, z - 5.7)))
        sheet = smooth_max(shaft(p) - 0.042, strap_field(u, z), 0.016)
        sheet = np.maximum(sheet, -0.03 - shaft(p))  # a strap, not a plug: the bone stays whole inside
        d = smooth_min(plate, sheet, 0.02)
        for ru, rz in rivets:
            off = (np.abs(y) - thick(z) * np.sqrt(np.clip(1 - (ru / half(z)) ** 2, 0.1, 1)) - 0.034) / 0.024
            head = np.sqrt(((u - ru) ** 2 + (z - rz) ** 2) / 0.046 ** 2 + off ** 2)
            d = smooth_min(d, (head - 1) * 0.03, 0.006)
        return d

    def iron_detail(p, d):
        e, u, y, z = rim(p)
        ground = step(0.17, 0.12, e + 0.02 * fbm(p, 5, 2, 1))
        d = d + hammered(p, 0.2, 0.012, 3, (1, 1, 0.8)) * (1 - ground) + 0.006 * fbm(p, 14, 4, 2) * (1 - 0.8 * ground)
        for at, deep in nicks:
            d = smooth_max(d, deep - np.sqrt(e ** 2 + ((z - at) * 0.6) ** 2), 0.006)
        return d + 0.014 * step(0.04, 0, e) * np.clip(fbm(p, 15, 2, 8), 0, 1)

    def iron_paint(s):
        e, u, y, z = rim(s.p)
        c, r, m = iron(s, 6, 0.55)
        scratch = 0.4 * fbm(s.p, 22, 3, 2, (0.4, 1, 6)) + 0.5 * fbm(s.p, 5, 3, 3)
        ground = step(0.16, 0.11, e + 0.02 * fbm(s.p, 5, 2, 1))
        c = lay(c, mix(rgb("77756f")[None], rgb("a9a7a1")[None], np.clip(0.5 + scratch * 1.6, 0, 1)[:, None]), ground * 0.9)
        keen = step(0.035, 0.012, e)
        c = lay(c, rgb("c9c8c4"), keen * 0.8)
        return c, r * (1 - ground) + ground * (0.38 + 0.25 * scratch) - 0.1 * keen, np.maximum(m, ground)

    # the grip follows the bone, wound in hide with tarred cord at both ends
    def grip(p):
        q = p - np.stack([bow(p[:, 2]), 0 * p[:, 0], 0 * p[:, 0]], -1)
        w = curve((-1.1, 0.95), (-0.7, 1.06), (-0.4, 0.95), (0, 1.05), (0.72, 1.12))(p[:, 2])
        return np.maximum(section(q[:, 0], q[:, 1], 0.108 * w, 0.09 * w), np.maximum(p[:, 2] - 0.7, -1.08 - p[:, 2]))

    def grip_detail(p, d):
        q = p - np.stack([bow(p[:, 2]), 0 * p[:, 0], 0 * p[:, 0]], -1)
        z = p[:, 2]
        tied = (z > 0.52) | (z < -0.9) | (np.abs(z + 0.4) < 0.06)
        return np.where(tied, twine(q, d - 0.008, 0.042, 0.016), wrap(q, d, 0.17, 0.014, 0.12) + 0.005 * fbm(p, 18, 3, 1))

    def grip_paint(s):
        z = s.p[:, 2]
        tied = (z > 0.52) | (z < -0.9) | (np.abs(z + 0.4) < 0.06)
        a, b = cord(s, "4f4433", 2), leather(s, "40342a", 2, step(0.35, 0.05, np.abs(z + 0.12)))
        return np.where(tied[:, None], a[0], b[0]), np.where(tied, a[1], b[1]), 0 * z

    def knuckle(p):
        d = smooth_min(ellipsoid(p, (-0.1, 0, -1.3), (0.18, 0.14, 0.2)), ellipsoid(p, (-0.08, 0, -1.1), (0.11, 0.095, 0.16)), 0.05)
        return smooth_max(d, -1.33 - p[:, 2] + 0.25 * (p[:, 0] + 0.1), 0.025)  # sawn off; the sponge inside shows

    def knuckle_detail(p, d):
        near, _ = cells(p, 0.034, 5)
        return d + 0.022 * fbm(p, 6, 3, 4) + 0.02 * step(0.62, 0.25, near) * step(-1.26, -1.32, p[:, 2] - 0.25 * (p[:, 0] + 0.1)) + 0.005 * fbm(p, 30, 2, 2)

    def binding(p):
        u, y, z = place(p)
        return np.maximum(section(u, y, half(z) + 0.02, thick(z) + 0.02, 2.2), np.abs(z - 1.42) - 0.11)

    def binding_detail(p, d):
        u, y, z = place(p)
        return twine(np.stack([u, y, z], -1), d, 0.046, 0.02)

    def rope(p):  # goes through two holes in the iron, close behind the edge
        u, y, z = place(p)
        return np.maximum(section(u - 0.02, y, half(z) + 0.07, thick(z) + 0.05, 2.2), np.abs(z - 3.53 - 0.12 * u) - 0.14)

    def rope_detail(p, d):
        u, y, z = place(p)
        return twine(np.stack([u, y, z - 0.12 * u], -1), d, 0.062, 0.027) + 0.01 * fbm(p, 7, 2, 3)
    return [Part("Bone", (-0.75, -0.26, 0.55), (0.72, 0.26, 5.2), bone, bone_detail, bone_paint, 1300, 0.0072, 1.0, ("Grip", "Binding"), True),
            Part("Iron", (-1.1, -0.28, 1.35), (0.72, 0.28, 5.75), iron_field, iron_detail, iron_paint, 1700, 0.0065, 1.0, ("Bone",)),
            Part("Rope", (-0.3, -0.26, 3.2), (0.72, 0.26, 3.86), rope, rope_detail, lambda s: cord(s, "5a4c38", 6), 320, 0.0058, 1.0, ("Bone", "Iron"), True),
            Part("Binding", (-0.3, -0.24, 1.26), (0.5, 0.24, 1.58), binding, binding_detail, lambda s: cord(s, "4a3f30", 4), 200, 0.0055, 1.0, ("Bone",), True),
            Part("Grip", (-0.26, -0.16, -1.12), (0.2, 0.16, 0.74), grip, grip_detail, grip_paint, 420, 0.0055, 1.0, ("Bone",)),
            Part("Knuckle", (-0.34, -0.17, -1.44), (0.2, 0.17, -1.02), knuckle, knuckle_detail, bone_paint, 300, 0.006, 1.0, ("Grip",), True)]


# ================================================================ Longsword
def longsword():
    """Oakeshott XVIIIb, about 1480: a stiff hollow-ground needle, drawn thinner all the way to the point."""
    z0, length = 0.62, 3.75
    wide = curve((0, 0.178), (0.25, 0.15), (0.5, 0.122), (0.75, 0.085), (0.9, 0.05), (0.97, 0.024), (1, 0.001))
    deep = curve((0, 0.062), (0.3, 0.05), (0.7, 0.036), (0.93, 0.026), (1, 0.001))
    nicks = ((0.34, 1, 0.008), (0.41, 1, 0.005), (0.47, -1, 0.007), (0.56, 1, 0.006), (0.63, -1, 0.004))

    def mesh():
        us = np.linspace(0, 1, 1500) ** 0.97
        t = np.concatenate([np.linspace(0, 0.9, 30), np.linspace(0.92, 0.985, 8), [1.0]])  # ridge to edge
        ring = np.concatenate([t, 2 - t[::-1][1:], 2 + t[1:], 4 - t[::-1][1:-1]])
        u, q = np.meshgrid(us, ring, indexing="ij")
        side = np.where(q <= 2, 1, -1)
        face = np.where((q <= 1) | (q > 3), 1, -1)
        a = np.where(q <= 1, q, np.where(q <= 2, 2 - q, np.where(q <= 3, q - 2, 4 - q)))
        w, d = wide(u.ravel()).reshape(u.shape), deep(u.ravel()).reshape(u.shape)
        hollow = curve((0, 1), (0.03, 0.95), (0.25, 0.66), (0.55, 0.4), (0.9, 0.2), (1, 0.012))(a)  # a crisp ridge, hollow faces, a small keen bevel
        chip = sum(np.exp(-((u - at) * length / 0.018) ** 2) * (side == sd) * dp for at, sd, dp in nicks) * (a > 0.9)
        x, y, z = side * (a * w - chip * (w > 0.03)), face * d * hollow, z0 + u * length
        p = np.stack([x, y, z], -1).reshape(-1, 3).astype(np.float32)
        p[:, 1] += (np.sign(p[:, 1]) * (0.0002 * fbm(p, 40, 2, 1, (0.3, 1, 3)) + 0.0009 * fbm(p, 5, 3, 2)))
        m, n = u.shape
        i, j = np.meshgrid(np.arange(m - 1), np.arange(n), indexing="ij")
        k = lambda a_, b_: (a_ * n + b_ % n).ravel()
        quads = np.stack([k(i, j), k(i, j + 1), k(i + 1, j + 1), k(i + 1, j)], -1)
        faces = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
        e = a.ravel()
        fine = np.where(e > 0.985, 1.4, np.where(e < 0.02, 1.0, 0.0)) - 3 * chip.ravel() / 0.008
        return p, faces, np.tile(A([0, 0, 1], np.float32), (len(p), 1)), fine, fine * 0.3

    def paint(s):
        u = (s.p[:, 2] - z0) / length
        a = np.abs(s.p[:, 0]) / np.maximum(wide(u), 1e-3)
        across = fbm(s.p, 30, 3, 1, (0.16, 1, 7))  # the last stone went across the blade
        cloud, spots = fbm(s.p, 2.4, 4, 3, (1, 1, 0.6)), fbm(s.p, 55, 3, 5)
        c = mix(rgb("a2a4a7")[None], rgb("bfc1c3")[None], np.clip(0.5 + 0.12 * across + 0.6 * cloud, 0, 1)[:, None])
        oil = step(0.12, 0.5, cloud + 0.35 * spots)
        c = lay(c, rgb("66686c"), oil * 0.3)
        freckle = step(0.4, 0.62, spots + 0.5 * cloud + 0.2 * step(0.16, 0.0, u))
        c = lay(c, rgb("4a4038"), freckle * 0.6)
        keen = step(0.86, 0.9, a)
        c = lay(c, rgb("d2d4d6"), keen * 0.9)
        c = lay(c, rgb("c4c6c8"), step(0.05, 0.0, a) * 0.6)
        c = lay(c, rgb("2b2724"), step(0.05, 0.0, s.p[:, 2] - z0 - 0.12) * 0.6)
        return c, 0.2 + 0.035 * across + 0.12 * oil + 0.35 * freckle - 0.13 * keen, 1 - 0.6 * freckle

    def point(p):  # a field for the blade, for the dirt at the joint only
        return np.maximum(np.abs(p[:, 0]) - 0.17, np.abs(p[:, 1]) - 0.05)

    def cross(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        arm = spline([(0, 0, 0.29), (0.15, 0, 0.29), (0.42, 0, 0.3), (0.66, 0, 0.335), (0.79, 0, 0.385)], 20)
        d, _ = rod(q, arm, np.interp(np.linspace(0, 1, 20), (0, 0.2, 0.55, 0.85, 1), (0.066, 0.052, 0.036, 0.036, 0.04)), 0.9)
        d = smooth_min(d, ellipsoid(q, (0.815, 0, 0.396), (0.062, 0.056, 0.058)), 0.018)
        block = box(p, (0, 0, 0.3), (0.13, 0.082, 0.062), 0.03)
        tongue = np.maximum(np.abs(p[:, 0]) * 0.86 + (p[:, 2] - 0.5) * 0.5, np.maximum(np.abs(p[:, 1]) - 0.079, 0.3 - p[:, 2]))  # the point that runs up the blade
        d = smooth_min(smooth_min(d, block, 0.03), tongue, 0.02)
        return d

    def cross_detail(p, d):
        x = np.abs(p[:, 0])
        for at in (0.735, 0.765):
            d = d + 0.011 * np.exp(-((x - at) / 0.007) ** 2)
        for at in (0.15, 0.172, 0.194):
            d = d + 0.009 * np.exp(-((x - at) / 0.0065) ** 2)
        facet = np.cos(8 * np.arctan2(p[:, 1], p[:, 2] - 0.3)) * 0.002 * step(0.2, 0.28, x) * step(0.72, 0.66, x)
        return d - facet + 0.0025 * fbm(p, 14, 3, 1) + 0.001 * fbm(p, 60, 2, 2)

    low = curve((-0.98, 0.66), (-0.72, 0.84), (-0.36, 1.12), (-0.3, 1.12), (0, 1.02), (0.25, 0.86))

    def grip(p):
        w = low(p[:, 2])
        return np.maximum(section(p[:, 0], p[:, 1], 0.1 * w, 0.078 * w, 2.3), np.maximum(p[:, 2] - 0.25, -0.98 - p[:, 2]))

    def grip_detail(p, d):
        z = p[:, 2]
        for at, h in ((-0.33, 0.02), (-0.365, 0.012), (-0.295, 0.012), (0.2, 0.016), (-0.93, 0.014)):
            d = d - h * np.exp(-((z - at) / 0.014) ** 2)
        a = np.arctan2(p[:, 1], p[:, 0]) / (2 * math.pi)
        k = (z / 0.038 + a) % 1 - 0.5
        d = d - 0.006 * np.sqrt(np.clip(1 - (2 * k) ** 2, 0, 1)) * step(-0.28, -0.24, z) * step(0.19, 0.15, z)  # thread pressed into the leather
        seam = np.abs(p[:, 0] + 0.008 * np.sin(z * 46)) * (p[:, 1] < 0) + (p[:, 1] >= 0)
        d = d + 0.007 * step(0.008, 0, seam)
        return d + 0.003 * fbm(p, 24, 3, 1) + 0.0035 * np.clip(fbm(p, 9, 2, 3, (1, 1, 0.3)), 0, 1)

    def pommel(p):
        a = np.arctan2(p[:, 1] / 0.82, p[:, 0])
        r = np.hypot(p[:, 0], p[:, 1] / 0.82)
        turn = a + (p[:, 2] + 1.1) * 1.1  # eight faces with a slow twist
        k = (turn / (math.pi / 4) + 0.5) % 1 - 0.5
        size = curve((-1.3, 0.0), (-1.285, 0.045), (-1.26, 0.1), (-1.2, 0.135), (-1.13, 0.128), (-1.03, 0.085), (-0.96, 0.068))(p[:, 2])
        d = (r * np.cos(k * math.pi / 4) - size) * 0.72
        d = np.maximum(d, np.maximum(p[:, 2] + 0.96, -1.3 - p[:, 2]))
        return smooth_min(d, np.maximum(np.hypot(p[:, 0], p[:, 1]) - 0.034, np.abs(p[:, 2] + 1.3) - 0.035), 0.01)

    def rain(p):
        rise = 0.47 + 0.16 * np.exp(-(p[:, 0] / 0.07) ** 2)
        d = np.maximum(section(p[:, 0], p[:, 1], 0.2, 0.084, 2.6), np.maximum(0.3 - p[:, 2], p[:, 2] - rise))
        return d
    blade = Part("Blade", (0, 0, 0), (0, 0, 0), point, None, paint, 800, weight=1.0, mesh=mesh)
    return C.fit([blade,
            Part("Cross", (-0.92, -0.12, 0.2), (0.92, 0.12, 0.54), cross, cross_detail, steel, 900, 0.0048, 1.2, ("Grip",)),
            Part("Grip", (-0.15, -0.13, -1.0), (0.15, 0.13, 0.27), grip, grip_detail, lambda s: leather(s, "2c211b", 2, step(0.3, 0.1, np.abs(s.p[:, 2]))), 420, 0.0048, 1.2, ("Cross", "Pommel")),
            Part("Pommel", (-0.16, -0.14, -1.35), (0.16, 0.14, -0.94), pommel, lambda p, d: d + 0.0015 * fbm(p, 16, 3, 2), steel, 420, 0.0045, 1.2, ("Grip",))], 1.1, (-1.3, -1.38), (-0.96, -1.0), (0.22, 0.53), (0.3, 0.62))


WEAPONS = {"Bellbreaker": bellbreaker, "Ribcleaver": ribcleaver, "Longsword": longsword}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    for name in sys.argv[2].split(","):
        print(name, C.build(name, WEAPONS[name](), out), "triangles", flush=True)
