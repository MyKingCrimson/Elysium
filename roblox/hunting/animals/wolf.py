"""The wolf: what it is made of (sculpt.py makes it). Drawn in studs: long legs close together, a deep narrow chest, a heavy ruff, the head carried low and ahead. The Moonmarked Wolf wears it too."""
import numpy as np
from sculpt import Beast, Paint, ball, blob, c, e, rgb, tube
B = {"Hips": (None, (-1.2, 0, 2.62)), "Spine": ("Hips", (-.35, 0, 2.68)), "Chest": ("Spine", (.5, 0, 2.62)), "Neck": ("Chest", (1.2, 0, 2.75)), "Neck2": ("Neck", (1.62, 0, 3.05)), "Head": ("Neck2", (1.98, 0, 3.32)),
     "Jaw": ("Head", (2.36, 0, 3.14)), "Tail": ("Hips", (-1.78, 0, 2.66)), "Tail2": ("Tail", (-2.2, 0, 2.02))}
B |= {"BristleC": ("Chest", (.7, 0, 3.2)), "BristleN": ("Neck", (1.4, 0, 3.4))}                               # the tips of the hackles
for n, s in (("L", 1), ("R", -1)):
    B |= {"Ear" + n: ("Head", (2.04, .26 * s, 3.66)), "Arm" + n: ("Chest", (.92, .3 * s, 2.3)), "Fore" + n: ("Arm" + n, (.58, .34 * s, 1.62)), "Cannon" + n: ("Fore" + n, (.9, .34 * s, .62)), "Hoof" + n: ("Cannon" + n, (.96, .34 * s, .2)),
          "Thigh" + n: ("Hips", (-1.3, .28 * s, 2.4)), "Shin" + n: ("Thigh" + n, (-.92, .35 * s, 1.58)), "Hock" + n: ("Shin" + n, (-1.78, .34 * s, .98)), "Foot" + n: ("Hock" + n, (-1.58, .34 * s, .2))}
PARTS = []
def add(bone, f, k=.2): PARTS.append((bone, f, k))
add("Chest", e((.75, 0, 2.38), (.95, .5, .8), -.1)); add("Chest", e((.6, 0, 2.95), (.85, .28, .28), -.03), .3); add("Spine", e((-.35, 0, 2.5), (1.15, .46, .58), .06), .4)
add("Hips", e((-1.2, 0, 2.55), (.74, .45, .56), .15), .35)
add("Neck", c((1.05, 0, 2.62), (1.7, 0, 3.05), .68, .55, (1, .8, 1)), .3); add("Neck", e((1.45, 0, 2.55), (.5, .48, .55), .5), .25); add("Neck2", c((1.55, 0, 2.98), (2.02, 0, 3.26), .53, .33, (1, .84, 1)), .2)
add("Head", e((2.14, 0, 3.45), (.46, .33, .23), -.16), .12); add("Head", c((2.45, 0, 3.33), (3.2, 0, 3.15), .25, .14, (1, .78, .95)), .12); add("Head", e((3.32, 0, 3.2), (.075, .07, .06)), .03)
for s in (1, -1): add("Head", e((2.02, .33 * s, 3.3), (.3, .13, .17), -.3), .1); add("Head", e((2.42, .2 * s, 3.55), (.26, .12, .06), -.3), .05)                      # cheeks, brow
add("Jaw", c((2.34, 0, 3.08), (3.13, 0, 2.99), .165, .085, (1, .85, .85)), .06)
add("Tail", c((-1.74, 0, 2.66), (-2.2, 0, 2.05), .15, .26), .16); add("Tail2", c((-2.18, 0, 2.06), (-2.5, 0, .98), .25, .06), .18)
for n, s in (("L", 1), ("R", -1)):
    add("Arm" + n, c((.88, .26 * s, 2.45), (.62, .35 * s, 1.68), .48, .245, (1, .62, 1)), .2); add("Fore" + n, c((.58, .34 * s, 1.68), (.88, .34 * s, .72), .215, .125), .1); add("Fore" + n, e((.91, .34 * s, .64), (.13, .125, .15)), .05)
    add("Cannon" + n, c((.9, .34 * s, .6), (.96, .34 * s, .24), .11, .12), .05); add("Hoof" + n, e((1.06, .34 * s, .14), (.22, .17, .135)), .05)
    add("Thigh" + n, c((-1.25, .24 * s, 2.45), (-.98, .35 * s, 1.68), .55, .29, (1, .6, 1)), .24); add("Shin" + n, c((-.94, .35 * s, 1.62), (-1.72, .34 * s, 1.03), .26, .115, (1, .8, 1)), .12); add("Shin" + n, e((-1.8, .34 * s, 1.03), (.1, .09, .15), .3), .06)
    add("Hock" + n, c((-1.77, .34 * s, .98), (-1.6, .34 * s, .26), .11, .105), .05); add("Foot" + n, e((-1.49, .34 * s, .13), (.21, .155, .125)), .05)
    for bone, x in (("Hoof", 1.2), ("Foot", -1.36)):                                 # four toes
        for t, far in ((-.115, 0), (-.04, .06), (.04, .06), (.115, 0)): add(bone + n, e((x + far, .34 * s + t, .09), (.1, .045, .08)), .02)
    add("Ear" + n, c((2.02, .25 * s, 3.56), (1.95, .46 * s, 4.1), .2, .03, (.55, 1, 1)), .05)
