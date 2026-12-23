#!/usr/bin/env python3
"""python3 lay.py OUT.lua   How each sleeper is laid down: onto its knees, over, and asleep on the ground. Writes src/shared/StooperFalls.lua.
A pose is keyed by hand below; this then rests it on the ground (lowest corner on the floor, what touches does not slide), moves arms and legs
out of the floor and out of the body, and samples it RATE times a second. While the head is held it stays exactly under what holds it.
Prints what it measured: under the floor, limbs in the body, sliding, sleepers in each other. Needs numpy and scipy."""
import sys
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d, maximum_filter1d
from scipy.optimize import least_squares
RATE, END, FINE = 15, 6.4, 60
HELD = 3.6  # seconds: until then the head is still inside the folds, or under the pad
CARRY = .4  # studs the head goes forward as the knees fold
JOINTS = {"R": ((0, -1, 0), (0, -.2, 0), None), "W": ((0, .2, 0), (0, -.8, 0), "R"), "N": ((0, .8, 0), (0, -.5, 0), "W"),
          "RS": ((1, .56, 0), (-.5, .39, 0), "W"), "RE": ((0, -.33, 0), (0, .26, 0), "RS"), "RW": ((0, -.5, 0), (0, .125, 0), "RE"),
          "LS": ((-1, .56, 0), (.5, .39, 0), "W"), "LE": ((0, -.33, 0), (0, .26, 0), "LS"), "LW": ((0, -.5, 0), (0, .125, 0), "LE"),
          "RH": ((.5, -.2, 0), (0, .42, 0), "R"), "RK": ((0, -.4, 0), (0, .38, 0), "RH"), "RA": ((0, -.55, 0), (0, .1, 0), "RK"),
          "LH": ((-.5, -.2, 0), (0, .42, 0), "R"), "LK": ((0, -.4, 0), (0, .38, 0), "LH"), "LA": ((0, -.55, 0), (0, .1, 0), "LK")}
SIZE = {k + j: v for k in ("", "1", "2") for j, v in {"R": (2, .4, 1), "W": (2, 1.6, 1), "N": (1.2, 1.2, 1.2), "S": (1, 1.17, 1), "E": (1, 1.05, 1), "RW": (1, .3, 1), "LW": (1, .3, 1), "H": (1, 1.22, 1), "K": (1, 1.19, 1), "A": (1, .3, 1)}.items()}
half = lambda k: np.array(SIZE.get(k) or SIZE[k[-1]]) / 2  # the last letter, or the hand
CORNERS = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])
# yaw: turned about the upright, so it falls where there is room; tilt: degrees it has tipped to its right; twist: turned about its own length (+90 after tipping right: on its back); pitch: hips lean back
CHANNELS = ["tilt", "twist", "pitch", "yaw", "Wx", "Wy", "Wz", "Nx", "Ny", "Nz", "RSx", "RSz", "LSx", "LSz", "REx", "LEx", "RHx", "RHz", "LHx", "LHz", "RKx", "LKx", "RAx", "LAx"]
KNEEL = {.4: {}, 1.3: dict(RHx=30, RKx=-58, RAx=22, LHx=20, LKx=-38, LAx=16, Wx=-3, Nx=3), 2.1: dict(RHx=20, RKx=-104, RAx=-20, LHx=30, LKx=-88, LAx=-6, Wx=-5, Nx=5),
         2.8: dict(RHx=10, RKx=-100, RAx=-36, LHx=14, LKx=-104, LAx=-36, Wx=-4, Nx=4, REx=10, LEx=10),
         3.6: dict(RHx=12, RKx=-103, RAx=-36, LHx=16, LKx=-106, LAx=-36, Wx=-7, Nx=2, REx=12, LEx=12)}
