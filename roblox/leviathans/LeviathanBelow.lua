--!strict
-- Purpose: how each leviathan reads from the deck while she is still under water: an outline a little darker than the sea, and before a blow a row of small lights along her flank.
-- Dependencies: none (pure). The sea draws them: SeaRender.below(owner, spots), at most 16 for one owner.
-- Public: spots(kindId, back, zones, t, warn) -> { { x, y, z, radius, colour, strength, light? } }; back = her back from head to tail, zones = her hit parts by id,
--   warn 0..1 = how close the next blow is. The lights wake one after another from the head to the tail, the pale eye last: a crew can learn to read it.

type Place = { X: number, Y: number, Z: number }
export type Spot = { x: number, y: number, z: number, radius: number, colour: string, strength: number, light: boolean? }

local MOST = 16
local DARK, PALE = "#12363F", "#6F8F98" -- they tint the water (deep blue-green, never black); every other colour here shines
local LIGHTS = { first = 0.12, last = 0.72, eye = 0.82, rise = 0.12, radius = 9, eyeRadius = 16 } -- shares of the warning
local LOTAN = { resting = 15, warning = 10, apart = 31, apartWarning = 40, nose = 26, shoulder = 42, tail = 18, dark = 0.95, sway = 16, lights = 5 } -- sizes tuned with the sea's painter
local Below = {}

local function woken(warn: number, at: number): number
	return math.clamp((warn - at) / LIGHTS.rise, 0, 1)
end

local function row(add, places: { Place }, warn: number, colour: string, eye: Place?)
	for i, p in places do
		local at = LIGHTS.first + (LIGHTS.last - LIGHTS.first) * (i - 1) / math.max(#places - 1, 1)
		add(p, LIGHTS.radius * (0.85 + 0.3 * math.sin(i * 2.4)), colour, 0.6 * woken(warn, at))
	end
	if eye then
		add(eye, LIGHTS.eyeRadius, colour, 0.8 * woken(warn, LIGHTS.eye))
	end
end

-- the place `far` studs behind her nose, `side` studs out from the middle
local function along(back: { Place }, far: number, side: number): Place
	local seg, before = 1, 0
	local a, b, long
	repeat
		a, b = back[seg], back[seg + 1]
		long = math.max(math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2), 0.01)
		local inside = far <= before + long or seg >= #back - 1
		if not inside then
			before += long
			seg += 1
		end
	until inside
	local k = (far - before) / long
	return { X = a.X + (b.X - a.X) * k - (b.Z - a.Z) / long * side, Y = a.Y + (b.Y - a.Y) * math.min(k, 1), Z = a.Z + (b.Z - a.Z) * k + (b.X - a.X) / long * side }
end

-- strongest in the middle and weak at both ends, so the rest of her sinks into the colour of the water
local function hill(add, back: { Place }, n: number, radius: number, strength: number)
	for i = 1, n do
		local u = (i - 1) / math.max(n - 1, 1)
		local p = back[math.clamp(math.floor((0.05 + 0.9 * u) * #back + 0.5), 1, math.max(#back, 1))]
		if p then
			add(p, radius * (0.8 + 0.4 * math.sin(math.pi * u)), DARK, strength * (0.35 + 0.65 * math.sin(math.pi * u)))
		end
	end
end

local function some(zones: { [string]: Place }, prefix: string, first: number, last: number, step: number): { Place }
	local list = {}
	for i = first, last, step do
		if zones[prefix .. i] then
			table.insert(list, zones[prefix .. i])
		end
	end
	return list
end

local draw: { [string]: (any, { Place }, { [string]: Place }, number, number) -> () } = {}

-- one long unbroken shadow that bends slowly as she swims
function draw.Lotan(add, back, _zones, t, warn)
	if #back < 2 then
		return
	end
	local waking = warn > LIGHTS.first
	local n, apart = waking and LOTAN.warning or LOTAN.resting, waking and LOTAN.apartWarning or LOTAN.apart
	local function sway(far: number): number
		return LOTAN.sway * math.min(far / 430, 1) * math.sin(t * 1.1 - far * 0.0177) -- the wave runs from the head to the tail and grows
	end
	for i = 0, n - 1 do
		local far, u = i * apart, i / (n - 1)
		local wide = if u < 0.3 then LOTAN.nose + (LOTAN.shoulder - LOTAN.nose) * u / 0.3 else LOTAN.shoulder + (LOTAN.tail - LOTAN.shoulder) * (u - 0.3) / 0.7
		add(along(back, far, sway(far)), wide, DARK, LOTAN.dark)
	end
	local flank = {}
	for i = 1, LOTAN.lights do
		local far = 10 + i * 58
		table.insert(flank, along(back, far, sway(far) + 24 - i * 2))
	end
	row(add, flank, warn, "#C9D2FF", along(back, 14, 10))
end

-- the sea goes dark over a whole hill, its shore lights up
function draw.Kishar(add, back, _zones, _t, warn)
	hill(add, back, 5, 150, 0.8)
	if #back >= 2 then
		local shore = {}
		for i = 1, 7 do
			table.insert(shore, along(back, i * 40, 95))
		end
		row(add, shore, warn, "#BFE6DD", along(back, 6, 20))
	end
end

-- a paler patch straight below that grows; a ring of lights closes round it
function draw.Shaqum(add, back, zones, _t, warn)
	local dish = zones.dish or back[1]
	if dish then
		add(dish, 105, DARK, 0.6)
		add(dish, 50 + 30 * warn, PALE, 0.25 + 0.25 * warn)
		local ring = {}
		for i = 1, 10 do
			local a = i / 10 * 2 * math.pi
			table.insert(ring, { X = dish.X + math.cos(a) * 62, Y = dish.Y, Z = dish.Z + math.sin(a) * 62 })
		end
		row(add, ring, warn, "#9FD8E8", dish)
	end
end

-- two lamps, as if a harbour lay down there. They go out first; then the arms show where they are.
function draw.Nuru(add, back, zones, t, warn)
	for i, id in { "lantern1L", "lantern1R" } do
		if zones[id] then
			add(zones[id], 28, "#7FE6D8", (0.42 + 0.06 * math.sin(t * 0.7 + i * 2)) * math.clamp(1.2 - warn * 4, 0, 1))
		end
	end
	hill(add, back, 4, 80, 0.35 + 0.55 * warn)
	local arms = {}
	for i = 1, #back, math.max(1, math.floor(#back / 7)) do
		if #arms < 7 then
			table.insert(arms, back[i])
		end
	end
	row(add, arms, warn, "#7FE6D8", nil)
end

-- the water darkens in a ring round the ship; every second stone lights up in turn, the throat last
function draw.Labbu(add, _back, zones, _t, warn)
	local waking = warn > LIGHTS.first
	for _, p in some(zones, "stone", 1, 13, waking and 2 or 1) do
		add(p, waking and 44 or 34, DARK, 0.75)
	end
	row(add, some(zones, "stone", 2, 13, 2), warn, "#C9F2E6", zones.throat)
end

function Below.spots(kindId: string, back: { any }, zones: { [string]: any }, t: number, warn: number): { Spot }
	local list: { Spot } = {}
	local fn = draw[kindId]
	if fn then
		fn(function(p: Place, radius: number, colour: string, strength: number)
			if #list < MOST and strength > 0.02 then
				table.insert(list, { x = p.X, y = p.Y, z = p.Z, radius = radius, colour = colour, strength = math.clamp(strength, 0, 1), light = colour ~= DARK and colour ~= PALE })
			end
		end, back, zones, t, warn)
	end
	return list
end

return Below
