-- Elysium: Ringbearers — weather states and the shared reading of the current weather
-- Put this ModuleScript in ReplicatedStorage, named "WeatherData".
--
-- The server (ServerScriptService.WeatherService) picks states and publishes
-- them as attributes on ReplicatedStorage:
--   W_From, W_To      state names
--   W_Start, W_Len    server time the change began, its length in seconds
--   W_WindAngle       wind direction in degrees (0 = blowing towards +X / east)
--   W_Wet             0..1 how wet the ground is (rises in rain, dries after)
--   W_FogBoost        0..1 extra dawn fog (set by yesterday's rain)
-- Every client blends the two states itself, so a change of weather costs a
-- handful of attribute updates instead of a stream of values.
--
-- WeatherData.current() -> one table with every field of STATES blended.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeatherData = {}

-- One entry per state. Every number blends smoothly between states.
--   Wind        studs/s of workspace.GlobalWind (grass, clouds, particles, trees)
--   Gust        0..1 how much the wind strength wanders
--   Cover       Clouds.Cover 0..1
--   Density     Clouds.Density 0..1
--   CloudGrey   0 white clouds .. 1 dark storm clouds
--   Light       multiplier on Lighting.Brightness by day
--   Grey        0..1 how far daylight is washed towards flat grey
--   Atmo        added to Atmosphere.Density
--   Haze        added to Atmosphere.Haze
--   Rain        0..1 rain amount (particles, wetting)
--   Lightning   strikes per minute
--   Fog         0..1 extra all-day ground fog and haze (the Fog state)
--   Sun         0..1 how visible the sun and moon discs are
--   Minutes     { min, max } real minutes the state lasts
--   Next        weights for the state that follows
local STATES = {
	Clear = {
		Wind = 7, Gust = 0.25, Cover = 0.32, Density = 0.25, CloudGrey = 0, Light = 1, Grey = 0,
		Atmo = 0, Haze = 0, Rain = 0, Lightning = 0, Fog = 0, Sun = 1,
		Minutes = { 8, 16 }, Next = { Clear = 2, Cloudy = 5, Fog = 1 },
	},
	Cloudy = {
		Wind = 11, Gust = 0.35, Cover = 0.62, Density = 0.4, CloudGrey = 0.15, Light = 0.88, Grey = 0.15,
		Atmo = 0.03, Haze = 0.3, Rain = 0, Lightning = 0, Fog = 0, Sun = 0.85,
		Minutes = { 6, 12 }, Next = { Clear = 4, Overcast = 4, Cloudy = 1 },
	},
	Overcast = {
		Wind = 13, Gust = 0.4, Cover = 0.86, Density = 0.62, CloudGrey = 0.45, Light = 0.62, Grey = 0.55,
		Atmo = 0.08, Haze = 0.8, Rain = 0, Lightning = 0, Fog = 0.1, Sun = 0.3,
		Minutes = { 4, 9 }, Next = { Cloudy = 3, Rain = 5, Fog = 1 },
	},
	Rain = {
		Wind = 16, Gust = 0.5, Cover = 0.94, Density = 0.75, CloudGrey = 0.65, Light = 0.5, Grey = 0.7,
		Atmo = 0.14, Haze = 1.3, Rain = 0.7, Lightning = 0.1, Fog = 0.15, Sun = 0.1,
		Minutes = { 4, 9 }, Next = { Overcast = 4, Storm = 2, Cloudy = 2 },
	},
	Storm = {
		Wind = 32, Gust = 0.9, Cover = 1, Density = 0.95, CloudGrey = 0.95, Light = 0.32, Grey = 0.85,
		Atmo = 0.22, Haze = 2, Rain = 1, Lightning = 4, Fog = 0.2, Sun = 0,
		Minutes = { 3, 6 }, Next = { Rain = 5, Overcast = 1 },
	},
	Fog = {
		Wind = 3, Gust = 0.1, Cover = 0.7, Density = 0.3, CloudGrey = 0.2, Light = 0.72, Grey = 0.5,
		Atmo = 0.3, Haze = 2.4, Rain = 0, Lightning = 0, Fog = 1, Sun = 0.35,
		Minutes = { 4, 8 }, Next = { Clear = 3, Cloudy = 3 },
	},
}
WeatherData.States = STATES
WeatherData.Order = { "Clear", "Cloudy", "Overcast", "Rain", "Storm", "Fog" }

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

-- The weather right now, as every client sees it.
function WeatherData.current(t)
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
	return w
end

return WeatherData
