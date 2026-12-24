"""The praying figure of the Offering Floor: calm face, folded hands, a long pleated robe with cuneiform on its hem. Large in stone, small in lapis."""
import math
import numpy as np
from kit import Mesh, box, join, outward, quads, rock, rot, tube


def _grid(f, nu, nv, u, v, mat, C=(1, 1, 1)):
    """f(U, V) -> x, y, z over a grid; u and v are (from, to)."""
    U, V = np.meshgrid(np.linspace(*u, nu + 1), np.linspace(*v, nv + 1), indexing="ij")
    P = np.stack(np.broadcast_arrays(*f(U, V)), 2)
    return outward(quads(P, nu, nv, np.stack([U * .5, V * .5], 2), mat)).tint(C)


def _head(nu, nv, mat, C):
    """Front is -z. Every feature is one soft push on an egg, so that no edge is harder than worn stone."""
    def f(a, t):  # a = 0 in front; t = height from chin (-1) to crown (1)
        g = lambda da, dt, wa, wt: np.exp(-((np.abs(a) - da) / wa) ** 2 - ((t - dt) / wt) ** 2)
        r = np.sqrt(np.clip(1 - t * t, 0, 1)) ** .82
        d = np.zeros_like(a)
        d += .05 * g(.30, .25, .26, .07)  # brow
        d -= .085 * g(.33, .12, .17, .10)  # sockets
        d += .055 * g(.34, .09, .13, .05)  # lids, closed
        d -= .030 * g(.34, .035, .15, .016)  # the line under them
        ridge = np.clip((.24 - t) / .42, 0, 1) * (t > -.21) + np.clip(1 - (-.21 - t) / .05, 0, 1) * (t <= -.21)
        d += .23 * ridge * np.exp(-(a / (.075 + .05 * ridge)) ** 2)  # nose
        d += .065 * np.exp(-(a / .21) ** 2) * (np.exp(-((t + .39) / .04) ** 2) + 1.1 * np.exp(-((t + .50) / .05) ** 2))  # lips
        d -= .035 * np.exp(-(a / .25) ** 2 - ((t + .442) / .016) ** 2)
        d += .09 * np.exp(-(a / .28) ** 2 - ((t + .75) / .13) ** 2)  # chin
        d += .03 * g(.55, -.12, .25, .2)  # cheeks
        k = r + d * np.clip(r * 1.6, 0, 1); jaw = 1 - .20 * np.clip(-t, 0, 1) ** 1.3
        return np.sin(a) * k * .80 * jaw, t * 1.08, -np.cos(a) * k * .94
    # more corners in front than behind
    U = np.linspace(-1, 1, nu + 1); A = np.sign(U) * (np.abs(U) ** 1.7) * math.pi; T = np.linspace(-1, 1, nv + 1); AA, TT = np.meshgrid(A, T, indexing="ij")
    return outward(quads(np.stack(f(AA, TT), 2), nu, nv, np.stack([AA * .4, TT * .5], 2), mat)).tint(C)


