"""The nine heavy metals for him, brought to the same richness as hers (owner, Dec 22: "keep both up to par with each other").

Purpose: the approved harnesses of armour_smith.py, armour_irons.py, armour_cast.py and armour_noble.py keep their outline and their
plates; each metal gets the ornament of its own smithing on the large plain areas: helm, shoulders, forearms, shins, chest.
Dependencies: plate.py, the four modules above, armour_adamant.py (the clan band both Adamantines share).
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, MIRRORED, LEFT_ONLY, WORKSHOP, DRAPES (read by build.py, pack.py and mannequin.py).
Space: as armour_smith.py. Limbs are modelled as left limbs, see pack.py.
"""
from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

import armour_adamant as D
import armour_cast as C
import armour_hunt as H
import armour_irons as I
import armour_noble as N
import armour_shapes as S
import armour_smith as A
import plate as K
from armour_shapes import small
from armour_smith import BOX, FULL, heading, near
from plate import Tone, disc, groove, limb, line, noise, panel, ridge, roll, smooth, whorl

WORKSHOP = A.WORKSHOP
OUTER_LEFT = True


# ===================================================================================== working over an approved plate
def worked(parts, plan):
    """Lays more relief and paint over named plates. plan = {name or start of a name: (relief(c), layers(c, h) or None)};
    the first match counts. What a plate already had stays on top of the new paint where it is black: sights and holes."""
    for part in K._list([parts]):
        found = plan.get(part.name) or next((v for k, v in plan.items() if k.endswith("*") and part.name.startswith(k[:-1])), None)
        if found:
            _over(part, *found)
    return parts


def without(parts, *names):
    return [part for part in K._list([parts]) if not part.name.startswith(names)]


def snug_knee(parts, name="Knee", near_=0.045, foot=0.055, top=0.045):
    """A pointed knee plate follows the shin: drawn in all over, most at its foot, and cut short above the hinge, so it does not
    stand off when the knee bends."""
    def pull(p):
        z = p[..., 2]
        y = p[..., 1] + near_ + foot * smooth(0.50, 0.08, z) + top * smooth(0.55, 0.90, z)
        return np.stack([p[..., 0], y, np.where(z > 0.5, 0.5 + (z - 0.5) * 0.62, z)], -1)
    for part in K._list([parts]):
        if part.name == name:
            part.moves.append(pull)
    return parts


# the top edge of a broad knee plate lies down on the thigh
TUCKED = lambda p: np.stack([p[..., 0], p[..., 1] + 0.11 * smooth(0.52, 0.92, p[..., 2]) * smooth(-0.30, -0.62, p[..., 1]), p[..., 2] - 0.05 * smooth(0.55, 0.92, p[..., 2])], -1)


def waisted(build):
    """The coat runs on under the belt and down over the hips: between two hanging plates there is cloth, not a dark hole."""
    def torso():
        parts = K._list([build()])
        coat = next((part for part in parts if part.name in ("Jack", "Coat")), None)
        if coat is None:
            return parts
        for part in parts:
            if part.name not in ("Jack", "Coat", "CoatCollar"):
                part.moves.append(swung)
        return parts + [limb("Waist", [(-1.17, 0.985, 0.560), (-0.86, 0.985, 0.560), (-0.54, 0.995, 0.548)], FULL, 6, us=A.HIPS, vs=3, tone=coat.tone, relief=coat.relief, layers=coat.layers, rims="")]
    return torso


def swung(p):
    """What hangs from the belt swings out over the coat's skirt, most of all behind, where the skirt opens."""
    down = np.clip(-0.93 - p[..., 2], 0.0, 0.55)
    behind, side = smooth(-0.35, 0.15, p[..., 1]), smooth(0.45, 0.95, np.abs(p[..., 0]))
    edge = side * smooth(-0.84, -0.97, p[..., 2])
    return p + np.stack([np.sign(p[..., 0]) * (0.62 * down * side + 0.09 * edge), ((0.46 + 0.14 * side) * down + 0.05 * edge) * behind, 0 * down], -1)


def shut(build):
    """Closes the open ends of a leg with the coat's cloth: below the thigh and inside the rim of the shin, where a bent knee looks in."""
    def legs():
        parts = K._list([build()])
        cloth = next((part for part in parts if part.name in ("Quilt", "Joint")), None)
        if cloth is None:
            return parts
        n = [-180, -135, -90, -45, 0, 45, 90, 135, 180]
        if cloth.name == "Quilt":
            cloth.moves.append(lambda p: p * np.stack([k := 1 + 0.055 * smooth(-0.25, -0.45, p[..., 2]), k, 1 + 0 * k], -1))  # the corners of the leg stay inside
            return parts + [limb("Shut", [(-0.50, 0.520, 0.520), (-0.585, 0.520, 0.520), (-0.590, 0.004, 0.004)], FULL, 6, us=n, vs=3, tone=cloth.tone, rims="", flip=False)]
        return parts + [limb("Shut", [(0.28, 0.560, 0.570), (0.395, 0.560, 0.570), (0.400, 0.30, 0.30)], FULL, 6, us=n, vs=3, tone=cloth.tone, rims="")]
    return legs


def _over(part, relief, layers=None, bare=False):
    """bare = the plate's own relief and paint are taken off first."""
    relief0, layers0 = (None, None) if bare else (part.relief, part.layers)
    part.relief = lambda c: (relief0(c) if relief0 else 0.0) + relief(c)

    def paint(c, h):
        old = layers0(c, h) if layers0 else []
        return [q for q in old if q[1] is not A.BLACK] + (layers(c, h) if layers else []) + [q for q in old if q[1] is A.BLACK]
    part.layers = paint


def every(c, pitch):
    """Studs from the middle of the nearest repeat along a plate; whole repeats, so a closed ring has no seam. Also its number."""
    n = max(round(c.width / pitch), 1)
    k = c.u * n
    return (k % 1 - 0.5) * c.width / n, np.floor(k), n


def around(c, centre, size=0.62):
    """Studs along a boxy limb from a heading, for ornament set at one place."""
    return ((heading(c) - centre + 180) % 360 - 180) / 57.3 * size


def frame(c, inset=0.12, step=0.0):
    """Distance to a line that runs inside the outline; step = side of the square cut out of each corner."""
    ex, ey = c.es - inset, np.minimum(c.eb, c.et) - inset
    d = np.minimum(ex, ey)
    return np.abs(np.minimum(d, np.maximum(ex - step, ey - step)) if step else d)


def ink(d, width):
    return smooth(width, width * 0.55, d)


def edge(c, sides="btlr"):
    d = np.full_like(c.x, 9.0)
    for key, value in (("b", c.eb), ("t", c.et), ("l", c.es), ("r", c.es)):
        if key in sides:
            d = np.minimum(d, value)
    return d


def painted(tone, amount=1.0):
    return lambda c, h: [(amount * c.orn, tone)]


# ===================================================================================== Adamantine: clan bands, a stepped line, pinned keys
BRONZE = D.BRONZE


def clan(c, d, tall=0.20, long=0.32):
    """The clan band round a block; d = studs from its middle line. Sets c.orn."""
    n, x = max(round(c.width / long), 1), c.x
    c.x = c.u * c.width
    h = D.fret(c, d, tall, c.width / n)
    c.x, c.orn = x, c.inlay
    return 0.4 * h + 0.016 * c.orn


def banded(z, tall=0.20, long=0.32, sides="", step=0.09, inset=0.115, where=lambda c: 1.0):
    """A clan band at height z of the limb and, if asked, the stepped line inside the outline."""
    def relief(c):
        w = where(c)
        h = clan(c, c.P[..., 2] - z, tall, long) * w
        c.orn = c.orn * w
        if sides:
            q = ink(frame(c, inset, step), 0.016) * (np.abs(c.P[..., 2] - z) > tall * 0.62)
            c.orn = np.maximum(c.orn, q)
            h = h + 0.014 * q
        return h
    return relief, painted(BRONZE)


def stepped(inset=0.10, step=0.08):
    def relief(c):
        c.orn = ink(frame(c, inset, step), 0.018)
        return 0.014 * c.orn
    return relief, painted(BRONZE)


def rails(inset=0.085):
    """A line along the top and the foot of a plate, run out to its ends: two knees side by side carry one unbroken line."""
    def relief(c):
        c.orn = ink(np.abs(np.minimum(c.eb, c.et) - inset), 0.018)
        return 0.014 * c.orn
    return relief, painted(BRONZE)


def pinned():
    """A bronze pin through the waist of a dovetail key."""
    def relief(c):
        r = np.hypot(c.x, c.y - c.height / 2)
        c.orn = smooth(0.034, 0.028, r)
        return 0.022 * np.sqrt(np.clip(1 - (r / 0.034) ** 2, 0, 1))
    return relief, painted(BRONZE)


def tally(x, z):
    """The mason's count: four strokes and one across."""
    def relief(c):
        px, pz = c.P[..., 0] - x, c.P[..., 2] - z
        d = np.minimum.reduce([line(px, pz, [(0.05 * k, -0.055), (0.05 * k + 0.008, 0.055)]) for k in range(4)] + [line(px, pz, [(-0.035, -0.04), (0.185, 0.045)])])
        c.orn = np.maximum(getattr(c, "orn", 0), 0)
        return -0.016 * ink(d, 0.013)
    return relief


def adamantine_helm():
    parts = worked(C.adamantine_helm(), {
        "Brow": banded(0.275, 0.145, 0.27),
        "Block": (_block_bands, painted(BRONZE)),
        "Face": (lambda c: _slot_line(c), painted(BRONZE)),
        "Key*": pinned()})
    # the brow climbs to the crown in two square steps laid flat on the block, like the head of a tower
    skull = [(0.44, 0.715, 0.745), (0.74, 0.50, 0.53)]
    at = lambda z, out: (z, *(float(np.interp(z, [q[0] for q in skull], [q[k] for q in skull])) + out for k in (1, 2)))
    keel = lambda th, z: 0.05 * np.clip(1 - near(th, 0) / 32, 0, 1)
    for name, half, rows, tone in (("StepLow", 20, [at(0.40, 0.035), at(0.57, 0.035)], C.AD), ("StepHigh", 13, [at(0.50, 0.062), at(0.68, 0.055)], C.AD_KEY)):
        parts.append(limb(name, rows, (-half, half), 3.4, us=[-half, 0, half], vs=2, tone=tone, thick=0.05, rims="btlr", bulge=keel,
                          relief=lambda c: C.ground(c, 0.022, 0.010) - 0.010 * ink(np.abs(c.e - 0.040), 0.011), layers=lambda c, h: [(ink(np.abs(c.e - 0.040), 0.011), BRONZE)]))
    return parts


def _block_bands(c):
    """One band round the nape, a second one round the crown above the brow."""
    back = smooth(60, 64, near(heading(c), 0))
    low = clan(c, c.P[..., 2] + 0.33, 0.19, 0.32) * back
    orn = c.orn * back
    high = clan(c, c.P[..., 2] - 0.545, 0.135, 0.25)
    c.orn = np.maximum(orn, c.orn)
    return low + high


