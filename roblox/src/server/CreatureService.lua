--!strict
-- Purpose: creatures with a body of their own (CreatureData): makes them, lets them think, carries them through a leap or a fall, takes them away.
-- Dependencies: CreatureData, CreatureVisuals, CreatureMinds, CreatureSleepers, CombatServer (ServerStorage.CombatNPC, .CreatureStruck: every blow goes through it).
-- Public: start(), spawn(kind, position, { calm?, facing? }?) -> model?, clear() -> number, count() -> number; ServerStorage.SpawnCreature:Invoke(kind, position, options).
--
-- Clients work out every pose themselves (CreatureClient). For that the model carries: Kind, Mode, At (server time the mode began), From and To (CFrame,
-- places of its origin: the spot on the ground under its middle), Span (seconds between them), Seed, and an ObjectValue Prey.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local DATA = require(ReplicatedStorage:WaitForChild("CreatureData")) :: any
local VISUALS = require(ReplicatedStorage:WaitForChild("CreatureVisuals")) :: any
local MINDS = require(script.Parent:WaitForChild("CreatureMinds")) :: any
local SLEEPERS = require(script.Parent:WaitForChild("CreatureSleepers")) :: any

local CFG = DATA.Service

export type Flight = { at: (seconds: number) -> CFrame, since: number, span: number, done: () -> () }
export type Beast = {
	kind: string, def: any, mind: any, model: Model, root: BasePart, hum: Humanoid, lift: CFrame,
	facing: AlignOrientation?, -- the large ones turn slowly, by this
	home: Vector3, calm: boolean, mode: string, since: number, prey: Model?, preyValue: ObjectValue,
	flight: Flight?, thinkAt: number, own: { [string]: any }, links: { RBXScriptConnection },
}

local CreatureService = {}
local beasts: { [Model]: Beast } = {}
local alive = 0
local seeds = 0
local folder: Instance? = nil

---------------------------------------------------------------------------
-- What a mind may do and ask
---------------------------------------------------------------------------
local World = {}

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

-- The ground under a point, looked for from `above` studs over it.
function World.ground(at: Vector3, above: number?): Vector3?
	local skip: { Instance } = { folder :: Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(skip, player.Character) end
	end
	rays.FilterDescendantsInstances = skip
	local up = above or 4
	local hit = workspace:Raycast(at + Vector3.new(0, up, 0), Vector3.new(0, -up - 60, 0), rays)
	return hit and hit.Position
end

-- Someone it can hunt: a player's character that stands.
function World.fair(char: Model?): BasePart?
	if not char or not char.Parent then return nil end
	local root, hum = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) or char:GetAttribute("CombatState") == "downed" then return nil end
	return root
end

function World.nearest(from: Vector3, within: number): (Model?, number)
	local best, least = nil, within
	for _, player in Players:GetPlayers() do
		local root = World.fair(player.Character)
		local far = if root then (root.Position - from).Magnitude else math.huge
		if far < least then best, least = player.Character, far end
	end
	return best, least
end

-- Everybody it can hunt within so many studs.
function World.around(from: Vector3, within: number): { Model }
	local found = {}
	for _, player in Players:GetPlayers() do
		local root = World.fair(player.Character)
		if root and (root.Position - from).Magnitude < within then table.insert(found, player.Character :: Model) end
	end
	return found
end

function World.combat(action: string, ...: any): any
	local hook = ServerStorage:FindFirstChild("CombatNPC")
	return if hook and hook:IsA("BindableFunction") then hook:Invoke(action, ...) else nil
end

-- The spot on the ground under it, and how it is turned.
function World.origin(b: Beast): CFrame
	return b.root.CFrame * b.lift:Inverse()
end

function World.show(b: Beast, mode: string, from: CFrame?, to: CFrame?, span: number?)
	b.mode, b.since = mode, os.clock()
	b.model:SetAttribute("From", from)
	b.model:SetAttribute("To", to)
	b.model:SetAttribute("Span", span)
	b.model:SetAttribute("At", workspace:GetServerTimeNow())
	b.model:SetAttribute("Mode", mode)
end

function World.after(b: Beast, char: Model?)
	b.prey = char
	if b.preyValue.Value ~= char then b.preyValue.Value = char end
end

function World.turn(b: Beast, to: Vector3)
	local at = b.root.Position
	local flat = Vector3.new(to.X, at.Y, to.Z)
	if (flat - at).Magnitude > 0.1 then b.root.CFrame = CFrame.lookAt(at, flat) end
end

