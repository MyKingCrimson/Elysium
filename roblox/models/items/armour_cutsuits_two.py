"""His other Light and Mystic suits: Steel, Iron, Cold Iron, Adamantine, Silver, Gold, Obsidian and Mithral, every one a garment of its own.

Purpose: goes on where armour_cutsuits.py (Copper, Crimson Steel, Platinum) stops. Only cloth and leather are new, in the approved dyes;
helmets, masks and every piece of metal come from armour_cuts.py. Steel's mystic suit stays as it is.
Dependencies: armour_cutsuits_kit.py (his coats and the approved metal), armour_ladies_cutsuits(_two).py (borders, furs, leaves, torn hems), lady_kit.py.
Public API: SUITS_TWO[(metal, "Dex" | "Arcane")] = {piece: build(m)}.
Space: as armour_smith.py.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_cuts as CU
import armour_ladies_cutsuits as LS
import armour_ladies_cutsuits_two as LT
import armour_ladies_hunt as L
import armour_noble as N
import armour_smith as A
import lady_kit as Y
from armour_cuts import shade
from armour_cutsuits_kit import ROUND, at, back_plate, breast_sign, coat, folded_band, girdle, girth, heart, hip_belt, knee_plate, metal, plain, seals, shoulder_metal, smoothed, standing, strap, straps
from armour_ladies_cutsuits import dark, edged, legs, ruffled, wound
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, roll, shard, smooth

def pelt(name, rows, n, span=FULL, **kw):
    """Deep fur in long uneven locks, laid flat on top of a shoulder."""
    soft, wide = LT.LC.SOFT, np.radians(span[1] - span[0]) * 0.65

    def combed(paint):
        """The locks keep to their own angle all the way up; measured along a narrowing row they would bend round into rings like wood grain."""
        def laid(c, *rest):
            x, c.x = c.x, c.u * wide
            out = paint(c, *rest)
            c.x = x
            return out
        return laid
    return limb(name, rows, span, n, vs=len(rows), tone=LT.LC.FUR, rims=kw.pop("rims", ""), relief=combed(soft["relief"]), layers=combed(soft["layers"]), **kw)


ARMPIT = lambda deep: lambda th: deep * A.window(th, -90, 50, 24)  # nothing hangs into the armpit


def sleeve(tone, relief=None, layers=None, rows=((-0.61, 0.562, 0.562), (-0.10, 0.570, 0.570), (0.45, 0.566, 0.566)), n=10, us=BOX, **kw):
    """A coat's sleeve from the shoulder to the elbow."""
    return limb("CoatSleeve", list(rows), FULL, n, us=us, vs=kw.pop("vs", len(rows) + 1), tone=tone, rims=kw.pop("rims", "b"), back=True, thick=0.03, relief=relief or plain(0.8), layers=layers, **kw)


def lower(name, tone, rows, relief=None, layers=None, n=8, us=BOX, **kw):
    """A sleeve, cuff or glove on the forearm."""
    return limb(name, list(rows), FULL, n, us=us, vs=kw.pop("vs", len(rows)), tone=tone, rims=kw.pop("rims", "b"), back=True, thick=kw.pop("thick", 0.035), relief=relief or plain(), layers=layers, **kw)


def neck_band(tone, high=0.92, relief=None):
    return limb("NeckBand", [(0.72, 0.77, 0.575), (0.83, 0.715, 0.575), (high, 0.675, 0.545)], FULL, 2.7, us=17, vs=3, tone=tone, rims="t", back=True, thick=0.03, relief=relief or plain())


def trousers(tone):
    """Wide trousers gathered into a boot, with the approved knee plate."""
    cuisse, shin = LS.full_trousers(tone)
    return dict(Cuisse=cuisse, Greave=lambda m: shin(m) + knee_plate(m))


def booted(tone, boots, top, relief=None, plated=True):
    """Close hose in a riding boot, with the approved knee plate on a Light suit."""
    made = legs(tone, boots, top, relief)
    return dict(Cuisse=made["Cuisse"], Greave=(lambda m: made["Greave"](m) + knee_plate(m)) if plated else made["Greave"])


# ===================================================================================== Steel, light
def steel_light_torso(m):
    """The rider's long coat, shut down his right side with two rows of gilt buttons; a broad collar turned down over the shoulders."""
    line = lambda z: -0.58 + 0.05 * smooth(-0.6, 0.7, z)

    def lap(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        d = x - line(z)
        c.pipe = front * smooth(0.022, 0.015, np.abs(d))
        dart = np.where(front, np.abs(x - 0.92), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.54)))
        return 0.036 * front * smooth(-0.006, 0.006, d) + 0.012 * c.pipe + groove(dart, 0.014, 0.014) + 0.012 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [coat("Jack", m.cloth, 0.048, -1.22, relief=lap, layers=lambda c, h: [(c.pipe, m.rim)], rims="")]
    for z in (0.40, 0.18, -0.04, -0.26):
        parts += [disc(f"Button{z}{x}", at(line(z) + x, z, 0.088), (0, -1, 0), 0.050, [(1, -0.02), (0.8, 0.022), (0, 0.040)], m.rim, 8) for x in (0.10, 0.44)]
    trim, paint = edged(m.rim, 0.034, "bs")
    parts.append(limb("FallCollar", [(0.52, 0.955, 0.680), (0.68, 0.930, 0.665), (0.84, 0.800, 0.610), (0.93, 0.715, 0.570)], (14, 346), 4, us=[14, 31, 45, 62, 90, 118, 149, 180, 211, 242, 270, 298, 315, 329, 346], vs=4, tone=shade(m.cloth, 0.80), rims="blr", back=True, thick=0.04, low=lambda th: -0.12 * np.clip(1 - near(th, 0) / 45, 0, 1), sides=lambda v: 12 * v, relief=trim, layers=paint))
    parts.append(neck_band(shade(m.cloth, 0.62), 0.98))
    parts += [disc(f"BackButton{s}", at(s * 0.34, -0.60, 0.13, True), (0, 1, 0), 0.052, [(1, -0.02), (0.8, 0.022), (0, 0.040)], m.rim, 8) for s in (-1, 1)]
    return parts + hip_belt(m, dark(m, 0.8), -0.62) + heart(m) + back_plate(m, 0.03)


def steel_light_arm(m, left=False):
    """A plain sleeve; a gilt-edged strap buttoned over the shoulder."""
    trim, paint = edged(m.rim, 0.030)
    return [Y.sleeve(m.cloth), sleeve(m.cloth), L.shoulder("Head", m.cloth, 0.36, 0.010, relief=lambda c: plain(0.8)(c) + trim(c), layers=paint)] + shoulder_metal(m, left)


def steel_light_forearm(m):
    """A riding glove whose stiff cuff opens toward the elbow, over the sleeve."""
    trim, paint = edged(m.rim, 0.030, "t")
    cuff = lower("Gauntlet", dark(m, 0.9), [(-0.50, 0.545, 0.545), (-0.20, 0.578, 0.578), (0.16, 0.655, 0.655)], lambda c: plain()(c) + trim(c), paint, n=9, rims="bt", high=lambda th: 0.10 * np.clip(1 - near(th, 90) / 60, 0, 1))
    guard = CU.plate(m, "Guard", [(-0.36, 0.605, 0.605), (0.0, 0.665, 0.665), (0.24, 0.715, 0.715)], 90, 30, n=5, us=5, belly=0.02)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), cuff, guard]


# ===================================================================================== Iron
def nailed(m, wide=0.055, pitch=0.15, sides="s"):
    """Square nails along an edge between two sewn lines: (relief, layers)."""
    def nail(c):
        e = np.min([dict(b=c.eb, t=c.et, s=c.es)[k] for k in sides], axis=0)
        run = np.where(c.es <= np.minimum(c.eb, c.et), c.y, c.x) if "s" in sides else c.x
        c.edge = smooth(2 * wide + 0.006, 2 * wide - 0.006, e)
        return smooth(0.030, 0.020, np.maximum(np.abs(e - wide), np.abs((run / pitch) % 1 - 0.5) * pitch))
    return lambda c: 0.020 * nail(c) + 0.010 * c.edge, lambda c, h: [(nail(c), CU.bright(m))]


