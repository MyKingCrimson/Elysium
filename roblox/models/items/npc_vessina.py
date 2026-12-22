"""The people of Vessina Sangrata, dressed like Hearthholm and the Gilded Path: full clothes, a role piece, a story detail.

Purpose: Ilaria Corsi (pours at the Wine Gate), Cassio of Aglionero, Teo Marrane (new wave), Livia of Baroleris,
Henrik Saule (wine buyer), Sanguinius of Sangiovessa. Quest rule: nobody wears what the quest steals, hides or hands over.
Dependencies: sculpt.py, forge.py, weapon_kit.py, npc_gear.py (body frame, belts, skirt), npc_road.py (head frame, belt).
Public API: ITEMS, UNIT_OF, MAP_SIZE, WORKSHOP.
"""
from __future__ import annotations

import numpy as np

import forge
import sculpt as S
import weapon_kit as K
from npc_brewham import OAK, _box
from npc_gear import _band, _disc, _hug, _on, _round, _skirt
from npc_road import _belt

WORKSHOP = S

BRASS = K.BRASS
SILVER = "Bone#D3CFC6~r0.45~s0.6~h0.1"  # pale and satin: the iron swatch bakes near black at this size
GLASS = "Gem#DDE6E2~s0.12~h0"


def _cape(name: str, families, start: float, turn: float, wide: float, front: float, back: float, deep: float = 0.66, ranks: int = 21, folds: int = 7,
          paint=None, relief=None, thick: float = 0.045):
    """A cloak from the neck down. start and turn in shares of a full turn from the front over the character's left; front and back = lowest points."""
    def surf(u, v):
        a = 2 * np.pi * (start + turn * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.13, 0.3, 1), (0.52, 0.95, 1.14, wide))
        low = front + (back - front) * np.clip(c * 0.5 + 0.5, 0, 1) ** 1.6
        z = np.where(u < 0.3, np.interp(u, (0, 0.13, 0.3), (0.94, 0.9, 0.7)), 0.7 + (low - 0.7) * (u - 0.3) / 0.7)
        side = np.interp(u, (0, 0.13, 0.3, 1), (0.92, 0.68, 0.58, deep))
        fold = 1 + 0.035 * np.clip((u - 0.25) / 0.75, 0, 1) * np.cos(v * 2 * folds * np.pi)
        return out * fold * _round(s, 0.48), out * side * fold * _round(c, 0.48), z
    # v is measured along the hem, not by angle: motifs keep their width where the cloak turns its corners
    vs = 0.5 + 0.5 * np.sign(np.linspace(-1, 1, 4001)) * np.abs(np.linspace(-1, 1, 4001)) ** 3  # close steps where the square outline runs fastest
    x, y, _ = surf(np.ones_like(vs), vs)
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    along /= along[-1]
    return S.skin(name, "Cloth", lambda u, v: surf(u, np.interp(v, along, vs)), (0, 0.13, 0.3, 0.62, 1), np.interp(np.linspace(0, 1, ranks), vs, along), thick, relief, families, paint, fine=(240, 640))


def _sash(name: str, family: str, z: float = 0.32, high: float = 0.35, side: float = 1.04, front: float = 0.575, back: float = 0.56) -> list:
    """A sash wound broad, over the belt line of the drawn clothes."""
    return S.loop(name, "Cloth", lambda u: (*_hug(u, side, front, back), z + 0 * u), (high, 0.03), 24, 4, side=(0, 0, 1), square=6, families=[family], relief=lambda u, v: 0.008 * np.sin(2 * np.pi * 5 * v))


def _collar(name: str, families, high: float, flare: float, gap: float = 0.12, thick: float = 0.035, points: int = 13) -> list:
    """A collar that stands behind the head and opens at the throat."""
    def stand(u, v):
        a = 2 * np.pi * (gap + (1 - 2 * gap) * v)
        r = 0.6 + flare * np.maximum(u, 0) ** 1.4
        return -r * np.sin(a), 0.05 - r * 0.95 * np.cos(a), 0.86 + (0.14 + high * np.clip(-np.cos(a), 0, 1) ** 0.8) * u
    return S.skin(name, "Cloth", stand, (0, 0.5, 1), np.linspace(0, 1, points), thick, lambda u, v: 0.01 * (u > 0.88), families, lambda u, v: (u > 0.88).astype(int), fine=(110, 340))


def _hem(u, v, width: float = 0.05, sides: float = 4.5):
    return np.minimum((1 - u) * 1.6, np.minimum(v, 1 - v) * sides) < width


def _eagle(x, z):
    """A house eagle with its wings spread, seen from the front; x and z in -1..1."""
    ax = np.abs(x)
    body = (x / 0.15) ** 2 + ((z + 0.02) / 0.42) ** 2 < 1
    head = np.hypot(x, z - 0.52) < 0.13
    beak = (x > 0.08) & (x < 0.27) & (np.abs(z - 0.52) < (0.27 - x) * 0.42)
    top = 0.12 + 0.74 * np.clip(ax, 0, 1) ** 0.75  # tips raised
    low = top - 0.42 - 0.62 * ax * (1 - ax) * 2 + 0.1 * np.abs(np.sin(ax * 13))
    gap = np.abs(((ax * 4.1) % 1) - 0.5) > 0.45  # between two feathers
    wing = (ax > 0.1) & (ax < 0.93) & (z < top) & (z > low) & ~(gap & (z < top - 0.24))
    tail = (z < -0.3) & (z > -0.86 + 0.1 * np.abs(np.sin(x * 16))) & (ax < 0.05 + 0.5 * np.clip(-0.24 - z, 0, 1)) & (np.abs(((x * 5) % 1) - 0.5) < 0.44)
    return body | head | beak | wing | tail


