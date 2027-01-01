"""python3 check.py LOOK.txt   Where the game puts every joint (run.py LUAU look > LOOK.txt) against where the movement was made to have it (/tmp/amaria_ref.npz of mkclips.py), in studs."""
import sys
import numpy as np
ref, at, worst, poses = np.load("/tmp/amaria_ref.npz"), {}, {}, {}
for l in open(sys.argv[1]):
    if l.startswith("P "): _, who, clip, f, n, *v = l.split(); poses.setdefault((who, clip, int(f)), {})[n] = np.array(v, float)
for (who, clip, f), pose in poses.items():
    P = ref[f"{who}_{clip}_P"][f] if f"{who}_{clip}_P" in at else at.setdefault(f"{who}_{clip}_P", ref[f"{who}_{clip}_P"])[f]
    order = at[who] = at.get(who) or [n for n in open(__file__.replace("tools/amaria/check.py", "src/shared/AmariaClips.lua")).read().split(f"\t{who} = {{", 1)[1].split("names = { ", 1)[1].split(" }", 1)[0].replace('"', "").split(", ")]
    for i, n in enumerate(order):
        off = float(np.linalg.norm(pose[n] - P[i])); worst[who] = max(worst.get(who, (0, "", "")), (round(off, 3), clip, n))
print(len(poses), "poses; studs off at most, and where:", worst); assert all(w[0] < (.05, .07, .12, .3)[int(k[-1]) - 1] for k, w in worst.items())
