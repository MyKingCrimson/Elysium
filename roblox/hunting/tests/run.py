#!/usr/bin/env python3
"""Offline tests of the hunt (no Studio): python3 roblox/hunting/tests/run.py rules | play | prints | server <folder of scripts as build_install.py --dry --out wrote them> | syntax
LUAU = path of the luau program (default /opt/luau/luau)."""
import os, pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent; roblox = root.parent
want = sys.argv[1] if len(sys.argv) > 1 else 'rules'
luau = os.environ.get('LUAU', '/opt/luau/luau')
def run(text):
    with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(text)
    return subprocess.call([luau, f.name])
files = {m: (root / d / (m + '.lua')).read_text() for d, m in [('shared', 'HuntConfig'), ('shared', 'HuntRules'), ('server', 'HuntService')]}
if want == 'syntax':  # every file is read by the compiler, none is run
    bad = 0
    for f in sorted(root.glob('*/*.lua')): bad += run('local _ = function(script)\n' + f.read_text().replace('--!strict', '') .replace('export type', 'type') + '\nend\n') != 0
    print('syntax', 'FAILED' if bad else 'ok'); sys.exit(bad)
if want == 'prints':  # the part of HuntView that shapes a print
    v = (root / 'client/HuntView.lua').read_text(); part = v[v.index('local EARTH = {'):v.index('local pool = ObjectPool')] + v[v.index('local function lay('):v.index("-- the grass thread's module")]
    t = (here / 'prints.test.luau').read_text(); i = t.index('local n = 0')
    sys.exit(run(t[:i] + part.replace('--!strict', '') + '\nlocal SHAPED = shape\n' + t[i:]))
if want == 'server':
    out = pathlib.Path(sys.argv[2])
    files['HuntingService'] = (out / 'ServerScriptService.HuntingService.lua').read_text()
    files['SkillData'] = (out / 'ReplicatedStorage.Skills.SkillData.lua').read_text().replace('Skills.Parent:FindFirstChild', '({ FindFirstChild = function() end }):FindFirstChild')  # no CraftConfig here
    files['SkillConfig'] = (pathlib.Path(sys.argv[3]) / 'ReplicatedStorage.Skills.SkillConfig.lua').read_text()
s = (roblox / 'craft/offline-tests/shim.luau').read_text()
for m, src in files.items():
    s += '\nMODS["%s"] = function(script)\n%s\nend\n' % (m, src.replace('--!strict', '').replace('export type', 'type'))
sys.exit(run(s + '\n' + (here / (want + '.test.luau')).read_text()))
