"""Cropped and short hairstyles. Dependencies: panels.py, strands.py, kit.py. Imported by styles.py."""
from __future__ import annotations

import math

import numpy as np

from kit import LINE, at, bend, direction, normal, on, top
from panels import _mix, drape, fringe, slick, v
from strands import braid, flow, pebbles

LOOKS: dict = {}


def look(name):
    def wrap(fn):
        LOOKS[name] = fn
        return fn
    return wrap


def hem(h, az, line="soft", over=1.5):
    """Polar angle of the hairline, a touch past it so the ends close on the skin."""
    return h.line_pol(az, line) + over


def clipped(h, line="soft", height=.022):
    """Clipped hair: a thin shell in the hair colour mixed with skin."""
    h.cap(line, height, channel="Stubble", segs=44, rings=9, shade=(.8, .95))


def back(h, full=.10, clumps=7, y=.02, line="soft", over=1.5, lean=10, first=66, **kw):
    """Short hair of the sides and the back: it rolls back over the crown (from the line y) and follows the head down to the hairline."""
    def one(a):
        s, b = (1 if a >= 0 else -1), abs(a)
        x = s * float(np.interp(b, [66, 90, 120, 150, 180], [.50, .47, .38, .22, 0]))
        lo = hem(h, a, line, over)
        k = float(np.interp(b, [66, 110], [.62, 1]))  # flatter over the ears
        turn = lean * float(np.interp(b, [80, 140], [0, 1]))
        start = [top(x, y - .12, -.01), top(x * 1.08, y + .10 * max(0, (b - 80) / 100), full * .8 * k)]
        return start + [on(a, 48, full * k), on(a + turn * .4, 48 + (lo - 48) * .45, full * .95 * k), on(a + turn * .8, 48 + (lo - 48) * .8, full * .7 * k), on(a + turn, lo, .012)]
    side = [one(a) for a in (first, 88, 118, 150)]
    k = dict(depth=.045, rings=13, taper=.68, tip=.25, curl=.1, fade=.12, sheen=.36, over=.5, widths=_mix(clumps), lengths=(1, .93, .98, .9))
    k.update(kw)
    flow(h, side + [one(180)] + [one(-a) for a in (150, 118, 88, first)], clumps, **k)


def forward(h, z=.30, y=.16, high=.08, spread=58, clumps=6, sweep=0.0, sides=.0, x=.42, **kw):
    """Hair of the top combed to the front, from the line y on the crown to the height z on the forehead."""
    g = []
    for t in (-1, -.6, 0, .6, 1):
        low = z - sides * abs(t) ** 2
        az, H = t * spread, high * (1 - .55 * t * t)  # the outer edges close down on the sides
        g.append([top(t * x, y, .0), top(t * x * 1.05, y - .24, H), on(az * .95 + sweep * .4, 45, H), at(az + sweep * .8, (low + .42) / 2, H * .8), at(az + sweep, low, .015)])
    k = dict(depth=.045, rings=13, taper=.68, tip=.3, curl=.1, fade=.15, sheen=.42, over=.5, widths=_mix(clumps), lengths=(1, .94, .98, .91), tuck=(.03, .03))
    k.update(kw)
    flow(h, g, clumps, **k)


def combed_back(h, heights, spread=54, clumps=7, end=62, x=1.0, line="soft", **kw):
    """The top hair combed up from the forehead and back; heights = six heights above the head from the hairline to the crown."""
    g = []
    for t in (-1, -.62, 0, .62, 1):
        a = t * spread
        b = 180 - t * 78
        k = 1 - .35 * abs(t) ** 2
        d0, d1 = direction(a, h.line_pol(a, line) + 1), direction(b, end)
        g.append([bend(d0, d1, q, H * k if i else H) for i, (q, H) in enumerate(zip((0, .10, .26, .5, .75, 1), heights))])
    k = dict(depth=.055, rings=16, taper=.74, tip=.35, curl=0, fade=.35, sheen=.26, root=.58, over=.5, widths=_mix(clumps), lengths=(1, .95, .98, .92))
    k.update(kw)
    flow(h, g[::-1], clumps, **k)


