--!strict
-- Purpose: how "to rest" moves: a flat soft shadow on its feet, the one who lies asleep in the shadow's place, and the dark strip that warns. Worked out, not baked, so that what is seen and what strikes are the same.
-- Dependencies: none (maths only). AmariaRestPoses (what clients draw), AmariaReach (what strikes) and tools/amaria/rest_pack.py (the models) read the same numbers.
-- Public: Stages[1..4], rig(stage) -> bones, shadow(stage, clip, seconds, pace?) -> Shape, points(stage, shape) -> places and ways, put(pose, prefix, places, ways, across?, each?), person(pose, stage, clip, seconds, step), strip(stage, seconds) -> studs, how dark; reach(stage), fades(stage).
local RestMotion = {}

local V = Vector3.new
RestMotion.Links = 11 -- each of the three flat ones hangs on this many stretches, one bone at every end
local N, FINE = RestMotion.Links, 3

-- Studs: length and width of the shadow, of the sleeper. Seconds of a blow: the strip has reached its end, it lets itself fall, it is down, it lifts itself off again, it stands, all is over.
RestMotion.Stages = {
	{ long = 8.4, wide = 6.2, flat = 2.2, base = V(1, 0, 0.3), bow = 4, at = { 0.6, 0.75, 0.97, 2.0, 2.8, 3.0 }, idle = 6, die = 4.2 },
	{ long = 8.2, wide = 6.6, flat = 0, base = V(0, 0, 1.5), bow = 6, at = { 0.65, 0.82, 1.06, 2.3, 3.2, 3.4 }, idle = 6, die = 4.4 },
	{ long = 10, wide = 7.2, flat = 0, base = V(0, 0, 0), bow = 8, at = { 0.72, 0.92, 1.18, 2.6, 3.6, 3.8 }, idle = 7, die = 4.8, sleeper = { long = 10.5, wide = 5.2 } },
	{ long = 15.5, wide = 9.4, flat = 0, base = V(0, 0, 0), bow = 15, at = { 0.85, 1.08, 1.38, 3.0, 4.2, 4.4 }, idle = 8, die = 5.2, sleeper = { long = 16.5, wide = 6.2 } },
} :: { any }
RestMotion.HitSeconds = 1

local STAGES = RestMotion.Stages
local ASIDE = V(0.62, 0, 0.78).Unit -- where the first one's shadow lies before it sits up: behind and beside them
RestMotion.Body = { -- of somebody who still stands on their own legs: parent, pivot
	Chest = { pivot = V(0, 2.7, 0) }, Head = { parent = "Chest", pivot = V(0, 4.7, 0) }, ArmR = { parent = "Chest", pivot = V(-1.5, 4.45, 0) }, ArmL = { parent = "Chest", pivot = V(1.5, 4.45, 0) },
	LegR = { pivot = V(-0.5, 2.7, 0) }, LegL = { pivot = V(0.5, 2.7, 0) },
} :: { [string]: { parent: string?, pivot: Vector3 } }

