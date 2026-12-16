"""Forged armour: one set per smithing metal, each with its own silhouette.

Purpose: copper to adamantine no longer share one recoloured harness. Every
metal gets a set that reads as its own culture and weight class, slimmed to be
strapped on over the drawn underarmour (helm, torso, pauldrons, bracers,
gloves, greaves, boots). Each set carries gem sockets ("Gem" family = the
"_Tint" mesh), coloured in the game by the gem set into the piece. Cloth is
the real cloth system (DRAPES).
Dependencies: forge.py, armour_gothic.py, armour_fantasy.py, armour_kit.py.
Public API: ITEMS, UNIT_OF, HINGES, MAP_SIZE, LEFT_ONLY, MIRRORED, SETS, DRAPES.
"""
from __future__ import annotations

import math

import fitting
import forge
from armour_fantasy import ARCH, spike, tatters, tufts, wall
from armour_gothic import BOXY, COVER, H, RIDGE

R = 0.57  # helm radius around a unit head
LEATHER, DARK, STRAPS = "Leather#7A5A40", "Leather#4A3A2E", "Leather#5E4632"
FUR_GREY, FUR_DARK = "Cloth#6A645C", "Cloth#3A2E24"
WINE, BLACK, LINEN, VELVET = "Cloth#6E2626", "Cloth#22201E", "Cloth#C8BCA4", "Cloth#3A1A22"
GEM = "Gem"  # pale and tinted in the game by the socketed gem (dark when the socket is empty)
GEM_SCALE = 1.5  # sockets read from across a fight
SQUARE = [(-0.5, -0.012), (0.5, -0.012), (0.5, 0.012), (-0.5, 0.012)]


# --- shared shapes, with the family passed in ---
def shell(name, family, profile, segments=16):
    covered = [(max(r, COVER) if r > 0.4 and -0.5 <= z <= 0.5 else r, z) for r, z in profile]
    return forge.lathe(name, family, covered, segments, square=BOXY)


def lame(name, family, z_top, z_bottom, r_top, r_bottom):
    return shell(name, family, [(r_top - 0.03, z_top), (r_top, z_top - 0.02), (r_bottom, z_bottom + 0.02), (r_bottom - 0.015, z_bottom), (r_bottom - 0.04, z_bottom)])


def band(name, family, z, r, height=0.05):
    return shell(name, family, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)])


def rib(name, family, points, out=(0, -1, 0), scales=None):
    first, last = points[0], points[-1]
    along = (last[0] - first[0], last[1] - first[1], last[2] - first[2])
    ox, oy, oz = out
    side = (along[1] * oz - along[2] * oy, along[2] * ox - along[0] * oz, along[0] * oy - along[1] * ox)
    return forge.sweep(name, family, RIDGE, points, scales or [(0.6, 0.5)] + [(1, 1)] * (len(points) - 2) + [(0.6, 0.5)], side=side)


_FACING = {"front": (90, 0, 0), "back": (-90, 0, 0), "out": (0, 90, 0), "in": (0, -90, 0), "up": (0, 0, 0)}


def dome(name, family, at, radius, facing, height=0.05, segments=10):
    """A domed disc (boss, cop, chest disc) facing -Y ("front"), +Y ("back"), +X ("out") or an
    angle in degrees round Z from the front."""
    d = forge.lathe(name, family, [(0, height), (radius * 0.5, height * 0.85), (radius * 0.9, height * 0.35), (radius, 0.0), (radius * 0.9, -0.02), (0, -0.02)], segments)
    return forge.place(d, at=at, rot=_FACING[facing] if isinstance(facing, str) else (90, 0, facing))


def socket(name, rim, at, radius, facing="front"):
    """A gem set in a raised bezel. The stone is the tinted mesh."""
    radius *= GEM_SCALE
    return [dome(name + "Bezel", rim, at, radius * 1.35, facing, 0.03, 10),
            dome(name, GEM, tuple(a + b for a, b in zip(at, {"front": (0, -0.02, 0), "back": (0, 0.02, 0), "out": (0.02, 0, 0), "in": (-0.02, 0, 0), "up": (0, 0, 0.02)}[facing])),
                 radius, facing, radius * 0.7, 8)]


def strap_x(name, family, front, z_top, z_bottom, width=0.08):
    """Two straps crossing on the chest (or back)."""
    sec = [(-width / 2, -0.012), (width / 2, -0.012), (width / 2, 0.012), (-width / 2, 0.012)]
    return [forge.sweep(f"{name}{s}", family, sec, [(-s * 0.42, front, z_top), (0, front - 0.012, (z_top + z_bottom) / 2), (s * 0.42, front, z_bottom)], side=(0.7, 0, s * 0.7))
            for s in (-1, 1)]


def vambrace(family, top=0.3, bottom=-0.42):
    return [shell("Vambrace", family, [(H - 0.03, bottom), (H - 0.02, bottom + 0.17), (H + 0.005, top - 0.12), (H - 0.01, top)])]


def gauntlet(family, cuff_top=1.0, flare=0.03, knuckles=2):
    parts = [shell("Hand", family, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
             shell("Cuff", family, [(H - 0.03, 0.4), (H + 0.01, 0.6), (H + 0.01 + flare, cuff_top), (H - 0.01 + flare, cuff_top), (H - 0.04, 0.6)])]
    for i in range(knuckles):
        parts.append(lame(f"Knuckle{i}", family, -0.05 + i * 0.25, -0.3 + i * 0.22, H + 0.01, H + 0.02))
    return parts


def glove(family, cuff=0.85):
    return [shell("Hand", family, [(H * 0.6, -0.56), (H - 0.03, -0.4), (H, 0.1), (H - 0.02, 0.5)]),
            shell("Cuff", family, [(H - 0.03, 0.4), (H + 0.01, 0.55), (H + 0.03, cuff), (H + 0.01, cuff), (H - 0.04, 0.55)])]


def shin(family, top=0.36):
    return [shell("Greave", family, [(H - 0.05, -0.46), (H - 0.03, -0.25), (H + 0.01, top - 0.16), (H - 0.02, top)])]


def boot(family, sole=DARK, toe=1.0, point=0.0):
    """Round boot; `toe` stretches the foot, `point` draws the toe out to a tip."""
    stations = [(0.58, 1, 1), (0.0, 1, 1), (-0.5 * toe, 0.95, 0.8), (-0.85 * toe, 0.8, 0.55), (-0.97 * toe, 0.5, 0.3), (-1.0 * toe - point, 0, 0)]
    upper = forge.sweep("Upper", family, ARCH, [(0, y, -0.5 * (1 - sz)) for y, _, sz in stations], [(sx, sz) for _, sx, sz in stations], side=(1, 0, 0))
    tread = forge.sweep("Sole", sole, [(-H, -0.58), (H, -0.58), (H, -0.5), (-H, -0.5)], [(0, 0.6, 0), (0, -0.5, 0), (0, -0.98 * toe, 0)], [(1.02, 1), (1, 1), (0.6, 1)], side=(1, 0, 0))
    return [upper, tread]


def cuff_top(name, family, z0, z1, flare=0.06):
    return shell(name, family, [(H - 0.01, z0), (H + 0.02, z0 + 0.02), (H + 0.02 + flare, z1), (H + flare, z1)])


def scales_rows(prefix, family, rows, front, width=0.9, z_top=0.4, step=0.12, size=0.075, out=(0, -1, 0)):
    """Rows of overlapping scales on the front of a plate, each a small rounded tile."""
    parts = []
    for r in range(rows):
        n = int(width / (size * 1.6))
        for i in range(n):
            x = (i + 0.5 + (r % 2) * 0.5) / n * width - width / 2
            if abs(x) > width / 2:
                continue
            z = z_top - r * step
            tile = forge.lathe(f"{prefix}{r}_{i}", family, [(0, 0.02), (size * 0.8, 0.015), (size, 0.0), (0, -0.004)], 6)
            parts.append(forge.place(tile, at=(x, front - 0.004 * r, z), rot=(80, 0, 0), scale=(0.8, 1.3, 1)))
    return parts


def helm_skull(name, family, top=0.76, segments=20, low=-0.05):
    """A domed skull that follows the Roblox head (helms must not read as cones, nor as pots: the
    crown is a full dome). armour_kit.squared() then eases it towards the head's rounded square."""
    return forge.lathe(name, family, [(R, low), (R, 0.24), (R * 0.97, 0.38), (R * 0.88, 0.51), (R * 0.72, 0.63 + (top - 0.76)), (R * 0.45, top - 0.035), (R * 0.2, top - 0.006), (0, top)], segments)


def neck(name, family, r=R + 0.03):
    """The helm's lower edge: it stops on the shoulders, it never hangs into the torso."""
    return forge.lathe(name, family, [(r - 0.04, -0.3), (r, -0.33), (r + 0.03, -0.5), (r - 0.01, -0.5)], 16)




# =====================================================================================
# The metal sets. Each is a culture of Elysium and a weight class, finished to the Wall Paladin's
# standard: a silhouette of its own, a centrepiece with the gem socket, a back piece, layered and
# trimmed plates. Flowing cloth is the real cloth (DRAPES).
# Gem sockets ("Gem" = the _Tint mesh) take the colour of the socketed gem, dark when empty.
# =====================================================================================
import armour_kit as kit  # noqa: E402  (after the shared shapes above: armour_kit uses them)

FRONT, BACK = -(H + 0.03), H + 0.03


F = R + 0.03  # how far a face plate stands off the head
# Each metal's shell (design thread, Dec 16): crown = the dome's share of the helm's height, top =
# the helm's top, bulge = the dome's shape, square = footprint exponent, taper = chin width as a
# share of the brow's, width = footprint scale. The brow band sits where the dome starts.
SHELLS = {
    "Copper": dict(crown=0.42, top=0.60, bulge=2.8, taper=0.85),
    "Steel": dict(crown=0.42, top=0.70, bulge=2.8, taper=0.80),
    "ColdIron": dict(crown=0.40, top=0.70, bulge=2.6, taper=0.90),
    "CrimsonSteel": dict(crown=0.38, top=0.68, bulge=3.0, taper=0.90),
    "Mithral": dict(crown=0.50, top=0.80, bulge=2.3, taper=0.85, lean=0.03),
    "Adamantine": dict(crown=0.28, top=0.66, bulge=5.0, taper=1.0, square=4.5, width=1.035),
    "Silver": dict(crown=0.48, top=0.74, bulge=2.8, taper=0.88),
    "Gold": dict(crown=0.42, top=0.70, bulge=2.8, taper=0.92),
    "Obsidian": dict(crown=0.40, top=0.64, bulge=2.6, taper=0.90, segments=8),
    "Platinum": dict(crown=0.50, top=0.80, bulge=2.3, taper=0.85, width=0.985),
}


def brow_of(metal):
    """Where the metal's dome starts (and its brow band sits)."""
    spec = SHELLS[metal]
    return spec["top"] - spec["crown"] * (spec["top"] + 0.5)


def flat(b, reach=F):
    return [(-0.5, reach, reach), (b, reach, reach)]


def great_shell(metal, family, trim, a=62, base=True, band=True):
    """What every forged helm shares: the metal's dome on a straight band, the back and sides down
    to a flush lower edge at z -0.5 (no lip, no collar), a brow band, a base band round the back."""
    spec, b = SHELLS[metal], brow_of(metal)
    segments = spec.get("segments", 32)
    parts = [kit.helm_dome("Skull", family, b, spec["top"], spec["bulge"], segments=segments, lean=spec.get("lean", 0.0)),
             wall("Back", family, a, 360 - a, -0.5, b - 0.04, R, 24 if segments > 8 else 6)]
    if band:
        parts.append(kit.hband("Brow", trim, b, R + 0.036, 0.045))
    if base:
        parts.append(wall("Base", trim, a, 360 - a, -0.5, -0.44, R + 0.014, 24))
    return parts


def comb(family, metal, rise=0.0):
    """A low ridge over the crown, following the metal's dome."""
    spec, b = SHELLS[metal], brow_of(metal)
    pts = []
    for y in (-0.52, -0.44, -0.32, -0.16, 0.0, 0.16, 0.32, 0.44, 0.52):
        t = max(0.0, 1 - (abs(y) / R) ** spec["bulge"]) ** (1 / spec["bulge"])
        pts.append((0, y + spec.get("lean", 0.0) * t * t, b + (spec["top"] - b) * t - 0.012 + rise * 0.3 * t))
    return rib("Comb", family, pts, out=(0, 0, 1))


def breaths(a0, step, count, z0, z1, half=1.6, sides=(-1, 1)):
    """Cuts for upright breath slots either side of the face."""
    return [(z0, z1, s * (a0 + step * i) - half, s * (a0 + step * i) + half) for s in sides for i in range(count)]


# ---------- COPPER: Wayfarer's Bronze. The caravan guards of the Gilded Path.
# Smithing: BEATEN cold from sheet with a round hammer. Everything is a shallow bowl or a disc
# with a rolled rim; nothing is flat, nothing has a sharp corner; big dome rivets and leather
# straps hold it together. Motif: the beaten disc with a spiral.
CU = "Copper"
CU_CLOTH = "Cloth#8A4A2E"
TORSO_ROUND, TORSO_SIDE_ROUND, ARM_ROUND = (0.8, 1.0), (0.625, 1.0), (0.85, 1.0)  # body parts are not cubes: keeps a disc round on them
_NORMAL = {"front": (0, -1, 0), "back": (0, 1, 0), "out": (1, 0, 0), "in": (-1, 0, 0)}


def moved(obj, by):
    for v in obj.data.vertices:
        v.co.x, v.co.y, v.co.z = v.co.x + by[0], v.co.y + by[1], v.co.z + by[2]
    return obj


def focus(at, radius=0.05, facing="front"):
    """A sunk core of light: a dark bed with the tinted stone low in it."""
    n = _NORMAL[facing]
    return [dome("FocusBed", BLACK, at, radius, facing, 0.004, 10), dome("Focus", GEM, tuple(a + k * 0.004 for a, k in zip(at, n)), radius * 0.72, facing, 0.012, 10)]


def beaten_disc(prefix, family, at, radius, facing="front", height=0.06, spiral=True, studs=8, stretch=(1.0, 1.0), rim="Brass", core=None):
    """Copper's motif: a bowl beaten up from sheet, its rim rolled, a spiral chased from the centre,
    dome rivets round the edge. facing = front, back, out, in or an angle round the head.
    core = None (a boss), "gem" (the socket) or "focus" (a sunk core of light)."""
    rot = _FACING[facing] if isinstance(facing, str) else (90, 0, facing)
    scale = (stretch[0], stretch[1], 1.0)
    profile = [(0.0, 1.0), (0.5, 0.85), (0.9, 0.35), (1.0, 0.0)]

    def rise(rho):  # the bowl's height at radius rho
        t = min(1.0, rho / radius)
        for (t0, h0), (t1, h1) in zip(profile, profile[1:]):
            if t <= t1:
                return height * (h0 + (h1 - h0) * (t - t0) / (t1 - t0))
        return 0.0

    local = [forge.lathe(prefix, family, [(radius * t, height * h) for t, h in profile] + [(radius * 0.9, -0.02), (0, -0.02)], 20),
             forge.arc(prefix + "Rim", rim, radius, 0, 360, [(math.cos(a) * 0.02 + 0.006, math.sin(a) * 0.02) for a in (math.pi / 3 * k for k in range(6))], 20)]
    if spiral:
        pts = []
        for i in range(34):
            rho, turn = radius * (0.16 + 0.56 * i / 33), 2 * math.pi * 2.5 * i / 33
            pts.append((math.cos(turn) * rho, math.sin(turn) * rho, rise(rho) - 0.002))
        local.append(forge.sweep(prefix + "Spiral", rim, [(-0.004, -0.02), (0.034, 0.0), (-0.004, 0.02)], pts, [(0.4, 0.4)] + [(1, 1)] * 32 + [(0.4, 0.4)], side=(0, 0, 1)))
    for i in range(studs):
        a = 2 * math.pi * (i + 0.5) / studs
        stud = forge.lathe(f"{prefix}Stud{i}", rim, [(0, 0.02), (0.016, 0.015), (0.026, 0.0), (0, -0.004)], 6)
        local.append(moved(stud, (math.cos(a) * radius * 0.8, math.sin(a) * radius * 0.8, rise(radius * 0.8) - 0.004)))
    parts = [forge.place(o, at=at, rot=rot, scale=scale) for o in local]
    if isinstance(facing, str):
        tip = tuple(a + k * height for a, k in zip(at, _NORMAL[facing]))
        if core == "gem":
            parts += socket("Gem", rim, tip, radius * 0.11, facing)
        elif core == "focus":
            parts += focus(tip, radius * 0.3, facing)
        else:
            parts.append(dome(prefix + "Boss", rim, tip, radius * 0.16, facing, radius * 0.1, 8))
    return parts


def phrygian(family, base=0.43, size=0.96, name="Peak"):
    """The bowl drawn up into a Phrygian peak: it leans forward and ends in a round tip."""
    line = [(0.12, 0.0, 0.34, 0.3), (0.0, 0.1, 0.28, 0.25), (-0.14, 0.17, 0.21, 0.19), (-0.27, 0.16, 0.17, 0.16), (-0.35, 0.1, 0.13, 0.12), (-0.385, 0.06, 0.07, 0.06), (-0.39, 0.05, 0, 0)]
    round8 = [(math.cos(a), math.sin(a)) for a in (math.pi / 4 * k for k in range(8))]
    return forge.sweep(name, family, round8, [(0, y * size, base + z * size) for y, z, _, _ in line], [(sx * size, sy * size) for _, _, sx, sy in line], side=(1, 0, 0))


STD_SHIRT = [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]


def jerkin(family):
    return shell("Jerkin", family, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])


def robe(cloth, binding, style="open"):
    """The Arcane cut's body in the metal's cloth tint, cut the way the metal's people wear it:
    "open" (front edges bound in the metal), "wrap" (a belted wrap tunic, one bound edge crossing
    the chest), "coat" (a fitted coat closed down the centre with studs), "habit" (a plain habit
    with a deep cowl) or "stole" (a straight stole with square ends over the robe)."""
    parts = [shell("Robe", cloth, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    if style == "wrap":
        parts.append(strap("Binding", binding, (-0.34, FRONT - 0.004, 0.5), (0.46, FRONT - 0.004, -0.4), 0.05))
    elif style == "coat":
        parts.append(kit.block("Binding", binding, (0, FRONT - 0.008, 0.46), (0, FRONT - 0.008, -0.5), (0.03, 0.01), side=(1, 0, 0), c=0.3))
        parts += kit.rivets("Stud", binding, [(0, FRONT - 0.02, z) for z in (0.02, -0.12, -0.26, -0.4)], 0.024)
    elif style == "habit":
        parts.append(shell("Cowl", cloth, [(0.36, 0.5), (0.5, 0.49), (H + 0.05, 0.45), (H + 0.065, 0.38), (H + 0.05, 0.31), (H + 0.01, 0.29)]))
    elif style == "stole":
        for s in (-1, 1):
            parts.append(kit.block(f"Stole{s}", binding, (s * 0.24, FRONT - 0.008, 0.48), (s * 0.24, FRONT - 0.008, -0.34), (0.08, 0.012), side=(1, 0, 0), c=0.04))
    else:
        for s in (-1, 1):
            parts.append(kit.block(f"Binding{s}", binding, (s * 0.05, FRONT - 0.01, 0.46), (s * 0.1, FRONT - 0.01, -0.5), (0.02, 0.012), side=(1, 0, 0), c=0.3))
    return parts


def skirt(name, family, bottom=-0.86, flare=0.07, trim=None, top=-0.42):
    """A short rigid skirt from the belt: the Arcane tunics that end above the knee."""
    r = H + 0.02 + flare
    parts = [forge.lathe(name, family, [(H + 0.004, top + 0.02), (H + 0.02, top), (r, bottom), (r - 0.02, bottom - 0.01)], 16, square=BOXY)]
    if trim:
        parts.append(forge.lathe(name + "Hem", trim, [(r - 0.004, bottom + 0.06), (r + 0.012, bottom + 0.05), (r + 0.012, bottom), (r - 0.01, bottom - 0.012)], 16, square=BOXY))
    return parts


def toe_cap(family):
    stations = [(-0.5, 0.97, 0.82), (-0.85, 0.83, 0.58), (-0.97, 0.53, 0.33), (-1.02, 0, 0)]
    return forge.sweep("ToeCap", family, ARCH, [(0, y, -0.5 * (1 - sz)) for y, _, sz in stations], [(sx, sz) for _, sx, sz in stations], side=(1, 0, 0))


def strap(name, family, a, b, width=0.08):
    """A flat strap from a to b lying on the front or back face."""
    dx, dz = b[0] - a[0], b[2] - a[2]
    return forge.sweep(name, family, [(-width / 2, -0.012), (width / 2, -0.012), (width / 2, 0.012), (-width / 2, 0.012)], [a, b], side=(dz, 0, -dx))


def copper_helm(cut="Str"):
    """One raised bowl with a forward-leaning Phrygian peak and a rolled rim. Strength: closed over
    the face and cut with a deep T, a neck guard, temple discs. Dexterity: the same bowl open-faced
    with round cheek discs. Arcane: the bowl beaten out into a wide dished hat."""
    b, spec = brow_of("Copper"), SHELLS["Copper"]
    if cut == "Arc":
        parts = kit.cloth_cap(CU_CLOTH, top=0.56) + [
            kit.helm_dome("SoftBowl", CU, 0.3, 0.56, 2.6, low=0.2, segments=24),
            forge.lathe("SoftBrim", CU, [(R - 0.02, 0.25), (R + 0.18, 0.19), (R + 0.33, 0.2), (R + 0.37, 0.235), (R + 0.39, 0.22), (R + 0.36, 0.19), (R + 0.18, 0.165), (R - 0.02, 0.22)], 24),
            kit.hband("SoftRoll", "Brass", 0.27, R + 0.012, 0.04, 24), phrygian(CU, 0.44, 0.8, "SoftPeak")]
        parts += kit.rivets("SoftStud", "Brass", [(math.sin(math.radians(a)) * (R + 0.2), -math.cos(math.radians(a)) * (R + 0.2), 0.2) for a in range(15, 360, 30)], 0.026, "up")
        return parts + socket("Gem", "Brass", (0, -(R + 0.02), 0.34), 0.024)
    skull = [kit.helm_dome("Skull", CU, b, spec["top"], spec["bulge"]), phrygian(CU), kit.hband("Brow", "Brass", b, R + 0.036, 0.05)]
    if cut == "Dex":
        parts = skull + [wall("Back", CU, 72, 288, -0.24, b - 0.04, R, 24), wall("NapeRoll", "Brass", 72, 288, -0.27, -0.21, R + 0.018, 24)]
        for s in (-1, 1):
            a = math.radians(s * 56)
            parts += beaten_disc(f"Cheek{s}", CU, (math.sin(a) * (R + 0.01), -math.cos(a) * (R + 0.01), -0.1), 0.2, s * 56, 0.04, spiral=False, studs=6)
        return parts + socket("Gem", "Brass", (0, -(R + 0.045), b), 0.022)
    face = [(-0.5, F, F), (-0.1, F + 0.03, F), (b, F, F)]
    cuts = [(-0.02, 0.09, 6, 38), (-0.02, 0.09, -38, -6), (-0.5, -0.13, -7.5, 7.5)]
    parts = skull + [wall("Back", CU, 62, 298, -0.5, b - 0.04, R, 24)] + kit.face("Face", CU, 62, face, 1.2, cuts, notches=kit.cheek_line(30, rise=0.2))
    parts.append(kit.visor("Nasal", "Brass", 62, face, 1.2, 0.012, zs=[-0.13, b - 0.02], span=(-4.5, 4.5), thick=0.03, n=2))
    for s in (-1, 1):  # a rolled edge down each cheek piece, a small disc at each temple
        parts.append(kit.visor(f"CheekEdge{s}", "Brass", 62, face, 1.2, 0.008, zs=[-0.5, -0.3, -0.13], span=(min(s * 7.5, s * 11), max(s * 7.5, s * 11)), thick=0.03, n=2))
        a = math.radians(s * 84)
        parts += beaten_disc(f"Temple{s}", CU, (math.sin(a) * (R + 0.01), -math.cos(a) * (R + 0.01), -0.04), 0.13, s * 84, 0.03, spiral=False, studs=6)
    parts += [wall("NeckGuard", CU, 105, 255, -0.5, -0.4, R + 0.07, 12), wall("NeckGuardEdge", "Brass", 105, 255, -0.5, -0.47, R + 0.085, 12),
              wall("NeckGuardStep", CU, 100, 260, -0.42, -0.34, R + 0.035, 12)]
    return parts + socket("Gem", "Brass", (0, -(R + 0.045), b), 0.022)


GIRDLE = [(-0.8, 0.1, 0.03, 0.07), (-0.74, 0.26, 0.04, 0.12), (-0.62, 0.4, 0.04, 0.17), (-0.48, 0.47, 0.04, 0.19), (-0.34, 0.48, 0.03, 0.15), (-0.22, 0.44, 0.02, 0.06)]


def copper_torso(cut="Str"):
    """Strength: a great breast disc and a back disc held by four straps over a jerkin, a beaten
    girdle bowl, hip discs. Dexterity: one breast disc on the jerkin. Arcane: a small disc as the
    frame of the focus, on a robe bound in copper studs."""
    if cut == "Arc":
        parts = robe(CU_CLOTH, "Brass", "wrap") + skirt("Skirt", CU_CLOTH, -0.9, 0.09, "Brass") + beaten_disc("Pectoral", CU, (0, FRONT - 0.006, 0.2), 0.17, "front", 0.04, spiral=False, studs=8, stretch=TORSO_ROUND, core="focus")
        parts += [strap(f"Cord{s}", STRAPS, (s * 0.07, FRONT - 0.004, 0.32), (s * 0.3, FRONT, 0.5), 0.035) for s in (-1, 1)]
        parts.append(band("Sash", STRAPS, -0.38, H + 0.012, 0.09))
        for s in (-1, 1):
            parts += beaten_disc(f"SashDisc{s}", CU, (s * 0.3, FRONT - 0.012, -0.38), 0.085, "front", 0.03, spiral=False, studs=0, stretch=TORSO_ROUND)
        return parts
    parts = [jerkin(LEATHER)]
    if cut == "Dex":
        parts += beaten_disc("Disc", CU, (0, FRONT - 0.006, 0.16), 0.25, "front", 0.06, studs=8, stretch=TORSO_ROUND, core="gem")
        parts += [strap("Strap", STRAPS, (-0.44, FRONT + 0.004, 0.46), (0.44, FRONT + 0.004, -0.14)), strap("StrapBack", STRAPS, (-0.44, BACK - 0.004, 0.46), (0.44, BACK - 0.004, -0.14))]
        parts += kit.buckle_belt("Belt", STRAPS, CU) + kit.pouch("Pouch", LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + beaten_disc("BeltDisc", CU, (0.3, FRONT - 0.014, -0.38), 0.085, "front", 0.03, spiral=False, studs=0, stretch=TORSO_ROUND)
    parts += beaten_disc("Disc", CU, (0, FRONT - 0.006, 0.14), 0.36, "front", 0.08, studs=10, stretch=TORSO_ROUND, core="gem")
    parts += beaten_disc("BackDisc", CU, (0, BACK + 0.006, 0.14), 0.25, "back", 0.06, studs=8, stretch=TORSO_ROUND)
    for s in (-1, 1):  # four straps: two over the shoulders, two round the ribs
        parts += [strap(f"ShoulderStrap{s}", STRAPS, (s * 0.2, FRONT + 0.004, 0.36), (s * 0.4, FRONT + 0.004, 0.5)), strap(f"ShoulderStrapBack{s}", STRAPS, (s * 0.12, BACK - 0.004, 0.32), (s * 0.38, BACK - 0.004, 0.5))]
    parts.append(band("RibStrap", STRAPS, 0.14, H + 0.004, 0.07))
    parts += [kit.curved_plate("Girdle", CU, GIRDLE, 2.0), kit.conduit("GirdleRoll", [kit.plate_point(GIRDLE, t / 4, -0.22, lift=0.004) for t in range(-4, 5)], radius=0.02, family="Brass"),
              band("Belt", STRAPS, -0.34, H + 0.006, 0.1)]
    parts += kit.rivets("GirdleStud", "Brass", [kit.plate_point(GIRDLE, t, -0.44, lift=0.0) for t in (-0.7, 0.0, 0.7)], 0.034)
    for s, facing in ((-1, "in"), (1, "out")):
        parts += beaten_disc(f"Hip{s}", CU, (s * (H + 0.03), 0.0, -0.4), 0.3, facing, 0.05, spiral=False, studs=6, stretch=TORSO_SIDE_ROUND)
    return parts + kit.tassets("Pteruges", STRAPS, CU, rows=1, back=True, step=0.11)


def spaulder(prefix, family, trim, reach=0.13, bottom=0.0, top=0.66):
    """One broad plate over the shoulder and down the arm, its lower edge trimmed (no stacked lames)."""
    return [shell(prefix, family, [(0.2, top), (0.46, top - 0.04), (H + reach - 0.03, top - 0.2), (H + reach, top - 0.4), (H + reach + 0.01, bottom + 0.06), (H + reach - 0.02, bottom)]),
            band(prefix + "Edge", trim, bottom + 0.02, H + reach + 0.012, 0.035)]


def copper_pauldron(cut="Str"):
    """A beaten disc wider than the arm, standing off it on a strap, with no plate behind it.
    Dexterity: one, larger, the other arm a plain sleeve."""
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", CU_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    big = cut == "Dex"
    return [band("Strap", STRAPS, 0.3, H + 0.004, 0.08), kit.block("Pad", LEATHER, (H - 0.02, 0, 0.26), (H + 0.17, 0, 0.26), (0.26, 0.26), (0.2, 0.2), side=(0, 1, 0), c=0.3)] + \
        beaten_disc("Disc", CU, (H + 0.15, 0, 0.26), 0.66 if big else 0.6, "out", 0.13 if big else 0.11, studs=8, stretch=ARM_ROUND)


def copper_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Wrap", LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]), band("Roll", "Brass", -0.36, H + 0.004, 0.05), band("Roll2", "Brass", 0.22, H + 0.012, 0.05)] + \
            beaten_disc("Disc", CU, (H + 0.004, 0, -0.08), 0.2, "out", 0.035, studs=0)
    parts = vambrace(CU) + [band("Wrap", LEATHER, -0.35, H - 0.015, 0.14), band("Roll", "Brass", 0.26, H + 0.01, 0.05)]
    if cut == "Str":
        parts += beaten_disc("Elbow", CU, (0, H + 0.016, 0.42), 0.2, "back", 0.06, spiral=False, studs=6)
    return parts


def copper_glove(cut="Str"):
    if cut != "Str":
        return glove(LEATHER, 0.8 if cut == "Dex" else 0.7)
    return glove(LEATHER) + [dome("Knuckle", CU, (0, -(H + 0.01), -0.12), 0.2, "front", 0.04, 10)]


SHIN_BOWL = [(-0.46, 0.4, 0.004, 0.04), (-0.1, 0.44, 0.006, 0.07), (0.2, 0.44, 0.006, 0.065), (0.38, 0.38, 0.004, 0.035)]


def copper_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", CU_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", LEATHER, -0.3, H - 0.01, 0.06), band("Wrap2", LEATHER, 0.2, H - 0.002, 0.06)]
    knee = beaten_disc("Knee", CU, (0, -H - 0.016, 0.44), 0.17, "front", 0.05, spiral=False, studs=6)
    if cut == "Dex":
        return [shell("Legging", LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("ShinBowl", CU, SHIN_BOWL, 2.0, n=8),
                band("Tie", STRAPS, 0.12, H - 0.004, 0.05), band("Tie2", STRAPS, -0.3, H - 0.012, 0.05)] + knee
    return [shell("Greave", CU, [(H - 0.05, -0.46), (H - 0.02, -0.3), (H + 0.02, 0.0), (H + 0.005, 0.3), (H - 0.03, 0.44)]),
            band("Roll", "Brass", -0.42, H - 0.02, 0.05), rib("Calf", CU, [(0, -H - 0.02, -0.38), (0, -H - 0.035, 0.0), (0, -H - 0.02, 0.3)])] + knee


def copper_boot(cut="Str"):
    laces = [forge.sweep(f"Lace{i}", STRAPS, ARCH, [(0, 0.2 - i * 0.18, 0.0), (0, 0.13 - i * 0.18, 0.0)], [(1.04, 1.04)] * 2, side=(1, 0, 0)) for i in range(3)]
    if cut == "Arc":
        return boot(LEATHER, DARK, point=0.08)
    return boot(LEATHER) + laces + ([toe_cap(CU)] if cut == "Str" else [])


# ---------- IRON: the Footman. The levies of every city, dented and mended.
# Smithing: BANDED. Bloomery iron comes as bars, never as wide sheet, so the armour is built
# from strips: horizontal hoops round the body, upright splints on the limbs, all riveted to
# leather with rows of square rivets; black fire scale worn bright on the edges.
# Motif: the crossed bands.
FE, FE_RIVET = "Iron", "Iron#8A8A90"
FE_LEATHER, FE_CLOTH = "Leather#5E4632", "Cloth#5A5248"
FE_SKULL = dict(base=0.2, top=0.66, bulge=2.8)


def strip(name, family, points, out=(0, -1, 0), width=0.05, thick=0.014):
    """A flat forged strip along points, lying on a surface whose normal is `out`."""
    first, last = points[0], points[-1]
    along = (last[0] - first[0], last[1] - first[1], last[2] - first[2])
    ox, oy, oz = out
    side = (along[1] * oz - along[2] * oy, along[2] * ox - along[0] * oz, along[0] * oy - along[1] * ox)
    return forge.sweep(name, family, [(-width, -0.008), (width, -0.008), (width, thick), (-width, thick)], points, side=side)


def square_rivets(prefix, points, facing="front", size=0.024):
    return [dome(f"{prefix}{i}", FE_RIVET, p, size, facing, 0.014, 4) for i, p in enumerate(points)]


def crown_bands(prefix, family, spec, width=0.05, soft=False):
    """Two bands crossed over a crown: brow to nape and ear to ear, a square rivet where they meet."""
    base, top, bulge = spec["base"], spec["top"], spec["bulge"]
    line = []
    for u in (-0.56, -0.5, -0.4, -0.26, -0.12, 0.0, 0.12, 0.26, 0.4, 0.5, 0.56):
        t = max(0.0, 1 - (abs(u) / R) ** bulge) ** (1 / bulge)
        line.append((u, base + (top - base) * t - 0.004))
    name = ("Soft" if soft else "") + prefix
    return [strip(name + "Long", family, [(0, u, z) for u, z in line], (0, 0, 1), width), strip(name + "Cross", family, [(u, 0, z) for u, z in line], (0, 0, 1), width),
            dome(name + "Rivet", FE_RIVET, (0, 0, top + 0.006), 0.04, "up", 0.02, 4)]


def crossed(prefix, at, half, rise, facing=-1, width=0.04):
    """Iron's motif: two bands crossed on the front (facing -1) or back, a square rivet at each end and the crossing."""
    x, y, z = at
    out = (0, facing, 0)
    parts = [strip(f"{prefix}{k}", FE, [(x - half, y, z + s * rise), (x, y + facing * 0.012, z), (x + half, y, z - s * rise)], out, width) for k, s in enumerate((-1, 1))]
    return parts + square_rivets(prefix + "Rivet", [(x + sx * half * 0.86, y + facing * 0.018, z + sz * rise * 0.86) for sx in (-1, 1) for sz in (-1, 1)], "front" if facing < 0 else "back")


def hoops(prefix, tops, height, r, rivet_xs=(-0.4, -0.2, 0.0, 0.2, 0.4), grow=0.006):
    """Overlapping hoops round a boxy part, each with a row of square rivets on the front."""
    parts = []
    for i, z in enumerate(tops):
        ri = r + grow * i
        parts.append(lame(f"{prefix}{i}", FE, z, z - height, ri, ri + 0.012))
        parts += square_rivets(f"{prefix}{i}R", [(x, -(ri + 0.012), z - height * 0.5) for x in rivet_xs], "front", 0.02)
    return parts


def splints(prefix, z_top, z_bottom, at, faces=("front", "out", "back", "in"), each=2):
    """Upright splints riveted to leather, `each` to a face."""
    parts = []
    for face in faces:
        for k in range(each):
            c = (k + 0.5) / each * 0.8 - 0.4
            if face in ("front", "back"):
                s = -1 if face == "front" else 1
                a, b, out, where = (c, s * at, z_top), (c, s * at, z_bottom), (0, s, 0), face
            else:
                s = 1 if face == "out" else -1
                a, b, out, where = (s * at, c, z_top), (s * at, c, z_bottom), (s, 0, 0), face
            parts.append(strip(f"{prefix}{face[0]}{k}", FE, [a, b], out, 0.07, 0.016))
            lift = tuple(o * 0.018 for o in out)
            parts += square_rivets(f"{prefix}{face[0]}{k}R", [tuple(p + l for p, l in zip((a[0], a[1], z_top - 0.07), lift)), tuple(p + l for p, l in zip((a[0], a[1], z_bottom + 0.07), lift))], where, 0.02)
    return parts


def iron_helm(cut="Str"):
    """A spangenhelm: four panels under crossed bands and a broad brow band. Strength: a kettle
    brim all round and a mail coif. Dexterity: the same skull with a nasal bar, no brim.
    Arcane: the bands alone as a cap over cloth."""
    if cut == "Arc":
        cap = dict(base=0.2, top=0.7, bulge=3.0)
        return kit.cloth_cap(FE_CLOTH) + crown_bands("Band", FE, cap, 0.045, soft=True) + [kit.hband("SoftHoop", FE, 0.2, R + 0.012, 0.08, 24)] + \
            square_rivets("SoftRivet", [(math.sin(math.radians(a)) * (R + 0.022), -math.cos(math.radians(a)) * (R + 0.022), 0.2) for a in range(45, 360, 90)], "up") + socket("Gem", FE, (0, -(R + 0.03), 0.2), 0.024)
    parts = [kit.helm_dome("Skull", FE, FE_SKULL["base"], FE_SKULL["top"], FE_SKULL["bulge"]), kit.hband("Brow", FE, 0.22, R + 0.02, 0.09)] + crown_bands("Band", FE, FE_SKULL)
    parts += kit.rivets("Rivet", FE_RIVET, [(math.sin(math.radians(a)) * (R + 0.03), -math.cos(math.radians(a)) * (R + 0.03), 0.22) for a in range(22, 360, 45)], 0.026, "up")
    if cut == "Dex":
        parts += [wall("Nape", FE_LEATHER, 70, 290, -0.3, 0.18, R - 0.004, 16), strip("Nasal", FE, [(0, -(R + 0.03), 0.2), (0, -(R + 0.04), -0.16)], (0, -1, 0), 0.045, 0.02)]
        return parts + socket("Gem", FE, (0, -(R + 0.045), 0.24), 0.022)
    parts += [forge.lathe("Brim", FE, [(R - 0.02, 0.17), (R + 0.3, 0.08), (R + 0.32, 0.1), (R + 0.28, 0.13), (R - 0.02, 0.23)], 24), kit.hband("BrimRoll", FE, 0.09, R + 0.305, 0.03),
              forge.lathe("Coif", "Mail", [(R + 0.01, 0.17), (R + 0.012, -0.1), (R - 0.01, -0.5), (R - 0.04, -0.5)], 16), wall("Face", "Mail@Visor", -40, 40, -0.5, -0.1, R + 0.018, 8)]
    return parts + socket("Gem", FE, (0, -(R + 0.045), 0.24), 0.022)


def iron_torso(cut="Str"):
    """Strength: hooped from neck to hip, six overlapping hoops riveted to leather, the crossed
    bands over the breast. Dexterity: three hoops over the ribs. Arcane: one hoop as a collar and
    the crossed bands round the focus, on a robe."""
    if cut == "Arc":
        parts = robe(FE_CLOTH, FE, "habit") + [band("Collar", FE, 0.3, H + 0.03, 0.09)] + square_rivets("CollarR", [(x, -(H + 0.045), 0.3) for x in (-0.36, -0.12, 0.12, 0.36)])
        parts += crossed("Cross", (0, FRONT - 0.004, 0.14), 0.15, 0.12, width=0.03) + focus((0, FRONT - 0.03, 0.14), 0.05)
        for k in range(9):  # a rope of iron rings for a belt, its end hanging
            parts.append(forge.place(forge.arc(f"Ring{k}", FE, 0.045, 0, 360, [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], 8), at=(-0.44 + 0.11 * k, FRONT - 0.012, -0.38), rot=(90, 0, 0), scale=(0.8, 1, 1)))
        for k in range(3):
            parts.append(forge.place(forge.arc(f"RingEnd{k}", FE, 0.045, 0, 360, [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], 8), at=(0.22, FRONT - 0.024, -0.48 - 0.1 * k), rot=(90, 0, 0), scale=(0.8, 1, 1)))
        return parts + [band("Sash", FE_LEATHER, -0.38, H + 0.006, 0.05)]
    parts = [jerkin(FE_LEATHER)]
    if cut == "Dex":
        parts += hoops("Hoop", (0.32, 0.19, 0.06), 0.16, H + 0.012) + crossed("Cross", (0, FRONT - 0.016, 0.17), 0.14, 0.11, width=0.03)
        parts += kit.buckle_belt("Belt", STRAPS, FE) + kit.pouch("Pouch", FE_LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + socket("Gem", FE, (0, FRONT - 0.04, 0.17), 0.028)
    parts += hoops("Hoop", (0.4, 0.26, 0.12, -0.02, -0.16, -0.3), 0.17, H + 0.012) + crossed("Cross", (0, FRONT - 0.03, 0.2), 0.22, 0.2, width=0.045) + crossed("BackCross", (0, BACK + 0.03, 0.2), 0.22, 0.2, 1, 0.045)
    parts += kit.buckle_belt("Belt", STRAPS, FE, z=-0.44, r=H + 0.05)
    for sign, out in ((-1, (0, -1, 0)), (1, (0, 1, 0))):  # a skirt of splints below the last hoop
        for k in range(5):
            x = -0.4 + 0.2 * k
            parts.append(strip(f"Skirt{sign}{k}", FE, [(x, sign * (H + 0.06), -0.46), (x * 1.08, sign * (H + 0.11), -0.76)], out, 0.075, 0.018))
            parts += square_rivets(f"Skirt{sign}{k}R", [(x * 1.06, sign * (H + 0.12), -0.68)], "front" if sign < 0 else "back", 0.022)
    return parts + socket("Gem", FE, (0, FRONT - 0.06, 0.2), 0.034)


def iron_pauldron(cut="Str"):
    """Hooped shoulders: three hoops stepping outward down the arm, the widest at the bottom.
    Dexterity: two."""
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", FE_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    steps = ((0.62, 0.06),) if cut == "Dex" else ((0.64, 0.03), (0.47, 0.12), (0.3, 0.22))
    parts = [shell("Top", FE, [(0.2, 0.67), (0.44, 0.65), (H + 0.02, 0.62), (H + 0.03, 0.58)])]
    for i, (z, reach) in enumerate(steps):
        r = H + reach
        parts.append(shell(f"Hoop{i}", FE, [(r - 0.12, z + 0.01), (r - 0.02, z), (r + 0.03, z - 0.17), (r + 0.01, z - 0.19), (r - 0.05, z - 0.17)]))
        parts += square_rivets(f"Hoop{i}R", [(r + 0.016, y, z - 0.12) for y in (-0.3, 0.0, 0.3)], "out", 0.024)
    return parts


def iron_bracer(cut="Str"):
    wrap = [shell("Wrap", FE_LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)])]
    if cut == "Arc":
        return wrap + [band(f"Hoop{i}", FE, z, H + 0.008, 0.1) for i, z in enumerate((0.18, -0.06, -0.3))]
    if cut == "Dex":
        return wrap + [band("Wrist", FE, -0.34, H + 0.008, 0.1)]
    return wrap + splints("Splint", 0.28, -0.4, H + 0.004) + [lame("Wrist", FE, -0.3, -0.42, H + 0.012, H + 0.016)]


def iron_glove(cut="Str"):
    return gauntlet(FE, cuff_top=0.95, flare=0.04) if cut == "Str" else glove(FE_LEATHER, 0.8)


def iron_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", FE_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", FE_LEATHER, -0.3, H - 0.01, 0.06)]
    parts = [shell("Legging", FE_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)])]
    parts += splints("Splint", 0.36, -0.44, H + 0.002, ("front", "out", "back", "in") if cut == "Str" else ("front",), 2 if cut == "Str" else 3)
    return parts + [lame("Knee", FE, 0.52, 0.34, H + 0.014, H + 0.022)] + square_rivets("KneeR", [(x, -(H + 0.024), 0.43) for x in (-0.3, 0.0, 0.3)])