-- Towards a spot, as fast as it is told. A large one turns first, and walks the way it looks.
function World.go(b: Beast, to: Vector3, speed: number)
	b.hum.WalkSpeed = speed
	local facing = b.facing
	if not facing then
		b.hum:MoveTo(to)
		return
	end
	local off = World.face(b, to)
	b.hum:Move(b.root.CFrame.LookVector * math.clamp(1.25 * math.cos(off), 0, 1))
end

function World.halt(b: Beast)
	if b.facing then b.hum:Move(Vector3.zero) else b.hum:MoveTo(b.root.Position) end
end

-- Turns a large one towards a spot, no faster than it can; returns the radians still to go (left is more).
function World.face(b: Beast, to: Vector3): number
	local facing, off = b.facing, b.root.CFrame:PointToObjectSpace(Vector3.new(to.X, b.root.Position.Y, to.Z))
	if off.Magnitude < 0.5 then return 0 end
	if facing then facing.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(to.X - b.root.Position.X, 0, to.Z - b.root.Position.Z)) end
	return math.atan2(-off.X, -off.Z)
end

-- It stays turned as it is.
function World.keep(b: Beast)
	if b.facing then b.facing.CFrame = b.root.CFrame.Rotation end
end

-- Another one, made by this one; it is handed over at once.
function World.bear(kind: string, at: CFrame): Beast?
	local model = CreatureService.spawn(kind, at.Position, { facing = at.LookVector })
	return model and beasts[model]
end

-- Out of the hands of physics: from now on it is where the service puts it. Or back again.
function World.carry(b: Beast, carried: boolean)
	b.hum.EvaluateStateMachine = not carried
	b.root.CanCollide = not carried
	b.root.Anchored = carried
	if not carried then b.root:SetNetworkOwner(nil) end
end

function World.fly(b: Beast, span: number, at: (seconds: number) -> CFrame, done: () -> ())
	World.carry(b, true)
	b.flight = { at = at, since = os.clock(), span = span, done = done }
end

---------------------------------------------------------------------------
-- One loop for all of them; it only runs while there are any
---------------------------------------------------------------------------
local beating: RBXScriptConnection? = nil

local function step()
	local now = os.clock()
	for _, b in beasts do
		if b.hum.Health > 0 and b.mind.beat then b.mind.beat(b, now) end
		local flight = b.flight
		if flight then
			local gone = now - flight.since
			b.root.CFrame = flight.at(math.min(gone, flight.span)) * b.lift
			if gone >= flight.span and b.flight == flight then
				b.flight = nil
				flight.done()
			end
		elseif now >= b.thinkAt and b.hum.Health > 0 then
			local _, near = World.nearest(b.root.Position, CFG.Far)
			b.thinkAt = now + 1 / (if near < CFG.Far then CFG.ThinkHz else CFG.FarHz)
			b.mind.think(b, now)
		end
	end
end

local function forget(model: Model)
	local b = beasts[model]
	if not b then return end
	beasts[model] = nil
	alive -= 1
	for _, link in b.links do link:Disconnect() end
	if b.mind.gone then b.mind.gone(b) end
	if alive == 0 and beating then
		beating:Disconnect()
		beating = nil
	end
end

local function turner(root: BasePart, speed: number): AlignOrientation
	local at = Instance.new("Attachment")
	at.Parent = root
	local facing = Instance.new("AlignOrientation")
	facing.Mode, facing.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, at
	facing.MaxTorque, facing.Responsiveness, facing.MaxAngularVelocity = math.huge, 12, speed
	facing.CFrame = root.CFrame.Rotation
	facing.Parent = root
	return facing
end

-- Its body for blades, seen from the middle of its root part; and how far the farthest of it is.
local function bodiesOf(def: any): ({ any }?, number)
	if not def.bodies then return nil, 0 end
	local down, list, size = Vector3.new(0, def.float + def.root.Y / 2, 0), {}, 0
	for _, body in def.bodies do
		table.insert(list, { from = body.from - down, to = body.to - down, radius = body.radius })
		size = math.max(size, (body.from - down).Magnitude, (body.to - down).Magnitude)
	end
	return list, size
end

local function build(kind: string, def: any): (Model, BasePart, Humanoid)
	local model = Instance.new("Model")
	model.Name = def.name
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "HumanoidRootPart", def.root, 1
	root.CanTouch, root.CastShadow = false, false
	root.Parent = model
	model.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth, hum.Health, hum.WalkSpeed, hum.HipHeight = def.health, def.health, def.stroll, def.float
	hum.DisplayName, hum.NameDisplayDistance, hum.HealthDisplayDistance = def.name, 40, 40
	hum.RequiresNeck, hum.BreakJointsOnDeath = false, false
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	hum.AutoRotate = def.turn == nil
	hum.Parent = model
	model:SetAttribute("Kind", kind)
	return model, root, hum