def spikes(h, rows, grow=1.0, rings=7, sides=8):
    """Thick smooth spikes with wide roots that run into one another. rows: (azimuth, polar angle, tip offset from the root, radius)."""
    for a, p, d, r in rows:
        root = on(a, p, -.05)
        n, d = normal(on(a, p, 0)), np.asarray(d, float) * grow
        C = np.array([root + n * np.linalg.norm(d) * .55 * math.sin(q * math.pi) * .45 + d * q for q in np.linspace(0, 1, rings)])
        T = np.gradient(C, axis=0)
        e = np.cross(n, d)  # across the plane the spike bends in
        e = e / np.linalg.norm(e) if np.linalg.norm(e) > .02 else v(1, 0, 0)
        verts, shades, faces = [], [], []
        for i in range(rings - 1):
            q = i / (rings - 1)
            t = T[i] / np.linalg.norm(T[i])
            f = np.cross(e, t)
            for k in range(sides):
                b = 2 * math.pi * k / sides
                R = r * (1 - q ** 1.15)
                verts.append(C[i] + (e * math.cos(b) + f * math.sin(b) * .72) * R)
                shades.append(.56 + .34 * q + .10 * (math.sin(b) if f[2] > 0 else -math.sin(b)))
        verts.append(C[-1])
        shades.append(.95)
        m = rings - 1
        for i in range(m - 1):
            faces += [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for k in range(sides)]
        faces += [((m - 1) * sides + k, (m - 1) * sides + (k + 1) % sides, m * sides) for k in range(sides)]
        v0, v1, v2 = verts[0], verts[1], verts[sides]
        if np.dot(np.cross(v1 - v0, v2 - v0), v0 - C[0]) < 0:
            faces = [f_[::-1] for f_ in faces]
        h.add(verts, faces, shades, "Hair")


