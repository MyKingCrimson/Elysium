--!strict
-- Purpose: the one source of fog on this client. Decides Atmosphere Density, Haze, Offset and
--   StartDistance from a few named looks blended by weather, dawn dew and tagged fog zones; drives GroundMist.
-- Dependencies: WorldTime, WeatherData, ElysiumTheme (fog tints), QualityService, GroundMist.
-- Public: start(), stop(), atmosphere() -> FogState, state() -> debug table, Looks, CFG.
--
-- Why looks instead of sums: the old fog added six inputs together (base, palette, season,
-- weather, dawn fog, look-up) and the Fog weather reached Density 0.68 / Haze 4.3. Here a
-- weather state names a look, looks blend into each other, and only dawn dew and zones move
-- away from it. SkySystem asks atmosphere() each frame and adds its own night/season shading
-- and look-up thinning; colours stay with the sky.
--
-- Fog zones (placed by the map): a Part (Block or Ball) tagged "FogZone", kept in
-- Workspace.FogZones (Model, ModelStreamingMode Persistent). Attributes:
--   FogLook   name in Looks (Valley, River, Marsh, FogWall, Clear, AshRoof, Cave)
--   When      "Always" (default), "Dawn", "Night", "Wet" (after rain)
--   Strength  0..1, default 1
--   FeatherIn studs inside the edge over which the zone fades in (default CFG.FeatherIn)
--   FeatherOut studs outside the edge where it already starts (default 0)
--   Priority  integer; higher zones are applied last (a Clear city inside a FogWall)
--   Mist      0..1, overrides the look's ground mist

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService"))
local GroundMist = require(ReplicatedStorage:WaitForChild("GroundMist"))

export type Look = {
	Density: number, -- Atmosphere.Density: how much the far land is hidden
	Haze: number, -- Atmosphere.Haze: milkiness of the horizon and sky
	Offset: number, -- Atmosphere.Offset: low = far land melts into the sky
	Start: number, -- Atmosphere.StartDistance in studs: clear air around the player
	Tint: number, -- 0..1 how far the fog takes the design system's fog tint over the sky's horizon colour
	Mist: number, -- 0..1 ground mist (GroundMist budget share)
}

export type FogState = {
	Density: number,
	Haze: number,
	Offset: number,
	StartDistance: number,
	Color: Color3,
	Tint: number,
	Thick: number, -- 0 clear .. 1 thick fog (dims the sun and moon discs)
}

local FogService = {}

local function look(d: number, h: number, o: number, s: number, t: number, m: number): Look
	return { Density = d, Haze = h, Offset = o, Start = s, Tint = t, Mist = m }
end

