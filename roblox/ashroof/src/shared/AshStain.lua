--!strict
--!native
-- Purpose: the picture of the great ash cloud over the Sunless Sea as the whole map sees it: a boiling bank, a tower in its middle, its top torn off and smeared away by the wind.
-- Dependencies: none (pure sums over math.noise, so that it runs outside Studio too).
-- Public: Config; puffs(time) -> where every billow stands then; column(out, wide, high, x, time, puffs) paints one column into a buffer of RGBA; covers(u, v) -> whether that spot lies in it.
local AshStain = {}

local Config = {
	U = { -1.3, 3.3 }, -- the picture's ends, in half widths of the bank (0 = its middle, +- 1 = its ends; the smear goes on to the right)
	Aspect = 1.113, -- one half width in heights of the picture
	Seed = 11,
	Bank = { High = 0.17, Ends = 0.55, Count = 34, Size = { 0.08, 0.2 } }, -- height of the bank, how much of the width its ends take, its great billows
	Tower = { At = -0.22, Wide = 0.5, High = 0.56, Lean = 0.34, Count = 46, Size = { 0.08, 0.19 } }, -- the tower over its middle, and how far the wind leans it
	Heads = { Each = 9, Size = { 0.22, 0.62 }, Out = 0.8 }, -- small billows on every great one, in radii of it
	Smear = { From = 0.02, To = 3.3, High = 0.7, Thick = 0.22, Rise = 0.1, Thin = 0.78, Pull = 0.95, Count = 26, Out = 1.55, Size = { 0.07, 0.15 } }, -- its top, drawn out by the wind: where it lies, how thick, how much is gone at its end, how ragged the wind pulls it, the billows it takes along and how far
	Veil = { Cover = 0.5, Deep = 0.5, To = 0.75 }, -- ash that falls out of the smear: how thick, how far down, how far along
	Rag = 0.2, -- how ragged every billow's edge is
	Merge = 46, -- how sharply one billow stands off from the next
	Soft = 0.016, -- how soft its edge is
	Light = { -0.42, 0.66, 0.62 }, -- where the day comes from: left, above, in front
	Tone = { Low = 0.2, High = 1, Under = 0.7, Foot = 0.3, Crease = 0.55 }, -- darkest and brightest tone, the gaps between the heads, how much darker its foot is, how deep the folds
	Boil = 0.02, -- how fast the billows rise and sink, in radians a second
	Swell = 0.13, -- how far they swell and shrink
	Drag = 0.0035, -- how fast the smear runs out
	Show = { -- how it is put into the sky (AshStainView)
		Switch = "AshStain", -- Lighting attribute for tests: false = no cloud from afar
		Pixels = { 1020, 320 }, Panels = 6, -- the painted picture, over how many flat pieces
		Reach = 2600, -- studs from the eye: behind the painted far land (1,600) and nearly every cloud, before the painted sky
		See = 12000, Step = 1, -- studs from which a piece is drawn at all; studs the eye moves before they follow
		Nearest = 5400, -- nearer to the middle than this it grows no more (there the roof itself closes the sky)
		Grow = { 7000, 16000, 0.35 }, -- from the far side of the map it stands this much larger than true, so that it stays a landmark; it still grows with every step towards it
		Every = { 0, 60, 24, 24 }, -- seconds between two pictures, by quality level (0 = it stands still)
		Fade = 6, -- seconds in which the next picture comes, and then the last one goes
		Budget = 0.0003, First = 0.0015, -- seconds a frame for painting; the same while there is none yet
		Day = 86400, -- seconds after which its time starts again
		Map = 15500, -- studs from the map's middle: what lies further out are the towns behind their gates
		Haze = { 6000, 18000, 0.08, 0.26 }, -- studs between which the air's colour comes over it, least and most of it
		Mist = 1.5, -- as many times that at its foot
		Foot = { 0.7, 0.98 }, -- between these heights (from the top) the colour goes over to the foot's
		Darkest = 0.13, -- what a night leaves of its colour
		Ember = { 0.15, 0.45, 0.4 }, -- by night fires glow dimly under it: daylight between which that ends, and how strong it is
	},
}
AshStain.Config = Config

export type Puffs = { n: number, x: { number }, y: { number }, z: { number }, r: { number }, head: { boolean }, long: { number }, thin: { number } }

local noise, floor, sqrt, exp, abs, max, min, sin, cos = math.noise, math.floor, math.sqrt, math.exp, math.abs, math.max, math.min, math.sin, math.cos
local PI = math.pi

local function smooth(a: number, b: number, v: number): number
	local t = (v - a) / (b - a)
	t = if t < 0 then 0 elseif t > 1 then 1 else t
	return t * t * (3 - 2 * t)
end

-- An even spread of numbers without chance: the same cloud for everybody.
local function pick(i: number, k: number): number
	local s = sin(i * 127.1 + k * 311.7 + Config.Seed * 74.7) * 43758.5453
	return s - floor(s)
end

