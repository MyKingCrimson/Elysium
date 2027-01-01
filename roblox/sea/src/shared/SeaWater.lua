--!strict
--!native
--!optimize 2
-- Purpose: one body of water as pure functions of place and server time: height, slope, current and tide (no instances). Sea builds three of them.
-- Dependencies: SeaConfig, SeaWhirl, SeaBeast, and the field it is given (SeaField). Runs the same on server, client and in the offline Luau tool.
-- Public: build(own) -> Water (its functions are listed in Sea), setClock, tide. Heights are the world's. t is always workspace:GetServerTimeNow().

local here = script.Parent :: any
local Config = require(here:WaitForChild("SeaConfig"))
local Whirl = require(here:WaitForChild("SeaWhirl"))
local Beast = require(here:WaitForChild("SeaBeast"))

local SeaWater = {}

local sin, cos, sqrt, exp, log, max, min, clamp, floor = math.sin, math.cos, math.sqrt, math.exp, math.log, math.max, math.min, math.clamp, math.floor
local TAU = math.pi * 2
local WRAP = Config.Wrap
local COUNT = #Config.Regions
local Shore, Great, Tide = Config.Shore, Config.Great, Config.Tide

export type Disturbance = {
	kind: string, -- "swell" | "ring" | "hollow" | "hush" | "rogue"
	x: number, z: number, t0: number, t1: number, radius: number,
	height: number?, dirX: number?, dirZ: number?, speed: number?, span: number?, spin: number?, strength: number?,
}

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

