"""Draped hairstyles: parted, with bangs, long, waved. Dependencies: panels.py, strands.py, kit.py. Imported by styles.py."""
from __future__ import annotations

import math

from kit import at, on, top
from panels import CURTAIN, SPLIT, crown, drape, ends, fringe, slick, upper, v
from strands import flow, mirror

LOOKS: dict = {}


def look(name):
    def wrap(fn):
        LOOKS[name] = fn
        return fn
    return wrap


# Ribbons round the head from one cheek to the other: broad and narrow falls at the back, no even fluting.
UNEVEN = (1.1, .8, 1.2, .55, 1.9, .6, 1.35, 2.0, .7, 1.1)


# ---- parted -------------------------------------------------------------------------------------
@look("ChinBob")
def _(h):
    drape(h, -.49, -.54, full=.12, clumps=(3, 5), taper=.8, tip=.5, lean=20)


@look("AsymBob")
def _(h):
    h.part = 14
    h.cap(CURTAIN, crown, segs=40, rings=10, shade=(.5, .60))
    g = [upper(a, .12, .14) + ends(a, z, .12, False, lean=-14) for a, z in ((56, -.22), (78, -.24), (100, -.30), (125, -.36), (152, -.42))]
    g.append(upper(180, .12, .14) + ends(180, -.47, .12, True, lean=-14))
    g += [upper(-a, .12, .14) + ends(-a, z, .12, False, lean=-14) for a, z in ((152, -.51), (125, -.55), (100, -.58), (78, -.60), (56, -.60))]
    flow(h, g, 11, over=1.0, depth=.06, rings=15, taper=.78, tip=.35, curl=.1, fade=.1, sheen=.33, widths=(1, .7, 1.2, .8, 1.35, .7, 1.2, .8, 1.3, .75, 1.6))


@look("Lob")
def _(h):
    drape(h, -.60, -.61, full=.12, clumps=(3, 4), taper=.72, tip=.2, curl=.1, tuck=.10, lean=12, depth=.05, widths=UNEVEN)


@look("Waves")
def _(h):
    drape(h, -.60, -.61, full=.105, clumps=(3, 4), widths=UNEVEN, taper=.6, tip=0, wave=(.07, 2.1, .05), tuck=.17, rings=19, curl=.3, lengths=(1, .93, .98), lean=8)


@look("LongStraight")
def _(h):
    drape(h, -1.45, -1.85, full=.11, taper=.78, gather=.25, groups=3)


@look("LongWaves")
def _(h):
    drape(h, -1.52, -1.85, full=.125, wave=(.06, 2.4, .05), rings=19, taper=.68, gather=.4, groups=3, curl=.2, depth=.07, sheen=.24)


@look("Layered")
def _(h):
    drape(h, -1.15, -1.55, full=.125, taper=.55, lengths=(1, .82, .94, .74, .9), curl=.3, depth=.065, sheen=.28)


@look("WaistLength")
def _(h):
    drape(h, -1.95, -2.25, full=.11, taper=.72, gather=.4, groups=3, rings=17, wave=(.02, 1.5, .2), sheen=.2)


