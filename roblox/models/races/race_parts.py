"""The race parts: which shapes each people has and how they are drawn.

Purpose: the meshes that make a people recognisable from its outline. Dependencies: race_shape.py.
API: SHAPES {name: function() -> Part}, PEOPLES {people: [(slot, anchor, [shape, ...])]}, DEFAULTS, OPTIONAL, NAMES, NOT_EXPORTED.
Lore (the sourcebook, Book VIII): a tiefling's mark takes the shape of the feeling the parasite fed on, so each
horn shape is one feeling; the wolves of Beleth carry the change in ears, ruff and tail; an Aesir's body is a
record of worthy foes, built in with dwarven parts.
"""
from __future__ import annotations

import math

import numpy as np

import race_shape as S
from race_shape import Part


# --- Tiefling ------------------------------------------------------------------------------------
def horns_ram():
    """Grief: heavy horns that rise from the temples, curl back outside the hair and hang beside the ears."""
    p, pts = Part(), [(.31, -.33, .36)]
    for k in range(10):  # an open spiral beside the head: over the top, down the back, forward and out at the tip
        a = math.radians(50 + k * 23)
        r = .55 - k * .008
        pts.append((.50 + .42 * S.smooth(0, 6, k) + .30 * S.smooth(5, 9, k), .13 - math.cos(a) * r, .33 + math.sin(a) * r))
    S.horn(p, pts, .190, .014, ridges=18, depth=.17, sides=9, ref=(1, 0, 0), flat=.86, keel=.12, fade=.9, taper=1.0)
    return p.both()


def horns_swept():
    """Longing: slender horns that sweep back over the hair and lift at the tips."""
    p = Part()
    S.horn(p, [(.29, -.40, .40), (.36, -.44, .66), (.45, -.26, .92), (.53, .14, 1.06), (.58, .54, 1.08), (.56, .84, 1.26)], .140, .010, ridges=14, depth=.14, flat=.8, keel=.2, fade=.74, taper=.95)
    return p.both()


def horns_bull():
    """Rage: thick horns that drive out from the brow and turn up."""
    p = Part()
    S.horn(p, [(.36, -.28, .38), (.66, -.36, .52), (.96, -.44, .62), (1.13, -.52, .86), (1.10, -.56, 1.16)], .190, .012, ridges=9, depth=.13, flat=.92, keel=.1, fade=.58, taper=1.0, dark_tip=.35)
    return p.both()


def horns_crown():
    """Pride: tall horns with a row of small ones behind them, worn like a crown."""
    p = Part()
    S.horn(p, [(.21, -.42, .42), (.26, -.48, .74), (.34, -.42, 1.06), (.33, -.26, 1.36)], .118, .010, ridges=11, depth=.13, keel=.2, fade=.68)
    for (x, y, z), (dx, dy), h, r in (((.44, -.28, .42), (.24, -.02), .66, .118), ((.58, .02, .38), (.30, .08), .46, .100)):
        S.horn(p, [(x, y, z), (x + dx * .55, y + dy * .3, z + h * .45), (x + dx * .8, y + dy, z + h)], r, .010, ridges=5, depth=.13, sides=8, fade=.6, taper=.9)
    return p.both()


def ears_point():
    p = Part()
    S.ear(p, [(.55, -.02, -.03), (.70, .02, .05), (.86, .10, .19)], [(0, .115), (.25, .135), (.6, .085), (1, .012)], (.35, -1, 0))
    return p.both()


def tail_spade(pts=((0, -.06, .02), (.10, .30, -.22), (.42, .58, -.80), (.86, .62, -1.22), (1.22, .50, -1.10), (1.40, .42, -.72))):
    """A whip of a tail, low ridges along its back, ending in a ribbed spade."""
    p = Part()
    S.horn(p, pts, .105, .036, ridges=15, depth=.10, sides=8, ref=(0, 1, 0), flat=1, keel=.25, fade=.95, channel="skin", shade=(.8, .95, .9), taper=.8)
    line = S.spline(pts, 40)
    d = S.unit(line[-1] - line[-4])
    side = S.unit(np.cross(d, [0, 1, 0]))
    up = np.cross(side, d)
    keys = [(-.02, .03), (.05, .10), (.09, .20), (.13, .19), (.24, .13), (.36, .06), (.46, .012)]
    rings, cols = [], []
    for q, w in keys:
        back = -.07 if .06 < q < .11 else 0
        c = line[-1] + d * q
        rings.append([c + side * w + d * back, c + side * w * .5 + up * .022, c + up * .046, c - side * w * .5 + up * .022, c - side * w + d * back, c - side * w * .5 - up * .022, c - up * .046, c + side * w * .5 - up * .022])
        cols.append([.9, .62, .95, .62, .9, .62, .95, .62])
    p.loops("skin", rings, cols, tip=line[-1] + d * .5)
    return p