def crest(h, heights, width=.15, start=50, end=-62, lean=.10, locks=7, n=36):
    """A solid fin of hair down the middle of the head, combed into broad locks; heights from the forehead to the nape."""
    V, S, F = [], [], []
    m = 9
    for i in range(n):
        q = i / (n - 1)
        pol = start + (end - start) * q
        a, up = (0 if pol >= 0 else 180), normal(on(0 if pol >= 0 else 180, abs(pol), 0))
        way = v(0, up[2], -up[1])  # towards the nape
        f = (q * locks) % 1  # each lock swells, then drops to a crease before the next
        swell = math.sin(math.pi * min(1, f * 1.12)) ** .6 if f < .89 else 0
        H = float(np.interp(q, np.linspace(0, 1, len(heights)), heights)) * (.80 + .20 * swell) * min(1, .15 + q * 9, .15 + (1 - q) * 9)
        W = width * (.80 + .20 * swell) * min(1, .5 + q * 6, .5 + (1 - q) * 6)
        for j in range(m):
            t = j / (m - 1) * 2 - 1
            k = 1 - abs(t) ** 1.5  # share of the height
            V.append(on(a, abs(pol), -.03) + v(math.copysign(1, t) * W * (1 - k ** 2.2) if t else 0, 0, 0) + up * (H + .03) * k + way * lean * k ** 1.6)
            S.append((.54 + .40 * k) * (.78 + .22 * swell))
    for i in range(n - 1):
        F += [(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for j in range(m - 1)]
    F += [tuple(range(m)), tuple(reversed(range((n - 1) * m, n * m)))]
    a, b, c = V[m * 4], V[m * 4 + 1], V[m * 5]
    if np.dot(np.cross(b - a, c - a), v(-1, 0, 0)) < 0:
        F = [f_[::-1] for f_ in F]
    h.add(V, F, S, "Hair")


# ---- cropped -------------------------------------------------------------------------------------
@look("Buzz")
def _(h):
    h.cap("soft", .026, channel="Stubble", rings=10, segs=48, shade=(.72, .9))


@look("BuzzPeak")
def _(h):
    h.cap("peak", .03, rings=9, segs=48, shade=(.6, .66))
    back(h, .05, 7, y=-.02, line="peak", depth=.018, taper=.9, tip=.8, over=0, lengths=(1,), fade=.4)
    forward(h, .38, y=.12, high=.055, spread=54, clumps=5, depth=.018, taper=.9, tip=.8, lengths=(1,), fade=.4)


@look("Crew")
def _(h):
    clipped(h, height=.026)
    combed_back(h, (.02, .09, .12, .10, .07, .02), spread=50, clumps=7, end=44, depth=.03)


@look("Caesar")
def _(h):
    h.cap("soft", .022, segs=40, rings=8, shade=(.55, .5), inset=3)
    back(h, .06, 8, depth=.028, tip=.5, taper=.8)
    forward(h, .30, high=.085, clumps=7, spread=56, depth=.035, tip=.6, taper=.8, lengths=(1, .97))


@look("FrenchCrop")
def _(h):
    clipped(h)
    forward(h, .25, y=.47, high=.14, clumps=7, spread=56, x=.46, depth=.06, taper=.6, tip=.1, curl=.3, lengths=(1, .88, .96, .84), rings=16)


@look("Tonsure")
def _(h):
    ringed(h, "tonsure", 38, .075, 13)


def ringed(h, line, start, full, clumps, over=3, spread=None, **kw):
    """A wreath of hair round a bare crown. spread = only from this azimuth backwards."""
    first = spread or 0
    azs = np.arange(first, 361 - first, 15 if spread else 15)
    g = []
    for a in azs:
        lo = h.line_pol(a, line) + over
        F = full if not spread else full * min(1, .25 + min(a - spread, 360 - spread - a) / 40)
        g.append([on(a, start, -.01), on(a, start + 9, F * .75), on(a + 4, start + (lo - start) * .5, F), on(a + 7, start + (lo - start) * .8, F * .7), on(a + 9, lo, .012)])
    if not spread:
        g.append(g[1])
    k = dict(depth=.04, rings=11, taper=.62, tip=.2, curl=.15, fade=.3, sheen=.34, widths=_mix(clumps), lengths=(1, .93, .97, .9))
    k.update(kw)
    flow(h, g, clumps, **k)


@look("Balding")
def _(h):
    line = [(0, .5), (60, .34), (68, .26), (76, .12), (86, .03), (100, -.02), (118, -.28), (150, -.42), (180, -.44)]
    ringed(h, line, 50, .075, 11, spread=72, over=4)


@look("RatTail")
def _(h):
    h.cap("soft", .03, segs=40, rings=8, shade=(.55, .5), inset=2)
    back(h, .05, 7, depth=.022, tip=.5, taper=.8)
    forward(h, .34, high=.065, clumps=6, depth=.025, tip=.5, taper=.8)
    braid(h, [at(150, -.28, .02), v(.36, .69, -.50), v(.38, .72, -.80), v(.38, .70, -1.15)], .15, turns=5, face=v(0, 1, 0), sides=5)


# ---- short ---------------------------------------------------------------------------------------
def neat_side(h, s=-1, p=-.25, full=.085):
    """The short side of a parting, combed down to a flat pointed sideburn."""
    q = lambda *a: [np.array(x) * (1 if s < 0 else -1, 1, 1) for x in a]
    g = [q(top(p, -.46, .0), on(-42, 47, .055), at(-60, .27, .05), at(-70, .12, .035), at(-77, -.02, .012)),
         q(top(p, -.30, .05), on(-70, 46, full), at(-82, .24, full * .9), at(-86, .10, .05), at(-86, -.01, .012)),
         q(top(p, -.12, .07), on(-98, 46, full), at(-108, .22, full), at(-108, .06, .06), at(-106, -.10, .012))]
    flow(h, g if s < 0 else g[::-1], 3, over=.0 if s < 0 else 1.0, depth=.04, rings=13, taper=.62, tip=.15, curl=0, sheen=.36, fade=.12, widths=(1.3, .8, 1.1), tuck=(0, .04))


@look("SidePart")
def _(h):
    h.part = -20
    h.cap("soft", .022, segs=40, rings=9, shade=(.55, .5), inset=2)
    p = -.25
    neat_side(h, -1, p)
    # one broad fringe from the parting, lying on the forehead, the rest following it
    flow(h, [
        [top(p, -.46, .0), on(-24, 49, .05), on(4, 54, .05), on(26, 58, .045), at(46, .25, .04), at(64, .12, .035), at(78, -.01, .012)],
        [top(p, -.36, .04), on(-14, 38, .10), on(14, 43, .11), on(42, 51, .095), at(64, .24, .08), at(80, .10, .055), at(88, -.02, .012)],
        [top(p, -.22, .05), top(-.06, -.30, .13), top(.16, -.27, .14), on(68, 46, .105), at(86, .22, .09), at(96, .06, .06), at(102, -.06, .012)],
        [top(p, -.08, .04), top(-.06, -.12, .10), top(.16, -.08, .115), on(98, 46, .10), at(108, .20, .09), at(114, .04, .06), at(118, -.22, .012)],
    ], 5, depth=.045, rings=16, taper=.70, tip=.15, curl=.05, sheen=.42, fade=.12, widths=(1.7, .7, 1.3, .7, 1.2), over=.0, tuck=(0, .04))
    back(h, .115, 7, y=-.08, first=100, lean=12)


@look("EmoFringe")
def _(h):
    h.part = 18
    h.cap("soft", .022, segs=40, rings=9, shade=(.55, .5), inset=2)
    neat_side(h, 1, -.22)
    p = .22
    flow(h, [  # the fringe hangs over one eye
        [top(p, -.46, .0), on(20, 49, .05), on(-2, 58, .06), at(-20, .16, .07), at(-34, .02, .07), at(-44, -.08, .05)],
        [top(p, -.38, .04), on(8, 40, .10), on(-20, 50, .11), at(-40, .18, .10), at(-52, .0, .09), at(-58, -.16, .05)],
        [top(p, -.24, .05), top(.02, -.32, .13), on(-52, 46, .12), at(-68, .18, .10), at(-74, -.04, .08), at(-76, -.24, .04)],
        [top(p, -.10, .04), top(.02, -.12, .10), on(-88, 46, .11), at(-98, .18, .10), at(-100, -.04, .08), at(-100, -.20, .03)],
    ], 5, depth=.05, rings=16, taper=.62, tip=0, curl=.15, sheen=.36, fade=.12, widths=(1.7, .7, 1.3, .8, 1.2), over=.0, tuck=(0, .03), lengths=(1, .92, 1, .9, .96))
    back(h, .12, 7, y=-.08, first=100, lean=-12)


@look("SlickBack")
def _(h):
    slick(h, lambda b: [at(b, .10, .10), at(b, -.18, .085), at(b, -.46 if b > 120 and b < 240 else -.16, .02)], "soft", 9, high=.10, spread=104, rings=17, taper=.8, tip=.4, sheen=.30)


@look("Quiff")
def _(h):
    clipped(h)
    combed_back(h, (.02, .22, .27, .16, .11, .03), spread=48, clumps=6, end=50, depth=.07, taper=.66, tip=.15, curl=.1)


@look("Pompadour")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.55, .5), inset=2)
    back(h, .06, 8, y=.06, first=62, depth=.03, tip=.5, taper=.8, lean=0)
    combed_back(h, (.02, .25, .33, .27, .17, .05), spread=54, clumps=7, end=58, depth=.05, taper=.8, tip=.5)


