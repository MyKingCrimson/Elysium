"""The five swords redrawn after real ones: rapier, cavalry sabre, katana, longsword, two-hander.

Purpose: truer outlines and hilts at the reach and grip WeaponData already uses; they replace the pieces of the same name in weapons.py once approved.
Dependencies: sculpt.py, weapon_kit.py, metalwork.py. Public API: ITEMS, WORKSHOP.
After: a swept-hilt rapier of about 1600, the British light cavalry sabre of 1796, a shinogi-zukuri katana, Oakeshott's type XVIIIb, a landsknecht's two-hander.
"""
from __future__ import annotations

import math

import numpy as np

import metalwork as M
import sculpt as S
import weapon_kit as K
from weapon_kit import curve, line

WORKSHOP = S
BRIGHT = "Steel#C4C2BE~r0.7~h0.1"  # filed and polished hilt iron
BLUED = "Steel#5C6068~r0.8~h0.1"


def _ring(name, points, size=(0.032, 0.032), side=(0, 0, 1), family=BRIGHT, smooth=3):
    return S.bar(name, family, points, [size] * len(points), side=side, segs=5, smooth=smooth, weight=0.8)


def rapier():
    """Swept hilt: side rings in two tiers, arms round a blunt ricasso, a knuckle bow, a long straight quillon, a fluted pommel."""
    parts = [K.blade("Blade", 0.14, 3.86, line((0, 0.062), (0.13, 0.062), (0.15, 0.056), (0.9, 0.03), (0.975, 0.016), (1, 0)), thick=0.044, edge=0.011, fuller=(0.02, 0.26, 0.02, 0), stations=(0, 0.13, 0.15, 0.9, 0.975, 1), taper=0.35)]
    quillon = S.bar("Quillon", BRIGHT, [(-0.66, 0, 0.2), (-0.58, 0, 0.19), (-0.2, 0, 0.15), (0, 0, 0.15), (0.2, 0, 0.15), (0.34, 0, 0.1)], [(0.06, 0.06), (0.034, 0.034), (0.03, 0.03), (0.058, 0.06), (0.032, 0.032), (0.03, 0.03)], segs=6, smooth=2)
    bow = S.bar("Knuckle", BRIGHT, [(0.34, 0, 0.1), (0.38, 0, -0.06), (0.35, 0, -0.24), (0.2, 0, -0.39), (0.05, 0, -0.43)], [(0.03, 0.03), (0.032, 0.03), (0.04, 0.032), (0.03, 0.028), (0.026, 0.026)], segs=5, smooth=2)
    parts += [quillon, bow]
    for w in (-1, 1):  # the arms: from the quillons forward, back to the blade
        parts.append(_ring(f"Arm{w}", [(w * 0.2, 0, 0.15), (w * 0.23, 0, 0.32), (w * 0.17, 0, 0.46), (w * 0.06, 0, 0.5)], (0.028, 0.028), (0, 1, 0), smooth=2))
        parts.append(_ring(f"Low{w}", [(-0.2, w * 0.02, 0.16), (-0.16, w * 0.24, 0.17), (0, w * 0.34, 0.18), (0.16, w * 0.24, 0.17), (0.2, w * 0.02, 0.16)], smooth=2))
        parts.append(_ring(f"High{w}", [(-0.19, w * 0.02, 0.42), (-0.13, w * 0.17, 0.4), (0, w * 0.24, 0.38), (0.13, w * 0.17, 0.4), (0.19, w * 0.02, 0.42)], (0.026, 0.026), smooth=2))
        parts.append(_ring(f"Loop{w}", [(0.2, w * 0.02, 0.16), (0.3, w * 0.17, 0.05), (0.37, w * 0.08, -0.1)], (0.024, 0.024), smooth=2))
        parts += [S.solid(S.forge.place(S.lathe("Knot", BRIGHT, [(0, -0.05), (0.042, -0.025), (0.042, 0.025), (0, 0.05)], 6), at=(0, w * y, z), rot=(0, 90, 0))) for y, z in ((0.34, 0.18), (0.24, 0.38))]
    return parts + [K.grip("Grip", -0.4, 0.12, curve((-0.4, 0.056), (-0.1, 0.078), (0.12, 0.06)), "wire", [K.WIRE, "Steel#8A8680"], pitch=0.026, depth=0.01, rings=(-0.385, 0.1), ring_family="Steel#9A958E"),
                    S.turned("Pommel", BRIGHT, [(0, -0.63), (0.03, -0.62), (0.036, -0.59), (0.1, -0.53), (0.112, -0.47), (0.07, -0.41), (0.05, -0.395), (0, -0.39)], 8)]


