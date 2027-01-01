--!strict
--!native
-- Purpose: the picture of the great ash cloud over the Sunless Sea as the whole map sees it: a long low roof of ash with a torn top and a sagging belly, ash falling out of all of it, its dirt spreading into the sky and over the water.
-- Dependencies: none (pure sums over math.noise, so that it runs outside Studio too).
-- Public: Config; column(out, wide, high, x, look) paints one column into a buffer of RGBA (the picture's right half lies under its left one); covers(u, v, look) -> whether that spot lies in it. look = { time, phase, lean, night, pale }.
local AshStain = {}

local Config = {
	U = { -2.4, 2.4 }, -- the picture's ends, in half widths of the real bank (0 = its middle, +- 1 = its ends; beyond them it thins out)
	V = { -0.08, 1 }, -- its foot and top, in heights; below 0 lies the sea
	Aspect = 1.15, -- one half width in heights
	Roof = { High = 0.56, Roll = { 0.05, 0.03 }, Torn = 0.17, Soft = { 0.035, 0.07 } }, -- height of its top, how far that rolls, how ragged and how soft it is
	Belly = { High = 0.2, Sag = 0.2, Soft = 0.12 }, -- its underside
	Ends = { From = 0.95, Wind = 1.95, Lee = 2.38 }, -- where it starts to thin, and where it is gone on the side of the wind and on the other
	Rain = { Cover = 0.84, Lean = 0.3 }, -- the ash that falls out of it
	Veil = { Cover = 0.72, Deep = 0.2 }, -- its dirt in the sky round it
	Sea = 0.5, -- and on the water under it
	Tone = { Base = 0.4, Fold = 0.78, Edge = 0.12, Under = 0.1, Rain = 0.5, Mist = 0.35, Veil = 0.72, Night = 0.3, Rim = 2.6 }, -- its middle tone, the folds, the thin edge, how much darker its underside is, and the tones of rain, its foot and the veil; what a night leaves, the moon on its upper folds
	Creep = 0.0011, -- how fast it changes
	Drag = 0.0009, -- how fast it moves with the wind
	Show = { -- how it is put into the sky (AshStainView)
		Switch = "AshStain", -- Lighting attribute for tests: false = no cloud from afar
		Pixels = { 2040, 256 }, Panels = 6, -- the painted picture (its halves lie one under the other, for an image is at most 1,024 wide), over how many flat pieces
		Reach = 2600, -- studs from the eye: behind the painted far land (1,600) and nearly every cloud, before the painted sky
		See = 12000, Step = 1, -- studs from which a piece is drawn at all; studs the eye moves before they follow
		Nearest = 5400, -- nearer to the middle than this it grows no more (there the roof itself closes the sky)
		Grow = { 7000, 16000, 0.35 }, -- from the far side of the map it stands this much larger than true, so that it stays a landmark; it still grows with every step towards it
		Every = { 0, 90, 40, 40 }, -- seconds between two pictures, by quality level (0 = it stands still)
		Turn = 0.14, Dusk = 0.3, -- a new one also comes when it is seen from this much another direction (radians), or that much of the night has come or gone
		Phase = 3.2, -- how far along the cloud another direction looks
		Fade = 6, -- seconds in which the next picture comes, and then the last one goes
		Budget = 0.0003, First = 0.0015, -- seconds a frame for painting; the same while there is none yet
		Day = 21600, -- seconds after which its time starts again
		Map = 15500, -- studs from the map's middle: what lies further out are the towns behind their gates
		Pale = { 0.34, 0.08 }, -- how much of that haze is painted into the picture itself at the far end, and after how much change it is painted anew
		Haze = { 6000, 18000, 0.05, 0.55 }, -- studs between which the air's colour comes over it, least and most of it
		Mist = 1.6, -- as many times that at its foot
		Foot = { 0.66, 0.94 }, -- between these heights (from the top) the colour goes over to the foot's
		Night = { 0.15, 0.45 }, -- daylight between which the moon's colours go over into the day's
		Band = { Reach = 1590, Seen = 0.9, Above = 0.004, Step = 120 }, -- its dirt on the far water lies just before the painted land and sea; not where land stands above the horizon (looked for this high, every so many studs)
	},
}
AshStain.Config = Config

export type Look = { time: number, phase: number, lean: number, night: number, pale: number } -- phase: another stretch of cloud for another direction; lean -1 .. 1: where the wind goes, seen from here; night 0 .. 1; pale 0 .. 1: how much haze lies between

local noise, floor, abs, exp, max, min = math.noise, math.floor, math.abs, math.exp, math.max, math.min

local function smooth(a: number, b: number, v: number): number
	local t = (v - a) / (b - a)
	t = if t < 0 then 0 elseif t > 1 then 1 else t
	return t * t * (3 - 2 * t)
end

local function top(p: number, t: number): number
	local R = Config.Roof
	return R.High + R.Roll[1] * 2 * noise(p * 0.85, 2.7, t) + R.Roll[2] * 2 * noise(p * 2.4, 8.1, t)
end

-- How much of it there is at u, from its middle out to where it is haze.
local function ends(u: number, lean: number): number
	local E = Config.Ends
	local side = if lean < 0 then -u else u
	local out = if side > 0 then E.Wind + (E.Lee - E.Wind) * abs(lean) else E.Wind
	return smooth(out, E.From, abs(u))
end

-- Folds: long ones with finer and finer ones on them, drawn out sideways.
local function folds(x: number, y: number, t: number): number
	local a = abs(noise(x * 1.5, y * 1.1, t)) * 0.62 + abs(noise(x * 3.7 + 4, y * 2.9, t * 1.5)) * 0.4 + abs(noise(x * 8.3, y * 6.9 + 9, t * 2)) * 0.2
	return 0.35 * noise(x * 0.6, y * 0.8 + 3, t) + a + abs(noise(x * 19 + 2, y * 16, t * 2.6)) * 0.09 + noise(x * 41 + 6, y * 36, t * 3) * 0.025 - 0.27
end

function AshStain.covers(u: number, v: number, look: Look): boolean
	local p = u * Config.Aspect + look.phase - look.time * Config.Drag * look.lean
	local e = ends(u, look.lean)
	return e > 0.45 and v < top(p, look.time * Config.Creep) - 0.13 * (1 - e) + 0.05 * noise(p * 5, 1.5)
end

-- RGBA: the tone (0 dark .. 255 bright, the same in all three, the hour gives the colour) and how closed it is.
function AshStain.column(out: buffer, wide: number, high: number, x: number, look: Look)
	local R, B, N, V = Config.Roof, Config.Belly, Config.Tone, Config.V
	local u = Config.U[1] + (x + 0.5) / wide * (Config.U[2] - Config.U[1])
	local lean, night, t = look.lean, look.night, look.time * Config.Creep
	local p = u * Config.Aspect + look.phase - look.time * Config.Drag * lean
	local e = ends(u, lean)
	local far = smooth(2.4, 1.9, abs(u)) -- no edge of the picture ever shows
	local roof = top(p, t) - 0.13 * (1 - e)
	local belly = B.High + B.Sag * (noise(p * 1.25, 5.5, t) + 0.6 * noise(p * 3.1, 3.5, t))
	local softer = R.Soft[1] + R.Soft[2] * max(0, 0.5 + 1.4 * noise(p * 1.9, 6.6, t))
	local half = wide / 2
	local at = if x >= half then (high * half + x - half) * 4 else x * 4
	for y = 0, high - 1 do
		local v = V[2] - (y + 0.5) / high * (V[2] - V[1])
		local cover, tone = 0, 0
		if v <= 0 then -- its dirt on the water
			cover = Config.Sea * smooth(V[1], 0, v) * smooth(0, 0.7, e) * (0.85 + 0.6 * noise(p * 2, v * 60, t))
			tone = N.Base * 0.8
		else
			local wx = p * 1.35 + 0.25 * noise(p * 0.9, v * 1.6, t)
			local wy = v * 3.6 + 0.2 * noise(p * 1.1 + 5, v * 1.9, t)
			local away = v - roof
			-- veils: long and low, thinner the further off
			local veil = 0
			if away > -0.2 then
				local streak = 0.45 + 1.1 * noise(p * 0.6 - v * 1.2, v * 3.2, t) + 0.5 * noise(p * 1.9 - v * 2, v * 8.5, t) + 0.22 * noise(p * 6, v * 21, t)
				veil = Config.Veil.Cover * min(max(streak, 0), 1) * exp(-max(away, 0) / Config.Veil.Deep) * smooth(1, 0.8, v)
			end
			local a, s = 0, 0
			if away < 0.2 then
				local f = folds(wx, wy, t)
				local d = -away + f * R.Torn * (0.6 + 0.8 * smooth(-0.3, 0, away))
				a = smooth(-softer, softer, d)
				if a > 0 then
					local lit = f - folds(wx - 0.04, wy + 0.1, t) -- the day comes from above
					local calm = 0.25 + 0.9 * smooth(-0.15, 0.3, noise(p * 0.8 + 3, v * 1.7, t)) -- large stretches lie still and dark
					local edge = smooth(0.12, 0, d)
					s = N.Base + lit * N.Fold * calm + N.Edge * edge - N.Under * smooth(roof, belly, v)
					-- under the belly only falling ash
					local below = smooth(belly + B.Soft, belly - B.Soft, v + f * 0.1)
					if below > 0 then
						local q = p + v * Config.Rain.Lean * (if lean < 0 then -1 else 1)
						local fall = 0.78 + 0.8 * noise(q * 2.6, v * 0.7, t * 3) + 0.42 * noise(q * 8, v * 1.1, t * 4) + 0.14 * noise(q * 23, v * 2, t * 5)
						a *= 1 + (Config.Rain.Cover * min(max(fall, 0.35), 1.15) - 1) * below
						s += (N.Rain + N.Mist * smooth(0.2, 0, v) - s) * below * 0.8
					end
					if night > 0 then
						local moon = max(lit - 0.035, 0) * N.Rim * smooth(0.22, 0.02, d) * smooth(0.02, 0.25, noise(p * 1.7 + 8, 4.4, t))
						s = s * (1 - night * (1 - N.Night)) + moon * night
					end
				end
				a *= smooth(0, 0.55, e)
			end
			cover = 1 - (1 - a) * (1 - veil * smooth(0, 0.35, e + 0.2))
			tone = if cover > 0 then (s * a + N.Veil * (1 - night * (1 - N.Night)) * (cover - a)) / cover else 0
			cover *= 1 - 0.32 * smooth(0.2, 0, v) -- its foot is lost in grey haze
		end
		cover *= far
		tone += (N.Veil * (1 - night * 0.85) - tone) * look.pale -- far off its darks are haze too
		local c = if tone < 0 then 0 elseif tone > 1 then 255 else floor(tone * 255 + 0.5)
		local k = if cover < 0 then 0 elseif cover > 1 then 255 else floor(cover * 255 + 0.5)
		buffer.writeu32(out, at, c + c * 256 + c * 65536 + k * 16777216)
		at += wide * 2 -- four bytes a point, half the picture's width a row
	end
end

return AshStain
