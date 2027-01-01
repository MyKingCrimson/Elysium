"""Turns a fight of the animation thread (animlab's fights.luau, one record per weapon and scene) into a duel this stage can film.
Usage: python3 convert_fight.py <record.json> <out name, e.g. GreatswordChain> [HitboxData.lua]. The trail is on as in CombatClient: from seven frames before the
contact frames (two in the first weapon installer) to three after them; contact = the server's touch. BLOWS: contact frames, how far into them it lands, what strikes (HitboxData.Weapons, light)."""
import gzip, json, os, re, sys
LEAD = 7 # and the sabre's Wheel touches at 177 (weapons thread, Jan 1): the record's own number is off
name = re.sub('(Chain|Heavy|Crit)$', '', sys.argv[2]); text = open(sys.argv[3] if len(sys.argv) > 3 else '/tmp/HitboxData.lua', encoding='utf-8').read()
block = re.search(r'\n\t%s = \{\n(.*?)\n\t\},' % name, text, re.S)[1]; rows = re.search(r'light = \{\n(.*?)\n\t\t\},', block, re.S)[1].split('\n')
num = lambda r, k, d: float((re.search(r'\b%s = ([\d.]+)' % k, r) or [0, d])[1])
D = json.load(open(sys.argv[1])); D.pop('x', None); D['server'] = [177 if sys.argv[2] == 'SabreChain' and c == 183.12 else c for c in D['server']]; M, src, S = [], [], []
if sys.argv[2].endswith('Crit'): # a critical: each blow as the record shows it (its boxes, hit-stops included); the pause before it from `holds`
    b = [x[0] for x in D['boxes']]; cuts = [0] + [i + 1 for i in range(len(b) - 1) if b[i + 1] - b[i] > 1] + [len(b)]; parts = [b[i:j] for i, j in zip(cuts, cuts[1:])]
    assert len(parts) == len(D['server']), (len(parts), D['server'])
    for i, (p, c) in enumerate(zip(parts, D['server'])): M.append([D['holds'][min(i, len(D['holds']) - 1)][0], max(M[-1][3] + 1 if M else 1, p[0] - LEAD), round(c), p[-1] + 2, 'skill' if i == len(parts) - 1 else 'first']); S.append(p[0] - 2); src.append(None)
    rows = []
assert not rows or len(rows) == len(D['server']), (len(rows), D['server'])
for i, (r, c) in enumerate(zip(rows, D['server'])):
    active = num(r, 'active', 3); start = c - active * num(r, 'at', .5); last = i == len(rows) - 1; s = re.search(r'src = "(\w+)"', r)
    M.append([max(1, round(start - num(r, 'pause', 5))), max(M[-1][3] + 1 if M else 1, round(start - LEAD)), round(c), round(start + active + 3), 'heavy' if last else 'light']); S.append(round(start - 2)); src.append(s[1] if s else None)
D['hits'] = [[c + 1, k] for _, _, c, _, k in M]; D['ons'] = [f for _, g, _, d, _ in M for f in range(g, d + 1)]; D['moments'] = M; D['src'] = src
r = lambda F: [[round(v, 4) for v in f] for f in F]
D['frames'] = r(D['frames']); D['foe']['frames'] = r(D['foe']['frames'])
D['strikes'] = S; json.dump(D, gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'duel', sys.argv[2] + '.json.gz'), 'wt')); print(sys.argv[2], M, src)