def longsword():
    """Type XVIIIb: a hollow-ground needle of a blade, a leather rain guard, a slender swelling cross, a waisted bastard grip, a faceted scent stopper."""
    chappe = S.skin("Chappe", "Leather", lambda u, v: (0.2 * np.cos(2 * np.pi * u), -0.075 * np.sin(2 * np.pi * u), 0.34 + v * (0.2 + 0.1 * np.abs(np.sin(2 * np.pi * u)) ** 3)), np.linspace(0, 1, 9), (0, 1), 0.0, None, ["Leather#5A4034", K.STRAP], lambda u, v: (v > 0.9).astype(int), weight=0.6)
    guard = S.bar("Guard", BRIGHT, [(-0.74, 0, 0.4), (-0.62, 0, 0.36), (-0.3, 0, 0.33), (-0.1, 0, 0.325), (0, 0, 0.33), (0.1, 0, 0.325), (0.3, 0, 0.33), (0.62, 0, 0.36), (0.74, 0, 0.4)],
                  [(0.062, 0.062), (0.038, 0.038), (0.034, 0.034), (0.05, 0.045), (0.072, 0.06), (0.05, 0.045), (0.034, 0.034), (0.038, 0.038), (0.062, 0.062)], segs=6)
    lower = K.grip("GripLow", -0.9, -0.3, curve((-0.9, 0.056), (-0.6, 0.066), (-0.3, 0.092)), "strap", ["Leather#6A4A3A", "Leather#3E2C24"], pitch=0.3, depth=0.004, stations=3, squash=0.72)
    upper = K.grip("GripHigh", -0.3, 0.3, curve((-0.3, 0.096), (0.0, 0.09), (0.3, 0.07)), "cord", ["Leather#6A4A3A", "Leather#3E2C24"], pitch=0.045, depth=0.008, stations=3, squash=0.72, rings=(-0.285, -0.02, 0.28), ring_family="Leather#4A342A")
    pommel = S.turned("Pommel", BRIGHT, [(0, -1.16), (0.03, -1.155), (0.04, -1.12), (0.085, -1.1), (0.118, -1.02), (0.066, -0.88), (0, -0.87)], 8, 0.82)
    return [K.blade("Blade", 0.34, 3.96, curve((0, 0.165), (0.3, 0.132), (0.6, 0.1), (0.85, 0.055), (0.96, 0.022), (1, 0)), thick=0.062, edge=0.02, ridge=0.01, stations=(0, 0.3, 0.6, 0.85, 0.96, 1), taper=0.45), chappe, guard, M.guard_centre(0.33, 0.1), lower, upper, pommel]


