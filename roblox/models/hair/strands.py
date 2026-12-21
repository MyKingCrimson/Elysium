"""Flowing strands: hair modelled as wide, smooth clumps that share one surface instead of many loose locks.

Purpose: the shapes behind every flowing hairstyle. Dependencies: kit.py, numpy.
API: flow(hair, guides, clumps, ...), tubes(hair, guides, count, radius, ...), mirror(guides).

A style draws a few guide curves from root to tip. The surface through them carries every clump, so neighbours run
side by side, meet in a clean valley and never cross. Each clump is a rounded ridge that narrows to a curved point.
Vertex colours are painted for hair: dark roots and valleys, a soft band of light over the curve of the head.
"""
from __future__ import annotations

import math

import numpy as np

import kit

ACROSS = (-1.0, -.62, -.08, .5, 1.0)  # stations over a clump; the crest sits a little off centre, like combed hair
RISE = (0.0, .70, 1.0, .74, 0.0)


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
    w = turn / (turn.mean() + 1e-9) + .8
    c = np.concatenate([[0], np.cumsum((w[1:] + w[:-1]) / 2)])
    return np.interp(np.linspace(0, 1, n), c / c[-1], np.linspace(0, 1, len(c)))


def _paint(s: float, edge: float, sheen: float, tone: float, root: float) -> float:
    base = root + (.80 - root) * float(kit.smooth(0, .22, s))
    base += .20 * math.exp(-((s - sheen) / .13) ** 2) + .12 * float(kit.smooth(.6, 1, s))
    return (base + tone) * (1 - .22 * edge)


def flow(h, guides, clumps, depth=.075, rings=9, taper=.55, lengths=(1, .93, .98, .9), widths=(1, .78, 1.15, .88),
         curl=.5, lift=0.0, sheen=.3, root=.62, root_width=1.0, tip=0.0, channel="Hair", wave=(0.0, 1.0, 0.0), axis=None):
    """Lay `clumps` clumps over the surface through the guides (each a list of points, root first).
    taper = share of the length where a clump starts to narrow, curl = how far the points bend sideways (in half widths),
    wave = (studs, turns, phase) of a sideways wave shared by the whole panel, axis = curve the hair wraps round (a tail)."""
    N = 72
    P = np.array([kit.spline(g, N) for g in guides])
    core = None if axis is None else kit.spline(axis, N)
    w = np.array([widths[i % len(widths)] for i in range(clumps)], float)
    edges = np.concatenate([[0], np.cumsum(w)]) / w.sum()
    n = h.rings(rings)
    s = _stations(P, n)
    for k in range(clumps):
        mid, half = (edges[k] + edges[k + 1]) / 2, (edges[k + 1] - edges[k]) / 2
        L = lengths[k % len(lengths)]
        side = 1 if curl >= 0 else -1
        tone = (-.015, .01, 0, .015, -.01)[k % 5]
        verts, shades, faces = [], [], []
        curves = {}
        for t in ACROSS:
            pts = []
            for i, si in enumerate(s):
                q = max(0.0, (si - taper) / (1 - taper))
                narrow = (1 - (1 - tip) * q ** 1.7) * (root_width + (1.08 - root_width) * min(1, si / .3))
                u = mid + half * (t * narrow + side * abs(curl) * q ** 1.5 * .8)
                pts.append(_along(_across(P, u), np.array([si * L]))[0])
            curves[t] = np.array(pts)
        crest = curves[ACROSS[2]]
        for i in range(n):
            across = curves[1.0][i] - curves[-1.0][i]
            if i == n - 1 and tip <= 0:
                across = curves[1.0][i - 1] - curves[-1.0][i - 1]
            along = crest[min(i + 1, n - 1)] - crest[max(i - 1, 0)]
            nrm = np.cross(across, along)
            nrm /= np.linalg.norm(nrm) + 1e-9
            inner = np.array([0, 0, min(crest[i][2], .15)]) if core is None else _along(core, np.array([s[i] * L]))[0]
            if np.dot(nrm, crest[i] - inner) < 0:
                nrm = -nrm
            shift = np.zeros(3)
            if wave[0]:
                ax = across / (np.linalg.norm(across) + 1e-9)
                a = 2 * math.pi * (wave[1] * s[i] + wave[2])
                fade = float(kit.smooth(.15, .45, s[i]))
                shift = (nrm * math.sin(a) + ax * .5 * math.cos(a)) * wave[0] * fade
            wide = float(np.linalg.norm(across))
            d = min(depth, wide * .42) * (.55 + .45 * min(1, s[i] / .2))
            if i == n - 1 and tip <= 0:
                verts.append(crest[i] + shift + nrm * lift)
                shades.append(_paint(1, .2, sheen, tone, root))
                break
            for t, r in zip(ACROSS, RISE):
                verts.append(curves[t][i] + shift + nrm * (lift + d * r))
                shades.append(_paint(s[i], 1 - r, sheen, tone, root))
            verts.append((curves[-1.0][i] + curves[1.0][i]) / 2 + shift + nrm * (lift - d * .35))
            shades.append(.5)
        m = len(ACROSS) + 1
        full = n - 1 if tip <= 0 else n
        c0 = np.mean(verts[:m], 0)
        flip = np.dot(np.cross(np.array(verts[1]) - verts[0], np.array(verts[m]) - verts[0]), np.array(verts[2]) - verts[5]) > 0
        for i in range(full - 1):
            for j in range(m):
                a, b = i * m + j, i * m + (j + 1) % m
                faces.append((a, b, b + m, a + m) if flip else (a, a + m, b + m, b))
        end = (full - 1) * m
        if tip <= 0:
            for j in range(m):
                a, b = end + j, end + (j + 1) % m
                faces.append((a, b, len(verts) - 1) if flip else (a, len(verts) - 1, b))
        else:
            faces.append(tuple(range(end, end + m)) if flip else tuple(reversed(range(end, end + m))))
        faces.append(tuple(reversed(range(m))) if flip else tuple(range(m)))
        h.add(verts, faces, shades, channel)


def tubes(h, guides, count, radius, rings=9, sides=6, lengths=(1, .95, .98, .92), gather=0.0, groups=3, inset=.5, lift=0.0,
          sheen=.3, root=.62, channel="Hair", wave=(0.0, 1.0)):
    """Even, rounded strands (locs) side by side on the surface through the guides; gather pulls their ends into groups.
    Returns the middle line of every strand."""
    N = 72
    P = np.array([kit.spline(g, N) for g in guides])
    n = h.rings(rings)
    s = _stations(P, n)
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
            r = radius * (.6 + .4 * min(1, s[i] / .15)) * (1 - .22 * s[i]) * (.62 if i == n - 1 else 1)
            for j in range(sides):
                b = 2 * math.pi * (j + .5) / sides
                verts.append(c + (side * math.cos(b) + nrm * math.sin(b)) * r)
                shades.append(_paint(s[i], .5 - .5 * math.sin(b), sheen, 0, root))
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
