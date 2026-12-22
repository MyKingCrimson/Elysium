"""Runs the client side of daily life (LifeShow, LifeFx) on the creator's Roblox stand-ins: one evening and one morning in
Hearthholm with two dozen bodies, tools, sparks, nods, smoke and the bedrolls' story flag.

Usage: python3 roblox/lore/offline-tests/show_test.py <path to luau>
"""
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FILES = {n: f"lore/shared/{n}.lua" for n in ("LifePath", "LifeData", "LifeMaps", "LifeActs", "LifeProps", "LoreUiConfig", "LifeFx", "LifeShow")}
FILES["WorldTime"] = "src/shared/WorldTime.lua"
out = [(ROOT / "creator" / "offline-tests" / "roblox_stub.luau").read_text(), (HERE / "show_stub.luau").read_text()]
for name, rel in FILES.items():
    text = "\n".join(line[len("export "):] if line.startswith("export type ") else line for line in (ROOT / rel).read_text().splitlines())
    out.append(f'MODS["{name}"] = function()\n{text}\nend')
out.append((HERE / "show_test.luau").read_text())
with tempfile.TemporaryDirectory() as tmp:
    path = pathlib.Path(tmp) / "show.luau"
    path.write_text("\n".join(out))
    sys.exit(subprocess.run([sys.argv[1], str(path)]).returncode)