def _scales(x, z):
    """A pair of scales in balance; x and z in -1..1."""
    ax = np.abs(x)
    post = (ax < 0.045) & (z > -0.72) & (z < 0.8)
    beam = (np.abs(z - 0.56 + 0.1 * ax) < 0.05) & (ax < 0.72)
    foot = (z < -0.62) & (z > -0.76) & (ax < 0.34)
    cord = (np.abs(np.abs(ax - 0.66) - 0.26 * np.clip((0.5 - z) / 0.62, 0, 1)) < 0.028) & (z < 0.5) & (z > -0.12)
    pan = (z < -0.12) & ((ax - 0.66) ** 2 / 0.3 ** 2 + (z + 0.12) ** 2 / 0.2 ** 2 < 1)
    return post | beam | foot | cord | pan | (np.hypot(x, z - 0.8) < 0.09)


def _panel(name, families, high, low, wide, narrow, sign, size, at):
    """A stiff front laid over the drawn coat, with a house sign woven in the middle of it."""
    def surf(u, v):
        x = (v - 0.5) * 2 * (wide + (narrow - wide) * u)
        return x, -0.55 - 0.03 * np.cos(np.clip(x, -1, 1) * 1.4), high + (low - high) * u
    mark = lambda u, v: sign((v - 0.5) * 2 * (wide + (narrow - wide) * u) / size, (high + (low - high) * u - at) / size) & (np.abs(high + (low - high) * u - at) < size)
    rim = lambda u, v: (np.minimum(v, 1 - v) < 0.035) | (u < 0.03)
    return S.skin(name, "Cloth", surf, (0, 1), np.linspace(0, 1, 7), 0.035, lambda u, v: 0.008 * (mark(u, v) | rim(u, v)), families, lambda u, v: np.where(mark(u, v), 1, np.where(rim(u, v), 2, 0)), fine=(320, 320))


# --------------------------------------------------------------------------
# Ilaria Corsi: rose and cream, and a tray of welcome
# --------------------------------------------------------------------------
ROSE, ROSE_DARK, CREAM = "Cloth#C2707C~s1.3", "Cloth#83404E~s1.3", "Cloth#EADFC8~s1.2"


def ilaria():
    """A laced bodice and a wine-steward's cloth; in front of her the tray she carries on a strap, glasses ready."""
    top = lambda v: 0.24 - 0.2 * np.exp(-((v - 0.5) / 0.08) ** 2)

    def body(u, v):
        x, y = _hug(v, 1.0, 0.512, 0.505)
        return x, y, top(v) + (-0.84 - top(v)) * u
    lace = lambda u, v: (np.abs(v - 0.5) < 0.026) & (np.abs((u * 6 + np.sign(v - 0.5) * (v - 0.5) * 14) % 1 - 0.5) < 0.16) & (u > 0.08)
    bodice = S.skin("Bodice", "Cloth", body, (0, 0.5, 1), np.linspace(0, 1, 25), 0.03, lambda u, v: 0.008 * lace(u, v) + 0.006 * (u < 0.09), [ROSE, ROSE_DARK, CREAM], lambda u, v: np.where(lace(u, v), 2, np.where(u < 0.09, 1, 0)), fine=(120, 700))
    y, z = -0.98, -0.42
    tray = S.turned("Tray", "Iron", [(0, 0.0), (0.46, 0.0), (0.5, 0.045), (0.5, -0.02), (0, -0.03)], 12, squash=0.72, at=(0, y, z), fine_family=SILVER)
    cups = []
    for i, (x, dy) in enumerate(((-0.27, 0.02), (0.02, 0.1), (0.27, 0.0))):
        cups.append(S.turned(f"Cup{i}", "Iron", [(0, 0.0), (0.055, 0.0), (0.014, 0.05), (0.014, 0.13), (0.07, 0.19), (0.075, 0.28), (0, 0.27)], 7, at=(x, y + dy, z), fine_family=GLASS))
        cups.append(S.detail(forge.place(forge.lathe(f"Wine{i}", "Bone#8E1E36~r0.25~h0", [(0, 0.288), (0.07, 0.286), (0.082, 0.27), (0.079, 0.205), (0.05, 0.186)], 16), at=(x, y + dy, z))))
    straps = [S.bar(f"Strap{x}", "Leather", [(x * 0.46, y + 0.06, z + 0.03), (x * 0.52, -0.62, 0.42), (x * 0.5, -0.4, 0.84), (x * 0.5, 0.1, 0.84)], [(0.045, 0.014)] * 4, side=(1, 0, 0), fine_family="Leather#7A4A38~s4~h0.4", smooth=1) for x in (-1, 1)]
    return _on("UpperTorso", [bodice, tray, cups, straps])


