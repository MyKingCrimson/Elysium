"""Dark fantasy weapons of Elysium: seven grounded, heavy, worn things, each from one place or power of the world.

Purpose: weapons that could be dug out of a ruin: real materials, one idea each, no glow and no gems.
Dependencies: sculpt.py, weapon_kit.py. Public API: ITEMS, HOLD (reach, butt, hands and hit line for WeaponData), WORKSHOP.
"""
from __future__ import annotations

import math

import numpy as np

import sculpt as S
import weapon_kit as K
import weapons as W
from weapon_kit import curve, line

WORKSHOP = S
BLACK_IRON, WORN, DARK = "Steel#7C7874~r1.05~h0.5", "Steel#DAD7D0~r0.6~w0~h0", "Steel#3A3634~r1.3~w0"
PITTED, RUST = "Steel#706C68~r1.3~h0.6", "Steel#7A6252~r1.4~h0.6"  # where damp has sat: close to the iron's own tone, never spots
KEY = "Steel#A09B90~r1~h0.4"
BELL, BELL_DARK, BELL_GREEN, BELL_RAW = "Steel#8C8058~r1.1~h0.5", "Steel#3E3A2C~r1.4", "Steel#748C78~r1.5~h0.6~a0.5", "Steel#C2B488~r0.8~w0"
BONE, BONE_DARK, BONE_PALE = "Bone#B4A78E~g", "Bone#6E604C~g~r1.2", "Bone#DDD2BA~g"
SCALE, SCALE_DARK, SCALE_RIM = "Steel#67686E~r1.2~h0.2", "Steel#484950~r1.5~h0.2", "Steel#84858B~r1~h0.1"
TIDE, TIDE_DARK, TIDE_GREEN = "Steel#A4AAAA~r0.8~h0.2", "Steel#6C7A7C~r1.1", "Steel#7E9088~r1.4~h0.5"
ROPE, LINEN, LINEN_OLD, TAR = "Leather#A8906A~s3", "Cloth#C6BBA4", "Cloth#857A66", "Leather#2E2826"

# In studs, for WeaponData and the hit line: line = the two ends (x along the edge, z up the grip) the blow is measured on.
HOLD = {
    "Bellbreaker": dict(reach=5.6, butt=1.6, left=(-1.3, -0.5), edges=2, line=((0, 1.0), (0, 5.6)), radius=0.36),
    "Ribcleaver": dict(reach=5.4, butt=1.4, left=(-1.15, -0.45), edges=1, line=((0.16, 1.0), (-0.3, 5.4)), radius=0.3),
    "Drakespine": dict(reach=5.0, butt=1.5, left=(-1.2, -0.5), edges=1, line=((0.05, 0.8), (-0.55, 5.0)), radius=0.14),
    "GraveScythe": dict(reach=4.5, butt=2.4, left=(-1.6, -0.5), edges=1, line=((0.3, 4.3), (2.6, 3.2)), radius=0.3),
    "Doubletide": dict(reach=4.4, butt=4.4, left=(-0.9, 0.9), edges=2, line=((0.08, 1.2), (-0.1, 4.4)), radius=0.18),
    "Battleaxe": dict(reach=3.45, butt=2.0, left=(-1.5, -0.6), edges=2, line=((0, 2.1), (0, 3.3)), radius=0.6),
    "Gatekey": dict(reach=5.8, butt=3.0, left=(0.6, 2.8), edges=2, line=((0, 4.2), (0, 5.8)), radius=0.2),
}


def _cut(name, z0, length, right, left, thick, families, region, relief=None, centre=None, stations=(0, 0.3, 0.6, 0.85, 1), ts=(0, 0.25, 0.75, 1), body=(0, 1, 1, 0), tip=0.06, fine=(560, 150), weight=1.3, family=None):
    """A forged plate from two outlines. region and relief take (u, x, near left edge, near right edge) in studs."""
    centre = centre or (lambda u: 0 * u)

    def point(u, t):
        return centre(u) - left(u) + (left(u) + right(u)) * t, z0 + length * u

    def full(u, t):
        return thick(u) * np.interp(t, ts, body) * np.clip((1 - u) / tip, 0, 1) ** 0.5

    def measure(u, t):
        wide = left(u) + right(u)
        return u, -left(u) + wide * t, t * wide, (1 - t) * wide

    def shaped(u, t):
        return np.maximum(full(u, t) - (relief(*measure(u, t)) if relief else 0), 0.25 * full(u, t))
    return S.slab(name, family or families[0], point, full, stations, ts, shaped, families, lambda u, t: region(*measure(u, t)), fine=fine, weight=weight)


