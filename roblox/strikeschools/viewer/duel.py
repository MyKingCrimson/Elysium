"""Films a strike in a real fight: the game's own fighters and animations, on Hearthholm's green, from the player's camera.
Usage: python3 duel.py <school> <out folder> [--weapon Greatsword] [--look combo|heavy|classic] [--q 3] [--night] [--t 1.5,2,...] [--movie [--from s] [--to s]]
Needs luau in $LUAU, a copy of tools/strikepreview/scene3d with three.js in $SCENE, and the green (green_p.bin, green_c.bin: triangles
and colours cut from project file hearthholm-village-v4.glb round (-6900, 124.3, 4900)) in $GREEN."""
import argparse, gzip, json, os, re, runpy, shutil, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); RB = os.path.join(HERE, '..', '..'); T = os.path.join(HERE, '..', 'test'); SRC = os.path.join(RB, 'src', 'shared')
a = argparse.ArgumentParser(); a.add_argument('school'); a.add_argument('out'); a.add_argument('--weapon', default='Greatsword'); a.add_argument('--look', default='heavy'); a.add_argument('--q', type=int, default=3)
a.add_argument('--night', action='store_true'); a.add_argument('--t', default=''); a.add_argument('--movie', action='store_true'); a.add_argument('--from', dest='t0', type=float, default=0); a.add_argument('--to', dest='t1', type=float, default=99); a.add_argument('--step', type=int, default=1)
a.add_argument('--cam', default='', help='a second look: side or close'); a.add_argument('--reduced', action='store_true'); a.add_argument('--stats', action='store_true'); a.add_argument('--reach', action='store_true', help='how far behind and beside the struck one each hit is seen, in studs, to size its hitbox'); a.add_argument('--kind', default='', help='which kind of the nature strike (StrikeComboData.natureHeavy.Kinds)')
a.add_argument('--take', default='', help='a rough idea of the last hit instead of the strike: breach, wall, breaker (sea_takes.js)')
a.add_argument('--wish', default='', help="which of Amaria's wishes (StrikeComboData.corruptionHeavy.Wishes)"); a.add_argument('--orbit', default='', help='degrees walked round the struck one before each later hit, as in a fight: 70,60'); a.add_argument('--mine', default='', help='foe = this is the struck one\'s own screen (with --cam foe)'); a.add_argument('--houses', action='store_true', help='the place round the fight as pieces that can be copied (to be held)')
a.add_argument('--beside', default='', help='a second fight at the same time, as weapon,right,back: GreatswordBreak,8,-3'); a.add_argument('--dump', default='', help='(used by --beside)'); a.add_argument('--shift', default=''); a.add_argument('--smooth', action='store_true', help='the blows with their speed built over six frames (speed.py)')
o = a.parse_args(); LUAU = os.environ.get('LUAU', '/tmp/luau/luau'); shared = os.environ.get('SCENE', '/tmp/fx3'); GREEN = os.environ.get('GREEN', '/tmp')
read = lambda *p: open(os.path.join(*p), encoding='utf-8').read()
D = json.load(gzip.open(os.path.join(HERE, 'duel', o.weapon + '.json.gz'))); W = json.load(open(os.path.join(HERE, 'duel', 'weapons.json')))
for c in D['cams']: c[3] += .38 # the player looks a little past their own shoulder, as one does in a fight
if o.smooth: import speed; speed.smooth(D, o.weapon)
if o.shift:
    sx, sz = map(float, o.shift.split(','))
    for F in D['frames'] + D['foe']['frames']:
        for j in range(0, len(F) - 6, 7): F[j] += sx; F[j + 2] += sz
