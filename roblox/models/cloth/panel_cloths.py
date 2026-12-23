"""Coats, aprons, pleats and tails for the female armours: straight cloth panels hung round the hips, sewn into one simulated cloth.

Purpose: every female version has its own hem (owner, Dec 22), and none is a round gown. A panel is a few bone columns; two
neighbours start at the same pinned point, which ClothSolver reads as a split, as in petal_cloths.py. ScarfCape hangs from the neck; the PELTS are whole hides down the back.
Dependencies: numpy, Pillow, petal_cloths.py (the outline of the hips), cloth_meshes.py (adds its kinds to KINDS, wraps sheet() and paint_map()).
Public API: PANELS, PELTS, ANCHORS, register().
In the game: all hang from LowerTorso, Outward "Ring", legs as Blocks; ScarfCape and the PELTS from UpperTorso, Outward "Back".
"""
from __future__ import annotations

import math
from dataclasses import dataclass, replace
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

import cloth_meshes as cm
from petal_cloths import Ring, rgb

ACROSS, DOWN = 4, 9  # quads between two bone columns, and down a panel
MAP = (1024, 512)
STUD = 150  # pixels of the drawing per stud


@dataclass(frozen=True)
class Panel:
    lo: float  # degrees round the hips where it starts and ends; 0 = front, 90 = the wearer's left
    hi: float
    left: float  # studs long at its lo edge
    right: float  # and at its hi edge
    grow: float = 1.25  # how much wider the hem is than the top
    flare: float = 0.35  # studs the hem stands off the body
    out: float = 0.0
    cols: int = 3
    tip: float = 0.0  # studs a point hangs lower in the middle of the hem
    look: str = "plain"
    dye: str = "#6A5A4A"
    thread: str = "#C8B48C"
    folds: int = 0
    depth: float = 0.05
    pleats: tuple[float, ...] = ()  # deep pleats, each at a share of the width from the back edge, sewn flat for the first STITCHED of the length; use instead of folds
    back: int = 0  # 1 or -1: the end that is the back edge of a coat tail; it hangs straight and draws away from the split
    quilt: bool = False


@dataclass(frozen=True)
class Cloth:
    rows: int
    panels: tuple[Panel, ...]
    lift: float = 0.06  # studs the top edge lies above the middle of the lower torso


def pair(**kw):
    """A panel on the left and the same one on the right."""
    lo, hi, left, right = (kw.pop(k) for k in ("lo", "hi", "left", "right"))
    return Panel(lo, hi, left, right, **kw), Panel(360 - hi, 360 - lo, right, left, **kw)


def tails(**kw):
    """The two tails of a rider's coat: open behind from the belt to the hem."""
    left, right = pair(**kw)
    return replace(left, back=1), replace(right, back=-1)