@look("SideSwept")
def _(h):
    h.part = -14
    h.cap(SPLIT, crown, segs=40, rings=10, shade=(.5, .60))
    ear = [at(82, -.20, .13)]
    tail = lambda x, z: [v(x, -.60, -.70), v(x * .92, -.67, -.95), v(x * .80, -.65, z)]
    # everything behind the far ear is combed round the back and gathered over this shoulder
    g = [upper(56, .12, -.14) + [at(58, -.18, .06)] + tail(.42, -1.45),
         upper(78, .12, -.14) + ear + tail(.60, -1.62),
         upper(104, .12, -.14) + [at(100, -.22, .15)] + tail(.76, -1.55),
         upper(140, .12, -.14) + [at(122, -.28, .15)] + tail(.88, -1.42)]
    flow(h, g, 5, over=.0, depth=.07, rings=18, taper=.66, gather=.35, groups=1, curl=.1, sheen=.24, widths=(1.3, .7, 1.2, .8, 1.1), wave=(.03, 1.6, .1))
    b = []
    for a, z in ((-56, -.10), (-80, -.18), (-108, -.26), (-140, -.30), (180, -.32), (150, -.28), (122, -.26)):
        turn = (a % 360) if a < 0 else a
        b.append(upper(a, .12, -.14) + [at(turn - 16, (z + .1) / 2, .12), at(turn - 40, z - .06, .11), at(max(turn - 78, 112), z - .16, .10)])
    flow(h, b, 7, over=1.0, depth=.055, rings=14, taper=.85, tip=.5, sheen=.33, fade=.1, widths=(1.3, .8, 1.2, .7, 1.3, .9, 1.1), curl=0)


@look("Halo")
def _(h):
    drape(h, -1.35, -1.9, full=.11, taper=.72, gather=.3, groups=3, wave=(.03, 1.6, .1), sheen=.27)
    loop = [on(a, 57 - 4 * math.cos(math.radians(a)), .138 - .022 * math.cos(math.radians(a))) for a in range(0, 360, 15)]
    h.rope(loop + loop[:2], .028, .028, n=30, sides=5, knobs=0, channel="Tie", push=False)
    from kit import normal
    for a in (0, 26, -26, 52, -52):
        q = on(a, 57 - 4 * math.cos(math.radians(a)), .146 - .022 * math.cos(math.radians(a)))
        h.ring(q, normal(q), .042 if a else .06, .05, sides=8)


@look("Tucked")
def _(h):
    h.cap(SPLIT, crown, segs=40, rings=10, shade=(.5, .60))
    side = [[top(-.02, -.49, 0), on(26, 46, .05), at(52, .24, .045), at(76, .12, .03), at(98, .02, .05), at(112, -.2, .10), at(112, -.58, .08)],
            [top(-.02, -.36, 0), on(58, 44, .08), at(80, .24, .07), at(98, .10, .06), at(110, -.02, .09), at(122, -.24, .12), at(122, -.60, .08)],
            upper(118, .12) + [at(128, -.1, .125), at(134, -.3, .12), at(134, -.61, .08)],
            upper(150, .12) + ends(154, -.61, .12, True, .08)]
    flow(h, side + [upper(180, .12) + ends(180, -.61, .12, True, .08)] + mirror(side)[::-1], 10, over=.5, depth=.05, rings=16, taper=.74, tip=.2, sheen=.3, fade=.12,
         widths=UNEVEN)


@look("Curtains")
def _(h):
    h.cap(SPLIT, crown, segs=40, rings=10, shade=(.5, .60))
    drape(h, -.06, -.40, full=.115, clumps=(2, 5), inner=False, lean=12, taper=.62, tip=.1, curl=.1, tuck=.03)


@look("Feathered")
def _(h):
    h.cap(SPLIT, crown, segs=40, rings=10, shade=(.5, .60))
    side = [[top(-.02, -.49, 0), on(22, 46, .10), at(46, .26, .11), at(66, .10, .09), at(84, -.02, .14), at(96, -.06, .19)],
            [top(-.02, -.36, 0), on(58, 45, .11), at(78, .12, .13), at(90, -.12, .13), at(104, -.26, .20)],
            upper(104, .13) + [at(108, -.14, .14), at(114, -.34, .13), at(122, -.46, .20)],
            upper(146, .13) + ends(150, -.60, .13, True, .10)]
    flow(h, side + [upper(180, .13) + ends(180, -.61, .13, True, .10)] + mirror(side)[::-1], 11, over=.5, depth=.07, rings=16, taper=.6, tip=0, curl=.1, sheen=.36, fade=.15,
         widths=(1.4, .8, 1.3, .7, 1.1, 1.5, 1.1, .7, 1.3, .8, 1.4))