FLATME = [list(f) for f in D['frames']]; TURNS = []
if o.orbit: # everything turns about the struck one between two hits; the world stands still
    import math
    ss = lambda x: (lambda t: t * t * (3 - 2 * t))(min(1, max(0, x))); stops = [float(v) * math.pi / 180 for v in o.orbit.split(',')]; H_ = [h[0] for h in D['hits']]; pivot = D['foe']['frames'][0][:3]
    for i in range(len(D['frames'])):
        t = sum(s * ss((i + 1 - H_[k] - 9) / max(1, H_[k + 1] - H_[k] - 20)) for k, s in enumerate(stops)); TURNS.append(t); c_, s_, hc, hs = math.cos(t), math.sin(t), math.cos(t / 2), math.sin(t / 2)
        spot = lambda x, z: (pivot[0] + (x - pivot[0]) * c_ + (z - pivot[2]) * s_, pivot[2] - (x - pivot[0]) * s_ + (z - pivot[2]) * c_)
        for F in (D['frames'][i], D['foe']['frames'][i]):
            for j in range(0, len(F) - 6, 7):
                F[j], F[j + 2] = spot(F[j], F[j + 2]); w, x, y, z = F[j + 3:j + 7]; F[j + 3:j + 7] = [hc * w - hs * y, hc * x + hs * z, hc * y + hs * w, hc * z - hs * x]
        c = D['cams'][i]; c[0], c[2] = spot(c[0], c[2]); c[3] += t
BLADE = {'Greatsword': (.8, 5.1), 'Katana': (.35, 3.62), 'Sword': (.35, 3.45), 'Dagger': (.3, 1.6), 'Spear': (3.8, 5.05), 'Rapier': (.35, 3.98), 'Longsword': (.5, 4.14), 'Mace': (1.3, 2.55), 'Sabre': (.35, 3.42), 'Greataxe': (.86, 3.45), 'Bo': (.96, 3.2), 'Battleaxe': (2.2, 3.3), 'Qiang': (4.7, 5.75), 'Moonglaive': (4.4, 5.6)}[re.sub('(Chain|Heavy|Crit|Parry|Block|Break|Dodge)$', '', o.weapon)]
FOEBLADE = {'Sword': (.35, 3.45), 'Longsword': (.5, 4.14)}.get(D['foe']['weapon'], (.35, 3.45))
def source(name):
    text, n = read(SRC, name + '.lua'), iter(range(900000001, 900000099))
    return re.sub(r'(\t\w+ = )0(, -- \[\w+\.png\])', lambda m: m[1] + str(next(n)) + m[2], text) if name == 'StrikeData' else text
def quote(s):
    n = 1
    while ']' + '=' * n + ']' in s: n += 1
    return '[%s[\n%s]%s]' % ('=' * n, s, '=' * n)
BUTT = {'Spear': (0, -3.5), 'Bo': (0, -3.2), 'Qiang': (0, -3)}.get(re.sub('(Chain|Heavy|Crit|Parry|Block|Break|Dodge)$', '', o.weapon)) # the other end, for the blows that strike with it
outs = os.path.join(RB, 'models', 'strikefx', 'out')
skins = json.load(open(os.path.join(outs, 'blood', 'splashes.json'))); skins.update(json.load(open(os.path.join(outs, 'combo', 'sheet.json'))))
# swings: where the trail is on (1-based frames), the hit in it
groups = []
for f in D['ons']:
    if groups and f - groups[-1][-1] < 9: groups[-1].append(f)
    else: groups.append([f])
if D.get('moments'): groups = [list(range(m[1], m[3] + 1)) for m in D['moments']] # the two blows of a critical may follow without a gap
swings = []
for g in groups:
    hit = [h for h in D['hits'] if g[0] <= h[0] <= g[-1] + 9]
    kind = hit[0][1] if hit else 'light'; wide, life = {'light': (.55, .11), 'heavy': (1, .22), 'first': (.55, .11), 'skill': (1, .22)}[kind]
    src = D.get('src', [None] * 9)[[h[0] for h in D['hits']].index(hit[0][0])] if hit else None; base, tip = BUTT if src == 'Butt' else BLADE
    swings.append('{from=%d,to=%d,strikes=%d,hit=%d,kind="%s",life=%g,width=%g,base=%g,tip=%g}' % (g[0], g[-1], D['strikes'][len(swings)] if D.get('strikes') else g[0], hit[0][0] if hit else -1, kind, life, wide, base, tip))
