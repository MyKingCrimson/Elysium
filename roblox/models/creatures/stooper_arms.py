"""The Stooper's fighting arms: a sickle in the left one, a lash in the right one, both hidden inside the arm while it grips.

Purpose: the pieces that turn a gripping arm into a weapon, and the way every bone goes for it. Used by stooper.py.
Dependencies: numpy, creature_kit.py. Public API: bones(side, arm), add_parts(add, side, arm), moves(side, arm), tuck(side, arm), chain_weights().
How it works: the pieces are drawn and baked the way they stand in the fight. tuck() is how far their bones have gone by then; build_skinned()
moves every point back by that, so the mesh rests with all of it inside the skin. Bones only slide (and the lobes of the pad turn): no scale.
"""
from __future__ import annotations

import functools
import math
from types import SimpleNamespace

import numpy as np

from creature_kit import GAP, clouds, mix, smooth_step

SICKLE, LASH = "Left", "Right"
KEYS = tuple(k / 8 for k in range(9))  # shares of the change for which every way is written down; straight in between

SLATE = ("#15191c", "#4c5559")
EDGE = ("#8d9695", "#e2e1d6")
BELLY = ("#33383a", "#8b877e")
ROUGH = {"blade": .58, "plate": .6, "skin": .76}

LOBES = 6
LOBE_FROM, LOBE_TURN = (.22, .50), 32  # shares of the way down the pad where the lobes begin; degrees they fold shut
PAD_UP, LOBE_UP, LOBE_IN = .40, .74, .64  # the lash draws its pad up under the last plate instead: studs up the arm, more for the lobes, and inwards
BELL = .58  # studs that plate comes down over it
LINING = .03  # the inside of the pad lies this far under its outside

BLADE_LENGTH = 5.7
BLADE_STOPS = np.array((0, .21, .36, .54, .76, 1))  # shares of its length where it has bones, one on the edge and one on the spine
BLADE_ROOT = .30  # studs of it that stay inside the pad
BLADE_THICK = .125
STOWED, STOWED_END = .72, .13  # studs of the arm in which a whole blade lies hidden, and how far that is from its end
SPINES = 5

GROWTH = .79  # of every stretch of the lash from the third joint on
PLATES = 12
SHEATH = (.355, .972)  # shares of the arm between which the plates lie
SHEATH_FULL = .385  # from here the plates stand out all the way
LIP = (.903, .972)  # and between which the last one closes in on the stinger
HIDDEN = (.77, .40)  # half width and half thickness of the plates inside the arm, in radii of the arm
OUT = (.95, .46)  # how far they come out, sideways and up
THORNS, THORN_OUT = 7, .66
HEAD_LENGTH = 3.0
HEAD_STOPS = np.array((0, .52, 1))
SECTORS = ("Left", "Back", "Right", "Belly")


def _hat(x, stops):
    """One row per stop: its share in each x, straight in between."""
    return np.array([np.interp(x, stops, np.eye(len(stops))[k]) for k in range(len(stops))])


def _end(arm):
    """Middle and frame of the arm's end: the way out, sideways and up."""
    middle, r, d, a = arm.limb._at(1)
    return SimpleNamespace(p=middle, r=r, d=d, a=a, b=np.cross(d, a))


def _frames(limb, s):
    m, r, d, a = (np.array(q) for q in zip(*(limb._at(x) for x in np.atleast_1d(s))))
    return m, r, a, np.cross(d, a)


# ---- the arm's own bones
def _middles(stops):
    """Halfway each stretch: there a point of the lash hangs on one bone only, so it bends and grows evenly."""
    return [(a + b) / 2 for a, b in zip(stops, [*stops[1:], 1])]


def rises(arm, share):
    """{bone: weight} of the lash's skin, along the arm."""
    stops, mid = arm.stops, _middles(arm.stops)
    names = [*(f"Arm{arm.side}{k + 1}" for k in range(len(stops) - 1)), f"Pad{arm.side}"]
    rise = [np.ones(len(share))]
    for k in range(1, len(stops)):
        rise.append(smooth_step(stops[k] - .035, stops[k] + .035, share) if k < 3 else np.clip((share - mid[k - 1]) / (mid[k] - mid[k - 1]), 0, 1))
    rise.append(np.zeros(len(share)))
    return {name: rise[k] - rise[k + 1] for k, name in enumerate(names)}


