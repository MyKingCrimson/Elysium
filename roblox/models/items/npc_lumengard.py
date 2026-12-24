"""The people of Lumengard and the convoy, dressed like Hearthholm and the Gilded Path: full clothes, a role piece, a story detail.

Purpose: Senior Inquisitor Maren Holt, Aldo Venn (paladin, day eleven), Sister Pell (priest of Agni), Corwen (hired blade),
Prior Anselm (priest of Asthopholes). Quest rule: no chit, no reservoir component, no notes of the rite, and nothing that
says what Corwen's glove is for: it reads as a falconer's glove, on one arm.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py, npc_road.py, npc_brewham.py, npc_vessina.py (cape, collar, sash).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_auramvale import _sleeve
from npc_brewham import _box
from npc_gear import _band, _on, _round, _skirt
from npc_road import _belt
from npc_vessina import SILVER, _cape, _collar, _hem, _sash

WORKSHOP = S

BRASS = K.BRASS


def _flame(x, z):
    """The drop with a hollow heart that the Inquisition and the priests of Agni both wear (it is on their drawn clothes)."""
    half = 0.62 * np.clip(1 - z, 0, 1) ** 0.9 * np.clip(z + 1, 0, 1) ** 0.45
    inner = 0.3 * np.clip(0.25 - z, 0, 1) ** 0.8 * np.clip((z + 0.72) * 2, 0, 1) ** 0.5
    return (np.abs(x) < half) & ~(np.abs(x) < inner)


# --------------------------------------------------------------------------
# Senior Inquisitor Maren Holt: black, bone and one line of red; everything done up to the chin
# --------------------------------------------------------------------------
SOOT, SOOT_DARK, BLOODLINE, BONE = "Cloth#45414A~s1.2", "Cloth#2C2930~s1.2", "Cloth#8E2F34~s1.2", "Cloth#E4DED0~s1.1"


def holt():
    """A closed shoulder cape and a collar like a wall, over a plain front buttoned to the chin. The clasp at the throat has a hairline crack, polished until it hardly shows."""
    paint = lambda u, v: np.where(_hem(u, v, 0.035), 1, 0)
    cape = _cape("Cape", [SOOT, BLOODLINE], 0.035, 0.93, 1.3, 0.0, -0.45, deep=0.68, ranks=25, folds=4, paint=paint, relief=lambda u, v: 0.008 * _hem(u, v, 0.035))
    collar = _collar("Collar", [SOOT, BONE], 0.34, 0.1, gap=0.07, thick=0.045)
    plate = S.skin("Clasp", "Bone", lambda u, v: ((v - 0.5) * 0.44, -0.79 - 0.03 * np.cos((v - 0.5) * 3), 0.92 - 0.5 * u), (0, 0.5, 1), np.linspace(0, 1, 4), 0.04,
                   lambda u, v: 0.012 * ((np.abs(v - 0.5) > 0.43) | (np.abs(u - 0.5) > 0.44)) - 0.03 * (np.abs(v - 0.62 - 0.05 * np.sin(u * 21) - 0.12 * (u - 0.3)) < 0.012) * (u < 0.7),
                   [SILVER, "Bone#7E7A74~r0.6~h0.1"], lambda u, v: (np.maximum(np.abs(v - 0.5), np.abs(u - 0.5)) > 0.4).astype(int), fine=(130, 120))
    placket = lambda u, v: np.abs(v - 0.5) < 0.09
    front = S.skin("Front", "Cloth", lambda u, v: ((v - 0.5) * 1.44, -0.55 - 0.03 * np.sin(np.pi * np.clip(v, 0, 1)), 0.78 - 1.56 * u), (0, 1), np.linspace(0, 1, 4), 0.02, lambda u, v: 0.008 * placket(u, v), [SOOT, SOOT_DARK], lambda u, v: (np.abs(np.abs(v - 0.5) - 0.09) < 0.01).astype(int), fine=(120, 120))
    buttons = [S.stud((0, -0.6, 0.36 - 0.2 * i), 0.035, "Bone#8C8984~r0.5~h0.1", 0) for i in range(6)]
    return _on("UpperTorso", [cape, collar, plate, front, buttons])


def holt_skirt():
    """The long cassock. Twelve iron beads on the belt, because the order counts to twelve, and the register everyone the ring marks is written in."""
    seam = lambda u, v: np.abs(v - 0.5) < 0.008
    hem = lambda u: u > 0.95
    ash = lambda u, v: u > 0.985 - 0.05 * np.abs(np.sin(v * 37) * np.sin(v * 91 + 1))
    skirt = _skirt("Skirt", (1.05, 0.565), (1.3, 1.16), 2.92, 7, [SOOT, BLOODLINE, SOOT_DARK, "Cloth#7A746E~s1.6"], lambda u, v: np.where(ash(u, v), 3, np.where(seam(u, v), 1, np.where(hem(u), 2, 0))), lambda u, v: 0.006 * seam(u, v), train=0.12)
    sash = _sash("Sash", BLOODLINE, 0.33, 0.33, side=1.06, front=0.6, back=0.6)
    at = lambda t: (-0.82 + 0.62 * t, -0.68 - 0.1 * np.sin(np.pi * t), 0.08 - 0.62 * np.sin(np.pi * t) ** 0.8)
    string = S.bar("BeadString", "Cloth", [at(t) for t in np.linspace(0, 1, 8)], [(0.014, 0.014)] * 8, segs=4, square=2, fine_family="Cloth#8E2F34~s2")
    beads = [S.turned(f"Bead{i}", "Iron", [(0, 0.052), (0.052, 0), (0, -0.052)], 6, at=at(t), fine_family="Bone#8C8984~r0.5~h0.1", fine_profile=[(0, 0.052), (0.037, 0.037), (0.052, 0), (0.037, -0.037), (0, -0.052)]) for i, t in enumerate(np.linspace(0.06, 0.94, 12))]
    x, y, z = 0.6, -0.83, -0.42
    book = [_box("Book", "Leather", "Cloth#5A2A2E~s0.8", (x, y, z), (0.24, 0.075, 0.31)), _box("Pages", "Bone", "Bone#EFE5CC~r1.3~h0.15", (x + 0.02, y, z), (0.235, 0.055, 0.29)), _box("Lock", "Brass", SILVER, (x + 0.2, y - 0.075, z), (0.05, 0.02, 0.06)),
            S.bar("BookStrap", "Leather", [(x - 0.08, -0.62, 0.16), (x - 0.08, -0.74, 0.06), (x - 0.08, y - 0.07, -0.12), (x - 0.08, y - 0.085, -0.7)], [(0.035, 0.012)] * 4, side=(1, 0, 0), fine_family=SOOT_DARK),
            S.bar("Marker", "Cloth", [(x + 0.08, y - 0.02, z - 0.28), (x + 0.1, y - 0.03, z - 0.46)], [(0.025, 0.008)] * 2, side=(1, 0, 0), fine_family="Cloth#C24A48~s1.5")]
    return _on("LowerTorso", [skirt, sash, string, beads, book])


# --------------------------------------------------------------------------
# Aldo Venn: he wears the armour of the Wall; these go over it
# --------------------------------------------------------------------------
GOLD_CLOTH, GOLD_DARK, WHITE = "Cloth#D9A94A~s1.2", "Cloth#94692A~s1.3", "Cloth#EFE9DA~s1.2"


def venn_cape():
    """The white cape of the line, a reservoir's rings in gold thread. It hangs clear of the relics on the back plate."""
    def surf(u, v):
        w = (v - 0.5) * 2
        wide = np.interp(u, (0, 0.1, 1), (0.78, 0.95, 1.32))
        fold = 0.05 * np.cos(w * 4 * np.pi) * np.clip(u * 1.6, 0, 1)
        return -w * wide, np.interp(u, (0, 0.1, 0.4, 1), (0.6, 0.98, 1.16, 1.24)) - 0.16 * np.abs(w) ** 4 * np.clip(u * 4, 0, 1) + fold, np.interp(u, (0, 0.1, 1), (0.92, 0.84, -2.5)) - 0.04 * w ** 2
    ring = lambda u, v: np.hypot((v - 0.5) * 2.3, (u - 0.42) * 3.3)
    mark = lambda u, v: (np.abs(ring(u, v) - 0.62) < 0.045) | (np.abs(ring(u, v) - 0.44) < 0.025) | (ring(u, v) < 0.2)
    ray = lambda u, v: (np.abs(ring(u, v) - 0.78) < 0.07) & (np.abs((np.arctan2((u - 0.42) * 3.3, (v - 0.5) * 2.3) / (2 * np.pi) * 12) % 1 - 0.5) < 0.09)
    edge = lambda u, v: (np.minimum(v, 1 - v) < 0.035) | (u > 0.95)
    return _on("UpperTorso", S.skin("Cape", "Cloth", surf, (0, 0.1, 0.4, 0.7, 1), np.linspace(0, 1, 13), 0.045, lambda u, v: 0.008 * (mark(u, v) | ray(u, v) | edge(u, v)), [WHITE, GOLD_CLOTH, GOLD_DARK],
                                       lambda u, v: np.where(mark(u, v) | ray(u, v), 1, np.where(edge(u, v), 2, 0)), fine=(320, 260)))