def iron_light_torso(m):
    """The smith at his forge: an apron of thick hide from the breast to the shins, nailed along its edge, its two straps crossed behind."""
    hide = shade(m.leather, 1.18)
    trim, paint = nailed(m, 0.060, 0.15, "ts")
    parts = [coat("Jack", m.cloth, 0.030, -1.22, relief=ruffled(21, 0.024), rims=""), coat("ShirtTail", m.cloth, 0.118, -1.24, -0.70, span=(58, 302), relief=ruffled(15, 0.024), rims="b"), neck_band(m.cloth, 0.90, lambda c: 0.012 * np.abs(np.sin(c.u * 50)))]
    parts.append(coat("Bib", hide, 0.074, -1.22, 0.60, span=(-56, 56), us=[-56, -45, -31, -15, 0, 15, 31, 45, 56], sides=lambda v: 9 * v ** 1.5, rims="tlr", relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint))
    parts += [strap(f"Brace{s}", (s * 0.60, 0.50), (s * 0.62, 0.80), 0.19, hide, 0.100) for s in (-1, 1)]
    parts += [limb(f"Over{s}", [(0.80, 0.10, 0.52), (0.90, 0.10, 0.40), (0.915, 0.10, 0.004)], FULL, 3, at=(s * 0.64, 0), us=7, vs=3, tone=hide, rims="") for s in (-1, 1)]
    parts += [strap(f"Cross{s}", (s * 0.62, 0.80), (-s * 0.62, -0.48), 0.19, hide, 0.060 + 0.030 * (s > 0), True) for s in (-1, 1)]
    parts += [disc("CrossRing", at(0, 0.16, 0.13, True), (0, 1, 0), 0.170, [(1, -0.03), (0.94, 0.030), (0.62, 0.030), (0.54, 0.0), (0, 0.0)], m.main, 8)]
    parts += [disc(f"Rivet{s}", at(s * 0.60, 0.55, 0.125), (0, -1, 0), 0.058, [(1, -0.02), (0.75, 0.034), (0, 0.050)], m.main, 4) for s in (-1, 1)]
    parts.append(girdle("BroadBelt", -0.74, 0.24, 0.100, dark(m, 0.72), relief=lambda c: 0.6 * CU.seams(c) + groove(np.abs(np.minimum(c.eb, c.et) - 0.04), 0.009, 0.008)))
    parts.append(disc("Buckle", at(-0.10, -0.62, 0.165), (0, -1, 0), 0.150, [(1, -0.02), (0.94, 0.036), (0.64, 0.036), (0.56, 0.0), (0, 0.0)], m.main, 4))
    return parts + [q for i, (x, turn) in enumerate(((-0.62, -8), (-0.98, -62))) for q in CU.pouch((x, -0.74 + 0.30 * i, -0.76), shade(m.leather, 0.85), m.rim, 0.15, turn)] + heart(m)


def dull(m):
    """Iron with a worn edge in place of a bright one."""
    return replace(m, main=replace(m.main, light="#8E8880", edge=0.30, rough=0.62), rim=replace(m.rim, light="#7E7870", edge=0.30, rough=0.62))


def iron_light_arm(m, left=False):
    """A full shirt sleeve that disappears into the forge glove, a cap of hide nailed over the shoulder."""
    hide = shade(m.leather, 1.18)
    trim, paint = nailed(m, 0.050, 0.17, "b")
    shirt = limb("Puff", [(-0.62, 0.590, 0.590), (-0.30, 0.625, 0.618), (0.20, 0.605, 0.600), (0.50, 0.575, 0.575)], FULL, 5, us=21, vs=5, tone=m.cloth, rims="b", back=True, thick=0.03, relief=ruffled(10, 0.034))
    return [Y.sleeve(m.cloth), shirt, L.shoulder("Cap", hide, 0.30, 0.018, relief=lambda c: 0.6 * CU.seams(c) + trim(c), layers=paint)] + shoulder_metal(dull(m), left)


def iron_light_forearm(m):
    """A forge glove to the elbow, held by two straps."""
    hide = shade(m.leather, 1.18)
    glove = lower("Gauntlet", hide, [(-0.50, 0.548, 0.548), (0.05, 0.572, 0.572), (0.32, 0.632, 0.632)], lambda c: 0.8 * CU.seams(c) + 0.014 * smooth(0.040, 0.030, c.et), n=10, rims="bt")
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), glove, *straps(dark(m, 0.7), (-0.32, 0.02), 0.578)] + metal(m, CU.dex_bracer, "Guard")


def chained(c, pitch=0.21):
    """A chain lying along a band, flat links and links on edge by turns; returns how much of the band is link."""
    x, y = (c.x / pitch) % 1 - 0.5, c.y - c.height / 2
    flat = np.abs(np.sqrt((x * pitch / 0.085) ** 2 + (y / 0.060) ** 2) - 1) * 0.060
    edge = np.maximum(np.abs(((c.x / pitch + 0.5) % 1 - 0.5) * pitch) - 0.060, np.abs(y) - 0.012)
    return np.maximum(smooth(0.024, 0.012, flat), smooth(0.012, 0.0, edge))


def iron_mystic_torso(m):
    """A straight tabard before and behind, nailed all along its edges, over a dark coat; an iron chain for a belt, its end hanging free."""
    under = shade(m.cloth, 0.46)

    def cut(c):
        x = np.abs(c.P[..., 0])
        c.tab = smooth(0.006, -0.006, x - 0.60)
        c.nail = smooth(0.030, 0.020, np.maximum(np.abs(x - 0.525), np.abs((c.P[..., 2] / 0.16) % 1 - 0.5) * 0.16))
        c.line = smooth(0.012, 0.006, np.abs(x - 0.450))
        return 0.045 * c.tab + 0.020 * c.nail - 0.006 * c.line + (1 - c.tab) * 0.020 * np.abs(np.sin(x * 26)) + c.tab * 0.014 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [coat("Jack", under, 0.036, -1.22, relief=cut, layers=lambda c, h: [(c.tab, m.cloth), (0.7 * c.line, shade(m.cloth, 0.5)), (c.nail, CU.bright(m))], rims="", us=[-180, -164, -149, -142, -118, -90, -62, -51, -47, -31, -15, 0, 15, 31, 47, 51, 62, 90, 118, 142, 149, 164, 180])]
    parts += [neck_band(m.cloth, 0.96), girdle("ChainBelt", -0.70, 0.19, 0.085, dark(m, 0.55), relief=lambda c: 0.036 * chained(c), layers=lambda c, h: [(chained(c), CU.bright(m))])]
    fall = [at(0.30, -0.62, 0.150), at(0.32, -0.86, 0.130), at(0.31, -1.18, 0.130)]
    parts += [roll("ChainEnd", fall, 0.032, CU.bright(m), us=9, sides=4, relief=lambda c: 0.022 * np.sin(c.y * 46)), disc("EndRing", at(0.31, -1.18, 0.135), (0, -1, 0), 0.085, [(1, -0.02), (0.94, 0.030), (0.60, 0.030), (0.52, 0.0), (0, 0.0)], CU.bright(m), 8)]
    return parts + seals(m, [(s * 0.80, z) for s in (-1, 1) for z in (0.42, 0.14, -0.14)], out=0.050) + metal(m, CU.arcane_torso, "GirdlePlate", "Clasp-1") + breast_sign(m)


def iron_mystic_arm(m):
    """A dark straight sleeve; the tabard's cloth lies over the shoulder in a square nailed cap."""
    trim, paint = nailed(m, 0.055, 0.17, "b")
    square = limb("Square", [(0.06, 0.655, 0.650), (0.40, 0.645, 0.640), (0.66, 0.612, 0.612), (0.755, 0.47, 0.47), (0.795, 0.004, 0.004)], FULL, 8, us=BOX, vs=5, tone=m.cloth, rims="b", back=True, thick=0.045, low=ARMPIT(0.30), relief=trim, layers=paint)
    under = shade(m.cloth, 0.46)
    return [Y.sleeve(under), sleeve(under, ruffled(12, 0.018)), square] + metal(dull(m), CU.arcane_pauldron, "Shoulder", "Gem")


def iron_mystic_forearm(m):
    """The sleeve ends in a straight nailed cuff as tall as a hand."""
    under = shade(m.cloth, 0.46)
    trim, paint = nailed(m, 0.055, 0.17, "t")
    cuff = lower("Tall", m.cloth, [(-0.34, 0.620, 0.620), (0.00, 0.640, 0.640), (0.22, 0.650, 0.650)], trim, paint, n=9, rims="bt", thick=0.045)
    return [*Y.under(under), Y.drum(A.ELBOW, under), cuff] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Cold Iron
def cold_light_torso(m):
    """A heavy coat of hide lined with fur, wrapped far over to his left hip and bound with a long woollen cloth; the fur stands out along the wrap and round the neck."""
    line = lambda z: -0.44 + 1.10 * np.clip((0.78 - z) / 1.35, 0, 1) ** 1.2
    hide = m.leather
    parts = [coat("Jack", hide, 0.046, -1.22, relief=lambda c: 0.022 * (c.P[..., 1] < 0) * smooth(0.01, -0.01, c.P[..., 0] - line(c.P[..., 2])) + 0.7 * CU.seams(c), rims="")]
    parts.append(roll("WrapFur", [at(line(z), z, 0.085) for z in np.linspace(0.74, -0.46, 8)], 0.095, LT.LC.FUR, us=13, sides=6, relief=LT.LC.SOFT["relief"], layers=LT.LC.SOFT["layers"]))
    parts.append(pelt("CollarFur", [(0.62, 0.90, 0.680), (0.74, 0.96, 0.760), (0.88, 0.90, 0.740), (0.98, 0.72, 0.610)], 2.8, us=21))
    parts += [girdle("Bound", -0.78, 0.38, 0.080, m.cloth, relief=folded_band(4, 0.032)), girdle("Belt", -0.64, 0.12, 0.125, dark(m, 0.62), relief=lambda c: 0.010 * smooth(0.028, 0.020, np.minimum(c.eb, c.et)))]
    parts.append(disc("Clasp", at(0.08, -0.58, 0.165), (0, -1, 0), 0.130, [(1, -0.03), (0.92, 0.030), (0.66, 0.030), (0.58, 0.0), (0, 0.0)], m.main, 6))
    return parts + [q for i, (x, turn) in enumerate(((-0.62, -8), (-0.98, -62))) for q in CU.pouch((x, -0.74 + 0.30 * i, -0.80), shade(m.leather, 0.7), m.rim, 0.15, turn)] + heart(m, 3) + back_plate(m, 0.03)


