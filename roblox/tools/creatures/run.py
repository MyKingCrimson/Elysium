#!/usr/bin/env python3
"""python3 run.py LUAU [clinger | large | sides | crowd | cradle | hatch]   Runs CombatServer, CreatureService and CreatureClient together offline (test.luau); all parts at once without a name."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; lab = here.parent / "animlab"
MODULES = {
    "shared": ("MotionMath", "StrikeFlow", "EyeCluster", "KeeperMotion", "KeeperRig", "KeeperAttacks", "ClingerMotion", "ClingerRig", "CreatureData", "CreatureMeshes", "CreaturePoses",
               "BoneRig", "LegGait", "KeeperCrawl", "StooperFalls", "StooperArms", "StooperMotion", "StooperRig", "ElderMotion", "ElderRig", "CradleMotion", "CradleRig", "CradleView", "ObjectPool", "CreaturePearls", "CreatureEyeLights", "ElderRestMotion", "ElderRestRig", "ElderShelling"),
    "server": ("CombatServer.server", "CreatureReach", "CreatureStrikes", "CreatureSleepers", "CreatureMinds", "CreatureService"),
    "client": ("CreatureClient.client",),
}
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(
    f'MODS["{m.split(".")[0]}"]=function(script)\n{(root / f"src/{side}/{m}.lua").read_text()}\nend\n' for side, names in MODULES.items() for m in names)
s += (lab / "engine.luau").read_text() + (here / "test.luau").read_text()
PARTS = sys.argv[2:] or ["clinger", "large", "sides", "crowd", "cradle", "hatch"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "creatures.luau"; f.write_text(s)
    runs = [subprocess.Popen([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f), part]) for part in PARTS]
    sys.exit(max(r.wait() for r in runs))