def venn_cord():
    """A day cord: one knot for each day on the line. There are eleven, and no room for a twelfth."""
    y = -0.86
    line = lambda t: (0.62 + 0.05 * np.sin(t * 5), y - 0.1 * t, 0.14 - 1.55 * t)
    cord = S.bar("DayCord", "Cloth", [(0.6, -0.66, 0.2)] + [line(t) for t in np.linspace(0, 1, 6)], [(0.03, 0.026)] * 7, segs=5, square=2, twist=20, fine_family=WHITE)
    knots = [S.turned(f"Knot{i}", "Cloth", [(0, 0.05), (0.07, 0.02), (0.07, -0.02), (0, -0.05)], 6, at=line(t), fine_family=GOLD_CLOTH if i < 10 else "Cloth#B8473C~s1.2") for i, t in enumerate(np.linspace(0.08, 0.94, 11))]
    tassel = S.turned("Tassel", "Cloth", [(0, 0.05), (0.04, 0.02), (0.08, -0.2), (0, -0.2)], 6, at=line(1.02), fine_family=WHITE)
    return _on("LowerTorso", [cord, knots, tassel])


# --------------------------------------------------------------------------
# Sister Pell: ember orange, firewood, and a dead man's stole
# --------------------------------------------------------------------------
EMBER, EMBER_DARK, CHAR, ASH = "Cloth#CE6F2E~s1.2", "Cloth#8A3E1C~s1.2", "Cloth#3E3532~s1.4", "Cloth#D8CEBC~s1.3"


