"""Paints a finished creature's texture sheets once more: living, wet skin instead of plaster, without touching a mesh.

Purpose: dark purple-grey in folds, creases and joints; something soft that lies under a thin belly; a wet edge on every plate of shell.
Dependencies: numpy, scipy, Pillow, bpy (reads the built <Model>.blend and its *_ColorStudio, *_Roughness, *_Normal pictures).
Usage: python wet_skin.py <model folder> <out folder>   writes <Mesh>_SkinColor.png and <Mesh>_SkinRough.png for every baked mesh; install_creatures.lua hangs them on the filed bodies.
"""
from __future__ import annotations

import math
import re
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "items"))
from game_light import lift  # noqa: E402

CREASE, UNDER, COLD_EDGE = (.255, .235, .285), (.45, .445, .505), (.62, .70, .72)
BRIGHT, ABOVE = .62, .35  # skin lighter than this keeps only that share of what lies above it: sunlit plaster is what it must not be
MOST = .80  # how much of the crease colour the darkest fold takes; all of it would read as a hole
APART = "_Shell", "Feeler",  # meshes that move away from the rest: they cast no shade on it, nor it on them
WINGS = "Half"  # bones of shell that opens over the skin: it casts no shade either, or the skin under it would be black
RAYS, REACH = 48, .045  # for the shade in corners: rays per point, and how far they look, in shares of the creature's size
STALKS, ARMS = "ElderRest_Limbs", "FieldKeeper_Body"  # chains of bones: dark at the foot, or a dark ring at every joint {mesh: how the chains' bones are called}
CHAINS = {STALKS: r"(Feeler\d)[A-J]$", ARMS: r"(Arm(?:Right|Left))\d$"}
REACHES = {STALKS: 2.6, ARMS: .42}  # studs from the middle of a chain to beyond its skin
BARE = "ElderRest_Hill"  # great bare sides without any relief: they get drawn folds
YOUNG = "Larva"  # the thinnest skin of all
WET = {"shell": .36, "edge": .17, "skin": .56, "crease": .38, "belly": .40}


def _step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _meshes(folder: Path) -> dict:
    """{mesh: (points, normals, triangles, their UVs (n, 3, 2), island of each triangle, share of the strongest bone per point, whether it is on shell that opens, {bone: its joint})} of the near ones."""
    import bpy
    bpy.ops.wm.open_mainfile(filepath=str(next(folder.glob("*.blend"))))
    found = {}
    for sheet in folder.glob("*_ColorStudio.png"):  # a mesh with a skeleton of its own is not in the scene
        name = sheet.name.removesuffix("_ColorStudio.png")
        if not any(ob.name.split(".")[0] == name for ob in bpy.data.objects):
            bpy.ops.import_scene.fbx(filepath=str(folder / f"{name}.fbx"))
    for ob in list(bpy.data.objects):
        name = ob.name.split(".")[0]
        if ob.type != "MESH" or name.endswith(("Mid", "Far")) or not (folder / f"{name}_ColorStudio.png").exists():
            continue
        me = ob.data
        me.calc_loop_triangles()
        n = len(me.vertices)
        co, no = np.empty(n * 3, np.float32), np.empty(n * 3, np.float32)
        me.vertices.foreach_get("co", co), me.vertex_normals.foreach_get("vector", no)
        turn = np.array(ob.matrix_world)
        co, no = co.reshape(-1, 3) @ turn[:3, :3].T + turn[:3, 3], no.reshape(-1, 3) @ turn[:3, :3].T
        tri, loops = np.empty(len(me.loop_triangles) * 3, int), np.empty(len(me.loop_triangles) * 3, int)
        me.loop_triangles.foreach_get("vertices", tri), me.loop_triangles.foreach_get("loops", loops)
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers[0].data.foreach_get("uv", uv)
        tri, uv = tri.reshape(-1, 3), uv.reshape(-1, 2)[loops].reshape(-1, 3, 2)
        strongest = np.array([max((g.weight for g in v.groups), default=1) / max(sum(g.weight for g in v.groups), 1e-6) for v in me.vertices])
        wings = {g.index for g in ob.vertex_groups if g.name.startswith(WINGS)}
        opens = np.array([any(g.group in wings and g.weight > .5 for g in v.groups) for v in me.vertices])
        rig = ob.find_armature()
        bones = {b.name: np.array(rig.matrix_world @ b.head_local) for b in rig.data.bones} if rig else {}
        found[name] = co, no, tri, uv, _islands(uv), strongest, opens, bones
    return found


