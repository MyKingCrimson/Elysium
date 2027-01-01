--!native
-- Elysium: Ringbearers — sea with rolling waves and tides, rivers that flow.
-- Put this ModuleScript in ReplicatedStorage, named "WaterSystem".
-- Started by StarterPlayerScripts.WaterClient. Client only: nothing here replicates.
--
-- How it works
--   * Sea: one EditableMesh grid follows the camera (about 220 studs each way).
--     Every frame its vertices are moved by four Gerstner waves that travel with
--     the wind (workspace.GlobalWind, or CFG.WaveDir when there is none). Waves
--     shrink where the water is shallow, so they lap at beaches instead of
--     cutting through them. The colour comes from the depth under each vertex
--     (turquoise shallows, blue deep water) plus white foam on crests and in the
--     surf line. Past the grid the map's own flat "Sea" plates carry on to the
--     horizon; the grid's rim bends down to meet them so there is no seam.
--   * Tides: the sea level rises and falls CFG.TideAmplitude studs over
--     CFG.TidePeriod seconds, timed by workspace:GetServerTimeNow() so every
--     player sees the same tide. Water.tide() returns the current level.
--   * Rivers: every river in ElysiumMap.Water (its "River" ribbon parts) near the
--     camera is rebuilt as a smooth EditableMesh ribbon. Bright streaks and foam
--     drift downstream at a speed that grows with the slope, the banks froth,
--     steep stretches turn to white water. Waterfalls (the Colum Falls) get a
--     falling sheet and mist. The original parts are hidden only where a mesh
--     replaces them, so far away the map looks as it always did.
--   * Wading: over the sea the local player stands chest deep on an invisible
--     shelf instead of dropping to the sea floor (real swimming comes with
--     seafaring). In a river the current gently pushes you downstream.
--   * Maps whose sea is Terrain water (the remake) have no flat "Sea" plates. There the
--     wave mesh is not built and the tide stands still at SeaLevel, because its crests
--     would poke through the Terrain water as light blue patches. Rivers, waterfalls
--     and wading work the same. Both come back by themselves if a plate appears.
--   * If EditableMesh is unavailable, the sea falls back to the flat plates
--     (restyled, still tidal) and the rivers keep their parts.
--
-- Tuning lives in CFG and QUALITY. Water.stats() returns counts and frame cost.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local AssetService = game:GetService("AssetService")

local Water = {}

local CFG = {
	SeaLevel = 0, -- mean sea level (the map's sea plates sit at -0.6..0.4)
	TideAmplitude = 1.6, -- studs above and below the mean
	TidePeriod = 1200, -- seconds for a full tide (high to high)
	WaveDir = Vector3.new(1, 0, 0.35), -- used while workspace.GlobalWind is zero
	-- wavelength (studs), amplitude (studs), steepness 0..1, direction turn (radians from the wind)
	Waves = {
		{ L = 110, A = 1.45, Q = 0.55, turn = 0.0 },
		{ L = 58, A = 0.75, Q = 0.65, turn = 0.5 },
		{ L = 31, A = 0.36, Q = 0.7, turn = -0.65 },
		{ L = 16, A = 0.16, Q = 0.75, turn = 1.2 },
	},
	WaveSpeed = 1.0, -- 1 = deep-water speed for each wavelength
	FullWaveDepth = 12, -- waves reach full height in water this deep
	RimDrop = 3.4, -- how far the grid's rim bends down to meet the flat sea plates
	PlateColor = Color3.fromRGB(18, 70, 112),
	DeepColor = Color3.fromRGB(16, 66, 108),
	MidColor = Color3.fromRGB(30, 124, 148),
	ShallowColor = Color3.fromRGB(86, 192, 186),
	FoamColor = Color3.fromRGB(236, 248, 250),
	SeaTransparency = 0.1,
	SeaReflectance = 0.22,
	SeabedRaysPerFrame = 260,

	RiverRange = 300, -- studs of river around the camera that become a mesh
	RiverStep = 5, -- studs between rows along a river
	RiverCross = 9, -- vertices across a river
	RiverRebuild = 90, -- rebuild a river mesh after the camera moves this far
	RiverFlow = 8, -- studs per second on flat ground; faster on slopes
	RiverLift = 0.12, -- studs above the old ribbon's top
	FreshDeep = Color3.fromRGB(20, 78, 96),
	FreshEdge = Color3.fromRGB(64, 146, 138),
	WineDeep = Color3.fromRGB(58, 6, 18),
	WineEdge = Color3.fromRGB(84, 20, 34),
	WineFoam = Color3.fromRGB(168, 104, 116),
	RiverTransparency = 0.04,
	CurrentPush = 14, -- studs/s^2 the current adds while you wade in a river
	MaxRivers = 2,

	WadeDepth = 3.3, -- the shelf sits this far under the surface
	FallsRange = 900,
	FrontIsCCW = true, -- triangle winding that faces up (flip if the water shows from below only)
}

local QUALITY = {
	Low = { Spacing = 10, N = 44, ColorEvery = 3 },
	Medium = { Spacing = 8, N = 56, ColorEvery = 2 },
	High = { Spacing = 7, N = 66, ColorEvery = 1 },
}
local Q = QUALITY.Medium

local sin, cos, sqrt, floor, clamp, max, min, abs, noise =
	math.sin, math.cos, math.sqrt, math.floor, math.clamp, math.max, math.min, math.abs, math.noise
local TAU = math.pi * 2
local V3 = Vector3.new

local started = false
local hasPlates = false -- true once the map shows one of its flat "Sea" plates
local folder
local useMesh = true
local batchColors = true
local lastStats = { level = 0, seaVerts = 0, rivers = 0, ms = 0 }

---------------------------------------------------------------- helpers
local function lerpC(a, b, t)
	return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end

local function tideLevel(now)
	if not hasPlates then
		return CFG.SeaLevel -- Terrain water does not rise and fall
	end
	return CFG.SeaLevel + CFG.TideAmplitude * sin(now / CFG.TidePeriod * TAU)
end

local function windDir()
	local w = workspace.GlobalWind
	local v = V3(w.X, 0, w.Z)
	if v.Magnitude < 0.05 then
		v = V3(CFG.WaveDir.X, 0, CFG.WaveDir.Z)
	end
	return v.Unit, math.max(w.Magnitude, 0)
end

local function serverNow()
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return ok and t or os.clock()
end

local function mapRoot()
	return workspace:FindFirstChild("ElysiumMap")
end

local function newMeshPart(em, name)
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not ok then
		warn("[Water] could not make a mesh part: " .. tostring(mp))
		return nil
	end
	mp.Name = name
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.CastShadow = false
	mp.Color = Color3.new(1, 1, 1)
	mp.Material = Enum.Material.SmoothPlastic
	return mp
end

-- a finished mesh of fixed size only costs the memory it uses; a growing one reserves the largest size, and the next river went without water
local function slim(em)
	local ok, fixed = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(em), { FixedSize = true })
	if ok and fixed then
		em:Destroy()
		return fixed
	end
	return em
