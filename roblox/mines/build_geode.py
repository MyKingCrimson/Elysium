#!/usr/bin/env python3
"""mouth.json (from tools/mines/geode.py) -> ../install/amethyst_geode.lua.   python3 build_geode.py <folder with mouth.json>"""
import json, pathlib, subprocess, sys
here = pathlib.Path(__file__).resolve().parent; BEFORE = '2370fbe6'  # as cave_doors_2.lua leaves them
q = lambda s: '[==[\n' + s + ']==]'; old = subprocess.run(['git', 'show', f'{BEFORE}:./MineConfig.lua'], cwd=here, capture_output=True, text=True, check=True).stdout
line = lambda t: next(l for l in t.splitlines(True) if l.startswith('\tAmethystCave = { -51')); P = [('ReplicatedStorage.Mines.MineConfig', line(old), line((here / 'MineConfig.lua').read_text()))]
solid = lambda p: p.get('solid', p['mat'] not in ('Crystal', 'Root', 'Core'))
rows = ''.join('\t{ "%s", "%s", %s, %s },\n' % (p['name'], p['mat'], ', '.join(str(x) for x in p['at'] + [max(s, .05) for s in p['size']]), str(bool(solid(p))).lower()) for p in json.loads((pathlib.Path(sys.argv[1]) / 'mouth.json').read_text()))
text = (here / 'geode-template.lua').read_text().replace('--PIECES\n', rows).replace('--PATCHES\n', ''.join(f'\t{{ "{p}", {q(x)}, {q(y)} }},\n' for p, x, y in P)).replace('--GLOW\n', (here.parent / 'src/client/GeodeGlow.client.lua').read_text())
(here.parent / 'install/amethyst_geode.lua').write_text(text); print(len(text), 'characters,', rows.count('\n'), 'pieces,', len(P), 'changes')
