"""The other three versions of every forged metal: Medium, Light (Dexterity) and Mystic (Arcane). The heavy sets are the plate modules.

Purpose: one smith per metal (its tones, its surface, its plate outline, its cloth), and one pattern per version, so the four versions
of a metal look alike and the eleven metals look different. Medium = the heavy set's own chest and helmet without face and hip
plates, over more coat. Light = a leather jerkin with a few small plates and an arming coif. Mystic = a robe, mantle and mask round a great stone.
Dependencies: plate.py, armour_smith.py, armour_irons.py, armour_cast.py, armour_noble.py, armour_shapes.py.
Public API: SMITHS, ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Set names: <Metal>Med, <Metal>Dex, <Metal>Arcane.
"""
from __future__ import annotations

import math
from dataclasses import dataclass, replace
from typing import Callable

import numpy as np

import armour_cast as C
import armour_irons as I
import armour_noble as N
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_smith import BOX, ELBOW, FULL, GEM, GEM_DIM, HIPS, KNEE, border, heading, near
from plate import Tone, disc, groove, limb, noise, panel, ribbon, ridge, rivets, roll, shard, smooth

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True  # limbs are modelled as left limbs, see pack.py
S.OUTLINE.update({
    "round": ([0, 0.12, 0.32, 0.55, 0.80, 1], [0.34, 0.74, 0.97, 1.0, 0.84, 0.40]),
    "block": ([0, 0.14, 0.86, 1], [0.80, 1.0, 1.0, 0.80]),
    "shield": ([0, 0.16, 0.42, 0.80, 1], [0.06, 0.56, 0.90, 1.0, 0.92]),
    "chip": ([0, 0.24, 0.60, 0.84, 1], [0.08, 0.78, 1.0, 0.70, 0.20]),
    "mitre": ([0, 0.30, 0.62, 0.84, 1], [1.0, 1.0, 0.86, 0.50, 0.03]),
})


def fluted(c):
    return A.flutes(c.x, 0.15, 0.016) * smooth(0.075, 0.12, c.e) + border(c, 0.04, 0.022, 0.014)[0]


def beaten(c):
    curl = A.whorl(c.x, c.y, 0, c.height * 0.52, min(c.width, c.height) * 0.27, 2.2)
    return A.beaten(c, 5) + ridge(curl, 0.018, 0.013) + border(c, 0.04, 0.024, 0.015)[0]


def struck(c):
    return I.drawn(c, 9, 0.18) + border(c, 0.036, 0.022, 0.014)[0] + I.rivet4(c.x, c.y, [(0, c.height * 0.24), (0, c.height * 0.80)], 0.036, 0.026)


def wedge(c):
    v = np.abs((c.y - 0.55 * np.abs(c.x)) % 0.20 - 0.10)
    return I.filed(c, 5, 30) + groove(v, 0.013, 0.014) * smooth(0.05, 0.08, c.e) + I.bevel(c, 0.045, 0.013)


def flaked(c):
    scar = np.zeros_like(c.x)
    for cx, cy, r in ((-0.24, 0.18, 0.26), (0.26, 0.5, 0.24), (-0.10, 0.80, 0.22), (0.22, 0.08, 0.2)):
        d = np.hypot(c.x - cx * c.width, c.y - cy * c.height) / (r * max(c.width, c.height))
        scar = np.minimum(scar, np.where(d < 1, -0.030 * (1 - d * d), 0))
    return scar * smooth(0.0, 0.05, c.e)


def mooned(c):
    r = min(c.width, c.height)
    return N.rings(c, c.x, c.y - c.height * 0.72, (r * 0.30, r * 0.52), 0.012) + border(c)[0]


@dataclass
class Smith:
    heavy: dict  # the metal's own heavy builders
    main: Tone
    deep: Tone
    rim: Tone
    cloth: Tone
    leather: Tone
    shape: str  # outline of its plates
    skin: dict  # relief and layers of its plates
    hues: tuple  # tints of the real cloth: skirt, cloak, long skirt, cape
    keep: tuple  # parts of the heavy chest a Medium set keeps (by the start of their names)
    drop: tuple  # parts of the heavy helmet a Medium set leaves off: the face stays open
    cheeks: bool = True
    flat: bool = False  # faceted plates
    segs: int = 10
    cap: tuple = ("Cap",)  # the heavy shoulder parts a Medium set keeps
    name: str = ""
    hat: Callable = None  # the Light set's hat (HATS)
    crown: Callable = None  # the Mystic set's crown (HATS)


GOLDEN = N.gilt(0, -0.15, 30, 0.6, 0.12, 0.05)
SMITHS = {
    "Copper": Smith(A.BUILDERS["Copper"], A.CU, A.CU_DEEP, A.WIRE, A.OCHRE, A.TAN, "round", dict(relief=beaten, layers=A.wired("bts")), ("#C08E48", "#83C4AE", "#8E5A34", "#5E9484"),
                    ("Pectoral", "GreatDisc", "Sun", "Yoke", "Belt", "Gem", "Bedroll", "Roll", "Jack", "CoatCollar"), ("Mask",), cap=("Cap", "Roundel", "CoatSleeve")),
    "Iron": Smith(I.BUILDERS["Iron"], I.IR, I.IR_BAND, I.IR_BAND, I.MADDER, I.STRAP, "ray", dict(relief=struck), ("#96483A", "#7C3A2C", "#6A3228", "#7C3A2C"),
                  ("Jack", "CoatCollar", "Lame", "Saltire", "Gem", "Back", "Strap", "Belt"), ("Face",), segs=4, cap=("Cap", "CoatSleeve")),
    "Steel": Smith(A.BUILDERS["Steel"], A.ST, A.ST_DEEP, A.GILT, A.BLUE, A.HIDE, "shield", dict(relief=fluted, layers=A.gilded("bts", 0.04)), ("#3C528A", "#3C528A", "#2A3C66", "#2A3C66"),
                   ("Breast", "Plackart", "Belt", "Gem", "CoatCollar"), ("Visor", "Pivot"), cap=("Cap", "CoatSleeve")),
    "ColdIron": Smith(I.BUILDERS["ColdIron"], I.CI, I.CI_DEEP, I.CI_DEEP, I.BONE, A.PITCH, "lancet", dict(relief=wedge), ("#C4BAA6", "#A9B4BE", "#8E98A2", "#D8D4C8"),
                      ("Jack", "Fleece", "Breast", "Back", "Strap", "Gem", "Nail", "SideStaple"), ("Prow",), flat=True, segs=4, cap=("Cap", "CoatSleeve")),
    "CrimsonSteel": Smith(C.BUILDERS["CrimsonSteel"], C.CR, C.CR, C.CR, C.CR_COAT, A.PITCH, "drop", dict(relief=lambda c: C.runs(c, 2.5, 0.8, 0.042) * smooth(0.04, 0.14, c.e) + C.lip(c, "btlr", 0.018)), ("#40363A", "#5A2A30", "#40363A", "#4A2026"),
                          ("Jack", "CoatCollar", "Breast", "Heart", "Gem", "Back", "Strap", "Belt", "Pour", "FirstPour"), ("Face",), cheeks=False, cap=("Cap", "CoatSleeve", "Fore", "Hind")),
    "Mithral": Smith(C.BUILDERS["Mithral"], C.MI, C.MI_DEEP, C.MI_WIRE, C.SAGE, A.TAN, "leaf", dict(relief=C.vein), ("#B4C4A8", "#8FA486", "#7E927A", "#A8BCA0"),
                     ("Jack", "CoatCollar", "Rib", "Back", "Strap", "Waist", "Gem", "Seed", "Pouch"), ("Crown-1", "Crown1"), cheeks=False, segs=8, cap=("Cap", "CoatSleeve", "Leaf2", "Leaf1", "Knot")),
    "Adamantine": Smith(C.BUILDERS["Adamantine"], C.AD, C.AD, C.AD_KEY, C.EARTH, A.PITCH, "block", dict(relief=lambda c: C.ground(c, 0.07, 0.03)), ("#86634A", "#6E5038", "#5E4632", "#4A6A58"),
                        ("Jack", "CoatCollar", "Half", "Key", "Gem", "Back", "Strap", "Belt", "Plumb"), ("Face",), cheeks=False, flat=True, segs=4, cap=("Cube", "Key", "CoatSleeve")),
    "Silver": Smith(N.BUILDERS["Silver"], N.SI, N.SI_DEEP, N.SI_DEEP, N.NIGHT, A.PITCH, "round", dict(relief=mooned, layers=N.INK), ("#3A3A44", "#5A5C68", "#33333E", "#6A6C7A"),
                    ("Jack", "CoatCollar", "Breast", "Back", "Gem", "Strap", "Belt", "Dial", "MoonDial"), ("Face",), segs=12, cap=("Moon", "CoatSleeve")),
    "Gold": Smith(N.BUILDERS["Gold"], N.UNDER, N.GO, N.GO, N.IVORY, A.TAN, "shell", dict(relief=GOLDEN["relief"], layers=GOLDEN["layers"]), ("#E4D8BA", "#FFC24A", "#D8C89A", "#C79A3E"),
                  ("Jack", "CoatCollar", "Breast", "Sun", "Gem", "Back", "Strap", "Belt", "Dial", "Sundial", "Gnomon"), ("Mask",), segs=16, cap=("Cap", "Sun", "CoatSleeve")),
    "Platinum": Smith(N.BUILDERS["Platinum"], N.PL, N.PL_RIM, N.PL_RIM, N.PLUM, N.BOOK, "arch", N.laced(0.15, 0.05), ("#5E3E64", "#8A5E92", "#4E3254", "#C9BFCB"),
                      ("Jack", "CoatCollar", "Breast", "Back", "Gem", "Strap", "Belt", "Cover", "Leaves", "Book"), ("Lattice",), cheeks=False, segs=8, cap=("High", "Crown", "CoatSleeve")),
    "Obsidian": Smith(A.BUILDERS["Obsidian"], A.OB, A.OB, A.SOOT, A.CHAR, A.PITCH, "chip", dict(relief=flaked, layers=lambda c, h: [(A.broken(c), A.CHIP)]), ("#6B696B", "#6B696B", "#5A565E", "#4A4452"),
                      ("Coat", "Rib", "Blade", "Heart", "Collar", "Belt", "Gem", "Gourd"), ("Mask", "Slit"), flat=True, segs=6, cap=("Cap", "CoatSleeve", "Top", "Tie", "Knot")),
}