GREEN, OCHRE = "#5E8068", "#B98A48"
PANELS = {
    # Copper, caravan guard: a short tunic, ochre with a woven border, open at both sides
    "CaravanTunic": Cloth(4, (*pair(lo=3, hi=84, left=0.86, right=0.98, grow=1.20, flare=0.34, look="woven", dye=OCHRE, thread="#4E7A62", folds=3), *pair(lo=88, hi=179, left=1.02, right=1.10, grow=1.20, flare=0.36, look="woven", dye=OCHRE, thread="#4E7A62", folds=3))),
    # Iron, village smith: a long split work apron with iron plates riveted on, short flaps behind
    "SmithApron": Cloth(5, (*pair(lo=2, hi=78, left=1.78, right=1.56, grow=1.12, flare=0.26, look="plated", dye="#6A4A34", thread="#8C8882"), *pair(lo=80, hi=178, left=1.05, right=1.05, grow=1.14, flare=0.26, look="hide", dye="#6A4A34", thread="#B08A5E"))),
    # Cold Iron, sentinel of the snow line: a heavy coat to the ankle, open in front, fur along every edge
    "SentinelCoat": Cloth(6, (*pair(lo=34, hi=104, left=1.86, right=1.90, grow=1.30, flare=0.50, look="furred", dye="#5E6C7C", thread="#E6E2D8", folds=2, depth=0.04), *pair(lo=104, hi=179, left=1.86, right=1.90, grow=1.34, flare=0.62, look="furred", dye="#5E6C7C", thread="#E6E2D8", folds=2, depth=0.04))),
    # Crimson, duellist: a short fitted coat, longer behind, cut into two swallow points
    "DuellistCoat": Cloth(4, (*pair(lo=16, hi=88, left=0.78, right=1.08, grow=1.06, flare=0.12, look="piped", dye="#3A2A2E", thread="#A8323A"), *pair(lo=90, hi=179, left=1.10, right=1.38, grow=1.08, flare=0.24, look="piped", dye="#3A2A2E", thread="#A8323A"))),
    # Silver, night watcher: a long narrow coat with no sleeves, split before and behind, stars toward the hem
    "NightCoat": Cloth(6, (*pair(lo=7, hi=88, left=1.84, right=1.88, grow=1.05, flare=0.20, look="stars", dye="#2A2E42", thread="#D6DCEA"), *pair(lo=90, hi=179, left=1.88, right=1.94, grow=1.07, flare=0.26, look="stars", dye="#2A2E42", thread="#D6DCEA"))),
    # Gold, temple champion: two long pleated panels, one before and one behind, the legs free beside them
    "TemplePleats": Cloth(6, (Panel(-27, 27, 1.94, 1.94, grow=1.12, flare=0.34, cols=3, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=7, depth=0.045), Panel(147, 213, 1.98, 1.98, grow=1.20, flare=0.36, cols=3, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=8, depth=0.045))),
    # Platinum, officer of the court: a tailcoat, nothing before the thighs, two long tails sweeping out behind
    "CourtTails": Cloth(6, (*pair(lo=62, hi=112, left=0.50, right=1.05, grow=1.05, flare=0.22, look="scaled", dye="#5E4064", thread="#D8D4D0"), *pair(lo=113, hi=179, left=1.45, right=2.00, grow=1.02, flare=0.72, look="scaled", dye="#5E4064", thread="#D8D4D0"))),
    # Obsidian, walker of the glass desert: one wrap closed over the right hip, falling long on the left, shards sewn along its edge
    "GlassWrap": Cloth(5, (Panel(-62, 26, 0.55, 1.25, grow=1.10, flare=0.24, out=0.05, look="shards", dye="#4E4A58", thread="#B0A2D8", folds=2, depth=0.03), Panel(26, 112, 1.25, 2.02, grow=1.12, flare=0.36, look="shards", dye="#4E4A58", thread="#B0A2D8", folds=2, depth=0.03), Panel(112, 200, 2.02, 1.10, grow=1.12, flare=0.36, look="shards", dye="#4E4A58", thread="#B0A2D8", folds=2, depth=0.03))),
    # Wayfarer, dressed for the rain: a riding skirt of moss wool, open in front over the breeches, a vine with orchard blossom sewn along the hem
    "RidingSkirt": Cloth(5, (*pair(lo=16, hi=95, left=1.06, right=1.30, grow=1.42, flare=0.40, look="vine", dye="#66694F", thread="#D8C8A2", folds=3), *pair(lo=91, hi=179, left=1.28, right=1.48, grow=1.40, out=0.06, flare=0.46, look="vine", dye="#66694F", thread="#D8C8A2", folds=3))),
    # Warden, who walks the Gilded Path: a long quilted surcoat to the middle of the shin, one cloth before and one behind, open only at the sides
    "PathSurcoat": Cloth(7, (Panel(-84, 84, 1.74, 1.74, grow=1.16, flare=0.36, cols=5, look="path", dye="#7A907A", thread="#C49A4C", folds=4, depth=0.03), Panel(88, 272, 1.78, 1.78, grow=1.18, flare=0.44, out=0.03, cols=5, look="quilt", dye="#7A907A", thread="#C49A4C", folds=4, depth=0.03))),
    # Vanguard, the first over the wall: short strips of crimson with gilt tongues in front, two long tails behind
    "CrestCoat": Cloth(6, (Panel(-86, 86, left=0.88, right=0.88, grow=1.20, flare=0.30, cols=7, look="lappet", dye="#7E1C2C", thread="#C89C46"), *pair(lo=82, hi=180, left=1.20, right=1.72, grow=1.30, flare=0.46, out=0.06, look="crested", dye="#7E1C2C", thread="#C89C46", folds=3))),
    # Warlord, her own standard: a long wine banner before and behind, black laced lamellae over the hips
    "BannerCoat": Cloth(6, (Panel(-30, 30, 1.62, 1.62, grow=1.12, flare=0.30, cols=3, tip=0.12, look="banner", dye="#5E1E30", thread="#B48A44"), *pair(lo=26, hi=128, left=0.86, right=0.98, grow=1.16, flare=0.30, out=0.07, cols=4, look="lamellar", dye="#34343C", thread="#74223A"), Panel(124, 236, 1.80, 1.80, grow=1.30, flare=0.50, cols=5, look="banner", dye="#5E1E30", thread="#B48A44", folds=5))),
    # her Hare: the short tails of a riding jacket, only at the sides and behind, edged with winter fur
    "RiderTails": Cloth(4, pair(lo=58, hi=179, left=0.24, right=0.62, grow=1.14, flare=0.26, cols=4, look="furred", dye="#8E6A48", thread="#EDE4D0")),
    # her Deer: a suede tunic to the knee, open at both sides, a fawn's spots and a long cut fringe
    "FawnTunic": Cloth(6, (Panel(-86, 86, 1.18, 1.18, grow=1.16, flare=0.30, cols=5, tip=0.10, look="fringe", dye="#A0713F", thread="#F0E0C4", folds=3, depth=0.03), Panel(90, 270, 1.26, 1.26, grow=1.18, flare=0.34, cols=5, tip=0.14, look="fringe", dye="#A0713F", thread="#F0E0C4", folds=3, depth=0.03))),
    # her Boar: the short skirts of a double-breasted jacket
    "BeaterJacket": Cloth(4, (*pair(lo=8, hi=92, left=0.46, right=0.56, grow=1.14, flare=0.26, look="hide", dye="#5E2722", thread="#C8A078"), *pair(lo=94, hi=179, left=0.58, right=0.66, grow=1.16, flare=0.28, look="hide", dye="#5E2722", thread="#C8A078"))),
    # his hunting coats: a rider's coat of heavy hide, open in front, two tails behind with two deep pleats each and a hem of their own
    "HareCoat": Cloth(4, tails(lo=54, hi=178, left=1.46, right=1.46, grow=1.18, flare=0.20, cols=4, look="furred", dye="#8A7450", thread="#EDE4D0", pleats=(0.17, 0.38), quilt=True)),
    "DeerCoat": Cloth(4, tails(lo=40, hi=178, left=1.46, right=1.46, grow=1.18, flare=0.20, cols=4, look="fringe", dye="#A07850", thread="#F0E0C4", pleats=(0.17, 0.38))),
    "BoarCoat": Cloth(5, tails(lo=40, hi=178, left=1.90, right=1.90, grow=1.18, flare=0.23, cols=4, look="bound", dye="#6A2A26", thread="#D8BC94", pleats=(0.17, 0.38))),
    "BearCoat": Cloth(5, tails(lo=40, hi=178, left=1.90, right=1.90, grow=1.18, flare=0.23, cols=4, look="claws", dye="#35564E", thread="#B99A6E", pleats=(0.17, 0.38))),
    "MoonCoat": Cloth(6, tails(lo=40, hi=178, left=1.92, right=1.92, grow=1.18, flare=0.23, cols=4, look="moons", dye="#66748A", thread="#D2DAE6", pleats=(0.17, 0.38))),
    # her Bear: a slim coat of green felt to the ankle, a row of claws over the hem
    "ClawCoat": Cloth(7, (*pair(lo=6, hi=90, left=1.72, right=1.74, grow=1.04, flare=0.16, look="claws", dye="#2F5048", thread="#B99A6E"), *pair(lo=92, hi=179, left=1.74, right=1.76, grow=1.04, flare=0.20, look="claws", dye="#2F5048", thread="#B99A6E"))),
    # her Moonmarked: open in front, the hem one long crescent from the hip to the calf, the month along it in tin
    "CrescentCoat": Cloth(7, (*pair(lo=20, hi=100, left=0.42, right=1.22, grow=1.24, flare=0.36, look="moons", dye="#5E7086", thread="#C4CCDA", folds=2, depth=0.04), *pair(lo=98, hi=179, left=1.20, right=1.74, grow=1.30, flare=0.44, out=0.02, look="moons", dye="#5E7086", thread="#C4CCDA", folds=2, depth=0.04))),
}
RISE = 0.24  # they hang from just under the belt, so a thigh raised in a sprint lifts them instead of passing through their top edge
TAILS_RISE = 0.14  # a coat open in front stays clear of the thighs, and higher up its edge would show above the belt behind


