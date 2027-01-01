--!strict
-- Purpose: the numbers of the kobolds' home in the Old Workings of the Coal Cave, the way through it, and how its people grow in number: by what they know, never by the clock alone.
-- Dependencies: none (pure sums, run offline by tools/kobolds/home.py).
-- Public: CFG; way(points) -> { length, at(s, side?), of(point) -> (s, off, up), turn(s) }; side(s, wanted) -> side; grow(people, know, minutes, empty) -> (people, know); bands(people, now) -> bands: who keeps company with whom.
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
	Side = 2.8, -- how far from the middle they walk: along the walls, the middle is for whoever comes through
	Tight = { { 30, 36, 0 }, { 39.5, 52.5, -1.7 }, { 51.5, 57, 1.8 } }, -- a fallen prop or their own heap in the way: between these two, at least so far to the left
	Nest = { s = 50.9, side = -4.2, ring = 2.6 }, -- the heap of what they carried off; the lessons are held before it
	Corner = { -- what they have made of the place beside it (tools/kobolds/nest.py builds the shapes for these spots)
		Bed = { s = 43.2, side = -3.75 }, Crate = { s = 46.9, side = -4.1 }, -- sacks, cloth and straw; a crate upside down for a table, what they have learned scratched into the wall behind it
		Sack = { s = 46.3, side = 3.5 }, Find = { s = 47.45, side = -3.7, up = 0.95 }, Held = { s = 48, side = -2.2, up = 1.3 }, -- what two of them pull at; what the Elder shows, and where it holds it up
		Lump = { s = 44.55, side = -2.37, up = 0.42 }, Ends = { s = 42.95, side = -2.25, up = 0.42 }, -- the lump of coal the young ones roll: its two ends
		Stone = { s = 50.15, side = -2.9, up = 0.25 }, Eye = { s = 49.95, side = -2.5, up = 1.25 }, -- what one of them takes out of the heap, and looks at
		Seam = { { s = 58.5, side = 4.95, up = 0.25, size = 1.6, turn = 20 }, { s = 59.3, side = 4.7, up = 0.15, size = 1, turn = 130 }, { s = 57.8, side = 4.8, up = 0.12, size = 0.9, turn = 240 }, { s = 58.45, side = 5.15, up = 1.1, size = 1.7, turn = 75 } }, -- the coal where they dig
		Lantern = { s = 46.85, side = -4.3, up = 0.9 },
	},
	People = { "KoboldTail", "KoboldClaw", "KoboldHorn", "KoboldScale", "KoboldElder", "KoboldTail", "KoboldYoung", "KoboldYoung" }, -- who lives there at first
	Size = "Small", -- which of them: people work here and the gallery is low, so the small ones ("" for the full grown)
	Bands = { -- two pairs and a group; each goes about together, whoever comes first in Lead leads it
		-- Scenes: what they do there by turns. Each spot: where one stands, whoever leads first, and what it looks at ({ s, side }); does: what it does there (KoboldTasks) as soon as the one of rank `with` stands there too
		Scouts = { post = 52, far = 9, side = 2.8, Scenes = { -- a pair beyond the corner: they see first who comes from the lift
			{ { at = { 58.4, 3.2 }, to = { 58.4, 6 }, does = "dig" }, { at = { 56.3, 3 }, to = { 58.2, 4.3 }, does = "light" } }, -- one digs coal out of the wall, the other one holds the lamp
			{ { at = { 51.3, 3.1 }, to = { 52.7, 1.3 } }, { at = { 52.7, 1.3 }, to = { 51.3, 3.1 } } } } }, -- nose to nose over it
		Carriers = { post = 45.8, far = 9, side = 2.8, Scenes = { -- a pair across from the corner; both want the sack
			{ { at = { 44.7, 4.1 }, to = { 47.9, 2.9 }, does = "tug", with = 2 }, { at = { 47.9, 2.9 }, to = { 44.7, 4.1 }, does = "tug", with = 1 } },
			{ { at = { 44.1, 3.9 }, to = { 45.2, 1.2 }, does = "doze" }, { at = { 47.9, 2.9 }, to = { 44.7, 4.1 }, does = "sneak", with = 1 } } } }, -- one has gone to sleep over it, and the other one helps itself
		Hearth = { post = 46.5, far = 5, side = -1.7, Scenes = { -- the Elder, the young ones and who is left, in their corner
			{ { at = { 48.55, -2.8 }, to = { 45.5, -2.9 }, does = "show", with = 3 }, { at = { 50.3, -1.5 }, to = { 47.8, -2.7 }, does = "light", with = 1 }, { at = { 45.2, -3 }, to = { 48.3, -2.7 }, does = "copy", with = 1 }, { at = { 43.3, -3.4 }, to = { 47, -3.2 }, does = "copy", with = 1 }, -- the Elder shows what it found
				{ at = { 43.6, -2.2 }, to = { 47, -3.3 } }, { at = { 46.9, -2 }, to = { 47.6, -3.4 } }, { at = { 41, -2.4 }, to = { 44, -3.2 } }, { at = { 51.2, -2.2 }, to = { 48, -3 } } },
			{ { at = { 48.6, -3.7 }, to = { 48.5, -6 }, does = "write" }, { at = { 49.75, -2.05 }, to = { 50.3, -3.3 }, does = "sort" }, { at = { 45.3, -2.4 }, to = { 42.6, -2.3 }, does = "roll", with = 4 }, { at = { 42.2, -2.2 }, to = { 45, -2.4 }, does = "roll", with = 3 }, -- it scratches a sign, one goes through the heap, the young ones play
				{ at = { 43.7, -3.7 }, to = { 43.7, -2 } }, { at = { 47, -2 }, to = { 48.3, -3.7 } }, { at = { 41, -3.2 }, to = { 43.5, -2.4 } }, { at = { 51.4, -1.9 }, to = { 50.6, -3.4 } } } } },
	},
	Doing = { Long = { 14, 30 }, Between = { 5, 11 } }, -- seconds they are at it, and seconds they go about before they come back to it
	Order = { "Scouts", "Carriers", "Hearth" },
	Lead = { KoboldElder = 1, KoboldClaw = 2, KoboldHorn = 3, KoboldScale = 4, KoboldTail = 5, KoboldYoung = 6 },
	Beside = { { 0, 0 }, { -2.1, 0.5 }, { 2.2, -0.4 }, { -4, -0.4 }, { 4.2, 0.5 }, { -5.9, 0.4 }, { 6.1, -0.5 }, { -7.7, -0.4 } }, -- where each goes beside the one who leads: along the way, and nearer to the wall or farther from it
	Follow = { Late = { 0.2, 0.9 }, Loose = 1.3, Talk = { 1.6, 4 } }, -- seconds until they come after; studs out of place before they move up; seconds they look at one of them before they look at another
	Most = 12,
	Know = { -- PROPOSED numbers
		Need = 8, -- so much has to be known before there can be one more
		Watch = 1 / 15, Cap = 6, -- a second of watching somebody; the most one visitor can teach them in a visit
		Lived = 4, -- a fight they came out of
		Alone = 1 / 4, -- a minute among themselves
		Empty = 20, -- minutes after the last of them fell until the piece that was left behind gets up
	},
	Shy = { -- how they are with somebody who does them nothing
		Flee = 8, To = 15, -- nearer than this they scurry off, to this far
		Heed = 7, -- who is so much farther off goes along when one of its company bolts
		Creep = 4, Near = 8, Behind = 1.7, -- the next of them stays so much farther back
		Dash = { 2, 4.5 }, Pause = { 0.7, 2.2 }, -- who stands still so long is looked at from nearby, in little dashes
		Corner = { 3.6, 2.5 }, -- somebody stands on top of it for so long and it can go nowhere: it bites
		Touch = { 5, 5 }, Warn = 2, -- so near to the heap, for so long; they all look up after this long
		Still = 3, -- studs a second and less is standing still
	},
	Anger = { Lasts = 14, Lost = 3, AtOnce = 2, Ring = 9, Near = 7, Help = 45, -- seconds after the last blow; out of sight so long; how many strike at once, where the others wait
		Round = { Past = 4.5, Wide = 2.8, Seconds = 2.2, Again = 6 }, -- the second of a pair runs round to your other side: so far past you, so far beside you, for so long at most
		Scared = 7 }, -- seconds one keeps away after the last of its company fell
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

-- Who keeps company with whom: two by two at either end, the Elder, the young and the rest at the heap. `now` is how it was: nobody changes without a reason,
-- one who has lost the other goes to the heap, and when two grown ones are to spare there, they go out as a pair.
function KoboldDen.bands(people: { string }, now: { string }?): { string }
	local bands: { string }, free, count = {}, {}, { Scouts = 0, Carriers = 0, Hearth = 0 }
	for i, kind in people do
		local was = now and now[i]
		local home = kind == "KoboldElder" or kind == "KoboldYoung"
		bands[i] = if home or not was then "Hearth" else was
		count[bands[i]] += 1
	end
	for i, band in bands do
		if band ~= "Hearth" and count[band] == 1 then bands[i], count[band] = "Hearth", 0 end
	end
	for i, kind in people do
		if bands[i] == "Hearth" and kind ~= "KoboldElder" and kind ~= "KoboldYoung" then table.insert(free, i) end
	end
	for _, band in { "Scouts", "Carriers" } do
		if count[band] > 0 or #free < 2 then continue end
		for _ = 1, 2 do bands[table.remove(free, 1) :: number] = band end
	end
	return bands
end

return KoboldDen
