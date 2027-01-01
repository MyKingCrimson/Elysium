"""The bear: what it is made of (sculpt.py makes it). Drawn in studs: a hump of muscle over the shoulders, a broad dished head carried low, a heavy round rump, pillars for legs, and it stands on the whole of its hind feet."""
import numpy as np
from sculpt import Beast, Paint, ball, blob, c, e, rgb, tube
B = {"Hips": (None, (-1.75, 0, 3.3)), "Spine": ("Hips", (-.55, 0, 3.45)), "Chest": ("Spine", (.65, 0, 3.45)), "Neck": ("Chest", (1.7, 0, 3.55)), "Neck2": ("Neck", (2.3, 0, 3.62)), "Head": ("Neck2", (2.82, 0, 3.66)),
     "Jaw": ("Head", (3.2, 0, 3.26)), "Tail": ("Hips", (-2.85, 0, 3.55))}
B |= {"BristleC": ("Chest", (.85, 0, 4.7)), "BristleN": ("Neck", (1.8, 0, 4.4))}                               # the tips of the hump's hair
for n, s in (("L", 1), ("R", -1)):
    B |= {"Ear" + n: ("Head", (2.84, .46 * s, 4.16)), "Arm" + n: ("Chest", (1.28, .6 * s, 3.0)), "Fore" + n: ("Arm" + n, (.8, .7 * s, 2.06)), "Cannon" + n: ("Fore" + n, (1.26, .72 * s, .74)), "Hoof" + n: ("Cannon" + n, (1.4, .72 * s, .28)),
          "Thigh" + n: ("Hips", (-1.95, .5 * s, 2.85)), "Shin" + n: ("Thigh" + n, (-1.34, .68 * s, 1.92)), "Hock" + n: ("Shin" + n, (-2.05, .7 * s, .72)), "Foot" + n: ("Hock" + n, (-1.58, .72 * s, .27))}
PARTS = []
def add(bone, f, k=.2): PARTS.append((bone, f, k))
add("Chest", e((.8, 0, 2.95), (1.4, 1.0, 1.24), -.04)); add("Chest", e((.82, 0, 4.08), (1.0, .46, .68), -.05), .45); add("Spine", e((-.5, 0, 2.98), (1.7, 1.03, 1.12), .03), .5)
add("Hips", e((-1.8, 0, 3.05), (1.18, .95, 1.1), .1), .5)
add("Neck", c((1.55, 0, 3.4), (2.45, 0, 3.58), .98, .74, (1, .86, 1)), .4); add("Neck2", c((2.25, 0, 3.55), (2.85, 0, 3.66), .74, .6, (1, .88, 1)), .3)
add("Head", e((3.02, 0, 3.84), (.58, .53, .46), -.1), .16); add("Head", c((3.3, 0, 3.66), (4.08, 0, 3.46), .33, .225, (1, .86, .95)), .16); add("Head", e((4.24, 0, 3.58), (.09, .13, .1), -.3), .04)
for s in (1, -1): add("Head", e((2.98, .4 * s, 3.6), (.42, .2, .32), -.15), .14); add("Head", e((3.42, .23 * s, 4.02), (.2, .12, .09), -.3), .08)                # cheeks, brow
add("Jaw", c((3.1, 0, 3.24), (3.98, 0, 3.2), .25, .13, (1, .95, .8)), .1)
add("Tail", c((-2.8, 0, 3.5), (-3.08, 0, 3.2), .17, .1), .12)
for n, s in (("L", 1), ("R", -1)):
    add("Arm" + n, c((1.2, .5 * s, 3.25), (.84, .7 * s, 2.16), .86, .46, (1, .62, 1)), .3); add("Fore" + n, c((.82, .7 * s, 2.14), (1.24, .72 * s, .86), .44, .3, (1, .92, 1)), .16)
    add("Cannon" + n, c((1.26, .72 * s, .76), (1.4, .72 * s, .38), .3, .28), .1); add("Hoof" + n, e((1.55, .72 * s, .22), (.4, .36, .22)), .08)
    add("Thigh" + n, c((-1.85, .4 * s, 2.95), (-1.42, .68 * s, 2.04), 1.0, .54, (1, .62, 1)), .35); add("Shin" + n, c((-1.38, .68 * s, 1.96), (-1.98, .7 * s, .84), .47, .28, (1, .86, 1)), .18)
    add("Hock" + n, c((-2.06, .7 * s, .4), (-1.6, .72 * s, .31), .24, .25), .14); add("Foot" + n, e((-1.38, .72 * s, .2), (.37, .31, .185)), .08)
    for bone, x in (("Hoof", 1.86), ("Foot", -1.06)):                                 # five toes
        for t, far in ((-.26, -.1), (-.13, 0), (0, .04), (.13, 0), (.26, -.1)): add(bone + n, e((x + far, .72 * s + t, .13), (.14, .075, .12)), .03)
    add("Ear" + n, e((2.82, .48 * s, 4.3), (.11, .22, .24), .15), .05)