def pell():
    """The high priest's stole, made for somebody a head taller and pinned up at both ends; the day's wood for the Flame on her back."""
    def stole(side):
        def surf(u, v):  # u from the back over the shoulder down the front
            w = (v - 0.5) * 2
            y = np.interp(u, (0, 0.2, 0.32, 0.46, 0.6, 1), (0.58, 0.58, 0.45, -0.36, -0.58, -0.62))
            z = np.interp(u, (0, 0.2, 0.32, 0.46, 0.6, 1), (0.1, 0.62, 0.89, 0.89, 0.6, -0.72))
            return side * (0.5 + 0.02 * np.sin(u * 8)) + w * 0.2, y - 0.02 * np.cos(w * 1.5) * np.sign(y) * -1, z
        flame = lambda u, v: _flame((v - 0.5) * 2.6, 1 - 2 * np.clip((u - 0.74) / 0.18, 0, 1)) & (u > 0.74) & (u < 0.92)
        edge = lambda u, v: np.abs(v - 0.5) > 0.42
        return S.skin(f"Stole{side}", "Cloth", surf, (0, 0.2, 0.32, 0.46, 0.6, 1), np.linspace(0, 1, 3), 0.035, lambda u, v: 0.007 * (flame(u, v) | edge(u, v)), [ASH, EMBER, "Cloth#C9A254~s2"], lambda u, v: np.where(flame(u, v), 1, np.where(edge(u, v), 2, 0)), fine=(300, 70))
    # the spare length folded up in front: round at the fold, its loose edge hanging a little askew
    tucks = [S.skin(f"Tuck{x}", "Cloth", lambda u, v, x=x: (x * 0.5 + (v - 0.5) * (0.43 - 0.03 * u), np.interp(u, (0, 0.12, 1), (-0.64, -0.676, -0.63)) - 0.012 * np.sin(np.pi * np.clip(v, 0, 1)), np.interp(u, (0, 0.12, 1), (-0.75, -0.72, -0.42 + 0.0 * x)) + 0.09 * x * (v - 0.5) * np.clip(u, 0, 1)),
                    (0, 0.12, 1), np.linspace(0, 1, 3), 0.04, lambda u, v: 0.006 * (np.abs(v - 0.5) > 0.42), [ASH, "Cloth#C9A254~s2"], lambda u, v: ((np.abs(v - 0.5) > 0.42) | (u > 0.88)).astype(int), fine=(90, 70)) for x in (-1, 1)]
    pins = [S.bar(f"Pin{x}", "Brass", [(x * 0.5 - 0.1, -0.7, -0.53), (x * 0.5 + 0.1, -0.705, -0.5)], [(0.014, 0.014)] * 2, segs=4, square=2, fine_family=BRASS) for x in (-1, 1)]
    rng = np.random.default_rng(3)
    logs = []
    bark, cut = "Timber#8A6A4C~g~s1.5", "Bone#D8B27E~s2~r1.4"
    for i, (y, z) in enumerate(((0.82, -0.32), (1.12, -0.34), (0.96, -0.08), (0.74, -0.05), (1.2, -0.06), (0.98, 0.18), (0.78, 0.22))):
        long, r, lean = rng.uniform(0.82, 1.02), rng.uniform(0.1, 0.135), rng.uniform(-3, 3)
        logs.append([forge.place(o, at=(rng.uniform(-0.05, 0.05), y, z), rot=(0, 90 + lean, 0)) for o in S._flat(S.turned(f"Log{i}", "Timber", [(0, long), (r, long), (r * 0.95, -long), (0, -long)], 7, fine_family=bark))])
        logs.append([S.detail(forge.place(forge.lathe(f"Cut{i}{e}", cut, [(0, 0.012), (r * 0.82, 0.012), (r * 0.82, -0.012)], 16), at=(e * long, y, z - e * long * np.sin(np.radians(lean)) * 0), rot=(0, 90, 0))) for e in (-1, 1)])
    ropes = [S.loop(f"Tie{x}", "Cloth", lambda u, x=x: (x + 0 * u, 0.98 + 0.4 * _round(np.sin(2 * np.pi * u), 0.7), -0.06 + 0.42 * _round(np.cos(2 * np.pi * u), 0.7)), (0.035, 0.03), 10, 4, side=(1, 0, 0), families=["Cloth#B99C68~s3"]) for x in (-0.5, 0.5)]
    slings = [S.bar(f"Sling{x}", "Cloth", [(x * 0.52, 0.64, 0.3), (x * 0.8, 0.45, 0.86), (x * 0.84, 0, 0.88), (x * 0.86, -0.5, 0.78), (x * 0.96, -0.52, 0.0), (x * 1.04, 0.1, -0.3), (x * 0.6, 0.62, -0.3)], [(0.05, 0.02)] * 7, side=(1, 0, 0), fine_family="Cloth#A88C5E~s2.5", follow=True) for x in (-1, 1)]
    return _on("UpperTorso", [stole(-1), stole(1), tucks, pins, logs, ropes, slings])


