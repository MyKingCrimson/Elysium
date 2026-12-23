"""Her other three versions of every forged metal: Medium, Light (Dexterity) and Mystic (Arcane). Her heavy sets are the lady modules.

Purpose: one pattern per version and one wearer per metal. Medium = her own breastplate and headpiece without the outer plates, over a sewn coat.
Light = a scout's jerkin with one plate over the heart, the head nearly free: every metal has another small headpiece. Mystic = a gown under a
collar of the metal's plates, its sign on the girdle, and a headpiece with the tallest outline of the four. No headpiece repeats another.
Dependencies: armour_cuts.py (the smith of each metal: tones, surfaces, signs), the lady modules, plate.py.
Public API: BUILDERS, DRAPES, HAIR, EARS_ONLY, EARS_HIDDEN, HINGES, ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY (read by build.py and pack.py).
Space: as armour_smith.py. Set names: <Metal>MedLady, <Metal>DexLady, <Metal>ArcaneLady (the game adds Lady to the name of his set).
"""
from __future__ import annotations

import math
from dataclasses import replace
from functools import partial

import numpy as np

import armour_head_fit
import armour_adamant
import armour_cast as C
import armour_cuts as CU
import armour_irons as I
import armour_ladies as LC
import armour_ladies_hunt as L
import armour_ladies_noble as Q
import armour_ladies_raised
import armour_ladies_road as R
import armour_lady
import armour_lady_helms as W
import armour_mithral as M
import armour_noble as N
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_cuts import bright, shade
from armour_ladies_cutsuits import SUITS, dark, edged, ruffled
from armour_ladies_cutsuits_two import SUITS_TWO
from armour_ladies_legend import bead_string, body, cap, forearm, rad, shoes
from armour_ladies_myth import out_at
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG
skin = W.skin

HEAVY = {name[:-4]: pieces for name, pieces in (armour_ladies_raised.BUILDERS | {"MithralLady": M.BUILDERS["MithralLady"], "AdamantineLady": armour_adamant.BUILDERS["AdamantineLady"], "SteelLady": armour_lady.BUILDERS["SteelLady"]}).items()}
SMITHS = {name: replace(smith, leather=CU.hide_of(name)) for name, smith in CU.SMITHS.items()}
SMITHS["Obsidian"] = replace(SMITHS["Obsidian"], cloth=Q.WRAP)
SMITHS["ColdIron"] = replace(SMITHS["ColdIron"], cloth=LC.WOOLEN)
SMITHS["Silver"] = replace(SMITHS["Silver"], cloth=Q.NIGHT)

# what her Medium set leaves off the heavy one, by the start of the parts' names
BARE = dict(Copper=("Waist", "Coil", "Wrap"), Iron=("Waist", "Strap", "Stud"), Steel=("Waist", "Hip", "Collar", "Chain", "Petal"), ColdIron=("Waist", "Front", "ClaspLow"), CrimsonSteel=("Fold",), Mithral=("Waist", "Hip", "Collar", "Front"),
            Adamantine=("Waist", "Side", "Hip", "Tongue", "Rear", "Hold"), Silver=("Fore", "Hind", "GreatMoon", "Stay"), Gold=("Waist", "Collar"), Platinum=("Waist",), Obsidian=("Bone", "Cowl", "KnotEnd"))
OPEN = dict(Copper=("Chain", "Drop", "Coin", "Heart"), Iron=(), Steel=("Wing",), ColdIron=("Goggles", "Strap", "Flap"), CrimsonSteel=("Crest", "High"), Mithral=("Fall", "Shoot0", "Shoot1", "Leaf0", "Leaf1"), Adamantine=("Post", "Foot", "Head", "Ring", "Mount"),
            Silver=("Rim", "Moon"), Gold=("Ray",), Platinum=("Plume",), Obsidian=("Veil",))


def without(parts, names):
    return [p for p in CU.flat(parts) if not p.name.startswith(tuple(names))] if names else CU.flat(parts)


# ===================================================================================== Medium
def med_helm(m):
    parts = without(HEAVY_HELMS[m.name](), OPEN[m.name])
    return parts


def med_torso(m):
    """Her breastplate and back over a sewn coat, a broad belt, a sash knotted on the hip."""
    parts = without(HEAVY[m.name]["Torso"](), BARE[m.name])
    coat = shade(m.cloth, 0.92)
    parts.append(L.fitted("Coat", coat, 0.032, -0.62, 0.30, relief=A.quilt, layers=A.stitches(m.cloth)))
    parts.append(Y.ring("Corset", -0.36, 0.30, 0.060, m.leather, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1), high=lambda th: 0.05 * np.clip(1 - near(th, 180) / 60, 0, 1), lip=0.0, rims="bt", back=True, relief=lambda c: CU.seams(c) * 0.6 + 0.010 * smooth(0.036, 0.028, np.minimum(c.eb, c.et)),
                        layers=lambda c, h: [(smooth(0.030, 0.024, np.minimum(c.eb, c.et)), m.rim)]))
    sash = shade(m.cloth, 0.78)
    parts.append(disc("SashKnot", (0.60, -0.56, -0.50), (0.45, -1, 0), 0.125, [(1, -0.05), (0.75, 0.05), (0.3, 0.075), (0, 0.06)], sash, 10, relief=lambda c: 0.012 * np.sin(c.u * 19 + c.v * 9)))
    parts += [K.ribbon(f"Sash{i}", [(0.60 + 0.06 * i, -0.60, -0.52), (0.66 + 0.09 * i, -0.72, -0.78), (0.70 + 0.10 * i, -0.76, -1.08 - 0.16 * i)], 0.15, sash, across=(1, 0.35, 0), us=5, vs=3, bow=0.02, thick=0.03, rims="btlr", back=True, relief=lambda c: 0.014 * np.cos(c.u * 9)) for i in range(2)]
    return parts


def med_pauldron(m, left=False):
    """The heavy shoulder's own cap, a little smaller, over a whole quilted sleeve."""
    heavy = HEAVY[m.name]
    made = CU.flat((heavy["PauldronL"] if left and "PauldronL" in heavy else heavy["Pauldron"])())
    top = [p for p in made if p.name.startswith(("Cap", "Crown", "Dome", "Head", "Key", "Star", "Sun", "Ray", "Board", "Row", "Knot", "Bud", "Forge", "Shell", "Gem", "Rise", "Shard", "Wound", "Lame1", "Lame2"))]
    for p in top:
        p.moves.append(lambda q: q * np.array([0.96, 0.96, 0.93]) + np.array([0, 0, 0.055]))
    return [Y.sleeve(m.cloth, relief=A.quilt, layers=A.stitches(m.cloth)), *top]


def med_bracer(m):
    """Leather laced round the forearm, the metal on its outer side."""
    guard = forearm(m.leather, lambda c: CU.seams(c) * 0.5, None, 0.10)
    half = CU.plate(m, "Half", [(-0.42, 0.610, 0.610), (-0.10, 0.640, 0.640), (0.24, 0.650, 0.655)], 90, 40, "lancet" if m.shape in ("round", "chip", "shell") else None, n=12, us=[50, 58, 74, 90, 106, 122, 130], belly=0.0, thick=0.04)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), guard, half]


def med_cuisse(m):
    return [Y.hose(shade(m.cloth, 0.80), relief=lambda c: 0.5 * A.quilt(c), layers=A.stitches(shade(m.cloth, 0.80)))]


def tall_boot(m, top=0.16, fold=False):
    made = L.boot(m.leather, top, relief=lambda c: CU.seams(c) * 0.6)
    if fold:
        made.append(limb("Fold", [(top - 0.20, 0.612, 0.626), (top - 0.02, 0.600, 0.612), (top + 0.03, 0.570, 0.580)], FULL, 14, us=A.BOX, vs=3, tone=dark(m, 0.8), rims="b", back=True, thick=0.035, relief=lambda c: 0.010 * smooth(0.036, 0.028, c.eb), layers=lambda c, h: [(smooth(0.030, 0.024, c.eb), m.rim)]))
    return made


def med_greave(m):
    """A riding boot with the metal's long shin plate and a small knee."""
    cloth = shade(m.cloth, 0.80)
    shin_ = CU.plate(m, "Shin", [(-0.52, 0.575, 0.590), (0.0, 0.592, 0.625), (0.34, 0.590, 0.632)], 0, 38, "lancet" if m.shape in ("round", "chip", "shell") else None, n=11, us=[-38, -30, -16, 0, 16, 30, 38], belly=0.03, thick=0.04)
    knee = CU.plate(m, "Knee", [(0.22, 0.590, 0.640), (0.46, 0.590, 0.665), (0.70, 0.575, 0.625)], 0, 32, "round", n=9, us=7, belly=0.03, thick=0.04)
    return [Y.hose(cloth, True), Y.drum(A.KNEE, cloth), *tall_boot(m), shin_, knee]


# ===================================================================================== Light
WRAPPED, LACED, BUTTONED = "wrapped", "laced", "buttoned"
CUTS = dict(Copper=WRAPPED, Iron=LACED, Steel=BUTTONED, ColdIron=WRAPPED, CrimsonSteel=BUTTONED, Mithral=LACED, Adamantine=WRAPPED, Silver=BUTTONED, Gold=WRAPPED, Platinum=BUTTONED, Obsidian=LACED)


