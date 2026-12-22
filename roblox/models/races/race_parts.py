"""The race parts: which shapes each people has and how they are drawn.

Purpose: the meshes that make a people recognisable from its outline. Dependencies: race_shape.py.
API: SHAPES {name: function() -> Part}, PEOPLES {people: [(slot, anchor, [shape, ...])]}.
Lore (the sourcebook, Book VIII): a tiefling's mark takes the shape of the feeling the parasite fed on, so each
horn shape is one feeling; the wolves of Beleth carry the change in ears, ruff and tail; an Aesir's body is a
record of worthy foes, built in with dwarven parts.
"""
from __future__ import annotations

import math

import numpy as np

import race_shape as S
from race_shape import Part


# --- Tiefling ------------------------------------------------------------------------------------
def horns_ram():
    """Grief: heavy horns that rise from the temples, curl back outside the hair and down around the ears."""
    p, pts = Part(), [(.31, -.33, .36)]
    for k in range(12):  # a flat spiral beside the head: over the top, down the back, forward under the ear
        a = math.radians(48 + k * 27)
        r = .52 - k * .019
        pts.append((.50 + .36 * S.smooth(0, 6, k) + .16 * S.smooth(6, 11, k), .13 - math.cos(a) * r, .23 + math.sin(a) * r))
    S.horn(p, pts, .190, .014, ridges=19, depth=.17, sides=9, ref=(1, 0, 0), flat=.86, keel=.12, fade=.9, taper=1.15)
    return p.both()


def horns_swept():
    """Longing: slender horns that sweep back over the hair and lift at the tips."""
    p = Part()
    S.horn(p, [(.29, -.40, .40), (.36, -.44, .66), (.45, -.26, .92), (.53, .14, 1.06), (.58, .54, 1.08), (.56, .84, 1.26)], .140, .010, ridges=14, depth=.14, flat=.8, keel=.2, fade=.74, taper=.95)
    return p.both()


def horns_bull():
    """Rage: thick horns that drive out from the brow and turn up."""
    p = Part()
    S.horn(p, [(.36, -.28, .38), (.66, -.36, .52), (.96, -.44, .62), (1.13, -.52, .86), (1.10, -.56, 1.16)], .190, .012, ridges=9, depth=.13, flat=.92, keel=.1, fade=.58, taper=1.0, dark_tip=.35)
    return p.both()


def horns_crown():
    """Pride: tall horns with a row of small ones behind them, worn like a crown."""
    p = Part()
    S.horn(p, [(.21, -.42, .42), (.26, -.48, .74), (.34, -.42, 1.06), (.33, -.26, 1.36)], .118, .010, ridges=11, depth=.13, keel=.2, fade=.68)
    for (x, y, z), (dx, dy), h, r in (((.42, -.32, .44), (.20, -.02), .56, .088), ((.55, -.14, .42), (.24, .04), .44, .072), ((.60, .08, .38), (.26, .10), .34, .058)):
        S.horn(p, [(x, y, z), (x + dx * .55, y + dy * .3, z + h * .45), (x + dx * .8, y + dy, z + h)], r, .008, ridges=5, depth=.12, sides=7, fade=.6)
    return p.both()


def ears_point():
    p = Part()
    S.ear(p, [(.55, -.02, -.03), (.70, .02, .05), (.86, .10, .19)], [(0, .115), (.25, .135), (.6, .085), (1, .012)], (.35, -1, 0))
    return p.both()


