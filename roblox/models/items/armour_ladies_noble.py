"""Silver, Gold, Platinum and Obsidian, the female versions: one wearer, one silhouette each (owner, Dec 22).

Purpose: Silver = a night watcher, a wide moon standing behind her neck over a narrow star coat; Gold = a temple champion, a fan of long
rays behind the head, gold legs beside a pleated panel; Platinum = an officer of the court, a low smooth cap with a net veil, a tailcoat of
shrinking scales; Obsidian = a walker of the glass desert, head wrap, long shards bound round the waist, all the glass on one shoulder.
Dependencies: lady_kit.py (the shared cloth, caps and breast), panel_cloths.py (their cloths), armour_noble.py, armour_smith.py, armour_cuts.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

import math
import sys
from dataclasses import replace
from pathlib import Path

import numpy as np

import armour_cuts as Q
import armour_noble as N
import armour_shapes as S
import armour_smith as A
import lady_kit as Y
from armour_shapes import lobe
from armour_smith import BOX, FULL, border, heading, near
from plate import disc, limb, noise, ridge, roll, shard, smooth

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cloth"))
import panel_cloths  # noqa: E402,F401  (adds the panel cloths to cloth_meshes)

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
WAIST = Y.WAIST
CLEAR = lambda th: 0.26 * A.window(th, -90, 44, 24)  # a shoulder cap is cut away toward the chest
POINT = lambda th: 0.22 * np.clip(1 - near(th, 90) / 58, 0, 1) ** 1.2  # a forearm plate climbs to a point on its outer side


def star(name, at, out, r, tone, points=8, deep=0.62, high=0.05, up=(0, 0, 1)):
    """A star with a ridge down every ray; every second ray is shorter."""
    def edge(a):
        k = np.round(np.asarray(a) / (180 / points)).astype(int)
        return np.where(k % 2 == 1, 1 - deep, np.where(k % 4 == 0, 1.0, 0.72))
    return disc(name, at, out, r, [(1, -0.01), (0.55, high * 0.7), (0, high * 1.6)], tone, points * 2, edge=edge, up=up)


# ===================================================================================== Silver: she keeps the night watch
SI, SI_DEEP, NIELLO = N.SI, N.SI_DEEP, N.NIELLO
NIGHT = replace(N.NIGHT, base="#2A2E42", light="#74809C", dark="#0C0E18")
INK = N.INK


def phases(c, y, spots):
    """The moon growing toward the middle of the breast and waning again, let into the plate in black; the full moon stands up. Sets c.ink."""
    c.ink, h = np.zeros_like(c.x), np.zeros_like(c.x)
    for x, r, bite in spots:
        d = np.hypot(c.x - x, c.y - y)
        face = smooth(r + 0.004, r - 0.004, d)
        if bite:
            c.ink = np.maximum(c.ink, face * smooth(r * 0.95 - 0.004, r * 0.95 + 0.004, np.hypot(c.x - x - bite, c.y - y)))
        else:
            h = h + 0.030 * np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
            c.ink = np.maximum(c.ink, smooth(0.012, 0.007, np.abs(d - r - 0.030)))
    return h - 0.010 * c.ink


def silver_helm():
    """A watchman's night cap: close on the head, drawn out behind into a slim tail that falls through the great moon, a star at its tip."""
    rows = [(0.27, 0.755, 0.702), (0.42, 0.742, 0.690), (0.56, 0.650, 0.610), (0.66, 0.450, 0.430), (0.78, 0.270, 0.255), (1.05, 0.175, 0.165), (1.38, 0.095, 0.090), (1.50, 0.004, 0.004)]

    def stars(c, h):  # sewn in rows, every row with as many stars as its round has room for
        round_ = 2 * math.pi * np.interp(c.v, np.linspace(0, 1, len(rows)), [0.7 * r[1] + 0.3 * r[2] for r in rows])
        out = np.zeros_like(c.x)
        for row, (y, count, r) in enumerate(((0.12, 16, 0.070), (0.22, 16, 0.040), (0.36, 12, 0.062), (0.50, 8, 0.045), (0.68, 6, 0.060), (0.88, 4, 0.045), (1.08, 3, 0.055), (1.26, 2, 0.040))):
            p = ((c.u * count + 0.5 * (row % 2)) % 1 - 0.5) * round_ / count
            out = np.maximum(out, smooth(1.0, 0.9, (np.abs(p) / r) ** 0.55 + (np.abs(c.y - y) / r) ** 0.55))
        return [(out, SI)]
    seam = lambda c: 0.008 * smooth(0.02, 0.0, np.abs((c.u * 4 + 0.5) % 1 - 0.5) * c.width / 4) + 0.006 * (noise(c.x, c.y, 2.2, 4) - 0.5)
    parts = [Y.swept(Y.cap("Cap", NIGHT, rows=rows, vs=[0, 0.10, 0.20, 0.30, 0.42, 0.55, 0.68, 0.80, 0.91, 1], relief=seam, layers=stars), 0.42, [(0, 0), (0.14, 0.05), (0.24, 0.35), (0.36, 0.95), (0.63, 1.90), (0.96, 2.60), (1.10, 2.70)], [(0, 0), (0.14, 0.04), (0.24, 0.16), (0.36, 0.26), (1.10, 0.26)])]
    parts.append(star("TipStar", tuple(parts[0].moves[-1](np.array((0, Y.SNUG[1], rows[-1][0]))) + np.array((0, 0.02, -0.04))), (0, 1, 0.12), 0.150, SI))
    parts.append(Y.circlet("Band", SI, tall=0.09, relief=lambda c: border(c, 0.018, 0.014, 0.010, "bt")[0], layers=lambda c, h: [(smooth(0.012, 0.007, np.abs(c.y - c.height / 2)), NIELLO)]))
    parts.append(star("BrowStar", (0, -0.620, 0.320), (0, -1, 0.05), 0.150, SI, high=0.028))
    parts.append(disc("Gem", (0, -0.655, 0.322), (0, -1, 0.05), 0.038, [(1, 0), (0.7, 0.025), (0, 0.035)], A.GEM, 8))
    return parts


