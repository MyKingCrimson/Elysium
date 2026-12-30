--!strict
-- Purpose: a stand-in for the sea thread's great whirlpool, by the numbers of its commit cca689c7. Only for offline tests and films. Never installed.
-- Dependencies: none.
-- Public: Water.over(sea, x, z, ease?) -> sea with height, current and whirl(x, z, t) -> r, foam, sx, sz, ease; Water.N the numbers.

local Water = {}
local N = { Edge = 2400, Fade = 500, Rim = 2000, Throat = 190, Depth = 330, Steep = 3.4, Wall = 120, WallWide = 110, Turn = 19000, Most = 70, Pull = 34, Swing = 0.5, Arms = 2, Lap = 44, Twist = 3, High = 13 }
Water.N = N
local clamp, sqrt, min, cos, log, atan2 = math.clamp, math.sqrt, math.min, math.cos, math.log, math.atan2

function Water.foam(dx: number, dz: number, r: number, t: number): number
	local a = 0.5 + 0.5 * cos(N.Arms * (atan2(dz, dx) - 2 * math.pi * t / N.Lap) + N.Twist * log(r / N.Throat))
	return a * a * (3 - 2 * a)
end
function Water.depth(r: number): number
	return -N.Depth * clamp(1 - (r - N.Throat) / (N.Rim - N.Throat), 0, 1) ^ N.Steep - N.Wall * math.exp(-math.max(r - N.Throat, 0) / N.WallWide)
end

function Water.over(sea: any, cx: number, cz: number, ease: ((number) -> number)?): any
	local function whirl(x: number, z: number, t: number): (number?, number, number, number, number)
		local dx, dz = x - cx, z - cz
		local r = sqrt(dx * dx + dz * dz)
		if r > N.Edge then
			return nil, 0, 0, 0, 1
		end
		r = math.max(r, 1)
		return r, Water.foam(dx, dz, r, t), -dz / r, dx / r, clamp((N.Edge - r) / N.Fade, 0, 1) * (ease and ease(t) or 1)
	end
	return {
		whirl = whirl,
		ground = function()
			return -900
		end,
		height = function(x: number, z: number, t: number): number
			local r, f = whirl(x, z, t)
			local base = sea.height(x, z, t)
			if not r then
				return base
			end
			local calm = clamp((r - 300) / 1700, 0.25, 1) -- the pull flattens the sea's own waves towards the throat
			return base * calm + Water.depth(r) + N.High * clamp(1.25 - r / 1700, 0, 1) * (f - 0.5)
		end,
		current = function(x: number, z: number, t: number): (number, number)
			local r, f, sx, sz = whirl(x, z, t)
			if not r then
				return 0, 0
			end
			local edge = clamp((N.Edge - r) / N.Fade, 0, 1)
			local breath = ease and ease(t) or 1
			local turn = min(N.Turn / r, N.Most) * edge
			local pull = N.Pull * min(N.Throat / r, 1.1) * edge * (1 + N.Swing * (2 * f - 1)) * breath
			return sx * turn - sz * pull, sz * turn + sx * pull
		end,
	}
end

return Water
