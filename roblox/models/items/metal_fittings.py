"""The small set of fittings each metal brings to a weapon or shield (critic's table, Dec 22).

Purpose: pommel, guard centre, pole collar, shield boss and board trim for the
eight metals that metalwork.py does not hold itself. Light meshes stay simple;
bands, beads, lattice and leaves live in the maps.
Dependencies: metalwork.py, weapon_kit.py, sculpt.py, forge.py, numpy.
Public API: FITTINGS (metal -> {"pommel"|"centre"|"collar"|"boss"|"trim": builder}).
"""
from __future__ import annotations

import math

import numpy as np

import sculpt as S
import weapon_kit as K
from metalwork import RIPPLE as MARK, _facet

FRONT = dict(at=(0, -0.09, 0), rot=(90, 0, 0))  # a boss, on the board
DISC = 0.38  # studs: every boss covers the same opening


def _on_board(r: float, radius: float) -> float:
    """y of a round shield's painted face at distance r from its middle."""
    return -0.05 - 0.05 * (1 - (r / radius) ** 2)


def _around(count: int, start: float = 0.0):
    return np.linspace(0, 2 * math.pi, count, endpoint=False) + start


def _strip(family: str, path, half: float, lift: float, side) -> object:
    """A thin flat band laid along a path."""
    return S.detail(S.forge.sweep("Strip", family, [(-half, -lift), (half, -lift), (half, lift), (-half, lift)], path, side=side))


def _plate(family: str, outline, lift: float, at, rot=(0, 0, 0), dome: float = 0.0) -> object:
    """A small flat shape in the XZ plane, outline as (x, z), rising `lift` (plus `dome` mid) towards -Y."""
    import bmesh
    bm = bmesh.new()
    cx, cz = (sum(p[i] for p in outline) / len(outline) for i in (0, 1))
    low, top = ([bm.verts.new((cx + (x - cx) * k, y, cz + (z - cz) * k)) for x, z in outline] for y, k in ((0.02, 1.0), (-lift, 0.93)))
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((low[i], low[j], top[j], top[i]))
    crown = bm.verts.new((cx, -lift - dome, cz))
    for i in range(len(outline)):
        bm.faces.new((top[i], top[(i + 1) % len(outline)], crown))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return S.detail(S.forge.place(S.forge._object("Plate", bm, family), at=at, rot=rot))


def _leaf(long: float, wide: float, count: int = 9):
    """Outline of a pointed leaf from its root (0, 0) to its tip (0, long)."""
    v = np.linspace(0, 1, count)
    half = wide * np.sin(math.pi * v ** 0.75) ** 0.85
    return [(h, long * t) for h, t in zip(half, v)] + [(-h, long * t) for h, t in list(zip(half, v))[-2:0:-1]]


def _drop(long: float, wide: float, count: int = 12):
    """Outline of a cast droplet: round foot, drawn-out tip."""
    a = np.linspace(0, 2 * math.pi, count * 2, endpoint=False)
    return [(wide * math.sin(t) * math.sin(t / 2) ** 1.6, long * (0.5 + 0.5 * math.cos(t))) for t in a]


def _set_round(make, count: int, r: float, radius: float, start: float = 0.0, lift: float = 0.004) -> list:
    """make(at, rot) placed at `count` points of a circle on the board, each pointing outward."""
    return [_lay(make((r * math.sin(a), _on_board(r, radius) - lift, r * math.cos(a)), (0, math.degrees(a), 0)), radius) for a in _around(count, start)]


def _lay(obj, radius: float) -> object:
    """Bends a flat plate to the board's swell, or its far end would stand too high to bake."""
    turn = S.forge.Matrix.LocRotScale(obj.location, obj.rotation_euler, None)
    base = _on_board(math.hypot(obj.location.x, obj.location.z), radius)
    for v in obj.data.vertices:
        spot = turn @ v.co
        v.co.y += _on_board(math.hypot(spot.x, spot.z), radius) - base
    return obj


def _dome(profile, fine=None, segs: int = 12, family: str = K.BODY) -> list:
    return S.turned("Boss", "Metal", profile, segs, fine_family=family, fine_profile=fine, **FRONT)