# ---- the pad that folds shut
def _lobe_ways(arm):
    side = np.cross(arm.crown, (1.0, 0, 0))
    side /= np.linalg.norm(side)
    other = np.cross(arm.crown, side)
    return [(side * math.cos(q) + other * math.sin(q), np.cross(arm.crown, side * math.cos(q) + other * math.sin(q))) for q in 2 * math.pi * np.arange(LOBES) / LOBES]


def _lobe_joint(arm, way):
    return arm.centre + arm.crown * .90 + way * .36


def pad_weights(arm, u, t):
    """u = from its middle to its rim, t = round it."""
    down = smooth_step(*LOBE_FROM, u)
    gap = np.abs((t * LOBES - np.arange(LOBES)[:, None] + LOBES / 2) % LOBES - LOBES / 2)
    return {f"Pad{arm.side}": 1 - down} | {f"Lobe{arm.side}{k + 1}": down * np.clip(1 - gap[k], 0, 1) for k in range(LOBES)}


def pad_lining(skin):
    """The inside of the pad, as a function like the pad's own."""
    def point(u, t):
        v, c, r = skin(u, t)
        e = 1e-3
        way = (skin.middle - v) / np.linalg.norm(skin.middle - v)
        n = np.cross(skin(min(1, u + e), t)[0] - skin(max(0, u - e), t)[0], skin(u, t + e)[0] - skin(u, t - e)[0])
        way = way + n / np.linalg.norm(n) * (1 if n @ way > 0 else -1)
        return v + way / np.linalg.norm(way) * LINING * float(smooth_step(1, .85, u)), c * (.72 - .22 * (1 - u)), r  # shut at the rim
    return point


# ---- the sickle
def _arc(x):
    """The hook, in studs from where the blade leaves the arm: how far out, how far inwards, and its direction there."""
    q = np.maximum(np.asarray(x, float), 0) / BLADE_LENGTH
    run = q[..., None] * np.linspace(0, 1, 40)
    turn = .10 * run + 1.5 * run ** 2
    step = q * BLADE_LENGTH
    out, side = (np.trapezoid(f(turn), np.linspace(0, 1, 40), axis=-1) * step for f in (np.cos, np.sin))
    ang = .10 * q + 1.5 * q ** 2
    return out + np.minimum(x, 0), side, np.cos(ang), np.sin(ang)


def _blade_width(u):
    x = u * BLADE_LENGTH
    return np.minimum(.30 + .50 * smooth_step(.10, .34, u), .20 + .6 * smooth_step(1.15, 2.3, x)) * (1 - u ** 2.2 * .95)


def _blade_spot(arm, x, across):
    """A place on the blade that has slid x studs out of the arm, `across` studs from its middle towards the edge."""
    end = _end(arm)
    out, side, c, s = _arc(x)
    inwards = -end.a
    return end.p + np.multiply.outer(out - across * s, end.d) + np.multiply.outer(side + across * c, inwards)


def _blade_stowed(arm, across):
    end = _end(arm)
    return end.p - np.multiply.outer(STOWED * (1 - BLADE_STOPS) + STOWED_END, end.d) - np.multiply.outer(across, end.a)


def _blade_ways(arm):
    """{bone: [place at each key]}; its first place is its joint."""
    ways = {}
    wide, thin = _blade_width(BLADE_STOPS), .15 * (1 - .7 * BLADE_STOPS)
    for side, sign in (("Edge", 1), ("Back", -1)):
        rows = []
        for k in KEYS:
            x = -(STOWED * (1 - BLADE_STOPS) + STOWED_END) * (1 - k) + (BLADE_STOPS * BLADE_LENGTH - BLADE_ROOT) * k
            w = thin + (wide - thin) * smooth_step(.1, 1, k)
            w = np.minimum(w, .20 + .6 * smooth_step(.6, 1.7, x)) if k < 1 else w
            rows.append(_blade_spot(arm, x, sign * w) if k else _blade_stowed(arm, sign * thin))
        for j in range(len(BLADE_STOPS)):
            ways[f"Blade{side}{j + 1}"] = [r[j] for r in rows], f"Arm{arm.side}7"
    return ways