def _staple(z, x0, x1, y, family=BLACK_IRON, tilt=0.0):
    """A hand-forged cramp across the blade on both faces, its legs driven in."""
    out = []
    for w in (-1, 1):
        out.append(S.bar("Staple", family, [(x0, w * y * 0.6, z - tilt), (x0 + 0.03, w * y, z - tilt), ((x0 + x1) / 2, w * y * 1.06, z), (x1 - 0.03, w * y, z + tilt), (x1, w * y * 0.6, z + tilt)], [(0.02, 0.03), (0.024, 0.045), (0.022, 0.038), (0.024, 0.045), (0.02, 0.03)], side=(0, 1, 0), weight=0.7))
    return out


def _rag(at, drop, lean, wide=0.07, family=LINEN):
    """A torn strip that hangs from a binding."""
    x, y, z = at
    path = [(x, y, z), (x + lean * 0.5, y * 1.25, z - drop * 0.3), (x + lean * 0.4, y * 1.0, z - drop * 0.65), (x + lean, y * 1.4, z - drop)]
    return S.bar("Rag", family, path, [(0.012, wide * 0.6), (0.011, wide), (0.011, wide * 1.15), (0.006, wide * 0.95)], side=(0, 1, 0), smooth=2, weight=0.7)


def _wedges(rows, u0, u1, columns=3, value=1, seed=4, size=0.05):
    """Lines of cuneiform-like strokes: no real words, only the marks of the design system."""
    rng = np.random.default_rng(seed)
    m = S.Mask(600, 2400)
    for i in range(rows):
        v = u0 + (u1 - u0) * (i + 0.5) / rows
        for j in range(columns):
            c = (j + 0.5) / columns
            for k in range(rng.integers(1, 4)):
                m.wedge(c + (k - 1) * 0.07, v + 0.3 * (u1 - u0) / rows, 0.62 * (u1 - u0) / rows, size, 0 if rng.random() < 0.7 else 18, value, 1.0)
    return m