# seconds, then what changes; what is not named goes on evenly to its next key (name it with 0 to hold it back)
FALLS = {
    # hip and shoulder come down first, the shoulder on its arm (a chest flat on its side has no room for the arm under it); then, on the ground, it rolls onto its back, one knee fallen a little outward
    "Middle": {4.1: dict(tilt=7, yaw=12, Nx=-10, Nz=-6, Wz=-3), 4.45: dict(tilt=26, yaw=25, RSz=0, LSz=0, twist=0, Nz=-10, Wz=-6, RHx=24, LHx=30), 4.75: dict(RHx=46, LHx=50, tilt=60, yaw=38, twist=0, Nz=-6, RSx=52, LSx=14, LSz=6),
               5.0: dict(tilt=72, RHx=60, LHx=70, yaw=46, twist=2, Nz=2, Wz=-3, RKx=-88, LKx=-92, Nx=12, RSx=40, LSx=20), 5.06: dict(tilt=73, Nx=14, yaw=49, twist=6, Nz=6, Wz=0, RSx=20, RSz=0, LSx=26, LSz=2, RHx=54, LHx=70, RKx=-72, LKx=-82),
               5.36: dict(tilt=82, twist=54, Nz=2, Ny=2, Wx=0, Nx=4, RSx=-10, RSz=30, LSx=20, LSz=-4, RHx=14, RKx=-24, LHx=60, LKx=-66, LHz=-8, RAx=-22, LAx=-20),
               5.85: dict(tilt=90, yaw=58, twist=90, Nz=0, Ny=9, Nx=0, Wx=0, Wz=0, RSx=0, RSz=40, LSx=6, LSz=-16, REx=4, LEx=6, RHx=0, RHz=9, RKx=0, LHx=17, LHz=-24, LKx=-34, RAx=-30, LAx=-26)},
    # onto its left side, a little curled up
    "Right": {4.1: dict(tilt=-5, Nz=8, Nx=-14, Wx=-10), 4.5: dict(tilt=-24, yaw=4, Nz=16, Wz=6, RHx=26, LHx=32), 4.77: dict(tilt=-55, Nz=12, LSx=44, RSx=30, RSz=-10),
              5.0: dict(tilt=-87, yaw=10, Nz=18, Wz=6, LSx=72, RSx=46), 5.35: dict(tilt=-90, twist=-3, Nz=25, Wz=4, RHx=40, LHx=42, RKx=-88, LKx=-78),
              6.2: dict(tilt=-90, twist=0, yaw=10, Wx=-8, Wy=0, Wz=3, Nx=-14, Nz=25, Ny=0, LSx=84, LSz=0, LEx=24, RSx=52, RSz=-22, REx=30, RHx=50, LHx=38, RHz=0, LHz=0, RKx=-70, LKx=-58, RAx=-14, LAx=-14)},
    # to its right and onto its back, one arm beside its head, both knees fallen to the side
    "Left": {4.0: dict(tilt=4, Nz=-10, Nx=-8, Wx=-3), 4.45: dict(RSz=0, LSz=0, tilt=20, yaw=5, Nz=-18, Wz=-8, LHx=34, RHx=22), 4.75: dict(tilt=50, Nz=-14, RSx=50, LSx=20),
             5.0: dict(RSz=0, LSz=0, tilt=86, yaw=12, twist=8, Wy=6, Nz=-18, Wz=-8, RSx=80, LSx=24), 5.4: dict(tilt=90, twist=22, Wy=26, Nz=-14, Wz=-2, LHx=46, RHx=36, LKx=-88, RKx=-84),
             5.95: dict(twist=56, Wy=30, Nz=-2), 6.3: dict(tilt=90, twist=62, yaw=12, Wx=4, Wy=28, Wz=-0, Nx=0, Nz=-0, Ny=16, RSx=150, RSz=20, REx=30, LSx=4, LSz=-28, LEx=20, LHx=38, RHx=30, LHz=16, RHz=20, LKx=-72, RKx=-66, LAx=-20, RAx=-20)},
}
SEATS = {"Middle": ((0, 0), 0), "Right": ((4.1, 3), 60), "Left": ((-3.8, 3.4), -62)}  # Stooper.json
IDLE = {"RSx": 2, "RSz": 3, "LSx": 2, "LSz": -3, "REx": 7, "LEx": 7, "RHz": 2, "LHz": -2}  # as StooperMotion has them standing: added there
BOW = {"Middle": 0, "Right": -24, "Left": -28}
C = {c: i for i, c in enumerate(CHANNELS)}


