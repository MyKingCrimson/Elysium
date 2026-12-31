#!/usr/bin/env python3
"""python3 spam_test.py LUAU [Weapon... | answers]   CombatServer itself against every weapon that only clicks, dashes, feints, swaps or starts its chain again:
only the blows of one string come quickly, the pause and the end of the chain are always kept (HitboxData.Strings); and what the struck one can do about it."""
import pathlib, subprocess, sys, tempfile
lab = pathlib.Path(__file__).resolve().parent; root = lab.parent.parent
mods = {"KeeperAttacks": "shared", "KeeperMotion": "shared", "KeeperRig": "shared", "KeeperCrawl": "shared", "MotionMath": "shared", "StrikeFlow": "shared", "EyeCluster": "shared", "ClingerMotion": "shared", "CreatureData": "shared", "CreatureReach": "server", "CreatureStrikes": "server", "CombatServer": "server"}
s = "CLOCK=os.clock\nGROUND=true\n" + "".join(f'MODS["{m}"]=function(script)\n{(root / f"src/{d}/{m}{".server" if m == "CombatServer" else ""}.lua").read_text()}\nend\n' for m, d in mods.items())
s += (lab / "engine.luau").read_text() + (lab / "spam_test.luau").read_text()
import re
from concurrent.futures import ThreadPoolExecutor
names = sys.argv[2:] or re.findall(r"(?<!local )\b(\w+) = chain\(", (root / "combat/HitboxData.lua").read_text()) + ["answers"]
with tempfile.TemporaryDirectory() as d:
    f = pathlib.Path(d) / "spam.luau"; f.write_text(s)
    def one(n): return subprocess.run([sys.executable, str(lab / "run.py"), sys.argv[1], str(root), str(f)] + [n] * (n != "answers"), capture_output=True, text=True)
    with ThreadPoolExecutor(4) as ex: runs = list(ex.map(one, names))
bad = [n for n, r in zip(names, runs) if r.returncode or "all ok" not in r.stdout]
for r in runs: print("\n".join(l for l in (r.stdout + r.stderr[-900:]).splitlines() if "all ok" not in l))
print("FAILED: " + ", ".join(bad) if bad else f"spam: all {len(names) - 1 or 1} weapons ok")
sys.exit(bool(bad))
