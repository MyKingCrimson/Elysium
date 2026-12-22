"""Hunters' leathers: seven leather outfits, one per hunted pelt, in the plate kit's finish.

Purpose: plain leather coats whose length shows the tier (a split cloth skirt); the animal shows only in the headwear, one shoulder and
the clasps. Tin and blackened iron fittings, no gold, no glow; only the AlphaWolf wears a hood (owner, Dec 16).
Dependencies: plate.py, armour_smith.py, armour_irons.py, armour_shapes.py, armour_cuts.py.
Public API: PELTS, ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
"""
from __future__ import annotations

import math
from dataclasses import dataclass, replace

import numpy as np

import armour_cuts as Q
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_cuts import seams, shade
from armour_smith import BOX, ELBOW, FULL, KNEE, heading, near
from plate import Tone, disc, groove, limb, noise, panel, ribbon, ridge, rivets, roll, shard, smooth, surface

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py


def dyed(base, like):
    """`like` in another colour, with its own light and dark."""
    f = lambda k: "#" + "".join("%02x" % int(np.clip(int(base[i:i + 2], 16) * k, 0, 255)) for i in (1, 3, 5))
    return replace(like, base=base, light=f(1.55), dark=f(0.42))


leather = lambda h: dyed(h, A.HIDE)
cloth = lambda h: dyed(h, A.BLUE)
hair = lambda h: replace(dyed(h, A.BLUE), rough=0.95, streak=0.0, mottle=0.18)
TIN = replace(A.ST, base="#8E8C84", light="#C9C6BC", dark="#3E3C38")
BLACKENED = replace(A.SOOT, base="#34302E", light="#7A746E", dark="#121010", metal=0.9)
HORN = Tone("#B8A888", "#E6DCC2", "#5A4A34", rough=0.55, metal=0.0, streak=0.10, mottle=0.12, shine=0.1, edge=0.6)


@dataclass
class Pelt:
    coat: Tone
    trim: Tone
    lining: Tone
    fur: Tone
    tip: Tone
    fit: Tone
    skirt: tuple


PELTS = {
    "Hare": Pelt(leather("#8E6A48"), leather("#5E4432"), cloth("#7A8A5E"), hair("#B8A688"), hair("#EDE4D0"), TIN, (("ArmingSkirt", "#8A7450"),)),
    "Deer": Pelt(leather("#86592F"), leather("#4E3522"), cloth("#5E6A44"), hair("#A07A54"), hair("#E2CDAE"), TIN, (("SplitSkirtKnee", "#A07850"),)),
    "Boar": Pelt(leather("#5A2420"), leather("#3E2A22"), cloth("#4A3C30"), hair("#2E2622"), hair("#6E5C4E"), BLACKENED, (("SplitSkirt", "#6A2A26"),)),
    "Wolf": Pelt(leather("#55544F"), leather("#33302E"), cloth("#3E4650"), hair("#4C4A48"), hair("#9A9790"), TIN, (("SplitSkirt", "#6A6864"),)),
    "Bear": Pelt(leather("#46301F"), leather("#5E4632"), cloth("#2F5048"), hair("#3E2A1D"), hair("#8E6A48"), BLACKENED, (("SplitSkirt", "#35564E"),)),
    "AlphaWolf": Pelt(leather("#2A2629"), leather("#443B3E"), cloth("#5A1E2A"), hair("#3C383C"), hair("#E4E0D8"), BLACKENED, (("SplitSkirtLong", "#2E2A2C"),)),
    "Moonmarked": Pelt(leather("#52606E"), leather("#36404C"), cloth("#2C3650"), hair("#8E9AAE"), hair("#DCE4F0"), TIN, (("SplitSkirtLong", "#66748A"),)),
}


# ===================================================================================== fur
def tufts(tip, size=0.24, deep=0.052, seed=3):
    """Long soft locks, each of its own length, combed downward and paling a little toward the points: (relief, layers)."""
    def field(c):
        best = np.zeros_like(c.x)
        sway = c.x + 0.16 * (noise(c.x, c.y, 1.6, seed) - 0.5) + 0.05 * np.sin(c.y * 7 + 3 * noise(c.x, c.y, 1.1, seed + 9))
        wide, long = size * 0.62, size * 3.4
        for k in range(5):  # five coats of hair; no two neighbours end at the same height
            x = sway / wide + 0.37 * k
            lock = np.floor(x)
            start = np.sin(lock * 12.9898 + k * 78.233 + seed) * 43758.5453 % 1
            y = c.y / long + start + k / 5
            s, t = np.abs((x % 1) - 0.5) * 2, y % 1  # t: 0 at the lock's point, 1 at its root
            best = np.maximum(best, np.clip(1.05 - s / (0.10 + 1.6 * np.clip(t, 0, 0.6)), 0, 1) ** 0.6 * (1 - 0.80 * t))
        return best

    def relief(c):
        c.lock = field(c)
        c.strand = noise((c.x + 0.10 * noise(c.x, c.y, 1.6, seed)) * 30, c.y * 1.3, 1.0, seed + 5)
        return 0.85 * deep * c.lock + 0.012 * c.strand
    soft = lambda c: 0.30 * smooth(0.25, 1.0, c.lock) + 0.22 * (c.strand - 0.4) + 0.35 * smooth(0.45, 0.75, noise(c.x, c.y, 1.3, seed + 7))  # drifts of paler hair, not stripes
    return dict(relief=relief, layers=lambda c, h: [(np.clip(soft(c), 0, 0.7), tip)])


def pelt(name, rows, span, p, us=25, n=3.0, ragged=0.10, size=0.24, tone=None, tip=None, low=None, **kw):
    """Fur wrapped round a part, its foot cut into uneven locks: long and short ones, no two alike."""
    def wild(th):
        k = np.round((np.asarray(th) - span[0]) / (span[1] - span[0]) * (us - 1))
        k = k % (us - 1) if span == FULL else k  # the seam meets itself
        dice = lambda a, b: np.sin(k * a + ragged * 40 + b) * 43758.5453 % 1
        long = 0.20 + 2.1 * dice(5.17, 0.0) ** 1.7  # most locks are short, a few hang far down
        return np.where(k % 2 == 1, -ragged * long, -ragged * 0.9 * np.clip(dice(3.3, 2.0) - 0.55, 0, 1) + 0.03 * dice(7.7, 1.0)) + (low(th) if low else 0.0)
    return limb(name, rows, span, n, us=us, vs=len(rows), tone=tone or p.fur, low=wild, rims="b", back=True, thick=0.05, **tufts(tip or p.tip, size), **kw)


# ===================================================================================== shared leather
def core(p, close="single"):
    """The coat's chest: long panels, sewn seams, a front that laces, buttons or buckles over."""
    rows = [(-1.34, 1.03, 0.60), (-1.10, 1.0, 0.565), (-0.45, 1.01, 0.565), (0.0, 1.02, 0.58), (0.35, 1.02, 0.585), (0.62, 1.01, 0.57), (0.80, 0.985, 0.535), (0.845, 0.82, 0.43), (0.85, 0.45, 0.25)]
    edge_x = 0.02 if close == "single" else 0.30

    def relief(c):
        front = near(heading(c), 0) < 60
        x, z = c.P[..., 0], c.P[..., 2]
        fold = front * 0.030 * smooth(edge_x + 0.008, edge_x - 0.008, x)  # one side lies over the other
        stitch = front * 0.010 * ((np.abs(x - edge_x + 0.05) < 0.009) & ((z % 0.07) < 0.04))
        return seams(c) * (~(front & (np.abs(x - edge_x) < 0.12))) + fold + stitch
    return limb("Jack", rows, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=7, tone=p.coat, relief=relief, rims="")


