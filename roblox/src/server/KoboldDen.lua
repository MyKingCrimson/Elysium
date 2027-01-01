--!strict
-- Purpose: the numbers of the kobolds' home in the Old Workings of the Coal Cave, the way through it, and how its people grow in number: by what they know, never by the clock alone.
-- Dependencies: none (pure sums, run offline by tools/kobolds/home.py).
-- Public: CFG; way(points) -> { length, at(s, side?), of(point) -> (s, off, up), turn(s) }; side(s, wanted) -> side; grow(people, know, minutes, empty) -> (people, know).
--
-- Places are studs from the mine's mouth (MineConfig), as the mine's own data has them. `s` is studs along the way, `side` studs to the left of it.
local KoboldDen = {}

local CFG = {
	Mine = "CoalCave",
	Way = { -- the gallery, from the foot of the stair to the lift
		{ 52, -249, -55.5 }, { 49.2, -249.6, -54.4 }, { 44, -250, -53 }, { 37.7, -250.1, -51.8 }, { 30.9, -250, -50.8 }, { 24.4, -250, -50.1 }, { 18.2, -250, -49.4 },
		{ 12.3, -250, -48 }, { 6.7, -250, -45.4 }, { 2.6, -250, -41.4 }, { 0.6, -250, -36 }, { 0.3, -251, -26 }, { 0, -250.1, -16 }, { 0, -249.9, -7.8 },
	},
	Range = { 14, 74 }, -- from here to there they are at home; the stair, the mouth of Needle Lake and twelve studs round the lift stay free
	Breadth = 9, High = 9, -- somebody this near to the way counts as in their home
	Side = 1.8, -- how far from the middle they walk
	Tight = { { 30, 36, 0 }, { 43, 51, -1.2 }, { 51.5, 57, 1.8 } }, -- a fallen prop or their own heap in the way: between these two, at least so far to the left
	Nest = { s = 47, side = -3.9, ring = 2.6 }, -- the heap of what they carried off; the lessons are held before it
	People = { "KoboldElder", "KoboldTail", "KoboldClaw", "KoboldHorn", "KoboldScale", "KoboldYoung" }, -- who lives there at first
	Posts = { KoboldElder = { 49, 3 }, KoboldTail = { 24, 9 }, KoboldClaw = { 36, 9 }, KoboldHorn = { 62, 9 }, KoboldScale = { 55, 7 }, KoboldYoung = { 44, 8 } }, -- where each strolls, and how far
	Most = 9,
	Know = { -- PROPOSED numbers
		Need = 8, -- so much has to be known before there can be one more
		Watch = 1 / 15, Cap = 6, -- a second of watching somebody; the most one visitor can teach them in a visit
		Lived = 4, -- a fight they came out of
		Alone = 1 / 4, -- a minute among themselves
		Empty = 20, -- minutes after the last of them fell until the piece that was left behind gets up
	},
	Shy = { -- how they are with somebody who does them nothing
		Flee = 8, To = 15, -- nearer than this they scurry off, to this far
		Creep = 4, Near = 9, Dash = { 2, 4.5 }, Pause = { 0.7, 2.2 }, -- who stands still so long is looked at from nearby, in little dashes
		Corner = { 3.6, 2.5 }, -- somebody stands on top of it for so long and it can go nowhere: it bites
		Touch = { 5, 5 }, Warn = 2, -- so near to the heap, for so long; they all look up after this long
		Still = 3, -- studs a second and less is standing still
	},
	Anger = { Lasts = 14, Lost = 3, AtOnce = 2, Ring = 11, Near = 8.5, Help = 45 }, -- seconds after the last blow; out of sight so long; how many strike at once, where the others wait
	Lesson = { Clear = 13, Hold = 5, Hop = 0.55, Patience = 25 },
	Look = 0.2, -- seconds between two looks at who is there
	Linger = 30, -- seconds after the last one left the mine until they are put away
}
KoboldDen.CFG = CFG

