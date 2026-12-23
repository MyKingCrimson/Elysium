"""The realms' armours, the female versions, first part: Wall Paladin, Inquisitor, Viatic Pilgrim, Leviathan Bone, StormWall, Astorre Deepguard.

Purpose: as armour_ladies_legend.py; same realm, same materials, her own cut.
Wall Paladin = his heavy plate over a long quilted surcoat; the halo stands behind her head with the Wall's light set in it.
Inquisitor = a narrow coat, a very high collar, a wide red sash and a cape on one shoulder; no hat, but three seal lenses on an iron band.
Viatic Pilgrim = layered shawls and a coin-stitched skirt over walking boots, under a wide straw cone hung with charms.
Leviathan Bone = ribs worn as an open coat over sea-green oilskin; a sail of bone and skin stands on her cap.
StormWall = a bell of green copper tiles; her hood is the gable of a roof, with a weather vane.
Astorre Deepguard = wide and low, rune bands stacked to the knee; a golden half mask with forged braids.
Dependencies: armour_realms.py (tones and motifs), armour_ladies_legend.py, armour_ladies_hunt.py, armour_ladies_myth.py (shared shapes), lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN, EARS_ONLY (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_ladies_hunt as L
import armour_ladies_road as R
import armour_lady_helms as W
import armour_mithral as M
import armour_realms as Z
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
import plate as K
from armour_ladies_legend import arm_plate, body, cap, flat_top, forearm, rad, shin, shoes
from armour_ladies_myth import out_at, rim_of
from armour_regalia import runes, shingle
from armour_smith import FULL, border, near
from plate import disc, groove, limb, noise, ridge, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
SNUG = Y.SNUG
GOLD = Z.GOLDEN


def quilt(size=0.20, deep=0.030):
    def relief(c):
        a, b = (c.x + c.y) / size, (c.x - c.y) / size
        return deep * np.sqrt(np.abs(np.sin(np.pi * a) * np.sin(np.pi * b))) - deep * 0.5
    return relief


def edge(tone, wide=0.034, sides="btlr"):
    return dict(relief=lambda c: 0.014 * rim_of(c, wide, sides) + 0.006 * noise(c.x, c.y, 5, 3), layers=lambda c, h: [(rim_of(c, wide, sides), tone)])


def knee(tone, trim, name="Knee", **kw):
    return limb(name, [(0.10, 0.590, 0.625), (0.30, 0.605, 0.665), (0.50, 0.580, 0.615)], (-52, 52), 7, us=9, vs=4, tone=tone, rims="btlr", back=True, thick=0.045, sides=lambda v: 12 * abs(2 * v - 1) ** 2, **edge(trim), **kw)


def round_curve(points, r, tone, name, us=15, sides=6, **kw):
    return roll(name, points, r, tone, us=us, sides=sides, **kw)


# ===================================================================================== Wall Paladin
STEEL, GILT, CREAM, STRAP = Z.WP_STEEL, Z.WP_GOLD, Z.WP_CREAM, Z.PALADIN.leather


def to_cheeks(part, r=0.650, foot=60, till=90, top=9.0):
    """Draws the front edges of a hood or coif in until they lie on the cheeks."""
    def close(q):
        a = np.arctan2(q[..., 0], -q[..., 1])
        k = (smooth(till, foot, np.degrees(np.abs(a))) * smooth(top + 0.15, top - 0.15, q[..., 2]))[..., None]
        return q * (1 - k) + np.stack([r * np.sin(a), -r * np.cos(a), q[..., 2]], -1) * k
    part.moves.append(close)
    return part


def paladin_helm():
    """She carries the Wall's lights: nine columns of light standing in a gold ring round a fluted steel cap that rises to a point; a quilted coif lies close on her cheeks."""
    coif = to_cheeks(limb("Coif", [(-0.70, 0.790, 0.765), (-0.30, 0.775, 0.725), (0.10, 0.765, 0.708), (0.36, 0.745, 0.690)], (56, 304), 2.4, us=21, vs=6, tone=CREAM, at=SNUG, rims="blr", back=True, thick=0.045, relief=quilt(0.17, 0.028), layers=lambda c, h: [(rim_of(c, 0.030, "blr"), GILT)]))
    chin = limb("Chin", [(-0.68, 0.660, 0.665), (-0.56, 0.650, 0.655), (-0.46, 0.640, 0.640)], (-64, 64), 2.2, us=11, vs=3, tone=CREAM, rims="btlr", back=True, thick=0.035, relief=quilt(0.17, 0.022), high=lambda th: 0.10 * smooth(30, 60, near(th, 0)))
    low = lambda th: 0.06 * np.clip(1 - near(th, 0) / 30, 0, 1) - 0.14 * smooth(60, 96, near(th, 0))
    ray = lambda c: np.abs(((c.u * 16) % 1) - 0.5) * 2  # sixteen flutes, like the rays of the sun on her breast
    plate = limb("Cap", [(0.235, 0.770, 0.718), (0.42, 0.768, 0.715), (0.60, 0.690, 0.645), (0.76, 0.500, 0.470), (0.90, 0.250, 0.235), (1.00, 0.070, 0.066), (1.02, 0.004, 0.004)], FULL, 2.2, us=33, vs=[0, 0.14, 0.32, 0.50, 0.66, 0.80, 0.92, 1], tone=STEEL, at=SNUG, rims="b", back=True, thick=0.045, low=low,
                 relief=lambda c: (0.034 * (1 - ray(c) ** 2) * smooth(0.0, 0.08, c.eb - 0.05) + 0.010 * smooth(0.10, 0.05, 1 - ray(c))) * smooth(0.98, 0.85, c.v) + 0.014 * rim_of(c, 0.040, "b"), layers=lambda c, h: [(np.maximum(rim_of(c, 0.040, "b"), smooth(0.86, 0.93, ray(c)) * smooth(0.06, 0.09, c.eb)), GILT)])
    parts = [coif, chin, plate, disc("Finial", (0, SNUG[1], 1.035), (0, 0, 1), 0.075, [(1, -0.05), (0.8, 0.03), (0, 0.085)], GILT, 9, up=(0, 1, 0))]
    # the ring of stones and the nine lights standing in it
    level = lambda t: 0.430 - 0.07 * float(smooth(40, 170, near(np.array(float(t)), 0)))
    stones = lambda c: 0.012 * smooth(0.0, 0.10, 0.5 - np.abs((c.v * 27) % 1 - 0.5))
    parts.append(roll("Ring", [tuple(W.skin(t, level(t), 0.048)) for t in np.linspace(-180, 180, 25)], 0.052, GILT, us=37, sides=6, closed=True, relief=stones))
    for i in range(9):
        t = 40 * i
        far = float(near(np.array(float(t)), 0))
        a = np.array(W.skin(t, level(t), 0.055))
        tall = 0.30 + 0.20 * math.cos(rad(t)) ** 2 + (0.06 if t == 0 else 0)
        lean = np.array(out_at(t)) * 0.05
        up = lambda k: tuple(a + lean * k + (0, 0, tall * k))
        parts += [roll(f"Foot{i}", [up(-0.06), up(0.10), up(0.24)], lambda u: 0.062 - 0.016 * np.asarray(u), GILT, us=3, sides=7), roll(f"Light{i}", [up(0.20), up(0.80)], 0.036, A.GEM, us=2, sides=7),
                  roll(f"Tip{i}", [up(0.76), up(0.92), up(1.22)], lambda u: 0.048 * (1.0 - 0.92 * np.asarray(u) ** 1.6), GILT, us=4, sides=7)]
    for s in (-1, 1):
        parts.append(disc(f"Hinge{s}", tuple(W.skin(s * 92, 0.14, 0.050)), out_at(s * 92), 0.095, [(1, -0.03), (0.92, 0.030), (0.6, 0.040), (0, 0.045)], GILT, 12))
    return parts


def paladin_torso():
    """Bright plate to a high belt, a sun in relief on the breast, quilting wherever the plates part."""
    rays = lambda c: smooth(0.4, 0.8, np.cos(np.arctan2(c.P[..., 0], c.P[..., 2] - 0.30) * 14)) * smooth(0.22, 0.26, np.hypot(c.P[..., 0], c.P[..., 2] - 0.30)) * smooth(0.60, 0.46, np.hypot(c.P[..., 0], c.P[..., 2] - 0.30)) * (c.P[..., 1] < 0)
    parts = [Y.bodice(CREAM, relief=quilt()), Y.neck(CREAM, 0.88)]
    parts.append(L.fitted("Breast", STEEL, 0.066, -0.14, 0.80, rims="bt", low=lambda th: -0.20 * np.clip(1 - near(th, 0) / 50, 0, 1) - 0.12 * np.clip(1 - near(th, 180) / 50, 0, 1), relief=lambda c: 0.022 * rays(c) + 0.014 * rim_of(c, 0.036, "bt"), layers=lambda c, h: [(np.maximum(rays(c), rim_of(c, 0.036, "bt")), GILT)]))
    for i, z in enumerate((-0.44, -0.62)):
        parts.append(Y.ring(f"Lame{i}", z, 0.20, 0.085 - 0.01 * i, STEEL, lip=0.01, rims="bt", back=True, thick=0.045, low=lambda th: -0.06 * np.clip(1 - near(th, 0) / 50, 0, 1), high=lambda th: -0.07 * np.clip(1 - near(th, 0) / 50, 0, 1), **edge(GILT, 0.032, "bt")))
    parts.append(limb("Gorget", [(0.74, 0.840, 0.640), (0.86, 0.720, 0.640), (0.99, 0.690, 0.655)], FULL, 2.7, us=21, vs=4, tone=STEEL, rims="bt", back=True, thick=0.045, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 34, 0, 1), **edge(GILT, 0.032, "bt")))
    sun = body(0, 0.30, 0.10)
    parts += [disc("SunRim", sun, (0, -1, 0.05), 0.200, [(1, -0.03), (0.95, 0.040), (0.72, 0.046), (0.62, 0.016), (0, 0.0)], GILT, 18), disc("SunStone", (sun[0], sun[1] - 0.012, sun[2]), (0, -1, 0.05), 0.125, [(1, 0.0), (0.75, 0.040), (0, 0.058)], A.GEM, 14)]
    parts.append(Y.yoke(CREAM, relief=quilt()))
    for s in (-1, 1):  # tassets
        parts.append(limb(f"Tasset{s}", [(-1.18, Y.girth(-1.10, 1, 0.13), Y.girth(-1.10, 2, 0.13)), (-0.86, Y.girth(-0.86, 1, 0.10), Y.girth(-0.86, 2, 0.10)), (-0.58, Y.girth(-0.58, 1, 0.075), Y.girth(-0.58, 2, 0.075))], tuple(sorted((s * 30, s * 104))), 6, us=9, vs=4, tone=STEEL, rims="btlr", back=True, thick=0.05, sides=lambda v: 14 * (1 - v) ** 2, **edge(GILT)))
    return parts


