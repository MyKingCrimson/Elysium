#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json SCENE > scene.json   (scenes: feed, hark, speak, fight, letgo, all, cost, reach, hits, client, server, crawl SCENE [check] (without a sleeper: rest, crawl, turn, notice, fight, cost))
RIG.json is the `parts` of FieldKeeper.json (name -> parent, pivot, centre, along)."""
import json, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
lab = here.parent / "animlab"
rig = json.load(open(sys.argv[2])); rig = rig.get("parts", rig)
lua = lambda v: "{" + ",".join(f"{x}" for x in v) + "}"
r = ",".join(f'["{n}"]={{pivot={lua(p["pivot"])},centre={lua(p["centre"])}' + (f',parent="{p["parent"]}"' if p.get("parent") else "") + (f',along={lua(p["along"])}' if p.get("along") else "") + (f',hinge={lua(p["hinge"])}' if p.get("hinge") else "") + "}" for n, p in rig.items())
mods = "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "StrikeFlow", "KeeperMotion", "KeeperCrawl", "KeeperRig", "KeeperAttacks"))
if sys.argv[3] == "client": mods += f'MODS["KeeperClient"]=function(script)\n{(root / "src/client/KeeperClient.client.lua").read_text()}\nend\n'
if sys.argv[3] == "server": mods += f'MODS["CombatServer"]=function(script)\n{(root / "src/server/CombatServer.server.lua").read_text()}\nend\n'
s = f"CLOCK=os.clock\nRIG={{{r}}}\n" + mods + (here / (f"{sys.argv[3]}_test.luau" if sys.argv[3] in ("client", "server") else "crawl.luau" if sys.argv[3] == "crawl" else "keeper.luau")).read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "keeper.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), *sys.argv[4 if sys.argv[3] == "crawl" else 3:]]))