def _worked_dome(height: float, relief, region, families, segs: int = 14) -> list:
    """A round boss whose fine face is relief(angle, r) high and painted region(angle, r), r in studs."""
    line = lambda r: height * np.clip(1 - (r / 0.31) ** 2, 0, 1) ** 0.75 + 0.02
    polar = lambda x, z: (np.arctan2(x, z), np.hypot(x, z))
    front = lambda x, z: -0.09 - line(np.hypot(x, z))

    def fine(x, z):
        a, r = polar(x, z)
        return front(x, z) - relief(a, r)
    return S.dish("Boss", "Metal", DISC, front, lambda x, z: -0.08 + 0 * x, (0, 0.35, 0.62, 0.84, 1), segs, fine, None, families,
                  lambda x, z, side: region(*polar(x, z)) if side == 0 else np.zeros(np.shape(x), int), fine=(150, 420))


# Iron: bands crossed and nailed ------------------------------------------------
def _nail(at, size: float, facing: float = 0.0):
    """A square rivet head."""
    return S.detail(S.forge.place(S.lathe("Nail", K.IRON, [(0, 0.6 * size), (size * 0.7, 0.5 * size), (size * 1.3, 0), (size * 1.3, -size), (0, -size)], 4), at=at, rot=(90, 0, facing)))


def iron_pommel(top, size):
    block = [(0, -1.75), (0.95, -1.7), (1.3, -1.35), (1.3, -0.45), (0.9, -0.1), (0, 0.0)]
    parts = _facet("Pommel", K.BODY, [(a * size, top + b * size) for a, b in block], 4, 0.8)
    return [parts, [_nail((0, y * size * 0.74, top - 0.9 * size), 0.028, 0 if y < 0 else 180) for y in (-1, 1)]]


def iron_centre(z, size):
    r, out = size * 1.05, []
    out.append(_facet("Centre", K.IRON, [(0, -0.115), (1.2 * r, -0.1), (1.2 * r, 0.1), (0, 0.115)], 4, at=(0, 0, z), rot=(90, 0, 0)))
    for y in (-1, 1):
        for w in (-1, 1):
            out.append(_strip(K.BODY, [(-r * 0.8, y * 0.112, z - w * r * 0.8), (r * 0.8, y * 0.112, z + w * r * 0.8)], 0.026, 0.012, (w * -0.7, 0, 0.7)))
        out.append(_nail((0, y * 0.125, z), 0.026, 0 if y < 0 else 180))
    return out


def iron_collar(z0, z1, radius, squash):
    r = radius * 1.22
    hoop = S.turned("Collar", "Metal", [(radius, z0), (r, z0 + 0.02), (r, z1 - 0.02), (radius, z1)], 8, squash, fine_family=K.IRON,
                    fine_profile=[(radius, z0), (r, z0 + 0.01), (r, z0 + 0.06), (r * 0.95, z0 + 0.065), (r * 0.95, z1 - 0.065), (r, z1 - 0.06), (r, z1 - 0.01), (radius, z1)])
    return [hoop, [_nail((0, y * r * squash * 0.95, (z0 + z1) / 2), 0.026, 0 if y < 0 else 180) for y in (-1, 1)]]


def iron_boss():
    cone = _dome([(0, 0.25), (0.12, 0.22), (0.27, 0.05), (0.38, 0.03), (0.38, 0.0)], family=K.BODY)
    out = [cone]
    for a in (45, 135):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        line = [(-0.37, 0.035), (-0.27, 0.06), (-0.12, 0.225), (0, 0.255), (0.12, 0.225), (0.27, 0.06), (0.37, 0.035)]
        out.append(_strip(K.IRON, [(c * r, -0.09 - h, s * r) for r, h in line], 0.036, 0.012, (-s, 0, c)))
        out += [_nail((c * r, -0.14, s * r), 0.026) for r in (-0.33, 0.33)]
    return out + [_nail((0, -0.36, 0), 0.032)]


def iron_trim(radius):
    out = []
    for a in (45, 135):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        for way in (-1, 1):
            run = np.linspace(0.36, radius * 0.99, 8)
            out.append(_strip(K.BODY, [(way * c * r, _on_board(r, radius) - 0.008, way * s * r) for r in run], 0.062, 0.016, (-s, 0, c)))
            out += [_nail((way * c * r, _on_board(r, radius) - 0.028, way * s * r), 0.03) for r in (0.55, 0.85, 1.13)]
    return out