def cold_light_arm(m, left=False):
    """Thick hide sleeves bound above the elbow with wool."""
    bands = [limb(f"Bound{i}", [(z - 0.055, 0.580, 0.580), (z, 0.622, 0.622), (z + 0.055, 0.580, 0.580)], FULL, 8, us=BOX, vs=3, tone=m.cloth, rims="", relief=lambda c: 0.012 * np.abs(np.sin(c.u * 34 + c.v * 3))) for i, z in enumerate((-0.42, -0.30))]
    return [Y.sleeve(m.leather), sleeve(m.leather, lambda c: 0.8 * CU.seams(c), rows=((-0.61, 0.575, 0.575), (-0.10, 0.600, 0.596), (0.45, 0.580, 0.580)), n=8), *bands, L.shoulder("Pad", m.leather, 0.26, 0.014, relief=lambda c: 0.7 * CU.seams(c) + 0.014 * smooth(0.04, 0.03, c.eb))] + shoulder_metal(m, left)


def cold_light_forearm(m):
    """The fur lining is turned out at the wrist in one deep cuff."""
    fur = pelt("CuffFur", [(-0.50, 0.560, 0.560), (-0.43, 0.690, 0.685), (-0.26, 0.710, 0.705), (-0.16, 0.580, 0.580)], 5, us=BOX)
    hide = lower("Wrap", m.leather, [(-0.24, 0.560, 0.560), (0.40, 0.572, 0.572)], wound(0.17), n=10, rims="")
    return [*Y.under(m.leather), Y.drum(A.ELBOW, m.leather), hide, fur, CU.plate(m, "Guard", [(-0.16, 0.620, 0.620), (0.10, 0.625, 0.625), (0.38, 0.610, 0.610)], 90, 34, n=5, us=5, belly=0.03)]


def cold_boot(m):
    fur = pelt("BootFur", [(-0.06, 0.575, 0.590), (0.05, 0.655, 0.670), (0.17, 0.565, 0.580)], 9, us=BOX)
    return [Y.hose(shade(m.cloth, 0.62), True), Y.drum(A.KNEE, shade(m.cloth, 0.62)), *L.boot(dark(m, 0.8), 0.02, relief=wound(0.17, 0.016)), fur] + knee_plate(m)


def cold_mystic_torso(m):
    """A long bone-white coat under a mantle of deep fur that stands open over the breast; a slate cord bound five times round the waist."""
    slate = shade(LT.LC.WOOLEN, 0.80)

    def cut(c):
        x, front = np.abs(c.P[..., 0]), c.P[..., 1] < 0
        c.edge = front * smooth(0.020, 0.013, np.abs(x - 0.09)) * (c.P[..., 2] < -0.2)
        return groove(np.where(front, np.minimum(x, np.abs(x - 0.62)), np.minimum(x, np.abs(x - 0.52))), 0.014, 0.016) + 0.010 * c.edge + 0.020 * (noise(c.x, c.y, 2, 5) - 0.5)
    parts = [coat("Jack", m.cloth, 0.044, -1.22, relief=cut, layers=lambda c, h: [(c.edge, slate)], rims=""), neck_band(slate, 1.00)]
    rows = [(0.02, 1.06, 0.655), (0.10, 1.14, 0.755), (0.40, 1.12, 0.755), (0.66, 1.03, 0.720), (0.84, 0.86, 0.650), (0.93, 0.72, 0.560)]
    parts.append(pelt("Mantle", rows, 4.6, (34, 326), us=[34, 45, 62, 90, 118, 149, 180, 211, 242, 270, 298, 315, 326], rims="lr", back=True, thick=0.05, low=lambda th: -0.16 * np.clip(1 - near(th, 180) / 80, 0, 1), sides=lambda v: 12 * v))
    parts.append(girdle("Cords", -0.80, 0.36, 0.075, slate, relief=lambda c: 0.038 * np.abs(np.sin(c.v * math.pi * 5)) + 0.008 * np.sin(c.x * 60 + c.y * 40)))
    return parts + seals(m, [(s * x, -0.96) for s in (-1, 1) for x in (0.26, 0.52, 0.78)], out=0.055) + metal(m, CU.arcane_torso, "GirdlePlate") + breast_sign(m)


def cold_mystic_arm(m):
    """The fur goes on over the shoulder to the middle of the arm."""
    fur = pelt("ArmFur", [(-0.02, 0.600, 0.600), (0.07, 0.715, 0.705), (0.36, 0.705, 0.700), (0.62, 0.610, 0.610), (0.75, 0.44, 0.44), (0.820, 0.004, 0.004)], 5, us=BOX, low=ARMPIT(0.26))
    return [Y.sleeve(m.cloth), sleeve(m.cloth, ruffled(9, 0.026), rows=((-0.61, 0.605, 0.600), (-0.20, 0.580, 0.578), (0.20, 0.570, 0.570)), us=21, n=6), fur] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def cold_mystic_forearm(m):
    """A wide sleeve with a woven band of slate splinters at its mouth."""
    slate = shade(LT.LC.WOOLEN, 0.80)
    at_ = lambda c: smooth(0.206, 0.198, c.eb)
    teeth = lambda c: at_(c) * smooth(0.02, -0.01, np.abs((c.x / 0.15) % 1 - 0.5) * 0.15 - 0.075 * np.clip((c.eb - 0.02) / 0.16, 0, 1))
    bell = lower("Bell", m.cloth, [(-0.48, 0.800, 0.790), (-0.16, 0.725, 0.718), (0.16, 0.645, 0.640), (0.44, 0.580, 0.580)], lambda c: 0.028 * np.abs(np.sin(c.u * math.pi * 7)) * (1 - at_(c)) + 0.012 * at_(c), lambda c, h: [(at_(c), slate), (teeth(c), m.cloth)], n=5, us=25)
    return [*Y.under(slate), Y.drum(A.ELBOW, m.cloth), bell] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Adamantine
def blocks(m, spots, z, tall, half, out, name="Block"):
    """Square blocks of the metal set round the body at some angles."""
    return [CU.plate(m, f"{name}{i}", [(z, *girth(z, out)), (z + tall, *girth(z + tall, out))], t, half, "block", n=6, us=3, belly=0.0, thick=0.05) for i, t in enumerate(spots)]


