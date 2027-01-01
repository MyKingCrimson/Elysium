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
