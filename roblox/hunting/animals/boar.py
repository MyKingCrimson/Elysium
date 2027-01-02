"""The wild boar: what it is made of (sculpt.py makes it). Drawn in studs: a wedge of a head, a high shoulder with a mane of bristles, a back that falls away, short fine legs."""
import numpy as np
from sculpt import Beast, Paint, ball, blob, c, e, rgb, tube
B = {"Hips": (None, (-1.3, 0, 2.3)), "Spine": ("Hips", (-.4, 0, 2.4)), "Chest": ("Spine", (.45, 0, 2.4)), "Neck": ("Chest", (1.25, 0, 2.5)), "Neck2": ("Neck", (1.65, 0, 2.48)), "Head": ("Neck2", (2.0, 0, 2.42)),
     "Jaw": ("Head", (2.3, 0, 1.98)), "Tail": ("Hips", (-2.12, 0, 2.55)), "Tail2": ("Tail", (-2.3, 0, 2.1))}
B |= {"BristleS": ("Spine", (-.4, 0, 3.1)), "BristleC": ("Chest", (.6, 0, 3.4)), "BristleN": ("Neck", (1.4, 0, 3.25))}   # the tips of the mane
for n, s in (("L", 1), ("R", -1)):
    B |= {"Ear" + n: ("Head", (2.02, .3 * s, 2.84)), "Arm" + n: ("Chest", (.9, .4 * s, 2.15)), "Fore" + n: ("Arm" + n, (.62, .45 * s, 1.5)), "Cannon" + n: ("Fore" + n, (.88, .45 * s, .8)), "Hoof" + n: ("Cannon" + n, (.88, .45 * s, .26)),
          "Thigh" + n: ("Hips", (-1.45, .38 * s, 2.05)), "Shin" + n: ("Thigh" + n, (-1.08, .46 * s, 1.42)), "Hock" + n: ("Shin" + n, (-1.78, .45 * s, .9)), "Foot" + n: ("Hock" + n, (-1.62, .45 * s, .26))}