@look("SweptUndercut")
def _(h):
    clipped(h)
    p = -.34
    flow(h, [  # long top hair swept from one side to the other
        [top(p, -.44, .0), on(-16, 44, .10), on(12, 47, .12), on(38, 54, .10), at(58, .20, .10), at(72, .04, .09)],
        [top(p, -.30, .03), top(-.16, -.36, .14), top(.12, -.36, .17), on(56, 46, .14), at(72, .20, .13), at(82, .0, .10)],
        [top(p, -.08, .03), top(-.16, -.10, .14), top(.14, -.10, .17), on(90, 44, .14), at(92, .22, .13), at(94, .02, .10)],
        [top(p, .18, .02), top(-.16, .16, .11), top(.14, .16, .14), on(124, 46, .12), at(120, .24, .12), at(116, .06, .09)],
        [top(p, .40, .0), top(-.12, .42, .06), top(.14, .44, .08), on(148, 50, .07), at(140, .28, .07), at(134, .16, .05)],
    ], 7, depth=.065, rings=16, taper=.64, tip=.05, curl=.15, sheen=.36, fade=.15, widths=(1.5, .7, 1.3, .8, 1.2, .7, 1.1), over=.0, lengths=(1, .9, 1, .92))


@look("Spiky")
def _(h):
    h.cap("soft", .03, segs=36, rings=7, shade=(.55, .5), inset=2)
    back(h, .07, 7, y=.1, depth=.04, taper=.55, tip=0, rings=10)
    rows = [(0, 44, v(.02, -.16, .30), .21), (-28, 48, v(-.10, -.16, .24), .19), (30, 48, v(.12, -.14, .26), .19), (-62, 46, v(-.20, -.04, .20), .19), (62, 46, v(.20, -.04, .22), .19),
            (-14, 18, v(-.06, -.10, .40), .22), (70, 20, v(.12, -.04, .38), .22), (-86, 22, v(-.14, -.02, .36), .21), (-104, 46, v(-.24, .08, .16), .19), (104, 46, v(.24, .08, .18), .19),
            (178, 18, v(.02, .06, .38), .22), (150, 42, v(.10, .20, .24), .21), (-150, 42, v(-.10, .20, .22), .21), (180, 40, v(.0, .22, .26), .21)]
    spikes(h, rows, 1.35)