def raised(cloth: Cloth) -> Cloth:
    rise = TAILS_RISE if cloth.panels[0].back else RISE
    return replace(cloth, lift=cloth.lift + rise, panels=tuple(replace(p, left=p.left + rise, right=p.right + rise) for p in cloth.panels))


PANELS = {kind: raised(cloth) for kind, cloth in PANELS.items()}
SCARF = Panel(0, 0, 2.35, 2.35, look="scarf", dye=GREEN, thread="#E0C070")  # Copper's scarf: one tail down the back from the left shoulder


@dataclass(frozen=True)
class Pelt:
    """A whole hide hanging down the back from the shoulders, its foot cut into locks."""
    top: float  # half width at the shoulders, in studs
    foot: float  # and at the hem
    long: float
    drawing: Panel
    lift: float = 0.70
    off: float = 0.74  # studs behind the middle of the chest
    flare: float = 0.16
    point: float = 0.25  # how much longer its middle hangs than its edges
    ragged: float = 0.09


PELTS = {
    "BearPelt": Pelt(0.86, 1.02, 2.50, Panel(0, 0, 2.50, 2.50, cols=5, look="pelt", dye="#35231A", thread="#7A5A3E")),  # her Bear: the beast's back, down to the knee
}
CAPES = ("ScarfCape", *PELTS)
ANCHORS = {**{kind: "LowerTorso" for kind in PANELS}, **{kind: "UpperTorso" for kind in CAPES}}


def point(ring: Ring, cloth: Cloth, p: Panel, a: float, t: float):
    """a = -1..1 across the panel, t = 0..1 down it."""
    lo, hi = ring.length_at(p.lo), ring.length_at(p.hi)
    s = (lo + hi) / 2 + a * (hi - lo) / 2 * (1 + (p.grow - 1) * t)
    if p.back:
        e = (a * p.back + 1) / 2  # 1 at the back edge
        s = (lo + hi) / 2 + a * (hi - lo) / 2 - p.back * t * (SPLIT * e + (p.grow - 1) * (hi - lo) / 2 * (1 - e))
    long = p.left + (p.right - p.left) * (a + 1) / 2 + p.tip * (1 - abs(a))
    fold = p.depth * abs(math.sin((a + 1) / 2 * math.pi * p.folds)) * min(1.0, 2.2 * t) if p.folds else 0.0
    if p.pleats:
        fold = 0.08 * float(pressed(p, a, t))
    x, y = ring.at(s, p.out * (min(1.0, max(0.0, t - 0.12) * 4) if p.pleats else min(1.0, t * 5)) + p.flare * t ** 1.1 * long / max(p.left, p.right) + fold)
    snug = 1 - (0.16 if p.back else 0.09) * max(0.0, 1 - t / 0.22)  # drawn in under the belt
    return float(x) * snug, float(y) * snug, cloth.lift - long * t


SPLIT = 0.20  # studs each tail stands away from the middle at the hem
STITCHED = 0.32  # share of the length over which a pleat is sewn down


VALLEY = 0.045  # half the width of a pleat's valley, as a share of the panel


def pressed(p: Panel, a, t):
    """How far a pleat stands open at (a, t), 0..1: a flat top between two narrow valleys, closed where it is sewn down."""
    near = np.min([np.abs((1 - a * p.back) / 2 - f) for f in p.pleats], axis=0)  # share of the width to the nearest valley
    return np.clip(near / VALLEY, 0, 1) * np.clip((t - STITCHED * 0.6) / 0.35, 0, 1)


