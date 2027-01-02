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