def pell_skirt():
    """Ember cloth that goes to charcoal at the hem, where it has caught more than once; tinderbox and fire tongs."""
    tongue = lambda v: 0.72 + 0.1 * np.abs(((v * 18) % 1) - 0.5) * 2 + 0.05 * np.sin(v * 2 * np.pi * 7)
    burnt = lambda u, v: u > tongue(v) + 0.09
    glow = lambda u, v: (u > tongue(v)) & ~burnt(u, v)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.32, 1.17), 2.8, 9, [EMBER, "Cloth#E8A848~s1.2", CHAR], lambda u, v: np.where(burnt(u, v), 2, np.where(glow(u, v), 1, 0)), lambda u, v: 0.006 * glow(u, v), train=0.12)
    sash = _band("Sash", 0.13, 0.1, EMBER_DARK, side=1.075, front=0.62, back=0.61)
    tin = [_box("Tinder", "Iron", "Bone#8E867C~r0.7~h0.2", (0.6, -0.8, -0.22), (0.17, 0.08, 0.12)), _box("Lid", "Iron", "Bone#A79E92~r0.6~h0.2", (0.6, -0.8, -0.08), (0.18, 0.09, 0.025)),
           S.bar("TinStrap", "Leather", [(0.6, -0.64, 0.14), (0.6, -0.76, 0.08), (0.6, -0.8, -0.05)], [(0.04, 0.014)] * 3, side=(1, 0, 0), fine_family=CHAR)]
    grip = "Bone#77716A~r0.8~h0.2"
    tongs = [S.bar(f"Tong{d}", "Iron", [(-0.6 + d, -0.69, 0.16), (-0.6 + d * 0.3, -0.76, -0.15), (-0.6 + d * 2.0, -0.8, -0.75), (-0.6 + d * 0.5, -0.84, -1.0)], [(0.024, 0.02)] * 4, side=(1, 0, 0), segs=5, square=2, fine_family=grip, follow=True) for d in (-0.05, 0.05)]
    return _on("LowerTorso", [skirt, sash, tin, tongs])


# --------------------------------------------------------------------------
# Corwen: a good hired blade, a good cloak, an archer's glove
# --------------------------------------------------------------------------
STEEL_BLUE, STEEL_DARK, TAN, TAN_DARK = "Cloth#4F6D84~s1.3", "Cloth#33475A~s1.3", "Cloth#8E6C48~s1.2", "Cloth#5E4630~s1.6"