def _slot_line(c):
    """A bronze line round the T of the sight, stepped like the band."""
    c.orn = ink(np.abs(c.slot - 0.085), 0.013) * smooth(0.05, 0.07, c.eb)
    return 0.012 * c.orn


def adamantine_torso():
    low = tally(0.30, -0.24)
    half, paint = banded(0.11, 0.19, 0.32, sides="btlr", inset=0.135)
    parts = worked(C.adamantine_torso(), {
        "Half1": (lambda c: half(c) + low(c), paint), "Half-1": (half, paint),
        "Back": banded(0.30, 0.19, 0.32, sides="btlr", inset=0.15),
        "Belt": banded(-0.69, 0.135, 0.25),
        "FrontL": stepped(0.125, 0.10), "FrontR": stepped(0.125, 0.10), "Side*": stepped(0.125, 0.10), "Rear1": stepped(0.125, 0.10), "Rear2": stepped(0.125, 0.10),
        "Strap*": (lambda c: _bars(c), painted(BRONZE)),
        "Key*": pinned(), "HipKey": pinned(), "RearKey": pinned()})
    return parts


def _bars(c):
    c.orn = ink(np.abs(np.minimum(c.eb, c.et) - 0.075), 0.013)
    return -0.010 * c.orn


def adamantine_pauldron():
    parts = worked(C.adamantine_pauldron(), {"Cube": banded(0.34, 0.215, 0.34), "Lame": stepped(0.06, 0.0), "Key": pinned()})
    parts.append(S.blockish("LameLow", [(-0.41, 0.600, 0.600), (-0.32, 0.632, 0.628), (-0.12, 0.625, 0.622)], C.AD, span=(-30, 210), us=[-30, 34, 56, 124, 146, 210], n=6, rims="blr", thick=0.045, relief=lambda c: C.ground(c, 0.04, 0.016)))
    return parts


def adamantine_bracer():
    return worked(C.adamantine_bracer(), {"Block": banded(-0.08, 0.215, 0.33), "Cop": stepped(0.07, 0.05), "Key": pinned()})


def adamantine_glove():
    return worked(C.adamantine_glove(), {"Cuff": banded(0.18, 0.12, 0.24), "Back": stepped(0.055, 0.04)})


def adamantine_cuisse():
    return worked(C.adamantine_cuisse(), {"Thigh": banded(-0.05, 0.18, 0.32, sides="btlr", inset=0.10)})


def adamantine_greave():
    parts = C.adamantine_greave()
    for part in K._list([parts]):
        if part.name == "Knee":
            part.moves.append(TUCKED)
    return worked(parts, {"Shin": banded(-0.16, 0.215, 0.33), "Knee": rails(0.085), "Key": pinned()})


# ===================================================================================== Crimson: dark engraving in the folds, small drops over the great ones
CR_INK = Tone("#1E090C", "#5A2A2C", "#0A0304", rough=0.55, metal=0.6, streak=0.0, mottle=0.06, shine=0, edge=0.25)
CR_DARK = replace(C.CR, base="#5A161C", light="#C8685E")


def tear(x, y, r, tall):
    """Distance below 0 inside a drop hanging point up, its belly at (0, 0)."""
    return np.where(y < 0, np.hypot(x, y) - r, np.maximum(np.abs(x) - r * np.clip(1 - y / tall, 0, 1) ** 0.8, y - tall))


def folded(folds, lean, margin=0.10, sides="btlr", f=None):
    """Two fine lines along every fold of the pour and a curling wave between them, cut dark. Never separate drops on the red: they read as blood."""
    def relief(c):
        k = f(c) if f else (c.u * folds + lean * (1 - c.v)) % 1
        w = (c.width / folds) if folds else 0.40
        valley = np.minimum(np.abs(k - 0.985), np.abs(k + 0.015)) * w
        second = np.abs(k - 0.13) * w
        d = (k - 0.50) * w
        p = 0.26
        turn = c.y / p * 2 * math.pi
        wave = np.abs(d - 0.026 * np.sin(turn)) / np.sqrt(1 + (0.026 * 2 * math.pi / p * np.cos(turn)) ** 2)
        half = np.floor(c.y / (p / 2))
        hook = whorl((c.y / (p / 2) - half - 0.5) * p / 2, d * (1 - 2 * (half % 2)), 0.012, -0.012, 0.034, 1.5)
        field = smooth(margin - 0.01, margin + 0.02, edge(c, sides))
        c.orn = np.maximum.reduce([ink(valley, 0.020), ink(second, 0.012), ink(wave, 0.011), ink(hook, 0.010), ink(np.abs(edge(c, sides) - margin), 0.012)]) * np.maximum(field, ink(np.abs(edge(c, sides) - margin), 0.014))
        return -0.012 * c.orn
    return relief, painted(CR_INK)


def drops(name, rows, heads, half, n, tone=None):
    """A row of small drops laid over each other like tiles."""
    out = []
    for i, at in enumerate(heads):
        lift = 0.022 * (i % 2)
        out.append(S.lobe(f"{name}{i}", [(z, a + lift, b + lift) for z, a, b in rows], at, half, "drop", tone or (C.CR if i % 2 else CR_DARK), n=n, us=3, belly=0.045, thick=0.04,
                          relief=lambda c: C.lip(c, "blr", 0.016) - 0.010 * _inner(c), layers=lambda c, h: [(_inner(c), CR_INK)]))
    return out


def _inner(c):
    """The outline of a small drop repeated once inside it, and its middle rib."""
    return np.maximum(ink(np.abs(edge(c, "blr") - 0.080), 0.010), ink(np.abs(c.x), 0.008) * smooth(0.09, 0.12, c.eb) * smooth(0.55, 0.45, c.v))


def crimson_helm():
    fold = lambda c: (near(heading(c), 0) / 180 * 4.0 + 1.1 * (c.P[..., 2] - 0.1)) % 1
    base, paint = folded(0, 0, 0.10, "b", fold)

    def skin(c):
        h = base(c)
        keep = smooth(36, 50, near(heading(c), 0)) * smooth(0.62, 0.50, c.P[..., 2]) * smooth(0.06, 0.10, c.eye)
        lids = np.maximum(ink(np.abs(c.eye - 0.060), 0.012), ink(np.abs(c.eye - 0.092), 0.007))
        c.orn = np.maximum(c.orn * keep, lids)
        return h * keep - 0.008 * lids
    parts = C.crimson_helm()
    for part in K._list([parts]):
        if part.name in ("Brow", "Gem", "GemRim"):  # the drop on the brow lies on the metal, it does not hover before it
            part.moves.append(lambda p: p + np.array([0, 0.045, 0]))
    return worked(parts, {"Cast": (skin, paint), "Face": (skin, paint), "Brow": _one_tear(0.36)})


def _one_tear(at, r=0.05, tall=0.22):
    def relief(c):
        d = tear(c.x, c.y - c.height * at, r, tall)
        c.orn = np.maximum(ink(np.abs(d - 0.022), 0.011), ink(np.abs(d + 0.020), 0.009))
        return -0.010 * c.orn
    return relief, painted(CR_INK)


CR_BLACK = Tone("#3E3C42", "#B4B0B8", "#141216", rough=0.42, streak=0.0, mottle=0.12, edge=0.7)


def crimson_torso():
    parts = worked(C.crimson_torso(), {"Breast": folded(5, 1.5), "Back": folded(4, 1.2), "Drop*": folded(2.5, 0.8, 0.09, "blr"), "Heart": _one_tear(0.72, 0.05, 0.16),
                                       "Belt": (lambda c: _wave_row(c, 0.17), painted(CR_INK)), "Strap*": (lambda c: _wave_row(c, 0.17), painted(CR_INK))})
    for part in parts:  # the first drop of the pour is kept unwashed, black from the crucible: a red one on a cord reads as blood
        if part.name == "FirstPour":
            part.tone = CR_BLACK
    # a collar of small drops where the breast begins to pour
    return parts + drops("Collar", [(0.40, 0.985, 0.735), (0.56, 0.975, 0.70), (0.72, 0.945, 0.60)], (-54, -36, 36, 54), 11, 4.2)


def _wave_row(c, pitch):
    """A running wave cut along a band."""
    x, _, _ = every(c, pitch)
    y = c.y - c.height * 0.5
    c.orn = np.maximum(ink(whorl(x, y, 0, 0, 0.055, 1.9), 0.010), ink(line(x, y, A.arched([(-pitch / 2, -0.052), (-pitch * 0.2, -0.046), (0.0, -0.054), (pitch * 0.35, -0.030), (pitch / 2, -0.052)], 9)), 0.010))
    return -0.010 * c.orn


def crimson_pauldron():
    parts = worked(C.crimson_pauldron(), {"Fore": folded(3, 0.9, 0.085, "blr"), "Hind": folded(3, 0.9, 0.085, "blr"), "Great": folded(3, 0.9, 0.095, "blr"),
                                          "Cap": folded(0, 0, 0.07, "b", lambda c: (near(heading(c), 90) / 180 * 6.0 + 0.9 * c.P[..., 2]) % 1)})
    parts += drops("High", [(0.36, 0.765, 0.765), (0.58, 0.72, 0.72), (0.80, 0.36, 0.36)], (24, 57, 90, 123, 156), 19, 3.2)
    parts += drops("Under", [(-0.36, 0.625, 0.625), (-0.22, 0.650, 0.650), (-0.05, 0.65, 0.65)], (8, 40, 140, 172), 19, 4.5)
    return parts


def crimson_bracer():
    parts = worked(C.crimson_bracer(), {"Arm": folded(7, 1.2, 0.09, "bt")})
    for part in K._list([parts]):
        if part.name == "Arm":  # its point over the elbow would hang loose under a bent arm
            part.moves.append(lambda p: np.stack([p[..., 0], p[..., 1], np.where(p[..., 2] > 0.34, 0.34 + (p[..., 2] - 0.34) * 0.30, p[..., 2])], -1))
    return parts + drops("Cuff", [(-0.05, 0.680, 0.680), (0.15, 0.685, 0.685), (0.36, 0.670, 0.670)], (18, 54, 90, 126, 162), 17, 4.6)


def crimson_glove():
    return worked(C.crimson_glove(), {"Cuff": (lambda c: _wave_row(c, 0.20), painted(CR_INK)), "Back": _one_tear(0.42, 0.04, 0.14)})


def crimson_cuisse():
    return worked(C.crimson_cuisse(), {"Thigh": folded(3, 0.9, 0.09)})


def crimson_greave():
    parts = worked(C.crimson_greave(), {"Greave": folded(7, 1.2, 0.09, "b"), "Knee": _one_tear(0.40, 0.055, 0.24)})
    snug_knee(parts)
    return parts + drops("Garter", [(-0.12, 0.655, 0.675), (0.04, 0.655, 0.680), (0.20, 0.635, 0.655)], (-62, 62, 98, 134), 17, 5)


# ===================================================================================== Silver: the moon's phases and star points
SI_INK, SI_LIGHT = N.NIELLO, replace(N.SI, base="#E6EAF0")


