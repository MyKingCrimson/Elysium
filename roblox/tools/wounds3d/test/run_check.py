"""Runs the game's SpellFX + WoundPieces in the Luau CLI (path in LUAU). python3 run_check.py [--dump frames.js | --limb frames.js | --creature frames.js | --dressed frames.js dressed.luau]
--dump draws wounds sewn (heal.html), --limb a broken arm and leg mending (limb.html), --creature claws and teeth, dry and wet (creature.html), --dressed the real armour sets that surface/dress.py wrote. BETTER=1 plays that sheets 9 and 10 are uploaded.
SHARED=<folder> tests another copy of src/shared."""
import os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__))
SHARED = os.environ.get('SHARED') or os.path.abspath(os.path.join(HERE, '..', '..', '..', 'src', 'shared'))
read = lambda p: open(p, encoding='utf-8').read()
def module(name, src=None):
    src = (src or read(os.path.join(SHARED, name + '.lua'))).replace('--!strict', '')
    src = re.sub(r'\(?require(?: :: any\))?\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r'\1', src)
    return 'local %s = (function()\n%s\nend)()\n' % (name, re.sub(r'^export type', 'type', src, flags=re.M))
colours = dict(re.findall(r'^\t\t?(\w+) = hex\("#(\w{6})"\)', read(os.path.join(SHARED, 'ElysiumTheme.lua')).split('\n}\n')[0], flags=re.M))
theme = 'local ElysiumTheme = { Color = {' + ', '.join('%s = Color3.fromRGB(%d, %d, %d)' % (k, int(v[:2], 16), int(v[2:4], 16), int(v[4:], 16)) for k, v in colours.items()) + '} }\n'
fx = read(os.path.join(SHARED, 'SpellFX.lua'))
fx = fx.replace('local ok, alive = pcall(effect.update, now)', 'local ok, alive = true, effect.update(now)') # an error must show here
fx = re.sub(r'local function level\(\): number.*?\nend\n', 'local function level(): number return quality end\n', fx, flags=re.S)
fx = fx.replace('RaycastParams.new()', '{}').replace('SigilFX.Sigil', 'any').replace('ArmourSurface.Surface', 'any').replace('WoundPieces.Wound', 'any').replace('LimbMend.Limb', 'any')
fx = fx.replace('\nreturn Fx\n', '\nstrandsLand = function(char, after) landing[char] = os.clock() + after landed[char] = "Mend" end\nreturn Fx\n')
assert 'strandsLand = ' in fx
sigil = 'local SigilFX = { ready = function() return true end, landTime = function() return 0.3 end, pooled = function() return 0 end, woundTint = function() return Color3.new(1, 1, 1), true end,\n\tthreadColours = function() return ElysiumTheme.Color.CastGold, ElysiumTheme.Color.Verdigris end }\n'
# a body with a waist: its surface dips inside the torso's box, deepest in the middle of the part (what RaceBodies.sunk reports)
waist = 'local WAIST = false\nlocal RaceBodies = { sunk = function(part, face, x, y) return if WAIST and part.Name == "UpperTorso" then 0.15 * (1 - math.min(1, math.abs(y) * 2)) else 0 end }\n'
injury = read(os.path.join(SHARED, 'InjuryFX.lua')).replace('\nreturn Injury\n', '\nInjury._track, Injury._untrack = track, untrack\nfunction Injury._held(c, r) return bodies[c].held[r] end\nreturn Injury\n')
injury = re.sub(r'local function quality\(\): number.*?\nend\n', 'local function quality(): number return 3 end\n', injury, flags=re.S)
dump = sys.argv[2] if len(sys.argv) > 2 else None
limb = 'local LimbData = { Regions = { "Head", "Eyes", "Torso", "Core", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }, condition = function(hp, broken) return { id = if broken or hp <= 0 then "broken" elseif hp >= 76 then "healthy" elseif hp >= 41 then "bruised" else "wounded" } end, Side = { LeftArm = -1, RightArm = 1, LeftLeg = -1, RightLeg = 1 }, Parts = {' + re.search(r'^L\.Parts = \{(.*?)^\}', read(os.path.join(SHARED, 'LimbData.lua')), flags=re.S | re.M).group(1) + '} }\n'
code = read(os.path.join(HERE, 'stubs.luau')) + 'local quality = 3\nlocal strandsLand\nlocal DUMP = %s\n' % ('"%s"' % {'--limb': 'limb', '--creature': 'creature', '--dressed': 'dressed'}.get(sys.argv[1], 'wounds') if dump else 'nil') + theme + limb + 'local moved = {}\nlocal CharacterLayers = { move = function(_, owner, add) moved[owner] = add end, get = function() return {} end }\n' + sigil + waist \
    + 'local BETTER = %s\n' % ('true' if os.environ.get('BETTER') else 'false') + (read(sys.argv[3]) if dump and sys.argv[1] == '--dressed' else 'local DRESSED = {}\n') + ''.join(module(n) for n in ('ObjectPool', 'BuildQueue', 'SpellData', 'ArmourSurfaceData', 'ArmourSurfaceData1', 'ArmourSurfaceData2', 'ArmourSurfaceData3', 'ArmourPaintData', 'ArmourSurface', 'WoundPieceData', 'WoundPieces', 'MendBody', 'MendPieceData', 'LimbMend') if os.path.exists(os.path.join(SHARED, n + '.lua'))) + module('SpellFX', fx) + module('InjuryFX', injury) + read(os.path.join(HERE, 'check_pieces.luau'))
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(code)
out = subprocess.run([os.environ.get('LUAU') or ('/tmp/luau/luau' if os.path.exists('/tmp/luau/luau') else 'luau'), f.name], capture_output=True, text=True)
if dump:
    scenes = []
    for line in out.stdout.splitlines():
        if line[:1] == '#': scenes.append([line[1:], []])
        elif line[:1] == '@': scenes[-1][1].append(line[1:])
        else: print(line)
    open(dump, 'w').write('window.SCENES=[' + ',\n'.join('{"head":%s,"frames":[%s]}' % (h, ',\n'.join(f)) for h, f in scenes) + '];')
else: print(out.stdout[-6000:])
print(out.stderr[-2500:]); print(f.name)
sys.exit(0 if out.returncode == 0 and (dump or ' 0 failures' in out.stdout) else 1)
