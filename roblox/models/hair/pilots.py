"""Second look of the hairstyles (few wide ribbons, one flow): the pilot styles, replacing their first versions.

Dependencies: styles.py, strands.py, kit.py. Importing it swaps the styles in STYLES.
"""
from __future__ import annotations

import math

import numpy as np

from kit import at, bend, direction, on, top
from strands import flow, mirror, tubes
from styles import STYLES, v

# Inner shell of hair that hangs past the jaw: closes every gap down to the nape, behind the face.
CURTAIN = [(0, .52), (10, .48), (22, .42), (36, .34), (48, .22), (58, .02), (66, -.34), (80, -.44), (180, -.48)]


def remake(name):
    def wrap(fn):
        STYLES[name]["fn"] = fn
        return fn
    return wrap


def both(h, guides, clumps, **kw):
    """The same panel on both sides of the head."""
    flow(h, guides, clumps, **kw)
    flow(h, mirror(guides), clumps, **kw)


def round_back(side, middle):
    """One panel round the back of the head: the guides of one side, the middle line, and the other side mirrored,
    so a ribbon covers the crown where the parting ends."""
    return side + [middle] + mirror(side)[::-1]


@remake("SidePart")
def _(h):
    h.part = -20
    h.cap("soft", .03, segs=40, rings=8, shade=(.62, .56), inset=5)
    p = -.25
    # sides and nape: short, lying close to the head
    low = [[on(a, 40, .05), on(a, 64, .085), at(a, .06, .075), at(a, z, .045)] for a, z in ((66, .0), (90, -.04), (114, -.26), (148, -.44))]
    flow(h, round_back(low, [on(180, 40, .05), on(180, 64, .085), at(180, .06, .075), at(180, -.46, .045)]), 9, depth=.035, rings=7,
         taper=.7, tip=.5, over=.5, curl=0, sheen=.12, widths=(1.1, .7, 1.2, .6, 1.4), root=.6)
    # the crown, combed down over the back
    flow(h, [
        [top(p, -.06, .075), on(-98, 42, .10), at(-110, .24, .095), at(-114, .04, .05)],
        [top(p + .02, .02, .09), on(-140, 40, .11), at(-146, .20, .10), at(-148, -.10, .045)],
        [top(p + .06, .03, .10), on(178, 38, .12), at(178, .20, .105), at(178, -.16, .045)],
        [top(p + .06, -.06, .095), on(136, 38, .125), at(138, .20, .105), at(138, -.10, .045)],
        [top(p + .06, -.14, .10), on(100, 38, .135), at(108, .22, .10), at(112, .02, .05)],
    ], 7, depth=.05, rings=11, taper=.62, tip=.2, over=.5, curl=0, sheen=.36, gather=.15, groups=3)
    # the short side of the parting
    flow(h, [
        [top(p, -.47, .03), on(-40, 53, .075), at(-58, .26, .07), at(-75, .08, .045)],
        [top(p, -.32, .06), on(-68, 46, .10), at(-86, .22, .085), at(-98, .0, .05)],
        [top(p, -.08, .075), on(-102, 42, .105), at(-112, .20, .09), at(-120, -.02, .05)],
    ], 3, depth=.05, rings=10, taper=.6, tip=.15, curl=.2, sheen=.4, widths=(1, .55, 1.2))
    # one broad fringe from the parting across the forehead, the rest following it
    flow(h, [
        [top(p, -.47, .03), on(-16, 46, .085), on(12, 58, .085), at(38, .28, .08), at(62, .12, .065), at(80, -.02, .04)],
        [top(p, -.38, .06), on(2, 34, .14), on(34, 50, .13), at(62, .24, .105), at(82, .08, .07), at(96, -.06, .04)],
        [top(p, -.22, .08), top(.02, -.26, .15), on(66, 44, .14), at(86, .22, .11), at(100, .08, .075), at(108, -.08, .04)],
        [top(p, .02, .055), top(.04, .0, .09), on(104, 41, .11), at(110, .22, .10), at(116, .06, .07), at(120, -.08, .045)],
    ], 6, depth=.06, rings=13, taper=.62, curl=.2, sheen=.42, widths=(1.7, .6, 1.2, .5, 1.1, .8), over=.0, gather=.2, groups=2)