def star(x, y, r):
    """A star of eight points, four long and four short. 1 inside."""
    q, a = np.hypot(x, y), np.arctan2(x, y)
    ray = lambda turn, long, wide: wide * np.clip(1 - q / long, 0, 1) - q * np.abs(np.sin(((a - turn + math.pi / 4) % (math.pi / 2)) - math.pi / 4)) - 9.0 * (q > long)
    return smooth(-0.003, 0.004, np.maximum(ray(0, r, r * 0.27), ray(math.pi / 4, r * 0.66, r * 0.24)))


def sky(c, x, y, marks):
    """Stars and dots at (x, y, size); a size under 0.03 is a dot."""
    c.orn = np.maximum.reduce([star(x - px, y - py, r) if r > 0.03 else smooth(r, r - 0.006, np.hypot(x - px, y - py)) for px, py, r in marks])
    return -0.009 * c.orn


def phase(x, y, r, lit):
    """One moon: (niello, silver) masks. lit = -1..1, share of the disc in light, minus = waning."""
    q = np.hypot(x, y)
    chord = np.sqrt(np.clip(r * r - y * y, 0, None))
    bright = smooth(-0.004, 0.004, np.sign(lit or 1) * x - chord * (1 - 2 * abs(lit))) * smooth(r + 0.002, r - 0.006, q)
    return smooth(r + 0.018, r + 0.010, q), bright


def phases(c, y, pitch, r, centre=None):
    """A row of moons from new to full and back; centre = the full one stands in the middle and the row ends after three either way."""
    if centre is None:
        x, k, n = every(c, pitch)
        k = (k % 8) / 8
        lit = np.select([k < 0.0625, k < 0.5, k < 0.5625], [0.04, 1 - k * 2 * 0 - (0.5 - k) * 2, 1.0], -(1 - (k - 0.5) * 2))
    else:
        k = np.round((c.x - centre) / pitch)
        x = c.x - centre - k * pitch
        lit = np.select([k == 0, np.abs(k) == 1, np.abs(k) == 2, np.abs(k) == 3], [1.0, 0.72, 0.45, 0.18], 0.0) * np.where(k > 0, -1, 1)
    q = np.hypot(x, y)
    chord = np.sqrt(np.clip(r * r - y * y, 0, None))
    side = np.where(lit < 0, -1, 1)
    on = (lit != 0)
    c.lit = smooth(-0.004, 0.004, side * x - chord * (1 - 2 * np.abs(lit))) * smooth(r + 0.002, r - 0.006, q) * on
    c.orn = smooth(r + 0.018, r + 0.010, q) * on
    return -0.010 * c.orn + 0.022 * c.lit


MOONS = lambda c, h: [(c.orn, SI_INK), (c.lit, SI_LIGHT)]


def horned(dots=0.10):
    """Along a crescent plate: an inlaid line inside its edge and a row of dots that keeps to the middle."""
    def relief(c):
        x, _, _ = every(c, dots)
        d = np.minimum(c.eb, c.et)
        middle = np.hypot(x, c.eb - c.et) / 1.0
        tall = c.eb + c.et
        c.orn = np.maximum(ink(np.abs(d - 0.062), 0.011) * smooth(0.14, 0.18, tall), smooth(0.022, 0.014, np.hypot(x, (c.eb - c.et) / 2)) * smooth(0.18, 0.22, tall)) * smooth(0.05, 0.08, c.es)
        return -0.009 * c.orn
    return relief, painted(SI_INK)


