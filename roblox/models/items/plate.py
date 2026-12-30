"""Armour smithing kit: every plate is one surface, drawn light and painted fine.

Purpose: a plate is a function of (u, v). The game's mesh samples it at a few
stations; the maps sample the same surface hundreds of times, with hammer work,
flutes, rolled rims, rivets, etching and hand-painted metal on top. Texels look
their detail up through (u, v), so no rays are cast, nothing bakes black and
overlapping lames never bleed into each other. Detail costs no triangles.
Dependencies: bpy, numpy, scipy, forge.py (split_meshes naming).
Public API: Tone, Ctx, surface(), limb(), panel(), disc(), ribbon(), shard(), roll(), finish(), bake(); drawing helpers
smooth, ridge, groove, bump, line, sdf, whorl, rivets, noise, blows, knapped.
Space: studs around one body part's centre, front -Y, up +Z, outward +X; finish() returns it to unit space.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, field, replace
from pathlib import Path
from typing import Callable

import bpy
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

import forge

SUPER = 2  # maps are painted this much larger and shrunk
FINE = 170  # samples per stud of the painted surface
FINE_MIN, FINE_MAX = 48, 900
GUTTER = 6  # texels painted past an island's edge, so mipmaps stay clean
AO_SAMPLES, AO_REACH, AO_DEPTH = 24, 0.22, 0.62


# ---------------------------------------------------------------- drawing
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ridge(d, width, height=1.0):
    """A rounded bead: d = distance from its centre line."""
    return height * np.sqrt(np.clip(1 - (d / width) ** 2, 0, 1))


def groove(d, width, depth=1.0):
    """A V cut with soft shoulders."""
    return -depth * (1 - smooth(0, width, np.abs(d)))


def bump(x, y, cx, cy, r, height):
    """A domed stud."""
    q = np.hypot(x - cx, y - cy) / r
    return height * np.sqrt(np.clip(1 - q * q, 0, 1))


def rivets(x, y, spots, r=0.03, height=0.022):
    out = np.zeros_like(x)
    for cx, cy in spots:
        out = np.maximum(out, bump(x, y, cx, cy, r, height))
    return out


def line(x, y, points, closed=False):
    """Distance to a polyline."""
    pts = list(points) + ([points[0]] if closed else [])
    best = np.full_like(x, 9.0)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1)
        best = np.minimum(best, np.hypot(x - ax - t * dx, y - ay - t * dy))
    return best


def inside(x, y, points):
    """Even-odd test against a polygon."""
    hit = np.zeros(x.shape, bool)
    for (ax, ay), (bx, by) in zip(points, list(points[1:]) + [points[0]]):
        if ay != by:
            hit ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay) + ax)
    return hit


def noise(x, y, scale, seed=0):
    grid = np.random.default_rng(seed).random((64, 64))
    p, q = x * scale + 31.7, y * scale + 17.3
    i, j = np.floor(p).astype(int), np.floor(q).astype(int)
    fp, fq = p - i, q - j
    fp, fq = fp * fp * (3 - 2 * fp), fq * fq * (3 - 2 * fq)
    g = lambda a, b: grid[a % 64, b % 64]
    return (g(i, j) * (1 - fp) + g(i + 1, j) * fp) * (1 - fq) + (g(i, j + 1) * (1 - fp) + g(i + 1, j + 1) * fp) * fq


def noise3(p, scale, seed=0):
    """Noise in space, for domes: unrolled coordinates shear towards the pole and draw the noise out into streaks."""
    grid = np.random.default_rng(seed).random((32, 32, 32))
    q = p * scale + 11.3
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
                out = out + w * grid[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
    return out


def cells3(p, size, seed=3):
    """Distance to the nearest scattered point in space, over size."""
    grid = np.random.default_rng(seed).random((32, 32, 32, 3)) * 0.6 + 0.2
    q = p / size + 40
    i = np.floor(q).astype(int)
    best = np.full(p.shape[:-1], 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                k = i + (a, b, c)
                best = np.minimum(best, np.linalg.norm(q - k - grid[k[..., 0] % 32, k[..., 1] % 32, k[..., 2] % 32], axis=-1))
    return best


def cells(x, y, size, seed=3):
    """(distance to the nearest scattered point over size, that cell's own number 0..1)."""
    rng = np.random.default_rng(seed)
    grid, own = rng.random((64, 64, 2)) * 0.6 + 0.2, rng.random((64, 64))
    p, q = x / size + 40, y / size + 40
    i, j = np.floor(p).astype(int), np.floor(q).astype(int)
    best, name = np.full(x.shape, 9.0), np.zeros(x.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            g = grid[(i + a) % 64, (j + b) % 64]
            d = np.hypot(p - i - a - g[..., 0], q - j - b - g[..., 1])
            near = d < best
            best, name = np.where(near, d, best), np.where(near, own[(i + a) % 64, (j + b) % 64], name)
    return best, name


def whorl(x, y, cx, cy, radius, turns=2.5, hand=1):
    """Distance to a spiral scroll, large outside it."""
    r, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, (x - cx) * hand)
    pitch = radius / turns
    d = np.abs((r / pitch - a / (2 * math.pi) + 0.5) % 1 - 0.5) * pitch
    return np.where(r < radius, d, 9.0)


def sdf(x, y, points):
    """Signed distance to a closed outline, negative inside."""
    return np.where(inside(x, y, points), -1, 1) * line(x, y, points, True)


def knapped(x, y, size=0.34, tilt=0.10, seed=5, squeeze=1.0, ripple=0.0012):
    """A few large glassy chips: calm tilted planes meeting in crisp edges, faint rings from the blow."""
    rng = np.random.default_rng(seed)
    grid, lean = rng.random((64, 64, 2)) * 0.7 + 0.15, rng.normal(0, 1, (64, 64, 2))
    p, q = x / size + 40, y * squeeze / size + 40
    i, j = np.floor(p).astype(int), np.floor(q).astype(int)
    top = np.full(x.shape, -9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            k = (i + a) % 64, (j + b) % 64
            dx, dy = p - i - a - grid[k][..., 0], q - j - b - grid[k][..., 1]
            plane = (lean[k][..., 0] * dx + lean[k][..., 1] * dy) * 0.4 - (dx * dx + dy * dy) * 1.1
            plane = plane + ripple / (tilt * size) * np.sin(np.hypot(dx + lean[k][..., 0], dy + lean[k][..., 1]) * 34) * (lean[k][..., 0] > 0.5)
            top = np.maximum(top, plane)
    return top * tilt * size


def blows(x, y, size=0.11, depth=0.007, seed=3):
    """Planished hammer marks: shallow dishes meeting in soft ridges."""
    d, _ = cells(x, y, size, seed)
    return -depth * np.clip(1 - (d / 0.72) ** 2, 0, 1)


# ---------------------------------------------------------------- colour
def rgb(text: str) -> np.ndarray:
    text = text.lstrip("#")
    return np.array([int(text[k:k + 2], 16) / 255 for k in (0, 2, 4)])


@dataclass(frozen=True)
class Tone:
    """A painted material: body colour, lit edge, hollow; streak = brushed grain, mottle = broad patches."""
    base: str
    light: str
    dark: str
    rough: float = 0.4
    metal: float = 1.0
    streak: float = 0.03
    mottle: float = 0.10
    patina: str | None = None  # settles in hollows
    patina_amount: float = 0.0
    shine: float = 0.16  # how much smoother a rubbed edge is
    edge: float = 1.0
    hollow: float = 1.0
    family: str = "Steel"  # only the mesh split reads it: "Gem" makes a tinted mesh


# ---------------------------------------------------------------- surfaces
@dataclass
class Ctx:
    """What a relief or paint function may read, all arrays of one shape."""
    u: np.ndarray
    v: np.ndarray
    x: np.ndarray  # studs along the plate from its middle
    y: np.ndarray  # studs up the plate from its foot
    es: np.ndarray  # studs to the nearer side edge
    eb: np.ndarray  # to the bottom edge
    et: np.ndarray  # to the top edge
    P: np.ndarray
    width: float
    height: float

    @property
    def e(self):
        return np.minimum(np.minimum(self.es, self.eb), self.et)


@dataclass
class Surf:
    name: str
    base: Callable
    us: np.ndarray
    vs: np.ndarray
    tone: Tone
    relief: Callable | None
    layers: Callable | None
    thick: float
    rims: str
    back: bool
    closed: bool
    weight: float
    seed: int
    flat: bool = False
    flip: bool = False
    moves: list = field(default_factory=list)
    inside: float = 0.0  # how much lighter its back is painted, and the least light it keeps there: hair that hangs free is not black inside

    def at(self, u, v):
        p = self.base(u, v)
        for move in self.moves:
            p = move(p)
        return p


def _list(parts):
    return [s for p in parts for s in (_list(p) if isinstance(p, (list, tuple)) else [p])]


def thrift(build, tube=5, leaf=9, keep=()):
    """The same piece from fewer triangles: a sheet has one side (the game draws it from both), a tube the piece
    repeats three times or more is `tube`-cornered,
    a small sheet it repeats has at most `leaf` steps each way. What is carved on them is in the picture and stays. `keep` = names left alone."""
    family = lambda part: part.name.removesuffix("True").removesuffix("False").rstrip("0123456789-.")

    def lighter():
        parts = _list(build())
        times = {}
        for part in parts:
            times[family(part)] = times.get(family(part), 0) + 1
        for part in parts:
            if family(part) in keep:
                continue
            if part.closed and not part.back and times[family(part)] > 2:
                part.us = np.linspace(part.us[0], part.us[-1], min(tube + 1, len(part.us)))
            elif not part.closed and times[family(part)] > 2:
                part.us, part.vs = (np.linspace(line[0], line[-1], min(leaf + 1, len(line))) for line in (part.us, part.vs))
            part.back = False
        return parts
    return lighter


def surface(name, base, us, vs, tone, relief=None, layers=None, thick=0.04, rims="btlr", back=False, closed=False, weight=1.0, seed=0, flip=False, inside=0.0):
    """base(u, v) -> (..., 3). us, vs = station count or list. relief(ctx) -> studs along the
    normal; layers(ctx, h) -> [(mask 0..1, Tone)] painted over `tone` in order.
    rims = which edges show the metal's thickness (b, t, l, r)."""
    grid = lambda s: np.linspace(0, 1, s) if isinstance(s, int) else np.asarray(s, float)
    if closed:
        rims = rims.replace("l", "").replace("r", "")
    return Surf(name, base, grid(us), grid(vs), tone, relief, layers, thick, rims, back, closed, weight, seed, flip=flip, inside=inside)


def curve(rows, column):
    """A monotone curve through rows[i][column] over their spacing in the first column 0..1."""
    t = [r[0] for r in rows]
    y = [r[column] for r in rows]
    return PchipInterpolator(t, y, extrapolate=True)


def _angles(a, b, n, t0, t1, count=721):
    """theta at equal steps of arc length along a rounded box, for even texels."""
    th = np.radians(np.linspace(t0, t1, count))
    r = (np.abs(np.sin(th) / a) ** n + np.abs(np.cos(th) / b) ** n) ** (-1 / n)
    x, y = r * np.sin(th), -r * np.cos(th)
    s = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    return s / s[-1], np.degrees(th)


def limb(name, rows, span=(-180, 180), n=6.0, us=12, vs=None, tone=None, low=None, high=None, bulge=None, at=(0, 0), sides=None, **kw):
    """A plate wrapped round a blocky limb. rows = [(z, half width x, half depth y)] foot to top;
    span = degrees round Z (0 front, 90 outward). low/high(theta) move the foot/top edge in studs
    of height, past the end rows too; bulge(theta, z) swells it outward; sides(v) = degrees trimmed from both side edges."""
    zs = np.array([r[0] for r in rows], float)
    length = np.concatenate([[0], np.cumsum(np.hypot(np.diff(zs), np.diff([(r[1] + r[2]) / 2 for r in rows])))])
    t = length / length[-1]
    fz, fa, fb = (PchipInterpolator(t, [r[k] for r in rows]) for k in range(3))
    s, th = _angles(max(r[1] for r in rows), max(r[2] for r in rows), n, *span)
    closed = span[1] - span[0] >= 360
    total = length[-1]
    if isinstance(us, int):
        ustations = np.linspace(0, 1, us)
    else:  # stations named by angle
        ustations = np.interp(us, th, s)

    def edge(fn, u):  # the outline is straight between stations, so mesh and paint agree
        if fn is None:
            return 0.0
        return np.interp(u, ustations, fn(np.interp(ustations, s, th)) / total)

    def base(u, v):
        theta = np.interp(u, s, th)
        if sides:
            cut = np.interp(v, vstations, [sides(k) for k in vstations])
            middle = (span[0] + span[1]) / 2
            theta = middle + (theta - middle) * (1 - 2 * cut / (span[1] - span[0]))
        w = edge(low, u) * (1 - v) + (1 + edge(high, u)) * v if (low or high) else v
        q = np.clip(w, 0, 1)
        z, a, b = fz(q) + (w - q) * total * np.sign(zs[-1] - zs[0]), np.maximum(fa(q), 1e-3), np.maximum(fb(q), 1e-3)
        r = np.radians(theta)
        k = (np.abs(np.sin(r) / a) ** n + np.abs(np.cos(r) / b) ** n) ** (-1 / n)
        if bulge:
            k = k + bulge(theta, z)
        return np.stack([at[0] + k * np.sin(r), at[1] - k * np.cos(r), z * np.ones_like(k)], -1)

    vs = vs if vs is not None else t
    vstations = np.linspace(0, 1, vs) if isinstance(vs, int) else np.asarray(vs, float)
    return surface(name, base, ustations, vstations, tone, closed=closed, **kw)


def ribbon(name, path, width, tone, across=(0, 0, 1), us=None, bow=0.0, vs=2, **kw):
    """A strap or strip along a path; `across` = the direction of its width."""
    pts = np.array(path, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    t /= t[-1]
    f = PchipInterpolator(t, pts) if len(pts) > 2 else None
    w = np.array(across, float)
    w /= np.linalg.norm(w)
    wide = width if callable(width) else (lambda u: np.full_like(u, width))

    def base(u, v):
        c = f(u) if f else pts[0] + (pts[1] - pts[0]) * u[..., None]
        p = c + w * ((v - 0.5) * wide(u))[..., None]
        if bow:
            d = f.derivative()(u) if f else np.broadcast_to(pts[1] - pts[0], c.shape)
            out = np.cross(d, w)
            out /= np.linalg.norm(out, axis=-1, keepdims=True) + 1e-9
            p = p + out * (bow * (1 - (2 * v - 1) ** 2))[..., None]
        return p
    return surface(name, base, us if us is not None else t, vs, tone, **kw)


def shard(name, root, tip, width, tone, out=(0, -1, 0), thick=0.05, belly=0.55, curl=0.0, us=3, vs=(0, 0.3, 0.68, 1), relief=None, blunt=0.05, ridge_at=0.5, **kw):
    """A pointed blade of glass, feather or leaf from root to tip: two faces meeting in a ridge."""
    a, b = np.array(root, float), np.array(tip, float)
    along = b - a
    o = np.array(out, float)
    o -= along * (o @ along) / (along @ along)
    o /= np.linalg.norm(o)
    side = np.cross(along, o)
    side /= np.linalg.norm(side)
    f = PchipInterpolator([0, belly * 0.5, belly, (1 + belly) / 2, 1], [0.62, 0.93, 1.0, 0.7, blunt])

    def base(u, v):
        s = u * 2 - 1
        rise = thick * np.interp(u, [0, ridge_at, 1], [0, 1, 0]) * (0.55 + 0.45 * f(v))
        p = a + along * v[..., None] + side * (s * f(v) * width / 2)[..., None]
        return p + o * (rise + curl * v * v)[..., None]
    return surface(name, base, us, list(vs), tone, relief=relief, thick=abs(thick) * 0.8, **kw)


def disc(name, at, out, radius, profile, tone, segs=12, up=(0, 0, 1), edge=None, rings=None, **kw):
    """A round fitting facing `out`. profile = [(share of the radius, height)] rim to centre;
    edge(angle in degrees, 0 = up) scales the rim, for scallops and fans."""
    o = np.array(out, float)
    o /= np.linalg.norm(o)
    w = np.array(up, float) - o * (np.array(up, float) @ o)
    w /= np.linalg.norm(w)
    side = np.cross(o, w)
    n = len(profile)
    r, h = (PchipInterpolator(np.linspace(0, 1, n), [q[k] for q in profile]) for k in (0, 1))
    stations = np.linspace(0, 1, segs + 1)

    def base(u, v):
        a = 2 * math.pi * u
        k = radius * r(v)
        if edge:
            k = k * np.interp(u, stations, edge(np.degrees(2 * math.pi * stations)))
        return np.array(at, float) + side * (np.sin(a) * k)[..., None] + w * (np.cos(a) * k)[..., None] + o * h(v)[..., None]
    return surface(name, base, stations, rings or n, tone, closed=True, rims=kw.pop("rims", ""), **kw)


def panel(name, at, rows, tone, us=5, bow=0.05, keel=0.0, low=None, high=None, lean=(0, 0), **kw):
    """A hanging or strapped plate facing front. rows = [(z, half width, y)] foot to top about `at`;
    bow curves it round, keel lifts its middle line; low/high(s) shape the foot and top, s = -1..1."""
    t = np.linspace(0, 1, len(rows))
    fz, fw, fy = (PchipInterpolator(t, [r[k] for r in rows]) for k in range(3))
    span = rows[-1][0] - rows[0][0]
    stations = np.linspace(0, 1, us) if isinstance(us, int) else np.asarray(us, float)
    line_of = lambda fn, u: np.interp(u, stations, fn(stations * 2 - 1) / span) if fn else 0.0

    def base(u, v):
        s = u * 2 - 1
        q = np.clip(line_of(low, u) * (1 - v) + (1 + line_of(high, u)) * v, -0.2, 1.2)
        k = np.clip(q, 0, 1)
        y = fy(k) - bow * (1 - s * s) - keel * (1 - np.abs(s))
        return np.stack([at[0] + s * fw(k) + lean[0] * (1 - q), at[1] + y, at[2] + rows[0][0] + q * span], -1)
    return surface(name, base, stations, kw.pop("vs", len(rows)), tone, **kw)


def roll(name, path, radius, tone, us=None, sides=6, relief=None, closed=False, **kw):
    """A rolled rim, cord or bar along a path."""
    pts = np.array(path, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    t /= t[-1]
    from scipy.interpolate import CubicSpline
    f = CubicSpline(t, pts, bc_type="periodic") if closed else PchipInterpolator(t, pts)
    d = f.derivative()
    rad = radius if callable(radius) else (lambda u: np.full_like(u, radius))
    hint = np.array([0.13, 0.21, 0.97]) if abs(pts[-1][2] - pts[0][2]) < 0.6 * np.abs(pts - pts[0]).max() else np.array([0.2, -0.95, 0.1])

    def base(u, v):  # u runs round, v along, so its "up" follows the path
        c, tangent = f(v), d(v)
        tangent = tangent / (np.linalg.norm(tangent, axis=-1, keepdims=True) + 1e-9)
        p = np.cross(tangent, np.broadcast_to(hint, tangent.shape))
        p /= np.linalg.norm(p, axis=-1, keepdims=True) + 1e-9
        q = np.cross(tangent, p)
        a = 2 * math.pi * u
        return c + (p * np.cos(a)[..., None] + q * np.sin(a)[..., None]) * rad(v)[..., None]
    return surface(name, base, sides + 1, us if us is not None else t, tone, relief=relief, closed=True, rims="", **kw)


def moved(parts, move):
    """Bends finished surfaces: move(xyz array) -> xyz array."""
    for s in _list([parts]):
        s.moves.append(move)
    return parts


def turned(parts, degrees, axis="z", about=(0, 0, 0)):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    m = {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]
    m, o = np.array(m), np.array(about, float)
    return moved(parts, lambda p: (p - o) @ m.T + o)


def shifted(parts, by):
    o = np.array(by, float)
    return moved(parts, lambda p: p + o)


# ---------------------------------------------------------------- building
def _normals(p):
    du, dv = np.gradient(p, axis=0), np.gradient(p, axis=1)
    n = np.cross(du, dv)
    size = np.linalg.norm(n, axis=-1, keepdims=True)
    n = n / np.maximum(size, 1e-12)
    bad = size[..., 0] < 1e-10
    if bad.any() and not bad.all():  # a pole: borrow the nearest good normal
        i = distance_transform_edt(bad, return_distances=False, return_indices=True)
        n = n[tuple(i)]
    return n


def _paint(surf: Surf):
    """The fine grid: normals, colour, roughness, metalness."""
    probe = surf.at(*np.meshgrid(np.linspace(0, 1, 60), np.linspace(0, 1, 60), indexing="ij"))
    wide = np.linalg.norm(np.diff(probe, axis=0), axis=-1).sum(0).max()
    tall = np.linalg.norm(np.diff(probe, axis=1), axis=-1).sum(1).max()
    nu, nv = (int(np.clip(k * FINE, FINE_MIN, FINE_MAX)) for k in (wide, tall))
    u, v = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    p = surf.at(u, v)
    run = np.concatenate([np.zeros((1, nv)), np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=-1), 0)])
    rise = np.concatenate([np.zeros((nu, 1)), np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=-1), 1)], 1)
    x = run - run[nu // 2]
    es = np.minimum(run, run[-1] - run) if not surf.closed else np.full_like(run, 9.0)
    ctx = Ctx(u, v, x, rise, es, rise, rise[:, -1:] - rise, p, wide, tall)
    h = surf.relief(ctx) if surf.relief else np.zeros_like(u)
    h = np.broadcast_to(h, u.shape).astype(float)
    n = _normals(p) * (-1 if surf.flip else 1)
    fine = _normals(p + n * h[..., None]) * (-1 if surf.flip else 1)

    # wear follows the drawn relief: what stands proud is rubbed bright, what lies low keeps its dirt
    step = (nu / max(wide, 1e-6), nv / max(tall, 1e-6))
    blur = lambda f, r: gaussian_filter(f, (r * step[0], r * step[1]), mode="nearest")
    proud = (h - blur(h, 0.018)) / 0.0055
    broad = (h - blur(h, 0.06)) / 0.016
    # noise in space where a piece closes on itself: unrolled, its two ends would meet in a hard line
    dome = float((run[-1] / max(run[-1].max(), 1e-6)).min()) < 0.4  # it narrows to a pole
    cloud = (lambda k, seed: noise3(p, k, seed)) if dome or surf.closed else (lambda k, seed: noise(ctx.x, ctx.y, k, seed))
    t = cloud(2.3, surf.seed) * 0.6 + cloud(6.1, surf.seed + 1) * 0.4
    grain = (noise(ctx.x * 1.5, ctx.y * 46, 1.0, surf.seed + 2) - 0.5) * smooth(0.35, 0.95, run[-1] / max(run[-1].max(), 1e-6))  # brushed the long way, polished out where a dome closes
    scuff = cloud(21, surf.seed + 4)
    rim = 1 - smooth(0.0, 0.03, ctx.e) if surf.rims and not surf.inside else 0 * h  # the edge of a pelt is not rubbed bright

    colour, rough, metal = np.zeros(u.shape + (3,)), np.zeros_like(u), np.zeros_like(u)
    for mask, tone in [(np.ones_like(u), surf.tone)] + (surf.layers(ctx, h) if surf.layers else []):
        base, light, dark = rgb(tone.base), rgb(tone.light), rgb(tone.dark)
        c = base * (1 + tone.mottle * 2 * (t - 0.5) + tone.streak * 2 * grain)[..., None]
        low = np.clip(-proud, 0, 1) * 0.8 + np.clip(-broad, 0, 1) * 0.5
        c = c + (dark - c) * np.clip(low * tone.hollow, 0, 0.92)[..., None]
        if tone.patina:
            settle = smooth(0.25, 0.75, low * 0.8 + (t - 0.45) * 1.1 + 0.25 * (scuff - 0.5)) * tone.patina_amount
            c = c + (rgb(tone.patina) - c) * settle[..., None]
        else:
            settle = 0 * u
        lit = np.clip(np.clip(proud, 0, 1.2) * 0.85 + rim * (0.45 + 0.5 * scuff), 0, 1) * tone.edge
        c = c + (light - c) * np.clip(lit, 0, 1)[..., None]
        r = tone.rough + 0.10 * (t - 0.5) + 0.06 * grain * (tone.streak > 0) + 0.22 * np.clip(low, 0, 1) - tone.shine * lit
        r = r + (0.8 - r) * settle
        m = tone.metal * (1 - 0.75 * settle)
        k = np.clip(np.broadcast_to(mask, u.shape), 0, 1)
        colour, rough, metal = colour + (c - colour) * k[..., None], rough + (r - rough) * k, metal + (m - metal) * k
    return dict(P=p, N=fine, C=np.clip(colour, 0, 1), R=np.clip(rough, 0.05, 1), M=np.clip(metal, 0, 1), wide=wide, tall=tall)


def _build(surf: Surf, fine):
    """The light mesh: verts, faces, uv (studs, unrolled) and each loop's (u, v, kind)."""
    U, V = np.meshgrid(surf.us, surf.vs, indexing="ij")
    p = surf.at(U, V)
    n = _normals(fine["P"]) * (-1 if surf.flip else 1)
    gu, gv = n.shape[0] - 1, n.shape[1] - 1
    nl = np.stack([map_coordinates(n[..., k], [U * gu, V * gv], order=1) for k in range(3)], -1)
    nu, nv = U.shape
    run = np.linalg.norm(np.diff(p, axis=0), axis=-1)
    x = np.concatenate([np.zeros((1, nv)), np.cumsum(run, 0)])
    x = x - np.array([np.interp(0.5, surf.us, x[:, j]) for j in range(nv)])
    middle = nu // 2
    y = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[middle], axis=0), axis=-1))])
    ylift = np.concatenate([np.zeros((nu, 1)), np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=-1), 1)], 1)
    y = 0.5 * (ylift + y[None]) if not surf.closed else np.broadcast_to(y, (nu, nv))
    verts, faces, uvs, looks = [], [], [], []

    def add(quad_pts, quad_uv, quad_uvw):
        keep = [0]
        for k in range(1, 4):
            if all(np.linalg.norm(quad_pts[k] - quad_pts[m]) > 1e-5 for m in keep):
                keep.append(k)
        return [quad_pts[k] for k in keep], [quad_uv[k] for k in keep], [quad_uvw[k] for k in keep]

    index = {}

    def vid(key, point):
        if key not in index:
            index[key] = len(verts)
            verts.append(point)
        return index[key]

    def quad(keys, pts, uv, look):
        ids, seen = [], []
        for k, q in enumerate(pts):
            if any(np.linalg.norm(q - pts[m]) < 2e-4 for m in seen):
                continue
            seen.append(k)
        if len(seen) < 3:
            return
        faces.append([vid(keys[k], pts[k]) for k in seen])
        uvs.extend(uv[k] for k in seen)
        looks.extend(look[k] for k in seen)

    turn = (lambda q: q[::-1]) if surf.flip else (lambda q: q)
    wrap = lambda i: 0 if surf.closed and i == nu - 1 else i
    for i in range(nu - 1):
        for j in range(nv - 1):
            q = turn([(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)])
            quad([("f", wrap(a), b) for a, b in q], [p[a, b] for a, b in q], [(x[a, b], y[a, b]) for a, b in q], [(surf.us[a], surf.vs[b], 0) for a, b in q])
            if surf.back:
                q = q[::-1]
                quad([("b", wrap(a), b) for a, b in q], [p[a, b] - nl[a, b] * surf.thick for a, b in q], [(200 - x[a, b] * 0.5, y[a, b] * 0.5) for a, b in q], [(surf.us[a], surf.vs[b], 1) for a, b in q])
    edges = {"b": [(i, 0) for i in range(nu)], "t": [(i, nv - 1) for i in reversed(range(nu))], "r": [(nu - 1, j) for j in range(nv)], "l": [(0, j) for j in reversed(range(nv))]}
    for e, (tag, loop) in enumerate(edges.items()):
        if tag not in surf.rims:
            continue
        at = 0.0
        for (a, b), (c, d) in zip(loop, loop[1:]):
            step = float(np.linalg.norm(p[c, d] - p[a, b]))
            if step < 2e-4:
                continue
            inner = lambda i, j: p[i, j] - nl[i, j] * surf.thick
            base = 400 + 40 * e
            q = turn([0, 1, 2, 3])
            pts = [inner(a, b), inner(c, d), p[c, d], p[a, b]]
            uv = [(at, base), (at + step, base), (at + step, base + surf.thick), (at, base + surf.thick)]
            lk = [(surf.us[a], surf.vs[b], 1), (surf.us[c], surf.vs[d], 1), (surf.us[c], surf.vs[d], 1), (surf.us[a], surf.vs[b], 1)]
            ks = [("i" + tag, wrap(a), b), ("i" + tag, wrap(c), d), ("o" + tag, wrap(c), d), ("o" + tag, wrap(a), b)]
            quad([ks[k] for k in q], [pts[k] for k in q], [uv[k] for k in q], [lk[k] for k in q])
            at += step
    return verts, faces, uvs, looks


