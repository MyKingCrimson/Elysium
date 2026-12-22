"""Weapon parts with sculpted detail: blades, wrapped grips, hafts, fittings.

Purpose: the shared vocabulary of weapons.py and tools.py, built on sculpt.py.
Each part returns its light and fine meshes together.
Dependencies: sculpt.py, forge.py, numpy.
Public API: curve(), blade(), Engraving, grip(), haft(), collar(), knob(), langets().
Convention: +Z runs up the blade, the cutting edge looks to +X, flats face +-Y.
"""
from __future__ import annotations

import math

import numpy as np

import metalwork as M
import sculpt as S
from metal_faces import FACES as PATTERNED, Spot

SLACK = 0.012  # studs the light outline may cut inside the true curve

# Blade steel is pale and tinted in game by its metal, so its values are set here once.
BODY, EDGE = "Metal#A6A6A6~r0.8~h0.12", "Metal#FFFFFF~r0.6~w0~h0"
SUNK, INK = "Metal#94918E~r0.95~h0.1", "Metal#5A5550~r1.2~w0~h0"
TEMPER = "Metal#C6C6C6~r0.55~w0~h0"  # the clouded band of a hardened edge
STEEL_FAMILIES = [BODY, EDGE, SUNK, INK, TEMPER, M.RIPPLE, M.SHELL]
IRON = S.FITTING
LEATHER, STRAP, CORD = "Leather#B49A86", "Leather#7A5F50", "Cloth#6B5B48"
WIRE, BRASS, GILT = "Brass#C9B48A~r0.7~h0.2", "Brass~r0.8~h0.3", "Gold~r0.8~h0.3"
OAK, ASH = "Timber#B8A088~g~s1.5", "Timber#E8D0AE~g~s1.5"


def curve(*points):
    """A smooth function through (at, value) pairs."""
    at, values = (np.array(v, float) for v in zip(*points))
    slopes = np.gradient(values, at) if len(at) > 2 else np.full(len(at), (values[-1] - values[0]) / (at[-1] - at[0]))

    def f(x):
        x = np.clip(x, at[0], at[-1])
        i = np.clip(np.searchsorted(at, x, side="right") - 1, 0, len(at) - 2)
        h = at[i + 1] - at[i]
        u = (x - at[i]) / h
        return ((2 * u ** 3 - 3 * u ** 2 + 1) * values[i] + (u ** 3 - 2 * u ** 2 + u) * h * slopes[i]
                + (-2 * u ** 3 + 3 * u ** 2) * values[i + 1] + (u ** 3 - u ** 2) * h * slopes[i + 1])
    return f


def line(*points):
    """Straight pieces through (at, value) pairs."""
    at, values = (np.array(v, float) for v in zip(*points))
    return lambda x: np.interp(x, at, values)


def _follow(stations, length, *outlines) -> list[float]:
    """Adds stations until the light mesh keeps within SLACK of every outline."""
    out = sorted(stations)
    i = 0
    while i < len(out) - 1:
        a, b = out[i], out[i + 1]
        us = np.linspace(a, b, 9)
        off = max(np.max(np.abs(f(us) - np.interp(us, (a, b), (f(np.array(a)), f(np.array(b)))))) for f in outlines)
        if off > SLACK and (b - a) * length > 0.05:
            out.insert(i + 1, (a + b) / 2)
        else:
            i += 1
    return out