def iron_boot(cut="Str"):
    toe = forge.sweep("ToeCap", FE, ARCH, [(0, -0.6, -0.14), (0, -0.75, -0.18)], [(0.95, 0.72), (0.9, 0.64)], side=(1, 0, 0))
    return boot(FE_LEATHER if cut != "Str" else LEATHER, DARK) + ([toe] if cut != "Arc" else [])


# ---------- STEEL: the Knight. The sworn knights of the great houses.
# Smithing: PLATED. Steel takes large plates, a temper and a polish: smooth swelling surfaces
# with a crisp central keel, edges rolled and roped, narrow sliding lames at the joints, the
# straps hidden. Motif: the medial ridge and the roped edge.
ST, STG = "Steel", "Brass"
ST_LEATHER, ST_CLOTH = "Leather#4A3A2E", "Cloth#2A3A5A"
KEEL = 1.25  # curved_plate's p for steel: two swelling faces meeting in a crisp ridge
BREAST = [(-0.3, 0.3, 0.0, 0.05), (-0.18, 0.34, 0.012, 0.12), (0.0, 0.44, 0.014, 0.19), (0.16, 0.5, 0.014, 0.2), (0.3, 0.5, 0.012, 0.13), (0.4, 0.42, 0.006, 0.06), (0.46, 0.3, 0.004, 0.03)]
HALF_BREAST = [(0.02, 0.38, 0.0, 0.04), (0.1, 0.46, 0.012, 0.11), (0.22, 0.49, 0.014, 0.135), (0.34, 0.46, 0.01, 0.08), (0.45, 0.3, 0.004, 0.025)]
PECTORAL = [(-0.02, 0.03, 0.0, 0.012), (0.18, 0.15, 0.006, 0.05), (0.3, 0.16, 0.006, 0.05), (0.35, 0.13, 0.004, 0.03)]
SHIN_KEEL = [(-0.46, 0.4, 0.004, 0.035), (-0.1, 0.44, 0.006, 0.065), (0.2, 0.44, 0.006, 0.06), (0.38, 0.38, 0.004, 0.03)]


def medial(name, rows, z0, z1):
    """The medial ridge raised along a keeled plate's centre line."""
    return rib(name, ST, [kit.plate_point(rows, 0, z0 + (z1 - z0) * i / 6, KEEL, lift=-0.006) for i in range(7)], scales=[(0.8, 0.6)] + [(1.8, 1.8)] * 5 + [(0.8, 0.6)])


def roped(name, rows, z, span=1.0, lift=0.012):
    """A roped edge laid across a keeled plate at height z."""
    return kit.rope(name, STG, [kit.plate_point(rows, span * t / 5, z, KEEL, lift=lift) for t in range(-5, 6)])


def steel_helm(cut="Str"):
    """An armet with a keel from brow to nape and a roped brow. Strength: the visor drawn to a
    beak with a sharp centre crease. Dexterity: the same skull open-faced, cheek plates and a short
    keeled peak. Arcane: the skull as a keeled cap over a cloth coif."""
    b = brow_of("Steel")
    brow = kit.rope("BrowRope", STG, kit.ring(R + 0.03, b, 0, 360, 32), 0.024, 0.12)
    if cut == "Arc":
        spec = SHELLS["Steel"]
        return kit.cloth_cap(ST_CLOTH, top=0.6) + [kit.helm_dome("Cap", ST, b, spec["top"], spec["bulge"], low=b - 0.05), comb(ST, "Steel", 0.04), brow] + socket("Gem", STG, (0, -(R + 0.05), b + 0.09), 0.024)
    if cut == "Dex":
        parts = great_shell("Steel", ST, STG, a=74, band=False)[:1] + [wall("Back", ST, 74, 286, -0.34, b - 0.04, R, 24), wall("Base", STG, 74, 286, -0.34, -0.29, R + 0.014, 24), comb(ST, "Steel", 0.04), brow,
                 kit.block("RigidPeak", ST, (0, -(R - 0.08), b + 0.05), (0, -(R + 0.27), b - 0.03), (0.52, 0.02), (0.03, 0.014), side=(1, 0, 0), c=0.2),
                 wall("CheekL", ST, 36, 74, -0.46, b - 0.04, R + 0.012, 5, flare=[0.35, 0.7, 1, 1, 1, 1]), wall("CheekR", ST, 286, 324, -0.46, b - 0.04, R + 0.012, 5, flare=[1, 1, 1, 1, 0.7, 0.35])]
        return parts + [dome("Rondel", ST, (0, R + 0.03, -0.1), 0.11, "back", 0.03, 12)] + socket("Gem", STG, (0, -(R + 0.05), b + 0.1), 0.022)
    beak = [(-0.5, F + 0.02, F), (-0.12, R + 0.35, F), (0.05, R + 0.14, F), (b, F, F)]
    cuts = [(0.075, 0.12, -44, 44)] + breaths(18, 6, 4, -0.2, -0.09, 1.4, sides=(1,))
    parts = great_shell("Steel", ST, STG, band=False) + [brow] + kit.face("Visor", ST + "@Visor", 62, beak, -1.6, cuts, notches=kit.cheek_line(16, rise=0.22))
    parts += [comb(ST, "Steel", 0.04), dome("Rondel", ST, (0, R + 0.03, -0.24), 0.12, "back", 0.03, 12), dome("RondelBoss", STG, (0, R + 0.06, -0.24), 0.04, "back", 0.02, 8)]
    return parts + socket("Gem", STG, (0, -(R + 0.05), b + 0.1), 0.022)