def bellbreaker():
    """A bell that cracked on its last peal, beaten flat into a sword. Its lip is the guard, its clapper the pommel."""
    swell = curve((0, 0.24), (0.1, 0.27), (0.35, 0.31), (0.6, 0.38), (0.8, 0.5), (1, 0.56))  # the wall of a bell, narrow at the crown, flaring to the sound bow
    right = lambda u: swell(u) - np.interp(u, (0.52, 0.545, 0.56, 0.9, 0.915, 0.93, 1), (0, 0.05, 0, 0, 0.07, 0.02, 0.05))
    left = lambda u: np.interp(u, (0, 0.8, 0.835, 0.87, 0.9, 0.93, 1), (0, 0, 0.12, 0.1, 0.42, 0.5, 0.92)) * -1 + swell(u)
    marks = _wedges(3, 0.1, 0.24, 4, 1, 7, 0.07)
    crack = line((0, 0), (0.42, 0.02), (0.5, 0.1), (0.545, 0.04), (0.62, 0.17), (0.66, 0.09), (0.74, 0.2), (0.79, 0.13), (0.86, 0.22), (0.9, 0.16), (1, 0.24))  # jagged, from the broken end down

    def region(u, x, near_l, near_r):
        near = np.minimum(near_l, near_r)
        damp = S.noise(x * 2.2, u * 5.2, 2.4, 3) + 0.25 * S.noise(x, u * 5.2, 9, 5)
        out = np.where(damp > 0.6, 2, 0)
        out = np.where(near < 0.05 + 0.02 * S.noise(u * 5, 0 * u, 9, 2), 3, out)
        t = np.clip(near_l / np.maximum(near_l + near_r, 1e-3), 0, 1)
        out = np.where(marks.at(t, u) > 0, 1, out)
        out = np.where((np.abs(u - 0.085) < 0.003) | (np.abs(u - 0.255) < 0.003) | (np.abs(u - 0.27) < 0.0022), 1, out)
        return np.where((np.abs(x - crack(u)) < 0.02 * np.clip((u - 0.44) / 0.3, 0, 1)) & (u > 0.44), 4, out)

    def relief(u, x, near_l, near_r):
        t = np.clip(near_l / np.maximum(near_l + near_r, 1e-3), 0, 1)
        gap = np.exp(-((x - crack(u)) / 0.022) ** 2) * np.clip((u - 0.44) / 0.2, 0, 1)
        return 0.014 * marks.soft(t, u) + 0.045 * gap + 0.012 * (S.noise(x, u * 5.2, 5, 8) - 0.5) - 0.012 * np.exp(-((u - 0.262) / 0.006) ** 2)
    blade = _cut("Blade", 0.42, 5.18, right, left, lambda u: 0.095 - 0.02 * u, [BELL, BELL_DARK, BELL_GREEN, BELL_RAW, DARK], region, relief, stations=(0, 0.1, 0.35, 0.52, 0.545, 0.56, 0.7, 0.8, 0.835, 0.87, 0.9, 0.93, 1), ts=(0, 0.2, 0.8, 1), tip=0.012)
    lip = S.bar("Lip", BELL, [(-0.62, 0, 0.1), (-0.56, 0, 0.24), (-0.34, 0, 0.36), (0, 0, 0.4), (0.34, 0, 0.36), (0.56, 0, 0.24), (0.62, 0, 0.1)], [(0.1, 0.03), (0.14, 0.06), (0.15, 0.085), (0.155, 0.1), (0.15, 0.085), (0.14, 0.06), (0.1, 0.03)], segs=6, smooth=2)
    lines = [S.detail(S.forge.place(S.lathe("Line", BELL_DARK, [(0.118, -0.01), (0.126, 0), (0.118, 0.01)], 20), at=(0, 0, 0.27))), ]
    return [blade, lip, lines, _staple(3.1, -0.12, 0.24, 0.092, tilt=0.05), _staple(3.85, -0.04, 0.32, 0.09, tilt=-0.05), _staple(4.55, -0.02, 0.36, 0.088, tilt=0.03),
            K.grip("Grip", -1.24, 0.34, curve((-1.24, 0.088), (-0.8, 0.1), (0.34, 0.094)), "strap", [TAR, "Leather#4A4038"], pitch=0.16, depth=0.016, stations=4, rings=(-0.42, -0.38), ring_family="Brass#7A6A50"),
            S.turned("Clapper", BLACK_IRON, [(0, -1.62), (0.07, -1.6), (0.15, -1.52), (0.165, -1.44), (0.1, -1.34), (0.066, -1.24), (0, -1.23)], 9)]