def silver_torso():
    parts = [Y.bodice(NIGHT)]
    spots = ((-0.58, 0.070, 0.035), (-0.33, 0.095, 0.075), (0.0, 0.115, 0), (0.33, 0.095, -0.075), (0.58, 0.070, -0.035))

    def breast(c):
        rim, d = border(c, 0.030, 0.018, 0.012)
        return phases(c, 0.40, spots) + rim
    parts.append(Y.breast("Breast", 0, SI, breast, layers=INK))
    parts.append(Y.breast("Backplate", 180, SI_DEEP, lambda c: N.inlaid(c, c.x, c.y - 0.50, 0.26) + border(c, 0.030, 0.018, 0.012)[0], layers=INK, out=-0.01))
    # crescents round the waist, horns up, each thinner and closer than the one above; front and back pass each other at the sides
    for i, (z, deep, out) in enumerate(((-0.06, 0.215, 0.075), (-0.205, 0.195, 0.060), (-0.345, 0.175, 0.045))):
        for name, centre in (("Fore", 0), ("Hind", 180)):
            g = 0.012 if centre else 0.0
            curve = lambda th, m=centre: (near(th, m) / 100) ** 2
            parts.append(Y.ring(f"{name}{i}", z, deep, out + g, SI if i != 1 else SI_DEEP, span=(centre - 100, centre + 100), us=[centre + k for k in (-100, -80, -60, -40, -20, 0, 20, 40, 60, 80, 100)], rims="btlr", thick=0.035,
                                low=lambda th, f=curve: 0.16 * f(th) - 0.04, high=lambda th, f=curve: -0.03 * f(th) + 0.02, relief=lambda c: border(c, 0.026, 0.016, 0.011, "bt")[0]))
    parts.append(Y.yoke(NIGHT))
    parts.append(Y.ring("Belt", -0.555, 0.155, 0.050, NIELLO, lip=0.0, rims="bt", layers=lambda c, h: [(smooth(0.030, 0.022, np.minimum(c.eb, c.et)), SI)]))
    parts.append(star("Buckle", (0, -0.500, -0.475), (0, -1, 0), 0.150, SI))
    # the great moon behind her neck: low and wide, both horns end beside the cheeks
    for f in (-1, 1):
        parts.append(Q.crescent(f"GreatMoon{f}", SI, 1.07, 128, 0.170, (0, 0.745 + 0.022 * f, 0.96), (0, f, 0), relief=lambda c: border(c, 0.034, 0.018, 0.012, "bt")[0] + 0.0 * c.x, layers=lambda c, h: [(smooth(0.014, 0.008, np.abs(c.v - 0.30) * 0.33) * smooth(0.12, 0.2, c.u) * smooth(0.88, 0.8, c.u), NIELLO)]))
    for s in (-1, 1):
        parts.append(roll(f"Stay{s}", [(s * 0.40, 0.52, 0.30), (s * 0.44, 0.66, 0.16), (s * 0.48, 0.745, 0.04)], 0.030, SI_DEEP, us=5, sides=5))
    return parts + [Y.neck(NIGHT)]


def silver_shoulder(two=True):
    """A smooth small dome, moon rings round its point, one star; the sword arm has a second plate under it."""
    parts = [Y.sleeve(NIGHT)]
    if two:
        parts.append(limb("Low", [(-0.22, 0.580, 0.580), (0.16, 0.560, 0.560)], FULL, 5, us=BOX, vs=2, tone=SI_DEEP, rims="b", thick=0.04, low=lambda th: CLEAR(th) + 0.14 * np.clip(near(th, 90) / 90, 0, 1) ** 2, relief=lambda c: border(c, 0.028, 0.018, 0.012, "b")[0]))
    parts.append(limb("Dome", [(0.04, 0.610, 0.610), (0.34, 0.612, 0.612), (0.59, 0.590, 0.590), (0.70, 0.34, 0.34), (0.745, 0.004, 0.004)], FULL, 3.6, us=17, vs=6, tone=SI, rims="b", thick=0.045, low=CLEAR,
                      relief=lambda c: N.rings(c, c.P[..., 0] - 0.62, np.hypot(c.P[..., 1], c.P[..., 2] - 0.30), (0.36, 0.46), 0.010) + border(c, 0.030, 0.018, 0.012, "b")[0], layers=INK))
    parts.append(star("Star", (0.625, 0, 0.30), (1, 0, 0.12), 0.27, SI_DEEP, high=0.045))
    return parts


def silver_bracer():
    def arm(c):
        c.ink = np.zeros_like(c.x)
        for k in (0.10, 0.17):
            c.ink = np.maximum(c.ink, smooth(0.012, 0.007, np.abs(c.et - k)))
        return border(c, 0.028, 0.018, 0.012, "bt")[0] - 0.008 * c.ink + N.inlaid(_Side(c), near(heading(c), 90) / 57 * 0.55 * np.sign(c.P[..., 1]), c.P[..., 2] + 0.14, 0.13)
    return [*Y.under(NIGHT), Y.drum(A.ELBOW, NIGHT), limb("Arm", [(-0.46, 0.535, 0.535), (-0.10, 0.545, 0.545), (0.22, 0.570, 0.570)], FULL, 7, us=BOX, vs=4, tone=SI, rims="bt", thick=0.04, high=POINT, relief=arm, layers=INK)]


class _Side:
    """Lets a second inlay add to the ink of the first."""
    def __init__(self, c):
        object.__setattr__(self, "c", c)

    def __setattr__(self, key, value):
        setattr(self.c, key, np.maximum(getattr(self.c, key), value))

    def __getattr__(self, key):
        return getattr(self.c, key)


def silver_glove():
    return [Y.glove(NIGHT), Y.wrist(NIGHT), N.moon("Back", -0.13, 0.530, 0.530, 90, 38, 0.15, 0.11, SI_DEEP, n=8, us=5, thick=0.03)]


def silver_cuisse():
    return [Y.hose(NIGHT), limb("Thigh", [(-0.44, 0.560, 0.570), (0.0, 0.555, 0.566), (0.34, 0.547, 0.552)], (-46, 110), 7, us=[-46, -31, 0, 31, 45, 60, 85, 110], vs=3, tone=SI, rims="btlr", thick=0.04, low=lambda th: 0.10 * (near(th, 20) / 90) ** 2 - 0.05,
                                    relief=lambda c: N.side_rings(c, 0.10, (0.42, 0.52), 0.010, 20) + border(c)[0], layers=INK)]


