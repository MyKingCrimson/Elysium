"""What every female armour shares: the cloth and hose under the plates, a cap that fits the head, a breast in one curve, rings round the waist.

Purpose: one place for the measures that keep a set closed at the joints and snug on the head, so each metal's file holds only its own ideas.
Dependencies: plate.py, armour_smith.py, armour_cast.py, armour_lady.py (the female outline), armour_mithral.py (SNUG, bend).
Public API: SNUG, CAP, WAIST, girth, cloth, bodice, neck, sleeve, under, hose, trousers, glove, wrist, drum, cap, circlet, breast, ring, yoke, roll_round, two_sided.
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py.
Reach: above the hands nothing stands wider than 1.03 studs from the middle, no leg plate crosses the line between the legs.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np
from scipy.interpolate import PchipInterpolator

import armour_lady as L
import armour_mithral as M
import armour_smith as A
from armour_smith import BOX, FULL, near
from plate import limb, noise, roll, smooth

SNUG, WAIST, girth = M.SNUG, L.WAIST, L.girth
TORSO_US = L.G.TORSO_US
CAP = [(0.27, 0.755, 0.702), (0.42, 0.745, 0.695), (0.57, 0.675, 0.638), (0.69, 0.485, 0.465), (0.755, 0.004, 0.004)]  # from the band only inward: a cap wider than its band looks like a bowler hat


def cloth(depth=0.012):
    return lambda c: depth * (noise(c.x, c.y, 1.6, 4) - 0.5)


def bodice(tone, relief=None, **kw):
    return limb("Bodice", L.BODICE, FULL, 7, us=TORSO_US, vs=8, tone=tone, rims="", relief=relief or cloth(), **kw)


def neck(tone, high=0.79):
    return limb("Neck", [(0.62, 0.82, 0.530), (0.74, 0.66, 0.525), (high, 0.54, 0.47)], FULL, 2.6, us=13, vs=3, tone=tone, rims="t", thick=0.03, relief=lambda c: 0.010 * np.sqrt(np.abs(np.sin(c.u * math.pi * 20))))


def sleeve(tone, relief=None, **kw):
    """The upper arm."""
    return limb("Sleeve", [(-0.62, 0.533, 0.533), (-0.20, 0.523, 0.523), (0.28, 0.521, 0.521)], FULL, 16, us=BOX, vs=3, tone=tone, rims="", relief=relief or cloth(), **kw)


def under(tone, relief=None, **kw):
    """The forearm, and the cloth that closes its end when the wrist bends."""
    return [A.lining(tone, wide=0.513), limb("Under", [(-0.52, 0.482, 0.482), (0.53, 0.497, 0.497)], FULL, 16, us=BOX, vs=2, tone=tone, rims="", relief=relief or cloth(), **kw)]


def hose(tone, lower=False, relief=None, **kw):
    """Thigh or, lower, shin."""
    rows = [(-0.60, 0.514, 0.514), (0.58, 0.516, 0.516)] if lower else [(-0.60, 0.532, 0.532), (-0.10, 0.519, 0.519), (0.58, 0.518, 0.518)]  # just over the closed layer that armour_smith.clothed() lays on the limb at 0.509
    return limb("Hose", rows, FULL, 16, us=BOX, vs=len(rows), tone=tone, rims="", relief=relief or cloth(), **kw)


def gathers(count=11, depth=0.045):
    """Folds of a full trouser leg or sleeve, drawn in at both ends."""
    return lambda c: depth * np.abs(np.sin(c.u * math.pi * count + 0.6 * np.sin(c.v * 5))) ** 0.8 * np.sin(math.pi * np.clip(c.v, 0.02, 0.98)) ** 0.5 + 0.010 * (noise(c.x, c.y, 2.0, 4) - 0.5)


def full(name, rows, tone, at=0.04, count=11, depth=0.045, **kw):
    """A full cloth leg or sleeve; at = studs its middle is moved outward, so the inner side stays on the limb."""
    return limb(name, rows, FULL, 5, us=17, vs=kw.pop("vs", 6), tone=tone, rims=kw.pop("rims", ""), at=(at, 0), relief=gathers(count, depth), **kw)


def glove(tone, relief=0.5):
    tone = replace(tone, streak=0.0, mottle=0.06)  # the flat end of the fist would show the grain as rings
    return limb("Glove", [(-0.186, 0.004, 0.004), (-0.182, 0.512, 0.512), (-0.12, 0.512, 0.512), (0.10, 0.508, 0.508), (0.19, 0.504, 0.504)], FULL, 40, us=BOX, vs=5, tone=tone, rims="", relief=lambda c: relief * A.fingers(c) * smooth(-0.181, -0.170, c.P[..., 2]))


wrist = M.fist


def drum(z, tone, relief=None, layers=None):
    """Cloth round a hinge, so a bent elbow or knee opens on cloth."""
    part = M.bend(z, 0.518, 14)
    part.tone = tone
    if relief:
        part.relief, part.layers = relief, layers
    return part


def nape(deep):
    return lambda th: -deep * np.clip(1 - near(th, 180) / 80, 0, 1)


def cap(name, tone, rows=CAP, deep=0.13, n=2.2, us=17, **kw):
    """A close cap: the band on the forehead, a little deeper behind."""
    kw.setdefault("rims", "b")
    kw.setdefault("thick", 0.035)
    kw.setdefault("vs", len(rows))
    return limb(name, rows, FULL, n, us=us, tone=tone, back=True, at=SNUG, low=nape(deep), **kw)


def swept(part, z0, turn, shift):
    """Draws a tall cap out behind the head. From z0 up a height is a length along a middle line that leans over by turn = [(length, radians)];
    shift = [(length, studs back)] pushes the rows back without tilting them. A wide row must turn slowly, or the plate folds into itself."""
    t = np.linspace(0, turn[-1][0], 200)
    lean = PchipInterpolator(*zip(*turn))(t)
    step = t[1] - t[0]
    back = np.concatenate([[0], np.cumsum(np.sin(lean[:-1]) * step)]) + PchipInterpolator(*zip(*shift))(t)
    up = np.concatenate([[0], np.cumsum(np.cos(lean[:-1]) * step)])

    def move(p):
        q = np.clip(p[..., 2] - z0, 0, t[-1])
        a, y = np.interp(q, t, lean), p[..., 1] - SNUG[1]
        bent = np.stack([p[..., 0], SNUG[1] + np.interp(q, t, back) + np.cos(a) * y, z0 + np.interp(q, t, up) - np.sin(a) * y], -1)
        return np.where((p[..., 2] > z0)[..., None], bent, p)
    part.moves.append(move)
    return part


def circlet(name, tone, z=0.285, tall=0.08, out=0.0, deep=0.13, span=FULL, **kw):
    """A band lying round the head at the foot of the cap."""
    a, b = 0.768 + out, 0.712 + out  # touches the forehead, clears the hair at the sides
    kw.setdefault("us", 17)
    kw.setdefault("rims", "bt")
    kw.setdefault("thick", 0.03)
    return limb(name, [(z - tall / 2, a, b), (z, a + 0.018, b + 0.018), (z + tall / 2, a, b)], span, 2.2, vs=3, tone=tone, at=SNUG, low=nape(deep), high=nape(deep), **kw)


def breast(name, centre, tone, relief, layers=None, out=0.0, point=0.20, neckline=-0.20, n=5, **kw):
    """The chest or the back in one closed plate and one gentle curve, ending in a point above the waist."""
    front = centre == 0
    kw.setdefault("us", 13 if front else 9)
    kw.setdefault("vs", 7 if front else 5)
    kw.setdefault("thick", 0.045)
    return limb(name, [(-0.10, 0.990 + out, 0.565 + out), (0.08, 1.010 + out, 0.585 + out), (0.24, 1.022 + out, 0.595 + out), (0.46, 1.018 + out, 0.572 + out), (0.74, 0.990 + out, 0.525 + out)], (centre - 74, centre + 74), n, tone=tone, rims="btlr",
                sides=lambda v: 14 * (1 - min(v / 0.35, 1)) ** 1.5 + 24 * max(0, (v - 0.70) / 0.30) ** 1.6, low=lambda th: 0.15 - point * np.clip(1 - near(th, centre) / 60, 0, 1), high=lambda th: (neckline if front else -0.06) * np.clip(1 - near(th, centre) / 40, 0, 1),
                bulge=lambda th, z: (0.085 * np.exp(-((z - 0.20) / 0.24) ** 2) if front else 0.0) * near_smooth(th, centre), relief=relief, layers=layers, **kw)


def near_smooth(th, centre):
    t = np.clip((70 - near(th, centre)) / 45, 0, 1)
    return t * t * (3 - 2 * t)


def ring(name, foot, tall, out, tone, low=None, high=None, lip=0.02, n=6, **kw):
    """A plate round the waist or hips, lying `out` off the body at every height, its foot turned out by `lip`."""
    rows = [(z, girth(z, 1, out + more), girth(z, 2, out + 0.012 + more)) for z, more in ((foot, lip), (foot + tall * 0.45, 0.0), (foot + tall, -0.022))]
    kw.setdefault("us", TORSO_US)
    kw.setdefault("rims", "b")
    kw.setdefault("thick", 0.04)
    return limb(name, rows, kw.pop("span", FULL), n, vs=kw.pop("vs", 3), tone=tone, low=low, high=high, **kw)


def yoke(tone, out=0.030, **kw):
    """The cloth between the belt and the skirt that hangs from the hips, in the skirt's own colour."""
    kw.setdefault("relief", cloth())
    return limb("Yoke", [(z, girth(z, 1, out), girth(z, 2, out)) for z in (-0.98, -0.82, -0.66, -0.50)], FULL, 6, us=TORSO_US, vs=4, tone=tone, rims="", **kw)


def roll_round(name, z, out, thick, tone, us=21, n=6, sides=6, **kw):
    """A cord or rolled hem round the body."""
    a, b = girth(z, 1, out), girth(z, 2, out)
    path = []
    for th in np.radians(np.linspace(-180, 180, us)):
        k = (abs(math.sin(th) / a) ** n + abs(math.cos(th) / b) ** n) ** (-1 / n)
        path.append((k * math.sin(th), -k * math.cos(th), z))
    return roll(name, path, thick, tone, us=us, sides=sides, **kw)


def two_sided(right, left):
    """Pauldrons that differ: the plain name is the right arm, the L name the left one."""
    return dict(Pauldron=right, PauldronL=left)
