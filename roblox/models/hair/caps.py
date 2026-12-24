"""Hair as it looks under an open helm: only what shows below the brow band, pressed in where the helm sits.

Purpose: capped(hair) -> Cap. Dependencies: numpy, kit.py. API: capped, deep_cap, Cap, inside, shell_radius, polar, BAND, CUT, SHELL.
The helm is the shell the armour uses (roblox/models/items): an oval of SHELL round the head that starts at BAND.
Everything above CUT is gone (it is inside the helm), and hair just below the band is drawn in to it over a hand's breadth.
"""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

import kit

SHELL = (0.69, 0.655, 0.06)  # half width, half depth, how far its middle lies behind the head's: what the snuggest cap leaves
BAND = 0.22  # height of the lower edge of the helm
CUT = 0.32  # hair is cut here, a little inside the helm
LOW = -0.40  # from here down hair hangs as it always does
ROOM = 0.03  # between the hair and the inside of the helm
DOME = 0.79  # height where the helm closes
SMALL = 140  # fewer points than this below the band is a stray tuft (a crest, a loc): better nothing at all
# Nobody pulls a helm over a high tail: these are tied low instead, and borrow the whole low style (its tail still sways). The others
# would come out through cheek plates: they borrow a calmer style of the same kind
TIED_LOW = {"HighTail": "LowTail", "HighBraid": "SingleBraid", "SideTail": "LowTail", "TwinTails": "LowTwins", "DrillCurls": "LongCurls", "Afro": "ShortAfro", "BeadedElder": "LongLocs"}
# Plaits that start in a star of combed locks get a round knot over it, (azimuth, polar angle, lift), as the low twin tails have
KNOTS = {"TwinBraids": ((112, 96, .08), (-112, 96, .08)), "SideBraid": ((112, 98, .09),)}
# Helms that reach down to the nape ("deep"): most hair would come out through the back plate. Long styles (measured with check_caps.py) are
# worn tied at the nape, so that the tail hangs from under the edge; the others go up into the helm whole (None).
DEEP = dict.fromkeys((
    "WolfCut", "Mullet", "LongStraight", "LongBangs", "Hime", "LongWaves", "SideSwept", "Layered", "WaistLength", "SlickLong",
    "LooseMane", "LowTail", "HighTail", "SideTail", "TwinTails", "LowTwins", "HalfUp", "HalfKnot", "SingleBraid", "TwinBraids",
    "SideBraid", "Raider", "Shieldmaiden", "ElvenHalf", "BoxBraids", "Ringlets", "LongCurls", "LongLocs", "LocTail", "HalfShaved",
    "WarBraids", "DreadHawk", "BeadedElder", "SpikyLong", "LowTied", "BubbleTail", "HighBraid", "RowsLoose", "DrillCurls", "Halo",
    "DruidMane",
), "NapeTail") | dict.fromkeys((
    "Shag", "ChinBob", "AsymBob", "Lob", "Waves", "LowBun", "Chignon", "BraidBob", "CurlyBob", "Feathered", "CurlyTail", "SideBun",
))
NAPE = -0.47  # a deep helm covers everything above this
TIGHT = (0.603, 0.645)  # under a deep helm no hair lies further from the head's axis than this: at the brow, at the sides and back
AZ, ZS = 36, 14  # cells of the thickness map: round the head, and from LOW to CUT


@dataclass
class Cap:
    mode: str  # "all": the whole style fits under the helm; "low": v, f, c replace the Hair mesh; "none": nothing shows;
    #            "as": it is worn like the style `other`
    keep: list = field(default_factory=list)  # other channels of the style that stay as they are
    v: np.ndarray | None = None
    f: list = field(default_factory=list)
    c: np.ndarray | None = None
    other: str = ""


def shell_radius(az: np.ndarray, room: float = ROOM) -> np.ndarray:
    """Distance from the head's axis to the inside of the helm, by azimuth (radians, 0 = face)."""
    a, b, y0 = SHELL[0] - room, SHELL[1] - room, SHELL[2]
    s, c = np.sin(az), -np.cos(az)
    A, B, C = (s / a) ** 2 + (c / b) ** 2, -2 * c * y0 / b ** 2, (y0 / b) ** 2 - 1
    return (-B + np.sqrt(B * B - 4 * A * C)) / (2 * A)


