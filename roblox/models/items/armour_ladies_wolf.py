"""The wolves, the female versions: her Wolf and Alpha Wolf.

Purpose: both wear the skinned wolf's head the owner chose (Dec 22), but here head and back are ONE hide that hangs on down the back.
Wolf = a tracker: a short grey coat, the wolf's forelegs knotted over her breast, fur leggings bound with thongs, the tail behind her knees.
Alpha Wolf = the pack leader: a long narrow black coat, the white hide trailing to the ankle, its fur lying over her left shoulder only.
Dependencies: armour_ladies_hunt.py (shared tailoring), wolf_heads.py through armour_hunt.py, lady_kit.py, panel_cloths.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES, HAIR, EARS_HIDDEN (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_hunt as H
import armour_ladies_hunt as L
import armour_ladies_road as R
import armour_mithral as M
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
from armour_smith import BOX, FULL, near
from plate import disc, groove, limb, noise, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
WOLF, ALPHA = H.PELTS["Wolf"], H.PELTS["AlphaWolf"]
WHITE = replace(ALPHA, fur=H.hair("#8E8A86"), tip=H.hair("#F4F0E8"))
FANG = replace(H.HORN, base="#E2D8C0", light="#F8F2E2", dark="#8A7A5C")
STEEL, SILVER = ALPHA.fit, replace(WOLF.fit, base="#B4B2B6", light="#F0EEF2", dark="#4A484E")


def lashing(name, z0, z1, a, b, turns, tone, r=0.022):
    """A thong wound round a limb in crossing turns; a, b = half width and depth at (z0, z1)."""
    made = []
    for way in (-1, 1):
        t = np.linspace(0, 1, 8 * turns + 1)
        turn = way * t * turns * 2 * math.pi
        x, y = np.sin(turn), -np.cos(turn)
        k = (np.abs(x) ** 8 + np.abs(y) ** 8) ** (-1 / 8)  # follows the square limb
        made.append(roll(f"{name}{way}", [(p * q * (a[0] + (a[1] - a[0]) * s), o * q * (b[0] + (b[1] - b[0]) * s), z0 + (z1 - z0) * s) for p, o, q, s in zip(x, y, k, t)], r, tone, us=len(t), sides=5))
    return made


# ===================================================================================== Wolf: the tracker
def wolf_torso():
    """A short leather coat over blue wool, the hide's forelegs crossed over the breast and tied with a thong."""
    p = WOLF
    parts = [Y.bodice(p.lining), Y.neck(p.lining, 0.84), L.fitted("Coat", p.coat, 0.050, -0.62, 0.82, **L.tailored(0.16, -1))]
    parts += L.buttons([(-0.16 + 0.045, z) for z in (0.02, -0.14, -0.30)], p.fit)
    parts += [H.pelt("Shoulders", [(0.26, 1.045, 0.775), (0.54, 1.040, 0.770), (0.78, 0.940, 0.720), (0.92, 0.780, 0.690)], (40, 320), p, us=31, n=4.4, ragged=0.17, size=0.26, sides=lambda v: 9 * (1 - v) ** 1.2)]
    parts[-1].rims = "blr"
    for s in (-1, 1):  # the forelegs: over the shoulders, crossed, the paws hanging
        k = 0.0 if s > 0 else 0.055
        way = [(s * 0.64, -0.60, 0.80), (s * 0.44, -0.735 - k, 0.60), (s * 0.18, -0.790 - k, 0.42), (-s * 0.08, -0.815 - k, 0.27), (-s * 0.21, -0.800 - k, 0.08), (-s * 0.25, -0.775 - k, -0.08)]
        parts.append(roll(f"Leg{s}", way, lambda u: np.interp(u, [0, 0.06, 0.35, 0.70, 0.84, 0.95, 1], [0.01, 0.120, 0.098, 0.072, 0.092, 0.080, 0.01]), p.fur, us=13, sides=8, **H.coat_of(p, p.tip, 0.15)))
        end = np.array(way[-1])
        for i, d in enumerate((-0.050, 0.0, 0.050)):
            parts.append(H.tusk(f"Claw{s}{i}", [tuple(end + (d, -0.055, 0.03)), tuple(end + (d * 1.25, -0.090, -0.05)), tuple(end + (d * 1.25, -0.055, -0.13))], 0.022, L.CLAW))
    knot = [(0.115 * math.cos(t), -0.895 - 0.012 * math.sin(2 * t), 0.335 + 0.085 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)]
    parts += [roll("Thong", knot, 0.026, R.CORD, us=9, sides=5, closed=True), *[roll(f"ThongEnd{s}", [(s * 0.02, -0.915, 0.26), (s * 0.05, -0.93, 0.14), (s * 0.08, -0.905, 0.02)], lambda u: 0.022 * (1.05 - 0.6 * u), R.CORD, us=4, sides=5) for s in (-1, 1)]]
    parts.append(Y.yoke(p.coat, **L.tailored(9.0)))
    parts.append(Y.ring("Belt", -0.585, 0.21, 0.080, p.trim, lip=0.0, rims="bt", back=True, thick=0.05, relief=R.sewn, layers=R.SEWN))
    parts += [disc("Buckle", (0.02, -0.590, -0.480), (0, -1, 0), 0.130, [(1, -0.04), (0.94, 0.036), (0.70, 0.040), (0.60, 0.006), (0, 0.010)], p.fit, 10)]
    parts.append(H.tusk("BuckleFang", [(0.08, -0.625, -0.39), (0.02, -0.655, -0.48), (-0.06, -0.62, -0.58)], 0.034, FANG))
    # a tracker's pouch on the left hip and a knife across the back
    pouch = limb("Pouch", [(-0.84, 0.125, 0.075), (-0.72, 0.150, 0.095), (-0.56, 0.130, 0.080)], FULL, 5, us=9, vs=4, tone=p.trim, rims="bt", relief=R.sewn, layers=R.SEWN, at=(0.60, -0.62, 0.0))
    return parts + [pouch, shard("PouchFlap", (0.60, -0.70, -0.53), (0.60, -0.735, -0.72), 0.27, p.coat, (0, -1, 0), thick=0.03, belly=0.3, rims="btlr")]