# --- Werewolf ------------------------------------------------------------------------------------
def mane():
    """Fur that grows out of the cheeks, the jaw and the nape: broad soft locks close to the neck, dark below, light on top."""
    p = Part()
    place = lambda a, r, z: np.array([math.sin(math.radians(a)) * r, -math.cos(math.radians(a)) * r, z])
    # (angle, distance out, height) at the root, the middle and the tip; 0 is the front, 90 the side
    under = [((44, .50, -.34), (46, .69, -.52), (42, .78, -.72)), ((80, .52, -.24), (84, .74, -.44), (84, .98, -.62)),
             ((122, .52, -.24), (126, .76, -.46), (128, .98, -.70)), ((164, .51, -.24), (166, .74, -.54), (170, .82, -1.00))]
    over = [((68, .57, .12), (70, .76, -.12), (62, 1.00, -.34)), ((58, .55, -.16), (60, .76, -.38), (52, .94, -.66)),
            ((100, .56, .0), (102, .78, -.22), (102, 1.08, -.44)), ((143, .56, -.02), (145, .80, -.30), (148, .98, -.70))]
    for locks, width, thick, shade in ((under, .24, .11, (.40, .56, .70)), (over, .22, .12, (.66, .92, 1.0))):
        for k, lock in enumerate(locks):
            pts = [place(*q) for q in lock]
            S.tuft(p, pts, width * (1.0, .92, 1.08, 1.0)[k], thick, [place(q[0], 1, up) for q, up in zip(lock, (.5, .6, .4))], rings=7, taper=.16, root=.9, shade=shade, point=1.15)
    p.both()
    S.tuft(p, [(0, -.50, -.46), (0, -.66, -.58), (0, -.70, -.76)], .13, .08, (0, -1, .4), rings=5, taper=.16, root=.9, shade=(.46, .66, .8), point=1.15)
    return p


def ears_wolf():
    """Tall hollow ears with a fringe of fur at the root and a tuft inside."""
    p = Part()
    S.ear(p, [(.33, .02, .40), (.42, .03, .66), (.50, .07, .92), (.53, .10, 1.06)], [(0, .165), (.2, .195), (.55, .135), (.85, .055), (1, .01)], (.28, -1, .1), cup=.06, thick=.065, channel="hair", inner=(.50, .36, .31), rings=9)
    for x, lean, h, w in ((.24, .05, .30, .055), (.33, .02, .38, .06), (.41, -.03, .30, .05)):
        S.tuft(p, [(x, -.09, .44), (x + .06, -.12, .44 + h * .5), (x + .10 + lean, -.07, .44 + h)], w, .03, (0, -1, .1), rings=4, shade=(.8, 1, 1))
    for x, y, dx, w in ((.17, -.05, -.10, .08), (.50, -.04, .13, .08), (.25, .10, -.06, .10), (.44, .12, .10, .10)):
        S.tuft(p, [(x, y, .46), (x + dx * .5, y, .60), (x + dx * .7, y + .02, .72)], w, .04, (dx * 3, -.6 if y < 0 else 1, .3), rings=4, shade=(.6, .85, 1))
    return p.both()


def tail_spade_hung():
    """The same tail hanging down and slightly back, for under a cape or coat: only the spade shows below the hem."""
    return tail_spade(((0, -.06, .02), (.02, .15, -.20), (.06, .21, -.62), (.05, .25, -1.05), (.0, .38, -1.42)))