def steel_torso(cut="Str"):
    """Strength: one globose breastplate with a medial ridge over a fauld of three sliding lames,
    roped at the neck and the hem. Dexterity: the breastplate cut down to a half breast over
    leather. Arcane: a small keeled pectoral round the focus and a keeled collar, on a robe."""
    if cut == "Arc":
        parts = robe(ST_CLOTH, STG, "coat") + [shell("Collar", ST, [(0.36, 0.5), (0.5, 0.46), (H + 0.04, 0.36), (H + 0.03, 0.3), (H + 0.01, 0.28)]),
                                      kit.rope("CollarRope", STG, [(-0.5, FRONT - 0.012, 0.29), (0.5, FRONT - 0.012, 0.29)]),
                                      rib("CollarKeel", ST, [(0, FRONT - 0.014, 0.3), (0, FRONT - 0.02, 0.46)]),
                                      kit.curved_plate("Pectoral", ST, PECTORAL, KEEL, n=8), medial("PectoralKeel", PECTORAL, 0.0, 0.16), roped("PectoralRope", PECTORAL, 0.35, 0.9, 0.006)]
        parts += focus(kit.plate_point(PECTORAL, 0, 0.22, KEEL, lift=-0.002), 0.045)
        parts.append(kit.block("HighCollar", ST, (0, BACK + 0.02, 0.44), (0, BACK + 0.1, 0.8), (0.4, 0.02), (0.5, 0.015), side=(1, 0, 0), c=0.2))  # a high standing collar behind the head
        parts += [kit.block(f"CollarWing{s}", ST, (s * 0.4, 0.25, 0.44), (s * 0.5, 0.25, 0.74), (0.3, 0.015), (0.24, 0.012), side=(0, 1, 0), c=0.2) for s in (-1, 1)]
        return parts + kit.buckle_belt("Sash", ST_CLOTH, STG, height=0.1)
    if cut == "Dex":
        parts = [jerkin(ST_LEATHER), kit.curved_plate("Breast", ST, HALF_BREAST, KEEL, n=12), medial("Keel", HALF_BREAST, 0.05, 0.3), roped("NeckRope", HALF_BREAST, 0.44, 0.94), roped("HemRope", HALF_BREAST, 0.035, 0.96),
                 band("Strap", ST_LEATHER, 0.14, H + 0.004, 0.05), band("Strap2", ST_LEATHER, 0.34, H + 0.004, 0.05)]
        parts += kit.buckle_belt("Belt", STRAPS, STG) + kit.pouch("Pouch", ST_LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + socket("Gem", STG, kit.plate_point(HALF_BREAST, 0, 0.34, KEEL, lift=0.004), 0.026)
    parts = [shell("Cuirass", ST, [(0.5, -0.3), (H + 0.012, -0.24), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]),
             kit.curved_plate("Breast", ST, BREAST, KEEL, n=12), medial("Keel", BREAST, -0.28, 0.26), roped("NeckRope", BREAST, 0.45, 0.94),
             rib("Spine", ST, [(0, BACK + 0.012, -0.1), (0, BACK + 0.03, 0.42)], out=(0, 1, 0))]
    for i in range(3):  # the fauld: three lames sliding on rivets
        z, r = -0.24 - i * 0.1, H + 0.04 + i * 0.055
        parts.append(lame(f"Fauld{i}", ST, z, z - 0.14, r, r + 0.03))
        parts += kit.rivets(f"Slide{i}", STG, [(s * 0.42, -(r + 0.024), z - 0.07) for s in (-1, 1)], 0.022)
    parts.append(kit.rope("HemRope", STG, [(-0.6, -(H + 0.19), -0.58), (0.6, -(H + 0.19), -0.58)]))
    return parts + socket("Gem", STG, kit.plate_point(BREAST, 0, 0.32, KEEL, lift=0.004), 0.03)


def steel_pauldron(cut="Str"):
    """A domed pauldron rising toward the neck into an upright guard."""
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", ST_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    reach, layers = (0.15, 2) if cut == "Dex" else (0.11, 3)
    parts = kit.pauldron("P", ST, STG, layers=layers, reach=reach, drop=0.19 if cut == "Dex" else 0.18)
    parts.append(rib("Keel", ST, [(H + reach - 0.03, 0, 0.58), (H + reach + 0.03, 0, 0.42), (H + reach + 0.025, 0, 0.28)], out=(1, 0, 0)))
    parts += [forge.arc("NeckGuard", ST, 0.4, 200, 340, [(0.5, -0.05), (0.96, -0.05), (0.98, -0.02), (0.96, 0.01), (0.5, 0.01)], 8, flare=[0.55, 0.85, 1, 1, 1, 1, 1, 0.85, 0.55]),
              kit.rope("NeckGuardRope", STG, [(math.sin(math.radians(a)) * 0.41, -math.cos(math.radians(a)) * 0.41, 0.5 + 0.47 * f) for a, f in ((215, 0.72), (240, 0.93), (270, 1.0), (300, 0.93), (325, 0.72))], out=(-1, 0, 0))]
    if cut == "Str":
        parts += [dome("Besagew", ST, (0.3, -(H + 0.1), 0.2), 0.13, "front", 0.04, 12), dome("BesagewBoss", STG, (0.3, -(H + 0.14), 0.2), 0.04, "front", 0.02, 8)]
    return parts


def steel_bracer(cut="Str"):
    keel = rib("Keel", ST, [(H + 0.004, 0, -0.38), (H + 0.02, 0, 0.0), (H + 0.004, 0, 0.26)], out=(1, 0, 0))
    if cut == "Arc":
        return [shell("Sleeve", ST_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", ST, [(H, -0.42), (H + 0.03, -0.36), (H + 0.03, -0.06), (H, 0.0)]),
                band("CuffEdge", STG, -0.04, H + 0.03, 0.025), rib("Keel", ST, [(H + 0.03, 0, -0.38), (H + 0.045, 0, -0.2), (H + 0.03, 0, -0.04)], out=(1, 0, 0))]
    parts = vambrace(ST) + [band("Edge", STG, 0.28, H, 0.03), keel]
    return parts + ([dome("Couter", ST, (0, H + 0.02, 0.46), 0.17, "back")] if cut == "Str" else [band("Buckle", STRAPS, -0.2, H + 0.004, 0.04)])


def steel_glove(cut="Str"):
    if cut == "Str":
        return gauntlet(ST, cuff_top=1.0, flare=0.05) + [band("CuffEdge", STG, 0.95, H + 0.055, 0.03)]
    return glove(ST_LEATHER, 0.8) + ([lame("Knuckle", ST, -0.02, -0.3, H + 0.01, H + 0.02)] if cut == "Dex" else [])


def steel_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", ST_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", ST_LEATHER, -0.3, H - 0.01, 0.06)]
    if cut == "Dex":
        return [shell("Legging", ST_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("Shin", ST, SHIN_KEEL, KEEL, n=8),
                dome("Poleyn", ST, (0, -H - 0.02, 0.44), 0.15, "front", 0.045, 10), band("Tie", STRAPS, 0.12, H - 0.004, 0.04), band("Tie2", STRAPS, -0.3, H - 0.012, 0.04)]
    return shin(ST) + [dome("Poleyn", ST, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", STG, 0.32, H, 0.03), rib("Keel", ST, [(0, -H + 0.02, -0.42), (0, -H - 0.025, 0.0), (0, -H - 0.01, 0.3)])]


def steel_boot(cut="Str"):
    if cut == "Str":
        return boot(ST, DARK, point=0.08) + [band("Cuff", STG, 0.4, H + 0.01, 0.03)]
    return boot(ST_LEATHER, DARK, point=0.06) + ([toe_cap(ST)] if cut == "Dex" else [])


# ---------- COLD IRON: the Rimeguard of the northern passes.
# Smithing: CUT COLD. Cold iron loses its virtue in fire, so it is sawn from slabs, chiselled and
# filed: thick flat plates with hard facets, nothing curved, pinned with wedges and staples,
# never welded. Matte frost grey with straight file marks. Motif: chevron chisel cuts.
CI = "ColdIron"
CI_CUT = "Steel#16181C"  # a chisel cut's shadow
CI_LEATHER, CI_CLOTH = "Leather#5E6E80", "Cloth#7888A0"
FACETS = 6.0  # curved_plate's p for cold iron with n=3: three flat planes
SLAB = [(-0.3, 0.46, 0.02, 0.09), (0.1, 0.5, 0.02, 0.115), (0.34, 0.5, 0.02, 0.1), (0.45, 0.4, 0.02, 0.06)]
HALF_SLAB = [(0.04, 0.44, 0.02, 0.09), (0.18, 0.5, 0.02, 0.115), (0.34, 0.5, 0.02, 0.1), (0.45, 0.4, 0.02, 0.06)]
CI_PECTORAL = [(0.0, 0.04, 0.012, 0.04), (0.14, 0.17, 0.012, 0.06), (0.34, 0.17, 0.012, 0.06)]


def chevron(name, at, half, drop, out=(0, -1, 0), family=CI_CUT, width=0.014):
    """Cold iron's motif: a chevron chisel cut, point down, on a face whose normal is `out`."""
    x, y, z = at
    if out[0]:
        ends = [(x, y - half, z + drop), (x, y + half, z + drop)]
    else:
        ends = [(x - half, y, z + drop), (x + half, y, z + drop)]
    return [strip(f"{name}{k}", family, [end, at], out, width, 0.006) for k, end in enumerate(ends)]


def staple(name, at, half=0.06, out=(0, -1, 0), family="Silver"):
    """A staple across a seam with the wedge that locks it."""
    x, y, z = at
    a, b = ((x, y - half, z), (x, y + half, z)) if out[0] else ((x - half, y, z), (x + half, y, z))
    lift = tuple(o * 0.012 for o in out)
    return [strip(name, family, [a, b], out, 0.016, 0.016),
            forge.sweep(name + "Wedge", family, kit.chamf(0.2), [tuple(p + l for p, l in zip((x, y, z + 0.05), lift)), tuple(p + l for p, l in zip((x, y, z - 0.045), lift))], [(0.024, 0.014), (0.008, 0.008)],
                        side=(0, 1, 0) if out[0] else (1, 0, 0))]


def gable(name, family, base, rise=0.4, eave=0.24):
    """A crown of flat slabs: two planes meeting in a ridge from brow to nape, hipped at the ends."""
    half = R + 0.03
    section = [(-half, -0.03), (-half, eave), (0, rise), (half, eave), (half, -0.03)]
    return forge.sweep(name, family, section, [(0, half, base), (0, half - 0.14, base), (0, -half + 0.14, base), (0, -half, base)], [(0.9, 0.86), (1, 1), (1, 1), (0.9, 0.86)], side=(1, 0, 0))  # nape to brow: the section's y is up


def coldiron_helm(cut="Str"):
    """A sallet of flat slabs under a gabled crown. Strength: a bevor of two planes meeting in a
    stapled seam, one cut slit. Dexterity: the gabled skull open-faced with slab cheeks.
    Arcane: a low gabled cap of slabs over cloth."""
    b = 0.3
    if cut == "Arc":
        return kit.cloth_cap(CI_CLOTH, top=0.5) + [gable("RigidCap", CI, 0.3, 0.34, 0.2), kit.block("RigidRidge", "Silver", (0, -(R + 0.02), 0.64), (0, R + 0.02, 0.64), (0.02, 0.014), side=(1, 0, 0))] + \
            chevron("RigidCut", (0, -(R + 0.034), 0.34), 0.2, 0.1) + socket("Gem", "Silver", (0, -(R + 0.035), 0.44), 0.022)
    parts = [gable("RigidCrown", CI, b), kit.block("RigidRidge", "Silver", (0, -(R + 0.02), b + 0.4), (0, R + 0.02, b + 0.4), (0.022, 0.016), side=(1, 0, 0))]
    if cut == "Dex":
        parts += [wall("Back", CI, 70, 290, -0.3, b, R, 6)]
        for s in (-1, 1):
            parts.append(kit.block(f"RigidCheek{s}", CI, (s * (R + 0.02), -0.3, b), (s * (R + 0.02), -0.36, -0.44), (0.2, 0.02), (0.1, 0.02), side=(0, 1, 0), c=0.2))
        return parts + chevron("RigidCut", (0, -(R + 0.034), b + 0.04), 0.2, 0.1) + socket("Gem", "Silver", (0, -(R + 0.035), b + 0.15), 0.022)
    mask = [(-0.5, R + 0.09, F), (-0.15, R + 0.17, F), (b, R + 0.07, F)]
    parts += [wall("Back", CI, 62, 298, -0.5, b, R, 6)] + kit.face("Mask", CI + "@Visor", 62, mask, -1.0, [(0.06, 0.11, -44, 44)], notches=kit.cheek_line(44, rise=0.12, steps=4), n=2)
    for i, z in enumerate((-0.42, -0.28, -0.14)):  # the bevor's two slabs are stapled together down the seam
        parts.append(kit.visor(f"Staple{i}", "Silver@Visor", 62, mask, -1.0, 0.012, zs=[z, z + 0.035], span=(-9, 9), thick=0.03, n=2))
    return parts + chevron("RigidCut", (0, -(R + 0.034), b + 0.04), 0.2, 0.1) + socket("Gem", "Silver", (0, -(R + 0.035), b + 0.15), 0.022)


def cut_slab(prefix, rows, chevrons, staples):
    """A chest slab in three flat planes: chevron cuts on its middle plane, staples down the centre."""
    parts = [kit.curved_plate(prefix, CI, rows, FACETS, n=3)]
    for i, z in enumerate(chevrons):
        parts += chevron(f"{prefix}Cut{i}", kit.plate_point(rows, 0, z, FACETS, lift=0.002), 0.14, 0.09)
    for i, z in enumerate(staples):
        parts += staple(f"{prefix}Staple{i}", kit.plate_point(rows, 0, z, FACETS, lift=0.004))
    return parts


def coldiron_torso(cut="Str"):
    """Strength: a slab cuirass in three planes, chevron cuts on the breast, stapled and wedged
    down the centre, slab tassets. Dexterity: the breast slab alone on leather. Arcane: a
    pointed slab pectoral cut with a chevron round the focus, on a robe."""
    if cut == "Arc":
        parts = robe(CI_CLOTH, "Cloth#D8DCE0", "stole") + [kit.curved_plate("Pectoral", CI, CI_PECTORAL, FACETS, n=3)] + chevron("PectoralCut", kit.plate_point(CI_PECTORAL, 0, 0.24, FACETS, lift=0.002), 0.11, 0.07)
        parts += focus(kit.plate_point(CI_PECTORAL, 0, 0.14, FACETS, lift=0.0), 0.04) + staple("Clasp", (0, FRONT - 0.012, 0.4), 0.12)
        return parts + kit.buckle_belt("Sash", CI_CLOTH, "Silver", height=0.1) + staple("SashStaple", (0.3, FRONT - 0.02, -0.38), 0.05)
    if cut == "Dex":
        parts = [jerkin(CI_LEATHER)] + cut_slab("Slab", HALF_SLAB, (0.2, 0.3), (0.1,)) + [band("Strap", DARK, 0.14, H + 0.004, 0.05), band("Strap2", DARK, 0.34, H + 0.004, 0.05)]
        parts += kit.buckle_belt("Belt", DARK, "Silver") + kit.pouch("Pouch", CI_LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + socket("Gem", "Silver", kit.plate_point(HALF_SLAB, 0, 0.39, FACETS, lift=0.004), 0.024)
    parts = [shell("Cuirass", CI, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])] + cut_slab("Slab", SLAB, (0.12, 0.22, 0.32), (-0.02, -0.14, -0.26))
    parts += kit.buckle_belt("Belt", DARK, "Silver", z=-0.4, r=H + 0.03) 
    for s in (-1, 1):  # two square tasset slabs
        parts.append(kit.block(f"Tasset{s}", CI, (s * 0.26, FRONT - 0.03, -0.42), (s * 0.27, FRONT - 0.07, -0.76), (0.21, 0.035), side=(1, 0, 0), c=0.05))
        parts += chevron(f"TassetCut{s}", (s * 0.265, FRONT - 0.1, -0.62), 0.12, 0.08)
    parts += staple("BackStaple", (0, BACK + 0.012, 0.3), 0.08, (0, 1, 0)) + staple("BackStaple2", (0, BACK + 0.012, 0.0), 0.08, (0, 1, 0))
    return parts + socket("Gem", "Silver", kit.plate_point(SLAB, 0, 0.41, FACETS, lift=0.004), 0.028)


def coldiron_pauldron(cut="Str"):
    """One flat slab tilted up and out like a roof's edge, sharp-cornered, wedged onto a lower slab."""
    if cut == "DexOff":
        return [band("Strap", DARK, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", CI_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    out = 0.24 if cut == "Dex" else 0.18
    parts = [kit.block("Roof", CI, (0.08, 0, 0.58), (H + out, 0, 0.66), (0.56, 0.1), (0.56, 0.085), side=(0, 1, 0), c=0.05),
             shell("Lower", CI, [(H + 0.02, 0.52), (H + 0.05, 0.5), (H + 0.05, 0.2), (H + 0.01, 0.17)])]
    parts += chevron("Cut", (H + 0.052, 0, 0.26), 0.22, 0.12, (1, 0, 0)) + staple("Staple", (H + 0.04, 0, 0.5), 0.1, (1, 0, 0))
    return parts


def coldiron_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", CI_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", CI, [(H, -0.42), (H + 0.03, -0.38), (H + 0.03, -0.06), (H, -0.02)])] + \
            chevron("Cut", (H + 0.032, 0, -0.3), 0.18, 0.12, (1, 0, 0))
    parts = vambrace(CI) + chevron("Cut", (H + 0.008, 0, -0.16), 0.2, 0.14, (1, 0, 0)) + chevron("Cut2", (H + 0.008, 0, -0.3), 0.2, 0.14, (1, 0, 0))
    return parts + (staple("Staple", (0, H + 0.004, 0.0), 0.08, (0, 1, 0)) if cut == "Str" else [band("Buckle", DARK, 0.2, H + 0.004, 0.04)])


def coldiron_glove(cut="Str"):
    return gauntlet(CI, cuff_top=1.0, flare=0.02) if cut == "Str" else glove(CI_LEATHER, 0.8)


def coldiron_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", CI_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", CI_LEATHER, -0.3, H - 0.01, 0.06)]
    cuts = chevron("Cut", (0, -(H + 0.014), -0.1), 0.22, 0.14) + chevron("Cut2", (0, -(H + 0.014), -0.26), 0.22, 0.14)
    knee = [kit.block("Knee", CI, (0, -(H + 0.03), 0.3), (0, -(H + 0.03), 0.58), (0.2, 0.03), (0.12, 0.02), side=(1, 0, 0), c=0.3)]
    if cut == "Dex":
        return [shell("Legging", CI_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("Shin", CI, [(-0.46, 0.4, 0.006, 0.04), (0.38, 0.42, 0.006, 0.05)], FACETS, n=3),
                band("Tie", DARK, 0.12, H - 0.004, 0.04), band("Tie2", DARK, -0.36, H - 0.012, 0.04)] + \
            chevron("Cut", (0, -(H + 0.052), -0.06), 0.14, 0.1) + chevron("Cut2", (0, -(H + 0.05), -0.2), 0.14, 0.1) + knee
    return shin(CI) + cuts + knee


def coldiron_boot(cut="Str"):
    return boot(CI, DARK) if cut == "Str" else boot(CI_LEATHER, DARK) + ([toe_cap(CI)] if cut == "Dex" else [])


# ---------- CRIMSON STEEL: the Sanguine knights of the blood houses.
# Smithing: CAST. Crimson metal will not take a hammer; it is poured into moulds. Forms are
# organic and ribbed, with no flat face and no rivet anywhere; seams run like veins, hems end in
# cast drips. Glossy deep red that pools almost black in the hollows. Motif: the droplet and rib.
CR = "CrimsonSteel#C8484C"
CRD = "CrimsonSteel#6A1C22"  # the hollows between the ribs
CR_LEATHER, CR_CLOTH = "Leather#4A1A1E", "Cloth#4A0E14"
ROUND8 = [(math.cos(a), math.sin(a)) for a in (math.pi / 4 * k for k in range(8))]
CR_BREAST = [(-0.5, 0.42, 0.01, 0.06), (-0.3, 0.44, 0.02, 0.11), (0.0, 0.5, 0.02, 0.15), (0.26, 0.5, 0.02, 0.13), (0.45, 0.36, 0.01, 0.04)]
CR_HALF = [(0.0, 0.4, 0.01, 0.05), (0.12, 0.48, 0.02, 0.12), (0.28, 0.5, 0.02, 0.13), (0.45, 0.36, 0.01, 0.04)]
CR_TEETH = [0.14, 0.24, 0.12, 0.27, 0.17, 0.27, 0.12, 0.24, 0.14]


def thorns(prefix, family, points, length=0.06, facing=(0, -1, 0)):
    return [forge.sweep(f"{prefix}{i}", family, kit.chamf(0.4), [p, (p[0] + facing[0] * length, p[1] + facing[1] * length, p[2] + facing[2] * length + 0.02)], [(0.02, 0.02), (0.0, 0.0)], side=(1, 0, 0) if facing[0] == 0 else (0, 1, 0)) for i, p in enumerate(points)]


def crown_path(base, top, bulge, angle=0.0, us=(-0.55, -0.46, -0.34, -0.18, 0.0, 0.18, 0.34, 0.46, 0.55), lift=0.0, lean=0.0):
    """Points over a helm_dome crown along the line through its top at `angle` (0 = brow to nape)."""
    s, c = math.sin(math.radians(angle)), math.cos(math.radians(angle))
    out = []
    for u in us:
        t = max(0.0, 1 - (abs(u) / R) ** bulge) ** (1 / bulge)
        out.append((-s * u, c * u + lean * t * t, base + (top - base) * t + lift))
    return out


def drip(name, family, top, length, size=0.05, out=(0, -1, 0)):
    """A cast drip: metal that ran down and set in a bulb."""
    x, y, z = top
    side = (1, 0, 0) if out[0] == 0 else (0, 1, 0)
    pts = [(x, y, z), (x, y, z - length * 0.5), (x + out[0] * 0.01, y + out[1] * 0.01, z - length * 0.85), (x + out[0] * 0.01, y + out[1] * 0.01, z - length)]
    return forge.sweep(name, family, ROUND8, pts, [(size * 0.7, size * 0.5), (size * 0.55, size * 0.45), (size, size * 0.8), (0, 0)], side=side)


def droplet(at, size=0.07, facing="front"):
    """Crimson's motif and its socket: a droplet, round below and drawn to a point above (the tinted stone)."""
    x, y, z = at
    n = _NORMAL[facing]
    pts = [(x, y, z + size * 1.6), (x, y, z + size * 0.6), (x, y, z), (x, y, z - size * 0.55), (x, y, z - size * 0.8)]
    side = (1, 0, 0) if n[0] == 0 else (0, 1, 0)
    return [forge.sweep("Gem", GEM, ROUND8, [tuple(p + k * 0.012 for p, k in zip(q, n)) for q in pts], [(0, 0), (size * 0.5, size * 0.4), (size, size * 0.6), (size * 0.8, size * 0.5), (0, 0)], side=side),
            forge.sweep("GemBed", CRD, ROUND8, pts, [(0, 0), (size * 0.75, size * 0.3), (size * 1.3, size * 0.4), (size * 1.1, size * 0.35), (0, 0)], side=side)]


def cast_ribs(prefix, rows, tops, p=2.0, drop=0.1, inner=0.06):
    """Ribs that follow the ribcage on a cast breast: each runs from the breastbone out and down to the side."""
    parts = []
    for i, z in enumerate(tops):
        for s in (-1, 1):
            pts = [kit.plate_point(rows, s * t, z - drop * t * t, p, lift=-0.004) for t in (inner, 0.3, 0.55, 0.8, 0.98)]
            parts.append(rib(f"{prefix}{i}{s}", CR, pts, scales=[(0.8, 0.6), (1.7, 1.6), (1.7, 1.6), (1.5, 1.4), (0.8, 0.6)]))
    return parts


def crimsonsteel_helm(cut="Str"):
    """A hounskull cast in one piece: ribs over the crown, no band and no rivet. Strength: a ribbed
    snout that stops at the mouth over a row of cast teeth. Dexterity: the ribbed skull open-faced,
    its cheeks ending in drips. Arcane: three cast ribs and a droplet as a cap over cloth."""
    spec, b = SHELLS["CrimsonSteel"], brow_of("CrimsonSteel")
    ribs = [rib(f"Rib{a}", CR, crown_path(b, spec["top"], spec["bulge"], a, lift=-0.01), out=(0, 0, 1), scales=[(0.8, 0.6)] + [(1.8, 1.6)] * 7 + [(0.8, 0.6)]) for a in (-38, 0, 38)]
    if cut == "Arc":
        cap = dict(b=0.2, top=0.7, bulge=3.0)
        soft = [rib(f"SoftRib{a}", CR, crown_path(0.2, 0.7, 3.0, a, lift=-0.004), out=(0, 0, 1), scales=[(0.8, 0.6)] + [(2.0, 1.6)] * 7 + [(0.8, 0.6)]) for a in (-38, 0, 38)]
        return kit.cloth_cap(CR_CLOTH) + soft + [kit.hband("SoftBand", CR, 0.2, R + 0.012, 0.05, 24)] + droplet((0, -(R + 0.03), 0.22), 0.05)
    skull = [kit.helm_dome("Skull", CRD, b, spec["top"], spec["bulge"])] + ribs
    if cut == "Dex":
        parts = skull + [wall("Back", CRD, 66, 294, -0.3, b - 0.04, R, 24), wall("Roll", CR, 66, 294, -0.34, -0.27, R + 0.02, 24), kit.hband("Brow", CR, b, R + 0.03, 0.05),
                         wall("CheekL", CRD, 30, 66, -0.42, b - 0.04, R + 0.012, 5, flare=[0.35, 0.7, 1, 1, 1, 1]), wall("CheekR", CRD, 294, 330, -0.42, b - 0.04, R + 0.012, 5, flare=[1, 1, 1, 1, 0.7, 0.35])]
        for s in (-1, 1):
            a = math.radians(s * 52)
            parts.append(drip(f"Drip{s}", CR, (math.sin(a) * (R + 0.02), -math.cos(a) * (R + 0.02), -0.3), 0.2, 0.045, (math.sin(a), -math.cos(a), 0)))
        return parts + droplet((0, -(R + 0.04), b + 0.02), 0.04)
    face = [(-0.22, R + 0.25, F), (0.0, R + 0.12, F), (b, F, F)]
    parts = skull + [wall("Back", CRD, 62, 298, -0.5, b - 0.04, R, 24), kit.hband("Brow", CR, b, R + 0.03, 0.05)] + kit.face("Visor", CRD + "@Visor", 62, face, 1.8, [(0.06, 0.105, -42, 42)])
    for a in (-22, 0, 22):  # ribs down the snout
        parts.append(kit.visor(f"SnoutRib{a}", CR + "@Visor", 62, face, 1.8, 0.012, zs=[-0.22, -0.1, 0.03], span=(a - 3.5, a + 3.5), thick=0.03, n=2))
    parts.append(kit.visor("Maw", "Steel#101012", 62, [(-0.5, F - 0.012, F - 0.02), (-0.2, F + 0.04, F - 0.02)], 1.8))
    for i, length in enumerate(CR_TEETH):
        ang = -44 + 11 * i
        x, y, z = kit.visor_point(62, face, ang, -0.22, 1.8, -0.012)
        t = math.radians(ang)
        parts.append(kit.block(f"Tooth{i}", CR + "@Visor", (x, y, z + 0.01), (x * 0.9, y * 0.9, z - length), (0.034, 0.02), (0.002, 0.004), side=(math.cos(t), math.sin(t), 0), c=0.3))
    return parts + droplet((0, -(R + 0.04), b + 0.02), 0.04)


def crimsonsteel_torso(cut="Str"):
    """Strength: a cuirass cast in one, its ridges following the ribcage and meeting at a droplet
    on the breastbone, the hem running out in drips. Dexterity: the upper breast alone on leather.
    Arcane: two ribs cupping the droplet, on a robe."""
    if cut == "Arc":
        parts = robe(CR_CLOTH, CR) + skirt("Skirt", CR_CLOTH, -0.8, 0.05)
        for i, x in enumerate((-0.44, -0.27, -0.09, 0.09, 0.27, 0.44)):  # the tunic's hem ends in a cast droplet fringe
            parts += [drip(f"Fringe{i}", CR, (x, FRONT - 0.05, -0.78), 0.13 + 0.06 * (i % 2), 0.045), drip(f"FringeB{i}", CR, (x, BACK + 0.05, -0.78), 0.13 + 0.06 * (i % 2), 0.045, (0, 1, 0))]
        for s in (-1, 1):
            parts.append(rib(f"Cup{s}", CR, [(s * 0.02, FRONT - 0.01, 0.02), (s * 0.14, FRONT - 0.016, 0.1), (s * 0.17, FRONT - 0.016, 0.24), (s * 0.1, FRONT - 0.012, 0.38), (s * 0.24, FRONT - 0.006, 0.47)],
                             scales=[(0.8, 0.6), (2.2, 1.8), (2.2, 1.8), (1.8, 1.6), (0.8, 0.6)]))
        return parts + droplet((0, FRONT - 0.012, 0.18), 0.075) + [band("Sash", CR_CLOTH, -0.38, H + 0.012, 0.1), drip("SashDrip", CR, (0.26, FRONT - 0.02, -0.34), 0.2, 0.04)]
    if cut == "Dex":
        parts = [jerkin(CR_LEATHER), kit.curved_plate("Breast", CRD, CR_HALF, 2.0, n=12)] + cast_ribs("Rib", CR_HALF, (0.4, 0.27, 0.14), drop=0.08)
        parts += [rib("Sternum", CR, [kit.plate_point(CR_HALF, 0, z, 2.0, lift=-0.004) for z in (0.02, 0.1, 0.2)], scales=[(0.8, 0.6), (2.0, 1.6), (0.8, 0.6)])]
        parts += [band("Strap", CR_LEATHER, 0.2, H + 0.004, 0.06), band("Belt", "Leather#2A1E1E", -0.38, H + 0.012, 0.09), drip("BeltDrip", CR, (0.0, FRONT - 0.02, -0.36), 0.16, 0.045)]
        return parts + droplet(kit.plate_point(CR_HALF, 0, 0.3, 2.0, lift=0.0), 0.055)
    parts = [shell("Cuirass", CRD, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]), kit.curved_plate("Breast", CRD, CR_BREAST, 2.0, n=12)]
    parts += cast_ribs("Rib", CR_BREAST, (0.4, 0.26, 0.12, -0.02, -0.16, -0.3))
    parts.append(rib("Sternum", CR, [kit.plate_point(CR_BREAST, 0, z, 2.0, lift=-0.004) for z in (-0.46, -0.3, -0.1, 0.1, 0.18)], scales=[(0.8, 0.6), (2.0, 1.6), (2.0, 1.6), (2.0, 1.6), (0.8, 0.6)]))
    parts.append(rib("Spine", CR, [(0, BACK + 0.01, -0.44), (0, BACK + 0.03, 0.0), (0, BACK + 0.012, 0.44)], out=(0, 1, 0), scales=[(0.8, 0.6), (2.2, 1.8), (0.8, 0.6)]))
    for i, (x, length) in enumerate(((-0.42, 0.24), (-0.26, 0.4), (-0.1, 0.28), (0.08, 0.46), (0.26, 0.3), (0.42, 0.22))):  # the hem runs out in a fringe of drips
        parts.append(drip(f"Drip{i}", CR, (x, FRONT - 0.03, -0.46), length, 0.075))
        parts.append(drip(f"DripB{i}", CR, (-x, BACK + 0.03, -0.46), length * 0.8, 0.06, (0, 1, 0)))
    return parts + droplet(kit.plate_point(CR_BREAST, 0, 0.3, 2.0, lift=0.0), 0.07)


def crimsonsteel_pauldron(cut="Str"):
    """A cast shoulder: one swelling cap, three ribs fanned over it, drips at its lower edge."""
    if cut == "DexOff":
        return [band("Strap", CR_LEATHER, 0.34, H + 0.004, 0.05)]
    if cut == "Arc":
        return [band("Seam", CR_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    big = cut == "Dex"
    reach = 0.16 if big else 0.12
    parts = [forge.lathe("Cap", CRD, [(0.2, 0.7), (0.48, 0.67), (H + reach + 0.05, 0.52), (H + reach + 0.08, 0.34), (H + reach + 0.02, 0.17), (H + reach - 0.08, 0.11)], 16)]
    for i, y in enumerate((-0.3, 0.0, 0.3)):
        parts.append(rib(f"Rib{i}", CR, [(0.24, y * 0.5, 0.68), (H + reach + 0.04, y * 0.85, 0.54), (H + reach + 0.09, y, 0.34), (H + reach + 0.03, y, 0.15)], out=(1, 0, 0), scales=[(0.8, 0.6), (2.2, 1.8), (2.2, 1.8), (0.8, 0.6)]))
        parts.append(drip(f"Drip{i}", CR, (H + reach + 0.02, y, 0.17), 0.2 + 0.08 * (i == 1), 0.055, (1, 0, 0)))
    return parts


def crimsonsteel_bracer(cut="Str"):
    ribs = [rib(f"Rib{i}", CR, [(H + 0.0, y, -0.4), (H + 0.022, y * 1.1, -0.05), (H + 0.004, y, 0.28)], out=(1, 0, 0), scales=[(0.8, 0.6), (2.0, 1.6), (0.8, 0.6)]) for i, y in enumerate((-0.22, 0.0, 0.22))]
    if cut == "Arc":
        return [shell("Sleeve", CR_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", CRD, [(H, -0.42), (H + 0.03, -0.36), (H + 0.03, -0.08), (H, -0.02)]),
                rib("Rib", CR, [(H + 0.03, 0, -0.4), (H + 0.045, 0, -0.22), (H + 0.03, 0, -0.04)], out=(1, 0, 0), scales=[(0.8, 0.6), (2.0, 1.6), (0.8, 0.6)])]
    return vambrace(CRD) + ribs + ([drip("Drip", CR, (0, H + 0.02, 0.3), 0.16, 0.05, (0, 1, 0))] if cut == "Str" else [])


def crimsonsteel_glove(cut="Str"):
    return gauntlet(CRD, cuff_top=1.0, flare=0.05) if cut == "Str" else glove(CR_LEATHER, 0.8)


def crimsonsteel_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", CR_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", CR_LEATHER, -0.3, H - 0.01, 0.06)]
    front = [rib(f"Rib{i}", CR, [(x, -(H - 0.01), -0.44), (x * 1.15, -(H + 0.03), 0.0), (x * 0.7, -(H + 0.012), 0.38)], scales=[(0.8, 0.6), (2.2, 1.8), (0.8, 0.6)]) for i, x in enumerate((-0.24, 0.0, 0.24))]
    knee = droplet((0, -(H + 0.02), 0.44), 0.07)[1:]
    if cut == "Dex":
        return [shell("Legging", CR_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("Shin", CRD, SHIN_BOWL, 2.0, n=8)] + \
            [rib("Rib", CR, [kit.plate_point(SHIN_BOWL, 0, z, 2.0, lift=-0.004) for z in (-0.44, -0.1, 0.2, 0.36)], scales=[(0.8, 0.6), (2.2, 1.8), (2.2, 1.8), (0.8, 0.6)])] + knee
    return shin(CRD) + front + knee


def crimsonsteel_boot(cut="Str"):
    return boot(CRD, DARK, point=0.12) if cut == "Str" else boot(CR_LEATHER, DARK, point=0.1)


# ---------- MITHRAL: the Leafguard of the elven ruins.
# Smithing: WOVEN AND LEAFED. Mithral is too light and springy for plate, so it is drawn into
# wire and beaten into leaf: fine mail under rows of thin overlapping leaf scales, stitched on
# with wire. Pale and bright, the thinnest armour of all. Motif: the leaf scale.
MI = "Silver#E0F0FF"
MI_WIRE = "Gold"
MI_LEATHER, MI_CLOTH = "Leather#8A9C90", "Cloth#A8C0B0"
LEAF = [(-0.5, 0.0), (-0.3, 0.012), (0.0, 0.016), (0.3, 0.012), (0.5, 0.0), (0.3, -0.008), (0.0, -0.012), (-0.3, -0.008)]


def leaf(name, family, base, tip, width=0.16, side=None):
    """A long leaf blade from base to tip, widest a third of the way along. side = the direction
    its width lies along (default: X for an upright leaf)."""
    mid = tuple(b + (t - b) * 0.35 for b, t in zip(base, tip))
    side = side or ((0, 0, 1) if abs(tip[2] - base[2]) < 0.6 * math.dist(base, tip) else (1, 0, 0))
    width *= 1.7
    return forge.sweep(name, family, LEAF, [base, mid, tip], [(width * 0.6, 1.6), (width, 2.0), (0.0, 0.0)], side=side)


def leaf_rows(prefix, rows, sign=-1, at=H + 0.02, length=0.24, width=0.1):
    """Rows of leaf scales on the front (sign -1) or back, tips down: rows = [(z, count, half span)],
    each row stitched on with a wire along its top."""
    parts = []
    for r, (z, count, half) in enumerate(rows):
        y = sign * (at + 0.006 * r)
        for i in range(count):
            x = 0.0 if count == 1 else -half + 2 * half * i / (count - 1)
            parts.append(leaf(f"{prefix}{r}_{i}", MI, (x, y, z), (x, y + sign * 0.03, z - length), width))
        parts.append(kit.conduit(f"{prefix}Wire{r}", [(-half - 0.06, y + sign * 0.014, z - 0.012), (half + 0.06, y + sign * 0.014, z - 0.012)], radius=0.009, family=MI_WIRE))
    return parts


def leaf_ring(prefix, family, z, count, r, a0, a1, length=0.3, width=0.14, lean=-0.04, up=True):
    """Leaves round a helm from angle a0 to a1, standing up and laid back against the crown."""
    parts = []
    for i in range(count):
        a = math.radians(a0 + (a1 - a0) * (i + 0.5) / count)
        s, c = math.sin(a), -math.cos(a)
        tip_r = r + lean
        parts.append(forge.sweep(f"{prefix}{i}", family, LEAF, [(s * r, c * r, z), (s * (r + lean * 0.3), c * (r + lean * 0.3), z + length * 0.35 * (1 if up else -1)), (s * tip_r, c * tip_r, z + length * (1 if up else -1))],
                                 [(width * 0.6, 1), (width, 1.2), (0.0, 0.0)], side=(-c, s, 0)))
    return parts


def mithral_helm(cut="Str"):
    """An open helm built of overlapping leaves swept back, with a pair of leaf wings. Strength:
    swept cheek guards and a leaf nasal. Dexterity: the same leafed skull, no cheeks. Arcane: a
    wreath of leaves on a wire circlet over a cloth cap."""
    spec, b = SHELLS["Mithral"], brow_of("Mithral")
    if cut == "Arc":
        return kit.cloth_cap(MI_CLOTH) + [kit.hband("SoftWire", MI_WIRE, 0.2, R + 0.01, 0.03, 24)] + leaf_ring("SoftLeaf", MI, 0.19, 9, R + 0.02, -150, 150, 0.48, 0.22, -0.06) + \
            socket("Gem", MI_WIRE, (0, -(R + 0.03), 0.22), 0.024)
    wings = []
    for s in (-1, 1):
        wings.append(kit.block(f"RigidWing{s}", MI, (s * (R + 0.04), -0.08, 0.2), (s * (R + 0.045), R + 0.25, 0.36), (0.012, 0.13), (0.004, 0.012), side=(1, 0, 0), c=0.3))
        wings.append(kit.block(f"RigidWingLow{s}", MI_WIRE, (s * (R + 0.052), -0.02, 0.1), (s * (R + 0.055), R + 0.14, 0.18), (0.01, 0.075), (0.004, 0.01), side=(1, 0, 0), c=0.3))
    skull = [kit.helm_dome("Skull", MI, b, spec["top"], spec["bulge"], lean=spec.get("lean", 0.0)), kit.hband("Brow", MI_WIRE, b, R + 0.03, 0.03)] + \
        leaf_ring("Leaf", MI, b - 0.02, 7, R + 0.03, -110, 110, 0.42, 0.26, -0.1) + leaf_ring("LeafBack", MI, b - 0.02, 4, R + 0.03, 110, 250, 0.36, 0.26, -0.1)
    if cut == "Dex":
        return skull + wings + [wall("Back", "Mail", 70, 290, -0.3, b - 0.02, R, 24)] + socket("Gem", MI_WIRE, (0, -(R + 0.045), b - 0.04), 0.02)
    parts = skull + wings + [wall("Back", "Mail", 62, 298, -0.5, b - 0.02, R, 24),
                             wall("CheekL", MI, 24, 62, -0.47, 0.02, R + 0.012, 5, flare=[0.3, 0.62, 0.9, 1, 1, 1]), wall("CheekR", MI, 298, 336, -0.47, 0.02, R + 0.012, 5, flare=[1, 1, 1, 0.9, 0.62, 0.3]),
                             kit.block("Nasal", MI, (0, -(R + 0.04), b), (0, -(R + 0.05), -0.22), (0.05, 0.012), (0.008, 0.008), side=(1, 0, 0), c=0.3)]
    return parts + socket("Gem", MI_WIRE, (0, -(R + 0.045), b - 0.04), 0.02)


YOKE = [(0.44, 7, 0.42), (0.31, 6, 0.36), (0.18, 5, 0.28), (0.05, 3, 0.16), (-0.08, 1, 0.0)]


def mithral_torso(cut="Str"):
    """Strength: a mail shirt under a yoke of leaf scales that thins out toward the waist, a hem
    of long leaves. Dexterity: two rows of the yoke on leather. Arcane: three leaves fanned round
    the focus, on a robe stitched with wire."""
    if cut == "Arc":
        parts = robe(MI_CLOTH, MI_WIRE) + skirt("Skirt", MI_CLOTH, -0.66, 0.04)
        for sign in (-1, 1):  # a pointed leaf skirt over the short tunic
            parts += [leaf(f"Skirt{sign}{i}", MI, (x, sign * (H + 0.03), -0.42), (x, sign * (H + 0.09), -0.8 - 0.1 * (i % 2 == 0)), 0.13) for i, x in enumerate((-0.42, -0.28, -0.14, 0.0, 0.14, 0.28, 0.42))]
        parts += [leaf(f"Fan{i}", MI, (0, FRONT - 0.012, 0.2), (dx, FRONT - 0.02, 0.2 + dz), 0.15) for i, (dx, dz) in enumerate(((-0.2, 0.2), (0.2, 0.2), (0.0, -0.3)))]
        parts += focus((0, FRONT - 0.034, 0.2), 0.045) + leaf_rows("Collar", [(0.47, 7, 0.42)], -1, H + 0.014, 0.13, 0.11)
        return parts + [kit.conduit("SashWire", [(-0.56, FRONT - 0.004, -0.36), (0.56, FRONT - 0.004, -0.36)], radius=0.014, family=MI_WIRE), band("Sash", MI_CLOTH, -0.38, H + 0.008, 0.1)]
    if cut == "Dex":
        parts = [jerkin(MI_LEATHER)] + leaf_rows("Yoke", YOKE[:2], -1) + leaf_rows("YokeBack", YOKE[:1], 1)
        parts += [band("Belt", DARK, -0.38, H + 0.012, 0.08), kit.conduit("BeltWire", [(-0.56, FRONT - 0.016, -0.38), (0.56, FRONT - 0.016, -0.38)], radius=0.012, family=MI_WIRE)]
        return parts + socket("Gem", MI_WIRE, (0, FRONT - 0.05, 0.4), 0.026)
    parts = [shell("Shirt", "Mail", STD_SHIRT)] + leaf_rows("Yoke", YOKE, -1, length=0.29, width=0.11) + leaf_rows("YokeBack", YOKE[:3], 1, length=0.29, width=0.11)
    for sign in (-1, 1):  # a hem of long leaves
        parts += [leaf(f"Hem{sign}{i}", MI, (x, sign * (H + 0.02), -0.4), (x, sign * (H + 0.08), -0.8 - 0.12 * (i % 2 == 0)), 0.13) for i, x in enumerate((-0.42, -0.28, -0.14, 0.0, 0.14, 0.28, 0.42))]
    parts += [band("Belt", DARK, -0.38, H + 0.012, 0.06), kit.conduit("BeltWire", [(-0.56, FRONT - 0.016, -0.38), (0.56, FRONT - 0.016, -0.38)], radius=0.012, family=MI_WIRE)]
    return parts + socket("Gem", MI_WIRE, (0, FRONT - 0.06, 0.4), 0.03)


def mithral_pauldron(cut="Str"):
    """Leaves laid down the arm like feathers, two swept up off the shoulder."""
    if cut == "DexOff":
        return [band("Strap", MI_LEATHER, 0.34, H + 0.004, 0.05)]
    if cut == "Arc":
        return [band("Seam", MI_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    k = 1.3 if cut == "Dex" else 1.0
    parts = [lame("Mail", "Mail", 0.62, 0.2, 0.42, H + 0.02), band("Wire", MI_WIRE, 0.56, H + 0.03, 0.018)]
    for row, z in enumerate((0.56, 0.38, 0.2)[:2 if cut == "Dex" else 3]):
        for i in range(3):
            y = (-0.26 + i * 0.26) * (1 - 0.1 * row)
            parts.append(leaf(f"Leaf{row}{i}", MI, (H + 0.05 + row * 0.015, y, z), (H + 0.12 * k + row * 0.015, y * 1.1, z - 0.4 * k), 0.13 * k, (0, 1, 0)))
    for i, y in enumerate((-0.16, 0.16)):  # two leaves swept up and out
        parts.append(leaf(f"Sweep{i}", MI, (H - 0.02, y, 0.52), (H + 0.3 * k, y * 1.6, 0.82), 0.12 * k, (0, 1, 0)))
    return parts


def mithral_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", MI_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), band("Wire", MI_WIRE, -0.36, H + 0.004, 0.02), band("Wire2", MI_WIRE, -0.24, H + 0.006, 0.02), leaf("Leaf", MI, (H + 0.012, 0, -0.4), (H + 0.03, 0, 0.0), 0.12, (0, 1, 0))]
    under = shell("Sleeve", "Mail" if cut == "Str" else MI_LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)])
    leaves = [leaf(f"Leaf{i}", MI, (H + 0.012, y, 0.3), (H + 0.035, y * 0.8, -0.42), 0.11, (0, 1, 0)) for i, y in enumerate((-0.22, 0.0, 0.22) if cut == "Str" else (0.0,))]
    return [under, band("Wire", MI_WIRE, 0.27, H + 0.012, 0.02)] + leaves


def mithral_glove(cut="Str"):
    return glove("Mail") + [leaf("Leaf", MI, (0, -(H + 0.02), 0.9), (0, -(H + 0.04), 0.3), 0.12)] if cut == "Str" else glove(MI_LEATHER, 0.8)


def mithral_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", MI_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wire", MI_WIRE, -0.3, H - 0.006, 0.02), band("Wire2", MI_WIRE, -0.2, H - 0.004, 0.02)]
    under = shell("Legging", "Mail" if cut == "Str" else MI_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)])
    xs = (-0.24, 0.0, 0.24) if cut == "Str" else (0.0,)
    return [under, band("Wire", MI_WIRE, 0.38, H + 0.004, 0.02)] + [leaf(f"Leaf{i}", MI, (x, -(H + 0.012), 0.56 if x == 0 else 0.4), (x * 0.8, -(H + 0.04), -0.44), 0.11) for i, x in enumerate(xs)]


def mithral_boot(cut="Str"):
    return boot(MI_LEATHER, DARK, point=0.14) + ([leaf("Leaf", MI, (0, -0.1, 0.06), (0, -1.0, -0.3), 0.3)] if cut == "Str" else [])


# ---------- ADAMANTINE: the Bastion, siege plate of the deep forges.
# Smithing: GROUND. Adamantine cannot be forged at all: it is ground out of solid blocks, which
# takes months, so there are few pieces and each is massive. Thick blocks with wide ground bevels
# and no ornament, locked together with dovetail keys. Dark green with a hard gloss on the bevels.
# Motif: the bevelled key block.
AD = "Steel#3E5C4A"
ADK = "Steel#7A9A84"  # the keys are ground from a paler vein
AD_LEATHER, AD_CLOTH = "Leather#34503C", "Cloth#3E5A46"


def ground(name, a, b, size, bevel=0.78, side=(1, 0, 0), family=AD, c=0.1):
    """A ground block: it stands from a (its base) out to b (its face), the face smaller by the bevel."""
    return forge.sweep(name, family, kit.chamf(c), [a, tuple(p + (q - p) * 0.55 for p, q in zip(a, b)), b], [size, size, (size[0] * bevel, size[1] * bevel)], side=side)


def key(name, at, half=0.09, tall=0.05, out=(0, -1, 0), upright=False):
    """A dovetail key across a joint: a bow tie of paler metal let in flush."""
    x, y, z = at
    if out[0]:
        ends = [(x, y - half, z), (x, y, z), (x, y + half, z)]
    elif upright:
        ends = [(x, y, z - half), (x, y, z), (x, y, z + half)]
    else:
        ends = [(x - half, y, z), (x, y, z), (x + half, y, z)]
    first, last = ends[0], ends[-1]
    along = tuple(q - p for p, q in zip(first, last))
    side = (along[1] * out[2] - along[2] * out[1], along[2] * out[0] - along[0] * out[2], along[0] * out[1] - along[1] * out[0])
    return forge.sweep(name, ADK, kit.chamf(0.05), ends, [(tall, 0.014), (tall * 0.45, 0.014), (tall, 0.014)], side=side)


