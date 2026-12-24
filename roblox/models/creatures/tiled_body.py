"""A long body whose back is covered with overlapping plates, all in one unbroken skin.

Purpose: plates that can never cut through each other. The skin runs over a plate, round its thick free edge, back under it and on into
the next plate, as on an armadillo; bending or lifting only opens and closes the fold.
Dependencies: numpy, creature_kit.py. Public API: TiledBody(...).draw, .weigh (for draw_all), .grid(fine) -> Skin, .base(u, x),
.root(i, x), .from_under_the_edge(path).
"""
from __future__ import annotations

from dataclasses import dataclass, field, fields
from typing import Callable

import numpy as np

from creature_kit import FLESH, GAP, PEARL, ROUGH, SHELL, X, chain, clouds, mix, rgb, smooth_step

THICK = .085  # of the free edge of a plate, in studs for a body as wide as the Keeper
RISE = .18  # how much further a plate stands off the body at its free edge than at its root
SUNK = .02  # the skin between plates lies this far above the body
TIP = .16  # how far the end of the tail bulges out behind its last plate
NEST = .4  # how far below the body the rolled side of a plate ends, as a share of its height
COLLAR = .45  # how far the last plates draw back at their front corners, beside the head, as a share of their length
CORNER = .20  # how far the free edge draws back at the sides of a plate


@dataclass
class Skin:
    """A grid of points, closed round its second axis, and what the weights need to know about each of them."""
    points: np.ndarray
    colours: np.ndarray
    rough: np.ndarray
    share: np.ndarray  # along the spine
    lift: np.ndarray  # 0 at the root of a plate and on bare skin, 1 at a free edge
    plate: np.ndarray  # number of the plate, -1 for bare skin
    base: np.ndarray  # the body under the plates: what lies above each other shares this point
    patch: np.ndarray  # of the faces between a point and the next ones: faces of one patch never lie above each other


