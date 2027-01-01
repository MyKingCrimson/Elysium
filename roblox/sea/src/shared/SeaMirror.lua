--!strict
--!native
-- Purpose: where the lights of a roof stand in the water below it, and how the calm waves stretch, push and break them. Plain numbers, no Roblox instances.
-- Dependencies: SeaConfig.Mirror. The lights are BelowRoof.lights(): { x, y, z, size, colour }, world places.
-- Public: glows(lights, glow, eye x3, most, now, into) fills SeaSurface.glows: for each direction round the eye (SeaConfig.Sheen.Sides) the soft ones that lie there; the rest is for the small sharp ones: spot(light, ex, ey, ez, still) -> x, z, distance; choose(lights, eye x3, look x2, still, most) -> { index }; stroke(light, eye x3, still, i, piece, now) -> x, z, long, wide, toX, toZ, share.

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local M = Config.Mirror

export type Light = { x: number, y: number, z: number, size: number, colour: any, soft: boolean? }
export type Glow = { x: number, y: number, z: number, wide: number, r: number, g: number, b: number }

local SeaMirror = {}
local sqrt, sin, abs, min, max = math.sqrt, math.sin, math.abs, math.min, math.max

-- A mirror shows a light where the straight line from the eye to its image under the water meets the surface.
function SeaMirror.spot(light: Light, ex: number, ey: number, ez: number, still: number): (number, number, number)
	local up = max(ey - still, 1)
	local share = up / (up + max(light.y - still, 1))
	local dx, dz = (light.x - ex) * share, (light.z - ez) * share
	return ex + dx, ez + dz, sqrt(dx * dx + dz * dz)
end

-- The lights worth drawing: ahead, near enough on the water, the biggest first, near or far: so they spread to the horizon. A low angle mirrors more.
function SeaMirror.choose(lights: { Light }, ex: number, ey: number, ez: number, lookX: number, lookZ: number, still: number, most: number): { number }
	local list: { number }, worth: { [number]: number } = {}, {}
	for i, light in lights do
		local x, z, d = SeaMirror.spot(light, ex, ey, ez, still)
		if light.size > 0 and not light.soft and d > M.From and d < M.To and ((x - ex) * lookX + (z - ez) * lookZ) > d * M.Ahead then
			worth[i] = light.size * (0.4 + 0.6 * d / sqrt(d * d + (ey - still) ^ 2))
			table.insert(list, i)
		end
	end
	table.sort(list, function(a, b)
		return worth[a] > worth[b] or (worth[a] == worth[b] and a < b)
	end)
	for i = #list, most + 1, -1 do
		list[i] = nil
	end
	return list
end

-- The soft glows that look widest from here, whichever way the eye turns. The last ones fade towards the first that is left out, so none of them jumps in.
function SeaMirror.glows(lights: { Light }, glow: (number, number) -> number, ex: number, ey: number, ez: number, most: number, now: number, into: { { Glow } })
	local SHEEN = Config.Sheen
	local list: { number }, worth: { [number]: number } = {}, {}
	for i, light in lights do
		if light.soft and light.size > 0 then
			local d = sqrt((light.x - ex) ^ 2 + (light.y - ey) ^ 2 + (light.z - ez) ^ 2)
			worth[i] = light.size / d * (0.15 + (1 - min(abs(light.y - ey) / d, 1)) ^ 2) -- what hangs overhead shows only to an eye that looks straight down
			table.insert(list, i)
		end
	end
	table.sort(list, function(a, b)
		return worth[a] > worth[b] or (worth[a] == worth[b] and a < b)
	end)
	local least = if list[most + 1] then worth[list[most + 1]] else 0
	for side = 1, SHEEN.Sides do
		into[side] = into[side] or {}
		table.clear(into[side])
	end
	for n = 1, min(most, #list) do
		local i = list[n]
		local light, k = lights[i], glow(list[n], now) * min((worth[i] - least) / (worth[i] * 0.25), 1)
		if k > 0 then
			local wide = light.size * SHEEN.Wide
			local glowing = { x = light.x, y = light.y, z = light.z, wide = wide, r = light.colour.R * k, g = light.colour.G * k, b = light.colour.B * k }
			local flat = sqrt((light.x - ex) ^ 2 + (light.z - ez) ^ 2)
			local turn, step = math.atan2(light.z - ez, light.x - ex), 2 * math.pi / SHEEN.Sides
			local half = if flat > wide then math.asin(wide / flat) + SHEEN.Stray else math.pi
			for side = 1, SHEEN.Sides do
				local off = abs(((side - 0.5) * step - turn + math.pi) % (2 * math.pi) - math.pi)
				if off < half + step / 2 then
					table.insert(into[side], glowing)
				end
			end
		end
	end
end

-- One mirror image is a few pieces, one under the other as the eye sees them, each lying across: the light a calm swell breaks up.
-- Returns the middle of piece k, half its length towards the eye and half its width, the way to the eye, and how much of the light it gives back.
function SeaMirror.stroke(light: Light, ex: number, ey: number, ez: number, still: number, i: number, k: number, now: number): (number, number, number, number, number, number, number)
	local x, z, d = SeaMirror.spot(light, ex, ey, ez, still)
	local up = max(ey - still, 1)
	local far = sqrt((light.x - ex) ^ 2 + (light.y - ey) ^ 2 + (light.z - ez) ^ 2)
	local away = sqrt(d * d + up * up)
	local toX, toZ = (ex - x) / max(d, 1), (ez - z) / max(d, 1)
	local low = up / away
	-- two slow waves of different length pass under it: they push the pieces aside and show now this one, now that one
	local a, b = sin(x * 0.085 + z * 0.06 + now * 1.15 + i + k * 1.9), sin(z * 0.17 - x * 0.04 + now * 1.9 + i * 2.4 - k * 2.6)
	local middle = (M.Pieces + 1) / 2
	local off = (k - middle) / middle
	local aside = (a * 0.7 + b * 0.3) * M.Sway * away
	local along = min((off + 0.25 * b) * M.Spread * away / max(low, 0.02), d * 0.6)
	local wide = max(light.size / far, M.Least) * away / 2 * (1 - 0.35 * abs(off))
	local lit = (1 - 0.45 * abs(off)) * (0.55 + 0.45 * a * b + 0.25 * a)
	return x + toX * along - toZ * aside, z + toZ * along + toX * aside, min(wide * 0.55 / max(low, 0.02), M.Most), wide * M.Across, toX, toZ,
		max(lit, 0) * (M.Dim[1] + (M.Dim[2] - M.Dim[1]) * (1 - low) ^ 2)
end

return SeaMirror
