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
local g=RS:FindFirstChild("GrassSystem")
if not g then table.insert(problems,"GrassSystem missing")
elseif g.Source:find("chunkWind",1,true) then print("WIND GrassSystem already patched")
elseif #g.Source~=23906 then table.insert(problems,"GrassSystem differs from the expected version ("..#g.Source.." chars, expected 23906); left alone")
else g.Source=[=====[
-- Elysium: Ringbearers — grass that sways in the wind and parts when walked through
-- Put this ModuleScript in ReplicatedStorage, named "GrassSystem".
-- Started by StarterPlayerScripts.GrassClient. Client only: every player
-- grows their own grass, so it costs the server and the network nothing.
--
-- How it works
--   * The world around the camera is split into square chunks (CFG.ChunkSize).
--     Chunks within CFG.Radius get grass; chunks that fall out of range give
--     their blades back to a pool, so the part count stays flat while you travel.
--   * A chunk's blades are placed once by raycasting down onto the ground and
--     remembered, so walking back is free. Grass grows on Grass / LeafyGrass
--     material and on green ground parts (the low-poly map paints grass green).
--     Steep slopes, roads, floors and anything tagged or attributed NoGrass are
--     skipped. Blades take the colour of the ground they stand on.
--   * Each blade is one thin WedgePart (a triangle seen from the side). Blades
--     are anchored, have no collision, no queries, no touch and no shadow, and
--     all of them are moved with one workspace:BulkMoveTo call per frame.
--   * Wind: workspace.GlobalWind if it is set, otherwise CFG.Wind. A travelling
--     sine wave plus slow noise gusts that roll across the field.
--   * Walking: every character (players, NPCs, horses: any model with a
--     Humanoid) pushes blades within CFG.PushRadius away from it. Blades fold
--     fast and spring back slowly, so a trail stays behind you for a moment.
--   * Cost control: chunks near you animate every frame, mid-range chunks every
--     other frame, far chunks hold still at their rest lean. Blade count, range
--     and animation range follow Roblox's graphics quality (Low/Medium/High),
--     or GrassSystem.setQuality(name).
--
-- Tuning lives in CFG and QUALITY below. GrassSystem.stats() returns the
-- live blade count and the average milliseconds per frame.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))

local Grass = {}

local CFG = {
	ChunkSize = 16, -- studs per chunk side
	ChunksPerFrame = 2, -- most chunks grown per frame (spreads raycasts out)
	Height = { 1.0, 2.3 }, -- blade height range
	Width = { 0.35, 0.65 }, -- blade width range
	Thickness = 0.06,
	MaxSlope = 0.72, -- surface normal Y below this: too steep for grass
	Wind = Vector3.new(1, 0, 0.35), -- used when workspace.GlobalWind is zero
	WindSway = 13, -- degrees of steady lean and sway
	WindSpeed = 1.7, -- sway speed
	WindWave = 0.12, -- how tightly the sway wave travels across the field
	GustStrength = 16, -- extra degrees in a gust
	GustScale = 0.018, -- gust patch size (smaller = bigger patches)
	GustSpeed = 6, -- studs per second the gust pattern drifts downwind
	PushRadius = 3.6, -- studs around a character's feet that part the grass
	PushAngle = 72, -- degrees a blade folds right under a foot
	PushIn = 20, -- fold speed (higher = snappier)
	PushOut = 1.9, -- spring-back speed (lower = longer trail)
	FarPushRange = 6, -- vertical studs between feet and ground that still count
	WindFull = 16, -- workspace.GlobalWind speed (studs/s) that counts as a full wind
	WindMax = 2.0, -- strongest wind multiplier (storms bend the grass far over)
	WindMin = 0.06, -- weakest (a lull: the grass stands almost still)
	FarFrames = 8, -- far chunks follow the wind once every this many frames
	FlowerChance = 0.045, -- share of blades that carry a flower head
	FlowerSize = 0.42,
	FlowerColors = {
		Color3.fromRGB(246, 232, 120), -- buttercup
		Color3.fromRGB(250, 250, 244), -- daisy
		Color3.fromRGB(196, 140, 230), -- violet
		Color3.fromRGB(236, 120, 150), -- campion
		Color3.fromRGB(130, 170, 240), -- cornflower
	},
}

