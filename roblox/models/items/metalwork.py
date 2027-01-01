"""How each metal is worked on a weapon: its surface and its small set of shared fittings.

Purpose: one weapon shape, many smiths. The outline, reach and grip never
change; a metal brings its own surface (beaten, plated, knapped) and swaps the
pommel, guard centre, pole collar and shield boss. Baked in, so a metal version
needs no tint mesh and no extra parts. The crafts follow the owner's document
"Forged armour: smithing identity per metal". Copper, Steel and Obsidian are
here; the other eight are in metal_faces.py and metal_fittings.py.
Dependencies: sculpt.py, weapon_kit.py, metal_faces.py, metal_fittings.py, numpy.
Public API: CRAFTS, work(builder, metal), current(), surface(), pommel(), guard_centre(), collar(), boss(), trim(), engraved(), ridged().
"""
from __future__ import annotations

import json
import math

import numpy as np

import metal_faces
import sculpt as S

_metal: str | None = None

# Each craft names what replaces the neutral families of weapon_kit.py.
CRAFTS = {
    # beaten cold from sheet: round dimples, rolled edges, verdigris in the recesses only
    "Copper": dict(body="Steel#E09468~r0.85~h0.1", edge="Steel#FFC8A2~r0.55~w0~h0", sunk="Steel#6E9C88~r1.5~h0.1", ink="Steel#5C8C7A~r1.6~w0~h0",
                   temper="Steel#E8A47C~r0.7~w0~h0", fitting="Steel#C07E56~r0.9~h0.1", light="Copper", bind="Leather#7A5F50"),
    # plated, tempered, polished: a crisp keel, straight scratches, bright and clean
    "Steel": dict(body="Steel#DCE7F8~r0.55~h0", edge="Silver#F2F7FF~r0.8~w0~h0", sunk="Steel#CAD0DA~r0.7~h0", ink="Steel#4A4E58~r1~w0~h0",
                  temper="Steel#C8D6EA~r0.75~w0~h0", fitting="Steel#C8CED8~r0.6~h0", light="Steel", bind="Leather#4A4240", mark="Silver#BCCADC~r0.7~w0~h0"),
    # glass, never forged: flakes struck off both edges, held by cord in dark iron
    "Obsidian": dict(body="Vellum#1E1C26~r0.3~w1~h0", edge="Vellum#3A3744~r0.45~w0~h0", sunk="Vellum#16141C~r0.35~w1~h0", ink="Leather#8A7860~r1",
                     temper="Vellum#1A1822~r0.35~w1~h0", fitting="Steel#76706A~r1.1~h0.2", light="Obsidian", bind="Cloth#8A7658"),
    # drawn out of the bar: dark forge skin, bright where it is worn
    "Iron": dict(body="Steel#747170~r1.3~h0.25", edge="Silver#D4DAE2~r0.9~w0~h0", sunk="Steel#5A5654~r1.4", ink="Steel#3A3634~r1.4~w0",
                 temper="Steel#A09C98~r1~w0~h0", fitting="Steel#5E5A58~r1.4~h0.3~w1.6", light="Steel", bind="Leather#7A5F50", mark="Steel#A8A4A0~r1~h0"),
    # cut and filed without fire: matte frost grey
    "ColdIron": dict(body="Steel#D8E4EC~r1.6~h0", edge="Silver#E4F0FA~r0.9~w0~h0", sunk="Steel#8A98A4~r1.7~h0", ink="Steel#56626C~r1.7~w0~h0",
                     temper="Steel#D8E4EC~r1.6~h0", fitting="Steel#A0AEB8~r1.7~h0", light="Steel", bind="Leather#4A4240", mark="Silver#E8F2FA~r1.4~w0~h0"),
    # cast in one piece: a lacquer-like red metal, near black in the hollows
    "CrimsonSteel": dict(body="Steel#B4424C~r0.6~h0", edge="Steel#D66A66~r0.6~w0~h0", sunk="Steel#5C1E28~r0.6~w0~h0", ink="Steel#2A0E14~r0.6~w0~h0",
                         temper="Steel#B8404A~r0.5~h0", fitting="Steel#7E2832~r0.55~h0", light="Steel", bind="Leather#3A2A2C"),
    # leaf on leaf: the palest and slimmest
    "Mithral": dict(body="Platinum#EAF4FF~r0.9~h0", edge="Silver#F4FAFF~r0.9~w0~h0", sunk="Platinum#A8BCCC~r0.8~h0", ink="Platinum#7C90A2~r0.9~w0~h0",
                    temper="Platinum#EAF4FF~r0.9~h0", fitting="Platinum#C2D4E2~r0.7~h0", light="Silver", bind="Leather#5A5660", mark="Platinum#D8E8F6~r0.8~w0~h0"),
    # ground from a block: matte green-black, only the bevels shine
    "Adamantine": dict(body="Steel#42604F~r1.7~h0.1", edge="Steel#C4E0D0~r0.5~w0~h0", sunk="Steel#38504A~r1.6~h0", ink="Steel#22302C~r1.5~w0~h0",
                       temper="Steel#42604F~r1.7~h0.1", fitting="Steel#3C5648~r1.5~h0.1", light="Steel", bind="Leather#3A3A34", mark="Steel#7AAE92~r0.4~w0~h0"),
    # chased and inlaid with black
    "Silver": dict(body="Platinum#CCE0FF~r0.4~h0", edge="Silver#F4FAFF~r0.9~w0~h0", sunk="Platinum#98A8C0~r0.5~h0", ink="Steel#101016~r1.3~w0~h0",
                   temper="Platinum#CCE0FF~r0.4~h0", fitting="Platinum#BCCEE8~r0.45~h0", light="Silver", bind="Leather#33303A"),
    # laid over dark steel, which stays bare at the edge and the joints
    "Gold": dict(body="Gold#FFF0C8~r0.75~h0.1~w0.3", edge="Steel#A4A6AE~r0.6~w0~h0", sunk="Steel#5A5A62~r0.9~h0", ink="Steel#3A3A42~r0.9~w0~h0",
                 temper="Steel#5E5E66~r0.8~w0~h0", fitting="Steel#62626A~r0.9~h0", light="Gold", bind="Leather#4A3A30", mark="Steel#5A5A62~r0.85~w0~h0"),
    # white satin over dark cloth
    "Platinum": dict(body="Platinum#F6FBFF~r1.4~h0", edge="Silver#F4FAFF~r0.9~w0~h0", sunk="Platinum#C8C6C0~r1.3~h0", ink="Cloth#2A2838~w0",
                     temper="Platinum#F6FBFF~r1.4~h0", fitting="Platinum#E8E4DC~r1.2~h0", light="Silver", bind="Leather#2E2C38"),
}
RIPPLE = "Vellum#3A3744~r0.45~w0~h0"  # the pale edge of a struck flake
GLASS = "Vellum#1A1820~r0.16~w1.6~h0"  # cut pieces of it: pommel, tile, boss
SHELL = "Vellum#121018~r0.12~w1.6~h0"  # its glass: near black, wet-bright, no brown