def tail_wolf():
    """A full brush: broad soft locks laid over a curved spine, darker underneath, pale at the end."""
    p = Part()
    rng = np.random.default_rng(3)
    spine = S.spline([(0, -.05, .0), (.06, .32, -.12), (.22, .62, -.55), (.42, .68, -1.10), (.52, .52, -1.62), (.50, .38, -1.95)], 80)
    T, A, B = S.frames(spine, np.array([1.0, 0, 0]))
    fat = lambda s: float(np.interp(s, [0, .12, .42, .7, .9, 1], [.12, .20, .31, .27, .11, .02]))
    core = [0, .12, .3, .5, .7, .86]
    rings = [[S.at(spine, s) + (S.at(A, s) * math.cos(t) + S.at(B, s) * math.sin(t)) * fat(s) * .85 for t in np.arange(9) * 2 * math.pi / 9] for s in core]
    p.loops("hair", rings, [[.55] * 9] * len(core), tip=S.at(spine, .97))
    for r, (s0, count, length, width) in enumerate(((.0, 5, .44, .16), (.20, 6, .48, .23), (.42, 6, .48, .23), (.64, 4, .46, .19))):
        for k in range(count):
            t = 2 * math.pi * (k + .5 * (r % 2)) / count + rng.uniform(-.1, .1)
            L = length * rng.uniform(.9, 1.12)
            pts, outs = [], []
            for q, lift in ((0, .70), (.5, 1.02), (1, 1.12 if s0 < .6 else .6)):
                s = min(1.0, s0 + L * q)
                d = S.at(A, s) * math.cos(t) + S.at(B, s) * math.sin(t)
                pts.append(S.at(spine, s) + d * (fat(s) * lift + .015) + T[-1] * max(0.0, s0 + L * q - 1))
                outs.append(d)
            low = .26 if (k + r) % 3 == 0 else 0  # every third lock keeps the dark undercoat's tone
            S.tuft(p, pts, width, .08, outs, rings=6, taper=.25, root=.85, point=1.2, shade=((.60, .90, 1.0) if r < 3 else (.8, 1.0, 1.0)), tone=-low)
    return p


def cuff_fur():
    """A low crest of fur along the back edge of the forearm, from the elbow to the wrist (centre of the left lower arm)."""
    p = Part()
    c, d = np.array([.49, .49, 0]), S.unit(np.array([.8, 1.0, 0]))
    side = np.array([-d[1], d[0], 0])
    for z, L, w, lift in ((-.02, .46, .20, .09), (.24, .52, .23, .14), (.46, .56, .24, .20)):
        for q, k, shade in ((-1, .82, (.42, .60, .74)), (1, .82, (.42, .60, .74)), (0, 1.0, (.62, .92, 1.0))):
            root = c + side * q * .09 - d * (.08 + .05 * abs(q)) + [0, 0, z + .02 * q]
            tip = side * q * .10 + d * (lift * k + .06) + [0, 0, -L * k]
            S.tuft(p, [root, root + d * (lift * .75 * k + .07) + [0, 0, -L * .42 * k], root + tip], w * k, .09, d + side * q * .4 + [0, 0, .3], rings=6, taper=.2, root=.92, shade=shade, point=1.2)
    return p


def muzzle():
    """A wolf's snout over the drawn one: bridge from between the eyes, whisker pads, lower jaw, wet black nose, two fangs."""
    p = S.Part()
    def skin(rows, dark):
        # rows: (y, half width, bridge half width, z of the mouth line, z of the top); a closed loft from inside the head forward
        R, C = [], []
        for y, w, b, zm, zt in rows:
            h = zt - zm
            half = [(.45 * w, 0), (.86 * w, .02 * h), (w, .20 * h), (.95 * w, .42 * h), (max(b * 1.25, .62 * w), .56 * h), (b, .90 * h)]
            tone = [dark, .50, 1.0, 1.0, .92, .50]
            ring = [(0, zm, dark)] + [(x, zm + z, c) for (x, z), c in zip(half, tone)] + [(0, zt, .44)] + [(-x, zm + z, c) for (x, z), c in reversed(list(zip(half, tone)))]
            R.append([(x, y, z) for x, z, _ in ring])
            C.append([c for *_, c in ring])
        p.loops("hair", R, C, base_cap=False)
    # upper jaw, back to front
    skin([(-.40, .300, .100, -.30, .15), (-.53, .280, .085, -.315, .10), (-.61, .240, .074, -.325, .015), (-.71, .196, .066, -.325, -.060),
          (-.82, .166, .060, -.318, -.098), (-.91, .142, .054, -.305, -.118), (-.965, .100, .042, -.285, -.140)], .14)
    # lower jaw: the same loft upside down, set back under the upper one
    R, C = [], []
    for y, w, zt, zb in ((-.38, .275, -.30, -.545), (-.52, .250, -.315, -.535), (-.63, .205, -.325, -.505), (-.74, .160, -.325, -.465), (-.82, .115, -.320, -.425), (-.85, .070, -.325, -.395)):
        h = zb - zt
        half = [(.8 * w, 0), (w, .28 * h), (.86 * w, .66 * h), (.45 * w, .94 * h)]
        tone = [.14, .82, .92, .74]
        ring = [(0, zt, .14)] + [(x, zt + z, c) for (x, z), c in zip(half, tone)] + [(0, zb, .66)] + [(-x, zt + z, c) for (x, z), c in reversed(list(zip(half, tone)))]
        R.append([(x, y, z) for x, z, _ in ring])
        C.append([c for *_, c in ring])
    p.loops("hair", R, C, base_cap=False)
    # nose: broad on top, narrow towards the lip
    out = [(0, -.085), (.055, -.055), (.098, .015), (.082, .062), (.035, .078), (-.035, .078), (-.082, .062), (-.098, .015), (-.055, -.055)]
    lit = [.05, .05, .07, .15, .22, .22, .15, .07, .05]
    p.loops("hair", [[(x * k, y + z * .25, -.165 + z * k) for x, z in out] for y, k in ((-.92, .92), (-.975, 1.0), (-1.008, .82), (-1.018, .45))],
            [[c * m for c in lit] for m in (.6, 1, 1.15, 1.25)], base_cap=False)
    # fur that breaks the line of the cheeks, and a tuft under the chin
    for side in (-1, 1):  # roots hidden inside the snout, points lying along the cheek into the ruff
        for a, b, c, w in (((.08, -.56, -.15), (.30, -.565, -.20), (.53, -.40, -.30), .070), ((.08, -.56, -.25), (.28, -.555, -.32), (.49, -.38, -.46), .075),
                           ((.06, -.52, -.38), (.22, -.535, -.47), (.37, -.38, -.63), .070)):
            S.tuft(p, [np.array(q) * [side, 1, 1] for q in (a, b, c)], w, .030, (side * .4, -1, .1), rings=7, taper=.10, root=.8, shade=(.9, 1.0, .85), point=.95)
    S.tuft(p, [(0, -.66, -.47), (0, -.67, -.56), (0, -.60, -.68)], .075, .05, (0, -1, 0), rings=4, shade=(.62, .85, 1.0))
    for side in (-1, 1):
        x = side * .108
        ring = [(math.cos(t) * .023, math.sin(t) * .019) for t in np.linspace(0, 2 * math.pi, 6, endpoint=False)]
        p.loops("fang", [[(x + a, -.895 + b, -.295) for a, b in ring], [(x + a * .8, -.900 + b * .8, -.345) for a, b in ring]], [[.8] * 6, [1.0] * 6], tip=(x * .97, -.895, -.40), tip_colour=1.0)
    return p


