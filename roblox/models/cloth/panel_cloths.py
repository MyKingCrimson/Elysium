"""Coats, aprons, pleats and tails for the female armours: straight cloth panels hung round the hips, sewn into one simulated cloth.

Purpose: every female version has its own hem (owner, Dec 22), and none is a round gown. A panel is a few bone columns; two
neighbours start at the same pinned point, which ClothSolver reads as a split, as in petal_cloths.py. ScarfCape hangs from the neck; the PELTS are whole hides down the back.
Dependencies: numpy, Pillow, petal_cloths.py (the outline of the hips), cloth_meshes.py (adds its kinds to KINDS, wraps sheet() and paint_map()).
Public API: PANELS, PELTS, SLEEVES, ANCHORS, register().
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
    wide: float = 0.0  # studs across, for a cloth that does not hang from the hips
    tablets: tuple = ()  # stone sewn on the cloth: (from, to across -1..1, how many, how many carry a name, their seed); one between every two bone rows, so the cloth bends and the stone doesn't


BRICK = -1  # as the number of names of a tablet: fire brick instead of slate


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
    # his Wolf and Alpha Wolf: the same rider's coat, edged with the pack's fur, and to the ankle with the old leader's scars
    "PackCoat": Cloth(5, tails(lo=40, hi=178, left=1.90, right=1.90, grow=1.18, flare=0.23, cols=4, look="furred", dye="#55544F", thread="#A8A49C", pleats=(0.17, 0.38))),
    "ScarCoat": Cloth(6, tails(lo=40, hi=178, left=1.92, right=1.92, grow=1.18, flare=0.23, cols=4, look="scars", dye="#2E2A2C", thread="#B8B4B8", pleats=(0.17, 0.38))),
    # his Uruk: the tufted wool of the river kings, tier under tier, open over the shins
    "TuftedSkirt": Cloth(6, (Panel(34, 326, 1.70, 1.70, grow=1.14, flare=0.40, cols=12, look="fleece", dye="#CDBE9C", thread="#F2E8CE"),)),
    # his Thane: the quilted skirt he was buried in, sewn up wherever it gave way
    "MendedSkirt": Cloth(4, tails(lo=36, hi=178, left=1.34, right=1.34, grow=1.18, flare=0.24, cols=4, look="mended", dye="#4A4238", thread="#A8906A", pleats=(0.17, 0.38))),
    # his Mourner: grey linen to the ankle, the hem burnt
    "CinderRobe": Cloth(6, tails(lo=36, hi=178, left=1.86, right=1.86, grow=1.20, flare=0.30, cols=5, look="burnt", dye="#6E6A66", thread="#1C1A18", pleats=(0.17, 0.38, 0.62))),
    # his Appointed Hour: a robe ruled like a ledger, every edge bound in silver
    "RuledRobe": Cloth(6, tails(lo=36, hi=178, left=1.88, right=1.88, grow=1.18, flare=0.27, cols=5, look="ruled", dye="#242226", thread="#A9ACB4", pleats=(0.17, 0.38, 0.62))),
    # his Drowning Light: a robe of ribbed fin to the ankle, pearls down every edge
    "FinRobe": Cloth(6, tails(lo=36, hi=178, left=1.88, right=1.88, grow=1.20, flare=0.30, cols=5, look="fins", dye="#1C586A", thread="#DCEBE8")),
    # his First Flame: white wool to the ankle, the hem alight
    "EmberRobe": Cloth(6, tails(lo=36, hi=178, left=1.86, right=1.86, grow=1.20, flare=0.30, cols=5, look="flames", dye="#CDC2AC", thread="#C8541E", pleats=(0.17, 0.38, 0.62))),
    # his Born Between: the left tail belongs to the sea, the right one to the wild
    "ClaimedSkirt": Cloth(4, tuple(replace(p, look=look, dye=dye, thread=thread) for p, look, dye, thread in zip(tails(lo=36, hi=178, left=1.40, right=1.40, grow=1.18, flare=0.24, cols=4, pleats=()), ("waves", "leaves"), ("#2A4E70", "#4F6A3C"), ("#BFE0E0", "#A6C088")))),
    # his Crimson King's Harness: black cloth to the ankle, an arcade of pointed arches round the hem
    "ArcadeRobe": Cloth(6, tails(lo=36, hi=178, left=1.86, right=1.86, grow=1.18, flare=0.28, cols=5, look="arcade", dye="#2C2830", thread="#A8A0B0", pleats=(0.17, 0.38))),
    # his Nail-Warden: a giant's hide cut down to size, its turned-up hem nailed fast
    "NailedHide": Cloth(4, tails(lo=34, hi=178, left=1.42, right=1.42, grow=1.18, flare=0.25, cols=4, look="nailed", dye="#6B5540", thread="#A89C90")),
    # his Odin-Unit: porcelain plates in place of a skirt, mended with gold
    "PorcelainSkirt": Cloth(4, (*pair(lo=26, hi=74, left=0.72, right=0.80, grow=1.06, flare=0.22, look="porcelain", dye="#D9DBDD", thread="#B98A34"), *pair(lo=76, hi=126, left=0.82, right=0.90, grow=1.06, flare=0.25, look="porcelain", dye="#D9DBDD", thread="#B98A34"), *pair(lo=128, hi=179, left=0.92, right=0.98, grow=1.06, flare=0.27, look="porcelain", dye="#D9DBDD", thread="#B98A34"))),
    # his Coachman: heavy green cloth, piped in gold, a row of coins down each edge
    "BoxCoat": Cloth(6, tails(lo=40, hi=178, left=1.92, right=1.92, grow=1.18, flare=0.23, cols=4, look="coins", dye="#2A4236", thread="#B08A3C", pleats=(0.30, 0.50))),
    # his Unnamed King: pale silk to the ankle, golden twigs sewn up from the hem
    "TwigRobe": Cloth(6, tails(lo=36, hi=178, left=1.86, right=1.86, grow=1.20, flare=0.30, cols=5, look="garland", dye="#C2C2BC", thread="#B08A3C", pleats=(0.17, 0.62))),
    # his Shed Scale: a skirt of keeled scales to the knee
    "ShedSkirt": Cloth(4, tails(lo=36, hi=178, left=1.40, right=1.40, grow=1.18, flare=0.25, cols=4, look="wyrm", dye="#5E3024", thread="#D08A54")),
    # his Wall Paladin: a quilted surcoat to the ankle, open in front beside its own tabard, the Wall's sun low on that
    "SunSurcoat": Cloth(6, (*tails(lo=44, hi=178, left=1.78, right=1.78, grow=1.18, flare=0.28, cols=4, look="sun", dye="#C8BC9C", thread="#B8903A", pleats=(0.17, 0.38)), Panel(-30, 30, 1.66, 1.66, grow=1.08, flare=0.24, cols=3, look="sun", dye="#D2C7A8", thread="#B8903A"))),
    # his Wall of Names (Lumengard, the keepers of Thanatos): a violet skirt to the shin, short tablets of slate sewn on it in four hanging rows, the lowest still empty
    "NamesSkirt": Cloth(6, (*(replace(q, tablets=((-0.94, -0.24, 4, 2, 5),) if q.lo < 180 else ((0.24, 0.94, 4, 2, 6),)) for q in pair(lo=26, hi=100, left=1.74, right=1.76, grow=1.12, flare=0.30, cols=4, look="plain", dye="#4C3668", thread="#33244E")),
                           *pair(lo=98, hi=162, left=1.76, right=1.80, grow=1.16, flare=0.34, cols=4, look="plain", dye="#4C3668", thread="#33244E", folds=4, depth=0.05),
                           Panel(152, 208, 1.62, 1.62, grow=1.0, flare=0.38, out=0.09, cols=2, look="plain", dye="#4C3668", thread="#33244E", tablets=((-0.90, 0.90, 5, 3, 7),)),
                           Panel(-34, 34, 1.56, 1.56, grow=1.0, flare=0.36, out=0.09, cols=2, look="plain", dye="#4C3668", thread="#33244E", tablets=((-0.90, 0.90, 5, 3, 8),)))),
    # his Furnace (Agni): a scorched hide apron in front, fire tiles sewn on leather at the sides and behind
    "ForgeApron": Cloth(6, (Panel(-42, 42, 1.62, 1.62, grow=1.05, flare=0.30, out=0.07, cols=4, look="scorched", dye="#86301F", thread="#D08A6A"), *pair(lo=44, hi=112, left=1.10, right=1.14, grow=1.14, flare=0.30, cols=3, look="plain", dye="#4E3226", thread="#35211A", tablets=((-0.95, -0.03, 5, BRICK, 1), (0.03, 0.95, 5, BRICK, 2))),
                          Panel(113, 247, 1.24, 1.24, grow=1.16, flare=0.34, cols=5, look="plain", dye="#4E3226", thread="#35211A", tablets=((-0.97, -0.52, 5, BRICK, 4), (-0.48, -0.02, 5, BRICK, 5), (0.02, 0.48, 5, BRICK, 6), (0.52, 0.97, 5, BRICK, 7))))),
    # his Bells (Asthopholes): white cloth in even folds under the plates, a stole with the bell on it before and behind
    "BellSkirt": Cloth(6, (*pair(lo=18, hi=98, left=1.52, right=1.52, grow=1.20, flare=0.42, cols=4, look="bellhem", dye="#D9D5CA", thread="#5F6F86", folds=6, depth=0.045), *pair(lo=96, hi=162, left=1.52, right=1.52, grow=1.20, flare=0.42, cols=4, look="bellhem", dye="#D9D5CA", thread="#5F6F86", folds=5, depth=0.045),
                          Panel(-22, 22, 1.74, 1.74, grow=1.05, flare=0.46, out=0.10, cols=3, tip=0.10, look="bellhem", dye="#E2DED3", thread="#5F6F86"), Panel(154, 206, 1.74, 1.74, grow=1.05, flare=0.46, out=0.10, cols=3, tip=0.10, look="bellhem", dye="#E2DED3", thread="#5F6F86"))),
    # his Wheel (the Warden of the Way): a road coat, open in front, one closed cloth behind, bound in leather
    "RoadCoat": Cloth(6, (*pair(lo=15, hi=97, left=1.72, right=1.76, grow=1.16, flare=0.30, cols=4, look="bound", dye="#35548C", thread="#CDB184", folds=2, depth=0.03), Panel(95, 265, 1.76, 1.76, grow=1.18, flare=0.34, cols=8, look="bound", dye="#35548C", thread="#CDB184", folds=5, depth=0.045))),
    # his Garden (Aranyi): furrowed green all round, before and behind a narrow tabard with the browplate's diamond
    "FurrowSkirt": Cloth(6, (*pair(lo=16, hi=98, left=1.60, right=1.64, grow=1.20, flare=0.40, cols=4, look="furrows", dye="#46593A", thread="#5F7547", folds=4, depth=0.04), *pair(lo=96, hi=164, left=1.64, right=1.64, grow=1.20, flare=0.40, cols=4, look="furrows", dye="#46593A", thread="#5F7547", folds=4, depth=0.04),
                           Panel(-23, 23, 1.70, 1.70, grow=1.05, flare=0.44, out=0.10, cols=3, tip=0.14, look="browdiamond", dye="#33432A", thread="#CDBB8A"), Panel(154, 206, 1.70, 1.70, grow=1.05, flare=0.44, out=0.10, cols=3, tip=0.14, look="browdiamond", dye="#33432A", thread="#CDBB8A"))),
    # his Nets (Thalasys): sailcloth sewn from strips, a net hung over the left thigh
    "SailSkirt": Cloth(6, (Panel(-94, -4, 1.60, 1.56, grow=1.20, flare=0.36, cols=4, look="sailseams", dye="#BDB08F", thread="#6E6044", folds=3, depth=0.035), Panel(4, 94, 1.56, 1.60, grow=1.20, flare=0.36, cols=4, look="netted", dye="#BDB08F", thread="#4A3A28", folds=3, depth=0.035),
                         Panel(92, 268, 1.60, 1.60, grow=1.20, flare=0.40, cols=8, look="sailseams", dye="#BDB08F", thread="#6E6044", folds=6, depth=0.035))),
    # his Keep (the Inquisition of Lumengard): a grey coat closed like a wall, two lines at the hem and nothing else
    "KeepCoat": Cloth(6, (*pair(lo=1, hi=92, left=1.86, right=1.86, grow=1.08, flare=0.20, cols=4, look="hemline", dye="#26282C", thread="#5E6166", folds=3, depth=0.03), *pair(lo=90, hi=179, left=1.86, right=1.86, grow=1.10, flare=0.26, cols=4, look="hemline", dye="#26282C", thread="#5E6166", folds=3, depth=0.03))),
    # his Inquisitor: the coat of the seal, lined in red, a row of iron buttons down each pleat
    "OathCoat": Cloth(6, tails(lo=34, hi=178, left=1.92, right=1.92, grow=1.18, flare=0.25, cols=4, look="seal", dye="#26232A", thread="#7E2430", pleats=(0.17, 0.38))),
    # his Viatic Pilgrim: a coat to the shin, every coin of the road stitched to its hem
    "CoinCoat": Cloth(5, tails(lo=36, hi=178, left=1.62, right=1.62, grow=1.20, flare=0.28, cols=4, look="tokens", dye="#8E7450", thread="#5E6B58", pleats=(0.17, 0.38))),
    # his Leviathan: oilskin to the shin, the calf's ribs laced across it
    "RibCoat": Cloth(5, tails(lo=34, hi=178, left=1.62, right=1.62, grow=1.18, flare=0.27, cols=5, look="ribs", dye="#2F5254", thread="#C8BC9C")),
    # his Storm Wall: rows of copper tiles to the knee, split for the stairs
    "TileSkirt": Cloth(4, tails(lo=34, hi=178, left=1.30, right=1.30, grow=1.20, flare=0.30, cols=4, look="tiles", dye="#4E8A74", thread="#A8603A")),
    # his Astorre: bands of runes, square to the knee, a narrower one before
    "RuneApron": Cloth(4, (*tails(lo=40, hi=178, left=1.30, right=1.30, grow=1.14, flare=0.28, cols=4, look="runebands", dye="#5A4A3C", thread="#B07A34"), Panel(-32, 32, 1.36, 1.36, grow=1.04, flare=0.24, cols=3, look="runebands", dye="#4C4A50", thread="#B07A34"))),
    # his Fell-Legion: a long black coat, rib bones down its open edges, green thread in the seams
    "BoneCoat": Cloth(6, tails(lo=34, hi=178, left=1.90, right=1.90, grow=1.18, flare=0.27, cols=5, look="fell", dye="#262D2A", thread="#3C9A66", pleats=(0.17, 0.38))),
    # his Vessina: a courtier's coat, full pleats behind, lace along the hem
    "LaceCoat": Cloth(6, tails(lo=36, hi=178, left=1.84, right=1.84, grow=1.22, flare=0.32, cols=5, look="lacehem", dye="#6A2234", thread="#C9A25A", pleats=(0.17, 0.38, 0.62))),
    # his Arrendell: living leaves to the knee
    "LeafSkirt": Cloth(4, tails(lo=34, hi=178, left=1.42, right=1.42, grow=1.20, flare=0.30, cols=5, look="leaves", dye="#5A7F36", thread="#CFE69A")),
    # his Aesir: a bronze scale coat to the shin, blue wool under its last row
    "BronzeCoat": Cloth(5, tails(lo=34, hi=178, left=1.58, right=1.58, grow=1.18, flare=0.27, cols=5, look="bronze", dye="#8E6230", thread="#E8BC74")),
    # his Gladiator: leather tongues with bronze plates, deep enough to cover the thigh, and the long end of a red sash before
    "TonguedKilt": Cloth(4, (*tails(lo=32, hi=178, left=1.16, right=1.16, grow=1.20, flare=0.28, cols=5, look="pteruges", dye="#6A4026", thread="#C99A4E"), Panel(-26, 22, 1.52, 1.52, grow=0.96, flare=0.24, cols=3, look="sash", dye="#8A2A22", thread="#C99A4E"))),
    # her Bear: a slim coat of green felt to the ankle, a row of claws over the hem
    "ClawCoat": Cloth(7, (*pair(lo=6, hi=90, left=1.72, right=1.74, grow=1.04, flare=0.16, look="claws", dye="#2F5048", thread="#B99A6E"), *pair(lo=92, hi=179, left=1.74, right=1.76, grow=1.04, flare=0.20, look="claws", dye="#2F5048", thread="#B99A6E"))),
    # her Moonmarked: open in front, the hem one long crescent from the hip to the calf, the month along it in tin
    "CrescentCoat": Cloth(7, (*pair(lo=20, hi=100, left=0.42, right=1.22, grow=1.24, flare=0.36, look="moons", dye="#5E7086", thread="#C4CCDA", folds=2, depth=0.04), *pair(lo=98, hi=179, left=1.20, right=1.74, grow=1.30, flare=0.44, out=0.02, look="moons", dye="#5E7086", thread="#C4CCDA", folds=2, depth=0.04))),
    # her Wolf: a short coat, open in front, edged with the wolf's own fur
    "WolfCoat": Cloth(4, (*pair(lo=12, hi=92, left=0.62, right=0.76, grow=1.16, flare=0.28, look="furred", dye="#4A4A48", thread="#A8A49C"), *pair(lo=94, hi=179, left=0.78, right=0.70, grow=1.16, flare=0.28, look="furred", dye="#4A4A48", thread="#A8A49C"))),
    # her Alpha Wolf: a long narrow black coat, the three scars of the old leader sewn into its hem
    "AlphaCoat": Cloth(7, (*pair(lo=5, hi=90, left=1.70, right=1.76, grow=1.03, flare=0.15, look="scars", dye="#2C282C", thread="#B8B4B8"), *pair(lo=92, hi=179, left=1.76, right=1.80, grow=1.04, flare=0.20, look="scars", dye="#2C282C", thread="#B8B4B8"))),
    # her Uruk: a skirt of fleece in tiers, one lock under the other
    "FleeceSkirt": Cloth(6, (Panel(-88, 88, 1.40, 1.40, grow=1.18, flare=0.36, cols=5, look="fleece", dye="#CDBE9C", thread="#F2E8CE"), Panel(92, 268, 1.44, 1.44, grow=1.20, flare=0.40, cols=5, look="fleece", dye="#CDBE9C", thread="#F2E8CE"))),
    # her Long Grudge: what is left of a quilted arming skirt
    "GrudgeSkirt": Cloth(4, (*pair(lo=5, hi=90, left=0.86, right=0.78, grow=1.14, flare=0.30, look="quilt", dye="#4A4238", thread="#8A6A48"), *pair(lo=94, hi=179, left=0.80, right=0.88, grow=1.14, flare=0.30, look="quilt", dye="#4A4238", thread="#8A6A48"))),
    # her Mourner: long grey linen, the hem burnt
    "AshRobe": Cloth(7, (*pair(lo=6, hi=90, left=1.78, right=1.74, grow=1.12, flare=0.26, look="burnt", dye="#6E6A66", thread="#1C1A18", folds=3, depth=0.04), *pair(lo=92, hi=146, left=1.70, right=1.50, grow=1.06, flare=0.14, look="burnt", dye="#6E6A66", thread="#1C1A18", folds=3, depth=0.04))),
    # her Furnace: small fire tiles sewn in courses on leather to the knee, and over them a smith's apron cut away to her right, its foot scorched black
    "FurnaceLadySkirt": Cloth(6, (Panel(-56, 32, 1.74, 1.16, grow=1.06, flare=0.30, out=0.06, cols=4, tip=0.06, look="scorched", dye="#86301F", thread="#D08A6A", folds=2, depth=0.03),
                                  *pair(lo=49, hi=113, left=1.16, right=1.20, grow=1.18, flare=0.34, cols=3, look="plain", dye="#4E3226", thread="#35211A", tablets=((-0.95, -0.03, 5, BRICK, 1), (0.03, 0.95, 5, BRICK, 2))), Panel(27, 50, 1.14, 1.16, grow=1.16, flare=0.32, cols=2, look="plain", dye="#4E3226", thread="#35211A", tablets=((-0.90, 0.90, 5, BRICK, 3),)),
                                  Panel(114, 246, 1.22, 1.22, grow=1.20, flare=0.40, cols=5, look="plain", dye="#4E3226", thread="#35211A", tablets=((-0.97, -0.52, 5, BRICK, 4), (-0.48, -0.02, 5, BRICK, 5), (0.02, 0.48, 5, BRICK, 6), (0.52, 0.97, 5, BRICK, 7))))),
    # her Garden: a skirt ploughed in green furrows, open over the shins, and a pale seed pouch before it
    "GardenLadySkirt": Cloth(7, (Panel(-36, 36, 0.86, 0.86, grow=0.92, flare=0.46, out=0.10, cols=4, tip=0.16, look="bound", dye="#D8CCAE", thread="#8E7A54", folds=2, depth=0.03), *pair(lo=24, hi=92, left=1.66, right=1.78, grow=1.22, flare=0.42, cols=5, look="furrows", dye="#46593A", thread="#5F7547", folds=4, depth=0.04), Panel(90, 270, 1.78, 1.78, grow=1.22, flare=0.46, cols=9, look="furrows", dye="#46593A", thread="#5F7547", folds=7, depth=0.04))),
    # her Nets: sea-green wool, a net thrown over it with corks along its edge
    "NetsLadySkirt": Cloth(7, (*pair(lo=5, hi=92, left=1.60, right=1.76, grow=1.18, flare=0.40, cols=5, look="netted", dye="#256F68", thread="#C9AE78", folds=3, depth=0.04), Panel(90, 270, 1.76, 1.76, grow=1.20, flare=0.44, cols=9, look="netted", dye="#256F68", thread="#C9AE78", folds=5, depth=0.04))),
    # her Wheel: a waggoner's blue skirt, and over both hips the canvas of the cover, tier on tier on its hoops
    "WayLadySkirt": Cloth(7, (*pair(lo=2, hi=46, left=1.72, right=1.74, grow=1.16, flare=0.36, cols=3, look="plain", dye="#35548C", thread="#22365C", folds=2, depth=0.04), *pair(lo=42, hi=100, left=1.30, right=1.34, grow=1.14, flare=0.40, out=0.05, cols=4, look="hooped", dye="#9A8A68", thread="#6E4A2A"), *pair(lo=95, hi=182, left=1.80, right=1.80, grow=1.20, flare=0.44, cols=5, look="plain", dye="#35548C", thread="#22365C", folds=5, depth=0.05))),
    # her Bells: white wool to the ankle, a cloister of pointed windows round the hem between two bands of silver, the ends of the stole before it
    "BellsLadySkirt": Cloth(7, (Panel(-27, 27, 1.02, 1.02, grow=0.96, flare=0.30, out=0.10, cols=3, look="bells", dye="#E4E3DC", thread="#5F82B4"), *pair(lo=6, hi=92, left=1.84, right=1.88, grow=1.24, flare=0.46, cols=5, look="cloister", dye="#DAD9D3", thread="#6F8FBC", folds=3, depth=0.03), Panel(90, 270, 1.88, 1.88, grow=1.26, flare=0.50, cols=9, look="cloister", dye="#DAD9D3", thread="#6F8FBC", folds=5, depth=0.03))),
    # her Keep: the Inquisition's long grey coat, shut down the front with the last six of its twelve clasps
    "KeepLadyCoat": Cloth(7, (Panel(-30, 30, 1.84, 1.84, grow=1.16, flare=0.36, out=0.06, cols=4, look="clasped", dye="#494B50", thread="#8E9196"), *pair(lo=24, hi=92, left=1.84, right=1.86, grow=1.20, flare=0.40, cols=4, look="coathem", dye="#5C5E63", thread="#34363A", folds=2, depth=0.03), *pair(lo=90, hi=181, left=1.86, right=1.88, grow=1.22, flare=0.42, cols=5, look="coathem", dye="#5C5E63", thread="#34363A", folds=3, depth=0.04))),
    # the order's harness (Lumengard, second design): a surcoat skirt split for riding, a narrow tabard before it
    "NamesOrderSkirt": Cloth(7, (Panel(-20, 20, 1.78, 1.78, grow=1.10, flare=0.34, out=0.07, cols=2, tip=0.12, look="wedgebands", dye="#3C2A54", thread="#B9B2CC"), *pair(lo=48, hi=98, left=1.74, right=1.80, grow=1.24, flare=0.42, cols=4, look="coathem", dye="#4C3668", thread="#2C1E42", folds=4, depth=0.05), *pair(lo=96, hi=181, left=1.80, right=1.84, grow=1.20, flare=0.44, cols=5, look="coathem", dye="#4C3668", thread="#2C1E42", folds=4, depth=0.05))),
    "FurnaceOrderSkirt": Cloth(7, (Panel(-20, 20, 1.60, 1.60, grow=1.10, flare=0.34, out=0.07, cols=2, tip=0.08, look="scorched", dye="#6E2A1E", thread="#C98A62", folds=2, depth=0.03), *pair(lo=52, hi=98, left=1.70, right=1.76, grow=1.24, flare=0.40, cols=4, look="coathem", dye="#7C2F24", thread="#3E1610", folds=4, depth=0.05), *pair(lo=96, hi=181, left=1.76, right=1.80, grow=1.20, flare=0.42, cols=5, look="coathem", dye="#7C2F24", thread="#3E1610", folds=4, depth=0.05))),
    # her Wall of Names: tablets of slate hung from the belt, before, at both hips and behind, over violet cloth to the ankle; their lowest rows have no name yet
    "NamesLadySkirt": Cloth(7, (Panel(-25, 25, 1.76, 1.76, grow=1.02, flare=0.34, out=0.06, cols=2, look="plain", dye="#4C3668", thread="#33244E", tablets=((-0.92, 0.92, 6, 4, 11),)), *pair(lo=22, hi=40, left=1.88, right=1.88, grow=1.20, flare=0.34, cols=2, look="plain", dye="#4C3668", thread="#33244E", folds=2, depth=0.04),
                               *(replace(q, tablets=((-0.92, 0.92, 6, 4, 12 + (q.lo > 180)),)) for q in pair(lo=37, hi=68, left=1.36, right=1.36, grow=1.02, flare=0.30, out=0.06, cols=2, look="plain", dye="#4C3668", thread="#33244E")), *pair(lo=65, hi=154, left=1.88, right=1.92, grow=1.20, flare=0.42, cols=5, look="plain", dye="#4C3668", thread="#33244E", folds=6, depth=0.05),
                               Panel(150, 210, 1.80, 1.80, grow=1.02, flare=0.44, out=0.06, cols=2, look="plain", dye="#4C3668", thread="#33244E", tablets=((-0.90, 0.90, 6, 4, 14),)))),
    # her Appointed Hour: a straight coat to the ankle, ruled like a ledger
    "HourCoat": Cloth(7, (*pair(lo=2, hi=90, left=1.90, right=1.90, grow=1.02, flare=0.12, look="ruled", dye="#242226", thread="#A9ACB4"), *pair(lo=91, hi=179, left=1.90, right=1.90, grow=1.03, flare=0.16, look="ruled", dye="#242226", thread="#A9ACB4"))),
    # her Drowning Light: fins opening one over the other from the front to a long tail behind, each edged with pearls
    "FinSkirt": Cloth(7, (*pair(lo=10, hi=66, left=0.62, right=1.06, grow=1.26, flare=0.38, look="fins", dye="#1F6474", thread="#DCEBE8"), *pair(lo=62, hi=124, left=1.02, right=1.46, grow=1.26, flare=0.42, out=0.04, look="fins", dye="#1C586A", thread="#DCEBE8"), *pair(lo=120, hi=181, left=1.42, right=1.92, grow=1.28, flare=0.48, out=0.08, look="fins", dye="#184A5C", thread="#DCEBE8"))),
    # her First Flame: a long white robe whose hem burns, under the end of a tall stole
    "FlameRobe": Cloth(7, (*pair(lo=17, hi=92, left=1.84, right=1.84, grow=1.14, flare=0.36, look="flames", dye="#CDC2AC", thread="#C8541E", folds=3, depth=0.04), Panel(94, 266, 1.88, 1.88, grow=1.22, flare=0.46, cols=5, look="flames", dye="#CDC2AC", thread="#C8541E", folds=5, depth=0.04), Panel(-19, 19, 1.66, 1.66, grow=1.16, flare=0.40, out=0.03, cols=3, tip=0.10, look="stole", dye="#A8431C", thread="#D89A44"))),
    # her Born Between: one long wave falls down her left leg; on the other the leaves are armour
    "WaveSkirt": Cloth(7, (Panel(4, 96, 0.80, 1.72, grow=1.26, flare=0.40, cols=4, look="waves", dye="#2A4E70", thread="#BFE0E0", folds=3, depth=0.05), Panel(94, 186, 1.74, 1.86, grow=1.30, flare=0.48, out=0.02, cols=4, look="waves", dye="#2A4E70", thread="#BFE0E0", folds=3, depth=0.05), Panel(184, 262, 1.50, 0.70, grow=1.16, flare=0.34, cols=3, look="leaves", dye="#4F6A3C", thread="#A6C088"))),
    # her Crimson King's Harness: narrow gores between silver ribs, opening over wine cloth like buttresses
    "ButtressSkirt": Cloth(6, (*pair(lo=5, hi=64, left=1.02, right=1.30, grow=1.30, flare=0.44, tip=0.12, look="gothic", dye="#2C2830", thread="#A8A0B0"), *pair(lo=64, hi=122, left=1.30, right=1.50, grow=1.30, flare=0.44, out=0.03, tip=0.12, look="gothic", dye="#2C2830", thread="#A8A0B0"), *pair(lo=122, hi=180, left=1.50, right=1.66, grow=1.30, flare=0.46, out=0.06, tip=0.12, look="gothic", dye="#2C2830", thread="#A8A0B0"))),
    # her Nail-Warden: a giant's coat folded up to her size; the turned-up hem is nailed fast and one side laps far over the other
    "GiantCoat": Cloth(5, (Panel(-40, 96, 1.62, 1.44, grow=1.18, flare=0.36, out=0.05, cols=5, look="nailed", dye="#6B5540", thread="#A89C90"), Panel(100, 260, 1.62, 1.62, grow=1.20, flare=0.42, cols=5, look="nailed", dye="#6B5540", thread="#A89C90"), Panel(264, 344, 1.44, 1.20, grow=1.12, flare=0.30, cols=4, look="nailed", dye="#5C4836", thread="#A89C90"))),
    # her Odin-Unit: two narrow tails behind, the only cloth it was given
    "UnitTails": Cloth(6, (*pair(lo=140, hi=176, left=1.30, right=1.72, grow=1.10, flare=0.34, look="circuit", dye="#D4D6D8", thread="#B98A34"),)),
    # her Coachman: a driving coat to the ankle, split before and behind for the box, coins down both edges
    "DrivingCoat": Cloth(7, (*pair(lo=5, hi=90, left=1.86, right=1.88, grow=1.20, flare=0.40, cols=4, look="coins", dye="#2A4236", thread="#B08A3C", folds=2, depth=0.04), *pair(lo=92, hi=178, left=1.90, right=1.92, grow=1.30, flare=0.52, cols=4, look="coins", dye="#2A4236", thread="#B08A3C", folds=3, depth=0.05))),
    # her Unnamed King: an open robe of silver cloth, gold leaves climbing from its hem
    "KingRobe": Cloth(7, (*pair(lo=24, hi=104, left=1.80, right=1.88, grow=1.24, flare=0.44, cols=4, look="garland", dye="#C2C2BC", thread="#B08A3C", folds=3, depth=0.05), Panel(106, 254, 1.88, 1.88, grow=1.26, flare=0.50, cols=5, look="garland", dye="#C2C2BC", thread="#B08A3C", folds=5, depth=0.05))),
    # her Shed Scale: the cast skin worn as a coat, short in front, long behind, its hem torn into points
    "WyrmCoat": Cloth(6, (*pair(lo=8, hi=66, left=0.62, right=1.02, grow=1.14, flare=0.30, tip=0.14, look="wyrm", dye="#5E3024", thread="#D08A54"), *pair(lo=66, hi=122, left=1.02, right=1.44, grow=1.20, flare=0.38, tip=0.16, look="wyrm", dye="#5E3024", thread="#D08A54"), *pair(lo=122, hi=180, left=1.44, right=1.72, grow=1.24, flare=0.44, tip=0.18, look="wyrm", dye="#5E3024", thread="#D08A54"))),
    # her Wall Paladin: a quilted surcoat to the ankle, split at both sides, the Wall's sun low on the front
    "WallSurcoat": Cloth(7, (Panel(-80, 80, 1.84, 1.84, grow=1.18, flare=0.38, cols=5, look="sun", dye="#C8BC9C", thread="#B8903A", folds=3, depth=0.03), Panel(84, 276, 1.88, 1.88, grow=1.22, flare=0.46, cols=5, look="sun", dye="#C8BC9C", thread="#B8903A", folds=4, depth=0.03))),
    # her Inquisitor: narrow black tails, split before, behind and at the sides, lined in red
    "SealCoat": Cloth(7, (*pair(lo=6, hi=84, left=1.90, right=1.90, grow=1.04, flare=0.20, cols=4, look="seal", dye="#26232A", thread="#7E2430"), *pair(lo=88, hi=178, left=1.90, right=1.94, grow=1.08, flare=0.28, cols=4, look="seal", dye="#26232A", thread="#7E2430"))),
    # her Viatic Pilgrim: a striped travelling skirt, rows of bronze discs stitched to its hem
    "DiscSkirt": Cloth(6, (Panel(-70, 70, 1.44, 1.44, grow=1.24, flare=0.40, cols=5, look="tokens", dye="#8E7450", thread="#5E6B58", folds=5, depth=0.05), Panel(74, 286, 1.50, 1.50, grow=1.26, flare=0.46, cols=5, look="tokens", dye="#8E7450", thread="#5E6B58", folds=7, depth=0.05))),
    # her Leviathan: the open coat goes on below the belt, rib after rib laced to oilskin
    "OilSkirt": Cloth(7, (*pair(lo=30, hi=104, left=1.56, right=1.70, grow=1.20, flare=0.40, cols=4, look="ribs", dye="#2F5254", thread="#C8BC9C"), *pair(lo=106, hi=180, left=1.70, right=1.80, grow=1.24, flare=0.46, cols=4, look="ribs", dye="#2F5254", thread="#C8BC9C"))),
    # her StormWall: the skirt of the bell, copper tiles down to the knee
    "TileBell": Cloth(5, (Panel(-60, 60, 0.98, 0.98, grow=1.34, flare=0.62, cols=5, look="tiles", dye="#4E8A74", thread="#A8603A"), *pair(lo=60, hi=180, left=0.98, right=1.04, grow=1.36, flare=0.64, cols=5, look="tiles", dye="#4E8A74", thread="#A8603A"))),
    # her Astorre: four bands of runes, one below the other, wide and square to the knee
    "RuneKilt": Cloth(5, (Panel(-34, 34, 1.16, 1.16, grow=1.10, flare=0.36, out=0.06, cols=3, look="runebands", dye="#4C4A50", thread="#B07A34"), *pair(lo=36, hi=106, left=1.04, right=1.04, grow=1.20, flare=0.42, cols=4, look="runebands", dye="#5A4A3C", thread="#B07A34"), Panel(108, 252, 1.10, 1.10, grow=1.24, flare=0.44, cols=5, look="runebands", dye="#4C4A50", thread="#B07A34"))),
    # her Fell-Legion: a parade coat to the ankle, green thread in every seam, rib bones down its open edges
    "ParadeCoat": Cloth(7, (*pair(lo=8, hi=92, left=1.86, right=1.88, grow=1.12, flare=0.32, cols=4, look="fell", dye="#262D2A", thread="#3C9A66"), *pair(lo=92, hi=178, left=1.88, right=1.92, grow=1.22, flare=0.44, cols=4, look="fell", dye="#262D2A", thread="#3C9A66"))),
    # her Vessina: a wine skirt drawn up on her right with a rose, long on the other side, lace along the hem
    "PinnedSkirt": Cloth(7, (Panel(-32, 100, 0.66, 1.72, grow=1.32, flare=0.46, cols=6, look="lacehem", dye="#6A2234", thread="#C9A25A", folds=6, depth=0.06), Panel(100, 230, 1.74, 1.86, grow=1.30, flare=0.54, cols=6, look="lacehem", dye="#6A2234", thread="#C9A25A", folds=6, depth=0.06), Panel(230, 326, 1.76, 0.66, grow=1.28, flare=0.46, cols=5, look="lacehem", dye="#6A2234", thread="#C9A25A", folds=5, depth=0.06))),
    # her Arrendell: a skirt of living leaves, winding down from her left hip in one long turn
    "LivingSkirt": Cloth(6, (Panel(-60, 40, 1.34, 0.86, grow=1.24, flare=0.40, out=0.05, cols=4, tip=0.08, look="leaves", dye="#5A7F36", thread="#CFE69A"), Panel(42, 150, 1.10, 1.46, grow=1.26, flare=0.42, cols=4, tip=0.08, look="leaves", dye="#4E7032", thread="#B8DC80"), Panel(152, 298, 1.56, 1.76, grow=1.28, flare=0.46, cols=5, tip=0.08, look="leaves", dye="#5A7F36", thread="#CFE69A"))),
    # her Aesir: the scale coat to the knee, split for riding, blue wool under its hem
    "ScaleCoat": Cloth(6, (*pair(lo=6, hi=90, left=1.30, right=1.34, grow=1.18, flare=0.36, cols=4, look="bronze", dye="#8E6230", thread="#E8BC74"), *pair(lo=90, hi=178, left=1.34, right=1.38, grow=1.22, flare=0.42, cols=4, look="bronze", dye="#8E6230", thread="#E8BC74"))),
    # her Gladiator: a kilt of leather tongues with bronze plates, and the long end of her sash
    "PlatedKilt": Cloth(6, (Panel(-88, 88, 0.92, 0.92, grow=1.24, flare=0.40, cols=6, look="pteruges", dye="#6A4026", thread="#C99A4E"), Panel(92, 268, 0.96, 0.96, grow=1.26, flare=0.44, cols=6, look="pteruges", dye="#6A4026", thread="#C99A4E"), Panel(-62, -36, 1.62, 1.70, grow=1.30, flare=0.44, out=0.17, cols=3, tip=0.08, look="sash", dye="#8A2A22", thread="#D8A850"))),
}
RISE = 0.24  # they hang from just under the belt, so a thigh raised in a sprint lifts them instead of passing through their top edge
TAILS_RISE = 0.14  # a coat open in front stays clear of the thighs, and higher up its edge would show above the belt behind


def raised(cloth: Cloth) -> Cloth:
    rise = TAILS_RISE if cloth.panels[0].back else RISE
    return replace(cloth, lift=cloth.lift + rise, panels=tuple(replace(p, left=p.left + rise, right=p.right + rise) for p in cloth.panels))


PANELS = {kind: raised(cloth) for kind, cloth in PANELS.items()}
SCARF = Panel(0, 0, 2.35, 2.35, look="scarf", dye=GREEN, thread="#E0C070")  # Copper's scarf: one tail down the back from the left shoulder

# the Medium, Light and Mystic skirts of the eleven metals: the metal's own drawing, cut three ways
METAL_LOOKS = {  # drawing, dye and thread of each metal's cloth, folds, and how its gown is cut
    "Copper": ("woven", OCHRE, "#4E7A62", 3, "crossed"),
    "Iron": ("nailed", "#7A3A2E", "#8C8882", 0, "aprons"),
    "Steel": ("piped", "#3C528A", "#C8A24A", 2, "petals"),
    "ColdIron": ("furred", "#5E6C7C", "#E6E2D8", 2, "closed"),
    "CrimsonSteel": ("piped", "#3A2A2E", "#A8323A", 3, "swallow"),
    "Mithral": ("vine", "#8FA486", "#E9F0EE", 2, "petals"),
    "Adamantine": ("wedgebands", "#5E4632", "#3E7A5E", 0, "aprons"),
    "Silver": ("stars", "#2A2E42", "#D6DCEA", 0, "swallow"),
    "Gold": ("pleats", "#D9CBA6", "#C08E2E", 9, "aprons"),
    "Platinum": ("scaled", "#5E4064", "#D8D4D0", 0, "closed"),
    "Obsidian": ("shards", "#4E4A58", "#B0A2D8", 2, "crossed"),
}


def gown(cut: str, look: dict) -> tuple[Panel, ...]:
    """The long skirts of the Mystic sets. All end just clear of the ground."""
    if cut == "closed":  # a full robe, open only down the front
        return (*pair(lo=6, hi=92, left=1.86, right=1.90, grow=1.24, flare=0.44, cols=4, **look), *pair(lo=92, hi=179, left=1.90, right=1.94, grow=1.28, flare=0.52, cols=4, **look))
    if cut == "aprons":  # one broad panel before and one behind, narrow ones at the hips
        return (Panel(-44, 44, 1.88, 1.88, grow=1.20, flare=0.42, cols=4, **look), *pair(lo=50, hi=128, left=1.62, right=1.62, grow=1.16, flare=0.32, cols=3, **look), Panel(134, 226, 1.94, 1.94, grow=1.24, flare=0.50, cols=4, **look))
    if cut == "petals":  # eight pointed panels
        return (Panel(-24, 24, 1.70, 1.70, grow=1.24, flare=0.40, tip=0.20, **look), *pair(lo=24, hi=74, left=1.60, right=1.60, grow=1.24, flare=0.42, tip=0.26, **look), *pair(lo=74, hi=126, left=1.60, right=1.66, grow=1.24, flare=0.44, tip=0.26, **look), Panel(126, 234, 1.72, 1.72, grow=1.20, flare=0.50, cols=5, tip=0.22, **look))
    if cut == "swallow":  # knee high in front, sweeping down to two long points behind
        return (*pair(lo=5, hi=88, left=1.20, right=1.66, grow=1.18, flare=0.38, cols=4, **look), *pair(lo=88, hi=179, left=1.66, right=1.98, grow=1.18, flare=0.52, cols=4, **look))
    # crossed: one side lies over the other and climbs to the right hip
    return (Panel(-70, 34, 1.10, 1.88, grow=1.16, flare=0.42, out=0.05, cols=5, **look), Panel(34, 140, 1.88, 1.90, grow=1.22, flare=0.44, cols=5, **look), Panel(140, 290, 1.90, 1.62, grow=1.22, flare=0.46, cols=6, **look))


for _metal, (_look, _dye, _thread, _folds, _cut) in METAL_LOOKS.items():
    _own = dict(look=_look, dye=_dye, thread=_thread, folds=_folds, depth=0.035)
    PANELS[f"{_metal}MedLadySkirt"] = Cloth(4, (*pair(lo=4, hi=88, left=0.96, right=1.04, grow=1.16, flare=0.28, cols=3, **_own), *pair(lo=91, hi=179, left=1.06, right=1.14, grow=1.18, flare=0.32, cols=3, **_own)))  # a coat's skirt to the knee, four panels
    PANELS[f"{_metal}DexLadySkirt"] = Cloth(4, (*pair(lo=62, hi=112, left=0.66, right=0.96, grow=1.08, flare=0.24, cols=3, **_own), *pair(lo=116, hi=179, left=1.10, right=1.30, grow=1.06, flare=0.30, cols=3, **_own)))  # two short tails, the thighs free
    PANELS[f"{_metal}ArcaneLadySkirt"] = Cloth(7, gown(_cut, _own))

LILAC = "#BBAAC4"
PANELS |= {  # his Light and Mystic suits with a cut of their own (armour_cutsuits.py)
    # Copper, light: only the two ends of the sash, on his left
    "CopperDexSkirt": Cloth(5, (Panel(24, 42, 1.12, 1.30, grow=1.25, flare=0.36, out=0.10, look="woven", dye="#4E7A62", thread="#D8A44E"), Panel(42, 60, 1.46, 1.34, grow=1.25, flare=0.34, out=0.08, look="woven", dye="#4E7A62", thread="#D8A44E"))),
    # Copper, mystic: one long cloth lapped over in front, the green border climbing with it to the right hip
    "CopperArcaneSkirt": Cloth(6, (Panel(-74, 36, 1.18, 1.88, grow=1.16, flare=0.40, out=0.06, cols=5, look="woven", dye=OCHRE, thread="#4E7A62", folds=4, depth=0.05), Panel(36, 160, 1.88, 1.90, grow=1.18, flare=0.42, cols=5, look="woven", dye=OCHRE, thread="#4E7A62", folds=5, depth=0.05), Panel(160, 286, 1.90, 1.80, grow=1.18, flare=0.42, cols=5, look="woven", dye=OCHRE, thread="#4E7A62", folds=5, depth=0.05))),
    # Crimson, light: the jacket's skirt cut on the slant, short on the right and long on the left where it closes
    "CrimsonSteelDexSkirt": Cloth(5, (Panel(-84, 40, 0.62, 1.44, grow=1.08, flare=0.28, out=0.05, cols=5, look="piped", dye="#3A2A2E", thread="#A8323A"), Panel(40, 178, 1.40, 0.84, grow=1.10, flare=0.30, cols=6, look="piped", dye="#3A2A2E", thread="#A8323A"), Panel(182, 274, 0.84, 0.62, grow=1.10, flare=0.28, cols=4, look="piped", dye="#3A2A2E", thread="#A8323A"))),
    # Crimson, mystic: broad panels to the shin, each cut to one long point, a shorter red one between every two
    "CrimsonSteelArcaneSkirt": Cloth(6, (*pair(lo=1, hi=42, left=1.30, right=1.34, grow=1.10, flare=0.28, tip=0.58, look="piped", dye="#3A2A2E", thread="#A8323A"), *pair(lo=43, hi=72, left=1.10, right=1.10, grow=1.10, flare=0.28, tip=0.46, cols=2, look="piped", dye="#5E1E28", thread="#C8505A"), *pair(lo=73, hi=108, left=1.34, right=1.34, grow=1.10, flare=0.30, tip=0.58, look="piped", dye="#3A2A2E", thread="#A8323A"), *pair(lo=109, hi=138, left=1.12, right=1.12, grow=1.10, flare=0.30, tip=0.46, cols=2, look="piped", dye="#5E1E28", thread="#C8505A"), *pair(lo=139, hi=179, left=1.38, right=1.42, grow=1.10, flare=0.32, tip=0.58, look="piped", dye="#3A2A2E", thread="#A8323A"))),
    # Platinum, light: a tailcoat's tails, nothing before the thighs
    "PlatinumDexSkirt": Cloth(6, tails(lo=92, hi=178, left=0.86, right=1.86, grow=1.04, flare=0.26, cols=4, look="piped", dye="#5E3E64", thread="#D8D4D0", pleats=(0.42,))),
    # Platinum, mystic: the robe to the ankle, open beside the two ends of the stole, a window in each
    "PlatinumArcaneSkirt": Cloth(6, (Panel(-9, 9, 1.80, 1.80, grow=1.10, flare=0.32, cols=2, look="piped", dye="#4E3254", thread="#D8D4D0"), *pair(lo=10, hi=44, left=1.62, right=1.62, grow=1.12, flare=0.36, out=0.03, cols=3, look="chapel", dye="#A895B2", thread="#DDD9D6"), *pair(lo=45, hi=108, left=1.80, right=1.84, grow=1.18, flare=0.36, cols=4, look="piped", dye="#4E3254", thread="#D8D4D0", folds=4, depth=0.05), Panel(109, 251, 1.86, 1.86, grow=1.18, flare=0.40, cols=6, look="piped", dye="#4E3254", thread="#D8D4D0", folds=7, depth=0.05))),
}
PANELS |= {  # the rest of his Light and Mystic suits (armour_cutsuits_two.py)
    # Steel, light: the riding coat to the shin, open over both knees, split behind for the saddle
    "SteelDexSkirt": Cloth(6, (*pair(lo=36, hi=104, left=1.62, right=1.68, grow=1.12, flare=0.34, cols=4, look="piped", dye="#2C4070", thread="#C8A24A"), *pair(lo=104, hi=178, left=1.68, right=1.72, grow=1.12, flare=0.36, cols=4, look="piped", dye="#2C4070", thread="#C8A24A"))),
    # Iron, light: the apron goes on to the shins in one broad hide, nothing behind
    "IronDexSkirt": Cloth(6, (Panel(-76, 76, 1.62, 1.62, grow=1.02, flare=0.17, out=0.07, cols=6, tip=0.05, look="nailed", dye="#4E4138", thread="#A08C78"),)),
    # Iron, mystic: the tabard straight down before and behind, dark folds at the sides
    "IronArcaneSkirt": Cloth(6, (Panel(-52, 52, 1.84, 1.84, grow=1.02, flare=0.34, out=0.06, cols=4, look="nailed", dye="#7C3A2C", thread="#66615E"), *pair(lo=48, hi=144, left=1.76, right=1.76, grow=1.12, flare=0.30, cols=5, look="plain", dye="#3A1E18", thread="#66615E", folds=6, depth=0.05), Panel(140, 220, 1.88, 1.88, grow=1.02, flare=0.40, out=0.06, cols=4, look="nailed", dye="#7C3A2C", thread="#66615E"))),
    # Cold Iron, light: the fur coat goes on wrapping, heavy to below the knee
    "ColdIronDexSkirt": Cloth(5, (Panel(-60, 44, 0.66, 0.90, grow=1.14, flare=0.32, out=0.07, cols=5, look="furred", dye="#5C666E", thread="#E6E0D2"), Panel(44, 180, 1.40, 1.46, grow=1.16, flare=0.36, cols=6, look="furred", dye="#5C666E", thread="#E6E0D2"), Panel(180, 300, 1.46, 1.20, grow=1.16, flare=0.36, cols=6, look="furred", dye="#5C666E", thread="#E6E0D2"))),
    # Cold Iron, mystic: the long coat, open in front over a slate gown
    "ColdIronArcaneSkirt": Cloth(6, (Panel(-26, 26, 1.80, 1.80, grow=1.10, flare=0.30, cols=3, look="plain", dye="#4A5664", thread="#A9B4BE", folds=4, depth=0.04), *pair(lo=18, hi=96, left=1.86, right=1.88, grow=1.18, flare=0.38, out=0.06, cols=4, look="furred", dye="#B0A690", thread="#EFE9DA"), Panel(96, 264, 1.90, 1.90, grow=1.18, flare=0.44, out=0.06, cols=6, look="furred", dye="#B0A690", thread="#EFE9DA", folds=5, depth=0.045))),
    # Adamantine, light: the vest's skirt in four square flaps
    "AdamantineDexSkirt": Cloth(4, (*pair(lo=8, hi=84, left=0.66, right=0.70, grow=1.05, flare=0.24, cols=4, look="piped", dye="#443E38", thread="#4E7A66"), *pair(lo=92, hi=174, left=0.72, right=0.72, grow=1.05, flare=0.26, cols=4, look="piped", dye="#443E38", thread="#4E7A66"))),
    # Adamantine, mystic: the stole's two bands to the shin over an earth robe
    "AdamantineArcaneSkirt": Cloth(6, (Panel(-20, 20, 1.84, 1.84, grow=1.08, flare=0.30, cols=3, look="plain", dye="#6E5038", thread="#4A6A58", folds=3, depth=0.04), *pair(lo=18, hi=58, left=1.66, right=1.66, grow=1.03, flare=0.38, out=0.06, cols=3, look="wedgebands", dye="#2E2825", thread="#5E9A80"), *pair(lo=54, hi=116, left=1.84, right=1.86, grow=1.14, flare=0.34, cols=4, look="plain", dye="#6E5038", thread="#4A6A58", folds=4, depth=0.05), Panel(116, 244, 1.88, 1.88, grow=1.16, flare=0.40, cols=5, look="plain", dye="#6E5038", thread="#4A6A58", folds=7, depth=0.05))),
    # Silver, light: the slim coat to the knee, open in front and behind, stars at its foot
    "SilverDexSkirt": Cloth(5, (*pair(lo=14, hi=92, left=1.24, right=1.34, grow=1.06, flare=0.22, cols=4, look="stars", dye="#2A2E42", thread="#D6DCEA"), *pair(lo=92, hi=178, left=1.34, right=1.46, grow=1.08, flare=0.28, cols=4, look="stars", dye="#2A2E42", thread="#D6DCEA"))),
    # Silver, mystic: a plain round gown under the cape
    "SilverArcaneSkirt": Cloth(6, tuple(Panel(-60 + 120 * k, 60 + 120 * k, 1.88, 1.88, grow=1.18, flare=0.40, cols=5, look="piped", dye="#40465E", thread="#D6DCEA", folds=6, depth=0.055) for k in range(3))),
    # Gold, light: the pleated kilt, the sash's end hanging on his left hip
    "GoldDexSkirt": Cloth(5, (Panel(26, 56, 1.30, 1.44, grow=1.08, flare=0.36, out=0.07, cols=3, look="pleats", dye="#A8772A", thread="#F0D08A", folds=4, depth=0.035), Panel(-90, 30, 1.00, 1.00, grow=1.18, flare=0.32, cols=6, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=13, depth=0.035), Panel(52, 270, 1.00, 1.00, grow=1.18, flare=0.36, cols=9, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=23, depth=0.035))),
    # Gold, mystic: fine pleats to the floor, a black and gold fall in the middle
    "GoldArcaneSkirt": Cloth(6, (Panel(-16, 16, 1.70, 1.70, grow=1.04, flare=0.42, out=0.06, cols=3, look="scaled", dye="#3A3428", thread="#E0B45A"), *pair(lo=10, hi=92, left=1.86, right=1.86, grow=1.16, flare=0.36, cols=5, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=9, depth=0.04), Panel(92, 268, 1.88, 1.88, grow=1.18, flare=0.42, cols=8, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=20, depth=0.04))),
    # Obsidian, light: the straps' loose ends, no two alike
    "ObsidianDexSkirt": Cloth(5, tuple(Panel(lo, hi, a, b, grow=0.94, flare=0.24, out=0.05 * (k % 2), cols=2, look="hide" if k % 3 == 1 else "plain", dye=("#4F4E50", "#28262C", "#77747A")[k % 3], thread="#A8A4AE") for k, (lo, hi, a, b) in enumerate(((22, 50, 0.70, 0.96), (52, 80, 1.30, 1.06), (88, 118, 0.80, 0.62), (124, 150, 1.12, 1.34), (156, 180, 0.76, 0.98), (188, 214, 1.44, 1.16), (220, 248, 0.74, 0.92), (254, 280, 1.20, 0.94), (288, 322, 0.58, 0.82))))),
    # Obsidian, mystic: torn lengths of soot, char and ash
    "ObsidianArcaneSkirt": Cloth(6, tuple(Panel(lo, hi, a, b, grow=1.14, flare=0.38, out=0.06 * (k % 2), cols=3, tip=0.12, look="burnt", dye=("#38353C", "#5A565C", "#77747A")[k % 3], thread="#1A181C", folds=3, depth=0.05) for k, (lo, hi, a, b) in enumerate(((-28, 30, 1.46, 1.74), (24, 84, 1.80, 1.50), (78, 136, 1.56, 1.82), (130, 186, 1.86, 1.62), (180, 238, 1.66, 1.84), (232, 290, 1.78, 1.46), (284, 338, 1.54, 1.78))))),
    # Mithral, light: two rows of the jerkin's leaves, the second showing between the first
    "MithralDexSkirt": Cloth(4, tuple(Panel(-28 + 40 * k, 14 + 40 * k, long, long, grow=1.10, flare=0.28, out=0.05 * (k % 2), cols=3, tip=0.30 * long / 0.60, look="leaves", dye=("#5A6B4A", "#74906C")[k % 2], thread="#C6D6BC") for k, long in enumerate((0.72, 0.56, 0.72, 0.68, 0.98, 0.84, 0.90, 0.56, 0.72)))),  # a third longer behind
    # Mithral, mystic: a plain sage robe under the cloak
    "MithralArcaneSkirt": Cloth(6, (Panel(-60, 60, 1.84, 1.84, grow=1.18, flare=0.36, cols=5, look="piped", dye="#94A488", thread="#E9F0EE", folds=5, depth=0.05), *pair(lo=60, hi=180, left=1.86, right=1.86, grow=1.18, flare=0.38, cols=5, look="plain", dye="#94A488", thread="#E9F0EE", folds=6, depth=0.05))),
}
PANELS |= {  # the metals whose Light and Mystic suits have a cut of their own (armour_ladies_cutsuits.py)
    # Copper, light: the waistcoat's short skirts, and the two ends of the sash on her left
    "CopperDexLadySkirt": Cloth(5, (Panel(20, 40, 1.10, 1.30, grow=1.25, flare=0.36, out=0.10, look="woven", dye="#4E7A62", thread="#D8A44E"), Panel(40, 58, 1.42, 1.30, grow=1.25, flare=0.34, out=0.08, look="woven", dye="#4E7A62", thread="#D8A44E"), Panel(62, 298, 0.62, 0.62, grow=1.16, flare=0.36, cols=7, look="woven", dye="#6E4A32", thread="#C98A4A", folds=5, depth=0.04))),
    # Copper, mystic: the robe goes on lapping, a green edge down the overlap
    "CopperArcaneLadySkirt": Cloth(7, (Panel(-66, 30, 1.30, 1.90, grow=1.18, flare=0.40, out=0.06, cols=5, look="woven", dye=OCHRE, thread="#4E7A62", folds=2, depth=0.035), Panel(30, 150, 1.90, 1.92, grow=1.18, flare=0.42, cols=5, look="woven", dye=OCHRE, thread="#4E7A62", folds=3, depth=0.035), Panel(150, 294, 1.92, 1.86, grow=1.18, flare=0.42, cols=6, look="woven", dye=OCHRE, thread="#4E7A62", folds=3, depth=0.035))),
    # Crimson, light: the legs are free; only two narrow swallow points behind
    "CrimsonSteelDexLadySkirt": Cloth(5, pair(lo=140, hi=177, left=1.02, right=1.40, grow=0.80, flare=0.26, tip=0.16, look="piped", dye="#3A2A2E", thread="#A8323A")),
    # Crimson, mystic: eight narrow panels, each cut to a long point
    "CrimsonSteelArcaneLadySkirt": Cloth(7, (*pair(lo=1, hi=48, left=1.22, right=1.28, grow=1.06, flare=0.22, tip=0.52, look="piped", dye="#3A2A2E", thread="#A8323A"), *pair(lo=46, hi=93, left=1.28, right=1.32, grow=1.06, flare=0.24, tip=0.52, look="piped", dye="#5E1E28", thread="#C8505A"), *pair(lo=91, hi=138, left=1.32, right=1.36, grow=1.06, flare=0.26, tip=0.52, look="piped", dye="#3A2A2E", thread="#A8323A"), *pair(lo=136, hi=179, left=1.36, right=1.40, grow=1.06, flare=0.28, tip=0.52, look="piped", dye="#5E1E28", thread="#C8505A"))),
    # Platinum, light: two long tails
    "PlatinumDexLadySkirt": Cloth(7, pair(lo=112, hi=177, left=1.20, right=1.90, grow=0.74, flare=0.34, cols=4, look="piped", dye="#5E4064", thread="#D8D4D0")),
    # Platinum, mystic: the gown opens in front over a lilac petticoat
    "PlatinumArcaneLadySkirt": Cloth(7, (Panel(-34, 34, 1.86, 1.86, grow=1.26, flare=0.36, cols=4, look="scaled", dye=LILAC, thread="#EDEBE6", folds=5, depth=0.035), *pair(lo=22, hi=100, left=1.80, right=1.90, grow=1.24, flare=0.50, out=0.06, cols=4, look="piped", dye="#5E4064", thread="#D8D4D0"), Panel(100, 260, 1.92, 1.92, grow=1.24, flare=0.54, out=0.06, cols=6, look="piped", dye="#5E4064", thread="#D8D4D0", folds=4, depth=0.04))),
    # Steel, light: the riding coat's skirts, split behind for the saddle
    "SteelDexLadySkirt": Cloth(5, (*pair(lo=26, hi=100, left=0.98, right=1.16, grow=1.16, flare=0.34, cols=4, look="piped", dye="#3C528A", thread="#C8A24A"), *pair(lo=100, hi=178, left=1.16, right=1.24, grow=1.18, flare=0.40, cols=4, look="piped", dye="#3C528A", thread="#C8A24A"))),
    # Iron, light: only the leather apron, long in front and round to the hips
    "IronDexLadySkirt": Cloth(6, (Panel(-60, 60, 1.52, 1.52, grow=1.06, flare=0.26, cols=6, tip=0.06, look="nailed", dye="#6A4A34", thread="#8C8882"),)),
    # Iron, mystic: the tabard falls straight before and behind, dark cloth at the sides
    "IronArcaneLadySkirt": Cloth(7, (Panel(-50, 50, 1.90, 1.90, grow=1.02, flare=0.32, out=0.05, cols=4, look="nailed", dye="#7A3A2E", thread="#8C8882"), *pair(lo=44, hi=136, left=1.74, right=1.74, grow=1.10, flare=0.24, cols=5, look="plain", dye="#4A4038", thread="#85766A", folds=5, depth=0.04), Panel(130, 230, 1.92, 1.92, grow=1.02, flare=0.36, out=0.05, cols=4, look="nailed", dye="#7A3A2E", thread="#8C8882"))),
    # Cold Iron, light: the jacket's short skirt goes on wrapping, deep fur at its foot
    "ColdIronDexLadySkirt": Cloth(4, (Panel(-70, 46, 0.62, 0.92, grow=1.12, flare=0.26, out=0.06, cols=5, look="furred", dye="#5E6C7C", thread="#E6E2D8"), Panel(46, 290, 0.84, 0.70, grow=1.14, flare=0.30, cols=8, look="furred", dye="#5E6C7C", thread="#E6E2D8"))),
    # Cold Iron, mystic: the long pale coat, open only in front
    "ColdIronArcaneLadySkirt": Cloth(7, (*pair(lo=4, hi=92, left=1.86, right=1.90, grow=1.18, flare=0.38, cols=4, look="furred", dye="#BDB29C", thread="#F2EDE0"), Panel(92, 268, 1.92, 1.92, grow=1.18, flare=0.46, cols=6, look="furred", dye="#BDB29C", thread="#F2EDE0", folds=4, depth=0.04))),
    # Silver, light: one long slanting tail on the side of the half cape
    "SilverDexLadySkirt": Cloth(6, (Panel(48, 176, 0.72, 1.62, grow=1.08, flare=0.40, cols=6, look="stars", dye="#2A2E42", thread="#D6DCEA", folds=4, depth=0.05), Panel(180, 262, 0.80, 0.44, grow=1.06, flare=0.26, cols=4, look="stars", dye="#2A2E42", thread="#D6DCEA"))),
    # Silver, mystic: a plain round gown, silver only at its foot
    "SilverArcaneLadySkirt": Cloth(7, (Panel(-60, 60, 1.88, 1.88, grow=1.20, flare=0.38, cols=5, look="piped", dye="#3D4360", thread="#D6DCEA", folds=5, depth=0.05), Panel(60, 180, 1.88, 1.92, grow=1.20, flare=0.44, cols=5, look="piped", dye="#3D4360", thread="#D6DCEA", folds=5, depth=0.05), Panel(180, 300, 1.92, 1.88, grow=1.20, flare=0.44, cols=5, look="piped", dye="#3D4360", thread="#D6DCEA", folds=5, depth=0.05))),
    # Gold, light: a short pleated kilt, the blue sash's end hanging long at her right hip
    "GoldDexLadySkirt": Cloth(6, (Panel(-54, -10, 1.66, 1.46, grow=1.02, flare=0.36, out=0.05, cols=4, look="pleats", dye="#2F4F86", thread="#D9A73E", folds=5, depth=0.035), Panel(-90, -52, 0.92, 0.92, grow=1.16, flare=0.30, cols=4, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=5, depth=0.03), Panel(-14, 90, 0.92, 0.92, grow=1.16, flare=0.30, cols=6, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=11, depth=0.03), Panel(90, 270, 0.96, 0.96, grow=1.16, flare=0.34, cols=8, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=17, depth=0.03))),
    # Gold, mystic: pleated linen to the ground, a gold and blue fall down the middle
    "GoldArcaneLadySkirt": Cloth(7, (Panel(-21, 21, 1.80, 1.80, grow=1.06, flare=0.40, out=0.05, cols=3, look="scaled", dye="#2F4F86", thread="#E4B24A"), *pair(lo=17, hi=90, left=1.88, right=1.88, grow=1.16, flare=0.36, cols=4, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=8, depth=0.035), Panel(90, 270, 1.92, 1.92, grow=1.18, flare=0.44, cols=8, look="pleats", dye="#D9CBA6", thread="#C08E2E", folds=19, depth=0.035))),
    # Adamantine, light: two square tool flaps at the hips
    "AdamantineDexLadySkirt": Cloth(4, (*pair(lo=52, hi=104, left=0.86, right=0.86, grow=1.02, flare=0.22, cols=3, look="piped", dye="#5E4632", thread="#3E7A5E"), Panel(140, 220, 0.70, 0.70, grow=1.04, flare=0.24, cols=4, look="piped", dye="#5E4632", thread="#3E7A5E"))),
    # Adamantine, mystic: the stole's two square ends to the knee, over a plain robe
    "AdamantineArcaneLadySkirt": Cloth(7, (Panel(-9, 9, 1.84, 1.84, grow=1.04, flare=0.30, cols=2, look="plain", dye="#6E5038", thread="#4A6A58"), *pair(lo=7, hi=42, left=1.80, right=1.80, grow=1.03, flare=0.38, out=0.05, cols=3, look="wedgebands", dye="#3A2C20", thread="#4E9A78"), *pair(lo=38, hi=92, left=1.88, right=1.88, grow=1.12, flare=0.34, cols=4, look="plain", dye="#6E5038", thread="#4A6A58", folds=4, depth=0.045), *pair(lo=90, hi=166, left=1.90, right=1.92, grow=1.14, flare=0.42, cols=4, look="plain", dye="#6E5038", thread="#4A6A58", folds=4, depth=0.045), Panel(161, 199, 1.84, 1.84, grow=1.03, flare=0.44, out=0.05, cols=3, look="wedgebands", dye="#3A2C20", thread="#4E9A78"))),
    # Obsidian, light: loose strap ends of every length
    "ObsidianDexLadySkirt": Cloth(5, tuple(Panel(lo, hi, a, b, grow=0.90, flare=0.26, out=0.04 * (k % 2), cols=2, look="plain", dye=("#4A4456", "#6A5A92", "#5C5666")[k % 3], thread="#B0A2D8") for k, (lo, hi, a, b) in enumerate(((36, 58, 0.62, 0.80), (62, 80, 1.24, 1.06), (92, 116, 0.70, 0.56), (122, 142, 1.04, 1.26), (150, 176, 0.74, 0.90), (184, 204, 1.34, 1.12), (212, 238, 0.66, 0.84), (246, 266, 1.02, 0.80), (276, 304, 0.52, 0.70))))),
    # Obsidian, mystic: torn panels, no two of one length
    "ObsidianArcaneLadySkirt": Cloth(7, tuple(Panel(lo, hi, a, b, grow=1.14, flare=0.40, out=0.05 * (k % 2), cols=3, tip=0.10, look="shards" if k % 2 else "plain", dye=("#4A4456", "#6B696B", "#5C5666")[k % 3], thread="#B0A2D8", folds=2, depth=0.04) for k, (lo, hi, a, b) in enumerate(((-28, 30, 1.50, 1.80), (24, 84, 1.86, 1.56), (78, 136, 1.62, 1.88), (130, 186, 1.90, 1.68), (180, 238, 1.72, 1.90), (232, 290, 1.84, 1.52), (284, 338, 1.60, 1.84))))),
    # Mithral, light: the tunic's last row of leaves, pointed all round
    "MithralDexLadySkirt": Cloth(4, tuple(Panel(-22 + 45 * k, 22 + 45 * k, 0.62, 0.62, grow=1.12, flare=0.30, out=0.05 * (k % 2), cols=3, tip=0.34, look="leaves", dye=("#6E8A68", "#8FA486")[k % 2], thread="#E9F0EE") for k in range(8))),
    # Mithral, mystic: a train of leaves over a pale gown
    "MithralArcaneLadySkirt": Cloth(7, (Panel(-50, 50, 1.86, 1.86, grow=1.18, flare=0.36, cols=5, look="vine", dye="#A8BCA0", thread="#E9F0EE", folds=3, depth=0.04), *pair(lo=44, hi=112, left=1.60, right=1.84, grow=1.20, flare=0.46, out=0.05, cols=4, look="leaves", dye="#6E8A68", thread="#DCE8D8"), Panel(106, 254, 1.94, 1.94, grow=1.20, flare=0.58, cols=7, look="leaves", dye="#7E9A78", thread="#DCE8D8"))),
}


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
    tail: float = 0.0  # studs the beast's tail hangs on below the middle
    side: float = 0.0  # studs its middle lies to her left
    depth: float = 0.0  # studs its folds stand open at the hem; how many there are is the drawing's `folds`
    points: int = 0  # the hem ends in so many points
    bow: float = 0.16  # how far its sides bend round the back
    twin: Panel | None = None  # a second strip, as far to her right as `side` puts the first one to her left


PELTS = {
    "BearPelt": Pelt(0.86, 1.02, 2.50, Panel(0, 0, 2.50, 2.50, cols=5, look="pelt", dye="#35231A", thread="#7A5A3E")),  # her Bear: the beast's back, down to the knee
    "WolfPelt": Pelt(0.74, 0.86, 2.30, Panel(0, 0, 2.30, 2.75, cols=5, look="pelt", dye="#5A5754", thread="#B4B0A8"), point=0.42, ragged=0.12, tail=0.45),  # her Wolf: head and back are one hide, the tail behind her knees
    "AlphaPelt": Pelt(0.78, 0.98, 2.75, Panel(0, 0, 2.75, 3.25, cols=5, look="pelt", dye="#8E8A86", thread="#F4F0E8"), flare=0.34, point=0.38, ragged=0.12, tail=0.50),  # her Alpha Wolf: the white one, trailing to the ankle
    "MendedCloak": Pelt(0.84, 1.10, 2.95, Panel(0, 0, 2.95, 2.95, cols=5, look="patched", dye="#4A4034", thread="#A8906A"), flare=0.30, point=0.06, ragged=0.10),  # her Long Grudge: more mending than cloak
    "LeafCloak": Pelt(0.96, 1.42, 3.25, Panel(0, 0, 3.25, 3.25, cols=5, look="leaves", dye="#5A5046", thread="#A6A19A"), flare=0.60, point=0.14, ragged=0.15),  # her Mourner: dead leaves almost to the ground
    "LeafTrain": Pelt(0.80, 1.24, 3.20, Panel(0, 0, 3.20, 3.20, cols=5, look="leaves", dye="#8FA398", thread="#D8B45E"), flare=0.50, point=-0.02, ragged=0.13),  # her Unnamed King: silver leaves edged in gold, just clear of the ground
    "WyrmTail": Pelt(0.44, 0.13, 3.05, Panel(0, 0, 3.05, 3.25, cols=5, look="spine", dye="#7E5440", thread="#D9C39A"), flare=0.62, point=0.08, ragged=0.0, tail=0.20),  # her Shed Scale: the skin of the spine, tapering into a tail
    "SealCape": Pelt(0.40, 0.66, 2.10, Panel(0, 0, 2.10, 2.10, cols=5, look="seal", dye="#221F25", thread="#7E2430"), flare=0.30, point=-0.04, ragged=0.0, side=0.52),  # her Inquisitor: a cape on the left shoulder only
    "FurMantle": Pelt(0.92, 1.04, 1.66, Panel(0, 0, 1.66, 1.66, cols=5, look="pelt", dye="#7E7466", thread="#E4DACA"), flare=0.26, point=0.16, ragged=0.12),  # her Aesir: deep fur to below the belt
}
PELTS |= {
    # his Uruk: the red cape behind the shawl, a woven border with the king's stepped towers all round
    "WovenCape": Pelt(0.52, 0.74, 2.62, Panel(0, 0, 2.62, 2.62, cols=5, look="towers", dye="#7E2F2A", thread="#C9A04A", folds=4, wide=1.30), flare=0.24, point=0.0, ragged=0.0, depth=0.07),
    # his Mourner: the leaves he kept, from the neck to the shin
    "LeafCape": Pelt(0.62, 0.86, 3.00, Panel(0, 0, 3.00, 3.00, cols=5, look="leaves", dye="#5A5046", thread="#A6A19A", wide=1.48), flare=0.30, point=0.06, ragged=0.15),
    # his Appointed Hour: the open book, ruled to its hem, one line not written out
    "RuledCape": Pelt(0.54, 0.78, 2.95, Panel(0, 0, 2.95, 2.95, cols=5, look="ruled", dye="#242226", thread="#A9ACB4", folds=4, wide=1.34), flare=0.24, point=0.0, ragged=0.0, depth=0.07),
    # his Drowning Light: one great fin, narrow at the neck, its ribs spreading to a pearled edge
    "FinCape": Pelt(0.34, 1.02, 2.62, Panel(0, 0, 2.62, 2.62, cols=5, look="fins", dye="#1F6474", thread="#DCEBE8", wide=1.60), flare=0.34, point=0.20, ragged=0.0),
    # his First Flame: ember red, burning upward from the hem
    "FlameCape": Pelt(0.52, 0.72, 2.66, Panel(0, 0, 2.66, 2.66, cols=5, look="flames", dye="#8E3A1C", thread="#D8782A", folds=4, wide=1.26), flare=0.22, point=-0.05, ragged=0.10, depth=0.07),
    # his Born Between: sea on the left, leaves on the right, a gold seam where they meet
    "ClaimedCape": Pelt(0.54, 0.80, 2.70, Panel(0, 0, 2.70, 2.70, cols=5, look="halves", dye="#2A4E70", thread="#BFE0E0", wide=1.36), flare=0.26, point=0.05, ragged=0.07),
    # his Crimson King's Harness: three church windows in wine glass, each ending in its point
    "WindowCape": Pelt(0.52, 0.80, 2.92, Panel(0, 0, 2.92, 2.92, cols=7, look="windows", dye="#2C2830", thread="#A8A0B0", wide=1.36), flare=0.30, point=0.0, ragged=0.0, points=3),
    # his Odin-Unit: two white straps from the shoulders
    "StrapCape": Pelt(0.19, 0.20, 2.55, Panel(0, 0, 2.55, 2.55, cols=3, look="strap", dye="#D4D6D8", thread="#B98A34", wide=0.40), lift=0.56, flare=0.14, point=0.0, ragged=0.0, side=0.36, bow=0.0, twin=Panel(20, 20, 2.55, 2.55, cols=3, look="strap", dye="#D4D6D8", thread="#B98A34", wide=0.40)),
    # his Unnamed King: a train of silver leaves edged in gold
    "TrainCape": Pelt(0.62, 1.04, 3.10, Panel(0, 0, 3.10, 3.10, cols=5, look="leaves", dye="#A6ACAE", thread="#D8B45E", wide=1.60), flare=0.42, point=0.02, ragged=0.13),
    # his Shed Scale: the skin of the spine running on as a tail
    "SpineCape": Pelt(0.36, 0.13, 2.90, Panel(0, 0, 2.90, 3.10, cols=5, look="spine", dye="#5E3024", thread="#D9C39A"), flare=0.34, point=0.08, ragged=0.0, tail=0.20, bow=0.02),
    # his Wall Paladin: quilted cream, the sun of Lumengard over the hem
    "SunCape": Pelt(0.54, 0.80, 2.95, Panel(-1, -1, 2.95, 2.95, cols=5, look="sun", dye="#C8BC9C", thread="#B8903A", folds=4, wide=1.36), flare=0.26, point=0.0, ragged=0.0, depth=0.05),
    # his Inquisitor: black, bound in red, buckled on under the collar
    "OathCape": Pelt(0.66, 0.94, 3.04, Panel(0, 0, 3.02, 3.02, cols=5, look="oath", dye="#221F25", thread="#7E2430", folds=5, wide=1.60), lift=0.86, off=0.84, flare=0.20, point=0.0, ragged=0.0, depth=0.06),
    # his Storm Wall: slate wool, a copper bolt sewn from shoulder to hem, clamped to both shoulders
    "StormCape": Pelt(0.66, 0.88, 2.72, Panel(0, 0, 2.66, 2.66, cols=5, look="bolt", dye="#2F4844", thread="#B8693E", folds=4, wide=1.54), lift=0.78, off=0.90, flare=0.20, point=0.0, ragged=0.0, depth=0.06),
    # his Fell-Legion: black, torn to three points, bones down both edges
    "BoneCape": Pelt(0.52, 0.82, 3.00, Panel(0, 0, 3.00, 3.00, cols=7, look="fell", dye="#222826", thread="#3C9A66", wide=1.36), flare=0.28, point=0.0, ragged=0.07, points=3),
    # his Aesir: blue wool with a woven border of runes
    "RuneCape": Pelt(0.52, 0.78, 2.70, Panel(0, 0, 2.70, 2.70, cols=5, look="runehem", dye="#34486E", thread="#D8A860", folds=4, wide=1.32), flare=0.24, point=0.0, ragged=0.0, depth=0.07),
    # his Gladiator: sand red, a laurel climbing from the hem
    "LaurelCape": Pelt(0.52, 0.76, 2.62, Panel(0, 0, 2.62, 2.62, cols=5, look="garland", dye="#8A2A22", thread="#D0A048", folds=4, wide=1.30), flare=0.24, point=0.0, ragged=0.0, depth=0.07),
}
PELTS |= {
    # his Obsidian, light: the torn end of the scarf, down the back from the left shoulder
    "TornScarf": Pelt(0.27, 0.36, 2.10, Panel(0, 0, 2.10, 2.10, cols=3, look="burnt", dye="#77747A", thread="#201E24", wide=0.66), flare=0.18, point=0.0, ragged=0.22, side=0.40, bow=0.02),
    # his Mithral, mystic: the long cloak, leaf over leaf from the shoulders to the heel
    "LeafMantle": Pelt(0.90, 1.22, 3.10, Panel(0, 0, 3.10, 3.10, cols=5, look="leaves", dye="#6E8A68", thread="#DCE8D8", wide=2.10), lift=0.74, off=0.76, flare=0.34, point=0.06, ragged=0.14),
}
CAPES = ("ScarfCape", *PELTS)


@dataclass(frozen=True)
class Sleeve:
    """A short cloak over the left arm: pinned under the shoulder cap from the chest round to the back, it hangs straight down past the elbow."""
    drawing: Panel
    long: float = 1.34
    front: float = 0.42  # how much shorter it is before the arm, so the forearm can swing
    ragged: float = 0.0
    lift: float = 0.34  # where it starts above the middle of the upper arm
    top: float = 0.52  # and how far out
    ribs: int = 0  # a wing: so many ribs, the skin drawn up between their tips


SLEEVES = {
    "ArmCloakMended": Sleeve(Panel(0, 0, 1.34, 1.34, cols=7, look="mended", dye="#4A4238", thread="#A8906A", folds=3, depth=0.13, wide=2.6), ragged=0.04),  # his Thane: more mending than cloak
    "ArmCloakAsh": Sleeve(Panel(0, 0, 1.34, 1.34, cols=7, look="burnt", dye="#6E6A66", thread="#1C1A18", folds=3, depth=0.10, wide=2.6), ragged=0.07),  # his Mourner: burnt linen
    "ArmCloakWing": Sleeve(Panel(0, 0, 1.40, 1.40, cols=7, look="wing", dye="#6E3E28", thread="#C99A66", wide=2.6), long=1.40, ribs=6),  # his Shed Scale: the skin of a wing over its long bones
    "ArmCloakRoad": Sleeve(Panel(0, 0, 1.34, 1.34, cols=7, look="tokens", dye="#7A5836", thread="#5E6B58", folds=3, depth=0.11, wide=2.6)),  # his Viatic Pilgrim: a blanket over one arm, coins along it
    "ArmCloakRib": Sleeve(Panel(0, 0, 1.36, 1.36, cols=7, look="wing", dye="#3E6A66", thread="#D6CBAC", wide=2.6), long=1.36, ribs=5),  # his Leviathan: one fin over its own bones
    "ArmCloakLace": Sleeve(Panel(0, 0, 1.62, 1.62, cols=7, look="lacehem", dye="#5A1C2C", thread="#C9A25A", folds=3, depth=0.12, wide=2.6), long=1.62, lift=0.66, top=0.74),  # his Vessina: a courtier's half cloak from the shoulder, lace along it
    "ArmCloakLeaf": Sleeve(Panel(0, 0, 1.36, 1.36, cols=7, look="leaves", dye="#4E7032", thread="#B8D880", wide=2.6), ragged=0.09),  # his Arrendell: a branch in full leaf
    "ArmCloakNight": Sleeve(Panel(0, 0, 1.44, 1.44, cols=7, look="stars", dye="#2A2E42", thread="#D6DCEA", folds=3, depth=0.11, wide=2.6), long=1.44),  # his Silver: half a cape with the night sky on it
}
ANCHORS = {**{kind: "LowerTorso" for kind in PANELS}, **{kind: "UpperTorso" for kind in CAPES}, **{kind: "UpperArm" for kind in SLEEVES}}


def sleeve_point(q: Sleeve, a: float, t: float):
    """Round the middle of the upper arm; its outer side is +X, the wearer's left."""
    deg = 118 + 98 * a  # from the outer front corner to behind the arm: before it the forearm comes up
    half = q.top + 0.20 * min(1.0, t / 0.22) ** 0.8 + 0.05 * t  # out over the cap's rim, then down
    s, c = math.sin(math.radians(deg)), -math.cos(math.radians(deg))
    k = half * (abs(s) ** 3.4 + abs(c) ** 3.4) ** (-1 / 3.4) + fold_at(q.drawing, a, t, q.drawing.depth)
    lock = math.sin(round((a + 1) * 12) * 12.9898) * 43758.5453 % 1
    long = q.long - q.front * max(0.0, min(1.0, (80 - deg) / 70)) - q.ragged * (0.4 + lock) * (round((a + 1) * 12) % 2) * t ** 3
    if q.ribs:
        at = (a + 1) / 2 * q.ribs % 1
        long -= 0.16 * math.sin(math.pi * at) * t ** 2
        k += 0.05 * (1 - math.sin(math.pi * at)) * min(1.0, 3 * t)  # the skin sinks between the bones
    return k * s, k * c, q.lift - long * t