def tail_spade():
    """A whip of a tail, low ridges along its back, ending in a ribbed spade."""
    p = Part()
    pts = [(0, -.06, .02), (.10, .30, -.22), (.42, .58, -.80), (.86, .62, -1.22), (1.22, .50, -1.10), (1.40, .42, -.72)]
    S.horn(p, pts, .105, .036, ridges=15, depth=.10, sides=8, ref=(0, 1, 0), flat=1, keel=.25, fade=.95, channel="skin", shade=(.8, .95, .9), taper=.8)
    line = S.spline(pts, 40)
    d = S.unit(line[-1] - line[-4])
    side = S.unit(np.cross(d, [0, 1, 0]))
    up = np.cross(side, d)
    keys = [(-.02, .03), (.05, .10), (.09, .20), (.13, .19), (.24, .13), (.36, .06), (.46, .012)]
    rings, cols = [], []
    for q, w in keys:
        back = -.07 if .06 < q < .11 else 0
        c = line[-1] + d * q
        rings.append([c + side * w + d * back, c + side * w * .5 + up * .022, c + up * .046, c - side * w * .5 + up * .022, c - side * w + d * back, c - side * w * .5 - up * .022, c - up * .046, c + side * w * .5 - up * .022])
        cols.append([.9, .62, .95, .62, .9, .62, .95, .62])
    p.loops("skin", rings, cols, tip=line[-1] + d * .5)
    return p


# --- Werewolf ------------------------------------------------------------------------------------
def fur_ring(p, rows, seed):
    """Rows of fur around the neck. A row = (count, root, middle, end, width, thickness, offset): each a function of the
    angle (0 the front, 90 the side) that gives (distance out, height)."""
    rng = np.random.default_rng(seed)
    for count, root, mid, end, width, thick, off in rows:
        for k in range(count):
            a = 360 * (k + off) / count + rng.uniform(-4, 4)
            rad = math.radians(a)
            fold = abs((a + 180) % 360 - 180)
            d = np.array([math.sin(rad), -math.cos(rad), 0])
            turn = np.array([math.cos(rad), math.sin(rad), 0]) * rng.uniform(-.07, .07)
            size = rng.uniform(.92, 1.08)
            pts = []
            for q, fn in enumerate((root, mid, end)):
                r, z = fn(fold)
                z0 = root(fold)[1]
                pts.append(d * r + turn * q + [0, 0, z0 + (z - z0) * (size if q else 1)])
            S.tuft(p, pts, width * rng.uniform(.85, 1.2), thick, [d + [0, 0, .9], d + [0, 0, .7], d + [0, 0, .15]], tone=rng.uniform(-.06, .05), taper=.58, root=.85)


def ruff_mane():
    """The mane: three layers of fur from the neck over the shoulders, longest on the chest and between the shoulders."""
    p = Part()
    key = lambda a, front, side, back: float(np.interp(a, [0, 40, 90, 140, 180], [front, (front + side) / 2, side, (side + back) / 2, back]))
    box = lambda a: min(1.0 / max(abs(math.sin(math.radians(a))), 1e-3), .5 / max(abs(math.cos(math.radians(a))), 1e-3))  # torso edge
    rows = [
        (20, lambda a: (.42, -.52), lambda a: (min(box(a), 1.02) * .86 + .10, key(a, -.66, -.53, -.62)), lambda a: (min(box(a), 1.10) + .10, key(a, -1.52, -.86, -1.62)), .15, .07, 0),
        (19, lambda a: (.42, -.47), lambda a: (min(box(a), .86) * .84 + .17, key(a, -.56, -.40, -.46)), lambda a: (min(box(a), 1.0) + .20, key(a, -1.18, -.62, -1.24)), .135, .07, .5),
        (17, lambda a: (.44, -.40), lambda a: (key(a, .62, .80, .68), key(a, -.44, -.30, -.30)), lambda a: (key(a, .74, 1.12, .84), key(a, -.86, -.46, -.80)), .12, .06, .2),
    ]
    fur_ring(p, rows, 7)
    return p


