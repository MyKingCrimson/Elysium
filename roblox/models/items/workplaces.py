"""Mining and smithing places: ore veins, mine gear, smithy stations and the loot bag.

Purpose: replaces the plain blocks that CraftWorld and LootService build. In studs, standing on z = 0, front = -Y.
A vein is one rock (VeinRockA or B) plus one growth made for that rock (OreMetalA ...): both keep the rock's origin,
so 17 ores share ten meshes. Metal, gem and glass growths are pale and coloured by the ore; coal keeps its own black.
Dependencies: sculpt.py, forge.py, weapon_kit.py. Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import math
from functools import partial

import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

import forge
import sculpt as S
import weapon_kit as K

WORKSHOP = S
S.HEAL = True

STONE, STONE_LIGHT, STONE_WARM = "PaleRock#B8B2AA~s0.6~h1.6", "PaleRock#D2CBC0~s0.6~h1.6", "PaleRock#BCA892~s0.6~h1.6"
MORTAR, SOOT = "PaleRock#6E655C~s0.6", "PaleRock#4A423C~s0.6"
BRICKS = ("PaleRock#B48E74~h1.4", "PaleRock#9C7862~h1.4", "PaleRock#C4A086~h1.4")
OAK, OAK_DARK, OAK_PALE = "Timber#DDBE9A~s0.7", "Timber#C4A484~s0.7", "Timber#FFE0B8~s0.7"
OAK_UP, OAK_DARK_UP = OAK + "~g", OAK_DARK + "~g"  # grain runs up a post
IRON, IRON_DARK = K.IRON, "Steel#6E6B68~r1.1~h0.3"
NATIVE = "Metal#FFFFFF~r1.75~w0.9~h0.9"
CRYSTAL = "Gem#FFFFFF~s0.4~h0~a0.6"


# --------------------------------------------------------------------------
# Building blocks
# --------------------------------------------------------------------------
def box(family: str, fine: str, at, half, rot=(0, 0, 0), weight: float = 1.0) -> list:
    """A block with softened edges."""
    x, y, z = half
    return [forge.place(o, at=at, rot=rot) for o in S.bar("Block", family, [(-x, 0, 0), (x, 0, 0)], [(z, y)] * 2, side=(0, 0, 1), square=14, fine_family=fine, weight=weight)]


def fine_box(family: str, at, half, rot=(0, 0, 0)):
    lo, hi = box(family, family, at, half, rot)
    S.bpy.data.objects.remove(lo)
    return hi


def pole(family: str, a, b, radius: float, fine: str | None = None, segs: int = 8) -> list:
    return S.bar("Pole", family, [a, b], [(radius, radius)] * 2, segs=segs, side=(1, 0, 0) if abs(b[0] - a[0]) < abs(b[1] - a[1]) + abs(b[2] - a[2]) else (0, 1, 0), fine_family=fine or family)


def hull(points) -> bmesh.types.BMesh:
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    done = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=list({v for v in done["geom_interior"] + done["geom_unused"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:  # inside out bakes black
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def boulder(family: str, at, half, seed: int, count: int = 26, turn: float = 0.0, lean: float = 0.0, grain: float = 0.05, soft: float = 0.05, cuts: int = 9) -> list:
    """Broken stone with flat fracture faces; the fine one has worn edges and a grain."""
    rng = np.random.default_rng(seed)
    p = rng.normal(size=(count, 3))
    p /= np.linalg.norm(p, axis=1)[:, None]
    p = np.sign(p) * np.abs(p) ** 0.72 * np.array(half)  # squarer than an egg
    move = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(lean, 4, "X")
    bm = hull([move @ Vector(q) for q in p])
    lo = S._tag(forge._object("Stone", bm.copy(), family), "lo")
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=soft, segments=2, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > soft * 3], cuts=cuts, use_grid_fill=True)
    bm.normal_update()
    for v, n in [(v, v.normal.copy()) for v in bm.verts]:
        v.co += n * (grain * 0.6 * noise.noise(v.co * 2.1) + grain * 0.35 * noise.noise(v.co * 6.3) - grain * 0.5 * max(0.0, 0.12 - abs(noise.noise(v.co * 1.1 + Vector((seed, 0, 0))))) * 6)
    core = hull([move @ (Vector(q) * 0.96) for q in p])  # catches the bake rays where a clamped bevel leaves a hole
    return [lo, S._tag(forge._object("StoneHi", bm, family), "hi"), S._tag(forge._object("Core", core, family), "hi")]


def masonry(at, half, course: float = 0.62, seed: int = 1, tones=BRICKS, taper: float = 1.0, length: float = 1.25) -> list:
    """A block of laid stone: the light one is a plain (tapered) box, the fine one shows every stone and its joint."""
    x, y, z = half
    cx, cy, cz = at
    rng = np.random.default_rng(seed)

    def shape(obj, bottom_z):  # narrows towards the top
        for v in obj.data.vertices:
            k = 1 + (taper - 1) * min(1, max(0, (v.co.z - bottom_z) / (2 * z)))
            v.co.x, v.co.y = v.co.x * k, v.co.y * k
        return obj
    parts = [S.bar("Wall", tones[0], [(0, 0, -z), (0, 0, z)], [(x, y)] * 2, side=(1, 0, 0), square=30, fine_family=MORTAR)]
    lo, hi = parts[0]
    for v in hi.data.vertices:
        v.co.x -= math.copysign(0.05, v.co.x)
        v.co.y -= math.copysign(0.05, v.co.y)
    rows = max(1, round(2 * z / course))
    stones = []
    for r in range(rows):
        h = z / rows
        level = -z + (2 * r + 1) * h
        for axis in (0, 1):
            for side in (-1, 1):
                run, deep = (x, y) if axis == 0 else (y, x)
                n = max(1, round(2 * run / length))
                marks = np.linspace(-run, run, n + 1)
                if r % 2 and n > 1:
                    marks = np.concatenate([[-run], (marks[:-1] + marks[1:]) / 2, [run]])
                for a, b in zip(marks, marks[1:]):
                    out = deep - 0.12 + rng.uniform(-0.012, 0.02)
                    along, across = (a + b) / 2, side * out
                    centre = (along, across, level) if axis == 0 else (across, along, level)
                    size = ((b - a) / 2 - 0.025, 0.12, h - 0.025)
                    stones.append(fine_box(tones[rng.integers(len(tones))], centre, size if axis == 0 else (size[1], size[0], size[2])))
    out = []
    for obj in [lo, hi] + stones:
        S._select([obj])
        S.bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        out.append(forge.place(shape(obj, -z), at=(cx, cy, cz)))
    return out


def planks(at, half, count: int, along: str = "x", tones=(OAK, OAK_DARK, OAK_PALE), seed: int = 1, rot=(0, 0, 0)) -> list:
    """Boards side by side: one light block, single boards with gaps in the maps. along = the way the boards run."""
    rng = np.random.default_rng(seed)
    x, y, z = half
    lo, hi = box(tones[0], "Timber#3A2C20", (0, 0, 0), half)
    S.bpy.data.objects.remove(hi)
    parts, spin = [lo], Matrix.Translation(at) @ _turn(rot)
    span = (y if along == "x" else x)
    parts.append(fine_box("Timber#3A2C20", (0, 0, 0), (x - 0.02, y - 0.02, z - 0.02)))
    for i in range(count):
        c = -span + (2 * i + 1) * span / count
        w = span / count - 0.014
        lift = rng.uniform(-0.008, 0.008)
        parts.append(fine_box(tones[rng.integers(len(tones))], (0, c, lift) if along == "x" else (c, 0, lift), (x, w, z) if along == "x" else (w, y, z)))
    for obj in parts:
        obj.matrix_world = spin @ obj.matrix_basis
    return parts


def _turn(rot) -> Matrix:
    from mathutils import Euler
    return Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()


def moved(parts: list, at=(0, 0, 0), rot=(0, 0, 0), scale: float = 1.0) -> list:
    move = Matrix.Translation(at) @ _turn(rot) @ Matrix.Scale(scale, 4)
    flat = S._flat(parts)
    for obj in flat:
        obj.matrix_world = move @ obj.matrix_basis
    return flat


# --------------------------------------------------------------------------
# Ore veins: about 4.4 wide, 4.2 deep, 3.2 tall, the lowest half stud goes into the ground
# --------------------------------------------------------------------------
ROCKS = {
    "A": [((0, 0.1, 1.0), (1.75, 1.6, 1.55), 11, 0.3, 0.12), ((-1.35, -0.45, 0.35), (1.0, 1.1, 0.95), 5, 1.1, -0.2), ((1.35, 0.55, 0.2), (0.95, 1.2, 0.85), 8, 2.0, 0.25), ((0.55, -1.35, 0.05), (1.0, 0.75, 0.6), 21, 0.6, 0.1)],
    "B": [((-0.45, 0.2, 1.15), (1.25, 1.45, 1.75), 31, 0.9, -0.16), ((1.05, 0.0, 0.7), (1.2, 1.45, 1.15), 14, 0.2, 0.22), ((-1.45, 0.4, 0.2), (0.85, 1.3, 0.8), 17, 1.6, 0.1), ((-0.35, -1.3, 0.1), (1.35, 0.8, 0.65), 9, 0.1, -0.1)],
}


def vein_rock(kind: str):
    return [boulder(STONE if i % 2 == 0 else STONE_WARM, at, half, seed, turn=turn, lean=lean) for i, (at, half, seed, turn, lean) in enumerate(ROCKS[kind])]


def _trees(kind: str) -> list[BVHTree]:
    trees = []
    for at, half, s, turn, lean in ROCKS[kind]:
        made = boulder(STONE, at, half, s, turn=turn, lean=lean, cuts=0)
        me = made[0].data
        trees.append(BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons]))
        for o in made:
            S.bpy.data.objects.remove(o)
    return trees


def _seats(kind: str, count: int, tilt: float, spread: float, seed: int, apart: float) -> list[tuple[Vector, Vector]]:
    """Places (point, outward) on the rock along one slanting seam, on every side, so the ore shows from wherever one stands."""
    trees, rng = _trees(kind), np.random.default_rng(seed)
    found: list = []
    for i in range(4000):
        a = 2 * math.pi * (i * 0.61803 % 1)
        z = 1.35 + tilt * math.cos(a) + rng.uniform(-spread, spread)
        start, aim = Vector((5 * math.cos(a), 5 * math.sin(a), z + 1.4)), Vector((-math.cos(a), -math.sin(a), -0.28)).normalized()
        hits = [h for h in (t.ray_cast(start, aim) for t in trees) if h[0]]
        if not hits:
            continue
        point, normal, _, _ = min(hits, key=lambda h: h[3])
        if point.z < 0.45 or any((point - q).length < apart for q, _ in found):
            continue
        found.append((point, (normal + Vector((0, 0, 0.25))).normalized()))
        if len(found) == count:
            break
    return found


def _aim(outward: Vector) -> Matrix:
    return outward.to_track_quat("Z", "Y").to_matrix().to_4x4()


def ore_metal(kind: str):
    """Native metal: heavy lumps breaking out of a seam, with small ones round them."""
    parts, rng, trees = [], np.random.default_rng(3), _trees(kind)
    for i, (point, out) in enumerate(_seats(kind, 9, 0.55, 0.28, 4, 0.75)):
        size = rng.uniform(0.34, 0.6)
        parts.append(moved(boulder(NATIVE, (0, 0, 0), (size * 1.2, size, size * 0.95), 40 + i, count=16, soft=0.05, grain=0.11, cuts=8), point - out * size * 0.4, [math.degrees(a) for a in _aim(out).to_euler()]))
        side = out.orthogonal().normalized()
        for k in range(2):
            small = size * rng.uniform(0.3, 0.42)
            beside = point + (Matrix.Rotation(k * 2.6 + i, 3, out) @ side) * size * 1.25
            hits = [h for h in (t.ray_cast(beside + out * 0.6, -out, 1.0) for t in trees) if h[0]]
            if not hits:  # over the rock's edge: it would hang in the air
                continue
            spot = min(hits, key=lambda h: h[3])[0] - out * small * 0.3
            parts.append(boulder(NATIVE, spot, (small,) * 3, 80 + 3 * i + k, count=9, soft=0.03, grain=0.05, cuts=5))
        # a vein runs from the lump into the stone, thinner at every step
        heading, here = (Matrix.Rotation(i * 1.9 + 0.8, 3, out) @ side), point
        for k in range(3):
            reach = size * (0.95 if k == 0 else 0.62)
            ahead = here + heading * reach
            hits = [h for h in (t.ray_cast(ahead + out * 0.8, -out, 1.6) for t in trees) if h[0]]
            if not hits:
                break
            spot, normal = min(hits, key=lambda h: h[3])[:2]
            run = (spot - here).normalized()
            across = normal.cross(run).normalized()
            frame = Matrix((run, across, run.cross(across))).transposed().to_euler()
            wide = size * (0.24 - 0.06 * k)
            parts.append(moved(boulder(NATIVE, (0, 0, 0), (reach * 0.72, wide, 0.1), 200 + 3 * i + k, count=8, soft=0.02, grain=0.03, cuts=5), (here + spot) / 2 if k else here + run * size * 0.9, [math.degrees(a) for a in frame]))
            heading = (Matrix.Rotation(0.5 if k % 2 else -0.6, 3, normal) @ run).normalized()
            here = spot
    return parts


def _prism(at: Vector, aim: Matrix, radius: float, tall: float, tip: float, sides: int, flat: float, spin: float, slant: float, family: str = CRYSTAL) -> list:
    """A crystal: sides up to a pointed tip that sits off centre."""
    rings = [(-0.35 * tall, 0.86), (tall * (1 - tip), 1.0)]
    points = [Vector((k * radius * math.cos(a), k * radius * flat * math.sin(a), z + slant * radius * math.cos(a) * (z > 0))) for z, k in rings for a in (2 * math.pi * j / sides + spin for j in range(sides))]
    points.append(Vector((0.2 * radius, 0.1 * radius, tall)))
    move = Matrix.Translation(at) @ aim
    bm = hull([move @ p for p in points])
    lo = S._tag(forge._object("Crystal", bm.copy(), family), "lo")
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.018, segments=2, affect="EDGES", clamp_overlap=True)
    return [lo, S._tag(forge._object("CrystalHi", bm, family), "hi")]


def _cluster(point: Vector, out: Vector, rng, count: int, size: float, sides: int, flat: float, tip: float, splay: float) -> list:
    parts = []
    side = out.orthogonal().normalized()
    for k in range(count):
        ring = 0 if k == 0 else 1
        around = Matrix.Rotation(2 * math.pi * k / max(1, count - 1) + rng.uniform(-0.3, 0.3), 3, out) @ side
        lean = (out + around * ring * splay * rng.uniform(0.7, 1.2)).normalized()
        tall = size * (1.0 if k == 0 else rng.uniform(0.45, 0.78))
        parts.append(_prism(point + around * ring * size * 0.24, _aim(lean), size * (0.23 if k == 0 else rng.uniform(0.13, 0.19)), tall, tip, sides, flat, rng.uniform(0, 1), rng.uniform(-0.2, 0.2)))
    return parts


def ore_gem(kind: str):
    """Three-cornered groups of six-sided crystals."""
    rng = np.random.default_rng(7)
    return [_cluster(p, n, rng, 5 if i < 3 else 3, 1.25 if i < 3 else 0.8, 6, 1.0, 0.3, 0.75) for i, (p, n) in enumerate(_seats(kind, 6, 0.5, 0.25, 9, 1.35))]


def ore_glass(kind: str):
    """Volcanic glass: flat blades with long sharp tips."""
    rng = np.random.default_rng(12)
    return [_cluster(p, n, rng, 4 if i < 3 else 2, 1.3 if i < 3 else 0.85, 5, 0.55, 0.6, 0.5) for i, (p, n) in enumerate(_seats(kind, 7, 0.45, 0.3, 15, 1.15))]


def ore_coal(kind: str):
    """One slanting seam of coal round the rock, brittle slabs in layers. (Loose pairs of slabs looked like eyes.)"""
    parts, rng, trees = [], np.random.default_rng(5), _trees(kind)
    steps = 13
    for j in range(steps):
        around = 2 * math.pi * j / steps
        way = Vector((math.cos(around), math.sin(around), 0))
        level = 1.35 + 0.55 * math.sin(around + 0.7)
        for layer in range(1 + (j % 3 == 0)):
            start = way * 7 + Vector((0, 0, level - 0.34 * layer))
            hits = [h for h in (t.ray_cast(start, -way, 7) for t in trees) if h[0]]
            if not hits:
                continue
            point = min(hits, key=lambda h: h[3])[0]
            half = (rng.uniform(0.62, 0.95), rng.uniform(0.36, 0.5), rng.uniform(0.22, 0.36))
            parts.append(boulder("Coal#8C8C92~s1.2~r0.42", point - way * 0.12, half, 60 + 2 * j + layer, count=12, turn=around + math.pi / 2 + rng.uniform(-0.2, 0.2), lean=rng.uniform(-0.15, 0.15), soft=0.02, grain=0.02, cuts=4))
    return parts


# --------------------------------------------------------------------------
# Mine gear
# --------------------------------------------------------------------------
def _hoop(radius: float, z: float, tall: float = 0.08, thick: float = 0.03, family: str = IRON, segs: int = 12) -> list:
    profile = [(radius - 0.05, z - tall), (radius + thick, z - tall), (radius + thick, z + tall), (radius - 0.05, z + tall)]
    return S.turned("Hoop", family, profile, segs)


def _wheel(at, radius: float = 0.55) -> list:
    """A cast mine wheel: flange, tread, hub and six spokes; the axle runs along X."""
    side = 1 if at[0] > 0 else -1
    rim = S.turned("Rim", IRON_DARK, [(radius - 0.12, -0.1), (radius, -0.1), (radius, 0.06), (radius + 0.09, 0.07), (radius + 0.09, 0.12), (radius - 0.12, 0.12), (radius - 0.12, -0.1)], 14)
    hub = S.turned("Hub", IRON, [(0, -0.2), (0.12, -0.2), (0.15, -0.1), (0.15, 0.12), (0, 0.12)], 8)
    spokes = [S.bar("Spoke", IRON_DARK, [(0.1 * math.cos(a), 0.1 * math.sin(a), 0), ((radius - 0.06) * math.cos(a), (radius - 0.06) * math.sin(a), 0)], [(0.05, 0.045)] * 2, side=(0, 0, 1)) for a in np.arange(6) * math.pi / 3]
    return moved([rim, hub, spokes], at, (0, -90 * side, 0))


def mine_cart():
    """Iron-bound oak tub on a sledge frame, four flanged wheels, heaped with broken rock. Rails 3 studs apart."""
    parts = [planks((side * 1.5, 0, 1.75), (0.72, 2.1, 0.09), 4, "y", seed=3 + side, rot=(0, 90 + side * 8, 0)) for side in (-1, 1)]
    parts += [planks((0, side * 2.02, 1.75), (1.5, 0.72, 0.09), 4, "x", seed=8 + side, rot=(90 - side * 7, 0, 0)) for side in (-1, 1)]
    parts += [box(OAK_DARK, OAK_DARK, (0, 0, 1.02), (1.4, 1.95, 0.08)), [box(OAK_DARK, OAK_DARK, (x, 0, 0.84), (0.14, 2.4, 0.14)) for x in (-0.95, 0.95)]]
    for z, x, y in ((1.2, 1.52, 2.06), (2.42, 1.7, 2.22)):  # two iron straps right round the tub
        parts += [[box(IRON, IRON, (s * x, 0, z), (0.05, y + 0.05, 0.1)) for s in (-1, 1)], [box(IRON, IRON, (0, s * y, z), (x + 0.05, 0.05, 0.1)) for s in (-1, 1)]]
        parts += [S.stud((q, s * (y + 0.05), z), 0.06, IRON, 0 if s < 0 else 180) for q in (-1.2, -0.4, 0.4, 1.2) for s in (-1, 1)]
        parts += [S.stud((s * (x + 0.05), q, z), 0.06, IRON, 90 * s) for q in (-1.7, -0.6, 0.6, 1.7) for s in (-1, 1)]
    parts += [_wheel((x, y, 0.55)) for x in (-1.5, 1.5) for y in (-1.15, 1.15)]
    parts += [pole(IRON_DARK, (-1.5, y, 0.55), (1.5, y, 0.55), 0.09, segs=6) for y in (-1.15, 1.15)]
    parts.append(S.bar("Hitch", IRON, [(-0.16, -2.35, 0.84), (-0.16, -2.75, 0.84), (0.16, -2.75, 0.84), (0.16, -2.35, 0.84)], [(0.05, 0.05)] * 4, side=(0, 0, 1)))
    rng = np.random.default_rng(4)
    for i, (x, y) in enumerate([(-0.8, -1.2), (0.7, -1.3), (0, -0.45), (-0.95, 0.35), (0.9, 0.4), (0.1, 0.95), (-0.6, 1.5), (0.75, 1.55)]):
        s = rng.uniform(0.6, 0.78)
        parts.append(boulder(STONE_WARM if i % 3 else STONE_LIGHT, (x, y, 2.3 + (0.2 if abs(x) < 0.3 else 0)), (s * 1.1, s, s * 0.6), 90 + i, count=13, turn=i, cuts=4, soft=0.04))
    return parts


def mine_frame():
    """A set of pit props: two leaning posts notched under a cap beam, iron straps and wedges. Opening 8 wide, 9.6 tall."""
    parts = []
    for s in (-1, 1):
        parts.append(S.bar("Post", OAK_DARK_UP, [(s * 4.95, 0, -0.6), (s * 4.75, 0.03, 4.5), (s * 4.5, 0, 9.9)], [(0.58, 0.58), (0.53, 0.55), (0.5, 0.52)], side=(1, 0, 0), square=7))
        parts.append(S.bar("Brace", OAK_UP, [(s * 4.55, 0, 7.6), (s * 2.9, 0, 9.85)], [(0.26, 0.3)] * 2, side=(1, 0, 0), square=9))
        for z in (1.0, 9.0):
            x = s * (4.93 - (z - 1) * 0.043)
            parts.append(box(IRON, IRON, (x, 0, z), (0.6, 0.61, 0.13)))
            parts += [S.stud((x + q, -0.61, z), 0.09, IRON) for q in (-0.35, 0.35)]
        parts.append(box(OAK_PALE, OAK_PALE, (s * 4.5, -0.1, 11.12), (0.4, 0.3, 0.1), (0, s * 6, 0)))
    parts.append(S.bar("Cap", OAK_DARK, [(-5.7, 0, 10.42), (0, 0.04, 10.5), (5.7, 0, 10.4)], [(0.55, 0.62), (0.6, 0.66), (0.54, 0.6)], side=(0, 0, 1), square=7))
    return parts


def crate():
    """A pine box: corner posts, boards and a rope handle. 2.4 a side."""
    parts = [planks((0, 0, 0.12), (1.12, 1.12, 0.06), 4, seed=1), planks((0, 0, 2.3), (1.2, 1.2, 0.08), 4, seed=2)]
    parts += [planks((0, s * 1.1, 1.2), (1.08, 1.05, 0.07), 4, seed=5 + s, rot=(90, 0, 0)) for s in (-1, 1)]
    parts += [planks((s * 1.1, 0, 1.2), (1.05, 1.08, 0.07), 4, "y", seed=9 + s, rot=(0, 90, 0)) for s in (-1, 1)]
    parts += [box(OAK_DARK, OAK_DARK_UP, (x, y, 1.12), (0.14, 0.14, 1.12)) for x in (-1.08, 1.08) for y in (-1.08, 1.08)]
    parts += [box(OAK_DARK, OAK_DARK, (0, s * 1.2, 1.2), (1.28, 0.05, 0.13), (0, 42 * s, 0)) for s in (-1, 1)]
    parts += [S.stud((x, s * 1.27, z), 0.05, IRON_DARK, 0 if s < 0 else 180) for x in (-1.08, 1.08) for z in (0.35, 0.9, 1.5, 2.05) for s in (-1, 1)]
    return parts


def mine_lantern():
    """Iron cage lantern on a hook. The glass is a glowing part of the game, 0.36 wide and 0.62 tall round (0, 0, 0)."""
    parts = [S.turned("Foot", IRON_DARK, [(0, -0.5), (0.34, -0.5), (0.37, -0.42), (0.28, -0.33), (0, -0.33)], 8),
             S.turned("Hat", IRON_DARK, [(0, 0.78), (0.09, 0.74), (0.1, 0.62), (0.2, 0.5), (0.4, 0.36), (0.4, 0.31), (0, 0.33)], 8)]
    parts += [S.bar("Cage", IRON, [(0.29 * c, 0.29 * s, -0.36), (0.32 * c, 0.32 * s, 0), (0.29 * c, 0.29 * s, 0.36)], [(0.025, 0.025)] * 3, side=(-s, c, 0)) for c, s in ((0.7071, 0.7071), (-0.7071, 0.7071), (-0.7071, -0.7071), (0.7071, -0.7071))]
    parts.append(S.bar("Ring", IRON, [(0.12 * math.cos(a), 0, 0.88 + 0.13 * math.sin(a)) for a in np.linspace(-math.pi / 2, 1.5 * math.pi, 9)], [(0.022, 0.022)] * 9, side=(0, 1, 0)))
    parts.append(S.bar("Hook", IRON, [(0, 0, 0.98), (0, 0, 1.55)], [(0.03, 0.03)] * 2, side=(1, 0, 0), segs=5))
    return parts


def mine_torch():
    """A wall torch: pitch-soaked wrapping on an ash shaft, held in an iron collar. The flame sits at z = 1."""
    parts = [S.turned("Shaft", OAK_UP, [(0, -0.85), (0.09, -0.85), (0.12, 0.3), (0, 0.3)], 7),
             S.turned("Head", "Cloth#5C4632~s2", [(0, 0.22), (0.15, 0.22), (0.23, 0.42), (0.25, 0.7), (0.18, 0.86), (0, 0.88)], 9),
             S.turned("Collar", IRON, [(0.08, -0.12), (0.18, -0.12), (0.18, 0.06), (0.08, 0.06)], 8),
             S.turned("Cup", IRON_DARK, [(0.1, 0.16), (0.21, 0.28), (0.25, 0.36), (0.21, 0.36), (0.1, 0.2)], 9)]
    parts += [S.detail(o) for o in [forge.sweep("Wrap", "Cloth#7A5F44~s2", [(-0.02, -0.02), (0.02, -0.02), (0.02, 0.02), (-0.02, 0.02)], [((0.2 + 0.055 * math.sin((z - 0.3) * 6)) * math.cos(a), (0.2 + 0.055 * math.sin((z - 0.3) * 6)) * math.sin(a), z) for a, z in zip(np.linspace(0, 8 * math.pi, 80), np.linspace(0.4, 0.8, 80))], [(1, 1)] * 80, (0, 0, 1))]]
    return parts


# --------------------------------------------------------------------------
# Smithy
# --------------------------------------------------------------------------
def furnace():
    """A bloomery of laid stone with an arched mouth, an iron hood and a tapering stack. 6 x 6 x 7, stack to 13."""
    parts = [masonry((0, 0, 0.3), (3.15, 3.15, 0.3), 0.6, 1, (STONE, STONE_WARM), length=1.6)]
    parts += [masonry((s * 2.25, 0, 2.3), (0.75, 2.95, 1.7), 0.68, 3 + s) for s in (-1, 1)]
    parts.append(masonry((0, 1.0, 2.3), (1.55, 1.9, 1.7), 0.68, 7, (SOOT, "PaleRock#5C4C42~s0.6")))
    parts.append(masonry((0, 0, 5.4), (2.97, 2.92, 1.5), 0.75, 9, taper=0.72))
    parts.append(masonry((0, 0.35, 9.6), (1.3, 1.3, 2.9), 0.7, 12, taper=0.86, length=1.0))
    parts.append(masonry((0, 0.35, 12.65), (1.42, 1.42, 0.2), 0.4, 13, (STONE,), length=1.4))
    for i, a in enumerate(np.linspace(0, math.pi, 9)):  # the arch: nine wedges, the keystone standing out
        r, key = 1.62, i == 4
        parts.append(box(STONE_LIGHT if key else STONE, STONE_LIGHT if key else STONE, (r * math.cos(a), -2.85, 2.35 + r * math.sin(a)), (0.36 + 0.08 * key, 0.32 + 0.07 * key, 0.27), (0, -math.degrees(a), 0)))
    parts.append(box(STONE, STONE, (0, -2.75, 0.75), (1.75, 0.65, 0.18)))  # the hearth stone
    for z, x, y in ((6.15, 2.62, 2.58),):
        parts += [[box(IRON_DARK, IRON_DARK, (0, s * y, z), (x + 0.06, 0.06, 0.16)) for s in (-1, 1)], [box(IRON_DARK, IRON_DARK, (s * x, 0, z), (0.06, y + 0.06, 0.16)) for s in (-1, 1)]]
        parts += [S.stud((q, -y - 0.06, z), 0.1, IRON) for q in (-2.1, -0.7, 0.7, 2.1)]
    rng = np.random.default_rng(2)
    for i in range(9):  # the bed of coals
        parts.append(boulder("Coal#FFFFFF", (rng.uniform(-1.1, 1.1), rng.uniform(-2.3, -1.2), 0.95), (0.36, 0.32, 0.24), 120 + i, count=10, cuts=2, soft=0.03))
    parts += [S.bar("Rail", IRON, [(1.75, -3.16, 4.55), (2.75, -3.16, 4.55)], [(0.04, 0.04)] * 2, side=(0, 0, 1)),
              S.bar("Poker", IRON_DARK, [(2.05, -3.2, 4.6), (2.05, -3.2, 1.6), (2.25, -3.2, 1.35)], [(0.05, 0.05)] * 3, side=(1, 0, 0)),
              S.bar("TongA", IRON, [(2.42, -3.2, 4.6), (2.38, -3.2, 2.5), (2.62, -3.2, 2.1), (2.5, -3.2, 1.6)], [(0.05, 0.05)] * 4, side=(1, 0, 0)),
              S.bar("TongB", IRON, [(2.6, -3.2, 4.6), (2.62, -3.2, 2.5), (2.38, -3.2, 2.1), (2.48, -3.2, 1.6)], [(0.05, 0.05)] * 4, side=(1, 0, 0))]
    return parts


def anvil():
    """A London-pattern anvil spiked to an iron-hooped elm butt. Face at 3.8, horn towards -Y."""
    parts = [S.turned("Butt", OAK_DARK_UP, [(0, 0), (1.5, 0), (1.38, 0.5), (1.3, 1.4), (1.34, 2.5), (1.26, 2.6), (0, 2.6)], 12), _hoop(1.34, 0.75), _hoop(1.31, 2.15)]
    parts += [S.detail(forge.place(S.lathe("Growth", OAK_DARK, [(r, 0), (r + 0.02, 0.012), (r + 0.04, 0)], 40), at=(0, 0, 2.6))) for r in (0.3, 0.55, 0.8, 1.02, 1.18)]

    def body(name, stations, square):  # (z, half x, half y)
        return S.bar(name, IRON_DARK, [(0, 0.12, z) for z, _, _ in stations], [(x, y) for _, x, y in stations], side=(1, 0, 0), square=square, fine_family="Steel#8E8A86~r0.95~h0.3")
    parts.append(body("Feet", [(2.55, 0.82, 1.25), (2.72, 0.8, 1.2), (2.86, 0.52, 0.82), (3.05, 0.4, 0.62), (3.22, 0.5, 0.85), (3.36, 0.58, 1.3)], 6))
    parts.append(S.bar("Face", "Steel#B9B5B0~r0.7~h0.2", [(0, -1.15, 3.58), (0, 1.8, 3.58)], [(0.6, 0.24)] * 2, side=(1, 0, 0), square=16))
    parts.append(S.bar("Step", IRON_DARK, [(0, -1.5, 3.5), (0, -1.1, 3.5)], [(0.5, 0.2)] * 2, side=(1, 0, 0), square=12))
    parts.append(S.bar("Horn", "Steel#A8A4A0~r0.75~h0.2", [(0, -1.4, 3.42), (0, -1.9, 3.46), (0, -2.45, 3.55), (0, -2.95, 3.68)], [(0.48, 0.3), (0.38, 0.26), (0.22, 0.17), (0.05, 0.05)], side=(1, 0, 0), segs=8))
    parts.append(fine_box("Steel#2A2724", (0.15, 1.45, 3.815), (0.12, 0.12, 0.02)))
    parts += [S.bar("Spike", IRON, [(s * 0.92, y, 2.5), (s * 0.92, y, 2.78), (s * 0.68, y, 2.84)], [(0.06, 0.06)] * 3, side=(0, 1, 0)) for s in (-1, 1) for y in (-0.7, 0.95)]
    return parts


def quench_trough():
    """A hollowed trough of staves with iron straps; the water is a part of the game at z = 1.2. 2 x 4."""
    parts = [planks((s * 0.92, 0, 0.75), (0.65, 1.95, 0.1), 3, "y", seed=2 + s, rot=(0, 90 + s * 6, 0)) for s in (-1, 1)]
    parts += [planks((0, s * 1.86, 0.75), (0.9, 0.62, 0.1), 3, "x", seed=6 + s, rot=(90, 0, 0)) for s in (-1, 1)]
    parts += [box(OAK_DARK, OAK_DARK, (0, 0, 0.22), (0.86, 1.85, 0.1)), [box(OAK_DARK, OAK_DARK, (0, y, 0.1), (1.12, 0.16, 0.1)) for y in (-1.2, 1.2)]]
    for y in (-1.2, 1.2):
        parts += [box(IRON, IRON, (s * 1.07, y, 0.78), (0.03, 0.09, 0.66), (0, s * 6, 0)) for s in (-1, 1)]
        parts += [S.stud((s * (1.05 + 0.1 * (z - 0.3)), y, z), 0.05, IRON, 90 * s) for s in (-1, 1) for z in (0.35, 0.8, 1.2)]
    return parts


def _table(half, legs: float, top: float, seed: int, shelf: bool) -> list:
    x, y = half
    parts = [planks((0, 0, top - 0.17), (x, y, 0.17), 5, seed=seed)]
    parts += [S.bar("Leg", OAK_DARK_UP, [(sx * (x - legs), sy * (y - legs), top - 0.3), (sx * (x - legs + 0.1), sy * (y - legs + 0.06), 0)], [(0.24, 0.24), (0.2, 0.2)], side=(1, 0, 0), square=9) for sx in (-1, 1) for sy in (-1, 1)]
    parts += [box(OAK_DARK, OAK_DARK, (0, s * (y - legs), top - 0.5), (x - legs, 0.08, 0.18)) for s in (-1, 1)]
    parts += [box(OAK_DARK, OAK_DARK, (s * (x - legs), 0, 0.75), (0.09, y - legs, 0.13)) for s in (-1, 1)]
    if shelf:
        parts.append(planks((0, 0, 0.93), (x - legs + 0.1, y - legs, 0.06), 3, seed=seed + 1))
    return parts


def workbench():
    """The crafter's bench: a bolt of cloth, a coil of strap, shears, a mallet and a leg vice. Top at 3.25."""
    parts = _table((2.7, 1.4), 0.42, 3.25, 21, True)
    cloth = S.turned("Bolt", "Vellum#EFE4CC", [(0, -0.95), (0.36, -0.95), (0.38, 0), (0.36, 0.95), (0, 0.95)], 10)
    parts += [moved([cloth, [S.detail(S.lathe("Roll", "Vellum#B8AA8C", [(r, 0.955), (r + 0.012, 0.965), (r + 0.024, 0.955)], 24)) for r in (0.08, 0.16, 0.24, 0.31)]], (-1.3, 0.5, 3.62), (0, 90, 0)),
              box("Vellum#EFE4CC", "Vellum#EFE4CC", (-1.3, -0.25, 3.27), (0.94, 0.55, 0.025))]
    parts += [S.turned("Coil", "Leather#9A6E48~s2", [(0.12, 3.25), (0.42, 3.25), (0.43, 3.5), (0.38, 3.53), (0.12, 3.5)], 12, at=(0.65, 0.55, 0)),
              [S.detail(forge.place(S.lathe("Wind", "Leather#4E3624", [(r, 0), (r + 0.012, 0.012), (r + 0.024, 0)], 32), at=(0.65, 0.55, 3.52))) for r in (0.17, 0.23, 0.29, 0.35)],
              S.bar("Tail", "Leather#9A6E48~s2", [(1.02, 0.5, 3.3), (1.3, 0.2, 3.28), (1.25, -0.35, 3.28)], [(0.02, 0.09)] * 3, side=(0, 0, 1), smooth=2)]
    for s in (-1, 1):  # shears
        parts.append(moved(S.bar("Shear", "Steel#C2BEB8~r0.7", [(s * 0.13, 0.5, 0), (s * 0.12, 0.1, 0), (-s * 0.04, -0.15, 0), (-s * 0.02, -0.72, 0)], [(0.045, 0.03), (0.04, 0.03), (0.06, 0.025), (0.015, 0.02)], side=(1, 0, 0)), (1.95, -0.45, 3.29), (0, 0, 28)))
    parts += [moved([S.turned("MalletHead", OAK_PALE, [(0, -0.32), (0.2, -0.32), (0.22, 0), (0.2, 0.32), (0, 0.32)], 9), S.bar("MalletGrip", OAK_UP, [(0, 0, 0), (0.95, 0, 0)], [(0.055, 0.055)] * 2, segs=6, side=(0, 0, 1))], (0.3, -0.65, 3.47), (90, 0, 200))]
    parts += [box(OAK, OAK_UP, (-2.0, -1.56, 1.95), (0.3, 0.13, 1.3)), pole(IRON, (-2.0, -1.95, 2.55), (-2.0, -1.2, 2.55), 0.08, segs=6), pole(OAK_PALE, (-2.35, -1.9, 2.55), (-1.65, -1.9, 2.55), 0.05, segs=6)]
    return parts