---------------------------------------------------------------- waves, unpacked once
type Packed = { n: number, k: { number }, w: { number }, dx: { number }, dz: { number }, A: { number }, Q: { number }, ph: { number }, L: { number }, fade: { number } }
local packed: { Packed } = {}
for i, region in Config.Regions do
	local p: Packed = { n = #region.waves, k = {}, w = {}, dx = {}, dz = {}, A = {}, Q = {}, ph = {}, L = {}, fade = {} }
	for j, wave in region.waves do
		local k = TAU / wave.L
		-- snapped so that the wave closes after WRAP seconds
		local turns = floor(sqrt(Config.Gravity * k) * WRAP / TAU + 0.5)
		p.k[j], p.w[j] = k, turns * TAU / WRAP
		p.dx[j], p.dz[j] = cos(math.rad(wave.dir)), sin(math.rad(wave.dir))
		p.A[j], p.L[j], p.ph[j] = wave.A, wave.L, (i * 2.39 + j * 1.71) % TAU
		p.Q[j] = wave.Q / (k * wave.A * #region.waves) * min(1, k * wave.A * #region.waves) -- crests never fold over
		p.fade[j] = 1 / (Shore.FadeBase + Shore.FadePerL * wave.L)
	end
	packed[i] = p
end
local WB = floor(WRAP / Shore.BreakerPeriod + 0.5) * TAU / WRAP

---------------------------------------------------------------- the clock, one for every water
local epoch, clockScale = 0, 1
local daySeconds, nightSeconds = Tide.DaySeconds, Tide.NightSeconds

-- WorldTime's epoch and scale (WT_Epoch, WT_Scale); the tide follows the game clock and the moon.
function SeaWater.setClock(e: number, scale: number, day: number?, night: number?)
	epoch, clockScale = e, scale
	daySeconds, nightSeconds = day or daySeconds, night or nightSeconds
end

local STATES = { "high", "ebb", "low", "flood", "high" }

-- ebb 0 (high water) .. 1 (low water), the moon's pull 0.6..1, the state, and real seconds until the next state.
function SeaWater.tide(t: number): (number, number, string, number)
	local cycle = daySeconds + nightSeconds
	local run = (t - epoch) * clockScale / cycle
	local n = floor(run)
	local pos = (run - n) * cycle
	local clock = if pos < daySeconds then 6 + pos / daySeconds * 12 else 18 + (pos - daySeconds) / nightSeconds * 12
	-- the morning before noon still belongs to last night's moon
	local night = if clock < 12 then n - 1 else n
	local pull = Tide.Spring[night % 4 + 1]
	local h = clock % 12
	local ebb, state, edge
	if h < Tide.HighEnds then
		ebb, state, edge = 0, 1, Tide.HighEnds
	elseif h < Tide.EbbEnds then
		ebb, state, edge = smooth((h - Tide.HighEnds) / (Tide.EbbEnds - Tide.HighEnds)), 2, Tide.EbbEnds
	elseif h < Tide.LowEnds then
		ebb, state, edge = 1, 3, Tide.LowEnds
	elseif h < Tide.FloodEnds then
		ebb, state, edge = 1 - smooth((h - Tide.LowEnds) / (Tide.FloodEnds - Tide.LowEnds)), 4, Tide.FloodEnds
	else
		ebb, state, edge = 0, 5, 12 + Tide.HighEnds
	end
	local function posOf(c: number): number
		return if c < 18 then (c - 6) / 12 * daySeconds else daySeconds + (c - 18) / 12 * nightSeconds
	end
	local start = clock - h
	local to = start + edge
	if clock < 6 then
		clock += 24
		to += 24
	end
	local left = if to > 30 then posOf(30) - posOf(clock) + posOf(to - 24) else posOf(to) - posOf(clock)
	return ebb, pull, STATES[state], left / clockScale
end

-- What a place always is; the drawn surface keeps one per vertex so that only the waves are worked out each time.
export type Place = {
	weights: { number }, range: number, breaker: number, great: number, hold: number,
	shore: number, outX: number, outZ: number, bed: number, rise: number, -- rise: to meet a river (SeaField.mouth)
	waves: { number }?, coast: { number }?, grain: { number }?, -- what never changes at this spot, worked out once by the drawn surface
}

-- id = its name, base = height of the still water, bottom = where the next water's realm begins, field = its ground and regions (SeaField),
-- whirl = its great whirlpool (SeaConfig.Whirls) or nil, tide = whether it has one.
export type Own = { id: string, base: number, bottom: number, field: any, whirl: any, tide: boolean }

function SeaWater.build(own: Own)
	local Field, base = own.field, own.base
	local Sea = { id = own.id, base = base, bottom = own.bottom, field = Field, whirlpool = own.whirl, tide = SeaWater.tide, sunk = base + Shore.Sunk }

	local roughFrom, roughTo, roughT0, roughT1 = 1, 1, 0, 1
	local roughAt, roughNow = -1, 1
	local disturbances: { Disturbance } = {}

	-- Weather: wave size goes from one share to another between two server times (1 = the region's own waves).
	function Sea.setRough(from: number, to: number, t0: number, t1: number)
		roughFrom, roughTo, roughT0, roughT1 = from, to, t0, max(t1, t0 + 0.01)
		roughAt = -1
	end

	function Sea.rough(t: number): number
		return roughFrom + (roughTo - roughFrom) * smooth((t - roughT0) / (roughT1 - roughT0))
	end

	-- At most Config.MaxDisturbances records; replace the whole list when one starts or ends.
	function Sea.setDisturbances(list: { Disturbance })
		disturbances = list
	end

	-- The leviathans near the surface, as records { who, path }; replace the whole list when one changes.
	local beasts: { Beast.Beast } = {}
	function Sea.setBeasts(list: { any })
		local out = {}
		for _, record in list do
			local b = Beast.build(record)
			if b and #out < Config.Beasts.Most then
				table.insert(out, b)
			end
		end
		beasts = out
	end

	function Sea.beasts(): { Beast.Beast }
		return beasts
	end

	-- All of them together: rise, white water, what is left of the waves, how dark and smooth.
	local function beastly(x: number, z: number, t: number): (number, number, number, number)
		local y, foam, calm, dark = 0, 0, 1, 0
		for _, b in beasts do
			local by, bf, bc, bd = Beast.at(b, x, z, t)
			y += by
			foam, calm, dark = max(foam, bf), calm * bc, max(dark, bd)
		end
		return y, foam, calm, dark
	end

	---------------------------------------------------------------- the surface
	local function newPlace(): Place
		return { weights = table.create(COUNT, 0), range = 0, breaker = 0, great = 0, hold = 1, shore = 0, outX = 0, outZ = 0, bed = 0, rise = 0 }
	end
	local scratch = newPlace()
	local weights = scratch.weights
	-- what the last prepare() worked out for its place
	local pTide, pBreaker, pGreat, pDepth, pShore, pBed, pOutX, pOutZ, pRough, pHush = 0, 0, 0, 0, 0, 0, 0, 0, 1, 1
	local pT = 0

	local tideT, tideNow = -1, 0
	local function tideShare(t: number): number
		if not own.tide then
			return 0
		elseif t ~= tideT then
			local ebb, pull = Sea.tide(t)
			tideT, tideNow = t, ebb * pull
		end
		return tideNow
	end

	local function gather(x: number, z: number, into: Place)
		local share = into.weights
		Field.weights(x, z, share)
		local range, breaker, great = 0, 0, 0
		for i = 1, COUNT do
			local w = share[i]
			if w > 0.004 then
				local r = Config.Regions[i]
				range += r.range * w
				breaker += r.breaker * w
				great += r.great * w
			end
		end
		local hold = Field.hold(x, z)
		local calm = 0.35 + 0.65 * hold
		into.range, into.hold, into.breaker, into.great = range * hold, hold, breaker * calm, great * calm
		into.shore, into.outX, into.outZ = Field.shore(x, z)
		into.bed = Field.bed(x, z)
		into.rise = Field.mouth(x, z)
		local even = 1 - 0.9 * min(into.rise / 4, 1) -- no breaker runs up a river
		into.breaker, into.great = into.breaker * even, into.great * even
	end

	local function use(place: Place, x: number, z: number, t: number)
		weights = place.weights
		pTide = base + place.rise - place.range * tideShare(t)
		pShore, pOutX, pOutZ, pBed = place.shore, place.outX, place.outZ, place.bed
		pDepth = pTide - pBed
		pBreaker, pGreat = place.breaker, place.great
		if t ~= roughAt then -- the same for every corner of one moment
			roughAt, roughNow = t, Sea.rough(t)
		end
		pRough = roughNow
		pHush = 1
		for _, d in disturbances do
			if d.kind == "hush" then
				local env = smooth((t - d.t0) / 6) * (1 - smooth((t - d.t1 + 8) / 8))
				local r = sqrt((x - d.x) ^ 2 + (z - d.z) ^ 2)
				pHush *= 1 - (d.strength or 1) * env * (1 - smooth((r - d.radius * 0.5) / (d.radius * 0.5)))
			end
		end
		pT = t % WRAP
	end

	local function prepare(x: number, z: number, t: number)
		gather(x, z, scratch)
		use(scratch, x, z, t)
	end

	-- One Gerstner sum over the regions that matter here: rise, sideways motion and how far the crest folds (0..1).
	local function swell(x: number, z: number, minL: number): (number, number, number, number)
		local y, ox, oz, fold = 0, 0, 0, 0
		local lim = max(0, pDepth) * Shore.BedShare
		local out = pShore - Shore.FadeFrom
		if out <= 0 or pDepth <= 0 then
			return 0, 0, 0, 0
		end
		local scale = pRough * pHush
		for i = 1, COUNT do
			local share = weights[i] * scale
			if share > 0.004 then
				local p = packed[i]
				for j = 1, p.n do
					if p.L[j] >= minL then
						local f = out * p.fade[j]
						local a = p.A[j] * share * (if f >= 1 then 1 else f * f * (3 - 2 * f))
						if a > lim then
							a = lim
						end
						local dx, dz = p.dx[j], p.dz[j]
						local th = p.k[j] * (dx * x + dz * z) - p.w[j] * pT + p.ph[j]
						local c = cos(th)
						y += a * c
						fold += p.Q[j] * a * p.k[j] * c
						local q = p.Q[j] * a * sin(th)
						ox -= q * dx
						oz -= q * dz
					end
				end
			end
		end
		return y, ox, oz, fold
	end

	-- The same for a corner of the drawn grid, which stands still: the region's share, the fading at the shore and the place in every wave are
	-- kept as seven numbers per wave (height, phase, turn, fold, sideways x, z, region's share); only the moment changes.
	local function wavesAt(place: Place, x: number, z: number, minL: number): { number }
		local list = { minL }
		local out = pShore - Shore.FadeFrom
		for i = 1, COUNT do
			local share = place.weights[i]
			if share > 0.0015 and out > 0 then
				local p = packed[i]
				for j = 1, p.n do
					if p.L[j] >= minL then
						local f = out * p.fade[j]
						local dx, dz, n = p.dx[j], p.dz[j], #list
						list[n + 1] = p.A[j] * share * (if f >= 1 then 1 else f * f * (3 - 2 * f))
						list[n + 2] = p.k[j] * (dx * x + dz * z) + p.ph[j]
						list[n + 3] = p.w[j]
						list[n + 4] = p.Q[j] * p.k[j]
						list[n + 5], list[n + 6], list[n + 7] = p.Q[j] * dx, p.Q[j] * dz, share
					end
				end
			end
		end
		place.waves = list
		return list
	end
	local function swellAt(place: Place, x: number, z: number, minL: number): (number, number, number, number)
		if pShore <= Shore.FadeFrom or pDepth <= 0 then
			return 0, 0, 0, 0
		end
		local list = place.waves
		if not list or list[1] ~= minL then
			list = wavesAt(place, x, z, minL)
		end
		local waves = list :: { number }
		local y, ox, oz, fold = 0, 0, 0, 0
		local lim, scale, now = pDepth * Shore.BedShare, pRough * pHush, pT
		for j = 2, #waves, 7 do
			if waves[j + 6] * scale <= 0.004 then
				continue
			end
			local a = min(waves[j] * scale, lim)
			local th = waves[j + 1] - waves[j + 2] * now
			local c, q = a * cos(th), a * sin(th)
			y += c
			fold += waves[j + 3] * c
			ox -= q * waves[j + 4]
			oz -= q * waves[j + 5]
		end
		return y, ox, oz, fold
	end

	-- Past this many studs from the shore even the wave's long back is flat.
	local GREAT_END = Great.From + 2.6 * Great.Back * (Great.Width + Great.WidthFar)

	-- Where the great wave stands now for this stretch of coast: studs from the shore, 0..1 of its run, seconds into the period.
	local function stagger(x: number, z: number): number
		return Great.Stagger * (sin(x * 0.00061 + 1.3) + cos(z * 0.00053 + x * 0.00017))
	end
	local function greatAt(late: number): (number, number)
		local tau = (pT + late) % Great.Period
		local run = tau / Great.Travel
		return if run < 1 then Great.From * (1 - run) ^ 1.5 else 0, tau
	end

	-- The waves that run at the shore, and the great wave. Returns rise, white water 0..1 and how much the great wave lifts here.
	-- What the coast is at one spot, whatever the hour: share of the breakers, bend of their line, their phase, the great wave's delay, unevenness and reach.
	local function coastAt(x: number, z: number, into: { number }): { number }
		local D = pShore
		local along = 1.1 * sin(x * 0.0043 + z * 0.0021) + 0.9 * sin(z * 0.0051 - x * 0.0016)
		local e = max(D, 0)
		into[1] = 1 - smooth((D - Shore.BreakerFrom) / (Shore.BreakerTo - Shore.BreakerFrom))
		into[2] = along
		into[3] = TAU * (e / Shore.BreakerL + 0.35 * log(1 + e / 60)) + along
		into[4] = stagger(x, z)
		into[5] = 0.86 + 0.14 * sin(x * 0.0031 - z * 0.0027)
		into[6] = 1 - smooth(D / Great.DrawReach)
		return into
	end
	local passing: { number } = table.create(6, 0)
	local function shoreWaves(x: number, z: number, place: Place?): (number, number, number)
		local D = pShore
		if D > GREAT_END or pBreaker + pGreat < 0.01 then
			return 0, 0, 0
		end
		local coast = passing
		if place then
			coast = place.coast or coastAt(x, z, table.create(6, 0))
			place.coast = coast
		else
			coastAt(x, z, passing)
		end
		local d = max(pDepth, 0)
		local rough = 0.7 + 0.3 * pRough
		local y, foam, lift = 0, 0, 0
		-- the steady breakers
		local far = coast[1]
		if far > 0 then
			local along = coast[2]
			local ph = coast[3] + WB * pT
			local s = ph + 0.55 * sin(ph)
			local c = 0.5 + 0.5 * cos(s)
			local crest = c * c * (0.6 + 0.4 * c)
			local grow = smooth(d / Shore.BreakerDepth)
			local a = pBreaker * rough * pHush * far * (Shore.BreakerEdge + (Shore.Breaker - Shore.BreakerEdge) * grow)
			a *= 0.75 + 0.25 * sin(pT * TAU / 72 + along * 2) -- they come in sets
			y += a * (crest - 0.3)
			foam = smooth((crest - 0.62) / 0.3) * clamp(1.5 - d / 11, 0, 1) * min(1, pBreaker * 1.4)
		end
		if pGreat > 0.01 then
			local at, tau = greatAt(coast[4])
			local run = tau / Great.Travel
			-- the shore is drawn bare, then the last thin sheet runs up, then all of it slides back
			local draw = smooth((run - 0.3) / 0.45) * (1 - smooth((run - 0.86) / 0.13))
				+ 0.8 * smooth((tau - Great.Travel - 5) / 9) * (1 - smooth((tau - Great.Travel - 14) / 16))
			local up = smooth((run - 0.9) / 0.1) * (1 - smooth((tau - Great.Travel - 2) / 9))
			local reach = coast[6]
			y += pGreat * pHush * (up * Great.Runup - draw * Great.Draw) * reach
			if run < 1.06 then
				local s = D - at
				local w = Great.Width + Great.WidthFar * smooth(at / Great.Full)
				s /= w * (if s > 0 then Great.Back else Great.Front)
				if s < 3 and s > -3 then
					local H = Great.Edge + Great.Height * smooth((at + 60) / Great.Full) ^ Great.Fade
					H *= pGreat * rough * pHush * coast[5]
					H *= smooth(tau / 9) * (1 - smooth((run - 0.97) / 0.09))
					H = min(H, Great.DepthShare * d + Great.Edge)
					local bell = exp(-s * s)
					lift = H * bell
					y += lift
					-- it breaks from the crest forward and leaves a white road behind it
					local broke = 1 - smooth((at - 500) / 700)
					local white = if s < 0 then bell else exp(-s * 1.1)
					foam = max(foam, broke * white * smooth(H / 2.5) * (if s < 0 then smooth((bell - 0.25) / 0.4) else 1))
				end
			end
		end
		return y, foam, lift
	end

	-- Leviathans, storms and skills that move the water. Returns rise and white water.
	local function disturbed(x: number, z: number, t: number): (number, number)
		local y, foam = 0, 0
		for _, d in disturbances do
			if d.kind ~= "hush" and t > d.t0 and t < d.t1 then
				local age = t - d.t0
				local env = smooth(age / 2.5) * smooth((d.t1 - t) / 3)
				local h = d.height or 0
				local speed = d.speed or 0
				local dx, dz = x - d.x, z - d.z
				if d.kind == "swell" then -- a hump over something that moves under the surface, with a trailing wake
					local ux, uz = d.dirX or 1, d.dirZ or 0
					dx -= ux * speed * age
					dz -= uz * speed * age
					local along, side = dx * ux + dz * uz, dx * uz - dz * ux
					local r = d.radius
					local hump = exp(-(along * along / (r * r * 2.6) + side * side / (r * r)))
					y += env * h * hump
					if along < 0 and along > -r * 7 then
						local arm = math.abs(side) + along * 0.45
						local w = r * 0.45
						local wake = exp(-(arm / w) ^ 2) * (1 + along / (r * 7))
						y += env * h * 0.3 * wake
						foam = max(foam, env * wake * 0.7)
					end
				elseif d.kind == "ring" then -- one circle running outward
					local r = sqrt(dx * dx + dz * dz)
					local at = speed * age
					local s = (r - at) / d.radius
					if s < 3 and s > -3 then
						local fall = smooth(age / 0.4) * (1 - (age / (d.t1 - d.t0))) / (1 + at / (d.radius * 6))
						y += h * fall * (exp(-s * s) - 0.45 * exp(-(s + 1.5) ^ 2))
						foam = max(foam, fall * exp(-(s + 0.5) ^ 2 * 2))
					end
				elseif d.kind == "hollow" then -- drawn down, and turning if it has spin
					local r = sqrt(dx * dx + dz * dz) / d.radius
					if r < 3 then
						y -= env * h * (exp(-r * r) - 0.22 * exp(-(r - 1.5) ^ 2 * 3))
						if d.spin then
							foam = max(foam, env * smooth(1.4 - r) * (0.35 + 0.35 * sin(math.atan2(dz, dx) * 3 + r * 5 - t * d.spin * 2)))
						end
					end
				elseif d.kind == "rogue" then -- a wall of water, steep in front, `span` studs long
					local ux, uz = d.dirX or 1, d.dirZ or 0
					local s = dx * ux + dz * uz - speed * age
					local side = math.abs(dx * uz - dz * ux)
					local span = d.span or 1200
					s = -s / (d.radius * (if s < 0 then 1.6 else 0.6))
					if s < 3 and s > -3 and side < span then
						local crest = env * exp(-s * s) * (1 - smooth(side / span * 1.6 - 0.6))
						y += h * crest * smooth(pDepth / 40)
						foam = max(foam, crest * 0.8 * smooth(1 - math.abs(s + 0.15) * 2.4))
					end
				end
			end
		end
		return y, foam
	end

	local WHIRL = own.whirl :: any
	-- Whether the great whirlpool reaches this place. Its middle lies far from every other region, so a box is enough.
	local function whirls(x: number, z: number): boolean
		return WHIRL ~= nil and math.abs(x - WHIRL.x) < WHIRL.reach and math.abs(z - WHIRL.z) < WHIRL.reach
	end

	-- The great whirlpool at this place: studs from its middle, white arm 0..1 (strong pull) and the way its water runs; nil outside it.
	function Sea.whirl(x: number, z: number, t: number): (number?, number, number, number)
		if not whirls(x, z) then
			return nil, 0, 0, 0
		end
		local r, arm = Whirl.arm(WHIRL, x, z, t)
		local m = max(r, 1)
		return if r < WHIRL.reach then r else nil, arm, -(z - WHIRL.z) / m, (x - WHIRL.x) / m
	end

	---------------------------------------------------------------- public: reading the water

	-- Height of the visible surface at x, z (the waves' sideways motion is already undone).
	function Sea.height(x: number, z: number, t: number): number
		prepare(x, z, t)
		local by = 0
		if #beasts > 0 then
			local _, calm
			by, _, calm = beastly(x, z, t)
			pHush *= calm
		end
		local _, ox, oz = swell(x, z, 0)
		_, ox, oz = swell(x - ox, z - oz, 0)
		local y = swell(x - ox, z - oz, 0)
		local s = shoreWaves(x, z)
		return pTide + y + s + by + (if #disturbances > 0 then (disturbed(x, z, t)) else 0) + (if whirls(x, z) then (Whirl.shape(WHIRL, x, z, t)) else 0)
	end

	-- Height, unit normal and velocity of the water there: y, nx, ny, nz, vx, vy, vz.
	function Sea.sample(x: number, z: number, t: number): (number, number, number, number, number, number, number)
		local e = 3
		local y = Sea.height(x, z, t)
		local later = Sea.height(x, z, t + 0.1)
		local sx = (Sea.height(x + e, z, t) - y) / e
		local sz = (Sea.height(x, z + e, t) - y) / e
		local n = 1 / sqrt(sx * sx + sz * sz + 1)
		local cx, cz = Sea.current(x, z, t)
		-- water at a crest moves with the wave, in a trough against it
		prepare(x, z, t)
		local _, ax, az = swell(x, z, 0)
		prepare(x, z, t + 0.1)
		local _, bx, bz = swell(x, z, 0)
		return y, -sx * n, n, -sz * n, cx + (bx - ax) * 10, (later - y) * 10, cz + (bz - az) * 10
	end

	-- The still water level (tide and holds, no waves). Compare it with the ground to know if a place is dry.
	function Sea.level(x: number, z: number, t: number): number
		prepare(x, z, t)
		return pTide
	end

	-- The same from the tide's range at a place (Place.range), for those who ask about one place again and again.
	function Sea.still(range: number, t: number): number
		return base - range * tideShare(t)
	end

	function Sea.depth(x: number, z: number, t: number): number
		prepare(x, z, t)
		return pDepth
	end

	-- Slow drift of the water in studs/s: the region's own stream, the tide going out or in, and whirlpools.
	function Sea.current(x: number, z: number, t: number): (number, number)
		prepare(x, z, t)
		local cx, cz = 0, 0
		for i = 1, COUNT do
			local w = weights[i]
			if w > 0.004 then
				local d = Config.Regions[i].drift
				cx += d[1] * w
				cz += d[2] * w
			end
		end
		local open = if own.tide then smooth(pShore / 1500) else 1 -- below, the stream goes south past every island
		cx *= open
		cz *= open
		local outX, outZ, D = pOutX, pOutZ, pShore
		-- the tide pulls out on the ebb and pushes in on the flood, strongest over the flats
		local pull = (tideShare(t + 1) - tideShare(t)) * 700 * (1 - smooth(D / 1800)) * smooth((D + 40) / 80)
		tideT = -1
		cx += outX * pull
		cz += outZ * pull
		for _, d in disturbances do
			if d.kind == "hollow" and d.spin and t > d.t0 and t < d.t1 then
				local env = smooth((t - d.t0) / 2.5) * smooth((d.t1 - t) / 3)
				local dx, dz = x - d.x, z - d.z
				local r = max(sqrt(dx * dx + dz * dz), 1)
				local q = r / d.radius
				local turn = env * d.spin * min(q, 1) * 2 * exp(-max(q - 1, 0) * 1.4) * 10
				cx += -dz / r * turn - dx / r * turn * 0.35
				cz += dx / r * turn - dz / r * turn * 0.35
			end
		end
		for _, b in beasts do
			local bx, bz = Beast.pull(b, x, z, t)
			cx += bx
			cz += bz
		end
		if whirls(x, z) then
			local wx, wz = Whirl.current(WHIRL, x, z, t)
			cx += wx
			cz += wz
		end
		return cx, cz
	end

	Sea.bed = Field.bed
	Sea.shore = Field.shore
	Sea.region = Field.region
	Sea.deepness = Field.deepness

	-- 0 over shallows and the reefs, 1 over the open deep: how soon the water closes to the eye (SeaClear).
	function Sea.open(x: number, z: number, t: number): number
		local near = Config.Look.Clear
		local s = clamp((Sea.depth(x, z, t) - near[1]) / (near[2] - near[1]), 0, 1)
		return s * s * (3 - 2 * s) * (1 - Sea.place(x, z).weights[Field.Index.reefs])
	end

	-- True where this sea is the water: not on land, not at the city copies in the far south. Of the height it knows nothing: choose the water first (Sea.at).
	function Sea.covers(x: number, z: number): boolean
		return z < Config.Look.HideZ and Field.shore(x, z) > -Config.Shore.LandSink
	end

	-- For the drawn surface only. place() reads the ground once per vertex; surface() then gives the moved point and what colours it.
	function Sea.place(x: number, z: number): Place
		local place = newPlace()
		gather(x, z, place)
		return place
	end

	-- Seconds until the crest of the next great wave passes this spot, and how strong it is on this coast (0 = none comes here).
	function Sea.nextGreat(x: number, z: number, t: number): (number, number)
		local strength = Sea.place(x, z).great
		if strength < 0.01 then
			return math.huge, 0
		end
		pT = t % WRAP
		local _, tau = greatAt(stagger(x, z))
		local share = clamp(Field.shore(x, z) / Great.From, 0, 1)
		return ((1 - share ^ (2 / 3)) * Great.Travel - tau) % Great.Period, strength
	end

	-- How strongly the great wave is laying itself down at this stretch of shore now, 0..1.
	function Sea.mercy(place: Place, x: number, z: number, t: number): number
		if place.great < 0.01 or place.shore > Great.DrawReach then
			return 0
		end
		pT = t % WRAP
		local coast = place.coast
		local _, tau = greatAt(if coast then coast[4] else stagger(x, z))
		return smooth((tau / Great.Travel - 0.92) / 0.08) * (1 - smooth((tau - Great.Travel - 5) / 9)) * min(1, place.great)
	end

	-- minL drops waves too short for the caller's grid. Returns y, sidewaysX, sidewaysZ, white water 0..1,
	-- depth of the water there (waves included), fold of the swell 0..1, the great wave's lift, still water depth, how much a leviathan smooths it, her own share of the rise.
	function Sea.surface(place: Place, x: number, z: number, t: number, minL: number): (number, number, number, number, number, number, number, number, number, number)
		use(place, x, z, t)
		local y, ox, oz, fold = swellAt(place, x, z, minL)
		local s, foam, lift = shoreWaves(x, z, place)
		local dy, df, bed = 0, 0, pBed
		local by, dark = 0, 0
		if #beasts > 0 then
			local bf, calm
			by, bf, calm, dark = beastly(x + ox, z + oz, t) -- where this corner stands
			y, ox, oz, fold, df = y * calm, ox * calm, oz * calm, fold * calm, bf
		end
		if #disturbances > 0 then
			local foams
			dy, foams = disturbed(x, z, t)
			df = max(df, foams)
		end
		if whirls(x, z) then
			local wy, wf = Whirl.shape(WHIRL, x, z, t, minL)
			dy += wy
			df = max(df, wf)
			bed += wy -- its throat falls through the floor and is no shallow
		end
		y += pTide + s + dy + by
		return y, ox, oz, max(foam, df), y - bed, fold, lift, pDepth, dark, by
	end

	-- Where the water of a rest place stands and how far it has moved sideways, for many things that float far out (burning oil): rise, sideways x, z.
	-- One place serves every spot of a small field. No shore waves: only from 1,500 studs off the shore, 5,000 where the great wave comes.
	function Sea.ride(place: Place, x: number, z: number, t: number): (number, number, number)
		use(place, x, z, t)
		local y, ox, oz = swell(x, z, 0)
		if #beasts > 0 then
			local by, _, calm = beastly(x + ox, z + oz, t)
			y, ox, oz = y * calm + by, ox * calm, oz * calm
		end
		if #disturbances > 0 then
			y += (disturbed(x, z, t))
		end
		if whirls(x, z) then
			y += (Whirl.shape(WHIRL, x, z, t))
		end
		return y + pTide, ox, oz
	end

	return Sea
end

export type Water = typeof(SeaWater.build(nil :: any))

return SeaWater