def ilaria_skirt():
    """Rose over cream, vine leaves at the hem, a folded serving cloth at the waist."""
    border = lambda u: u > 0.8
    vine = lambda u, v: np.abs(u - 0.88 - 0.02 * np.sin(v * 2 * np.pi * 14)) < 0.006
    leaf = lambda u, v: ((((v * 28) % 1 - 0.5) / 0.26) ** 2 + ((u - 0.88 + 0.03 * np.sign(np.sin(np.pi * (np.floor(v * 28) + 0.5)))) / 0.024) ** 2 < 1)
    edge = lambda u: (np.abs(u - 0.8) < 0.007) | (u > 0.975)
    skirt = _skirt("Skirt", (1.05, 0.565), (1.34, 1.18), 2.86, 7, [ROSE, CREAM, ROSE_DARK, "Cloth#6E7E48~s1.3"], lambda u, v: np.where(edge(u), 2, np.where(border(u) & (leaf(u, v) | vine(u, v)), 3, np.where(border(u), 1, 0))), lambda u, v: 0.006 * edge(u), train=0.12)
    sash = _band("Sash", 0.13, 0.09, ROSE_DARK, side=1.075, front=0.62, back=0.61)
    cloth = S.bar("Napkin", "Cloth", [(0.62, -0.62, 0.14), (0.64, -0.76, 0.06), (0.67, -0.8, -0.35), (0.68, -0.86, -0.8)], [(0.12, 0.03), (0.13, 0.034), (0.15, 0.03), (0.17, 0.016)], side=(1, 0, 0), square=3, fine_family=CREAM, smooth=2)
    return _on("LowerTorso", [skirt, sash, cloth])


# --------------------------------------------------------------------------
# Cassio of Aglionero: black, blood-orange and steel; a house that wants to be looked at
# --------------------------------------------------------------------------
JET, FLAME, FLAME_DARK = "Cloth#33303A~s1.3", "Cloth#C8502C~s1.1", "Cloth#7C2C1C~s1.2"


def cassio():
    """A long cape lined in flame, a high collar, his house's eagle in silver on both shoulders."""
    paint = lambda u, v: np.where(_hem(u, v), 1, 0)
    cape = _cape("Cape", [JET, FLAME], 0.12, 0.76, 1.34, -1.2, -1.95, deep=0.74, paint=paint, relief=lambda u, v: 0.01 * _hem(u, v))
    collar = _collar("Collar", [FLAME, JET], 0.5, 0.3)
    wings = []
    for x in (-1, 1):
        for k in range(4):  # an eagle's wing in four feathers, laid over the shoulder
            wings.append(S.bar(f"Feather{x}{k}", "Iron", [(x * 0.62, -0.62 + 0.1 * k, 0.7 + 0.075 * k), (x * 0.98, -0.62 + 0.13 * k, 0.76 + 0.075 * k), (x * 1.3, -0.52 + 0.16 * k, 0.6 + 0.075 * k)], [(0.05, 0.02), (0.085, 0.022), (0.012, 0.01)], side=(0, 0.75, 0.65), square=3, fine_family=SILVER, smooth=1))
    head = [S.turned("EagleBoss", "Iron", [(0, 0.05), (0.09, 0.03), (0.12, -0.02)], 8, at=(0, -0.62, 0.62), rot=(90, 0, 0), fine_family=SILVER), S.stud((0, -0.67, 0.62), 0.045, "Gem#C8502C~s0.2~h0", 0)]
    chain = S.bar("Chain", "Iron", [(-0.66, -0.6, 0.72), (-0.3, -0.62, 0.62), (0, -0.61, 0.6), (0.3, -0.62, 0.62), (0.66, -0.6, 0.72)], [(0.024, 0.02)] * 5, segs=4, square=2, fine_family=SILVER)
    front = _panel("EagleFront", [FLAME, JET, SILVER], 0.56, -0.88, 0.88, 0.84, _eagle, 0.46, 0.06)
    return _on("UpperTorso", [cape, collar, front, wings, chain, head])


