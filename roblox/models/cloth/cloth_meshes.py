"""Builds the flowing cloth meshes (cape, coat skirt): a skinned sheet with one bone per simulated point.

Purpose: the meshes ClothWear attaches and ClothSim moves. Dependencies: bpy, numpy, Pillow.
Usage: python cloth_meshes.py <out-dir>   -> <Kind>.fbx (+ embedded colour map), ClothShapeData.lua, preview.png
Space: Blender, around the centre of the body part the cloth hangs from; front is -Y, up is +Z, 1 unit = 1 stud.
Studio reads Blender (x, y, z) as (-x, z, y); ClothShapeData is written in Studio's space.
Bones are named C<column>_<row>; row 1 is the pinned edge. No bone has a parent: the solver places each one.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

STUDIO_SCALE = 0.01  # Studio reads one FBX unit as 100 studs
FINE = 2  # mesh quads per bone cell, each way
MAP = (256, 512)


def cape_points():
    """Five columns across the shoulders, seven rows down to the knee, flaring and falling a little backward."""
    cols, rows, top, step = 5, 7, 0.70, 0.56
    grid = []
    for row in range(rows):
        t = row / (rows - 1)
        half = 0.84 * (1 + 0.28 * t)
        grid.append([(half * (2 * col / (cols - 1) - 1), 0.60 + 0.16 * t + 0.05 * math.cos(math.pi * (col / (cols - 1) - 0.5)) , top - step * row)
                     for col in range(cols)])
    return grid


def folded_cape_points():
    """A knight's cape: the cape's grid drawn in between two shoulder clasps, its hem cut round (the corners ride higher)."""
    cols, rows, top, step = 5, 7, 0.70, 0.56
    grid = []
    for row in range(rows):
        t = row / (rows - 1)
        half = 0.66 * (1 + 0.36 * t)
        line = []
        for col in range(cols):
            s = 2 * col / (cols - 1) - 1
            line.append((half * s, 0.575 + 0.36 * t, top - step * row + 0.34 * s * s * t ** 3 - 0.05 * (1 - s * s) * (1 - t)))
        grid.append(line)
    return grid


def torn_cape_points():
    """The same cape grown long and wide: it trails to the heels in strips."""
    return [[(x * 1.10, y + 0.02, z - 0.05 * row) for x, y, z in line] for row, line in enumerate(folded_cape_points())]


def skirt_points():
    """Nine columns round the hips, open at the front, five rows down to the shin."""
    cols, rows, top, step = 9, 5, 0.05, 0.56
    grid = []
    for row in range(rows):
        t = row / (rows - 1)
        half_w, half_d = 1.06 * (1 + 0.26 * t), 0.60 * (1 + 0.40 * t)  # flares like a greatcoat, most to the back
        ring = []
        for col in range(cols):
            # from just right of the front centre, round the back, to just left of it
            angle = math.radians(-90 + 12 + (360 - 24) * col / (cols - 1))
            c, s = math.cos(angle), math.sin(angle)
            power = 0.45  # a squared-off ring, to follow a block body
            ring.append((half_w * math.copysign(abs(c) ** power, c), half_d * math.copysign(abs(s) ** power, s), top - step * row))
        grid.append(ring)
    return grid


SKIRT_POWER = 0.45  # how square the ring round the hips is

# Hunters' coat skirts (hide sets): one thick hide from the front opening right round the back, where one tail laps over
# the other. The lap is modelled on a closed sheet: loose panels (until Dec 22) flew apart in a sprint and bent like claws.
HUNT_ANGLES = (-78, -45, 0, 45, 80, 90, 100, 135, 180, 225, 258)  # degrees round the hips, about evenly spaced on the squared ring; 0 = right side, 90 = back


def hunt_skirt_points(rows, step):
    """A hunting coat's skirt, pinned round the hips."""
    def points():
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            half_w, half_d = 1.06 * (1 + 0.30 * t), 0.60 * (1 + 0.6 * t)  # an A-line: it flares from the belt
            power = SKIRT_POWER + 0.17 * t  # the hem is cut rounder than the hips
            ring = []
            for deg in HUNT_ANGLES:
                c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
                ring.append((half_w * math.copysign(abs(c) ** power, c), half_d * math.copysign(abs(s) ** power, s), 0.13 - (step + 0.08 / (rows - 1)) * row))  # the pinned edge sits up under the belt
            grid.append(ring)
        return grid
    return points


# Arming coat skirts (ore armours, Dec 22): open over the shins so the plates show, one half lapped over the other behind.
COAT_ANGLES = (-50, -20, 8, 36, 63, 90, 117, 144, 172, 200, 230)


def coat_skirt_points(rows, step, flare=0.32):
    """An arming coat's skirt. Its pinned edge sits up under the belt and it stays close to the hips under the waist plates,
    then opens: step and rows still set where the hem falls."""
    top, hem = 0.22, 0.02 - step * (rows - 1)

    def points():
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            wide = t ** 1.6
            half_w, half_d = 0.985 * (1 + (flare + 0.045) * wide), 0.560 * (1 + (flare + 0.01) * 1.8 * wide)
            ring = []
            for deg in COAT_ANGLES:
                c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
                ring.append((half_w * math.copysign(abs(c) ** SKIRT_POWER, c), half_d * math.copysign(abs(s) ** SKIRT_POWER, s), top + (hem - top) * t))
            grid.append(ring)
        return grid
    return points