def current() -> str | None:
    return _metal


def engraved() -> bool:
    """Whether a weapon's own graving still shows: the other metals carry their own pattern there."""
    return _metal in (None, "Steel", "Copper", "Obsidian")


def ridged() -> bool:
    """Whether a blade keeps the crisp middle ridge of the plain model."""
    return _metal in (None, "Steel", "Copper", "Iron")


def _swap(text: str, craft: dict, brass: bool = False) -> str:
    import weapon_kit as K
    if brass and text.startswith("Brass"):  # a hilt cast in brass on the plain model is the smith's own metal here
        return craft["ink" if "#3A3026" in text else "fitting"]
    exact = {K.BODY: "body", K.EDGE: "edge", K.SUNK: "sunk", K.INK: "ink", K.TEMPER: "temper", K.IRON: "fitting", RIPPLE: "mark"}
    if text in exact:
        return craft.get(exact[text], text)
    return craft["body"] if text.startswith("Metal") else text


def work(builder, metal: str, brass: bool = False):
    """The same weapon as one metal's smith would make it. brass: its brass hilt is made of that metal too."""
    def built():
        global _metal
        _metal = metal
        try:
            parts = S._flat(builder())
        finally:
            _metal = None
        craft = CRAFTS[metal]
        for obj in parts:
            was = json.loads(obj["families"])
            now = [_swap(f, craft, brass) for f in was]
            if obj["layer"] == "lo":  # one untinted mesh: the metal is in the maps
                now = [craft["light"] if f.startswith("Metal") or brass and f.startswith("Brass") else f for f in was]
            elif was != now and not obj.get("worked"):
                if metal == "Copper":
                    _dent(obj)
                elif metal == "Obsidian" and obj.get("head"):
                    _knap(obj)
                elif metal in metal_faces.FACES and obj.get("head"):
                    now = _pattern(obj, metal, craft)
            obj["families"] = json.dumps(now)
        return parts
    built.__doc__ = builder.__doc__
    return built