def adamant_light_torso(m):
    """The miner's day: a thick sleeveless vest of hide with stitched pockets, an earth-brown shirt, a coil of rope on a belt as broad as two hands."""
    vest = shade(m.leather, 1.05)

    def sewn(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        def pocket(cx, cz, w, tall):
            d = np.maximum(np.abs(x - cx) - w, np.abs(z - cz) - tall)
            flap = np.maximum(np.abs(x - cx) - w - 0.02, np.abs(z - cz - tall + 0.06) - 0.085)
            return d, flap
        hold = [pocket(-0.50, 0.30, 0.22, 0.20), pocket(-0.52, -0.22, 0.27, 0.17), pocket(0.52, -0.27, 0.27, 0.14)]
        c.line = front * np.max([smooth(0.014, 0.008, np.abs(d + 0.025)) for d, f in hold] + [smooth(0.012, 0.006, np.abs(f + 0.018)) for d, f in hold], axis=0)
        up = front * np.max([0.020 * smooth(0.006, -0.006, d) + 0.018 * smooth(0.006, -0.006, f) for d, f in hold], axis=0)
        back = np.where(front, 9.0, np.minimum(np.abs(np.abs(x) - 0.42), np.abs(z - 0.52)))
        c.bind = np.maximum(smooth(0.052, 0.044, np.minimum(c.es, c.eb)), front * 0)
        return up + 0.006 * c.line + groove(back, 0.016, 0.018) + 0.014 * c.bind + 0.024 * (noise(c.x, c.y, 1.3, 8) - 0.5)
    parts = [coat("Jack", m.cloth, 0.030, -1.22, relief=ruffled(19, 0.020), rims=""), neck_band(m.cloth, 0.95, lambda c: 0.014 * np.abs(np.sin(c.u * 60)))]
    parts.append(coat("Vest", vest, 0.076, -0.92, 0.85, relief=sewn, layers=lambda c, h: [(0.6 * c.line, shade(vest, 1.9)), (c.bind, m.rim)], span=(5, 355), sides=lambda v: 24 * np.clip((v - 0.55) / 0.45, 0, 1) ** 1.2, rims="blr", thick=0.055))
    for i, z in enumerate((0.10, -0.14, -0.38)):  # pegs of adamantine through loops of hide
        parts += [roll(f"Loop{i}", [at(-0.17, z, 0.105), at(0, z, 0.135), at(0.17, z, 0.105)], 0.022, dark(m, 0.6), us=5, sides=4), disc(f"Peg{i}", at(0, z, 0.150), (0, -1, 0), 0.070, [(1, -0.03), (0.86, 0.034), (0, 0.040)], m.rim, 4)]
    parts.append(girdle("BroadBelt", -0.80, 0.30, 0.115, dark(m, 0.66), relief=lambda c: 0.6 * CU.seams(c) + groove(np.abs(np.minimum(c.eb, c.et) - 0.045), 0.010, 0.009)))
    parts += blocks(m, (-128, -86, -40, 0, 40, 128, 180), -0.77, 0.24, 13, 0.145)
    rope = replace(A.CORD, streak=0.0)
    p = np.array(at(0.97, -0.70, 0.20)) + (0.05, 0.42, 0)
    for i, (r, o) in enumerate(((0.26, 0.0), (0.29, 0.065), (0.25, 0.125))):
        parts.append(roll(f"Rope{i}", [(p[0] + o, p[1] + r * 0.72 * math.sin(t), p[2] - 0.12 + r * 1.15 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 13)], 0.042, rope, us=13, sides=5, relief=lambda c: 0.010 * np.sin(c.y * 60 + c.x * 24)))
    return parts + heart(m, 6) + back_plate(m, 0.06)


def adamant_light_arm(m, left=False):
    """The brown shirt with a padded square of hide sewn over the shoulder."""
    pad = limb("Pad", [(0.24, 0.640, 0.636), (0.40, 0.662, 0.656), (0.62, 0.622, 0.622), (0.745, 0.47, 0.47), (0.790, 0.004, 0.004)], FULL, 8, us=BOX, vs=5, tone=shade(m.leather, 1.05), rims="b", back=True, thick=0.05, low=ARMPIT(0.18), relief=lambda c: 0.026 * np.abs(np.sin(c.v * math.pi * 5)) * smooth(0.72, 0.60, c.v) + 0.012 * smooth(0.05, 0.04, c.eb), layers=lambda c, h: [(smooth(0.046, 0.038, c.eb), m.rim)])
    return [Y.sleeve(m.cloth), sleeve(m.cloth, ruffled(10, 0.030), rows=((-0.61, 0.592, 0.590), (-0.20, 0.612, 0.606), (0.45, 0.585, 0.585)), us=21, n=5), pad] + shoulder_metal(m, left)


def adamant_light_forearm(m):
    """The shirt bound close with hide straps under the square guard."""
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), lower("Straps", shade(m.leather, 1.05), [(-0.50, 0.550, 0.550), (0.16, 0.578, 0.578)], wound(0.20, 0.030), n=9, rims="bt"), limb("Gather", [(0.12, 0.560, 0.560), (0.26, 0.605, 0.600), (0.44, 0.560, 0.560)], FULL, 5, us=21, vs=3, tone=m.cloth, rims="", relief=ruffled(10, 0.030))] + metal(m, CU.dex_bracer, "Guard")


def maze(c, e, run, wide=0.17):
    """A border of square steps: e = studs from its outer edge, run = studs along it."""
    k = (run / 0.26) % 1
    step = np.where(k < 0.5, 0.055, wide - 0.040)
    rise = np.minimum(np.abs(k - 0.5), np.minimum(k, 1 - k)) * 0.26
    return np.maximum(smooth(0.016, 0.009, np.abs(e - step)), smooth(0.016, 0.009, rise) * (e > 0.055) * (e < wide - 0.040)) * (e < wide) * (e > 0)


def adamant_mystic_torso(m):
    """A stole as stiff as a door frame: it lies square over both shoulders round a square opening and hangs down in two broad bands, pinned with blocks of adamantine."""
    stole = shade(m.leather, 0.95)

    def cut(c):
        x, z = np.abs(c.P[..., 0]), c.P[..., 2]
        front = c.P[..., 1] < 0
        inner = np.where(z > 0.56, 9.0, np.maximum(0.40 - x, 0) * -1 + np.maximum(x - 0.40, 0))  # studs in from the opening's side
        band = np.where(front, (x > 0.40) & (x < 0.86), (z > 0.10) & (x < 0.99))
        c.st = band * 1.0
        e = np.where(front, x - 0.40, z - 0.10)
        run = np.where(front, z, c.P[..., 0])
        rim = np.where(front, np.minimum(np.abs(x - 0.42), np.abs(x - 0.84)), np.abs(z - 0.12))
        c.key = c.st * np.maximum(maze(c, np.where(front, x - 0.545, z - 0.20), run), smooth(0.014, 0.008, rim))
        return 0.050 * c.st + 0.012 * c.key + (1 - c.st) * 0.022 * np.abs(np.sin(x * 22)) + 0 * inner + 0 * e
    parts = [coat("Jack", m.cloth, 0.036, -1.22, relief=cut, layers=lambda c, h: [(c.st, stole), (c.key, m.rim)], rims="", us=[-180, -149, -118, -90, -62, -46, -36, -31, -15, 0, 15, 31, 36, 46, 62, 90, 118, 149, 180]), neck_band(m.cloth, 0.94)]
    lintel = limb("Lintel", [(0.50, 0.985, 0.635), (0.66, 0.975, 0.625), (0.80, 0.930, 0.575), (0.885, 0.72, 0.480)], FULL, 7, us=ROUND, vs=4, tone=stole, rims="b", back=True, thick=0.05, relief=lambda c: 0.014 * smooth(0.040, 0.032, c.eb), layers=lambda c, h: [(smooth(0.036, 0.028, c.eb), m.rim)])
    parts += [lintel, girdle("Belt", -0.70, 0.18, 0.095, dark(m, 0.6), relief=lambda c: 0.010 * smooth(0.030, 0.022, np.minimum(c.eb, c.et)))]
    for s in (-1, 1):  # the six seals are the clasps
        parts += [disc(f"Seal{s}{i}", at(s * 0.63, z, 0.115 if z < 0.4 else 0.120), (0, -1, 0), 0.150, [(1, -0.03), (0.90, 0.040), (0.55, 0.046), (0, 0.060)], CU.bright(m), 4) for i, z in enumerate((0.62, -0.26, -0.98))]
    return parts + metal(m, CU.arcane_torso, "GirdlePlate") + breast_sign(m)


def adamant_mystic_arm(m):
    """The stole goes on over the shoulder in one square slab, edged in green."""
    stole = shade(m.leather, 0.95)
    border = lambda c: np.maximum(maze(c, c.eb - 0.035, c.x), smooth(0.014, 0.008, np.abs(c.eb - 0.025))) * (c.v < 0.7)
    slab = limb("Slab", [(0.14, 0.690, 0.680), (0.46, 0.675, 0.668), (0.68, 0.620, 0.620), (0.765, 0.47, 0.47), (0.800, 0.004, 0.004)], FULL, 9, us=BOX, vs=5, tone=stole, rims="b", back=True, thick=0.05, low=ARMPIT(0.24), relief=lambda c: 0.012 * border(c), layers=lambda c, h: [(border(c), m.rim)])
    robe = sleeve(m.cloth, ruffled(8, 0.026), rows=((-0.62, 0.680, 0.670), (-0.10, 0.630, 0.624), (0.40, 0.590, 0.590)), us=21, n=6)
    return [Y.sleeve(m.cloth), robe, slab] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def adamant_mystic_forearm(m):
    """A straight wide sleeve cut off square, the steps going round its mouth."""
    stole = shade(m.leather, 0.95)
    at_ = lambda c: smooth(0.236, 0.228, c.eb)
    key = lambda c: np.maximum(maze(c, c.eb - 0.035, c.x), smooth(0.014, 0.008, np.abs(c.eb - 0.025)))
    wide = lower("Wide", m.cloth, [(-0.46, 0.780, 0.770), (-0.08, 0.715, 0.708), (0.42, 0.605, 0.605)], lambda c: 0.014 * at_(c) + 0.012 * key(c) + 0.022 * np.abs(np.sin(c.u * math.pi * 7)) * (1 - at_(c)), lambda c, h: [(at_(c), stole), (key(c), m.rim)], n=7, us=21)
    return [*Y.under(shade(m.cloth, 0.6), relief=wound(0.15)), Y.drum(A.ELBOW, m.cloth), wide] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Silver
NIGHT = shade(LT.Q.NIGHT, 1.05)


