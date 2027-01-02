#!/usr/bin/env python3
"""mouth.json (from tools/mines/grotto.py) -> the first lines of Data/SapphireCave.lua and ../install/sapphire_mouth.lua.   python3 build_grotto.py <folder with mouth.json>"""
import json, pathlib, re, subprocess, sys
here = pathlib.Path(__file__).resolve().parent; J = json.loads((pathlib.Path(sys.argv[1]) / 'mouth.json').read_text()); BEFORE = 'a7e0722c'  # the scripts as diamond_cave.lua leaves them
n = lambda q: ('%.3f' % q).rstrip('0').rstrip('.') if abs(q) >= .0005 else '0'
old = lambda f: subprocess.run(['git', 'show', f'{BEFORE}:roblox/{f}'], cwd=here.parents[1], capture_output=True, text=True, check=True).stdout.replace('\r\n', '\n')
was = old('mines/Data/SapphireCave.lua').splitlines(True); row = lambda k: next(i for i, l in enumerate(was) if l.startswith(f'\t{k} = ')); num = lambda s: [float(x) for x in re.findall(r'-?[\d.]+', s)]; text = lambda v: ', '.join(n(x) for x in v); now = list(was)


def clip(v, lo, hi):                                            # boxes of x y z and their sizes, cut to what lies between two corners
    out = []
    for i in range(0, len(v), 6):
        a = [max(v[i + k], lo[k]) for k in range(3)]; b = [min(v[i + k] + v[i + 3 + k], hi[k]) for k in range(3)]
        if all(q > p for p, q in zip(a, b)): out += a + [q - p for p, q in zip(a, b)]
    return out


BIG = 1e4; air = num(was[row('air')].split('=', 1)[1]); upper = [q for i in range(0, len(air), 6) if air[i] < 32 and air[i + 1] >= -4 for q in air[i:i + 6]]; lower = [q for i in range(0, len(air), 6) if not (air[i] < 32 and air[i + 1] >= -4) for q in air[i:i + 6]]
now[row('air')] = f"\tair = {{ {text(lower + clip(upper, (-12, -BIG, -24), (BIG, BIG, 24)) + J['pool'])} }},\n"  # in front of the spring one stands in the open day
m = re.search(r'level = -0\.5, dry = -50, boxes = \{([^}]*)\}', was[row('water')]); now[row('water')] = was[row('water')].replace(m[0], f"level = -0.5, dry = -50, boxes = {{ {text(clip(num(m[1]), (-12, -BIG, -BIG), (BIG, BIG, BIG)) + J['pool'])} }}")
BLUE = '{ 70, 150, 255 }'; now[row('day')] = was[row('day')].replace('{ at = { 0, 14, 0 }, to = { 6, -20, 0 }, angle = 60, e = 0.8 }', '{ at = { -7, 10, 1 }, to = { 13, -9, 0 }, angle = 64, e = 0.8 }, { at = { 21, -9, 0 }, to = { 1, -3, 0 }, angle = 62, e = 0.55, colour = ' + BLUE + ', soft = true }'); assert now[row('day')] != was[row('day')]
L = [-J['lamp'][2], J['lamp'][1], J['lamp'][0]];  # the map's east, up, south -> the mine's own studs
now[row('lamps')] = was[row('lamps')].replace('lamps = { ', f"lamps = {{ {{ {text(L)}, 0.8 }}, {{ 18.5, -7.6, 0, 1.7, {BLUE} }}, {{ 9, -3.4, -9, 0.9, {BLUE} }}, {{ 9, -3.4, 8, 0.9, {BLUE} }}, ", 1)
W = [q for q in J['way'][1:]] + [[-4, -2.2, 0], [4, -5.6, 0], [12, -9, 0]]; w = was[row('way')]; rest = [q for q in [num(q) for q in re.findall(r'\{([^{}]*)\}', w)] if q[0] > 17]; f = lambda q: '{ ' + text(q) + ' }'
now[row('mouth')] = f"\tmouth = {f(J['way'][-1])},\n"; now[row('way')] = '\tway = { ' + ', '.join(f(q) for q in W[3:] + rest) + ' },\n'; (here / 'Data/SapphireCave.lua').write_text(''.join(now))
long = lambda s: '[==[\n' + s + ']==]'; P = [('ReplicatedStorage.Mines.Data.SapphireCave', a, b) for a, b in zip(was, now) if a != b]
P += [('ReplicatedStorage.Mines.MineConfig', a, b) for a, b in zip(old('mines/MineConfig.lua').splitlines(True), (here / 'MineConfig.lua').read_text().splitlines(True)) if a != b]
rows = ''.join('\t{ "%s", "%s", %s, %s, %s },\n' % (p['name'], p['mat'], ', '.join(n(x) for x in p['at'] + [max(s, .05) for s in p['size']]), str(bool(p['solid'])).lower(), str(bool(p['world'])).lower()) for p in J['parts'])
t = (here / 'grotto-template.lua').read_text().replace('--PIECES\n', rows).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {long(x)}, {long(y)} }},\n' for p, x, y in P)).replace('--GROUND', text(J['ground'])).replace('--LAMP', text(J['lamp'])).replace('--PROBES', ', '.join(f(q) for q in J['probes'])).replace('--GLOW\n', (here.parent / 'src/client/GeodeGlow.client.lua').read_text())
(here.parent / 'install/sapphire_mouth.lua').write_text(t); print(len(t), 'characters,', len(J['parts']), 'pieces,', len(P), 'changes', [len(p[1]) for p in P], len(J['ground']) // 9, 'triangles to walk on')