def buttons(p, xs, zs, r=0.045):
    return [disc(f"Button{i}{j}", (x, -0.605, z), (0, -1, 0), r, [(1, 0.0), (0.9, 0.025), (0.5, 0.02), (0, 0.03)], p.fit, 8) for i, x in enumerate(xs) for j, z in enumerate(zs)]


def lapels(p, foot=0.0):
    """The coat's collar turned back over the chest, lining out."""
    out = []
    for s in (-1, 1):
        out.append(shard(f"Lapel{s}", (s * 0.44, -0.60, 0.72), (s * 0.10, -0.635, foot), 0.34, p.lining, (0, -1, 0), thick=0.035, belly=0.42, relief=lambda c: groove(c.e - 0.035, 0.010, 0.008), rims="btlr"))
    return out


def stand(p, high=1.16, gap=34, tone=None, inner=0.76):
    """A collar standing round the neck outside the head, open in front."""
    rows = [(0.66, inner + 0.06, 0.60), (0.80, inner + 0.03, 0.70), (0.90, inner + 0.03, 0.76), (high, inner + 0.10, 0.83)]
    return limb("Stand", rows, (gap, 360 - gap), 2.6, us=13, vs=4, tone=tone or p.coat, rims="tlr", back=True, thick=0.045, relief=lambda c: groove(c.et - 0.04, 0.012, 0.009) + groove(np.minimum(c.u, 1 - c.u) * c.width - 0.04, 0.012, 0.009) + 0.02 * (noise(c.x, c.y, 1.3, 8) - 0.5))


def belt(p, z=-0.92):
    """A broad belt over the seam where the coat's cloth skirt is sewn on."""
    if z > -0.8:
        return Q.belt(p.trim, p.fit, z)
    band = limb("CoatBelt", [(z - 0.13, 1.115, 0.675), (z, 1.125, 0.69), (z + 0.13, 1.085, 0.645)], FULL, 6, us=17, vs=3, tone=p.trim, rims="bt", back=True, thick=0.05, relief=lambda c: groove(np.abs(c.y - c.height / 2) - 0.095, 0.010, 0.009))
    return [band, disc("CoatBuckle", (0, -0.70, z), (0, -1, 0), 0.17, [(1, -0.03), (0.95, 0.04), (0.66, 0.045), (0.58, 0.01), (0, 0.01)], p.fit, 4)]


def strap(p, name, path, width=0.12, across=(0.7, 0, 0.7), us=10):
    return ribbon(name, path, width, p.trim, across=across, us=us, vs=2, thick=0.03, rims="bt", relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006))


def baldric(p):
    return strap(p, "Baldric", [(-0.66, 0.60, 0.40), (-0.70, 0.40, 0.84), (-0.66, 0.0, 0.90), (-0.60, -0.50, 0.82), (-0.42, -0.655, 0.50), (0.0, -0.665, 0.02), (0.45, -0.66, -0.36), (0.72, -0.64, -0.56)], 0.14, us=12)


def capelet(p, tone=None, foot=0.10, point=0.0):
    """A short leather cape sewn to the shoulders, against the rain."""
    rows = [(foot, 1.045, 0.665), (0.45, 1.035, 0.655), (0.72, 1.0, 0.61), (0.87, 0.74, 0.50)]
    return limb("Capelet", rows, FULL, 5, us=[-180, -149, -118, -90, -62, -40, -20, 0, 20, 40, 62, 90, 118, 149, 180], vs=4, tone=tone or p.coat, rims="b", back=True, thick=0.04, low=lambda th: -point * np.clip(1 - near(th, 180) / 50, 0, 1) + 0.18 * np.clip(1 - near(th, 0) / 30, 0, 1),
                relief=lambda c: groove(c.eb - 0.045, 0.012, 0.009) + 0.030 * (noise(c.x * 0.8, c.y * 0.4, 2.0, 6) - 0.5))


def arm(p):
    """The coat's leather sleeve with a seam down the outside."""
    return limb("CoatSleeve", [(-0.60, 0.56, 0.56), (-0.42, 0.59, 0.59), (-0.10, 0.58, 0.58), (0.36, 0.575, 0.575)], FULL, 5.0, us=BOX, vs=5, tone=p.coat, rims="b", thick=0.05,
                relief=lambda c: seams(c) + 0.045 * (noise(c.x * 0.5, c.y * 2.2, 2.4, 5) - 0.5))


def cap(p, tone=None, low=0.0):
    """The sleeve head: a leather cap over the shoulder."""
    rows = [(0.20 + low, 0.64, 0.64), (0.50, 0.65, 0.645), (0.68, 0.54, 0.54), (0.80, 0.28, 0.28), (0.835, 0.004, 0.004)]
    return limb("LeatherCap", rows, FULL, 3.2, us=15, vs=5, tone=tone or p.coat, rims="b", thick=0.045, low=lambda th: 0.36 * A.window(th, -90, 38, 24), relief=lambda c: groove(c.eb - 0.045, 0.012, 0.009) + groove(c.eb - 0.08, 0.010, 0.007) + 0.02 * (noise(c.x, c.y, 1.3, 3) - 0.5))


def cuffed(p, deep=0.34, buckles=0):
    """The sleeve's foot turned back in a deep cuff, lining out."""
    low = limb("Sleeve", [(-0.50, 0.55, 0.55), (0.0, 0.56, 0.56), (0.44, 0.55, 0.55)], FULL, 6, us=BOX, vs=4, tone=p.coat, relief=lambda c: seams(c) + 0.035 * (noise(c.x * 0.5, c.y * 2.2, 2.4, 9) - 0.5), rims="")
    fold = limb("TurnedCuff", [(-0.46, 0.60, 0.60), (-0.46 + deep * 0.6, 0.63, 0.63), (-0.46 + deep, 0.655, 0.655)], FULL, 5.5, us=BOX, vs=3, tone=p.lining if not buckles else p.trim, rims="bt", back=True, thick=0.04, high=lambda th: 0.10 * A.window(th, 90, 30, 30), relief=lambda c: groove(c.et - 0.035, 0.010, 0.008) + groove(c.eb - 0.035, 0.010, 0.008))
    parts = [low, A.joint(p.coat, ELBOW), fold]
    for i in range(buckles):
        parts.append(disc(f"CuffStud{i}", (0.645, 0, -0.34 + 0.14 * i), (1, 0, 0), 0.045, [(1, 0), (0.9, 0.025), (0, 0.035)], p.fit, 8))
    return parts


