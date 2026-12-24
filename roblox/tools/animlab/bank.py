#!/usr/bin/env python3
"""Makes the finished motion of every move:  python3 bank.py LUAU [MovesetId[:Move,Move...]]
Writes roblox/combat/clipbank/<MovesetId>.lua (see animate.luau).
With moves named only those are made anew, the others stay as they are.
--adept or --master makes the versions of a higher weapon level instead (combat/clipbank/<grade>, see master.luau)."""
import pathlib, re, subprocess, sys, os
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).resolve().parent
root = here.parents[1]
luau = sys.argv[1]
grade = next((a[2:] for a in sys.argv if a in ("--master", "--adept")), None)
ids = [a for a in sys.argv[2:] if a[:2] != "--"] or ["Berserker","Bo","Brawler","DaneAxe","EightLimbs","Gladius","Greatsword","Hoplite","InfantrySpear","Kali","Katana","KnifeFighting","Liechtenauer","Longsword","Mace","Moonglaive","Pugilism","Qiang","Rapier","Sabre","Silat","TwinBlades","Twinsun","VikingAxe"]
only = {a.split(":")[0]: a.split(":")[1].split(",") for a in ids if ":" in a}
ids = [a.split(":")[0] for a in ids]
out = root / (f"combat/clipbank/{grade}" if grade else "combat/clipbank")
out.mkdir(exist_ok=True)
def run(i, move):
    return subprocess.run([sys.executable, here / "run.py", luau, root, "animate.luau", i, grade or "", move], capture_output=True, text=True)
def one(i, move):
    r = run(i, move)
    if "@@" not in r.stdout: return None, r.stdout[-600:] + r.stderr[-1500:]
    return r.stdout.split("@@", 1)[1].split("\n", 1)[1].rstrip() + "\n", ""
with ThreadPoolExecutor(os.cpu_count()) as ex:  # every move is a job of its own
    lists = {i: ex.submit(run, i, "list") for i in ids}
    jobs = {i: [(m, ex.submit(one, i, m)) for m in re.findall(r"^@(\w+)$", lists[i].result().stdout, re.M) if m in only.get(i, [m])] for i in ids}
    for i in ids:
        parts = [(m, *j.result()) for m, j in jobs[i]]
        bad = [f"{m}: {e}" for m, t, e in parts if not t]
        if bad or not parts: print(i, "NOT WRITTEN", *bad, sep="\n", flush=True); continue
        if i in only:
            text = (out / f"{i}.lua").read_text()
            for m, t, _ in parts: text, n = re.subn(rf"^\t{m} = \{{.*?(?=^\t\w+ = \{{|^\}})", lambda _: t, text, flags=re.M | re.S); assert n == 1, m
            (out / f"{i}.lua").write_text(text); print(i, *(m for m, _, _ in parts), flush=True); continue
        body = "".join(t for _, t, _ in parts)
        (out / f"{i}.lua").write_text(f"-- Elysium: finished motion of the {i} moveset{', ' + grade + ' versions' if grade else ''}. Made by tools/animlab/bank.py: do not edit.\n-- Child of ReplicatedStorage.ClipBank, read by Movesets.clip through Clips.fromBank.\nreturn {{\n{body}}}\n")
        print(i, f"{len(body)//1024} KB", flush=True)
