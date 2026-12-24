--!strict
--!native
-- Purpose: the one rule for looking into the water: how closed the surface is, and how much of a thing below it shows at which depth.
-- Dependencies: SeaConfig.Clear (pure numbers, no instances).
-- Public: opacity(facing, rim, foam, grey) -> 0..1, night(hour) -> 0..1, seen(depth, kind, night, grey) -> 0..1, fade(colour, deep, seen) -> Color3

local here = script.Parent :: any
local CLEAR = require(here.SeaConfig).Clear

local SeaClear = {}
local min, max = math.min, math.max

export type Kind = "dark" | "pale" | "light"

local function smooth(a: number): number
	a = min(max(a, 0), 1)
	return a * a * (3 - 2 * a)
end

-- facing = cosine between the surface and the way to the eye, rim = distance from the middle of the clear water as a share of its half width.
function SeaClear.opacity(facing: number, rim: number, foam: number, grey: number): number
	local open = smooth((facing - CLEAR.Flat) / (CLEAR.Steep - CLEAR.Flat)) * (1 - smooth((rim - CLEAR.Rim) / (0.95 - CLEAR.Rim)))
	return 1 - CLEAR.Most * open * (1 - foam) * (1 - CLEAR.Storm * grey)
end

-- 1 in the dark hours, 0 by day, with a dusk and a dawn between.
function SeaClear.night(hour: number): number
	return smooth((math.abs(hour - 12) - CLEAR.Dusk[1]) / (CLEAR.Dusk[2] - CLEAR.Dusk[1]))
end

-- How much of a body this many studs under the surface is left: whole down to a quarter of its limit, gone at the limit.
function SeaClear.seen(depth: number, kind: Kind, night: number, grey: number): number
	local reach = CLEAR.Reach[kind]
	local limit = (reach.day + (reach.night - reach.day) * night) * (1 - reach.storm * grey)
	return 1 - smooth((depth / limit - 0.25) / 0.75)
end

-- The engine puts no fog inside the water, so whatever lives there takes on the colour of the deep by itself.
function SeaClear.fade(colour: Color3, deep: Color3, seen: number): Color3
	return deep:Lerp(colour, seen)
end

return SeaClear