def silver_helm():
    def skull(c):
        z, th = c.P[..., 2], heading(c)
        x = th / 57.3 * 0.70
        marks = [(px * s, py, r) for s in (-1, 1) for px, py, r in ((0.42, 0.62, 0.060), (0.95, 0.52, 0.115), (1.30, 0.62, 0.045), (1.62, 0.46, 0.075), (0.70, 0.66, 0.016), (1.18, 0.44, 0.016), (1.45, 0.60, 0.016), (1.80, 0.60, 0.016))] + [(0, 0.60, 0.10)]
        h = sky(c, x, z, marks)
        far = smooth(88, 92, near(th, 0))
        stars = c.orn
        h = h + phases(c, z - 0.24, 0.235, 0.075) * far
        c.orn, c.lit = np.maximum(stars, c.orn * far), c.lit * far
        return h

    def face(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        lids = np.maximum(ink(np.abs(c.sight - 0.050), 0.011), ink(np.abs(c.sight - 0.078), 0.006))
        c.orn = np.maximum(lids, star(a - 0.45, z + 0.27, 0.085) * (a < 0.6))
        return -0.008 * c.orn
    return worked(N.silver_helm(), {"Skull": (skull, MOONS), "Face": (face, painted(SI_INK)), "BrowMoon": horned(0.105), "NapeMoon": horned(0.12)})


def silver_torso():
    def breast(c):
        c.orn0 = c.ink
        return phases(c, c.et - 0.135, 0.205, 0.066, 0.0)

    def back(c):
        h = phases(c, c.et - 0.13, 0.205, 0.062, 0.0)
        marks = [(-0.42, 0.62, 0.10), (0.42, 0.62, 0.10), (-0.24, 0.34, 0.05), (0.24, 0.34, 0.05), (0.0, 0.40, 0.13)]
        moons = c.orn
        h = h + sky(c, c.x, c.y, marks)
        c.orn = np.maximum(c.orn, moons)
        return h
    base = without(N.silver_torso(), "Hip", "Fore", "Hind")
    for name, centre, half, foot, out, tone in (("Hip1", 90, 37, -1.42, 0.0, N.SI_DEEP), ("Hip-1", -90, 37, -1.42, 0.0, N.SI_DEEP), ("Fore", 0, 50, -1.50, 0.015, N.SI), ("Hind", 180, 50, -1.42, -0.015, N.SI)):
        base.append(N.moon(f"{name}Low", foot, 1.035 + out, 0.775 + out, centre, half, 0.44, 0.56, tone, n=4.6, us=9, thick=0.05))
        base.append(N.moon(f"{name}High", foot + 0.40, 1.015 + out, 0.705 + out, centre, half * 0.92, 0.36, 0.30, tone, n=4.6, us=9, thick=0.05))
    parts = worked(base, {"Breast": (breast, MOONS), "Back": (back, MOONS), "BreastMoon": horned(0.095), "Hip*": horned(0.11), "Fore*": horned(0.11), "Hind*": horned(0.11),
                                      "Belt": (lambda c: phases(c, c.y - c.height / 2, 0.165, 0.058), MOONS), "Strap*": (lambda c: _studs(c), painted(SI_INK))})
    return parts


def _studs(c):
    x, k, _ = every(c, 0.15)
    c.orn = np.where(k % 2 == 0, star(x, c.y - c.height / 2, 0.055), smooth(0.018, 0.011, np.hypot(x, c.y - c.height / 2)))
    return -0.008 * c.orn


def silver_pauldron(left=False):
    def dome(c):
        p = c.P
        x, y = p[..., 0], p[..., 1]
        z = p[..., 2]
        c.orn = 0.0 * z
        for th, zz, r in ((0, 0.47, 0.13), (180, 0.47, 0.13), (38, 0.55, 0.05), (142, 0.55, 0.05), (-22, 0.60, 0.04), (202, 0.60, 0.04), (20, 0.38, 0.018), (160, 0.38, 0.018), (-18, 0.40, 0.018), (198, 0.40, 0.018)):
            m = star(around(c, th, 0.70), z - zz, r) if r > 0.03 else smooth(r, r - 0.006, np.hypot(around(c, th, 0.70), z - zz))
            c.orn = np.maximum(c.orn, m)
        return -0.009 * c.orn
    parts = without(N.silver_pauldron(left))
    for part in parts:
        if part.name == "Moon":
            part.relief, part.layers = (lambda c: A.border(c, sides="b")[0]), None

    def face(c):  # a flat moon on the point of the shoulder: seen from above its star keeps its shape
        q = np.hypot(c.P[..., 0], c.P[..., 1])
        c.orn = np.maximum(star(c.P[..., 0], c.P[..., 1], 0.20), ink(np.abs(q - 0.225), 0.010))
        return -0.010 * c.orn
    parts.append(disc("TopMoon", (0, 0, 0.795), (0, 0, 1), 0.31, [(1, -0.06), (0.97, 0.018), (0.88, 0.036), (0.45, 0.058), (0, 0.068)], N.SI, 20, up=(0, 1, 0), relief=face, layers=painted(SI_INK)))
    return worked(parts, {"Moon": (dome, painted(SI_INK)), "High": horned(0.105), "Low": horned(0.11)})


def silver_bracer():
    def arm(c):
        x, z = around(c, 90), c.P[..., 2]
        return sky(c, x, z, [(0.0, -0.16, 0.155), (-0.30, -0.02, 0.07), (0.30, -0.02, 0.07), (-0.24, -0.32, 0.05), (0.24, -0.32, 0.05), (-0.42, -0.24, 0.018), (0.42, -0.24, 0.018), (-0.60, -0.12, 0.075), (0.60, -0.12, 0.075)])
    return worked(N.silver_bracer(), {"Arm": (arm, painted(SI_INK)), "Cop": horned(0.10)})


def silver_glove():
    return worked(N.silver_glove(), {"Back": horned(0.09)})


def silver_cuisse():
    return worked(N.silver_cuisse(), {"Thigh": (lambda c: sky(c, around(c, 0), c.P[..., 2], [(0.0, 0.02, 0.13), (-0.27, -0.14, 0.05), (0.27, 0.12, 0.05), (0.42, -0.16, 0.08), (-0.22, 0.14, 0.018), (0.24, -0.22, 0.018), (0.62, 0.05, 0.05)]), painted(SI_INK))})


def silver_greave():
    def shin(c):
        return sky(c, around(c, 0), c.P[..., 2], [(0.0, -0.20, 0.17), (-0.27, 0.0, 0.06), (0.27, 0.0, 0.06), (-0.26, -0.40, 0.05), (0.26, -0.40, 0.05), (0.0, -0.45, 0.02), (-0.36, -0.20, 0.018), (0.36, -0.20, 0.018), (1.60, -0.10, 0.12), (-1.60, -0.10, 0.12)])
    return snug_knee(worked(N.silver_greave(), {"Greave": (shin, painted(SI_INK)), "CalfMoon": horned(0.10)}))


# ===================================================================================== Gold: beads on every ray, a finer face, pleats
LAPIS = Tone("#26365E", "#5B74AE", "#0C1326", rough=0.35, metal=0.2, streak=0.0, mottle=0.08, shine=0.1, edge=0.3)


def beaded(sides="blr", inset=0.030, r=0.020, pitch=0.052, spine=True):
    """A row of beads just inside the outline and, on a ray, a cut line down either side of its ridge."""
    def relief(c):
        side = np.minimum(c.es, 9) if "l" in sides else np.full_like(c.x, 9.0)
        foot = np.minimum(c.eb if "b" in sides else np.full_like(c.x, 9.0), c.et if "t" in sides else np.full_like(c.x, 9.0))
        along = np.where(side < foot, c.y, c.x)
        d = np.minimum(side, foot) - inset
        c.orn = ink(np.abs(np.minimum(side, foot) - inset * 2 - 0.006), 0.010)
        cut = ink(np.abs(np.abs(c.x) - 0.035), 0.008) * smooth(0.10, 0.14, np.minimum(c.eb, c.et)) * smooth(0.075, 0.09, c.es) if spine else 0.0
        c.orn = np.maximum(c.orn, cut)
        return N.beads(along, d, pitch, r) - 0.010 * c.orn
    return relief, painted(N.UNDER)


def gilt_beads(at=0.038, sides="btlr"):
    """Beads along the gold frame that already runs round a dark plate."""
    def relief(c):
        side = c.es if "l" in sides else np.full_like(c.x, 9.0)
        foot = np.minimum(c.eb if "b" in sides else np.full_like(c.x, 9.0), c.et if "t" in sides else np.full_like(c.x, 9.0))
        return N.beads(np.where(side < foot, c.y, c.x), np.minimum(side, foot) - at, 0.056, 0.021)
    return relief, None


def pleats(count=34, depth=0.030):
    """Pressed pleats, each lying over the next, with a gold thread near the hem."""
    def relief(c):
        k = c.u * count % 1
        c.fold = k
        return depth * k ** 1.5
    return relief, lambda c, h: [(0.75 * smooth(0.10, 0.0, c.fold) + 0.5 * smooth(0.93, 1.0, c.fold), Tone(N.IVORY.dark, N.IVORY.base, N.IVORY.dark, rough=0.95, metal=0, streak=0.05, mottle=0.08, shine=0, edge=0.2))]


def pleated(parts):
    for part in parts:
        if part.name in ("Jack", "CoatSleeve", "Quilt"):
            _over(part, *pleats(30 if part.name == "Jack" else 20), bare=True)
    return parts


def gold_helm():
    def mask(c):
        a, z = np.abs(c.P[..., 0]), c.P[..., 2]
        lids = np.maximum(ink(np.abs(c.eye - 0.040), 0.010), ink(np.abs(c.eye - 0.064), 0.006))
        brow = line(a, z, [(0.05, 0.02), (0.26, 0.055), (0.52, 0.0)])
        hairs = ink(np.abs(((a * 1.0 + z * 0.6) / 0.030) % 1 - 0.5) * 0.030, 0.007) * smooth(0.026, 0.016, brow)
        m, off, r = N.rays(a, z, 0.40, -0.24, 16, 0.42, 0.045)  # a small sun engraved on each cheek
        cheek = np.maximum(m * smooth(0.115, 0.105, r), ink(np.abs(r - 0.130), 0.008)) * (z < -0.08)
        beard = np.minimum.reduce([K.whorl(a, z, px, pz, 0.050, 1.7, 1) for px, pz in ((0.055, -0.535), (0.165, -0.525), (0.275, -0.510), (0.385, -0.49))])
        curls = ink(beard, 0.010) * (z < -0.455)
        nose = smooth(0.018, 0.010, np.hypot(a - 0.030, z + 0.335))
        fold = ink(line(a, z, [(0.085, -0.31), (0.16, -0.36), (0.215, -0.43)]), 0.008)
        c.orn = np.maximum.reduce([lids, 0.8 * hairs, cheek, curls, nose, 0.7 * fold])
        return -0.010 * c.orn + ridge(beard, 0.020, 0.010) * (z < -0.455)
    parts = N.gold_helm()
    for part in K._list([parts]):
        if part.name.startswith("Ray") or part.name == "Band":  # the crown sits on the skull and leans in with it
            part.moves.append(lambda p: p * np.stack([k := 0.968 - 0.30 * np.clip(p[..., 2] - 0.24, 0, 1), k, 1 + 0 * k], -1))
        if part.name.startswith("Gem"):
            part.moves.append(lambda p: p + np.array([0, 0.035, 0]))
    return worked(parts, {"Mask": (mask, painted(N.UNDER)), "Ray*": beaded("tlr", 0.024, 0.016, 0.046), "Nape": gilt_beads(0.026, "b"), "Skull": (lambda c: 0.0 * c.x, None)})


def gold_torso():
    def back(c):
        q = np.hypot(c.x, c.y - 0.5 * c.height)
        turn = np.arctan2(c.x, c.y - 0.5 * c.height)
        sun = smooth(0.150, 0.142, q)
        c.orn = np.maximum(ink(np.abs(q - 0.105), 0.010), smooth(0.05, 0.042, q)) * sun
        c.sun = sun
        return 0.034 * sun + N.beads(turn * 0.128, q - 0.128, 0.0536, 0.019) + gilt_beads()[0](c)
    parts = worked(pleated(N.gold_torso()), {"Breast": gilt_beads(), "Back": (back, lambda c, h: [(c.sun, N.GO), (c.orn, LAPIS)]), "Ray*": beaded(), "Sun": (_sun_ring, painted(LAPIS)),
                                             "Belt": (lambda c: _belt_suns(c), lambda c, h: [(c.orn, LAPIS)])})
    # a small sun on either collarbone, where the straps meet the plate
    for s in (-1, 1):
        parts.append(disc(f"Boss{s}", (s * 0.61, -0.645, 0.52), (0.12 * s, -1, 0.35), 0.125, [(1, -0.03), (1, 0.03), (0.84, 0.045), (0.5, 0.05), (0, 0.075)], N.GO, 12, relief=lambda c: N.beads(c.u * 2 * math.pi * 0.098, (c.v - 0.36) * 0.125, 0.0513, 0.018)))
    return parts


def _sun_ring(c):
    k = np.abs((c.u * 16) % 1 - 0.5) * 2
    band = smooth(0.62, 0.65, c.v) * smooth(0.86, 0.83, c.v)
    c.orn = smooth(0.45, 0.6, k) * band
    return -0.010 * c.orn


def _belt_suns(c):
    x, _, _ = every(c, 0.34)
    y = c.y - c.height / 2
    m, off, r = N.rays(x, y, 0, 0, 10, 0.55, 0.035)
    c.orn = np.maximum(m * smooth(0.080, 0.074, r), smooth(0.022, 0.016, r)) * 0 + np.maximum(ink(np.abs(np.abs(y) - 0.066), 0.010), 0)
    return -0.010 * c.orn


def gold_pauldron():
    return worked(pleated(N.gold_pauldron()), {"Ray*": beaded("blr", 0.026, 0.017, 0.048), "Sun": (_sun_ring, painted(LAPIS)), "Cap": (_neck_rays, lambda c, h: [(c.gold, N.GO)])})


def _neck_rays(c):
    """The rays run on round the back of the shoulder, inlaid where the neck leaves no room for blades."""
    th = heading(c)
    m = smooth(6.0, 5.2, np.abs((th + 22 + 14) % 28 - 14)) * (near(th, 270) < 62)
    c.gold = np.maximum(m * smooth(0.10, 0.12, c.eb), smooth(0.062, 0.052, c.eb))
    return 0.020 * c.gold


def gold_bracer():
    parts = worked(N.gold_bracer(), {"Cop": (_sun_ring, painted(LAPIS))})
    return parts


def gold_glove():
    return worked(N.gold_glove(), {"Cuff": (lambda c: _line_at(c, c.et - 0.125), painted(LAPIS)), "Back": gilt_beads(0.018)})


def _line_at(c, d, width=0.014):
    c.orn = ink(np.abs(d), width)
    return -0.010 * c.orn


def gold_cuisse():
    return worked(pleated(N.gold_cuisse(20)), {"Thigh": gilt_beads(0.030)})


def gold_greave():
    parts = worked(N.gold_greave(16), {"Greave": gilt_beads(0.042, "b"), "Knee": beaded("btlr", 0.032, 0.020, 0.052, spine=False)})
    snug_knee(parts)
    parts.append(disc("ShinSun", (0, -0.625, -0.14), (0, -1, 0.02), 0.155, [(1, -0.04), (1, 0.025), (0.88, 0.040), (0.50, 0.045), (0, 0.075)], N.GO, 14, relief=lambda c: N.beads(c.u * 2 * math.pi * 0.122, (c.v - 0.32) * 0.155, 0.0547, 0.020) - 0.012 * smooth(0.45, 0.6, np.abs((c.u * 12) % 1 - 0.5) * 2) * smooth(0.55, 0.58, c.v) * smooth(0.84, 0.81, c.v),
                      layers=lambda c, h: [(smooth(0.45, 0.6, np.abs((c.u * 12) % 1 - 0.5) * 2) * smooth(0.55, 0.58, c.v) * smooth(0.84, 0.81, c.v), LAPIS)]))
    return parts


# ===================================================================================== Platinum: two sizes of scale, an engraved chapel for a helm
PLUM_ENAMEL = Tone("#5C3A66", "#9A78A6", "#2A1830", rough=0.32, metal=0.25, streak=0.0, mottle=0.08, shine=0.1, edge=0.35)


def scaled(large, small_, seam, margin=0.075, sides="btlr"):
    """Large scales in the middle of a plate, a border of scales half their size round them, a fine rail between."""
    def relief(c):
        d = edge(c, sides)
        big = N.lattice(c, large, seam, sides) * smooth(seam, seam + 0.01, d)
        inked = c.ink * smooth(seam, seam + 0.01, d)
        fine = N.lattice(c, small_, margin * 0.55, sides) * smooth(seam, seam - 0.01, d)
        rail = np.abs(d - seam)
        c.ink = np.maximum.reduce([inked, c.ink * smooth(seam, seam - 0.01, d) * smooth(0.05, 0.06, d), ink(np.abs(rail - 0.018), 0.009)])
        c.orn = 0.65 * smooth(0.02, 0.03, rail) * smooth(seam, seam - 0.01, d) * smooth(margin * 0.62, margin * 0.72, d) * _dark_scales(c, small_)
        return big + 0.7 * fine + ridge(rail, 0.018, 0.016)
    return relief, lambda c, h: [(c.orn, PLUM_ENAMEL), (c.ink, N.PL_LINE)]


def _dark_scales(c, size):
    """Every second small scale enamelled."""
    p, q = np.floor((c.x + c.y * 0.62) / size + 0.5), np.floor((c.x - c.y * 0.62) / size + 0.5)
    return ((p + q) % 2 == 0).astype(float)


def scales(parts, plan):
    for part in parts:
        found = plan.get(part.name) or next((v for k, v in plan.items() if k.endswith("*") and part.name.startswith(k[:-1])), None)
        if found:
            _over(part, *scaled(*found), bare=True)
    return parts


def tracery(x, z, wide, foot, spring):
    """A pointed window: distance to its frame, and to the bar and the ring that fill it."""
    a = np.abs(x)
    radius = wide * 1.35
    arch = np.maximum(np.hypot(a + radius - wide, np.clip(z - spring, 0, 9)) - radius, foot - z)
    top = spring + math.sqrt(radius ** 2 - (radius - wide) ** 2)
    inner = np.minimum(a, 9) * 1.0
    ring = np.abs(np.hypot(x, z - (spring + (top - spring) * 0.36)) - wide * 0.34)
    half = np.abs(np.hypot(a - wide * 0.5 + wide * 0.62 - wide * 0.5 * 0, np.clip(z - (spring - wide * 0.55), 0, 9)) - wide * 0.62)
    lancets = np.where(z < spring - wide * 0.55, np.where(z > foot, inner, 9.0), np.where(a < wide * 0.55, half, 9.0))
    return arch, np.minimum(ring, lancets)


def platinum_helm():
    def skull(c):
        z, th = c.P[..., 2], heading(c)
        side = near(th, 0)
        x = ((th - 90 + 18) % 36 - 18) / 57.3 * 0.71
        arch, fill = tracery(x, z, 0.165, -0.38, -0.02)
        far = smooth(62, 66, side)
        windows = np.maximum(ink(np.abs(arch), 0.014), ink(fill, 0.011) * smooth(0.0, -0.01, arch)) * far
        c.glass = smooth(-0.022, -0.030, arch) * smooth(0.016, 0.024, fill) * far
        along = np.where(z < -0.12, z + 0.12, 0.86 * np.arctan2(z + 0.12, np.abs(c.P[..., 0]) + 0.42))  # up the jamb, then round the pointed arch
        jamb = _quatrefoil((along + 0.07) % 0.14 - 0.07, c.arch - 0.165, 0.045)
        vine = np.maximum(jamb, ink(np.abs(np.abs(c.arch - 0.165) - 0.050), 0.009)) * (z > -0.45) * smooth(66, 60, side)
        rows = np.maximum(ink(np.abs(z + 0.45), 0.010), ink(np.abs(z - 0.27), 0.010)) * far
        quat = _quatrefoil(((th + 9) % 18 - 9) / 57.3 * 0.70, z - 0.345, 0.045) * far
        c.orn = np.maximum.reduce([windows, 0.9 * vine, rows, quat])
        return -0.010 * c.orn - 0.012 * c.glass
    base = without(N.platinum_helm(), "Gem", "Prong", "Crest")

    def comb(u, v):  # the ridge lies on the skull from the point of the arch to the nape
        b = np.radians(52 + 122 * v)
        d = np.stack([0 * b, -np.cos(b), np.sin(b)], -1)
        k = (np.abs(d) ** 2.3).sum(-1) ** (-1 / 2.3)
        p = np.array([0, 0, 0.10]) + d * (k[..., None] * np.array([1, 0.735, 0.785]) + (0.055 * smooth(0.0, 0.14, v) * smooth(1.0, 0.72, v) - 0.030)[..., None])
        p[..., 0] = (2 * u - 1) * np.interp(v, [0, 0.12, 0.7, 1], [0.030, 0.080, 0.085, 0.012])
        return p
    base.append(K.surface("Crest", comb, 3, 10, N.PL_RIM, relief=lambda c: 0.02 * smooth(0.05, 0.0, np.abs(c.x)), thick=0.06, rims="lrbt"))
    base.append(disc("Gem", (0, -0.405, 0.810), (0, -0.50, 0.87), 0.082, [(1, -0.03), (0.96, 0.020), (0.72, 0.030), (0.62, 0.018), (0, 0.045)], N.GEM, 10, layers=lambda c, h: [(smooth(0.42, 0.38, c.v), N.PL_RIM)]))  # one stone where the ridge begins
    parts = worked(base, {"Skull": (skull, lambda c, h: [(0.85 * c.glass, PLUM_ENAMEL), (c.orn, N.PL_LINE)]), "Crest": (lambda c: _lozenges(c), painted(PLUM_ENAMEL))})
    return parts


def _quatrefoil(x, y, r):
    d = np.minimum.reduce([np.hypot(x - px * r * 0.5, y - py * r * 0.5) for px, py in ((1, 0), (-1, 0), (0, 1), (0, -1))]) - r * 0.5
    return ink(np.abs(d), 0.010)


def _lozenges(c, pitch=0.13, r=0.040):
    n = max(round(c.height / pitch), 1)
    y = ((c.v * n) % 1 - 0.5) * c.height / n
    c.orn = smooth(0.0, -0.010, np.abs(c.x) + np.abs(y) * 0.7 - r)
    return -0.010 * c.orn


def _quatre_row(c, pitch=0.17, r=0.062):
    x, _, _ = every(c, pitch)
    y = c.y - c.height / 2
    d = np.minimum.reduce([np.hypot(x - px * r * 0.5, y - py * r * 0.5) for px, py in ((1, 0), (-1, 0), (0, 1), (0, -1))]) - r * 0.5
    c.orn = smooth(0.004, -0.004, d) * smooth(0.012, 0.018, np.hypot(x, y))
    return -0.012 * c.orn


ROW = (_quatre_row, painted(PLUM_ENAMEL))


def platinum_torso():
    parts = scales(N.platinum_torso(), {"Breast": (0.235, 0.118, 0.235), "Back": (0.235, 0.118, 0.225), "Lancet*": (0.185, 0.092, 0.15, 0.06, "blr")})
    return worked(parts, {"Belt": ROW, "Strap*": ROW})


def platinum_pauldron(left=False):
    parts = scales(N.platinum_pauldron(left), {"High": (0.205, 0.103, 0.20, 0.07, "blr"), "Low": (0.18, 0.09, 0.17, 0.07, "blr")})
    parts = without(parts, "Crown") + [disc("Rose", (0, 0, 0.775), (0, 0, 1), 0.42, [(1, -0.14), (0.985, -0.085), (0.80, -0.005), (0.45, 0.045), (0, 0.060)], N.PL, 24, up=(0, 1, 0))]
    return worked(parts, {"Rose": (lambda c: _crown_leaves(c), painted(PLUM_ENAMEL))})


def _crown_leaves(c):
    """A rose of eight pointed petals over the top of the shoulder, seen from above."""
    r = np.hypot(c.P[..., 0], c.P[..., 1])
    turn = ((heading(c) + 22.5) % 45 - 22.5) / 22.5
    petal = r - 0.44 * (1 - 0.42 * np.abs(turn) ** 1.6)
    heart = np.abs(r - 0.13)
    c.orn = np.maximum.reduce([ink(np.abs(petal), 0.014), ink(np.abs(petal + 0.055), 0.008), smooth(0.045, 0.030, np.abs(turn) * r) * smooth(0.17, 0.19, r) * smooth(-0.10, -0.13, petal), ink(heart, 0.014)])
    return -0.010 * c.orn


def _limb_scales(centre, large, small_, seam, sides):
    fn, paint = scaled(large, small_, seam, 0.07, sides)

    def relief(c):
        c.x = near(heading(c), centre) / 57 * 0.6 * np.sign(c.P[..., 1 if centre == 90 else 0])
        return fn(c) + 0.016 * smooth(0.02, 0.0, np.abs(near(heading(c), centre + 180) / 57 * 0.6))
    return relief, paint


def platinum_bracer():
    parts = N.platinum_bracer()
    for part in K._list([parts]):
        if part.name == "Arm":
            _over(part, *_limb_scales(90, 0.19, 0.095, 0.185, "bt"), bare=True)
    return parts


def platinum_glove():
    return worked(N.platinum_glove(), {"Cuff": (lambda c: _quatre_row(c, 0.15, 0.052), painted(PLUM_ENAMEL))})


def platinum_cuisse():
    return scales(N.platinum_cuisse(), {"Thigh": (0.19, 0.095, 0.16)})


def platinum_greave():
    parts = N.platinum_greave()
    for part in K._list([parts]):
        if part.name == "Greave":
            _over(part, *_limb_scales(0, 0.205, 0.103, 0.20, "b"), bare=True)
    return snug_knee(parts, foot=0.015)


# ===================================================================================== Cold Iron: ice grows in from the edges
FROST = Tone("#E9F5FF", "#FFFFFF", "#9FC0DA", rough=0.55, metal=0.15, streak=0.0, mottle=0.04, shine=0.15, edge=0.6)
RIME = Tone("#CFE2F0", "#FFFFFF", "#7F9CB4", rough=0.7, metal=0.1, streak=0.0, mottle=0.08, edge=0.4)


def fern(x, y, root, tip, wide=0.55, pitch=0.055, line_=0.009):
    """One frost fern from root to tip: a stem, and side branches that lean forward and grow shorter."""
    (x0, y0), (x1, y1) = root, tip
    long = math.hypot(x1 - x0, y1 - y0)
    tx, ty = (x1 - x0) / long, (y1 - y0) / long
    t, s = (x - x0) * tx + (y - y0) * ty, np.abs(-(x - x0) * ty + (y - y0) * tx)
    s = s + 0.004 * np.sin(t * 40)
    on = (t > 0) & (t < long)
    stem = ink(s, line_ * 1.35) * on
    foot = t - 0.75 * s  # where this branch left the stem
    reach = wide * np.clip(long - foot, 0, None) * 0.55 * smooth(-0.02, 0.05, foot)
    branch = ink(np.abs((foot / pitch) % 1 - 0.5) * pitch * 0.8, line_) * (s < reach) * (foot > 0)
    twig = ink(np.abs(((t * 0.35 + s) / (pitch * 0.42)) % 1 - 0.5) * pitch * 0.42, line_ * 0.7) * (s < reach * 0.9) * (np.abs((foot / pitch) % 1 - 0.5) < 0.30) * (foot > 0)
    return np.maximum.reduce([stem, branch, 0.7 * twig])


def frosted(ferns, x=lambda c: c.x, y=lambda c: c.P[..., 2], mirror=True, chip="", keep=None):
    """Ferns on both sides of the middle, and small facets struck along the named edges."""
    def relief(c):
        px, py = x(c), y(c)
        if mirror:
            px = np.abs(px)
        c.orn = np.maximum.reduce([fern(px, py, *f) for f in ferns]) if ferns else 0.0 * c.x
        if keep:
            c.orn = c.orn * keep(c)
        c.rime = 0.0 * c.x
        h = 0.010 * c.orn
        if chip:
            h = h + facets(c, chip)
        return h
    return relief, lambda c, h: [(0.95 * c.orn, FROST), (c.rime, RIME)]


def facets(c, sides, wide=0.10, pitch=0.13):
    """Short flats struck off along an edge, one beside the next, each turned another way. Sets c.rime on every third."""
    d = edge(c, sides)
    side = np.minimum(c.es, 9.0) if "l" in sides else np.full_like(c.x, 9.0)
    along = np.where(side <= d + 1e-6, c.y, c.x)
    k = along / pitch
    n = np.floor(k)
    q = np.abs(k % 1 - 0.5) * 2
    depth = wide * (0.72 + 0.42 * np.sin(n * 2.4)) * (1 - 0.45 * q)
    c.rime = np.maximum(c.rime, 0.55 * smooth(depth, depth - 0.012, d) * (n % 3 == 0))
    tilt = ((n % 2) * 2 - 1) * (k % 1 - 0.5) * 0.020
    return (-0.030 * np.clip(1 - d / depth, 0, 1) + tilt) * (d < depth)


COLD, COLD_DEEP = replace(I.CI, rough=0.52, shine=0.22), replace(I.CI_DEEP, rough=0.54, shine=0.20)  # ice over iron, not plaster
SNOW = replace(I.FLEECE, base="#D6D0C4", light="#FBF8F0", dark="#7A7468")
SOFT = H.W.fur(replace(SNOW, base="#FBF8F0"), replace(SNOW, base="#8E8878", light="#B8B2A2"), 0.125, 0.055, even=True)  # short soft locks lying over each other, as on the wolves


def fur(name, rows, seed=5, ragged=0.085, **kw):
    """A soft band of fur: locks of every length, a ragged foot and an uneven swell, nowhere a rope."""
    turn = np.radians
    loose = lambda th: -ragged * (0.5 + 0.5 * np.sin(turn(th) * 9 + seed + 2 * np.sin(turn(th) * 4)))
    swell, more = lambda th, z: 0.026 * np.sin(turn(th) * 7 + seed + 1.7 * np.sin(turn(th) * 3)), kw.pop("bulge", lambda th, z: 0.0)
    low = kw.pop("low", None) or (lambda th: 0.0)
    return limb(name, rows, FULL, kw.pop("n", 3.4), us=kw.pop("us", 33), vs=len(rows), tone=SNOW, low=lambda th: loose(th) + low(th), bulge=lambda th, z: swell(th, z) + more(th, z), rims="b", back=True, thick=0.05, **SOFT, **kw)


def iced(parts):
    for part in K._list([parts]):
        part.tone = {id(I.CI): COLD, id(I.CI_DEEP): COLD_DEEP}.get(id(part.tone), part.tone)
    return parts


def coldiron_helm():
    turn = lambda c: heading(c) / 57.3 * 0.72
    skull = frosted([((0.52, 0.10), (0.30, 0.62), 0.55), ((0.98, 0.08), (0.92, 0.66), 0.62), ((1.42, 0.08), (1.60, 0.62), 0.60), ((2.0, 0.08), (2.05, 0.60), 0.60)], x=turn, chip="b")
    prow = frosted([((0.56, -0.58), (0.30, -0.14), 0.50), ((0.70, -0.30), (0.52, 0.00), 0.5)], chip="b", keep=lambda c: smooth(0.02, 0.05, c.slit))
    parts = worked(I.coldiron_helm(), {"Skull": skull, "Prow": prow, "Tail": frosted([((0.30, -0.50), (0.12, -0.08), 0.6), ((0.80, -0.48), (0.66, -0.05), 0.6)], chip="b")})
    return parts


def coldiron_torso():
    corner = [((0.76, 0.70), (0.52, 0.30), 0.55), ((0.80, -0.34), (0.56, 0.18), 0.52)]
    parts = worked(I.coldiron_torso(), {"Breast": frosted(corner, chip="blr"), "Back": frosted([((0.80, -0.36), (0.46, 0.20), 0.6), ((0.0, 0.58), (0.0, 0.10), 0.5)], chip="btlr"),
                                        "Fauld*": frosted([], chip="b"), "Wedge": frosted([((0.62, -0.90), (0.20, -1.22), 0.45)], chip="blr")})
    # the fleece rolls over the edge of the breastplate and stands up behind the neck
    parts = without(parts, "Fleece")
    for part in parts:  # the ward nails hang behind, on the small of the back: at the hip they stood out of the cuff
        if part.name.startswith("Nail"):
            part.moves.append(lambda p: np.stack([-p[..., 0] - 0.80, -p[..., 1] - 0.115, p[..., 2]], -1))
    under_chin = lambda th, z: -0.17 * np.clip(1.7 - near(th, 0) / 40, 0, 1)
    parts.append(fur("FleeceLow", [(0.50, 0.93, 0.60), (0.56, 1.03, 0.76), (0.68, 1.09, 0.835), (0.80, 1.05, 0.79), (0.84, 0.92, 0.66)], 7, bulge=lambda th, z: -0.13 * np.clip(1.4 - near(th, 0) / 40, 0, 1)))
    parts.append(fur("Fleece", [(0.72, 0.92, 0.64), (0.80, 1.01, 0.745), (0.92, 1.00, 0.745), (1.00, 0.88, 0.63), (0.97, 0.55, 0.42)], 5, bulge=under_chin, high=lambda th: -0.09 * np.clip(1.5 - near(th, 0) / 50, 0, 1), low=None))
    return parts


def coldiron_pauldron():
    cap = frosted([((-0.42, 0.14), (-0.18, 0.66), 0.55), ((0.42, 0.14), (0.18, 0.66), 0.55), ((0.80, 0.16), (0.66, 0.66), 0.55), ((-0.80, 0.16), (-0.66, 0.66), 0.55)], x=lambda c: around(c, 90, 0.72), mirror=False, chip="b")
    parts = worked(I.coldiron_pauldron(), {"Cap": cap, "Lame*": frosted([], chip="b")})
    parts.append(fur("Trim", [(-0.24, 0.62, 0.62), (-0.20, 0.70, 0.695), (-0.10, 0.70, 0.695), (-0.06, 0.62, 0.62)], 9, n=4, us=17))
    return parts


def coldiron_bracer():
    arm = frosted([((-0.44, -0.44), (-0.30, 0.16), 0.55), ((0.44, -0.44), (0.30, 0.16), 0.55), ((0.86, 0.32), (0.80, -0.28), 0.5), ((-0.86, 0.32), (-0.80, -0.28), 0.5)], x=lambda c: around(c, 90), mirror=False, chip="b")
    return worked(I.coldiron_bracer(), {"Vambrace": arm, "Cop": frosted([], chip="btlr")})


def coldiron_glove():
    parts = worked(I.coldiron_glove(), {"Cuff": frosted([], chip="t"), "Back": frosted([], chip="btlr")})
    return parts + [fur("CuffFur", [(0.27, 0.70, 0.70), (0.33, 0.775, 0.775), (0.43, 0.790, 0.790), (0.50, 0.70, 0.70)], 11, n=4.4, us=17), A.wrist(A.PITCH)]


def coldiron_cuisse():
    parts = I.coldiron_cuisse()
    for part in K._list([parts]):
        if part.name == "Thigh":  # its flats dip below the cloth otherwise
            part.moves.append(lambda p: p * np.array([1.035, 1.035, 1.0]))
    return worked(parts, {"Thigh": frosted([((-0.34, -0.36), (-0.10, 0.22), 0.55), ((0.60, 0.26), (0.38, -0.26), 0.55)], mirror=False, chip="btlr")})


def coldiron_greave():
    parts = worked(I.coldiron_greave(), {"Greave": frosted([((0.44, -0.56), (0.42, 0.14), 0.32), ((0.95, 0.34), (0.98, -0.40), 0.5)], x=lambda c: around(c, 0), chip="b"), "Knee": frosted([((0.60, 0.40), (0.22, 0.66), 0.5)], chip="btlr")})
    for part in K._list([parts]):
        if part.name == "Knee":  # its top edge lies down on the thigh
            part.moves.append(TUCKED)
    parts.append(fur("BootFur", [(-0.60, 0.60, 0.61), (-0.56, 0.665, 0.70), (-0.46, 0.665, 0.70), (-0.41, 0.60, 0.61)], 13, n=5, us=17))
    return parts


# ===================================================================================== Iron: struck by hand, punched, stamped
SOOT = Tone("#171514", "#4A4642", "#070606", rough=0.75, metal=0.4, streak=0.0, mottle=0.1, shine=0, edge=0.2)


def struck(c, seed=1, depth=1.0):
    """Round hammer blows of uneven size and weight that overlap like scales."""
    dish = lambda size, deep, n: -deep * np.clip(1 - (K.cells3(c.P, size, n) / 0.80) ** 2, 0, 1)
    return depth * (dish(0.170, 0.013, seed) + dish(0.095, 0.005, seed + 2) * smooth(0.4, 0.7, K.noise3(c.P, 1.9, seed)))


def punched(along, d, pitch=0.075, size=0.030):
    """A row of small triangles driven in with one punch, points one way, never quite even."""
    k = np.floor(along / pitch)
    x = (along / pitch - k - 0.5) * pitch + 0.004 * np.sin(k * 7.1)
    y = d + 0.004 * np.sin(k * 3.7)
    return smooth(0.004, -0.003, np.maximum(np.abs(x) * 1.7 + y - size * 0.55, -y - size * 0.55))


def headed(x, y, spots, seed=2):
    """Rivets no two of which are alike: square, a little turned, of uneven size."""
    rng = np.random.default_rng(seed)
    out = np.zeros_like(x)
    for cx, cy in spots:
        r, a = rng.uniform(0.030, 0.044), rng.uniform(-0.5, 0.5)
        px, py = x - cx - rng.uniform(-0.008, 0.008), y - cy - rng.uniform(-0.008, 0.008)
        q, w = px * math.cos(a) + py * math.sin(a), py * math.cos(a) - px * math.sin(a)
        d = np.maximum(np.abs(q), np.abs(w)) / r
        out = np.maximum(out, 0.034 * np.clip((1 - d) * 2.4, 0, 1) * (1 - 0.35 * d))
    return out


def smithed(seed=1, sides="b", inset=0.085, blow=1.0, spots=None, keep=None):
    """Hammer marks, a row of punches along the edge and, if asked, uneven rivets at spots(c) -> [(x, y)]."""
    def relief(c):
        k = keep(c) if keep else 1.0
        d = edge(c, sides) if sides else np.full_like(c.x, 9.0)
        side = c.es if "l" in sides else np.full_like(c.x, 9.0)
        along = np.where(side <= d + 1e-6, c.y, c.x)
        band = getattr(c, "band", 0.0 * c.x)
        c.orn = punched(along, d - inset) * (1 - band) if sides else 0.0 * c.x
        h = struck(c, seed, blow) * k * (1 - band) - 0.016 * c.orn
        if spots:
            h = h + headed(c.x, c.y, spots(c), seed)
        return h
    return relief, painted(SOOT, 0.8)


def strapwork(vertical=False):
    """Two rows of punches facing each other along an iron band."""
    def relief(c):
        c.orn = np.maximum(punched(c.x, c.eb - 0.046, 0.066, 0.026), punched(c.x, c.et - 0.046, 0.066, 0.026))
        return -0.012 * c.orn
    return relief, painted(I.IR, 0.9)


def stamp(c, x, y, r=0.155):
    """The maker's mark: a shield struck deep, a hammer standing in it over a smith's fire. Sets c.pit and c.mark."""
    px, py = c.x - x, c.y - y
    shield = K.sdf(px, py, [(-r, r), (r, r), (r, -0.15 * r), (0.62 * r, -0.75 * r), (0, -1.15 * r), (-0.62 * r, -0.75 * r), (-r, -0.15 * r)])
    hammer = np.minimum(np.maximum(np.abs(px) - 0.62 * r, np.abs(py - 0.50 * r) - 0.20 * r), np.maximum(np.abs(px) - 0.11 * r, np.abs(py + 0.10 * r) - 0.62 * r))
    horns = np.maximum(np.abs(np.hypot(px, py + 0.10 * r) - 0.62 * r) - 0.06 * r, py + 0.25 * r)
    c.pit = smooth(0.004, -0.004, shield)
    c.mark = np.maximum(smooth(0.004, -0.004, np.minimum(hammer, horns)), smooth(0.012, 0.004, np.abs(shield + 0.020))) * c.pit
    return -0.030 * c.pit + 0.030 * c.mark + ridge(shield - 0.014, 0.018, 0.012)


def iron_helm():
    quarter = lambda c: ((heading(c) + 45) % 90 - 45)

    def pot(c):
        # a wheel punched into each quarter between the bands
        x, z = quarter(replace_heading(c, 45)) / 57.3 * 0.62, c.P[..., 2] - 0.44
        r, a = np.hypot(x, z), np.arctan2(x, z)
        wheel = np.maximum(punched(a * 0.115, r - 0.115, 2 * math.pi * 0.115 / 12, 0.034), smooth(0.026, 0.016, r))
        spokes = ink(np.abs((a / (2 * math.pi) * 6) % 1 - 0.5) * 2 * math.pi / 6 * r, 0.009) * (r < 0.085) * (r > 0.034)
        c.orn = np.maximum(wheel, spokes) * (1 - c.band)
        return struck(c, 3) * (1 - c.band) - 0.016 * c.orn
    parts = worked(I.iron_helm(), {"Pot": (pot, painted(SOOT, 0.8)), "Brim": smithed(5, "b", 0.10, 0.6), "Face": smithed(7, "b", 0.075, 0.7, keep=lambda c: smooth(0.02, 0.06, c.sight)), "Nape": smithed(9, "b", 0.07, 0.7)})
    return parts


def replace_heading(c, by):
    """The same plate turned round Z, for a pattern that starts elsewhere."""
    from types import SimpleNamespace
    t = math.radians(by)
    x, y = c.P[..., 0], c.P[..., 1]
    return SimpleNamespace(P=np.stack([x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t), c.P[..., 2]], -1))