def adamantine_helm(cut="Str"):
    """A monolith: a flat-topped great helm of bevelled planes with two short ground horns.
    Strength: a plain face block with one sight. Dexterity: the same block open-faced between
    cheek blocks. Arcane: a ground band with the two horns over a cloth cap."""
    b = brow_of("Adamantine")
    def horns(z, soft=""):
        return [ground(f"Rigid{soft}Horn{s}", (s * (R - 0.04), 0.0, z), (s * (R + 0.2), 0.0, z + 0.22), (0.1, 0.1), 0.45, side=(0, 1, 0)) for s in (-1, 1)]
    if cut == "Arc":
        return kit.cloth_cap(AD_CLOTH) + [ground("RigidCap", (0, 0, 0.3), (0, 0, 0.68), (R - 0.02, R - 0.02), 0.82)] + [forge.lathe("Band", AD, [(R - 0.01, 0.1), (R + 0.04, 0.13), (R + 0.04, 0.27), (R - 0.01, 0.3)], 8)] + horns(0.16) + \
            [key("Key", (0, -(R + 0.075), 0.2), 0.09, 0.05)] + socket("Gem", ADK, (0, -(R + 0.08), 0.2), 0.02)
    parts = great_shell("Adamantine", AD, AD, a=62 if cut == "Str" else 68, band=False) + horns(b - 0.02)
    if cut == "Dex":
        for s in (-1, 1):
            parts.append(ground(f"RigidCheek{s}", (s * (R - 0.02), -0.34, -0.14), (s * (R + 0.07), -0.34, -0.14), (0.2, 0.3), 0.7, side=(0, 1, 0)))
        return parts + [key("RigidKey", (0, -(R + 0.062), b - 0.06), 0.1, 0.05)]
    parts += kit.face("Face", AD + "@Visor", 62, flat(b, F + 0.02), 1.5, [(0.04, 0.09, -38, 38)])
    return parts + [key("RigidKey", (0, -(R + 0.09), -0.2), 0.11, 0.06), key("RigidKey2", (0, -(R + 0.09), -0.38), 0.11, 0.06)] + socket("Gem", ADK, (0, -(R + 0.07), b + 0.06), 0.022)


def adamantine_torso(cut="Str"):
    """Strength: one thick bevelled breast block keyed into two shoulder blocks, a belly block
    and two hip blocks. Dexterity: the breast block alone, smaller, on leather. Arcane: a
    bevelled key block round the focus and a collar block, on a robe."""
    belt_block = [ground("BeltBlock", (0, FRONT + 0.0, -0.4), (0, FRONT - 0.11, -0.4), (0.25, 0.13), 0.7), key("BeltKey", (0, FRONT - 0.115, -0.4), 0.09, 0.05)]  # one keyed block closes the belt
    if cut == "Arc":
        parts = robe(AD_CLOTH, AD) + [ground("Pectoral", (0, FRONT + 0.01, 0.2), (0, FRONT - 0.07, 0.2), (0.15, 0.17), 0.6), ground("Collar", (0, FRONT + 0.01, 0.44), (0, FRONT - 0.05, 0.44), (0.3, 0.05), 0.8),
                                     key("Key", (0, FRONT - 0.02, 0.38), 0.07, 0.04, upright=True)]
        return parts + focus((0, FRONT - 0.072, 0.2), 0.05) + [band("Sash", AD_LEATHER, -0.38, H + 0.012, 0.1)] + belt_block
    if cut == "Dex":
        parts = [jerkin(AD_LEATHER), ground("Breast", (0, FRONT + 0.02, 0.22), (0, FRONT - 0.11, 0.22), (0.4, 0.21), 0.72), band("Strap", DARK, 0.22, H + 0.004, 0.07)]
        parts += [key(f"Key{s}", (s * 0.41, FRONT - 0.03, 0.22), 0.08, 0.045) for s in (-1, 1)] + [band("Belt", DARK, -0.4, H + 0.012, 0.09)] + belt_block
        return parts + socket("Gem", ADK, (0, FRONT - 0.115, 0.22), 0.03)
    parts = [shell("Under", AD, [(0.5, -0.5), (0.52, -0.3), (H + 0.03, -0.05), (H + 0.03, 0.3), (0.52, 0.44), (0.36, 0.5)]),
             ground("Breast", (0, FRONT + 0.02, 0.16), (0, FRONT - 0.16, 0.16), (0.47, 0.3), 0.7), ground("Belly", (0, FRONT + 0.02, -0.3), (0, FRONT - 0.09, -0.3), (0.4, 0.13), 0.78),
             ground("BackBlock", (0, BACK - 0.02, 0.1), (0, BACK + 0.12, 0.1), (0.46, 0.36), 0.72)]
    for s in (-1, 1):
        parts += [ground(f"Yoke{s}", (s * 0.4, 0, 0.42), (s * 0.4, 0, 0.6), (0.13, 0.62), 0.75, side=(1, 0, 0)), key(f"Key{s}", (s * 0.36, FRONT - 0.06, 0.44), 0.08, 0.05, upright=True)]
    parts += [ground("Hip", (0, FRONT + 0.0, -0.62), (0, FRONT - 0.13, -0.62), (0.34, 0.16), 0.72), key("HipKey", (0, FRONT - 0.135, -0.62), 0.1, 0.055)]  # a single keyed belt block
    parts.append(key("BellyKey", (0, FRONT - 0.1, -0.16), 0.09, 0.05, upright=True))
    return parts + socket("Gem", ADK, (0, FRONT - 0.165, 0.16), 0.04)


def adamantine_pauldron(cut="Str"):
    """One massive bevelled block on the shoulder, keyed to a smaller block down the arm."""
    if cut == "DexOff":
        return [band("Strap", DARK, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", AD_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    out = 0.36 if cut == "Dex" else 0.3
    parts = [ground("Block", (0.02, 0, 0.3), (0.02, 0, 0.84), (0.5 + out, 0.6), 0.6, side=(1, 0, 0), c=0.06)]
    if cut == "Str":
        parts += [ground("Lower", (H - 0.04, 0, 0.14), (H + 0.12, 0, 0.14), (0.5, 0.16), 0.75, side=(0, 1, 0)), key("Key", (H + 0.125, 0, 0.3), 0.08, 0.05, (1, 0, 0))]
    return parts


def adamantine_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", AD_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", AD, [(H, -0.42), (H + 0.05, -0.38), (H + 0.05, -0.12), (H, -0.08)]), key("Key", (H + 0.052, 0, -0.25), 0.08, 0.05, (1, 0, 0))]
    parts = [shell("Vambrace", AD, [(H - 0.01, -0.44), (H + 0.05, -0.38), (H + 0.05, 0.26), (H + 0.01, 0.34)]), key("Key", (H + 0.052, 0, -0.06), 0.09, 0.05, (1, 0, 0))]
    return parts + ([ground("Elbow", (0, H - 0.02, 0.44), (0, H + 0.12, 0.44), (0.2, 0.16), 0.6)] if cut == "Str" else [])


def adamantine_glove(cut="Str"):
    return gauntlet(AD, cuff_top=1.0, flare=0.09) if cut == "Str" else glove(AD_LEATHER, 0.8)


def adamantine_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", AD_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", AD_LEATHER, -0.3, H - 0.01, 0.06)]
    knee = [ground("Knee", (0, -(H - 0.02), 0.46), (0, -(H + 0.13), 0.46), (0.22, 0.14), 0.6)]
    if cut == "Dex":
        return [shell("Legging", AD_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), ground("Shin", (0, -(H - 0.02), -0.06), (0, -(H + 0.07), -0.06), (0.42, 0.38), 0.8), band("Tie", DARK, 0.1, H - 0.004, 0.05)] + knee
    return [shell("Greave", AD, [(H - 0.02, -0.48), (H + 0.05, -0.42), (H + 0.05, 0.3), (H + 0.01, 0.38)]), key("Key", (0, -(H + 0.052), -0.06), 0.1, 0.055)] + knee


def adamantine_boot(cut="Str"):
    return boot(AD, DARK, toe=1.08) if cut == "Str" else boot(AD_LEATHER, DARK)


# ---------- SILVER: the Nightwardens who walk the Valley after dark.
# Smithing: CHASED. Silver is worked from the front with punches and gravers: thin plates
# stiffened with flutes that fan out from the waist and the brow, borders engraved and filled
# with black inlay, small pins. Cool and bright, dark in the flutes. Motif: the flute fan with a crescent.
AG = "Silver"
NIELLO = "Steel#14161C"
MOON = "Silver#F4F8FF"
NIGHT = "Cloth#1A1A1E"
AG_LEATHER = "Leather#2A2A2E"
AG_BREAST = [(-0.34, 0.4, 0.008, 0.05), (-0.1, 0.46, 0.012, 0.09), (0.2, 0.5, 0.012, 0.1), (0.36, 0.48, 0.01, 0.07), (0.45, 0.34, 0.006, 0.03)]
AG_HALF = [(0.02, 0.42, 0.008, 0.05), (0.16, 0.48, 0.012, 0.09), (0.34, 0.48, 0.01, 0.07), (0.45, 0.34, 0.006, 0.03)]


def fan(prefix, rows, count=9, spread=62, z_top=0.4, family=AG):
    """Silver's motif: flutes fanning up a plate from the middle of its lower edge."""
    z0 = min(r[0] for r in rows) + 0.02
    parts = []
    for i in range(count):
        a = math.radians(-spread + 2 * spread * i / (count - 1))
        reach = (z_top - z0) / max(0.25, math.cos(a))
        pts = []
        for f in (0.12, 0.45, 0.75, 1.0):
            t, z = math.sin(a) * reach * f * 0.62, z0 + math.cos(a) * reach * f
            w = kit.plate_point(rows, 0, z)  # clamp to the plate's width at that height
            half = max(r[1] for r in rows)
            pts.append(kit.plate_point(rows, max(-0.96, min(0.96, t / half)), min(z, z_top), lift=-0.004))
        parts.append(rib(f"{prefix}{i}", family, pts, scales=[(0.7, 0.6), (1.6, 1.5), (1.6, 1.5), (0.7, 0.6)]))
    return parts


def inlay(name, points, out=(0, -1, 0), width=0.014):
    """An engraved border filled with black."""
    return strip(name, NIELLO, points, out, width, 0.006)


def bordered(prefix, rows, z_top):
    """Black inlaid borders along a breast's neck and waist."""
    lo = min(r[0] for r in rows)
    return [inlay(f"{prefix}Top", [kit.plate_point(rows, t / 4 * 0.9, z_top, lift=0.003) for t in range(-4, 5)]), inlay(f"{prefix}Low", [kit.plate_point(rows, t / 4 * 0.9, lo + 0.03, lift=0.003) for t in range(-4, 5)])]


def throat_moon(at, radius=0.12):
    x, y, z = at
    return [kit.crescent("Moon", MOON, at, radius=radius, width=radius * 0.5, depth=0.03, span=112)]


def silver_helm(cut="Str"):
    """A fluted helm: flutes fan from the brow over the crown, a crescent on the brow. Strength:
    a T-shaped sight. Dexterity: the fluted skull open-faced. Arcane: a chased circlet with the
    crescent over a cloth cap."""
    spec, b = SHELLS["Silver"], brow_of("Silver")
    if cut == "Arc":
        return kit.cloth_cap(NIGHT) + [kit.hband("SoftCirclet", AG, 0.2, R + 0.012, 0.08, 24), kit.hband("SoftInlay", NIELLO, 0.2, R + 0.02, 0.02, 24),
                                      kit.crescent("RigidCrescent", MOON, (0, -(R + 0.05), 0.36), radius=0.2, width=0.09, depth=0.035, span=112)] + socket("Gem", AG, (0, -(R + 0.04), 0.2), 0.024)
    flutes = []
    for ang in range(0, 360, 30):
        t = math.radians(ang)
        pts = []
        for u in (0.12, 0.4, 0.62, 0.8, 0.92):
            r = (R + 0.004) * (1 - u ** spec["bulge"]) ** (1 / spec["bulge"])
            pts.append((math.sin(t) * r, -math.cos(t) * r, b + (spec["top"] - b) * u + 0.004))
        flutes.append(rib(f"DomeFlute{ang}", AG, pts, out=(math.sin(t), -math.cos(t), 0.6), scales=[(0.7, 0.6), (1.5, 1.4), (1.5, 1.4), (1.5, 1.4), (0.7, 0.6)]))
    skull = [kit.helm_dome("Skull", AG, b, spec["top"], spec["bulge"]), kit.hband("Brow", AG, b, R + 0.03, 0.06), kit.hband("BrowInlay", NIELLO, b, R + 0.044, 0.018)] + flutes
    moon = kit.crescent("RigidCrescent", MOON, (0, -(R + 0.075), b + 0.2), radius=0.25 if cut == "Str" else 0.2, width=0.11 if cut == "Str" else 0.09, depth=0.04, span=112)
    if cut == "Dex":
        return skull + [moon, wall("Back", AG, 70, 290, -0.3, b - 0.04, R, 24), wall("BackInlay", NIELLO, 70, 290, -0.3, -0.27, R + 0.012, 24)] + socket("Gem", AG, (0, -(R + 0.055), b), 0.024)
    parts = skull + [moon, wall("Back", AG, 62, 298, -0.5, b - 0.04, R, 24)] + kit.face("Mask", AG + "@Visor", 62, flat(b), 1.5, [(0.03, 0.085, -40, 40), (-0.5, 0.03, -4.5, 4.5)])
    for ang in range(72, 289, 18):  # the fluting runs on down the back
        t = math.radians(ang)
        parts.append(kit.block(f"Flute{ang}", AG, (math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), -0.43), (math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), b - 0.05), (0.014, 0.012), side=(math.cos(t), math.sin(t), 0), c=0.4))
    return parts + socket("Gem", AG, (0, -(R + 0.055), b), 0.024)


def silver_torso(cut="Str"):
    """Strength: a fluted fan cuirass with black engraved borders, a crescent at the throat, fan
    tassets. Dexterity: the upper fan on leather. Arcane: a small fan under the crescent cupping
    the focus, on a robe."""
    if cut == "Arc":
        small = [(0.02, 0.1, 0.004, 0.02), (0.16, 0.2, 0.006, 0.04), (0.26, 0.22, 0.006, 0.035)]
        parts = robe(NIGHT, AG) + [kit.curved_plate("Pectoral", AG, small, 2.0, n=8)] + fan("Flute", small, 5, 56, 0.25) + throat_moon((0, FRONT - 0.03, 0.4), 0.13)
        return parts + focus((0, FRONT - 0.04, 0.33), 0.04) + [band("Sash", AG_LEATHER, -0.38, H + 0.012, 0.09), inlay("SashInlay", [(-0.5, FRONT - 0.006, -0.38), (0.5, FRONT - 0.006, -0.38)])]
    if cut == "Dex":
        parts = [jerkin(AG_LEATHER), kit.curved_plate("Breast", AG, AG_HALF, 2.0, n=12)] + fan("Flute", AG_HALF, 7, 60, 0.4) + bordered("Border", AG_HALF, 0.42) + throat_moon((0, FRONT - 0.03, 0.47), 0.1)
        parts += [band("Strap", AG_LEATHER, 0.2, H + 0.004, 0.05)] + kit.buckle_belt("Belt", NIGHT, AG)
        return parts + socket("Gem", AG, (0, FRONT - 0.045, 0.47), 0.022)
    parts = [shell("Cuirass", AG, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)]), kit.curved_plate("Breast", AG, AG_BREAST, 2.0, n=12)]
    parts += fan("Flute", AG_BREAST, 11, 64, 0.4) + bordered("Border", AG_BREAST, 0.42) + throat_moon((0, FRONT - 0.03, 0.47), 0.12)
    apron = [(-0.9, 0.36, 0.03, 0.05), (-0.68, 0.3, 0.03, 0.07), (-0.42, 0.14, 0.02, 0.05)]  # a fluted fan apron opening downward from the belt
    parts.append(kit.curved_plate("Apron", AG, apron, 2.0, n=8))
    parts += [rib(f"ApronFlute{k}", AG, [(dx * 0.3, FRONT - 0.05, -0.44), (dx, FRONT - 0.075, -0.86)]) for k, dx in enumerate((-0.28, -0.14, 0.0, 0.14, 0.28))]
    parts.append(inlay("ApronInlay", [(-0.34, FRONT - 0.05, -0.88), (0.34, FRONT - 0.05, -0.88)]))
    parts += kit.buckle_belt("Belt", NIGHT, AG)
    return parts + socket("Gem", AG, (0, FRONT - 0.045, 0.47), 0.024)


