"""Cracks for the baked veins: every mineral splits along its own planes, drawn as ribbons that lie on the ore and share one picture.

Purpose: replaces the "_Crack" mesh of a baked vein by three: "_Crack" (round the first blow), "_Reach" (the same, grown and wider; it takes the place of the first) and "_Loose" (on the piece "A", falls with it).
Dependencies: the FBX and sizes.json of build_ores.py. The picture comes from crack_picture.py; its cells are STRIPS and PITS here.
Usage: python cracks.py <baked folder> <out folder> <Ore,Ore|all>   (an ore with a second shape takes that one and drops the "B" from its name)
"""
from __future__ import annotations

import json
import math
import shutil
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import forge

LIFT = 0.065  # above the stone: closer flickers (smooth-check.md)
STRIPS = [(i / 8 + 0.004, (i + 1) / 8 - 0.004) for i in range(4)]  # u of the four strips, wide to thin; v repeats
PITS = [(0.5, 0.0), (0.5, 0.5)]  # lower corner of the two crushed spots, half a picture wide
BLOWS = (0.0, 125.0, -125.0)  # degrees from the front: a player can stand on any side
SECOND = ("Coal", "Copper", "Iron", "Lead", "Silver", "ColdIron", "Gold", "Amethyst", "Sapphire", "Obsidian", "Emerald", "Ruby")

# way: the headings (degrees from the mineral's own axis) a crack may take; None = wanders. run: studs between two kinks. arms: cracks from one blow.
# on: the pieces it runs over, where the ore itself is too thin or the rock is what splits. blows, foot, aside, rim: where to look for the first blows.
# riders: stones that start above this height fall with the first piece. short, pits: for small rocks, shorter cracks and smaller crushed spots. bend: how crooked. rings: shell-shaped breaks round the blow. axis: the mineral's axis in the vein. wide: the widest crack in studs.
HABIT = {
    "Coal": dict(on=("Stone",), way=(62, 80, 104, 242, 260, 284), run=0.6, arms=4, bend=7, axis=(1, 0, 0.12), wide=0.9, crumb=0.4, loose=0.65, pits=0.6, head=1.9, foot=0.5, blows=(0.0, 0.0, 0.0, 125.0, -125.0), aside=3.2),  # upright through the beds, as coal splits; its loose lumps shift by themselves (VeinLook, slack)
    "Copper": dict(on=("Stone",), crumb=0.5, short=0.95, pits=0.75, blows=(0.0, 0.0, 0.0, 0.0, 125.0, -125.0), foot=0.1, head=0.7, aside=4.0, way=None, run=0.65, arms=5, bend=22, axis=(0, 0, 1), wide=0.85),  # through tough lava
    "Iron": dict(way=None, run=0.55, arms=6, bend=20, axis=(0, 0, 1), wide=0.72, rings=1),  # radiating, as the needles in it grow
    "Lead": dict(dull=0.45, on=("Stone",), crumb=0.5, way=(0, 90, 180, 270), run=0.7, arms=3, bend=0, axis=(1, 0, 0.3), wide=0.62),  # cleaves in cubes
    "Silver": dict(on=("Stone",), crumb=0.5, loose=0.65, short=0.95, pits=0.75, blows=(0.0, 0.0, 0.0, 0.0, 125.0, -125.0), foot=0.1, head=0.45, aside=4.0, way=(0, 40, 75, 128, 180, 220, 255, 308), run=0.8, arms=3, bend=3, axis=(1, 0, 0.35), wide=0.85),  # calcite: leaning blocks
    "ColdIron": dict(way=(0, 60, 120, 180, 240, 300), run=1.1, arms=4, bend=2, axis=(0.3, 0, 1), wide=0.6),  # along its crossed bands
    "Gold": dict(riders=5.0, on=("Stone",), blows=(20.0, -20.0, 60.0, -60.0, 180.0), foot=0.2, aside=1.6, way=None, run=0.5, arms=3, bend=26, axis=(0, 0, 1), wide=0.6),
    "Amethyst": dict(rim=1, blows=(0.0, 0.0, 0.0, 0.0, 125.0, -125.0), foot=0.32, head=2.8, aside=5.0, way=None, run=0.8, arms=4, bend=18, axis=(0, 0, 1), wide=0.46),
    "Sapphire": dict(way=(0, 48, 90, 132, 180, 228, 270, 312), run=0.9, arms=4, bend=8, axis=(0.2, 0, 1), wide=0.55),
    "Obsidian": dict(way=None, run=0.6, arms=5, bend=12, axis=(0, 0, 1), wide=0.4, rings=1),  # glass: shells
    "Emerald": dict(way=(0, 42, 90, 138, 180, 222, 270, 318), run=1.0, arms=4, bend=8, axis=(0.1, 0, 1), wide=0.55),
    "Ruby": dict(way=(0, 60, 120, 180, 240, 300), run=0.8, arms=5, bend=5, axis=(1, 0, 0.2), wide=0.4),
    "Platinum": dict(way=None, run=0.6, arms=5, bend=20, axis=(0, 0, 1), wide=0.75),
    "Diamond": dict(way=(0, 60, 120, 180, 240, 300), run=1.3, arms=5, bend=0, axis=(0, 0, 1), wide=0.7),
    "Mithral": dict(way=None, run=1.0, arms=5, bend=22, axis=(0, 0, 1), wide=0.75),
    "Adamante": dict(way=(0, 45, 135, 180, 225, 315), run=1.2, arms=5, bend=4, axis=(0, 0, 1), wide=0.8),
    "GlacialObsidian": dict(way=None, run=0.9, arms=5, bend=12, axis=(0, 0, 1), wide=0.7, rings=1),
    "CopperWall": dict(way=None, run=0.65, arms=5, bend=22, axis=(0, 0, 1), wide=0.6),
    "CopperWallShort": dict(way=None, run=0.65, arms=5, bend=22, axis=(0, 0, 1), wide=0.6),
    "IronWall": dict(way=None, run=0.6, arms=5, bend=26, axis=(0, 0, 1), wide=0.6),
}
STEP = 0.3