def _draw_blade(m, fine, arm):
    end = _end(arm)
    rows, cols = (220, 48) if fine else (19, 10)
    us = np.linspace(0, 1, rows)

    def point(i, j):
        u, an = us[i], 2 * math.pi * j / cols
        c, s = math.cos(an), math.sin(an)
        f = (u * 8 + .25 * c) % 1
        saw = (f / .9) ** 1.2 if f < .9 else (1 - f) / .1  # the layers it has grown in
        w = float(_blade_width(u))
        thick = BLADE_THICK * (1 - .75 * u) * (.5 - .5 * c) ** .6 + .010
        v = _blade_spot(arm, u * BLADE_LENGTH - BLADE_ROOT, w * c * (1 + .03 * (saw - .5))) + end.b * thick * s * (1 + .2 * (saw - .5))
        edge = float(smooth_step(.30, .62, c) * smooth_step(.12, .22, u))
        return v, mix(SLATE, .10 + .55 * saw * (1 - .4 * edge) + .08 * clouds(v, 2, 4)) * (1 - .95 * edge) + mix(EDGE, .55 + .45 * saw) * .95 * edge, ROUGH["blade"]
    g = m.grid(rows, cols, point, (0, 0, BLADE_LENGTH, 2.8), closed=True, flip=True)
    m.fan([g(rows - 1, j) for j in range(cols)], _blade_spot(arm, BLADE_LENGTH * 1.01 - BLADE_ROOT, 0.0), mix(EDGE, .6), ROUGH["blade"], (GAP, 0, .1))


def _weigh_blade(v, arm):
    rows, cols = 19, 10
    u, c = np.repeat(np.linspace(0, 1, rows), cols), np.tile(np.cos(2 * math.pi * np.arange(cols) / cols), rows)
    u, c = np.append(u, 1), np.append(c, 0)
    along = _hat(u, BLADE_STOPS)
    return {f"Blade{side}{j + 1}": along[j] * (.5 + sign * .5 * c) for side, sign in (("Edge", 1), ("Back", -1)) for j in range(len(BLADE_STOPS))}


def horn(m, fine, base, way, bend, length, r, wide, thin, at=0.0, tone=0.0):
    """A hard hook, thick at its root and blunt at its end."""
    way, bend = (np.array(q, float) / np.linalg.norm(q) for q in (way, bend))
    side = np.cross(way, bend)
    side /= np.linalg.norm(side)
    rows, cols = (40, 20) if fine else (5, 6)
    place = lambda u: base + length * (way * math.sin(1.15 * u) + bend * (1 - math.cos(1.15 * u))) / 1.15  # noqa: E731

    def point(i, j):
        u, an = i / (rows - 1), 2 * math.pi * j / cols
        o = np.cross(side, way * math.cos(1.15 * u) + bend * math.sin(1.15 * u))
        q = r * (1 - u ** 1.15 * .88)
        return place(u) + o * q * math.cos(an) * wide + side * q * math.sin(an) * thin, mix(SLATE, .22 + .35 * ((u * 5) % 1) + .4 * float(smooth_step(.5, 1, u)) + tone), ROUGH["blade"]
    g = m.grid(rows, cols, point, (at, 0, at + length, r * 5), closed=True)
    m.fan([g(rows - 1, j) for j in range(cols)][::-1], place(1.03), mix(SLATE, .9), ROUGH["blade"], (at, r * 5 + .1, .06))


def _spine_spots(arm):
    """(share, length) of the short spines on the outside of the sickle's last rings."""
    return [(q, .36 + .20 * k / SPINES) for k, q in enumerate(np.linspace(.50, .86, SPINES))]


def _spine_weights(arm, s):
    """Which of its three bones carry a spine there."""
    return _hat(np.array([s]), [_middles(arm.stops)[k] for k in (3, 4, 5)])[:, 0]


SPINE_OUT = .43


# ---- the lash
def _plate_line(arm):
    """Shares of the arm at even steps of its full length, so all plates are alike once it has grown."""
    s = np.linspace(*SHEATH, 400)
    m = _frames(arm.limb, s)[0]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(m, axis=0), axis=1))])
    return lambda q: np.interp(np.asarray(q) * run[-1], run, s), run[-1]


def _sector_frames(arm):
    """{station 3..7: (point, ways of the four sectors, how far each goes)}"""
    out = {}
    for k in range(3, 8):
        s = _middles(arm.stops)[k - 1]
        (p,), (r,), (a,), (b,) = _frames(arm.limb, s)
        near, high = (1, 1) if k < 7 else (1.15, 2.6)  # rounder towards the head
        out[k] = p, {"Left": a * r * OUT[0] * near, "Right": -a * r * OUT[0] * near, "Back": -b * r * OUT[1] * high, "Belly": b * r * OUT[1] * high}
        if k == 7:  # the last plate comes down over the pad
            out[k] = p, {sector: way + _end(arm).d * BELL for sector, way in out[k][1].items()}
    return out


