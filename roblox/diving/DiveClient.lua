--!strict
-- Purpose: your own body in the water: reads keys, pad and touch, asks DiveMove how to move, drives the root; and the swimming pose of every swimmer.
-- Dependencies: DiveMove, DiveRules, SwimPose, DiveSack, DiveEdge, WaterEdge, DiveSites, DiveLook, DiveScene, DiveHud, DiveFilm, Sea, SeaClock, Parkour.Local, DiveRemote. Called by the sea's SeaClient.
-- Public: start(), step(dt), isSwimming(), reaching() -> hands at a find?, pose(char, root, dt) -> pose? (CombatClient, for Locomotion), plant(char, root, joints, loco, dt) (CombatClient, last of all), view (what the screen parts read).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local Move = require(here:WaitForChild("DiveMove")) :: any
local Pose = require(here:WaitForChild("SwimPose")) :: any
local Sack = require(here:WaitForChild("DiveSack")) :: any
local Edge = require(here:WaitForChild("DiveEdge")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Look = require(here:WaitForChild("DiveLook")) :: any
local Scene = require(here:WaitForChild("DiveScene")) :: any
local Hud = require(here:WaitForChild("DiveHud")) :: any
local Film = require(here:WaitForChild("DiveFilm")) :: any
local Sea = require(here:WaitForChild("InnerWater")) :: any -- the sea, one of the seas under the ground, or the water inside a mine
local SeaClock = require(ReplicatedStorage:WaitForChild("SeaClock")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local EDGE = (require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any).CFG
local M, FLAT, GUARD = Config.Move, Config.Flat, Config.Guard

local Client = {}

export type View = {
	swimming: boolean, under: boolean, depth: number, breath: number, full: number, cold: number, squeezed: number,
	taken: number, turn: boolean, broken: boolean, byShip: boolean, held: string?, heed: number, rules: any, mode: string,
}
local view: View = { swimming = false, under = false, depth = 0, breath = 1, full = 1, cold = 0, squeezed = 0, taken = 0, turn = false, broken = false, byShip = false, held = nil, heed = 0, rules = nil, mode = "tread" }
Client.view = view

local player = Players.LocalPlayer
local remote: RemoteEvent
local rules: any = Rules.new(0)
local ruleEnv = { under = false, wet = false, depth = 0, effort = 0, region = "", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 }
local move: any = Move.new()
local input = { x = 0, y = 0, z = 0, strong = false, kick = false, down = false, take = nil :: number?, lift = nil :: number? }
local taking: { at: Vector3, yaw: number, got: number? }? -- the find under the diver's hands; got = seconds since it came loose
local env = { y = 0, surface = 0, level = 0, slope = 0, slopeX = 0, slopeZ = 0, cx = 0, cz = 0, hx = 0, hz = 0, floor = -1e3, load = 0, armour = 0, extra = 0, speed = 1, stone = false }

local driver: { force: LinearVelocity, turn: AlignOrientation, at: Attachment, human: Humanoid, root: BasePart }?
local climbing = false
local kickAsked, jumpAsked = false, false
local strongLatch = false -- pad and touch switch it, keys hold it
local rested = 0 -- after a leap the water does not take the body back at once
local touched = { up = false, down = false }
local slow = 0
local shallow = 0 -- seconds the feet could have stood
local trail = Vector3.zero -- how far the eye hangs behind the body
local thrown = { x = 0, z = 0, at = -math.huge }

local OFF = { Enum.HumanoidStateType.Freefall, Enum.HumanoidStateType.Running, Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Jumping, Enum.HumanoidStateType.Swimming }

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function parkour(): any
	local m = ReplicatedStorage:FindFirstChild("Parkour")
	local p = m and (require :: any)(m)
	return p and p.Local
end

local function hold(on: boolean)
	local p = parkour()
	if p and p.hold then
		p.hold(on, "swim")
	end
end

---------------------------------------------------------------------- into the water and out of it

local function leave(launch: Vector3?)
	local d = driver
	if not d then
		return
	end
	driver, climbing, taking = nil, false, nil
	d.force:Destroy()
	d.turn:Destroy()
	d.at:Destroy()
	view.swimming = false
	if d.human.Sit or d.human.Health <= 0 then
		Edge.clear()
	else
		Edge.settle(move.pitch, move.roll)
	end
	if not d.human.Parent then
		return
	end
	for _, state in OFF do
		d.human:SetStateEnabled(state, true)
	end
	d.human.AutoRotate = true
	d.human.CameraOffset = Vector3.zero
	d.human.Parent:SetAttribute("SeaSwim", nil)
	d.root.CFrame = CFrame.new(d.root.Position) * CFrame.Angles(0, move.yaw, 0)
	d.root.AssemblyAngularVelocity = Vector3.zero
	d.human:ChangeState(if launch then Enum.HumanoidStateType.Freefall else Enum.HumanoidStateType.GettingUp)
	hold(false)
	if launch then
		local p = parkour()
		if p and p.launch then
			p.launch(launch, nil, 0.3)
		else
			d.root.AssemblyLinearVelocity = launch
		end
	end
end

local function enter(human: Humanoid, root: BasePart, surface: number)
	hold(true)
	for _, state in OFF do
		human:SetStateEnabled(state, false)
	end
	human.AutoRotate = false
	human:ChangeState(Enum.HumanoidStateType.Physics)
	local at = Instance.new("Attachment")
	at.Name = "Swim"
	at.Parent = root
	local force = Instance.new("LinearVelocity")
	force.Name, force.Attachment0, force.RelativeTo = "Swim", at, Enum.ActuatorRelativeTo.World
	force.MaxForce = root.AssemblyMass * workspace.Gravity * 6
	force.VectorVelocity = root.AssemblyLinearVelocity -- it goes in at the speed it came with
	force.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Name, turn.Mode, turn.Attachment0 = "Swim", Enum.OrientationAlignmentMode.OneAttachment, at
	turn.Responsiveness, turn.MaxTorque, turn.CFrame = 45, math.huge, root.CFrame.Rotation
	turn.Parent = root
	driver = { force = force, turn = turn, at = at, human = human, root = root }
	move = Move.new()
	local v = root.AssemblyLinearVelocity
	local _, yaw = root.CFrame:ToOrientation()
	move.yaw, move.vx, move.vy, move.vz = yaw, v.X, v.Y, v.Z
	local lie = Edge.lying()
	if lie <= FLAT.From then
		Edge.clear()
	end
	if lie > FLAT.From then
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-lie, 0, 0) -- it lay in the air already, only the root did not
		move.pitch = lie
		Edge.dive(v)
	elseif v.Y < -26 then
		-- from a height the body goes in head first and carries on down
		move.plunge, move.pitch = 0.2, 2.4
		local p = parkour()
		if p and p.dip then
			p.dip(-v.Y)
		end
	end
	Scene.splash(Vector3.new(root.Position.X, surface, root.Position.Z), math.clamp(-v.Y / 40, 0.15, 1))
	view.swimming, shallow, trail = true, 0, Vector3.zero
	if human.Parent then
		human.Parent:SetAttribute("SeaSwim", true)
	end
end

-- Roblox hangs the camera on a point over the root that turns with it: a body that lies down, rolls or dives would swing the whole picture.
-- Undone here: the eye's point stays straight above the middle of the body and only trails a little behind its way.
local function steady(human: Humanoid, root: BasePart, v: Vector3, dt: number)
	local E = M.Eye
	local want = v * -E.Trail
	if want.Magnitude > E.Most then
		want = want.Unit * E.Most
	end
	trail = trail:Lerp(want, 1 - math.exp(-E.Follow * dt))
	local own = if human.RigType ~= Enum.HumanoidRigType.R15 then 1.5 elseif human.AutomaticScalingEnabled then 1.5 + (root.Size.Y - 2) / 2 else 2 -- (as the PlayerModule's BaseCamera has it)
	human.CameraOffset = root.CFrame:VectorToObjectSpace(Vector3.new(0, E.Up, 0) + trail) - Vector3.new(0, own, 0)
end

---------------------------------------------------------------------- hands and keys

local BLOW = { windup = true, active = true, recovery = true }
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Is this one in the middle of a blow, or just out of it? (between two blows the body does not lie down again)
local function striking(char: Model): boolean
	local now = os.clock()
	if BLOW[char:GetAttribute("CombatPhase") :: any] then
		struck[char] = now
	end
	return now - (struck[char] or -math.huge) < Config.Fight.After
end

-- Seconds since the blow began to cut, negative while it winds up; nil between two blows.
local function blowOf(s: any, char: Model, dt: number): number?
	local phase = char:GetAttribute("CombatPhase")
	if phase == "windup" then
		s.wind = if s.blowing == "windup" then s.wind + dt else 0
		s.cut = 0
	elseif phase == "active" or phase == "recovery" then
		s.cut = (s.cut or 0) + dt
	end
	s.blowing = phase
	return if phase == "windup" then math.min(s.wind - 0.3, -0.07) elseif phase == "active" or phase == "recovery" then s.cut else nil
end

local function readInput(char: Model, human: Humanoid, near: boolean)
	local dir = human.MoveDirection
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local function key(code: Enum.KeyCode): boolean
		return not typing and UserInputService:IsKeyDown(code)
	end
	local function pad(code: Enum.KeyCode): boolean
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code)
	end
	local up = key(Enum.KeyCode.Space) or pad(Enum.KeyCode.ButtonA) or touched.up
	local down = key(Enum.KeyCode.C) or pad(Enum.KeyCode.ButtonB) or touched.down
	if dir.Magnitude < 0.1 then
		strongLatch = false
	end
	input.strong = key(Enum.KeyCode.LeftControl) or strongLatch
	input.down = down
	-- forward goes where you look, sideways stays level
	local look = workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local forward = if flat.Magnitude > 0.01 then dir:Dot(flat.Unit) else 0
	local y = look.Y * forward
	local top = move.riding or near
	if top and y > -M.Slip then
		y = 0
	end
	local side = dir * math.sqrt(math.max(0, 1 - y * y))
	y += (if up and not top then 1 else 0) - (if down then 1 else 0)
	local v = Vector3.new(side.X, y, side.Z)
	if v.Magnitude > 1 then
		v = v.Unit
	end
	input.x, input.y, input.z = v.X, v.Y, v.Z
	input.kick, kickAsked = kickAsked, false
	-- a blow goes where you look, not to where the body happens to lie
	if striking(char) then
		input.strike, input.tip = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	else
		input.strike = nil
	end
end

---------------------------------------------------------------------- hands at a find

local function reachFor(prompt: ProximityPrompt)
	local d, finds = driver, workspace:FindFirstChild("DiveFinds")
	if not d or not finds or not prompt:IsDescendantOf(finds) then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	local kind = model and Sites.Kinds[model:GetAttribute("DiveFind")]
	if model and kind then
		local pivot, hand = model:GetPivot(), kind.hand or { 0, M.Take.Hand, 0 }
		local at = pivot * Vector3.new(hand[1], hand[2], hand[3])
		taking = { at = at, yaw = Move.facing(d.root.Position, at, move.yaw, if hand.front then pivot.LookVector else nil) }
	end
end

-- The body holds still while the hands work and shows for a moment what they brought up. Whoever swims on is let go at once.
local function stepTaking(dt: number, from: Vector3)
	input.take, input.lift = nil, nil
	local t = taking
	if not t then
		return
	end
	if t.got then
		t.got += dt
	end
	local lift = math.clamp((t.got or 0) / M.Take.Lift, 0, 1)
	if input.x * input.x + input.y * input.y + input.z * input.z > 0.02 or input.kick or (t.got or 0) > M.Take.Lift + M.Take.Hold then
		taking = nil
		return
	end
	Move.take(move, input, from, t.at, t.yaw, lift)
end

---------------------------------------------------------------------- hauling out

-- How much the player wants to go on over the edge: 0..1.
local function onward(human: Humanoid): number
	return math.clamp(human.MoveDirection:Dot(Vector3.new(-math.sin(move.yaw), 0, -math.cos(move.yaw))) * 1.5, 0, 1)
end

local function stepClimb(dt: number)
	local d = driver
	if not d then
		return
	end
	local s = Edge.step(dt, onward(d.human))
	local v = s.way * s.speed
	d.root.CFrame = s.root + v * -dt -- (the step of the physics still to come brings it there)
	d.force.VectorVelocity = v
	d.root.AssemblyLinearVelocity = v
	steady(d.human, d.root, Vector3.zero, dt)
	if s.done then
		move.yaw, move.pitch, move.roll = math.atan2(-s.way.X, -s.way.Z), s.lean, 0
		leave()
		d.root.AssemblyLinearVelocity = v
	end
end

---------------------------------------------------------------------- in from a run

-- Off an edge at a sprint, deep water ahead: the body stretches out before it is in.
local function stepAir(dt: number, human: Humanoid, root: BasePart)
	local v = root.AssemblyLinearVelocity
	local over = math.sqrt(v.X * v.X + v.Z * v.Z)
	local high = root.Position.Y - 0.5 - env.surface
	local far: number? = nil
	if over > EDGE.FlatSpeed and high > 0 and high < EDGE.FlatHigh and rested <= 0 and env.surface - env.floor > FLAT.Deep and human.FloorMaterial == Enum.Material.Air then
		local p = parkour()
		if not (p and p.state) and not workspace:Raycast(root.Position, Vector3.new(0, -high - 1, 0), rays) then -- (no quay and no deck below)
			far = high
		end
	end
	Edge.air(dt, far, -v.Y, over)
end

local function stepDive(dt: number)
	local d = driver :: any
	local v, lie, over = Edge.sink(dt, env.surface - d.root.Position.Y)
	d.force.VectorVelocity = v
	d.turn.CFrame = CFrame.Angles(0, move.yaw, 0) * CFrame.Angles(-lie, 0, 0)
	steady(d.human, d.root, v, dt)
	if over then
		move.pitch, move.vx, move.vy, move.vz = lie, v.X, v.Y, v.Z
	end
end

---------------------------------------------------------------------- the frame

-- [ElysiumNoFlash] Under water the whole sky goes and a wall of fog comes. An eye on the waterline got that with every wave: the sun, the trees and the water blinked.
-- So the eye keeps to one side: over the water while the swimmer's mouth is out of it, under it while it is not. Who turns the view far up or down goes across once and stays there.
-- Over = studs kept from the water; Turn = studs the eye must hang below (above) a swimmer's body to go across, and where it comes back; Wade = the same for everybody else, in studs across the water;
-- Slack = studs across before the water counts as the other side; Most = studs the eye is moved at most; Ease = per second.
local EYE = { Over = 0.6, Turn = { 5, 3.5 }, Wade = { 3, -1.5 }, Slack = 0.3, Most = 9, Ease = 12 }
local drowned, lift, crossed = false, 0, false
local function across(dt: number, water: number, p: Vector3): boolean
	local camera = workspace.CurrentCamera
	local own, want = camera.CameraType == Enum.CameraType.Custom, 0
	if own then
		local home = if view.under then -1 else 1
		local high = if driver then (p.Y - driver.root.Position.Y) * home else (p.Y - water) * home
		local edge = if driver then EYE.Turn else EYE.Wade
		if crossed then
			crossed = high < -edge[2]
		else
			crossed = high < -edge[1] and (p.Y - water) * home < 0
		end
		local side = if crossed then -home else home
		want = math.min(math.max(EYE.Over - (p.Y - water) * side, 0), EYE.Most) * side
		if math.abs(p.Y - water) > 1e4 then want = 0 end -- no water here
	end
	lift += (want - lift) * (1 - math.exp(-dt * EYE.Ease))
	if own and math.abs(lift) > 0.01 then
		camera.CFrame += Vector3.new(0, lift, 0)
		p += Vector3.new(0, lift, 0)
	end
	drowned = water - p.Y > (if drowned then -EYE.Slack else EYE.Slack)
	return drowned
end

local function eye(dt: number, now: number)
	local p = workspace.CurrentCamera.CFrame.Position
	local under, depth = false, 0
	Sea.into(player, p)
	local pool = Sea.pool() -- [ElysiumMines]
	if pool then
		Look.step(dt, across(dt, pool, p), math.max(0, pool - p.Y), now, true)
		Scene.step(dt, now, false)
		return
	end
	local below = Sea.below()
	if below then
		if Sea.covers(p.X, p.Z) then
			depth = Sea.level(p.X, p.Z, now) - p.Y
			under = across(dt, Sea.height(p.X, p.Z, now), p)
		end
		local own = Theme.Sea[below]
		Look.step(dt, under, math.max(0, depth), now, true, own and own.deep)
		Scene.step(dt, now, false)
		return
	end
	if Sea.covers(p.X, p.Z) then
		depth = Sea.level(p.X, p.Z, now) - p.Y
		local site = Sites.near(p.X, p.Z, 0)
		under = across(dt, Sea.height(p.X, p.Z, now), p) and not (site ~= nil and Sites.air(site, p.X, p.Y, p.Z))
	end
	if not Sea.covers(p.X, p.Z) then across(dt, -1e5, p) end -- over land: let go of the eye
	Look.step(dt, under, math.max(0, depth), now)
	Scene.step(dt, now, under)
end

local function heldBy(site: any, now: number): string?
	if not site or not site.guard then
		return nil
	end
	local all, mine = ReplicatedStorage:GetAttribute("DiveOpen_" .. site.guard), player:GetAttribute("DivePass_" .. site.guard)
	if (type(all) == "number" and all > now) or (type(mine) == "number" and mine > now) then
		return nil
	end
	return site.guard
end

-- Her blow has gone by: the water throws whoever it struck outward, over and over.
local function throw(x: number, z: number)
	local d = driver
	if not d then
		return
	end
	local away = (d.root.Position - Vector3.new(x, d.root.Position.Y, z))
	local to = if away.Magnitude > 1 then away.Unit * GUARD.Shove else Vector3.new(GUARD.Shove, 0, 0)
	thrown.x, thrown.z, thrown.at = to.X, to.Z, SeaClock.now()
	move.tumble = GUARD.ShoveSeconds
end

local function groundAt(x: number, z: number): number
	local bed = Sea.bed(x, z)
	return if Sea.pool() then bed else Sites.floor(x, z, bed)
end

local function water(p: Vector3, now: number)
	local x, z = p.X, p.Z
	if not Sea.below() then -- hills rise quickly under who swims over them: asked every frame
		env.floor = groundAt(x, z)
	end
	env.y = p.Y
	env.surface = Sea.height(x, z, now)
	-- how steep the water stands, over a body's length each way
	local sx = (Sea.height(x + 6, z, now) - Sea.height(x - 6, z, now)) / 12
	local sz = (Sea.height(x, z + 6, now) - Sea.height(x, z - 6, now)) / 12
	env.slope = math.sqrt(sx * sx + sz * sz)
	local k = 1 / math.max(env.slope, 1e-3)
	env.slopeX, env.slopeZ = -sx * k, -sz * k
end

local lastAt, FAR = Vector3.zero, 40 -- where the body was a frame ago; nobody swims this far in one

local function siteNear(p: Vector3, reach: number): any -- a mine may lie under a sunken place, whose air and floor are not its own
	return if Sea.pool() or Sea.below() then nil else Sites.near(p.X, p.Z, reach)
end

local function slowWater(p: Vector3, now: number, char: Model)
	env.level = Sea.level(p.X, p.Z, now)
	env.cx, env.cz = Sea.current(p.X, p.Z, now)
	if Sea.below() then -- what is known of the ground down there is coarse: the islands themselves are asked
		rays.FilterDescendantsInstances = { char }
		local ground = workspace:Raycast(p, Vector3.new(0, -60, 0), rays)
		env.floor = math.max(Sea.bed(p.X, p.Z), if ground then ground.Position.Y else -math.huge)
	else
		env.floor = groundAt(p.X, p.Z)
	end
	env.load = tonumber(char:GetAttribute("CarryShare")) or 0
	env.armour = player:GetAttribute("CardSwimInIron") and 0 or tonumber(char:GetAttribute("GearArmor")) or 0 -- [ElysiumJobPerks]
	env.stone = char:GetAttribute("DiveStone") == true
	ruleEnv.region = Sea.region(p.X, p.Z)
	local hour = game:GetService("Lighting").ClockTime
	ruleEnv.night = not Sea.below() and (hour < 6 or hour > 18.5)
end

local function feel(dt: number, p: Vector3, up: Vector3, wet: boolean)
	local site = siteNear(p, 80)
	local mouth = p + up * M.Head
	ruleEnv.wet = wet
	ruleEnv.under = wet and mouth.Y < env.surface - M.Gulp and not (site and Sites.air(site, mouth.X, mouth.Y, mouth.Z))
	ruleEnv.depth = if wet then math.max(0, env.level - p.Y) else 0
	ruleEnv.effort = if not wet then 0 elseif move.mode == "strong" or move.mode == "crawl" then 2 elseif move.mode == "under" or move.mode == "breast" then 1 else 0
	ruleEnv.extra = math.max(0, view.taken - Config.Given.Finds)
	Rules.step(rules, ruleEnv, dt) -- the server's own step decides; this one only keeps the bar moving between its words
	view.under, view.depth, view.breath, view.full = ruleEnv.under, ruleEnv.depth, rules.breath, Rules.full(rules)
	view.cold, view.squeezed, view.mode, view.byShip, view.rules = rules.cold, rules.squeezed, move.mode, ruleEnv.byShip, rules
	local spare = Config.Breath.Turn
	local need = Rules.way(rules, ruleEnv) * spare.Share + spare.Spare
	local out = rules.breath < need * (if view.turn then 1.15 else 1) and rules.breath < view.full * 0.98 -- once said it stays until there is clearly enough again
	local human = driver and driver.human
	view.broken = human ~= nil and rules.squeezed > Config.Pressure.HurtFrom and human.Health / math.max(human.MaxHealth, 1) < Rules.pain(rules, ruleEnv) * spare.Share + spare.Health
	view.turn = ruleEnv.under and (out or view.broken)
	env.speed, env.extra = Rules.speed(rules), ruleEnv.extra
end

function Client.isSwimming(): boolean
	return driver ~= nil
end

function Client.reaching(): boolean
	return taking ~= nil
end

function Client.step(dt: number)
	local now = SeaClock.now()
	eye(dt, now)
	rested = math.max(0, rested - dt)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if Film.running() then
		if root and human and human.Health > 0 then
			Film.step(dt, root)
		else
			Film.stop()
		end
		return
	end
	if not char or not human or not root or human.Health <= 0 or human.Sit or root.Anchored then
		leave()
		Edge.clear()
		Hud.step(dt, view)
		return
	end
	if climbing then
		stepClimb(dt)
		return
	end
	local p = root.Position
	Sea.into(player, p)
	if not Sea.covers(p.X, p.Z) then -- [ElysiumMines] false in a dry mine as well
		leave()
		Edge.air(dt, nil, 0, 0)
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		return
	end
	water(p, now)
	slow -= dt
	if slow <= 0 or (p - lastAt).Magnitude > FAR then -- carried to the other copy of a way: its depth and floor at once, or the chest feels a thousand studs for a moment
		slow = 0.2
		slowWater(p, now, char)
		rays.FilterDescendantsInstances = { char }
	end
	lastAt = p
	if not driver then
		local feet = p.Y - root.Size.Y / 2 - human.HipHeight
		local sunk = env.surface - feet > M.Enter
		if not sunk and Sea.pool() and human:GetState() == Enum.HumanoidStateType.Swimming then -- the still water of a mine carries a body higher than the sea: here it counts how deep the water is
			local under = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
			sunk = not under or env.surface - under.Position.Y > M.Enter + 0.5
		end
		if sunk then -- over a stone just under the surface the feet must be given time to find it, or the water takes the body back at once, for ever
			local stone = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
			if stone and env.surface - stone.Position.Y < M.Leave then sunk = false end
		end
		if rested <= 0 and sunk and p.Y < env.surface + 1 then
			enter(human, root, env.surface)
		else
			stepAir(dt, human, root)
		end
		feel(dt, p, Vector3.yAxis, false)
		Hud.step(dt, view)
		jumpAsked = false
		return
	end
	local d = driver :: any
	local ground = workspace:Raycast(p, Vector3.new(0, -9, 0), rays)
	if ground then
		env.floor = math.max(env.floor, ground.Position.Y)
	end
	shallow = if ground and env.surface - ground.Position.Y < M.Leave then shallow + dt else 0
	if shallow > M.Shore or shallow > 0 and env.level - env.floor < M.Leave then
		shallow = 0
		leave()
		return
	end
	if human:GetState() ~= Enum.HumanoidStateType.Physics then
		human:ChangeState(Enum.HumanoidStateType.Physics)
	end

	if Edge.diving() then
		stepDive(dt)
		jumpAsked, kickAsked = false, false
		feel(dt, p, root.CFrame.UpVector, true)
		Hud.step(dt, view)
		return
	end

	local top = env.surface - p.Y < M.Float + 2.2
	local site = siteNear(p, 80)
	view.held = heldBy(site, now)
	local left = math.max(0, 1 - (now - thrown.at) / GUARD.ShoveSeconds)
	env.hx, env.hz = thrown.x * left, thrown.z * left
	readInput(char, human, env.surface - p.Y < M.Float + 0.6)
	stepTaking(dt, p)
	if jumpAsked then
		jumpAsked = false
		if env.stone then
			remote:FireServer("stone")
			env.stone = false
		elseif top then
			local ledge = Edge.ledge(root, env.surface, move.yaw, rays)
			if ledge then
				Edge.climb(root, human, ledge, move, onward(human))
				climbing = true
				return
			elseif Scene.shipNear(p) then
				leave()
				rested = 0.4
				remote:FireServer("board")
				return
			end
		end
	end
	if input.kick and not top and move.kick <= 0 then
		if Rules.kick(rules) then
			remote:FireServer("kick")
		else
			input.kick = false
		end
	end
	local tumbling = move.tumble > 0
	local vx, vy, vz = Move.step(move, input, env, dt)
	if move.tumble > 0 and not tumbling then
		Rules.tumbled(rules)
		remote:FireServer("tumble")
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 1)
	end
	if move.out then
		rested = 0.35
		Scene.splash(Vector3.new(p.X, env.surface, p.Z), 0.8)
		leave(Vector3.new(vx, vy, vz))
		feel(dt, p, Vector3.yAxis, false)
		return
	end
	d.force.VectorVelocity = Vector3.new(vx, vy, vz)
	d.turn.CFrame = CFrame.Angles(0, move.yaw, 0) * CFrame.Angles(-move.pitch, 0, 0) * CFrame.Angles(0, move.roll, 0)
	steady(human, root, Vector3.new(vx, vy, vz), dt)
	feel(dt, p, root.CFrame.UpVector, true)
	Hud.step(dt, view)