def iron_torso():
    def lame(i):
        base, _ = smithed(11 + i, "b", 0.085, 1.0, spots=lambda c: [(s * k, c.height * 0.52) for s in (-1, 1) for k in (0.30, 0.56)] if i != 2 else [])

        def relief(c):
            h = base(c)
            if i == 2:
                h = h * 1.0 + stamp(c, 0.46, 0.255, 0.128)
            else:
                c.pit = c.mark = 0.0 * c.x
            c.orn = c.orn * (1 - c.pit)
            return h
        return relief, lambda c, h: [(0.8 * c.orn, SOOT), (c.pit, SOOT), (c.mark, I.IR)]
    base = without(I.iron_torso())
    for part in base:
        if part.name == "Tally":
            part.tone = replace(I.BOARD, base="#4A382A", light="#7E6448", dark="#241810")
        if part.name.startswith("Strap"):  # the same iron bands as the cross they run into
            part.tone, part.relief = I.IR_BAND, lambda c: A.border(c, 0.022, 0.014, 0.008, "bt")[0]
    return worked(base, {"Lame0": lame(0), "Lame1": lame(1), "Lame2": lame(2), "Back": smithed(15, "btlr", 0.085), "Saltire*": strapwork(), "Strap*": strapwork(), "Tabs*": (lambda c: struck(c, 17) + _tab_punch(c), painted(SOOT, 0.8)),
                                   "Belt": (lambda c: _belt_punch(c), painted(SOOT, 0.8)), "GemRim": (lambda c: 0.0 * c.x, None)})


