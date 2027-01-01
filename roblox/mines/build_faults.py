#!/usr/bin/env python3
"""faults.json + the changed scripts -> ../install/mine_faults.lua.   python3 build_faults.py"""
import json, pathlib, subprocess, difflib
here = pathlib.Path(__file__).resolve().parent; F = json.loads((here / 'faults.json').read_text()); n = lambda x: ('%.2f' % x).rstrip('0').rstrip('.') if x else '0'
row = lambda l: '{ ' + ', '.join(n(x) for x in l) + ' }'
def q(s):
    return '[==[\n' + s + ']==]'
data = ''
for site, d in F.items():
    data += f'\t{site} = {{\n\t\tclimb = {{ ' + ', '.join(f'"{c}"' for c in d['climb']) + ' },\n\t\tlids = { ' + ', '.join(map(row, d['lids'])) + ' },\n\t\tfloors = {\n'
    for p, t in d['floors'].items(): data += f'\t\t\t{p} = {{ ' + ', '.join(map(row, t)) + ' },\n'
    data += '\t\t},\n\t},\n'
BEFORE, AFTER = 'e43264b0', '6f70d4e6'  # the scripts as they stand in the playtest file, and as this installer leaves them (build_lift.py goes on from there)
P = []
for path, f in (('ReplicatedStorage.Mines.MineConfig', 'MineConfig.lua'), ('StarterPlayer.StarterPlayerScripts.MineView', 'MineView.client.lua')):
    a = subprocess.run(['git', 'show', f'{BEFORE}:./{f}'], cwd=here, capture_output=True, text=True, check=True).stdout.splitlines(True); b = subprocess.run(['git', 'show', f'{AFTER}:./{f}'], cwd=here, capture_output=True, text=True, check=True).stdout.replace(', Wait = 3', '').splitlines(True)
    R = []
    for tag, i, j, k, l in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == 'equal': continue
        if R and i - R[-1][1] < 6: R[-1][1], R[-1][3] = j, l  # neighbours become one change
        else: R.append([i, j, k, l])
    for i, j, k, l in R:
        g = 1  # as many lines round the change as make both texts unique
        while True:
            x, y = ''.join(a[max(0, i - g):j + g]), ''.join(b[max(0, k - g):l + g])
            if ''.join(a).count(x) == 1 and ''.join(b).count(y) == 1: break
            g += 1
        P.append((path, x, y))
P.append(('StarterPlayer.StarterPlayerScripts.SeaRender', 'if nearest > REST.Asleep then', 'if nearest > REST.Asleep or folder:GetAttribute("Unseen") then'))
net = '\n'.join((here / 'fallrescue-patches.lua').read_text().split('\n')[1:])  # FallRescue belongs to roblox/safety (PR 77): its own three texts
assert not any(y in x for _, x, y in P)  # a text that only takes away would look as if it were done
text = (here / 'faults-template.lua').read_text().replace('--DATA\n', data).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {q(x)}, {q(y)} }},\n' for p, x, y in P) + net)
(here.parent / 'install/mine_faults.lua').write_text(text); print(len(text), 'characters,', len(P) + 3, 'changes')
