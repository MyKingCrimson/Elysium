"""Hair modelling kit: clumped locks, caps, braids, buns, coils and locs on the standard Roblox head.

Purpose: the shared building blocks of every hairstyle in styles.py. Dependencies: numpy.
API: Hair(name) with cap, lock, path, grow, scatter, drape, fringe, gather, tail, braid, rope, bun, coil, blob, tie, ring.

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
    def lock(self, points, width, thick=None, n=7, section="clump", root=.55, belly=.35, tip=0.0, h=0.015,
             shade=(.62, 1.0, .9), channel="Hair", roll=0.0, face=None, push=True):
        """A tapered clump swept along points (studs). root/tip = share of the width at the ends, belly = where it is widest."""
        n = self.rings(n)
        P = spline(points, n)
        if push:
            P = np.array([clear(p, h) for p in P])
        thick = width * .42 if thick is None else thick
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        sec = SECTIONS[section]
        flip = -1 if self.rng.random() < .5 else 1
        k = len(sec)
        tone = self.r(-.07, .07)
        verts, faces, shades = [], [], []
        closed = tip <= 0
        last = None
        for i in range(n):
            s = i / (n - 1)
            if s < belly:
                w = root + (1 - root) * math.sin(math.pi / 2 * s / belly)
            else:
                w = tip + (1 - tip) * math.cos(math.pi / 2 * (s - belly) / (1 - belly)) ** .8
            nrm = np.asarray(face, float) if face is not None else normal(P[i])
            side = np.cross(T[i], nrm)
            ln = np.linalg.norm(side)
            side = side / ln if ln > .15 or last is None else last
            if last is not None and np.dot(side, last) < 0:
                side = -side
            if last is not None:
                side = side + last * .6
                side /= np.linalg.norm(side)
            last = side
            out = np.cross(side, T[i])
            a = math.radians(roll * s)
            sd, ot = side * math.cos(a) + out * math.sin(a), out * math.cos(a) - side * math.sin(a)
            base = shade[0] + (shade[1] - shade[0]) * float(smooth(0, .45, s)) + (shade[2] - shade[1]) * float(smooth(.55, 1, s))
            if closed and i == n - 1:
                verts.append(P[i])
                shades.append(base + tone)
                break
            for x, y in sec:
                verts.append(P[i] + sd * x * flip * width * w * .5 + ot * y * thick * (.35 + .65 * w))
                shades.append(base + tone + (.05 if y > .7 else -.16 if y <= 0 else -.05))
        rings = n - 1 if closed else n
        for i in range(rings - 1):
            for j in range(k):
                a, b = i * k + j, i * k + (j + 1) % k
                faces.append((a, b, b + k, a + k) if flip > 0 else (a, a + k, b + k, b))
        faces.append(tuple(reversed(range(k))) if flip > 0 else tuple(range(k)))
        if closed:
            t, i = len(verts) - 1, (rings - 1) * k
            for j in range(k):
                a, b = i + j, i + (j + 1) % k
                faces.append((a, b, t) if flip > 0 else (a, t, b))
        else:
            i = (rings - 1) * k
            faces.append(tuple(range(i, i + k)) if flip > 0 else tuple(reversed(range(i, i + k))))
        self.add(verts, faces, shades, channel)
        return P

    def grow(self, az, pol, flow, length, lift=(.02, .06), n=5, h=.02, steps=10):
        """Points of a lock that leaves the scalp at (az, pol) and follows flow(p, s) for length studs."""
        p = on(az, pol, lift[0])
        pts = [p]
        for i in range(steps):
            s = (i + 1) / steps
            d = np.asarray(flow(p, s), float)
            d = d / (np.linalg.norm(d) + 1e-9)
            p = clear(p + d * length / steps, lift[0] + (lift[1] - lift[0]) * s)
            pts.append(p)
        return pts[::2] if steps >= 8 else pts

    def scalp(self, count, line="soft", inset=6, pol_min=0, jitter=.35):
        """Evenly spread root angles (az, pol) inside a hairline, crown first."""
        keys = LINE[line] if isinstance(line, str) else line
        out, total = [], 0
        n = count
        while total < count:
            out = []
            for i in range(n):
                z = 1 - (i + .5) / n * 1.75
                if z < -1:
                    break
                pol = math.degrees(math.acos(z))
                az = (i * 137.508) % 360
                fold = min(az, 360 - az)
                zl = float(np.interp(fold, [k[0] for k in keys], [k[1] for k in keys]))
                lim = math.degrees(math.atan2(rho_at(zl), zl)) - inset
                if pol_min <= pol <= lim:
                    out.append((az + self.r(-1, 1) * jitter * 12, max(0, pol + self.r(-1, 1) * jitter * 6)))
            total = len(out)
            n += 1
        return out

    def line_pol(self, az, line="soft"):
        keys = LINE[line] if isinstance(line, str) else line
        fold = self.fold(az)
        z = float(np.interp(fold, [k[0] for k in keys], [k[1] for k in keys]))
        return math.degrees(math.atan2(rho_at(z), z))

    def tier(self, azs, pol0, pol1, width, h=(.02, .035), line="soft", over=4, twist=0.0, thick=None, n=5, lift=0.0, **kw):
        """A ring of combed locks from polar pol0 down to pol1 (or the hairline, whichever is higher), overlapping the next."""
        for az in azs:
            a0 = az + self.r(-3, 3)
            p1 = min(pol1 + self.r(-5, 5), self.line_pol(az, line) + over)
            if p1 - pol0 < 24:
                continue
            pts = []
            for i in range(5):
                s = i / 4
                hh = h[0] + (h[1] - h[0]) * s + lift * math.sin(math.pi * s)
                pts.append(on(a0 + twist * s, pol0 + (p1 - pol0) * s, hh))
            self.lock(pts, width * self.r(.88, 1.12), width * .22 if thick is None else thick, n=n, h=.0, **kw)

    def curls(self, points, size, channel="Hair", jitter=.22, shade=(.5, 1.0), flat=False):
        """Knots of tight curl, 15 faces each, set over a filled shape. flat = the shape is a cylinder with a level top."""
        for p in points:
            p = np.asarray(p, float)
            r = size * self.r(1 - jitter, 1 + jitter)
            p = p + np.array([self.r(-1, 1), self.r(-1, 1), self.r(-1, 1)]) * size * .22
            nr = np.array([0, 0, 1.0]) if flat and p[2] > .9 else p * [1, 1, 0] / (np.linalg.norm(p[:2]) + 1e-9) if flat else normal(p)
            u = np.cross(nr, [self.r(-1, 1), self.r(-1, 1), self.r(-1, 1)])
            u /= np.linalg.norm(u) + 1e-9
            w = np.cross(nr, u)
            verts, faces, shades = [p + nr * r * .55], [], [shade[1]]
            tone = self.r(-.10, .08)
            for lv, rad, hh, tw in ((0, .62, .42, 0), (1, 1.12, -.35, .5)):
                for j in range(5):
                    a = 2 * math.pi * (j + tw) / 5 + self.r(-.15, .15)
                    k = rad * self.r(.8, 1.18)
                    verts.append(p + nr * r * hh + (u * math.cos(a) + w * math.sin(a)) * r * k)
                    shades.append((shade[1] * .95, shade[0])[lv] + tone)
            for j in range(5):
                m = (j + 1) % 5
                faces += [(0, 1 + j, 1 + m), (1 + j, 6 + j, 1 + m), (1 + m, 6 + j, 6 + m)]
            self.add(verts, faces, shades, channel)

    # ---- hanging hair -----------------------------------------------------------------------
    def hang(self, az, z0, z1, h, flare=0.0, wave=(0, 1, 0), steps=5, gap=.1, over=None):
        """Points falling from the side of the head: over the back, or over the chest in front."""
        pts = []
        a = math.radians(az)
        front = math.cos(a) > 0 if over is None else over == "front"
        for i in range(steps + 1):
            z = z0 + (z1 - z0) * i / steps
            r = HEAD_R + h + flare * max(0, -z)
            swing = wave[0] * math.sin(2 * math.pi * (wave[1] * i / steps + wave[2]))
            aa = a + swing / r
            x, y = math.sin(aa) * r, -math.cos(aa) * r
            t = float(smooth(-.2, SHOULDER_Z + .02, z)) if z1 < SHOULDER_Z - .04 else 0.0
            want = TORSO[1] + (.08 + h * .5 if front else gap + h)
            y = y + ((-max(want, -y) if front else max(want, y)) - y) * t
            pts.append(np.array([x, y, z]))
        return pts

    def drape(self, az, z1, width, root=None, h=.05, flare=0.0, wave=(0, 1, 0), n=8, thick=None, via=62, lift=.0, **kw):
        """A long lock from a root point on top, over the head at az, hanging to height z1."""
        side = 1 if math.sin(math.radians(az)) >= 0 else -1
        root = root if root is not None else on(side * 60, 12, h)
        pts = [root, on(az, via, h + lift), at(az, .12, h + lift * .6)]
        pts += self.hang(az, -.12, z1, h, flare, wave, steps=max(2, int((-.12 - z1) / .22)))
        return self.lock(pts, width, thick, n=n, **kw)

    def fringe(self, azs, z1, width, root_pol=22, h=.05, sweep=0.0, n=5, root_az=None, uneven=.05, **kw):
        for i, az in enumerate(azs):
            z = (z1(az) if callable(z1) else z1) + self.r(-uneven, uneven)
            ra = root_az(az) if root_az else az * 1.15
            pts = [on(ra, root_pol, h), on(az * .6 + ra * .4, 47, h + .035), at(az + sweep * .5, .40, h + .025), at(az + sweep, z, h * .8)]
            self.lock(pts, width * self.r(.88, 1.1), n=n, h=.02, **kw)

    # ---- pulled back hair ---------------------------------------------------------------------
    def gather(self, target, azs, line="soft", width=.3, h=.05, n=7, roots=(), **kw):
        """Locks combed over the scalp from the hairline (azs) or a parting (roots: az, pol) to a tie point."""
        keys = LINE[line] if isinstance(line, str) else line
        t = np.asarray(target, float)
        td = t / np.linalg.norm(t)
        starts = []
        for az in azs:
            fold = min(az % 360, 360 - az % 360)
            z = float(np.interp(fold, [k[0] for k in keys], [k[1] for k in keys]))
            starts.append((at(az, z - .02, -.012), width))
        starts += [(on(a, p, -.01), width * 1.1) for a, p in roots]
        for p0, w in starts:
            d0 = p0 / np.linalg.norm(p0)
            pts = [p0] + [bend(d0, td, q, h * (.75 + .5 * q)) for q in (.12, .34, .56, .78, 1.0)]
            self.lock(pts, w * self.r(.92, 1.08), n=n, thick=w * .24, root=.6, belly=.4, tip=.35, h=-.03, shade=(.72, 1, .7), **kw)

    def tail(self, start, points, count, width, spread=.1, channel="Swing", n=7, **kw):
        """A bundle of long locks from a tie along points, fanned around the path."""
        self.pivot = np.asarray(start, float)
        for i in range(count):
            a = 2 * math.pi * i / count + self.r(-.2, .2)
            off = np.array([math.cos(a), math.sin(a), 0])
            pts = [np.asarray(start, float) + off * spread * .35]
            for j, p in enumerate(points):
                s = (j + 1) / len(points)
                pts.append(np.asarray(p, float) + off * spread * (.7 + .5 * math.sin(math.pi * s)) * (1 - .45 * s) + np.array([0, 0, self.r(-.1, .06) * s]))
            self.lock(pts, width * self.r(.85, 1.1), n=n, root=.5, belly=.4, channel=channel, push=False, face=off + np.array([0, .2, 0]), **kw)

    def braid(self, points, width, links=8, taper=.55, thick=None, channel="Hair", end=.22, face=None, tie=True, sides=6):
        """A plait: plump links crossing left and right down a path, then a tie and a loose tuft."""
        P = spline(points, links * 2 + 1)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        pitch = np.linalg.norm(P[2] - P[0])
        for i in range(links * 2):
            s = i / (links * 2 - 1)
            w = width * (1 - taper * s)
            nrm = np.asarray(face, float) if face is not None else normal(P[i])
            side = np.cross(T[i], nrm)
            side /= np.linalg.norm(side) + 1e-9
            out = np.cross(side, T[i])
            lr = 1 if i % 2 else -1
            a = P[i] + side * lr * w * .42 - T[i] * pitch * .42
            b = P[i] + side * lr * w * .30 + out * w * .10 + T[i] * pitch * .15
            c = P[i] - side * lr * w * .16 + T[i] * pitch * .78 - out * w * .02
            self.lump(a, b, c, w * .36, w * .30, out, channel, shade=.93 - .06 * (i % 2) + self.r(-.03, .03), sides=sides)
        last, d = P[-1], T[-1]
        w = width * (1 - taper)
        if tie:
            self.ring(last + d * w * .15, d, w * .40, w * .34)
        nrm = np.asarray(face, float) if face is not None else normal(last)
        if end:
            sd = np.cross(d, nrm)
            sd /= np.linalg.norm(sd) + 1e-9
            for k in (-1, 0, 1):
                self.lock([last, last + d * end * .5 + sd * k * w * .26, last + d * end * (1 - .1 * abs(k)) + sd * k * w * .3],
                          w * .6, n=4, section="blade", channel=channel, push=False, face=nrm, shade=(.7, .95, .9))
        return P

    def lump(self, a, b, c, w, t, out, channel, shade=.9, sides=6):
        """One plump link: a pointed ellipsoid through three points."""
        sides = self.rings(sides)
        pts = spline([a, b, c], 4)
        verts, shades, faces = [pts[0]], [shade * .62], []
        d = (c - a) / (np.linalg.norm(c - a) + 1e-9)
        sd = np.cross(d, out)
        sd /= np.linalg.norm(sd) + 1e-9
        ot = np.cross(sd, d)
        for i, (p, k) in enumerate(((pts[1], .95), (pts[2], .9))):
            for j in range(sides):
                an = 2 * math.pi * j / sides
                verts.append(p + sd * math.cos(an) * w * k + ot * math.sin(an) * t * k)
                shades.append(shade * (.82 + .22 * max(0, math.sin(an))))
        verts.append(pts[3])
        shades.append(shade * .6)
        e = len(verts) - 1
        for j in range(sides):
            n = (j + 1) % sides
            faces += [(0, 1 + n, 1 + j), (1 + j, 1 + n, 1 + sides + n, 1 + sides + j), (1 + sides + j, 1 + sides + n, e)]
        self.add(verts, faces, shades, channel)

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

    def coil(self, points, radius, r0, turns=3.0, n=20, sides=4, channel="Hair", shrink=.35, shade=(.65, 1, .9), hand=None):
        """A ringlet: a flat ribbon wound around a path."""
        n = self.rings(n, round(turns * 5))
        P = spline(points, n)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        ref = np.array([0, 1, 0.01])
        hand = hand or (1 if self.rng.random() < .5 else -1)
        ph = self.r(0, 6.28)
        Q = []
        for i in range(n):
            s = i / (n - 1)
            a = np.cross(T[i], ref)
            a /= np.linalg.norm(a) + 1e-9
            b = np.cross(T[i], a)
            an = hand * 2 * math.pi * turns * s + ph
            rr = radius * min(1, s * 6) * (1 - shrink * s)
            Q.append(P[i] + (a * math.cos(an) + b * math.sin(an)) * rr)
        Q = np.array(Q)
        tq = np.gradient(Q, axis=0)
        tq /= np.linalg.norm(tq, axis=1)[:, None] + 1e-9
        verts, faces, shades = [], [], []
        for i in range(n):
            s = i / (n - 1)
            o = Q[i] - P[i]
            o = o / (np.linalg.norm(o) + 1e-9) if np.linalg.norm(o) > 1e-4 else ref
            u = np.cross(tq[i], o)
            u /= np.linalg.norm(u) + 1e-9
            w = r0 * (1 - .5 * max(0, s - .6) / .4)
            for x, y in ((-1.5, 0), (0, .8), (1.5, 0), (0, -.6)):
                verts.append(Q[i] + u * x * w + o * y * w)
                shades.append(shade[0] + (shade[1] - shade[0]) * float(smooth(0, .3, s)) + (shade[2] - shade[1]) * s + (-.25 if y < 0 else 0))
        for i in range(n - 1):
            for j in range(4):
                x, y = i * 4 + j, i * 4 + (j + 1) % 4
                faces.append((x, x + 4, y + 4, y))
        faces.append(tuple(range((n - 1) * 4, n * 4)))
        faces.append((3, 2, 1, 0))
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
    def bun(self, centre, axis, r, coils=3, wraps=7, width=None, channel="Hair", flat=.8):
        """A wound bun: locks spiralling around the axis over a dark core."""
        c, ax = np.asarray(centre, float), np.asarray(axis, float)
        ax = ax / np.linalg.norm(ax)
        u = np.cross(ax, [0.2, .1, 1.0] if abs(ax[2]) < .9 else [1.0, 0, 0])
        u /= np.linalg.norm(u)
        w = np.cross(ax, u)
        width = width or r * .95
        self.blob(c, r * .9 if flat >= .9 else [r * (.9 * abs(ax[k]) * flat + .9 * (1 - abs(ax[k]))) for k in range(3)], .0, 5, 8, 1, channel=channel, shade=(.5, .62))
        for i in range(wraps):
            s = i / max(1, wraps - 1)
            a0 = i * 2.4
            lat0, lat1 = -.9 + 1.75 * s, -.5 + 1.95 * s
            pts = []
            for k in range(5):
                t = k / 4
                an, lat = a0 + t * 2.5, lat0 + (lat1 - lat0) * t
                rr = r * math.cos(min(1.5, abs(lat)))
                pts.append(c + (u * math.cos(an) + w * math.sin(an)) * rr + ax * r * flat * math.sin(max(-1.4, min(1.4, lat))))
            P = spline(pts, self.rings(6))
            self._wrap(P, c, width, r * .3, channel)

    def _wrap(self, P, c, width, thick, channel):
        n = len(P)
        T = np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        sec = SECTIONS["clump"]
        k, tone = len(sec), self.r(-.06, .06)
        verts, faces, shades = [], [], []
        for i in range(n):
            s = i / (n - 1)
            w = .35 + .65 * math.sin(math.pi * s)
            o = P[i] - c
            o /= np.linalg.norm(o) + 1e-9
            sd = np.cross(T[i], o)
            sd /= np.linalg.norm(sd) + 1e-9
            for x, y in sec:
                verts.append(P[i] + sd * x * width * w * .5 + o * (y * thick * w - thick * .3))
                shades.append(.78 + .2 * math.sin(math.pi * s) + tone + (.05 if y > .7 else -.2 if y <= 0 else -.06))
        for i in range(n - 1):
            for j in range(k):
                a, b = i * k + j, i * k + (j + 1) % k
                faces.append((a, b, b + k, a + k))
        faces += [tuple(reversed(range(k))), tuple(range((n - 1) * k, n * k))]
        self.add(verts, faces, shades, channel)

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