def coat(m, n, part=None):
    x, y, z = m.T; p = Paint(len(m), "#150f0b"); over = p.over
    if part: over(np.ones(len(m)), "#6b5138", .8); over((n[:, 2] > .55) * 1., "#21130f", .95); over((x > 3.72) * (n[:, 2] < .5), "#2a2019", .6); return p.C, p.A
    wave = np.sin(x * 6 + z * 3) * .08 + np.sin(x * 13 - y * 5) * .05
    over(np.clip((2.0 - z + wave * 2) / .9, 0, 1) * (x < 2.4), "#150f0b", .58)                                                                  # dark legs
    over(np.clip((z - 3.95 + wave) / .6, 0, 1) * (x > -.1) * (x < 2.1), "#a88a62", .34); over(blob(m, (1.9, .7, 3.3), (.7, .6, .9), .9), "#a88a62", .2)           # grizzled hump and collar
    over(np.clip((z - 3.7 + wave) / .4, 0, 1) * (x < -.1), "#1b130e", .14); over(np.clip(-n[:, 2] * 1.5 - .2, 0, 1) * (z > 1.3) * (x < 2.2), "#120c09", .4)
    over(np.clip((x - 3.3) / .35, 0, 1) * (z > 3.0), "#a3835d", .72); over(blob(m, (3.5, .25, 3.95), (.3, .2, .14), .8), "#1c130e", .55)                         # pale muzzle, dark round the eye
    over((x > 3.45) * (abs(y) < .1) * (n[:, 2] > .4) * 1., "#5a4230", .45); over(np.clip((x - 4.2) / .03, 0, 1) * (z > 3.46), "#0d0a09", 1); over((x > 3.95) * (z < 3.34) * 1., "#2b201a", .6)
    d = np.hypot(abs(y) - .06, (z - 3.57) * .8); over((x > 4.24) * (d < .035), "#000000", 1); over((z > 4.14) * (abs(y) > .32) * (x > 2.7) * (n[:, 0] > .4), "#7d6248", .6)
    over((z < .1) * (n[:, 2] < -.3) * 1., "#0f0c0a", .9); return p.C, p.A
TIPS = {"Spine": "BristleC", "Chest": "BristleC", "Neck": "BristleN", "Neck2": "BristleN"}
def extras(b, near, V, F, W):
    for s in (1, -1):
        o = (3.5, (b.side(3.5, 3.88) - .018) * s, 3.88); v, f = ball(o, (.066, .046, .058), s); q = v[f].mean(1) - o; yield dict(V=v, F=f, C=np.where((np.hypot(q[:, 0] - .01, q[:, 2]) < .034)[:, None], rgb("#060403"), rgb("#4a2a14")), bone="Head")
        for bone, x, long in (("Hoof", 1.94, 1.), ("Foot", -.98, .62)):               # claws
            if near or bone == "Hoof":
                for t, far in ((-.26, -.1), (-.13, 0), (0, .04), (.13, 0), (.26, -.1)):
                    v, f = tube(np.array([(x + far + a * long, .72 * s + t, h) for a, h in ((-.04, .17), (.14, .19), (.26, .12), (.34, .02))]), (.045, .042, .03, .006), 5 if near else 3); g = np.clip((v[f].mean(1)[:, 0] - x - far) / .3, 0, 1)[:, None]
                    yield dict(V=v, F=f, C=rgb("#2b211a") * (1 - g) + rgb("#9a8768") * g, bone=bone + ("L" if s > 0 else "R"))
        if near:                                                                       # two fangs above, two below
            for (x, y, z, l), bone in (((3.98, .15, 3.32, -.22), "Head"), ((3.88, .1, 3.24, .2), "Jaw")):
                v, f = tube(np.array([(x, y * s, z), (x + .01, y * s, z + l * .5), (x - .02, y * s, z + l)]), (.045, .034, .005), 5); yield dict(V=v, F=f, C=np.tile(rgb("#e3d8bd"), (len(f), 1)), bone=bone)
    flow = lambda p: np.stack([-np.ones(len(p)), np.sign(p[:, 1]) * .1, np.where(p[:, 2] > 3.9, -.1, -.9)], 1)
    yield b.locks(V, F, W, lambda p, n: (p[:, 2] > 4.0) * (p[:, 0] > -.3) * (p[:, 0] < 2.5) * (abs(p[:, 1]) < .7), 90 if near else 16, .46 if near else .8, .34 if near else .6, flow, .24, 4, .3, TIPS)                      # the hump
    yield b.locks(V, F, W, lambda p, n: (p[:, 2] < 2.3) * (p[:, 2] > 1.7) * (p[:, 0] > -1.3) * (p[:, 0] < 2.3) * (n[:, 2] < .1), 74 if near else 16, .5 if near else .85, .34 if near else .6, lambda p: np.stack([-np.ones(len(p)) * .6, np.sign(p[:, 1]) * .1, -np.ones(len(p))], 1), .16, 3, .22)    # the fringe of the belly
    if near:
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] < 2.5) * (p[:, 2] > 2.0) * (p[:, 2] < 4.1), 190, .5, .3, flow, .1, 7, .16)
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] > 2.3) * (p[:, 0] < 3.15) * (p[:, 2] < 3.85) * (abs(p[:, 1]) > .3), 44, .36, .34, lambda p: np.stack([-np.ones(len(p)) * .8, np.sign(p[:, 1]) * .6, -np.ones(len(p)) * .6], 1), .2, 9, .2)              # cheeks
        yield b.locks(V, F, W, lambda p, n: (n[:, 0] < -.35) * (p[:, 2] > .8) * (p[:, 2] < 2.1) * (abs(p[:, 1]) > .3), 52, .4, .34, lambda p: np.tile((-.5, 0, -1.), (len(p), 1)), .22, 2, .14)      # the back of the legs
BEAST = Beast("Bear", 1, B, PARTS, ((-3.5, -1.4, -.08), (4.5, 1.4, 5.1)), lambda V: np.clip((V[:, 0] - 2.6) * 1.2, 0, 1) + (V[:, 2] < .6) * .7, coat, extras, (.062, 4800), (.1, 1100), loose=("Jaw",))
BEAST.half = 1.3