# ---- with bangs -----------------------------------------------------------------------------------
@look("BobBangs")
def _(h):
    drape(h, -.46, -.50, full=.12, clumps=(2, 5), open_front=False, first=50, taper=.82, tip=.55, lean=16)
    fringe(h, .17, 46, 4, tip=.6, taper=.85, curl=0)


@look("LongBangs")
def _(h):
    drape(h, -1.35, -1.8, full=.115, open_front=False, first=50, taper=.74, gather=.3, groups=3)
    fringe(h, .18, 46, 4, sides=.10, taper=.68)


@look("Hime")
def _(h):
    drape(h, -.36, -1.75, full=.11, clumps=(2, 7), open_front=False, first=52, taper=.9, tip=.8)
    fringe(h, .16, 46, 4, tip=.75, taper=.9, curl=0)


@look("HimeShort")
def _(h):
    drape(h, -.20, -.56, full=.115, clumps=(2, 5), open_front=False, first=50, taper=.9, tip=.8, lean=8)
    fringe(h, .15, 46, 4, tip=.75, taper=.9, curl=0)


@look("Shag")
def _(h):
    drape(h, -.50, -.60, full=.13, clumps=(3, 7), open_front=False, first=50, taper=.5, curl=.4, lengths=(1, .8, .94, .74, .9), depth=.07, tuck=.08)
    fringe(h, .19, 50, 5, sides=.12, taper=.5, tip=0, curl=.3, lengths=(1, .88, .96, .84))


@look("WolfCut")
def _(h):
    drape(h, -.98, -1.1, full=.10, clumps=(2, 7), open_front=False, first=52, taper=.5, curl=.35, lengths=(1, .8, .93), depth=.06)
    drape(h, -.12, -.20, full=.17, clumps=(2, 7), open_front=False, first=54, inner=False, taper=.45, curl=.35, lengths=(1, .84, .95), depth=.07, tuck=.13, rings=11)
    fringe(h, .16, 50, 4, sides=.10, taper=.5, tip=0, curl=.35, lengths=(1, .85, .95), high=.07)


@look("Mullet")
def _(h):
    h.cap("soft", .035, segs=40, rings=8, shade=(.5, .5))
    drape(h, .02, -1.05, full=.10, clumps=(2, 7), open_front=False, first=56, inner=False, taper=.55, curl=.3, lengths=(1, .86, .95), depth=.06)
    fringe(h, .24, 54, 4, taper=.5, tip=0, curl=.3, lengths=(1, .88, .96))


@look("LooseMane")
def _(h):
    drape(h, -1.35, -1.75, full=.18, wave=(.06, 2.2, .1), rings=18, taper=.6, curl=.4, lengths=(1, .84, .95, .78, .9), depth=.09, sheen=.26, open_front=False, first=52)
    fringe(h, .22, 52, 4, sides=.16, high=.09, taper=.5, tip=0, curl=.4, lengths=(1, .85, .94))


@look("DruidMane")
def _(h):
    drape(h, -1.45, -1.7, full=.15, wave=(.045, 2.8, .3), rings=18, taper=.6, curl=.45, lengths=(1, .8, .93, .72, .88), depth=.08, sheen=.26, open_front=False, first=52)
    fringe(h, .20, 52, 4, sides=.1, high=.07, taper=.45, tip=0, curl=.45, lengths=(1, .8, .92))
    for s in (1, -1):  # twigs of bronze wire wound round one lock on each side
        for z in (-.95, -1.03):
            h.ring(v(s * .515, -.69, z), v(0, 0, 1), .095, .035, sides=8)


@look("SlickLong")
def _(h):
    slick(h, lambda a: [at(a, .10, .115)] + ends((a + 180) % 360 - 180, -1.75, .115, True), "soft", 9, rings=20, gather=.25, groups=3)