def guarded(p):
    """The lower arm in a laced leather guard."""
    parts = cuffed(p, 0.0001)[:2]
    parts.append(limb("Guard", [(-0.42, 0.595, 0.595), (0.0, 0.61, 0.61), (0.36, 0.60, 0.60)], (0, 180), 5.5, us=9, vs=3, tone=p.trim, rims="btlr", thick=0.045, relief=lambda c: groove(c.e - 0.035, 0.010, 0.008) + groove(np.abs(((c.u * 3) % 1) - 0.5) * 0.4, 0.012, 0.010)))
    for i, z in enumerate((-0.30, -0.02, 0.24)):
        parts.append(limb(f"Buckled{i}", [(z - 0.045, 0.605, 0.605), (z + 0.045, 0.61, 0.61)], FULL, 5.5, us=BOX, vs=2, tone=shade(p.trim, 0.7), rims="bt", thick=0.022))
        parts.append(disc(f"GuardStud{i}", (0.64, 0, z), (1, 0, 0), 0.055, [(1, 0), (0.95, 0.03), (0.6, 0.03), (0.5, 0.005), (0, 0.0)], p.fit, 4))
    return parts


def gloves(p):
    return [S.glove(p.trim), limb("Cuff", [(0.02, 0.585, 0.585), (0.12, 0.60, 0.60), (0.22, 0.60, 0.60)], FULL, 5.5, us=BOX, vs=3, tone=shade(p.trim, 0.75), rims="tb", back=True, thick=0.03, relief=lambda c: groove(c.y - c.height / 2, 0.012, 0.009))]


def breeches(p):
    return [limb("Breeches", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.72, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=shade(p.lining, 0.75), rims="", relief=lambda c: 0.04 * (noise(c.x * 0.5, c.y * 1.6, 2.4, 5) - 0.5) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def tall_boot(p, straps=2, fur=False, top=0.36):
    """A tall boot, strapped down the outside; the hunting coats wear fur or a turned top."""
    parts = [limb("Shaft", [(-0.60, 0.56, 0.57), (-0.1, 0.57, 0.585), (0.36, 0.575, 0.585)], FULL, 6, us=BOX, vs=3, tone=p.trim, rims="", relief=lambda c: seams(c) + 0.04 * (noise(c.x * 0.5, c.y * 2.0, 2.0, 4) - 0.5)), A.joint(shade(p.lining, 0.75), KNEE)]
    if fur:
        parts.append(pelt("BootFur", [(0.06, 0.64, 0.65), (0.24, 0.65, 0.66), (0.42, 0.60, 0.61)], FULL, p, us=25, n=5.0, ragged=0.07, size=0.20))
    else:
        parts.append(limb("Fold", [(0.06, 0.65, 0.66), (0.20, 0.64, 0.65), (top, 0.60, 0.61)], FULL, 5.5, us=BOX, vs=3, tone=shade(p.trim, 0.78), rims="b", back=True, thick=0.04, relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009)))
    for i in range(straps):
        z = -0.42 + 0.22 * i
        parts.append(limb(f"BootStrap{i}", [(z - 0.045, 0.585, 0.60), (z + 0.045, 0.588, 0.603)], FULL, 6, us=BOX, vs=2, tone=shade(p.trim, 0.65), rims="bt", thick=0.022))
        parts.append(disc(f"BootBuckle{i}", (0.60, 0, z), (1, 0, 0), 0.06, [(1, 0), (0.95, 0.03), (0.6, 0.03), (0.5, 0.005), (0, 0.0)], p.fit, 4))
    return parts


def shoes(p):
    return S.sole(p.trim, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + groove(np.abs(c.P[..., 1] + 0.42), 0.014, 0.010))


# ----------------------------------------------------------------- headwear
def crown(p, tone, rows, relief=None, name="Crown", **kw):
    return limb(name, rows, FULL, kw.pop("n", 2.4), us=17, vs=len(rows), tone=tone, rims="b", thick=0.045, relief=relief or (lambda c: groove(np.abs(((c.u * 4 + 0.5) % 1) - 0.5) * c.width / 4, 0.012, 0.010) + 0.03 * (noise(c.x, c.y, 1.4, 6) - 0.5)), **kw)


def nape(p, tone, foot=-0.45, span=64):
    """Leather falling from the hat over ears and neck."""
    return limb("Nape", [(foot, 0.72, 0.74), (-0.15, 0.68, 0.70), (0.22, 0.655, 0.675)], (span, 360 - span), 2.6, us=13, vs=3, tone=tone, rims="blr", back=True, thick=0.04, relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009) + 0.03 * (noise(c.x, c.y * 0.6, 1.5, 7) - 0.5))


def ear(name, at, tip, width, p, out=(0, -1, 0), lining=None):
    """A beast's ear: a furred leaf with a paler hollow."""
    return shard(name, at, tip, width, p.fur, out, thick=-0.045, belly=0.45, us=5, vs=(0, 0.25, 0.5, 0.78, 1), rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 60)) , layers=lambda c, h: [(smooth(0.030, 0.055, c.e), lining or p.tip)])


def tusk(name, path, r, tone=HORN):
    return roll(name, path, lambda u: r * (1.02 - u) ** 0.65, tone, us=6, sides=7, thick=0)


# the wolf's jaw from cheek to nose: (y, half width, bridge z, lip z), and its lower half: (y, half width, lip z, chin z)
UPPER_JAW = [(-0.30, 0.660, -0.170, -0.330), (-0.52, 0.585, -0.150, -0.345), (-0.640, 0.355, -0.040, -0.355), (-0.72, 0.270, -0.020, -0.350), (-0.95, 0.222, -0.060, -0.330), (-1.17, 0.188, -0.105, -0.315), (-1.265, 0.140, -0.135, -0.305), (-1.290, 0.012, -0.200, -0.250)]
LOWER_JAW = [(-0.30, 0.630, -0.330, -0.500), (-0.52, 0.540, -0.375, -0.565), (-0.66, 0.300, -0.420, -0.610), (-0.90, 0.185, -0.445, -0.600), (-1.09, 0.150, -0.450, -0.565), (-1.150, 0.012, -0.470, -0.520)]
NOSE = Tone("#0E0C0C", "#34302E", "#050404", rough=0.85, metal=0.0, streak=0.0, mottle=0.10, shine=0.0, edge=0.35)
# half a snout's section, lip to middle: a steep side plane, a hard corner, a flat bridge
SECTION = ((0.0, 0.12, 0.24, 0.33, 0.41, 0.5), (1.0, 0.94, 0.78, 0.60, 0.40, 0.0), (0.0, 0.34, 0.74, 0.95, 1.0, 1.0))


def jaw(name, rows, tone, **kw):
    """Half a beast's snout: side plane, bridge, side plane, drawn along from the cheeks (v = 0) to the nose (v = 1)."""
    t = np.linspace(0, 1, len(rows))
    fy, fw, crest, lip = (K.PchipInterpolator(t, [r[k] for r in rows]) for k in range(4))
    if name == "ChinGuard":
        crest, lip = lip, crest
    out, up = (K.PchipInterpolator(SECTION[0], k) for k in SECTION[1:])

    def base(u, v):
        half = np.minimum(u, 1 - u)
        return np.stack([np.where(u < 0.5, -1, 1) * out(half) * fw(v), fy(v), lip(v) + up(half) * (crest(v) - lip(v))], -1)
    us = list(SECTION[0]) + [1 - k for k in SECTION[0][-2::-1]]
    return surface(name, base, us, kw.pop("vs", len(rows)), tone, **kw), lambda v: (float(fw(v)), float(fy(v)), float(lip(v)))