def silver_greave():
    parts = [Y.hose(NIGHT, True), Y.drum(A.KNEE, NIGHT)]
    parts.append(limb("Greave", [(-0.60, 0.535, 0.545), (-0.12, 0.545, 0.565), (0.32, 0.540, 0.560)], FULL, 8, us=BOX, vs=4, tone=SI, rims="t", thick=0.035, relief=lambda c: N.side_rings(c, -0.60, (0.44, 0.54), 0.010, 20) + border(c, 0.030, 0.018, 0.012, "t")[0], layers=INK))
    parts.append(lobe("Knee", [(0.10, 0.555, 0.580), (0.46, 0.565, 0.625), (0.74, 0.545, 0.575)], 0, 40, "lancet", SI, n=6, us=7, belly=0.03, thick=0.045, relief=N.moon_knee, layers=INK))
    return parts


# ===================================================================================== Gold: champion of the temple
GO, UNDER, IVORY = N.GO, N.UNDER, N.IVORY
LINEN = replace(IVORY, base="#D9CDB0")


def sunbeams(c, pitch=15.0, z0=-0.55, grow=0.30, share=0.34, frame=0.055, sides="btlr"):
    """Gold rays on dark steel that all climb from the belt: they stand on the same headings on every plate, so one ray runs on over three plates."""
    a = heading(c)
    k = np.abs((a / pitch + 0.5) % 1 - 0.5) * 2
    width = np.clip(share + grow * (c.P[..., 2] - z0), 0.1, 0.74)
    m = smooth(-0.03, 0.05, width - k)
    d = np.full_like(c.x, 9.0)
    for key, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if key in sides:
            d = np.minimum(d, value)
    edge = smooth(frame + 0.004, frame - 0.004, d)
    c.gold = np.maximum(m * smooth(frame + 0.015, frame + 0.025, d), edge)
    return 0.020 * c.gold + 0.014 * m * np.clip((width - k) * 1.6, 0, 1)


GOLD = lambda c, h: [(c.gold, GO)]


def beaded(c, at=0.040, sides="b"):
    """A row of beads along an edge."""
    return N.beads(c.x, (c.eb if sides == "b" else c.et) - at, 0.058, 0.021)


def gold_helm():
    """A close gold cap; behind it stands a fan of long straight rays, long and short in turn."""
    def cap(c):
        k = np.abs((c.u * 16 + 0.5) % 1 - 0.5) * 2
        c.ink = smooth(0.16, 0.08, k * smooth(1.05, 0.35, c.v) + 0.4 * smooth(0.9, 1.0, c.v))
        return -0.014 * c.ink
    parts = [Y.cap("Cap", GO, relief=cap, layers=lambda c, h: [(c.ink, UNDER)])]
    parts.append(Y.circlet("Band", GO, tall=0.105, relief=lambda c: N.beads(c.x, c.y - c.height / 2, 0.058, 0.021) + border(c, 0.014, 0.012, 0.010, "bt")[0]))
    centre = np.array((0, 0.42, 0.20))
    for i in range(13):
        a = math.radians(-108 + 18 * i)
        way, long = np.array((math.sin(a), 0.10, math.cos(a))), i % 2 == 0
        root, tip = centre + way * 0.62 + (0, 0, 0), centre + way * (1.42 if long else 1.05)
        parts.append(shard(f"Ray{i}", tuple(root), tuple(tip), 0.150 if long else 0.125, GO if long else replace(GO, base="#B98A30"), (0, -1, 0.1), thick=0.04, belly=0.12, us=3, vs=(0, 0.2, 0.7, 1), rims="btlr", back=True, relief=lambda c: 0.026 * np.clip(1 - np.abs(c.u - 0.5) * 2, 0, 1)))
    arc = [tuple(centre + np.array((math.sin(t), 0.0, math.cos(t))) * 0.68) for t in np.radians(np.linspace(-118, 118, 21))]
    parts.append(roll("FanBand", arc, 0.055, GO, us=21, sides=6, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 40))))
    parts += [disc("GemRim", (0, -0.628, 0.300), (0, -1, 0.05), 0.100, [(1, -0.02), (0.98, 0.03), (0.72, 0.035), (0, 0.0)], GO, 12), disc("Gem", (0, -0.638, 0.300), (0, -1, 0.05), 0.070, [(1, 0.0), (0.75, 0.035), (0, 0.05)], A.GEM, 10)]
    return parts


def gold_torso():
    """The sun is her belt clasp: from it the rays climb over the waist and the breast to a beaded collar."""
    parts = [Y.bodice(LINEN)]
    parts.append(Y.breast("Breast", 0, UNDER, sunbeams, layers=GOLD))
    parts.append(Y.breast("Backplate", 180, UNDER, sunbeams, layers=GOLD, out=-0.01))
    for i, (foot, out) in enumerate(((-0.02, 0.070), (-0.165, 0.052), (-0.31, 0.036))):
        dip = lambda th: -0.08 * np.clip(1 - near(th, 0) / 70, 0, 1) - 0.05 * np.clip(1 - near(th, 180) / 70, 0, 1)
        parts.append(Y.ring(f"Waist{i}", foot, 0.185, out, UNDER, low=dip, high=dip, relief=lambda c: sunbeams(c, frame=0.040, sides="b"), layers=GOLD))
    parts.append(Y.yoke(LINEN, relief=lambda c: 0.022 * np.abs(np.sin(c.x * 22))))
    parts.append(Y.ring("Belt", -0.565, 0.175, 0.052, GO, lip=0.0, rims="bt", relief=lambda c: N.beads(c.x, c.y - c.height / 2, 0.070, 0.027) + border(c, 0.018, 0.014, 0.010, "bt")[0]))
    parts += [disc("Sun", (0, -0.505, -0.475), (0, -1, 0), 0.185, [(1, -0.03), (1, 0.03), (0.90, 0.045), (0.70, 0.035), (0.50, 0.050), (0, 0.02)], GO, 16, relief=lambda c: N.beads(c.u * 2 * math.pi * 0.15, (c.v - 0.36) * 0.16, 0.0589, 0.020)),
              disc("Gem", (0, -0.535, -0.475), (0, -1, 0), 0.082, [(1, 0.0), (0.75, 0.04), (0, 0.055)], A.GEM, 12)]
    # a broad collar of gold leaves lying on the shoulders, beads along its foot
    def collar(c):
        k = np.abs((c.u * 34) % 1 - 0.5) * 2
        c.ink = smooth(0.80, 0.92, k) * smooth(0.075, 0.085, c.eb) * smooth(0.03, 0.04, c.et)
        return -0.014 * c.ink + beaded(c) + border(c, 0.070, 0.016, 0.010, "b")[0]
    parts.append(limb("Collar", [(0.55, 1.000, 0.625), (0.70, 0.945, 0.620), (0.82, 0.78, 0.565), (0.88, 0.58, 0.49)], FULL, 3.4, us=21, vs=4, tone=GO, rims="bt", back=True, thick=0.04, low=lambda th: -0.16 * np.clip(1 - near(th, 0) / 55, 0, 1), relief=collar, layers=lambda c, h: [(c.ink, UNDER)]))
    return parts + [Y.neck(LINEN, 0.90)]