def _tab_punch(c):
    c.orn = punched(c.k + 9 * 0.06, c.eb - 0.065, 0.06, 0.026) * smooth(0.035, 0.05, c.gap)
    return -0.014 * c.orn


def _belt_punch(c):
    y = np.abs(c.y - c.height / 2)
    c.orn = punched(c.x, y - 0.075, 0.065, 0.026)
    return -0.010 * c.orn


def iron_pauldron():
    ring = lambda c: [(k, 0.085) for k in np.arange(-c.width / 2 + 0.12, c.width / 2, 0.29)]
    return worked(I.iron_pauldron(), {"Cap": smithed(21, "b", 0.155, 1.0, spots=ring), "Lame*": smithed(23, "b", 0.075, 0.8)})


def iron_bracer():
    return worked(I.iron_bracer(), {"Splints": (lambda c: struck(c, 25, 0.8) * c.bar + _splint_punch(c), painted(SOOT, 0.8)), "Hoop*": strapwork(), "Cop": smithed(27, "btlr", 0.075)})


def _splint_punch(c, count=16):
    """A chevron cut across every bar, three times."""
    w = c.width / count
    x = np.abs((c.u * count) % 1 - 0.5) * w
    y = (c.y - 0.8 * x - 0.22) % 0.045
    zone = smooth(0.05, 0.03, np.abs(((c.y - 0.31) % 0.34) - 0.05))
    c.orn = ink(np.abs(y - 0.022), 0.010) * zone * c.bar * smooth(0.20, 0.24, c.eb) * smooth(0.20, 0.24, c.et)
    return -0.012 * c.orn