def muzzle(p, teeth=True):
    """A wolf's jaw worn over nose and mouth: its own short fur on bridge and cheeks, leather lips, a lower jaw hanging open; it moves with the visor key."""
    coat = tufts(p.tip, 0.10, 0.024)

    def snarl(c):
        a, y = np.abs(c.P[..., 0]), -c.P[..., 1]
        folds = 0.011 * np.cos(2 * math.pi * (y + 0.55 * a) / 0.120) * smooth(0.22, 0.08, a) * smooth(0.80, 0.88, y) * smooth(1.20, 1.08, y)  # the skin of the nose drawn up
        c.bare = np.maximum(smooth(0.085, 0.070, c.es), smooth(1.16, 1.21, y))  # lips and the tip of the nose carry no hair
        return folds + coat["relief"](c) * (1 - c.bare) + ridge(c.es - 0.018, 0.022, 0.018) + 0.009 * ((np.abs(c.es - 0.052) < 0.008) & (c.y % 0.055 < 0.034)) + groove(c.es - 0.080, 0.010, 0.012)
    lips = Q.shade(p.trim, 0.95)
    upper, at = jaw("Muzzle", UPPER_JAW, p.fur, relief=snarl, layers=lambda c, h: [(0.45 * m * (1 - c.bare), tone) for m, tone in coat["layers"](c, h)] + [(c.bare, lips), (smooth(0.036, 0.030, c.es), p.fit)], rims="blr", back=True, thick=0.045, flip=True)
    lower, low = jaw("ChinGuard", LOWER_JAW, leather("#4C4640"), relief=lambda c: groove(np.abs(c.P[..., 0]), 0.012, 0.010) + ridge(c.es - 0.018, 0.022, 0.018) + 0.009 * ((np.abs(c.es - 0.052) < 0.008) & (c.y % 0.055 < 0.034)), rims="blr", back=True, thick=0.04)

    def gum(u, v):  # dark leather closing the mouth behind the teeth
        k = 1 - np.abs(2 * u - 1)
        y = K.PchipInterpolator([r[0] for r in UPPER_JAW[::-1]], [r[1] for r in UPPER_JAW[::-1]])
        yy = -0.45 - 0.57 * smooth(0.0, 0.92, k)
        return np.stack([np.sign(u - 0.5) * np.where(k > 0.92, (1 - k) / 0.08, 1) * (y(yy) - 0.095), yy, -0.47 + 0.19 * v], -1)
    parts = [upper, lower, surface("Gum", gum, [0, 0.12, 0.25, 0.38, 0.46, 0.5, 0.54, 0.62, 0.75, 0.88, 1], 2, Q.shade(p.trim, 0.30), rims="")]
    # the brow's fur running down between the eyes onto the bridge
    parts.append(limb("Stop", [(-0.14, 0.655, 0.675), (-0.09, 0.645, 0.665), (-0.04, 0.650, 0.670), (0.0, 0.655, 0.675)], (-14, 14), 2.6, us=5, vs=4, tone=p.fur, sides=lambda v: 5 * np.abs(2 * v - 1), rims="lr", thick=0.05, **tufts(p.tip, 0.10, 0.024)))
    wedge = lambda deg: 1 - 0.42 * np.clip(-np.cos(np.radians(deg)), 0, 1) + 0.22 * np.abs(np.sin(np.radians(deg))) ** 2
    parts.append(disc("Nose", (0, -1.282, -0.165), (0, -1, 0.45), 0.084, [(1, -0.05), (0.90, 0.012), (0.5, 0.022), (0, 0.020)], NOSE, 10, edge=wedge,
                      relief=lambda c: -0.030 * np.exp(-(((np.abs(c.P[..., 0]) - 0.040) / 0.017) ** 2 + ((c.P[..., 2] + 0.175) / 0.015) ** 2)) + groove(c.P[..., 0], 0.008, 0.010) * (c.P[..., 2] < -0.17)))
    if teeth:
        for s in (-1, 1):
            for i, (v, long, r) in enumerate(((0.40, 0.050, 0.020), (0.48, 0.060, 0.022), (0.56, 0.066, 0.024), (0.735, 0.165, 0.040), (0.83, 0.050, 0.018))):
                w, y, z = at(v)
                parts.append(tusk(f"Fang{s}{i}", [(s * (w - 0.014), y, z + 0.035), (s * (w - 0.010), y - 0.05 * long, z - 0.35 * long), (s * (w - 0.012), y - 0.03 * long, z - 0.72 * long), (s * (w - 0.018), y + 0.02 * long, z - long)], r))
            for i, (v, long, r) in enumerate(((0.44, 0.070, 0.021), (0.53, 0.078, 0.023), (0.62, 0.074, 0.022), (0.84, 0.110, 0.030))):
                w, y, z = low(v)
                parts.append(tusk(f"Low{s}{i}", [(s * (w - 0.030), y, z - 0.03), (s * (w - 0.032), y, z + 0.5 * long), (s * (w - 0.036), y + 0.01, z + long)], r))
    for s in (-1, 1):  # the strap that holds it, buckled at the cheek
        parts.append(limb(f"JawStrap{s}", [(-0.33, 0.685, 0.705), (-0.265, 0.700, 0.720), (-0.20, 0.685, 0.705)], (52, 88) if s > 0 else (-88, -52), 2.6, us=4, vs=3, tone=p.coat, rims="bt", thick=0.03, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006)))
        parts.append(disc(f"JawStud{s}", (s * 0.60, -0.425, -0.265), (s * 0.82, -0.57, 0), 0.050, [(1, -0.02), (0.92, 0.022), (0.5, 0.036), (0, 0.040)], p.fit, 10))
    return parts


def brim(p, tone, wide, droop=0.0, z=0.24, wave=0.0, up=None):
    """A soft hat brim; `up` turns parts of it up by angle."""
    lift = up or (lambda th: 0.0 * th)
    rows = [(z - 0.06 - droop, wide, wide * 1.02), (z - 0.02 - droop * 0.35, wide * 0.86, wide * 0.88), (z + 0.03, 0.69, 0.71)]
    return limb("Brim", rows, FULL, 2.2, us=25, vs=4, tone=tone, rims="b", back=True, thick=0.045, bulge=None, low=lambda th: wave * np.cos(np.radians(th) * 2) + lift(th), relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009) + 0.03 * (noise(c.x, c.y, 1.2, 9) - 0.5))


def hatband(p, tone, z=0.31, r=0.70):
    return limb("HatBand", [(z - 0.055, r, r * 1.03), (z, r + 0.02, r * 1.03 + 0.02), (z + 0.055, r - 0.01, r * 1.03 - 0.01)], FULL, 2.4, us=17, vs=3, tone=tone, rims="bt", thick=0.03, relief=lambda c: 0.012 * np.sin(c.u * 130 + c.v * 5))