PARTS = []
def add(bone, f, k=.2): PARTS.append((bone, f, k))
add("Chest", e((.7, 0, 2.2), (1.05, .72, 1.0), -.05)); add("Chest", e((.72, 0, 2.95), (.95, .34, .52), -.12), .35); add("Spine", e((-.4, 0, 2.18), (1.25, .7, .84), .05), .45); add("Spine", e((-.35, 0, 2.72), (1.0, .3, .32), -.2), .3)
add("Hips", e((-1.35, 0, 2.12), (.9, .64, .8), .2), .4)
add("Neck", c((1.15, 0, 2.5), (1.75, 0, 2.42), .84, .68, (1, .76, 1)), .35); add("Neck2", c((1.6, 0, 2.46), (2.1, 0, 2.38), .7, .56, (1, .76, 1)), .25)
add("Head", e((2.2, 0, 2.5), (.5, .37, .42), -.3), .2); add("Head", c((2.35, 0, 2.42), (3.05, 0, 2.0), .4, .25, (1, .78, 1)), .2); add("Head", c((2.95, 0, 2.02), (3.52, 0, 1.76), .235, .185, (1, .92, 1)), .12)
add("Head", e((3.56, 0, 1.75), (.07, .2, .21), -.4), .05); add("Head", e((2.3, .0, 2.1), (.42, .4, .36), -.2), .2)
for s in (1, -1): add("Head", e((2.52, .24 * s, 2.52), (.2, .1, .1), -.5), .08); add("Head", e((3.12, .17 * s, 1.9), (.24, .11, .13), -.4), .07)                      # brow, the swelling over the tusk
add("Jaw", c((2.32, 0, 1.98), (3.3, 0, 1.64), .22, .115, (1, .95, 1)), .1)
add("Tail", c((-2.1, 0, 2.55), (-2.3, 0, 2.1), .09, .06), .1); add("Tail2", c((-2.3, 0, 2.1), (-2.36, 0, 1.62), .06, .05), .05)
for n, s in (("L", 1), ("R", -1)):
    add("Arm" + n, c((.85, .34 * s, 2.3), (.66, .46 * s, 1.6), .56, .3, (1, .6, 1)), .22); add("Fore" + n, c((.62, .45 * s, 1.58), (.86, .45 * s, .88), .27, .145), .12); add("Fore" + n, e((.88, .45 * s, .82), (.15, .14, .18)), .06)
    add("Cannon" + n, c((.88, .45 * s, .78), (.88, .45 * s, .3), .115, .105), .05); add("Hoof" + n, c((.89, .45 * s, .27), (.97, .45 * s, .14), .12, .125), .04)
    add("Thigh" + n, c((-1.4, .3 * s, 2.1), (-1.14, .46 * s, 1.5), .68, .36, (1, .6, 1)), .28); add("Shin" + n, c((-1.1, .46 * s, 1.48), (-1.72, .45 * s, .96), .32, .145, (1, .8, 1)), .14); add("Shin" + n, e((-1.81, .45 * s, .97), (.12, .11, .18), .3), .07)
    add("Hock" + n, c((-1.76, .45 * s, .92), (-1.63, .45 * s, .32), .125, .105), .05); add("Foot" + n, c((-1.61, .45 * s, .27), (-1.53, .45 * s, .14), .12, .125), .04)
    for t in (1, -1):                                                             # two toes, and the two small ones behind
        for bone, x in (("Hoof", .97), ("Foot", -1.53)): add(bone + n, c((x, (.45 + .065 * t) * s, .16), (x + .13, (.45 + .05 * t) * s, .07), .085, .07, (1, .8, 1)), .02); add(bone + n, e((x - .2, (.45 + .07 * t) * s, .25), (.05, .04, .08)), .03)
    add("Ear" + n, c((2.02, .27 * s, 2.82), (1.86, .46 * s, 3.3), .15, .05, (.55, 1, 1)), .06); add("Ear" + n, e((1.94, .37 * s, 3.05), (.08, .15, .2)), .05)
MANE = lambda x: np.interp(x, (-1.7, -.9, .2, .9, 1.6, 2.2), (2.86, 2.98, 3.2, 3.42, 3.24, 2.9))
def coat(m, n, part=None):
    x, y, z = m.T; p = Paint(len(m), "#17100c"); over = p.over
    if part: over(np.ones(len(m)), "#2a211b", .75); over((n[:, 2] > .55) * 1., "#1e1311", .95); over((x > 3.15) * (n[:, 2] < .5), "#5a443b", .8); return p.C, p.A
    over((z - MANE(x) + .42) / .35 * (abs(y) < .34), "#17100c", .62); over((z < 1.5) * (1.62 - z) * 1.5, "#15100d", .88)                                      # the mane's ground, dark legs
    over(np.clip((x - 1.9) / 1.3, 0, 1), "#1d1511", .62); over(blob(m, (2.42, .36, 2.06), (.42, .4, .26), .8), "#b9a58c", .34)           # dark face, pale cheek
    over(np.clip(-n[:, 2] * 1.6 - .2, 0, 1) * (z > 1.1) * (x < 1.2) * (x > -1.5), "#a48d72", .34)                                                            # belly
    over((x > 3.5) * np.clip(n[:, 0] * 2, 0, 1), "#6b5048", .95); d = np.hypot(abs(y) - .075, (z - 1.76) * .8); over((x > 3.54) * (d < .05), "#1a100d", 1)       # the disc, nostrils
    over(np.clip(.95 - z, 0, 1) * (np.sin(x * 9 + y * 13) * .3 + .6) * (z > .16), "#7d6a55", .42); over((z < .17) * 1., "#120e0c", 1)                       # dried earth, hooves
    over(blob(m, (2.58, .3, 2.47), (.19, .25, .13), .7), "#0c0806", .8); over((z > 2.9) * (abs(y) > .28) * (x > 1.8) * (n[:, 0] > .3), "#8a6a5a", .4)
    return p.C, p.A
