import sys,os; sys.path.insert(0,'/tmp/fix')
from gen import make
PT='/tmp/pt1/'; SPS='StarterPlayer.StarterPlayerScripts.'
items=[]
def ed(n,*ab):
    o=s=open(PT+n+'.lua').read()
    for a,b in ab:
        assert s.count(a)==1,(n,s.count(a),a[:90]); s=s.replace(a,b)
    items.append((n,o,s)); open('/tmp/fix/new/'+n+'.lua','w').write(s)
OPT=('--!native\n','--!native\n--!optimize 2\n')
R='ReplicatedStorage.'
ed(R+'Sea',OPT,
('''	shore: number, outX: number, outZ: number, bed: number,
}''','''	shore: number, outX: number, outZ: number, bed: number,
	waves: { number }?, coast: { number }?, grain: { number }?, -- what never changes at this spot, worked out once by the drawn surface
}'''),
('''local function use(place: Place, x: number, z: number, t: number)
''','''local roughAt, roughNow = -1, 1
local function use(place: Place, x: number, z: number, t: number)
'''),
('''	pRough = Sea.rough(t)
''','''	if t ~= roughAt then -- the same for every corner of one moment
		roughAt, roughNow = t, Sea.rough(t)
	end
	pRough = roughNow
'''),
('''	roughFrom, roughTo, roughT0, roughT1 = from, to, t0, max(t1, t0 + 0.01)
end''','''	roughFrom, roughTo, roughT0, roughT1 = from, to, t0, max(t1, t0 + 0.01)
	roughAt = -1
end'''),
('''-- Past this many studs from the shore even the wave's long back is flat.
''','''-- The same for a corner of the drawn grid, which stands still: the region's share, the fading at the shore and the place in every wave are
-- kept as seven numbers per wave (height, phase, turn, fold, sideways x, z, region's share); only the moment changes.
local function wavesAt(place: Place, x: number, z: number, minL: number): { number }
	local list = { minL }
	local out = pShore - Shore.FadeFrom
	for i = 1, COUNT do
		local share = place.weights[i]
		if share > 0.0015 and out > 0 then
			local p = packed[i]
			for j = 1, p.n do
				if p.L[j] >= minL then
					local f = out * p.fade[j]
					local dx, dz, n = p.dx[j], p.dz[j], #list
					list[n + 1] = p.A[j] * share * (if f >= 1 then 1 else f * f * (3 - 2 * f))
					list[n + 2] = p.k[j] * (dx * x + dz * z) + p.ph[j]
					list[n + 3] = p.w[j]
					list[n + 4] = p.Q[j] * p.k[j]
					list[n + 5], list[n + 6], list[n + 7] = p.Q[j] * dx, p.Q[j] * dz, share
				end
			end
		end
	end
	place.waves = list
	return list
end
local function swellAt(place: Place, x: number, z: number, minL: number): (number, number, number, number)
	if pShore <= Shore.FadeFrom or pDepth <= 0 then
		return 0, 0, 0, 0
	end
	local list = place.waves
	if not list or list[1] ~= minL then
		list = wavesAt(place, x, z, minL)
	end
	local waves = list :: { number }
	local y, ox, oz, fold = 0, 0, 0, 0
	local lim, scale, now = pDepth * Shore.BedShare, pRough * pHush, pT
	for j = 2, #waves, 7 do
		if waves[j + 6] * scale <= 0.004 then
			continue
		end
		local a = min(waves[j] * scale, lim)
		local th = waves[j + 1] - waves[j + 2] * now
		local c, q = a * cos(th), a * sin(th)
		y += c
		fold += waves[j + 3] * c
		ox -= q * waves[j + 4]
		oz -= q * waves[j + 5]
	end
	return y, ox, oz, fold
end

-- Past this many studs from the shore even the wave's long back is flat.
'''),
('''local function greatAt(x: number, z: number): (number, number)
	local tau = (pT + Great.Stagger * (sin(x * 0.00061 + 1.3) + cos(z * 0.00053 + x * 0.00017))) % Great.Period
''','''local function stagger(x: number, z: number): number
	return Great.Stagger * (sin(x * 0.00061 + 1.3) + cos(z * 0.00053 + x * 0.00017))
end
local function greatAt(late: number): (number, number)
	local tau = (pT + late) % Great.Period
'''),
('''local function shoreWaves(x: number, z: number): (number, number, number)
	local D = pShore
''','''-- What the coast is at one spot, whatever the hour: share of the breakers, bend of their line, their phase, the great wave's delay, unevenness and reach.
local function coastAt(x: number, z: number, into: { number }): { number }
	local D = pShore
	local along = 1.1 * sin(x * 0.0043 + z * 0.0021) + 0.9 * sin(z * 0.0051 - x * 0.0016)
	local e = max(D, 0)
	into[1] = 1 - smooth((D - Shore.BreakerFrom) / (Shore.BreakerTo - Shore.BreakerFrom))
	into[2] = along
	into[3] = TAU * (e / Shore.BreakerL + 0.35 * log(1 + e / 60)) + along
	into[4] = stagger(x, z)
	into[5] = 0.86 + 0.14 * sin(x * 0.0031 - z * 0.0027)
	into[6] = 1 - smooth(D / Great.DrawReach)
	return into
end
local passing: { number } = table.create(6, 0)
local function shoreWaves(x: number, z: number, place: Place?): (number, number, number)
	local D = pShore
'''),
('''	local d = max(pDepth, 0)
	local rough = 0.7 + 0.3 * pRough
''','''	local coast = passing
	if place then
		coast = place.coast or coastAt(x, z, table.create(6, 0))
		place.coast = coast
	else
		coastAt(x, z, passing)
	end
	local d = max(pDepth, 0)
	local rough = 0.7 + 0.3 * pRough
'''),
('''	local far = 1 - smooth((D - Shore.BreakerFrom) / (Shore.BreakerTo - Shore.BreakerFrom))
	if far > 0 then
		local along = 1.1 * sin(x * 0.0043 + z * 0.0021) + 0.9 * sin(z * 0.0051 - x * 0.0016)
		local e = max(D, 0)
		local ph = TAU * (e / Shore.BreakerL + 0.35 * log(1 + e / 60)) + WB * pT + along
''','''	local far = coast[1]
	if far > 0 then
		local along = coast[2]
		local ph = coast[3] + WB * pT
'''),
('''	if pGreat > 0.01 then
		local at, tau = greatAt(x, z)''','''	if pGreat > 0.01 then
		local at, tau = greatAt(coast[4])'''),
('		local reach = 1 - smooth(D / Great.DrawReach)\n','		local reach = coast[6]\n'),
('pHush * (0.86 + 0.14 * sin(x * 0.0031 - z * 0.0027))','pHush * coast[5]'),
('''	pT = t % WRAP
	local _, tau = greatAt(x, z)
	local share =''','''	pT = t % WRAP
	local _, tau = greatAt(stagger(x, z))
	local share ='''),
('''	local _, tau = greatAt(x, z)
	return smooth((tau''','''	local coast = place.coast
	local _, tau = greatAt(if coast then coast[4] else stagger(x, z))
	return smooth((tau'''),
('''	local y, ox, oz, fold = swell(x, z, minL)
	local s, foam, lift = shoreWaves(x, z)
''','''	local y, ox, oz, fold = swellAt(place, x, z, minL)
	local s, foam, lift = shoreWaves(x, z, place)
'''),
)
ed(R+'SeaSurface',OPT,
('''local WAKE = Config.Wake
local function wakeAt(''','''local WAKE = Config.Wake
-- Only the ships whose white water can touch the grid; nil when there are none.
local function wakesNear(ships: { any }?, cx: number, cz: number, half: number): { any }?
	local near = nil
	for _, ship in ships or {} do
		local reach = ship.length + ship.speed * WAKE.Seconds + half * 1.42
		if (ship.x - cx) ^ 2 + (ship.z - cz) ^ 2 < reach * reach then
			near = near or {}
			table.insert(near :: { any }, ship)
		end
	end
	return near
end
local function wakeAt('''),
('''local SUNLESS = Field.Index.sunless
''','''local SUNLESS = Field.Index.sunless
local SHELF = Config.Light.Shelf
-- The grain of the brush at one spot: the stray border of the three steps, the torn edge, and (when first needed) the lines of old foam.
local function grainOf(place: any, x: number, z: number): { number }
	local grain = { math.noise(x / 40, z / 17, 3.7) + 0.2 * math.noise(x / 15, z / 9, 8.2), 0.72 + 0.6 * math.noise(x / 17, z / 17, 6.6) }
	place.grain = grain
	return grain
end
local function linesOf(grain: { number }, x: number, z: number): number
	local across, along = (x * 0.55 - z * 0.83) / STREAK.Across, x * 0.83 + z * 0.55
	local line = max(math.noise(across, along / STREAK.Along[1], 4.4) - 0.08, math.noise(across * 0.7, along / STREAK.Along[2], 9.4))
	local gap = smooth((math.noise(x / STREAK.Gap, z / STREAK.Gap, 2.2) + 0.22) / 0.3)
	local k = gap * smooth((line - 0.12) / 0.3)
	grain[3] = k
	return k
end
'''),
('''	local edge, ships = self.edge, self.ships
''','''	local edge, ships = self.edge, wakesNear(self.ships, cx, cz, self.reach)
'''),
('''			local look = looks[i]
			-- shallow''','''			local look, grain = looks[i], place.grain or grainOf(place, x, z)
			-- shallow'''),
('(1 + Config.Light.Shelf * s2)','(1 + SHELF * s2)'),
('STEPS.Wander * (math.noise(x / 40, z / 17, 3.7) + 0.2 * math.noise(x / 15, z / 9, 8.2))','STEPS.Wander * grain[1]'),
('''					local across, along = (x * 0.55 - z * 0.83) / STREAK.Across, x * 0.83 + z * 0.55
					local line = max(math.noise(across, along / STREAK.Along[1], 4.4) - 0.08, math.noise(across * 0.7, along / STREAK.Along[2], 9.4))
					local gap = smooth((math.noise(x / STREAK.Gap, z / STREAK.Gap, 2.2) + 0.22) / 0.3)
					foam = max(foam, STREAK.Most * high * gap * smooth((line - 0.12) / 0.3))
''','''					foam = max(foam, STREAK.Most * high * (grain[3] or linesOf(grain, x, z)))
'''),
('				local torn = 0.72 + 0.6 * math.noise(x / 17, z / 17, 6.6)\n','				local torn = grain[2]\n'),
)
for m in ('SeaLight','SeaField','SeaClear'):
    s=open(PT+R+m+'.lua').read(); assert s.startswith('--!strict\n')
    n=s.replace('--!strict\n','--!strict\n--!optimize 2\n',1); items.append((R+m,s,n)); open('/tmp/fix/new/'+R+m+'.lua','w').write(n)
