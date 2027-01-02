"""Shows what the game's strike code draws, without Studio, in the scene the looks were approved in.
Usage: python3 view.py <school> <out folder> [--q 3] [--night] [--view behind|side] [--t 0,0.1,...] (seconds after the strike starts)
Needs luau in $LUAU, and a copy of tools/strikepreview/scene3d with three.js in $SCENE."""
import argparse, json, os, re, subprocess, sys, tempfile, shutil, runpy
HERE = os.path.dirname(os.path.abspath(__file__)); RB = os.path.join(HERE, '..', '..')
a = argparse.ArgumentParser(); a.add_argument('school'); a.add_argument('out'); a.add_argument('--q', type=int, default=3); a.add_argument('--night', action='store_true')
a.add_argument('--view', default=''); a.add_argument('--t', default='0,0.05,0.1,0.18,0.25,0.35,0.45,0.6'); a.add_argument('--fps', type=int, default=60); a.add_argument('--movie', action='store_true')
a.add_argument('--stab', action='store_true', help='a spear thrust instead of a cut, at 1.3 s when the arm is at rest: contact is --t 0.88')
a.add_argument('--move', help='a real move of a weapon from ../test/moves/moves.json, such as Sword:SwordHeavy, starting at --t 0.8')
a.add_argument('--stop', help='with --move: the hit freezes the blade, as <animation frame>:<frames>, such as 33:6')
a.add_argument('--data', action='store_true', help='only write the frames, no pictures')
a.add_argument('--grey', action='store_true')
o = a.parse_args(); SCENE = os.environ.get('SCENE', '/tmp/fx3'); LUAU = os.environ.get('LUAU', '/tmp/luau/luau')
src = os.path.join(RB, 'tools', 'strikepreview', 'scene3d')
for f in ('scene.js', 'game.js', 'i.html'): shutil.copy(os.path.join(src, f), SCENE)
os.makedirs(os.path.join(SCENE, 'tex'), exist_ok=True)
outs = os.path.join(RB, 'models', 'strikefx', 'out')
for d in (outs, os.path.join(outs, 'schools'), os.path.join(outs, 'combo')):
    for f in os.listdir(d):
        if f.endswith('.png'): shutil.copy(os.path.join(d, f), os.path.join(SCENE, 'tex'))
blood = o.school != 'plain'; mode = 'bloodf' if blood else 'plain' # every school is drawn as a whole combo: hits at 0.57, 1.37 and 2.17 s
frames = int((4.9 if blood else 1.7) * o.fps)
pathfile = os.path.join(SCENE, 'path_%s_%d.json' % (mode, o.fps)); shot = os.path.join(HERE, 'shot.js')
if not os.path.exists(pathfile): subprocess.check_call(['node', shot, SCENE, 'path', mode, str(frames), str(o.fps), pathfile])
path = json.load(open(pathfile))
# the strike: where the preview's blade starts, meets the target and stops
swing = lambda t0, kind, life: '{from=%g,hit=%g,to=%g,kind="%s",life=%g}' % (t0 + .5, t0 + .5 + .07, t0 + .5 + .1334, kind, life)
swings = [swing(0, 'light', .11)] if not blood else [swing(0, 'light', .11), swing(.8, 'light', .11), swing(1.6, 'finisher', .26)]
if o.stab: # the point drives 2.6 studs along the shaft, at the chest
    swings = ['{from=1.3,hit=1.38,to=1.4334,kind="light",life=.11}']; path = []
    for f in range(frames):
        k = min(max((f / o.fps - 1.3) / .1334, 0), 1); x = .3 + 2.6 * k * k * (3 - 2 * k)
        path.append([x, 3.3, 1.2, x + 3.4, 3.7, .7])
if o.move:
    m = next(r for r in json.load(open(os.path.join(HERE, '..', 'test', 'moves', 'moves.json'))) if r['w'] + ':' + r['id'] == o.move)
    way, kind = m['p'], 'finisher' if m['life'] > .11 else 'light'
    # as the server does it: the hit comes when the blade is at the target's chest, during the hit frames
    span = range(12, min(len(way), round((m['he'] - m['hs'] + 2) * 6) + 1))
    reach = min(span, key=lambda i: min(sum((a + (b - a) * k / 8 - c) ** 2 for a, b, c in zip(way[i][:3], way[i][3:], (.4, 3.8, -4.3))) for k in range(9)))
    swings = ['{from=1.3,hit=%g,to=%g,kind="%s",life=%g}' % (1.3 + reach / 360, 1.3 + len(way) / 360, kind, m['life'])]; path = []
    held, rest = [float(v) for v in o.stop.split(':')] if o.stop else (1e9, 0); held -= m['hs'] - 2
    if o.stop: swings = ['{from=1.3,hit=%g,to=%g,kind="%s",life=%g}' % (1.3 + held / 60, 1.3 + len(way) / 360 + rest / 60, kind, m['life'])]
    for f in range(frames):
        at = max((f / o.fps - 1.3) * 60, 0); at = max(held, at - rest) if at > held else at
        p = way[min(round(at * 6), len(way) - 1)]
        path.append([-p[2], p[1], p[0], -p[5], p[4], p[3]]) # the attacker looks along x here, along -z in the list
    # the stand-in for the combat's SwingWay: the same move, seen from the attacker's root
    seen = ','.join('{%g,%g,%g,%g,%g,%g}' % (p[0], p[1] - 3, p[2], p[3], p[4] - 3, p[5]) for p in way)
    WAY = ('local P = {%s} local v = Vector3.new return { frame = function() local x = (workspace:GetAttribute("ViewTime") - 1.3) * 60 if x > %g then x = math.max(%g, x - %g) end return math.clamp(x, 0, (#P - 1) / 6) end,'
           ' at = function(_, f) local x = math.clamp(f * 6, 0, #P - 1) local a, b, k = P[math.floor(x) + 1], P[math.ceil(x) + 1], x %% 1'
           ' return v(a[1], a[2], a[3]):Lerp(v(b[1], b[2], b[3]), k), v(a[4], a[5], a[6]):Lerp(v(b[4], b[5], b[6]), k) end,'
           ' clip = function() return P, 0, (#P - 1) / 6 end }') % (seen, held, held, rest)