def jerkin(m, cut):
    """The scout's jerkin in one of three cuts: lapped over to one side, laced over the breast, or closed with two rows of buttons."""
    if cut == WRAPPED:
        def lap(c):
            x, z = c.P[..., 0], c.P[..., 2]
            front = c.P[..., 1] < 0
            line = x - (0.42 - 0.92 * np.clip((z + 0.45) / 1.25, 0, 1))  # from the left hip up to the right collarbone
            c.trim = front * smooth(0.040, 0.030, np.abs(line + 0.045))
            return 0.030 * front * smooth(0.006, -0.006, line) + 0.010 * c.trim + 0.6 * CU.seams(c) * (c.trim < 0.1)
        return [L.fitted("Jerkin", m.leather, 0.050, -0.62, 0.82, relief=lap, layers=lambda c, h: [(c.trim, m.rim)])]
    if cut == LACED:
        lines = L.tailored(-9)

        def slit(c):
            x, z = np.abs(c.P[..., 0]), c.P[..., 2]
            c.slit = (c.P[..., 1] < 0) * smooth(0.0, 0.02, 0.090 * smooth(-0.05, 0.62, z) - x) * (z > -0.02)
            return lines["relief"](c) - 0.030 * c.slit
        parts = [L.fitted("Jerkin", m.leather, 0.050, -0.62, 0.82, relief=slit, layers=lambda c, h: [(0.95 * c.slit, m.cloth), *lines["layers"](c, h)])]
        rows = [(0.62, 0.120), (0.47, 0.105), (0.32, 0.090), (0.17, 0.075), (0.03, 0.055)]
        for i, ((z0, x0), (z1, x1)) in enumerate(zip(rows, rows[1:])):
            for s in (-1, 1):
                a, b = L.chest(-s * x0, z0, 0.072), L.chest(s * x1, z1, 0.072)
                parts.append(roll(f"Lace{i}{s}", [a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 0.018 - 0.008 * s, (a[2] + b[2]) / 2), b], 0.018, m.rim, us=3, sides=4))
        return parts
    lines = L.tailored(-0.24)
    spots = [(x, z) for z in (0.52, 0.30, 0.08, -0.14) for x in (-0.20 - 0.10 * smooth(-0.2, 0.6, z), 0.20 + 0.10 * smooth(-0.2, 0.6, z))]
    return [L.fitted("Jerkin", m.leather, 0.050, -0.62, 0.82, **lines), *L.buttons([(float(x), z) for x, z in spots], m.rim, 0.05, 0.046)]


def dex_torso(m):
    cloth = shade(m.cloth, 0.95)
    parts = [Y.bodice(cloth), *jerkin(m, CUTS[m.name])]
    # one plate over the heart, hung from the left shoulder
    parts.append(CU.plate(m, "HeartPlate", [(-0.02, 0.985, 0.700), (0.26, 0.990, 0.735), (0.62, 0.960, 0.660)], 40, 27, n=5, us=7, belly=0.03, thick=0.045))
    parts += [K.ribbon("Strap", [(0.56, -0.60, 0.56), (0.62, -0.44, 0.835), (0.63, 0.0, 0.865), (0.58, 0.46, 0.815), (0.40, 0.605, 0.42), (0.02, 0.625, 0.02), (-0.40, 0.590, -0.34)], 0.13, dark(m), across=(1, 0, 0.35), us=10, vs=2, thick=0.03, rims="bt", back=True, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006))]
    # a soft cowl of the metal's cloth
    parts.append(limb("Cowl", [(0.66, 0.78, 0.60), (0.76, 0.86, 0.68), (0.88, 0.80, 0.67), (0.93, 0.62, 0.54)], FULL, 2.8, us=17, vs=5, tone=cloth, rims="", back=True, low=lambda th: -0.13 * np.clip(1 - near(th, 0) / 50, 0, 1), relief=lambda c: 0.045 * np.abs(np.sin(c.v * 5 + c.u * 9 + 1.2 * noise(c.x, c.y, 1.2, 3)))))
    parts.append(Y.yoke(m.leather, relief=lambda c: 0.4 * CU.seams(c)))
    # a laced waist and two narrow belts, a pouch and a blade's sheath
    parts.append(Y.ring("Corset", -0.38, 0.30, 0.074, dark(m, 0.70), low=lambda th: -0.09 * np.clip(1 - near(th, 0) / 36, 0, 1), high=lambda th: 0.08 * np.clip(1 - near(th, 0) / 30, 0, 1), lip=0.0, rims="bt", back=True, relief=lambda c: 0.010 * smooth(0.034, 0.026, np.minimum(c.eb, c.et)) + groove(np.abs(((c.u * 14) % 1) - 0.5) * c.width / 14, 0.012, 0.010), layers=lambda c, h: [(smooth(0.026, 0.020, np.minimum(c.eb, c.et)), m.rim)]))
    slant = lambda th: -0.11 * np.sin(np.radians(np.asarray(th)))
    parts.append(Y.ring("Belt", -0.58, 0.10, 0.100, dark(m, 0.85), low=slant, high=slant, lip=0.0, rims="bt", back=True, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006)))
    parts.append(disc("Buckle", (0, -0.625, -0.53), (0, -1, 0), 0.105, [(1, -0.02), (0.94, 0.030), (0.66, 0.032), (0.56, 0.006), (0, 0.0)], m.rim, max(m.segs, 4)))
    parts += CU.pouch((-0.64, -0.62, -0.66), dark(m, 0.85), m.rim, 0.15, -20)
    parts.append(limb("Sheath", [(-0.36, 0.030, 0.020), (-0.30, 0.055, 0.035), (0.10, 0.075, 0.045), (0.16, 0.080, 0.050)], FULL, 3, us=9, vs=4, tone=dark(m, 0.6), rims="t", layers=lambda c, h: [(np.maximum(smooth(0.30, 0.26, c.v), smooth(0.86, 0.90, c.v)), m.rim)]))
    parts[-1].moves.append(lambda q: q + np.array([0.80, -0.50, -0.86]) + np.stack([0 * q[..., 2], 0.18 * q[..., 2], 0 * q[..., 2]], -1))
    parts.append(roll("Hilt", [(0.80, -0.472, -0.70), (0.80, -0.455, -0.60), (0.80, -0.435, -0.47)], lambda u: np.interp(u, [0, 0.12, 0.2, 0.8, 1], [0.075, 0.070, 0.036, 0.040, 0.052]), m.rim, us=[0, 0.12, 0.2, 0.5, 0.8, 1], sides=6))
    return parts


def dex_pauldron(m, left=False):
    """Right: the cloth sleeve gathered under a leather cap. Left: the metal's one shoulder plate with its sign."""
    parts = [Y.sleeve(m.cloth, relief=ruffled(13, 0.022)), cap(m.leather, lambda c: groove(c.eb - 0.045, 0.012, 0.009) + 0.02 * (noise(c.x, c.y, 1.3, 3) - 0.5), None, 0.24, 0.0)]
    if not left:
        return parts + [disc("Stud", (0.640, 0, 0.44), (1, 0, 0.1), 0.090, [(1, -0.02), (0.9, 0.028), (0, 0.055)], m.rim, max(m.segs, 6))]
    rows = [(0.10, 0.735, 0.720), (0.44, 0.710, 0.700), (0.70, 0.590, 0.590), (0.85, 0.30, 0.30)]
    if m.flat:
        rows = [(z, a + 0.05, b + 0.05) for z, a, b in rows]
    badge = [] if m.name == "Adamantine" else CU.sign(m, (0.80 if m.flat else 0.685 if m.name == "Iron" else 0.755, 0, 0.36), 90, 0.72)
    if m.name == "Iron":
        for bar in badge:  # crossed bars show their flat edges from behind: matt, or they flash white
            bar.tone = replace(bar.tone, rough=0.75)
    return parts + [CU.plate(m, "Shoulder", rows, 90, 82, n=4.2, us=11, belly=0.03, thick=0.05)] + badge


def dex_bracer(m):
    """A long glove bound with straps, one small plate on the back of the arm."""
    def wound(c):
        k = (c.y / 0.155 + c.u) % 1
        return 0.022 * k + groove(np.minimum(k, 1 - k) * 0.155, 0.010, 0.010)
    wrap = limb("Wrap", [(-0.50, 0.540, 0.540), (0.0, 0.556, 0.556), (0.20, 0.566, 0.566)], FULL, 14, us=A.BOX, vs=4, tone=m.leather, rims="t", back=True, thick=0.03, high=lambda th: 0.14 * np.clip(1 - near(th, 90) / 60, 0, 1), relief=wound)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), wrap, CU.plate(m, "Guard", [(-0.34, 0.590, 0.590), (-0.06, 0.602, 0.602), (0.22, 0.610, 0.610)], 90, 27, n=12, us=5, belly=0.02, thick=0.035)]


def dex_cuisse(m):
    """Thigh boots under a strap."""
    top = limb("BootTop", [(-0.60, 0.545, 0.550), (-0.20, 0.560, 0.565), (0.06, 0.575, 0.580)], FULL, 14, us=A.BOX, vs=3, tone=m.leather, rims="t", back=True, thick=0.035, high=lambda th: 0.14 * np.clip(1 - near(th, 60) / 80, 0, 1), relief=lambda c: 0.6 * CU.seams(c) + 0.010 * smooth(0.034, 0.026, c.et), layers=lambda c, h: [(smooth(0.026, 0.020, c.et), m.rim)])
    return [Y.hose(shade(m.cloth, 0.78)), top]