lst = lambda rows: '{%s}' % ',\n'.join('{%s}' % ','.join('%g' % v for v in r) for r in rows)
# the hit-stop holds the blade: the move's own clock stands still there
clock, x = [], 0
for i, F in enumerate(D['frames']):
    if i and max(abs(p - q) for p, q in zip(F[105:112], D['frames'][i - 1][105:112])) > 1e-4: x += 1
    clock.append(x)
WAYCODE = '''local W = { now = 1, swing = nil } local CF, V = CFrame, Vector3
local ME, CLOCK_, TIP, BASE = %s, {%s}, %g, %g
local rows = {} for i, c in CLOCK_ do rows[c] = i end
local function pose(i) local F = ME[i] local w, x, y, z = F[109], F[110], F[111], F[112]
 return V.new(F[106] - F[1], F[107] - 3 - math.max(0, F[2] - 2.4), F[108] - F[3]), V.new(2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)) end
function W.frame() return CLOCK_[W.now] end
function W.at(_, f) local a = rows[math.clamp(math.floor(f), 0, #rows)] local b = rows[math.clamp(math.ceil(f), 0, #rows)] or a
 local p, u = pose(a) local q, v = pose(b) local k = f %% 1 local at, up = p:Lerp(q, k), u
 local d = math.clamp(u:Dot(v), -1, 1) local th = math.acos(d) if th > 1e-3 and th < 3.1 then up = u * (math.sin((1 - k) * th) / math.sin(th)) + v * (math.sin(k * th) / math.sin(th)) end
 local s, tip, base = 1, TIP, BASE if W.swing then s, tip, base = W.swing.width, W.swing.tip, W.swing.base end return at + up * (tip + (base - tip) * s), at + up * tip end
function W.clip() local s = W.swing if not s then return nil, 0, 0, 0 end return s, CLOCK_[s.from], CLOCK_[s.to], CLOCK_[s.strikes] end
return W''' % (lst(FLATME), ','.join(map(str, clock)), BLADE[1], BLADE[0])
TOUCH = 'local W = { sent = {} } function W.send(kind, p, o) local s = { kind = kind, p = p, size = o and o.Size or 1, n = #W.sent } table.insert(W.sent, s) return s end function W.reach() return 0 end function W.field() return 0 end return W'
LAYERS = 'local all = {} return { all = all, get = function(b) all[b] = all[b] or { over = {}, overW = {}, drop = 0 } return all[b] end, peek = function(b) return all[b] end }' # as in the game: joints pulled towards a pose by weight
names = ['ElysiumTheme', 'ObjectPool', 'LimbData', 'StrikeComboData', 'StrikeData', 'StrikeHeavy', 'StrikeStorm', 'StrikeFire', 'StrikeSea', 'StrikeHoly', 'StrikeBlood', 'StrikeNature', 'StrikeDeath', 'StrikeForce', 'StrikeAsh', 'StrikeCorruption', 'StrikePlain', 'StrikeCritical', 'StrikeGuard', 'StrikeCombos', 'StrikeSchools', 'StrikeFX']
parts = ['local M = (function()\n' + read(T, 'mock.luau') + '\nend)()', 'local CLOCK = os.clock', 'local env = setmetatable(M.env, { __index = getfenv() }) env.CLOCK = CLOCK', 'local storage = M.service("ReplicatedStorage")', 'local loaded, sources = {}, {}',
  'env.require = function(m) local n = m.Name if loaded[n] == nil then local f = assert(loadstring(sources[n], "=" .. n)) local e = setmetatable({ script = m }, { __index = env }) loaded[n] = setfenv(f, e)() end return loaded[n] end',
  'local assets = M.new("Folder") assets.Name = "StrikeAssets" assets.Parent = storage']