def _sheath_weights(arm, s, c, si):
    """{bone: weight} for places at the shares s, at the side c, si = cosine and sine of the angle round the arm."""
    out = {}
    stand = smooth_step(SHEATH[0], SHEATH_FULL, s)
    parts = {"Left": np.where(c > 0, c * c, 0), "Right": np.where(c < 0, c * c, 0), "Belly": np.where(si > 0, si * si, 0), "Back": np.where(si < 0, si * si, 0)}
    along = rises(arm, s)
    own = {k: along[f"Arm{arm.side}{k}"] for k in range(3, 8)}
    own[7] = own[7] + along[f"Pad{arm.side}"]
    for k, w in own.items():
        for sector, q in parts.items():
            out[f"Sheath{sector}{k}"] = w * q * (stand if k == 3 else 1)
    out[f"Arm{arm.side}3"] = 1 - sum(out.values())
    round_ = smooth_step(*LIP, s)  # its end closes in on the stinger and leaves with it
    for sector in SECTORS:
        w = out[f"Sheath{sector}7"]
        out[f"Tip{ {'Back': 'Under', 'Belly': 'Over'}.get(sector, sector) }1"] = w * round_
        out[f"Sheath{sector}7"] = w * (1 - round_)
    return out


def _plate_rows():
    """Where the light mesh has its rows, counted in plates."""
    return np.concatenate([[k + .03, k + .50, k + .90] for k in range(PLATES - 1)] + [[PLATES + q for q in (-.97, -.60, -.36, -.18, -.06, 0)]])


def _on_stinger(arm, v):
    """The places v brought onto the stinger, a little under its surface, so that no edge stands off from it."""
    us = np.linspace(0, .6, 121)
    middles = np.array([_head_spot(arm, u)[0] for u in us])
    near = np.linalg.norm(v[:, None] - middles, axis=2).argmin(1)
    out = v - middles[near]
    return middles[near] + out / np.linalg.norm(out, axis=1)[:, None] * (_head_radius(us[near]) * .93)[:, None]


def _draw_sheath(m, fine, arm):
    line, long = _plate_line(arm)
    cols = 72 if fine else 12
    qs = np.linspace(0, PLATES, 560) if fine else _plate_rows()
    s = line(qs / PLATES)
    p, r, a, b = _frames(arm.limb, s)
    an = 2 * math.pi * np.arange(cols) / cols
    c, si = np.cos(an), np.sin(an)
    f = qs % 1
    f[-1] = 1
    saw = np.where(f < .90, (f / .90) ** 1.3, (1 - f) / .10)  # every plate rises towards its lower edge and drops onto the next one
    saw = np.where(qs > PLATES - 1, np.minimum(f / .9, 1) ** 1.3, saw)
    shut = 1 - .72 * np.clip(qs - PLATES + 1, 0, 1) ** 2  # the last one rounds off over the stinger
    close = smooth_step(PLATES - .7, PLATES, qs)
    points, colours = np.zeros((len(s), cols, 3)), np.zeros((len(s), cols, 3))
    ways, lip = _sector_frames(arm), {name: way for name, way in _slid(_head_ways(arm)).items() if name.startswith("Tip") and name.endswith("1")}
    for j in range(cols):
        w = _sheath_weights(arm, s, np.full(len(s), c[j]), np.full(len(s), si[j]))
        x, y = HIDDEN[0] * r * (1 + .14 * (saw - .6)) * shut * c[j], HIDDEN[1] * r * (1 + .18 * (saw - .6)) * shut * si[j]
        v = p + a * x[:, None] + b * y[:, None]
        for k, (_, way) in ways.items():
            for sector, far in way.items():
                v = v + w[f"Sheath{sector}{k}"][:, None] * far
        for name, far in lip.items():
            v = v + w[name][:, None] * far
        v = v + (_on_stinger(arm, v) - v) * close[:, None]
        dark = float(max(abs(c[j]) ** 3, smooth_step(.25, -.15, si[j])))
        g = .10 + .52 * saw + .12 * clouds(v, 3, 4) + .22 * smooth_step(.80, .90, f) * (f < .97)
        points[:, j] = v
        colours[:, j] = mix(SLATE, g) * dark + mix(BELLY, .25 + .6 * saw) * (1 - dark)
    m.surface(points, colours, np.full(points.shape[:2], ROUGH["plate"]), qs / PLATES * long * 1.35, np.linspace(0, 2.0, cols + 1))
    g = len(m.v) - cols
    m.fan([g + j for j in range(cols)][::-1], p[-1], mix(SLATE, .1), ROUGH["plate"], (GAP, 0, .1))