def coat(m, n, part=None):
    x, y, z = m.T; p = Paint(len(m), "#1a1613"); over = p.over
    if part: over(np.ones(len(m)), "#d8cfc0", .8); over((n[:, 2] > .5) * 1., "#1f1412", .95); over((n[:, 2] < .5) * (x > 3.06), "#3a302a", .5); return p.C, p.A
    back = np.interp(x, (-1.9, -1.0, .2, .9, 1.5, 2.1), (2.75, 2.82, 2.78, 2.85, 3.2, 3.62)); wave = np.sin(x * 11) * .05 + np.sin(x * 23 + 1) * .03
    over((z - back + .22 + wave) / .28 * (x < 2.15) * (x > -1.95), "#1b1714", .62); over((z - back + .5 + wave * 2) / .3 * (x < 1.9) * (x > -1.9), "#2a2420", .3)           # the saddle
    over(np.clip(-n[:, 2] * 1.7 - .15, 0, 1) * (z > 1.4) * (x < 2.1), "#e6ddcc", .6); over((z < 1.55) * (1.75 - z) * 1.3, "#d9cbb2", .5)                                 # belly, legs
    over((z < 1.5) * (x > .6) * (x < 1.0) * (n[:, 0] > .75) * .9, "#3a322b", .45)
    over(blob(m, (2.12, .38, 3.22), (.34, .3, .16), .7), "#ddd2bf", .7); over(blob(m, (2.3, 0, 3.62), (.4, .13, .2), .7), "#1f1a16", .6); over(np.clip((x - 2.2) / .25, 0, 1) * np.clip((3.25 - z - (x - 2.4) * .16) / .08, 0, 1), "#ece4d4", .8); over((x > 2.45) * (n[:, 2] > .55) * 1., "#3b322b", .5)     # cheeks, muzzle and its dark ridge
    over((abs(y) < .1) * (x > 2.1) * (x < 2.5) * (z > 3.5), "#2a2420", .4); over(blob(m, (2.48, .21, 3.6), (.1, .1, .04), .8), "#cfc3ae", .2)                                     # brow spots
    over(blob(m, (2.6, .22, 3.39), (.15, .12, .045), .6), "#0f0b09", .75); over(np.clip((x - 3.3) / .02, 0, 1) * (z > 3.15), "#12100f", 1)
    over((x < -1.9) * (1.75 - z) / .3, "#15120f", .8); over((x < -1.75) * (x > -2.25) * (z > 2.1) * (n[:, 2] > .2), "#1b1714", .4); over((z > 3.72) * (x < 2.25) * (n[:, 0] > .35), "#7d6f62", .55); over((z > 3.86) * 1., "#1b1714", .55)
    over((z < .1) * (n[:, 2] < -.3) * 1., "#1a1614", .9); return p.C, p.A
def spikes(at, long, r, down=True):
    V, F = [], []
    for (x, y, z), l in zip(at, long): i = len(V); V += [(x + r, y, z), (x - r, y + r, z), (x - r, y - r, z), (x - .02, y, z + (-l if down else l))]; f = [(i, i + 3, i + 1), (i + 1, i + 3, i + 2), (i + 2, i + 3, i)]; F += f if down else [t[::-1] for t in f]
    return np.array(V, float), np.array(F)
