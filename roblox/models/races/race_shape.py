"""Shapes behind the race parts: horns, ears, fur, plates and bands with painted vertex colours.

Purpose: small closed meshes whose detail (growth rings, hollow ears, layered fur) is real geometry plus vertex
colours, so a part needs no texture and still takes the player's dye. Dependencies: numpy.
API: Part (add, tris, both), spline, smooth, horn, ear, tuft, tube, plait, leaf, plate, band, stud.

Space: studs, Blender axes (x to the viewer's right, -y the front, z up). Head parts sit around the centre of a
1.2-stud head, body parts around the centre of the R15 part they are anchored to.
Vertex colours multiply the dye: 1 keeps it, lower darkens, and unequal channels tint it (the inside of an ear).
"""
from __future__ import annotations

import math

import numpy as np


def smooth(a: float, b: float, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-9)


def spline(points, n: int) -> np.ndarray:
    """Catmull-Rom through the control points, n samples spaced evenly by length."""
    P = np.array(points, float)
    Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for i in range(1, len(Q) - 2):
        t = np.linspace(0, 1, 16, endpoint=i == len(Q) - 3)[:, None]
        a, b, c, d = Q[i - 1:i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    dense = np.vstack(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(dense, axis=0), axis=1))])
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, dense[:, k]) for k in range(3)], 1)


def at(P: np.ndarray, u) -> np.ndarray:
    """Points at shares u (0..1) of an evenly spaced line."""
    x = np.linspace(0, 1, len(P))
    return np.stack([np.interp(u, x, P[:, k]) for k in range(3)], -1)


class Part:
    """One race-part shape: a mesh per colour channel."""

    def __init__(self):
        self.v, self.f, self.c = {}, {}, {}

    def add(self, channel: str, verts, faces, colours):
        v, f, c = (d.setdefault(channel, []) for d in (self.v, self.f, self.c))
        base = len(v)
        v.extend(np.asarray(verts, float).tolist())
        f.extend(tuple(int(i) + base for i in q) for q in faces)
        col = np.asarray(colours, float)
        if col.ndim == 1:
            col = np.repeat(col[:, None], 3, 1)
        c.extend(np.clip(col, 0, 1).tolist())

    def loops(self, channel: str, rings, colours, tip=None, tip_colour=None, base_cap=True):
        """Skin over closed rings of equal size; tip closes the last ring in a point."""
        R = np.asarray(rings, float)
        n, m = R.shape[:2]
        C = np.asarray(colours, float)
        if C.ndim == 2:
            C = np.repeat(C[:, :, None], 3, 2)
        verts, cols = R.reshape(-1, 3).tolist(), C.reshape(-1, 3).tolist()
        faces = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)]
        end = (n - 1) * m
        if tip is not None:
            verts.append(list(tip))
            cols.append(np.ones(3) * (C[-1].mean() if tip_colour is None else tip_colour))
            faces += [(end + j, end + (j + 1) % m, n * m) for j in range(m)]
        else:
            faces.append(tuple(end + j for j in range(m)))
        if base_cap:
            faces.append(tuple(reversed(range(m))))
        # outward: the signed volume of the whole skin tells which way it faces
        V = np.array(verts)
        vol = sum(np.dot(V[q[0]], np.cross(V[q[k]], V[q[k + 1]])) for q in faces for k in range(1, len(q) - 1))
        if vol < 0:
            faces = [tuple(reversed(q)) for q in faces]
        self.add(channel, verts, faces, np.array([np.ones(3) * c for c in cols]))

    def tris(self) -> int:
        return sum(len(f) - 2 for fs in self.f.values() for f in fs)

    def mirrored(self) -> "Part":
        out = Part()
        for ch in self.v:
            out.add(ch, np.array(self.v[ch]) * [-1, 1, 1], [tuple(reversed(f)) for f in self.f[ch]], self.c[ch])
        return out

    def both(self) -> "Part":
        """The part and its mirror image, for ears and horns."""
        other = self.mirrored()
        for ch in other.v:
            self.add(ch, other.v[ch], other.f[ch], other.c[ch])
        return self