def ribcleaver():
    """A leviathan's rib, ground flat, an iron edge cramped along its belly. The spine still shows where the flesh of the sea once held."""
    knots = [0.12, 0.26, 0.4, 0.54, 0.67, 0.79, 0.9]
    bump = lambda u: sum(0.06 * (1 - 0.5 * k) * np.exp(-((u - k) / 0.018) ** 2) for k in knots)
    left = lambda u: np.interp(u, (0, 0.06, 0.3, 0.7, 0.93, 1), (0.16, 0.27, 0.31, 0.27, 0.16, 0.0)) + bump(u)
    right = line((0, 0.15), (0.06, 0.3), (0.3, 0.42), (0.6, 0.46), (0.82, 0.4), (0.94, 0.2), (1, 0.0))
    centre = lambda u: 0.02 - 0.42 * u ** 2
    seam = lambda u: 0.15 + 0.012 * np.sin(u * 40)

    def region(u, x, near_l, near_r):
        iron = near_r < seam(u)
        out = np.where(S.noise(x * 3, u * 1.4, 6, 2) > 0.66, 1, 0)
        out = np.where(near_l < 0.07, 2, out)
        out = np.where(iron, 3, out)
        out = np.where(near_r < 0.035, 4, out)
        return np.where(np.abs(near_r - seam(u)) < 0.01, 5, out)

    def relief(u, x, near_l, near_r):
        pores = np.clip(S.noise(x * 2.6, u * 1.1, 11, 6) - 0.62, 0, 1) * 0.07
        ridge = 0.03 * np.clip(np.abs(near_l - 0.2) / 0.16, 0, 1)
        return np.where(near_r < seam(u), 0.016 + 0.01 * (S.noise(x, u * 5, 7, 3) - 0.5), pores + ridge) + 0.02 * np.exp(-((near_r - seam(u)) / 0.012) ** 2)
    st = sorted({0, 0.06, 0.18, 0.33, 0.47, 0.6, 0.73, 0.85, 0.94, 1, *(k for k in knots), *(k - 0.022 for k in knots), *(k + 0.022 for k in knots)})
    blade = _cut("Blade", 0.34, 5.06, right, left, lambda u: 0.11 - 0.04 * u, [BONE, BONE_DARK, BONE_PALE, BLACK_IRON, WORN, DARK], region, relief, centre, st, (0, 0.24, 0.72, 1), (0.25, 1, 0.55, 0))
    cramps = []
    for u in (0.16, 0.32, 0.48, 0.64, 0.79):
        x = float(centre(u) + right(u) - 0.15)
        cramps.append(_staple(0.34 + 5.06 * u, x - 0.15, x + 0.07, 0.1 - 0.03 * u, tilt=0.02))
    knuckle = S.turned("Root", BONE_DARK, [(0.1, 0.1), (0.19, 0.18), (0.2, 0.3), (0.15, 0.4), (0, 0.42)], 9, 0.72, fine_family=BONE)
    return [blade, cramps, knuckle, K.grip("Grip", -1.14, 0.16, curve((-1.14, 0.092), (-0.6, 0.1), (0.16, 0.1)), "cord", [ROPE, "Leather#6E5A40~s3"], pitch=0.07, depth=0.02, stations=4),
            S.turned("Butt", BONE, [(0, -1.42), (0.09, -1.4), (0.155, -1.3), (0.15, -1.2), (0.1, -1.12), (0, -1.11)], 8, 0.85, fine_family=BONE), _rag((0.0, -0.1, -1.08), 0.5, 0.12, 0.05, LINEN_OLD)]


def drakespine():
    """A drake's tail drawn out in dark steel: swept spines down the back, scales for a guard, an edge like a wet line."""
    fins = [0.04, 0.1, 0.165, 0.235, 0.31, 0.39, 0.475]
    teeth = lambda u: sum(np.where((u >= k) & (u < k + 0.05), (0.2 - 0.3 * k) * (1 - (u - k) / 0.05) ** 1.5, 0) for k in fins[::1])
    swept = lambda u: teeth(u)
    left = lambda u: np.interp(u, (0, 0.7, 0.95, 1), (0.1, 0.08, 0.05, 0.0)) + swept(u)
    right = lambda u: np.interp(u, (0, 0.7, 0.93, 1), (0.1, 0.11, 0.08, -0.0))
    centre = lambda u: 0.02 - 0.58 * u ** 2

    def region(u, x, near_l, near_r):
        row = near_r / 0.055
        cell = (u * 48 + 0.5 * (np.floor(row) % 2) - 0.45 * (2 * (row % 1) - 1) ** 2) % 1
        scaled = (near_r > 0.085) & (u < 0.8)
        out = np.where(scaled & (cell < 0.14), 1, 0)
        out = np.where(scaled & (cell > 0.9), 2, out)
        wave = 0.05 + 0.012 * np.sin(u * 70) + 0.014 * (S.noise(u * 5, 0 * u, 12, 3) - 0.5)
        out = np.where(near_r < wave, 3, out)
        return np.where(near_r < 0.012, 4, out)

    def relief(u, x, near_l, near_r):
        row = near_r / 0.055
        cell = (u * 48 + 0.5 * (np.floor(row) % 2) - 0.45 * (2 * (row % 1) - 1) ** 2) % 1
        return np.where((near_r > 0.085) & (u < 0.8), 0.014 * (1 - cell), 0.006)
    st = sorted({0, 0.55, 0.62, 0.7, 0.8, 0.88, 0.95, 1, *fins, *(k - 0.003 for k in fins), *(k + 0.025 for k in fins)})
    blade = _cut("Blade", 0.36, 4.64, right, left, lambda u: 0.055 - 0.018 * u, [SCALE, SCALE_DARK, SCALE_RIM, "Steel#C6C8CC~r0.6~h0.05", WORN], region, relief, centre, st, (0, 0.45, 1), (0.1, 1, 0), fine=(1100, 90))
    guard = []
    for i, a in enumerate(np.linspace(0, 2 * math.pi, 7, endpoint=False)):  # seven scales, lapped
        c, s = math.cos(a), math.sin(a)
        guard.append(S.bar(f"Scale{i}", SCALE, [(0.05 * c, 0.05 * s, 0.24), (0.17 * c, 0.15 * s, 0.25), (0.3 * c, 0.25 * s, 0.33), (0.37 * c, 0.3 * s, 0.44)], [(0.035, 0.05), (0.03, 0.1), (0.022, 0.08), (0.006, 0.01)], side=(0, 0, 1), weight=0.8, fine_family=SCALE if i % 2 else SCALE_DARK))
    return [blade, guard, S.turned("Collar", BLACK_IRON, [(0.1, 0.16), (0.13, 0.2), (0.11, 0.42), (0, 0.44)], 8, 0.7),
            K.grip("Grip", -1.3, 0.2, curve((-1.3, 0.086), (-0.6, 0.078), (0.2, 0.09)), "ito", ["Cloth#3A2C2A~s2", K.STRAP, "Obsidian#8A8690~r1.4"], pitch=0.16, depth=0.024, squash=0.7, stations=4),
            S.bar("Tailtip", SCALE, [(0, 0, -1.26), (0, 0, -1.36), (-0.03, 0, -1.46), (-0.1, 0, -1.56)], [(0.07, 0.09), (0.075, 0.1), (0.05, 0.065), (0.008, 0.01)], segs=6, fine_family=SCALE_DARK)]


