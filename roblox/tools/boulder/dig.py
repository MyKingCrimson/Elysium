"""python3 -I dig.py MAPDIR   Opens the ground of the real map: a pit under each of the six sleeping crabs, and pits of crabs that left long ago, with worn steps, posts, a pond, and hollows where they walked to the sea.
Reads parts.pkl (every part of a copy of the place file), sites.json; writes MAPDIR/dig.json (for the pictures) and roblox/install/install_boulder_ground.lua.
The map's ground is triangles, each two wedges. Those a pit touches are taken out; what is left of them is laid again in the same plane, and the pit is laid into the hole: the edges are the same points, so nothing gapes."""
import json, os, pathlib, pickle, sys
import numpy as np
import shapely
from shapely.geometry import Polygon, Point
from shapely.ops import unary_union
from scipy.spatial import Delaunay
ROOT = pathlib.Path(__file__).resolve().parents[2]; os.chdir(sys.argv[1]); rnd = np.random.default_rng(5)
# hole of each crab in its own axes: middle (ahead, left), radius, depth; as in the approved film
HOLES = dict(meadow=(-7.2, 5.4, 39.6, 10.4), shore=(1.1, .8, 39.4, 10.4), moor=(-2.7, -.2, 24.3, 10.4), forest=(-7.7, -.5, 40.9, 10.4), basalt=(0, 0, 33, 10.4), young=(-2.3, 1.5, 10.2, 4.4))
EARTH = dict(meadow=((107, 82, 55), (84, 63, 43)), shore=((138, 115, 85), (110, 90, 66)), moor=((84, 68, 51), (62, 51, 40)), forest=((84, 65, 44), (64, 49, 34)), basalt=((66, 58, 52), (50, 44, 39)), young=((116, 90, 60), (90, 70, 47)))
# left long ago: x, z, radius, depth, years (1 grown over, 2 old: rain stands in it), steps?, which way its hollows go (degrees, 0 = +x, 90 = +z)
OLD = json.load(open(ROOT / "tools/boulder/old.json")); GR = np.load("grid.npz"); free = lambda p: min(GR[k][int(round((p[1] + 14904) / 16)), int(round((p[0] + 19504) / 16))] for k in ("dO", "dR"))

D = pickle.load(open("parts.pkl", "rb")); o = next(q for q in D if q["cls"] == "WedgePart"); g = np.flatnonzero(np.char.startswith(o["par"].astype(str), "Workspace/ElysiumMap/Ground")); size, R, P, col, par = o["size"][g], o["R"][g], o["p"][g], o["col"][g], o["par"][g]
sg = np.where(R[:, 1, 0] >= 0, 1, -1); s = size / 2; T = np.stack([np.stack([sg * s[:, 0], a * s[:, 1], b * s[:, 2]], 1) for a, b in ((-1, -1), (-1, 1), (1, 1))], 1); T = np.einsum("nij,nkj->nki", R, T) + P[:, None]
lo, hi = T.min(1), T.max(1)


def under(x, z):                                                                              # the map's ground there, and which triangle
    q = np.flatnonzero((lo[:, 0] <= x + .01) & (hi[:, 0] >= x - .01) & (lo[:, 2] <= z + .01) & (hi[:, 2] >= z - .01)); best = None
    for t in q:
        a, b, c = T[t].astype(float); m = np.array([[b[0] - a[0], c[0] - a[0]], [b[2] - a[2], c[2] - a[2]]]); dt = np.linalg.det(m)
        if abs(dt) < 1e-6: continue
        u, v = np.linalg.solve(m, [x - a[0], z - a[2]])
        if min(u, v, 1 - u - v) > -1e-3:
            y = a[1] + u * (b[1] - a[1]) + v * (c[1] - a[1])
            if best is None or y > best[0]: best = (y, t)
    return best


def crat(u, a, d, k=1.):                                                                     # the film's own hole
    q = u / (1 + .05 * np.sin(a * 3 + 1) + .04 * np.sin(a * 7)); n = np.sin(a * 11 + u * 9) * .5 + np.sin(a * 23 + 2) * .5
    return np.where(q < .97, -d * (1 - np.clip(q / .97, 0, 1) ** 5) * (1 + .1 * n), np.where(q < 1.35, d * .20 * k * np.sin((q - .97) / .38 * np.pi) * (1 + .6 * n), 0))