_PAINT: dict[str, list] = {}
ROW = 0.62  # longest island, against the side of a square that holds all of them


def _fold(built, weights):
    """Cuts long islands along their columns. A band round the whole head is so long that it sets the scale of the sheet and leaves half of it empty."""
    def area(uv):
        a = np.array(uv)
        return 0.5 * abs(float(np.dot(a[:, 0], np.roll(a[:, 1], -1)) - np.dot(a[:, 1], np.roll(a[:, 0], -1))))

    total = 0.0
    for (_, faces, uvs, _), w in zip(built, weights):
        at = 0
        for f in faces:
            total += area(uvs[at:at + len(f)]) * w * w
            at += len(f)
    limit = ROW * math.sqrt(total)
    for (_, faces, uvs, looks), w in zip(built, weights):
        islands: dict = {}
        at = 0
        for f in faces:
            loops = range(at, at + len(f))
            at += len(f)
            x, y = uvs[loops[0]]
            islands.setdefault(("rim", round(y // 40)) if y > 390 else ("back",) if x > 100 else ("front",), []).append(loops)
        for kind, members in islands.items():
            xs = [uvs[k][0] for loops in members for k in loops]
            count = min(8, math.ceil((max(xs) - min(xs)) * w / limit))
            if count < 2:
                continue
            by = 0 if kind[0] != "rim" else None  # a rim runs along its own strip, a plate along its columns
            along = (lambda k: looks[k][0]) if by == 0 else (lambda k: uvs[k][0])
            lo, hi = min(along(k) for ls in members for k in ls), max(along(k) for ls in members for k in ls)
            pieces: dict = {}
            for loops in members:
                middle = sum(along(k) for k in loops) / len(loops)
                pieces.setdefault(min(count - 1, int((middle - lo) / (hi - lo) * count)), []).extend(loops)
            for n, loops in pieces.items():
                rows: dict = {}
                for k in loops:
                    rows.setdefault(round(looks[k][1], 5) if by == 0 else 0, []).append(uvs[k][0])
                for k in loops:
                    row = rows[round(looks[k][1], 5) if by == 0 else 0]
                    mid = 0.5 * (min(row) + max(row))
                    uvs[k] = (uvs[k][0] - mid + (200 if kind[0] == "back" else 0), uvs[k][1] + 700 + 60 * n + (0 if by == 0 else 500))


def finish(name: str, parts: list, size=(1, 1, 1)):
    """One mesh with one UV layout. `size` = the reference body part in studs; bake() divides by it."""
    surfs = _list(parts)
    if not surfs:
        raise ValueError(f"{name}: nothing to build")
    verts, faces, uvs, looks, owner, slot = [], [], [], [], [], []
    families = []
    fines = [{**_paint(s), "inside": s.inside} for s in surfs]
    built = [_build(s, fine) for s, fine in zip(surfs, fines)]
    _fold(built, [s.weight for s in surfs])
    for k, s in enumerate(surfs):
        vv, ff, uu, ll = built[k]
        shift = len(verts)
        verts += vv
        faces += [[i + shift for i in f] for f in ff]
        uvs += [(a * s.weight + 1000 * k, b * s.weight) for a, b in uu]
        looks += ll
        owner += [k] * len(ff)
        if s.tone.family not in families:
            families.append(s.tone.family)
        slot += [families.index(s.tone.family)] * len(ff)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(map(float, v)) for v in verts], [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", np.array(uvs, np.float32).ravel())
    for family in families:
        mat = bpy.data.materials.get(family + "+plate") or bpy.data.materials.new(family + "+plate")
        mat.use_nodes = True
        mesh.materials.append(mat)
    mesh.polygons.foreach_set("material_index", np.array(slot, np.int32))
    mesh.attributes.new("look", "FLOAT_VECTOR", "CORNER").data.foreach_set("vector", np.array(looks, np.float32).ravel())
    mesh.attributes.new("owner", "INT", "FACE").data.foreach_set("value", np.array(owner, np.int32))
    mesh.polygons.foreach_set("use_smooth", np.ones(len(faces), bool))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=0.006,
                             shape_method="AABB" if len(surfs) < 4 else "CONCAVE")  # two or three islands take 20 s to fit by outline, for a tenth more texture
    bpy.ops.object.mode_set(mode="OBJECT")
    mods = obj.modifiers.new("Tri", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=mods.name)
    obj["plate_size"] = list(size)
    _PAINT[obj.name] = fines
    obj["paint"] = obj.name
    return obj


def _ao(obj, size: int) -> np.ndarray:
    """Contact shade between the parts, on the light mesh."""
    scene = bpy.context.scene
    image = bpy.data.images.new("AO", size, size, alpha=False, float_buffer=True)
    for slot in obj.material_slots:
        nt = slot.material.node_tree
        node = nt.nodes.get("AOTarget") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "AOTarget"
        node.image = image
        nt.nodes.active = node
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    before = scene.cycles.samples, world.light_settings.distance
    scene.cycles.samples, world.light_settings.distance = AO_SAMPLES, AO_REACH
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.bake(type="AO", margin=4)
    px = np.array(image.pixels[:], np.float32).reshape(size, size, 4)[::-1, :, 0]
    scene.cycles.samples, world.light_settings.distance = before
    bpy.data.images.remove(image)
    return gaussian_filter(px, 0.8)


def bake(obj, out: Path, size: int = 512) -> dict[str, Path]:
    """Paints Color, Roughness, Metalness and Normal by looking every texel up on its surface."""
    out.mkdir(parents=True, exist_ok=True)
    fines = _PAINT.pop(obj["paint"])
    mesh = obj.data
    mesh.calc_tangents(uvmap="UVMap")
    loops = len(mesh.loops)
    get = lambda owner, attr, width: (lambda a: (owner.foreach_get(attr, a), a.reshape(-1, width))[1])(np.empty(loops * width, np.float32))
    tangent, normal, sign = get(mesh.loops, "tangent", 3), get(mesh.loops, "normal", 3), get(mesh.loops, "bitangent_sign", 1)
    uv = get(mesh.uv_layers.active.data, "uv", 2).astype(float)
    look = get(mesh.attributes["look"].data, "vector", 3).astype(float)
    owner = np.empty(len(mesh.polygons), np.int32)
    mesh.attributes["owner"].data.foreach_get("value", owner)
    big = size * SUPER
    colour, rm, nm = np.zeros((big, big, 3), np.float32), np.zeros((big, big, 2), np.float32), np.zeros((big, big, 3), np.float32)
    done, lit = np.zeros((big, big), bool), np.zeros((big, big), np.float32)
    for f in range(len(mesh.polygons)):
        ids = [3 * f, 3 * f + 1, 3 * f + 2]
        t = uv[ids] * big
        lo, hi = np.floor(t.min(0) - 1).astype(int), np.ceil(t.max(0) + 1).astype(int)
        lo, hi = np.maximum(lo, 0), np.minimum(hi, big)
        if (hi <= lo).any():
            continue
        px, py = np.meshgrid(np.arange(lo[0], hi[0]) + 0.5, np.arange(lo[1], hi[1]) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = t
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        w1 = ((px - ax) * (cy - ay) - (cx - ax) * (py - ay)) / area
        w2 = ((bx - ax) * (py - ay) - (px - ax) * (by - ay)) / area
        w = np.stack([1 - w1 - w2, w1, w2], -1)
        slack = 0.75 * max(np.linalg.norm(t[1] - t[0]), np.linalg.norm(t[2] - t[0]), np.linalg.norm(t[2] - t[1])) / abs(area)
        hit = w.min(-1) >= -slack
        if not hit.any():
            continue
        w = np.clip(w[hit], 0, 1)
        w /= w.sum(-1, keepdims=True)
        rows, cols = big - 1 - (np.floor(py[hit]).astype(int)), np.floor(px[hit]).astype(int)
        lk = w @ look[ids]
        fine = fines[owner[f]]
        gu, gv = fine["R"].shape[0] - 1, fine["R"].shape[1] - 1
        where = [np.clip(lk[:, 0], 0, 1) * gu, np.clip(lk[:, 1], 0, 1) * gv]
        pick = lambda a: map_coordinates(a, where, order=1)
        colour[rows, cols] = np.stack([pick(fine["C"][..., k]) for k in range(3)], -1)
        rm[rows, cols] = np.stack([pick(fine["R"]), pick(fine["M"])], -1)
        if look[ids, 2].max() > 0.5:  # the cut edge and the back: the plain plate, a little darker
            nm[rows, cols] = (0, 0, 1)
            if look[ids, 2].min() > 0.5:
                colour[rows, cols] *= 0.82 + fine["inside"]
                lit[rows, cols] = fine["inside"]
        else:
            hi_n = np.stack([pick(fine["N"][..., k]) for k in range(3)], -1)
            n = w @ normal[ids]
            n /= np.linalg.norm(n, axis=-1, keepdims=True)
            tg = w @ tangent[ids]
            tg -= n * (tg * n).sum(-1, keepdims=True)
            tg /= np.linalg.norm(tg, axis=-1, keepdims=True) + 1e-9
            bt = np.cross(n, tg) * sign[ids[0], 0]
            local = np.stack([(hi_n * tg).sum(-1), (hi_n * bt).sum(-1), (hi_n * n).sum(-1)], -1)
            local[:, 2] = np.maximum(local[:, 2], 0.15)
            nm[rows, cols] = local / np.linalg.norm(local, axis=-1, keepdims=True)
        done[rows, cols] = True
    mesh.free_tangents()
    shade = _ao(obj, size)
    shade = np.asarray(Image.fromarray(shade).resize((big, big), Image.BILINEAR))
    shade = np.maximum(shade, lit)
    colour *= (1 - AO_DEPTH * (1 - np.clip(shade, 0, 1)))[..., None]
    far, near = distance_transform_edt(~done, return_indices=True)
    colour, rm, nm = colour[tuple(near)], rm[tuple(near)], nm[tuple(near)]
    shrink = lambda a: a.reshape(size, SUPER, size, SUPER, -1).mean((1, 3))
    nm = shrink(nm)
    nm /= np.linalg.norm(nm, axis=-1, keepdims=True) + 1e-9
    colour, rm = shrink(colour), shrink(rm)
    images = {"Color": colour, "Roughness": np.repeat(rm[..., :1], 3, -1), "Metalness": np.repeat(rm[..., 1:], 3, -1), "Normal": nm * 0.5 + 0.5}
    paths = {}
    for channel, a in images.items():
        paths[channel] = out / f"{obj.name}_{channel}.png"
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(paths[channel])
    unit = np.array(obj["plate_size"], float)  # back to unit space, as ItemModels.wear stretches it onto the body part
    co = np.empty(len(mesh.vertices) * 3, np.float32)
    mesh.vertices.foreach_get("co", co)
    mesh.vertices.foreach_set("co", (co.reshape(-1, 3) / unit).astype(np.float32).ravel())
    for attr in ("look", "owner"):
        mesh.attributes.remove(mesh.attributes[attr])
    mesh.update()
    return paths