def gold_pauldron():
    """Seven long rays falling from a small sun on the point of the shoulder."""
    parts = [Y.sleeve(LINEN), limb("Cap", [(0.10, 0.575, 0.575), (0.42, 0.585, 0.585), (0.60, 0.585, 0.585), (0.70, 0.36, 0.36), (0.725, 0.004, 0.004)], FULL, 4, us=13, vs=5, tone=UNDER, rims="b", thick=0.04, low=CLEAR)]
    for k in range(7):
        t, long = -12 + 34 * k, k % 2 == 1
        parts.append(lobe(f"Ray{k}", [(-0.36 if long else -0.10, 0.655, 0.650), (0.30, 0.625, 0.620), (0.60, 0.600, 0.595), (0.745, 0.22, 0.22)], t, 14.0, "ray", GO, n=3.8, us=3, belly=0.02, rims="btlr", thick=0.04, relief=lambda c: border(c, 0.028, 0.016, 0.011, "blr")[0] + 0.016 * np.clip(1 - np.abs(c.x) / 0.08, 0, 1)))
        parts[-1].vs = np.array([0, 0.45, 0.8, 1.0])
    parts.append(disc("Sun", (0.0, 0, 0.74), (0, 0, 1), 0.27, [(1, -0.05), (1, 0.02), (0.92, 0.035), (0.72, 0.040), (0.40, 0.060), (0, 0.075)], GO, 16, up=(0, 1, 0), relief=lambda c: N.beads(c.u * 2 * math.pi * 0.21, (c.v - 0.36) * 0.22, 0.0660, 0.024)))
    return parts


def gold_bracer():
    return [*Y.under(LINEN), Y.drum(A.ELBOW, LINEN), limb("Arm", [(-0.46, 0.535, 0.535), (-0.10, 0.545, 0.545), (0.22, 0.575, 0.575)], FULL, 7, us=BOX, vs=4, tone=UNDER, rims="bt", thick=0.04, high=POINT, relief=lambda c: sunbeams(c, 18, -0.6, 0.35, 0.40, 0.075, "bt") + beaded(c, 0.038) + beaded(c, 0.038, "t"), layers=GOLD)]


def gold_glove():
    glove = replace(A.HIDE, base="#6A4A34")
    return [Y.glove(glove), Y.wrist(glove), lobe("Back", [(-0.15, 0.530, 0.530), (0.0, 0.545, 0.545), (0.13, 0.545, 0.545)], 90, 34, "ray", GO, n=8, us=5, belly=0.02, thick=0.03, relief=lambda c: border(c, 0.024, 0.014, 0.010)[0])]


def gold_cuisse():
    """The whole leg is gold: the pleats leave it free."""
    return [Y.hose(LINEN, relief=PLEATS[0], layers=PLEATS[1]), limb("Thigh", [(-0.48, 0.560, 0.575), (0.0, 0.556, 0.568), (0.36, 0.548, 0.552)], FULL, 8, us=BOX, vs=4, tone=GO, rims="bt", thick=0.04, high=lambda th: -0.10 * np.clip(1 - near(th, -90) / 60, 0, 1),
                                     relief=lambda c: _cut_rays(c) + beaded(c, 0.040) + border(c, 0.074, 0.016, 0.010, "b")[0], layers=lambda c, h: [(c.ink, UNDER)])]


def pleated(c):
    """Narrow pressed pleats down the leg, the same as in the long panels. Sets c.ink = height of the pleat."""
    c.ink = np.abs(np.sin(c.x * 15))
    return 0.026 * c.ink ** 0.7


PLEATS = pleated, lambda c, h: [(0.75 * smooth(0.30, 0.05, c.ink), UNDER)]


def _cut_rays(c, pitch=22.5):
    """Plain gold with long narrow rays cut into it, black in the cuts. Sets c.ink."""
    k = np.abs((heading(c) / pitch) % 1 - 0.5) * 2
    long = np.where(np.floor(heading(c) / pitch) % 2 == 0, 0.92, 0.62)
    c.ink = smooth(0.05, 0.0, k - 0.22 * np.clip(1 - c.v / long, 0, 1)) * smooth(0.090, 0.100, c.eb)
    return -0.014 * c.ink


def gold_greave():
    parts = [Y.hose(LINEN, True), Y.drum(A.KNEE, LINEN, *PLEATS)]
    parts.append(limb("Greave", [(-0.60, 0.540, 0.550), (-0.12, 0.548, 0.570), (0.32, 0.545, 0.565)], FULL, 8, us=BOX, vs=4, tone=GO, rims="t", thick=0.035, relief=lambda c: _cut_rays(c) + beaded(c, 0.040, "t"), layers=lambda c, h: [(c.ink, UNDER)]))
    parts.append(lobe("Knee", [(0.06, 0.560, 0.585), (0.46, 0.568, 0.625), (0.76, 0.545, 0.575)], 0, 42, "ray", GO, n=6, us=7, belly=0.03, thick=0.045, relief=lambda c: N.beams(c) + border(c, 0.030, 0.018, 0.012)[0], layers=lambda c, h: [(c.ink, UNDER)]))
    return parts


# ===================================================================================== Platinum: officer of the court
PL, PL_RIM, PL_LINE = N.PL, N.PL_RIM, N.PL_LINE
PLUM = replace(N.PLUM, base="#5E4064", light="#A484AA")
NET = replace(PLUM, base="#BBAAC4", light="#E8DEEC", dark="#7A6684")