def _cells(x, z, size: float, seed: int = 3):
    """Distance to the nearest hammer blow, over the blow's radius (0 centre .. 1 rim)."""
    grid = np.random.default_rng(seed).random((64, 64, 2)) * 0.55 + 0.22
    x, z = np.asarray(x) / size + 40, np.asarray(z) / size + 40
    i, j = np.floor(x).astype(int), np.floor(z).astype(int)
    best = np.full(np.broadcast(x, z).shape, 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            g = grid[(i + a) % 64, (j + b) % 64]
            best = np.minimum(best, np.hypot(x - i - a - g[..., 0], z - j - b - g[..., 1]))
    return np.clip(best / 0.62, 0, 1)


def _dent(obj, size: float = 0.1, depth: float = 0.008, tip: float | None = None) -> None:
    """Hammer dimples on a fine mesh that has no surface function of its own. tip = the x where a pick has thinned out:
    the dimples fade towards it."""
    mesh = obj.data
    co, no = np.empty(len(mesh.vertices) * 3), np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", co)
    mesh.vertices.foreach_get("normal", no)
    co, no = co.reshape(-1, 3), no.reshape(-1, 3)
    away = _cells(co[:, 0] + 0.7 * co[:, 1], co[:, 2] + 0.7 * co[:, 1], size)
    if tip:
        depth = depth * np.clip((tip - np.abs(co[:, 0])) / 0.5, 0.12, 1)
    mesh.vertices.foreach_set("co", (co - no * (depth * (1 - away ** 2))[:, None]).ravel())
    mesh.update()


def _knap(obj, size: float = 0.15, depth: float = 0.03) -> None:
    """Struck glass: hollow shells side by side, meeting in sharp ridges. For heads that have no edge to chip from."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for _ in range(9):
        long = [e for e in bm.edges if e.calc_length() > 0.016]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bm.to_mesh(obj.data)
    bm.free()
    thin = obj.name.startswith("Flange")
    _dent(obj, 0.13 if thin else size, 0.011 if thin else depth, tip=1.1 if obj.name.startswith(("Spike", "Chisel")) else None)


HAMMER_WAIST = (-0.22, 0.25)  # along a hammer's head, between the crowned face and the peen


def _pattern(obj, metal: str, craft: dict) -> list[str]:
    """The metal's surface on the flat sides of a forged bar (pick, hammer): returns its new families."""
    import bmesh
    import weapon_kit as K
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    waisted = obj.name.startswith("Head")  # a hammer: the pattern fills its waist and leaves the face and the peen clean
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=2, use_grid_fill=True)
    if waisted:
        for _ in range(4):  # until the pattern's edges read as lines
            long = [e for e in bm.edges if e.calc_length() > 0.009]
            if long:
                bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bm.normal_update()
    bm.verts.ensure_lookup_table()
    co, no = (np.array([getattr(v, k)[:] for v in bm.verts]) for k in ("co", "normal"))
    slot = np.round((co[:, 0] - co[:, 0].min()) / 0.04).astype(int)  # the bar's own middle and width, slice by slice
    top, low = (np.full(slot.max() + 1, v) for v in (-9.0, 9.0))
    np.maximum.at(top, slot, co[:, 2])
    np.minimum.at(low, slot, co[:, 2])
    wide = np.maximum((top - low)[slot] / 2, 0.01)
    run = np.abs(co[:, 0])
    inside = np.ones(len(co))
    if waisted:
        start, end = HAMMER_WAIST
        run = np.clip(co[:, 0] - start, 0, end - start)
        inside = np.clip(np.minimum(co[:, 0] - start, end - co[:, 0]) / 0.03, 0, 1)
    lat = co[:, 2] - (top + low)[slot] / 2
    spot = metal_faces.Spot(run, run / run.max() * (0.6 if waisted else 1), lat, wide, wide - np.abs(lat) + 0.03, 0 * run + 0.05, 0.05, coarse=True)
    height, mark = metal_faces.FACES[metal](spot)
    flat = np.clip((np.abs(no[:, 1]) - 0.6) / 0.3, 0, 1) * inside
    for v, move in zip(bm.verts, np.broadcast_to(height, run.shape) * flat):
        v.co += v.normal * float(move)
    paint = np.where(flat > 0.5, mark, 0)
    for face in bm.faces:
        kinds = [int(paint[v.index]) for v in face.verts]
        face.material_index = max(set(kinds), key=kinds.count)
    bm.to_mesh(obj.data)
    bm.free()
    return [_swap(f, craft) for f in K.STEEL_FAMILIES]


