"""The female armours with the ornament of the raised male sets: same plates, same outline, his smith's hand on her metal too (owner, Dec 22:
"keep both up to par with each other").

Purpose: lays every metal's own ornament (copper spirals, hammer blows and punches, frost ferns, folded pour, stars, beads, enamelled scales,
clear glass) over the plates of armour_ladies.py and armour_ladies_noble.py. No plate changes its shape here.
Dependencies: armour_ladies.py, armour_ladies_noble.py (the sets), armour_raised.py (the ornament), plate.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py; a name ending in L is the left arm's own piece.
"""
from __future__ import annotations

from dataclasses import replace

import numpy as np

import armour_ladies as L
import armour_ladies_noble as Q
import armour_mithral as M
import armour_noble as N
import armour_raised as R
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_raised import around, edge, every, horned, ink, painted, raised, running, spiral, struck
from armour_smith import border
from plate import smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True
BARE = object()  # third entry of a plan line: the plate's own relief and paint come off first


def dressed(parts, plan):
    """As armour_raised.worked, and a line that ends in BARE replaces what the plate had."""
    parts = K._list([parts])
    for part in parts:
        found = plan.get(part.name) or next((v for k, v in plan.items() if k.endswith("*") and part.name.startswith(k[:-1])), None)
        if found:
            R._over(part, *found[:2], bare=len(found) > 2)
    return parts


# ===================================================================================== Copper: green in the grooves, a wave of spirals on every edge
def _waved(at, pitch, r, seed=5, foot=True):
    """Beaten metal, drawn in space so a dome shows no streaks, with one running wave at a height above its foot."""
    wave, paint = raised(lambda c: running(c, c.y - at, pitch, r), lambda c: smooth(0.035, 0.055, c.eb))

    def relief(c):
        h = 0.55 * struck(c, seed) + wave(c)
        c.wire = smooth(0.034, 0.026, c.eb) if foot else 0.0 * c.x
        return h + 0.012 * c.wire
    return relief, lambda c, h: paint(c, h) + [(c.wire, A.WIRE)], BARE


def _tooled(at, pitch=0.21, r=0.070, tone=None):
    """A running wave pressed into leather."""
    def relief(c):
        c.orn = ink(running(c, at(c), pitch, r), 0.014)
        return -0.012 * c.orn
    return relief, painted(tone or replace(A.TAN, base="#3A2114", light="#5C3A26"), 0.85)


def _breast_waves(c):
    x = np.abs(c.x)
    return np.minimum.reduce([spiral(x, c.y, 0.0, 0.40, 0.235, 2.4, 1), spiral(x, c.y, 0.47, 0.52, 0.13, 2.4, -1), spiral(x, c.y, 0.78, 0.50, 0.11, 2.0, 1), spiral(x, c.y, 0.30, 0.17, 0.075, 1.8, -1)])


def copper_helm():
    return dressed(L.copper_helm(), {"Band": raised(lambda c: running(c, c.y - c.height / 2, 0.105, 0.030), None)})


def copper_torso():
    inside = lambda c: smooth(0.045, 0.065, c.e)
    ring_ = raised(lambda c: running(c, c.y - c.height * 0.56, 0.155, 0.050), lambda c: smooth(0.02, 0.035, c.eb))
    return dressed(L.copper_torso(), {"Breast": raised(_breast_waves, inside), "Backplate": raised(_breast_waves, inside), "Waist*": ring_, "Belt": _tooled(lambda c: c.y - c.height / 2, 0.13, 0.036)})


def copper_shoulder():
    return dressed(L.copper_shoulder(), {"Cap": _waved(0.22, 0.31, 0.105)})


def copper_arm():
    return dressed(L.copper_arm(), {"Lame2": _waved(0.20, 0.30, 0.095), "Lame*": _waved(0.115, 0.18, 0.055, 9)})