for name, m in skins.items(): parts.append('M.skinned(%r, {%s}, {%s}).Parent = assets' % (name, ','.join('"%s"' % b for b in m['bones']), ','.join('{%g,%g,%g}' % tuple(p) for p in m['rest'])))
for name, text in [(n, source(n)) for n in names] + [('SwingWay', WAYCODE), ('WorldTouch', TOUCH), ('CharacterLayers', LAYERS)]:
    parts.append('do local m = M.new("ModuleScript") m.Name = %r m.Parent = storage end sources[%r] = %s' % (name, name, quote(text)))
rest = D['frames'][-1]; PIECES = []
if o.houses:
    sys.path.insert(0, HERE); from green_parts import pieces; PIECES = pieces(GREEN)
    parts.append('env.PIECES = {%s}' % ','.join('{ c={%g,%g,%g}, s={%g,%g,%g}, k={%.3f,%.3f,%.3f}, t={%s} }' % (*c, *s, *k, ','.join('%.2f' % v for v in t.ravel()) if s[1] > 5 else '') for c, s, k, t, _ in PIECES))
parts += ['M.service("Players").LocalPlayer = M.new("Player") M.service("Players").LocalPlayer.CharacterAdded = M.signal()',
  'local fx = env.require(storage:FindFirstChild("StrikeFX")) math.randomseed(5)',
  'env.TOUCHES = env.require(storage:FindFirstChild("WorldTouch")).sent',
  'local OPT = { weapon="%s", quality=%d, clock=%d, school=%r, look=%r, kind=%r, wish=%r, mine=%r, cam=%r, houses=%s, turns={%s}, reduced=%s, tip=%g, base=%g, answers={%s}, foeTip=%g, foeBase=%g, swings={%s}, cams=%s, me=%s, foe=%s }' % (re.sub('(Chain|Heavy|Crit|Parry|Block|Break|Dodge)$', '', o.weapon), o.q, 23 if o.night else 12, o.school, o.look, o.kind, o.wish, o.mine, o.cam, 'true' if o.houses else 'false', ','.join('%.4f' % t for t in TURNS), 'env.require(storage:FindFirstChild("StrikeData")).Schools.Flash.Attribute' if o.reduced else 'nil', BLADE[1], BLADE[0], ','.join('[%d]={%s,%s}' % (f, json.dumps(e), 'true' if h else 'false') for f, e, h in D.get('answers', [])), FOEBLADE[1], FOEBLADE[0], ','.join(swings), lst(D['cams']), lst(D['frames']), lst(D['foe']['frames'])),
  'setfenv(assert(loadstring(%s, "=record")), env)(M, fx, OPT, env.require(storage:FindFirstChild("SwingWay")), setfenv(assert(loadstring(%s, "=frame")), env), env.require(storage:FindFirstChild("CharacterLayers")))' % (quote(read(HERE, 'record_duel.luau')), quote(read(HERE, 'frame.luau')))]
SCENE = tempfile.mkdtemp(); f = os.path.join(SCENE, 'r.luau'); open(f, 'w').write('\n'.join(parts))
r = subprocess.run([LUAU, f], capture_output=True, text=True); lines = [l for l in r.stdout.splitlines() if l.startswith('{"t"')]
if len(lines) < len(D['frames']): sys.exit(r.stdout[-1500:] + r.stderr[-2500:])
for l in r.stdout.splitlines():
    if l.startswith('FOE '): f, v = l[4:].split(' '); D['foe']['frames'][int(f) - 1][:105] = map(float, v.split(','))
