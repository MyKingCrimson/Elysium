"""Purpose: makes a ship of the fleet ready for the game: sails that furl, a mast that breaks, the parts one can fit, a light far version, and her wreck on the sea bed.
Dependencies: fleet.py, yard.py, finish.py (bpy).
Public: python3 game.py <out folder> <ship,ship...>  ->  <ship>.glb, <ship>-fits.glb, <ship>-far.glb, <ship>-wreck.glb, <ship>.json (sails, mast, places, triangles); ready(id), fits(id), far(id), wreck(id) -> Ship.

Works from the hull lines alone, so every ship built on yard.Ship gets the same set.
"""
import json
import math
import sys
import numpy as np
import fleet
from meshkit import V, bez, rotx
from yard import PI, Ship, ring

OLIVE = (.27, .32, .23)


def lines(id):
    """The bare hull lines of a ship, not yet grown."""
    return getattr(fleet, id)()


# ---------------------------------------------------------------- the ship herself
def furl(s):
    """The same cloth rolled up under its yard, for each sail; and every sail turned so that its yard is its own X: the game opens it by one scale in Y."""
    for q in s.sails:
        A, B = q["head"]; x = (B - A) / np.linalg.norm(B - A); belly = q["belly"] - x * np.dot(q["belly"], x); z = -belly / np.linalg.norm(belly); y = np.cross(z, x)
        if y[1] < 0: z, y = -z, -y
        m = s.meshes[q["name"]]; m.pivot, m.turn = A.copy(), np.array([x, y, z]).T
        f = s.m("Furled" + q["name"][4:], q["tex"], 50, q["tint"]); L = np.linalg.norm(B - A); r = .035 * q["drop"] + .14
        P = [p + q["side"] * r * .8 for p in q["path"]] if "path" in q else [A + x * L * k - y * (r * .8 + .32 * r * abs(math.sin(k * L * .55))) for k in np.linspace(.02, .98, 13)]
        f.tube(P, [r * (.55 + .45 * math.sin(k * PI) ** .5 + .13 * math.sin(k * 23)) for k in np.linspace(.02, .98, len(P))], 7, up=(1, 0, 0), s=.14)
        for k in np.linspace(.12, .88, max(3, int(L / 2.6))):  # the gaskets that hold it
            c = A + x * L * k - y * r * .9 if "path" not in q else P[round(k * (len(P) - 1))]
            f.loft([[c + x * d + (y * math.cos(a) + z * math.sin(a)) * r * 1.12 for a in np.linspace(0, 2 * PI, 8)[:-1]] for d in (-.09, .09)], capends=False)
        q["furled"] = f.name


def ready(id):
    s = fleet.build(id); furl(s); return s


