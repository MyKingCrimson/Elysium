"""Runs the strike effects outside Studio against a small stand-in for the Roblox API.
Usage: python3 roblox/strikeschools/test/run.py <path to the luau command line> [<path to WorldTouch.lua>]
With the grass thread's WorldTouch it also checks what each strike tells the ground, and in which order."""
import os, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, '..', '..', 'src', 'shared')
read = lambda *p: open(os.path.join(*p), encoding='utf-8').read()
def source(name):
    """A module's text; pictures that still have to be uploaded get a made-up number, so that their schools are drawn."""
    import re
    text, n = read(SRC, name + '.lua'), iter(range(900000001, 900000099))
    return re.sub(r'(\t\w+ = )0(, -- \[\w+\.png\])', lambda m: m[1] + str(next(n)) + m[2], text) if name == 'StrikeData' else text
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s: n += 1
    return '[%s[\n%s]%s]' % ('=' * n, s, '=' * n)
def splashes(root):
    """Luau that puts the blood splash meshes (joints only) in the stand-in place."""
    import json
    data = json.load(open(os.path.join(root, 'models', 'strikefx', 'out', 'blood', 'splashes.json')))
    data.update(json.load(open(os.path.join(root, 'models', 'strikefx', 'out', 'combo', 'sheet.json'))))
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
for name in ('ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeComboData', 'StrikeData', 'StrikeHeavy', 'StrikeStorm', 'StrikeFire', 'StrikeSea', 'StrikeHoly', 'StrikeBlood', 'StrikeNature', 'StrikeDeath', 'StrikeForce', 'StrikeAsh', 'StrikeCorruption', 'StrikePlain', 'StrikeCritical', 'StrikeGuard', 'StrikeCombos', 'StrikeSchools', 'StrikeFX'):
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(source(name))))
if len(sys.argv) > 2:
    parts.append('do local m = M.new("ModuleScript") m.Name = "WorldTouch" m.Parent = storage end sources.WorldTouch = %s' % quote(read(sys.argv[2])))
parts += [splashes(os.path.join(HERE, '..', '..')), 'M.service("Players").LocalPlayer = M.new("Player") M.service("Players").LocalPlayer.CharacterAdded = M.signal() -- read when the modules load',
          'local fx = env.require(storage:FindFirstChild("StrikeFX"))',
          'local scenario = setfenv(assert(loadstring(%s, "=scenario")), env)' % quote(read(HERE, 'scenario.luau')),
          'scenario(M, fx, env.require(storage:FindFirstChild("StrikeSchools")), env.require(storage:FindFirstChild("StrikeData")), { %ONLY% })']
breath = parts[:-2] + ['do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (n, n, quote(read(SRC, n + '.lua'))) for n in ('BreathData', 'BreathFX')] + [
          'local get = function(n) return env.require(storage:FindFirstChild(n)) end',
          'local drake = setfenv(assert(loadstring(%s, "=drake")), env)(M, get("BreathData"))' % quote(read(HERE, '..', 'viewer', 'drake.luau')),
          'setfenv(assert(loadstring(%s, "=breath")), env)(M, fx, get("BreathFX"), get("BreathData"), get("ElysiumTheme"), drake)' % quote(read(HERE, 'breath.luau'))]
import json
rows = json.loads(read(HERE, 'moves', 'moves.json'))
moves = parts[:-2] + ['local MOVES = {%s}' % ',\n'.join('{ name = "%s %s", motion = "%s", hs = %g, he = %g, life = %g, p = {%s} }' % (
          r['w'], r['id'], r['kind'], r['hs'], r['he'], r['life'], ','.join('{%s}' % ','.join('%g' % v for v in q) for q in r['p'])) for r in rows),
          'setfenv(assert(loadstring(%s, "=moves")), env)(M, fx, MOVES)' % quote(read(HERE, 'moves.luau'))]
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, 'breath.luau')
    open(os.path.join(d, 'moves.luau'), 'w', encoding='utf-8').write('\n'.join(moves))
    open(f, 'w', encoding='utf-8').write('\n'.join(breath))
    jobs = [subprocess.Popen([sys.argv[1], os.path.join(d, n + '.luau')]) for n in ('breath', 'moves') if os.environ.get('ONLY', n) == n]
    for k, group in enumerate(() if os.environ.get("ONLY") else (('heavy', 'storm'), ('heavy', 'fire'), ('plain', 'fire'), ('storm', 'holy'), ('sea',), ('blood',), ('heavy', 'sea', 'holy'), ('heavy', 'blood', 'nature'), ('heavy', 'death', 'force'), ('heavy', 'ash'), ('heavy', 'corruption'), ('heavy', 'plain'))): # side by side: a quarter of the time
        f = os.path.join(d, 'part%d.luau' % k)
        open(f, 'w', encoding='utf-8').write('\n'.join(parts).replace('%ONLY%', ', '.join('"%s"' % g for g in group)))
        jobs.append(subprocess.Popen([sys.argv[1], f]))
    sys.exit(max([job.wait() for job in jobs]))
