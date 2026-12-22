"""Mined and smelted goods: ore, coal, glass shards, bars, gems, coins, arrowheads.

Purpose: one small model per kind of material. Ore nuggets, bars and gems are
pale and tinted in game by their metal or stone, so seventeen ores and every
bar share a handful of meshes and 256 px maps.
Dependencies: sculpt.py, forge.py, weapon_kit.py, metalwork.py (glass). Public API: ITEMS, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import json
import math

import bmesh
import numpy as np

import forge
import metalwork as M
import sculpt as S
import weapon_kit as K

WORKSHOP = S  # build.py and pack.py bake these through sculpt.py

NATIVE = "Metal#FFFFFF~r1.4~w0.5~h0.2"  # raw and cast metal: satin, no hammer marks
SUNK = "Metal#6A6664~r1.6~w0~h0"
STONE = "Gem#FFFFFF~s0.15~h0~a0.4"
WEDGES = tuple((x, -0.12, 0.72, 0.25, 180) for x in (-0.3, 0.0, 0.3))  # the assayer's mark: x, z, length, width, turn


def _lump(name: str, family: str, tones: list[str], radius, seed: int, rough: float, detail: int, paint, grain: float = 0.008, at=(0, 0, 0), rot=(0, 0, 0)) -> list:
    """Broken stone. The fine mesh adds grain and paints tones[paint(xyz)]."""
    light = S._tag(forge.rock(name, family, radius, seed, rough, detail), "lo")
    fine = light.copy()
    fine.data = light.data.copy()
    S.bpy.context.scene.collection.objects.link(fine)
    bm = bmesh.new()
    bm.from_mesh(fine.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=27, use_grid_fill=True)
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    co = np.array([v.co[:] for v in bm.verts])
    tone = np.broadcast_to(paint(co), len(co))
    rise = grain * (S.noise(co[:, 0] + co[:, 1], co[:, 2] - co[:, 1], 16, seed) - 0.6) - 0.006 * (tone > 0)
    for v, up in zip(bm.verts, rise):
        v.co += v.normal * float(up)
    for face in bm.faces:
        face.material_index = int(np.bincount([tone[v.index] for v in face.verts]).argmax())
    bm.to_mesh(fine.data)
    bm.free()
    S._tag(fine, "hi")
    fine["families"] = json.dumps(tones)
    return [forge.place(o, at, rot) for o in (light, fine)]


def _seam(co, scale: float, seed: int, width: float):
    """True along thin wandering lines through the stone."""
    return (np.abs(S.noise(co[:, 0] + 0.6 * co[:, 1], co[:, 2] - 0.4 * co[:, 1], scale, seed) - 0.5) < width).astype(int)


def _crystal(name: str, family: str, fine: str, r: float, tall: float, at, rot, segs: int = 6, squash: float = 0.85) -> list:
    """A six-sided prism ending in an off-true point; as flat in the fine mesh."""
    cut = [(0, -0.12 * tall), (0.8 * r, -0.08 * tall), (r, 0.55 * tall), (0.93 * r, 0.7 * tall), (0.1 * r, tall), (0, tall)]
    lean = lambda co: co + np.stack([0.35 * r * np.clip(co[:, 2] / tall - 0.6, 0, 1), 0 * co[:, 0], 0 * co[:, 0]], 1)
    return [forge.place(S.warp([S._tag(S.lathe(name, f, cut, segs, squash), layer)], lean)[0], at, rot) for layer, f in (("lo", family), ("hi", fine))]


def ore():
    """Country rock split open: blunt metal crystals sit in it and thin seams run between them."""
    lump = _lump("Lump", "Rock", ["Rock~r1.1", "Rock#8A8078"], (0.6, 0.5, 0.45), 3, 0.5, 2, lambda co: _seam(co, 3.2, 5, 0.035))
    out = [lump]
    for i, (at, r, rot) in enumerate((((0.27, -0.36, 0.14), 0.12, (62, 0, 28)), ((-0.24, -0.38, 0.02), 0.13, (74, 0, -24)), ((0.02, -0.24, 0.34), 0.1, (30, 0, 8)),
                                      ((0.1, 0.36, 0.17), 0.13, (-60, 0, -12)), ((-0.42, 0.06, 0.2), 0.1, (10, -58, 0)))):
        out.append(_crystal(f"Nugget{i}", "Metal", NATIVE, r, 1.35 * r, at, rot, 5, 0.9))
        side = (at[0] + 0.12 * (1 if i % 2 else -1), at[1] * 1.0, at[2] - 0.05)
        out.append(_crystal(f"Bud{i}", "Metal", NATIVE, 0.6 * r, 0.95 * r, side, (rot[0], rot[1] + 24, rot[2] + 30), 5, 0.9))
    return out


def coal():
    """Black, in layers: dull bands between glossy ones."""
    bands = lambda co: ((co[:, 2] * 9 + 1.4 * S.noise(co[:, 0], co[:, 1], 3, 2)) % 1 > 0.55).astype(int)
    tones = ["Vellum#1D1B1A~r0.8~w0~h0", "Vellum#141315~r0.4~w0.6~h0"]
    return [_lump("Lump", "Coal", tones, (0.5, 0.42, 0.38), 6, 0.55, 2, bands), _lump("Chip", "Coal", tones, (0.24, 0.2, 0.18), 9, 0.6, 1, bands, at=(0.45, -0.2, -0.18))]


def obsidian_shard():
    """Volcanic glass as it splits: a long flake and a chip."""
    whole = lambda co: np.zeros(len(co), int)
    return [_lump("Shard", "Obsidian", [M.GLASS], (0.3, 0.2, 0.62), 5, 0.45, 2, whole, 0.002), _lump("Chip", "Obsidian", [M.GLASS], (0.2, 0.14, 0.36), 8, 0.5, 1, whole, 0.002, (0.3, -0.1, -0.22), (0, 40, 20))]


def glacial_shard():
    """Ice that never melts: a cluster of clear points growing from one root."""
    ice = "GlacialObsidian~h0~r0.7~w1.4"
    points = ((0.17, 0.95, (0, 0, -0.4), (0, 4, 10)), (0.12, 0.66, (0.15, -0.06, -0.4), (6, 26, 40)), (0.11, 0.56, (-0.14, -0.04, -0.4), (4, -28, 15)), (0.09, 0.44, (0.03, -0.14, -0.4), (30, 8, 0)), (0.09, 0.4, (0.02, 0.13, -0.4), (-32, -6, 0)))
    return [_crystal(f"Point{i}", "GlacialObsidian", ice, r, tall, at, rot) for i, (r, tall, at, rot) in enumerate(points)]


def _marked(m, x, z, across: float):
    return m.at(x / across + 0.5, z / across + 0.5), m.soft(x / across + 0.5, z / across + 0.5)


def _mark(size: int = 500):
    m = S.Mask(size, size)
    for x, z, long, wide, turn in WEDGES:
        m.wedge(0.5 + x, 0.5 + z + 0.12, long, wide, turn, 1)
    return m


def bar():
    """A cast ingot: sloped sides, a rim left by the mould, the assayer's three wedges struck in its top."""
    section = [(-0.36, -0.14), (0.36, -0.14), (0.28, 0.13), (-0.28, 0.13)]
    ys = [-0.75, 0.75]
    ingot = [S._tag(forge.sweep("Ingot", family, section, [(0, y, 0) for y in ys], None, side=(1, 0, 0)), layer) for family, layer in (("Metal", "lo"), (NATIVE, "hi"))]
    slope = lambda co: co * np.stack([1 + 0 * co[:, 0], 1 - 0.12 * (co[:, 2] + 0.14) / 0.27, 1 + 0 * co[:, 0]], 1)  # the ends lean in like the sides
    ingot = S.warp(ingot, slope)
    m = _mark()
    top = lambda u, v: ((v - 0.5) * 0.5, (u - 0.5) * 1.24, 0.134 + 0 * u)
    rim = lambda u, v: np.minimum(np.minimum(u, 1 - u) * 1.24, np.minimum(v, 1 - v) * 0.5)

    def relief(u, v):
        stamp = _marked(m, (u - 0.5) * 1.24, (v - 0.5) * 0.5, 0.5)[1]
        return -0.022 * stamp - 0.012 * np.clip((rim(u, v) - 0.03) / 0.02, 0, 1) + 0.003 * S.noise(u * 1.24, v * 0.5, 14, 3)
    face = S.skin("Top", "Metal", top, (0, 1), (0, 1), 0.0, relief, [NATIVE, SUNK], lambda u, v: _marked(m, (u - 0.5) * 1.24, (v - 0.5) * 0.5, 0.5)[0] > 0, fine=(560, 230), weight=1.6)
    return [ingot, face]