class Ground:
    """The outside of the vein: where a crack can lie."""

    def __init__(self, objects):
        self.owner, verts, faces = [], [], []
        for o in objects:
            base = len(verts)
            verts += [v.co.copy() for v in o.data.vertices]
            for p in o.data.polygons:
                faces.append([base + i for i in p.vertices])
                self.owner.append(o.name.partition("_")[2] or "Stone")
        self.tree = BVHTree.FromPolygons(verts, faces)
        self.low, self.high = (Vector(f(v[i] for v in verts) for i in range(3)) for f in (min, max))

    def hit(self, at, way, far):
        p, n, i, d = self.tree.ray_cast(at, way.normalized(), far)
        if p is None:
            return None
        return p, (n if n.dot(way) < 0 else -n), self.owner[i]

    def open(self, p, n, room=0.3):
        """Nothing stands right in front of the spot."""
        return p.z > 0.12 and self.hit(p + n * 0.04, n, room) is None

    def step(self, p, n, d, far):
        """One step over the surface, round an edge or up a wall. Returns point, normal, heading, owner."""
        wall = self.hit(p + n * 0.08, d, far)
        if wall:
            q, m, who = wall
            if m.dot(n) < -0.3:
                return None
            e = d + n if m.dot(n) < 0.7 else d
        else:
            down = self.hit(p + d * far + n * 0.25, -n, 0.6)
            if down:
                q, m, who = down
                e = d
            else:  # over an edge
                back = self.hit(p + d * far - n * 0.3, -d, far + 0.2)
                if not back:
                    return None
                q, m, who = back
                e = -n
        e = e - m * e.dot(m)
        if e.length < 0.05 or not self.open(q, m):
            return None
        return q, m, e.normalized(), who


def turned(d, n, degrees):
    return (Matrix.Rotation(math.radians(degrees), 3, n) @ d).normalized()


def near(way, ref, d, n):
    """The allowed heading closest to d."""
    base = ref - n * ref.dot(n)
    if base.length < 0.2:
        base = Vector((0.3, 0.2, 1)) - n * n.dot(Vector((0.3, 0.2, 1)))
    base.normalize()
    return max((turned(base, n, a) for a in way), key=lambda q: q.dot(d))


