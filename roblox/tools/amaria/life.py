#!/usr/bin/env python3
"""python3 life.py LUAU   Runs the places of Amaria's corrupted offline (life.luau): run.py with the patches of amaria-life on top. PLACE=FOLDER as in run.py."""
import importlib.util, pathlib, sys
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
spec = importlib.util.spec_from_file_location("life", root / "amaria-life/patches.py"); L = importlib.util.module_from_spec(spec); spec.loader.exec_module(L)
code = (here / "run.py").read_text()
def swap(old, new):
    global code
    assert code.count(old) == 1, old; code = code.replace(old, new)
swap("def text(side", 'for path, ps in LIFE: hunks[path.split(".")[-1]] = hunks.get(path.split(".")[-1], []) + ps\ndef text(side')
swap('+ [("server", "AmariaReach")]', '+ [("server", "AmariaReach"), ("server", "AmariaPlaces"), ("shared", "AmariaLife"), ("client", "AmariaPatches.client")]')
swap('(here / "test.luau").read_text()', '(here / "test.luau").read_text().split("-- Each notices", 1)[0] + (here / "life.luau").read_text()')
swap("s += engine + test[:cut]", "test = test.replace('SERVICE.start()\\n', (here / 'life_before.luau').read_text() + 'SERVICE.start()\\n', 1); cut = test.index('PARTS[ARGS[1]]()')\ns += engine + test[:cut]")
sys.argv = [sys.argv[0], sys.argv[1], "life"]
exec(compile(code, "run.py", "exec"), {"LIFE": L.PATCHES[:1], "__name__": "__main__", "__file__": str(here / "run.py")})