def corwen():
    """A road cloak thrown back over the left shoulder, a rolled blanket across the back."""
    paint = lambda u, v: np.where(_hem(u, v, 0.03), 1, 0)
    cloak = _cape("Cloak", [STEEL_BLUE, STEEL_DARK], 0.1, 0.6, 1.36, -0.6, -1.95, deep=0.78, ranks=19, folds=6, paint=paint, relief=lambda u, v: 0.008 * _hem(u, v, 0.03))
    hood = S.loop("Hood", "Cloth", lambda u: (0.84 * np.sin(2 * np.pi * u), 0.06 - 0.62 * _round(np.cos(2 * np.pi * u), 0.8), 0.88 - 0.12 * np.clip(np.cos(2 * np.pi * u), 0, 1) + 0.05 * np.clip(-np.cos(2 * np.pi * u), 0, 1)), (0.16, 0.13), 16, 6, side=(0, 0, 1), square=2.4, relief=lambda u, v: 0.014 * np.sin(2 * np.pi * (2 * v + 4 * u)), families=[STEEL_BLUE])
    clasp = S.turned("Brooch", "Brass", [(0, 0.05), (0.12, 0.03), (0.15, -0.02)], 8, at=(-0.42, -0.68, 0.66), rot=(90, 0, 0), fine_family=SILVER, fine_profile=[(0, 0.04), (0.05, 0.04), (0.06, 0.015), (0.09, 0.015), (0.1, 0.04), (0.13, 0.03), (0.15, -0.02)])
    roll = S.turned("Blanket", "Cloth", [(0, 0.95), (0.2, 0.93), (0.22, 0), (0.2, -0.93), (0, -0.95)], 9, at=(0.0, 0.98, 0.42), rot=(0, 78, 0), fine_family="Cloth#B9AC92~s1.4")
    ties = [S.detail(forge.place(forge.lathe(f"RollTie{x}", "Leather#6A4A30~s3~h0.5", [(0.215, 0.035), (0.24, 0.03), (0.24, -0.03), (0.215, -0.035)], 24), at=(x, 0.98, 0.42 - x * 0.21), rot=(0, 78, 0))) for x in (-0.55, 0.55)]
    strap = S.bar("RollStrap", "Leather", [(0.62, 0.86, 0.3), (0.7, 0.4, 0.92), (0.62, -0.4, 0.9), (0.2, -0.62, 0.36), (-0.6, -0.62, -0.3), (-1.03, -0.45, -0.55), (-1.05, 0.4, -0.3), (-0.62, 0.84, 0.5)], [(0.06, 0.018)] * 8, side=(0.6, 0, 0.8), fine_family="Leather#8A6242~s3~h0.5", follow=True)
    return _on("UpperTorso", [cloak, hood, clasp, roll, ties, strap])


def corwen_belt():
    """A waterskin, a road map in its case, a spare bridle ring: a man who earns his pay on the road."""
    skin_ = [forge.place(o, at=(0.62, -0.8, -0.34), rot=(0, 10, 0)) for o in S._flat(S.tube("Waterskin", "Leather", lambda a, z: np.interp(z, (-0.34, -0.28, -0.08, 0.14, 0.24, 0.34), (0.06, 0.19, 0.24, 0.13, 0.055, 0.06)), (-0.34, -0.28, -0.08, 0.14, 0.24, 0.34), 9, squash=0.55, families=["Leather#A87850~s3~h0.5"], fine=(60, 90)))]
    cap = S.turned("Stopper", "Bone", [(0, 0.07), (0.05, 0.06), (0.05, -0.02)], 6, at=(0.68, -0.8, 0.0), rot=(0, 10, 0), fine_family="Bone#D8C39A~r1.2")
    sling = S.bar("SkinSling", "Leather", [(0.6, -0.6, 0.12), (0.62, -0.74, 0.08), (0.65, -0.8, -0.1)], [(0.035, 0.014)] * 3, side=(1, 0, 0), fine_family="Leather#6A4A30~s3~h0.5")
    tube = S.turned("MapCase", "Leather", [(0, 0.42), (0.1, 0.42), (0.1, -0.42), (0, -0.42)], 8, at=(-0.62, -0.74, -0.16), rot=(0, 62, 0), fine_family="Leather#8A5E3E~s3~h0.5", fine_profile=[(0, 0.42), (0.11, 0.42), (0.11, 0.3), (0.095, 0.29), (0.095, -0.36), (0.11, -0.37), (0.11, -0.42), (0, -0.42)])
    ring = S.loop("Ring", "Brass", lambda u: (-0.12 + 0.085 * np.sin(2 * np.pi * u), -0.66 + 0 * u, -0.04 + 0.085 * np.cos(2 * np.pi * u)), (0.018, 0.018), 9, 4, side=(0, 1, 0), families=[SILVER])
    return _on("LowerTorso", [_belt("Belt", 0.08, "Leather#7A5638~s3~h0.6", "Leather#4A3626~s4~h0.5", 0.12), skin_, cap, sling, tube, ring])