def rings():
    """The hips once round, starting before the front so a panel may lie across it."""
    ring = Ring()
    whole = ring.length_at
    ring.length_at = lambda d: whole(d) if -360 <= d <= 360 else whole(d - 360) + whole(360)
    return ring


def scarf_point(a, t):
    wide = 0.30 + 0.10 * t
    return 0.42 + a * wide + 0.10 * t, 0.70 + 0.10 * t + 0.03 * math.sin(3 * a), 0.72 - 2.35 * t


def pelt_point(q: Pelt, a: float, t: float):
    long = q.long * (1 - q.point * abs(a) ** 2.2)
    lock = math.sin(round((a + 1) * 8) * 12.9898) * 43758.5453 % 1
    long -= q.ragged * (0.4 + lock) * (round((a + 1) * 8) % 2) * t ** 3
    wide = q.top + (q.foot - q.top) * t
    return a * wide, q.off + q.flare * t - 0.16 * a * a * (1 - 0.5 * t), q.lift - long * t - 0.10 * a * a * (1 - t)


def sheet(kind: str) -> dict:
    ring = rings()
    if kind == "ScarfCape":
        rows, jobs = 6, [(SCARF, scarf_point)]
    elif kind in PELTS:
        rows, jobs = 7, [(PELTS[kind].drawing, lambda a, t: pelt_point(PELTS[kind], a, t))]
    else:
        cloth = PANELS[kind]
        rows, jobs = cloth.rows, [(p, lambda a, t, p=p: point(ring, cloth, p, a, t)) for p in sorted(cloth.panels, key=lambda p: p.lo)]
    grid = [[] for _ in range(rows)]
    verts, uvs, weights, faces, seams = [], [], [], [], []
    for k, (p, at) in enumerate(jobs):
        if k and abs(p.lo - jobs[k - 1][0].hi) >= 6:  # a gap: two spare columns that carry nothing, split from the panel on either side
            q, before = jobs[k - 1]
            for r in range(rows):
                grid[r] += [before(1, r / (rows - 1)), at(-1, r / (rows - 1))]
        start, n = len(grid[0]), p.cols
        seams.append(start)
        for r in range(rows):
            grid[r] += [at(2 * c / (n - 1) - 1, r / (rows - 1)) for c in range(n)]
        stops = np.linspace(-1, 1, ACROSS * (n - 1) * (2 if p.folds > 4 else 1) + 1)
        if p.pleats:  # a row of points down every valley and both its lips
            lips = np.array([p.back * (1 - 2 * (f + d * VALLEY)) for f in p.pleats for d in (-1, 0, 1)])
            stops = np.sort(np.concatenate([[q for q in stops if abs(q) == 1 or np.abs(lips - q).min() > 0.05], lips]))
        first, across = len(verts), len(stops) - 1
        for i in range(DOWN + 1):
            t = i / DOWN
            r = min(int(t * (rows - 1)), rows - 2)
            tr = t * (rows - 1) - r
            for j in range(across + 1):
                a = float(stops[j])
                q = (a + 1) / 2 * (n - 1)
                c = min(int(q), n - 2)
                tc = q - c
                verts.append(at(a, t))
                uvs.append(((k + 0.5 + 0.485 * a) / len(jobs), 1 - t))
                weights.append({(start + c, r): (1 - tc) * (1 - tr), (start + c + 1, r): tc * (1 - tr), (start + c, r + 1): (1 - tc) * tr, (start + c + 1, r + 1): tc * tr})
        w = across + 1
        faces += [(first + i * w + j, first + i * w + j + 1, first + (i + 1) * w + j + 1, first + (i + 1) * w + j) for i in range(DOWN) for j in range(across)]
    for (p, _), (q, _), c in zip(jobs, jobs[1:], seams[1:]):  # neighbours share their pinned point: that is a split
        if abs(q.lo - p.hi) < 6:
            grid[0][c - 1] = grid[0][c] = tuple((a + b) / 2 for a, b in zip(grid[0][c - 1], grid[0][c]))
    return {"grid": grid, "verts": verts, "uvs": uvs, "faces": faces, "weights": weights}