def devotee(fine=True, mat="stone", C=(1, 1, 1), line=(.42, .44, .48)):
    """About 10 studs tall on its step; fine=False is the small one."""
    n = 1 if fine else .5; out = [box(3.6, .9, 3.2, "stone", .05, np.array(C) * .92).move((0, .45, 0)), box(3.0, .4, 2.6, "stone", .04, C).move((0, 1.05, 0))]
    Y = [1.2, 1.3, 1.9, 3.4, 4.8, 5.6, 6.3, 6.9, 7.3, 7.55, 7.75]; R = [1.26, 1.30, 1.20, 1.02, .90, .86, .98, 1.04, .96, .70, .36]; pleats = 22
    def robe(a, y):
        r = np.interp(y, Y, R); w = .055 * np.clip((5.2 - y) / 1.5, 0, 1); fold = w * np.sign(np.cos(a * pleats)) * np.abs(np.cos(a * pleats)) ** .5
        wide = np.interp(y, [1.2, 5.5, 7.0, 7.75], [1.0, 1.05, 1.34, 1.0]); deep = np.interp(y, [1.2, 5.5, 7.0], [.92, .84, .80])
        return np.sin(a) * (r + fold) * wide, y, -np.cos(a) * (r + fold) * deep
    out.append(_grid(robe, int(132 * n), int(14 * n), (0, 2 * math.pi), (1.2, 7.75), mat, C))
    band = lambda y0, y1, o: _grid(lambda a, y: (np.sin(a) * (np.interp(y, Y, R) + o), y, -np.cos(a) * (np.interp(y, Y, R) + o) * .92), int(44 * n), 1, (0, 2 * math.pi), (y0, y1), mat, np.array(C) * 1.06)
    out += [band(1.36, 2.20, .085), band(5.36, 5.62, .09)]
    g = np.random.default_rng(4); k = 0
    for row, y in enumerate((1.98, 1.72, 1.50) if fine else (1.78,)):  # wedges: a head and a tail, pressed in by a reed
        m = int(40 * n)
        for i in range(m):
            if g.random() < .12: continue
            a = (i + .5 * (row % 2)) / m * 2 * math.pi; r = np.interp(y, Y, R) + .095; s = g.uniform(.85, 1.2) * (1 if fine else 2.2); t = g.choice([0, 90, 45]); 
            q = np.array([[-.055, .10, 0], [.055, .10, 0], [0, .02, .02], [-.055, .10, 0], [0, .02, .02], [0, -.12, 0], [.055, .10, 0], [0, -.12, 0], [0, .02, .02]]) * s * [1, 1, -1]
            c, d = math.cos(math.radians(t)), math.sin(math.radians(t)); q = q @ np.array([[c, d, 0], [-d, c, 0], [0, 0, 1]])
            out.append(Mesh(q, None, None, line, mat).move((math.sin(a) * r, y, -math.cos(a) * r * .92), rot(-math.degrees(a)))); k += 1
    sd = 8 if fine else 5
    for s in (1, -1):  # wide sleeves, forearms, hands laid in each other under the breast
        out.append(tube([(s * 1.18, 7.0, .05), (s * 1.36, 6.3, -.05), (s * 1.22, 5.72, -.42), (s * .72, 5.78, -.92)], .34, .40, sd, mat, C))
        out.append(tube([(s * .80, 5.80, -.86), (s * .42, 5.93, -1.06), (s * .16, 6.02, -1.13)], .21, .17, sd, mat, np.array(C) * 1.05))
        out.append(rock((.24, .15, .13), 1, .06, mat, np.array(C) * 1.07).move((s * .10, 6.05 + .06 * s, -1.17 - .05 * s), rot(s * 18, 0, s * 14)))
        for j in range(4 if fine else 0): out.append(tube([(s * .18, 6.13 - j * .085, -1.24 - .05 * s), (-s * .04, 6.17 - j * .085, -1.31 - .05 * s), (-s * .20, 6.13 - j * .08, -1.25 - .05 * s)], .05, .036, 4, mat, np.array(C) * 1.09))
        if fine: out.append(tube([(s * .10, 6.16, -1.18), (s * .02, 6.34, -1.24)], .055, .04, 4, mat, np.array(C) * 1.09))
    out.append(tube([(0, 7.5, .02), (0, 8.25, -.02)], .42, .38, sd, mat, C))
    H = (0, 8.95, -.06); out.append(_head(int(40 * n), int(44 * n), mat, np.array(C) * 1.05).move(H, rot(0, -7, 0)))
    def veil(a, t):  # a cloth over crown and shoulders, open in front
        y = np.interp(t, [0, .25, .5, .72, 1], [1.24, .88, .10, -.75, -1.70]); r = np.interp(t, [0, .12, .25, .5, .72, 1], [.02, .62, .92, .98, .94, 1.30])
        return np.sin(a) * (r + .035 * np.cos(a * 15) * t) * .97, y - .12 * np.cos(a) * t, -np.cos(a) * (r + .035 * np.cos(a * 15) * t) * np.interp(t, [0, .5, 1], [1.08, 1.05, .78]) + .05
    out.append(_grid(veil, int(44 * n), int(16 * n), (.98, 2 * math.pi - .98), (.0, 1), mat, np.array(C) * .93).move(H))
    out.append(_grid(lambda a, t: (np.sin(a) * (.84 + .06 * t), .60 + .16 * t + .05 * np.cos(a), -np.cos(a) * (.98 + .06 * t)), int(36 * n), 1, (0, 2 * math.pi), (0, 1), mat, np.array(C) * 1.1).move(H))
    out.append(_grid(lambda a, t: (np.sin(a) * .86 * np.cos(t), .70 + .50 * np.sin(t), -np.cos(a) * 1.0 * np.cos(t)), int(28 * n), 4, (0, 2 * math.pi), (0, 1.55), mat, np.array(C) * .95).move(H))
    return join(out)
