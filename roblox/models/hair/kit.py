"""Hair modelling kit: the head, points on it, and the plain shapes every hairstyle starts from.

Purpose: the ground layer under strands.py and panels.py. Dependencies: numpy.
API: at, on, top, bend, surface, normal, direction, clear, spline, smooth, LINE, SHARP;
Hair(name) with add, cap, line_pol, rope, blob, ring, rings, r, tris, pivot, part.

Space: studs around the centre of a 1.2-stud head, Blender axes (x right, -y the face, z up).
Azimuth 0 is the face, 90 the character's side at +x, 180 the back of the head. Polar 0 is the top.
Channels (one mesh each): Hair (dyed), Stubble (shaved sides, dye mixed with skin), Tie (band, bead, pin),
Swing (hangs from a tie and sways; dyed like Hair, its pivot is Hair.pivot).
Vertex colours hold the root-to-tip shade, multiplied by the dye in Roblox.
"""
from __future__ import annotations

import math
import zlib

import numpy as np

HEAD_R = 0.6  # half the head's width, depth and height
HEAD_N = 3.6  # roundness of the head's top and bottom edges (superellipse power)
SHOULDER_Z = -0.6  # top of the torso
TORSO = (1.0, 0.5)  # half width and half depth of the torso
SHARP = 76  # degrees: edges sharper than this stay hard, in the previews and in the game
CHANNELS = ("Hair", "Stubble", "Tie", "Swing")

# Hairline: height on the head at each azimuth. The ears of the elder peoples root at 90 degrees, z -0.2 to 0.2.
LINE = {
    "soft": [(0, .40), (25, .39), (46, .34), (60, .16), (72, .0), (84, .0), (100, -.06), (120, -.3), (150, -.44), (180, -.46)],
    "parted": [(0, .535), (10, .49), (22, .43), (36, .35), (48, .26), (60, .13), (72, .0), (84, .0), (100, -.06), (120, -.3), (150, -.44), (180, -.46)],
    "peak": [(0, .30), (14, .40), (32, .45), (50, .36), (62, .12), (74, -.06), (86, .02), (100, .0), (118, -.28), (150, -.44), (180, -.46)],
    "high": [(0, .49), (25, .50), (45, .47), (60, .28), (74, .02), (86, .06), (100, .04), (118, -.24), (150, -.42), (180, -.44)],
    "top": [(0, .41), (25, .41), (45, .43), (60, .45), (90, .46), (120, .44), (150, .40), (180, .36)],
    "band": [(0, .41), (12, .43), (24, .505), (45, .56), (90, .575), (135, .55), (155, .45), (168, -.1), (180, -.44)],
    "tonsure": [(0, .34), (25, .34), (48, .30), (62, .12), (74, -.06), (86, .02), (100, .0), (118, -.28), (150, -.42), (180, -.44)],
}