def blade(name: str, z0: float, length: float, right, left=None, centre=None, thick: float = 0.045, kind: str = "hollow",
          fuller: tuple | None = None, stations=(0, 0.3, 0.6, 0.8, 0.92, 1), mask: S.Mask | None = None, temper: float = 0.0,
          family: str = "Metal", families=None, edge: float = 0.042, both_edges: bool = True, taper: float = 0.4,
          weight: float = 1.25, extra=None, across: int = 72, ridge: float = 0.0, scooped: bool = False) -> list:
    """right(u), left(u): half widths from guard (0) to point (1). kind "hollow"
    = a ridge down the middle, "flat" = a flat body with ground edges, "single"
    = a thick back on -X, "cleaver" = the same with a wide flat. fuller = (from u, to u, half width, x offset[, count, gap]).
    scooped = the fuller is wide and shallow and ends round instead of running out.
    ridge > 0 raises a crisp line that wide down the middle.
    temper > 0 draws a cloudy hardened band that far in from the edge."""
    left = left or right
    centre = centre or (lambda u: 0 * u)
    stations = _follow(stations, length, lambda u: centre(u) + right(u), lambda u: centre(u) - left(u))
    ts = {"hollow": (0, 0.5, 1), "flat": (0, 0.27, 0.73, 1), "single": (0, 0.42, 1), "cleaver": (0, 0.42, 1)}[kind]

    def place(u, t):  # share of the width at grid line t; a cleaver keeps its ground face 0.3 studs wide past any notch
        if kind != "cleaver":
            return t
        flat = np.maximum(1 - 0.3 / np.maximum(left(u) + right(u), 1e-3), 0.3)  # the point is narrower than that
        return np.where(t < 0.42, flat * t / 0.42, flat + (1 - flat) * (t - 0.42) / 0.58)

    def point(u, t):
        return centre(u) - left(u) + (left(u) + right(u)) * place(u, t), z0 + length * u

    def body(u, t):
        full = thick * (1 - taper * u) * np.clip((1 - u) / 0.07, 0, 1) ** 0.5
        if kind == "hollow":
            return full * np.interp(t, (0, 0.5, 1), (0, 1, 0))
        if kind == "flat":
            return full * np.interp(t, ts, (0, 1, 1, 0))
        return full * np.interp(t, ts, (1 if kind == "cleaver" else 0.75, 1, 0))

    def measures(u, t):
        wide = left(u) + right(u)
        near = np.minimum(t, 1 - t) * wide if both_edges and kind not in ("single", "cleaver") else (1 - t) * wide
        return wide, near, (t - 0.5) * wide - (0 if kind != "single" else 0)

    def spot(u, t):
        wide, near, x = measures(u, t)
        return Spot(u * length, u, x, wide / 2, near, body(u, t), thick)

    def groove(u, x):
        if not fuller or M.current() in M.CRAFTS and M.current() != "Copper":
            return 0 * u
        u0, u1, half, off, *more = fuller
        count, gap = more if more else (1, 0)
        if scooped:
            end = half / length
            run = np.sqrt(np.clip(1 - np.clip(np.maximum((u0 + end - u) / end, (u - u1 + end) / end), 0, 1) ** 2, 0, 1))
            return np.clip(1 - ((x - off) / (half * np.maximum(run, 1e-3))) ** 2, 0, 1) * run
        run = np.clip(np.minimum((u - u0) / 0.02 + 0.001, (u1 - u) / (0.4 * (u1 - max(u0, 0)))), 0, 1)  # runs out in a long point
        reach = sum(np.clip(1 - ((x - off - gap * (k - (count - 1) / 2)) / (half * (0.12 + 0.88 * run))) ** 2, 0, 1) for k in range(count))
        return reach ** 0.5 * run ** 0.5

    def fine(u, grid):
        t = place(u, grid)
        wide, near, x = measures(u, t)
        full = body(u, grid)
        hollow = 0.16 * thick * np.sin(np.clip(near / np.maximum(wide / 2, 1e-4), 0, 1) * math.pi) if kind == "hollow" else 0
        ground = np.where(near < edge, full * (0.75 + 0.25 * near / edge), full)
        cut = (0.24 if scooped else 0.3) * thick * groove(u, x)
        if mask is not None and M.engraved():
            cut = cut + 0.01 * mask.soft(t, u)
        if ridge and M.ridged():
            cut = cut - 0.22 * thick * np.clip(1.4 - np.abs(x) / ridge, 0, 1) * (u < 0.96)
        bare = np.maximum(ground - hollow - cut, 0)
        if M.current():
            half = (0.5 if both_edges and kind not in ("single", "cleaver") else 0.7) * wide
            worked = bare + M.surface(x, u * length, u * length + 3 * (t > 0.5), near, half, bare, thick, length / 6.3, spot(u, t))[0]
            bare = np.maximum(worked, 0.3 * bare)  # never through the blade: a hole would bake black
        return bare + (extra(u, t) if extra else 0)

    def region(u, grid):
        t = place(u, grid)
        wide, near, x = measures(u, t)
        out = np.zeros(u.shape, int)
        if temper:
            wave = 0.018 * np.sin(u * length * 9) + 0.014 * np.sin(u * length * 23 + 1) + 0.02 * (S.noise(u * length, 0 * u, 14) - 0.5)
            out[near < temper + wave] = 4
        out[near < edge] = 1
        if ridge and M.ridged():
            out[np.abs(x) < ridge * 0.8] = 1
        out[groove(u, x) > (0.08 if scooped else 0.35)] = 2
        if mask is not None and M.engraved():
            drawn = mask.at(t, u)
            out = np.where(drawn > 0, drawn, out)
        if M.current():
            half = (0.5 if both_edges and kind not in ("single", "cleaver") else 0.7) * wide
            extra_region = M.surface(x, u * length, u * length + 3 * (t > 0.5), near, half, body(u, grid), thick, length / 6.3, spot(u, t))[1]
            out = np.where(extra_region > 0, extra_region, out)
        return out

    parts = S.slab(name, family, point, body, stations, ts, fine, families or STEEL_FAMILIES, region, fine=(max(200, int(length * 130)), across if M.current() not in PATTERNED else 2 * across), weight=weight)
    parts[1]["worked"] = True
    return parts


