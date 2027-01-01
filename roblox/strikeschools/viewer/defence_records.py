"""Makes the duels in which a blow is answered (parry, block, guard break, dodge) from fights of the animation thread.
Usage: python3 defence_records.py <folder of fight records> <roblox folder of the combat branch> [luau]. Parries are recorded ones (the "spam" scene: its last blow); for
the rest the attacker of a recorded blow meets somebody the game's own body module moves (defence_foe.luau)."""
import gzip, json, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); R, RB = sys.argv[1:3]; LUAU = sys.argv[3] if len(sys.argv) > 3 else '/tmp/luau/luau'
def find(name):
    for d, _, fs in os.walk(R):
        if name + '.json' in fs and d.endswith('records'): return json.load(open(os.path.join(d, name + '.json')))
    raise SystemExit('no record ' + name)
def save(name, D, c, kind, event, start):
    D.pop('x', None); cut = lambda l: l[start:]; c -= start
    D['frames'], D['cams'], D['foe']['frames'] = ([[round(v, 4) for v in f] for f in cut(l)] for l in (D['frames'], D['cams'], D['foe']['frames']))
    D['hits'] = [[c + 1, kind]]; D['ons'] = list(range(c - 4, c + 4)); D['moments'] = [[max(1, c - 24), c - 4, c, c + 4, kind]]; D['src'] = [None]; D['answers'] = [[c + 1, event, kind == 'heavy']] + ([[c - 8, 'Dash', False]] if event == 'Dodged' else [])
    for k in ('boxes', 'parry', 'server', 'stills', 'holds', 'marks'): D[k] = []
    json.dump(D, gzip.open(os.path.join(HERE, 'duel', name + '.json.gz'), 'wt')); print(name, 'contact', c, 'of', len(D['frames']))
for w in ('Longsword', 'Mace'):
    D = find(w + '-spam'); save(w + 'Parry', D, round(D['server'][-1]), 'light', 'Parry', max(0, round(D['server'][-1]) - 50))
same = lambda p, q: max(abs(a - b) for a, b in zip(p[:112], q[:112])) < 1e-4
for w, scene, out, event, kind, push in (('Longsword', 'chain', 'LongswordBlock', 'Blocked', 'light', (1.6, 10)), ('Sabre', 'chain', 'SabreBlock', 'Blocked', 'light', (1.6, 10)), ('Rapier', 'chain', 'RapierBlock', 'Blocked', 'light', (1.6, 10)),
        ('Mace', 'heavy', 'MaceBlock', 'Blocked', 'heavy', (4.5, 16)), ('Greatsword', 'heavy', 'GreatswordBreak', 'GuardBreak', 'heavy', (4.5, 16)), ('Longsword', 'heavy', 'LongswordDodge', 'Dodged', 'heavy', (0, 1))):
    D = find(w + '-' + scene); c = round(D['server'][0]); F, n = D['frames'], c
    while same(F[n], F[n - 1]) or n < c + 3: # a block stops the blow for two frames only
        n += 1
        if n > c + 14: break
    keep = [i for i in range(len(F)) if not (i > c and same(F[i], F[i - 1]) and sum(same(F[j], F[j - 1]) for j in range(c + 1, i)) >= 2)][:c + 75]
    D['frames'], D['cams'] = [F[i] for i in keep], [D['cams'][i] for i in keep]; at = D['foe']['frames'][c - 1]
    foe = subprocess.run([sys.executable, os.path.join(RB, 'tools/animlab/run.py'), LUAU, RB, os.path.join(HERE, 'defence_foe.luau'), 'Longsword', {'Blocked': 'block', 'GuardBreak': 'break', 'Dodged': 'dodge'}[event], str(c), str(len(keep)), str(at[0]), str(at[2]), str(push[0]), str(push[1])], capture_output=True, text=True)
    D['foe'] = {'weapon': 'Longsword', 'off': '', 'frames': json.loads(foe.stdout)}; save(out, D, c, kind, event, max(0, c - 50))