# ===================================================================================== shared
def flat(parts):
    out = []
    for p in parts:
        out += flat(p) if isinstance(p, list) else [p]
    return out


def keep(parts, names):
    return [p for p in flat(parts) if p.name.startswith(tuple(names))]


def plate(m, name, rows, centre, half, shape=None, tone=None, **kw):
    """One plate in the metal's own outline and surface."""
    kw = {**m.skin, "belly": 0.04, "us": 7, **kw}
    made = S.lobe(name, rows, centre, half, shape or m.shape, tone or m.main, **kw)
    at = list(np.asarray(made.vs, float))  # a long straight stretch needs a row in between to follow a rounded shoulder
    made.vs = np.array(sorted(at + [a + (b - a) * k / n for a, b in zip(at, at[1:]) for n in [math.ceil((b - a) / 0.3)] for k in range(1, n)]))
    return I.cut(made) if m.flat else made


def stone(m, at, out, r, deep=1.0):
    """The gem in a collar of the metal, with the metal's own number of sides."""
    x, y, z = at
    return [disc("GemRim", at, out, r * 1.45, [(1, -0.05), (0.98, 0.03 * deep), (0.72, 0.04 * deep), (0, 0.0)], m.rim, max(m.segs, 4)),
            disc("Gem", tuple(np.array(at) + 0.01 * np.array(out)), out, r, [(1, 0.0), (0.72, 0.045 * deep), (0, 0.065 * deep)], GEM, max(m.segs, 4))]


def bright(m):
    """The metal itself, for parts with no pattern of their own: Gold's plates start black and are gilded."""
    return N.GO if m.main is N.UNDER else m.main


def shade(tone, k):
    """The same dye, deeper or paler."""
    f = lambda h: "#" + "".join("%02x" % int(np.clip(int(h[i:i + 2], 16) * k, 0, 255)) for i in (1, 3, 5))
    return replace(tone, base=f(tone.base), light=f(tone.light), dark=f(tone.dark))


def folds(count, height=0.05, seed=4):
    """Cloth hanging in soft upright folds."""
    def relief(c):
        k = c.u * count + 0.5 * noise(c.x * 0.7, c.y * 0.8, 1.6, seed)
        return height * (0.5 + 0.5 * np.cos(2 * math.pi * k)) ** 1.4 * (1 - 0.55 * c.v)
    return relief


def hemmed(count, tone, height=0.05, wide=0.07, seed=4):
    """Folds with a woven border along the foot."""
    fold = folds(count, height, seed)
    return dict(relief=lambda c: fold(c) + 0.012 * smooth(wide + 0.006, wide - 0.006, c.eb), layers=lambda c, h: [(smooth(wide + 0.005, wide - 0.005, c.eb) * smooth(0.010, 0.016, np.abs(c.eb - wide * 0.45)), tone)])


def collar(tone, high=0.90):
    return limb("CoatCollar", [(0.74, 0.70, 0.575), (0.82, 0.735, 0.60), (high, 0.66, 0.54), (high - 0.01, 0.52, 0.42)], FULL, 3, us=17, vs=4, tone=tone, rims="", relief=lambda c: 0.012 * np.sqrt(np.abs(np.sin(c.u * math.pi * 22))))


def belt(tone, rim, z=-0.61, wide=0.075):
    """A belt with a buckle in front."""
    parts = [limb("Belt", [(z - wide, 1.0, 0.60), (z, 1.0, 0.625), (z + wide, 1.0, 0.60)], FULL, 5, us=13, vs=3, tone=tone, rims="", relief=lambda c: groove(np.abs(c.y - c.height / 2) - wide * 0.62, 0.009, 0.007))]
    return parts + [disc("Buckle", (0, -0.625, z), (0, -1, 0), 0.115, [(1, -0.02), (0.96, 0.035), (0.62, 0.035), (0.55, 0.005), (0, 0.0)], rim, 4)]


def pouch(at, tone, rim, size=0.15, turn=0.0):
    """A small stitched belt pouch."""
    rows = [(-1.25, 0.80, 0.42), (-0.9, 0.98, 0.56), (0.2, 0.95, 0.54), (0.75, 0.80, 0.40)]
    parts = [limb("Pouch", [(z * size, a * size, b * size) for z, a, b in rows], FULL, 5, us=9, vs=4, tone=tone, rims="b", relief=lambda c: groove(np.abs(c.v - 0.52), 0.05, 0.010) * 1.0),
             disc("PouchStud", (0, -0.56 * size, -0.05 * size), (0, -1, 0), 0.03, [(1, 0), (0, 0.02)], rim, 6)]
    return S.small(parts, at, turn)


def seams(c, tone=None):
    """Leather cut in long panels with sewn seams."""
    k = np.abs((c.u * 6) % 1 - 0.5) * c.width / 6
    return groove(k, 0.014, 0.012) + 0.010 * ((np.abs(k - 0.035) < 0.009) & ((c.y % 0.07) < 0.04)) + 0.022 * (noise(c.x, c.y, 1.4, 8) - 0.5)


def waist(tone, relief=None, layers=None):
    """The coat between the belt and the top of the skirt."""
    return limb("CoatWaist", [(-1.24, 1.0, 0.555), (-0.9, 1.0, 0.56), (-0.60, 1.0, 0.56)], FULL, 7, us=13, vs=3, tone=tone, rims="", relief=relief or A.quilt, layers=layers)


def sleeve(m):
    """The arming coat's sleeve, reaching up under the shoulder cap."""
    return limb("CoatSleeve", [(-0.60, 0.56, 0.56), (-0.42, 0.595, 0.595), (-0.10, 0.58, 0.58), (0.36, 0.575, 0.575)], FULL, 5.0, us=BOX, vs=5, tone=m.cloth, rims="b", thick=0.05, relief=A.quilt, layers=A.stitches(m.cloth))


def pants(m):
    return [S.coat_leg(m.cloth)]


# ===================================================================================== Medium
def med_helm(m):
    parts = [p for p in flat(m.heavy["Helm"]()) if not p.name.startswith(m.drop)]
    if m.cheeks:
        for s in (-1, 1):
            parts.append(plate(m, f"Cheek{s}", [(-0.56, 0.68, 0.70), (-0.24, 0.71, 0.735), (0.18, 0.70, 0.715)], s * 72, 24, "shield", n=2.6, us=5, belly=0.02))
    return parts


def med_torso(m):
    parts = keep(m.heavy["Torso"](), m.keep)
    if not any(p.name in ("Jack", "Coat") for p in parts):
        parts = I.coat(m.cloth, collar=False) + parts + shoulder_straps(m)
    if not any(p.name.startswith(("Belt", "Waist")) for p in parts):
        parts += belt(m.leather, m.rim)
    if not any(p.name.startswith("Back") for p in parts):
        parts.append(plate(m, "BackPlate", [(-0.10, 1.0, 0.61), (0.28, 1.0, 0.62), (0.70, 0.97, 0.585)], 180, 44, n=6, belly=0.0, thick=0.04, us=7))
    # a sash of the coat's cloth, knotted on the hip
    dark = shade(m.cloth, 0.82)
    parts.append(waist(m.cloth, layers=A.stitches(m.cloth)))
    parts.append(ribbon("Sash", [(0.66, -0.66, -0.52), (0.70, -0.76, -0.72), (0.74, -0.80, -1.02), (0.76, -0.78, -1.32)], 0.20, dark, across=(1, 0.25, 0), us=6, vs=3, bow=0.03, thick=0.03, rims="btlr", back=True, relief=lambda c: 0.03 * np.cos(c.y / c.height * 4 * math.pi)))
    parts.append(limb("SashKnot", [(-0.11, 0.05, 0.04), (0.0, 0.125, 0.08), (0.11, 0.05, 0.04)], FULL, 2.4, at=(0.66, -0.68), us=9, vs=3, tone=dark, rims=""))
    for p in parts[-1:]:
        p.moves.append(lambda q: q + np.array([0, 0, -0.56]))
    return parts


def shoulder_straps(m):
    out = []
    for s in (-1, 1):
        path = [(s * 0.62, -0.60, 0.62), (s * 0.63, -0.50, 0.83), (s * 0.63, 0.0, 0.885), (s * 0.62, 0.50, 0.845), (s * 0.60, 0.59, 0.56)]
        out.append(ribbon(f"Strap{s}", path, 0.20, m.leather, across=(1, 0, 0), us=7, vs=2, thick=0.03, rims="bt", flip=True, relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006)))
    return out


def med_pauldron(m, left=False):
    """The heavy shoulder without its hanging plates, a little smaller, over a whole coat sleeve."""
    made = [p for p in keep(m.heavy["Pauldron"](), m.cap) if p.name != "CoatSleeve"] + [sleeve(m)]
    if m.main is N.UNDER:
        made += [p for p in flat(m.heavy["Pauldron"]()) if p.name in ("Ray1", "Ray3", "Ray5")]
    for p in made:
        if p.name != "CoatSleeve":
            p.moves.append(lambda q: q * np.array([0.93, 0.93, 0.90]) + np.array([0, 0, 0.07]))
    return made


def half_plate(m, name, rows, centre, half, straps, r, shape="shield", **kw):
    """A plate on the outer side of a limb, buckled round it with leather."""
    parts = [plate(m, name, rows, centre, half, shape, **kw)]
    for i, z in enumerate(straps):
        parts.append(limb(f"Buckled{i}", [(z, r, r), (z + 0.10, r, r)], FULL, 6, us=BOX, vs=2, tone=m.leather, rims="", relief=lambda c: groove(c.eb - 0.016, 0.008, 0.006) + groove(c.et - 0.016, 0.008, 0.006)))
    return parts


def coat_arm_low(m):
    return limb("Sleeve", [(-0.50, 0.545, 0.545), (0.0, 0.555, 0.555), (0.44, 0.545, 0.545)], FULL, 6, us=BOX, vs=4, tone=m.cloth, relief=A.quilt, layers=A.stitches(m.cloth), rims="")


