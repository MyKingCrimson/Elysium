-- Elysium: natural wind patch. Paste into Studio's command bar (edit mode), Ctrl+Enter.
-- Adds ReplicatedStorage.WindField and patches WeatherFX, WeatherService and GrassSystem in place,
-- so other changes in those scripts are kept. Running it twice is safe. Changes nothing if a step does not fit.
local RS=game:GetService("ReplicatedStorage") local SSS=game:GetService("ServerScriptService")
local problems={}
local function patch(script,pairs_,mark)
	if not script then table.insert(problems,"missing script") return end
	local s=script.Source
	if s:find(mark,1,true) then print("WIND "..script.Name.." already patched") return end
	for i,p in ipairs(pairs_) do
		local a,b=s:find(p[1],1,true)
		if not a then table.insert(problems,script.Name.." step "..i.." not found") return end
		s=s:sub(1,a-1)..p[2]..s:sub(b+1)
	end
	script.Source=s print("WIND patched "..script.Name.." ("..#s.." chars)")
end
local wf=RS:FindFirstChild("WindField") or Instance.new("ModuleScript") wf.Name="WindField" wf.Source=[=====[
-- Elysium: Ringbearers — the wind: one shared field every system reads
-- Put this ModuleScript in ReplicatedStorage, named "WindField".
-- Client only. WeatherFX feeds it once a frame (WindField.update); the grass,
-- trees, rain and workspace.GlobalWind all read the same field, so a gust that
-- bends the grass is the gust that leans the trees and slants the rain.
--
-- How the wind behaves
--   * Prevailing direction: the wind has a home direction (set by the server,
--     W_WindAngle) and only veers from it as the weather changes. The field
--     turns towards a new direction slowly (CFG.TurnSeconds), never snaps.
--   * Rhythm: the strength breathes. Long lulls where the air is nearly still,
--     a breeze that builds, then gusts that arrive in groups and die away.
--     It is made of a slow swell (about a minute), a gust train (about 10 s)
--     and a small flutter, all from smooth noise, so it never loops visibly.
--   * Gust fronts travel: the same signal is read later the further downwind
--     you are, so a gust sweeps across a field as a ragged line moving at
--     CFG.FrontSpeed. You see it coming through the grass before it reaches you.
--   * Time of day: calm at night and at dawn, freshening through the morning,
--     strongest mid-afternoon, easing at dusk (CFG.Diurnal).
--   * Weather sets the average strength and how gusty it is (WeatherData Wind
--     and Gust): fog is still, clear days have long lulls, storms rarely rest.
--   * Everyone sees the same gusts: the clock is the server's.
--
-- API
--   WindField.update(base, gustiness, angleDeg, clock, dt)  (WeatherFX only)
--   WindField.at(x, z) -> speed in studs/s at that spot, now
--   WindField.vector(x, z) -> Vector3 wind at that spot
--   WindField.direction() -> dx, dz (unit, eased)
--   WindField.level() -> 0..1 how gusty this moment is at the camera (for sound)

local WindField = {}

local CFG = {
	TurnSeconds = 45, -- time to swing most of the way to a new direction
	FrontSpeed = 15, -- studs per second gust fronts travel downwind
	FrontRagged = 3.5, -- seconds of unevenness along a front (0 = straight line)
	FrontPatch = 0.012, -- size of that unevenness across the wind (smaller = longer fronts)
	SwellSeconds = 50, -- length of the slow rise and fall (lulls happen in its troughs)
	GustSeconds = 9, -- spacing of gusts inside a windy spell
	LullFloor = 0.18, -- share of the wind left in a lull
	LullShare = 0.3, -- higher = more of the time is lull (gusty weather always has fewer)
	GustPeak = 1.0, -- extra wind at a gust's peak, times the weather's Gust
	Flutter = 0.08, -- small fast unevenness
	-- strength through the day: { game hour, multiplier }
	Diurnal = { { 0, 0.6 }, { 5, 0.45 }, { 8, 0.7 }, { 12, 1.0 }, { 15, 1.15 }, { 18, 0.85 }, { 21, 0.65 }, { 24, 0.6 } },
}
WindField.CFG = CFG

local noise, clamp, floor = math.noise, math.clamp, math.floor

local base, gustiness, dayMul = 7, 0.25, 1
local dirX, dirZ = 1, 0 -- eased direction
-- the direction gust fronts travel along; it changes in steps with a
-- cross-fade, because turning it smoothly would slide the whole pattern
local patX, patZ = 1, 0
local oldX, oldZ, fade = 1, 0, 1
local camX, camZ = 0, 0

local function smooth(e0, e1, x)
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function diurnal(h)
	local d = CFG.Diurnal
	for i = 1, #d - 1 do
		if h >= d[i][1] and h <= d[i + 1][1] then
			local t = (h - d[i][1]) / (d[i + 1][1] - d[i][1])
			return d[i][2] + (d[i + 1][2] - d[i][2]) * t
		end
	end
	return 1
end

local function now()
	-- kept small so the noise keeps its precision
	return workspace:GetServerTimeNow() % 86400
end

-- The rhythm at signal time tt: 0 = dead calm .. 1 = the weather's average
-- wind .. above 1 in a gust.
local function rhythm(tt)
	local swell = noise(tt / CFG.SwellSeconds, 3.7, 0.2) * 2 -- about -1..1
	-- gusty weather has shorter, rarer lulls
	local edge = CFG.LullShare * (1 - gustiness) - 0.6 * gustiness - 0.2
	local windy = smooth(edge - 0.5, edge + 0.45, swell)
	local train = noise(tt / CFG.GustSeconds, 11.3, 5.1) * 2
	local gust = math.max(0, train) ^ 1.5 * CFG.GustPeak * (0.3 + 0.7 * gustiness)
	local flutter = noise(tt / 1.7, 2.2, 8.8) * CFG.Flutter
	return CFG.LullFloor + (1 - CFG.LullFloor) * windy * (1 + gust) + flutter * windy
end

local function sample(x, z, px, pz, t)
	local along = x * px + z * pz
	local across = x * -pz + z * px
	local ragged = noise(across * CFG.FrontPatch, along * CFG.FrontPatch * 0.3, 4.4) * 2 * CFG.FrontRagged
	return rhythm(t - along / CFG.FrontSpeed + ragged)
end

-- Wind speed (studs/s) at a spot.
function WindField.at(x, z, t)
	t = t or now()
	local r = sample(x, z, patX, patZ, t)
	if fade < 1 then
		r = sample(x, z, oldX, oldZ, t) * (1 - fade) + r * fade
	end
	return math.max(0, base * dayMul * r)
end

function WindField.vector(x, z)
	local s = WindField.at(x, z)
	return Vector3.new(dirX * s, 0, dirZ * s)
end

function WindField.direction()
	return dirX, dirZ
end

-- 0..1: how hard it is blowing at the camera compared with a strong wind.
function WindField.level()
	return clamp(WindField.at(camX, camZ) / 30, 0, 1)
end

-- The average the rhythm moves around (for anything that wants the mean).
function WindField.mean()
	return base * dayMul
end

function WindField.update(newBase, newGust, angleDeg, clock, dt, cx, cz)
	base, gustiness = newBase, clamp(newGust, 0, 1)
	dayMul = diurnal(clock % 24)
	camX, camZ = cx or camX, cz or camZ
	local a = math.rad(angleDeg)
	local tx, tz = math.cos(a), math.sin(a)
	-- ease the direction (shortest way round)
	local k = 1 - math.exp(-dt * 3 / CFG.TurnSeconds)
	local nx, nz = dirX + (tx - dirX) * k, dirZ + (tz - dirZ) * k
	local m = math.sqrt(nx * nx + nz * nz)
	if m < 1e-3 then
		nx, nz, m = -dirZ, dirX, 1 -- exactly opposite: start turning
	end
	dirX, dirZ = nx / m, nz / m
	-- fronts follow the eased direction in 15-degree steps, cross-faded
	if fade < 1 then
		fade = math.min(1, fade + dt / 12)
	elseif dirX * patX + dirZ * patZ < math.cos(math.rad(15)) then
		oldX, oldZ, fade = patX, patZ, 0
		local q = math.rad(floor(math.deg(math.atan2(dirZ, dirX)) / 15 + 0.5) * 15)
		patX, patZ = math.cos(q), math.sin(q)
	end
end

return WindField
]=====] wf.Parent=RS print("WIND installed WindField")
patch(RS:FindFirstChild("WeatherFX"),{{[=====[
	-- wind with gusts
	local gust = 1 + w.Gust * CFG.GustAmount * math.noise(t * CFG.GustSpeed, 0.5, 3.3)
	local veer = math.noise(t * CFG.GustSpeed * 0.5, 9.1, 1.7) * 0.25 * w.Gust
	local d = w.windDir
	local dir = Vector3.new(d.X * math.cos(veer) - d.Z * math.sin(veer), 0, d.X * math.sin(veer) + d.Z * math.cos(veer))
	wind = dir * w.Wind * math.max(0.2, gust)
	workspace.GlobalWind = wind

	local cam = cameraPos()]=====],[=====[
	-- wind: feed the shared field, then read it at the camera. The field gives
	-- the rhythm (lulls, gust trains, travelling fronts, calm nights).
	local cam = cameraPos()
	local clock = clockFn and clockFn() or 12
	local d = w.windDir
	WindField.update(w.Wind, w.Gust, math.deg(math.atan2(d.Z, d.X)), clock, dt, cam.X, cam.Z)
	wind = WindField.vector(cam.X, cam.Z)
	workspace.GlobalWind = wind
]=====]},{[=====[
	stepTrees(t)
	local clock = clockFn and clockFn() or 12
]=====],[=====[
	stepTrees(t, dt)
]=====]},{[=====[
local function stepTrees(t)
	local speed = wind.Magnitude
	if speed < 0.05 then return end
	local dir = wind.Unit
	local axis = Vector3.new(dir.Z, 0, -dir.X) -- horizontal, at right angles to the wind
	local k = speed / 10
	local n = 0
	for _, rec in pairs(swaying) do
		local s = math.sin(t * (1.1 + k * 0.4) + rec.phase) * 0.6 + math.sin(t * 2.3 + rec.phase * 1.7) * 0.4
]=====],[=====[
local function stepTrees(t, dt)
	local dx, dz = WindField.direction()
	local axis = Vector3.new(dz, 0, -dx) -- horizontal, at right angles to the wind
	local follow = 1 - math.exp(-dt / CFG.TreeLag)
	local n = 0
	for _, rec in pairs(swaying) do
		-- each tree feels the wind where it stands, a moment late (a crown is heavy)
		local p = rec.pivot.Position
		local target = WindField.at(p.X, p.Z) / 10
		rec.k = (rec.k or target) + (target - (rec.k or target)) * follow
		local k = rec.k
		local s = math.sin(t * 1.3 + rec.phase) * 0.6 + math.sin(t * 2.3 + rec.phase * 1.7) * 0.4
]=====]},{[=====[
	TreeStormMax = 7, -- degrees cap]=====],[=====[
	TreeStormMax = 7, -- degrees cap
	TreeLag = 0.8, -- seconds a tree takes to answer a change in the wind]=====]},{[=====[
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))]=====],[=====[
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))]=====]},{[=====[
set("Wind", math.clamp(wind.Magnitude / 30, 0, 1))]=====],[=====[
set("Wind", WindField.level())]=====]}},"WindField.update")
patch(SSS:FindFirstChild("WeatherService"),{{[=====[
	local ang = (ReplicatedStorage:GetAttribute("W_WindAngle") or 20) + rng:NextNumber(-CFG.WindTurn, CFG.WindTurn)
]=====],[=====[
	local ang = CFG.Prevailing + (CFG.Veer[name] or 0) + rng:NextNumber(-CFG.VeerJitter, CFG.VeerJitter)
]=====]},{[=====[
	WindTurn = 50, -- most degrees the wind turns at a change of state]=====],[=====[
	Prevailing = 20, -- degrees the wind usually blows towards (0 = east/+X, 90 = south/+Z)
	-- the wind veers from the prevailing direction as the weather turns bad and comes back after
	Veer = { Clear = 0, Cloudy = 12, Overcast = 28, Rain = 45, Storm = 70, Fog = -10 },
	VeerJitter = 8, -- random degrees either way so no two fronts are identical]=====]}},"VeerJitter")
