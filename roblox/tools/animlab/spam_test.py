#!/usr/bin/env python3
"""python3 spam_test.py LUAU   CombatServer itself against every weapon that only clicks, dashes, feints or swaps: two light blows never land closer than HitboxData.Time.Gap."""
import pathlib, subprocess, sys, tempfile
lab = pathlib.Path(__file__).resolve().parent; root = lab.parent.parent
mods = {"KeeperAttacks": "shared", "KeeperMotion": "shared", "KeeperRig": "shared", "KeeperCrawl": "shared", "MotionMath": "shared", "StrikeFlow": "shared", "EyeCluster": "shared", "ClingerMotion": "shared", "CreatureData": "shared", "CreatureReach": "server", "CreatureStrikes": "server", "CombatServer": "server"}
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/{d}/{m}{".server" if m == "CombatServer" else ""}.lua").read_text()}\nend\n' for m, d in mods.items())
s += (lab / "engine.luau").read_text() + (lab / "spam_test.luau").read_text()
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "spam.luau"; f.write_text(s)
    sys.exit(subprocess.call([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f)]))