# The second cuts (Dec 22): skirts whose hem runs from short in front to long behind, open in front, one half lapped over the other behind.
GOWN_ANGLES = (-86, -56, -18, 18, 54, 90, 126, 162, 198, 236, 266)


def gown_points(rows, front, back, flare=0.40, power=1.3, bell=1.0):
    """front, back = length of the hem at the front opening and behind; power bends the hem between them;
    bell above 1 keeps the skirt close to the knee and opens it below."""
    def points():
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            half_w, half_d = 1.03 * (1 + flare * t ** bell), 0.575 * (1 + flare * 1.9 * t ** bell)
            ring = []
            for deg in GOWN_ANGLES:
                long = front + (back - front) * ((math.sin(math.radians(deg)) + 1) / 2) ** power
                c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
                ring.append((half_w * math.copysign(abs(c) ** SKIRT_POWER, c), half_d * math.copysign(abs(s) ** SKIRT_POWER, s), 0.02 - long * t))
            grid.append(ring)
        return grid
    return points


def lady_points(angles, rows, front, back, wide, train, out=0.0, power=1.3):
    """A full gown: it swings out from a drawn-in waist and runs into a train."""
    def points():
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            ring = []
            for k, deg in enumerate(angles):
                c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
                long = front + (back - front) * ((s + 1) / 2) ** power
                half_w, half_d = (1.0 + out) * (1 + wide * t ** 0.9), (0.56 + out) * (1 + wide * 1.7 * t ** 0.9 + train * t ** 1.3 * max(s, 0.0))
                square = SKIRT_POWER + 0.30 * t  # square at the hips, a round hem
                y = half_d * math.copysign(abs(s) ** square, s)
                ring.append((half_w * math.copysign(abs(c) ** square, c), y, 0.13 - (long + 0.07) * t))
            grid.append(ring)
        return grid
    return points


LADY_ANGLES = (-74, -48, -20, 8, 36, 63, 90, 117, 144, 172, 200, 228, 254)
LADY_OVER_ANGLES = (-40, -16, 8, 36, 63, 90, 117, 144, 172, 196, 220)
LADY_UNDER = (1.94, 2.12, 0.52, 0.62)  # front, back, wide, train
# Two layers sewn into one cloth: one simulation, one mesh, and the upper layer can never sink through the lower one.
LAYERED = {"LadyGown": (("LadyUnder", "#C4D0EA"), ("LadyOver", "#4E6CB8"))}  # each layer with its own dye, so the cloth is worn untinted
LAYERS = {"LadyUnder": lady_points(LADY_ANGLES, 6, *LADY_UNDER), "LadyOver": lady_points(LADY_OVER_ANGLES, 6, 0.95, 1.84, 0.62, 0.58, 0.055, 1.6)}


def coat_tail_points():
    """Two long tails behind, from hip to hip, closing over the seat and parting toward the ends."""
    grid = []
    for row in range(5):
        t = row / 4
        ring = []
        for k, deg in enumerate((8, 34, 62, 90, 90, 118, 146, 172)):
            side = 1 if k < 4 else -1
            c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
            x, y = 1.03 * (1 + 0.10 * t) * math.copysign(abs(c) ** SKIRT_POWER, c), 0.58 * (1 + 0.55 * t) * s ** SKIRT_POWER
            if deg == 90:
                x, y = side * 0.20 * max(0.0, t - 0.25), y + (0.04 if side > 0 else 0.0)
            long = 1.05 + 1.05 * s ** 1.5
            ring.append((x, y, 0.02 - long * t))
        grid.append(ring)
    return grid


def arm_cloak_points():
    """The cloth over the left arm: pinned under the shoulder cap from the chest round to the back, cut short in front
    so the forearm can swing. Around the middle of the upper arm; its outer side is +X (the wearer's left)."""
    grid = []
    for row in range(4):
        t = row / 3
        ring = []
        for deg in np.linspace(-36, 220, 7):
            a = math.radians(float(deg))
            half = (0.52, 0.665, 0.82, 0.87)[row]  # pinned inside the cap's rim, clear of the elbow plate below it
            k = half * (abs(math.sin(a)) ** 3.4 + abs(math.cos(a)) ** 3.4) ** (-1 / 3.4)
            fall = 1.46 - 0.44 * max(0.0, min(1.0, (62 - deg) / 90)) - 0.10 * max(0.0, (deg - 150) / 70)
            ring.append((k * math.sin(a), -k * math.cos(a), 0.34 - fall * t))
        grid.append(ring)
    return grid


def folded_tabard_points():
    """A surcoat's front panel, hanging clear of the thigh plates."""
    return [[(0.40 * (1 + 0.22 * r / 4) * (c - 1), -(0.71 + 0.12 * r / 4), 0.05 - 0.31 * r) for c in range(3)] for r in range(5)]


def panel_points(cols, rows, width, length, flare=0.0):
    """A flat hanging panel with its pinned edge at the origin: for cloths hung on anything (saddles, banners)."""
    def points():
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            half = width / 2 * (1 + flare * t)
            grid.append([(half * (2 * col / (cols - 1) - 1), 0.04 * t, -length * t) for col in range(cols)])
        return grid
    return points