def copper_greave():
    def shin(c):
        x = np.abs(c.x)
        return np.minimum.reduce([R.triskele(c.x, c.y - 0.46, 0.125), spiral(x, c.y, 0.13, 0.17, 0.075, 1.9, -1), spiral(x, c.y, 0.27, 0.46, 0.070, 1.8, 1)])
    parts = L.copper_greave()
    shin_, paint = raised(shin, lambda c: smooth(0.045, 0.06, c.e))
    return dressed(parts, {"Shin": (lambda c: 0.55 * struck(c, 7) + border(c, 0.030, 0.018, 0.012)[0] + shin_(c), lambda c, h: paint(c, h) + [(smooth(0.034, 0.026, c.e), A.WIRE)], BARE), "Shaft": _tooled(lambda c: c.et - 0.16)})


# ===================================================================================== Iron: hammer blows, driven punches, rivets that never match
def _hammered(seed, sides="b", inset=0.135, spots=None, bare=True):
    base, paint = R.smithed(seed, sides, inset, 1.15, spots)

    def relief(c):
        h = base(c)
        if not bare:
            return h
        d = edge(c, sides)  # a flat strap along the edge, riveted on
        c.strap = smooth(0.100, 0.090, d)
        side = c.es if "l" in sides else np.full_like(c.x, 9.0)
        along = np.where(side <= d + 1e-6, c.y, c.x)
        k = np.floor(along / 0.24)
        rivet = np.maximum(np.abs(along - (k + 0.5) * 0.24 - 0.02 * np.sin(k * 5.1)), np.abs(d - 0.050 + 0.008 * np.sin(k * 3.3))) / (0.026 + 0.006 * np.sin(k * 2.3))
        return h * (1 - 0.7 * c.strap) + 0.016 * c.strap + 0.030 * np.clip((1 - rivet) * 2.2, 0, 1)
    return (relief, lambda c, h: [(c.strap, L.BAND)] + paint(c, h), BARE) if bare else (relief, paint)


def iron_helm():
    return dressed(L.iron_helm(), {"Brow": (lambda c: struck(c, 3, 0.8), None)})


def iron_torso():
    def front(c):
        base = _hammered(3, "btlr")
        h = base[0](c) + R.stamp(c, 0, c.height * 0.42, 0.135)
        c.orn = c.orn * (1 - c.pit)
        return h
    paint = _hammered(3, "btlr")[1]
    return dressed(L.iron_torso(), {
        "Breast": (front, lambda c, h: paint(c, h) + [(c.pit, R.SOOT), (c.mark, L.IR)], BARE), "Backplate": _hammered(8, "btlr"),
        "Waist*": (lambda c: struck(c, 14) * (1 - c.band), None), "Belt": (R._belt_punch, painted(R.SOOT, 0.8)), "Strap*": (R._belt_punch, painted(R.SOOT, 0.7))})


def iron_pauldron():
    ring_ = lambda c: [(k, 0.30) for k in np.arange(-c.width / 2 + 0.2, c.width / 2, 0.62)]
    return dressed(L.iron_pauldron(), {"Cap": _hammered(21, "b", 0.140, ring_), "Lame": _hammered(23, "b", 0.135)})


def iron_bracer():
    def chevrons(c, count=9):
        w = c.width / count
        x = np.abs((c.u * count) % 1 - 0.5) * w
        y = (c.y - 0.8 * x - 0.02) % 0.060
        zone = smooth(0.075, 0.055, np.abs(((c.y - 0.06) % 0.26) - 0.13))
        c.orn = ink(np.abs(y - 0.030), 0.011) * zone * c.iron * smooth(0.15, 0.18, np.minimum(c.eb, c.et))
        return struck(c, 25, 0.8) * c.iron - 0.013 * c.orn
    return dressed(L.iron_bracer(), {"Gauntlet": (chevrons, painted(R.SOOT, 0.9)), "Strap": R.strapwork()})


def iron_glove():
    return dressed(L.iron_glove(), {"Back": (lambda c: struck(c, 31, 0.8), None)})


def iron_greave():
    return dressed(L.iron_greave(), {"Shin": _hammered(35, "btlr"), "Knee": _hammered(37, "btlr", 0.135)})