def _islands(uv) -> np.ndarray:
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    key = np.unique(np.round(uv.reshape(-1, 2) * 8192).astype(int), axis=0, return_inverse=True)[1].reshape(-1, 3)
    a, b = np.concatenate([key[:, 0], key[:, 1]]), np.concatenate([key[:, 1], key[:, 2]])
    return connected_components(coo_matrix((np.ones(len(a)), (a, b)), shape=(key.max() + 1,) * 2), directed=False)[1][key[:, 0]]


def _open_air(meshes: dict) -> dict:
    """{mesh: 0 in a tight corner to 1 in the open, per point}."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    points = np.concatenate([m[0] for m in meshes.values()])
    starts = np.cumsum([0] + [len(m[0]) for m in meshes.values()])
    tree = BVHTree.FromPolygons(points.tolist(), [tuple(f + s) for m, s in zip(meshes.values(), starts) for f in m[2] if not m[6][f].any()])
    size = float(np.linalg.norm(points.max(0) - points.min(0)))
    k = np.arange(RAYS)
    z, an = np.sqrt(1 - (k + .5) / RAYS), k * 2.399963
    rays = np.stack([np.sqrt(1 - z * z) * np.cos(an), np.sqrt(1 - z * z) * np.sin(an), z], 1)
    out = {}
    for name, (co, no, *_rest) in meshes.items():
        air = np.empty(len(co))
        for i, (p, n) in enumerate(zip(co, no)):
            a = np.cross(n, (1, 0, 0) if abs(n[0]) < .8 else (0, 1, 0))
            a /= max(np.linalg.norm(a), 1e-9)
            way = rays @ np.stack([a, np.cross(n, a), n])
            start, shut = Vector(p + n * size * .0012), 0.0
            for w in way:
                gap = tree.ray_cast(start, Vector(w), size * REACH)[3]
                shut += 0 if gap is None else 1 - gap / (size * REACH)
            air[i] = 1 - shut / RAYS
        out[name] = air
    return out


def _hollows(meshes: dict) -> dict:
    """{mesh: 0 to 1 where the coarse mesh itself bends inwards: the collars beside a knuckle, the roots of limbs}."""
    out = {}
    for name, (co, no, tri, *_rest) in meshes.items():
        a = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
        a = np.concatenate([a, a[:, ::-1]])
        way = co[a[:, 1]] - co[a[:, 0]]
        rise = (way * no[a[:, 0]]).sum(1) / np.maximum(np.linalg.norm(way, axis=1), 1e-9)
        # points that lie on one another at a seam count as one
        same = np.unique(np.round(co, 4), axis=0, return_inverse=True)[1].ravel()
        most = np.full(same.max() + 1, -1.0)
        np.maximum.at(most, same[a[:, 0]], rise)
        out[name] = _step(.06, .42, most[same])
    return out


def _spread(uv, tri, island, size: int, *fields) -> tuple:
    """Every field on the sheet, linear inside a triangle, and the island of each pixel (-1 = none)."""
    out = [np.zeros((size, size, f.shape[1] if f.ndim > 1 else 1), np.float32) for f in fields]
    which = np.full((size, size), -1)
    px = np.stack([uv[..., 0] * size - .5, (1 - uv[..., 1]) * size - .5], -1)
    for f in range(len(tri)):
        a, b, c = px[f]
        lo, hi = np.maximum(np.floor(px[f].min(0)).astype(int), 0), np.minimum(np.ceil(px[f].max(0)).astype(int) + 1, size)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9 or (hi <= lo).any():
            continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        v = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        inside = (v >= -.02) & (w >= -.02) & (v + w <= 1.02)
        if not inside.any():
            continue
        rows, cols, v, w = y[inside], x[inside], v[inside][:, None], w[inside][:, None]
        for sheet, field in zip(out, fields):
            q = field[tri[f]].reshape(3, -1)
            sheet[rows, cols] = q[0] * (1 - v - w) + q[1] * v + q[2] * w
        which[rows, cols] = island[f]
    return out, which


def _creases(normal, island) -> np.ndarray:
    """0 to 1 where the surface bends inwards, from the normal map, fine and broad together."""
    from scipy.ndimage import gaussian_filter as soft
    x, y = normal[..., 0] * 2 - 1, normal[..., 1] * 2 - 1
    same = np.ones(island.shape, bool)
    for axis in (0, 1):
        for step in (-2, 2):
            same &= np.roll(island, step, axis) == island
    out = 0
    for wide, much in ((1.2, 1.0), (3.5, 2.2), (8, 3.6)):
        share = soft(same.astype(float), wide) + 1e-3
        a, b = (soft(np.where(same, q, 0), wide) / share for q in (x, y))
        bend = np.gradient(a, axis=1) - np.gradient(b, axis=0)  # green points up the sheet
        out = out + np.clip(-bend * much * 5, 0, 1) * same
    return np.clip(out, 0, 1)


def _clouds(p, scale, seed):
    """Smooth noise in the creature's own space, about -1 to 1."""
    rs = np.random.RandomState(seed)
    total = 0
    for octave in range(4):
        way = rs.normal(size=(5, 3))
        way *= scale * 1.9 ** octave / np.linalg.norm(way, axis=1, keepdims=True)
        bent = p + .35 / (scale * 1.9 ** octave) * np.sin(p[..., [1, 2, 0]] * scale * 1.9 ** octave * 1.3 + octave)
        total = total + sum(np.sin(bent @ w + rs.rand() * 6.28) for w in way) / 5 * .6 ** octave
    return total


