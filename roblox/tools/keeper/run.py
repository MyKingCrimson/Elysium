#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json SCENE > scene.json   (scenes: feed, hark, speak, fight, letgo, all, cost, reach, hits, client)
RIG.json is the `parts` of FieldKeeper.json (name -> parent, pivot, centre, along)."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
lab = here.parent / "animlab"
rig = json.load(open(sys.argv[2])); rig = rig.get("parts", rig)
lua = lambda v: "{" + ",".join(f"{x}" for x in v) + "}"
r = ",".join(f'["{n}"]={{pivot={lua(p["pivot"])},centre={lua(p["centre"])}' + (f',parent="{p["parent"]}"' if p.get("parent") else "") + (f',along={lua(p["along"])}' if p.get("along") else "") + (f',hinge={lua(p["hinge"])}' if p.get("hinge") else "") + "}" for n, p in rig.items())
mods = "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("KeeperMotion", "KeeperRig", "KeeperAttacks"))
if sys.argv[3] == "client": mods += f'MODS["KeeperClient"]=function(script)\n{(root / "src/client/KeeperClient.client.lua").read_text()}\nend\n'
s = f"RIG={{{r}}}\n" + mods + (here / ("client_test.luau" if sys.argv[3] == "client" else "keeper.luau")).read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "keeper.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), *sys.argv[3:]]))
