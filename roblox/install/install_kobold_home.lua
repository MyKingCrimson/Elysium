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
table.insert(NEW, { path = 'ServerScriptService.KoboldDen', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ServerScriptService.KoboldMind', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: a kobold at home: curious, shy, and only dangerous when it is hurt, cornered or robbed. What it does when it fights is the Hunter's mind, as everywhere else.
-- Dependencies: KoboldDen (every number), CreatureMinds.Hunter and the World CreatureService hands over; the home it lives in (KoboldHome) lies in b.own.den.
-- Public: start(world, hunter); settle(b, den, s); look(den, now); rouse(den, char?, now); think, died, gone as every mind of CreatureMinds.
local Players = game:GetService("Players")
local DEN = require(script.Parent:WaitForChild("KoboldDen")) :: any
local CFG = DEN.CFG
local SHY, ANGER, KNOW, LESSON, NEST = CFG.Shy, CFG.Anger, CFG.Know, CFG.Lesson, CFG.Nest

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

local function stay(b: any)
	World.halt(b)
	World.keep(b)
end

local function within(s: number): number
	return math.clamp(s, CFG.Range[1], CFG.Range[2])
end

-- One of them moves in.
function KoboldMind.settle(b: any, den: any, s: number)
	local own = b.own
	own.den, own.s, own.side = den, s, 0
	own.post = CFG.Posts[b.kind]
	own.health, own.idleUntil = b.hum.Health, 0
	b.mind, b.calm = KoboldMind, true
end

---------------------------------------------------------------------------
-- The home as a whole: who is there, what they know, whom they are angry with
---------------------------------------------------------------------------
-- All of them against one; those too far off do not hear of it.
function KoboldMind.rouse(den: any, char: Model?, now: number)
	local who = char
	if not who then return end
	den.anger = { who = who, till = now + ANGER.Lasts, seen = now }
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
		if now > lesson.till or lesson.elder.hum.Health <= 0 or lesson.pupil.hum.Health <= 0 then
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
		if b.kind == "KoboldElder" then elder = elder or b elseif b.kind ~= "KoboldYoung" then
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
local function stroll(b: any, now: number)
	local own, def = b.own, b.def
	show(b, "roam")
	if own.to then
		if math.abs(own.to - own.s) > 0.8 and now < own.toUntil then
			run(b, own.to, own.side, def.stroll)
			return
		end
		own.to, own.idleUntil = nil, now + between(def.own.Pause)
	end
	if now < own.idleUntil then
		stay(b)
		return
	end
	local post, far = own.post[1], own.post[2]
	local to = own.s + between(def.own.Dash) * (if math.random() < 0.5 then 1 else -1)
	if math.abs(to - post) > far then to = post + far * (math.random() * 2 - 1) end
	own.to, own.side = within(to), (math.random() * 2 - 1) * CFG.Side
	own.toUntil = now + math.abs(own.to - own.s) / def.stroll * 2 + 3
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
			own.fleeTo, own.fleeUntil = to, now + math.abs(to - own.s) / def.speed * 1.6 + 1
			own.side, own.corner = (math.random() * 2 - 1) * CFG.Side, nil
			show(b, "scurry")
			run(b, to, own.side, def.speed)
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
	local near = SHY.Near + (own.keeps or 0)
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
			own.keeps = math.random() * 4
			own.creepTo = within(own.s + math.sign(gap) * math.min(between(SHY.Dash), dist - near + 0.7))
			own.creepUntil = now + 2
		end
	else
		own.creepTo = nil
		show(b, "watch")
	end
	watch(b, at)
end

local function fight(b: any, one: any, now: number)
	local own, den = b.own, b.own.den
	local who = den.anger.who
	local s = math.clamp(one.s, CFG.Range[1] - 4, CFG.Range[2] + 4)
	local gap = s - own.s
	local dist = math.abs(gap)
	if b.prey ~= who then World.after(b, who) end
	local timid = b.kind == "KoboldYoung" or b.kind == "KoboldElder"
	local mine = den.strikers[b]
	if not mine and not timid then
		local n = 0
		for _ in den.strikers do n += 1 end
		mine = n < ANGER.AtOnce and dist < ANGER.Ring + 4
		if mine then den.strikers[b] = true end
	end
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
		own.fleeTo, own.creepTo, own.corner = nil, nil, nil
		stroll(b, now)
	end
end

function KoboldMind.died(b: any)
	Hunter.died(b)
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
-- Dependencies: KoboldDen (numbers), KoboldMind (what each does), CreatureService's World, MinePlace (where the mine stands; the players' InCave and NearMine), ItemModels (the heap of what they carried off).
-- Public: start(world, hunter), by CreatureMinds; state(), learn(), reset(), empty(); ServerStorage.KoboldHome:Invoke(action, player?) -> { ok, msg } for the F2 menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DEN = require(script.Parent:WaitForChild("KoboldDen")) :: any
local MIND = require(script.Parent:WaitForChild("KoboldMind")) :: any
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

local KoboldHome = {}
local World: any = nil
local den: any = nil
local kinds: { string } = table.clone(CFG.People) -- who lives there while they are put away
local know = 0
local leftAt, emptyAt = 0, 0 -- when nobody was there any more; when the last of them fell
local filled, heap = false, nil :: Model?

local function kindsNow(): { string }
	if not filled then return kinds end
	local list = {}
	for _, b in den.people do table.insert(list, b.kind) end
	return list
end

local function settle(kind: string, s: number, side: number, facing: Vector3?): any
	local at = den.origin:PointToWorldSpace(den.way:at(s, side))
	local b = World.bear(kind, CFrame.lookAt(at, at + (facing or den.origin:VectorToWorldSpace(den.way:turn(s)))))
	if not b then return nil end
	MIND.settle(b, den, s)
	table.insert(den.people, b)
	return b
end

-- A young one: it drops off the tail of the one who has understood, and rolls to its feet before the heap.
local function born(pupil: any)
	local from = World.origin(pupil) * CFrame.new(0, 1.2, 2)
	local b = settle("KoboldYoung", CFG.Nest.s, 0.6)
	if not b then return end
	local to = World.origin(b)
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

local function fill()
	if filled then return end
	local now = os.clock()
	local empty = if #kinds == 0 then (now - emptyAt) / 60 else 0
	kinds, know = DEN.grow(kinds, know, (now - leftAt) / 60, empty)
	filled = true
	den.know, den.lookedAt, den.anger, den.lesson = know, now, nil, nil
	table.clear(den.seen)
	table.clear(den.strikers)
	for i, kind in kinds do
		local post = CFG.Posts[kind]
		local s = math.clamp(post[1] + (math.random() - 0.5) * post[2] + (i % 2) * 2, CFG.Range[1], CFG.Range[2])
		settle(kind, s, DEN.side(s, (i % 3 - 1) * 1.6))
	end
	buildHeap()
end

local function putAway()
	if not filled then return end
	kinds, know, leftAt = kindsNow(), den.know, os.clock()
	filled = false
	local all = den.people
	den.people = {}
	for _, b in all do b.model:Destroy() end
	if heap then heap:Destroy() end
	heap = nil
end

-- One of them lies there no longer, or was taken away.
local function left(b: any)
	local i = table.find(den.people, b)
	if not i then return end
	table.remove(den.people, i)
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
		return { ok = true, msg = "Six of them live there, as on the first day." }
	elseif action == "empty" then
		KoboldHome.empty()
		return { ok = true, msg = "None are left. Leave the mine and come back: one young one will have got up." }
	end
	return { ok = false, msg = "Unknown request." }
end

function KoboldHome.start(world: any, hunter: any)
	World = world
	MIND.start(world, hunter)
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("CraftReady") do ReplicatedStorage:GetAttributeChangedSignal("CraftReady"):Wait() end
		local found = script.Parent:FindFirstChild("MinePlace")
		local rec = found and (require(found) :: any).records[CFG.Mine]
		if not rec then return end -- this place has no Coal Cave
		den = { origin = rec.origin, way = DEN.way(CFG.Way), people = {}, seen = {}, strikers = {}, know = 0, lookedAt = 0, born = born, left = left }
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
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
]=], [=[
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
	if ServerStorage:FindFirstChild("KoboldHome") then -- [ElysiumKoboldHome]
		for _, row in ipairs({ { "go", "Kobold home: go there", "Takes you to the Old Workings of the Coal Cave." }, { "learn", "Kobold home: they learn", "They know enough for one more young one." },
			{ "reset", "Kobold home: all six again", "As on the first day." }, { "empty", "Kobold home: none left", "For trying how the home begins again." } }) do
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

