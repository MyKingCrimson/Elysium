#!/usr/bin/env python3
"""lift-stop.json (from tools/mines/liftstop.py) + the changed scripts -> ../install/lift_stop.lua.   python3 build_lift.py"""
import json, pathlib, subprocess, difflib
here = pathlib.Path(__file__).resolve().parent; BEFORE = '6f70d4e6'  # as mine_faults.lua leaves them
q = lambda s: '[==[\n' + s + ']==]'; P = []
for path, f in (('ReplicatedStorage.Mines.MineConfig', 'MineConfig.lua'), ('ServerScriptService.MineWorks', 'MineWorks.lua')):
    a = subprocess.run(['git', 'show', f'{BEFORE}:./{f}'], cwd=here, capture_output=True, text=True, check=True).stdout.replace(', Wait = 3', '').splitlines(True); b = (here / f).read_text().splitlines(True); R = []
    for tag, i, j, k, l in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == 'equal': continue
        if R and i - R[-1][1] < 6: R[-1][1], R[-1][3] = j, l
        else: R.append([i, j, k, l])
    for i, j, k, l in R:
        g = 1
        while True:
            x, y = ''.join(a[max(0, i - g):j + g]), ''.join(b[max(0, k - g):l + g])
            if ''.join(a).count(x) == 1 and ''.join(b).count(y) == 1: break
            g += 1
        P.append((path, x, y))
data = (here / 'Data/CoalCave.lua').read_text(); i = data.index(', leafleft = {'); line = data[i:data.index('\n', i)]; new = line[:line.rindex(' },')]  # the places of the door go in behind the iron grate
tail = data[:i][-60:]; P.append(('ReplicatedStorage.Mines.Data.CoalCave', tail + ' },\n', tail + new + ' },\n'))
pieces = ''.join('\t{ "%s", "%s", %s%s },\n' % (p['name'], p['mat'], ', '.join(str(x) for x in p['at'] + [max(s, .05) for s in p['size']]), ', "%s"' % p['move'] if 'move' in p else '') for p in json.loads((here / 'lift-stop.json').read_text()))
assert not any(y in x for _, x, y in P)  # a text that only takes away would look as if it were done
text = (here / 'lift-template.lua').read_text().replace('--PIECES\n', pieces).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {q(x)}, {q(y)} }},\n' for p, x, y in P))
(here.parent / 'install/lift_stop.lua').write_text(text); print(len(text), 'characters,', len(P), 'changes')