# ===================================================================================== Cold Iron: frost grows in from the edges, and real fur
def pelt(seed=5, deep=0.050):
    """Soft fur: clumps of uneven size that run downward, fine hair in them, no two alike and no combed rows."""
    def relief(c):
        p = c.P + 0.16 * np.stack([K.noise3(c.P, 3.4, seed + k) - 0.5 for k in range(3)], -1)
        clump = np.clip(1 - K.cells3(p * (1, 1, 0.34), 0.125, seed) / 0.95, 0, 1) ** 0.8
        small = np.clip(1 - K.cells3(p * (1, 1, 0.22), 0.050, seed + 1) / 0.95, 0, 1)
        hair = K.noise3(p * (1, 1, 0.12), 40, seed + 2) - 0.5
        c.tip = np.clip(0.25 + 0.45 * clump + 0.35 * small + 0.5 * hair + 0.5 * (K.noise3(c.P, 3.1, seed + 4) - 0.5), 0, 1)
        return deep * (0.70 * clump + 0.35 * small) + 0.016 * hair
    return relief, lambda c, h: [(0.75 * smooth(0.25, 0.85, c.tip), replace(L.FUR, base="#FBF8F0"))], BARE


def _frost(ferns, mirror=True, x=None, y=None, keep=0.03):
    return R.frosted(ferns, x=x or (lambda c: c.x), y=y or (lambda c: c.y), mirror=mirror, keep=lambda c: smooth(keep, keep + 0.02, c.e))


def coldiron_helm():
    turn = lambda c: R.heading(c) / 57.3 * 0.72
    cap = R.frosted([((0.0, 0.42), (0.0, 0.92), 0.42), ((0.75, 0.42), (0.55, 0.88), 0.50), ((1.50, 0.34), (1.45, 0.86), 0.50)], x=turn)
    return dressed(L.coldiron_helm(), {"Cap": _cleft(0.2, "b", cap), "Brim": pelt(5)})


def coldiron_torso():
    corner = [((0.10, 0.02), (0.44, 0.42), 0.50), ((0.86, 0.20), (0.56, 0.52), 0.50), ((0.0, 0.62), (0.0, 0.26), 0.42)]
    return dressed(L.coldiron_torso(), {"Breast": _frost(corner), "Backplate": _frost(corner), "Waist*": (lambda c: R.facets(_rimed(c), "b", 0.055, 0.14), lambda c, h: [(c.rime, R.RIME)]), "Collar": pelt(7, 0.070)})


def _cleft(seed, sides, frost):
    """Split ice for a dome: flat faces cut by planes in space, so the top shows no swirl; ferns on it."""
    fern, paint = frost

    def relief(c):
        p = np.stack([c.P @ np.array(way) * 1.25 for way in ((0.92, 0.38, 0.45), (-0.35, 0.90, 0.60), (0.55, -0.60, 0.80))])
        tri = np.abs((p + 0.3 * seed) % 1 - 0.5)
        c.frost = np.maximum(smooth(0.09, 0.0, c.e) * K.noise3(c.P, 9, 5), 0.0)
        return 0.062 * tri.min(0) + 0.012 * tri[0] + L.I.bevel(c, 0.045, 0.014, sides) + fern(c)
    return relief, lambda c, h: [(0.8 * c.frost, L.ICE)] + paint(c, h), BARE


def _rimed(c):
    c.rime = 0.0 * c.x
    return c


def coldiron_pauldron():
    cap = R.frosted([((-0.42, 0.16), (-0.16, 0.66), 0.55), ((0.42, 0.16), (0.16, 0.66), 0.55), ((0.92, 0.18), (0.70, 0.66), 0.50), ((-0.92, 0.18), (-0.70, 0.66), 0.50)], x=lambda c: around(c, 90, 0.72), mirror=False)
    low = R.frosted([((0.0, -0.32), (0.0, 0.10), 0.55), ((0.40, -0.22), (0.44, 0.12), 0.5), ((-0.40, -0.22), (-0.44, 0.12), 0.5)], x=lambda c: around(c, 90, 0.72), mirror=False)
    return dressed(L.coldiron_pauldron(), {"Cap": _cleft(0.4, "b", cap), "Low": low})


def coldiron_bracer():
    arm = R.frosted([((0.0, 0.42), (0.0, -0.12), 0.42), ((0.40, 0.26), (0.34, -0.20), 0.45), ((-0.40, 0.26), (-0.34, -0.20), 0.45)], x=lambda c: around(c, 90), mirror=False)
    return dressed(L.coldiron_bracer(), {"Vambrace": arm, "Cuff": pelt(11, 0.040)})