def iron_glove():
    return worked(I.iron_glove(), {"Cuff": smithed(29, "t", 0.085, 0.8), "Back": smithed(31, "btlr", 0.055, 0.7)}) + [A.wrist(I.STRAP)]


def iron_cuisse():
    return worked(I.iron_cuisse(), {"Thigh": smithed(33, "btlr", 0.085, 1.0, spots=lambda c: [(k, c.height - 0.10) for k in (-0.25, 0.02, 0.27)])})


def iron_greave():
    return worked(I.iron_greave(), {"Splints": (lambda c: struck(c, 35, 0.8) * c.bar + _splint_punch(c), painted(SOOT, 0.8)), "Hoop*": strapwork(), "Knee": smithed(37, "btlr", 0.080, 1.0)})


# ===================================================================================== Copper: raised spirals with old green in the grooves
AGE = Tone("#4F917C", "#8CCDB6", "#1E4A3E", rough=0.82, metal=0.1, streak=0.0, mottle=0.22, shine=0, edge=0.4)
BRIGHT = replace(A.CU, base="#C87A48", light="#FFE0B8", patina_amount=0.25)


def spiral(x, y, cx, cy, r, turns=2.4, hand=1):
    return whorl(x, y, cx, cy, r, turns, hand)


def raised(fields, keep=None):
    """fields(c) -> distance to the drawn lines: they stand up bright, the ground beside them is sunk and green."""
    def relief(c):
        d = fields(c)
        k = keep(c) if keep else 1.0
        c.orn = ink(d, 0.024) * k
        c.age = smooth(0.060, 0.030, d) * (1 - ink(d, 0.026)) * k
        return (ridge(d, 0.024, 0.024) - 0.010 * smooth(0.055, 0.030, d)) * k
    return relief, lambda c, h: [(0.85 * c.age, AGE), (c.orn, BRIGHT)]


def running(c, y, pitch=0.30, r=0.115):
    """A running wave of spirals, each joined to the next."""
    x, k, n = every(c, pitch)
    p = c.width / n
    d = spiral(x, y, 0, 0, r, 2.1, 1)
    link = line(x, y, A.arched([(-p / 2, -r * 0.98), (-p * 0.28, -r * 0.9), (0, -r * 1.0), (p * 0.30, -r * 0.55), (p / 2, -r * 0.98)], 10))
    return np.minimum(d, link)


def triskele(x, y, r):
    """Three spirals round one middle."""
    return np.minimum.reduce([spiral(x, y, r * 0.56 * math.sin(a), r * 0.56 * math.cos(a), r * 0.50, 2.0, 1) for a in (0, 2 * math.pi / 3, 4 * math.pi / 3)] + [np.abs(np.hypot(x, y) - r * 1.12)])


def copper_helm():
    def skull(c):
        a = np.abs(c.x)
        d = np.minimum.reduce([spiral(a, c.y, 1.42, 0.50, 0.23, 2.6, -1), spiral(a, c.y, 0.30, 0.50, 0.115, 2.0, 1), spiral(a, c.y, 1.84, 0.62, 0.115, 2.0, 1), spiral(a, c.y, 2.13, 0.44, 0.085, 1.9, -1),
                               line(a, c.y, A.arched([(1.70, 0.30), (1.92, 0.26), (2.13, 0.34), (2.30, 0.30)], 10)),
                               line(a, c.y, A.arched([(0.30, 0.385), (0.52, 0.30), (0.80, 0.20)], 10)), line(a, c.y, A.arched([(1.42, 0.27), (1.70, 0.30), (1.86, 0.50)], 10))])
        return d
    nape = lambda c: running(c, c.y - 0.42, 0.33, 0.115)
    return worked(A.copper_helm(), {"Skull": raised(skull, lambda c: smooth(0.0, 0.05, c.et)), "Nape": raised(nape, lambda c: smooth(0.04, 0.07, c.es))})


def copper_torso():
    parts = worked(A.copper_torso(), {"Yoke*": raised(lambda c: running(c, c.y - c.height / 2, 0.23, 0.080), lambda c: smooth(0.05, 0.08, np.minimum(c.eb, c.et)))})
    return parts


def copper_pauldron(left=False):
    band = lambda c: np.minimum(running(c, c.y - 0.235, 0.33, 0.115), np.abs(c.y - 0.40))
    return worked(A.copper_pauldron(left), {"Cap": raised(band, lambda c: smooth(0.05, 0.08, c.eb))}) 


def copper_bracer():
    """The wound bar is chased with small rings, old green lying between its turns."""
    def coil(c):
        k = (c.y + c.u * 0.115) / 0.115
        d = (k % 1 - 0.5) * 0.115
        x = (c.u * 26 % 1 - 0.5) * c.width / 26
        c.orn = ink(np.abs(np.hypot(x, d) - 0.022), 0.010)
        c.age = smooth(0.036, 0.050, np.abs(d))
        return -0.010 * c.orn
    return worked(A.copper_bracer(), {"Coil": (coil, lambda c, h: [(0.9 * c.age, AGE), (0.85 * c.orn, AGE)])})


def copper_glove():
    return worked(A.copper_glove(), {"Cuff": raised(lambda c: running(c, c.y - c.height / 2, 0.22, 0.072), None)}) + [A.wrist(A.TAN)]


def copper_greave():
    def shin(c):
        x, z = around(c, 0), c.P[..., 2]
        d = np.minimum.reduce([triskele(x, z - 0.50, 0.150), spiral(x, z, 0.0, -0.30, 0.105, 2.0, 1), spiral(np.abs(x), z, 0.95, 0.02, 0.19, 2.5, -1), spiral(np.abs(x), z, 1.02, -0.36, 0.125, 2.1, 1), line(np.abs(x), z, A.arched([(0.95, -0.17), (0.80, -0.30), (0.90, -0.46), (1.02, -0.485)], 10))])
        return d
    return worked(A.copper_greave(True), {"Greave": raised(shin, lambda c: smooth(0.03, 0.05, edge(c)))})


def copper_boot():
    return worked(A.copper_boot(), {"Toe*": raised(lambda c: spiral(np.abs(c.P[..., 0]), c.P[..., 1], 0.24, -0.62, 0.135, 2.2, 1), None)})


# ===================================================================================== Obsidian: clear edges, knotted cord, beads
GLASS = Tone("#3B2F72", "#A898EC", "#120C2C", rough=0.12, metal=0.0, streak=0.0, mottle=0.18, shine=0.05, edge=0.7)
BEAD_BONE = Tone("#CFC3A6", "#F6EEDA", "#5E523A", rough=0.6, metal=0.0, streak=0.04, mottle=0.12, shine=0.1, edge=0.5)