class Drawer:
    def __init__(self, ground, habit, rng):
        self.g, self.h, self.rng, self.taken, self.stair = ground, habit, rng, [], False

    def heading(self, d, n):
        h, r = self.h, self.rng
        if h["way"]:
            ways = sorted((near((a,), Vector(h["axis"]), d, n) for a in set(h["way"])), key=lambda q: -q.dot(d))
            pick = ways[1] if self.stair and ways[1].dot(d) > 0.05 else ways[0]  # down in steps, never back round into a hook
            self.stair = not self.stair
            return turned(pick, n, r.uniform(-1, 1) * h["bend"])
        return turned(d, n, r.choice((-1, 1)) * r.uniform(0.5, 1.6) * h["bend"])

    def crowded(self, p, own, room):
        return any((p - q).length < (room if tag != own else 0.42) for q, tag in self.taken)

    def run(self, p, n, d, length, keep, tag, room=0.5, start=0.35, curve=0.0):
        """Follows the surface; keep = the pieces it may lie on."""
        row, gone, since, away = [(p, n)], 0.0, 0.0, d
        while gone < length:
            if curve:
                d = turned(d, n, curve * STEP)
            elif since >= self.h["run"] * (1.0 if self.h["way"] else 1.7) * self.rng.uniform(0.7, 1.3):
                flat = away - n * away.dot(n)
                d, since = self.heading(flat.normalized() if flat.length > 0.1 else d, n), 0.0
            got = self.g.step(p, n, d, STEP)
            if not got or got[3] not in keep or gone > start and self.crowded(got[0], tag, room):
                break
            hop = (got[0] - p).length
            p, n, d = got[0], got[1], got[2]
            gone, since = gone + max(hop, 0.05), since + max(hop, 0.05)
            row.append((p, n))
        self.taken += [(q[0], tag) for q in row]
        return row, d

    def ribbon(self, bm, uv, row, w0, w1, strip, v0=0.0, point=0.0):
        """A band of two faces across, each edge set down on the stone. Straight stretches keep few points. point = studs over which it opens from nothing."""
        slim = [row[0]]
        for a, b, c in zip(row, row[1:], row[2:]):
            if (b[0] - a[0]).normalized().dot((c[0] - b[0]).normalized()) < 0.985 or b[1].dot(slim[-1][1]) < 0.97 or (b[0] - slim[-1][0]).length > 1.1:
                slim.append(b)
        slim.append(row[-1])
        whole = sum((b[0] - a[0]).length for a, b in zip(slim, slim[1:])) or 1
        u0, u1 = STRIPS[strip]
        at, before = 0.0, None
        for i, (p, n) in enumerate(slim):
            a, b = slim[max(0, i - 1)][0], slim[min(len(slim) - 1, i + 1)][0]
            if i:
                at += (p - a).length
            along = b - a
            side = along.cross(n)
            if side.length < 1e-4:
                continue
            side.normalize()
            half = (w0 + (w1 - w0) * (at / whole) ** 0.9) / 2 * (min(1, 0.06 + at / point) if point else 1)
            line = []
            for k in (-1, 0, 1):
                q = p + side * half * k
                if k:  # the rim lies on the stone; past an edge it draws in instead of sticking out
                    for much in (1.0, 0.6, 0.3):
                        down = self.g.hit(p + side * half * k * much + n * 0.3, -n, 0.45)
                        if down and down[1].dot(n) > 0.45:
                            q = down[0] + (down[1] + n).normalized() * (LIFT + 0.015)
                            break
                    else:
                        q = p + n * LIFT
                else:
                    q = q + n * LIFT
                line.append(bm.verts.new(q))
            v = v0 + at / (7 * max(0.35, (w0 + w1) / 2))
            if before:
                for k in (0, 1):
                    f = bm.faces.new((before[0][k], before[0][k + 1], line[k + 1], line[k]))
                    um = (u0 + u1) / 2
                    left, right = (u0, um) if k == 0 else (um, u1)
                    for loop, c in zip(f.loops, ((left, before[1]), (right, before[1]), (right, v), (left, v))):
                        loop[uv].uv = c
            before = (line, v)

    def net(self, p, n, size):
        """A small net laid over the stone, or None where the stone is not flat enough for it."""
        up = Vector((0, 0, 1)) - n * n.z  # the picture's light comes from above, so it stays upright
        y = up.normalized() if up.length > 0.2 else n.orthogonal().normalized()
        x, N, net = y.cross(n), 4, {}
        for i in range(N + 1):
            for j in range(N + 1):
                down = self.g.hit(p + x * (i / N - 0.5) * size + y * (j / N - 0.5) * size + n * 0.4, -n, 0.6)
                if not down or down[1].dot(n) < 0.86 or abs((down[0] - p).dot(n)) > 0.16 * size:
                    return None
                net[i, j] = down[0] + n * 2 * LIFT  # over the cracks that start here
        return net

    def pit(self, bm, uv, p, n, size, which):
        """The chipped hollow where the pick struck; smaller until it lies flat."""
        N = 4
        net = next((k for k in (self.net(p, n, size * f) for f in (1, 0.8, 0.62)) if k), None)
        if not net:
            return
        net = {k: bm.verts.new(q) for k, q in net.items()}
        c = PITS[which]
        for i in range(N):
            for j in range(N):
                k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if all(q in net for q in k):
                    f = bm.faces.new([net[q] for q in k])
                    f.material_index = 1
                    for loop, q in zip(f.loops, k):
                        loop[uv].uv = (c[0] + 0.004 + q[0] / N * 0.492, c[1] + 0.004 + q[1] / N * 0.492)