def dex_greave(m):
    knee = CU.plate(m, "Knee", [(0.16, 0.580, 0.622), (0.44, 0.580, 0.645), (0.72, 0.565, 0.605)], 0, 25, "lancet", n=10, us=5, belly=0.03, thick=0.035)
    straps = [limb(f"Strap{i}", [(z - 0.035, 0.562, 0.576), (z + 0.035, 0.566, 0.580)], FULL, 14, us=A.BOX, vs=2, tone=dark(m), rims="bt", thick=0.02) for i, z in enumerate((-0.40, -0.18, 0.04))]
    return [Y.hose(m.leather, True, relief=lambda c: 0.5 * CU.seams(c)), Y.drum(A.KNEE, m.leather), *tall_boot(m, 0.14), *straps, knee]


# ------------------------------------------------------------------------------------- the eleven light heads
def close(t, z, off=0.0):
    """As skin(), but nearer beside and behind the head, where close-worn hair is thinner."""
    return skin(t, z, off - 0.055 * smooth(20, 75, near(t, 0)))


def circlet(name, tone, *at, **kw):
    """The kit's circlet, drawn in beside and behind the head as close() does."""
    made = Y.circlet(name, tone, *at, **kw)
    made.moves.append(lambda q: q - np.stack([q[..., 0], q[..., 1] - SNUG[1], 0 * q[..., 2]], -1) * (0.070 * smooth(20, 75, np.degrees(np.arctan2(np.abs(q[..., 0]), -(q[..., 1] - SNUG[1])))))[..., None])
    return made


def thread_round(tone, z=0.27, r=0.026, name="Thread", off=-0.022):
    """A thin twisted wire lying round the hair."""
    return roll(name, [tuple(close(t, z, off)) for t in np.linspace(-180, 180, 33)], r, tone, us=29, sides=4, relief=lambda c: 0.006 * np.sin(c.u * 6.28 + c.y * 60))


def brow_stone(m, z=0.27, off=0.045, r=0.050):
    p = tuple(skin(0, z, off))
    return [disc("GemRim", p, (0, -1, 0.05), r * 1.45, [(1, -0.04), (0.96, 0.022), (0.72, 0.026), (0, 0.0)], m.rim, max(m.segs, 6)), disc("Gem", p, (0, -1, 0.05), r, [(1, 0.004), (0.72, 0.026), (0, 0.036)], A.GEM, max(m.segs, 6))]


def light_copper(m):
    """A great coil of wire over one ear and a small one over the other, joined by a wire laid across the brow."""
    parts = [thread_round(m.rim), *brow_stone(m)]
    for s, r, t in ((1, 0.33, 88), (-1, 0.19, 94)):
        p = np.array(skin(s * t, 0.24, 0.030))
        parts += [disc(f"Back{s}", tuple(p - 0.02 * np.array(out_at(s * t))), out_at(s * t, 0.08), r * 0.98, [(1, -0.02), (0.96, 0.012), (0, 0.02)], m.deep, 16, relief=lambda c: A.beaten(c, 8)), W.spiral_disc(f"Coil{s}", tuple(p), out_at(s * t, 0.08), r, m.main, 2.6 if s > 0 else 1.7, 0.048, 0.09, s, us=22)]
        if s > 0:
            for i in range(3):
                a = np.array(skin(s * (t - 13 + 13 * i), 0.24 - r * 0.92, 0.045))
                parts.append(roll(f"Drop{i}", [tuple(a), tuple(a - (0, 0, 0.10)), tuple(a - (0, 0, 0.20 + 0.05 * (i == 1)))], lambda u: np.interp(u, [0, 0.45, 0.8, 1], [0.012, 0.014, 0.036, 0.010]), m.rim, us=[0, 0.45, 0.65, 0.8, 0.92, 1], sides=6))
    return parts


def light_iron(m):
    """A soft work cap pulled down over the right ear, a nailed iron badge on its band."""
    rows = [(0.26, 0.768, 0.716), (0.33, 0.785, 0.730), (0.42, 0.880, 0.820), (0.54, 0.930, 0.870), (0.66, 0.860, 0.800), (0.74, 0.600, 0.560), (0.76, 0.004, 0.004)]

    def slouch(p):
        k = smooth(0.30, 0.62, p[..., 2])
        y = np.maximum(p[..., 1], -0.690 + 0.10 * k)
        return np.stack([p[..., 0] - 0.17 * k, y + 0.05 * k, p[..., 2] + 0.16 * k * p[..., 0]], -1)
    felt = limb("Cap", rows, FULL, 2.2, us=21, vs=8, tone=m.cloth, at=SNUG, rims="b", back=True, thick=0.04, low=Y.nape(0.13), relief=lambda c: 0.018 * (K.noise3(c.P, 2.5, 4) - 0.5) + groove(np.abs(((c.u * 8) % 1) - 0.5) * 0.5, 0.012, 0.010) * smooth(0.25, 0.45, c.v))
    felt.moves.append(slouch)
    band = circlet("Band", m.leather, 0.29, 0.11, 0.012, relief=lambda c: 0.5 * R.sewn(c))
    p = tuple(skin(32, 0.335, 0.075))
    badge = S.small(CU.sign_iron(m), (0, 0, 0), 32)
    for q in badge:
        q.moves.append(lambda v: v * 0.62 + np.array(p))
    return [felt, band, disc("Badge", p, out_at(32), 0.165, [(1, -0.04), (0.95, 0.016), (0, 0.022)], m.main, 4, up=(0.4, 0, 1), relief=lambda c: I.drawn(c, 9, 0.12)), *badge, disc("Button", (-0.17, 0.15, 0.765), (0, 0, 1), 0.060, [(1, -0.02), (0.8, 0.03), (0, 0.045)], m.main, 8, up=(0, 1, 0))]


def light_steel(m):
    """One swept wing over the left ear, held by a gilded cord."""
    parts = [thread_round(m.rim, 0.27, 0.024), *brow_stone(m)]
    p = np.array(skin(74, 0.26, 0.010))
    for i in range(6):
        k = i / 5
        tip = p + np.array((0.10 + 0.04 * k, 0.72 - 0.20 * k, 0.12 + 0.62 * k))
        mid = (p + tip) / 2 + np.array((0.12, 0.0, 0.03))
        parts.append(W.feather(f"Feather{i}", [tuple(p + (0.012 * i, -0.02 + 0.035 * i, 0.05 * k)), tuple(mid), tuple(tip)], 0.20 - 0.012 * i, m.main, (1, -0.15, 0.1), us=5, count=7, dark=m.deep, light=m.rim))
    return parts + [disc("Boss", tuple(p + (0.05, -0.03, 0.02)), (1, -0.35, 0), 0.115, [(1, -0.05), (0.95, 0.03), (0.6, 0.055), (0, 0.075)], m.rim, 12, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 12)) * (c.v < 0.4))]


def light_cold(m):
    """The winter fox worn whole: wound once round the head, its brush hanging over the left shoulder, pinned with a star of cold iron."""
    turn = np.linspace(-262, 98, 31)  # from above the left ear round the back and the brow to the left ear again
    low = lambda t: 0.30 - 0.11 * smooth(60, 180, near(t, 0)) + 0.07 * smooth(-200, -262, t)
    path = [tuple(skin(t, low(t), 0.030 - 0.050 * smooth(30, 80, near(t, 0)))) for t in turn]
    girth = lambda u: np.interp(u, [0, 0.04, 0.3, 0.72, 1], [0.03, 0.085, 0.100, 0.100, 0.085])
    parts = [roll("Fox", path, girth, LC.FUR, us=41, sides=8, relief=LC.SOFT["relief"], layers=LC.SOFT["layers"])]
    p = np.array(skin(98, 0.30, 0.02))
    brush = [tuple(p), tuple(p + (0.12, 0.02, -0.16)), tuple(p + (0.13, -0.10, -0.52)), tuple(p + (0.08, -0.30, -0.92)), tuple(p + (0.02, -0.40, -1.20))]
    grey = lambda c, h: [*LC.SOFT["layers"](c, h), (0.85 * smooth(0.80, 0.90, c.v), m.deep)]
    parts.append(roll("Brush", brush, lambda u: np.interp(u, [0, 0.12, 0.45, 0.72, 0.90, 1], [0.075, 0.085, 0.150, 0.165, 0.100, 0.012]), LC.FUR, us=17, sides=9, relief=LC.SOFT["relief"], layers=grey))
    q = p + (0.085, -0.03, 0.0)
    parts.append(disc("Pin", tuple(q), (1, -0.35, 0.1), 0.125, [(1, -0.05), (0.92, 0.028), (0, 0.040)], m.main, 6, relief=lambda c: I.filed(c, 5, 30)))
    o = np.array((1, -0.35, 0.1)) / np.linalg.norm((1, -0.35, 0.1))
    side = np.cross(o, (0, 0, 1.0))
    side /= np.linalg.norm(side)
    up = np.cross(side, o)
    return parts + [shard(f"Star{i}", tuple(q + o * 0.035), tuple(q + o * 0.040 + 0.25 * (side * math.sin(rad(60 * i)) + up * math.cos(rad(60 * i)))), 0.085, LC.ICE, tuple(o), thick=0.03, us=3, vs=(0, 0.4, 1), rims="lr", back=True) for i in range(6)]


