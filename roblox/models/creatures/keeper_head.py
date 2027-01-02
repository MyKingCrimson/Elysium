"""The Keeper's head: a shell in two halves over heavy folds of skin, with a cluster of eyes in them.

Purpose: the head's surfaces as dense grids; the game mesh takes a few rows and columns of the same grids, so bake and mesh always match.
Dependencies: numpy, scipy, creature_kit.py, far_eye.py. Used by field_keeper.py.
Public API: SPINE_END, head_frame, fold_centre, pieces() -> {part: [Sheet]} (far_eye.draw and weights turn them into meshes), joints(root), told(root) for the JSON.
Rest pose: closed over the head of a sleeper, the halves shut.
In the head's own frame s runs to building right, f to the front and u up.
"""
from __future__ import annotations

import functools
import math
from dataclasses import replace

import numpy as np

from creature_kit import SHELL, X, clouds, mix, rgb, smooth_step
from far_eye import Cluster, Sheet, far_axes, normals as _normals, pick as _pick

SPINE_END = np.array((.05, -.3, 5.55))
HEAD_WAY = np.array((.03, -.93, -.36))  # where the head points
FOLDS = 9
FOLD_TRIANGLES = 4600
COSTS = 2, .1  # turning and sliding; the drawn shape is reached by sliding alone
FOLD_ENDS = "", "Tip", "Hem"  # three joints down each fold
TIP_AT = .70  # how far down the second one takes over
SKIN = ("#46484a", "#dccfbd")
INSIDE = ("#1c2429", "#4d5f65")  # the shell from below
PALE_EDGE = "#93a5a6"
SHELL_THICK = .13
WINGS_AT = .6, -.6, .6  # s (each half on its own side), f, u: the line each half of the shell turns about goes through here, near the neck
WINGS = 25, 60, 20  # degrees at most: how far the tip rises, spreads to the side, and the half leans outwards; like the wing cases of a scarab
EYES_AT, EYES_FACE = (.02, .925, -.40), (0, .97, -.16)
EYES = dict(size=.30, sizes=(1, .82, .68, .52, .40), seed=5, shape=(.85, 1.2), shut=(), raised=.16, bold={3: (.75, .22, .55), 4: (-.75, .22, .60)})  # the outer two stand up to their rims and look sideways: a point or two of light shows from each side


def head_frame():
    """A point in the head, and its up, forward and left."""
    fw = HEAD_WAY / np.linalg.norm(HEAD_WAY)
    si = X.dot(fw) * fw - X
    si /= np.linalg.norm(si)
    up = np.cross(si, fw)
    up = up if up[2] > 0 else -up
    return SPINE_END + up * .1 + fw * .5, up, fw, si


def fold_centre() -> np.ndarray:
    return SPINE_END + np.array((0, .04, -.96))  # the middle of the sleeper's head


MIDDLE, UP, FRONT, _LEFT = head_frame()
SIDE = -_LEFT


def way(s, f, u) -> np.ndarray:
    s, f, u = np.broadcast_arrays(*(np.asarray(q, float) for q in (s, f, u)))
    return s[..., None] * SIDE + f[..., None] * FRONT + u[..., None] * UP


def at(s, f, u) -> np.ndarray:
    return MIDDLE + way(s, f, u)


def _noise(p, scale, seed):
    return clouds(p.reshape(-1, 3), scale, seed).reshape(p.shape[:-1])


def _along(points, t) -> np.ndarray:
    """A smooth curve through (f, u, half width) rows at shares t."""
    from scipy.interpolate import CubicSpline, PchipInterpolator
    points = np.asarray(points, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points[:, :2], axis=0), axis=1) ** .7 + 1e-6)])
    k /= k[-1]
    return np.stack([(CubicSpline if c < 2 else PchipInterpolator)(k, points[:, c])(t) for c in range(3)], -1)


# ---- the shell
PLATES = (  # (rows (f, u, half width) from the hidden root to the free edge, how far its sides come down, growth rings, wear seeds left and right, shade, how far the free edge draws back at the sides)
    (((.62, .40, 1.12), (1.28, .30, 1.24), (1.84, -.16, 1.10), (2.06, -.80, .78), (2.04, -1.24, .40)), .92, 7, (31, 32), .06, .16),
    (((-.02, .62, 1.28), (.66, .71, 1.46), (1.30, .40, 1.42)), 1.02, 4, (71, 83), .03, .20),
    (((-.78, .42, 1.25), (-.2, .745, 1.42), (.50, .735, 1.50)), .80, 3, (35, 36), 0, .22),
)
LAP, LAP_DEEP, LAP_WAY = .12, .14, .05  # studs: the left half runs on under the right one, this far down, and dives over this length