def silver_light_torso(m):
    """The night watchman's slim coat: close to the body, a thin silver seam from shoulder to waist on both sides, a chain across the breast to the half cape."""
    def cut(c):
        x, z, front = np.abs(c.P[..., 0]), c.P[..., 2], c.P[..., 1] < 0
        c.seam = np.where(front, smooth(0.014, 0.008, np.abs(x - 0.34 - 0.40 * smooth(-0.6, 0.8, z) ** 1.5)), smooth(0.014, 0.008, np.abs(x - 0.30 - 0.30 * smooth(-0.6, 0.8, z) ** 1.5)))
        mid = groove(x, 0.014, 0.020)
        return 0.010 * c.seam + mid + 0.010 * (noise(c.x, c.y, 1.5, 4) - 0.5)
    parts = [coat("Jack", NIGHT, 0.040, -1.22, relief=cut, layers=lambda c, h: [(c.seam, m.main)], rims=""), standing(NIGHT, m.main, 1.04, 16)]
    for i, z in enumerate((0.60, 0.42, 0.24, 0.06, -0.12, -0.30)):
        parts.append(disc(f"Button{i}", at(0, z, 0.050), (0, -1, 0), 0.046, [(1, -0.02), (0.8, 0.022), (0, 0.038)], m.main, 10))
    link = lambda c: 0.012 * np.abs(np.sin(c.y * 34))
    parts += [roll("Chain", [at(-0.74, 0.70, 0.075), at(-0.42, 0.40, 0.105), at(0.10, 0.24, 0.140), at(0.52, 0.42, 0.170), at(0.84, 0.72, 0.085)], 0.026, m.main, us=17, sides=5, relief=link), roll("ChainLow", [at(-0.74, 0.70, 0.075), at(-0.40, 0.20, 0.100), at(0.10, 0.02, 0.120), at(0.60, 0.26, 0.190), at(0.84, 0.72, 0.085)], 0.022, m.main, us=17, sides=5, relief=link)]
    parts.append(disc("Pin", at(-0.74, 0.70, 0.085), (-0.2, -1, 0.1), 0.095, [(1, -0.02), (0.9, 0.028), (0.55, 0.024), (0, 0.040)], m.main, 12))
    return parts + hip_belt(m, dark(m, 0.7), -0.60) + heart(m) + back_plate(m, 0.02)


def silver_light_arm(m, left=False):
    """A narrow sleeve; on the left the head of the half cape lies over the shoulder, sewn with stars."""
    close_ = [Y.sleeve(NIGHT), sleeve(NIGHT, rows=((-0.61, 0.552, 0.552), (0.45, 0.560, 0.560)), n=12)]
    if left:
        star = lambda c: LT.starmap(c, m.main, size=0.20)
        fold = L.shoulder("CapeHead", NIGHT, 0.26, 0.026, relief=lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 9)) * smooth(0.7, 0.2, c.v), layers=LT.flat_top(lambda c, h: [(star(c), m.main)]))
        return close_ + [fold] + shoulder_metal(m, True)
    trim, paint = edged(m.main, 0.030)
    return close_ + [L.shoulder("Head", NIGHT, 0.42, 0.0, relief=trim, layers=paint)] + shoulder_metal(m, False)


def silver_light_forearm(m):
    """A narrow sleeve, six small buttons up the back of the wrist, a silver line round its end."""
    trim, paint = edged(m.main, 0.030, "b")
    cuff = lower("Slim", NIGHT, [(-0.48, 0.560, 0.560), (0.00, 0.555, 0.555), (0.42, 0.560, 0.560)], lambda c: plain(0.6)(c) + trim(c), paint, n=11)
    return [*Y.under(NIGHT), Y.drum(A.ELBOW, NIGHT), cuff, *[disc(f"Button{i}", (0.24, 0.570, -0.38 + 0.12 * i), (0, 1, 0), 0.034, [(1, -0.02), (0.8, 0.020), (0, 0.032)], m.main, 6) for i in range(5)]] + metal(m, CU.dex_bracer, "Guard")


def heavens(c, x, z):
    """The chart round the great stone: rings a hand apart, twelve spokes, stars strewn between them, some joined into figures."""
    r, t = np.hypot(x, z - 0.18), np.arctan2(x, z - 0.18)
    ring = smooth(0.013, 0.007, np.abs((r / 0.33 + 0.18) % 1 - 0.5) * 0.33)
    spoke = 0.7 * smooth(0.009, 0.004, np.abs((t / (math.pi / 6)) % 1 - 0.5) * r * math.pi / 6) * (r > 0.55)
    i, j = np.floor(t / (math.pi / 11)), np.floor(r / 0.22)
    h = lambda k: (np.sin(i * 12.9898 + j * 78.233 + k * 37.7) * 43758.5453) % 1
    da = np.abs(t / (math.pi / 11) - i - 0.3 - 0.4 * h(1)) * r * math.pi / 11
    dr = np.abs(r / 0.22 - j - 0.3 - 0.4 * h(2)) * 0.22
    star = smooth(1.0, 0.6, (da ** 0.5 + dr ** 0.5) / (0.034 + 0.040 * h(3)) ** 0.5) * (h(4) > 0.30)
    return np.maximum.reduce([0.75 * ring, spoke, star])


def silver_mystic_torso(m):
    """The star reader's round cape, cut as one circle to the elbows: the whole sky is drawn on it in silver, ring by ring round the great stone."""
    gown = shade(NIGHT, 1.55)
    edge = lambda c: smooth(0.060, 0.052, c.eb)
    rows = [(-0.34, 1.10, 0.740), (0.00, 1.09, 0.730), (0.36, 1.06, 0.705), (0.62, 1.02, 0.665), (0.80, 0.93, 0.590), (0.89, 0.70, 0.480)]
    cape = limb("Cape", rows, FULL, 5.4, us=[-180, -164, -149, -134, -118, -90, -62, -46, -31, -15, 0, 15, 31, 46, 62, 90, 118, 134, 149, 164, 180], vs=6, tone=NIGHT, rims="b", back=True, thick=0.035, low=lambda th: -0.12 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 70, 0, 1), relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(0.5, 0.1, c.v) + 0.012 * edge(c), layers=lambda c, h: [(heavens(c, c.P[..., 0], c.P[..., 2]), m.main), (edge(c), m.main)])
    parts = [coat("Jack", gown, 0.034, -1.22, relief=ruffled(17, 0.026), rims=""), cape, standing(NIGHT, m.main, 1.06, 26, 0.04)]
    parts.append(girdle("Girdle", -0.72, 0.16, 0.060, NIGHT, relief=folded_band(2, 0.020)))
    return parts + seals(m, [(s * x, -0.93 + 0.04 * (x > 0.5)) for s in (-1, 1) for x in (0.24, 0.48, 0.72)], out=0.055) + metal(m, CU.arcane_torso, "GirdlePlate") + [q for q in breast_sign(m) for _ in [q.moves.append(lambda p: p + np.array([0, -0.055, 0]))]]


def silver_mystic_arm(m):
    """The circle goes on over the arm; its rings are the same rings."""
    edge = lambda c: smooth(0.060, 0.052, c.eb)
    drape = limb("CapeArm", [(-0.40, 0.750, 0.760), (-0.05, 0.715, 0.715), (0.36, 0.660, 0.660), (0.62, 0.600, 0.600), (0.755, 0.46, 0.46), (0.805, 0.004, 0.004)], FULL, 5.5, us=21, vs=6, tone=NIGHT, rims="b", back=True, thick=0.03, low=ARMPIT(0.40), relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 8)) * smooth(0.6, 0.1, c.v) + 0.012 * edge(c), layers=lambda c, h: [(heavens(c, np.hypot(c.P[..., 0] + 1.5, 0.8 * c.P[..., 1]), c.P[..., 2]), m.main), (edge(c), m.main)])
    gown = shade(NIGHT, 1.55)
    return [Y.sleeve(gown), sleeve(gown, ruffled(9, 0.022), rows=((-0.61, 0.590, 0.588), (0.20, 0.565, 0.565)), us=21, n=6), drape] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def silver_mystic_forearm(m):
    """The gown's sleeve hangs full and is drawn in at the silver cuff."""
    gown = shade(NIGHT, 1.55)
    full = limb("Puff", [(-0.36, 0.560, 0.560), (-0.24, 0.680, 0.672), (0.04, 0.685, 0.678), (0.30, 0.625, 0.620), (0.46, 0.575, 0.575)], FULL, 5, us=25, vs=6, tone=gown, rims="", relief=ruffled(11, 0.040))
    return [*Y.under(gown), Y.drum(A.ELBOW, gown), full] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Gold
AMBER = shade(replace(A.WOOL, base="#A8772A", light="#E0B868", dark="#4E3410", streak=0.0, mottle=0.08), 1.0)


def pleat(count, deep=0.026):
    """Sharp ironed pleats."""
    return lambda c: deep * ((c.u * count) % 1)


def gold_light_torso(m):
    """The temple runner: a plain ivory tunic, a broad pleated amber sash from his right shoulder to the left hip and round the back."""
    line = lambda z: -0.52 + 1.22 * np.clip((0.80 - z) / 1.45, 0, 1)

    def cut(c):
        back = c.P[..., 1] > 0
        d = (c.P[..., 0] - line(c.P[..., 2])) * 0.76
        c.sash = smooth(0.250, 0.242, np.abs(d))
        c.edge = smooth(0.022, 0.015, np.abs(np.abs(d) - 0.222))
        return 0.046 * c.sash + 0.022 * c.sash * ((d / 0.074) % 1) + 0.012 * c.edge + (1 - c.sash) * 0.018 * np.abs(np.sin(c.P[..., 0] * 17)) + 0 * back
    parts = [coat("Jack", m.cloth, 0.036, -1.22, relief=cut, layers=lambda c, h: [(c.sash, AMBER), (c.edge, N.GO)], rims="", us=[-180, -164, -149, -134, -118, -90, -62, -46, -31, -15, 0, 15, 31, 46, 62, 90, 118, 134, 149, 164, 180]), neck_band(m.cloth, 0.88, lambda c: 0.012 * np.abs(np.sin(c.u * 60)))]
    parts.append(girdle("Belt", -0.72, 0.20, 0.080, N.GO, relief=lambda c: 0.014 * np.abs(np.sin(c.x * 24))))
    p = at(0.62, -0.50, 0.17)
    parts.append(disc("HipKnot", p, (0.3, -1, 0), 0.165, [(1, -0.06), (0.78, 0.05), (0.35, 0.085), (0, 0.07)], AMBER, 12, relief=lambda c: 0.014 * np.sin(c.u * 25 + c.v * 5)))
    return parts + [q for i, (x, turn) in enumerate(((-0.62, -8), (-0.96, -62))) for q in CU.pouch((x, -0.70 + 0.30 * i, -0.76), shade(m.leather, 0.85), m.rim, 0.15, turn)] + heart(m) + back_plate(m, 0.05)


