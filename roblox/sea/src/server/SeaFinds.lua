--!strict
-- Purpose: what the sea leaves on the bared reef at low water: chests, coins, coral, clams. First hand takes it.
-- Dependencies: SeaService, Sea, SeaConfig, ElysiumTheme, ServerStorage.GiveItem (GameServer).
-- Public: start(), spawnAt(position, kindId?) -> boolean (F2 menu), wash(x, z) (a ship lost there: wreckage at the next low water), clear(), count().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SeaService = require((script.Parent :: any):WaitForChild("SeaService"))

local SeaFinds = {}

type Kind = { id: string, name: string, w: number, items: { any } }
local FINDS = Config.Finds
local rng = Random.new()
local folder: Folder
local alive: { [Model]: boolean } = {}
local lost: { { x: number, z: number } } = {} -- ships taken since the last low water

local function pickKind(id: string?): Kind
	local total = 0
	for _, kind in FINDS.Kinds do
		if kind.id == id then
			return kind :: any
		end
		total += kind.w
	end
	local at = rng:NextNumber(0, total)
	for _, kind in FINDS.Kinds do
		at -= kind.w
		if at <= 0 then
			return kind :: any
		end
	end
	return FINDS.Kinds[1] :: any
end

local function part(model: Model, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, offset, color, material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Half sunk in the sand and leaning, as the sea laid them down. The first part carries the prompt.
local LOOKS: { [string]: (Model, CFrame) -> () } = {
	sea_chest = function(model, at)
		local tone = Theme.Sea.Finds
		local lean = at * CFrame.Angles(0.18, 0, -0.22)
		part(model, Vector3.new(3.4, 1.8, 2.1), lean * CFrame.new(0, 0.35, 0), tone.Wood, Enum.Material.WoodPlanks)
		part(model, Vector3.new(3.5, 0.7, 2.2), lean * CFrame.new(0, 1.5, -0.25) * CFrame.Angles(-0.35, 0, 0), tone.Wood, Enum.Material.WoodPlanks)
		part(model, Vector3.new(0.35, 1.9, 2.25), lean * CFrame.new(0.9, 0.35, 0), tone.Metal, Enum.Material.Metal)
	end,
	barrel = function(model, at)
		local tone = Theme.Sea.Finds
		local lean = at * CFrame.Angles(0, 0, 0.35)
		part(model, Vector3.new(3, 2.2, 2.2), lean * CFrame.new(0, 0.5, 0), tone.Wood, Enum.Material.WoodPlanks, Enum.PartType.Cylinder)
		part(model, Vector3.new(0.3, 2.34, 2.34), lean * CFrame.new(0.9, 0.5, 0), tone.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	end,
	coins = function(model, at)
		local tone = Theme.Sea.Finds
		for i = 1, 5 do
			local a = i * 2.4
			part(model, Vector3.new(0.12, 0.55, 0.55), at * CFrame.new(math.cos(a) * 0.28 * i, 0.12, math.sin(a) * 0.28 * i) * CFrame.Angles(0, a, 1.35), tone.Gold, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end,
	coral = function(model, at)
		local tone = Theme.Sea.Finds
		for i = 1, 5 do
			local a = i * 1.26
			local tall = 1.2 + (i % 3) * 0.6
			part(model, Vector3.new(0.35, tall, 0.35), at * CFrame.Angles(math.cos(a) * 0.45, 0, math.sin(a) * 0.45) * CFrame.new(0, tall / 2, 0), tone.Coral, Enum.Material.Slate)
		end
	end,
	pearl = function(model, at)
		local tone = Theme.Sea.Finds
		part(model, Vector3.new(2.6, 0.7, 2), at * CFrame.new(0, 0.25, 0), tone.Shell, Enum.Material.Slate)
		part(model, Vector3.new(2.6, 0.6, 2), at * CFrame.new(0, 1.05, -0.7) * CFrame.Angles(-0.7, 0, 0), tone.Shell, Enum.Material.Slate)
		part(model, Vector3.new(0.8, 0.8, 0.8), at * CFrame.new(0, 0.85, 0.15), tone.Pearl, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end,
}

local function take(model: Model)
	alive[model] = nil
	model:Destroy()
end

local function give(player: Player, model: Model, kind: Kind)
	if not alive[model] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > FINDS.Reach + 5 then
		return
	end
	local hook = ServerStorage:FindFirstChild("GiveItem")
	if not hook or not hook:IsA("BindableFunction") then
		return
	end
	alive[model] = nil -- claimed before anything can yield: nobody gets it twice
	local took = false
	for _, item in kind.items do
		local count = rng:NextInteger(item[2], item[3])
		local ok, left = pcall(hook.Invoke, hook, player, item[1], count)
		took = took or (ok and (tonumber(left) or 0) < count)
	end
	if took then
		model:Destroy()
	else
		alive[model] = true -- a full pack: it stays where it is
	end
end

local function place(kind: Kind, position: Vector3)
	local model = Instance.new("Model")
	model.Name = kind.name
	model:SetAttribute("SeaFind", kind.id)
	LOOKS[kind.id](model, CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local first = model:FindFirstChildWhichIsA("BasePart") :: BasePart
	model.PrimaryPart = first
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", kind.name
	prompt.HoldDuration, prompt.MaxActivationDistance = FINDS.Hold, FINDS.Reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = first
	prompt.Triggered:Connect(function(player) -- goes with the model
		give(player, model, kind)
	end)
	alive[model] = true
	model.Parent = folder
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function ground(x: number, z: number): Vector3?
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -160, 0), params)
	return hit and hit.Position
end

-- Lays up to `left` finds on dry sand along a beach; side = where along the coast, -1..1, or nil for anywhere.
local function scatter(beach: any, left: number, side: number?, kindId: string?)
	local _, outX, outZ = Sea.shore(beach.x, beach.z)
	for _ = 1, FINDS.Search do
		local along = (if side then math.clamp(side + rng:NextNumber(-0.08, 0.08), -0.75, 0.75) else rng:NextNumber(-0.75, 0.75)) * beach.r
		local x, z = beach.x - outZ * along, beach.z + outX * along
		local toShore, ox, oz = Sea.shore(x, z)
		local out = rng:NextNumber(FINDS.Nearest, FINDS.Farthest) * beach.w - toShore
		local spot = ground(x + ox * out, z + oz * out)
		if spot and SeaService.isDry(spot + Vector3.new(0, 0.6, 0)) then
			place(pickKind(kindId), spot)
			left -= 1
			if left == 0 then
				return
			end
		end
	end
end

-- The sea brings a lost ship's goods to the tidal beach nearest to where she went down.
local function washUp()
	for _, wreck in lost do
		local best, least = Config.Beaches[1], math.huge
		for _, beach in Config.Beaches do
			local d = (beach.x - wreck.x) ^ 2 + (beach.z - wreck.z) ^ 2
			if d < least then
				best, least = beach, d
			end
		end
		local _, outX, outZ = Sea.shore(best.x, best.z)
		local side = ((wreck.z - best.z) * outX - (wreck.x - best.x) * outZ) / best.r
		scatter(best, FINDS.Wash.Chests, side, "sea_chest")
		scatter(best, FINDS.Wash.Barrels, side, "barrel")
		task.wait()
	end
	table.clear(lost)
end

local function spread()
	SeaFinds.clear()
	params.FilterDescendantsInstances = { folder }
	for _, beach in Config.Beaches do
		scatter(beach, FINDS.PerBeach)
		task.wait() -- one beach a frame
	end
	washUp()
end

function SeaFinds.wash(x: number, z: number)
	if #lost < FINDS.Wash.Ships then
		table.insert(lost, { x = x, z = z })
	end
end

function SeaFinds.clear()
	for model in alive do
		take(model)
	end
end

function SeaFinds.count(): number
	local n = 0
	for _ in alive do
		n += 1
	end
	return n
end

function SeaFinds.spawnAt(position: Vector3, kindId: string?): boolean
	params.FilterDescendantsInstances = { folder }
	local spot = ground(position.X, position.Z) or position
	place(pickKind(kindId), spot)
	return true
end

function SeaFinds.start()
	folder = Instance.new("Folder")
	folder.Name = "SeaFinds"
	folder.Parent = workspace
	SeaService.DryChanged:Connect(function(state: string, left: number)
		if state == "low" then
			spread()
		elseif state == "flood" then
			task.delay(left * 0.5, function() -- the water is over them by now
				local _, _, now = SeaClock.tide()
				if now ~= "low" then
					SeaFinds.clear()
				end
			end)
		end
	end)
end

return SeaFinds
