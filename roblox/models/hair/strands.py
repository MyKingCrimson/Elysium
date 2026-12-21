"""Flowing strands: hair modelled as wide ribbons that share one surface instead of many loose locks.

Purpose: the shapes behind every flowing hairstyle. Dependencies: kit.py, numpy.
API: flow(hair, guides, clumps, ...), tubes(hair, guides, count, radius, ...), pebbles(hair, points, size, ...), braid(hair, points, width, ...),
mirror(guides).

A style draws a few guide curves from root to tip. The surface through them carries every ribbon, so neighbours
follow one flow, lie over each other like roof tiles and never cross. Grooves are faint at the crown and deepen towards the
ends. Vertex colours are painted for hair: dark roots, lighter ends, one soft band of shine over the curve of the head.
"""
from __future__ import annotations

import math

import numpy as np

import kit

ACROSS = (-1.0, -.45, .15, .66, 1.0)  # stations over a ribbon, from the edge under its neighbour to the edge on top
TILE = (-.75, .15, .78, 1.0, -.05)  # height of a ribbon that lies over its neighbour like a roof tile, edge closed down on it
CREST = (-.05, .85, 1.0, .85, -.05)  # height of the middle ribbon, which lies on both neighbours


def mirror(guides):
    return [[(-p[0], p[1], p[2]) for p in g] for g in guides]


def _across(P: np.ndarray, u: float) -> np.ndarray:
    """Catmull-Rom between neighbouring guide curves: P[guide, ring, xyz] at share u of the way across."""
    n = len(P)
    x = np.clip(u, -.2, 1.2) * (n - 1)
    i = int(np.clip(math.floor(x), 0, n - 2))
    t = x - i
    b, c = P[i], P[i + 1]
    a = P[i - 1] if i > 0 else 2 * b - c
    d = P[i + 2] if i + 2 < n else 2 * c - b
    return .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)


def _along(C: np.ndarray, s: np.ndarray) -> np.ndarray:
    x = np.linspace(0, 1, len(C))
    return np.stack([np.interp(s, x, C[:, k]) for k in range(3)], 1)


def _stations(P: np.ndarray, n: int) -> np.ndarray:
    """n shares along the guides, closer together where they bend, so few rings still draw a smooth outline."""
    T = np.diff(P, axis=1)
    T /= np.linalg.norm(T, axis=2)[:, :, None] + 1e-9
    turn = np.linalg.norm(np.diff(T, axis=1), axis=2).mean(0)
    turn = np.convolve(np.concatenate([[turn[0]], turn, [turn[-1]] * 2]), np.ones(7) / 7, "same")
    w = turn / (turn.mean() + 1e-9) + .5
    c = np.concatenate([[0], np.cumsum((w[1:] + w[:-1]) / 2)])
    return np.interp(np.linspace(0, 1, n), c / c[-1], np.linspace(0, 1, len(c)))


def _paint(s: float, groove: float, sheen: float, root: float) -> float:
    """Dark roots, lighter ends and one soft band of shine; groove (0..1) darkens the edge tucked under a neighbour."""
    base = root + (.66 - root) * float(kit.smooth(0, .2, s)) + .15 * float(kit.smooth(.45, 1, s))
    base += .36 * math.exp(-((s - sheen) / .07) ** 2)
    return base * (1 - .30 * groove)