def med_bracer(m):
    return [coat_arm_low(m), A.joint(m.cloth, ELBOW)] + half_plate(m, "Half", [(-0.46, 0.60, 0.60), (0.0, 0.615, 0.615), (0.46, 0.61, 0.61)], 90, 60, (-0.32, 0.20), 0.575, n=5, us=7, flip=False)


def med_glove(m):
    return [S.glove(m.leather), limb("Cuff", [(0.02, 0.60, 0.60), (0.16, 0.625, 0.625), (0.28, 0.66, 0.66)], FULL, 5, us=BOX, vs=3, tone=m.leather, rims="tb", back=True, thick=0.035, relief=lambda c: groove(c.et - 0.035, 0.01, 0.008)),
            plate(m, "Back", [(-0.17, 0.59, 0.59), (0.0, 0.60, 0.60), (0.14, 0.60, 0.60)], 90, 32, "shield", belly=0.02, thick=0.035, us=5)]


def med_greave(m):
    boot = limb("Shaft", [(-0.60, 0.56, 0.57), (-0.1, 0.565, 0.575), (0.36, 0.56, 0.565)], FULL, 6, us=BOX, vs=3, tone=m.leather, rims="", relief=seams)
    return [boot, A.joint(m.cloth, KNEE)] + half_plate(m, "Shin", [(-0.56, 0.60, 0.63), (0.0, 0.605, 0.645), (0.44, 0.60, 0.63)], 4, 31, (-0.36, 0.16), 0.585, shape="lancet", n=5, us=7, belly=0.08) \
        + [S.poleyn("Knee", [(0.30, 0.60, 0.635), (0.62, 0.605, 0.65), (0.96, 0.585, 0.61)], "lancet", m.main, n=4.5, edge=N.moon_knee if m.name == "Silver" else m.skin["relief"], layers=m.skin.get("layers"))]


def med_boot(m):
    toe = [(-0.34, 0.60, 0.400), (-0.54, 0.595, 0.36), (-0.72, 0.545, 0.30), (-0.90, 0.40, 0.19), (-0.965, 0.27, 0.002)]  # a cap from sole to sole
    parts = S.sole(m.leather, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012))
    parts += A.shoe("Toe", m.main, toe, lambda c: border(c, 0.036, 0.022, 0.014, "b")[0], us=A.ARCH)
    parts[-1].rims, parts[-1].thick = "b", 0.04
    return parts


# ===================================================================================== Light
def coif(tone, span=62, crown=1.0):
    """A quilted arming coif: crown and nape, the face open."""
    rows = [(0.10, 0.64, 0.655), (0.38, 0.645, 0.665), (0.62 * crown, 0.53, 0.55), (0.76 * crown, 0.30 * crown, 0.31 * crown), (0.80 * crown, 0.004, 0.004)]
    side = [(-0.60, 0.70, 0.715), (-0.45, 0.665, 0.68), (0.14, 0.64, 0.655)]
    return [limb("Coif", rows, FULL, 2.6, us=13, vs=5, tone=tone, rims="b", thick=0.04, relief=A.quilt, layers=A.stitches(tone)),
            limb("CoifNape", side, (span, 360 - span), 2.6, us=11, vs=3, tone=tone, rims="blr", thick=0.04, back=True, relief=A.quilt, layers=A.stitches(tone))]


CAP_ROWS = [(0.26, 0.685, 0.705), (0.42, 0.68, 0.70), (0.64, 0.565, 0.585), (0.79, 0.32, 0.33), (0.84, 0.004, 0.004)]


def skullcap(m, rows=CAP_ROWS, relief=lambda c: 0.0 * c.x, **kw):
    made = limb("Skullcap", rows, FULL, 2.6, us=kw.pop("us", 13), vs=5, tone=bright(m), rims="b", thick=0.045, relief=lambda c: relief(c) + border(c, 0.036, 0.022, 0.014, "b")[0], **kw)
    return [I.cut(made) if m.flat else made]


def band(m, z=0.245, name="Band"):
    return [limb(name, [(z - 0.055, 0.69, 0.71), (z, 0.71, 0.73), (z + 0.055, 0.69, 0.71)], FULL, 2.6, us=17, vs=3, tone=m.rim, rims="bt", thick=0.035)]


def brow(m, half=22, shape=None, rows=((0.13, 0.70, 0.735), (0.32, 0.72, 0.76), (0.56, 0.64, 0.69))):
    return [plate(m, "BrowPlate", list(rows), 0, half, shape, n=2.6, us=5, belly=0.03)] + stone(m, (0, -0.80, 0.33), (0, -1, 0.15), 0.055)


def hat_copper(m):
    """A beaten kettle hat with a wide turned brim."""
    brim = limb("Brim", [(0.16, 0.90, 0.92), (0.215, 0.80, 0.82), (0.29, 0.68, 0.70)], FULL, 2.4, us=17, vs=3, tone=m.main, rims="b", back=True, thick=0.04, relief=lambda c: A.beaten(c, 7), layers=A.wired("b"))
    return skullcap(m, relief=lambda c: A.beaten(c, 6)) + [brim] + band(m, 0.31) + brow(m, 17, rows=((0.24, 0.70, 0.735), (0.42, 0.71, 0.75), (0.62, 0.60, 0.65)))[:1] + stone(m, (0, -0.79, 0.44), (0, -1, 0.25), 0.055)


def hat_iron(m):
    """Four sheets held by crossed straps and nails."""
    straps = [limb(f"Rib{t}", [(z, x + 0.022, y + 0.022) for z, x, y in CAP_ROWS], (t - 13, t + 13), 2.6, us=3, vs=5, tone=m.deep, rims="lr", thick=0.04, relief=lambda c: I.rivet4(c.x, c.y, [(0, 0.12), (0, 0.34), (0, 0.56)], 0.04, 0.026)) for t in (0, 90, 180, 270)]
    return skullcap(m, relief=lambda c: I.drawn(c, 16, 0.18)) + straps + band(m) + stone(m, (0, -0.76, 0.27), (0, -1, 0.05), 0.055)


def hat_steel(m):
    return skullcap(m, relief=lambda c: 0.024 * np.abs(np.cos(c.u * math.pi * 16)) * smooth(0.92, 0.6, c.v)) + band(m) + brow(m)


def hat_cold(m):
    """A low wedge of ice: a keel from brow to nape, cheeks of fleece."""
    rows = [(0.26, 0.69, 0.71), (0.48, 0.66, 0.69), (0.74, 0.40, 0.50), (0.90, 0.10, 0.34), (0.92, 0.004, 0.24)]
    trim = I.fleece("Fur", [(0.14, 0.72, 0.74), (0.22, 0.77, 0.79), (0.31, 0.71, 0.73)], n=2.6)
    return skullcap(m, rows, lambda c: I.filed(c, 5, 30), us=9) + [trim] + brow(m, 17, "lancet", ((0.05, 0.72, 0.80), (0.34, 0.74, 0.80), (0.66, 0.56, 0.66)))


def hat_crimson(m):
    """Poured over the head and left to run: long drops round the brow and nape."""
    runs = lambda th: -0.15 * np.abs(np.cos(np.radians(th) * 4.5)) ** 3 * (near(th, 0) > 14)
    return skullcap(m, relief=lambda c: C.runs(c, 3, 0.8, 0.03) * smooth(0.9, 0.5, c.v), low=runs) + stone(m, (0, -0.74, 0.40), (0, -1, 0.25), 0.07)


def leaves(m, turns, size, z=0.22, lean=0.0):
    out = []
    for t in turns:
        out.append(plate(m, f"Leaf{t}", [(z, 0.70, 0.725), (z + size * 0.5, 0.725, 0.75), (z + size, 0.63 - lean, 0.655 - lean)], t, 17, "leaf", n=2.6, us=5, belly=0.04, thick=0.035, rims="btlr"))
    return out


def hat_mithral(m):
    """No cap at all: a wreath of leaves on the quilt."""
    return band(m, 0.22) + leaves(m, (-160, -128, -96, -64, -32, 32, 64, 96, 128, 160), 0.30) + leaves(m, (0,), 0.44) + stone(m, (0, -0.77, 0.24), (0, -1, 0.05), 0.055)


def hat_adamant(m):
    """Low and wide: four slanted faces from the brim to a small flat top."""
    hat = limb("Skullcap", [(0.17, 0.84, 0.87), (0.27, 0.86, 0.89), (0.80, 0.46, 0.49), (0.83, 0.42, 0.45), (0.84, 0.004, 0.004)], FULL, 5.0, us=[-180, -140, -90, -40, 0, 40, 90, 140, 180], vs=5, tone=m.main, rims="b", back=True, thick=0.06, relief=lambda c: C.ground(c, 0.07, 0.03))
    return [I.cut(hat), limb("Rim", [(0.13, 0.80, 0.83), (0.19, 0.875, 0.905), (0.25, 0.86, 0.89)], FULL, 5.0, us=[-180, -140, -90, -40, 0, 40, 90, 140, 180], vs=3, tone=m.rim, rims="bt", thick=0.05)] + stone(m, (0, -0.74, 0.50), (0, -1, 0.72), 0.075)


def crescent(name, tone, radius, gap, width, at, out=(0, -1, 0), **kw):
    """A moon lying with its horns up: radius to the middle of the band, gap = the open angle at the top."""
    o = np.array(out, float) / np.linalg.norm(out)
    up = np.array((0, 0, 1.0)) - o * o[2]
    side = np.cross(o, up)
    a = np.radians(np.linspace(gap / 2, 360 - gap / 2, 15))
    lift = lambda u: 0.012 + width * np.sin(math.pi * np.clip(u, 0, 1)) ** 0.8

    def base(u, v):
        t = np.interp(u, np.linspace(0, 1, 15), a)
        r = radius + (v - 0.5) * 2 * lift(u) + 0.35 * width * (np.sin(math.pi * u) - 1)
        dome = 0.045 * (1 - (2 * v - 1) ** 2)
        return np.array(at, float) + side * (np.sin(t) * r)[..., None] + up * (np.cos(t) * r)[..., None] + o * dome[..., None]
    return K.surface(name, base, np.linspace(0, 1, 15), 3, tone, rims="btlr", thick=0.04, flip=True, **kw)