def _blows(x, z):
    """0..1 depth of overlapping hammer blows of two sizes, in no rows."""
    x, z = np.asarray(x), np.asarray(z)
    wx, wz = x + 0.09 * (S.noise(x, z, 5, 21) - 0.5), z + 0.13 * (S.noise(x, z, 4, 22) - 0.5)
    turn = 0.87 * wx + 0.5 * wz, 0.87 * wz - 0.5 * wx
    large, small = 1 - _cells(*turn, 0.19, 5) ** 2, 1 - _cells(wx + 0.4 * wz, wz - 0.4 * wx, 0.085, 6) ** 2
    here = S.noise(x, z, 6, 23)
    return np.maximum(large * np.clip(0.4 + here, 0, 1), 0.55 * small * (here < 0.5))


def _big_chips(along, near, half, full, thick: float, pitch: float):
    """A few shells struck from the edge: each a true hollow with one sharp curved rim; the spine stays whole."""
    k = along / pitch + 0.16 * np.sin(along * 2.3 + 1)
    cell = np.floor(k)
    off = (k - cell - 0.5) * 2
    reach = half * (0.8 + 0.14 * np.modf(np.abs(np.sin(cell * 12.9898) * 43758.5))[0])
    bow = reach * np.sqrt(np.clip(1 - off ** 2, 0, 1))  # the shell's outline, a half ellipse on the edge
    deep = np.clip(near / np.maximum(bow, 1e-4), 0, 1)
    hollow = np.where(near < bow, np.sin(math.pi * deep ** 1.9) * (1 - 0.35 * off), 0)  # steep at the rim, leaning up the blade
    return -0.5 * np.maximum(full, 0.75 * thick) * hollow * (1 - off ** 4), np.full(np.shape(k), 6)


def surface(x, z, along, near, half, full, thick: float, pitch: float = 0.21, spot=None):
    """(height change, extra region) of a blade's face. x, z in studs; along =
    distance up the edge, near = distance in from it, half = the reach of a
    flake; full = the plain half thickness there; pitch = length of one obsidian chip. Region: 0 none, 5 = ripple or second tone, 6 = black glass.
    spot = the same point in metal_faces.py's frame."""
    none = np.zeros(np.shape(x), int)
    if _metal in metal_faces.FACES and spot is not None:
        return metal_faces.FACES[_metal](spot)
    if _metal == "Copper":
        return -np.minimum(0.0045, 0.2 * full) * _blows(x, z) * np.clip(near / 0.05 - 0.6, 0, 1), none
    if _metal == "Obsidian":
        if spot is not None and metal_faces.slender(spot):  # a blade is struck in a few big calm chips, an axe bit in many
            return _big_chips(along, near, half, full, thick, max(pitch, 0.42))
        k = (along - 0.7 * near) / pitch + 0.25 * np.sin(along * 5.1) + 0.12 * np.sin(along * 13.7)
        cell = np.floor(k)
        off = (k - cell - 0.5) * 2  # -1..1 across one flake
        reach = half * (0.8 + 0.35 * np.modf(np.abs(np.sin(cell * 12.9898) * 43758.5))[0])
        deep = np.clip(near / np.maximum(reach, 1e-4), 0, 1)
        ring = np.hypot(off * pitch / 2, near)  # rings spread from where the blow fell
        wave = np.sin(ring * 95 + cell * 2)
        height = -0.42 * full * (1 - off ** 2) * np.sin(math.pi * deep ** 0.6) + 0.0016 * wave * (deep < 0.95)
        return height, np.where((wave > 0.9) & (deep < 0.75) & (off ** 2 < 0.7), 5, 0)
    return 0.0, none