# ===================================================================================== the drawings
def cell(p: Panel, ring: Ring) -> np.ndarray:
    """One panel laid flat, drawn in studs: x from its middle, y down from the hips."""
    wide = (ring.length_at(p.hi) - ring.length_at(p.lo)) * (1 + p.grow) / 2 if p.hi > p.lo else 0.72 if p is SCARF else 1.80
    long = max(p.left, p.right) + p.tip
    w, h = max(int(wide * STUD), 8), int(long * STUD)
    x, y = np.meshgrid((np.arange(w) + 0.5) / w * wide - wide / 2, (np.arange(h) + 0.5) / h * long)
    side, foot = wide / 2 - np.abs(x), long - y
    edge = np.minimum(side, foot)
    ink, metal, rose = np.zeros((h, w)), np.zeros((h, w)), np.zeros((h, w))
    band = lambda d, at, half: np.clip((half - np.abs(d - at)) / 0.006 + 0.5, 0, 1)
    rng = np.random.default_rng(3)
    field = np.ones((h, w))
    if p.look == "woven":
        ink = np.maximum.reduce([band(foot, 0.05, 0.018), band(foot, 0.33, 0.012), band(foot, 0.19, 0.012) * 0])
        q = np.abs((x / 0.20) % 1 - 0.5) * 2
        ink = np.maximum(ink, band(np.abs((foot - 0.19) / 0.10) + q, 0.75, 0.16) * (np.abs(foot - 0.19) < 0.11))
        ink = np.maximum(ink, 0.8 * band(side, 0.05, 0.012))
    elif p.look in ("hide", "plated"):
        ink = 0.7 * band(edge, 0.05, 0.008) * (np.abs((x + y) / 0.05 % 1 - 0.5) < 0.32)
        if p.look == "plated":
            row = np.floor((y - 0.08) / 0.27)
            wide_, py = 0.30, ((y - 0.08) / 0.27) % 1
            px = ((x / wide_) + 0.5 * (row % 2)) % 1 - 0.5
            keep = (side > 0.05) & (foot > 0.06) & (y > 0.08)
            seam = np.minimum((0.5 - np.abs(px)) * wide_, (1 - py) * 0.27)  # narrow iron scales, each row under the one above
            tone_ = 0.62 + 0.10 * np.sin(row * 5.1 + np.floor(x / wide_ + 0.5 * (row % 2)) * 2.7)
            metal = np.where(keep, tone_ * (0.55 + 0.60 * py) * np.clip(0.25 + seam / 0.012, 0.25, 1) + 0.30 * np.clip(1 - np.abs(seam - 0.018) / 0.010, 0, 1), 0)
            rivet = np.hypot(px * wide_, (py - 0.36) * 0.27)
            metal = metal + keep * (0.75 * np.clip((0.022 - rivet) / 0.008, 0, 1) - 0.25 * np.clip(1 - np.abs(rivet - 0.030) / 0.010, 0, 1))
    elif p.look == "furred":
        near = np.minimum(foot, side * 1.2)
        soft = lambda sx, sy, k: np.asarray(Image.fromarray((np.random.default_rng(k).random((max(int(h / STUD * sy), 2), max(int(w / STUD * sx), 2))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
        hair = np.where(foot < side * 1.2, soft(34, 5, 1), soft(5, 34, 2))  # locks comb down at the hem, outward along the edges
        ink = np.clip((0.16 + 0.10 * hair - near) / 0.035, 0, 1)
        field = 1 + (ink > 0.5) * 0.0
        ink = ink * (0.72 + 0.34 * hair)
    elif p.look == "piped":
        ink = np.maximum(band(edge, 0.045, 0.026), 0.8 * band(edge, 0.115, 0.008))
        # a curling wave over the hem, one line without breaks: loose red drops on dark cloth would read as blood
        turn = x / 0.24 * 2 * np.pi
        wave = np.abs(foot - 0.20 - 0.030 * np.sin(turn)) / np.sqrt(1 + (0.030 * 2 * np.pi / 0.24 * np.cos(turn)) ** 2)
        ink = np.maximum(ink, 0.9 * np.clip((0.011 - wave) / 0.006, 0, 1) * (np.abs(x) < wide / 2 - 0.13))
    elif p.look == "stars":
        ink = np.maximum(band(edge, 0.035, 0.014), 0.7 * band(edge, 0.080, 0.006))
        set_ = []  # stars that keep their distance: many small ones, a few large, thicker toward the hem
        for _ in range(900):
            cx, cy = rng.uniform(-wide / 2 + 0.15, wide / 2 - 0.15), long * rng.uniform(0.10, 0.95) ** 0.6 - 0.10
            size = rng.choice((0.030, 0.048, 0.085), p=(0.55, 0.30, 0.15))
            if np.hypot(cx, long - cy - 0.34) > 0.20 + size and all(np.hypot(cx - a, cy - b) > 0.09 + size + s for a, b, s in set_):
                set_.append((cx, cy, size))
        for cx, cy, size in set_:
            px, py = np.abs(x - cx) / size, np.abs(y - cy) / size
            ink = np.maximum(ink, np.clip((1.0 - px ** 0.5 - py ** 0.5) / 0.12, 0, 1) if size > 0.04 else np.clip((0.45 - np.hypot(px, py)) / 0.25, 0, 1))
        r = np.hypot(x, foot - 0.34)
        ink = np.maximum(ink, np.clip((0.125 - r) / 0.008, 0, 1) * np.clip((np.hypot(x - 0.055, foot - 0.37) - 0.10) / 0.008, 0, 1))
    elif p.look == "pleats":
        q = np.abs(((x / wide + 0.5) * p.folds) % 1 - 0.5) * 2
        field = 0.72 + 0.36 * (1 - q ** 2)
        ink = np.maximum.reduce([band(foot, 0.06, 0.030), band(foot, 0.34, 0.014), band(side, 0.03, 0.022)])
        th = np.abs((x / 0.17) % 1 - 0.5) * 2
        ink = np.maximum(ink, np.clip(((0.30 - foot) / 0.20 - th) / 0.06, 0, 1) * (foot > 0.10))  # small rays rising from the hem
    elif p.look == "scaled":
        size = np.interp(y / long, [0, 1], [0.10, 0.19])
        ph, qh = np.log(1 + y) * 9 + x * 5.2, np.log(1 + y) * 9 - x * 5.2
        d = np.minimum(np.abs(ph % 1 - 0.5), np.abs(qh % 1 - 0.5))
        field = 0.78 + 0.5 * np.minimum(ph % 1, qh % 1)
        ink = 0.62 * np.clip((0.07 - d) / 0.03, 0, 1) * (edge > 0.12) + 0 * size
        ink = np.maximum(ink, np.maximum(band(edge, 0.045, 0.028), 0.8 * band(edge, 0.110, 0.008)))
    elif p.look == "shards":
        ink = 0.5 * band(foot, 0.42, 0.008)
        k = np.floor(x / 0.17)
        px = (x / 0.17) % 1 - 0.5
        tall = 0.24 + 0.11 * np.sin(k * 2.3)
        d = np.maximum(np.abs(px) * 0.17 - 0.062 * np.clip((foot - 0.02) / 0.12, 0, 1) * np.clip((tall - foot) / 0.05, 0, 1), 0)
        glass = (d <= 0) & (foot > 0.02) & (foot < tall)
        metal = np.where(glass, 0.35 + 1.0 * np.clip(px + 0.2, 0, 1), 0)
        ink = np.maximum(ink, 0.8 * np.clip((0.020 - np.hypot(px * 0.17, foot - tall - 0.03)) / 0.008, 0, 1))
    elif p.look == "vine":
        ink = np.maximum(band(edge, 0.040, 0.012), 0.8 * band(foot, 0.36, 0.008))
        step = 0.42  # one swing of the vine
        stem = 0.20 + 0.055 * np.sin(x / step * 2 * np.pi)
        ink = np.maximum(ink, np.clip((0.010 - np.abs(foot - stem) * 0.8) / 0.006, 0, 1))
        inside = np.abs(x) < wide / 2 - 0.09
        for k in range(-12, 13):
            cx, up = k * step / 2 + step / 4, 1 if k % 2 == 0 else -1
            cy = 0.20 + 0.055 * up
            fx, fy = x - cx, foot - cy + 0.075 * up
            flower = np.hypot(fx, fy) / (0.050 * (0.66 + 0.34 * np.abs(np.cos(2.5 * np.arctan2(fx, fy)))))
            rose = np.maximum(rose, np.clip((1 - flower) / 0.15, 0, 1) * inside)
            for s in (-1, 1):  # a pair of leaves beside every flower
                lx, ly = (fx - s * 0.085) * 0.8 + s * (fy + 0.0) * 0.6, -s * (fx - s * 0.085) * 0.6 + (fy + 0.0) * 0.8
                ink = np.maximum(ink, 0.8 * np.clip((1 - np.hypot(lx / 0.040, ly / 0.017)) / 0.3, 0, 1) * inside)
    elif p.look in ("path", "quilt"):
        a, b = (x + y) / 0.30, (x - y) / 0.30  # quilted diamonds, as on his gambeson
        seam = np.minimum(np.abs((a + 0.5) % 1 - 0.5), np.abs((b + 0.5) % 1 - 0.5)) * 0.30
        field = 0.62 + 0.46 * np.clip(seam / 0.055, 0, 1) ** 0.6
        ink = np.maximum(band(edge, 0.045, 0.022), 0.8 * band(foot, 0.115, 0.007))
        if p.look == "path":
            half, row = 0.17, y / 0.17
            inside = np.abs(x) < half + 0.075
            field = np.where(inside, 0.55, field)
            ink = np.maximum(ink * ~(inside & (foot > 0.07)), band(np.abs(x), half + 0.045, 0.018) * (foot > 0.05))
            k = np.floor(row)
            joint = np.minimum(row % 1, 1 - row % 1) * 0.17
            cells = (x + half) / half + 0.5 * (k % 2)
            gap = np.minimum(cells % 1, 1 - cells % 1) * half
            stone = (np.abs(x) < half) * np.clip((np.minimum(np.minimum(joint, gap), half - np.abs(x)) - 0.008) / 0.010, 0, 1) * (foot > 0.08)
            ink = np.maximum(ink, stone * (0.72 + 0.28 * np.sin(k * 3.1 + np.floor(cells) * 5.3) ** 2))
    elif p.look == "lappet":
        n = max(2, round(wide / 0.24))
        px = ((x / wide + 0.5) * n) % 1 - 0.5
        rim = (0.5 - np.abs(px)) * wide / n
        field = 0.35 + 0.75 * np.clip((rim - 0.006) / 0.020, 0, 1)
        ink = 0.8 * band(rim, 0.030, 0.007) * (foot > 0.05)
        # a gilt tongue at the foot of every strip, pointed upward
        ink = np.maximum(ink, np.clip((0.27 - foot - np.abs(px) * wide / n * 1.1) / 0.008, 0, 1) * np.clip((rim - 0.016) / 0.008, 0, 1) * np.clip((foot - 0.02) / 0.008, 0, 1) * (0.80 + 0.20 * np.cos(px * 6)))
        ink = np.maximum(ink, np.clip((0.026 - np.hypot(px * wide / n, foot - 0.40)) / 0.008, 0, 1))
        ink = np.maximum(ink, np.clip((0.022 - np.hypot(px * wide / n, foot - 0.56)) / 0.008, 0, 1))
    elif p.look == "crested":
        ink = np.maximum(band(edge, 0.045, 0.024), 0.8 * band(edge, 0.110, 0.007))
        k = (foot - 0.62 * np.abs(x)) / 0.17
        ink = np.maximum(ink, 0.9 * np.clip((0.013 - np.abs(k % 1 - 0.5) * 0.17) / 0.006, 0, 1) * (k > 1) * (k < 4) * (edge > 0.14))
    elif p.look == "banner":
        ink = np.maximum.reduce([band(edge, 0.040, 0.020), 0.8 * band(foot, 0.42, 0.010), 0.8 * band(foot, 0.16, 0.008)])
        tooth = np.abs((x / 0.17) % 1 - 0.5) * 2
        ink = np.maximum(ink, np.clip(((foot - 0.18) / 0.20 - tooth) / 0.06, 0, 1) * (foot < 0.40) * (foot > 0.18) * (np.abs(x) < wide / 2 - 0.08))  # wolf's teeth
        cy = 0.80  # her mark: a horsetail standard under a crescent
        ring_ = np.hypot(x, foot - cy - 0.20)
        ink = np.maximum(ink, np.clip((0.130 - ring_) / 0.008, 0, 1) * np.clip((np.hypot(x, foot - cy - 0.255) - 0.112) / 0.008, 0, 1))
        ink = np.maximum(ink, np.clip((0.014 - np.abs(x)) / 0.006, 0, 1) * (np.abs(foot - cy + 0.04) < 0.17))
        ink = np.maximum(ink, 0.9 * np.clip((0.045 + 0.05 * (cy + 0.06 - foot) / 0.18 - np.abs(np.abs(x) - 0.05)) / 0.008 - 1.6, 0, 1) * (foot < cy + 0.06) * (foot > cy - 0.14))
    elif p.look == "lamellar":
        high, broad = 0.165, 0.115
        up, q = (foot / high) % 1, (x / broad) % 1 - 0.5
        tile = np.clip((up - 0.06 - 0.12 * (2 * np.abs(q)) ** 2.5) / 0.05, 0, 1) * np.clip((0.5 - np.abs(q)) * broad / 0.008, 0, 1)
        field = 0.45 + tile * (0.55 + 0.75 * np.clip(1 - up, 0, 1) ** 2)
        ink = np.clip((0.013 - np.abs(np.abs(q) - 0.17) * broad) / 0.005, 0, 1) * (up > 0.45) * (up < 0.86) * (edge > 0.06)
        brass = band(edge, 0.030, 0.020)
    elif p.look == "fringe":
        cut = 0.34  # the fringe: strips cut up from the hem, dark between them
        q = np.abs((x / 0.062 + 0.10 * np.sin(y * 9)) % 1 - 0.5) * 2
        field = np.where(foot < cut, 0.62 + 0.46 * np.clip((0.90 - q) / 0.35, 0, 1) - 0.5 * np.clip((q - 0.86) / 0.06, 0, 1), 1.0) * np.where(np.abs(foot - cut) < 0.012, 0.6, 1)
        for _ in range(int(260 * wide * long / 3)):  # the pale spots of a fawn, in loose rows above it
            cx, cy = rng.uniform(-wide / 2 + 0.06, wide / 2 - 0.06), rng.uniform(0.10, long - cut - 0.24)
            if ink[min(int(cy * STUD), h - 1), min(int((cx + wide / 2) * STUD), w - 1)] == 0 and rng.random() < 0.25 + 0.6 * cy / long:
                spot_ = np.hypot(x - cx, (y - cy) * 0.86)
                if ink[spot_ < 0.13].max(initial=0) == 0:
                    ink = np.maximum(ink, 0.80 * np.clip((rng.uniform(0.026, 0.042) - spot_) / 0.012, 0, 1))
        ink = np.maximum(ink, 0.7 * np.maximum(band(foot, cut + 0.045, 0.008), band(foot, cut + 0.085, 0.008)) * (np.abs(x / 0.05 % 1 - 0.5) < 0.32))
    elif p.look == "claws":
        ink = np.maximum(0.65 * band(side, 0.045, 0.020), np.maximum(0.65 * band(foot, 0.050, 0.022), 0.6 * band(foot, 0.42, 0.010)))
        n = max(3, round((wide - 0.2) / 0.15))
        px = ((x / (wide - 0.16) + 0.5) * n)
        inside = (px > 0) * (px < n)
        q = (px % 1 - 0.5) * (wide - 0.16) / n
        up = np.clip((foot - 0.13) / 0.24, 0, 1)  # five claws pressed in a row, points down, each a little bent
        ink = np.maximum(ink, inside * np.clip((0.040 * up ** 0.6 - np.abs(q - 0.022 * (1 - up) ** 2)) / 0.007, 0, 1) * (foot > 0.13) * (foot < 0.37))
        field = 1 + 0.05 * np.sin(x * 210) * np.sin(y * 210)
    elif p.look == "moons":
        ink = np.maximum(band(edge, 0.040, 0.026), 0.8 * band(edge, 0.095, 0.007))
        n = max(3, round(wide / 0.30))
        squeeze = np.interp(x, [-wide / 2, wide / 2], [p.left, p.right]) / long  # the drawing is squeezed where the panel is short
        up = foot * squeeze
        for k in range(n):
            cx = (k + 0.5) / n * wide - wide / 2
            r = np.hypot((x - cx), up - 0.24)
            size = 0.075
            ink = np.maximum(ink, 0.9 * band(r, size + 0.016, 0.006))
            share = (0.2, 0.5, 0.8, 1.0, 0.8, 0.5)[k % 6]
            lit = np.clip(((x - cx) * (1 if k % 6 < 4 else -1) - np.sqrt(np.clip(size ** 2 - (up - 0.24) ** 2, 0, None)) * (1 - 2 * share)) / 0.006 + 0.5, 0, 1)
            ink = np.maximum(ink, lit * np.clip((size - r) / 0.006, 0, 1))
    elif p.look == "pelt":
        soft = lambda sx, sy, k: np.asarray(Image.fromarray((np.random.default_rng(k).random((max(int(h / STUD * sy), 2), max(int(w / STUD * sx), 2))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
        best = np.zeros_like(x)
        sway = x + 0.10 * (soft(3, 2, 5) - 0.5)
        for k in range(5):  # locks as on armour_hunt.tufts(), so cape and mantle are one hide
            q = sway / 0.15 + 0.37 * k
            lock = np.floor(q)
            start = np.sin(lock * 12.9898 + k * 78.233) * 43758.5453 % 1
            s_, t_ = np.abs(q % 1 - 0.5) * 2, 1 - (y / 0.62 + start + k / 5) % 1
            best = np.maximum(best, np.clip(1.05 - s_ / (0.10 + 1.6 * np.clip(t_, 0, 0.6)), 0, 1) ** 0.6 * (1 - 0.80 * t_))
        strand = soft(60, 5, 6)
        field = 0.42 + 0.85 * best + 0.30 * (strand - 0.5)
        ink = np.clip(0.34 * np.clip((best - 0.3) / 0.6, 0, 1) + 0.25 * (strand - 0.4) - 0.45 * np.clip((0.22 - np.abs(x)) / 0.16, 0, 1), 0, 0.7)  # darker along the spine
    elif p.look == "scarf":
        ink = np.maximum.reduce([band((foot - 0.16) % 0.62, 0.05, 0.022) * (foot < 1.6), 0.8 * band((foot - 0.16) % 0.62, 0.13, 0.010) * (foot < 1.6), band(side, 0.03, 0.012), np.where(foot < 0.12, (np.abs((x / 0.05) % 1 - 0.5) < 0.28) * 1.0, 0)])
    elif p.look == "bound":  # a broad strip of darker hide round every edge, sewn on with two rows of pale thread
        strip = np.minimum(foot / 0.15, side / 0.10)
        field = np.where(strip < 1, 0.62, 1.0) * np.where(np.abs(strip - 1) < 0.07, 0.5, 1)
        run = np.where(foot / 0.15 < side / 0.10, x, y)
        ink = 0.85 * np.maximum(band(strip, 0.78, 0.055), band(strip, 1.22, 0.055)) * (np.abs(run / 0.06 % 1 - 0.5) < 0.32)
    if p.quilt:
        rows_ = np.minimum(np.abs(((x + y) / 0.30 + 0.5) % 1 - 0.5), np.abs(((x - y) / 0.30 + 0.5) % 1 - 0.5)) * 0.30
        field = field * (0.70 + 0.38 * np.clip(rows_ / 0.05, 0, 1) ** 0.6)
    if p.pleats:
        t = y / long
        gap = np.min([np.abs(wide / 2 - x * p.back - f * wide) for f in p.pleats], axis=0)  # studs from the nearest valley
        field = field * (1 - 0.65 * np.clip((0.020 - gap) / 0.010, 0, 1)) * (1 - 0.30 * np.clip(1 - gap / 0.10, 0, 1) * (t > STITCHED)) * (1 + 0.10 * np.clip(1 - np.abs(gap - 0.13) / 0.03, 0, 1) * (t > STITCHED))
        sewn = band(gap, 0.040, 0.007) * (np.abs(y / 0.055 % 1 - 0.5) < 0.32) * (t < STITCHED)
        tack = np.clip((0.055 - np.abs(gap) - np.abs(y - STITCHED * long)) / 0.008, 0, 1)  # an arrowhead of thread holds the end of the seam
        ink = np.maximum(ink, 0.8 * np.maximum(sewn, tack))
    base = rgb(p.dye) * ((0.80 + 0.24 * y / long) * field)[..., None]
    out = base + (rgb(p.thread) - base) * (0.92 * np.clip(ink, 0, 1))[..., None]
    out = out + (rgb("#E9C4BE") - out) * rose[..., None]
    if p.look == "lamellar":
        out = out + (rgb("#B48A44") - out) * brass[..., None]
    if p.look in ("plated", "shards"):
        tone = rgb("#86827E") if p.look == "plated" else rgb("#8A7CC0")
        out = np.where(metal[..., None] > 0.02, tone * metal[..., None] * (0.92 if p.look == "plated" else 0.55), out)
    return out


def paint(path: Path, kind: str) -> None:
    ring = rings()
    panels = [SCARF] if kind == "ScarfCape" else [PELTS[kind].drawing] if kind in PELTS else sorted(PANELS[kind].panels, key=lambda p: p.lo)
    w, h = MAP
    out = np.zeros((h, w, 3))
    for k, p in enumerate(panels):
        x0, x1 = k * w // len(panels), (k + 1) * w // len(panels)
        out[:, x0:x1] = np.asarray(Image.fromarray(np.clip(cell(p, ring), 0, 255).astype(np.uint8)).resize((x1 - x0, h), Image.LANCZOS)).astype(float)
    rng = np.random.default_rng(7)
    weave = 1 + 0.025 * rng.standard_normal((h, w, 1)) + 0.04 * (np.asarray(Image.fromarray((rng.random((9, 40)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float)[..., None] / 127.5 - 1)
    Image.fromarray(np.clip(out * weave, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.4)).save(path)


def register() -> None:
    """Lets cloth_meshes build, show and export these kinds like its own."""
    if getattr(cm, "_panels", False):
        return
    cm._panels = True
    own_sheet, own_paint = cm.sheet, cm.paint_map
    for kind in ANCHORS:
        cm.KINDS[kind] = lambda kind=kind: sheet(kind)["grid"]
    cm.sheet = lambda kind: sheet(kind) if kind in ANCHORS else own_sheet(kind)
    cm.paint_map = lambda path, hem=True, coat=False, kind="": paint(path, kind) if kind in ANCHORS else own_paint(path, hem, coat, kind)


register()