def cassio_belt():
    """A flame sash, and a duelling glove tucked in it: he carries it to throw."""
    sash = _sash("Sash", FLAME)
    tail = S.bar("SashTail", "Cloth", [(-0.56, -0.6, 0.1), (-0.6, -0.7, -0.1), (-0.64, -0.72, -0.6), (-0.66, -0.74, -1.0)], [(0.1, 0.03), (0.12, 0.03), (0.16, 0.026), (0.2, 0.014)], side=(1, 0, 0), square=3, fine_family=FLAME, smooth=2)
    kid, stitch = "Cloth#EADFCB~s0.8", lambda u, v: (np.abs(np.abs((v * 2) % 1 - 0.5) - 0.13) < 0.018) & (u > 0.35)

    def glove_(u, v):  # folded once over the sash: the wide cuff in front, the hand below it
        w = (v - 0.5) * 2
        wide = np.interp(u, (0, 0.3, 0.45, 0.7, 1), (0.25, 0.21, 0.16, 0.2, 0.19))
        return 0.55 + wide * w, np.interp(u, (0, 0.12, 0.45, 1), (-0.66, -0.73, -0.7, -0.75)) + 0.03 * w ** 2, np.interp(u, (0, 0.12, 0.45, 1), (0.34, 0.36, 0.02, -0.4))
    glove = [S.skin("Glove", "Cloth", glove_, (0, 0.12, 0.45, 0.7, 1), np.linspace(0, 1, 4), 0.045, lambda u, v: 0.012 * ((u < 0.1) | (np.abs(u - 0.45) < 0.03)) - 0.01 * stitch(u, v), [kid, JET], lambda u, v: ((u < 0.07) | (np.abs(u - 0.45) < 0.02) | stitch(u, v)).astype(int), fine=(160, 110))]
    glove += [S.bar(f"Finger{k}", "Cloth", [(0.41 + 0.095 * k, -0.755, -0.37), (0.4 + 0.1 * k, -0.765, -0.56), (0.4 + 0.1 * k, -0.76, (-0.68, -0.76, -0.75, -0.66)[k])], [(0.046, 0.03), (0.046, 0.03), (0.03, 0.02)], side=(1, 0, 0), square=2.6, fine_family=kid, follow=True) for k in range(4)]
    return _on("LowerTorso", [sash, tail, glove])


def cassio_ring():
    """The signet of his house on the right hand: a broad silver band, a dark stone cut with the eagle."""
    band = S.bar("Band", "Iron", [(-0.44, -0.5, 0.0), (0, -0.512, 0.0), (0.44, -0.5, 0.0)], [(0.04, 0.02)] * 3, side=(0, 0, 1), square=4, fine_family=SILVER, follow=True)
    seal = _disc("Signet", (0, -0.53, 0.0), 0.125, "Bone#2C2A33~r0.4~h0", SILVER, lambda x, z: _eagle(x * 1.25, z * 1.25), flat=0.03)
    return _on("Hand", [band, seal])


# --------------------------------------------------------------------------
# Teo Marrane: pear green and patched leather, and the still he would rather talk about
# --------------------------------------------------------------------------
PEAR, PEAR_DARK = "Cloth#A2AE4E~s1.4", "Cloth#5E6A2C~s1.4"


def teo():
    """A short open vest with rolled lapels, a rack of new-wave bottles across the chest, a copper coil on his back."""
    def vest_(u, v):
        a = 2 * np.pi * (0.1 + 0.8 * v)
        s, c = np.sin(a), -np.cos(a)
        out = np.interp(u, (0, 0.16, 0.34, 1), (0.6, 0.94, 1.045, 1.05))
        deep = np.interp(u, (0, 0.16, 0.34, 1), (0.86, 0.62, 0.53, 0.53))
        return -out * _round(s, 0.4), out * deep * _round(c, 0.4), np.interp(u, (0, 0.16, 0.34, 1), (0.88, 0.86, 0.7, -0.62))
    patch = lambda u, v: (np.abs(v - 0.7) < 0.05) & (np.abs(u - 0.62) < 0.12)
    vest = S.skin("Vest", "Cloth", vest_, (0, 0.16, 0.34, 1), np.linspace(0, 1, 19), 0.035, lambda u, v: 0.01 * (_hem(u, v, 0.035, 2.4) | patch(u, v)), [PEAR, PEAR_DARK, "Cloth#B07A4C~s1.8"], lambda u, v: np.where(_hem(u, v, 0.035, 2.4), 1, np.where(patch(u, v), 2, 0)), fine=(200, 560))
    line = lambda t: np.array([-0.78 + 1.6 * t, -0.62, 0.6 - 1.15 * t])
    belt = S.bar("Bandolier", "Leather", [(-0.86, 0.1, 0.84), (-0.82, -0.44, 0.82), tuple(line(0)), tuple(line(0.5)), tuple(line(1)), (0.98, -0.3, -0.72)], [(0.1, 0.018)] * 6, side=(0.6, 0, 0.8), fine_family="Leather#B98254~s3~h0.4", smooth=1)
    bottles = []
    for i, colour in enumerate(("#B8C452", "#D89A3C", "#C2566A", "#7FA88C")):
        x, y, z = line(0.13 + 0.24 * i)
        bottles.append([forge.place(o, at=(x, y - 0.07, z), rot=(0, 0, 0)) for o in S._flat(S.turned(f"Bottle{i}", "Iron", [(0, 0.2), (0.028, 0.2), (0.03, 0.1), (0.072, 0.04), (0.075, -0.13), (0, -0.14)], 7, fine_family=f"Gem{colour}~s0.15~h0",
                                                                                                        fine_profile=[(0, 0.2), (0.034, 0.2), (0.034, 0.17), (0.027, 0.165), (0.028, 0.1), (0.05, 0.07), (0.072, 0.03), (0.075, -0.13), (0, -0.14)]))])
        bottles.append(S.detail(forge.place(forge.lathe(f"Cork{i}", "Bone#B98A5C~r1.5", [(0, 0.24), (0.024, 0.235), (0.026, 0.19), (0, 0.19)], 10), at=(x, y - 0.07, z))))
    copper = "Brass#B8683C~r0.9~h0.2"
    ts = np.linspace(0, 1, 29)
    worm = S.bar("Worm", "Brass", [(0.3 * np.cos(2 * np.pi * 3.5 * t), 0.84 + 0.2 * np.sin(2 * np.pi * 3.5 * t), 0.62 - 0.95 * t) for t in ts], [(0.042, 0.042)] * 29, segs=4, square=2, fine_family=copper)
    pot = S.turned("Pot", "Brass", [(0, 0.24), (0.1, 0.22), (0.3, 0.08), (0.34, -0.1), (0.26, -0.2), (0, -0.2)], 10, squash=0.75, at=(0, 0.82, -0.5), fine_family=copper)
    ties = [S.bar(f"Tie{x}", "Leather", [(x * 0.4, 0.57, 0.66), (x * 0.36, 0.6, 0.2), (x * 0.3, 0.64, -0.46)], [(0.045, 0.016)] * 3, side=(1, 0, 0), fine_family="Leather#8A6242~s3~h0.4") for x in (-1, 1)]
    return _on("UpperTorso", [vest, belt, bottles, worm, pot, ties])