def fold_at(p: Panel, a: float, t: float, depth: float) -> float:
    """Studs a round fold stands open: sewn flat at the top edge."""
    return depth * math.sin((a + 1) / 2 * math.pi * p.folds) ** 2 * min(1.0, max(0.0, t - 0.08) * 1.8) if p.folds else 0.0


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
    if q.points:
        long -= 0.22 * abs(((a + 1) / 2 * q.points) % 1 - 0.5) * 2 * t ** 4
    long += q.tail * math.exp(-((a / 0.17) ** 4)) * min(1.0, t * 1.2) ** 2
    wide = q.top + (q.foot - q.top) * t
    return q.side + a * wide, q.off + fold_at(q.drawing, a, t, q.depth) + q.flare * t - q.bow * a * a * (1 - 0.5 * t), q.lift - long * t - 0.10 * a * a * (1 - t)


TABLET_GAP, TABLET_OUT, SLATE_DYE = 0.09, 0.095, "#565264"  # share of a step left open between two tablets; studs one stands off its cloth


def tablet_boxes(p: Panel, rows: int, at, start: int, first: int):
    """The tablets of a panel as flat boxes, every corner tied to the bones of the cloth behind it: (verts, places on the panel, weights, faces)."""
    verts, places, weights, faces = [], [], [], []

    def tie(a, t):
        q, r = (a + 1) / 2 * (p.cols - 1), t * (rows - 1)
        c, k = min(int(q), p.cols - 2), min(int(r), rows - 2)
        tc, tr = q - c, r - k
        return {(start + c, k): (1 - tc) * (1 - tr), (start + c + 1, k): tc * (1 - tr), (start + c, k + 1): (1 - tc) * tr, (start + c + 1, k + 1): tc * tr}
    for a0, a1, count, _, _ in p.tablets:
        for k in range(count):
            t0, t1 = (k + TABLET_GAP / 2) / (rows - 1), (k + 1 - TABLET_GAP / 2) / (rows - 1)
            corners = [(a0, t0), (a1, t0), (a1, t1), (a0, t1)]
            foot = np.array([at(a, t) for a, t in corners])
            out = np.cross(foot[1] - foot[0], foot[3] - foot[0])
            out = out / np.linalg.norm(out) * (1 if out[:2] @ foot[:, :2].mean(0) > 0 else -1)
            front, back = foot + out * TABLET_OUT, foot - out * 0.01
            for quad, sunk in [((0, 1, 2, 3), (0, 0, 0, 0))] + [((i, i, (i + 1) % 4, (i + 1) % 4), (0, 1, 1, 0)) for i in range(4)]:  # its own corners for every side, so the edges stay sharp
                m = len(verts)
                n = first + m
                for i, deep in zip(quad, sunk):
                    verts.append(tuple(back[i] if deep else front[i]))
                    a, t = corners[i]
                    places.append((a + (0.03 if a == a0 else -0.03) * deep, t + (0.004 if t == t0 else -0.004) * deep))
                    weights.append(tie(a, t))
                turn = np.cross(np.subtract(verts[m + 1], verts[m]), np.subtract(verts[m + 3], verts[m]))
                mid = np.mean(verts[m:m + 4], axis=0) - foot.mean(0) - out * (TABLET_OUT * 0.4)
                faces.append((n, n + 1, n + 2, n + 3) if turn @ mid > 0 else (n + 3, n + 2, n + 1, n))
    return verts, places, weights, faces


