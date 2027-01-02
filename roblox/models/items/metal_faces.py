"""The worked surface of each metal on a blade or axe cheek (critic's table, Dec 22).

Purpose: one function per metal, all in the same local frame, so a pattern runs
from the root of any blade outward and never touches the cutting edge.
Dependencies: sculpt.py (noise), numpy.
Public API: Spot, slender(Spot), FACES (metal -> function(Spot) -> (height change, region)).
Regions: 0 body, 2 sunk, 3 inlay, 5 the metal's own second tone.
"""
from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np

import sculpt as S


@dataclass
class Spot:
    """Where each point of the fine mesh sits, in studs unless noted."""
    run: np.ndarray  # distance from the root towards the point or the edge
    share: np.ndarray  # the same, 0..1
    lat: np.ndarray  # sideways from the middle line
    wide: np.ndarray  # half width there
    near: np.ndarray  # distance in from the cutting edge
    full: np.ndarray  # plain half thickness there
    thick: float  # half thickness at the root
    coarse: bool = False  # a mesh too open to carry beads


def _in(spot: Spot, start: float = 0.05, over: float = 0.012):
    """0 on the ground edge, 1 on the face."""
    return np.clip((spot.near - start) / over, 0, 1)


def slender(p: Spot) -> bool:
    """A blade, not an axe cheek: patterns run lengthwise and take a smaller share of its length."""
    return float(np.max(p.wide)) < 0.25


def _small(p: Spot) -> bool:
    """A dagger or a pick: it carries fewer shapes, never smaller ones."""
    return float(np.max(p.wide)) < 0.14