def hat_silver(m):
    """A plain cap under a lying moon."""
    return skullcap(m) + band(m) + [crescent("Moon", m.main, 0.215, 110, 0.075, (0, -0.80, 0.47), (0, -1, 0.22))] + stone(m, (0, -0.80, 0.46), (0, -1, 0.22), 0.06)


def hat_gold(m):
    """A golden cap with a band of rays, low like a dawn."""
    rays = [plate(m, f"Ray{t}", [(0.22, 0.70, 0.725), (0.36, 0.72, 0.745), (0.50 + 0.12 * (t == 0), 0.67, 0.69)], t, 14, "beam", n=2.6, us=5, belly=0.02, thick=0.035) for t in (-60, -30, 0, 30, 60)]
    return skullcap(m, relief=lambda c: 0.022 * np.abs(np.cos(c.u * math.pi * 22)) * smooth(0.92, 0.6, c.v)) + band(m, 0.21) + rays + stone(m, (0, -0.785, 0.27), (0, -1, 0.05), 0.055)


def hoops(m, top=0.93):
    """Crossed arches over the crown."""
    out = []
    for i, (dx, dy) in enumerate(((1, 0), (0, 1))):
        path = [(dx * r, dy * r * 1.03, z) for r, z in ((-0.70, 0.24), (-0.68, 0.52), (-0.50, 0.78), (0, top), (0.50, 0.78), (0.68, 0.52), (0.70, 0.24))]
        out.append(ribbon(f"Hoop{i}", path, 0.13, m.rim, across=(dy, dx, 0), us=9, vs=3, bow=0.02, thick=0.05, rims="btlr", back=True, flip=not dx, relief=lambda c: border(c, 0.028, 0.016, 0.010, "bt")[0]))
    return out


def hat_platinum(m):
    """No cap: four arches that close over the quilt."""
    return band(m) + hoops(m, 0.90) + brow(m, 20)


def hat_obsidian(m):
    """Two flakes laid back over a plain cap, the cord across."""
    flakes = [plate(m, f"Flake{s}", [(0.20, 0.71, 0.735), (0.48, 0.74, 0.76), (0.86, 0.40, 0.43)], s * 40, 42, n=2.6, us=5, belly=0.05, thick=0.06) for s in (-1, 1)]
    return skullcap(m) + flakes + [limb("Cord", [(0.20, 0.72, 0.745), (0.235, 0.75, 0.775), (0.27, 0.72, 0.745)], FULL, 2.6, us=17, vs=3, tone=A.CORD, rims="", relief=lambda c: 0.012 * np.sin(c.u * 150 + c.v * 4))] + stone(m, (0, -0.79, 0.24), (0, -1, 0.05), 0.055)


def dex_helm(m):
    """An open quilted coif under the metal's own small hat."""
    return coif(m.cloth, crown=1.0 if m.shape in ("leaf", "arch") else 0.86) + m.hat(m)


def dex_torso(m):
    """A leather jerkin laced in front, one plate over the heart, a baldric with two pouches."""
    core = [(-0.62, 1.01, 0.56), (-0.2, 1.02, 0.575), (0.3, 1.02, 0.585), (0.62, 1.01, 0.57), (0.80, 0.985, 0.535), (0.845, 0.82, 0.43), (0.85, 0.45, 0.25)]

    def lace(c):
        front = near(heading(c), 0) < 60
        x, z = c.P[..., 0], c.P[..., 2]
        gap = groove(np.abs(x), 0.05, 0.03) * front * (z < 0.66)
        k = (z / 0.17) % 1 - 0.5
        c.cord = front * (np.abs(x) < 0.13) * (z < 0.62) * smooth(0.020, 0.012, np.minimum(np.abs(k * 0.17 - x * 0.5), np.abs(k * 0.17 + x * 0.5)))
        return seams(c) * ~(front & (np.abs(x) < 0.16)) + gap + 0.024 * c.cord
    parts = [limb("Jack", core, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=6, tone=m.leather, relief=lace, layers=lambda c, h: [(c.cord, m.cloth)], rims="")]
    parts += [collar(m.cloth, 0.93), waist(shade(m.leather, 0.85), seams)]
    # the coat's scarf thrown round the neck and down the back
    parts.append(limb("Scarf", [(0.60, 0.80, 0.63), (0.72, 0.92, 0.70), (0.86, 0.86, 0.67), (0.90, 0.66, 0.54)], FULL, 3, us=15, vs=4, tone=m.cloth, rims="", bulge=lambda th, z: -0.10 * np.clip(1.4 - near(th, 0) / 40, 0, 1), relief=lambda c: 0.045 * np.abs(np.sin(c.v * 5 + c.u * 9 + 1.2 * noise(c.x, c.y, 1.2, 3)))))
    parts.append(plate(m, "HeartPlate", [(-0.06, 1.0, 0.62), (0.24, 1.0, 0.635), (0.58, 0.98, 0.615)], 33, 28, n=5, belly=0.05, thick=0.05))
    parts += stone(m, (0.42, -0.70, 0.28), (0.1, -1, 0.05), 0.075)
    path = [(-0.66, 0.60, 0.40), (-0.70, 0.40, 0.84), (-0.66, 0.0, 0.90), (-0.60, -0.50, 0.82), (-0.42, -0.635, 0.50), (0.0, -0.645, 0.02), (0.45, -0.64, -0.36), (0.72, -0.62, -0.56)]
    parts.append(ribbon("Baldric", path, 0.15, shade(m.leather, 0.72), across=(0.7, 0, 0.7), us=12, vs=2, thick=0.03, rims="bt", relief=lambda c: groove(c.eb - 0.02, 0.008, 0.006) + groove(c.et - 0.02, 0.008, 0.006)))
    parts.append(disc("BaldricRing", (-0.30, -0.665, 0.37), (0, -1, 0), 0.095, [(1, 0), (0.9, 0.04), (0.6, 0.04), (0.5, 0.0), (0, 0)], m.rim, max(m.segs, 6)))
    parts.append(plate(m, "BackPlate", [(0.02, 1.0, 0.605), (0.34, 1.0, 0.61), (0.62, 0.98, 0.59)], 180, 26, n=6, belly=0.0, thick=0.035, us=5))
    parts += belt(shade(m.leather, 0.72), m.rim)
    for i, (x, turn) in enumerate(((-0.62, -8), (-0.96, -62))):
        parts += pouch((x, -0.70 + 0.30 * i, -0.72), shade(m.leather, 0.85), m.rim, 0.15, turn)
    return parts


def leather_cap(m, rows, relief=None):
    return limb("LeatherCap", rows, FULL, 3.2, us=15, vs=len(rows), tone=m.leather, rims="b", thick=0.045, low=lambda th: 0.40 * A.window(th, -90, 38, 24), relief=relief or (lambda c: groove(c.eb - 0.045, 0.012, 0.009) + 0.02 * (noise(c.x, c.y, 1.3, 3) - 0.5)))


def dex_pauldron(m, left=False):
    """Right: a leather cap with one stud. Left: the metal's plate, the only heavy piece, under the half cloak."""
    small = [(0.24, 0.64, 0.64), (0.50, 0.65, 0.645), (0.68, 0.54, 0.54), (0.80, 0.28, 0.28), (0.835, 0.004, 0.004)]
    if not left:
        return [sleeve(m), leather_cap(m, small), disc("Stud", (0.66, 0, 0.42), (1, 0, 0.2), 0.10, [(1, -0.02), (0.9, 0.03), (0, 0.06)], m.rim, max(m.segs, 6))]
    rows = [(-0.20, 0.79, 0.77), (0.18, 0.79, 0.78), (0.54, 0.71, 0.71), (0.83, 0.34, 0.34)]
    if m.flat:  # flat facets cut the corners: they need more room over the cap
        rows = [(z, a + 0.05, b + 0.05) for z, a, b in rows]
    return [sleeve(m), leather_cap(m, small), plate(m, "Shoulder", rows, 90, 80, n=3.2, us=11, belly=0.05, thick=0.055)] + (stone(m, (0.88, 0, 0.16), (1, 0, 0.1), 0.09) if m.name == "Adamantine" else sign(m, (0.85 if m.flat else 0.80, 0, 0.22), 90, 0.85))


def dex_bracer(m):
    """The lower arm wound in leather, a small plate on the outside."""
    def wound(c):
        k = (c.y / 0.155 + c.u * 1.0) % 1
        return 0.026 * k + groove(np.minimum(k, 1 - k) * 0.155, 0.010, 0.010)
    wrap = limb("Wrap", [(-0.50, 0.55, 0.55), (0.0, 0.565, 0.565), (0.34, 0.575, 0.575)], FULL, 6, us=BOX, vs=4, tone=m.leather, rims="t", relief=wound)
    return [wrap, A.joint(m.cloth, ELBOW), plate(m, "Guard", [(-0.36, 0.60, 0.60), (0.0, 0.61, 0.61), (0.30, 0.605, 0.605)], 90, 34, n=5, us=5, belly=0.03)]


def dex_glove(m):
    return [S.glove(m.leather), limb("Cuff", [(0.02, 0.585, 0.585), (0.12, 0.60, 0.60), (0.22, 0.60, 0.60)], FULL, 5.5, us=BOX, vs=3, tone=shade(m.leather, 0.72), rims="tb", back=True, thick=0.03, relief=lambda c: groove(c.y - c.height / 2, 0.012, 0.009))]


