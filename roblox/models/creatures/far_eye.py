"""The eye all of this kin carry: no eyeball but a way in, thin rims one behind the other and a small cold light where they end.

Purpose: one shape for every caste, and the tools that turn a dense grid of points into a game mesh and its fine twin for the bake.
Dependencies: numpy, creature_kit.py. Used by keeper_head.py and the other castes.
Public API: Sheet, draw, weights, normals, pick, far_axes, Cluster(...).draw/weights/sheets/joints/told/sink, glow_mask.
The deepest eye of a cluster hangs in a chain of joints, Eye1_1 outside to Eye1_4 inside: turned a little each, it bends towards what it looks at.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, replace

import numpy as np

from creature_kit import GAP, Mesh, mix, rgb, simplify, smooth_step

RIM, COLD, LIGHT = ("#152228", "#e2e5dc"), "#a9dedb", ("#0c1a1f", "#dff5f0")
LIGHT_RISE = .12  # height of the dome of light, in shares of the eye


@dataclass
class Sheet:
    points: np.ndarray  # rows, columns, 3
    colour: np.ndarray
    rough: float
    carried: dict  # {bone: weight of each point}
    facing: np.ndarray  # roughly outwards, one for each point or one for all
    rows: np.ndarray  # the ones the game mesh keeps
    cols: np.ndarray
    closed: bool = False
    room: float = 1.0  # share of its real size on the texture sheet
    glow: np.ndarray | None = None  # how much of the light each point gives, 0 to 1
    thin: int = 0  # instead of rows and cols: that many triangles, most where it bends most
    bent: np.ndarray | None = None  # the shape it is thinned in, between its two poses, so both keep their edges


def normals(p) -> np.ndarray:
    n = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def pick(size, stops) -> np.ndarray:
    return np.unique(np.round(np.asarray(stops) * (size - 1)).astype(int))


def _chosen(sheet: Sheet, fine: bool):
    if not fine and not sheet.thin:
        return sheet.rows, sheet.cols
    rows, cols = sheet.points.shape[:2]  # every second one is finer than the texture can show
    return np.unique([*range(0, rows, 2), rows - 1]), np.arange(0, cols, 2) if sheet.closed else np.unique([*range(0, cols, 2), cols - 1])


def draw(m: Mesh, sheets: list[Sheet], fine: bool) -> None:
    for k, sheet in enumerate(sheets):
        rows, cols = _chosen(sheet, fine)
        p, colour = sheet.points[np.ix_(rows, cols)], np.clip(sheet.colour[np.ix_(rows, cols)], 0, 1)
        flip = bool((normals(sheet.points) * sheet.facing).sum() > 0)  # Mesh winds its faces the other way round
        ring = np.concatenate([p, p[:, :1]], 1) if sheet.closed else p
        run = lambda steps: np.concatenate([[0], np.cumsum(steps)]) * sheet.room  # noqa: E731
        along = run(np.linalg.norm(np.diff(p, axis=0), axis=-1).mean(1)) + GAP * k
        around = run(np.linalg.norm(np.diff(ring, axis=1), axis=-1).mean(0))
        base, wide, count = len(m.v), len(cols), ring.shape[1] - 1
        m.v += [tuple(q) for q in p.reshape(-1, 3)]
        m.c += [tuple(q) for q in colour.reshape(-1, 3)]
        m.r += [sheet.rough] * p[..., 0].size
        for i in range(len(rows) - 1):
            for j in range(count):
                quad = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)][::-1 if flip else 1]
                m.f.append(tuple(base + a * wide + b % wide for a, b in quad))
                m.uv.append([(along[a], around[b]) for a, b in quad])
    if not fine and sheets[0].thin:
        assert len(sheets) == 1, "a thinned sheet is a part of its own"
        if sheets[0].bent is not None:
            m.v = [tuple(q) for q in sheets[0].bent[np.ix_(rows, cols)].reshape(-1, 3)]
        m.v = [tuple(q) for q in _between(ring, along, around, simplify(m, sheets[0].thin))]


def _between(grid, along, around, where) -> np.ndarray:
    """The points of a grid at places given in the sheet's own measure."""
    row, col = (np.interp(where[:, k], stops, np.arange(len(stops))) for k, stops in enumerate((along, around)))
    i, j = np.minimum(row.astype(int), len(along) - 2), np.minimum(col.astype(int), len(around) - 2)
    a, b = (row - i)[:, None], (col - j)[:, None]
    return (grid[i, j] * (1 - a) + grid[i + 1, j] * a) * (1 - b) + (grid[i, j + 1] * (1 - a) + grid[i + 1, j + 1] * a) * b


