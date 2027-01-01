--!strict
--!optimize 2
--!native
-- Purpose: the one rule for looking into the water: how closed the surface is, and how much of a thing below it shows at which depth.
-- Dependencies: SeaConfig.Clear (pure numbers, no instances).
-- Public: opacity(facing, rim, foam, grey, open) -> 0..1, night(hour) -> 0..1, seen(depth, kind, night, grey, open) -> 0..1, tone(colour, deep, depth, light, night, grey, open) -> Color3

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local CLEAR = Config.Clear
local BEHIND = CLEAR.Tone * Config.Look.StrokeTone -- the dark behind the clear water against the region's deep colour; what fades must end in that, or it stays visible as a pale shape

local SeaClear = {}
local min, max = math.min, math.max

export type Kind = "detail" | "shape" | "light"

local function smooth(a: number): number
	a = min(max(a, 0), 1)
	return a * a * (3 - 2 * a)
end

-- facing = cosine between the surface and the way to the eye, rim = distance from the middle of the clear water as a share of its half width,
-- open = 0 over shallows and reefs, 1 in the open sea (Sea.open).
function SeaClear.opacity(facing: number, rim: number, foam: number, grey: number, open: number): number
	local through = smooth((facing - CLEAR.Flat) / (CLEAR.Steep - CLEAR.Flat)) * (1 - smooth((rim - CLEAR.Rim) / (0.95 - CLEAR.Rim)))
	return 1 - CLEAR.Most * (1 - (1 - CLEAR.Open) * open) * through * (1 - foam) * (1 - CLEAR.Storm * grey)
end

-- 1 in the dark hours, 0 by day, with a dusk and a dawn between.
function SeaClear.night(hour: number): number
	return smooth((math.abs(hour - 12) - CLEAR.Dusk[1]) / (CLEAR.Dusk[2] - CLEAR.Dusk[1]))
end

-- How much of a thing this many studs under the surface is left: its colour and detail, its bare shape, or the body of a light. Gone at the limit.
function SeaClear.seen(depth: number, kind: Kind, night: number, grey: number, open: number): number
	local reach = CLEAR.Reach[kind]
	local limit = (reach.day + (reach.night - reach.day) * night) * (1 - reach.storm * grey) * (1 - (1 - reach.open) * open)
	return 1 - smooth(depth / limit)
end

-- The engine puts no fog inside the water, so whatever lives there takes on its colour by itself, in three steps:
-- tinted just under the surface, then only a darker shape, then nothing but water. light = the thing shines by itself: it has no dark shape.
function SeaClear.tone(colour: Color3, deep: Color3, depth: number, light: boolean, night: number, grey: number, open: number): Color3
	-- a light's body takes no shade from the night around it, so what it fades into is darkened here
	local k = if light then BEHIND * (1 - CLEAR.Dim * night) else BEHIND
	deep = Color3.new(deep.R * k, deep.G * k, deep.B * k)
	if light then
		return deep:Lerp(colour, SeaClear.seen(depth, "light", night, grey, open))
	end
	local shape = Color3.new(deep.R * CLEAR.Shape, deep.G * CLEAR.Shape, deep.B * CLEAR.Shape)
	local tinted = shape:Lerp(colour, SeaClear.seen(depth, "detail", night, grey, open))
	return deep:Lerp(tinted, SeaClear.seen(depth, "shape", night, grey, open))
end

return SeaClear
