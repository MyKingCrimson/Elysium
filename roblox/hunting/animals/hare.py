"""The hare: what it is made of (sculpt.py makes it). Drawn in units of .8 stud and far larger than it lives (BeastView makes it small), so its steps are worked out as finely as a deer's: long ears, a rounded back, hind legs folded like springs."""
import numpy as np
from sculpt import Beast, Paint, ball, blob, c, e, rgb
B = {"Hips": (None, (-1.5, 0, 2.4)), "Spine": ("Hips", (-.4, 0, 2.7)), "Chest": ("Spine", (.75, 0, 2.45)), "Neck": ("Chest", (1.45, 0, 2.75)), "Neck2": ("Neck", (1.75, 0, 3.15)), "Head": ("Neck2", (2.05, 0, 3.55)),
     "Jaw": ("Head", (2.55, 0, 3.3)), "Tail": ("Hips", (-2.6, 0, 2.3))}
for n, s in (("L", 1), ("R", -1)):
    B |= {"Ear" + n: ("Head", (2.0, .28 * s, 4.15)), "Arm" + n: ("Chest", (1.0, .48 * s, 2.15)), "Fore" + n: ("Arm" + n, (.68, .5 * s, 1.45)), "Cannon" + n: ("Fore" + n, (1.12, .48 * s, .5)), "Hoof" + n: ("Cannon" + n, (1.16, .48 * s, .2)),
          "Thigh" + n: ("Hips", (-1.45, .6 * s, 2.3)), "Shin" + n: ("Thigh" + n, (-.35, .82 * s, 1.45)), "Hock" + n: ("Shin" + n, (-1.95, .8 * s, .55)), "Foot" + n: ("Hock" + n, (-.75, .8 * s, .2))}
PARTS = []
def add(bone, f, k=.25): PARTS.append((bone, f, k))
add("Chest", e((.75, 0, 2.3), (1.1, .74, .85), .1)); add("Spine", e((-.35, 0, 2.55), (1.35, .82, .88), .05), .45); add("Hips", e((-1.5, 0, 2.3), (1.15, .88, 1.1), -.1), .45)
add("Neck", c((1.3, 0, 2.6), (1.8, 0, 3.15), .68, .52, (1, .88, 1)), .35); add("Neck2", c((1.7, 0, 3.05), (2.1, 0, 3.5), .5, .44, (1, .9, 1)), .25)
add("Head", e((2.3, 0, 3.72), (.62, .45, .5), -.3), .2); add("Head", e((2.75, 0, 3.5), (.38, .3, .32), -.2), .18); add("Head", e((3.02, 0, 3.47), (.14, .15, .14)), .08); add("Jaw", e((2.68, 0, 3.24), (.33, .2, .15), .05), .1)
add("Tail", c((-2.55, 0, 2.3), (-2.95, 0, 2.75), .26, .2, (1, .8, 1)), .1)
for n, s in (("L", 1), ("R", -1)):
    add("Arm" + n, c((1.0, .4 * s, 2.2), (.72, .48 * s, 1.5), .46, .28, (1, .7, 1)), .2); add("Fore" + n, c((.7, .5 * s, 1.5), (1.1, .48 * s, .58), .25, .16), .1); add("Cannon" + n, c((1.12, .48 * s, .5), (1.17, .48 * s, .22), .155, .16), .05); add("Hoof" + n, e((1.3, .48 * s, .15), (.27, .17, .145)), .05)
    add("Thigh" + n, e((-1.05, .62 * s, 1.95), (1.0, .42, .8), .6), .28); add("Shin" + n, c((-.45, .8 * s, 1.45), (-1.85, .8 * s, .65), .36, .19, (1, .85, 1)), .15)
    add("Hock" + n, c((-1.9, .8 * s, .42), (-.85, .8 * s, .22), .21, .18, (1, 1, .95)), .07); add("Foot" + n, e((-.55, .8 * s, .17), (.38, .2, .165)), .06)
    add("Ear" + n, c((2.0, .26 * s, 4.1), (1.72, .42 * s, 5.0), .17, .25, (.55, 1, 1)), .08); add("Ear" + n, c((1.72, .42 * s, 5.0), (1.42, .55 * s, 6.3), .25, .05, (.5, 1, 1)), .12)
def coat(m, n, part=None):
    x, y, z = m.T; p = Paint(len(m), "#2a2018"); over = p.over
    if part: over(np.ones(len(m)), "#efe6d6", .8); return p.C, p.A
    wave = np.sin(x * 9) * .05; back = np.interp(x, (-2.5, -1.4, -.3, .8, 1.5, 2.2), (2.9, 3.1, 3.15, 2.9, 3.0, 3.9))
    over((z - back + .3 + wave) / .4 * (x < 2.6), "#33271c", .5); over(np.clip(-n[:, 2] * 1.6 - .1, 0, 1) * (z > .9) * (z < 3.1) * (x < 1.7), "#f2eadc", .82); over(blob(m, (.5, .6, 1.95), (1.5, .6, .35), 1), "#e3cfae", .4)   # dark back, white belly
    over((z < .5) * (.6 - z) * 3, "#efe2ca", .4); over(blob(m, (2.45, .5, 3.35), (.4, .4, .3), .8), "#f0e6d4", .6); over(blob(m, (3.12, 0, 3.55), (.2, .24, .16), .9), "#8a6a5c", .75); over(blob(m, (2.45, .42, 3.84), (.3, .3, .2), .5), "#f3ead9", .65)      # cheeks, nose, ring of the eye
    over((z > 5.75) * 1., "#15100c", .95); over((z > 4.3) * (z <= 5.75) * (n[:, 0] > .3), "#c9a68c", .6); over((x < -2.5) * (z > 2.1) * 1., "#f6f0e4", .95); over((x < -2.45) * (n[:, 0] > .1) * (z > 2.45), "#17110d", .95)                  # ears, scut
    return p.C, p.A
def extras(b, near, V, F, W):
    for s in (1, -1):
        o = (2.48, (b.side(2.48, 3.84) - .03) * s, 3.84); v, f = ball(o, (.15, .09, .14), s); q = v[f].mean(1) - o; yield dict(V=v, F=f, C=np.where((np.hypot(q[:, 0] - .015, q[:, 2]) < .085)[:, None], rgb("#0a0705"), rgb("#a06a2a")), bone="Head")
    if near:
        flow = lambda p: np.stack([-np.ones(len(p)), np.sign(p[:, 1]) * .1, np.full(len(p), -.3)], 1)
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] < 2.0) * (p[:, 0] > -2.5) * (p[:, 2] > 1.5) * (p[:, 2] < 3.6), 210, .42, .36, flow, .12, 3, .16)
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] < -2.5) * (p[:, 2] > 2.2), 16, .3, .45, lambda p: np.tile((-1., 0, .6), (len(p), 1)), .4, 5, .05)
BEAST = Beast("Hare", .8, B, PARTS, ((-3.3, -1.25, -.05), (3.3, 1.25, 6.5)), lambda V: np.clip((V[:, 0] - 1.9) * 1.2, 0, 1) * (V[:, 2] < 4.6) + (V[:, 2] < 1) * .5, coat, extras, (.055, 2600), (.09, 620), loose=("Jaw",))
