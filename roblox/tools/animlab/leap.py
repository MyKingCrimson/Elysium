# An arm that turns more than 35 degrees in one frame while no blow is under way (blow = the pause's end to 8 frames after it).
# python3 leap.py record.json ...
import json, sys
import numpy as np

for path in sys.argv[1:]:
    d = json.load(open(path))
    q = np.array(d["frames"]).reshape(len(d["frames"]), 17, 7)[:, 3:9, 3:]  # both arms, turns only
    turn = 2 * np.degrees(np.arccos(np.clip(abs((q[1:] * q[:-1]).sum(2)), 0, 1))).max(1)
    blow = np.zeros(len(turn) + 2, bool)
    for hold in d["holds"]:
        blow[hold[1]:hold[1] + 9] = True
    found = []
    for i in np.where(turn > 35)[0]:
        if not blow[i + 1]:
            mark = ([m for m in d["marks"] if m[0] <= i + 1] or [[0, "start"]])[-1]
            found.append(f"{mark[1]}+{i + 1 - mark[0]} {turn[i]:.0f}")
    print(path, len(found), found)