def sheet(kind: str) -> dict:
    ring = rings()
    if kind == "ScarfCape":
        rows, jobs = 6, [(SCARF, scarf_point)]
    elif kind in PELTS:
        pelt = PELTS[kind]
        rows, jobs = 7, [(q.drawing, lambda a, t, q=q: pelt_point(q, a, t)) for q in ((pelt, replace(pelt, drawing=pelt.twin, side=-pelt.side)) if pelt.twin else (pelt,))]
    elif kind in SLEEVES:
        rows, jobs = 4, [(SLEEVES[kind].drawing, lambda a, t: sleeve_point(SLEEVES[kind], a, t))]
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
        stops = np.linspace(-1, 1, ACROSS * (n - 1) * (2 if p.folds > (3 if p.wide else 4) or p.look == "wing" else 1) + 1)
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
        if p.tablets:
            more, places, ties, quads = tablet_boxes(p, rows, at, start, len(verts))
            verts += more
            uvs += [((k + 0.5 + 0.485 * a) / len(jobs), 1 - t) for a, t in places]
            weights += ties
            faces += quads
    for (p, _), (q, _), c in zip(jobs, jobs[1:], seams[1:]):  # neighbours share their pinned point: that is a split
        if abs(q.lo - p.hi) < 6:
            grid[0][c - 1] = grid[0][c] = tuple((a + b) / 2 for a, b in zip(grid[0][c - 1], grid[0][c]))
    return {"grid": grid, "verts": verts, "uvs": uvs, "faces": faces, "weights": weights}