def tabard_points(side):
    """An armour tabard or loin panel pinned along the belt of the LowerTorso (front: side -1, back: side 1),
    three columns across, five rows down to the knee, flaring a little and falling clear of the legs."""
    def points():
        cols, rows, top, step = 3, 5, 0.12, 0.42
        grid = []
        for row in range(rows):
            t = row / (rows - 1)
            half = 0.42 * (1 + 0.12 * t)
            cols_x = [half * (2 * col / (cols - 1) - 1) for col in range(cols)]
            if side > 0:
                cols_x.reverse()  # the first column is on the cloth's left as seen from outside
            grid.append([(x, side * (0.56 + 0.08 * t), top - step * row) for x in cols_x])
        return grid
    return points


# name -> grid builder. Cape, CoatSkirt and the tabards are worn by people; the panels are placed by the caller (ClothWear.attachTo).
KINDS = {"Cape": cape_points, "FoldedCape": folded_cape_points, "CoatSkirt": skirt_points, "Tabard": tabard_points(-1), "BackTabard": tabard_points(1),
         "SaddleDrape": panel_points(4, 4, 1.8, 1.5, 0.08), "Pennant": panel_points(3, 5, 0.7, 2.2),
         "SplitSkirtKnee": hunt_skirt_points(4, 0.5), "SplitSkirt": hunt_skirt_points(5, 0.50), "SplitSkirtLong": hunt_skirt_points(6, 0.40),
         "FoldedTabard": folded_tabard_points, "ArmingSkirt": coat_skirt_points(4, 0.52), **{kind: coat_skirt_points(4, 0.52) for kind in ("ArmingSkirtVine", "ArmingSkirtStep", "ArmingSkirtLace", "ArmingSkirtPleat")}, "ArmingSkirtLong": coat_skirt_points(5, 0.50),
         "ArmCloak": arm_cloak_points, "ArmCloakTorn": arm_cloak_points, "ArmCloakGilt": arm_cloak_points,
         "GownSkirt": gown_points(5, 1.98, 2.24), "SweptSkirt": gown_points(5, 0.95, 2.24, 0.46), "FinTrain": gown_points(6, 1.86, 2.22, 0.52, 1.8, 1.9), "CoatTails": coat_tail_points, "LadyGown": lady_points(LADY_ANGLES, 6, *LADY_UNDER), "TornCape": torn_cape_points, "ArmingSkirtCoins": coat_skirt_points(5, 0.50)}
# Soft folds modelled into the sheet: (number, depth at the clasps, depth at the hem). They ride on the same few bones, so they cost nothing to simulate.
FOLDS = {"FoldedCape": (4, 0.035, 0.17), "ArmingSkirt": (10, 0.0, 0.13), "ArmingSkirtVine": (10, 0.0, 0.13), "ArmingSkirtStep": (10, 0.0, 0.13), "ArmingSkirtLace": (10, 0.0, 0.13), "ArmingSkirtPleat": (10, 0.0, 0.13), "ArmingSkirtLong": (10, 0.0, 0.16), "FoldedTabard": (3, 0.05, 0.11),
         "ArmCloak": (6, 0.0, 0.21), "ArmCloakTorn": (6, 0.0, 0.21), "ArmCloakGilt": (6, 0.0, 0.21),
         "TornCape": (5, 0.035, 0.20), "GownSkirt": (14, 0.02, 0.17), "SweptSkirt": (14, 0.02, 0.17), "FinTrain": (14, 0.02, 0.17), "CoatTails": (6, 0.015, 0.09), "LadyUnder": (17, 0.01, 0.17), "LadyOver": (11, 0.01, 0.16), "ArmingSkirtCoins": (10, 0.0, 0.16),
         "SplitSkirtKnee": (8, 0.02, 0.12), "SplitSkirt": (8, 0.02, 0.14), "SplitSkirtLong": (8, 0.02, 0.15)}
HEMMED = {"ArmingSkirtVine", "ArmingSkirtStep", "ArmingSkirtLace", "ArmingSkirtPleat"}  # arming skirts with a worked hem 84 px high
QUILTED = {"ArmingSkirt", "ArmingSkirtVine", "ArmingSkirtStep", "ArmingSkirtLace"}  # stitched lozenges in the map
WORN = {"ArmingSkirtLong", "ArmCloakTorn", "TornCape"}  # a frayed, uneven hem
FINE_ACROSS = {"FoldedCape": 4, "ArmingSkirt": 4, "ArmingSkirtVine": 4, "ArmingSkirtStep": 4, "ArmingSkirtLace": 4, "ArmingSkirtPleat": 4, "ArmingSkirtLong": 4, "FoldedTabard": 6, "ArmCloak": 6, "ArmCloakTorn": 6, "ArmCloakGilt": 6, "TornCape": 6, "GownSkirt": 5, "SweptSkirt": 5, "FinTrain": 5, "CoatTails": 5, "LadyUnder": 5, "LadyOver": 5, "ArmingSkirtCoins": 4, "SplitSkirtKnee": 4, "SplitSkirt": 4, "SplitSkirtLong": 4}  # quads per bone cell across, where folds need them
GOWNS = {"GownSkirt", "SweptSkirt", "FinTrain"}  # lapped behind like the hunting coats, but of thin cloth
COATS = {"CoatSkirt", "SplitSkirtKnee", "SplitSkirt", "SplitSkirtLong"}
HIDE_EDGE = 0.075  # studs: how thick the hide of a hunting coat looks along its edges


