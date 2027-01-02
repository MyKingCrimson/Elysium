"""Runs the ship's interface without Studio: the real client on stand-ins, buttons pressed, each scene written as a picture.
Usage: python3 roblox/ships/ui-lab/run.py <script.luau> <out folder> [--ship picture.png] [--bg picture.jpg]"""
import os, subprocess, sys, json, tempfile, base64
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(HERE); SRC = os.path.join(SHIPS, '..', 'src', 'shared')
def read(p): return open(p, encoding='utf-8').read()
script, out = sys.argv[1], sys.argv[2]
opt = dict(zip(sys.argv[3::2], sys.argv[4::2]))
MODS = {'ObjectPool': SRC + '/ObjectPool.lua', 'ElysiumTheme': SRC + '/ElysiumTheme.lua', 'ElysiumUI': SRC + '/ElysiumUI.lua', 'WeaponAnims': SRC + '/WeaponAnims.lua', 'CharacterLayers': SRC + '/CharacterLayers.lua'}
for n in ('ShipConfig', 'ShipBody', 'CompanyData', 'Company', 'ShipItems', 'CompanyClient', 'ShipSim', 'ShipGunnery', 'ShipDamage', 'ShipWhirl', 'ShipDeck', 'ShipPredict', 'ShipCamera', 'ShipFire', 'ThrownSheet', 'WashWindow', 'BowWave', 'DeckWash', 'WaveShapes', 'HullWater', 'WaterPictures', 'ShipWash', 'ShipSkirt', 'ShipSpray', 'ShipLine', 'SailorData', 'ShipFigures', 'SailorPose', 'CrewWatch', 'ShipRopes', 'ShipCrew', 'ShipHands', 'ShipView', 'Muster', 'ShipGuard', 'ShipLoad', 'ShipControls', 'ShipFleet', 'ShipStation', 'ShipFooting', 'ShipHelm', 'ShipHud', 'ShipEvents', 'ShipClient', 'MusterClient'):
    p = os.path.join(SHIPS, n + '.lua')
    if os.path.exists(p): MODS[n] = p
parts = [read(HERE + '/roblox_stub.luau').replace('function require(module)\n', 'function require(module)\n\tif type(module) == "string" then module = game:GetService("ReplicatedStorage"):FindFirstChild(module:match("[%w_]+$")) end\n')]
parts.append('''CLOCK, BOUND = 1000, {} rawset(workspace, "GetServerTimeNow", function() return CLOCK end) rawset(workspace, "BulkMoveTo", function(_, p, f) -- as strict as the engine
	assert(#p == #f, ("BulkMoveTo: %d parts, %d places"):format(#p, #f))
	for i = 1, #p do
		assert(typeof(p[i]) == "Instance" and p[i]:IsA("BasePart"), ("Can only call BulkMoveTo on BaseParts, partList[%d] is a %s"):format(i, typeof(p[i]) == "Instance" and p[i].ClassName or typeof(p[i])))
		assert(typeof(f[i]) == "CFrame", ("BulkMoveTo: cframeList[%d] is a %s"):format(i, typeof(f[i])))
		local at = f[i].Position assert(at.X == at.X and at.Y == at.Y and at.Z == at.Z, "BulkMoveTo: a place is not a number")
	end
	for i, x in p do x.CFrame = f[i] end
end)''')
parts.append('do local r = game:GetService("RunService") rawset(r, "BindToRenderStep", function(_, n, _, fn) BOUND[n] = fn end) rawset(r, "UnbindFromRenderStep", function(_, n) BOUND[n] = nil end) local ps = game:GetService("Players") rawset(ps, "GetPlayerByUserId", function(_, id) local p = ps.LocalPlayer return p and p.UserId == id and p or nil end) local u = game:GetService("UserInputService") rawset(u, "GetMouseDelta", function() return Vector2.zero end) rawset(u, "GetGamepadState", function() return {} end) end')
parts.append('MODS.Sea = function() return { height = function(x, z, t) return 3 * math.sin(x / 60 + t) end, bed = function() return -200 end, depth = function() return 200 end, current = function() return 0, 0 end } end')
parts.append('MODS.SeaConfig = function() return {} end')
def wrap(src): return '(function()\n' + src + '\nend)'
for n, p in MODS.items():
    parts.append('MODS[%r] = %s' % (n, wrap(read(p).replace('--!strict', ''))))