@look("Tousled")
def _(h):
    h.cap("soft", .022, segs=40, rings=8, shade=(.55, .5), inset=2)
    back(h, .13, 7, y=.06, depth=.07, taper=.5, tip=0, curl=.5, lengths=(1, .84, .95, .8), lean=16)
    forward(h, .24, high=.15, clumps=6, sweep=12, depth=.08, taper=.5, tip=0, curl=.5, lengths=(1, .84, .95, .8), rings=14)


@look("Bedhead")
def _(h):
    h.cap("soft", .022, segs=36, rings=7, shade=(.55, .5), inset=2)
    back(h, .13, 6, y=.06, depth=.07, taper=.48, tip=0, curl=-.5, lengths=(1, .82, .95), rings=11, lean=-18)
    forward(h, .28, high=.13, clumps=5, sweep=-14, depth=.08, taper=.5, tip=0, curl=-.5, lengths=(.96, .82, 1), rings=12)
    spikes(h, [(-70, 40, v(-.28, .06, .12), .20), (78, 44, v(.26, .10, .10), .19), (14, 20, v(.20, -.06, .28), .20), (150, 28, v(.16, .16, .24), .20),
               (215, 34, v(-.20, .22, .14), .21), (-30, 26, v(-.20, -.08, .22), .18)], 1.3)


@look("BowlCut")
def _(h):
    line = [(0, .40), (46, .34), (60, .16), (70, .06), (180, .02)]
    clipped(h)
    h.cap(line, .022, segs=40, rings=8, shade=(.5, .5), inset=4)
    drape(h, .06, -.04, full=.11, clumps=(2, 7), open_front=False, first=50, inner=False, taper=.94, tip=.9, curl=0, tuck=.07, depth=.045)
    fringe(h, .205, 48, 4, tip=.9, taper=.94, curl=0, high=.09, sides=.08)


@look("Fauxhawk")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.6, .55), inset=2)
    back(h, .045, 8, y=.0, first=60, depth=.025, tip=.5, taper=.8, lean=0)
    crest(h, (.16, .26, .30, .28, .22, .14, .06), width=.20, start=50, end=-60, lean=.08)


