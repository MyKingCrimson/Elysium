#!/usr/bin/env python3
"""python3 moray.py LUAU SCENE > scene.json : the Moray's movements offline (scenes: rest, strike, up, behind, lamp, all; check: numbers over many aims)."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
s = "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/shared/{m}.lua").read_text()}\nend\n' for m in ("MotionMath", "StrikeFlow", "BoneRig", "MorayRig", "MorayMotion"))
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "moray.luau"; f.write_text(s + (here / "moray.luau").read_text())
    sys.exit(subprocess.call([sys.executable, str(here.parent / "animlab/run.py"), sys.argv[1], str(root), str(f), *sys.argv[2:]]))
