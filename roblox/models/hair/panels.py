"""Whole pieces of a hairstyle, built from ribbons: draped hair, fringes, short layers.

Purpose: what the styles share, so every style has the same crown, outline and hems. Dependencies: kit.py, strands.py, numpy.
API: v, both, around, CURTAIN, SPLIT, HALF, upper, ends, drape, fringe, slick, strip, gathered, tail, bun.
Azimuths are signed: positive is +x, the viewer's right.
"""
from __future__ import annotations

import math

import numpy as np

from kit import at, bend, direction, on, smooth, top
from strands import flow, mirror

# Inner shell of hair that hangs past the jaw: closes every gap down to the nape, behind the face.
CURTAIN = [(0, .49), (10, .47), (22, .42), (36, .34), (46, .24), (53, .04), (57, -.20), (62, -.40), (80, -.45), (180, -.48)]
# Forehead of parted hair above bare cheeks.
SPLIT = [(0, .49), (10, .47), (22, .42), (36, .35), (48, .26), (60, .13), (72, .0), (84, .0), (100, -.06), (120, -.3), (150, -.44), (180, -.46)]
# Hair above the ears drawn back to a tie while the rest hangs loose.
HALF = [(0, .49), (10, .47), (22, .42), (36, .36), (50, .38), (62, .43), (90, .46), (120, .44), (150, .40), (180, .36)]
# Broad and narrow ribbons in turn; never three alike in a row.
MIX = (1.35, .7, 1.2, .85, 1.45, .65, 1.1)


def v(x, y, z):
    return np.array([x, y, z], float)


def both(h, guides, clumps, **kw):
    """The same panel on both sides of the head."""
    flow(h, guides, clumps, **kw)
    flow(h, mirror(guides), clumps, **kw)


def around(side, middle):
    """One panel round the head: the guides of one side front to back, the middle of the back, the other side mirrored."""
    return side + [middle] + mirror(side)[::-1]