def jeweller_bench():
    """The jeweller's bench: hollowed front, drawers, a small stake, scales and a lamp stand (the light is a part of the game at (-1.8, 0.6, 3.95))."""
    parts = _table((2.5, 1.3), 0.38, 3.2, 31, False)
    parts += [box(OAK_DARK, OAK_DARK, (1.35, 0, 2.25), (0.75, 0.95, 0.75)), [box(OAK, OAK, (1.35, -0.98, z), (0.68, 0.05, 0.2)) for z in (1.78, 2.25, 2.72)]]
    parts += [S.turned("Knob", "Brass", [(0, 0), (0.05, 0), (0.05, 0.05), (0.08, 0.09), (0.05, 0.14), (0, 0.15)], 7, at=(1.35, -1.02, z), rot=(90, 0, 0)) for z in (1.78, 2.25, 2.72)]
    parts += [box(OAK_PALE, OAK_PALE, (-0.35, -1.5, 3.1), (0.26, 0.35, 0.06)), box("Leather#7A5438~s2", "Leather#7A5438~s2", (-0.35, -0.35, 3.22), (0.75, 0.6, 0.025))]
    parts += [S.turned("Stake", OAK_DARK_UP, [(0, 3.2), (0.27, 3.2), (0.25, 3.5), (0, 3.5)], 8, at=(0.75, 0.3, 0)), S.bar("StakeHead", "Steel#B9B5B0~r0.7~h0.2", [(0.45, 0.3, 3.62), (0.75, 0.3, 3.6), (1.2, 0.3, 3.66)], [(0.1, 0.1), (0.13, 0.13), (0.03, 0.04)], side=(0, 1, 0), segs=6)]
    parts += [S.turned("LampFoot", "Brass", [(0, 3.2), (0.26, 3.2), (0.24, 3.27), (0.06, 3.32), (0.05, 3.62), (0.2, 3.7), (0.2, 3.74), (0, 3.74)], 9, at=(-1.8, 0.6, 0)),
              S.turned("LampCap", "Brass", [(0, 4.42), (0.05, 4.36), (0.19, 4.2), (0.2, 4.16), (0, 4.18)], 9, at=(-1.8, 0.6, 0))]
    parts += [S.bar("LampBar", "Brass", [(-1.8 + 0.19 * c, 0.6 + 0.19 * s, 3.72), (-1.8 + 0.19 * c, 0.6 + 0.19 * s, 4.18)], [(0.014, 0.014)] * 2, side=(-s, c, 0)) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))]
    beam = [S.turned("ScaleFoot", "Brass", [(0, 3.2), (0.2, 3.2), (0.05, 3.28), (0.03, 4.05), (0, 4.07)], 7, at=(1.75, 0.55, 0)), S.bar("Beam", "Brass", [(1.3, 0.55, 3.98), (1.75, 0.55, 4.02), (2.2, 0.55, 3.98)], [(0.02, 0.025)] * 3, side=(0, 1, 0))]
    parts += beam + [S.turned("Pan", "Brass", [(0, 3.44), (0.13, 3.46), (0.2, 3.53), (0.17, 3.53), (0, 3.48)], 9, at=(x, 0.55, 0)) for x in (1.3, 2.2)]
    parts += [S.bar("Cord", "Brass", [(x + 0.17 * c, 0.55, 3.52), (x, 0.55, 3.98)], [(0.01, 0.01)] * 2, side=(0, 1, 0)) for x in (1.3, 2.2) for c in (-1, 1)]
    return parts