def rough_gem():
    """Three uncut crystals standing in a crust of rock."""
    crust = _lump("Matrix", "Rock", ["Rock~r1.1", "Rock#A89C8C"], (0.34, 0.3, 0.16), 7, 0.5, 2, lambda co: _seam(co, 5, 4, 0.05), at=(0.02, 0, -0.3))
    points = ((0.17, 0.62, (0.0, 0.0, -0.26), (0, 3, 12)), (0.11, 0.4, (0.17, -0.07, -0.26), (8, 24, 40)), (0.1, 0.34, (-0.17, -0.05, -0.26), (6, -26, 5)))
    return [crust] + [_crystal(f"Crystal{i}", "Gem", STONE, r, tall, at, rot) for i, (r, tall, at, rot) in enumerate(points)]


def cut_gem():
    """A stepped cushion cut: table, two crown steps, girdle, a deep pavilion."""
    profile = [(0, -0.3), (0.16, -0.16), (0.3, -0.01), (0.3, 0.025), (0.245, 0.09), (0.17, 0.14), (0, 0.14)]
    light, fine = (S._tag(S.lathe("Stone", family, profile, 8), layer) for family, layer in (("Gem", "lo"), (STONE, "hi")))
    # The game's soft light flattens a stone, so its sparkle is painted: neighbours never share a brightness.
    fine["families"] = json.dumps([f"Gem#{tone}~s0.15~h0~a0.2" for tone in ("FFFFFF", "D2D2D2", "A2A2A2", "787878")])
    for face in fine.data.polygons:
        around = round(math.atan2(face.center.y, face.center.x) / (math.pi / 4) * 1 + 8)
        step = sum(face.center.z > z for z in (-0.2, -0.05, 0.03, 0.12))
        face.material_index = 1 if step == 4 else (0, 2, 1, 3, 0, 2, 3, 1)[(around + 3 * step) % 8]
    return [light, fine]


