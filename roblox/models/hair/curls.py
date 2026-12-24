"""Curls, plaits and spirals: hair whose locks have a pattern of their own.

Purpose: the shapes behind afros, ringlets, twists, box braids and cornrows. Dependencies: kit.py, numpy.
API: sphere(n, low), curl_shell(hair, points, place, bump, ...), ringlet(hair, points, radius, turns, ...), plait(hair, points, width, links, ...).

Each is one surface that follows its own pattern: edges run along the grooves, so few triangles still give clean curls.
"""
from __future__ import annotations

import math

import numpy as np

import kit


def sphere(n: int, low: float = -1.0) -> list:
    """n even directions over a sphere, from the top down to the height low."""
    out = []
    for i in range(n):
        z = 1 - (i + .5) / n * (1 - low)
        r, a = math.sqrt(max(0, 1 - z * z)), i * 2.39996
        out.append(np.array([math.cos(a) * r, math.sin(a) * r, z]))
    return out


def hull(D: np.ndarray) -> list:
    """Triangles between unit directions: their convex hull, wound outwards (points are added one at a time)."""
    n = len(D)
    first = [0, int(np.argmax(np.linalg.norm(D - D[0], axis=1)))]
    first.append(int(np.argmax(np.linalg.norm(np.cross(D - D[first[0]], D[first[1]] - D[first[0]]), axis=1))))
    a, b, c = D[first]
    first.append(int(np.argmax(np.abs((D - a) @ np.cross(b - a, c - a)))))
    mid = D[first].mean(0)
    faces = {}

    def put(i, j, k):
        m = np.cross(D[j] - D[i], D[k] - D[i])
        if m @ (D[i] - mid) < 0:
            j, k, m = k, j, -m
        faces[(i, j, k)] = (m, m @ D[i])

    for skip in range(4):
        put(*[p for q, p in enumerate(first) if q != skip])
    for p in range(n):
        if p in first:
            continue
        seen = [f for f, (m, d) in faces.items() if m @ D[p] > d + 1e-12]
        edges = {(f[q], f[(q + 1) % 3]) for f in seen for q in range(3)}
        for f in seen:
            del faces[f]
        for i, j in edges:
            if (j, i) not in edges:
                put(i, j, p)
    return list(faces)


def curl_shell(h, dirs, place, bump=.05, mixed=.45, valley=0.0, keep=None, flat=(), channel="Hair", shade=(.56, .84)):
    """Tight curls as one soft surface: every direction in dirs is the middle of a curl that winds up like a snail shell and
    melts into its neighbours along shared, uneven valleys.
    place(d, up) = the point of the hair's outline in direction d, raised by up studs. mixed = how much the curls differ in size, valley = least height
    of the grooves between curls (0..1),
    keep(d) = false where there is no hair (the face), flat = extra directions that carry no curl, such as the hairline."""
    n = len(dirs)
    D = np.array(list(dirs) + [np.asarray(f, float) / np.linalg.norm(f) for f in flat])
    size = np.array([1 + mixed * h.r(-1, 1) for _ in range(n)])
    spread = lambda: np.array([place(d, 0) for d in D])  # distances count on the hair itself, so tall sides get their share of curls
    Q = spread()
    near = np.sort(np.linalg.norm(Q[:n, None] - Q[None, :n], axis=2), axis=1)[:, 1:7].mean()
    gap = np.sort(np.linalg.norm(D[:n, None] - D[None, :n], axis=2), axis=1)[:, 1:7].mean()
    want = np.concatenate([size, np.full(len(flat), .7)]) * near * .5
    for d in range(n):
        D[d] += np.array([h.r(-1, 1) for _ in range(3)]) * gap * .35
    for _ in range(24):  # neighbours push each other apart until large and small curls lie evenly
        away = D[:n, None] - D[None]
        far = np.linalg.norm(away, axis=2) + 1e-9
        Q = spread()
        real = np.linalg.norm(Q[:n, None] - Q[None], axis=2)
        push = np.clip(1 - real / ((want[:n, None] + want[None]) * 1.12), 0, None) * gap * (far > 1e-8)
        D[:n] += (away / far[:, :, None] * push[:, :, None]).sum(1) * .30
        D /= np.linalg.norm(D, axis=1)[:, None]
    verts, shades, faces, spokes = [], [], [], {}

    def vertex(d, up):
        verts.append(place(d / np.linalg.norm(d), bump * up))
        shades.append(shade[0] + (shade[1] - shade[0]) * up)
        return len(verts) - 1

    rise = lambda i: .55 + .45 * size[i] if i < n else 0.0
    tops = [vertex(d, rise(i) * .92) for i, d in enumerate(D)]
    start = [h.r(0, 1) for _ in D]
    e = np.cross(D, (.31, .17, .94))
    e /= np.linalg.norm(e, axis=1)[:, None]
    f = np.cross(D, e)
    for t in hull(D):
        c = D[list(t)].sum(0)
        c /= np.linalg.norm(c)
        if keep and not keep(c):
            continue
        low = vertex(c, h.r(valley, .42) if max(t) < n else 0)
        for q in range(3):
            i, nxt, prev = t[q], t[(q + 1) % 3], t[q - 1]
            wind = (math.atan2((c - D[i]) @ f[i], (c - D[i]) @ e[i]) / (2 * math.pi) + start[i]) % 1  # climbs once round the curl, then drops
            mine = vertex(D[i] + (c - D[i]) * (.52 + .20 * wind), rise(i) * (.34 + .70 * wind))
            spokes.setdefault((i, nxt), {})["a"] = (mine, low)  # the valley between i and nxt has this corner on its left
            spokes.setdefault((i, prev), {})["b"] = (mine, low)
    for (i, _), ends in spokes.items():
        if len(ends) == 2:  # not at the rim of the hair
            (p, c), (q, d) = ends["b"], ends["a"]
            faces += [(tops[i], p, q), (p, c, d), (p, d, q)]
    h.add(verts, faces, shades, channel)