def _square(v):
    """Round a square with cut corners at an even pace: v 0 = behind, 0.25 = the character's left, 0.5 = in front."""
    side = lambda t: np.clip(4 / np.pi * np.arcsin(np.clip(t, -1, 1)), -1, 1)
    x, y = side(np.sin(2 * np.pi * v)), side(np.cos(2 * np.pi * v))
    cut = 1 - np.clip(np.abs(x) + np.abs(y) - 1.97, 0, 1) / 2
    return x * cut, y * cut


SQUARE = np.sort([(k + d) / 4 + 0.125 for k in range(4) for d in (-0.015, 0.015)] + [0.0, 1.0])


LINEN = ["Cloth#8C8676~s1.4", "Cloth#6A6558~s1.4"]


def _shirt_arm(name, half, high, low, cuff):
    """The linen shirt under the mail, close round the arm from z = high to low (studs; half = half the arm's width)."""
    crease = lambda u, v: 0.005 * np.sin(u * 15 + 2.5 * np.sin(v * 6 * np.pi))
    return S.skin(name, "Cloth", lambda u, v: (half * _square(v)[0], half * _square(v)[1], high + (low - high) * u), (0, 0.5, 1), SQUARE, 0.0,
                  lambda u, v: crease(u, v) + 0.008 * (u > cuff), LINEN, lambda u, v: (u > cuff).astype(int), fine=(120, 300))


def corwen_sleeve():
    """The shirt between the mail and the elbow. The same mesh serves both arms; the game sets upper arms further off the body, so it is narrower here."""
    return _on("UpperArm", [_shirt_arm("Sleeve", 0.446, -0.2, -0.54, 2)])


def corwen_forearm():
    """The shirt down to the wrist. Right arm."""
    return _on("LowerArm", [_shirt_arm("Forearm", 0.481, 0.505, -0.48, 0.88)])


def corwen_glove():
    """An archer's glove, forearm: thin tan leather close to the arm, laced down the front. Left arm only."""
    across = lambda v: v - 0.5
    zigzag = lambda u: 0.022 * (4 * np.abs((u * 6) % 1 - 0.5) - 1)
    lace = lambda u, v: (np.minimum(np.abs(across(v) - zigzag(u)), np.abs(across(v) + zigzag(u))) < 0.0045) & (u > 0.16) & (u < 0.94)
    slit = lambda u, v: (np.abs(across(v)) < 0.013) & (u > 0.12)
    cuff = lambda u: u < 0.07
    crease = lambda u, v: 0.004 * np.sin(u * 17 + 2 * np.sin(v * 4 * np.pi))
    wide = lambda u: np.interp(u, (0, 0.5, 1), (0.489, 0.484, 0.481))
    glove = S.skin("Forearm", "Cloth", lambda u, v: (wide(u) * _square(v)[0], wide(u) * _square(v)[1], 0.36 - 0.92 * u + 0.05 * np.cos(4 * np.pi * v) * np.clip(1 - 4 * u, 0, 1)), (0, 0.5, 1), SQUARE, 0.0,
                   lambda u, v: crease(u, v) + 0.01 * lace(u, v) - 0.008 * slit(u, v) + 0.008 * cuff(u), [TAN, TAN_DARK, "Cloth#D2B78C~s1.6"], lambda u, v: np.where(lace(u, v), 2, np.where(slit(u, v) | cuff(u), 1, 0)), fine=(170, 420))
    return _on("LowerArm", [glove, _shirt_arm("Sleeve", 0.476, 0.505, 0.26, 2)])  # the shirt goes into the glove


