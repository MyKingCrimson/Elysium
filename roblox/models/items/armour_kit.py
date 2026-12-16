"""Shared detail kit for the armour sets: the trim, fittings and devices that give a set the
Wall Paladin's level of finish (layered plates, gilt edges, rivets, seals, cells of light, conduits).

Purpose: one place for the small parts every set uses, so each set only says what it is made of.
Space: unit space around one body part, front -Y, up +Z (see forge.py); H = shell half width.
Dependencies: forge.py, armour_forged.py, armour_fantasy.py, armour_gothic.py.
Public API: hband, cross, seal, conduit, cell, rivets, buckle_belt, pouch, block, chamf, pauldron, plackart,
tassets, squared, visor, face, helm_dome, cloth_cap, curved_plate, plate_point, ring, rope, tile, tiles_flat, tiles_round.
"""
from __future__ import annotations

import math


import forge
from armour_fantasy import wall
from armour_forged import GEM, R, band, dome, lame, rib, shell
from armour_gothic import H

PRAYER = "Vellum"
SEAL_WAX = "Cloth#8A1C1C"


def chamf(c=0.28):
    """A rectangle with cut corners: a faceted section."""
    return [(-1, -1 + c), (-1 + c, -1), (1 - c, -1), (1, -1 + c), (1, 1 - c), (1 - c, 1), (-1 + c, 1), (-1, 1 - c)]


def block(name, family, a, b, size_a, size_b=None, side=(1, 0, 0), c=0.28):
    """A faceted block from point a to point b; size = (half width, half depth) at each end."""
    return forge.sweep(name, family, chamf(c), [a, b], [size_a, size_b or size_a], side=side)


def hband(name, family, z, r, height=0.05, segments=32):
    """A round band for a helm (band() is squared to fit the blocky torso)."""
    return forge.lathe(name, family, [(r - 0.02, z - height / 2 - 0.01), (r + 0.012, z - height / 2), (r + 0.012, z + height / 2), (r - 0.02, z + height / 2 + 0.01)], segments)


def cross(name, family, at, size, depth=0.02):
    """A raised cross facing front (-Y)."""
    x, y, z = at
    w = size * 0.18
    sec = [(-w, -depth / 2), (w, -depth / 2), (w, depth / 2), (-w, depth / 2)]
    return [forge.sweep(name + "V", family, sec, [(x, y, z - size), (x, y, z + size * 0.7)], [(1.4, 1), (1.4, 1)], side=(1, 0, 0)),
            forge.sweep(name + "H", family, [(-depth / 2, -w), (depth / 2, -w), (depth / 2, w), (-depth / 2, w)], [(x - size * 0.6, y, z + size * 0.15), (x + size * 0.6, y, z + size * 0.15)], side=(0, 1, 0))]


def seal(name, at, facing="front", strips=2, wax=SEAL_WAX, press="Gold"):
    """A wax seal with hanging strips (prayers, oaths, writs)."""
    x, y, z = at
    parts = [dome(name, wax, at, 0.06, facing, 0.025, 8), dome(name + "Press", press, (x, y - 0.02 if facing == "front" else y, z), 0.028, facing, 0.012, 6)]
    for i in range(strips):
        dx = (i - (strips - 1) / 2) * 0.04
        parts.append(forge.sweep(f"{name}Strip{i}", PRAYER, [(-0.016, -0.003), (0.016, -0.003), (0.016, 0.003), (-0.016, 0.003)],
                                 [(x + dx, y - 0.004, z - 0.04), (x + dx * 1.3, y - 0.002, z - 0.2 - 0.04 * i)], side=(1, 0, 0)))
    return parts


def conduit(name, points, radius=0.022, family="Brass"):
    """A pipe or cable along points."""
    ring = [(math.cos(a) * radius, math.sin(a) * radius) for a in (2 * math.pi * i / 6 for i in range(6))]
    flat = abs(points[-1][2] - points[0][2]) < 0.01
    return forge.sweep(name, family, ring, points, side=(0, 0, 1) if flat else (1, 0, 0))