def frames(C: np.ndarray):
    """Tangent and two crossing directions along a curve, carried along without twisting."""
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    e = np.cross(T[0], (0, 1, 0) if abs(T[0][1]) < .8 else (1, 0, 0))
    E, F = [], []
    for t in T:
        e = e - t * np.dot(e, t)
        e = e / np.linalg.norm(e)
        E.append(e)
        F.append(np.cross(t, e))
    return T, np.array(E), np.array(F)


def ringlet(h, points, radius, turns, starts=1, segs=7, body=.72, open_=.62, phase=0.0, hand=1, channel="Hair", root=.62, grow=0.0):
    """A spiral curl wound round the line through points. radius = one number, or several from root to tip; body = height of the
    groove over the crest, open_ = where between two grooves the crest lies, starts = 2 for two strands twisted together,
    grow = share of the length over which it swells out of the hair above it."""
    R = np.atleast_1d(np.asarray(radius, float))
    turns = max(1.5, turns * h.detail ** .5)
    N = 90
    C = kit.spline(points, N)
    _, E, F = frames(C)
    along = np.linspace(0, 1, N)
    size = lambda q: float(np.interp(q, np.linspace(0, 1, len(R)), R)) * (min(1, .35 + .65 * q / grow) if grow else 1) * math.sqrt(max(.0, 1 - max(0, (q - .86) / .14) ** 2))
    steps = round(turns * segs)
    pitch = 1 / (starts * turns + 1)  # share of the length one winding covers
    prof = ((0, body, 1.0), (open_ * .45, .97, .25), (open_, 1.0, .0), (1, body, 1.0))
    verts, shades, faces = [], [], []
    for s0 in range(starts):
        base = len(verts)
        for i in range(steps + 1):
            a = hand * 2 * math.pi * (i / segs + s0 / starts) + phase
            for p, r, dark in prof:
                q = min(1, max(0, (i / steps) * (1 - pitch) + p * pitch))
                c, e, f = (np.array([np.interp(q, along, M[:, k]) for k in range(3)]) for M in (C, E, F))
                o = e * math.cos(a) + f * math.sin(a)
                verts.append(c + o * size(q) * r)
                shades.append(root + (.80 - root) * float(kit.smooth(0, .25, q)) + .10 * q + .10 * (1 - dark) - .26 * dark)
        m = len(prof)
        for i in range(steps):
            for j in range(m - 1):
                x = base + i * m + j
                faces.append((x, x + 1, x + m + 1, x + m) if hand > 0 else (x, x + m, x + m + 1, x + 1))
        verts.append(C[-1])  # closes the tip
        shades.append(shades[-1])
        for i in range(steps - math.ceil(segs / starts), steps):
            x = base + i * m + m - 1
            faces.append((x, len(verts) - 1, x + m) if hand > 0 else (x, x + m, len(verts) - 1))
    a, b, c = (np.array(verts[k]) for k in faces[len(faces) // 2][:3])
    q = np.argmin(np.linalg.norm(C - a, axis=1))
    if np.dot(np.cross(b - a, c - a), a - C[q]) < 0:
        faces = [f[::-1] for f in faces]
    h.add(verts, faces, shades, channel)
    return C


def plait(h, points, width, links, flat=.34, taper=.75, face=None, channel="Hair", root=.62, tuft=.10, lead=0.0):
    """A thin three-strand plait: slanted links that lie over one another left and right, on a dark core.
    links = crossings along its length, flat = height over width, lead = share of its
    length that is still smooth hair, drawn flat from the parting, before the plaiting begins."""
    n = max(5, round(links * h.detail ** .7))
    N = 90
    C = kit.spline(points, N)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    O = []
    for c, t in zip(C, T):
        w = np.asarray(face, float) if face is not None else kit.normal(c) if c[2] > -.5 else c * (1, 1, 0)
        w = w - t * np.dot(w, t)
        O.append(w / (np.linalg.norm(w) + 1e-9))
    O, S = np.array(O), np.cross(T, O)
    along = np.linspace(0, 1, N)
    end = 1 - tuft

    def frame(q):
        q = min(1, max(0, q))
        return [np.array([np.interp(q, along, M[:, k]) for k in range(3)]) for M in (C, S, O)]

    size = lambda q: width * (1 - (1 - taper) * q) * min(1, .55 + 3 * q + 9 * lead)
    step = (end - lead) / (n + .6)
    verts, shades, faces = [], [], []
    outline = ((.50, -.50, .10), (.88, .0, .0), (.90, .55, .0), (.52, 1.12, .20), (-.08, 1.42, .45), (-.20, .90, .55), (.04, .10, .45))
    for i in range(n):
        w = 1 if i % 2 else -1
        base = len(verts)
        # a rounded pad: its outline from the outer top round the outside to the middle of the plait and back, then its crest
        for k, (x, y, z) in enumerate(outline + ((.56, .20, .95), (.24, .86, 1.0))):
            q = lead + (i + y + .5) * step
            c, s, o = frame(q)
            R = size(q) / 2
            verts.append(c + s * w * x * R + o * (z * width * flat))
            shades.append((.96 if k > 6 else .60) * (root + (1 - root) * min(1, .45 + q)))
        m = len(outline)
        f = [(0, 1, m), (1, 2, m), (2, m + 1, m), (2, 3, m + 1), (3, 4, m + 1), (4, 5, m + 1), (5, m, m + 1), (5, 6, m), (6, 0, m)]
        faces += [tuple(base + k for k in (t if w > 0 else t[::-1])) for t in f]
    a, b, c = (np.array(verts[k]) for k in faces[0])
    if np.dot(np.cross(b - a, c - a), frame(lead + step * .5)[2]) < 0:
        faces = [f[::-1] for f in faces]
    h.add(verts, faces, shades, channel)
    if lead:  # smooth hair gathered from the parting into the plait
        V, S_, K = [], [], 5
        for i in range(K):
            q = (lead + step * .8) * i / (K - 1)
            c, s, o = frame(q)
            R = width / 2 * (.40 + .60 * min(1, 1.6 * i / (K - 1)))
            for x, z in ((-1, -.25), (-.55, .55), (0, .80), (.55, .55), (1, -.25)):
                V.append(c + s * x * R + o * z * width * flat * min(1, .25 + i * .35))
                S_.append((.70 if abs(x) == 1 else .92) * (root + (1 - root) * .4 * i / (K - 1)))
        F = [(i * 5 + k, i * 5 + k + 1, i * 5 + k + 6, i * 5 + k + 5) for i in range(K - 1) for k in range(4)]
        a, b, c = V[7], V[8], V[12]
        h.add(V, F if np.dot(np.cross(b - a, c - a), frame(lead * .4)[2]) > 0 else [f[::-1] for f in F], S_, channel)
    rings = max(4, round(n * .4))
    core = width * min(.30, flat * .85)  # stays under the links of a flat plait
    h.rope([frame(q)[0] for q in np.linspace(lead, end, 12)], core, core * .87 * taper, n=rings, sides=4, knobs=0, channel=channel, shade=(.50, .54, .54), push=False)
    if tuft:
        c0, s, o = frame(end)
        h.rope([frame(q)[0] for q in np.linspace(end - .01, 1, 4)], width * .34 * taper, width * .20 * taper, n=4, sides=5, knobs=0, channel=channel, shade=(.6, .8, .9), push=False)
    return C