def gold_light_arm(m, left=False):
    """A short pleated sleeve over linen, a gold ring round the arm."""
    trim, paint = edged(N.GO, 0.036)
    short = limb("Short", [(-0.10, 0.700, 0.690), (0.24, 0.650, 0.645), (0.62, 0.590, 0.590), (0.745, 0.47, 0.47), (0.785, 0.004, 0.004)], FULL, 6, us=21, vs=5, tone=m.cloth, rims="b", back=True, thick=0.03, low=ARMPIT(0.22), relief=lambda c: pleat(22, 0.030)(c) * smooth(0.7, 0.5, c.v) + trim(c), layers=paint)
    ring = limb("ArmRing", [(-0.42, 0.565, 0.565), (-0.33, 0.598, 0.598), (-0.24, 0.565, 0.565)], FULL, 12, us=BOX, vs=3, tone=N.GO, rims="bt", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.x * 26)))
    return [Y.sleeve(m.cloth), sleeve(m.cloth, wound(0.17, 0.020), rows=((-0.61, 0.545, 0.545), (0.20, 0.555, 0.555)), n=13), short, ring] + shoulder_metal(m, left)


def gold_light_forearm(m):
    """Linen wound to the wrist, closed by a gold band, the approved guard on top."""
    band = limb("Band", [(-0.50, 0.560, 0.560), (-0.44, 0.585, 0.585), (-0.38, 0.560, 0.560)], FULL, 12, us=BOX, vs=3, tone=N.GO, rims="", relief=lambda c: 0.012 * np.abs(np.sin(c.x * 30)))
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), lower("Wound", m.cloth, [(-0.44, 0.552, 0.552), (0.40, 0.562, 0.562)], wound(0.15, 0.024), n=11, rims=""), band] + metal(m, CU.dex_bracer, "Guard")


def gold_mystic_torso(m):
    """The high priest: ivory in fine pleats from throat to floor under a collar as broad as the shoulders, five rows of gold beads and black metal."""
    parts = [coat("Jack", m.cloth, 0.034, -1.22, relief=pleat(40, 0.026), rims=""), neck_band(m.cloth, 0.90)]

    def rows(c):
        k = c.v * 6
        c.odd = np.floor(k) % 2 == 1
        bead = np.clip(1 - np.abs((c.x / 0.095) % 1 - 0.5) * 2, 0, 1) ** 0.5
        return 0.022 * np.sqrt(np.clip(1 - (np.abs(k % 1 - 0.5) * 2) ** 2, 0, 1)) * np.where(c.odd, 1.0, 0.45 + 0.55 * bead)
    black = lambda c, h: [(smooth(0.05, 0.10, 0.5 - np.abs(c.v * 6 % 1 - 0.5)) * c.odd, N.UNDER)]
    parts.append(limb("BroadCollar", [(0.24, 1.055, 0.665), (0.48, 1.045, 0.660), (0.66, 1.015, 0.645), (0.80, 0.93, 0.585), (0.90, 0.70, 0.490)], FULL, 5.4, us=[-180, -164, -149, -134, -118, -90, -62, -46, -31, -15, 0, 15, 31, 46, 62, 90, 118, 134, 149, 164, 180], vs=5, tone=N.GO, rims="b", back=True, thick=0.05, low=lambda th: -0.12 * np.clip(1 - np.minimum(near(th, 0), near(th, 180)) / 60, 0, 1), relief=rows, layers=black))
    parts += [girdle("Girdle", -0.72, 0.22, 0.062, AMBER, relief=folded_band(3, 0.022))]
    for s in (-1, 1):  # the seals hang from the collar's edge like drops
        parts += [disc(f"Seal{s}{i}", at(s * x, z, 0.050), (0, -1, 0), 0.090, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], N.GO, 12) for i, (x, z) in enumerate(((0.52, 0.02), (0.72, 0.06), (0.91, 0.12)))]
    return parts + metal(m, CU.arcane_torso, "GirdlePlate", "Clasp") + breast_sign(m)


def gold_mystic_arm(m):
    """A pleated sleeve, narrow at the shoulder and opening to the elbow."""
    trim, paint = edged(N.GO, 0.034)
    fan = limb("Fan", [(-0.60, 0.720, 0.710), (-0.15, 0.660, 0.655), (0.36, 0.610, 0.607), (0.63, 0.588, 0.588), (0.745, 0.47, 0.47), (0.785, 0.004, 0.004)], FULL, 6, us=25, vs=6, tone=m.cloth, rims="b", back=True, thick=0.03, low=ARMPIT(0.14), relief=lambda c: pleat(28, 0.034)(c) * smooth(0.85, 0.65, c.v) + trim(c), layers=paint)
    return [Y.sleeve(m.cloth), fan] + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def gold_mystic_forearm(m):
    """The pleats go on and open like a trumpet over the hand."""
    edge = lambda c: smooth(0.086, 0.078, c.eb)
    trumpet = lower("Trumpet", m.cloth, [(-0.46, 0.880, 0.865), (-0.22, 0.770, 0.760), (0.10, 0.665, 0.660), (0.44, 0.585, 0.585)], lambda c: pleat(30, 0.038)(c) * (1 - edge(c)) + 0.014 * edge(c) * (1 + np.abs(np.sin(c.x * 30))), lambda c, h: [(edge(c), N.GO)], n=5, us=27, low=lambda th: -0.12 * np.clip(1 - near(th, 180) / 80, 0, 1))
    return [*Y.under(m.cloth, relief=wound(0.14)), Y.drum(A.ELBOW, m.cloth), trumpet] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Obsidian
ASH = replace(A.CHAR, base="#858189", light="#C4C0C8", dark="#3A363E", streak=0.0)
SOOT_CLOTH = replace(A.CHAR, base="#38353C", light="#77727E", dark="#141218", streak=0.0)


def bound(m, pitch=0.23, slope=0.36, side=1):
    """Broad straps of cloth and hide wound slanting over one another: (relief, layers)."""
    def k(c):
        return (c.y + side * slope * c.P[..., 0]) / pitch
    lap = lambda c: smooth(0.12, 0.0, k(c) % 1) + smooth(0.94, 1.0, k(c) % 1)
    turn = lambda c: np.floor(k(c)) % 4
    return lambda c: 0.038 * (k(c) % 1) + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5), lambda c, h: [((turn(c) == 1) * 0.9, m.leather), ((turn(c) == 3) * 0.9, ASH), (0.6 * lap(c), A.SOOT)]


def torn(name, rows, count, deep, tone, n=4.6, wild=0.65, first=0.0, **kw):
    """A layer of cloth with a torn hem, worn dark along its edge."""
    fray = lambda c, h: [(0.8 * smooth(0.034, 0.0, c.eb), A.SOOT), (0.55 * smooth(0.012, 0.006, np.abs(c.eb - 0.095)), shade(tone, 1.7))]
    return LT.tier(name, rows, count, deep, tone, n, wild=wild, first=first, layers=fray, relief=lambda c: (0.030 * np.abs(np.sin(c.u * math.pi * count * 0.8 + c.v * 2)) + 0.012 * (noise(c.x, c.y, 2, 5) - 0.5)) * smooth(0.97, 0.8, c.v), **kw)


def obsidian_light_torso(m):
    """The walker of the glass desert: straps wound from hip to breast, two more crossed over them, and a torn scarf thrown round the neck."""
    relief, layers = bound(m)
    parts = [coat("Jack", m.cloth, 0.044, -1.22, relief=relief, layers=layers, rims="")]
    parts += [strap("SlingA", (-0.70, 0.74), (0.60, -0.50), 0.22, m.leather, 0.105), strap("SlingABack", (-0.70, 0.74), (0.60, -0.50), 0.22, m.leather, 0.085, True), strap("SlingBBack", (0.70, 0.74), (-0.60, -0.50), 0.22, m.leather, 0.115, True)]
    # the scarf: two loose turns, and its torn fall over the breast
    fold = lambda c: 0.050 * np.abs(np.sin(c.v * 5 + c.u * 9 + 1.2 * noise(c.x, c.y, 1.2, 3)))
    parts.append(torn("ScarfFall", [(0.36, 0.86, 0.720), (0.54, 0.90, 0.730), (0.74, 0.84, 0.690), (0.88, 0.70, 0.580)], 7, 0.34, SOOT_CLOTH, 3.2, first=1.7, span=(-88, 88), rims="blr"))
    parts.append(limb("Scarf", [(0.60, 0.84, 0.690), (0.70, 0.94, 0.775), (0.86, 0.90, 0.750), (0.96, 0.74, 0.620), (0.95, 0.60, 0.50)], FULL, 3, us=19, vs=5, tone=ASH, rims="", low=lambda th: 0.07 * np.sin(np.radians(np.asarray(th) + 40)), relief=fold))
    parts.append(disc("ScarfKnot", (0.56, -0.66, 0.70), (0.6, -1, 0.1), 0.170, [(1, -0.06), (0.78, 0.05), (0.35, 0.09), (0, 0.075)], ASH, 11, relief=lambda c: 0.018 * np.sin(c.u * 19 + c.v * 9)))
    # the approved heart plate, a little lower than on the old coat: the scarf lies above it
    low = heart(m)
    for part in low:
        part.moves.append(lambda p: p + np.array([0, -0.03, -0.20]))
    return parts + hip_belt(m, dark(m, 0.7), -0.70) + low + back_plate(m, 0.09)