def supply_stall():
    """The supplier's stall: a plank counter with goods and a sagging green awning on four poles. 5.6 x 3.4, 6 tall."""
    parts = [planks((0, -0.75, 1.45), (2.45, 1.4, 0.08), 5, "x", (OAK, OAK_PALE), 41, (90, 0, 0)), planks((0, -0.2, 3.0), (2.7, 0.85, 0.12), 3, seed=43),
             [box(OAK_DARK, OAK_DARK_UP, (x, -0.72, 1.45), (0.13, 0.14, 1.45)) for x in (-2.4, 0, 2.4)], [planks((s * 2.4, -0.2, 1.45), (1.4, 0.55, 0.07), 3, "x", seed=45 + s, rot=(0, 90, 0)) for s in (-1, 1)]]
    parts += [pole(OAK_DARK_UP, (x, y, 0), (x, y, z), 0.13, segs=7) for x in (-2.8, 2.8) for y, z in ((-1.5, 5.45), (1.5, 6.25))]
    parts += [pole(OAK_DARK, (-3.05, y, z), (3.05, y, z), 0.1, segs=6) for y, z in ((-1.5, 5.45), (1.5, 6.25))]

    def awning(u, v):  # u across from the back, v along
        x = -3.1 + 6.2 * v
        fold = 0.05 * np.sin(v * 2 * np.pi * 7)
        y = np.interp(u, [0, 0.82, 0.86, 1], [1.65, -1.62, -1.72, -1.74])
        z = np.interp(u, [0, 0.4, 0.82, 0.86, 1], [6.4, 5.78, 5.6, 5.5, 5.0]) + 0.1 * np.abs(np.sin(v * np.pi * 5)) * (u > 0.93) * -1 + fold * (0.4 + u) - 0.12 * np.sin(np.pi * v) * np.sin(np.pi * np.minimum(u / 0.82, 1))
        return x * np.ones_like(y), y, z
    parts.append(S.skin("Awning", "Cloth#7E9C84~s0.8", awning, [0, 0.4, 0.82, 0.88, 1], np.linspace(0, 1, 15), 0.05))
    parts += [crate_small((-1.75, 0.0, 3.12)), S.turned("Jar", "PaleRock#C08A62~h0.4", [(0, 0), (0.24, 0), (0.34, 0.3), (0.22, 0.62), (0.26, 0.7), (0, 0.7)], 9, at=(-0.6, 0.1, 3.12)),
              S.turned("Bundle", "Timber#CBA67C~g", [(0, -0.75), (0.22, -0.75), (0.24, 0), (0.22, 0.75), (0, 0.75)], 7, at=(0.75, 0.1, 3.36), rot=(0, 90, 0)), [S.turned("Tie", "Leather#7A5438~s2", [(0.2, -0.05), (0.26, -0.05), (0.26, 0.05), (0.2, 0.05)], 7, at=(x, 0.1, 3.36), rot=(0, 90, 0)) for x in (0.35, 1.15)],
              S.turned("Coil", "Leather#9A6E48~s2", [(0.1, 0), (0.34, 0), (0.34, 0.22), (0.1, 0.22)], 10, at=(2.05, 0.0, 3.12))]
    return parts