def coldiron_cuisse():
    return dressed(L.coldiron_cuisse(), {"Thigh*": R.frosted([((0.0, -0.52), (0.04, 0.02), 0.45), ((0.0, -0.10), (0.04, 0.34), 0.45), ((0.52, -0.40), (0.50, 0.04), 0.45), ((0.52, 0.00), (0.50, 0.36), 0.45)], x=lambda c: around(c, 0), mirror=False)})


def coldiron_greave():
    shin = R.frosted([((0.0, -0.58), (0.0, 0.10), 0.42), ((0.48, -0.58), (0.46, 0.02), 0.36), ((0.98, 0.14), (1.0, -0.46), 0.45)], x=lambda c: around(c, 0))
    return dressed(L.coldiron_greave(), {"Greave": shin, "Knee": R.frosted([((0.44, 0.36), (0.10, 0.78), 0.45)], x=lambda c: c.P[..., 0]), "Top": pelt(13, 0.040)})


# ===================================================================================== Crimson: lines along every fold, a curling wave between them
def _drop_line(count, shift):
    """The outline of every hanging drop repeated once inside it, and a small curl over its middle."""
    def relief(c):
        q = (c.u * count + shift) % 1 - 0.5
        w = c.width / count
        d = np.minimum((0.5 - np.abs(q)) * w, c.eb)
        low = smooth(c.height * 0.95, c.height * 0.70, c.y)
        curl = np.minimum(spiral(np.abs(q) * w, c.y, 0.064, c.height * 0.40, 0.056, 1.7, 1), np.where(np.abs(c.y - c.height * 0.24) < 0.09, np.abs(q) * w, 9.0))
        c.orn = np.maximum(ink(np.abs(d - 0.060), 0.011), ink(curl, 0.010)) * low
        return -0.010 * c.orn
    return relief, painted(R.CR_INK)


def crimson_torso():
    return dressed(L.crimson_torso(), {"Breast": R.folded(6, 1.6, 0.085), "Backplate": R.folded(5, 1.4, 0.085), "Fold*": _hooked(0.075), "Belt": _hooked(0.075, 0.17)})


def _hooked(at, pitch=0.21):
    """One low wave with a hook in every turn, cut dark along a narrow plate."""
    def relief(c):
        x, k, n = every(c, pitch)
        y, p = at(c) if callable(at) else c.y - at, c.width / n
        a = c.u * n * 2 * np.pi
        wave = np.abs(y - 0.020 * np.sin(a)) / np.sqrt(1 + (0.020 * 2 * np.pi / p * np.cos(a)) ** 2)
        c.orn = np.maximum(ink(wave, 0.010), ink(spiral(x, y, 0.0, 0.0, 0.026, 1.4, 1), 0.009))
        return -0.010 * c.orn
    return relief, painted(R.CR_INK)


def crimson_cape():
    counts = ((6, 0.0), (6, 0.5), (5, 0.0), (5, 0.5))
    return dressed(L.crimson_cape(), {f"Row{i}": _drop_line(*q) for i, q in enumerate(counts)})


def crimson_pauldron():
    return dressed(L.crimson_pauldron(), {"Drop": R.folded(2.5, 0.8, 0.075)})


def crimson_bracer():
    return dressed(L.crimson_bracer(), {"Arm": _hooked(0.10)})


def crimson_cuisse():
    return dressed(L.crimson_cuisse(), {"Thigh": R.folded(3, 0.9, 0.075), "Cuff": _piped(0.075)})


def _piped(at):
    def relief(c):
        c.orn = np.maximum(ink(np.abs(c.e - at), 0.012), ink(np.abs(c.e - at - 0.035), 0.007))
        return 0.008 * c.orn
    return relief, painted(L.LIT, 0.8)


def crimson_greave():
    return dressed(L.crimson_greave(), {"Shin": R.folded(3, 1.0, 0.075), "Shaft": (_hooked(lambda c: c.et - 0.10)[0], painted(L.LIT, 0.7))})


# ===================================================================================== Silver: the night sky, inlaid
STARS = painted(R.SI_INK)


def _sky(marks, centre=None):
    """Stars set over a plate; centre = the heading they are counted from on a limb, heights then from the part's middle."""
    if centre is None:
        return lambda c: R.sky(c, c.x, c.y, marks), STARS
    return lambda c: R.sky(c, around(c, centre), c.P[..., 2], marks), STARS