def obsidian_light_arm(m, left=False):
    """The straps go on down the arm, with one loose end."""
    relief, layers = bound(m, 0.22, 0.36, -1 if left else 1)
    parts = [Y.sleeve(m.cloth), sleeve(m.cloth, relief, layers, rows=((-0.61, 0.560, 0.560), (0.0, 0.575, 0.575), (0.45, 0.570, 0.570)), n=9), L.shoulder("Head", SOOT_CLOTH, 0.40, 0.006, relief=lambda c: 0.024 * np.abs(np.sin(c.v * math.pi * 3)) * smooth(0.7, 0.55, c.v))]
    parts.append(shard("LooseEnd", (0.40, 0.585, -0.16), (0.56, 0.70, -0.66), 0.17, ASH, (0.4, 1, 0), thick=0.02, us=3, vs=(0, 0.5, 1), rims="lr", back=True))
    return parts + shoulder_metal(m, left)


def obsidian_light_forearm(m):
    relief, layers = bound(m, 0.20, 0.30)
    wrap = lower("Wound", m.cloth, [(-0.50, 0.548, 0.548), (0.0, 0.565, 0.565), (0.42, 0.570, 0.570)], relief, layers, n=9)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), wrap] + metal(m, CU.dex_bracer, "Guard")


def obsidian_mystic_torso(m):
    """Four layers of torn cloth lying over each other like slates, from black at the bottom to ash at the neck."""
    parts = [coat("Jack", SOOT_CLOTH, 0.034, -1.22, relief=ruffled(15, 0.030), rims="")]
    tones = (SOOT_CLOTH, m.cloth, shade(m.cloth, 0.78), ASH)
    for i, (z, top, tone) in enumerate(((-0.38, 0.10, tones[0]), (-0.08, 0.40, tones[1]), (0.24, 0.70, tones[2]), (0.54, 0.90, tones[3]))):
        o = 0.012 * i
        rows = [(z, 1.075, 0.660 + o), ((z + top) / 2, 1.050 + o, 0.625 + o)] + ([(top, 1.02, 0.600 + o)] if i < 2 else [(0.70, 0.985 + o, 0.610 + o), (0.82, 0.90, 0.570)] if i == 2 else [(0.80, 0.93, 0.610), (0.93, 0.68, 0.500)])
        parts.append(torn(f"Rag{i}", rows, 12 - i, 0.32, tone, 5, first=3.1 * i))
    parts += [neck_band(SOOT_CLOTH, 1.00), girdle("Cord", -0.76, 0.22, 0.060, A.CORD, relief=lambda c: 0.026 * np.abs(np.sin(c.v * math.pi * 3)) + 0.008 * np.sin(c.x * 60 + c.y * 40))]
    return parts + seals(m, [(s * x, z) for s in (-1, 1) for x, z in ((0.30, -0.94), (0.56, -1.04), (0.80, -0.90))], out=0.055) + metal(m, CU.arcane_torso, "GirdlePlate") + [q for q in breast_sign(m) for _ in [q.moves.append(lambda p: p + np.array([0, -0.030, 0]))]]


def obsidian_mystic_arm(m):
    """Three torn layers down the arm."""
    parts = [Y.sleeve(SOOT_CLOTH), sleeve(SOOT_CLOTH, ruffled(9, 0.026), rows=((-0.61, 0.590, 0.588), (0.10, 0.570, 0.570)), us=21, n=6)]
    for i, (z, tone) in enumerate(((-0.30, m.cloth), (0.02, shade(m.cloth, 0.78)), (0.32, ASH))):
        o = 0.020 * i
        closed = [(0.72, 0.600, 0.600), (0.805, 0.44, 0.44), (0.835, 0.004, 0.004)] if i == 2 else [(z + 0.44, 0.585 + o, 0.585 + o)]  # only the last layer lies over the shoulder's top
        parts.append(torn(f"Rag{i}", [(z, 0.670 + o, 0.670 + o), (z + 0.28, 0.612 + o, 0.612 + o), *closed], 9 - i, 0.30, tone, 6, first=2.0 + i))
    return parts + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def obsidian_mystic_forearm(m):
    """Two torn sleeves, one out of the other, over a wound wrist."""
    outer = torn("Outer", [(-0.06, 0.745, 0.740), (0.18, 0.660, 0.655), (0.46, 0.580, 0.580)], 9, 0.34, m.cloth, 5, first=1.3)
    inner = torn("Inner", [(-0.30, 0.690, 0.685), (0.00, 0.640, 0.635), (0.24, 0.580, 0.580)], 8, 0.26, SOOT_CLOTH, 5, first=4.4)
    return [*Y.under(SOOT_CLOTH, relief=wound(0.13)), Y.drum(A.ELBOW, m.cloth), inner, outer] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== Mithral
def leafscale(tones, wide=0.25, tall=0.21, z0=0.0):
    """Small pointed leaves sewn on in rows, each over the one below: (relief, layers)."""
    def scale(c):
        x, y = c.x, c.height - c.y + z0  # y runs down from the top
        best = [np.full_like(x, -1.0) for _ in range(4)]
        r = np.floor(y / tall)
        for step in (-1, 0):  # the row above hangs over this one
            row = r + step
            q = x / wide + 0.5 * (row % 2)
            u = (q % 1 - 0.5) * 2
            t = (y - row * tall) / (tall * 1.75)
            half = np.clip(1 - np.clip((t - 0.38) / 0.62, 0, 1) ** 1.5, 0, 1)
            on = (t >= 0) & (np.abs(u) < half) & (best[0] < 0)
            for k, value in enumerate((t, half - np.abs(u), np.abs(u), (np.floor(q) * 3 + row * 5) % 7)):
                best[k] = np.where(on, value, best[k])
        t, rim, u, kind = best
        gap = t < 0
        c.dark = np.where(gap, 1.0, smooth(0.16, 0.0, rim))
        c.rib = np.where(gap, 0.0, np.maximum(smooth(0.13, 0.05, u), 0.6 * smooth(0.12, 0.04, np.abs(((t * 4 - u * 0.9) % 1) - 0.5))) * (t < 0.92))
        c.kind = np.where(gap, 0, kind)
        return np.where(gap, 0.0, 0.012 + 0.030 * np.clip(t, 0, 1) + 0.014 * np.clip(rim, 0, 1)) - 0.006 * c.rib
    return scale, lambda c, h: [((c.kind > 4) * 0.8, tones[1]), ((c.kind == 1) * 0.8, tones[2]), (0.65 * c.rib, shade(tones[1], 1.35)), (0.75 * c.dark, shade(tones[0], 0.42))]


def _greens(m):
    return shade(m.leather, 1.30), shade(LT.MOSS, 0.82), shade(m.cloth, 0.80)


def mithral_light_torso(m):
    """A jerkin of small stiff leaves, sewn on row over row like scales; pale sleeves, a woven belt."""
    tones = _greens(m)
    relief, layers = leafscale(tones)
    parts = [coat("Jack", tones[0], 0.050, -1.22, relief=relief, layers=layers, rims=""), standing(tones[0], m.rim, 1.00, 24, 0.02, 0.10)]
    parts.append(girdle("Belt", -0.70, 0.17, 0.090, dark(m, 0.8), relief=lambda c: 0.014 * np.abs(np.sin(c.x * 20 + 3 * np.sin(c.y * 40)))))
    parts.append(disc("Buckle", at(0, -0.615, 0.135), (0, -1, 0), 0.115, [(1, -0.02), (0.94, 0.032), (0.62, 0.032), (0.54, 0.0), (0, 0.0)], m.rim, 8))
    for i in range(3):  # three leaves of the coat itself lie loose over the right shoulder
        parts.append(shard(f"ShoulderLeaf{i}", at(-0.86 + 0.20 * i, 0.78, 0.070), at(-0.80 + 0.17 * i, 0.30 - 0.05 * (i == 1), 0.120), 0.27, tones[1 + i % 2], (0, -1, 0.1), thick=0.03, belly=0.35, us=3, vs=(0, 0.4, 0.75, 1), rims="btlr", back=True))
    return parts + [q for i, (x, turn) in enumerate(((-0.62, -8), (-0.96, -62))) for q in CU.pouch((x, -0.72 + 0.30 * i, -0.76), shade(m.leather, 0.85), m.rim, 0.15, turn)] + heart(m) + back_plate(m, 0.035)