def source(name):
    """A module's text; pictures that still have to be uploaded get a made-up number, so that their schools are drawn."""
    import re
    text, n = read(SRC, name + '.lua'), iter(range(900000001, 900000099))
    return re.sub(r'(\t\w+ = )0(, -- \[\w+\.png\])', lambda m: m[1] + str(next(n)) + m[2], text) if name == 'StrikeData' else text
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s: n += 1
    return '[%s[\n%s]%s]' % ('=' * n, s, '=' * n)
read = lambda *p: open(os.path.join(*p), encoding='utf-8').read()
def splashes(root):
    """Luau that puts the blood splash meshes (joints only) in the stand-in place."""
    import json
    data = json.load(open(os.path.join(root, 'models', 'strikefx', 'out', 'blood', 'splashes.json')))
    data.update(json.load(open(os.path.join(root, 'models', 'strikefx', 'out', 'combo', 'sheet.json'))))
    out = ['local assets = M.new("Folder") assets.Name = "StrikeAssets" assets.Parent = storage']
    for name, m in data.items():
        out.append('M.skinned(%r, {%s}, {%s}).Parent = assets' % (name, ','.join('"%s"' % b for b in m['bones']), ','.join('{%g,%g,%g}' % tuple(p) for p in m['rest'])))
    return '\n'.join(out)
skins = json.load(open(os.path.join(outs, 'blood', 'splashes.json'))); skins.update(json.load(open(os.path.join(outs, 'combo', 'sheet.json'))))
json.dump(skins, open(os.path.join(SCENE, 'splashes.json'), 'w'))
T = os.path.join(HERE, '..', 'test'); SRC = os.path.join(RB, 'src', 'shared')
parts = ['local M = (function()\n' + read(T, 'mock.luau') + '\nend)()', 'local env = setmetatable(M.env, { __index = getfenv() })', 'local storage = M.service("ReplicatedStorage")', 'local loaded, sources = {}, {}',
  'env.require = function(m) local n = m.Name if loaded[n] == nil then local f = assert(loadstring(sources[n], "=" .. n)) local e = setmetatable({ script = m }, { __index = env }) loaded[n] = setfenv(f, e)() end return loaded[n] end']
for name in ('ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeComboData', 'StrikeData', 'StrikeHeavy', 'StrikeStorm', 'StrikeFire', 'StrikeCombos', 'StrikeSchools', 'StrikeFX'):
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(source(name))))
if o.move: parts.append('do local m = M.new("ModuleScript") m.Name = "SwingWay" m.Parent = storage end sources.SwingWay = %s' % quote(WAY))
eye = {'': (-3, 6.6, 14.5), 'behind': (-7.5, 5.2, 3.2), 'side': (4.5, 4.5, 16)}[o.view] if not blood else {'': (-2.2, 7.4, 18.5), 'behind': (-11, 7.2, 4.6), 'side': (4.5, 4.5, 16)}[o.view]
opt = 'math.randomseed(5) local OPT = { fps=%d, quality=%d, clock=%d, school=%r, eye=M.vec(%g,%g,%g), look=M.vec(2,3.5,0), swings={%s}, path={%s} }' % (o.fps, o.q, 23 if o.night else 12, o.school, *eye, ','.join(swings), ','.join('{%s}' % ','.join('%g' % v for v in p) for p in path))
parts += [splashes(RB), 'M.service("Players").LocalPlayer = M.new("Player") M.service("Players").LocalPlayer.CharacterAdded = M.signal()', 'local fx = env.require(storage:FindFirstChild("StrikeFX"))', opt,
  'setfenv(assert(loadstring(%s, "=record")), env)(M, fx, env.require(storage:FindFirstChild("StrikeSchools")), env.require(storage:FindFirstChild("StrikeData")), OPT, setfenv(assert(loadstring(%s, "=frame")), env))' % (quote(read(HERE, 'record.luau')), quote(read(HERE, 'frame.luau')))]
f = os.path.join(tempfile.mkdtemp(), 'r.luau'); open(f, 'w').write('\n'.join(parts))
r = subprocess.run([LUAU, f], capture_output=True, text=True)
lines = [l for l in r.stdout.splitlines() if l.startswith('{"t"')]
if len(lines) < len(path): sys.exit(r.stdout[-1500:] + r.stderr[-1500:])
ids = {'rbxassetid://' + i: n for i, n in re.findall(r'(\d{9,}), -- \[([\w.]+)', source('StrikeData'))}
name = '%s%s_q%d_%s%s' % (o.school, '_stab' if o.stab else '_' + o.move.split(':')[1] if o.move else '', o.q, 'night' if o.night else 'day', '_' + o.view if o.view else '')
open(os.path.join(SCENE, 'g_%s.json' % name), 'w').write('{"fps":%d,"stick":%s,"tex":%s,"frames":[%s]}' % (o.fps, json.dumps(path if o.stab or o.move else None), json.dumps(ids), ',\n'.join(lines)))
if o.data: sys.exit()
os.makedirs(o.out, exist_ok=True)
subprocess.check_call(['node', shot, SCENE, 'movie' if o.movie else 'stills', mode, 'g_%s.json' % name, '1' if o.night else '0', o.view, os.path.join(o.out, name), o.t if not o.movie else str(frames)])
