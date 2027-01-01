--!strict
-- Purpose: the cargo floor between the winch hall and the Rope Harbour: its numbers, and where it is at a moment (the same sum on server and client).
-- Dependencies: none. Public: .CONFIG, height(model, now) -> studs over the sea, moving(model, now) -> boolean, speed(model, now) -> studs a second, up(model) -> boolean
local W = {}
W.CONFIG = {
	Tag = "BelowWinch", -- the model that moves
	Sea = -3000,
	Top = 360, Bottom = 22.2, -- the planks: level with the hall's floor; on the winch stage
	Time = 20, -- seconds for the whole way
	Wait = 1.2, -- from the pull of the brake to the first inch
	Half = Vector3.new(19, 0, 14), Skin = 1.6, -- half the floor; how near its edge a person may stand while it moves
	Drum = 5.5, -- studs of rope for one radian of the drum
	Weight = 400, -- height of the counterweight's hook plus that of the floor
	See = 1200, -- farther off nothing is moved on this screen
	Reach = 9, -- of the brake
}
local C = W.CONFIG

-- share of the way after share t of the time: a slow start, an even middle, a slow end
local RAMP = 0.2
local function way(t: number): number
	local top = 1 / (1 - RAMP)
	if t < RAMP then return top * t * t / (2 * RAMP) end
	if t > 1 - RAMP then return 1 - top * (1 - t) ^ 2 / (2 * RAMP) end
	return top * (t - RAMP / 2)
end

local function share(m: Instance, now: number): number
	return math.clamp((now - math.abs((m:GetAttribute("Go") :: number?) or 1)) / C.Time, 0, 1)
end

-- one attribute for both, so no screen ever sees the new way with the old time: Go = the moment it starts, below zero on the way down
function W.up(m: Instance): boolean
	return ((m:GetAttribute("Go") :: number?) or 1) > 0
end

function W.height(m: Instance, now: number): number
	local up = W.up(m)
	local from, to = if up then C.Bottom else C.Top, if up then C.Top else C.Bottom
	return from + (to - from) * way(share(m, now))
end

function W.moving(m: Instance, now: number): boolean
	local t = share(m, now)
	return t > 0 and t < 1
end

function W.speed(m: Instance, now: number): number
	return (W.height(m, now + 0.05) - W.height(m, now - 0.05)) * 10
end

return W
