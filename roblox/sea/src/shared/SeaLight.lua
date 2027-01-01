--!strict
--!optimize 2
--!native
-- Purpose: light on the water, painted into its colours: the sky at a low angle, the sun's road, light through a crest, cloud shadows.
-- Dependencies: SeaConfig.Light (pure numbers; the colours of the hours come from ElysiumTheme.Sea.Sky through the caller).
-- Public: air(hours, hour, sunX, sunY, sunZ, grey) -> Air, shade(air, toEye x3, normal x3, through, glow x3, colour x3, foam, distance) -> r, g, b, cloud(x, z, t) -> 0..1, path(air, toEye x3, distance, x, z, t, cell) -> 0..1

local here = script.Parent :: any
local LIGHT = require(here:WaitForChild("SeaConfig")).Light

local SeaLight = {}
local sqrt, max, min, abs, clamp = math.sqrt, math.max, math.min, math.abs, math.clamp

-- toward / away / high: the sky low beside the sun, low on the other side, and overhead. sun: colour of its road. r, g, b in 0..1
export type Hour = { hour: number, toward: { number }, away: { number }, high: { number }, sun: { number }, road: number }
export type Air = { toward: { number }, away: { number }, high: { number }, sun: { number }, road: number, x: number, y: number, z: number, fx: number, fz: number, low: number, grey: number, wet: number?, rain: { number }?, rainTone: { number }? }

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

-- The sky of this hour, between the two nearest entries (hours rise; the list closes over midnight). grey 0..1 = a storm's lid.
function SeaLight.air(hours: { Hour }, hour: number, sx: number, sy: number, sz: number, grey: number): Air
	local n = #hours
	local a, b = hours[n], hours[1]
	for i = 1, n do
		if hours[i].hour <= hour then
			a, b = hours[i], hours[i % n + 1]
		end
	end
	local k = ((hour - a.hour) % 24) / max((b.hour - a.hour) % 24, 0.01)
	local function mix(p: { number }, q: { number }, lid: number): { number }
		local out = {}
		for c = 1, 3 do
			out[c] = p[c] + (q[c] - p[c]) * k
		end
		local tone = (out[1] + out[2] + out[3]) / 3 * (1 - 0.25 * lid)
		for c = 1, 3 do
			out[c] += (tone - out[c]) * lid
		end
		return out
	end
	local flat = max(sqrt(sx * sx + sz * sz), 1e-4)
	local road = (a.road + (b.road - a.road) * k) * (1 - 0.85 * grey) * smooth((sy + 0.08) / 0.12)
	return {
		toward = mix(a.toward, b.toward, grey * 0.6), away = mix(a.away, b.away, grey * 0.5), high = mix(a.high, b.high, grey * 0.6), sun = mix(a.sun, b.sun, 0),
		road = road, x = sx, y = sy, z = sz, fx = sx / flat, fz = sz / flat, low = 1 - smooth((sy - 0.15) / 0.7), grey = grey, rain = nil, rainTone = nil,
	}
end

-- The broken path of light under the sun, 0 beside it. It lies on the water between the eye and the sun, in pieces as large as the grid can hold.
function SeaLight.path(air: Air, vx: number, vy: number, vz: number, away: number, x: number, z: number, t: number, cell: number): number
	local P = LIGHT.Path
	local ahead = -(vx * air.fx + vz * air.fz)
	if ahead < 0.2 or air.road < 0.02 then
		return 0
	end
	local wide = P.Wide * ahead + P.Near / away
	local side = abs(vx * air.fz - vz * air.fx) / wide
	-- looking down steeper than the sun stands, there is little left to mirror
	local reach = (1 - (1 - P.Hollow) * smooth((vy - max(air.y, 0) - 0.02) / 0.3)) * smooth((away - P.Close[1]) / (P.Close[2] - P.Close[1]))
	if side >= 1.6 or reach <= 0 then
		return 0
	end
	local along, across = (x * air.fx + z * air.fz) / (cell * P.Along), (x * air.fz - z * air.fx) / (cell * P.Across)
	local piece = math.noise(across, along, t * P.Drift) + 0.5 * math.noise(across * 2.3, along * 1.9, 7.7 + t * P.Drift)
	-- whole at its heart, only single pieces at its sides
	return smooth((piece + 0.36 + 0.1 * air.low - 0.62 * side) / P.Soft) * (1 - smooth((side - 0.7) / 0.9)) * reach * (1 - smooth((away - P.Fade[1]) / (P.Fade[2] - P.Fade[1])))
end

-- The place on the water this far from the eye under the sun, aside = an angle to its left or right.
function SeaLight.under(air: Air, x: number, z: number, away: number, aside: number): (number, number)
	return x + (air.fx - air.fz * aside) * away, z + (air.fz + air.fx * aside) * away
