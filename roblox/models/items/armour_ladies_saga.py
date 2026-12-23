"""The legends, the female versions, third part: Nail-Warden, Odin-Unit, Coachman, the Unnamed King, the Shed Scale.

Purpose: as armour_ladies_legend.py; the stories stay, the cuts are her own.
Nail-Warden = a giant's iron coat folded small, bolted and belted, with an enormous collar; two great nails hold up her hair.
Odin-Unit = hardly any cloth: smooth pale plates over a ribbed body, porcelain cut like a bob, one bronze shoulder that is not its own.
Coachman = a long driving coat under three stacked capes, a tall hat worn on one side, and nobody in the dark beneath it.
Unnamed King = an open silver robe over leaf plate, a train of leaves; two branches close over her head round the plate the name was cut from.
Shed Scale = a dragon's cast skin as a coat, short in front; the ridge of its spine runs down her back into a long tail.
Dependencies: armour_legend.py (tones and motifs), armour_ladies_legend.py, armour_ladies_myth.py and armour_ladies_hunt.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_head_fit
import armour_ladies_hunt as L
import armour_ladies_road as R
import armour_lady_helms as W
import armour_legend as G
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_ladies_legend import arm_plate, body, cap, forearm, rad, shin, shoes
from armour_ladies_myth import drawn_in, out_at, rim_of
from armour_ladies_realms import to_cheeks
from armour_regalia import runes
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG


def tilted(parts, degrees, axis="y", about=(0, 0, 0.3), by=(0, 0, 0)):
    return K.shifted(K.turned(parts, degrees, axis, about), by)


# ===================================================================================== Nail-Warden
IRON, EDGE, HEAT, HIDE = G.NA_IRON, G.NA_EDGE, G.NA_HEAT, G.NAILS.leather
FELT = replace(G.NAILS.cloth, base="#6B5540")


def forged(c, sides="bt"):
    return 0.012 * (noise(c.x, c.y, 3, 7) - 0.5) + 0.010 * (noise(c.x, c.y, 7, 3) - 0.5) + border(c, 0.040, 0.016, 0.012, sides)[0]


BRIGHT = lambda c, h: [(0.75 * rim_of(c, 0.036), EDGE)]


def spike(name, head, tip, r=0.075, wide=0.150):
    """One of the mountain's nails: a square shank running out to a point under a flat struck head."""
    a, b = np.array(head, float), np.array(tip, float)
    d = (b - a) / np.linalg.norm(b - a)
    return [roll(name, [tuple(a), tuple(a + (b - a) * 0.5), tuple(b)], lambda u: r * (1.15 - np.asarray(u) ** 1.6 * 1.10), EDGE, us=[0, 0.25, 0.5, 0.75, 0.92, 1], sides=4, relief=lambda c: 0.006 * noise(c.x, c.y, 9, 3)),
            disc(name + "Head", tuple(a), tuple(-d), wide, [(1, -0.06), (0.98, 0.030), (0.62, 0.060), (0, 0.065)], EDGE, 4, up=(0.3, 1, 0.2), back=True, relief=lambda c: 0.008 * noise(c.x, c.y, 9, 3))]


def nail_helm():
    """A bolted iron band low on the brow with plates over the ears to listen through; two of the great nails are driven crosswise through her knot of hair and hold it."""
    band = limb("Band", [(0.225, 0.785, 0.727), (0.330, 0.812, 0.754), (0.440, 0.785, 0.728)], FULL, 2.6, us=[-180, -150, -118, -90, -62, -36, -12, 12, 36, 62, 90, 118, 150, 180], vs=3, tone=IRON, at=SNUG, rims="bt", back=True, thick=0.055, low=Y.nape(0.08), high=Y.nape(0.02), relief=forged, layers=BRIGHT)
    parts = [band]
    for t in (-48, -24, 24, 48, 150, -150):
        parts.append(G.nail(f"Rivet{t}", tuple(W.skin(t, 0.33 - (0.05 if abs(t) > 90 else 0), 0.062)), out_at(t), 0.060))
    parts.append(K.panel("Brow", tuple(W.skin(0, 0.33, 0.075)), [(-0.115, 0.115, 0.0), (0.0, 0.135, 0.0), (0.155, 0.105, 0.03)], EDGE, us=3, bow=0.02, rims="btlr", back=True, thick=0.05, relief=lambda c: forged(c, "btlr") - 0.016 * runes(c, 0.045, 0.15, 2), layers=lambda c, h: [(runes(c, 0.045, 0.15, 2), HEAT)]))
    for s in (-1, 1):  # listening plates: square dishes with a grille
        at = W.skin(s * 84, 0.06, 0.075)
        grille = lambda c: smooth(0.24, 0.14, np.abs(((c.u * 8) % 1) - 0.5)) * smooth(0.72, 0.66, 1 - c.v) * smooth(0.10, 0.18, 1 - c.v)
        parts.append(disc(f"Listen{s}", tuple(at), (s, -0.15, 0), 0.225, [(1, -0.05), (0.97, 0.045), (0.80, 0.055), (0.70, 0.025), (0, 0.015)], IRON, 8, back=True, relief=lambda c, g=grille: -0.020 * g(c), layers=lambda c, h, g=grille: [(g(c), A.BLACK), (smooth(0.80, 0.90, 1 - c.v), EDGE)]))
        parts.append(limb(f"Cheek{s}", [(-0.42, 0.770, 0.730), (-0.20, 0.795, 0.745), (0.02, 0.795, 0.740)], tuple(sorted((s * 64, s * 104))), 2.6, us=5, vs=3, tone=IRON, at=SNUG, rims="blr", back=True, thick=0.05, sides=lambda v: 8 * (1 - v), relief=lambda c: forged(c, "blr"), layers=lambda c, h: [(0.75 * rim_of(c, 0.036, "blr"), EDGE)]))
    parts = drawn_in(parts, 0.060)
    # an iron hoop on the crown, held by two straps, stands round her knot of hair; both nails go through hoop and knot
    for s in (-1, 1):
        way = [(s * 0.700, 0.13, 0.36), (s * 0.640, 0.14, 0.52), (s * 0.510, 0.16, 0.680), (s * 0.330, 0.17, 0.800)]
        parts.append(K.ribbon(f"Strap{s}", [tuple(k) for k in way], 0.120, IRON, across=(0, s, 0), us=6, vs=3, bow=0.0, rims="btlr", back=True, thick=0.035, relief=lambda c: 0.012 * rim_of(c, 0.022, "bt")))
    parts.append(limb("Hoop", [(0.745, 0.345, 0.345), (0.850, 0.360, 0.360), (0.945, 0.345, 0.345)], FULL, 2.0, us=17, vs=3, tone=IRON, at=(0, 0.17), rims="bt", back=True, thick=0.045, relief=lambda c: forged(c, "bt"), layers=BRIGHT))
    knot = np.array((0, 0.17, 0.930))
    parts += spike("NailA", tuple(knot + (-0.78, -0.05, 0.42)), tuple(knot + (0.66, 0.04, -0.29)))
    parts += spike("NailB", tuple(knot + (0.78, 0.05, 0.46)), tuple(knot + (-0.66, 0.14, -0.25)))
    return parts


