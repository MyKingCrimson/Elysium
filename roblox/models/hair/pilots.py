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
CURTAIN = [(0, .52), (10, .48), (22, .42), (36, .34), (46, .24), (53, .04), (57, -.20), (62, -.40), (80, -.45), (180, -.48)]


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


def crown_side(x, az, drop, up=.13):
    """A guide of the back hair: it rises out of the hair beside the parting and rolls straight back over the crown,
    so the parting fades out under it instead of ending in a point. The outer guides slip under the side hair."""
    if abs((az + 180) % 360 - 180) < 115:
        return [top(x, -.20, .0), top(x * 1.12, -.08, up * .55), on(az, 54, up * .7)] + drop
    return [top(x, -.24, -.01), top(x * 1.1, -.02, up * .92), top(x * 1.35, .24, up), on(az, 54, up * .75)] + drop


@remake("SidePart")
def _(h):
    h.part = -20
    h.cap("soft", .03, segs=40, rings=8, shade=(.6, .54), inset=6)
    p = -.25
    # the neck: a short layer lying close to the head
    low = [[on(a, 40, .05), on(a, 64, .085), at(a, .06, .075), at(a, z, .035)] for a, z in ((70, .02), (92, -.05), (116, -.28), (148, -.45))]
    flow(h, round_back(low, [on(180, 40, .05), on(180, 64, .085), at(180, .06, .075), at(180, -.47, .035)]), 6, depth=.035, rings=8,
         taper=.62, tip=.2, curl=.15, sheen=2, widths=(1.2, 1, 1.3, .9), root=.6)
    # layers rolling back over the crown and down the back of the head
    flow(h, [
        [top(-.50, -.18, .0), on(-94, 50, .075), at(-104, .22, .085), at(-112, .0, .06)],
        [top(-.32, -.22, .0), top(-.40, .10, .10), on(-136, 54, .10), at(-140, .16, .10), at(-144, -.14, .06)],
        [top(-.10, -.24, .0), top(-.10, .10, .125), on(-176, 50, .11), at(180, .16, .105), at(176, -.20, .06)],
        [top(.14, -.24, .0), top(.20, .08, .125), on(142, 52, .105), at(138, .16, .10), at(134, -.14, .06)],
        [top(.38, -.24, .0), top(.46, -.06, .08), on(100, 54, .085), at(104, .18, .085), at(106, .02, .06)],
    ], 6, depth=.05, rings=14, taper=.6, curl=.25, sheen=.36, widths=(1.1, .9, 1.25, .8), lengths=(1, .9, .98, .88), fade=.1, tuck=(.03, .03))
    # the short side of the parting, tapering into a flat pointed sideburn
    flow(h, [
        [top(p + .03, -.47, .0), on(-38, 51, .055), at(-57, .29, .05), at(-70, .10, .035), at(-77, -.13, .015)],
        [top(p + .03, -.32, .05), on(-68, 47, .085), at(-84, .24, .075), at(-88, .06, .05), at(-86, -.10, .015)],
        [top(p + .03, -.12, .07), on(-96, 46, .09), at(-108, .24, .085), at(-108, .08, .06), at(-100, -.06, .02)],
    ], 2, depth=.045, rings=14, taper=.5, curl=.1, sheen=.36, widths=(1.3, 1), lengths=(1, .96), tuck=(0, .05))
    # one broad fringe from the parting, lying on the forehead, the rest following it
    flow(h, [
        [top(p - .05, -.46, .0), on(-34, 48, .035), on(-10, 56, .035), on(14, 60, .035), at(38, .27, .035), at(62, .11, .035), at(80, -.05, .025)],
        [top(p - .03, -.38, .03), on(-18, 38, .085), on(8, 42, .09), on(38, 52, .08), at(62, .25, .07), at(82, .08, .06), at(96, -.06, .035)],
        [top(p - .03, -.24, .05), top(-.10, -.30, .12), top(.12, -.28, .13), on(66, 46, .095), at(86, .22, .085), at(98, .08, .065), at(106, -.08, .035)],
        [top(p - .03, -.10, .04), top(-.10, -.12, .09), top(.12, -.08, .10), on(96, 46, .085), at(106, .22, .08), at(112, .06, .06), at(116, -.08, .035)],
    ], 5, depth=.045, rings=16, taper=.64, curl=.15, sheen=.42, widths=(1.7, .7, 1.3, .7, 1.2), over=.0, gather=.2, groups=2, tuck=(0, .05))


@remake("ChinBob")
def _(h):
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.5, .5))
    side = [
        [top(-.02, -.49, .0), on(17, 46, .045), at(37, .27, .045), at(51, .0, .045), at(58, -.30, .04), at(50, -.49, .01)],
        [top(-.02, -.36, .05), on(56, 46, .09), at(76, .14, .11), at(82, -.12, .13), at(82, -.38, .115), at(76, -.54, .015)],
        [top(-.02, -.16, .08), on(98, 46, .095), at(110, .12, .115), at(114, -.12, .135), at(114, -.38, .12), at(110, -.55, .015)],
    ]
    def fall(az, turn, low=0.0):  # every lock of the back drifts to the same side on its way down
        return [at(az + turn * .3, .12, .115 - low), at(az + turn * .6, -.12, .135 - low), at(az + turn, -.38, .12 - low), at(az + turn * 1.1, -.56, .01)]
    back = [
        crown_side(-.42, -84, fall(-88, 10, .035)),
        crown_side(-.24, -136, fall(-138, 24)),
        crown_side(.0, -180, fall(-180, 28)),
        crown_side(.24, -224, fall(-222, 24)),
        crown_side(.42, -276, fall(-272, 8, .035)),
    ]
    k = dict(rings=16, sheen=.33, taper=.8, tip=.5, lengths=(1,))
    flow(h, back, 7, depth=.06, curl=.2, widths=(1.2, 1, 1.25, .9, 1.3, 1, 1.15), fade=.06, **k)
    both(h, side, 3, depth=.055, over=.0, curl=0, widths=(1.4, .8, 1.2), fade=.08, tuck=(0, .045), **k)


