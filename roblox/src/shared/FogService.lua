--!strict
-- Purpose: the one source of fog on this client. Decides Atmosphere Density, Haze, Offset and
--   StartDistance from a few named looks blended by weather, dawn dew and tagged fog zones; drives GroundMist.
-- Dependencies: WorldTime, WeatherData, ElysiumTheme (fog tints), QualityService, GroundMist, FogZoneData.
-- Public: start(), stop(), atmosphere() -> FogState, state() -> debug table, setContribution(name, t), Looks, CFG.
--
-- Why looks instead of sums: the old fog added six inputs together (base, palette, season,
-- weather, dawn fog, look-up) and the Fog weather reached Density 0.68 / Haze 4.3. Here a
-- weather state names a look, looks blend into each other, and only dawn dew and zones move
-- away from it. SkySystem asks atmosphere() each frame and adds its own night/season shading
-- and look-up thinning; colours stay with the sky.
--
-- Fog zones come from two places, read the same way:
--   * FogZoneData (ReplicatedStorage): the world's zones as data, generated from the map's
--     height plan (roblox/tools/fog_zone_plan.py). No instances, so streaming cannot lose them.
--   * Parts tagged "FogZone" (Block or Ball), for hand-placed zones (caves, a room, an event).
--     Keep them in Workspace.FogZones (Model, ModelStreamingMode Persistent).
-- Fields (data keys / part attributes):
--   FogLook   name in Looks (River, Valley, Marsh, Jungle, Forest, FogWall, Clear, AshRoof, Ashfall, HighCloud, Cave)
--   When      "Always" (default), "Dawn", "Night", "Wet" (after rain)
--   Strength  0..1, default 1
--   FeatherIn studs inside the edge over which the zone fades in (default CFG.FeatherIn)
--   FeatherOut studs outside the edge where it already starts (default 0)
--   Priority  integer; higher zones are applied last (a Clear city inside a FogWall)
--   Mist      0..1, overrides the look's ground mist
-- A data zone's Ball may have unequal sizes (an ellipsoid: a wide, low valley).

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
	Colour: string?, -- key of Theme.Sky.Fog for this look's tint (default: the hour's fog tint)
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

local function look(d: number, h: number, o: number, s: number, t: number, m: number, colour: string?): Look
	return { Density = d, Haze = h, Offset = o, Start = s, Tint = t, Mist = m, Colour = colour }
end

