--!strict
-- Purpose: how each creature of CreatureData looks at a moment on this client: from what the server says it does to its pose, its place and its shape.
-- Dependencies: the creatures' motion and rig modules, MotionMath, CreatureData.
-- Public: CreaturePoses[kind] = { Parts, new(seed) -> state, update(body, dt, since) -> pose, origin?, shapes?, dark?, fade?, event?;
--   show?(body, dt, now, dist, dark, fade), drop?(body): what it has beside its own meshes }.
--
-- body (CreatureClient): model, root, state, own (a free table), prey (character?), ground(at, up) -> RaycastResult?. since: seconds since its mode began, by the server's clock.
-- origin: where the point is that the model was made about; shapes: which of its shapes show; dark, fade: 0 to 1; event: something that happens this once ("Stamp").
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local MM = require(ReplicatedStorage:WaitForChild("MotionMath")) :: any
local CLINGER = require(ReplicatedStorage:WaitForChild("ClingerMotion")) :: any
local CLINGER_RIG = require(ReplicatedStorage:WaitForChild("ClingerRig")) :: any
local KEEPER = require(ReplicatedStorage:WaitForChild("KeeperCrawl")) :: any
local KEEPER_RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local STOOPER = require(ReplicatedStorage:WaitForChild("StooperMotion")) :: any
local STOOPER_RIG = require(ReplicatedStorage:WaitForChild("StooperRig")) :: any
local ELDER = require(ReplicatedStorage:WaitForChild("ElderMotion")) :: any
local ELDER_RIG = require(ReplicatedStorage:WaitForChild("ElderRig")) :: any

local NEST = require(ReplicatedStorage:WaitForChild("ElderRestMotion")) :: any
local NEST_RIG = require(ReplicatedStorage:WaitForChild("ElderRestRig")) :: any
local PEARLS = require(ReplicatedStorage:WaitForChild("CreaturePearls")) :: any
local CRADLE = require(ReplicatedStorage:WaitForChild("CradleMotion")) :: any
local CRADLE_RIG = require(ReplicatedStorage:WaitForChild("CradleRig")) :: any
local CRADLE_VIEW = require(ReplicatedStorage:WaitForChild("CradleView")) :: any

local CreaturePoses: { [string]: any } = {}

---------------------------------------------------------------------------
-- The Clinger
---------------------------------------------------------------------------
local LEAP = CLINGER.Leap
local OWN = DATA.Kinds.Clinger.own
local CFG = {
	Feel = 0.95, Rays = 15, -- studs before and behind its middle where the ground is felt, times a second
	Roll = 26, -- radians a second the ball turns as it is thrown
	Ease = 14, -- how fast it settles on the ground again
}
local BODY, ROLLED = { Body = true }, { Rolled = true }
local FED_BODY, FED_ROLLED = { FedBody = true }, { FedRolled = true }

local Clinger = { Parts = CLINGER_RIG.Parts }

function Clinger.new(seed: number): any
	return CLINGER.new(CLINGER_RIG.Parts, seed)
end

local function attribute(body: any, name: string): CFrame?
	local v = body.model:GetAttribute(name)
	return if typeof(v) == "CFrame" then v else nil
end

-- Where it stands, upright on the ground, and the ground before and behind it.
local function standing(body: any, dt: number): (CFrame, any)
	local own, root = body.own, body.root
	local look = root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	local at = root.Position
	own.felt = (own.felt or 1) + dt
	if own.felt >= 1 / CFG.Rays then
		own.felt = 0
		local heights, base = {}, body.lift
		for i = -1, 1 do
			local hit = body.ground(at + ahead * (i * CFG.Feel), 1.2)
			heights[i + 2] = if hit then hit.Position.Y - at.Y else -base
		end
		own.heights = heights
	end
	local h, ease = own.heights, 1 - math.exp(-CFG.Ease * dt)
	own.soft = own.soft or table.clone(h)
	for i = 1, 3 do own.soft[i] += (h[i] - own.soft[i]) * ease end
	local s = own.soft
	local origin = CFrame.lookAt(Vector3.zero, ahead) + at + Vector3.new(0, s[2], 0)
	local back, front = s[1] - s[2], s[3] - s[2]
	return origin, function(far: number): CFrame
		local rise = (if far > 0 then front else -back) / CFG.Feel
		return CFrame.new(0, rise * far, -far) * CFrame.Angles(math.atan(rise), 0, 0)
	end
