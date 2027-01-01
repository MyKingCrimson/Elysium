"""Runs the client side of daily life (LifeShow, LifeFx) on the creator's Roblox stand-ins: one evening and one morning in
Hearthholm with two dozen bodies, tools, sparks, nods, smoke and the bedrolls' story flag.

Usage: python3 roblox/lore/offline-tests/show_test.py <path to luau> [asleep|crew|square|woods|flowers]
asleep = with daily life switched off as tools/life/life_switch.lua does it. crew = the timber river: hands on the tools on bodies of several sizes, trunk, log, raft and mark. square = Astorre: scales, cloth, hourglass, customers. woods = the people of the woods and fields, who stand without a day plan.
"""
import pathlib
import re
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FILES = {n: f"lore/shared/{n}.lua" for n in ("LifePath", "LifeData", "LifeMaps", "LifeActs", "LifeProps", "LoreUiConfig", "LifeFx", "LifeHands", "LifeWork", "LifeCraftTwo", "LifeCraftThree", "LifeCraftFour", "LifeCraft", "LifeShow")}
FILES["WorldTime"] = "src/shared/WorldTime.lua"
FILES["WeaponAnims"] = "src/shared/WeaponAnims.lua"
out = [(ROOT / "creator" / "offline-tests" / "roblox_stub.luau").read_text(), (HERE / "show_stub.luau").read_text()]
ASLEEP = "asleep" in sys.argv[2:]
EDITS = re.findall(r'\{ "(\w+)", "(.+?)", "(.+?)" \},', (ROOT / "tools" / "life" / "life_switch.lua").read_text())
for name, rel in FILES.items():
    source = (ROOT / rel).read_text()
    for script, awake, off in EDITS if ASLEEP else []:
        source = source.replace(awake, off) if script == name else source
    text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in source.splitlines())
    out.append(f'MODS["{name}"] = function()\n{text}\nend')
out.append((HERE / ("asleep_test.luau" if ASLEEP else "crew_test.luau" if "crew" in sys.argv[2:] else "square_test.luau" if "square" in sys.argv[2:] else "flowers_test.luau" if "flowers" in sys.argv[2:] else "woods_test.luau" if "woods" in sys.argv[2:] else "show_test.luau")).read_text())
with tempfile.TemporaryDirectory() as tmp:
    path = pathlib.Path(tmp) / "show.luau"
    path.write_text("\n".join(out))
    sys.exit(subprocess.run([sys.argv[1], str(path)]).returncode)