@remake("LongWaves")
def _(h):
    h.cap(CURTAIN, .035, segs=40, rings=9, shade=(.55, .56))
    front = [
        [top(-.02, -.49, .0), on(20, 48, .05), at(42, .22, .05), at(58, -.18, .05), v(.44, -.58, -.70), v(.36, -.64, -1.05), v(.42, -.64, -1.46)],
        [top(-.02, -.36, .05), on(58, 46, .09), at(78, .12, .14), at(82, -.22, .16), v(.70, -.62, -.70), v(.62, -.68, -1.05), v(.60, -.67, -1.58)],
        [top(-.02, -.16, .08), on(98, 46, .10), at(108, .10, .16), at(102, -.24, .19), v(.94, -.54, -.70), v(.90, -.66, -1.05), v(.80, -.66, -1.50)],
    ]
    side = [
        crown_side(.44, 84, [at(90, .10, .125), at(99, -.26, .17), v(.90, .60, -.80), v(.88, .66, -1.2), v(.66, .66, -1.66)]),
        crown_side(.24, 136, [at(138, .10, .155), at(140, -.26, .20), v(.52, .70, -.82), v(.54, .73, -1.3), v(.38, .71, -1.80)]),
    ]
    middle = crown_side(.0, 180, [at(180, .10, .155), at(180, -.26, .20), v(0, .73, -.82), v(0, .76, -1.3), v(0, .73, -1.86)])
    flow(h, round_back(side, middle), 7, over=.5, depth=.08, rings=20, taper=.66, curl=.2, wave=(.085, 2.4, .05), sheen=.21,
         widths=(1.2, .6, 1.2, 1.9, 1.0, .6, 1.3), gather=.45, groups=3, fade=.1)
    both(h, front, 3, over=.0, depth=.06, rings=19, taper=.7, curl=.2, wave=(.075, 2.4, .05), sheen=.18, widths=(1.4, .8, 1.3), gather=.35, groups=1, fade=.08, tuck=(0, .05))


@remake("HighTail")
def _(h):
    h.cap("soft", .015, segs=40, rings=8, shade=(.56, .56), inset=7)
    T = on(180, 24, .13)
    d = direction(180, 24)
    guides = []
    for az in range(-180, 181, 15):  # swept up from an uneven hairline
        d0 = direction(az, h.line_pol(az) + 1 + 4.5 * math.cos(math.radians(az * 5.5)) * math.exp(-(az / 55) ** 2))
        guides.append([bend(d0, d, s, k) for s, k in ((0, .006), (.1, .035), (.28, .06), (.55, .095), (.78, .12), (.97, .115))])
    flow(h, guides, 13, depth=.035, rings=12, taper=.7, tip=.45, curl=0, root=.60, sheen=.40, lengths=(1,), fade=.35,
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
    h.cap(CURTAIN, .05, segs=40, rings=9, shade=(.48, .48))
    front = [
        [top(-.02, -.47, .01), on(24, 49, .075), at(47, .16, .085), at(57, -.18, .08), v(.40, -.60, -.72), v(.28, -.62, -1.42)],
        [top(-.02, -.30, .05), on(62, 46, .09), at(80, .12, .11), at(84, -.22, .15), v(.70, -.60, -.72), v(.62, -.62, -1.42)],
        [top(-.02, -.10, .08), on(100, 45, .10), at(108, .10, .13), at(104, -.24, .18), v(.98, -.53, -.72), v(.95, -.62, -1.42)],
    ]
    side = [
        crown_side(.44, 92, [at(98, .10, .10), at(106, -.26, .15), v(.86, .60, -.78), v(.80, .60, -1.60)], .07),
        crown_side(.24, 138, [at(141, .10, .13), at(143, -.26, .17), v(.46, .64, -.80), v(.44, .62, -1.66)], .07),
    ]
    back = round_back(side, crown_side(.0, 180, [at(180, .10, .13), at(180, -.26, .17), v(0, .66, -.80), v(0, .62, -1.70)], .07))
    under = [[np.array(p) * (.95, .95, 1) for p in g] for g in back]
    flow(h, under, 3, depth=.03, rings=6, taper=.9, tip=.6, root=.40, curl=0, lengths=(.72,), sheen=2)
    lines = tubes(h, back, 13, .088, rings=13, gather=.2, groups=4, wave=(.015, 1.5), root=.5, lengths=(1, .82, .93, .74, .88))
    beads = [lines[1], lines[5], lines[11]]
    for m in (list, mirror):  # four thick locs hang apart over each shoulder
        lines = tubes(h, m(front), 4, .098, rings=13, wave=(.015, 1.5), root=.5, lengths=(1, .76, .90, .68))
        beads.append(lines[0])
    for line in beads:
        a, b = line[-4], line[-3]
        h.ring((a + b) / 2, b - a, .096, .10, sides=10)


import curl_styles  # noqa: E402
import long_styles  # noqa: E402
import short_styles  # noqa: E402
import tied_styles  # noqa: E402

for _m in (long_styles, tied_styles, short_styles, curl_styles):
    for _name, _fn in _m.LOOKS.items():
        STYLES[_name]["fn"] = _fn
