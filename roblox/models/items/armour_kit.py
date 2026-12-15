"""Shared detail kit for the armour sets: the trim, fittings and devices that give a set the
Wall Paladin's level of finish (layered plates, gilt edges, rivets, seals, cells of light, conduits).

Purpose: one place for the small parts every set uses, so each set only says what it is made of.
Space: unit space around one body part, front -Y, up +Z (see forge.py); H = shell half width.
Dependencies: forge.py, armour_forged.py, armour_fantasy.py, armour_gothic.py.
Public API: hband, cross, seal, conduit, cell, rivets, buckle_belt, pouch, block, chamf, pauldron, plackart,
tassets, hood, HOOD_DROP, hooded.
"""
from __future__ import annotations

import math

import bpy

import forge
from armour_fantasy import wall
from armour_forged import GEM, R, band, dome, lame, rib, shell
from armour_gothic import H

PRAYER = "Vellum"
SEAL_WAX = "Cloth#8A1C1C"


def chamf(c=0.28):
    """A rectangle with cut corners: a faceted section."""
    return [(-1, -1 + c), (-1 + c, -1), (1 - c, -1), (1, -1 + c), (1, 1 - c), (1 - c, 1), (-1 + c, 1), (-1, 1 - c)]


def block(name, family, a, b, size_a, size_b=None, side=(1, 0, 0), c=0.28):
    """A faceted block from point a to point b; size = (half width, half depth) at each end."""
    return forge.sweep(name, family, chamf(c), [a, b], [size_a, size_b or size_a], side=side)


def hband(name, family, z, r, height=0.05, segments=20):
    """A round band for a helm (band() is squared to fit the blocky torso)."""
    return forge.lathe(name, family, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)], segments)


def cross(name, family, at, size, depth=0.02):
    """A raised cross facing front (-Y)."""
    x, y, z = at
    w = size * 0.18
    sec = [(-w, -depth / 2), (w, -depth / 2), (w, depth / 2), (-w, depth / 2)]
    return [forge.sweep(name + "V", family, sec, [(x, y, z - size), (x, y, z + size * 0.7)], [(1.4, 1), (1.4, 1)], side=(1, 0, 0)),
            forge.sweep(name + "H", family, [(-depth / 2, -w), (depth / 2, -w), (depth / 2, w), (-depth / 2, w)], [(x - size * 0.6, y, z + size * 0.15), (x + size * 0.6, y, z + size * 0.15)], side=(0, 1, 0))]


def seal(name, at, facing="front", strips=2, wax=SEAL_WAX, press="Gold"):
    """A wax seal with hanging strips (prayers, oaths, writs)."""
    x, y, z = at
    parts = [dome(name, wax, at, 0.06, facing, 0.025, 8), dome(name + "Press", press, (x, y - 0.02 if facing == "front" else y, z), 0.028, facing, 0.012, 6)]
    for i in range(strips):
        dx = (i - (strips - 1) / 2) * 0.04
        parts.append(forge.sweep(f"{name}Strip{i}", PRAYER, [(-0.016, -0.003), (0.016, -0.003), (0.016, 0.003), (-0.016, 0.003)],
                                 [(x + dx, y - 0.004, z - 0.04), (x + dx * 1.3, y - 0.002, z - 0.2 - 0.04 * i)], side=(1, 0, 0)))
    return parts


def conduit(name, points, radius=0.022, family="Brass"):
    """A pipe or cable along points."""
    ring = [(math.cos(a) * radius, math.sin(a) * radius) for a in (2 * math.pi * i / 6 for i in range(6))]
    flat = abs(points[-1][2] - points[0][2]) < 0.01
    return forge.sweep(name, family, ring, points, side=(0, 0, 1) if flat else (1, 0, 0))