def teo_belt():
    """A tasting funnel and a rag stained four colours."""
    copper = "Brass#B8683C~r0.9~h0.2"
    funnel = S.turned("Funnel", "Brass", [(0, 0.1), (0.17, 0.12), (0.18, 0.1), (0.045, -0.06), (0.03, -0.24), (0, -0.24)], 9, at=(-0.6, -0.78, -0.24), fine_family=copper)
    loop = S.bar("Loop", "Leather", [(-0.6, -0.58, 0.1), (-0.6, -0.72, 0.04), (-0.6, -0.78, -0.14)], [(0.035, 0.014)] * 3, side=(1, 0, 0), fine_family="Leather#5E4230~s4~h0.5")
    rag = S.skin("Rag", "Cloth", lambda u, v: (0.56 + 0.3 * (v - 0.5) * (1 + 0.5 * u), -0.62 - 0.13 * np.clip(u * 4, 0, 1) - 0.03 * np.cos(v * 9) * u, 0.12 - 0.85 * u + 0.08 * np.abs(v - 0.5)), (0, 0.25, 1), np.linspace(0, 1, 4), 0.035, None, ["Cloth#DCD2BC~s1.6", "Cloth#C2566A~s1.4", "Cloth#D89A3C~s1.4", "Cloth#7FA88C~s1.4", "Cloth#8E9A3C~s1.4"],
                 lambda u, v: np.where(np.hypot((v - 0.3) * 0.5, u - 0.4) < 0.09, 1, np.where(np.hypot((v - 0.75) * 0.5, u - 0.52) < 0.08, 2, np.where(np.hypot((v - 0.35) * 0.5, u - 0.74) < 0.1, 3, np.where(np.hypot((v - 0.8) * 0.5, u - 0.85) < 0.07, 4, 0)))), fine=(140, 60))
    return _on("LowerTorso", [_belt("Belt", 0.06, "Leather#7C5236~s3~h0.6", "Leather#46301F~s4~h0.5"), funnel, loop, rag])


# --------------------------------------------------------------------------
# Madonna Livia of Baroleris: two colours in perfect balance
# --------------------------------------------------------------------------
PLUM, PLUM_DARK, SAGE, PEARL = "Cloth#7C3A4C~s1.2", "Cloth#4C2430~s1.2", "Cloth#90A48C~s1.2", "Bone#EDE6DA~r0.5~h0"


def livia():
    """One shoulder plum, the other sage, and a collar of lace fanned evenly between them."""
    half = lambda u, v: v > 0.5
    paint = lambda u, v: np.where(_hem(u, v, 0.045) | (np.abs(v - 0.5) < 0.004), 2, np.where(half(u, v), 1, 0))
    cape = _cape("Capelet", [PLUM, SAGE, "Cloth#D9CBA2~s2"], 0.12, 0.76, 1.2, -0.05, -0.55, deep=0.58, ranks=21, paint=paint, relief=lambda u, v: 0.008 * _hem(u, v, 0.045))

    def fan(u, v):
        a = 2 * np.pi * (0.17 + 0.66 * v)
        r = 0.62 + 0.5 * np.maximum(u, 0)
        up = np.clip(-np.cos(a), 0, 1)
        return -r * np.sin(a), 0.1 - r * 0.8 * np.cos(a), 0.88 + (0.12 + 0.62 * up) * u
    spoke = lambda u, v: np.abs((v * 22) % 1 - 0.5) > 0.42
    eye = lambda u, v: np.hypot(((v * 22) % 1 - 0.5), (u * 5) % 1 - 0.5) < 0.2
    ruff = S.skin("Ruff", "Cloth", fan, (0, 0.5, 1), np.linspace(0, 1, 15), 0.025, lambda u, v: 0.01 * spoke(u, v) - 0.008 * eye(u, v), ["Cloth#F0E8DA~s1", "Cloth#C6B79C~s1.5"], lambda u, v: (eye(u, v) | (u > 0.94)).astype(int), fine=(130, 480))
    front = _panel("ScaleFront", [PLUM_DARK, "Cloth#E2C274~s2", "Cloth#D9CBA2~s2"], 0.6, -0.88, 0.88, 0.84, _scales, 0.4, 0.0)
    line = lambda t: (0.62 * np.sin(t), -0.6 - 0.02 * np.cos(t), 0.86 - 0.42 * np.cos(t * 0.95) ** 2)  # lies on the front and goes in under the capelet
    string = S.bar("String", "Bone", [line(t) for t in np.linspace(-1.5, 1.5, 9)], [(0.036, 0.024)] * 9, segs=4, square=2, fine_family="Bone#C9BFAE~r0.7~h0", follow=True)
    pearls = [S.stud(np.array(line(t)) - (0, 0.012, 0), 0.034, PEARL, 0) for t in np.linspace(-1.45, 1.45, 15)]
    return _on("UpperTorso", [cape, ruff, front, string, pearls])