# Cold Iron: wedges, staples, a chevron cut --------------------------------------
def cold_pommel(top, size):
    return _facet("Pommel", K.BODY, [(0, top - 2.3 * size), (1.25 * size, top - 0.9 * size), (1.25 * size, top - 0.6 * size), (0.7 * size, top), (0, top)], 4, 0.62)


def cold_centre(z, size):
    r, out = size * 1.25, []
    for y in (-1, 1):
        for k in (0.0, 0.42):  # a doubled chevron
            v = z - r * 0.75 + k * r
            path = [(-r, y * 0.105, v + r * 0.75), (0, y * 0.115, v), (r, y * 0.105, v + r * 0.75)]
            out.append(_strip(MARK if k else K.BODY, path, 0.024, 0.02, (0, 0, 1)))
    wedge = _facet("Centre", K.IRON, [(0, -0.105), (r * 1.1, -0.085), (r * 1.1, 0.085), (0, 0.105)], 4, at=(0, 0, z), rot=(90, 45, 0))
    return [wedge, out]


def cold_collar(z0, z1, radius, squash):
    sleeve = _facet("Collar", K.BODY, [(radius * 1.55, z0), (radius * 1.85, z1 - 0.03), (radius * 1.85, z1)], 4, squash)
    return [sleeve]


def cold_boss():
    wedge = _facet("Boss", K.BODY, [(0, 0.3), (0.3, 0.06), (0.36, 0.045), (0.4, 0.0)], 4, at=(0, -0.09, 0), rot=(90, 45, 0))
    return [wedge]


def cold_trim(radius):
    staples = _set_round(lambda at, rot: _plate(K.BODY, [(-0.03, -0.1), (0.03, -0.1), (0.03, 0.1), (-0.03, 0.1)], 0.02, at, rot), 8, 1.02, radius, math.pi / 8)
    return staples + [_lay(p, radius) for group in _set_pairs(radius) for p in group]


def _set_pairs(radius: float) -> list:
    return [_chevron((0.62 * math.sin(a), _on_board(0.62, radius) - 0.004, 0.62 * math.cos(a)), (0, math.degrees(a), 0)) for a in _around(4)]


def _chevron(at, rot):
    """Two cut wedges meeting in a V that points outward."""
    left = [(0, 0.2), (0, 0.11), (-0.17, -0.06), (-0.17, 0.03)]
    return [_plate(K.BODY, left, 0.022, at, rot), _plate(MARK, [(-x, z) for x, z in reversed(left)], 0.022, at, rot)]


# Crimson steel: poured droplets, no joins ----------------------------------------
def crimson_pommel(top, size):
    line = [(0, -2.4), (0.35, -2.15), (0.95, -1.5), (1.05, -1.05), (0.7, -0.35), (0.55, 0.0), (0, 0.05)]
    smooth = [(0, -2.4), (0.12, -2.34), (0.35, -2.12), (0.7, -1.8), (0.95, -1.45), (1.06, -1.1), (0.98, -0.75), (0.78, -0.42), (0.6, -0.15), (0.55, 0.0), (0, 0.05)]
    return S.turned("Pommel", "Metal", [(a * size, top + b * size) for a, b in line], 9, fine_family=K.BODY, fine_profile=[(a * size, top + b * size) for a, b in smooth])


def crimson_centre(z, size):
    r = size
    bulb = S.turned("Centre", "Metal", [(0, -0.12), (0.7 * r, -0.1), (r, 0), (0.7 * r, 0.1), (0, 0.12)], 10, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.BODY,
                    fine_profile=[(r * math.cos(a), 0.12 * math.sin(a)) for a in np.linspace(-math.pi / 2, math.pi / 2, 15)])
    tails = []
    for y in (-1, 1):  # the cast runs up into the blade
        tails.append(_plate(K.BODY, _drop(0.52, 0.07), 0.012, (0, y * 0.05, z + 0.02), (0, 0, 0 if y < 0 else 180), 0.02))
    return [bulb, tails]