def grave_scythe():
    """The scythe of those who keep the wall of names: a bent yew haft, a pitted crescent with a line for every name, strips of shroud linen."""
    bow = lambda z: 0.16 * np.sin((z + 2.4) / 6.9 * math.pi * 1.5) - 0.02
    haft = K.haft("Haft", -2.2, 4.5, curve((-2.2, 0.082), (0, 0.09), (4.5, 0.082)), fine_family="Timber#5E4C40~g~s1.5", segs=7, stations=np.linspace(-2.2, 4.5, 10), wraps=((-1.6, -0.9), (-0.25, 0.45)), wrap_families=(LINEN_OLD, "Cloth#4A4236"), centre=bow)
    x0, z0 = float(bow(4.3)), 4.3

    def spine(s):
        return x0 - 0.16 + 2.95 * s, z0 + 0.3 + 0.52 * np.sin(s * math.pi * 0.62) - 1.95 * s ** 2.3

    def edge(s):
        wide = np.interp(s, (0, 0.08, 0.3, 0.7, 1), (0.34, 0.56, 0.6, 0.36, 0.0))
        x, z = spine(s)
        nicks = 0.03 * np.exp(-((s - 0.44) / 0.008) ** 2) + 0.022 * np.exp(-((s - 0.62) / 0.006) ** 2)
        return x - (0.25 + 0.5 * s) * wide, z - (1 - 0.25 * s) * (wide - nicks)

    def point(s, t):
        (a, b), (c, d) = spine(s), edge(s)
        return a + (c - a) * t, b + (d - b) * t
    body = lambda s, t: 0.05 * (1 - 0.5 * s) * np.interp(t, (0, 0.14, 0.2, 1), (0.9, 1, 0.62, 0)) * np.clip((1 - s) / 0.05, 0, 1) ** 0.5
    names = S.Mask(600, 2400)
    for i in range(34):
        v = 0.12 + i * 0.0165
        names.wedge(0.27, v, 0.3, 0.012, 90, 1)
        if i % 5 == 4:
            names.wedge(0.3, v + 0.006, 0.18, 0.012, 90, 1)

    def region(s, t):
        out = np.where(S.noise(s * 3, t * 0.7, 15, 4) > 0.62, 4, 0)
        out = np.where(names.at(t, s) > 0, 1, out)
        out = np.where(t > 0.9 - 0.03 * S.noise(s * 3, 0 * s, 9, 2), 2, out)
        return np.where(t < 0.13, 3, out)
    blade = S.slab("Blade", BLACK_IRON, point, body, (0, 0.08, 0.2, 0.34, 0.48, 0.62, 0.76, 0.88, 1), (0, 0.17, 1), lambda s, t: np.maximum(body(s, t) - 0.008 * names.soft(t, s) - 0.008 * np.clip(S.noise(s * 3, t * 0.7, 11, 9) - 0.6, 0, 1), 0), [BLACK_IRON, DARK, WORN, "Steel#55504E~r1.2", PITTED], region, fine=(620, 120), weight=1.3)
    socket = [S.bar("Socket", BLACK_IRON, [(x0 - 0.02, 0, 3.72), (x0, 0, 3.9), (x0, 0, 4.4), (x0 - 0.06, 0, 4.66)], [(0.095, 0.095), (0.12, 0.12), (0.115, 0.14), (0.05, 0.06)], segs=6),
              S.bar("Brace", BLACK_IRON, [(x0 + 0.04, 0, 3.66), (x0 + 0.42, 0, 3.86), (x0 + 0.66, 0, 4.34)], [(0.04, 0.035), (0.034, 0.032), (0.034, 0.04)], segs=5, smooth=2)]
    rags = [_rag((x0 - 0.09, -0.06, 3.84), 1.05, -0.2), _rag((x0 - 0.04, 0.08, 3.8), 0.7, -0.34, 0.06, LINEN_OLD), _rag((x0 + 0.06, 0.09, 3.84), 0.46, 0.1, 0.05)]
    bind = S.tube("Bind", "Cloth", lambda a, z: 0.112 + 0 * z, (3.56, 3.84), 7, 1, lambda a, z: 0.102 + 0.012 * np.abs(np.sin(math.pi * (z / 0.07 + a / 6.283))), [LINEN], centre=bow)
    return [haft, blade, socket, rags, bind, S.turned("Spike", BLACK_IRON, [(0, -2.4), (0.05, -2.3), (0.1, -2.16), (0.105, -2.04), (0, -2.03)], 7, at=(float(bow(-2.2)), 0, 0))]