def wolf_pauldron():
    """A plain leather sleeve laced down the outside, under a cap of the hide."""
    p = WOLF
    lace = [roll(f"Lace{i}{s}", [(0.560, -s * 0.085, z), (0.590, 0, z - 0.045), (0.560, s * 0.085, z - 0.09)], 0.015, R.CORD, us=3, sides=4) for i, z in enumerate((-0.10, -0.23, -0.36)) for s in (-1, 1)]
    return [L.leather_sleeve(p.coat), *lace, H.pelt("Fur", [(0.16, 0.700, 0.690), (0.42, 0.695, 0.685), (0.66, 0.610, 0.605), (0.79, 0.42, 0.42), (0.835, 0.004, 0.004)], FULL, p, us=27, n=4.2, ragged=0.15, size=0.24, low=lambda th: 0.24 * A.window(th, -90, 50, 24))]


def wolf_bracer():
    p = WOLF
    cuff = limb("Cuff", [(-0.46, 0.556, 0.556), (-0.14, 0.584, 0.584), (0.08, 0.602, 0.608)], FULL, 14, us=BOX, vs=3, tone=p.trim, rims="bt", back=True, thick=0.045, relief=R.sewn, layers=R.SEWN)
    return [*Y.under(p.coat), Y.drum(A.ELBOW, p.lining), cuff, *lashing("Bind", -0.36, 0.00, (0.575, 0.606), (0.575, 0.610), 1, R.CORD)]