def crimson_collar(z0, z1, radius, squash):
    mid = (z0 + z1) / 2
    bulge = [(radius * (1 + 0.42 * math.sin(t * math.pi) ** 1.3), z0 - 0.06 + (z1 - z0 + 0.06) * t) for t in np.linspace(0, 1, 12)]
    return S.turned("Collar", "Metal", [(radius, z0 - 0.06), (radius * 1.38, mid - 0.03), (radius, z1)], 8, squash, fine_family=K.BODY, fine_profile=bulge)


def crimson_boss():
    phase = lambda a, r: (a / (2 * math.pi) * 9 + 1.3 * (r / DISC) ** 1.2)
    wave = lambda a, r: (0.5 + 0.5 * np.cos(2 * math.pi * phase(a, r))) * np.clip((r - 0.06) / 0.08, 0, 1)
    return _worked_dome(0.22, lambda a, r: 0.022 * wave(a, r), lambda a, r: ((wave(a, r) < 0.25) & (r > 0.12)).astype(int), [K.BODY, K.SUNK])


def crimson_trim(radius):
    long = _set_round(lambda at, rot: _plate(K.BODY, _drop(0.46, 0.085), 0.012, at, rot, 0.012), 8, 0.42, radius)
    short = _set_round(lambda at, rot: _plate(K.BODY, _drop(0.24, 0.05), 0.014, at, rot, 0.016), 8, 0.42, radius, math.pi / 8)
    return long + short


# Mithral: leaves bound with fine wire ---------------------------------------------
def _wire(name, z0, z1, radius, squash=1.0):
    turns = 0.026
    wave = lambda a, z: np.abs(np.sin(math.pi * (z / turns + a / 6.283)))
    return S.tube(name, "Metal", lambda a, z: radius + 0 * z, (z0, z1), 7, squash, lambda a, z: radius - 0.004 + 0.012 * wave(a, z), [K.BODY, K.INK],
                  lambda a, z: (wave(a, z) < 0.3).astype(int), fine=(80, 48))


def mithral_pommel(top, size):
    line = [(0, -2.6), (0.45, -1.9), (0.78, -1.1), (0.5, -0.3), (0, -0.2)]
    bud = S.tube("Pommel", "Metal", lambda a, z: np.interp(z, [top + b * size for _, b in line], [max(r, 0.02) * size for r, _ in line]), [top + b * size for _, b in line], 8, 0.9,
                 lambda a, z: np.interp(z, [top + b * size for _, b in line], [max(r, 0.02) * size for r, _ in line]) * (1 - 0.14 * np.abs(np.cos(1.5 * a)) ** 6), [K.BODY, MARK],
                 lambda a, z: (np.abs(np.cos(1.5 * a)) > 0.93).astype(int))
    return [bud, _wire("Binding", top - 0.42 * size, top + 0.05 * size, 0.6 * size)]


def mithral_centre(z, size):
    out = []
    for y in (-1, 1):
        turn = 0 if y < 0 else 180
        for lean, long in ((-38, 0.3), (38, 0.3), (0, 0.42)):
            out.append(_plate(K.BODY if lean else MARK, _leaf(long, 0.06), 0.012, (0, y * (0.075 if lean else 0.085), z - 0.05), (0, lean if y < 0 else -lean, turn), 0.012))
    knot = S.turned("Centre", "Metal", [(0, -0.105), (0.55 * size, -0.09), (0.7 * size, 0), (0.55 * size, 0.09), (0, 0.105)], 8, at=(0, 0, z - 0.02), rot=(90, 0, 0), fine_family=K.BODY)
    return [knot, out]


def mithral_collar(z0, z1, radius, squash):
    return _wire("Collar", z0, z1, radius * 1.16, squash)


def mithral_boss():
    def leaf(a, r):  # two rings of eight leaves, the inner over the outer
        out, tip = np.zeros(np.shape(r)), np.zeros(np.shape(r))
        for start, r0, r1, turn in ((0, 0.12, 0.37, 0.5), (1, 0.0, 0.24, 0.0)):
            v = np.clip((r - r0) / (r1 - r0), 0, 1)
            k = np.abs((a / (2 * math.pi) * 8 + turn) % 1 - 0.5) * 2
            inside = (k < np.clip(1.15 * (1 - v ** 2.2), 0, 1)) & (r >= r0) & (r <= r1)
            out = np.where(inside, 0.006 + 0.012 * v + 0.006 * np.clip(1 - k / 0.12, 0, 1), out)
            tip = np.where(inside, 1 + start, tip)
        return out, tip
    return _worked_dome(0.15, lambda a, r: leaf(a, r)[0], lambda a, r: leaf(a, r)[1].astype(int), [K.SUNK, MARK, K.BODY])


