--!strict
-- Purpose: how the feral Drake thinks: strolls, notices, roars, then fights as whichever of the four rivals in him leads.
-- Dependencies: DrakeData, DrakeReach (when he strikes), CreatureStrikes (what a sweep would touch), CreatureClips and DrakeClips (where a clip carries him). CreatureMinds.start's World comes with `start`.
-- Public: start(World), think(b, now), died(b), fitted(attack, dist, off) -> CreatureClips.Fit? (how a clip's way is bent to somebody that far off, off radians to his left).
--
-- The model carries, besides what CreatureService sets: Lead ("Red", "Blue"), Next (who takes over during Mode "shift"), Move, and for the breath
-- BreathKind, BreathReach, BreathWidth, BreathEnd, BreathStart (server time; set last) with the tag Breather: BreathFX draws it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DRAKE = require(ReplicatedStorage:WaitForChild("DrakeData")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local BOOK = require(ReplicatedStorage:WaitForChild("DrakeClips")) :: any
local REACH = require(script.Parent:WaitForChild("DrakeReach")) :: any
local STRIKES = require(script.Parent:WaitForChild("CreatureStrikes")) :: any

local FPS = 60
local LOCKS = 30 -- pictures before he strikes from which on he no longer turns with you
local DrakeMind = {}
local World: any = nil

function DrakeMind.start(world: any)
	World = world
end

local function between(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function show(b: any, mode: string)
	if b.mode ~= mode then World.show(b, mode) end
end

local function hush(b: any) -- the breath stops with him
	local ends = b.model:GetAttribute("BreathEnd")
	local now = workspace:GetServerTimeNow()
	if ends and ends > now then b.model:SetAttribute("BreathEnd", now) end
end

-- The place a clip has carried him to: its own path, and the ground where it ends.
local function along(id: string, from: CFrame, low: number, seconds: number, fit: any): CFrame
	local all = BOOK.Frames[id] / FPS
	return from * CLIPS.place(BOOK.Paths[id], seconds * FPS, fit) + Vector3.new(0, low * math.clamp(seconds / all, 0, 1), 0)
end

-- Plays a clip that moves him. `done` comes when it is over; `fit` (CreatureClips) bends its way to where somebody stands.
local function carried(b: any, mode: string, id: string, done: () -> (), fit: any)
	local from, span = World.origin(b), BOOK.Frames[id] / FPS
	local ends = along(id, from, 0, span, fit)
	local ground = World.ground(ends.Position, 14)
	local low = if ground then ground.Y - from.Y else 0
	b.model:SetAttribute("Move", id)
	World.show(b, mode, from, ends + Vector3.new(0, low, 0), span)
	World.fly(b, span, function(seconds) return along(id, from, low, seconds, fit) end, function()
		if b.hum.Health <= 0 then return end
		World.carry(b, false)
		World.keep(b)
		done()
	end)
end

local function fight(b: any)
	b.own.nextAt = os.clock() + (b.own.rest or 0)
	World.show(b, "fight")
end

-- He turns to them and leaps so that his jaws come down where they stand.
function DrakeMind.fitted(id: string, dist: number, off: number): any
	local by = DRAKE.Fits[id]
	if not by then return nil end
	local path = BOOK.Paths[id]
	local _, _, yaw = CLIPS.path(path, by.at)
	local ahead, left = by.ahead * math.cos(yaw) - by.left * math.sin(yaw), by.left * math.cos(yaw) + by.ahead * math.sin(yaw) -- his jaws, from where he stands by then
	local turn = math.clamp(off - math.atan2(by.left, math.max(dist, by.left)), -by.turn, by.turn)
	local fit = CLIPS.fit(path, by.at, dist * math.cos(off - turn) - ahead, dist * math.sin(off - turn) - left, turn, by.by)
	fit.scale, fit.lean = math.clamp(fit.scale, by.scale[1], by.scale[2]), math.clamp(fit.lean, -by.lean, by.lean)
	return fit
end

-- Whether nothing solid stands in the way of a clip that carries him far (his charge, the leap back before he bites), and there is ground where it ends.
local function free(b: any, id: string, fit: any): boolean
	local own, from = b.def.own, World.origin(b)
	local goes = flat((from * CLIPS.place(BOOK.Paths[id], math.huge, fit)).Position - from.Position)
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { b.model.Parent :: Instance }
	if b.prey then table.insert(skip, b.prey) end
	rays.FilterDescendantsInstances = skip
	local up = Vector3.new(0, own.Wall, 0)
	if workspace:Raycast(from.Position + up, goes + goes.Unit * own.Beyond, rays) then return false end
	local ends = World.ground(from.Position + goes, 14)
	return ends ~= nil and math.abs(ends.Y - from.Y) < 12
end

-- Whether his tail would pass over somebody there without touching them: it arches in the middle, and who found that place is not swept at.
local function over(b: any, id: string, dist: number, off: number): boolean
	if not BOOK.Arcs[id] then return false end
	local hit, path = REACH[id].hit, BOOK.Paths[id]
	local at = Vector3.new(-math.sin(off) * dist, b.def.own.Waist, -math.cos(off) * dist)
	local strikes, up = STRIKES.of("Drake"), CFrame.new(0, b.def.float + b.def.root.Y / 2, 0)
	for frame = hit[1], hit[2], 2 do
		if strikes.reaches(id, frame, frame, (CLIPS.place(path, frame) * up):PointToObjectSpace(at), dist) then return false end
	end
	return true
end

local function choose(b: any, dist: number, off: number): string?
	local def, own = b.def, b.def.own
	local ids: { string } = {}
	local breath = DRAKE.Leads[b.own.lead].breath
	for id, attack in def.attacks do
		local side = own.Sides[id]
		if dist < attack.reach[1] or dist > attack.reach[2] or off < side[1] or off > side[2] then continue end
		if DRAKE.Breaths[id] and id ~= breath or own.Clear[id] and not free(b, id, DrakeMind.fitted(id, dist, off)) or over(b, id, dist, off) then continue end
		table.insert(ids, id)
		if id == breath then table.insert(ids, id) end -- whoever leads wants to breathe
	end
	table.sort(ids)
	for i = #ids, 1, -1 do -- not the last one again, if there is another
		if ids[i] == b.own.last and ids[1] ~= ids[#ids] then table.remove(ids, i) end
	end
	return if #ids > 0 then ids[math.random(#ids)] else nil
end

local function strike(b: any, id: string, dist: number, off: number)
	b.model:SetAttribute("Near", dist)
	World.combat("attack", b.model, id)
	if b.model:GetAttribute("CombatState") ~= "windup" then return end
	b.own.last, b.own.rest, b.own.struck = id, between(b.def.attacks[id].rest), (b.own.struck or 0) + 1
	local breath = DRAKE.Breaths[id]
	if breath then
		-- he turns with you until he locks, so his place is not carried: this clip leaves him where he stands
		b.own.locksAt = os.clock() + (REACH[id].hit[1] - LOCKS) / FPS
		b.model:SetAttribute("Move", id)
		World.show(b, "strike")
		local at = workspace:GetServerTimeNow()
		b.model:SetAttribute("BreathKind", breath.kind)
		b.model:SetAttribute("BreathReach", breath.reach)
		b.model:SetAttribute("BreathWidth", breath.wide)
		b.model:SetAttribute("BreathEnd", at + breath.to)
		b.model:SetAttribute("BreathStart", at + breath.from)
	else
		carried(b, "strike", id, function() b.own.landed = true end, DrakeMind.fitted(id, dist, off))
	end
end

local function stroll(b: any, now: number)
	local own, at = b.def.own, b.root.Position
	show(b, "roam")
	if b.own.goal and flat(b.own.goal - at).Magnitude > 6 and now < b.own.goalUntil then
		World.go(b, b.own.goal, b.def.stroll)
	elseif b.own.goal then
		b.own.goal = nil
		b.own.idleUntil = now + between(own.Pause)
		World.halt(b)
		World.keep(b)
	elseif now >= (b.own.idleUntil or 0) then
		local home, ahead = flat(b.home - at), b.root.CFrame.LookVector
		local turn = if home.Magnitude > own.Roam then math.atan2(home.X, home.Z) else math.atan2(ahead.X, ahead.Z) + (math.random() - 0.5) * 2
		local far = between(own.Dash)
		b.own.goal = at + Vector3.new(math.sin(turn), 0, math.cos(turn)) * far
		b.own.goalUntil = now + 2 * far / b.def.stroll + 4
	end
end

local function still(b: any)
	World.halt(b)
	World.keep(b)
end

local function lead(b: any, who: string)
	b.own.lead = who
	b.model:SetAttribute("Lead", who)
end

-- His roar is what frightens: whoever he has in front of him then, once in a fight (progression's FearService, where the game has it).
local function frighten(b: any)
	local found = script.Parent:FindFirstChild("FearService")
	local fear = found and require(found) :: any
	if fear and fear.around then fear.around(b.model, DRAKE.Fear.Studs, DRAKE.Fear.Seconds) end
end

function DrakeMind.think(b: any, now: number)
	local def, own, mine, state = b.def, b.def.own, b.own, b.model:GetAttribute("CombatState")
	if not mine.lead then
		lead(b, DRAKE.Order[1])
		mine.health, mine.turns = b.hum.Health, math.random(own.Turns[1], own.Turns[2])
		CollectionService:AddTag(b.model, "Breather")
	end
	local prey = b.prey
	local target = prey and World.fair(prey)
	if b.mode == "strike" then
		if mine.landed or not b.flight and state == "idle" then
			mine.landed = nil
			fight(b)
		elseif target and not b.flight and now < (mine.locksAt or 0) and state ~= "stunned" then
			World.halt(b)
			local breath, at = DRAKE.Breaths[mine.last], b.root.Position
			World.face(b, at + CFrame.Angles(0, breath and breath.aside or 0, 0) * (target.Position - at))
			return
		else
			still(b)
			if state == "stunned" and not b.flight then
				hush(b)
				show(b, "stunned")
			end
			return
		end
	elseif state == "stunned" then
		show(b, "stunned")
		still(b)
		return
	elseif b.mode == "stunned" then
		fight(b)
	elseif now < (mine.busyUntil or 0) then
		still(b)
		return
	elseif b.mode == "shift" then
		lead(b, mine.after)
		mine.struck, mine.turns = 0, math.random(own.Turns[1], own.Turns[2])
		fight(b)
	elseif b.mode == "roar" then
		mine.rest = 0.6
		fight(b)
	end
	local dist = if target then flat(target.Position - b.root.Position).Magnitude else math.huge
	if prey and (dist > def.giveUp or b.calm) then
		World.after(b, nil)
		mine.goal, prey, target = nil, nil, nil
	end
	if not (prey and target) then
		local seen = if b.calm then nil else World.nearest(b.root.Position, def.notice)
		if seen then
			World.after(b, seen)
			World.halt(b)
			World.show(b, "alert")
		else
			stroll(b, now)
		end
		return
	end
	local off = World.face(b, target.Position)
	if b.mode == "alert" then
		World.halt(b)
		if now - b.since < own.Alert or math.abs(off) > own.Faces then return end
		mine.busyUntil = now + own.Roar
		b.model:SetAttribute("Move", "Roar")
		World.show(b, "roar")
		frighten(b)
		return
	elseif b.mode == "roam" then -- struck by somebody he had not seen
		World.show(b, "fight")
	end
	-- a deep wound throws him back, and the one who led loses its hold sooner
	if mine.health - b.hum.Health >= own.Hurt * b.hum.MaxHealth and b.mode ~= "hunt" then
		mine.health = b.hum.Health
		mine.struck = (mine.struck or 0) + 1
		mine.rest = 0.3
		carried(b, "flinch", "Flinch", function() fight(b) end)
		return
	end
	if (mine.struck or 0) >= mine.turns and #DRAKE.Order > 1 then
		local at = table.find(DRAKE.Order, mine.lead) or 1
		mine.after = DRAKE.Order[at % #DRAKE.Order + 1]
		b.model:SetAttribute("Next", mine.after)
		mine.rest = 0.2
		mine.busyUntil = math.huge
		carried(b, "shift", "Shift", function() mine.busyUntil = 0 end)
		return
	end
	if dist > own.Engage then
		show(b, "hunt")
		World.go(b, target.Position, def.speed)
		return
	elseif b.mode == "hunt" then
		World.show(b, "fight")
	end
	if now < (mine.nextAt or 0) then
		World.halt(b)
		return
	end
	local id = choose(b, dist, off)
	if id then
		World.halt(b)
		strike(b, id, dist, off)
	elseif dist > 60 then
		World.go(b, target.Position, def.speed * 0.7)
	else
		World.halt(b)
	end
end

function DrakeMind.died(b: any)
	hush(b)
	b.flight = nil
	World.carry(b, false)
	still(b)
	World.show(b, "dying")
end

return DrakeMind