def platinum_helm():
    """Smooth, and swept back over the head into one low point; a fine net set with pearls falls from it behind the left shoulder."""
    rows = [(0.27, 0.755, 0.702), (0.42, 0.742, 0.690), (0.575, 0.680, 0.640), (0.690, 0.500, 0.470), (0.770, 0.275, 0.260), (0.820, 0.110, 0.105), (0.835, 0.004, 0.004)]
    lines = lambda c, h: [(np.maximum(smooth(0.010, 0.005, np.abs(c.eb - 0.115)), smooth(0.011, 0.006, np.abs(c.P[..., 0])) * smooth(0.13, 0.15, c.eb)), PL_LINE)]
    parts = [Y.swept(Y.cap("Cap", PL, rows=rows, vs=[0, 0.14, 0.28, 0.42, 0.57, 0.72, 0.88, 1], relief=lambda c: 0.016 * smooth(0.05, 0.0, np.abs(c.P[..., 0])) * smooth(0.13, 0.25, c.eb), layers=lines), 0.42, [(0, 0), (0.45, 0)], [(0, 0), (0.155, 0.03), (0.27, 0.16), (0.35, 0.42), (0.40, 0.68), (0.45, 0.80)])]
    parts.append(Y.circlet("Band", PL_RIM, tall=0.085, relief=lambda c: N.lattice(c, 0.085, 0.016, "bt"), layers=lambda c, h: [(0.8 * c.ink, PL_LINE)]))

    def net(c):
        p, q = (c.x + c.y) / 0.110, (c.x - c.y) / 0.110
        a, b = np.abs(p - np.round(p)) * 0.110 * 0.7, np.abs(q - np.round(q)) * 0.110 * 0.7
        c.line, c.pearl = 0.6 * smooth(0.010, 0.005, np.minimum(a, b)), smooth(0.019, 0.013, np.hypot(a, b))
        c.hem = smooth(0.030, 0.022, np.minimum(c.eb, c.es))
        return 0.008 * c.line + 0.022 * c.pearl + 0.010 * c.hem
    parts.append(limb("Veil", [(0.36, 0.800, 0.745), (0.08, 0.840, 0.800), (-0.22, 0.870, 0.850), (-0.52, 0.915, 0.910)], (56, 172), 2.3, us=17, vs=6, sides=lambda v: 34 * v ** 1.4, tone=NET, at=Y.SNUG, rims="btlr", back=True, thick=0.025, low=lambda th: -0.12 * np.clip(1 - near(th, 160) / 50, 0, 1) + 0.30 * np.clip(1 - near(th, 56) / 60, 0, 1),
                      bulge=lambda th, z: 0.050 * np.sin(np.radians(th) * 17) * smooth(0.40, -0.45, z), relief=net, layers=lambda c, h: [(np.maximum(c.line, c.hem), PL_RIM), (c.pearl, PL_RIM)]))
    parts.append(disc("Clasp", (0.700, -0.150, 0.330), (1, -0.35, 0), 0.105, [(1, -0.02), (0.95, 0.03), (0.70, 0.030), (0.62, 0.012), (0, 0.012)], PL_RIM, 12))
    parts.append(disc("ClaspGem", (0.712, -0.155, 0.330), (1, -0.35, 0), 0.062, [(1, 0), (0.7, 0.03), (0, 0.045)], A.GEM, 8))
    parts.append(disc("Gem", (0, -0.630, 0.290), (0, -1, 0.05), 0.055, [(1, -0.01), (0.7, 0.03), (0, 0.045)], A.GEM, 8, edge=lambda a: 1 + 0.35 * np.abs(np.cos(np.radians(a)))))
    return parts


def _breast_front(x, z):
    """How far forward the breast plate stands at a point."""
    th = math.degrees(math.atan2(abs(x), 0.6))
    return -0.590 * (1 - abs(x / 1.03) ** 5) ** 0.2 - 0.085 * math.exp(-((z - 0.20) / 0.24) ** 2) * float(Y.near_smooth(th, 0)) - 0.030


def platinum_torso():
    """Diamond scales over breast and waist, smaller row by row, so the waist looks drawn in; a standing court collar; two cords."""
    parts = [Y.bodice(PLUM)]
    parts.append(Y.breast("Breast", 0, PL, **N.laced(0.20, 0.070)))
    parts.append(Y.breast("Backplate", 180, PL, out=-0.01, **N.laced(0.20, 0.070)))
    for i, (foot, out, size) in enumerate(((0.0, 0.070, 0.165), (-0.150, 0.052, 0.135), (-0.30, 0.036, 0.105))):
        dip = lambda th: -0.10 * np.clip(1 - near(th, 0) / 45, 0, 1) - 0.06 * np.clip(1 - near(th, 180) / 45, 0, 1)
        parts.append(Y.ring(f"Waist{i}", foot, 0.18, out, PL, low=dip, high=dip, **N.laced(size, 0.040, "b")))
    parts.append(Y.yoke(PLUM))
    parts.append(Y.ring("Belt", -0.545, 0.145, 0.048, PL_RIM, lip=0.0, rims="bt", relief=lambda c: border(c, 0.024, 0.014, 0.010, "bt")[0], layers=lambda c, h: [(smooth(0.010, 0.005, np.abs(c.y - c.height / 2)), PL_LINE)]))
    parts += [disc("BuckleRim", (0, -0.495, -0.475), (0, -1, 0), 0.125, [(1, -0.03), (1, 0.03), (0.74, 0.04), (0, 0.0)], PL_RIM, 8), disc("Buckle", (0, -0.508, -0.475), (0, -1, 0), 0.085, [(1, 0), (0.7, 0.035), (0, 0.05)], A.GEM, 8)]
    parts.append(limb("Collar", [(0.64, 0.92, 0.560), (0.78, 0.755, 0.580), (0.97, 0.745, 0.655)], (34, 326), 3, us=15, vs=3, tone=PLUM, rims="btlr", back=True, thick=0.04, layers=lambda c, h: [(smooth(0.045, 0.033, np.minimum(c.et, c.es)), PL_RIM)]))
    for i, sag in enumerate((0.10, 0.22)):  # an officer's cords, from the right shoulder to the middle of the breast
        t = np.linspace(0, 1, 9)
        parts.append(roll(f"Cord{i}", [(-0.80 + 0.77 * k, _breast_front(-0.80 + 0.77 * k, 0.64 - 0.32 * k - sag * math.sin(math.pi * k)) - 0.045, 0.64 - 0.32 * k - sag * math.sin(math.pi * k)) for k in t], 0.030, PL_RIM, us=13, sides=5, relief=lambda c: 0.010 * np.abs(np.sin(c.y * 46 + c.u * 6.3))))
    parts.append(disc("CordStud", (-0.03, -0.745, 0.32), (0, -1, 0), 0.060, [(1, -0.02), (0.7, 0.03), (0, 0.045)], PL_RIM, 10))
    return parts + [Y.neck(PLUM)]