def katana():
    """Shinogi-zukuri: the ridge line, a crisp point, a clouded hamon, silk over white ray skin, a lobed iron tsuba pierced for knife and pin."""
    bend = lambda u: -0.36 * u ** 1.9
    wide = 0.082

    def point(u, t):
        tip = np.clip((u - 0.945) / 0.055, 0, 1)
        half = wide * (1 - 0.24 * u)
        right = half * (1 - 2 * tip ** 2.0)  # the edge sweeps up to the back: the kissaki
        return bend(u) - half + (half + right) * t, 0.32 + 3.3 * u

    body = lambda u, t: 0.042 * (1 - 0.3 * u) * np.interp(t, (0, 0.06, 0.34, 1), (0.25, 0.72, 1, 0)) * np.clip((1 - u) / 0.02, 0, 1) ** 0.5

    def region(u, t):
        near = (1 - t) * wide * 2 * (1 - 0.24 * u)
        wave = 0.045 + 0.013 * np.sin(u * 62) + 0.008 * np.sin(u * 143 + 1) + 0.012 * (S.noise(u * 3.3, 0 * u, 16) - 0.5)
        out = np.where(near < wave, 2, 0)
        out = np.where(near < 0.008, 1, out)
        out = np.where(np.abs(t - 0.34) < 0.02, 1, out)
        out = np.where((np.abs(t - 0.19) < 0.055) & (u < 0.72), 3, out)  # the groove
        return np.where((np.abs(u - 0.945) < 0.0016) & (t > 0.3), 1, out)
    blade = S.slab("Blade", "Metal", point, body, (0, 0.2, 0.4, 0.6, 0.78, 0.945, 0.97, 0.99, 1), (0, 0.34, 1), lambda u, t: body(u, t) - 0.008 * ((np.abs(t - 0.19) < 0.055) & (u < 0.72)), ["Metal#8E9094~r0.6~h0.06", K.EDGE, "Metal#DADADA~r0.95~w0~h0", "Metal#6E7074~r0.8"], region, fine=(520, 96), weight=1.4)
    lobes = lambda a: 1 + 0.07 * np.abs(np.cos(2 * a)) ** 0.5 - 0.05
    hole = lambda a, r: ((np.abs(np.abs(np.cos(a)) - 1) < 0.1) & (r > 0.13) & (r < 0.185))
    front = lambda r, a: 0.024 + 0.012 * np.clip((r - 0.225) / 0.01, 0, 1)
    tsuba = S.warp(S.turned("Tsuba", BLUED, [(0, -0.026), (0.245, -0.026), (0.262, 0), (0.245, 0.026), (0, 0.026)], 20, 0.9, at=(0, 0, 0.29), fine_profile=[(0, -0.018), (0.215, -0.018), (0.23, -0.032), (0.26, -0.024), (0.26, 0.024), (0.23, 0.032), (0.215, 0.018), (0, 0.018)]),
                   lambda co: np.stack([co[:, 0] * lobes(np.arctan2(co[:, 1], co[:, 0])), co[:, 1] * lobes(np.arctan2(co[:, 1], co[:, 0])), co[:, 2]], -1))
    pierced = [S.detail(S.forge.place(S.lathe("Pierced", "Coal#4A4644~r1.4", [(0, 0.022), (0.03, 0.021), (0.034, 0), (0.03, -0.021), (0, -0.022)], 16, squash=1.9), at=(w * 0.155, 0, 0.29))) for w in (-1, 1)]
    bend_low = lambda z: -0.012 - 0.05 * np.clip(-z, 0, 1) ** 2
    return [blade, tsuba, pierced,
            S.turned("Habaki", "Brass", [(0.1, 0.31), (0.1, 0.49), (0, 0.495)], 6, 0.5, fine_profile=[(0.1, 0.31), (0.103, 0.44), (0.096, 0.45), (0.1, 0.49), (0, 0.495)]),
            S.turned("Seppa", "Brass", [(0.115, 0.25), (0.115, 0.265), (0, 0.27)], 8, 0.66),
            K.grip("Grip", -0.74, 0.25, curve((-0.74, 0.088), (-0.25, 0.078), (0.25, 0.09)), "ito", ["Cloth#26282E~s2", K.STRAP, "Bone#DCD4C0~s3"], pitch=0.15, depth=0.024, squash=0.66, stations=4, centre=bend_low),
            S.turned("Fuchi", BLUED, [(0.096, 0.17), (0.1, 0.18), (0.1, 0.25), (0, 0.25)], 8, 0.68),
            S.turned("Kashira", BLUED, [(0, -0.8), (0.06, -0.795), (0.096, -0.74), (0.096, -0.68), (0.088, -0.67)], 8, 0.68, at=(-0.035, 0, 0))]


def sabre():
    """The light cavalry sabre of 1796: one broad fuller, a blade that widens to a hatchet point, an iron stirrup hilt with langets, a ribbed grip."""
    centre = lambda u: -0.56 * u ** 1.9
    bow = S.bar("Knuckle", BRIGHT, [(0.0, 0, 0.27), (0.24, 0, 0.275), (0.37, 0, 0.2), (0.4, 0, 0.0), (0.33, 0, -0.24), (0.14, 0, -0.44), (-0.03, 0, -0.475)], [(0.075, 0.034), (0.062, 0.03), (0.06, 0.03), (0.056, 0.028), (0.046, 0.027), (0.04, 0.026), (0.04, 0.026)], square=3, smooth=2)
    quillon = S.bar("Quillon", BRIGHT, [(0.05, 0, 0.27), (-0.16, 0, 0.265), (-0.28, 0, 0.2), (-0.3, 0, 0.11), (-0.24, 0, 0.09)], [(0.075, 0.034), (0.046, 0.034), (0.042, 0.036), (0.05, 0.036), (0.03, 0.02)], square=3, smooth=2)
    langet = [S.slab(f"Langet{w}", BRIGHT, lambda s, t: (0.075 * (t * 2 - 1) * (1 - 0.3 * np.abs(s * 2 - 1) ** 3), 0.06 + 0.46 * s), lambda s, t: 0.085 - 0.016 * np.abs(t * 2 - 1) ** 2, (0, 0.5, 1), (0, 0.5, 1)) for w in (1,)]
    back = S.bar("Backstrap", BRIGHT, [(-0.082, 0, 0.24), (-0.118, 0, 0.0), (-0.11, 0, -0.2), (-0.14, 0, -0.4), (-0.06, 0, -0.5)], [(0.045, 0.02), (0.05, 0.022), (0.055, 0.024), (0.07, 0.04), (0.055, 0.03)], square=3, smooth=2)
    return [K.blade("Blade", 0.28, 3.12, curve((0, 0.11), (0.5, 0.11), (0.74, 0.126), (0.87, 0.134), (0.94, 0.112), (0.98, 0.06), (1, 0.0)), line((0, 0.11), (0.5, 0.105), (0.9, 0.1), (1, 0.0)), centre=centre, thick=0.048, kind="single",
                    fuller=(-0.05, 0.8, 0.062, -0.03), scooped=True, edge=0.02, stations=(0, 0.16, 0.32, 0.48, 0.62, 0.75, 0.88, 0.95, 1), taper=0.45),
            bow, quillon, langet, back, K.grip("Grip", -0.44, 0.24, curve((-0.44, 0.082), (-0.12, 0.092), (0.24, 0.076)), "cord", ["Leather#3A302C~r0.7", "Leather#26201E"], pitch=0.085, depth=0.018, stations=4, centre=lambda z: -0.02 - 0.05 * np.clip(-z - 0.15, 0, 1))]