HAT = [(0.24, 0.68, 0.70), (0.46, 0.675, 0.69), (0.68, 0.60, 0.62), (0.80, 0.44, 0.46), (0.82, 0.004, 0.004)]


# ===================================================================================== the seven
def scarf(p, tone=None):
    return limb("Scarf", [(0.58, 0.82, 0.64), (0.72, 0.94, 0.71), (0.86, 0.88, 0.68), (0.90, 0.68, 0.55)], FULL, 3, us=17, vs=4, tone=tone or p.lining, rims="", bulge=lambda th, z: -0.10 * np.clip(1.4 - near(th, 0) / 40, 0, 1), relief=lambda c: 0.045 * np.abs(np.sin(c.v * 5 + c.u * 9 + 1.2 * noise(c.x, c.y, 1.2, 3))))


def hare_ear(p, s):
    """A hare's long ear, laid back and bent over at the tip."""
    pale = hair("#D8B09C")
    long = shard(f"Ear{s}", (s * 0.24, 0.04, 0.74), (s * 0.46, 0.80, 1.26), 0.36, p.fur, (s * 0.35, -1, 0.7), thick=-0.05, belly=0.62, us=7, vs=(0, 0.18, 0.36, 0.55, 0.74, 0.9, 1), curl=-0.16, blunt=0.12, rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 70)) - 0.035 * smooth(0.12, 0.0, np.abs(c.u - 0.5) * c.width), layers=lambda c, h: [(0.85 * smooth(0.035, 0.075, c.e), pale), (smooth(0.88, 0.97, c.v), hair("#4A3A2E"))])
    return long


def hare_helm(p):
    """A riding cap; the ears lie back over it and hang beside the face."""
    parts = [crown(p, p.coat, [(0.18, 0.67, 0.69), (0.44, 0.68, 0.70), (0.66, 0.57, 0.59), (0.79, 0.32, 0.33), (0.84, 0.004, 0.004)]), nape(p, p.coat, -0.30), pelt("Rim", [(0.10, 0.70, 0.72), (0.20, 0.74, 0.76), (0.31, 0.70, 0.72)], FULL, p, us=25, n=2.6, ragged=0.04, size=0.16, tone=p.tip, tip=p.tip)]
    for s in (-1, 1):
        ear_ = [hare_ear(p, s)]
        parts += ear_ + [limb(f"Flap{s}", [(-0.52, 0.71, 0.73), (-0.2, 0.735, 0.755), (0.16, 0.705, 0.725)], (s * 90 - 24, s * 90 + 24), 2.6, us=5, vs=4, tone=p.coat, sides=lambda v: 9 * (1 - v) ** 2, rims="blr", thick=0.04, relief=lambda c: groove(c.e - 0.035, 0.010, 0.008))]
    return parts


def hare_torso(p):
    return [core(p), scarf(p)] + buttons(p, (0.07,), (0.30, 0.06, -0.18, -0.42)) + [baldric(p)] + belt(p) + Q.pouch((-0.62, -0.70, -0.72), p.trim, p.fit, 0.15, -8) + Q.pouch((-0.96, -0.40, -0.72), p.trim, p.fit, 0.15, -62) + \
        [ear("LuckyFoot", (0.52, -0.70, -0.66), (0.54, -0.74, -1.06), 0.13, p)]


def deer_helm(p):
    """A soft wide hat; two short tines of antler tucked in the band."""
    parts = [crown(p, p.coat, HAT, lambda c: 0.05 * (noise(c.x, c.y, 1.1, 5) - 0.5) - 0.05 * smooth(0.22, 0.0, np.abs(c.P[..., 0])) * smooth(0.62, 0.8, c.P[..., 2])), brim(p, p.coat, 1.02, 0.05, wave=0.10), hatband(p, p.trim)]
    for i, (dz, dy) in enumerate(((0.0, 0.0), (0.03, 0.16))):
        parts.append(tusk(f"Tine{i}", [(0.70, -0.28 + dy, 0.27 + dz), (0.79, -0.12 + dy, 0.40 + dz), (0.82, 0.08 + dy, 0.50 + dz), (0.79, 0.30 + dy, 0.66 + dz)], 0.048))
    return parts + [nape(p, p.trim, -0.12, 84)]


def deer_torso(p):
    parts = [core(p), scarf(p), capelet(p, shade(p.coat, 0.88), 0.30, 0.42)] + buttons(p, (0.07,), (0.02, -0.18, -0.40)) + belt(p) + Q.pouch((0.66, -0.70, -0.72), p.trim, p.fit, 0.15, 8)
    parts.append(tusk("Toggle", [(-0.20, -0.72, 0.40), (0.0, -0.755, 0.37), (0.22, -0.72, 0.42)], 0.045))
    return parts


def deer_pauldron(p, left=False):
    if not left:
        return [arm(p), cap(p, p.trim)]
    fringe = limb("Fringe", [(-0.30, 0.74, 0.73), (0.10, 0.70, 0.69), (0.40, 0.68, 0.67)], (-20, 200), 3.4, us=27, vs=3, tone=p.trim, rims="b", back=True, thick=0.03, low=lambda th: np.where(np.round((np.asarray(th) + 20) / 220 * 26).astype(int) % 2, -0.10, 0.06), relief=lambda c: groove(np.abs(((c.u * 13) % 1) - 0.5) * c.width / 13, 0.012, 0.014) * (c.v < 0.7))
    return [arm(p), cap(p, p.trim), fringe, limb("Drape", [(0.10, 0.735, 0.72), (0.44, 0.715, 0.70), (0.68, 0.58, 0.58), (0.82, 0.29, 0.29), (0.855, 0.004, 0.004)], FULL, 3.4, us=17, vs=5, tone=p.fur, rims="b", back=True, thick=0.045, low=lambda th: 0.34 * A.window(th, -90, 38, 24),
            relief=lambda c: 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), layers=lambda c, h: [(smooth(0.052, 0.036, np.min([np.hypot(((c.x + o) % 0.34) - 0.17, ((c.y + o * 0.7) % 0.30) - 0.15) for o in (0.0, 0.17)], axis=0)), p.tip)])]


def boar_helm(p):
    """A low flat cap with a ridge of bristles from front to back."""
    parts = [crown(p, p.trim, [(0.20, 0.69, 0.71), (0.40, 0.76, 0.79), (0.56, 0.73, 0.76), (0.66, 0.50, 0.53), (0.67, 0.004, 0.004)]), limb("Peak", [(0.10, 0.84, 1.04), (0.17, 0.78, 0.92), (0.25, 0.68, 0.70)], (-62, 62), 2.3, us=11, vs=3, tone=shade(p.trim, 0.7), rims="b", back=True, thick=0.045, sides=lambda v: 16 * (1 - v) ** 2, relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009)), nape(p, p.trim, -0.34, 76)]
    for i, y in enumerate(np.linspace(-0.52, 0.62, 8)):
        top = 0.66 + 0.02 * math.sin(i * 1.7)
        parts += [shard(f"Bristle{i}{s}", (s * 0.05, y, top - 0.06), (s * 0.03, y + 0.24, top + 0.20 + 0.04 * (i % 2)), 0.16, p.fur, (s, 0, 0.1), thick=0.05, belly=0.35, vs=(0, 0.4, 0.75, 1), relief=lambda c: 0.014 * np.abs(np.sin(c.x * 70)), layers=lambda c, h: [(smooth(0.6, 0.95, c.v), p.tip)]) for s in (-1, 1)]
    return parts + [hatband(p, shade(p.trim, 0.6), 0.23, 0.70)]