def rx(a): c, s = np.cos(a), np.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = np.cos(a), np.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = np.cos(a), np.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def body(p, who):
    """Every part as (turn, middle) for one sample, the hips where they are when standing."""
    v = {c: np.radians(p[i] + IDLE.get(c, 0) * (1 if c[-1] == "x" else max(0, 1 - abs(p[0]) / 60))) for c, i in C.items()}
    v["Nx"] += np.radians(BOW[who] * max(0, 1 - abs(p[0]) / 60))
    turn = {"R": ry(v["yaw"]) @ rz(-v["tilt"]) @ ry(v["twist"]) @ rx(v["pitch"])}
    for k in ("W", "N"): turn[k] = rx(v[k + "x"]) @ ry(v[k + "y"]) @ rz(v[k + "z"])
    for k in ("RS", "LS"):
        s = np.clip(np.sin(v[k + "x"]), 0, 1); turn[k] = ry(-v[k + "z"] * s) @ rx(v[k + "x"]) @ rz(v[k + "z"] * (1 - s))
    for k in ("RH", "LH"): turn[k] = rx(v[k + "x"]) @ rz(v[k + "z"])
    for k in ("RE", "LE", "RK", "LK", "RA", "LA"): turn[k] = rx(v[k + "x"])
    out = {}
    for k, (a, b, up) in JOINTS.items():
        T, m = out[up] if up else (np.eye(3), np.zeros(3))
        T2 = T @ turn.get(k, np.eye(3)); out[k] = T2, m + T @ np.array(a) - T2 @ np.array(b)
    return out


STIFF = {"Middle": 1, "Right": 2, "Left": 2}  # how much each sample keeps to the one before; found by trying: no hop on the way
WIDE, SOFT = {"Middle": 1, "Right": 1, "Left": 1}, {"Middle": .7, "Right": .7, "Left": .7}  # how evenly the hips go down: wider, and it floats as it tips over
FLAT = np.zeros(len(CHANNELS))
corners = lambda b, k: b[k][1] + CORNERS * half(k) @ b[k][0].T
FLOOR = min(corners(body(FLAT, "Middle"), k)[:, 1].min() for k in ("RA", "LA"))
REST = {w: body(FLAT, w)["N"][1] for w in SEATS}
FRAME = ("R", "W", "N", "RH", "LH", "RK", "LK", "RA", "LA")
INNER = np.array([(x, y, z) for x in (-.8, 0, .8) for y in (-.8, 0, .8) for z in (-.8, 0, .8)])
def inside(b, a, c, slack=.12):
    """How deep the middle of part a lies in part c."""
    q = np.abs((b[a][1] + INNER * half(a) @ b[a][0].T - b[c][1]) @ b[c][0]); return np.maximum(0, (half(c) - slack - q).min(1)).max()
PAIRS = [("RE", "W"), ("LE", "W"), ("RW", "W"), ("LW", "W"), ("RE", "N"), ("LE", "N"), ("RW", "N"), ("LW", "N"), ("RS", "N"), ("LS", "N"), ("RE", "LE"), ("RW", "LW"), ("RW", "LE"), ("LW", "RE"), ("RK", "LK"), ("RA", "LK"), ("LA", "RK"),
         ("RE", "RH"), ("LE", "LH"), ("LE", "RH"), ("RE", "LH"), ("RW", "RH"), ("LW", "LH"), ("RE", "LS"), ("LE", "RS")]
LIMBS = [C[c] for c in ("RSx", "RSz", "LSx", "LSz", "REx", "LEx", "RHx", "RHz", "LHx", "LHz", "RKx", "LKx", "RAx", "LAx", "Nx", "Nz")]


