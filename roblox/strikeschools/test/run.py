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
parts = ['local M = (function()\n' + read(HERE, 'mock.luau') + '\nend)()',
         'local env = setmetatable(M.env, { __index = getfenv() })',
         'local storage = M.service("ReplicatedStorage")',
         'local loaded, sources = {}, {}',
         'env.require = function(m) local n = m.Name if loaded[n] == nil then local f = assert(loadstring(sources[n], "=" .. n)) '
         'local e = setmetatable({ script = m }, { __index = env }) loaded[n] = setfenv(f, e)() end return loaded[n] end']
for name in ('ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeData', 'StrikeSchools', 'StrikeFX'):
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(read(SRC, name + '.lua'))))
parts += ['M.service("Players").LocalPlayer = M.new("Player") -- read when the modules load',
          'local fx = env.require(storage:FindFirstChild("StrikeFX"))',
          'local scenario = setfenv(assert(loadstring(%s, "=scenario")), env)' % quote(read(HERE, 'scenario.luau')),
          'scenario(M, fx, env.require(storage:FindFirstChild("StrikeSchools")), env.require(storage:FindFirstChild("StrikeData")))']
with tempfile.TemporaryDirectory() as d:
    f = os.path.join(d, 'all.luau')
    open(f, 'w', encoding='utf-8').write('\n'.join(parts))
    sys.exit(subprocess.run([sys.argv[1], f]).returncode)