def ears_wolf():
    """Tall hollow ears with a fringe of fur at the root and a tuft inside."""
    p = Part()
    S.ear(p, [(.33, .02, .40), (.42, .03, .66), (.50, .07, .92), (.53, .10, 1.06)], [(0, .165), (.2, .195), (.55, .135), (.85, .055), (1, .01)], (.28, -1, .1), cup=.06, thick=.065, channel="hair", inner=(.50, .36, .31), rings=9)
    for x, lean, h, w in ((.24, .05, .30, .055), (.33, .02, .38, .06), (.41, -.03, .30, .05)):
        S.tuft(p, [(x, -.09, .44), (x + .06, -.12, .44 + h * .5), (x + .10 + lean, -.07, .44 + h)], w, .03, (0, -1, .1), rings=4, shade=(.8, 1, 1))
    for x, y, dx, w in ((.17, -.05, -.10, .08), (.50, -.04, .13, .08), (.25, .10, -.06, .10), (.44, .12, .10, .10)):
        S.tuft(p, [(x, y, .46), (x + dx * .5, y, .60), (x + dx * .7, y + .02, .72)], w, .04, (dx * 3, -.6 if y < 0 else 1, .3), rings=4, shade=(.6, .85, 1))
    return p.both()


def tail_wolf():
    """A full brush: long fur laid over a curved spine in overlapping rows, pale at the end."""
    p = Part()
    rng = np.random.default_rng(3)
    spine = S.spline([(0, -.05, .0), (.06, .32, -.12), (.22, .62, -.55), (.42, .68, -1.10), (.52, .52, -1.62), (.50, .38, -1.95)], 80)
    T, A, B = S.frames(spine, np.array([1.0, 0, 0]))
    fat = lambda s: float(np.interp(s, [0, .12, .42, .7, .9, 1], [.12, .20, .31, .27, .11, .02]))
    core = [0, .12, .3, .5, .7, .86]
    rings = [[S.at(spine, s) + (S.at(A, s) * math.cos(t) + S.at(B, s) * math.sin(t)) * fat(s) * .8 for t in np.arange(7) * 2 * math.pi / 7] for s in core]
    p.loops("hair", rings, [[.5] * 7] * len(core), tip=S.at(spine, .97))
    starts = [(.0, 8, .34), (.17, 9, .36), (.35, 10, .36), (.53, 10, .36), (.70, 7, .36), (.84, 4, .30)]
    for r, (s0, count, length) in enumerate(starts):
        for k in range(count):
            t = 2 * math.pi * (k + .5 * (r % 2)) / count + rng.uniform(-.12, .12)
            L = length * rng.uniform(.85, 1.15)
            pts, outs = [], []
            for q, lift in ((0, .72), (.5, 1.05), (1, 1.22 if s0 < .6 else .75)):
                s = min(1.0, s0 + L * q)
                d = S.at(A, s) * math.cos(t) + S.at(B, s) * math.sin(t)
                extra = max(0.0, s0 + L * q - 1)
                pts.append(S.at(spine, s) + d * (fat(s) * lift + .015) + T[-1] * extra)
                outs.append(d)
            tip = .25 * float(S.smooth(.4, .7, s0))
            S.tuft(p, pts, .135 if s0 else .10, .055, outs, rings=4, taper=.55, root=.85, shade=(.5 + tip * .6, .8 + tip * .5, 1.0), tone=rng.uniform(-.07, .05))
    return p


def cuff_fur():
    """Fur down the back of the forearm, sweeping out to a point behind the elbow (around the centre of the left lower arm)."""
    p = Part()
    rng = np.random.default_rng(11)
    for r, (z, n, L, w, lift) in enumerate(((-.12, 8, .36, .105, .05), (.10, 9, .44, .11, .09), (.36, 9, .56, .115, .17))):
        for k in range(n):
            q = (k + .5 * (r % 2)) / (n - .5)  # 0 = the outer side, .5 = the back corner, 1 = the inner side
            x = .5 if q < .3 else .5 - (q - .3) / .7 * .92
            y = -.02 + q / .3 * .5 if q < .3 else .5
            d = S.unit(np.array([.35 if q > .3 else 1.0, 1.0 if q > .3 else .35, 0]))
            size = rng.uniform(.78, 1.12)
            lean = np.array([-d[1], d[0], 0]) * rng.uniform(-.07, .07)
            root = np.array([x, y, z + .10]) - d * .03
            S.tuft(p, [root, root + d * (lift * .55 + .05) + [0, 0, -L * .5 * size], root + lean + d * (lift + .04) + [0, 0, -L * size]], w, .05, d + [0, 0, .25], rings=5, taper=.3, root=.85, tone=rng.uniform(-.05, .04), shade=(.5, .8, 1))
    return p