# ===================================================================================== the drawings
def wedge_signs(px, py, key):
    """0..1 on cuneiform signs, one to a cell: strokes pressed with a reed, a broad three-cornered head running out into a thin tail."""
    px, py = px / 1.32, py / 1.32

    def stroke(x0, y0, dx, dy, long):  # the head at (x0, y0), y down
        along, over = (px - x0) * dx + (py - y0) * dy, np.abs((px - x0) * dy - (py - y0) * dx)
        half = np.maximum(0.021 * (1 - along / 0.030), 0.0065 * (1 - 0.6 * along / long))
        return np.clip((half - over) / 0.004, 0, 1) * (along > 0) * (along < long)
    down, right = (0.0, 1.0), (1.0, 0.0)
    slant = (0.78, 0.62)
    signs = (((-0.022, -0.062, *down, 0.120), (0.024, -0.062, *down, 0.120)),
             ((-0.046, -0.036, *right, 0.092), (-0.046, 0.004, *right, 0.092), (-0.046, 0.044, *right, 0.092)),
             ((0.022, -0.062, *down, 0.122), (-0.048, -0.030, *right, 0.062), (-0.048, 0.024, *right, 0.062)),
             ((-0.044, -0.054, *slant, 0.066), (-0.044, 0.050, 0.78, -0.62, 0.066), (0.030, -0.062, *down, 0.120)),
             ((0.000, -0.004, *down, 0.064), (-0.046, -0.044, *right, 0.092)))
    which = np.floor(np.sin(key) * 43758.5 % 1 * len(signs))
    return np.max([(which == n) * np.max([stroke(*q) for q in sign], axis=0) for n, sign in enumerate(signs)], axis=0)