-- Every billow at this time. x and y in heights of the picture, z towards the eye.
function AshStain.puffs(time: number): Puffs
	local B, T, H = Config.Bank, Config.Tower, Config.Heads
	local out: Puffs = { n = 0, x = {}, y = {}, z = {}, r = {}, head = {}, long = {}, thin = {} }
	local long, thin = 1, 1 -- how far the wind has drawn it out, how much of it is left
	local function add(x: number, y: number, z: number, r: number, head: boolean)
		local n = out.n + 1
		out.long[n], out.thin[n] = long, thin
		out.n, out.x[n], out.y[n], out.z[n], out.r[n], out.head[n] = n, x, y, z, r, head
	end
	local function great(i: number, x: number, y: number, size: { number }, scale: number)
		local turn = time * Config.Boil * (0.6 + 0.8 * pick(i, 4))
		local r = (size[1] + (size[2] - size[1]) * pick(i, 3)) * scale * (1 + Config.Swell * 0.5 * sin(turn + i))
		local cx, cy, cz = x + r * 0.1 * sin(turn * 0.7 + i * 2), y + r * 0.12 * sin(turn * 0.8 + i * 3), pick(i, 5) * 0.12
		add(cx, cy, cz, r, false)
		for k = 1, H.Each do -- heads over the half that is seen, turning slowly upwards
			local a = (k + pick(i, 10 + k)) / H.Each * 2 * PI + turn * 0.12
			local out2 = sqrt(pick(i, 30 + k)) * H.Out
			local hr = r * (H.Size[1] + (H.Size[2] - H.Size[1]) * pick(i, 50 + k)) * (1 + Config.Swell * sin(turn * 1.7 + k * 2.4))
			add(cx + cos(a) * out2 * r * long, cy + sin(a) * out2 * r, cz + sqrt(1 - out2 * out2) * r * 0.85, hr, true)
		end
	end
	for i = 1, B.Count do
		local u = -1 + 2 * (i - 0.5 + (pick(i, 1) - 0.5) * 0.9) / B.Count
		local ends = smooth(1.12, 1.12 - B.Ends, abs(u))
		great(i, u * Config.Aspect * 0.94, B.High * ends * (0.2 + 0.9 * pick(i, 2)), B.Size, 0.35 + 0.65 * ends)
	end
	for i = 1, T.Count do -- from its foot to its top, narrower in the middle, wide again where the wind takes it
		local v = (i - 0.5) / T.Count
		local wide = T.Wide * (1 - 0.62 * smooth(0, 0.5, v) + 0.45 * smooth(0.5, 1, v))
		local side = (pick(i + 100, 1) * 2 - 1) * wide
		great(i + 100, (T.At + side + T.Lean * v * v) * Config.Aspect, 0.1 + T.High * v, T.Size, 1 - 0.15 * v)
	end
	local S = Config.Smear
	for i = 1, S.Count do -- torn from its top, smaller and smaller as they blow away
		local far = (i - pick(i + 200, 1) * 0.8) / S.Count
		long, thin = 1 + 2.2 * far, smooth(1, 0.3, far)
		local u = T.At + T.Lean * 0.8 + S.Out * far ^ 1.3
		great(i + 200, u * Config.Aspect, S.High + 0.02 + S.Rise * far * 0.4 + (pick(i + 200, 2) - 0.45) * S.Thick * 0.7 * (1 - far * 0.6), S.Size, 1 - 0.72 * far)
	end
	return out
end

local function smear(u: number, v: number, t: number, drag: number): (number, number)
	local S, V = Config.Smear, Config.Veil
	local far = (u - S.From) / (S.To - S.From)
	if far < 0 or far > 1.02 then
		return 0, 0
	end
	local on = max(far, 0)
	local middle = S.High + S.Rise * on + 0.03 * noise(u * 1.3 - drag, 5.5, t)
	local pulled = noise(u * 1.5 - drag * 2, v * 13 - u * 0.9, t + 8) + 0.6 * noise(u * 3.4 - drag * 4, v * 33 - u * 2, t + 4) + 0.35 * noise(u * 9 - drag * 9, v * 60 - u * 3, t)
	local lump = abs(noise(u * 4.2 - drag * 4, v * 6, t * 2)) * (1 - on)
	local thick = S.Thick * (1 - 0.45 * on) * smooth(0, 0.08, far)
	local d = thick - abs(v - middle) * (if v > middle then 1.5 else 1) + pulled * S.Pull * (0.05 + 0.12 * on) + lump * 0.2 - 0.05 * on - 0.05
	local cover = smooth(-0.03, 0.06, d) * (1 - S.Thin * on)
	local below = middle - v
	if below > 0 and far < V.To then -- what falls out of it, blown back a little
		local streak = 0.5 + 0.9 * noise((u + below * 0.55) * 7 - drag * 5, v * 0.9, t + 3) + 0.4 * noise((u + below * 0.55) * 19 - drag * 9, v * 1.4, t)
		cover = max(cover, V.Cover * max(streak, 0) * smooth(V.Deep + 0.18, 0.05, below) * smooth(0, 0.12, far) * smooth(V.To, V.To * 0.4, far))
	end
	return min(cover, 1), 0.5 + 0.5 * pulled + 0.25 * on + 0.5 * (v - middle) / S.Thick * 0.4