def dex_greave(m):
    """A soft leather boot folded over below the knee, laced down the front."""
    def laced(c):
        a = near(heading(c), 0) / 57 * 0.6
        k = (c.y / 0.15) % 1 - 0.5
        c.cord = (a < 0.13) * smooth(0.020, 0.012, np.minimum(np.abs(k * 0.15 - a * 0.5), np.abs(k * 0.15 + a * 0.5)))
        return seams(c) * (a > 0.16) + groove(a, 0.035, 0.02) + 0.022 * c.cord
    shaft = limb("Shaft", [(-0.60, 0.56, 0.57), (-0.1, 0.57, 0.585), (0.26, 0.575, 0.585)], FULL, 6, us=BOX, vs=3, tone=m.leather, rims="", relief=laced, layers=lambda c, h: [(c.cord, m.cloth)])
    fold = limb("Fold", [(0.02, 0.655, 0.665), (0.18, 0.645, 0.655), (0.36, 0.60, 0.61)], FULL, 5.5, us=BOX, vs=3, tone=shade(m.leather, 0.78), rims="b", thick=0.04, relief=lambda c: groove(c.eb - 0.04, 0.012, 0.009) + 0.02 * (noise(c.x, c.y, 1.3, 3) - 0.5))
    return [shaft, fold, A.joint(m.cloth, KNEE), plate(m, "Knee", [(0.36, 0.59, 0.62), (0.62, 0.60, 0.645), (0.94, 0.58, 0.60)], 0, 28, "lancet" if m.shape in ("round", "chip", "block") else None, n=4.5, us=5, belly=0.07)]


def dex_boot(m):
    return S.sole(m.leather, lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + groove(np.abs(c.P[..., 1] + 0.42), 0.014, 0.010))


# ===================================================================================== Mystic
def dots(a, z, at):
    """Distance to the nearest of a few round marks (x, z, radius)."""
    return np.min([np.hypot(a - x, z - h) - r for x, h, r in at], axis=0)


def stroke(a, z, x0, z0, x1, z1):
    """Distance to a straight stroke."""
    dx, dz = x1 - x0, z1 - z0
    t = np.clip(((a - x0) * dx + (z - z0) * dz) / (dx * dx + dz * dz), 0, 1)
    return np.hypot(a - x0 - t * dx, z - z0 - t * dz)


def strokes(*lines):
    return lambda a, z: np.min([stroke(a, z, *k) for k in lines], axis=0)


MARKS = {  # the lines cut into each metal's mask, by its plate outline ((distance from the middle, height) in studs)
    "round": lambda a, z: np.where(np.hypot(a - 0.33, z + 0.27) < 0.15, np.abs(A.whorl(a, z, 0.33, -0.27, 0.13, 1.8)), 1.0),
    "ray": strokes((0.20, -0.18, 0.20, -0.42), (0.30, -0.18, 0.30, -0.38), (0.40, -0.18, 0.40, -0.32)),
    "shield": strokes((0.28, -0.16, 0.28, -0.42)),
    "lancet": strokes((0.10, -0.36, 0.30, -0.18), (0.30, -0.18, 0.48, -0.34), (0.10, -0.46, 0.30, -0.28), (0.30, -0.28, 0.48, -0.44)),
    "drop": strokes((0.20, -0.12, 0.20, -0.50), (0.30, -0.12, 0.30, -0.34), (0.40, -0.10, 0.40, -0.44)),
    "leaf": strokes((0.16, -0.40, 0.44, -0.16), (0.24, -0.33, 0.24, -0.22), (0.32, -0.26, 0.33, -0.15), (0.24, -0.33, 0.35, -0.35), (0.32, -0.26, 0.43, -0.28)),
    "block": strokes((0.17, -0.20, 0.42, -0.20), (0.42, -0.20, 0.42, -0.36), (0.42, -0.36, 0.24, -0.36), (0.24, -0.36, 0.24, -0.28), (0.24, -0.28, 0.33, -0.28)),
    "shell": strokes((0.0, -0.36, 0.0, -0.39), (0.12, -0.32, 0.20, -0.52), (0.20, -0.26, 0.32, -0.48), (0.27, -0.20, 0.43, -0.40), (0.33, -0.14, 0.52, -0.30)),
    "arch": lambda a, z: np.abs(np.hypot((a % 0.16) - 0.08, ((z + 0.52) % 0.13) - 0.02) - 0.075) + 1.0 * ((z > -0.14) | (z < -0.40) | (a < 0.10)),
    "chip": strokes((0.14, -0.14, 0.34, -0.30), (0.34, -0.30, 0.24, -0.50), (0.34, -0.30, 0.54, -0.24)),
    "moon": lambda a, z: dots(a, z, ((0.20, -0.22, 0.012), (0.29, -0.25, 0.026), (0.40, -0.24, 0.040))),
}


CREST_IN = dict(Copper=-0.24, Iron=-0.26, ColdIron=-0.22, CrimsonSteel=-0.28, Mithral=-0.10, Adamantine=-0.30, Platinum=-0.26, Obsidian=-0.08)  # tall crests grow out of the back of the hood, not behind it


