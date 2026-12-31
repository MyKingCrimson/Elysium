#!/usr/bin/env python3
"""python3 run.py LUAU CLOTH_DIR SCENE WEAPON KINDS [WIND [30|uneven]] > out.json : the game's ClothSim on a body playing an animlab scene (dashes, traverse, gait ...).
SCENE may also be a .json that animlab wrote; its "wet": [first, last] are the frames in which the body has the attribute SeaSwim.
Env ARMOUR = a dressed body from dress.py: the cloth then hangs over that armour.
CLOTH_DIR holds ClothSim, ClothSolver and ClothData (an older copy gives the "before"). Prints a table to stderr: per part of the scene
the worst tear (length of a mesh edge over its length at rest), depth inside a limb, speed of the sheet, and the mean and most of it that is inside a limb below the first row."""
import base64, importlib.util, json, math, os, pathlib, subprocess, sys, tempfile, types
here = pathlib.Path(__file__).resolve().parent; root = here.parents[1]; lab = root / "tools/animlab"
luau, cloth, scene, weapon, kinds = sys.argv[1:6]; wind = "".join(f',"{a}"' for a in sys.argv[6:8])
body = json.load(open(scene)) if scene.endswith(".json") else json.loads(subprocess.run([sys.executable, str(lab / "run.py"), luau, str(root), "scenes.luau", scene, weapon], capture_output=True, text=True, check=True).stdout)
s = f"HILL={os.environ.get('HILL', 0)}\n" + (lab / "shim.luau").read_text() + f'\nARGS={{"{kinds}"{wind}}}\n'
# the real meshes: their points, folds, weights and maps, from the script that builds them (it needs Blender only to write the files)
sys.modules["bpy"] = types.ModuleType("bpy")
spec = importlib.util.spec_from_file_location("cloth_meshes", root / "models/cloth/cloth_meshes.py"); meshes = importlib.util.module_from_spec(spec); sys.modules["cloth_meshes"] = meshes; spec.loader.exec_module(meshes)
sys.path.append(str(root / "models/cloth")); import panel_cloths, petal_cloths  # noqa: E401,F401  they add the ladies' kinds to cloth_meshes
studio = lambda p: f"Vector3.new({-p[0]:.4f},{p[2]:.4f},{p[1]:.4f})"
if os.environ.get("ARMOUR"):
    span = lambda p, k: (min(p[k::3]), max(p[k::3]))
    pieces = [(q["limb"], [span(q["p"], k) for k in range(3)]) for q in json.load(open(os.environ["ARMOUR"]))["pieces"] if not q["body"]]
    three = lambda v: "Vector3.new(" + ",".join(f"{x:.4f}" for x in v) + ")"
    s += "ARMOUR={" + ",".join(f'{{"{limb}",{three([(a + b) / 2 for a, b in box])},{three([b - a for a, b in box])}}}' for limb, box in pieces) + "}\n"
skins, s = {}, s + "SHAPE={}\n"
for k in kinds.split(","):
    m = meshes.sheet(k); g = m["grid"]; n = len(g[0])
    cuts = [c + 1 for c in range(n - 1) if math.dist(g[0][c], g[0][c + 1]) < 1e-6]
    verts = ",".join("{" + studio(v) + "".join(f",{r * n + c + 1},{x:.4f}" for (c, r), x in w.items() if x > 1e-4) + "}" for v, w in zip(m["verts"], m["weights"]))
    s += f'SHAPE["{k}"]={{cols={n},rows={len(g)},rest={{{",".join(studio(p) for row in g for p in row)}}},cuts={{{",".join(f"[{c}]=true" for c in cuts)}}},verts={{{verts}}}}}\n'
    with tempfile.TemporaryDirectory() as d:
        meshes.paint_map(pathlib.Path(d) / "map.png", coat=k in meshes.COATS, kind=k); png = base64.b64encode((pathlib.Path(d) / "map.png").read_bytes()).decode()
    skins[k] = {"faces": [list(map(int, f)) for f in m["faces"]], "uvs": [[round(float(x), 4) for x in uv] for uv in m["uvs"]], "map": "data:image/png;base64," + png}
for m in ("ClothData", "ClothSolver", "ClothSim"):
    s += f'MODS["{m}"]=function(script) local vector = VECTOR\n{(pathlib.Path(cloth) / f"{m}.lua").read_text()}\nend\n'
s += "WET={%d,%d}\n" % tuple(body.get("wet", (0, -1)))
s += f"WINDY={next((a for a, n in body['marks'] if n.endswith('wind')), 0)}\n"
s += "FRAMES={" + ",".join("{" + ",".join(map(str, f[:105])) + "}" for f in body["frames"]) + "}\n" + (here / "worn.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "worn.luau"; f.write_text(s)
    r = subprocess.run([luau, "-O2", "--codegen", str(f)], capture_output=True, text=True)
if not r.stdout.startswith("{"): sys.exit(r.stdout + r.stderr)
body |= json.loads(r.stdout)
for k in skins: body["cloth"][k] |= skins[k]
json.dump(body, sys.stdout)
marks = body["marks"] + [[len(body["frames"]), ""]]
for k, c in body["cloth"].items():
    print(f"{k}: worst tear x, depth in a limb, studs/s, % poked through (mean, most), jump (mean, most), studs under the ground", file=sys.stderr)
    for (a, name), (b, _) in zip(marks, marks[1:]):
        q = c["stats"][a:b]
        if q: print(f"  {name or '-':16s} {max(x[0] for x in q):6.2f} {max(x[1] for x in q):6.2f} {max(x[2] for x in q):7.1f} {sum(x[3] for x in q) / len(q):6.2f} {max(x[3] for x in q):5.1f} {sum(x[4] for x in q) / len(q):6.3f} {max(x[4] for x in q):5.2f} {max(x[5] for x in q):6.2f}", file=sys.stderr)
print(f"{body['us']:.0f} us a frame here (tables for vectors: compare, do not quote)", file=sys.stderr)