end

---------------------------------------------------------------------- how a swimmer looks, yours and everybody else's

type Seen = { pose: any, phase: number, turn: number, yaw: number, mode: string, at: number }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any
local poseInput = { mode = "tread", phase = 0, speed = 0, turn = 0, strain = 0, stone = false, given = nil :: any, lift = nil :: number? }

-- Others only send where their body is and how it lies: the stroke is read from that.
local function guess(root: BasePart, surface: number, stone: boolean): string
	local v = root.AssemblyLinearVelocity
	local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
	if surface - root.Position.Y < M.Float + 2.2 then
		return if flat < 3 then "tread" elseif flat > (M.Surface + M.Crawl) / 2 then "crawl" else "breast"
	end
	if stone then
		return "sink"
	end
	if v.Y < -Config.Sack.Fall and flat < Config.Sack.Still then
		return "sink"
	end
	local speed = v.Magnitude
	return if speed < 4 then "glide" elseif speed > (M.Under + M.Strong) / 2 then "strong" else "under"
end

function Client.pose(char: Model, root: BasePart, dt: number): any
	local own = char == player.Character
	if own and Film.running() then
		Sack.drop(char)
		return Film.pose(dt)
	end
	local given = own and Edge.pose() or nil -- at the edge of the water WaterEdge has the word
	if own and not driver and not given or not own and char:GetAttribute("SeaSwim") ~= true then -- your own body needs no word from the server
		Sack.hang(char, false, dt)
		return nil
	end
	local s = seen[char]
	if not s then
		s = { pose = Pose.new(), phase = 0, turn = 0, yaw = 0, mode = "tread", at = 0 }
		seen[char] = s
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	if own then
		s.mode, s.phase = move.mode, move.phase
		poseInput.given, poseInput.lift = given, input.lift
		poseInput.strain = if view.under then math.clamp(1 - view.breath / view.full / Config.Breath.Low, 0, 1) else 0
	else
		s.at -= dt
		if s.at <= 0 then -- a few times a second: strokes do not flicker
			s.at = 0.25
			s.mode = guess(root, Sea.height(root.Position.X, root.Position.Z, SeaClock.now()), char:GetAttribute("DiveStone") == true)
		end
		if char:GetAttribute("Swim") == "under" and striking(char) then
			s.mode, s.at = "fight", 0
		end
		s.phase = (s.phase + ((M.Cycle :: any)[s.mode] or 0.35) * dt) % 1
		poseInput.given, poseInput.strain, poseInput.lift = nil, 0, nil
	end
	local _, yaw = root.CFrame:ToOrientation()
	local rate = ((yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi) / math.max(dt, 1e-3)
	s.yaw = yaw
	s.turn += (math.clamp(rate / 2.5, -1, 1) - s.turn) * (1 - math.exp(-5 * dt))
	local stone = char:GetAttribute("DiveStone") == true
	local falling = s.mode == "sink" and not stone and not given
	local laden = falling and (tonumber(char:GetAttribute("CarryShare")) or 0) > Config.Sack.From
	Sack.hang(char, laden, dt)
	poseInput.mode = if falling and not laden then "tread" else s.mode -- plate alone pulls no arm down
	poseInput.phase, poseInput.speed, poseInput.turn, poseInput.stone = s.phase, speed, s.turn, stone
	poseInput.blow = if s.mode == "fight" then blowOf(s, char, dt) else nil
	return Pose.update(s.pose, dt, poseInput)
end

-- After every joint has its pose: hands on the edge, the foot over it, and the lying that the root no longer shows. Your own body only.
function Client.plant(char: Model, root: BasePart, joints: { [string]: any }, loco: any, dt: number)
	if char == player.Character and not Film.running() then
		Edge.plant(dt, root, joints, loco, driver ~= nil)
	end
end

---------------------------------------------------------------------- start

local function film(which: string)
	local char = player.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	local root = human and human.RootPart
	if char and human and root and not human.Sit and human.Health > 0 then
		leave()
		hold(true)
		Film.start(which, char, root, SeaClock.now(), function()
			remote:FireServer("filmed")
			hold(false)
		end)
	end
end

local function heard(what: string, a: any, ...: any)
	if what == "state" then
		rules.breath, rules.cold, rules.greased, rules.wort, rules.vigor = a.breath, a.cold, a.greased, a.wort, a.vigor
		rules.lungs = a.lungs -- [ElysiumAbilities]
		rules.hardy = a.hardy -- [ElysiumCards]
		rules.still = a.still -- [ElysiumJobPerks]
		ruleEnv.kit, ruleEnv.byShip = a.kit, a.byShip
		ruleEnv.breath, ruleEnv.cold, ruleEnv.press = a.boons[1], a.boons[2], a.boons[3]
		view.taken, view.heed = a.taken, a.heed
		Scene.kit(a.kit)
	elseif what == "film" then
		film(a)
	elseif what == "comes" then
		local seconds = ...
		Hud.warn(("%s comes. Swim!"):format(a))
		Look.shadow(seconds or GUARD.Warns)
	elseif what == "thrown" then
		throw(a, (...))
	elseif what == "bite" then
		Hud.warn("It let go. This time.")
	end
end

function Client.start()
	remote = ReplicatedStorage:WaitForChild("DiveRemote") :: RemoteEvent
	remote.OnClientEvent:Connect(heard)
	Look.start()
	Scene.start()
	Sack.start()
	Hud.start({
		up = function(on: boolean)
			touched.up = on
			jumpAsked = jumpAsked or on
		end,
		down = function(on: boolean)
			touched.down = on
		end,
		strong = function()
			strongLatch = not strongLatch
		end,
		kick = function()
			kickAsked = true
		end,
	})
	UserInputService.InputBegan:Connect(function(key, processed)
		if Film.running() and (key.KeyCode == Enum.KeyCode.Backspace or key.KeyCode == Enum.KeyCode.ButtonB or key.UserInputType == Enum.UserInputType.Touch) then
			Film.stop()
			return
		end
		if processed or not driver then
			return
		end
		local code = key.KeyCode
		if code == Enum.KeyCode.Q or code == Enum.KeyCode.ButtonX and view.under then
			kickAsked = true
		elseif code == Enum.KeyCode.Space or code == Enum.KeyCode.ButtonA then
			jumpAsked = true -- while the body is held Space comes as a key, not as JumpRequest
		elseif code == Enum.KeyCode.ButtonL3 then
			strongLatch = not strongLatch
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(reachFor)
	ProximityPromptService.PromptTriggered:Connect(function()
		if taking then
			taking.got = taking.got or 0
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function()
		task.defer(function() -- a finished hold ends too: what it brought up is still shown
			if taking and not taking.got then
				taking = nil
			end
		end)
	end)
	player.CharacterRemoving:Connect(function()
		driver, climbing, taking = nil, false, nil
		Edge.clear()
		view.swimming, view.under, view.taken = false, false, 0
		hold(false)
	end)
end

return Client