def arcane_helm(m):
    """A still metal mask in a fall of cloth, a circlet of the metal's own plates, the stone at the brow."""
    cloth = shade(m.cloth, 0.9)
    crown = [(0.06, 0.66, 0.675), (0.36, 0.67, 0.69), (0.62, 0.57, 0.59), (0.80, 0.33, 0.35), (0.86, 0.004, 0.004)]
    parts = [limb("Cap", crown, FULL, 2.6, us=15, vs=5, tone=cloth, rims="b", thick=0.04, relief=lambda c: 0.030 * np.abs(np.sin(c.u * math.pi * 11)) * smooth(0.95, 0.5, c.v)),
             limb("Veil", [(-0.62, 0.80, 0.86), (-0.35, 0.745, 0.785), (0.14, 0.675, 0.695)], (58, 302), 2.6, us=17, vs=4, tone=cloth, rims="blr", back=True, thick=0.035, **hemmed(11, m.rim, 0.045, 0.06))]
    slit = [(0.07, -0.050), (0.28, -0.085), (0.50, -0.030), (0.50, 0.0), (0.28, -0.030), (0.07, -0.022)]

    def mask(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        c.slit = A.sdf(a, z, slit)
        nose = 0.035 * smooth(0.06, 0.0, a) * smooth(-0.40, -0.28, z)
        mark = MARKS["moon" if m.main is N.SI else m.shape](a, z)
        c.ink = smooth(0.013, 0.006, mark) + smooth(0.012, 0.006, np.maximum(np.abs(z + 0.455), a - 0.07))
        return nose + groove(mark, 0.013, 0.014) + ridge(c.slit - 0.018, 0.016, 0.014) - 0.03 * smooth(0.0, -0.01, c.slit) + border(c, 0.034, 0.02, 0.013, "blr")[0]
    face = limb("Mask", [(-0.60, 0.60, 0.65), (-0.36, 0.685, 0.735), (-0.05, 0.71, 0.755), (0.18, 0.70, 0.73)], (-62, 62), 2.5, us=[-62, -46, -28, -10, 0, 10, 28, 46, 62], vs=6, tone=bright(m), relief=mask, rims="btlr", thick=0.055,
                bulge=lambda th, z: 0.07 * np.clip(1 - (near(th, 0) / 50) ** 2, 0, 1), low=lambda th: 0.14 * smooth(10, 62, near(th, 0)), layers=lambda c, h: [(np.maximum(smooth(0.0, -0.01, c.slit), np.clip(c.ink, 0, 1)), A.BLACK)])
    eyes = [ribbon(f"Eye{s}", [(s * 0.09, -0.835, -0.037), (s * 0.28, -0.79, -0.057), (s * 0.47, -0.675, -0.018)][::s], lambda u: 0.026 + 0 * u, GEM_DIM, us=3, vs=2, rims="") for s in (-1, 1)]
    parts += A.visor(face, *eyes)
    parts.append(limb("Circlet", [(0.15, 0.71, 0.73), (0.205, 0.735, 0.755), (0.26, 0.71, 0.73)], FULL, 2.6, us=17, vs=3, tone=m.rim, rims="bt", thick=0.04))
    return parts + ([] if m.name == "Steel" else m.crown(m)) + S.small(BACKS[m.name](m) if m.name in BACKS else [], (0, CREST_IN.get(m.name, 0.0), 0)) + stone(m, (0, -0.79, 0.27), (0, -1, 0.05), 0.08)


def points(m, plan, half=16, shape=None, z=0.20):
    """Upright plates standing round the circlet: plan = [(angle, height)]."""
    return [plate(m, f"Crown{t}", [(z, 0.71, 0.735), (z + tall * 0.5, 0.725, 0.75), (z + tall, 0.65 - 0.3 * max(tall - 0.38, 0), 0.685 - 0.3 * max(tall - 0.38, 0))], t, half, shape, n=2.6, us=5, belly=0.03, thick=0.04, rims="btlr") for t, tall in plan]


def both(*plan):
    return [(s * t, tall) for t, tall in plan for s in ((-1, 1) if t else (1,))]


def crown_copper(m):
    """Three beaten suns."""
    discs = [disc(f"Sun{t}", (0.76 * math.sin(math.radians(t)), -0.77 * math.cos(math.radians(t)), 0.42), (math.sin(math.radians(t)), -math.cos(math.radians(t)), 0.12), 0.20 if t else 0.26, [(1, -0.03), (0.96, 0.035), (0.55, 0.05), (0, 0.075)], m.main, 14, relief=lambda c: A.beaten(c, 8) + ridge(np.abs(c.eb - 0.05), 0.016, 0.013)) for t in (0, -52, 52)]
    return discs + points(m, both((104, 0.24), (150, 0.24)))


def crown_iron(m):
    """A nailed ring with square teeth."""
    return points(m, [(0, 0.40)] + both((36, 0.24), (72, 0.24), (108, 0.24), (144, 0.24)), 12, "block")


def crown_steel(m):
    return points(m, both((0, 0.46), (34, 0.36), (66, 0.27)), 16, "beam")


def crown_cold(m):
    """Splinters of ice, tall in front, falling to the sides, on a ring of fleece."""
    return points(m, both((0, 0.58), (24, 0.44), (48, 0.34), (74, 0.26), (102, 0.20)), 11, "lancet", 0.18) + [I.fleece("Fur", [(0.10, 0.70, 0.72), (0.165, 0.76, 0.78), (0.23, 0.71, 0.73)], (24, 336), n=2.6)]


def crown_crimson(m):
    """One great drop over the brow, and runs down past the temples."""
    hang = [plate(m, f"Run{t}", [(-0.36 + 0.12 * (abs(t) > 70), 0.745, 0.785), (-0.05, 0.735, 0.765), (0.24, 0.71, 0.735)], t, 9, "drop", n=2.6, us=5, belly=0.05, thick=0.045) for t in (-86, -68, 68, 86)]
    return points(m, [(0, 0.52)] + both((40, 0.24)), 19, "drop", 0.17) + hang


def crown_mithral(m):
    """Two branches of leaves sweeping back from the brow."""
    return leaves(m, (-150, -122, -94), 0.30) + leaves(m, (150, 122, 94), 0.30) + leaves(m, (-66, 66), 0.38) + leaves(m, (-37, 37), 0.44) + leaves(m, (0,), 0.52)


def crown_adamant(m):
    """Battlements."""
    return points(m, both((0, 0.40), (45, 0.30), (90, 0.30), (135, 0.30)) + [(180, 0.30)], 15, "block")


def halo(m, tone, radius=0.98, rays=32, at=(0, 0.50, 0.46)):
    """A sun standing behind the head."""
    beam = lambda deg: 1 - 0.24 * (np.round(deg / (360 / rays)).astype(int) % 2)
    fan = lambda c: 0.022 * np.cos(c.u * math.pi * rays) * smooth(0.46, 0.38, c.v) - groove(np.abs(c.v - 0.42), 0.02, 0.0) + ridge(np.abs(c.v - 0.45), 0.02, 0.022) + ridge(np.abs(c.v - 0.56), 0.014, 0.014)
    wheel = [(1, 0.0), (0.98, 0.02), (0.78, 0.03), (0.60, 0.04), (0, 0.04)]
    return [disc(f"Halo{f}", (at[0], at[1] + 0.012 * f, at[2]), (0, f, 0), radius, wheel, tone, rays, edge=beam, rims="b", thick=0.02, relief=lambda c: fan(c) + border(c, 0.036, 0.018, 0.012, "b")[0]) for f in (-1, 1)]


def crown_gold(m):
    return halo(m, N.GO) + points(m, both((0, 0.34), (32, 0.26)), 14, "beam")


def crown_silver(m):
    """The moon behind the head, horns up, and its small sister on the brow."""
    great = [crescent(f"GreatMoon{f}", m.main, 0.74, 96, 0.17, (0, 0.52 + 0.02 * f, 0.74), (0, f, 0), relief=lambda c: border(c, 0.034, 0.018, 0.012, "bt")[0]) for f in (-1, 1)]
    return great + [crescent("Moon", m.main, 0.20, 110, 0.065, (0, -0.80, 0.44), (0, -1, 0.12))]


def crown_platinum(m):
    """A closed crown of arches."""
    return hoops(m, 0.98) + points(m, both((0, 0.40), (45, 0.30), (90, 0.30), (135, 0.30)) + [(180, 0.30)], 14, "arch") + [disc("Orb", (0, 0, 0.96), (0, 0, 1), 0.12, [(1, -0.04), (0.98, 0.05), (0.6, 0.13), (0, 0.16)], m.rim, 8, up=(0, 1, 0))]


def crown_obsidian(m):
    """Broken glass swept back from the brow, tied on with cord."""
    flakes = [plate(m, f"Shard{t}", [(0.16, 0.72, 0.75), (0.46, 0.76 + 0.02 * i, 0.79 + 0.02 * i), (0.60 + 0.10 * i, 0.60 - 0.05 * i, 0.62)], t, 21, "kite", n=2.6, us=5, belly=0.05, thick=0.06, rims="btlr") for i, t in ((3, 0), (2, -38), (2, 38), (1, -78), (1, 78), (0, -118), (0, 118))]
    return flakes


HATS = dict(Copper=(hat_copper, crown_copper), Iron=(hat_iron, crown_iron), Steel=(hat_steel, crown_steel), ColdIron=(hat_cold, crown_cold), CrimsonSteel=(hat_crimson, crown_crimson), Mithral=(hat_mithral, crown_mithral),
            Adamantine=(hat_adamant, crown_adamant), Silver=(hat_silver, crown_silver), Gold=(hat_gold, crown_gold), Platinum=(hat_platinum, crown_platinum), Obsidian=(hat_obsidian, crown_obsidian))
for _metal, (_hat, _crown) in HATS.items():
    SMITHS[_metal].hat, SMITHS[_metal].crown, SMITHS[_metal].name = _hat, _crown, _metal


def edge_of(c):
    return border(c, 0.030, 0.018, 0.012)[0]


def bar(name, a, b, half, tone, y=0.0, depth=0.05, **kw):
    """A straight flat bar in the plane of the sign from a to b (x, z)."""
    a, b = np.array(a, float), np.array(b, float)
    across = np.array([b[1] - a[1], a[0] - b[0]]) / np.hypot(*(b - a))
    return ribbon(name, [(a[0], y - depth, a[1]), ((a[0] + b[0]) / 2, y - depth, (a[1] + b[1]) / 2), (b[0], y - depth, b[1])], 2 * half, tone, across=(across[0], 0, across[1]), us=3, vs=3, bow=0.012, thick=0.05, rims="btlr", back=True, relief=lambda c: border(c, 0.022, 0.014, 0.010)[0], **kw)


def ray(name, at, tip, width, tone, y=0.0, **kw):
    return shard(name, (at[0], y - 0.02, at[1]), (tip[0], y - 0.03, tip[1]), width, tone, (0, -1, 0), thick=0.06, us=3, rims="btlr", back=True, **kw)


def around(count, first=0.0):
    return [(math.sin(math.radians(first + 360 * i / count)), math.cos(math.radians(first + 360 * i / count))) for i in range(count)]


def spiral(name, at, r, turns, tone, thick, side=1, start=0.0, us=24):
    """Drawn wire coiled in the plane of the sign, from its middle out."""
    path = []
    for i in range(us):
        k = i / (us - 1)
        a, d = math.radians(start) + side * turns * 2 * math.pi * k, r * (0.10 + 0.90 * k)
        path.append((at[0] + math.sin(a) * d, at[1], at[2] + math.cos(a) * d))
    return roll(name, path, lambda u: thick * (1.15 - 0.35 * u), tone, us=us, sides=6)


def sign_copper(m):
    """Three coils of drawn wire."""
    t = bright(m)
    return [spiral(f"Coil{i}", (x * 0.17, -0.05, z * 0.17), 0.165, 1.9, t, 0.034, 1, 180 + 120 * i, 20) for i, (x, z) in enumerate(around(3))]


def sign_iron(m):
    """Two bars crossed and nailed."""
    t = bright(m)
    bars = [bar("BarA", (-0.24, -0.24), (0.24, 0.24), 0.060, t), bar("BarB", (-0.24, 0.24), (0.24, -0.24), 0.060, t, -0.035)]
    return bars + [disc(f"SignNail{i}", (x * 0.21, -0.09, z * 0.21), (0, -1, 0), 0.048, [(1, -0.02), (0.9, 0.025), (0, 0.045)], m.rim, 4) for i, (x, z) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1)))]


def sign_steel(m):
    """A shield quartered by a ridge."""
    return [panel("Shield", (0, 0, 0), [(-0.36, 0.015, 0.0), (-0.20, 0.17, -0.02), (0.04, 0.27, -0.03), (0.27, 0.28, -0.02)], bright(m), us=5, bow=0.03, keel=0.05, thick=0.05, rims="btlr", back=True, relief=edge_of, layers=lambda c, h: [(smooth(0.034, 0.028, c.e), m.rim)])]


def sign_cold(m):
    """A star of ice: six splinters."""
    return [ray(f"Ice{i}", (x * 0.07, z * 0.07), (x * (0.36 if i % 3 == 0 else 0.29), z * (0.36 if i % 3 == 0 else 0.29)), 0.115, bright(m)) for i, (x, z) in enumerate(around(6))]


def sign_crimson(m):
    """Steel folded on itself: three nested chevrons."""
    out = []
    for i, (z, w) in enumerate(((-0.12, 0.30), (0.03, 0.26), (0.18, 0.20))):
        out += [bar(f"Fold{i}{s}", (s * w, z - 0.16), (s * -0.012, z + 0.10), 0.042, bright(m), -0.012 * i - 0.006 * (s > 0)) for s in (-1, 1)]
    return out


def sign_mithral(m):
    """A spray of five leaves on one stem."""
    t = bright(m)
    fan = [ray(f"Leaf{i}", (0, -0.14), (math.sin(math.radians(a)) * d, -0.14 + math.cos(math.radians(a)) * d), 0.17, t, belly=0.45, relief=lambda c: 0.012 * np.abs(np.sin((c.v * 6 + np.abs(c.u - 0.5) * 4) * math.pi))) for i, (a, d) in enumerate(((-96, 0.27), (96, 0.27), (-48, 0.36), (48, 0.36), (0, 0.46)))]
    return fan + [roll("Stem", [(0, -0.04, -0.12), (0.02, -0.05, -0.24), (-0.02, -0.03, -0.36)], 0.028, t, us=6, sides=6)]


def sign_adamant(m):
    """A square within a square: the maze with one way in."""
    t = bright(m)
    ways = [((-0.28, 0.28), (0.28, 0.28)), ((0.28, 0.28), (0.28, -0.28)), ((0.28, -0.28), (-0.12, -0.28)), ((-0.28, 0.28), (-0.28, -0.28))]
    return [bar(f"Way{i}", a, b, 0.048, t, -0.004 * i) for i, (a, b) in enumerate(ways)] + [bar("Within", (-0.12, -0.28), (-0.12, 0.0), 0.040, t, -0.02), panel("Heart", (0, 0, 0), [(-0.13, 0.13, 0.0), (0.13, 0.13, 0.0)], t, us=3, bow=0.0, thick=0.05, rims="btlr", back=True, relief=edge_of)]


def sign_silver(m):
    """The moon, horns up."""
    return [crescent("SignMoon", bright(m), 0.235, 100, 0.085, (0, -0.02, 0.02), (0, -1, 0), relief=lambda c: border(c, 0.026, 0.014, 0.010, "bt")[0])]