def nail_torso():
    """The coat's breast: iron plates lapped and nailed down on one side, two broad belts to hold a giant's width, a collar close round the neck, up to the chin."""
    parts = [Y.bodice(FELT), Y.neck(FELT, 0.84)]

    def lapped(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        lap = front * smooth(-0.206, -0.194, x)
        seam = np.where(front, np.minimum(np.abs(x + 0.20), np.abs(x - 0.52)), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.56)))
        return forged(c, "bt") + 0.040 * lap + groove(np.where(np.abs(x + 0.20) < 0.05, 9, seam), 0.018, 0.016) + groove(np.abs(z - 0.16 - 0.04 * front), 0.016, 0.014)
    parts.append(L.fitted("Plate", IRON, 0.060, -0.60, 0.80, relief=lapped, layers=BRIGHT))
    for i, z in enumerate((0.52, 0.30, 0.06, -0.16)):
        parts.append(G.nail(f"Nail{i}", body(-0.11, z, 0.115), (-0.1, -1, 0), 0.062))
    # the collar
    wall = lambda th: 0.10 * smooth(110, 40, near(th, 180))
    parts.append(limb("Collar", [(0.60, 0.880, 0.640), (0.78, 0.740, 0.670), (0.92, 0.680, 0.665), (1.04, 0.695, 0.690)], (32, 328), 3.4, us=[32, 48, 66, 90, 112, 135, 158, 180, 202, 225, 248, 270, 294, 312, 328], vs=5, tone=IRON, rims="btlr", back=True, thick=0.065, high=wall,
                      relief=lambda c: forged(c, "btlr") + groove(np.abs(np.abs(c.u - 0.5) - 0.17) * c.width, 0.018, 0.016), layers=lambda c, h: [(0.75 * rim_of(c, 0.040, "btlr"), EDGE)]))
    parts.append(limb("CollarFelt", [(0.78, 0.690, 0.625), (0.92, 0.638, 0.625), (1.01, 0.650, 0.645)], (36, 324), 3.4, us=15, vs=3, tone=FELT, rims="", back=True, thick=0.02, relief=lambda c: 0.018 * np.abs(np.sin(c.y * 24))))
    for s in (-1, 1):
        parts.append(G.nail(f"CollarNail{s}", (s * 0.465, -0.545, 0.90), (s * 0.7, -1, 0), 0.062))
    for i, (z, tilt) in enumerate(((-0.36, 0.03), (-0.62, -0.02))):
        parts.append(Y.ring(f"Belt{i}", z, 0.185, 0.095, HIDE, lip=0.0, rims="bt", back=True, thick=0.05, relief=R.sewn, layers=R.SEWN))
        parts.append(K.panel(f"Buckle{i}", (0.16 * (1 - 2 * i), body(0.16, z + 0.09, 0.150)[1], z + 0.092), [(-0.105, 0.115, 0.0), (0.105, 0.115, 0.0)], EDGE, us=2, bow=0.0, rims="btlr", back=True, thick=0.045, vs=2, relief=lambda c: -0.030 * smooth(0.035, 0.045, c.e)))
    fork = [roll(f"Fork{s}", [(0.70 + s * 0.055, -0.74, -1.12), (0.70 + s * 0.055, -0.74, -0.88), (0.70 + s * 0.025, -0.74, -0.80), (0.70, -0.74, -0.76)], 0.026, EDGE, us=6, sides=5) for s in (-1, 1)] + [roll("ForkStem", [(0.70, -0.74, -0.78), (0.70, -0.71, -0.56)], 0.030, EDGE, us=2, sides=5)]
    return parts + fork + [Y.yoke(FELT)]


def nail_pauldron():
    """The coat's great shoulder folded back on itself and nailed there."""
    fold = arm_plate("Fold", IRON, [(-0.10, 0.700, 0.690), (0.08, 0.735, 0.720), (0.30, 0.690, 0.680)], lambda c: forged(c, "btlr"), lambda c, h: [(0.75 * rim_of(c, 0.036, "btlr"), EDGE)], None, 86)
    return [Y.sleeve(FELT, relief=lambda c: 0.022 * np.abs(np.sin(c.y * 21))), fold, limb("Block", [(0.20, 0.665, 0.655), (0.46, 0.680, 0.670), (0.66, 0.645, 0.640), (0.775, 0.50, 0.50), (0.800, 0.004, 0.004)], FULL, 6, us=A.BOX, vs=6, tone=IRON, rims="b", back=True, thick=0.05, low=L.CLEAR, relief=lambda c: forged(c, "b"), layers=lambda c, h: [(0.75 * rim_of(c, 0.036, "b"), EDGE)]),
            *[G.nail(f"Nail{i}", (0.735, y, 0.09), (1, 0, 0.1), 0.065) for i, y in enumerate((-0.30, 0.0, 0.30))], G.nail("Top", (0.34, 0, 0.800), (0.15, 0, 1), 0.120)]


def nail_bracer():
    word = lambda c: runes(c, 0.24, 0.17, 4) * (np.minimum(c.eb, c.et) > 0.05)
    return [*Y.under(FELT), Y.drum(A.ELBOW, FELT), forearm(IRON, lambda c: forged(c) - 0.018 * word(c), lambda c, h: [(0.75 * rim_of(c, 0.036), EDGE), (word(c), HEAT)], 0.06, rows=((-0.46, 0.575, 0.575), (-0.14, 0.600, 0.600), (0.12, 0.620, 0.622))), G.nail("Nail", (0.605, 0, -0.32), (1, 0, 0), 0.070)]


def nail_cuisse():
    return [Y.hose(FELT, relief=lambda c: 0.018 * np.abs(np.sin(c.y * 21)) ** 0.7), limb("Plate", [(-0.16, 0.575, 0.585), (0.36, 0.565, 0.580)], (52, 128), 12, us=7, vs=3, tone=IRON, rims="btlr", back=True, thick=0.045, relief=lambda c: forged(c, "btlr"), layers=lambda c, h: [(0.75 * rim_of(c, 0.034, "btlr"), EDGE)])]


def nail_greave():
    toe = limb("Knee", [(0.10, 0.600, 0.640), (0.30, 0.610, 0.670), (0.48, 0.590, 0.630)], (-42, 42), 8, us=[-42, -20, 20, 42], vs=3, tone=EDGE, rims="btlr", back=True, thick=0.05, relief=lambda c: forged(c, "btlr"))
    return [Y.hose(FELT, True), Y.drum(A.KNEE, FELT), shin(IRON, forged, BRIGHT, 0.0), toe, G.nail("KneeNail", (0, -0.700, 0.30), (0, -1, 0), 0.075)]


# ===================================================================================== Odin-Unit
PALE, SEAM, GRAPH, SUIT = G.OD_WHITE, G.OD_SEAM, G.OD_GRAPH, G.UNIT.cloth
mended = G.mended


def shell_of(seed=0, wide=0.015, sides="btlr", cracks=True):
    ink = lambda c: np.maximum(mended(c, seed, 0.013) if cracks else 0 * c.x, rim_of(c, wide, sides))
    return dict(relief=lambda c: 0.012 * smooth(0.0, 0.05, c.e) - 0.008 * ink(c), layers=lambda c, h: [(ink(c), SEAM)])