def doubletide():
    """Two blades, one wave: what comes in goes out. Sea-grey steel curling each its own way from a driftwood grip bound in net cord."""
    right = curve((0, 0.09), (0.12, 0.15), (0.45, 0.19), (0.75, 0.15), (0.93, 0.07), (1, 0.0))
    left = lambda u: np.interp(u, (0, 0.15, 0.19, 0.28, 0.6, 0.93, 1), (0.1, 0.11, 0.24, 0.1, 0.09, 0.05, 0.0))
    centre = lambda u: 0.3 * np.sin(u * math.pi * 0.95) * (1 - 0.35 * u) - 0.22 * u ** 2

    def region(u, x, near_l, near_r):
        curl = np.sin(near_r * 42 + 3.2 * np.sin(u * 9) + u * 20)
        out = np.where((curl > 0.72) & (near_r > 0.07) & (u < 0.9), 1, 0)
        out = np.where((S.noise(x * 2, u * 3.3, 4, 7) > 0.7 + 0.35 * u) & (near_r > 0.05), 2, out)
        return np.where(near_r < 0.022, 3, out)
    relief = lambda u, x, near_l, near_r: 0.007 * np.clip(np.sin(near_r * 42 + 3.2 * np.sin(u * 9) + u * 20), 0, 1) * (near_r > 0.07)
    parts = []
    for end in (0, 1):
        half = [_cut(f"Blade{end}", 0.98, 3.42, right, left, lambda u: 0.055 - 0.02 * u, [TIDE, TIDE_DARK, TIDE_GREEN, WORN], region, relief, centre, (0, 0.06, 0.15, 0.19, 0.28, 0.38, 0.48, 0.58, 0.7, 0.82, 0.93, 1), (0, 0.4, 1), (0.25, 1, 0)),
                S.turned("Ferrule", "Steel#5E6A62~r1.3", [(0.095, 0.86), (0.13, 0.9), (0.14, 1.04), (0.1, 1.2), (0, 1.22)], 8, 0.8),
                S.turned("Knot", "Leather", [(0.1, 0.72), (0.135, 0.76), (0.135, 0.84), (0.1, 0.88)], 8, fine_family=ROPE, fine_profile=[(0.1, 0.72)] + [(0.118 + 0.018 * abs(math.sin(k * 0.52)), 0.72 + 0.16 * k / 24) for k in range(25)] + [(0.1, 0.88)])]
        if end:
            for o in S._flat(half):
                S.forge.place(o, rot=(0, 180, 0))
        parts.append(half)
    return parts + [K.grip("Grip", -0.9, 0.9, curve((-0.9, 0.092), (-0.45, 0.08), (0, 0.098), (0.45, 0.08), (0.9, 0.092)), "ito", ["Leather#5A6A6A~s3", K.STRAP, "Timber#A89C88~g"], pitch=0.24, depth=0.016, squash=0.9, stations=5), _rag((0.02, -0.11, -0.72), 0.34, 0.1, 0.035, "Leather#7A7A68~s3")]


