--!strict
--!native
-- Purpose: where burning oil lies and how hard it burns, worked out from time alone, the same on the server and on every screen.
-- Dependencies: OilConfig; the whirlpool's numbers are passed in (SeaConfig.Whirls), so the sums run anywhere.
-- Public: carry(whirl, x, z, seconds) -> x, z, r; back(whirl, x, z, seconds) -> x, z; left(p, t), size(p, t), strength(p, t), lit(p, t); pools(p, t, whirl?, out) -> count; oil(p, along, aside, t, size) -> film; fire(p, along, aside, t) -> 0..1, seconds; heart(p, along, aside, size) -> 0..1; reach(p, way x, way z, t, size) -> studs; heat(p, x, z, t, whirl?); feed(p, casks, t); pack(p), read(id, text).

local Config = require(script and script.Parent:WaitForChild("OilConfig") or "./OilConfig") :: any
local P, F = Config.Patch, Config.Sheet
local noise, abs = math.noise, math.abs
local sqrt, log, exp, cos, sin, atan2, min, max, clamp = math.sqrt, math.log, math.exp, math.cos, math.sin, math.atan2, math.min, math.max, math.clamp
local TAU = 2 * math.pi

local OilField = {}

-- x, z, born = where and when it burst; hx, hz = the ship's course (0, 0 when she lay still); fed, left0, was, goal = when it last got oil, seconds of oil and size at that moment, the size it grows to.
export type Patch = { id: number, owner: number, x: number, z: number, born: number, hx: number, hz: number, fed: number, left0: number, was: number, goal: number }
export type Whirl = { x: number, z: number, reach: number, fade: number, brim: number, stream: number, pull: number }