end

local function part(char: Model?, name: string): BasePart?
	local found = char and char:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

function Clinger.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any)
	local own, state, model = body.own, body.state, body.model
	local mode = model:GetAttribute("Mode")
	local fed = model:GetAttribute("Fed") == true
	local dead = body.hum.Health <= 0
	local chest, hips, head = part(body.prey, "UpperTorso"), part(body.prey, "LowerTorso"), part(body.prey, "Head")
	local input: any = { fed = fed }
	local origin: CFrame
	if mode == "riding" and chest and hips then
		local back, ground = CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)
		origin = back
		-- it touched them a little before it was all the way there: the leap plays on to its end
		local leapt = if own.leapt then own.leapt + since else math.huge
		if leapt < LEAP.Land then
			local near = MM.smooth(math.clamp(since / math.max(LEAP.Land - own.leapt, 0.01), 0, 1))
			origin = CLINGER.leap(own.from, own.to:Lerp(back, near), leapt)
		end
		if own.mode ~= "riding" then CLINGER.carry(state, CFrame.identity, chest.CFrame) end
		input.on, input.ground = chest.CFrame, ground
		input.mode = if leapt < LEAP.Settled then "leaping" elseif since < OWN.Hold then "holding" else "feeding"
		input.since = leapt
		if head then input.head = origin:ToObjectSpace(head.CFrame) end
	elseif mode == "leaping" and attribute(body, "From") then
		local from = attribute(body, "From") :: CFrame
		local to = attribute(body, "To")
		if not to and chest and hips then to = (CLINGER.onBack(chest.CFrame, hips.CFrame, OWN.Low)) end
		own.from, own.to, own.leapt = from, to or from, since
		origin = CLINGER.leap(from, to or from, since)
		input.mode, input.since = "leaping", since
	elseif (mode == "thrown" or dead) and attribute(body, "From") and attribute(body, "To") then
		local from, to = attribute(body, "From") :: CFrame, attribute(body, "To") :: CFrame
		local span = (model:GetAttribute("Span") or 0.5) :: number
		local u = math.clamp(since / math.max(span, 0.01), 0, 1)
		origin = CLINGER.fall(from, to, u)
		own.turned = (own.turned or 0) + CFG.Roll * (1 - u) * (1 - u) * dt
		input.curl, input.spin = true, own.turned
	else
		local ground
		origin, ground = standing(body, dt)
		input.ground = ground
		if mode == "dazed" or mode == "rolling" then
			local last = own.last or origin
			local gone = last:PointToObjectSpace(origin.Position)
			own.turned = (own.turned or 0) + gone.Z / (if fed then CLINGER.Radius.Fed else CLINGER.Radius.Thin)
			input.curl, input.spin = true, own.turned
		elseif mode == "alert" then
			input.mode = "alert"
		else
			own.turned = 0
		end
	end
	if own.mode == "riding" and mode ~= "riding" and own.on then CLINGER.carry(state, own.on, CFrame.identity) end
	if head and input.mode ~= "holding" and input.mode ~= "feeding" then input.look = origin:PointToObjectSpace(head.Position) end
	if mode ~= "leaping" and mode ~= "riding" then own.leapt = nil end
	own.mode, own.last, own.on = mode, origin, input.on
	input.root = origin
	local pose, ball, full = CLINGER.update(state, dt, input)
	local shapes = if ball > 0 then (if full > 0 then FED_ROLLED else ROLLED) else (if full > 0 then FED_BODY else BODY)
	return pose, origin, shapes
end

CreaturePoses.Clinger = Clinger

---------------------------------------------------------------------------
-- The Hunters: the large ones on their legs. One way for all of them from the attributes to the input of their motion modules.
---------------------------------------------------------------------------
local HUNT = {
	Rays = 10, Ease = 5, -- times a second the ground is felt, how fast the body follows it
	Lean = 0.22, -- radians it leans along a slope at most
	Follow = 9, -- how fast its legs learn of a change of pace
	Fight = { alert = false, hunt = false, fight = true, strike = true, stunned = true },
	Hurt = 0.25, -- seconds a blow is felt
	Dying = { 2.6, 1.4 }, Dark = 0.85, -- seconds it goes dark, and then fades
}