def battleaxe():
    """The berserker's axe: one long bearded bit for the blow, a hooked back bit for the return, a black iron head pinned on a hide-bound haft."""
    def bit(w, reach, low, high, bulge, name):
        root_lo, root_hi = 2.42, 2.98
        lower = lambda t: (w * (0.06 + reach * t), root_lo + (low - root_lo) * t ** 1.9 + 0.1 * np.sin(math.pi * t))
        upper = lambda t: (w * (0.06 + reach * t), root_hi + (high - root_hi) * t ** 1.8 - 0.12 * np.sin(math.pi * t))
        root = lambda s: (w * 0.06 + 0 * s, root_lo + (root_hi - root_lo) * s)
        edge = lambda s: (w * (0.06 + reach + bulge * np.sin(math.pi * s ** 0.8)), low + (high - low) * s)
        point = S.coons(lower, upper, root, edge)
        body = lambda s, t: 0.1 * np.interp(t, (0, 0.5, 0.84, 1), (1, 0.55, 0.36, 0))

        def region(s, t):
            out = np.where(S.noise(s * 2, t * 1.2, 16, 5) > 0.6, 3, 0)
            out = np.where((np.abs(t - 0.3) < 0.018) | (np.abs(t - 0.36) < 0.009), 1, out)
            return np.where(t > 0.86 - 0.05 * S.noise(s * 3, 0 * s, 8, 3), 2, out)
        hammered = lambda s, t: np.maximum(body(s, t) - np.where(t < 0.84, 0.016 * S.noise(s * 2, t * 1.2, 5, 2), 0) - 0.008 * (np.abs(t - 0.3) < 0.018), 0)
        return S.slab(name, BLACK_IRON, point, body, (0, 0.12, 0.3, 0.5, 0.7, 0.88, 1), (0, 0.3, 0.6, 0.84, 1), hammered, [BLACK_IRON, DARK, WORN, PITTED], region, fine=(300, 200), weight=1.3)
    haft = K.haft("Haft", -2.0, 3.2, curve((-2.0, 0.108), (-1.6, 0.088), (3.2, 0.086)), fine_family="Timber#6E5644~g~s1.5", squash=0.85, stations=(-2.0, -1.6, 0.4, 3.2), wraps=((-1.6, -0.5), (-0.2, 0.6)), wrap_families=("Leather#5A4438", "Leather#30241E"))
    eye = S.bar("Eye", BLACK_IRON, [(0, 0, 2.3), (0, 0, 2.42), (0, 0, 3.0), (0, 0, 3.12)], [(0.1, 0.12), (0.135, 0.17), (0.135, 0.17), (0.1, 0.12)], square=6)
    pins = [S.stud((0, y * 0.137, z), 0.035, WORN, 0 if y < 0 else 180) for y in (-1, 1) for z in (2.52, 2.88)]
    hide = S.tube("Hide", "Cloth", lambda a, z: np.interp(z, (1.66, 2.0, 2.3), (0.17, 0.15, 0.115)), (1.66, 2.0, 2.3), 8, 0.9, lambda a, z: np.interp(z, (1.66, 2.0, 2.3), (0.17, 0.15, 0.115)) - 0.03 * np.abs(np.sin(a * 9 + 3 * np.sin(z * 14))), ["Cloth#7A6650", "Cloth#3E3228"], lambda a, z: (np.abs(np.sin(a * 9 + 3 * np.sin(z * 14))) > 0.8).astype(int), fine=(80, 160))
    return [haft, eye, pins, hide, bit(1, 0.86, 1.36, 3.42, 0.14, "Bit"), bit(-1, 0.52, 1.98, 3.0, 0.1, "Back"), S.turned("Butt", BLACK_IRON, [(0, -2.1), (0.1, -2.08), (0.125, -1.98), (0.115, -1.86), (0, -1.85)], 7, 0.85)]