def settle(p, who, before, free):
    """Moves arms and legs a little: out of the floor, out of the body, near where they were keyed and near the sample before."""
    use = LIMBS if free else [i for i in LIMBS if CHANNELS[i][0] != "N"]
    def cost(x):
        q = p.copy(); q[use] = x; b = body(q, who)
        ground = min(corners(b, k)[:, 1].min() for k in ("R", "W"))  # the trunk lies on the ground, or the knees hold it up
        knees = min(corners(b, k)[:, 1].min() for k in ("RK", "LK", "RH", "LH"))
        ground = min(ground, knees)
        low = [max(0, ground - corners(b, k)[:, 1].min() - (.12 if k == "N" else 0)) * 60  # a head is a little deeper than a chest: better a hair above the ground than the chin on the chest
                for k in ("N", "RS", "RE", "RW", "LS", "LE", "LW", "RA", "LA")]
        trunk = min(corners(b, k)[:, 1].min() for k in ("R", "W")); tipped = np.clip((abs(p[0]) - 70) / 15, 0, 1)
        arms = [.25 * np.clip((abs(p[C['twist']]) - 50) / 20, 0, 1) * tipped * max(0, corners(b, k)[:, 1].min() - trunk) * 25 for k in ('RS', 'LS')]
        rest = [tipped * max(0, trunk - corners(b, k)[:, 1].min()) * 60 for k in ("RK", "LK", "RH", "LH")]
        lie = [tipped * max(0, corners(b, "N")[:, 1].min() - trunk) * 25]
        return np.concatenate([low, rest, lie, arms, [40 * inside(b, *pair) for pair in PAIRS], .035 * (x - p[use]), .05 * (1 + STIFF[who] * free) * (x - before[use]) if before is not None else []])
    q = p.copy(); q[use] = least_squares(cost, p[use] if before is None else .5 * (p[use] + before[use]), diff_step=1e-3, max_nfev=25).x; return q


def make(who):
    keys = {**KNEEL, **FALLS[who]}; t = np.arange(0, END + 1e-6, 1 / FINE); P = np.zeros((len(t), len(CHANNELS)))
    for c, i in C.items():
        ks = [(0, 0), (.4, 0)] + [(k, v[c]) for k, v in sorted(keys.items()) if c in v]
        ks += [] if ks[-1][0] >= END else [(END, ks[-1][1])]
        x, y = zip(*ks); P[:, i] = PchipInterpolator(x, y)(t)
    P = gaussian_filter1d(P, 3, axis=0, mode="nearest")
    if who == "Left": P[:, [C["RHx"], C["RKx"], C["RAx"], C["LHx"], C["LKx"], C["LAx"]]] = np.where((t < 3)[:, None], P[:, [C["LHx"], C["LKx"], C["LAx"], C["RHx"], C["RKx"], C["RAx"]]], P[:, [C["RHx"], C["RKx"], C["RAx"], C["LHx"], C["LKx"], C["LAx"]]])
    step = FINE // RATE; at = np.arange(0, len(t), step); Q = P.copy(); before = None
    S = []
    for i in at:
        free = t[i] > HELD; before = settle(P[i], who, before, free) if t[i] > .4 else P[i]; S.append(before)
    S = np.array(S); S[:at_(HELD)] = gaussian_filter1d(S, 1.5, axis=0, mode="nearest")[:at_(HELD)]; S = np.where((t[at] > HELD)[:, None], gaussian_filter1d(S, .8, axis=0, mode="nearest"), S)
    B = [body(p, who) for p in S]
    lows = np.array([min(corners(b, k)[:, 1].min() + (.12 * np.clip((abs(p[0]) - 60) / 30, 0, 1) if k == "N" else 0) for k in JOINTS) for p, b in zip(S, B)])  # the back of a lying head sinks in a little, so the chest does not float
    y = FLOOR - lows
    y = np.where(t[at] > HELD, gaussian_filter1d(maximum_filter1d(y, WIDE[who]), SOFT[who], mode="nearest"), y)  # an elbow in the way must not make it hop
    # while it is held it goes down evenly, never under the floor and never up again on the way
    held = t[at] <= HELD; even = np.minimum.accumulate(y[held]); even = gaussian_filter1d(even, 3, mode="nearest"); y[held] = even + max(0, (y[held] - even)[-1])*np.linspace(0, 1, held.sum())
    hips = np.zeros((len(at), 3)); hips[:, 1] = y
    for n, i in enumerate(at):
        u = np.clip((t[i] - .4) / 2.4, 0, 1); u = u * u * (3 - 2 * u); goal = REST[who] + np.array([0, 0, -CARRY * u])
        if t[i] <= HELD: hips[n, [0, 2]] = (goal - B[n]["N"][1])[[0, 2]]; continue
        a = np.concatenate([corners(B[n - 1], k) for k in JOINTS]) + hips[n - 1]; b = np.concatenate([corners(B[n], k) for k in JOINTS])
        w = np.exp(-(np.maximum(0, a[:, 1] - FLOOR) + np.maximum(0, b[:, 1] + y[n] - FLOOR)) / .05)
        hips[n, [0, 2]] = ((a - b)[:, [0, 2]] * w[:, None]).sum(0) / w.sum()
    head = np.array([b["N"][1] for b in B]) + hips - REST[who]
    under = min((corners(b, k) + h)[:, 1].min() - FLOOR for b, h in zip(B, hips) for k in JOINTS)
    air = [round(min((corners(b, k) + h)[:, 1].min() for k in JOINTS) - FLOOR, 2) for b, h in zip(B, hips)]; print(who, "above the floor at most", float(max(air[at_(HELD):])), "- hips rise again by", round(float((hips[:, 1] - np.minimum.accumulate(hips[:, 1])).max()), 2))
    last = B[-1]; print(f"{who}: hips sink {-hips[-1, 1]:.2f}, lowest {under:.3f} under the floor, limbs in the body at the end {max(inside(last, *p, 0.05) for p in PAIRS):.2f}, on the way {max(inside(b, *p, 0.05) for b in B for p in PAIRS):.2f}; "
        f"resting heights: " + " ".join(f"{k} {(corners(last, k) + hips[-1])[:, 1].min() - FLOOR:.2f}" for k in JOINTS) + f"; head on its way {head[at_(HELD)].round(2)}")
    return S, hips, head, B