-- Where it stands: level with the ground under it, leaning a little along a slope. `long`, `wide`: studs from its middle to where that is felt.
local function onGround(body: any, dt: number, long: number, wide: number): CFrame
	local own, root = body.own, body.root
	local look, at = root.CFrame.LookVector, root.Position
	local ahead = Vector3.new(look.X, 0, look.Z)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	local side = Vector3.new(-ahead.Z, 0, ahead.X) -- to its right
	own.felt = (own.felt or 1) + dt
	if own.felt >= 1 / HUNT.Rays then
		own.felt = 0
		local function height(off: Vector3): number
			local hit = body.ground(at + off, 5)
			return if hit then hit.Position.Y - at.Y + body.lift else 0
		end
		local a, b, c, d = height(ahead * long), height(ahead * -long), height(side * wide), height(side * -wide)
		own.goal = { (a + b + c + d) / 4, math.clamp(math.atan2(a - b, 2 * long), -HUNT.Lean, HUNT.Lean), math.clamp(math.atan2(c - d, 2 * wide), -HUNT.Lean, HUNT.Lean) }
		own.lay = own.lay or table.clone(own.goal)
	end
	local ease = 1 - math.exp(-HUNT.Ease * dt)
	for i = 1, 3 do own.lay[i] += (own.goal[i] - own.lay[i]) * ease end
	local lay = own.lay
	return CFrame.lookAt(Vector3.zero, ahead) * CFrame.Angles(lay[2], 0, lay[3]) + at + Vector3.new(0, lay[1] - body.lift, 0)
end

type Hunted = { mode: string, fighting: boolean, look: Vector3?, walk: Vector3, turn: number, move: string?, frame: number?, near: number?, hurt: boolean, dying: boolean, born: number? }

local function hunter(kind: string, rig: any, motion: any, long: number, wide: number, new: (() -> any)?, play: (state: any, dt: number, origin: CFrame, h: Hunted) -> ({ [string]: CFrame }, number?, number?))
	local def = DATA.Kinds[kind]
	local height = CFrame.new(0, def.height, 0)
	local Look: any = { Parts = rig.Parts }

	function Look.new(seed: number): any
		return if new then new() else motion.new(rig.Parts, seed)
	end

	function Look.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?, string?)
		local own, model = body.own, body.model
		local mode = model:GetAttribute("Mode") :: string
		local dying = body.hum.Health <= 0
		local foot = onGround(body, dt, long, wide)
		-- how it goes over the ground, in its own axes
		local walk, turn = own.walk or Vector3.zero, own.turn or 0
		if own.foot then
			local way = foot:VectorToObjectSpace(foot.Position - own.foot.Position) / dt
			local _, about = own.foot:ToObjectSpace(foot):ToEulerAnglesYXZ()
			local ease = 1 - math.exp(-HUNT.Follow * dt)
			if way.Magnitude < 60 then walk = walk:Lerp(Vector3.new(way.X, 0, way.Z), ease) end
			turn += (about / dt - turn) * ease
		end
		own.foot, own.walk, own.turn = foot, walk, turn
		-- the attack goes on to its end when the next thing has begun, unless it was broken off
		local at = model:GetAttribute("At")
		if mode == "strike" and at ~= own.struckAt then
			own.struckAt, own.move, own.frame, own.stamped = at, model:GetAttribute("Move"), 0, false
			own.near = model:GetAttribute("Near")
		elseif dying or mode == "stunned" then
			own.move = nil
		end
		if own.move then
			own.frame = if mode == "strike" then math.max(own.frame, since * 60) else own.frame + dt * 60
			if own.frame > motion.Moves[own.move].frames then own.move = nil end
		end
		local event = nil
		if own.move == "Stamp" and not own.stamped and own.frame >= motion.Moves.Stamp.hit[1] then own.stamped, event = true, "Stamp" end
		-- a blow it has just felt
		local health = body.hum.Health
		if health < (own.health or health) - 0.5 then own.hurt = HUNT.Hurt end
		own.health, own.hurt = health, math.max(0, (own.hurt or 0) - dt)
		local head = part(body.prey, "Head")
		local origin = foot * height
		local pose, dark, fade = play(body.state, dt, origin, {
			mode = mode, fighting = HUNT.Fight[mode] == true and not dying, look = if head and not dying then head.Position else nil,
			walk = walk, turn = turn, move = own.move, frame = own.frame, near = own.near, hurt = own.hurt > 0 or mode == "stunned", dying = dying, born = if mode == "birth" then since else nil,
		})
		if dying and not dark then
			own.gone = (own.gone or 0) + dt
			dark = HUNT.Dark * MM.smooth(math.min(1, own.gone / HUNT.Dying[1]))
			fade = MM.smooth(math.clamp((own.gone - HUNT.Dying[1]) / HUNT.Dying[2], 0, 1))
		end
		return pose, origin, nil, dark, fade, event
	end
	return Look