def light_crimson(m):
    """A comb of six curved blades along the middle of the head, each folded over the next."""
    parts = [thread_round(m.leather, 0.27, 0.026), *brow_stone(m)]
    for i in range(6):
        a = rad(-46 + 18 * i)  # close behind one another, from over the brow to the crown
        c0 = np.array((0, 0.10, 0.12))
        way, back = np.array((0, math.sin(a), math.cos(a))), np.array((0, math.cos(a), -math.sin(a)))
        r = 0.655 if i else 0.70
        root = c0 + way * r - back * 0.10
        tip = c0 + way * (r + (0.20, 0.31, 0.38, 0.40, 0.36, 0.28)[i]) + back * (0.32 + 0.02 * i)
        for s in (-1, 1):
            parts.append(shard(f"Blade{i}{s}", tuple(root + (s * 0.020, 0, 0)), tuple(tip + (s * 0.012, 0, 0)), 0.36, m.main, (s, 0, 0), thick=0.03, belly=0.35, us=3, vs=(0, 0.2, 0.45, 0.75, 1), curl=0.0, rims="btlr", back=True, relief=lambda c: C.runs(c, 2.5, 0.8, 0.02) + C.lip(c, "lr", 0.012)))
    spine = [tuple(np.array((0, 0.10, 0.12)) + 0.690 * np.array((0, math.sin(rad(t)), math.cos(rad(t))))) for t in (-60, -30, 0, 30, 56)]
    return parts + [K.ribbon("Spine", spine, 0.17, m.leather, across=(1, 0, 0), us=11, vs=3, bow=0.02, thick=0.04, rims="btlr", back=True, flip=True, relief=lambda c: 0.5 * R.sewn(c))]


def light_silver(m):
    """The moon worn as a comb behind the head, tilted, with three stars on fine chains."""
    moon = [CU.crescent(f"Moon{f}", m.main, 0.52, 118, 0.135, (0, 0.02 * f, 0), (0, f, 0), relief=lambda c: border(c, 0.030, 0.016, 0.011, "bt")[0]) for f in (-1, 1)]
    for p in moon:  # tilted over her left ear, leaning back
        p.moves.append(lambda q: np.stack([q[..., 0] * math.cos(0.42) + q[..., 2] * math.sin(0.42) + 0.14, q[..., 1] + 0.66 + 0.10 * q[..., 2], -q[..., 0] * math.sin(0.42) + q[..., 2] * math.cos(0.42) + 0.66], -1))
    parts = [*moon, thread_round(m.main, 0.27, 0.020), *brow_stone(m)]
    for i, (t, long) in enumerate(((-150, 0.42), (150, 0.62), (180, 0.52))):
        a = np.array(skin(t, 0.25, 0.05))
        parts += [roll(f"Chain{i}", [tuple(a), tuple(a - (0, -0.03, long / 2)), tuple(a - (0, -0.05, long))], 0.013, m.main, us=9, sides=4, relief=lambda c: 0.006 * np.abs(np.sin(c.y * 60))), Q.star(f"Star{i}", tuple(a - (0, -0.075, long + 0.05)), (0, 1, 0), 0.105, m.main)]
    return parts


def light_gold(m):
    """A net of gold beads falling over the hair from a sun on the crown."""
    parts = [thread_round(N.GO, 0.27, 0.026), *brow_stone(m)]
    beam = lambda a: 1 - 0.20 * (np.round(a / 15).astype(int) % 2)
    parts.append(disc("Sun", (0, 0.10, 0.775), (0, 0, 1), 0.36, [(1, -0.10), (0.98, -0.055), (0.6, 0.01), (0.25, 0.05), (0, 0.06)], N.GO, 24, up=(0, -1, 0), edge=beam, back=True, relief=lambda c: 0.016 * np.cos(c.u * math.pi * 24) * smooth(0.55, 0.35, c.v)))
    bead = lambda name, pts, us=25: bead_string(name, pts, 0.026, us, 0.10, N.GO)
    for i in range(12):
        t = 15 + 30 * i
        parts.append(bead(f"Fall{i}", [tuple(close(t, 0.70, 0.030)), tuple(close(t, 0.62, 0.030)), tuple(close(t, 0.45, 0.026)), tuple(close(t, 0.29, 0.030))], 9))
        a, b = close(t, 0.45, 0.030), close(t + 30, 0.45, 0.030)
        parts.append(bead(f"Swag{i}", [tuple(a), tuple(close(t + 15, 0.37, 0.034)), tuple(b)], 7))
    for i, t in enumerate((-172, -150, -128, 128, 150, 172)):
        a = np.array(close(t, 0.24, 0.045))
        parts.append(disc(f"Coin{i}", tuple(a - (0, 0, 0.06)), out_at(t), 0.062, [(1, -0.012), (0.9, 0.012), (0, 0.016)], N.GO, 10, relief=lambda c: 0.006 * np.cos(c.u * 6.28 * 8)))
    return parts


def light_platinum(m):
    """A small three-cornered court hat, tilted, one side pinned up with a pearl."""
    crown = limb("Crown", [(0.30, 0.748, 0.725), (0.46, 0.735, 0.720), (0.62, 0.680, 0.665), (0.76, 0.550, 0.535), (0.84, 0.400, 0.370), (0.86, 0.004, 0.004)], FULL, 2.2, us=17, vs=6, tone=m.cloth, at=SNUG, rims="", relief=lambda c: 0.012 * (K.noise3(c.P, 3, 4) - 0.5))

    def brim(u, v):
        t = u * 360 - 180
        fold = 0.5 + 0.5 * np.cos(np.radians(t) * 3)  # turned up in front and behind both ears; corners between them
        root = skin(t, 0.30, 0.0) * np.array([0.98, 0.98, 1]) + np.array([0, SNUG[1] * 0.02, 0])
        out = np.stack([np.sin(np.radians(t)), -np.cos(np.radians(t)), 0 * t], -1)
        r = v * (0.42 - 0.27 * fold)
        return root + out * r[..., None] + np.stack([0 * r, 0 * r, (0.10 + 0.34 * fold) * v ** 1.3], -1)
    trim = lambda c: smooth(0.052, 0.042, c.et)
    hat = [crown, K.surface("Brim", brim, 37, [0, 0.3, 0.65, 1], m.cloth, closed=True, rims="t", back=True, thick=0.04, relief=lambda c: 0.012 * trim(c), layers=lambda c, h: [(trim(c), m.main)])]
    p = np.array((0.34, -0.80, 0.60))
    hat += [disc("Pin", tuple(p), (0.35, -1, 0.2), 0.115, [(1, -0.02), (0.92, 0.030), (0.62, 0.034), (0.5, 0.012), (0, 0.02)], m.main, 12, relief=lambda c: 0.010 * np.abs(np.sin(c.u * math.pi * 12)) * (c.v < 0.3)), disc("Pearl", tuple(p + (0.012, -0.03, 0.006)), (0.35, -1, 0.2), 0.058, [(1, 0), (0.7, 0.035), (0, 0.05)], A.GEM, 10),
            W.feather("Plume", [tuple(p + (0.02, 0.02, 0.05)), (0.62, -0.42, 0.98), (0.84, 0.10, 1.08), (0.98, 0.56, 0.86)], 0.26, m.main, (0.7, -0.4, 0.6), curl=0.06, dark=m.deep)]
    for q in hat:  # set a little to her right and forward of nothing: it leans, it does not hang over the brow
        q.moves.append(lambda v: v + np.stack([0 * v[..., 0] - 0.02, 0.03 + 0 * v[..., 0], 0.10 * v[..., 0] + 0.03 * v[..., 1] - 0.065], -1))  # down over the edge of the hair
    return hat


def light_obsidian(m):
    """Splinters of glass pushed into the hair behind the left ear, bound with desert cord."""
    parts = [thread_round(A.CORD, 0.26, 0.030), thread_round(A.CORD, 0.33, 0.026, "Thread2"), *brow_stone(m, 0.295)]
    root = np.array(skin(112, 0.34, 0.03))
    for i, (x, y, z, w) in enumerate(((0.34, 0.10, 0.30, 0.17), (0.32, 0.18, 0.58, 0.20), (0.18, 0.24, 0.80, 0.21), (0.00, 0.34, 0.74, 0.19), (0.24, 0.46, 0.36, 0.17), (-0.06, 0.50, 0.46, 0.16))):
        a = root + np.array((-0.05 + 0.012 * i, 0.03 * i - 0.05, -0.04 * (i % 2)))
        parts.append(shard(f"Glass{i}", tuple(a - 0.10 * np.array((x, y, z))), tuple(root + (x, y, z)), w, m.main, (0.75, -0.55, 0.1), thick=0.07, belly=0.40, us=3, vs=(0, 0.25, 0.55, 1), rims="btlr", back=True, relief=m.skin["relief"], layers=m.skin["layers"]))
    p = np.array(skin(104, 0.29, 0.09))
    parts.append(disc("Knot", tuple(p), out_at(104), 0.105, [(1, -0.05), (0.75, 0.04), (0, 0.06)], A.CORD, 9, relief=lambda c: 0.014 * np.sin(c.u * 19 + c.v * 9)))
    for i in range(2):
        a = p + (0, 0.05 * i, -0.06)
        parts += [roll(f"End{i}", [tuple(a), tuple(a + (0.03, 0.02 + 0.03 * i, -0.26)), tuple(a + (0.02, 0.05 + 0.04 * i, -0.46 - 0.12 * i))], 0.020, A.CORD, us=7, sides=5), shard(f"Bead{i}", tuple(a + (0.02, 0.05 + 0.04 * i, -0.43 - 0.12 * i)), tuple(a + (0.02, 0.055 + 0.04 * i, -0.62 - 0.12 * i)), 0.075, m.main, (1, 0, 0), thick=0.04, us=3, vs=(0, 0.35, 1), back=True)]
    return parts