# --- Dwarf ---------------------------------------------------------------------------------------
BEARD_LOCKS = (  # root, middle, tip, width: from the ear forward along the jaw, on the character's left
    ((.50, -.26, -.30), (.54, -.66, -.60), (.50, -.80, -.98), .20, 0), ((.30, -.40, -.46), (.38, -.80, -.80), (.31, -.88, -1.24), .20, 0),
    ((.55, -.14, .00), (.65, -.50, -.30), (.60, -.80, -.76), .19, 1), ((.45, -.34, -.24), (.54, -.76, -.58), (.44, -.92, -1.10), .21, 1),
    ((.26, -.49, -.44), (.31, -.88, -.76), (.20, -.98, -1.38), .20, 1))


def beard_locks(p, length=1.0, middle=True):
    """Broad locks along the jaw that gather towards the chest, dark ones under light ones."""
    half = Part()
    for a, m, t, w, over in BEARD_LOCKS:
        a, m, t = (np.array(q) for q in (a, m, t))
        S.tuft(half, [a, a + (m - a) * [1, 1, .5 + .5 * length], a + (t - a) * [1, 1, length]], w, .10, [(.4, -1, .5), (.3, -1, .3), (.2, -1, .1)], rings=7, taper=.35, root=.85, point=1.35,
               shade=(.62, .90, 1.0) if over else (.42, .58, .72))
    half.both()
    for ch in half.v:
        p.add(ch, half.v[ch], half.f[ch], half.c[ch])
    if middle:
        S.tuft(p, [(0, -.52, -.46), (0, -.92, -.80), (0, -1.00, -.46 - 1.12 * length)], .23, .11, (0, -1, .2), rings=8, taper=.35, root=.85, point=1.35, shade=(.62, .92, 1.0))


def beard_ring(p, at_, r, h=.10):
    keys = ((-.5, .84), (-.36, 1.0), (.36, 1.0), (.5, .84))
    c = np.array(at_, float)
    p.loops("gold", [[c + [math.cos(t) * r * k, math.sin(t) * r * k * .85, z * h] for t in 2 * math.pi * np.arange(10) / 10] for z, k in keys], [[k] * 10 for k in (.55, .9, 1.0, .8)])


def beard_full():
    """A smith's full beard, broad at the jaw and long on the chest, its end held by a ring."""
    p = Part()
    beard_locks(p)
    beard_ring(p, (0, -.985, -1.24), .175, .13)
    return p