def cell(name, at, height=0.16, radius=0.05, cage="Brass", rot=(0, 0, 0)):
    """A glass cell of light in a metal cage: the light is the tinted (Gem) mesh."""
    glass = forge.lathe(name, GEM, [(0, -height / 2), (radius, -height / 2 + 0.02), (radius, height / 2 - 0.02), (0, height / 2)], 8)
    foot = forge.lathe(name + "Foot", cage, [(radius + 0.012, -height / 2 - 0.01), (radius + 0.02, -height / 2), (radius + 0.02, -height / 2 + 0.02), (radius + 0.012, -height / 2 + 0.03)], 8)
    cap = forge.lathe(name + "Cap", cage, [(radius + 0.012, height / 2 - 0.03), (radius + 0.02, height / 2 - 0.02), (radius + 0.02, height / 2), (0, height / 2 + 0.02)], 8)
    bars = [forge.sweep(f"{name}Bar{i}", cage, [(-0.008, -0.008), (0.008, -0.008), (0.008, 0.008), (-0.008, 0.008)],
                        [(math.cos(a) * (radius + 0.008), math.sin(a) * (radius + 0.008), -height / 2), (math.cos(a) * (radius + 0.008), math.sin(a) * (radius + 0.008), height / 2)], side=(1, 0, 0))
            for i, a in enumerate(math.radians(45 + 90 * k) for k in range(4))]
    return [forge.place(o, at=at, rot=rot) for o in [glass, foot, cap] + bars]


def rivets(prefix, family, points, radius=0.022, facing="front"):
    return [dome(f"{prefix}{i}", family, p, radius, facing, 0.012, 6) for i, p in enumerate(points)]


def buckle_belt(prefix, leather, metal, z=-0.38, r=H + 0.015, height=0.09, front=None):
    """A belt with a square buckle on the front."""
    front = front if front is not None else -(r + 0.01)
    frame = forge.lathe(prefix + "Buckle", metal, [(0.05, -0.04), (0.075, -0.04), (0.075, 0.04), (0.05, 0.04)], 4, square=12)
    return [band(prefix, leather, z, r, height), forge.place(frame, at=(0, front, z), rot=(90, 0, 0))]


def pouch(name, family, at, size=(0.1, 0.05, 0.08), flap=None):
    """A small belt pouch with a flap."""
    x, y, z = at
    w, d, h = size
    return [block(name, family, (x, y, z - h), (x, y, z + h), (w, d), side=(1, 0, 0), c=0.25),
            block(name + "Flap", flap or family, (x, y - d - 0.004, z + h * 0.2), (x, y - d - 0.004, z + h * 1.05), (w * 1.02, 0.012), side=(1, 0, 0), c=0.2)]


def pauldron(prefix, family, trim, layers=3, top=0.64, drop=0.18, reach=0.11, trim_h=0.03):
    """A layered pauldron: a domed cap over `layers` lames, each edged with trim. Bigger reach = broader."""
    parts = [shell(prefix + "Cap", family, [(0.2, top), (0.46, top - 0.04), (H + reach - 0.02, top - 0.2), (H + reach, top - 0.36), (H + reach - 0.03, top - 0.4)]),
             band(prefix + "CapEdge", trim, top - 0.37, H + reach, trim_h)]
    z = top - 0.36
    for i in range(layers):
        r = H + reach - 0.02 - i * 0.012
        parts.append(lame(f"{prefix}Lame{i}", family, z, z - drop, r, r + 0.012))
        parts.append(band(f"{prefix}Edge{i}", trim, z - drop + 0.012, r + 0.014, trim_h * 0.8))
        z -= drop * 0.82
    return parts


