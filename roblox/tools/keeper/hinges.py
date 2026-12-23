#!/usr/bin/env python3
"""python3 hinges.py CREATURES_DIR FieldKeeper.json RIG.json : the model's file with the axis each plate opens about.

CREATURES_DIR is roblox/models/creatures of the models branch (CREATURE=stooper: another builder there): its field_keeper.py knows the line each plate hangs on, and its
test_plates.py proves that no plate cuts another when they open about exactly these axes. Needs bpy and numpy."""
import importlib, json, os, sys
import numpy as np
folder, *args = sys.argv[1:]
sys.path.insert(0, folder)
sys.argv = sys.argv[:1]  # test_plates.py reads its own
creature = importlib.import_module(os.environ.get("CREATURE", "field_keeper"))
from test_plates import turn
rig = json.load(open(args[0]))
todo = [(creature.SKIN, creature.STIFF_ROWS, creature.plate_name)]
if hasattr(creature, "BROW"): todo.append((creature.BROW, 1, getattr(creature, "keel_name", None) or creature.stooper.keel_name))  # the plates on the head of the Stooper, or on the same head worn by another
if hasattr(creature, "curl_name"): todo.append((creature.CURL, 1, creature.curl_name))  # the Cradle's unborn
for skin, i, a, b, named in [(k, i, a, b, f(i, a, b)) for k, first, f in todo for i, a, b in k.plates if i >= first]:
    if named not in rig["parts"]: continue
    x = (a + b) / 2
    _, n, d, _ = skin.frame(np.array(skin.edges[i + 1]))
    axis = skin.root(i, min(x + .1, 1)) - skin.root(i, max(x - .1, -1))
    axis = axis / np.linalg.norm(axis)
    if (turn(axis, 1) @ -d) @ -n < 0: axis = -axis  # outward is a positive turn
    rig["parts"][named]["hinge"] = [round(float(v), 4) for v in (-axis[0], axis[2], axis[1])]  # building axes -> Roblox
json.dump(rig, open(args[1], "w"))