def mithral_trim(radius):
    leaves = _set_round(lambda at, rot: _plate(K.BODY, _leaf(0.42, 0.085), 0.012, at, rot, 0.014), 12, 0.4, radius)
    ribs = _set_round(lambda at, rot: _plate(MARK, [(-0.008, 0.04), (0.008, 0.04), (0.003, 0.36), (-0.003, 0.36)], 0.03, at, rot), 12, 0.4, radius)
    return leaves + ribs


# Adamantine: a bevelled block, keyed in --------------------------------------------
def _block(name, line, segs, squash=1.0, at=(0, 0, 0), rot=(0, 0, 0), shiny=()):
    """A faceted block whose sloping faces between the listed profile points are polished."""
    parts = _facet(name, K.BODY, line, segs, squash, at, rot)
    hi = parts[1]
    hi["families"] = S.json.dumps([K.BODY, MARK])
    count = len(line)
    ring = lambda v: min(range(count), key=lambda i: abs(math.hypot(line[i][0], 0) - v[0]) + abs(line[i][1] - v[1]))
    for poly in hi.data.polygons:
        pts = [hi.data.vertices[i].co for i in poly.vertices]
        rings = {ring((math.hypot(p.x, p.y / max(squash, 1e-3)), p.z)) for p in pts}
        poly.material_index = int(any({i, i + 1} == rings for i in shiny))
    return parts


def adamantine_pommel(top, size):
    line = [(0, -1.95), (0.7, -1.95), (1.25, -1.45), (1.25, -0.75), (0.7, -0.1), (0, -0.1)]
    return _block("Pommel", [(a * size, top + b * size) for a, b in line], 6, 0.82, shiny=(1, 3))


def adamantine_centre(z, size):
    r = size * 1.3
    return _block("Centre", [(0, -0.13), (0.6 * r, -0.13), (1.15 * r, -0.08), (1.15 * r, 0.08), (0.6 * r, 0.13), (0, 0.13)], 4, at=(0, 0, z), rot=(90, 0, 0), shiny=(1, 3))


def adamantine_collar(z0, z1, radius, squash):
    r = radius
    return _block("Collar", [(r * 1.05, z0 - 0.02), (r * 1.5, z0 + 0.06), (r * 1.5, z1 - 0.05), (r * 1.2, z1)], 8, squash, shiny=(0, 2))


def adamantine_boss():
    return _block("Boss", [(0, 0.2), (0.15, 0.2), (0.32, 0.075), (0.39, 0.06), (0.39, 0.0)], 6, at=(0, -0.09, 0), rot=(90, 0, 0), shiny=(1,))


def adamantine_trim(radius):
    key = [(-0.06, 0.0), (0.06, 0.0), (0.13, 0.3), (-0.13, 0.3)]  # a dovetail, wider at the far end
    tail = [(-0.13, 0.62), (0.13, 0.62), (0.06, 0.92), (-0.06, 0.92)]
    inlay = [(-0.075, 0.0), (0.075, 0.0), (0.075, 0.64), (-0.075, 0.64)]
    out = _set_round(lambda at, rot: _plate(K.BODY, inlay, 0.018, at, rot), 6, 0.36, radius)
    for shape, lift in ((key, 0.024), ([(x, z - 0.3) for x, z in tail], 0.024)):
        out += _set_round(lambda at, rot, shape=shape, lift=lift: _plate(MARK, shape, lift, at, rot), 6, 0.36, radius)
    return out


# Silver: a fluted fan and a small crescent ------------------------------------------
def _moon(r: float, at, rot, family: str = K.BODY) -> object:
    """The crescent as a ribbon, so its hollow side stays open."""
    path = [(r * 0.8 * math.sin(a), 0, -r * 0.8 * math.cos(a)) for a in np.linspace(-2.2, 2.2, 21)]
    size = [(max(0.05, math.cos(a / 2.2 * math.pi / 2)), 1) for a in np.linspace(-2.2, 2.2, 21)]
    moon = S.forge.sweep("Moon", family, [(-0.02, -r * 0.24), (0.02, -r * 0.24), (0.02, r * 0.24), (-0.02, r * 0.24)], path, [(1, s) for s, _ in size], side=(0, 1, 0))
    return S.detail(S.forge.place(moon, at=at, rot=rot))