def boar_torso(p):
    parts = [core(p, "double"), stand(p, 1.02, 40, p.lining)] + lapels(p, 0.24) + buttons(p, (-0.24, 0.24), (0.10, -0.12, -0.34), 0.055) + belt(p)
    parts += [tusk(f"Tusk{s}", [(s * 0.02, -0.70, 0.58), (s * 0.20, -0.735, 0.50), (s * 0.34, -0.72, 0.58), (s * 0.40, -0.68, 0.76)], 0.055) for s in (-1, 1)]
    parts.append(disc("TuskClasp", (0, -0.72, 0.57), (0, -1, 0), 0.09, [(1, -0.03), (0.9, 0.035), (0, 0.055)], p.fit, 6))
    return parts + [strap(p, "Brace", [(0.62, -0.60, 0.70), (0.60, -0.655, 0.35), (0.58, -0.65, -0.55)], 0.11, (1, 0, 0), 5)]


def boar_pauldron(p, left=False):
    if not left:
        return [arm(p), cap(p, p.trim), disc("Stud", (0.66, 0, 0.42), (1, 0, 0.2), 0.10, [(1, -0.02), (0.9, 0.03), (0, 0.06)], p.fit, 6)]
    parts = [arm(p), cap(p, p.trim)]
    for i, (z, r) in enumerate(((-0.02, 0.72), (0.24, 0.735), (0.48, 0.70))):
        parts.append(limb(f"Lame{i}", [(z, r, r - 0.01), (z + 0.18, r, r - 0.01), (z + 0.34, r - 0.10, r - 0.11)], (0, 180), 3.4, us=11, vs=3, tone=p.trim, rims="blr", thick=0.05, sides=lambda v: 10 * (1 - v) ** 2, relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009) + 0.026 * ((c.x % 0.3 - 0.15) ** 2 + (c.y - 0.09) ** 2 < 0.0011)))
    parts.append(pelt("Bristles", [(0.52, 0.70, 0.69), (0.70, 0.56, 0.56), (0.84, 0.28, 0.28), (0.88, 0.004, 0.004)], FULL, p, us=25, ragged=0.10, n=3.2))
    return parts


def wolf_helm(p, hood=False):
    """A cap of wolf pelt, ears up and brow drawn down, over a leather muzzle guard."""
    rows = [(0.14, 0.69, 0.71), (0.38, 0.71, 0.73), (0.62, 0.60, 0.62), (0.78, 0.33, 0.35), (0.84, 0.004, 0.004)]
    brow = lambda th: -0.13 * np.clip(1 - near(th, 0) / 26, 0, 1) + 0.05 * A.window(th, 34, 16, 14) + 0.05 * A.window(th, -34, 16, 14)  # drawn down between the eyes, up over them
    parts = [pelt("Pelt", rows, FULL, p, us=25, n=2.6, ragged=0.05, size=0.20, low=brow), pelt("PeltNape", [(-0.58, 0.80, 0.86), (-0.20, 0.74, 0.77), (0.18, 0.69, 0.71)], (66, 294), p, us=25, n=2.6, ragged=0.10)]
    parts += [ear(f"Ear{s}", (s * 0.36, -0.22, 0.62), (s * 0.52, -0.08, 1.12), 0.34, p, (s * 0.25, -1, 0.1)) for s in (-1, 1)]
    snout = muzzle(p)
    straps = [q for q in snout if q.name.startswith(("JawStrap", "JawStud"))]  # they stay on the cap when the jaw is pushed up
    return parts + straps + A.visor(*(q for q in snout if q not in straps))


def ruff(p, foot=0.42, high=0.98, us=33):
    """Fur lying round the shoulders and up behind the neck."""
    return pelt("Ruff", [(foot, 1.05, 0.70), (0.66, 1.03, 0.72), (0.86, 0.90, 0.76), (high, 0.80, 0.74)], (26, 334), p, us=us, n=4.0, ragged=0.10, size=0.20)


def wolf_torso(p):
    parts = [core(p), ruff(p)] + lapels(p, 0.06) + buttons(p, (0.07,), (-0.04, -0.22, -0.42)) + belt(p) + Q.pouch((-0.66, -0.70, -0.72), p.trim, p.fit, 0.15, -8)
    parts += [strap(p, f"ChestStrap{i}", [(-0.96, -0.40, z), (-0.60, -0.645, z), (0, -0.665, z), (0.60, -0.645, z), (0.96, -0.40, z)], 0.11, (0, 0, 1), 7) for i, z in enumerate((0.20,))]
    return parts + [disc("StrapBuckle", (0.30, -0.69, 0.20), (0, -1, 0), 0.095, [(1, -0.02), (0.95, 0.03), (0.62, 0.03), (0.55, 0.0), (0, 0.0)], p.fit, 4)]


def furred(p, low=0.10, size=0.25):
    """Fur over the shoulder, down the outside of the arm."""
    return [arm(p), pelt("ShoulderFur", [(low, 0.70, 0.69), (0.34, 0.71, 0.70), (0.60, 0.62, 0.61), (0.80, 0.33, 0.33), (0.86, 0.004, 0.004)], FULL, p, us=33, n=3.2, ragged=0.10, size=size, low=lambda th: 0.40 * A.window(th, -90, 38, 24))]


def bear_helm(p):
    """A heavy fur cap with round ears, pulled low over the neck."""
    rows = [(0.16, 0.72, 0.74), (0.42, 0.76, 0.78), (0.68, 0.64, 0.66), (0.84, 0.35, 0.37), (0.90, 0.004, 0.004)]
    parts = [pelt("Cap", rows, FULL, p, us=25, n=2.6, ragged=0.06, size=0.28), pelt("CapNape", [(-0.62, 0.86, 0.90), (-0.22, 0.79, 0.82), (0.20, 0.72, 0.74)], (56, 304), p, us=25, n=2.6, ragged=0.10, size=0.28)]
    for s in (-1, 1):
        parts.append(disc(f"Ear{s}", (s * 0.50, -0.10, 0.80), (s * 0.25, -1, 0.15), 0.19, [(1, -0.09), (0.98, 0.03), (0.66, 0.035), (0.55, -0.02), (0, -0.03)], p.fur, 12, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 40)), layers=lambda c, h: [(smooth(0.42, 0.56, c.v), p.tip)]))
    return parts + [limb("CapBand", [(0.10, 0.70, 0.72), (0.165, 0.735, 0.755), (0.23, 0.72, 0.74)], FULL, 2.6, us=17, vs=3, tone=p.trim, rims="bt", thick=0.035, relief=lambda c: groove(c.eb - 0.03, 0.01, 0.008))]