if o.dump: json.dump({'lines': lines, 'D': D}, open(o.dump, 'w')); sys.exit()
if o.beside: # its own run, moved aside, seen by the same eye; the two are drawn as one
    w2, sx, sz = o.beside.split(','); other = os.path.join(SCENE, 'other.json')
    subprocess.check_call([sys.executable, os.path.abspath(__file__), o.school, o.out, '--weapon', w2, '--cam', o.cam, '--shift=%s,%s' % (sx, sz), '--dump', other] + (['--night'] if o.night else []))
    B = json.load(open(other)); E = B['D']; D['beside'] = {'weapon': E['weapon'], 'frames': E['frames'], 'foe': E['foe']}
    for i in range(min(len(lines), len(B['lines']))):
        x, y = json.loads(lines[i]), json.loads(B['lines'][i])
        for k in ('beams', 'bursts', 'stones', 'lights', 'meshes', 'ice', 'touch', 'air'): x[k] = x[k] + y[k]
        x['high'] += [dict(h, who=h['who'] + '2') for h in y['high']]; lines[i] = json.dumps(x)
TAKE = ''
if o.take: # the strike's own effect goes, the one who is hit is thrown
    import math; hit = [h[0] for h in D['hits'] if h[1] == 'heavy'][0] - 1; new = []
    FAR, UPW, LEAN, STOP, ACROSS = {'breach': (6.5, 1.0, -.55, .16, 0), 'wall': (3.2, 2.4, -.5, .2, 0), 'breaker': (3.2, .9, -.3, .17, 5.6)}[o.take]
    for i, l in enumerate(lines):
        x = json.loads(l); t = (i - hit) / 60; x.update(beams=[], bursts=[], stones=[], lights=[], touch=[], air=[], meshes=[], ice=[], cc=None); x['high'] = [h for h in x['high'] if 0 <= t < .05]
        if 0 <= t < .3: k = .16 * (1 - t / .3) ** 2; x['cam'] = [k * math.sin(t * 95), k * math.cos(t * 81)]
        new.append(json.dumps(x))
        if t >= 0:
            F = D['foe']['frames'][i]; H = D['foe']['frames'][hit]; k = 1 - math.exp(-t / STOP * 2.2); back = 1 - min(1, max(0, (t - .75) / .5)); back = back * back * (3 - 2 * back); a = LEAN * min(1, t / .07) * max(0, 1 - max(0, t - .12) / .5); c, s_ = math.cos(a / 2), math.sin(a / 2)
            py, pz = .3, F[2]; ca, sa = math.cos(-a), math.sin(-a); up = UPW * max(0, math.sin(min(1, t / .42) * math.pi)); go = FAR * k * back
            for j in range(15):
                p = F[j * 7:j * 7 + 7]; y, z = p[1] - py, p[2] - pz; w, X, Y, Z = p[3:7]; s1 = -s_
                F[j * 7:j * 7 + 7] = [p[0] + ACROSS * k * back, py + y * ca - z * sa + up, pz + y * sa + z * ca - go, c * w - s1 * X, c * X + s1 * w, c * Y - s1 * Z, c * Z + s1 * Y]
    lines = new; TAKE = '"take":"%s","hit":%g,' % (o.take, hit / 60)
if o.reach:
    import math
    F = [json.loads(l) for l in lines]; pick = lambda v, k: sorted(v)[min(len(v) - 1, int(len(v) * k))] if v else 0
    for n, h in enumerate(D['hits'], 1):
        i = h[0] - 1; me, foe = D['frames'][i], D['foe']['frames'][i]; m = foe[:3]; dx, dz = m[0] - me[0], m[2] - me[2]; g = math.hypot(dx, dz) or 1; ax, az = dx / g, dz / g
        def seat(p): return (p[0] - m[0]) * ax + (p[2] - m[2]) * az, (p[2] - m[2]) * ax - (p[0] - m[0]) * az, p[1]
        for a0, a1 in ((0, .12), (.12, .3), (.3, .6)):
            B, P = [], []
            for x in F:
                t = x['t'] - F[i]['t']
                if not 0 <= t <= a1: continue
                if t >= a0: B += [seat(b[k]) for b in x['beams'] for k in 'ab' if (b['al'] if isinstance(b['al'], (int, float)) else 0) < .9]
                for b in x['bursts']:
                    v = sum(b['speed']) / 2; d = b['drag']; T = b['life'][1] * .7; e = min(a1 - t, T)
                    if t + T < a0: continue
                    s = v * (1 - 2 ** (-d * e)) / (d * .693) if d else v * e; L = math.hypot(*b['d']) or 1
                    P += [seat([b['p'][k] + b['d'][k] / L * s + b['acc'][k] * e * e / 2 for k in range(3)])] * b['n']
            f = lambda V: '-' if not V else 'away %5.1f..%5.1f side %5.1f..%5.1f up %4.1f..%4.1f' % sum(((pick([p[k] for p in V], .05), pick([p[k] for p in V], .95)) for k in range(3)), ())
            print('%-7s hit %d %-5s %.2f-%.2fs | beams %s | drops %s' % (o.school, n, h[1], a0, a1, f(B), f(P)))
    sys.exit()
