#!/usr/bin/env python3
"""python3 run.py LUAU RIG.json SCENE > scene.json   (scenes: feed, hark, speak, fight, letgo, all, cost, reach, hits, client, server, crawl SCENE [check] (without a sleeper: rest, crawl, turn, notice, fight, cost))
RIG.json is FieldKeeper.json after hinges.py."""
import pathlib, subprocess, sys, tempfile
import parts as PARTS
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
lab = here.parent / "animlab"
rig = PARTS.load(sys.argv[2])["parts"]
mods = "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "StrikeFlow", "EyeCluster", "KeeperMotion", "KeeperCrawl", "KeeperRig", "KeeperAttacks"))
if sys.argv[3] == "client": mods += f'MODS["CreatureMeshes"]=function(script)\n{(root / "src/shared/CreatureMeshes.lua").read_text()}\nend\n' + f'MODS["KeeperClient"]=function(script)\n{(root / "src/client/KeeperClient.client.lua").read_text()}\nend\n'
if sys.argv[3] == "server": mods += "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/{m2}.lua").read_text()}\nend\n' for m, m2 in (("ClingerMotion", "shared/ClingerMotion"), ("CreatureData", "shared/CreatureData"), ("CreatureReach", "server/CreatureReach"), ("CreatureStrikes", "server/CreatureStrikes"))) + f'MODS["CombatServer"]=function(script)\n{(root / "src/server/CombatServer.server.lua").read_text()}\nend\n'
s = f"CLOCK=os.clock\nRIG={PARTS.lua({n: PARTS.keep(p) for n, p in rig.items()})}\n" + mods + ((lab / "engine.luau").read_text() if sys.argv[3] == "server" else "") + (here / (f"{sys.argv[3]}_test.luau" if sys.argv[3] in ("client", "server") else "crawl.luau" if sys.argv[3] == "crawl" else "keeper.luau")).read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "keeper.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), *sys.argv[4 if sys.argv[3] == "crawl" else 3:]]))