def clip(bm, g, crumb=0.7) -> None:
    """Nothing sticks out past the stone and no crumbs are left: a face stays only if all of it lies close to the surface."""
    def off(q):
        return g.tree.find_nearest(q)[3]
    def folded(f):
        return abs(g.tree.find_nearest(f.calc_center_median())[1].dot(f.normal)) < 0.6
    bm.normal_update()
    bad = [f for f in bm.faces if f.material_index == 0 and (folded(f) or max([off(f.calc_center_median())] + [off(e.verts[0].co.lerp(e.verts[1].co, 0.5)) for e in f.edges] + [off(v.co) for v in f.verts]) > LIFT + 0.075)]
    bmesh.ops.delete(bm, geom=bad, context="FACES")
    for part in islands(bm):
        size = max((max(v.co[i] for v in part) - min(v.co[i] for v in part)) for i in range(3))
        if size < crumb:
            bmesh.ops.delete(bm, geom=list(part), context="VERTS")


def left(line, there) -> list:
    """The stretches of a line that still lie on a crack, from 1.2 studs on."""
    parts, now = [], []
    for p in line + [None]:
        near = there.find_nearest(p)[3] if p is not None else None
        if near is not None and near < 0.14:
            now.append(p)
            continue
        if len(now) > 1 and sum((b - a).length for a, b in zip(now, now[1:])) > 1.2:
            parts.append(now)
        now = []
    return parts