end

local function seen(origin: CFrame, look: Vector3?): Vector3?
	return look and origin:PointToObjectSpace(look)
end

CreaturePoses.Keeper = hunter("Keeper", KEEPER_RIG, KEEPER, 2.5, 1.5, nil, function(state, dt, origin, h)
	return (KEEPER.update(state, dt, { root = origin, look = h.look, up = h.fighting, move = h.move, frame = h.frame, near = h.near, hurt = h.hurt }))
end)

CreaturePoses.Stooper = hunter("Stooper", STOOPER_RIG, STOOPER, 9, 6, function()
	local state = STOOPER.new(STOOPER_RIG.Parts)
	for name in state.free do state.free[name] = STOOPER.ReleaseSeconds end -- it holds nobody
	return state
end, function(state, dt, origin, h)
	local pose = STOOPER.update(state, dt, {
		mode = if h.dying then "letting_go" elseif h.fighting or h.move then "fighting" else "walking", loose = true,
		look = seen(origin, h.look), walk = h.walk, turn = h.turn, move = h.move, frame = h.frame, aim = 0,
	})
	return pose, if h.dying then state.dark else nil, if h.dying then state.fade else nil
end)

CreaturePoses.ElderMind = hunter("ElderMind", ELDER_RIG, ELDER, 18, 12, nil, function(state, dt, origin, h)
	return (ELDER.update(state, dt, { mode = if h.fighting then "fighting" else "still", walk = h.walk, turn = h.turn, look = seen(origin, h.look), move = h.move, frame = h.frame, birth = h.born }))
end)

---------------------------------------------------------------------------
-- The Cradle: she stays where she is. Her feelers go on moving after the server has begun the next thing, each by itself.
---------------------------------------------------------------------------
local BROOD = {
	Hard = 0.008, Again = 1.2, -- the share of her health a blow must take for her to flinch, and seconds until she may again
	Fight = { fight = true, strike = true, call = true, birth = true, stunned = true },
	Lands = 90, -- the frame of a slam at which the feeler lies on the ground
	Hangs = 3, -- seconds into a call: how she hangs when she is stunned
}
local Cradle = { Parts = CRADLE_RIG.Parts }

function Cradle.new(_seed: number): any
	return CRADLE.new(CRADLE_RIG.Parts, CRADLE_RIG.Feelers, CRADLE_RIG.Pockets)
end