# ---------------------------------------------------------------- the parts one can fit (CompanyData.Parts), placed by her lines
def fits(id):
    s, o = lines(id), Ship(id); o.L, k = s.L, s.B / 5.2  # k: how large a fitting is on her, against the coaster
    fit = lambda n, tint, tex="iron", smooth=30: o.m("Fit_" + n, tex, smooth, tint)
    def skin(m, u0, u1, s0, s1, out, cols=20, rows=4, edge=0.0):
        q = np.random.default_rng(2)
        for sd in (1, -1):
            cut = q.random(cols) * edge
            g = [[(sd * (s.hp(a, u)[0] + (out if 0 < r < rows - 1 else .03)), *s.hp(a, u)[1:]) for j, a in enumerate(np.linspace(s0, s1, cols)) for u in (u0 + (u1 - u0) * r / (rows - 1) + (cut[j] if r == 0 else 0),)] for r in range(rows)]
            n0 = len(m.f); m.quadgrid(g, lambda i, j: (j * .2, i * .25)); m.facing(n0, lambda p, sd=sd: (sd, 0, 0))
    stem = lambda u, d=0.0: V(0, *s.hp(-1, u)[1:]) + V(0, 0, -d)
    # iron over the stem
    m = fit("IronBeak", (1.0, .97, .97)); P = [stem(u, .12 * k) for u in (.10, .3, .5, .7, .86)]
    m.tube(P, [.34 * k, .46 * k, .52 * k, .46 * k, .36 * k], 4, .8, up=(1, 0, 0), twist=PI / 4); tip = stem(.42)
    m.loft([[tip + V(x * w, y * w * 1.2, -d) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for d, w in ((.1 * k, .62 * k), (.9 * k, .5 * k), (2.1 * k, .05))])
    # below the water
    line = lambda d: bez([(0, s.keel(a) - d, s.L * a) for a in (-.75, -.4, 0, .4, .85)], 14)
    for n, tint, r in (("DeepKeel", (.62, .47, .34), .34), ("BogOakKeel", (.26, .22, .19), .4)): fit(n, tint, "wood_hull").tube(line(.3 * k), r * k, 4, .6, twist=PI / 4)
    # eyes on the bow
    w, d = fit("PaintedEyes", (1.5, 1.45, 1.3), "bone", 40), fit("PaintedEyesDark", (.10, .07, .08), "iron", 40); a0, u0 = (-.42, .80) if id == "deepmaw" else (-.72, .80)  # hers has gills there
    for sd in (1, -1):
        p = V(*s.hp(a0, u0)); ax = V(*s.hp(a0 + .04, u0)) - p; ax /= np.linalg.norm(ax); up = V(*s.hp(a0, u0 + .05)) - p; up /= np.linalg.norm(up); n = np.cross(ax, up); n = n if n[0] > 0 else -n; F = V(sd, 1, 1)
        for m, rx, ry, out in ((w, 1.15, .62, .44), (d, .34, .40, .52)): m.loft([[(p + n * (out + h) * k + ax * rx * f * k * math.cos(t) + up * ry * f * k * math.sin(t)) * F for t in np.linspace(0, 2 * PI, 13)[:-1]] for h, f in ((-.3, 1), (.02, .94), (.06, .5))])
    # a drake's skull lashed to the stem head
    m, b = fit("DrakeSkull", (.92, .88, .76), "bone", 45), fit("DrakeSkullDark", (.34, .31, .31)); q = .36 * k; at = V(0, 24, -124) if id == "deepmaw" else stem(1.0) + V(0, .9 * q, .4 * q); R = rotx(-.3); T = lambda x, y, z: at + R @ V(x * q, y * q, z * q)
    m.loft([[T(wd * math.cos(t), y + h * math.sin(t), z) for t in np.linspace(0, 2 * PI, 9)[:-1]] for z, y, wd, h in ((3, .6, 1.5, 1.2), (.5, .9, 2.3, 1.7), (-2.5, .5, 1.9, 1.3), (-6, -.4, 1.15, .8), (-9, -.7, .75, .6), (-10.4, -.9, .3, .3))])
    for sd in (1, -1):
        m.tube(bez([T(sd * 1.6, 1.7, 1), T(sd * 3.4, 3.6, 3), T(sd * 4.2, 5.2, 7.5), T(sd * 3.4, 6.6, 11)], 7), [.8 * q, .7 * q, .58 * q, .45 * q, .32 * q, .18 * q, .05 * q], 5)
        m.tube([T(sd * 1.9, -.6, 0), T(sd * 1.2, -2.0, -4.5), T(sd * .3, -2.0, -9.5)], [.5 * q, .4 * q, .15 * q], 5); b.loft([[T(sd * (1.75 + c * .45), 1.05 + .55 * math.sin(t), -.9 + .75 * math.cos(t)) for t in np.linspace(0, 2 * PI, 8)[:-1]] for c in (0, .5)])
    b.loft([[T(2.5 * math.cos(t), .5 + 2.2 * math.sin(t), z) for t in np.linspace(0, 2 * PI, 9)[:-1]] for z in (.9, 1.7)], capends=False)
    # a bell on two posts behind the stem
    m = fit("WreckBell", (.50, .45, .33), "copper", 40); z = -s.L * .80; foot = s.rail(-.8); c = V(0, foot + 2.5 * k, z)
    m.loft([ring(c + V(0, y * .62 * k, 0), r * .62 * k, 10) for y, r in ((0, .05), (.05, .5), (-.35, .72), (-1.1, .84), (-1.7, 1.08), (-2.0, 1.36), (-2.15, 1.4), (-2.05, 1.2))]); x = s.inside(z, foot - .3)
    m.tube(bez([(x, foot - .2, z), (x * .95, foot + 1.6 * k, z), (0, foot + 3.0 * k, z), (-x * .95, foot + 1.6 * k, z), (-x, foot - .2, z)], 9), .15 * k, 5, up=(0, 0, 1)); m.tube([c + V(0, .4 * k, 0), c], .06 * k, 4, up=(1, 0, 0))
    # over the planking
    m = fit("IronStrakes", (1.1, 1.05, 1.03), smooth=25)
    for sd in (1, -1):
        for u in (.48, .84): m.tube([(sd * (s.hp(a, u)[0] + .16 * k), *s.hp(a, u)[1:]) for a in np.linspace(-.92, .95, 18)], .24 * k, 4, .45, up=(0, 1, 0), twist=PI / 4)
        for a in np.linspace(-.7, .8, 6): m.tube([(sd * (s.hp(a, u)[0] + .2 * k), *s.hp(a, u)[1:]) for u in np.linspace(.46, .97, 5)], .2 * k, 4, .5, up=(sd, 0, 0), twist=PI / 4)
    skin(fit("CopperSheath", (.86, .50, .30), "copper"), .05, .50, -.94, .97, .26 * k)
    m = fit("HidePlating", OLIVE, "bone", 40); skin(m, .22, .60, -.95, .97, .32 * k, edge=.07); skin(m, .78, .94, -.93, .95, .30 * k, edge=.04)
    # the rudder's iron
    m = fit("ShodRudder", (1.0, .97, .97)); g = [V(0, *s.hp(1, u)[1:]) for u in (.06, .24, .42)]
    if "tiller" in s.places:
        for p, w in zip(g, (1.25, 1.15, .95)): m.box(p + V(0, 0, .75 * k * w + .1), (.6 * k, .34 * k, 1.75 * k * w))
        m.box(g[0] + V(0, -.12 * k, .9 * k), (.5 * k, .4 * k, 2.1 * k))
    else:  # on a rowed boat: shoes for the blades' tips would not turn her; a skeg of iron does
        m.loft([[V(x, y0, z0) for x in (-.09, .09)] + [V(x, y1, z1) for x in (.09, -.09)] for y0, z0, y1, z1 in ((s.keel(.5), s.L * .5, s.keel(.5) - .05, s.L * .5), (s.keel(.8), s.L * .8, s.keel(.8) - .5, s.L * .82), (s.keel(.95), s.L * .95, s.keel(.95) - .75, s.L * .97))])
    # deep-water lanterns on an iron arm over the prow
    foot, r = stem(1.0) + V(0, -.1, .7 * k), .62 * k; c = foot + V(0, 3.1 * k, -2.6 * k)
    if id in ("whiteoak", "deepmaw"): z = -s.L * .86; foot = V(s.inside(z, s.rail(-.86)) - .3, s.rail(-.86) - .2, z); c = foot + V(1.9 * k, 3.1 * k, -1.7 * k)  # a fern or a neck stands in the middle: the arm leans out beside it
    s.places["prow"] = c
    for n, tint, light, shape in (("RedLantern", (.9, .85, .85), (1.0, .16, .07), 6), ("SeamLantern", (.95, 1.12, 1.16), (.80, 1.35, 2.2), 4), ("DrownedLantern", (.98, .82, .62), (1.0, .95, .75), 0)):
        m, g = fit(n, tint, "bone" if shape == 0 else "iron"), fit(n + "Light", light, "glow", 20)
        m.tube(bez([foot, foot + V(0, 2.6 * k, .1 * k), c + V(0, 2.1 * k, 1.4 * k), c + V(0, 1.4 * k, 0)], 9), [.16 * k, .15 * k, .14 * k, .13 * k, .12 * k, .11 * k, .1 * k, .09 * k, .08 * k], 5, up=(1, 0, 0))
        cr = lambda y, q, num=7: ring(c + V(0, y * r, 0), q * r, num)
        m.loft([cr(1.5, 1.05), cr(1.9, .9), cr(2.4, .12)]); m.loft([cr(-1.35, .6), cr(-1.0, .95)]); g.loft([cr(-1.0, .68), cr(.2, .85), cr(1.5, .72)])
        for a in np.arange(shape) * 2 * PI / max(shape, 1): e = V(math.cos(a), 0, math.sin(a)) * r; m.tube([c + e * .92 + V(0, -1.1 * r, 0), c + e * 1.12 + V(0, .25 * r, 0), c + e * .95 + V(0, 1.6 * r, 0)], (.09 if shape == 6 else .16) * r, 4, up=(0, 0, 1) if abs(e[2]) < .7 * r else (1, 0, 0))
        if shape == 0:
            for i in range(4): m.loft([cr(-1.0 + i * .7 + y, q - .06 * i, 9) for y, q in ((0, 1.0), (.14, 1.16), (.28, .98))])
    if getattr(s, "twin", 0):  # two hulls: the same on both, her lantern on the starboard one
        for m in o.meshes.values():
            one = "Lantern" in m.name; v, f, uv, n = list(m.v), list(m.f), list(m.uv), len(m.v); m.v = [p + V(s.twin, 0, 0) for p in v]
            if not one: m.v += [p - V(s.twin, 0, 0) for p in v]; m.f = f + [[i + n for i in q] for q in f]; m.uv = uv + uv
        s.places["prow"] = c + V(s.twin, 0, 0)
    o.places = s.places
    return o.grow(fleet.FLEET[id][6])


# ---------------------------------------------------------------- from far away
def far(id):
    """Her outline in a handful of planes: hull and deck in one, mast and sails in one more each."""
    full, s = ready(id), lines(id); o = Ship(id); o.L = s.L; k = fleet.FLEET[id][6]
    h = o.m("FarHull", s.paint or "wood_hull", 40); S = np.linspace(-1, 1, 11)
    for sd in (1, -1):
        g = [[(sd * s.hp(a, u)[0], *s.hp(a, u)[1:]) for a in S] for u in (0, .35, .7, 1)]
        n0 = len(h.f); h.quadgrid(g, lambda i, j: (S[j] * s.L * .055, i * .6)); h.facing(n0, lambda p, sd=sd: (sd, -.2, 0))
    y = max(p[1] for p in full.meshes["Deck"].v[:5]) / k; n0 = len(h.f); tone = getattr(full.meshes.get("HullPaint"), "tint", None)
    if tone: h.tint = tone
    h.quadgrid([[(sd * max(.05, s.inside(z, y) - .1), y, z) for sd in (-1, 1)] for z in np.linspace(-s.L * .93, s.L * .97, 7)], lambda i, j: (i * .6, j)); h.facing(n0, lambda p: (0, 1, 0))
    if not s.double: h.poly([(x * q, yy, z) for x, yy, z in (s.hp(1, 0), s.hp(1, .5), s.hp(1, 1)) for q in (1,)] + [(-x, yy, z) for x, yy, z in (s.hp(1, 1), s.hp(1, .5))], [(0, 0), (0, .5), (0, 1), (1, 1), (1, .5)]); h.facing(len(h.f) - 1, lambda p: (0, 0, 1))
    if getattr(s, "twin", 0): v, f, uv, n = list(h.v), list(h.f), list(h.uv), len(h.v); h.v = [p - V(s.twin, 0, 0) for p in v] + [p + V(s.twin, 0, 0) for p in v]; h.f = f + [[i + n for i in q] for q in f]; h.uv = uv + uv
    w = o.m("FarHull" if s.paint is None else "FarWood", "wood_hull", 40)
    of = lambda e: o.m("Far" + e[0][0], e[0][1], 40, e[0][2]) if e else w  # great ships say what a block is made of: (name, picture, colour)
    for c, z, *e in getattr(s, "solids", ()):
        if len(e) > 1: of(e).loft([[V(*c) + V(x * z[0] / 2 * q, y * z[1] / 2, x2 * z[2] / 2 * q) for x, x2 in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, q in ((-1, 1), (1, e[1]))])  # a roof: narrower above
        else: of(e).box(c, z)
    for a, b, r, *e in getattr(s, "beams", ()): of(e).tube([a, b], r, 4, up=(1, 0, 0), cap=False)
    box = lambda m, name: (np.min(full.meshes[name].v, 0) / k, np.max(full.meshes[name].v, 0) / k)
    for name, mesh in (("Roof", h), ("Bell", h)):
        if name in full.meshes and not getattr(s, "solids", ()):
            lo, hi = box(h, name); y0 = y if name == "Roof" else lo[1]; h.box((lo + hi) / 2 * V(1, 0, 1) + V(0, (y0 + hi[1]) / 2, 0), ((hi[0] - lo[0]) * (1 if name == "Roof" else .8), hi[1] - y0, (hi[2] - lo[2]) * (1 if name == "Roof" else .8)))
    for name, tube in (("MastMain", "FarMast"), ("MastMizzen", "FarWood"), ("MastPort", "FarWood"), ("MastLegs", "FarWood")):
        if name not in full.meshes: continue
        P = np.array(full.meshes[name].v) / k; m = o.m(tube, "wood_hull", 40)
        if name == "MastLegs":
            for f in ((-6.4, 1.6, 13.5), (6.4, 1.6, 13.5), (0, 1.6, -1.0)): m.tube([f, (0, 25, 21)], .5, 3, up=(1, 0, 0), cap=False)
        else:
            top = P[np.argmax(P[:, 1])]; z0 = s.post["z"] if name == "MastMain" and s.post else top[2] - .05 * 16
            m.tube([(top[0], y, z0), top], [.5, .2], 4, up=(0, 0, 1), cap=False)
    for q in full.sails:
        m = o.cloth("FarSail", q["tint"], q["tex"]); a, b = q.get("grid", (8, 8)); v = np.array(full.meshes[q["name"]].v).reshape(a, b, 3) / k
        m.quadgrid(v[[0, a // 2, a - 1]][:, [0, b // 2, b - 1]], lambda i, j: (j / 2, 1 - i / 2))
    lo, hi = box(h, "Lamp")
    if fleet.FLEET[id][0] == 4: c = V(*s.places["lamp"]); lo, hi = c - V(2.4, 3, 2.4), c + V(2.4, 3, 2.4)  # hers hang far apart: the highest one
    o.m("FarLamp", "glow", 20).box((lo + hi) / 2, (hi - lo) * 1.2)  # a light at sea is seen before the ship
    o.sails = []
    return o.grow(k)


# ---------------------------------------------------------------- on the sea bed
RELICS = {"whiteoak": ("Fern", 75, 1), "ironside": ("PlatesWorn", 60, .55), "jaeger": ("Bone", 48, .62), "bulwark": ("Bastion", 45, .8), "deepmaw": ("Hide", 140, 1)}  # what one knows her by, still on her: mesh, no higher than, share of the small pieces that stayed


def pieces(m):
    """The faces of a mesh, sorted into the pieces that hang together."""
    up = list(range(len(m.v)))
    def root(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for f in m.f:
        for i in f[1:]: up[root(i)] = root(f[0])
    out = {}
    for n, f in enumerate(m.f): out.setdefault(root(f[0]), []).append(n)
    return out.values()


def toppled(id, k, o, q):
    """What stood highest lies beside her: the bulwark's keep over on its side, three of the Deepmaw's arms with their fins rotted off."""
    if id not in ("bulwark", "deepmaw"): return
    full = ready(id).meshes; L = lines(id).L
    for src in {"bulwark": ("Keep", "Roof", "Frames", "HullTrim"), "deepmaw": ("Hide", "NearArm2", "NearArm3", "Teeth")}[id]:
        m, w = full[src], None
        for n in pieces(m):
            v = np.array([m.v[i] for j in n for i in m.f[j]]) / k; a, b = v.min(0), v.max(0)
            if id == "bulwark": ok = a[1] > 55.5 and a[2] > 40 and (src != "Frames" or q.random() < .62) and (src != "HullTrim" or q.random() < .8)
            else: ok = a[0] > 2 and b[1] > 60 and -40 < (a[2] + b[2]) / 2 < 105 and (b - a).max() > 5
            if not ok: continue
            w = w or o.m(src + "Fallen", m.tex, 30, tuple(c * e for c, e in zip(getattr(m, "tint", None) or (1, 1, 1), (.66, .74, .66)))); at = {}
            for j in n:
                for i in m.f[j]:
                    if i not in at:
                        x, y, z = np.array(m.v[i]) / k; at[i] = len(w.v)
                        w.v.append(V(40 + y - 56, 17.0 - x * .98 - .06 * (y - 56), z - 4) if id == "bulwark" else V(44 + (y - 14) * .62 + z * .78, 59 - x - .32 * max(0, 133 - y), (y - 14) * .78 - z * .62 - 40))
                w.f.append([at[i] for i in m.f[j]]); w.uv.append(m.uv[j])


def drowned(o, s, q):
    """Years on the sea bed: sand drifted up against her, higher on the lee side, and weed on everything that stands out of it. Both are meshes of their own."""
    P = np.array([p for m in list(o.meshes.values()) for p in m.v]); low = P[P[:, 1] < s.D * .9][:, (0, 2)]; low = low[::max(1, len(low) // 1500)]
    lo, hi = low.min(0) - s.B * 1.1, low.max(0) + s.B * 1.1; X, Z = np.linspace(lo[0], hi[0], 26), np.linspace(lo[1], hi[1], 44)
    def high(x, z):
        d = np.sqrt(((low - (x, z)) ** 2).sum(1)).min(); e = min(1, min(x - lo[0], hi[0] - x, z - lo[1], hi[1] - z) / (s.B * .8)); near = max(0, 1 - d / (s.B * 1.0)); near = near * near * (3 - 2 * near)
        waves = .62 + .22 * math.sin(x * .21 + z * .10 + 1) + .16 * math.sin(z * .27 - x * .08)
        return -.5 + e * (near * s.D * (.52 if x > 0 else .30) * waves + .18 * math.sin(z * .55 + 1.3 * math.sin(x * .2)))
    sand = o.m("Sand", "paintpale", 60, (.60, .55, .44)); n0 = len(sand.f)
    sand.quadgrid([[(x, high(x, z), z) for x in X] for z in Z], lambda i, j: (.30 + X[j] * .0004, .545 + Z[i] * .0002))  # one clean spot of the pale paint: sand has no planks
    sand.facing(n0, lambda p: (0, 1, 0))
    weed = o.m("Weed", "paintpale", 60, (.42, .50, .25)); T = P[P[:, 1] > s.D * .45]; q.shuffle(T)
    for p in T[:130]:
        l, w, a = s.D * (.25 + .55 * q.random()), .16 + .035 * s.D * (.6 + q.random()), q.random() * 2 * PI; side, drift = V(math.cos(a), 0, math.sin(a)), V(.55, 0, .25)
        g = [[p + V(0, l * t, 0) + drift * l * .55 * t * t + side * (k * w * (1 - t) ** .6 + .10 * l * math.sin(t * 5 + a)) for k in (-1, 1)] for t in (0, .3, .55, .8, 1)]
        for f in (1, -1): n0 = len(weed.f); weed.quadgrid(g, lambda i, j: (.30 + j * .004, .545 + i * .002)); weed.facing(n0, lambda p, f=f: np.cross(side, (0, 1, 0)) * f)


def relics(id, k, broke, q):
    """Her fern, plates or bones as they lie with each half: whole pieces of the ready ship, the small ones thinned out."""
    if id not in RELICS: return
    name, top, stay = RELICS[id]; full = ready(id).meshes
    for src in {"ironside": (name, "Plates"), "jaeger": (name, "Socket"), "bulwark": (name, "Caps"), "deepmaw": (name, "Teeth", "Socket", "Mouth")}.get(id, (name,)):
        m = full[src]
        for n in pieces(m):
            v = np.array([m.v[i] for j in n for i in m.f[j]]); mid, size = (v.min(0) + v.max(0)) / 2, (v.max(0) - v.min(0)).max()
            if v[:, 1].max() > top or (id == "whiteoak" and mid[2] > 0): continue
            if (id == "ironside" and v[:, 1].min() > 18) or (id == "jaeger" and mid[2] > 80) or (id == "bulwark" and mid[1] > 72 and size > 30) or (id == "deepmaw" and src == name and mid[2] > -172 and size < 18) or (id == "deepmaw" and mid[2] > -125 and not (src == name and mid[2] > 150 and size > 90)) or (id == "jaeger" and src == name and size < 9 and mid[2] > -75 and (v[:, 1].min() > 22 or q.random() < .6)): continue  # nothing to lie on
            if src != "Socket" and q.random() > (stay if size < 40 or id == "jaeger" and abs(mid[2]) < 60 else 1) or (id == "whiteoak" and size < 6 and n[0] % 3): continue
            yield m, n, mid[2] / k < broke
def wreck(id):
    """She lies in two halves, her ribs bare where she broke. Each half stands on its own keel at y 0 and falls to its own side."""
    s = lines(id); o = Ship(id); o.L = s.L; k = fleet.FLEET[id][6]; q = np.random.default_rng(11); broke = -.06; t = max(.12, s.B * .035); left = list(relics(id, k, broke * s.L, q))
    for half, s0, s1, lean in (("Fore", -1.0, broke, .38), ("Aft", broke + .04, 1.0, -.27)):
        h, r, d = o.m("Wreck" + half, s.paint or "wood_hull", 25, tuple(q * w for q, w in zip(getattr(s.meshes.get("HullPaint"), "tint", (1, 1, 1)), (.46, .50, .44))) if s.paint else (.98, 1.0, .88)), o.m("Ribs" + half, "wood_hull", 30, (.80, .86, .76)), o.m("Floor" + half, "wood_deck", 20, (.60, .66, .58))
        inner = s0 if half == "Aft" else s1
        S = np.linspace(s0, s1, 13); n = max(6, round(s.B * .9))
        for sd in (1, -1):
            for row in range(n):
                run = []
                def lay(run):
                    if len(run) < 2: return
                    for out, face in ((.0, 1), (-t, -1)):  # both faces of the plank: one sees into her
                        g = [[(sd * max(.02, s.hp(a, u)[0] + out + (.08 if e == 0 else 0)), *s.hp(a, u)[1:]) for a in run] for e, u in ((0, row / n), (1, (row + 1) / n))]
                        n0 = len(h.f); h.quadgrid(g, lambda i, j: (run[j] * s.L * .055 + row * .37, row * .25 + i * .24)); h.facing(n0, lambda p, f=face, sd=sd: (sd * f, 0, 0))
                for a, b in zip(S[:-1], S[1:]):
                    near = 1 - min(1, abs((a + b) / 2 - inner) / .42); gone = q.random() < .10 + .10 * (row > 2) + .75 * near ** 1.4 * (.45 + .55 * (row > 0))
                    if gone: lay(run); run = []
                    else: run = (run or [a]) + [b]
                lay(run)
        for a in np.linspace(s0 + (.10 if half == "Fore" else 0), s1 - (0 if half == "Fore" else .06), max(6, int(s.L * .42))):  # her ribs, some snapped
            for sd in (1, -1):
                hi = 1.0 if q.random() > .3 else .45 + .4 * q.random(); r.tube([(sd * max(.03, s.hp(a, u)[0] - t * 1.6), *s.hp(a, u)[1:]) for u in np.linspace(.02, hi, 6)], [t * w for w in (1.2, 1.1, 1, .9, .8, .55)], 4, .8, up=(0, 0, 1))
        r.tube([(0, s.keel(a), s.L * a) for a in np.linspace(max(s0, -.97), min(s1, .97), 7)] , t * 2, 4, 1, up=(1, 0, 0), twist=PI / 4)
        end = -1 if half == "Fore" else 1; r.tube([(0, *s.hp(end, u)[1:]) for u in (0, .3, .6, 1)], t * 2, 4, 1, up=(1, 0, 0), twist=PI / 4)
        y = max(.15, s.D * .8) if s.L > 10 else .15; zs = np.arange(max(s0, -.86) * s.L, min(s1, .92) * s.L, max(.7, s.L * .055))
        for z in zs:  # what is left of the deck, plank by plank
            if q.random() < .72 - .5 * (1 - min(1, abs(z / s.L - inner) / .3)): b = s.inside(z, y) - t * 2.2; d.box((b * .1 * (q.random() - .5), y, z), (2 * b * (.75 + .25 * q.random()), t, s.L * .045), np.array(rotx((q.random() - .5) * .16)))
        if not s.double and half == "Aft":
            pts = [s.hp(1, u) for u in np.linspace(0, .9, 5)]
            for f in (1, -1): n0 = len(h.f); h.quadgrid([[(x * e, yy, z + (0 if f > 0 else -t)) for e in (-1, 0, 1)] for x, yy, z in pts], lambda i, j: (j * .5, i * .3)); h.facing(n0, lambda p, f=f: (0, 0, f))
        if half == "Fore" and s.post: r.tube([(0, 1.2, s.post["z"]), (0, s.post["foot"], s.post["z"]), (.2, s.post["foot"] + .9, s.post["z"])], [.5, .42, .04], 6, up=(0, 0, 1))
        kept = {}
        for m, faces, fore in left:
            if fore != (half == "Fore"): continue
            w = kept.setdefault(m.name, o.m(m.name + half, m.tex, 30, tuple(c * e for c, e in zip(getattr(m, "tint", None) or (1, 1, 1), (.66, .74, .66))))); at = {}
            for j in faces:
                for i in m.f[j]:
                    if i not in at: at[i] = len(w.v); w.v.append(np.array(m.v[i]) / k)
                w.f.append([at[i] for i in m.f[j]]); w.uv.append(m.uv[j])
        # lay her down: on the turn of her bilge, broken end lower
        c, sn = math.cos(lean), math.sin(lean); R = np.array([[c, -sn, 0], [sn, c, 0], [0, 0, 1]]) @ rotx(.07 if half == "Fore" else -.05); all_ = [p for m in (h, r, d) for p in m.v]; mid = np.array(all_).mean(0) * V(0, 0, 1); low = min((R @ (p - mid))[1] for p in all_)
        for m in (h, r, d, *kept.values()): m.v = [R @ (p - mid) - V(0, low + s.D * .95, 0) + V(0, 0, mid[2] + (-s.L * .16 if half == "Fore" else s.L * .12)) for p in m.v]
    toppled(id, k, o, q)
    if id in ("bulwark", "deepmaw"): drowned(o, s, q)
    if s.post:  # her mast beside her
        a, b = V(s.B * 1.5, .3, -s.L * .55), V(s.B * 2.2, .1, s.L * .75); o.m("RibsFore", "wood_hull", 30).tube([a + (b - a) * e for e in np.linspace(0, 1, 5)], [.45, .42, .36, .28, .18], 6, up=(0, 1, 0))
    return o.grow(k)


def main(out, ids):
    import finish
    tex = finish.pictures(out)
    for id in ids:
        s = ready(id); f = fits(id); parts = {"": s, "-fits": f, "-far": far(id), "-wreck": wreck(id)}; tris = {}
        r = lambda p: [round(float(q), 2) for q in p]
        for tail, ship in parts.items():
            ship.name = id + tail; tris[tail or "ship"] = finish.write(ship, out, tex, bake=tail != "-far")
        P = np.array([p for m in s.meshes.values() for p in m.v])
        json.dump(dict(triangles=tris, size=r(P.max(0) - P.min(0)), low=r(P.min(0)), high=r(P.max(0)), mast=s.post and {n: round(q, 2) for n, q in s.post.items()}, falls=[n for n in s.meshes if n.endswith("Main") and n[:4] in ("Mast", "Iron")] + [n for q in s.sails if q["falls"] for n in (q["name"], q["furled"])],
                       bank=[r(np.array(q) * fleet.FLEET[id][6]) for q in getattr(s, "bank", ())], sails=[dict(name=q["name"], opens=q["opens"], furled=q["furled"]) for q in s.sails], places={n: r(p) for n, p in {**s.places, **f.places}.items()}), open(f"{out}/{id}.json", "w"), indent=1)


if __name__ == "__main__": main(sys.argv[1], sys.argv[2].split(","))