def livia_gown():
    """Plum on her right, sage on her left. At the waist two small flasks of the same wine, held level by one bar."""
    left = lambda v: v > 0.5
    rim = lambda u, v: (np.abs(v - 0.5) < 0.006) | (np.minimum(v, 1 - v) < 0.006)
    hem = lambda u: (u > 0.9) & (u < 0.93) | (u > 0.965)
    diamond = lambda u, v: (np.abs((v * 26) % 1 - 0.5) * 0.9 + np.abs(((u - 0.62) / 0.09) % 1 - 0.5) < 0.3) & (u > 0.62) & (u < 0.89)
    gown = _skirt("Gown", (1.05, 0.565), (1.38, 1.2), 2.92, 7, [PLUM, SAGE, "Cloth#D9CBA2~s2", PLUM_DARK, "Cloth#768A74~s1.2"],
                  lambda u, v: np.where(rim(u, v) | hem(u), 2, np.where(diamond(u, v), np.where(left(v), 4, 3), np.where(left(v), 1, 0))), lambda u, v: 0.007 * (rim(u, v) | hem(u)), train=0.12)
    sash = _sash("Sash", PLUM_DARK, 0.34, 0.31, side=1.06, front=0.6, back=0.6)
    bar_ = S.bar("Yoke", "Iron", [(-0.44, -0.78, 0.04), (0, -0.8, 0.09), (0.44, -0.78, 0.04)], [(0.03, 0.03)] * 3, segs=5, square=2, fine_family=SILVER, smooth=1)
    hook = S.bar("Hook", "Iron", [(0, -0.62, 0.24), (0, -0.79, 0.2), (0, -0.8, 0.09)], [(0.028, 0.028)] * 3, segs=5, square=2, fine_family=SILVER)
    flasks = []
    for x in (-0.42, 0.42):
        flasks.append(S.turned(f"Flask{x}", "Iron", [(0, 0.03), (0.045, 0.0), (0.045, -0.11), (0.145, -0.25), (0.145, -0.38), (0, -0.46)], 9, at=(x, -0.83, -0.02), fine_family="Gem#8E2440~s0.15~h0"))
        flasks.append(S.detail(forge.place(forge.lathe(f"Neck{x}", SILVER, [(0.03, 0.05), (0.06, 0.05), (0.06, -0.04), (0.03, -0.04)], 14), at=(x, -0.83, -0.04))))
    return _on("LowerTorso", [gown, sash, bar_, hook, flasks])


# --------------------------------------------------------------------------
# Henrik Saule: a wine buyer from Lumengard, neat, grey and hard to remember
# --------------------------------------------------------------------------
CAMEL, FELT, FELT_DARK, OCHRE = "Cloth#A98A68~s1.3", "Cloth#7A6A5C~s1.2", "Cloth#54483E~s1.2", "Cloth#C09A4A~s1.3"


def saule_hat():
    at = (0, 0.16, 0.32, 0.46, 0.54, 0.58, 0.8, 1)

    def surf(u, v):  # soft felt: a pinched crown, a wide brim that has been rained on and dried on a knee
        a = 2 * np.pi * v
        r = np.interp(u, at, (0.01, 0.4, 0.6, 0.69, 0.71, 0.76, 1.0, 1.2))
        z = np.interp(u, at, (0.86, 0.95, 0.84, 0.52, 0.42, 0.37, 0.33, 0.24))
        brim = np.clip((u - 0.58) / 0.42, 0, 1)
        dent = np.clip(1 - u / 0.3, 0, 1)
        return r * np.sin(a), r * np.cos(a), z + brim * (0.1 * np.sin(2 * a + 0.6) + 0.05 * np.sin(3 * a)) - 0.1 * dent * np.exp(-(np.sin(a) * r / 0.2) ** 2)
    ribbon = lambda u: (u > 0.45) & (u < 0.55)
    hat = S.skin("Hat", "Cloth", surf, at, np.linspace(0, 1, 19), 0.045, lambda u, v: 0.014 * ribbon(u), [FELT, OCHRE, FELT_DARK], lambda u, v: np.where(ribbon(u), 1, np.where(u > 0.965, 2, 0)), fine=(180, 400))
    return _on("Head", [hat])


def _coat(u, v, at, z):
    a = 2 * np.pi * (0.07 + 0.86 * v)
    s, c = np.sin(a), -np.cos(a)
    out, deep = np.interp(u, at, (0.56, 0.94, 1.05, 1.07)), np.interp(u, at, (0.9, 0.63, 0.54, 0.55))
    return -out * _round(s, 0.42), out * deep * _round(c, 0.42), np.interp(u, at, z)


