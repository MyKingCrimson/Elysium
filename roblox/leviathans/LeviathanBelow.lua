--!strict
-- Purpose: how each leviathan reads from the deck while she is still under water: an outline a little darker than the sea, and before a blow a row of small lights along her flank.
-- Dependencies: none (pure). The sea draws them: SeaRender.below(owner, spots), at most 16 for one owner.
-- Public: spots(kindId, back, zones, t, warn) -> { { x, y, z, radius, colour, strength, light?, lamp?, to? } }; back = her back from head to tail, zones = her hit parts by id,
--   warn 0..1 = how close the next blow is. The lights wake one after another from the head to the tail, the pale eye last: a crew can learn to read it. A spot with lamp = true is only a small shining body, the sea does not paint it.

type Place = { X: number, Y: number, Z: number }
export type Spot = { x: number, y: number, z: number, radius: number, colour: string, strength: number, light: boolean?, lamp: boolean?, to: { x: number, z: number, radius: number }? }

local MOST = 16
local DARK, PALE = "#05171F", "#6F8F98" -- they tint the water (the sea's own agreed dark blue-green, never black); every other colour here shines
local LIGHTS = { first = 0.12, last = 0.72, eye = 0.82, rise = 0.12, radius = 19, eyeRadius = 24, strength = 0.5 } -- shares of the warning
-- The two long ones: studs behind the nose, half width there, strength. Only their first 2,000 studs are drawn, sinking away into the dark: nobody sees where they end.
local LONG = {
	Lotan = {
		line = { { 0, 70, 1 }, { 230, 120, 1 }, { 470, 155, 0.97 }, { 710, 175, 0.92 }, { 950, 178, 0.84 }, { 1190, 176, 0.74 }, { 1430, 172, 0.62 }, { 1670, 168, 0.48 }, { 1910, 160, 0.3 } },
		snout = 88, sway = 130, wave = 0.0021, beat = 0.6,
	},
	Shaqum = {
		line = { { 0, 60, 0.9 }, { 230, 110, 1 }, { 470, 125, 1 }, { 710, 125, 0.94 }, { 950, 125, 0.86 }, { 1190, 125, 0.76 }, { 1430, 125, 0.64 }, { 1670, 125, 0.5 }, { 1910, 125, 0.32 } },
		snout = 60, sway = 170, wave = 0.0031, beat = 0.5,
	},
}
local SHINES = { first = 480, apart = 360, side = 80, radius = 70, strength = 0.2 } -- four soft gleams along Lotan's flank, so she is a body and not a stripe
local Below = {}

local function woken(warn: number, at: number): number
	return math.clamp((warn - at) / LIGHTS.rise, 0, 1)
end

local function row(add, places: { Place }, warn: number, colour: string, eye: Place?, lamps: boolean?, big: number?)
	local k = big or 1
	for i, p in places do
		local at = LIGHTS.first + (LIGHTS.last - LIGHTS.first) * (i - 1) / math.max(#places - 1, 1)
		add(p, k * LIGHTS.radius * (0.85 + 0.3 * math.sin(i * 2.4)), colour, LIGHTS.strength * woken(warn, at), nil, lamps)
	end
	if eye then
		add(eye, k * LIGHTS.eyeRadius, colour, 0.8 * woken(warn, LIGHTS.eye))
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

-- a true outline, eight strokes from the nose backwards with one slow bend running through it; gives back the places along it
local function outline(add, back: { Place }, who: any, t: number): (number, number) -> Place
	local function at(far: number, side: number): Place
		return along(back, far - who.snout, side + who.sway * (0.2 + 0.8 * math.min(far / 1500, 1)) * math.sin(t * who.beat - far * who.wave))
	end
	for i = 1, #who.line - 1 do
		local a, b = who.line[i], who.line[i + 1]
		local q = at(b[1], 0)
		add(at(a[1], 0), a[2], DARK, a[3], { x = q.X, z = q.Z, radius = b[2] })
	end
	return at
end

function draw.Lotan(add, back, _zones, t, warn)
	if #back < 2 then
		return
	end
	local at = outline(add, back, LONG.Lotan, t)
	for i = 0, 3 do
		add(at(SHINES.first + i * SHINES.apart, SHINES.side), SHINES.radius, PALE, SHINES.strength)
	end
	local flank = {}
	for i = 0, 4 do
		table.insert(flank, at(300 + i * 260, 110))
	end
	row(add, flank, warn, "#C9D2FF", at(150, 60), true, 2.6)
end

-- the sea goes dark over a whole hill, the edge of her back lights up
function draw.Kishar(add, back, _zones, _t, warn)
	hill(add, back, 5, 520, 0.8)
	if #back >= 2 then
		local shore = {}
		for i = 1, 7 do
			table.insert(shore, along(back, i * 190, 470))
		end
		row(add, shore, warn, "#BFE6DD", along(back, 20, 60), nil, 3)
	end
end

-- one dark line under the ice without an end; before a blow the five feelers show, pale, and then the place where the sickles are
function draw.Shaqum(add, back, zones, t, warn)
	if #back < 2 then
		return
	end
	outline(add, back, LONG.Shaqum, t)
	row(add, some(zones, "feeler", 1, 5, 1), warn, "#9FD8E8", back[1], nil, 2.4)
end

-- two lamps, as if a harbour lay down there. They go out first; then the arms show where they are.
function draw.Nuru(add, back, zones, t, warn)
	for i, id in { "lantern1L", "lantern1R" } do
		if zones[id] then
			add(zones[id], 95, "#7FE6D8", (0.42 + 0.06 * math.sin(t * 0.7 + i * 2)) * math.clamp(1.2 - warn * 4, 0, 1))
		end
	end
	hill(add, back, 4, 380, 0.35 + 0.55 * warn)
	local arms = {}
	for i = 1, 3 do
		for _, s in { "L", "R" } do
			table.insert(arms, zones["arm" .. i .. s])
		end
	end
	row(add, arms, warn, "#7FE6D8", nil, nil, 3)
end

-- the water darkens in a ring; every second stone lights up in turn, the throat last
function draw.Labbu(add, _back, zones, _t, warn)
	local waking = warn > LIGHTS.first
	for _, p in some(zones, "stone", 1, 8, waking and 2 or 1) do
		add(p, waking and 170 or 130, DARK, 0.75)
	end
	row(add, some(zones, "stone", 2, 8, 2), warn, "#C9F2E6", zones.throat, nil, 3.4)
end

function Below.spots(kindId: string, back: { any }, zones: { [string]: any }, t: number, warn: number): { Spot }
	local list: { Spot } = {}
	local drawn = 0
	local fn = draw[kindId]
	if fn then
		fn(function(p: Place, radius: number, colour: string, strength: number, to: any?, lamp: boolean?)
			if (lamp or drawn < MOST) and strength > 0.02 then
				drawn += lamp and 0 or 1
				table.insert(list, { x = p.X, y = p.Y, z = p.Z, radius = radius, colour = colour, strength = math.clamp(strength, 0, 1), light = colour ~= DARK and colour ~= PALE, lamp = lamp, to = to })
			end
		end, back, zones, t, warn)
	end
	return list
end

return Below