@dataclass
class TiledBody:
    spine: np.ndarray  # dense points from the tail to the head
    width: Callable
    depth: Callable
    belly: Callable  # (u, angle) -> points, shade; angle 0 = one side, 90 degrees = the belly
    rows: int
    columns: Callable  # row -> [(from, to), ...] from side to side, -1 to 1
    brim: Callable  # (u, x) -> how much wider than the body the plates are
    spread: float  # how far the brim comes round to the belly
    swell: Callable  # u -> how much deeper than the body the plates are
    flare: Callable = lambda u: 0 * u
    bulk: float = 1.0  # how much thicker the plates are than the Keeper's
    wear: float = 1.0  # how uneven their free edges are
    rise: Callable = lambda i: 1.0  # row -> how much further its plates stand off
    pillow: float = 0.0  # how much the middle of a plate arches above its sides, towards the free edge
    ragged: float = 0.0  # how much longer one plate is than its neighbour, as a share of its length
    ridge: float = .010  # height of the growth rings
    calm: float = 1.0  # how much flatter and calmer the rows beside the head are
    back: float = .45  # how far the next plate runs up under a plate, as a share of its length: wide, so a lifted plate never bares the body
    ends: tuple = (.02, .965)
    seed: int = 21
    shell: Callable = lambda row, p, g: mix(SHELL, g + .1 * clouds(p, 1.6, 3))
    pearl: tuple = PEARL
    flesh: tuple = FLESH
    right: tuple = tuple(X)  # turn it round for a body whose belly would come out on top
    seam: tuple = (-.13, -.045, 0, .045, .13)  # where the light mesh has lines beside a seam between two plates
    front_cap: bool = True  # the end beside the head closes to the end of the spine; False = to its own middle, for one with a bare neck
    round_tip: bool = False  # the last plate itself draws in to the round end of the tail, without an edge around it
    small: bool = False  # a narrow strip of plates that needs few points
    plates: list = field(default_factory=list)

    def __post_init__(self):
        self.edges = np.linspace(*self.ends, self.rows + 1)
        t = np.gradient(self.spine, axis=0)
        self.way = t / np.linalg.norm(t, axis=1)[:, None]
        rs = np.random.RandomState(self.seed)
        self.plates = [(i, a, b) for i in range(self.rows) for a, b in self.columns(i)]
        self.phase = rs.rand(self.rows, 4) * 6.28

    def frame(self, u):
        """Point on the spine, towards the belly, along, sideways."""
        at = np.clip(u, 0, 1) * (len(self.spine) - 1)
        k = np.minimum(at.astype(int), len(self.spine) - 2)
        f = (at - k)[..., None]
        d = self.way[k] * (1 - f) + self.way[k + 1] * f
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        side = np.asarray(self.right, float)
        side = side - d * (d @ side)[..., None]
        side /= np.linalg.norm(side, axis=-1, keepdims=True)
        return self.spine[k] * (1 - f) + self.spine[k + 1] * f, -np.cross(d, side), d, side

    def bend(self, u, e=.012):
        """How strongly the body curls towards its belly: 1 / radius in studs, 0 where it is straight or curls the other way."""
        (p0, n, d0, _), (p1, _, d1, _) = self.frame(np.maximum(np.asarray(u) - e, 0)), self.frame(np.minimum(np.asarray(u) + e, 1))
        return np.maximum(0, ((d1 - d0) * n).sum(-1) / np.linalg.norm(p1 - p0, axis=-1))

    def base(self, u, x):
        """The back under its plates, x = -1 to 1 from side to side."""
        u, x = np.broadcast_arrays(np.asarray(u, float), np.asarray(x, float))
        u = np.clip(u, 0, 1)
        p, n, _, side = self.frame(u)
        ax, w = np.abs(x), self.width(u)
        out = -self.depth(u) * self.swell(u) * (1 - ax ** 2.6) - self.flare(u) * ax ** 1.5 * (1 - ax ** 6) + self.spread * w * ax ** 3
        return p + side * (w * self.brim(u, x) * x)[..., None] + n * out[..., None]

    def _along(self, i, a, x):
        """Share of the spine at a (1 = root, 0 = free edge) of a plate in row i."""
        u0, u1 = self.edges[i], self.edges[i + 1]
        k = 9 / self.rows
        if i == self.rows - 1:  # the front corners beside the head are round
            u1 = u1 - (u1 - u0) * COLLAR * a * (1 - np.sqrt(1 - np.clip((np.abs(x) - .5) / .5, 0, 1) ** 2))
        return u0 + (u1 - u0) * (a * 1.06 - .2 * (1 - a)) - k * (.028 * np.abs(x) ** 3 * (1.2 - a) + .003 * np.sin(9 * x + self.phase[i, 0]) * (1 - a))

    def root(self, i, x):
        """The hidden line a plate turns about."""
        return self.base(self._along(i, 1.0, np.array(x, float)), x)

    def share(self, point) -> float:
        """How far along the spine a point is."""
        return float(np.argmin(((self.spine - np.asarray(point)) ** 2).sum(1)) / (len(self.spine) - 1))

    def from_under_the_edge(self, path, angle=.75, sink=.3) -> list:
        """The path of a leg that grows out of the bare skin beside the belly and passes below the edge of the plates, never through them.
        angle = where on the bare skin it begins: 0 is the side, half pi the belly; sink = how deep inside, in shares of its first part."""
        s, k = np.sign(path[0][0]), self.bulk
        u = self.share(path[0])
        _, n, _, si = self.frame(np.array(u))
        out = si * s * np.sign(si[0])
        root = self.belly(np.array([u]), np.array([angle if (si[0] > 0) == (s > 0) else np.pi - angle]))[0][0]
        hip = self.base(u, s) + n * .34 * k + out * .16 * k
        edge = self.base(self.share(path[1]), s)
        knee = path[1] + n * max(0, .38 * k - float((path[1] - edge) @ n))
        return [root - (hip - root) * sink, hip, knee, *path[2:]]

    def piece(self, fine: bool, low=0, high=None) -> Skin:
        """The part of the skin that carries the plates low to high - 1, for a body too long for one mesh; the cut hides under a plate."""
        skin = self.grid(fine)
        per = len(skin.share) // self.rows
        at = lambda i: per * (self.rows - i) + (i == 0)  # noqa: E731
        return Skin(*(getattr(skin, f.name)[at(self.rows if high is None else high):at(low) + (low > 0)] for f in fields(Skin)))

    def draw(self, m, fine: bool, low=0, high=None):
        """For draw_all: the skin, closed at both ends."""
        skin = self.piece(fine, low, high)
        run = np.linalg.norm(np.diff(skin.points, axis=0), axis=2).mean(1)
        round_ = np.linalg.norm(np.diff(np.concatenate([skin.points, skin.points[:, :1]], 1), axis=1), axis=2)
        m.surface(skin.points, skin.colours, skin.rough, np.concatenate([[0], np.cumsum(run)]), np.concatenate([[0], np.cumsum(round_.mean(0))]), patch=skin.patch)
        rows, cols = skin.share.shape
        for row, ring in ((0, range(cols - 1, -1, -1)), (rows - 1, range(cols))):
            if low if row else high not in (None, self.rows):
                continue
            tip = (self.frame(np.array(1.0))[0] if self.front_cap else skin.points[0].mean(0)) if row == 0 else skin.points[-1].mean(0)
            part_of = int(skin.patch[-1, 0]) if row and self.round_tip else -1
            m.fan([row * cols + j for j in ring], tip, rgb(self.flesh[0]) if part_of < 0 else skin.colours[-1].mean(0), ROUGH["flesh" if part_of < 0 else "shell"], (GAP * (1 + (row > 0)), 0, .1))
            m.patch += [part_of] * cols

    def weigh(self, weights: Callable, low=0, high=None) -> dict:
        """For draw_all: weights(share, lift, plate, base) of every point the light mesh has."""
        skin = self.piece(False, low, high)
        rows, cols = skin.share.shape
        ends = np.array([k for k, end in ((0, high in (None, self.rows)), ((rows - 1) * cols, not low)) if end], int)  # the tips of the two caps follow the ring they close
        pick = lambda q: np.concatenate([q.reshape(rows * cols, *q.shape[2:]), q.reshape(rows * cols, *q.shape[2:])[ends]])  # noqa: E731
        return weights(pick(skin.share), pick(skin.lift), pick(skin.plate), pick(skin.base))

    def weights(self, share, lift, plate, base, joints: list, soft: float, name_of: Callable, parent_of: Callable, stiff: int, swells: dict, reach: float) -> dict:
        """{bone: weights}. joints = [(segment, where it begins)], stiff = rows without bones of their own, or (row, from, to) -> bool, swells = {bone: (point, way out, middle, along)} that reach `reach` studs.
        A swelling moves plate and skin alike, by about half, so they never meet; what is left opens the plates; the rest follows the spine."""
        body = chain(share, [u for _, u in joints], [n for n, _ in joints], soft)
        swell = {}
        long = np.linalg.norm(np.diff(self.spine, axis=0), axis=1).sum()
        for name, (_, way, middle, d) in swells.items():
            v = base - middle
            out = v - np.outer(v @ d, d)
            far = np.linalg.norm(out, axis=1) + 1e-6
            swell[name] = .5 * np.exp(-(v @ d / reach) ** 2) * np.clip(out @ way / far, 0, 1) ** .8
            swell[name] *= smooth_step(4 * reach, 3 * reach, np.abs(share - self.share(middle)) * long)  # only here, not where the body curls past the same height
        total = sum(swell.values())
        swell = {k: w * np.minimum(1, .5 / np.maximum(total, 1e-9)) for k, w in swell.items()}
        left = 1 - sum(swell.values())
        weights = dict(swell)
        for n, (i, a, b) in enumerate(self.plates):
            if not (stiff(i, a, b) if callable(stiff) else i < stiff):
                own = parent_of(i, a, b)  # a plate takes over only what its own segment holds, so bending carries it exactly like the skin below
                taken = np.where(plate == n, lift, 0) * body[own]
                weights[name_of(i, a, b)] = taken * left
                body[own] = body[own] - taken
        weights |= {k: w * left for k, w in body.items()}
        stack = np.array(list(weights.values()))
        stack = np.where(np.argsort(np.argsort(-stack, axis=0), axis=0) < 4, stack, 0)  # Roblox reads four bones per vertex
        stack[stack < .01] = 0
        stack /= stack.sum(0)
        return {k: w for k, w in zip(weights, stack) if w.any()}

    def grid(self, fine: bool) -> Skin:
        full = np.linspace
        steps = (full(0, 1, 56, False), full(0, np.pi, 15), full(0, 1, 9)[1:], full(0, 1, 10)[1:-1]) if fine else ((0, .15, .35, 1 - self.back, 1 - self.back / 2, .92), (0, np.pi / 2, np.pi), (.5, 1), ())  # the same places above and below
        x = full(-1, 1, 280) if fine else self._columns()
        rim = full(0, np.pi, 13 if fine else 4)[1:]
        under = full(0, 1, 9)[1:] if fine else np.array((.5, 1))
        belly = full(.45, np.pi - .45, 130 if fine else 11)
        if self.small:
            steps = (full(0, 1, 28, False), full(0, np.pi, 9), full(0, 1, 5)[1:], full(0, 1, 6)[1:-1]) if fine else ((0, .4, 1 - self.back), (0, np.pi), (1,), ())
            x, belly = (full(-1, 1, 120), full(.45, np.pi - .45, 50)) if fine else (np.array((-1, -.9, -.55, 0, .55, .9, 1)), full(.45, np.pi - .45, 5))
            rim, under = full(0, np.pi, 9 if fine else 3)[1:], full(0, 1, 5)[1:] if fine else np.ones(1)
        out = [[] for _ in range(7)]
        first = {}
        for n, (i, a, b) in enumerate(self.plates):
            first.setdefault(i, []).append((n, a, b))
        for i in range(self.rows - 1, -1, -1):
            for part in self._row(i, first[i], steps, x, rim, under, belly):
                for store, value in zip(out, part):
                    store.append(value)
        n_lip = len(steps[1]) // 2
        upper = len(steps[0]) + n_lip  # from here on a row runs back under its plates
        per = len(steps[0]) + len(steps[1]) + len(steps[2]) + len(steps[3])
        rows = np.arange(self.rows * per + 1)
        down = np.minimum(rows // per, self.rows - 1) * 2 + (rows - np.minimum(rows // per, self.rows - 1) * per >= upper)
        if self.round_tip:
            down = np.minimum(down, 2 * self.rows - 2)  # the last plate has no underside
        n_rim, n_side = len(rim) * 2 // 3, len(rim) + len(under) - 1
        across = np.full(len(x) + 2 * n_side + len(belly), 1)
        across[:len(x) - 1 + n_rim], across[len(across) - n_rim:] = 0, 0
        across[len(x) + n_side:len(x) + n_side + len(belly) - 1] = 2
        patch = down[:, None] * 3 + across[None]
        if self.round_tip:  # its round end is one piece all the way round
            patch[per * (self.rows - 1) + next(k for k, s in enumerate(steps[0]) if s >= .5):] = down[-1] * 3
        return Skin(*(np.concatenate(v) for v in out), patch)

    def soft_belly(self, u, an, roll=(.22, .32, .72, .64), colours=FLESH):
        """Bare, folded skin at shares u of the spine and angles an: 0 and pi are the sides, half pi is the belly. Arrays in, points and shade out.
        roll = where one roll of skin for each row of plates begins and ends."""
        p, n, _, si = self.frame(u)
        co, s = np.cos(an), np.sin(an)
        ring = np.abs(np.cos(np.pi * self.rows * (u - .02) / .945 - .25))
        b = .9 + .12 * ring ** .5
        end = np.sqrt(np.maximum(0, 1 - np.maximum(0, (u - .93) / .07) ** 2)) * np.sqrt(np.maximum(0, 1 - np.maximum(0, (.05 - u) / .05) ** 2))
        w, dp = self.width(u) * b * np.maximum(end, .02), self.depth(u) * b * 1.1 * np.maximum(end, .02)
        front = np.maximum(0, s)
        mid = np.exp(-(co / .34) ** 2) * front
        crease = .03 * front * np.sin(u * 19 * self.rows + 3 * np.sin(co * 3)) * (.4 + .6 * np.abs(co))
        lobe = .1 * front * np.sin(co * 7 + u * 9)
        rib = (.5 - .5 * np.cos(2 * np.pi * (self.rows * (u - .02) / .945 + .1 + .1 * np.sin(3 * co)))) * smooth_step(-.15, .35, s) * smooth_step(roll[0], roll[1], u) * smooth_step(roll[2], roll[3], u)
        out = dp * s * (1 - .42 * mid) + (crease + lobe) * dp + self.spread * .33 * self.width(u) * co * co * (.35 + .65 * smooth_step(-.5, .1, s)) + .1 * self.bulk + .117 * self.bulk * rib
        room = .55 / np.maximum(self.bend(u), 1e-3)  # where the back curls over, the belly must not fold into itself
        out = np.where(out > 0, room * np.tanh(out / room), out)
        q = p + si * (w * co * (1 + .04 * np.sin(u * 47 + co * 3)) + .039 * self.bulk * rib * np.sign(co))[..., None] + n * out[..., None]
        return q, mix(colours, .34 + .42 * ring ** .45 - .26 * mid * (1 - rib) + 2.2 * crease + .26 * rib - .06 + .13 * clouds(q, 1.1))

    def _columns(self):
        """Where the light mesh has its lines: close beside every seam between two plates, few in between."""
        seams = sorted({b for i in range(self.rows) for _, b in self.columns(i) if b < 1})
        near = [q for b in seams for q in (b + s for s in self.seam)]
        rest = [q for q in (-1, -.985, -.945, -.88, -.79, -.66, -.52, -.18, .22, .56, .68, .79, .88, .945, .985, 1) if all(abs(q - n) > .06 for n in near)]
        return np.array(sorted(near + rest))

    def _row(self, i, cols, steps, x, rim, under, belly):
        r, inner, number = np.zeros_like(x), np.zeros_like(x), np.zeros(len(x), int)
        for n, a, b in cols:
            on = (x >= a) & (x <= b)
            r[on], number[on] = (2 * x[on] - a - b) / (b - a), n
            inner[on] = np.where(((r[on] < 0) & (a > -1)) | ((r[on] > 0) & (b < 1)), 1, 0)  # a side with a neighbour
        q = self.phase[i]
        ar = np.abs(r)
        groove = inner * smooth_step(.86, 1, ar)
        k = self.bulk * float(np.clip(self.width(self.edges[i]) / .8 / self.bulk, .3, 1)) * (1 - .12 * self.calm * smooth_step(self.rows * .62, self.rows - 1.5, i))  # thin plates on a thin tail, and flat ones beside the head
        near = 1 - .85 * self.calm * smooth_step(self.rows * .6, self.rows - 1.5, i)  # short rows beside the head keep a calmer edge
        corner = np.where(inner > 0, max(0, near - .3) / .7 * CORNER * (1 - (1 - np.minimum(ar, 1) ** 5) ** (1 / 2.5)), 1.2 * CORNER * np.minimum(ar, 1) ** 4)  # round towards the belly, close beside a neighbour
        edge = corner + (.025 * np.sin(5 * x + q[1]) + .012 * np.sin(13 * x + q[2])) * min(1, k / self.bulk) * self.wear * (.4 + .6 * near) + .035 + .02 * (self.wear - 1)
        edge = edge + self.ragged * np.sin(number * 2.4 + i) * (1 - ar ** 4)
        free = 1 - inner * ar ** 8  # a plate holds on to the skin at its sides
        top = lambda a: (SUNK + (.07 * smooth_step(1, .6, a) + RISE * self.rise(i) * (.45 + .55 * near) * (1 - a) + self.pillow * (1 - ar ** 2.5) * smooth_step(1, .5, a)) * (1 - .6 * near * groove)) * k  # noqa: E731
        thick = THICK * (1 - .55 * near * groove) * k
        run = np.linalg.norm(np.diff(self.base(np.linspace(self.edges[i], self.edges[i + 1], 12), 0.0), axis=0), axis=1).sum() / 1.26  # studs per share of a plate
        begin, end = self._along(i, 1.0, 0 * x), self._along(i - 1, 1.0, 0 * x) if i else np.full(len(x), self.edges[0] * .3)
        on_top, on_lip, on_under, on_skin = steps
        round_tip = self.round_tip and i == 0
        if round_tip:  # fine and light begin the round end at the same place
            on_top = [.5 if s == 1 - self.back else s for s in on_top]
        stages = []
        drift = lambda a: x + .022 * (1 - x ** 4) * np.sin(5.2 * a + q[3] + 2.5 * x)  # noqa: E731  seams wander a little, as if grown
        for s in on_top:
            a = 1 + (edge - 1) * s
            stages.append((a, top(a), (1 - a) / (1 - edge) * free, "top", .80 * s))
        for s in on_lip:
            stages.append((edge - np.sin(s) * thick / 2 / run, top(edge) - thick / 2 * (1 - np.cos(s)), free, "lip", .80 + .04 * s / np.pi))
        for s in on_under:
            a = edge + (1 - edge) * self.back * s  # as thick all the way, so it never comes out through the top
            stages.append((a, top(a) - thick, free * (1 - self.back * s), "under", .84 + .02 * s))
        last_a, last_h = stages[-1][:2]
        for s in (*on_skin, *(() if i else (1,))):  # its end is the root of the next row
            stages.append(((last_a, s), SUNK * k + (last_h - SUNK * k) * (1 - s) ** 3, free * (1 - self.back) * (1 - s) ** 3, "skin", .86 + .14 * s))
        q_next = self.phase[i - 1] if i else q
        drift_next = x + .022 * (1 - x ** 4) * np.sin(5.2 + q_next[3] + 2.5 * x)
        rim_ring = None
        first_round = next(n for n, stage in enumerate(stages) if stage[4] >= .80 * .5 - 1e-9)
        for n_stage, (a, h, lift, kind, gone) in enumerate(stages):
            if kind == "skin":
                last, s = a
                goal = self._along(i - 1, 1.0, x) if i else np.full(len(x), self.edges[0] * .3)
                u = self._along(i, last, x) * (1 - s) + goal * s
                a = np.full(len(x), .2)
            else:
                u = self._along(i, a, x)
            xs = np.clip(drift(np.mean(a)) if kind != "skin" else drift(np.mean(last)) * (1 - s) + drift_next * s, -1, 1)
            base = self.base(u, xs)
            e = .004
            across = self.base(u, np.clip(xs + e, -1, 1)) - self.base(u, np.clip(xs - e, -1, 1))
            across /= np.linalg.norm(across, axis=1, keepdims=True)
            down = self.base(np.clip(u, .02, .98) + .006, xs) - self.base(np.clip(u, .02, .98) - .006, xs)
            normal = np.cross(down, across)
            normal /= np.linalg.norm(normal, axis=1, keepdims=True)
            ring = (a * 3.4 + .5 * x * x + .12 * np.sin(5 * x + q[1])) % 1
            relief = self.ridge * k * np.sin(np.pi * ring) ** 2 * free if kind == "top" else 0
            points = base + normal * np.broadcast_to(h + relief, x.shape)[:, None]
            band = ring * smooth_step(1, .84, ring)  # growth rings that fade out instead of breaking off
            shade = .12 + .85 * band * (.45 + .55 * np.abs(x)) if kind == "top" else np.full(len(x), .5)
            shell = self.shell(i, points, shade * (1 - .9 * groove))
            if kind == "top":
                colour, rough = shell, np.full(len(x), ROUGH["shell"])
            elif kind == "lip":
                t = min(1, (gone - .80) / .04 * 1.6) * (1 - smooth_step(.88, .98, np.abs(x)))[:, None]  # the pale rim runs out before the corner
                colour, rough = shell * (1 - t) + mix(self.pearl, .45 + 0 * x) * t, np.full(len(x), ROUGH["shell"])
            elif kind == "under":
                t = min(1, (gone - .84) / .02 * 1.6)
                colour, rough = mix(self.pearl, .4 + 0 * x) * .85 * (1 - t) + shell * .5 * t, np.full(len(x), ROUGH["shell"])
            else:  # the hidden end of the next plate, darker the deeper it lies
                colour, rough = self.shell(max(i - 1, 0), points, .3 + 0 * x) * (.45 + .4 * s), np.full(len(x), ROUGH["shell"])
            # the brim: round its edge and back to the body
            ub = float(np.mean(begin * (1 - gone) + end * gone))
            skin, tone = self.belly(np.full(len(belly), ub), belly)
            sides = []
            for sg, j, limit in ((1, -1, 0), (-1, 0, -1)):
                tangent, up = across[j] * sg, normal[j]
                high = float(np.broadcast_to(h, x.shape)[j])
                half = high * (1 + NEST) / 2  # what lies on top also goes round further out, so the layers never touch
                turn = smooth_step(0, np.pi, rim)  # while it goes round, a line also comes to its own place on the belly
                under_it = self.base(u[j] * (1 - turn) + ub * turn, x[j])
                round_ = under_it + up * (high - half) + (up * np.cos(rim)[:, None] + tangent * np.sin(rim)[:, None]) * half
                goal = skin[limit]
                back = round_[-1] * (1 - under)[:, None] + goal * under[:, None]
                line = np.concatenate([round_, back[:-1]])
                f = np.concatenate([np.zeros(len(rim)), under[:-1]])
                m = np.concatenate([np.minimum(1, rim / np.pi * 1.5), np.ones(len(under) - 1)])
                c = colour[j] * (1 - m)[:, None] + mix(self.flesh, .30 + .25 * f) * m[:, None]
                sides.append((line, c, np.concatenate([u[j] * (1 - turn) + ub * turn, np.full(len(under) - 1, ub)]), (lift[j] if np.ndim(lift) else lift) * np.concatenate([1 - turn, np.zeros(len(under) - 1)]), number[j], np.concatenate([under_it, np.repeat(under_it[-1:], len(under) - 1, 0)]) * (1 - f)[:, None] + goal * f[:, None]))
            (p1, c1, u1, l1, n1, b1), (p2, c2, u2, l2, n2, b2) = sides
            flat = np.full(len(belly), ROUGH["flesh"])
            if round_tip:
                if n_stage == first_round:
                    rim_ring = (points, p1, skin, p2), (colour, c1, tone, c2)
                    rim_middle = np.concatenate(rim_ring[0]).mean(0)
                    tip = self.frame(np.array(self.edges[0] * .3))
                    ahead = tip[0] - tip[2] * TIP - self.frame(np.array(ub))[0]
                if n_stage > first_round:
                    f = (n_stage - first_round) / (len(stages) - 1 - first_round) * .97 * np.pi / 2
                    points, p1, skin, p2 = (rim_middle + (r - rim_middle) * np.cos(f) + ahead * np.sin(f) for r in rim_ring[0])
                    colour, c1, tone, c2 = rim_ring[1]
                    colour = colour * np.cos(f) + self.shell(0, points, np.full(len(x), .45)) * (1 - np.cos(f))
                    rough = np.full(len(x), ROUGH["shell"])
            elif i == 0:  # the tip of the tail is closed: behind its edge the skin draws in to a blunt round end
                if kind in ("top", "lip"):
                    rim_ring = points, p1, skin, p2
                    rim_middle = np.concatenate(rim_ring).mean(0)
                else:
                    f = (gone - .84) / .16
                    far = -self.frame(np.array(self.edges[0]))[2] * TIP * np.sin(np.pi / 2 * f)
                    points, p1, skin, p2 = (rim_middle + (r - rim_middle) * np.sqrt(max(0, 1 - (f * .9998) ** 2)) + far for r in rim_ring)
                    colour = self.shell(0, points, np.full(len(x), .3 + .3 * f))
            yield ([np.concatenate(v)[None] for v in (
                (points, p1, skin, p2[::-1]), (colour, c1, tone, c2[::-1]), (rough, np.full(len(p1), .65), flat, np.full(len(p2), .65)),
                (u, u1, np.full(len(belly), ub), u2[::-1]), (np.broadcast_to(lift, x.shape), l1, np.zeros(len(belly)), l2[::-1]),
                (number, np.full(len(p1), n1), np.full(len(belly), -1), np.full(len(p2), n2)), (base, b1, skin, b2[::-1]))])