def paladin_pauldron():
    parts = [Y.sleeve(CREAM, relief=quilt()), cap(STEEL, **edge(GILT, 0.036, "b"), foot=0.30, out=0.055)]
    for i, (z, r) in enumerate(((0.12, 0.690), (-0.06, 0.665))):
        parts.append(arm_plate(f"Lame{i}", STEEL, [(z - 0.04, r + 0.012, r), (z + 0.12, r + 0.012, r), (z + 0.26, r - 0.01, r - 0.02)], low=lambda th: -0.07 * np.clip(1 - near(th, 90) / 60, 0, 1), half=88, **edge(GILT, 0.034, "b")))
    return parts + [disc("Boss", (0.50, 0, 0.785), (0.45, 0, 1), 0.120, [(1, -0.04), (0.92, 0.032), (0.6, 0.044), (0, 0.050)], GILT, 14)]


def paladin_bracer():
    e = edge(GILT, 0.034, "bt")
    parts = [*Y.under(CREAM, relief=quilt()), Y.drum(A.ELBOW, CREAM), forearm(STEEL, e["relief"], e["layers"], 0.22)]
    return parts + [roll("Light", [(0.628, 0, -0.36), (0.640, 0, 0.02)], 0.036, A.GEM, us=2, sides=7)] + [roll(f"LightCap{i}", [(0.628 + 0.03 * z, 0, z - 0.04), (0.628 + 0.03 * z, 0, z + 0.05)], 0.052, GILT, us=2, sides=7) for i, z in enumerate((-0.36, 0.02))]


def paladin_cuisse():
    return [Y.hose(CREAM, relief=quilt()), limb("Plate", [(-0.34, 0.565, 0.572), (0.0, 0.580, 0.592), (0.36, 0.562, 0.575)], (-60, 110), 11, us=11, vs=4, tone=STEEL, rims="btlr", back=True, thick=0.045, sides=lambda v: 8 * abs(2 * v - 1) ** 2, **edge(GILT))]


def paladin_greave():
    e = edge(GILT, 0.034, "bt")
    return [Y.hose(CREAM, True, relief=quilt()), Y.drum(A.KNEE, CREAM), shin(STEEL, lambda c: e["relief"](c) + ridge(np.abs(c.P[..., 0]), 0.05, 0.022) * (c.P[..., 1] < 0), e["layers"], 0.0), knee(STEEL, GILT)]


# ===================================================================================== Inquisitor
COAT, IRON, RED, GLOVE = Z.IQ_BLACK, Z.IQ_IRON, Z.IQ_RED, Z.INQUISITOR.leather
LINEN = Z.INQUISITOR.cloth


def lens(name, at, out, r, arm):
    """A seal lens: an empty iron ring on a jointed arm, the eye of the Seal cut in its upper edge."""
    o = np.array(out, float)
    o /= np.linalg.norm(o)
    side = np.cross(o, (0, 0, 1.0))
    side /= np.linalg.norm(side)
    up = np.cross(side, o)
    ring = [tuple(np.array(at) + r * (math.cos(t) * side + math.sin(t) * up)) for t in np.linspace(0, 2 * math.pi, 17)]
    return [roll(name, ring, 0.026, IRON, us=17, sides=6, closed=True, relief=lambda c: 0.006 * np.abs(np.sin(c.y * 40))), roll(name + "Arm", arm, 0.022, IRON, us=7, sides=5), disc(name + "Joint", tuple(arm[0]), tuple(o), 0.050, [(1, -0.02), (0.85, 0.022), (0, 0.030)], IRON, 8)]


def inquisitor_helm():
    """No hat: black hair pinned tight, an iron band and three seal lenses, one lowered round the left eye, two swung up; red silk knotted behind."""
    parts = [limb("Band", [(0.270, 0.782, 0.724), (0.330, 0.798, 0.740), (0.395, 0.782, 0.725)], FULL, 2.2, us=25, vs=3, tone=IRON, at=SNUG, rims="bt", back=True, thick=0.045, low=Y.nape(0.08), high=Y.nape(0.08), relief=lambda c: 0.012 * rim_of(c, 0.022) - 0.016 * runes(c, 0.045, 0.075, 5), layers=lambda c, h: [(runes(c, 0.045, 0.075, 5), A.BLACK)])]
    parts.append(Z.seal_of("Seal", tuple(W.skin(0, 0.365, 0.060)), (0, -1, 0.05), 0.125))
    a = W.skin(58, 0.32, 0.075)
    parts += lens("Lens0", (0.245, -0.735, -0.005), (0.12, -1, 0), 0.150, [tuple(a), (0.60, -0.62, 0.20), (0.44, -0.72, 0.09), (0.375, -0.735, 0.05)])
    for i, (t, z, turn) in enumerate(((44, 0.72, 0.30), (66, 0.86, 0.05))):
        p = np.array(W.skin(t, 0.36, 0.075))
        at = np.array((p[0] * 0.98, p[1] * 0.98 + 0.05, z))
        parts += lens(f"Lens{i + 1}", tuple(at), (math.sin(rad(t)), -math.cos(rad(t)), 0.25), 0.125 - 0.02 * i, [tuple(p), tuple(p * (1.03, 1.03, 1) + (0, 0, 0.10)), tuple(at - (0, 0, 0.125 - 0.02 * i))])
    # the red silk: a wide fold round the back of the head, knotted, two ends
    fold = lambda c: 0.022 * np.abs(np.sin(c.v * 8 + 0.7 * np.sin(c.x * 3)))
    parts.append(limb("Silk", [(0.16, 0.780, 0.722), (0.33, 0.812, 0.752), (0.50, 0.790, 0.735)], (74, 286), 2.2, us=15, vs=4, tone=RED, at=SNUG, rims="btlr", back=True, thick=0.03, low=Y.nape(0.10), high=Y.nape(0.10), relief=fold, sides=lambda v: 14 * abs(2 * v - 1)))
    knot = np.array((0, SNUG[1] + 0.80, 0.22))
    parts.append(disc("Knot", tuple(knot), (0, 1, 0), 0.115, [(1, -0.08), (0.9, 0.040), (0.5, 0.085), (0, 0.080)], RED, 9, relief=lambda c: 0.020 * np.abs(np.sin(c.u * 14 + c.v * 5))))
    for s in (-1, 1):
        parts.append(K.ribbon(f"End{s}", [tuple(knot), tuple(knot + (s * 0.16, 0.10, -0.26)), tuple(knot + (s * 0.22, 0.12, -0.62)), tuple(knot + (s * 0.34, 0.16, -1.00 + 0.10 * s))], lambda u: 0.10 + 0.16 * np.asarray(u), RED, across=(1, 0, 0), us=9, vs=4, bow=0.03, thick=0.025, rims="btlr", back=True, relief=lambda c: 0.012 * np.sin(c.x * 12)))
    return parts


def inquisitor_torso():
    """A narrow black coat closed on one side to the jaw; a sash two hands wide, the Seal hanging from it on a chain."""
    parts = [Y.bodice(LINEN), Y.neck(LINEN, 0.88)]
    line = lambda c: np.abs(c.P[..., 0] - 0.30 - 0.28 * smooth(0.1, 0.8, c.P[..., 2])) + 9 * (c.P[..., 1] > 0)
    parts.append(L.fitted("Coat", COAT, 0.052, -0.62, 0.82, relief=lambda c: 0.020 * smooth(-0.004, 0.004, 0.30 + 0.28 * smooth(0.1, 0.8, c.P[..., 2]) - c.P[..., 0]) * (c.P[..., 1] < 0) + groove(np.abs(line(c) - 0.05), 0.010, 0.010) + 0.010 * (noise(c.x, c.y, 1.4, 5) - 0.5), layers=lambda c, h: [(smooth(0.016, 0.010, line(c)), RED)]))
    parts += [disc(f"Button{i}", body(0.30 + 0.28 * float(smooth(0.1, 0.8, np.array(z))) - 0.085, z, 0.090), (0.15, -1, 0), 0.042, [(1, -0.01), (0.85, 0.026), (0, 0.036)], IRON, 8) for i, z in enumerate((0.60, 0.40, 0.20, 0.0))]
    # the collar: close round the neck, up to the chin, open in front, red inside
    high = lambda th: -0.10 * smooth(110, 150, near(th, 180)) + 0.08 * smooth(90, 20, near(th, 180))
    parts.append(limb("Collar", [(0.72, 0.760, 0.600), (0.88, 0.690, 0.665), (1.00, 0.695, 0.690), (1.10, 0.735, 0.735)], (28, 332), 2.6, us=21, vs=5, tone=COAT, rims="btlr", back=True, thick=0.05, high=high, relief=lambda c: 0.012 * rim_of(c, 0.028, "tlr") + groove(np.abs(c.u - 0.5) * c.width, 0.012, 0.010), layers=lambda c, h: [(rim_of(c, 0.028, "tlr"), RED)]))
    parts.append(limb("Lining", [(0.84, 0.645, 0.620), (0.96, 0.640, 0.635), (1.06, 0.680, 0.680)], (34, 326), 2.6, us=17, vs=3, tone=RED, rims="", back=True, thick=0.02, high=lambda th: high(th) * 0.9))
    fold = lambda c: 0.026 * np.abs(np.sin(c.y * 24 + 1.2 * np.sin(c.x * 2.2)))
    parts.append(Y.ring("Sash", -0.62, 0.42, 0.080, RED, lip=0.0, rims="bt", back=True, thick=0.045, high=lambda th: 0.05 * np.sin(np.radians(th)), relief=fold))
    parts.append(Z.seal_of("Seal", body(-0.24, -0.38, 0.13), (-0.2, -1, 0), 0.135))
    parts.append(roll("Chain", [body(-0.24, -0.36, 0.13), body(-0.10, 0.02, 0.10), body(0.10, 0.12, 0.09), body(0.26, 0.10, 0.10)], 0.017, IRON, us=15, sides=5, relief=lambda c: 0.009 * np.sin(c.y * 80)))
    parts += [roll(f"Cord{i}", [(-0.50 - 0.05 * i, -0.60 - 0.02 * i, -0.52), (-0.53 - 0.05 * i, -0.68, -0.90 - 0.06 * i)], 0.022, RED, us=4, sides=5) for i in range(2)]
    parts += [disc("Clasp", (0.66, -0.52, 0.80), (0.5, -1, 0.4), 0.105, [(1, -0.03), (0.92, 0.034), (0.68, 0.036), (0.58, 0.014), (0, 0.020)], IRON, 10)]
    return parts + [Y.yoke(COAT)]