def silver_pommel(top, size):
    r = size * 1.25
    line = [(0, -0.06), (0.75 * r, -0.075), (r, -0.03), (r, 0.03), (0.75 * r, 0.075), (0, 0.06)]
    z = top - r * 0.92
    out = [S.turned("Pommel", "Metal", line, 14, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.BODY)]
    return out + [_moon(r * 0.62, (0, y * 0.074, z), (0, 0, 0), K.INK) for y in (-1, 1)]


def silver_centre(z, size):
    r = size * 1.1
    disc = S.turned("Centre", "Metal", [(0, -0.11), (0.8 * r, -0.1), (r, -0.06), (r, 0.06), (0.8 * r, 0.1), (0, 0.11)], 12, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.INK)
    return [disc, [_moon(r * 0.85, (0, y * 0.112, z), (0, 0, 0)) for y in (-1, 1)]]


def silver_collar(z0, z1, radius, squash):
    line = lambda z: np.interp(z, (z0, z1 - 0.03, z1), (radius * 1.02, radius * 1.42, radius * 1.42))
    flute = lambda a: np.abs(np.cos(a * 5))
    return S.tube("Collar", "Metal", lambda a, z: line(z), (z0, z1 - 0.03, z1), 9, squash, lambda a, z: line(z) * (1 - 0.13 * (1 - flute(a)) * (z < z1 - 0.03)), [K.BODY, K.INK],
                  lambda a, z: ((flute(a) < 0.12) & (z < z1 - 0.03)).astype(int))


def silver_boss():
    k = lambda a: np.abs((a / (2 * math.pi) * 14) % 1 - 0.5) * 2
    on = lambda r: (r > 0.1) & (r < 0.33)
    boss = _worked_dome(0.17, lambda a, r: np.where(on(r), -0.02 * np.sqrt(np.clip(1 - k(a) ** 2, 0, 1)), 0), lambda a, r: np.where(on(r) & (k(a) > 0.86) | (np.abs(r - 0.335) < 0.008), 1, 0), [K.BODY, K.INK])
    return [boss, _moon(0.085, (0, -0.29, 0), (0, 0, 0), K.INK)]


def silver_trim(radius):
    """Four fans of flutes opening towards the rim, a crescent over each."""
    out = []
    for quarter in _around(4):
        for i in range(5):
            a = quarter + (i - 2) * 0.17
            long = 0.5 - 0.05 * abs(i - 2)
            flute = [(-0.02, 0.0), (0.02, 0.0), (0.062, long - 0.05), (0.035, long), (-0.035, long), (-0.062, long - 0.05)]
            at = (0.42 * math.sin(a), _on_board(0.42, radius) - 0.004, 0.42 * math.cos(a))
            out.append(_lay(_plate(K.BODY, flute, 0.014, at, (0, math.degrees(a), 0), 0.01), radius))
        out.append(_moon(0.1, (1.06 * math.sin(quarter), _on_board(1.06, radius) - 0.01, 1.06 * math.cos(quarter)), (0, math.degrees(quarter), 0)))
    return out


# Gold: straight rays and one row of beads -------------------------------------------
def _bead(at, r: float, family: str = K.BODY):
    return S.stud(at, r, family)


def gold_pommel(top, size):
    r = size * 1.25
    z = top - r * 0.92
    line = [(0, -0.05), (0.8 * r, -0.07), (r, -0.035), (r, 0.035), (0.8 * r, 0.07), (0, 0.05)]
    out = [S.turned("Pommel", "Metal", line, 14, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.IRON)]
    for y in (-1, 1):
        turn = 0 if y < 0 else 180
        out += [_plate(K.BODY, [(-0.02, 0.25 * r), (0.02, 0.25 * r), (0, 0.82 * r)], 0.014, (0, y * 0.058, z), (0, math.degrees(a), turn)) for a in _around(10)]
        out.append(S.stud((0, y * 0.056, z), 0.045, K.BODY, turn))
    return out