def platinum_shoulder():
    """A close cap of scales under a small epaulette with a short fringe."""
    fringe = lambda c: 0.030 * np.abs(np.sin(c.x * 52)) ** 0.7
    return [Y.sleeve(PLUM), limb("Cap", [(-0.08, 0.565, 0.565), (0.36, 0.565, 0.565), (0.58, 0.560, 0.560), (0.66, 0.004, 0.004)], FULL, 5, us=BOX, vs=4, tone=PL, rims="b", thick=0.04, low=lambda th: CLEAR(th) + 0.08 * near(th, 90) / 90, **N.laced(0.17, 0.045, "b")),
            limb("Fringe", [(0.24, 0.635, 0.630), (0.48, 0.600, 0.600)], (-46, 226), 3.4, us=21, vs=2, tone=replace(PL_RIM, rough=0.42), rims="b", back=True, thick=0.03, relief=fringe),
            limb("Board", [(0.44, 0.625, 0.620), (0.52, 0.620, 0.615), (0.61, 0.590, 0.590), (0.70, 0.34, 0.34), (0.735, 0.004, 0.004)], FULL, 3.4, us=19, vs=5, tone=PL_RIM, rims="b", back=True, thick=0.05, relief=lambda c: 0.016 * np.abs(np.sin(c.x * 30 + c.y * 26)) * smooth(0.14, 0.10, c.eb) + ridge(c.eb - 0.13, 0.02, 0.014))]


def platinum_bracer():
    parts = [*Y.under(PLUM), Y.drum(A.ELBOW, PLUM)]
    parts.append(limb("Arm", [(-0.30, 0.530, 0.530), (0.0, 0.540, 0.540), (0.22, 0.560, 0.560)], FULL, 7, us=BOX, vs=4, tone=PL, rims="bt", thick=0.04, high=POINT, **N.laced(0.15, 0.050, "bt")))
    parts.append(limb("Cuff", [(-0.50, 0.555, 0.555), (-0.36, 0.580, 0.580), (-0.20, 0.605, 0.605)], FULL, 7, us=BOX, vs=3, tone=PLUM, rims="bt", back=True, thick=0.04, high=lambda th: 0.06 * np.clip(1 - near(th, 90) / 40, 0, 1), layers=lambda c, h: [(smooth(0.045, 0.035, c.et), PL_RIM)]))
    return parts + [disc(f"Button{k}", (0.600, y, -0.33), (1, 0, 0), 0.040, [(1, -0.01), (0.6, 0.025), (0, 0.035)], PL_RIM, 8) for k, y in enumerate((-0.18, 0.0, 0.18))]


def platinum_glove():
    white = replace(N.IVORY, base="#D8D2CA")
    return [Y.glove(white), Y.wrist(white), lobe("Back", [(-0.15, 0.530, 0.530), (0.0, 0.545, 0.545), (0.13, 0.545, 0.545)], 90, 32, "arch", PL, n=8, us=5, belly=0.02, thick=0.03, **N.laced(0.10, 0.030, "blr"))]


BREECHES = replace(N.IVORY, base="#4C3354", light="#7C5C86", dark="#241628")  # plum cloth, quilted in the diamonds of the coat


def _seam(c):
    return np.minimum(*(np.abs((c.x / 0.26 + s * c.y / 0.34) % 1 - 0.5) for s in (-1, 1)))


QUILTED = lambda c: 0.022 * smooth(0.0, 0.22, _seam(c)), lambda c, h: [(0.8 * smooth(0.055, 0.025, _seam(c)), N.PL)]


def platinum_cuisse():
    return [Y.hose(BREECHES, relief=QUILTED[0], layers=QUILTED[1]), lobe("Thigh", [(-0.20, 0.560, 0.575), (0.08, 0.556, 0.568), (0.36, 0.548, 0.555)], 14, 56, "arch", PL, n=7, us=[-42, -24, 0, 30, 52, 70], belly=0.02, thick=0.04, **N.laced(0.16, 0.055))]


def platinum_greave():
    """A tall slim boot of plate, its front cut to a point over the knee."""
    parts = [Y.hose(BREECHES, True), Y.drum(A.KNEE, BREECHES, *QUILTED)]
    parts.append(limb("Greave", [(-0.60, 0.535, 0.545), (-0.12, 0.545, 0.565), (0.34, 0.540, 0.560)], FULL, 8, us=BOX, vs=4, tone=PL, rims="t", thick=0.035, **N.laced(0.16, 0.060, "t")))
    parts.append(lobe("Knee", [(0.60, 0.545, 0.560), (0.36, 0.568, 0.625), (0.04, 0.555, 0.580)], 0, 40, "lancet", PL_RIM, n=6, us=7, belly=0.03, thick=0.045, flip=True, relief=lambda c: border(c, 0.030, 0.018, 0.012)[0] + N.spine(c), layers=lambda c, h: [(smooth(0.010, 0.005, np.abs(c.e - 0.075)), PL_LINE)]))
    return parts


# ===================================================================================== Obsidian: a walker of the glass desert
OB, CHAR, CORD, SOOT = A.OB, A.CHAR, A.CORD, A.SOOT
SAND = replace(CHAR, base="#5C5666", light="#A49CB4", dark="#241F2C")
WRAP = replace(CHAR, base="#4A4456", light="#8E86A2", dark="#1C1824")


def wound(c, turns=5.0, lean=0.35, depth=0.030):
    """Cloth wound round and round: each turn laps the one below it."""
    k = (c.v * turns + lean * np.sin(c.u * 2 * math.pi + 0.8) + 0.10 * np.sin(c.u * 9)) % 1
    return depth * k ** 0.8 * smooth(1.0, 0.93, k) + 0.010 * (noise(c.x, c.y, 3, 5) - 0.5)


def cord(name, z, out, tone=CORD, r=0.030):
    return Y.roll_round(name, z, out, r, tone, us=19, sides=5, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 30 + c.u * 6.3)))