def embroider(d, w, h, field, thread, sides, sprigs=True):
    """Silver thread on darker satin: a border of leaning leaves along the hem (and the open front edges), sprigs above it."""
    d.rectangle([0, 0 if sprigs else h - 84, w, h], fill=field)
    dim = tuple(int(k * 0.72 + f * 0.28) for k, f in zip(thread, field))
    def leaf(x, y, lean, rx, ry, tone):
        pts = [(x + math.cos(a) * rx * math.cos(lean) - math.sin(a) * ry * math.sin(lean) * 0.5, y + math.cos(a) * rx * math.sin(lean) + math.sin(a) * ry * math.cos(lean)) for a in np.linspace(0, 2 * math.pi, 12)]
        d.polygon(pts, fill=tone)
    for y, k in ((h - 8, 5), (h - 74, 3)):
        d.line([0, y, w, y], fill=thread, width=k)
    step = w / 22
    for i in range(23):
        x = i * step
        d.line([(x + step * t, h - 41 + 11 * math.sin(2 * math.pi * t)) for t in np.linspace(0, 1, 9)], fill=thread, width=3)
        leaf(x + step * 0.25, h - 54, 0.9, 4, 9, thread)
        leaf(x + step * 0.75, h - 28, 0.9, 4, 9, thread)
    for row in range(3 if sprigs else 0):
        for i in range(11):
            x, y = (i + 0.5 * (row % 2)) * w / 11 + 6, h - 104 - row * 46
            d.line([x, y + 12, x, y - 10], fill=dim, width=2)
            leaf(x, y - 12, 0, 2.5, 7, dim)
            leaf(x - 5, y - 1, 0, 2.5, 5, dim)
            leaf(x + 5, y - 1, 0, 2.5, 5, dim)
    if sides:
        for x in (0, w - 11):
            d.rectangle([x, 0, x + 11, h], fill=thread)
            for y in range(6, h, 20):
                d.ellipse([x + 3, y, x + 8, y + 9], fill=field)


def stepped_hem(d, w, h, field, thread):
    """The clan band of the dwarves in thick thread: a square line that climbs and falls in steps, a lozenge in every bend."""
    d.rectangle([0, h - 84, w, h], fill=field)
    for y, k in ((h - 6, 6), (h - 80, 5)):
        d.line([0, y, w, y], fill=thread, width=k)
    step, tall = w / 16, 27
    path = [(0, -1), (0.12, -1), (0.12, -0.33), (0.25, -0.33), (0.25, 0.33), (0.38, 0.33), (0.38, 1), (0.62, 1), (0.62, 0.33), (0.75, 0.33), (0.75, -0.33), (0.88, -0.33), (0.88, -1), (1, -1)]
    for i in range(16):
        d.line([((i + x) * step, h - 43 - y * tall * 0.8) for x, y in path], fill=thread, width=6)
        for x, y in ((i + 0.5, h - 32), (i + 1.0, h - 54)):
            d.polygon([(x * step - 6, y), (x * step, y - 9), (x * step + 6, y), (x * step, y + 9)], fill=thread)


def window_hem(d, w, h, field, thread):
    """A row of pointed windows with a ring in each head, as on the platinum helm."""
    d.rectangle([0, h - 84, w, h], fill=field)
    for y, k in ((h - 6, 6), (h - 80, 4)):
        d.line([0, y, w, y], fill=thread, width=k)
    step = w / 26
    for i in range(26):
        x, half = (i + 0.5) * step, step * 0.40
        head = [(x - half + half * t, h - 42 - 28 * math.sin(t * math.pi / 2)) for t in np.linspace(0, 1, 7)]
        d.line([(x - half, h - 9)] + head + [(2 * x - a, b) for a, b in head[::-1]] + [(x + half, h - 9)], fill=thread, width=3)
        d.ellipse([x - 6, h - 55, x + 6, h - 41], outline=thread, width=3)
        d.line([x, h - 40, x, h - 9], fill=thread, width=3)


def sun_hem(d, w, h, field, thread):
    """Pressed pleats, each lying over the next, and a hem of half suns."""
    count = 44
    for i in range(count):
        x0, x1 = i * w / count, (i + 1) * w / count
        for k in range(8):
            shade = 190 + 8 * k
            d.rectangle([x0 + (x1 - x0) * k / 8, 18, x0 + (x1 - x0) * (k + 1) / 8, h], fill=(shade, shade - 3, shade - 8))
        d.line([x0, 18, x0, h], fill=(104, 96, 84), width=3)
    d.rectangle([0, h - 84, w, h], fill=field)
    for y, k in ((h - 6, 6), (h - 80, 5)):
        d.line([0, y, w, y], fill=thread, width=k)
    step = w / 16
    for i in range(16):
        x = (i + 0.5) * step
        d.pieslice([x - 11, h - 24, x + 11, h - 2], 180, 360, fill=thread)
        for a in np.linspace(12, 168, 9):
            q = math.radians(a)
            d.line([x + 15 * math.cos(q), h - 13 - 17 * math.sin(q), x + 27 * math.cos(q), h - 13 - 50 * math.sin(q)], fill=thread, width=4)