def _four(w: dict) -> dict:
    """Roblox lets four bones hold a point: the strongest stay."""
    table = np.stack(list(w.values()), 1)
    table = np.where(np.argsort(np.argsort(-table, 1), 1) < 4, table, 0)
    table[table < .006] = 0
    return dict(zip(w, (table / table.sum(1, keepdims=True)).T))


def weights(sheets: list[Sheet], points=None) -> dict:
    """{bone: weights} of the game mesh's points, in the order draw lays them. points = where they lie, for a thinned sheet."""
    if sheets[0].thin:
        from scipy.spatial import cKDTree
        which = cKDTree(sheets[0].points.reshape(-1, 3)).query(points)[1]
        return _four({b: w.reshape(-1)[which] for b, w in sheets[0].carried.items()})
    bones = sorted({b for sheet in sheets for b in sheet.carried})
    some = [(sheet, np.ix_(*_chosen(sheet, False))) for sheet in sheets]
    return _four({b: np.concatenate([(sheet.carried[b][ix] if b in sheet.carried else np.zeros(sheet.points.shape[:2])[ix]).ravel() for sheet, ix in some]) for b in bones})


def far_axes(out, up) -> tuple:
    """Sideways, up and out."""
    out = np.asarray(out, float) / np.linalg.norm(out)
    a = np.cross(up, out)
    a /= np.linalg.norm(a)
    return a, np.cross(out, a), out


def _packed(sizes, seed, shape) -> np.ndarray:
    """(x, y, size) of round spots that touch, the first near the middle. shape stretches the whole group."""
    rs = np.random.RandomState(seed)
    out = [(0, 0, sizes[0])]
    for s in sizes[1:]:
        best = None
        for _ in range(900):
            x0, y0, r0 = out[rs.randint(len(out))]
            an, d = rs.rand() * 6.283, (r0 + s) * 1.13 * rs.uniform(1, 1.06)
            x, y = x0 + d * math.cos(an), y0 + d * math.sin(an)
            if all(math.hypot(x - q[0], y - q[1]) >= (q[2] + s) * 1.124 for q in out):
                far = math.hypot(x / shape[0], y / shape[1]) * (1 + .35 * rs.rand())
                if best is None or far < best[0]:
                    best = far, x, y
        out.append((best[1], best[2], s))
    p = np.array(out, float)
    p[:, :2] -= (p[:, :2] * p[:, 2:] ** 2).sum(0) / (p[:, 2] ** 2).sum()
    return p


@dataclass
class Eye:
    x: float  # on the plane of the cluster
    y: float
    wide: float  # half its size
    high: float
    turn: float
    out: np.ndarray  # where it looks, a unit vector
    middle: np.ndarray
    size: float
    seed: float
    deep: float = 1.45  # how far in its light lies, in shares of its size

    def share(self, x, y):
        """1 on the edge of its hole, less inside."""
        c, s = math.cos(self.turn), math.sin(self.turn)
        u, v = (x - self.x) * c + (y - self.y) * s, (self.y - y) * -c - (x - self.x) * s
        an = np.arctan2(v / self.high, u / self.wide)
        return np.hypot(u / self.wide, v / self.high) * (1 + .05 * np.sin(2 * an + self.seed) + .035 * np.sin(3 * an + 2 * self.seed))


