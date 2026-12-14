"""Mined and smelted goods: ore, coal, glass shards, bars, gems, coins, arrowheads.

Purpose: one small model per kind of material. Ore nuggets, bars and gems are
pale and tinted in game by their metal or stone, so seventeen ores and every
bar share a handful of meshes and 256 px maps.
Dependencies: forge.py, parts.py. Public API: ITEMS, MAP_SIZE.
"""
from __future__ import annotations

import math

import forge
import parts as P


def ore():
    lump = forge.rock("Lump", "Rock", (0.6, 0.5, 0.45), seed=3, rough=0.5, detail=3)
    spots = [((0.3, -0.36, 0.12), 0.2), ((-0.28, -0.38, 0.0), 0.16), ((0.0, -0.3, 0.33), 0.13), ((0.1, 0.4, 0.15), 0.17), ((-0.42, 0.1, 0.2), 0.12)]
    nuggets = [forge.place(forge.rock(f"Nugget{i}", "Metal", (r, r * 0.7, r * 0.8), seed=10 + i, rough=0.6, detail=2), at=at, rot=(20 * i, 35 * i, 50))
               for i, (at, r) in enumerate(spots)]
    return [lump] + nuggets


def shard(family: str):
    def build():
        big = forge.rock("Shard", family, (0.3, 0.26, 0.62), seed=5, rough=0.45, detail=2)
        small = forge.place(forge.rock("Chip", family, (0.2, 0.17, 0.36), seed=8, rough=0.5, detail=2), at=(0.3, -0.1, -0.22), rot=(0, 40, 20))
        return [big, small]
    return build


def coal():
    return [forge.rock("Lump", "Coal", (0.5, 0.42, 0.38), seed=6, rough=0.55, detail=3),
            forge.place(forge.rock("Chip", "Coal", (0.24, 0.2, 0.18), seed=9, rough=0.6, detail=2), at=(0.45, -0.2, -0.18))]


def bar():
    """A cast ingot: sloped sides, a sunk top from cooling."""
    section = [(-0.36, -0.14), (0.36, -0.14), (0.28, 0.14), (0.12, 0.12), (-0.12, 0.12), (-0.28, 0.14)]
    ys = [-0.75, -0.7, 0.7, 0.75]
    ingot = forge.sweep("Ingot", "Metal", section, [(0, y, 0) for y in ys], [(0.88, 0.9), (1, 1), (1, 1), (0.88, 0.9)], side=(1, 0, 0))
    return [ingot]


def rough_gem():
    return [forge.rock("Crystal", "Gem", (0.26, 0.24, 0.36), seed=4, rough=0.4, detail=2),
            forge.place(forge.rock("Matrix", "Rock", (0.34, 0.3, 0.16), seed=7, rough=0.5, detail=2), at=(0.02, 0, -0.3))]


def cut_gem():
    profile = [(0, -0.3), (0.3, 0.0), (0.3, 0.03), (0.18, 0.14), (0, 0.14)]
    stone = forge.lathe("Stone", "Gem", profile, 8)
    for edge in stone.data.edges:
        edge.use_edge_sharp = True  # faceted, never smooth
    return [stone]


def coins():
    stack = []
    for i, (x, y, tilt) in enumerate([(0, 0, 0), (0.03, 0.02, 0), (-0.02, 0.04, 0), (0.34, -0.1, 28)]):
        coin = forge.lathe(f"Coin{i}", "Gold", [(0, -0.02), (0.2, -0.02), (0.215, -0.012), (0.215, 0.012), (0.2, 0.02), (0.17, 0.012), (0, 0.012)], 14)
        stack.append(forge.place(coin, at=(x, y, 0.045 * i if tilt == 0 else 0.06), rot=(0, tilt, 0)))
    return stack


def arrowheads():
    heads = []
    for i in range(3):
        head = P.blade(f"Head{i}", 0.12, 0.42, 0.09, 0.022, fuller=False, taper=1.0, tip=0.7, steps=2)
        tang = forge.lathe(f"Tang{i}", "Metal", [(0.025, -0.05), (0.03, 0.0), (0.035, 0.14)], 6)
        for part, name in ((head, "h"), (tang, "t")):
            heads.append(forge.place(part, at=((i - 1) * 0.24, 0, 0), rot=(0, (i - 1) * 14, 0)))
    return heads


ITEMS = {"Ore": ore, "Coal": coal, "ObsidianShard": shard("Obsidian"), "GlacialShard": shard("GlacialObsidian"),
         "Bar": bar, "RoughGem": rough_gem, "CutGem": cut_gem, "Coins": coins, "Arrowheads": arrowheads}
MAP_SIZE = {name: 256 for name in ITEMS}  # small props
