#!/usr/bin/env python3
"""Finds modules that require each other in a ring while they load: Roblox stops all of them with "required recursively".

  python3 require_loops.py <dir of scripts, e.g. final/ of installers_dry.py>

Counts only what runs at load time: lines that start at the margin and are no function. A require inside a function is fine.
"""
import os, re, sys
d = sys.argv[1]
S = {}
for f in os.listdir(d):
    if f.endswith('.lua') and not re.search(r'Backup|_Old|Before|PreOverhaul', f): S[f[:-4].split('.')[-1]] = open(os.path.join(d, f), errors='replace').read()
def deps(n):
    out = set()
    for l in S[n].split('\n'):
        l = re.sub(r'--.*', '', l)
        if l[:1] in '\t ' or 'require(' not in l or 'function' in l: continue
        out |= {m for m in re.findall(r'"(\w+)"', l) if m in S and m != n}
    return out
G = {n: deps(n) for n in S}
seen, rings = set(), set()
def walk(n, path):
    for m in sorted(G[n]):
        if m in path:
            r = path[path.index(m):]; i = r.index(min(r)); rings.add(' > '.join(r[i:] + r[:i] + [min(r)]))
        elif m not in seen: walk(m, path + [m])
    seen.add(n)
sys.setrecursionlimit(5000)
for n in sorted(G):
    if n not in seen: walk(n, [n])
for r in sorted(rings): print('RING', r)
print(len(G), 'scripts,', len(rings), 'rings'); sys.exit(1 if rings else 0)
