#!/usr/bin/env python3
"""diamond.json (from tools/mines/chimney.py) -> Data/DiamondCave.lua and ../install/diamond_cave.lua.   python3 build_diamond.py <folder with diamond.json>"""
import json, math, pathlib, re, subprocess, sys
here = pathlib.Path(__file__).resolve().parent; J = json.loads((pathlib.Path(sys.argv[1]) / 'diamond.json').read_text()); BEFORE = '9e9e2098'  # the scripts as they are in the playtest file
n = lambda q: ('%.3f' % q).rstrip('0').rstrip('.').replace('-0', '0') if abs(q) < 1e-4 else ('%.3f' % q).rstrip('0').rstrip('.')


def lua(v):
    if isinstance(v, bool): return str(v).lower()
    if isinstance(v, (int, float)): return n(v)
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, dict): return '{ ' + ', '.join((k if re.fullmatch(r'[A-Za-z_]\w*', k) else f'[{json.dumps(k)}]') + ' = ' + lua(q) for k, q in v.items()) + ' }' if v else '{}'
    return '{ ' + ', '.join(lua(q) for q in v) + ' }' if v else '{}'


WARM, COLD, PALE = [255, 128, 54], [150, 186, 255], [206, 222, 255]; ax = J['axis']; way, side, crown, ledge = J['way'], J['side'], J['crown'], J['ledge']
lamps = [[ax[0] + 17 * math.cos(a), y, ax[2] + 17 * math.sin(a), e, WARM] for y, e, k in ((-68, 3., 4), (-46, 1.8, 3), (-22, 1.1, 2)) for a in [q * 6.283 / k + y for q in range(k)]]
lamps += [[ax[0] * .6 + ledge[0] * .4, 8, ax[2] * .6 + ledge[2] * .4, 1.1, WARM], [crown[0], crown[1] + 9, crown[2], 1.5, PALE], [(crown[0] + ax[0]) / 2, 50, (crown[2] + ax[2]) / 2, 1.8, COLD], [ax[0], 66, ax[2], 2., COLD]]
lamps += [[way[i][0], way[i][1] + 10, way[i][2], .9, PALE] for i in (4, 14, 24, 33)] + [[side[i][0], side[i][1] + 7, side[i][2], .7, PALE] for i in range(5, len(side) - 6, 9)]
D = dict(look=dict(rock=[92, 86, 88], floor=[92, 86, 88], mist=[36, 26, 27], timber=[120, 96, 76], old=[80, 74, 74]), lamps=lamps, veins=J['veins'], day=[], marks=dict(seam=J['ledge']), steps={}, climb=[], groups=J['groups'], poses=J['poses'], rides={}, mouth=way[0], way=way[::2] + [way[-1]], water=[], air=J['air'])
data = '-- DiamondCave: made by mines/build_diamond.py from the model, do not write here. Studs from the mine\'s zero (3504, 478, -10728), y up.\nreturn {\n' + ''.join(f'\t{k} = {lua(v)},\n' for k, v in D.items()) + '}\n'; (here / 'Data/DiamondCave.lua').write_text(data)
long = lambda s: '[==[\n' + s + ']==]'; assert ']==]' not in data
old = lambda f: subprocess.run(['git', 'show', f'{BEFORE}:roblox/{f}'], cwd=here.parents[1], capture_output=True, text=True, check=True).stdout
P = []
import difflib
for path, f in (('ReplicatedStorage.Mines.MineConfig', 'mines/MineConfig.lua'), ('ReplicatedStorage.Mines.MineRules', 'mines/MineRules.lua'), ('ServerScriptService.MineWorks', 'mines/MineWorks.lua'), ('StarterPlayer.StarterPlayerScripts.AdminClient', 'src/client/AdminClient.client.lua')):
    a, b = old(f).replace('\r\n', '\n').splitlines(True), (here.parent / f).read_text().replace('\r\n', '\n').splitlines(True); A = ''.join(a)
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == 'equal': continue
        k = 0                                                   # enough lines round it that the place is there once
        while True:
            x = ''.join(a[max(0, i1 - k):i2 + (k if i1 == i2 else 0)]); y = ''.join(a[max(0, i1 - k):i1]) + ''.join(b[j1:j2]) + (''.join(a[i2:i2 + k]) if i1 == i2 else '')
            if x and A.count(x) == 1: break
            k += 1
        P.append((path, x, y))
rows = lambda f: ''.join('\t{ "%s", "%s", %s, %s%s },\n' % (p['name'], p['mat'], ', '.join(n(x) for x in p['at'] + [max(s, .05) for s in p['size']]), str(bool(p.get('solid'))).lower(), ', "%s"' % p['move'] if p.get('move') else '') for p in J['parts'] if f(p))
text = (here / 'diamond-template.lua').read_text().replace('--PIECES\n', rows(lambda p: True)).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {long(x)}, {long(y)} }},\n' for p, x, y in P))
for k, f in (('DATA', data), ('BREATH', (here / 'MineBreath.lua').read_text()), ('VIEW', (here / 'BreathView.client.lua').read_text()), ('GLOW', (here.parent / 'src/client/GeodeGlow.client.lua').read_text())): text = text.replace(f'--{k}\n', f)
(here.parent / 'install/diamond_cave.lua').write_text(text); print(len(text), 'characters,', len(J['parts']), 'pieces,', len(P), 'changes', [len(p[1]) for p in P])