-- Starting values, to be tuned in the place. Tuned against the painted skies: haze stays
-- low on fair days so the painting shows; density hides only the far land.
local Looks: { [string]: Look } = {
	--           Density Haze Offset Start Tint Mist
	-- weather (WeatherData state names). Haze stays low: the painted skies already show the weather.
	Clear = look(0.22, 0.15, 0.2, 320, 0, 0), -- also the zone look inside a FogWall
	Cloudy = look(0.24, 0.22, 0.2, 280, 0.05, 0),
	Overcast = look(0.28, 0.32, 0.16, 220, 0.15, 0),
	Drizzle = look(0.31, 0.4, 0.14, 180, 0.2, 0.12),
	Rain = look(0.33, 0.45, 0.12, 150, 0.25, 0.1),
	Storm = look(0.38, 0.55, 0.1, 110, 0.3, 0.1),
	Fog = look(0.4, 1.0, 0.08, 60, 0.5, 0.7), -- the Fog weather: a soft mist day, not a wall
	-- time of day (thickens the weather's look, never thins it)
	Dawn = look(0.25, 0.35, 0.14, 240, 0.2, 0.12), -- an ordinary dawn: a little milkier, wisps by water
	Dew = look(0.36, 0.9, 0.08, 80, 0.5, 1), -- the morning after rain: low mist over the fields
	-- zones (FogZoneData and tagged parts)
	River = look(0.32, 0.8, 0.1, 70, 0.4, 0.5), -- river valleys at dawn
	Valley = look(0.36, 1.0, 0.08, 50, 0.45, 0.6),
	Marsh = look(0.42, 1.4, 0.06, 40, 0.55, 0.8),
	Jungle = look(0.34, 1.1, 0.1, 90, 0.7, 0.35, "Forest"), -- Arrendell: humid teal air all day
	Forest = look(0.3, 0.8, 0.12, 110, 0.7, 0.45, "Forest"), -- woods: layered teal mist under the trees
	FogWall = look(0.75, 3.0, 0, 0, 0.8, 0.8, "Kairos"), -- Kairos: a wall you pass through, green fell-fire inside
	AshRoof = look(0.5, 2.5, 0.05, 30, 0.7, 0, "Ash"), -- the Sunless Wastes under the ash roof
	Ashfall = look(0.36, 1.2, 0.1, 120, 0.5, 0, "Ash"), -- the volcanic ash lands
	HighCloud = look(0.45, 1.6, 0.05, 40, 0.6, 0), -- walking into cloud on the high peaks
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
	Tag = "FogZone",
	CullMargin = 50, -- studs past a zone's reach before it is skipped
	-- contributions: fog another system adds while it holds a place (a city's air), on top of
	-- weather, dawn and zones. They ease in and out instead of jumping.
	ContributionEase = 0.35, -- per second: a contribution reaches full strength in about 3 s
	ContributionTint = 0.5, -- how far a contribution's own Color takes the fog tint (unless it gives Tint)
}
FogService.CFG = CFG

type Zone = {
	name: string,
	look: Look,
	cframe: CFrame,
	half: Vector3,
	ball: boolean,
	reach: number, -- bounding radius plus FeatherOut: further than this, weight is 0
	when: string,
	strength: number,
	featherIn: number,
	featherOut: number,
	priority: number,
	weight: number, -- eased weight used for blending
	target: number, -- weight measured at ZoneHz
}
local started = false
local dataZones: { Zone } = {}
local partZones: { [BasePart]: Zone } = {}
local ordered: { Zone } = {} -- every zone, sorted by Priority, rebuilt on change
local connections: { RBXScriptConnection } = {}
local zoneClock = 0
local lastState: FogState? = nil
local hasStartDistance = false
local debugInfo = { weather = "", dawn = 0, dew = 0, zone = "", zoneWeight = 0, mist = 0 }

-- Added fog from other systems, by name. Fields: Density, Haze, Offset (added), Color (fog tint),
-- Tint (0..1, how far Color takes over), Weight (highest Weight's Color wins). Glare is accepted
-- and ignored (the sun discs dim from Density). shown eases 0..1; a removed entry fades out first.
export type Contribution = {
	Density: number?,
	Haze: number?,
	Offset: number?,
	Color: Color3?,
	Tint: number?,
	Weight: number?,
	Glare: number?,
}
type Held = { spec: Contribution, shown: number, want: number }
local contributions: { [string]: Held } = {}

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
local function num(v: any, default: number): number
	return if typeof(v) == "number" then v else default
end

-- One zone from a field reader (a data row or a part's attributes).
local function makeZone(name: string, get: (string) -> any, cframe: CFrame, size: Vector3, ball: boolean): Zone?
	local lookName = get("FogLook")
	local base = if typeof(lookName) == "string" then Looks[lookName] else nil
	if not base then return nil end
	local l = base
	local mist = get("Mist")
	if typeof(mist) == "number" then
		l = table.clone(base)
		l.Mist = math.clamp(mist, 0, 1)
	end
	local half = size * 0.5
	local featherOut = num(get("FeatherOut"), 0)
	local when = get("When")
	return {
		name = name,
		look = l,
		cframe = cframe,
		half = half,
		ball = ball,
		reach = half.Magnitude + featherOut + CFG.CullMargin,
		when = if typeof(when) == "string" then when else "Always",
		strength = math.clamp(num(get("Strength"), 1), 0, 1),
		-- never deeper than the zone itself, or its centre would not reach full weight
		featherIn = math.clamp(num(get("FeatherIn"), CFG.FeatherIn), 1, math.max(math.min(half.X, half.Y, half.Z), 1)),
		featherOut = featherOut,
		priority = num(get("Priority"), 0),
		weight = 0,
		target = 0,
	}
end

local function sortZones()
	table.clear(ordered)
	for _, z in ipairs(dataZones) do
		table.insert(ordered, z)
	end
	for _, z in pairs(partZones) do
		table.insert(ordered, z)
	end
	table.sort(ordered, function(a: Zone, b: Zone): boolean
		return a.priority < b.priority
	end)
end

local function loadData()
	table.clear(dataZones)
	local folder = ReplicatedStorage:FindFirstChild("FogZoneData")
	if not folder or not folder:IsA("ModuleScript") then return end
	local ok, rows = pcall(require, folder)
	if not ok or type(rows) ~= "table" then
		warn("[FogService] FogZoneData did not load: " .. tostring(rows))
		return
	end
	for _, r in ipairs(rows :: { any }) do
		local cf = CFrame.new(r.x, r.y, r.z) * CFrame.Angles(0, math.rad(r.rot or 0), 0)
		local z = makeZone(r.name or "?", function(k) return r[k] end, cf, Vector3.new(r.sx, r.sy, r.sz), r.shape == "Ball")
		if z then table.insert(dataZones, z) end
	end
end

local function addPart(inst: Instance)
	if not inst:IsA("BasePart") or partZones[inst] then return end
	local ball = inst:IsA("Part") and inst.Shape == Enum.PartType.Ball
	local z = makeZone(inst.Name, function(k) return inst:GetAttribute(k) end, inst.CFrame, inst.Size, ball)
	if not z then return end
	partZones[inst] = z
	sortZones()
end

local function removePart(inst: Instance)
	if not inst:IsA("BasePart") or not partZones[inst] then return end
	partZones[inst] = nil
	sortZones()
end

-- How far inside the zone a point is, in studs (negative = outside).
local function depthInside(z: Zone, at: Vector3): number
	local p = z.cframe:PointToObjectSpace(at)
	local half = z.half
	if z.ball then
		-- ellipsoid: scale to a unit sphere, then back to studs by the smallest radius
		local q = Vector3.new(p.X / half.X, p.Y / half.Y, p.Z / half.Z).Magnitude
		return (1 - q) * math.min(half.X, half.Y, half.Z)
	end
	local dx, dy, dz = half.X - math.abs(p.X), half.Y - math.abs(p.Y), half.Z - math.abs(p.Z)
	local inside = math.min(dx, dy, dz)
	if inside >= 0 then return inside end
	-- outside: true distance to the box surface
	local ox, oy, oz = math.max(-dx, 0), math.max(-dy, 0), math.max(-dz, 0)
	return -math.sqrt(ox * ox + oy * oy + oz * oz)
end

local function whenFactor(z: Zone, clock: number, w: any): number
	if z.when == "Dawn" then return dawnCurve(clock) end
	if z.when == "Night" then return if isNight(clock) then 1 else 0 end
	if z.when == "Wet" then return if math.max(w.fogBoost, w.wet) >= CFG.WetFrom then 1 else 0 end
	return 1
end

local function measureZones(at: Vector3, clock: number, w: any)
	for _, z in ipairs(ordered) do
		if (z.cframe.Position - at).Magnitude > z.reach then
			z.target = 0
		else
			local d = depthInside(z, at)
			z.target = smoothstep(-z.featherOut, z.featherIn, d) * z.strength * whenFactor(z, clock, w)
		end
	end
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
	local colour = fogColour(st.clock)
	for _, z in ipairs(ordered) do
		z.weight += (z.target - z.weight) * ease
		if z.weight > 0.001 then
			l = blend(l, z.look, z.weight)
			local own = z.look.Colour and Theme.Sky.Fog[z.look.Colour]
			if own then colour = colour:Lerp(own, z.weight) end
			if z.weight >= topWeight then
				topName, topWeight = z.name, z.weight
			end
		end
	end

	-- contributions (a city's air): added after zones, so a city keeps its own air inside any zone
	local cEase = math.min(1, dt * CFG.ContributionEase)
	local cColour, cWeight, cTint = nil :: Color3?, -math.huge, 0
	for name, h in pairs(contributions) do
		h.shown += (h.want - h.shown) * cEase
		if h.want == 0 and h.shown < 0.005 then
			contributions[name] = nil
		elseif h.shown > 0.001 then
			local c = h.spec
			l = {
				Density = l.Density + (c.Density or 0) * h.shown,
				Haze = l.Haze + (c.Haze or 0) * h.shown,
				Offset = l.Offset + (c.Offset or 0) * h.shown,
				Start = l.Start,
				Tint = l.Tint,
				Mist = l.Mist,
				Colour = l.Colour,
			}
			if c.Color and (c.Weight or 0) > cWeight then
				cColour, cWeight, cTint = c.Color, c.Weight or 0, (c.Tint or CFG.ContributionTint) * h.shown
			end
		end
	end
	if cColour then
		colour = colour:Lerp(cColour, cTint)
		l.Tint = math.max(l.Tint, cTint)
	end

	debugInfo.weather = w.name
	debugInfo.dawn = dawn
	debugInfo.dew = dew
	debugInfo.zone = topName
	debugInfo.zoneWeight = topWeight
	debugInfo.mist = l.Mist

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

-- Add (or with nil remove) a named fog contribution, e.g. a city's air while the player is inside.
-- It eases in and out over a few seconds; calling again with a new spec retargets it.
function FogService.setContribution(name: string, spec: Contribution?)
	local h = contributions[name]
	if spec then
		if h then
			h.spec, h.want = spec, 1
		else
			contributions[name] = { spec = spec, shown = 0, want = 1 }
		end
	elseif h then
		h.want = 0
	end
end

function FogService.start()
	if started then return end
	started = true
	loadData()
	for _, inst in ipairs(CollectionService:GetTagged(CFG.Tag)) do
		addPart(inst)
	end
	sortZones()
	table.insert(connections, CollectionService:GetInstanceAddedSignal(CFG.Tag):Connect(addPart))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(CFG.Tag):Connect(removePart))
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
	table.clear(contributions)
	table.clear(dataZones)
	table.clear(partZones)
	table.clear(ordered)
	GroundMist.stop()
	lastState = nil
	lastAt = 0
	detected = false
end

return FogService