def extras(b, near, V, F, W):
    for s in (1, -1):
        o = (2.57, (b.side(2.57, 3.4) - .012) * s, 3.4); v, f = ball(o, (.064, .04, .042), s); q = v[f].mean(1) - o; yield dict(V=v, F=f, C=np.where((np.hypot(q[:, 0] - .012, q[:, 2]) < .03)[:, None], rgb("#0a0705"), rgb("#d19a2e")), bone="Head")
    if near:
        for s in (1, -1):
            v, f = spikes([(3.12, .085 * s, 3.08)] + [(x, .11 * s, 3.09) for x in (2.98, 2.88, 2.78)], (.18, .055, .06, .065), .025); yield dict(V=v, F=f, C=np.tile(rgb("#e9e0cc"), (len(f), 1)), bone="Head")
            v, f = spikes([(3.06, .06 * s, 3.05)] + [(x, .085 * s, 3.06) for x in (2.93, 2.83)], (.13, .05, .055), .024, False); yield dict(V=v, F=f, C=np.tile(rgb("#e9e0cc"), (len(f), 1)), bone="Jaw")
    flow = lambda p: np.stack([-np.ones(len(p)), np.sign(p[:, 1]) * .15, np.where(p[:, 2] > 3.0, -.1, -.65)], 1)
    yield b.locks(V, F, W, lambda p, n: (p[:, 0] > .75) * (p[:, 0] < 2.02) * (p[:, 2] > 2.05) * (p[:, 2] < 3.62 - .3 * (p[:, 0] > 1.85)) * (p[:, 2] < 2.95) * (.5 + .5 * (p[:, 0] > 1.1)), 105 if near else 14, .46 if near else .7, .34 if near else .6, flow, .3, 3, .3)                                  # the ruff
    yield b.locks(V, F, W, lambda p, n: (p[:, 0] > -.1) * (p[:, 0] < 1.95) * (p[:, 2] > 2.9) * (p[:, 2] < 3.62 - .3 * (p[:, 0] > 1.85)), 62 if near else 10, .48 if near else .7, .32 if near else .55, flow, .2, 11, .3, {"Spine": "BristleC", "Chest": "BristleC", "Neck": "BristleN", "Neck2": "BristleN"})      # the hackles
    yield b.locks(V, F, W, lambda p, n: (p[:, 0] < -1.95) * (p[:, 2] < 2.5), 54 if near else 10, .42 if near else .6, .3 if near else .5, lambda p: np.tile((-.35, 0, -1.), (len(p), 1)), .16, 5, .3)                        # the brush
    if near:
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] > 1.85) * (p[:, 0] < 2.2) * (p[:, 2] < 3.42) * (abs(p[:, 1]) > .2), 34, .42, .3, lambda p: np.stack([-np.ones(len(p)) * .6, np.sign(p[:, 1]) * 1., -np.ones(len(p)) * .45], 1), .2, 8, .2)
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] < .9) * (p[:, 0] > -1.75) * (p[:, 2] > 1.9) * (.3 + .7 * (p[:, 2] > 2.75) + .5 * (p[:, 2] < 2.15)), 130, .36, .32, flow, .12, 6, .09)
        yield b.locks(V, F, W, lambda p, n: (n[:, 0] < -.5) * (p[:, 2] > 1.25) * (p[:, 2] < 2.2) * (abs(p[:, 1]) > .12) * ((p[:, 0] < -1.1) + (p[:, 0] < .6) * (p[:, 0] > .1)) , 30, .32, .34, flow, .3, 2, .2)                            # the back of the legs
def mane(b, V, F, W):                                                              # the Moonmarked Wolf's own: long pale locks from the brow to the shoulders and down the breast
    flow = lambda p: np.stack([-np.ones(len(p)), np.sign(p[:, 1]) * .2, np.where(p[:, 2] > 3.0, .05, -.9)], 1); tips = {"Spine": "BristleC", "Chest": "BristleC", "Neck": "BristleN", "Neck2": "BristleN"}
    return b.locks(V, F, W, lambda p, n: (p[:, 0] > .1) * (p[:, 0] < 1.98) * (p[:, 2] > 2.0) * (p[:, 2] < 3.66 - .3 * (p[:, 0] > 1.85)) * (.25 + .75 * (p[:, 0] > .9) * ((p[:, 2] > 2.8) + (p[:, 0] > 1.4) > 0)), 130, .92, .24, flow, .3, 21, 0, tips)
BEAST = Beast("Wolf", 1, B, PARTS, ((-2.8, -.85, -.05), (3.5, .85, 4.25)), lambda V: np.clip((V[:, 0] - 1.9) * 1.4, 0, 1) + (V[:, 2] < 1.3) * .6, coat, extras, (.044, 4300), (.07, 1000), loose=("Jaw",), more={"Mane": mane})
