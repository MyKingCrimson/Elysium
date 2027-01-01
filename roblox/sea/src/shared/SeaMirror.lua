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
local sqrt, sin, abs, min, max, clamp = math.sqrt, math.sin, math.abs, math.min, math.max, math.clamp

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
	-- of lights that hang close together one is enough: their streaks would run into each other
	local out: { number }, dirX: { number }, dirZ: { number } = {}, {}, {}
	for _, i in list do
		if #out == most then
			break
		end
		local dx, dz = lights[i].x - ex, lights[i].z - ez
		local far = sqrt(dx * dx + dz * dz) + 1e-6
		dx, dz = dx / far, dz / far
		local alone = true
		for n in out do
			if abs(dirX[n] - dx) + abs(dirZ[n] - dz) < M.Apart then
				alone = false
				break
			end
		end
		if alone then
			table.insert(out, i)
			table.insert(dirX, dx)
			table.insert(dirZ, dz)
		end
	end
	return out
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
			local high = wide * (1 + (SHEEN.Tall - 1) * abs(light.y - ey) / sqrt(flat * flat + (light.y - ey) ^ 2)) -- drawn out over an eye that stands nearly below it, it reaches round to more sides
			local half = if flat > high then math.asin(high / flat) + SHEEN.Stray else math.pi
			for side = 1, SHEEN.Sides do
				local off = abs(((side - 0.5) * step - turn + math.pi) % (2 * math.pi) - math.pi)
				if off < half + step / 2 then
					table.insert(into[side], glowing)
				end
			end
		end
	end
end

-- One mirror image is a streak of soft flecks that lie across, straight below its light as the eye sees it, from the image down towards the eye: a light that a calm swell breaks up.
-- Returns the middle of fleck k, half its width, half its length towards the eye, the way to the eye, and how bright it is: most far off, little near the eye, less towards both ends.
function SeaMirror.stroke(light: Light, ex: number, ey: number, ez: number, still: number, i: number, k: number, now: number): (number, number, number, number, number, number, number)
	local up = max(ey - still, 1)
	local lx, lz = light.x - ex, light.z - ez
	local flat = max(sqrt(lx * lx + lz * lz), 1)
	local toX, toZ = -lx / flat, -lz / flat
	local down = min(math.atan2(up + max(light.y - still, 1), flat) + (k - M.Above) * M.Step, 1.45) -- how far this fleck lies under the horizon, in radians
	local d = up / math.tan(down)
	local away = sqrt(d * d + up * up)
	-- the swell that runs south pushes the flecks aside and lights now this one, now that one
	local a, b = sin(k * 2.3 + i * 2.4 - now * 0.9), sin(k * 3.7 + i * 1.3 - now * 0.6)
	local off = if k < M.Above then (M.Above - k) / M.Above else (k - M.Above) / (M.Pieces + 1 - M.Above)
	local aside = (a * 0.4 + b * 0.6) * M.Sway * away * (0.3 + off)
	local wide = max(light.size / sqrt(flat * flat + (light.y - ey) ^ 2), M.Least) * away * (1 + 0.45 * b) * (1 - 0.35 * off)
	local lit = (1 - off * off) * (0.12 + 0.88 * clamp(0.5 + 0.55 * a + 0.3 * b, 0, 1))
	return ex - toX * d - toZ * aside, ez - toZ * d + toX * aside, wide, min(M.Thick * away * away / up, M.Most), toX, toZ, min(lit * (M.Dim[1] + (M.Dim[2] - M.Dim[1]) * (1 - up / away) ^ 3), 1)
end

return SeaMirror