def _chains(name: str, bones: dict, where) -> tuple:
    """Where every pixel lies along the chain it is on, counted in joints, and how many studs it is from the nearest joint, 1 on the chains to 0 off them."""
    from scipy.spatial import cKDTree
    chains = {}
    for bone in sorted(bones):
        if m := re.match(CHAINS[name], bone):
            chains.setdefault(m[1], []).append(bones[bone])
    line = np.array([(*(a + (b - a) * t), i + t, min(t, 1 - t) * np.linalg.norm(b - a)) for c in chains.values() for i, (a, b) in enumerate(zip(c, c[1:])) for t in np.linspace(0, 1, 24)])
    far, at = cKDTree(line[:, :3]).query(where.reshape(-1, 3))
    reach, shape = REACHES[name], where.shape[:2]
    return line[at, 3].reshape(shape), np.maximum(line[at, 4], far - reach / 2).reshape(shape), _step(reach, .75 * reach, far).reshape(shape)


def paint(folder: Path, name: str, mesh, air, hollow, size_of_all: float, out: Path) -> None:
    from PIL import Image
    from scipy.ndimage import distance_transform_edt, gaussian_filter as soft
    read = lambda kind: np.asarray(Image.open(folder / f"{name}_{kind}.png").convert("L" if kind == "Roughness" else "RGB"), np.float32) / 255  # noqa: E731
    colour, rough, normal = read("ColorStudio"), read("Roughness"), read("Normal")
    co, no, tri, uv, island, strongest, _, bones = mesh
    size = colour.shape[0]
    (air_at, where, facing, one_bone, hollow), which = _spread(uv, tri, island, size, air, co, no, strongest, hollow)
    gone = which < 0
    near = tuple(distance_transform_edt(gone, return_distances=False, return_indices=True))  # the room between the islands goes on like their edges
    air_at, where, facing, one_bone, which = air_at[near][..., 0], where[near], facing[near], one_bone[near][..., 0], which[near]
    hollow = hollow[near][..., 0]
    air_at = soft(air_at, 5)  # a coarse mesh knows its corners only at its points

    light = colour @ np.array((.3, .59, .11), np.float32)
    shell = _step(-.010, .035, soft(colour[..., 2] - colour[..., 0], 1.5)) * (1 - _step(.52, .66, soft(light, 1.5)))  # shell is cold and dark, skin is warm and pale
    skin = 1 - shell
    crease = _creases(normal, which)
    corner = _step(.10, .62, 1 - air_at)
    joint = _step(.18, .46, 1 - one_bone) * _step(.60, .72, rough)  # skin that two bones pull at
    fold = np.clip(.75 * crease + .95 * corner + .55 * joint + .62 * hollow + .55 * _step(.62, .34, light) * skin, 0, 1)
    if (skin[~gone] > .5).any():  # most of the skin stays as pale as it was: only what lies deeper than the rest gets dark
        usual = min(.5, float(np.percentile(fold[~gone & (skin > .5)], 40)))
        fold = np.where(skin > .5, np.clip((fold - usual) / (1 - usual), 0, 1), fold)
    grain = _clouds(where * (60 / size_of_all), 1.0, 7)
    broad = _clouds(where * (16 / size_of_all), 1.0, 3)
    dark = np.clip(soft(fold, .8) + .07 * grain * fold, 0, 1)
    paths = 1.0
    if name == STALKS:  # dark where it leaves the body, paler towards the cap
        along, _, on = _chains(name, bones, where)
        foot = _step(6.5, .6, along + .8 * broad) * on * skin
        dark, paths = np.maximum(dark, .92 * foot), 1 + .5 * on
    if name == ARMS:
        _, off, on = _chains(name, bones, where)
        dark = np.maximum(dark, 1.2 * np.exp(-((off + .03 * broad) / .19) ** 2) * on * skin)
    if name.startswith(BARE):  # sagging folds, each a dark line that fades upwards, never quite level and never all round
        level = where[..., 2] * (36 / size_of_all) + 1.5 * _clouds(where * (11 / size_of_all), 1.0, 5) + .35 * broad
        sag = 1 - level % 1
        sag = np.maximum(sag ** 1.7 * _step(1, .93, sag), 0) * _step(-.75, .25, _clouds(where * (13 / size_of_all), 1.0, 21))
        dark, paths = np.maximum(dark, .95 * sag * skin * (1 - corner)), 1.5

    # skin: the crease colour in the folds; under a belly the shadow of what lies beneath it, blurred, never a line
    down = _step(-.05, .75, -facing[..., 2]) * (1 - corner)
    veins = np.exp(-(_clouds(where * (26 / size_of_all), 1.0, 11) / .16) ** 2)
    under = down * (.22 + .30 * _step(-.3, .7, broad) + .20 * soft(veins, 2))
    under = np.maximum(under, .34 * paths * soft(veins, 2) * _step(.52, .70, light) * (1 - dark))  # faint paths under the palest skin, smooth arms would be china without them
    if YOUNG in name:  # light goes far into it: what lies inside shows everywhere, most of all from below
        under = np.maximum(under, (.14 + .30 * _step(-.4, .6, broad) + .42 * soft(veins, 3) + .22 * down) * (1 - dark))
        dark = np.clip(dark * (1.25 + .6 * down) + .20 * _step(.2, 1, down), 0, 1)
    stain = .20 * _step(-.4, .9, broad) + .07 * grain
    china = _step(.0, .05, soft(colour[..., 2] - colour[..., 0], 1.5)) * skin  # arms and legs in a cold white: toned towards the skin of the body
    colour = np.where(rough[..., None] < .33, colour, colour * (1 - china[..., None] * np.array((.13, .17, .20))))
    light = colour @ np.array((.3, .59, .11), np.float32)
    calm = np.minimum(1, (BRIGHT + (light - BRIGHT) * ABOVE) / np.maximum(light, 1e-3))[..., None]
    wet = colour * np.where(light[..., None] > BRIGHT, calm, 1) * (1 - stain[..., None] * np.array((.95, 1.0, .78)))
    wet = wet * (1 - under[..., None]) + np.array(UNDER) * under[..., None]
    wet = wet * (1 - (dark * MOST)[..., None]) + np.array(CREASE) * (light / max(float(np.percentile(light[~gone & (skin > .5)], 60)) if (skin[~gone] > .5).any() else 1, .2)).clip(.55, 1.15)[..., None] * (dark * MOST)[..., None]

    mauve = (wet[..., 1] < wet[..., 0]) & (wet[..., 1] < wet[..., 2])  # purple leans to blue: next to red it would look like a bruise
    wet[..., 0] = np.where(mauve, np.minimum(wet[..., 0], wet[..., 1] * .55 + wet[..., 2] * .45), wet[..., 0])

    # shell: deeper in its corners, a thin cold line where water stands on its edge
    inner = distance_transform_edt((which == np.roll(which, 1, 0)) & (which == np.roll(which, 1, 1)) & (which == np.roll(which, -1, 0)) & (which == np.roll(which, -1, 1)) & (shell > .5))
    edge = np.exp(-((inner - 3) / 3.2) ** 2) * shell
    hard = colour * (1 - .55 * dark[..., None]) * (1 - .06 * broad[..., None])
    hard = hard * (1 - .30 * edge[..., None]) + np.array(COLD_EDGE) * .30 * edge[..., None]
    painted = wet * skin[..., None] + hard * shell[..., None]

    slick = WET["skin"] * (1 - down) + WET["belly"] * down
    if YOUNG in name:
        slick = slick - .14 - .10 * _step(.2, .9, facing[..., 2])
    slick = (slick + .04 * grain) * (1 - dark) + WET["crease"] * dark
    sheen = np.exp(-(inner / 9.0) ** 2)
    glossy = (WET["shell"] + .05 * grain) * (1 - sheen) + WET["edge"] * sheen
    shiny = np.where(rough < .33, rough, slick * skin + glossy * shell)  # the ways in to the eyes stay as they are
    keep = (rough < .33)[..., None]
    painted = np.where(keep, colour, painted)
    bytes_of = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)  # noqa: E731
    Image.fromarray(lift(bytes_of(painted), np.zeros(light.shape, np.uint8), .55)).save(out / f"{name}_SkinColor.png")  # as bake() does: Studio's light swallows dark tones
    Image.fromarray(bytes_of(shiny)).save(out / f"{name}_SkinRough.png")
    print(name, "skin", round(float(skin[~gone].mean()), 2), "dark", round(float(dark[~gone].mean()), 2), "light", round(float(light[~gone].mean()), 3), "->", round(float((painted @ np.array((.3, .59, .11)))[~gone].mean()), 3))


def main(folder: Path, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    meshes = _meshes(folder)
    loose = {n: m for n, m in meshes.items() if any(a in n for a in APART)}
    air = _open_air({n: m for n, m in meshes.items() if n not in loose}) | {n: a for n, m in loose.items() for n, a in _open_air({n: m}).items()}
    hollow = _hollows(meshes)
    points = np.concatenate([m[0] for n, m in meshes.items() if "Feeler" not in n])
    size = float(np.linalg.norm(points.max(0) - points.min(0)))
    for name, mesh in meshes.items():
        paint(folder, name, mesh, air[name], hollow[name], size, out)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