class Cluster:
    """Several ways in that have grown into one another, on a patch of skin that sinks into the body all round.

    ground(x, y) = how high the body's own skin lies over the plane at centre. size = half the width of the largest, in studs; sizes = shares of it.
    shut = numbers of those that are nearly closed. carried = {bone: weight} of the skin it sits on; the first bone also carries the eyes.
    bright = how much wider the lights are, for a creature that is seen from afar; up to 1.4.
    bold = {number of the eye: (lean sideways, lift, deep)}: one that shows from the side as well, leaning out by that slope, lifted by shares of the largest, and shallow.
    plain = for a small creature: every way in is one funnel with its rims painted on, turned by one joint."""
    CELLS, EDGE = 260, 1.05  # EDGE: how far the patch reaches past the holes, in sizes of the nearest

    def __init__(self, centre, axes, ground, size, sizes, seed, skin, carried, shape=(1, 1), spread=.24, deep=1.45, raised=.10, shut=(), first=1, rough=.8, plain=False, bright=1.0, bold=None):
        from scipy.ndimage import gaussian_filter, map_coordinates
        self.centre, self.axes, self.size, self.skin, self.carried, self.first, self.deep, self.rough, self.plain, self.bright = centre, axes, size, skin, carried, first, deep, rough, plain, bright
        a, b, out = axes
        rs = np.random.RandomState(seed + 50)
        spots = _packed(sizes, seed, shape) * size
        reach = np.hypot(spots[:, 0], spots[:, 1]).max() + size
        self.reach = reach * 1.15 + 1.15 * size
        self.line = np.linspace(-self.reach, self.reach, self.CELLS)
        x, y = np.meshgrid(self.line, self.line, indexing="ij")
        some = np.linspace(-self.reach, self.reach, 41)
        low = ground(*np.meshgrid(some, some, indexing="ij"))
        low = np.clip(np.where(np.isnan(low), np.nanmin(low), low), -1.1 * reach, .8 * reach)
        cell = np.stack([(q + self.reach) / (2 * self.reach) * 40 for q in (x, y)])
        low = gaussian_filter(map_coordinates(gaussian_filter(low, 1.), cell, order=1), 2)
        calm = gaussian_filter(low, self.CELLS * .07)
        slope = np.gradient(calm, self.line, self.line)
        look = lambda field, px, py: float(map_coordinates(field, [[(q + self.reach) / (2 * self.reach) * (self.CELLS - 1)] for q in (px, py)], order=1)[0])  # noqa: E731
        self.eyes, plane, weight, rim, shade = [], 0, 0, np.zeros_like(x), np.zeros_like(x)
        self.inside = np.full_like(x, 9.0)
        for k, (px, py, s) in enumerate(spots):
            tilt = np.array((px, py)) / reach * spread + rs.uniform(-.13, .13, 2) - .32 * np.array([look(g, px, py) for g in slope])
            tilt = np.clip(tilt, -.5, .5)
            lean, lift, own_deep = (bold or {}).get(k, (0, 0, deep))
            tilt[0] += lean
            turn, flat = rs.uniform(-.7, .7), rs.uniform(.70, .92) * (.38 if k in shut else 1)
            height = look(calm, px, py) + raised * size + .05 * s + lift * size
            way = out + tilt[0] * a + tilt[1] * b
            eye = Eye(px, py, s, s * flat, turn, way / np.linalg.norm(way), centre + px * a + py * b + height * out, s, float(k), own_deep)
            self.eyes.append(eye)
            past = (eye.share(x, y) - 1) * (eye.wide + eye.high) / 2 / s
            near = (np.exp(-np.clip(past, 0, None) * 3) + 1e-9) ** 2
            plane, weight = plane + near * (height - tilt[0] * (x - px) - tilt[1] * (y - py)), weight + near
            lip = s * (.26 * np.exp(-((past - .10) / .13) ** 2) + .11 * np.exp(-((past - .40) / .10) ** 2) - .05 * np.exp(-((past - .27) / .05) ** 2))
            rim = np.logaddexp(rim / (.05 * size), lip / (.05 * size)) * .05 * size  # the rims melt into each other
            shade = np.maximum(shade, .95 * np.exp(-((past - .12) / .13) ** 2) + .45 * np.exp(-((past - .40) / .10) ** 2))
            self.inside = np.minimum(self.inside, past)
        near = 1 - smooth_step(.30, .95, self.inside)
        z = low * (1 - near) + (plane / weight + rim - rim.min()) * near - .30 * size * smooth_step(.50, 1.05, self.inside)
        self.height = gaussian_filter(z, 1.0) - 1.65 * size * np.clip(.03 - self.inside, 0, .5)
        self.colour = np.clip(mix(skin, np.clip(.36 + .55 * shade - .22 * np.exp(-((self.inside - .27) / .06) ** 2), 0, 1)), 0, 1)

    def _at(self, field, x, y):
        from scipy.ndimage import map_coordinates
        spot = [(np.asarray(q) + self.reach) / (2 * self.reach) * (self.CELLS - 1) for q in (x, y)]
        return map_coordinates(field, spot, order=1, mode="nearest")

    def past(self, points) -> np.ndarray:
        """How far points (.., 3) lie outside the holes: 0 on an edge, 1 = one eye's size away. What lies behind the cluster is far from it."""
        d = np.asarray(points) - self.centre
        x, y, z = (d @ q for q in self.axes)
        flat = np.min([(eye.share(x, y) - 1) * (eye.wide + eye.high) / 2 / eye.size for eye in self.eyes], axis=0)
        return flat + np.maximum(0, -z - 2 * self.size) / self.size

    def sink(self, sheet: Sheet, by) -> Sheet:
        """The body's own skin, pushed in where the patch covers it, by most behind the holes. Near the cluster it keeps still with the patch."""
        past = self.past(sheet.points)
        deep = by * (.2 * (1 - smooth_step(.55, .95, past)) + .8 * (1 - smooth_step(-.05, .35, past)))
        moves = smooth_step(.7, 1.6, past)
        home = next(iter(self.carried))
        carried = {bone: w * moves for bone, w in sheet.carried.items() if bone != home}
        carried[home] = 1 - sum(carried.values())
        return replace(sheet, points=sheet.points - deep[..., None] * self.axes[2], carried=carried)

    def _lift(self, x, y) -> np.ndarray:
        a, b, out = self.axes
        return self.centre + x[:, None] * a + y[:, None] * b + self._at(self.height, x, y)[:, None] * out

    # ---- on a body that is drawn as a Mesh
    weigh = None  # the body's own function: points -> bone name or {bone: weights}

    @classmethod
    def on(cls, body: Mesh, begin, towards, out, weigh, home, size, sizes, up=(0, 0, 1), **more) -> "Cluster":
        """A cluster where the line from begin towards a point first meets the body's fine mesh. home = the bone that carries the eyes."""
        import bpy  # noqa: F401  mathutils comes with it
        from mathutils import Vector
        from mathutils.bvhtree import BVHTree
        begin = np.asarray(begin, float)
        spot = BVHTree.FromPolygons(body.v, body.f).ray_cast(Vector(begin), Vector(np.asarray(towards) - begin))[0]
        assert spot, "the line misses the body"
        axes, centre = far_axes(out, up), np.array(spot)
        d = (np.array(body.v) - centre) @ np.stack(axes, 1)
        wide = 9 * size
        d = d[(np.abs(d[:, :2]) < wide).all(1) & (np.abs(d[:, 2]) < 6 * size)]
        cell = np.floor((d[:, :2] + wide) / (2 * wide) * 60).astype(int) @ (61, 1)
        d = d[np.lexsort((-d[:, 2], cell))]
        d = d[np.unique(np.sort(cell), return_index=True)[1]]  # the outermost point of each cell
        from scipy.interpolate import LinearNDInterpolator
        found = cls(centre, axes, LinearNDInterpolator(d[:, :2], d[:, 2]), size, sizes, carried={home: 1.0}, **more)
        found.weigh = weigh
        return found

    def still(self, weigh):
        """The same weights, but round the cluster everything keeps still with its eyes."""
        home = next(iter(self.carried))

        def blended(points):
            points = np.asarray(points)
            w = weigh(points)
            w = {w: np.ones(len(points))} if isinstance(w, str) else w
            moves = smooth_step(.7, 1.6, self.past(points))
            w = {b: q * moves for b, q in w.items()}
            w[home] = w.get(home, 0) + 1 - moves
            return _four(w)
        return blended

    def cut(self, m: Mesh, fine: bool) -> None:
        """Opens the body's skin where the patch covers it, and bends its edge under the patch."""
        if not fine:
            self._refine(m)
        v = np.array(m.v)
        past = self.past(v)
        v -= (.45 * self.size * (1 - smooth_step(.55, .95, past)))[:, None] * self.axes[2]
        m.v = [tuple(q) for q in v]
        keep = [k for k, f in enumerate(m.f) if past[list(f)].max() > .3]
        assert len(keep) < len(m.f), "nothing of the body lies under the cluster"
        m.f, m.uv, m.patch = ([rows[k] for k in keep] if rows else rows for rows in (m.f, m.uv, m.patch))
        used = np.unique([i for f in m.f for i in f])
        new = dict(zip(used.tolist(), range(len(used))))
        m.v, m.c, m.r = ([rows[i] for i in used] for rows in (m.v, m.c, m.r))
        m.f = [tuple(new[i] for i in f) for f in m.f]

    def _refine(self, m: Mesh) -> None:
        """Splits the long edges round the patch, so that its outline can be cut out of a coarse skin."""
        for _ in range(7):
            v = np.array(m.v)
            split = {}

            def halved(i, j):
                key = min(i, j), max(i, j)
                if key not in split:
                    p, q = v[i], v[j]
                    long = np.linalg.norm(p - q)
                    line = p + np.linspace(0, 1, 9)[:, None] * (q - p)
                    if long > .7 * self.size and self.past(line).min() < (.95 if long > 1.4 * self.size else .8):
                        split[key] = len(m.v)
                        m.v.append(tuple((p + q) / 2)), m.c.append(tuple((np.array(m.c[i]) + m.c[j]) / 2)), m.r.append((m.r[i] + m.r[j]) / 2)
                    else:
                        split[key] = None
                return split[key]
            faces, uv, patch = [], [], []
            for k, (f, c) in enumerate(zip(m.f, m.uv)):
                near = [halved(f[i], f[(i + 1) % len(f)]) for i in range(len(f))]
                if any(q is not None for q in near):
                    ring = []
                    for i, q in enumerate(near):
                        ring.append((f[i], tuple(c[i])))
                        if q is not None:
                            ring.append((q, tuple((np.array(c[i]) + c[(i + 1) % len(f)]) / 2)))
                    pieces = _triangles(ring, np.array(m.v))
                else:
                    pieces = [list(zip(f, c))]
                for piece in pieces:
                    faces.append(tuple(q[0] for q in piece)), uv.append([q[1] for q in piece])
                    if m.patch:
                        patch.append(m.patch[k])
            m.f, m.uv, m.patch = faces, uv, patch
            if not any(q is not None for q in split.values()):
                return

    def jobs(self, name: str, mesh: str) -> list:
        """Patch and eyes as entries for draw_all."""
        def eye(k):
            return (f"{name}Eye{k + self.first}", mesh, lambda m, fine: draw(m, self.sheets(k), fine), lambda v: weights(self.sheets(k)), None, None)
        return [(f"{name}Around{self.first}", mesh, self.draw, lambda v: self.weights(), None, None), *(eye(k) for k in range(len(self.eyes)))]

    def _spots(self) -> tuple:
        """Points on the plane and triangles between them for the game mesh: loops round every hole, few between them."""
        import bpy  # noqa: F401  mathutils comes with it
        from mathutils import Vector
        from mathutils.geometry import delaunay_2d_cdt
        points, edges = [], []
        for eye in self.eyes:
            for level in (-.2, .12, .42, 1.0) if self.plain else (-.2, 0, .12, .27, .42, .7, 1.0):
                count = max(8, int(round((10 if self.plain else 18 if level < .5 else 12) * (eye.size / self.size) ** .5)))
                t = 2 * math.pi * (np.arange(count) + .5 * (level > 0)) / count
                k = 1 + level * eye.size * 2 / (eye.wide + eye.high)
                c, s = math.cos(eye.turn), math.sin(eye.turn)
                u, v = np.cos(t) * eye.wide * k, np.sin(t) * eye.high * k
                bent = eye.share(eye.x + u * c - v * s, eye.y + u * s + v * c) / k
                u, v = u / bent, v / bent
                loop = np.stack([eye.x + u * c - v * s, eye.y + u * s + v * c], 1)
                free = np.abs(self._at(self.inside, *loop.T) - level) < .06 if level > -.2 else np.ones(count, bool)
                base = len(points)
                points += loop[free].tolist()
                if free.all():
                    edges += [(base + i, base + (i + 1) % count) for i in range(count)]
        verts, _, faces, *_ = delaunay_2d_cdt([Vector(p) for p in points], edges, [], 0, .012 * self.size)
        verts = np.array([tuple(v) for v in verts])
        middle = np.array([verts[list(f)].mean(0) for f in faces])
        some = self._at(self.inside, *middle.T)
        faces = [f for f, q in zip(faces, some) if -.19 < q < self.EDGE]
        used = np.unique([i for f in faces for i in f])
        new = {old: k for k, old in enumerate(used)}
        return verts[used], [tuple(new[i] for i in f) for f in faces]

    def draw(self, m: Mesh, fine: bool, at=0.0) -> None:
        if fine:
            x, y = (q.ravel() for q in np.meshgrid(self.line, self.line, indexing="ij"))
            i = np.arange(self.CELLS ** 2).reshape(self.CELLS, self.CELLS)
            keep = (self.inside > -.26) & (self.inside < self.EDGE + .1)
            cells = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1)
            faces = cells[keep.ravel()[cells].all(-1)].tolist()
            used = np.unique(faces)
            new = np.zeros(i.size, int)
            new[used] = np.arange(len(used))
            faces, x, y = new[np.array(faces)].tolist(), x[used], y[used]
        else:
            spots, faces = self._spots()
            x, y = spots.T
        base = len(m.v)
        p = self._lift(x, y)
        m.v += [tuple(q) for q in p]
        m.c += np.stack([self._at(self.colour[..., k], x, y) for k in range(3)], 1).tolist()
        m.r += [self.rough] * len(p)
        for f in faces:
            m.f.append(tuple(base + i for i in f))
            m.uv.append([(x[i] + at, y[i]) for i in f])

    def weights(self) -> dict:
        """{bone: weights} of the game mesh's patch."""
        x, y = self._spots()[0].T
        if self.weigh:
            return self.still(self.weigh)(self._lift(x, y))
        return {bone: np.broadcast_to(w(x, y) if callable(w) else w, x.shape).astype(float).copy() for bone, w in self.carried.items()}

    def names(self, k) -> list:
        """The joints of eye k: the deepest one bends in four, the others turn as a whole."""
        n = k + self.first
        return [f"Eye{n}_{j + 1}" for j in range(4)] if k == 0 and not self.plain else [f"Eye{n}"]

    def _rims(self, k):
        """Number of rims, and the middle of the rim at a share of the way in."""
        eye = self.eyes[k]
        side = self.axes[0] * math.cos(eye.turn) + self.axes[1] * math.sin(eye.turn)
        side = side - eye.out * (side @ eye.out)
        side /= np.linalg.norm(side)
        up, seed = np.cross(eye.out, side), eye.seed * 2.1 + self.eyes[0].size
        half = (eye.wide + eye.high) / 2

        def middle(q):
            wander = .16 * q * (1.25 - q) * eye.wide
            return eye.middle + side * wander * math.sin(q * 7.6 + .4 + seed) + up * wander * math.sin(q * 6.4 + 1.2 + seed) + eye.out * (.06 * half - eye.deep * eye.size * q ** .8)
        return max(5, round(5 + 5 * eye.size / self.size)), middle, side, up, half, seed

    def sheets(self, k) -> list[Sheet]:
        """The rims of eye k, the dark end, and its light: a dome that rises through the dark and so grows from a point."""
        eye, joints = self.eyes[k], self.names(k)
        count, middle, side, up, half, seed = self._rims(k)
        v, t = np.linspace(0, 1, 50)[:, None], 2 * math.pi * np.arange(200)[None] / 200
        around = max(8, round(18 * (eye.size / self.size) ** .5))
        keep = np.unique(np.round(np.arange(around) * 200 / around).astype(int))
        found = []
        if self.plain:
            return self._funnel(k, count, middle, side, up, half, seed, keep[::2])
        disc = lambda centre, r, wave=1.0: centre + (eye.wide * r * wave * np.cos(t))[..., None] * side + (eye.high * r * wave * np.sin(t))[..., None] * up  # noqa: E731
        for i in range(count):
            q = i / (count - 1)
            wide = (1 - q) ** 1.15 * .92 + .075
            wave = 1 + .055 * np.sin(2 * t + i * .9 + seed) + .03 * np.sin(3 * t + i * 1.7) + .012 * np.sin(9 * t + i * 2.3)
            r = (wide * (1.16 if i else 1.02) + (.05 if i else 0)) * (1 - v) + wide * .80 * v
            p = disc(middle(q), r, wave) + (half * (.05 * np.sin(v * math.pi) - (.11 if i else .30) * (1 - v) ** 1.4) * np.ones_like(t))[..., None] * eye.out
            shade = ((.12 + .80 * v ** 4) * (1 - .50 * q) + .10 * np.sin(v * math.pi * 7 + np.sin(3 * t + i)) * (1 - q) * v) * np.ones_like(t)
            soft, cold = max(0, 1 - i / 3), (.6 * q ** 1.5 * v ** 3 * np.ones_like(t))[..., None]  # the first rims are still skin
            colour = mix(RIM, shade) * (1 - soft) + mix(self.skin, shade + .1) * soft
            found.append(Sheet(p, colour * (1 - cold) + rgb(COLD) * cold, .3, {joints[min(len(joints) - 1, i * len(joints) // count)]: np.ones(p.shape[:2])}, eye.out, pick(50, (0, .6, 1)), keep, True, glow=np.zeros(p.shape[:2])))
        end, v = middle(1), np.linspace(0, 1, 40)[:, None]
        deep = lambda p, by: p + (by * half * np.ones_like(t))[..., None] * eye.out  # noqa: E731
        p = deep(disc(end, .19 * v), -.08 + 0 * v)
        found.append(Sheet(p, np.broadcast_to(rgb(LIGHT[0]), p.shape), .5, {joints[-1]: np.ones(p.shape[:2])}, eye.out, pick(40, (0, 1)), keep[::2], True))
        shine = np.exp(-(v / .75) ** 2) * np.ones_like(t)
        p = deep(disc(end, .13 * self.bright * v), -.10 - LIGHT_RISE * v ** 2)
        found.append(Sheet(p, mix(LIGHT, shine), .5, {self.light(k): np.ones(p.shape[:2])}, eye.out, pick(40, (0, .5, 1)), keep[::2], True, 2.0, shine))
        return found

    def _funnel(self, k, count, middle, side, up, half, seed, keep) -> list[Sheet]:
        eye = self.eyes[k]
        v, t = np.linspace(0, 1, 160)[:, None], 2 * math.pi * np.arange(200)[None] / 200
        wide, step = 1.04 * (1 - v) ** 1.15 * .92 + .10, np.minimum(v * count, count - 1e-6) % 1
        path = np.array([middle(q) - .30 * half * (1 - q) * eye.out for q in v[:, 0]])[:, None]  # its mouth lies behind the edge of the skin
        ring = lambda r: (eye.wide * r * np.cos(t))[..., None] * side + (eye.high * r * np.sin(t))[..., None] * up  # noqa: E731
        shade = (.06 + .85 * step ** 5) * (1 - .5 * v) + .05 * np.sin(2 * t + 9 * v + seed) * step
        soft, cold = np.maximum(0, 1 - v * count / 2.2)[..., None], (.6 * v ** 1.5 * step ** 3 * np.ones_like(t))[..., None]
        colour = (mix(RIM, shade) * (1 - soft) + mix(self.skin, shade + .1) * soft) * (1 - cold) + rgb(COLD) * cold
        still = {self.names(k)[0]: np.ones(shade.shape)}
        cone = Sheet(path + ring(wide), colour, .3, still, eye.out, pick(160, (0, .4, 1)), keep, True, 2.0, np.zeros(shade.shape))
        v = np.linspace(0, 1, 40)[:, None]
        shine = np.exp(-(v / .75) ** 2) * np.ones_like(t)
        end = middle(1) + ring(.20 * (1 - v)) - .06 * half * eye.out
        floor = Sheet(end, np.broadcast_to(rgb(LIGHT[0]), end.shape), .5, {b: np.ones(shine.shape) for b in still}, eye.out, pick(40, (0, 1)), keep[::2], True)
        dome = middle(1) + ring(.15 * v) - ((.08 + LIGHT_RISE * v ** 2) * half * np.ones_like(t))[..., None] * eye.out
        return [cone, floor, Sheet(dome, mix(LIGHT, shine), .5, {self.light(k): np.ones(shine.shape)}, eye.out, pick(40, (0, 1)), keep[::2], True, 2.0, shine)]

    def light(self, k) -> str:
        return f"Light{k + self.first}"

    def joints(self, parent) -> dict:
        """{bone: (point, parent)}."""
        found = {}
        for k, eye in enumerate(self.eyes):
            count, middle, *_ = self._rims(k)
            names, above = self.names(k), parent
            for j, name in enumerate(names):
                first = next(i for i in range(count) if min(len(names) - 1, i * len(names) // count) == j)
                found[name] = middle(first / (count - 1)), above
                above = name
            found[self.light(k)] = middle(1), above
        return found

    def told(self) -> dict:
        """For the JSON, in Roblox axes: which way each eye looks at rest, and how far its light rises, from 0 = dark to all of it."""
        from creature_kit import roblox_axes
        return {str(k + self.first): {"joints": self.names(k), "looks": roblox_axes(eye.out), "most": [3, 6, 6, 6] if k == 0 and not self.plain else [8], "light": self.light(k),
                                      "lightRise": roblox_axes(eye.out * (LIGHT_RISE + .03) * self._rims(k)[4])} for k, eye in enumerate(self.eyes)}


def _triangles(ring: list, v) -> list:
    """A ring of (vertex, uv) in triangles, always over its shortest cut."""
    out, ring = [], list(ring)
    while len(ring) > 3:
        n = len(ring)
        whole = np.cross(v[ring[n // 3][0]] - v[ring[0][0]], v[ring[2 * n // 3][0]] - v[ring[0][0]])
        best = None
        for i in range(n):
            a, b, c = (v[ring[(i + d) % n][0]] for d in (-1, 0, 1))
            if np.cross(b - a, c - b) @ whole > 1e-9 * (whole @ whole) ** .5 and (best is None or np.linalg.norm(c - a) < best[0]):
                best = np.linalg.norm(c - a), i
        i = best[1] if best else 0
        out.append([ring[i - 1], ring[i], ring[(i + 1) % n]])
        ring.pop(i)
    return [*out, ring]


def glow_mask(folder, stem: str, sheets: list[Sheet], root, size: int) -> None:
    """Writes <stem>_Emissive.png, the EmissiveMaskContent of that mesh: the light at the end and what falls from it on the rims. Run it right after build_skinned."""
    import bpy
    from PIL import Image

    from scipy.spatial import cKDTree
    of = [(sheet, np.ix_(sheet.rows, sheet.cols)) for sheet in sheets if sheet.glow is not None]
    points, shine = np.concatenate([s.points[ix].reshape(-1, 3) for s, ix in of]) - root, np.concatenate([s.glow[ix].ravel() for s, ix in of])
    me = bpy.data.objects[stem].data
    gap, which = cKDTree(points).query(np.array([tuple(v.co) for v in me.vertices]))
    lit = np.where(gap < 1e-3, shine[which], 0)
    assert lit.max() > .5, "the eye was not found on this mesh"
    sheet_uv = me.uv_layers[0].data
    glow = np.zeros((size, size))
    for face in me.polygons:
        if not lit[list(face.vertices)].any():
            continue
        corners = [(np.array(sheet_uv[i].uv) * (1, -1) + (0, 1), lit[v]) for i, v in zip(face.loop_indices, face.vertices)]
        for k in range(1, len(corners) - 1):
            (p, a), (q, b), (r, c) = corners[0], corners[k], corners[k + 1]
            p, q, r = p * size, q * size, r * size
            low, high = np.floor(np.min((p, q, r), 0)).astype(int) - 2, np.ceil(np.max((p, q, r), 0)).astype(int) + 2
            low, high = low.clip(0, size - 1), high.clip(0, size - 1)
            y, x = np.mgrid[low[1]:high[1] + 1, low[0]:high[0] + 1] + .5
            area = (q[0] - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (q[1] - p[1])
            if abs(area) < 1e-6:
                continue
            wq = ((x - p[0]) * (r[1] - p[1]) - (r[0] - p[0]) * (y - p[1])) / area
            wr = ((q[0] - p[0]) * (y - p[1]) - (x - p[0]) * (q[1] - p[1])) / area
            edge = 1.5 / max(math.sqrt(abs(area)), 1)  # a little over the edge, so no dark seam shows
            inside = (wq > -edge) & (wr > -edge) & (wq + wr < 1 + edge)
            cell = glow[low[1]:high[1] + 1, low[0]:high[0] + 1]
            np.maximum(cell, np.where(inside, a + wq * (b - a) + wr * (c - a), 0), out=cell)
    Image.fromarray((glow.clip(0, 1) * 255 + .5).astype(np.uint8)).convert("RGB").save(folder / f"{stem}_Emissive.png")