def smooth(a: float, b: float, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rho_at(z: float) -> float:
    return HEAD_R * max(0.0, 1 - min(1, abs(z) / HEAD_R) ** HEAD_N) ** (1 / HEAD_N)


def direction(az: float, pol: float) -> np.ndarray:
    a, p = math.radians(az), math.radians(pol)
    return np.array([math.sin(a) * math.sin(p), -math.cos(a) * math.sin(p), math.cos(p)])


def normal(p: np.ndarray) -> np.ndarray:
    """Outward direction of the head surface near p; below the jaw it turns level."""
    x, y, z = p
    z = max(z, -0.35)
    rho = math.hypot(x, y) + 1e-9
    k = max(rho, abs(z), 1e-6)
    g = (rho / k) ** (HEAD_N - 1)
    n = np.array([x / rho * g, y / rho * g, math.copysign((abs(z) / k) ** (HEAD_N - 1), z)])
    return n / np.linalg.norm(n)


def surface(d: np.ndarray, h: float = 0.0) -> np.ndarray:
    d = np.asarray(d, float)
    rho = math.hypot(d[0], d[1])
    s = HEAD_R * (rho ** HEAD_N + abs(d[2]) ** HEAD_N) ** (-1 / HEAD_N)
    p = d * s
    return p + normal(p) * h


def on(az: float, pol: float, h: float = 0.0) -> np.ndarray:
    return surface(direction(az, pol), h)


def at(az: float, z: float, h: float = 0.0) -> np.ndarray:
    """Point on the head at a height, h studs off the surface."""
    a, r = math.radians(az), rho_at(z)
    p = np.array([math.sin(a) * r, -math.cos(a) * r, z])
    return p + normal(p) * h


def top(x: float, y: float, h: float = 0.0) -> np.ndarray:
    """Point on the upper head straight above (x, y), h studs off the surface."""
    rho = math.hypot(x, y)
    if rho > .597:
        x, y, rho = x * .597 / rho, y * .597 / rho, .597
    p = np.array([x, y, rho_at(rho)])
    return raised(p, h) if h > 0 else p + normal(p) * h


def raised(p: np.ndarray, h: float) -> np.ndarray:
    """A surface point lifted h studs: along the surface at first, then straight up, so tall hair stands instead of ballooning."""
    return p + normal(p) * min(h, .06) + np.array([0, -.12, 1.0]) * max(0.0, h - .06)


def bend(d0, td, s: float, h: float) -> np.ndarray:
    """Point at share s of a combed path over the scalp from direction d0 to td; it climbs over the crown when they oppose."""
    k = .55 * max(0.0, 1 - float(np.dot(d0, td)))
    d = (1 - s) ** 2 * d0 + 2 * s * (1 - s) * (np.array([0, 0, k]) + .5 * (d0 + td)) + s * s * td
    return surface(d / (np.linalg.norm(d) + 1e-9), h)


def clear(p: np.ndarray, h: float) -> np.ndarray:
    """Push a point out of the head to at least h above its surface."""
    if p[2] < -HEAD_R:
        return p
    rho = math.hypot(p[0], p[1])
    f = ((rho / HEAD_R) ** HEAD_N + (abs(p[2]) / HEAD_R) ** HEAD_N) ** (1 / HEAD_N)
    if f > 1 + 2.2 * max(h, 0):
        return p
    s = p / max(f, 1e-6)
    d = float(np.dot(p - s, normal(s)))
    return p if d >= h else s + normal(s) * h


def off_body(p: np.ndarray) -> np.ndarray:
    """Hair that would sink into the torso or arms lies on the nearest face of them (top, front or back)."""
    x, y, z = p
    if abs(x) > 1.98 or abs(y) > .52 or z > -.59:
        return p
    if -.59 - z < .52 - abs(y):
        return np.array([x, y, -.59])
    return np.array([x, math.copysign(.52, y or 1), z])


def spline(points, n: int) -> np.ndarray:
    """Catmull-Rom through the control points, n samples spaced evenly by length."""
    P = np.array(points, float)
    if len(P) == 2:
        dense = P[0] + (P[1] - P[0]) * np.linspace(0, 1, 40)[:, None]
    else:
        Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
        out = []
        for i in range(1, len(Q) - 2):
            t = np.linspace(0, 1, 14, endpoint=i == len(Q) - 3)[:, None]
            a, b, c, d = Q[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
        dense = np.vstack(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(dense, axis=0), axis=1))])
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, dense[:, k]) for k in range(3)], 1)


# Cross-sections in (side, out) units. Two crests and a groove read as strands without a texture.
SECTIONS = {
    "clump": [(-1, 0), (-.62, .78), (-.18, .5), (.28, 1), (.7, .6), (1, 0), (0, -.45)],
    "blade": [(-1, 0), (-.3, .85), (.35, .7), (1, 0), (0, -.45)],
    "thin": [(-1, 0), (.1, 1), (1, 0), (0, -.5)],
    "round": [(-1, 0), (-.5, .87), (.5, .87), (1, 0), (.5, -.87), (-.5, -.87)],
}


