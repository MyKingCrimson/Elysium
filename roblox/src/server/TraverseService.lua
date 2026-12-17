--!strict
-- Purpose: checks every pole swing and grapple a client asks for and publishes it on the character so others can show it. Never moves anyone.
-- Dependencies: ReplicatedStorage.TraverseData; ServerStorage.CountItem (GameServer) for the hook item.
-- Public: TraverseService.start(), .clear(character), hook ServerStorage.SpawnTraverseCourse:Invoke(cframe) for the F2 menu.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))

local NET, POLE, GRAPPLE = Data.Net, Data.Pole, Data.Grapple

local WORLD_RAY_TRIES = 4 -- bodies in the way a sight ray will pass through before it gives up

local TraverseService = {}

type Record = { windowStart: number, sent: number, token: number, readyAt: number }

local records: { [Player]: Record } = {}
local refuseRemote: RemoteEvent
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true

local function recordOf(player: Player): Record
	local record = records[player]
	if not record then
		record = { windowStart = 0, sent = 0, token = 0, readyAt = 0 }
		records[player] = record
	end
	return record
end

local function rootOf(character: Model?): BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then return nil end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function phaseAllows(character: Model): boolean
	local phase = character:GetAttribute("CombatPhase")
	return phase == nil or NET.Phases[phase] == true
end

-- The nearest point of a flat bar's centre line to a position, or nil when the part is not a bar.
local function barPoint(part: BasePart, position: Vector3): Vector3?
	local size = part.Size
	local axis, half = part.CFrame.RightVector, size.X / 2
	if size.Y >= size.X and size.Y >= size.Z then
		axis, half = part.CFrame.UpVector, size.Y / 2
	elseif size.Z >= size.X then
		axis, half = part.CFrame.LookVector, size.Z / 2
	end
	if math.abs(axis.Y) > POLE.MaxTilt then return nil end
	local along = math.clamp((position - part.Position):Dot(axis), -half, half)
	return part.Position + axis * along
end

function TraverseService.clear(character: Model)
	local was = character:GetAttribute(NET.Attribute)
	if was == nil then return end
	character:SetAttribute(NET.Attribute, nil)
	character:SetAttribute(NET.Point, nil)
	CollectionService:RemoveTag(character, NET.Tag)
	local player = Players:GetPlayerFromCharacter(character)
	if player and was == "reel" then
		local readyAt = workspace:GetServerTimeNow() + GRAPPLE.Cooldown
		recordOf(player).readyAt = readyAt
		player:SetAttribute("CD_Grapple", readyAt)
	end
end

local function publish(character: Model, state: string, point: Vector3)
	character:SetAttribute(NET.Point, point)
	character:SetAttribute(NET.Attribute, state)
	CollectionService:AddTag(character, NET.Tag)
end

local function ownsHook(player: Player): boolean
	local hook = ServerStorage:FindFirstChild("CountItem")
	if not hook or not hook:IsA("BindableFunction") then return false end
	local ok, count = pcall(hook.Invoke, hook, player, GRAPPLE.Item)
	return ok and type(count) == "number" and count > 0
end

-- A ray that looks only at the fixed world: bodies, mounts and loose things in the way are passed through.
local function worldRay(origin: Vector3, direction: Vector3, params: RaycastParams): RaycastResult?
	local skipped: { Instance }? = nil
	local base = params.FilterDescendantsInstances
	local hit: RaycastResult? = nil
	for _ = 1, WORLD_RAY_TRIES do
		hit = workspace:Raycast(origin, direction, params)
		if not hit or hit.Instance.Anchored or hit.Instance:IsA("Terrain") then break end
		local list = skipped or table.clone(base)
		skipped = list
		-- a whole body when it is one (it has a Humanoid), else just the loose part: a model can also be the map itself
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		table.insert(list, if model and model:FindFirstChildOfClass("Humanoid") then model else hit.Instance)
		params.FilterDescendantsInstances = list
		hit = nil
	end
	if skipped then params.FilterDescendantsInstances = base end
	return hit
end

local function checkPole(root: BasePart, part: any): Vector3?
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part.Anchored or not CollectionService:HasTag(part, POLE.Tag) then return nil end
	local point = barPoint(part, root.Position)
	if not point or (point - root.Position).Magnitude > POLE.Arm + POLE.Server.Slack then return nil end
	return point
end

local function checkHook(player: Player, character: Model, root: BasePart, part: any, point: any): (Vector3?, string?)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or typeof(point) ~= "Vector3" then return nil, "bad request" end
	if point ~= point then return nil, "bad request" end
	if workspace:GetServerTimeNow() < recordOf(player).readyAt then return nil, "not ready" end
	if not ownsHook(player) then return nil, "no hook" end
	if not part:IsDescendantOf(workspace) or CollectionService:HasTag(part, GRAPPLE.NeverTag) then return nil, "no grip" end
	-- only the fixed world holds a hook: never a player, a horse, a creature or anything loose
	if not part.Anchored and not part:IsA("Terrain") then return nil, "no grip" end
	local distance = (point - root.Position).Magnitude
	if distance > GRAPPLE.Range + GRAPPLE.Server.Slack or distance < GRAPPLE.MinRange - 2 then return nil, "out of range" end
	if not part:IsA("Terrain") then
		local localPoint = part.CFrame:PointToObjectSpace(point)
		local half = part.Size / 2 + Vector3.one * GRAPPLE.Server.SightGap
		if math.abs(localPoint.X) > half.X or math.abs(localPoint.Y) > half.Y or math.abs(localPoint.Z) > half.Z then return nil, "bad request" end
	end
	sightParams.FilterDescendantsInstances = { character }
	-- the server sees the body a little behind where its player does: the sight line may also start where it is heading
	local ahead = root.Position + root.AssemblyLinearVelocity * GRAPPLE.Server.Lead
	for _, from in { root.Position, ahead } do
		local hit = worldRay(from, point - from, sightParams)
		if not hit or (hit.Position - point).Magnitude <= GRAPPLE.Server.SightGap then return point, nil end
	end
	return nil, "blocked"
