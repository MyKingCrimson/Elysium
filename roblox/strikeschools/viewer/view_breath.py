"""Shows what BreathFX draws, without Studio. Usage: python3 view_breath.py fire|frost <out folder> [--q 3] [--night] [--view hunter|front] [--t 0.2,1,...] [--movie seconds]
Seconds count from the start of the breath. Needs luau in $LUAU, and a copy of tools/strikepreview/scene3d with three.js in $SCENE."""
import argparse, os, re, shutil, subprocess, sys, tempfile, json
HERE = os.path.dirname(os.path.abspath(__file__)); RB = os.path.join(HERE, '..', '..'); T = os.path.join(HERE, '..', 'test'); SRC = os.path.join(RB, 'src', 'shared')
a = argparse.ArgumentParser(); a.add_argument('kind'); a.add_argument('out'); a.add_argument('--q', type=int, default=3); a.add_argument('--night', action='store_true')
a.add_argument('--view', default=''); a.add_argument('--t', default='0.25,0.8,1.5,2.05,2.8,5'); a.add_argument('--movie', type=float, default=0)
o = a.parse_args(); LUAU = os.environ.get('LUAU', '/tmp/luau/luau'); SCENE = tempfile.mkdtemp()
shared = os.environ.get('SCENE', '/tmp/fx3')
for f in os.listdir(shared):
    if f.endswith('.js') or f == 'node_modules': os.symlink(os.path.join(shared, f), os.path.join(SCENE, f))
os.remove(os.path.join(SCENE, 'game.js')) if os.path.lexists(os.path.join(SCENE, 'game.js')) else None
shutil.copy(os.path.join(RB, 'tools', 'strikepreview', 'scene3d', 'game.js'), SCENE)
for f in ('breath.js', 'breath.html'): shutil.copy(os.path.join(HERE, f), SCENE)
os.makedirs(os.path.join(SCENE, 'tex')); outs = os.path.join(RB, 'models', 'strikefx', 'out')
for d in (outs, os.path.join(outs, 'schools'), os.path.join(outs, 'combo')):
    for f in os.listdir(d):
        if f.endswith('.png'): shutil.copy(os.path.join(d, f), os.path.join(SCENE, 'tex'))
read = lambda *p: open(os.path.join(*p), encoding='utf-8').read()
def source(name):
    text, n = read(SRC, name + '.lua'), iter(range(900000001, 900000099))
    return re.sub(r'(\t\w+ = )0(, -- \[\w+\.png\])', lambda m: m[1] + str(next(n)) + m[2], text) if name == 'StrikeData' else text
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s: n += 1
    return '[%s[\n%s]%s]' % ('=' * n, s, '=' * n)
chunk = lambda name, *p: 'setfenv(assert(loadstring(%s, "=%s")), env)' % (quote(read(*p)), name)
parts = ['math.randomseed(5) local M = (function()\n' + read(T, 'mock.luau') + '\nend)()', 'local env = setmetatable(M.env, { __index = getfenv() })', 'local storage = M.service("ReplicatedStorage")', 'local loaded, sources = {}, {}',
  'env.require = function(m) local n = m.Name if loaded[n] == nil then local f = assert(loadstring(sources[n], "=" .. n)) local e = setmetatable({ script = m }, { __index = env }) loaded[n] = setfenv(f, e)() end return loaded[n] end',
  'local get = function(n) return env.require(storage:FindFirstChild(n)) end']
for name in ('ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeComboData', 'StrikeData', 'StrikeHeavy', 'StrikeStorm', 'StrikeFire', 'StrikeCombos', 'StrikeSchools', 'StrikeFX', 'BreathData', 'BreathFX'):
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(source(name))))
times = o.t.split(','); frames = int(((o.movie or max(map(float, times))) + .55) * 60) + 2
parts += ['M.service("Players").LocalPlayer = M.new("Player") M.service("Players").LocalPlayer.CharacterAdded = M.signal()',
  'local drake = %s(M, get("BreathData"))' % chunk('drake', HERE, 'drake.luau'),
  'local OPT = { kind=%r, quality=%d, clock=%d, fps=60, frames=%d, eye=M.vec(16,13,47), look=M.vec(17,4,0) }' % (o.kind, o.q, 23 if o.night else 12, frames),
  '%s(M, get("StrikeFX"), get("BreathFX"), get("BreathData"), drake, OPT, %s)' % (chunk('record', HERE, 'record_breath.luau'), chunk('frame', HERE, 'frame.luau'))]
f = os.path.join(SCENE, 'r.luau'); open(f, 'w').write('\n'.join(parts))
r = subprocess.run([LUAU, f], capture_output=True, text=True); lines = [l for l in r.stdout.splitlines() if l.startswith('{"t"')]
if len(lines) < frames: sys.exit(r.stdout[-1500:] + r.stderr[-1500:])
ids = {'rbxassetid://' + i: n for i, n in re.findall(r'(\d{9,}), -- \[([\w.]+)', source('StrikeData'))}
open(os.path.join(SCENE, 'g_breath.json'), 'w').write('{"fps":60,"stick":null,"tex":%s,"frames":[%s]}' % (json.dumps(ids), ',\n'.join(lines)))
os.makedirs(o.out, exist_ok=True); name = '%s_q%d_%s%s' % (o.kind, o.q, 'night' if o.night else 'day', '_' + o.view if o.view else '')
subprocess.check_call(['node', os.path.join(HERE, 'shot.js'), SCENE, 'movie' if o.movie else 'stills', 'breath-' + o.kind, 'g_breath.json', '1' if o.night else '0', o.view, os.path.join(o.out, name), str(int((o.movie + .5) * 60)) if o.movie else o.t])
shutil.rmtree(SCENE)
