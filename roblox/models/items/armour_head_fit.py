"""Brings headgear in to the head: every helm of hers was drawn round a head with thick hair and looked too big on her.

Purpose: one place for the size of all her heads (owner, Dec 23: "the helmets need to fit better on the female heads").
The rule, in studs on the standard 1.2 stud head, shell only (crests, wings, brims and hanging things not counted):
  closed helmets and hoods at most 1.45 wide and deep; crowns and bands with the hair at most 1.56 wide; the top at most 0.15 over the skull.
How: the modules draw on a reference head (OLD, the skin() of armour_lady_helms.py). fit() moves that reference in to the real head and carries
everything on it along, so a crest keeps its outline and shrinks with its cap. Below the chin nothing moves: a veil still clears the shoulders.
Dependencies: plate.py (Surf.moves). Units: one helm unit is 1.042 studs in the game.
Public API: Fit, CLOSED, OPEN, FITS, fitted(builders), measure(parts, fit).
"""
from __future__ import annotations

import functools
import re
from dataclasses import dataclass, replace

import numpy as np

from plate import _list, smooth

STUDS = 1.25 / 1.2  # helm units to studs: the head and its clearance, see ItemModels.CFG.Clearance
MIDDLE = 0.10  # y of the reference head's middle
OLD = (0.755, 0.702, 0.702)  # the reference: half width, front, back, from MIDDLE


@dataclass(frozen=True)
class Fit:
    side: float  # the new reference
    front: float
    back: float
    height: float  # how much of its height over the brow the piece keeps
    near: float = 0.85  # how much a thing keeps of its distance to the shell: plates and trims
    far: float = 0.82  # the same past THICK: wings, brims, hanging things
    chin: tuple = (-0.74, -0.50)  # between these heights the piece goes back to where it was drawn, to clear neck and shoulders
    wide: tuple = ()  # names (without numbers) that keep the usual far: horns on a helm whose neck guard is drawn in more


THICK = 0.08
CLOSED = Fit(0.645, 0.690, 0.630, 0.82)
OPEN = Fit(0.695, 0.695, 0.672, 0.90)

FITS = {
    # metals
    "SteelLady": CLOSED, "MithralLady": replace(OPEN, near=0.65), "AdamantineLady": replace(CLOSED, side=0.640, far=0.10, near=0.60, chin=(-1.10, -0.74)), "CrimsonSteelLady": OPEN, "ObsidianLady": replace(CLOSED, height=0.70), "ObsidianLadyTusks": replace(CLOSED, height=0.70),
    "GoldLady": OPEN, "PlatinumLady": replace(CLOSED, side=0.672, front=0.705, back=0.650, near=0.70), "SilverLady": replace(CLOSED, height=0.65, near=0.60), "ColdIronLady": replace(CLOSED, height=0.58, far=0.50, near=0.55), "IronLady": replace(CLOSED, side=0.662, front=0.705, height=0.74, far=0.60, near=0.60), "CopperLady": replace(CLOSED, far=0.45, near=0.60),
    # road
    "WayfarerLady": replace(CLOSED, height=0.77), "WardenLady": replace(CLOSED, height=0.73, far=0.12, near=0.60), "VanguardLady": replace(CLOSED, height=0.72, far=0.60, back=0.60), "WarlordLady": replace(CLOSED, wide=("Horn", "HornCollar", "Horsetail"), far=0.20, near=0.65),
    # hunting
    "HareLady": CLOSED, "DeerLady": replace(CLOSED, wide=("Tail", "Beam", "Prong", "Pin"), height=0.75, near=0.50, far=0.25), "BoarLady": CLOSED, "BearLady": replace(CLOSED, height=0.64, near=0.45, far=0.16, chin=(-1.12, -0.38)), "MoonmarkedLady": CLOSED,
    # lore
    "UrukLady": OPEN, "ThaneLady": CLOSED, "MournerLady": replace(CLOSED, side=0.660, near=0.60), "LedgerLady": replace(CLOSED, height=0.68, far=0.70, near=0.55),
    "TideLady": OPEN, "FirstFlameLady": OPEN, "BornBetweenLady": OPEN, "NoctyrLady": OPEN,
    "NailwardenLady": OPEN, "OdinUnitLady": replace(CLOSED, far=0.25, near=0.55), "CoachmanLady": replace(CLOSED, height=0.63, near=0.65), "UnnamedKingLady": OPEN, "WyrmscaleLady": replace(CLOSED, near=0.65),
    "WallPaladinLady": replace(CLOSED, height=0.77, near=0.68), "InquisitorLady": OPEN, "ViaticLady": CLOSED, "LeviathanLady": replace(CLOSED, far=0.55, near=0.60), "StormWallLady": replace(CLOSED, height=0.64, far=0.10, near=0.50, chin=(-1.20, -0.35)), "AstorreLady": OPEN,
    "FellLegionLady": OPEN, "VessinaLady": replace(OPEN, side=0.735, back=0.702, near=1.0, far=0.98), "ArrendellLady": OPEN, "AesirLady": replace(CLOSED, height=0.77, near=0.68), "GladiatorLady": replace(CLOSED, height=0.77),
    # the camps of Lumengard
    "NamesOrderLady": replace(CLOSED, height=0.82, near=0.65), "FurnaceOrderLady": replace(CLOSED, height=0.82, near=0.65),
    "NamesPaladinLady": replace(CLOSED, height=0.80, near=0.80), "FurnacePaladinLady": replace(CLOSED, height=0.80, near=0.70),
    "GardenPaladinLady": replace(OPEN, near=0.80), "NetsPaladinLady": replace(CLOSED, height=0.80, near=0.75),
    "WayPaladinLady": replace(CLOSED, height=0.80, near=0.75), "BellsPaladinLady": replace(CLOSED, height=0.90, near=0.90, far=1.0), "KeepInquisitorLady": replace(CLOSED, height=0.80, near=0.60),
}

