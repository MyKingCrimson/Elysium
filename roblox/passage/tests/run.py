"""Runs the Passage modules against a small stand-in for the engine. Usage: python3 run.py /path/to/luau
Proves the rules and the timing, not how Roblox itself behaves: streaming, network smoothing and physics need Studio."""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); UP = os.path.join(HERE, '..')
NAMES = 'game workspace task os warn typeof Vector3 CFrame Instance OverlapParams TweenInfo Enum'.split()
out = ['local Sim = (function()\n' + open(os.path.join(HERE, 'sim.luau')).read() + '\nend)()', 'local SRC = {}']
for n in ('PassageConfig', 'PassageCore', 'PassageRide', 'PassageService', 'PassageView'):
    src = re.sub(r'^export type', 'type', open(os.path.join(UP, n + '.lua')).read(), flags=re.M)
    out.append('SRC.%s = function(env, script, require)\nlocal %s = %s\n%s\nend' % (n, ', '.join(NAMES), ', '.join('env.' + x for x in NAMES), src))
# the likeness is only pictures: here it just remembers where it stands
out.append('SRC.PassageStandIn = function() return { make = function() return { show = function(s) s.up = true end, hide = function(s) s.up = false end, destroy = function(s) s.up = false end } end } end')
out.append(open(os.path.join(HERE, 'cases.luau')).read())
f = tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False); f.write('\n'.join(out)); f.close()
r = subprocess.run([sys.argv[1], f.name], capture_output=True, text=True); print(r.stdout[-6000:], r.stderr[-3000:]); os.unlink(f.name)
sys.exit(0 if r.returncode == 0 and 'ALL PASSED' in r.stdout else 1)