def polar(v: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    return np.arctan2(v[:, 0], -v[:, 1]), np.hypot(v[:, 0], v[:, 1])


def inside(v: np.ndarray, room: float = ROOM) -> bool:
    """Does everything above the band fit in the helm?"""
    up = v[v[:, 2] > BAND]
    if not len(up):
        return True
    az, r = polar(up)
    share = np.clip((up[:, 2] - .42) / (DOME - .42), 0, 1)
    return bool((r <= shell_radius(az, room) * np.sqrt(1 - share ** 2)).all())


def tight(az: np.ndarray) -> np.ndarray:
    """The same for a deep helm: it lies close to the head all round."""
    return TIGHT[0] + (TIGHT[1] - TIGHT[0]) * kit.smooth(65, 95, np.degrees(np.abs(az)))


def press(v: np.ndarray, helm=shell_radius, low: float = LOW, full: float = -.08) -> np.ndarray:
    """Draws the hair in towards the head near the band, keeping the order of its layers: not below `low`, wholly from `full` up."""
    az, r = polar(v)
    z = v[:, 2]
    near = z > low
    cell_a = (az + np.pi) / (2 * np.pi) * AZ
    cell_z = np.clip((z - low) / (CUT + .1 - low), 0, 1) * (ZS - 1)
    most = np.full((AZ, ZS), kit.HEAD_R)
    np.maximum.at(most, (cell_a[near].astype(int) % AZ, np.round(cell_z[near]).astype(int)), r[near])
    wide = np.max([np.roll(most, (i, 0), (0, 1)) for i in (-1, 0, 1)], 0)
    wide = np.maximum(wide, np.maximum(np.pad(wide, ((0, 0), (1, 0)), "edge")[:, :-1], np.pad(wide, ((0, 0), (0, 1)), "edge")[:, 1:]))
    for _ in range(3):
        wide = (np.roll(wide, 1, 0) + 2 * wide + np.roll(wide, -1, 0)) / 4
    a0 = np.floor(cell_a).astype(int)
    t = cell_a - a0
    row = np.round(cell_z).astype(int)
    thick = wide[a0 % AZ, row] * (1 - t) + wide[(a0 + 1) % AZ, row] * t
    free = 1 - kit.smooth(low, full, z)  # 0 at the helm, 1 where the hair hangs free
    limit = helm(az)
    base = kit.HEAD_R - .02
    k = np.minimum(1, (limit - base) / np.maximum(thick - base, 1e-6))
    pressed = np.where(r > base, base + (r - base) * k, r)
    pressed = np.minimum(pressed, np.maximum(limit, base))
    out_r = np.where(near, pressed + (r - pressed) * free, r)
    s = out_r / np.maximum(r, 1e-9)
    return np.stack([v[:, 0] * s, v[:, 1] * s, z], 1)


def clip(v: np.ndarray, f: list, c: np.ndarray) -> tuple[np.ndarray, list, np.ndarray]:
    """The part of a mesh below CUT."""
    pts, shade, faces, edge, new = list(v), list(c), [], {}, {}

    def cross(a, b):
        key = (min(a, b), max(a, b))
        if key not in edge:
            t = (CUT - v[a][2]) / (v[b][2] - v[a][2])
            edge[key] = len(pts)
            pts.append(v[a] + (v[b] - v[a]) * t)
            shade.append(c[a] + (c[b] - c[a]) * t)
        return edge[key]

    low = v[:, 2] <= CUT
    for face in f:
        poly = []
        for i, a in enumerate(face):
            b = face[(i + 1) % len(face)]
            if low[a]:
                poly.append(a)
            if low[a] != low[b]:
                poly.append(cross(a, b))
        if len(poly) >= 3:
            faces.append(poly)
    used = sorted({i for p in faces for i in p})
    new = {o: n for n, o in enumerate(used)}
    return np.array([pts[i] for i in used]), [tuple(new[i] for i in p) for p in faces], np.array([shade[i] for i in used])


def capped(hair: kit.Hair) -> Cap:
    if hair.name in TIED_LOW:
        return Cap("as", other=TIED_LOW[hair.name])
    for az, pol, lift in KNOTS.get(hair.name, ()):
        hair.blob(kit.on(az, pol, lift), (.125, .125, .11), bumps=0, rows=5, segs=12)
    v = {ch: np.array(hair.v[ch], float).reshape(-1, 3) for ch in kit.CHANNELS}
    below = {ch: len(v[ch]) > 0 and float(v[ch][:, 2].max()) < BAND + .02 for ch in kit.CHANNELS}
    keep = [ch for ch in ("Tie", "Swing") if below[ch]]
    if len(v["Stubble"]) and inside(v["Stubble"], 0):
        keep.append("Stubble")
    merge = ["Hair"] + (["Swing"] if len(v["Swing"]) and not below["Swing"] else [])
    if all(inside(v[ch]) for ch in kit.CHANNELS if len(v[ch])):
        return Cap("all")
    vs, fs, cs, n = [], [], [], 0
    for ch in merge:
        if not len(v[ch]):
            continue
        vs.append(v[ch])
        fs += [tuple(i + n for i in face) for face in hair.f[ch]]
        cs.append(np.array(hair.c[ch], float))
        n += len(v[ch])
    if not vs:
        return Cap("none", keep)
    pv, pf, pc = clip(press(np.concatenate(vs)), fs, np.concatenate(cs))
    if len(pv) < SMALL or pv[:, 2].min() > 0:
        return Cap("none", keep)
    az, r = polar(pv)  # long faces cut at the top can end a hair outside the helm
    fit = np.where(pv[:, 2] > BAND, np.minimum(1, shell_radius(az) / np.maximum(r, 1e-9)), 1)
    pv[:, :2] *= fit[:, None]
    return Cap("low", keep, pv, pf, pc)


def deep_cap(cap: Cap) -> np.ndarray:
    """The points of a trimmed style under a deep helm: drawn in close to the head down to the nape, free below it."""
    return press(cap.v, tight, NAPE - .13, NAPE)