def corwen_hand():
    """The archer's glove over the hand: four fingers, seams between them, a darker pad where the string runs."""
    rows = (0, 0.1, 0.22, 1)

    def surf(u, v):  # u from under the fist up to the wrist
        out = np.interp(u, rows, (0.02, 0.46, 0.495, 0.487))
        return out * _square(v)[0], out * _square(v)[1], np.interp(u, rows, (-0.178, -0.178, -0.14, 0.17))
    ends = lambda v: np.minimum(np.abs(v - 0.5), np.minimum(v, 1 - v)) < 0.125  # the front and the back of the hand
    finger = lambda u, v: ends(v) & (u < 0.86) & (np.abs((v * 16 + 0.5) % 1 - 0.5) < 0.05)
    pad = lambda u, v: (u < 0.45) & (u > 0.1) & ends(v)
    glove = S.skin("Glove", "Cloth", surf, rows, SQUARE, 0.0, lambda u, v: 0.005 * pad(u, v) - 0.014 * finger(u, v), [TAN, "Cloth#3E2C1E~s1.6", "Cloth#7A5A3A~s1.2"], lambda u, v: np.where(finger(u, v), 1, np.where(pad(u, v), 2, 0)), fine=(160, 480))
    return _on("Hand", [glove])


# --------------------------------------------------------------------------
# Prior Anselm: noon blue and white, for a god who sits above the others
# --------------------------------------------------------------------------
NOON, NOON_DARK, CLOUD, GILT = "Cloth#4C7FB0~s1.1", "Cloth#2C5078~s1.2", "Cloth#EEEADF~s1.1", "Cloth#D0AC5C~s2.5"


def anselm_hat():
    """A tall straight cap; the higher the seat, the higher the hat."""
    at = (0, 0.12, 0.2, 0.82, 1)

    def surf(u, v):
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.7, 0.76, 0.66, 0.68))
        z = np.interp(u, at, (1.36, 1.35, 1.27, 0.5, 0.4)) - 0.06 * np.clip(-np.cos(a), 0, 1) * u
        return r * np.sin(a), r * np.cos(a), z
    band = lambda u: u > 0.82
    ray = lambda u, v: (np.abs((v * 12) % 1 - 0.5) < 0.05 + 0.12 * np.clip((u - 0.2) / 0.62, 0, 1)) & (u > 0.24) & (u < 0.82)
    hat = S.skin("Cap", "Cloth", surf, at, np.linspace(0, 1, 15), 0.045, lambda u, v: 0.012 * band(u) + 0.006 * ray(u, v), [CLOUD, NOON, GILT], lambda u, v: np.where(np.abs(u - 0.82) < 0.018, 2, np.where(band(u) | ray(u, v), 1, 0)), fine=(200, 400))
    return _on("Head", [hat])


def anselm():
    """A white cope with the sun at its highest on the back; the long prayer book chained shut."""
    sun = lambda u, v: np.hypot((v - 0.5) * 3.6, (u - 0.6) * 2.6)
    ang = lambda u, v: np.arctan2((u - 0.6) * 2.6, (v - 0.5) * 3.6) / (2 * np.pi)
    disc = lambda u, v: (sun(u, v) < 0.24) | (np.abs(sun(u, v) - 0.33) < 0.025) | ((sun(u, v) > 0.4) & (sun(u, v) < 0.62) & (np.abs((ang(u, v) * 12) % 1 - 0.5) < 0.14 * (0.72 - sun(u, v)) / 0.3))
    paint = lambda u, v: np.where(disc(u, v), 2, np.where(_hem(u, v, 0.075), 1, np.where(_hem(u, v, 0.088), 2, 0)))
    cope = _cape("Cope", [CLOUD, NOON, GILT], 0.09, 0.82, 1.36, -1.1, -1.95, deep=0.78, ranks=21, folds=6, paint=paint, relief=lambda u, v: 0.007 * (disc(u, v) | _hem(u, v, 0.088)))
    morse = S.bar("Morse", "Brass", [(-0.42, -0.7, 0.58), (0, -0.76, 0.56), (0.42, -0.7, 0.58)], [(0.07, 0.02), (0.1, 0.03), (0.07, 0.02)], side=(0, 0, 1), square=4, fine_family=BRASS, follow=True)
    gem = S.stud((0, -0.8, 0.56), 0.06, "Gem#4C7FB0~s0.15~h0", 0)
    return _on("UpperTorso", [cope, morse, gem])