def beard_twin():
    """Two plaits with gold rings, hanging from a short beard."""
    p = Part()
    beard_locks(p, .62)
    half = Part()
    S.plait(half, [(.22, -.74, -.66), (.27, -.94, -1.00), (.28, -.94, -1.55)], .135, 1.9)
    S.tuft(half, [(.28, -.94, -1.55), (.29, -.96, -1.68), (.28, -.94, -1.86)], .085, .07, (0, -1, 0), rings=4, taper=.3, root=.7)
    for z, r in ((-1.02, .14), (-1.56, .115)):
        beard_ring(half, (.27, -.94, z), r)
    half.both()
    for ch in half.v:
        p.add(ch, half.v[ch], half.f[ch], half.c[ch])
    return p


def beard_plait():
    """One heavy plait from the chin to the belt."""
    p = Part()
    beard_locks(p, .72, middle=False)
    S.plait(p, [(0, -.60, -.52), (0, -.97, -.86), (0, -.98, -1.70)], .21, 2.4, rings=32, sides=6)
    S.tuft(p, [(0, -.98, -1.70), (0, -1.00, -1.86), (0, -.98, -2.08)], .13, .10, (0, -1, 0), rings=5, taper=.3, root=.7)
    beard_ring(p, (0, -.98, -1.70), .165, .12)
    return p


# --- Vampire -------------------------------------------------------------------------------------
def ears_bat():
    """Sharp ears laid back like a bat's in flight."""
    p = Part()
    S.ear(p, [(.55, -.04, -.09), (.70, .04, .03), (.81, .21, .22), (.87, .41, .50)], [(0, .095), (.2, .120), (.5, .080), (.8, .034), (1, .008)], (.45, -1, .15), cup=.055, thick=.045, rings=12, inner=(.70, .64, .63))
    return p.both()


# --- Elves ---------------------------------------------------------------------------------------
def ears_long():
    """The long, level ears of the High Seers."""
    p = Part()
    S.ear(p, [(.55, -.03, -.05), (.84, .02, .03), (1.22, .14, .18), (1.62, .32, .42)], [(0, .115), (.2, .150), (.5, .095), (.8, .042), (1, .008)], (.25, -1, .1), cup=.05, thick=.045, rings=12, inner=(.84, .76, .72))
    return p.both()


def circlet_seer():
    """A thread of gold low on the brow that runs into the hair, with a drop over the eyes."""
    p = Part()
    arc = [(math.sin(math.radians(a)) * .635, -math.cos(math.radians(a)) * .635, .27 + .10 * abs(a / 80) ** 1.5) for a in range(-80, 81, 16)]
    S.tube(p, arc, .020, "part", rings=22, sides=6, shade=1.0)
    S.stud(p, (0, -.63, .30), (0, -1, .1), .050, "gem", sides=6, high=1.0)
    S.tuft(p, [(0, -.64, .26), (0, -.65, .20), (0, -.64, .13)], .026, .025, (0, -1, 0), rings=4, channel="part", taper=.5, root=.4)
    return p


def ears_droop():
    """The Swampborn's broad ears: long, thin-boned leaves that hang under their own weight."""
    p = Part()
    S.ear(p, [(.55, -.03, .00), (.86, .00, .05), (1.20, .06, -.10), (1.40, .10, -.46)], [(0, .12), (.25, .195), (.55, .165), (.8, .085), (1, .010)], (.2, -1, .15), cup=.055, thick=.045, rings=14, inner=(.66, .60, .64), notch=((.56, .74, .28),))
    return p.both()


# --- Orc -----------------------------------------------------------------------------------------
def ears_orc():
    """Short, thick ears with a piece missing."""
    p = Part()
    S.ear(p, [(.55, -.02, -.02), (.74, .04, .03), (.96, .12, .15)], [(0, .13), (.3, .155), (.65, .085), (1, .012)], (.35, -1, 0), cup=.05, thick=.06, rings=11, notch=((.38, .56, .45),))
    return p.both()


def tusks(points, r, rings):
    p = Part()
    S.horn(p, points, r, .012, ridges=rings, depth=.07, sides=8, flat=.9, keel=.08, fade=.45, shade=(.62, .92, 1.0), taper=1.25)
    return p.both()


def tusks_lip():
    """Straight tusks over the upper lip."""
    return tusks([(.20, -.52, -.40), (.29, -.67, -.40), (.36, -.70, -.28), (.37, -.67, -.10)], .082, 2)


def tusks_boar():
    """A boar's tusks: round the cheeks and up."""
    return tusks([(.20, -.50, -.38), (.36, -.66, -.41), (.52, -.66, -.27), (.56, -.58, -.03)], .084, 3)


