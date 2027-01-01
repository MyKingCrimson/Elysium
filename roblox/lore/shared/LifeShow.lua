--!strict
-- Purpose: draws the daily life of towns on this client: people walk their lanes, work, sit, look at you and greet you,
--   step out of a rider's way, run from the rain and go indoors. Wagons and animals (tag LifeMover) use the same path.
--   Only what is near is moved; the server knows the same spots from the same clock (LifeService).
--   They nod to each other and to you in passing and look up from their work; tools, sparks and smoke are LifeFx's.
-- Dependencies: LifePath, LifeData, LifeMaps, LifeActs, LifeFx, LifeHands, LifeWork, LoreUiConfig beside it; WorldTime; attributes set by LifeService.
-- Public API: start(shown): shown(model, visible) hides or shows somebody going indoors; inside(model) -> boolean;
--   body(model) -> what the movement layer reads (CFrame, AssemblyLinearVelocity)?; pose(model, pose, drop, dt) -> drop
--   (adds the act, the look and the greeting to Locomotion's pose); greet(model): one wave; freed(on): the keep is open;
--   loose(model) -> boolean: wears a cut of their long cloth that fits bent legs (NpcOutfits, cuts);
--   low(model) -> boolean: sitting, kneeling or on a rope with others, so it must stay posed as far as it can be seen.
--   ReplicatedStorage attribute LifePaused (set on this client by tools/life/measure.lua): nothing moves, for measuring.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Path = require(script.Parent:WaitForChild("LifePath")) :: any
local Data = require(script.Parent:WaitForChild("LifeData")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Fx = require(script.Parent:WaitForChild("LifeFx")) :: any
local Hands = require(script.Parent:WaitForChild("LifeHands")) :: any
local Work = require(script.Parent:WaitForChild("LifeWork")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any

local M = {}

type Body = { model: Model, id: string, root: BasePart, lift: number, where: any, cf: CFrame, vel: Vector3, y: number, side: number,
	sideWant: number, fresh: boolean, near: boolean, rest: boolean, inside: boolean, rayAt: number, gait: number, ahead: number, go: Vector3, spot: CFrame, proxy: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 } }

type Acting = { act: string, w: number, look: number, wave: number, hushed: boolean, carry: string?, c: number, phase: number,
	nodAt: number, nodTo: Vector3?, upAt: number, up: number, rolled: number, sunk: number?,
	gear: { Instance }?, cut: string?, loose: boolean?, calm: number? }
type Key = { at: number, pose: { [string]: { number } }, flow: boolean? }

local movers: { [string]: any } = {}
local bodies: { [Model]: Body } = {}
local modelOf: { [string]: Model } = {} -- by LifeId: who carries the other end
local hauls: { any } = {} -- the nets of the towns that are open (LifeData haul)
local acting: { [Model]: Acting } = setmetatable({}, { __mode = "k" }) :: any
local show: (Model, boolean) -> () = function() end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function clockAt(t: number): (number, number)
	local s = WorldTime.state(t)
	return s.cycle, s.pos
end

local function hourNow(): number
	return WorldTime.state().clock
end

local function rain(): any
	local from = ReplicatedStorage:GetAttribute("LifeRainFrom")
	local to = ReplicatedStorage:GetAttribute("LifeRainTo")
	return from and { from = from, to = if to and to >= from then to else nil } or nil
end

local function openTown(town: string)
	if ReplicatedStorage:GetAttribute("Life_" .. town) and Maps[town] then
		local compiled = Path.compile(Path.graph(Maps[town]), Data.towns[town].people,
			{ cycle = WorldTime.CycleSeconds, posFromClock = WorldTime.posFromClock }, Maps[town].graze)
		for id, m in pairs(compiled) do
			movers[id] = m
		end
		Fx.town(town)
		Work.town(town)
		if Data.towns[town].haul then
			table.insert(hauls, Data.towns[town].haul)
		end
	end
end

local function add(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	if not (inst:IsA("Model") and type(id) == "string") or bodies[inst] then
		return
	end
	local root = inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local hum = inst:FindFirstChildOfClass("Humanoid")
	local cf = inst:GetPivot()
	modelOf[id] = inst
	bodies[inst] = { model = inst, id = id, root = root, lift = hum and hum.HipHeight + root.Size.Y / 2 or 0, where = nil, cf = cf, vel = Vector3.zero,
		y = cf.Y, side = 0, sideWant = 0, fresh = true, near = false, rest = false, inside = false, rayAt = 0, gait = 0, ahead = 0, go = Vector3.zero, spot = cf,
		proxy = { CFrame = cf, AssemblyLinearVelocity = Vector3.zero } }
end

local function watch(inst: Instance)
	add(inst)
	inst:GetAttributeChangedSignal("LifeId"):Connect(function()
		add(inst)
	end)
end

-- Riders and runners close by: the walkers ahead of them step off the middle of the lane.
local fast: { { pos: Vector3, dir: Vector3 } } = {}
local function readFast(eye: Vector3)
	table.clear(fast)
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - eye).Magnitude < CFG.Range then
			local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if v.Magnitude > CFG.StepAsideSpeed then
				table.insert(fast, { pos = root.Position, dir = v.Unit })
			end
		end
	end
end

local function stepAside(b: Body)
	b.sideWant = 0
	for _, f in ipairs(fast) do
		local to = (b.cf.Position - f.pos) * Vector3.new(1, 0, 1)
		local ahead = to:Dot(f.dir)
		local off = to - f.dir * ahead
		if ahead > -3 and ahead < CFG.StepAsideRange and off.Magnitude < CFG.StepAsideWidth then
			-- away from the rider's line, on the side they are already on
			local right = b.cf.RightVector
			b.sideWant = (off.Magnitude > 0.2 and off:Dot(right) < 0) and -CFG.StepAside or CFG.StepAside
		end
	end
end

local function ground(b: Body, now: number)
	if now < b.rayAt then
		return
	end
	b.rayAt = now + CFG.GroundSeconds
	rayParams.FilterDescendantsInstances = { b.model.Parent :: Instance, Players.LocalPlayer.Character :: any }
	local p = Vector3.new(b.where.x, b.where.y, b.where.z) + b.cf.RightVector * b.side
	local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rayParams)
	b.y = hit and hit.Position.Y or b.where.y
end

local function actingOf(model: Model): Acting
	local a = acting[model]
	if not a then
		a = { act = "stand", w = 0, look = 0, wave = -10, hushed = false, carry = nil, c = 0, phase = 0, nodAt = -100, nodTo = nil, upAt = -100, up = 0, rolled = 0 }
		acting[model] = a
	end
	return a
end

-- Two who pass each other nod; so does somebody walking by a friend who stands or sits. Only among the few near people.
local function nods(now: number)
	for model, b in pairs(bodies) do
		if not (b.near and b.where and b.where.moving and b.where.act ~= "run") or model:HasTag("LifeMover") then
			continue
		end
		local a = actingOf(model)
		if now - a.nodAt < CFG.NodAgain then
			continue
		end
		for other, o in pairs(bodies) do
			if other ~= model and o.near and not other:HasTag("LifeMover") then
				local to = o.cf.Position - b.cf.Position
				local facing = o.cf.LookVector:Dot(to) < 0 -- they can see the one who comes
				if to.Magnitude < CFG.NodRange and b.cf.LookVector:Dot(to) > to.Magnitude * 0.45 and facing then
					local back = actingOf(other)
					a.nodAt, a.nodTo = now, o.cf.Position
					if now - back.nodAt > CFG.NodAgain then
						back.nodAt, back.nodTo = now + 0.35, b.cf.Position -- the answer comes a moment later
					end
					break
				end
			end
		end
	end
end

-- What somebody without a day plan does where they stand, by the hour.
local standHour, standAt = 0, -1
local function standingAct(model: Model): string?
	local plan = Data.standing[model:GetAttribute("SpawnId") or ""]
	if not plan then
		return nil
	end
	local now = os.clock()
	if now - standAt > 1 then
		standAt, standHour = now, hourNow()
	end
	local act = plan[#plan][2] -- before the first row it is still last night
	for _, row in ipairs(plan) do
		if standHour >= row[1] then
			act = row[2]
		end
	end
	return act
end

-- Whose hands are on the rope of a net, from the net backwards: in each pair the front hand first.
local function handsOn(haul: any): { BasePart }
	local out = {}
	for _, id in ipairs(haul.people) do
		local model = modelOf[id]
		local a = model and acting[model]
		local act = a and Acts[a.act]
		if a and act and act.front and a.w > 0.5 and not a.carry then
			local front = model:FindFirstChild(act.front .. "Hand") :: BasePart?
			local rear = model:FindFirstChild((if act.front == "Right" then "Left" else "Right") .. "Hand") :: BasePart?
			if front and rear then
				table.insert(out, front)
				table.insert(out, rear)
			end
		end
	end
	return out
end

-- Studs in front of their spot after so many steps of their work (LifeActs walks).
local function ahead(w: any, now: number): number
	local act = not w.moving and Acts[w.act]
	local walks = act and act.walks
	if not walks then
		return 0
	end
	if act.once then -- since they came; afterwards they stay where the step ended
		local u = math.clamp(((w.since or act.once) - walks.from) / (walks.to - walks.from), 0, 1)
		return walks.studs[1] * u * u * (3 - 2 * u)
	end
	local round = math.floor(now / act.every)
	local u = math.clamp((now - round * act.every - walks.from) / (walks.to - walks.from), 0, 1)
	local n, studs = round % #walks.studs, 0
	for i = 1, n do
		studs += walks.studs[i]
	end
	return studs + walks.studs[n + 1] * u * u * (3 - 2 * u)
end

-- Seconds into the round of somebody whose hands follow a tool, and whether they are at it.
local function workClock(act: any, w: any, now: number): (number, boolean)
	if act.together then
		return now % act.every, true
	end
	local t, _, busy = Hands.clock(act, w and w.since or 0, w and w.left)
	return t, busy
end

-- Those with a post and no walk of their own (LifeData routines) work on without a plan: each in their own time.
local atPost = { since = 0 }
local function planOf(model: Model, a: any, b: any, w: any): any
	if not b then
		atPost.since = WorldTime.serverNow() + #model.Name * 1.7
		return atPost
	end
	return if w and w.act == a.act then w else nil
end

local STEP = 6 -- studs per second: as fast as the work ever moves a body; one who is called away in the middle is not thrown back
local function goes(b: Body, w: any, now: number, dt: number)
	local act = not w.moving and Acts[w.act]
	local want = if act and act.hands then Hands.at(act, (workClock(act, w, now))).go else Vector3.zero
	local to = want - b.go
	b.go = if b.fresh or to.Magnitude <= STEP * dt then want else b.go + to.Unit * STEP * dt
end

local function whereIs(id: string): any
	local mover = movers[id]
	return mover and Path.now(mover, WorldTime.serverNow(), clockAt, rain())
end

local farAt = 0
local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or next(movers) == nil or ReplicatedStorage:GetAttribute("LifePaused") then
		return
	end
	local eye, now = cam.CFrame.Position, WorldTime.serverNow()
	Fx.step(dt, eye, hourNow)
	local shower = rain()
	farAt += dt
	local doFar = farAt >= CFG.FarSeconds
	if doFar then
		farAt = 0
		readFast(eye)
		nods(os.clock())
	end
	for model, b in pairs(bodies) do
		local mover = movers[b.id]
		if not (model.Parent and mover) then
			continue
		end
		if not (b.near and not b.rest or doFar) then -- somebody who stands still is looked at a few times a second only
			continue
		end
		local from, to = model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo")
		local w = Path.now(mover, Path.held(now, from, to), clockAt, shower)
		if not w.moving and Acts[w.act] and Acts[w.act].rides then
			w = Work.ride(b.id, w)
		end
		b.where = w
		if w.inside ~= b.inside then
			b.inside = w.inside
			show(model, not w.inside)
		end
		local flat = Vector3.new(w.x, w.y, w.z)
		local d = (flat - eye).Magnitude
		b.near = d < CFG.Range and not w.inside
		if d < CFG.FetchRange then
			Fx.fetch(model, mover.days)
		end
		if d > CFG.FarRange then
			continue
		end
		if from ~= nil and to == nil then -- in a talk: the server has turned them
			b.proxy.AssemblyLinearVelocity = Vector3.zero
			b.cf = model:GetPivot()
			b.proxy.CFrame = b.cf
			continue
		end
		local step = b.near and not b.rest and dt or CFG.FarSeconds
		if b.near and w.moving then
			stepAside(b)
			ground(b, now)
		else
			b.sideWant = 0
			b.y = w.y
		end
		local ease = b.fresh and 1 or 1 - math.exp(-6 * step)
		b.side += (b.sideWant - b.side) * (b.fresh and 1 or 1 - math.exp(-4 * step))
		local want = CFrame.lookAt(Vector3.zero, Vector3.new(w.dx, 0, w.dz))
		local turned = b.cf.Rotation:Lerp(want, ease)
		local y = b.fresh and b.y or (b.cf.Y - b.lift) + (b.y - (b.cf.Y - b.lift)) * (1 - math.exp(-14 * step))
		goes(b, w, now, step)
		local on = ahead(w, now)
		b.ahead += (on - b.ahead) * (b.fresh and 1 or 1 - math.exp(-9 * step))
		b.cf = turned + Vector3.new(w.x, y + b.lift, w.z) + want.RightVector * b.side + want.LookVector * b.ahead + want:VectorToWorldSpace(b.go)
		b.spot = want + Vector3.new(w.x, y, w.z)
		b.vel = Vector3.new(w.dx, 0, w.dz) * w.speed
		b.fresh = false
		b.proxy.CFrame, b.proxy.AssemblyLinearVelocity = b.cf, b.vel
		if mover.gait and w.moving and b.near then -- animals are one piece: they rock from leg to leg as they go
			b.gait += dt * math.min(3, 1.2 + w.speed * 0.3) * 2 * math.pi
			b.cf *= CFrame.Angles(math.sin(b.gait * 2) * 0.012, 0, math.sin(b.gait) * 0.03) + Vector3.new(0, math.abs(math.sin(b.gait)) * 0.05, 0)
		end
		local is = model:GetPivot()
		local settled = (is.Position - b.cf.Position).Magnitude < 0.01 and is.LookVector:Dot(b.cf.LookVector) > 0.99999
		b.rest = settled and not w.moving and not (Acts[w.act] and (Acts[w.act].walks or Acts[w.act].hands))
		if not settled then
			model:PivotTo(b.cf)
		end
	end
	Fx.shutters(dt, hourNow(), eye, whereIs)
	Work.step(dt, eye, now, whereIs)
	for _, haul in ipairs(hauls) do
		Fx.haul(haul, handsOn(haul), hourNow(), now, eye)
	end
end

function M.low(model: Model): boolean
	local a = acting[model]
	local b = bodies[model]
	local w = b and movers[b.id] and b.where
	local act = w and not w.moving and Acts[w.act] or not w and a and Acts[a.act] or nil
	return act ~= nil and (act.sit or act.kneel or act.ground or act.together or act.hands) == true
end

function M.inside(model: Instance): boolean
	local b = bodies[model :: Model]
	return b ~= nil and b.inside
end

function M.body(model: Model): any
	local b = bodies[model]
	return b and movers[b.id] and b.proxy or nil
end

function M.greet(model: Model)
	local a = acting[model]
	if a then
		a.wave = os.clock()
	end
end

-- The pose of a timeline at t seconds. One table for everybody: it is laid on at once.
local keyed: { [string]: { number } } = {}
local function poseAt(act: any, t: number): { [string]: { number } }
	local keys: { Key } = act.keys
	t = if act.every then t % act.every else math.clamp(t, 0, keys[#keys].at)
	local i = 1
	while i < #keys - 1 and t >= keys[i + 1].at do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local u = math.clamp((t - a.at) / (b.at - a.at), 0, 1)
	u = if a.flow and b.flow then u elseif a.flow then u * (2 - u) elseif b.flow then u * u else u * u * (3 - 2 * u)
	table.clear(keyed)
	for joint, p in pairs(a.pose) do
		local q = b.pose[joint]
		keyed[joint] = { p[1] + (q[1] - p[1]) * u, p[2] + (q[2] - p[2]) * u, p[3] + (q[3] - p[3]) * u }
	end
	return keyed
end

local function lay(pose: any, act: any, w: number, t: number, keep: number, still: number?)
	for joint, p in pairs(if act.keys then poseAt(act, t) else act.pose) do
		local a = pose[joint] or { 0, 0, 0 }
		pose[joint] = { a[1] * (1 - w * keep) + p[1] * w, a[2] * (1 - w * keep) + p[2] * w, a[3] * (1 - w * keep) + p[3] * w }
	end
	for joint, s in pairs(act.swing or {}) do
		local a = pose[joint] or { 0, 0, 0 }
		local k = math.sin((t * s[4] + s[5]) * 2 * math.pi) * w * (1 - (still or 0))
		pose[joint] = { a[1] + s[1] * k, a[2] + s[2] * k, a[3] + s[3] * k }
	end
end

-- How high the middle of a standing body is.
local function standing(model: Model): number
	local hum, root = model:FindFirstChildOfClass("Humanoid"), model.PrimaryPart
	return (hum and hum.HipHeight or 2) + (root and root.Size.Y / 2 or 1)
end

-- How far the hips sink so that the lower foot stands on the ground: measured on the body as it was drawn last, so it fits every build.
local function planted(model: Model, a: Acting, floor: number, hip: number, settled: boolean, dt: number): number
	local sunk = a.sunk or hip * 0.16
	local left, right = model:FindFirstChild("LeftFoot") :: BasePart?, model:FindFirstChild("RightFoot") :: BasePart?
	if settled and left and right then
		local lowest = math.min(left.Position.Y - left.Size.Y / 2, right.Position.Y - right.Size.Y / 2)
		sunk = math.clamp(sunk + (lowest - floor) * (1 - math.exp(-10 * dt)), 0, hip * 0.45)
	end
	a.sunk = sunk
	return sunk
end

-- Stiff cloth cannot bend with the legs: who sits or works wears another cut of it (NpcOutfits, cuts). cut "" = the straight one.
local function recut(model: Model, a: Acting, cut: string, ease: number)
	if a.gear == nil or #a.gear > 0 and a.gear[1].Parent == nil then
		local list = {}
		for _, d in ipairs(model:GetChildren()) do
			if d:GetAttribute("Cut") then table.insert(list, d) end
		end
		a.gear = list
	end
	local has = false
	for _, d in ipairs(a.gear :: { Instance }) do
		has = has or d:GetAttribute("Cut") == cut
	end
	a.loose = has and cut ~= "" and ease > 0
	local want = if a.loose and ease > 0.35 then cut else ""
	if a.cut == want then
		return
	end
	a.cut = want
	for _, d in ipairs(a.gear :: { Instance }) do
		for _, part in ipairs(d:GetDescendants()) do
			if part:IsA("BasePart") then part.Transparency = if d:GetAttribute("Cut") == want then 0 else 1 end
		end
	end
end

-- The smile goes while they do something solemn: the server gave the face a second mouth (NpcService, look.calm).
local function calm(model: Model, a: Acting, goal: number, dt: number)
	local was = a.calm or 0
	if was == goal then
		return
	end
	local new = was + math.clamp(goal - was, -dt / CFG.CalmSeconds, dt / CFG.CalmSeconds)
	a.calm = new
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Decal") and d:GetAttribute("Calm") ~= nil then
			d.Transparency = if d:GetAttribute("Calm") then 1 - new else new
		end
	end
end

-- True while somebody wears a cut that fits bent legs: their steps are not held short then (Locomotion.skirt).
function M.loose(model: Model): boolean
	return acting[model] ~= nil and acting[model].loose == true
end

-- Lays the act, the look at the player and a greeting over Locomotion's pose. stride = where its walk is in its two steps, in radians.
-- Returns the new root drop.
function M.pose(model: Model, pose: any, drop: number?, dt: number, stride: number?): number
	local b = bodies[model]
	local a = actingOf(model)
	local now = os.clock()
	local talking = model:GetAttribute("LifeHoldFrom") ~= nil and model:GetAttribute("LifeHoldTo") == nil
	local w = b and movers[b.id] and b.where
	local doing = if w then not w.moving and w.act else model:GetAttribute("Act") or standingAct(model)
	local want = doing and not talking and Acts[doing] and doing or "stand"
	if Acts[want].once and not (w and w.since and w.since < Acts[want].once) then
		want = "stand" -- done, or nobody knows since when: only once, not for ever
	end
	if Acts[want].after and not select(2, workClock(Acts[want], w, 0)) then
		want = Acts[want].after
	end
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cf = b and b.cf or (model.PrimaryPart and model.PrimaryPart.CFrame) or CFrame.identity
	if want == "talk" and model:GetAttribute("Hush") and root then
		-- they stop talking when somebody comes near, and carry on once they have passed
		local range = if a.hushed then CFG.HushEnd else CFG.HushRange
		a.hushed = (root.Position - cf.Position).Magnitude < range
		want = a.hushed and "stand" or want
	end
	-- one act fades out before the next comes in
	local goal = if a.act == want then 1 else 0
	a.w += math.clamp(goal - a.w, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.w <= 0 and a.act ~= want then
		a.act = want
	end
	local act = Acts[a.act]
	local ease = a.w * a.w * (3 - 2 * a.w)
	-- on the way with something in their arms
	local load = w and w.moving and w.carry and "carry_" .. w.carry or nil
	a.c += math.clamp((load and a.carry == load and 1 or 0) - a.c, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.c <= 0 then
		a.carry = load
	end
	if a.carry and a.c > 0 then
		lay(pose, Acts[a.carry], a.c, (stride or 0) / (2 * math.pi), 1)
	end
	-- on the way the act is "stand", which has nothing in hand: what they carry comes first
	local busy = a.carry and Acts[a.carry] or ease > 0.3 and act or nil
	Fx.hold(model, busy and busy.tool, busy and busy.set, busy and busy.more)
	if a.carry and w then
		a.rolled += w.speed * dt
		Fx.along(model, w.partner and modelOf[w.partner], a.rolled, stride or 0)
	end
	Fx.across(model)
	recut(model, a, if act.sit then "Sit" elseif act.kneel then "Kneel" elseif act.planted then "Work" else "", ease)
	if model:GetAttribute("CalmMouth") then
		calm(model, a, if act.solemn and ease > 0.5 then 1 else 0, dt)
	end
	if ease > 0 then
		local t = if act.hands then (workClock(act, planOf(model, a, b, w), WorldTime.serverNow())) elseif act.once then w and w.since or act.once elseif act.together or act.every then WorldTime.serverNow() else now + #model.Name * 1.7 -- on one rope they pull as one
		lay(pose, act, ease, t, 1, a.up)
		if act.burst then
			local u = (t * act.burst.every - act.burst.phase) % 1
			if u < a.phase and ease > 0.95 and a.up < 0.3 and t < (act.burst.till or math.huge) then
				Fx.burst(act.burst.kind, cf * CFrame.new(act.burst.at[1], act.burst.at[2], act.burst.at[3]))
			end
			a.phase = u
		end
		if act.planted then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local floor = if b then b.cf.Y - b.lift else cf.Y - standing(model)
			drop = (drop or 0) * (1 - ease) + planted(model, a, floor, hum and hum.HipHeight or 2, ease > 0.9, dt) * ease
		end
		if act.sit or act.kneel or act.ground then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local hip = hum and hum.HipHeight or 2
			local seat = w and w.seat > 0 and w.seat or CFG.SeatHeight
			local down = if act.kneel then hip * 0.5 elseif act.ground then hip - CFG.ThighHalf else hip - seat - CFG.ThighHalf
			drop = (drop or 0) * (1 - ease) + down * ease
		end
	end
	if act.hands and ease > 0.3 then
		local moment = Hands.at(act, (workClock(act, planOf(model, a, b, w), WorldTime.serverNow())))
		local spot = if b then b.spot else cf * CFrame.new(0, -standing(model), 0)
		Hands.reach(model, pose, drop or 0, cf, spot, moment, ease)
		if busy == act then
			for _, part in ipairs(Fx.inHand(model)) do
				Hands.place(part, spot, moment.tools[part:GetAttribute("Slot")] * Fx.seat(part:GetAttribute("Prop"), 1))
			end
		end
	end
	-- the eyes follow whoever comes close, and one hand goes up when they greet
	local look = 0
	if root then
		local to = cf:PointToObjectSpace(root.Position)
		if to.Magnitude < CFG.LookRange then
			local yaw = math.deg(math.atan2(-to.X, -to.Z))
			look = math.abs(yaw) < CFG.LookDegrees * 1.8 and math.clamp(yaw, -CFG.LookDegrees, CFG.LookDegrees) or 0
		end
	end
	local bent = act.pose.N and act.pose.N[1] < -6 and ease > 0.5
	if look ~= 0 and now - a.upAt > CFG.LookUpAgain then
		a.upAt = now
		if not bent and now - a.nodAt > CFG.NodAgain then -- somebody who is not busy nods to a player who comes by
			a.nodAt, a.nodTo = now + 0.3, nil
		end
	elseif look ~= 0 and now - a.upAt > CFG.LookUpSeconds then
		a.upAt = math.max(a.upAt, now - CFG.LookUpAgain + 1) -- still there: carry on working, no second look until they have gone and come back
	end
	local up = bent and look ~= 0 and now - a.upAt < CFG.LookUpSeconds
	a.up += ((up and 1 or 0) - a.up) * (1 - math.exp(-5 * dt))
	if bent and not up then
		look = 0 -- the eyes stay on the work
	end
	local nod = now - a.nodAt
	if a.nodTo and nod > 0 and nod < CFG.NodTurn then
		local to = cf:PointToObjectSpace(a.nodTo)
		look = math.clamp(math.deg(math.atan2(-to.X, -to.Z)), -CFG.LookDegrees, CFG.LookDegrees)
	end
	local bound = (act.together or act.once or act.hands) and ease > 0.3 -- both hands and the eyes belong to the rope or the pole
	if bound then
		look = 0
	end
	a.look += (look - a.look) * (1 - math.exp(-4 * dt))
	local n = pose.N or { 0, 0, 0 }
	local dip = nod > 0.2 and nod < 0.2 + CFG.NodSeconds and math.sin((nod - 0.2) / CFG.NodSeconds * math.pi) * CFG.NodDegrees or 0
	pose.N = { n[1] * (1 - a.up) + a.up * 4 - dip, n[2] + a.look, n[3] }
	local since = now - a.wave
	if since < CFG.GreetSeconds and not bound and not act.keys then
		local u = since / CFG.GreetSeconds
		lay(pose, Acts.greet, math.clamp(math.min(u, 1 - u) * 4, 0, 1), since, 1)
	end
	return drop or 0
end

-- Whether the people from the keep are home again in this player's story: then their chimneys smoke too.
function M.freed(on: boolean)
	Fx.freed(on)
end

function M.start(shown: (Model, boolean) -> ())
	show = shown
	for town in pairs(Data.towns) do
		openTown(town)
		ReplicatedStorage:GetAttributeChangedSignal("Life_" .. town):Connect(function()
			openTown(town)
		end)
	end
	for _, tag in ipairs({ "LoreNpc", "LifeMover" }) do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
			local b = bodies[m :: Model]
			if b and modelOf[b.id] == m then
				modelOf[b.id] = nil
			end
			bodies[m :: Model] = nil
		end)
		for _, m in ipairs(CollectionService:GetTagged(tag)) do
			watch(m)
		end
	end
	-- after replication and before drawing, so the server's own coarse steps are never seen
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("LifeShow")
		step(dt)
		debug.profileend()
	end)
end

return M
