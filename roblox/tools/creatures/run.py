#!/usr/bin/env python3
"""python3 run.py LUAU [cost]   Runs CombatServer, CreatureService and CreatureClient together offline (test.luau)."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
MODULES = {
    "shared": ("MotionMath", "StrikeFlow", "EyeCluster", "KeeperMotion", "KeeperRig", "KeeperAttacks", "ClingerMotion", "ClingerRig", "CreatureData", "CreatureMeshes", "CreaturePoses"),
    "server": ("CombatServer.server", "CreatureStrikes", "CreatureMinds", "CreatureService"),
    "client": ("CreatureClient.client",),
}
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(
    f'MODS["{m.split(".")[0]}"]=function(script)\n{(root / f"src/{side}/{m}.lua").read_text()}\nend\n' for side, names in MODULES.items() for m in names)
s += (lab / "engine.luau").read_text() + (here / "test.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "creatures.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), *sys.argv[2:]]))