-- Starting values, to be tuned in the place. Tuned against the painted skies: haze stays
-- low on fair days so the painting shows; density hides only the far land.
local Looks: { [string]: Look } = {
	--           Density Haze Offset Start Tint Mist
	-- weather (WeatherData state names). Haze stays low: the painted skies already show the weather.
	Clear = look(0.22, 0.15, 0.2, 320, 0, 0), -- also the zone look inside a FogWall
	Cloudy = look(0.24, 0.22, 0.2, 280, 0.05, 0),
	Overcast = look(0.28, 0.32, 0.16, 220, 0.15, 0),
	Rain = look(0.33, 0.45, 0.12, 150, 0.25, 0.1),
	Storm = look(0.38, 0.55, 0.1, 110, 0.3, 0.1),
	Fog = look(0.4, 1.0, 0.08, 60, 0.5, 0.7), -- the Fog weather: a soft mist day, not a wall
	-- time of day (thickens the weather's look, never thins it)
	Dawn = look(0.25, 0.35, 0.14, 240, 0.2, 0.12), -- an ordinary dawn: a little milkier, wisps by water
	Dew = look(0.36, 0.9, 0.08, 80, 0.5, 1), -- the morning after rain: low mist over the fields
	-- zones (placed by the map)
	Valley = look(0.36, 1.0, 0.08, 50, 0.45, 0.6),
	River = look(0.32, 0.8, 0.1, 70, 0.4, 0.5),
	Marsh = look(0.42, 1.4, 0.06, 40, 0.55, 0.8),
	FogWall = look(0.75, 3.0, 0, 0, 0.8, 0.8), -- Kairos: a wall you pass through
	AshRoof = look(0.5, 2.5, 0.05, 30, 0.7, 0), -- under the Sunless Sea's ash
	Cave = look(0.3, 0, 0, 40, 0.6, 0), -- no sky underground: dark close air, no haze glow
}
FogService.Looks = Looks

local CFG = {
	DawnCurve = { 4.6, 5.2, 6.8, 8.0 }, -- game hours: dawn look starts, full, starts lifting, gone
	NightHours = { 19.5, 4.5 }, -- for zones with When = "Night"
	WetFrom = 0.25, -- W_FogBoost or W_Wet above this counts as "after rain" for When = "Wet"
	FeatherIn = 40, -- studs, default zone fade inside its edge
	ZoneHz = 4, -- zone weights are measured this often
	ZoneEase = 1.5, -- per second: how fast a zone's weight follows the camera
	ThickFrom = 0.22, -- Density at which the sun discs start to dim
	ThickSpan = 0.4, -- Density above ThickFrom at which they are dimmest
	ZoneFolder = "FogZones",
	Tag = "FogZone",
}
FogService.CFG = CFG

type Zone = {
	part: BasePart,
	weight: number, -- eased weight used for blending
	target: number, -- weight measured at ZoneHz
}

local started = false
local zones: { [BasePart]: Zone } = {}
local ordered: { Zone } = {} -- zones sorted by Priority, rebuilt on change
local connections: { RBXScriptConnection } = {}
local zoneClock = 0
local lastState: FogState? = nil
local hasStartDistance = false
local debugInfo = { weather = "", dawn = 0, dew = 0, zone = "", zoneWeight = 0, mist = 0 }

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function blend(a: Look, b: Look, t: number): Look
	return {
		Density = lerp(a.Density, b.Density, t),
		Haze = lerp(a.Haze, b.Haze, t),
		Offset = lerp(a.Offset, b.Offset, t),
		Start = lerp(a.Start, b.Start, t),
		Tint = lerp(a.Tint, b.Tint, t),
		Mist = lerp(a.Mist, b.Mist, t),
	}
end

-- Like blend, but only ever makes the fog thicker: a storm at dawn stays a storm.
local function thicken(base: Look, over: Look, t: number): Look
	return {
		Density = lerp(base.Density, math.max(base.Density, over.Density), t),
		Haze = lerp(base.Haze, math.max(base.Haze, over.Haze), t),
		Offset = lerp(base.Offset, math.min(base.Offset, over.Offset), t),
		Start = lerp(base.Start, math.min(base.Start, over.Start), t),
		Tint = lerp(base.Tint, math.max(base.Tint, over.Tint), t),
		Mist = lerp(base.Mist, math.max(base.Mist, over.Mist), t),
	}
end

local function dawnCurve(h: number): number
	local c = CFG.DawnCurve
	return smoothstep(c[1], c[2], h) * (1 - smoothstep(c[3], c[4], h))
end

local function isNight(h: number): boolean
	local n = CFG.NightHours
	return h >= n[1] or h < n[2]
end

---------------------------------------------------------------------------
-- Zones
---------------------------------------------------------------------------
local function numberAttr(part: Instance, name: string, default: number): number
	local v = part:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function sortZones()
	table.clear(ordered)
	for _, z in pairs(zones) do
		table.insert(ordered, z)
	end
	table.sort(ordered, function(a, b)
		return numberAttr(a.part, "Priority", 0) < numberAttr(b.part, "Priority", 0)
	end)
end

local function addZone(inst: Instance)
	if not inst:IsA("BasePart") or zones[inst] then return end
	zones[inst] = { part = inst, weight = 0, target = 0 }
	sortZones()
end

local function removeZone(inst: Instance)
	if not inst:IsA("BasePart") or not zones[inst] then return end
	zones[inst] = nil
	sortZones()
end

-- How far inside the zone a point is, in studs (negative = outside).
local function depthInside(part: BasePart, at: Vector3): number
	local p = part.CFrame:PointToObjectSpace(at)
	local half = part.Size * 0.5
	if part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		return half.X - p.Magnitude
	end
	local dx, dy, dz = half.X - math.abs(p.X), half.Y - math.abs(p.Y), half.Z - math.abs(p.Z)
	local inside = math.min(dx, dy, dz)
	if inside >= 0 then return inside end
	-- outside: true distance to the box surface
	local ox, oy, oz = math.max(-dx, 0), math.max(-dy, 0), math.max(-dz, 0)
	return -math.sqrt(ox * ox + oy * oy + oz * oz)
end

local function whenFactor(part: BasePart, clock: number, w: any): number
	local when = part:GetAttribute("When")
	if when == "Dawn" then return dawnCurve(clock) end
	if when == "Night" then return isNight(clock) and 1 or 0 end
	if when == "Wet" then return (math.max(w.fogBoost, w.wet) >= CFG.WetFrom) and 1 or 0 end
	return 1
end

local function measureZones(at: Vector3, clock: number, w: any)
	for _, z in ipairs(ordered) do
		local part = z.part
		local inner = numberAttr(part, "FeatherIn", CFG.FeatherIn)
		local outer = numberAttr(part, "FeatherOut", 0)
		local d = depthInside(part, at)
		local w0 = smoothstep(-outer, math.max(inner, 1), d)
		z.target = w0 * math.clamp(numberAttr(part, "Strength", 1), 0, 1) * whenFactor(part, clock, w)
	end
end

local function zoneLook(part: BasePart): Look?
	local name = part:GetAttribute("FogLook")
	local base = if typeof(name) == "string" then Looks[name] else nil
	if not base then return nil end
	local mist = part:GetAttribute("Mist")
	if typeof(mist) ~= "number" then return base end
	local l = table.clone(base)
	l.Mist = math.clamp(mist, 0, 1)
	return l
end

---------------------------------------------------------------------------
-- The look right now
---------------------------------------------------------------------------
local function fogColour(clock: number): Color3
	local F = Theme.Sky.Fog
	if isNight(clock) then return F.Night end
	return F.Dawn:Lerp(F.Day, smoothstep(6.5, 9, clock))
end

local function compute(dt: number): FogState
	local st = WorldTime.state(workspace:GetServerTimeNow())
	local w: any = WeatherData.current()
	local base = blend(Looks[w.from] or Looks.Clear, Looks[w.to] or Looks.Clear, w.alpha)

	-- dawn: an ordinary dawn is a little milkier; after rain the dew mist lies on the fields
	local dawn = dawnCurve(st.clock)
	local dew = math.clamp(w.fogBoost, 0, 1)
	local morning = blend(Looks.Dawn, Looks.Dew, dew)
	local l = thicken(base, morning, dawn)

	-- zones, lowest priority first; each one blends over what is below it
	local ease = math.min(1, dt * CFG.ZoneEase)
	local topName, topWeight = "", 0
	for _, z in ipairs(ordered) do
		z.weight += (z.target - z.weight) * ease
		if z.weight > 0.001 then
			local zl = zoneLook(z.part)
			if zl then
				l = blend(l, zl, z.weight)
				if z.weight >= topWeight then
					topName, topWeight = tostring(z.part:GetAttribute("FogLook")), z.weight
				end
			end
		end
	end

	debugInfo.weather = w.name
	debugInfo.dawn = dawn
	debugInfo.dew = dew
	debugInfo.zone = topName
	debugInfo.zoneWeight = topWeight
	debugInfo.mist = l.Mist

	local colour = fogColour(st.clock)
	GroundMist.setAmount(l.Mist, colour)
	return {
		Density = math.clamp(l.Density, 0, 1),
		Haze = math.clamp(l.Haze, 0, 10),
		Offset = math.clamp(l.Offset, 0, 1),
		StartDistance = math.max(0, l.Start),
		Color = colour,
		Tint = math.clamp(l.Tint, 0, 1),
		Thick = smoothstep(CFG.ThickFrom, CFG.ThickFrom + CFG.ThickSpan, l.Density),
	}
end

local function detectStartDistance()
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then return end
	hasStartDistance = pcall(function()
		return (atmo :: any).StartDistance
	end)
end

local lastAt = 0
local detected = false
-- Called by SkySystem once per frame. Cheap: a handful of lerps; zones are measured at ZoneHz.
function FogService.atmosphere(): FogState
	if not detected then
		detected = true
		detectStartDistance()
	end
	local now = os.clock()
	local dt = if lastAt > 0 then math.min(now - lastAt, 0.25) else 0
	lastAt = now
	zoneClock += dt
	if zoneClock >= 1 / CFG.ZoneHz and #ordered > 0 then
		zoneClock = 0
		local cam = workspace.CurrentCamera
		if cam then
			measureZones(cam.CFrame.Position, WorldTime.state(workspace:GetServerTimeNow()).clock, WeatherData.current())
		end
	end
	local s = compute(dt)
	lastState = s
	return s
end

-- Whether this engine build has Atmosphere.StartDistance (added Dec 2026, may be flag-gated).
function FogService.hasStartDistance(): boolean
	return hasStartDistance
end

-- For tests and the perf overlay.
function FogService.state()
	return {
		weather = debugInfo.weather,
		dawn = debugInfo.dawn,
		dew = debugInfo.dew,
		zone = debugInfo.zone,
		zoneWeight = debugInfo.zoneWeight,
		mist = debugInfo.mist,
		zones = #ordered,
		startDistance = hasStartDistance,
		last = lastState,
		groundMist = GroundMist.stats(),
	}
end

function FogService.start()
	if started then return end
	started = true
	for _, inst in ipairs(CollectionService:GetTagged(CFG.Tag)) do
		addZone(inst)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(CFG.Tag):Connect(addZone))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(CFG.Tag):Connect(removeZone))
	GroundMist.start(QualityService.GetLevel())
	table.insert(connections, QualityService.OnChanged(GroundMist.setQuality))
end

function FogService.stop()
	if not started then return end
	started = false
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(zones)
	table.clear(ordered)
	GroundMist.stop()
	lastState = nil
	lastAt = 0
	detected = false
end

return FogService
