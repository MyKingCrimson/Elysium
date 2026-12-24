#!/usr/bin/env python3
"""feet.py SCENE.json...: how far standing feet slide, sink into and hover over the ground."""
import json, sys
def corner(q, v):
    w, x, y, z = q; vx, vy, vz = v
    tx, ty, tz = 2 * (y * vz - z * vy), 2 * (z * vx - x * vz), 2 * (x * vy - y * vx)
    return vx + w * tx + y * tz - z * ty, vy + w * ty + z * tx - x * tz, vz + w * tz + x * ty - y * tx
for f in sys.argv[1:]:
    J = json.load(open(f)); LEN = {"Sword": 3.4, "Greatsword": 4.9, "Spear": 5.1, "Dagger": 1.4}.get(J["weapon"], 0)
    fr = json.load(open(f))["frames"]; tip = 99; slide = travel = low = 0; hover = down = 0; pop = 0; prev = None; vprev = {}; popat = ""; lowat = 0
    for n in range(1, len(fr)): # q and -q are one turn: keep each part on one side
        for k in range(15):
            a, b = fr[n-1][k*7+3:k*7+7], fr[n][k*7+3:k*7+7]
            if sum(x * y for x, y in zip(a, b)) < 0: fr[n][k*7+3:k*7+7] = [-x for x in b]
    for n, F in enumerate(fr):
        now = {}; tip = min(tip, F[106] + corner(F[108:112], (0, LEN, 0))[1]) if LEN else tip
        for k in (11, 14):
            p, q = F[k*7:k*7+3], F[k*7+3:k*7+7]
            c = [corner(q, (sx * .5, -.15, sz * .5)) for sx in (-1, 1) for sz in (-1, 1)]
            now[k] = [(p[0] + a, p[1] + b, p[2] + d) for a, b, d in c]; m = min(x[1] for x in now[k]); lowat = n if m < low else lowat; low = min(low, m)
        if prev:
            travel += ((F[0] - fr[n-1][0]) ** 2 + (F[2] - fr[n-1][2]) ** 2) ** .5
            g = [k for k in now if min(x[1] for x in now[k]) < .06]
            down += bool(g); hover += min(min(x[1] for x in now[k]) for k in now)
            best = []
            for k in g:
                i = min(range(4), key=lambda i: now[k][i][1]); a, b = now[k][i], prev[k][i]
                if b[1] < .08: best.append(((a[0] - b[0]) ** 2 + (a[2] - b[2]) ** 2) ** .5)
            slide += min(best) if best else 0
            for k in range(15):
                q0, q1 = fr[n-1][k*7+3:k*7+7], F[k*7+3:k*7+7]
                s = 1 if sum(a * b for a, b in zip(q0, q1)) >= 0 else -1
                w = [s * b - a for a, b in zip(q0, q1)]
                if k in vprev:
                    j = 114.6 * sum((a - b) ** 2 for a, b in zip(w, vprev[k])) ** .5
                    if j > pop: pop, popat = j, f"part {k} frame {n}"
                vprev[k] = w
        prev = now
    print(f"{f.split('/')[-1]:26} body {travel:6.1f} studs, standing foot slides {slide:6.2f} ({100*slide/max(travel,.01):4.1f}%), lowest {low:+.2f} (frame {lowat}), on ground {100*down/len(fr):3.0f}% of frames, mean gap {hover/len(fr):+.2f}, weapon point lowest {tip:+.2f}, worst speed jump {pop:.1f} deg ({popat})")