def _weigh_sheath(v, arm):
    cols = 12
    line, _ = _plate_line(arm)
    qs = _plate_rows()
    an = 2 * math.pi * np.arange(cols) / cols
    s = np.append(np.repeat(line(qs / PLATES), cols), SHEATH[1])
    w = _sheath_weights(arm, s, np.append(np.tile(np.cos(an), len(qs)), 1), np.append(np.tile(np.sin(an), len(qs)), 0))
    end = {"SheathLeft7": .5, "SheathRight7": .5}  # the middle of its end stays in the middle
    for k in w:
        w[k][-1] = end.get(k, 0)
    return w


def _thorns(arm):
    """(side, share, length, tone) of the hooks along both edges, at the lower edge of a plate."""
    line, _ = _plate_line(arm)
    return [(sd, float(line((k + .85) / PLATES)), .68 - .16 * n / THORNS) for n, k in enumerate(range(2, 2 + THORNS)) for sd in (1, -1)]


def _thorn_weights(arm, s):
    w = rises(arm, np.array([s]))
    out = {k: float(w[f"Arm{arm.side}{k}"][0]) for k in range(3, 8)}
    out[7] += float(w[f"Pad{arm.side}"][0])
    return out


def _head_radius(u):
    """The stinger: thick where the last plate lies over it, then to one point."""
    return np.interp(u, (0, .16, .34, .55, .78, 1), (.335, .345, .295, .205, .11, .012))


def _head_spot(arm, u):
    """The middle of the stinger, which bends inwards, and the way out from it towards its edge there."""
    end = _end(arm)
    bend = 1.05 * u ** 2.2
    slope = 1.05 * 2.2 * u ** 1.2 / HEAD_LENGTH
    out = (end.d * slope - end.a) / math.hypot(1, slope)
    return end.p + end.d * (u * HEAD_LENGTH * (1 - .05 * u) - .25) - end.a * bend, -out, end.b


HEAD_SIDES = {"Left": (1, 0), "Right": (-1, 0), "Over": (0, 1), "Under": (0, -1)}
HOOKS = ((.27, .46, "Right"), (.44, .30, "Left"), (.56, .36, "Left"))  # share of the stinger, length, and the bone that carries it
HOOKS_STOWED = {"Right": (-.34, .10), "Left": (-.62, .10)}  # along the arm and sideways, in studs from its end


def _hook_base(arm, u):
    spot, side, _ = _head_spot(arm, u)
    return spot - side * float(_head_radius(u)) * .78


def _head_ways(arm):
    end, ways = _end(arm), {}
    thin, aside = np.array((.075, .055, .012)), (0, -.055, -.03)  # how it lies in the arm
    for name, (x, y) in HEAD_SIDES.items():
        rows = []
        for k in KEYS:
            row = []
            for j, u in enumerate(HEAD_STOPS):
                spot, side, up = _head_spot(arm, u)
                hidden = end.p - end.d * (STOWED * (1 - u) + STOWED_END) + end.a * aside[j]
                wide = thin[j] + (float(_head_radius(u)) - thin[j]) * float(smooth_step(.3, 1, k))
                off = (spot - hidden) @ end.a
                row.append(hidden + end.d * ((spot - hidden) @ end.d) * k + end.a * off * float(smooth_step(.2, 1, k)) + (side * x + up * y) * wide)
            rows.append(row)
        for j in range(3):
            ways[f"Tip{name}{j + 1}"] = [row[j] for row in rows], f"Arm{arm.side}7"
    for name, (along, side) in HOOKS_STOWED.items():
        out = _hook_base(arm, next(u for u, _, bone in HOOKS if bone == name))
        hidden = end.p + end.d * along + end.a * side
        ways[f"Barb{name}"] = [hidden + end.d * ((out - hidden) @ end.d) * k + end.a * ((out - hidden) @ end.a) * float(smooth_step(.45, 1, k)) for k in KEYS], f"Arm{arm.side}7"
    return ways


