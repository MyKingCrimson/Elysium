"""The floors of the five woods for the art style thread's pictures, placed by the game's own rules (GrassWoodFloor.lua).

  python3 wood_floor.py <luau> <five-woods folder> <things.json> <out folder> Elven [Hollow ...]
Writes <Wood>.glb (one mesh per kind, root at 0, size 1 x 1 x 1, y up, colours in the vertices) and <Wood>.json.
"""
import json, math, os, struct, subprocess, sys
import numpy as np
import make_meadow_meshes as meadow, make_wood_floor_meshes as woodm

HERE = os.path.dirname(os.path.abspath(__file__))
EYES = dict(Hollow=(-993, -5540, -912, -5568), Elven=(1772, 2243, 1826, 2184), Working=(-2655, -1590, -2594, -1532))  # newer than the ground files: eye, look
REACH = dict(all=125, small=70)  # studs from the eye


def rows(luau, wood, g, things, added):
    eye, x0, z0, step = EYES.get(wood, g["eye"])[:2], float(g["x0"]), float(g["z0"]), float(g["step"])
    n = g["height"].shape[0]
    num = lambda a: '"' + ",".join("%.2f" % v for v in np.asarray(a).ravel()) + '"'
    size = lambda t: max(.6, min(t[5], t[7]) * .5)
    T = []
    for t in things:
        if t[0] in ("Bell", "Drift", "Litter", "Pad", "Caps", "Bush") or t[1] == "HeadRest": continue
        half = [t[5] / 2, t[7] / 2]
        if t[0] == "Trunk": half = [max(1.2, t[6] * .022)] * 2   # the block round a whole tree is no trunk
        if t[0] == "Ring": half = [4, 4]
        if t[0] == "Stump": half = [t[5] * .33] * 2
        T.append((t[0], t[2], t[4], half[0], half[1], t[8]))
    for k, x, z, s, r in added: T.append(("Trunk", x, z, 1.9 * s, 1.9 * s, 0))
    if wood == "Hollow": T += [("Bed", -946., -5549., 2.7, 2.7, 0), ("Bed", -952.5, -5557.5, 2.7, 2.7, 0), ("Stone", -938, -5558, 4, 4, 0)]
    if wood == "Working": T.append(("Yard", -2612.5, -1554, 36, 36, 0))
    T = [t for t in T if math.hypot(t[1] - eye[0], t[2] - eye[1]) < 190]
    lua = '''local Random={new=function(seed) local s=seed%2147483647 if s<=0 then s+=2147483646 end return {NextNumber=function() s=s*48271%2147483647 return s/2147483647 end} end}
local Color3={fromRGB=function() end}
local Floor=(function()
''' + open(os.path.join(HERE, "../../src/shared/GrassWoodFloor.lua")).read() + f'''
end)()
local function nums(s) local t=string.split(s,",") for i,v in t do t[i]=tonumber(v) end return t end
local X0,Z0,S,N={x0},{z0},{step},{n}
local H,D=nums({num(g["height"])}),nums({num(g["path_distance"])})
local function at(G,x,z) local a,b=(x-X0)/S,(z-Z0)/S local i,j=math.floor(a),math.floor(b) a-=i b-=j
 local k=i*N+j+1 return (G[k]*(1-b)+G[k+1]*b)*(1-a)+(G[k+N]*(1-b)+G[k+N+1]*b)*a end
local T={{}} local function t(g,x,z,a,b,r) T[g]=T[g] or {{}} table.insert(T[g],{{x=x,z=z,a=a,b=b,c=math.cos(r),s=math.sin(r),size=a}}) end
''' + "\n".join('t("%s",%.1f,%.1f,%.2f,%.2f,%.2f)' % t for t in T) + f'''
local ask={{extra=true}}
function ask.ground(x,z) return at(H,x,z) end
function ask.path(x,z) return at(D,x,z) end
function ask.near(x,z,g,reach)
 if g=="Edge" then local d=at(D,x,z) return d<reach and d or nil end
 local best,lies for _,q in T[g] or {{}} do local dx,dz=x-q.x,z-q.z if math.abs(dx)<60 and math.abs(dz)<60 then
  local u,v=math.abs(dx*q.c-dz*q.s)-q.a,math.abs(dx*q.s+dz*q.c)-q.b local d=math.sqrt(math.max(u,0)^2+math.max(v,0)^2) if d<reach and (not best or d<best) then best,lies=d,math.atan2(q.s,q.c) end end end return best,lies end
function ask.things(cx,cz,g) local o={{}} for _,q in T[g] or {{}} do if q.x//16==cx and q.z//16==cz then table.insert(o,q) end end return o end
local ex,ez=(...) and 0 or {eye[0]},{eye[1]}
for cx=(ex-{REACH["all"]})//16,(ex+{REACH["all"]})//16 do for cz=(ez-{REACH["all"]})//16,(ez+{REACH["all"]})//16 do
 for _,p in Floor.plants("{wood}",cx,cz,ask) do print(string.format("%s %.2f %.2f %.2f %.2f %.2f %.2f %.3f %.3f %.3f %.3f %.3f",p.kind,p.x,p.y,p.z,p.w,p.h,p.turn,p.r,p.g,p.b,p.sx,p.sz)) end
end end
'''
    f = "/tmp/wf_%s.luau" % wood
    open(f, "w").write(lua)
    out = subprocess.run([luau, f], capture_output=True, text=True)
    assert out.returncode == 0, (out.stdout[-500:], out.stderr[-500:])
    return [[q[0]] + [float(v) for v in q[1:]] for q in (l.split() for l in out.stdout.splitlines())]