def bear_torso(p):
    """The whole mantle of the bear, claws across the throat."""
    mantle = pelt("Mantle", [(0.06, 1.08, 0.76), (0.40, 1.08, 0.78), (0.68, 1.04, 0.78), (0.88, 0.88, 0.76), (1.00, 0.80, 0.74)], (28, 332), p, us=33, n=4.0, ragged=0.16, size=0.32)
    parts = [core(p, "double"), mantle] + buttons(p, (-0.24, 0.24), (-0.06, -0.28), 0.06) + belt(p) + [roll("ClawCord", [(-0.62, -0.72, 0.66), (-0.32, -0.76, 0.46), (0, -0.765, 0.39), (0.32, -0.76, 0.46), (0.62, -0.72, 0.66)], 0.026, A.CORD, us=9, sides=5)]
    for i, x in enumerate((-0.42, -0.22, 0.0, 0.22, 0.42)):
        z = 0.38 + 0.62 * x * x
        parts.append(tusk(f"Claw{i}", [(x, -0.775, z), (x * 1.02, -0.80, z - 0.13), (x * 0.96, -0.765, z - 0.27)], 0.052, dyed("#4A4038", HORN)))
    paw = [disc("Paw", (0, -0.70, -0.61), (0, -1, 0), 0.17, [(1, -0.03), (0.92, 0.04), (0.6, 0.06), (0, 0.065)], p.fit, 9)] + [tusk(f"PawClaw{i}", [(x, -0.755, -0.56), (x * 1.5, -0.80, -0.68), (x * 1.6, -0.76, -0.83)], 0.040) for i, x in enumerate((-0.10, -0.035, 0.035, 0.10))]
    return parts + paw + [strap(p, "Brace", [(-0.60, -0.655, 0.10), (-0.58, -0.65, -0.55)], 0.11, (1, 0, 0), 3), strap(p, "Brace2", [(0.60, -0.655, 0.10), (0.58, -0.65, -0.55)], 0.11, (1, 0, 0), 3)]


WOOL = Tone("#3A3438", "#6A6066", "#1A171A", rough=0.95, metal=0.0, streak=0.0, mottle=0.16, shine=0.0, edge=0.25)


def wool(c):
    """A heavy felted weave with soft wear."""
    return 0.002 * np.sin(c.x * 95) * np.sin(c.y * 95) + 0.05 * (noise(c.x, c.y, 1.4, 5) - 0.5)


def alpha_helm(p):
    """The one hood: heavy wool pulled forward over the brow, its point fallen back, edged in the pack leader's fur, over the muzzle guard."""
    drawn = lambda c: 0.060 * np.sin(c.y * 8.5 + 3.4 * np.cos((c.u - 0.5) * 5) + 1.6 * noise(c.x, c.y, 1.0, 5)) * smooth(0.0, 0.12, c.e) + wool(c) + groove(np.abs(c.u - 0.5) * c.width, 0.014, 0.014)

    def slump(q):  # the empty point hangs back and down behind the crown; the foot tucks into the shoulder cape at the back
        q = q * np.stack([1 - 0.20 * np.clip((-0.10 - q[..., 2]) / 0.45, 0, 1) * np.clip(q[..., 1] / 0.5, 0, 1)] * 2 + [np.ones(q.shape[:-1])], -1)
        k = np.clip((q[..., 2] - 0.50) / 0.60, 0, 1)
        return q + np.stack([0 * k, 0.66 * k ** 1.5, -0.12 * k ** 3], -1)
    rows = [(-0.62, 0.98, 1.00), (-0.44, 0.90, 0.95), (-0.22, 0.82, 0.89), (0.10, 0.76, 0.84), (0.38, 0.74, 0.81), (0.60, 0.61, 0.69), (0.78, 0.42, 0.50), (0.98, 0.21, 0.26), (1.13, 0.07, 0.08), (1.14, 0.004, 0.004)]
    hood = limb("Hood", rows, (50, 310), 2.5, us=19, vs=12, tone=WOOL, rims="blr", back=True, thick=0.05, relief=drawn, low=lambda th: 0.30 * np.clip(1 - near(th, 0) / 105, 0, 1) ** 1.0 * 1.9)
    top = limb("HoodTop", [(0.32, 0.755, 0.88), (0.40, 0.75, 0.87), (0.60, 0.615, 0.73), (0.78, 0.425, 0.52), (0.98, 0.213, 0.265), (1.13, 0.072, 0.083), (1.14, 0.004, 0.004)], (-58, 58), 2.5, us=11, vs=8, tone=WOOL, rims="blr", back=True, thick=0.05, low=lambda th: -0.06 * np.clip(1 - near(th, 0) / 30, 0, 1), relief=drawn)
    hood.moves.append(slump)
    top.moves.append(slump)
    edge = [(math.sin(math.radians(t)) * r, -math.cos(math.radians(t)) * r * 1.04, z) for t, r, z in ((-54, 1.00, -0.60), (-53, 0.90, -0.34), (-52, 0.84, -0.02), (-46, 0.84, 0.31), (-24, 0.89, 0.33), (0, 0.91, 0.27), (24, 0.89, 0.33), (46, 0.84, 0.31), (52, 0.84, -0.02), (53, 0.90, -0.34), (54, 1.00, -0.60))]
    trim = roll("HoodFur", edge, lambda u: 0.135 + 0.010 * np.sin(u * 23) + 0.007 * np.sin(u * 37 + 1), p.fur, us=33, sides=8, **tufts(p.tip, 0.15, 0.07))
    return [hood, top, trim] + muzzle(p)  # no visor: under the hood the jaw has nowhere to go (critic, Dec 22)


def cowl(p):
    """The hood's shoulder cape: wool lying in folds round the neck, over the fur."""
    return limb("Cowl", [(0.36, 1.05, 0.86), (0.56, 1.05, 0.90), (0.76, 1.0, 0.92), (0.92, 0.92, 0.90), (0.98, 0.80, 0.80)], (34, 326), 3.2, us=25, vs=6, tone=WOOL, rims="blr", back=True, thick=0.05, low=lambda th: -0.30 * np.clip(1 - near(th, 180) / 55, 0, 1),
                relief=lambda c: 0.055 * np.sin(c.y * 13 + 2.5 * np.cos((c.u - 0.5) * 6) + 1.5 * noise(c.x, c.y, 1.0, 8)) * smooth(0.0, 0.1, c.e) + wool(c) + groove(c.eb - 0.05, 0.012, 0.009))


def alpha_torso(p):
    big = pelt("Mantle", [(0.06, 1.08, 0.74), (0.40, 1.07, 0.78), (0.66, 1.03, 0.82), (0.80, 0.96, 0.82)], (24, 336), p, us=33, n=4.0, ragged=0.20, size=0.27)
    parts = [core(p)] + lapels(p, -0.16) + [big, cowl(p)] + belt(p) + belt(p, -0.36)[:2] + [roll("Chain", [(-0.50, -0.74, 0.62), (-0.20, -0.755, 0.34), (0.0, -0.76, 0.26), (0.20, -0.755, 0.34), (0.50, -0.74, 0.62)], 0.022, p.fit, us=13, sides=5, relief=lambda c: 0.012 * np.sin(c.y * 70))]
    return parts + [tusk("GreatFang", [(0, -0.77, 0.26), (0.02, -0.80, 0.06), (-0.02, -0.76, -0.16)], 0.070), disc("FangCap", (0, -0.79, 0.24), (0, -1, 0.3), 0.075, [(1, -0.03), (0.9, 0.03), (0, 0.045)], p.fit, 8)]