def spray(name, pts, tone, m, count, long, wide, us=9):
    """A twig with leaves in pairs along it, growing toward its tip."""
    pts = np.array(pts, float)
    f = K.PchipInterpolator(np.linspace(0, 1, len(pts)), pts)
    made = [roll(f"{name}Twig", [tuple(q) for q in pts], lambda u: 0.024 - 0.012 * u, tone, us=us, sides=4)]
    for i in range(count):
        k = (i + 0.6) / count
        p, d = f(k), f(min(k + 0.03, 1)) - f(max(k - 0.03, 0))
        d /= np.linalg.norm(d)
        out = p - np.array((0, 0.10, 0.15))
        out /= np.linalg.norm(out)
        side = np.cross(d, out) * (1 if i % 2 else -1)
        last = i == count - 1
        tip = p + (d * (0.75 if not last else 1.0) + side * (0.75 if not last else 0) + out * 0.28) * long * (0.75 + 0.35 * math.sin(math.pi * k))
        made.append(shard(f"{name}Leaf{i}", tuple(p), tuple(tip), wide, m.main, tuple(out), thick=0.022, belly=0.5, curl=0.04, us=3, vs=(0, 0.35, 0.7, 1), rims="lr", back=True, relief=lambda c: 0.010 * np.abs(np.sin((c.v * 6 + np.abs(c.u - 0.5) * 4) * math.pi))))
    return made


def light_mithral(m):
    """One spray of leaves over the right ear, swept back into the hair, with three berries."""
    a = [tuple(skin(-38, 0.34, 0.04)), tuple(skin(-66, 0.34, 0.08)), tuple(skin(-98, 0.42, 0.12)), tuple(skin(-130, 0.54, 0.16))]
    b = [tuple(skin(-60, 0.30, 0.05)), tuple(skin(-88, 0.20, 0.10)), tuple(skin(-118, 0.12, 0.13)), tuple(skin(-140, 0.0, 0.13))]
    parts = spray("High", a, m.rim, m, 9, 0.26, 0.15) + spray("Low", b, m.rim, m, 7, 0.23, 0.14)
    parts.append(roll("Vine", [tuple(skin(t, 0.28 + 0.012 * math.sin(t * 0.12), 0.025)) for t in np.linspace(-50, 200, 27)], 0.020, m.rim, us=31, sides=5))
    parts += [disc(f"Berry{i}", tuple(skin(-60 - 9 * i, 0.31 - 0.05 * (i % 2), 0.11)), out_at(-60 - 9 * i), 0.044, [(1, -0.02), (0.75, 0.022), (0, 0.036)], M.BERRY, 8) for i in range(3)]
    return parts + brow_stone(m, 0.275, 0.04, 0.040)


def light_adamant(m):
    """Five squared blocks standing on a band from temple to temple, like the top course of a wall."""
    parts = [circlet("Band", m.rim, 0.275, 0.09, 0.004, deep=0.10)]
    for i, t in enumerate((-64, -33, 0, 33, 64)):
        top = (0.44, 0.54, 0.68, 0.54, 0.44)[i]
        half = 13.5 if t else 15
        parts.append(I.cut(limb(f"Block{i}", [(0.245, 0.775, 0.722), (top - 0.06, 0.795, 0.742), (top, 0.760, 0.708)], (t - half, t + half), 2.2, us=[t - half, t - half + 3.5, t + half - 3.5, t + half], vs=3, tone=m.main, at=SNUG, rims="btlr", back=True, thick=0.10, relief=lambda c: C.ground(c, 0.05, 0.024))))
    for s in (-1, 1):
        parts.append(I.cut(disc(f"Ear{s}", tuple(close(s * 97, 0.16, 0.07)), out_at(s * 97), 0.21, [(1, -0.05), (0.96, 0.03), (0.62, 0.045), (0.55, 0.020), (0, 0.024)], m.main, 4, up=(0, 1, 1), back=True)))
    return parts + S.small([], (0, 0, 0)) + brow_stone(m, 0.43, 0.105, 0.060)


# ===================================================================================== Mystic
FALLS = dict(Copper=5, Iron=4, Steel=7, ColdIron=6, CrimsonSteel=5, Mithral=9, Adamantine=4, Silver=7, Gold=9, Platinum=7, Obsidian=6)  # plates in the collar


def arcane_torso(m):
    """A gown crossed over the breast, a collar of the metal's plates, a high girdle with its sign and the great stone."""
    robe, deep = shade(m.cloth, 0.95), shade(m.cloth, 0.66)

    def crossed(c):
        x, z = c.P[..., 0], c.P[..., 2]
        front = c.P[..., 1] < 0
        a, b = x - (0.40 - 0.62 * np.clip((z + 0.10) / 0.92, 0, 1)), -x - (0.40 - 0.62 * np.clip((z + 0.10) / 0.92, 0, 1))
        c.trim = front * (z > -0.20) * np.maximum(smooth(0.034, 0.026, np.abs(a + 0.035)), smooth(0.034, 0.026, np.abs(b + 0.035)) * (a > 0.0))
        fold = 0.020 * np.abs(np.sin((np.where(front & (z > -0.2), np.where(a < 0, a, b), x) * 11))) ** 0.8
        return fold * (c.trim < 0.1) + 0.022 * front * smooth(0.006, -0.006, a) + 0.010 * c.trim
    parts = [Y.bodice(deep), Y.neck(deep, 0.84), L.fitted("Gown", robe, 0.040, -0.62, 0.82, relief=crossed, layers=lambda c, h: [(c.trim, m.rim)])]
    count = FALLS[m.name]
    for i in range(count):  # the collar: plates lying on the shoulders and breast, open behind
        t = 0 if count == 1 else -118 + 236 * i / (count - 1)
        foot = 0.50 - 0.16 * math.cos(rad(t)) ** 2 * (math.cos(rad(t)) > 0)
        half = 118 / (count - 1) * 0.98
        parts.append(CU.plate(m, f"Collar{i}", [(foot, 0.985, 0.700), (0.68, 0.955, 0.660), (0.86, 0.740, 0.600)], t, half, n=3.6, us=5, belly=0.03, thick=0.04, back=True))
    parts.append(roll("CollarRing", [(0.70 * math.sin(rad(t)), -0.60 * math.cos(rad(t)), 0.865 + 0.03 * (1 - math.cos(rad(t)))) for t in np.linspace(-180, 180, 25)], 0.036, m.rim, us=25, sides=6))
    wound = lambda c: 0.026 * np.abs(np.sin(c.v * math.pi * 4 + 0.5 * noise(c.x, c.y, 1.0, 3)))
    parts.append(Y.ring("Girdle", -0.52, 0.46, 0.066, deep, lip=0.0, rims="bt", back=True, relief=wound))
    p = L.chest(0, -0.30, 0.10)
    parts += CU.sign(m, (0, p[1], -0.29), 0.0, 0.92)
    parts += CU.stone(m, (0, p[1] - 0.065, -0.29), (0, -1, 0), 0.090, 0.9)
    parts.append(Y.yoke(robe, relief=ruffled(26, 0.016)))
    for s in (-1, 1):  # two long ends of the girdle, weighted with small plates
        way = [(s * 0.20, -0.600, -0.50), (s * 0.24, -0.720, -0.90), (s * 0.27, -0.800, -1.36), (s * 0.28, -0.850, -1.72)]
        parts.append(K.ribbon(f"End{s}", way, 0.17, deep, across=(1, 0, 0), us=7, vs=3, bow=0.012, thick=0.028, rims="btlr", back=True, flip=True, relief=lambda c: 0.010 * smooth(0.028, 0.020, c.e), layers=lambda c, h: [(smooth(0.024, 0.018, c.e), m.rim)]))
        parts.append(disc(f"Weight{s}", (s * 0.28, -0.885, -1.66), (0, -1, 0.1), 0.100, [(1, -0.02), (0.92, 0.030), (0.6, 0.034), (0, 0.05)], bright(m), max(m.segs, 5)))
    return parts