def plackart(prefix, family, trim, front, z_top=0.3, z_bottom=-0.3, width=0.36):
    """A second plate over the stomach: flat with cut corners, a raised centre ridge and a trimmed top edge."""
    zc, hh = (z_top + z_bottom) / 2, (z_top - z_bottom) / 2
    plate = block(prefix, family, (0, front - 0.01, zc), (0, front - 0.035, zc), (width, hh), (width * 0.97, hh * 0.97), side=(1, 0, 0), c=0.22)
    return [plate,
            block(prefix + "Edge", trim, (-width * 0.86, front - 0.04, z_top - 0.01), (width * 0.86, front - 0.04, z_top - 0.01), (0.014, 0.012), side=(0, 0, 1)),
            block(prefix + "Ridge", family, (0, front - 0.045, z_bottom + 0.04), (0, front - 0.05, z_top - 0.04), (0.03, 0.012), side=(1, 0, 0))]


def tassets(prefix, family, trim, z_top=-0.42, rows=2, front=True, back=False, step=0.13):
    """Short hanging plates from the belt over the hips (plate, not cloth: cloth goes to the cloth system)."""
    parts = []
    for side_name, y_sign, on in (("F", -1, front), ("B", 1, back)):
        if not on:
            continue
        for s in (-1, 1):
            for i in range(rows):
                z = z_top - i * step
                y = y_sign * (H + 0.03 + i * 0.012)
                sec = [(-0.2, -0.012), (0.2, -0.012), (0.2, 0.012), (-0.2, 0.012)]
                parts.append(forge.sweep(f"{prefix}{side_name}{s}{i}", family, sec, [(s * 0.26, y, z), (s * 0.28, y * 1.04, z - step * 1.1)], [(1, 1), (1.05, 1)], side=(1, 0, 0)))
                parts.append(forge.sweep(f"{prefix}{side_name}{s}{i}Edge", trim, [(-0.21, -0.006), (0.21, -0.006), (0.21, 0.006), (-0.21, 0.006)],
                                         [(s * 0.28, y * 1.04 + y_sign * 0.012, z - step * 1.05), (s * 0.28, y * 1.04 + y_sign * 0.012, z - step * 1.12)], side=(1, 0, 0)))
    return parts


# ---------- helms that follow the Roblox head ----------
# The head is a rounded cube, so a round helm reads as a bucket on it. squared() pushes every
# vertex of a built helm out along a superellipse round Z: the axes stay where they are, the
# diagonals fill out to the head's corners. HELM_SQUARE is the exponent (2 = round, higher = boxier).
HELM_SQUARE = 3.0  # corner radius about 35 to 40% of the width
HEAD_RADIUS = 0.5


def squared(builder, n=HELM_SQUARE, taper=1.0, width=1.0, taper_from=0.0):
    """A helm builder whose parts are pushed from round towards the head's rounded square.
    taper = the helm's width at the chin as a share of its width at the brow (it never cuts into
    the head); width scales the footprint. Parts named Rigid* are left alone (flat add-ons must
    not bend); parts named Soft* (cloth caps) stay round."""
    import bpy  # Blender is only present when building

    def build():
        parts = builder()
        bpy.context.view_layer.update()
        for obj in parts:
            if obj.name.startswith(("Rigid", "Soft")):
                continue
            m, inv = obj.matrix_world, obj.matrix_world.inverted()
            for v in obj.data.vertices:
                w = m @ v.co
                r = math.hypot(w.x, w.y)
                if r < 1e-6:
                    continue
                c, s = abs(w.x) / r, abs(w.y) / r
                k = (c ** n + s ** n) ** (-1 / n) * width  # a superellipse: 1 on the axes, most on the diagonals
                if taper < 1.0 and w.z < taper_from and r > HEAD_RADIUS:
                    f = 1.0 - (1.0 - taper) * (taper_from - w.z) / (taper_from + 0.5)
                    k = max(k * f, min(k, (HEAD_RADIUS + 0.02 + (r - R)) / r))  # keep each layer's stand-off from the head
                w.x, w.y = w.x * k, w.y * k
                v.co = inv @ w
        return parts
    return build


