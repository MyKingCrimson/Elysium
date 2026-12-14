"""Reusable weapon and tool parts, built on forge.py.

Purpose: blades, grips, guards, pommels, shafts, heads and shield boards that
the item files combine. Dependencies: forge.py.
Public API: blade(), grip(), guard(), pommel(), shaft(), socket(), axe_bit(), disc(), ripple().
Convention: +Z runs up the blade or shaft, the hand is at the origin, the
blade's width lies along X and its flats face +-Y.
"""
from __future__ import annotations

import math

import forge


def ripple(z0: float, z1: float, radius: float, turns: int, depth: float = 0.007) -> list[tuple[float, float]]:
    """Profile of a wrapped grip: one ridge per turn of the cord or strap."""
    steps = turns * 2
    return [(radius + (depth if i % 2 else -depth), z0 + (z1 - z0) * i / steps) for i in range(steps + 1)]


def blade(name: str, z0: float, length: float, half_width: float, half_thick: float = 0.04, family: str = "Metal",
          fuller: bool = True, single_edge: bool = False, curve: float = 0.0, taper: float = 0.85,
          tip: float = 0.22, steps: int = 6):
    """A blade from z0 upward. curve bends it back (towards -X) by that many
    studs at the point; single_edge gives a flat spine on -X and the edge on +X."""
    w, t = half_width, half_thick
    if single_edge:
        section = [(-w, -t), (-w * 0.2, -t), (w, 0), (-w * 0.2, t), (-w, t)]
    elif fuller:
        f, d = w * 0.3, t * 0.55
        section = [(-w, 0), (-f, -t), (0, -t + d), (f, -t), (w, 0), (f, t), (0, t - d), (-f, t)]
    else:
        section = [(-w, 0), (0, -t), (w, 0), (0, t)]
    body = length * (1 - tip)
    stations = [body * i / (steps - 1) for i in range(steps)] + [body + length * tip * f for f in (0.45, 0.8, 1.0)]
    path, scales = [], []
    for i, s in enumerate(stations):
        u = s / length
        path.append((-curve * u * u, 0, z0 + s))
        if i < steps:
            scales.append((1 - (1 - taper) * (s / body), 1))
        else:
            scales.append({steps: (taper * 0.72, 0.8), steps + 1: (taper * 0.36, 0.6), steps + 2: (0, 0)}[i])
    return forge.sweep(name, family, section, path, scales, side=(1, 0, 0))


def grip(name: str, z0: float, z1: float, radius: float = 0.088, family: str = "Leather", turns: int | None = None,
         squash: float = 0.8):
    turns = turns or max(3, round((z1 - z0) / 0.1))
    profile = [(radius * 0.8, z0 - 0.02)] + ripple(z0, z1, radius, turns) + [(radius * 0.85, z1 + 0.02)]
    return forge.lathe(name, family, profile, 10, squash=squash)


def guard(name: str, z: float, half_len: float, family: str = "Iron", thick: float = 0.055, sweep_up: float = 0.1,
          flare: float = 1.25):
    """A crossguard along X; sweep_up curls the ends towards the blade."""
    xs = [-1, -0.8, -0.4, 0, 0.4, 0.8, 1]
    path = [(x * half_len, 0, z + sweep_up * x * x) for x in xs]
    scales = [(0.8, flare), (1.1, 1.1), (0.9, 0.9), (1.15, 1.25), (0.9, 0.9), (1.1, 1.1), (0.8, flare)]
    section = [(-thick, -thick), (thick, -thick), (thick, thick), (-thick, thick)]
    return forge.sweep(name, family, section, path, scales, side=(0, 1, 0))


def pommel(name: str, z: float, radius: float = 0.16, family: str = "Iron", wheel: bool = True):
    if wheel:
        profile = [(0, -0.07), (radius * 0.6, -0.065), (radius, -0.03), (radius, 0.03), (radius * 0.6, 0.065), (0, 0.07)]
        return forge.place(forge.lathe(name, family, profile, 12), at=(0, 0, z), rot=(90, 0, 0))
    profile = [(0, -radius), (radius * 0.7, -radius * 0.7), (radius, 0), (radius * 0.7, radius * 0.7), (0, radius)]
    return forge.place(forge.lathe(name, family, profile, 10), at=(0, 0, z))


def shaft(name: str, z0: float, z1: float, radius: float = 0.075, family: str = "Timber", swell: float = 1.0,
          squash: float = 1.0):
    """A haft or pole; swell > 1 thickens the butt so it does not slip from the hand."""
    length = z1 - z0
    profile = [(radius * 0.85, z0), (radius * swell, z0 + 0.04), (radius, z0 + length * 0.2), (radius, z1 - 0.04), (radius * 0.85, z1)]
    return forge.lathe(name, family, profile, 8, squash=squash)


def socket(name: str, z0: float, z1: float, r0: float, r1: float, family: str = "Metal"):
    """The tube that seats a head on its shaft, with a raised ring at the mouth."""
    return forge.lathe(name, family, [(r0 * 0.9, z0 - 0.01), (r0 * 1.2, z0), (r0 * 1.2, z0 + 0.04), (r0, z0 + 0.05), (r1, z1)], 8)


def axe_bit(name: str, z: float, reach: float, height: float, family: str = "Metal", thick: float = 0.07,
            beard: float = 0.0, side: int = 1):
    """An axe blade growing out of the eye towards +X (side = -1 for -X). beard
    drops the lower corner of the edge."""
    xs = [0.0, 0.3, 0.65, 0.9, 1.0]
    path = [(side * reach * x, 0, z - beard * 0.5 * x * x) for x in xs]
    scales = [(1, 0.34), (0.8, 0.4), (0.5, 0.7 + beard), (0.2, 0.95 + beard), (0.04, 1 + beard)]
    section = [(-thick, -height / 2), (thick, -height / 2), (thick, height / 2), (-thick, height / 2)]
    return forge.sweep(name, family, section, path, scales, side=(0, 1, 0))


def disc(name: str, radius: float, family: str, thick: float = 0.07, dome: float = 0.0, segments: int = 20):
    """A round board or plate lying in the XZ plane, facing -Y; dome bulges the face."""
    profile = [(0, -dome - thick / 2), (radius * 0.5, -dome * 0.75 - thick / 2), (radius * 0.9, -dome * 0.2 - thick / 2),
               (radius, -thick / 2), (radius, thick / 2), (0, thick / 2)]
    return forge.place(forge.lathe(name, family, profile, segments), rot=(90, 0, 0))


def boss(name: str, radius: float, family: str = "Iron", y: float = -0.06):
    profile = [(0, -radius * 0.8), (radius * 0.6, -radius * 0.62), (radius * 0.95, -radius * 0.2), (radius * 1.25, 0), (radius * 1.25, 0.03), (0, 0.03)]
    return forge.place(forge.lathe(name, family, profile, 12), at=(0, y, 0), rot=(90, 0, 0))