def frames(P: np.ndarray, ref) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Tangent, side and front of a line, turned as little as possible along it."""
    T = unit(np.gradient(P, axis=0))
    side = np.zeros_like(P)
    s = np.cross(T[0], ref)
    for i in range(len(P)):
        s = s - np.dot(s, T[i]) * T[i]
        s = s / (np.linalg.norm(s) + 1e-9)
        side[i] = s
    return T, side, np.cross(side, T)


def horn(part: Part, points, r0, r1=.012, ridges=9, depth=.13, sides=9, ref=(0, -1, 0), flat=.86, keel=.12, fade=.72,
         channel="part", shade=(.5, .82, 1.0), dark_tip=.0, taper=1.0):
    """A horn with growth rings: each ring swells slowly and drops off sharply, the tip is smooth.
    flat = depth against width of the cross-section, keel = a sharper front edge, taper < 1 keeps it thick for longer."""
    s = [0.0]
    for k in range(ridges):  # rings get closer together towards the tip
        a, b = (fade * (1 - (1 - q / ridges) ** 1.25) for q in (k, k + 1))
        s += [a + (b - a) * .72, b - 1e-3]
    s = np.array(sorted(set(s)) + list(np.linspace(fade, .97, 6)[1:]))
    line = spline(points, 160)
    P = at(line, s)
    T, A, B = (at(q, s) for q in frames(line, np.array(ref, float)))
    ang = 2 * math.pi * np.arange(sides) / sides
    rings, cols = [], []
    for i, si in enumerate(s):
        r = r0 + (r1 - r0) * si ** taper
        k = i - 1
        crest = 1.0 if (i > 0 and si < fade and k % 2 == 0) else 0.0
        amp = depth * (1 - float(smooth(fade * .55, fade, si)))
        rr = r * (1 + amp * (crest - .5))
        q = np.cos(ang) ** 8 * (np.cos(ang) > 0) * (keel + .24)  # one carved edge along the horn
        rings.append([P[i] + (A[i] * math.sin(a) + B[i] * math.cos(a) * flat) * rr * (1 + q[j]) for j, a in enumerate(ang)])
        base = shade[0] + (shade[1] - shade[0]) * float(smooth(0, .3, si)) + (shade[2] - shade[1]) * float(smooth(.4, .95, si))
        base *= 1 - dark_tip * float(smooth(.6, 1, si))
        cols.append([base * (1 - amp / max(depth, 1e-6) * (.30 if crest == 0 else 0)) * (.86 + .14 * math.cos(a)) for a in ang])
    part.loops(channel, rings, cols, tip=line[-1], tip_colour=(shade[2]) * (1 - dark_tip))


def ear(part: Part, points, widths, ref, cup=.045, thick=.05, rings=11, channel="skin", inner=(.74, .61, .57), rim=1.0, notch=()):
    """A hollow ear along a line. widths = (share, half width) keys, ref = the way the opening faces.
    The rim is rolled forward, the hollow is deepest near the head, the back is rounded."""
    line = spline(points, 80)
    s = np.concatenate([np.linspace(0, .9, rings - 1), [.965]])
    P = at(line, s)
    T = at(unit(np.gradient(line, axis=0)), s)
    N = unit(np.array([np.array(ref, float) - np.dot(ref, t) * t for t in T]))
    W = np.cross(T, N)
    # a firm edge runs along the middle of the back. section: (across, forward, inside 0..1); the forward rim rolls over, then the bowl, then the back
    sec = [(-1, 0, 0), (-.93, .9, 0), (-.70, .75, .25), (-.42, -.25, 1), (.1, -.55, 1), (.52, -.15, 1), (.78, .8, .25), (.95, .85, 0), (1, 0, 0), (.55, -.85, 0), (.05, -1.9, 0), (-.5, -.9, 0)]
    R, C = [], []
    for i, si in enumerate(s):
        w = float(np.interp(si, [k[0] for k in widths], [k[1] for k in widths]))
        for a, b, d in notch:
            w *= 1 - d * float(smooth(a, (a + b) / 2, si) * (1 - smooth((a + b) / 2, b, si)))
        deep = min(1.0, w / .1) * (1 - .55 * float(smooth(.2, 1, si)))
        R.append([P[i] + W[i] * w * u + N[i] * ((cup if f > 0 or d > 0 else thick) * f * deep) for u, f, d in sec])
        fade = 1 - float(smooth(.55, 1, si))
        C.append([np.ones(3) * rim * (.80 + .2 * min(1, si * 4)) * (.8 if f < -1 else 1) * (1 - d * fade) + np.array(inner) * d * fade for u, f, d in sec])
    part.loops(channel, R, np.array(C), tip=line[-1], tip_colour=rim)


def tuft(part: Part, points, width, thick, out, rings=5, channel="hair", shade=(.45, .8, 1.0), taper=.35, tone=0.0, root=.6, point=1.7):
    """One lock of fur: a flat-topped blade with firm edges that ends in a point. out = its upper side, point = how long the
    lock stays broad before it narrows (1 = a straight-sided wedge)."""
    line = spline(points, 48)
    s = np.linspace(0, 1, rings + 1)[:-1]
    P, T = at(line, s), at(unit(np.gradient(line, axis=0)), s)
    O = np.asarray(out, float) * np.ones((len(s), 1)) if np.ndim(out) == 1 else at(np.asarray(out, float), s)
    N = unit(O - (O * T).sum(1, keepdims=True) * T)
    W = np.cross(T, N)
    R, C = [], []
    for i, si in enumerate(s):
        grow = root + (1 - root) * float(smooth(0, taper, si))
        w = width * grow * (1 - .96 * max(0.0, (si - taper) / (1 - taper)) ** point)
        h = thick * (.55 + .45 * grow) * (1 - .7 * si)
        R.append([P[i] - W[i] * w, P[i] - W[i] * w * .58 + N[i] * h * .92, P[i] + W[i] * w * .52 + N[i] * h, P[i] + W[i] * w, P[i] - N[i] * h * .5])
        b = shade[0] + (shade[1] - shade[0]) * float(smooth(0, .45, si)) + (shade[2] - shade[1]) * float(smooth(.45, 1, si)) + tone
        C.append([b * .78, b, b * 1.03, b * .82, b * .6])
    part.loops(channel, R, C, tip=line[-1], tip_colour=shade[2] + tone)


def tube(part: Part, points, radii, channel, rings=16, sides=6, shade=.9, flat=1.0):
    """A smooth cord along a line. radii = one radius or (share, radius) keys, shade = one shade or (share, shade) keys."""
    keyed = lambda k, s: float(np.interp(s, *zip(*k))) if isinstance(k, (list, tuple)) else k
    line = spline(points, 120)
    s = np.linspace(0, 1, rings)
    P = at(line, s)
    _, A, B = (at(q, s) for q in frames(line, np.array([.1, -1, .2])))
    ang = 2 * math.pi * np.arange(sides) / sides
    part.loops(channel, [[P[i] + (A[i] * math.cos(a) + B[i] * math.sin(a) * flat) * keyed(radii, u) for a in ang] for i, u in enumerate(s)],
               [[keyed(shade, u) * (.86 + .14 * math.cos(a + .6)) for a in ang] for u in s])


def plait(part: Part, points, width, turns, channel="hair", rings=26, sides=5, shade=((0, .6), (.3, .85), (1, 1.0))):
    """Three strands braided along a line that hangs in front of the body (its broad side faces -y)."""
    line = spline(points, 160)
    T = unit(np.gradient(line, axis=0))
    side = unit(np.cross(T, [0, -1.0, 0]))
    front = np.cross(side, T)
    u = np.linspace(0, 1, 60)
    size = 1 - .35 * u
    for k in range(3):
        w = 2 * math.pi * (turns * u + k / 3)
        P = at(line, u) + at(side, u) * (np.sin(w) * size * width * .62)[:, None] + at(front, u) * (np.sin(2 * w) * size * width * .30)[:, None]
        tube(part, P, ((0, width * .50), (1, width * .34)), channel, rings, sides, shade)


def leaf(part: Part, root, tip, width, up, channel="part", shade=(.5, .85, 1.0), bend=.12, tone=0.0):
    """A pointed leaf with a raised rib, bending over towards its tip."""
    a, b, n = np.asarray(root, float), np.asarray(tip, float), unit(up)
    tuft(part, [a, (a + b) / 2 + n * bend * np.linalg.norm(b - a), b], width, .035, n, rings=5, channel=channel, taper=.42, root=.18, point=1.5, shade=shade, tone=tone)


def plate(part: Part, grid, thick, channel, colours, bevel=.25):
    """A thick plate over a grid of points [rows, columns, 3]; its edge is bevelled. colours = shade per grid point."""
    G = np.asarray(grid, float)
    n, m = G.shape[:2]
    N = unit(np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)))
    C = np.asarray(colours, float) * np.ones((n, m))
    top = G + N * thick
    edge = np.zeros((n, m), bool)
    edge[0], edge[-1], edge[:, 0], edge[:, -1] = True, True, True, True
    top[edge] = (G + N * thick * (1 - bevel * 1.6))[edge]
    V = np.concatenate([top.reshape(-1, 3), G.reshape(-1, 3)])
    faces = []
    for i in range(n - 1):
        for j in range(m - 1):
            a = i * m + j
            faces.append((a, a + m, a + m + 1, a + 1))
    rim = [j for j in range(m)] + [i * m + m - 1 for i in range(1, n)] + [(n - 1) * m + j for j in range(m - 2, -1, -1)] + [i * m for i in range(n - 2, 0, -1)]
    k = n * m
    faces += [(a, b, b + k, a + k) for a, b in zip(rim, rim[1:] + rim[:1])]
    c = np.concatenate([C.reshape(-1), C.reshape(-1) * .55])
    # turn faces so the top looks along N
    a, b, d = V[faces[0][0]], V[faces[0][1]], V[faces[0][2]]
    if np.dot(np.cross(b - a, d - a), N[0, 0]) < 0:
        faces = [tuple(reversed(f)) for f in faces]
    part.add(channel, V, faces, c)


def ring_path(half, corner, n=5):
    """A rounded rectangle around the z axis: points and their outward directions."""
    P, N = [], []
    for q, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
        for k in range(n):
            a = math.radians(-90 + 90 * q + 90 * k / (n - 1))
            d = np.array([math.cos(a), math.sin(a), 0])
            P.append(np.array([sx * (half[0] - corner), sy * (half[1] - corner), 0]) + d * corner)
            N.append(d)
    return np.array(P), np.array(N)


def band(part: Part, half, z0, z1, thick, channel, corner=.12, shade=.85, bead=.0, tilt=None):
    """A metal band around a limb: rounded rectangle, bevelled edges, bead = raised rims."""
    P, N = ring_path(half, corner)
    h = z1 - z0
    sec = [(0, 0), (0, thick * .7), (.10, thick * (1 + bead)), (.22, thick * (1 + bead)), (.30, thick * .82), (.70, thick * .82), (.78, thick * (1 + bead)), (.90, thick * (1 + bead)), (1, thick * .7), (1, 0)]
    tone = [.4, .8, 1, 1, .62, .62, 1, 1, .8, .4]
    m = len(P)
    V = [P[j] + N[j] * o + [0, 0, z0 + h * t + (tilt(P[j]) if tilt else 0)] for t, o in sec for j in range(m)]
    F = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(len(sec) - 1) for j in range(m)]
    part.add(channel, V, F, [shade * t for t in tone for _ in range(m)])


def stud(part: Part, at_, out, r, channel, shade=1.0, sides=7, high=.7):
    o = unit(out)
    a = unit(np.cross(o, [.2, .3, 1.0]))
    b = np.cross(o, a)
    c = np.asarray(at_, float)
    ang = 2 * math.pi * np.arange(sides) / sides
    R = [[c + (a * math.cos(t) + b * math.sin(t)) * r * k + o * r * h for t in ang] for k, h in ((1, -.3), (.95, .25 * high), (.6, .8 * high))]
    part.loops(channel, R, [[shade * .55] * sides, [shade * .85] * sides, [shade] * sides], tip=c + o * r * high, base_cap=False)
