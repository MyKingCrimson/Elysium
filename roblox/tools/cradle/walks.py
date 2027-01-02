#!/usr/bin/env python3
"""python3 walks.py CREATURES_DIR Cradle.json OUT.json : the model's list with what only the movements need: `walks` (lines over her side on which the unrolled brood
crawls, each point with the way up and the coil under it) and `pockets` (which balls come out, the way out of each and its radius)."""
import json, sys
import numpy as np
folder, src, out = sys.argv[1:]
sys.path.insert(0, folder)
import cradle as c
rb = lambda v: [round(float(q), 3) for q in (-v[0], v[2], v[1])]
rig = json.load(open(src)); walks = []
for u0, x in ((.30, -.80), (.42, -.62), (.50, -.88), (.61, -.55), (.72, -.8), (.36, -.3), (.55, -.25)):
    line = []
    for u in np.linspace(u0 - .075, u0 + .075, 31):
        ups = []
        for du in (-.012, 0, .012):  # evened out, so it does not rock on every plate
            a, b = c.SKIN.base(u + du + .02, x) - c.SKIN.base(u + du - .02, x), c.SKIN.base(u + du, x + .02) - c.SKIN.base(u + du, x - .02)
            n = np.cross(a, b); n /= np.linalg.norm(n)
            ups.append(n if n @ (c.SKIN.base(u, x) - np.asarray(c.SKIN.frame(np.array(u))[0])) > 0 else -n)
        up = np.mean(ups, 0); up /= np.linalg.norm(up)
        line.append({"at": rb(c.SKIN.base(u, x) + up * .24 * c.SKIN.bulk - c.ROOT), "up": rb(up), "coil": c._segment(u)})
    walks.append(line)
rig["walks"] = walks
rig["pockets"] = [{"name": f"Ball{k}", "out": rb(c._seat(k - 1)[1]), "size": round(float(c.ball_at(k - 1)[2]), 3)} for k in (18, 21, 25, 28)]
json.dump(rig, open(out, "w"))