HEAD_ROWS, HEAD_COLUMNS = (0, .10, .22, .34, .46, .58, .70, .82, .92, 1), 10


def _draw_head(m, fine, arm):
    us = np.linspace(0, 1, 200) if fine else HEAD_ROWS
    cols = 60 if fine else HEAD_COLUMNS

    def point(i, j):
        u, an = us[i], 2 * math.pi * j / cols
        c, s = math.cos(an), math.sin(an)
        spot, side, up = _head_spot(arm, u)
        f = (u * 9 + .2 * c) % 1
        saw = (f / .9) ** 1.2 if f < .9 else (1 - f) / .1  # grown in layers, like the sickle
        r = float(_head_radius(u)) * (1 + .05 * (saw - .5) * (1 - u))
        keel = float(smooth_step(.25, .5, u)) * max(0, -c) ** 3  # its inner side sharpens into an edge
        v = spot + side * r * c * (1 + .12 * keel) + up * r * s * (1 - .35 * float(smooth_step(.25, .5, u)) * max(0, -c))
        edge = float(smooth_step(.62, .90, -c) * smooth_step(.20, .42, u))
        tone = mix(SLATE, .16 + .50 * saw + .10 * clouds(v, 2, 4))
        return v, tone * (1 - .95 * edge) + mix(EDGE, .55 + .45 * saw) * .95 * edge, ROUGH["blade"]
    g = m.grid(len(us), cols, point, (0, 0, HEAD_LENGTH, 1.7), closed=True)
    m.fan([g(len(us) - 1, j) for j in range(cols)][::-1], _head_spot(arm, 1.008)[0], mix(EDGE, .8), ROUGH["blade"], (GAP, 0, .06))


def _weigh_head(v, arm):
    cols = HEAD_COLUMNS
    an = 2 * math.pi * np.arange(cols) / cols
    u = np.append(np.repeat(HEAD_ROWS, cols), 1)
    c, s = (np.append(np.tile(f(an), len(HEAD_ROWS)), q) for f, q in ((np.cos, 1), (np.sin, 0)))
    along = _hat(u, HEAD_STOPS)
    out = {}
    for name, (x, y) in HEAD_SIDES.items():
        q = c * x + s * y
        for j in range(3):
            out[f"Tip{name}{j + 1}"] = along[j] * np.where(q > 0, q * q, 0)
    return out


def _slid(ways):
    return {name: places[-1] - places[0] for name, (places, _) in ways.items()}


def _turn(station):
    """When the plates there come out: one after another down the arm, so it darkens from the shoulder to the tip."""
    start = .10 + .13 * (station - 3)
    return start, start + .30


# ---- what stooper.py asks for
def _ways(arm) -> dict:
    """{bone: ([place at each key], parent)} of everything that only slides, measured in the arm as it rests."""
    out = {}
    mid = _middles(arm.stops)
    if arm.side == SICKLE:
        out |= _blade_ways(arm)
        for n, k in enumerate((3, 4, 5)):
            (p,), _, (a,), _ = _frames(arm.limb, mid[k])
            out[f"Spines{n + 1}"] = [p + a * SPINE_OUT * float(smooth_step(.1, .9, q)) for q in KEYS], f"Arm{arm.side}{k + 1}"
        return out
    for k, (p, ways) in _sector_frames(arm).items():
        for sector, way in ways.items():
            out[f"Sheath{sector}{k}"] = [p + way * float(smooth_step(*_turn(k), q)) for q in KEYS], f"Arm{arm.side}{k}"
        (a,) = _frames(arm.limb, mid[k - 1])[2]
        for side, sign in (("Left", 1), ("Right", -1)):
            out[f"Thorns{side}{k}"] = [p + a * sign * THORN_OUT * float(smooth_step(_turn(k)[0] + .06, _turn(k)[1] + .12, q)) for q in KEYS], f"Arm{arm.side}{k}"
    return out | _head_ways(arm)


def bones(arm) -> dict:
    """{bone: (point, parent)}"""
    lobes = {f"Lobe{arm.side}{k + 1}": (_lobe_joint(arm, way), f"Pad{arm.side}") for k, (way, _) in enumerate(_lobe_ways(arm))}
    return lobes | {name: (places[0], parent) for name, (places, parent) in _ways(arm).items()}


