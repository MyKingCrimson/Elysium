"""The grouse: what it is made of (sculpt.py makes it). Drawn in units of .8 stud and larger than it lives (BeastView makes it small): a plump bird on feathered legs, wings closed along its flanks.
The open wings are blades of their own. They are drawn spread; BirdMotion keeps them folded away inside the body until it flies."""
import numpy as np
from sculpt import Beast, Paint, ball, blob, c, e, rgb
B = {"Hips": (None, (-.3, 0, 1.6)), "Chest": ("Hips", (.45, 0, 1.75)), "Neck": ("Chest", (.95, 0, 2.15)), "Neck2": ("Neck", (1.2, 0, 2.6)), "Head": ("Neck2", (1.38, 0, 3.0)), "Tail": ("Hips", (-1.15, 0, 1.75)),
     "TailL": ("Tail", (-1.2, .12, 1.78)), "TailR": ("Tail", (-1.2, -.12, 1.78))}
for n, s in (("L", 1), ("R", -1)):
    B |= {"WingA" + n: ("Chest", (.5, .5 * s, 1.85)), "WingB" + n: ("WingA" + n, (.5, 1.55 * s, 1.85)),
          "Thigh" + n: ("Hips", (-.1, .4 * s, 1.3)), "Shin" + n: ("Thigh" + n, (.3, .45 * s, .95)), "Hock" + n: ("Shin" + n, (-.2, .45 * s, .5)), "Foot" + n: ("Hock" + n, (0, .45 * s, .1))}
PARTS = []
def add(bone, f, k=.2): PARTS.append((bone, f, k))
add("Hips", e((-.35, 0, 1.68), (1.05, .78, .78), .1)); add("Chest", e((.5, 0, 1.75), (.85, .76, .8), .35), .4); add("Tail", c((-1.0, 0, 1.75), (-1.5, 0, 1.85), .42, .2, (1, 1.1, .7)), .3)
add("Neck", c((.9, 0, 2.1), (1.2, 0, 2.62), .46, .31), .3); add("Neck2", c((1.18, 0, 2.58), (1.36, 0, 3.0), .3, .25), .2); add("Head", e((1.48, 0, 3.08), (.34, .25, .27), -.1), .1); add("Head", c((1.7, 0, 3.07), (1.98, 0, 2.94), .13, .03, (1, .75, 1)), .06)
for n, s in (("L", 1), ("R", -1)):
    add("Hips", e((-.3, .62 * s, 1.78), (1.15, .24, .5), -.08), .1)                                                                # the closed wing
    add("Thigh" + n, e((.08, .42 * s, 1.15), (.42, .27, .42), .5), .2); add("Shin" + n, c((.22, .45 * s, .95), (-.18, .45 * s, .52), .23, .13), .12); add("Hock" + n, c((-.2, .45 * s, .5), (-.02, .45 * s, .13), .115, .075), .06)
    for a in (-.45, 0, .45): add("Foot" + n, c((-.03, .45 * s, .08), (-.03 + .36 * np.cos(a), .45 * s + .36 * np.sin(a), .05), .06, .035), .03)
    add("Foot" + n, c((-.03, .45 * s, .08), (-.22, .45 * s, .05), .05, .03), .03)
def coat(m, n, part=None):
    x, y, z = m.T; p = Paint(len(m), "#2a1d12"); over = p.over; side = abs(y)
    bars = np.clip(np.sin(x * 27 + np.sin(z * 13) * 1.1 + side * 5) * 1.6 - .45, 0, 1); body = np.clip((1.35 - x) * 2.5, 0, 1) * np.clip((z - .8) * 4, 0, 1)
    over(bars * body * (n[:, 2] > -.35), "#241812", .5); over(np.clip(-n[:, 2] * 1.1 + .15, 0, 1) * np.clip((2.1 - z) * 1.8, 0, 1) * np.clip((z - .75) * 5, 0, 1), "#e9dcc4", .7); over(bars * body * np.clip((1.95 - z) * 3, 0, 1) * np.clip(.3 - n[:, 2], 0, 1), "#3a2818", .6)   # barred back, pale barred belly
    over((z < .95) * np.clip((1.05 - z) * 3, 0, 1), "#dccdb2", .75); over((z < .16) * 1., "#6e6152", .85); over(blob(m, (1.35, .2, 2.72), (.28, .3, .22), .7), "#efe4cf", .55)                             # feathered legs, toes, throat
    over((x > 1.76) * 1., "#1d1814", .95); over(blob(m, (1.45, .2, 3.3), (.2, .16, .07), .4), "#7c2a18", .7); over((x < -1.25) * 1., "#1f1611", .7)                                                            # beak, comb over the eye, tail
    return p.C, p.A
