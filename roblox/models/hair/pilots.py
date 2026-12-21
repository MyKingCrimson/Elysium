"""Second look of the hairstyles (few wide strands, one flow): the pilot styles, replacing their first versions.

Dependencies: styles.py, strands.py, kit.py. Importing it swaps the styles in STYLES.
"""
from __future__ import annotations

import math

import numpy as np

from kit import at, bend, direction, on, top
from strands import flow, mirror, tubes
from styles import BOTH, STYLES, v


def remake(name):
    def wrap(fn):
        STYLES[name]["fn"] = fn
        return fn
    return wrap


def both(h, guides, clumps, **kw):
    """The same panel on both sides of the head, its points curling towards the back on each."""
    flow(h, guides, clumps, **kw)
    flow(h, mirror(guides), clumps, **kw)


def round_back(side, middle):
    """One panel round the back of the head: the guides of one side, the middle line, and the other side mirrored,
    so a lock covers the crown where the parting ends."""
    return side + [middle] + mirror(side)[::-1]


@remake("SidePart")
def _(h):
    h.part = -26
    h.cap("parted", .04, segs=40, rings=8, shade=(.72, .6))
    p = -.24
    # close sides and nape first: a short layer lying on the head
    nape = [[on(a, 44, .05), on(a, 68, .09), at(a, .02, .085), at(a * .985, z, .02)] for a, z in ((64, -.02), (88, -.06), (112, -.26), (146, -.44))]
    flow(h, round_back(nape, [on(180, 44, .05), on(180, 68, .09), at(180, .02, .085), at(180, -.47, .02)]), 9, depth=.05, rings=7, taper=.62, tip=.25, curl=.3, root=.6, sheen=.4)
    # the crown behind the parting
    flow(h, [
        [top(p, -.02, .09), on(-96, 44, .13), at(-108, .20, .12), at(-114, .0, .08)],
        [top(p, .06, .11), on(-140, 42, .15), at(-146, .16, .13), at(-150, -.12, .08)],
        [top(p + .06, .04, .12), on(178, 40, .16), at(178, .14, .14), at(178, -.18, .08)],
        [top(p + .10, -.02, .13), on(134, 40, .16), at(136, .16, .14), at(138, -.12, .08)],
        [top(p + .10, -.10, .13), on(96, 40, .15), at(106, .18, .13), at(112, .0, .08)],
    ], 6, depth=.08, rings=11, taper=.6, curl=.4)
    # the short side of the parting
    flow(h, [
        [top(p, -.52, .02), on(-44, 52, .09), at(-60, .27, .08), at(-76, .10, .06)],
        [top(p, -.32, .08), on(-70, 46, .12), at(-86, .22, .10), at(-98, .02, .07)],
        [top(p, -.04, .10), on(-104, 44, .13), at(-112, .18, .11), at(-120, -.02, .07)],
    ], 3, depth=.07, rings=10, taper=.58, curl=-.5, widths=(1, 1.25, .9))
    # the long side, swept over the forehead in one curve
    flow(h, [
        [top(p, -.52, .02), on(-6, 41, .08), on(24, 54, .09), at(50, .22, .08), at(76, .05, .06)],
        [top(p, -.38, .09), on(8, 32, .17), on(40, 47, .16), at(70, .22, .13), at(94, .02, .07)],
        [top(p, -.20, .11), top(.04, -.24, .20), on(72, 45, .17), at(92, .20, .14), at(108, -.02, .07)],
        [top(p, .02, .10), top(.06, .02, .15), on(104, 43, .15), at(114, .18, .13), at(122, -.06, .07)],
    ], 5, depth=.09, rings=13, taper=.6, curl=.45, widths=(1.2, .85, 1.25, .9, 1.05), sheen=.42)