def crate_small(at) -> list:
    return [box(OAK_PALE, OAK_PALE, (at[0], at[1], at[2] + 0.24), (0.42, 0.34, 0.24)), [fine_box(OAK_DARK, (at[0], at[1], at[2] + z), (0.44, 0.36, 0.04)) for z in (0.08, 0.4)]]


# --------------------------------------------------------------------------
# The loot bag: 1.7 x 1.6, 1.9 tall; pale cloth, coloured by the game (own bag, death bag)
# --------------------------------------------------------------------------
def loot_bag():
    levels = [0, 0.05, 0.16, 0.32, 0.5, 0.64, 0.74, 0.8, 0.88, 1]
    radius = [0.5, 0.74, 0.85, 0.83, 0.66, 0.42, 0.2, 0.19, 0.27, 0.42]

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, levels, radius)
        pinch = np.clip(1 - np.abs(u - 0.77) / 0.3, 0, 1)
        folds = pinch * (0.09 * np.sin(9 * a) + 0.04 * np.sin(17 * a + 1)) * (r + 0.12) + 0.05 * np.sin(3 * a + 0.6) * np.clip(1 - u / 0.6, 0, 1) * np.clip(u / 0.1, 0, 1)
        z = 1.86 * u + 0.07 * np.sin(9 * a + 0.5) * np.clip((u - 0.85) / 0.15, 0, 1)
        return (r + folds) * np.cos(a) * 1.02 + 0.06 * u, (r + folds) * np.sin(a) * 0.95, np.maximum(z, 0)
    parts = [S.skin("Sack", "Vellum#F6F2EA~s1.6", surf, levels, np.linspace(0, 1, 17), 0.0)]
    parts.append(S.turned("Base", "Vellum#F6F2EA", [(0, 0.0), (0.5, 0.0), (0.5, 0.03), (0, 0.03)], 12))
    cord = "Leather#8A2E24~s3@Cord"
    ring = [(0.05 + 0.245 * math.cos(a), 0.235 * math.sin(a), 1.44 + 0.02 * math.sin(3 * a)) for a in np.linspace(0, 2 * math.pi, 11)]
    parts += [S.bar("Cord", cord, ring, [(0.045, 0.045)] * 11, side=(0, 0, 1), segs=5, fine_family=cord),
              S.bar("EndA", cord, [(0.0, -0.24, 1.44), (-0.12, -0.42, 1.38), (-0.2, -0.62, 1.12), (-0.18, -0.8, 0.86)], [(0.035, 0.035)] * 4, side=(1, 0, 0), segs=5),
              S.bar("EndB", cord, [(0.05, -0.24, 1.44), (0.2, -0.42, 1.4), (0.27, -0.6, 1.18), (0.25, -0.76, 0.98)], [(0.035, 0.035)] * 4, side=(1, 0, 0), segs=5),
              S.turned("KnotA", cord, [(0, -0.07), (0.06, -0.03), (0.06, 0.03), (0, 0.07)], 6, at=(-0.18, -0.81, 0.84)), S.turned("KnotB", cord, [(0, -0.07), (0.06, -0.03), (0.06, 0.03), (0, 0.07)], 6, at=(0.25, -0.77, 0.95))]
    return parts


ITEMS = {f"VeinRock{k}": partial(vein_rock, k) for k in ROCKS}
ITEMS |= {f"Ore{kind}{k}": partial(make, k) for k in ROCKS for kind, make in (("Metal", ore_metal), ("Gem", ore_gem), ("Glass", ore_glass), ("Coal", ore_coal))}
ITEMS |= {"MineCart": mine_cart, "MineFrame": mine_frame, "MineCrate": crate, "MineLantern": mine_lantern, "MineTorch": mine_torch,
          "Furnace": furnace, "SmithAnvil": anvil, "QuenchTrough": quench_trough, "Workbench": workbench, "JewellerBench": jeweller_bench,
          "SupplyStall": supply_stall, "LootBag": loot_bag}
MAP_SIZE = {name: 256 for name in ITEMS if name.startswith("Ore") or name in ("MineLantern", "MineTorch", "LootBag")} | {"Furnace": 1024}
for _name in ITEMS:  # these are ten times the size of a ring: the fine stones stand further out
    S.CAGE_OF[_name] = 0.04 if _name.startswith("Ore") else 0.12
S.CAGE_OF["MineLantern"] = S.CAGE_OF["MineTorch"] = S.CAGE_OF["LootBag"] = 0.05
