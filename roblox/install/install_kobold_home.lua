-- Elysium: KoboldHome installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[KoboldHomeInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ServerScriptService.KoboldSmall', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: makes the small kobolds out of the full grown ones: their bodies, from the templates in ReplicatedStorage.Creatures, and where what they strike with is.
-- Dependencies: KoboldData (Small, size, template), KoboldReach, ReplicatedStorage.Creatures.
-- Public: bodies(), once before the first one is spawned; reach(kind) -> the rows CreatureStrikes reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("KoboldData")) :: any
local REACH = require(script.Parent:WaitForChild("KoboldReach")) :: any

local KoboldSmall = {}

-- No new meshes: the same ones, scaled with their bones. Rest is where a mesh lies, seen from the spot on the ground under the kobold.
function KoboldSmall.bodies()
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	if not folder then return end
	for _, def in DATA.Kinds do
		if not def.template or folder:FindFirstChild(def.body) then continue end
		local whole = folder:FindFirstChild(def.template)
		if not (whole and whole:IsA("Model")) then continue end
		local model = whole:Clone()
		model:ScaleTo(whole:GetScale() * def.size)
		for _, piece in model:GetDescendants() do
			if def.tint and piece:IsA("SurfaceAppearance") then piece.Color = def.tint end
			local rest = piece:GetAttribute("Rest")
			if not (piece:IsA("BasePart") and typeof(rest) == "CFrame") then continue end
			local near = rest.Rotation + rest.Position * def.size
			piece:SetAttribute("Rest", near)
			piece.CFrame = near
		end
		model.Name = def.body
		model:SetAttribute("DisplayName", def.body)
		model:SetAttribute("MidFrom", DATA.Small.MidFrom)
		model:SetAttribute("FarFrom", DATA.Small.FarFrom)
		model.Parent = folder
	end
end

function KoboldSmall.reach(kind: string): any
	local rows, size = REACH[DATA.Who[kind]], DATA.Kinds[kind].size
	if not size then return rows end
	local small = {}
	for id, attack in rows do
		local near = {}
		for at, pictures in attack.near do
			near[at] = {}
			for i, lines in pictures do
				near[at][i] = {}
				for n, line in lines do
					local row = table.clone(line)
					for k, x in row do row[k] = x * size end
					near[at][i][n] = row
				end
			end
		end
		small[id] = { hit = attack.hit, free = attack.free, frames = attack.frames, near = near }
	end
	return small
end