def silver_helm():
    def crown(c):  # one large star sewn on the crown and a ring of small ones, one in every gore
        x, y = c.P[..., 0], c.P[..., 1] - 0.08
        far, turn = np.hypot(x, y), np.arctan2(y, x) / (2 * np.pi) * 6
        a = (turn % 1 - 0.5) / 6 * 2 * np.pi
        px, py = far * np.cos(a), far * np.sin(a)
        c.orn = np.maximum.reduce([R.star(x, y, 0.200), R.star(px - 0.38, py, 0.085), smooth(0.020, 0.012, np.hypot(px - 0.50, np.abs(py) - 0.14))]) * (c.P[..., 2] > 0.62)
        return 0.006 * c.orn
    return dressed(Q.silver_helm(), {"Cap": (crown, painted(Q.SI))})


def silver_torso():
    small = [(s * x, y, r) for s in (-1, 1) for x, y, r in ((0.17, 0.60, 0.030), (0.45, 0.60, 0.045), (0.72, 0.56, 0.028), (0.22, 0.19, 0.040), (0.45, 0.22, 0.022), (0.62, 0.24, 0.035))]
    back = [(s * x, y, r) for s in (-1, 1) for x, y, r in ((0.45, 0.62, 0.075), (0.72, 0.42, 0.045), (0.38, 0.24, 0.045), (0.60, 0.22, 0.020), (0.66, 0.66, 0.020))]
    return dressed(Q.silver_torso(), {"Breast": _sky(small), "Backplate": _sky(back), "Fore*": horned(0.085), "Hind*": horned(0.085), "GreatMoon*": horned(0.10),
                                      "Belt": (lambda c: R.phases(c, c.y - c.height / 2, 0.135, 0.044), R.MOONS)})


def _moon_on_top(c):
    """Seen from above: a crescent let into the point of the shoulder, eight small stars round it."""
    x, y = c.P[..., 0], c.P[..., 1]
    far, turn = np.hypot(x, y), np.arctan2(y, x) / (2 * np.pi) * 8
    moon = np.minimum(smooth(0.004, -0.004, far - 0.150), smooth(-0.004, 0.004, np.hypot(x - 0.055, y) - 0.115))
    a = (turn % 1 - 0.5) / 8 * 2 * np.pi
    return np.maximum(moon, R.star(far * np.cos(a) - 0.29, far * np.sin(a), 0.050)) * (c.P[..., 2] > 0.60)


def silver_shoulder(two=True):
    dome = [(s * x, z, r) for s in (-1, 1) for x, z, r in ((0.42, 0.52, 0.050), (0.62, 0.30, 0.070), (0.95, 0.50, 0.040), (1.15, 0.28, 0.055), (0.50, 0.14, 0.022), (0.85, 0.36, 0.022))]
    low = [(s * x, z, r) for s in (-1, 1) for x, z, r in ((0.20, -0.06, 0.035), (0.50, -0.04, 0.050), (0.85, 0.00, 0.035))]

    def starred(c):
        _sky(dome, 90)[0](c)
        c.orn = np.maximum(c.orn, _moon_on_top(c))
        return -0.009 * c.orn
    return dressed(Q.silver_shoulder(two), {"Dome": (starred, STARS), "Low": _sky(low, 90)})


def silver_bracer():
    return dressed(Q.silver_bracer(), {"Arm": _sky([(s * x, z, r) for s in (-1, 1) for x, z, r in ((0.28, 0.02, 0.050), (0.26, -0.30, 0.040), (0.50, -0.14, 0.070), (0.72, 0.02, 0.028), (0.74, -0.32, 0.035))], 90)})


def silver_cuisse():
    return dressed(Q.silver_cuisse(), {"Thigh": _sky([(0.0, 0.02, 0.10), (0.26, 0.20, 0.040), (-0.26, -0.12, 0.040), (0.30, -0.20, 0.055), (-0.20, 0.20, 0.022), (0.60, 0.05, 0.085), (0.86, -0.14, 0.040)], 0)})