def unit_helm():
    """Porcelain in the shape of hair: parted clean, a fringe on the brow, one long carved braid down her back that broke and was mended with gold; two flat vanes like folded raven's wings."""
    part = lambda c: smooth(0.016, 0.006, np.abs(c.P[..., 0] - 0.16 - 0.03 * np.sin(c.P[..., 1] * 9))) * (c.P[..., 2] > 0.36)
    ink = lambda c: np.maximum.reduce([part(c), mended(c, 2, 0.012) * (c.P[..., 1] > -0.2), smooth(0.022, 0.014, c.eb)])
    lock = lambda c: (0.034 * np.abs(np.sin((c.u * 13 + (0.55 + 2.6 * smooth(0.16, 0.36, np.abs(c.u - 0.5))) * (c.v - 0.3) * np.sign(c.u - 0.53)) * math.pi)) ** 0.7 + 0.010 * np.abs(np.sin((c.u * 39 + 1.6 * c.v) * math.pi))) * smooth(0.97, 0.55, c.v)  # combed strands, falling away from the parting
    rows = [(-0.62, 0.800, 0.770), (-0.40, 0.880, 0.835), (0.02, 0.835, 0.780), (0.36, 0.800, 0.730), (0.60, 0.715, 0.665), (0.755, 0.500, 0.480), (0.815, 0.240, 0.235), (0.825, 0.004, 0.004)]
    cut = lambda th: 0.885 * smooth(58, 50, near(th, 0)) - 0.055 * smooth(6, 46, np.asarray(th)) * smooth(56, 46, near(th, 0)) + 0.16 * np.exp(-((np.asarray(th) - 13) / 8.0) ** 2) + 0.52 * smooth(84, 172, near(th, 0))
    bob = limb("Bob", rows, FULL, 2.5, us=[-180, -160, -140, -120, -100, -84, -70, -58, -50, -36, -18, 0, 8, 13, 18, 26, 36, 50, 58, 70, 84, 100, 120, 140, 160, 180], vs=[0, 0.14, 0.30, 0.48, 0.64, 0.78, 0.88, 0.95, 1], tone=PALE, at=SNUG, rims="b", back=True, thick=0.05, low=cut, relief=lambda c: lock(c) - 0.008 * ink(c), layers=lambda c, h: [(ink(c), SEAM)])

    def to_cheek(q):  # fringe and front locks lie on forehead and cheeks
        a = np.arctan2(q[..., 0], -q[..., 1])
        k = (smooth(92, 60, np.degrees(np.abs(a))) * smooth(0.62, 0.36, q[..., 2]))[..., None]
        q = q * (1 - k) + np.stack([0.655 * np.sin(a), -0.655 * np.cos(a), q[..., 2]], -1) * k
        split = 0.075 * np.exp(-((q[..., 0] - 0.16) / 0.055) ** 2) * smooth(0.42, 0.62, q[..., 2]) * smooth(0.45, 0.15, q[..., 1])  # the parting is a real valley
        return q - np.stack([0 * split, 0 * split, split], -1)
    bob.moves.append(to_cheek)

    def gathered(q):  # the hair behind is drawn together into the gold ring
        k = smooth(0.30, 0.86, q[..., 1]) * smooth(0.50, 0.02, q[..., 2])
        return np.stack([q[..., 0] * (1 - 0.66 * k), q[..., 1] + 0.055 * k, q[..., 2]], -1)
    bob.moves.append(gathered)
    inner = limb("Inner", [(-0.56, 0.700, 0.670), (-0.10, 0.790, 0.735), (0.24, 0.760, 0.700)], (88, 272), 2.4, us=13, vs=4, tone=GRAPH, at=SNUG, rims="", back=True, thick=0.02, low=lambda th: 0.50 * smooth(84, 172, near(th, 0)), relief=lambda c: 0.012 * np.abs(np.sin(c.y * 38)))
    inner.moves.append(lambda q: gathered(q) - np.stack([0 * q[..., 0], 0.03 * smooth(0.3, 0.8, q[..., 1]), 0 * q[..., 0]], -1))
    parts = [bob, inner]
    # one long braid, carved in three strands, broken once and mended with gold
    n = 4.5
    fine = lambda c: 0.010 * np.abs(np.sin(c.u * math.pi * 6))
    f = np.linspace(0, 1, 37)
    thick = lambda u: 0.118 * (1.0 - 0.42 * np.asarray(u)) * smooth(-0.03, 0.05, u)
    for k in range(3):
        turn = 2 * math.pi * (n * f + k / 3)
        size = 1 - 0.42 * f
        way = np.stack([0.135 * size * np.sin(turn), 0.900 + 0.10 * smooth(0, 0.3, f) + 0.055 * size * np.sin(2 * turn), 0.06 - 1.62 * f], -1)
        parts.append(roll(f"Braid{k}", [tuple(q) for q in way], thick, PALE, us=37, sides=6, relief=fine, layers=lambda c, h: [(smooth(0.020, 0.012, np.abs(c.v - 0.56 - 0.012 * np.sin(c.u * 12))), SEAM)]))
    for i, (z, r, tall) in enumerate(((0.02, 0.250, 0.13), (-1.52, 0.150, 0.13))):  # gold clasps at both ends
        parts.append(limb(f"Clasp{i}", [(z - tall / 2, r * 0.94, r * 0.80), (z, r, r * 0.86), (z + tall / 2, r * 0.94, r * 0.80)], FULL, 2.2, us=13, vs=3, tone=SEAM, at=(0, 0.905 + 0.095 * i), rims="bt", back=True, thick=0.035, relief=lambda c: border(c, 0.024, 0.012, 0.010, "bt")[0]))
    parts.append(shard("Tuft", (0, 1.00, -1.55), (0.02, 1.02, -1.86), 0.20, PALE, (0, 1, 0), thick=0.06, belly=0.35, us=3, rims="btlr", back=True, relief=lambda c: 0.012 * np.abs(np.sin(c.u * 14))))
    for s in (-1, 1):
        at = W.skin(s * 90, 0.12, 0.115)
        parts.append(disc(f"Hub{s}", tuple(at), (s, 0, 0), 0.125, [(1, -0.07), (0.96, 0.030), (0.74, 0.034), (0.66, 0.018), (0, 0.030)], GRAPH, 16, back=True, layers=lambda c, h: [(smooth(0.03, 0.02, np.abs(1 - c.v - 0.70)), SEAM)]))
        for i, (dy, dz, w) in enumerate(((0.62, 0.62, 0.20), (0.74, 0.40, 0.19), (0.76, 0.18, 0.17))):
            parts.append(shard(f"Vane{s}{i}", tuple(at + (s * 0.035, 0.02, 0.02 - 0.03 * i)), tuple(at + (s * (0.07 + 0.02 * i), dy, dz)), w, PALE if i != 1 else GRAPH, (s, 0, 0.1), thick=0.030, belly=0.55, us=3, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), SEAM)]))
    return parts + [disc("Eye", tuple(W.skin(-9, 0.420, 0.040)), (-0.12, -1, 0.2), 0.050, [(1, 0.0), (0.75, 0.025), (0, 0.036)], A.GEM, 12), disc("EyeRim", tuple(W.skin(-9, 0.420, 0.032)), (-0.12, -1, 0.2), 0.072, [(1, -0.01), (0.9, 0.02), (0.7, 0.018), (0, 0.0)], SEAM, 14)]


def unit_torso():
    """Nothing that could fold: a breastplate, a cinched ribbed waist with three rings, plates over the hips, gold where it was broken."""
    ribbed = lambda c: 0.012 * np.abs(np.sin(c.y * 38))
    parts = [Y.bodice(SUIT, relief=ribbed), Y.neck(SUIT, 0.90), L.fitted("Suit", SUIT, 0.026, -0.66, 0.80, relief=ribbed)]
    s0 = shell_of(5, 0.016, "bt")
    parts.append(L.fitted("Breast", PALE, 0.062, 0.02, 0.78, rims="bt", low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 46, 0, 1) - 0.12 * np.clip(1 - near(th, 180) / 46, 0, 1) + 0.10 * np.clip(1 - np.abs(near(th, 0) - 90) / 30, 0, 1), relief=lambda c: s0["relief"](c) + groove(np.abs(c.P[..., 0]) + 9 * (c.P[..., 1] > 0), 0.009, 0.010), layers=s0["layers"]))
    for i, z in enumerate((-0.26, -0.42)):
        t = shell_of(0, 0.013, "bt", False)
        parts.append(Y.ring(f"Waist{i}", z, 0.115, 0.050, PALE, lip=0.0, rims="bt", back=True, thick=0.035, low=lambda th: -0.05 * np.clip(1 - near(th, 0) / 46, 0, 1), high=lambda th: -0.05 * np.clip(1 - near(th, 0) / 46, 0, 1), **t))
    for k, (t, half, foot) in enumerate(((0, 30, -1.02), (64, 30, -1.10), (-64, 30, -1.10), (128, 30, -1.06), (-128, 30, -1.06), (180, 20, -1.10))):
        h = shell_of(k, 0.015, "btlr", k in (1, 4))
        parts.append(limb(f"Hip{k}", [(foot, Y.girth(-0.98, 1, 0.120), Y.girth(-0.98, 2, 0.120)), (-0.80, Y.girth(-0.80, 1, 0.090), Y.girth(-0.80, 2, 0.090)), (-0.54, Y.girth(-0.54, 1, 0.066), Y.girth(-0.54, 2, 0.066))], (t - half, t + half), 6, us=7, vs=4, tone=PALE, rims="btlr", back=True, thick=0.045, sides=lambda v, half=half: half * 0.34 * (1 - v) ** 1.8, **h))
    seal = body(0, 0.34, 0.110)
    parts.append(disc("Seal", seal, (0, -1, 0.05), 0.175, [(1, -0.02), (0.97, 0.022), (0, 0.036)], PALE, 24, relief=lambda c: 0.018 * G.unit_seal(c, 0.215), layers=lambda c, h: [(np.maximum(G.unit_seal(c, 0.215), smooth(0.020, 0.012, c.eb)), SEAM)]))
    parts.append(limb("NeckRing", [(0.80, 0.620, 0.545), (0.88, 0.600, 0.545), (0.95, 0.605, 0.560)], FULL, 2.6, us=17, vs=3, tone=PALE, rims="bt", back=True, thick=0.035, **shell_of(0, 0.013, "bt", False)))
    return parts + [Y.yoke(SUIT, relief=ribbed)]