def saule():
    """A merchant's long coat, ochre where it opens; on a ribbon the shallow silver cup a buyer tastes from, stained with red wine."""
    at = (0, 0.14, 0.3, 1)
    coat = S.skin("Coat", "Cloth", lambda u, v: _coat(u, v, at, (0.92, 0.88, 0.7, -0.86)), at, np.linspace(0, 1, 21), 0.04, lambda u, v: 0.01 * _hem(u, v, 0.05, 2.2), [CAMEL, OCHRE], lambda u, v: _hem(u, v, 0.05, 2.2).astype(int), fine=(200, 620))
    collar = _collar("Collar", [FELT, OCHRE], 0.08, 0.2, gap=0.09)
    ribbon = S.bar("Ribbon", "Cloth", [(-0.34, -0.6, 0.82), (-0.2, -0.64, 0.5), (0, -0.66, 0.16), (0.2, -0.64, 0.5), (0.34, -0.6, 0.82)], [(0.035, 0.014)] * 5, fine_family="Cloth#7E2C38~s1.2", follow=True)
    cup = S.turned("Taster", "Iron", [(0, 0.0), (0.13, 0.0), (0.24, 0.1), (0.26, 0.09), (0.17, -0.03), (0, -0.04)], 12, at=(0, -0.68, -0.06), rot=(90, 0, 0), fine_family=SILVER, fine_profile=[(0, 0.03), (0.04, 0.026), (0.06, 0.0), (0.13, 0.0), (0.2, 0.06), (0.21, 0.07), (0.24, 0.1), (0.26, 0.09), (0.17, -0.03), (0, -0.04)])
    wine = S.detail(forge.place(forge.lathe("Wine", "Bone#8E1E36~r0.3~h0", [(0, 0.036), (0.045, 0.032), (0.066, 0.008), (0.13, 0.008), (0.168, 0.036)], 32), at=(0, -0.68, -0.06), rot=(90, 0, 0)))
    ear = S.loop("CupEar", "Iron", lambda u: (0.3 + 0.075 * np.sin(2 * np.pi * u), -0.75 + 0 * u, -0.06 + 0.075 * np.cos(2 * np.pi * u)), (0.022, 0.022), 8, 4, side=(0, 1, 0), families=[SILVER])
    return _on("UpperTorso", [coat, collar, ribbon, cup, wine, ear])


def saule_belt():
    """A buyer's case: sample bottles in a row, each cork numbered."""
    hide = "Leather#6E5644~s3~h0.5"
    x, y, z = 0.62, -0.84, -0.44
    case = [_box("Case", "Leather", hide, (x, y, z - 0.06), (0.32, 0.17, 0.18)), S.bar("CaseStrap", "Leather", [(x, -0.58, 0.1), (x, -0.72, 0.04), (x, y - 0.16, z + 0.14), (x, y - 0.19, z - 0.1)], [(0.05, 0.014)] * 4, side=(1, 0, 0), fine_family="Leather#40302A~s4~h0.5")]
    corks = [S.turned(f"Cork{i}{j}", "Bone", [(0, 0.07), (0.034, 0.07), (0.034, 0.0)], 5, at=(x - 0.24 + 0.12 * i, y - 0.07 + 0.14 * j, z + 0.12), fine_family="Bone#C69A68~r1.5~h0.2") for i in range(5) for j in (0, 1)]
    def tails_(u, v):
        a = 2 * np.pi * (0.1 + 0.8 * v)
        grow = np.clip(u, 0, 1) ** 0.8
        return -(1.07 + 0.16 * grow) * _round(np.sin(a), 0.32), -(0.585 + 0.28 * grow) * _round(np.cos(a), 0.32), 0.16 - 1.6 * u
    tails = S.skin("Tails", "Cloth", tails_, (0, 0.3, 1), np.linspace(0, 1, 19), 0.045, lambda u, v: 0.01 * _hem(u, v, 0.03, 2.4), [CAMEL, OCHRE], lambda u, v: _hem(u, v, 0.03, 2.4).astype(int), fine=(150, 560))
    return _on("LowerTorso", [_belt("Belt", 0.1, hide, "Leather#40302A~s4~h0.5", 0.11, front=0.6), tails, case, corks])


# --------------------------------------------------------------------------
# Sanguinius of House Sangiovessa: old wine and old silver, nothing to prove
# --------------------------------------------------------------------------
VINTAGE, VINTAGE_DARK, OLD_SILVER = "Cloth#5E1E2C~s1.2", "Cloth#38121C~s1.2", "Cloth#B9B2A4~s2.5"