def silver_greave():
    marks = [(s * x, z, r) for s in (-1, 1) for x, z, r in ((0.30, -0.10, 0.045), (0.30, -0.44, 0.045), (1.00, -0.22, 0.060), (1.30, 0.06, 0.035), (1.30, -0.44, 0.035))] + [(0.0, -0.28, 0.115), (0.0, -0.47, 0.022)]
    return dressed(Q.silver_greave(), {"Greave": _sky(marks, 0)})


# ===================================================================================== Gold: beads on every ray and rim, lapis beside the gold
def _lapis_between(c):
    """Lapis let into the dark ground between two rays, a thin gold line left standing beside each ray."""
    ground = 1 - c.gold
    k = np.abs((R.heading(c) / 15.0 + 0.5) % 1 - 0.5) * 2
    c.orn = ground * smooth(0.80, 0.90, k) * smooth(0.085, 0.10, c.e)
    return -0.006 * c.orn


def _both(first, second):
    """Two ornaments on one plate; each keeps its own paint."""
    def relief(c):
        h = first[0](c)
        c.orn1 = getattr(c, "orn", 0.0 * c.x)
        return h + second[0](c)

    def paint(c, h):
        out, now = [], getattr(c, "orn", None)
        c.orn = c.orn1
        out += first[1](c, h) if first[1] else []
        c.orn = now
        return out + (second[1](c, h) if second[1] else [])
    return relief, paint


LAPIS_RAYS = (_lapis_between, painted(R.LAPIS))


def gold_torso():
    leaves = lambda c: _enamel_leaf(c, 34, 0.085)
    return dressed(Q.gold_torso(), {"Breast": _both(R.gilt_beads(0.028), LAPIS_RAYS), "Backplate": _both(R.gilt_beads(0.028), LAPIS_RAYS), "Waist*": _both(R.gilt_beads(0.022, "b"), LAPIS_RAYS),
                                    "Collar": (leaves, painted(R.LAPIS))})


def _enamel_leaf(c, count, foot):
    """A drop of lapis in every second leaf of a collar."""
    q = (c.u * count) % 1 - 0.5
    w = c.width / count
    y = (c.y - foot) / max(c.height - foot, 0.05)
    c.orn = smooth(0.0, -0.012, np.abs(q) * w - 0.34 * w * np.sqrt(np.clip(np.sin(np.pi * np.clip(y * 1.5 - 0.12, 0, 1)), 0, 1))) * (np.floor(c.u * count) % 2 == 0)
    return -0.008 * c.orn


def gold_helm():
    return dressed(Q.gold_helm(), {"Ray*": R.beaded("blr", 0.022, 0.012, 0.040, spine=False)})


def gold_pauldron():
    return dressed(Q.gold_pauldron(), {"Ray*": R.beaded("blr", 0.026, 0.016, 0.048)})


def gold_bracer():
    return dressed(Q.gold_bracer(), {"Arm": _both(R.gilt_beads(0.028, "bt"), LAPIS_RAYS)})


def _rays_enamelled(c, pitch=22.5):
    """Lapis in the middle of every long ray that is cut into the gold."""
    a = R.heading(c) / pitch
    k = np.abs(a % 1 - 0.5) * 2
    c.orn = smooth(0.05, 0.0, np.abs(k - 0.62) - 0.10 * np.clip(1 - c.v / 0.70, 0, 1)) * smooth(0.10, 0.12, c.eb) * (np.floor(a) % 2 == 0)
    return -0.010 * c.orn


def gold_cuisse():
    return dressed(Q.gold_cuisse(), {"Thigh": (_rays_enamelled, painted(R.LAPIS))})


def gold_greave():
    return dressed(Q.gold_greave(), {"Greave": (_rays_enamelled, painted(R.LAPIS)), "Knee": R.beaded("blr", 0.026, 0.015, 0.046, spine=False)})


# ===================================================================================== Platinum: large scales, a border of small enamelled ones
def platinum_torso():
    parts = R.scales(Q.platinum_torso(), {"Breast": (0.200, 0.100, 0.190), "Backplate": (0.200, 0.100, 0.190)})
    return dressed(parts, {"Belt": (lambda c: R._quatre_row(c, 0.135, 0.046), painted(R.PLUM_ENAMEL))})


