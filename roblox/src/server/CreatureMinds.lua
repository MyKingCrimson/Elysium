--!strict
-- Purpose: what each creature of CreatureData does, and when: one table of functions per `mind`.
-- Dependencies: CreatureData; CreatureService hands its World over (what a mind may do and ask); ClingerMotion (the leap players see).
-- Public: start(world); per mind think(b, now) up to ThinkHz times a second, beat(b, now) every frame, struck(b, target, attack, result), died(b), gone(b).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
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

function CreatureMinds.start(world: any)
	World = world
end

return CreatureMinds