def silver_pauldron(cut="Str"):
    """A fluted fan over the shoulder, flaring like a shell at its lower edge, bordered in black."""
    if cut == "DexOff":
        return [band("Strap", AG_LEATHER, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", NIGHT, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    flare = 0.3 if cut == "Dex" else 0.24
    parts = [forge.lathe("Shell", AG, [(0.18, 0.7), (0.42, 0.67), (H + 0.04, 0.56), (H + flare * 0.6, 0.36), (H + flare, 0.14), (H + flare - 0.03, 0.12), (H + flare * 0.5, 0.34), (H, 0.5)], 16, square=4),
             forge.lathe("Inlay", NIELLO, [(H + flare - 0.012, 0.17), (H + flare + 0.006, 0.15), (H + flare + 0.004, 0.125), (H + flare - 0.02, 0.13)], 16, square=4)]
    for i, y in enumerate((-0.36, -0.18, 0.0, 0.18, 0.36)):
        parts.append(rib(f"Flute{i}", AG, [(0.3, y * 0.4, 0.69), (H + 0.05, y * 0.8, 0.57), (H + flare * 0.62, y, 0.37), (H + flare, y * 1.1, 0.16)], out=(1, 0, 0), scales=[(0.7, 0.6), (1.7, 1.5), (1.7, 1.5), (0.7, 0.6)]))
    return parts


def silver_bracer(cut="Str"):
    flutes = [rib(f"Flute{i}", AG, [(H + 0.0, 0, -0.4), (H + 0.02, y * 0.6, -0.05), (H + 0.004, y, 0.27)], out=(1, 0, 0), scales=[(0.7, 0.6), (1.6, 1.5), (0.7, 0.6)]) for i, y in enumerate((-0.3, -0.15, 0.0, 0.15, 0.3))]
    if cut == "Arc":
        return [shell("Sleeve", NIGHT, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", AG, [(H, -0.42), (H + 0.03, -0.36), (H + 0.03, -0.08), (H, -0.02)]), band("Inlay", NIELLO, -0.08, H + 0.03, 0.018)]
    return vambrace(AG) + flutes + [band("Inlay", NIELLO, 0.27, H + 0.004, 0.018)] + ([dome("Couter", AG, (0, H + 0.02, 0.46), 0.16, "back")] if cut == "Str" else [])


def silver_glove(cut="Str"):
    return gauntlet(AG, cuff_top=1.0, flare=0.05) + [band("CuffInlay", NIELLO, 0.95, H + 0.055, 0.02)] if cut == "Str" else glove(AG_LEATHER, 0.8)


def silver_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", NIGHT, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", AG_LEATHER, -0.3, H - 0.01, 0.06)]
    flutes = [rib(f"Flute{i}", AG, [(0, -(H - 0.012), -0.44), (x * 0.6, -(H + 0.03), 0.0), (x, -(H + 0.012), 0.36)], scales=[(0.7, 0.6), (1.6, 1.5), (0.7, 0.6)]) for i, x in enumerate((-0.3, -0.15, 0.0, 0.15, 0.3))]
    knee = [dome("Poleyn", AG, (0, -H - 0.01, 0.48), 0.18, "front"), band("Inlay", NIELLO, 0.34, H + 0.002, 0.018)]
    if cut == "Dex":
        return [shell("Legging", AG_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("Shin", AG, SHIN_BOWL, 2.0, n=8)] + fan("ShinFlute", SHIN_BOWL, 5, 40, 0.36) + knee[:1]
    return shin(AG) + flutes + knee


def silver_boot(cut="Str"):
    return boot(AG, DARK, point=0.1) if cut == "Str" else boot(AG_LEATHER, DARK, point=0.1)


# ---------- GOLD: the Sunwardens of the Gilded Path.
# Smithing: GILDED. Gold is too soft to stop a blade, so the armour is dark steel with gold laid
# over it: gold sheet on the main faces, dark steel showing at every joint and edge; ornament is
# applied on top, straight rays and rows of small beads. Motif: the sun's rays.
AU = "Gold"
AUD = "Steel#2A2A30"  # the dark steel core
AU_LEATHER, AU_CLOTH = "Leather#B8A47C", "Cloth#E8E0C8"
AU_BREAST = [(-0.3, 0.36, 0.014, 0.05), (-0.1, 0.42, 0.016, 0.09), (0.16, 0.45, 0.016, 0.1), (0.36, 0.42, 0.014, 0.06), (0.43, 0.3, 0.012, 0.03)]
AU_HALF = [(0.04, 0.38, 0.014, 0.05), (0.2, 0.44, 0.016, 0.09), (0.36, 0.42, 0.014, 0.06), (0.43, 0.3, 0.012, 0.03)]


def sunburst(prefix, family, at, r0, r1, count=12, facing="front", stretch=1.0):
    x, y, z = at
    parts = []
    for i in range(count):
        a = 2 * math.pi * i / count
        length = r1 if i % 2 == 0 else (r0 + r1) / 2
        if facing == "front":
            p0, p1 = (x + math.cos(a) * r0 * stretch, y, z + math.sin(a) * r0), (x + math.cos(a) * length * stretch, y, z + math.sin(a) * length)
            side = (0, 1, 0)
        else:
            p0, p1 = (x, y + math.cos(a) * r0, z + math.sin(a) * r0 * stretch), (x, y + math.cos(a) * length, z + math.sin(a) * length * stretch)
            side = (1, 0, 0)
        parts.append(forge.sweep(f"{prefix}{i}", family, kit.chamf(0.3), [p0, p1], [(0.034, 0.014), (0.005, 0.008)], side=side))
    return parts


def beads(prefix, points, facing="front", size=0.02):
    return kit.rivets(prefix, AU, points, size, facing)


def gilt_breast(prefix, rows, sun_z, rays):
    """A dark breastplate with gold laid over its face: a sunburst of applied rays, bead rows on the borders."""
    dark = [(z, w + 0.05, max(0.0, e - 0.012), m - 0.014) for z, w, e, m in rows]
    lo, hi = rows[0][0], rows[-1][0]
    parts = [kit.curved_plate(prefix + "Core", AUD, [(lo - 0.04,) + dark[0][1:]] + dark[1:-1] + [(hi + 0.03,) + dark[-1][1:]], 2.0, n=10), kit.curved_plate(prefix, AU, rows, 2.0, n=10)]
    centre = kit.plate_point(rows, 0, sun_z, lift=0.004)
    parts += [dome(prefix + "Sun", AU, centre, 0.085, "front", 0.035, 12)] + sunburst(prefix + "Ray", AU, (0, centre[1] - 0.006, sun_z), 0.09, rays, 16, stretch=0.8)
    parts += beads(prefix + "BeadTop", [kit.plate_point(rows, t / 4 * 0.86, hi - 0.03, lift=0.002) for t in range(-4, 5)]) + beads(prefix + "BeadLow", [kit.plate_point(rows, t / 4 * 0.86, lo + 0.03, lift=0.002) for t in range(-4, 5)])
    return parts


def halo(name="RigidHalo", z=0.04, radius=0.74):
    """The Sunwarden's halo: a thin ring standing behind the head."""
    return forge.place(forge.arc(name, AU, radius, 0, 360, [(-0.014, -0.03), (0.014, -0.03), (0.014, 0.03), (-0.014, 0.03)], 32), at=(0, 0.16, z), rot=(90, 0, 0))


def crown_points(prefix, z, tall=0.17):
    parts = []
    for i in range(12):
        ang = 30 * i
        t = math.radians(ang)
        x, y = math.sin(t) * (R + 0.04), -math.cos(t) * (R + 0.04)
        h = tall * 0.65 if ang in (90, 270) else tall
        parts.append(kit.block(f"{prefix}{i}", AU, (x, y, z + 0.015), (x * 1.05, y * 1.05, z + h), (0.085, 0.018), (0.004, 0.008), side=(math.cos(t), math.sin(t), 0), c=0.2))
    return parts


def gold_helm(cut="Str"):
    """A crowned great helm, gold over dark, with the halo. Strength: a gilded face with one
    sight. Dexterity: the crowned skull open-faced. Arcane: the crown and the halo over a cloth cap."""
    spec, b = SHELLS["Gold"], brow_of("Gold")
    if cut == "Arc":
        return kit.cloth_cap(AU_CLOTH) + [kit.hband("SoftCirclet", AUD, 0.2, R + 0.012, 0.07, 24)] + crown_points("SoftPoint", 0.21, 0.15) + [halo("RigidHalo", 0.04, 0.72)] + \
            beads("SoftBead", [(math.sin(math.radians(a)) * (R + 0.03), -math.cos(math.radians(a)) * (R + 0.03), 0.2) for a in range(15, 360, 30)], "up", 0.018) + socket("Gem", AU, (0, -(R + 0.04), 0.2), 0.024)
    skull = [kit.helm_dome("Skull", AU, b, spec["top"], spec["bulge"]), kit.hband("Brow", AUD, b, R + 0.036, 0.05)] + crown_points("Point", b) + [halo()]
    if cut == "Dex":
        return skull + [wall("Back", AUD, 70, 290, -0.3, b - 0.04, R, 24), wall("BackGilt", AU, 78, 282, -0.24, b - 0.1, R + 0.012, 24)] + socket("Gem", AU, (0, -(R + 0.062), b), 0.026)
    parts = skull + [wall("Back", AUD, 62, 298, -0.5, b - 0.04, R, 24), wall("BackGilt", AU, 72, 288, -0.42, b - 0.1, R + 0.012, 24)]
    parts += kit.face("Face", AU + "@Visor", 62, flat(b), 1.5, [(0.05, 0.095, -40, 40)] + breaths(12, 9, 3, -0.36, -0.14, 1.8))
    for s in (-1, 1):  # dark steel shows down the face plate's edges
        parts.append(kit.visor(f"FaceEdge{s}", AUD + "@Visor", 62, flat(b), 1.5, 0.006, zs=[-0.5, b], span=(min(s * 54, s * 62), max(s * 54, s * 62)), thick=0.03, n=2))
    return parts + socket("Gem", AU, (0, -(R + 0.062), b), 0.026)


def gold_torso(cut="Str"):
    """Strength: a dark breastplate carrying a sunburst of applied gold rays, bead rows on the
    borders, gilded tassets cut to ray points. Dexterity: the upper breast and its sun on
    leather. Arcane: a sun pectoral round the focus under a beaded collar, on a robe."""
    if cut == "Arc":
        parts = robe(AU_CLOTH, AU) + [dome("Pectoral", AUD, (0, FRONT - 0.004, 0.2), 0.16, "front", 0.03, 14)] + sunburst("Ray", AU, (0, FRONT - 0.026, 0.2), 0.07, 0.22, 16, stretch=0.8)
        parts += focus((0, FRONT - 0.036, 0.2), 0.05) + [band("Collar", AUD, 0.42, H + 0.02, 0.07)] + beads("CollarBead", [(x, -(H + 0.036), 0.42) for x in (-0.4, -0.24, -0.08, 0.08, 0.24, 0.4)])
        return parts + [band("Sash", AU_LEATHER, -0.38, H + 0.012, 0.09)] + beads("SashBead", [(x, -(H + 0.03), -0.38) for x in (-0.3, -0.15, 0.0, 0.15, 0.3)])
    if cut == "Dex":
        parts = [jerkin(AU_LEATHER)] + gilt_breast("Breast", AU_HALF, 0.24, 0.17) + [band("Strap", AU_LEATHER, 0.2, H + 0.004, 0.05)] + kit.buckle_belt("Belt", WINE, AU)
        return parts + socket("Gem", AU, kit.plate_point(AU_HALF, 0, 0.24, lift=0.036), 0.03)
    parts = [shell("Cuirass", AUD, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])] + gilt_breast("Breast", AU_BREAST, 0.12, 0.3)
    for s in (-1, 1):  # gilded tassets cut to ray points
        for k, (dx, drop) in enumerate(((-0.14, 0.26), (0.0, 0.36), (0.14, 0.26))):
            x = s * 0.27 + dx
            parts.append(kit.block(f"Tasset{s}{k}", AUD, (x, FRONT - 0.03, -0.4), (x, FRONT - 0.06, -0.42 - drop), (0.075, 0.016), (0.008, 0.01), side=(1, 0, 0), c=0.2))
            parts.append(kit.block(f"TassetGilt{s}{k}", AU, (x, FRONT - 0.048, -0.43), (x, FRONT - 0.072, -0.4 - drop * 0.8), (0.05, 0.008), (0.005, 0.006), side=(1, 0, 0), c=0.2))
    parts += kit.buckle_belt("Belt", WINE, AU) + [rib("Spine", AU, [(0, BACK + 0.012, -0.3), (0, BACK + 0.03, 0.1), (0, BACK + 0.012, 0.42)], out=(0, 1, 0))]
    return parts + socket("Gem", AU, kit.plate_point(AU_BREAST, 0, 0.12, lift=0.04), 0.036)


def gold_pauldron(cut="Str"):
    """A dark pauldron faced with gold, a fan of applied rays standing off its crest."""
    if cut == "DexOff":
        return [band("Strap", AU_LEATHER, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", AU_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    reach, k = (0.15, 1.2) if cut == "Dex" else (0.11, 1.0)
    parts = kit.pauldron("P", AUD, AU, layers=2, reach=reach, drop=0.2)
    parts.append(forge.lathe("Gilt", AU, [(0.26, 0.655), (0.44, 0.625), (H + reach - 0.01, 0.46), (H + reach + 0.012, 0.34), (H + reach - 0.02, 0.33)], 16, square=BOXY))
    for i, (y, up) in enumerate(((-0.34, 0.16), (-0.17, 0.26), (0.0, 0.32), (0.17, 0.26), (0.34, 0.16))):  # the rays stand up and out along the crest
        parts.append(kit.block(f"Ray{i}", AU, (H + reach - 0.12, y * 0.8, 0.52), (H + reach + (0.1 + up * 0.5) * k, y * 1.15, 0.52 + up * k), (0.05, 0.02), (0.006, 0.008), side=(0, 1, 0), c=0.2))
    return parts + beads("Bead", [(H + reach + 0.016, y, 0.3) for y in (-0.3, -0.15, 0.0, 0.15, 0.3)], "out")


def gold_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", AU_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), shell("Cuff", AUD, [(H, -0.42), (H + 0.03, -0.36), (H + 0.03, -0.08), (H, -0.02)])] + \
            beads("Bead", [(H + 0.032, y, -0.22) for y in (-0.3, -0.1, 0.1, 0.3)], "out")
    parts = vambrace(AUD) + [kit.block("Gilt", AU, (H + 0.004, 0, -0.38), (H + 0.012, 0, 0.24), (0.3, 0.008), (0.36, 0.008), side=(0, 1, 0), c=0.1)] + beads("Bead", [(H + 0.014, 0, z) for z in (-0.3, -0.15, 0.0, 0.15)], "out")
    return parts + ([dome("Couter", AU, (0, H + 0.02, 0.46), 0.17, "back")] if cut == "Str" else [])


def gold_glove(cut="Str"):
    return gauntlet(AUD, cuff_top=1.05, flare=0.06) + [band("CuffEdge", AU, 1.0, H + 0.065, 0.04)] if cut == "Str" else glove(AU_LEATHER, 0.8)


def gold_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", AU_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", AU_LEATHER, -0.3, H - 0.01, 0.06)]
    gilt = [kit.block("Gilt", AU, (0, -(H + 0.012), -0.42), (0, -(H + 0.02), 0.32), (0.3, 0.008), (0.38, 0.008), side=(1, 0, 0), c=0.1)] + sunburst("Ray", AU, (0, -(H + 0.03), 0.48), 0.06, 0.17, 10)
    if cut == "Dex":
        return [shell("Legging", AU_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), kit.curved_plate("Shin", AUD, SHIN_BOWL, 2.0, n=8),
                kit.block("Gilt", AU, (0, -(H + 0.058), -0.4), (0, -(H + 0.066), 0.3), (0.2, 0.008), (0.26, 0.008), side=(1, 0, 0), c=0.1)]
    return shin(AUD) + gilt + [dome("Poleyn", AUD, (0, -H - 0.01, 0.48), 0.14, "front")]


def gold_boot(cut="Str"):
    return boot(AUD, DARK, point=0.1) + [toe_cap(AU)] if cut == "Str" else boot(AU_LEATHER, DARK, point=0.1)


# ---------- OBSIDIAN: the Glasswrought of the Desert of Glass.
# Smithing: KNAPPED. Obsidian is glass: it cannot be forged, only flaked. The armour is rows of
# knapped tiles with scalloped edges, laced with cord into dark frames. Motif: the flake scallop.
OB = "Obsidian"
OBL = "Leather#2A2626"
OB_FRAME, OB_CORD = "Iron#2E2C32", "Leather#6A5A4A"
OB_LEATHER, OB_CLOTH, OB_LINING = "Leather#3A363E", "Cloth#34303C", "Cloth#4A2A6A"
STD = [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)]


def laced_rows(prefix, tops, length, count, half, at, faces=("front", "back"), centre=0.0, cord=True):
    """Rows of knapped tiles on a boxy part, every other row shifted half a tile, a lacing cord
    across each row."""
    parts = []
    for i, z in enumerate(tops):
        for face in faces:
            axis, sign = {"front": ("x", -1), "back": ("x", 1), "out": ("y", 1), "in": ("y", -1)}[face]
            wide = half if axis == "x" else 0.45
            n = count if axis == "x" else max(2, round(count * 0.45 / half))
            parts += kit.tiles_flat(f"{prefix}{face[0]}{i}_", OB, z, length, n, wide, at + 0.004 * i, axis, sign, shift=i % 2, centre=centre if axis == "x" else 0.0)
            if cord and axis == "x":
                y = sign * (at + 0.004 * i + 0.014)
                parts.append(kit.block(f"{prefix}Cord{face[0]}{i}", OB_CORD, (centre - half, y, z - 0.035), (centre + half, y, z - 0.035), (0.009, 0.006), side=(0, 0, 1)))
    return parts


def obsidian_helm(cut="Str"):
    """A dark framed skull faced with knapped plates, a low crest of flakes. Strength: a glass prow
    with one slit of light and two rows of tiles round the back. Dexterity: the same skull
    open-faced with cheek tiles. Arcane: a circlet of upright flakes over a cloth cap."""
    spec, b = SHELLS["Obsidian"], brow_of("Obsidian")
    if cut == "Arc":
        return kit.cloth_cap(OB_CLOTH, top=0.62) + [kit.hband("SoftBand", OB_FRAME, 0.2, R + 0.016, 0.06, 24)] + \
            kit.tiles_round("SoftDiadem", OB, 0.19, 0.2, 14, R + 0.03, -180, 180, up=True) + socket("Gem", OB_FRAME, (0, -(R + 0.04), 0.2), 0.022)
    parts = [kit.helm_dome("Skull", OB, b, spec["top"], spec["bulge"], segments=8), kit.hband("Brow", OB_FRAME, b, R + 0.026, 0.05, 16)]
    for i, y in enumerate((-0.3, -0.15, 0.0, 0.15, 0.3)):  # a crest of five flakes over the crown
        t = max(0.0, 1 - (abs(y) / R) ** spec["bulge"]) ** (1 / spec["bulge"])
        z = b + (spec["top"] - b) * t
        parts.append(kit.tile(f"RigidCrest{i}", OB, (0, y, z - 0.03), (0, y + 0.03, z + 0.105), 0.085, 0.014, side=(0, 1, 0)))
    if cut == "Dex":
        parts += [wall("Back", OB_FRAME, 66, 294, -0.2, b - 0.02, R, 12)] + kit.tiles_round("Nape", OB, b - 0.03, 0.24, 11, R + 0.012, 66, 294)
        for s in (-1, 1):
            parts += kit.tiles_round(f"Cheek{s}", OB, b - 0.03, 0.44, 2, R + 0.012, min(s * 36, s * 66), max(s * 36, s * 66))
        return parts + socket("Gem", OB_FRAME, (0, -(R + 0.04), b), 0.02)
    mask = [(-0.5, R + 0.1, F - 0.01), (-0.05, R + 0.3, F), (b, R + 0.08, F - 0.01)]
    parts += [wall("Back", OB_FRAME, 62, 298, -0.5, b - 0.02, R, 12)] + kit.tiles_round("Nape", OB, b - 0.03, 0.3, 12, R + 0.012, 62, 298) + \
        kit.tiles_round("Nape2", OB, -0.26, 0.24, 11, R + 0.012, 72, 288)
    parts += kit.face("Mask", OB + "@Visor", 62, mask, -1.0, [(0.05, 0.095, -46, 46)], back=GEM, n=2)
    parts.append(kit.visor("MaskKeel", OB_FRAME + "@Visor", 62, mask, -1.0, 0.008, zs=[-0.5, -0.05, 0.03], span=(-3.5, 3.5), thick=0.03, n=2))
    for s in (-1, 1):
        parts.append(kit.visor(f"MaskFrame{s}", OB_FRAME + "@Visor", 62, mask, -1.0, 0.008, zs=[-0.5, -0.05, b], span=(min(s * 55, s * 62), max(s * 55, s * 62)), thick=0.03, n=2))
    return parts


def obsidian_torso(cut="Str"):
    """Strength: a lamellar coat, six laced rows of glass tiles under a dark yoke. Dexterity: a
    framed panel of tiles over the heart, on leather. Arcane: a robe with one row of tiles at the
    collar and one great flake as the focus."""
    if cut == "Arc":
        parts = robe(OB_CLOTH, OB_LINING) + [shell("CollarFrame", OB_FRAME, [(H + 0.008, 0.34), (H + 0.022, 0.38), (0.5, 0.46), (0.36, 0.5)])]
        parts += laced_rows("Collar", (0.47, 0.37, 0.27), 0.17, 7, 0.5, H + 0.022, ("front", "back", "out", "in"), cord=False)
        parts.append(kit.tile("Flake", OB, (0, FRONT - 0.03, 0.2), (0, FRONT - 0.03, -0.46), 0.2, 0.05, stand=(0, -0.012, 0)))
        parts += [kit.block("FocusBed", BLACK, (0, FRONT - 0.072, 0.12), (0, FRONT - 0.088, -0.24), (0.04, 0.004), side=(1, 0, 0), c=0.4),
                  kit.block("Focus", GEM, (0, FRONT - 0.076, 0.09), (0, FRONT - 0.092, -0.2), (0.018, 0.004), side=(1, 0, 0), c=0.4)]
        parts += [strap(f"Cord{s}", OB_CORD, (s * 0.06, FRONT - 0.006, 0.2), (s * 0.3, FRONT - 0.004, 0.3), 0.025) for s in (-1, 1)]
        return parts + [band("Sash", OB_CORD, -0.36, H + 0.014, 0.05), band("Sash2", OB_CORD, -0.42, H + 0.014, 0.03)]
    if cut == "Dex":
        parts = [jerkin(OB_LEATHER)] + laced_rows("Panel", (0.4, 0.28, 0.16), 0.17, 3, 0.2, H + 0.02, ("front",), centre=0.21)
        for name, a, c in (("Top", (0.0, 0.425), (0.42, 0.425)), ("Bottom", (0.0, -0.01), (0.42, -0.01)), ("Left", (0.0, 0.425), (0.0, -0.01)), ("Right", (0.42, 0.425), (0.42, -0.01))):
            parts.append(kit.block("Frame" + name, OB_FRAME, (a[0], FRONT - 0.014, a[1]), (c[0], FRONT - 0.014, c[1]), (0.02, 0.016), side=(0, 0, 1) if a[1] == c[1] else (1, 0, 0)))
        parts += [strap("Strap", OBL, (0.1, FRONT + 0.004, 0.42), (-0.4, FRONT + 0.004, 0.5), 0.07), band("RibStrap", OBL, 0.2, H + 0.004, 0.06)]
        parts += kit.buckle_belt("Belt", OBL, OB_FRAME) + kit.pouch("Pouch", OB_LEATHER, (-0.3, FRONT - 0.04, -0.3), flap=OBL)
        return parts + socket("Gem", OB_FRAME, (0.21, FRONT - 0.03, 0.425), 0.02)
    parts = [shell("Coat", OBL, STD), shell("Yoke", OB_FRAME, [(H + 0.012, 0.32), (H + 0.034, 0.36), (0.5, 0.45), (0.36, 0.5)])]
    parts += laced_rows("T", (0.34, 0.19, 0.04, -0.11, -0.26), 0.2, 7, 0.5, H + 0.014, ("front", "back", "out", "in"))
    for face, sign in (("f", -1), ("b", 1)):  # a toothed hem: long flakes, every other one longer
        for k in range(7):
            x = -0.5 + (k + 0.5) / 7
            parts.append(kit.tile(f"Hem{face}{k}", OB, (x, sign * (H + 0.04), -0.4), (x, sign * (H + 0.04), -0.66 - 0.1 * (k % 2)), 0.066, 0.02, stand=(0, sign * 0.1, 0)))
    parts += kit.buckle_belt("Belt", OB_FRAME, OB, z=-0.29, r=H + 0.05, height=0.05)
    return parts + socket("Gem", OB_FRAME, (0, FRONT - 0.022, 0.41), 0.03)


def obsidian_pauldron(cut="Str"):
    """A sloped cape of tiles over the shoulder: two rows laid like a roof, the lower flakes
    hanging well past the arm, one upright row front and back."""
    if cut == "DexOff":
        return [band("Strap", OBL, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", OB_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    k = 1.15 if cut == "Dex" else 1.0
    parts = [shell("Frame", OB_FRAME, [(0.2, 0.68), (0.42, 0.66), (H + 0.02, 0.58), (H + 0.03, 0.5), (H, 0.47)])]
    for row, (x0, z0, x1, z1) in enumerate(((0.12, 0.7, H + 0.17 * k, 0.47), (H - 0.02, 0.56, H + 0.33 * k, 0.16))):
        for i in range(4):
            y = (-0.36 + 0.24 * i + 0.06 * (row % 2)) * k
            long = 0.06 * ((i + row) % 2)
            parts.append(kit.tile(f"Roof{row}{i}", OB, (x0, y, z0), (x1 + long * 0.6, y * 1.06, z1 - long), 0.115 * k, 0.02, side=(0, 1, 0)))
    parts += kit.tiles_flat("F", OB, 0.5, 0.26, 3, 0.46, H + 0.03, "x", -1) + kit.tiles_flat("B", OB, 0.5, 0.26, 3, 0.46, H + 0.03, "x", 1)
    return parts


def obsidian_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", OB_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), band("CuffFrame", OB_FRAME, -0.1, H + 0.012, 0.05)] + \
            laced_rows("C", (-0.12,), 0.28, 3, 0.45, H + 0.012, ("front", "back", "out"), cord=False)
    parts = [shell("Wrap", OBL if cut == "Str" else OB_LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]), band("FrameTop", OB_FRAME, 0.27, H + 0.014, 0.05), band("Cord", OB_CORD, -0.38, H - 0.004, 0.04)]
    return parts + laced_rows("S", (0.25,), 0.6, 3, 0.45, H + 0.012, ("front", "back", "out", "in") if cut == "Str" else ("out", "back"), cord=False)


def obsidian_glove(cut="Str"):
    if cut != "Str":
        return glove(OB_LEATHER, 0.8)
    return glove(OBL, 0.85) + kit.tiles_flat("K", OB, 0.3, 0.6, 3, 0.4, H + 0.012, "x", -1)


def obsidian_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", OB_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Cord", OB_CORD, -0.3, H - 0.01, 0.04), band("Cord2", OB_CORD, -0.22, H - 0.008, 0.03)]
    parts = [shell("Wrap", OBL if cut == "Str" else OB_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("FrameTop", OB_FRAME, 0.4, H + 0.012, 0.05)]
    parts += laced_rows("S", (0.39, -0.02), 0.46, 3, 0.45, H + 0.01, ("front", "back", "out", "in") if cut == "Str" else ("front",), cord=cut == "Dex")
    return parts + [kit.tile("Knee", OB, (0, -(H + 0.02), 0.36), (0, -(H + 0.045), 0.6), 0.17, 0.02)]


def obsidian_boot(cut="Str"):
    return boot(OBL if cut == "Str" else OB_LEATHER, DARK, point=0.16 if cut == "Str" else 0.1)


# ---------- PLATINUM: the Hallowed, keepers of the reliquary vaults.
# Smithing: PIERCED. Platinum is jeweller's work: plates sawn into an open lattice and laid over
# a coloured cloth lining that shows through the holes; stones sit in prongs and collets. White,
# satin, never tarnished. Motif: the lozenge lattice.
PT = "Platinum"
PT_LINING = "Cloth#5A2A4A"  # the plum lining seen through the lattice
PT_LEATHER, PT_CLOTH = "Leather#4E2844", "Cloth#5A2A4A"
PT_PALE = "Cloth#D8D0C0"


def lattice(prefix, to3d, out, u0, u1, v0, v1, across=4, tall=1.5, width=0.02, frame=True):
    """Platinum's motif: an open lozenge lattice on a face. to3d(u, v) maps the face to space;
    across = lozenges across u; tall = a lozenge's height over its width."""
    du = (u1 - u0) / across / 2
    dv = du * tall
    parts, n = [], 0
    for sign in (1, -1):
        for k in range(-int((v1 - v0) / dv) - 1, 2 * across + 1):
            us = u0 + k * du * 2 if sign > 0 else u1 - k * du * 2
            t0 = max(0.0, (u0 - us) / (sign * du), (u1 - us) / (sign * du)) if False else max(0.0, min((u0 - us) / (sign * du), (u1 - us) / (sign * du)))
            t1 = min((v1 - v0) / dv, max((u0 - us) / (sign * du), (u1 - us) / (sign * du)))
            if t1 - t0 < 0.3:
                continue
            a, b = to3d(us + sign * du * t0, v0 + dv * t0), to3d(us + sign * du * t1, v0 + dv * t1)
            parts.append(strip(f"{prefix}{n}", PT, [a, b], out, width, 0.014))
            n += 1
    if frame:
        for name, a, b in (("Top", (u0, v1), (u1, v1)), ("Low", (u0, v0), (u1, v0)), ("A", (u0, v0), (u0, v1)), ("B", (u1, v0), (u1, v1))):
            parts.append(strip(f"{prefix}Frame{name}", PT, [to3d(*a), to3d(*b)], out, width * 1.3, 0.02))
    return parts


def pronged(at, radius=0.04, facing="front", name="Gem"):
    """A stone held in a collet by four prongs."""
    n = _NORMAL[facing]
    parts = socket(name, PT, at, radius / GEM_SCALE, facing)
    for i in range(4):
        a = math.pi / 4 + math.pi / 2 * i
        off = (math.cos(a) * radius * 1.1, math.sin(a) * radius * 1.1)
        p = (at[0] + (off[0] if n[0] == 0 else 0), at[1] + (off[0] if n[0] else 0), at[2] + off[1])
        parts.append(kit.block(f"{name}Prong{i}", PT, p, tuple(q + k * 0.05 for q, k in zip(p, n)), (0.012, 0.012), (0.005, 0.005), side=(0, 0, 1)))
    return parts


def lozenge(name, family, at, half, tall, out=(0, -1, 0), thick=0.02):
    """A flat lozenge plate standing on a face."""
    x, y, z = at
    side = (0, 1, 0) if out[0] else (1, 0, 0)
    return forge.sweep(name, family, [(-1, -1), (1, -1), (1, 1), (-1, 1)], [(x, y, z - tall), (x, y, z), (x, y, z + tall)], [(0.004, thick), (half, thick), (0.004, thick)], side=side)


def platinum_helm(cut="Str"):
    """A tall pierced helm. Strength: nine lozenges of openwork cut through the face. Dexterity:
    the same skull open-faced under a lozenge brow plate. Arcane: a circlet of lozenges over a cloth cap."""
    spec, b = SHELLS["Platinum"], brow_of("Platinum")
    if cut == "Arc":
        parts = kit.cloth_cap(PT_CLOTH) + [kit.hband("SoftBand", PT, 0.14, R + 0.01, 0.025, 24), kit.hband("SoftBand2", PT, 0.34, R + 0.004, 0.025, 24), kit.hband("SoftLining", PT_LINING, 0.24, R, 0.18, 24)]
        for i in range(12):
            a = math.radians(30 * i)
            parts.append(forge.sweep(f"SoftLozenge{i}", PT, [(-1, -1), (1, -1), (1, 1), (-1, 1)], [(math.sin(a) * (R + 0.02), -math.cos(a) * (R + 0.02), z) for z in (0.14, 0.24, 0.34)],
                                     [(0.004, 0.012), (0.075, 0.012), (0.004, 0.012)], side=(math.cos(a), math.sin(a), 0)))
        return parts + [lozenge("RigidDiadem", PT, (0, -(R + 0.03), 0.56), 0.13, 0.22, thick=0.014)] + pronged((0, -(R + 0.035), 0.24), 0.034)
    parts = great_shell("Platinum", PT, PT, a=62 if cut == "Str" else 70)
    if cut == "Dex":
        return parts + [lozenge("RigidBrow", PT, (0, -(R + 0.05), b + 0.02), 0.2, 0.16, thick=0.014)] + pronged((0, -(R + 0.06), b + 0.02), 0.03)
    cuts = []
    for zc in (0.045, -0.15, -0.345):  # nine lozenges, three by three, each from stacked slots
        for c in (-25, 0, 25):
            cuts += [(zc - dz, zc + dz, c - da, c + da) for dz, da in ((0.085, 1.6), (0.06, 3.6), (0.035, 5.6), (0.012, 7.6))]
    return parts + kit.face("Face", PT + "@Visor", 62, flat(b), 1.5, cuts, back=PT_LINING) + pronged((0, -(R + 0.05), b + 0.04), 0.03)


def platinum_torso(cut="Str"):
    """Strength: a lozenge lattice breastplate over its cloth lining, a prong-set stone at the
    centre, lozenge pendants at the hem. Dexterity: a lattice gorget over a fitted coat. Arcane:
    a pierced lozenge pectoral with the stone as focus, on a robe."""
    front = lambda u, v: (u, FRONT - 0.012, v)
    back = lambda u, v: (u, BACK + 0.012, v)
    if cut == "Arc":
        parts = robe(PT_CLOTH, PT) + [lozenge("PectoralLining", PT_PALE, (0, FRONT - 0.004, 0.2), 0.17, 0.25, thick=0.008)]
        for s in (-1, 1):
            for t in (-1, 1):
                parts.append(strip(f"PectoralEdge{s}{t}", PT, [(s * 0.17, FRONT - 0.014, 0.2), (0, FRONT - 0.014, 0.2 + t * 0.25)], (0, -1, 0), 0.022, 0.016))
                parts.append(strip(f"PectoralIn{s}{t}", PT, [(s * 0.085, FRONT - 0.014, 0.2 + t * 0.125), (0, FRONT - 0.014, 0.2)], (0, -1, 0), 0.014, 0.012))
        parts += focus((0, FRONT - 0.03, 0.2), 0.05) + [kit.block(f"Prong{i}", PT, (dx, FRONT - 0.02, 0.2 + dz), (dx * 0.6, FRONT - 0.05, 0.2 + dz * 0.6), (0.012, 0.012), (0.005, 0.005), side=(0, 0, 1)) for i, (dx, dz) in enumerate(((-0.05, 0.05), (0.05, 0.05), (-0.05, -0.05), (0.05, -0.05)))]
        return parts + [band("Sash", PT_PALE, -0.38, H + 0.012, 0.1)] + skirt("Skirt", PT_CLOTH, -0.8, 0.05) + lattice("SkirtLattice", lambda u, v: (u, FRONT - 0.03 - (-0.42 - v) * 0.13, v), (0, -1, 0), -0.46, 0.46, -0.8, -0.44, across=4, tall=1.2) + [lozenge(f"SashLozenge{k}", PT, (x, FRONT - 0.03, -0.38), 0.05, 0.07, thick=0.01) for k, x in enumerate((-0.3, 0.0, 0.3))]
    if cut == "Dex":
        parts = [jerkin(PT_LEATHER), kit.block("GorgetLining", PT_LINING, (0, FRONT - 0.002, 0.2), (0, FRONT - 0.002, 0.46), (0.44, 0.006), side=(1, 0, 0), c=0.05)]
        parts += lattice("Gorget", front, (0, -1, 0), -0.44, 0.44, 0.2, 0.46, across=5, tall=1.1) + kit.buckle_belt("Belt", "Leather#3A3430", PT)
        return parts + pronged((0, FRONT - 0.03, 0.33), 0.04)
    parts = [shell("Lining", PT_LINING, STD_SHIRT), shell("Yoke", PT, [(H + 0.012, 0.4), (H + 0.03, 0.42), (0.5, 0.46), (0.36, 0.5)])]
    parts += lattice("Front", front, (0, -1, 0), -0.48, 0.48, -0.36, 0.42, across=4, tall=1.3) + lattice("Back", back, (0, 1, 0), -0.48, 0.48, -0.36, 0.42, across=3, tall=1.3)
    for k, (x, drop) in enumerate(((-0.34, 0.14), (-0.17, 0.2), (0.0, 0.26), (0.17, 0.2), (0.34, 0.14))):  # lozenge pendants at the hem
        parts.append(lozenge(f"Pendant{k}", PT, (x, FRONT - 0.09, -0.86 - drop * 0.45), 0.07, drop * 0.5, thick=0.014))
        parts.append(lozenge(f"PendantB{k}", PT, (x, BACK + 0.04, -0.4 - drop * 0.8), 0.085, drop * 0.8, (0, 1, 0), thick=0.014))
    # a lattice skirt over its lining
    parts.append(kit.block("SkirtLining", PT_LINING, (0, FRONT - 0.004, -0.42), (0, FRONT - 0.06, -0.86), (0.47, 0.008), side=(1, 0, 0), c=0.05))
    parts += lattice("Skirt", lambda u, v: (u, FRONT - 0.016 - (-0.42 - v) * 0.13, v), (0, -1, 0), -0.47, 0.47, -0.86, -0.44, across=4, tall=1.2)
    parts.append(band("Belt", PT, -0.38, H + 0.02, 0.05))
    return parts + pronged((0, FRONT - 0.03, 0.04), 0.055)


def platinum_pauldron(cut="Str"):
    """A lattice shoulder over its lining, a lozenge finial standing on the crest."""
    if cut == "DexOff":
        return [band("Strap", PT_LEATHER, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [band("Seam", PT_CLOTH, 0.44, H + 0.002, 0.03)]  # Arcane wears no shoulder piece
    reach = 0.13 if cut == "Dex" else 0.09
    parts = [shell("Lining", PT_LINING, [(0.2, 0.66), (0.44, 0.63), (H + reach - 0.03, 0.52), (H + reach - 0.02, 0.14), (H + reach - 0.06, 0.1)]), band("Rim", PT, 0.13, H + reach - 0.012, 0.04), band("RimTop", PT, 0.52, H + reach - 0.016, 0.03)]
    parts += lattice("Out", lambda u, v: (H + reach - 0.006, u, v), (1, 0, 0), -0.46, 0.46, 0.14, 0.52, across=3, tall=1.2, frame=False)
    parts += lattice("Fr", lambda u, v: (u, -(H + reach - 0.006), v), (0, -1, 0), -0.46, 0.46, 0.14, 0.52, across=3, tall=1.2, frame=False)
    parts += lattice("Bk", lambda u, v: (u, H + reach - 0.006, v), (0, 1, 0), -0.46, 0.46, 0.14, 0.52, across=3, tall=1.2, frame=False)
    tall = 0.24 if cut == "Dex" else 0.2
    return parts + [lozenge("Finial", PT, (H + reach - 0.14, 0, 0.6 + tall * 0.7), 0.2, tall, (1, 0, 0), 0.018)]


def platinum_bracer(cut="Str"):
    if cut == "Arc":
        return [shell("Sleeve", PT_CLOTH, [(H - 0.02, -0.42), (H, 0.0), (H + 0.02, 0.3)]), band("Cuff", PT_LINING, -0.24, H + 0.004, 0.3), band("Rim", PT, -0.4, H + 0.012, 0.03), band("Rim2", PT, -0.08, H + 0.012, 0.03)] + \
            [lozenge(f"Lozenge{k}", PT, (H + 0.014, y, -0.24), 0.1, 0.14, (1, 0, 0), 0.01) for k, y in enumerate((-0.25, 0.0, 0.25))]
    parts = [shell("Lining", PT_LINING if cut == "Str" else PT_LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)]), band("Rim", PT, 0.27, H + 0.012, 0.04), band("Rim2", PT, -0.38, H - 0.004, 0.04)]
    faces = (("O", lambda u, v: (H + 0.006, u, v), (1, 0, 0)), ("F", lambda u, v: (u, -(H + 0.006), v), (0, -1, 0)), ("B", lambda u, v: (u, H + 0.006, v), (0, 1, 0)))
    for name, f, out in faces[:3 if cut == "Str" else 1]:
        parts += lattice(name, f, out, -0.45, 0.45, -0.36, 0.26, across=2, tall=1.4, frame=False)
    return parts


def platinum_glove(cut="Str"):
    return gauntlet(PT, cuff_top=1.05, flare=0.05, knuckles=1) if cut == "Str" else glove(PT_LEATHER, 0.8)


def platinum_greave(cut="Str"):
    if cut == "Arc":
        return [shell("Trouser", PT_CLOTH, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Wrap", PT_LINING, -0.3, H - 0.01, 0.06)]
    parts = [shell("Lining", PT_LINING if cut == "Str" else PT_LEATHER, [(H - 0.04, -0.46), (H - 0.02, 0.0), (H - 0.005, 0.4)]), band("Rim", PT, 0.38, H + 0.006, 0.04), band("Rim2", PT, -0.42, H - 0.012, 0.04)]
    faces = (("F", lambda u, v: (u, -(H + 0.004), v), (0, -1, 0)), ("O", lambda u, v: (H + 0.004, u, v), (1, 0, 0)), ("I", lambda u, v: (-(H + 0.004), u, v), (-1, 0, 0)), ("B", lambda u, v: (u, H + 0.004, v), (0, 1, 0)))
    for name, f, out in faces[:4 if cut == "Str" else 1]:
        parts += lattice(name, f, out, -0.45, 0.45, -0.4, 0.36, across=2, tall=1.5, frame=False)
    return parts + [lozenge("Knee", PT, (0, -(H + 0.02), 0.5), 0.15, 0.17, thick=0.02)]


def platinum_boot(cut="Str"):
    return boot(PT, DARK, point=0.12) if cut == "Str" else boot(PT_LEATHER, DARK, point=0.1)


# ---------- ARCANA: what the Arcane cut wears and carries.
# The owner's ask: "veils charms incense bottled ... mystic stuff, robes over the armor". So the
# Arcane cut is the metal's Dexterity core (breast, vambraces, greaves) under an open over-robe
# with draped sleeves, a veil on the headpiece, one large signature piece made in the metal's
# craft, and a few charms, vials and prayer seals. Nothing is smaller than a quarter stud.
# Bottles and censer coals are the tinted mesh: the socketed gem colours what is bottled and what burns.
PAPER, INK, SHEER = "Cloth#E8DCC0", "Cloth#3A2E28", "Cloth#E4E0D8"


def _round(obj, at, r):
    """Places a unit lathe as a round thing of radius r (in depth units) on the torso, whose width unit is twice its depth."""
    return forge.place(obj, at=at, scale=(r * 0.5, r, r * 0.625))


def _stretch(obj, at, scale):
    """Moves and stretches a disc that dome() has already turned to face its way."""
    obj.location, obj.scale = at, scale
    return obj


def bottle(name, at, size=0.15, collar=STRAPS):
    """A stoppered vial hung at the belt (0.3 studs tall at the default size): the liquid is the tinted mesh."""
    x, y, z = at
    return [_round(forge.lathe(name + "Gem", GEM, [(0, -1), (0.8, -0.9), (1, -0.3), (0.9, 0.3), (0.42, 0.7), (0.36, 1.0), (0, 1.0)], 8), at, size),
            _round(forge.lathe(name + "Cork", collar, [(0.44, 0.9), (0.46, 1.35), (0, 1.38)], 6), at, size),
            kit.conduit(name + "Cord", [(x, y + 0.02, z + size * 0.8), (x, y + 0.03, z + size * 0.8 + 0.1)], radius=0.01, family=collar)]


def censer(name, at, family, drop=0.3, size=0.16):
    """An incense burner on its chain: a lidded pot with a band of coals showing (the tinted mesh)."""
    x, y, z = at
    pot = (x, y - 0.04, z - drop)
    return [kit.conduit(name + "Chain", [at, (x, y - 0.04, z - drop + size * 0.7)], radius=0.01, family=family),
            _round(forge.lathe(name, family, [(0, -1), (0.85, -0.7), (1, -0.2), (1, 0.0), (0.92, 0.0), (0.92, 0.22), (1, 0.22), (0.7, 0.7), (0.22, 0.95), (0.22, 1.2), (0, 1.25)], 8), pot, size),
            _round(forge.lathe(name + "Gem", GEM, [(0, 0.0), (0.96, 0.0), (0.96, 0.22), (0, 0.22)], 8), pot, size)]


def charms(prefix, family, xs, shape="disc", z=-0.43, cord=STRAPS, sign=-1):
    """Up to four charms on cords from the belt, each a quarter stud of the metal's own motif."""
    parts = []
    for i, x in enumerate(xs[:4]):
        length = 0.12 + 0.12 * (i % 2)
        y = sign * (H + 0.07)
        end = (x, y + sign * 0.01, z - length)
        parts.append(kit.conduit(f"{prefix}Cord{i}", [(x, y, z), end], radius=0.009, family=cord))
        name = f"{prefix}{i}"
        if shape == "disc":
            parts.append(_stretch(dome(name, family, (0, 0, 0), 0.12, "front" if sign < 0 else "back", 0.03, 8), at=(x, end[1], end[2] - 0.08), scale=(0.62, 1, 0.78)))
        elif shape == "leaf":
            parts.append(leaf(name, family, end, (x, end[1], end[2] - 0.26), 0.1))
        elif shape == "drop":
            parts.append(drip(name, family, end, 0.22, 0.08, (0, sign, 0)))
        elif shape == "lozenge":
            parts.append(lozenge(name, family, (x, end[1], end[2] - 0.1), 0.065, 0.11, (0, sign, 0), 0.016))
        elif shape == "key":
            parts.append(key(name, (x, end[1], end[2] - 0.07), 0.085, 0.06, (0, sign, 0), upright=True))
        else:  # "wedge": a plain tapered tag
            parts.append(kit.block(name, family, end, (x, end[1], end[2] - 0.2), (0.02, 0.014), (0.07, 0.016), side=(1, 0, 0), c=0.2))
    return parts


def seals(prefix, family, xs, z=-0.43, length=0.38):
    """Paper prayer seals (0.2 x 0.6 studs) with lines of script, pinned at the belt with a stud of the metal."""
    parts = []
    for i, x in enumerate(xs):
        l = length * (1.0 - 0.2 * (i % 2))
        parts.append(kit.block(f"{prefix}{i}", PAPER, (x, FRONT - 0.05, z), (x + 0.01, FRONT - 0.07, z - l), (0.05, 0.006), side=(1, 0, 0), c=0.05))
        for k in range(4):  # the script: short strokes down the strip
            t = 0.25 + 0.18 * k
            parts.append(kit.block(f"{prefix}Ink{i}_{k}", INK, (x + 0.01 * t - 0.03 + 0.012 * (k % 2), FRONT - 0.058 - 0.02 * t, z - l * t), (x + 0.01 * t + 0.03 - 0.012 * ((k + 1) % 2), FRONT - 0.058 - 0.02 * t, z - l * t), (0.012, 0.003), side=(0, 0, 1), c=0.05))
        parts += kit.rivets(f"{prefix}Pin{i}", family, [(x, FRONT - 0.062, z - 0.03)], 0.035)
    return parts


def veil(cloth, kind="face", trim=None, top=-0.06, low=-0.66, back_low=-1.0):
    """A veil on the headpiece: "face" hangs from `top` to the collarbone, "back" falls to mid-back, "full" does both."""
    parts = []
    if kind in ("face", "full"):
        parts += [wall("SoftVeilL", cloth, 0, 58, low, top, R + 0.02, 6), wall("SoftVeilR", cloth, 302, 360, low, top, R + 0.02, 6)]
        if trim:
            parts += [wall("SoftVeilRimL", trim, 0, 58, top - 0.025, top + 0.005, R + 0.028, 6), wall("SoftVeilRimR", trim, 302, 360, top - 0.025, top + 0.005, R + 0.028, 6)]
    if kind in ("back", "full"):
        parts.append(wall("SoftVeilBack", cloth, 70, 290, back_low, 0.16, R + 0.05, 16))
        if trim:
            parts.append(wall("SoftVeilBackRim", trim, 70, 290, back_low, back_low + 0.04, R + 0.058, 16))
    return parts


def brim_veil(cloth, trim, radius=0.74):
    """A veil hung all round a hat's brim, parted at the face."""
    return [wall("SoftBrimVeil", cloth, 24, 336, -0.6, 0.26, radius, 22), wall("SoftBrimVeilRim", trim, 24, 336, -0.6, -0.56, radius + 0.008, 22)]


def bead_veil(family, stone=True):
    """Strands of beads across the face, hung from the brow."""
    parts = []
    for i, deg in enumerate((-48, -32, -16, 0, 16, 32, 48)):
        a = math.radians(deg)
        x, y = math.sin(a) * (R + 0.02), -math.cos(a) * (R + 0.02)
        low = -0.5 + 0.12 * abs(deg) / 48
        parts.append(kit.conduit(f"SoftStrand{i}", [(x, y, 0.0), (x, y, low)], radius=0.008, family=family))
        zs = [0.0 - 0.11 * k for k in range(1, 5) if 0.0 - 0.11 * k > low]
        parts += kit.rivets(f"SoftBead{i}_", family, [(x * 1.02, y * 1.02, z) for z in zs], 0.03, deg)
    if stone:
        parts.append(dome("SoftVeilGem", GEM, (0, -(R + 0.045), -0.52), 0.045, "front", 0.014, 8))
    return parts


def stitched_eye(family, z=-0.2):
    """An eye stitched on a mourning veil: the wearer sees through the stone."""
    y = -(R + 0.03)
    return [kit.block(f"SoftEyeLid{k}", family, (-0.16, y, z), (0.0, y - 0.004, z + s * 0.07), (0.012, 0.006), side=(0, 0, 1), c=0.2) for k, s in ((0, 1), (1, -1))] + \
        [kit.block(f"SoftEyeLid{k + 2}", family, (0.0, y - 0.004, z + s * 0.07), (0.16, y, z), (0.012, 0.006), side=(0, 0, 1), c=0.2) for k, s in ((0, 1), (1, -1))] + \
        [dome("SoftEyeGem", GEM, (0, y - 0.006, z), 0.04, "front", 0.012, 8)]


def blindfold(cloth, trim):
    """A seer's blindfold with long trailing ends: a band across the eyes, one eye stone that sees for them."""
    z0, z1 = -0.27, -0.04
    parts = [wall("SoftBlindL", cloth, 0, 66, z0, z1, R + 0.024, 6), wall("SoftBlindR", cloth, 294, 360, z0, z1, R + 0.024, 6), wall("SoftBlindBack", cloth, 66, 294, z0 + 0.03, z1 - 0.03, R + 0.02, 14),
             dome("SoftEyeBed", trim, (0, -(R + 0.02), -0.155), 0.085, "front", 0.02, 8), dome("SoftEyeGem", GEM, (0, -(R + 0.04), -0.155), 0.05, "front", 0.014, 8)]
    for k, (x, low) in enumerate(((-0.12, -1.25), (0.1, -1.05))):  # the ends of the knot trail down the back
        parts.append(kit.block(f"SoftBlindTail{k}", cloth, (x * 0.4, R + 0.04, -0.15), (x * 1.6, R + 0.16, low), (0.07, 0.012), (0.09, 0.01), side=(1, 0, 0), c=0.1))
    return parts


def sleeve_veil(cloth, trim=None):
    """A veil hung from the wrist, falling past the hand."""
    parts = [kit.block("SleeveVeil", cloth, (H + 0.03, 0, -0.28), (H + 0.07, 0, -1.05), (0.34, 0.012), (0.42, 0.008), side=(0, 1, 0), c=0.05), band("SleeveVeilTie", trim or cloth, -0.28, H + 0.02, 0.05)]
    return parts


def rune_stitch(prefix, x, z0, z1, count=5, y=None):
    """Rune stitches in a robe's edge: short strokes of the tinted mesh, so they take the gem's colour."""
    y = FRONT - 0.155 if y is None else y
    return [kit.block(f"{prefix}Gem{i}", GEM, (x - 0.012 + 0.024 * (i % 2), y, z0 + (z1 - z0) * (i + 0.2) / count), (x + 0.012 - 0.024 * (i % 2), y, z0 + (z1 - z0) * (i + 0.7) / count), (0.008, 0.004), side=(1, 0, 0), c=0.2) for i in range(count)]


def over_robe(cloth, trim, style="open"):
    """The robe worn over the armour, cut the way the metal's people wear it, always open enough
    for the worked metal to show: "open" (two front edges), "coat" (the same with a high standing
    collar), "wrap" (one wide edge crossing the chest), "habit" (a deep cowl round the neck),
    "stole" (two long strips from the shoulders, no body), "cope" (short: it ends at mid-chest)."""
    low = 0.02 if style == "cope" else -0.5
    parts = [forge.lathe("RobeYoke", cloth, [(0.2, 0.56), (0.38, 0.545), (H + 0.05, 0.47), (H + 0.07, 0.36), (H + 0.05, 0.35)], 16, square=BOXY)]
    if style == "stole":
        for s in (-1, 1):
            parts.append(kit.block(f"Stole{s}", trim, (s * 0.3, FRONT - 0.12, 0.5), (s * 0.3, FRONT - 0.14, -0.86), (0.09, 0.03), (0.1, 0.022), side=(1, 0, 0), c=0.08))
            parts += rune_stitch(f"Stole{s}", s * 0.3, -0.3, -0.8, 4, FRONT - 0.165)
        return parts
    parts.append(kit.block("RobeBack", cloth, (0, BACK + 0.03, 0.5), (0, BACK + 0.05, low), (0.54, 0.05), (0.58, 0.05), side=(1, 0, 0), c=0.2))
    for s in (-1, 1):
        wide = style == "wrap" and s == 1
        x0, half = (0.3, 0.255) if wide else (0.44, 0.115)
        parts.append(kit.block(f"RobeFront{s}", cloth, (s * x0, FRONT - 0.07, 0.5), (s * (x0 + 0.02), FRONT - 0.085, low), (half, 0.075), (half + 0.015, 0.075), side=(1, 0, 0), c=0.2))
        edge = s * (x0 - half)
        parts.append(kit.block(f"RobeEdge{s}", trim, (edge, FRONT - 0.13, 0.48), (edge, FRONT - 0.145, low), (0.018, 0.022), side=(1, 0, 0), c=0.3))
        if not wide:
            parts += rune_stitch(f"Rune{s}", s * 0.44, low + 0.06, 0.3, 5)
    if style == "coat":
        parts.append(kit.block("HighCollar", cloth, (0, BACK + 0.02, 0.44), (0, BACK + 0.1, 0.82), (0.4, 0.02), (0.5, 0.015), side=(1, 0, 0), c=0.2))
        parts += [kit.block(f"CollarWing{s}", cloth, (s * 0.4, 0.25, 0.44), (s * 0.5, 0.25, 0.76), (0.3, 0.015), (0.24, 0.012), side=(0, 1, 0), c=0.2) for s in (-1, 1)]
        parts.append(kit.block("CollarEdge", trim, (-0.5, BACK + 0.1, 0.82), (0.5, BACK + 0.1, 0.82), (0.02, 0.02), side=(0, 0, 1), c=0.3))
    elif style == "habit":
        parts.append(shell("Cowl", cloth, [(0.36, 0.5), (0.5, 0.49), (H + 0.09, 0.45), (H + 0.11, 0.36), (H + 0.09, 0.27), (H + 0.03, 0.25)]))
    return parts


def robe_sleeve(cloth, hem=-0.06):
    """The over-robe's sleeve: cloth draped from the neck, sloping down over the upper arm to a soft edge."""
    return [forge.lathe("Sleeve", cloth, [(0.0, 0.6), (0.22, 0.585), (0.42, 0.52), (H + 0.03, 0.4), (H + 0.065, 0.2), (H + 0.085, hem), (H + 0.06, hem - 0.03)], 16, square=BOXY)]


def bell(name, at, family):
    """A small bell on a cord."""
    x, y, z = at
    return [kit.conduit(name + "Cord", [(x, y + 0.02, z + 0.2), (x, y, z + 0.06)], radius=0.008, family=STRAPS),
            _round(forge.lathe(name, family, [(0, 1), (0.3, 0.95), (0.6, 0.5), (0.8, -0.4), (1, -0.9), (0.9, -1), (0, -0.9)], 8), at, 0.1)]


def hourglass(at, family):
    """An hourglass at the belt: the sand is the tinted mesh."""
    x, y, z = at
    return [_round(forge.lathe("HourglassGem", GEM, [(0, -1), (0.8, -1), (0.8, -0.8), (0.12, 0), (0.8, 0.8), (0.8, 1), (0, 1)], 8), at, 0.13),
            _round(forge.lathe("HourglassTop", family, [(0, 1), (1, 1), (1, 1.2), (0, 1.2)], 8), at, 0.13), _round(forge.lathe("HourglassFoot", family, [(0, -1.2), (1, -1.2), (1, -1), (0, -1)], 8), at, 0.13),
            kit.conduit("HourglassCord", [(x, y + 0.04, z + 0.3), (x, y, z + 0.1)], radius=0.009, family=family)]


def keyring(at, family):
    """A ring of long keys at the belt."""
    x, y, z = at
    parts = [forge.place(forge.arc("KeyRing", family, 0.09, 0, 360, [(-0.012, -0.012), (0.012, -0.012), (0.012, 0.012), (-0.012, 0.012)], 12), at=(x, y, z), rot=(90, 0, 0), scale=(0.6, 1, 1))]
    for k, dx in enumerate((-0.035, 0.0, 0.04)):
        low = z - 0.3 - 0.05 * (k % 2)
        parts.append(kit.block(f"KeyShaft{k}", family, (x + dx, y - 0.01, z - 0.08), (x + dx * 1.6, y - 0.012, low), (0.01, 0.01), side=(1, 0, 0)))
        parts.append(kit.block(f"KeyBit{k}", family, (x + dx * 1.6, y - 0.012, low + 0.06), (x + dx * 1.6 + 0.035, y - 0.012, low + 0.06), (0.03, 0.008), side=(0, 0, 1), c=0.1))
    return parts


def scroll(at, family, across=0.13):
    """A star chart rolled in its case, capped in the metal."""
    x, y, z = at
    return [kit.block("Scroll", PAPER, (x - across, y, z), (x + across, y, z), (0.05, 0.05), side=(0, 0, 1), c=0.3),
            kit.block("ScrollCapA", family, (x - across - 0.02, y, z), (x - across + 0.01, y, z), (0.06, 0.06), side=(0, 0, 1), c=0.3),
            kit.block("ScrollCapB", family, (x + across - 0.01, y, z), (x + across + 0.02, y, z), (0.06, 0.06), side=(0, 0, 1), c=0.3),
            kit.conduit("ScrollCord", [(x, y + 0.03, z + 0.2), (x, y, z + 0.05)], radius=0.009, family=STRAPS)]


# --- one large signature piece per metal (at least half a stud), made in the metal's craft ---
def hero_copper():
    """A big beaten censer bowl on three chains."""
    c, top = (0.26, FRONT - 0.36, -0.9), (0.26, FRONT - 0.1, -0.42)
    parts = [_round(forge.lathe("Bowl", CU, [(0, -0.5), (0.7, -0.4), (1, 0), (1.08, 0.06), (0.9, 0.06), (0.6, -0.28), (0, -0.36)], 10), c, 0.36),
             _round(forge.lathe("BowlGem", GEM, [(0, -0.3), (0.62, -0.26), (0.86, 0.02), (0, 0.1)], 8), c, 0.36)]
    for i in range(3):
        a = math.radians(90 + 120 * i)
        parts.append(kit.conduit(f"BowlChain{i}", [top, (c[0] + math.cos(a) * 0.17, c[1] + math.sin(a) * 0.34, c[2])], radius=0.012, family="Brass"))
    return parts


def hero_iron():
    """A great chained book at the hip, banded in iron."""
    x, y, z = -0.3, FRONT - 0.14, -0.8
    return [kit.block("Book", "Leather#3A3028", (x, y, z + 0.25), (x, y, z - 0.25), (0.17, 0.1), side=(1, 0, 0), c=0.08),
            kit.block("BookPages", PAPER, (x + 0.014, y + 0.004, z + 0.23), (x + 0.014, y + 0.004, z - 0.23), (0.166, 0.078), side=(1, 0, 0), c=0.05),
            kit.block("BookBand", FE, (x - 0.175, y - 0.104, z + 0.12), (x + 0.175, y - 0.104, z + 0.12), (0.03, 0.008), side=(0, 0, 1), c=0.2),
            kit.block("BookBand2", FE, (x - 0.175, y - 0.104, z - 0.12), (x + 0.175, y - 0.104, z - 0.12), (0.03, 0.008), side=(0, 0, 1), c=0.2),
            dome("BookGem", GEM, (x, y - 0.106, z), 0.05, "front", 0.014, 8),
            kit.conduit("BookChain", [(x - 0.1, FRONT - 0.05, -0.42), (x - 0.08, y - 0.02, z + 0.25)], radius=0.014, family=FE),
            kit.conduit("BookChain2", [(x + 0.12, FRONT - 0.05, -0.42), (x + 0.08, y - 0.02, z + 0.25)], radius=0.014, family=FE)] + square_rivets("BookStud", [(x - 0.1, y - 0.112, z + 0.12), (x + 0.1, y - 0.112, z + 0.12), (x - 0.1, y - 0.112, z - 0.12), (x + 0.1, y - 0.112, z - 0.12)])


def hero_steel():
    """A bandolier of five large vials across the chest."""
    a, b = (-0.36, FRONT - 0.19, 0.4), (0.36, FRONT - 0.19, -0.34)
    parts = [strap("Bandolier", ST_LEATHER, a, b, 0.09)]
    for i in range(5):
        t = 0.1 + 0.2 * i
        parts += bottle(f"Vial{i}", (a[0] + (b[0] - a[0]) * t, FRONT - 0.3, a[2] + (b[2] - a[2]) * t - 0.02), 0.115, STG)
    return parts


def hero_coldiron():
    """A slab reliquary box carried on the back."""
    return [kit.block("Reliquary", CI, (0, BACK + 0.0, 0.02), (0, BACK + 0.3, 0.02), (0.3, 0.32), (0.28, 0.3), side=(1, 0, 0), c=0.06),
            kit.block("ReliquaryLid", CI, (0, BACK + 0.0, 0.36), (0, BACK + 0.33, 0.36), (0.33, 0.04), side=(1, 0, 0), c=0.06),
            kit.block("ReliquaryGem", GEM, (0, BACK + 0.29, 0.02), (0, BACK + 0.308, 0.02), (0.03, 0.16), side=(1, 0, 0), c=0.1)] + \
        chevron("ReliquaryCut", (0, BACK + 0.302, -0.2), 0.2, 0.1, (0, 1, 0)) + staple("ReliquaryStaple", (0.2, BACK + 0.3, 0.3), 0.08, (0, 1, 0)) + staple("ReliquaryStaple2", (-0.2, BACK + 0.3, 0.3), 0.08, (0, 1, 0))


def hero_crimson():
    """A large blood flask in a cast cage."""
    c = (-0.34, FRONT - 0.24, -0.78)
    parts = bottle("Flask", c, 0.23, CR)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        dx, dy = math.cos(a) * 0.125, math.sin(a) * 0.25
        parts.append(kit.conduit(f"Cage{i}", [(c[0] + dx * 0.4, c[1] + dy * 0.4, c[2] + 0.15), (c[0] + dx, c[1] + dy, c[2] - 0.02), (c[0] + dx * 0.5, c[1] + dy * 0.5, c[2] - 0.15)], radius=0.016, family=CR))
    return parts + [kit.conduit("FlaskChain", [(c[0], FRONT - 0.05, -0.42), (c[0], c[1] + 0.02, c[2] + 0.3)], radius=0.012, family=CR)]


def hero_adamantine():
    """A heavy block tome on the belt, keyed shut."""
    x, z = 0.28, -0.8
    return [ground("Tome", (x, FRONT + 0.0, z), (x, FRONT - 0.26, z), (0.2, 0.27), 0.88), kit.block("TomePages", PAPER, (x + 0.012, FRONT - 0.04, z), (x + 0.012, FRONT - 0.22, z), (0.202, 0.24), side=(1, 0, 0), c=0.04),
            key("TomeKey", (x, FRONT - 0.265, z + 0.1), 0.13, 0.07), key("TomeKey2", (x, FRONT - 0.265, z - 0.1), 0.13, 0.07), kit.conduit("TomeChain", [(x, FRONT - 0.05, -0.42), (x, FRONT - 0.1, z + 0.27)], radius=0.016, family=AD)]


def hero_silver():
    """A moon censer on a long chain."""
    at = (-0.3, FRONT - 0.1, -0.42)
    return censer("MoonCenser", at, AG, 0.5, 0.2) + [kit.crescent("CenserMoon", MOON, (at[0], at[1] - 0.26, at[2] - 0.47), radius=0.1, width=0.05, depth=0.03, span=112)]


def hero_gold():
    """A sun monstrance hung on the chest."""
    c = (0, FRONT - 0.2, -0.16)
    parts = [_stretch(dome("Monstrance", AU, (0, 0, 0), 0.16, "front", 0.04, 14), at=c, scale=(0.8, 1, 1))] + sunburst("MonstranceRay", AU, (c[0], c[1] - 0.012, c[2]), 0.13, 0.27, 16, stretch=0.8)
    parts += focus((c[0], c[1] - 0.042, c[2]), 0.07)
    return parts + [kit.conduit(f"MonstranceChain{s}", [(s * 0.2, FRONT - 0.14, 0.46), (s * 0.03, c[1] + 0.01, c[2] + 0.14)], radius=0.01, family=AU) for s in (-1, 1)]


def hero_platinum():
    """A relic book on a chain: plum covers under a pierced platinum lattice, a stone set at the crossing."""
    x, y, z = 0.3, FRONT - 0.2, -0.86
    w, d, t = 0.16, 0.08, 0.22
    parts = [kit.block("RelicBook", PT_LINING, (x, y, z - t), (x, y, z + t), (w, d), side=(1, 0, 0), c=0.2),
             kit.block("RelicBookPages", "Cloth#E8E0C8", (x + 0.012, y, z - t + 0.02), (x + 0.012, y, z + t - 0.02), (w - 0.005, d - 0.025), side=(1, 0, 0), c=0.1),
             kit.block("RelicBookSpine", PT, (x - w, y, z - t - 0.01), (x - w, y, z + t + 0.01), (0.025, d + 0.012), side=(1, 0, 0), c=0.2),
             kit.conduit("RelicBookChain", [(x, FRONT - 0.05, -0.42), (x - w + 0.02, y, z + t)], radius=0.012, family=PT)]
    for i, (a, b) in enumerate((((-1, -t), (1, 0.0)), ((1, -t), (-1, 0.0)), ((-1, 0.0), (1, t)), ((1, 0.0), (-1, t)))):  # the lozenge lattice on its front cover
        parts.append(strip(f"RelicBookBar{i}", PT, [(x + a[0] * w, y - d - 0.005, z + a[1]), (x + b[0] * w, y - d - 0.005, z + b[1])], (0, -1, 0), 0.02, 0.014))
    return parts + kit.rivets("RelicBookStone", GEM, [(x, y - d - 0.01, z)], 0.045, "front")


def hero_obsidian():
    """A knapped scrying mirror at the belt: a disc of glass that shows the gem's colour, in a dark toothed frame."""
    c = (0.0, FRONT - 0.2, -0.74)
    parts = [_stretch(dome("MirrorFrame", OB_FRAME, (0, 0, 0), 0.42, "front", 0.04, 8), at=c, scale=(0.62, 1, 1)),
             _stretch(dome("MirrorGem", GEM, (0, 0, 0), 0.33, "front", 0.03, 8), at=(c[0], c[1] - 0.03, c[2]), scale=(0.62, 1, 1)),
             kit.conduit("MirrorCord", [(c[0] - 0.1, FRONT - 0.05, -0.42), (c[0] - 0.08, c[1], c[2] + 0.36)], radius=0.012, family=OB_CORD),
             kit.conduit("MirrorCord2", [(c[0] + 0.1, FRONT - 0.05, -0.42), (c[0] + 0.08, c[1], c[2] + 0.36)], radius=0.012, family=OB_CORD)]
    for i in range(8):  # knapped flakes round the frame
        a = math.radians(22.5 + 45 * i)
        px, pz = math.cos(a) * 0.42 * 0.62, math.sin(a) * 0.42
        parts.append(kit.block(f"MirrorFlake{i}", "Obsidian", (c[0] + px * 0.9, c[1] - 0.01, c[2] + pz * 0.9), (c[0] + px * 1.3, c[1] - 0.01, c[2] + pz * 1.3), (0.04, 0.014), (0.004, 0.006), side=(-math.sin(a), 0, math.cos(a)), c=0.2))
    return parts


def blindfold(cloth, trim):
    """A seer's blindfold: a band across the eyes with one eye stone that sees for them."""
    z0, z1 = -0.27, -0.04
    return [wall("SoftBlindL", cloth, 0, 66, z0, z1, R + 0.024, 6), wall("SoftBlindR", cloth, 294, 360, z0, z1, R + 0.024, 6), wall("SoftBlindBack", cloth, 66, 294, z0 + 0.03, z1 - 0.03, R + 0.02, 14),
            dome("SoftEyeBed", trim, (0, -(R + 0.02), -0.155), 0.085, "front", 0.02, 8), dome("SoftEyeGem", GEM, (0, -(R + 0.04), -0.155), 0.05, "front", 0.014, 8)]


def prayer_beads(prefix, family, pendant="disc"):
    """A long string of prayer beads round the neck, a pendant of the metal's motif at its foot."""
    pts = []
    for i in range(13):
        t = i / 12 * math.pi
        pts.append((-math.cos(t) * 0.24, FRONT - 0.2, 0.46 - math.sin(t) * 0.5))
    foot = (0, FRONT - 0.205, -0.04)
    return kit.rivets(prefix, family, pts, 0.034) + charms(prefix + "Pendant", family, (0.0,), pendant, z=foot[2] + 0.02)


def candles(prefix, family, at=((0.16, -0.2, 0.2), (0.3, 0.0, 0.3), (0.16, 0.22, 0.16))):
    """Votive candles burning on the shoulder: wax in a small dish of the metal, the flame the tinted mesh."""
    parts = []
    for i, (x, y, tall) in enumerate(at):
        z = 0.57
        parts.append(forge.lathe(f"{prefix}Dish{i}", family, [(0, 0), (0.09, 0.0), (0.1, 0.025), (0.07, 0.03), (0, 0.03)], 8))
        parts.append(forge.lathe(f"{prefix}Wax{i}", PAPER, [(0.05, 0.02), (0.05, tall), (0.03, tall + 0.01), (0, tall + 0.01)], 8))
        parts.append(forge.lathe(f"{prefix}Gem{i}", GEM, [(0, tall), (0.035, tall + 0.04), (0.02, tall + 0.09), (0, tall + 0.14)], 6))
        for obj in parts[-3:]:
            forge.place(obj, at=(x, y, z))
    return parts


def sleeve_seals(prefix, family, ys=(-0.22, 0.02, 0.26)):
    """Talisman strips tied at the wrist, hanging past the hand."""
    parts = [band(prefix + "Tie", STRAPS, -0.3, H + 0.02, 0.05)]
    for i, y in enumerate(ys):
        parts.append(kit.block(f"{prefix}{i}", PAPER, (H + 0.04, y, -0.3), (H + 0.05, y, -0.72 + 0.1 * (i % 2)), (0.08, 0.006), side=(0, 1, 0), c=0.05))
        parts.append(kit.block(f"{prefix}Ink{i}", INK, (H + 0.05, y, -0.4), (H + 0.056, y, -0.58), (0.02, 0.003), side=(0, 1, 0), c=0.05))
    return parts + kit.rivets(prefix + "Pin", family, [(H + 0.048, y, -0.31) for y in ys], 0.03, "out")


def moon_disc():
    """A full moon standing behind the head."""
    return [forge.place(forge.lathe("RigidMoonDisc", MOON, [(0, 0.012), (0.6, 0.012), (0.64, 0.0), (0.6, -0.012), (0, -0.012)], 24), at=(0, R + 0.06, 0.08), rot=(90, 0, 0))]


def shard_crown():
    """Knapped shards of black glass fanned behind the head."""
    parts = []
    for i, deg in enumerate((-60, -30, 0, 30, 60)):
        a = math.radians(deg)
        tall = 0.5 if deg == 0 else 0.4 if abs(deg) == 30 else 0.3
        parts.append(kit.block(f"RigidShard{i}", "Obsidian", (math.sin(a) * 0.3, R + 0.03, 0.2 + math.cos(a) * 0.2), (math.sin(a) * (0.3 + tall), R + 0.06, 0.2 + math.cos(a) * (0.2 + tall)), (0.07, 0.02), (0.006, 0.008), side=(math.cos(a), 0, -math.sin(a)), c=0.2))
    return parts


# metal: (robe cloth, its binding, the robe's cut, sleeve hem or None for bare arms)
ARCANE_ROBE = {"Copper": (CU_CLOTH, "Brass", "wrap", 0.1), "Iron": (FE_CLOTH, FE, "habit", -0.06), "Steel": (ST_CLOTH, STG, "coat", -0.06), "ColdIron": (CI_CLOTH, "Cloth#D8DCE0", "stole", None),
               "CrimsonSteel": (CR_CLOTH, CR, "open", -0.06), "Mithral": (MI_CLOTH, MI_WIRE, "cope", 0.2), "Adamantine": (AD_CLOTH, AD, "cope", 0.1), "Silver": (NIGHT, AG, "open", -0.06),
               "Gold": (AU_CLOTH, AU, "open", -0.06), "Obsidian": (OB_CLOTH, OB_LINING, "stole", None), "Platinum": (PT_CLOTH, PT, "open", 0.1)}
MOURN_CR, MOURN_OB, STEEL_VEIL, COPPER_VEIL = "Cloth#9A4A50", "Cloth#5E5470", "Cloth#8A9AB8", "Cloth#D8B8A0"
HIP = FRONT - 0.13  # where belt items hang
# metal: what each Arcane piece carries besides its robe. The left side of the belt is +X.
ARCANA = {
    "Copper": {"Torso": lambda: hero_copper() + skirt("Skirt", CU_CLOTH, -0.9, 0.09, "Brass") + prayer_beads("Bead", "Brass") + bell("Bell", (-0.44, HIP, -0.66), CU) + bell("Bell2", (-0.3, HIP, -0.72), CU) + hourglass((-0.1, HIP, -0.72), "Brass"),
               "Helm": lambda: brim_veil(COPPER_VEIL, "Brass") + [kit.block("SoftHatSeal", PAPER, (0.2, -(R + 0.2), 0.3), (0.22, -(R + 0.22), 0.0), (0.05, 0.006), side=(1, 0, 0), c=0.05)],
               "Bracer": lambda: sleeve_seals("Talisman", CU, (0.0,))},
    "Iron": {"Torso": lambda: hero_iron() + seals("Seal", FE, (0.12, 0.27)) + keyring((0.44, HIP, -0.52), FE), "Helm": lambda: blindfold(FE_CLOTH, FE),
             "Pauldron": lambda: candles("Candle", FE), "Bracer": lambda: sleeve_seals("Talisman", FE)},
    "Steel": {"Torso": lambda: hero_steel() + charms("Charm", ST, (0.44,), "wedge") + hourglass((0.26, HIP, -0.66), STG) + scroll((-0.34, HIP, -0.62), STG),
              "Helm": lambda: veil(STEEL_VEIL, "face", STG, top=-0.24)},
    "ColdIron": {"Torso": lambda: hero_coldiron() + seals("Seal", CI, (-0.06, 0.08)) + prayer_beads("Bead", CI, "wedge") + keyring((-0.46, HIP, -0.52), CI),
                 "Helm": lambda: veil("Cloth#D8DCE0", "full"), "Bracer": lambda: sleeve_seals("Talisman", CI, (-0.15, 0.15))},
    "CrimsonSteel": {"Torso": lambda: hero_crimson() + skirt("Skirt", CR_CLOTH, -0.8, 0.05) + charms("Charm", CR, (0.26, 0.42), "drop") + prayer_beads("Bead", CR, "drop"),
                     "Helm": lambda: veil(MOURN_CR, "full", CR, top=0.16, back_low=-1.2) + stitched_eye(CR), "Pauldron": lambda: candles("Candle", CR, ((0.2, -0.1, 0.24), (0.2, 0.16, 0.16))),
                     "Bracer": lambda: sleeve_veil(MOURN_CR, CR)},
    "Mithral": {"Torso": lambda: charms("Charm", MI, (0.3, 0.44), "leaf") + bottle("Vial", (-0.38, HIP, -0.62)) + prayer_beads("Bead", MI_WIRE, "leaf") + hourglass((0.1, HIP, -0.66), MI_WIRE) + skirt("Skirt", SHEER, -0.95, 0.06),
                "Helm": lambda: veil(SHEER, "full", MI_WIRE, back_low=-1.2), "Bracer": lambda: sleeve_veil(SHEER, MI_WIRE)},
    "Adamantine": {"Torso": lambda: hero_adamantine() + seals("Seal", ADK, (-0.42, -0.26), length=0.44) + keyring((-0.08, HIP, -0.52), ADK), "Helm": lambda: blindfold(AD_CLOTH, AD),
                   "Bracer": lambda: sleeve_seals("Talisman", ADK)},
    "Silver": {"Torso": lambda: hero_silver() + charms("Charm", MOON, (0.3, 0.44)) + prayer_beads("Bead", MOON) + scroll((0.08, HIP, -0.6), AG), "Helm": lambda: bead_veil(MOON) + veil(SHEER, "back", AG) + moon_disc(),
               "Bracer": lambda: sleeve_veil(SHEER, AG)},
    "Gold": {"Torso": lambda: hero_gold() + seals("Seal", AU, (-0.42, 0.42)) + bell("Bell", (0.26, HIP, -0.68), AU) + scroll((-0.2, HIP, -0.6), AU), "Helm": lambda: veil(SHEER, "back", AU, back_low=-1.25),
             "Pauldron": lambda: candles("Candle", AU)},
    "Obsidian": {"Torso": lambda: hero_obsidian() + bottle("Vial", (0.44, HIP, -0.62)) + bottle("Vial2", (-0.44, HIP, -0.64), 0.125),
                 "Helm": lambda: veil(MOURN_OB, "full", OB_FRAME, top=0.16, back_low=-1.2) + stitched_eye(OB_LINING) + shard_crown(), "Bracer": lambda: sleeve_seals("Talisman", "Obsidian", (-0.15, 0.15))},
    "Platinum": {"Torso": lambda: hero_platinum() + charms("Charm", PT, (-0.44, -0.3), "lozenge") + prayer_beads("Bead", PT, "lozenge") + skirt("Skirt", SHEER, -0.86, 0.06, PT),
                 "Helm": lambda: bead_veil(PT) + veil(SHEER, "back", PT), "Bracer": lambda: sleeve_veil(SHEER, PT)},
}
ARCANE_CORE = ("Torso", "Bracer", "Greave")  # pieces whose metal is the Dexterity cut's, worn under the robe


def arcana(metal, piece):
    """The robe and the mystic kit a metal's Arcane piece wears over its core, or nothing."""
    cloth, trim, style, sleeve = ARCANE_ROBE[metal]
    build = ARCANA.get(metal, {}).get(piece)
    parts = build() if build else []
    if piece == "Torso":
        parts += over_robe(cloth, trim, style)
    elif piece == "Pauldron" and sleeve is not None:
        parts += robe_sleeve(cloth, sleeve)
    return parts


# ---------- HONOURS AND KEEPSAKES: what the Strength and Dexterity cuts wear over their plates.
# The owner's ask after the Arcane sets: "this amount of detail is amazing, I want the other sets
# to have this detail too", then "remove the smaller weapons ... more lore details like you did for
# the magical sets". So no weapons here: a Strength set wears a veteran's honours (slung shield,
# sash of rank with oath tokens, half cloak, shoulder emblem, oath seals, keepsakes) and a Dexterity
# set a wanderer's kit (pocketed bandolier, scarf, short half cape, rope or satchel, keepsakes).
WOOD, BONE = "Leather#6A4A30", "Cloth#D8CCB0"
SIDE = FRONT - 0.16  # where the horn hangs, clear of the tassets


def _loop(name, x, y, z, family=STRAPS):
    """The cord or frog a belt item hangs by."""
    return kit.conduit(name, [(x, FRONT - 0.05, -0.42), (x, y + 0.02, z)], radius=0.012, family=family)


def belt_pouch(name, at, leather, metal, w=0.11, tall=0.28):
    """A flapped belt pouch (0.3 studs wide) closed with a stud of the metal."""
    x, y, z = at
    return [kit.block(name, leather, (x, y, z), (x, y, z - tall), (w, 0.05), (w * 0.9, 0.045), side=(1, 0, 0), c=0.25),
            kit.block(name + "Flap", leather, (x, y - 0.012, z + 0.012), (x, y - 0.016, z - tall * 0.5), (w + 0.006, 0.05), (w * 0.8, 0.045), side=(1, 0, 0), c=0.25)] + \
        kit.rivets(name + "Stud", metal, [(x, y - 0.066, z - tall * 0.36)], 0.042)


def canteen(name, at, leather, metal, r=0.2):
    """A round water flask in a leather sling."""
    x, y, z = at
    return [_stretch(dome(name, leather, (0, 0, 0), r, "front", 0.07, 10), at=at, scale=(0.62, 1, 1)),
            _stretch(dome(name + "Boss", metal, (0, 0, 0), r * 0.4, "front", 0.03, 8), at=(x, y - 0.06, z), scale=(0.62, 1, 1)),
            kit.block(name + "Neck", metal, (x, y, z + r * 0.9), (x, y, z + r + 0.06), (0.022, 0.03), side=(1, 0, 0), c=0.3), _loop(name + "Sling", x, y, z + r + 0.05)]


def rope_coil(name, at, family="Cloth#B8A07C", r=0.18):
    """A coil of rope tied at the belt."""
    x, y, z = at
    wall_ = [(-0.03, -0.03), (0.03, -0.03), (0.03, 0.03), (-0.03, 0.03)]
    return [forge.place(forge.arc(f"{name}{i}", family, r - 0.03 * i, 0, 360, wall_, 12), at=(x, y - 0.04 * i, z), rot=(90, 0, 0), scale=(0.62, 1, 1)) for i in range(2)] + \
        [kit.block(name + "Tie", STRAPS, (x, y - 0.02, z + r + 0.03), (x, y - 0.03, z + r - 0.1), (0.03, 0.07), side=(1, 0, 0), c=0.2), _loop(name + "Loop", x, y, z + r)]


def trophies(prefix, family, xs, z=-0.44, cord=STRAPS):
    """Teeth and claws taken in the field, strung along the belt."""
    parts = []
    for i, x in enumerate(xs):
        parts.append(kit.block(f"{prefix}{i}", family, (x, FRONT - 0.07, z), (x + 0.02 * (1 if i % 2 else -1), FRONT - 0.09, z - 0.3 - 0.06 * (i % 2)), (0.045, 0.03), (0.005, 0.005), side=(1, 0, 0), c=0.3))
    return parts + [kit.conduit(prefix + "String", [(xs[0] - 0.04, FRONT - 0.06, z + 0.01), (xs[-1] + 0.04, FRONT - 0.06, z + 0.01)], radius=0.01, family=cord)]


def bedroll(cloth, metal):
    """A blanket roll strapped across the small of the back."""
    y, z = BACK + 0.1, -0.3
    return [kit.block("Bedroll", cloth, (-0.36, y, z), (0.36, y, z), (0.085, 0.1), side=(0, 0, 1), c=0.35)] + \
        [kit.block(f"BedrollStrap{s}", STRAPS, (s * 0.22 - 0.025, y, z), (s * 0.22 + 0.025, y, z), (0.092, 0.108), side=(0, 0, 1), c=0.35) for s in (-1, 1)] + \
        kit.rivets("BedrollBuckle", metal, [(s * 0.22, y + 0.11, z) for s in (-1, 1)], 0.03, "back")


def favour(cloth, trim=None, low=-0.42):
    """A favour tied round the helm, its two tails down the back."""
    parts = [kit.block(f"SoftFavour{i}", cloth, (x, R + 0.03, 0.12), (x * 1.5, R + 0.05, low + 0.1 * i), (0.05, 0.008), (0.04, 0.006), side=(1, 0, 0), c=0.1) for i, x in enumerate((-0.1, 0.1))]
    parts.append(kit.block("SoftFavourKnot", cloth, (-0.06, R + 0.035, 0.12), (0.06, R + 0.035, 0.12), (0.04, 0.02), side=(0, 0, 1), c=0.3))
    if trim:
        parts += kit.rivets("FavourPin", trim, [(0, R + 0.056, 0.12)], 0.035, "back")
    return parts


def wrist_wrap(cloth, metal, tails=True):
    """A cloth wrap at the wrist with a pin of the metal, its ends left loose."""
    parts = [band("Wrap", cloth, -0.26, H + 0.024, 0.1)] + kit.rivets("WrapPin", metal, [(H + 0.04, 0.0, -0.26)], 0.034, "out")
    if tails:
        parts += [kit.block(f"WrapTail{i}", cloth, (H + 0.03, y, -0.3), (H + 0.05, y + 0.03, -0.56 + 0.1 * i), (0.05, 0.006), (0.035, 0.005), side=(0, 1, 0), c=0.1) for i, y in enumerate((0.16, 0.28))]
    return parts


def arm_copper():
    """A war horn of beaten copper, banded in brass."""
    x, y = 0.4, SIDE
    pts = [(x - 0.24, y, -0.58), (x - 0.1, y, -0.8), (x + 0.04, y, -0.86), (x + 0.15, y, -0.72)]
    sizes = [(0.03, 0.035), (0.055, 0.075), (0.08, 0.12), (0.11, 0.17)]
    parts = [kit.block(f"Horn{i}", CU, pts[i], pts[i + 1], sizes[i], sizes[i + 1], side=(0, 1, 0), c=0.35) for i in range(3)]
    parts += [kit.block(f"HornBand{i}", "Brass", tuple(p + (q - p) * 0.9 for p, q in zip(pts[i], pts[i + 1])), pts[i + 1], tuple(s * 1.08 for s in sizes[i + 1]), side=(0, 1, 0), c=0.35) for i in range(3)]
    return parts + [kit.conduit("HornCord", [(x - 0.14, FRONT - 0.05, -0.42), (x - 0.2, y, -0.6)], radius=0.012, family=STRAPS), kit.conduit("HornCord2", [(x + 0.1, FRONT - 0.05, -0.42), (x + 0.1, y, -0.66)], radius=0.012, family=STRAPS)]


def kit_adamantine():
    """A sapper's tool roll: ground wedges and a keyed prybar."""
    x, y, z = 0.0, HIP - 0.03, -0.62
    parts = [kit.block("ToolRoll", AD_LEATHER, (x - 0.3, y, z), (x + 0.3, y, z), (0.11, 0.06), side=(0, 0, 1), c=0.3)] + [kit.block(f"ToolTie{s}", STRAPS, (x + s * 0.2 - 0.02, y, z), (x + s * 0.2 + 0.02, y, z), (0.118, 0.067), side=(0, 0, 1), c=0.3) for s in (-1, 1)]
    for i, dx in enumerate((-0.12, -0.04, 0.04, 0.12)):
        parts.append(ground(f"ToolWedge{i}", (x + dx, y - 0.02, z + 0.08), (x + dx, y - 0.02, z + 0.26 + 0.05 * (i % 2)), (0.036, 0.036), 0.5, side=(1, 0, 0)))
    return parts + [key("ToolKey", (x, y - 0.066, z), 0.08, 0.06), _loop("ToolLoopA", x - 0.26, y, z + 0.08), _loop("ToolLoopB", x + 0.26, y, z + 0.08)]


def _extent(parts, axis, sign=1, where=None, default=0.0):
    """The furthest a piece's parts reach along an axis (sign +1 or -1), over the vertices `where` accepts."""
    best = None
    for obj in parts:
        basis = obj.matrix_basis
        for v in obj.data.vertices:
            p = basis @ v.co
            if (where is None or where(p)) and (best is None or p[axis] * sign > best):
                best = p[axis] * sign
    return default if best is None else best * sign


def _chest_front(parts):
    return min(_extent(parts, 1, -1, lambda p: abs(p.x) < 0.42 and -0.4 < p.z < 0.45, FRONT), FRONT) - 0.014


def _back_face(parts):
    return max(_extent(parts, 1, 1, lambda p: abs(p.x) < 0.4 and -0.45 < p.z < 0.45, BACK), BACK) + 0.014


def token(name, family, shape, at, out=(0, -1, 0)):
    """One motif piece a quarter stud across, lying on a face: an oath token, a thrown piece."""
    x, y, z = at
    if shape == "disc":
        return [_stretch(dome(name, family, (0, 0, 0), 0.1, "front" if out[1] < 0 else "back", 0.03, 8), at=at, scale=(0.8, 1, 1))]
    if shape == "square":
        return [_stretch(dome(name, family, (0, 0, 0), 0.11, "front" if out[1] < 0 else "back", 0.03, 4), at=at, scale=(0.8, 1, 1))]
    if shape == "leaf":
        return [leaf(name, family, (x, y, z + 0.12), (x, y, z - 0.16), 0.1)]
    if shape == "drop":
        return [drip(name, family, (x, y, z + 0.1), 0.24, 0.08, out)]
    if shape == "key":
        return [key(name, (x, y, z), 0.085, 0.06, out, upright=True)]
    if shape == "wedge":
        return [kit.block(name, family, (x, y, z + 0.1), (x, y, z - 0.14), (0.07, 0.016), (0.012, 0.01), side=(1, 0, 0), c=0.2)]
    return [lozenge(name, family, at, 0.065, 0.12, out, 0.018)]


def baldric(leather, family, shape, y_front, y_back, tokens=(0.32, 0.52), back=True):
    """A broad strap from the right shoulder to the left hip with oath tokens on it; back=False ends it at the shoulder
    (Steel's wreath hangs there and nothing may cross it)."""
    a, b = (-0.4, y_front, 0.46), (0.42, y_front, -0.38)
    parts = [strap("Baldric", leather, a, b, 0.11)] + ([strap("BaldricBack", leather, (-0.4, y_back, 0.46), (0.42, y_back, -0.38), 0.11)] if back else []) + \
        [kit.block("BaldricBuckle", family, (0.08, y_front - 0.014, -0.04), (0.14, y_front - 0.014, -0.1), (0.07, 0.012), side=(0.7, 0, 0.7), c=0.2)]
    for i, t in enumerate(tokens):
        parts += token(f"Oath{i}", family, shape, (a[0] + (b[0] - a[0]) * t - 0.02, y_front - 0.02, a[2] + (b[2] - a[2]) * t - 0.08))
    return parts


ARM_TOP = 0.5  # the upper arm's top in its unit space: a cloak with no plate under it rests here


def _seat(parts, r, a0, a1, share=0.97):
    """Where a cloak's top rests: on the highest plate under its own cap (a neck guard or rim outside the cap does not
    lift it; a stray stud is ignored), or on the arm itself. The owner saw cloaks float above the shoulder (Dec 16)."""
    heights = []
    for obj in parts:
        basis = obj.matrix_basis
        for v in obj.data.vertices:
            p = basis @ v.co
            deg = math.degrees(math.atan2(p.x, -p.y)) % 360
            if math.hypot(p.x, p.y) > r * 0.45 and a0 <= deg <= a1 and p.z > 0.2:
                heights.append(p.z)
    heights.sort()
    plate = heights[int(share * (len(heights) - 1))] if heights else ARM_TOP
    return max(plate, ARM_TOP) + 0.015


def half_cloak(parts, cloth, trim, low=-0.95, a0=15, a1=205, knots=None):
    """A cloak worn over one shoulder: it clears whatever the shoulder already wears and hangs outside the arm."""
    r = max(_extent(parts, 0, 1, lambda p: -0.2 < p.z < 0.5, H), math.hypot(H, H) - 0.04) + 0.03
    top = _seat(parts, r, a0, a1)
    # the cloth lies across the whole shoulder top (owner, Dec 16 22:41: "doesn't sit properly on the shoulder"), rounds
    # over its outer edge and falls close to the plate; no roll standing on top. The cap is level all round; only the
    # fall below it is tapered, about its own top, so the hem rises toward both edges while the cap stays seated.
    zt = top - 0.3
    cap = [(top, -r * 0.92), (top - 0.005, -r * 0.45), (top - 0.05, -0.1), (top - 0.14, -0.01), (zt - 0.02, -0.004),
           (zt - 0.02, -0.024), (top - 0.14, -0.03), (top - 0.08, -0.11), (top - 0.035, -r * 0.45), (top - 0.03, -r * 0.92)]
    fall = [(0.0, -0.004), (low - zt, 0.03), (low - zt, 0.012), (0.0, -0.024)]
    hem = [(low - zt + 0.07, 0.038), (low - zt + 0.02, 0.042), (low - zt + 0.02, 0.02), (low - zt + 0.07, 0.02)]
    taper = [1.0 - 0.26 * (abs(i - 6) / 6) ** 1.5 for i in range(13)]  # the hem rises toward both edges: it hangs, it is not a board
    made = [forge.arc("SoftCloak", cloth, r, a0, a1, cap, 12),
            forge.place(forge.arc("SoftCloakFall", cloth, r, a0, a1, fall, 12, taper), at=(0, 0, zt)),
            forge.place(forge.arc("SoftCloakHem", trim, r, a0, a1, hem, 12, taper), at=(0, 0, zt))]
    a = math.radians(a0 + 14)
    made.append(dome("CloakBrooch", trim, (math.sin(a) * (r + 0.02), -math.cos(a) * (r + 0.02), top - 0.2), 0.1, a0 + 14, 0.04, 8))
    for i, (deg, z) in enumerate(knots or ()):  # things knotted into the cloak (Obsidian's shards)
        k = math.radians(deg)
        made.append(kit.block(f"CloakKnot{i}", "Obsidian", (math.sin(k) * (r + 0.07), -math.cos(k) * (r + 0.07), z), (math.sin(k) * (r + 0.1), -math.cos(k) * (r + 0.1), z - 0.24), (0.06, 0.014), (0.01, 0.006), side=(math.cos(k), math.sin(k), 0), c=0.2))
    return made


def badge(parts, family, shape, trim=None):
    """The motif plate on the weapon-arm shoulder, facing out: about a third of a stud."""
    x = _extent(parts, 0, 1, lambda p: 0.0 < p.z < 0.45 and abs(p.y) < 0.3, H) + 0.012
    out = (1, 0, 0)
    if shape == "disc":
        return [dome("Badge", family, (x, 0, 0.22), 0.16, "out", 0.045, 10)] + kit.rivets("BadgeBoss", trim or family, [(x + 0.045, 0, 0.22)], 0.04, "out")  # 20% smaller (critic)
    if shape == "square":
        return [dome("Badge", family, (x, 0, 0.22), 0.22, "out", 0.04, 4)] + kit.rivets("BadgeBoss", trim or family, [(x + 0.04, 0, 0.22)], 0.05, "out")
    if shape == "leaf":
        return [leaf("Badge", family, (x + 0.01, 0, 0.5), (x + 0.02, 0, -0.08), 0.17, side=(0, 1, 0))]
    if shape == "drop":
        return [drip("Badge", family, (x, 0, 0.46), 0.42, 0.12, out)]
    if shape == "key":
        return [ground("BadgeBlock", (x - 0.02, 0, 0.22), (x + 0.05, 0, 0.22), (0.2, 0.18), 0.8, side=(0, 1, 0)), key("Badge", (x + 0.052, 0, 0.22), 0.13, 0.08, out, upright=True)]
    if shape == "wedge":
        return [kit.block("Badge", family, (x, 0, 0.44), (x + 0.02, 0, 0.0), (0.2, 0.03), (0.03, 0.012), side=(0, 1, 0), c=0.15)] + chevron("BadgeCut", (x + 0.036, 0, 0.36), 0.1, 0.1, out)
    if shape == "sun":
        return [dome("Badge", family, (x, 0, 0.26), 0.13, "out", 0.05, 10)] + sunburst("BadgeRay", family, (x + 0.01, 0, 0.26), 0.11, 0.34, 12, "out")
    if shape == "moon":
        return [dome("Badge", family, (x, 0, 0.22), 0.2, "out", 0.05, 12), dome("BadgeDark", NIELLO, (x + 0.03, 0.07, 0.26), 0.14, "out", 0.03, 10)]
    return [lozenge("Badge", family, (x, 0, 0.22), 0.17, 0.25, out, 0.03)] + ([lozenge("BadgeInner", trim, (x + 0.02, 0, 0.22), 0.08, 0.12, out, 0.02)] if trim else [])


# --- the slung shield, one per metal, in the metal's craft: at least a stud across ---
def _round_shield(family, y, r=0.38, height=0.1, name="Shield"):
    return _stretch(dome(name, family, (0, 0, 0), r, "back", height, 16), at=(0, y, 0.0), scale=(0.8, 1, 1))


def _board(family, y, half_w=0.27, top=0.42, bottom=-0.44, thick=0.035, taper=1.0, name="Shield"):
    return kit.block(name, family, (0, y + thick, top), (0, y + thick, bottom), (half_w, thick), (half_w * taper, thick), side=(1, 0, 0), c=0.12)


def _heater(family, y, half_w=0.28, name="Shield"):
    return [kit.block(name, family, (0, y + 0.035, 0.42), (0, y + 0.035, 0.0), (half_w, 0.035), side=(1, 0, 0), c=0.12),
            kit.block(name + "Point", family, (0, y + 0.035, 0.0), (0, y + 0.035, -0.5), (half_w, 0.035), (0.03, 0.03), side=(1, 0, 0), c=0.12)]


def shield(metal, y):
    """The shield slung on the back of a metal's Strength set."""
    f = y + 0.075  # its face
    if metal == "Copper":
        return [_round_shield(CU, y), _stretch(dome("ShieldRim", "Brass", (0, 0, 0), 0.41, "back", 0.03, 16), at=(0, y - 0.004, 0), scale=(0.8, 1, 1)), _stretch(dome("ShieldBoss", "Brass", (0, 0, 0), 0.12, "back", 0.08, 10), at=(0, y + 0.09, 0), scale=(0.8, 1, 1))] + \
            kit.rivets("ShieldStud", "Brass", [(math.cos(i * math.pi / 4) * 0.24, y + 0.05, math.sin(i * math.pi / 4) * 0.3) for i in range(8)], 0.035, "back")
    if metal == "Iron":
        return [_board(WOOD, y)] + [kit.block(f"ShieldBand{i}", FE, (-0.28, f, z), (0.28, f, z), (0.05, 0.012), side=(0, 0, 1), c=0.1) for i, z in enumerate((0.3, 0.0, -0.32))] + \
            square_rivets("ShieldRivet", [(x, f + 0.012, z) for z in (0.3, 0.0, -0.32) for x in (-0.2, 0.0, 0.2)], "back", 0.034) + [dome("ShieldBoss", FE, (0, f + 0.01, 0.0), 0.1, "back", 0.07, 8)]
    if metal == "Steel":
        return _heater(ST, y) + [kit.block("ShieldKeel", ST, (0, f + 0.01, 0.4), (0, f + 0.01, -0.46), (0.035, 0.03), (0.01, 0.01), side=(1, 0, 0), c=0.3),
                                 kit.block("ShieldChief", STG, (-0.28, f, 0.36), (0.28, f, 0.36), (0.04, 0.01), side=(0, 0, 1), c=0.1)] + kit.rivets("ShieldStone", GEM, [(0, f + 0.04, 0.16)], 0.05, "back")
    if metal == "ColdIron":
        return [_board(CI, y, 0.26, 0.44, -0.48, 0.04, 0.8)] + chevron("ShieldCutA", (0, f + 0.012, 0.22), 0.16, 0.14, (0, 1, 0)) + chevron("ShieldCutB", (0, f + 0.012, -0.08), 0.13, 0.12, (0, 1, 0)) + \
            staple("ShieldStaple", (0, f + 0.01, 0.38), 0.1, (0, 1, 0))
    if metal == "CrimsonSteel":
        return _heater(CRD, y, 0.25) + [kit.block(f"ShieldRib{i}", CR, (x, f, 0.4), (x * 0.2, f, -0.44 + abs(x) * 0.6), (0.026, 0.022), (0.012, 0.012), side=(1, 0, 0), c=0.3) for i, x in enumerate((-0.18, -0.06, 0.06, 0.18))] + \
            [kit.block("ShieldBar", CR, (-0.25, f, 0.4), (0.25, f, 0.4), (0.03, 0.022), side=(0, 0, 1), c=0.3)]
    if metal == "Mithral":
        return [leaf("Shield", MI, (0, y + 0.03, 0.46), (0, y + 0.03, -0.56), 0.26), kit.conduit("ShieldRib", [(0, y + 0.085, 0.42), (0, y + 0.07, -0.5)], radius=0.016, family=MI_WIRE)] + \
            [kit.conduit(f"ShieldVein{i}", [(0, y + 0.08, z), (s * 0.2, y + 0.06, z + 0.14)], radius=0.01, family=MI_WIRE) for i, (s, z) in enumerate(((-1, 0.1), (1, 0.1), (-1, -0.12), (1, -0.12)))]
    if metal == "Adamantine":
        return [_board(AD, y, 0.28, 0.42, -0.46, 0.045), ground("ShieldBlock", (0, f + 0.01, 0.0), (0, f + 0.09, 0.0), (0.12, 0.16), 0.75, side=(1, 0, 0)), key("ShieldKeyA", (0, f + 0.022, 0.3), 0.1, 0.07, (0, 1, 0)), key("ShieldKeyB", (0, f + 0.022, -0.3), 0.1, 0.07, (0, 1, 0))]
    if metal == "Silver":
        return [_round_shield(AG, y, 0.38, 0.09), _stretch(dome("ShieldRim", NIELLO, (0, 0, 0), 0.41, "back", 0.03, 16), at=(0, y - 0.004, 0), scale=(0.8, 1, 1)),
                kit.crescent("ShieldMoon", MOON, (0, y + 0.1, -0.06), radius=0.17, width=0.08, depth=0.03, span=112)]
    if metal == "Gold":
        return [_round_shield(AUD, y, 0.38, 0.07), _stretch(dome("ShieldSun", AU, (0, 0, 0), 0.13, "back", 0.07, 12), at=(0, y + 0.07, 0), scale=(0.8, 1, 1))] + sunburst("ShieldRay", AU, (0, y + 0.07, 0), 0.12, 0.34, 16, stretch=0.8) + \
            [_stretch(dome("ShieldRim", AU, (0, 0, 0), 0.41, "back", 0.03, 16), at=(0, y - 0.004, 0), scale=(0.8, 1, 1))]
    if metal == "Obsidian":
        return [_board(OB_FRAME, y, 0.28, 0.42, -0.44)] + [t for i, (z, n, shift) in enumerate(((0.38, 4, 0.0), (0.12, 4, 0.5), (-0.14, 4, 0.0))) for t in kit.tiles_flat(f"ShieldTile{i}_", "Obsidian", z, 0.3, n, 0.26, f, "x", 1, shift, 0.022)]
    parts = [_round_shield(PT_LINING, y, 0.36, 0.06), _stretch(dome("ShieldRim", PT, (0, 0, 0), 0.39, "back", 0.03, 16), at=(0, y - 0.004, 0), scale=(0.8, 1, 1))]
    for i, (a, b) in enumerate((((-0.26, 0.0), (0.0, 0.34)), ((0.0, 0.34), (0.26, 0.0)), ((0.26, 0.0), (0.0, -0.34)), ((0.0, -0.34), (-0.26, 0.0)), ((-0.13, 0.17), (0.13, -0.17)), ((0.13, 0.17), (-0.13, -0.17)))):
        parts.append(strip(f"ShieldLattice{i}", PT, [(a[0], y + 0.06, a[1]), (b[0], y + 0.06, b[1])], (0, 1, 0), 0.03, 0.016))
    return parts + kit.rivets("ShieldStone", GEM, [(0, y + 0.075, 0.0)], 0.05, "back")


# --- the skirmisher's kit ---
def scarf(cloth, trim=None):
    """A scarf wound at the neck, one end left trailing down the chest."""
    parts = [forge.place(forge.lathe("SoftScarf", cloth, [(0.2, 0.0), (0.37, 0.01), (0.42, 0.06), (0.36, 0.11), (0.22, 0.1)], 12), at=(0, 0, 0.45), scale=(0.74, 1.2, 1)),
             kit.block("SoftScarfEnd", cloth, (0.2, FRONT - 0.04, 0.5), (0.27, FRONT - 0.07, -0.02), (0.075, 0.012), (0.06, 0.008), side=(1, 0, 0), c=0.1),
             kit.block("SoftScarfEndB", cloth, (0.24, BACK + 0.04, 0.5), (0.3, BACK + 0.07, 0.12), (0.07, 0.012), (0.055, 0.008), side=(1, 0, 0), c=0.1)]
    if trim:
        parts.append(kit.block("ScarfHem", trim, (0.268, FRONT - 0.072, 0.02), (0.272, FRONT - 0.074, -0.03), (0.062, 0.012), side=(1, 0, 0), c=0.1))
    return parts


def satchel(y, leather, metal):
    """A satchel worn low on the back."""
    x, z = -0.1, -0.2
    return [kit.block("Satchel", leather, (x, y + 0.07, z + 0.16), (x, y + 0.07, z - 0.16), (0.2, 0.07), (0.19, 0.065), side=(1, 0, 0), c=0.2),
            kit.block("SatchelFlap", leather, (x, y + 0.1, z + 0.17), (x, y + 0.104, z - 0.04), (0.205, 0.05), (0.18, 0.046), side=(1, 0, 0), c=0.2),
            kit.block("SatchelStrap", STRAPS, (x - 0.1, y + 0.15, z + 0.0), (x - 0.1, y + 0.152, z - 0.12), (0.025, 0.008), side=(1, 0, 0), c=0.1),
            kit.block("SatchelStrapB", STRAPS, (x + 0.1, y + 0.15, z + 0.0), (x + 0.1, y + 0.152, z - 0.12), (0.025, 0.008), side=(1, 0, 0), c=0.1)] + \
        kit.rivets("SatchelBuckle", metal, [(x - 0.1, y + 0.16, z - 0.1), (x + 0.1, y + 0.16, z - 0.1)], 0.04, "back")


def back_rope(y, family="Cloth#B8A07C", hook=None):
    """A coiled rope worn low on the back, with a grapple of the metal if `hook` is given."""
    x, z, r = 0.0, -0.16, 0.24
    wall_ = [(-0.035, -0.035), (0.035, -0.035), (0.035, 0.035), (-0.035, 0.035)]
    parts = [forge.place(forge.arc(f"BackRope{i}", family, r - 0.045 * i, 0, 360, wall_, 14), at=(x, y + 0.04 + 0.04 * i, z), rot=(90, 0, 0), scale=(0.8, 1, 1)) for i in range(3)]
    parts.append(kit.block("BackRopeTie", STRAPS, (x, y + 0.1, z + r * 1.0), (x, y + 0.1, z + r * 0.45), (0.035, 0.09), side=(1, 0, 0), c=0.2))
    if hook:
        parts.append(kit.block("GrappleStem", hook, (x, y + 0.13, z - 0.05), (x, y + 0.13, z - 0.42), (0.026, 0.024), side=(1, 0, 0), c=0.2))
        for i, dx in enumerate((-1, 1)):
            parts.append(kit.block(f"GrappleFluke{i}", hook, (x, y + 0.13, z - 0.42), (x + dx * 0.15, y + 0.13, z - 0.22), (0.026, 0.024), (0.006, 0.006), side=(0, 1, 0), c=0.2))
    return parts


# metal: its family, trim, leather, half-cloak cloth, motif (token and shoulder plate), and what the
# Dexterity cut wears low on the back ("rope", "hook" = rope with a grapple, "satchel").
GEAR = {
    "Copper": dict(fam=CU, trim="Brass", leather=LEATHER, cloak="Cloth#A8885C", motif="disc", back="rope"),
    "Iron": dict(fam=FE, trim=FE_RIVET, leather=FE_LEATHER, cloak=FE_CLOTH, motif="square", back="hook"),
    "Steel": dict(fam=ST, trim=STG, leather=ST_LEATHER, cloak=ST_CLOTH, motif="lozenge", back="satchel"),
    "ColdIron": dict(fam=CI, trim=CI, leather=CI_LEATHER, cloak="Cloth#D8DCE0", motif="wedge", back="hook"),
    "CrimsonSteel": dict(fam=CR, trim=CR, leather=CR_LEATHER, cloak=CR_CLOTH, motif="drop", back="satchel"),
    "Mithral": dict(fam=MI, trim=MI_WIRE, leather=MI_LEATHER, cloak="Cloth#C8D8D0", motif="leaf", back="rope"),
    "Adamantine": dict(fam=AD, trim=ADK, leather=AD_LEATHER, cloak=AD_CLOTH, motif="key", back="hook"),
    "Silver": dict(fam=AG, trim=MOON, leather=AG_LEATHER, cloak="Cloth#C8CCD0", motif="moon", back="satchel"),
    "Gold": dict(fam=AU, trim=AU, leather=AU_LEATHER, cloak=AU_CLOTH, motif="sun", back="satchel"),
    "Obsidian": dict(fam="Obsidian", trim=OB_FRAME, leather=OB_CORD, cloak="Cloth#6A5A4A", motif="lozenge", back="rope"),
    "Platinum": dict(fam=PT, trim=PT, leather="Leather#D8D0C0", cloak=PT_LINING, motif="lozenge", back="satchel"),
}
_TOKEN = {"moon": "disc", "sun": "disc"}


# --- The back piece: one hero piece per metal, carried where the shield used to hang (design review, Dec 16):
# the calling's own gear from the smithing identity doc. Strength wears it high on the back; Dexterity a
# lighter travel piece low on the back. All of it at least a quarter stud. y = the back face.
# No lamps or lanterns on ore armour (user, Dec 16 22:22 Brussels): lamps become a carried item later.
def back_bell(prefix, at, metal, band, size=1.0):
    """A hand bell hung mouth down on a cord: the watch's alarm."""
    x, y, z = at
    bell = forge.place(forge.lathe(prefix, metal, [(0, 1), (0.3, 1), (0.42, 0.7), (0.5, 0.1), (0.8, -0.55), (1, -0.8), (0.92, -0.86), (0.7, -0.7), (0, -0.7)], 12),
                       at=(x, y + 0.1 * size, z), scale=(0.12 * size, 0.1 * size, 0.16 * size))
    return [bell, kit.block(prefix + "Band", band, (x, y + 0.1 * size, z - 0.04 * size), (x, y + 0.1 * size, z - 0.01 * size), (0.07 * size, 0.06 * size), side=(1, 0, 0), c=0.4),
            kit.conduit(prefix + "Cord", [(x - 0.1, y + 0.04, z + 0.36 * size), (x, y + 0.1 * size, z + 0.17 * size)], radius=0.012, family=STRAPS)]


def watch_log(prefix, at, cover, band):
    """An iron-bound watch log on a short chain: the night's hours written down."""
    x, y, z = at
    parts = [kit.block(prefix, cover, (x, y + 0.06, z - 0.15), (x, y + 0.06, z + 0.15), (0.12, 0.05), side=(1, 0, 0), c=0.2),
             kit.block(prefix + "Pages", "Cloth#E8E0C8", (x + 0.01, y + 0.06, z - 0.14), (x + 0.01, y + 0.06, z + 0.14), (0.115, 0.03), side=(1, 0, 0), c=0.1),
             kit.conduit(prefix + "Chain", [(x - 0.14, y + 0.02, z + 0.3), (x - 0.1, y + 0.06, z + 0.15)], radius=0.011, family=band)]
    parts += [kit.block(f"{prefix}Band{i}", band, (x - 0.125, y + 0.06, dz), (x + 0.125, y + 0.06, dz), (0.012, 0.056), side=(0, 0, 1), c=0.1) for i, dz in enumerate((z - 0.1, z + 0.1))]
    return parts


def roll(name, cloth, y, z, half=0.42, r=(0.12, 0.13), metal=None):
    """A blanket or fur roll strapped across the back."""
    parts = [kit.block(name, cloth, (-half, y + r[1], z), (half, y + r[1], z), r, side=(0, 0, 1), c=0.35)]
    parts += [kit.block(f"{name}Strap{s}", STRAPS, (s * 0.26 - 0.03, y + r[1], z), (s * 0.26 + 0.03, y + r[1], z), (r[0] + 0.008, r[1] + 0.008), side=(0, 0, 1), c=0.35) for s in (-1, 1)]
    if metal:
        parts += kit.rivets(name + "Buckle", metal, [(s * 0.26, y + 2 * r[1] + 0.012, z) for s in (-1, 1)], 0.034, "back")
    return parts


def tube(name, leather, metal, y, a, b, r=0.065):
    """A map or scroll case slung across the back."""
    ax, az = a
    bx, bz = b
    return [kit.block(name, leather, (ax, y + r, az), (bx, y + r, bz), (r, r), side=(0, 1, 0), c=0.3),
            kit.block(name + "CapA", metal, (ax - (bx - ax) * 0.06, y + r, az - (bz - az) * 0.06), (ax + (bx - ax) * 0.06, y + r, az + (bz - az) * 0.06), (r + 0.012, r + 0.012), side=(0, 1, 0), c=0.3),
            kit.block(name + "CapB", metal, (bx - (bx - ax) * 0.06, y + r, bz - (bz - az) * 0.06), (bx + (bx - ax) * 0.06, y + r, bz + (bz - az) * 0.06), (r + 0.012, r + 0.012), side=(0, 1, 0), c=0.3)]


def box(name, outer, inner, y, at, half=(0.2, 0.13, 0.2), lid=True):
    """A casket or dispatch box strapped to the back; half = (across, out from the back, up)."""
    x, z = at
    w, d, h = half
    parts = [kit.block(name, outer, (x, y + d, z - h), (x, y + d, z + h), (w, d), side=(1, 0, 0), c=0.08)]
    if lid:
        parts.append(kit.block(name + "Lid", outer, (x, y + d, z + h), (x, y + d, z + h + 0.06), (w + 0.02, d + 0.02), (w - 0.02, d - 0.02), side=(1, 0, 0), c=0.1))
    parts.append(kit.block(name + "Panel", inner, (x, y + 2 * d + 0.004, z - h * 0.7), (x, y + 2 * d + 0.004, z + h * 0.7), (w * 0.75, 0.01), side=(1, 0, 0), c=0.1))
    return parts


def horseshoe(name, at, family=CI):
    """A horseshoe hung by its toe, open end down."""
    flat = [(-0.016, -0.03), (0.016, -0.03), (0.016, 0.03), (-0.016, 0.03)]
    return forge.place(forge.arc(name, family, 0.12, 35, 325, flat, 10), at=at, rot=(-90, 0, 0), scale=(0.55, 1, 0.75))


def _grown(parts, anchor, k):
    """Scales placed parts by k about an anchor on the back face (the pieces read at game distance only this big)."""
    ax, ay, az = anchor
    for obj in parts:
        x, y, z = obj.location
        obj.location = (ax + k * (x - ax), ay + k * (y - ay), az + k * (z - az))
        obj.scale = tuple(v * k for v in obj.scale)
    return parts


HERO_SCALE, TRAVEL_SCALE = 1.55, 1.45


HERO_STANDOFF, TRAVEL_STANDOFF = 0.24, 0.2  # studs from the back face to a piece's outer face (design review v3)


def _stood_off(parts, y, depth, name):
    """Pushes a flat back piece out until it stands `depth` off the back, on a two-post carrying frame."""
    reach = _extent(parts, 1, 1, None, y) - y
    if reach >= depth:
        return parts
    push = depth - reach
    for obj in parts:
        x, oy, z = obj.location
        obj.location = (x, oy + push, z)
    top, bottom = _extent(parts, 2, 1, None, 0.3), _extent(parts, 2, -1, None, -0.3)
    cx = (_extent(parts, 0, 1, None, 0.0) + _extent(parts, 0, -1, None, 0.0)) / 2
    z0, z1 = bottom + (top - bottom) * 0.2, top - (top - bottom) * 0.2
    return parts + [kit.block(f"{name}Frame{i}", STRAPS, (cx + dx, y + 0.004 + push / 2, z1), (cx + dx, y + 0.004 + push / 2, z0), (0.026, push / 2 + 0.01), side=(1, 0, 0), c=0.2)
                    for i, dx in enumerate((-0.12, 0.12))]


def hero_back(metal, y):
    """A metal's Strength hero piece, high on the back, grown to read at game distance and standing off it."""
    return _stood_off(_grown(_hero_back(metal, y), (0.0, y, 0.12), HERO_SCALE), y, HERO_STANDOFF, "Hero")


def _hero_back(metal, y):
    """A metal's Strength hero piece at its drawn size."""
    if metal == "Copper":  # Gilded Path pilgrim: the bedroll is the hero, seven pilgrim badges on its strap, a tin road bell at its corner
        return roll("Bedroll", "Cloth#A8885C", y, 0.36, metal="Brass") + back_bell("RoadBell", (0.44, y + 0.2, 0.42), "Iron#9A9890", "Brass", 0.75) + \
            [p for i, x in enumerate((-0.33, -0.22, -0.11, 0.0, 0.11, 0.22, 0.33)) for p in token(f"Badge{i}", "Brass" if i % 2 else CU, "disc", (x, y + 0.27, 0.36), (0, 1, 0))]
    if metal == "Iron":  # Orchard levy: blanket roll and cooking pot
        pot = forge.place(forge.lathe("Pot", FE, [(0, -1), (0.8, -0.95), (1, -0.5), (1, 0.4), (1.1, 0.5), (0.9, 0.55), (0.88, 0.45), (0, 0.4)], 12), at=(-0.06, y + 0.16, 0.0), rot=(90, 0, 0), scale=(0.14, 0.15, 0.2))
        lid = forge.place(forge.lathe("PotLid", FE_RIVET, [(0, 0.3), (0.9, 0.2), (0.95, 0.12), (0, 0.15)], 12), at=(-0.06, y + 0.24, 0.0), rot=(90, 0, 0), scale=(0.14, 0.15, 0.2))
        return roll("Blanket", "Cloth#6A5E4E", y, 0.36, metal=FE) + [pot, lid, kit.conduit("PotHandle", [(-0.2, y + 0.3, 0.06), (-0.06, y + 0.34, 0.22), (0.08, y + 0.3, 0.06)], radius=0.014, family=FE)]
    if metal == "Steel":  # Auramvale knight: an open victory wreath tied at the bottom, hung from the half cloak's shoulder
        parts, cz = [], 0.1
        for side in (-1, 1):
            for i in range(6):  # each branch climbs from the tie at the bottom and stops short of the top: the wreath is open
                a = math.radians(190 + 26 * i) if side < 0 else math.radians(170 - 26 * i)
                a1 = a + math.radians(-22 if side < 0 else 22)
                c0 = (math.sin(a) * 0.22, y + 0.03, cz + math.cos(a) * 0.3)
                c1 = (math.sin(a1) * 0.25, y + 0.04, cz + math.cos(a1) * 0.34)
                parts.append(leaf(f"Laurel{side + 1}{i}", STG, c0, c1, 0.07, side=(math.sin(a), 0, math.cos(a))))
            parts.append(forge.place(forge.arc(f"LaurelStem{side + 1}", STG, 0.27, 180 + side * 8, 180 + side * 150, [(-0.014, -0.014), (0.014, -0.014), (0.014, 0.014), (-0.014, 0.014)], 10),
                                     at=(0, y + 0.02, cz), rot=(-90, 0, 0), scale=(0.8, 1, 1.1)))
        parts += [kit.block("LaurelTie", ST_CLOTH, (-0.06, y + 0.05, cz - 0.3), (0.06, y + 0.05, cz - 0.3), (0.045, 0.02), side=(0, 0, 1), c=0.3)]
        parts += [kit.block(f"LaurelRibbon{s_}", ST_CLOTH, (s_ * 0.03, y + 0.05, cz - 0.32), (s_ * 0.12, y + 0.06, cz - 0.62), (0.05, 0.008), (0.04, 0.006), side=(1, 0, 0), c=0.1) for s_ in (-1, 1)]
        parts.append(kit.conduit("LaurelHang", [(0.0, y + 0.04, cz + 0.27), (0.2, y + 0.02, cz + 0.4), (0.34, y + 0.0, 0.44)], radius=0.012, family=STG))
        return _grown(parts, (0.0, y, cz), 1.15)  # the critic's sign-off asked for the wreath 15% larger
    if metal == "ColdIron":  # spirit warden: fur mantle hung with horseshoes, iron nails on cords
        parts = roll("FurMantle", FUR_GREY, y - 0.02, 0.44, 0.46, (0.12, 0.15))
        parts += [horseshoe(f"Horseshoe{i}", (x, y + 0.3, 0.2), CI) for i, x in enumerate((-0.26, 0.0, 0.26))]
        parts += [kit.conduit(f"HorseshoeCord{i}", [(x, y + 0.28, 0.38), (x, y + 0.3, 0.3)], radius=0.01, family=STRAPS) for i, x in enumerate((-0.26, 0.0, 0.26))]
        for i, x in enumerate((-0.13, 0.13)):
            parts += [kit.conduit(f"NailCord{i}", [(x, y + 0.28, 0.36), (x, y + 0.14, 0.08)], radius=0.009, family=STRAPS),
                      kit.block(f"Nail{i}", CI, (x, y + 0.14, 0.1), (x, y + 0.13, -0.16), (0.03, 0.03), (0.008, 0.008), side=(1, 0, 0), c=0.2)]
        return parts
    if metal == "CrimsonSteel":  # house guard of Vessina: a hanging house banner, a round wax seal, and a wineskin
        parts = [kit.block("BannerPole", CR, (-0.26, y + 0.06, 0.44), (0.18, y + 0.06, 0.44), (0.022, 0.022), side=(0, 0, 1), c=0.4),
                 kit.block("Banner", CR_CLOTH, (-0.04, y + 0.04, 0.43), (-0.04, y + 0.045, -0.3), (0.17, 0.012), (0.15, 0.01), side=(1, 0, 0), c=0.1)]
        parts += [kit.block(f"BannerTail{s_}", CR_CLOTH, (-0.04 + s_ * 0.08, y + 0.045, -0.3), (-0.04 + s_ * 0.1, y + 0.05, -0.52), (0.07, 0.01), (0.012, 0.006), side=(1, 0, 0), c=0.1) for s_ in (-1, 1)]
        parts += [kit.block(f"BannerHem{i}", CR, (-0.21, y + 0.06, z), (0.13, y + 0.06, z), (0.016, 0.008), side=(0, 0, 1), c=0.1) for i, z in enumerate((0.36, -0.24))]
        parts += [_stretch(dome("BannerSeal", "CrimsonSteel#8A1A1E", (0, 0, 0), 0.11, "back", 0.05, 12), at=(-0.04, y + 0.06, 0.06), scale=(0.75, 1, 1)),
                  _stretch(dome("BannerSealPress", CR, (0, 0, 0), 0.05, "back", 0.03, 10), at=(-0.04, y + 0.1, 0.06), scale=(0.75, 1, 1)),
                  drip("BannerDrop", CR, (-0.04, y + 0.07, 0.26), 0.12, 0.06, (0, 1, 0))]
        return parts + [_stretch(dome("Wineskin", CR_LEATHER, (0, 0, 0), 0.18, "back", 0.1, 10), at=(0.34, y + 0.02, -0.24), scale=(0.62, 1, 1)),
                        kit.block("WineskinNeck", CR, (0.34, y + 0.06, -0.08), (0.34, y + 0.06, 0.0), (0.024, 0.03), side=(1, 0, 0), c=0.3)]
    if metal == "Mithral":  # elven warden: a leaf cloak of five great leaves with sprigs
        parts = []
        for i, deg in enumerate((-50, -25, 0, 25, 50)):
            a = math.radians(deg)
            base = (math.sin(a) * 0.04, y + 0.03 + 0.012 * abs(i - 2), 0.4)
            tip = (math.sin(a) * 0.4, y + 0.05 + 0.012 * abs(i - 2), 0.4 - math.cos(a) * (0.95 - 0.12 * abs(i - 2)))
            parts.append(leaf(f"CloakLeaf{i}", "Cloth#7A9A6A" if i % 2 else "Cloth#A8C0A0", base, tip, 0.17, side=(math.cos(a), 0, math.sin(a))))
        return parts + [kit.conduit("CloakStem", [(-0.2, y + 0.06, 0.42), (0.2, y + 0.06, 0.42)], radius=0.02, family=MI_WIRE)]
    if metal == "Adamantine":  # Astorre mason: name plates and an upright ancestor tablet crowned by a brass guild medallion
        parts = [ground(f"NamePlate{i}", (x, y, 0.26 - 0.26 * i), (x, y + 0.07, 0.26 - 0.26 * i), (0.14, 0.11), 0.82, side=(1, 0, 0)) for i, x in enumerate((-0.12, 0.02, -0.08))]
        parts += [kit.block(f"NameCut{i}", ADK, (x - 0.08, y + 0.075, 0.26 - 0.26 * i), (x + 0.08, y + 0.075, 0.26 - 0.26 * i), (0.016, 0.006), side=(0, 0, 1), c=0.1) for i, x in enumerate((-0.12, 0.02, -0.08))]
        parts += [ground("AncestorTablet", (0.3, y, -0.02), (0.3, y + 0.08, -0.02), (0.13, 0.26), 0.82, side=(1, 0, 0), family=AD)]
        parts += [kit.block(f"TabletName{i}", ADK, (0.22, y + 0.085, z), (0.38, y + 0.085, z), (0.014, 0.006), side=(0, 0, 1), c=0.1) for i, z in enumerate((0.12, 0.04, -0.04, -0.12))]
        parts += [kit.block(f"TabletMark{i}", ADK, (0.3 + dx, y + 0.085, -0.17), (0.3 - dx, y + 0.085, -0.25), (0.012, 0.006), side=(1, 0, 0), c=0.1) for i, dx in enumerate((-0.05, 0.05))]  # the mason's mark, a cross
        return parts + [_stretch(dome("GuildMedallion", "Brass", (0, 0, 0), 0.09, "back", 0.04, 12), at=(0.3, y + 0.06, 0.3), scale=(0.9, 1, 1))]
    if metal == "Silver":  # night watch: moon-phase dial and three hour bells on an iron bracket at the shoulder
        return [_stretch(dome("MoonDial", NIELLO, (0, 0, 0), 0.28, "back", 0.04, 16), at=(-0.12, y + 0.02, 0.16), scale=(0.75, 1, 1)),
                _stretch(dome("MoonDialRim", AG, (0, 0, 0), 0.3, "back", 0.02, 16), at=(-0.12, y + 0.012, 0.16), scale=(0.75, 1, 1)),
                kit.crescent("MoonDialMoon", MOON, (-0.12, y + 0.07, 0.16), radius=0.16, width=0.07, depth=0.03, span=112)] + [kit.block("HourBracket", "Iron#3A3634", (0.12, y + 0.06, 0.44), (0.46, y + 0.06, 0.44), (0.024, 0.024), side=(0, 0, 1), c=0.3)] + \
            [p for i, x in enumerate((0.2, 0.31, 0.42)) for p in back_bell(f"HourBell{i}", (x, y + 0.02, 0.3 - 0.04 * i), AG, NIELLO, 0.55 + 0.08 * i)]
    if metal == "Gold":  # Sunwarden: a pierced gold sun disc with a red-gold enamel heart, prayer strips below, rays behind (no glow)
        return [_stretch(dome("SunDisc", AU, (0, 0, 0), 0.21, "back", 0.06, 16), at=(0, y + 0.04, 0.17), scale=(0.9, 1, 1)),
                _stretch(dome("SunDiscEnamel", "CrimsonSteel#B0482A", (0, 0, 0), 0.09, "back", 0.04, 12), at=(0, y + 0.08, 0.17), scale=(0.9, 1, 1))] + \
            [_stretch(dome(f"SunDiscPierce{i}", "Steel#14161C", (0, 0, 0), 0.025, "back", 0.01, 6), at=(math.sin(math.radians(a)) * 0.14, y + 0.085, 0.17 + math.cos(math.radians(a)) * 0.15), scale=(1, 1, 1))
             for i, a in enumerate(range(0, 360, 45))] + \
            [kit.block(f"SunPrayer{i}", AU_CLOTH, (x, y + 0.03, -0.04), (x, y + 0.035, -0.3), (0.035, 0.006), side=(1, 0, 0), c=0.1) for i, x in enumerate((-0.1, 0.0, 0.1))] + sunburst("EmberRay", AU, (0, y + 0.02, 0.12), 0.2, 0.42, 12, "back") + \
            [kit.block(f"EmberStrap{s}", AU_LEATHER, (s * 0.1, y + 0.01, 0.48), (s * 0.1, y + 0.01, -0.2), (0.03, 0.01), side=(1, 0, 0), c=0.1) for s in (-1, 1)]
    if metal == "Obsidian":  # glass desert caravan guard: two water skins
        parts = []
        for i, x in enumerate((-0.2, 0.2)):
            parts += [_stretch(dome(f"WaterSkin{i}", "Leather#C8A878", (0, 0, 0), 0.24, "back", 0.13, 10), at=(x, y + 0.02, 0.02 - 0.08 * i), scale=(0.55, 1, 1)),
                      kit.block(f"WaterNeck{i}", OB_FRAME, (x, y + 0.08, 0.24 - 0.08 * i), (x, y + 0.08, 0.32 - 0.08 * i), (0.026, 0.032), side=(1, 0, 0), c=0.3),
                      kit.conduit(f"WaterCord{i}", [(x - 0.1, y + 0.02, 0.48), (x, y + 0.08, 0.32 - 0.08 * i)], radius=0.012, family=OB_CORD)]
        sand = "Cloth#D8C49A"  # the sun scarf, knotted over the skins' cords
        return parts + [kit.block("SunScarf", sand, (-0.4, y + 0.06, 0.4), (0.4, y + 0.06, 0.4), (0.07, 0.03), side=(0, 0, 1), c=0.4),
                        kit.block("SunScarfTail", sand, (0.3, y + 0.08, 0.38), (0.36, y + 0.1, -0.1), (0.07, 0.01), (0.05, 0.008), side=(1, 0, 0), c=0.1)]
    # Platinum, keeper of relics: a reliquary casket under lattice
    parts = box("Reliquary", PT_LINING, PT, y, (0.0, 0.12), (0.22, 0.13, 0.22))
    for i, (a, b) in enumerate((((-0.2, -0.08), (0.0, 0.32)), ((0.0, 0.32), (0.2, -0.08)), ((-0.2, 0.32), (0.0, -0.08)), ((0.0, -0.08), (0.2, 0.32)))):
        parts.append(strip(f"ReliquaryLattice{i}", PT, [(a[0], y + 0.27, a[1]), (b[0], y + 0.27, b[1])], (0, 1, 0), 0.03, 0.016))
    return parts + kit.rivets("ReliquaryStone", GEM, [(0, y + 0.28, 0.12)], 0.05, "back")


def travel_back(metal, g, y):
    """A metal's Dexterity travel piece, low on the back, grown to read at game distance."""
    return _stood_off(_grown(_travel_back(metal, g, y), (0.0, y, -0.2), TRAVEL_SCALE), y, TRAVEL_STANDOFF, "Travel")


def _travel_back(metal, g, y):
    """A metal's Dexterity travel piece at its drawn size."""
    if metal == "Copper":  # courier's map case
        return tube("MapCase", g["leather"], "Brass", y, (-0.34, -0.36), (0.3, 0.12))
    if metal == "Gold":  # herald's scroll case, a hand bell at the hip
        return tube("ScrollCase", "Leather#3A2A1E", AU, y, (-0.34, -0.36), (0.3, 0.12)) + back_bell("HeraldBell", (0.4, y - 0.02, -0.4), AU, "Leather#3A2A1E", 0.7)
    if metal == "Platinum":  # envoy's sealed dispatch box
        return box("Dispatch", PT_LEATHER, PT, y, (-0.06, -0.22), (0.17, 0.08, 0.13)) + kit.rivets("DispatchSeal", "CrimsonSteel#8A1A1E", [(-0.06, y + 0.17, -0.22)], 0.045, "back")
    if metal == "Silver":  # the iron-bound watch log on a short chain
        return watch_log("WatchLog", (-0.1, y, -0.24), AG_LEATHER, "Iron#3A3634")
    if metal in TRAVEL:
        return TRAVEL[metal](g, y)
    if g["back"] == "rope":
        return back_rope(y)
    if g["back"] == "hook":
        return back_rope(y, hook=g["trim"])
    return satchel(y, g["leather"], g["trim"])


def _game_bag(g, y):
    """Iron's levy forager: a netted game bag with a pheasant feather tucked under the flap."""
    x, z = -0.06, -0.22
    parts = [_stretch(dome("GameBag", g["leather"], (0, 0, 0), 0.24, "back", 0.12, 10), at=(x, y + 0.01, z), scale=(0.9, 1, 0.8)),
             kit.block("GameBagFlap", g["leather"], (x, y + 0.11, z + 0.2), (x, y + 0.13, z + 0.02), (0.18, 0.02), (0.15, 0.016), side=(1, 0, 0), c=0.2)]
    for i, (a, b) in enumerate((((-0.18, 0.0), (0.06, -0.36)), ((0.06, 0.0), (-0.18, -0.36)), ((-0.06, 0.04), (0.18, -0.3)), ((0.18, 0.02), (-0.06, -0.38)))):
        parts.append(strip(f"GameBagNet{i}", "Cloth#B8A07C", [(x + a[0], y + 0.13, z + a[1]), (x + b[0], y + 0.13, z + b[1])], (0, 1, 0), 0.02, 0.01))
    return parts + [leaf("GameBagFeather", "Cloth#8A5A3A", (x + 0.1, y + 0.14, z + 0.1), (x + 0.3, y + 0.15, z + 0.46), 0.05)] + kit.rivets("GameBagStud", FE, [(x, y + 0.15, z + 0.04)], 0.04, "back")


def _counting_cord(g, y):
    """Cold Iron's warden: a knotted counting cord swagged across the back, hung with salt and iron vials."""
    cord = [(-0.36, y + 0.04, 0.0), (-0.18, y + 0.06, -0.14), (0.0, y + 0.07, -0.18), (0.18, y + 0.06, -0.14), (0.36, y + 0.04, 0.0)]
    parts = [kit.conduit("CountingCord", cord, radius=0.02, family=STRAPS)]
    parts += [_stretch(dome(f"CountKnot{i}", STRAPS, (0, 0, 0), 0.035, "back", 0.03, 6), at=p, scale=(1, 1, 1)) for i, p in enumerate(cord[1:4])]
    for i, (px, py, pz) in enumerate(cord[:5]):
        salt = i % 2 == 0
        parts += bottle(f"{'Salt' if salt else 'IronVial'}{i}", (px, py + 0.04, pz - 0.2), 0.14, CI if salt else STRAPS)
        if salt:
            parts.append(_round(forge.lathe(f"SaltFill{i}", "Cloth#F0F0EA", [(0, -0.9), (0.85, -0.8), (0.95, 0.1), (0, 0.1)], 8), (px, py + 0.04, pz - 0.2), 0.14))
    return parts


def _moss_mantle(g, y):
    """Mithral's warden: a mantle of moss across the back with a seed pouch hung below it."""
    parts = roll("MossMantle", "Cloth#5A7A4A", y, -0.04, 0.38, (0.1, 0.1))
    parts += [leaf(f"MossTuft{i}", "Cloth#7A9A5A" if i % 2 else "Cloth#4A6A3A", (x, y + 0.18, -0.04), (x + 0.04 * (i - 3), y + 0.2, -0.26), 0.06) for i, x in enumerate((-0.3, -0.2, -0.1, 0.0, 0.1, 0.2, 0.3))]
    return parts + [_stretch(dome("SeedPouch", MI_LEATHER, (0, 0, 0), 0.14, "back", 0.1, 10), at=(0.18, y + 0.04, -0.36), scale=(0.8, 1, 1)),
                    kit.block("SeedPouchTie", MI_WIRE, (0.18, y + 0.08, -0.22), (0.18, y + 0.08, -0.17), (0.04, 0.03), side=(1, 0, 0), c=0.3),
                    leaf("SeedSprig", "Cloth#A8C0A0", (0.18, y + 0.1, -0.2), (0.26, y + 0.12, 0.02), 0.05)]


def _sample_satchel(g, y):
    """Adamantine's prospector: a boxy sample satchel with ore samples showing, and a plumb line hung beside it."""
    parts = box("SampleSatchel", AD_LEATHER, ADK, y, (-0.08, -0.24), (0.2, 0.1, 0.14), lid=False)
    parts += [ground(f"Sample{i}", (x, y + 0.1, -0.1), (x, y + 0.1, -0.02 + 0.03 * i), (0.05, 0.05), 0.6, side=(1, 0, 0)) for i, x in enumerate((-0.2, -0.08, 0.04))]
    bob = forge.place(forge.lathe("PlumbBob", ADK, [(0, -1), (0.6, 0.2), (0.7, 0.6), (0.3, 1.0), (0, 1.0)], 8), at=(0.28, y + 0.08, -0.46), scale=(0.07, 0.07, 0.11))
    return parts + [kit.conduit("PlumbLine", [(0.22, y + 0.12, -0.08), (0.28, y + 0.08, -0.36)], radius=0.008, family="Cloth#B8A07C"), bob]


def _shard_pouch(g, y):
    """Obsidian's knapper: a pouch of raw glass shards with sand goggles slung over it."""
    parts = satchel(y, "Leather#C8A878", OB_FRAME)
    parts += [kit.block(f"RawShard{i}", "Obsidian", (x, y + 0.08, -0.04), (x + 0.03 * (i - 1), y + 0.08, 0.16 + 0.05 * (i % 2)), (0.04, 0.02), (0.006, 0.004), side=(1, 0, 0), c=0.2)
              for i, x in enumerate((-0.22, -0.1, 0.02))]
    for i, x in enumerate((-0.19, 0.0)):
        parts += [forge.place(forge.lathe(f"Goggle{i}", OB_FRAME, [(0.6, 0), (1, 0), (1, 0.6), (0.6, 0.6)], 10), at=(x, y + 0.16, -0.16), rot=(-90, 0, 0), scale=(0.08, 0.08, 0.08)),
                  forge.place(forge.lathe(f"GoggleGlass{i}", GEM, [(0, 0.1), (0.62, 0.1), (0.62, 0.3), (0, 0.3)], 10), at=(x, y + 0.16, -0.16), rot=(-90, 0, 0), scale=(0.08, 0.08, 0.08))]
    return parts + [kit.conduit("GoggleStrap", [(-0.3, y + 0.15, -0.12), (-0.1, y + 0.2, -0.14), (0.1, y + 0.15, -0.12)], radius=0.012, family=OB_CORD)]


def _invitation_satchel(g, y):
    """Crimson's house runner: the satchel with a sealed invitation tucked under its flap."""
    x, z = -0.1, -0.2
    return satchel(y, g["leather"], g["trim"]) + [
        kit.block("Invitation", "Cloth#EDE2C8", (x + 0.06, y + 0.143, z + 0.02), (x + 0.07, y + 0.143, z + 0.3), (0.11, 0.006), side=(1, 0, 0), c=0.05),
        _stretch(dome("InvitationSeal", "CrimsonSteel#8A1A1E", (0, 0, 0), 0.04, "back", 0.025, 8), at=(x + 0.07, y + 0.15, z + 0.24), scale=(1, 1, 1))]


TRAVEL = {"CrimsonSteel": _invitation_satchel, "Iron": _game_bag, "ColdIron": _counting_cord, "Mithral": _moss_mantle, "Adamantine": _sample_satchel, "Obsidian": _shard_pouch}  # the five metals that wore the same rope coil (design review v3)


STR_BACK = "hero"  # "hero" = the calling's piece (design review); "shield" = the slung shield of v2

def _lore(metal, g, side):
    """A metal's keepsakes at the belt, in its own motif: side -1 = the wearer's right hip, +1 = the left."""
    x = lambda v: side * v  # noqa: E731
    fam, trim = g["fam"], g["trim"]
    if metal == "Copper":
        return bell("Bell", (x(0.3), HIP, -0.68), CU) + hourglass((x(0.44), HIP, -0.7), "Brass")
    if metal == "Iron":
        return keyring((x(0.4), HIP, -0.52), FE) + seals("Oath", FE, (x(0.2) - 0.07, x(0.2) + 0.07))
    if metal == "Steel":
        return scroll((x(0.36), HIP, -0.62), STG) + seals("Oath", STG, (x(0.14) - 0.07, x(0.14) + 0.07), length=0.44)
    if metal == "ColdIron":
        return canteen("Flask", (x(0.36), HIP - 0.02, -0.78), CI_LEATHER, CI, 0.17) + bell("Bell", (x(0.16), HIP, -0.68), CI)
    if metal == "CrimsonSteel":
        return bottle("Vial", (x(0.4), HIP, -0.66), 0.15, CR) + charms("Drop", CR, (x(0.2) - 0.07, x(0.2) + 0.07), "drop")
    if metal == "Mithral":
        return charms("Leaf", MI, (x(0.4) - 0.07, x(0.4) + 0.07), "leaf") + canteen("Flask", (x(0.16), HIP - 0.02, -0.8), MI_LEATHER, MI_WIRE, 0.16)
    if metal == "Adamantine":
        return keyring((x(0.4), HIP, -0.52), ADK) + seals("Oath", ADK, (x(0.2) - 0.07, x(0.2) + 0.07), length=0.44)
    if metal == "Silver":
        return charms("Moon", MOON, (x(0.42) - 0.07, x(0.42) + 0.07)) + scroll((x(0.18), HIP, -0.62), AG)
    if metal == "Gold":
        return bell("Bell", (x(0.42), HIP, -0.7), AU) + seals("Oath", AU, (x(0.2) - 0.07, x(0.2) + 0.07), length=0.44)
    if metal == "Obsidian":
        return bottle("Vial", (x(0.42), HIP, -0.66), 0.14, OB_FRAME) + charms("Bead", "Obsidian", (x(0.18) - 0.07, x(0.18) + 0.07), "drop", cord=OB_CORD)
    return bottle("Scent", (x(0.42), HIP, -0.68), 0.14, PT) + charms("Lozenge", PT, (x(0.2) - 0.07, x(0.2) + 0.07), "lozenge")


def leg_wrap(cloth, family, shape):
    """A cloth binding below the knee with a keepsake of the metal tied in."""
    return [band("LegWrapA", cloth, 0.3, H + 0.024, 0.09), band("LegWrapB", cloth, 0.16, H + 0.022, 0.06)] + token("LegCharm", family, shape, (0.0, -(H + 0.05), 0.16))


def bandolier_kit(leather, family, shape, y):
    """A broad strap across the chest carrying three pouches and two tokens of the metal: no blades."""
    a, b = (-0.38, y, 0.44), (0.4, y, -0.36)
    at = lambda t, lift=0.0: (a[0] + (b[0] - a[0]) * t, y - 0.03, a[2] + (b[2] - a[2]) * t + lift)  # noqa: E731
    parts = [strap("Bandolier", leather, a, b, 0.14), strap("BandolierBack", leather, (-0.38, BACK + 0.02, 0.44), (0.4, BACK + 0.02, -0.36), 0.14)]
    for i, t in enumerate((0.22, 0.5, 0.78)):
        px, py, pz = at(t, 0.06)
        parts += [kit.block(f"Pocket{i}", leather, (px, py - 0.03, pz), (px + 0.02, py - 0.03, pz - 0.2), (0.075, 0.045), (0.07, 0.04), side=(1, 0, 0), c=0.25),
                  kit.block(f"PocketFlap{i}", leather, (px, py - 0.045, pz + 0.012), (px + 0.01, py - 0.05, pz - 0.1), (0.08, 0.045), (0.065, 0.04), side=(1, 0, 0), c=0.25)] + \
            kit.rivets(f"PocketStud{i}", family, [(px + 0.008, py - 0.096, pz - 0.07)], 0.036)
    for i, t in enumerate((0.36, 0.64)):
        parts += token(f"Keepsake{i}", family, shape, at(t, -0.06))
    return parts


def wargear(metal, cut, piece, parts):
    """The lore a metal's Strength ("Str") or Dexterity ("Dex") piece wears over its plates: honours, keepsakes
    and cloth, never weapons (the owner's ruling). `parts` are the plates, so the gear can clear them."""
    g = GEAR.get(metal)
    if not g:
        return []
    shape = _TOKEN.get(g["motif"], g["motif"])
    if cut == "Str":
        if piece == "Torso":
            front, back = _chest_front(parts), _back_face(parts)
            belt = belt_pouch("Pouch", (-0.4, HIP, -0.46), g["leather"], g["trim"]) + _lore(metal, g, 1) + (arm_copper() if metal == "Copper" else [])
            clear = min(_extent(parts, 1, -1, lambda p: abs(p.x) < 0.48 and -0.7 < p.z < -0.36, FRONT) - (FRONT - 0.05), 0.0)
            made = (hero_back(metal, back) if STR_BACK == "hero" else shield(metal, back + 0.03)) + baldric(g["leather"], g["trim"], shape, front, back, back=metal != "Steel") + [moved(obj, (0, clear, 0)) for obj in belt]
            if metal in ("Gold", "Platinum", "Silver", "Steel"):  # a chain of office
                made += [moved(obj, (0, min(front - (FRONT - 0.2), 0.0), 0)) for obj in prayer_beads("Collar", g["trim"], shape if shape in ("disc", "lozenge", "leaf", "drop", "key", "wedge") else "disc")]
            return made
        if piece == "Pauldron":
            return badge(parts, g["fam"], g["motif"], g["trim"] if g["trim"] != g["fam"] else None)
        if piece == "PauldronL":
            return half_cloak(parts, g["cloak"], g["trim"], knots=((60, 0.2), (110, -0.2), (160, 0.1)) if metal == "Obsidian" else None)
        if piece == "Helm":
            return favour(g["cloak"], g["trim"])
        return []
    if piece == "Torso":
        front, back = _chest_front(parts), _back_face(parts)
        made = bandolier_kit(g["leather"], g["trim"], shape, front) + scarf(g["cloak"], g["trim"]) + _lore(metal, g, 1)
        made += travel_back(metal, g, back)
        if metal == "Adamantine":
            made += kit_adamantine()
        return made
    if piece == "PauldronL":
        return half_cloak(parts, g["cloak"], g["trim"], low=-0.3)
    if piece == "Greave":
        return leg_wrap(g["cloak"], g["trim"], shape)
    if piece == "Bracer":
        return wrist_wrap(g["cloak"], g["trim"])
    return []


# The real cloth each set's chest piece wears (ClothData kinds): (kind, colour).
DRAPES = {
    "Copper": [],
    "Iron": [],
    "Steel": [("Tabard", "#2A3A5A")],
    "ColdIron": [],
    "CrimsonSteel": [],
    "Mithral": [],
    "Adamantine": [],
    "Silver": [],
    "Gold": [("Tabard", "#E8E0C8")],
    "Obsidian": [],
    "Platinum": [],
}
SETS = ["Copper", "Iron", "Steel", "ColdIron", "CrimsonSteel", "Mithral", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum"]  # = smithing metal names
PART_OF = {"Helm": "Head", "Torso": "UpperTorso", "Pauldron": "UpperArm", "Bracer": "LowerArm", "Glove": "Hand", "Greave": "LowerLeg", "Boot": "Foot"}
ITEMS, UNIT_OF = {}, {}
for _style in SETS:
    for _piece, _part in PART_OF.items():
        _builder = globals().get(f"{_style.lower()}_{_piece.lower()}")
        if _builder and _piece == "Helm":
            _spec = SHELLS.get(_style, {})  # deferred call: armour_kit may still be loading
            _builder = (lambda b=_builder, sp=_spec: kit.squared(b, sp.get("square", 3.0), sp.get("taper", 1.0), sp.get("width", 1.0))())
        if _builder:
            _plain = _builder
            _builder = (lambda b=_plain, m=_style, pc=_piece: (lambda made: made + wargear(m, "Str", pc, made))(b()))
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
            if _piece == "Pauldron" and _style in GEAR:  # the left shoulder wears the half cloak instead of the motif plate
                ITEMS[_style + "PauldronL"] = (lambda b=_plain, m=_style: (lambda made: made + wargear(m, "Str", "PauldronL", made))(b()))
                UNIT_OF[_style + "PauldronL"] = _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
_VISORS = {"Iron": (-0.1, 24), "ColdIron": (0.3, -78)}
_VISORS.update({_metal: (brow_of(_metal), -78) for _metal in ("Steel", "CrimsonSteel", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum")})
HINGES = {}
for _style, (_pivot, _open) in _VISORS.items():
    for _helm in (_style + "Helm",):
        HINGES[_helm] = {"piece": "Visor", "pivot": (0, 0, _pivot), "axis": "X", "open": _open}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = [name for name in ITEMS if name.endswith("PauldronL")]
MIRRORED = [name for name in ITEMS if name.endswith(("Bracer", "Glove", "Greave")) or (name.endswith("Pauldron") and name + "L" not in ITEMS)]