def thin(rows, g, wood):
    """What a picture from one eye needs: nothing behind it, light forms far off, the look at the wood's own thing kept open."""
    (ex, ez), (lx, lz) = (EYES[wood][:2], EYES[wood][2:]) if wood in EYES else (g["eye"][:2], g["look"][:2]); L = math.hypot(lx - ex, lz - ez); fx, fz = (lx - ex) / L, (lz - ez) / L
    for q in rows:
        k, x, y, z, w, h = q[:6]; dx, dz = x - ex, z - ez; f, s, d = dx * fx + dz * fz, abs(dz * fx - dx * fz), math.hypot(dx, dz)
        if f < -3 or s > max(f, 0) * 1.1 + 12 or d > REACH["all"] or d < 3.4: continue
        if k in ("PaleCaps", "Game_Caps", "Trodden1", "Trodden2") and d > REACH["small"]: continue
        if k in ("LaceFern", "Bilberry", "Ivy", "Shoots") and d > 48: q[0] += "Far"
        if k == "Game_Bell" and d > 48: q[0] = "WoodBellFar"
        if k in ("Bramble", "Nettle", "Dock") and d > 60: q[0] += "Far"
        if k.startswith("Tuft") and d < 34: q[0] = "Clump%d" % (1 + int(q[6] * 10) % 3)
        if s < 3 + f * .1 and 0 < f < L * .9 and h > 1.8: q[5] = 1.8
        yield q


def one_sided(m):
    """Leaves are made twice, once for each side; a renderer that shows both sides needs them once."""
    P = np.array(m["v"]).reshape(-1, 9).round(3); seen, keep = set(), []
    for i, p in enumerate(P):
        k = tuple(sorted(map(tuple, p.reshape(3, 3))))
        if k not in seen: seen.add(k); keep.append(i)
    return {k: np.array(m[k]).reshape(-1, 9)[keep].ravel() for k in "vnc"}


def glb(path, meshes):
    """Plain glTF 2.0: positions, normals, colours; no pictures, no materials but one."""
    blob, acc, views, ms, nodes = b"", [], [], [], []
    lin = lambda c: np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    for name, m in meshes.items():
        m, attr = one_sided(m), {}
        for key, a in (("POSITION", m["v"]), ("NORMAL", m["n"]), ("COLOR_0", m["c"])):
            a = np.array(a, np.float32).reshape(-1, 3)
            if key == "NORMAL": a = a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-6)
            if key == "COLOR_0": a = lin(a)
            a = a.astype("<f4"); attr[key] = len(acc)
            acc.append(dict(bufferView=len(views), componentType=5126, count=len(a), type="VEC3", **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if key == "POSITION" else {})))
            views.append(dict(buffer=0, byteOffset=len(blob), byteLength=a.nbytes, target=34962)); blob += a.tobytes()
        ms.append(dict(name=name, primitives=[dict(attributes=attr, material=0)])); nodes.append(dict(name=name, mesh=len(ms) - 1))
    doc = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=ms, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))],
                          materials=[dict(name="plants", doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=1))])).encode()
    doc += b" " * (-len(doc) % 4)
    open(path, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(doc) + len(blob)) + struct.pack("<I4s", len(doc), b"JSON") + doc + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


if __name__ == "__main__":
    luau, src, things, out = sys.argv[1:5]; M = {**meadow.build(), **woodm.build()}; things = json.load(open(things)); os.makedirs(out, exist_ok=True)
    for wood in sys.argv[5:]:
        g = np.load(f"{src}/src/ground-{wood}.npz"); added = json.load(open(f"{src}/src/plan-{wood}.json"))["added"]
        R = list(thin(rows(luau, wood, g, things[wood], added), g, wood)); kinds = sorted({q[0] for q in R})
        glb(f"{out}/{wood}.glb", {k: M[k] for k in kinds})
        json.dump(dict(wood=wood, columns=["kind", "x", "y", "z", "width", "height", "turn", "r", "g", "b", "slope_x", "slope_z"], plants=[[q[0]] + [round(v, 3) for v in q[1:]] for q in R]), open(f"{out}/{wood}.json", "w"))
        open(f"{out}/plants.py", "w").write(open(os.path.join(HERE, "wood_floor_add.py")).read())
        from collections import Counter
        print(wood, len(R), "plants", sum(M[q[0]]["tris"] for q in R), "triangles", dict(Counter(q[0] for q in R)))