def arcane_pauldron(m):
    """A gathered sleeve that opens below two plates of the metal."""
    robe = shade(m.cloth, 0.95)
    trim, paint = edged(m.rim)
    puff = limb("Sleeve", [(-0.60, 0.545, 0.545), (-0.36, 0.625, 0.620), (0.0, 0.655, 0.645), (0.34, 0.640, 0.632), (0.60, 0.600, 0.600), (0.735, 0.44, 0.44), (0.775, 0.004, 0.004)], FULL, 5, us=21, vs=8, tone=robe, rims="b", back=True, thick=0.03, low=lambda th: 0.20 * A.window(th, -90, 50, 24), relief=ruffled(13, 0.030))
    parts = [Y.sleeve(shade(m.cloth, 0.66)), puff]
    for i, (rows, half) in enumerate((([(0.06, 0.730, 0.715), (0.40, 0.710, 0.700), (0.70, 0.590, 0.590)], 50), ([(0.34, 0.755, 0.745), (0.60, 0.690, 0.685), (0.86, 0.330, 0.330)], 66))):
        parts.append(CU.plate(m, f"Petal{i}", [(z, a + 0.03 * m.flat, b + 0.03 * m.flat) for z, a, b in rows], 90, half, n=4, us=9, belly=0.03, thick=0.045, back=True))
    return parts + CU.stone(m, (0.790 + 0.03 * m.flat, 0, 0.52), (1, 0, 0.30), 0.062)


def arcane_bracer(m):
    """A wide bell sleeve lined in the deep tone, a cuff of the metal beneath."""
    robe, deep = shade(m.cloth, 0.95), shade(m.cloth, 0.66)
    at = lambda c: smooth(0.052, 0.042, c.eb)
    bell = limb("Bell", [(-0.40, 0.740, 0.730), (-0.12, 0.650, 0.645), (0.12, 0.580, 0.580), (0.24, 0.545, 0.545)], FULL, 6, us=21, vs=5, tone=robe, rims="b", back=True, thick=0.03, low=lambda th: -0.14 * A.window(th, 90, 60, 40), relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 13)) * (1 - 0.5 * c.v) * (1 - at(c)) + 0.012 * at(c), layers=lambda c, h: [(at(c), m.rim)])
    return [*Y.under(deep), Y.drum(A.ELBOW, deep), bell, limb("Cuff", [(-0.50, 0.552, 0.552), (-0.40, 0.572, 0.572), (-0.30, 0.560, 0.560)], FULL, 14, us=A.BOX, vs=3, tone=m.rim, rims="bt", back=True, thick=0.035)]


def arcane_glove(m):
    return [Y.glove(dark(m, 0.7)), Y.wrist(dark(m, 0.7)), *CU.stone(m, (0.560, 0, 0.0), (1, 0, 0), 0.055, 0.7)]


def arcane_cuisse(m):
    return [Y.hose(shade(m.cloth, 0.66), relief=ruffled(15, 0.014))]


def arcane_greave(m):
    robe = shade(m.cloth, 0.66)

    def wound(c):
        k = (c.y / 0.17 + c.u) % 1
        return 0.020 * k + groove(np.minimum(k, 1 - k) * 0.17, 0.010, 0.010)
    wraps = limb("Wrap", [(-0.58, 0.545, 0.550), (0.0, 0.560, 0.568), (0.30, 0.560, 0.568)], FULL, 14, us=A.BOX, vs=4, tone=robe, rims="t", back=True, thick=0.03, relief=wound)
    return [Y.hose(robe, True), Y.drum(A.KNEE, robe), wraps, CU.plate(m, "Shin", [(-0.44, 0.585, 0.602), (0.06, 0.590, 0.622), (0.56, 0.580, 0.612)], 0, 22, "lancet" if m.shape in ("round", "chip", "shell") else None, n=11, us=5, belly=0.03, thick=0.035)]


# ------------------------------------------------------------------------------------- the eleven mystic heads
def veil(tone, trim, span=(58, 302), foot=-0.62, wide=1.0, top=0.30, name="Veil"):
    """A stiff fall of cloth behind the head, over the hair."""
    rows = [(foot, 0.930 * wide, 0.900 * wide), (-0.20, 0.850 * wide, 0.800 * wide), (0.10, 0.810, 0.755), (top, 0.782, 0.725)]
    at = lambda c: smooth(0.042, 0.034, np.minimum(c.eb, c.es))
    return limb(name, rows, span, 2.3, us=19, vs=5, tone=tone, at=SNUG, rims="blr", back=True, thick=0.03, low=lambda th: -0.16 * np.clip(1 - near(th, 180) / 90, 0, 1), relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(1.0, 0.4, c.v) + 0.010 * at(c), layers=lambda c, h: [(at(c), trim)])


def cloth_cap(tone):
    """Closes the crown inside a ring or a gable whose veil hides all hair: the same cloth, pulled smooth over the skull."""
    rows = [(0.20, 0.758, 0.705), (0.42, 0.754, 0.702), (0.58, 0.668, 0.634), (0.70, 0.480, 0.466), (0.755, 0.240, 0.236), (0.766, 0.004, 0.004)]
    return limb("Cap", rows, FULL, 2.3, us=19, vs=6, tone=tone, at=SNUG, rims="", relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(1.0, 0.5, c.v))


def mystic_copper(m):
    """One great spring of copper wire standing behind the head, as wide as the shoulders."""
    parts = [circlet("Band", m.rim, 0.275, 0.08, 0.004), *brow_stone(m, 0.28, 0.06)]
    parts.append(W.spiral_disc("Wheel", (0, 0.90, 0.52), (0, -1, 0), 0.86, m.main, 3.6, 0.062, 0.0, 1, us=66))
    for i, t in enumerate((-150, -90, -30, 30, 90, 150)):
        a = np.array((0.86 * math.sin(rad(t)), 0.92, 0.52 + 0.86 * math.cos(rad(t))))
        parts.append(roll(f"Spoke{i}", [(0, 0.95, 0.52), tuple(a)], 0.024, m.rim, us=2, sides=5))
    return parts + [roll(f"Stay{s}", [tuple(skin(s * 140, 0.28, 0.02)), (s * 0.42, 0.88, 0.34)], 0.034, m.rim, us=2, sides=6) for s in (-1, 1)]


def mystic_iron(m):
    """A crown of forge nails driven up through a leather ring, no two of one length, over a red veil."""
    parts = [circlet("Band", m.leather, 0.285, 0.12, 0.010, relief=lambda c: 0.5 * R.sewn(c)), *brow_stone(m, 0.29, 0.07)]
    for i in range(16):
        t = 11.25 + 22.5 * i
        tall = 0.26 + 0.42 * (math.sin(i * 2.4) * 0.5 + 0.5) * (0.65 + 0.35 * math.cos(rad(t)))
        a, o = np.array(skin(t, 0.22, 0.055)), np.array(out_at(t))
        parts.append(I.cut(roll(f"Nail{i}", [tuple(a), tuple(a + o * 0.02 + (0, 0, 0.12 + tall * 0.6)), tuple(a + o * 0.05 + (0, 0, 0.12 + tall))], lambda u: 0.058 * np.clip((1 - u) / 0.45, 0.06, 1), m.main, us=[0, 0.35, 0.58, 1], sides=4)))
        parts.append(disc(f"Head{i}", tuple(a + o * 0.02 + (0, 0, -0.01)), tuple(o), 0.066, [(1, -0.03), (0.85, 0.024), (0, 0.040)], m.deep, 4))
    return parts + [cloth_cap(shade(m.cloth, 0.95)), veil(shade(m.cloth, 0.95), m.main, (64, 296))]


def mystic_steel(m):
    """Two fluted fans of steel opening behind the temples like a butterfly."""
    parts = [circlet("Band", m.rim, 0.275, 0.08, 0.004), *brow_stone(m, 0.28, 0.06)]
    for s in (-1, 1):
        root = np.array(skin(s * 96, 0.26, 0.02))
        for i in range(6):
            a = rad(-8 + 25 * i)  # from straight up to down and back
            tip = root + np.array((s * (0.34 + 0.20 * math.sin(a)), 0.16 + 0.30 * math.sin(a), 0.80 * math.cos(a) - 0.05)) * (1.05 if i < 3 else 0.86)
            parts.append(shard(f"Fan{s}{i}", tuple(root + (0, 0.012 * i, -0.02 * i)), tuple(tip), 0.32, m.main, (s * 0.75, -0.62, 0.1), thick=0.035, belly=0.74, us=5, vs=(0, 0.3, 0.6, 0.85, 1), blunt=0.30, rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.cos(c.u * math.pi * 3)) + border(c, 0.030, 0.014, 0.010)[0], layers=lambda c, h: [(smooth(0.026, 0.020, c.e), m.rim)]))
        parts.append(disc(f"Boss{s}", tuple(root + (s * 0.05, -0.04, 0.0)), (s, -0.4, 0), 0.115, [(1, -0.05), (0.94, 0.03), (0.6, 0.05), (0, 0.07)], m.rim, 12))
    return parts