def wolf_cuisse():
    p = WOLF
    return [Y.hose(p.lining, relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5)), limb("Patch", [(-0.36, 0.540, 0.545), (0.02, 0.545, 0.560)], (-52, 52), 14, us=[-52, -44, -30, 0, 30, 44, 52], vs=3, tone=p.trim, rims="btlr", thick=0.03, relief=R.sewn, layers=R.SEWN)]


def wolf_greave():
    """Fur leggings turned hair side out and bound crosswise."""
    p = WOLF
    fur = H.pelt("Legging", [(-0.44, 0.560, 0.570), (-0.16, 0.590, 0.605), (0.12, 0.610, 0.630), (0.26, 0.570, 0.585)], FULL, p, us=25, n=8.0, ragged=0.08, size=0.20)
    return [Y.hose(p.lining, True), Y.drum(A.KNEE, p.lining), *L.boot(p.trim, 0.16), fur, *lashing("Thong", -0.40, 0.13, (0.590, 0.640), (0.600, 0.660), 2, R.CORD, 0.026)]


# ===================================================================================== Alpha Wolf: the leader of the pack
def alpha_torso():
    """A narrow black coat closed off centre, edged in silver thread; the white hide is pinned at the left shoulder, nine teeth across."""
    p = ALPHA
    parts = [Y.bodice(p.lining), Y.neck(p.lining, 0.84)]

    def coat(c):
        x, z, front = c.P[..., 0], c.P[..., 2], c.P[..., 1] < 0
        line = -0.06 - 0.38 * smooth(-0.10, 0.74, z)
        lap = front * smooth(line - 0.006, line + 0.006, x)
        c.edge = np.maximum(front * smooth(0.016, 0.009, np.abs(x - line - 0.040)), smooth(0.014, 0.008, np.abs(c.eb - 0.045)))
        dart = np.where(front, np.abs(np.abs(x - 0.02) - 0.52 - 0.10 * smooth(-0.45, 0.35, z)), np.minimum(np.abs(x), np.abs(np.abs(x) - 0.44 - 0.12 * smooth(-0.45, 0.35, z))))
        return 0.030 * lap + groove(dart, 0.016, 0.011) + 0.012 * c.edge + 0.016 * (noise(c.x, c.y, 1.5, 5) - 0.5)
    parts.append(L.fitted("Coat", p.coat, 0.050, -0.62, 0.86, relief=coat, layers=lambda c, h: [(0.85 * np.clip(c.edge, 0, 1), SILVER)]))
    for i, z in enumerate((0.40, 0.18, -0.04, -0.26)):  # fangs for toggles down the slanting edge
        x = -0.06 - 0.38 * float(smooth(-0.10, 0.74, z)) + 0.03
        parts.append(H.tusk(f"Toggle{i}", [L.chest(x + 0.11, z + 0.03, 0.095), L.chest(x, z, 0.118), L.chest(x - 0.12, z - 0.015, 0.085)], 0.034, FANG))
    # the white hide lies over the left shoulder and runs across the back
    hide = H.pelt("Hide", [(0.10, 1.060, 0.790), (0.40, 1.060, 0.795), (0.66, 1.010, 0.770), (0.84, 0.900, 0.720), (0.94, 0.780, 0.700)], (22, 292), WHITE, us=33, n=4.4, ragged=0.20, size=0.27, sides=lambda v: 9 * (1 - v) ** 1.2)
    hide.rims = "blr"
    parts.append(hide)
    # its strap: a chain from the pin on the left breast under the right arm
    chain = [L.chest(0.44, 0.52, 0.150), L.chest(0.20, 0.34, 0.110), L.chest(-0.12, 0.08, 0.105), L.chest(-0.46, -0.16, 0.105), L.chest(-0.80, -0.32, 0.110)]
    parts.append(roll("Chain", chain, 0.030, STEEL, us=17, sides=6, relief=lambda c: 0.016 * np.sin(c.y * 62)))
    pin = L.chest(0.44, 0.54, 0.175)
    parts += [disc("Pin", pin, (0.25, -1, 0.1), 0.135, [(1, -0.05), (0.94, 0.034), (0.74, 0.040), (0.64, 0.010), (0.30, 0.012), (0.26, 0.045), (0, 0.055)], SILVER, 14)]
    for i, t in enumerate((-38, 0, 38)):  # three claws from the pin, the leader's mark
        a = math.radians(t + 8)
        go = lambda r, o: (pin[0] + math.sin(a) * r, pin[1] - o, pin[2] - math.cos(a) * r)
        parts.append(H.tusk(f"PinClaw{i}", [go(0.10, 0.02), go(0.20, 0.055), go(0.33, 0.015)], 0.034, FANG))
    parts.append(Y.yoke(p.coat, relief=lambda c: 0.012 * (noise(c.x, c.y, 1.5, 5) - 0.5)))
    parts.append(limb("Collar", [(0.80, 0.690, 0.590), (0.94, 0.700, 0.640), (1.06, 0.735, 0.690)], (40, 320), 2.6, us=17, vs=3, tone=p.coat, rims="btlr", back=True, thick=0.045, relief=lambda c: 0.010 * smooth(0.016, 0.009, np.abs(c.et - 0.035)), layers=lambda c, h: [(0.85 * smooth(0.014, 0.008, np.abs(c.et - 0.035)), SILVER)]))
    # two narrow belts
    for i, z in enumerate((-0.44, -0.62)):
        parts.append(Y.ring(f"Belt{i}", z, 0.125, 0.078, p.trim, lip=0.0, rims="bt", back=True, thick=0.045, relief=lambda c: groove(np.abs(np.abs(c.y - c.height / 2) - 0.045), 0.009, 0.008)))
        parts.append(disc(f"Buckle{i}", (-0.10 + 0.16 * i, -0.592, z + 0.062), (0, -1, 0), 0.090, [(1, -0.04), (0.92, 0.034), (0.66, 0.036), (0.56, 0.008), (0, 0.010)], SILVER, 8))
    return parts