@remake("ChinBob")
def _(h):
    h.cap("parted", .05, segs=40, rings=8, shade=(.66, .58))
    def side(d, z):
        return [
            [top(0, -.52, .02), on(24, 50, .09 - d), at(46, .17, .10 - d), at(55, -.14, .12 - d), at(50, z + .10, .05)],
            [top(0, -.38, .10), on(54, 45, .15 - d), at(72, .12, .17 - d), at(78, -.18, .18 - d), at(72, z + .03, .06)],
            [top(0, -.14, .12), on(94, 44, .16 - d), at(108, .10, .18 - d), at(110, -.20, .19 - d), at(106, z, .06)],
        ]
    def back(d, z):
        return round_back([
            [top(0, -.16, .11), on(84, 44, .15 - d), at(96, .10, .165 - d), at(98, -.20, .175 - d), at(94, z, .05)],
            [top(.02, -.04, .125), on(130, 44, .16 - d), at(138, .10, .18 - d), at(138, -.20, .19 - d), at(136, z - .02, .06)],
        ], [top(0, .0, .13), on(180, 44, .16 - d), at(180, .10, .18 - d), at(180, -.20, .19 - d), at(180, z - .02, .06)])
    flow(h, back(.05, -.47), 7, depth=.05, taper=.85, tip=.5, rings=7, root=.55, curl=0)
    both(h, side(.05, -.45), 2, depth=.05, taper=.85, tip=.5, rings=7, root=.55, curl=0)
    flow(h, back(0, -.52), 7, depth=.08, rings=12, taper=.68, tip=.14, curl=0, widths=(1, 1.2, .9, 1.25), lengths=(1, .97))
    both(h, side(0, -.50), 3, depth=.08, rings=12, taper=.68, tip=.14, curl=-.3, widths=(1.05, 1.25, .9), lengths=(1, .98))


@remake("LongWaves")
def _(h):
    h.cap("parted", .05, segs=40, rings=8, shade=(.66, .58))
    front = [
        [top(0, -.52, .02), on(24, 50, .09), at(47, .16, .10), at(58, -.18, .11), v(.50, -.60, -.70), v(.36, -.64, -1.05), v(.44, -.64, -1.42)],
        [top(0, -.38, .10), on(56, 45, .16), at(74, .12, .17), at(80, -.22, .17), v(.72, -.60, -.70), v(.60, -.66, -1.05), v(.60, -.66, -1.52)],
        [top(0, -.16, .12), on(92, 43, .17), at(100, .10, .19), at(98, -.24, .18), v(.92, -.52, -.70), v(.82, -.66, -1.05), v(.74, -.66, -1.44)],
    ]
    side = [
        [top(0, -.18, .11), on(88, 43, .16), at(102, .10, .18), at(110, -.26, .18), v(.86, .60, -.80), v(.80, .66, -1.2), v(.56, .66, -1.62)],
        [top(.02, -.04, .125), on(130, 43, .17), at(138, .10, .19), at(140, -.26, .20), v(.50, .70, -.82), v(.50, .72, -1.3), v(.34, .70, -1.80)],
    ]
    middle = [top(0, .0, .13), on(180, 43, .17), at(180, .10, .19), at(180, -.26, .20), v(0, .73, -.82), v(0, .75, -1.3), v(0, .72, -1.86)]
    flow(h, [[top(.1, .1, .02), on(100, 50, .08), at(100, .0, .08), at(102, -.56, .10)], [top(0, .1, .02), on(180, 50, .08), at(180, .0, .08), at(180, -.56, .10)],
             [top(-.1, .1, .02), on(-100, 50, .08), at(-100, .0, .08), at(-102, -.56, .10)]], 4, depth=.04, rings=5, taper=.9, tip=.7, root=.5, curl=0)
    flow(h, round_back(side, middle), 7, depth=.10, rings=16, taper=.66, curl=.35, wave=(.07, 1.7, .1), sheen=.17, widths=(1, 1.3, .9, 1.2), lengths=(.94, 1, .97, 1))
    both(h, front, 3, depth=.10, rings=16, taper=.68, curl=-.4, wave=(.06, 1.7, .35), sheen=.2, widths=(.95, 1.3, .9), lengths=(.95, 1, .93))