def _strokes(x, z, wide: float, long: float, seed: int):
    """0..1 distance to the middle of the nearest long hammer stroke; strokes meet in low ridges."""
    grid = np.random.default_rng(seed).random((64, 64, 2)) * 0.7 + 0.15
    u, v = np.asarray(x) / wide + 40, np.asarray(z) / long + 40
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    best = np.full(np.broadcast(u, v).shape, 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            g = grid[(i + a) % 64, (j + b) % 64]
            best = np.minimum(best, np.hypot(u - i - a - g[..., 0], v - j - b - g[..., 1]))
    return np.clip(best / 0.8, 0, 1)


def iron(p: Spot):
    """Drawn out of the bar: long flat hammer strokes, worn bright where two of them meet."""
    thin = slender(p)
    away = _strokes(p.lat, p.run, 0.12 if thin else 0.105, 0.3 if thin else 0.42, 4)
    return -(0.022 if thin else 0.012) * (1 - np.maximum(away, 0.3) ** 2) * _in(p), np.where((away > 0.8) & (p.near > 0.06), 5, 0)


def cold_iron(p: Spot):
    """Never heated: chevron planes cut one after another, file marks straight across them."""
    pitch = 0.42
    k = (p.run + 0.85 * np.abs(p.lat)) / pitch
    cell, part = np.floor(k), k % 1
    plane = -0.013 * part  # each cut runs down to the next one's step
    teeth = np.abs(((p.lat * np.where(cell % 2 == 0, 0.5, -0.5) + p.run) / 0.022) % 1 - 0.5)
    return (plane + 0.0016 * teeth) * _in(p), np.where((part > 0.93) & (p.near > 0.05), 5, 0)


def crimson(p: Spot):
    """Poured in one piece: ribs that leave the spine and sweep out to the edge."""
    out = np.clip(np.abs(p.lat) / np.maximum(p.wide, 1e-3), 0, 1)
    sweep, pitch = (1.76, 0.4) if not slender(p) or np.max(p.run) < 1.5 else (4.6, 0.62)  # on a blade the ribs run long and lean
    k = (p.run - sweep * np.minimum(p.wide, 0.3) * out ** 1.7) / pitch
    wave = np.cos(2 * math.pi * k)
    rib = np.maximum(0.5 + 0.5 * wave, np.clip(1 - out / 0.2, 0, 1) ** 0.5)  # the spine stays whole
    fade = _in(p, 0.045, 0.05)
    return 0.012 * (rib - 1) * fade, np.where((rib < 0.2) & (fade > 0.6), 2, 0)


def mithral(p: Spot):
    """Thin leaves laid along the middle, every tip over the root of the next."""
    pitch, long = 0.2, 0.36
    half = np.minimum(0.62 * p.wide, 0.15)
    height, mark = np.zeros(p.lat.shape), np.zeros(p.lat.shape, int)
    first = np.floor(p.run / pitch)
    done = np.zeros(p.lat.shape, bool)
    for back in (2, 1, 0):  # the leaf nearest the root lies on top
        v = (p.run - (first - back) * pitch) / long
        shape = half * np.sin(math.pi * np.clip(v, 0, 1) ** 0.75) ** 0.8
        inside = (v > 0) & (v < 1) & (np.abs(p.lat) < shape) & ~done & (p.share < 0.93)
        rib = np.clip(1 - np.abs(p.lat) / 0.008, 0, 1)
        rim = np.abs(p.lat) > shape - 0.012
        height = np.where(inside, 0.002 + 0.008 * v + 0.003 * rib, height)
        mark = np.where(inside, np.where(rim, 0, 5), mark)
        done |= inside
    return height * (1.7 if slender(p) else 1.0) * _in(p, 0.04), np.where(p.near > 0.045, mark, 0)


def steel(p: Spot):
    """Plated and polished: two flat planes a side, meeting in one crisp line."""
    if not slender(p):
        return 0.0012 * (S.noise(p.run * 14, p.lat * 0.5, 5, 9) - 0.5), np.zeros(p.lat.shape, int)
    out = np.abs(p.lat) / np.maximum(p.wide, 1e-3)
    return -0.011 * np.clip((out - 0.42) / 0.06, 0, 1) * _in(p, 0.045), np.where((out > 0.45) & (p.near > 0.04), 5, 0)


def adamantine(p: Spot):
    """Ground from the block: one long table, its wide bevels polished, the rest left matte."""
    flat = 0.35 if slender(p) else 0.62
    cut = np.abs(p.lat) / np.maximum(0.58 * p.wide, 1e-3)
    if not slender(p):
        cut = np.maximum(cut, 1 + (p.share - 0.86) / 0.09 * 0.6)  # an axe's table is chamfered at the far end too
    table, bevel = cut < flat, (cut >= flat) & (cut < 1.0)
    height = np.where(table, 0.0, np.where(bevel, -0.014 * (cut - flat) / (1 - flat), -0.014))
    return height * _in(p, 0.05, 0.03), np.where(bevel & (p.near > 0.05), 5, 0)


def silver(p: Spot):
    """Chased: a fan of shallow flutes from the guard, black drawn into the lines between them."""
    thin = slender(p)
    top, count = (0.5, 1 if _small(p) else 3) if thin else (0.8, 5)
    q = p.lat / np.maximum(np.minimum(p.wide * (0.5 + 0.35 * np.clip(p.share / top, 0, 1)), p.wide - 0.045), 1e-3)
    k = (q + 1) * count / 2
    part = np.abs(k % 1 - 0.5) * 2  # 0 in a flute's middle, 1 on the line between two
    end = top * (1 - (0.24 if thin else 0.12) * np.abs(np.floor(k) - count // 2)) - (0.03 if thin else 0.09) * part ** 2  # the middle runs longest, all end round
    fan = (np.abs(q) < 1) & (p.share < end)
    line = fan & (np.abs(q) < 0.94) & ((part > (0.7 if thin else 0.76)) | (p.share > end - (0.01 if thin else 0.035)))
    return np.where(fan, -0.013 * np.sqrt(np.clip(1 - part ** 2, 0, 1)), 0), np.where(line, 3, 0)


def gold(p: Spot):
    """Gold laid over dark steel: straight rays from the root, one row of beads up the middle one."""
    leaf = np.zeros(p.lat.shape, bool)
    q = p.lat / np.maximum(p.wide, 1e-3)  # shares of the width, so edges follow the fine mesh's own lines
    if slender(p):
        for centre, half, long in ((0.0, 0.25, 0.8), (-0.47, 0.11, 0.5), (0.47, 0.11, 0.5)) if not _small(p) else ((0.0, 0.42, 0.8),):
            leaf |= np.abs(q - centre) < half * np.clip((long - p.share) / (0.45 * half), 0, 1)
    else:
        for centre, long, broad in ((0.0, 0.86, 0.4), (-0.5, 0.72, 0.3), (0.5, 0.72, 0.3), (-0.26, 0.3, 0.3), (0.26, 0.3, 0.3)):
            leaf |= np.abs(q - centre * (0.7 + 0.5 * p.share)) < broad * (1 - p.share / long)
    leaf &= p.near > 0.05
    bead = np.hypot(p.lat, (p.run + 0.06) % 0.12 - 0.06) / (0.026 if slender(p) else 0.034)
    row = p.run < 0.12 * (np.floor(0.62 * np.max(p.run) / 0.12) + 0.5)  # ends on a whole bead
    row &= not p.coarse
    pearl = (bead < 1) & row
    height = np.where(leaf, 0.007, 0) + np.where(pearl, 0.013 * np.sqrt(np.clip(1 - bead ** 2, 0, 1)), 0) - 0.006 * leaf * (bead > 1) * (bead < 1.25) * row
    return height, np.where(leaf | pearl, 0, 5)


def platinum(p: Spot):
    """White satin with a drawn lattice in the lower third; the dark between the bars is only inlay."""
    size, end = 0.085, 0.4 if slender(p) else 0.62
    a, b = (np.abs(((p.lat * w + 0.62 * p.run) / size) % 1 - 0.5) * 2 for w in (1, -1))
    bar = np.maximum(a, b) > 0.7
    rim = np.minimum(0.8 * p.wide, p.wide - 0.05) * np.clip((end - p.share) / 0.09, 0, 1)
    inside = (np.abs(p.lat) < rim) & (p.share > 0.03) & (p.near > 0.05)
    frame = inside & (np.abs(p.lat) > rim - 0.014)
    hole = inside & ~bar & ~frame
    return np.where(hole, -0.011, 0), np.where(hole, 3, 0)


FACES = {"Iron": iron, "Steel": steel, "ColdIron": cold_iron, "CrimsonSteel": crimson, "Mithral": mithral, "Adamantine": adamantine,
         "Silver": silver, "Gold": gold, "Platinum": platinum}