def slate_cells(p: Panel, rows: int, out: np.ndarray) -> np.ndarray:
    """Draws the tablets of a panel on its cloth: split slate, one row of names on each, the lowest still empty."""
    h, w = out.shape[:2]
    a, t = np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h)
    a, t = a / 0.97, t * (rows - 1)
    wide, step = w / STUD / 2 * 0.97, h / STUD / (rows - 1)  # studs per unit of a, and per tablet
    rng = np.random.default_rng(11)
    noise = lambda sx, sy: np.asarray(Image.fromarray((rng.random((max(int(h / STUD * sy), 2), max(int(w / STUD * sx), 2))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
    coarse, fine = noise(5, 5), noise(18, 18)
    for a0, a1, count, named, seed in p.tablets:
        k = np.floor(t)
        x, y = (a - (a0 + a1) / 2) * wide, (t - k - 0.5) * step
        half, tall = (a1 - a0) / 2 * wide, step * (1 - TABLET_GAP) / 2
        edge = np.minimum(half - np.abs(x), tall - np.abs(y))
        on = (k < count) & (edge > -0.012)
        near = (k < count) & (edge > -0.05)
        torn = edge + 0.030 * (coarse - 0.5) + 0.010 * (fine - 0.5)
        shade = (0.70 + 0.16 * coarse + 0.06 * fine) * np.where(torn < 0.014, 1.34, np.where(torn < 0.030, 1.14, np.where(torn < 0.036, 0.74, 1.0)))
        i_ = np.floor(x / 0.130 + 0.5)
        size = 1.12
        cut = np.maximum(wedge_signs((x / 0.130 + 0.5 - i_ - 0.5) * 0.130 / size, (y + 0.004) / size, i_ * 12.9 + k * 78.2 + seed), 0)
        reach = half - 0.07 - 0.20 * (np.sin(k * 39.3 + seed * 7.0) * 0.5 + 0.5) * (half > 0.2)
        ink = cut * (k < named) * (x < reach) * (x > -half + 0.055)
        if named == BRICK:  # one course of fire tiles, the joints moved over in every other row
            at_ = (x + half) / (2 * half) * 2 + 0.5 * (k % 2)
            joint = np.clip((0.013 - np.abs(at_ - np.round(at_)) * half) / 0.005, 0, 1) * (half - np.abs(x) > 0.02)
            one = (np.sin(np.round(at_ - 0.5) * 12.9 + k * 78.2 + seed * 3.7) * 43758.5) % 1
            clay = rgb("#99513A") * ((0.84 + 0.22 * coarse + 0.10 * fine) * np.where(one > 0.80, 0.62, 0.88 + 0.20 * one) * np.where(edge < 0.014, 1.18, 1.0) * (1 - 0.70 * joint))[..., None]
            out = np.where(on[..., None], clay, np.where(near[..., None], out * 0.62, out))
            continue
        rule = np.clip((0.007 - np.abs(np.abs(y) - tall + 0.045)) / 0.004, 0, 1) * (half - np.abs(x) > 0.05) * (y > 0)
        stone = rgb(SLATE_DYE) * (shade * (1 - 0.45 * rule))[..., None]
        dark = np.asarray(Image.fromarray((np.clip(ink, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))).astype(float)[..., None] / 255
        stone = stone * (1 - 0.55 * dark)
        stone = stone + (rgb("#CFC8DE") - stone) * np.clip(ink, 0, 1)[..., None]
        out = np.where(on[..., None], stone, np.where(near[..., None], out * 0.62, out))
    return out


def cell(p: Panel, ring: Ring) -> np.ndarray:
    """One panel laid flat, drawn in studs: x from its middle, y down from the hips."""
    if p.look == "halves":  # the wearer's right half in leaves, the left half in waves; +X is the wearer's left
        wild, sea = cell(replace(p, look="leaves", dye="#4F6A3C", thread="#A6C088"), ring), cell(replace(p, look="waves"), ring)
        h, w = sea.shape[:2]
        across = np.arange(w)[None] - w / 2 - 0.05 * STUD * np.sin(np.arange(h)[:, None] / STUD * 5)
        seam = np.clip((0.022 - np.abs(across) / STUD) / 0.008, 0, 1)[..., None]
        return np.where((across > 0)[..., None], sea, wild) * (1 - seam) + rgb("#C8A24A") * seam
    wide = p.wide or (ring.length_at(p.hi) - ring.length_at(p.lo)) * (1 + p.grow) / 2 if p.hi > p.lo else 0.72 if p is SCARF else 1.80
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
    elif p.look == "scars":
        ink = np.maximum(0.75 * band(edge, 0.040, 0.012), 0.45 * band(edge, 0.085, 0.006))
        for k in range(3):  # three long cuts closed with silver thread
            along = np.clip((foot - 0.22 - 0.07 * k) / (0.62 - 0.05 * k), 0, 1)
            line = x - 0.14 * (k - 1) - 0.16 * (foot - 0.5) - 0.05 * np.sin(along * np.pi)
            on = (along > 0) & (along < 1)
            ink = np.maximum(ink, on * np.clip((0.012 - np.abs(line)) / 0.006, 0, 1))
            rung = np.abs((foot / 0.075) % 1 - 0.5) * 0.075
            ink = np.maximum(ink, 0.85 * on * np.clip((0.009 - np.abs(rung - 0.0)) / 0.005, 0, 1) * (np.abs(line) < 0.042))
        field = 1 + 0.03 * np.sin(x * 170) * np.sin(y * 170)
    elif p.look == "fleece":
        tier = 0.27
        k = np.floor(foot / tier)
        up = foot / tier - k  # 0 at the points of a tier, 1 where the next one covers it
        q = (x / 0.085 + 0.5 * k + 0.22 * np.sin(up * 4 + k)) % 1 - 0.5
        lock = np.clip((1.02 - np.abs(q) * 2 / (0.25 + 1.2 * np.clip(up, 0, 0.6))) / 0.25, 0, 1)
        field = (0.52 + 0.55 * lock) * (1.08 - 0.42 * np.clip((up - 0.55) / 0.45, 0, 1))
        ink = 0.55 * lock * np.clip((0.7 - up) / 0.5, 0, 1) * (0.7 + 0.3 * np.sin(x * 190 + 8 * up))
        ink = np.where(y < 0.10, 0, ink)
    elif p.look == "burnt":
        soft = np.asarray(Image.fromarray((np.random.default_rng(4).random((max(h // 22, 3), max(w // 14, 3))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(float) / 255
        ink = np.clip((0.30 + 0.34 * soft - foot) / 0.20, 0, 1)
        ink = np.maximum(ink * 0.92, 0.35 * np.clip((0.75 - foot) / 0.6, 0, 1) * soft)
        field = 1 + 0.06 * np.sin(x * 150) * (soft - 0.3)
        if p.wide and long < 2:  # short cloth over an arm: a turned hem still shows under the scorch
            ink = np.clip((0.09 + 0.16 * soft - foot) / 0.05, 0, 1)
            gap = np.abs(((x / wide + 0.5) * 9 + 0.5) % 1 - 0.5) * wide / 9  # studs from the nearest fold's valley
            field = (1 - 0.45 * np.clip((0.016 - gap) / 0.010, 0, 1)) * (1 - 0.28 * np.clip(1 - gap / 0.09, 0, 1)) * (1 + 0.10 * np.clip(1 - np.abs(gap - 0.13) / 0.03, 0, 1)) * (1 - 0.4 * band(foot, 0.17, 0.012))
    elif p.look == "ruled":
        ink = np.maximum(band(edge, 0.035, 0.016), 0.7 * band(edge, 0.075, 0.005))
        row = foot / 0.085
        n = np.floor(row)
        word = (np.sin(x * 60 + n * 9) + np.sin(x * 23 + n * 4)) > -0.7
        full = np.where(n % 7 == 3, x < 0, True)  # one line in seven was never written to its end
        ink = np.maximum(ink, 0.75 * band(np.abs(row % 1 - 0.5) * 0.085, 0.0, 0.0055) * (edge > 0.13))
        ink = np.maximum(ink, 0.55 * band(np.abs(row % 1 - 0.80) * 0.085, 0.0, 0.0085) * word * full * (edge > 0.15) * (foot < 1.0))
    elif p.look == "patched":
        best, tone_ = np.full((h, w), 9.0), np.ones((h, w))
        for k in range(17):  # patch over patch, each sewn on with big stitches
            cx, cy, a, b, turn = rng.uniform(-wide / 2, wide / 2), rng.uniform(0.35, long - 0.05), rng.uniform(0.12, 0.26), rng.uniform(0.12, 0.24), rng.uniform(-0.35, 0.35)
            px, py = (x - cx) * np.cos(turn) + (y - cy) * np.sin(turn), (y - cy) * np.cos(turn) - (x - cx) * np.sin(turn)
            d = np.minimum(a - np.abs(px), b - np.abs(py))
            best = np.where(d > 0, d, best)
            tone_ = np.where(d > 0, rng.choice((0.66, 0.82, 1.22, 1.42)), tone_)
            ink = np.where(d > 0, 0, ink)
            run = np.where(a - np.abs(px) < b - np.abs(py), py, px)
            ink = np.maximum(ink, 0.9 * band(d, 0.0, 0.026) * (np.abs(run / 0.062 % 1 - 0.5) < 0.16))
        field = tone_ * (0.72 + 0.28 * np.clip(best / 0.02, 0, 1)) * (1 + 0.05 * np.sin(x * 200) * np.sin(y * 200))
        ink = np.maximum(ink, 0.6 * band(edge, 0.05, 0.007) * (np.abs((x + y) / 0.06 % 1 - 0.5) < 0.3))
    elif p.look == "mended":
        a, b = (x + y) / 0.30, (x - y) / 0.30
        seam = np.minimum(np.abs((a + 0.5) % 1 - 0.5), np.abs((b + 0.5) % 1 - 0.5)) * 0.30
        field = 0.66 + 0.42 * np.clip(seam / 0.055, 0, 1) ** 0.6
        for cx, cy, a, b, turn, tone_ in ((-0.22, 0.34, 0.17, 0.15, 0.2, 1.35), (0.12, 0.62, 0.20, 0.16, -0.15, 0.72), (0.34, 0.24, 0.13, 0.18, 0.1, 1.15), (-0.36, 0.74, 0.12, 0.13, -0.3, 0.9))[:3 if p.wide else 4]:
            px, py = (x - cx * wide) * np.cos(turn) + (y - cy * long) * np.sin(turn), (y - cy * long) * np.cos(turn) - (x - cx * wide) * np.sin(turn)
            d = np.minimum(a - np.abs(px), b - np.abs(py))
            field = np.where(d > 0, tone_ * (0.72 + 0.28 * np.clip(d / 0.02, 0, 1)), field * np.where(d > -0.02, 0.6, 1))
            run = np.where(a - np.abs(px) < b - np.abs(py), py, px)
            ink = np.maximum(np.where(d > 0, 0, ink), 0.9 * band(d, 0.0, 0.026) * (np.abs(run / 0.062 % 1 - 0.5) < 0.16))
        ink = np.maximum(ink, 0.6 * band(edge, 0.045, 0.020))
    elif p.look == "arcade":
        ink = np.maximum(band(edge, 0.035, 0.018), 0.0)
        n = max(2, round(wide / 0.30))
        q = np.abs((x / wide + 0.5) * n % 1 - 0.5) * wide / n
        half = wide / n / 2
        for tall, inset, strong in ((0.62, 0.012, 1.0), (0.50, 0.060, 0.55)):  # a rib and a thinner one inside it
            cut = (half - inset) * np.clip(1 - np.clip((foot - tall * 0.45) / (tall * 0.55), 0, 1) ** 1.8, 0, 1)
            ink = np.maximum(ink, strong * np.clip((0.011 - np.abs(cut - q)) / 0.005, 0, 1) * (foot < tall + 0.01) * (foot > 0.05))
            field = np.where((q < cut) & (foot < tall), field * 0.82, field)
        ink = np.maximum(ink, 0.8 * np.clip((0.024 - np.hypot(q, foot - 0.70)) / 0.008, 0, 1))
    elif p.look == "porcelain":
        field = 1.0 + 0.06 * np.clip(1 - np.abs(x) / (wide / 2), 0, 1)
        field = field * np.where(edge < 0.012, 0.5, 1)
        crack = np.minimum(np.abs(x + 0.10 - 0.42 * (y - 0.2) - 0.03 * np.sin(y * 21)), np.where(x > 0.0, np.abs(y - 0.52 + 0.30 * x - 0.02 * np.sin(x * 25)), 9))
        ink = np.maximum(band(edge, 0.030, 0.011), 0.95 * np.clip((0.010 - crack) / 0.005, 0, 1))
        dark = np.clip((0.10 - y) / 0.02, 0, 1)  # the joint-stuff it hangs on
        field, ink = field * (1 - 0.80 * dark), ink * (1 - dark)
    elif p.look == "wing":
        n = 6
        q = np.abs((x / wide + 0.5) * n % 1)
        rib = np.minimum(q, 1 - q) * wide / n
        field = 0.62 + 0.55 * np.clip(rib / (wide / n / 2), 0, 1) ** 0.7 * (0.75 + 0.25 * y / long)
        half = 0.034 - 0.016 * y / long
        bone = np.clip((half - rib) / 0.010, 0, 1)
        field = np.where((rib >= half) & (rib < half + 0.018), field * 0.6, field)
        ink = np.maximum(0.85 * bone * (0.75 + 0.25 * (np.abs(y / 0.30 % 1 - 0.5) < 0.42)), 0.5 * band(foot, 0.03, 0.014))
        vein = np.abs(np.sin((y + 0.55 * rib) * 9 + 2 * np.floor((x / wide + 0.5) * n)))
        ink = np.maximum(ink, 0.22 * np.clip((0.08 - vein) / 0.05, 0, 1))
    elif p.look == "towers":
        rim_ = np.maximum(band(edge, 0.030, 0.018), 0.9 * band(edge, 0.245, 0.010))
        run = np.where(foot < side, x, y - long / 2)
        q = np.abs((run / 0.20) % 1 - 0.5) * 0.20  # stepped towers standing on the edge, a daisy between two
        up = edge - 0.055
        tower = (up > 0) & (q < 0.085 - 0.028 * np.floor(np.clip(up, 0, 1) / 0.045)) & (up < 0.135)
        inside = np.abs(foot - side) > 0.0
        ink = np.maximum(rim_, 0.88 * tower * inside)
        daisy = np.hypot(0.10 - q, edge - 0.175)
        ink = np.maximum(ink, 0.8 * np.clip((0.028 - daisy) / 0.008, 0, 1))
        field = np.where(edge < 0.24, 0.66, 1.0) * (0.94 + 0.06 * np.sin(x * 150) * np.sin(y * 150))
    elif p.look == "leaves":
        size, tall = 0.30, 0.34
        field = np.full((h, w), 0.35)
        for r in range(int(long / 0.21) + 2, -1, -1):  # rows of dead leaves, each over the one below
            for k in range(-7, 8):
                cx = (k + 0.5 * (r % 2)) * size + 0.05 * np.sin(r * 3.3 + k * 5.1)
                top = r * 0.21 - 0.12 + 0.04 * np.sin(k * 7.7 + r)
                t = (y - top) / tall
                lean = x - cx - 0.10 * np.sin(k * 2.9 + r * 1.7) * t
                half = 0.155 * np.clip(np.sin(np.pi * np.clip(t, 0, 1) ** 0.75), 0, 1) ** 0.8
                on = (t > 0) & (t < 1) & (np.abs(lean) < half)
                vein = np.maximum(band(np.abs(lean), 0, 0.007), 0.5 * band(np.abs(((t * 6 - np.abs(lean) * 14) % 1) - 0.5) * 0.05, 0, 0.004))
                field = np.where(on, (0.62 + 0.50 * t) * (0.85 + 0.25 * np.sin(k * 3.7 + r * 2.1)), field)
                ink = np.where(on, np.maximum(0.55 * vein, 0.7 * np.clip((0.014 - (half - np.abs(lean))) / 0.008, 0, 1)), ink)
    elif p.look == "fins":
        n = 6
        q = (x / wide + 0.5) * n
        d = np.abs(q - np.round(q)) * wide / n  # ribs fan out from the belt
        ink = 0.55 * np.clip((0.014 - d) / 0.006, 0, 1)
        row, k = foot / 0.105, np.floor(foot / 0.105)
        sx, sy = (x / 0.15 + 0.5 * (k % 2)) % 1 - 0.5, row - k
        arc = np.hypot(sx * 2, 1 - sy)
        field = 0.80 + 0.36 * np.clip(arc, 0, 1) * (y / long)
        ink = np.maximum(ink, 0.34 * np.clip((0.10 - np.abs(arc - 0.92)) / 0.08, 0, 1) * np.clip((y / long - 0.35) / 0.4, 0, 1))
        along = np.where(foot < side, x, y)
        bead = np.hypot((along / 0.075) % 1 - 0.5, (edge - 0.045) / 0.075)
        ink = np.maximum(ink * (edge > 0.09), np.clip((0.46 - bead) / 0.10, 0, 1))
        field = np.where(edge < 0.09, 0.62, field)
    elif p.look in ("flames", "stole"):
        if p.look == "stole":
            ink = np.maximum(band(edge, 0.034, 0.022), 0.75 * np.clip((np.sin(y * 13 + 2.4 * np.sin(x * 15)) - 0.35) / 0.4, 0, 1) * (edge > 0.09))
        else:
            for cut, high in ((0.26, 0.62), (0.17, 0.40)):  # two rows of fire, the nearer one brighter
                k = np.floor(x / cut)
                q = x / cut - k - 0.5
                tall = high * (0.66 + 0.34 * np.sin(k * 2.7 + cut * 40))
                t = np.clip(foot / tall, 0, 1)
                half = 0.52 * (1 - t) ** 0.75 * (0.80 + 0.20 * np.cos(t * 4))
                on = np.clip((half - np.abs(q - 0.14 * np.sin(t * 4.5 + k))) / 0.05, 0, 1) * (foot < tall)
                metal = np.maximum(metal, on * (0.55 if cut > 0.2 else 1.0))
            ink = 0.0 * x
            field = 0.92 + 0.08 * np.abs(np.sin(x * 26))
    elif p.look == "waves":
        for k in range(5):  # crests rolling up from the hem
            at = 0.10 + 0.21 * k
            crest = foot - at - 0.045 * np.abs(np.sin((x + 0.13 * k) / 0.34 * np.pi)) ** 0.7
            ink = np.maximum(ink, (0.95 - 0.15 * k) * np.clip((0.012 - np.abs(crest)) / 0.006, 0, 1))
            ink = np.maximum(ink, (0.34 - 0.05 * k) * np.clip(1 + crest / 0.08, 0, 1) * (crest < 0))
        ink = np.maximum(ink, 0.8 * band(side, 0.030, 0.010))
    elif p.look == "gothic":
        n = 3
        q = (x / wide + 0.5) * n % 1 - 0.5
        rim = (0.5 - np.abs(q)) * wide / n
        ink = np.maximum(np.clip((0.018 - rim) / 0.006, 0, 1), band(foot, 0.040, 0.020))
        half, top = wide / n / 2 - 0.045, long - 0.62
        for base_, tall in ((0.10, 0.62), (0.82, 0.42)):  # pointed windows, wine glass in them
            up = foot - base_
            cut = half * np.clip(1 - np.clip((up - tall * 0.55) / (tall * 0.45), 0, 1) ** 1.8, 0, 1)
            d = np.minimum(cut - np.abs(q) * wide / n, up) * (up < tall)
            rose = np.maximum(rose, np.clip(d / 0.010, 0, 1) * (up > 0) * (up < tall))
            ink = np.maximum(ink, 0.9 * np.clip((0.010 - np.abs(d)) / 0.005, 0, 1) * (up > -0.01) * (up < tall + 0.02) * (np.abs(q) * wide / n < cut + 0.012))
    elif p.look == "nailed":
        turn = 0.40
        up = foot < turn  # the hem is folded up and shows its paler inside
        field = np.where(up, 1.30, 1.0) * (1 - 0.55 * np.clip(1 - np.abs(foot - turn - 0.012) / 0.028, 0, 1)) * (1 + 0.05 * np.sin(x * 160) * np.sin(y * 160))
        field = field * (1 - 0.22 * np.clip(1 - np.abs(np.abs(x - 0.06) - 0.36) / 0.02, 0, 1) * (foot > turn))  # creases where it was folded away
        ink = 0.6 * band(edge, 0.05, 0.009) * (np.abs((x + y) / 0.075 % 1 - 0.5) < 0.30)
        for cx in np.arange(-wide / 2 + 0.16, wide / 2 - 0.10, 0.27):
            r = np.maximum(np.abs(x - cx), np.abs(foot - turn + 0.085))  # square nail heads
            metal = np.maximum(metal, np.clip((0.040 - r) / 0.008, 0, 1) * (0.75 + 0.45 * np.clip((foot - turn + 0.085) / 0.04, -1, 1)))
            field = np.where((r > 0.040) & (r < 0.058), field * 0.6, field)
    elif p.look == "circuit":
        ink = np.maximum(band(edge, 0.040, 0.014), 0.8 * band(np.abs(x), 0.0, 0.008) * (foot > 0.34))
        r = np.abs(x) + np.abs(foot - 0.26) * 0.8
        ink = np.maximum(ink, band(r, 0.080, 0.012))
    elif p.look == "strap":  # stiff white webbing between two gold edges
        ink = np.maximum(np.clip((0.050 - np.abs(edge - 0.045)) / 0.006, 0, 1) * (edge > 0.012), 0.8 * band(np.abs(x), 0.0, 0.007))
        field = 1 - 0.35 * band(edge, 0.105, 0.012)
    elif p.look in ("windows", "chapel"):  # three tall lancets side by side, wine glass between silver bars; or one window, violet
        n, tall = (3, 0.68 * long) if p.look == "windows" else (1, 0.70 * long)
        q = np.abs((x / wide + 0.5) * n % 1 - 0.5) * wide / n
        up, half = foot - 0.13, wide / n / 2 - 0.040
        cut = half * np.clip(1 - np.clip((up - tall * 0.72) / (tall * 0.28), 0, 1) ** 1.7, 0, 1)
        d = np.minimum(cut - q, up) * (up < tall)
        rose = np.clip(d / 0.010, 0, 1) * (up < tall)
        inside = d > 0
        bars = np.maximum(np.clip((0.008 - q) / 0.004, 0, 1), np.clip((0.010 - np.abs((up / (tall * 0.72) * 5 + 0.5) % 1 - 0.5) * tall * 0.72 / 5) / 0.004, 0, 1) * (up < tall * 0.76))
        ink = np.maximum(0.75 * bars * inside, np.clip((0.022 - np.abs(cut + 0.008 - q)) / 0.007, 0, 1) * (up > -0.02) * (up < tall + 0.02))
        ink = np.maximum(ink, np.maximum(np.clip((0.022 - np.abs(up)) / 0.007, 0, 1), band(foot, 0.035, 0.014)))
        rose = rose * (0.72 + 0.45 * np.clip(up / tall, 0, 1))  # the glass is lighter toward the point
    elif p.look == "coins":
        ink = np.maximum(band(edge, 0.035, 0.014), 0.8 * band(foot, 0.16, 0.007))
        inner = np.where(p.lo < 90, x + wide / 2, wide / 2 - x) if p.hi <= 180 else np.where(p.hi > 270, wide / 2 - x, x + wide / 2)
        if p.back:  # a row down the split behind as well
            inner = wide / 2 - np.abs(x)
        for k in range(int(long / 0.21)):
            r = np.hypot(inner - 0.115, foot - 0.30 - 0.21 * k)
            coin_ = np.clip((0.054 - r) / 0.008, 0, 1) * (0.80 + 0.35 * (np.abs(r - 0.044) < 0.007)) * np.where((np.abs(inner - 0.115) < 0.012) & (np.abs(foot - 0.30 - 0.21 * k) < 0.012), 0.35, 1.0)
            ink = np.where(r < 0.054, coin_, ink)
            field = np.where((r > 0.054) & (r < 0.074), 0.55, field)
    elif p.look == "oath":  # a red edge, and the seal's eye large and low between the shoulders and the hem
        ink = np.maximum(band(edge, 0.036, 0.024), 0.7 * band(edge, 0.095, 0.006))
        field = 0.94 + 0.06 * np.sin(x * 150) * np.sin(y * 150)
        py = foot - 0.80
        r_ = np.hypot(x, py)
        lid = np.abs(np.abs(py) - 0.125 * (1 - (x / 0.24) ** 2))
        ink = np.maximum.reduce([ink, band(r_, 0.33, 0.016), 0.8 * band(r_, 0.285, 0.006), np.clip((0.014 - lid) / 0.006, 0, 1) * (np.abs(x) < 0.24), np.clip((0.055 - r_) / 0.008, 0, 1)])
    elif p.look == "bolt":  # copper binding, and one long bolt sewn on
        ink = np.maximum(band(edge, 0.036, 0.024), 0.8 * band(edge, 0.105, 0.007))
        field = 0.93 + 0.07 * np.sin(x * 150) * np.sin(y * 150)
        path = [(0.16, 0.45), (-0.17, 1.22), (0.09, 1.14), (-0.10, 1.86), (0.12, 1.78), (-0.05, 2.38)]
        for i_, ((ax, ay), (bx, by)) in enumerate(zip(path, path[1:])):
            t = np.clip(((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
            half = 0.050 * (1 - (i_ + t) / len(path)) + 0.012
            ink = np.maximum(ink, np.clip((half - np.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay))) / 0.008, 0, 1))
    elif p.look == "runehem":  # a woven border of runes round a plain field
        ink = np.maximum.reduce([band(edge, 0.026, 0.014), band(edge, 0.225, 0.012), 0.7 * band(edge, 0.262, 0.005)])
        run, up = np.where(foot < side, x, foot), edge - 0.125
        cell_ = 0.125
        i_ = np.floor(run / cell_)
        px = (run / cell_ - i_ - 0.5) * cell_
        h1, h2 = np.sin(i_ * 12.9 + 3.1) * 43758.5 % 1, np.sin(i_ * 39.3 + 7.7) * 24634.6 % 1
        arm = np.where(h1 < 0.33, np.abs(up - 0.02 - 0.8 * (px + 0.026)), np.where(h1 < 0.66, np.abs(np.abs(up) - (0.040 - (px + 0.026))), np.abs(up + 0.02 + 0.8 * (px + 0.026))))
        arm = np.where((px > -0.026) & (px < 0.030), arm * 0.75, 9)
        mark = np.minimum(np.minimum(np.abs(px + 0.026), np.where(h2 > 0.6, np.abs(px - 0.028), 9)), arm)
        ink = np.maximum(ink, np.clip((0.0105 - mark) / 0.004, 0, 1) * (np.abs(up) < 0.062) * (np.abs(foot - side) > 0.10))
        field = np.where(edge < 0.225, 0.62, 1.0) * (0.94 + 0.06 * np.sin(x * 150) * np.sin(y * 150))
    elif p.look == "garland":
        ink = np.maximum(band(edge, 0.030, 0.014), 0.7 * band(edge, 0.075, 0.005))
        n = max(2, round(wide / 0.36))
        q = (x / wide + 0.5) * n % 1 - 0.5
        k = np.floor((x / wide + 0.5) * n)
        tall = 0.95 + 0.30 * np.sin(k * 2.4 + p.lo)
        stem = q * wide / n - 0.045 * np.sin(foot * 9 + k * 2)
        ink = np.maximum(ink, 0.95 * np.clip((0.010 - np.abs(stem)) / 0.006, 0, 1) * (foot > 0.10) * (foot < tall))
        for side_ in (-1, 1):  # paired leaves climbing a thin stalk, smaller toward the top
            t = ((foot - 0.13 + 0.055 * (side_ > 0)) / 0.115)
            step = np.floor(t)
            size = np.clip(1.1 - 0.75 * (step * 0.115) / tall, 0.2, 1.1)
            a = side_ * stem / (0.115 * size)
            b = (t % 1) - 0.25 - 0.55 * a
            leaf_ = np.clip((0.21 * np.sin(np.pi * np.clip(a, 0, 1)) - np.abs(b)) / 0.08, 0, 1) * (a > 0) * (a < 1) * (foot > 0.14) * (foot < tall)
            ink = np.maximum(ink, leaf_)
        field = 0.94 + 0.06 * np.sin(x * 120)
    elif p.look in ("wyrm", "spine"):
        across, tall = (0.17 if p.look == "wyrm" else 0.42, 0.115)  # the tail is drawn wide and hangs narrow
        best = np.zeros((h, w))
        row = np.floor(y / tall)
        for r in (0, 1):  # each row lies over the one below it, rounded keeled scales
            k = row - r
            px = (x / across + 0.5 * (k % 2)) % 1 - 0.5
            t = (y - k * tall) / (2 * tall)
            half = 0.5 * np.clip(np.sin(np.pi * np.clip(0.5 + 0.5 * t, 0, 1)), 0, 1) ** 0.6
            on = (t >= 0) & (t < 1) & (np.abs(px) < half)
            rim_ = np.clip((half - np.abs(px)) / 0.10, 0, 1)
            best = np.where(on, (0.62 + 0.42 * t) * (0.55 + 0.45 * rim_), best)
            ink = np.where(on, np.maximum(0.55 * np.clip(1 - np.abs(px) / 0.05, 0, 1) * (0.3 + t), 0.40 * np.clip(t * 1.6 - 0.8, 0, 1)), ink)
        field = 0.35 + 0.95 * best
        if p.look == "spine":  # the belly-pale plates of the ridge run down its middle
            half = 0.46
            t = (y / 0.23) % 1
            on = np.abs(x) < half * (0.55 + 0.45 * t)
            field = np.where(on, 0.75 + 0.45 * t, field)
            ink = np.where(on, 0.72 * (0.6 + 0.4 * t) * np.clip((half * (0.55 + 0.45 * t) - np.abs(x)) / 0.03, 0, 1), ink)
        ink = np.maximum(ink, 0.6 * band(edge, 0.02, 0.016))
    elif p.look == "sun":
        a, b = (x + y) / 0.20, (x - y) / 0.20
        pad = np.sqrt(np.abs(np.sin(np.pi * a) * np.sin(np.pi * b)))
        field = 0.72 + 0.36 * pad
        ink = np.maximum(band(edge, 0.045, 0.026), 0.8 * band(edge, 0.110, 0.008))
        if p.lo < 0:  # the sun of the Wall over its battlements
            px, py = x, foot - 0.62
            small = max(1.0, 0.44 / (wide / 2 - 0.12))  # a narrow panel gets a smaller sun
            r, th = np.hypot(px, py) * small, np.arctan2(px, py)
            plain_ = np.clip((0.40 - r) / 0.02, 0, 1)
            field = field + (0.98 - field) * plain_
            ink = np.maximum(ink * (1 - plain_), np.maximum.reduce([band(r, 0.385, 0.014), np.clip((0.125 - r) / 0.008, 0, 1), np.clip((np.abs(np.cos(th * 6)) ** 3 * 0.20 + 0.13 - r) / 0.012, 0, 1) * (r > 0.15)]))
    elif p.look == "seal":
        ink = np.maximum(band(edge, 0.034, 0.020), 0.7 * band(edge, 0.085, 0.006))
        field = 0.94 + 0.06 * np.sin(x * 150) * np.sin(y * 150)
        for cy in np.arange(0.30, long - 0.7, 0.30):  # a buttoned pleat
            r = np.hypot(np.abs(x) - wide * 0.28, y - cy)
            metal = np.maximum(metal, np.clip((0.030 - r) / 0.008, 0, 1))
    elif p.look == "tokens":
        q = np.sin(x * 30) + 0.6 * np.sin(x * 71 + 1)
        ink = 0.50 * np.clip((q - 0.5) / 0.3, 0, 1)
        field = 0.92 + 0.08 * np.sin(y * 120)
        for k, (row_, size) in enumerate(((0.44, 0.052), (0.33, 0.062), (0.20, 0.074), (0.085, 0.080))):  # four rows of discs, larger toward the hem
            n = max(int(wide / (size * 2.12)), 2)
            cx = (np.round((x / wide + 0.5) * n - 0.5 - 0.5 * (k % 2)) + 0.5 + 0.5 * (k % 2) - 0.5 * n) / n * wide
            r = np.hypot(x - cx, foot - row_)
            on = r < size
            kind_ = (np.round(cx / wide * n) * 7 + k * 3) % 5
            tone_ = np.where(kind_ == 0, 0.80, np.where(kind_ == 3, 1.18, 1.0))
            coin_ = tone_ * (0.80 + 0.30 * (np.abs(r - size * 0.80) < 0.008) + 0.22 * (np.hypot(x - cx + 0.015, foot - row_ - 0.015) < size * 0.42))
            if p.back or p.wide:  # his: worn bronze, each held by two stitches through a hole
                coin_ = 0.70 * coin_
                thread_ = (np.abs(x - cx) < 0.006) | (np.abs(foot - row_) < 0.006)
                coin_ = np.where(r < size * 0.46, np.where(thread_, 1.55, 0.45 * coin_), coin_)
            metal = np.where(on, coin_, metal)
            field = np.where((r >= size) & (r < size + 0.014), field * 0.6, field)
    elif p.look == "ribs":
        k = np.floor(y / 0.11)
        px = (x / 0.16 + 0.5 * (k % 2)) % 1 - 0.5
        arc = np.hypot(px * 2, 1 - (y / 0.11 - k))
        field = 0.80 + 0.30 * np.clip(arc, 0, 1)
        front = x + wide / 2 if p.hi <= 180 else wide / 2 - x  # from the open edge backward
        for j in range(6):
            at = 0.26 + 0.27 * j + 0.16 * np.clip(front / wide, 0, 1) ** 1.4 * -1 + 0.05
            half = np.interp(front / wide, [0.02, 0.10, 0.9, 1], [0.004, 0.040, 0.034, 0.034])
            d = np.abs(y - at) / half
            on = (d < 1) & (front > 0.04)
            field = np.where((d >= 1) & (d < 1.5) & (front > 0.04), field * 0.55, field)
            ink = np.where(on, 0.60 + 0.42 * np.sqrt(np.clip(1 - d ** 2, 0, 1)), ink)
            lash = (np.abs((front / wide * 4) % 1 - 0.5) < 0.05) & (d < 1.3)
            ink, field = np.where(lash, 0.35, ink), np.where(lash, 0.8, field)
        ink = np.maximum(ink, 0.55 * band(foot, 0.05, 0.016) * (np.abs((x / 0.045 + foot * 18) % 1 - 0.5) < 0.34))
    elif p.look == "tiles":
        tall = 0.125
        k = np.floor(foot / tall)
        t = foot / tall - k
        px = (x / 0.17 + 0.5 * (k % 2)) % 1 - 0.5
        lip = 0.16 + 0.60 * np.abs(px * 2) ** 2.4  # each tile hangs in a round lip over the next
        over = t > lip * 0.55
        field = np.where(over, 0.86 + 0.34 * np.clip(1 - (t - lip * 0.55) / 0.5, 0, 1), 0.42) * (0.90 + 0.20 * (np.sin(np.floor(x / 0.17 + 0.5 * (k % 2)) * 3.1 + k * 5.3) * 0.5 + 0.5))
        field = field * np.where(np.abs(np.abs(px) - 0.5) < 0.035, 0.6, 1)
        ink = np.maximum(band(foot, 0.030, 0.030), 0.0)
    elif p.look == "furrows":
        n = max(round(wide / 0.27), 2)
        ridge = np.abs(np.sin(np.pi * ((x / wide + 0.5) * n + 0.22 * np.sin(x * 5.3 + 1) + 0.05 * np.sin(y * 4 + x * 3))))  # no two rows quite the same width
        ink = 0.80 * np.clip((ridge - 0.62) / 0.20, 0, 1) * (foot > 0.10)
        field = 0.72 + 0.34 * ridge
        ink = np.maximum(ink, 0.8 * band(foot, 0.055, 0.020))
    elif p.look == "netted":
        step = 0.25
        net = long * 0.70 + 0.05 * np.sin(x * 5)  # how far down the net hangs
        a_, b_ = (x + y) / step, (x - y) / step
        da, db = np.abs(a_ - np.round(a_)) * step * 0.7071, np.abs(b_ - np.round(b_)) * step * 0.7071
        cord_ = np.clip((0.017 - np.minimum(da, db)) / 0.006, 0, 1)
        cord_ = np.maximum(cord_, np.clip((0.034 - np.hypot(da, db)) / 0.008, 0, 1)) * (y < net)
        cord_ = np.maximum(cord_, np.clip((0.028 - np.abs(y - net)) / 0.008, 0, 1))
        shadow = np.clip((0.045 - np.minimum(da, db)) / 0.040, 0, 1) * (y < net)
        base = rgb(p.dye) * ((0.88 + 0.16 * np.cos(x * 16)) * (1 - 0.35 * shadow) * np.where(foot < 0.05, 0.6, 1.0))[..., None]
        base = base * (1 - cord_[..., None]) + rgb(p.thread) * (0.84 + 0.22 * np.sin((x + y) * 130) ** 2)[..., None] * cord_[..., None]
        px = (x / 0.24) % 1 - 0.5
        r_ = np.hypot(px * 0.24, (y - net) * 0.95)
        ball = np.clip((0.078 - r_) / 0.008, 0, 1)
        return base * (1 - ball[..., None]) + rgb("#C07A42") * (1.12 - 0.60 * (r_ / 0.078) ** 2 + 0.10 * np.sin(x * 70) * np.sin(y * 90))[..., None] * ball[..., None]
    elif p.look == "hooped":  # canvas stretched over bent hoops, puffed out between them
        tall = long / 3
        t = (y / tall) % 1
        hoop = np.clip((0.036 - np.abs(t - 0.93) * tall) / 0.008, 0, 1)
        field = (0.74 + 0.36 * np.sin(np.pi * np.clip(t / 0.93, 0, 1)) ** 0.7) * np.where(t > 0.97, 0.72, 1.0) * (0.96 + 0.05 * np.sin(x * 22 + 2 * np.sin(y * 5)))
        ink = hoop * (1.0 - 0.35 * np.abs(t - 0.915) * tall / 0.036)
    elif p.look in ("cloister", "bells"):
        silver_ = np.zeros_like(x)
        if p.look == "cloister":
            bay = wide / max(round(wide / 0.36), 1)
            px = ((x / bay) % 1 - 0.5) * bay
            for q0, q1 in ((0.05, 0.115), (0.175, 0.215)):
                silver_ = np.maximum(silver_, np.clip((np.minimum(foot - q0, q1 - foot)) / 0.006 + 0.5, 0, 1))
            base_, spring_, rise_ = 0.26, 0.52, 0.30
            in_ = np.minimum(bay * 0.36 * (1 - np.clip((foot - spring_) / rise_, 0, 1.2) ** 1.9) - np.abs(px), foot - base_)
            ink = np.maximum(np.clip((0.013 - np.abs(in_)) / 0.005, 0, 1), 0.34 * np.clip(in_ / 0.02 - 1, 0, 1))
        else:
            px = np.abs(np.abs(x) - wide * 0.25)
            split_ = np.clip((0.016 - np.abs(x)) / 0.006, 0, 1)
            bell = np.minimum(np.interp(foot, [0.20, 0.24, 0.34, 0.42, 0.46], [0.085, 0.070, 0.048, 0.030, 0.0]) - px, foot - 0.20)
            tongue = 0.022 - np.hypot(px, foot - 0.185)
            ink = np.maximum(np.clip(np.maximum(bell, tongue) / 0.005 + 0.5, 0, 1), np.clip((0.010 - np.abs(np.abs(foot - 0.10) - 0.02)) / 0.005, 0, 1))
            silver_ = np.clip((0.045 - foot) / 0.006, 0, 1)
            ink = np.maximum(ink * (1 - split_), 0.6 * split_)
        field = 0.92 + 0.10 * np.cos(x * 15)
        base = (rgb(p.dye) * field[..., None]) * (1 - ink[..., None]) + rgb(p.thread) * ink[..., None]
        return base * (1 - silver_[..., None]) + rgb("#A9B2BA") * (0.92 + 0.10 * np.sin(x * 11))[..., None] * silver_[..., None]
    elif p.look == "clasped":
        n = 6
        t = ((y - 0.02) / (long - 0.10)) * n
        d = np.maximum(np.abs(x) - 0.125, np.abs(t % 1 - 0.5) * (long - 0.10) / n - 0.050)
        plate_ = np.clip(-d / 0.006 + 0.5, 0, 1)
        slot = np.clip((0.010 - np.abs(x)) / 0.004, 0, 1) + np.clip((0.018 - np.hypot(np.abs(x) - 0.085, np.abs(t % 1 - 0.5) * (long - 0.10) / n)) / 0.004, 0, 1)
        field = (0.90 + 0.10 * np.cos(x * 9)) * np.where(side < 0.030, 0.72, 1.0) * (1 - 0.45 * np.clip(1 - d / 0.05, 0, 1) * (d > 0))
        lit = 1.10 - 0.35 * (t % 1 - 0.32) / 0.36 * (np.abs(t % 1 - 0.5) < 0.25)
        base = rgb(p.dye) * field[..., None]
        return base * (1 - plate_[..., None]) + rgb(p.thread) * (lit * (1 - 0.6 * np.clip(slot, 0, 1)))[..., None] * plate_[..., None]
    elif p.look == "coathem":
        field = 0.92 + 0.10 * np.cos(x * 10 + 0.6 * np.sin(y * 3))
        ink = np.maximum(0.65 * np.clip((0.13 - foot) / 0.008, 0, 1), 0.8 * band(foot, 0.175, 0.010))
    elif p.look == "firetiles":
        tall, cell_ = 0.150, 0.270
        k = np.floor((y - 0.03) / tall)
        px = (x / cell_ + 0.5 * (k % 2)) % 1
        one = np.sin(np.floor(x / cell_ + 0.5 * (k % 2)) * 12.9 + k * 78.2) * 43758.5 % 1
        d = np.minimum(np.minimum(px, 1 - px) * cell_, np.minimum(((y - 0.03) / tall) % 1, 1 - ((y - 0.03) / tall) % 1) * tall)
        tile = (y > 0.03) & (edge > 0.035) & (k % 3 != 2)  # every third course is bare hide: there the quilt bends, never the brick
        ink = np.clip((d - 0.019) / 0.006, 0, 1) * tile * (0.86 + 0.14 * np.clip(d / 0.05, 0, 1)) * np.where(one > 0.82, 0.62, 0.84 + 0.20 * one)
        field = np.where((d < 0.019) & (k % 3 != 2), 0.62, 1.0)
    elif p.look == "scorched":
        ink = 0.75 * band(edge, 0.05, 0.008) * (np.abs((x + y) / 0.05 % 1 - 0.5) < 0.32)
        ragged = 0.05 * np.sin(x * 9 + 1) + 0.03 * np.sin(x * 23) + 0.02 * np.sin(x * 51 + 2)
        burn = np.clip((0.40 + ragged - foot * np.interp(x, [-wide / 2, wide / 2], [p.left, p.right]) / long) / 0.26, 0, 1)
        field = (0.92 + 0.10 * np.sin(x * 14 + 1.5 * np.sin(y * 4))) * (1 - 0.88 * burn)
        ink = ink * (1 - burn)
    elif p.look in ("runebands", "wedgebands"):
        tall = long / 4
        k = np.floor(foot / tall)
        t = foot - k * tall
        rim_ = np.minimum(np.minimum(t, tall - t), side)
        field = np.where(rim_ < 0.012, 0.35, 1.0) * np.where(k % 2 == 0, 1.0, 1.22)
        ink = band(rim_, 0.040, 0.014)
        cell_ = 0.170 if p.look == "wedgebands" else 0.115
        i_ = np.floor(x / cell_)
        px, py = (x / cell_ - i_ - 0.5) * cell_, t - tall / 2
        h1, h2 = np.sin(i_ * 12.9 + k * 78.2) * 43758.5 % 1, np.sin(i_ * 39.3 + k * 11.1) * 24634.6 % 1
        if p.look == "wedgebands":
            marks = wedge_signs(px, py, i_ * 12.9 + k * 78.2)
        else:
            stem = np.abs(px + 0.024)
            arm = np.where(h1 < 0.33, np.abs(py - 0.03 - 0.8 * (px + 0.024)), np.where(h1 < 0.66, np.abs(np.abs(py) - (0.036 - (px + 0.024))), np.abs(py + 0.02 + 0.8 * (px + 0.024))))
            arm = np.where((px > -0.024) & (px < 0.028), arm * 0.75, 9)
            stem2 = np.where(h2 > 0.6, np.abs(px - 0.026), 9)
            marks = np.clip((0.0095 - np.minimum(np.minimum(stem, stem2), arm)) / 0.004, 0, 1) * (np.abs(py) < 0.068)
        ink = np.maximum(ink, marks * (side > 0.09))
    elif p.look in ("runebands", "wedgebands"):
        tall = long / 4
        k = np.floor(foot / tall)
        t = foot - k * tall
        rim_ = np.minimum(np.minimum(t, tall - t), side)
        field = np.where(rim_ < 0.012, 0.35, 1.0) * np.where(k % 2 == 0, 1.0, 1.22)
        ink = band(rim_, 0.040, 0.014)
        cell_ = 0.170 if p.look == "wedgebands" else 0.115
        i_ = np.floor(x / cell_)
        px, py = (x / cell_ - i_ - 0.5) * cell_, t - tall / 2
        h1, h2 = np.sin(i_ * 12.9 + k * 78.2) * 43758.5 % 1, np.sin(i_ * 39.3 + k * 11.1) * 24634.6 % 1
        if p.look == "wedgebands":
            marks = wedge_signs(px, py, i_ * 12.9 + k * 78.2)
        else:
            stem = np.abs(px + 0.024)
            arm = np.where(h1 < 0.33, np.abs(py - 0.03 - 0.8 * (px + 0.024)), np.where(h1 < 0.66, np.abs(np.abs(py) - (0.036 - (px + 0.024))), np.abs(py + 0.02 + 0.8 * (px + 0.024))))
            arm = np.where((px > -0.024) & (px < 0.028), arm * 0.75, 9)
            stem2 = np.where(h2 > 0.6, np.abs(px - 0.026), 9)
            marks = np.clip((0.0095 - np.minimum(np.minimum(stem, stem2), arm)) / 0.004, 0, 1) * (np.abs(py) < 0.068)
        ink = np.maximum(ink, marks * (side > 0.09))
    elif p.look in ("bellhem", "hemline", "browdiamond", "sailseams"):  # two lines over the hem; on the narrow cloth in front and behind the camp's own sign
        ink = np.maximum(band(foot, 0.085, 0.022), 0.8 * band(foot, 0.150, 0.008))
        if p.look == "bellhem" and p.hi - p.lo < 64:
            t = (foot - 0.30) / 0.42  # a bell: lip, waist, shoulder, loop and clapper
            half = 0.42 * np.interp(t, [0.0, 0.08, 0.20, 0.55, 0.80, 0.90], [0.36, 0.36, 0.26, 0.20, 0.13, 0.0])
            sign = np.clip((half - np.abs(x)) / 0.006 + 0.5, 0, 1) * (t > 0) * (t < 0.90)
            sign = np.maximum(sign, np.clip((0.045 - np.hypot(x, foot - 0.29)) / 0.006, 0, 1))
            sign = np.maximum(sign, np.clip((0.013 - np.abs(np.hypot(x, foot - 0.705) - 0.035)) / 0.006, 0, 1))
            ink = np.maximum(ink, sign * (1 - 0.8 * band(t, 0.17, 0.02)))
            ink = np.maximum(ink, 0.8 * band(side, 0.045, 0.010))
        if p.look == "browdiamond":  # the diamond of a browplate, one in another
            d = np.abs(x) / 0.17 + np.abs(foot - 0.52) / 0.30
            ink = np.maximum(np.maximum(ink, np.clip((1 - d) / 0.05, 0, 1) * (d > 0.62)), np.maximum(d < 0.36, 0.8 * band(side, 0.045, 0.010)))
        if p.look == "sailseams":  # cloths of a sail, sewn side to side with two rows of thread
            n = max(round(wide / 0.40), 2)
            near = np.abs(((x / wide + 0.5) * n + 0.5) % 1 - 0.5) * wide / n
            ink = np.maximum(ink, 0.9 * band(near, 0.028, 0.007) * (np.abs(y / 0.06 % 1 - 0.5) < 0.30))
            field = 0.86 + 0.14 * np.clip(near / 0.035, 0, 1)
    elif p.look == "fell":
        ink = np.maximum(band(edge, 0.030, 0.012), 0.85 * band(np.abs(x), wide * 0.16, 0.006))
        field = 0.94 + 0.06 * np.sin(x * 160) * np.sin(y * 160)
        front = np.where(p.lo < 90, x + wide / 2, wide / 2 - x) if p.hi <= 180 else np.where(p.hi > 270, wide / 2 - x, x + wide / 2)
        if p.wide:  # a cape carries them down both edges
            front = side
        for cy in np.arange(0.24, long - 0.30, 0.19):  # rib bones along the open edge
            t = np.clip((front - 0.05) / 0.26, 0, 1)
            half = 0.020 + 0.010 * np.clip(1 - np.minimum(t, 1 - t) / 0.12, 0, 1)
            d = np.abs(y - cy + 0.07 * t ** 1.5) / half
            on = (d < 1) & (front > 0.05) & (front < 0.31)
            metal = np.where(on, 0.62 + 0.42 * np.sqrt(np.clip(1 - d ** 2, 0, 1)), metal)
            field = np.where((d >= 1) & (d < 1.6) & (front > 0.05) & (front < 0.31), field * 0.6, field)
    elif p.look == "lacehem":
        q = np.abs(((x / wide + 0.5) * max(p.folds, 1)) % 1 - 0.5) * 2
        field = 0.80 + 0.26 * (1 - q ** 2)
        squeeze = np.interp(x, [-wide / 2, wide / 2], [p.left, p.right]) / long
        up = foot * squeeze
        size = 0.11
        px, py = ((x / size) % 1 - 0.5) * size, ((up / size) % 1 - 0.5) * size
        net = np.minimum(np.abs(np.abs(px) + np.abs(py) - size * 0.5), np.abs(np.hypot(px, py) - size * 0.22))
        scallop = 0.24 + 0.035 * np.abs(np.sin(x / 0.16 * np.pi))
        lace_ = up < scallop
        field = np.where(lace_, field * 0.42, field)
        ink = np.where(lace_, 0.62 * np.clip((0.011 - net) / 0.006, 0, 1), 0)
        ink = np.maximum(ink, np.maximum(band(up, scallop, 0.012), band(up, 0.018, 0.014)))
        ink = np.maximum(ink, 0.8 * band(up, scallop + 0.055, 0.005))
        if p.back:  # a coat's edges are piped
            ink = np.maximum(ink, band(side, 0.024, 0.014))
    elif p.look == "bronze":
        size, tall = 0.15, 0.115
        k = np.floor(foot / tall)
        for r in (0, 1):
            j = k + r
            px = (x / size + 0.5 * (j % 2)) % 1 - 0.5
            t = (foot - (j - 1) * tall) / (2 * tall)  # 0 at the point of a scale, 1 where it is sewn on
            half = 0.5 * np.clip(t * 2.4, 0, 1) ** 0.5
            on = (np.abs(px) < half) & (t >= 0) & (t < 1)
            shine = (1.25 - 0.75 * t) * (0.70 + 0.30 * np.clip((half - np.abs(px)) / 0.10, 0, 1))
            field = np.where(on, shine, field if r else 0.4)
            ink = np.where(on, 0.55 * np.clip(1 - np.abs(t - 0.12 - 0.35 * np.abs(px) ** 2) / 0.10, 0, 1), ink)
        cuff = foot < 0.10  # the wool below the last scales
        rose = np.where(cuff, 1.0, rose)
        ink = np.where(cuff, 0, ink)
        ink = np.maximum(ink, 0.8 * band(side, 0.030, 0.016))
    elif p.look in ("pteruges", "sash"):
        if p.look == "sash":
            field = 0.86 + 0.18 * np.abs(np.sin(x * 40))
            ink = np.maximum.reduce([band(side, 0.030, 0.012), band(foot, 0.20, 0.014), band(foot, 0.26, 0.007), (foot < 0.13) * (np.abs((x / 0.045) % 1 - 0.5) < 0.30) * 0.9])
        else:
            n = max(int(round(wide / 0.24)), 1)
            q = ((x / wide + 0.5) * n) % 1 - 0.5
            gap = (0.5 - np.abs(q)) * wide / n
            field = np.where(gap < 0.014, 0.30, 1.0 - 0.35 * np.clip((0.035 - gap) / 0.02, 0, 1))
            ink = 0.55 * band(gap, 0.036, 0.005) * (np.abs((y / 0.045) % 1 - 0.5) < 0.30)
            for cy, tall in ((0.24, 0.16), (0.46, 0.16), (0.68, 0.16)):
                e_ = np.minimum(gap - 0.046, tall / 2 - np.abs(foot - cy))
                metal = np.maximum(metal, np.where(e_ > 0, 0.80 + 0.45 * np.clip(1 - np.abs(e_ - 0.014) / 0.012, 0, 1) + 0.25 * np.clip((foot - cy) / tall, -0.5, 0.5), 0))
                field = np.where((e_ <= 0) & (e_ > -0.014), field * 0.6, field)
            tassel = np.clip((0.022 - np.abs(q) * wide / n * 0.5) / 0.01, 0, 1)
            ink = np.maximum(ink, 0.8 * (foot < 0.12) * (np.abs((x / 0.030) % 1 - 0.5) < 0.28) * (gap > 0.02) + 0 * tassel)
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
    if p.folds and p.wide:  # the valleys lie in shade
        field = field * (1 - 0.34 * (1 - np.sin((x / wide + 0.5) * np.pi * p.folds) ** 2) ** 3 * np.clip(y / long * 2.2 - 0.1, 0, 1))
    if p.pleats:
        t = y / long
        gap = np.min([np.abs(wide / 2 - x * p.back - f * wide) for f in p.pleats], axis=0)  # studs from the nearest valley
        field = field * (1 - (0.38 if rgb(p.dye).mean() > 0.6 * rgb("#FFFFFF").mean() else 0.65) * np.clip((0.020 - gap) / 0.010, 0, 1)) * (1 - 0.30 * np.clip(1 - gap / 0.10, 0, 1) * (t > STITCHED)) * (1 + 0.10 * np.clip(1 - np.abs(gap - 0.13) / 0.03, 0, 1) * (t > STITCHED))
        sewn = band(gap, 0.040, 0.007) * (np.abs(y / 0.055 % 1 - 0.5) < 0.32) * (t < STITCHED)
        tack = np.clip((0.055 - np.abs(gap) - np.abs(y - STITCHED * long)) / 0.008, 0, 1)  # an arrowhead of thread holds the end of the seam
        ink = np.maximum(ink, 0.8 * np.maximum(sewn, tack))
    base = rgb(p.dye) * ((0.80 + 0.24 * y / long) * field)[..., None]
    out = base + (rgb(p.thread) - base) * (0.92 * np.clip(ink, 0, 1))[..., None]
    out = out + (rgb({"gothic": "#5E1830", "windows": "#74203A", "chapel": "#5A4A9C", "bronze": "#2E3E5E"}.get(p.look, "#E9C4BE")) - out) * rose[..., None]
    if p.look in ("gothic", "windows", "chapel"):
        out = out + (rgb(p.thread) - out) * (0.92 * np.clip(ink, 0, 1))[..., None]
    if p.look == "flames":  # white, then ember, then gold at the points nearest the hem
        glow = np.clip(1.15 - foot / 0.5, 0, 1)[..., None]
        out = out + (rgb(p.thread) * (1 - 0.55 * glow) + rgb("#E8A040") * 0.55 * glow - out) * np.clip(metal, 0, 1)[..., None]
    if p.look == "lamellar":
        out = out + (rgb("#B48A44") - out) * brass[..., None]
    if p.look in ("tokens", "seal", "fell", "pteruges"):
        out = np.where(metal[..., None] > 0.02, rgb({"tokens": "#B88C3E", "seal": "#77747C", "fell": "#A9AB9C", "pteruges": "#A47A40"}[p.look]) * metal[..., None], out)
    if p.look == "nailed":
        out = np.where(metal[..., None] > 0.02, rgb("#6E6863") * metal[..., None], out)
    if p.look in ("plated", "shards"):
        tone = rgb("#86827E") if p.look == "plated" else rgb("#8A7CC0")
        out = np.where(metal[..., None] > 0.02, tone * metal[..., None] * (0.92 if p.look == "plated" else 0.55), out)
    return out


def paint(path: Path, kind: str) -> None:
    ring = rings()
    panels = [SCARF] if kind == "ScarfCape" else [p for p in (PELTS[kind].drawing, PELTS[kind].twin) if p] if kind in PELTS else [SLEEVES[kind].drawing] if kind in SLEEVES else sorted(PANELS[kind].panels, key=lambda p: p.lo)
    w, h = MAP
    out = np.zeros((h, w, 3))
    for k, p in enumerate(panels):
        x0, x1 = k * w // len(panels), (k + 1) * w // len(panels)
        out[:, x0:x1] = np.asarray(Image.fromarray(np.clip(slate_cells(p, PANELS[kind].rows, cell(p, ring)) if p.tablets else cell(p, ring), 0, 255).astype(np.uint8)).resize((x1 - x0, h), Image.LANCZOS)).astype(float)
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