local function smooth(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

-- In the outer belt the stream fades in: the way is the same spiral, only walked more slowly.
local function belt(r: number, reach: number): number
	return -r - reach * log(max(reach - r, 1e-6))
end

-- Where the stream has taken a thing after so many seconds. Closed form: no steps, so nobody drifts apart.
function OilField.carry(w: Whirl, x: number, z: number, seconds: number): (number, number, number)
	local dx, dz = x - w.x, z - w.z
	local r0 = sqrt(dx * dx + dz * dz)
	if r0 >= w.reach - 0.01 or seconds <= 0 then
		return x, z, r0
	end
	local sink = w.pull * w.brim
	local inner = w.reach - w.fade
	local r = r0
	if r > inner then
		local from, rate = belt(r, w.reach), sink / w.fade
		local need = (from - belt(inner, w.reach)) / rate
		if seconds < need then
			local goal = from - rate * seconds
			local lo, hi = inner, r
			for _ = 1, 26 do
				local mid = (lo + hi) / 2
				if belt(mid, w.reach) > goal then
					hi = mid
				else
					lo = mid
				end
			end
			r, seconds = (lo + hi) / 2, 0
		else
			r, seconds = inner, seconds - need
		end
	end
	r = sqrt(max(r * r - 2 * sink * seconds, 1))
	local a = atan2(dz, dx) + w.stream / sink * log(max(r0, 1) / r)
	return w.x + cos(a) * r, w.z + sin(a) * r, r
end

-- The same way for one short step, a few multiplications: true enough for some frames, then ask carry() again.
function OilField.drift(w: Whirl, x: number, z: number, dt: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r2 = max(dx * dx + dz * dz, 1)
	local r = sqrt(r2)
	local share = clamp((w.reach - r) / w.fade, 0, 1) * dt / r2
	local sink, turn = w.pull * w.brim * share, w.stream * share
	return x - dx * sink - dz * turn, z - dz * sink + dx * turn
end

-- The way back: where the thing that lies here now was so many seconds ago.
function OilField.back(w: Whirl, x: number, z: number, seconds: number): (number, number)
	local dx, dz = x - w.x, z - w.z
	local r = sqrt(dx * dx + dz * dz)
	if r >= w.reach - 0.01 or seconds <= 0 then
		return x, z
	end
	r = max(r, 1)
	local sink, inner, r0 = w.pull * w.brim, w.reach - w.fade, r
	if r < inner then
		local need = (inner * inner - r * r) / (2 * sink)
		r0 = if seconds < need then sqrt(r * r + 2 * sink * seconds) else inner
		seconds -= need
	end
	if seconds > 0 and r0 >= inner then
		local goal = belt(r0, w.reach) + sink / w.fade * seconds
		local lo, hi = r0, w.reach
		for _ = 1, 26 do
			local mid = (lo + hi) / 2
			if belt(mid, w.reach) < goal then
				lo = mid
			else
				hi = mid
			end
		end
		r0 = (lo + hi) / 2
	end
	local a = atan2(dz, dx) - w.stream / sink * log(r0 / r)
	return w.x + cos(a) * r0, w.z + sin(a) * r0
end

function OilField.left(p: Patch, t: number): number
	return p.left0 - (t - p.fed)
end

function OilField.strength(p: Patch, t: number): number
	return smooth(OilField.left(p, t) / P.Fade)
end

function OilField.size(p: Patch, t: number): number
	local k = clamp((t - p.fed) / P.Spread, 0, 1)
	local full = p.was + (p.goal - p.was) * (1 - (1 - k) ^ 3)
	return full * (0.4 + 0.6 * OilField.strength(p, t))
end

-- How much taller the flames stand just after a cask has burst.
function OilField.flare(p: Patch, t: number): number
	local k = (t - max(p.fed, p.born + F.Ignite)) / P.FlareFor
	return if k < 0 or k > 1 then 1 else 1 + (P.Flare - 1) * sin(math.pi * sqrt(k))
end

-- 0 to 1: how far the whole patch has caught.
function OilField.lit(p: Patch, t: number): number
	return smooth((t - p.born - F.Ignite) / F.LightGrow)
end

local function along(p: Patch): number
	return if p.hx ~= 0 or p.hz ~= 0 then F.Long else 1
end

local function ragged(p: Patch, u: number, v: number): number
	local s = p.id * 7.31 % 97
	return noise(u / F.Bay[1], v / F.Bay[2], s) * F.Bays + noise(u / F.Tongue[1], v / F.Tongue[2], s + 11.7) * F.Tongues
end

-- The film of oil at a place of the patch as it lay when the cask burst (along her course, aside of it): above 0 there is oil, below 0 open water; 0.1 is a tenth of its reach from the edge. Second: the same before it tore open.
function OilField.oil(p: Patch, u: number, v: number, t: number, size: number): (number, number)
	local far = sqrt((u / along(p)) ^ 2 + v * v) / (P.Radius * F.Full * max(size, 0.01))
	local film = 1 - far + ragged(p, u, v)
	local whole = film
	local tear = F.TearFirst + (F.Tears - F.TearFirst) * smooth((t - p.born - F.TearFrom) / F.TearFor)
	if tear > 0 and film > 0 then
		film -= tear * max(1 - abs(noise(u / F.Tear[1], v / F.Tear[2], p.id * 3.17 % 89 + 40.5)) * F.TearWide, 0)
	end
	return film, whole
end

-- How far the oil reaches from the middle on this way (one long, in the patch's own measure).
function OilField.reach(p: Patch, wu: number, wv: number, size: number): number
	local whole = P.Radius * F.Full * size / sqrt((wu / along(p)) ^ 2 + wv * wv)
	local e = whole
	for _ = 1, 5 do
		e = (e + whole * max(1 + ragged(p, wu * e, wv * e), 0.1)) / 2
	end
	return e
end

-- 0 to 1: is this the heart, where the tall fire stands, or the thin film round it that only burns low?
function OilField.heart(p: Patch, u: number, v: number, size: number): number
	local far = sqrt((u / along(p)) ^ 2 + v * v) / (P.Radius * F.Full * max(size, 0.01))
	return 1 - smooth((far - F.Heart) / F.HeartEdge)
end

-- The fire on it: 0 before the front has come, 1 behind it; and how many seconds ago the front passed (less than 0: it is still to come).
function OilField.fire(p: Patch, u: number, v: number, t: number): (number, number)
	local lead = (t - p.born - F.Ignite) * F.Front - sqrt(u * u + v * v) - noise(u / F.Bay[1], v / F.Bay[2], p.id * 5.9 % 83 + 20.5) * F.FrontRagged
	return smooth(lead / F.FrontWide), lead / F.Front
end

-- The pools of a patch, four numbers each: x, z, radius, strength. A pool the throat has swallowed is left out. Returns how many.
function OilField.pools(p: Patch, t: number, whirl: Whirl?, out: { number }): number
	local size, strong = OilField.size(p, t), OilField.strength(p, t)
	if strong <= 0 or t < p.born then
		return 0
	end
	local radius, lit = P.Radius * size, OilField.lit(p, t)
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local long = if moving then P.Long else 1
	local turn = if moving then 0 else (p.id * 0.618034 % 1) * TAU -- a wake's outermost pools lie on its course, so that the next cask closes up
	local n = 0
	for i = 0, P.Blots - 1 do
		local x, z = p.x, p.z
		if i > 0 then
			local a = turn + (i - 1) / (P.Blots - 1) * TAU
			local far = radius * P.BlotAt * (if moving and i % 3 == 1 then 1.12 else 0.88 + 0.24 * ((p.id * 7 + i * 3) % 5) / 4)
			local along, aside = cos(a) * far * long, sin(a) * far
			x, z = x + hx * along - hz * aside, z + hz * along + hx * aside
		end
		local own = strong
		if whirl then
			local r
			x, z, r = OilField.carry(whirl, x, z, t - p.born)
			own *= smooth((r - P.Gone) / P.Gone)
		end
		if own > 0.01 then -- not yet caught is not gone: it stays in the list with no heat
			own *= lit
			out[n * 4 + 1], out[n * 4 + 2], out[n * 4 + 3], out[n * 4 + 4] = x, z, radius * P.Blot * (if i == 0 or (moving and i % 3 == 1) then P.Main else 1), own
			n += 1
		end
	end
	return n
end

-- How hard the oil burns at a place of the sea: the very film that is drawn, seen from the other side. It spares the last stretch to every edge: nobody is hurt by water that looks black.
function OilField.heat(p: Patch, x: number, z: number, t: number, whirl: Whirl?): number
	local strong = OilField.strength(p, t)
	if strong <= 0 or t < p.born + F.Ignite then
		return 0
	end
	if whirl then
		strong *= smooth((sqrt((x - whirl.x) ^ 2 + (z - whirl.z) ^ 2) - P.Gone) / P.Gone)
		x, z = OilField.back(whirl, x, z, t - p.born)
	end
	local dx, dz = x - p.x, z - p.z
	local moving = p.hx ~= 0 or p.hz ~= 0
	local hx, hz = if moving then p.hx else 1, p.hz
	local u, v = dx * hx + dz * hz, dz * hx - dx * hz
	local size = OilField.size(p, t)
	local film = OilField.oil(p, u, v, t, size) - F.Safe
	return if film > 0 then smooth(film / F.Edge) * OilField.fire(p, u, v, t) * strong * (F.Thin + (1 - F.Thin) * OilField.heart(p, u, v, size)) else 0
end

-- More oil into a burning patch: its place and drift stay, it burns longer and grows from the size it has. Oil is never lost below MostBurn.
function OilField.feed(p: Patch, casks: number, t: number)
	local size = OilField.size(p, t)
	local left = min(max(OilField.left(p, t), 0) + P.Burn * casks, P.MostBurn)
	p.was, p.left0, p.fed = size, left, t
	p.goal = clamp((left / P.Burn) ^ P.Grow, max(size, 1), P.MostSize)
end

function OilField.new(id: number, owner: number, x: number, z: number, hx: number, hz: number, casks: number, t: number, water: number?): Patch
	return {
		water = water or 1, id = id, owner = owner, x = x, z = z, born = t, hx = hx, hz = hz,
		fed = t, left0 = min(P.Burn * casks, P.MostBurn), was = P.From, goal = clamp(casks ^ P.Grow, 1, P.MostSize),
	}
end

-- One short text per patch goes to the screens, once when it bursts and once whenever it is fed.
function OilField.pack(p: Patch): string
	return string.format("%d,%.1f,%.1f,%.2f,%.2f,%.2f,%.2f,%.1f,%.2f,%.2f,%d", p.owner, p.x, p.z, p.born, p.hx, p.hz, p.fed - p.born, p.left0, p.was, p.goal, p.water)
end

function OilField.read(id: number, text: string): Patch?
	local v = {}
	for s in string.gmatch(text, "[^,]+") do
		local n = tonumber(s)
		if not n or n ~= n then
			return nil
		end
		table.insert(v, n)
	end
	if #v ~= 11 then
		return nil
	end
	return { id = id, owner = v[1], x = v[2], z = v[3], born = v[4], hx = v[5], hz = v[6], fed = v[4] + v[7], left0 = v[8], was = v[9], goal = v[10], water = v[11] }
end

return OilField