def _struck(kind: str, u, v):
    """1 where a coin stands proud, 0 in its hollows: the faces of the coins pressed into the Gilded Path (u right, v down)."""
    r = np.hypot(u, v)
    if kind == "sun":
        q = np.arctan2(v, u) / (math.pi / 4)
        art = (np.abs(r - 0.28) < 0.075) | ((r > 0.44) & (r < 0.72) & (np.abs(q - np.round(q)) * (math.pi / 4) * r < 0.085))
    elif kind == "ruler":
        chest = (v > 0.2) & (v < 0.58) & (np.abs(u) < 0.5 - 0.6 * np.clip(0.34 - v, 0, 1) ** 1.2 * 2)  # shoulders, squared off
        circlet = (np.abs(u) < 0.27) & (v < -0.24) & (v > -0.4 - 0.16 * np.abs(np.cos(u / 0.27 * math.pi)) ** 2)
        art = (np.hypot(u, v + 0.06) < 0.25) | ((np.abs(u) < 0.13) & (v > 0) & (v < 0.3)) | chest | circlet
    else:  # crown
        points = np.abs((u + 0.5) % 0.334 - 0.167) < 0.03 + (v + 0.42) * 0.22
        art = (np.abs(u) < 0.5) & (((v > 0.12) & (v < 0.42)) | ((v <= 0.12) & (v > -0.42) & points))
    return ((r > 0.84) | (art & (r < 0.77))).astype(float)


def coins():
    """Struck gold: the same sun, ruler and crown as the coins in the Gilded Path."""
    R, half = 0.215, 0.021
    out = []
    lies = (("crown", 0, 0, 0, 0, 0), ("ruler", 0.03, 0.02, 1, 0, 50), ("crown", -0.02, 0.03, 2, 0, 200), ("sun", 0.01, -0.01, 3, 0, 320), ("ruler", 0.29, -0.13, 2.1, 52, 20))
    for i, (kind, x, y, z, tilt, turn) in enumerate(lies):
        proud = lambda x, z, kind=kind: _struck(kind, x / R, -z / R)
        coin = S.dish(f"Coin{i}", "Gold", R, lambda x, z: -half + 0 * x, lambda x, z: half + 0 * x, (0, 1), 12, lambda x, z: -half + 0.004 - 0.007 * proud(x, z), lambda x, z: half - 0.004 + 0.007 * proud(x, z),
                      ["Gold~r0.9~h0.1", "Gold#8A6A30~r1.4~h0"], lambda x, z, s: (proud(x, z) < 0.5).astype(int), fine=(130, 420))
        flat = forge.Matrix.Rotation(math.radians(tilt), 4, "Y") @ forge.Matrix.Rotation(math.radians(turn), 4, "Z") @ forge.Matrix.Rotation(math.radians(-90), 4, "X")
        for o in coin:
            o.matrix_basis = forge.Matrix.Translation((x, y, z * 2.05 * half)) @ flat
        out.append(coin)
    return out


def arrowheads():
    """Three socketed broadheads, ground to an edge."""
    out = []
    for i in range(3):
        head = K.blade(f"Head{i}", 0.1, 0.44, K.curve((0, 0.035), (0.14, 0.1), (0.5, 0.062), (1, 0)), thick=0.03, edge=0.022, stations=(0, 0.14, 0.5, 1))
        socket = S.turned(f"Socket{i}", "Metal", [(0.034, -0.1), (0.038, -0.02), (0.026, 0.14), (0, 0.2)], 6, fine_family=K.SUNK, fine_profile=[(0.03, -0.1), (0.04, -0.098), (0.042, -0.08), (0.035, -0.074), (0.037, -0.02), (0.026, 0.14), (0, 0.2)])
        for part in head + socket:
            out.append(forge.place(part, at=((i - 1) * 0.24, 0, 0), rot=(0, (i - 1) * 14, 0)))
    return out


ITEMS = {"Ore": ore, "Coal": coal, "ObsidianShard": obsidian_shard, "GlacialShard": glacial_shard,
         "Bar": bar, "RoughGem": rough_gem, "CutGem": cut_gem, "Coins": coins, "Arrowheads": arrowheads}
MAP_SIZE = {name: 256 for name in ITEMS if name not in ("Bar", "Coins")}  # small props; those two have a stamp to read