def phases(p, at, r=0.062):
    """New moon to full moon in tin and blue: at = [(x, y, z, out)]."""
    out = []
    for k, (x, y, z, o) in enumerate(at):
        share = (0.0, 0.5, 1.0, 0.5, 0.0)[k % 5]
        lit = lambda c, share=share, k=k: smooth(0.004, -0.004, np.hypot(*(_disc_xy(c, r))) - r * 0.86) * (1.0 if share == 1.0 else 0.0 if share == 0.0 else (np.sign(2 - k) * _disc_xy(c, r)[0] > 0))
        out.append(disc(f"Phase{k}", (x, y, z), o, r, [(1, -0.02), (0.92, 0.022), (0, 0.030)], shade(p.lining, 0.8), 10, layers=lambda c, h, lit=lit: [(lit(c), p.tip), (smooth(0.012, 0.004, c.eb), p.fit)]))
    return out


def _disc_xy(c, r):
    a = 2 * math.pi * c.u
    k = r * (1 - c.v)
    return np.sin(a) * k, np.cos(a) * k


def moon_helm(p):
    """A wide drooping hat with the lying moon on its crown, over a wrapped scarf that leaves the eyes free."""
    parts = [crown(p, p.coat, HAT, lambda c: 0.05 * (noise(c.x, c.y, 1.1, 5) - 0.5)), brim(p, p.coat, 1.20, 0.20, wave=-0.06), hatband(p, p.trim), nape(p, p.lining, -0.55, 70)]
    parts.append(Q.crescent("Moon", p.fit, 0.20, 110, 0.065, (0, -0.735, 0.53), (0, -1, 0.10)))
    at = [(0.735 * math.sin(math.radians(t)), -0.757 * math.cos(math.radians(t)), 0.31, (math.sin(math.radians(t)), -math.cos(math.radians(t)), 0)) for t in (-62, -31, 0, 31, 62)]
    wrap = limb("Wrap", [(-0.60, 0.68, 0.71), (-0.36, 0.71, 0.75), (-0.14, 0.70, 0.735), (-0.07, 0.675, 0.70)], (-80, 80), 2.6, us=13, vs=5, tone=p.lining, rims="btlr", back=True, thick=0.045, bulge=lambda th, z: 0.05 * np.exp(-(near(th, 0) / 22) ** 2), relief=lambda c: 0.045 * np.abs(np.sin(c.v * 6 + 0.9 * c.u + 0.8 * noise(c.x, c.y, 1.2, 3))))
    return parts + phases(p, at, 0.055) + A.visor(wrap)


def moon_torso(p):
    parts = [core(p, "double"), stand(p, 1.12, 38), capelet(p, shade(p.coat, 0.85), 0.26, 0.55)] + buttons(p, (-0.24, 0.24), (0.06, -0.14, -0.34), 0.05) + belt(p)
    return parts + phases(p, [(x, -0.70, 0.52 + 0.5 * x * x, (0.25 * x, -1, 0.2)) for x in (-0.52, -0.27, 0.0, 0.27, 0.52)], 0.085)


def moon_pauldron(p):
    drape = limb("Drape", [(-0.02, 0.75, 0.735), (0.40, 0.72, 0.705), (0.66, 0.58, 0.58), (0.82, 0.29, 0.29), (0.855, 0.004, 0.004)], FULL, 3.4, us=17, vs=5, tone=shade(p.coat, 0.85), rims="b", back=True, thick=0.045, low=lambda th: 0.40 * A.window(th, -90, 38, 24), relief=lambda c: groove(c.eb - 0.045, 0.012, 0.009) + 0.03 * (noise(c.x, c.y, 1.3, 3) - 0.5), layers=lambda c, h: [(smooth(0.030, 0.022, c.eb), p.tip)])
    return [arm(p), drape, Q.crescent("ArmMoon", p.fit, 0.16, 110, 0.055, (0.77, 0, 0.22), (1, 0, 0.12))]


HELMS = dict(Hare=hare_helm, Deer=deer_helm, Boar=boar_helm, Wolf=wolf_helm, Bear=bear_helm, AlphaWolf=alpha_helm, Moonmarked=moon_helm)
TORSOS = dict(Hare=hare_torso, Deer=deer_torso, Boar=boar_torso, Wolf=wolf_torso, Bear=bear_torso, AlphaWolf=alpha_torso, Moonmarked=moon_torso)
SHOULDERS = dict(Hare=lambda p: [arm(p), cap(p, p.trim), pelt("CapFur", [(0.14, 0.67, 0.66), (0.24, 0.70, 0.69), (0.33, 0.67, 0.66)], FULL, p, us=25, ragged=0.05, size=0.20, low=lambda th: 0.36 * A.window(th, -90, 38, 24))],
                 Deer=deer_pauldron, Boar=boar_pauldron, Wolf=furred, Bear=lambda p: furred(p, -0.10, 0.30), AlphaWolf=lambda p: furred(p, -0.04, 0.28), Moonmarked=moon_pauldron)
ARMS = dict(Hare=guarded, Deer=guarded, Boar=lambda p: cuffed(p, 0.42, 3), Wolf=lambda p: cuffed(p, 0.36, 2), Bear=lambda p: cuffed(p, 0.30, 0)[:2] + [pelt("CuffFur", [(-0.44, 0.65, 0.65), (-0.20, 0.68, 0.68), (0.06, 0.62, 0.62)], FULL, p, us=25, n=4.5, ragged=0.08, size=0.20)],
            AlphaWolf=lambda p: cuffed(p, 0.40, 3), Moonmarked=lambda p: cuffed(p, 0.44, 0))
BOOTS = dict(Hare=(1, True), Deer=(2, False), Boar=(3, False), Wolf=(2, True), Bear=(2, True), AlphaWolf=(3, True), Moonmarked=(3, False))
BUILDERS = {name: {"Helm": lambda n=name, p=p: HELMS[n](p), "Torso": lambda n=name, p=p: TORSOS[n](p), "Pauldron": lambda n=name, p=p: SHOULDERS[n](p), "Bracer": lambda n=name, p=p: ARMS[n](p), "Glove": lambda p=p: gloves(p),
                   "Cuisse": lambda p=p: breeches(p), "Greave": lambda n=name, p=p: tall_boot(p, *BOOTS[n]), "Boot": lambda p=p: shoes(p)} for name, p in PELTS.items()}
for _name, _build in (("Deer", deer_pauldron), ("Boar", boar_pauldron)):
    BUILDERS[_name]["PauldronL"] = lambda b=_build, p=PELTS[_name]: b(p, True)
DRAPES = {name: list(p.skirt) for name, p in PELTS.items()}
HINGES = {"MoonmarkedHelm": A.hinge(-0.05), "WolfHelm": A.hinge(-0.20, -7, (0.40, 0.73))}  # the wolf's muzzle comes to rest on the cap, pointing forward
_T = S.tables(BUILDERS)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