def anselm_robe():
    """Under the cope noon blue; at the belt a candle with nine rings, because the work takes between four hours and nine."""
    rim = lambda u, v: np.abs(np.abs(v - 0.5) - 0.07) < 0.006
    hem = lambda u: (u > 0.9) & (u < 0.93) | (u > 0.965)
    robe = _skirt("Gown", (1.05, 0.565), (1.3, 1.16), 2.92, 7, [NOON, CLOUD, GILT], lambda u, v: np.where(rim(u, v) | hem(u), 2, np.where(np.abs(v - 0.5) < 0.07, 1, 0)), lambda u, v: 0.007 * (rim(u, v) | hem(u)), train=0.12)
    sash = _sash("Sash", NOON_DARK, 0.33, 0.33, side=1.06, front=0.6, back=0.6)
    x, y = 0.58, -0.84
    marks = [p for k in range(9) for p in ((0.105, 0.44 - 0.1 * k), (0.095, 0.425 - 0.1 * k), (0.095, 0.4 - 0.1 * k), (0.105, 0.385 - 0.1 * k))]
    candle = S.turned("Candle", "Bone", [(0, 0.52), (0.1, 0.5), (0.105, -0.5), (0, -0.5)], 8, at=(x, y, -0.5), fine_family="Bone#F1E4C2~r0.7~h0.1", fine_profile=[(0, 0.52), (0.085, 0.5), (0.105, 0.47)] + marks + [(0.105, -0.5), (0, -0.5)])
    rings = [S.detail(forge.place(forge.lathe(f"Hour{k}", "Cloth#4C7FB0~s1", [(0.09, 0.012), (0.103, 0.012), (0.103, -0.012), (0.09, -0.012)], 20), at=(x, y, -0.5 + 0.4125 - 0.1 * k))) for k in range(9)]
    wick = S.bar("Wick", "Cloth", [(x, y, 0.0), (x + 0.015, y, 0.09)], [(0.014, 0.014), (0.008, 0.008)], segs=4, square=2, fine_family="Cloth#5A5248~s2")
    straps = [S.bar(f"CandleStrap{i}", "Leather", [(x - 0.13, -0.66, z), (x - 0.1, y - 0.07, z), (x + 0.1, y - 0.07, z), (x + 0.13, -0.66, z)], [(0.035, 0.014)] * 4, side=(0, 0, 1), fine_family=GILT, follow=True) for i, z in enumerate((-0.12, -0.7))]
    x = -0.58
    book = [_box("Book", "Leather", "Cloth#E9E1CE~s0.8", (x, -0.82, -0.42), (0.2, 0.08, 0.36)), _box("Pages", "Bone", "Bone#D8C79C~r1.2~h0.1", (x - 0.018, -0.82, -0.42), (0.195, 0.06, 0.34)), _box("Clasp", "Brass", BRASS, (x, -0.905, -0.42), (0.205, 0.014, 0.035)),
            S.bar("BookSling", "Cloth", [(x, -0.63, 0.18), (x, -0.76, 0.06), (x, -0.86, -0.1)], [(0.05, 0.014)] * 3, side=(1, 0, 0), fine_family=GILT)]
    return _on("LowerTorso", [robe, sash, candle, rings, wick, straps, book])


ITEMS = {"NpcHolt": holt, "NpcHoltSkirt": holt_skirt, "NpcVennCape": venn_cape, "NpcVennCord": venn_cord, "NpcPell": pell, "NpcPellSkirt": pell_skirt,
         "NpcCorwen": corwen, "NpcCorwenBelt": corwen_belt, "NpcCorwenGlove": corwen_glove, "NpcCorwenHand": corwen_hand, "NpcCorwenSleeve": corwen_sleeve, "NpcCorwenForearm": corwen_forearm,
         "NpcAnselmHat": anselm_hat, "NpcAnselm": anselm, "NpcAnselmRobe": anselm_robe}
UNIT_OF = {"NpcHolt": "UpperTorso", "NpcHoltSkirt": "LowerTorso", "NpcVennCape": "UpperTorso", "NpcVennCord": "LowerTorso", "NpcPell": "UpperTorso", "NpcPellSkirt": "LowerTorso",
           "NpcCorwen": "UpperTorso", "NpcCorwenBelt": "LowerTorso", "NpcCorwenGlove": "LowerArm", "NpcCorwenHand": "Hand", "NpcCorwenSleeve": "UpperArm", "NpcCorwenForearm": "LowerArm",
           "NpcAnselmHat": "Head", "NpcAnselm": "UpperTorso", "NpcAnselmRobe": "LowerTorso"}
MAP_SIZE = {name: 256 if UNIT_OF[name] in ("Head", "LowerArm", "Hand") or name == "NpcVennCord" else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"LowerTorso": 0.12}.get(part, 0.05) for name, part in UNIT_OF.items()})  # in shares of the body part
S.CAGE_OF.update({"NpcCorwen": 0.08, "NpcAnselm": 0.08})  # deep folds at the hem