function Cradle.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame?, any, number?, number?, string?)
	local own, state, model = body.own, body.state, body.model
	local mode, at = model:GetAttribute("Mode") :: string, model:GetAttribute("At")
	local dying = body.hum.Health <= 0
	own.origin = own.origin or body.root.CFrame * CFrame.new(0, body.height - body.lift, 0)
	own.strikes = own.strikes or {}
	if mode == "strike" then
		local id = model:GetAttribute("Move") :: string
		local arm = tonumber(string.match(id, "%d")) :: number
		local side = state.feelers[CRADLE.Arms[arm]].side
		local one = own.strikes[arm]
		if at ~= own.struckAt then
			own.struckAt = at
			one = { move = string.gsub(id, "%d", ""), frame = 0, aim = 0 }
			own.strikes[arm] = one
		end
		if one then
			one.aim = (model:GetAttribute("Near") or 0) :: number * side
			one.frame = math.max(one.frame, since * 60 - dt * 60) -- what is added below brings it to now
		end
	elseif mode == "birth" and at ~= own.bornAt then
		own.bornAt, own.birth = at, since - dt
	elseif mode == "stunned" then
		table.clear(own.strikes)
	end
	own.struck = nil
	for arm, one in own.strikes do
		local before, move = one.frame, CRADLE.Moves[one.move]
		one.frame += dt * 60
		if one.move == "Slam" and before < BROOD.Lands and one.frame >= BROOD.Lands then own.struck = CRADLE.Arms[arm] end
		if one.frame > move.frames then own.strikes[arm] = nil end
	end
	if own.birth then
		own.birth += dt
		if own.birth > CRADLE.BirthSeconds then own.birth = nil end
	end
	local health = body.hum.Health
	own.hurt = (own.hurt or math.huge) + dt
	if health < (own.health or health) - BROOD.Hard * body.hum.MaxHealth and own.hurt > BROOD.Again then own.hurt = 0 end
	own.health = health
	local head = part(body.prey, "Head")
	local pose, sleepers = CRADLE.update(state, dt, {
		mode = if dying then "ending" elseif BROOD.Fight[mode] then "fighting" else "still",
		look = if head and not dying then own.origin:PointToObjectSpace(head.Position) else nil,
		hurt = if own.hurt < 1 then own.hurt else nil, strikes = if dying then nil else own.strikes, birth = own.birth,
		call = if mode == "call" then since elseif mode == "stunned" then BROOD.Hangs else nil,
	})
	own.sleepers = sleepers
	return pose, nil, nil, if dying then state.dark else nil
end

function Cradle.show(body: any, dt: number, now: number, dist: number, dark: number, fade: number)
	local own = body.own
	own.view = own.view or CRADLE_VIEW.new(own.origin, body.state)
	CRADLE_VIEW.update(own.view, dt, now, { state = body.state, sleepers = own.sleepers, dist = dist, dark = dark, fade = fade, struck = own.struck })
end

function Cradle.drop(body: any)
	if body.own.view then CRADLE_VIEW.drop(body.own.view) end
end

CreaturePoses.Cradle = Cradle

---------------------------------------------------------------------------
-- The resting Elder Mind: it breathes; shells up; breaks open, and the empty shell stays a moment.
---------------------------------------------------------------------------
local Nest = { Parts = NEST_RIG.Parts }
local SHUT, PEARLS_FAR = 9.4, 130 -- seconds into its closing at which the shell falls shut; studs

function Nest.new(_seed: number): any
	return NEST.new(NEST_RIG.Parts)
end

function Nest.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame?, any, number?, number?, string?)
	local own, mode = body.own, body.model:GetAttribute("Mode")
	own.origin = own.origin or body.root.CFrame * CFrame.new(0, body.height - body.lift, 0)
	local head = part(body.prey, "Head")
	local pose = NEST.update(body.state, dt, {
		look = if head then own.origin:PointToObjectSpace(head.Position) else nil,
		shelling = if mode == "shelling" then since elseif mode == "hatching" then 60 else nil, hatch = if mode == "hatching" then since else nil,
	})
	-- dust all round it, as it falls shut and as it bursts
	local before, event = own.since or since, nil
	if mode == own.mode and ((mode == "shelling" and before < SHUT and since >= SHUT) or (mode == "hatching" and before < NEST.BurstSeconds and since >= NEST.BurstSeconds)) then event = "Round" end
	own.since, own.mode = since, mode
	if mode ~= "dying" then return pose, nil, nil, nil, nil, event end
	own.gone = (own.gone or 0) + dt
	return pose, nil, nil, HUNT.Dark * MM.smooth(math.min(1, own.gone / HUNT.Dying[1]))
end

function Nest.show(body: any, _dt: number, _now: number, dist: number, dark: number, fade: number)
	local own = body.own
	own.pearls = own.pearls or PEARLS.new(body.model)
	PEARLS.draw(own.pearls, own.origin, if dist < PEARLS_FAR then body.state.beads else {}, math.max(dark, fade))
end

function Nest.drop(body: any)
	if body.own.pearls then PEARLS.drop(body.own.pearls) end
end

CreaturePoses.ElderRest = Nest

return CreaturePoses
