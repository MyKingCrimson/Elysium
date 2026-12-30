"""Step 3, to look at it and to measure it: puts real armour sets on the test body.
python3 dress.py PLACE.rbxl GEODIR RBX.PY OUTDIR set:style[:cut] ...    writes OUTDIR/dressed.luau (for test/run_check.py --dressed) and OUTDIR/dressed.pkl (for gaps.py and tex.py)"""
import os, pickle, sys
import bake
PIECES = {'Helm': ['Head'], 'Torso': ['UpperTorso'], 'Pauldron': ['RightUpperArm', 'LeftUpperArm'], 'Bracer': ['RightLowerArm', 'LeftLowerArm'], 'Glove': ['RightHand', 'LeftHand'], 'Greave': ['RightLowerLeg', 'LeftLowerLeg'], 'Cuisse': ['RightUpperLeg', 'LeftUpperLeg'], 'Boot': ['RightFoot', 'LeftFoot']}
cache = os.path.join(sys.argv[4], 'loaded.pkl')
if os.path.exists(cache): models, good = pickle.load(open(cache, 'rb'))
else: models, good = bake.load(*sys.argv[1:4]); pickle.dump((models, good), open(cache, 'wb'))
sizes = {m: (((v.max(0) - v.min(0))[[0, 2, 1]] * 100).tolist(), s.tolist()) for m, (v, t, s) in good.items()}
lua, data = ['local DRESSED = {'], {}
for arg in sys.argv[5:]:
    name, style = arg.split(':')[:2]; rows = []; data[name] = {'style': style, 'models': {}, 'verts': {}}
    for piece, parts in PIECES.items():
        for part in parts:
            model = name + piece + ('L' if part.startswith('Left') and name + piece + 'L' in models else '')
            if model not in models or any(m not in good for m in models[model][0]): continue
            data[name]['models'][part] = [(m, *good[m]) for m in models[model][0]]
            rows.append('{ part = "%s", name = "%s", meshes = { %s } }' % (part, model, ', '.join('{ "%s", vec(%.5f, %.5f, %.5f), vec(%.5f, %.5f, %.5f) }' % (m, *sizes[m][0], *sizes[m][1]) for m in models[model][0])))
    print(name, style, sorted(data[name]['models']))
    lua.append('\t{ name = "%s", style = "%s", pieces = { %s } },' % (name, style, ', '.join(rows)))
open(os.path.join(sys.argv[4], 'dressed.luau'), 'w').write('\n'.join(lua + ['}', '']))
pickle.dump(data, open(os.path.join(sys.argv[4], 'dressed.pkl'), 'wb'))