if o.stats:
    F = [json.loads(l) for l in lines]; alive = []
    for x in F:
        n = sum(b['n'] for y in F for b in y['bursts'] if y['t'] <= x['t'] < y['t'] + b['life'][1]); alive.append(n)
    print('q%d most beams %d, particles alive %d, stones %d, lights %d; %s (stand-in, not Roblox)' % (o.q, max(len(x['beams']) for x in F), max(alive), max(len(x['stones']) for x in F), max(len(x['lights']) for x in F), r.stdout.splitlines()[-1])); 
    if not o.t and not o.movie: sys.exit()
for x in os.listdir(shared):
    if x.endswith('.js') or x == 'node_modules': os.symlink(os.path.join(shared, x), os.path.join(SCENE, x))
for x in ('game.js', 'stage.js', 'stage.html', 'shot.js'):
    p = os.path.join(SCENE, x)
    if os.path.lexists(p): os.remove(p)
shutil.copy(os.path.join(RB, 'tools', 'strikepreview', 'scene3d', 'game.js'), SCENE)
for x in ('stage.js', 'stage.html', 'sea_takes.js'): shutil.copy(os.path.join(HERE, x), SCENE)
for x in ('green_p.bin', 'green_c.bin'): shutil.copy(os.path.join(GREEN, x), SCENE)
os.makedirs(os.path.join(SCENE, 'tex'))
for d in (outs, os.path.join(outs, 'schools'), os.path.join(outs, 'combo'), os.path.join(outs, 'heavy')):
    if os.path.isdir(d):
        for x in os.listdir(d):
            if x.endswith('.png'): shutil.copy(os.path.join(d, x), os.path.join(SCENE, 'tex'))
json.dump(skins, open(os.path.join(SCENE, 'splashes.json'), 'w')); json.dump([{'c': [float(v) for v in c], 't': t.tolist()} for c, _, _, _, t in PIECES], open(os.path.join(SCENE, 'pieces.json'), 'w'))
D['models'] = W; json.dump(D, open(os.path.join(SCENE, 'duel.json'), 'w'))
ids = {'rbxassetid://' + i: n for i, n in re.findall(r'(\d{9,}), -- \[([\w.]+)', source('StrikeData'))}
open(os.path.join(SCENE, 'g_duel.json'), 'w').write('{"fps":60,' + TAKE + '"stick":null,"tex":%s,"frames":[%s]}' % (json.dumps(ids), ',\n'.join(lines)))
os.makedirs(o.out, exist_ok=True); name = '%s_%s_q%d_%s%s' % (o.school, o.look, o.q, 'night' if o.night else 'day', o.cam and '_' + o.cam)
n = len(lines); ts = [i / 60 for i in range(max(0, int(o.t0 * 60)), min(n, int(o.t1 * 60)), o.step)] if o.movie else [float(v) for v in o.t.split(',')]
subprocess.check_call(['node', os.path.join(HERE, 'shot_stage.js'), SCENE, '1' if o.night else '0', o.cam, os.path.join(o.out, name), 'movie' if o.movie else 'stills', ','.join('%.4f' % t for t in ts)])
shutil.copy(os.path.join(SCENE,'g_duel.json'),'/tmp/g_last.json') if os.environ.get('KEEPG') else None; shutil.rmtree(SCENE)
