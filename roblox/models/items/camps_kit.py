"""What Lumengard's camp armours share, his and hers: slate cut with rows of names, and the small stone of the Wall every paladin carries.

Purpose: his sets (armour_camps.py) and hers (armour_ladies_camps.py) read as one order, so their stone, letters and heart stone are made in one place.
Dependencies: plate.py, armour_cuts.py, armour_hunt.py, armour_smith.py.
Public API: SLATE, SLATE_PALE, SLATE_DARK, VIOLET, LETTER, STONE, names_rows, names_ink, tablet, wall_stone.
Rules (critic, Dec 30): the heart stone is flat, dull, grey-milky and cracked, with one wedge sign, never like a lamp. The lowest rows of a tablet stay ruled but empty.
"""
from __future__ import annotations

import math

import numpy as np

import armour_cuts as Q
from armour_hunt import cloth
from plate import Tone, disc, groove, noise, ridge, smooth


def _slate(base, light, dark):
    return Tone(base, light, dark, rough=0.74, metal=0.0, streak=0.03, mottle=0.10, shine=0.10, edge=0.75)


SLATE, SLATE_PALE, SLATE_DARK = _slate("#4A4656", "#8B869A", "#24212C"), _slate("#5D586B", "#9C97AC", "#2C2834"), _slate("#2F2B38", "#6E6A7C", "#16141C")
VIOLET = cloth("#4A3260")
LETTER = Tone("#CFC8DE", "#E6E1F0", "#8F88A2", rough=0.85, metal=0.0, streak=0, mottle=0.10, edge=0)
RULE = Tone("#2A2633", "#2A2633", "#1C1922", rough=0.85, metal=0.0, streak=0, mottle=0, edge=0)
STONE = Tone("#70757A", "#90959A", "#44484C", rough=0.72, metal=0.0, streak=0, mottle=0.22, shine=0.10, edge=0.4)

CLOUD = Tone("#5C6066", "#7A7E82", "#3C4044", rough=0.8, metal=0.0, streak=0, mottle=0.1, edge=0)


def _hash(a, b, seed):
    """0..1, the same for the same row and cell."""
    return (np.sin(a * 12.9898 + b * 78.233 + seed * 37.719) * 43758.5453) % 1


def _written(c, high, empty, seed, margin, top, level=None, rows=99):
    """(letters, ruled lines), both 0..1. A row is a few names: groups of pressed wedges with gaps between, ending where the name ends."""
    y = (c.y if level is None else c.P[..., 2] - level) - margin  # level = height of the foot, for a slab with a pointed head, whose own rows would bend with it
    row = np.floor(y / high)
    wide = high * 0.50
    place = c.x / wide + 0.5
    cell = np.floor(place)
    lx, ly = place - cell - 0.5, y / high - row - 0.56
    kind = np.floor(_hash(row, cell, seed) * 4)
    up = np.maximum(np.abs(lx) - 0.09 - 0.20 * np.clip(ly * 3.0 - 0.1, 0, 1), np.abs(ly) - 0.31)
    side = np.maximum(np.abs(ly - 0.08) - 0.07 - 0.16 * np.clip(-lx * 2.6 - 0.1, 0, 1), np.abs(lx) - 0.42)
    twin = np.maximum(np.abs(np.abs(lx) - 0.22) - 0.08 - 0.10 * np.clip(ly * 3.0 - 0.1, 0, 1), np.abs(ly) - 0.29)
    hook = np.maximum(np.abs(np.abs(ly) - 0.60 * np.clip(lx + 0.30, 0, 1)) - 0.09, np.abs(lx) - 0.32)
    shape = np.select([kind == 0, kind == 1, kind == 2], [up, side, twin], hook)
    gap = _hash(row, np.floor((cell + 97) / 4) * 4 - 97, seed + 5)  # one free cell in every four, moved about per row
    free = ((cell + 97) % 4) == np.floor(gap * 4)
    closed = c.es.max() > c.width * 0.6  # a tube has no side edges, so no line ends
    ends = True if closed else c.x < c.width * (0.5 - 0.42 * _hash(row, 3.0, seed + 11) * (_hash(row, 9.0, seed) > 0.35))
    on = (row >= empty) & (row < rows) & (c.et > top) & ((row + 1) * high + margin < c.height - top + 0.02) & ~free & ends & (closed | (c.es > margin))
    sheet = (y < rows * high + 0.03) & (c.eb > margin * 0.8) & (c.et > top) & (closed | (c.es > margin * 0.8))
    return smooth(0.06, -0.03, shape) * on, smooth(0.09, 0.04, np.minimum(y / high - row, row + 1 - y / high)) * sheet


def names_rows(c, empty=0, seed=1, high=0.20, margin=0.075, top=0.075, **lay):
    """Studs of relief: names cut into the plate, and a ruled line under every row; the lowest `empty` rows are ruled only."""
    letters, rules = _written(c, high, empty, seed, margin, top, **lay)
    return -0.014 * letters - 0.007 * rules


def names_ink(c, empty=0, seed=1, high=0.20, margin=0.075, top=0.075, ink=1.0, **lay):
    """The same rows as paint layers: pale letters, dark rules. Use inside layers=lambda c, h: [...] + names_ink(c, ...)."""
    letters, rules = _written(c, high, empty, seed, margin, top, **lay)
    worn = 0.85 + 0.15 * smooth(0.35, 0.55, noise(c.x, c.y, 0.5, seed + 3))  # chalk rubbed thin here and there
    return [(0.7 * rules, RULE), (ink * letters * worn, LETTER)]


def tablet(empty=0, seed=1, high=0.20, margin=0.075, top=0.075, rough=0.012, sides="btlr", **lay):
    """dict(relief=, layers=) for any plate: split slate with a chamfered edge, its names, its empty rows."""
    kw = dict(empty=empty, seed=seed, high=high, margin=margin, top=top, **lay)

    def relief(c):
        edge = np.min([d for k, d in (("b", c.eb), ("t", c.et), ("l", c.es)) if k in sides] or [np.full_like(c.x, 9.0)], axis=0)
        flake = np.floor(noise(c.x, c.y, 0.9, seed + 20) * 4) / 4  # slate splits in thin steps
        return rough * flake - 0.020 * smooth(0.030, 0.0, edge) + names_rows(c, **kw)
    return dict(relief=relief, layers=lambda c, h: names_ink(c, **kw))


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