# --------------------------------------------------------------------------
# Fittings. Each returns light and fine parts, or `plain` when no metal is set.
# --------------------------------------------------------------------------
def _iron():
    import weapon_kit as K
    return K.IRON, K.BODY


def _facet(name: str, family: str, profile, segs: int, squash: float = 1.0, at=(0, 0, 0), rot=(0, 0, 0)) -> list:
    """Cut or knapped: as flat-sided in the fine mesh as in the light one."""
    return [S.forge.place(S._tag(S.lathe(name, family, profile, segs, squash), layer), at, rot) for layer in ("lo", "hi")]


def _wrap(name: str, z0: float, z1: float, radius: float, squash: float = 1.0, turns: float = 0.035) -> list:
    """Cord lashed round a joint."""
    cord = CRAFTS["Obsidian"]["bind"]
    shape = lambda a, z: radius * (1 + 0.12 * np.sin(math.pi * np.clip((z - z0) / (z1 - z0), 0, 1)))
    return S.tube(name, "Cloth", shape, (z0, (z0 + z1) / 2, z1), 7, squash, lambda a, z: shape(a, z) - 0.004 + 0.011 * np.abs(np.sin(math.pi * (z / turns + a / 6.283))), [cord, "Cloth#5A4A36"],
                  lambda a, z: (np.abs(np.sin(math.pi * (z / turns + a / 6.283))) < 0.3).astype(int), fine=(80, 48))


def _own(piece: str):
    """The fitting another metal brings, or None."""
    import metal_fittings as F
    return F.FITTINGS.get(_metal, {}).get(piece)


def pommel(top: float, size: float, plain):
    """Hangs from z = top. Copper: a beaten disc; Steel: an eight-sided plummet; Obsidian: a caged shard."""
    iron, body = _iron()
    if _metal == "Copper":
        r = size * 1.3
        half = [(0, 0.025), (0.55 * r, 0.035), (0.8 * r, 0.05), (0.86 * r, 0.075), (0.95 * r, 0.075), (r, 0.045)]
        return S.turned("Pommel", "Metal", [(0, -0.05), (0.88 * r, -0.07), (r, -0.03), (r, 0.03), (0.88 * r, 0.07), (0, 0.05)], 14, at=(0, 0, top - r * 0.95), rot=(90, 0, 0), fine_family=body,
                        fine_profile=[(a, -b) for a, b in half] + [(a, b) for a, b in reversed(half)])
    if _metal == "Steel":
        cut = [(0, -2.15), (0.4, -2.1), (1.05, -1.25), (1.05, -1.05), (0.55, -0.3), (0.62, -0.2), (0.62, 0.0), (0, 0.1)]
        return _facet("Pommel", body, [(a * size, top + b * size) for a, b in cut], 8)
    if _metal == "Obsidian":
        shard = _facet("Pommel", GLASS, [(0, top - 2.5 * size), (0.62 * size, top - 1.75 * size), (0.98 * size, top - 1.0 * size), (0.6 * size, top - 0.2 * size), (0, top)], 6, 0.8)
        return [shard, _wrap("Lashing", top - 0.62 * size, top + 0.12 * size, 0.82 * size, 0.85)]
    return _own("pommel")(top, size) if _own("pommel") else plain