def ring(cx, cz, r, n): a = np.arange(n) / n * 2 * np.pi; return np.c_[cx + r * np.cos(a), cz + r * np.sin(a)]


def dig(pits):
    """pits: dicts with x, z, R, d, level (height its floor is laid from, or None: the ground itself), axis, kind"""
    for q in pits: q["out"] = q["R"] * (1.75 if q["kind"] == "pit" else 1.4); q["poly"] = Polygon(ring(q["x"], q["z"], q["out"], 22 if q["kind"] == "pit" else 9))
    allp = unary_union([q["poly"] for q in pits]); b = allp.bounds; near = np.flatnonzero((lo[:, 0] < b[2]) & (hi[:, 0] > b[0]) & (lo[:, 2] < b[3]) & (hi[:, 2] > b[1])); gone, new = [], []; cross = {i: [] for i in range(len(pits))}
    for t in near:
        tri = Polygon(T[t][:, [0, 2]].astype(float))
        if tri.area < .05 or not tri.intersects(allp) or tri.intersection(allp).area < 1e-3: continue
        gone.append(int(t)); a, b_, c = T[t].astype(float); nrm = np.cross(b_ - a, c - a); hh = lambda p: a[1] - (nrm[0] * (p[0] - a[0]) + nrm[2] * (p[1] - a[2])) / nrm[1]
        rest = tri.difference(allp)
        for part in getattr(rest, "geoms", [rest]):
            if part.is_empty or part.area < .02: continue
            for f in shapely.constrained_delaunay_triangles(part).geoms:
                q = np.array(f.exterior.coords)[:3]; new.append((np.array([[x, hh((x, z)), z] for x, z in q]), col[t].tolist()))
        for i, q in enumerate(pits):                                                        # where the old edges run into the pit's outline
            cut = tri.exterior.intersection(q["poly"].exterior)
            for w in getattr(cut, "geoms", [cut]):
                if w.geom_type == "Point": cross[i].append((w.x, w.y))
    for i, q in enumerate(pits):
        edge = [tuple(p) for p in np.array(q["poly"].exterior.coords)[:-1]] + cross[i]; keep = []
        for p in edge:
            if all(np.hypot(p[0] - k[0], p[1] - k[1]) > .02 for k in keep): keep.append(p)
        pit = q["kind"] == "pit"; pts = list(keep); inner = []
        for u, n in (((1.42, 16), (1.16, 20), (.97, 20), (.78, 16), (.45, 9)) if pit else ((1.05, 7), (.6, 5))):
            for x, z in ring(q["x"], q["z"], u * q["R"], n) + rnd.normal(0, .012 * q["R"], (n, 2)): inner.append((x, z))
        inner.append((q["x"], q["z"])); pts += inner; pts = np.array(pts); H = []
        for k, (x, z) in enumerate(pts):
            h0 = under(x, z)[0]
            if k < len(keep): H.append(h0); continue
            u = np.hypot(x - q["x"], z - q["z"]) / q["R"]; a = np.arctan2(z - q["z"], x - q["x"]) - q["axis"]
            if pit: base = h0 if q["level"] is None else q["level"] + (h0 - q["level"]) * np.clip((u - 1.1) / .55, 0, 1); H.append(base + float(crat(u, a, q["d"], q.get("rim", 1))))
            else: H.append(h0 + (.35 if u > .9 else -q["d"] * (1 if u < .3 else .75)))
        H = np.array(H)
        for f in Delaunay(pts).simplices:
            c = pts[f].mean(0); u = np.hypot(c[0] - q["x"], c[1] - q["z"]) / q["R"]; e1, e2 = q["earth"]; turf = np.array(col[under(*c)[1]], float)
            if np.linalg.det(np.c_[pts[f][1] - pts[f][0], pts[f][2] - pts[f][0]]) ** 2 < 1e-4: continue
            bare = np.array(e1 if rnd.random() < .5 else e2, float); w = q["bare"] * (float(u < .98) if q.get("turf") else 1 if u < 1.08 else np.clip(1 - (u - 1.08) / .35, 0, 1)); new.append((np.array([[pts[j][0], H[j], pts[j][1]] for j in f]), (turf * (1 - w) + bare * w).round().astype(int).tolist()))
    return gone, new