s=open(PT+SPS+'SeaRender.lua').read(); print(s[:60])
ed(SPS+'SeaRender',('tile: number, drop: number }','tile: number, drop: number, rows: { [number]: Row }, at: { Vector3 } }\ntype Row = { map: { number }, nIds: { number }, cIds: { number }, nVals: { Vector3 }, cVals: { Color3 }, aVals: { number } }'),('--!strict\n','--!strict\n--!optimize 2\n'),
('ox = ox, oz = oz, lift = lift, tile = tile, drop = drop }','ox = ox, oz = oz, lift = lift, tile = tile, drop = drop, rows = {}, at = {} }'),
('''local function paint(target: Sheet, a: number, b: number, lace: boolean)
	local s = surface
	local nIds, nVals, cIds, cVals, aVals = {}, {}, {}, {}, {}
	local storm = if s.air then s.air.grey else 0
	local k = 0
	for n, i in target.map do
		if i >= a and i <= b then
			k += 1
			nIds[k], nVals[k] = target.normals[n], Vector3.new(s.nx[i], s.ny[i], s.nz[i])
			cIds[k] = target.colors[n]
			if lace then
				local m = s.light[i]
				cVals[k] = Theme.Sea.foam:Lerp(Theme.Sea.light, m)
				aVals[k] = math.clamp((s.foam[i] - LOOK.FoamFrom) * LOOK.FoamGain * (1 + Config.Light.FoamLift * storm), 0, 0.95)
			else
				cVals[k], aVals[k] = Color3.new(s.r[i], s.g[i], s.b[i]), s.alpha[i]
			end
		end
	end
	if k > 0 then
''','''-- which corners of a sheet belong to one ring: looked up once, with room for their values
local function rowOf(target: Sheet, a: number, b: number): Row
	local key = a * 100000 + b
	local row = target.rows[key]
	if not row then
		row = { map = {}, nIds = {}, cIds = {}, nVals = {}, cVals = {}, aVals = {} }
		for n, i in target.map do
			if i >= a and i <= b then
				table.insert(row.map, i)
				table.insert(row.nIds, target.normals[n])
				table.insert(row.cIds, target.colors[n])
			end
		end
		target.rows[key] = row
	end
	return row
end
local function paint(target: Sheet, a: number, b: number, lace: boolean)
	local s = surface
	local row = rowOf(target, a, b)
	local nIds, nVals, cIds, cVals, aVals = row.nIds, row.nVals, row.cIds, row.cVals, row.aVals
	local NX, NY, NZ, R, G, B, A = s.nx, s.ny, s.nz, s.r, s.g, s.b, s.alpha
	local foamTone, lightTone = Theme.Sea.foam, Theme.Sea.light
	local gain = LOOK.FoamGain * (1 + Config.Light.FoamLift * (if s.air then s.air.grey else 0))
	for k, i in row.map do
		nVals[k] = Vector3.new(NX[i], NY[i], NZ[i])
		if lace then
			local m = s.light[i]
			cVals[k] = if m > 0 then foamTone:Lerp(lightTone, m) else foamTone
			aVals[k] = math.clamp((s.foam[i] - LOOK.FoamFrom) * gain, 0, 0.95)
		else
			cVals[k], aVals[k] = Color3.new(R[i], G[i], B[i]), A[i]
		end
	end
	if #row.map > 0 then
'''),
('''	local values = table.create(#target.map)
	local shift''','''	local values = target.at -- the same list every frame
	local shift'''),
)
D='ReplicatedStorage.Diving.DiveClient'
ed(D,('if not player:GetAttribute("InCave") and Sea.covers(p.X, p.Z) then','if not player:GetAttribute("InCave") and p.Y > -1500 and Sea.covers(p.X, p.Z) then'),
('if player:GetAttribute("InCave") or not Sea.covers(p.X, p.Z) then','if player:GetAttribute("InCave") or p.Y < -1500 or not Sea.covers(p.X, p.Z) then'))
t=make(items); open('/tmp/fix/sea.lua','w').write(t); print(len(t))