def unit_arm(left=False):
    ribbed = lambda c: 0.012 * np.abs(np.sin(c.y * 38))
    a, b = shell_of(3, 0.016, "b"), shell_of(1, 0.015, "btlr", False)
    parts = [Y.sleeve(SUIT, relief=ribbed), arm_plate("Plate", PALE, [(-0.34, 0.575, 0.572), (-0.10, 0.592, 0.588), (0.14, 0.588, 0.584)], b["relief"], b["layers"], None, 78)]
    if not left:
        return parts + [cap(PALE, a["relief"], a["layers"], 0.26, 0.030)]
    split = lambda c: smooth(0.022, 0.012, np.abs(c.x - 0.10 - 0.16 * (c.y - 0.4) - 0.05 * np.sin(c.y * 13))) * smooth(0.0, 0.03, c.e)

    def beat(c):
        dents = -0.026 * smooth(0.12, 0.0, np.hypot(c.x + 0.30, c.y - 0.36)) - 0.020 * smooth(0.09, 0.0, np.hypot(c.x - 0.42, c.y - 0.52))
        return A.beaten(c, 6) + dents + border(c, 0.050, 0.026, 0.014)[0] + 0.010 * split(c)
    studs = [disc(f"Stud{i}", (0.700 * math.sin(rad(t)), -0.690 * math.cos(rad(t)), -0.01), out_at(t), 0.040, [(1, -0.01), (0.8, 0.025), (0, 0.036)], G.TROPHY_RIM, 7) for i, t in enumerate((30, 60, 90, 120, 150))]
    return parts + [cap(PALE, a["relief"], a["layers"], 0.30, 0.0, "Under"), limb("Trophy", [(-0.08, 0.720, 0.705), (0.24, 0.735, 0.720), (0.52, 0.700, 0.690), (0.675, 0.660, 0.655), (0.775, 0.49, 0.49), (0.850, 0.27, 0.27)], (0, 180), 4.6, us=13, vs=6, tone=G.TROPHY, rims="btlr", back=True, thick=0.055, relief=beat, layers=lambda c, h: [(rim_of(c, 0.050, "btlr"), G.TROPHY_RIM), (split(c), SEAM)]), *studs]


def unit_bracer():
    s = shell_of(7, 0.016, "bt")
    return [*Y.under(SUIT, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 38))), Y.drum(A.ELBOW, SUIT), forearm(PALE, s["relief"], s["layers"], 0.24)]


def unit_glove():
    s = shell_of(0, 0.015, "btlr", False)
    return [Y.glove(GRAPH), Y.wrist(GRAPH), limb("Back", [(-0.13, 0.545, 0.545), (0.15, 0.545, 0.545)], (52, 128), 14, us=7, vs=3, tone=PALE, rims="btlr", back=True, thick=0.035, **s)]


def unit_cuisse():
    s = shell_of(4, 0.016, "btlr")
    return [Y.hose(SUIT, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 38))), limb("Plate", [(-0.36, 0.560, 0.568), (0.0, 0.575, 0.590), (0.40, 0.560, 0.575)], (-56, 108), 11, us=11, vs=4, tone=PALE, rims="btlr", back=True, thick=0.04, low=lambda th: 0.10 * smooth(30, 90, np.asarray(th)), sides=lambda v: 7 * abs(2 * v - 1) ** 2, **s)]


def unit_greave():
    s, k = shell_of(9, 0.016, "bt"), shell_of(0, 0.015, "btlr", False)
    return [Y.hose(SUIT, True, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 38))), Y.drum(A.KNEE, SUIT), shin(PALE, s["relief"], s["layers"], 0.0), limb("Knee", [(0.16, 0.590, 0.620), (0.34, 0.605, 0.655), (0.52, 0.580, 0.615)], (-50, 50), 7, us=9, vs=4, tone=PALE, rims="btlr", back=True, thick=0.04, sides=lambda v: 13 * abs(2 * v - 1) ** 2, **k)]


# ===================================================================================== the Coachman
COACH_GREEN, JET, COIN, STRAW = G.CO_GREEN, G.CO_BLACK, G.CO_COIN, G.COAT.lining
DARK = K.Tone("#020203", "#050506", "#000000", rough=1.0, metal=0.0, streak=0, mottle=0.05, edge=0.1)


def coach_helm():
    """A tall driver's hat worn on one side, coins round its band and one long black feather; under it only the dark."""
    felt = lambda c: 0.020 * (noise(c.x, c.y, 1.4, 6) - 0.5)
    parts = [limb("Crown", [(0.30, 0.770, 0.715), (0.62, 0.725, 0.680), (0.98, 0.760, 0.715), (1.09, 0.735, 0.690), (1.125, 0.40, 0.38), (1.12, 0.004, 0.004)], FULL, 2.2, us=23, vs=[0, 0.22, 0.45, 0.62, 0.72, 0.80, 0.90, 1], tone=JET, at=SNUG, rims="", thick=0.045, relief=felt)]

    def brim(u, v):
        th = u * 360 - 180
        root = W.skin(th, 0.315, 0.0)
        out = (root - (0, SNUG[1], 0)) * (1, 1, 0)
        out /= np.linalg.norm(out, axis=-1, keepdims=True)
        roll_ = smooth(40, 90, np.abs(near(th, 0) - 0)) * smooth(140, 90, near(th, 0))  # curled up at both sides
        r = v * (0.40 - 0.10 * roll_) * np.cos(0.9 * roll_ * v)
        return root + out * r[..., None] + np.stack([0 * r, 0 * r, 0.24 * roll_ * v ** 1.8 - 0.09 * v * (1 - roll_)], -1)
    parts.append(K.surface("Brim", brim, 33, [0, 0.35, 0.7, 1], JET, closed=True, rims="t", back=True, thick=0.045, relief=lambda c: felt(c) + 0.016 * smooth(0.045, 0.030, c.et), layers=lambda c, h: [(smooth(0.036, 0.028, c.et), COIN)]))
    parts.append(limb("Ribbon", [(0.325, 0.812, 0.757), (0.42, 0.800, 0.747), (0.52, 0.786, 0.734)], FULL, 2.2, us=23, vs=3, tone=G.COACH.cloth, at=SNUG, rims="bt", back=True, thick=0.03, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 40))))
    for i, t in enumerate(range(-160, 181, 32)):
        parts.append(G.coin(f"Coin{i}", tuple(W.skin(t, 0.42, 0.085)), out_at(t, 0.1), 0.082, i))
    plume = [tuple(W.skin(-62, 0.42, 0.09)), (-0.86, -0.06, 0.86), (-0.96, 0.24, 1.14), (-0.94, 0.56, 1.32), (-0.88, 0.88, 1.40)]
    parts.append(W.feather("Feather", plume, 0.34, JET, (-0.55, -0.9, 0.2)))
    parts = tilted(parts, -11, "y", (0, 0, 0.32), (0.02, 0.0, 0.0))
    parts = parts if isinstance(parts, list) else [parts]
    # no face: the dark between collar and hat, and a scarf wound to the brow behind
    parts.append(limb("Hollow", [(-0.56, 0.620, 0.630), (0.0, 0.640, 0.650), (0.50, 0.640, 0.650)], (-86, 86), 2.2, us=11, vs=3, tone=DARK, rims=""))
    wound = lambda c: 0.034 * np.abs(np.sin(c.v * 7 + 0.9 * c.u + 0.8 * noise(c.x, c.y, 1.2, 3)))
    parts.append(limb("Shroud", [(-0.46, 0.690, 0.650), (-0.12, 0.735, 0.685), (0.30, 0.735, 0.680), (0.54, 0.690, 0.640)], (50, 310), 2.4, us=19, vs=5, tone=G.COACH.cloth, at=SNUG, rims="blr", back=True, thick=0.04, relief=wound))
    parts.append(limb("Scarf", [(-0.56, 0.655, 0.660), (-0.38, 0.672, 0.682), (-0.22, 0.655, 0.665)], (-66, 66), 2.4, us=11, vs=4, tone=G.COACH.cloth, rims="btlr", back=True, thick=0.04, relief=wound))
    return parts