def guard_centre(z: float, size: float) -> list:
    """What sits where blade and guard cross, seen from both faces."""
    iron, body = _iron()
    turn = dict(at=(0, 0, z), rot=(90, 0, 0))
    if _metal == "Copper":
        r = size
        return S.turned("Centre", "Metal", [(0, -0.12), (0.8 * r, -0.1), (r, -0.07), (r, 0.07), (0.8 * r, 0.1), (0, 0.12)], 12, fine_family=body,
                        fine_profile=[(0, -0.13), (0.3 * r, -0.12), (0.7 * r, -0.085), (0.78 * r, -0.105), (0.92 * r, -0.105), (r, -0.07), (r, 0.07), (0.92 * r, 0.105), (0.78 * r, 0.105), (0.7 * r, 0.085), (0.3 * r, 0.12), (0, 0.13)], **turn)
    if _metal == "Steel":  # a keeled lozenge
        return _facet("Centre", body, [(0, -0.15), (1.25 * size, -0.06), (1.25 * size, 0.06), (0, 0.15)], 4, at=(0, 0, z), rot=(90, 45, 0))
    if _metal == "Obsidian":
        tile = _facet("Centre", GLASS, [(0, -0.14), (0.55 * size, -0.125), (size, -0.07), (size, 0.07), (0.55 * size, 0.125), (0, 0.14)], 7, 1.15, **turn)
        lace = [S.detail(S.forge.sweep(f"Lace{i}", CRAFTS["Obsidian"]["bind"], [(math.cos(a) * 0.016, math.sin(a) * 0.016) for a in np.linspace(0, 6.28, 8, endpoint=False)],
                                       [(-w * size, y * 0.085, z - size), (0, y * 0.145, z), (w * size, y * 0.085, z + size)], side=(0, 1, 0))) for i, (w, y) in enumerate(((1, 1), (-1, 1), (1, -1), (-1, -1)))]
        return [tile, lace]
    return _own("centre")(z, size) if _own("centre") else []


# A katana's guard plate by metal: (corners, how far they stand out, turn in degrees); "petals" swell softly, "sides" are cut straight.
TSUBA = {"Copper": ("petals", 4, 0.1, 45), "Steel": ("sides", 8, 1, 22.5), "Obsidian": ("sides", 7, 1, 0), "Iron": ("sides", 4, 0.45, 45), "ColdIron": ("sides", 6, 1, 0),
         "CrimsonSteel": ("petals", 8, 0.07, 0), "Mithral": ("petals", 2, 0.16, 90), "Adamantine": ("sides", 4, 0.8, 45), "Silver": ("petals", 3, 0.1, 90), "Gold": ("petals", 12, 0.07, 0),
         "Platinum": ("petals", 4, 0.05, 0)}


def tsuba(parts: list) -> list:
    """The round guard plate redrawn in the metal's own outline."""
    if _metal is None:
        return parts
    kind, count, out, turn = TSUBA[_metal]

    def move(co):
        r, a = np.hypot(co[:, 0], co[:, 1] / 0.86), np.arctan2(co[:, 1] / 0.86, co[:, 0]) - math.radians(turn)
        if kind == "petals":
            k = 1 + out * np.cos(count * a)
        else:
            half = math.pi / count
            cut = math.cos(half) / np.cos((a + half) % (2 * half) - half)
            k = 1 + out * (cut / (math.cos(half) ** 0.5) - 1)
        k = 1 + (k - 1) * np.clip((r - 0.1) / 0.1, 0, 1)
        return np.stack([co[:, 0] * k, co[:, 1] * k, co[:, 2]], -1)
    return S.warp(parts, move)


def collar(z0: float, z1: float, radius: float, squash: float = 1.0) -> list:
    """The band that joins a head to its pole."""
    iron, body = _iron()
    mid, r = (z0 + z1) / 2, radius
    if _metal == "Copper":  # two rolled rings
        ring = lambda z: [(r, z - 0.05), (r * 1.3, z - 0.025), (r * 1.3, z + 0.025), (r, z + 0.05)]
        return [S.turned(f"Collar{i}", "Metal", ring(z), 8, squash, fine_family=body) for i, z in enumerate((z0 + 0.05, z1 - 0.05))]
    if _metal == "Steel":  # an eight-sided sleeve of three sliding lames
        step = (z1 - z0) / 3
        cut = [p for i in range(3) for p in ((r * (1.12 + 0.1 * i), z0 + step * i), (r * (1.22 + 0.1 * i), z0 + step * (i + 0.92)))]
        return _facet("Collar", body, cut, 8, squash)
    if _metal == "Obsidian":
        return _wrap("Collar", z0 - 0.08, z1, r * 1.2, squash)
    return _own("collar")(z0, z1, radius, squash) if _own("collar") else []


