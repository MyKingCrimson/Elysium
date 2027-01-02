#!/usr/bin/env python3
"""Solves moveplan.luau and writes src/shared/MoveBank.lua:  python3 moves_bake.py LUAU ROBLOX_DIR [move ...]
Only the named moves are solved again (all without names); the others keep what is in the .moves cache."""
import json, os, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = pathlib.Path(__file__).resolve().parent
luau, root = sys.argv[1], pathlib.Path(sys.argv[2]).resolve()
cache = here / ".moves"; cache.mkdir(exist_ok=True)
every = re.findall(r"^\s*P\.(\w+) = \{", (here / "moveplan.luau").read_text(), re.M)
todo = [n for n in sys.argv[3:] if n != "-"] or (every if "-" not in sys.argv else []) # "-": only write the file
def solve(n):
    r = subprocess.run([sys.executable, str(here / "run.py"), luau, str(root), "moves_author.luau", n], capture_output=True, text=True)
    line = [l for l in r.stdout.splitlines() if l.startswith("{")]
    if not line: return n + " FAILED " + (r.stdout + r.stderr)[-600:]
    (cache / (n + ".json")).write_text(line[0])
    return [l for l in r.stdout.splitlines() if l.startswith("-- ")][-1]
with ThreadPoolExecutor(max(1, min(4, os.cpu_count() or 1))) as ex:
    for m in ex.map(solve, todo): print(m, flush=True)
def num(v, d):
    s = f"{round(v, d):.{d}f}".rstrip("0").rstrip(".") if d else str(round(v))
    return "0" if s in ("-0", "") else s
out = ["-- Elysium: finished motion of the dashes and the parkour moves. Made by tools/animlab/moves_bake.py from",
       "-- tools/animlab/moveplan.luau: do not edit. ModuleScript in ReplicatedStorage, read by Locomotion.",
       "-- One list per angle (degrees), n + 1 samples from the first frame to the last; a plain number never moves.",
       "return {"]
for n in every:
    d = json.loads((cache / (n + ".json")).read_text())
    row = []
    for k in sorted(d["tr"]):
        v = d["tr"][k]; dec = 2 if k == "y" or re.match(r"[rl]f[123]", k) else 0 if re.match(r"[rl][012]\d", k) else 1
        t = [num(x, dec) for x in v]
        if set(t) == {"0"}: continue
        row.append(f"{k}={t[0]}" if len(set(t)) == 1 else f"{k}={{{','.join(t)}}}")
    out.append(f"\t{n} = {{ frames = {d['frames']}, n = {d['n']}, loop = {str(d['loop']).lower()}, full = {str(d['full']).lower()}, tr = {{ {', '.join(row)} }} }},")
out.append("}\n")
(root / "src/shared/MoveBank.lua").write_text("\n".join(out))
print("MoveBank.lua", (root / "src/shared/MoveBank.lua").stat().st_size, "bytes")