# --- Aesir ---------------------------------------------------------------------------------------
def graft_antler():
    """The antler of a worthy foe, set in a bolted iron socket with a gold collar."""
    p = Part()
    beam = [(.46, -.24, .52), (.60, -.24, .74), (.86, -.16, .98), (1.05, -.12, 1.30), (1.04, -.20, 1.64), (.90, -.32, 1.92)]
    kw = dict(ridges=6, depth=.035, sides=8, keel=.06, flat=.95, shade=(.55, .84, 1.0))
    S.horn(p, beam, .135, .012, fade=.8, taper=.8, **kw)
    for pts, r in (([(.68, -.24, .80), (.62, -.50, .94), (.64, -.62, 1.22)], .080),
                   ([(.96, -.14, 1.10), (1.24, -.16, 1.20), (1.38, -.26, 1.48)], .080),
                   ([(1.05, -.14, 1.40), (1.24, -.04, 1.58), (1.28, -.06, 1.82)], .062),
                   ([(1.02, -.22, 1.58), (.82, -.12, 1.72), (.72, -.12, 1.94)], .055)):
        S.horn(p, pts, r, .009, fade=.6, **{**kw, "ridges": 4, "sides": 7})
    axis = S.unit(np.array(beam[1]) - beam[0])
    a = S.unit(np.cross(axis, [0, 1, 0]))
    b = np.cross(axis, a)
    ang = 2 * math.pi * np.arange(10) / 10

    def collar(channel, keys, shade):
        rings = [[np.array(beam[0]) + axis * h + (a * math.cos(t) + b * math.sin(t)) * r for t in ang] for h, r in keys]
        p.loops(channel, rings, [[shade * k] * 10 for k in np.linspace(.6, 1, len(keys))])
    collar("iron", [(-.14, .235), (.06, .225), (.11, .20), (.15, .18)], .95)
    collar("gold", [(.14, .185), (.16, .205), (.21, .205), (.23, .165)], 1.0)
    for t in np.arange(6) * math.pi / 3:
        d = a * math.cos(t) + b * math.sin(t)
        S.stud(p, np.array(beam[0]) + axis * .05 + d * .222, d, .036, "gold")
    # an iron brace runs from the socket down the temple, bolted to the skull in front of the hair
    base = np.array(beam[0])
    rows = [[base + np.array([dx, dy, dz]) + np.array([0, 1, 0]) * w for w in (-.075, 0, .075)] for dx, dy, dz in ((.06, -.16, .04), (.16, -.14, -.14), (.19, -.10, -.34), (.17, -.10, -.50))]
    S.plate(p, rows, .04, "iron", .9)
    S.stud(p, rows[2][1] + np.array([.04, 0, 0]), (1, -.2, 0), .036, "gold")
    return p