# --- Vanir ---------------------------------------------------------------------------------------
def growth(p, leaves, blossom=False):
    """Living branches that grow from the temples and rise behind the ears."""
    S.tube(p, [(.50, -.06, .30), (.68, .00, .50), (.86, .12, .80), (.92, .22, 1.16)], ((0, .062), (.6, .042), (1, .014)), "wood", rings=12, sides=7, shade=((0, .6), (.5, .85), (1, 1)))
    S.tube(p, [(.76, .05, .62), (.96, -.02, .72), (1.12, -.04, .92)], ((0, .036), (1, .012)), "wood", rings=7, sides=6)
    S.tube(p, [(.88, .15, .92), (.80, .34, 1.06), (.80, .46, 1.24)], ((0, .030), (1, .010)), "wood", rings=6, sides=6)
    for k, (root, tip, w) in enumerate(leaves):
        S.leaf(p, root, tip, w, S.unit(np.array([.35, -1, .45])), tone=(-.10, .0, -.04)[k % 3])
    return p


def growth_leaves():
    """Summer: broad leaves along the branches."""
    p = growth(Part(), (((.66, -.02, .46), (.92, -.14, .38), .10), ((.70, .00, .54), (.58, -.10, .86), .11), ((.92, .00, .70), (1.18, -.10, .62), .10), ((1.10, -.04, .88), (1.36, -.06, 1.08), .10),
                        ((1.04, -.03, .82), (.98, -.10, 1.12), .10), ((.86, .10, .80), (.62, .06, 1.06), .10), ((.91, .20, 1.10), (1.10, .16, 1.40), .10), ((.92, .22, 1.14), (.80, .22, 1.50), .10), ((.80, .44, 1.20), (.66, .56, 1.46), .09)))
    return p.both()


def growth_blossom():
    """Spring: open flowers on nearly bare branches."""
    p = growth(Part(), (((.70, .00, .54), (.60, -.08, .78), .07), ((.91, .20, 1.10), (1.08, .16, 1.32), .07)))
    for c, r, d in (((.72, -.06, .52), .15, (.5, -1, .3)), ((1.13, -.06, .94), .17, (.4, -1, .5)), ((.92, .18, 1.20), .19, (.2, -1, .7)), ((.80, .42, 1.26), .13, (-.1, .4, 1))):
        c, d = np.array(c), S.unit(d)
        a = S.unit(np.cross(d, [0, 0, 1.0]))
        b = np.cross(d, a)
        for t in 2 * math.pi * np.arange(5) / 5:
            out = a * math.cos(t) + b * math.sin(t)
            S.tuft(p, [c, c + out * r * .6 + d * .05, c + out * r + d * .10], r * .46, .03, d, rings=4, channel="bloom", taper=.6, root=.4, point=2.6, shade=(.55, .9, 1.0))
        S.stud(p, c + d * .03, d, r * .24, "gold", sides=6)
    return p.both()


def ears_leaf():
    """Small ears, cut like a young leaf."""
    p = Part()
    S.ear(p, [(.55, -.03, -.05), (.72, .02, .03), (.92, .10, .16)], [(0, .105), (.3, .135), (.65, .08), (1, .010)], (.3, -1, 0))
    return p.both()


# --- Aesir ---------------------------------------------------------------------------------------
def graft_antler(bare=False):
    """The antler of a worthy foe, set in a bolted iron socket with a gold collar. bare: without the lower end of the
    temple brace, for under a brow band or brim (it would hang out below like a loose strap)."""
    p = Part()
    beam = [(.46, -.24, .52), (.60, -.24, .74), (.86, -.16, .98), (1.05, -.12, 1.30), (1.04, -.20, 1.64), (.90, -.32, 1.92)]
    kw = dict(ridges=6, depth=.035, sides=8, keel=.06, flat=.95, shade=(.74, .97, 1.0))
    S.horn(p, beam, .135, .012, fade=.8, taper=.8, **kw)
    for pts, r in (([(.68, -.24, .80), (.62, -.50, .94), (.64, -.62, 1.22)], .080),
                   ([(.96, -.14, 1.10), (1.24, -.16, 1.20), (1.38, -.26, 1.48)], .080),
                   ([(1.05, -.14, 1.40), (1.24, -.04, 1.58), (1.28, -.06, 1.82)], .062),
                   ([(1.02, -.22, 1.58), (.82, -.12, 1.72), (.72, -.12, 1.94)], .055)):
        S.horn(p, pts, r, .009, fade=.6, **{**kw, "ridges": 4, "sides": 7})
    axis = S.unit(np.array(beam[1]) - beam[0])
    a = S.unit(np.cross(axis, [0, 1, 0]))
    b = np.cross(axis, a)
    ang = 2 * math.pi * np.arange(10) / 10

    def collar(channel, keys, shade):
        rings = [[np.array(beam[0]) + axis * h + (a * math.cos(t) + b * math.sin(t)) * r for t in ang] for h, r in keys]
        p.loops(channel, rings, [[shade * k] * 10 for k in np.linspace(.6, 1, len(keys))])
    collar("iron", [(-.14, .235), (.06, .225), (.11, .20), (.15, .18)], .95)
    collar("gold", [(.14, .185), (.16, .205), (.21, .205), (.23, .165)], 1.0)
    for t in np.arange(6) * math.pi / 3:
        d = a * math.cos(t) + b * math.sin(t)
        S.stud(p, np.array(beam[0]) + axis * .05 + d * .222, d, .036, "gold")
    # an iron brace runs from the socket down the temple, bolted to the skull in front of the hair
    base = np.array(beam[0])
    rows = [[base + np.array([dx, dy, dz]) + np.array([0, 1, 0]) * w for w in (-.075, 0, .075)] for dx, dy, dz in ((.06, -.16, .04), (.16, -.14, -.14), (.19, -.10, -.34), (.17, -.10, -.50))]
    S.plate(p, rows[:2] if bare else rows, .04, "iron", .9)
    if bare:
        return p
    S.stud(p, rows[2][1] + np.array([.04, 0, 0]), (1, -.2, 0), .036, "gold")
    return p