-- Grass quality presets. Radius = how far grass grows; Blades = per chunk on
-- full grass ground; Anim = full-rate animation range; Anim2 = half-rate range.
local QUALITY = {
	Low = { Radius = 80, Blades = 55, Anim = 18, Anim2 = 30 },
	Medium = { Radius = 112, Blades = 85, Anim = 24, Anim2 = 42 },
	High = { Radius = 144, Blades = 120, Anim = 30, Anim2 = 54 },
}

local GREEN_MATERIALS = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
local Q = QUALITY.Medium
local folder -- workspace.ClientGrass
local pool = {} -- spare blade parts
local flowerPool = {} -- spare flower heads
local chunks = {} -- [key] = chunk (live)
local cache = {} -- [key] = blade data (placed once, kept)
local pushers = {} -- HumanoidRootParts that bend grass
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local started = false
local frame = 0
local stepTimes, stepCount = 0, 0
local lastStats = { blades = 0, chunks = 0, ms = 0 }

local function key(cx, cz)
	return cx .. "," .. cz
end

---------------------------------------------------------------------------
-- Blade parts
---------------------------------------------------------------------------
local template = Instance.new("WedgePart")
template.Name = "Blade"
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.Massless = true
template.Material = Enum.Material.SmoothPlastic
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth
template.Locked = true

local function takePart()
	local p = table.remove(pool)
	if not p then
		p = template:Clone()
	end
	return p
end

local function givePart(p)
	p.Parent = nil
	table.insert(pool, p)
end

local flowerTemplate = Instance.new("Part")
flowerTemplate.Name = "Flower"
flowerTemplate.Anchored = true
flowerTemplate.CanCollide = false
flowerTemplate.CanQuery = false
flowerTemplate.CanTouch = false
flowerTemplate.CastShadow = false
flowerTemplate.Massless = true
flowerTemplate.Material = Enum.Material.SmoothPlastic
flowerTemplate.Locked = true
-- a flower head sits on the blade tip, turned onto a corner like the map's flowers
local FLOWER_TIP = CFrame.Angles(math.rad(45), 0, math.rad(45))

local function takeFlower()
	return table.remove(flowerPool) or flowerTemplate:Clone()
end

local function giveFlower(p)
	p.Parent = nil
	table.insert(flowerPool, p)
end

---------------------------------------------------------------------------
-- Where grass grows
---------------------------------------------------------------------------
local function isGreen(c)
	-- the low-poly map paints grass in greens; roads, rock and wood are not
	return c.G > c.R * 1.08 and c.G > c.B * 1.15 and c.G > 0.25
end

local function noGrass(inst)
	local node = inst
	while node and node ~= workspace do
		if node:GetAttribute("NoGrass") or CollectionService:HasTag(node, "NoGrass") then return true end
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return true end
		node = node.Parent
	end
	return false
end

local terrainGrass
local function groundAt(x, z, topY)
	local hit = workspace:Raycast(Vector3.new(x, topY, z), Vector3.new(0, -600, 0), rayParams)
	if not hit then return nil, false end
	if hit.Normal.Y < CFG.MaxSlope then return nil, true end
	local inst = hit.Instance
	local color
	if inst:IsA("Terrain") then
		if not GREEN_MATERIALS[hit.Material] then return nil, true end
		terrainGrass = terrainGrass or workspace.Terrain:GetMaterialColor(Enum.Material.Grass)
		color = terrainGrass
	elseif inst:IsA("BasePart") then
		if inst.Transparency > 0.5 then return nil, true end
		if not (GREEN_MATERIALS[hit.Material] or isGreen(inst.Color)) then return nil, true end
		if noGrass(inst) then return nil, true end
		color = inst.Color
	else
		return nil, true
	end
	return hit.Position, true, color
end

