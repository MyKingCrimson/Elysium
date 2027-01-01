--!strict
-- Purpose: what running and climbing cost, and falls that hurt, with the cards about them: Long Road, Runner's Heart, The Road Remembers, Climber's Arms, Tuck and Roll, Arrow Habit.
-- Dependencies: BodyConfig, CardEffects, AbilityService (handed in by bind); character attributes Parkour (ParkourServer), Traverse, Swim.
-- Public API: bind(A), over(hooks) -> hooks, fell(fighter, studs, rolled) -> damage. Character attribute Winded: nothing left to climb or run with (the climber slides down slowly).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, FALL = B.Stamina, B.Fall
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local HOLDS: { [string]: boolean } = { scale = true, climb = true, wallrun = true }
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { at = A.now(), runnerAt = -math.huge, runTill = -math.huge, top = f.root.Position.Y }
		kept[f] = s
	end
	return s
end
local function winded(f: Fighter, on: boolean)
	if (f.char:GetAttribute("Winded") == true) ~= on then f.char:SetAttribute("Winded", on or nil) end
end

---------------------------------------------------------------------------
-- Running and climbing
---------------------------------------------------------------------------
-- away from everyone near who fights
local function leaving(f: Fighter): boolean
	local v = A.flat(f.root.AssemblyLinearVelocity)
	if v.Magnitude < 1 then return false end
	local foe = CARDS.lastFoe(f)
	if not foe then return false end
	local off = A.flat(f.root.Position - foe.root.Position)
	return off.Magnitude > 0.1 and v.Unit:Dot(off.Unit) >= N.Runner.away
end
local function runCost(f: Fighter, s: Dict): number
	local t = A.now()
	if CARDS.fighting(f.player) then
		if t < s.runTill then return 0 end
		if t - s.runnerAt >= N.Runner.wait and has(f, "RunnersHeart") and leaving(f) then
			s.runnerAt, s.runTill = t, t + N.Runner.time
			return 0
		end
		return N.RunInFight
	end
	if t >= (s.roadAt or 0) then -- who is near changes slowly
		s.roadAt, s.road = t + 1, has(f, "TheRoadRemembers")
		if not s.road then for _, g in ipairs(A.friends(f, N.Road)) do if g.player and has(g, "TheRoadRemembers") and not CARDS.fighting(g.player) then s.road = true break end end end
	end
	return s.road and 0 or N.Run * (has(f, "LongRoad") and N.LongRoad or 1) * (A.breakfast and A.breakfast(f) or 1)
end
-- on the move on a wall, not hanging still
local function climbs(f: Fighter): boolean return f.root.AssemblyLinearVelocity.Magnitude >= N.ScaleMoves end
-- rest: what cards and spells leave of the usual recovery, 0 to 1 and over
local function moving(f: Fighter, s: Dict, dt: number, rest: number)
	local pose = f.char:GetAttribute("Parkour")
	if pose ~= s.pose then
		s.pose = pose
		local once = pose and N.Climb[pose]
		if once then f.resolve = math.max(0, f.resolve - once * (has(f, "ClimbersArms") and N.ClimbersArms or 1)) end
	end
	if pose == "scale" then
		if climbs(f) then
			f.resolve = math.max(0, f.resolve - N.Scale * (has(f, "ClimbersArms") and N.ClimbersArms or 1) * dt)
		elseif not f.char:GetAttribute("Winded") then
			A.gain(f, "stamina", N.Hang * rest * dt) -- some breath, unless it is gone already
		end
		if f.resolve < 1 then winded(f, true) end
	elseif f.sprinting then
		if A.flat(f.root.AssemblyLinearVelocity).Magnitude > 1 then f.resolve = math.max(math.min(f.resolve, N.Spare), f.resolve - runCost(f, s) * dt) end
		if f.resolve <= N.Spare then
			winded(f, true)
			f.sprinting = false
			f.char:SetAttribute("Sprinting", false)
			A.FX.speed(f)
		end
	elseif f.resolve >= N.Again then
		winded(f, false)
	end
end

---------------------------------------------------------------------------
-- Falls
---------------------------------------------------------------------------
function M.fell(f: Fighter, studs: number, rolled: boolean): number
	if rolled and studs <= FALL.TuckAndRoll and has(f, "TuckAndRoll") then return 0 end
	return B.fallHurt(studs) * (rolled and FALL.Roll or 1)
end
local function wet(f: Fighter): boolean
	return f.char:GetAttribute("Swim") ~= nil or f.hum:GetState() == Enum.HumanoidStateType.Swimming
end
local function falling(f: Fighter, s: Dict)
	local y, down = f.root.Position.Y, -f.root.AssemblyLinearVelocity.Y
	local char = f.char
	if f.hum.Sit or char:GetAttribute("Traverse") or HOLDS[char:GetAttribute("Parkour")] or wet(f) then
		s.top, s.fast = y, nil
		return
	end
	if not s.fast then
		if down >= FALL.Falling then s.fast = down elseif down <= 0 or y > s.top then s.top = y end
		return
	end
	s.fast = math.max(s.fast, down)
	if down > FALL.Landed then return end
	local studs = B.drop(s.top - y, s.fast, workspace.Gravity)
	s.top, s.fast = y, nil
	if B.fallHurt(studs) <= 0 then return end
	A.later(FALL.Wait, function()
		if not char.Parent or f.state == "dead" or f.state == "downed" or wet(f) or A.FX.airborne(f) then return end
		local hurt = M.fell(f, studs, char:GetAttribute("Parkour") == "roll")
		if hurt > 0 then A.FX.hurt(f, hurt, nil, { Ill = "Fall" }) end
	end)
end

-- Arrow Habit: a weapon thrown at the front of somebody who runs stops at their guard
local function catches(c: Dict, g: Fighter): boolean
	local by = c.f
	if not c.deed.thrown or c.def.magic or not g.player or not g.sprinting or g.state ~= "idle" or g.resolve < N.ArrowHabit.cost or not has(g, "ArrowHabit") then return false end
	local from = A.flat(by.root.Position - g.root.Position)
	return from.Magnitude > 0.1 and A.flat(g.root.CFrame.LookVector).Unit:Dot(from.Unit) >= N.ArrowHabit.front
end

function M.bind(api: any)
	A = api
	local blow = A.blow
	function A.blow(c: Dict, g: Fighter, o: Dict): any
		if not catches(c, g) then return blow(c, g, o) end
		A.gain(g, "stamina", -N.ArrowHabit.cost)
		A.show(g.root.Position, "Spark", { target = g.char, id = "ArrowHabit" })
		if o.done then o.done(g, "blocked") end
		return nil
	end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player or f.state == "dead" then return end
		local s, t = stateOf(f), A.now()
		local dt = math.min(t - s.at, 0.1)
		s.at = t
		if f.state ~= "downed" then moving(f, s, dt, hooks.regen(f)) end
		falling(f, s)
	end
	-- nothing comes back while you run or climb; what hanging still gives back is in moving()
	function out.regen(f: Fighter): number
		if f.player and (f.sprinting or f.char:GetAttribute("Parkour") == "scale") then return 0 end
		return hooks.regen(f)
	end
	function out.canSprint(f: Fighter): boolean
		return hooks.canSprint(f) and not (f.player and f.char:GetAttribute("Winded"))
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		kept[f] = nil
		winded(f, false)
	end
	return out
end

return M
