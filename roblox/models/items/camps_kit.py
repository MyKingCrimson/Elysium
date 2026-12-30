"""What Lumengard's camp armours share, his and hers: slate cut with rows of names, and the small stone of the Wall every paladin carries.

Purpose: his sets (armour_camps.py) and hers (armour_ladies_camps.py) read as one order, so their stone, letters and heart stone are made in one place.
Dependencies: plate.py, armour_cuts.py, armour_hunt.py, armour_smith.py.
Public API: SLATE, SLATE_PALE, SLATE_DARK, VIOLET, LETTER, STONE, names_rows, names_ink, tablet, bare, split, wedges, wall_stone.
Rules (critic, Dec 30): the heart stone is flat, dull, grey-milky and cracked, with one wedge sign, never like a lamp. The lowest rows of a tablet stay ruled but empty.
"""
from __future__ import annotations

import math

import numpy as np

import armour_cuts as Q
from armour_hunt import cloth
from plate import Tone, disc, groove, noise, ridge, smooth


def _slate(base, light, dark):
    return Tone(base, light, dark, rough=0.95, metal=0.0, streak=0.0, mottle=0.16, shine=0.0, edge=0.45)


SLATE, SLATE_PALE, SLATE_DARK = _slate("#4A4656", "#77728A", "#24212C"), _slate("#5D586B", "#85809A", "#2C2834"), _slate("#35313F", "#5C586C", "#16141C")
VIOLET = cloth("#4A3260")
BREAK = Tone("#787390", "#8E89A4", "#56526A", rough=0.98, metal=0.0, streak=0, mottle=0.15, edge=0)  # where a flake came off lately
LETTER = Tone("#CFC8DE", "#E6E1F0", "#8F88A2", rough=0.85, metal=0.0, streak=0, mottle=0.10, edge=0)
RULE = Tone("#2A2633", "#2A2633", "#1C1922", rough=0.85, metal=0.0, streak=0, mottle=0, edge=0)
STONE = Tone("#70757A", "#90959A", "#44484C", rough=0.72, metal=0.0, streak=0, mottle=0.22, shine=0.10, edge=0.4)

CLOUD = Tone("#5C6066", "#7A7E82", "#3C4044", rough=0.8, metal=0.0, streak=0, mottle=0.1, edge=0)


def _hash(a, b, seed):
    """0..1, the same for the same row and cell."""
    return (np.sin(a * 12.9898 + b * 78.233 + seed * 37.719) * 43758.5453) % 1


DOWN, RIGHT, SLANT, RISE = (0.0, 1.0), (1.0, 0.0), (0.78, 0.62), (0.78, -0.62)
SIGNS = (((-0.022, -0.062, DOWN, 0.120), (0.024, -0.062, DOWN, 0.120)),
         ((-0.046, -0.036, RIGHT, 0.092), (-0.046, 0.004, RIGHT, 0.092), (-0.046, 0.044, RIGHT, 0.092)),
         ((0.022, -0.062, DOWN, 0.122), (-0.048, -0.030, RIGHT, 0.062), (-0.048, 0.024, RIGHT, 0.062)),
         ((-0.044, -0.054, SLANT, 0.066), (-0.044, 0.050, RISE, 0.066), (0.030, -0.062, DOWN, 0.120)),
         ((0.000, -0.004, DOWN, 0.064), (-0.046, -0.044, RIGHT, 0.092)))


def wedges(px, py, which):
    """Studs from the nearest cut (below 0 = inside) of the sign in a cell 0.13 wide and tall; y runs down. Each stroke is a broad
    three-cornered head running out into a thin tail, as a reed presses it."""
    out = np.full(np.shape(px), 9.0)
    for n, sign in enumerate(SIGNS):
        for x0, y0, (dx, dy), long in sign:
            along, over = (px - x0) * dx + (py - y0) * dy, np.abs((px - x0) * dy - (py - y0) * dx)
            half = np.maximum(0.024 * (1 - along / 0.034), 0.0075 * (1 - 0.5 * along / long))
            out = np.where(which == n, np.minimum(out, np.maximum(over - half, np.maximum(-along, along - long))), out)
    return out


def _written(c, high, empty, seed, margin, top, level=None, rows=99):
    """(studs from the nearest cut, 0..1 on the ruled lines). A row is a few names with gaps between, ending where the name ends."""
    y = (c.y if level is None else c.P[..., 2] - level) - margin  # level = height of the foot, for a slab with a pointed head, whose own rows would bend with it
    row = np.floor(y / high)
    size = high / 0.170
    wide = 0.128 * size
    place = c.x / wide + 0.5
    cell = np.floor(place)
    cut = size * wedges((place - cell - 0.5) * wide / size, (0.5 - (y / high - row)) * high / size, np.floor(_hash(row, cell, seed) * len(SIGNS)))
    gap = _hash(row, np.floor((cell + 97) / 5) * 5 - 97, seed + 5)  # one free cell in every five, moved about per row
    free = ((cell + 97) % 5) == np.floor(gap * 5)
    closed = c.es.max() > c.width * 0.6  # a tube has no side edges, so no line ends
    ends = True if closed else c.x < c.width * (0.5 - 0.42 * _hash(row, 3.0, seed + 11) * (_hash(row, 9.0, seed) > 0.35))
    on = (row >= empty) & (row < rows) & (c.et > top) & ((row + 1) * high + margin < c.height - top + 0.02) & ~free & ends & (closed | (c.es > margin))
    sheet = (y < rows * high + 0.03) & (c.eb > margin * 0.8) & (c.et > top) & (closed | (c.es > margin * 0.8))
    return np.where(on, cut, 9.0), smooth(0.016, 0.006, np.minimum(y / high - row, row + 1 - y / high) * high) * sheet