def sanguinius():
    """A patriarch's mantle, wide and plain, worked with vines that carry no fruit yet; a vine-wood clasp, no jewels."""
    vine = lambda u, v: np.abs(u - 0.8 - 0.035 * np.sin(v * 2 * np.pi * 10)) < 0.007
    k = lambda v: np.floor(v * 20)
    leaf = lambda u, v: (np.abs((v * 20) % 1 - 0.5) / 0.3 + np.abs(u - 0.8 + 0.055 * np.where(k(v) % 2 == 0, 1, -1)) / 0.045) < 1
    paint = lambda u, v: np.where(vine(u, v) | leaf(u, v), 2, np.where(_hem(u, v, 0.03), 1, 0))
    mantle = _cape("Mantle", [VINTAGE, VINTAGE_DARK, OLD_SILVER], 0.09, 0.82, 1.42, -1.75, -2.3, deep=0.8, ranks=23, folds=6, paint=paint, relief=lambda u, v: 0.006 * (vine(u, v) | leaf(u, v)) + 0.008 * _hem(u, v, 0.03))
    fur = S.loop("Fur", "Cloth", lambda u: (0.86 * np.sin(2 * np.pi * u), 0.04 - 0.64 * _round(np.cos(2 * np.pi * u), 0.8), 0.86 - 0.16 * np.clip(np.cos(2 * np.pi * u), 0, 1) ** 2), (0.13, 0.11), 18, 6, side=(0.2, 0, 1), relief=lambda u, v: 0.022 * np.sin(2 * np.pi * (46 * u + 3 * v)) * np.sin(2 * np.pi * (5 * v + 11 * u)), families=["Cloth#A39C92~s3"])
    clasp = [S.bar("Clasp", "Timber", [(-0.26, -0.74, 0.62), (-0.08, -0.79, 0.57), (0.1, -0.79, 0.63), (0.28, -0.74, 0.58)], [(0.03, 0.03), (0.045, 0.04), (0.04, 0.036), (0.022, 0.022)], segs=6, square=2, fine_family="Timber#B08458~g~s2", smooth=2)]
    leafs = [S.bar(f"ClaspLeaf{i}", "Iron", [(x, -0.8, z), (x + dx * 0.5, -0.83, z - 0.07), (x + dx, -0.81, z - 0.16)], [(0.014, 0.01), (0.06, 0.012), (0.006, 0.006)], side=(1, 0, 0.3), square=2, fine_family=SILVER, smooth=1) for i, (x, z, dx) in enumerate(((-0.1, 0.55, -0.05), (0.12, 0.58, 0.06)))]
    return _on("UpperTorso", [mantle, fur, clasp, leafs])


def sanguinius_robe():
    """A long robe; at the sash one small glass, turned down, because the host drinks last."""
    panel = lambda u, v: np.abs(v - 0.5) < 0.05
    rim = lambda u, v: np.abs(np.abs(v - 0.5) - 0.05) < 0.005
    hem = lambda u: u > 0.94
    robe = _skirt("Gown", (1.05, 0.565), (1.3, 1.16), 2.92, 7, [VINTAGE_DARK, VINTAGE, OLD_SILVER], lambda u, v: np.where(rim(u, v) | (np.abs(u - 0.94) < 0.006), 2, np.where(panel(u, v) | hem(u), 1, 0)), lambda u, v: 0.007 * rim(u, v), train=0.12)
    sash = _sash("Sash", VINTAGE, 0.34, 0.31, side=1.06, front=0.6, back=0.6)
    glass = S.turned("Glass", "Iron", [(0, 0.17), (0.075, 0.165), (0.016, 0.12), (0.016, 0.0), (0.085, -0.08), (0.095, -0.2), (0, -0.19)], 9, at=(0.56, -0.79, -0.18), fine_family=GLASS)
    cord = S.bar("GlassCord", "Cloth", [(0.56, -0.63, 0.14), (0.56, -0.76, 0.08), (0.56, -0.79, -0.05)], [(0.018, 0.018)] * 3, segs=4, square=2, fine_family=OLD_SILVER)
    return _on("LowerTorso", [robe, sash, glass, cord])


ITEMS = {"NpcIlaria": ilaria, "NpcIlariaSkirt": ilaria_skirt, "NpcCassio": cassio, "NpcCassioBelt": cassio_belt, "NpcCassioRing": cassio_ring,
         "NpcTeo": teo, "NpcTeoBelt": teo_belt, "NpcLivia": livia, "NpcLiviaGown": livia_gown,
         "NpcSauleHat": saule_hat, "NpcSaule": saule, "NpcSauleBelt": saule_belt, "NpcSanguinius": sanguinius, "NpcSanguiniusRobe": sanguinius_robe}
UNIT_OF = {"NpcIlaria": "UpperTorso", "NpcIlariaSkirt": "LowerTorso", "NpcCassio": "UpperTorso", "NpcCassioBelt": "LowerTorso", "NpcCassioRing": "Hand",
           "NpcTeo": "UpperTorso", "NpcTeoBelt": "LowerTorso", "NpcLivia": "UpperTorso", "NpcLiviaGown": "LowerTorso",
           "NpcSauleHat": "Head", "NpcSaule": "UpperTorso", "NpcSauleBelt": "LowerTorso", "NpcSanguinius": "UpperTorso", "NpcSanguiniusRobe": "LowerTorso"}
MAP_SIZE = {name: 256 if name in ("NpcSauleHat", "NpcCassioRing") else 512 for name in ITEMS}
S.CAGE_OF.update({name: {"Head": 0.05, "UpperTorso": 0.05, "LowerTorso": 0.12, "Hand": 0.12}[part] for name, part in UNIT_OF.items()})  # in shares of the body part