def blades(rows):
    """feathers as thin flat blades, seen from both sides: (root, tip, width, colour, cover)"""
    V = []; F = []; C = []; A = []; up = np.array((0, 0, 1.))
    for root, tip, wide, col, cov, end in rows:
        root, tip = np.array(root, float), np.array(tip, float); d = tip - root; s = np.cross(up, d); s /= np.linalg.norm(s); b = len(V); t = .012
        for h in (t, -t): V += [root - s * wide * .3 + up * h, root + s * wide * .3 + up * h, root + d * .72 - s * wide / 2 + up * h, root + d * .72 + s * wide / 2 + up * h, tip - s * wide * .2 + up * h, tip + s * wide * .2 + up * h]
        q = [(0, 3, 1), (0, 2, 3), (2, 5, 3), (2, 4, 5)]; F += [tuple(b + i for i in f) for f in q] + [tuple(b + 6 + i for i in f[::-1]) for f in q]
        C += [rgb(col), rgb(col), rgb(end), rgb(end)] * 2; A += [cov, cov, .85, .85] * 2
    V, F = np.array(V), np.array(F); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    turn = (f[:, 2] > 0) != (np.arange(len(F)) % 8 < 4); F[turn] = F[turn][:, ::-1]; return dict(V=V, F=F, C=np.array(C), A=np.array(A))
def extras(b, near, V, F, W):
    for s, n in ((1, "L"), (-1, "R")):
        k = 1 if near else 2
        o = (1.52, (b.side(1.52, 3.12) - .02) * s, 3.12); v, f = ball(o, (.075, .05, .075), s); yield dict(V=v, F=f, C=np.tile(rgb("#0c0806"), (len(f), 1)), bone="Head")
        u = np.linspace(0, 1, 7)[::k]; sec = [((.42 + .004 * i, (.55 + 1.0 * a) * s, 1.85 + .012 * (i % 2)), (-.72 + .1 * a, (.62 + 1.12 * a) * s, 1.83), .26 * k, "#5a4630", .25, "#2b1f15") for i, a in enumerate(u)]
        cov = [((.58, (.5 + 1.06 * a) * s, 1.885), (.02, (.55 + 1.1 * a) * s, 1.875), .27 * k, "#3a2a1b", .2, "#6b5337") for a in np.linspace(0, 1, 6)[::k]]
        yield dict(blades(sec + cov), bone="WingA" + n)
        u = np.linspace(0, 1, 8)[::k]; pri = [((.5, (1.56 + .28 * a) * s, 1.85 + .012 * (i % 2)), (.5 - 1.15 * np.cos(a * 1.35), (1.72 + .28 * a + 1.05 * np.sin(a * 1.35)) * s, 1.83), .24 * k, "#4a3a2a", .45, "#2b1f15") for i, a in enumerate(u)]
        cov = [((.6, (1.54 + .3 * a) * s, 1.885), (.6 - .5 * np.cos(a * 1.2), (1.62 + .3 * a + .45 * np.sin(a * 1.2)) * s, 1.875), .25 * k, "#3a2a1b", .2, "#6b5337") for a in np.linspace(0, 1, 4)[::k]]
        yield dict(blades(pri + cov), bone="WingB" + n)
        yield dict(blades([((-1.2, .05 * s + .04 * i * s, 1.84 + .008 * i), (-2.35 + .05 * i * i, (.1 + .17 * i) * s, 1.97), .3, "#1f1712", .8, "#b9a686" if i else "#1f1712") for i in range(0, 4)]), bone="Tail" + n)
    if near:
        back = lambda p: np.stack([-np.ones(len(p)), np.zeros(len(p)), np.full(len(p), -.12)], 1)
        yield b.locks(V, F, W, lambda p, n: (abs(p[:, 1]) > .45) * (p[:, 0] < .6) * (p[:, 0] > -1.2) * (p[:, 2] > 1.45) * (p[:, 2] < 2.25), 110, .42, .5, back, .06, 3, .3)
        yield b.locks(V, F, W, lambda p, n: (p[:, 0] < 1.15) * (p[:, 0] > -1.4) * (p[:, 2] > 1.0) * (p[:, 2] < 2.5), 190, .26, .6, back, .08, 5, .25)
BEAST = Beast("Grouse", .8, B, PARTS, ((-2, -1.1, -.05), (2.1, 1.1, 3.5)), lambda V: np.clip((V[:, 0] - .9) * 1.2, 0, 1) + (V[:, 2] < .7) * .7, coat, extras, (.042, 2000), (.08, 420))