def gatekey():
    """A spear cut like a key. The wardens of the Wall carry them, and nobody says which gate they fit."""
    base = curve((0, 0.07), (0.1, 0.075), (0.42, 0.085), (0.5, 0.13), (0.62, 0.21), (0.74, 0.17), (0.9, 0.07), (1, 0.0))
    right = left = base
    wards = []
    for z0, z1, out, hook in ((4.16, 4.3, 0.42, 0.13), (4.4, 4.5, 0.3, 0), (4.6, 4.74, 0.42, -0.13)):  # the bit of the key: two hooked wards and a plain one
        path = [(0.03, 0, (z0 + z1) / 2), (out - 0.04, 0, (z0 + z1) / 2), (out, 0, (z0 + z1) / 2)]
        wards.append(S.bar("Ward", KEY, path, [(0.05, (z1 - z0) / 2), (0.046, (z1 - z0) / 2), (0.03, (z1 - z0) / 2 - 0.02)], square=8))
        if hook:
            wards.append(S.bar("Hook", KEY, [(out - 0.06, 0, (z0 + z1) / 2), (out - 0.055, 0, (z0 + z1) / 2 + 0.6 * hook), (out - 0.05, 0, (z0 + z1) / 2 + hook)], [(0.045, 0.05), (0.042, 0.046), (0.028, 0.034)], square=8))

    def region(u, x, near_l, near_r):
        out = np.where(S.noise(x * 2, u * 1.8, 15, 3) > 0.62, 3, 0)
        out = np.where((np.abs(x) < 0.018) & (u > 0.06) & (u < 0.8), 1, out)
        return np.where((u > 0.42) & (np.minimum(near_l, near_r) < 0.028), 2, out)
    relief = lambda u, x, near_l, near_r: 0.014 * ((np.abs(x) < 0.018) & (u > 0.06) & (u < 0.8)) + 0.006 * S.noise(x, u * 2, 6, 4)
    st = (0, 0.2, 0.42, 0.5, 0.56, 0.62, 0.68, 0.74, 0.82, 0.9, 1)
    head = _cut("Head", 4.0, 1.8, right, left, lambda u: 0.07 - 0.02 * u, [KEY, DARK, WORN, PITTED], region, relief, None, st, (0, 0.3, 0.7, 1), (0.4, 1, 1, 0.4), fine=(700, 160))
    ring = S.loop("Bow", BLACK_IRON, lambda u: (0.19 * np.cos(2 * np.pi * u), 0 * u, -2.79 + 0.19 * np.sin(2 * np.pi * u)), (0.045, 0.04), 12, 5)
    return [K.haft("Shaft", -2.6, 3.9, curve((-2.6, 0.084), (0, 0.082), (3.9, 0.07)), fine_family="Timber#7A6654~g~s1.5", wraps=((-0.4, 0.5), (0.9, 2.6)), wrap_families=("Leather#4E4440", "Leather#2A2422")), head, wards,
            S.turned("Socket", BLACK_IRON, [(0.08, 3.6), (0.11, 3.64), (0.1, 3.8), (0.12, 3.9), (0.12, 4.02), (0.07, 4.14), (0, 4.15)], 8), ring,
            S.turned("Foot", BLACK_IRON, [(0, -2.64), (0.1, -2.62), (0.11, -2.54), (0.1, -2.4), (0.088, -2.38)], 7)]


ITEMS = {"Bellbreaker": bellbreaker, "Ribcleaver": ribcleaver, "Drakespine": drakespine, "GraveScythe": grave_scythe, "Doubletide": doubletide, "Battleaxe": battleaxe, "Gatekey": gatekey}
