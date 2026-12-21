#!/usr/bin/env python3
"""Makes the finished motion of every move:  python3 bank.py LUAU [MovesetId]
Writes roblox/combat/clipbank/<MovesetId>.lua (see animate.luau).
--adept or --master makes the versions of a higher weapon level instead (combat/clipbank/<grade>, see master.luau)."""
import pathlib, subprocess, sys, os
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).resolve().parent
root = here.parents[1]
luau = sys.argv[1]
grade = next((a[2:] for a in sys.argv if a in ("--master", "--adept")), None)
ids = [a for a in sys.argv[2:] if a[:2] != "--"] or ["Berserker","Bo","Brawler","DaneAxe","EightLimbs","Gladius","Greatsword","Hoplite","InfantrySpear","Kali","Katana","KnifeFighting","Liechtenauer","Longsword","Mace","Moonglaive","Pugilism","Qiang","Rapier","Sabre","Silat","TwinBlades","Twinsun","VikingAxe"]
out = root / (f"combat/clipbank/{grade}" if grade else "combat/clipbank")
out.mkdir(exist_ok=True)
def one(i):
    r = subprocess.run([sys.executable, here / "run.py", luau, root, "animate.luau", i] + ([grade] if grade else []), capture_output=True, text=True)
    if "@@" not in r.stdout: return i, r.stdout[-600:] + r.stderr[-1500:]
    body = r.stdout.split("@@", 1)[1].split("\n", 1)[1].rstrip() + "\n"
    (out / f"{i}.lua").write_text(f"-- Elysium: finished motion of the {i} moveset{', ' + grade + ' versions' if grade else ''}. Made by tools/animlab/bank.py: do not edit.\n-- Child of ReplicatedStorage.ClipBank, read by Movesets.clip through Clips.fromBank.\nreturn {{\n{body}}}\n")
    return i, f"{len(body)//1024} KB"
with ThreadPoolExecutor(os.cpu_count()) as ex:
    for i, m in ex.map(one, ids): print(i, m, flush=True)
