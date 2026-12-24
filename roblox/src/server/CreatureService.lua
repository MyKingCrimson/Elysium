--!strict
-- Purpose: creatures with a body of their own (CreatureData): makes them, lets them think, carries them through a leap or a fall, takes them away.
-- Dependencies: CreatureData, CreatureVisuals, CreatureMinds, CombatServer (ServerStorage.CombatNPC, .CreatureStruck: every blow goes through it).
-- Public: start(), spawn(kind, position, { calm? }?) -> model?, clear() -> number, count() -> number; ServerStorage.SpawnCreature:Invoke(kind, position, options).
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

local CFG = DATA.Service

export type Flight = { at: (seconds: number) -> CFrame, since: number, span: number, done: () -> () }
export type Beast = {
	kind: string, def: any, mind: any, model: Model, root: BasePart, hum: Humanoid, lift: CFrame,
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
	hum.Parent = model
	model:SetAttribute("Kind", kind)
	return model, root, hum
end

function CreatureService.spawn(kind: string, position: Vector3, options: { calm: boolean? }?): Model?
	local def = DATA.Kinds[kind]
	local mind = def and MINDS[def.mind]
	if not (def and mind and folder) or alive >= CFG.Most then return nil end
	local ground = World.ground(position, 6) or position
	local model, root, hum = build(kind, def)
	local lift = CFrame.new(0, def.float + def.root.Y / 2, 0)
	root.CFrame = CFrame.new(ground) * CFrame.Angles(0, math.random() * 2 * math.pi, 0) * lift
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
	model.Parent = folder
	root:SetNetworkOwner(nil)
	if not World.combat("register", model, { creature = kind, strikes = kind, walkSpeed = def.speed, hit = def.hit, weapon = { Creature = true, Reach = def.root.Z } }) then
		model:Destroy()
		warn("CreatureService: CombatServer does not know the hook CombatNPC")
		return nil
	end
	hum.WalkSpeed = def.stroll
	local b: Beast = {
		kind = kind, def = def, mind = mind, model = model, root = root, hum = hum, lift = lift,
		home = ground, calm = options ~= nil and options.calm == true, mode = "roam", since = os.clock(), prey = nil, preyValue = preyValue,
		flight = nil, thinkAt = 0, own = {}, links = {},
	}
	beasts[model] = b
	alive += 1
	table.insert(b.links, hum.Died:Connect(function()
		mind.died(b)
		task.delay(CFG.Remains, function() model:Destroy() end)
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