end

-- write many colours at once when the engine allows it
local function setColors(em, ids, cols, alphas)
	if batchColors then
		local ok = pcall(em.BatchSetValues, em, ids, cols, alphas)
		if ok then
			return
		end
		batchColors = false
	end
	for k = 1, #ids do
		em:SetColor(ids[k], cols[k])
		em:SetColorAlpha(ids[k], alphas[k])
	end
end

local batchPositions = true
local function setPositions(em, ids, pos)
	if batchPositions then
		local ok = pcall(em.BatchSetValues, em, ids, pos)
		if ok then
			return
		end
		batchPositions = false
	end
	for k = 1, #ids do
		em:SetPosition(ids[k], pos[k])
	end
end

---------------------------------------------------------------- seabed lookups
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function refreshFilter()
	local list = { folder }
	local m = mapRoot()
	if m then
		for _, n in ipairs({ "Water", "Sky" }) do
			local f = m:FindFirstChild(n)
			if f then
				table.insert(list, f)
			end
		end
	end
	local grass = workspace:FindFirstChild("ClientGrass")
	if grass then
		table.insert(list, grass)
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(list, plr.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local seabed = {} -- world grid key -> ground height under the water
local seabedCount = 0
local function groundAt(x, z)
	local hit = workspace:Raycast(V3(x, 90, z), V3(0, -150, 0), rayParams)
	return hit and hit.Position.Y or -41
end

---------------------------------------------------------------- sea plates (the map's flat sea)
local plates = {} -- part -> original CFrame
local plateOrig = {} -- part -> original look, put back by Water.stop()
local function adoptPlate(p)
	if plates[p] or not p:IsA("BasePart") then
		return
	end
	plates[p] = p.CFrame
	plateOrig[p] = { p.Color, p.Transparency, p.Reflectance, p.Material }
	-- same finish as the wave mesh, so the seam at its rim disappears
	p.Color = CFG.PlateColor
	p.Transparency = CFG.SeaTransparency
	p.Reflectance = CFG.SeaReflectance
	p.Material = Enum.Material.SmoothPlastic
end

local function isSeaPlate(d)
	return d:IsA("BasePart") and d.Name == "Sea" and d.Parent and d.Parent.Name == "Water"
end

local plateLevel = nil
local function movePlates(level)
	-- the plates' top sits at level - RimDrop when the mesh is there, at level otherwise
	local top = useMesh and (level - CFG.RimDrop) or level
	if plateLevel and abs(top - plateLevel) < 0.03 then
		return
	end
	plateLevel = top
	local parts, cfs = {}, {}
	for p, cf in pairs(plates) do
		if p.Parent then
			local half = p.Size.Y / 2
			table.insert(parts, p)
			table.insert(cfs, CFrame.new(cf.X, top - half, cf.Z))
		else
			plates[p] = nil
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------- sea mesh
local sea = nil -- { em, part, vids, cids, gx, gz, edge, n, s, cx, cz, phase }

local function buildSea()
	local N, S = Q.N, Q.Spacing
	local ok, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not em then
		warn("[Water] EditableMesh unavailable, using flat sea plates: " .. tostring(em))
		useMesh = false
		return
	end
	local half = (N - 1) / 2
	local vids, cids, gx, gz, edge = table.create(N * N), table.create(N * N), table.create(N * N), table.create(N * N), table.create(N * N)
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			local k = j * N + i + 1
			local x, z = (i - half) * S, (j - half) * S
			-- corners reach +-4 so the part's bounds (and its scale) are fixed from the start
			local y = 0
			if (i == 0 and j == 0) then
				y = 4
			elseif i == N - 1 and j == N - 1 then
				y = -4
			end
			vids[k] = em:AddVertex(V3(x, y, z))
			cids[k] = em:AddColor(CFG.MidColor, 1)
			gx[k], gz[k] = x, z
			local r = max(abs(i - half), abs(j - half)) / half -- 0 centre .. 1 rim
			local e = clamp((1 - r) / 0.28, 0, 1)
			edge[k] = e * e * (3 - 2 * e)
		end
	end
	for j = 0, N - 2 do
		for i = 0, N - 2 do
			local a, b, c, d = j * N + i + 1, j * N + i + 2, (j + 1) * N + i + 1, (j + 1) * N + i + 2
			if CFG.FrontIsCCW then
				local f1 = em:AddTriangle(vids[a], vids[c], vids[b])
				em:SetFaceColors(f1, { cids[a], cids[c], cids[b] })
				local f2 = em:AddTriangle(vids[b], vids[c], vids[d])
				em:SetFaceColors(f2, { cids[b], cids[c], cids[d] })
			else
				local f1 = em:AddTriangle(vids[a], vids[b], vids[c])
				em:SetFaceColors(f1, { cids[a], cids[b], cids[c] })
				local f2 = em:AddTriangle(vids[b], vids[d], vids[c])
				em:SetFaceColors(f2, { cids[b], cids[d], cids[c] })
			end
		end
	end
	em = slim(em)
	local mp = newMeshPart(em, "Sea")
	if not mp then
		em:Destroy()
		useMesh = false
		return
	end
	mp.Transparency = CFG.SeaTransparency
	mp.Reflectance = CFG.SeaReflectance
	mp.CFrame = CFrame.new(0, 0, 0)
	mp.Parent = folder
	sea = {
		em = em, part = mp, vids = vids, cids = cids, gx = gx, gz = gz, edge = edge, n = N, s = S,
		cx = math.huge, cz = math.huge, pos = table.create(N * N), cols = table.create(N * N),
		alphas = table.create(N * N), keys = table.create(N * N), g = table.create(N * N), frame = 0, pending = 0,
		sinP = {}, cosP = {},
	}
	for n = 1, #CFG.Waves do
		sea.sinP[n], sea.cosP[n] = table.create(N * N, 0), table.create(N * N, 0)
	end
end

local function destroySea()
	if sea then
		sea.part:Destroy()
		sea.em:Destroy()
		sea = nil
	end
end

-- wave constants for this frame
local lastWaveAngle = nil
local waveK, waveW, waveDX, waveDZ, waveA, waveQA, wavePh = {}, {}, {}, {}, {}, {}, {}
local waveSumA = 1
local function prepareWaves(dir, strength)
	local base = math.atan2(dir.Z, dir.X)
	lastWaveAngle = floor(base * 200 + 0.5) -- changes only when the wind turns noticeably
	local scale = 0.85 + clamp(strength / 25, 0, 0.6) -- windier = bigger
	waveSumA = 0
	for n, w in ipairs(CFG.Waves) do
		local k = TAU / w.L
		local ang = base + w.turn
		waveK[n] = k
		waveW[n] = sqrt(9.8 * k * 4) * CFG.WaveSpeed -- x4: Roblox studs are small metres
		waveDX[n], waveDZ[n] = cos(ang), sin(ang)
		waveA[n] = w.A * scale
		waveQA[n] = w.Q * w.A * scale
		wavePh[n] = n * 1.7
		waveSumA += w.A * scale
	end
end

local function updateSea(camPos, level, t, dt)
	local s = sea
	local N, S = s.n, s.s
	local NN = N * N
	local nW = #CFG.Waves
	-- snap the grid to world multiples of its spacing so the surface never swims
	local cx, cz = floor(camPos.X / S + 0.5) * S, floor(camPos.Z / S + 0.5) * S
	local moved = cx ~= s.cx or cz ~= s.cz
	local gx, gz = s.gx, s.gz
	if moved then
		s.cx, s.cz = cx, cz
		s.part.CFrame = CFrame.new(cx, 0, cz)
		local keys, gArr = s.keys, s.g
		local pending = 0
		for k = 1, NN do
			local key = floor((cx + gx[k]) / S + 0.5) * 100000 + floor((cz + gz[k]) / S + 0.5)
			keys[k] = key
			local g = seabed[key]
			gArr[k] = g
			if g == nil then
				pending += 1
			end
		end
		s.pending = pending
	end
	-- seabed: a few hundred rays a frame until every vertex knows its ground
	if s.pending > 0 then
		local budget = CFG.SeabedRaysPerFrame
		local keys, gArr = s.keys, s.g
		for k = 1, NN do
			if gArr[k] == nil then
				local key = keys[k]
				local g = seabed[key]
				if g == nil then
					if budget <= 0 then
						break
					end
					budget -= 1
					g = groundAt(cx + gx[k], cz + gz[k])
					seabed[key] = g
					seabedCount += 1
				end
				gArr[k] = g
				s.pending -= 1
			end
		end
		if seabedCount > 250000 then
			seabed, seabedCount = {}, 0
		end
	end
	-- spatial wave phases only change when the grid moves or the wind turns:
	-- keep their sin/cos, and per frame rotate them by the time phase (no trig per vertex)
	if moved or s.waveAngle ~= lastWaveAngle then
		s.waveAngle = lastWaveAngle
		for n = 1, nW do
			local SS, CC = s.sinP[n], s.cosP[n]
			local kx, kz, ph = waveK[n] * waveDX[n], waveK[n] * waveDZ[n], wavePh[n]
			for k = 1, NN do
				local sp = kx * (cx + gx[k]) + kz * (cz + gz[k]) + ph
				SS[k], CC[k] = sin(sp), cos(sp)
			end
		end
	end
	local st, ct = {}, {}
	for n = 1, nW do
		st[n], ct[n] = sin(waveW[n] * t), cos(waveW[n] * t)
	end

	local pos, edge, gArr = s.pos, s.edge, s.g
	local doColor = (s.frame % Q.ColorEvery) == 0
	s.frame += 1
	local cols, alphas = s.cols, s.alphas
	local dR, dG, dB = CFG.DeepColor.R, CFG.DeepColor.G, CFG.DeepColor.B
	local mR, mG, mB = CFG.MidColor.R, CFG.MidColor.G, CFG.MidColor.B
	local sR, sG, sB = CFG.ShallowColor.R, CFG.ShallowColor.G, CFG.ShallowColor.B
	local fR, fG, fB = CFG.FoamColor.R, CFG.FoamColor.G, CFG.FoamColor.B
	local full = CFG.FullWaveDepth
	local rim = CFG.RimDrop
	local invSum = 1 / max(waveSumA, 0.01)
	local sinP, cosP = s.sinP, s.cosP
	for k = 1, NN do
		local g = gArr[k]
		local d = g and (level - g) or 3
		local e = edge[k]
		local a = clamp(d / full, 0.08, 1) * e
		local ox, oy, oz = 0, 0, 0
		for n = 1, nW do
			local SS, CC = sinP[n][k], cosP[n][k]
			-- theta = spatial - w t : cos = C cos(wt) + S sin(wt), sin = S cos(wt) - C sin(wt)
			local c = CC * ct[n] + SS * st[n]
			local q = waveQA[n] * c
			ox += q * waveDX[n]
			oz += q * waveDZ[n]
			oy += waveA[n] * (SS * ct[n] - CC * st[n])
		end
		pos[k] = V3(gx[k] + ox * a, level + oy * a - rim * (1 - e), gz[k] + oz * a)
		if doColor then
			local r, gg, b
			if d < 3 then
				local tt = clamp(d / 3, 0, 1)
				r, gg, b = sR + (mR - sR) * tt, sG + (mG - sG) * tt, sB + (mB - sB) * tt
			elseif d < 16 then
				local tt = (d - 3) / 13
				r, gg, b = mR + (dR - mR) * tt, mG + (dG - mG) * tt, mB + (dB - mB) * tt
			else
				r, gg, b = dR, dG, dB
			end
			-- crests catch the light, troughs stay dark: makes the swell readable from afar
			local crest = oy * invSum
			local lift = 1 + crest * 0.45 * e
			r, gg, b = r * lift, gg * lift, b * lift
			-- foam: on high crests, and a surf line that pulses with the waves in the shallows
			local f = clamp((crest - 0.34) * 1.8, 0, 1) * 0.6 * e
			if d < 2 then
				f = max(f, clamp(1 - d / 2, 0, 1) * (0.5 + 0.5 * clamp(crest * 1.6 + 0.4, 0, 1)))
			end
			if f > 0.01 then
				r, gg, b = r + (fR - r) * f, gg + (fG - gg) * f, b + (fB - b) * f
			end
			cols[k] = Color3.new(min(r, 1), min(gg, 1), min(b, 1))
			alphas[k] = 0.6 + 0.4 * clamp(d / 5, 0, 1)
		end
	end
	setPositions(s.em, s.vids, pos)
	if doColor then
		setColors(s.em, s.cids, cols, alphas)
	end
end

---------------------------------------------------------------- rivers
local riverGroups = {} -- folder -> { parts = {part=true}, wine = bool }
local falls = {} -- part -> true

local function adoptRiverPart(p)
	local grp = p.Parent
	local g = riverGroups[grp]
	if not g then
		g = { parts = {}, wine = false, folder = grp }
		riverGroups[grp] = g
	end
	g.parts[p] = true
	local c = p.Color
	if c.R > c.B * 1.6 then
		g.wine = true
	end
end

local function isRiverPart(d)
	return d:IsA("BasePart") and d.Name == "River" and d.Parent and d.Parent.Parent and d.Parent.Parent.Name == "Water"
end

local function isFallsPart(d)
	if not d:IsA("BasePart") or d.Material ~= Enum.Material.Glass then
		return false
	end
	local p = d.Parent
	return p and string.find(p.Name, "Falls") ~= nil and d.Size.Y > 40 and d.Size.Z < 10
end

-- chains of segments (top-surface centre line), ordered downstream
local function chainsFor(g)
	local segs = {}
	for p in pairs(g.parts) do
		if p.Parent then
			local cf, sz = p.CFrame, p.Size
			local core = max(1, sz.Z - sz.X * 0.3)
			local top = cf.UpVector * (sz.Y / 2)
			local look = cf.LookVector
			table.insert(segs, {
				part = p, w = sz.X,
				a = cf.Position - look * (core / 2) + top,
				b = cf.Position + look * (core / 2) + top,
			})
		else
			g.parts[p] = nil
		end
	end
	-- link b -> nearest a
	local used, chains = {}, {}
	local function nextOf(sg)
		local best, bd = nil, 26
		for _, o in ipairs(segs) do
			if not used[o] then
				local d = (o.a - sg.b).Magnitude
				if d < bd then
					best, bd = o, d
				end
			end
		end
		return best
	end
	local hasPrev = {}
	for _, sg in ipairs(segs) do
		for _, o in ipairs(segs) do
			if o ~= sg and (o.b - sg.a).Magnitude < 26 then
				hasPrev[sg] = true
				break
			end
		end
	end
	for _, sg in ipairs(segs) do
		if not used[sg] and not hasPrev[sg] then
			local chain = { sg }
			used[sg] = true
			local cur = sg
			while true do
				local n = nextOf(cur)
				if not n then
					break
				end
				used[n] = true
				table.insert(chain, n)
				cur = n
			end
			table.insert(chains, chain)
		end
	end
	for _, sg in ipairs(segs) do -- loops or leftovers
		if not used[sg] then
			used[sg] = true
			table.insert(chains, { sg })
		end
	end
	-- water runs downhill: flip a chain that climbs
	for ci, ch in ipairs(chains) do
		if ch[1].a.Y < ch[#ch].b.Y - 0.5 then
			local r = {}
			for k = #ch, 1, -1 do
				local sg = ch[k]
				table.insert(r, { part = sg.part, w = sg.w, a = sg.b, b = sg.a })
			end
			chains[ci] = r
		end
	end
	return chains
end

-- sample a chain into rows: { p = Vector3, t = tangent, s = distance, w = width, slope }
local function rowsFor(chain, camPos, range, step)
	local pts = { chain[1].a }
	local widths = { chain[1].w }
	for _, sg in ipairs(chain) do
		table.insert(pts, sg.b)
		table.insert(widths, sg.w)
	end
	-- Chaikin smoothing twice: rounds the corners between ribbon pieces
	for _ = 1, 2 do
		if #pts < 3 then
			break
		end
		local np, nw = { pts[1] }, { widths[1] }
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			table.insert(np, a:Lerp(b, 0.25))
			table.insert(np, a:Lerp(b, 0.75))
			table.insert(nw, widths[k])
			table.insert(nw, widths[k + 1])
		end
		table.insert(np, pts[#pts])
		table.insert(nw, widths[#widths])
		pts, widths = np, nw
	end
	local rows = {}
	local s = 0
	local carry = 0
	local r2 = range * range
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local seg = b - a
		local len = seg.Magnitude
		if len > 1e-3 then
			local tan = seg / len
			local flat = V3(seg.X, 0, seg.Z).Magnitude
			local slope = flat > 1e-3 and (-(seg.Y) / flat) or 1
			local d = carry
			while d < len do
				local p = a + tan * d
				local dx, dz = p.X - camPos.X, p.Z - camPos.Z
				if dx * dx + dz * dz < r2 then
					table.insert(rows, { p = p, t = tan, s = s + d, w = widths[k] + (widths[k + 1] - widths[k]) * (d / len), slope = slope })
				end
				d += step
			end
			carry = d - len
			s += len
		end
	end
	-- keep the longest unbroken run (a river can leave the circle and come back)
	local runs, cur = {}, {}
	for k, r in ipairs(rows) do
		if #cur > 0 and r.s - cur[#cur].s > step * 1.5 then
			table.insert(runs, cur)
			cur = {}
		end
		table.insert(cur, r)
	end
	if #cur > 0 then
		table.insert(runs, cur)
	end
	return runs
end

local riverMeshes = {} -- list of { em, part, vids, cids, n, k, u, s, slope, base, dir, wine, hidden, falls, center }

local function destroyRiverMesh(rm)
	if rm.hidden then
		for p, tr in pairs(rm.hidden) do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
	end
	if rm.mist then
		rm.mist:Destroy()
	end
	rm.part:Destroy()
	rm.em:Destroy()
end

local function buildRibbon(rows, opts)
	local K = opts.cross
	local nRows = #rows
	if nRows < 2 then
		return nil
	end
	local ok, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not em then
		return nil
	end
	-- centre of the rows, so vertex positions stay small
	local sum = V3()
	for _, r in ipairs(rows) do
		sum += r.p
	end
	local center = sum / nRows
	local count = nRows * K
	local us, ss, slopes, base, dirs =
		table.create(count), table.create(count), table.create(count), table.create(count), table.create(count)
	for ri, r in ipairs(rows) do
		local side
		if opts.side then
			side = opts.side
		else
			local h = V3(r.t.X, 0, r.t.Z)
			h = h.Magnitude > 1e-3 and h.Unit or V3(1, 0, 0)
			side = V3(-h.Z, 0, h.X)
		end
		for c = 0, K - 1 do
			local u = (c / (K - 1)) * 2 - 1
			local p = r.p + side * (u * r.w * 0.5 * (opts.widthScale or 0.97)) + (opts.normal or V3(0, 1, 0)) * (opts.lift or 0)
			local k = (ri - 1) * K + c + 1
			us[k], ss[k], slopes[k], base[k], dirs[k] = u, r.s, r.slope, p - center, r.t
		end
	end
	-- a mesh part is placed by the centre of its bounds: make that centre our origin,
	-- with a little headroom above and below so ripples never leave the bounds
	local bmin, bmax = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, b in ipairs(base) do
		bmin, bmax = bmin:Min(b), bmax:Max(b)
	end
	local mid = (bmin + bmax) / 2
	local vids, cids = table.create(count), table.create(count)
	for k = 1, count do
		base[k] -= mid
		vids[k] = em:AddVertex(base[k])
		cids[k] = em:AddColor(opts.deep, 1)
	end
	local ext = (bmax - bmin) / 2
	for _, at in { V3(ext.X, ext.Y + 3, ext.Z), V3(-ext.X, -ext.Y - 3, -ext.Z) } do -- specks of no size, or the fixed mesh forgets them
		em:AddTriangle(em:AddVertex(at), em:AddVertex(at - at.Unit * 0.01), em:AddVertex(at - V3(0, at.Y, 0).Unit * 0.01))
	end
	for ri = 0, nRows - 2 do
		for c = 0, K - 2 do
			local a, b = ri * K + c + 1, ri * K + c + 2
			local cc, d = (ri + 1) * K + c + 1, (ri + 1) * K + c + 2
			local f1, f2
			if CFG.FrontIsCCW then
				f1 = em:AddTriangle(vids[a], vids[b], vids[cc])
				f2 = em:AddTriangle(vids[b], vids[d], vids[cc])
				em:SetFaceColors(f1, { cids[a], cids[b], cids[cc] })
				em:SetFaceColors(f2, { cids[b], cids[d], cids[cc] })
			else
				f1 = em:AddTriangle(vids[a], vids[cc], vids[b])
				f2 = em:AddTriangle(vids[b], vids[cc], vids[d])
				em:SetFaceColors(f1, { cids[a], cids[cc], cids[b] })
				em:SetFaceColors(f2, { cids[b], cids[cc], cids[d] })
			end
		end
	end
	em = slim(em)
	local mp = newMeshPart(em, opts.name or "River")
	if not mp then
		em:Destroy()
		return nil
	end
	mp.CFrame = CFrame.new(center + mid)
	mp.Transparency = CFG.RiverTransparency
	mp.Reflectance = if opts.name == "WineRiver" then 0.03 else 0.12
	mp.Parent = folder
	return {
		em = em, part = mp, vids = vids, cids = cids, n = count, k = K, u = us, s = ss, slope = slopes,
		base = base, dir = dirs, pos = table.create(count), cols = table.create(count),
		alphas = table.create(count), frame = 0, rows = rows,
	}
end

local function buildRiver(g, chain, camPos)
	local runs = rowsFor(chain, camPos, CFG.RiverRange, CFG.RiverStep)
	local best
	for _, r in ipairs(runs) do
		if not best or #r > #best then
			best = r
		end
	end
	if not best or #best < 3 then
		return nil
	end
	local rm = buildRibbon(best, {
		cross = CFG.RiverCross, lift = CFG.RiverLift, name = g.wine and "WineRiver" or "River",
		deep = g.wine and CFG.WineDeep or CFG.FreshDeep,
	})
	if not rm then
		return nil
	end
	rm.wine = g.wine
	rm.center = camPos
	rm.group = g
	-- hide the ribbon pieces this mesh covers
	rm.hidden = {}
	local s0, s1 = best[1].s, best[#best].s
	local acc = 0
	for _, sg in ipairs(chain) do
		local len = (sg.b - sg.a).Magnitude
		local mid = acc + len / 2
		if mid >= s0 - 4 and mid <= s1 + 4 then
			rm.hidden[sg.part] = true
			sg.part.LocalTransparencyModifier = 1
		end
		acc += len
	end
	return rm
end

local function buildFalls(p)
	local cf, sz = p.CFrame, p.Size
	-- the sheet falls along -Y on the face that looks out to the bay
	local face = cf.LookVector
	local top = cf.Position + cf.UpVector * (sz.Y / 2) + face * (sz.Z / 2 + 0.6)
	local rows = {}
	local h = sz.Y
	local step = max(6, h / 110)
	local d = 0
	while d <= h do
		table.insert(rows, { p = top - V3(0, d, 0), t = V3(0, -1, 0), s = d, w = sz.X, slope = 4 })
		d += step
	end
	local rm = buildRibbon(rows, {
		cross = 11, side = cf.RightVector, normal = face, name = "Waterfall", deep = CFG.FreshEdge,
		widthScale = 1.0,
	})
	if not rm then
		return nil
	end
	rm.falls = true
	rm.hidden = { [p] = true }
	p.LocalTransparencyModifier = 1
	for _, s in ipairs(p.Parent:GetChildren()) do
		if s:IsA("BasePart") and s.Material == Enum.Material.Neon and s.Size.Z <= 3 then
			rm.hidden[s] = true
			s.LocalTransparencyModifier = 1
		end
	end
	-- mist where it lands
	local anchor = Instance.new("Part")
	anchor.Name = "FallsMist"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = V3(sz.X, 2, 30)
	anchor.CFrame = CFrame.new(cf.Position.X, cf.Position.Y - sz.Y / 2 + 4, cf.Position.Z) + face * 18
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 18
	pe.Lifetime = NumberRange.new(3, 5)
	pe.Speed = NumberRange.new(6, 14)
	pe.SpreadAngle = Vector2.new(70, 70)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 34) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	pe.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
	pe.LightEmission = 0.2
	pe.Acceleration = V3(0, 3, 0)
	pe.Parent = anchor
	anchor.Parent = folder
	rm.mist = anchor
	return rm
end

local function updateRibbon(rm, t)
	local n = rm.n
	local pos, base, us, ss, slopes = rm.pos, rm.base, rm.u, rm.s, rm.slope
	local doColor = (rm.frame % Q.ColorEvery) == 0
	rm.frame += 1
	local deepC, edgeC, foamC
	if rm.wine then
		deepC, edgeC, foamC = CFG.WineDeep, CFG.WineEdge, CFG.WineFoam
	else
		deepC, edgeC, foamC = CFG.FreshDeep, CFG.FreshEdge, CFG.FoamColor
	end
	local cols, alphas = rm.cols, rm.alphas
	local falls = rm.falls
	for k = 1, n do
		local u, s, sl = us[k], ss[k], slopes[k]
		local speed = falls and 55 or clamp(CFG.RiverFlow * (1 + max(sl, 0) * 8), 5, 40)
		local flow = s - t * speed -- pattern coordinate that slides downstream
		local b = base[k]
		if falls then
			pos[k] = b
		else
			local rough = 1 + clamp(sl * 4, 0, 2.5) -- rapids chop harder
			local ripple = 0.07 * sin(flow * 0.32 + u * 2.1) + 0.05 * sin(flow * 0.71 - u * 3.3 + t * 0.9)
			pos[k] = V3(b.X, b.Y + ripple * rough * (1 - u * u * 0.6), b.Z)
		end
		if doColor then
			local au = abs(u)
			local col = lerpC(deepC, edgeC, au * au)
			local streak = noise(flow * 0.06, u * 1.7, rm.wine and 3.3 or 1.1)
			local f = clamp((streak - 0.1) * 2.6, 0, 1) * 0.62
			local fine = noise(flow * 0.19, u * 4.1, 7.7)
			f = max(f, clamp((fine - 0.3) * 2, 0, 1) * 0.35)
			if au > 0.82 then -- froth along the banks
				f = max(f, (au - 0.82) / 0.18 * (0.45 + 0.35 * noise(flow * 0.15, u * 9, 2.2)))
			end
			if falls then
				-- bright falling ribbons with darker water between them
				f = 0.3 + 0.7 * clamp(streak * 1.8 + 0.45, 0, 1)
			elseif sl > 0.18 then -- white water on steep stretches, in broken patches
				local ww = clamp((sl - 0.18) * 3, 0, 0.9)
				f = max(f, ww * clamp((fine + 0.1) * 2.4, 0, 1))
			end
			cols[k] = f > 0.01 and lerpC(col, foamC, min(f, 1)) or col
			alphas[k] = falls and (0.75 + 0.25 * f) or (0.93 + 0.07 * au)
		end
	end
	setPositions(rm.em, rm.vids, pos)
	if doColor then
		setColors(rm.em, rm.cids, cols, alphas)
	end
end

-- choose which rivers get meshes, rebuild ones the camera has left behind
local riverBusy = false
local function manageRivers(camPos)
	if riverBusy then
		return
	end
	riverBusy = true
	task.spawn(function()
		local keep = {}
		-- rivers near the camera, nearest first
		local cands = {}
		for _, g in pairs(riverGroups) do
			for _, ch in ipairs(chainsFor(g)) do
				local bestD = math.huge
				for _, sg in ipairs(ch) do
					local d = ((sg.a + sg.b) / 2 - camPos) * V3(1, 0, 1)
					bestD = min(bestD, d.Magnitude)
				end
				if bestD < CFG.RiverRange then
					table.insert(cands, { g = g, ch = ch, d = bestD })
				end
			end
		end
		table.sort(cands, function(a, b)
			return a.d < b.d
		end)
		local fresh = {}
		for i = 1, min(#cands, CFG.MaxRivers) do
			local c = cands[i]
			local rm = buildRiver(c.g, c.ch, camPos)
			if rm then
				table.insert(fresh, rm)
			end
		end
		-- waterfalls in range
		for p in pairs(falls) do
			if p.Parent and ((p.Position - camPos) * V3(1, 0, 1)).Magnitude < CFG.FallsRange then
				local existing
				for _, rm in ipairs(riverMeshes) do
					if rm.falls and rm.hidden[p] then
						existing = rm
					end
				end
				if existing then
					keep[existing] = true
					table.insert(fresh, existing)
				else
					local rm = buildFalls(p)
					if rm then
						table.insert(fresh, rm)
					end
				end
			end
		end
		local old = riverMeshes
		riverMeshes = fresh
		for _, rm in ipairs(old) do
			if not keep[rm] then
				destroyRiverMesh(rm)
			end
		end
		-- pieces hidden by an old mesh but not by a new one show again
		for _, rm in ipairs(fresh) do
			for p in pairs(rm.hidden) do
				if p.Parent then
					p.LocalTransparencyModifier = 1
				end
			end
		end
		riverBusy = false
	end)
end

---------------------------------------------------------------- wading and current
local function seaCovers(x, z) -- [ElysiumSea] open sea: rivers, falls and the Sunless Sea stay with this module
	local sea = game:GetService("ReplicatedStorage"):FindFirstChild("Sea")
	return sea ~= nil and require(sea).covers(x, z)
end
local shelf
local function updateWading(level)
	local plr = Players.LocalPlayer
	local char = plr and plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		if shelf then
			shelf.Parent = nil
		end
		return
	end
	local p = root.Position
	if plr:GetAttribute("InCave") or p.Y < CFG.SeaLevel - 60 then -- [ElysiumCraft] underground: no sea here
		if shelf then
			shelf.Parent = nil
		end
		return
	end
	if seaCovers(p.X, p.Z) then -- [ElysiumSea] the new sea carries its own swimmers
		if shelf then
			shelf.Parent = nil
		end
		return
	end
	local S = Q.Spacing
	local key = floor(p.X / S + 0.5) * 100000 + floor(p.Z / S + 0.5)
	local g = seabed[key]
	if g == nil then
		g = groundAt(p.X, p.Z)
		seabed[key] = g
	end
	local surface = level
	local top = surface - CFG.WadeDepth -- where your feet rest while wading
	if g < top and p.Y < surface + 8 then
		if p.Y < top + 1.8 then
			-- under the shelf (fell in, or dived): float back up instead of sinking to the sea floor
			if shelf then
				shelf.Parent = nil
			end
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = V3(v.X * 0.92, max(v.Y, 24), v.Z * 0.92)
		else
			if not shelf then
				shelf = Instance.new("Part")
				shelf.Name = "WadingShelf"
				shelf.Anchored = true
				shelf.Transparency = 1
				shelf.CanQuery = false
				shelf.CanTouch = false
				shelf.CastShadow = false
				shelf.Size = V3(16, 6, 16) -- thick, so a fast fall can't pass through it
			end
			shelf.CFrame = CFrame.new(p.X, top - 3, p.Z)
			shelf.Parent = folder
		end
	elseif shelf then
		shelf.Parent = nil
	end

	-- river current
	for _, rm in ipairs(riverMeshes) do
		if not rm.falls then
			for _, r in ipairs(rm.rows) do
				local d = (r.p - p) * V3(1, 0, 1)
				if d.Magnitude < r.w * 0.5 and p.Y - r.p.Y < 4 and p.Y - r.p.Y > -6 then
					local dir = V3(r.t.X, 0, r.t.Z)
					if dir.Magnitude > 1e-3 then
						root.AssemblyLinearVelocity += dir.Unit * CFG.CurrentPush * (1 + max(r.slope, 0) * 4) / 60
					end
					return
				end
			end
		end
	end
end

---------------------------------------------------------------- main loop
local lastRiverCheck = -1
local riverCenter = nil
local frameCount = 0
local function step(dt)
	local t0 = os.clock()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local now = serverNow()
	local level = tideLevel(now)
	local dir, strength = windDir()
	movePlates(level)
	if sea then
		prepareWaves(dir, strength)
		updateSea(camPos, level, now, dt)
	end

	-- rivers: re-pick when the camera has moved on
	if useMesh and os.clock() - lastRiverCheck > 1 then
		lastRiverCheck = os.clock()
		if not riverCenter or (riverCenter - camPos).Magnitude > CFG.RiverRebuild then
			riverCenter = camPos
			manageRivers(camPos)
		end
	end
	for _, rm in ipairs(riverMeshes) do
		if rm.part.Parent then
			updateRibbon(rm, now)
		end
	end
	updateWading(level)

	local ms = (os.clock() - t0) * 1000
	lastStats.ms = lastStats.ms * 0.95 + ms * 0.05
	lastStats.level = level
	lastStats.seaVerts = sea and sea.n * sea.n or 0
	lastStats.rivers = #riverMeshes
	frameCount += 1
	if folder and frameCount % 120 == 0 then
		folder:SetAttribute("StepMs", math.round(lastStats.ms * 100) / 100)
		folder:SetAttribute("Tide", math.round(level * 100) / 100)
		folder:SetAttribute("Rivers", #riverMeshes)
		folder:SetAttribute("Mesh", useMesh)
	end
end

---------------------------------------------------------------- public
local function autoQuality()
	local ok, lvl = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or lvl == 0 then
		return "Medium"
	end
	if lvl <= 3 then
		return "Low"
	end
	if lvl <= 7 then
		return "Medium"
	end
	return "High"
end

function Water.tide()
	return tideLevel(serverNow())
end

function Water.stats()
	return lastStats
end

function Water.config()
	return CFG, QUALITY
end

function Water.setQuality(name)
	local q = QUALITY[name]
	if not q or q == Q then
		return
	end
	Q = q
	if started and useMesh and hasPlates then
		destroySea()
		buildSea()
	end
	if folder then
		folder:SetAttribute("Quality", name)
	end
end

local watchConn
local function watch(d)
	if isSeaPlate(d) then
		adoptPlate(d)
		plateLevel = nil
		if not hasPlates then
			hasPlates = true
			task.spawn(buildSea)
		end
	elseif isRiverPart(d) then
		adoptRiverPart(d)
	elseif isFallsPart(d) then
		falls[d] = true
	end
end

function Water.start()
	if started then
		return
	end
	started = true
	folder = workspace:FindFirstChild("ClientWater") or Instance.new("Folder")
	folder.Name = "ClientWater"
	folder.Parent = workspace
	Q = QUALITY[autoQuality()]
	folder:SetAttribute("Quality", autoQuality())

	refreshFilter()

	for _, d in ipairs(workspace:GetDescendants()) do
		watch(d)
	end
	watchConn = require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).parts(40, workspace, watch)

	task.spawn(function()
		while started do
			task.wait(2)
			refreshFilter()
		end
	end)
	pcall(function()
		UserSettings():GetService("UserGameSettings"):GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
			Water.setQuality(autoQuality())
		end)
	end)

	RunService:BindToRenderStep("ElysiumWater", Enum.RenderPriority.Camera.Value + 2, step)
end

function Water.stop()
	if not started then
		return
	end
	started = false
	RunService:UnbindFromRenderStep("ElysiumWater")
	if watchConn then
		watchConn:Disconnect()
		watchConn = nil
	end
	destroySea()
	for _, rm in ipairs(riverMeshes) do
		destroyRiverMesh(rm)
	end
	riverMeshes = {}
	-- put the map's sea plates back as they were (matters when tested in edit mode)
	local parts, cfs = {}, {}
	for p, cf in pairs(plates) do
		if p.Parent then
			table.insert(parts, p)
			table.insert(cfs, cf)
			local o = plateOrig[p]
			if o then
				p.Color, p.Transparency, p.Reflectance, p.Material = o[1], o[2], o[3], o[4]
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	plates, plateOrig, plateLevel = {}, {}, nil
	hasPlates = false
	if shelf then
		shelf:Destroy()
		shelf = nil
	end
end

return Water