def alpha_arm(left=False):
    """Left: the white fur down to the elbow. Right: a small black cap with the three old scars, sewn shut in silver."""
    p = ALPHA
    parts = [L.leather_sleeve(p.coat)]
    if left:
        bay = lambda k: (lambda th: k * A.window(th, -90, 50, 24))
        return parts + [H.pelt("FurLow", [(-0.20, 0.690, 0.680), (0.10, 0.720, 0.705), (0.38, 0.690, 0.680)], FULL, WHITE, us=27, n=4.2, ragged=0.19, size=0.25, low=bay(0.36)),
                        H.pelt("Fur", [(0.22, 0.750, 0.735), (0.48, 0.725, 0.715), (0.68, 0.620, 0.615), (0.81, 0.42, 0.42), (0.860, 0.004, 0.004)], FULL, WHITE, us=27, n=4.2, ragged=0.16, size=0.25, low=bay(0.18))]

    def scars(c):
        y, z = c.P[..., 1], c.P[..., 2]
        c.sewn, cut = 0 * z, 0 * z
        for k in (-1, 0, 1):
            d = np.abs(y - 0.15 * k - 0.30 * (z - 0.44)) + 9 * (c.P[..., 0] < 0.2) + 9 * (np.abs(z - 0.45) > 0.13 - 0.02 * abs(k))
            c.sewn = np.maximum(c.sewn, smooth(0.052, 0.044, d) * (np.abs(z / 0.062 % 1 - 0.5) < 0.17))
            cut = np.maximum(cut, smooth(0.018, 0.006, d))
        return 0.018 * c.sewn - 0.022 * cut + groove(np.abs(c.eb - 0.05), 0.010, 0.008)
    return parts + [L.shoulder("Cap", p.trim, 0.26, 0.012, relief=scars, layers=lambda c, h: [(0.95 * c.sewn, SILVER)]), L.shoulder("Under", p.coat, 0.12, 0.0, relief=lambda c: groove(np.abs(c.eb - 0.045), 0.010, 0.008))]