def cell(name, at, height=0.16, radius=0.05, cage="Brass", rot=(0, 0, 0)):
    """A glass cell of light in a metal cage: the light is the tinted (Gem) mesh."""
    glass = forge.lathe(name, GEM, [(0, -height / 2), (radius, -height / 2 + 0.02), (radius, height / 2 - 0.02), (0, height / 2)], 8)
    foot = forge.lathe(name + "Foot", cage, [(radius + 0.012, -height / 2 - 0.01), (radius + 0.02, -height / 2), (radius + 0.02, -height / 2 + 0.02), (radius + 0.012, -height / 2 + 0.03)], 8)
    cap = forge.lathe(name + "Cap", cage, [(radius + 0.012, height / 2 - 0.03), (radius + 0.02, height / 2 - 0.02), (radius + 0.02, height / 2), (0, height / 2 + 0.02)], 8)
    bars = [forge.sweep(f"{name}Bar{i}", cage, [(-0.008, -0.008), (0.008, -0.008), (0.008, 0.008), (-0.008, 0.008)],
                        [(math.cos(a) * (radius + 0.008), math.sin(a) * (radius + 0.008), -height / 2), (math.cos(a) * (radius + 0.008), math.sin(a) * (radius + 0.008), height / 2)], side=(1, 0, 0))
            for i, a in enumerate(math.radians(45 + 90 * k) for k in range(4))]
    return [forge.place(o, at=at, rot=rot) for o in [glass, foot, cap] + bars]


def rivets(prefix, family, points, radius=0.022, facing="front"):
    return [dome(f"{prefix}{i}", family, p, radius, facing, 0.012, 6) for i, p in enumerate(points)]


def buckle_belt(prefix, leather, metal, z=-0.38, r=H + 0.015, height=0.09, front=None):
    """A belt with a square buckle on the front."""
    front = front if front is not None else -(r + 0.01)
    frame = forge.lathe(prefix + "Buckle", metal, [(0.05, -0.04), (0.075, -0.04), (0.075, 0.04), (0.05, 0.04)], 4, square=12)
    return [band(prefix, leather, z, r, height), forge.place(frame, at=(0, front, z), rot=(90, 0, 0))]


def pouch(name, family, at, size=(0.1, 0.05, 0.08), flap=None):
    """A small belt pouch with a flap."""
    x, y, z = at
    w, d, h = size
    return [block(name, family, (x, y, z - h), (x, y, z + h), (w, d), side=(1, 0, 0), c=0.25),
            block(name + "Flap", flap or family, (x, y - d - 0.004, z + h * 0.2), (x, y - d - 0.004, z + h * 1.05), (w * 1.02, 0.012), side=(1, 0, 0), c=0.2)]


def pauldron(prefix, family, trim, layers=3, top=0.64, drop=0.18, reach=0.11, trim_h=0.03):
    """A layered pauldron: a domed cap over `layers` lames, each edged with trim. Bigger reach = broader."""
    parts = [shell(prefix + "Cap", family, [(0.2, top), (0.46, top - 0.04), (H + reach - 0.02, top - 0.2), (H + reach, top - 0.36), (H + reach - 0.03, top - 0.4)]),
             band(prefix + "CapEdge", trim, top - 0.37, H + reach, trim_h)]
    z = top - 0.36
    for i in range(layers):
        r = H + reach - 0.02 - i * 0.012
        parts.append(lame(f"{prefix}Lame{i}", family, z, z - drop, r, r + 0.012))
        parts.append(band(f"{prefix}Edge{i}", trim, z - drop + 0.012, r + 0.014, trim_h * 0.8))
        z -= drop * 0.82
    return parts


def plackart(prefix, family, trim, front, z_top=0.3, z_bottom=-0.3, width=0.36):
    """A second plate over the stomach: flat with cut corners, a raised centre ridge and a trimmed top edge."""
    zc, hh = (z_top + z_bottom) / 2, (z_top - z_bottom) / 2
    plate = block(prefix, family, (0, front - 0.01, zc), (0, front - 0.035, zc), (width, hh), (width * 0.97, hh * 0.97), side=(1, 0, 0), c=0.22)
    return [plate,
            block(prefix + "Edge", trim, (-width * 0.86, front - 0.04, z_top - 0.01), (width * 0.86, front - 0.04, z_top - 0.01), (0.014, 0.012), side=(0, 0, 1)),
            block(prefix + "Ridge", family, (0, front - 0.045, z_bottom + 0.04), (0, front - 0.05, z_top - 0.04), (0.03, 0.012), side=(1, 0, 0))]


