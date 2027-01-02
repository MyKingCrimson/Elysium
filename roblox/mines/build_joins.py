#!/usr/bin/env python3
"""The installer of the five ways between the mines:  python3 build_joins.py <folder with the scripts as they stand in the playtest file>
Every change is a small replacement of text, so what others changed in the same scripts since stays. Writes ../install/join_mines.lua."""
import difflib, json, pathlib, re, sys
d = pathlib.Path(__file__).resolve().parent; base = pathlib.Path(sys.argv[1]); OUT = '/mnt/project-files/mines/game'
WAYS = dict(way_shield='ShieldPool', way_cistern='RedCistern', way_root='RootWater', way_needle='NeedleLake', way_hoist='BucketWell')
T = lambda p: p.read_bytes().decode().replace('\r\n', '\n')


def patches(a, b):
    """replacements (old, new) that turn a into b one after the other; each old text stands there exactly once, and so does each new one on the way back"""
    A, B = a.splitlines(True), b.splitlines(True); ops = [o for o in difflib.SequenceMatcher(None, A, B, autojunk=False).get_opcodes() if o[0] != 'equal']; H = [[o[1], o[2], o[3], o[4]] for o in ops]
    while True:
        bad = None
        for i, (p, q, r, s) in enumerate(H):
            o, n = ''.join(A[p:q]), ''.join(B[r:s])
            if not o.strip() or a.count(o) != 1 or not n.strip() or b.count(n) != 1 or a.count(n) or b.count(o) and o not in n: bad = i; break
        if bad is None: break
        h = H[bad]; up = h[0] > 0 and h[2] > 0
        if up: h[0] -= 1; h[2] -= 1
        if h[1] < len(A) and h[3] < len(B): h[1] += 1; h[3] += 1
        M = []
        for h in H:
            if M and h[0] <= M[-1][1]: M[-1][1] = max(h[1], M[-1][1]); M[-1][3] = max(h[3], M[-1][3])
            else: M.append(h)
        H = M
    P = [(''.join(A[p:q]), ''.join(B[r:s])) for p, q, r, s in H]; x = a
    for o, n in P: assert x.count(o) == 1, o[:80]; x = x.replace(o, n)
    assert x == b
    for o, n in P: assert x.count(n) == 1, n[:80]; x = x.replace(n, o)
    assert x == a; return P


def long(s):
    n = 2
    while ']' + '=' * n + ']' in s: n += 1
    return f"[{'=' * n}[\n{s}]{'=' * n}]"


SCRIPTS = [('ReplicatedStorage.Mines.MineConfig', 'MineConfig.lua', d / 'MineConfig.lua'), ('ServerScriptService.MinePlace', 'MinePlace.lua', d / 'MinePlace.lua'), ('ServerScriptService.MineJoins', 'MineJoins.lua', d / 'MineJoins.lua'),
           ('ServerScriptService.MineWorks', 'MineWorks.lua', d / 'MineWorks.lua'), ('StarterPlayer.StarterPlayerScripts.MineView', 'MineView.client.lua', d / 'MineView.client.lua'), ('ReplicatedStorage.Diving.InnerWater', 'InnerWater.lua', d / 'InnerWater.lua')]
P = []
for path, old, new in SCRIPTS:
    p = patches(T(base / old), T(new)); P += [(path, *q) for q in p]; print(path, len(p), 'places', sum(len(a) + len(b) for a, b in p), 'signs')
for site, a, b in (('LeadCave', 'at = { 174.204, -8.119, 2.456 }, face = { -0.839, 0.544 }', 'at = { 167.46, -8.74, 14 }, face = { -1, 0 }'), ('EmeraldCave', 'at = { -5.924, -28.647, 2.628 }, face = { 0.995, 0.099 }', 'at = { -3.59, -29.24, 7.5 }, face = { 1, 0 }'),
                   ('HearthholmDelve', 'at = { 57.041, -21.605, -15.021 }, face = { 0.116, 0.993 }', 'at = { 36.56, -22.82, 14.5 }, face = { -0.383, 0.924 }')):      # veins that stood in front of a doorway
    assert T(d / f'Data/{site}.lua').count(b) == 1; P.append((f'ReplicatedStorage.Mines.Data.{site}', a, b))
g = lambda v: ('%.3f' % v).rstrip('0').rstrip('.')
row = lambda p: '{ "%s", "%s", %s%s },' % (p['name'], p['mat'], ', '.join(g(v) for v in [*p['at'], *p['size']]), f', "{p["move"]}"' if p.get('move') else '')
parts = lambda m, s: json.load(open(f'{OUT}/{m}/{s}.json'))['parts']
c = T(d / 'MineConfig.lua'); copies = []
for s in WAYS.values():
    m = re.search(s + r' = \{ mine = "(\w+)", at = (\{[^}]+\}), turn = (\d), to = \{ mine = "(\w+)", at = (\{[^}]+\}), turn = (\d)', c)
    copies += [f'\n\t\t{{ way = "{s}", mine = "{m[1]}", at = {m[2]}, turn = {m[3]} }},', f'\n\t\t{{ way = "{s}", mine = "{m[4]}", at = {m[5]}, turn = {int(m[6]) + 2}, far = true }},']
o = T(d / 'join-template.lua')
for k, v in (('--PATCHES--', '\n'.join(f'\t{{ "{a}", {long(b)}, {long(n)} }},' for a, b, n in P)), ('--DATA--', '\n'.join(f'\t{s} = {long(T(d / f"Data/{s}.lua"))},' for s in WAYS.values())),
             ('--PARTS--', '\n'.join(f'\t{s} = {{\n' + '\n'.join('\t\t' + row(p) for p in parts(m, s)) + '\n\t},' for m, s in WAYS.items())), ('--OPENINGS--', '\n'.join('\t' + row(p) for p in parts('join_cuts', 'MineOpenings'))), (' --COPIES--', ''.join(copies))): o = o.replace(k, v, 1)
(d.parent / 'install/join_mines.lua').write_text(o); print('join_mines.lua', len(o))