@remake("ChinBob")
def _(h):
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.55, .56))
    side = [
        [top(0, -.49, .03), on(24, 50, .085), at(46, .17, .085), at(56, -.12, .10), at(57, -.36, .085), at(50, -.49, .035)],
        [top(0, -.36, .06), on(56, 45, .12), at(76, .12, .125), at(82, -.14, .14), at(82, -.38, .11), at(76, -.52, .04)],
        [top(0, -.14, .08), on(98, 43, .13), at(110, .10, .135), at(112, -.14, .145), at(112, -.38, .115), at(108, -.53, .04)],
    ]
    back = round_back([
        [top(0, -.16, .07), on(86, 43, .115), at(98, .10, .125), at(100, -.14, .135), at(100, -.38, .105), at(96, -.53, .03)],
        [top(.01, -.06, .085), on(132, 42, .125), at(138, .10, .135), at(140, -.14, .145), at(140, -.38, .115), at(138, -.54, .04)],
    ], [top(0, -.03, .09), on(180, 41, .125), at(180, .10, .14), at(180, -.14, .15), at(180, -.38, .12), at(180, -.54, .04)])
    k = dict(depth=.06, rings=13, taper=.8, tip=.55, sheen=.33, lengths=(1,), fade=.16)
    flow(h, back, 9, over=.5, curl=0, widths=(1.2, .6, 1.1, .5, 1.6, .7, 1.0, .55, 1.25), **k)
    both(h, side, 4, over=.0, curl=0, widths=(1.3, .55, 1.15, .8), **k)


@remake("LongWaves")
def _(h):
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.55, .56))
    front = [
        [top(0, -.49, .03), on(24, 50, .085), at(46, .17, .085), at(57, -.16, .10), v(.46, -.60, -.70), v(.36, -.64, -1.05), v(.42, -.64, -1.46)],
        [top(0, -.36, .06), on(58, 45, .12), at(78, .12, .14), at(82, -.22, .16), v(.70, -.62, -.70), v(.62, -.68, -1.05), v(.60, -.67, -1.58)],
        [top(0, -.14, .08), on(98, 42, .13), at(108, .10, .16), at(102, -.24, .19), v(.94, -.54, -.70), v(.90, -.66, -1.05), v(.80, -.66, -1.50)],
    ]
    side = [
        [top(0, -.16, .07), on(86, 42, .12), at(98, .10, .15), at(106, -.26, .18), v(.90, .60, -.80), v(.88, .66, -1.2), v(.66, .66, -1.66)],
        [top(.01, -.06, .085), on(132, 41, .13), at(138, .10, .17), at(140, -.26, .20), v(.52, .70, -.82), v(.54, .73, -1.3), v(.38, .71, -1.80)],
    ]
    middle = [top(0, -.03, .09), on(180, 40, .13), at(180, .10, .17), at(180, -.26, .20), v(0, .73, -.82), v(0, .76, -1.3), v(0, .73, -1.86)]
    flow(h, round_back(side, middle), 9, over=.5, depth=.075, rings=17, taper=.66, curl=.2, wave=(.085, 2.4, .05), sheen=.155,
         widths=(1.2, .6, 1.1, .5, 1.6, .7, 1.0, .55, 1.25), gather=.45, groups=3, fade=.1)
    both(h, front, 4, over=.0, depth=.075, rings=17, taper=.7, curl=.2, wave=(.075, 2.4, .05), sheen=.18, widths=(1.35, .6, 1.2, .8), gather=.35, groups=1, fade=.1)