end

-- v = unit vector to the eye, n = the surface, through = how thin the crest is (0..1), g = its glow, then the water's own colour, foam and distance,
-- clear = how much the floor shows (0..1), low = how deep in a trough (0..1), path = SeaLight.path.
function SeaLight.shade(air: Air, vx: number, vy: number, vz: number, nx: number, ny: number, nz: number, through: number, gr: number, gg: number, gb: number, r: number, g: number, b: number, foam: number, away: number, clear: number, low: number, path: number): (number, number, number)
	local facing = nx * vx + ny * vy + nz * vz
	-- clear shallow water shows its own colour: glare over it would only turn turquoise into mud
	local own = 1 - LIGHT.Clear * clear * (1 - foam)
	-- a crest between the eye and the sun lights up from inside
	local against = max(-(vx * air.fx + vz * air.fz), 0)
	local lit = min(through * (LIGHT.Through + LIGHT.ThroughSun * against * against * air.road * (0.4 + 0.6 * air.low)), 0.85)
	r += (gr - r) * lit
	g += (gg - g) * lit
	b += (gb - b) * lit
	-- what the water mirrors: small ripples the grid cannot hold keep it from ever becoming a clean mirror
	local rx, ry, rz = 2 * facing * nx - vx, abs(2 * facing * ny - vy), 2 * facing * nz - vz
	-- rain beats the ripples rough: the mirror goes dull
	local wetness = air.wet or 0
	local coarse = LIGHT.Rough + (LIGHT.Wet[1] - LIGHT.Rough) * wetness
	local slant = 1 - sqrt(facing * facing * (1 - coarse) + coarse)
	local s2 = slant * slant
	local mirror = min((0.02 + 0.98 * s2 * s2 * slant) * LIGHT.Sky, LIGHT.SkyMost) * (1 - 0.7 * foam) * own * (1 - LIGHT.Wet[2] * wetness)
	local side = (rx * air.fx + rz * air.fz) / max(sqrt(rx * rx + rz * rz), 1e-4) * 0.5 + 0.5
	side = side * side * side
	local up = smooth(ry / 0.55)
	local T, A, H = air.toward, air.away, air.high
	local mr, mg, mb = A[1] + (T[1] - A[1]) * side, A[2] + (T[2] - A[2]) * side, A[3] + (T[3] - A[3]) * side
	r += (mr + (H[1] - mr) * up - r) * mirror
	g += (mg + (H[2] - mg) * up - g) * mirror
	b += (mb + (H[3] - mb) * up - b) * mirror
	-- mist between the far crests, in the colour of the sky low in that direction
	local M = LIGHT.Mist
	local mist = M.Most * low * smooth((away - M.From) / (M.Full - M.From))
	if mist > 0 then
		local towards = 0.5 + 0.5 * against
		towards = towards * towards * towards
		r += (A[1] + (T[1] - A[1]) * towards - r) * mist
		g += (A[2] + (T[2] - A[2]) * towards - g) * mist
		b += (A[3] + (T[3] - A[3]) * towards - b) * mist
	end
	-- the veil of rain (air.rain = where the sky hangs it) swallows the far waves
	local rain, tone = air.rain, air.rainTone
	if rain and tone then
		local W = LIGHT.Rain
		local wet = W.Most * smooth((-(vx * rain[1] + vz * rain[2]) - W.Outer) / (W.Inner - W.Outer)) * smooth((away - W.From) / (W.Full - W.From))
		r, g, b = r + (tone[1] - r) * wet, g + (tone[2] - g) * wet, b + (tone[3] - b) * wet
	end
	-- a glow under the strokes of light, added to the water: mixed in, a warm sun on blue water turns brown. On clear water only slopes that face the sun keep it
	if path > 0 then
		local P, S = LIGHT.Path, air.sun
		local faces = smooth((nx * air.fx + nz * air.fz) * 5 + 0.1)
		local road = min(path * air.road * P.Most, 1) * (1 - LIGHT.Wet[3] * wetness) * (P.Low + (1 - P.Low) * air.low) * (1 - 0.6 * foam) * (1 - clear * (1 - faces) * 0.9)
		r, g, b = r + S[1] * road, g + S[2] * road, b + S[3] * road
	end
	return min(r, 1), min(g, 1), min(b, 1)
end

-- How bright it is under the drifting clouds: 1 in the open, less in a shadow.
function SeaLight.cloud(x: number, z: number, t: number): number
	local C = LIGHT.Cloud
	local u, v = (x + t * C.Wind[1]) / C.Size, (z + t * C.Wind[2]) / C.Size
	return 1 - C.Dark * smooth((math.noise(u, v, 2.3) + 0.4 * math.noise(u * 2.7, v * 2.7, 8.1) - 0.02) / 0.28)
end

return SeaLight