# ---------- shaped visors ----------
# wall() only makes a straight band (its flare stretches the band's height, not its reach). A real
# visor swells: a beak, a hound's snout, a keel. visor() lofts one from levels of (z, reach at the
# middle, reach at the edges); the same call with `lift` and a narrow z range lays a sight slit,
# a trim strip or a flute exactly on that surface.
def _level(levels, z):
    """(r_mid, r_edge) at height z, interpolated between the levels (sorted by z)."""
    if z <= levels[0][0]:
        return levels[0][1], levels[0][2]
    for (z0, m0, e0), (z1, m1, e1) in zip(levels, levels[1:]):
        if z <= z1:
            t = (z - z0) / (z1 - z0)
            return m0 + (m1 - m0) * t, e0 + (e1 - e0) * t
    return levels[-1][1], levels[-1][2]


def visor_point(a, levels, angle, z, p=1.5, lift=0.0):
    """The point on a visor's surface at `angle` (degrees, 0 = straight ahead) and height z."""
    mid, edge = _level(levels, z)
    t = min(1.0, abs(angle) / a)
    swell = (1.0 - t) ** -p if p < 0 else max(0.0, math.cos(math.pi / 2 * t)) ** p  # p < 0: straight planes meeting in a sharp keel
    r = edge + (mid - edge) * swell + lift
    return (math.sin(math.radians(angle)) * r, -math.cos(math.radians(angle)) * r, z)


def visor(name, family, a, levels, p=1.5, lift=0.0, zs=None, span=None, thick=None, n=12):
    """A visor (or a strip lying on one). a = half angle the visor's shape is defined over; levels =
    [(z, reach at the middle, reach at the edges)]; p shapes the swell (1 = a keel, 2+ = a snout);
    zs = heights of the rings (default: the levels'); span = (angle0, angle1) actually covered;
    lift raises a strip off the surface; thick = shell thickness (default: back to inside the helm)."""
    import bmesh

    zs = zs or [lv[0] for lv in levels]
    a0, a1 = span or (-a, a)
    bm = bmesh.new()
    rings = []
    for z in zs:
        outer = [visor_point(a, levels, a0 + (a1 - a0) * i / n, z, p, lift) for i in range(n + 1)]
        if thick is None:
            inner = [(math.sin(math.radians(t)) * (R - 0.03), -math.cos(math.radians(t)) * (R - 0.03), z) for t in (a1 + (a0 - a1) * i / n for i in range(n + 1))]
        else:
            inner = [visor_point(a, levels, a1 + (a0 - a1) * i / n, z, p, lift - thick) for i in range(n + 1)]
        rings.append([bm.verts.new(pt) for pt in outer + inner])
    count = len(rings[0])
    for lo, hi in zip(rings, rings[1:]):
        for i in range(count):
            j = (i + 1) % count
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return forge._object(name, bm, family)


def crescent(name, family, at, radius=0.24, width=0.07, depth=0.03, span=118, tilt=0.0):
    """A crescent moon standing up, horns raised and tapering to points, facing front (-Y)."""
    x, y, z = at
    n = 14
    path, scales = [], []
    for i in range(n + 1):
        t = -span + 2 * span * i / n
        path.append((x + math.sin(math.radians(t)) * radius, y - tilt * (1 - math.cos(math.radians(t))), z - math.cos(math.radians(t)) * radius))
        scales.append((1.0, max(0.04, math.cos(math.radians(t) * 90 / span)) ** 0.8))
    return forge.sweep(name, family, [(-depth / 2, -width / 2), (depth / 2, -width / 2), (depth / 2, width / 2), (-depth / 2, width / 2)], path, scales, side=(0, 1, 0))


