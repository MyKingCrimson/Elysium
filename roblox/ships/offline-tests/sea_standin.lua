--!strict
-- Purpose: a stand-in for the sea thread's wave module, only for offline tests and films. Never installed.
-- Dependencies: none. Same shape as ShipSim's Sea type.
-- Public: Sea.make(kind) -> { height, ground, current, waves }.

local Sea = {}

local KINDS = {
	-- { crest to crest, height above mean, direction in degrees, sharpness }
	calm = { { 190, 1.2, 10, 0.2 }, { 80, 0.5, 40, 0.2 }, { 38, 0.22, -30, 0.2 } },
	rough = { { 440, 10.5, 8, 0.75 }, { 262, 4.4, -22, 0.6 }, { 131, 1.9, 35, 0.6 }, { 61, 0.75, -48, 0.5 }, { 33, 0.32, 20, 0.4 } },
	storm = { { 620, 19.5, 6, 0.8 }, { 350, 7.2, -20, 0.65 }, { 168, 2.7, 32, 0.6 }, { 74, 1.0, -45, 0.5 }, { 36, 0.4, 18, 0.4 } },
}
Sea.Kinds = KINDS
Sea.G = 36

function Sea.make(kind: string, floor: number?)
	local waves = {}
	for i, w in KINDS[kind] do
		local k = 2 * math.pi / w[1]
		local a = math.rad(w[3])
		waves[i] = { k = k, a = w[2], dx = -math.sin(a), dz = -math.cos(a), w = math.sqrt(Sea.G * k), q = w[4], p = i * 1.7 }
	end
	local sin, cos = math.sin, math.cos
	-- crests are sharper than troughs: a second harmonic, so no sideways step has to be undone
	local function height(x: number, z: number, t: number): number
		local h = 0
		for _, w in waves do
			local th = w.k * (w.dx * x + w.dz * z) - w.w * t + w.p
			h += w.a * (cos(th) + 0.25 * w.q * cos(2 * th) )
		end
		return h
	end
	return { height = height, ground = function() return floor or -200 end, waves = waves, sin = sin }
end

return Sea