@look("FlatTop")
def _(h):
    clipped(h)
    n, V, S = 32, [], []
    plan = [on(360 * i / n, 46, .0) * (1, 1, 0) for i in range(n)]
    level = .80
    for q, out, shade in ((0, -.015, .56), (.16, .015, .58), (.55, .03, .62), (.92, .035, .66), (1, .015, .74)):  # grown straight up from the fade, cut level
        for i, p in enumerate(plan):
            low = at(360 * i / n, float(np.interp(h.fold(360 * i / n), *zip(*LINE["top"]))) - .10, 0)
            u = p / np.linalg.norm(p)
            r = np.linalg.norm(low[:2]) + (np.linalg.norm(p) + .03 - np.linalg.norm(low[:2])) * min(1, q * 2)
            V.append(u * (r + out) + v(0, 0, low[2] + (level - low[2]) * q))
            S.append(shade)
    V.append(v(0, 0, level + .01))
    S.append(.78)
    F = [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for r in range(4) for i in range(n)]
    F += [(4 * n + i, 4 * n + (i + 1) % n, 5 * n) for i in range(n)]
    h.add(V, F, S, "Hair")
    P, N = [], []
    for k, z in enumerate((.35, .46, .57, .68, .765)):
        for i in range(30):
            p = on(360 * (i + .5 * (k % 2)) / 30, 46, .0) * (1, 1, 0)
            u = p / np.linalg.norm(p)
            P.append(p + u * (.045 if z > .4 else .02) + v(0, 0, z))
            N.append(u + v(0, 0, .5 if k == 4 else 0))
    for i in range(34):
        a, r = i * 2.39996, .50 * math.sqrt((i + .5) / 34)
        P.append(v(math.cos(a) * r, math.sin(a) * r, level))
        N.append(v(0, 0, 1))
    pebbles(h, P, .085, N, height=.34, sides=5)


@look("Pixie")
def _(h):
    h.part = 12
    h.cap("soft", .022, segs=40, rings=9, shade=(.55, .5), inset=2)
    neat_side(h, 1, -.16, .10)
    p = .16
    flow(h, [
        [top(p, -.46, .0), on(12, 50, .05), on(-12, 57, .055), at(-30, .24, .05), at(-46, .14, .045), at(-58, .04, .02)],
        [top(p, -.36, .04), on(2, 38, .11), on(-26, 48, .11), at(-50, .22, .095), at(-66, .06, .07), at(-74, -.10, .02)],
        [top(p, -.22, .05), top(-.06, -.28, .13), on(-62, 44, .12), at(-80, .20, .10), at(-88, .02, .07), at(-90, -.14, .02)],
        [top(p, -.08, .04), top(-.06, -.10, .11), on(-94, 46, .11), at(-104, .18, .10), at(-108, .0, .07), at(-110, -.16, .012)],
    ], 6, depth=.05, rings=14, taper=.55, tip=0, curl=.3, sheen=.40, fade=.12, widths=(1.5, .8, 1.2, .7, 1.2, .8), over=.0, tuck=(0, .04), lengths=(1, .88, .97, .86))
    back(h, .125, 7, y=-.08, first=100, lean=-14, taper=.55, tip=0, curl=-.25, over=2)


@look("Shaggy")
def _(h):
    h.cap("soft", .022, segs=40, rings=9, shade=(.5, .5), inset=2)
    back(h, .14, 7, y=.10, depth=.07, taper=.52, tip=0, curl=.35, over=8, lengths=(1, .86, .95, .82))
    forward(h, .10, y=.20, high=.12, clumps=7, spread=66, sides=.10, depth=.07, taper=.55, tip=0, curl=.35, lengths=(1, .86, .95, .82), rings=15)


@look("SpikyLong")
def _(h):
    drape(h, -.90, -1.35, full=.14, clumps=(2, 7), open_front=False, first=50, taper=.42, curl=.3, lengths=(1, .8, .92), depth=.09, rings=12)
    spikes(h, [(0, 10, v(.04, .0, .46), .23), (-50, 34, v(-.26, -.10, .30), .22), (50, 34, v(.26, -.10, .32), .22), (-95, 42, v(-.46, .06, .16), .23), (95, 42, v(.46, .06, .18), .23),
               (-132, 40, v(-.38, .30, .20), .25), (132, 40, v(.38, .30, .18), .25), (180, 34, v(.02, .40, .34), .26)], 1.25)
    fringe(h, .16, 50, 4, sides=.08, taper=.4, tip=0, curl=.2, lengths=(1, .82, .94), high=.09, depth=.07, rings=9)
