--!strict
-- Purpose: what each creature of CreatureData does, and when: one table of functions per `mind`.
-- Dependencies: CreatureData, CreatureReach and CreatureStrikes (when and where an attack strikes); CreatureService hands its World over (what a mind may do and ask); ClingerMotion, CradleMotion, ElderRestMotion and ElderMotion (what players see, and how long it takes).
-- Public: start(world); per mind think(b, now) up to ThinkHz times a second, beat(b, now) every frame, struck(b, target, attack, result), died(b), gone(b).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local REACH = require(script.Parent:WaitForChild("CreatureReach")) :: any
local STRIKES = require(script.Parent:WaitForChild("CreatureStrikes")) :: any
local NEST = require(ReplicatedStorage:WaitForChild("ElderRestMotion")) :: any
local ELDER = require(ReplicatedStorage:WaitForChild("ElderMotion")) :: any
local CRADLE = require(ReplicatedStorage:WaitForChild("CradleMotion")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any

local CreatureMinds: { [string]: any } = {}
local World: any = nil

local function between(range: { number }): number
	return range[1] + (range[2] - range[1]) * math.random()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------
-- The Clinger: scurries about, watches you, leaps onto your back, drinks, rolls away. A dodge shakes it off.
---------------------------------------------------------------------------
local LEAP = CLINGER.Leap
local Clinger = {}
local ridden: { [Model]: any } = {} -- who has one on the back: never two

-- Where on someone's back it sits.
local function backOf(char: Model): CFrame?
	local chest, hips = char:FindFirstChild("UpperTorso"), char:FindFirstChild("LowerTorso")
	if not (chest and hips and chest:IsA("BasePart") and hips:IsA("BasePart")) then return nil end
	return (CLINGER.onBack(chest.CFrame, hips.CFrame, DATA.Kinds.Clinger.own.Low))
end

local function letGo(b: any)
	local host = b.own.host
	if not host then return end
	b.own.host = nil
	if ridden[host] == b then ridden[host] = nil end
	host:SetAttribute("HeldMul", nil)
end

local function roam(b: any)
	World.carry(b, false)
	b.hum.WalkSpeed = b.def.stroll
	World.show(b, "roam")
end

-- It flies through the air rolled up, away from someone or simply down, and lies there a moment.
local function thrown(b: any, away: Vector3, studs: number, seconds: number, dazed: number)
	letGo(b)
	local from = World.origin(b)
	local spot = from.Position + away * studs
	spot = World.ground(spot) or Vector3.new(spot.X, b.home.Y, spot.Z)
	local look = if away.Magnitude > 0.1 then away else flat(from.LookVector)
	local to = CFrame.lookAt(spot, spot + (if look.Magnitude > 0.01 then look else Vector3.zAxis))
	World.show(b, "thrown", from, to, seconds)
	World.fly(b, seconds, function(t) return CLINGER.fall(from, to, t / seconds) end, function()
		if b.hum.Health <= 0 then return end
		World.carry(b, false)
		b.own.freeAt = os.clock() + dazed
		World.show(b, "dazed")
	end)
end

local function leap(b: any, aim: Vector3, now: number)
	local prey = b.prey
	World.turn(b, aim)
	b.own.nextLeap = now + LEAP.Settled + between(b.def.attacks.Leap.rest)
	World.combat("attack", b.model, "Leap")
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	local from = World.origin(b)
	World.show(b, "leaping", from)
	local to: CFrame? = nil
	World.fly(b, LEAP.Settled, function(t)
		if t < LEAP.Spring then return from end
		if not to then -- as it springs it is settled where it will land: whoever turns away or dodges now is safe
			local target = World.fair(prey)
			local back = target and backOf(prey)
			if target and back then
				to = back + flat(target.AssemblyLinearVelocity) * (LEAP.Land - LEAP.Spring)
			else
				to = from * CFrame.new(0, 0, -b.def.attacks.Leap.reach[1])
			end
			b.model:SetAttribute("To", to)
		end
		return CLINGER.leap(from, to, t)
	end, function() -- nobody there
		thrown(b, flat(World.origin(b).LookVector), 1.5, 0.3, 0.3)
	end)
end

local function ride(b: any, host: Model)
	b.flight = nil
	World.carry(b, true)
	b.own.host, ridden[host] = host, b
	b.own.sips, b.own.nextSip = 0, os.clock() + b.def.own.Hold
	host:SetAttribute("HeldMul", b.def.own.Slow)
	World.show(b, "riding")
end

function Clinger.struck(b: any, target: Model, _attack: string, result: string)
	if b.mode ~= "leaping" then return end
	local at = target:FindFirstChild("HumanoidRootPart") :: BasePart
	if result == "hit" and World.fair(target) and backOf(target) and not ridden[target] then
		ride(b, target)
	elseif result ~= "dodged" then
		local away = flat(b.root.Position - at.Position)
		local own = b.def.own
		thrown(b, if away.Magnitude > 0.1 then away.Unit else flat(at.CFrame.LookVector), own.Throw[1], own.Throw[2], own.Dazed)
	end
end

-- Every frame: on someone's back it goes where they go; in the air a blow knocks it down.
function Clinger.beat(b: any, now: number)
	local own = b.def.own
	if b.mode == "leaping" then
		if b.model:GetAttribute("CombatState") == "stunned" then
			local away = -flat(b.root.CFrame.LookVector)
			b.flight = nil
			thrown(b, if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis, own.Throw[1], own.Throw[2], own.Dazed)
		end
		return
	end
	local host = b.own.host
	if not host then return end
	local root = World.fair(host)
	local back = root and backOf(host)
	if not (root and back) then
		thrown(b, Vector3.zero, 0, 0.35, own.Dazed)
	elseif host:GetAttribute("CombatPhase") == "dash" then
		local way = flat(root.AssemblyLinearVelocity)
		thrown(b, if way.Magnitude > 1 then -way.Unit else flat(root.CFrame.LookVector), own.Throw[1], own.Throw[2], own.Dazed)
	else
		b.root.CFrame = back * b.lift
		if now >= b.own.nextSip then
			b.own.nextSip = now + own.Sip
			b.own.sips += 1
			World.combat("damage", b.model, host, own.Drink)
			b.hum.Health = math.min(b.hum.MaxHealth, b.hum.Health + own.Heal)
			if b.own.sips >= own.Sips then
				b.own.fed = true
				b.model:SetAttribute("Fed", true)
				thrown(b, -flat(root.CFrame.LookVector), 3, 0.5, 0.2)
			end
		end
	end
end

local function wander(b: any, now: number)
	local own = b.def.own
	if now < (b.own.nextDash or 0) then return end
	b.own.nextDash = now + between(own.Pause) + 0.6
	b.hum.WalkSpeed = b.def.stroll
	local at = b.root.Position
	local home = flat(b.home - at)
	local turn = if home.Magnitude > own.Roam then math.atan2(home.X, home.Z) else 2 * math.pi * math.random()
	b.hum:MoveTo(at + Vector3.new(math.sin(turn), 0, math.cos(turn)) * between(own.Dash))
end

function Clinger.think(b: any, now: number)
	local def, own = b.def, b.def.own
	if b.mode == "dazed" then
		if now < b.own.freeAt or b.model:GetAttribute("CombatState") == "stunned" then return end
		if b.own.fed then -- full: it rolls off into the dark
			b.own.fed = nil
			b.calm = true
			local _, near = World.nearest(b.root.Position, def.giveUp)
			local from = b.prey and World.fair(b.prey)
			local away = if from and near < def.giveUp then flat(b.root.Position - from.Position) else flat(b.root.CFrame.LookVector)
			World.after(b, nil)
			b.own.rollUntil = now + own.Flee / def.speed
			b.hum.WalkSpeed = def.speed
			b.hum:MoveTo(b.root.Position + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * own.Flee)
			World.show(b, "rolling")
		else
			roam(b)
		end
		return
	elseif b.mode == "rolling" then
		if now >= b.own.rollUntil then roam(b) end
		return
	elseif b.model:GetAttribute("CombatState") ~= "idle" then
		return
	end
	local prey = b.prey
	local target = prey and World.fair(prey)
	local dist = if target then (target.Position - b.root.Position).Magnitude else math.huge
	if prey and (dist > def.giveUp or b.calm) then
		World.after(b, nil)
		roam(b)
		return
	end
	if not prey then
		local seen = if b.calm then nil else World.nearest(b.root.Position, def.notice)
		if seen then
			World.after(b, seen)
			b.hum:MoveTo(b.root.Position)
			World.show(b, "alert")
		else
			wander(b, now)
		end
		return
	end
	if b.mode == "alert" then
		World.turn(b, (target :: BasePart).Position)
		if now - b.since >= own.Alert then
			b.hum.WalkSpeed = def.speed
			World.show(b, "hunt")
		end
		return
	end
	local reach = def.attacks.Leap.reach
	if ridden[prey] then -- another one has them: it waits its turn, scurrying about
		wander(b, now)
	elseif dist > reach[2] then
		b.hum.WalkSpeed = def.speed
		b.hum:MoveTo((target :: BasePart).Position)
	elseif now >= (b.own.nextLeap or 0) and dist >= reach[1] then
		leap(b, (target :: BasePart).Position, now)
	elseif dist < reach[1] then
		local off = flat(b.root.Position - (target :: BasePart).Position)
		b.hum:MoveTo(b.root.Position + (if off.Magnitude > 0.1 then off.Unit else Vector3.zAxis) * reach[1])
	else
		b.hum:MoveTo(b.root.Position)
		World.turn(b, (target :: BasePart).Position)
	end
end

function Clinger.died(b: any)
	b.flight = nil
	thrown(b, Vector3.zero, 0, 0.35, 0)
end

function Clinger.gone(b: any)
	letGo(b)
end

CreatureMinds.Clinger = Clinger

---------------------------------------------------------------------------
-- A Hunter: the large ones on their legs. It strolls about its home, watches you, comes, rouses itself and strikes, one attack after another.
-- Every attack is chosen by how far you are; it follows you with its body while it winds up, and no longer once it strikes.
---------------------------------------------------------------------------
local Hunter = {}
local PATIENT = 2.5 -- seconds it tries to come near enough for the attack it has in mind
local LOCKS = 14 -- frames before the first one that wounds from which on it no longer turns with you

local function show(b: any, mode: string)
	if b.mode ~= mode then World.show(b, mode) end
end

local function flatDistance(b: any, to: Vector3): number
	return flat(to - b.root.Position).Magnitude
end

-- One that reaches this far; not the last one again if there is another.
local function choose(b: any, dist: number): string?
	local fits: { string } = {}
	for id, attack in b.def.attacks do
		if dist >= attack.reach[1] and dist <= attack.reach[2] then table.insert(fits, id) end
	end
	if #fits == 0 then return nil end
	table.sort(fits)
	local last = table.find(fits, b.own.last)
	if last and #fits > 1 then table.remove(fits, last) end
	return fits[math.random(#fits)]
end

-- The next one it has in mind: any but the last.
local function another(b: any): string
	local ids: { string } = {}
	for id in b.def.attacks do
		if id ~= b.own.last then table.insert(ids, id) end
	end
	table.sort(ids)
	return ids[math.random(#ids)]
end

local function strike(b: any, id: string, dist: number, now: number)
	b.model:SetAttribute("Near", dist)
	World.combat("attack", b.model, id)
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	b.own.last, b.own.nextAt, b.own.plan = id, nil, nil
	b.own.aside = (b.def.attacks[id].aside or 0) * (if math.random() < 0.5 then 1 else -1)
	b.own.locksAt = now + (REACH.Kinds[b.kind][id].hit[1] - LOCKS) / 60
	b.own.rest = between(b.def.attacks[id].rest)
	b.model:SetAttribute("Move", id)
	World.show(b, "strike")
end

local function stroll(b: any, now: number)
	local own, at = b.def.own, b.root.Position
	show(b, "roam")
	if b.own.goal and flatDistance(b, b.own.goal) > 2 and now < b.own.goalUntil then
		World.go(b, b.own.goal, b.def.stroll)
	elseif b.own.goal then
		b.own.goal = nil
		b.own.idleUntil = now + between(own.Pause)
		World.halt(b)
		World.keep(b)
	elseif now >= (b.own.idleUntil or 0) then
		local home = flat(b.home - at)
		-- ahead of it rather than behind: it need not turn about for every few steps
		local ahead = b.root.CFrame.LookVector
		local turn = if home.Magnitude > own.Roam then math.atan2(home.X, home.Z) else math.atan2(ahead.X, ahead.Z) + (math.random() - 0.5) * 2.4
		local far = between(own.Dash)
		b.own.goal = at + Vector3.new(math.sin(turn), 0, math.cos(turn)) * far
		b.own.goalUntil = now + 3 * far / b.def.stroll + 4
	end
end

function Hunter.think(b: any, now: number)
	local def, own, state = b.def, b.def.own, b.model:GetAttribute("CombatState")
	local prey = b.prey
	local target = prey and World.fair(prey)
	if b.mode == "birth" and now - b.since < ELDER.BirthSeconds then -- it climbs out of its shell
		return
	elseif state == "stunned" then
		show(b, "stunned")
		World.halt(b)
		World.keep(b)
		return
	elseif b.mode == "strike" then
		if state == "idle" then
			b.own.nextAt = now + b.own.rest
			World.show(b, "fight")
		elseif target and now < b.own.locksAt then
			World.halt(b)
			local to = target.Position - b.root.Position
			World.face(b, b.root.Position + CFrame.Angles(0, b.own.aside, 0) * to)
			return
		else
			World.halt(b)
			World.keep(b)
			return
		end
	elseif b.mode == "stunned" then
		World.show(b, "fight")
	end
	local dist = if target then flatDistance(b, target.Position) else math.huge
	if prey and (dist > def.giveUp or b.calm) then
		World.after(b, nil)
		b.own.goal, prey, target = nil, nil, nil
	end
	if not (prey and target) then
		local seen = if b.calm then nil else World.nearest(b.root.Position, def.notice)
		if seen then
			World.after(b, seen)
			World.halt(b)
			show(b, "alert")
		else
			stroll(b, now)
		end
		return
	end
	local off = World.face(b, target.Position)
	if b.mode == "alert" and now - b.since < own.Alert then return end
	if b.mode ~= "fight" and dist > own.Engage then
		show(b, "hunt")
		World.go(b, target.Position, def.speed)
		return
	end
	if b.mode ~= "fight" then
		World.show(b, "fight")
		b.own.nextAt = now + own.Rouse
	elseif dist > own.Engage * 1.8 then -- they got away: down again and after them
		World.show(b, "hunt")
		return
	end
	-- it has one in mind and comes as near as that needs; if that takes too long, or you are too near for it, it takes what fits
	local plan = b.own.plan or another(b)
	b.own.plan = plan
	local reach = def.attacks[plan].reach
	b.own.nextAt = b.own.nextAt or now -- none yet, when a blow stunned it before it had begun
	local ready = now >= b.own.nextAt and math.abs(off) < 0.35
	local id: string? = nil
	if ready and dist >= reach[1] and dist <= reach[2] then
		id = plan
	elseif ready and (dist < reach[1] or now > b.own.nextAt + PATIENT) then
		id = choose(b, dist)
	end
	if id then
		World.halt(b)
		strike(b, id, dist, now)
	elseif dist > reach[2] * 0.9 then
		World.go(b, target.Position, def.speed * 0.7)
	else
		World.halt(b)
	end
end

function Hunter.died(b: any)
	World.halt(b)
	World.keep(b)
	World.show(b, "dying")
end

CreatureMinds.Hunter = Hunter

---------------------------------------------------------------------------
-- The Brooder: it stays where it is and feeds. When somebody comes near, four feelers lay their sleepers down and strike whoever stands before it, one
-- after another; its young come out for everybody else; and now and then it calls them, and hangs open afterwards: that is the players' chance.
---------------------------------------------------------------------------
local Brooder = {}
local MOVES, CALL = CRADLE.Moves, CRADLE.Call
local FOLLOWS = 12 -- frames before a feeler comes forward from which on it no longer turns to whom it is meant for: what a client may learn too late

local function moveOf(id: string): string
	return (string.gsub(id, "%d", ""))
end

-- How far the feeler turns so that it passes through somebody there; nil: not at all.
local function aimAt(b: any, id: string, at: Vector3): number?
	local spot = b.root.CFrame:PointToObjectSpace(at)
	for _, aim in b.def.own.Aims do
		if STRIKES.reaches(b.kind, id, aim, spot) then return aim end
	end
	return nil
end

-- An attack that reaches somebody near it, not the last one again if there is another.
local function within(b: any): (string?, number?, Model?)
	local fits: { { id: string, aim: number, who: Model } } = {}
	for _, who in World.around(b.root.Position, b.def.giveUp) do
		local at = (World.fair(who) :: BasePart).Position
		for id in b.def.attacks do
			local aim = if id ~= b.own.last then aimAt(b, id, at) else nil
			if aim then table.insert(fits, { id = id, aim = aim, who = who }) end
		end
	end
	if #fits == 0 then return nil end
	local one = fits[math.random(#fits)]
	return one.id, one.aim, one.who
end

local function youngOf(b: any): number
	local young = b.own.young
	for i = #young, 1, -1 do
		if not young[i].model.Parent or young[i].hum.Health <= 0 then table.remove(young, i) end
	end
	return #young
end

-- One of its young has come down on the ground: it rolls on, away from her, and opens.
local function born(b: any, at: Vector3)
	if b.hum.Health <= 0 or not b.model.Parent then return end
	local spot = World.origin(b) * at
	local one = World.bear("Clinger", CFrame.new(spot))
	if not one then return end
	table.insert(b.own.young, one)
	local birth, away = b.def.own.Birth, flat(spot - b.root.Position)
	thrown(one, if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis, birth.Roll, 0.8, birth.Dazed)
end

local function busy(b: any, mode: string, seconds: number, now: number)
	b.own.busyUntil = now + seconds
	World.show(b, mode)
end

function Brooder.think(b: any, now: number)
	local def, own = b.def, b.def.own
	b.own.young = b.own.young or {}
	local state = b.model:GetAttribute("CombatState")
	local prey = if b.calm then nil else World.nearest(b.root.Position, if b.mode == "roam" then def.notice else def.giveUp)
	if b.mode ~= "strike" then World.after(b, prey) end
	if state == "stunned" then
		show(b, "stunned")
		return
	elseif b.mode == "strike" then
		if state == "idle" then
			World.show(b, "fight")
			b.own.nextAt = now + b.own.rest
		elseif now < b.own.followsUntil then
			local target = World.fair(b.own.target)
			local aim = target and aimAt(b, b.own.last, target.Position)
			if aim and aim ~= b.model:GetAttribute("Near") then b.model:SetAttribute("Near", aim) end
		end
		return
	elseif b.mode == "stunned" then
		World.show(b, "fight")
	elseif now < (b.own.busyUntil or 0) then
		return
	end
	if not prey then
		show(b, "roam")
		return
	elseif b.mode == "roam" then
		World.show(b, "fight")
		b.own.nextAt = now + own.Rouse
		b.own.nextBirth, b.own.nextCall = now + own.Birth.First, now + own.Call.First
		return
	end
	show(b, "fight")
	if now < b.own.nextAt then return end
	if now >= b.own.nextCall and youngOf(b) > 0 then
		b.own.nextCall = now + own.Call.Every
		busy(b, "call", CALL.Over, now)
		task.delay(CALL.Hum, function()
			for _, one in b.own.young do one.own.nextLeap = 0 end
		end)
		return
	end
	if now >= b.own.nextBirth and youngOf(b) < own.Birth.Below then
		b.own.nextBirth = now + own.Birth.Every
		busy(b, "birth", CRADLE.BirthSeconds, now)
		for _, one in REACH.Births do task.delay(one.after, born, b, one.at) end
		return
	end
	local id, aim, who = within(b)
	if not id then return end
	b.model:SetAttribute("Near", aim)
	World.combat("attack", b.model, id)
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	b.own.last, b.own.target = id, who
	b.own.followsUntil = now + (MOVES[moveOf(id)].strike - FOLLOWS) / 60
	b.own.rest = between(def.attacks[id].rest)
	b.model:SetAttribute("Move", id)
	World.show(b, "strike")
end

function Brooder.died(b: any)
	World.after(b, nil)
	World.show(b, "dying")
end

CreatureMinds.Brooder = Brooder

---------------------------------------------------------------------------
-- The Chrysalis: it sleeps. Woken, it closes its shell for good, and what breaks out of it after a while is another creature. Its calm form only wakes when struck.
---------------------------------------------------------------------------
local Chrysalis = {}

local function hatch(b: any)
	local own, share = b.def.own, b.hum.Health / b.hum.MaxHealth
	b.root.CanCollide = false
	local one = World.bear(own.Child, World.origin(b) * CFrame.new(0, 0, -own.Ahead))
	if one then
		one.hum.Health = one.hum.MaxHealth * math.max(own.Least, share)
		World.show(one, "birth")
	end
	b.own.hatched = true
	b.hum.Health = 0 -- an empty shell is left
end

function Chrysalis.think(b: any, now: number)
	local gone = now - b.since
	if b.mode == "roam" then
		local seen = if b.calm then nil else World.nearest(b.root.Position, b.def.notice)
		if seen or b.hum.Health < b.hum.MaxHealth then
			World.after(b, seen)
			World.show(b, "shelling")
		end
	elseif b.mode == "shelling" and gone >= NEST.ShellSeconds + b.def.own.Dark then
		World.show(b, "hatching")
	elseif b.mode == "hatching" and gone >= NEST.BurstSeconds then
		hatch(b)
	end
end

function Chrysalis.died(b: any)
	World.after(b, nil)
	if not b.own.hatched then World.show(b, "dying") end
end

CreatureMinds.Chrysalis = Chrysalis

function CreatureMinds.start(world: any)
	World = world
end

return CreatureMinds
