"""writes roblox/mines/Data/<Site>.lua (what the game needs while it runs) from the pieces' json files.
python3 lua.py [names]   (the seven mines were touched by hand since: name only what is new)"""
import json, os, re, sys
from mines import MINES, OUT
HERE = os.path.dirname(os.path.abspath(__file__)); TO = os.path.join(HERE, '../../mines/Data'); os.makedirs(TO, exist_ok=True)
n = lambda q: ('%.3f' % q).rstrip('0').rstrip('.') if q else '0'


def lua(v):
    if isinstance(v, bool): return str(v).lower()
    if isinstance(v, (int, float)): return n(v).replace('-0,', '0,') if n(v) != '-0' else '0'
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, dict): return '{ ' + ', '.join((k if re.fullmatch(r'[A-Za-z_]\w*', k) else f'[{json.dumps(k)}]') + ' = ' + lua(q) for k, q in v.items()) + ' }'
    return '{ ' + ', '.join(lua(q) for q in v) + ' }' if v else '{}'


for name, K in MINES.items():
    if sys.argv[1:] and name not in sys.argv[1:]: continue
    D = json.load(open(f'{OUT}/{name}/{K["site"]}.json')); P = D['poses']; ex = D['extra']
    groups = dict(roof=ex.get('roof'), old=ex.get('old'), petals=[k for k in P if re.fullmatch(r'p\d+', k)], arm=[k for k in P if re.fullmatch(r'arm\d+', k)], plug=[k for k in P if re.fullmatch(r'c\d+', k)] if name == 'amethyst' else None)
    first = next(iter(D['ways'].values()))
    steps = {}
    if name == 'amethyst':
        for p in D['parts']:
            m = re.fullmatch(r'(Step\d\d)_\d+', p['name'])
            if m: steps[m[1]] = [*p['at'], *p['size']]
    out = dict(look=D['look'], lamps=[[*l['at'], l['e'], *([l['colour']] if 'colour' in l else []), *([l['when']] if 'when' in l else [])] for l in D['lamps']], veins=[dict(ore=v['ore'], zone=v['zone'], at=v['at'], face=[v['face'][0], v['face'][2]], **({'hang': True} if v.get('hang') else {})) for v in D['veins']],
               day=[dict(at=q['at'], to=q['to'], angle=q['angle'], e=q['e']) for q in D['day']], marks={k: v for k, v in D['marks'].items() if k in ('caps', 'notes', 'heart', 'seam', 'great')}, steps=steps, climb=D['climb'],
               groups={k: v for k, v in groups.items() if v}, poses=P, rides={k: dict(piece=r['piece'], stops={a: b + 1 for a, b in r['stops'].items()}, path=r['path'], **({'counter': r['counter']} if r.get('counter') else {})) for k, r in D['rides'].items()},
               mouth=first[0], way=[q for w in list(D['ways'].values())[:3] for q in w[::2]], water=[dict(level=w['level'], **({"dry": w["dry"]} if w["dry"] is not None else {}), boxes=[q for b in w['boxes'] for q in b]) for w in D['water']], air=[q for b in D['air'] for q in b])
    if ex.get('path'): out['path'] = ex['path']
    s = f'-- {K["site"]}: made by tools/mines/lua.py from the model, do not write here. Studs from the mouth, y up.\nreturn {{\n' + ''.join(f'\t{k} = {lua(v)},\n' for k, v in out.items()) + '}\n'
    open(f'{TO}/{K["site"]}.lua', 'w').write(s); print(K['site'], len(s))