def oath(name, t, z, long, wide):
    """A strip of parchment under a wax seal: one of the oaths she took from others."""
    at = lambda h, off: (math.sin(rad(t)) * off + 0.0, -math.cos(rad(t)) * off, h)
    side = (math.cos(rad(t)), math.sin(rad(t)), 0.0)
    text = lambda c: smooth(0.30, 0.18, np.abs((c.y / 0.055) % 1 - 0.5)) * (np.sin(c.x * 70 + np.floor(c.y / 0.055) * 9) > -0.6) * smooth(0.030, 0.045, c.e)
    paper = K.surface(name, lambda u, v: np.stack([(lambda h, o: math.sin(rad(t)) * o + side[0] * (u - 0.5) * wide)(z - long * (1 - v), 0.735 + 0.05 * (1 - v) ** 2 + 0.012 * np.sin(v * 9)), -math.cos(rad(t)) * (0.735 + 0.05 * (1 - v) ** 2 + 0.012 * np.sin(v * 9)) + side[1] * (u - 0.5) * wide, z - long * (1 - v)], -1), 3, 6, PARCHMENT, thick=0.014, rims="btlr", back=True, layers=lambda c, h: [(0.8 * text(c), A.BLACK)])
    return [paper, disc(name + "Wax", at(z, 0.765), at(0.0, 1.0), 0.075, [(1, -0.03), (0.88, 0.030), (0.62, 0.018), (0, 0.022)], WAX, 9, edge=lambda g: 1 + 0.07 * np.sin(np.radians(g) * 5))]


PARCHMENT = K.Tone("#C9BB98", "#EFE6CC", "#6E6046", rough=0.85, metal=0.0, streak=0.03, mottle=0.16, shine=0.05, edge=0.4)
WAX = K.Tone("#8E2028", "#D8606A", "#3A0A10", rough=0.40, metal=0.0, streak=0.0, mottle=0.08, shine=0.35, edge=0.4)


def inquisitor_arm(left=False):
    s = L.tailored(9.0, 1)
    parts = [L.leather_sleeve(COAT)]
    if not left:
        return parts + [cap(COAT, lambda c: s["relief"](c) + 0.010 * rim_of(c, 0.030, "b"), lambda c, h: [(rim_of(c, 0.030, "b"), RED)], 0.36, 0.015), *[arm_plate(f"Lame{i}", IRON, [(z, 0.660 - 0.014 * i, 0.650 - 0.014 * i), (z + 0.17, 0.645 - 0.014 * i, 0.635 - 0.014 * i)], half=78, relief=lambda c: 0.014 * rim_of(c, 0.026, "b") - 0.012 * runes(c, 0.085, 0.080, 5), layers=lambda c, h: [(0.8 * runes(c, 0.085, 0.080, 5), A.BLACK), (rim_of(c, 0.022, "b"), RED)]) for i, z in enumerate((0.24, 0.10))]]
    # the sword arm's opposite: a short cape in three stiff folds, with an iron edge
    folds = lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 7)) * smooth(0.95, 0.4, c.v)
    return parts + [cap(COAT, folds, lambda c, h: [(rim_of(c, 0.034, "b"), IRON)], -0.06, 0.05, low=lambda th: L.CLEAR(th) - 0.24 * np.clip(1 - near(th, 90) / 85, 0, 1)), *oath("Oath0", 90, 0.42, 0.62, 0.20), *oath("Oath1", 66, 0.34, 0.44, 0.17), *oath("Oath2", 113, 0.36, 0.50, 0.17)]


def inquisitor_bracer():
    guard = forearm(COAT, lambda c: 0.012 * rim_of(c, 0.028) + 0.010 * (noise(c.x, c.y, 1.4, 4) - 0.5), lambda c, h: [(rim_of(c, 0.028), RED)], 0.20)
    return [*Y.under(COAT), Y.drum(A.ELBOW, COAT), guard] + [limb(f"Strap{i}", [(z, 0.596 + 0.02 * i, 0.596 + 0.02 * i), (z + 0.09, 0.602 + 0.02 * i, 0.602 + 0.02 * i)], FULL, 14, us=A.BOX, vs=2, tone=GLOVE, rims="bt", back=True, thick=0.03) for i, z in enumerate((-0.36, -0.10))] + [disc(f"Buckle{i}", (0.632 + 0.02 * i, 0, z + 0.045), (1, 0, 0), 0.062, [(1, -0.01), (0.9, 0.024), (0.6, 0.024), (0.5, 0.006), (0, 0.006)], IRON, 4) for i, z in enumerate((-0.36, -0.10))]