def boss(plain):
    """A shield's centre, in front of a hand's space at y < -0.09."""
    iron, body = _iron()
    turn = dict(at=(0, -0.09, 0), rot=(90, 0, 0))
    if _metal == "Copper":  # one wide raised bowl, two rolled rings
        return S.turned("Boss", "Metal", [(0, 0.2), (0.16, 0.175), (0.3, 0.09), (0.42, 0.035), (0.42, 0.0)], 16, fine_family=body,
                        fine_profile=[(0, 0.215), (0.06, 0.205), (0.075, 0.18), (0.16, 0.17), (0.175, 0.19), (0.2, 0.18), (0.205, 0.15), (0.3, 0.085), (0.37, 0.03), (0.38, 0.055), (0.415, 0.05), (0.425, 0.0)], **turn)
    if _metal == "Steel":  # eight plates meeting on keels, drawn to a point
        return _facet("Boss", body, [(0, 0.42), (0.03, 0.38), (0.1, 0.27), (0.26, 0.1), (0.27, 0.025), (0.38, 0.02), (0.38, 0.0)], 8, **turn)
    if _metal == "Obsidian":  # a single great flake in an iron hoop
        glass = _facet("Boss", GLASS, [(0, 0.23), (0.09, 0.215), (0.2, 0.13), (0.27, 0.02), (0.27, 0.0)], 7, at=(0, -0.09, 0), rot=(90, 14, 0))
        hoop = S.turned("Hoop", "Iron", [(0.2, 0.0), (0.245, 0.055), (0.35, 0.045), (0.38, 0.0)], 12, fine_family=iron, **turn)
        return [glass, hoop]
    return _own("boss")() if _own("boss") else plain


def trim(radius: float) -> list:
    """Small work laid on a round shield's board; seen in the maps, never drawn."""
    iron, body = _iron()
    out = []
    ring = lambda count, r, start=0.0: [(r * math.sin(a), r * math.cos(a), a) for a in np.linspace(0, 2 * math.pi, count, endpoint=False) + start]
    y = lambda r: -0.05 - 0.05 * (1 - (r / radius) ** 2)
    if _metal == "Copper":  # beaten discs at the quarters
        for x, z, a in ring(6, 0.8, 0.5):
            disc = S.lathe("Disc", body, [(0, 0.028), (0.09, 0.018), (0.115, 0.02), (0.14, 0.016), (0.145, -0.02), (0, -0.02)], 28)
            out.append(S.detail(S.forge.place(disc, at=(x, y(0.8), z), rot=(90, 0, 0))))
    if _metal == "Steel":  # clamps riveted over the rim
        for x, z, a in ring(8, radius * 0.93):
            clamp = S.forge.sweep("Clamp", body, [(-0.075, -0.02), (0, -0.026), (0.075, -0.02), (0.075, 0.02), (-0.075, 0.02)], [(x * k, y(radius * 0.93) - 0.004, z * k) for k in (0.84, 1.06)], side=(math.cos(a), 0, -math.sin(a)))
            out += [S.detail(clamp), S.stud((x * 0.9, y(radius * 0.86) - 0.022, z * 0.9), 0.024, iron)]
    if _metal == "Obsidian":  # a collar of laced tiles about the boss
        for i, (x, z, a) in enumerate(ring(13, 0.455)):
            tile = S.lathe("Tile", body, [(0, 0.02), (0.06, 0.016), (0.125, 0.004), (0.125, -0.02), (0, -0.02)], 5, squash=0.8)
            out.append(S.detail(S.forge.place(tile, at=(x, y(0.455) - 0.002, z), rot=(90, math.degrees(a), 0))))
    return _own("trim")(radius) if _own("trim") else out