MEAN = {}                                                                                     # how large the map's own plants and stones are
for m in D:
    if m["cls"] == "MeshPart":
        for n in ("Bush", "Fern", "Thicket", "Reeds", "BankStone", "MossRock", "Boulder", "VineRow2"): w = m["name"].astype(str) == n; MEAN[n] = m["size"][w].mean(0) if w.any() else None
SAME = dict(meadow=[(132, 129, 122), (112, 110, 105)], shore=[(150, 84, 58), (196, 160, 122), (122, 66, 48)], moor=[(78, 90, 104), (62, 72, 86)], forest=[(108, 92, 66), (88, 74, 54)], basalt=[(70, 74, 80), (56, 60, 66)], young=[(196, 188, 166), (176, 168, 148)])    # stone of the same rock


def floor(new, x, z):                                                                        # the ground as laid here, else the map's
    for q, _ in new:
        a, b, c = q; dt = (b[0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (b[2] - a[2])
        if abs(dt) < 1e-6: continue
        u = ((x - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (z - a[2])) / dt; v = ((b[0] - a[0]) * (z - a[2]) - (x - a[0]) * (b[2] - a[2])) / dt
        if min(u, v, 1 - u - v) > -1e-4: return a[1] + u * (b[1] - a[1]) + v * (c[1] - a[1])
    return under(x, z)[0]


def thing(new, what, x, z, scale, c=None, sink=.25, flat=1.):
    s = MEAN[what] * scale * np.array([1, flat, 1]) * rnd.uniform(.85, 1.15, 3); return dict(what=what, p=[float(x), float(floor(new, x, z) + s[1] * (.5 - sink)), float(z)], s=[float(t) for t in s], yaw=float(rnd.uniform(0, 6.28)), tilt=float(rnd.normal(0, .08)) if c else 0., c=list(c) if c else [255, 255, 255])


def dress(name, new, at, f, left, v):
    """what ties a sleeper to its place: plants grown up against it, stones that came off it; for the shore one a strip of the same red cliff along the coast"""
    edge = np.array(json.load(open(ROOT / "tools/boulder/outline.json"))[name]); n = len(edge); th = []; k = .3 if name == "young" else 1.; c0 = np.array(v["at"])[[0, 2]]
    plants = dict(meadow=("Fern", "Bush", "Fern", "Fern", "Thicket"), shore=("Fern", "Bush", "Fern"), moor=("Fern", "Fern"), forest=("Fern", "Thicket", "Fern", "Bush", "Fern"), basalt=(), young=("Fern", "Bush"))[name]
    def spot(a, more): i = a / (2 * np.pi) * n; r = np.interp(i % n, np.arange(n + 1), np.r_[edge, edge[0]]); return c0 + (r + more) * np.array([np.cos(a), np.sin(a)])
    if plants:
        for j in range(dict(meadow=36, shore=30, moor=18, forest=34, young=14)[name]): a = j * 2.4 + rnd.normal(0, .25); w = plants[j % len(plants)]; s = rnd.uniform(.6, 1.05) * (1.5 if w == "Fern" else .78) * (.5 if name == "young" else 1); x = spot(a, MEAN[w][2] * s * .22); th.append(thing(new, w, *x, s, sink=.12))
    for j in range(dict(meadow=22, shore=26, moor=16, forest=16, basalt=14, young=16)[name]):
        a = rnd.uniform(0, 6.28); near = rnd.random() < .55; s = (rnd.uniform(.5, 1.1) if near else rnd.uniform(.25, .7)) * (.55 if name == "young" else 1); x = spot(a, rnd.uniform(-1, 2) * k if near else rnd.gamma(2, 9) * max(k, .7)); th.append(thing(new, "BankStone" if rnd.random() < .6 else "MossRock", *x, s, SAME[name][j % len(SAME[name])], sink=.3))
    if name == "shore":
        way = np.array(v["way"])[:, [0, 2]]; H = np.load("height.npz")["H"]; hh = lambda x, z: H[int(round((z + 14904) / 8)), int(round((x + 19504) / 8))]; made = 0
        for z in np.arange(c0[1] - 520, c0[1] + 520, 24):                                        # going west until the land drops to the sea
            xs = np.arange(c0[0], c0[0] - 1100, -8); y = np.array([hh(x, z) for x in xs]); w = np.flatnonzero(y < y[0] - 16)
            if not len(w) or w[0] < 4: continue
            x = xs[w[0]] + rnd.uniform(12, 22)
            if np.hypot(*(way - [x, z]).T).min() < 85: continue
            top = 0
            for l in range(3 if rnd.random() < .6 else 2):
                t = thing([], "Boulder", x + rnd.normal(4 * l, 3), z + rnd.normal(0, 4), rnd.uniform(1.0, 1.35) * (1 - .2 * l), SAME[name][(2, 1, 0)[l]], sink=.35, flat=.62); t["p"][1] += top; t["tilt"] = float(rnd.normal(.05, .03)); top += t["s"][1] * .62; th.append(t); made += 1
        print("cliff pieces", made)
    return th


sites = json.load(open("sites.json")); out = {}
for name, v in sites.items():
    w = np.array(v["way"]); t = w[1, [0, 2]] - w[0, [0, 2]]; t /= np.hypot(*t); f = np.array([-t[1], t[0]]) if name == "shore" else t; left = np.array([f[1], -f[0]]); a, l, r, d = HOLES[name]; at = w[0, [0, 2]] + f * a + left * l
    gone, new = dig([dict(kind="pit", x=at[0], z=at[1], R=r, d=d, level=v["at"][1], axis=np.arctan2(f[1], f[0]), earth=EARTH[name], bare=1., rim=.12, turf=1.0)]); out[name] = dict(gone=gone, new=new, things=dress(name, new, at, f, left, v)); print(f"{name:8} {len(gone):3} wedges out, {2 * len(new):4} in")
for name, v in OLD.items():
    x, z, r, d, age, way = v["x"], v["z"], v["R"], v["d"], v["age"], np.radians(v["way"]); f = np.array([np.cos(way), np.sin(way)]); left = np.array([f[1], -f[0]]); earth = EARTH[v["like"]]
    pits = [dict(kind="pit", x=x, z=z, R=r, d=d, level=None, axis=way, earth=earth, bare=.35 if age == 1 else .2, rim=.45 if age == 1 else .2)]
    h0 = lambda q: float(under(*q)[0])
    for k in range(v.get("prints", 6)):
        side = 1 if k % 2 else -1; p = np.array([x, z]) + f * (r * 1.9 + 14 + k * 17) + left * side * 26 + rnd.normal(0, 1.5, 2)
        if free(p) > 14 and h0(p) > 2: pits.append(dict(kind="print", x=p[0], z=p[1], R=5.6, d=1.7 if age == 1 else 1.2, level=None, axis=0, earth=earth, bare=.3 if age == 1 else .12))
    gone, new = dig(pits); things = []; h = lambda p: float(floor(new, p[0], p[1])); back = np.array([x, z]) - f * r * .92          # the steps stood behind it
    edge = min(h((x + 1.0 * r * np.cos(a), z + 1.0 * r * np.sin(a))) for a in np.arange(24) / 24 * 2 * np.pi); water = edge - 1.3
    for k in range(9):                                                                       # what is left of its steps: single stones, crooked, going down the side
        p = back + f * (k * 3.9 - 12) + left * rnd.normal(0, .9); y = h(p); s = np.array([3.4, 2.2, 7.0]) * rnd.uniform(.82, 1.18, 3)
        if k in (5,): continue                                                                # one is gone
        if age == 2 and y + .5 < water - 1.6: break
        things.append(dict(what="BankStone", p=[p[0], y + s[1] * .3, p[1]], s=s.tolist(), yaw=float(-way + rnd.normal(0, .28)), tilt=float(rnd.normal(0, .1)), c=[134, 138, 116] if k % 2 else [118, 128, 98]))
    for k in range(4): p = back - f * 9 + left * (9 + k * 5.5); things.append(dict(what="Post", p=[p[0], h(p) + (1.4 if k % 2 else 1.9), p[1]], s=[.6, 3.6, .6], yaw=k, tilt=[.12, -.3, .05, .4][k], c=[96, 82, 66]))
    for k in range(5): a = way + 2.2 + k * .55; p = np.array([x, z]) + r * 1.22 * np.array([np.cos(a), np.sin(a)]); things.append(dict(what="Stone", p=[p[0], h(p) + .4, p[1]], s=[2.6 + k % 3, 1.9 + k % 2, 2.2 + (k * 2) % 3], yaw=k * 1.3, tilt=.2, c=[122, 124, 114]))
    if age == 2: things.append(dict(what="Pond", p=[x, water, z], s=[.3, r * 1.96, r * 1.96], yaw=0, tilt=0, c=[38, 52, 50]))
    for j in range(16 if age == 2 else 7):                                                    # reeds and vines up to the water; ferns where it is dry
        a = way + np.pi + .55 + j * (2 * np.pi - 1.1) / (16 if age == 2 else 7) + rnd.normal(0, .12); u = 1.02
        if age == 2:
            while u > .5 and h((x + u * r * np.cos(a), z + u * r * np.sin(a))) > water - .2: u -= .02
        p = np.array([x, z]) + r * (u + (.02 if j % 3 else .12)) * np.array([np.cos(a), np.sin(a)]); what = ("Fern" if j % 3 == 0 else "Reeds") if age == 2 else ("Fern", "Bush")[j % 2]; things.append(thing(new, what, p[0], p[1], rnd.uniform(.7, 1.1), sink=.1))
    if name == "vineyardPond":
        for j in range(4): a = way + 1.2 + j * .5; p = np.array([x, z]) + r * 1.5 * np.array([np.cos(a), np.sin(a)]); t = thing(new, "VineRow2", p[0], p[1], 1, sink=.05); t["s"] = MEAN["VineRow2"].tolist(); t["s"][2] = min(t["s"][2], 22.); t["yaw"] = float(-a); t["c"] = [79, 90, 52]; things.append(t)
    out[name] = dict(gone=gone, new=new, things=things); print(f"{name:8} {len(gone):3} wedges out, {2 * len(new):4} in, {len(things)} things")
json.dump({n: dict(gone=[dict(p=P[t].tolist(), s=size[t].tolist()) for t in v["gone"]], cut=[T[t].tolist() for t in v["gone"]], new=[(q.round(3).tolist(), c) for q, c in v["new"]], things=v["things"]) for n, v in out.items()}, open("dig.json", "w"))

num = lambda x, d=2: ("%.*f" % (d, x)).rstrip("0").rstrip(".").replace("-0", "-0") or "0"
rows = ""
for n, v in out.items():
    rows += f'\t{n[0].upper() + n[1:]} = {{\n\t\tout = {{ ' + ", ".join("{ %s }" % ", ".join(num(x) for x in (*P[t], *size[t])) for t in v["gone"]) + " },\n\t\tnew = {\n" + "".join("\t\t\t{ %s },\n" % ", ".join([num(x) for p in q for x in p] + [str(int(x)) for x in c]) for q, c in v["new"]) + "\t\t},\n\t\tthings = { " + ", ".join('{ "%s", %s }' % (t["what"], ", ".join(num(x, 3) for x in (*t["p"], *t["s"], t["yaw"], t["tilt"], *t["c"]))) for t in v["things"]) + " },\n\t},\n"
(ROOT / "install/install_boulder_ground.lua").write_text(r'''-- The ground of the boulder crabs (generated by roblox/tools/boulder/dig.py; do not edit).
-- Run in Edit mode. Opens the pits under the six sleeping crabs and those of crabs that left long ago. One whose ground is no longer as it was when this was made is left alone and named.
-- Safe to run again. To undo it all: _G.BoulderUndo = true before running it; what was taken out waits in ServerStorage.BoulderGroundBefore.
local SS, CS = game:GetService("ServerStorage"), game:GetService("CollectionService")
local PITS = {
%ROWS%}
local map = workspace:FindFirstChild("ElysiumMap")
local ground = map and map:FindFirstChild("Ground")
assert(ground, "workspace.ElysiumMap.Ground is not here")
local before = SS:FindFirstChild("BoulderGroundBefore")
if not before then before = Instance.new("Folder") before.Name = "BoulderGroundBefore" before.Parent = SS end
local made = map:FindFirstChild("BoulderPits")
if not made then made = Instance.new("Folder") made.Name = "BoulderPits" made.Parent = map end
local log = {}

local function undo(name)
	local kept = before:FindFirstChild(name)
	if not kept then return end
	for _, tile in ipairs(ground:GetDescendants()) do
		if tile:GetAttribute("BoulderPit") == name then tile.Parent = nil end
	end
	for _, old in ipairs(kept:GetChildren()) do
		local home = ground
		for part in string.gmatch(old:GetAttribute("BoulderHome") or "", "[^/]+") do home = home:FindFirstChild(part) or home end
		old:SetAttribute("BoulderHome", nil)
		old.Parent = home
	end
	kept.Parent = nil
	local things = made:FindFirstChild(name)
	if things then things.Parent = nil end
end
for name in pairs(PITS) do undo(name) end

local function key(x, y, z) return math.floor(x + 0.5) .. "," .. math.floor(y + 0.5) .. "," .. math.floor(z + 0.5) end
local index = {}
if not _G.BoulderUndo then
	for _, d in ipairs(ground:GetDescendants()) do
		if d:IsA("WedgePart") then
			local at = d.Position
			local k = key(at.X, at.Y, at.Z)
			index[k] = index[k] or {}
			table.insert(index[k], d)
		end
	end
end
local function find(row)
	for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
		for _, d in ipairs(index[key(row[1] + dx, row[2] + dy, row[3] + dz)] or {}) do
			if (d.Position - Vector3.new(row[1], row[2], row[3])).Magnitude < 0.1 and (d.Size - Vector3.new(row[4], row[5], row[6])).Magnitude < 0.1 then return d end
		end
	end end end
	return nil
end

-- A triangle as two wedges under its face.
local THICK = 2
local function lay(like, a, b, c, colour, name, parent)
	if (b - a):Cross(c - a).Y < 0 then b, c = c, b end
	local ab, ac, bc = b - a, c - a, c - b
	if ab.Magnitude >= ac.Magnitude and ab.Magnitude >= bc.Magnitude then a, b, c = b, a, c
	elseif ac.Magnitude >= ab.Magnitude and ac.Magnitude >= bc.Magnitude then a, b, c = c, a, b
	else a, b, c = b, c, a end -- now a to b is the longest side and c lies over it
	local along = (b - a).Unit
	local foot = a + along * (c - a):Dot(along)
	local high = c - foot
	local up = along:Cross(high.Unit)
	if up.Y < 0 then up = -up end
	for _, corner in ipairs({ a, b }) do
		local wide = (corner - foot).Magnitude
		if wide < 0.02 or high.Magnitude < 0.02 then continue end
		local w = like:Clone()
		w:ClearAllChildren()
		w.Size = Vector3.new(THICK, high.Magnitude, wide)
		-- a wedge is high at its back (+Z): that is the foot of the height
		local back = (foot - corner).Unit
		local right = high.Unit:Cross(back)
		w.CFrame = CFrame.fromMatrix((c + corner) / 2 - up * THICK / 2, right, high.Unit, back)
		w.Color = colour
		w:SetAttribute("BoulderPit", name)
		w.Parent = parent
	end
end

local GROWN, missing = {}, {}
for _, name in ipairs({ "Bush", "Fern", "Thicket", "Reeds", "BankStone", "MossRock", "Boulder", "VineRow2" }) do GROWN[name] = false end
for _, d in ipairs(map:GetDescendants()) do
	if GROWN[d.Name] == false and d:IsA("MeshPart") then GROWN[d.Name] = d end
end
local names = {}
for name in pairs(PITS) do table.insert(names, name) end
table.sort(names)
for _, name in ipairs(names) do
	if _G.BoulderUndo then table.insert(log, name .. ": as it was") continue end
	local pit, old = PITS[name], {}
	for _, row in ipairs(pit.out) do
		local d = find(row)
		if d then table.insert(old, d) end
	end
	if #old < #pit.out then
		table.insert(log, ("%s: LEFT ALONE, %d of its %d pieces of ground have changed"):format(name, #pit.out - #old, #pit.out))
		continue
	end
	local parent = old[1].Parent
	for _, t in ipairs(pit.new) do
		lay(old[1], Vector3.new(t[1], t[2], t[3]), Vector3.new(t[4], t[5], t[6]), Vector3.new(t[7], t[8], t[9]), Color3.fromRGB(t[10], t[11], t[12]), name, parent)
	end
	local kept = Instance.new("Folder")
	kept.Name = name
	kept.Parent = before
	for _, d in ipairs(old) do
		local way, up = {}, d.Parent
		while up ~= ground do table.insert(way, 1, up.Name) up = up.Parent end
		d:SetAttribute("BoulderHome", table.concat(way, "/"))
		d.Parent = kept
	end
	if #pit.things > 0 then
		local things = Instance.new("Model")
		things.Name = name
		for _, t in ipairs(pit.things) do
			local own = GROWN[t[1]] -- the map's own plants and stones, once more
			if own ~= nil then
				if not own then missing[t[1]] = true continue end
				local p, paint = own:Clone(), t[1] == "BankStone" or t[1] == "MossRock" or t[1] == "Boulder"
				CS:RemoveTag(p, "Sways")
				p.Size, p.CFrame = Vector3.new(t[5], t[6], t[7]), CFrame.new(t[2], t[3], t[4]) * CFrame.Angles(0, t[8], t[9])
				p.Anchored, p.CanTouch, p.CanCollide = true, false, paint and t[1] ~= "BankStone" or t[7] > 4 and t[1] == "BankStone"
				if paint then -- stone of the same rock as the crab
					local skin = p:FindFirstChildOfClass("SurfaceAppearance")
					if skin then skin.Parent = nil end
					p.TextureID, p.Material, p.Color = "", Enum.Material.Slate, Color3.fromRGB(t[10], t[11], t[12])
				end
				p.Parent = things
				continue
			end
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanTouch = t[1], true, false
			p.Size = Vector3.new(t[5], t[6], t[7])
			p.CFrame = CFrame.new(t[2], t[3], t[4]) * CFrame.Angles(0, t[8], t[9])
			p.Color, p.Material = Color3.fromRGB(t[10], t[11], t[12]), t[1] == "Post" and Enum.Material.WoodPlanks or Enum.Material.Slate
			if t[1] == "Pond" then
				p.Shape, p.Material, p.Transparency, p.CanCollide, p.CastShadow = Enum.PartType.Cylinder, Enum.Material.Glass, 0.08, false, false
				p.CFrame = CFrame.new(t[2], t[3], t[4]) * CFrame.Angles(0, 0, math.pi / 2)
			end
			CS:AddTag(p, "NoGrass")
			p.Parent = things
		end
		things.Parent = made
	end
	table.insert(log, ("%s: %d pieces of ground out, %d laid"):format(name, #old, #pit.new))
end
for name in pairs(missing) do table.insert(log, "no " .. name .. " on this map: left out") end
if _G.BoulderUndo then
	before.Parent = nil
	made.Parent = nil
	_G.BoulderUndo = nil
end
local report = SS:FindFirstChild("BoulderGroundReport") or Instance.new("StringValue")
report.Name, report.Value, report.Parent = "BoulderGroundReport", table.concat(log, "\n"), SS
print("Boulder ground:\n" .. report.Value)
'''.replace("%ROWS%", rows)); print("things and ground written")