def helm_dome(name, family, base, top, bulge=2.8, low=None, segments=32, lean=0.0, radius=R):
    """A helm's crown: a straight band from `low` up to `base`, then a dome to `top`. bulge shapes
    the dome (2.8 = a full round crown, 2.3 = leaner, 5 = nearly flat; under about 2.3 a low dome cuts
    into the head's top edge); lean moves the peak back."""
    low = base - 0.06 if low is None else low
    steps = [0.0, 0.2, 0.4, 0.58, 0.74, 0.86, 0.94, 0.985]
    profile = [(radius, low)] + [(radius * (1 - t ** bulge) ** (1 / bulge), base + (top - base) * t) for t in steps] + [(0, top)]
    obj = forge.lathe(name, family, profile, segments)
    if lean:
        for v in obj.data.vertices:
            if v.co.z > base:
                v.co.y += lean * ((v.co.z - base) / (top - base)) ** 2
    return obj


def cloth_cap(family, top=0.7, low=0.0, a=66, name="SoftCap"):
    """A cloth cap or coif: round and soft (never squared), with its fall down the back of the head."""
    return [helm_dome(name, family, 0.2, top, 3.0, low=low, segments=24, radius=R - 0.005),
            forge.arc(name + "Fall", family, R - 0.005, a, 360 - a, [(-0.5, -0.03), (low + 0.02, -0.03), (low + 0.02, 0.0), (-0.5, 0.0)], 20)]