at_ = lambda s: int(round(s * RATE))
def world(who, b, h):
    (x, z), turn = SEATS[who]; T = ry(np.radians(turn)); return {k: (T @ R, T @ (m + h) + np.array([x, 0, z])) for k, (R, m) in b.items()}


if __name__ == "__main__":
    made = {w: make(w) for w in SEATS}
    worst = 0
    for n in range(at_(END) + 1):
        W = {w: world(w, made[w][3][n], made[w][1][n]) for w in SEATS}
        for a in W:
            for c in W:
                if a != c:
                    for k in JOINTS:
                        for l in JOINTS: worst = max(worst, inside({"1" + k: W[a][k], "2" + l: W[c][l]}, "1" + k, "2" + l, 0) if np.linalg.norm(W[a][k][1] - W[c][l][1]) < 2 else 0)
    for w in SEATS: print(w, "lies between", *[np.concatenate([corners(world(w, made[w][3][-1], made[w][1][-1]), k) for k in JOINTS]).__getattribute__(f)(0)[[0, 2]].round(1) for f in ("min", "max")])
    print(f"one sleeper in another: {worst:.2f} studs")
    out = ["--!strict", "-- Purpose: how each of the Stooper's three sleepers goes down: onto its knees, over, and asleep on the ground.",
           "-- Dependencies: none. Made by tools/stooper/lay.py (change the poses there, never here); read by StooperMotion.",
           "-- Public: Rate (samples a second), Held (seconds the head is held), Channels (their order), per sleeper Turns (tenths of a degree, added to the standing pose),",
           "-- Hips and Head (thousandths of a stud from where they are when it stands, in its own axes).", "return {",
           f"\tRate = {RATE},", f"\tHeld = {HELD},", "\tChannels = { " + ", ".join(f'"{c}"' for c in CHANNELS) + " },"]
    row = lambda v: "{ " + ", ".join(str(int(round(x))) for x in v) + " }"
    for w, (S, hips, head, _) in made.items():
        out.append(f"\t{w} = {{"); out += ["\t\tTurns = {"] + [f"\t\t\t{row(s * 10)}," for s in S] + ["\t\t},"]
        for title, v in (("Hips", hips), ("Head", head[:at_(HELD) + 1])): out += [f"\t\t{title} = {{"] + [f"\t\t\t{row(s * 1000)}," for s in v] + ["\t\t},"]
        out.append("\t},")
    open(sys.argv[1], "w").write("\n".join(out + ["}", ""]))