def driving(edge=9.0):
    t = L.tailored(edge, 1)
    return dict(relief=t["relief"], layers=t["layers"])


def coach_torso():
    """The green driving coat, buttoned with coins to one side, three capes lying over one another on the shoulders."""
    parts = [Y.bodice(STRAW), Y.neck(G.COACH.cloth, 0.86), L.fitted("Coat", COACH_GREEN, 0.052, -0.62, 0.80, **driving(-0.16))]
    for i, z in enumerate((0.10, -0.10, -0.30)):
        for x in (-0.05, 0.30):
            parts.append(G.coin(f"Button{i}{x > 0}", body(x, z, 0.110), (x * 0.3, -1, 0), 0.066, i * 2 + (x > 0)))
    line = lambda c: smooth(0.040, 0.032, np.minimum(c.eb, c.es))
    for i, (foot, out) in enumerate(((0.10, 0.075), (0.30, 0.060), (0.50, 0.045))):
        c0 = L.fitted(f"Cape{i}", COACH_GREEN, 0.110 + 0.035 * i, foot, 0.84, rims="blr", back=True, thick=0.04, span=(13 + 4 * i, 347 - 4 * i), us=[13 + 4 * i, 30, 45, 62, 76, 90, 104, 118, 133, 149, 165, 180, 195, 211, 227, 242, 256, 270, 284, 298, 315, 330, 347 - 4 * i],
                      relief=lambda c: 0.026 * np.abs(np.sin(c.u * math.pi * 9)) * smooth(0.9, 0.2, c.v) + 0.010 * line(c), layers=lambda c, h: [(line(c), COIN)])
        parts.append(c0)
    # one standing collar: the scarf goes down inside it, the capes begin outside its foot
    parts.append(limb("Collar", [(0.78, 0.760, 0.640), (0.92, 0.790, 0.745), (1.06, 0.830, 0.800), (1.14, 0.870, 0.840)], (34, 326), 2.5, us=21, vs=4, tone=COACH_GREEN, at=(0, 0.05), rims="btlr", back=True, thick=0.045, high=lambda th: -0.08 * smooth(100, 150, near(th, 180)), relief=lambda c: 0.012 * line(c), layers=lambda c, h: [(np.maximum(smooth(0.036, 0.028, c.et), smooth(0.036, 0.028, c.es)), COIN)]))
    parts += [disc("Clasp", (0, -0.735, 0.70), (0, -1, 0.3), 0.110, [(1, -0.04), (0.95, 0.034), (0.76, 0.038), (0.68, 0.014), (0, 0.016)], COIN, 14), disc("ClaspGem", (0, -0.745, 0.703), (0, -1, 0.3), 0.074, [(1, 0.0), (0.75, 0.035), (0, 0.050)], A.GEM, 10)]
    parts.append(Y.yoke(COACH_GREEN))
    parts.append(Y.ring("Belt", -0.60, 0.17, 0.080, JET, lip=0.0, rims="bt", back=True, thick=0.045, relief=R.sewn, layers=R.SEWN))
    parts.append(disc("Buckle", (0.02, -0.600, -0.515), (0, -1, 0), 0.115, [(1, -0.03), (0.94, 0.032), (0.70, 0.034), (0.62, 0.006), (0, 0.008)], COIN, 14))
    # the reins, looped at her hip, and a string of coins
    parts += [roll(f"Rein{i}", [(-0.58, -0.66, -0.50), (-0.78 - 0.03 * i, -0.72, -0.80 - 0.05 * i), (-0.62, -0.78, -1.04 - 0.08 * i), (-0.44 + 0.03 * i, -0.74, -0.80), (-0.56, -0.67, -0.50)], 0.022, JET, us=12, sides=5) for i in range(2)]
    return parts + [G.coin(f"Fare{i}", (0.48 + 0.02 * math.sin(i * 2.1), -0.700 - 0.006 * i, -0.68 - 0.105 * i), (0, -1, 0.05), 0.058, i) for i in range(4)]


def coach_pauldron():
    line = lambda c: smooth(0.040, 0.032, c.eb)
    parts = [L.leather_sleeve(COACH_GREEN)]
    for i, (foot, r) in enumerate(((-0.10, 0.680), (0.12, 0.706), (0.34, 0.728))):
        parts.append(limb(f"Cape{i}", [(foot, r + 0.02, r + 0.01), (0.52, 0.650 + 0.026 * i, 0.645 + 0.026 * i), (0.70, 0.550 + 0.022 * i, 0.545 + 0.022 * i), (0.79 + 0.012 * i, 0.30 + 0.01 * i, 0.30 + 0.01 * i), (0.815 + 0.012 * i, 0.004, 0.004)], FULL, 4.2, us=21, vs=6, tone=COACH_GREEN, rims="b", back=True, thick=0.035, low=lambda th, k=0.36 - 0.10 * i: k * A.window(th, -90, 50, 24),
                          relief=lambda c: 0.020 * np.abs(np.sin(c.u * math.pi * 9)) * smooth(0.7, 0.1, c.v) + 0.010 * line(c), layers=lambda c, h: [(line(c), COIN)]))
    return parts


def coach_bracer():
    return [*Y.under(COACH_GREEN), Y.drum(A.ELBOW, COACH_GREEN), forearm(STRAW, lambda c: 0.010 * (noise(c.x, c.y, 1.5, 4) - 0.5) + groove(np.abs(np.minimum(c.eb, c.et) - 0.04), 0.010, 0.008), lambda c, h: [(rim_of(c, 0.026), COIN)], 0.20), *[G.coin(f"Coin{i}", (0.600 + 0.010 * i, 0, -0.34 + 0.15 * i), (1, 0, 0), 0.054, i) for i in range(4)]]