def alpha_bracer():
    """A long narrow guard of blackened steel with three claws standing off the outside."""
    p = ALPHA
    guard = limb("Guard", [(-0.46, 0.560, 0.560), (-0.14, 0.588, 0.588), (0.10, 0.606, 0.612)], FULL, 14, us=BOX, vs=4, tone=STEEL, rims="bt", back=True, thick=0.045, high=lambda th: 0.22 * np.clip(1 - near(th, 90) / 50, 0, 1), relief=lambda c: 0.012 * smooth(0.030, 0.022, c.e) + groove(np.abs(c.e - 0.05), 0.010, 0.010) + 0.012 * (noise(c.x, c.y, 1.4, 5) - 0.5), layers=lambda c, h: [(0.9 * smooth(0.030, 0.024, c.e), SILVER)])
    return [*Y.under(p.coat), Y.drum(A.ELBOW, p.lining), guard, *[H.tusk(f"Claw{i}", [(0.600, y, 0.12), (0.690, y * 1.06, -0.04), (0.632, y * 1.02, -0.27)], 0.042, FANG) for i, y in enumerate((-0.17, 0.0, 0.17))]]


def alpha_cuisse():
    return [Y.hose(ALPHA.trim, relief=lambda c: 0.014 * (noise(c.x, c.y, 1.6, 4) - 0.5) + groove(np.abs(c.u - 0.75) * c.width, 0.012, 0.010))]


def alpha_greave():
    """Tall black boots, a shin plate drawn to a point over the knee."""
    p = ALPHA
    rise = lambda th: 0.16 * np.clip(1 - near(th, 0) / 40, 0, 1)
    shin = limb("Shin", [(-0.46, 0.566, 0.572), (-0.10, 0.584, 0.602), (0.20, 0.592, 0.612)], (-66, 66), 12, us=[-66, -56, -45, -30, -15, 0, 15, 30, 45, 56, 66], vs=4, tone=STEEL, rims="btlr", back=True, thick=0.04, high=rise, bulge=lambda th, z: 0.035 * np.exp(-(near(th, 0) / 16) ** 2), relief=lambda c: groove(np.abs(c.e - 0.045), 0.010, 0.010), layers=lambda c, h: [(0.9 * smooth(0.028, 0.022, c.e), SILVER)])
    return [Y.hose(p.trim, True), Y.drum(A.KNEE, p.trim), *L.boot(p.coat, 0.20), shin]


BUILDERS = {
    "WolfLady": dict(Helm=lambda: H.wolf_helm(WOLF, her=True), Torso=wolf_torso, Pauldron=wolf_pauldron, Bracer=wolf_bracer, Glove=L.gloved(WOLF.trim), Cuisse=wolf_cuisse, Greave=wolf_greave, Boot=lambda: H.shoes(WOLF)),
    "AlphaWolfLady": dict(Helm=lambda: H.alpha_helm(ALPHA, her=True), Torso=alpha_torso, Pauldron=alpha_arm, PauldronL=lambda: alpha_arm(True), Bracer=alpha_bracer, Glove=L.gloved(ALPHA.trim), Cuisse=alpha_cuisse, Greave=alpha_greave, Boot=lambda: H.shoes(ALPHA)),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = {"WolfLady": [("WolfCoat", "#FFFFFF"), ("WolfPelt", "#FFFFFF")], "AlphaWolfLady": [("AlphaCoat", "#FFFFFF"), ("AlphaPelt", "#FFFFFF")]}
HAIR = {"WolfLady": "deep", "AlphaWolfLady": "deep"}
EARS_HIDDEN = ("WolfLady", "AlphaWolfLady")
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
