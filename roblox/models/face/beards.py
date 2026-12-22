"""Modelled beards and moustaches, built from the same broad ribbons as the hair.

Purpose: the register of facial hair and its shapes. Dependencies: the hair kit (../hair: kit, strands), numpy.
API: BEARDS[name] = { label, group, fn }, build(name) -> kit.Hair (channels Hair, Tie, Stubble), MAX_TRIS.

Space: the hair's (studs round the centre of a 1.2-stud head, -y the face). The mouth is at z -.30, the torso's top at z -.6;
a long beard hangs at y -.72 to -.78, close to a shirt. Over a breastplate the game tips the whole beard forward (see PLATE_TILT).
Few, broad ribbons with firm edges: a beard reads as cut planes, not as a bundle of tubes.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hair"))
from kit import Hair, at, smooth, spline  # noqa: E402
from strands import braid, flow, mirror  # noqa: E402

MAX_TRIS = 3200
PLATE_TILT = 14  # degrees a beard that passes the collar is tipped forward, round the mouth, when the chest wears plate
SHARP = 34  # degrees: beards keep firmer edges than hair

# Where a beard starts on the skin, by azimuth: under the mouth, up to its corner, along the cheek to the ear.
FULL = [(0, -.415), (15, -.41), (24, -.33), (34, -.27), (50, -.24), (68, -.13), (84, .02), (92, .06)]
TRIM = [(0, -.42), (15, -.415), (24, -.35), (34, -.345), (50, -.36), (68, -.26), (84, -.06), (92, .02)]


def v(x, y, z):
    return np.array([x, y, z], float)


def line(keys, az):
    return float(np.interp(abs(az), [k[0] for k in keys], [k[1] for k in keys]))


def base(h, keys, reach=92.0, inner=0.0, low=-.60, thick=.035, channel="Hair", shade=(.60, .50), segs=22):
    """The ground of a beard: a closed skin over the jaw, so no slit between the ribbons ever shows the chin."""
    rows = 5
    sides = [(-reach, reach)] if not inner else [(-reach, -inner), (inner, reach)]
    for a0, a1 in sides:
        verts, shades, faces = [], [], []
        for i in range(segs + 1):
            az = a0 + (a1 - a0) * i / segs
            for j in range(rows + 1):
                t = j / rows
                z = line(keys, az) * (1 - t) + low * t
                rim = i in (0, segs) or j == 0
                p = at(az, max(z, -.585), -.012 if rim else thick)
                if z < -.55:
                    p[2] = z
                verts.append(p)
                shades.append(shade[0] + (shade[1] - shade[0]) * t)
        for i in range(segs):
            for j in range(rows):
                k = i * (rows + 1) + j
                faces.append((k, k + 1, k + rows + 2, k + rows + 1))
        h.add(verts, faces, shades, channel)


def jaw(h, keys, hem, clumps, reach=88.0, out=.085, depth=.07, body=0.0, **kw):
    """Ribbons from the cheek line down over the jaw. hem(s) -> (x, y, z) of the tip, s from -1 (one ear) to 1 (the other).
    body = how far behind the front a second, plainer layer closes the beard's back, so it has thickness from the side."""
    if body:
        inner = lambda s: np.asarray(hem(s), float) * v(.86, 1, 1) + v(0, body, .03)
        jaw(h, [(a, z - .10) for a, z in keys], inner, max(3, clumps // 2), reach * .72, out * .3, depth * .8, tip=kw.get("tip", 0), taper=.7, curl=0, rings=6)
    guides = []
    for s in np.linspace(-1, 1, 9):
        az = s * reach
        z = line(keys, az)
        chin = at(az, max(-.52, z - .10), out)
        tip = np.asarray(hem(s), float)
        swell = v(chin[0] * 1.04 + (tip[0] - chin[0]) * .22, min(chin[1] - .06, chin[1] + (tip[1] - chin[1]) * .55), chin[2] + (tip[2] - chin[2]) * .42)
        guides.append([at(az, z, -.005), at(az, (z + max(-.52, z - .10)) / 2, out * .75), chin, swell, tip])
    flow(h, guides, clumps, depth=depth, over=.5, sheen=kw.pop("sheen", .34), root=.58, fade=.35, **kw)


def moustache(h, tips, clumps=3, full=.075, drop=0.0, width=.115, top=-.185, rings=8, blunt=.0):
    """Two wings from under the nose over the corners of the mouth. tips = the control points past the corner, on the character's left."""
    a = [at(0, top, -.004), at(9, top - .012, full), at(20, top - .035 - drop * .4, full), at(30, top - .10 - drop, full * .9)]
    b = [at(0, top - .06, -.004), at(8, top - width * .72, full * .8), at(17, top - width - .012 - drop * .3, full * .8), at(25, top - width - .075 - drop, full * .75)]
    tips = [np.asarray(t, float) for t in tips]
    mid = [(p + q) / 2 + v(0, -.022, 0) for p, q in zip(a, b)]
    # the wing keeps some body to its end: the last points spread a little round the line of the tips
    keep = [width * (.34 if blunt else .22) * (1 - i / max(1, len(tips) - (0 if blunt else 1))) for i in range(len(tips))]
    up = [t + v(0, 0, k) for t, k in zip(tips, keep)]
    down = [t - v(0, 0, k) for t, k in zip(tips, keep)]
    guides = [a + up, mid + tips, b + down]
    for g in (guides, mirror(guides)):
        flow(h, g, clumps, depth=.05, rings=rings, taper=.5, over=.42, curl=0, sheen=.22, root=.62, fade=.6, widths=(1, 1.3, .9), tip=blunt)
    # the groove under the nose stays closed
    h.blob(at(0, top - .035, .012), (.055, .035, .038), bumps=.0, rows=4, segs=8, shade=(.62, .72))


def into_beard(drop=.0):
    """Moustache tips that run down into the beard under them."""
    return [at(35, -.36 - drop, .10), at(33, -.47 - drop, .10)]


def ringed(h, centre, axis, r, height):
    """A worked ring: a broad band between two raised lips."""
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    h.ring(centre, axis, r, height, sides=12, bulge=.02)
    for k in (-.5, .5):
        h.ring(centre + axis * height * k, axis, r * 1.09, height * .26, sides=12, bulge=.04)


def tuft(h, top_, r, length):
    """The loose end under a ring."""
    g = []
    for k in range(9):
        a = 2 * np.pi * k / 8
        d = v(np.cos(a), np.sin(a), 0)
        g.append([top_ + d * r * .8, top_ + d * r * 1.15 + v(0, 0, -length * .4), top_ + v(0, 0, -length) + d * r * .08])
    flow(h, g, 6, depth=r * .3, rings=5, taper=.5, axis=[top_, top_ + v(0, 0, -length)], curl=0, sheen=2, root=.66, fade=.7)


# --------------------------------------------------------------------------------------------- the styles
def boxed(h):
    """Short and square, trimmed along the cheek."""
    base(h, TRIM)
    jaw(h, TRIM, lambda s: (.56 * np.sign(s) * abs(s) ** .72, -.66 + .56 * abs(s) ** 3.2, -.70 + .12 * abs(s) ** 3), 9, body=.12, out=.055, depth=.055, rings=7, taper=.72, curl=0, tip=.55,
        widths=(1, 1.2, .9, 1.3, 1.5, 1.3, .9, 1.2, 1))
    moustache(h, into_beard(-.02), full=.06, width=.10)


def smith(h):
    """A smith's beard: broad at the jaw, heavy on the chest, held by one ring."""
    base(h, FULL)
    jaw(h, FULL, lambda s: (.13 * s, -.745 + .05 * abs(s), -1.17 + .05 * abs(s)), 11, body=.16, out=.11, depth=.10, rings=10, taper=.7, curl=0, tip=.55,
        widths=(.9, 1.2, 1, 1.35, .8, 1.7, .8, 1.35, 1, 1.2, .9))
    moustache(h, [at(36, -.37, .12), v(.33, -.74, -.60), v(.26, -.80, -.80)], full=.095, width=.125, clumps=3, rings=9)
    ringed(h, v(0, -.70, -1.14), v(0, .0, -1), .185, .13)
    tuft(h, v(0, -.70, -1.17), .125, .26)


def twin(h):
    """Two plaits under a full beard, a gold ring above and below each."""
    base(h, FULL)
    # one closed beard, square at its end, with the plaits hanging out of it
    jaw(h, FULL, lambda s: (.46 * np.sign(s) * abs(s) ** .8, -.74 + .10 * abs(s) ** 2, -.93 + .14 * abs(s) ** 2), 11, body=.15, out=.105, depth=.095, rings=9, taper=.74, curl=0, tip=.5,
        widths=(.9, 1.2, 1, 1.3, 1.1, 1.5, 1.1, 1.3, 1, 1.2, .9))
    for side in (-1, 1):
        braid(h, [v(.25 * side, -.70, -.82), v(.26 * side, -.70, -1.2), v(.24 * side, -.68, -1.6)], .27, turns=2.4, taper=.8, face=v(0, -1, 0), tie=False, end=0)
        ringed(h, v(.25 * side, -.70, -.98), v(0, 0, -1), .155, .11)
        ringed(h, v(.24 * side, -.68, -1.58), v(0, 0, -1), .115, .10)
        tuft(h, v(.24 * side, -.68, -1.6), .085, .20)
    moustache(h, [at(36, -.37, .12), v(.37, -.72, -.58), v(.32, -.78, -.76)], full=.09, width=.12, rings=9)


def court(h):
    """A pointed chin beard and a waxed moustache."""
    keys = [(0, -.405), (14, -.41), (24, -.47)]
    base(h, keys, reach=22, segs=10, thick=.04)
    jaw(h, keys, lambda s: (.02 * s, -.70, -.88 + .05 * abs(s)), 5, reach=21, body=.07, out=.06, depth=.06, rings=8, taper=.5, curl=0, widths=(1, 1.2, 1.7, 1.2, 1))
    moustache(h, [at(36, -.275, .10), at(44, -.20, .13), at(47, -.12, .13)], full=.065, width=.085, clumps=2, drop=-.035, blunt=.2)


def handlebar(h):
    """A thick moustache turned up at both ends, the chin bare."""
    moustache(h, [at(37, -.35, .13), at(47, -.31, .155), at(53, -.20, .15), at(49, -.09, .14), at(43, -.10, .14)], full=.115, width=.155, clumps=3, rings=13, drop=-.005, blunt=.3)


def chops(h):
    """A captain's side whiskers that sweep forward into the moustache; the chin stays bare."""
    keys = [(26, -.33), (34, -.27), (50, -.21), (68, -.08), (84, .10), (92, .14)]
    base(h, keys, inner=33, segs=12, low=-.54)
    side = []
    for az, z, tip in ((91, .13, v(.67, -.03, -.40)), (76, .03, v(.67, -.28, -.50)), (62, -.10, v(.60, -.46, -.56)), (48, -.20, v(.53, -.62, -.57)), (36, -.265, v(.40, -.70, -.53))):
        side.append([at(az, z, -.005), at(az, z - .08, .085), at(az, (z + tip[2]) / 2 - .03, .105), tip])
    for g in (side, mirror(side)):
        flow(h, g, 4, depth=.09, rings=7, taper=.7, over=.45, curl=0, sheen=.32, root=.58, fade=.45, widths=(1.2, 1.5, 1.5, 1.1), tip=.75)
    moustache(h, [at(38, -.34, .12), at(48, -.36, .15)], full=.085, width=.12)


BEARDS = {
    "Boxed": dict(label="Trimmed square", group="Short", fn=boxed),
    "Handlebar": dict(label="Handlebar", group="Moustaches", fn=handlebar),
    "Court": dict(label="Court point", group="Short", fn=court),
    "Chops": dict(label="Captain's whiskers", group="Full", fn=chops),
    "Smith": dict(label="Smith's beard", group="Full", fn=smith),
    "TwinPlaits": dict(label="Two ringed plaits", group="Braided", fn=twin),
}


def build(name: str) -> Hair:
    detail = 1.0
    while True:
        h = Hair("Beard" + name, detail)
        BEARDS[name]["fn"](h)
        if h.tris() <= MAX_TRIS or detail < .5:
            return h
        detail -= .06