def bound(name, z, half, tone=CORD, n=7, r=0.030, at=(0, 0), over=(0, 1, 0.0)):
    """A cord tied tight round a limb; over = (heading, half width, studs) where it climbs over a shard."""
    path = []
    for deg in np.linspace(-180, 180, 17):
        t = math.radians(deg)
        k = (abs(math.sin(t)) ** n + abs(math.cos(t)) ** n) ** (-1 / n) * half + over[2] * float(smooth(over[1], over[1] * 0.55, near(deg, over[0])))
        path.append((k * math.sin(t) + at[0], -k * math.cos(t) + at[1], z))
    return roll(name, path, r, tone, us=17, sides=3, relief=lambda c: 0.012 * np.abs(np.sin(c.y * 30 + c.u * 6.3)))


def obsidian_helm():
    """A wound head cloth held by a cord; five long shards swept back from the left temple."""
    parts = [Y.cap("Wrap", WRAP, relief=lambda c: 0.026 * np.abs(np.sin(c.v * 9 + 2.2 * np.sin(c.u * 2 * math.pi + 0.6))) ** 0.7 * smooth(1.0, 0.8, c.v) + 0.01 * (noise(c.x, c.y, 2.2, 4) - 0.5), vs=6)]
    parts.append(Y.circlet("Band", SOOT, tall=0.090, relief=lambda c: 0.026 * np.abs(np.sin((c.x + c.y * 0.9) * 34)), layers=lambda c, h: [(0.95 + 0 * c.x, CORD)]))
    for i, (a, z, long, wide, up) in enumerate(((58, 0.40, 0.92, 0.26, 0.50), (80, 0.46, 1.06, 0.31, 0.72), (104, 0.42, 0.80, 0.28, 0.40), (74, 0.30, 0.72, 0.21, 0.12), (98, 0.26, 0.60, 0.20, -0.02))):
        r = math.radians(a)
        root = np.array((0.755 * math.sin(r), 0.10 - 0.70 * math.cos(r), z))
        tip = root + np.array((0.16, long, up))
        parts.append(shard(f"Shard{i}", tuple(root), tuple(tip), wide, OB, (1, -0.2, 0.25), thick=0.06, belly=0.35, us=5, vs=(0, 0.25, 0.6, 1), rims="btlr", back=True, relief=A.chipped(600 + i, 3, 0.30), layers=A.scarred))
    # the loose end of the cloth hangs from under the cord down the right side, ready to be drawn over the face in a storm
    parts.append(limb("Drape", [(0.30, 0.770, 0.712), (0.05, 0.800, 0.760), (-0.25, 0.835, 0.810), (-0.56, 0.885, 0.870)], (-168, -72), 2.3, us=9, vs=4, sides=lambda v: 20 * v ** 1.3, tone=WRAP, at=Y.SNUG, rims="btlr", back=True, thick=0.03,
                      bulge=lambda th, z: 0.040 * np.sin(np.radians(th) * 15) * smooth(0.30, -0.45, z), relief=lambda c: 0.012 * np.abs(np.sin(c.x * 11 + c.y * 2)), layers=lambda c, h: [(0.8 * smooth(0.012, 0.006, np.abs(c.eb - 0.10)), CORD)]))
    parts += [disc("GemRim", (0, -0.625, 0.290), (0, -1, 0.05), 0.090, [(1, -0.02), (1, 0.03), (0.72, 0.035), (0, 0.0)], SOOT, 8), disc("Gem", (0, -0.635, 0.290), (0, -1, 0.05), 0.064, [(1, 0), (0.7, 0.035), (0, 0.05)], A.GEM, 6)]
    return parts


def obsidian_torso():
    """Cloth wound crosswise, one shaped plate of glass on the breast, and round the waist long narrow shards under two cords."""
    parts = [Y.bodice(WRAP, relief=lambda c: 0.022 * np.abs(np.sin(c.y * 11 + c.P[..., 0] * 3.2)) ** 0.7)]
    parts.append(Y.breast("Breast", 0, OB, A.chipped(611, 7, 0.44), layers=A.scarred))
    parts.append(Y.breast("Backplate", 180, OB, A.chipped(622, 6, 0.44), layers=A.scarred, out=-0.01))
    g = lambda z, out: (z, Y.girth(z, 1, out), Y.girth(z, 2, out))
    for i, th in enumerate((0, 34, 66, 96, 128, 160, 192, 224, 256, 288, 326)):
        long = i % 2 == 0
        parts.append(A.slab(f"Bone{i}", [g(0.10 if long else 0.02, 0.066), g(-0.20, 0.050), g(-0.50, 0.050), g(-0.98 if long else -0.74, 0.060)], th, 0.40, 630 + i, n=6, thick=0.052, lift=0.0, point=1.0))
    parts += [cord("CordHigh", -0.20, 0.125), cord("CordLow", -0.40, 0.120), cord("CordLow2", -0.455, 0.122)]
    parts.append(disc("Knot", (0.30, -0.565, -0.43), (0.2, -1, 0), 0.085, [(1, -0.03), (0.8, 0.035), (0, 0.055)], CORD, 8, relief=lambda c: 0.012 * np.abs(np.sin(c.u * 19))))
    for s, tip in ((0, (0.26, -0.600, -0.80)), (1, (0.38, -0.590, -0.74))):
        parts.append(roll(f"KnotEnd{s}", [(0.30, -0.560, -0.45), ((0.30 + tip[0]) / 2, -0.605, -0.60), tip], 0.026, CORD, us=5, sides=5))
    parts.append(Y.yoke(SAND, relief=lambda c: 0.020 * np.abs(np.sin(c.y * 14 + c.P[..., 0] * 2))))
    parts.append(limb("Mantle", [(0.50, 1.035, 0.560), (0.66, 1.030, 0.560), (0.805, 1.005, 0.525), (0.86, 0.78, 0.44)], FULL, 9, us=Y.TORSO_US, vs=4, tone=WRAP, rims="b", thick=0.03, relief=lambda c: 0.016 * np.abs(np.sin(c.y * 14 + 1.2 * np.sin(c.x * 3)))))
    # a deep cowl of the same cloth
    for i, (z, a, b, r) in enumerate(((0.69, 0.80, 0.575, 0.105), (0.79, 0.70, 0.560, 0.095))):
        parts.append(roll(f"Cowl{i}", [(a * math.sin(t), -b * math.cos(t) + 0.01, z + 0.04 * math.sin(t + 2 * i) - 0.05 * math.cos(t)) for t in np.linspace(-math.pi, math.pi, 17)], r, WRAP, us=17, sides=6, relief=lambda c: 0.016 * np.abs(np.sin(c.u * 14 + c.y * 4))))
    return parts + [Y.neck(WRAP, 0.86)]