parts.append('MODS.ItemData = function() local I = { Bar_Iron = { name = "Iron Bar" }, Bar_Lead = { name = "Lead Bar" }, Bar_Copper = { name = "Copper Bar" }, Bar_Silver = { name = "Silver Bar" } } for id, d in require("./ShipItems").Items do I[id] = d end if FITTINGS then for id, d in FITTINGS.Items do I[id] = d end end return { Items = I } end')
fit = subprocess.run(['git', 'show', 'origin/claude/project-thread-rzv7o9:roblox/leviathans/LeviathanItems.lua'], cwd=SHIPS, capture_output=True, text=True)
if fit.returncode == 0: parts.append('FITTINGS = ' + wrap(fit.stdout) + '()')
parts.append('DUMP = ' + wrap(read(HERE + '/dump.luau')) + '()')
parts.append('LAB = ' + wrap(read(HERE + '/scenes.luau')) + '()')
parts.append(read(script))
parts.append('for _, s in ipairs(LAB.SHOTS) do print("@@SHOT " .. s[1]) print(s[2]) end')
os.makedirs(out, exist_ok=True)
tmp = os.path.join(tempfile.mkdtemp(), 'all.luau'); open(tmp, 'w').write('\n'.join(parts))
r = subprocess.run(['luau', tmp], capture_output=True, text=True)
if r.returncode or '@@SHOT' not in r.stdout:
    print(r.stdout[-3000:], r.stderr[-3000:], tmp); sys.exit(1)
head, *shots = r.stdout.split('@@SHOT '); print(head.strip())
FONTS = '/mnt/project-files/design-system/Elysium Game/fonts/'
def face(fam, f, w='400', s='normal'):
    d = base64.b64encode(open(FONTS + f, 'rb').read()).decode()
    return "@font-face{font-family:%s;font-weight:%s;font-style:%s;src:url(data:font/woff2;base64,%s)}" % (fam, w, s, d)
def data(p): return 'data:image/%s;base64,%s' % ('jpeg' if p.endswith('jpg') else 'png', base64.b64encode(open(p, 'rb').read()).decode())
css = face('Cinzel', 'Cinzel-Variable.woff2', '400 900') + face('Gelasio', 'Gelasio-Regular.woff2') + face('Gelasio', 'Gelasio-Italic.woff2', '400', 'italic') + face('Gelasio', 'Gelasio-SemiBold.woff2', '600') + face("'IM Fell English'", 'IMFellEnglish-Regular.woff2') + face("'IM Fell English'", 'IMFellEnglish-Italic.woff2', '400', 'italic')
css += '*{box-sizing:border-box}body{margin:0;width:1920px;height:1080px;overflow:hidden;background:#2b3236 center/cover;position:relative}.gui{position:absolute;inset:0}.t span{display:block;flex:0 1 auto}.view,.icon{position:absolute;inset:0;background:center/contain no-repeat}'
if '--clear' in opt: css += 'body{background:none}' # --clear 1: see-through pictures, to lay over a film
if '--bg' in opt: css += 'body{background-image:url(%s)}' % data(opt['--bg'])
if '--ship' in opt: css += '.view{background-image:url(%s)}' % data(opt['--ship'])
js = r'''{const S={charm:'<path d="M20 6 L30 16 L26 33 L14 33 L10 16Z"/>',roll:'<rect x="8" y="14" width="24" height="12" rx="6"/><circle cx="26" cy="20" r="3" fill="#0004"/>',flask:'<path d="M17 6h6v9l7 15q0 4-4 4H14q-4 0-4-4l7-15z"/>',loaf:'<ellipse cx="20" cy="22" rx="13" ry="8"/>',coin:'<circle cx="20" cy="20" r="11"/>',bag:'<path d="M14 12h12l6 20H8z"/>'};
document.querySelectorAll('.icon').forEach(e=>{e.innerHTML='<svg viewBox="0 0 40 40" width="100%" height="100%" fill="'+e.dataset.color+'">'+(S[e.dataset.icon]||S.charm)+'</svg>'})}'''
json.dump([(s.split('\n', 1)[0].strip(), '<!doctype html><meta charset=utf8><style>' + css + '</style>' + s.split('\n', 1)[1] + '<script>' + js + '</script>') for s in shots], open(tmp + '.json', 'w'))
shoot = r'''const {chromium}=require('playwright');const fs=require('fs');(async()=>{const l=JSON.parse(fs.readFileSync(process.argv[2]));const b=await chromium.launch();const p=await b.newPage({viewport:{width:1920,height:1080}});
for(const [n,h] of l){await p.setContent(h);await p.evaluate(()=>document.fonts.ready);
const bad=await p.evaluate(()=>{const r=[];document.querySelectorAll('.t').forEach(t=>{const s=t.firstChild,b=t.getBoundingClientRect(),c=s.getBoundingClientRect();if(!b.width&&!c.width)return;if((c.width>b.width+1.5&&t.dataset.trunc=='false')||c.height>b.height+3)r.push(s.textContent.slice(0,60)+' '+Math.round(c.width)+'x'+Math.round(c.height)+' in '+Math.round(b.width)+'x'+Math.round(b.height))});return r});
for(const x of bad)console.log(n+': does not fit: '+x);await p.screenshot({path:process.argv[3]+'/'+n+'.png',omitBackground:true})}await b.close()})()'''
open(tmp + '.js', 'w').write(shoot)
print(subprocess.run(['node', tmp + '.js', tmp + '.json', out], capture_output=True, text=True))