def face(name, family, a, levels, p=1.5, cuts=(), back="Steel#101012", thick=0.06, n=16, span=None, notches=()):
    """A face plate with openings cut INTO it. Like visor(), plus cuts = [(z0, z1, angle0, angle1)]:
    each is a hole through the plate (a sight, a breath, a T opening, pierced work). `back` is the
    family of the sunk plate seen through the holes (dark, or the Gem family for light); None = open.
    notches = more holes of the same form with nothing behind them (a cheek line, a V chin).
    The plate is thicker than the painter's edge-wear reach, or wear smears round every hole.
    Returns a list of objects."""
    import bmesh

    a0, a1 = span or (-a, a)
    angles = {round(a0 + (a1 - a0) * i / n, 4) for i in range(n + 1)}
    zs = {round(lv[0], 4) for lv in levels}
    holes = list(cuts) + list(notches)
    for z0, z1, c0, c1 in holes:
        zs |= {round(z0, 4), round(z1, 4)}
        angles |= {round(max(a0, c0), 4), round(min(a1, c1), 4)}
    zs, angles = sorted(zs), sorted(angles)
    fine = [zs[0]]
    for z in zs[1:]:  # no ring further than 0.09 from the next, so a swell stays smooth
        steps = max(1, math.ceil((z - fine[-1]) / 0.09))
        fine += [fine[-1] + (z - fine[-1]) * (i + 1) / steps for i in range(steps)]
    zs = fine

    def solid(i, j):
        if not (0 <= i < len(angles) - 1 and 0 <= j < len(zs) - 1):
            return False
        ca, cz = (angles[i] + angles[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
        return not any(z0 < cz < z1 and c0 < ca < c1 for z0, z1, c0, c1 in holes)

    bm = bmesh.new()
    outer = [[bm.verts.new(visor_point(a, levels, t, z, p)) for z in zs] for t in angles]
    inner = [[bm.verts.new(visor_point(a, levels, t, z, p, -thick)) for z in zs] for t in angles]
    for i in range(len(angles) - 1):
        for j in range(len(zs) - 1):
            if not solid(i, j):
                continue
            bm.faces.new((outer[i][j], outer[i + 1][j], outer[i + 1][j + 1], outer[i][j + 1]))
            bm.faces.new((inner[i][j], inner[i][j + 1], inner[i + 1][j + 1], inner[i + 1][j]))
            for (di, dj), (p0, p1) in (((-1, 0), ((i, j), (i, j + 1))), ((1, 0), ((i + 1, j), (i + 1, j + 1))),
                                       ((0, -1), ((i, j), (i + 1, j))), ((0, 1), ((i, j + 1), (i + 1, j + 1)))):
                if not solid(i + di, j + dj):
                    bm.faces.new((outer[p0[0]][p0[1]], outer[p1[0]][p1[1]], inner[p1[0]][p1[1]], inner[p0[0]][p0[1]]))
    parts = [forge._object(name, bm, family)]
    if back and cuts:
        z0, z1 = min(c[0] for c in cuts), max(c[1] for c in cuts)
        c0, c1 = max(a0, min(c[2] for c in cuts)), min(a1, max(c[3] for c in cuts))
        suffix = "@Visor" if family.endswith("@Visor") and not back.endswith("@Visor") else ""
        parts.append(visor(name + "Back", back + suffix, a, levels, p, -thick, zs=[z for z in zs if z0 - 1e-6 <= z <= z1 + 1e-6], span=(c0, c1), thick=0.012, n=8))
    return parts


def cheek_line(a_in, a_out=62, rise=0.16, steps=6):
    """Notches for face(): the plate's lower edge climbs from a_in out to the cheek on both sides,
    so the chin reads as a shallow V and the cheek line runs in towards it."""
    out = []
    for i in range(steps):
        a0, a1 = a_in + (a_out - a_in) * i / steps, a_in + (a_out - a_in) * (i + 1) / steps
        top = -0.5 + rise * (i + 1) / steps
        out += [(-0.51, top, a0, a1 + 0.01), (-0.51, top, -a1 - 0.01, -a0)]
    return out


# ---------- smithing techniques (one per metal; see armour_forged.py) ----------
def curved_plate(name, family, rows, p=2.0, n=10, sign=-1, base=H, back=0.012):
    """A plate lying on the front (sign -1) or back (+1) of a boxy part and swelling off it.
    rows = [(z, half width, swell at the edges, swell at the middle)]; p shapes the swell across
    the plate: 2 = a beaten bowl, 1.2 = two curved faces meeting in a crisp keel."""
    import bmesh

    bm = bmesh.new()
    grid = []
    for z, w, edge, mid in rows:
        xs = [(2 * i / n - 1) for i in range(n + 1)]
        grid.append(([bm.verts.new((t * w, sign * (base + edge + (mid - edge) * (1 - abs(t) ** p)), z)) for t in xs],
                     [bm.verts.new((t * w, sign * (base - back), z)) for t in xs]))
    for (f0, r0), (f1, r1) in zip(grid, grid[1:]):
        for i in range(n):
            bm.faces.new((f0[i], f0[i + 1], f1[i + 1], f1[i]))
            bm.faces.new((r0[i], r1[i], r1[i + 1], r0[i + 1]))
        for i in (0, n):
            bm.faces.new((f0[i], f1[i], r1[i], r0[i]))
    for front, rear in (grid[0], grid[-1]):
        for i in range(n):
            bm.faces.new((front[i], front[i + 1], rear[i + 1], rear[i]))
    return forge._object(name, bm, family)


def plate_point(rows, t, z, p=2.0, sign=-1, base=H, lift=0.0):
    """The point on a curved_plate's face at t (-1..1 across it) and height z."""
    rows = sorted(rows)
    lo, hi = rows[0], rows[-1]
    for a, b in zip(rows, rows[1:]):
        if a[0] <= z <= b[0]:
            lo, hi = a, b
            break
    f = 0.0 if hi[0] == lo[0] else min(1.0, max(0.0, (z - lo[0]) / (hi[0] - lo[0])))
    w, edge, mid = (lo[k] + (hi[k] - lo[k]) * f for k in (1, 2, 3))
    return (t * w, sign * (base + edge + (mid - edge) * (1 - abs(t) ** p) + lift), z)


def ring(r, z, a0=0.0, a1=360.0, n=24):
    """Points round Z at radius r (0 degrees looks along -Y, the face side)."""
    return [(math.sin(math.radians(a)) * r, -math.cos(math.radians(a)) * r, z) for a in (a0 + (a1 - a0) * i / n for i in range(n + 1))]


def rope(name, family, points, radius=0.014, pitch=0.075, out=(0, -1, 0)):
    """A roped edge: a square bar twisted along the points (a quarter turn every `pitch`)."""
    import bmesh
    from mathutils import Vector

    pts = [Vector(q) for q in points]
    step, path = pitch / 3, [pts[0]]
    for a, b in zip(pts, pts[1:]):
        count = max(1, round((b - a).length / step))
        path += [a + (b - a) * (i + 1) / count for i in range(count)]
    bm = bmesh.new()
    rings = []
    for i, q in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        x = Vector(out) - t * Vector(out).dot(t)
        x = x.normalized() if x.length > 1e-6 else t.orthogonal().normalized()
        y = t.cross(x)
        turn = i * math.pi / 6
        rings.append([bm.verts.new(q + (x * math.cos(turn + k * math.pi / 2) + y * math.sin(turn + k * math.pi / 2)) * radius) for k in range(4)])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return forge._object(name, bm, family)


LENS = [(-1, 0), (0, -1), (1, 0), (0, 1)]  # a knapped flake's section: two faces meeting in a ridge


def tile(name, family, top, bottom, width, thick=0.016, side=(1, 0, 0), stand=(0, 0, 0)):
    """One knapped tile from `top` down to `bottom`: full width for most of its length, then flaked
    in to a blunt scallop. stand = how far its lower end stands off the surface (it overlaps the row below)."""
    mid = tuple(a + (b - a) * 0.62 + s * 0.7 for a, b, s in zip(top, bottom, stand))
    low = tuple(b + s for b, s in zip(bottom, stand))
    return forge.sweep(name, family, LENS, [top, mid, low], [(width, thick * 0.7), (width, thick), (width * 0.5, thick * 0.5)], side=side)


def tiles_flat(prefix, family, z_top, length, count, half, at, axis="x", sign=-1, shift=0.0, thick=0.016, centre=0.0):
    """A row of tiles on a flat face. axis "x": on the front (sign -1) or back (+1) face at y = sign * at,
    spread over x in [-half, half]; axis "y": on a side face at x = sign * at, spread over y."""
    parts, w = [], half / count
    for i in range(count):
        c = -half + w * (2 * i + 1) + shift * w
        if abs(c) > half - 1e-6:  # a shifted row is one tile short: nothing hangs over the corner
            continue
        c += centre
        if axis == "x":
            top, bottom, side, stand = (c, sign * at, z_top), (c, sign * at, z_top - length), (1, 0, 0), (0, sign * 0.022, 0)
        else:
            top, bottom, side, stand = (sign * at, c, z_top), (sign * at, c, z_top - length), (0, 1, 0), (sign * 0.022, 0, 0)
        parts.append(tile(f"{prefix}{i}", family, top, bottom, w * 0.94, thick, side, stand))
    return parts


def tiles_round(prefix, family, z_top, length, count, r, a0, a1, thick=0.016, up=False):
    """A row of tiles round a helm from angle a0 to a1; up = the tiles stand upright (a diadem)."""
    parts, step = [], (a1 - a0) / count
    for i in range(count):
        a = math.radians(a0 + step * (i + 0.5))
        s, c = math.sin(a), -math.cos(a)
        w = r * math.radians(step) / 2 * 0.94
        z_end = z_top + length if up else z_top - length
        parts.append(tile(f"{prefix}{i}", family, (s * r, c * r, z_top), (s * r, c * r, z_end), w, thick, (-c, s, 0), (s * 0.02, c * 0.02, 0)))
    return parts
