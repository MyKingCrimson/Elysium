#!/usr/bin/env python3
"""python3 home.py LUAU   Runs the kobolds' home offline (home.luau), with the installers' patches in place."""
import importlib.util, pathlib, sys
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
spec = importlib.util.spec_from_file_location("home", root / "kobold-home/patches.py"); H = importlib.util.module_from_spec(spec); spec.loader.exec_module(H)
code = (here / "run.py").read_text().replace("pathlib.Path(__file__)", f"pathlib.Path({str(here / 'run.py')!r})").replace('(here / "test.luau")', '(here / "home.luau")')
code = code.replace('def text(side', 'for path, ps in HOME: hunks[path.split(".")[-1]] = hunks.get(path.split(".")[-1], []) + ps\ndef text(side').replace('[("server", "KoboldReach")]', '[("server", m) for m in ("KoboldReach", "KoboldSmall", "KoboldDen", "KoboldMind", "KoboldHome")]')
setup = """MINE = { origin = CFrame.new(-700, 250, 300) * CFrame.Angles(0, math.pi / 2, 0) } MODS.MinePlace = true CACHE.MinePlace = { records = { CoalCave = MINE } }
services.ReplicatedStorage.GetAttribute = function() return true end
services.Players.PlayerRemoving = signal()
SERVICE.start()
"""  # the mine stands before the creatures begin
code = code.replace('cut = test.index(', f'test = test.replace("SERVICE.start()\\n", {setup!r}, 1); cut = test.index(')
assert "HOME" in code and "KoboldDen" in code
sys.argv = [sys.argv[0], sys.argv[1], "home"]
exec(compile(code, "run.py", "exec"), {"HOME": H.PATCHES[:4], "__name__": "__main__", "__file__": __file__})