def tuck(arm) -> dict:
    """{bone: how far it has gone in the fight}, while the arm itself has not grown."""
    return _slid(_ways(arm))


def moves(arm) -> dict:
    """{bone: {"slide": [way at each key], "turn": {"axis", "degrees": [at each key]}}} from rest, in building axes."""
    out = {name: {"slide": [p - places[0] for p in places]} for name, (places, _) in _ways(arm).items()}
    for k, (way, hinge) in enumerate(_lobe_ways(arm)):
        if arm.side == LASH:
            out[f"Lobe{arm.side}{k + 1}"] = {"slide": [(arm.crown * LOBE_UP - way * LOBE_IN) * float(smooth_step(.25, .72, q)) for q in KEYS]}
            continue
        out[f"Lobe{arm.side}{k + 1}"] = {"turn": {"axis": hinge, "degrees": [LOBE_TURN * float(smooth_step(0, .8, q)) for q in KEYS]}}
    if arm.side == LASH:
        joints = [arm.limb.axis(s)[0] for s in arm.stops]
        for k in range(3, len(joints) - 1):
            out[f"Arm{arm.side}{k + 1}"] = {"slide": [(joints[k] - joints[k - 1]) * GROWTH * q for q in KEYS]}
        out[f"Pad{arm.side}"] = {"slide": [arm.crown * PAD_UP * float(smooth_step(.25, .72, q)) for q in KEYS]}
    return out


def add_parts(add, mesh, arm):
    """Everything but the arm and the outside of its pad, for a parts() with add(name, mesh, draw, weigh, share)."""
    inside = pad_lining(arm.pad)

    def draw_lining(m, fine):
        na, nb = (41, 84) if fine else (7, 28)  # the same points as the outside, so neither cuts through the other
        m.grid(na, nb, lambda i, j: inside(1 / 3 + 2 / 3 * i / (na - 1), j / nb), (0, 0, .8, 2.0), closed=True, split=True)
    u, t = np.repeat(np.linspace(1 / 3, 1, 7), 28), np.tile(np.arange(28) / 28, 7)
    add(f"Lining{arm.side}", mesh, draw_lining, lambda v: pad_weights(arm, u, t))
    bind = functools.partial
    if arm.side == SICKLE:
        add("Blade", mesh, bind(_draw_blade, arm=arm), bind(_weigh_blade, arm=arm))
        for k, (s, length) in enumerate(_spine_spots(arm)):
            (p,), (r,), (a,), _ = _frames(arm.limb, s)
            d = arm.limb.axis(s)[1]
            w = _spine_weights(arm, s)
            add(f"Spine{k + 1}", mesh, bind(horn, base=p + a * (SPINE_OUT - r * .62), way=a - d * .15, bend=-d, length=length, r=.13, wide=1.0, thin=.8),
                lambda v, w=w: {f"Spines{n + 1}": np.full(len(v), w[n]) for n in range(3)}, "Spine1" if k else None)
        return
    add("Sheath", mesh, bind(_draw_sheath, arm=arm), bind(_weigh_sheath, arm=arm))
    for k, (sd, s, length) in enumerate(_thorns(arm)):
        (p,), (r,), (a,), _ = _frames(arm.limb, s)
        d = arm.limb.axis(s)[1]
        w = _thorn_weights(arm, s)
        side = "Left" if sd > 0 else "Right"
        out = sum(q * _frames(arm.limb, _middles(arm.stops)[n - 1])[2][0] for n, q in w.items()) * sd * THORN_OUT
        add(f"Thorn{k + 1}", mesh, bind(horn, base=p - a * sd * r * .40 + out, way=a * sd * .72 - d * .85, bend=-d, length=length, r=.12, wide=1.0, thin=.7),
            lambda v, w=w, side=side: {f"Thorns{side}{n}": np.full(len(v), q) for n, q in w.items()}, "Thorn1" if k else None)
    add("Tip", mesh, bind(_draw_head, arm=arm), bind(_weigh_head, arm=arm))
    for k, (at, length, bone) in enumerate(HOOKS):
        side = _head_spot(arm, at)[1]
        add(f"Barb{k + 1}", mesh, bind(horn, base=_hook_base(arm, at), way=-side * .8 - _end(arm).d * .55, bend=-_end(arm).d, length=length, r=.10, wide=1.0, thin=.8, tone=.1), lambda v, bone=bone: f"Barb{bone}", "Barb1" if k else None)
