-- Elysium: Ringbearers — weather states and the shared reading of the current weather
-- Put this ModuleScript in ReplicatedStorage, named "WeatherData".
--
-- The server (ServerScriptService.WeatherService) picks states and publishes
-- them as attributes on ReplicatedStorage:
--   W_From, W_To      state names
--   W_Start, W_Len    server time the change began, its length in seconds
--   W_WindAngle       wind direction in degrees (0 = blowing towards +X / east)
--   W_Wet             0..1 how wet the ground is (rises in rain, dries after)
--   W_FogBoost        0..1 dew mist next dawn (set by yesterday's rain; FogService reads it)
-- Every client blends the two states itself, so a change of weather costs a
-- handful of attribute updates instead of a stream of values.
--
-- WeatherData.current() -> one table with every field of STATES blended.
-- WeatherData.setRegion(name, state, share(x, z) -> 0..1, exposure?) -> on this client, a place with weather of its own (nil state takes it
--   away; exposure = how much brighter or darker it is there, in stops). current() then reads the weather where the camera is; the server and everybody elsewhere keep the world's.
-- WeatherData.regionShare(x, z) -> 0..1, state name: how much of such a place lies here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeatherData = {}

-- One entry per state. Every number blends smoothly between states.
-- How foggy a state is lives in FogService.Looks, under the same state name.
--   Wind        studs/s of workspace.GlobalWind (grass, clouds, particles, trees)
--   Gust        0..1 how much the wind strength wanders
--   Cover       Clouds.Cover 0..1
--   Density     Clouds.Density 0..1
--   CloudGrey   0 white clouds .. 1 dark storm clouds
--   Light       multiplier on Lighting.Brightness by day
--   Grey        0..1 how far daylight is washed towards flat grey
--   Rain        0..1 rain amount (particles, wetting)
--   Lightning   strikes per minute
--   Sun         0..1 how visible the sun and moon discs are
--   Minutes     { min, max } real minutes the state lasts
--   Next        weights for the state that follows
local STATES = {
	Clear = {
		Wind = 7, Gust = 0.25, Cover = 0.32, Density = 0.25, CloudGrey = 0, Light = 1, Grey = 0,
		Rain = 0, Lightning = 0, Sun = 1,
		Minutes = { 8, 16 }, Next = { Clear = 2, Cloudy = 5, Fog = 1 },
	},
	Cloudy = {
		Wind = 11, Gust = 0.35, Cover = 0.62, Density = 0.4, CloudGrey = 0.15, Light = 0.88, Grey = 0.15,
		Rain = 0, Lightning = 0, Sun = 0.85,
		Minutes = { 6, 12 }, Next = { Clear = 4, Overcast = 4, Cloudy = 1 },
	},
	Overcast = {
		Wind = 13, Gust = 0.4, Cover = 0.86, Density = 0.62, CloudGrey = 0.45, Light = 0.62, Grey = 0.55,
		Rain = 0, Lightning = 0, Sun = 0.3,
		Minutes = { 4, 9 }, Next = { Cloudy = 3, Drizzle = 3, Rain = 4, Fog = 1 },
	},
	Drizzle = { -- fine light rain, hardly any wind
		Wind = 9, Gust = 0.3, Cover = 0.9, Density = 0.68, CloudGrey = 0.5, Light = 0.58, Grey = 0.62,
		Rain = 0.28, Lightning = 0, Sun = 0.2,
		Minutes = { 3, 7 }, Next = { Overcast = 3, Rain = 4, Cloudy = 3 },
	},
	Rain = {
		Wind = 16, Gust = 0.5, Cover = 0.94, Density = 0.75, CloudGrey = 0.65, Light = 0.5, Grey = 0.7,
		Rain = 0.7, Lightning = 0.1, Sun = 0.1,
		Minutes = { 4, 9 }, Next = { Overcast = 2, Drizzle = 3, Storm = 2, Cloudy = 1 },
	},
	Storm = {
		Wind = 32, Gust = 0.9, Cover = 1, Density = 0.95, CloudGrey = 0.95, Light = 0.32, Grey = 0.85,
		Rain = 1, Lightning = 4, Sun = 0,
		Minutes = { 3, 6 }, Next = { Rain = 5, Drizzle = 1 },
	},
	Fog = {
		Wind = 3, Gust = 0.1, Cover = 0.7, Density = 0.3, CloudGrey = 0.2, Light = 0.8, Grey = 0.35,
		Rain = 0, Lightning = 0, Sun = 0.55,
		Minutes = { 4, 8 }, Next = { Clear = 3, Cloudy = 3 },
	},
}
WeatherData.States = STATES
WeatherData.Order = { "Clear", "Cloudy", "Overcast", "Drizzle", "Rain", "Storm", "Fog" }

-- Regional variants: a region (a part tagged in the map, or a box) can swap a
-- state for another one. Kept as data for now; WeatherService does not use
-- regions yet. Example: high mountains turn Rain into Snow.
WeatherData.Regional = {
	-- { name = "Northern peaks", minY = 900, swap = { Rain = "Rain", Storm = "Storm" }, snow = true },
}

local NUMERIC = {}
for k, v in pairs(STATES.Clear) do
	if type(v) == "number" then table.insert(NUMERIC, k) end
end

local function smooth(a)
	a = math.clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- Blend of two states, alpha 0 = a, 1 = b.
function WeatherData.blend(a, b, alpha)
	local A, B = STATES[a] or STATES.Clear, STATES[b] or STATES.Clear
	local out = {}
	for _, k in ipairs(NUMERIC) do
		out[k] = A[k] + (B[k] - A[k]) * alpha
	end
	out.from, out.to, out.alpha = a, b, alpha
	out.name = alpha < 0.5 and a or b
	return out
end

type Region = { state: string, share: (number, number) -> number, exposure: number }
local regions: { [string]: Region } = {}

function WeatherData.setRegion(name: string, state: string?, share: ((number, number) -> number)?, exposure: number?)
	regions[name] = if state and share then { state = state, share = share, exposure = exposure or 0 } else nil
end

function WeatherData.regionShare(x: number, z: number): (number, string?, number)
	local most, state, exposure = 0, nil, 0
	for _, r in regions do
		local s = r.share(x, z)
		if s > most then
			most, state, exposure = s, r.state, r.exposure
		end
	end
	return most, state, exposure
end

-- Pulls the world's weather towards that of the place the camera is in.
local function regional(w: any): any
	local cam = workspace.CurrentCamera
	if not cam then return w end
	local at = cam.CFrame.Position
	local share, state, exposure = WeatherData.regionShare(at.X, at.Z)
	if not state or share <= 0 then return w end
	local S = STATES[state]
	for _, k in ipairs(NUMERIC) do
		w[k] += (S[k] - w[k]) * share
	end
	w.Exposure = exposure * share
	w.from, w.to, w.alpha = w.name, state, share
	w.name = share < 0.5 and w.name or state
	return w
end

-- The weather right now, as every client sees it.
function WeatherData.current(t: number?)
	local now = t or workspace:GetServerTimeNow()
	local from = ReplicatedStorage:GetAttribute("W_From") or "Clear"
	local to = ReplicatedStorage:GetAttribute("W_To") or from
	local start = ReplicatedStorage:GetAttribute("W_Start") or 0
	local len = ReplicatedStorage:GetAttribute("W_Len") or 1
	local w = WeatherData.blend(from, to, smooth((now - start) / math.max(1, len)))
	local ang = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	w.windDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
	w.wet = ReplicatedStorage:GetAttribute("W_Wet") or 0
	w.fogBoost = ReplicatedStorage:GetAttribute("W_FogBoost") or 0
	if next(regions) then return regional(w) end
	return w
end

return WeatherData