@remake("HighTail")
def _(h):
    h.cap("soft", .02, segs=40, rings=8, shade=(.6, .6))
    T = on(180, 24, .14)
    d = direction(180, 24)
    guides = []
    for az in range(-180, 181, 24):
        d0 = direction(az, h.line_pol(az) + 1)
        guides.append([bend(d0, d, s, k) for s, k in ((0, .0), (.2, .07), (.5, .10), (.75, .11), (.97, .12))])
    flow(h, guides, 13, depth=.045, rings=9, taper=.75, tip=.45, curl=0, root=.86, sheen=.42, widths=(1, 1.3, .85, 1.15), lengths=(1,))
    both(h, [[at(36, .39, .0), at(47, .24, .08), at(55, -.02, .11), at(55, -.24, .10), at(44, -.46, .10)],
             [at(54, .27, .0), at(64, .14, .09), at(70, -.06, .12), at(69, -.26, .11), at(54, -.48, .10)]], 1, depth=.07, taper=.45, curl=-.3, rings=11, root=.8, root_width=.5)
    C = [T, T + v(0, .15, .11), v(0, .78, .56), v(0, 1.0, .16), v(0, .94, -.45), v(0, .84, -.95), v(0, .90, -1.3)]
    R = (.10, .13, .25, .30, .27, .18, .10)
    tail = []
    for k in range(9):
        a = 2 * math.pi * k / 8 + math.pi
        g = []
        for i, (c, r) in enumerate(zip(C, R)):
            t = C[min(i + 1, 6)] - C[max(i - 1, 0)]
            up = np.cross(t, [1, 0, 0])
            up /= np.linalg.norm(up)
            g.append(c + v(1, 0, 0) * math.sin(a) * r * 1.1 - up * math.cos(a) * r * .8)
        tail.append(g)
    h.pivot = T
    flow(h, tail, 7, depth=.09, rings=16, taper=.68, curl=.35, axis=C, channel="Swing", sheen=.26, lengths=(1, .93, .97, .9), widths=(1.2, .9, 1.1))
    h.blob(T, (.12, .12, .10), bumps=0, rows=4, segs=10)
    h.ring(T + v(0, .06, .045), v(0, .15, .11), .135, .12, sides=12)


@remake("LongLocs")
def _(h):
    h.cap("parted", .05, segs=40, rings=8, shade=(.6, .52))
    front = [
        [top(0, -.50, .03), on(28, 48, .10), at(50, .16, .11), at(60, -.20, .11), v(.50, -.60, -.72), v(.46, -.62, -1.25)],
        [top(0, -.32, .10), on(62, 45, .13), at(78, .12, .14), at(82, -.24, .15), v(.74, -.58, -.72), v(.66, -.62, -1.30)],
        [top(0, -.14, .12), on(92, 44, .13), at(98, .10, .15), at(96, -.26, .16), v(.92, -.52, -.72), v(.82, -.62, -1.22)],
    ]
    side = [
        [top(0, -.10, .11), on(100, 44, .13), at(106, .10, .15), at(112, -.28, .16), v(.82, .60, -.78), v(.70, .60, -1.45)],
        [top(.02, -.02, .12), on(136, 44, .14), at(142, .10, .16), at(144, -.28, .17), v(.44, .64, -.80), v(.42, .62, -1.60)],
    ]
    middle = [top(0, .0, .13), on(180, 44, .14), at(180, .10, .16), at(180, -.28, .17), v(0, .66, -.80), v(0, .62, -1.64)]
    back = round_back(side, middle)
    under = [[np.array(p) * (.92, .92, 1) for p in g] for g in back]
    flow(h, under, 5, depth=.03, rings=6, taper=.9, tip=.6, root=.42, curl=0, lengths=(.86,))
    lines = tubes(h, back, 15, .076, rings=11, gather=.4, groups=4, wave=(.012, 1.5))
    beads = [lines[2], lines[7], lines[11]]
    for m in (list, mirror):
        lines = tubes(h, m(front), 5, .072, rings=11, gather=.35, groups=1, wave=(.012, 1.5))
        beads.append(lines[1])
    for line in beads:
        h.ring(line[-3], line[-2] - line[-4], .072, .09, sides=8)