def mystic_cold(m):
    """A close woollen hood edged in fur, its cloth falling to a point down the neck; seven ribs of ice run back from the brow and stand off behind like a frozen wave."""
    half = 50
    rows = [(-0.70, 0.800, 0.800), (-0.40, 0.790, 0.750), (-0.08, 0.790, 0.735), (0.24, 0.785, 0.720), (0.50, 0.735, 0.690), (0.70, 0.550, 0.540), (0.80, 0.30, 0.30), (0.830, 0.004, 0.004)]
    point = lambda th: -0.62 * np.clip(1 - near(th, 180) / 62, 0, 1) ** 1.2
    opening = W.opened(half, 0.29, -0.62, 0.0)
    hood = limb("Hood", rows, FULL, 2.3, us=W.mouth(half), vs=9, tone=m.cloth, at=SNUG, rims="b", back=True, thick=0.04, low=lambda th: opening(th) + point(th), relief=lambda c: 0.014 * (K.noise3(c.P, 3, 4) - 0.5) + 0.026 * np.abs(np.sin(np.arctan2(c.P[..., 0], c.P[..., 1]) * 6)) * smooth(0.1, 0.5, c.P[..., 1]) * smooth(0.15, -0.4, c.P[..., 2]))
    parts = [hood, roll("Fur", W.rim_path(hood, half, 0.018), 0.085, LC.FUR, us=31, sides=8, relief=LC.SOFT["relief"], layers=LC.SOFT["layers"])]
    spine = ((-0.62, 0.34), (-0.52, 0.60), (-0.20, 0.80), (0.16, 0.84), (0.50, 0.74), (0.74, 0.46), (0.82, 0.12), (0.93, -0.14), (1.08, -0.32))
    for i in range(-2, 3):  # from the fur over the crown, down the back of the head, the ends standing off
        x = 0.27 * i
        k = (1 - (abs(x) / 0.80) ** 2.2) ** (1 / 2.2)
        path = [(x * (1 + 0.05 * n), SNUG[1] + (y - SNUG[1]) * k, 0.20 + (z - 0.20) * k ** 0.8 + (0.10 * abs(i) if z < 0 else 0)) for n, (y, z) in enumerate(spine)]
        w = 0.105 - 0.012 * abs(i)
        parts.append(I.cut(roll(f"Ice{i}", path, lambda u, w=w: w * np.clip(0.45 + 1.1 * u, 0, 1) * np.clip((1 - u) / 0.26, 0.04, 1) ** 0.8, m.main if i % 2 == 0 else LC.ICE, us=[0, 0.12, 0.25, 0.38, 0.52, 0.66, 0.78, 0.89, 1], sides=5, relief=lambda c: I.filed(c, 5, 30))))
    return parts


def mystic_crimson(m):
    """A gable of folded steel: three chevrons one behind the other over the brow, black cloth behind."""
    parts = [circlet("Band", m.main, 0.275, 0.08, 0.004, relief=lambda c: C.lip(c, "bt", 0.010)), *brow_stone(m, 0.28, 0.06)]
    for i, (w, foot, top, y) in enumerate(((0.80, 0.02, 0.86, -0.42), (0.90, -0.04, 1.08, -0.22), (0.98, -0.10, 1.30, 0.0))):
        for s in (-1, 1):
            way = [(s * w * 0.96, y + 0.16, foot - 0.22), (s * w, y + 0.08, foot + 0.12), (s * w * 0.62, y, foot + 0.12 + (top - foot - 0.12) * 0.42), (s * -0.012, y, top)]
            parts.append(K.ribbon(f"Gable{i}{s}", way, 0.17, m.main, across=(s * 0.70, 0, 0.72), us=9, vs=4, bow=0.03, thick=0.045, rims="btlr", back=True, flip=s > 0, relief=lambda c: C.lip(c, "bt", 0.016) + 0.012 * np.sin(c.x * 9)))
    return parts + [cloth_cap(shade(m.cloth, 0.8)), veil(shade(m.cloth, 0.8), m.main, (72, 288), -0.62, 1.0, 0.42)]


def mystic_silver(m):
    """The month over her head: a thin arch on which the moon grows from temple to crown and wanes again."""
    parts = [thread_round(m.main, 0.27, 0.028), *brow_stone(m, 0.28)]
    r, y, z0 = 1.00, 0.16, 0.22
    arch = [(r * 0.84 * math.sin(rad(t)), y, z0 + r * math.cos(rad(t))) for t in np.linspace(-94, 94, 19)]
    parts.append(roll("Arch", arch, 0.030, m.main, us=33, sides=6))
    for i, t in enumerate((-78, -53, -27, 0, 27, 53, 78)):
        k = abs(i - 3)
        at = np.array((r * 0.84 * math.sin(rad(t)), y, z0 + r * math.cos(rad(t))))
        size, bite, way = (0.265, 0.215, 0.180, 0.150)[k], (9, 1.55, 1.10, 0.66)[k], 1 if t < 0 else -1
        for f in (-1, 1):  # a whole disc each time; what is not lit lies in black
            shadow = lambda c, h, r=size, bite=bite, way=way: [((bite < 9) * smooth(0.004, -0.004, np.hypot(np.sin(2 * math.pi * c.u) * (1 - c.v) * r + way * bite * r, np.cos(2 * math.pi * c.u) * (1 - c.v) * r) - r * 0.95) * smooth(0.10, 0.13, c.v), Q.NIELLO)]
            parts.append(disc(f"Moon{i}{f}", tuple(at + (0, 0.022 * f, 0)), (0, f, 0), size, [(1, -0.022), (0.95, 0.018), (0.88, 0.020), (0.84, 0.008), (0, 0.020)], replace(Q.SI, base="#E6EAF0"), 18, relief=lambda c: 0.012 * (noise(c.P[..., 0], c.P[..., 2], 7, 3) - 0.5), layers=shadow))
    return parts


def mystic_gold(m):
    """A ring of light close behind the head, tilted back, short rays all round it."""
    parts = [circlet("Band", N.GO, 0.275, 0.09, 0.004, relief=lambda c: 0.012 * np.abs(np.sin(c.u * math.pi * 40))), *brow_stone(m, 0.28, 0.06)]
    c0, tilt, r = np.array((0, 0.60, 0.50)), 1.02, 0.74
    at = lambda t, q=r, h=0.0: c0 + np.array((q * math.sin(rad(t)), -q * math.cos(rad(t)) * math.cos(tilt) + h * math.sin(tilt), q * math.cos(rad(t)) * math.sin(tilt) + h * math.cos(tilt)))
    parts.append(roll("Ring", [tuple(at(t)) for t in np.linspace(-180, 180, 33)], 0.052, N.GO, us=41, sides=6, relief=lambda c: 0.010 * np.abs(np.sin(c.y * 16))))
    parts.append(roll("Inner", [tuple(at(t, r - 0.12)) for t in np.linspace(-180, 180, 33)], 0.022, N.GO, us=33, sides=5))
    for i in range(24):
        t = 15 * i
        parts.append(shard(f"Ray{i}", tuple(at(t, r + 0.02)), tuple(at(t, r + (0.20 if i % 2 == 0 else 0.12))), 0.105, N.GO, (0, math.sin(tilt), math.cos(tilt)), thick=0.03, belly=0.3, us=3, vs=(0, 0.35, 1), rims="lr", back=True))
        if i % 2 == 0:
            parts.append(roll(f"Tie{i}", [tuple(at(t, r - 0.12)), tuple(at(t, r))], 0.014, N.GO, us=2, sides=4))
    for i, t in enumerate((-78, 78, -128, 128)):
        a = np.array(skin(t, 0.28, 0.02))
        b = at(t)
        parts.append(roll(f"Stay{i}", [tuple(a), tuple((a + b) / 2 + 0.05 * np.array(out_at(t))), tuple(b)], 0.026, N.GO, us=6, sides=5))
    return parts


def mystic_platinum(m):
    """A chapel worn as a crown: five pointed windows in fine tracery, a fall of violet net on either side."""
    parts = [circlet("Band", m.main, 0.275, 0.10, 0.004, relief=lambda c: 0.010 * smooth(0.030, 0.022, np.minimum(c.eb, c.et))), *brow_stone(m, 0.28, 0.06)]
    for i, (t, tall) in enumerate(((0, 0.98), (-36, 0.76), (36, 0.76), (-72, 0.58), (72, 0.58), (-108, 0.44), (108, 0.44), (-144, 0.44), (144, 0.44), (180, 0.44))):
        half = 17
        for k, (h, rise, thick) in enumerate(((half, tall, 0.034), (half * 0.55, tall * 0.70, 0.022))[: 2 if near(t, 0) < 80 else 1]):
            path = [tuple(skin(t + a * h, 0.30, 0.03) * (1, 1, 0) + (0, 0, 0.30 + rise * z)) for a, z in ((-1, 0), (-1, 0.42), (-0.72, 0.70), (0, 1.0), (0.72, 0.70), (1, 0.42), (1, 0))]
            parts.append(roll(f"Window{i}{k}", path, thick, m.main if k == 0 else m.rim, us=9 if k == 0 else 7, sides=5 if k == 0 else 4))
        o = np.array(out_at(t))
        top = skin(t, 0.30, 0.03) * (1, 1, 0) + (0, 0, 0.30 + tall)
        parts.append(disc(f"Finial{i}", tuple(top + o * 0.0 + (0, 0, 0.02)), tuple(o), 0.055, [(1, -0.03), (0.7, 0.03), (0, 0.045)], A.GEM if t == 0 else m.main, 6, back=True))
        parts.append(disc(f"Rose{i}", tuple(skin(t, 0.30, 0.03) * (1, 1, 0) + (0, 0, 0.30 + tall * 0.83)), tuple(o), 0.050 + 0.02 * (t == 0), [(1, -0.02), (0, 0.022)], m.rim, 6, back=True))
    return parts + [veil(Q.NET, m.main, (84, 150), name="VeilL"), veil(Q.NET, m.main, (210, 276), name="VeilR")]  # two falls: a bun or a braid comes out between them


