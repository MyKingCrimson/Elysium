--!strict
-- Purpose: how each leviathan reads from the deck while she is still under water: a few dark, pale and lit places for the sea to paint.
-- Dependencies: none (pure). The sea draws them: SeaRender.below(owner, spots), at most 16 for one owner.
-- Public: spots(kindId, back, zones, t, warn) -> { { x, y, z, radius, colour, strength, light? } }; back = her back from head to tail, zones = her hit parts by id,
--   warn 0..1 = how close the next blow is. Every kind has a shape of its own, and its lights always wake in the same order before a blow.

type Place = { X: number, Y: number, Z: number }
export type Spot = { x: number, y: number, z: number, radius: number, colour: string, strength: number, light: boolean? }

local MOST = 16
local DARK, PALE = "#071216", "#B9CDD0" -- bodies: they tint the water, every other colour here shines
local Below = {}

local function spot(p: Place, radius: number, colour: string, strength: number): Spot
	return { x = p.X, y = p.Y, z = p.Z, radius = radius, colour = colour, strength = math.clamp(strength, 0, 1), light = colour ~= DARK and colour ~= PALE }
end

-- a light that wakes in its turn: u is its place in the row, 0 first
local function wake(warn: number, u: number, rest: number): number
	return rest + (1 - rest) * math.clamp(warn * 1.6 - u * 0.6, 0, 1)
end

local function pick(back: { Place }, n: number): { Place }
	local list = {}
	for i = 1, math.min(n, #back) do
		table.insert(list, back[math.max(1, math.floor((i - 0.5) / math.min(n, #back) * #back + 0.5))])
	end
	return list
end

local function row(zones: { [string]: Place }, group: string): { Place }
	local names, list = {}, {}
	for id in zones do
		if string.match(id, "^" .. group .. "%d") then
			table.insert(names, id)
		end
	end
	table.sort(names)
	for _, id in names do
		table.insert(list, zones[id])
	end
	return list
end

local draw: { [string]: (any, { Place }, { [string]: Place }, number, number) -> () } = {}

-- a long dark ribbon; sparks run along it from the tail to the head
function draw.Lotan(add, back, _zones, _t, warn)
	local body = pick(back, 9)
	for i, p in body do
		add(p, i == 1 and 46 or 34, DARK, 0.85)
	end
	for i = 1, 6 do
		local p = body[math.min(#body, i + 1)]
		if p then
			add(p, 9, "#C9D2FF", wake(warn, 1 - i / 6, 0.12))
		end
	end
end

-- a drowned hill: one broad shape without an edge, the feet that stand round it, one eye
function draw.Kishar(add, back, zones, _t, warn)
	for _, p in pick(back, 4) do
		add(p, 135, DARK, 0.7)
	end
	local knees = row(zones, "knee")
	for i, p in knees do
		if i <= 8 then
			add(p, 34, DARK, 0.8)
		end
	end
	if back[1] then
		add(back[1], 18, "#BFE6DD", wake(warn, 0.5, 0.08)) -- one eye, far forward
	end
end

-- a pale disc that only grows larger, because she comes straight up
function draw.Shaqum(add, back, zones, _t, warn)
	local dish = zones.dish or back[1]
	if dish then
		add(dish, 70, PALE, 0.55 + 0.35 * warn)
		add(dish, 22, "#9FD8E8", wake(warn, 0, 0.15))
	end
	for i, p in row(zones, "leg") do
		if i <= 10 then
			add(p, 13, DARK, 0.45 + 0.4 * wake(warn, i / 10, 0))
		end
	end
end

-- two quiet lamps, as if a harbour lay down there; the dark between them shows late
function draw.Nuru(add, back, zones, t, warn)
	local lamps = row(zones, "lantern")
	for i, p in lamps do
		add(p, 30, "#7FE6D8", 0.8 + 0.1 * math.sin(t * 0.7 + i * 2) - 0.7 * wake(warn, 0.5, 0)) -- they go out before she takes hold
	end
	for _, p in pick(back, 4) do
		add(p, 60, DARK, 0.25 + 0.6 * warn)
	end
	for i, p in pick(back, 6) do
		add(p, 10, "#7FE6D8", wake(warn, i / 6, 0)) -- lights run up the arms
	end
end

-- a ring of dark stones with the ship in its middle; the pit in it opens last
function draw.Labbu(add, _back, zones, _t, warn)
	for i, p in row(zones, "stone") do
		if i <= 13 then
			add(p, 24, DARK, 0.75)
		end
	end
	if zones.throat then
		add(zones.throat, 60, DARK, 0.2 + 0.7 * warn)
		add(zones.throat, 20, "#C9F2E6", wake(warn, 0.6, 0))
	end
end

function Below.spots(kindId: string, back: { any }, zones: { [string]: any }, t: number, warn: number): { Spot }
	local list: { Spot } = {}
	local fn = draw[kindId]
	if fn then
		fn(function(p: Place, radius: number, colour: string, strength: number)
			if #list < MOST and strength > 0.02 then
				table.insert(list, spot(p, radius, colour, strength))
			end
		end, back, zones, t, warn)
	end
	return list
end

return Below