def graft_antler_bare():
    return graft_antler(bare=True)


def arm_graft():
    """A forearm rebuilt from a beaten foe: three plates of bone over an iron frame, and Odin's seal."""
    p = Part()
    S.band(p, (.5, .5), -.50, -.30, .055, "iron", bead=.35, corner=.06)
    S.band(p, (.5, .5), .22, .40, .055, "iron", bead=.35, corner=.06)
    # three broad plates of bone over the back edge, each lying over the one below and running to a blunt point
    path, out = S.ring_path((.51, .51), .05, 7)
    pick = list(range(15, 4, -1))  # from the inner side round the back edge to the front of the outer side
    share = (0, .10, .35, .7, 1)
    for z0, z1, high in ((-.27, .02, .075), (-.05, .24, .10), (.17, .46, .125)):
        rows, cols = [], []
        for t in share:
            row = []
            for q, k in enumerate(pick):
                x = abs(q - 5) / 5
                point = .15 * (1 - x) ** 1.3
                row.append(path[k] + out[k] * (high * (1 - .75 * t) * (1 - .35 * x ** 2)) + [0, 0, z0 - point * (1 - t) + (z1 - z0) * t])
            rows.append(row)
            cols.append([(1.0, .94, .70, .46, .30)[share.index(t)] * (1 - .10 * abs(q - 5) / 5) for q in range(len(pick))])
        S.plate(p, rows, .06, "part", cols)
    # the seal: a gold disc on the front, a wedge-cut star in its middle
    c, o = np.array([.0, -.555, .31]), np.array([0, -1.0, 0])
    ang = 2 * math.pi * np.arange(14) / 14
    p.loops("gold", [[c + [math.cos(t) * r, -h, math.sin(t) * r] for t in ang] for r, h in ((.155, -.02), (.155, .035), (.125, .045), (.115, .02), (.05, .02))], [[k] * 14 for k in (.6, .95, 1, .5, .45)], base_cap=False)
    for t in range(4):
        d = np.array([math.cos(t * math.pi / 2 + math.pi / 2), 0, math.sin(t * math.pi / 2 + math.pi / 2)])
        s = np.array([-d[2], 0, d[0]])
        q = c + o * .02
        p.loops("gold", [[q + d * .015 + s * .008, q + d * .10 + s * .030, q + d * .10 - s * .030, q + d * .015 - s * .008], [q + d * .02 + o * .035, q + d * .092 + s * .014 + o * .035, q + d * .092 - s * .014 + o * .035, q + d * .02 + o * .036]], [[.8] * 4, [1.0] * 4], base_cap=False)
    for z in (-.40, .31):
        for a in (180,) if z > 0 else (0, 90, 180):
            d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0])
            for w in (-.28, .28):
                S.stud(p, d * .545 + np.array([-d[1], d[0], 0]) * w + [0, 0, z], d, .036, "gold")
    return p