def _mix(n):
    """n ribbon widths, the same on both sides of the middle."""
    half = [MIX[i % len(MIX)] for i in range(n // 2)]
    return half + ([1.6] if n % 2 else []) + half[::-1]


def upper(az, full=.12, part=0.0, open_front=True):
    """Root to temple of a guide: out of the parting (or the crown behind it), over the curve of the head, down to z .1."""
    a, s = abs(az), 1 if az >= 0 else -1
    r = float(np.interp(a, [50, 78, 96, 132, 180], [0, .30, .56, .84, 1]))
    y, x = -.49 + .53 * r, part * (1 - .6 * r)
    d = np.array([math.sin(math.radians(az)), -math.cos(math.radians(az))])
    if a < 62 and open_front:  # frames the face
        return [top(x - s * .02, y, .0), on(s * 20 + part * 30, 48, .045), at(s * 42, .22, .05)]
    if a < 62:  # beside a fringe, close to the temple
        full *= .62
    root = top(x + d[0] * .05 * r - s * .02 * (1 - r), y + d[1] * .05 * r, .0)
    out = .17
    return [root, top(x + d[0] * out, y + d[1] * out * r, .065 + .02 * r), on(az, 47, .80 * full), at(az, .12, full)]


def ends(az, z, full, back, tuck=.015, lean=0.0):
    """Temple to tip: a hem at height z above the shoulders, or on over the chest (or the back) when z lies lower.
    lean = degrees the back sweeps to one side on its way down."""
    lean *= float(np.interp(abs(az), [70, 130], [0, 1]))
    a, s = abs(az), 1 if az >= 0 else -1
    near = a < 62
    f = .055 if near else full * 1.08
    if z > -.62:
        if z > -.25:
            return [at(az + lean * .5, (z + .12) / 2, f * .9), at(az + lean, z, tuck)]
        return [at(az + lean * .5, -.14, f), at(az + lean * .8, (z - .14) / 2 - .02, f * .85), at(az * (.93 if near else 1) + lean, z, tuck)]
    if back:
        x, y = s * float(np.interp(a, [90, 132, 180], [.90, .52, 0])), float(np.interp(a, [90, 132, 180], [.66, .73, .75]))
        return [at(az, -.20, full * 1.35), v(x * .97, y - .02, -.56), v(x, y + .02, -.84), v(x, y + .03, (z - .84) / 2), v(x * (1 - .26 * min(1, max(0, -z - .9))), y, z)]
    x = s * float(np.interp(a, [56, 78, 96], [.45, .70, .92]))  # down close to the neck, then a finger clear of a breastplate (.60)
    return [at(az, -.20, f if near else full * 1.1), v(x, -.58, -.62), v(x * .97, -.66, -.84), v(x * .93, -.66, (z - .84) / 2), v(x * .86, -.655, z)]


def crown(x, y, z):
    """Height of the shell under parted hair: it swells under the parting, so no dark hole opens where the sides meet the back."""
    return .022 + .040 * math.exp(-(x / .15) ** 2) * float(smooth(-.52, -.34, y) * (1 - smooth(.10, .34, y)) * smooth(.45, .58, z))


def drape(h, front, back=None, full=.12, part=0.0, clumps=(3, 7), open_front=True, first=56, tuck=.015, inner=True, lean=0.0, widths=None, **kw):
    """Hair hanging from a parting all round the head. front, back = heights of the hem (front of the ears, middle of the back).
    Above the shoulders it is one panel; longer hair divides over the shoulders into two chest panels and one back panel.
    widths = ribbon widths all round, for hair above the shoulders."""
    back = front if back is None else back
    if inner:
        h.cap(CURTAIN if front < -.35 else SPLIT, (lambda x, y, z: crown(x - part * (1 - .6 * float(smooth(-.45, .04, y))), y, z)), segs=40, rings=10, shade=(.5, .60))
    k = dict(depth=.06, rings=15, taper=.7, curl=0.0, fade=.10, sheen=.33)
    k.update(kw)
    hem = lambda a: front + (back - front) * float(np.interp(a, [60, 130], [0, 1]))
    if min(front, back) > -.62:
        side = lambda s: [upper(s * a, full, part, open_front) + ends(s * a, hem(a), full, False, tuck, s * lean) for a in (first, 78, 98, 122, 150)]
        mid = upper(180, full, part) + ends(180, back, full, True, tuck, lean)
        n = 2 * clumps[0] + clumps[1]
        flow(h, side(1) + [mid] + side(-1)[::-1], n, over=.5, widths=widths or _mix(n), **k)
        return
    lens = k.pop("back", {})
    side = lambda s: [upper(s * a, full, part) + ends(s * a, back + (.22 if a < 100 else .06), full, True) for a in (93, 132)]
    flow(h, side(1) + [upper(180, full, part) + ends(180, back, full, True)] + side(-1)[::-1], clumps[1], over=.5,
         widths=_mix(clumps[1]), **{**({"tuck": (.075, .075), "tuck_root": 0.0} if front < -.62 else {}), **k, **lens})  # its edges slip under the chest panels
    for s in (1, -1):
        g = [upper(s * a, full, part, open_front) + ends(s * a, front, full, False) for a in (first, 78, 100)]
        flow(h, g, clumps[0], over=.0, widths=(1.4, .8, 1.25, .7), **{**k, "groups": 1, "gather": k.get("gather", 0) * .8})


def fringe(h, z=.2, spread=50, clumps=4, sweep=7.0, high=.05, root=-.16, sides=.0, part=0.0, **kw):
    """Hair combed forward over the forehead. sides = how much lower it hangs at the temples, sweep = degrees it leans."""
    g = []
    for t in (-1, -.5, 0, .5, 1):
        az = t * spread
        low = z - sides * abs(t) ** 2
        g.append([top(part + t * .16, root - .04 * (1 - abs(t)), .02), on(part * 40 + az * .8, 36, high + .04), on(az + sweep * .4, 53, high + .025), at(az + sweep, (low + .36) / 2, high + .01), at(az + sweep * 1.2, low, high * .6)])
    k = dict(depth=.05, rings=11, taper=.62, tip=.18, curl=.15, over=.36, fade=.12, sheen=.5, tuck=(.035, .035), widths=(1.0, 1.55, .8, 1.35, .7))
    k.update(kw)
    flow(h, g, clumps, **k)


def strip(h, points, width, face=None, **kw):
    """One loose ribbon along points; width in studs, laid flat on the head or facing `face`."""
    P = [np.asarray(p, float) for p in points]
    g = [[], [], []]
    for i, p in enumerate(P):
        t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        n = np.asarray(face, float) if face is not None else p * (1, 1, 1 if p[2] > .2 else 0)
        s = np.cross(t, n)
        s /= np.linalg.norm(s) + 1e-9
        for j, o in enumerate((-.5, 0, .5)):
            g[j].append(p + s * o * width)
    k = dict(depth=width * .25, rings=9, taper=.5, curl=0, over=.5, root_width=.6)
    k.update(kw)
    flow(h, g, 1, **k)


def slick(h, path, line="soft", clumps=9, high=.10, spread=112, middle=180, inner=.022, **kw):
    """Hair combed straight back from the hairline over the head; path(az) gives the rest of each guide from the back at that azimuth."""
    h.cap(line, inner, segs=40, rings=8, shade=(.55, .5), inset=1.5)
    g = []
    for t in (-1, -.8, -.55, -.28, 0, .28, .55, .8, 1):
        a = t * spread
        b = middle - t * (middle - 96) if t else middle  # where it arrives behind the ears
        d0, d1 = direction(a, h.line_pol(a, line) + 1), direction(b, 52)
        g.append([bend(d0, d1, q, k) for q, k in ((0, .02), (.12, .055), (.3, high * .85), (.55, high), (.8, high), (1, high))] + path(b))
    k = dict(depth=.055, rings=18, taper=.74, over=.5, fade=.3, sheen=.24, root=.58, curl=0, widths=_mix(clumps))
    k.update(kw)
    flow(h, g[::-1], clumps, **k)


def gather_guides(h, az, pol, line="soft", lift=.13, high=.095, peak=4.5, low=1):
    """The tie point and the guides from the whole hairline up to it."""
    T, d = on(az, pol, lift), direction(az, pol)
    g = []
    for k in range(26):  # one step past the full turn, so the seam overlaps
        a = az + 180 + k * 15  # the seam lies opposite the tie
        f = (a + 180) % 360 - 180
        start = h.line_pol(f, line) + low + peak * math.cos(math.radians(f * 5.5)) * math.exp(-(f / 55) ** 2)
        g.append([bend(direction(f, start), d, q, t) for q, t in ((0, .02), (.1, .05), (.28, .72 * high), (.55, high), (.78, (high + lift) / 2 + .01), (.97, lift - .015))])
    return T, g


def gathered(h, az=180, pol=24, line="soft", clumps=13, lift=.13, high=.095, peak=4.5, cap=True, low=1, **kw):
    """All hair combed from the hairline up to one point of the head; returns that point.
    peak = how far (degrees) the hairline dips in the middle of the forehead, low = degrees the ribbons start behind the hairline."""
    if cap:
        h.cap(line, .022, segs=40, rings=9, shade=(.56, .56), inset=3)
    T, g = gather_guides(h, az, pol, line, lift, high, peak, low)
    k = dict(depth=.035, rings=12, taper=.7, tip=.45, curl=0, root=.6, sheen=.4, lengths=(1,), fade=.35, over=.5, widths=_mix(clumps))
    k.update(kw)
    flow(h, g[::-1], clumps, **k)
    return T


def tail(h, C, R, clumps=8, tie=.122, flat=.8, channel="Swing", **kw):
    """Hair wrapped round the curve C (points) with radii R: a ponytail. A band sits at its start."""
    C = [np.asarray(c, float) for c in C]
    g = [[] for _ in range(9)]
    last = None
    for i, (c, r) in enumerate(zip(C, R)):
        t = C[min(i + 1, len(C) - 1)] - C[max(i - 1, 0)]
        t = t / np.linalg.norm(t)
        if last is None:
            last = np.cross(t, (1, 0, 0)) if abs(t[0]) < .8 else np.cross(t, (0, 1, 0))
        up = last - t * np.dot(last, t)
        up /= np.linalg.norm(up)
        last, side = up, np.cross(up, t)
        for k in range(9):
            a = 2 * math.pi * k / 8 + math.pi
            g[k].append(c + side * math.sin(a) * r * 1.1 - up * math.cos(a) * r * flat)
    k = dict(depth=.075, rings=16, taper=.8, curl=.1, sheen=.26, over=.5, fade=.25, widths=(1.1, .6, 1.2, .55, 1.3, .6, 1.1, .7), lengths=(.93, .84, 1, .88, 1, .86, .95, .82))
    k.update(kw)
    flow(h, g, clumps, axis=C, channel=channel, **k)
    if tie:
        t = C[1] - C[0]
        h.ring(C[0] + t * .4, t, tie, tie * .9, sides=12)


def bun(h, centre, axis, r, clumps=6, flat=.85, twist=170, tie=0.0, **kw):
    """A round knot: ribbons wound in one spiral from its base to its middle. axis points away from the head."""
    c, n = np.asarray(centre, float), np.asarray(axis, float)
    n = n / np.linalg.norm(n)
    e = np.cross(n, (0, 0, 1) if abs(n[2]) < .9 else (0, 1, 0))
    e /= np.linalg.norm(e)
    f = np.cross(n, e)
    g = []
    for k in range(9):
        row = []
        for q in (0, .2, .4, .6, .8, 1):
            p, a = math.radians(128 - 116 * q), 2 * math.pi * k / 8 + math.radians(twist) * q
            row.append(c + (e * math.cos(a) + f * math.sin(a)) * r * math.sin(p) + n * r * flat * math.cos(p))
        g.append(row)
    k = dict(depth=r * .30, rings=10, taper=.75, tip=.35, curl=0, sheen=.5, root=.6, fade=.6, lengths=(1,), widths=(1.2, .75))
    k.update(kw)
    flow(h, g, clumps, axis=[c - n * .01, c + n * .01], **k)
    if tie:
        h.ring(c - n * r * flat * .85, n, tie, tie * .7, sides=12)