class Hair:
    def __init__(self, name: str, detail: float = 1.0):
        self.name = name
        self.detail = detail  # share of the rings along each lock, loc and coil that is kept (styles.build lowers it)
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))
        self.v = {c: [] for c in CHANNELS}
        self.f = {c: [] for c in CHANNELS}
        self.c = {c: [] for c in CHANNELS}
        self.part = 0.0  # azimuth of the parting: shifts the middle of the hairline, not the temples
        self.pivot = None  # where the Swing mesh hangs from

    # ---- raw meshes -------------------------------------------------------------------------
    def add(self, verts, faces, shades, channel="Hair"):
        base = len(self.v[channel])
        self.v[channel].extend(off_body(np.asarray(v, float)).tolist() for v in verts)
        self.f[channel].extend([tuple(i + base for i in f) for f in faces])
        self.c[channel].extend([float(np.clip(s, 0, 1)) for s in shades])

    def tris(self, channel=None) -> int:
        chans = [channel] if channel else CHANNELS
        return sum(len(f) - 2 for c in chans for f in self.f[c])

    def fold(self, az: float) -> float:
        """Degrees from the middle of the hairline, 0 to 180."""
        a = (az + 180) % 360 - 180
        return abs(a - self.part * max(0.0, 1 - abs(a) / 70))

    def rings(self, n: int, least: int = 4) -> int:
        return min(n, max(least, round(n * self.detail)))

    def r(self, a: float, b: float) -> float:
        return float(self.rng.uniform(a, b))

    # ---- scalp ------------------------------------------------------------------------------
    def cap(self, line="soft", h=0.035, channel="Hair", segs=36, rings=6, shade=(.84, .8), hole=None, inset=0.0):
        """A shell over the scalp down to the hairline. hole = polar angle of a bare crown."""
        keys = LINE[line] if isinstance(line, str) else line
        az_k, z_k = [k[0] for k in keys], [k[1] for k in keys]
        verts, faces, shades = [], [], []
        first = hole or 0
        if not hole:
            verts.append(surface(direction(0, 0), h(0, 0, HEAD_R) if callable(h) else h))
            shades.append(shade[1])
        for r in range(rings + 1):
            for s in range(segs):
                az = 360 * s / segs
                fold = self.fold(az)
                z = float(np.interp(fold, az_k, z_k))
                pol = math.degrees(math.atan2(rho_at(z), z)) - inset
                last = r == rings
                t = min(1.0, (r + (0 if hole else 1)) / (rings - (0 if hole else 0)))
                if hole:
                    t = r / rings
                k = first + (pol - first) * (t if not last else 1.0)
                edge = last or (hole and r == 0)
                q = surface(direction(az, k), 0)
                verts.append(raised(q, h(q[0], q[1], q[2])) if callable(h) and not edge else q + normal(q) * (-0.012 if edge else h * (1 - .25 * t)))
                shades.append(shade[1] + (shade[0] - shade[1]) * t)
        off = 0 if hole else 1
        if not hole:
            faces += [(0, 1 + s, 1 + (s + 1) % segs) for s in range(segs)]
        for r in range(rings):
            for s in range(segs):
                a, b = off + r * segs + s, off + r * segs + (s + 1) % segs
                faces.append((a, a + segs, b + segs, b))
        self.add(verts, faces, shades, channel)

    # ---- a lock ------------------------------------------------------------------------------
    def line_pol(self, az, line="soft"):
        keys = LINE[line] if isinstance(line, str) else line
        fold = self.fold(az)
        z = float(np.interp(fold, [k[0] for k in keys], [k[1] for k in keys]))
        return math.degrees(math.atan2(rho_at(z), z))

    # ---- locs, coils, afro -------------------------------------------------------------------
    def rope(self, points, r0, r1, n=8, sides=5, knobs=.12, channel="Hair", shade=(.62, .95, .85), push=True, twist=0.0):
        """A loc, twist or thin braid: a knotted tube with a blunt end."""
        n, sides = self.rings(n), self.rings(sides)
        P = spline(points, n)
        if push:
            P = np.array([clear(p, r0 * .7) for p in P])
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        verts, faces, shades = [], [], []
        ref = np.array([.3, .9, .2])
        tone = self.r(-.06, .06)
        for i in range(n):
            s = i / (n - 1)
            a = np.cross(T[i], ref)
            a /= np.linalg.norm(a) + 1e-9
            b = np.cross(T[i], a)
            r = (r0 + (r1 - r0) * s) * (1 + (knobs if i % 2 else -knobs))
            for j in range(sides):
                an = 2 * math.pi * (j / sides) + twist * s
                verts.append(P[i] + (a * math.cos(an) + b * math.sin(an)) * r)
                shades.append(shade[0] + (shade[1] - shade[0]) * float(smooth(0, .3, s)) + (shade[2] - shade[1]) * float(smooth(.6, 1, s)) + tone + (.04 if i % 2 else -.08))
        for i in range(n - 1):
            for j in range(sides):
                x, y = i * sides + j, i * sides + (j + 1) % sides
                faces.append((x, x + sides, y + sides, y))
        verts.append(P[-1] + T[-1] * r1 * .8)
        shades.append(shade[2] + tone)
        e, i = len(verts) - 1, (n - 1) * sides
        faces += [(i + j, e, i + (j + 1) % sides) for j in range(sides)]
        self.add(verts, faces, shades, channel)

    def blob(self, centre, size, bumps=.08, rows=9, segs=16, freq=5.0, channel="Hair", shade=(.62, 1), cut=None):
        """A lumpy ball of tight curls. cut(p) may move a point (to open the face)."""
        c, size = np.asarray(centre, float), np.asarray(size, float) * np.ones(3)
        ph = self.rng.uniform(0, 6.28, 6)
        verts, faces, shades = [], [], []
        for r in range(rows + 1):
            pol = math.pi * r / rows
            for s in range(1 if r in (0, rows) else segs):
                az = 2 * math.pi * (s + .5 * (r % 2)) / segs
                d = np.array([math.sin(pol) * math.cos(az), math.sin(pol) * math.sin(az), math.cos(pol)])
                k = 1 if (r + s) % 2 else -1
                b = bumps * (.6 * k + .5 * math.sin(freq * d[0] + ph[0]) * math.sin(freq * d[1] + ph[1]) + .4 * math.sin(freq * d[2] + ph[2]))
                p = c + d * size * (1 + b)
                verts.append(cut(p) if cut else p)
                shades.append(shade[0] + (shade[1] - shade[0]) * (.5 + .3 * d[2] + 1.6 * b))
        def idx(r, s):
            return 0 if r == 0 else 1 + (rows - 1) * segs if r == rows else 1 + (r - 1) * segs + s % segs
        for r in range(rows):
            for s in range(segs):
                o = r % 2
                a, b = idx(r, s), idx(r, s + 1)
                c1, d1 = idx(r + 1, s + (1 if o else 0)), idx(r + 1, s + (0 if o else -1))
                if r == 0:
                    faces.append((0, idx(1, s), idx(1, s + 1)))
                elif r == rows - 1:
                    faces.append((a, idx(rows, 0), b))
                else:
                    faces += [(a, d1, c1), (a, c1, b)]
        self.add(verts, faces, shades, channel)

    # ---- buns and ties -----------------------------------------------------------------------
    def ring(self, centre, axis, r, h, sides=8, channel="Tie", bulge=.18):
        """A band around a tail or a braid."""
        c, ax = np.asarray(centre, float), np.asarray(axis, float)
        ax = ax / (np.linalg.norm(ax) + 1e-9)
        u = np.cross(ax, [1.0, .1, 0] if abs(ax[0]) < .8 else [0, 1.0, .1])
        u /= np.linalg.norm(u)
        w = np.cross(ax, u)
        verts, faces, shades = [], [], []
        for lv, k in ((-.5, .9), (-.28, 1 + bulge), (.28, 1 + bulge), (.5, .9)):
            for j in range(sides):
                a = 2 * math.pi * j / sides
                verts.append(c + ax * lv * h + (u * math.cos(a) + w * math.sin(a)) * r * k)
                shades.append(.75 if abs(lv) > .4 else 1)
        for i in range(3):
            for j in range(sides):
                a, b = i * sides + j, i * sides + (j + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        faces += [tuple(reversed(range(sides))), tuple(range(3 * sides, 4 * sides))]
        self.add(verts, faces, shades, channel)