def gold_centre(z, size):
    r = size * 1.15
    disc = S.turned("Centre", "Metal", [(0, -0.115), (0.8 * r, -0.1), (r, -0.06), (r, 0.06), (0.8 * r, 0.1), (0, 0.115)], 12, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.IRON)
    out = [disc]
    for y in (-1, 1):
        turn = 0 if y < 0 else 180
        out += [_plate(K.BODY, [(-0.022, 0.3 * r), (0.022, 0.3 * r), (0, 0.98 * r)], 0.014, (0, y * 0.104, z), (0, math.degrees(a), turn)) for a in _around(8)]
        out.append(S.stud((0, y * 0.108, z), 0.045, K.BODY, turn))
    return out


def gold_collar(z0, z1, radius, squash):
    r = radius * 1.24
    hoop = S.turned("Collar", "Metal", [(radius, z0), (r, z0 + 0.02), (r, z1 - 0.02), (radius, z1)], 8, squash, fine_family=K.IRON)
    beads = [S.detail(S.forge.place(S.lathe("Bead", K.BODY, [(0, 0.026), (0.02, 0.018), (0.028, 0), (0.028, -0.02), (0, -0.02)], 12),
                                    at=(r * 0.97 * math.sin(a), -r * 0.97 * squash * math.cos(a), (z0 + z1) / 2), rot=(90, 0, math.degrees(a)))) for a in _around(10)]
    return [hoop, beads]


def gold_boss():
    k = lambda a: np.abs((a / (2 * math.pi) * 12) % 1 - 0.5) * 2
    ray = lambda a, r: (k(a) < 0.95 * (1 - (r - 0.1) / 0.2)) & (r < 0.3) | (r < 0.1)
    bead = lambda a, r: np.hypot((k((a * 2)) / 2) * (2 * math.pi * 0.34 / 24), r - 0.34) / 0.024
    return _worked_dome(0.2, lambda a, r: np.where(ray(a, r), 0.012, 0) + 0.02 * np.sqrt(np.clip(1 - bead(a, r) ** 2, 0, 1)), lambda a, r: np.where(ray(a, r) | (bead(a, r) < 1), 0, 1), [K.BODY, K.IRON])


def gold_trim(radius):
    ray = lambda long, half: (lambda at, rot: _plate(K.BODY, [(-half, 0.0), (half, 0.0), (0.004, long), (-0.004, long)], 0.018, at, rot, 0.006))
    out = _set_round(ray(0.72, 0.06), 8, 0.4, radius) + _set_round(ray(0.42, 0.045), 8, 0.4, radius, math.pi / 8)
    return out + [_bead((r * math.sin(a), _on_board(r, radius) - 0.004, r * math.cos(a)), 0.034) for r in (1.16,) for a in _around(32)]


# Platinum: lattice over dark cloth, one stone in prongs ------------------------------
STONE = "Gem#BFD0E8~r0.4~h0~s0.3"


def _stone(name, radius, height, at, rot, segs: int = 8) -> list:
    cut = [(0, height), (radius * 0.6, height), (radius, height * 0.45), (radius, 0.0)]
    return [S.forge.place(S._tag(S.lathe(name, family, cut, segs), layer), at, rot) for layer, family in (("lo", "Silver"), ("hi", STONE))]


def _prongs(radius: float, height: float, at, facing: float, count: int = 4) -> list:
    out = []
    way = -1 if facing == 0 else 1
    for a in _around(count, math.pi / 4):
        x, z = radius * math.sin(a), radius * math.cos(a)
        path = [(at[0] + x * k, at[1] + way * h, at[2] + z * k) for k, h in ((1.02, 0.0), (1.02, height * 0.45), (0.66, height * 1.05))]
        out.append(_strip(K.BODY, path, 0.014, 0.014, (math.cos(a), 0, -math.sin(a))))
    return out


