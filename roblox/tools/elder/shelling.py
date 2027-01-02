#!/usr/bin/env python3
"""python3 shelling.py ElderRest.json > ../../src/shared/ElderShelling.lua   The model's eleven steps from open to shut, as numbers for ElderRestMotion."""
import json, sys
import numpy as np
from scipy.spatial.transform import Rotation as R
steps = json.load(open(sys.argv[1]))["shelling"]
print("""--!strict
-- Purpose: how the resting Elder Mind shells up: where each bone is at eleven even steps from open (1) to shut (11).
-- Dependencies: none. Made by tools/elder/shelling.py from the model (never change it here); read by ElderRestMotion.
-- Public: bone -> its steps, each { x, y, z } in thousandths of a stud from the root and its turn { x, y, z, w } in ten-thousandths. A bone that stops early has fewer steps.
return {""")
for name, rows in steps.items():
    out, last = [], None
    for m in rows:
        q = R.from_matrix(np.array(m[3:]).reshape(3, 3)).as_quat()
        if last is not None and q @ last < 0: q = -q
        elif last is None and q[3] < 0: q = -q
        last = q; out.append([round(v * 1000) for v in m[:3]] + [round(v * 10000) for v in q])
    while len(out) > 1 and max(abs(a - b) for a, b in zip(out[-1], out[-2])) <= 2: out.pop()
    print(f"\t{name} = {{ " + ", ".join("{ " + ", ".join(map(str, r)) + " }" for r in out) + " },")
print("}")