def coach_cuisse():
    return [Y.hose(replace(STRAW, base="#57492E"), relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def coach_greave():
    """Black riding boots with a turned-down top."""
    top = limb("Turned", [(-0.02, 0.600, 0.625), (0.12, 0.606, 0.634), (0.24, 0.590, 0.614)], FULL, 13, us=A.BOX, vs=3, tone=STRAW, rims="bt", back=True, thick=0.04, relief=R.sewn, layers=R.SEWN)
    return [Y.hose(replace(STRAW, base="#57492E"), True), Y.drum(A.KNEE, replace(STRAW, base="#57492E")), shin(JET, lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5), None, 0.0, "Boot"), top, *[G.coin(f"Coin{i}", (0.625, 0.0 + 0.0 * i, 0.12), (1, 0, 0), 0.056, i) for i in range(1)]]


# ===================================================================================== the Unnamed King
SILK, GILT, LEAF, STEEL = G.KI_CLOTH, G.KI_GOLD, G.KI_LEAF, G.KI_SILVER


def leaf(name, root, tip, wide, out, tone=LEAF, curl=0.04):
    return shard(name, root, tip, wide, tone, out, thick=0.035, belly=0.44, curl=curl, us=5, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, relief=G.C_vein, layers=lambda c, h: [(smooth(0.016, 0.010, c.e), GILT)])


def king_helm():
    """Two gold branches rise from her temples and close in one arch above her head; in it hangs an empty frame, the place the name was cut from."""
    parts = [limb("Circlet", [(0.270, 0.780, 0.722), (0.310, 0.795, 0.737), (0.350, 0.782, 0.726)], FULL, 2.2, us=25, vs=3, tone=GILT, at=SNUG, rims="bt", back=True, thick=0.035, low=Y.nape(0.10), high=lambda th: Y.nape(0.10)(th) + 0.09 * np.clip(1 - near(th, 0) / 22, 0, 1) ** 1.3, relief=lambda c: 0.012 * np.sin(c.x * 40))]
    y = SNUG[1] - 0.05
    for s in (-1, 1):
        way = [tuple(W.skin(s * 84, 0.30, 0.03)), (s * 0.99, y, 0.62), (s * 1.02, y, 0.90), (s * 0.80, y, 1.14), (s * 0.40, y, 1.28), (s * 0.12, y, 1.42), (s * 0.02, y, 1.60)]
        parts.append(roll(f"Branch{s}", way, lambda u: np.interp(u, [0, 0.5, 0.85, 1], [0.058, 0.046, 0.034, 0.010]), GILT, us=15, sides=6, relief=lambda c: 0.010 * np.sin(c.y * 30 + 5 * c.v)))
        inner = [tuple(W.skin(s * 60, 0.30, 0.03)), (s * 0.80, y - 0.06, 0.60), (s * 0.90, y - 0.04, 0.84), (s * 0.99, y, 1.02), (s * 1.18, y + 0.02, 1.14)]
        parts.append(roll(f"Shoot{s}", inner, lambda u: 0.036 * (1.1 - 0.85 * np.asarray(u)), GILT, us=9, sides=5))
        f = K.PchipInterpolator(np.linspace(0, 1, len(way)), np.array(way))
        for i, u in enumerate((0.20, 0.32, 0.44, 0.56, 0.68, 0.80)):
            p, d = f(u), f.derivative()(u)
            d /= np.linalg.norm(d)
            side = np.array((d[2], 0, -d[0])) * s
            for k in (1, -1):
                if k < 0 and i in (1, 3):
                    continue
                parts.append(leaf(f"Leaf{s}{i}{k}", tuple(p), tuple(p + (d * 0.20 + side * 0.24 * k + np.array((0, -0.03, 0))) * (1.0 - 0.06 * i)), 0.135, (0, -1, 0.1), LEAF if (i + (k > 0)) % 2 else STEEL))
        for i in range(3):  # leaves lying back over the hair
            t = s * (104 + 24 * i)
            a = np.array(W.skin(t, 0.27, 0.05))
            parts.append(leaf(f"Back{s}{i}", tuple(a), tuple(np.array(W.skin(t + s * 9, -0.10, 0.10))), 0.22, out_at(t, 0.1), LEAF if i % 2 else STEEL))
    frame = [(0.130 * math.sin(t), y, 0.98 + 0.175 * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 15)]
    parts += [roll("Frame", frame, 0.026, GILT, us=15, sides=5, closed=True), roll("Chain", [(0, y, 1.155), (0, y, 1.26), (0, y, 1.38)], 0.012, GILT, us=5, sides=4, relief=lambda c: 0.006 * np.sin(c.y * 90))]
    parts += [roll(f"Tear{i}", [(x, y, 0.98 + z), (x * 0.4, y - 0.01, 0.98 + z * 0.62), (x * 0.1 + 0.02, y, 0.98 + z * 0.35)], lambda u: 0.016 * (1.1 - np.asarray(u)), GILT, us=4, sides=4) for i, (x, z) in enumerate(((0.10, 0.10), (-0.12, 0.02), (0.06, -0.15)))]
    parts.append(disc("Peace", tuple(W.skin(0, 0.350, 0.045)), (0, -1, 0.05), 0.070, [(1, 0.0), (0.75, 0.034), (0, 0.048)], A.GEM, 12))
    return parts


def king_torso():
    """Leaf plate, closed like a bud over the breast, under the edges of an open robe."""
    fil = lambda c: G.filigree(c, 0.22)
    parts = [Y.bodice(SILK), Y.neck(SILK, 0.84)]
    parts.append(L.fitted("Plate", STEEL, 0.050, -0.60, 0.78, rims="bt", low=lambda th: -0.12 * np.clip(1 - near(th, 0) / 46, 0, 1), relief=lambda c: 0.012 * fil(c) + 0.014 * rim_of(c, 0.034), layers=lambda c, h: [(np.maximum(0.9 * fil(c), rim_of(c, 0.034)), GILT)]))
    # six leaves rise from the waist and cross on the breast
    for i, (x, z, tx, tz, w) in enumerate(((0.26, -0.40, 0.50, 0.30, 0.36), (0.18, -0.30, 0.30, 0.52, 0.34), (0.08, -0.22, 0.08, 0.66, 0.30))):
        for s in (-1, 1):
            if i == 2 and s < 0:
                continue
            a, m, b = np.array(body(s * x, z, 0.075 + 0.022 * i)), np.array(body(s * (x + tx) / 2, (z + tz) / 2, 0.105 + 0.022 * i)), np.array(body(s * tx, tz, 0.070 + 0.010 * i))
            l = leaf(f"Bud{i}{s}", tuple(a), tuple(b), w, (0, -1, 0), LEAF if i % 2 == 0 else STEEL, 0.0)
            bend = float((a + b)[1] / 2 - m[1])
            l.moves.append(lambda q, a=a, b=b, bend=bend: q - np.stack([0 * q[..., 0], bend * np.sin(np.pi * np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)), 0 * q[..., 0]], -1))
            parts.append(l)
    # the robe's edges run from the shoulders to the belt
    for s in (-1, 1):
        way = [body(s * 0.62, 0.78, 0.075), body(s * 0.66, 0.40, 0.085), body(s * 0.60, 0.0, 0.085), body(s * 0.56, -0.56, 0.085)]
        parts.append(K.ribbon(f"Edge{s}", way if s > 0 else way[::-1], 0.26, SILK, across=(-1, 0, 0) if s > 0 else (1, 0, 0), us=9, vs=4, bow=0.03, thick=0.04, rims="bt", back=True, relief=lambda c: 0.012 * smooth(0.034, 0.026, np.minimum(c.eb, c.et)), layers=lambda c, h: [(smooth(0.034, 0.026, np.minimum(c.eb, c.et)), GILT)]))
    parts.append(L.fitted("RobeBack", SILK, 0.068, -0.60, 0.80, span=(74, 286), rims="lr", us=[74, 90, 118, 149, 180, 211, 242, 270, 286], relief=lambda c: 0.018 * np.abs(np.sin(c.u * math.pi * 14))))
    for i in range(3):  # a leaf spine down the back
        parts.append(leaf(f"Spine{i}", body(0, 0.72 - 0.34 * i, 0.10, True), body(0, 0.30 - 0.36 * i, 0.135, True), 0.36 - 0.04 * i, (0, 1, 0.1), LEAF if i % 2 else STEEL))
    parts.append(limb("Collar", [(0.76, 0.660, 0.550), (0.82, 0.620, 0.530), (0.88, 0.600, 0.530)], (52, 308), 2.6, us=17, vs=4, tone=SILK, rims="btlr", back=True, thick=0.045, high=lambda th: 0.05 * np.abs(np.sin(np.radians(np.asarray(th) - 180) * 3.5)), relief=lambda c: 0.012 * rim_of(c, 0.030, "tlr"), layers=lambda c, h: [(rim_of(c, 0.030, "tlr"), GILT)]))
    parts.append(Y.yoke(SILK))
    girdle = [leaf(f"Girdle{s}{i}", body(s * (0.10 + 0.27 * i), -0.52, 0.09), body(s * (0.40 + 0.27 * i), -0.50, 0.105), 0.20, (0, -1, 0), LEAF if i % 2 else STEEL, 0.0) for s in (-1, 1) for i in range(2)]
    return parts + [Y.ring("Belt", -0.60, 0.13, 0.082, GILT, lip=0.0, rims="bt", back=True, thick=0.04, relief=lambda c: 0.014 * np.sin(c.x * 34 + c.v * 5)), *girdle, disc("Clasp", body(0, -0.52, 0.12), (0, -1, 0), 0.095, [(1, -0.03), (0.95, 0.034), (0.7, 0.038), (0.6, 0.02), (0, 0.055)], GILT, 14, layers=lambda c, h: [(smooth(0.50, 0.58, c.v), A.GEM)])]