def clear(parts):
    """Glass is dark where it is thick and clear where it runs out: the edges of every slab let violet through and end in one bright line."""
    for part in K._list([parts]):
        if part.tone is A.OB:
            _glass(part)
    return parts


def _glass(part):
    old = part.layers

    def paint(c, h):
        wave = 0.030 * (noise(c.x, c.y, 3.2, part.seed + 5) - 0.5)
        thin = smooth(0.150, 0.015, c.e + wave)
        lip = ink(np.abs(c.e - 0.020 + 0.2 * wave), 0.013)
        return [(0.80 * thin, GLASS)] + (old(c, h) if old else []) + [(0.85 * lip, A.CHIP)]
    part.layers = paint


def knotwork(c):
    """Three cords plaited flat over the band, over and under by turns. Sets c.cord."""
    y = c.y - c.height / 2
    p = c.width / max(round(c.width / 0.30), 1)
    s = c.u * c.width / p * 2 * math.pi
    top, c.cord = np.full_like(c.x, -1.0), np.zeros_like(c.x)
    wide = min(0.030, c.height * 0.15)
    for k in range(3):
        a = s + k * 2 * math.pi / 3
        d = np.abs(y - c.height * 0.27 * np.sin(a)) / np.sqrt(1 + (c.height * 0.27 * 2 * math.pi / p * np.cos(a)) ** 2)
        lay = 0.012 * np.cos(2 * a) + 0.030 * np.sqrt(np.clip(1 - (d / wide) ** 2, 0, 1)) + 0.003 * np.sin(s * 9 + y * 160)
        on = d < wide
        top = np.where(on, np.maximum(top, lay), top)
        c.cord = np.maximum(c.cord, smooth(wide, wide * 0.8, d))
    return np.where(top > -1, top + 0.012, 0.0) + 0.3 * A.border(c, 0.03, 0.016, 0.012, "bt")[0]


def bound(parts):
    for part in K._list([parts]):
        if part.name in ("Belt", "Collar", "Frame", "Bind"):
            _over(part, knotwork, lambda c, h: [(c.cord, A.CORD)], bare=True)
    return parts


def beads_on(name, path, order, r=0.052):
    """A cord strung with beads: b = bone, g = glass, s = soot. One tube whose girth is the beads."""
    n = len(order)
    girth = lambda u: r * np.maximum(0.24, np.sqrt(np.clip(1 - ((np.asarray(u, float) * n % 1 - 0.5) * 2.05) ** 2, 0, 1)) * np.take([1.0, 0.78, 0.9], (np.asarray(u, float) * n).astype(int) % 3))

    def layers(c, h):
        k = np.clip((c.v * n).astype(int), 0, n - 1)
        bead = smooth(0.94, 0.86, np.abs(c.v * n % 1 - 0.5) * 2)
        kind = np.array([{"b": 0, "g": 1, "s": 2}[q] for q in order])[k]
        return [(bead * (kind == i), tone) for i, tone in enumerate((BEAD_BONE, GLASS, A.SOOT))]
    return roll(name, path, girth, A.CORD, us=n * 4 + 1, sides=6, layers=layers)


def obsidian_helm():
    parts = without(A.obsidian_helm(), "Crown")
    # the slabs lie on the skull like scales, each tip on the root of the next: no lid, no hollow behind
    for r, (span, wide) in enumerate((((108, 170), 158), ((62, 140), 150), ((22, 92), 92))):
        parts.append(A.crown_slab(f"Crown{r}", span, 0, wide, 200 + r * 9, lift=0.020 + 0.022 * r, thick=0.050, rise=0.010))
    for part in parts:
        if part.name == "Frame":  # the cord lies against the head behind
            part.moves.append(lambda p: p * np.stack([1 - 0.012 * smooth(0.0, 0.3, p[..., 1]), 1 - 0.018 * smooth(0.0, 0.3, p[..., 1]), 1 + 0 * p[..., 2]], -1))
        if part.name == "Mask":
            _over(part, lambda c: ridge(c.slit - 0.020, 0.020, 0.020), lambda c, h: [(ink(np.abs(c.slit - 0.020), 0.017), A.CHIP)])
    return bound(clear(parts))


def obsidian_torso():
    parts = bound(clear(A.obsidian_torso()))
    for i, (x, y, z, order) in enumerate(((-0.30, -0.93, -1.22, "bgsbgb"), (-0.20, -0.945, -1.40, "gbbsgbbg"), (0.62, -0.90, -1.16, "sbgbb"), (0.52, -0.925, -1.34, "bgbsbgb"))):
        parts.append(beads_on(f"Beads{i}", [(x + 0.01, y + 0.07, -0.72), (x, y, -0.84), (x - 0.01, y - 0.01, (z - 0.84) / 2), (x, y, z)], order))
    return parts


def obsidian_pauldron(left=False):
    parts = bound(clear(A.obsidian_pauldron(left)))
    for part in parts:
        if part.name == "Tie":  # it lies on the slabs and stops at the knot behind
            part.moves.append(lambda p: np.stack([p[..., 0], np.where(p[..., 1] > 0.5, np.minimum(p[..., 1], 0.845), p[..., 1]), p[..., 2]], -1))
    # behind it is tied as in front: a second knot, two slack ends and a string of beads
    parts.append(disc("KnotHind", (0.10, 0.880, 0.16), (0, 1, 0.1), 0.095, [(1, -0.03), (0.85, 0.045), (0, 0.06)], A.CORD, 8, relief=lambda c: A.roped(c.x, c.y, 0.06, 0.012, 0.05)))
    for s, foot in ((-1, -0.20), (1, -0.13)):
        parts.append(K.ribbon(f"TieHind{s}", [(0.10 - 0.02 * s, 0.890, 0.14), (0.10 - 0.075 * s, 0.925, 0.0), (0.10 - 0.055 * s, 0.915, foot)], 0.075, A.CORD, across=(1, 0, 0), us=3, vs=2, back=True, thick=0.02, rims="b", relief=lambda c: A.roped(c.y - c.height / 2, c.x, 0.06, 0.014, 0.08), flip=True))
    for s, z in ((-1, -0.24), (1, -0.30)):
        at = (-0.05 + 0.10 * s, -0.925)
        parts.append(beads_on(f"Beads{s}", [(at[0], at[1], 0.02), (at[0], at[1] - 0.005, -0.10), (at[0], at[1], z)], "gbs" if s < 0 else "bgbb", 0.046))
    return parts


def obsidian_bracer():
    return bound(clear(A.obsidian_bracer()))


def obsidian_glove():
    return bound(clear(A.obsidian_glove())) + [A.wrist(A.PITCH)]


def obsidian_cuisse():
    return bound(clear(A.obsidian_cuisse()))


def obsidian_greave():
    parts = bound(clear(A.obsidian_greave()))
    return parts + [beads_on("Beads", [(0.42, -0.74, 0.08), (0.44, -0.765, -0.05), (0.44, -0.75, -0.24)], "bgsb", 0.044)]


def obsidian_boot():
    return clear(A.obsidian_boot())


# =====================================================================================
BUILDERS = {
    "Adamantine": dict(Helm=adamantine_helm, Torso=adamantine_torso, Pauldron=adamantine_pauldron, Bracer=adamantine_bracer, Glove=adamantine_glove, Cuisse=adamantine_cuisse, Greave=adamantine_greave, Boot=C.adamantine_boot),
    "CrimsonSteel": dict(Helm=crimson_helm, Torso=crimson_torso, Pauldron=crimson_pauldron, Bracer=crimson_bracer, Glove=crimson_glove, Cuisse=crimson_cuisse, Greave=crimson_greave, Boot=C.crimson_boot),
    "Silver": dict(Helm=silver_helm, Torso=silver_torso, Pauldron=silver_pauldron, PauldronL=lambda: silver_pauldron(True), Bracer=silver_bracer, Glove=silver_glove, Cuisse=silver_cuisse, Greave=silver_greave, Boot=N.silver_boot),
    "Gold": dict(Helm=gold_helm, Torso=gold_torso, Pauldron=gold_pauldron, Bracer=gold_bracer, Glove=gold_glove, Cuisse=gold_cuisse, Greave=gold_greave, Boot=N.gold_boot),
    "Platinum": dict(Helm=platinum_helm, Torso=platinum_torso, Pauldron=platinum_pauldron, PauldronL=lambda: platinum_pauldron(True), Bracer=platinum_bracer, Glove=platinum_glove, Cuisse=platinum_cuisse, Greave=platinum_greave, Boot=N.platinum_boot),
    "ColdIron": dict(Helm=coldiron_helm, Torso=coldiron_torso, Pauldron=coldiron_pauldron, Bracer=coldiron_bracer, Glove=coldiron_glove, Cuisse=coldiron_cuisse, Greave=coldiron_greave, Boot=I.coldiron_boot),
    "Iron": dict(Helm=iron_helm, Torso=iron_torso, Pauldron=iron_pauldron, Bracer=iron_bracer, Glove=iron_glove, Cuisse=iron_cuisse, Greave=iron_greave, Boot=I.iron_boot),
    "Copper": dict(Helm=copper_helm, Torso=copper_torso, Pauldron=copper_pauldron, PauldronL=lambda: copper_pauldron(True), Bracer=copper_bracer, Glove=copper_glove, Cuisse=A.copper_cuisse, Greave=copper_greave, Boot=copper_boot),
    "Obsidian": dict(Helm=obsidian_helm, Torso=obsidian_torso, Pauldron=obsidian_pauldron, PauldronL=lambda: obsidian_pauldron(True), Bracer=obsidian_bracer, Glove=obsidian_glove, Cuisse=obsidian_cuisse, Greave=obsidian_greave, Boot=obsidian_boot),
}
BUILDERS = {metal: {piece: shut(build) if piece in ("Cuisse", "Greave") else waisted(build) if piece == "Torso" else build for piece, build in pieces.items()} for metal, pieces in BUILDERS.items()}
BUILDERS["ColdIron"] = {piece: (lambda b=build: iced(b())) for piece, build in BUILDERS["ColdIron"].items()}
DRAPES = {metal: source.DRAPES[metal] for source in (A, I, C, N) for metal in source.DRAPES if metal in BUILDERS}
HEMS = {"Adamantine": ("ArmingSkirtStep", "#CB9670"), "Platinum": ("ArmingSkirtLace", "#A871B2"), "Gold": ("ArmingSkirtPleat", "#E4D8BA")}  # skirts with this metal's own hem; the first two maps are darker, so their dye is paler
DRAPES = {metal: [HEMS[metal] if kind == "ArmingSkirt" and metal in HEMS else (kind, tint) for kind, tint in cloths] for metal, cloths in DRAPES.items()}
HINGES = {name: hinge for source in (A, I, C, N) for name, hinge in source.HINGES.items() if name.removesuffix("Helm") in BUILDERS}
_T = S.tables(BUILDERS)
ITEMS, UNIT_OF, MAP_SIZE, MIRRORED, LEFT_ONLY = _T.items, _T.unit, _T.size, _T.mirrored, _T.left