export type Shape = { base: Vector3, long: number, flat: number, lean: number, bow: number, from: number, sway: number, toe: number, wave: number, phase: number }

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function part(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- At rest: upright, its head bowed a little. lean and bow in degrees, forward above 0; bow is what its upper part (from `from` on) leans further.
local function standing(stage: number): Shape
	local s = STAGES[stage]
	return { base = s.base, long = s.long, flat = s.flat, lean = 0, bow = s.bow, from = 0.45, sway = 0, toe = 0, wave = 0, phase = 0 }
end

function RestMotion.length(stage: number, clip: string): number
	local s = STAGES[stage]
	return if clip == "Strike" then s.at[6] elseif clip == "Die" then s.die elseif clip == "Hit" then RestMotion.HitSeconds else s.idle
end

function RestMotion.shadow(stage: number, clip: string, t: number, pace: number?): Shape
	local s, k = STAGES[stage], standing(stage)
	local turn = 2 * math.pi * t / s.idle
	k.sway, k.bow = 0.022 * s.long * math.sin(turn), k.bow + 2.5 * math.sin(turn - 1)
	local go = math.clamp((pace or 0) / 6, -0.5, 1.2) -- it leans into its way, and a slow wave runs up it
	k.lean, k.wave, k.phase = 7 * go, 0.05 + 0.16 * math.abs(go), 2 * math.pi * t / 1.9
	if clip == "Strike" then
		local a = s.at
		local back, fall, up = ease(part(t, 0.15, a[1])), part(t, a[2], a[3]), ease(part(t, a[4], a[5]))
		local calm = 1 - ease(part(t, 0, 0.3)) + up
		k.sway, k.wave = k.sway * calm, k.wave * calm
		k.flat = s.flat * (1 - back + up * up)
		k.base = s.base:Lerp(V(s.base.X, 0, 0), back * (1 - up))
		-- onto its toes and back; then the whole length at once, the head a little later than the rest; then it peels itself off the ground from the feet on
		local drop = fall ^ 2.3
		k.toe = 0.22 * back * (1 - drop)
		k.lean = (-9 * back * (1 - drop) + 90 * drop) * (1 - up)
		k.bow = k.bow * (1 - back) - 5 * back * (1 - drop) - 24 * math.sin(math.pi * drop) + (k.bow + 26 * math.sin(math.pi * up)) * up
		if up > 0 then k.from = 0.45 - 0.35 * math.sin(math.pi * up) end
	elseif clip == "Hit" then -- it gives like cloth, from the middle on
		local jolt = math.exp(-4.2 * t) * math.sin(math.min(t * 11, math.pi * 3)) * (1 - ease(part(t, 0.7, 1)))
		k.lean, k.bow, k.wave = k.lean - 10 * jolt, k.bow - 30 * jolt, k.wave + 0.5 * math.abs(jolt)
	elseif clip == "Die" then -- it lies down behind the feet it belongs to, no longer than a shadow has to be
		local u = ease(part(t, 0.35, 1.7))
		k.lean, k.bow = -90 * u, k.bow * (1 - u) + 18 * math.sin(math.pi * u)
		k.long = s.long + (5.6 - s.long) * ease(part(t, 0.9, 2.2))
		k.flat, k.base = s.flat * (1 - u), s.base:Lerp(V(0, 0, 0.1), u)
		k.sway, k.wave = k.sway * (1 - u), k.wave * (1 - u)
	end
	return k
end

-- The places of its bones from the feet up, and the way it goes at each.
function RestMotion.points(k: Shape): ({ Vector3 }, { Vector3 })
	local places, ways = table.create(N + 1), table.create(N + 1)
	local at, step = k.base + V(0, 0.06 + k.toe, 0), k.long / (N * FINE)
	local raw = table.create(N * FINE + 1)
	raw[1] = at
	for i = 1, N * FINE do
		local u = (i - 0.5) / (N * FINE)
		local angle = math.rad(k.lean + k.bow * math.max(0, (u - k.from) / (1 - k.from)) ^ 1.3)
		local way = V(0, math.cos(angle), -math.sin(angle))
		if k.flat > 0 then way = (ASIDE:Lerp(way, ease((u * k.long - k.flat) / 0.6 + 0.5))).Unit end
		at += way * step
		raw[i + 1] = at
	end
	for i, p in raw do
		local u = (i - 1) / (N * FINE)
		raw[i] = V(p.X + k.sway * u * u, math.max(p.Y, 0.07), p.Z + k.wave * u * math.sin(k.phase - u * 7))
	end
	for i = 0, N do
		local here = i * FINE + 1
		places[i + 1] = raw[here]
		ways[i + 1] = (raw[math.min(here + 1, #raw)] - raw[math.max(here - 1, 1)]).Unit
	end
	return places, ways
end

local function frame(way: Vector3, across: Vector3): CFrame
	local x = (across - way * across:Dot(way)).Unit
	return CFrame.fromMatrix(Vector3.zero, x, way, x:Cross(way))
end
-- How each of the three lies in its model: the shadow upright, the sleeper (Z) on the ground behind, the strip (T) on the ground ahead.
local LIES: { [string]: { way: Vector3, across: Vector3 } } = {
	S = { way = V(0, 1, 0), across = V(1, 0, 0) }, Z = { way = V(0, 0, 1), across = V(-1, 0, 0) }, T = { way = V(0, 0, -1), across = V(1, 0, 0) },
}
local REST = {}
for prefix, lies in LIES do REST[prefix] = frame(lies.way, lies.across):Inverse() end

function RestMotion.pivot(stage: number, prefix: string, i: number): Vector3
	local s = STAGES[stage]
	return V(0, 0.06, 0) + LIES[prefix].way * ((if prefix == "Z" then s.sleeper.long else s.long) * i / N)
end

local PIVOTS: { [number]: { [string]: { Vector3 } } } = {}
for stage in STAGES do
	PIVOTS[stage] = {}
	for prefix in LIES do
		if prefix == "Z" and not STAGES[stage].sleeper then continue end
		PIVOTS[stage][prefix] = {}
		for i = 0, N do PIVOTS[stage][prefix][i + 1] = RestMotion.pivot(stage, prefix, i) end
	end
end

local NAMES: { [string]: { string } } = {}
for prefix in LIES do
	NAMES[prefix] = {}
	for i = 0, N do NAMES[prefix][i + 1] = prefix .. i end
end

-- Its bones, all on the Root but for the person's own.
function RestMotion.rig(stage: number): { [string]: { parent: string?, pivot: Vector3 } }
	local bones = table.clone(RestMotion.Body)
	for prefix, pivots in PIVOTS[stage] do
		for i, pivot in pivots do bones[NAMES[prefix][i]] = { pivot = pivot } end
	end
	return bones
end

-- turned: degrees its width turns about the upright, so that whoever looks sees all of it.
function RestMotion.put(pose: { [string]: CFrame }, stage: number, prefix: string, places: { Vector3 }, ways: { Vector3 }, across: Vector3?, each: { Vector3 }?)
	local names, pivots, rest = NAMES[prefix], PIVOTS[stage][prefix], REST[prefix]
	local one = across or LIES[prefix].across
	for i, at in places do
		local side = if each then each[i] else one
		pose[names[i]] = CFrame.new(at - pivots[i]) * frame(ways[i], side) * rest
	end
end

local function turned(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	pose[name] = CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Somebody who is very tired: small steps, arms hanging, the head a little to one side. step: 0 to 1, one pair of steps. Clip Die: one deep breath, upright, awake.
function RestMotion.person(pose: { [string]: CFrame }, stage: number, clip: string, t: number, pace: number, step: number)
	local breath, sits = math.sin(2 * math.pi * t / 4), stage == 2 and clip ~= "Die"
	local go = math.clamp(pace / 3, 0, 1)
	local swing = math.sin(2 * math.pi * step) * 15 * go
	local nod, turn, lean = -9 - 2 * breath, 3 * math.sin(2 * math.pi * t / 6), -4 + 1.2 * breath
	if clip == "Strike" then -- as it falls past them they only bow their head
		local a = STAGES[stage].at
		nod -= 12 * ease(part(t, a[2], a[3])) * (1 - ease(part(t, a[4], a[5])))
	elseif clip == "Die" then
		local s = STAGES[stage]
		local wake = ease(part(t, 1.6, 2.4))
		local deep = math.sin(math.pi * part(t, 2.1, 3.5))
		nod, lean = nod + (11 + 6 * deep) * wake, lean + (3 + 5 * deep) * wake
		turn = turn * (1 - wake) + 16 * ease(part(t, 3.1, s.die - 0.6))
	end
	turned(pose, "Chest", lean, 0, 0)
	turned(pose, "Head", nod, turn, 3)
	turned(pose, "ArmR", -swing * 0.6 - lean, 0, -3)
	turned(pose, "ArmL", swing * 0.6 - lean, 0, 3)
	turned(pose, "LegR", if sits then 0 else swing, 0, 0)
	turned(pose, "LegL", if sits then 0 else -swing, 0, 0)
end

-- The strip on the ground: studs it has grown, and how dark it is (0 to 1).
function RestMotion.strip(stage: number, t: number): (number, number)
	local a = STAGES[stage].at
	return STAGES[stage].long * (1 - (1 - part(t, 0.06, a[1])) ^ 1.5), math.min(part(t, 0, 0.1), 1 - part(t, a[3] - 0.05, a[3] + 0.1))
end

-- Seconds into the clip Die in which each part goes; Person comes first (from Wakes), then goes.
function RestMotion.fades(stage: number): { [string]: { number } }
	local most = STAGES[stage].die
	return { Body = { most - 1.3, most - 0.3 }, Sleep = { 1.3, 1.9 }, Sits = { 1.5, 2.0 }, Person = { most - 1.1, most }, Awake = { most - 1.1, most } }
end
RestMotion.Wakes = { 1.4, 2.0 }

-- What strikes: two lines along its length, wherever it is in that picture, from its last quarter of the fall until it lies. As AmariaReach has them for the others.
function RestMotion.reach(stage: number): any
	local s = STAGES[stage]
	local lo, hi, frames = math.floor((s.at[3] - 0.1) * 60), math.ceil(s.at[3] * 60) + 1, math.floor(s.at[6] * 60 + 0.5)
	local half, rows = s.wide * 0.13, {}
	for picture = lo, hi do
		local places = RestMotion.points(RestMotion.shadow(stage, "Strike", picture / 60))
		local left, right = {}, {}
		for i = 1, N, 2 do -- its crown is only a soft edge
			for _, side in { { left, -half }, { right, half } } do
				local p, line = places[i], side[1] :: { number }
				table.insert(line, p.X + side[2] :: number)
				table.insert(line, math.max(p.Y, 0.6))
				table.insert(line, p.Z)
			end
		end
		table.insert(rows, { left, right })
	end
	return { thick = half, Strike = { hit = { lo, hi }, free = frames - 12, frames = frames, near = { [0] = rows } } }
end

return RestMotion