return KoboldSmall
]=] })
table.insert(NEW, { path = 'ServerScriptService.KoboldDen', class = 'ModuleScript', source = [=[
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
		Seam = { { s = 59, side = 4.95, up = 0.25, size = 1.7, turn = 20 }, { s = 59, side = 4.9, up = 1.15, size = 1.8, turn = 75 }, { s = 59.6, side = 4.7, up = 0.15, size = 1, turn = 130 }, { s = 57.9, side = 4.6, up = 0.12, size = 0.8, turn = 240 } }, -- the coal where they dig
		Lantern = { s = 46.85, side = -4.3, up = 0.9 },
	},
	People = { "KoboldTail", "KoboldClaw", "KoboldHorn", "KoboldScale", "KoboldElder", "KoboldTail", "KoboldYoung", "KoboldYoung" }, -- who lives there at first
	Size = "Small", -- which of them: people work here and the gallery is low, so the small ones ("" for the full grown)
	Bands = { -- two pairs and a group; each goes about together, whoever comes first in Lead leads it
		-- Scenes: what they do there by turns. Each spot: where one stands, whoever leads first, and what it looks at ({ s, side }); does: what it does there (KoboldTasks) as soon as the one of rank `with` stands there too
		Scouts = { post = 52, far = 9, side = 2.8, Scenes = { -- a pair beyond the corner: they see first who comes from the lift
			{ { at = { 55.9, 3 }, to = { 57.2, 5 }, does = "dig" }, { at = { 60.6, 2.5 }, to = { 58.8, 4.3 }, does = "light" } }, -- one digs coal out of the wall, the other one holds the lamp
			{ { at = { 51.3, 3.1 }, to = { 52.7, 1.3 } }, { at = { 52.7, 1.3 }, to = { 51.3, 3.1 } } } } }, -- nose to nose over it
		Carriers = { post = 45.8, far = 9, side = 2.8, Scenes = { -- a pair across from the corner; both want the sack
			{ { at = { 44.35, 4.1 }, to = { 48.25, 2.85 }, does = "tug", with = 2 }, { at = { 48.25, 2.85 }, to = { 44.35, 4.1 }, does = "tug", with = 1 } },
			{ { at = { 43.95, 3.8 }, to = { 47, 4.2 }, does = "doze" }, { at = { 47.9, 2.9 }, to = { 44.7, 4.1 }, does = "sneak", with = 1 } } } }, -- one has gone to sleep over it, and the other one helps itself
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
]=] })
table.insert(NEW, { path = 'ServerScriptService.KoboldMind', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a kobold at home, always in company, two by two or round the Elder: curious, shy, and only dangerous when one of them is hurt, cornered or robbed. What it does when it fights is the Hunter's mind, as everywhere else.
-- Dependencies: KoboldDen (every number), CreatureMinds.Hunter and the World CreatureService hands over; the home it lives in (KoboldHome) lies in b.own.den.
-- Public: start(world, hunter); settle(b, den, kind, s); company(den), whenever one came or went; look(den, now); rouse(den, char?, now); think, died, gone as every mind of CreatureMinds.
local Players = game:GetService("Players")
local DEN = require(script.Parent:WaitForChild("KoboldDen")) :: any
local CFG = DEN.CFG
local SHY, ANGER, KNOW, LESSON, NEST, FOLLOW = CFG.Shy, CFG.Anger, CFG.Know, CFG.Lesson, CFG.Nest, CFG.Follow

local KoboldMind = {}
local World: any, Hunter: any = nil, nil

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function show(b: any, mode: string)
	if b.mode ~= mode then World.show(b, mode) end
end

local function placeOf(den: any, s: number, side: number): Vector3
	return den.origin:PointToWorldSpace(den.way:at(s, side))
end

-- Along the way, round every bend, a few studs ahead at a time.
local function run(b: any, to: number, side: number, speed: number)
	local den, s = b.own.den, b.own.s
	local gap = to - s
	local ahead = if math.abs(gap) < 3.5 then to else s + 3.5 * math.sign(gap)
	World.go(b, placeOf(den, ahead, DEN.side(ahead, side)), speed)
end

local function watch(b: any, at: Vector3)
	World.halt(b)
	World.face(b, at)
end

local function within(s: number): number
	return math.clamp(s, CFG.Range[1], CFG.Range[2])
end

local function alive(b: any): boolean
	return b.hum.Health > 0
end

-- One of them moves in. own.kind is who it is, whatever its size.
function KoboldMind.settle(b: any, den: any, kind: string, s: number)
	local own = b.own
	own.den, own.kind, own.s, own.side, own.rank = den, kind, s, 0, 1
	own.health, own.idleUntil = b.hum.Health, 0
	b.mind, b.calm = KoboldMind, true
end

-- Who goes with whom now. den.bands[name] is the list of them, the one who leads first.
function KoboldMind.company(den: any)
	local people, kinds, was = {}, {}, {}
	for _, b in den.people do
		if not alive(b) then continue end
		table.insert(people, b)
		table.insert(kinds, b.own.kind)
		table.insert(was, b.own.band or false)
	end
	den.bands = {}
	for i, band in DEN.bands(kinds, was) do
		people[i].own.band = band
		local list = den.bands[band] or {}
		den.bands[band] = list
		table.insert(list, people[i])
	end
	for _, list in den.bands do
		table.sort(list, function(a, b)
			local x, y = CFG.Lead[a.own.kind], CFG.Lead[b.own.kind]
			if x ~= y then return x < y end
			return a.model:GetAttribute("Seed") < b.model:GetAttribute("Seed")
		end)
		for rank, b in list do b.own.rank = rank end
	end
end

---------------------------------------------------------------------------
-- The home as a whole: who is there, what they know, whom they are angry with
---------------------------------------------------------------------------
-- All of them against one; those too far off do not hear of it.
function KoboldMind.rouse(den: any, char: Model?, now: number)
	local who = char
	if not who then return end
	den.anger = { who = who, till = now + ANGER.Lasts, seen = now }
	table.clear(den.does)
	den.lesson = nil
end

local function appease(den: any)
	den.anger = nil
	table.clear(den.strikers)
	den.know = math.min(den.know + KNOW.Lived, KNOW.Need * 2)
end

local function visitors(den: any, dt: number)
	local nest = den.way:at(NEST.s, NEST.side)
	for char in den.seen do
		if not World.fair(char) then den.seen[char] = nil end
	end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = World.fair(char)
		if not (char and root) then continue end
		local at = den.origin:PointToObjectSpace(root.Position)
		local s, off, up = den.way:of(at)
		local one = den.seen[char]
		if off > CFG.Breadth or math.abs(up) > CFG.High then
			den.seen[char] = nil
			continue
		elseif not one then
			one = { still = 0, touch = 0, taught = 0 }
			den.seen[char] = one
			den.pass(char)
		end
		local speed = root.AssemblyLinearVelocity.Magnitude
		one.s, one.root = s, root
		one.still = if speed < SHY.Still then one.still + dt else 0
		one.touch = if (at - nest).Magnitude < SHY.Touch[1] then one.touch + dt else 0
		if one.watched and one.taught < KNOW.Cap then
			one.taught += dt * KNOW.Watch
			den.know = math.min(den.know + dt * KNOW.Watch, KNOW.Need * 2)
		end
		one.watched = false
	end
end

-- The one who knows enough shows another how it is done, and a young one is there. Nobody may stand too near.
local function teach(den: any, now: number)
	for _, one in den.seen do
		if math.abs(one.s - NEST.s) < LESSON.Clear then
			den.lesson = nil
			return
		end
	end
	local lesson = den.lesson
	if lesson then
		if now > lesson.till or not alive(lesson.elder) or not alive(lesson.pupil) then
			den.lesson = nil
		elseif lesson.elder.own.ready and lesson.pupil.own.ready then
			lesson.since = lesson.since or now
			if now - lesson.since >= LESSON.Hold then
				den.lesson = nil
				den.know -= KNOW.Need
				den.born(lesson.pupil)
			end
		end
		return
	end
	if den.know < KNOW.Need or #den.people >= CFG.Most then return end
	local elder, pupil = nil, nil
	for _, b in den.people do
		if not alive(b) then continue end
		if b.own.kind == "KoboldElder" then elder = elder or b elseif b.own.kind ~= "KoboldYoung" then
			if not pupil or math.abs(b.own.s - NEST.s) < math.abs(pupil.own.s - NEST.s) then pupil = b end
		end
	end
	if not (elder and pupil) then return end
	elder.own.ready, pupil.own.ready = false, false
	den.lesson = { elder = elder, pupil = pupil, till = now + LESSON.Patience }
end

-- A few times a second, by whoever thinks first.
function KoboldMind.look(den: any, now: number)
	local dt = now - den.lookedAt
	if dt < CFG.Look then return end
	den.lookedAt = now
	visitors(den, math.min(dt, 1))
	local anger = den.anger
	if anger then
		if den.seen[anger.who] then anger.seen = now end
		if now > anger.till or now - anger.seen > ANGER.Lost then appease(den) end
		return
	end
	for char, one in den.seen do
		if one.touch >= SHY.Touch[2] then
			one.touch = 0
			KoboldMind.rouse(den, char, now)
			return
		end
	end
	teach(den, now)
end

---------------------------------------------------------------------------
-- One of them
---------------------------------------------------------------------------
-- The one who leads goes about, and stops, and they talk; the others come after it.
local function lead(b: any, band: any, now: number)
	local own, def = b.own, b.def
	if own.to then
		if math.abs(own.to - own.s) > 0.8 and now < own.toUntil then
			run(b, own.to, own.side, def.stroll)
			return
		end
		own.to, own.idleUntil = nil, now + between(def.own.Pause)
	end
	if now < own.idleUntil then
		KoboldMind.talk(b, now)
		return
	end
	local to = own.s + between(def.own.Dash) * (if math.random() < 0.5 then 1 else -1)
	if math.abs(to - band.post) > band.far then to = band.post + band.far * (math.random() * 2 - 1) end
	own.to, own.side = within(to), band.side
	own.toUntil = now + math.abs(own.to - own.s) / def.stroll * 2 + 3
end

-- They stand together and look at one another, now at this one, now at that one.
function KoboldMind.talk(b: any, now: number)
	local own = b.own
	local list = own.den.bands[own.band]
	World.halt(b)
	if now >= (own.talkUntil or 0) or not own.talksTo or not alive(own.talksTo) then
		own.talkUntil = now + between(FOLLOW.Talk)
		own.talksTo = if own.rank > 1 and math.random() < 0.6 then list[1] else list[math.random(#list)] -- itself: it looks at nothing much
	end
	if own.talksTo ~= b and alive(own.talksTo) then World.face(b, own.talksTo.root.Position) else World.keep(b) end
end

local function follow(b: any, first: any, now: number)
	local own, def = b.own, b.def
	local beside = CFG.Beside[math.min(own.rank, #CFG.Beside)]
	local goal = first.own.to or first.own.s
	local to = within(goal + beside[1])
	if math.abs(to - goal) < 1 then to = within(goal - beside[1]) end -- the end of their home: on the other side of it then
	local off = math.abs(to - own.s)
	if own.behind then
		if off < 0.6 or now > own.behindUntil then own.behind = nil end
	elseif off > FOLLOW.Loose then
		own.comes = own.comes or now + between(FOLLOW.Late)
		if now >= own.comes then own.behind, own.comes, own.behindUntil = true, nil, now + off / def.stroll * 2 + 2 end
	end
	if own.behind then
		run(b, to, CFG.Bands[own.band].side + beside[2], def.stroll * (if off > 4 then 1.8 else 1.12)) -- who fell back trots
	else
		KoboldMind.talk(b, now)
	end
end

-- What their company does when nobody is there: each to its own spot, out of the way, and at it. True while they are.
local function busy(b: any, now: number): boolean
	local own, list = b.own, b.own.den.bands[b.own.band]
	local does = own.den.does[own.band]
	if not does or now > does.till then
		local at = not (does and does.at)
		does = { at = at, till = now + between(if at then CFG.Doing.Long else CFG.Doing.Between), scene = ((does and does.scene or 0) + (if at then 1 else 0)) } -- another thing each time
		own.den.does[own.band] = does
	end
	local scenes = CFG.Bands[own.band].Scenes
	local spot = scenes[(does.scene - 1) % #scenes + 1][own.rank]
	if not (does.at and spot) then
		own.there = false
		return false
	end
	local at = placeOf(own.den, spot.at[1], spot.at[2])
	local off = at - b.root.Position
	local far = Vector3.new(off.X, 0, off.Z).Magnitude
	if far > (if own.there then 0.9 else 0.35) and now < (own.thereBy or math.huge) then
		own.there = false
		own.thereBy = own.thereBy or now + 20
		show(b, "roam")
		if math.abs(spot.at[1] - own.s) > 3 then run(b, spot.at[1], CFG.Bands[own.band].side, b.def.stroll * 1.1) else World.go(b, at, b.def.stroll * 0.8) end
		return true
	end
	own.there, own.thereBy, own.to, own.behind = true, nil, nil, nil
	local mate = list[spot.with or 0]
	watch(b, placeOf(own.den, spot.to[1], spot.to[2]))
	show(b, if spot.does and (not spot.with or mate and alive(mate) and mate.own.there) then spot.does else "roam")
	return true
end

local function stroll(b: any, now: number)
	if busy(b, now) then return end
	show(b, "roam")
	local own = b.own
	local first = own.den.bands[own.band][1]
	if first == b or not alive(first) then lead(b, CFG.Bands[own.band], now) else follow(b, first, now) end
end

-- To its place before the heap; the two of them stand to either side and look at it.
local function attend(b: any, lesson: any)
	local own = b.own
	local s = NEST.s + (if lesson.elder == b then 1.9 else -1.9)
	show(b, "roam")
	local nest = placeOf(own.den, NEST.s, NEST.side)
	if math.abs(own.s - s) > 0.7 and not own.ready then
		run(b, s, 0, b.def.speed * 0.6)
	else
		own.ready = true
		watch(b, nest)
	end
end

-- One bolts, and its company with it, each to its own spot.
local function bolt(b: any, to: number, now: number)
	local own = b.own
	own.fleeTo, own.fleeUntil = to, now + math.abs(to - own.s) / b.def.speed * 1.6 + 1
	own.side, own.corner, own.there = if own.rank % 2 == 1 then CFG.Side else -CFG.Side, nil, false -- along the walls, past whoever it is
	show(b, "scurry")
	run(b, to, own.side, b.def.speed)
end

local function boltAll(b: any, from: number, away: number, now: number)
	for _, other in b.own.den.bands[b.own.band] do
		local own = other.own
		local off = (own.s - from) * away
		if not alive(other) or own.fleeTo or off < -1 or off > SHY.Flee + SHY.Heed then continue end
		local to = within(from + away * (SHY.To + (own.rank - 1) * 1.3))
		if (to - own.s) * away > 1 then bolt(other, to, now) end
	end
end

-- Somebody is there who does them nothing.
local function shy(b: any, one: any, now: number)
	local own, def = b.own, b.def
	local gap = one.s - own.s
	local dist, at = math.abs(gap), one.root.Position
	one.watched = true
	own.to = nil
	if one.touch >= SHY.Warn then
		show(b, "alert")
		watch(b, at)
		return
	end
	if own.fleeTo then
		if math.abs(own.fleeTo - own.s) > 0.8 and now < own.fleeUntil then
			run(b, own.fleeTo, own.side, def.speed)
			return
		end
		own.fleeTo, own.nextDash = nil, now + between(SHY.Pause)
	end
	if dist < SHY.Flee then
		local away = if gap > 0 then -1 else 1
		local to = within(one.s + away * SHY.To)
		if (to - own.s) * away > 2.5 then
			bolt(b, to, now)
			boltAll(b, one.s, away, now)
		else -- no further: it makes room, and looks
			show(b, "cower")
			if (at - b.root.Position).Magnitude < SHY.Corner[1] then
				own.corner = own.corner or now
				if now - own.corner > SHY.Corner[2] then
					own.corner = nil
					KoboldMind.rouse(own.den, one.root.Parent, now)
					return
				end
			else
				own.corner = nil
			end
			local ahead = own.den.way:turn(own.s)
			local left = Vector3.new(ahead.Z, 0, -ahead.X)
			local there = own.den.origin:PointToObjectSpace(at) - own.den.way:at(one.s)
			local want = if there:Dot(left) > 0 then -CFG.Side else CFG.Side
			local spot = placeOf(own.den, own.s, DEN.side(own.s, want))
			local off = spot - b.root.Position
			if Vector3.new(off.X, 0, off.Z).Magnitude > 0.7 then World.go(b, spot, def.speed) else watch(b, at) end
		end
		return
	end
	own.corner = nil
	local near = SHY.Near + (own.rank - 1) * SHY.Behind + (own.keeps or 0) -- the boldest goes first, the others look past it
	if one.still >= SHY.Creep and dist > near then -- what is it? a little nearer, and stop, and a little nearer
		show(b, "creep")
		if own.creepTo then
			if math.abs(own.creepTo - own.s) > 0.6 and now < own.creepUntil then
				run(b, own.creepTo, own.side, def.speed * 0.8)
				return
			end
			own.creepTo, own.nextDash = nil, now + between(SHY.Pause)
		end
		if now >= (own.nextDash or 0) then
			own.keeps = math.random() * 1.5
			own.creepTo = within(own.s + math.sign(gap) * math.min(between(SHY.Dash), dist - near + 0.7))
			own.creepUntil = now + 2
		end
	else
		own.creepTo = nil
		show(b, "watch")
	end
	watch(b, at)
end

-- Whether one who strikes has another of its own company who could strike with it.
local function timidNow(b: any, now: number): boolean
	return b.own.kind == "KoboldYoung" or b.own.kind == "KoboldElder" or now < (b.own.scaredUntil or 0)
end

local function helper(den: any, b: any, now: number): boolean
	for _, other in den.bands[b.own.band] or {} do
		if other ~= b and alive(other) and not timidNow(other, now) and not den.strikers[other] then return true end
	end
	return false
end

-- Two strike, and both from the same side: the one farther off runs round you, close along the wall.
local function around(b: any, one: any, s: number, gap: number, now: number): boolean
	local own, round = b.own, ANGER.Round
	if own.round then
		if now > own.round.till or (own.s - s) * own.round.way > 2.5 then
			own.round = nil
			return false
		end
		run(b, within(s + own.round.way * round.Past), own.round.side, b.def.speed * 1.15)
		return true
	end
	if now < (own.roundAt or 0) or b.mode == "fight" then return false end
	for other in own.den.strikers do
		if other == b or (s - other.own.s) * gap <= 0 or math.abs(s - other.own.s) > math.abs(gap) or other.own.round then continue end
		local way = math.sign(gap)
		if math.abs(within(s + way * round.Past) - s) < round.Past - 1 then return false end -- there is no room on that side
		local there = own.den.origin:PointToObjectSpace(one.root.Position) - own.den.way:at(one.s)
		local ahead = own.den.way:turn(s)
		local left = there:Dot(Vector3.new(ahead.Z, 0, -ahead.X))
		own.round = { way = way, side = if left > 0 then left - round.Wide else left + round.Wide, till = now + round.Seconds }
		own.roundAt = now + round.Again
		show(b, "scurry")
		return true
	end
	return false
end

local function fight(b: any, one: any, now: number)
	local own, den = b.own, b.own.den
	local who = den.anger.who
	local s = math.clamp(one.s, CFG.Range[1] - 4, CFG.Range[2] + 4)
	local gap = s - own.s
	local dist = math.abs(gap)
	if b.prey ~= who then World.after(b, who) end
	local timid = timidNow(b, now)
	local mine = den.strikers[b]
	if not mine and not timid then
		local n, mate = 0, true
		for other in den.strikers do
			n += 1
			mate = other.own.band == own.band or not helper(den, other, now) -- two who belong together strike together
		end
		mine = n < ANGER.AtOnce and mate and dist < ANGER.Ring + 4
		if mine then den.strikers[b] = true end
	end
	if mine and timid then den.strikers[b], mine = nil, nil end
	if mine and around(b, one, s, gap, now) then return end
	if timid and dist < 4.5 then mine = true end -- even those bite when somebody is upon them
	if mine and dist <= ANGER.Near + (if b.mode == "fight" then 3 else 0) then
		if b.mode ~= "fight" and b.mode ~= "hunt" then World.show(b, "hunt") end
		b.calm = false
		Hunter.think(b, now)
		return
	end
	b.calm = true
	local ring = if mine then ANGER.Near - 1 else ANGER.Ring + (if timid then 6 else 0)
	local away = if gap > 0 then -1 else 1
	local to = within(s + away * ring)
	if dist > ring + 1.5 or (not mine and dist < ring - 3 and math.abs(to - own.s) > 2) then
		show(b, "hunt")
		run(b, to, own.side, b.def.speed)
	else
		show(b, "alert")
		watch(b, one.root.Position)
	end
end

function KoboldMind.think(b: any, now: number)
	local own, den = b.own, b.own.den
	own.s = den.way:of(den.origin:PointToObjectSpace(b.root.Position))
	KoboldMind.look(den, now)
	if b.hum.Health < own.health - 0.5 then
		local char = World.nearest(b.root.Position, ANGER.Help)
		KoboldMind.rouse(den, char, now)
	end
	own.health = b.hum.Health
	if den.bands[own.band] == nil then KoboldMind.company(den) end
	local anger = den.anger
	if b.mode == "strike" or b.mode == "stunned" or b.model:GetAttribute("CombatState") ~= "idle" then -- it ends what it began
		b.calm = anger == nil
		Hunter.think(b, now)
		return
	end
	if anger then
		local one = den.seen[anger.who]
		if one then
			fight(b, one, now)
		else
			watch(b, b.root.Position)
			show(b, "alert")
		end
		return
	end
	b.calm = true
	local lesson = den.lesson
	if lesson and (lesson.elder == b or lesson.pupil == b) then
		if b.prey then World.after(b, nil) end
		attend(b, lesson)
		return
	end
	local best, least, who = nil, b.def.notice, nil
	for char, one in den.seen do
		local far = math.abs(one.s - own.s)
		if far < least then best, least, who = one, far, char end
	end
	if b.prey ~= who then World.after(b, who) end -- its neck follows whom it looks at
	if best then
		shy(b, best, now)
	else
		own.fleeTo, own.creepTo, own.corner, own.round = nil, nil, nil, nil
		stroll(b, now)
	end
end

function KoboldMind.died(b: any)
	Hunter.died(b)
	local den = b.own.den
	den.strikers[b] = nil
	local left = {}
	for _, other in den.bands[b.own.band] or {} do
		if alive(other) then table.insert(left, other) end
	end
	if #left == 1 then left[1].own.scaredUntil = os.clock() + ANGER.Scared end -- alone: it runs to the others
	KoboldMind.company(den)
end

-- It is taken away, or lies there no longer.
function KoboldMind.gone(b: any)
	local den = b.own.den
	if den then
		den.strikers[b] = nil
		den.left(b)
	end
end

function KoboldMind.start(world: any, hunter: any)
	World, Hunter = world, hunter
end

return KoboldMind
]=] })
table.insert(NEW, { path = 'ServerScriptService.KoboldHome', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the kobolds' home in the Old Workings of the Coal Cave: fills it when somebody is in the mine, puts it away when nobody is, and remembers who is left and what they know.
-- Dependencies: KoboldDen (numbers), KoboldSmall (their bodies), KoboldMind (what each does), CreatureService's World, MinePlace (where the mine stands; the players' InCave and NearMine), ItemModels (the heap of what they carried off), ServerStorage.KoboldCorner (the shapes of tools/kobolds/nest.py; without them they live there just the same).
-- Public: start(world, hunter), by CreatureMinds; state(), learn(), reset(), empty(); ServerStorage.KoboldHome:Invoke(action, player?) -> { ok, msg } for the F2 menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DEN = require(script.Parent:WaitForChild("KoboldDen")) :: any
local MIND = require(script.Parent:WaitForChild("KoboldMind")) :: any
local SMALL = require(script.Parent:WaitForChild("KoboldSmall")) :: any
local CFG = DEN.CFG

-- What lies in the heap: models the game has (ItemModels.build), studs from its middle (x along the way, y up, z towards the rock), degrees, how large, its metal.
local HEAP: { { item: any, at: { number }, turn: { number }, size: number? } } = {
	{ item = { model = "Coal" }, at = { -0.9, 0.5, 0.5 }, turn = { 0, 40, 0 }, size = 2.1 },
	{ item = { model = "Coal" }, at = { 0.9, 0.55, 0.6 }, turn = { 20, 130, 0 }, size = 2.3 },
	{ item = { model = "Coal" }, at = { 0, 1.15, 1 }, turn = { 0, 210, 30 }, size = 2 },
	{ item = { model = "Coal" }, at = { -2, 0.3, -0.3 }, turn = { 0, 300, 10 }, size = 1.3 },
	{ item = { model = "Coal" }, at = { 2, 0.3, -0.2 }, turn = { 0, 80, 0 }, size = 1.4 },
	{ item = { model = "Pickaxe", iconColor = Color3.fromRGB(112, 106, 102) }, at = { -1.7, 1.75, 0.3 }, turn = { 20, 8, 16 }, size = 1.1 },
	{ item = { model = "Pickaxe", iconColor = Color3.fromRGB(140, 92, 62) }, at = { 0.3, 1.6, -0.7 }, turn = { -74, 24, 10 } },
	{ item = { model = "RoundShield", iconColor = Color3.fromRGB(118, 104, 90) }, at = { 1.4, 1.5, 1.1 }, turn = { 14, 0, 0 }, size = 0.9 },
	{ item = { model = "Hammer", iconColor = Color3.fromRGB(112, 106, 102) }, at = { -0.4, 1.5, 0.3 }, turn = { -80, -50, 10 } },
	{ item = { model = "Satchel" }, at = { -1, 0.55, -0.9 }, turn = { -12, 20, 6 }, size = 1.1 },
	{ item = { model = "Flask" }, at = { 0.5, 0.35, -1.1 }, turn = { 0, 30, 78 }, size = 1.1 },
	{ item = { model = "Coins" }, at = { 1.2, 0.2, -1.2 }, turn = { 0, 0, 0 }, size = 1.1 },
}

-- Where the middle of each shape of their corner is, studs from the mine's mouth (printed by tools/kobolds/nest.py).
local CORNER: { [string]: { number } } = {
	KoboldSacks = { 8.294, -249.521, -50.670 },
	KoboldCloth = { 8.290, -249.676, -50.163 },
	KoboldStraw = { 8.483, -249.659, -50.186 },
	KoboldCrate = { 3.735, -249.555, -48.238 },
	KoboldSack = { 8.600, -249.719, -42.424 },
	KoboldCage = { 3.640, -248.786, -48.422 },
	KoboldScratches = { 3.994, -246.639, -49.862 },
}

local KoboldHome = {}
local World: any = nil
local den: any = nil
local kinds: { string } = table.clone(CFG.People) -- who lives there while they are put away
local know = 0
local corner: Folder? = nil
local leftAt, emptyAt = 0, 0 -- when nobody was there any more; when the last of them fell
local filled, heap = false, nil :: Model?
local WARM = Color3.fromRGB(255, 176, 92) -- their lantern, the light of KoboldData.Glow.Lamp

local function kindsNow(): { string }
	if not filled then return kinds end
	local list = {}
	for _, b in den.people do table.insert(list, b.own.kind) end
	return list
end

-- Nobody gets stuck on one of them: whoever comes through goes past them as through grass. Their blows and yours still meet.
local function pass(b: any, char: Model)
	for _, part in char:GetChildren() do
		if not (part:IsA("BasePart") and part.CanCollide) then continue end
		local free = Instance.new("NoCollisionConstraint")
		free.Part0, free.Part1 = b.root, part
		free.Parent = b.root -- and goes when the kobold goes
		part.Destroying:Once(function() free:Destroy() end)
	end
end

local function passAll(char: Model)
	for _, b in den.people do
		if not b.own.passes[char] then
			b.own.passes[char] = true
			pass(b, char)
		end
	end
end

local function settle(kind: string, s: number, side: number, facing: Vector3?): any
	local at = den.origin:PointToWorldSpace(den.way:at(s, side))
	local size, n = CFG.Size, 0
	for _, other in den.people do n += if other.own.kind == "KoboldYoung" then 1 else 0 end
	if kind == "KoboldYoung" and n % 2 == 1 and size ~= "" then size = "Tiny" end -- no two beside each other alike
	local b = World.bear(kind .. size, CFrame.lookAt(at, at + (facing or den.origin:VectorToWorldSpace(den.way:turn(s)))))
	if not b then return nil end
	MIND.settle(b, den, kind, s)
	table.insert(den.people, b)
	b.own.passes = setmetatable({}, { __mode = "k" })
	for char in den.seen do passAll(char) end
	return b
end

-- A young one: it drops off the tail of the one who has understood, and rolls to its feet before the heap.
local function born(pupil: any)
	local from = World.origin(pupil) * CFrame.new(0, 1.2, 2)
	local b = settle("KoboldYoung", CFG.Nest.s, 0.6)
	if not b then return end
	local to = World.origin(b)
	MIND.company(den)
	local hop = CFG.Lesson.Hop
	World.show(b, "roam")
	World.fly(b, hop, function(t: number): CFrame
		local u = math.clamp(t / hop, 0, 1)
		return CFrame.new(from.Position:Lerp(to.Position, u) + Vector3.new(0, 2.2 * u * (1 - u), 0)) * to.Rotation
	end, function() World.carry(b, false) end)
end

local function buildHeap()
	local found = ReplicatedStorage:FindFirstChild("ItemModels")
	if not found then return end
	local items = require(found) :: any
	local model = Instance.new("Model")
	model.Name = "KoboldHeap"
	local nest = CFG.Nest
	local middle = den.way:at(nest.s, nest.side)
	local foot = World.ground(den.origin:PointToWorldSpace(middle), 3) or den.origin:PointToWorldSpace(middle)
	local towards = den.origin:VectorToWorldSpace(den.way:at(nest.s, nest.side - 1) - middle)
	local base = CFrame.lookAt(foot, foot - towards) -- its back to the rock: +z goes into it
	for _, one in HEAP do
		local piece = items.build(one.item)
		if not piece then continue end
		if one.size then piece:ScaleTo(one.size) end
		piece:PivotTo(base * CFrame.new(one.at[1], one.at[2], one.at[3]) * CFrame.Angles(math.rad(one.turn[1]), math.rad(one.turn[2]), math.rad(one.turn[3])))
		for _, part in piece:GetDescendants() do
			if part:IsA("BasePart") then part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false end
		end
		piece.Parent = model
	end
	model.Parent = workspace
	heap = model
end

local function still(part: BasePart)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
end

-- The nest, the table, the scratches, the lantern, and the two things they have in their hands (KoboldPoses moves those on each client; Rest is where they lie).
local function buildCorner()
	local folder = Instance.new("Folder")
	folder.Name = "KoboldCorner"
	local shapes = ServerStorage:FindFirstChild("KoboldCorner")
	for name, at in CORNER do
		local shape = shapes and shapes:FindFirstChild(name, true)
		if not (shape and shape:IsA("BasePart")) then continue end
		local part = shape:Clone()
		still(part)
		part.CFrame = den.origin * CFrame.new(at[1], at[2], at[3]) * (shape:GetAttribute("Turn") or CFrame.identity)
		part.Parent = folder
	end
	local function spot(one: any): CFrame
		local at = den.origin:PointToWorldSpace(den.way:at(one.s, one.side))
		at = (World.ground(at, 3) or at) + Vector3.new(0, one.up or 0, 0)
		return CFrame.lookAt(at, at + den.origin:VectorToWorldSpace(den.way:turn(one.s)))
	end
	local sack = folder:FindFirstChild("KoboldSack") :: BasePart?
	if sack then -- its frame lies from the one who pulls to the other; Sits: how the mesh lies in that frame
		local one, two = CFG.Bands.Carriers.Scenes[1][1].at, CFG.Bands.Carriers.Scenes[1][2].at
		local along = (den.way:at(two[1], two[2]) - den.way:at(one[1], one[2])) * Vector3.new(1, 0, 1)
		local rest = CFrame.lookAt(sack.Position, sack.Position + den.origin:VectorToWorldSpace(along))
		sack:SetAttribute("Sits", rest:ToObjectSpace(sack.CFrame))
		sack:SetAttribute("Rest", rest)
		sack:SetAttribute("Whole", sack.Size) -- they stretch it (KoboldPoses)
	end
	-- what they take into their hands: Rest is where it lies, Held where they hold it up, or the other end of its way
	local items = ReplicatedStorage:FindFirstChild("ItemModels")
	local function thing(name: string, item: any, size: number, lies: CFrame, high: CFrame?)
		local model = items and (require(items) :: any).build(item)
		if not model then return end
		model.Name = name
		model:ScaleTo(size)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then still(part) end
		end
		model:PivotTo(lies)
		model:SetAttribute("Rest", lies)
		model:SetAttribute("Held", high)
		model.Parent = folder
	end
	local at = CFG.Corner
	thing("KoboldFind", { model = "CutGem", iconColor = Color3.fromRGB(240, 170, 60) }, 1, spot(at.Find), spot(at.Held))
	local one, two = spot(at.Lump), spot(at.Ends)
	thing("KoboldLump", { model = "Coal" }, 1.15, CFrame.lookAt(one.Position, two.Position), CFrame.lookAt(two.Position, two.Position * 2 - one.Position))
	thing("KoboldStone", { model = "CutGem", iconColor = Color3.fromRGB(120, 150, 170) }, 0.8, spot(at.Stone), spot(at.Eye))
	for i, lump in at.Seam do thing("KoboldSeam" .. i, { model = "Coal" }, lump.size, spot(lump) * CFrame.Angles(0, math.rad(lump.turn), 0)) end
	local flame = Instance.new("Part")
	flame.Name, flame.Shape, flame.Size, flame.Material, flame.Color = "KoboldLantern", Enum.PartType.Ball, Vector3.one * 0.3, Enum.Material.Neon, WARM
	still(flame)
	flame.CFrame = spot(CFG.Corner.Lantern) * CFrame.new(0, 0.28, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = WARM, 15, 1.5, false
	light.Parent = flame
	flame.Parent = folder
	folder.Parent = workspace
	corner = folder
end

local function fill()
	if filled then return end
	local now = os.clock()
	local empty = if #kinds == 0 then (now - emptyAt) / 60 else 0
	kinds, know = DEN.grow(kinds, know, (now - leftAt) / 60, empty)
	filled = true
	den.know, den.lookedAt, den.anger, den.lesson = know, now, nil, nil
	table.clear(den.seen)
	table.clear(den.strikers)
	table.clear(den.does)
	local bands, n = DEN.bands(kinds), {}
	for i, kind in kinds do
		local band = bands[i]
		n[band] = (n[band] or 0) + 1
		local spots = CFG.Bands[band].Scenes[1]
		local spot = spots[math.min(n[band], #spots)]
		settle(kind, spot.at[1], spot.at[2])
	end
	MIND.company(den)
	buildHeap()
	buildCorner()
end

local function putAway()
	if not filled then return end
	kinds, know, leftAt = kindsNow(), den.know, os.clock()
	filled = false
	local all = den.people
	den.people = {}
	for _, b in all do b.model:Destroy() end
	if heap then heap:Destroy() end
	if corner then corner:Destroy() end
	heap, corner = nil, nil
end

-- One of them lies there no longer, or was taken away.
local function left(b: any)
	local i = table.find(den.people, b)
	if not i then return end
	table.remove(den.people, i)
	MIND.company(den)
	if #den.people == 0 then emptyAt = os.clock() end
end

---------------------------------------------------------------------------
-- Who is in the mine: MinePlace tells each player's InCave and NearMine
---------------------------------------------------------------------------
local leaving = 0

local function here(): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InCave") == CFG.Mine or player:GetAttribute("NearMine") == CFG.Mine and player:GetAttribute("InCave") ~= nil then return true end
	end
	return false
end

local function count()
	leaving += 1
	if here() then
		fill()
		return
	end
	local mine = leaving
	task.delay(CFG.Linger, function()
		if mine == leaving and not here() then putAway() end
	end)
end

local function follow(player: Player)
	player:GetAttributeChangedSignal("InCave"):Connect(count)
	player:GetAttributeChangedSignal("NearMine"):Connect(count)
	count()
end

---------------------------------------------------------------------------
-- For tests and the F2 menu
---------------------------------------------------------------------------
function KoboldHome.state(): { filled: boolean, people: { string }, know: number, angry: boolean, lesson: boolean }
	return { filled = filled, people = kindsNow(), know = if filled then den.know else know, angry = den.anger ~= nil, lesson = den.lesson ~= nil }
end

-- They know enough for one more at once.
function KoboldHome.learn()
	if filled then den.know = CFG.Know.Need else know = CFG.Know.Need end
end

-- As on the first day.
function KoboldHome.reset()
	putAway()
	kinds, know, leftAt = table.clone(CFG.People), 0, os.clock()
	if here() then fill() end
end

-- None are left, and the piece that was left behind gets up the next time somebody comes.
function KoboldHome.empty()
	putAway()
	kinds, know, emptyAt = {}, 0, os.clock() - CFG.Know.Empty * 60
end

local function admin(action: string, player: Player?): { ok: boolean, msg: string }
	if action == "go" then
		local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then return { ok = false, msg = "You have no character." } end
		local at = den.origin:PointToWorldSpace(den.way:at(8, 0)) + Vector3.new(0, 4, 0)
		root.CFrame = CFrame.lookAt(at, at + den.origin:VectorToWorldSpace(den.way:turn(8)))
		return { ok = true, msg = "The Old Workings of the Coal Cave. They are further in." }
	elseif action == "learn" then
		KoboldHome.learn()
		return { ok = true, msg = "They know enough for one more. Stand back from their heap and watch." }
	elseif action == "reset" then
		KoboldHome.reset()
		return { ok = true, msg = "Two pairs and a group of four live there, as on the first day." }
	elseif action == "empty" then
		KoboldHome.empty()
		return { ok = true, msg = "None are left. Leave the mine and come back: one young one will have got up." }
	end
	return { ok = false, msg = "Unknown request." }
end

function KoboldHome.start(world: any, hunter: any)
	World = world
	MIND.start(world, hunter)
	SMALL.bodies()
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("CraftReady") do ReplicatedStorage:GetAttributeChangedSignal("CraftReady"):Wait() end
		local found = script.Parent:FindFirstChild("MinePlace")
		local rec = found and (require(found) :: any).records[CFG.Mine]
		if not rec then return end -- this place has no Coal Cave
		den = { origin = rec.origin, way = DEN.way(CFG.Way), people = {}, seen = {}, strikers = {}, bands = {}, does = {}, know = 0, lookedAt = 0, born = born, left = left, pass = passAll }
		leftAt = os.clock()
		local hook = Instance.new("BindableFunction")
		hook.Name = "KoboldHome"
		hook.OnInvoke = admin
		hook.Parent = ServerStorage
		Players.PlayerAdded:Connect(follow)
		Players.PlayerRemoving:Connect(function() task.defer(count) end)
		for _, player in Players:GetPlayers() do follow(player) end
	end)
end

return KoboldHome
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KoboldData', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the six kobolds' rows for CreatureData.Kinds, full grown and small, and the numbers of how they look.
-- Dependencies: none.
-- Public: Kinds[kind], Order, Who[kind] = the kobold's name in KoboldRig, KoboldClips and KoboldReach, Glow; Small, and a row <kind>Small for each: the same one, smaller (size).
--
-- Every attack is one clip: about a second of warning, one stroke, then a weakness of its own (the claw sticks in the ground, the hammer is too heavy to
-- lift at once ...). A kobold may do nothing else until that is over: KoboldReach, free.
local KoboldData = {}

local function body(radius: number, above: number): { radius: number, below: number, above: number, back: number }
	return { radius = radius, below = 1.4, above = above, back = 0 }
end

local ROOT, FLOAT = Vector3.new(2, 1.8, 2.6), 0.7

KoboldData.Kinds = {
	KoboldClaw = {
		name = "Clawdragger", desc = "A kobold with one claw far too big for it. When it hooks down, the point sticks in the ground: that is your moment.",
		mind = "Hunter", body = "KoboldClaw",
		health = 110, speed = 10.5, stroll = 2.8, notice = 34, giveUp = 80,
		root = ROOT, float = FLOAT, turn = 5, wide = 6, remains = 4, hit = body(1.5, 2.4),
		attacks = { Strike = { kind = "heavy", wound = "claw", damage = 16, poise = 32, knockback = 10, reach = { 0, 4.8 }, rest = { 1, 2 } } },
		own = { Alert = 0.9, Engage = 8, Rouse = 0.5, Dash = { 4, 12 }, Pause = { 2, 7 }, Roam = 26 },
	},
	KoboldHorn = {
		name = "Hornbearer", desc = "It holds up its own horn with one hand. It rams, and the weight then swings it round with its back to you.",
		mind = "Hunter", body = "KoboldHorn",
		health = 130, speed = 9.5, stroll = 2.56, notice = 32, giveUp = 80,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.6, 2.2),
		attacks = { Strike = { kind = "heavy", wound = "pierce", damage = 14, poise = 40, knockback = 22, reach = { 0, 4.9 }, rest = { 1.2, 2.4 } } },
		own = { Alert = 1.1, Engage = 8, Rouse = 0.6, Dash = { 4, 10 }, Pause = { 3, 8 }, Roam = 24 },
	},
	KoboldScale = {
		name = "Shieldhider", desc = "It peeps over a shield as big as itself. The hammer comes over the rim, and is too heavy to lift again at once.",
		mind = "Hunter", body = "KoboldScale",
		health = 170, speed = 8.5, stroll = 2.4, notice = 30, giveUp = 70,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.6, 2.2),
		attacks = { Strike = { kind = "heavy", damage = 15, poise = 38, knockback = 8, reach = { 0, 3.9 }, rest = { 1.4, 2.6 } } },
		own = { Alert = 1.2, Engage = 7, Rouse = 0.7, Dash = { 3, 9 }, Pause = { 3, 8 }, Roam = 20 },
	},
	KoboldTail = {
		name = "Lampbearer", desc = "It carries a lamp on the end of its tail and is very proud of it. One long stab, and then it totters.",
		mind = "Hunter", body = "KoboldTail",
		health = 85, speed = 12, stroll = 3.2, notice = 40, giveUp = 95,
		root = ROOT, float = FLOAT, turn = 6, wide = 6, remains = 4, hit = body(1.5, 2),
		attacks = { Strike = { kind = "light", wound = "pierce", damage = 11, poise = 18, reach = { 0, 4.7 }, rest = { 0.7, 1.6 } } },
		own = { Alert = 0.8, Engage = 8, Rouse = 0.4, Dash = { 5, 14 }, Pause = { 1.5, 6 }, Roam = 32 },
	},
	KoboldElder = {
		name = "Kobold Elder", desc = "The one who knows enough. It leans on its staff and nods off; the hook of the staff is wide awake.",
		mind = "Hunter", body = "KoboldElder",
		health = 120, speed = 8.2, stroll = 2, notice = 26, giveUp = 60,
		root = ROOT, float = FLOAT, turn = 4, wide = 6, remains = 4, hit = body(1.5, 2),
		attacks = { Strike = { kind = "light", damage = 13, poise = 26, reach = { 0, 4.6 }, rest = { 1, 2.2 } } },
		own = { Alert = 1.4, Engage = 7, Rouse = 0.8, Dash = { 3, 8 }, Pause = { 5, 12 }, Roam = 16 },
	},
	KoboldYoung = {
		name = "Young Kobold", desc = "New to all of it: its hands, its tail, you. It leaps with its mouth open and lands on its nose.",
		mind = "Hunter", body = "KoboldYoung",
		health = 40, speed = 8, stroll = 2.24, notice = 24, giveUp = 50,
		root = Vector3.new(1.5, 1.4, 1.8), float = 0.4, turn = 7, wide = 4, remains = 4, hit = { radius = 1.2, below = 1, above = 2.2, back = 0 },
		attacks = { Strike = { kind = "light", wound = "bite", damage = 6, poise = 10, reach = { 0, 4 }, rest = { 1, 2.4 } } },
		own = { Alert = 0.7, Engage = 6.5, Rouse = 0.3, Dash = { 3, 10 }, Pause = { 1, 5 }, Roam = 20 },
	},
} :: { [string]: any }

KoboldData.Order = { "KoboldClaw", "KoboldHorn", "KoboldScale", "KoboldTail", "KoboldElder", "KoboldYoung" }
KoboldData.Who = { KoboldClaw = "Claw", KoboldHorn = "Horn", KoboldScale = "Scale", KoboldTail = "Tail", KoboldElder = "Elder", KoboldYoung = "Young" }

-- what shines: where the piece it was broke off, and the lamp
KoboldData.Coal = Color3.fromRGB(34, 32, 34) -- what it strikes off the rock at home
KoboldData.Heavy = { Claw = { side = "R", tip = Vector3.new(1.09, 0.67, -3) } } -- the arm that outweighs the other, and the end of its claw
KoboldData.Glow = { Crack = Color3.fromRGB(236, 142, 60), Lamp = Color3.fromRGB(255, 178, 84) }

-- The small ones, for narrow places where people work: two thirds as large, quicker on their feet, weaker alone. They come in pairs and groups. PROPOSED numbers.
local SMALL = {
	Size = 0.65, Young = 0.72, Tiny = 0.58, -- times as large; Tiny: the youngest, a young one that only just fell off
	TinyTint = Color3.fromRGB(190, 214, 188), -- and paler, greener
	Health = 0.55, Damage = 0.6, Poise = 0.6, Knockback = 0.5, Speed = 0.9,
	Top = 3.1, -- a blade swung over the ground at hip height still finds them: studs from the ground to where a blow can meet them
	MidFrom = 22, FarFrom = 52, -- studs from which on they wear the lighter meshes
}
KoboldData.Small = SMALL

local function smaller(kind: string, k: number, called: string): any
	local row = table.clone(KoboldData.Kinds[kind])
	local function rounded(n: number): number return math.floor(n + 0.5) end
	row.size, row.template, row.body, row.name = k, row.body, row.body .. "Small", called
	row.health = rounded(row.health * SMALL.Health)
	row.speed, row.stroll = row.speed * SMALL.Speed, row.stroll * SMALL.Speed
	row.root, row.float, row.wide = row.root * k, row.float * k, row.wide * k
	local middle = row.float + row.root.Y / 2
	row.hit = { radius = row.hit.radius * k, below = middle - 0.1, above = math.max(row.hit.above * k, SMALL.Top - middle), back = 0 }
	local strike = table.clone(row.attacks.Strike)
	strike.damage, strike.poise = rounded(strike.damage * SMALL.Damage), rounded(strike.poise * SMALL.Poise)
	strike.knockback = strike.knockback and rounded(strike.knockback * SMALL.Knockback)
	strike.reach = { 0, strike.reach[2] * k }
	row.attacks = { Strike = strike }
	row.own = table.clone(row.own)
	row.own.Engage *= k
	return row
end

for _, kind in table.clone(KoboldData.Order) do
	KoboldData.Kinds[kind].tribe = "Kobold" -- they do not wound one another
	local small = kind .. "Small"
	KoboldData.Kinds[small] = if kind == "KoboldYoung" then smaller(kind, SMALL.Young, "Tiny Kobold") else smaller(kind, SMALL.Size, "Little " .. KoboldData.Kinds[kind].name)
	KoboldData.Who[small] = KoboldData.Who[kind]
	table.insert(KoboldData.Order, small)
end
local tiny = smaller("KoboldYoung", SMALL.Tiny, "Kobold Hatchling")
tiny.body, tiny.tint = "KoboldYoungTiny", SMALL.TinyTint
KoboldData.Kinds.KoboldYoungTiny, KoboldData.Who.KoboldYoungTiny = tiny, KoboldData.Who.KoboldYoung
table.insert(KoboldData.Order, "KoboldYoungTiny")

return KoboldData
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KoboldLiving', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what keeps a kobold alive on top of its clips: its head snaps round like a lizard's and neck and chest come after, its tail trails behind every turn, it leans into a start and rocks back at a stop, its weight goes from foot to foot, it turns on the spot in small steps, its arms swing by their own weight (a heavy claw drags, and pulls it a step on when it stops), a free hand opens and grips, it pants after running.
-- Dependencies: none (maths only). Seen by this client alone.
-- Public: new(bones, seed, heavy?) -> Living (bones: its rig; heavy: { side, tip }, the arm that outweighs the other and the end of its claw); step(living, dt, sense) (sense: yaw, nod to whom it looks at, or nil; pace, studs a second; turn, radians a second; still: it stands; free: no clip has the word); draw(living, pose).
local KoboldLiving = {}

type Bones = { [string]: { parent: string?, pivot: Vector3 } }
export type Sense = { yaw: number?, nod: number?, pace: number, turn: number, still: boolean, free: boolean }
type Spring = { x: number, v: number }
type Foot = { side: string, rest: Vector3, x: number, z: number, yaw: number, to: { x: number, z: number, yaw: number }, from: { x: number, z: number, yaw: number }, u: number, aimX: number, aimZ: number }
type Arm = { side: string, way: number, heavy: number, swing: Spring, out: Spring, lag: Spring, fore: Spring }
export type Living = {
	bones: Bones, seed: number, t: number, throws: number, tail: { string }, free: number, still: number, was: number, effort: number, breath: number,
	look: { { yaw: number, nod: number, roll: number } }, to: { yaw: number, nod: number, roll: number }, lookAt: number, seen: boolean, had: number, hadNod: number,
	lean: Spring, bank: Spring, side: Spring, sideTo: number, sideAt: number, tails: { Spring }, lifts: { Spring }, flick: number, flickAt: number, flickWay: number,
	feet: { Foot }, arms: { Arm }, heavy: { side: string, tip: Vector3 }?, drag: Spring, moving: number, hang: { CFrame }?, top: number, pulled: number, stepAt: number, hipX: Spring, hipZ: Spring, hipYaw: Spring, grip: number, gripTo: number, gripAt: number,
}

local CFG = {
	Most = 0.95, Nod = 0.4, -- radians it turns its head at most
	Snap = { Off = 0.13, Every = { 0.35, 1.5 } }, -- it looks anew when whom it watches has gone so far off (radians), or after so many seconds
	Chain = { { "Head", 0.46, 0.05 }, { "Neck2", 0.24, 0.11 }, { "Neck1", 0.18, 0.18 }, { "Chest", 0.12, 0.32 } }, -- each one's share of the look, and seconds it takes: the head first
	Tilt = 0.24, -- radians it cocks its head
	About = { Yaw = 0.3, Nod = 0.12, Every = { 1.1, 4.2 } }, -- nobody there: it looks about, over what the clip does
	Lean = { Pull = 8.5, Damp = 0.42, Most = 0.22, Gain = 0.016 }, -- forward at a start, back at a stop, and it rocks
	Bank = { Pull = 9, Damp = 0.55, Gain = 0.02, Most = 0.13, Turn = 0.045 }, -- into a turn, by how fast it goes, and a little on the spot
	Side = { Studs = 0.13, Pull = 7, Damp = 0.75, Every = { 0.9, 3.4 } }, -- its weight goes over
	Steps = { Far = 0.2, Yaw = 0.3, Time = 0.15, High = 0.17, Lead = 0.1 }, -- standing: studs and radians a foot may be off before it is set down anew; seconds and studs of that step; how far ahead of the turn it goes
	Pull = { Heavy = 0.42, Light = 0.16, From = 5, Back = { 1.1, 1.9 } }, -- studs it is drawn on when it stops from such a speed; seconds until it is back
	Arms = { -- by the weight of the arm, light and heavy: how fast and how tamely it swings, how far it stays behind at a start (radians for a stud a second each second), goes out and trails in a turn, hangs back while it runs
		Pull = { 9, 4.6 }, Damp = { 0.5, 0.24 }, Start = { 0.008, 0.0095 }, Out = { 0.05, 0.13 }, Lag = { 0.05, 0.15 }, Hang = { 0.006, 0 }, Most = { 0.35, 0.85 },
		Drag = { Upper = Vector3.new(0.5, -0.5, 0.7).Unit, Claw = Vector3.new(0.2, -0.52, 0.83).Unit, Pull = 6.5, Damp = 0.42, From = 1.5, Over = 4, Hop = 0.07 }, -- on the move its heavy claw trails: which way it points then (out, up, back); how fast it gets there and swings past; from which speed on, and over how many studs a second; radians it hops over the ground
		Balance = 0.55, Body = 0.16, -- the other arm goes out against the heavy one; the chest goes with it
	},
	Grip = { Every = { 0.5, 2.6 }, Open = 0.55, Time = 0.06 }, -- its free hand
	Tail = { Gain = 0.095, Pull = { 9.5, 3.7 }, Damp = 0.38, Most = 0.34, Up = 0.05 }, -- how far a turn leaves each joint behind; root and tip
	Flick = { Long = 0.34, Most = 0.5, Every = { 2.2, 7.5 } }, -- the tip flicks
	Breath = { Long = 1.9, Short = 0.55, Deep = 0.028, Pant = 0.06 },
	Free = 9, -- how fast a clip that has the word pushes it aside
}

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

local function dice(life: Living): number
	life.throws += 1
	return hash(life.seed + life.throws * 1.618)
end

local function between(life: Living, range: { number }): number
	return range[1] + (range[2] - range[1]) * dice(life)
end

local function go(s: Spring, to: number, pull: number, damp: number, h: number)
	s.v += h * (pull * pull * (to - s.x) - 2 * damp * pull * s.v)
	s.x += h * s.v
end

local function rest(): Spring
	return { x = 0, v = 0 }
end

function KoboldLiving.new(bones: Bones, seed: number, heavy: { side: string, tip: Vector3 }?): Living
	local feet, arms = {}, {}
	for i, side in { "L", "R" } do
		local at = (bones["Toe" .. side] or bones["Foot" .. side]).pivot
		feet[i] = { side = side, rest = at, x = 0, z = 0, yaw = 0, to = { x = 0, z = 0, yaw = 0 }, from = { x = 0, z = 0, yaw = 0 }, u = 1, aimX = 0, aimZ = 0 }
		arms[i] = { side = side, way = if side == "L" then -1 else 1, heavy = if heavy and side == heavy.side then 1 else 0, swing = rest(), out = rest(), lag = rest(), fore = rest() }
	end
	local tail, tails, lifts, look = {}, {}, {}, {}
	while bones["T" .. #tail + 1] do
		table.insert(tail, "T" .. #tail + 1)
		table.insert(tails, rest())
		table.insert(lifts, rest())
	end
	for i = 1, #CFG.Chain do look[i] = { yaw = 0, nod = 0, roll = 0 } end
	return {
		bones = bones, seed = seed % 997 * 3.17, t = 0, throws = 0, tail = tail, free = 1, still = 0, was = 0, effort = 0, breath = hash(seed),
		look = look, to = { yaw = 0, nod = 0, roll = 0 }, lookAt = 0, seen = false, had = 0, hadNod = 0,
		lean = rest(), bank = rest(), side = rest(), sideTo = 0, sideAt = 0, tails = tails, lifts = lifts, flick = 9, flickAt = 2 * hash(seed + 3), flickWay = 1,
		feet = feet, arms = arms, heavy = heavy, drag = rest(), moving = 0, hang = nil, top = 0, pulled = -1, stepAt = 0, hipX = rest(), hipZ = rest(), hipYaw = rest(), grip = 0, gripTo = 0, gripAt = hash(seed + 7),
	}
end

local function look(life: Living, sense: Sense, h: number)
	local yaw, nod = sense.yaw, sense.nod or 0
	local seen = yaw ~= nil
	local S = CFG.Snap
	local off = if yaw then math.max(math.abs(yaw - life.had), math.abs(nod - life.hadNod)) else 0
	if seen ~= life.seen or life.t >= life.lookAt or off > S.Off then
		if yaw then
			life.had, life.hadNod = yaw, nod
			life.to = { yaw = math.clamp(yaw, -CFG.Most, CFG.Most), nod = math.clamp(nod, -CFG.Nod, CFG.Nod), roll = if dice(life) < 0.35 then (dice(life) * 2 - 1) * CFG.Tilt else life.to.roll * 0.6 }
			life.lookAt = life.t + between(life, S.Every)
		else
			local A = CFG.About
			life.to = { yaw = (dice(life) * 2 - 1) * A.Yaw, nod = (dice(life) * 2 - 1) * A.Nod, roll = if dice(life) < 0.3 then (dice(life) * 2 - 1) * CFG.Tilt else 0 }
			life.lookAt = life.t + between(life, A.Every)
		end
		life.seen = seen
	end
	local to = life.to
	for i, joint in CFG.Chain do
		local at, pass = life.look[i], 1 - math.exp(-h / (joint[3] :: number))
		at.yaw += (to.yaw - at.yaw) * pass
		at.nod += (to.nod - at.nod) * pass
		at.roll += (to.roll - at.roll) * pass
	end
end

-- Standing, each foot keeps its spot while the body turns over it, and steps after it when it is too far off; stopping from a run, it is drawn on a step and comes back.
local function steps(life: Living, sense: Sense, h: number)
	local S, P = CFG.Steps, CFG.Pull
	local still = sense.still and sense.free
	local feet = life.feet
	life.top = if still then life.top else math.max(math.abs(sense.pace), life.top * math.exp(-2 * h))
	if still and life.top > P.From then -- it has just stopped
		life.top, life.pulled = 0, life.t + between(life, P.Back)
		local far = if life.heavy then P.Heavy else P.Light * (0.4 + dice(life))
		for _, foot in feet do foot.aimZ = -far * (if life.heavy and foot.side == life.heavy.side or not life.heavy and foot.side == "L" then 1 else 0.7) end
		life.stepAt = life.t + 0.1
	elseif life.pulled > 0 and life.t > life.pulled then
		life.pulled = -1
		for _, foot in feet do foot.aimZ = 0 end
	end
	local spin = -sense.turn * h
	local cos, sin = math.cos(spin), math.sin(spin)
	local busy, worst, most = false, nil :: Foot?, 1
	for _, foot in feet do
		if not still then
			local keep = math.exp(-14 * h)
			foot.x *= keep foot.z *= keep foot.yaw *= keep
			foot.u, foot.aimZ = 1, 0
			continue
		end
		local function carry(at: { x: number, z: number, yaw: number }) -- what stands on the ground goes by under a body that turns
			local x, z = foot.rest.X + at.x, foot.rest.Z + at.z
			at.x, at.z = x * cos + z * sin - foot.rest.X, z * cos - x * sin - foot.rest.Z
			at.yaw += spin
		end
		if foot.u < 1 then
			busy = true
			carry(foot.from)
			foot.u = math.min(1, foot.u + h / S.Time)
			local e = foot.u * foot.u * (3 - 2 * foot.u)
			local a, b = foot.from, foot.to
			foot.x, foot.z, foot.yaw = a.x + (b.x - a.x) * e, a.z + (b.z - a.z) * e, a.yaw + (b.yaw - a.yaw) * e
		else
			carry(foot :: any)
			local off = math.max(math.sqrt((foot.x - foot.aimX) ^ 2 + (foot.z - foot.aimZ) ^ 2) / S.Far, math.abs(foot.yaw) / S.Yaw)
			if off > most then worst, most = foot, off end
		end
	end
	if worst and not busy and life.t >= life.stepAt then
		local foot = worst :: Foot
		local lead = math.clamp(sense.turn * S.Lead, -0.3, 0.3) -- a little farther than it has to
		local x, z = foot.rest.X, foot.rest.Z
		foot.from = { x = foot.x, z = foot.z, yaw = foot.yaw }
		foot.to = { x = x * math.cos(lead) + z * math.sin(lead) - x + foot.aimX, z = z * math.cos(lead) - x * math.sin(lead) - z + foot.aimZ, yaw = lead }
		foot.u = 0
		life.stepAt = life.t + S.Time + 0.03 + 0.12 * dice(life) * math.max(0, 1 - math.abs(sense.turn)) -- never like a clock
	end
	local a, b = feet[1], feet[2]
	go(life.hipX, (a.x + b.x) / 2, 13, 0.7, h)
	go(life.hipZ, (a.z + b.z) / 2, 13, 0.6, h)
	go(life.hipYaw, (a.yaw + b.yaw) / 2 * 0.7, 14, 0.75, h)
end

-- Its arms hang on it and come after, the heavy one late and far.
local function arms(life: Living, sense: Sense, push: number, h: number)
	local A = CFG.Arms
	local other = 0
	for _, arm in life.arms do if arm.heavy > 0 then other = math.max(0, math.abs(arm.out.x) + 0.5 * math.abs(arm.swing.x)) end end
	for _, arm in life.arms do
		local function of(pair: { number }): number return pair[1] + (pair[2] - pair[1]) * arm.heavy end
		local pull, damp, most = of(A.Pull), of(A.Damp), of(A.Most)
		go(arm.swing, math.clamp(-push * of(A.Start) - math.max(0, sense.pace) * of(A.Hang), -most, most), pull, damp, h)
		go(arm.out, math.min(most, math.abs(sense.turn) * of(A.Out) + (1 - arm.heavy) * other * A.Balance), pull, damp, h)
		go(arm.lag, math.clamp(-sense.turn * of(A.Lag), -most, most), pull, damp, h)
		go(arm.fore, arm.swing.x, pull * 1.3, damp, h)
	end
	local D = A.Drag
	life.moving += ((if sense.still then 0 else 1) - life.moving) * (1 - math.exp(-25 * h))
	go(life.drag, math.clamp((sense.pace - D.From) / D.Over, 0, 1), D.Pull, D.Damp, h)
	local G = CFG.Grip
	if life.t >= life.gripAt then
		life.gripTo = if life.gripTo > 0.3 then 0.1 * dice(life) else 0.4 + 0.6 * dice(life)
		life.gripAt = life.t + between(life, G.Every) * (if dice(life) < 0.3 then 0.25 else 1)
	end
	life.grip += (math.max(life.gripTo, math.min(1, other * 1.4)) - life.grip) * (1 - math.exp(-h / G.Time))
end

local function tick(life: Living, sense: Sense, h: number)
	life.t += h
	life.free += ((if sense.free then 1 else 0) - life.free) * (1 - math.exp(-CFG.Free * h))
	life.still += ((if sense.still then 1 else 0) - life.still) * (1 - math.exp(-5 * h))
	look(life, sense, h)
	-- a start and a stop, and the turn
	local push = math.clamp((sense.pace - life.was) / h, -60, 60)
	life.was += (sense.pace - life.was) * (1 - math.exp(-14 * h))
	local L, B, S, T = CFG.Lean, CFG.Bank, CFG.Side, CFG.Tail
	go(life.lean, math.clamp(push * L.Gain, -L.Most, L.Most), L.Pull, L.Damp, h)
	go(life.bank, math.clamp(sense.turn * (sense.pace * B.Gain + B.Turn), -B.Most, B.Most), B.Pull, B.Damp, h)
	steps(life, sense, h)
	arms(life, sense, push, h)
	-- its weight goes over; while it goes, the clip does that
	if life.t >= life.sideAt then
		life.sideTo = (if life.sideTo > 0 then -1 else 1) * (0.25 + 0.75 * dice(life))
		life.sideAt = life.t + between(life, S.Every)
	end
	go(life.side, life.sideTo * life.still, S.Pull, S.Damp, h)
	-- the tail, each joint after the one before it
	local n = #life.tail
	local before = math.clamp(-sense.turn * T.Gain, -T.Most, T.Most)
	local up = math.clamp(push * 0.006, -1, 1) * T.Up
	for i = 1, n do
		local pull = T.Pull[1] + (T.Pull[2] - T.Pull[1]) * (i - 1) / math.max(1, n - 1)
		local bend, lift = life.tails[i], life.lifts[i]
		go(bend, before, pull, T.Damp, h)
		go(lift, up, pull, T.Damp, h)
		before, up = bend.x, lift.x
	end
	life.flick += h
	if life.t >= life.flickAt then
		life.flick, life.flickWay = 0, if dice(life) < 0.5 then -1 else 1
		life.flickAt = life.t + (if dice(life) < 0.25 then 0.4 else between(life, CFG.Flick.Every)) -- now and then twice
	end
	-- out of breath after running
	local hard = math.clamp(math.abs(sense.pace) / 8, 0, 1)
	life.effort += (hard - life.effort) * (1 - math.exp(-h / (if hard > life.effort then 1.5 else 4)))
	local A = CFG.Breath
	life.breath = (life.breath + h / (A.Long + (A.Short - A.Long) * life.effort) * (0.85 + 0.3 * hash(math.floor(life.t * 0.4) + life.seed))) % 1
end

function KoboldLiving.step(life: Living, dt: number, sense: Sense)
	dt = math.min(dt, 0.1)
	local n = math.max(1, math.ceil(dt * 60 - 0.1))
	for _ = 1, n do tick(life, sense, dt / n) end
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

local function arc(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local long = axis.Magnitude
	return if long < 1e-6 then CFrame.identity else CFrame.fromAxisAngle(axis / long, math.atan2(long, a:Dot(b)))
end

-- The turns of thigh and shin that bring the ankle to its goal, the knee staying on its own side.
local function bend(a: Vector3, k: Vector3, w: Vector3, goal: Vector3): (CFrame, CFrame)
	local upper, lower = (k - a).Magnitude, (w - k).Magnitude
	local to = goal - a
	local far = math.clamp(to.Magnitude, math.abs(upper - lower) * 1.02 + 0.001, (upper + lower) * 0.998)
	local u = to.Unit
	local pole = (k - a) - u * (k - a):Dot(u)
	pole = if pole.Magnitude > 1e-3 then pole.Unit else Vector3.new(0, 0, -1)
	local along = (upper * upper + far * far - lower * lower) / (2 * far)
	local knee = a + u * along + pole * math.sqrt(math.max(upper * upper - along * along, 0))
	return arc(k - a, knee - a), arc(w - k, a + u * far - knee)
end

function KoboldLiving.draw(life: Living, pose: { [string]: CFrame })
	local w = life.free
	local bones = life.bones
	-- head, neck, chest
	for i, joint in CFG.Chain do
		local at, share = life.look[i], joint[2] :: number
		turn(pose, joint[1] :: string, at.nod * share * w, at.yaw * share * w, if i == 1 then at.roll * w else 0)
	end
	local air = math.sin(2 * math.pi * life.breath) * (CFG.Breath.Deep + (CFG.Breath.Pant - CFG.Breath.Deep) * life.effort)
	turn(pose, "Chest", air * w, 0, 0)
	turn(pose, "Neck1", -air * 0.8 * w, 0, 0)
	-- the body over its feet: what the hips do, the legs take back, so that no foot moves but by a step
	local hips = pose.Hips
	if hips then
		local at = bones.Hips.pivot
		local before = CFrame.new(at) * hips
		local lean, bank = -life.lean.x * w, -life.bank.x * w
		local side = life.side.x * CFG.Side.Studs * life.still * w
		local own = CFrame.Angles(0, life.hipYaw.x * w, 0) * CFrame.Angles(lean * 0.6, 0, -bank * 0.6 - side * 0.35)
		pose.Hips = own * hips.Rotation + hips.Position + Vector3.new(side + life.hipX.x * w, 0, life.hipZ.x * w)
		local after = CFrame.new(at) * (pose.Hips :: CFrame)
		for _, foot in life.feet do
			local one, two, three = "Thigh" .. foot.side, "Shin" .. foot.side, "Foot" .. foot.side
			local thigh, shin, last = pose[one], pose[two], pose[three]
			if not (thigh and shin and last) then continue end
			local a, b, c = bones[one].pivot, bones[two].pivot, bones[three].pivot
			local stands = before * CFrame.new(a - at) * thigh * CFrame.new(b - a) * shin * CFrame.new(c - b) * last -- where the clip has it
			local about = CFrame.Angles(0, foot.yaw * w, 0)
			local round = Vector3.new(foot.rest.X, 0, foot.rest.Z)
			local goal = about * (stands.Position - round) + round + Vector3.new(foot.x, CFG.Steps.High * math.sin(math.pi * math.min(foot.u, 1)), foot.z) * w
			local A = after * CFrame.new(a - at) * thigh
			local K = A * CFrame.new(b - a) * shin
			local W = K * (c - b)
			local r1, r2 = bend(A.Position, K.Position, W, goal)
			local first, second = r1 * A.Rotation, r2 * K.Rotation
			pose[one] = after.Rotation:Inverse() * first + thigh.Position
			pose[two] = first:Inverse() * second + shin.Position
			pose[three] = second:Inverse() * about * stands.Rotation + last.Position
		end
		turn(pose, "Waist", lean * 0.25, 0, -bank * 0.25 + side * 0.25)
		turn(pose, "Chest", lean * 0.15, 0, -bank * 0.15 + side * 0.2)
		turn(pose, "Neck1", -lean * 0.5, 0, bank * 0.4)
	end
	local heavy = life.heavy
	if heavy and hips then -- its claw is drawn along over the ground, and swings past when it stops
		local D, side = CFG.Arms.Drag, heavy.side
		local one, two = "Arm" .. side, "Fore" .. side
		local out = Vector3.new(if side == "L" then -1 else 1, 1, 1)
		local arm, fore = bones[one].pivot, bones[two].pivot
		local chest = hips.Rotation * (pose.Waist or CFrame.identity).Rotation * (pose.Chest or CFrame.identity).Rotation
		chest = (pose.Hips :: CFrame).Rotation * hips.Rotation:Inverse() * chest
		local much = math.clamp(life.drag.x, -0.2, 1.05) * w
		if life.moving < 0.05 or not life.hang then life.hang = { pose[one].Rotation, pose[two].Rotation }
		else -- it drags from where it hung, whatever the clip does with it
			local hang = life.hang :: { CFrame }
			pose[one] = pose[one].Rotation:Lerp(hang[1], life.moving * w) + pose[one].Position
			pose[two] = pose[two].Rotation:Lerp(hang[2], life.moving * w) + pose[two].Position
		end
		if math.abs(much) > 0.002 then
			local hop = CFrame.Angles(-math.abs(math.sin(life.t * 11)) * D.Hop * much, 0, 0)
			local first = chest:Inverse() * arc(fore - arm, D.Upper * out)
			pose[one] = pose[one].Rotation:Lerp(first, much) + pose[one].Position
			local second = (chest * pose[one].Rotation):Inverse() * hop * arc(heavy.tip - fore, D.Claw * out)
			pose[two] = pose[two].Rotation:Lerp(second, much) + pose[two].Position
		end
	end
	-- its arms
	for _, arm in life.arms do
		local m = w * (1 - 0.35 * (1 - arm.heavy) * (if bones["Fing" .. arm.side] then 0 else 1)) -- who holds something swings less
		local swing = if arm.heavy > 0 and arm.swing.x < 0 then arm.swing.x * (1 - math.clamp(life.drag.x, 0, 1)) else arm.swing.x -- what drags already hangs back
		turn(pose, "Arm" .. arm.side, swing * m, arm.lag.x * m, arm.way * math.max(0, arm.out.x) * m)
		turn(pose, "Fore" .. arm.side, (if swing == arm.swing.x then arm.fore.x else 0) * 0.5 * m, arm.lag.x * 0.4 * m, 0)
		if arm.heavy > 0 then turn(pose, "Chest", 0, (arm.lag.x * 0.6 - arm.way * arm.swing.x * 0.8) * CFG.Arms.Body * w, -arm.way * arm.out.x * CFG.Arms.Body * w) end
		if pose["Fing" .. arm.side] then
			turn(pose, "Hand" .. arm.side, (life.grip - 0.4) * 0.3 * w, 0, 0)
			turn(pose, "Fing" .. arm.side, life.grip * CFG.Grip.Open * w, 0, 0)
		end
	end
	-- the tail lives on under every clip
	local n = #life.tail
	local F = CFG.Flick
	for i, name in life.tail do
		local u = (life.flick - i / n * 0.16) / F.Long
		local flick = if u > 0 and u < 1 then math.sin(2 * math.pi * u) * (1 - u) * F.Most * (i / n) ^ 2 * life.flickWay * w else 0
		turn(pose, name, life.lifts[i].x, life.tails[i].x * (0.5 + 0.5 * w) + flick, 0)
	end
end

return KoboldLiving
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KoboldTasks', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the kobolds do with themselves at home: dig at the rock, hold a lamp over it, scratch a sign, copy the Elder, nod off, steal a sack, roll a lump of coal, sort what they carried off. All of it follows from the time, so every player sees the same and those who do a thing together keep time.
-- Dependencies: none (maths only). The modes are set by KoboldMind (KoboldDen.Bands), drawn by KoboldPoses.
-- Public: Holds[mode]: what they have in their hands (Thing: a part of workspace.KoboldCorner); held(mode, rest, high, now, w) -> where it is, its pull, how much hands hold it (by which end);
--   Moves[mode]; move(mode, pose, now, w, who); minds(mode, now) -> how much it looks at what it holds; nod(mode) -> where it looks, down (radians); hits(before, now) -> true when the claw strikes the rock or breaks free of it between two moments;
--   stretch(mode, now, w) -> how much longer and thinner what they pull at becomes; heed(mode, now, late) -> how much it listens, and where to (radians). They work like lizards: on, a stop, the head snaps round to something, and on.
local KoboldTasks = {}

export type Who = { heavy: string?, tail: { string }, lamp: boolean, shut: { [string]: CFrame }, seed: number, heed: number }

-- Thing: which part; where the two hands take hold of it (studs, in its own frame: -z along the way); Ease: how fast they have it.
KoboldTasks.Holds = {
	tug = { Thing = "KoboldSack", Grip = 0.93, Wide = 0.13, Lift = 0.72, Lean = 0.42, Pull = 0.17, Ease = 3, Long = 0.36, Thin = 0.24 },
	sneak = { Thing = "KoboldSack", Grip = 0.93, Wide = 0.13, Lift = 0.05, Lean = -0.1, Pull = 0.6, Ease = 2 }, -- while the other one sleeps
	show = { Thing = "KoboldFind", Grip = 0, Wide = 0.14, Lift = 0, Lean = -0.06, Pull = 0, Ease = 2.5 },
	roll = { Thing = "KoboldLump", Grip = 0.1, Wide = 0.2, Lift = 0, Lean = -0.42, Pull = 0, Ease = 3 },
	sort = { Thing = "KoboldStone", Grip = 0, Wide = 0.16, Lift = 0, Lean = -0.3, Pull = 0, Ease = 2.5 },
} :: { [string]: any }

local CFG = {
	Dig = { Every = 3.1, Up = 1.2, Down = 0.42, Lean = 0.2, Strikes = 0.4, Free = 0.66 }, -- seconds from blow to blow; radians the arm goes up, and down; the back with it; when in that time the claw goes in, and when it comes out again
	Heed = { Every = 7.3, Often = 0.6, Long = { 0.5, 1.5 }, Far = { 0.5, 1 }, Late = 0.3 }, -- seconds in which something makes them listen once at most, how often, how long, how far round the head goes; how much later the second of a pair looks up
	Tail = { Up = 1, Open = 2 }, -- radians the tail comes up at its root, and opens again towards the lamp, so that it hangs out over the dig
	Write = { Up = 0.95, Wide = 0.3, Fast = 7.5 },
	Copy = { Up = 1.25, Late = 0.7 },
	Nap = 9.5, -- seconds from one start out of its sleep to the next
	Roll = { There = 1.05, Wait = { 1.5, 0.8 }, Size = 0.42 }, -- seconds the lump is on its way; how long each of them keeps it; its radius in studs
	Sort = 7.5,
}

local function soft(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function hash(x: number): number
	local v = math.sin(x * 127.1 + 311.7) * 43758.5453
	return v - math.floor(v)
end

-- Beats that are never quite even: which beat it is, and how far into it (0 to 1).
local function beat(now: number, every: number): (number, number)
	local t = now / every
	t += 0.09 * math.sin(t * 2.17) + 0.06 * math.sin(t * 0.73 + 1)
	local i = math.floor(t)
	return i, t - i
end

-- Who works together hears the same thing.
local COMPANY = { dig = 1, light = 1, tug = 2, show = 4, copy = 4, write = 5, sort = 6, roll = 7 }

local function sound(mode: string, now: number): (number?, number, number, number, number) -- how far into this stretch, when it comes, how long they listen, the stretch's beginning, its number
	local of, H = COMPANY[mode], CFG.Heed
	if not of then return nil, 0, 0, 0, 0 end
	local t = now + of * 3.1
	local i = math.floor(t / H.Every)
	if hash(i * 7 + of) > H.Often then return nil, 0, 0, 0, 0 end
	return t - i * H.Every, 1 + 3 * hash(i * 3 + of), H.Long[1] + (H.Long[2] - H.Long[1]) * hash(i + of * 5), i * H.Every - of * 3.1, i * 11 + of
end

-- The time their work has come to: it stands still while they listen, and they make up for it afterwards.
local function work(mode: string, now: number): number
	local u, at, long, from = sound(mode, now)
	if not u or u <= at then return now end
	local every = CFG.Heed.Every
	return from + at + (if u < at + long then 0 else (u - at - long) * (every - at) / (every - at - long))
end

function KoboldTasks.heed(mode: string, now: number, second: boolean): (number, number)
	local u, at, long, _, i = sound(mode, now % 7200)
	if not u then return 0, 0 end
	u -= if second then CFG.Heed.Late else 0
	local F = CFG.Heed.Far
	return if u > at and u < at + long then 1 else 0, (if hash(i + 2) < 0.5 then -1 else 1) * (F[1] + (F[2] - F[1]) * hash(i + 5))
end

-- How deep the sleeper is under: sinks by stages, then starts up and looks about.
local function nap(now: number): number
	local _, u = beat(now, CFG.Nap)
	if u > 0.93 then return 1 - soft((u - 0.93) / 0.02) end
	return soft((u - 0.12) / 0.16) * 0.55 + soft((u - 0.38) / 0.1) * 0.45
end

-- Where the thing is at a moment. rest: where it lies; high: where it is held up, or its other end; w: from 0, lying there, to 1, in their hands.
-- The second number: how it pulls at their backs. The last two: how much they have hold of it at either end (the one it lies by, the other).
function KoboldTasks.held(mode: string, rest: CFrame, high: CFrame?, now: number, w: number): (CFrame, number, number, number)
	now = work(mode, now % 7200)
	local hold = KoboldTasks.Holds[mode]
	if mode == "roll" and high then
		local R = CFG.Roll
		local u = now % (2 * R.There + R.Wait[1] + R.Wait[2])
		local there, near, far = 0, 0, 0
		if u < R.There then there = 1 - (1 - u / R.There) ^ 2 near = 1 - u / 0.3 far = (u - R.There + 0.25) / 0.25
		elseif u < R.There + R.Wait[1] then there, far = 1, 1
		elseif u < 2 * R.There + R.Wait[1] then
			local v = (u - R.There - R.Wait[1]) / R.There
			there = (1 - v) ^ 2
			far, near = 1 - v * R.There / 0.3, (v - 1) * R.There / 0.25 + 1
		else near = 1 end
		local way = (high.Position - rest.Position).Magnitude
		local a, b = soft(near), soft(far)
		-- the one who has it gives it a turn or two before it lets go
		local play = 0.08 * math.sin(now * 5) * (a * (1 - there) + b * there)
		local at = rest.Rotation + rest.Position:Lerp(high.Position, there * w)
		return at * CFrame.new(0, 0, play * w) * CFrame.Angles(-(there * way - play) / R.Size * w, 0, 0), 0, a, b
	end
	local pull, turn, tip, sway, has = 0, 0, 0, 0, 1
	if mode == "tug" then
		local to = math.sin(now * 2.3 + 1.7 * math.sin(now * 0.61))
		pull = hold.Pull * (to * math.abs(to) + 0.35 * math.sin(now * 0.43)) -- it gives, and holds, and gives
		sway = 0.05 * math.sin(now * 9.1) * math.abs(to)
	elseif mode == "sneak" then -- by inches; when the sleeper starts, it has never touched the sack
		local _, u = beat(now, CFG.Nap)
		has = soft((u - 0.42) / 0.06) * (1 - soft((u - 0.925) / 0.015))
		local inch = math.clamp((u - 0.5) / 0.42, 0, 1) * 4
		pull = hold.Pull * (math.floor(inch) + soft((inch % 1) * 3)) / 4.0 * has
		sway = 0.03 * math.sin(now * 13) * has
	elseif mode == "sort" then -- out of the heap, up to its eye, round and round, and back
		local _, u = beat(now, CFG.Sort)
		w *= soft((u - 0.05) / 0.12) * (1 - soft((u - 0.78) / 0.12))
		turn, tip = 5 * soft((u - 0.2) / 0.5), 0.6 * math.sin(now * 2.2)
		has = 1
	else
		turn = 0.9 * math.sin(now * 0.7 + math.sin(now * 0.31) * 2)
		sway = 0.1 * math.max(0, math.sin(now * 0.9 + 2 * math.sin(now * 0.23)))
	end
	local from = if high then rest:Lerp(high, w) else rest
	return from * CFrame.new(0, (hold.Lift + sway) * w, -pull * w) * CFrame.Angles(tip * w, turn * w, sway * w), pull, has, has
end

function KoboldTasks.stretch(mode: string, now: number, w: number): (number, number)
	local hold = KoboldTasks.Holds[mode]
	if not hold.Long then return 1, 1 end
	local to = math.abs(math.sin(work(mode, now % 7200) * 2.3))
	return 1 + (hold.Long + 0.05 * to) * w, 1 - hold.Thin * w
end

local function turn(pose: { [string]: CFrame }, name: string, x: number, y: number, z: number)
	local cf = pose[name]
	if cf then pose[name] = CFrame.Angles(x, y, z) * cf.Rotation + cf.Position end
end

local function bow(pose: { [string]: CFrame }, by: number) -- forward, without moving its hips: its feet stay where they are
	turn(pose, "Waist", -by * 0.5, 0, 0)
	turn(pose, "Chest", -by * 0.5, 0, 0)
	turn(pose, "Neck1", by * 0.6, 0, 0)
end

-- Up it goes, hangs there, comes down hard, and sticks: it braces itself and jerks at it until the claw breaks out with a piece of the seam.
local function blow(now: number): (number, number, number)
	local D = CFG.Dig
	local i, u = beat(now, D.Every)
	if hash(i) < 0.15 then return 0, 0, 0 end -- now and then it only looks
	local up = soft(u / 0.27)
	local down = soft((u - D.Strikes + 0.05) / 0.05)
	local free = soft((u - D.Free) / 0.05)
	local rest = soft((u - 0.78) / 0.2)
	local arm = D.Up * up * (1 - down) + D.Down * down * (1 - free) + 0.8 * free
	local jerk = down * (1 - free) * (0.4 + 0.6 * math.max(0, math.sin((u - D.Strikes) * 62)))
	return arm * (1 - rest), down * (1 - free), jerk
end

local Moves: { [string]: (pose: { [string]: CFrame }, now: number, w: number, who: Who) -> () } = {}
KoboldTasks.Moves = Moves

function Moves.dig(pose, now, w, who)
	local arm, down, jerk = blow(now)
	local side = who.heavy or "R"
	local way = if side == "R" then 1 else -1
	turn(pose, "Arm" .. side, (arm + 0.25) * w, 0, way * 0.1 * w)
	turn(pose, "Fore" .. side, (arm * 0.45 + 0.1 - 0.16 * jerk) * w, 0, 0)
	bow(pose, CFG.Dig.Lean * (down - 0.5 * math.max(0, arm) + 0.5 - 1.7 * jerk) * w)
	turn(pose, "Chest", 0, way * (arm * 0.22) * w, 0)
	-- the free hand leans on the rock
	local other = if side == "R" then "L" else "R"
	turn(pose, "Arm" .. other, 0.75 * w, 0, -way * 0.15 * w)
	turn(pose, "Fore" .. other, 0.3 * w, 0, 0)
end

-- The tail comes up over its back with the lamp on it; who has none leans in and looks.
function Moves.light(pose, now, w, who)
	local n = #who.tail
	if who.lamp then
		local sum = 0
		for i, name in who.tail do
			local by = -CFG.Tail.Up * math.max(0, 1 - 2 * (i - 1) / n) * 4 / (n + 2) + CFG.Tail.Open * math.max(0, 2 * i / n - 1) * 4 / (n + 2)
			by += 0.02 * math.sin(now * 0.9 - i * 0.4)
			sum += by
			turn(pose, name, by * w, 0.05 * math.sin(now * 0.6 - i * 0.5) * w, 0)
		end
		turn(pose, "Lamp", -sum * w, 0, 0.12 * math.sin(now * 1.9) * w) -- it hangs straight down all the same
	end
	local lean = 0.16 + 0.1 * math.sin(now * 0.47 + 2 * math.sin(now * 0.19))
	bow(pose, lean * w)
	turn(pose, "Chest", 0, 0, 0.08 * math.sin(now * 0.53) * w)
end

-- Short strokes, a step back of the head to see how it looks, more strokes.
function Moves.write(pose, now, w, who)
	local i, u = beat(now, 3.1)
	local on = soft(u / 0.12) * (1 - soft((u - 0.62) / 0.12))
	local W = CFG.Write
	local stroke = math.sin(now * W.Fast + math.sin(now * 2.7)) * on
	turn(pose, "ArmR", (W.Up * (0.45 + 0.55 * on) + 0.12 * stroke) * w, (hash(i) - 0.5) * W.Wide * on * w + 0.1 * stroke * w, 0)
	turn(pose, "ForeR", (0.2 * on + 0.16 * stroke) * w, 0, 0)
	bow(pose, (0.14 * on - 0.1) * w)
	turn(pose, "Head", 0, 0, (1 - on) * 0.3 * (if hash(i + 3) < 0.5 then -1 else 1) * w)
end

-- The Elder holds its head up for once: it is being looked at.
function Moves.tug(pose, now, w) -- heads back and aside: nobody wants the other one's horn in its face
	local pull = math.abs(math.sin(now * 2.3))
	turn(pose, "Neck1", (0.2 + 0.1 * pull) * w, -0.1 * w, 0)
	turn(pose, "Head", 0.16 * w, -0.06 * w, 0.12 * w)
end

function Moves.show(pose, now, w, who)
	local _, u = beat(now, 5.3)
	for _, name in { "Neck1", "Neck2", "Head" } do
		local cf = pose[name]
		if cf then pose[name] = cf:Lerp(CFrame.new(cf.Position), 0.75 * w * (1 - who.heed)) end
	end
	turn(pose, "Head", 0.07 * math.sin(now * 1.3 + math.sin(now * 0.6)) * w, 0, 0.16 * (soft(u / 0.1) - soft((u - 0.5) / 0.1)) * w)
end

-- As the Elder does, a little late and far too much of it.
function Moves.copy(pose, now, w, who)
	local late = now - CFG.Copy.Late * (1 + who.seed % 3 * 0.6)
	local i, u = beat(late, 4.3 + who.seed % 3 * 0.4)
	local up = soft(u / 0.1) * (1 - soft((u - 0.55) / 0.1)) * (0.6 + 0.4 * hash(i))
	local wave = 0.14 * math.sin(now * 8.3) * up
	for side, way in { L = -1, R = 1 } do
		turn(pose, "Arm" .. side, (CFG.Copy.Up * up + wave * way) * w, 0, way * 0.22 * up * w)
		turn(pose, "Fore" .. side, 0.5 * up * w, 0, 0)
	end
	bow(pose, -0.2 * up * w)
	turn(pose, "Chest", 0, 0.25 * math.sin(late * 0.7 + math.sin(late * 0.31) * 2) * up * w, 0)
end

-- It has sunk back where it stands, snout in the air, its horn against the wall, its mouth open.
function Moves.doze(pose, now, w, who)
	local deep = nap(now)
	local air = math.sin(now * 2 * math.pi / 3.4)
	bow(pose, (-0.34 * deep + 0.03 * air) * w)
	turn(pose, "Chest", 0, 0.12 * deep * w, 0.08 * deep * w)
	turn(pose, "ArmL", -0.5 * deep * w, 0, 0)
	turn(pose, "ArmR", -0.3 * deep * w, 0, 0)
	turn(pose, "Neck1", 0.34 * deep * w, 0.1 * deep * w, 0.1 * deep * w)
	turn(pose, "Neck2", 0.2 * deep * w, 0.14 * deep * w, 0.16 * deep * w)
	turn(pose, "Head", (0.06 * deep + 0.03 * air) * w, 0.2 * deep * w, 0.24 * deep * w)
	turn(pose, "Jaw", -(0.34 + 0.1 * air) * deep * w, 0, 0)
	local _, u = beat(now, CFG.Nap)
	if u > 0.93 or u < 0.1 then -- what was that?
		local v = if u > 0.93 then u - 0.93 else u + 0.07
		turn(pose, "Head", 0, 0.6 * math.sign(math.sin(v * 110)) * math.min(1, math.abs(math.sin(v * 110)) * 2) * (1 - soft((v - 0.12) / 0.05)) * w, 0)
	end
	for lid, shut in who.shut do
		local cf = pose[lid]
		if cf then pose[lid] = cf:Lerp(shut, soft(deep * 1.5) * w) end
	end
end

function KoboldTasks.move(mode: string, pose: { [string]: CFrame }, now: number, w: number, who: Who)
	local move = Moves[mode]
	if move and w > 0.001 then move(pose, work(mode, now % 7200), w, who) end
end

-- How much those who have something in their hands look at it (1), and at the others (0): a glance down, a long look up.
function KoboldTasks.minds(mode: string, now: number): number
	local i, u = beat(now % 7200, if mode == "show" then 3.7 else 2.6)
	if mode == "show" then return if hash(i) < 0.4 then 0.2 * soft(u / 0.06) * (1 - soft((u - 0.5) / 0.06)) else 0 end
	if mode == "sneak" then return if hash(i) < 0.55 then 0.15 else 0.8 end -- is it still asleep?
	if mode == "tug" then return 0.35 end
	return 1
end

-- What it looks at, for those who have nothing in their hands.
function KoboldTasks.nod(mode: string): number
	if mode == "dig" or mode == "light" then return -0.3 end
	return if mode == "write" or mode == "copy" then 0.12 else 0
end

function KoboldTasks.hits(before: number, now: number): boolean
	local D = CFG.Dig
	local i, a = beat(work("dig", before % 7200), D.Every)
	local j, b = beat(work("dig", now % 7200), D.Every)
	return i == j and hash(i) >= 0.15 and (a < D.Strikes and b >= D.Strikes or a < D.Free and b >= D.Free)
end

return KoboldTasks
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KoboldPoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a kobold looks at a moment on this client: stands, walks, runs as fast as it goes, looks at whom it hunts, strikes, is struck, falls; what it does at home (KoboldTasks); its glowing crack or lamp.
-- Dependencies: KoboldData, KoboldRig, KoboldClips, KoboldLiving, KoboldTasks, CreatureClips, ObjectPool, QualityService. CreaturePoses.Kobold<Name> are made here.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("KoboldData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KoboldRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("KoboldClips")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local LIVING = require(ReplicatedStorage:WaitForChild("KoboldLiving")) :: any
local TASKS = require(ReplicatedStorage:WaitForChild("KoboldTasks")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	Ease = { Idle = 0.28, Walk = 0.22, Run = 0.18, Strike = 0.12, Hit = 0.05, Die = 0.06 }, -- seconds into each clip
	Follow = 9, -- how fast its steps follow how fast it goes
	Away = 1.6, -- studs a second: faster than this, and it forgets the blow
	Go = 0.7, Stop = 0.4, -- studs a second from which on it walks, and under which it stands again
	Trot = 1.75, Slow = 1.45, -- times its walking pace from which on it runs, and under which it walks again
	Turning = 0.9, -- studs a second its feet go for every radian a second it turns on the spot, far off
	Lives = 130, -- studs up to which it moves more than its clips do (KoboldLiving)
	Shine = { Crack = 0.9, Lamp = 1 }, -- how clearly the light shows
	Out = { Crack = { 1.7, 2.6 } }, -- seconds into its death in which that light goes; a lamp goes on burning
	Chips = { [0] = 2, 4, 6, 9, Far = 70, Seconds = 0.8 }, -- what flies off the rock at a blow, per quality level; up to so many studs away
	Kick = { [0] = 1, 2, 2, 3, From = 3.5, Far = 45, Seconds = 0.7, Most = 12 }, -- puffs under a running foot, per quality level; from how many studs a second, how near; how long, how many at once
	Lamp = { Range = 11, Brightness = 1.1, Far = 70, From = 1 }, -- a small light, up to so many studs away, from this quality level on
}
local HOLDS, MOVES = TASKS.Holds, TASKS.Moves
local SIDES: { [string]: number } = { L = -1, R = 1 } -- which way its left and its right is
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" } -- the clip that belongs to a mode

local lamps = POOL.new(function(): Instance
	local at = Instance.new("Attachment")
	at.Name = "KoboldLamp"
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = CFG.Lamp.Range, CFG.Lamp.Brightness, DATA.Glow.Lamp, false
	light.Parent = at
	return at
end, 8)

local chips = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "KoboldChips", true, 1, Vector3.one * 0.2
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local fly = Instance.new("ParticleEmitter")
	fly.Name, fly.Enabled, fly.LightInfluence, fly.Texture = "Fly", false, 1, "rbxassetid://" .. STRIKE.Assets.Dust
	fly.Color, fly.Size, fly.Transparency = ColorSequence.new(DATA.Coal), NumberSequence.new(0.16, 0.08), NumberSequence.new(0)
	fly.Speed, fly.SpreadAngle, fly.Lifetime, fly.Acceleration = NumberRange.new(3, 8), Vector2.new(50, 50), NumberRange.new(0.4, CFG.Chips.Seconds), Vector3.new(0, -30, 0)
	fly.EmissionDirection = Enum.NormalId.Front
	fly.Parent = part
	return part
end, 2)

local kicks = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "KoboldKick", true, 1, Vector3.new(0.6, 0.1, 0.6)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled, dust.LightInfluence, dust.Texture = "Dust", false, 1, "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Color, dust.Transparency = ColorSequence.new(DATA.Coal), NumberSequence.new(0.6, 1)
	dust.Speed, dust.SpreadAngle, dust.Drag, dust.Lifetime = NumberRange.new(1, 2.5), Vector2.new(60, 60), 3, NumberRange.new(0.35, CFG.Kick.Seconds)
	dust.Rotation, dust.EmissionDirection = NumberRange.new(0, 360), Enum.NormalId.Top
	dust.Parent = part
	return part
end, 4)
local kicking = 0
local function kick(at: CFrame, size: number)
	local K = CFG.Kick
	if kicking >= K.Most then return end
	kicking += 1
	local part = kicks:take() :: Part
	part.CFrame = at * CFrame.new(0, 0.1, 0)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust.Size = NumberSequence.new(0.5 * size, 1.6 * size)
	dust:Emit(K[QualityService.GetLevel()] or K[3])
	task.delay(K.Seconds, function()
		kicking -= 1
		kicks:give(part)
	end)
end

-- What two of them pull at gets longer and thinner; its long side is the longest one it has.
local function stretch(thing: BasePart, long: number, thin: number)
	local base = (thing:GetAttribute("Whole") or thing.Size) :: Vector3
	local most = math.max(base.X, base.Y, base.Z)
	thing.Size = Vector3.new(base.X * (if base.X == most then long else thin), base.Y * (if base.Y == most then long else thin), base.Z * (if base.Z == most then long else thin))
end

local KoboldPoses = {}

-- Which way it goes on its feet now, with a gap between two paces so that it never flutters between them.
local function gait(was: string, pace: number, walk: number): string
	if pace < (if was == "Idle" then CFG.Go else CFG.Stop) then return "Idle" end
	return if pace > walk * (if was == "Run" then CFG.Slow else CFG.Trot) then "Run" else "Walk"
end

-- The turn that brings one direction onto another.
local function arc(from: Vector3, to: Vector3): CFrame
	local axis, dot = from:Cross(to), from:Dot(to)
	return if axis.Magnitude < 1e-4 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, dot))
end

function KoboldPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local size = DATA.Kinds[kind].size or 1
	local parts = RIG[who]
	if size ~= 1 then -- the same bones, nearer together
		parts = {}
		for name, bone in RIG[who] do parts[name] = { parent = bone.parent, pivot = bone.pivot * size } end
	end
	local Looks = { Parts = parts }

	-- the bones from the ground to its lamp
	local chain: { string } = {}
	local link = if parts.Lamp then "Lamp" else nil
	while link do
		table.insert(chain, 1, link)
		link = parts[link].parent
	end

	-- Both hands take hold of something: shoulder and elbow turn so that each hand comes to its spot, as far as the arm reaches. Everything in studs of the small one, seen from the ground under it.
	local bones = RIG[who]
	local heavy = DATA.Heavy[who]
	local able = { heavy = if heavy then heavy.side else nil, tail = {}, lamp = parts.Lamp ~= nil, shut = nil, seed = 0 } :: any -- KoboldTasks.Who
	while bones["T" .. #able.tail + 1] do table.insert(able.tail, "T" .. #able.tail + 1) end
	local function lids(clips: any): { [string]: CFrame } -- how its eyes are when they are shut: the farthest its lids go in a blink
		local shut, most, pose = {}, {}, {}
		for f = 0, clips.frames.Idle - 1, 3 do
			clips.book:sample("Idle", f, pose)
			for _, lid in { "LidL", "LidR" } do
				if not pose[lid] then continue end
				local _, a = pose[lid]:ToAxisAngle()
				if math.abs(a) > (most[lid] or 0) then shut[lid], most[lid] = pose[lid], math.abs(a) end
			end
		end
		return shut
	end
	local function grasp(pose: { [string]: CFrame }, spots: { L: Vector3, R: Vector3 }, lean: number, w: number)
		local hips = pose.Hips or CFrame.identity
		pose.Hips = CFrame.new(hips.Position) * CFrame.Angles(lean * w, 0, 0) * hips.Rotation
		for _, name in { "ThighL", "ThighR" } do -- its feet stay where they are
			local cf = pose[name]
			if cf then pose[name] = CFrame.new(cf.Position) * CFrame.Angles(-lean * w, 0, 0) * cf.Rotation end
		end
		local chest, before = CFrame.identity, Vector3.zero
		for _, name in { "Hips", "Waist", "Chest" } do
			chest = chest * CFrame.new(bones[name].pivot - before) * (pose[name] or CFrame.identity)
			before = bones[name].pivot
		end
		for side, way in SIDES do
			local arm, fore, hand = bones["Arm" .. side].pivot, bones["Fore" .. side].pivot, bones["Hand" .. side].pivot
			local upper, lower = fore - arm, hand - fore
			local to = (chest * CFrame.new(arm - before)):PointToObjectSpace((spots :: any)[side] / size)
			local a, c = upper.Magnitude, lower.Magnitude
			local far = math.clamp(to.Magnitude, math.abs(a - c) + 0.03, a + c - 0.02)
			local ahead = to.Unit
			local out = Vector3.new(way * 0.8, -1, 0.3)
			out = (out - ahead * out:Dot(ahead)).Unit -- its elbows go out and down
			local cos = math.clamp((a * a + far * far - c * c) / (2 * a * far), -1, 1)
			local elbow = (ahead * cos + out * math.sqrt(1 - cos * cos)) * a
			local first = arc(upper, elbow)
			local second = arc(lower, first:VectorToObjectSpace(ahead * far - elbow))
			local one, two = "Arm" .. side, "Fore" .. side
			pose[one] = (pose[one] or CFrame.identity):Lerp(first, w)
			pose[two] = (pose[two] or CFrame.identity):Lerp(second, w)
		end
	end

	function Looks.new(seed: number): any
		return { seed = seed, pose = {}, drawn = if size == 1 then nil else {}, mix = CLIPS.mix(), clips = BOOKS.of(who), clip = "", at = nil, step = seed * 0.37 % 1, idle = seed * 137 % 480, living = LIVING.new(bones, seed, DATA.Heavy[who]), sense = { pace = 0, turn = 0, still = true, free = true } }
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local clips: any, pose, only = state.clips, state.pose, own.only
		local frames = clips.frames
		local dying = body.hum.Health <= 0
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)

		-- how fast it goes, from where it is drawn
		local was = own.place
		if was and dt > 0 then
			local way = was:PointToObjectSpace(place.Position)
			local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
			local pace = math.clamp(-way.Z / dt, -14, 20)
			if (own.dist or 0) >= CFG.Lives then pace += math.abs(math.clamp(about / dt, -5, 5)) * CFG.Turning end -- nearer by it steps round (KoboldLiving)
			local ease = 1 - math.exp(-CFG.Follow * dt)
			own.pace += (pace - own.pace) * ease
			own.turn = (own.turn or 0) + (math.clamp(about / dt, -6, 6) - (own.turn or 0)) * ease
		else
			own.pace = own.pace or 0
		end
		own.place = place

		-- coal dust under its feet while it runs, twice a step
		local half = math.floor(state.step * 2)
		if own.half ~= half then
			own.half = half
			if math.abs(own.pace) > CFG.Kick.From and (own.dist or 0) < CFG.Kick.Far then kick(place * CFrame.new((half * 2 - 1) * 0.5 * size, 0, 0), size) end
		end

		local mode = model:GetAttribute("Mode")
		local clip = if dying then PLAYS.dying else PLAYS[mode]
		-- struck: it finishes what the blow began, unless it has to go somewhere or strikes
		if mode == "stunned" and not dying then
			own.struck, own.struckAt = since, model:GetAttribute("At")
		elseif own.struck then
			own.struck += dt
			if clip or own.pace > CFG.Away or own.struck * 60 >= frames.Hit then own.struck = nil else clip, since = "Hit", own.struck end
		end
		if clip and not dying and since * 60 >= frames[clip] then clip = nil end
		local played = clip ~= nil
		clip = clip or gait(state.clip, own.pace, clips.walk * size)
		local key = if clip == "Hit" then own.struckAt elseif played then model:GetAttribute("At") else nil
		if clip ~= state.clip or key ~= state.at then
			CLIPS.start(state.mix, CFG.Ease[clip])
			state.clip, state.at = clip, key
		end

		if played then
			clips.book:sample(clip, math.min(since * 60, frames[clip]), pose, only) -- a dead one keeps the last picture
		elseif clip == "Idle" then
			state.idle = (state.idle + dt * 60) % frames.Idle
			clips.book:sample("Idle", state.idle, pose, only)
		else -- its feet hold the ground: the clip goes on by the way it has gone
			state.step = (state.step + own.pace / ((if clip == "Walk" then clips.walk else clips.run) * size) * dt * 60 / frames[clip]) % 1
			clips.book:sample(clip, state.step * frames[clip], pose, only)
		end

		CLIPS.apply(state.mix, pose, dt)
		own.since = since

		-- it lives on over the clip, and looks at whom it hunts
		if (own.dist or 0) < CFG.Lives then
			local head = body.prey and body.prey:FindFirstChild("Head")
			local sense = state.sense
			sense.yaw, sense.nod = nil, nil
			if head then
				local to = place:PointToObjectSpace(head.Position) - parts.Head.pivot
				sense.yaw = math.atan2(-to.X, -to.Z)
				sense.nod = math.atan2(to.Y, Vector3.new(to.X, 0, to.Z).Magnitude) * 0.6
			end
			sense.pace, sense.turn, sense.still, sense.free = own.pace, own.turn or 0, clip == "Idle", not played
			local task = if clip == "Idle" and not head then mode else nil
			if MOVES[task] or HOLDS[task] then -- it minds what it does
				sense.yaw, sense.nod = own.minds or 0, if HOLDS[task] then own.mindsDown or 0 else TASKS.nod(task)
				if task == "doze" then sense.free = false end
				local heeds, way = TASKS.heed(task, workspace:GetServerTimeNow(), task == "light" or task == "copy" or own.behind == true) -- a sound: the head goes up and round, its work stops
				own.heeds = heeds
				if heeds > 0 then sense.yaw, sense.nod = way, 0.15 end
			end
			if not dying then LIVING.step(state.living, dt, sense) LIVING.draw(state.living, pose) end
		end

		-- at home: what it does there
		local now = workspace:GetServerTimeNow()
		local does = if clip == "Idle" and not dying and MOVES[mode] then mode else nil
		if does and (own.task == nil or (own.taskW or 0) <= 0) then own.task = does end
		if own.task then
			own.taskW = math.clamp((own.taskW or 0) + dt * (if does == own.task then 1.4 else -2.5), 0, 1)
			able.heed = own.heeds or 0
			if own.task == "doze" and not able.shut then able.shut = lids(clips) end
			TASKS.move(own.task, pose, now, own.taskW * own.taskW * (3 - 2 * own.taskW), if own.task == "doze" then able else { heavy = able.heavy, tail = able.tail, lamp = able.lamp, shut = {}, seed = state.seed, heed = able.heed })
			if does == "dig" and (own.dist or 0) < CFG.Chips.Far and own.was and own.was < now and TASKS.hits(own.was, now) then
				local chip = chips:take() :: Part
				chip.CFrame = place * CFrame.new(0, 0.5 * size, -2.9 * size) * CFrame.Angles(0, math.pi, 0) -- off the rock, back at it
				chip.Parent = workspace
				kick(place, size)
				;(chip:FindFirstChild("Fly") :: ParticleEmitter):Emit(CFG.Chips[QualityService.GetLevel()] or CFG.Chips[3])
				task.delay(CFG.Chips.Seconds, function() chips:give(chip) end)
			end
			own.was = now
			if own.taskW <= 0 then own.task = nil end
		end
		local hold = if clip == "Idle" and not dying then HOLDS[mode] else nil
		if hold and (own.thing == nil or own.thing.Parent == nil or own.holds ~= mode and (own.grip or 0) <= 0) then
			local corner = workspace:FindFirstChild("KoboldCorner")
			own.thing, own.holds = corner and corner:FindFirstChild(hold.Thing), mode
		end
		local thing = own.thing
		if thing then
			local at = HOLDS[own.holds]
			own.grip = math.clamp((own.grip or 0) + dt * (if hold and own.holds == mode then at.Ease / 3 else -2.5), 0, 1)
			local w = own.grip * own.grip * (3 - 2 * own.grip)
			local rest = thing:GetAttribute("Rest")
			if rest and w > 0 then
				local cf, pull, near, far = TASKS.held(own.holds, rest, thing:GetAttribute("Held"), now, w)
				if thing:IsA("Model") then thing:PivotTo(cf) else thing.CFrame = cf * (thing:GetAttribute("Sits") or CFrame.identity) end
				local away = if rest:PointToObjectSpace(place.Position).Z > 0 then 1 else -1 -- which end is its own
				own.behind = away < 0
				local long, thin = TASKS.stretch(own.holds, now, w)
				if thing:IsA("BasePart") and own.long ~= long then own.long = long stretch(thing, long, thin) end
				local middle = place:PointToObjectSpace((cf * CFrame.new(0, 0, at.Grip * long * away)).Position)
				local wide = Vector3.new(at.Wide, 0, 0)
				local has = if away > 0 then near else far
				local sees = place:PointToObjectSpace(cf.Position) - parts.Head.pivot
				local much = TASKS.minds(own.holds, now)
				own.minds, own.mindsDown = math.clamp(math.atan2(-sees.X, -sees.Z), -0.9, 0.9) * much, math.max(-0.45, math.atan2(sees.Y, Vector3.new(sees.X, 0, sees.Z).Magnitude) * 0.5) * much
				if has > 0.001 then grasp(pose, { L = middle - wide, R = middle + wide }, at.Lean - pull * away * 0.5, w * has) end
			elseif w == 0 then
				if rest then
					if own.long and own.long ~= 1 then stretch(thing, 1, 1) end
					own.long = nil
					if thing:IsA("Model") then thing:PivotTo(rest) else thing.CFrame = rest * (thing:GetAttribute("Sits") or CFrame.identity) end
				end
				own.thing, own.minds, own.mindsDown = nil, nil, nil
			end
		end
		local drawn = state.drawn
		if not drawn then return pose, place end
		for name, cf in pose do drawn[name] = cf.Rotation + cf.Position * size end
		return drawn, place
	end

	local function lampOf(pose: { [string]: CFrame }): CFrame
		local cf, before = CFrame.identity, Vector3.zero
		for _, name in chain do
			local pivot = parts[name].pivot
			cf = cf * CFrame.new(pivot - before) * (pose[name] or CFrame.identity)
			before = pivot
		end
		return cf * CFrame.new(0, -0.4 * size, 0)
	end

	function Looks.show(body: any, _dt: number, _now: number, dist: number, dark: number, faded: number)
		local own = body.own
		own.dist = dist
		local shape = body.meshes.shapes[""]
		if shape then
			for _, piece in shape.sets[shape.detail].pieces do
				local glows = piece:GetAttribute("Glows")
				if not glows then continue end
				local out = (CFG.Out :: any)[glows]
				local value = (CFG.Shine :: any)[glows] * (1 - math.max(dark, faded))
				if out and body.hum.Health <= 0 then value *= 1 - math.clamp((own.since - out[1]) / (out[2] - out[1]), 0, 1) end
				local shown = math.floor(value * 20 + 0.5) / 20
				if own.shown ~= shown or own.piece ~= piece or piece.Transparency == 0 then
					own.shown, own.piece = shown, piece
					piece.Color, piece.Transparency = DATA.Glow[glows], 1 - shown
				end
			end
			-- the bones of the mesh for this distance, for the next picture
			own.only = if next(shape.sets[shape.detail].bones) then shape.sets[shape.detail].bones else nil
		end
		if #chain == 0 then return end
		local lit = dist < CFG.Lamp.Far and faded < 0.5 and QualityService.GetLevel() >= CFG.Lamp.From
		if lit and not own.lamp then
			own.lamp = lamps:take()
			own.lamp.Parent = body.root
		elseif not lit and own.lamp then
			lamps:give(own.lamp)
			own.lamp = nil
		end
		if own.lamp then own.lamp.CFrame = body.root.CFrame:ToObjectSpace(own.place * lampOf(body.state.drawn or body.state.pose)) end
	end

	function Looks.drop(body: any)
		if body.own.lamp then lamps:give(body.own.lamp) end
		body.own.lamp = nil
	end

	return Looks
end

return KoboldPoses
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureMinds', hunks = { { [=[

return CreatureMinds
]=], [=[

local startBefore = CreatureMinds.start -- [ElysiumKoboldHome]
function CreatureMinds.start(world: any)
	startBefore(world)
	;(require(script.Parent:WaitForChild("KoboldHome")) :: any).start(world, CreatureMinds.Hunter)
end

return CreatureMinds
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureStrikes', hunks = { { [=[
	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("KoboldReach")) :: any)[who], 0.4
]=], [=[
	REACH[kind], THICK[kind] = (require(script.Parent:WaitForChild("KoboldSmall")) :: any).reach(kind), 0.4 -- [ElysiumKoboldHome]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	return f ~= attacker and f.char.Parent and f.state ~= "dead"
]=], [=[
	local tribe = attacker.creature and attacker.char:GetAttribute("Tribe") -- [ElysiumKoboldHome]
	if tribe and f.char:GetAttribute("Tribe") == tribe then return false end
	return f ~= attacker and f.char.Parent and f.state ~= "dead"
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureService', hunks = { { [=[
	model:SetAttribute("Kind", kind)
]=], [=[
	model:SetAttribute("Kind", kind)
	if def.tribe then model:SetAttribute("Tribe", def.tribe) end -- [ElysiumKoboldHome]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
]=], [=[
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
	if ServerStorage:FindFirstChild("KoboldHome") then -- [ElysiumKoboldHome]
		for _, row in ipairs({ { "go", "Kobold home: go there", "Takes you to the Old Workings of the Coal Cave." }, { "learn", "Kobold home: they learn", "They know enough for one more young one." },
			{ "reset", "Kobold home: all eight again", "As on the first day." }, { "empty", "Kobold home: none left", "For trying how the home begins again." } }) do
			table.insert(list, { id = "kobolds:" .. row[1], name = row[2], desc = row[3] })
		end
	end
]=] }, { [=[
	local kind = opts.kind
	local n = count(opts.count)
]=], [=[
	if type(opts.kind) == "string" and string.sub(opts.kind, 1, 8) == "kobolds:" then -- [ElysiumKoboldHome]
		local hook = ServerStorage:FindFirstChild("KoboldHome")
		if not hook then return { ok = false, msg = "The kobolds have no home in this place." } end
		return hook:Invoke(string.sub(opts.kind, 9), player)
	end
	local kind = opts.kind
	local n = count(opts.count)
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			if not at and h[3] then continue end -- a line only some files have
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("KoboldHomeInstallBackup") or Instance.new("Folder")
backup.Name = "KoboldHomeInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("KoboldHomeInstallReport") or Instance.new("StringValue")
rv.Name = "KoboldHomeInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[KoboldHomeInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