def platinum_pommel(top, size):
    line = [(0, -1.75), (0.55, -1.7), (1.0, -1.15), (1.0, -0.8), (0.55, -0.1), (0, -0.05)]
    lattice = lambda a, z: np.maximum(*(np.abs((a / (2 * math.pi) * 6 + w * (z - top) / size * 0.9) % 1 - 0.5) * 2 for w in (1, -1))) < 0.7
    shape = lambda a, z: np.interp(z, [top + b * size for _, b in line], [max(r, 0.02) * size for r, _ in line])
    return S.tube("Pommel", "Metal", shape, [top + b * size for _, b in line], 8, 0.9, lambda a, z: shape(a, z) - 0.01 * lattice(a, z) * (shape(a, z) > 0.6 * size), [K.BODY, K.INK],
                  lambda a, z: (lattice(a, z) & (shape(a, z) > 0.6 * size)).astype(int))


def platinum_centre(z, size):
    seat = S.turned("Centre", "Metal", [(0, -0.1), (0.95 * size, -0.085), (size, 0), (0.95 * size, 0.085), (0, 0.1)], 10, at=(0, 0, z), rot=(90, 0, 0), fine_family=K.BODY)
    out = [seat]
    for y, turn in ((-1, 0), (1, 180)):
        out.append(_stone(f"Stone{turn}", 0.6 * size, 0.06, (0, y * 0.09, z), (90, 0, turn), 6))
        out.append(_prongs(0.6 * size, 0.06, (0, y * 0.09, z), turn))
    return out


def platinum_collar(z0, z1, radius, squash):
    r = radius * 1.24
    hole = lambda a, z: (np.maximum(*(np.abs((a / (2 * math.pi) * 8 + w * (z - z0) / 0.11) % 1 - 0.5) * 2 for w in (1, -1))) < 0.68) & (z > z0 + 0.03) & (z < z1 - 0.03)
    return S.tube("Collar", "Metal", lambda a, z: r + 0 * z, (z0, z1), 8, squash, lambda a, z: r - 0.012 * hole(a, z), [K.BODY, K.INK], lambda a, z: hole(a, z).astype(int))


def platinum_boss():
    cell = lambda a, r: np.maximum(*(np.abs((a / (2 * math.pi) * 14 + w * r / 0.14) % 1 - 0.5) * 2 for w in (1, -1))) < 0.7
    hole = lambda a, r: cell(a, r) & (r > 0.13) & (r < 0.32)
    dome = _worked_dome(0.15, lambda a, r: np.where(hole(a, r), -0.014, 0), lambda a, r: hole(a, r).astype(int), [K.BODY, K.INK])
    return [dome, _stone("Stone", 0.1, 0.075, (0, -0.25, 0), (90, 0, 0)), _prongs(0.1, 0.075, (0, -0.25, 0), 0)]


def platinum_trim(radius):
    """A ring of lattice laid over a dark cloth band."""
    out, inner, outer = [], 0.42, 0.78
    for a in _around(48):
        b = a + 2 * math.pi / 48
        mid = (a + b) / 2
        out.append(_strip(K.INK, [(r * math.sin(mid), _on_board(r, radius) + 0.004, r * math.cos(mid)) for r in (inner, outer)], outer * math.pi / 48 * 1.04, 0.01, (math.cos(mid), 0, -math.sin(mid))))
        for r in (inner, outer):
            path = [(r * math.sin(t), _on_board(r, radius) - 0.012, r * math.cos(t)) for t in (a, b)]
            out.append(_strip(K.BODY, path, 0.018, 0.014, (math.sin(mid), 0, math.cos(mid))))
    for a in _around(18):
        for way in (-1, 1):
            turn = way * 2 * math.pi / 18
            path = [((inner + (outer - inner) * t) * math.sin(a + turn * t), _on_board(inner + (outer - inner) * t, radius) - 0.01, (inner + (outer - inner) * t) * math.cos(a + turn * t)) for t in np.linspace(0, 1, 5)]
            out.append(_strip(K.BODY, path, 0.012, 0.012, (math.cos(a), 0, -math.sin(a))))
    return out


FITTINGS = {
    metal: {piece: globals()[f"{key}_{piece}"] for piece in ("pommel", "centre", "collar", "boss", "trim")}
    for metal, key in {"Iron": "iron", "ColdIron": "cold", "CrimsonSteel": "crimson", "Mithral": "mithral", "Adamantine": "adamantine", "Silver": "silver", "Gold": "gold", "Platinum": "platinum"}.items()}