export type Way = { length: number, at: (Way, number, number?) -> Vector3, of: (Way, Vector3) -> (number, number, number), turn: (Way, number) -> Vector3 }

function KoboldDen.way(points: { { number } }): Way
	local nodes, runs, total = {}, { 0 }, 0
	for i, p in points do
		nodes[i] = Vector3.new(p[1], p[2], p[3])
		if i > 1 then
			total += (nodes[i] - nodes[i - 1]).Magnitude
			runs[i] = total
		end
	end
	local way = { length = total }
	local function leg(s: number): (number, number)
		for i = 1, #nodes - 2 do
			if s < runs[i + 1] then return i, (s - runs[i]) / (runs[i + 1] - runs[i]) end
		end
		return #nodes - 1, (s - runs[#nodes - 1]) / (runs[#nodes] - runs[#nodes - 1])
	end
	-- which way it goes there, level
	function way.turn(_: any, s: number): Vector3
		local i = leg(math.clamp(s, 0, total))
		local d = nodes[i + 1] - nodes[i]
		return Vector3.new(d.X, 0, d.Z).Unit
	end
	function way.at(self: any, s: number, side: number?): Vector3
		s = math.clamp(s, 0, total)
		local i, u = leg(s)
		local p, t = nodes[i]:Lerp(nodes[i + 1], u), self:turn(s)
		return p + Vector3.new(t.Z, 0, -t.X) * (side or 0)
	end
	-- how far along, how far beside, how far above
	function way.of(_: any, point: Vector3): (number, number, number)
		local best, s, up = math.huge, 0, 0
		for i = 1, #nodes - 1 do
			local a, d = nodes[i], nodes[i + 1] - nodes[i]
			local u = math.clamp((point - a):Dot(d) / d:Dot(d), 0, 1)
			local off = point - (a + d * u)
			local far = Vector3.new(off.X, 0, off.Z).Magnitude
			if far + math.abs(off.Y) * 0.01 < best then best, s, up = far + math.abs(off.Y) * 0.01, runs[i] + u * d.Magnitude, off.Y end
		end
		return s, best, up
	end
	return way :: any
end

-- As far to the side as it wants to go there, but past what lies in the way.
function KoboldDen.side(s: number, wanted: number): number
	local side = math.clamp(wanted, -CFG.Side, CFG.Side)
	for _, tight in CFG.Tight do
		if s > tight[1] and s < tight[2] then side = math.max(side, tight[3]) end
	end
	return side
end

-- What has become of them while nobody was there. What they learn first makes an elder, then lets the young one grow up, then makes another young one.
function KoboldDen.grow(people: { string }, know: number, minutes: number, empty: number): ({ string }, number)
	local now = table.clone(people)
	if #now == 0 then
		if empty < CFG.Know.Empty then return now, 0 end
		return { "KoboldYoung" }, 0
	end
	know += minutes * CFG.Know.Alone
	while know >= CFG.Know.Need do
		local young, grown = table.find(now, "KoboldYoung"), nil
		for i, kind in now do
			if kind ~= "KoboldYoung" and kind ~= "KoboldElder" then grown = grown or i end
		end
		if young then -- the kind of which there are fewest
			local least, pick = math.huge, "KoboldTail"
			for _, kind in CFG.People do
				if kind == "KoboldYoung" or kind == "KoboldElder" then continue end
				local n = 0
				for _, other in now do n += if other == kind then 1 else 0 end
				if n < least then least, pick = n, kind end
			end
			now[young] = pick
		elseif grown and not table.find(now, "KoboldElder") then
			now[grown] = "KoboldElder"
		elseif #now < CFG.Most then
			table.insert(now, "KoboldYoung")
		else
			return now, CFG.Know.Need -- they know enough and have no room
		end
		know -= CFG.Know.Need
	end
	return now, know
end

return KoboldDen