def split(c, seed=1, sides="btlr"):
    """(studs, 0..1 on fresh breaks): slate as it splits, fine flat layers stepping down to every edge, chips out of edges and corners."""
    near = np.min([d for k, d in (("b", c.eb), ("t", c.et), ("l", c.es)) if k in sides] or [np.full_like(c.x, 9.0)], axis=0)
    wave = near + 0.030 * (noise(c.x, c.y, 5.0, seed + 20) - 0.5) + 0.010 * (noise(c.x, c.y, 17.0, seed + 21) - 0.5)
    layers = -0.007 * ((wave < 0.050).astype(float) + (wave < 0.030) + (wave < 0.012))
    chip = near < 0.085 * np.clip(noise(c.x, c.y, 3.1, seed + 22) - 0.62, 0, 1) / 0.38
    flake = 0.006 * np.floor(noise(c.x, c.y, 1.3, seed + 23) * 3)
    return layers - 0.018 * chip + flake, np.maximum(chip, 0.55 * smooth(0.006, 0.0, np.abs(wave - 0.030)))


def names_rows(c, empty=0, seed=1, high=0.20, margin=0.06, top=0.06, **lay):
    """Studs of relief: names cut into the plate, and a ruled line under every row; the lowest `empty` rows are ruled only."""
    cut, rules = _written(c, high, empty, seed, margin, top, **lay)
    return -0.007 * smooth(0.004, -0.004, cut) - 0.005 * rules


def names_ink(c, empty=0, seed=1, high=0.20, margin=0.06, top=0.06, ink=1.0, **lay):
    """The same rows as paint layers: a dark edge round every cut, pale letters, dark rules. Use inside layers=lambda c, h: [...] + names_ink(c, ...)."""
    cut, rules = _written(c, high, empty, seed, margin, top, **lay)
    worn = 0.85 + 0.15 * smooth(0.35, 0.55, noise(c.x, c.y, 0.5, seed + 3))  # chalk rubbed thin here and there
    return [(0.75 * rules, RULE), (0.85 * smooth(0.020, 0.008, cut), RULE), (ink * smooth(0.004, -0.004, cut) * worn, LETTER)]


def tablet(empty=0, seed=1, high=0.20, margin=0.06, top=0.06, sides="btlr", **lay):
    """dict(relief=, layers=) for any plate: split slate, its names, its empty rows."""
    kw = dict(empty=empty, seed=seed, high=high, margin=margin, top=top, **lay)
    return dict(relief=lambda c: split(c, seed, sides)[0] + names_rows(c, **kw), layers=lambda c, h: [(0.55 * split(c, seed, sides)[1], BREAK)] + names_ink(c, **kw))


def bare(seed=1, sides="btlr"):
    """The same slate without a word on it."""
    return dict(relief=lambda c: split(c, seed, sides)[0], layers=lambda c, h: [(0.55 * split(c, seed, sides)[1], BREAK)])


def wall_stone(at, out=(0, -1, 0), r=0.15, seat=SLATE_DARK):
    """The stone of the Wall, let in level with the breast: a dark seat, a flat cracked face, one pressed wedge sign."""
    def marks(c):
        x, y = (c.P[..., 0] - at[0]) / r, (c.P[..., 2] - at[2]) / r
        crack = np.min([Q.stroke(x, y, *q) for q in ((-0.78, 0.30, -0.30, 0.12), (-0.30, 0.12, -0.12, -0.34), (-0.12, -0.34, 0.20, -0.76), (-0.30, 0.12, -0.18, 0.76), (-0.12, -0.34, -0.60, -0.50))], axis=0)
        sign = np.minimum(np.maximum(np.abs(x - 0.30) - 0.03 - 0.12 * np.clip((y - 0.10) * 3.0, 0, 1), np.abs(y - 0.16) - 0.28), np.maximum(np.abs(y + 0.02) - 0.03 - 0.10 * np.clip((x - 0.36) * 4, 0, 1), np.abs(x - 0.32) - 0.24))
        shards = np.floor(noise(x, y, 2.4, 5) * 3) / 2  # the milky and the grey parts of a broken stone
        return smooth(0.050, 0.020, crack), smooth(0.03, -0.02, sign), shards
    flat = [(1, 0.0), (0.97, 0.022), (0.0, 0.022)]
    return [disc("StoneSeat", at, out, r * 1.16, [(1, -0.02), (0.96, 0.026), (0.80, 0.026), (0.76, 0.004), (0, 0.004)], seat, 16),
            disc("WallStone", at, out, r * 0.88, flat, STONE, 14, rings=5, weight=2.6, relief=lambda c: 0.010 * marks(c)[2] - 0.012 * marks(c)[0] - 0.012 * marks(c)[1],
                 layers=lambda c, h: [(0.45 * marks(c)[2], CLOUD), (0.85 * marks(c)[0], RULE), (0.85 * marks(c)[1], SLATE_DARK)])]
