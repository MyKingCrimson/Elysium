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


def jerkin(family):
    return shell("Jerkin", family, [(0.5, -0.5), (H, -0.3), (H + 0.006, 0.3), (0.49, 0.42), (0.34, 0.5)])


def robe(cloth, binding):
    """The Arcane cut's body: a robe in the metal's cloth tint, its front edges bound in the metal."""
    parts = [shell("Robe", cloth, [(0.5, -0.5), (H, -0.3), (H + 0.008, 0.3), (0.49, 0.42), (0.34, 0.5)])]
    for s in (-1, 1):
        parts.append(kit.block(f"Binding{s}", binding, (s * 0.05, FRONT - 0.01, 0.46), (s * 0.1, FRONT - 0.01, -0.5), (0.02, 0.012), side=(1, 0, 0), c=0.3))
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


GIRDLE = [(-0.78, 0.1, 0.02, 0.04), (-0.72, 0.24, 0.025, 0.07), (-0.62, 0.36, 0.03, 0.1), (-0.48, 0.43, 0.03, 0.12), (-0.34, 0.45, 0.03, 0.1), (-0.22, 0.42, 0.02, 0.05)]


def copper_torso(cut="Str"):
    """Strength: a great breast disc and a back disc held by four straps over a jerkin, a beaten
    girdle bowl, hip discs. Dexterity: one breast disc on the jerkin. Arcane: a small disc as the
    frame of the focus, on a robe bound in copper studs."""
    if cut == "Arc":
        parts = robe(CU_CLOTH, "Brass") + beaten_disc("Pectoral", CU, (0, FRONT - 0.006, 0.2), 0.17, "front", 0.04, spiral=False, studs=8, stretch=TORSO_ROUND, core="focus")
        parts += [strap(f"Cord{s}", STRAPS, (s * 0.07, FRONT - 0.004, 0.32), (s * 0.3, FRONT, 0.5), 0.035) for s in (-1, 1)]
        parts += kit.rivets("BindingStud", CU, [(s * (0.05 + 0.05 * (0.46 - z) / 0.96), FRONT - 0.026, z) for s in (-1, 1) for z in (0.02, -0.12, -0.26)], 0.02)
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
    """A beaten disc strapped to the shoulder. Dexterity: one, a third larger, the other arm a leather cap."""
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [lame("Mantle", CU_CLOTH, 0.64, 0.2, 0.44, H + 0.05), band("MantleRoll", "Brass", 0.22, H + 0.045, 0.03)]
    big = cut == "Dex"
    return [lame("Pad", LEATHER, 0.64, 0.2, 0.42, H + 0.03), band("Strap", STRAPS, 0.05, H, 0.08)] + \
        beaten_disc("Disc", CU, (H + 0.1, 0, 0.32), 0.5 if big else 0.43, "out", 0.12 if big else 0.1, studs=8, stretch=ARM_ROUND)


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
        parts = robe(FE_CLOTH, FE) + [lame("Collar", FE, 0.48, 0.34, 0.47, H + 0.03)] + square_rivets("CollarR", [(x, -(H + 0.03), 0.39) for x in (-0.36, -0.12, 0.12, 0.36)])
        parts += crossed("Cross", (0, FRONT - 0.004, 0.14), 0.15, 0.12, width=0.03) + focus((0, FRONT - 0.03, 0.14), 0.05)
        return parts + [band("Sash", FE_LEATHER, -0.38, H + 0.012, 0.09), lame("SashHoop", FE, -0.34, -0.42, H + 0.02, H + 0.022)]
    parts = [jerkin(FE_LEATHER)]
    if cut == "Dex":
        parts += hoops("Hoop", (0.32, 0.19, 0.06), 0.16, H + 0.012) + crossed("Cross", (0, FRONT - 0.016, 0.17), 0.2, 0.16)
        parts += kit.buckle_belt("Belt", STRAPS, FE) + kit.pouch("Pouch", FE_LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + socket("Gem", FE, (0, FRONT - 0.04, 0.17), 0.028)
    parts += hoops("Hoop", (0.4, 0.26, 0.12, -0.02, -0.16, -0.3), 0.17, H + 0.012) + crossed("Cross", (0, FRONT - 0.03, 0.2), 0.22, 0.2, width=0.045) + crossed("BackCross", (0, BACK + 0.03, 0.2), 0.22, 0.2, 1, 0.045)
    parts += kit.buckle_belt("Belt", STRAPS, FE, z=-0.44, r=H + 0.05)
    return parts + socket("Gem", FE, (0, FRONT - 0.06, 0.2), 0.034)


def iron_pauldron(cut="Str"):
    """Hooped shoulders: overlapping hoops stepping down the arm."""
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [lame("Mantle", FE_CLOTH, 0.64, 0.2, 0.44, H + 0.05), band("MantleHoop", FE, 0.22, H + 0.045, 0.06)]
    reach, tops = (0.13, (0.52, 0.36, 0.2)) if cut == "Dex" else (0.09, (0.5, 0.36, 0.22, 0.08))
    parts = [shell("Top", FE, [(0.2, 0.66), (0.44, 0.63), (H + reach - 0.02, 0.54), (H + reach, 0.46), (H + reach - 0.03, 0.44)])]
    for i, z in enumerate(tops):
        r = H + reach - 0.01 * i
        parts.append(lame(f"Hoop{i}", FE, z, z - 0.18, r, r + 0.012))
        parts += square_rivets(f"Hoop{i}R", [(r + 0.012, y, z - 0.09) for y in (-0.3, 0.0, 0.3)], "out", 0.022)
    return parts


def iron_bracer(cut="Str"):
    wrap = [shell("Wrap", FE_LEATHER, [(H - 0.03, -0.42), (H - 0.01, 0.0), (H, 0.3)])]
    if cut == "Arc":
        return wrap + [band(f"Hoop{i}", FE, z, H + 0.008, 0.1) for i, z in enumerate((0.18, -0.06, -0.3))]
    return wrap + splints("Splint", 0.28, -0.4, H + 0.004, ("front", "out", "back", "in") if cut == "Str" else ("out", "back")) + [lame("Wrist", FE, -0.3, -0.42, H + 0.012, H + 0.016)]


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
        parts = robe(ST_CLOTH, STG) + [shell("Collar", ST, [(0.36, 0.5), (0.5, 0.46), (H + 0.04, 0.36), (H + 0.03, 0.3), (H + 0.01, 0.28)]),
                                      kit.rope("CollarRope", STG, [(-0.5, FRONT - 0.012, 0.29), (0.5, FRONT - 0.012, 0.29)]),
                                      rib("CollarKeel", ST, [(0, FRONT - 0.014, 0.3), (0, FRONT - 0.02, 0.46)]),
                                      kit.curved_plate("Pectoral", ST, PECTORAL, KEEL, n=8), medial("PectoralKeel", PECTORAL, 0.0, 0.16), roped("PectoralRope", PECTORAL, 0.35, 0.9, 0.006)]
        parts += focus(kit.plate_point(PECTORAL, 0, 0.22, KEEL, lift=-0.002), 0.045)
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
        z, r = -0.24 - i * 0.1, H + 0.03 + i * 0.03
        parts.append(lame(f"Fauld{i}", ST, z, z - 0.14, r, r + 0.03))
        parts += kit.rivets(f"Slide{i}", STG, [(s * 0.42, -(r + 0.024), z - 0.07) for s in (-1, 1)], 0.022)
    parts.append(kit.rope("HemRope", STG, [(-0.56, -(H + 0.13), -0.58), (0.56, -(H + 0.13), -0.58)]))
    return parts + socket("Gem", STG, kit.plate_point(BREAST, 0, 0.32, KEEL, lift=0.004), 0.03)


def steel_pauldron(cut="Str"):
    if cut == "DexOff":
        return [band("Strap", STRAPS, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [lame("Mantle", ST_CLOTH, 0.64, 0.2, 0.44, H + 0.05), band("MantleEdge", STG, 0.22, H + 0.045, 0.026)]
    ridge = lambda reach: rib("Keel", ST, [(H + reach - 0.03, 0, 0.58), (H + reach + 0.03, 0, 0.42), (H + reach + 0.025, 0, 0.28)], out=(1, 0, 0))
    if cut == "Dex":
        return kit.pauldron("P", ST, STG, layers=2, reach=0.15, drop=0.19) + [ridge(0.15), wall("NeckGuard", ST, 215, 325, 0.56, 0.76, 0.37, 6, flare=[0.5, 0.9, 1, 1, 1, 0.9, 0.5])]
    besagew = [dome("Besagew", ST, (0.3, -(H + 0.1), 0.2), 0.13, "front", 0.04, 12), dome("BesagewBoss", STG, (0.3, -(H + 0.14), 0.2), 0.04, "front", 0.02, 8)]
    return besagew + kit.pauldron("P", ST, STG, layers=3, reach=0.11) + [ridge(0.11), wall("NeckGuard", ST, 205, 335, 0.56, 0.82, 0.37, 8, flare=[0.5, 0.85, 1, 1, 1, 1, 1, 0.85, 0.5]), wall("NeckGuardEdge", STG, 215, 325, 0.79, 0.83, 0.38, 6)]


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
        parts = robe(CI_CLOTH, "Silver") + [kit.curved_plate("Pectoral", CI, CI_PECTORAL, FACETS, n=3)] + chevron("PectoralCut", kit.plate_point(CI_PECTORAL, 0, 0.24, FACETS, lift=0.002), 0.11, 0.07)
        parts += focus(kit.plate_point(CI_PECTORAL, 0, 0.14, FACETS, lift=0.0), 0.04) + staple("Clasp", (0, FRONT - 0.012, 0.4), 0.12)
        return parts + kit.buckle_belt("Sash", CI_CLOTH, "Silver", height=0.1) + staple("SashStaple", (0.3, FRONT - 0.02, -0.38), 0.05)
    if cut == "Dex":
        parts = [jerkin(CI_LEATHER)] + cut_slab("Slab", HALF_SLAB, (0.2, 0.3), (0.1,)) + [band("Strap", DARK, 0.14, H + 0.004, 0.05), band("Strap2", DARK, 0.34, H + 0.004, 0.05)]
        parts += kit.buckle_belt("Belt", DARK, "Silver") + kit.pouch("Pouch", CI_LEATHER, (-0.3, FRONT - 0.04, -0.3))
        return parts + socket("Gem", "Silver", kit.plate_point(HALF_SLAB, 0, 0.39, FACETS, lift=0.004), 0.024)
    parts = [shell("Cuirass", CI, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])] + cut_slab("Slab", SLAB, (0.12, 0.22, 0.32), (-0.02, -0.14, -0.26))
    parts += kit.buckle_belt("Belt", DARK, "Silver", z=-0.4, r=H + 0.03) + kit.tassets("Tasset", CI, "Silver", rows=2)
    parts += staple("BackStaple", (0, BACK + 0.012, 0.3), 0.08, (0, 1, 0)) + staple("BackStaple2", (0, BACK + 0.012, 0.0), 0.08, (0, 1, 0))
    return parts + socket("Gem", "Silver", kit.plate_point(SLAB, 0, 0.41, FACETS, lift=0.004), 0.028)


def coldiron_pauldron(cut="Str"):
    """A shoulder of two thick flat slabs, the lower wedged under the upper."""
    if cut == "DexOff":
        return [band("Strap", DARK, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [lame("Mantle", CI_CLOTH, 0.64, 0.2, 0.44, H + 0.05), band("MantleEdge", "Silver", 0.22, H + 0.045, 0.026)]
    reach = 0.15 if cut == "Dex" else 0.11
    parts = [shell("Upper", CI, [(0.22, 0.68), (H + reach - 0.04, 0.62), (H + reach, 0.56), (H + reach, 0.3), (H + reach - 0.04, 0.27)]),
             shell("Lower", CI, [(H + reach - 0.06, 0.32), (H + reach - 0.03, 0.3), (H + reach - 0.03, 0.04), (H + reach - 0.07, 0.01)])]
    parts += chevron("Cut", (H + reach + 0.002, 0, 0.36), 0.22, 0.12, (1, 0, 0)) + staple("Staple", (H + reach - 0.01, 0, 0.29), 0.1, (1, 0, 0))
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
# Elden Ring kin: the Bloodhound knights and Mohg's cult. Deep red fluted plate edged with small
# thorns, blood channels that glow (the gem) down the breast, a fluted visor, thorned layered
# pauldrons; a black-red cape and tabard as real cloth.
CR = "CrimsonSteel#C8484C"
CRD = "Iron#3A2A2C"


def thorns(prefix, family, points, length=0.06, facing=(0, -1, 0)):
    return [forge.sweep(f"{prefix}{i}", family, kit.chamf(0.4), [p, (p[0] + facing[0] * length, p[1] + facing[1] * length, p[2] + facing[2] * length + 0.02)], [(0.02, 0.02), (0.0, 0.0)], side=(1, 0, 0) if facing[0] == 0 else (0, 1, 0)) for i, p in enumerate(points)]


CR_TEETH = [0.14, 0.24, 0.12, 0.27, 0.17, 0.27, 0.12, 0.24, 0.14]


def crimsonsteel_helm():
    """A hound's muzzle that stops at the mouth: teeth of uneven length hang from its lower edge
    over a dark sunk plate; a narrow sight cut above, black iron trim."""
    b = brow_of("CrimsonSteel")
    face = [(-0.22, R + 0.25, F), (0.0, R + 0.12, F), (b, F, F)]
    parts = great_shell("CrimsonSteel", CR, CRD) + kit.face("Visor", CR + "@Visor", 62, face, 1.8, [(0.06, 0.105, -42, 42)])
    parts.append(kit.visor("Maw", CRD, 62, [(-0.5, F - 0.012, F - 0.02), (-0.2, F + 0.04, F - 0.02)], 1.8))
    for i, length in enumerate(CR_TEETH):
        ang = -44 + 11 * i
        x, y, z = kit.visor_point(62, face, ang, -0.22, 1.8, -0.012)
        t = math.radians(ang)
        parts.append(kit.block(f"Tooth{i}", CR + "@Visor", (x, y, z + 0.01), (x * 0.9, y * 0.9, z - length), (0.034, 0.02), (0.002, 0.004), side=(math.cos(t), math.sin(t), 0), c=0.3))
    return parts + [comb(CRD, "CrimsonSteel", 0.04)] + socket("Gem", CRD, (0, -(R + 0.045), b), 0.022)


def crimsonsteel_torso():
    parts = [shell("Breast", CR, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, x in enumerate((-0.24, -0.08, 0.08, 0.24)):  # fluting down the breast, blood glowing in the channels
        parts.append(rib(f"Flute{i}", CRD, [(x, FRONT - 0.01, 0.4), (x * 1.1, FRONT - 0.03, 0.0), (x * 0.9, FRONT - 0.01, -0.32)]))
        parts.append(forge.sweep(f"Channel{i}", GEM, [(-0.006, -0.004), (0.006, -0.004), (0.006, 0.004), (-0.006, 0.004)], [(x + 0.08, FRONT - 0.005, 0.36), (x * 1.1 + 0.08, FRONT - 0.02, 0.0), (x * 0.9 + 0.08, FRONT - 0.005, -0.28)], side=(1, 0, 0)))
    parts += kit.buckle_belt("Belt", "Leather#2A1E1E", CRD) + kit.tassets("Tasset", CR, CRD, rows=2, back=True)
    parts += thorns("Thorn", CRD, [(x, FRONT, 0.46) for x in (-0.36, -0.18, 0.18, 0.36)], 0.06, (0, -1, 0))
    return parts + socket("Gem", CRD, (0, FRONT - 0.05, 0.2), 0.05)


def crimsonsteel_pauldron():
    parts = kit.pauldron("P", CR, CRD, layers=2, reach=0.13, drop=0.2, top=0.68)
    parts.append(kit.block("Flange", CR, (0.24, -0.3, 0.68), (0.24, 0.3, 0.68), (0.012, 0.045), (0.012, 0.045), side=(1, 0, 0), c=0.35))
    return parts + thorns("Thorn", CRD, [(H + 0.1, -0.2 + i * 0.1, 0.56) for i in range(5)], 0.08, (1, 0, 0))


def crimsonsteel_bracer():
    return vambrace(CR) + [band("Edge", CRD, 0.28, H, 0.03)] + thorns("Thorn", CRD, [(H + 0.01, 0, z) for z in (-0.2, 0.0)], 0.06, (1, 0, 0))


def crimsonsteel_glove():
    return gauntlet(CR, cuff_top=1.0, flare=0.05) + thorns("Knuckle", CRD, [(-0.25 + i * 0.25, -(H + 0.02), -0.1) for i in range(3)], 0.05)


def crimsonsteel_greave():
    return shin(CR) + [dome("Poleyn", CR, (0, -H - 0.01, 0.5), 0.19, "front")] + thorns("Knee", CRD, [(0, -H - 0.12, 0.5)], 0.08)


def crimsonsteel_boot():
    return boot(CR, DARK, point=0.12)


# ---------- MITHRAL: the Leafguard of the elven ruins.
# Elden Ring kin: Malenia's and the Haligtree's slender plate. Pale blue-silver plate in swept
# leaves, a helm with leaves laid back from the temples and a leaf crest, leaf-scaled breast,
# swept leaf pauldrons; a pale sage cape and tabard as real cloth.
MI = "Silver#E0F0FF"
LEAF = [(-0.5, 0.0), (-0.3, 0.012), (0.0, 0.016), (0.3, 0.012), (0.5, 0.0), (0.3, -0.008), (0.0, -0.012), (-0.3, -0.008)]


def leaf(name, family, base, tip, width=0.16):
    """A long leaf blade from base to tip, widest a third of the way along."""
    mid = tuple(b + (t - b) * 0.35 for b, t in zip(base, tip))
    return forge.sweep(name, family, LEAF, [base, mid, tip], [(width * 0.6, 1), (width, 1.2), (0.0, 0.0)], side=(0, 0, 1) if abs(tip[2] - base[2]) < 0.6 * math.dist(base, tip) else (1, 0, 0))


def mithral_helm():
    """An open elven helm: a tall almond crown peaking a little to the rear, the face open between
    swept cheek guards and a leaf nasal, a pair of leaf wings swept back past the rear."""
    b = brow_of("Mithral")
    parts = great_shell("Mithral", MI, "Gold") + [
        wall("CheekL", MI, 24, 62, -0.47, 0.02, R + 0.012, 5, flare=[0.3, 0.62, 0.9, 1, 1, 1]),
        wall("CheekR", MI, 298, 336, -0.47, 0.02, R + 0.012, 5, flare=[1, 1, 1, 0.9, 0.62, 0.3]),
        kit.block("Nasal", MI, (0, -(R + 0.04), b), (0, -(R + 0.05), -0.22), (0.05, 0.012), (0.008, 0.008), side=(1, 0, 0), c=0.3), comb("Gold", "Mithral", 0.06)]
    for s in (-1, 1):
        parts.append(kit.block(f"RigidWing{s}", MI, (s * (R + 0.04), -0.08, 0.2), (s * (R + 0.045), R + 0.25, 0.36), (0.012, 0.13), (0.004, 0.012), side=(1, 0, 0), c=0.3))
        parts.append(kit.block(f"RigidWingLow{s}", "Gold", (s * (R + 0.052), -0.02, 0.1), (s * (R + 0.055), R + 0.14, 0.18), (0.01, 0.075), (0.004, 0.01), side=(1, 0, 0), c=0.3))
    return parts + socket("Gem", "Gold", (0, -(R + 0.05), b), 0.022)


def mithral_torso():
    parts = [shell("Breast", MI, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for r in range(3):  # leaf scales down the stomach
        for i in range(5):
            x = -0.32 + i * 0.16 + (r % 2) * 0.08
            if abs(x) > 0.38:
                continue
            parts.append(leaf(f"Scale{r}{i}", MI, (x, FRONT - 0.01 - r * 0.005, 0.02 - r * 0.12), (x, FRONT - 0.03 - r * 0.005, -0.12 - r * 0.12), 0.1))
    parts += [leaf(f"Vine{s}", "Gold", (s * 0.06, FRONT - 0.02, 0.4), (s * 0.4, FRONT - 0.02, 0.1), 0.06) for s in (-1, 1)]
    parts += kit.buckle_belt("Belt", DARK, "Gold") + kit.tassets("Tasset", MI, "Gold", rows=2)
    return parts + socket("Gem", "Gold", (0, FRONT - 0.04, 0.24), 0.05)


def mithral_pauldron():
    parts = [shell("Cap", MI, [(0.2, 0.64), (0.46, 0.6), (H + 0.07, 0.44), (H + 0.09, 0.32), (H + 0.06, 0.28)]), band("CapEdge", "Gold", 0.3, H + 0.09, 0.025)]
    for row, z in enumerate((0.36, 0.2)):  # leaves laid down the arm, overlapping like feathers
        for i in range(3):
            y = (-0.26 + i * 0.26) * (1 - 0.1 * row)
            parts.append(leaf(f"Leaf{row}{i}", MI, (H + 0.09 + row * 0.02, y, z), (H + 0.12 + row * 0.02, y * 1.1, z - 0.42), 0.15))
    return parts


def mithral_bracer():
    return vambrace(MI) + [leaf("Leaf", MI, (H + 0.01, 0, -0.3), (H + 0.04, 0, 0.36), 0.14), band("Edge", "Gold", 0.28, H, 0.02)]


def mithral_glove():
    return gauntlet(MI, cuff_top=1.0, flare=0.04, knuckles=1) + [leaf("Leaf", MI, (0, -(H + 0.02), 0.9), (0, -(H + 0.04), 0.3), 0.12)]


def mithral_greave():
    return shin(MI) + [leaf("Leaf", MI, (0, -(H + 0.02), -0.3), (0, -(H + 0.05), 0.56), 0.18)]


def mithral_boot():
    return boot(MI, DARK, point=0.14)


# ---------- ADAMANTINE: the Bastion, siege plate of the deep forges.
# Elden Ring kin: the Bull-Goat and Tree Sentinel plate. Massive rounded green-black plate,
# a great helm with short curled horns, a breast like a gate with a bossed gem, huge stacked
# pauldrons, a tower-shield slab on the back; a dark tabard as real cloth.
AD = "Steel#3E5C4A"
ADT = "Brass#8A7A50"


def adamantine_helm():
    """A gate of a helm, the one flat-topped box: a plain riveted face with one sight, and two
    dark horns that leave the temples and curve low and forward."""
    b = brow_of("Adamantine")
    parts = great_shell("Adamantine", AD, ADT) + kit.face("Face", AD + "@Visor", 62, flat(b, F + 0.02), 1.5, [(0.04, 0.09, -38, 38)])
    for s in (-1, 1):
        horn = [(s * (R - 0.02), 0.08, 0.2), (s * (R + 0.24), 0.06, 0.28), (s * (R + 0.37), -0.22, 0.24), (s * (R + 0.3), -0.56, 0.12)]
        parts.append(forge.sweep(f"RigidHorn{s}", "Bone#4A4038", kit.chamf(0.4), horn, [(0.14, 0.14), (0.12, 0.12), (0.08, 0.08), (0.008, 0.008)], side=(0, 1, 0)))
    parts += kit.rivets("Rivet", ADT, [(math.sin(math.radians(a)) * (F + 0.025), -math.cos(math.radians(a)) * (F + 0.025), -0.3) for a in (-40, -20, 0, 20, 40)], 0.034)
    return parts + socket("Gem", ADT, (0, -(R + 0.05), b), 0.022)


def adamantine_torso():
    front = -(H + 0.06)
    parts = [shell("Breast", AD, [(0.5, -0.5), (0.53, -0.3), (H + 0.06, -0.05), (H + 0.06, 0.3), (0.53, 0.44), (0.36, 0.5)])]
    for s in (-1, 1):  # the gate: two leaves of plate meeting at a bossed seam
        parts.append(kit.block(f"Leaf{s}", AD, (s * 0.2, front - 0.01, -0.36), (s * 0.2, front - 0.01, 0.4), (0.19, 0.025), side=(1, 0, 0), c=0.15))
        parts += kit.rivets(f"Stud{s}", ADT, [(s * 0.2, front - 0.04, z) for z in (0.3, 0.1, -0.1, -0.3)], 0.035)
    parts.append(kit.block("Seam", ADT, (0, front - 0.03, -0.38), (0, front - 0.03, 0.42), (0.03, 0.02), side=(1, 0, 0)))
    parts += kit.buckle_belt("Belt", DARK, ADT, r=H + 0.07) + kit.tassets("Tasset", AD, ADT, rows=2, back=True)
    parts.append(kit.block("Tower", AD, (0, BACK + 0.08, -0.45), (0, BACK + 0.08, 0.6), (0.38, 0.035), side=(1, 0, 0), c=0.1))
    parts.append(kit.block("TowerRim", ADT, (0, BACK + 0.12, 0.56), (0, BACK + 0.12, 0.6), (0.38, 0.02), side=(1, 0, 0), c=0.1))
    return parts + socket("Gem", ADT, (0, front - 0.06, 0.14), 0.06)


def adamantine_pauldron():
    return kit.pauldron("P", AD, ADT, layers=3, reach=0.16, drop=0.17, top=0.7) + kit.rivets("Rivet", ADT, [(H + 0.17, y, 0.4) for y in (-0.2, 0.0, 0.2)], 0.03, "out")


def adamantine_bracer():
    return [shell("Vambrace", AD, [(H - 0.01, -0.44), (H + 0.04, -0.3), (H + 0.05, 0.25), (H + 0.01, 0.38)]), band("Edge", ADT, 0.0, H + 0.055, 0.05), dome("Couter", AD, (0, H + 0.03, 0.46), 0.18, "back")]


def adamantine_glove():
    return gauntlet(AD, cuff_top=1.0, flare=0.09) + kit.rivets("Knuckle", ADT, [(-0.25 + i * 0.25, -(H + 0.03), -0.1) for i in range(3)], 0.04)


def adamantine_greave():
    return [shell("Greave", AD, [(H - 0.02, -0.48), (H + 0.04, -0.3), (H + 0.06, 0.2), (H + 0.02, 0.42)]), dome("Poleyn", AD, (0, -H - 0.04, 0.48), 0.21, "front"), band("Edge", ADT, 0.2, H + 0.065, 0.04)]


def adamantine_boot():
    return boot(AD, DARK, toe=1.08)


# ---------- SILVER: the Nightwardens who walk the Valley after dark.
# Elden Ring kin: the Night's Cavalry inverted and the Carian moon knights. Polished silver
# with moon crescents, a rounded close helm with a crescent brow and a narrow sight, a silver
# moon on the breast (the gem as its full moon), a lantern at the hip; a midnight blue cape.
AG = "Silver"
NIGHT = "Cloth#1E2A44"


def silver_helm():
    """A fluted dome under the moon: flutes up the shell and over the crown, a gold crescent half
    the head wide centred on the brow, horns up."""
    spec, b = SHELLS["Silver"], brow_of("Silver")
    parts = great_shell("Silver", AG, "Gold") + kit.face("Mask", AG + "@Visor", 62, flat(b), 1.5, [(0.04, 0.085, -40, 40)] + breaths(14, 8, 3, -0.32, -0.14))
    for ang in range(72, 289, 18):  # the fluting, up the band and over the dome
        t = math.radians(ang)
        pts = [(math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), -0.43), (math.sin(t) * (R + 0.004), -math.cos(t) * (R + 0.004), b - 0.05)]
        parts.append(kit.block(f"Flute{ang}", AG, pts[0], pts[1], (0.014, 0.012), side=(math.cos(t), math.sin(t), 0), c=0.4))
    for ang in range(0, 360, 30):
        t = math.radians(ang)
        pts = []
        for u in (0.12, 0.4, 0.62, 0.8, 0.92):
            r = (R + 0.004) * (1 - u ** spec["bulge"]) ** (1 / spec["bulge"])
            pts.append((math.sin(t) * r, -math.cos(t) * r, b + (spec["top"] - b) * u + 0.004))
        parts.append(rib(f"DomeFlute{ang}", AG, pts, out=(math.sin(t), -math.cos(t), 0.6)))
    parts.append(kit.crescent("RigidCrescent", "Gold", (0, -(R + 0.075), b + 0.2), radius=0.25, width=0.11, depth=0.04, span=112))
    return parts + socket("Gem", "Gold", (0, -(R + 0.055), b), 0.024)


def silver_torso():
    parts = [shell("Breast", AG, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    parts.append(forge.place(forge.arc("Moon", "Gold", 0.2, -140, 140, [(-0.025, 0.0), (0.025, 0.0), (0.025, 0.04), (-0.025, 0.04)], 16), at=(0, FRONT - 0.01, 0.16), rot=(90, 0, 0)))
    parts += [dome(f"Star{i}", "Gold", (x, FRONT - 0.01, z), 0.025, "front", 0.012, 6) for i, (x, z) in enumerate(((-0.34, 0.36), (0.3, 0.4), (0.38, 0.1), (-0.36, 0.0)))]
    parts += kit.plackart("Plackart", AG, "Gold", FRONT, -0.1, -0.34, 0.3) + kit.buckle_belt("Belt", NIGHT, AG) + kit.tassets("Tasset", AG, "Gold", rows=2)
    parts.append(kit.block("Lantern", AG, (-0.34, FRONT - 0.09, -0.56), (-0.34, FRONT - 0.09, -0.38), (0.07, 0.06), side=(1, 0, 0), c=0.35))
    parts += kit.cell("Moonlight", (-0.34, FRONT - 0.09, -0.47), 0.12, 0.045, cage=AG)
    return parts + socket("Gem", "Gold", (0, FRONT - 0.04, 0.16), 0.06)


def silver_pauldron():
    return kit.pauldron("P", AG, "Gold", layers=3, reach=0.1) + [forge.place(forge.arc("Crescent", "Gold", 0.1, -120, 120, [(-0.012, 0.0), (0.012, 0.0), (0.012, 0.02), (-0.012, 0.02)], 10), at=(H + 0.12, 0, 0.42), rot=(90, 0, 90))]


def silver_bracer():
    return vambrace(AG) + [band("Edge", "Gold", 0.28, H, 0.03), dome("Couter", AG, (0, H + 0.02, 0.46), 0.16, "back")]


def silver_glove():
    return gauntlet(AG, cuff_top=1.0, flare=0.05) + [band("CuffEdge", "Gold", 0.95, H + 0.055, 0.03)]


def silver_greave():
    return shin(AG) + [dome("Poleyn", AG, (0, -H - 0.01, 0.5), 0.18, "front"), band("Knee", "Gold", 0.32, H, 0.03)]


def silver_boot():
    return boot(AG, DARK, point=0.1)


# ---------- GOLD: the Sunwardens of the Gilded Path.
# Elden Ring kin: the Golden Order and Leyndell's knights. Ornate gold plate with sun rays,
# a lion-browed great helm with a sunburst on the crown, a sun disc on the breast, ray-edged
# pauldrons, a white tabard and gold-ochre cape as real cloth.
AU = "Gold"
AUD = "Brass#8A6A30"


def sunburst(prefix, family, at, r0, r1, count=12, facing="front"):
    x, y, z = at
    parts = []
    for i in range(count):
        a = 2 * math.pi * i / count
        length = r1 if i % 2 == 0 else (r0 + r1) / 2
        if facing == "front":
            p0, p1 = (x + math.cos(a) * r0, y, z + math.sin(a) * r0), (x + math.cos(a) * length, y, z + math.sin(a) * length)
            side = (0, 1, 0)
        else:
            p0, p1 = (x, y + math.cos(a) * r0, z + math.sin(a) * r0), (x, y + math.cos(a) * length, z + math.sin(a) * length)
            side = (1, 0, 0)
        parts.append(forge.sweep(f"{prefix}{i}", family, kit.chamf(0.3), [p0, p1], [(0.025, 0.01), (0.004, 0.006)], side=side))
    return parts


def gold_helm():
    """A king's helm: the brow band is a circlet, its points flaring a little outward, tallest at the front."""
    b = brow_of("Gold")
    parts = great_shell("Gold", AU, AUD) + kit.face("Face", AU + "@Visor", 62, flat(b), 1.5, [(0.05, 0.095, -40, 40)] + breaths(12, 9, 3, -0.36, -0.14, 1.8))
    for i in range(12):  # the circlet's points
        ang = 30 * i
        t = math.radians(ang)
        x, y = math.sin(t) * (R + 0.04), -math.cos(t) * (R + 0.04)
        tall = 0.11 if ang in (90, 270) else 0.17
        parts.append(kit.block(f"Point{i}", AUD, (x, y, b + 0.015), (x * 1.05, y * 1.05, b + tall), (0.085, 0.018), (0.004, 0.008), side=(math.cos(t), math.sin(t), 0), c=0.2))
    return parts + socket("Gem", AU, (0, -(R + 0.062), b), 0.026)


def gold_torso():
    parts = [shell("Breast", AU, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    parts += [dome("Sun", AUD, (0, FRONT - 0.01, 0.16), 0.16, "front", 0.04, 12)] + sunburst("Ray", AU, (0, FRONT - 0.02, 0.16), 0.16, 0.3, 12)
    parts += kit.plackart("Plackart", AU, AUD, FRONT, -0.12, -0.34, 0.3) + kit.buckle_belt("Belt", WINE, AUD) + kit.tassets("Tasset", AU, AUD, rows=2)
    parts += kit.seal("Seal", (0.3, FRONT - 0.02, -0.06), wax="Cloth#C8A040", press=AUD)
    return parts + socket("Gem", AUD, (0, FRONT - 0.05, 0.16), 0.06)


def gold_pauldron():
    return kit.pauldron("P", AU, AUD, layers=3, reach=0.12) + sunburst("Ray", AU, (H + 0.15, 0, 0.36), 0.08, 0.2, 10, "side")


def gold_bracer():
    return vambrace(AU) + [band("Edge", AUD, 0.28, H, 0.03), dome("Couter", AU, (0, H + 0.02, 0.46), 0.17, "back")]


def gold_glove():
    return gauntlet(AU, cuff_top=1.05, flare=0.06) + [band("CuffEdge", AUD, 1.0, H + 0.065, 0.03)]


def gold_greave():
    return shin(AU) + [dome("Poleyn", AU, (0, -H - 0.01, 0.5), 0.19, "front"), band("Knee", AUD, 0.32, H, 0.03)]


def gold_boot():
    return boot(AU, DARK, point=0.1)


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
            parts.append(kit.tile(f"Hem{face}{k}", OB, (x, sign * (H + 0.04), -0.4), (x, sign * (H + 0.04), -0.66 - 0.1 * (k % 2)), 0.066, 0.02, stand=(0, sign * 0.04, 0)))
    parts += kit.buckle_belt("Belt", OB_FRAME, OB, z=-0.29, r=H + 0.05, height=0.05)
    return parts + socket("Gem", OB_FRAME, (0, FRONT - 0.022, 0.41), 0.03)


def obsidian_pauldron(cut="Str"):
    if cut == "DexOff":
        return [band("Strap", OBL, 0.34, H + 0.004, 0.05)]  # the off arm stays a plain sleeve
    if cut == "Arc":
        return [lame("Mantle", OB_CLOTH, 0.64, 0.2, 0.44, H + 0.05), band("MantleCord", OB_CORD, 0.22, H + 0.045, 0.022)]
    big = cut == "Dex"
    reach = 0.1 if big else 0.07
    parts = [lame("Wrap", OB_LEATHER if big else OBL, 0.6, 0.0, 0.42, H + 0.02), shell("Cap", OB_FRAME, [(0.2, 0.67), (0.46, 0.63), (H + reach, 0.52), (H + reach + 0.014, 0.44), (H + reach - 0.01, 0.42)])]
    tops, length, n = ((0.47, 0.24), 0.3, 3) if big else ((0.47, 0.31, 0.15), 0.22, 4)
    for i, z in enumerate(tops):
        at = H + reach - 0.006 * i
        parts += kit.tiles_flat(f"O{i}_", OB, z, length, n, 0.46, at, "y", 1, shift=i % 2) + kit.tiles_flat(f"F{i}_", OB, z, length, n - 1, 0.46, at, "x", -1, shift=i % 2) + \
            kit.tiles_flat(f"B{i}_", OB, z, length, n - 1, 0.46, at, "x", 1, shift=i % 2)
    for k, y in enumerate((-0.32, -0.11, 0.11, 0.32)):  # a jagged fringe of flakes standing off the shoulder
        tall = 0.2 if k in (1, 2) else 0.14
        parts.append(kit.tile(f"Fringe{k}", OB, (H + reach - 0.04, y, 0.5), (H + reach + 0.1 + tall * 0.5, y * 1.1, 0.5 + tall), 0.1, 0.02, side=(0, 1, 0)))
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
# Elden Ring kin: the Cleanrot knights. A tall rounded helm pierced with a filigree of vertical
# slits, slim fluted pale plate laced with brass filigree, a reliquary locket, long tabard
# and a pale cape as real cloth.
PT = "Platinum"
PTB = "Brass"


def platinum_helm():
    """A pierced visor under a pointed arch: nine lozenges of openwork cut right through the face,
    a low brass comb."""
    b = brow_of("Platinum")
    cuts = []
    for zc in (0.045, -0.15, -0.345):  # nine lozenges, three by three, each from stacked slots
        for c in (-25, 0, 25):
            cuts += [(zc - dz, zc + dz, c - da, c + da) for dz, da in ((0.085, 1.6), (0.06, 3.6), (0.035, 5.6), (0.012, 7.6))]
    parts = great_shell("Platinum", PT, PTB) + kit.face("Face", PT + "@Visor", 62, flat(b), 1.5, cuts)
    return parts + [comb(PTB, "Platinum", 0.07)] + socket("Gem", PTB, (0, -(R + 0.05), b), 0.022)


def platinum_torso():
    parts = [shell("Breast", PT, [(0.5, -0.5), (0.51, -0.3), (H + 0.02, 0.0), (H + 0.02, 0.28), (0.49, 0.42), (0.34, 0.5)])]
    for i, x in enumerate((-0.3, -0.15, 0.15, 0.3)):  # flutes
        parts.append(rib(f"Flute{i}", PT, [(x, FRONT - 0.01, 0.4), (x * 1.05, FRONT - 0.025, 0.0), (x * 0.9, FRONT - 0.01, -0.3)]))
    for s in (-1, 1):  # brass filigree scrolls
        parts.append(kit.conduit(f"Filigree{s}", [(s * 0.06, FRONT - 0.03, 0.4), (s * 0.22, FRONT - 0.03, 0.34), (s * 0.18, FRONT - 0.03, 0.2), (s * 0.06, FRONT - 0.03, 0.18)], radius=0.012, family=PTB))
    parts += [dome("Locket", PTB, (0, FRONT - 0.03, 0.02), 0.1, "front", 0.04, 10)]
    parts += kit.buckle_belt("Belt", "Leather#3A3430", PTB) + kit.tassets("Tasset", PT, PTB, rows=2, back=True)
    return parts + socket("Gem", PTB, (0, FRONT - 0.07, 0.02), 0.045)


def platinum_pauldron():
    flutes = [rib(f"Flute{i}", PT, [(H + 0.12, y, 0.4), (H + 0.135, y, 0.06)], out=(1, 0, 0)) for i, y in enumerate((-0.24, -0.08, 0.08, 0.24))]
    return spaulder("Spaulder", PT, PTB, reach=0.11, bottom=0.0, top=0.68) + flutes + [kit.conduit("Filigree", [(H + 0.12, -0.22, 0.5), (H + 0.13, 0.0, 0.56), (H + 0.12, 0.22, 0.5)], radius=0.012, family=PTB)]


def platinum_bracer():
    return vambrace(PT) + [band("Edge", PTB, 0.28, H, 0.03), band("Edge2", PTB, -0.36, H - 0.02, 0.03)]


def platinum_glove():
    return gauntlet(PT, cuff_top=1.05, flare=0.05, knuckles=1) + [band("CuffEdge", PTB, 1.0, H + 0.055, 0.03)]


def platinum_greave():
    return shin(PT) + [dome("Poleyn", PT, (0, -H - 0.01, 0.5), 0.2, "front"), band("Knee", PTB, 0.32, H, 0.03)]


def platinum_boot():
    return boot(PT, DARK, point=0.12)


# The real cloth each set's chest piece wears (ClothData kinds): (kind, colour).
DRAPES = {
    "Copper": [("Cape", "#A8885C")],
    "Iron": [("BackTabard", "#5A5248")],
    "Steel": [("Tabard", "#2A3A5A"), ("Cape", "#2A3A5A")],
    "ColdIron": [("Cape", "#D8DCE0")],
    "CrimsonSteel": [("Cape", "#3A0E12"), ("Tabard", "#5A1418")],
    "Mithral": [("Cape", "#5A7A6A"), ("Tabard", "#C8D8D0")],
    "Adamantine": [("Tabard", "#2E3A30")],
    "Silver": [("Cape", "#1E2A44"), ("Tabard", "#1E2A44")],
    "Gold": [("Tabard", "#E8E0C8"), ("Cape", "#A07820")],
    "Obsidian": [("Cape", "#1A1A20")],
    "Platinum": [("Tabard", "#D8D0C0"), ("Cape", "#C8C0B0")],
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
            ITEMS[_style + _piece], UNIT_OF[_style + _piece] = _builder, _part
ITEMS = fitting.wrap(ITEMS, UNIT_OF)
_VISORS = {"Iron": (-0.1, 24), "ColdIron": (0.3, -78)}
_VISORS.update({_metal: (brow_of(_metal), -78) for _metal in ("Steel", "CrimsonSteel", "Adamantine", "Silver", "Gold", "Obsidian", "Platinum")})
HINGES = {}
for _style, (_pivot, _open) in _VISORS.items():
    for _helm in (_style + "Helm",):
        HINGES[_helm] = {"piece": "Visor", "pivot": (0, 0, _pivot), "axis": "X", "open": _open}
MAP_SIZE = {name: 256 for name in ITEMS if not name.endswith(("Torso", "Helm"))}
LEFT_ONLY: list[str] = []
MIRRORED = [name for name in ITEMS if name.endswith(("Pauldron", "Bracer", "Glove", "Greave"))]