def inquisitor_cuisse():
    return [Y.hose(LINEN, relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def inquisitor_greave():
    """Boots over the knee, buckled five times up the outside."""
    parts = [Y.hose(LINEN, True), Y.drum(A.KNEE, COAT), shin(COAT, lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5), None, 0.0, "Boot"), limb("Top", [(0.10, 0.585, 0.615), (0.34, 0.600, 0.650), (0.60, 0.598, 0.630)], (-120, 120), 9, us=13, vs=4, tone=COAT, rims="btlr", back=True, thick=0.04, relief=lambda c: 0.012 * rim_of(c, 0.030, "tlr"), layers=lambda c, h: [(rim_of(c, 0.026, "t"), RED)])]
    return parts + [disc(f"Buckle{i}", (0.592, -0.02, z), (1, 0, 0), 0.055, [(1, -0.01), (0.9, 0.024), (0.6, 0.024), (0.5, 0.006), (0, 0.006)], IRON, 4) for i, z in enumerate((-0.66, -0.46, -0.26, -0.06))]


# ===================================================================================== Viatic Pilgrim
SAND, BROWN, BRASS, SAGE = Z.VI_SAND, Z.VI_BROWN, Z.VI_BRASS, Z.VI_COAT.lining
STRAW = K.Tone("#B8965A", "#E8CF98", "#6A4E28", rough=0.8, metal=0.0, streak=0.0, mottle=0.10, shine=0.02, edge=0.6)
RUST = replace(SAND, base="#8A4E34", light="#B87A58")


def woven_straw(c):
    k = np.floor(c.y / 0.055)
    return 0.020 * np.abs(np.sin(c.x * 46 + np.pi / 2 * (k % 2))) * np.abs(np.sin(c.y / 0.055 * np.pi)) ** 0.5


def pilgrim_helm():
    """A wide cone of plaited straw, tied down with a sage scarf; a keepsake from every waystation hangs from its edge."""
    r = lambda z: float(np.interp(z, [0.20, 0.44, 0.74, 1.00], [1.17, 0.93, 0.46, 0.05]))
    cone = limb("Cone", [(0.185, 1.180, 1.150), (0.215, 1.165, 1.135), (0.44, 0.930, 0.905), (0.74, 0.480, 0.470), (0.96, 0.120, 0.120), (1.00, 0.004, 0.004)], FULL, 2.0, us=33, vs=[0, 0.05, 0.22, 0.42, 0.62, 0.82, 0.95, 1], tone=STRAW, at=(0, 0.10), rims="b", back=True, thick=0.045, relief=lambda c: woven_straw(c) + 0.020 * smooth(0.055, 0.045, c.eb), layers=lambda c, h: [(smooth(0.055, 0.045, c.eb), BROWN), (0.8 * smooth(0.016, 0.010, np.abs(c.eb - 0.30)), RUST), (0.8 * smooth(0.016, 0.010, np.abs(c.eb - 0.36)), SAGE)])
    parts = [cone, disc("Tip", (0, 0.10, 0.985), (0, 0.02, 1), 0.085, [(1, -0.03), (0.85, 0.03), (0, 0.06)], BRASS, 10, up=(0, 1, 0))]
    parts.append(limb("Seat", [(0.18, 0.775, 0.715), (0.34, 0.790, 0.735), (0.50, 0.760, 0.710)], FULL, 2.2, us=17, vs=3, tone=BROWN, at=SNUG, rims="b", back=True, thick=0.04, low=Y.nape(0.05)))
    fold = lambda c: 0.026 * np.abs(np.sin(c.v * 8 + 0.8 * np.sin(c.x * 3)))
    for s in (-1, 1):  # the scarf goes over the hat's seat, down past the ears and knots under the chin
        parts.append(K.ribbon(f"Tie{s}", [tuple(W.skin(s * 84, 0.40, 0.035)), tuple(W.skin(s * 82, 0.05, 0.055)), (s * 0.67, -0.24, -0.38), (s * 0.36, -0.64, -0.62), (s * 0.05, -0.73, -0.70)][::s], lambda u: 0.24 - 0.02 * np.cos(np.asarray(u) * 6), SAGE, across=(0, -1, 0.15), us=13, vs=4, bow=0.03, thick=0.025, rims="bt", back=True, relief=fold))
    parts.append(disc("Knot", (0.02, -0.745, -0.69), (0, -1, -0.1), 0.095, [(1, -0.06), (0.9, 0.030), (0.5, 0.070), (0, 0.065)], SAGE, 9, relief=lambda c: 0.018 * np.abs(np.sin(c.u * 14 + c.v * 5))))
    for i, t in enumerate((-166, -140, -114, -90, -66, 66, 90, 114, 140, 166)):
        parts += Z.charm(f"Charm{i}", Z.CHARMS[i % 8], (1.13 * math.sin(rad(t)), 0.10 - 1.10 * math.cos(rad(t)), 0.20), 0.09 + 0.05 * (i % 3))
    parts.append(disc("Badge", (0, -0.905, 0.43), (0, -1, 0.75), 0.115, [(1, -0.02), (0.92, 0.030), (0.7, 0.030), (0.62, 0.012), (0, 0.016)], BRASS, 12))
    parts.append(disc("BadgeStone", (0, -0.912, 0.436), (0, -1, 0.75), 0.062, [(1, 0.0), (0.75, 0.034), (0, 0.048)], A.GEM, 10))
    return parts


def shawl_edge(tone):
    knot = lambda c: smooth(0.090, 0.082, c.eb) * smooth(0.12, 0.20, np.abs((c.x / 0.075) % 1 - 0.5))
    return dict(relief=lambda c: 0.020 * np.abs(np.sin(c.y * 13 + 0.6 * np.sin(c.x * 2.4))) + 0.010 * knot(c), layers=lambda c, h: [(0.9 * smooth(0.012, 0.007, np.abs(c.eb - 0.12)), tone), (0.75 * knot(c), tone), (0.55 * smooth(0.010, 0.006, np.abs(c.eb - 0.19)), tone)])


def pilgrim_torso():
    """Three shawls over one another, sand, rust and sage, pinned on one shoulder with a brass way-token."""
    parts = [Y.bodice(SAND, relief=lambda c: 0.014 * np.abs(np.sin(c.u * math.pi * 26))), Y.neck(SAGE, 0.86)]
    tilt = lambda a, deep: (lambda th: deep * np.sin(np.radians(np.asarray(th) + a)))
    for i, (tone, foot, out, a, deep, e) in enumerate(((SAND, -0.16, 0.055, 0, 0.22, SAGE), (RUST, 0.16, 0.080, 180, 0.20, STRAW), (SAGE, 0.44, 0.105, 0, 0.14, SAND))):
        parts.append(L.fitted(f"Shawl{i}", tone, out, foot, 0.82, rims="b", low=tilt(a, deep), **shawl_edge(e)))
    parts.append(L.soft_collar(SAGE))
    parts += [disc("Token", body(0.46, 0.56, 0.16), (0.35, -1, 0.1), 0.145, [(1, -0.03), (0.94, 0.036), (0.74, 0.040), (0.66, 0.014), (0, 0.018)], BRASS, 16), disc("TokenStone", body(0.46, 0.56, 0.172), (0.35, -1, 0.1), 0.080, [(1, 0.0), (0.75, 0.036), (0, 0.052)], A.GEM, 10)]
    parts.append(L.sash(RUST, tall=0.28))
    parts.append(Y.yoke(SAND))
    parts.append(roll("Strap", [body(-0.62, 0.74, 0.115), body(-0.20, 0.30, 0.140), body(0.30, -0.20, 0.110), body(0.62, -0.52, 0.10)], 0.034, BROWN, us=11, sides=6))
    bag = limb("Satchel", [(-0.18, 0.215, 0.115), (0.06, 0.225, 0.125), (0.18, 0.200, 0.110)], FULL, 5, us=13, vs=3, tone=BROWN, rims="bt", back=True, thick=0.03, relief=R.sewn, layers=R.SEWN)
    bag.moves.append(lambda q: q + np.array((0.74, -0.44, -0.66)))
    parts += [bag, disc("BagClasp", (0.74, -0.585, -0.62), (0, -1, 0), 0.050, [(1, -0.01), (0.85, 0.024), (0, 0.032)], BRASS, 9)]
    parts.append(roll("Mat", [(-0.52, 0.72, -0.34), (0.52, 0.72, -0.34)], 0.135, SAGE, us=[0, 0.02, 0.2, 0.5, 0.8, 0.98, 1], sides=10, relief=lambda c: 0.010 * np.sin(c.y * 50)))
    parts += [disc(f"MatEnd{s}", (s * 0.52, 0.72, -0.34), (s, 0, 0), 0.140, [(1, 0.0), (0.7, 0.016), (0, 0.010)], SAGE, 10, relief=lambda c: 0.012 * np.sin(c.v * 24 + c.u * 6.28)) for s in (-1, 1)]
    parts += [K.ribbon(f"MatStrap{s}", [(s * 0.30, 0.60, -0.48), (s * 0.30, 0.82, -0.44), (s * 0.30, 0.865, -0.30), (s * 0.30, 0.74, -0.195), (s * 0.30, 0.60, -0.20)], 0.075, BROWN, across=(1, 0, 0), us=9, vs=2, thick=0.02, rims="bt", back=True) for s in (-1, 1)]
    for i, x in enumerate((-0.52, -0.38, -0.24)):
        parts += Z.charm(f"Charm{i}", i, (x, body(x, -0.44, 0.09)[1] - 0.02, -0.52), 0.10 + 0.05 * (i == 1))
    return parts


def pilgrim_pauldron():
    a, b = ({key: flat_top(paint) for key, paint in shawl_edge(tone).items()} for tone in (SAGE, STRAW))
    return [Y.sleeve(SAND), Y.full("Sleeve", [(-0.62, 0.566, 0.566), (-0.34, 0.625, 0.620), (0.10, 0.600, 0.595), (0.36, 0.560, 0.560)], SAND, 0.03, 11, 0.040),
            limb("Shawl", [(-0.02, 0.665, 0.655), (0.30, 0.660, 0.650), (0.60, 0.610, 0.605), (0.76, 0.42, 0.42), (0.800, 0.004, 0.004)], FULL, 4.5, us=21, vs=6, tone=SAND, rims="b", back=True, thick=0.03, low=lambda th: 0.30 * A.window(th, -90, 50, 24) - 0.16 * np.clip(1 - near(th, 90) / 80, 0, 1), **a),
            limb("Over", [(0.30, 0.690, 0.680), (0.52, 0.665, 0.660), (0.70, 0.56, 0.56), (0.80, 0.34, 0.34), (0.835, 0.004, 0.004)], FULL, 4.0, us=21, vs=6, tone=RUST, rims="b", back=True, thick=0.03, low=lambda th: 0.10 * A.window(th, -90, 50, 24) - 0.10 * np.clip(1 - near(th, 60) / 70, 0, 1), **b)]


def pilgrim_bracer():
    wrap = lambda c: 0.024 * np.abs(np.sin((c.y + 0.16 * (c.u - 0.5)) * 26)) ** 0.6
    return [*Y.under(SAND), Y.drum(A.ELBOW, SAND), forearm(BROWN, wrap, None, 0.0), limb("Cord", [(-0.12, 0.606, 0.606), (-0.06, 0.612, 0.612)], FULL, 14, us=A.BOX, vs=2, tone=SAGE, rims="bt", back=True, thick=0.03), *[p for i, y in enumerate((-0.10, 0.10)) for p in Z.charm(f"Charm{i}", 1 - i, (0.640, y, -0.09), 0.04)]]


def pilgrim_cuisse():
    return [Y.hose(replace(SAND, base="#6A5A44")), Y.full("Trouser", [(-0.70, 0.560, 0.565), (-0.36, 0.600, 0.605), (0.10, 0.585, 0.590), (0.42, 0.550, 0.555)], replace(SAND, base="#6A5A44"), 0.02, 11, 0.030)]


def pilgrim_greave():
    """Walking boots, bound to the knee, with thick cuffs of felt."""
    wrap = lambda c: 0.022 * np.abs(np.sin((c.y + 0.10 * np.sin(c.u * 2 * math.pi)) * 22)) ** 0.6
    under = replace(SAND, base="#6A5A44")
    cuff = limb("Cuff", [(-0.04, 0.605, 0.630), (0.10, 0.628, 0.655), (0.24, 0.600, 0.622)], FULL, 11, us=A.BOX, vs=4, tone=SAGE, rims="bt", back=True, thick=0.05, relief=lambda c: 0.022 * np.abs(np.sin(c.u * math.pi * 26)))
    return [Y.hose(under, True), Y.drum(A.KNEE, under), shin(BROWN, wrap, None, 0.0, "Boot"), cuff]


# ===================================================================================== Leviathan Bone
BONE, HIDE, ROPE = Z.LE_BONE, Z.LE_HIDE, Z.LE_ROPE
SKIN = replace(HIDE, base="#4E7E7A", light="#9ED0C4")
FOAMY = replace(BONE, base="#DAD0B4")


def oiled(c):
    return 0.016 * (noise(c.x, c.y, 1.3, 6) - 0.5)


def bone_roll(name, path, r, us=11, sides=7):
    return roll(name, path, lambda u: r * np.interp(u, [0, 0.10, 0.5, 0.9, 1], [1.25, 0.95, 0.85, 0.70, 0.10]), BONE, us=us, sides=sides, relief=lambda c: 0.5 * Z.boned(c))


def leviathan_helm():
    """A hood of the beast's own scaled skin, clasped by four pairs of its ribs; its back fin stands on it from brow to nape, eight bones with the skin still between them."""
    points = lambda th: 0.10 * np.abs(np.sin(np.radians(np.asarray(th)) * 5))
    cut = lambda th: -0.74 * smooth(64, 92, near(th, 0)) + 0.02 + points(th) * smooth(92, 120, near(th, 0))

    def skin(c):
        c.k = shingle(c, 0.200, 0.100, 0.9) * smooth(0.80, 0.62, c.v)
        return 0.034 * c.k + 0.5 * oiled(c)
    cap_ = limb("Hat", [(0.250, 0.785, 0.728), (0.42, 0.775, 0.722), (0.60, 0.690, 0.648), (0.74, 0.490, 0.470), (0.805, 0.004, 0.004)], FULL, 2.3, us=[-180, -162, -144, -126, -110, -96, -84, -72, -62, -46, -30, -15, 0, 15, 30, 46, 62, 72, 84, 96, 110, 126, 144, 162, 180], vs=[0, 0.12, 0.26, 0.42, 0.58, 0.76, 0.9, 1], tone=HIDE, at=SNUG, rims="b", back=True, thick=0.045, low=cut,
                bulge=lambda th, z: 0.10 * smooth(60, 20, near(th, 180)) * smooth(0.10, -0.55, z), relief=skin, layers=lambda c, h: [(0.75 * smooth(0.86, 0.98, c.k), SKIN), (smooth(0.050, 0.040, c.eb), SKIN)])
    parts = [to_cheeks(cap_, 0.665, 64, 96, 0.15)]
    for s in (-1, 1):  # the ribs close round her head
        for i, (y, t, foot) in enumerate(((-0.34, 58, 0.02), (0.02, 86, -0.24), (0.40, 116, -0.34), (0.68, 146, -0.30))):
            way = [(s * 0.03, SNUG[1] + y * 0.80, 0.800 - 0.42 * y * y), W.skin(s * t, 0.60, 0.050), W.skin(s * t, 0.34, 0.070), W.skin(s * (t + 3), 0.06, 0.085 if i else 0.02), W.skin(s * (t + 1), foot, 0.075 if i else -0.005)]
            parts.append(roll(f"Rib{s}{i}", [tuple(q) for q in way], lambda u: np.interp(u, [0, 0.12, 0.6, 0.9, 1], [0.052, 0.046, 0.044, 0.028, 0.006]), BONE, us=9, sides=6, relief=lambda c: 0.006 * noise(c.x, c.y, 4, 3)))
    # the turned-up front, held by one tooth
    parts.append(limb("Turn", [(0.255, 0.815, 0.757), (0.36, 0.842, 0.784), (0.47, 0.838, 0.780)], (-76, 76), 2.3, us=13, vs=3, tone=SKIN, at=SNUG, rims="btlr", back=True, thick=0.04, sides=lambda v: 16 * v, high=lambda th: 0.05 * smooth(50, 0, near(th, 0)), relief=lambda c: oiled(c) + 0.010 * rim_of(c, 0.026), layers=lambda c, h: [(rim_of(c, 0.026), ROPE)]))
    tips, roots = [], []
    for i, (a, high) in enumerate(((-52, 0.40), (-33, 0.60), (-14, 0.74), (6, 0.80), (27, 0.76), (48, 0.66), (69, 0.52), (90, 0.36))):
        s, k = math.sin(rad(a)), math.cos(rad(a))
        root = np.array((0, SNUG[1] + 0.70 * s, 0.20 + 0.60 * k))
        lean = rad(a + 16)
        roots.append(root)
        tips.append(root + high * np.array((0, math.sin(lean), math.cos(lean))))
        mid = (root + tips[-1]) / 2 + np.array((0, 0.035, 0.02))
        parts.append(bone_roll(f"Ray{i}", [tuple(root), tuple(mid), tuple(tips[-1])], 0.050, 6, 6))
    f, g = K.PchipInterpolator(np.arange(8), np.array(roots)), K.PchipInterpolator(np.arange(8), np.array(tips))
    for s in (-1, 1):
        def web(u, v, s=s):
            q = (u if s > 0 else 1 - u) * 7
            dip = 1 - 0.20 * np.abs(np.sin(np.pi * q)) ** 0.8
            return f(q) + (g(q) - f(q)) * (v * 0.93 * dip)[..., None] + np.array((s * 0.016, 0, 0))
        parts.append(K.surface(f"Sail{s}", web, 29, 4, SKIN, thick=0.02, rims="t", relief=lambda c: 0.012 * np.sin(c.v * 9) + 0.010 * noise(c.x, c.y, 6, 3), layers=lambda c, h: [(0.7 * smooth(0.55, 1.0, c.v), HIDE), (0.55 * smooth(0.5, 0.8, noise(c.x, c.y, 5, 8)) * smooth(0.6, 0.2, c.v), FOAMY)]))
    parts.append(L.H.tusk("Tooth", [tuple(W.skin(-4, 0.26, 0.10)), tuple(W.skin(0, 0.38, 0.135)), tuple(W.skin(4, 0.52, 0.12))], 0.045, BONE))
    parts += [disc("Eye", tuple(W.skin(24, 0.37, 0.105)), out_at(24, 0.1), 0.070, [(1, -0.01), (0.75, 0.034), (0, 0.048)], A.GEM, 10), Z.rope("Lash", [tuple(W.skin(t, 0.255 + 0.015 * math.sin(t), 0.085)) for t in range(-72, 73, 18)], 0.026, 13)]
    return parts


def leviathan_torso():
    """Oilskin, belted with rope; over it the ribs of the beast, hung from its own backbone and open in front like a coat."""
    parts = [Y.bodice(HIDE, relief=oiled), Y.neck(HIDE, 0.88), L.fitted("Skin", HIDE, 0.045, -0.62, 0.82, relief=lambda c: 0.030 * shingle(c, 0.15, 0.075), layers=lambda c, h: [(0.35 * smooth(0.6, 1.0, c.s if hasattr(c, "s") else 0 * c.x), SKIN)])]
    for i, z in enumerate((0.60, 0.36, 0.12, -0.12, -0.36)):
        for s in (-1, 1):
            reach = (0.20, 0.14, 0.16, 0.22, 0.30)[i]
            way = [body(s * 0.05, z + 0.14, 0.10, True), body(s * 0.55, z + 0.10, 0.10, True), (s * (float(Y.girth(z + 0.05, 1, 0.085)) if z < 0.6 else 1.00), 0.0, z + 0.05), body(s * 0.66, z - 0.03, 0.105), body(s * reach, z - 0.12, 0.120)]
            parts.append(bone_roll(f"Rib{i}{s}", way, 0.066, 15))
    for i, z in enumerate((0.76, 0.56, 0.36, 0.16, -0.04, -0.24, -0.44)):  # the backbone
        at = np.array(body(0, z, 0.13, True))
        parts.append(disc(f"Spine{i}", tuple(at), (0, 1, 0), 0.115, [(1, -0.05), (0.85, 0.040), (0.45, 0.075), (0, 0.070)], BONE, 8, back=True, relief=Z.boned))
        parts.append(shard(f"Thorn{i}", tuple(at + (0, 0.04, 0.03)), tuple(at + (0, 0.20, 0.11)), 0.085, BONE, (0.99, 0, 0.1), thick=0.04, belly=0.3, back=True, rims="btlr"))
    parts.append(L.soft_collar(SKIN, r=0.085))
    parts += [Y.roll_round(f"Rope{i}", -0.50 - 0.085 * i, 0.075, 0.050, ROPE, relief=lambda c: 0.016 * np.sin(c.y * 46 + c.v * 6.28 * 2)) for i in range(3)]
    parts += [Z.rope(f"End{i}", [body(0.26, -0.52, 0.12), (0.30 + 0.05 * i, -0.72, -0.78), (0.26 + 0.12 * i, -0.76, -1.08 - 0.12 * i)], 0.034, 7) for i in range(2)]
    parts.append(disc("Knot", body(0.26, -0.55, 0.13), (0.2, -1, 0), 0.090, [(1, -0.05), (0.9, 0.035), (0.5, 0.070), (0, 0.065)], ROPE, 9, relief=lambda c: 0.018 * np.abs(np.sin(c.u * 18 + c.v * 5))))
    gem = body(0, 0.66, 0.10)
    parts += [L.H.tusk("Fang", [(-0.24, gem[1] + 0.02, 0.76), (0, gem[1] - 0.02, 0.62), (0.24, gem[1] + 0.02, 0.76)], 0.055, BONE), disc("Pearl", (0, gem[1] - 0.06, 0.63), (0, -1, 0), 0.080, [(1, -0.01), (0.75, 0.040), (0, 0.056)], A.GEM, 10)]
    return parts + [Y.yoke(HIDE, relief=oiled)]


def leviathan_pauldron():
    """A shoulder of overlapping bone plates like a turtle's, roped on."""
    e = lambda c: Z.boned(c) + 0.018 * rim_of(c, 0.040, "b")
    return [Y.sleeve(HIDE, relief=oiled), cap(BONE, e, lambda c, h: [(0.6 * smooth(0.030, 0.0, c.eb), ROPE)], 0.34, 0.035), arm_plate("Second", BONE, [(0.02, 0.690, 0.680), (0.20, 0.690, 0.680), (0.36, 0.660, 0.650)], e, None, lambda th: -0.09 * np.clip(1 - near(th, 90) / 50, 0, 1), 80), Z.rope("Lash", [(0.60 * math.sin(rad(t)) * 1.03, -0.60 * math.cos(rad(t)) * 1.03, -0.16) for t in range(0, 181, 30)], 0.030, 11), L.H.tusk("Spur", [(0.52, 0.0, 0.70), (0.70, 0.02, 0.84), (0.78, 0.10, 1.00)], 0.075, BONE)]


def leviathan_bracer():
    slats = [limb(f"Slat{i}", [(-0.44, 0.585, 0.585), (-0.10, 0.605, 0.605), (0.20, 0.605, 0.610)], (90 + t - 15, 90 + t + 15), 10, us=4, vs=4, tone=BONE, rims="btlr", back=True, thick=0.045, relief=lambda c: Z.boned(c) + 0.014 * rim_of(c, 0.03, "btlr"), sides=lambda v: 5 * abs(2 * v - 1) ** 3) for i, t in enumerate((-68, -34, 0, 34, 68))]
    return [*Y.under(HIDE, relief=oiled), Y.drum(A.ELBOW, HIDE), *slats, *[limb(f"Bind{i}", [(z, 0.628, 0.628), (z + 0.06, 0.632, 0.632)], FULL, 11, us=A.BOX, vs=3, tone=ROPE, rims="bt", back=True, thick=0.03, relief=lambda c: 0.012 * np.sin(c.x * 40 + c.y * 60)) for i, z in enumerate((-0.32, 0.02))]]


def leviathan_cuisse():
    return [Y.hose(HIDE, relief=lambda c: oiled(c) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def leviathan_greave():
    e = lambda c: Z.boned(c) + 0.016 * rim_of(c, 0.036, "btlr") + ridge(np.abs(c.P[..., 0]), 0.05, 0.026)
    return [Y.hose(HIDE, True, relief=oiled), Y.drum(A.KNEE, HIDE), shin(HIDE, lambda c: 0.024 * shingle(c, 0.16, 0.08), None, 0.0, "Boot"), limb("Shin", [(-0.64, 0.560, 0.590), (-0.20, 0.590, 0.640), (0.20, 0.590, 0.650), (0.50, 0.560, 0.610)], (-34, 34), 6, us=7, vs=6, tone=BONE, rims="btlr", back=True, thick=0.05, sides=lambda v: 20 * abs(2 * v - 1) ** 2.4, relief=e), *[limb(f"Bind{i}", [(z, 0.615, 0.655), (z + 0.06, 0.618, 0.658)], FULL, 10, us=A.BOX, vs=2, tone=ROPE, rims="bt", back=True, thick=0.03, relief=lambda c: 0.012 * np.sin(c.x * 40 + c.y * 60)) for i, z in enumerate((-0.30, 0.02))]]


# ===================================================================================== StormWall
OAK = K.Tone("#54402E", "#9A7C5C", "#241A12", rough=0.85, metal=0.0, streak=0.10, mottle=0.14, shine=0.03, edge=0.5)
STONE, COPPER, REDCU, WOOL = Z.SW_STONE, Z.SW_COPPER, Z.SW_RED, Z.STORMWALL.cloth


def tiled(c):
    return Z.tiled(c)


def gutter(sides="b", wide=0.040):
    return lambda c, h: [(rim_of(c, wide, sides), REDCU)]


def storm_helm():
    """Her hood is a roof: two slopes of copper tiles meet in a ridge over her head, their eaves come down beside the face; a swallow vane turns on the gable."""
    y0 = SNUG[1]
    long = (-0.70, 0.84)  # the roof's front and back edge
    parts = []
    for s in (-1, 1):
        def slope(u, v, s=s):  # v: eave .. ridge, u: front .. back
            q = u if s > 0 else 1 - u
            x = np.interp(v, [0, 0.30, 0.62, 1], [0.985, 0.900, 0.660, 0.0])
            z = np.interp(v, [0, 0.30, 0.62, 1], [-0.50, 0.12, 0.62, 1.06]) + 0.045 * np.cos(np.pi * (2 * q - 1)) * -1 * v
            near_face = np.interp(v, [0, 0.30, 0.62, 1], [-0.42, -0.50, -0.64, -0.71])
            yy = near_face + (long[1] - near_face) * q
            x = x * (1 - 0.12 * smooth(0.55, 1.0, q))
            return np.stack([s * x, yy + y0 * 0, z - 0.10 * smooth(0.6, 1.0, q)], -1)
        parts.append(K.surface(f"Slope{s}", slope, 11, [0, 0.10, 0.22, 0.34, 0.48, 0.62, 0.76, 0.90, 1], COPPER, thick=0.06, rims="btlr", back=True, relief=tiled, layers=lambda c, h: [(np.maximum(rim_of(c, 0.045, "blr"), 0), REDCU)]))
    # the gable walls, in front a narrow arch over the brow, behind closed
    parts.append(to_cheeks(limb("Hood", [(-0.62, 0.800, 0.720), (-0.10, 0.785, 0.715), (0.36, 0.775, 0.710), (0.62, 0.690, 0.645), (0.76, 0.44, 0.42), (0.80, 0.004, 0.004)], FULL, 2.3, us=[-180, -150, -120, -95, -76, -62, -52, -40, -20, 0, 20, 40, 52, 62, 76, 95, 120, 150, 180], vs=8, tone=WOOL, at=(0, 0.0), rims="b", back=True, thick=0.04, low=lambda th: 0.94 * smooth(64, 54, near(th, 0)), relief=Y.cloth(0.02)), 0.645, 60, 92, 0.42))
    def shut(u, v):  # the wall behind, built of oak boards up to the ridge
        z = np.interp(v, [0, 1], [-0.52, 0.90])
        half = np.interp(z + 0.10, [-0.50, 0.12, 0.62, 1.04], [0.985, 0.900, 0.660, 0.0]) * 0.88 - 0.03
        return np.stack([-(2 * u - 1) * half, 0.785 + 0.03 * np.cos((u - 0.5) * np.pi), z], -1)
    board = lambda c: np.abs(((c.P[..., 0] / 0.20) + 0.5) % 1 - 0.5) * 0.20
    beam = lambda c: smooth(0.055, 0.045, np.abs(c.P[..., 2] - 0.30))
    parts.append(K.surface("Shut", shut, 11, [0, 0.3, 0.5, 0.7, 0.85, 1], OAK, thick=0.04, rims="b", back=True, relief=lambda c: -0.022 * smooth(0.016, 0.006, board(c)) * (1 - beam(c)) + 0.022 * beam(c) + 0.012 * (noise(c.P[..., 0] * 5, c.P[..., 2], 2.5, 4) - 0.5), layers=lambda c, h: [(rim_of(c, 0.040, "b"), REDCU)]))
    front = lambda u, v: np.stack([(2 * u - 1) * 0.66 * (1 - v), np.full_like(u, -0.655) + 0.10 * np.abs(2 * u - 1) * (1 - v), 0.36 + 0.06 * np.abs(np.cos((u - 0.5) * np.pi)) * (1 - v) + 0.60 * v], -1)
    parts.append(K.surface("Gable", front, 9, 4, STONE, thick=0.04, rims="btlr", back=True, relief=lambda c: Z.granite(c) - 0.016 * smooth(0.45, 0.4, np.abs((c.y / 0.13) % 1 - 0.5)) * 0, layers=lambda c, h: [(rim_of(c, 0.030, "b"), REDCU)]))
    parts += [disc("LampRim", (0, -0.690, 0.58), (0, -1, 0.05), 0.115, [(1, -0.03), (0.94, 0.032), (0.74, 0.036), (0.64, 0.012), (0, 0.0)], REDCU, 14), disc("Lamp", (0, -0.698, 0.58), (0, -1, 0.05), 0.074, [(1, 0.0), (0.75, 0.034), (0, 0.050)], A.GEM, 10)]
    parts.append(roll("Ridge", [(0, -0.74, 1.045), (0, -0.30, 1.085), (0, 0.10, 1.08), (0, 0.50, 1.00), (0, 0.86, 0.90)], 0.052, REDCU, us=13, sides=7, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 14))))
    # the vane: a swallow on a rod
    parts += [roll("Rod", [(0, 0.10, 1.08), (0, 0.10, 1.32)], 0.022, REDCU, us=2, sides=6), roll("Bird", [(0, -0.20, 1.36), (0, -0.05, 1.36), (0, 0.14, 1.34), (0, 0.28, 1.34)], lambda u: np.interp(u, [0, 0.12, 0.4, 0.8, 1], [0.010, 0.050, 0.062, 0.030, 0.012]), COPPER, us=9, sides=7)]
    for s in (-1, 1):
        parts += [shard(f"Wing{s}", (s * 0.03, -0.05, 1.37), (s * 0.34, 0.20, 1.48), 0.17, COPPER, (-s * 0.2, 0, 1), thick=0.02, belly=0.3, rims="btlr", back=True, curl=0.04), shard(f"Tail{s}", (0, 0.24, 1.34), (s * 0.11, 0.48, 1.36), 0.070, COPPER, (0, 0, 1), thick=0.02, belly=0.4, rims="btlr", back=True)]
    return parts


def storm_torso():
    """A short jerkin of dark plate, and over it the upper half of the bell: two rounds of roof tiles from the collar to the elbow line."""
    parts = [Y.bodice(WOOL, relief=quilt(0.18)), Y.neck(WOOL, 0.88), L.fitted("Jerkin", STONE, 0.055, -0.60, 0.40, rims="b", relief=lambda c: Z.granite(c) + groove(np.abs(((c.P[..., 2] + 0.02) / 0.20) % 1 - 0.5) * 0.20, 0.014, 0.012) + groove(np.abs(((c.x + 0.16 * (np.floor(c.P[..., 2] / 0.20 + 0.1) % 2)) / 0.32) % 1 - 0.5) * 0.32, 0.012, 0.010))]
    for i, (foot, top, out) in enumerate(((0.02, 0.62, 0.115), (0.42, 0.84, 0.150))):
        parts.append(L.fitted(f"Tiles{i}", COPPER, out, foot, top, rims="b", back=True, thick=0.055, low=lambda th: -0.10 * np.clip(1 - near(th, 0) / 40, 0, 1) - 0.10 * np.clip(1 - near(th, 180) / 40, 0, 1), relief=tiled, layers=gutter()))
    parts.append(limb("Collar", [(0.80, 0.780, 0.650), (0.92, 0.740, 0.690), (1.02, 0.770, 0.730)], FULL, 2.6, us=21, vs=3, tone=STONE, rims="bt", back=True, thick=0.05, high=lambda th: -0.09 * np.clip(1 - near(th, 0) / 50, 0, 1), **edge(REDCU, 0.030, "bt")))
    bolt = [body(0.10, 0.34, 0.215), body(-0.05, 0.16, 0.205), body(0.07, 0.12, 0.205), body(-0.10, -0.16, 0.130)]
    parts += [roll("Bolt", bolt, lambda u: 0.040 * (1.15 - 0.9 * np.asarray(u)), REDCU, us=[0, 0.30, 0.36, 0.55, 0.62, 1], sides=5), disc("ClaspRim", body(0, 0.60, 0.22), (0, -1, 0.2), 0.125, [(1, -0.04), (0.94, 0.034), (0.72, 0.038), (0.64, 0.012), (0, 0.0)], REDCU, 14), disc("Clasp", body(0, 0.60, 0.232), (0, -1, 0.2), 0.080, [(1, 0.0), (0.75, 0.036), (0, 0.052)], A.GEM, 10)]
    return parts + [Y.yoke(WOOL, relief=quilt(0.18)), Y.ring("Belt", -0.60, 0.17, 0.090, Z.STORMWALL.leather, lip=0.0, rims="bt", back=True, thick=0.05, relief=R.sewn, layers=R.SEWN), disc("Buckle", body(0, -0.51, 0.13), (0, -1, 0), 0.115, [(1, -0.03), (0.94, 0.032), (0.68, 0.034), (0.60, 0.008), (0, 0.010)], REDCU, 4)]


def storm_pauldron():
    """The bell goes on over the arm: three rounds of tiles, each wider than the last."""
    parts = [Y.sleeve(WOOL, relief=quilt(0.18))]
    for i, (z, r) in enumerate(((-0.22, 0.715), (0.06, 0.685))):
        parts.append(arm_plate(f"Tiles{i}", COPPER, [(z, r + 0.035, r + 0.025), (z + 0.20, r, r - 0.01), (z + 0.36, r - 0.04, r - 0.05)], tiled, gutter(), lambda th: -0.03 * np.clip(1 - near(th, 90) / 60, 0, 1), 90))
    return parts + [cap(COPPER, tiled, gutter(), 0.34, 0.035), roll("Finial", [(0.40, 0, 0.82), (0.41, 0, 0.98), (0.41, 0, 1.06)], lambda u: np.interp(u, [0, 0.3, 0.5, 0.7, 1], [0.055, 0.025, 0.050, 0.040, 0.006]), REDCU, us=9, sides=7)]


def storm_bracer():
    e = edge(REDCU, 0.034, "bt")
    bolt = lambda c: smooth(0.022, 0.012, np.abs(c.x - (c.u[0, 0] * 0) - 0.0 - 0.09 * (2 * np.abs(((c.y + 0.1) / 0.34) % 1 - 0.5) * 2 - 1))) * smooth(0.05, 0.08, np.minimum(c.eb, c.et))
    return [*Y.under(WOOL, relief=quilt(0.18)), Y.drum(A.ELBOW, WOOL), forearm(STONE, lambda c: e["relief"](c) + 0.014 * bolt(c), lambda c, h: [(np.maximum(rim_of(c, 0.034, "bt"), bolt(c)), REDCU)], 0.16)]


def storm_cuisse():
    return [Y.hose(WOOL, relief=quilt(0.18)), Y.full("Trouser", [(-0.72, 0.565, 0.570), (-0.40, 0.605, 0.610), (0.10, 0.590, 0.595), (0.42, 0.552, 0.560)], WOOL, 0.02, 9, 0.030)]


def storm_greave():
    e = edge(REDCU, 0.034, "bt")
    tiles = limb("Tiles", [(-0.10, 0.610, 0.645), (0.10, 0.605, 0.650), (0.34, 0.595, 0.650), (0.52, 0.575, 0.610)], (-70, 70), 8, us=11, vs=5, tone=COPPER, rims="btlr", back=True, thick=0.05, sides=lambda v: 14 * v ** 2, relief=tiled, layers=gutter("btlr", 0.034))
    return [Y.hose(WOOL, True, relief=quilt(0.18)), Y.drum(A.KNEE, WOOL), shin(STONE, lambda c: e["relief"](c) + Z.granite(c), e["layers"], 0.0), tiles]


# ===================================================================================== Astorre Deepguard
DEEP, RUNE, FORGED, WARM = Z.AR_IRON, Z.AR_GOLD, Z.AR_STONE, Z.ASTORRE.cloth


def band_of(y, high, seed=0, rim="bt"):
    cut = lambda c: runes(c, y, high, seed) * smooth(0.045, 0.06, c.e)
    return dict(relief=lambda c: 0.014 * rim_of(c, 0.030, rim) - 0.020 * cut(c), layers=lambda c, h: [(np.maximum(rim_of(c, 0.030, rim), cut(c)), RUNE)])


def deep_helm():
    """The front of a dwarf hall worn as a crown: a stepped gable from ear to ear, dark steel before gold, the lit door in its middle; under it a golden mask covers cheeks and chin, its forged braids gathered on the breast."""
    parts = []
    walls = ((0, DEEP, 0.0, (0.50, 0.38, 0.26, 0.15), 1.0, 3), (1, FORGED, -0.075, (0.70, 0.56, 0.42, 0.28), 1.05, 5))
    for i, tone, back_, tall, wide, seed in walls:
        turns = [0, 15, 17, 36, 38, 60, 62, 96]  # the gable's steps, each a landing and a short sharp rise
        side_ = [k * wide for k in turns]
        lift = lambda th, side_=side_, tall=tall: np.interp(near(th, 0), side_, np.repeat(tall, 2))
        us_ = np.array(sorted({-k for k in side_} | set(side_) | {-76 * wide, 76 * wide, -49 * wide, 49 * wide, -27 * wide, 27 * wide}))

        def gate(u, v, us_=us_, lift=lift, back_=back_):
            th = np.interp(u, np.linspace(0, 1, len(us_)), us_)
            foot = 0.315 - 0.10 * smooth(40, 96, near(th, 0))
            root = W.skin(th, foot, 0.035 + back_)
            top = lift(th)
            lean = np.stack([-0.10 * np.sin(np.radians(th)), 0.16 * np.cos(np.radians(th)) + 0.02, np.ones_like(th)], -1)
            return root + lean * (top * v)[..., None]
        letters = lambda c, seed=seed: runes(c, 0.060, 0.115, seed) * smooth(0.03, 0.05, np.minimum(c.es, c.et))
        panel_ = lambda c: smooth(0.016, 0.008, np.abs(np.minimum(c.et, c.es) - 0.075)) * (c.y > 0.20)
        parts.append(K.surface(f"Gate{i}", gate, np.linspace(0, 1, len(us_)), [0, 0.45, 1], tone, thick=0.055, rims="btlr", back=True, relief=lambda c, letters=letters: 0.014 * letters(c) + 0.014 * rim_of(c, 0.030, "btlr") - 0.010 * panel_(c),
                               layers=lambda c, h, letters=letters: [(np.maximum(letters(c), rim_of(c, 0.030, "btlr")), RUNE)]))
    for s in (-1, 1):  # the hinges, where gable and mask meet over the ears
        parts.append(disc(f"Hinge{s}", tuple(W.skin(s * 86, 0.10, 0.030)), (s, 0, 0), 0.150, [(1, -0.06), (0.95, 0.035), (0.6, 0.050), (0.5, 0.030), (0, 0.040)], RUNE, 8, back=True))
    # the mask: from ear to ear below the eyes, a fine nose, a calm mouth line
    mouth = lambda c: smooth(0.012, 0.005, np.abs(c.P[..., 2] + 0.385 - 0.35 * c.P[..., 0] ** 2)) * smooth(0.20, 0.17, np.abs(c.P[..., 0]))
    tress = lambda c: smooth(0.30, 0.42, np.abs(c.P[..., 0]) + 0.5 * (c.P[..., 2] + 0.35))
    mask = limb("Mask", [(-0.665, 0.640, 0.665), (-0.46, 0.665, 0.690), (-0.24, 0.680, 0.690), (-0.12, 0.685, 0.680)], (-84, 84), 2.3, us=17, vs=7, tone=RUNE, rims="btlr", back=True, thick=0.04, high=lambda th: 0.10 * smooth(38, 84, near(th, 0)) + 0.10 * np.clip(1 - near(th, 0) / 9, 0, 1), bulge=lambda th, z: 0.050 * np.clip(1 - near(th, 0) / 11, 0, 1) * smooth(-0.34, -0.24, z),
                relief=lambda c: -0.016 * mouth(c) + 0.012 * rim_of(c, 0.028, "btlr") + 0.016 * tress(c) * np.abs(np.sin((c.P[..., 2] + 0.35 * np.abs(c.P[..., 0])) * 28)), layers=lambda c, h: [(0.8 * mouth(c), A.BLACK), (rim_of(c, 0.024, "btlr"), DEEP)])
    parts.append(mask)
    braid = lambda n, way, r: roll(n, way, lambda u: r * np.interp(u, [0, 0.1, 0.85, 0.92, 1], [0.7, 1.0, 0.80, 0.55, 0.85]), RUNE, us=15, sides=7, relief=lambda c: 0.32 * r * np.abs(np.sin(c.y * 13 + np.sin(c.v * 2 * math.pi) * 1.4)))
    for i, (x, zz) in enumerate(((0.16, -1.10), (0.40, -0.98), (0.62, -0.84))):
        for s in (-1, 1):
            y = -0.665 + 0.22 * x
            parts.append(braid(f"Braid{i}{s}", [(s * x * 0.92, y + 0.02, -0.58), (s * x, y - 0.085, -0.70), (s * x * 0.92, y - 0.17, -0.86), (s * x * 0.80, y - 0.20, zz)], 0.066 - 0.006 * i))
            parts.append(disc(f"Ring{i}{s}", (s * x * 0.80, y - 0.20, zz + 0.05), (0, 0, -1), 0.070, [(1, -0.05), (1, 0.03), (0.6, 0.045), (0, 0.045)], DEEP, 8, up=(0, 1, 0), back=True))
    door = np.array(W.skin(0, 0.52, 0.035)) + (0, 0.03, 0)
    parts += [disc("StoneRim", tuple(door), (0, -1, 0.16), 0.125, [(1, -0.03), (0.94, 0.034), (0.74, 0.038), (0.64, 0.012), (0, 0.0)], RUNE, 6), disc("Stone", tuple(door + (0, -0.008, 0)), (0, -1, 0.16), 0.080, [(1, 0.0), (0.75, 0.036), (0, 0.050)], A.GEM, 6)]
    return parts


def deep_torso():
    """Broad steps of forged stone with a marked waist: runes on every second one, a belt as tall as a hand is long."""
    parts = [Y.bodice(WARM, relief=quilt(0.18)), Y.neck(WARM, 0.80)]
    b = band_of(0.055, 0.15, 2, "bt")
    parts.append(L.fitted("Core", FORGED, 0.045, -0.60, 0.80, relief=lambda c: 0.012 * (noise(c.x, c.y, 5, 3) - 0.5)))
    for i, (foot, top, out, tone) in enumerate(((-0.24, 0.02, 0.080, DEEP), (0.00, 0.28, 0.115, FORGED), (0.26, 0.54, 0.145, DEEP), (0.52, 0.80, 0.115, FORGED))):
        bb = band_of(0.06, 0.15, 2 + i, "bt") if tone is DEEP else edge(RUNE, 0.030, "bt")
        drop = lambda th, i=i: -0.07 * np.clip(1 - near(th, 0) / 40, 0, 1)
        parts.append(L.fitted(f"Step{i}", tone, out, foot, top, rims="bt", back=True, thick=0.05, low=drop, high=drop, **bb))
    parts.append(limb("Collar", [(0.78, 0.800, 0.640), (0.92, 0.760, 0.700), (1.00, 0.750, 0.710)], FULL, 3.0, us=21, vs=3, tone=DEEP, rims="bt", back=True, thick=0.06, high=lambda th: -0.08 * np.clip(1 - near(th, 0) / 56, 0, 1), **edge(RUNE, 0.030, "bt")))
    parts.append(Y.ring("Belt", -0.66, 0.34, 0.105, Z.ASTORRE.leather, lip=0.0, rims="bt", back=True, thick=0.06, relief=lambda c: R.sewn(c), layers=R.SEWN))
    parts += [K.panel("Buckle", (0, body(0, -0.48, 0.150)[1], -0.48), [(-0.20, 0.17, 0.0), (-0.10, 0.235, 0.0), (0.10, 0.235, 0.0), (0.20, 0.17, 0.0)], RUNE, us=3, bow=0.02, rims="btlr", back=True, thick=0.06, relief=lambda c: 0.016 * rim_of(c, 0.034, "btlr")), disc("BuckleStone", (0, body(0, -0.48, 0.225)[1], -0.48), (0, -1, 0), 0.100, [(1, 0.0), (0.75, 0.042), (0, 0.060)], A.GEM, 6)]
    for s in (-1, 1):
        parts.append(K.panel(f"Loop{s}", (s * 0.52, body(s * 0.52, -0.48, 0.150)[1], -0.48), [(-0.18, 0.055, 0.0), (0.18, 0.055, 0.0)], RUNE, us=2, bow=0.0, rims="btlr", back=True, thick=0.05, vs=2))
    return parts + [Y.yoke(WARM, relief=quilt(0.18))]


def deep_pauldron():
    """Wide square steps, the lowest cut with runes."""
    a, b = band_of(0.050, 0.14, 4, "bt"), edge(RUNE, 0.030, "bt")
    low = arm_plate("Rune", DEEP, [(-0.12, 0.730, 0.715), (0.02, 0.735, 0.720), (0.14, 0.715, 0.700)], a["relief"], a["layers"], None, 90)
    mid = arm_plate("Mid", FORGED, [(0.10, 0.700, 0.690), (0.24, 0.705, 0.695), (0.36, 0.690, 0.680)], b["relief"], b["layers"], None, 92)
    top = limb("Top", [(0.32, 0.735, 0.715), (0.50, 0.740, 0.720), (0.62, 0.690, 0.670), (0.66, 0.560, 0.550), (0.76, 0.530, 0.520), (0.80, 0.44, 0.44), (0.815, 0.004, 0.004)], FULL, 7, us=A.BOX, vs=[0, 0.16, 0.30, 0.42, 0.54, 0.66, 0.8, 1], tone=DEEP, rims="b", back=True, thick=0.055, low=L.CLEAR, relief=lambda c: 0.014 * rim_of(c, 0.034, "b") + 0.010 * (noise(c.x, c.y, 5, 3) - 0.5), layers=lambda c, h: [(rim_of(c, 0.034, "b"), RUNE)])
    return [Y.sleeve(WARM, relief=quilt(0.18)), low, mid, top, disc("Boss", (0.34, 0, 0.815), (0.05, 0, 1), 0.140, [(1, -0.04), (0.94, 0.030), (0.70, 0.036), (0.60, 0.012), (0, 0.014)], RUNE, 6, up=(0, 1, 0)), disc("BossStone", (0.34, 0, 0.825), (0.05, 0, 1), 0.085, [(1, 0.0), (0.75, 0.036), (0, 0.050)], A.GEM, 6, up=(0, 1, 0))]


def deep_bracer():
    a = band_of(0.20, 0.17, 6, "bt")
    return [*Y.under(WARM, relief=quilt(0.18)), Y.drum(A.ELBOW, WARM), forearm(FORGED, a["relief"], a["layers"], 0.0, rows=((-0.47, 0.580, 0.580), (-0.14, 0.610, 0.610), (0.10, 0.625, 0.628))), limb("Step", [(-0.02, 0.655, 0.655), (0.12, 0.660, 0.660), (0.20, 0.640, 0.640)], (10, 170), 12, us=11, vs=3, tone=DEEP, rims="btlr", back=True, thick=0.05, **edge(RUNE, 0.028))]


def deep_cuisse():
    b = band_of(0.06, 0.14, 1, "btlr")
    return [Y.hose(WARM, relief=quilt(0.18)), limb("Plate", [(-0.40, 0.575, 0.585), (-0.20, 0.585, 0.600), (-0.12, 0.575, 0.590)], (-70, 116), 12, us=11, vs=3, tone=DEEP, rims="btlr", back=True, thick=0.045, **b), limb("Plate1", [(-0.14, 0.570, 0.580), (0.14, 0.565, 0.575)], (-70, 116), 12, us=11, vs=2, tone=FORGED, rims="btlr", back=True, thick=0.045, **edge(RUNE, 0.028))]


def deep_greave():
    a = band_of(0.10, 0.17, 7, "bt")
    return [Y.hose(WARM, True, relief=quilt(0.18)), Y.drum(A.KNEE, WARM), shin(FORGED, a["relief"], a["layers"], 0.0), limb("Step", [(-0.12, 0.625, 0.655), (0.04, 0.630, 0.665), (0.14, 0.615, 0.650)], (-80, 80), 11, us=11, vs=3, tone=DEEP, rims="btlr", back=True, thick=0.05, **edge(RUNE, 0.028)), limb("Knee", [(0.12, 0.600, 0.665), (0.34, 0.610, 0.690), (0.52, 0.590, 0.640)], (-44, 44), 9, us=[-44, -24, 0, 24, 44], vs=4, tone=DEEP, rims="btlr", back=True, thick=0.05, **edge(RUNE, 0.030))]


# =====================================================================================
BUILDERS = {
    "WallPaladinLady": dict(Helm=paladin_helm, Torso=paladin_torso, Pauldron=paladin_pauldron, Bracer=paladin_bracer, Glove=L.gloved(STRAP), Cuisse=paladin_cuisse, Greave=paladin_greave, Boot=shoes(STRAP)),
    "InquisitorLady": dict(Helm=inquisitor_helm, Torso=inquisitor_torso, Pauldron=inquisitor_arm, PauldronL=lambda: inquisitor_arm(True), Bracer=inquisitor_bracer, Glove=L.gloved(GLOVE), Cuisse=inquisitor_cuisse, Greave=inquisitor_greave, Boot=shoes(GLOVE)),
    "ViaticLady": dict(Helm=pilgrim_helm, Torso=pilgrim_torso, Pauldron=pilgrim_pauldron, Bracer=pilgrim_bracer, Glove=L.gloved(BROWN), Cuisse=pilgrim_cuisse, Greave=pilgrim_greave, Boot=shoes(BROWN)),
    "LeviathanLady": dict(Helm=leviathan_helm, Torso=leviathan_torso, Pauldron=leviathan_pauldron, Bracer=leviathan_bracer, Glove=L.gloved(replace(HIDE, base="#24393C")), Cuisse=leviathan_cuisse, Greave=leviathan_greave, Boot=shoes(replace(HIDE, base="#24393C"))),
    "StormWallLady": dict(Helm=storm_helm, Torso=storm_torso, Pauldron=storm_pauldron, Bracer=storm_bracer, Glove=L.gloved(Z.STORMWALL.leather), Cuisse=storm_cuisse, Greave=storm_greave, Boot=shoes(Z.STORMWALL.leather)),
    "AstorreLady": dict(Helm=deep_helm, Torso=deep_torso, Pauldron=deep_pauldron, Bracer=deep_bracer, Glove=L.gloved(Z.ASTORRE.leather), Cuisse=deep_cuisse, Greave=deep_greave, Boot=shoes(Z.ASTORRE.leather)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"WallPaladinLady": [("WallSurcoat", "#FFFFFF")], "InquisitorLady": [("SealCoat", "#FFFFFF"), ("SealCape", "#FFFFFF")], "ViaticLady": [("CoinSkirt", "#FFFFFF")], "LeviathanLady": [("OilSkirt", "#FFFFFF")], "StormWallLady": [("TileBell", "#FFFFFF")], "AstorreLady": [("RuneKilt", "#FFFFFF")]}
HAIR = {"WallPaladinLady": "deep", "InquisitorLady": "all", "ViaticLady": "cap", "LeviathanLady": "cap", "StormWallLady": "deep", "AstorreLady": "all"}
EARS_HIDDEN = ("WallPaladinLady", "ViaticLady", "LeviathanLady", "StormWallLady")
EARS_ONLY = ("InquisitorLady", "AstorreLady")
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