def platinum_shoulder():
    return dressed(R.scales(Q.platinum_shoulder(), {"Cap": (0.17, 0.085, 0.16, 0.06, "b")}), {"Board": (R._crown_leaves, painted(R.PLUM_ENAMEL))})


def platinum_bracer():
    parts = dressed(Q.platinum_bracer(), {"Cuff": (lambda c: _netted(c), painted(replace(N.PL_RIM, rough=0.4), 0.8))})
    for part in parts:
        if part.name == "Arm":
            R._over(part, *R._limb_scales(90, 0.16, 0.080, 0.150, "bt"), bare=True)
    return parts


def _netted(c):
    """Court embroidery: a row of four-leaved flowers in silver thread."""
    x, _, _ = every(c, 0.18)
    c.orn = np.maximum(R._quatrefoil(x, c.y - c.height * 0.45, 0.070), smooth(0.016, 0.010, np.hypot(x, c.y - c.height * 0.45)))
    return 0.008 * c.orn


def platinum_cuisse():
    return R.scales(Q.platinum_cuisse(), {"Thigh": (0.17, 0.085, 0.145)})


def platinum_greave():
    parts = K._list([Q.platinum_greave()])
    for part in parts:
        if part.name == "Greave":
            R._over(part, *R._limb_scales(0, 0.18, 0.090, 0.165, "t"), bare=True)
    return parts


# ===================================================================================== Obsidian: light through the thin edges
def _glass(build):
    return lambda: R.clear(build())


def obsidian_torso():
    parts = R.clear(Q.obsidian_torso())
    for i, (x, y, z, order) in enumerate(((-0.34, -0.64, -0.80, "bgsb"), (-0.25, -0.65, -0.92, "gbsgb"))):
        parts.append(R.beads_on(f"Beads{i}", [(x, y + 0.05, -0.44), (x, y, -0.54), (x, y, z)], order, 0.042))
    return parts


# =====================================================================================
def _set(module, name, **own):
    return {**module.BUILDERS[name], **own}


BUILDERS = {
    "CopperLady": _set(L, "CopperLady", Helm=copper_helm, Torso=copper_torso, **L.Y.two_sided(copper_arm, copper_shoulder), Greave=copper_greave, Boot=R.copper_boot),
    "IronLady": _set(L, "IronLady", Helm=iron_helm, Torso=iron_torso, Pauldron=iron_pauldron, Bracer=iron_bracer, Glove=iron_glove, Greave=iron_greave),
    "ColdIronLady": _set(L, "ColdIronLady", Helm=coldiron_helm, Torso=coldiron_torso, Pauldron=coldiron_pauldron, Bracer=coldiron_bracer, Cuisse=coldiron_cuisse, Greave=coldiron_greave),
    "CrimsonSteelLady": _set(L, "CrimsonSteelLady", Torso=crimson_torso, **L.Y.two_sided(crimson_cape, crimson_pauldron), Bracer=crimson_bracer, Cuisse=crimson_cuisse, Greave=crimson_greave),
    "SilverLady": _set(Q, "SilverLady", Helm=silver_helm, Torso=silver_torso, **L.Y.two_sided(silver_shoulder, lambda: silver_shoulder(False)), Bracer=silver_bracer, Cuisse=silver_cuisse, Greave=silver_greave),
    "GoldLady": _set(Q, "GoldLady", Helm=gold_helm, Torso=gold_torso, Pauldron=gold_pauldron, Bracer=gold_bracer, Cuisse=gold_cuisse, Greave=gold_greave),
    "PlatinumLady": _set(Q, "PlatinumLady", Torso=platinum_torso, Pauldron=platinum_shoulder, Bracer=platinum_bracer, Cuisse=platinum_cuisse, Greave=platinum_greave),
    "ObsidianLady": {piece: _glass(build) for piece, build in Q.BUILDERS["ObsidianLady"].items()} | dict(Torso=obsidian_torso),
}
BUILDERS = {name: {piece: M.woven(build) for piece, build in pieces.items()} for name, pieces in BUILDERS.items()}
DRAPES = L.DRAPES | Q.DRAPES
HINGES = {}
_T = S.tables(BUILDERS)
_T.size.update({name: 1024 for name in _T.items if name.endswith("Helm")})
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