def mystic_obsidian(m):
    """A curtain of glass splinters hung on cords round the hair, longest behind, and a dark crest rising at the left."""
    parts = [thread_round(A.CORD, 0.26, 0.032), thread_round(A.CORD, 0.335, 0.028, "Thread2"), *brow_stone(m, 0.30)]
    glass = dict(relief=m.skin["relief"], layers=m.skin["layers"])
    for i, t in enumerate(range(-172, 181, 16)):
        if near(t, 0) < 50:
            continue
        long = 0.46 + 0.40 * (1 - math.cos(rad(t))) / 2 + 0.06 * (i % 2)
        a, o = np.array(skin(t, 0.24, 0.05)), np.array(out_at(t))
        low = a + o * 0.06 + (0, 0, -long * 0.45)
        parts.append(roll(f"Cord{i}", [tuple(a), tuple(low)], 0.014, A.CORD, us=2, sides=4))
        parts.append(shard(f"Hang{i}", tuple(low + (0, 0, 0.03)), tuple(low + o * 0.03 + (0, 0, -long * 0.62)), 0.150, m.main, tuple(o), thick=0.05, belly=0.42, us=3, vs=(0, 0.42, 1), rims="btlr", back=True, **glass))
    for i, (t, tall, w) in enumerate(((10, 0.36, 0.22), (32, 0.62, 0.26), (56, 0.86, 0.29), (82, 0.66, 0.27), (106, 0.42, 0.23), (-14, 0.24, 0.19))):
        a, o = np.array(skin(t, 0.26, 0.05)), np.array(out_at(t))
        parts.append(shard(f"Crest{i}", tuple(a), tuple(a + o * 0.06 + (0.10, 0.10, tall)), w, m.main, tuple(o), thick=0.08, belly=0.36, us=3, vs=(0, 0.25, 0.55, 1), rims="btlr", back=True, **glass))
    return parts


def mystic_mithral(m):
    """A willow: from a knot on the crown the long strands of leaves fall all round the hair to the shoulders."""
    parts = [thread_round(m.rim, 0.27, 0.022), *brow_stone(m, 0.275, 0.04, 0.042)]
    knot = np.array((0, 0.12, 0.86))
    parts.append(disc("Knot", (0, 0.12, 0.82), (0, 0, 1), 0.15, [(1, -0.06), (0.8, 0.03), (0, 0.07)], m.rim, 10, up=(0, 1, 0), relief=lambda c: 0.014 * np.sin(c.u * 19 + c.v * 9)))
    for i, t in enumerate(range(-165, 181, 30)):
        side = near(t, 0)
        if side < 40:
            foot = 0.36  # short over the brow, so the eyes stay free
        else:
            foot = -0.30 - 0.34 * (side > 100)
        way = [tuple(knot + 0.10 * np.array(out_at(t))), tuple(np.array(skin(t, 0.66, 0.16)) + (0, 0, 0.16)), tuple(skin(t, 0.45, 0.16 if side > 40 else 0.09))] + ([tuple(skin(t, 0.10, 0.16)), tuple(skin(t, foot, 0.14))] if foot < 0.2 else [tuple(skin(t, foot, 0.06))])
        parts += spray(f"Strand{i}", way, m.rim, m, 8 if foot < 0.2 else 4, 0.25, 0.145, 8)
    return parts


def mystic_adamant(m):
    """A low open crown of square cut stones, tallest over the brow, each with its stepped edge; the hair shows on top."""
    parts = [limb("Course", [(0.20, 0.775, 0.722), (0.32, 0.785, 0.732)], FULL, 2.6, us=25, vs=2, tone=m.deep, at=SNUG, rims="bt", back=True, thick=0.05, relief=lambda c: C.ground(c, 0.05, 0.02))]
    count = 14
    for i in range(count):
        t = -180 + 360 / count * i
        front = 0.5 + 0.5 * math.cos(rad(t))
        tall = (0.24 + 0.20 * front ** 2) * (1.0 if i % 2 == 0 else 0.74)
        wide = 0.160 if i % 2 == 0 else 0.145
        p, o = np.array(skin(t, 0.27, 0.020)), np.array(out_at(t))
        side = np.array((o[1], -o[0], 0.0))
        lean = lambda h: p + o * (0.030 - 0.05 * h) + np.array((0, 0, h))
        stone = K.ribbon(f"Stone{i}", [tuple(lean(-0.10)), tuple(lean(tall * 0.72)), tuple(lean(tall * 0.74)), tuple(lean(tall))], lambda u, w=wide: 2 * w * np.where(np.asarray(u) > 0.73, 0.66, 1.0), m.main if i % 2 == 0 else m.deep, across=tuple(side), us=5, vs=[0, 0.70, 0.76, 1], bow=0.0, thick=0.07, rims="btlr", back=True,
                         relief=lambda c: C.ground(c, 0.05, 0.02) + groove(np.abs(c.e - 0.040), 0.010, 0.012))
        parts.append(I.cut(stone))
        if i in (count // 2 - 2, count // 2, count // 2 + 2, 1, count - 1):
            q = lean(tall * 0.36) + o * 0.030
            r = 0.080 if i == count // 2 else 0.052
            parts += [disc(f"Set{i}", tuple(q), tuple(o), r * 1.35, [(1, -0.03), (0.92, 0.026), (0.70, 0.024), (0, 0.0)], m.rim if i % 2 == 0 else m.main, 4), disc(f"Gem{i}", tuple(q + o * 0.012), tuple(o), r, [(1, 0.0), (0.70, 0.028), (0, 0.040)], A.GEM, 4)]
    return parts


# =====================================================================================
LIGHT = dict(Copper=light_copper, Iron=light_iron, Steel=light_steel, ColdIron=light_cold, CrimsonSteel=light_crimson, Mithral=light_mithral, Adamantine=light_adamant, Silver=light_silver, Gold=light_gold, Platinum=light_platinum, Obsidian=light_obsidian)
MYSTIC = dict(Copper=mystic_copper, Iron=mystic_iron, Steel=mystic_steel, ColdIron=mystic_cold, CrimsonSteel=mystic_crimson, Mithral=mystic_mithral, Adamantine=mystic_adamant, Silver=mystic_silver, Gold=mystic_gold, Platinum=mystic_platinum, Obsidian=mystic_obsidian)
HEAVY_HELMS = {name[:-4]: build for name, build in W.HELMS.items() if name[:-4] in SMITHS}


def pattern(cut, m):
    if cut == "Med":
        own = dict(Helm=med_helm, Torso=med_torso, Pauldron=med_pauldron, Bracer=med_bracer, Cuisse=med_cuisse, Greave=med_greave)
        if "PauldronL" in HEAVY[m.name]:
            own["PauldronL"] = lambda s: med_pauldron(s, True)
    elif cut == "Dex":
        own = dict(Helm=LIGHT[m.name], Torso=dex_torso, Pauldron=dex_pauldron, PauldronL=lambda s: dex_pauldron(s, True), Bracer=dex_bracer, Cuisse=dex_cuisse, Greave=dex_greave)
    else:
        own = dict(Helm=MYSTIC[m.name], Torso=arcane_torso, Pauldron=arcane_pauldron, Bracer=arcane_bracer, Glove=arcane_glove, Cuisse=arcane_cuisse, Greave=arcane_greave)
    suits = SUITS | SUITS_TWO
    if (m.name, cut) in suits:  # a cut of its own
        own = dict(Helm=own["Helm"], **suits[m.name, cut], **({"Glove": arcane_glove} if cut == "Arcane" else {}))
    made = {piece: partial(build, m) for piece, build in own.items()}
    made.setdefault("Glove", L.gloved(m.leather))
    made["Boot"] = shoes(m.leather if cut != "Arcane" else dark(m, 0.7))
    return made


CUT_NAMES = ("Med", "Dex", "Arcane")
BUILDERS = {f"{metal}{cut}Lady": {piece: M.woven(build) for piece, build in pattern(cut, smith).items()} for metal, smith in SMITHS.items() for cut in CUT_NAMES}
DRAPES = {f"{metal}{cut}Lady": [(f"{metal}{cut}LadySkirt", "#FFFFFF")] for metal in SMITHS for cut in CUT_NAMES}
CLOSED = ("IronDexLady", "PlatinumDexLady", "ColdIronArcaneLady")  # a hat or hood: only the hair below its edge shows
HAIR = {f"{metal}{cut}Lady": W.HAIR.get(f"{metal}Lady", "all") if cut == "Med" else "cap" if f"{metal}{cut}Lady" in CLOSED else "all" for metal in SMITHS for cut in CUT_NAMES}
HAIR.update(IronArcaneLady="none", ColdIronArcaneLady="none", CrimsonSteelArcaneLady="none")  # a veil or hood closes round the whole head: no hair shows
EARS_HIDDEN = ("ColdIronArcaneLady", "IronArcaneLady", "CrimsonSteelArcaneLady", "ColdIronDexLady", *(f"{metal}MedLady" for metal in SMITHS if f"{metal}Lady" in W.EARS_HIDDEN))
EARS_ONLY = tuple(name for name in BUILDERS if name not in EARS_HIDDEN)
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