patch(RS:FindFirstChild("GrassSystem"),{{[=====[
	WindMax = 2.0, -- strongest wind multiplier (storms bend the grass far over)
	FlowerChance = 0.045, -- share of blades that carry a flower head]=====],[=====[
	WindMax = 2.0, -- strongest wind multiplier (storms bend the grass far over)
	WindMin = 0.06, -- weakest (a lull: the grass stands almost still)
	FarFrames = 8, -- far chunks follow the wind once every this many frames
	FlowerChance = 0.045, -- share of blades that carry a flower head]=====]},{[=====[

local function windVector()]=====],[=====[

-- The shared wind field (ReplicatedStorage.WindField), when the weather system
-- is installed: it gives every spot its own wind, so gusts cross the grass as
-- moving fronts. Without it the grass falls back to workspace.GlobalWind.
local WindField
local function windField()
	if WindField == nil then
		local m = ReplicatedStorage:FindFirstChild("WindField")
		local ok, mod = pcall(function() return m and require(m) end)
		WindField = ok and mod or false
	end
	return WindField
end

local function strengthOf(speed)
	return math.clamp(speed / CFG.WindFull, CFG.WindMin, CFG.WindMax)
end

-- Wind strength at a chunk: at its upwind and downwind edges, so blades in
-- between can be blended and a front moves smoothly through the chunk.
local function chunkWind(data, ws, wx, wz)
	local F = windField()
	if not F then return ws, ws end
	local h = CFG.ChunkSize / 2
	return strengthOf(F.at(data.x - wx * h, data.z - wz * h)), strengthOf(F.at(data.x + wx * h, data.z + wz * h))
end

local function windVector()]=====]},{[=====[
local function windVector()
	local w = workspace.GlobalWind]=====],[=====[
local function windVector()
	local F = windField()
	if F then
		local here = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
		local dx, dz = F.direction()
		return strengthOf(F.at(here.X, here.Z)), dx, dz
	end
	local w = workspace.GlobalWind]=====]},{[=====[
	-- strength: 1 at CFG.WindFull studs/s (WeatherFX sets GlobalWind from the weather)
	local strength = math.clamp(speed / CFG.WindFull, 0.2, CFG.WindMax)
	return strength, flat.X / speed, flat.Z / speed]=====],[=====[
	-- strength: 1 at CFG.WindFull studs/s (WeatherFX sets GlobalWind from the weather)
	local strength = strengthOf(speed)
	return strength, flat.X / speed, flat.Z / speed]=====]},{[=====[
	end
	chunks[k] = { data = data, n = count, lod = lod, settled = true, skip = 0 }
end]=====],[=====[
	end
	chunks[k] = { data = data, n = count, lod = lod, settled = true, skip = count % 8 }
end]=====]},{[=====[
	local t = now
	local sway = CFG.WindSway * RAD * ws
	local gustA = CFG.GustStrength * RAD * ws
	local speed = CFG.WindSpeed * (0.6 + 0.4 * ws)
	local drift = t * CFG.GustSpeed]=====],[=====[
	local t = now
	-- per unit of wind strength; each chunk scales these by its own wind
	local sway = CFG.WindSway * RAD
	local gustA = CFG.GustStrength * RAD
	-- a fixed ripple speed: scaling it by the wind made every blade's phase jump
	-- whenever the wind changed, which read as random twitching
	local speed = CFG.WindSpeed
	local size16 = 1 / CFG.ChunkSize
	local drift = t * CFG.GustSpeed]=====]},{[=====[
			if rate == 0 then
				if not ch.settled then
					-- left the animated ring: come to rest once
					for i = 1, count do]=====],[=====[
			if rate == 0 then
				-- far chunks: no ripple, but they still lean with the wind that is
				-- over them, a few chunks per frame, so you see a gust coming
				ch.skip += 1
				if not ch.settled or ch.skip >= CFG.FarFrames then
					ch.skip = 0
					local wa, wb = chunkWind(data, ws, wx, wz)
					local wl = (wa + wb) / 2
					for i = 1, count do]=====]},{[=====[
						n += 1
						local cf = restCFrame(b, ws, wx, wz)
						movedParts[n] = b.part]=====],[=====[
						n += 1
						local cf = restCFrame(b, wl, wx, wz)
						movedParts[n] = b.part]=====]},{[=====[
					local outC = 1 - exp(-CFG.PushOut * cdt)
					-- pushers near this chunk only]=====],[=====[
					local outC = 1 - exp(-CFG.PushOut * cdt)
					local wa, wb = chunkWind(data, ws, wx, wz)
					local alongMid = data.x * wx + data.z * wz
					-- pushers near this chunk only]=====]},{[=====[
						local along = bp.X * wx + bp.Z * wz
						local s = 0.55 + 0.45 * sin(t * speed + b.phase * 0.35 + along * wave)
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)]=====],[=====[
						local along = bp.X * wx + bp.Z * wz
						-- minus: the ripple runs downwind (it used to run into the wind)
						local s = 0.55 + 0.45 * sin(t * speed + b.phase * 0.35 - along * wave)
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)]=====]},{[=====[
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)
						local lean = sway * s + gustA * max(0, g * 1.6)
						-- flutter: a small fast wobble across the wind]=====],[=====[
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)
						-- this blade's wind: between the chunk's upwind and downwind edges
						local f = (along - alongMid) * size16 + 0.5
						local wl = wa + (wb - wa) * (f < 0 and 0 or (f > 1 and 1 or f))
						local lean = (sway * s + gustA * max(0, g * 1.6)) * wl
						-- flutter: a small fast wobble across the wind]=====]},{[=====[
						-- flutter: a small fast wobble across the wind
						local flutter = sin(t * 6.3 + b.phase) * 0.05 * ws
						local ax = wx * lean - wz * flutter]=====],[=====[
						-- flutter: a small fast wobble across the wind
						local flutter = sin(t * 6.3 + b.phase) * 0.05 * wl
						local ax = wx * lean - wz * flutter]=====]},{[=====[
									local q = dist / ps.r
									local f = 1 - q * q -- soft falloff: the outer ring still leans
									if f > target then]=====],[=====[
									local q = dist / ps.r
									local fl = 1 - q * q -- soft falloff: the outer ring still leans
									if f > target then]=====]}},"chunkWind")
if #problems>0 then warn("WIND problems: "..table.concat(problems,"; ")) else print("WIND done") end