def tassets(prefix, family, trim, z_top=-0.42, rows=2, front=True, back=False, step=0.13):
    """Short hanging plates from the belt over the hips (plate, not cloth: cloth goes to the cloth system)."""
    parts = []
    for side_name, y_sign, on in (("F", -1, front), ("B", 1, back)):
        if not on:
            continue
        for s in (-1, 1):
            for i in range(rows):
                z = z_top - i * step
                y = y_sign * (H + 0.03 + i * 0.012)
                sec = [(-0.2, -0.012), (0.2, -0.012), (0.2, 0.012), (-0.2, 0.012)]
                parts.append(forge.sweep(f"{prefix}{side_name}{s}{i}", family, sec, [(s * 0.26, y, z), (s * 0.28, y * 1.04, z - step * 1.1)], [(1, 1), (1.05, 1)], side=(1, 0, 0)))
                parts.append(forge.sweep(f"{prefix}{side_name}{s}{i}Edge", trim, [(-0.21, -0.006), (0.21, -0.006), (0.21, 0.006), (-0.21, 0.006)],
                                         [(s * 0.28, y * 1.04 + y_sign * 0.012, z - step * 1.05), (s * 0.28, y * 1.04 + y_sign * 0.012, z - step * 1.12)], side=(1, 0, 0)))
    return parts


# ---------- hooded helms ----------
# A cloth hood worn over a helm: a deep cowl over the crown and the back of the helm, open at the face,
# its lower edge stopping on the shoulders. The helm's crest pieces named in HOOD_DROP are left off under it.
HOOD_DROP = ("Comb", "Crest", "Plume", "Rod", "Fin", "Wing", "Horn", "Antler", "Beam", "Tine", "Ear", "Spike", "Knob", "Ridge", "Bristle", "Feather")


def hood(family, trim=None, rise=0.16, r=R + 0.1, peak=True):
    """A cowl wide enough to go over a helm (r) and a little higher than it (rise)."""
    top = 0.78 + rise
    parts = [forge.lathe("Cowl", family, [(r, -0.2), (r + 0.02, 0.2), (r * 0.98, 0.45), (r * 0.82, top - 0.14), (r * 0.5, top - 0.03), (0, top)], 16),
             wall("CowlBack", family, 62, 298, -0.5, -0.18, r - 0.01, 14),
             wall("CowlSideL", family, 34, 62, -0.5, -0.18, r + 0.01, 4), wall("CowlSideR", family, 298, 326, -0.5, -0.18, r + 0.01, 4)]
    if peak:  # the hood's front edge folds forward over the brow in a soft point
        parts.append(forge.sweep("Peak", family, [(-0.04, -0.015), (0.04, -0.015), (0.04, 0.015), (-0.04, 0.015)],
                                 [(-0.42, -(r - 0.12), 0.2), (-0.2, -(r + 0.02), 0.5), (0, -(r + 0.07), top - 0.12), (0.2, -(r + 0.02), 0.5), (0.42, -(r - 0.12), 0.2)],
                                 [(1, 1), (1.2, 1), (1.3, 1), (1.2, 1), (1, 1)], side=(0, 0, 1)))
    if trim:
        parts.append(forge.sweep("Hem", trim, [(-0.02, -0.01), (0.02, -0.01), (0.02, 0.01), (-0.02, 0.01)],
                                 [(math.sin(math.radians(a)) * (r + 0.015), -math.cos(math.radians(a)) * (r + 0.015), 0.2 if abs(a) < 34 else -0.18)
                                  for a in range(-34, 35, 17)], side=(0, 0, 1)))
    return parts


def hooded(helm_fn, family, trim=None, keep=()):
    """A hooded version of a helm: the helm without its crest pieces, under a cowl."""
    def build():
        parts = []
        for p in helm_fn():
            if p.name in keep or not any(word in p.name for word in HOOD_DROP):
                parts.append(p)
            else:
                bpy.data.objects.remove(p, do_unlink=True)  # left off under the hood
        return parts + hood(family, trim)
    return build