# --------------------------------------------------------------------------
# Grips and hafts
# --------------------------------------------------------------------------
def _wrap(style: str, z0: float, z1: float, pitch: float, depth: float):
    """(relief(a, z), region(a, z)) of a binding; region 0 = binding, 1 = second strand, 2 = what lies under."""
    def turn(a, z, way=1):
        return (z - z0) / pitch + way * a / (2 * math.pi)

    if style == "strap":  # one overlapping leather strip, a dark lap at every turn
        def relief(a, z):
            return depth * (turn(a, z) % 1)

        def region(a, z):
            return (turn(a, z) % 1 < 0.14).astype(int)
    elif style == "cord":
        def relief(a, z):
            return depth * np.abs(np.sin(math.pi * turn(a, z)))

        def region(a, z):
            return 0 * a
    elif style == "wire":  # twisted wire with a thicker strand every third turn
        def relief(a, z):
            k = turn(a, z)
            return depth * np.abs(np.sin(math.pi * k)) * np.where(np.floor(k) % 3 == 0, 1.6, 0.8)

        def region(a, z):
            return (np.floor(turn(a, z)) % 3 == 0).astype(int)
    elif style == "ito":  # flat tape crossed over ray skin, leaving diamonds
        def cross(a, z):
            return np.abs(((z - z0) / pitch) % 1 - 0.5) * 2, np.abs(np.sin(a))

        def relief(a, z):
            v, w = cross(a, z)
            return depth * (v + w * 0.0 > 1 - w * 0.55) * 0 + depth * np.where(np.abs(v - (1 - np.abs(((a / math.pi) + 0.5) % 1 - 0.5) * 2)) < 0.42, 1, 0.15)

        def region(a, z):
            v, _ = cross(a, z)
            return np.where(np.abs(v - (1 - np.abs(((a / math.pi) + 0.5) % 1 - 0.5) * 2)) < 0.42, 0, 2)
    else:
        def relief(a, z):
            return 0 * a

        def region(a, z):
            return 0 * a
    return relief, region


def grip(name: str, z0: float, z1: float, shape, style: str = "strap", families=None, pitch: float = 0.11, depth: float = 0.012,
         squash: float = 0.78, segs: int = 8, stations: int = 4, family: str = "Leather", rings=(), ring_family: str = WIRE, centre=None) -> list:
    """shape = curve over z of the radius. rings = heights of raised binding rings."""
    relief, region = _wrap(style, z0, z1, pitch, depth)
    families = (families or [LEATHER, STRAP]) + [LEATHER] * 3
    families = families[:3] + [ring_family]

    def ringed(z):
        return sum((np.abs(z - at) < 0.022).astype(float) for at in rings) if rings else 0 * z

    def fine(a, z):
        return shape(z) - depth / 2 + np.where(ringed(z) > 0, depth * 1.4, relief(a, z))

    def paint(a, z):
        return np.where(ringed(z) > 0, 3, region(a, z))

    return S.tube(name, family, lambda a, z: shape(z), np.linspace(z0, z1, stations), segs, squash, fine, families, paint,
                  fine=(max(120, int((z1 - z0) * 260)), 48), centre=centre)


