#!/usr/bin/env python3
"""Runs the crafting framework's offline tests with the Luau CLI (no Studio needed).

  python3 run.py /path/to/luau            selftest (anti-cheat, grades, bulk odds, unlocks, refunds)
  python3 run.py /path/to/luau sim        grade distribution table (single craft vs bulk)
  python3 run.py /path/to/luau lengths    rhythm minigame length per difficulty

The Luau CLI is at https://github.com/luau-lang/luau/releases. shim.luau stands in
for the few Roblox globals the shared modules touch (Random, Color3, require by name).
"""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent
src = here.parent
luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
which = sys.argv[2] if len(sys.argv) > 2 else "selftest"
test = {"selftest": "selftest.luau", "sim": "grade-sim.luau", "lengths": "rhythm-lengths.luau"}[which]
mods = ["CraftConfig", "CraftData", "RecipeConfig", "Recipes", "RhythmMap", "RecipeService"]
s = (here / "shim.luau").read_text()
for m in mods:
    s += f'\nMODS["{m}"] = function(script)\n{(src / (m + ".lua")).read_text()}\nend\n'
s += "\n" + (here / test).read_text()
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(s)
sys.exit(subprocess.call([luau, f.name]))