def draw(objects, name, runs):
    """runs is filled with the middle lines of the first arms, one list for each blow: the way light takes from the hit outward."""
    habit, rng = HABIT[name], np.random.default_rng(sum(map(ord, name)))
    whole = [o for o in objects if o.name.partition("_")[2] in ("", "A", "B", "C")]
    g = Ground(whole)
    pen, tall = Drawer(g, habit, rng), g.high.z - g.low.z
    nets = {}
    for k in ("Crack", "Reach", "Loose"):
        bm = bmesh.new()
        nets[k] = (bm, bm.loops.layers.uv.new("UV"))
    body, wide, wall = habit.get("on", ("Stone", "B", "C")), 1.65 * habit["wide"] * (0.8 + 0.035 * tall), "Wall" in name
    middle = (g.low + g.high) / 2
    ends, tag, blown, short, pits = [], 0, [], habit.get("short", 1.0), habit.get("pits", 1.0)
    for b, turn in enumerate((0.0, 0.0) if wall else habit.get("blows", BLOWS)):
        out = Vector((math.sin(math.radians(turn)), -math.cos(math.radians(turn)), 0))
        best = None
        for _ in range(200):  # the flattest open spot at arm's height
            z = g.low.z + min(tall * 0.55, 3.4) * rng.uniform(habit.get("foot", 0.55), habit.get("head", 1.2)) if not wall else rng.uniform(g.low.z * 0.5, g.high.z * 0.5)
            x = Vector((middle.x + (b * 2 - 1) * 0.25 * (g.high.x - g.low.x), 0, 0)) if wall else Vector((middle.x, middle.y, 0))
            at = x + Vector((0, 0, z)) + out.cross(Vector((0, 0, 1))) * rng.uniform(-1, 1) * habit.get("aside", 1.3)
            got = g.hit(at + out * 20, -out, 40)
            if not got or got[2] not in body or got[1].dot(out) < 0.35 or habit.get("rim") and abs(turn) < 90 and got[0].y > g.low.y + 0.32 * (g.high.y - g.low.y):
                continue
            if any((got[0] - q).length < 2.4 for q in blown):
                continue
            around = sum(1 for a in range(0, 360, 45) if g.step(got[0], got[1], turned(got[1].orthogonal().normalized(), got[1], a), 0.55))
            score = (5 if pen.net(got[0], got[1], wide * 2.1 * pits) else 2 if pen.net(got[0], got[1], wide * 1.35 * pits) else 0) + around + 2 * got[1].dot(out) + (1.5 if got[2] == "B" else 0)
            if best is None or score > best[0]:
                best = (score, got)
        if not best:
            continue
        p, n, _ = best[1]
        blown.append(p)
        tag += 1
        spot = tag
        pen.pit(*nets["Crack"], p, n, wide * 2.1 * pits, b % 2)
        pen.pit(*nets["Reach"], p, n, wide * 2.7 * pits, b % 2)
        runs.append([])
        first = turned(n.orthogonal().normalized(), n, rng.uniform(0, 360))
        for i in range(habit["arms"]):
            d = turned(first, n, 360 * i / habit["arms"] + rng.uniform(-18, 18))
            if habit["way"]:
                d = near(habit["way"], Vector(habit["axis"]), d, n)
            row, e = pen.run(p, n, d, (tall * rng.uniform(0.13, 0.24) + 0.5) * short, body, spot, 0.5, 1.0)
            if len(row) > 2:
                strip, v0 = int(rng.integers(0, 2)), rng.uniform()
                pen.ribbon(*nets["Crack"], row, wide * 0.95, wide * 0.05, strip, v0, 0.3)
                on, e = pen.run(*row[-1], e, tall * 0.42 * short * rng.uniform(0.7, 1.2), body, spot, 0.5, 0.7)
                runs[-1].append([q[0] + q[1] * 2 * LIFT for q in row + on[1:]])
                pen.ribbon(*nets["Reach"], row + on[1:], wide * 1.25, wide * 0.05, strip, v0, 0.3)
                for q in (row[-1], on[len(on) // 2]):
                    away = turned((on[-1][0] - row[0][0]).normalized(), q[1], rng.choice((-1, 1)) * rng.uniform(35, 75))
                    flat = away - q[1] * away.dot(q[1])
                    if flat.length > 0.05:
                        ends.append((q, flat.normalized(), spot, wide * 0.6))
                for q in row[2:-1:3]:  # hair branches
                    if rng.uniform() < 0.35:
                        away = turned(row[-1][0] - row[0][0], q[1], rng.choice((-1, 1)) * rng.uniform(45, 80))
                        flat = away - q[1] * away.dot(q[1])
                        if flat.length > 0.05:
                            twig, _ = pen.run(q[0], q[1], flat.normalized(), rng.uniform(0.6, 1.3), body, spot, 0.25)
                            if len(twig) > 2:
                                for k, w in (("Crack", 0.4), ("Reach", 0.55)):
                                    pen.ribbon(*nets[k], twig, wide * w, wide * 0.03, 3, 0.3)
        for r in range(habit.get("rings", 0)):  # shells round the blow
            far = wide * (1.5 + 1.25 * r)
            for a in range(3):
                d = turned(first, n, 120 * a + 40 * r + rng.uniform(-15, 15))
                q = g.step(p, n, d, far)
                if q and q[3] in body:
                    tag += 1
                    arc, _ = pen.run(q[0], q[1], turned(q[2], q[1], 90), far * rng.uniform(1.1, 1.7), body, tag, 0.0, 99, math.degrees(1 / far))
                    if len(arc) > 2:
                        for k in ("Crack", "Reach")[r > 0:]:
                            pen.ribbon(*nets[k], arc, wide * 0.6, wide * 0.08, 2, 0.6, 0.6)
    def spreads(todo, keep, net, reach, most):
        nonlocal tag
        count = 0
        while todo and count < most:
            (p, n), d, own, w = todo.pop(0)
            row, e = pen.run(p, n, d, reach * rng.uniform(0.7, 1.2), keep, own, 0.5, 0.6)
            if len(row) < 3:
                continue
            count += 1
            if keep is body:
                runs.append([[q[0] + q[1] * 2 * LIFT for q in row]])
            pen.ribbon(*net, row, w, w * 0.05, int(rng.integers(0, 3)), rng.uniform(), 0.7)
            for q in (row[len(row) // 3], row[2 * len(row) // 3]):
                away = turned((row[-1][0] - row[0][0]).normalized(), q[1], rng.choice((-1, 1)) * rng.uniform(35, 75))
                flat = away - q[1] * away.dot(q[1])
                if flat.length > 0.05 and w > wide * 0.3:
                    todo.append((q, flat.normalized(), own, w * 0.62))
    spreads(ends, body, nets["Reach"], tall * 0.26 * short, 10)
    # the piece that will fall: cracks climb it from where it joins the rest
    seat = [g.tree.ray_cast(o_ + d * 20, -d, 40) for o_, d in ((Vector((middle.x + rng.uniform(-3, 3), middle.y + rng.uniform(-2, 2), rng.uniform(g.low.z, g.high.z))), Vector((math.sin(a), -math.cos(a), 0))) for a in rng.uniform(-math.pi, math.pi, 900))]
    top = sorted(((q[0], q[1] if q[1].dot(q[0] - middle) > 0 else -q[1]) for q in seat if q[0] is not None and g.owner[q[2]] == "A" and g.open(q[0], q[1])), key=lambda q: q[0].z)
    if top:
        foot, starts = top[: max(3, len(top) // 4)], []
        for want in (0.0, 2.1, -2.1, 1.0, -1.0):
            out = Vector((math.sin(want), -math.cos(want), 0))
            p, n = max(foot, key=lambda q: q[1].dot(out))
            up = Vector((0, 0, 1)) - n * n.z
            if up.length > 0.1 and all((p - s[0][0]).length > 0.6 for s in starts):
                tag += 1
                starts.append(((p, n), up.normalized(), tag, wide))
        spreads(starts, ("A",), nets["Loose"], tall * 0.34, 12)
    made = []
    for k, (bm, _) in nets.items():
        if not bm.faces:
            print("EMPTY", name, k)
            bm.free()
            continue
        bmesh.ops.triangulate(bm, faces=bm.faces)
        clip(bm, g, habit.get("loose", 0.35) if k == "Loose" else habit.get("crumb", 0.7))
        if not bm.faces:
            print("CLIPPED AWAY", name, k)
        if k == "Reach":  # light runs only where a crack is left
            there = BVHTree.FromBMesh(bm)
            for blow in runs:
                blow[:] = [part for line in blow for part in left(line, there)]
        for f in bm.faces:
            f.material_index = 0
        me = bpy.data.meshes.new(k)
        bm.to_mesh(me)
        me.shade_smooth()
        o = bpy.data.objects.new(f"Vein{name}_{k}", me)
        bpy.context.scene.collection.objects.link(o)
        made.append(o)
    return made


def islands(bm) -> list:
    todo, found = set(bm.verts), []
    while todo:
        part, edge = set(), [todo.pop()]
        while edge:
            v = edge.pop()
            part.add(v)
            for w in (e.other_vert(v) for e in v.link_edges):
                if w in todo:
                    todo.discard(w)
                    edge.append(w)
        found.append(part)
    return found


def slim(o) -> None:
    """Light is a small coal deep in the foot: a tall sheet of it would stand there bare once the first piece is gone."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    parts = islands(bm)
    tall = [p for p in parts if max(v.co.z for v in p) - min(v.co.z for v in p) > 2.5]
    if tall and len(tall) < len(parts):
        bmesh.ops.delete(bm, geom=[v for p in tall for v in p], context="VERTS")
        bm.to_mesh(o.data)
        print("SLIM", o.name, len(o.data.polygons))
    bm.free()


def riders(stone, first, above: float) -> None:
    """Stones that lie on top of the first piece go down with it, or they would hang in the air."""
    both = []
    for keep in (True, False):
        bm = bmesh.new()
        bm.from_mesh(stone.data)
        welded = bmesh.new()
        welded.from_mesh(stone.data)
        bmesh.ops.remove_doubles(welded, verts=welded.verts, dist=1e-4)
        top = {tuple(round(c, 3) for c in v.co) for p in islands(welded) if min(v.co.z for v in p) > above for v in p}
        welded.free()
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if (tuple(round(c, 3) for c in v.co) in top) == keep], context="VERTS")
        me = stone.data.copy()
        bm.to_mesh(me)
        bm.free()
        both.append(me)
    stone.data = both[0]
    print("RIDERS", stone.name, len(both[1].polygons))
    if both[1].polygons:
        o = bpy.data.objects.new("rider", both[1])
        bpy.context.scene.collection.objects.link(o)
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        first.select_set(True)
        bpy.context.view_layer.objects.active = first
        bpy.ops.object.join()


def card(out: Path) -> None:
    """A small plate that carries the shared picture into Studio; the installer copies its surface onto every crack."""
    forge.reset()
    me = bpy.data.meshes.new("VeinCrack")
    me.from_pydata([(-1, 0, 0), (1, 0, 0), (1, 0, 2), (-1, 0, 2)], [], [(0, 1, 2, 3)])
    for loop, uv in zip(me.uv_layers.new(name="UV").data, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop.uv = uv
    o = bpy.data.objects.new("VeinCrack", me)
    bpy.context.scene.collection.objects.link(o)
    forge.export([o], out)
    (out / "VeinCrack.sizes.json").write_text(json.dumps({"VeinCrack": {"triangles": 2, "size": [2, 0, 2], "middle": [0, 0, 1]}}))


def dull(path: Path, keep: float) -> None:
    """In a dark cave polished metal mirrors the dark and turns into a blob. A dull metal keeps this share of its shine and gets its own pale grey back instead."""
    from PIL import Image

    files = [path.with_name(f"{path.name}_{c}.png") for c in ("Metalness", "Color", "Roughness")]
    metal, color, rough = (np.asarray(Image.open(f).convert(m), float) for f, m in zip(files, ("L", "RGB", "L")))
    share = metal / 255
    lift = 1 + 0.1 * np.clip(share / 0.55, 0, 1)
    Image.fromarray((metal * keep).astype("uint8")).save(files[0])
    Image.fromarray(np.clip(color * lift[..., None], 0, 255).astype("uint8")).save(files[1])
    Image.fromarray(np.clip(rough + 25 * np.clip(share / 0.55, 0, 1), 0, 255).astype("uint8")).save(files[2])


def main() -> None:
    source, out, asked = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    card(out)
    for name in HABIT if asked == "all" else asked.split(","):
        forge.reset()
        baked = f"Vein{name}B" if name in SECOND else f"Vein{name}"
        bpy.ops.import_scene.fbx(filepath=str(source / f"{baked}.fbx"))
        objects = []
        for o in [o for o in bpy.context.selected_objects if o.type == "MESH"]:
            o.data.transform(o.matrix_world)
            o.matrix_world = Matrix.Identity(4)
            piece = o.name.split(".")[0].partition("_")[2]
            if piece == "Crack":
                bpy.data.objects.remove(o)
                continue
            o.name = f"Vein{name}" + (f"_{piece}" if piece else "")
            objects.append(o)
            if piece == "Glow":
                slim(o)
        objects.sort(key=lambda o: o.name)
        if "riders" in HABIT[name]:
            riders(objects[0], next(o for o in objects if o.name.endswith("_A")), HABIT[name]["riders"])
        runs = []
        objects += draw(objects, name, runs)
        path = forge.export(objects, out)
        path.replace(out / f"Vein{name}.fbx") if path.name != f"Vein{name}.fbx" else None
        for channel in ("Color", "Normal", "Roughness", "Metalness", "Emissive"):
            picture = source / f"{baked}_{channel}.png"
            if picture.exists():
                shutil.copy(picture, out / f"Vein{name}_{channel}.png")
        if "dull" in HABIT[name]:
            dull(out / f"Vein{name}", HABIT[name]["dull"])
        sizes = {}
        for o in objects:
            c = [v.co for v in o.data.vertices]
            lo, hi = (Vector(f(p[i] for p in c) for i in range(3)) for f in (min, max))
            sizes[o.name] = {"triangles": forge.triangles([o]), "size": [round(q, 4) for q in hi - lo], "middle": [round(q, 4) for q in (hi + lo) / 2]}
        half, middle = Vector(sizes[f"Vein{name}"]["size"]) / 2, Vector(sizes[f"Vein{name}"]["middle"])
        thin = lambda line: [line[round(i * (len(line) - 1) / 8)] for i in range(9)] if len(line) > 9 else line
        share = lambda p: [round(1000 * (p[i] - middle[i]) / half[i]) for i in range(3)]
        (out / f"Vein{name}.runs.json").write_text(json.dumps({name: [[[share(p) for p in thin(line)] for line in blow] for blow in runs if blow]}))
        (out / f"Vein{name}.sizes.json").write_text(json.dumps(sizes, indent=1))
        print("CRACKS", name, {k.partition("_")[2]: v["triangles"] for k, v in sizes.items()}, flush=True)


if __name__ == "__main__":
    main()