TIPS = {"Hips": "BristleS", "Spine": "BristleS", "Chest": "BristleC", "Neck": "BristleN", "Neck2": "BristleN", "Head": "BristleN"}
def extras(b, near, V, F, W):
    for s in (1, -1):
        o = (2.6, (b.side(2.6, 2.47) - .02) * s, 2.47); v, f = ball(o, (.075, .055, .07), s); q = v[f].mean(1) - o; yield dict(V=v, F=f, C=np.where((np.hypot(q[:, 0] - .01, q[:, 2]) < .035)[:, None], rgb("#0a0604"), rgb("#6a3a1c")), bone="Head")
        for pts, rad, bone in ((((2.98, .14, 1.68), (3.06, .29, 1.78), (3.05, .37, 1.98), (2.92, .37, 2.2)), (.075, .07, .052, .008), "Jaw"), (((3.1, .15, 1.82), (3.16, .27, 1.83), (3.13, .33, 1.97)), (.06, .05, .01), "Head")):
            if bone == "Head" and not near: continue
            v, f = tube(np.array([(x, y * s, z) for x, y, z in pts]), rad, 6 if near else 3); g = np.clip((v[f].mean(1)[:, 2] - 1.75) / .25, 0, 1)[:, None]; yield dict(V=v, F=f, C=rgb("#8f7c5e") * (1 - g) + rgb("#e6dac0") * g, bone=bone)
    flow = lambda p: np.stack([-np.ones(len(p)), np.sign(p[:, 1]) * .1, np.where(p[:, 2] > 2.9, .1, -.5)], 1)
    yield b.locks(V, F, W, lambda p, n: (abs(p[:, 1]) < .22) * (p[:, 2] > MANE(p[:, 0]) - .3) * (p[:, 0] > -1.75) * (p[:, 0] < 2.25) * (n[:, 2] > .2), 150 if near else 26, lambda q: np.interp(q[:, 0], (-1.7, .3, 1.2, 2.2), (.3, .52, .56, .3)) * (1 if near else 1.5), .2 if near else .5, flow, .36, 4, .5, TIPS)
    if near:
        yield b.locks(V, F, W, lambda p, n: (p[:, 2] > 1.45) * (p[:, 0] < 2.1) * (abs(p[:, 1]) > .2) * (.35 + .65 * (p[:, 2] < 2.0)), 230, .42, .17, flow, .08, 7, .12)
        yield b.locks(V, F, W, lambda p, n: (p[:, 2] < 2.2) * (p[:, 2] > 1.7) * (p[:, 0] > 2.0) * (p[:, 0] < 2.6) * (abs(p[:, 1]) > .2), 22, .24, .3, flow, .25, 9, .3)
    v = np.array([(-2.36, 0, 1.66)]); t = []
    for a in np.linspace(0, 2 * np.pi, 7 if near else 3, False): u = np.array((np.cos(a), np.sin(a), 0)); w = np.array((-u[1], u[0], 0)); o = v[0] + (0, 0, .12); t.append([o + u * .03 - w * .05, o + u * .03 + w * .05, o + u * .1 + (0, 0, -.42)])
    t = np.array(t); k = len(t); f = np.arange(k * 3).reshape(-1, 3)[:, [1, 0, 2]]; yield dict(V=t.reshape(-1, 3), F=f, C=np.tile(rgb("#140e0a"), (k, 1)), A=np.full(k, .8), bone="Tail2")
BEAST = Beast("Boar", 1, B, PARTS, ((-2.6, -1, -.05), (3.75, 1, 3.75)), lambda V: np.clip((V[:, 0] - 1.9) * 1.2, 0, 1) + (V[:, 2] < 1.3) * .7, coat, extras, (.048, 4200), (.08, 1000), loose=("Jaw",))