METALS = ("Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine", "Silver", "Gold", "Platinum", "Obsidian")
FITS |= {f"{metal}MedLady": FITS[f"{metal}Lady"] for metal in METALS}  # the medium cut wears the heavy one's helm with less on it
# the light and mystic cuts wear threads and thin bands that already lie on the hair at 1.46 to 1.53 studs; only these stood off:
FITS |= {
    "ColdIronDexLady": OPEN, "IronDexLady": replace(CLOSED, height=0.75, near=0.70), "PlatinumDexLady": replace(CLOSED, height=0.92, front=0.700), "IronArcaneLady": CLOSED, "CrimsonSteelArcaneLady": CLOSED,
    "ColdIronArcaneLady": replace(CLOSED, height=0.86, near=0.70, far=0.60, chin=(-1.40, -1.00)), "AdamantineArcaneLady": OPEN,
}


def _reach(theta, side, front, back):
    """How far the head reaches from MIDDLE in direction theta (radians, 0 = front)."""
    s, c = np.abs(np.sin(theta)), np.cos(theta)
    deep = 0.5 * (front + back) + 0.5 * (front - back) * c
    return ((s / side) ** 2.2 + (np.abs(c) / deep) ** 2.2) ** (-1 / 2.2)


def _skull(theta):
    """The bare head itself (radius 0.60 studs round the origin) seen from MIDDLE."""
    return MIDDLE * np.cos(theta) + np.sqrt(0.580**2 - (MIDDLE * np.sin(theta)) ** 2)


def _move(q, f: Fit):
    x, y, z = q[..., 0], q[..., 1] - MIDDLE, q[..., 2]
    r, theta = np.hypot(x, y), np.arctan2(x, -y)
    old, new, bone = _reach(theta, *OLD), _reach(theta, f.side, f.front, f.back), _skull(theta)
    off = np.maximum(r - old, 0)
    outside = new + f.near * np.minimum(off, THICK) + f.far * np.maximum(off - THICK, 0)
    under = np.where(r < bone, r, bone + (r - bone) * (new - bone) / np.maximum(old - bone, 1e-3))
    wall = np.where(r > old, outside, under)  # the upright side of the head keeps its skull, only what lies over it moves
    dome = np.where(r > old, outside, r * new / old)  # over the brow the crown comes in as a whole
    k = smooth(0.25, 0.50, z)
    k = smooth(*f.chin, z) * (wall * (1 - k) + dome * k - r) + r  # nothing below the chin moves
    high = np.clip((z - 0.25) / 0.20, 0, 1)
    drop = (1 - f.height) * np.where(z < 0.45, 0.10 * high**2, z - 0.35)
    return np.stack([k * np.sin(theta), MIDDLE - k * np.cos(theta), z - drop], -1)


def _for(part, f: Fit) -> Fit:
    return replace(f, far=CLOSED.far) if re.sub(r"[-\d.]+$", "", part.name) in f.wide else f


def _built(build, f):
    parts = _list([build()])
    for part in parts:
        part.moves.append(functools.partial(_move, f=_for(part, f)))
    return parts


def fitted(builders):
    """The same builders with every helm that has a line in FITS brought in to the head."""
    return {name: {piece: functools.partial(_built, build, FITS[name]) if piece == "Helm" and name in FITS else build for piece, build in pieces.items()} for name, pieces in builders.items()}


def measure(parts, fit=None, loose=("Brim", "Cone", "Sun", "Veil", "Tail", "Fall", "Plume")):
    """(width, depth, top) of the shell in studs: every piece that goes round the head, above the chin."""
    u, v = np.meshgrid(np.linspace(0, 1, 121), np.linspace(0, 1, 25))
    boxes = []
    for part in _list(parts):
        q = part.at(u, v).reshape(-1, 3)
        if fit is not None:
            q = _move(q, _for(part, fit))
        q = q[q[:, 2] > -0.45]
        if re.sub(r"[-\d.]+$", "", part.name) in loose or not len(q):
            continue
        low, high = q.min(0), q.max(0)
        if high[0] - low[0] > 1.0 and high[1] - low[1] > 0.55:
            boxes.append((low, high, part.name))
    if not boxes:
        return None
    low, high = (np.stack([b[k] for b in boxes]) for k in (0, 1))
    span = high.max(0) - low.min(0)
    return span[0] * STUDS, span[1] * STUDS, high[:, 2].max() * STUDS, [(b[2], round(float(b[1][0]) * 2 * STUDS, 2), round(float(b[1][1] - b[0][1]) * STUDS, 2), round(float(b[1][2]) * STUDS, 2)) for b in boxes]