def paint_map(path: Path, hem: bool = True, coat: bool = False, kind: str = "") -> None:
    """Pale worn cloth, to be tinted in game: long folds, a darker hem, dirt low down."""
    if kind in LAYERED:  # the layers' maps under each other, each dyed
        maps = []
        for layer, dye in LAYERED[kind]:
            paint_map(path, kind=layer)
            tint = np.array([int(dye[k:k + 2], 16) for k in (1, 3, 5)]) / 255
            maps.append(np.asarray(Image.open(path)).astype(float) * tint)
        Image.fromarray(np.concatenate(maps).astype(np.uint8)).save(path)
        return
    w, h = (1024, 512) if kind in HEMMED | {"ArmingSkirtCoins", "LadyUnder", "LadyOver"} else (512, 512) if kind.startswith("SplitSkirt") else MAP  # coins and embroidery need the pixels
    rng = np.random.default_rng(5)

    def noise(cx, cy):
        grid = rng.random((h // cy + 2, w // cx + 2)) * 255
        return np.asarray(Image.fromarray(grid.astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 127.5 - 1

    image = Image.new("RGB", (w, h), (222, 218, 210))
    d = ImageDraw.Draw(image)
    if hem:
        d.rectangle([0, h - 34, w, h], fill=(176, 171, 162))
        d.line([0, h - 34, w, h - 34], fill=(84, 78, 72), width=3)
        d.line([(x, h - 20 + (5 if (x // 10) % 2 else 0)) for x in range(0, w + 10, 10)], fill=(84, 78, 72), width=2)
    if kind == "ArmCloak":  # a pale woven border over darker cloth
        d.rectangle([0, 0, w, h], fill=(112, 112, 112))
        d.rectangle([0, h - 78, w, h - 20], fill=(255, 250, 226))
        for y in (h - 78, h - 20):
            d.line([0, y, w, y], fill=(48, 45, 42), width=5)
        d.line([(x, h - 62 + (26 if (x // 16) % 2 else 0)) for x in range(0, w + 16, 16)], fill=(92, 90, 88), width=7)
    if kind == "ArmCloakGilt":  # two colours one tint cannot give: midnight blue with a gold hem (worn untinted)
        d.rectangle([0, 0, w, h], fill=(52, 72, 122))
        d.rectangle([0, h - 62, w, h - 20], fill=(226, 174, 82))
        for y in (h - 62, h - 41, h - 20):
            d.line([0, y, w, y], fill=(96, 62, 24), width=4)
    else:
        d.rectangle([0, 0, w, 18], fill=(170, 165, 156))
        d.line([0, 18, w, 18], fill=(84, 78, 72), width=3)
    if kind == "LadyUnder":
        embroider(d, w, h, (196, 197, 200), (255, 255, 255), True)
    if kind == "LadyOver":
        embroider(d, w, h, (128, 130, 136), (255, 255, 255), True)
    if kind == "ArmingSkirtVine":  # the quilted skirt with the same embroidered hem as the lady's gown
        embroider(d, w, h, (128, 130, 136), (255, 255, 255), False, sprigs=False)
    if kind == "ArmingSkirtStep":
        d.rectangle([0, 0, w, h], fill=(150, 147, 142))  # darker cloth under a paler dye, so the thread can shine
        stepped_hem(d, w, h, (66, 60, 54), (255, 240, 190))
    if kind == "ArmingSkirtLace":
        d.rectangle([0, 0, w, h], fill=(140, 136, 140))
        window_hem(d, w, h, (74, 66, 76), (255, 255, 255))
    if kind == "ArmingSkirtPleat":
        sun_hem(d, w, h, (150, 136, 116), (255, 246, 222))
    if coat and kind != "CoatSkirt":  # a hunting coat: a broad strip of darker hide bound round every edge, stitched twice
        d.rectangle([0, 0, w, h], fill=(214, 210, 202))
        side, foot = 30, 58
        binding, thread, gap = (150, 143, 133), (232, 226, 212), (70, 64, 58)
        d.rectangle([0, h - foot, w, h], fill=binding)
        for x0, x1 in ((0, side), (w - side, w), (w // 2 - side, w // 2 + side)):
            d.rectangle([x0, 0, x1, h], fill=binding)
        for x in (side, w // 2 - side, w // 2 + side, w - side):
            d.line([x, 0, x, h - foot], fill=gap, width=4)
        for a, b in ((side, w // 2 - side), (w // 2 + side, w - side)):
            d.line([a, h - foot, b, h - foot], fill=gap, width=4)
            for x in range(a + 6, b - 6, 16):
                d.line([x, h - foot + 10, x + 9, h - foot + 10], fill=thread, width=3)
        for x in (side - 8, w // 2 - side + 8, w // 2 + side - 8, w - side + 8):
            for y in range(10, h - foot, 22):
                d.line([x, y, x, y + 12], fill=thread, width=2)
        for u in (0.25, 0.75):  # the side seams
            x = int(w * u)
            d.line([x, 0, x, h - foot], fill=gap, width=3)
            for y in range(6, h - foot, 22):
                d.line([x + 7, y, x + 7, y + 12], fill=thread, width=1)
    elif coat:
        # u runs from the right front edge, round the back, to the left front edge
        seam, facing = (150, 144, 136), (206, 201, 192)
        band = int(w * 0.07)
        for x0, x1, stitch in ((0, band, band), (w - band, w, w - band)):
            d.rectangle([x0, 18, x1, h], fill=facing)
            d.line([stitch, 18, stitch, h], fill=seam, width=3)
        for u in (0.25, 0.75):  # side seams with a line of top stitching
            x = int(w * u)
            d.line([x, 18, x, h], fill=seam, width=3)
            d.line([(x + 7, y) for y in range(24, h, 8)][::1], fill=(150, 144, 136), width=1)
        centre = w // 2  # the riding vent up the back
        d.polygon([(centre - 2, int(h * 0.38)), (centre + 2, int(h * 0.38)), (centre + 9, h), (centre - 9, h)], fill=(58, 54, 50))
        d.line([centre - 12, int(h * 0.38), centre + 12, int(h * 0.38)], fill=seam, width=3)
        d.rectangle([0, 0, w, 20], fill=(222, 218, 210))  # it hangs straight out of the coat: no line at the waist
    if kind == "ArmingSkirtCoins":  # sand cloth (worn untinted), its hem heavy with the road's coins
        d.rectangle([0, 0, w, h], fill=(166, 138, 94))
        for row, (y, r) in enumerate(((h - 34, 27), (h - 92, 21), (h - 140, 15))):
            count = (26, 26, 13)[row]
            for i in range(count):
                x = (i + 0.5 + 0.5 * (row % 2)) * w / count
                tone = ((226, 176, 78), (206, 152, 60), (188, 186, 176))[(i * 5 + row) % 3]
                rx = r * 0.64  # the map is wider on the cloth than it is high
                d.ellipse([x - rx, y - r, x + rx, y + r], fill=(74, 50, 26))
                d.ellipse([x - rx * 0.88, y - r * 0.88, x + rx * 0.88, y + r * 0.88], fill=tone)
                d.ellipse([x - rx * 0.60, y - r * 0.60, x + rx * 0.60, y + r * 0.60], outline=tuple(int(k * 0.62) for k in tone), width=3)
                d.line([x, y - r * 0.4, x, y + r * 0.4], fill=tuple(int(k * 0.62) for k in tone), width=3)
    rgb = np.asarray(image.filter(ImageFilter.GaussianBlur(1.2))).astype(float)
    v = np.linspace(0, 1, h)[:, None]
    crest = np.clip(1 - np.abs(noise(12, 400)) * 3, 0, 1) ** 2
    drawn = 0.0 if coat or kind == "FoldedTabard" else 0.25 if kind in FOLDS else 1.0  # modelled folds need no drawn ones, and on a flat leather skirt they read as wood grain
    shade = 1 + drawn * (0.12 * crest - 0.22 * np.roll(crest, 4, axis=1))
    shade *= 1 + 0.07 * drawn * noise(30, 24)
    shade *= 1 - (0.06 if coat else 0.09 if kind in FOLDS else 0.24) * np.clip(noise(20, 16) + 0.2, 0, 1) * np.clip((v - 0.5) * 2.2, 0, 1)
    yy, xx = np.mgrid[0:h, 0:w]
    if kind in QUILTED:
        hem_top = h - (84 if kind in HEMMED else 36)
        # the same padded diamonds as armour_smith.quilt: about 0.34 studs, a soft lit middle, a dark stitch line
        across, down = xx / w * 20, yy / h * 4.5
        a, b = np.abs((across + down) % 1 - 0.5) * 2, np.abs((across - down) % 1 - 0.5) * 2
        puff = (1 - a ** 2.4) * (1 - b ** 2.4)
        shade *= np.where(yy > hem_top, 1, 0.80 + 0.32 * puff) * np.where(yy > hem_top, 1, 1 - 0.55 * np.clip((np.maximum(a, b) - 0.88) / 0.05, 0, 1))
    if kind in FOLDS:  # the valleys lie in shade
        wave = np.array([[fold(kind, x / w, y / h)[0] for x in range(w)] for y in range(0, h, 8)]).repeat(8, 0)[:h]
        deep = 0.62 if kind.startswith("ArmCloak") else 0.34
        shade = shade * (1.06 - deep + deep * wave)
    if kind == "TornCape":  # pale like ash at the shoulders, burnt at the torn end, embers long out
        shade *= 1.10 - 0.62 * np.clip((v - 0.35) / 0.65, 0, 1) ** 1.2 * (0.8 + 0.35 * noise(26, 60))
    shade *= 0.95 + 0.03 * np.sin(xx * np.pi / 1.5) * np.sin(yy * np.pi / 1.5) + 0.02 * rng.standard_normal((h, w))
    Image.fromarray(np.clip(rgb * shade[..., None], 0, 255).astype(np.uint8)).save(path)


def lerp(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def fold(kind: str, u: float, v: float) -> tuple[float, float]:
    """Share 0..1 of the fold's height at (u, v) and that height in studs."""
    count, top, hem = FOLDS[kind]
    wave = 0.5 - 0.5 * math.cos(2 * math.pi * (count * u + 0.10 * math.sin(math.pi * u) * v))
    return wave, top + (hem - top) * v ** (1.4 if kind.startswith("ArmingSkirt") else 0.8)  # flat under the waist plates


def sheet(kind: str) -> dict:
    """The skin of a cloth: verts, uvs, faces and each vertex's bone weights, from its bone grid."""
    if kind in LAYERED:
        return sewn(kind)
    grid = (KINDS.get(kind) or LAYERS[kind])()
    across = FINE_ACROSS.get(kind, FINE)
    rows, cols = len(grid), len(grid[0])
    fine_rows, fine_cols = (rows - 1) * FINE + 1, (cols - 1) * across + 1
    gaps = [math.dist(grid[-1][c], grid[-1][c + 1]) for c in range(cols - 1)]
    split = {c for c in range(cols - 1) if math.dist(grid[0][c], grid[0][c + 1]) < 1e-6}  # a split: no cloth in this cell
    reach = [0.0]
    for c in range(cols - 1):
        reach.append(reach[-1] + gaps[c])
    verts, uvs, weights = [], [], []
    for fr in range(fine_rows):
        r0, tr = min(fr // FINE, rows - 2), None
        tr = (fr - r0 * FINE) / FINE
        for fc in range(fine_cols):
            c0 = min(fc // across, cols - 2)
            tc = (fc - c0 * across) / across
            top, bottom = lerp(grid[r0][c0], grid[r0][c0 + 1], tc), lerp(grid[r0 + 1][c0], grid[r0 + 1][c0 + 1], tc)
            point = lerp(top, bottom, tr)
            if kind in FOLDS:
                share, height = fold(kind, fc / (fine_cols - 1), fr / (fine_rows - 1))
                out = (0.0, -1.0 if kind == "FoldedTabard" else 1.0)
                if kind in WORN and fr == fine_rows - 1:
                    point = (point[0], point[1], point[2] + 0.13 * abs(math.sin(fc * 2.3) * math.cos(fc * 0.9 + 1)))
                if kind == "TornCape" and fr >= fine_rows - 3:  # strips of every length: the last rows ride up between them
                    torn = 0.95 * (math.sin(fc * 12.9898) * 43758.5453 % 1) * (fc % 2)
                    point = (point[0], point[1], point[2] + torn * (fr - fine_rows + 4) / 3)
                if kind.startswith("ArmCloak"):  # folds stand off the arm
                    out = (point[0] / math.hypot(point[0], point[1]), point[1] / math.hypot(point[0], point[1]))
                if kind.startswith(("ArmingSkirt", "SplitSkirt")) or kind in ("GownSkirt", "SweptSkirt", "FinTrain", "CoatTails", "LadyUnder", "LadyOver"):  # folds stand off the squared ring round the hips
                    n = 2 / SKIRT_POWER
                    gx, gy = math.copysign(abs(point[0]) ** (n - 1), point[0]), math.copysign(abs(point[1] / 0.6) ** (n - 1) / 0.6, point[1])
                    out = (gx / math.hypot(gx, gy), gy / math.hypot(gx, gy))
                point = (point[0] + out[0] * share * height, point[1] + out[1] * share * height, point[2])
            verts.append(point)
            u = (reach[c0] + gaps[c0] * tc) / reach[-1] if split else fc / (fine_cols - 1)  # split skirts: u by the hem's length
            uvs.append((u, 1 - fr / (fine_rows - 1)))
            weights.append({(c0, r0): (1 - tc) * (1 - tr), (c0 + 1, r0): tc * (1 - tr), (c0, r0 + 1): (1 - tc) * tr, (c0 + 1, r0 + 1): tc * tr})
    faces = [(fr * fine_cols + fc, fr * fine_cols + fc + 1, (fr + 1) * fine_cols + fc + 1, (fr + 1) * fine_cols + fc)
             for fr in range(fine_rows - 1) for fc in range(fine_cols - 1) if min(fc // across, cols - 2) not in split]
    if kind.startswith("SplitSkirt") or kind in GOWNS:
        def add(source, away, u):
            x, y, z = verts[source]
            far = math.hypot(x, y)
            verts.append((x * (1 + away / far), y * (1 + away / far), z))
            uvs.append((u, uvs[source][1]))
            weights.append(dict(weights[source]))
            return len(verts) - 1
        if kind not in GOWNS:
            # the hide turns in along its edges, so it looks as thick as it is
            rim = [r * fine_cols for r in range(fine_rows)] + [(fine_rows - 1) * fine_cols + c for c in range(1, fine_cols)] + [r * fine_cols + fine_cols - 1 for r in range(fine_rows - 2, -1, -1)]
            under = [add(i, -HIDE_EDGE, uvs[i][0]) for i in rim]
            faces += [(rim[k + 1], rim[k], under[k], under[k + 1]) for k in range(len(rim) - 1)]
        # the right tail laps over the left one down the middle of the back, and stands off a little more toward the hem
        middle = fine_cols // 2
        flap = []
        for fr in range(fine_rows):
            row, off = fr * fine_cols, HIDE_EDGE * (0.6 + 0.9 * fr / (fine_rows - 1))
            flap.append([add(row + middle - 3, 0.004, 0.5 - 3 / (fine_cols - 1)), add(row + middle - 1, off * 0.8, 0.5 - 1.2 / (fine_cols - 1)), add(row + middle + 1, off, 0.5), add(row + middle + 1, 0.0, 0.5)])
        faces += [(a[k], a[k + 1], b[k + 1], b[k]) for a, b in zip(flap, flap[1:]) for k in range(3)]
        faces.append((flap[-1][0], flap[-1][1], flap[-1][2], flap[-1][3]))
    return {"grid": grid, "verts": verts, "uvs": uvs, "faces": faces, "weights": weights}


def sewn(kind: str) -> dict:
    """Several layers as one skin: every upper layer moves with the bones of the lowest one, found by angle and height."""
    names = [name for name, _ in LAYERED[kind]]
    whole = sheet(names[0])
    whole["uvs"] = [(u, 1 - (1 - v) / len(names)) for u, v in whole["uvs"]]
    grid = np.array(whole["grid"])
    rows, cols = grid.shape[:2]
    turn = lambda p: (math.degrees(math.atan2(p[1], p[0])) + 90) % 360 - 90  # -90 to 270, the open front at the ends
    around = [[turn(p) for p in ring] for ring in grid]
    for n, name in enumerate(names[1:], 1):
        layer = sheet(name)
        first = len(whole["verts"])
        for p in layer["verts"]:
            c = r = 0.0
            for _ in range(4):  # angle and height depend a little on each other
                k = min(int(r), rows - 2)
                t = r - k
                c = float(np.interp(turn(p), [a + (b - a) * t for a, b in zip(around[k], around[k + 1])], range(cols)))
                i = min(int(c), cols - 2)
                heights = grid[:, i, 2] + (grid[:, i + 1, 2] - grid[:, i, 2]) * (c - i)
                r = float(np.interp(-p[2], -heights, range(rows)))
            i, k = min(int(c), cols - 2), min(int(r), rows - 2)
            a, b = c - i, r - k
            whole["weights"].append({(i, k): (1 - a) * (1 - b), (i + 1, k): a * (1 - b), (i, k + 1): (1 - a) * b, (i + 1, k + 1): a * b})
        whole["verts"] += layer["verts"]
        whole["uvs"] += [(u, 1 - (n + 1 - v) / len(names)) for u, v in layer["uvs"]]
        whole["faces"] += [tuple(first + k for k in face) for face in layer["faces"]]
    return whole


def build(kind: str, out: Path) -> dict:
    skin = sheet(kind)
    grid, verts, uvs, faces, weights = (skin[k] for k in ("grid", "verts", "uvs", "faces", "weights"))
    rows, cols = len(grid), len(grid[0])
    mesh = bpy.data.meshes.new(kind)
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new()
    for poly in mesh.polygons:
        for loop in poly.loop_indices:
            layer.data[loop].uv = uvs[mesh.loops[loop].vertex_index]
        poly.use_smooth = True
    obj = bpy.data.objects.new(kind, mesh)
    bpy.context.scene.collection.objects.link(obj)

    map_path = out / f"{kind}_Color.png"
    paint_map(map_path, coat=kind in COATS, kind=kind)
    mat = bpy.data.materials.new(kind)
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(map_path))
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])  # wired straight in, or Studio drops the map
    bsdf.inputs["Roughness"].default_value = 0.9
    mesh.materials.append(mat)

    armature = bpy.data.armatures.new(kind + "Rig")
    rig = bpy.data.objects.new(kind + "Rig", armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for r in range(rows):
        for c in range(cols):
            bone = armature.edit_bones.new(f"C{c + 1}_{r + 1}")
            bone.head = grid[r][c]
            bone.tail = (grid[r][c][0], grid[r][c][1], grid[r][c][2] - 0.2)
    bpy.ops.object.mode_set(mode="OBJECT")
    for r in range(rows):
        for c in range(cols):
            group = obj.vertex_groups.new(name=f"C{c + 1}_{r + 1}")
            for index, share in enumerate(weights):
                if share.get((c, r), 0) > 1e-4:
                    group.add([index], share[(c, r)], "REPLACE")
    obj.parent = rig
    modifier = obj.modifiers.new("Armature", "ARMATURE")
    modifier.object = rig

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    rig.select_set(True)
    bpy.ops.export_scene.fbx(filepath=str(out / f"{kind}.fbx"), use_selection=True, add_leaf_bones=False, bake_anim=False,
                             path_mode="COPY", embed_textures=True, global_scale=STUDIO_SCALE, mesh_smooth_type="FACE")

    def studio(p):
        return (-p[0], p[2], p[1])

    # The seat: two pinned points as far apart as they come (a closed skirt's first and last nearly touch) and the slope of the first
    # column. ClothWear.pinFrame takes the same three bones, so a skirt that flares from its belt is not laid on tilted.
    pins = [np.array(studio(p)) for p in grid[0]]
    first = pins[0]
    far = max(range(cols), key=lambda c: (round(math.dist(first, pins[c]), 4), c))
    mid, across = (first + pins[far]) / 2, (pins[far] - first) / math.dist(first, pins[far])
    up = first - np.array(studio(grid[1][0]))
    up = up - across * up.dot(across)
    up = up / np.linalg.norm(up)
    span = math.dist(first, pins[-1])
    length = sum(math.dist(grid[r][0], grid[r + 1][0]) for r in range(rows - 1))
    return {"cols": cols, "rows": rows, "triangles": len(faces) * 2, "mid": mid, "across": across, "up": up, "far": far + 1, "object": obj, "width": span, "length": length}


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lines = ["--!strict", "-- ClothShapeData: where each cloth's pinned edge sits on its body part. GENERATED by roblox/models/cloth/cloth_meshes.py.",
             "-- Dependencies: none. Read by ClothWear to place a mesh whatever axes the importer gave it.",
             "-- Public API: [kind] = { PinMid = middle between the first pinned point and the farthest one (column Far), Across = unit vector to that one, Up = from the first column's second point to its pin } in the body part's space, in studs for a Human; Width and Length of the cloth at scale 1.",
             "", "return {"]
    for kind in KINDS:
        info = build(kind, out)
        print(kind, info["cols"], "x", info["rows"], "bones,", info["triangles"], "triangles")
        lines.append("\t%s = { PinMid = Vector3.new(%.4f, %.4f, %.4f), Across = Vector3.new(%.5f, %.5f, %.5f), Up = Vector3.new(%.5f, %.5f, %.5f), Far = %d, Columns = %d, Rows = %d, Width = %.3f, Length = %.3f },"
                     % (kind, *info["mid"], *info["across"], *info["up"], info["far"], info["cols"], info["rows"], info["width"], info["length"]))
    lines += ["}", ""]
    (out / "ClothShapeData.lua").write_text("\n".join(lines))


if __name__ == "__main__":
    import cloth_meshes  # the module by its name: the ladies' panels and petals add their kinds to that one
    import panel_cloths  # noqa: F401
    import petal_cloths  # noqa: F401
    cloth_meshes.main()
