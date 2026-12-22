"""Runs the strike effects outside Studio against a small stand-in for the Roblox API.
Usage: python3 roblox/strikeschools/test/run.py <path to the luau command line>"""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', 'src', 'shared')
read = lambda *p: open(os.path.join(*p), encoding='utf-8').read()
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s: n += 1
    return '[%s[\n%s]%s]' % ('=' * n, s, '=' * n)
def splashes(root):
    """Luau that puts the blood splash meshes (joints only) in the stand-in place."""
    import json
    data = json.load(open(os.path.join(root, 'models', 'strikefx', 'out', 'blood', 'splashes.json')))
    out = ['local assets = M.new("Folder") assets.Name = "StrikeAssets" assets.Parent = storage']
    for name, m in data.items():
        out.append('M.skinned(%r, {%s}, {%s}).Parent = assets' % (name, ','.join('"%s"' % b for b in m['bones']), ','.join('{%g,%g,%g}' % tuple(p) for p in m['rest'])))
    return '\n'.join(out)
parts = ['local M = (function()\n' + read(HERE, 'mock.luau') + '\nend)()',
         'local env = setmetatable(M.env, { __index = getfenv() })',
         'local storage = M.service("ReplicatedStorage")',
         'local loaded, sources = {}, {}',
         'env.require = function(m) local n = m.Name if loaded[n] == nil then local f = assert(loadstring(sources[n], "=" .. n)) '
         'local e = setmetatable({ script = m }, { __index = env }) loaded[n] = setfenv(f, e)() end return loaded[n] end']
for name in ('ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeData', 'StrikeSchools', 'StrikeFX'):
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(read(SRC, name + '.lua'))))
parts += [splashes(os.path.join(HERE, '..', '..')), 'M.service("Players").LocalPlayer = M.new("Player") M.service("Players").LocalPlayer.CharacterAdded = M.signal() -- read when the modules load',
          'local fx = env.require(storage:FindFirstChild("StrikeFX"))',
          'local scenario = setfenv(assert(loadstring(%s, "=scenario")), env)' % quote(read(HERE, 'scenario.luau')),
          'scenario(M, fx, env.require(storage:FindFirstChild("StrikeSchools")), env.require(storage:FindFirstChild("StrikeData")), { %ONLY% })']
with tempfile.TemporaryDirectory() as d:
    jobs = []
    for k, group in enumerate((('plain', 'fire'), ('storm', 'holy'), ('sea',), ('blood',))): # side by side: a quarter of the time
        f = os.path.join(d, 'part%d.luau' % k)
        open(f, 'w', encoding='utf-8').write('\n'.join(parts).replace('%ONLY%', ', '.join('"%s"' % g for g in group)))
        jobs.append(subprocess.Popen([sys.argv[1], f]))
    sys.exit(max([job.wait() for job in jobs]))