def mithral_light_arm(m, left=False):
    """A pale full sleeve under two rows of leaves."""
    tones = _greens(m)
    parts = [Y.sleeve(m.cloth), sleeve(m.cloth, ruffled(10, 0.032), rows=((-0.61, 0.580, 0.578), (-0.25, 0.615, 0.610), (0.40, 0.585, 0.585)), us=21, n=5)]
    for i, (z, tone) in enumerate(((0.16, tones[1]), (0.38, tones[0]))):
        o = 0.022 * i
        rows = [(z, 0.650 + o, 0.645 + o), (0.54, 0.605 + o, 0.605 + o)] + ([(0.665, 0.555, 0.555), (0.755, 0.40, 0.40), (0.795, 0.004, 0.004)] if i else [])
        parts.append(LT.leafy(f"Leaves{i}", rows, 9, 0.24, tone, n=4.4, vein=shade(tone, 1.7)))
    return parts + shoulder_metal(m, left)


def mithral_light_forearm(m):
    """The same small leaves close round the forearm."""
    tones = _greens(m)
    relief, layers = leafscale(tones, 0.22, 0.17)
    return [*Y.under(m.cloth), Y.drum(A.ELBOW, m.cloth), lower("Scales", tones[0], [(-0.50, 0.552, 0.552), (0.0, 0.568, 0.568), (0.26, 0.590, 0.590)], relief, layers, n=9, rims="bt"), limb("Gather", [(0.22, 0.565, 0.565), (0.34, 0.600, 0.596), (0.46, 0.565, 0.565)], FULL, 5, us=21, vs=3, tone=m.cloth, rims="", relief=ruffled(10, 0.028))] + metal(m, CU.dex_bracer, "Guard")


def mithral_mystic_torso(m):
    """A plain sage robe with one vine down the front; round the shoulders lies the top of the cloak, two rows of great leaves, closed under the throat by the stone."""
    robe = m.cloth

    def vines(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        c.vine = np.zeros_like(x)
        for s in (-1, 1):
            c.vine = np.maximum(c.vine, smooth(0.015, 0.008, np.abs(x - s * (0.60 + 0.10 * np.sin(z * 8)))))
            for k in range(8):
                cz = -1.10 + 0.17 * k
                cx, side = s * (0.60 + 0.10 * math.sin(cz * 8)), (k % 2 * 2 - 1)
                u, v = (x - cx) * side, z - cz - 0.4 * (x - cx) * side
                c.vine = np.maximum(c.vine, smooth(0.010, 0.0, np.abs(v) - 0.036 * np.sqrt(np.clip(1 - ((u - 0.075) / 0.070) ** 2, 0, 1))) * (np.abs(u - 0.075) < 0.070))
        c.vine = c.vine * front * (z < 0.25)
        return 0.012 * c.vine + (1 - c.vine) * 0.022 * np.abs(np.sin(c.u * math.pi * 15))
    parts = [coat("Jack", robe, 0.036, -1.22, relief=vines, layers=lambda c, h: [(c.vine, m.rim)], rims=""), neck_band(shade(robe, 0.7), 0.98)]
    tones = (shade(LT.MOSS, 0.74), shade(LT.MOSS, 1.0))
    parts.append(LT.leafy("Row0", [(0.20, 1.070, 0.680), (0.42, 1.045, 0.650), (0.64, 1.01, 0.625), (0.78, 0.94, 0.580)], 14, 0.34, tones[0], n=5, vein=shade(LT.MOSS, 1.5)))
    parts.append(LT.leafy("Row1", [(0.52, 1.045, 0.665), (0.68, 1.00, 0.645), (0.82, 0.88, 0.585), (0.93, 0.69, 0.500)], 12, 0.30, tones[1], n=4.6, first=1.0, vein=shade(LT.MOSS, 1.6)))
    parts.append(girdle("Girdle", -0.72, 0.18, 0.058, shade(LT.MOSS, 0.74), relief=lambda c: 0.018 * np.sin(c.x * 16 + 6 * c.y)))
    return parts + seals(m, [(s * x, z) for s in (-1, 1) for x, z in ((0.24, -0.34), (0.24, -0.92), (0.50, -0.92))], out=0.050) + metal(m, CU.arcane_torso, "GirdlePlate", "Clasp") + breast_sign(m)


def mithral_mystic_arm(m):
    """The cloak lies over the arm to the elbow: long leaves, open in front over the robe's sleeve."""
    parts = [Y.sleeve(m.cloth), sleeve(m.cloth, ruffled(9, 0.026), rows=((-0.61, 0.620, 0.615), (0.10, 0.580, 0.580)), us=21, n=6)]
    for i, (z, tone) in enumerate(((-0.24, shade(LT.MOSS, 0.74)), (0.14, shade(LT.MOSS, 1.0)))):
        o = 0.024 * i
        parts.append(LT.leafy(f"Row{i}", ([(z, 0.700 + o, 0.700 + o), (z + 0.30, 0.640 + o, 0.640 + o)] + ([(0.680, 0.605, 0.605), (0.785, 0.45, 0.45), (0.825, 0.004, 0.004)] if i else [(0.36, 0.605, 0.605)])), 8, 0.36, tone, vein=shade(LT.MOSS, 1.5)))
    return parts + metal(m, CU.arcane_pauldron, "Shoulder", "Gem")


def mithral_mystic_forearm(m):
    """A soft wide sleeve, its mouth cut into leaves."""
    bell = LT.leafy("LeafMouth", [(-0.34, 0.810, 0.800), (-0.10, 0.720, 0.712), (0.18, 0.640, 0.636), (0.44, 0.582, 0.582)], 10, 0.24, m.cloth, n=5, vein=shade(m.cloth, 0.62))
    return [*Y.under(shade(m.cloth, 0.62), relief=wound(0.15)), Y.drum(A.ELBOW, m.cloth), bell] + metal(m, CU.arcane_bracer, "Cuff")


# ===================================================================================== the suits
def sided(build):
    """A shoulder whose left one is another."""
    return dict(Pauldron=build, PauldronL=lambda m: build(m, True))


SUITS_TWO = {
    ("Steel", "Dex"): dict(Torso=steel_light_torso, **sided(steel_light_arm), Bracer=steel_light_forearm, **booted(lambda m: shade(m.cloth, 0.62), lambda m: dark(m, 0.85), 0.24)),
    ("Iron", "Dex"): dict(Torso=iron_light_torso, **sided(iron_light_arm), Bracer=iron_light_forearm, **trousers(lambda m: shade(m.leather, 0.80))),
    ("Iron", "Arcane"): dict(Torso=iron_mystic_torso, Pauldron=iron_mystic_arm, Bracer=iron_mystic_forearm),
    ("ColdIron", "Dex"): dict(Torso=cold_light_torso, **sided(cold_light_arm), Bracer=cold_light_forearm, Cuisse=lambda m: [Y.hose(shade(m.cloth, 0.62))], Greave=cold_boot),
    ("ColdIron", "Arcane"): dict(Torso=cold_mystic_torso, Pauldron=cold_mystic_arm, Bracer=cold_mystic_forearm),
    ("Adamantine", "Dex"): dict(Torso=adamant_light_torso, **sided(adamant_light_arm), Bracer=adamant_light_forearm, **trousers(lambda m: shade(m.cloth, 0.62))),
    ("Adamantine", "Arcane"): dict(Torso=adamant_mystic_torso, Pauldron=adamant_mystic_arm, Bracer=adamant_mystic_forearm),
    ("Silver", "Dex"): dict(Torso=silver_light_torso, **sided(silver_light_arm), Bracer=silver_light_forearm, **booted(lambda m: shade(NIGHT, 0.80), lambda m: dark(m, 0.62), 0.26)),
    ("Silver", "Arcane"): dict(Torso=silver_mystic_torso, Pauldron=silver_mystic_arm, Bracer=silver_mystic_forearm),
    ("Gold", "Dex"): dict(Torso=gold_light_torso, **sided(gold_light_arm), Bracer=gold_light_forearm, **booted(lambda m: m.cloth, lambda m: dark(m, 0.9), -0.12, wound(0.17, 0.022))),
    ("Gold", "Arcane"): dict(Torso=gold_mystic_torso, Pauldron=gold_mystic_arm, Bracer=gold_mystic_forearm),
    ("Obsidian", "Dex"): dict(Torso=obsidian_light_torso, **sided(obsidian_light_arm), Bracer=obsidian_light_forearm, **booted(lambda m: m.cloth, lambda m: dark(m, 0.9), -0.14, wound(0.18, 0.028))),
    ("Obsidian", "Arcane"): dict(Torso=obsidian_mystic_torso, Pauldron=obsidian_mystic_arm, Bracer=obsidian_mystic_forearm),
    ("Mithral", "Dex"): dict(Torso=mithral_light_torso, **sided(mithral_light_arm), Bracer=mithral_light_forearm, **booted(lambda m: shade(m.leather, 1.0), lambda m: dark(m, 0.8), 0.10)),
    ("Mithral", "Arcane"): dict(Torso=mithral_mystic_torso, Pauldron=mithral_mystic_arm, Bracer=mithral_mystic_forearm),
}