def king_pauldron():
    """The robe's full sleeve under three leaves."""
    parts = [Y.sleeve(SILK), Y.full("Sleeve", [(-0.60, 0.565, 0.565), (-0.26, 0.625, 0.620), (0.14, 0.605, 0.600), (0.42, 0.560, 0.560)], SILK, 0.03, 11, 0.040), cap(SILK, None, None, 0.46, -0.025)]
    for i, (t, foot, w) in enumerate(((22, 0.06, 0.42), (158, 0.06, 0.42), (56, -0.10, 0.46), (124, -0.10, 0.46), (90, -0.26, 0.52))):  # hanging leaves
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(leaf(f"Leaf{i}", (0.655 * s, 0.655 * k, 0.700), (0.725 * s, 0.725 * k, foot), w, (s, k, 0.10), LEAF if i % 2 else STEEL))
    for i, t in enumerate((-10, 38, 90, 142, 190)):  # and five lying on the shoulder, tips over the edge
        s, k = math.sin(rad(t)), -math.cos(rad(t))
        parts.append(leaf(f"Top{i}", (0.05 * s, 0.05 * k, 0.800 + 0.006 * i), (0.690 * s, 0.690 * k, 0.742), 0.42, (0.1 * s, 0.1 * k, 1), STEEL if i % 2 else LEAF, 0.02))
    return parts


def king_bracer():
    wide = limb("Bell", [(-0.44, 0.740, 0.720), (-0.14, 0.650, 0.640), (0.10, 0.566, 0.566)], FULL, 5, us=21, vs=4, tone=SILK, rims="b", back=True, thick=0.03, low=lambda th: -0.20 * A.window(th, 90, 60, 45), relief=lambda c: 0.024 * np.abs(np.sin(c.u * math.pi * 12)) * (1 - 0.5 * c.v), layers=lambda c, h: [(smooth(0.040, 0.032, c.eb), GILT), (0.8 * smooth(0.010, 0.005, np.abs(c.eb - 0.065)), GILT)])
    return [*Y.under(Q_silk()), Y.drum(A.ELBOW, SILK), wide, leaf("Guard", (0.590, 0, 0.30), (0.690, 0, -0.38), 0.52, (1, 0, 0.1), STEEL), limb("Cuff", [(-0.50, 0.556, 0.556), (-0.38, 0.572, 0.572), (-0.24, 0.560, 0.560)], FULL, 14, us=A.BOX, vs=3, tone=GILT, rims="bt", back=True, thick=0.04, relief=lambda c: 0.012 * np.sin(c.x * 34))]


def Q_silk():
    return replace(SILK, base="#A8A69C")


def king_cuisse():
    return [Y.hose(Q_silk()), *[leaf(f"Leaf{i}", (0.520 * math.sin(rad(t)), -0.550 * math.cos(rad(t)), 0.44), (0.590 * math.sin(rad(t)), -0.620 * math.cos(rad(t)), -0.22 - 0.06 * (i == 1)), 0.42, out_at(t, 0.1), LEAF if i % 2 else STEEL) for i, t in enumerate((-16, 24, 66))]]


def king_greave():
    fil = lambda c: G.filigree(c, 0.22)
    return [Y.hose(Q_silk(), True), Y.drum(A.KNEE, Q_silk()), shin(STEEL, lambda c: 0.012 * fil(c) + 0.014 * rim_of(c, 0.032), lambda c, h: [(np.maximum(0.9 * fil(c), rim_of(c, 0.032)), GILT)], 0.0), *[leaf(f"Knee{i}", (0.0, -0.625, -0.02), (x, -0.660, z), w, (0, -1, 0)) for i, (x, z, w) in enumerate(((0.0, 0.46, 0.30), (-0.24, 0.36, 0.22), (0.24, 0.36, 0.22)))]]


# ===================================================================================== the Shed Scale
SCALE, BELLY, HORN, BROWN = G.DR_SCALE, G.DR_BELLY, G.DR_HORN, G.DRAGON.cloth
SHED = replace(SCALE, base="#9A6A50", light="#E0BE98")
PALE_EDGE = replace(BELLY, base="#D8BE94", light="#F4E4C4")
EMBER = replace(SCALE, base="#8A3E22", light="#F0A060")


def keeled(c, w=0.19, h=0.095):
    return 0.80 * G.hide_scales(c, w, h)


def ridged(name, path, r, us=12):
    return G.horn(name, path, r, HORN, us, 8, relief=lambda c: 0.016 * np.abs(np.sin(c.y * 26)) * smooth(1.0, 0.5, c.v))


def slough(c, wide=0.19):
    """Shed skin: thin flat scales, and down the middle of the back the belly-pale plates of the ridge."""
    c.ridge = smooth(wide, wide - 0.03, np.abs(c.P[..., 0])) * (c.P[..., 1] > -0.15)
    step = (c.v * 13) % 1
    c.plate = step
    return 0.45 * G.hide_scales(c, 0.16, 0.080) * (1 - c.ridge) + c.ridge * (0.040 * step + 0.010)


SLOUGHED = lambda c, h: [(0.45 * smooth(0.80, 1.0, c.s) * (1 - c.ridge), PALE_EDGE), (0.50 * smooth(0.40, 0.10, c.s) * (1 - c.ridge), SCALE), (c.ridge, BELLY), (c.ridge * smooth(0.16, 0.04, c.plate) * 0.8, SCALE)]


def wyrm_helm():
    """The shed skin of a dragon worn as a hood: thin and pale, torn uneven round her face, hanging down behind her into the spine and the tail; two horns sweep back from it."""
    torn = lambda t: 0.022 * np.sin(t * 0.19) + 0.018 * np.sin(t * 0.43 + 1.3)
    foot = lambda th: 1.17 * smooth(66, 52, near(th, 0)) + torn(np.asarray(th)) + 0.24 * np.exp(-((near(th, 0) - 100) / 18.0) ** 2)
    rows = [(-0.80, 0.800, 0.800), (-0.50, 0.800, 0.770), (-0.10, 0.790, 0.730), (0.30, 0.770, 0.715), (0.56, 0.705, 0.660), (0.72, 0.500, 0.475), (0.785, 0.240, 0.230), (0.795, 0.004, 0.004)]
    slot = lambda c: np.hypot((np.abs(c.P[..., 0]) - 0.27) / 0.150, (c.P[..., 2] - 0.565 - 0.16 * (np.abs(c.P[..., 0]) - 0.27)) / 0.055) + 9 * (c.P[..., 1] > 0)  # where the beast's own eyes were
    hood = limb("Shed", rows, FULL, 2.4, us=[-180, -168, -154, -138, -122, -106, -92, -80, -70, -64, -58, -52, -42, -30, -18, -6, 6, 18, 30, 42, 52, 58, 64, 70, 80, 92, 106, 122, 138, 154, 168, 180], vs=[0, 0.12, 0.26, 0.42, 0.58, 0.72, 0.85, 0.94, 1], tone=SHED, at=SNUG, rims="b", back=True, thick=0.028, low=foot,
                relief=lambda c: slough(c) + 0.030 * smooth(1.45, 1.05, slot(c)) - 0.045 * smooth(1.05, 0.90, slot(c)), layers=lambda c, h: [*SLOUGHED(c, h), (smooth(1.02, 0.92, slot(c)), DARK), (smooth(0.030, 0.018, c.eb), PALE_EDGE)])
    to_cheeks(hood, 0.640, 58, 88, 0.36)

    def hang(q):
        """The front edge curls loosely off the face; below the neck the skin narrows into one strip."""
        a = np.degrees(np.abs(np.arctan2(q[..., 0], -q[..., 1])))
        z = q[..., 2]
        curl = smooth(80, 56, a) * smooth(48, 56, a) * smooth(0.34, 0.10, z) * (0.055 + 0.030 * np.sin(z * 11 + np.sign(q[..., 0])))
        brow = smooth(56, 40, a) * smooth(0.47, 0.37, z) * (0.030 + 0.016 * np.sin(q[..., 0] * 13))
        d = np.stack([np.sign(q[..., 0]) * curl, -brow, 0.4 * brow], -1)
        k = smooth(-0.34, -0.78, z) * smooth(70, 130, a)
        fold = 0.030 * np.sin(q[..., 1] * 12 + 3 * z) * smooth(70, 95, a) * smooth(150, 125, a) * smooth(0.45, 0.0, z)
        x = (q[..., 0] + np.sign(q[..., 0]) * fold) * (1 - 0.36 * k)
        return np.stack([x, q[..., 1] + 0.02 * k, z], -1) + d
    hood.moves.append(hang)
    parts = [hood]
    for s in (-1, 1):
        parts.append(ridged(f"Great{s}", [tuple(W.skin(s * 40, 0.52, -0.02)), (s * 0.58, -0.16, 0.84), (s * 0.66, 0.30, 0.94), (s * 0.68, 0.78, 0.88), (s * 0.62, 1.12, 0.94), (s * 0.56, 1.30, 1.08)], 0.105, 14))
    return parts