@remake("HighTail")
def _(h):
    h.cap("soft", .015, segs=40, rings=8, shade=(.56, .56), inset=3)
    T = on(180, 24, .13)
    d = direction(180, 24)
    guides = []
    for az in range(-180, 181, 20):  # swept up from an uneven hairline
        d0 = direction(az, h.line_pol(az) + 1.5 + 1.6 * math.sin(math.radians(az * 3 + 40)))
        guides.append([bend(d0, d, s, k) for s, k in ((0, .006), (.1, .035), (.28, .065), (.55, .085), (.78, .10), (.97, .11))])
    flow(h, guides, 14, depth=.035, rings=9, taper=.7, tip=.45, curl=0, root=.60, sheen=.40, lengths=(1,), fade=.35,
         widths=(1.3, .6, 1.1, .5, 1.2, .7, 1.0), over=.5)
    # a lock in front of each ear, lying along the cheek
    both(h, [[at(50, .30, .0), at(55, .14, .03), at(60, -.08, .035), at(61, -.28, .035), at(53, -.47, .04)],
             [at(68, .10, .0), at(71, .02, .03), at(76, -.12, .035), at(75, -.30, .035), at(63, -.50, .04)]],
         2, depth=.04, taper=.45, curl=-.3, rings=9, root=.6, root_width=.7, widths=(1.3, .7), sheen=.3)
    C = [T, T + v(0, .15, .11), v(0, .76, .57), v(0, 1.0, .20), v(0, .97, -.35), v(0, .86, -.90), v(0, .92, -1.42)]
    R = (.10, .125, .25, .32, .30, .20, .015)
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
    flow(h, tail, 8, depth=.075, rings=16, taper=.8, curl=.1, axis=C, channel="Swing", sheen=.26, over=.5, fade=.25,
         widths=(1.1, .6, 1.2, .55, 1.3, .6, 1.1, .7), lengths=(.93, .84, 1, .88, 1, .86, .95, .82))
    h.blob(T, (.12, .12, .10), bumps=0, rows=4, segs=10)
    h.ring(T + v(0, .06, .045), v(0, .15, .11), .122, .11, sides=12)


@remake("LongLocs")
def _(h):
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.5, .5))
    front = [
        [top(0, -.48, .03), on(26, 49, .085), at(48, .16, .09), at(58, -.18, .10), v(.48, -.60, -.72), v(.46, -.63, -1.30)],
        [top(0, -.32, .055), on(62, 45, .11), at(80, .12, .12), at(84, -.22, .15), v(.74, -.60, -.72), v(.66, -.64, -1.36)],
        [top(0, -.12, .07), on(100, 43, .12), at(108, .10, .14), at(104, -.24, .18), v(.96, -.53, -.72), v(.84, -.63, -1.28)],
    ]
    side = [
        [top(0, -.14, .07), on(92, 43, .115), at(100, .10, .13), at(108, -.26, .16), v(.86, .60, -.78), v(.74, .60, -1.48)],
        [top(.01, -.05, .08), on(134, 42, .12), at(140, .10, .145), at(142, -.26, .17), v(.46, .64, -.80), v(.44, .62, -1.60)],
    ]
    middle = [top(0, -.02, .085), on(180, 41, .12), at(180, .10, .145), at(180, -.26, .17), v(0, .66, -.80), v(0, .62, -1.64)]
    back = round_back(side, middle)
    under = [[np.array(p) * (.92, .92, 1) for p in g] for g in back]
    flow(h, under, 4, depth=.03, rings=6, taper=.9, tip=.6, root=.40, curl=0, lengths=(.8,), sheen=2)
    lines = tubes(h, back, 15, .078, rings=11, gather=.35, groups=4, wave=(.012, 1.5), root=.5, lengths=(1, .84, .95, .78, .9))
    beads = [lines[1], lines[6], lines[12]]
    for m in (list, mirror):
        lines = tubes(h, m(front), 6, .074, rings=11, gather=.3, groups=1, wave=(.012, 1.5), root=.5, lengths=(.92, 1, .88, .97, .9, .94))
        beads.append(lines[1])
    for line in beads:
        a, b = line[-4], line[-3]
        h.ring((a + b) / 2 + (0, math.copysign(.012, a[1]), 0), b - a, .084, .10, sides=10)