end

local function onState(player: Player, state: any, part: any, point: any)
	local record = recordOf(player)
	local now = os.clock()
	if now - record.windowStart >= 1 then
		record.windowStart, record.sent = now, 0
	end
	record.sent += 1
	local character = player.Character
	if state == nil then
		-- letting go is always heard, however fast the requests came: a lost one would leave the body marked as swinging
		if character then TraverseService.clear(character) end
		return
	end
	local root = rootOf(character)
	if not character or not root then return end
	if record.sent > NET.MaxPerSecond then
		refuseRemote:FireClient(player, "too fast")
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
	if type(state) ~= "string" or not Data.States[state] then
		refuseRemote:FireClient(player, "bad request")
		return
	end
	if seated or not phaseAllows(character) then
		-- mid-attack, stunned or riding: said by name, so a refusal seen in a test can be told from a failed check
		refuseRemote:FireClient(player, "busy")
		return
	end
	local held = character:GetAttribute(NET.Attribute)
	local at: Vector3?
	local reason: string? = "refused"
	if state == "reel" then
		-- a new throw replaces whatever the body was marked with; the client only sends one after it let go
		if held ~= nil then TraverseService.clear(character) end
		at, reason = checkHook(player, character, root, part, point)
	elseif state == "perch" then
		if held == "swing" or held == "hang" then at = checkPole(root, part) end
	else
		if held == "reel" then TraverseService.clear(character) end
		at = checkPole(root, part)
	end
	if not at then
		-- nothing stays published for a move the client was told to stop
		if character:GetAttribute(NET.Attribute) ~= nil then TraverseService.clear(character) end
		refuseRemote:FireClient(player, reason or "refused")
		return
	end
	publish(character, state, at)
	record.token += 1
	if state == "reel" then
		-- a rope cannot be held for ever, whatever the client says
		local token = record.token
		task.delay(GRAPPLE.MaxTime + 1, function()
			if records[player] == record and record.token == token and player.Character == character then
				TraverseService.clear(character)
			end
		end)
	end
end

local function watch(player: Player)
	local function onCharacter(character: Model)
		character:GetAttributeChangedSignal("CombatPhase"):Connect(function()
			if not phaseAllows(character) and character:GetAttribute(NET.Attribute) ~= nil then
				TraverseService.clear(character)
				refuseRemote:FireClient(player, "interrupted")
			end
		end)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				TraverseService.clear(character)
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then task.spawn(onCharacter, player.Character) end
end

-- A short test course for the F2 menu: three bars at rising heights and two marked hook rings.
local function spawnCourse(origin: CFrame): Model
	local course = Instance.new("Model")
	course.Name = "TraverseCourse"
	local function block(name: string, size: Vector3, offset: CFrame, tag: string?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = origin * offset
		part.Anchored = true
		part.Material = Enum.Material.Wood
		part.Color = Color3.fromRGB(96, 74, 52)
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if tag then CollectionService:AddTag(part, tag) end
		part.Parent = course
		return part
	end
	for index = 1, 3 do
		local z = -14 * index
		local height = 9 + 3 * index
		block("Post", Vector3.new(1.2, height + 1, 1.2), CFrame.new(-5, (height + 1) / 2, z))
		block("Post", Vector3.new(1.2, height + 1, 1.2), CFrame.new(5, (height + 1) / 2, z))
		block("Bar", Vector3.new(10, 0.5, 0.5), CFrame.new(0, height, z), POLE.Tag)
	end
	block("Tower", Vector3.new(3, 46, 3), CFrame.new(0, 23, -70))
	block("Ring", Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, 44, -67.5), GRAPPLE.PointTag)
	block("Ring", Vector3.new(1.5, 1.5, 1.5), CFrame.new(12, 30, -60), GRAPPLE.PointTag)
	course.Parent = workspace
	return course
end

function TraverseService.start()
	local folder = Instance.new("Folder")
	folder.Name = NET.Folder
	local stateRemote = Instance.new("RemoteEvent")
	stateRemote.Name = "State"
	stateRemote.Parent = folder
	refuseRemote = Instance.new("RemoteEvent")
	refuseRemote.Name = "Refuse"
	refuseRemote.Parent = folder
	folder.Parent = ReplicatedStorage
	stateRemote.OnServerEvent:Connect(onState)

	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do watch(player) end
	Players.PlayerRemoving:Connect(function(player)
		records[player] = nil
	end)

	local hook = Instance.new("BindableFunction")
	hook.Name = "SpawnTraverseCourse"
	hook.OnInvoke = function(origin: CFrame): boolean
		local old = workspace:FindFirstChild("TraverseCourse")
		if old then old:Destroy() end
		spawnCourse(origin)
		return true
	end
	hook.Parent = ServerStorage
end

return TraverseService