def _plate(k: int, half: int) -> list[Sheet]:
    """Plate k of the left (-1) or right (1) half: a worn, thick leaf of shell with slow growth rings."""
    from scipy.ndimage import gaussian_filter1d as soft
    curve, arch, rings, seeds, shade, blunt = PLATES[k]
    seed = seeds[half > 0]
    rs = np.random.RandomState(seed)
    ph = rs.rand(8) * 6.28
    rows, cols = 150, 220
    a, x = np.linspace(0, 1, rows)[:, None], np.linspace(-1, 1, cols)[None]
    lap = LAP / 1.3
    x0, x1 = (-.004, 1) if half > 0 else (-1, lap)
    across = (x0 + x1) / 2 + (x1 - x0) / 2 * x
    outer = np.clip(half * x, 0, 1)  # 1 = the side that hangs free, 0 = the seam, where both halves are one surface
    own = smooth_step(.02, .40, np.abs(across))  # what makes the halves differ starts away from the seam
    worn = .028 * np.sin(3.1 * across + ph[0]) + .018 * np.sin(7.3 * across + ph[1])
    for _ in range(2):
        chip = rs.uniform(-.8, .8)
        worn = worn - .075 * np.exp(-((across - chip) / .045) ** 2) * rs.uniform(.4, 1)
    share = a * (1 - blunt * np.abs(across) ** 3.2 + .45 * worn * own - .10 * outer ** 8 - .05 * smooth_step(-.002, .02, across * -half))
    f, u, wide = np.moveaxis(_along(curve, np.clip(share, 0, 1)), -1, 0)
    t = np.stack([np.gradient(f, axis=0), np.gradient(u, axis=0)], -1)
    t /= np.maximum(np.linalg.norm(t, axis=-1, keepdims=True), 1e-9)
    nf, nu = -t[..., 1], t[..., 0]
    drop = arch * across ** 2 * (.55 + .45 * share)
    s = wide * np.sin(np.clip(across, -1, 1) * 1.25) / math.sin(1.25)
    s = s + (.045 * np.sin(5.2 * share + .6) + .02 * np.sin(11 * share)) * np.clip(1 - np.abs(across) / .8, 0, 1)  # both halves follow one crooked line
    run = (share + .05 * np.sin(9 * share + ph[4])) * rings + .12 * np.sin(3 * across + ph[2]) + .30 * across ** 2 + .05 * np.sin(11 * across + ph[5])
    ring = 0
    for shift in np.linspace(-.05, .05, 5):  # each band rises slowly and steps down onto the next
        z = np.mod(run + shift, 1)
        ring = ring + np.where(z < .86, (z / .86) ** 1.4, ((1 - z) / .14) ** .8) / 5
    calm = 1 - np.clip((np.abs(x) - .80) / .2, 0, 1) ** 2
    lift = .55 * (.026 * (ring - .45) + .0016 * np.sin(run * 8 * math.pi + ph[6] + 2 * np.sin(3 * across))) * calm + .02 * share ** 3 + .03 * np.sin(2.2 * across + ph[3]) * share * own
    if half < 0:
        lift = lift - LAP_DEEP * smooth_step(-.004, LAP_WAY / 1.3, across)
    p = at(s, f - nf * drop + nf * lift, u - nu * drop + nu * lift)
    n = soft(soft(_normals(p), 5, axis=0, mode="nearest"), 3, axis=1, mode="nearest")
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    n = n if n[rows // 2, cols // 2] @ (FRONT * .3 + UP) > 0 else -n
    edge = np.minimum((1 - a) / .035, (1 - np.abs(x)) / .03).clip(0, 1)
    thick = SHELL_THICK / 2 * np.sqrt(1 - (1 - edge) ** 2)  # a round lip, not a cut one
    colour = mix(SHELL, .205 + .30 * ring * .7075 + .10 * share + shade + .10 * _noise(p, 1.6, 3) + .05 * _noise(p, 7, seed))
    pale = ((1 - np.minimum((1 - a) / .035, (1 - outer) / .03).clip(0, 1)) * .6)[..., None]  # the seam stays dark
    colour = colour * (1 - pale) + rgb(PALE_EDGE) * pale
    carried = {"HalfRight" if half > 0 else "HalfLeft": np.ones(p.shape[:2])}
    long = 12 if k == 0 else 8
    down, over = [0, *np.linspace(.08, .94, long), .985, 1], [0, .015, *np.linspace(.08, .92, 7), .985, 1] if half > 0 else [0, .015, *np.linspace(.08, .80, 6), .907, .945, .985, 1]
    return [Sheet(p + n * thick[..., None], colour, .42, carried, n, _pick(rows, down), _pick(cols, over)),
            Sheet(p - n * thick[..., None], mix(INSIDE, .35 + .3 * ring), .6, carried, -n, _pick(rows, down), _pick(cols, over), room=.6)]  # cut alike, so the lip has no gaps


# ---- the folds
CREST = ((.42, .06, .50), (.35, .08, .67), (.17, .12, .79), (-.12, .11, .74), (-.33, .07, .56), (-.42, .15, .32))  # s, f, u: just under the edge of the skin round the topmost eye
SCALP_FROM, SCALP_TO = .052, .064  # shares of a turn from the front where the scalp begins, to the right and to the left
TIP_FROM = .3  # share of a fold's length where its lower joint begins to take over


def _fold_weights(th, u, follow):
    """th = angle, 0 at the front and growing to building right."""
    out, tip, hem = {}, smooth_step(TIP_FROM, TIP_AT, u) * np.ones_like(th), smooth_step(TIP_AT, .98, u) * np.ones_like(th)
    for k in range(FOLDS):
        near = np.clip(1 - np.abs((th / (2 * math.pi) * FOLDS - k + FOLDS / 2) % FOLDS - FOLDS / 2), 0, 1) * follow
        for end, part in zip(FOLD_ENDS, (1 - tip, tip * (1 - hem), hem)):
            out[f"Fold{k + 1}{end}"] = near * part
    out["Head"] = 1 - follow
    return out


@functools.lru_cache(None)
def _bag(shut: float = 0.0, rows=330, cols=480) -> list[Sheet]:
    """The heavy skin in layers. shut = 1: drawn together under nobody (only drawn_shut looks at that shape)."""
    seed, layers, amount = 4.1, 5.0, .36
    centre = fold_centre()
    u, th = np.linspace(-.12, 1, rows)[:, None], 2 * math.pi * np.arange(cols)[None] / cols
    above, u = np.minimum(u, 0) / -.12, np.maximum(u, 0)
    s, c = np.sin(th), np.cos(th)
    square = lambda q: np.sign(q) * np.abs(q) ** .74  # noqa: E731  hugs the block head
    top = at(1.10 * s * (1 - .35 * above), np.where(c > 0, 1.0, .95) * c * (1 - .3 * above), -.02 + .2 * above)
    hem = np.stack([centre[0] + .82 * square(s) * np.ones_like(u), centre[1] - .86 * square(c) * np.ones_like(u), (3.82 - .36 * np.clip(c, 0, 1) ** 1.5) * np.ones_like(u)], -1)
    k = smooth_step(0, .66, u)[..., None]
    p = top * (1 - k) + hem * k
    p[..., 2] = top[..., 2] * (1 - u ** .9) + hem[..., 2] * u ** .9
    out = np.stack([s, -c, 0 * s], -1) * np.ones_like(u)[..., None]
    p = p + out * (.10 * np.sin(math.pi * np.minimum(1, u * 1.05)))[..., None]
    low = smooth_step(.76, 1, u)
    wave = .50 * np.sin(th + .7 + seed) + .30 * np.sin(2 * th + 3.8 * u + 2.1)
    wave = wave + .24 * np.sin(3 * th - .6 + 3 * u + 1.7 * seed) + .13 * np.sin(5 * th + 4 * u + 1 + seed)
    phase = (u + .045 * np.sin(7 * u + 2 * th) + .03 * np.sin(11 * u - 3 * th + 1)) * layers + wave
    fold = 0
    for shift in np.linspace(-.055, .055, 9):
        q = np.mod(phase + shift, 1)
        fold = fold + np.where(q < .80, (q / .80) ** 1.05, ((1 - q) / .20) ** .5) / 9
    big = .66 + .5 * np.sin(th + 4.2 * u + .9 * seed) ** 2
    fine = .028 * np.sin(13 * th + 2.5 * np.sin(3 * th) + u * 7) * (1 - .6 * fold)
    pull = sum(m * np.exp(-(np.sin((th - b - e * u) / 2) / w) ** 2) for m, b, e, w in ((1, .95, .8, .10), (.8, 4.0, -.6, .08), (.6, 2.6, .3, .07)))
    high = (amount * big * (.45 * smooth_step(0, .10, u) + .55 * smooth_step(.12, .5, u)) * (1 - .45 * low) + .03) * (fold - .30) * 1.35
    high = high * (1 - .5 * pull) - .07 * pull * smooth_step(.05, .35, u) * (1 - low) + fine * smooth_step(.05, .4, u) + .05 * np.exp(-((u - .95) / .04) ** 2)
    p = p + out * high[..., None]
    p[..., 2] -= .07 * fold * smooth_step(.05, .3, u) * (1 - low)
    shade = np.clip(-.04 + .92 * fold * (.72 + .28 * np.sin(2 * th + u * 5) ** 2) + .06 * np.sin(5 * th + u * 9) - .12 * pull + .06 * _noise(p, 3, 5), 0, 1)
    follow = smooth_step(.02, .45, u) * np.ones_like(th)
    if shut:
        near = (shut * (.62 * smooth_step(.18, 1.0, u) ** 1.25 + .34 * smooth_step(.80, 1., u)) * np.ones_like(th))[..., None] * np.array((1, 1, 0))
        p[..., 2] += shut * (.288 * (1 - np.clip(c, 0, 1) ** 1.5) * u ** 2 - .42 * u ** 2)
        p = p * (1 - near) + (centre + np.array((0, .06, 0))) * near
    carried = _fold_weights(th * np.ones_like(u), u, follow)
    inner, first = p - out * .10, 70
    v = np.linspace(0, 1, 90)[:, None]
    ring = inner[first][None]
    roof = ring * (1 - v[..., None]) + (centre + (0, 0, .78) + (ring - centre - (0, 0, .78)) * np.array((.12, .12, .25))) * v[..., None]  # shut above the sleeper's head
    pleat = np.abs(np.sin(th * 8 + 2.2 * v + .4 * np.sin(3 * th))) ** .6
    roof[..., 2] += .10 * pleat * np.sin(math.pi * np.clip(v * 1.05, 0, 1))
    roof_carried = {b: np.ones_like(v) * w[first][None] * (1 - v) for b, w in carried.items()}
    roof_carried["Head"] = 1 - sum(w for b, w in roof_carried.items() if b != "Head")
    from scipy.interpolate import PchipInterpolator  # the scalp: from behind the topmost eye down to the rim of the bag, seen when the shell is open
    w, x = np.linspace(0, 1, 90)[:, None], np.linspace(0, 1, 240)[None]
    crest = at(*PchipInterpolator(np.linspace(0, 1, len(CREST)), CREST)(x[0]).T)[None]
    turn = (SCALP_FROM + (1 - SCALP_FROM - SCALP_TO) * x[0]) * cols
    row = (p - out * .05)[round(.10 / 1.12 * (rows - 1))]
    rim = np.stack([np.interp(turn, np.arange(cols), row[:, k]) for k in range(3)], -1)[None]
    crease = np.abs(np.sin(x * 15 + 2.1 * w + .8 * np.sin(x * 9 + 1))) ** .7
    scalp = crest * (1 - w[..., None]) + rim * w[..., None]
    scalp = scalp + ((.10 - .06 * crease) * np.sin(math.pi * w) * np.sin(math.pi * np.clip(x * 6, 0, .5)) * np.sin(math.pi * np.clip(6 - x * 6, 0, .5)))[..., None] * UP
    some = np.arange(0, cols, 10)
    sheets = [Sheet(p, mix(SKIN, shade), .8, carried, out, _pick(rows, np.linspace(0, 1, 42)), some, True),
              Sheet(inner[first:], mix(SKIN, .30 + .42 * (1 - shade) * (1 - .3 * u))[first:], .8, {b: w[first:] for b, w in carried.items()}, -out[first:], _pick(rows - first, np.linspace(0, 1, 13)), np.arange(0, cols, 16), True, .6),
              Sheet(roof, mix(SKIN, (.12 + .50 * pleat) * (1 - .55 * v) + .05), .8, roof_carried, np.array((0, 0, -1.0)), _pick(90, (0, .3, .7, 1)), np.arange(0, cols, 16), True, .5),
              Sheet(scalp, mix(SKIN, .30 + .36 * (1 - crease) - .10 * np.sin(math.pi * w)), .8, {"Fold1": np.zeros(scalp.shape[:2]), "Head": np.ones(scalp.shape[:2])}, UP,
                    _pick(90, (0, .2, .45, .7, 1)), _pick(240, np.linspace(0, 1, 25)), False, .7)]
    return sheets


# ---- the eyes
@functools.lru_cache(None)
def eyes() -> Cluster:
    from scipy.interpolate import LinearNDInterpolator
    axes, centre = far_axes(way(*EYES_FACE), UP), at(*EYES_AT)
    d = (_bag()[0].points - centre).reshape(-1, 3) @ np.stack(axes, 1)
    front = d[(np.abs(d[:, :2]) < 1.6).all(1) & (d[:, 2] > -1)][::3]
    return Cluster(centre, axes, LinearNDInterpolator(front[:, :2], front[:, 2]), skin=SKIN, carried={"Head": 1.0}, **EYES)


@functools.lru_cache(None)
def _folds() -> list[Sheet]:
    *bag, scalp = _bag()
    skin, *rest = (eyes().sink(sheet, .75) for sheet in bag)
    return [replace(skin, thin=FOLD_TRIANGLES, bent=(skin.points + eyes().sink(_bag(1.0)[0], .75).points) / 2), *rest, scalp]


# ---- into meshes
@functools.lru_cache(None)
def pieces() -> dict:
    """{part: its sheets}. The Folds belong to the body's mesh, the rest to the head's."""
    out = {f"Shell{k + 1}{'Right' if half > 0 else 'Left'}": _plate(k, half) for half in (-1, 1) for k in range(len(PLATES))}
    skin, inner, roof, scalp = _folds()
    out |= {f"Eye{k + 1}": eyes().sheets(k) for k in range(len(EYES["sizes"]))}
    return {**out, "Folds": [skin], "FoldsInner": [inner], "FoldsRoof": [roof], "Scalp": [scalp]}


# ---- the joints
FOLD_ROOTS = ((.0535, -1.2747, 1.3935), (.8533, -1.0897, 1.5454), (1.0302, -.4592, 2.2584), (.9622, .2735, 2.2613), (.424, .6928, 2.2562), (-.2864, .6997, 2.2565),
              (-.8663, .2618, 2.2549), (-.9334, -.4263, 2.256), (-.6774, -1.1365, 1.5099))  # from the sleeper's root; the movements were made for these


def joints(root) -> dict:
    """{bone: (point, parent)} below the Head."""
    out = {"HalfRight": (at(.42, -.60, .55), "Head"), "HalfLeft": (at(-.42, -.60, .55), "Head")}
    out |= eyes().joints("Head")
    skin = _bag()[0]
    tip, hem = (skin.points[round((.12 + u) / 1.12 * (len(skin.points) - 1))] for u in (TIP_AT, .95))
    for k, spot in enumerate(FOLD_ROOTS):
        out[f"Fold{k + 1}"] = root + np.array(spot), "Head"
        col = round(k / FOLDS * skin.points.shape[1])
        out[f"Fold{k + 1}Tip"], out[f"Fold{k + 1}Hem"] = (tip[col], f"Fold{k + 1}"), (hem[col], f"Fold{k + 1}Tip")
    return out


def hinges() -> dict:
    """{half: (point on its line, axis, degrees)} in building axes: one turn that opens it all the way."""
    out = {}
    for half, side in (("HalfRight", 1), ("HalfLeft", -1)):
        def turn(axis, to, what, degrees):
            return _turned((axis * np.sign(np.cross(axis, what) @ to) * math.radians(degrees))[None])[0]
        rise, spread, lean = WINGS
        both = turn(UP, SIDE * side, FRONT, spread) @ turn(SIDE, UP, FRONT, rise) @ turn(FRONT, UP, -SIDE * side, lean)
        angle = math.acos((np.trace(both) - 1) / 2)
        axis = np.array((both[2, 1] - both[1, 2], both[0, 2] - both[2, 0], both[1, 0] - both[0, 1])) / (2 * math.sin(angle))
        out[half] = at(WINGS_AT[0] * side, *WINGS_AT[1:]), axis, math.degrees(angle)
    return out


def _turned(v) -> np.ndarray:
    a = np.linalg.norm(v, axis=-1)[..., None, None] + 1e-12
    x, y, z = np.moveaxis(v, -1, 0)
    k = np.stack([np.stack([0 * x, -z, y], -1), np.stack([z, 0 * x, -x], -1), np.stack([-y, x, 0 * x], -1)], -2)
    return np.eye(3) + np.sin(a) / a * k + (1 - np.cos(a)) / a ** 2 * k @ k


@functools.lru_cache(None)
def _shut_fit(root: tuple):
    """The turn and slide of every fold joint that brings the skin nearest to its drawn shape when it is shut."""
    from scipy.optimize import least_squares
    rest, goal = replace(_bag()[0], carried=_folds()[0].carried), _bag(1.0)[0]
    ix = np.ix_(np.arange(0, 330, 12), np.arange(0, 480, 10))
    p, to = rest.points[ix].reshape(-1, 3), goal.points[ix].reshape(-1, 3)
    names = [f"Fold{k + 1}{tip}" for tip in FOLD_ENDS for k in range(FOLDS)]
    spots = joints(np.array(root))
    pivot = np.array([spots[b][0] for b in names])
    w = np.stack([rest.carried[b][ix].ravel() for b in names], 1)

    def moved(q):
        turn, slide = _turned(q[:, :3]), q[:, 3:]
        return np.einsum("bij,nbj->nbi", turn, p[:, None] - pivot) + pivot + slide - p[:, None]

    def miss(flat):
        q = flat.reshape(-1, 6)
        there = p + (w[..., None] * moved(q)).sum(1)
        return np.concatenate([(there - to).ravel(), math.sqrt(len(p) / len(names)) * (q * np.repeat(COSTS, 3)).ravel()])

    found = least_squares(miss, np.zeros(len(names) * 6), method="trf", max_nfev=25)
    return names, found.x.reshape(-1, 6), float(np.sqrt((miss(found.x)[:p.size] ** 2).mean() * 3))


def drawn_shut(root) -> dict:
    """{fold joint: (turn as axis times radians, slide)} in building axes and relative to its parent, for when it holds nobody."""
    names, q, _ = _shut_fit(tuple(root))
    world = {b: (_turned(v[None, :3])[0], v[3:]) for b, v in zip(names, q)}
    spots, out = joints(np.array(root)), {}
    for b, (turn, slide) in world.items():
        if up := spots[b][1] != "Head" and spots[b][1]:
            above, moved = world[up]
            carried_to = above @ (spots[b][0] - spots[up][0]) + spots[up][0] + moved
            turn, slide = above.T @ turn, above.T @ (spots[b][0] + slide - carried_to)
        angle = math.acos(min(1, max(-1, (np.trace(turn) - 1) / 2)))
        axis = np.array((turn[2, 1] - turn[1, 2], turn[0, 2] - turn[2, 0], turn[1, 0] - turn[0, 1])) / max(2 * math.sin(angle), 1e-9)
        out[b] = axis * angle, slide
    return out


def told(root) -> dict:
    """What the movements need to know, in Roblox axes. A pose = CFrame.new(slide) * CFrame.fromAxisAngle(axis, degrees) as the bone's Transform."""
    from creature_kit import roblox_axes

    def pose(turn, slide):
        angle = float(np.linalg.norm(turn))
        return {"slide": roblox_axes(slide), "axis": roblox_axes(turn / max(angle, 1e-9)), "degrees": round(math.degrees(angle), 2)}
    return {"head": {"about": "0 = the resting pose on a sleeper. Each half turns from 0 to `degrees` about the line through `pivot` along `axis` (CFrame.fromAxisAngle); its bone lies elsewhere. eyeLight: FieldKeeper_Head_Emissive.png is the EmissiveMaskContent of the Head's SurfaceAppearance, its strength is the light. eyes, in the order they notice somebody: `looks` = where each looks at rest, `most` = degrees each of its joints may turn, lightRise = how far its Light joint slides until all of it shows (0 = dark). foldsShut = every fold joint when nobody is under the folds; blend it from 0 to 1.",
                     "halves": {b: {"pivot": roblox_axes(point - root), "axis": roblox_axes(axis), "degrees": round(degrees, 2)} for b, (point, axis, degrees) in hinges().items()},
                     "foldsShut": {b: pose(*q) for b, q in drawn_shut(root).items()}, "eyes": eyes().told()}}


if __name__ == "__main__":
    root = (0, 0, 3.0)
    made = pieces()
    print({k: sum(2 * (len(s.rows) - 1) * (len(s.cols) - (not s.closed)) for s in v) for k, v in made.items()})
    print("shut within", round(_shut_fit(root)[2], 3), "studs;", {b: (round(float(np.degrees(np.linalg.norm(t)))), np.round(s, 2).tolist()) for b, (t, s) in drawn_shut(root).items()})