def greatsword():
    """The landsknecht's two-hander: a broad parallel blade, a leathered ricasso between guard and parrying hooks, side rings, curled quillons, a fringed grip."""
    hooks = [S.slab(f"Lug{w}", "Metal", lambda s, t, w=w: (w * (0.13 + 0.34 * t ** 0.9 * (1 - 0.15 * s)), 1.02 + 0.2 * s + 0.24 * t ** 1.8 * (1 - 0.9 * s) + 0.1 * t * s), lambda s, t: 0.05 * (1 - t) ** 0.5 * (1 - 0.6 * np.abs(2 * s - 1)) + 0.004, (0, 0.5, 1), (0, 0.5, 1), None, [K.BODY]) for w in (-1, 1)]
    wrap = S.tube("Ricasso", "Leather", lambda a, z: 0.16 + 0 * z, (0.42, 1.0), 6, 0.5, lambda a, z: 0.153 + 0.012 * ((z / 0.15 + a / 6.283) % 1), ["Leather#5E4236", "Leather#33241E"], lambda a, z: (((z / 0.15 + a / 6.283) % 1) < 0.12).astype(int), square=2.6)
    half = [(0, 0.35), (0.35, 0.34), (0.66, 0.33), (0.86, 0.38), (0.98, 0.5), (0.94, 0.62), (0.82, 0.6), (0.82, 0.52)]
    size = [(0.09, 0.08), (0.056, 0.05), (0.05, 0.046), (0.05, 0.044), (0.046, 0.04), (0.042, 0.034), (0.034, 0.028), (0.026, 0.022)]
    guard = [S.bar(f"Guard{w}", BRIGHT, [(w * x, 0, z) for x, z in half], size, segs=6, smooth=2) for w in (-1, 1)]
    rings = [_ring(f"Ring{w}", [(-0.26, w * 0.05, 0.345), (-0.2, w * 0.27, 0.34), (0, w * 0.38, 0.335), (0.2, w * 0.27, 0.34), (0.26, w * 0.05, 0.345)], (0.04, 0.036), smooth=2) for w in (-1, 1)]
    fringe = S.tube("Fringe", "Cloth", lambda a, z: np.interp(z, (-0.56, -0.44), (0.15, 0.105)), (-0.56, -0.44), 8, 0.9, lambda a, z: np.interp(z, (-0.56, -0.44), (0.15, 0.105)) * (1 - 0.1 * np.abs(np.sin(a * 14))), ["Cloth#6E3A34", "Cloth#3A2220"], lambda a, z: (np.abs(np.sin(a * 14)) > 0.85).astype(int), fine=(30, 160))
    return [K.blade("Blade", 0.38, 4.74, line((0, 0.14), (0.13, 0.14), (0.15, 0.198), (0.6, 0.186), (0.88, 0.168), (0.93, 0.14), (0.965, 0.095), (0.988, 0.045), (1, 0)), thick=0.066, kind="flat", fuller=(0.16, 0.5, 0.04, 0, 2, 0.12), stations=(0, 0.13, 0.15, 0.6, 0.88, 0.93, 0.965, 0.988, 1), edge=0.032),
            hooks, wrap, guard, rings, M.guard_centre(0.36, 0.13), fringe,
            K.grip("GripLow", -1.27, -0.48, curve((-1.27, 0.066), (-0.9, 0.084), (-0.48, 0.1)), "strap", ["Leather#4A3A32", "Leather#2A2220"], pitch=0.12, stations=3),
            K.grip("GripHigh", -0.48, 0.3, curve((-0.48, 0.1), (-0.1, 0.092), (0.3, 0.078)), "cord", ["Cloth#6A5A46", K.STRAP], pitch=0.05, depth=0.01, stations=3),
            S.turned("Pommel", BRIGHT, [(0, -1.55), (0.03, -1.545), (0.04, -1.5), (0.13, -1.44), (0.155, -1.36), (0.09, -1.26), (0, -1.25)], 8)]


ITEMS = {"Rapier": rapier, "Sabre": sabre, "Katana": katana, "Longsword": longsword, "Greatsword": greatsword}