end

-- Is this spot (half widths, heights of the picture) inside the cloud? A plain shape, for what it hides.
function AshStain.covers(u: number, v: number): boolean
	local S, T, B = Config.Smear, Config.Tower, Config.Bank
	local far = (u - S.From) / (S.To - S.From)
	local k = (u - T.At - T.Lean * 0.5) / (T.Wide * 1.1)
	local bank = (B.High + B.Size[1]) * smooth(1.08, 1.08 - B.Ends, abs(u))
	return v < max(bank, (T.High + 0.18) * exp(-k * k * k * k)) or (far > 0 and far < 0.5 and abs(v - S.High - S.Rise * far) < S.Thick * 0.4)
end

local depth, tone, closed = {}, {}, {} -- one column, used again and again

-- RGBA: the tone (0 dark .. 255 bright, the same in all three, the hour gives the colour) and how closed it is.
function AshStain.column(out: buffer, wide: number, high: number, x: number, time: number, puffs: Puffs)
	local L, N, soft = Config.Light, Config.Tone, Config.Soft
	local u = Config.U[1] + (x + 0.5) / wide * (Config.U[2] - Config.U[1])
	local px, t, drag = u * Config.Aspect, time * 0.004, time * Config.Drag
	local rag: { number } = {}
	for y = 1, high do
		depth[y], tone[y], closed[y] = 0, 0, 0
		rag[y] = 9
	end
	local X, Y, Z, R, head, long, thin = puffs.x, puffs.y, puffs.z, puffs.r, puffs.head, puffs.long, puffs.thin
	for i = 1, puffs.n do
		local r = R[i]
		local dx, reach, still = (px - X[i]) / long[i], r * 1.16, thin[i]
		local left = reach * reach - dx * dx
		if left > 0 then
			local half, cy, cz = sqrt(left), Y[i], Z[i]
			for y = max(1, floor((1 - cy - half) * high)), min(high, floor((1 - cy + half) * high) + 1) do
				local v = 1 - (y - 0.5) / high
				local n = rag[y]
				if n == 9 then
					n = 1.5 * abs(noise(px * 8 + 0.4 * v, v * 8, t)) + 0.95 * abs(noise(px * 19, v * 19 + 3, t * 1.6 + 5)) + 0.55 * abs(noise(px * 43 + 7, v * 43, t * 2.2)) - 0.72
					rag[y] = n
				end
				local dy = v - cy
				local rr = r * (1 + Config.Rag * n)
				local d2 = dx * dx + dy * dy
				local inside = rr - sqrt(d2)
				if inside > -soft then
					local c = smooth(-soft, soft + (1 - still) * 0.06, inside) * still
					if c > closed[y] then
						closed[y] = c
					end
					local nz = sqrt(max(rr * rr - d2, 0))
					local lit = (dx * L[1] + dy * L[2] + nz * L[3]) / rr
					local s = 0.5 + 0.5 * lit
					local w = exp((cz + nz) * Config.Merge) * c -- the nearest counts most, its neighbours soften the seam
					tone[y] += w * s * s * (if head[i] then 1 else N.Under)
					depth[y] += w
				end
			end
		end
	end
	local ends = smooth(Config.U[1], Config.U[1] + 0.06, u) * smooth(Config.U[2], Config.U[2] - 0.5, u)
	for y = 1, high do
		local v = 1 - (y - 0.5) / high
		local a = closed[y]
		if v < 0.06 and abs(u) < 0.85 then -- no gap under the foot
			a = max(a, smooth(0.06, 0.03, v) * smooth(0.85, 0.75, abs(u)))
		end
		local s = if depth[y] > 0 then (tone[y] / depth[y] + N.Crease * rag[y]) * (1 - N.Foot * smooth(0.3, 0, v)) else 0
		if a < 1 or v > 0.45 then
			local cover, grey = smear(u, v, t, drag)
			if a == 0 then
				s = grey
			else
				local over = cover * smooth(0.5, 0.7, v) * smooth(0.15, 1.1, u) -- the wind has the top of the tower already
				s = s + (grey - s) * max(over, 1 - a)
			end
			a = 1 - (1 - a) * (1 - cover)
		end
		a *= ends * smooth(1, 0.95, v) * (0.5 + 0.5 * smooth(0, 0.08, v)) -- no edge of the picture ever shows, and its foot is lost in the mist
		s = N.Low + (N.High - N.Low) * (if s < 0 then 0 elseif s > 1 then 1 else s)
		local c = floor(s * 255 + 0.5)
		buffer.writeu32(out, ((y - 1) * wide + x) * 4, c + c * 256 + c * 65536 + floor(a * 255 + 0.5) * 16777216)
	end
end

return AshStain