SHAPES = {
    "Horns_Ram": horns_ram, "Horns_Swept": horns_swept, "Horns_Bull": horns_bull, "Horns_Crown": horns_crown,
    "Ears_Point": ears_point, "Tail_Spade": tail_spade, "Tail_SpadeHung": tail_spade_hung,
    "Ears_Wolf": ears_wolf, "Tail_Wolf": tail_wolf, "Ruff_Mane": mane, "Cuffs_Fur": cuff_fur, "Muzzle_Wolf": muzzle,
    "Beard_Full": beard_full, "Beard_Twin": beard_twin, "Beard_Plait": beard_plait, "Ears_Bat": ears_bat,
    "Ears_Long": ears_long, "Circlet_Seer": circlet_seer, "Ears_Droop": ears_droop, "Ears_Orc": ears_orc,
    "Tusks_Lip": tusks_lip, "Tusks_Boar": tusks_boar,
    "Growth_Leaves": growth_leaves, "Growth_Blossom": growth_blossom, "Ears_Leaf": ears_leaf,
    "Graft_Antler": graft_antler, "Graft_AntlerBare": graft_antler_bare, "Arm_Graft": arm_graft,
}
# Slot order and the first shapes stay as they are in saved looks; new slots and shapes come behind them.
# anchor: Head, Waist (back of the hips), LowerArms (both), LeftLowerArm
PEOPLES = {
    "Tiefling": [("Horns", "Head", ["Horns_Ram", "Horns_Swept", "Horns_Bull", "Horns_Crown"]), ("Tail", "Waist", ["Tail_Spade"]), ("Ears", "Head", ["Ears_Point"])],
    "Werewolf": [("Ears", "Head", ["Ears_Wolf"]), ("Tail", "Waist", ["Tail_Wolf"]), ("Ruff", "Head", ["Ruff_Mane"]), ("Cuffs", "LowerArms", ["Cuffs_Fur"])],
    "Human": [],
    "Dwarf": [("Beard", "Head", ["Beard_Full", "Beard_Twin", "Beard_Plait"])],
    "Vampire": [("Ears", "Head", ["Ears_Bat"])],
    "HighElf": [("Ears", "Head", ["Ears_Long"]), ("Circlet", "Head", ["Circlet_Seer"])],
    "WoodElf": [("Ears", "Head", ["Ears_Droop"])],
    "Orc": [("Ears", "Head", ["Ears_Orc"]), ("Tusks", "Head", ["Tusks_Lip", "Tusks_Boar"])],
    "Vanir": [("Growth", "Head", ["Growth_Leaves", "Growth_Blossom"]), ("Ears", "Head", ["Ears_Leaf"])],
    "Aesir": [("Graft", "Head", ["Graft_Antler"]), ("Arm", "LeftLowerArm", ["Arm_Graft"])],
}
# What a new character wears where that is not the first shape in the list (the order itself is fixed by saved looks).
DEFAULTS = {"Tiefling": {"Horns": "Horns_Swept"}, "Orc": {"Tusks": "Tusks_Boar"}}
# Slots a player may leave empty; the others always show one of their shapes.
OPTIONAL = {("Tiefling", "Ears"), ("HighElf", "Circlet"), ("Aesir", "Arm"), ("Vanir", "Ears")}
# Slots that show only in another form of the people (canon, Dec 30: a werewolf is a broad, hairy human until it changes).
# They keep their place in the list because saved looks count on it. Muzzle_Wolf waits for that form too.
FORMS = {("Werewolf", "Ears"): "Beast", ("Werewolf", "Tail"): "Beast", ("Werewolf", "Ruff"): "Beast", ("Werewolf", "Cuffs"): "Beast"}
# What the character creator calls each shape.
NAMES = {
    "Horns_Ram": "Grief", "Horns_Swept": "Longing", "Horns_Bull": "Rage", "Horns_Crown": "Pride", "Tail_Spade": "Spade", "Ears_Point": "Pointed",
    "Ears_Wolf": "Wolf", "Tail_Wolf": "Brush", "Ruff_Mane": "Mane", "Cuffs_Fur": "Crest", "Muzzle_Wolf": "Snout", "Ears_Bat": "Bat", "Ears_Long": "Long",
    "Circlet_Seer": "Seer's", "Ears_Droop": "Hanging", "Ears_Orc": "Notched", "Tusks_Lip": "Short", "Tusks_Boar": "Boar",
    "Growth_Leaves": "Leaves", "Growth_Blossom": "Blossom", "Ears_Leaf": "Leaf", "Graft_Antler": "Antler", "Arm_Graft": "Bone",
}
# The shape a part takes while its slot is covered (never picked, not in the lists above): a tail under a cape or coat
# skirt, the antler under a brow band or brim. Same channels in the same order as the open shape.
COVERED = {"Tail_Spade": "Tail_SpadeHung", "Graft_Antler": "Graft_AntlerBare"}
# Beards are made and shipped with the hair (look.beard), not as race parts.
NOT_EXPORTED = {"Beard"}
