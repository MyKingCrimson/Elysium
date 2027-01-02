"""The look: fuller, flowers back, lawns only where people live. look.py DIR (on top of flash.py's result)"""
import sys,pickle
D=sys.argv[1]
def load(n): return open(f'{D}/{n}.lua').read()
def sw(t,a,b):
    assert t.count(a)==1,(t.count(a),a[:90]); return t.replace(a,b)
m=load('GrassMeadow')
kept=pickle.load(open('/tmp/q/kept.pkl','rb'))
tab='\n'.join('\t["%s"] = { x = %d, z = %d, n = %d, runs = "%s" },'%(n,x0,z0,nz,s) for n,x0,z0,nx,nz,s in kept)
m=sw(m,'''Meadow.PLACES = PLACES
''','''Meadow.PLACES = PLACES
-- Where grass is really kept short: cells of 16 studs beside houses and walls, read from the map itself by
-- tools/grass/offline/bake_kept.py (run it again when a town is rebuilt). Until Jan 2 the whole box round a town was lawn, with the
-- fields outside its walls. x, z = the corner, n = cells along z, runs = lengths of wild, kept, wild, ... cells.
local KEPT = {
'''+tab+'''
}
for name, a in KEPT do
	local at, on = 0, false
	a.cells = {}
	for run in string.gmatch(a.runs, "%d+") do
		local len = tonumber(run)
		if on then
			for i = at, at + len - 1 do a.cells[i] = true end
		end
		at, on = at + len, not on
	end
	a.last = at // a.n - 1
end
for _, p in PLACES do p.map = KEPT[p.name] end
-- 0 open country .. 1 beside houses, with a soft ragged edge
local function keptAt(a, x, z)
	local u, v = (x - a.x) / 16 - 0.5 + 0.9 * noise(x / 21, z / 21, 5.5), (z - a.z) / 16 - 0.5 + 0.9 * noise(x / 21, z / 21, 8.5)
	local i, j = floor(u), floor(v)
	if i < 0 or j < 0 or i >= a.last or j >= a.n - 1 then return 0 end
	local fu, fv, c, k = u - i, v - j, a.cells, i * a.n + j
	local low = (if c[k] then 1 - fv else 0) + (if c[k + 1] then fv else 0)
	local high = (if c[k + a.n] then 1 - fv else 0) + (if c[k + a.n + 1] then fv else 0)
	local s = clamp((low + (high - low) * fu - 0.25) / 0.5, 0, 1)
	return s * s * (3 - 2 * s)
end
''')
m=sw(m,'''		if p.hx then
			-- a walled place''','''		if p.map then
			k = keptAt(p.map, x, z)
		elseif p.hx then
			-- a walled place''')
# heights of the mix
m=sw(m,'''	local h = 0.62 + 0.55 * ss(0.4, 0.8, t) + 0.8 * group * (1 - 0.8 * bare)''','''	local h = 0.74 + 0.78 * t + 0.5 * group * (1 - 0.5 * bare)''')
m=sw(m,'h += (0.56 - h) * kept','h += (0.95 - h) * kept -- a lawn hides its ground and still moves')
m=sw(m,'math.max(1 + mixed.rough * tuft * (1 - 0.6 * kept), 0.45) * (1 - 0.4 * bare) * (1 - 0.35 * moss)','math.max(1 + 0.6 * mixed.rough * tuft * (1 - 0.6 * kept), 0.7) * (1 - 0.12 * bare - 0.25 * worn * bare) * (1 - 0.06 * moss)')
m=sw(m,'spot.slim = 1 - 0.52 * bare','spot.slim = 1 - (0.1 + 0.5 * worn) * bare')
m=sw(m,'spot.density *= 1 - (0.6 + 0.35 * worn) * bare','spot.density *= 1 - (0.08 + 0.82 * worn) * bare')
m=sw(m,'local kd = clamp(straw * 0.72 + 0.16 * tuft * straw, 0, 0.9)','local kd = clamp(0.6 * ss(0.5, 1, straw) + 0.14 * tuft * straw, 0, 0.78) -- fresh green leads, straw stands in patches')
m=sw(m,'local ke = 0.88 * bare','local ke = (0.45 + 0.43 * worn) * bare')
m=sw(m,'if spot.lawn then spot.height *= 0.7 end','if spot.lawn then spot.height *= 0.85 end')
m=sw(m,'spot.height *= 0.42 + 0.58 * ss(0.25, 0.8, way)','spot.height *= 0.55 + 0.45 * ss(0.2, 0.7, way)')
m=sw(m,'if kind == "path" then worn = k end','worn = if kind == "path" then k else 0.65 * k')
m=sw(m,'LOOK = { Hue = 0.2, Saturation = 0.06, Most = 0.48, Value = 0.82, Mix = 0.6,','LOOK = { Hue = 0.235, Saturation = 0.1, Most = 0.5, Value = 0.88, Mix = 0.6,')
open(f'{D}/GrassMeadow.lua','w').write(m)
s=load('GrassSystem')
for a,b in (('Near = 22, Tries = 60,','Near = 22, Tries = 84,'),('Near = 30, Tries = 90,','Near = 30, Tries = 127,'),('Near = 40, Tries = 120,','Near = 40, Tries = 168,'),('High = { Near = 48, Tries = 148,','High = { Near = 48, Tries = 210,')): s=sw(s,a,b)
s=sw(s,'Cover.LEAN = { Near = 48, Tries = 148,','Cover.LEAN = { Near = 48, Tries = 210,')
s=sw(s,'''	{ upTo = 0.8, keep = 0.7, height = 1, tint = 0 },
	{ upTo = 9, keep = 0.45, height = 1, tint = 0, noFlowers = true },''','''	{ upTo = 0.8, keep = 0.5, height = 1, tint = 0 }, -- as many as ever; the richer ground is the inner half
	{ upTo = 9, keep = 0.32, height = 1, tint = 0 },''')
