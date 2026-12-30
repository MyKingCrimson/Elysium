"""Shapes shared by the six later metals (armour_cast.py and armour_noble.py).

Purpose: outlines cut into a plate that follows the body (drops, leaves, rays, arches, shells), chamfered blocks, plain coat parts.
Dependencies: plate.py, armour_smith.py, armour_irons.py (cut, coat, quilted_thigh).
Public API: lobe, poleyn, OUTLINE, blockish, small, coat_arm, coat_leg, sole, tables.
"""
from __future__ import annotations

from types import SimpleNamespace

import numpy as np

import armour_irons as I
import armour_smith as A
import plate as K
from armour_smith import BOX, FULL, clothed, near, swinging, wristed

# share of the full width at each height, foot (0) to top (1)
OUTLINE = {
    "drop": ([0, 0.05, 0.16, 0.34, 0.62, 1], [0.22, 0.60, 0.92, 1.0, 0.72, 0.42]),
    "leaf": ([0, 0.22, 0.5, 0.78, 1], [0.04, 0.55, 0.94, 1.0, 0.62]),
    "ray": ([0, 1], [1.0, 0.72]),
    "beam": ([0, 0.55, 1], [1.0, 0.62, 0.16]),
    "arch": ([0, 0.16, 0.34, 0.52, 1], [0.04, 0.55, 0.88, 1.0, 1.0]),
    "kite": ([0, 0.28, 0.56, 0.78, 1], [0.04, 0.52, 1.0, 0.56, 0.05]),
    "lancet": ([0, 0.20, 0.42, 0.72, 1], [0.04, 0.54, 1.0, 0.90, 0.78]),
    "shell": ([0, 0.10, 0.5, 1], [0.94, 1.0, 0.66, 0.26]),
}


def lobe(name, rows, centre, half, shape, tone, n=5.0, us=5, belly=0.0, **kw):
    """A plate of one outline lying on a blocky limb: rows as in limb(), centre and half width in degrees round Z."""
    at, share = OUTLINE[shape]
    stations = np.linspace(centre - half, centre + half, us) if isinstance(us, int) else us
    kw.setdefault("rims", "btlr")
    kw.setdefault("thick", 0.045)
    if belly:
        kw["bulge"] = lambda th, z: belly * np.clip(1 - (near(th, centre) / half) ** 2, 0, 1)
    return K.limb(name, rows, (centre - half, centre + half), n, us=list(stations), vs=list(at), tone=tone, sides=lambda v: half * (1 - np.interp(v, at, share)), **kw)


def poleyn(name, rows, shape, tone, half=29, keel=0.11, edge=lambda c: 0.0, **kw):
    """A knee plate of its own: narrow, so a gap stays between the legs, and folded to one sharp ridge down the middle.
    Two round plates side by side read as a bottom."""
    fold = lambda th, z: keel * np.clip(1 - near(th, 0) / half, 0, 1)
    ridge = lambda c: 0.055 * np.clip(1 - near(I.heading(c), 0) / half, 0, 1) + edge(c)
    return lobe(name, rows, 0, half, shape, tone, us=[-half, -half * 0.5, 0, half * 0.5, half], bulge=fold, relief=ridge, **kw)


CHAMFER = [-180, -146, -124, -56, -34, 34, 56, 124, 146, 180]


def blockish(name, rows, tone, span=FULL, us=None, n=7.0, **kw):
    """A block with flat faces and one wide cut along each corner."""
    us = us or [k for k in CHAMFER if span[0] <= k <= span[1]]
    return I.cut(K.limb(name, rows, span, n, us=us, tone=tone, **kw))


def small(parts, at, turn=0.0):
    """Moves little fittings built round the origin (facing front) to their place, turned round Z first."""
    return A.K.shifted(A.K.turned(parts, turn), at)


def coat_arm(tone, quilted=True):
    return A.coat_sleeve(tone, 0.575, quilted)


def coat_leg(tone, quilted=True):
    leg = I.quilted_thigh(tone)
    if not quilted:
        leg.relief, leg.layers = (lambda c: 0.026 * (K.noise(c.x * 0.6, c.y * 1.6, 2.6, 5) - 0.5)), None
    return leg


def sole(tone, relief=None, layers=None, square=3.2):
    """A whole shoe over the foot block."""
    return A.shoe("Boot", tone, A.BOOT, relief, layers, us=A.ARCH, square=square, closed=True)


def glove(tone):
    return [K.limb("Glove", [(-0.205, 0.003, 0.003), (-0.195, 0.52, 0.52), (-0.12, 0.575, 0.575), (0.10, 0.57, 0.57)], FULL, 6, us=BOX, vs=4, tone=tone, rims="", relief=A.fingers), A.wrist(tone)]


def tables(builders, drapes=None):
    """The lists build.py, pack.py and mannequin.py read from an armour module. drapes: the module's DRAPES, when its sets wear an arming skirt."""
    builders = swinging(clothed(wristed(builders)), drapes or {})
    items = {metal + piece: build for metal, pieces in builders.items() for piece, build in pieces.items()}
    unit = {metal + piece: A.PART_OF[piece] for metal, pieces in builders.items() for piece in pieces}
    A.UNIT_OF.update(unit)  # the shared workshop looks sizes up there
    left = [name for name in items if name.endswith("L") and name[:-1] in items]
    return SimpleNamespace(items=items, unit=unit, size={name: 1024 if name.endswith("Torso") else 512 for name in items}, left=left,
                           mirrored=[name for name in items if not name.endswith(("Helm", "Torso")) and name not in left and name + "L" not in items])
