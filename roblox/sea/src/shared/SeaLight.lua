--!strict
--!native
-- Purpose: light on the water, painted into its colours: the sky at a low angle, the sun's road, light through a crest, cloud shadows.
-- Dependencies: SeaConfig.Light (pure numbers; the colours of the hours come from ElysiumTheme.Sea.Sky through the caller).
-- Public: air(hours, hour, sunX, sunY, sunZ, grey) -> Air, shade(air, toEye x3, normal x3, through, glow x3, colour x3, foam, distance) -> r, g, b, cloud(x, z, t) -> 0..1

local here = script.Parent :: any
local LIGHT = require(here.SeaConfig).Light

local SeaLight = {}
local sqrt, max, min, abs, clamp = math.sqrt, math.max, math.min, math.abs, math.clamp

-- toward / away / high: the sky low beside the sun, low on the other side, and overhead. sun: colour of its road. r, g, b in 0..1
export type Hour = { hour: number, toward: { number }, away: { number }, high: { number }, sun: { number }, road: number }
export type Air = { toward: { number }, away: { number }, high: { number }, sun: { number }, road: number, x: number, y: number, z: number, fx: number, fz: number, low: number }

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
		road = road, x = sx, y = sy, z = sz, fx = sx / flat, fz = sz / flat, low = 1 - smooth((sy - 0.15) / 0.7),
	}
end

-- v = unit vector to the eye, n = the surface, through = how thin the crest is (0..1), g = its glow, then the water's own colour, foam and distance.
function SeaLight.shade(air: Air, vx: number, vy: number, vz: number, nx: number, ny: number, nz: number, through: number, gr: number, gg: number, gb: number, r: number, g: number, b: number, foam: number, away: number): (number, number, number)
	local facing = nx * vx + ny * vy + nz * vz
	-- bright shallow water shows its own colour: glare over it would only turn turquoise into mud
	local own = 1 - LIGHT.Clear * smooth((g - 0.17) / 0.16) * (1 - foam)
	-- a crest between the eye and the sun lights up from inside
	local against = max(-(vx * air.fx + vz * air.fz), 0)
	local lit = min(through * (LIGHT.Through + LIGHT.ThroughSun * against * against * air.road * (0.4 + 0.6 * air.low)), 0.85)
	r += (gr - r) * lit
	g += (gg - g) * lit
	b += (gb - b) * lit
	-- what the water mirrors: small ripples the grid cannot hold keep it from ever becoming a clean mirror
	local rx, ry, rz = 2 * facing * nx - vx, abs(2 * facing * ny - vy), 2 * facing * nz - vz
	local slant = 1 - sqrt(facing * facing * (1 - LIGHT.Rough) + LIGHT.Rough)
	local s2 = slant * slant
	local mirror = min((0.02 + 0.98 * s2 * s2 * slant) * LIGHT.Sky, LIGHT.SkyMost) * (1 - 0.7 * foam) * own
	local side = (rx * air.fx + rz * air.fz) / max(sqrt(rx * rx + rz * rz), 1e-4) * 0.5 + 0.5
	side = side * side * side
	local up = smooth(ry / 0.55)
	local T, A, H = air.toward, air.away, air.high
	local mr, mg, mb = A[1] + (T[1] - A[1]) * side, A[2] + (T[2] - A[2]) * side, A[3] + (T[3] - A[3]) * side
	r += (mr + (H[1] - mr) * up - r) * mirror
	g += (mg + (H[2] - mg) * up - g) * mirror
	b += (mb + (H[3] - mb) * up - b) * mirror
	-- the sun's road: broad and soft, no sparks. Flattened, because ripples smear it towards the eye
	local d = max((rx * air.x + rz * air.z) + ry * max(air.y, 0), 0)
	local d2 = d * d
	local d8 = d2 * d2 * d2 * d2
	local road = (LIGHT.RoadWide * d8 + LIGHT.RoadCore * d8 * d8 * d8 * d8) * air.road * own * (1 - 0.6 * foam) * (1 - smooth((away - LIGHT.RoadFade[1]) / (LIGHT.RoadFade[2] - LIGHT.RoadFade[1]))) * (0.25 + 0.75 * smooth(slant * 1.6))
	local S = air.sun
	-- light is added, not mixed in: mixing would turn blue water grey under a warm sun
	return min(r + S[1] * road, 1), min(g + S[2] * road * (1 - 0.06 * air.low), 1), min(b + S[3] * road * (1 - 0.12 * air.low), 1)
end

-- How bright it is under the drifting clouds: 1 in the open, less in a shadow.
function SeaLight.cloud(x: number, z: number, t: number): number
	local C = LIGHT.Cloud
	local u, v = (x + t * C.Wind[1]) / C.Size, (z + t * C.Wind[2]) / C.Size
	return 1 - C.Dark * smooth((math.noise(u, v, 2.3) + 0.4 * math.noise(u * 2.7, v * 2.7, 8.1) - 0.02) / 0.28)
end

return SeaLight
