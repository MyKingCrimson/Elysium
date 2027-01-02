#!/usr/bin/env python3
"""platinum.json (from tools/mines/scales.py) -> Data/PlatinumGoldCave.lua and ../install/platinum_cave.lua.   python3 build_platinum.py <folder with platinum.json>"""
import difflib, json, math, pathlib, re, subprocess, sys
here = pathlib.Path(__file__).resolve().parent; J = json.loads((pathlib.Path(sys.argv[1]) / 'platinum.json').read_text()); BEFORE = 'd0c2394a'  # the scripts as sapphire_mouth.lua leaves them
n = lambda q: '0' if abs(q) < 5e-4 else ('%.3f' % q).rstrip('0').rstrip('.')


def lua(v):
    if isinstance(v, bool): return str(v).lower()
    if isinstance(v, (int, float)): return n(v)
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, dict): return '{ ' + ', '.join((k if re.fullmatch(r'[A-Za-z_]\w*', k) else f'[{json.dumps(k)}]') + ' = ' + lua(q) for k, q in v.items()) + ' }' if v else '{}'
    return '{ ' + ', '.join(lua(q) for q in v) + ' }' if v else '{}'


def on(s, lean, u, up):                                         # a place on a stone that stands at this angle: studs along it, studs above it
    y, b = math.radians(s['yaw']), math.radians(lean); f = u * math.cos(b) - up * math.sin(b); return [s['at'][0] + math.cos(y) * f, s['at'][1] + u * math.sin(b) + up * math.cos(b), s['at'][2] - math.sin(y) * f]


PALE, MOON, DAY = [214, 226, 255], [176, 198, 255], [255, 240, 214]; S, way, climb = J['scales'], J['way'][1:], J['climb']
# the light leads: dim in the gap, then from stone to stone, brightest at the highest seam, which one sees on coming in
lamps = [[*on(s, s['rest'], e * s['half'] * .8, 8), p, PALE] for k, e, p in (('one', -1, .8), ('one', 1, .9), ('two', 1, 1.), ('three', 1, 1.1), ('four', 1, 1.3)) for s in [S[k]]]
lamps += [[104., 38., 23.5, 2.2, DAY], [way[3][0], 8, way[3][2], .5, MOON], [way[7][0], 9, way[7][2], .6, MOON]] + [[c[0] * .85 + 88 * .15, c[1] + 7, c[2] * .85, .6, MOON] for c in climb[3::6]]
day = [dict(at=[S[k]['at'][0], S[k]['at'][1] + 42, S[k]['at'][2]], to=S[k]['at'], angle=44, e=e, colour=DAY, soft=True) for k, e in (('one', .8), ('two', .8), ('three', .9), ('four', 1.2))]
D = dict(look=dict(rock=[180, 186, 202], floor=[180, 186, 202], mist=[40, 46, 60], timber=[120, 96, 76], old=[120, 124, 134]), lamps=lamps, veins=J['veins'], day=day, marks=dict(top=J['shelf']['top']), steps={}, climb=[], groups={}, poses=J['poses'],
         scales={k: {q: s[q] for q in ('at', 'yaw', 'half', 'wide', 'rest')} for k, s in S.items() if k != 'last'}, rides={}, mouth=way[0], way=way + [J['shelf']['top']], water=[dict(level=-50, boxes=J['water'])], air=J['air'])
data = '-- PlatinumGoldCave: made by mines/build_platinum.py from the model, do not write here. Studs from the mine\'s zero (1448, 349.4, -6280), y up, half a turn round.\nreturn {\n' + ''.join(f'\t{k} = {lua(v)},\n' for k, v in D.items()) + '}\n'; (here / 'Data/PlatinumGoldCave.lua').write_text(data)
long = lambda s: '[==[\n' + s + ']==]'; assert ']==]' not in data
old = lambda f: subprocess.run(['git', 'show', f'{BEFORE}:roblox/{f}'], cwd=here.parents[1], capture_output=True, text=True, check=True).stdout
P = []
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
v3 = lambda q: '{ ' + ', '.join(n(x) for x in q) + ' }'; L = S['last']
rows = ''.join('\t{ "%s", "%s", %s, %s%s },\n' % (p['name'], p['mat'], ', '.join(n(x) for x in p['at'] + [max(s, .05) for s in p['size']]), str(bool(p.get('solid'))).lower(), ', "%s"' % p['move'] if p.get('move') else '') for p in J['parts'])
falls = ''.join('\t{ %s, %s, %s, %s },\n' % (v3(f['at']), v3(f['foot']), n(f['wide']), str(bool(f.get('out'))).lower()) for f in J['falls'])
t = (here / 'platinum-template.lua').read_text()
for k, v in (('--PIECES\n', rows), ('--PATCHES\n', ''.join(f'\t{{ "{p}", {long(x)}, {long(y)} }},\n' for p, x, y in P)), ('--GROUND', ', '.join(n(x) for x in J['ground'])), ('--OUTER', str(J['outer'])), ('--PROBES', ', '.join(v3(q) for q in J['probes'])), ('--FALLS\n', falls), ('--STREAM', ', '.join(v3(q) for q in J['stream'])),
             ('--TIP', f"{{ {v3([L['half'] - 1, -1.2, 0])}, {v3([62.4, .3, 20])} }}"), ('--DATA\n', data), ('--SCALES\n', (here / 'MineScales.lua').read_text()), ('--VIEW\n', (here / 'ScalesView.client.lua').read_text())): assert t.count(k) == 1, k; t = t.replace(k, v)
(here.parent / 'install/platinum_cave.lua').write_text(t); print(len(t), 'characters,', len(J['parts']), 'pieces,', len(P), 'changes', [len(p[1]) for p in P], len(J['ground']) // 9, 'triangles to walk on')