-- Places a chunk's blades once. Returns nil to try again later when nothing
-- under it has loaded yet (streaming).
local function growChunk(cx, cz, topY)
	local size = CFG.ChunkSize
	local rng = Random.new(cx * 73856093 + cz * 19349663)
	local x0, z0 = cx * size, cz * size
	local data = { n = 0, x = x0 + size / 2, z = z0 + size / 2 }
	local anyGround = false
	for _ = 1, Q.Blades do
		local x = x0 + rng:NextNumber() * size
		local z = z0 + rng:NextNumber() * size
		-- random numbers are drawn whether or not the blade lands, so a chunk
		-- grows the same blades every time
		local h = CFG.Height[1] + (CFG.Height[2] - CFG.Height[1]) * rng:NextNumber() ^ 1.4
		local w = CFG.Width[1] + (CFG.Width[2] - CFG.Width[1]) * rng:NextNumber()
		local yaw = rng:NextNumber() * math.pi * 2
		local phase = rng:NextNumber() * math.pi * 2
		local shade = 0.86 + rng:NextNumber() * 0.26
		local warm = rng:NextNumber()
		local flowerRoll = rng:NextNumber()
		local flowerColor = Theme.worldTone(CFG.FlowerColors[rng:NextInteger(1, #CFG.FlowerColors)])
		local pos, solid, ground = groundAt(x, z, topY)
		anyGround = anyGround or solid
		if pos then
			local n = data.n + 1
			data.n = n
			-- blades a little lighter and yellower than the ground, varied
			local c = ground:Lerp(Color3.fromRGB(190, 200, 110), 0.04 + warm * 0.14)
			c = Color3.new(math.min(1, c.R * shade), math.min(1, c.G * shade), math.min(1, c.B * shade))
			data[n] = {
				pos = pos - Vector3.new(0, 0.15, 0), -- root slightly into the ground
				yaw = CFrame.Angles(0, yaw, 0),
				h = h,
				w = w,
				lift = CFrame.new(0, h / 2, 0),
				color = c,
				ground = ground, -- far blades fade into this so the edge melts away
				phase = phase,
				flower = flowerRoll < CFG.FlowerChance and flowerColor or nil,
				push = 0,
				pushX = 0,
				pushZ = 0,
			}
		end
	end
	if not anyGround then return nil end
	return data
end

---------------------------------------------------------------------------
-- Motion
---------------------------------------------------------------------------
local RAD = math.pi / 180
local sin, max, exp, sqrt, noise = math.sin, math.max, math.exp, math.sqrt, math.noise
local fromAxisAngle = CFrame.fromAxisAngle
local UP = Vector3.yAxis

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

local function windVector()
	local F = windField()
	if F then
		local here = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.zero
		local dx, dz = F.direction()
		return strengthOf(F.at(here.X, here.Z)), dx, dz
	end
	local w = workspace.GlobalWind
	if w.Magnitude < 0.05 then w = CFG.Wind end
	local flat = Vector3.new(w.X, 0, w.Z)
	local speed = flat.Magnitude
	if speed < 1e-3 then return 1, 0, 0 end
	-- strength: 1 at CFG.WindFull studs/s (WeatherFX sets GlobalWind from the weather)
	local strength = strengthOf(speed)
	return strength, flat.X / speed, flat.Z / speed
end

-- Bend one blade: lean angles along X and Z combined into a single tilt about
-- the horizontal axis at right angles to the lean.
local function bladeCFrame(b, ax, az)
	local mag = sqrt(ax * ax + az * az)
	local base = CFrame.new(b.pos)
	if mag < 1e-4 then
		return base * b.yaw * b.lift
	end
	local axis = Vector3.new(az / mag, 0, -ax / mag) -- UP x lean direction
	return base * fromAxisAngle(axis, mag) * b.yaw * b.lift
end

local function restCFrame(b, ws, wx, wz)
	local lean = CFG.WindSway * 0.55 * ws * RAD
	return bladeCFrame(b, wx * lean, wz * lean)
end

---------------------------------------------------------------------------
-- Chunks
---------------------------------------------------------------------------
-- Level of detail by distance, so the grass thins and shortens towards the
-- edge of its range instead of stopping at a hard circle.
-- Each band keeps fewer, shorter blades and tints them towards the ground
-- colour, and the outermost bands drop flowers, so the field feathers out.
local LOD = {
	{ upTo = 0.34, keep = 1, height = 1, tint = 0 },
	{ upTo = 0.5, keep = 0.78, height = 0.92, tint = 0.12 },
	{ upTo = 0.66, keep = 0.52, height = 0.8, tint = 0.3 },
	{ upTo = 0.82, keep = 0.3, height = 0.66, tint = 0.5, noFlowers = true },
	{ upTo = 9, keep = 0.15, height = 0.52, tint = 0.72, noFlowers = true },
}
-- The edge is not a perfect circle: each chunk's distance is stretched or
-- shrunk a little by smooth noise, so the outline wanders like a real meadow.
local EDGE_WOBBLE = 0.22
local function edgeDistance(d, cx, cz)
	return d * (1 - EDGE_WOBBLE * math.clamp(math.noise(cx * 0.21, cz * 0.21, 3.7) * 1.6, -1, 1))
end
local function lodFor(d)
	local f = d / Q.Radius
	for i, l in ipairs(LOD) do
		if f <= l.upTo then return i end
	end
	return #LOD
end

local function showChunk(k, data, ws, wx, wz, lod)
	local l = LOD[lod]
	local count = math.floor(data.n * l.keep + 0.5)
	local parts, cfs = table.create(count), table.create(count)
	for i = 1, count do
		local b = data[i]
		local p = takePart()
		local h = b.h * l.height
		p.Size = Vector3.new(CFG.Thickness, h, b.w)
		p.Color = (l.tint > 0 and b.ground) and b.color:Lerp(b.ground, l.tint) or b.color
		b.lift = CFrame.new(0, h / 2, 0)
		b.part = p
		b.push, b.pushX, b.pushZ = 0, 0, 0
		parts[i] = p
		cfs[i] = restCFrame(b, ws, wx, wz)
	end
	local nb = count
	for i = 1, count do
		local b = data[i]
		if b.flower and not l.noFlowers then
			local f = takeFlower()
			f.Size = Vector3.new(CFG.FlowerSize, CFG.FlowerSize, CFG.FlowerSize)
			f.Color = b.flower
			b.fpart = f
			b.tip = CFrame.new(0, b.h * LOD[lod].height / 2, 0) * FLOWER_TIP
			nb += 1
			parts[nb] = f
			cfs[nb] = cfs[i] * b.tip
		end
	end
	if nb > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for i = 1, nb do
		parts[i].Parent = folder
	end
	chunks[k] = { data = data, n = count, lod = lod, settled = true, skip = count % 8 }
end

local function hideChunk(k)
	local ch = chunks[k]
	if not ch then return end
	for i = 1, ch.n do
		local b = ch.data[i]
		if b.part then
			givePart(b.part)
			b.part = nil
		end
		if b.fpart then
			giveFlower(b.fpart)
			b.fpart = nil
		end
	end
	chunks[k] = nil
end

local function clearAll()
	for k in pairs(chunks) do hideChunk(k) end
	table.clear(cache)
end

---------------------------------------------------------------------------
-- Who bends grass
---------------------------------------------------------------------------
local extraRoots = {}
local function scanCharacters()
	table.clear(extraRoots)
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and not Players:GetPlayerFromCharacter(m) then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local root = hum and (m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart)
			if root then table.insert(extraRoots, root) end
		end
	end
	-- anything else can join with the GrassPusher tag (a cart, a boulder)
	for _, p in ipairs(CollectionService:GetTagged("GrassPusher")) do
		if p:IsA("BasePart") then table.insert(extraRoots, p) end
	end
end

local function gatherPushers(center, range)
	table.clear(pushers)
	local function add(root)
		if root and root.Parent then
			local p = root.Position
			if (Vector3.new(p.X - center.X, 0, p.Z - center.Z)).Magnitude < range then
				-- feet, not hips: a character's root sits ~3 studs up
				local size = root.Size
				local r = CFG.PushRadius * math.clamp(max(size.X, size.Z) / 2, 1, 3)
				table.insert(pushers, { x = p.X, y = p.Y - size.Y / 2 - 2, z = p.Z, r = r })
			end
		end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local c = plr.Character
		add(c and c:FindFirstChild("HumanoidRootPart"))
	end
	for _, r in ipairs(extraRoots) do add(r) end
end

---------------------------------------------------------------------------
-- Centre of the grass: your character, else the title-menu focus, else the camera
---------------------------------------------------------------------------
local function centre()
	local plr = Players.LocalPlayer
	local c = plr and plr.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then return root.Position end
	local focus = ReplicatedStorage:GetAttribute("MenuFocus")
	if typeof(focus) == "Vector3" then return focus end
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local movedParts, movedCFrames = {}, {}

local function step(dt)
	local t0 = os.clock()
	frame += 1
	local now = os.clock()
	local here = centre()
	local size = CFG.ChunkSize
	local ccx, ccz = math.floor(here.X / size), math.floor(here.Z / size)
	local reach = math.ceil(Q.Radius * (1 + EDGE_WOBBLE) / size)
	local ws, wx, wz = windVector()

	-- 1. grow missing chunks, nearest first, a few per frame
	local want = {}
	for dx = -reach, reach do
		for dz = -reach, reach do
			local cx, cz = ccx + dx, ccz + dz
			local mx, mz = (cx + 0.5) * size - here.X, (cz + 0.5) * size - here.Z
			local d = edgeDistance(sqrt(mx * mx + mz * mz), cx, cz)
			if d <= Q.Radius then
				local k = key(cx, cz)
				want[k] = true
				local ch = chunks[k]
				if not ch then
					table.insert(want, { k = k, cx = cx, cz = cz, d = d })
				else
					local lod = lodFor(d)
					if ch.lod ~= lod then
						-- crossed into another detail band: rebuild in place
						hideChunk(k)
						showChunk(k, ch.data, ws, wx, wz, lod)
					end
				end
			end
		end
	end
	if #want > 0 then
		table.sort(want, function(a, b) return a.d < b.d end)
		local grown = 0
		for _, w in ipairs(want) do
			if grown >= CFG.ChunksPerFrame then break end
			local data = cache[w.k]
			if data == nil or (data.retryAt and now >= data.retryAt) then
				data = growChunk(w.cx, w.cz, here.Y + 120) or { n = 0, retryAt = now + 2, empty = true }
				cache[w.k] = data
				grown += 1
			elseif not data.empty then
				grown += 0.34 -- showing a remembered chunk is cheaper than growing one
			end
			if not data.empty then
				showChunk(w.k, data, ws, wx, wz, lodFor(w.d))
			end
		end
	end
	-- 2. drop chunks out of range
	for k in pairs(chunks) do
		if not want[k] then hideChunk(k) end
	end

	-- 3. animate
	gatherPushers(here, Q.Anim2 + 8)
	local t = now
	-- per unit of wind strength; each chunk scales these by its own wind
	local sway = CFG.WindSway * RAD
	local gustA = CFG.GustStrength * RAD
	-- a fixed ripple speed: scaling it by the wind made every blade's phase jump
	-- whenever the wind changed, which read as random twitching
	local speed = CFG.WindSpeed
	local size16 = 1 / CFG.ChunkSize
	local drift = t * CFG.GustSpeed
	local gs = CFG.GustScale
	local wave = CFG.WindWave
	local pushMax = CFG.PushAngle * RAD
	local inK = 1 - exp(-CFG.PushIn * dt)
	local n = 0
	local blades = 0
	for _, ch in pairs(chunks) do
		local data = ch.data
		local count = ch.n
		blades += count
		if count > 0 then
			local dx, dz = data.x - here.X, data.z - here.Z
			local d = sqrt(dx * dx + dz * dz)
			local rate = d < Q.Anim and 1 or (d < Q.Anim2 and 2 or 0)
			if rate == 0 then
				-- far chunks: no ripple, but they still lean with the wind that is
				-- over them, a few chunks per frame, so you see a gust coming
				ch.skip += 1
				if not ch.settled or ch.skip >= CFG.FarFrames then
					ch.skip = 0
					local wa, wb = chunkWind(data, ws, wx, wz)
					local wl = (wa + wb) / 2
					for i = 1, count do
						local b = data[i]
						b.push = 0
						n += 1
						local cf = restCFrame(b, wl, wx, wz)
						movedParts[n] = b.part
						movedCFrames[n] = cf
						if b.fpart then
							n += 1
							movedParts[n] = b.fpart
							movedCFrames[n] = cf * b.tip
						end
					end
					ch.settled = true
				end
			else
				ch.skip += 1
				if ch.skip >= rate then
					ch.skip = 0
					ch.settled = false
					local cdt = dt * rate
					local inC = rate == 1 and inK or (1 - exp(-CFG.PushIn * cdt))
					local outC = 1 - exp(-CFG.PushOut * cdt)
					local wa, wb = chunkWind(data, ws, wx, wz)
					local alongMid = data.x * wx + data.z * wz
					-- pushers near this chunk only
					local near = nil
					local half = size * 0.75
					local cxm, czm = data.x, data.z
					for _, ps in ipairs(pushers) do
						if math.abs(ps.x - cxm) < half + ps.r and math.abs(ps.z - czm) < half + ps.r then
							near = near or {}
							table.insert(near, ps)
						end
					end
					for i = 1, count do
						local b = data[i]
						local bp = b.pos
						-- wind: steady lean + travelling sway + rolling gusts
						local along = bp.X * wx + bp.Z * wz
						-- minus: the ripple runs downwind (it used to run into the wind)
						local s = 0.55 + 0.45 * sin(t * speed + b.phase * 0.35 - along * wave)
						local g = noise(bp.X * gs - drift * wx * gs, bp.Z * gs - drift * wz * gs, 0.5)
						-- this blade's wind: between the chunk's upwind and downwind edges
						local f = (along - alongMid) * size16 + 0.5
						local wl = wa + (wb - wa) * (f < 0 and 0 or (f > 1 and 1 or f))
						local lean = (sway * s + gustA * max(0, g * 1.6)) * wl
						-- flutter: a small fast wobble across the wind
						local flutter = sin(t * 6.3 + b.phase) * 0.05 * wl
						local ax = wx * lean - wz * flutter
						local az = wz * lean + wx * flutter
						-- feet
						local target, tx, tz = 0, 0, 0
						if near then
							for _, ps in ipairs(near) do
								local ox, oz = bp.X - ps.x, bp.Z - ps.z
								local dd = ox * ox + oz * oz
								if dd < ps.r * ps.r and math.abs(bp.Y - ps.y) < CFG.FarPushRange then
									local dist = sqrt(dd)
									local q = dist / ps.r
									local fl = 1 - q * q -- soft falloff: the outer ring still leans
									if f > target then
										target = f
										if dist > 1e-3 then
											tx, tz = ox / dist, oz / dist
										else
											tx, tz = wx, wz
										end
									end
								end
							end
						end
						if target > b.push then
							b.push += (target - b.push) * inC
							b.pushX, b.pushZ = tx, tz
						else
							b.push += (target - b.push) * outC
						end
						if b.push > 0.002 then
							local pa = b.push * pushMax
							-- a folded blade barely feels the wind
							local keep = 1 - b.push * 0.85
							ax = ax * keep + b.pushX * pa
							az = az * keep + b.pushZ * pa
						end
						n += 1
						local cf = bladeCFrame(b, ax, az)
						movedParts[n] = b.part
						movedCFrames[n] = cf
						if b.fpart then
							n += 1
							movedParts[n] = b.fpart
							movedCFrames[n] = cf * b.tip
						end
					end
				end
			end
		end
	end
	if n > 0 then
		-- trim leftovers from a bigger frame
		for i = n + 1, #movedParts do
			movedParts[i] = nil
			movedCFrames[i] = nil
		end
		workspace:BulkMoveTo(movedParts, movedCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	stepTimes += os.clock() - t0
	stepCount += 1
	if stepCount >= 120 then
		local count = 0
		for _ in pairs(chunks) do count += 1 end
		lastStats = { blades = blades, chunks = count, ms = stepTimes / stepCount * 1000 }
		folder:SetAttribute("Blades", blades)
		folder:SetAttribute("StepMs", math.floor(lastStats.ms * 100) / 100)
		stepTimes, stepCount = 0, 0
	end
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------
local function autoQuality()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or level == 0 then return "Medium" end -- 0 = Automatic
	if level <= 3 then return "Low" end
	if level <= 7 then return "Medium" end
	return "High"
end

function Grass.setQuality(name)
	local q = QUALITY[name]
	if not q or q == Q then return end
	Q = q
	if started then clearAll() end
	if folder then folder:SetAttribute("Quality", name) end
end

function Grass.stats()
	return lastStats
end

function Grass.config()
	return CFG, QUALITY
end

function Grass.start()
	if started then return end
	started = true
	folder = workspace:FindFirstChild("ClientGrass") or Instance.new("Folder")
	folder.Name = "ClientGrass"
	folder.Parent = workspace
	rayParams.FilterDescendantsInstances = { folder }
	Grass.setQuality(autoQuality())
	folder:SetAttribute("Quality", autoQuality())

	-- characters never count as ground
	local function refreshFilter()
		local list = { folder }
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(list, plr.Character) end
		end
		rayParams.FilterDescendantsInstances = list
	end
	refreshFilter()
	task.spawn(function()
		while started do
			refreshFilter()
			scanCharacters()
			task.wait(1)
		end
	end)

	pcall(function()
		local settingsObj = UserSettings():GetService("UserGameSettings")
		settingsObj:GetPropertyChangedSignal("SavedQualityLevel"):Connect(function()
			Grass.setQuality(autoQuality())
		end)
	end)

	RunService:BindToRenderStep("ElysiumGrass", Enum.RenderPriority.Camera.Value + 1, step)
end

function Grass.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumGrass")
	clearAll()
end

return Grass
]=====] print("WIND replaced GrassSystem") end
if #problems>0 then warn("WIND problems: "..table.concat(problems,"; ")) else print("WIND done") end