end

function CreatureService.spawn(kind: string, position: Vector3, options: { calm: boolean?, facing: Vector3? }?): Model?
	local def = DATA.Kinds[kind]
	local mind = def and MINDS[def.mind]
	if not (def and mind and folder) or alive >= CFG.Most then return nil end
	local ground = World.ground(position, 6) or position
	local model, root, hum = build(kind, def)
	local lift = CFrame.new(0, def.float + def.root.Y / 2, 0)
	local yaw = math.random() * 2 * math.pi
	local facing = options and options.facing
	local witness = if def.rooted and not facing then World.nearest(ground, CFG.Far) else nil
	if facing then
		yaw = math.atan2(-facing.X, -facing.Z)
	elseif witness then -- one that cannot turn has its front to who is there
		local to = ground - witness:GetPivot().Position
		yaw = math.atan2(to.X, to.Z)
	end
	root.CFrame = CFrame.new(ground) * CFrame.Angles(0, yaw, 0) * lift
	if def.sleepers then task.spawn(SLEEPERS.ready) end
	local preyValue = Instance.new("ObjectValue")
	preyValue.Name = "Prey"
	preyValue.Parent = model
	seeds += 1
	model:SetAttribute("Seed", seeds)
	local ok, err = pcall(VISUALS.attach, model, def.body)
	if not ok then
		model:Destroy()
		warn("CreatureService: " .. kind .. " has no body: " .. tostring(err))
		return nil
	end
	-- until a client moves them, the meshes stand where the model was made to stand: `height` studs over the ground
	local toOrigin = lift:Inverse() * CFrame.new(0, def.height or 0, 0)
	for _, weld in model:GetDescendants() do
		if weld:IsA("Weld") and weld.Part0 == root then weld.C0 = toOrigin * weld.C0 end
	end
	local turning = if def.turn then turner(root, def.turn) else nil
	model.Parent = folder
	if def.rooted then root.Anchored = true else root:SetNetworkOwner(nil) end
	local bodies, size = bodiesOf(def)
	local far = 0
	for _, attack in def.attacks do far = math.max(far, attack.reach[2]) end
	if not World.combat("register", model, { creature = kind, strikes = kind, walkSpeed = def.speed, hit = def.hit, bodies = bodies, size = size, weapon = { Creature = true, Reach = far } }) then
		model:Destroy()
		warn("CreatureService: CombatServer does not know the hook CombatNPC")
		return nil
	end
	hum.WalkSpeed = def.stroll
	local b: Beast = {
		kind = kind, def = def, mind = mind, model = model, root = root, hum = hum, lift = lift, facing = turning,
		home = ground, calm = options ~= nil and options.calm == true, mode = "roam", since = os.clock(), prey = nil, preyValue = preyValue,
		flight = nil, thinkAt = 0, own = {}, links = {},
	}
	beasts[model] = b
	alive += 1
	table.insert(b.links, hum.Died:Connect(function()
		mind.died(b)
		task.delay(CFG.Remains + (def.remains or 0), function() model:Destroy() end)
	end))
	table.insert(b.links, hum.HealthChanged:Connect(function(health)
		if health <= 0 then hum.EvaluateStateMachine = true end -- one that is carried would never notice that it died
	end))
	table.insert(b.links, model.AncestryChanged:Connect(function(_, parent)
		if not parent then forget(model) end
	end))
	World.show(b, "roam")
	CollectionService:AddTag(model, "Creature") -- last, so whoever listens finds it whole
	if not beating then beating = RunService.Heartbeat:Connect(step) end
	return model
end

function CreatureService.clear(): number
	local n = alive
	for model in table.clone(beasts) do model:Destroy() end
	return n
end

function CreatureService.count(): number
	return alive
end

function CreatureService.start()
	folder = workspace:FindFirstChild("Creatures") -- the animals of HuntingService live there too
	if not folder then
		local made = Instance.new("Folder")
		made.Name, made.Parent = "Creatures", workspace
		folder = made
	end
	MINDS.start(World)
	local struck = ServerStorage:WaitForChild("CreatureStruck") :: BindableEvent
	struck.Event:Connect(function(model: Model, target: Model, attack: string, result: string)
		local b = beasts[model]
		if b and b.hum.Health > 0 and b.mind.struck then b.mind.struck(b, target, attack, result) end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "SpawnCreature"
	hook.OnInvoke = CreatureService.spawn
	hook.Parent = ServerStorage
end

return CreatureService
