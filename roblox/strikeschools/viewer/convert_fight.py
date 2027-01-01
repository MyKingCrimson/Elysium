"""Turns a fight of the animation thread (animlab's fights.luau, one record per weapon and scene) into a duel this stage can film.
Usage: python3 convert_fight.py <record.json> <out name, e.g. GreatswordChain> [HitboxData.lua]. The trail is on as in CombatClient: from two frames before the
contact frames to three after them; contact = the server's touch. BLOWS: contact frames, how far into them it lands, what strikes (HitboxData.Weapons, light)."""
import gzip, json, os, re, sys
name = re.sub('(Chain|Heavy|Crit)$', '', sys.argv[2]); text = open(sys.argv[3] if len(sys.argv) > 3 else '/tmp/HitboxData.lua', encoding='utf-8').read()
block = re.search(r'\n\t%s = \{\n(.*?)\n\t\},' % name, text, re.S)[1]; rows = re.search(r'light = \{\n(.*?)\n\t\t\},', block, re.S)[1].split('\n')
num = lambda r, k, d: float((re.search(r'\b%s = ([\d.]+)' % k, r) or [0, d])[1])
D = json.load(open(sys.argv[1])); D.pop('x', None); M, src = [], []
assert len(rows) == len(D['server']), (len(rows), D['server'])
for i, (r, c) in enumerate(zip(rows, D['server'])):
    active = num(r, 'active', 3); start = c - active * num(r, 'at', .5); last = i == len(rows) - 1; s = re.search(r'src = "(\w+)"', r)
    M.append([max(1, round(start - num(r, 'pause', 5))), round(start - 2), round(c), round(start + active + 3), 'heavy' if last else 'light']); src.append(s[1] if s else None)
D['hits'] = [[c + 1, k] for _, _, c, _, k in M]; D['ons'] = [f for _, g, _, d, _ in M for f in range(g, d + 1)]; D['moments'] = M; D['src'] = src
r = lambda F: [[round(v, 4) for v in f] for f in F]
D['frames'] = r(D['frames']); D['foe']['frames'] = r(D['foe']['frames'])
json.dump(D, gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'duel', sys.argv[2] + '.json.gz'), 'wt')); print(sys.argv[2], M, src)
