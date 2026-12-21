"""Join the 66 flower part OBJs into one OBJ (one object per part, named <Id>_<Part>) for a single
Studio 3D import. Each part keeps its unit box; AlchemyData sizes it from AlchemyFlowers.
Usage: python3 roblox/tools/alchemy/combine_obj.py -> roblox/assets/flowers/flowers_all.obj"""
import os, glob
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.abspath(os.path.join(HERE, '..', '..', 'assets', 'flowers'))
out, base = ['# Elysium Alchemy flower parts, one object each (combine_obj.py)'], 0
for path in sorted(glob.glob(os.path.join(D, '*_*.obj'))):
    name = os.path.basename(path)[:-4]
    if name == 'flowers_all': continue
    vs, fs = [], []
    for line in open(path):
        if line.startswith('v '): vs.append(line.strip())
        elif line.startswith('f '):
            fs.append('f ' + ' '.join(str(int(t.split('/')[0]) + base) for t in line.split()[1:]))
    out.append('o ' + name); out.append('g ' + name); out += vs; out += fs
    base += len(vs)
open(os.path.join(D, 'flowers_all.obj'), 'w').write('\n'.join(out) + '\n')
print('objects', sum(1 for l in out if l.startswith('o ')), 'verts', base)