def flow(h, guides, clumps, depth=.075, rings=10, taper=.6, widths=(1.25, .6, 1.0, .45, 1.15, .7), lengths=None, curl=.3, lift=0.0,
         sheen=.3, root=.56, root_width=1.0, tip=0.0, channel="Hair", wave=(0.0, 1.0, 0.0), axis=None, over=None, gather=0.0, groups=3,
         fade=.18, tuck=(0.0, 0.0)):
    """Lay `clumps` ribbons over the surface through the guides (each a list of points, root first).
    widths repeat over the ribbons; narrow ribbons end a little earlier and lie a little lower unless lengths is given.
    taper = share of the length where a ribbon starts to narrow, curl = sideways bend of its point (in half widths),
    wave = (studs, turns, phase) of a sway shared by the whole panel, axis = curve the hair wraps round (a tail),
    over = where the topmost ribbon lies (0..1 across): the others are tiled away from it; None tiles all one way,
    gather = how far the ends draw together into `groups` points, fade = depth of the grooves at the root,
    tuck = studs the first and the last edge of the panel sink in, to close it onto the hair beside it."""
    N = 72
    P = np.array([kit.spline(g, N) for g in guides])
    core = None if axis is None else kit.spline(axis, N)
    w = np.array([widths[i % len(widths)] for i in range(clumps)], float)
    edges = np.concatenate([[0], np.cumsum(w)]) / w.sum()
    n = h.rings(rings)
    s = _stations(P, n)
    big = w.max()
    for k in range(clumps):
        mid, half = (edges[k] + edges[k + 1]) / 2, (edges[k + 1] - edges[k]) / 2
        small = 1 - w[k] / big
        L = lengths[k % len(lengths)] if lengths else 1 - .13 * small
        low = lift - depth * .25 * small
        top = over is not None and abs(mid - over) <= half
        way = -1 if over is not None and mid < over else 1  # which edge lies on top
        prof = CREST if top else TILE
        group = (math.floor(min(mid, .999) * groups) + .5) / groups
        verts, shades, faces = [], [], []
        curves = {}
        sink = {}
        for t in ACROSS:
            pts, sunk = [], []
            for si in s:
                q = max(0.0, (si - taper) / (1 - taper))
                spread = 1.0 + .34 * float(kit.smooth(.05, .5, si))  # ribbons overlap more and more below the crown
                narrow = (1 - (1 - tip) * q ** 1.9) * (root_width + (1 - root_width) * min(1, si / .3)) * spread
                u = mid + half * (t * way * narrow + curl * q ** 1.5) + (group - mid) * gather * float(kit.smooth(.45, 1, si))
                p = _along(_across(P, u), np.array([si * L]))[0]
                if core is None:  # never under the scalp where guides part around a curve; roots and tips may close on it
                    p = kit.clear(p, .038 * float(kit.smooth(.06, .2, si) * (1 - kit.smooth(.7, .9, si))))
                pts.append(p)
                sunk.append(tuck[0] * float(1 - kit.smooth(0, .3, u)) + tuck[1] * float(kit.smooth(.7, 1, u)))
            curves[t], sink[t] = np.array(pts), sunk
        crest = curves[ACROSS[2]]
        for i in range(n):
            j = min(i, n - 2) if tip <= 0 else i
            across = (curves[1.0][j] - curves[-1.0][j]) * way
            along = crest[min(i + 1, n - 1)] - crest[max(i - 1, 0)]
            nrm = np.cross(across, along)
            nrm /= np.linalg.norm(nrm) + 1e-9
            inner = np.array([0, 0, min(crest[i][2], .15)]) if core is None else _along(core, np.array([s[i] * L]))[0]
            if np.dot(nrm, crest[i] - inner) < 0:
                nrm = -nrm
            shift = np.zeros(3)
            if wave[0]:
                ax = across / (np.linalg.norm(across) + 1e-9)
                a = 2 * math.pi * (wave[1] * s[i] * L + wave[2])
                shift = (ax * math.sin(a) + nrm * .45 * (1 + math.cos(a))) * wave[0] * float(kit.smooth(.12, .4, s[i] * L))
            wide = float(np.linalg.norm(across))
            g = fade + (1 - fade) * float(kit.smooth(.08, .6, s[i]))
            d = min(depth, wide * .30) * g
            shine = sheen + .018 * math.sin(mid * 21)
            if i == n - 1 and tip <= 0:
                verts.append(crest[i] + shift + nrm * (low - sink[ACROSS[2]][i]))
                shades.append(_paint(1, .1, shine, root))
                break
            for t, r in zip(ACROSS, prof):
                verts.append(curves[t][i] + shift + nrm * (low + d * r - sink[t][i]))
                shades.append(_paint(s[i], (1 - min(1, max(0, r + .35))) * g, shine, root))
        m = len(ACROSS)  # the underside is one flat strip, never seen
        full = n - 1 if tip <= 0 else n
        for i in range(full - 1):
            for j in range(m):
                a, b = i * m + j, i * m + (j + 1) % m
                faces.append((a, b, b + m, a + m))
        end = (full - 1) * m
        if tip <= 0:
            faces += [(end + j, end + (j + 1) % m, len(verts) - 1) for j in range(m)]
        else:
            faces.append(tuple(range(end, end + m)))
        faces.append(tuple(reversed(range(m))))
        q = m * (full // 2)  # turn the skin outwards
        a, b, c = np.array(verts[q + 1]), np.array(verts[q + 2]), np.array(verts[q + 1 + m if full // 2 < full - 1 else q + 1 - m])
        if np.dot(np.cross(b - a, c - a) * (1 if full // 2 < full - 1 else -1), a - (np.array(verts[q]) + verts[q + 4]) / 2) < 0:
            faces = [tuple(reversed(f)) for f in faces]
        h.add(verts, faces, shades, channel)


def tubes(h, guides, count, radius, rings=9, sides=6, lengths=(1, .95, .98, .92), gather=0.0, groups=3, inset=.5, lift=0.0,
          sheen=.3, root=.62, channel="Hair", wave=(0.0, 1.0), knobs=0.0, coil=0.0, coil_from=.0, shrink=.2, open_=.55, thin=.8, groove=False,
          flat=1.0):
    """Even, rounded strands (locs) side by side on the surface through the guides; gather pulls their ends into groups.
    knobs = plaited links along a strand, coil = turns of a corkscrew that begins at the share coil_from, shrink = how much
    thinner a strand gets towards its end, open_ = how far a corkscrew swings out, thin = share of the radius at the root,
    groove = a corkscrew drawn as one thick curl with a spiral groove instead of a winding strand, flat = height of a strand over its width. Returns the middle line of every strand."""
    N = 72
    P = np.array([kit.spline(g, N) for g in guides])
    n = h.rings(rings)
    if knobs:  # two rings a link: one at its waist, one at its belly
        n = 2 * knobs + 2
    s = np.linspace(0, 1, n - 1) if knobs or coil else _stations(P, n - 1)
    s = np.concatenate([s[:-1], [.975, 1.0]])  # the last ring close behind the tip rounds it off
    lines = []
    for k in range(count):
        u0 = (k + inset) / (count - 1 + 2 * inset)
        g = (math.floor(min(u0, .999) * groups) + .5) / groups
        L = lengths[k % len(lengths)]
        C = np.array([_along(_across(P, u0 + (g - u0) * gather * float(kit.smooth(.4, 1, si))), np.array([si * L]))[0] for si in s])
        verts, shades, faces = [], [], []
        T = np.gradient(C, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
        for i in range(n):
            nrm = C[i] - np.array([0, 0, min(C[i][2], .15)])
            nrm = nrm - T[i] * np.dot(nrm, T[i])
            nrm /= np.linalg.norm(nrm) + 1e-9
            side = np.cross(T[i], nrm)
            a = 2 * math.pi * (wave[1] * s[i] + k * .37)
            c = C[i] + nrm * lift + (side * math.sin(a) + nrm * .4 * math.cos(a)) * wave[0] * float(kit.smooth(.2, .5, s[i]))
            C[i] = c
            r = radius * (thin + (1 - thin) * min(1, s[i] / .15)) * (1 - shrink * s[i]) * (.45 if i == n - 1 else 1)
            dim = 0.0
            if coil and not groove:
                on_ = float(kit.smooth(coil_from, coil_from + .12, s[i]))
                b = 2 * math.pi * coil * max(0, s[i] - coil_from) / (1 - coil_from)
                c = c + (side * math.cos(b) + nrm * math.sin(b)) * r * open_ * on_
                r *= 1 - .4 * open_ * on_
                dim = -.14 * math.sin(b) * on_ + .06 * on_
            if knobs:
                b = math.pi * knobs * s[i]
                c = c + side * (r * .05 * (1 if int(b / math.pi) % 2 else -1) * abs(math.sin(b)))
                r *= .74 + .40 * abs(math.sin(b))
                dim = .26 * (1 - abs(math.sin(b))) - .06
            for j in range(sides):
                b = 2 * math.pi * (j + .5) / sides
                R = r
                if groove:
                    ridge = math.sin(math.pi * ((b / (2 * math.pi) - coil * (s[i] - coil_from) / (1 - coil_from)) % 1)) if s[i] > coil_from else 1
                    R, dim = r * (.58 + .46 * ridge), .34 * (1 - ridge) - .06
                verts.append(c + (side * math.cos(b) + nrm * math.sin(b) * flat) * R)
                shades.append(_paint(s[i], .5 - .5 * math.sin(b), sheen, root) - dim)
        for i in range(n - 1):
            for j in range(sides):
                a, b = i * sides + j, i * sides + (j + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        faces.append(tuple(reversed(range(sides))))
        faces.append(tuple(range((n - 1) * sides, n * sides)))
        v0, v1, v2 = np.array(verts[0]), np.array(verts[1]), np.array(verts[sides])
        if np.dot(np.cross(v1 - v0, v2 - v0), v0 - C[0]) < 0:
            faces = [tuple(reversed(f)) for f in faces]
        h.add(verts, faces, shades, channel)
        lines.append(C)
    return lines


def braid(h, points, width, turns=4.0, taper=.7, channel="Hair", face=None, rings=None, sheen=2, flat=.62, end=.16, tie=True, sides=6):
    """A three-strand plait along points. width in studs at its start, taper = share of it left at the end, turns = full crossings,
    face = direction its broad side looks (away from the head by default), end = length of the loose tuft under the tie."""
    n = rings or max(8, round(turns * (7 if sides > 5 else 5.4) * h.detail))
    C = kit.spline(points, n)
    T = np.gradient(C, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    side, out = [], []
    for i in range(n):
        w = np.asarray(face, float) if face is not None else C[i] - np.array([0, 0, min(C[i][2], .15)])
        w = w - T[i] * np.dot(w, T[i])
        w /= np.linalg.norm(w) + 1e-9
        out.append(w)
        side.append(np.cross(T[i], w))
    for k in range(3):
        path, size = [], []
        for i in range(n):
            q = i / (n - 1)
            w = width * (1 - (1 - taper) * q) * (.45 + .55 * min(1, q / .12))  # it starts thin at the roots
            a = 2 * math.pi * (turns * q + k / 3)
            path.append(C[i] + side[i] * math.sin(a) * w * .27 + out[i] * math.sin(2 * a) * w * .15)
            size.append(w * .27)
        path = np.array(path)
        D = np.gradient(path, axis=0)
        D /= np.linalg.norm(D, axis=1)[:, None] + 1e-9
        verts, shades, faces = [], [], []
        for i in range(n):
            e = np.cross(D[i], out[i])
            e /= np.linalg.norm(e) + 1e-9
            u = np.cross(e, D[i])
            q = i / (n - 1)
            a = 2 * math.pi * (turns * q + k / 3)
            for j in range(sides):
                b = 2 * math.pi * j / sides
                verts.append(path[i] + e * math.cos(b) * size[i] * 1.12 + u * math.sin(b) * size[i] * flat * 1.25)
                rise = .5 + .5 * math.sin(2 * a)
                shades.append(.50 + .22 * rise + .22 * max(0, math.sin(b)) + .06 * q)
        for i in range(n - 1):
            for j in range(sides):
                a, b = i * sides + j, i * sides + (j + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        faces += [tuple(reversed(range(sides))), tuple(range((n - 1) * sides, n * sides))]
        v0, v1, v2 = np.array(verts[0]), np.array(verts[1]), np.array(verts[sides])
        if np.dot(np.cross(v1 - v0, v2 - v0), v0 - path[0]) < 0:
            faces = [tuple(reversed(f)) for f in faces]
        h.add(verts, faces, shades, channel)
    w = width * taper
    if end:
        p, d = C[-1], T[-1]
        g = []
        for k in range(7):
            a = 2 * math.pi * k / 6
            ring = side[-1] * math.cos(a) + out[-1] * math.sin(a) * .7
            g.append([p + ring * w * .28, p + d * end * .4 + ring * w * .42, p + d * end + ring * .01])
        flow(h, g, 4, depth=w * .2, rings=5, taper=.6, axis=[p, p + d * end], channel=channel, curl=0, sheen=2, root=.6)
    if tie:
        h.ring(C[-1], T[-1], w * .40, w * .34, sides=8)


def pebbles(h, points, size, normals=None, height=.42, channel="Hair", shade=(.60, .90), sides=6):
    """Tight curls: low round cushions that touch, half sunk into the smooth shape under them. points lie on that shape."""
    for i, p in enumerate(points):
        p = np.asarray(p, float)
        nr = np.asarray(normals[i], float) if normals is not None else kit.normal(p)
        nr = nr / np.linalg.norm(nr)
        r = size * h.r(.84, 1.18)
        u = np.cross(nr, (.31, .17, .94) if abs(nr[2]) < .9 else (1, .1, 0))
        u /= np.linalg.norm(u)
        w = np.cross(nr, u)
        p = p + (u * h.r(-1, 1) + w * h.r(-1, 1)) * size * .24  # no rows
        turn = h.r(0, 6.28)
        verts, shades = [p + nr * r * height], [shade[1] + h.r(-.04, .04)]
        for rad, up, q in ((.62, .76, .72), (1.12, -.22, 0)):
            for k in range(sides):
                a = turn + 2 * math.pi * (k + (.5 if q == 0 else 0)) / sides
                verts.append(p + (u * math.cos(a) + w * math.sin(a)) * r * rad + nr * r * height * up)
                shades.append(shade[0] + (shade[1] - shade[0]) * q)
        faces = []
        for k in range(sides):
            m = (k + 1) % sides
            faces += [(0, 1 + k, 1 + m), (1 + k, 1 + sides + k, 1 + m), (1 + m, 1 + sides + k, 1 + sides + m)]
        h.add(verts, faces, shades, channel)