def haft(name: str, z0: float, z1: float, shape, family: str = "Timber", fine_family: str = OAK, segs: int = 7, stations=None,
         squash: float = 1.0, wraps=(), wrap_families=(LEATHER, STRAP), knots: bool = True, weight: float = 0.62, nodes=(), centre=None) -> list:
    """A pole or axe haft. wraps = (from z, to z) stretches bound in leather;
    nodes = heights of cane joints. The grain runs up the wood."""
    zs = stations if stations is not None else np.linspace(z0, z1, 4)

    def bound(z):
        return sum(((z > a) & (z < b)).astype(float) for a, b in wraps) if wraps else 0 * z

    def fine(a, z):
        r = shape(z) + 0.0
        if knots:
            r = r + 0.006 * (S.noise(a * 1.2, z, 1.4, 3) - 0.5)
        for at in nodes:
            r = r + 0.011 * np.exp(-((z - at) / 0.025) ** 2) - 0.004 * np.exp(-((z - at - 0.04) / 0.02) ** 2)
        k = z / 0.12 + a / (2 * math.pi)
        return np.where(bound(z) > 0, r + 0.006 + 0.01 * (k % 1), r)

    def paint(a, z):
        k = z / 0.12 + a / (2 * math.pi)
        out = np.where(bound(z) > 0, np.where(k % 1 < 0.14, 2, 1), 0)
        for at in nodes:
            out = np.where(np.abs(z - at) < 0.016, 3, out)
        return out

    return S.tube(name, family, lambda a, z: shape(z), zs, segs, squash, fine, [fine_family, *wrap_families, "Timber#6A4E36~g"], paint,
                  fine=(max(160, int((z1 - z0) * 90)), 40), weight=weight, centre=centre)


def collar(name: str, z0: float, z1: float, r0: float, r1: float, family: str = "Metal", fine_family: str | None = None, segs: int = 8,
           squash: float = 1.0) -> list:
    """The tube that seats a head on its shaft: rolled mouth, two turned lines."""
    rim, span = 0.022, z1 - z0
    plain = [(r0 * 1.05, z0), (r0 * 1.12, z0 + rim), (r1, z1)]
    rich = [(r0 * 0.95, z0), (r0 * 1.16, z0 + rim * 0.4), (r0 * 1.16, z0 + rim * 1.8), (r0, z0 + rim * 2.4), (r0 + (r1 - r0) * 0.3, z0 + span * 0.3),
            (r0 + (r1 - r0) * 0.3 + 0.012, z0 + span * 0.33), (r0 + (r1 - r0) * 0.3 + 0.012, z0 + span * 0.4), (r0 + (r1 - r0) * 0.45, z0 + span * 0.44), (r1, z1)]
    return S.turned(name, family, plain, segs, squash, fine_family=fine_family or (BODY if family == "Metal" else None), fine_profile=rich)


def knob(name: str, z: float, size: float, shape: str, family: str = IRON, segs: int = 10, squash: float = 1.0) -> list:
    """A pommel or finial. shape: wheel, scent (scent-stopper), pear, ball, fish (fish tail), acorn."""
    r = size
    if shape == "wheel":
        coarse = [(0, -0.075), (r * 0.55, -0.075), (r, -0.032), (r, 0.032), (r * 0.55, 0.075), (0, 0.075)]
        rich = [(0, -0.05), (r * 0.34, -0.05), (r * 0.4, -0.082), (r * 0.6, -0.078), (r * 0.94, -0.045), (r, -0.028), (r, 0.028), (r * 0.94, 0.045),
                (r * 0.6, 0.078), (r * 0.4, 0.082), (r * 0.34, 0.05), (0, 0.05)]
        return S.turned(name, family, coarse, max(segs, 14), at=(0, 0, z), rot=(90, 0, 0), fine_profile=rich)
    shapes = {
        "scent": [(0, -1.25), (0.42, -1.2), (0.8, -0.75), (0.95, -0.35), (0.62, 0.45), (0.5, 0.9), (0, 0.95)],
        "pear": [(0, -1.0), (0.6, -0.86), (1.0, -0.3), (0.9, 0.15), (0.5, 0.7), (0, 0.75)],
        "ball": [(0, -1.0), (0.7, -0.72), (1.0, 0), (0.7, 0.72), (0, 0.9)],
        "acorn": [(0, -1.5), (0.18, -1.3), (0.62, -0.7), (0.92, -0.1), (1.0, 0.1), (0.8, 0.45), (0.5, 0.7), (0, 0.7)],
    }[shape]
    coarse = [(a * r, z + b * r) for a, b in shapes]
    return S.turned(name, family, coarse, segs, squash)


def langets(z0: float, z1: float, y: float, family: str = IRON, rivets: int = 3) -> list:
    """Two iron straps down the shaft from the head, riveted through."""
    out = []
    for way in (-1, 1):
        out.append(S.detail(S.forge.sweep("Langet", family, [(-0.035, -0.012), (0.035, -0.012), (0.035, 0.012), (-0.035, 0.012)],
                                          [(0, way * y, z0), (0, way * y, z1)], side=(1, 0, 0))))
        for i in range(rivets):
            out.append(S.stud((0, way * (y + 0.01), z0 + (z1 - z0) * (i + 0.5) / rivets), 0.02, IRON, 0 if way < 0 else 180))
    return out