def obsidian_shoulder():
    """The glass side: three great shards over the arm, three of different length rising off the shoulder, one behind the other."""
    parts = [Y.sleeve(WRAP, relief=lambda c: wound(c, 5)), limb("Cap", [(0.02, 0.560, 0.560), (0.54, 0.555, 0.555), (0.66, 0.47, 0.47), (0.71, 0.004, 0.004)], FULL, 8, us=13, vs=4, tone=OB, rims="b", low=CLEAR, relief=A.chipped(649, 7, 0.44), layers=A.scarred)]
    fall = [(0.72, 0.30, 0.30), (0.58, 0.52, 0.52), (0.26, 0.585, 0.585), (-0.40, 0.600, 0.600)]
    parts += A.slabs("Fall", fall, (24, 90, 156), 0.80, 640, n=4.6, thick=0.075)
    for i, (y, tip, wide) in enumerate(((-0.30, (0.95, -0.46, 0.88), 0.30), (-0.02, (0.84, 0.06, 1.42), 0.42), (0.28, (0.72, 0.62, 1.10), 0.34))):
        parts.append(shard(f"Rise{i}", (0.26, y, 0.60), tip, wide, OB, (0.8, 0, 0.6), thick=0.08, belly=0.35, us=5, vs=(0, 0.3, 0.65, 1), rims="btlr", back=True, relief=A.chipped(650 + i, 3, 0.35), layers=A.scarred))
    return parts + [bound("Tie", 0.10, 0.585, n=4.6, over=(90, 110, 0.110))]


def obsidian_arm():
    """The cloth side: a wound sleeve and one small shard bound to it."""
    return [Y.sleeve(WRAP, relief=lambda c: wound(c, 4)), limb("Wound", [(-0.30, 0.545, 0.545), (0.30, 0.555, 0.555), (0.59, 0.556, 0.556), (0.68, 0.36, 0.36), (0.71, 0.004, 0.004)], FULL, 6, us=BOX, vs=6, tone=SAND, rims="b", thick=0.04, relief=lambda c: wound(c, 5.5, 0.5, 0.036)),
            A.slab("Shard", [(0.68, 0.42, 0.42), (0.50, 0.565, 0.565), (-0.24, 0.570, 0.570)], 90, 0.62, 661, n=6, thick=0.055), bound("Tie", 0.14, 0.585, over=(90, 45, 0.070)), bound("Tie2", 0.075, 0.585, over=(90, 45, 0.070))]


def obsidian_bracer():
    return [*Y.under(WRAP, relief=lambda c: wound(c, 6, 0.4, 0.034)), Y.drum(A.ELBOW, WRAP), A.slab("Fin", [(-0.44, 0.515, 0.515), (0.0, 0.525, 0.525), (0.42, 0.535, 0.535)], 90, 0.88, 671, n=8, thick=0.070), bound("Tie", -0.28, 0.530, over=(90, 60, 0.085)), bound("Tie3", 0.02, 0.538, over=(90, 60, 0.085))]


def obsidian_glove():
    return [Y.glove(WRAP), Y.wrist(WRAP), A.slab("Back", [(0.13, 0.510, 0.510), (0.0, 0.515, 0.515), (-0.14, 0.510, 0.510)], 90, 0.66, 681, n=8, thick=0.035, lift=0.01, point=1.4)]


def obsidian_cuisse():
    return [Y.full("Trouser", [(-0.60, 0.565, 0.580), (-0.34, 0.600, 0.625), (0.06, 0.565, 0.590), (0.58, 0.490, 0.500)], SAND, at=0.06, vs=5, count=9)]


def obsidian_greave():
    """Wide trousers bound at the knee and again above the ankle, one shard on the shin."""
    parts = [Y.full("Trouser", [(-0.60, 0.510, 0.515), (-0.46, 0.540, 0.550), (-0.10, 0.575, 0.590), (0.30, 0.565, 0.580), (0.60, 0.545, 0.560)], SAND, at=0.04, vs=6, count=9), Y.drum(A.KNEE, SAND)]
    parts.append(A.slab("Shin", [(-0.52, 0.550, 0.560), (-0.05, 0.590, 0.615), (0.46, 0.585, 0.610)], 4, 0.68, 691, n=6, thick=0.070))
    return parts + [bound("Tie", -0.36, 0.585, at=(0.02, 0), over=(0, 50, 0.080)), bound("Tie2", 0.12, 0.605, at=(0.03, 0), over=(0, 50, 0.090))]


# =====================================================================================
BUILDERS = {
    "SilverLady": dict(Helm=silver_helm, Torso=silver_torso, **Y.two_sided(silver_shoulder, lambda: silver_shoulder(False)), Bracer=silver_bracer, Glove=silver_glove, Cuisse=silver_cuisse, Greave=silver_greave, Boot=N.silver_boot),
    "GoldLady": dict(Helm=gold_helm, Torso=gold_torso, Pauldron=gold_pauldron, Bracer=gold_bracer, Glove=gold_glove, Cuisse=gold_cuisse, Greave=gold_greave, Boot=N.gold_boot),
    "PlatinumLady": dict(Helm=platinum_helm, Torso=platinum_torso, Pauldron=platinum_shoulder, Bracer=platinum_bracer, Glove=platinum_glove, Cuisse=platinum_cuisse, Greave=platinum_greave, Boot=N.platinum_boot),
    "ObsidianLady": dict(Helm=obsidian_helm, Torso=obsidian_torso, **Y.two_sided(obsidian_arm, obsidian_shoulder), Bracer=obsidian_bracer, Glove=obsidian_glove, Cuisse=obsidian_cuisse, Greave=obsidian_greave, Boot=A.obsidian_boot),
}
DRAPES = {"SilverLady": [("NightCoat", "#FFFFFF")], "GoldLady": [("TemplePleats", "#FFFFFF")], "PlatinumLady": [("CourtTails", "#FFFFFF")], "ObsidianLady": [("GlassWrap", "#FFFFFF")]}
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
