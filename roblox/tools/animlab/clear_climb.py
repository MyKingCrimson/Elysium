"""What a climber's body (0.8 studs round its middle) goes through on the way up a ship's shrouds: clear_climb.py TRACK FLEET_MODELS_ROOT
TRACK: output of `run.py LUAU . climbs.luau track`. Sails are listed apart: they turn see-through for the climber."""
import json, struct, sys, pathlib, collections
import numpy as np
from scipy.spatial import cKDTree
ROOT = pathlib.Path(sys.argv[2])
MODELS = {"StormCutter": "class-1-and-2/models/cutter", "Longship": "class-1-and-2/models/longship", "Cog": "class-1-and-2/models/cog", "WhiteOak": "class-3/models/whiteoak", "Jaeger": "class-3/models/jaeger", "Bulwark": "../great-ships-upload/Bulwark", "Deepmaw": "../great-ships-upload/Deepmaw"}
def load(path):
    b = open(path, "rb").read(); n, = struct.unpack_from("<I", b, 12); j = json.loads(b[20:20+n]); data = b[28+n:]; out = []
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]; c = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        return np.frombuffer(data, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    for nd in j["nodes"]:
        if "mesh" in nd:
            for p in j["meshes"][nd["mesh"]]["primitives"]:
                out.append((nd["name"], acc(p["attributes"]["POSITION"])[acc(p["indices"]).reshape(-1).astype(int)].reshape(-1, 3, 3) + np.array(nd.get("translation", [0, 0, 0]))))
    return out
def points(tris, step=.5):
    L = np.clip(np.ceil(np.linalg.norm(tris - np.roll(tris, 1, 1), axis=2).max(1) / step), 1, 90).astype(int); out = []
    for lv in np.unique(L):
        t = tris[L == lv]; a, b = np.array([(x / lv, y / lv) for x in range(lv + 1) for y in range(lv + 1 - x)]).T
        out.append((t[:, None, 0] * (1 - a - b)[:, None] + t[:, None, 1] * a[:, None] + t[:, None, 2] * b[:, None]).reshape(-1, 3))
    return np.concatenate(out)
tracks = collections.defaultdict(list)
for line in open(sys.argv[1]):
    h, n, mode, x, y, z, t = line.split(); tracks[h].append((int(n), mode, float(x), float(y), float(z), float(t)))
for h, rows in tracks.items():
    meshes = collections.defaultdict(list)
    for name, t in load(ROOT / (MODELS[h] + ".glb")):
        if not any(k in name for k in ("Rope", "Stump", "Mended", "Iron", "Furled")): meshes[name].append(t)
    P = np.array([r[2:5] for r in rows]); box = (P.min(0) - 2, P.max(0) + 2)
    for name, ts in meshes.items():
        t = np.concatenate(ts); t = t[(t.max(1) > box[0]).all(1) & (t.min(1) < box[1]).all(1)]
        if not len(t): continue
        d, _ = cKDTree(points(t)).query(P, distance_upper_bound=.8)
        for n in sorted({r[0] for r in rows}):
            k = [i for i, r in enumerate(rows) if r[0] == n and d[i] < .8]
            if k: print(h, n, name, "sail" if "Sail" in name else "SOLID", "nearest %.2f" % d[k].min(), {m: (round(min(rows[i][3] for i in k if rows[i][1] == m), 1), round(max(rows[i][3] for i in k if rows[i][1] == m), 1)) for m in dict.fromkeys(rows[i][1] for i in k)})