s=sw(s,'''		local pos, solid, _, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		data.missing = data.missing or not solid
		if pos then
			local s = Look.spot(x, pos.Y, z, gkind)''','''		local pos, solid, soil, gkind = groundAt(x, z, topY)
		data.anyGround = data.anyGround or solid
		data.missing = data.missing or not solid
		if pos then
			local s = Look.spot(x, pos.Y, z, gkind)
			local lawn = s.lawn''')
s=sw(s,'''-- a mown lawn is only its low, even cover, and so is the ground between thin drifts''','''-- between thin drifts there is only the low, even cover; a lawn has somewhat fewer tufts, short ones''')
s=sw(s,'if grown and share == 1 and not s.lawn then\n				local c = Look.lit(s.color)','if grown and share == 1 and not (lawn and pick > 0.88) then\n				local c = if lawn then Look.lawnColor(s.color, soil) else Look.lit(s.color)')
s=sw(s,'local h = 1.75 * s.height * (0.8 + 0.4 * tall)\n				local flower','local h = (if lawn then 1.7 else 1.75) * s.height * (0.8 + 0.4 * tall)\n				local flower')
s=sw(s,'''						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], warm)])
					end
				end
				add(''','''						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], warm)])
					elseif not f and flowerRoll < CFG.FlowerChance * 1.7 * Cover.patch(x, z) then
						-- the plain meadow's own five; forgotten from Dec 24 to Jan 2
						flower = TONED_FLOWERS[Cover.flowerKind(x, z, #TONED_FLOWERS, warm)]
					end
				end
				add(''')
s=sw(s,'''	local x0, z0 = data.cx * size, data.cz * size
	local windYaw = Look.windYaw()''','''	local x0, z0 = data.cx * size, data.cz * size
	local windYaw = Look.windYaw()
	tonedColours()''')
s=sw(s,'''			Cover.heads[kind].sizes[i] = look.Size * k
			Cover.heads[kind].seats[i] = CFrame.new(0, CFG.FlowerRise, 0)''','''			if kind == "Corn" or kind == "Cup" then k *= 0.67 end -- the two widest heads
			Cover.heads[kind].sizes[i] = look.Size * k
			Cover.heads[kind].seats[i] = CFrame.new(0, CFG.FlowerRise[i], 0)''')
s=sw(s,'FlowerPatch = { Size = 13, From = 0.13, To = 0.26, Gain = 5,','FlowerPatch = { Size = 17, From = 0.17, To = 0.33, Gain = 6.5,')
s=sw(s,'FlowerScales = { 0.68, 0.78, 0.87, 0.95 }','FlowerScales = { 0.4, 0.48, 0.58, 0.72 }')
s=sw(s,"FlowerTilt = 24,","FlowerTilt = 15,")
s=sw(s,"FlowerRise = 0.1, -- studs a drawn head stands above its blade's tip","FlowerRise = { -0.75, -0.25, -0.5, -0.05 }, -- studs a drawn head stands above its blade's tip, per size: some half hidden, no bare stems")
open(f'{D}/GrassSystem.lua','w').write(s)
# the near shapes of Jan 2: their sizes, in the table the game has now
import re
LIVE='/tmp/h/pt1b/ReplicatedStorage.GrassMeadowMeshes.lua'; REPO='/home/user/Elysium/roblox/src/shared/GrassMeadowMeshes.lua'
sys.path.insert(0,'/home/user/Elysium/roblox/tools/grass')
NAMES=["Clump1","Clump2","Clump3","Sward1","Sward2","Stand1","Stand2","Lawn1","Lawn2","Tuft1","Tuft2"]+[k+f for k in("Dock","Bracken","Bramble","Mullein","Poppy") for f in("","Far")]
rl=lambda p:open(p,newline='').read().replace('\r\n','\n').split('\n')
new={x.split(' = ')[0]:x for x in rl(REPO)}
open(f'{D}/GrassMeadowMeshes.lua','w').write('\n'.join(new[x.split(' = ')[0]] if x.strip().split(' = ')[0] in NAMES else x for x in rl(LIVE)))
s=load('GrassSystem')
s=sw(s,'(2.3 + 0.7 * wide) * s.slim','(2.3 + 0.7 * wide) * s.slim * Cover.clumpWide')
s=sw(s,'Cover.moving, Cover.still = {}, false','Cover.moving, Cover.still = {}, false\nCover.clumpWide = math.clamp(require(ReplicatedStorage:WaitForChild("GrassMeadowMeshes")).Clump1.W / 2.9, 1, 1.35) -- the finer tufts of Jan 2 arch further over')
open(f'{D}/GrassSystem.lua','w').write(s)
s=load('GrassSystem'); s=sw(s,'Cover.quick = 0.3, 1400, 1 --','Cover.quick = 0.3, 1150, 1 --'); open(f'{D}/GrassSystem.lua','w').write(s)
