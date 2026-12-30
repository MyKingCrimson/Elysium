#!/usr/bin/env python3
"""Runs a scene on a ship or in the water with the game's own movement, ship, sea and diving code; prints one JSON of frames.
  python3 water.py LUAU ROBLOX_DIR SHIPS_DIR SEA_SHARED_DIR DIVING_DIR SCENE.luau [args]
SHIPS_DIR and DIVING_DIR are roblox/ships and roblox/diving, SEA_SHARED_DIR is roblox/sea/src/shared (each from its own branch)."""
import os, pathlib, re, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent
luau, root, ships, sea, diving, scene = sys.argv[1], *map(pathlib.Path, sys.argv[2:7])
def fix(s):
    s = re.sub(r'^local here = script\.Parent :: any$', '', s, flags=re.M)
    s = re.sub(r'require\(here:WaitForChild\("(\w+)"\)\)', r'require({ __mod = "\1" })', s)
    s = re.sub(r'require\((?:here|script\.Parent)\.(\w+)\)', r'require({ __mod = "\1" })', s)
    return re.sub(r'require\("\./(\w+)"\)', r'require({ __mod = "\1" })', s).replace("--!strict", "")
files = [ships / (n + ".lua") for n in ("ShipConfig", "ShipSim", "ShipDeck")] + sorted(p for p in sea.glob("*.lua") if p.stem.startswith("Sea")) + [diving / (n + ".lua") for n in ("DiveConfig", "DiveRules", "DiveMove", "SwimPose")]
s = "".join('\nMODS["%s"] = function(script)\n%s\nend\n' % (p.stem, fix(p.read_text())) for p in files)
for pair in filter(None, os.environ.get("EXTRA", "").split(",")):  # EXTRA=Name=file,... : more modules, such as the shore of the sea viewer
    s += '\nMODS["%s"] = function(script)\n%s\nend\n' % (pair.split("=")[0], pathlib.Path(pair.split("=")[1]).read_text())
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(s + "\n" + (diving / "film/diver.luau").read_text() + "\n" + (here / "aboard.luau").read_text() + "\n" + (here / "shore.luau").read_text() + "\n" + scene.read_text())
sys.exit(subprocess.call([sys.executable, str(here / "run.py"), luau, str(root), f.name, *sys.argv[7:]]))