def sign_gold(m):
    """The sun: long and short rays."""
    return [ray(f"Beam{i}", (x * 0.10, z * 0.10), (x * (0.27 + 0.10 * (i % 2 == 0)), z * (0.27 + 0.10 * (i % 2 == 0))), 0.10, bright(m)) for i, (x, z) in enumerate(around(12))]


def arches(name, at, spans, tone, thick, foot):
    """Round arches on straight posts, one within the other, in the plane facing front."""
    out = []
    for i, (w, top) in enumerate(spans):
        turn = [(math.cos(a) * w, top - w + math.sin(a) * w) for a in np.linspace(0, math.pi, 9)]
        path = [(w, foot)] + turn + [(-w, foot)]
        out.append(roll(f"{name}{i}", [(at[0] + x, at[1], at[2] + z) for x, z in path], thick, tone, us=17, sides=6))
    return out


def sign_platinum(m):
    """A window of nested arches."""
    t = bright(m)
    return arches("SignArch", (0, -0.03, 0), ((0.28, 0.34), (0.185, 0.235)), t, 0.030, -0.26) + [bar("Sill", (-0.33, -0.28), (0.33, -0.28), 0.040, t)]


def sign_obsidian(m):
    """Four flakes struck from one core."""
    plan = (((-0.02, 0.03), (-0.13, 0.40), 0.24), ((0.04, 0.02), (0.30, 0.19), 0.22), ((0.02, -0.03), (0.12, -0.38), 0.24), ((-0.04, -0.01), (-0.32, -0.16), 0.22))
    return [ray(f"Flake{i}", a, b, w, m.main, -0.01 * i, relief=m.skin["relief"], layers=m.skin["layers"]) for i, (a, b, w) in enumerate(plan)]


SIGNS = dict(Copper=sign_copper, Iron=sign_iron, Steel=sign_steel, ColdIron=sign_cold, CrimsonSteel=sign_crimson, Mithral=sign_mithral, Adamantine=sign_adamant, Silver=sign_silver, Gold=sign_gold, Platinum=sign_platinum, Obsidian=sign_obsidian)


def sign(m, at, turn=0.0, size=1.0):
    """The metal's own sign, set at a place on the armour."""
    made = SIGNS[m.name](m)
    for p in made:
        p.moves.append(lambda q: q * np.array([size, 1.0, size]))
    return S.small(made, at, turn)


# --------------------------------------------------------------------------------- what stands behind a Mystic head
def back_copper(m):
    """Two great coils of drawn copper rising from the temples."""
    out = []
    for s in (-1, 1):
        out += [spiral(f"Volute{s}", (s * 0.62, 0.52, 0.98), 0.34, 2.1, m.main, 0.062, s, 0, 34), roll(f"Stalk{s}", [(s * 0.62 + s * math.sin(2.1 * 2 * math.pi) * 0.34, 0.52, 0.98 + math.cos(2.1 * 2 * math.pi) * 0.34), (s * 0.99, 0.54, 0.94), (s * 0.90, 0.56, 0.62), (s * 0.68, 0.56, 0.36), (s * 0.60, 0.50, 0.16)], 0.056, m.main, us=12, sides=6)]
    return out


def back_iron(m):
    """A raised gate: square bars through two nailed bands."""
    out = [bar(f"Pale{i}", (x, 0.06), (x, top), 0.085, m.main, 0.82, 0.05) for i, (x, top) in enumerate(((-0.60, 1.08), (-0.30, 1.26), (0.0, 1.40), (0.30, 1.26), (0.60, 1.08)))]
    out += [bar(f"Rail{i}", (-0.76, z), (0.76, z), 0.095, m.rim, 0.75) for i, z in enumerate((0.42, 0.90))]
    return out + [disc(f"GateNail{i}{k}", (x, 0.67, z), (0, -1, 0), 0.062, [(1, -0.02), (0.9, 0.025), (0, 0.045)], m.rim, 4) for i, z in enumerate((0.42, 0.90)) for k, x in enumerate((-0.60, -0.30, 0.0, 0.30, 0.60))]


def back_steel(m):
    """A mitre: two tall fluted leaves of steel, before and behind."""
    return [plate(m, f"Mitre{t}", [(0.18, 0.72, 0.745), (0.72, 0.74, 0.70), (1.42, 0.50, 0.22)], t, 72, "mitre", n=2.6, us=11, belly=0.0, thick=0.05, rims="btlr", back=True) for t in (0, 180)]


def back_cold(m):
    """Six forge nails, cold-hammered square, driven up through the back of the hood."""
    out = []
    for i, (x, z) in enumerate(((-0.70, 1.02), (-0.42, 1.36), (-0.14, 1.62), (0.14, 1.50), (0.42, 1.22), (0.70, 0.92))):
        spine = [(x * 0.86, 0.80, 0.10), (x * 0.95, 0.80, 0.10 + (z - 0.10) * 0.62), (x, 0.80, z)]
        out.append(I.cut(roll(f"Nail{i}", spine, lambda u: 0.105 * np.clip((1 - u) / 0.42, 0.04, 1), m.main, us=[0, 0.3, 0.58, 0.8, 1], sides=4, relief=lambda c: I.filed(c, 5, 30))))
    return out


def back_crimson(m):
    """The folded blade's own roof: three tall chevrons, one within the other."""
    out = []
    for i, (w, top) in enumerate(((0.92, 1.52), (0.74, 1.22), (0.56, 0.92))):
        out += [bar(f"Gable{i}{s}", (s * w, 0.22 - 0.02 * i), (s * -0.03, top), 0.075, m.main, 0.86 - 0.05 * i - 0.008 * (s > 0)) for s in (-1, 1)]
    return out


def back_mithral(m):
    """A young crown of leaves standing up behind the head like the top of a tree."""
    fan = [shard(f"Tree{i}", (0.16 * x, 0.62 + 0.03 * (i % 2), 0.30), (x, 0.80 + 0.04 * (i % 2), z), w, m.main, (0, -1, 0), thick=0.05, belly=0.55, us=5, vs=(0, 0.25, 0.5, 0.75, 1), rims="btlr", back=True, relief=lambda c: C.vein(c)) for i, (x, z, w) in enumerate(((-0.98, 0.62, 0.30), (0.98, 0.62, 0.30), (-0.80, 1.02, 0.34), (0.80, 1.02, 0.34), (-0.44, 1.32, 0.36), (0.44, 1.32, 0.36), (0.0, 1.50, 0.40)))]
    return fan


def back_adamant(m):
    """A watchtower of dressed blocks: two courses, a jutting ledge and three merlons."""
    block = lambda name, x, w, a, b, y: I.cut(panel(name, (x, y, 0), [(a, w, 0.0), ((a + b) / 2, w, 0.0), (b, w, 0.0)], m.main, us=3, bow=0.0, thick=0.16, rims="btlr", back=True, relief=lambda c: C.ground(c, 0.06, 0.028)))
    out = [block(f"Course{s}{i}", s * (0.24 if i % 2 else 0.31), 0.24 if i % 2 else 0.17, 0.12 + 0.30 * i, 0.42 + 0.30 * i, 0.86) for i in range(3) for s in (-1, 1)] + [block(f"Middle{i}", 0, 0.14, 0.12 + 0.60 * i, 0.42 + 0.60 * i, 0.86) for i in range(2)]
    out += [block("Ledge", 0, 0.62, 1.02, 1.20, 0.82)] + [block(f"Merlon{x}", 0.46 * x, 0.15, 1.20, 1.46, 0.84) for x in (-1, 0, 1)]
    return out + [bar("Key", (0, 0.50), (0, 0.98), 0.040, m.rim, 0.76)]


def back_platinum(m):
    """A tall window: two arches on posts, slender spindles between."""
    out = arches("Window", (0, 0.76, 0), ((0.86, 1.48), (0.62, 1.24)), m.rim, 0.062, 0.12) + [bar("WindowSill", (-0.96, 0.14), (0.96, 0.14), 0.070, m.rim, 0.80)]
    for i, a in enumerate((20, 55, 90, 125, 160)):
        c, z = math.cos(math.radians(a)), math.sin(math.radians(a))
        out.append(roll(f"Spoke{i}", [(c * 0.62, 0.76, 0.62 + z * 0.62), (c * 0.86, 0.76, 0.62 + z * 0.86)], 0.030, m.main, us=2, sides=6))
        out.append(disc(f"Pearl{i}", (c * 0.74, 0.735, 0.62 + z * 0.74), (0, -1, 0), 0.055, [(1, 0.0), (0.7, 0.04), (0, 0.055)], m.main, 8))
    return out


def back_obsidian(m):
    """One broken wall of glass, high on the left and falling to the right."""
    return [shard(f"Wall{i}", (x * 0.6, 0.60, 0.10), (x, 0.84 + 0.06 * (i % 2), z), w, m.main, (0.08 * (i % 3 - 1), -1, 0), thick=0.10, belly=0.40, us=3, vs=(0, 0.25, 0.55, 1), rims="btlr", back=True, relief=m.skin["relief"], layers=m.skin["layers"]) for i, (x, z, w) in enumerate(((1.02, 0.98, 0.40), (0.74, 1.50, 0.46), (0.26, 1.28, 0.44), (-0.22, 1.02, 0.42), (-0.64, 0.80, 0.38), (-0.98, 0.50, 0.32)))]


BACKS = dict(Copper=back_copper, Iron=back_iron, Steel=back_steel, ColdIron=back_cold, CrimsonSteel=back_crimson, Mithral=back_mithral, Adamantine=back_adamant, Platinum=back_platinum, Obsidian=back_obsidian)  # Silver's horns and Gold's sun are their crowns