def wyrm_torso():
    """Belly plates close over the front, scale round the sides; ribs of horn lace them; the spine stands along her back."""
    front = lambda c: smooth(0.36, 0.33, np.abs(c.P[..., 0]) - 0.16 * smooth(0.0, 0.7, c.P[..., 2])) * (c.P[..., 1] < 0)

    def relief(c):
        c.front = front(c)
        k = ((c.P[..., 2] + 0.10 * np.abs(c.P[..., 0])) / 0.135) % 1
        return keeled(c) * (1 - c.front) + c.front * (0.038 * (1 - k) + 0.014)
    parts = [Y.bodice(BROWN), Y.neck(BROWN, 0.84), L.fitted("Hide", SCALE, 0.055, -0.62, 0.82, relief=relief, layers=lambda c, h: [*[(m * (1 - c.front), t) for m, t in G.SCALED(c, h)], (c.front, BELLY)])]
    for s in (-1, 1):
        for i, (z, x) in enumerate(((0.50, 0.30), (0.26, 0.26), (0.02, 0.22), (-0.22, 0.20))):
            way = [body(s * 0.88, z + 0.10, 0.07), body(s * 0.62, z + 0.05, 0.115), body(s * (x + 0.10), z, 0.120), body(s * (x - 0.05), z - 0.05, 0.095)]
            parts.append(roll(f"Rib{s}{i}", way, lambda u: np.interp(u, [0, 0.2, 0.7, 1], [0.012, 0.044, 0.040, 0.006]), HORN, us=9, sides=6))
    parts.append(Y.roll_round("Throat", 0.80, 0.02, 0.05, HORN))  # a cord of horn holds the hide; the hood's strip falls over it behind
    parts.append(Y.yoke(BROWN))
    heart = body(0, 0.40, 0.125)
    parts += [disc("HeartRim", heart, (0, -1, 0.05), 0.130, [(1, -0.04), (0.95, 0.034), (0.74, 0.040), (0.66, 0.012), (0, 0.0)], HORN, 9, relief=lambda c: 0.012 * np.abs(np.sin(c.u * 28))), disc("Heart", (heart[0], heart[1] - 0.012, heart[2]), (0, -1, 0.05), 0.086, [(1, 0.0), (0.75, 0.040), (0, 0.058)], A.GEM, 10)]
    return parts + [Y.ring("Belt", -0.60, 0.17, 0.085, G.DRAGON.leather, lip=0.0, rims="bt", back=True, thick=0.045, relief=R.sewn, layers=R.SEWN), ridged("Clasp", [(-0.22, -0.63, -0.46), (0.0, -0.675, -0.54), (0.24, -0.63, -0.50)], 0.055, 7)]


def wyrm_pauldron():
    """Scale in two ragged falls and one horn, laid back along the arm."""
    ragged = lambda n, k: (lambda th: -k * np.abs(np.sin(np.radians(np.asarray(th) - 90) * n)))
    return [L.leather_sleeve(G.DRAGON.leather), arm_plate("Fall", SCALE, [(-0.16, 0.690, 0.675), (0.08, 0.690, 0.675), (0.34, 0.655, 0.645)], keeled, G.SCALED, ragged(3.0, 0.07), 88), cap(SCALE, keeled, G.SCALED, 0.22, 0.06, low=lambda th: L.CLEAR(th) + ragged(4.0, 0.06)(th)),
            ridged("Horn", [(0.44, -0.20, 0.66), (0.62, -0.10, 0.86), (0.70, 0.22, 0.98), (0.66, 0.56, 1.00)], 0.085, 10), ridged("Horn2", [(0.58, 0.10, 0.60), (0.76, 0.20, 0.70), (0.80, 0.46, 0.76)], 0.060, 7)]


def wyrm_bracer():
    return [*Y.under(G.DRAGON.leather), Y.drum(A.ELBOW, BROWN), forearm(SCALE, keeled, G.SCALED, 0.22), *[G.horn(f"Spur{i}", [(0.570, 0.04, z), (0.670, 0.14, z + 0.04), (0.700, 0.30, z + 0.13)], 0.045, HORN, 5, 6) for i, z in enumerate((-0.24, 0.0, 0.22))]]


def wyrm_glove():
    """Claws on the knuckles."""
    return [Y.glove(G.DRAGON.leather), Y.wrist(G.DRAGON.leather)] + [G.horn(f"Claw{i}", [(0.500, y, 0.02), (0.590, y, -0.05), (0.575, y, -0.17)], 0.042, HORN, 5, 6) for i, y in enumerate((-0.30, -0.10, 0.10, 0.30))]


def wyrm_cuisse():
    return [Y.hose(BROWN, relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5)), limb("Scale", [(-0.30, 0.575, 0.580), (0.10, 0.575, 0.585), (0.42, 0.555, 0.565)], (24, 156), 11, us=11, vs=4, tone=SCALE, rims="btlr", back=True, thick=0.04, low=lambda th: -0.06 * np.abs(np.sin(np.radians(np.asarray(th)) * 5)), relief=keeled, layers=G.SCALED)]


def wyrm_greave():
    return [Y.hose(BROWN, True), Y.drum(A.KNEE, BROWN), shin(SCALE, keeled, G.SCALED, 0.18), ridged("Knee", [(0, -0.58, 0.10), (0, -0.70, 0.18), (0, -0.74, 0.34), (0, -0.70, 0.50)], 0.080, 8)]


# =====================================================================================
BUILDERS = {
    "NailwardenLady": dict(Helm=nail_helm, Torso=nail_torso, Pauldron=nail_pauldron, Bracer=nail_bracer, Glove=L.gloved(HIDE), Cuisse=nail_cuisse, Greave=nail_greave, Boot=shoes(HIDE)),
    "OdinUnitLady": dict(Helm=unit_helm, Torso=unit_torso, Pauldron=unit_arm, PauldronL=lambda: unit_arm(True), Bracer=unit_bracer, Glove=unit_glove, Cuisse=unit_cuisse, Greave=unit_greave, Boot=shoes(GRAPH)),
    "CoachmanLady": dict(Helm=coach_helm, Torso=coach_torso, Pauldron=coach_pauldron, Bracer=coach_bracer, Glove=L.gloved(JET), Cuisse=coach_cuisse, Greave=coach_greave, Boot=shoes(JET)),
    "UnnamedKingLady": dict(Helm=king_helm, Torso=king_torso, Pauldron=king_pauldron, Bracer=king_bracer, Glove=L.gloved(G.KING.leather), Cuisse=king_cuisse, Greave=king_greave, Boot=shoes(G.KING.leather)),
    "WyrmscaleLady": dict(Helm=wyrm_helm, Torso=wyrm_torso, Pauldron=wyrm_pauldron, Bracer=wyrm_bracer, Glove=wyrm_glove, Cuisse=wyrm_cuisse, Greave=wyrm_greave, Boot=shoes(G.DRAGON.leather)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"NailwardenLady": [("GiantCoat", "#FFFFFF")], "OdinUnitLady": [("UnitTails", "#FFFFFF")], "CoachmanLady": [("DrivingCoat", "#FFFFFF")], "UnnamedKingLady": [("KingRobe", "#FFFFFF"), ("LeafTrain", "#FFFFFF")], "WyrmscaleLady": [("WyrmCoat", "#FFFFFF"), ("WyrmTail", "#FFFFFF")]}
HAIR = {"NailwardenLady": "all", "OdinUnitLady": "none", "CoachmanLady": "none", "UnnamedKingLady": "all", "WyrmscaleLady": "none"}
EARS_HIDDEN = ("NailwardenLady", "OdinUnitLady", "CoachmanLady", "WyrmscaleLady")
EARS_ONLY = ("UnnamedKingLady",)
HINGES = {}
_T = S.tables(armour_head_fit.fitted(BUILDERS))
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