def arm_graft():
    """A forearm rebuilt from a beaten foe: bone lames over an iron frame, a spur at the elbow and Odin's seal."""
    p = Part()
    S.band(p, (.5, .5), -.50, -.30, .055, "iron", bead=.35, corner=.06)
    S.band(p, (.5, .5), .22, .40, .055, "iron", bead=.35, corner=.06)
    # lames of bone around the outside, each over the next like roof tiles; they dip to a point on the outer side
    path, out = S.ring_path((.51, .51), .05, 5)
    pick = list(range(3, 13))  # from the front corner round the outside to the back
    for z0, z1 in ((-.31, .0), (-.12, .18), (.07, .34)):
        rows, cols = [], []
        for t in (0, .22, .6, 1):
            row = []
            for q, k in enumerate(pick):
                dip = .08 * max(0.0, 1 - abs(q - 4.5) / 4.5)
                row.append(path[k] + out[k] * (.085 - .07 * t) + [0, 0, z0 - dip * (1 - t) + (z1 - z0) * t])
            rows.append(row)
            cols.append([(1.0, .92, .78, .5)[(0, .22, .6, 1).index(t)] * (.94 + .06 * (q % 2)) for q in range(len(pick))])
        S.plate(p, rows, .05, "part", cols)
    S.horn(p, [(.36, .44, .32), (.50, .70, .40), (.60, .86, .66), (.60, .84, .98)], .150, .012, ridges=7, depth=.12, keel=.15, fade=.65, ref=(1, 0, 0))
    # the seal: a gold disc on the front, a wedge-cut star in its middle
    c, o = np.array([.0, -.555, .31]), np.array([0, -1.0, 0])
    ang = 2 * math.pi * np.arange(14) / 14
    p.loops("gold", [[c + [math.cos(t) * r, -h, math.sin(t) * r] for t in ang] for r, h in ((.155, -.02), (.155, .035), (.125, .045), (.115, .02), (.05, .02))], [[k] * 14 for k in (.6, .95, 1, .5, .45)], base_cap=False)
    for t in range(4):
        d = np.array([math.cos(t * math.pi / 2 + math.pi / 2), 0, math.sin(t * math.pi / 2 + math.pi / 2)])
        s = np.array([-d[2], 0, d[0]])
        q = c + o * .02
        p.loops("gold", [[q + d * .015 + s * .008, q + d * .10 + s * .030, q + d * .10 - s * .030, q + d * .015 - s * .008], [q + d * .02 + o * .035, q + d * .092 + s * .014 + o * .035, q + d * .092 - s * .014 + o * .035, q + d * .02 + o * .036]], [[.8] * 4, [1.0] * 4], base_cap=False)
    for z in (-.40, .31):
        for a in (0, 90, 180):
            d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0])
            for w in (-.28, .28):
                S.stud(p, d * .545 + np.array([-d[1], d[0], 0]) * w + [0, 0, z], d, .036, "gold")
    return p


SHAPES = {
    "Horns_Ram": horns_ram, "Horns_Swept": horns_swept, "Horns_Bull": horns_bull, "Horns_Crown": horns_crown,
    "Ears_Point": ears_point, "Tail_Spade": tail_spade,
    "Ears_Wolf": ears_wolf, "Tail_Wolf": tail_wolf, "Ruff_Mane": ruff_mane, "Cuffs_Fur": cuff_fur,
    "Graft_Antler": graft_antler, "Arm_Graft": arm_graft,
}
# Slot order and the first shapes stay as they are in saved looks; new slots and shapes come behind them.
# anchor: Head, Waist (back of the hips), Neck (head space, held by the UpperTorso), LowerArms (both), LeftLowerArm
PEOPLES = {
    "Tiefling": [("Horns", "Head", ["Horns_Ram", "Horns_Swept", "Horns_Bull", "Horns_Crown"]), ("Tail", "Waist", ["Tail_Spade"]), ("Ears", "Head", ["Ears_Point"])],
    "Werewolf": [("Ears", "Head", ["Ears_Wolf"]), ("Tail", "Waist", ["Tail_Wolf"]), ("Ruff", "Neck", ["Ruff_Mane"]), ("Cuffs", "LowerArms", ["Cuffs_Fur"])],
    "Aesir": [("Graft", "Head", ["Graft_Antler"]), ("Arm", "LeftLowerArm", ["Arm_Graft"])],
}