def arcane_torso(m):
    """A robe under a mantle, two bands of small plates down the front and one great stone over the heart."""
    robe, deep = shade(m.cloth, 0.9), shade(m.cloth, 0.68)
    core = [(-0.64, 1.0, 0.55), (-0.2, 1.01, 0.56), (0.3, 1.01, 0.565), (0.62, 1.005, 0.55), (0.80, 0.985, 0.52), (0.845, 0.82, 0.42), (0.85, 0.45, 0.25)]
    parts = [limb("Jack", core, FULL, 7, us=[-180, -149, -118, -90, -62, -31, 0, 31, 62, 90, 118, 149, 180], vs=6, tone=robe, relief=folds(18, 0.04), rims=""), collar(deep, 0.91), waist(robe, folds(18, 0.04))]
    parts.append(limb("Mantle", [(0.34, 1.035, 0.66), (0.56, 1.03, 0.655), (0.78, 0.99, 0.60), (0.87, 0.74, 0.50)], FULL, 5, us=[-180, -149, -118, -90, -62, -40, -20, 0, 20, 40, 62, 90, 118, 149, 180], vs=4, tone=deep, rims="b", thick=0.045,
                      low=lambda th: -0.22 * np.clip(1 - near(th, 0) / 40, 0, 1), bulge=lambda th, z: -0.05 * A.window(th, 180, 42, 18), **hemmed(15, m.rim, 0.03, 0.055)))
    for s in (-1, 1):  # the stole: a hanging band with three plates
        parts.append(panel(f"Stole{s}", (s * 0.34, -0.66, 0), [(-1.18, 0.150, -0.14), (-0.70, 0.150, -0.035), (-0.10, 0.145, 0.0), (0.40, 0.135, 0.02)], deep, us=5, bow=0.02, back=True, thick=0.03, relief=lambda c: border(c, 0.034, 0.02, 0.012)[0], layers=lambda c, h: [(smooth(0.030, 0.024, c.e), m.rim)]))
        for i, z in enumerate((-0.98, -0.62, -0.26)):
            y = -0.66 + float(np.interp(z, [-1.18, -0.70, -0.10], [-0.14, -0.035, 0.0]))
            parts.append(disc(f"Seal{s}{i}", (s * 0.34, y - 0.02, z), (0, -1, 0), 0.105, [(1, -0.01), (0.94, 0.03), (0.6, 0.035), (0, 0.05)], bright(m), max(m.segs, 5), relief=lambda c: groove(np.abs(c.y - c.height * 0.45), 0.012, 0.009)))
    # the metal's own sign, the great stone in its middle
    parts += sign(m, (0, -0.70, 0.18), 0.0, 1.15)
    parts += stone(m, (0, -0.775, 0.18), (0, -1, 0), 0.105, 1.1)
    parts.append(limb("Girdle", [(-0.74, 1.0, 0.60), (-0.60, 1.02, 0.63), (-0.46, 1.0, 0.60)], FULL, 5, us=13, vs=3, tone=deep, rims="", relief=lambda c: 0.026 * np.abs(np.sin(c.v * math.pi * 3 + 0.5 * noise(c.x, c.y, 1.0, 3)))))
    parts.append(plate(m, "GirdlePlate", [(-0.82, 1.0, 0.66), (-0.60, 1.0, 0.68), (-0.40, 1.0, 0.65)], 0, 15, n=5, us=5, belly=0.02, thick=0.045))
    for s in (-1, 1):
        parts += [disc(f"Clasp{s}", (s * 0.74, -0.62, 0.66), (s * 0.15, -1, 0.15), 0.115, [(1, -0.03), (0.95, 0.035), (0, 0.07)], m.rim, max(m.segs, 6))]
    import armour_regalia  # it builds on this module, so it is only read here
    return parts + armour_regalia.cape_seat(m.hues[3])


def arcane_pauldron(m):
    """Two falls of cloth from the shoulder and one plate lying on them."""
    robe, deep = shade(m.cloth, 0.9), shade(m.cloth, 0.68)
    inner = lambda th: 0.34 * A.window(th, -90, 38, 24)
    parts = [limb("Fall", [(-0.40, 0.74, 0.72), (-0.05, 0.69, 0.68), (0.34, 0.655, 0.65), (0.60, 0.56, 0.56)], FULL, 3.6, us=17, vs=4, tone=robe, rims="b", back=True, thick=0.04, low=lambda th: 0.24 * A.window(th, -90, 50, 30), **hemmed(13, m.rim, 0.05, 0.05)),
             limb("Mantle", [(0.14, 0.735, 0.72), (0.42, 0.71, 0.70), (0.66, 0.57, 0.57), (0.81, 0.28, 0.28), (0.845, 0.004, 0.004)], FULL, 3.4, us=17, vs=5, tone=deep, rims="b", back=True, thick=0.045, low=inner, **hemmed(11, m.rim, 0.04, 0.05)),
             limb("Sleeve", [(-0.62, 0.60, 0.60), (-0.2, 0.575, 0.575), (0.10, 0.555, 0.555)], FULL, 5, us=BOX, vs=3, tone=robe, rims="b", relief=folds(12, 0.04))]
    parts.append(plate(m, "Shoulder", [(0.24, 0.78, 0.76), (0.50, 0.75, 0.74), (0.86, 0.36, 0.36)], 90, 44, n=3.2, us=7, belly=0.05, thick=0.05))
    return parts + stone(m, (0.80, 0, 0.42), (1, 0, 0.25), 0.075)


def arcane_bracer(m):
    """A bell sleeve over a close cuff of the metal."""
    robe, deep = shade(m.cloth, 0.9), shade(m.cloth, 0.68)
    bell = limb("Bell", [(-0.42, 0.80, 0.80), (-0.10, 0.70, 0.70), (0.24, 0.62, 0.62), (0.46, 0.58, 0.58)], FULL, 4, us=BOX, vs=4, tone=robe, rims="b", back=True, thick=0.04, low=lambda th: -0.10 * np.clip(1 - near(th, 180) / 70, 0, 1), **hemmed(13, m.rim, 0.05, 0.06))
    under = limb("Under", [(-0.52, 0.55, 0.55), (-0.05, 0.555, 0.555)], FULL, 6, us=BOX, vs=2, tone=deep, rims="", relief=folds(10, 0.02))
    return [bell, under, A.joint(robe, ELBOW), limb("Cuff", [(-0.50, 0.58, 0.58), (-0.42, 0.60, 0.60), (-0.32, 0.58, 0.58)], FULL, 5.5, us=BOX, vs=3, tone=m.rim, rims="bt", thick=0.035)]


def arcane_glove(m):
    return [S.glove(shade(m.leather, 0.7)), plate(m, "Back", [(-0.17, 0.585, 0.585), (0.0, 0.595, 0.595), (0.14, 0.595, 0.595)], 90, 26, belly=0.02, thick=0.03, us=5)] + stone(m, (0.635, 0, -0.01), (1, 0, 0), 0.05)


def arcane_cuisse(m):
    robe = shade(m.cloth, 0.68)
    return [limb("Quilt", [(-0.58, 0.525, 0.525), (-0.40, 0.55, 0.55), (0.10, 0.55, 0.55), (0.50, 0.53, 0.53)], FULL, 6, us=BOX, vs=4, tone=robe, relief=folds(12, 0.03), rims="")]


def arcane_greave(m):
    """Cloth wound close to the leg under one long plate."""
    robe = shade(m.cloth, 0.68)

    def wound(c):
        k = (c.y / 0.17 + c.u) % 1
        return 0.024 * k + groove(np.minimum(k, 1 - k) * 0.17, 0.010, 0.010)
    return [limb("Wrap", [(-0.60, 0.56, 0.57), (-0.1, 0.57, 0.58), (0.42, 0.565, 0.575)], FULL, 6, us=BOX, vs=4, tone=robe, rims="", relief=wound), A.joint(robe, KNEE),
            plate(m, "Shin", [(-0.46, 0.59, 0.61), (0.10, 0.60, 0.63), (0.66, 0.59, 0.62)], 0, 26, "lancet" if m.shape in ("round", "chip") else None, n=4.5, us=5, belly=0.06)]


def arcane_boot(m):
    return S.sole(shade(m.leather, 0.7), lambda c: groove(c.P[..., 2] + 0.075, 0.016, 0.012) + 0.012 * np.sin(c.P[..., 1] * 26) * (c.P[..., 1] < 0.1))


# =====================================================================================
# The Light sets' leather, dyed to go with each metal.
HIDES = dict(Copper="#5E3A26", Iron="#3E3532", Steel="#4A4440", ColdIron="#5C666E", CrimsonSteel="#332628", Mithral="#3E4A34", Adamantine="#443E38", Silver="#282C42", Gold="#A88C5E", Platinum="#3C2A44", Obsidian="#28262C")


def hide_of(name):
    dye = shade(replace(A.TAN, base=HIDES[name], light=HIDES[name], dark=HIDES[name]), 1.0)
    return replace(dye, light=shade(dye, 1.55).light, dark=shade(dye, 0.40).dark)


PATTERNS = {
    "Med": dict(Helm=med_helm, Torso=med_torso, Pauldron=med_pauldron, Bracer=med_bracer, Glove=med_glove, Cuisse=pants, Greave=med_greave, Boot=med_boot),
    "Dex": dict(Helm=dex_helm, Torso=dex_torso, Pauldron=dex_pauldron, PauldronL=lambda m: dex_pauldron(m, True), Bracer=dex_bracer, Glove=dex_glove, Cuisse=pants, Greave=dex_greave, Boot=dex_boot),
    "Arcane": dict(Helm=arcane_helm, Torso=arcane_torso, Pauldron=arcane_pauldron, Bracer=arcane_bracer, Glove=arcane_glove, Cuisse=arcane_cuisse, Greave=arcane_greave, Boot=arcane_boot),
}
BUILDERS = {metal + cut: {piece: (lambda b=build, m=replace(smith, leather=hide_of(metal)) if cut == "Dex" else smith: b(m)) for piece, build in pattern.items()} for metal, smith in SMITHS.items() for cut, pattern in PATTERNS.items()}
DRAPES = {}
for _metal, _smith in SMITHS.items():
    _skirt, _cloak, _long, _cape = _smith.hues
    DRAPES[_metal + "Med"] = [("ArmingSkirt", _skirt)]
    DRAPES[_metal + "Dex"] = [("ArmingSkirt", _skirt), ("ArmCloak", _cloak)]
    DRAPES[_metal + "Arcane"] = [("ArmingSkirtLong", _long), ("FoldedCape", _cape)]
HINGES = {_metal + "ArcaneHelm": A.hinge(0.14) for _metal in SMITHS}
_T = S.tables(BUILDERS, DRAPES)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
