--!strict
-- Purpose: whoever carries one of Amaria's wishes has her still wine-red lines on their cloak, for everybody to see; without a cloak on the back of what they wear. Looks only. Off until the workspace attribute AmariaCloak is true.
-- Dependencies: AmariaLife (CFG.Cloak), the character's player attribute AmariaWish (GameServer sets it as the pack changes), ClothSim.After (the cloth of this frame is laid), ObjectPool, QualityService.
-- Public: none. The lines lie on the cloth and go with every fold; they never move by themselves, glow or vibrate (that is a player's strike).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CFG = (require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any).CFG.Cloak
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Worn = { char: Model, cloth: BasePart?, grid: { { Bone } }?, back: BasePart?, deep: number, parts: { BasePart }, side: number }
local worn: { [Player]: Worn } = {}
local parts: { BasePart }, frames: { CFrame } = {}, {}

local pool = POOL.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Material, p.Color = "AmariaCloakLine", true, Enum.Material.Fabric, CFG.Wine
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end, 96)

local function clear(player: Player)
	local w = worn[player]
	if not w then return end
	worn[player] = nil
	for _, part in w.parts do pool:give(part) end
end

-- The cloak's points, row by row from the shoulders down, as ClothSim moves them.
local function gridOf(cloth: BasePart): { { Bone } }?
	local grid: { { Bone } } = {}
	for _, bone in cloth:GetDescendants() do
		if not bone:IsA("Bone") then continue end
		local c, r = string.match(bone.Name, "^C(%d+)_(%d+)$")
		if c and r then
			local row = tonumber(r) :: number
			grid[row] = grid[row] or {}
			grid[row][tonumber(c) :: number] = bone
		end
	end
	return if #grid >= 2 and #grid[1] >= 2 then grid else nil
end

local function cloakOf(char: Model): BasePart?
	for _, kind in CFG.Kinds do
		for _, cloth in CollectionService:GetTagged("ElysiumCloth") do
			if cloth:IsA("BasePart") and cloth:GetAttribute("ClothKind") == kind and cloth:IsDescendantOf(char) then return cloth end
		end
	end
	return nil
end

-- How far the armour on their back stands out behind the middle of the chest.
local function depthOf(char: Model, chest: BasePart): number
	local deep = chest.Size.Z / 2
	local armour = char:FindFirstChild("ElysiumArmor")
	for _, piece in if armour then armour:GetDescendants() else {} do
		if piece:IsA("BasePart") and piece:GetAttribute("BodyPart") == "UpperTorso" then
			deep = math.max(deep, math.min(chest.CFrame:PointToObjectSpace(piece.Position).Z + piece.Size.Z / 2, chest.Size.Z / 2 + CFG.MostArmour))
		end
	end
	return deep
end

local function wear(player: Player, char: Model)
	local cloth = cloakOf(char)
	local chest = char:FindFirstChild("UpperTorso")
	local was = worn[player]
	if was and was.char == char and was.cloth == cloth then return end
	clear(player)
	if not (chest and chest:IsA("BasePart")) then return end
	worn[player] = { char = char, cloth = cloth, grid = if cloth then gridOf(cloth) else nil, back = chest, deep = depthOf(char, chest), parts = {}, side = 0 }
end

local function piece(w: Worn, n: number, a: Vector3, b: Vector3, out: Vector3)
	local part = w.parts[n]
	local long = (b - a).Magnitude
	if not part then
		part = pool:take() :: BasePart
		part.Parent = workspace
		w.parts[n] = part
	end
	if math.abs(part.Size.Z - long) > 0.02 then part.Size = Vector3.new(CFG.Wide, CFG.Thick, long + 0.03) end -- cloth hardly stretches: its size is set once in a while only
	table.insert(parts, part)
	table.insert(frames, CFrame.lookAt((a + b) / 2, b, out))
end

-- Straight across the sheet, a little aslant, evenly spaced from the shoulders to the hem.
local function onCloth(w: Worn, grid: { { Bone } }, lines: number): number
	local rows, cols = #grid, #grid[1]
	local function at(u: number, v: number): Vector3
		local c, r = math.clamp(u, 0, 1) * (cols - 1), math.clamp(v, 0, 1) * (rows - 1)
		local i, j = math.min(math.floor(c), cols - 2), math.min(math.floor(r), rows - 2)
		local top = grid[j + 1][i + 1].WorldPosition:Lerp(grid[j + 1][i + 2].WorldPosition, c - i)
		return top:Lerp(grid[j + 2][i + 1].WorldPosition:Lerp(grid[j + 2][i + 2].WorldPosition, c - i), r - j)
	end
	if w.side == 0 then -- which way is outward, once: the points keep their order however the cloak flies
		local way = (at(1, 0) - at(0, 0)):Cross(at(0.5, 0.2) - at(0.5, 0))
		w.side = if way:Dot((w.back :: BasePart).CFrame.LookVector) > 0 then -1 else 1
	end
	local n = 0
	for line = 1, lines do
		local middle = CFG.First + (CFG.Last - CFG.First) * (line - 1) / (lines - 1)
		local last: Vector3? = nil
		for step = 0, cols - 1 do
			local u = CFG.Hem + (1 - 2 * CFG.Hem) * step / (cols - 1)
			local v = middle + CFG.Slant * (u - 0.5)
			local here = at(u, v)
			local out = (at(u + 0.1, v) - at(u - 0.1, v)):Cross(at(u, v + 0.06) - at(u, v - 0.06))
			out = if out.Magnitude > 1e-5 then out.Unit * w.side else Vector3.yAxis
			here += out * CFG.Over
			if last and (here - last).Magnitude > 0.01 then
				n += 1
				piece(w, n, last, here, out)
			end
			last = here
		end
	end
	return n
end

local function onBack(w: Worn): number
	local chest = w.back :: BasePart
	local half, tall = chest.Size.X / 2 * 0.86, chest.Size.Y
	for line = 1, CFG.BackLines do
		local y = tall * (0.34 - 0.68 * (line - 1) / (CFG.BackLines - 1))
		local rise = half * CFG.Slant
		piece(w, line, chest.CFrame * Vector3.new(half, y + rise, w.deep + CFG.Over), chest.CFrame * Vector3.new(-half, y - rise, w.deep + CFG.Over), chest.CFrame.LookVector * -1)
	end
	return CFG.BackLines
end

local function lay()
	if not next(worn) then return end
	table.clear(parts)
	table.clear(frames)
	local lines = CFG.Lines[QualityService.GetLevel()] or CFG.Lines[1]
	for player, w in worn do
		if not w.char.Parent or not (w.back and w.back.Parent) or (w.cloth and not w.cloth.Parent) then
			clear(player)
			continue
		end
		local n = if w.grid then onCloth(w, w.grid, lines) else onBack(w)
		for i = #w.parts, n + 1, -1 do
			pool:give(w.parts[i])
			w.parts[i] = nil
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local waited = CFG.Look
RunService.Heartbeat:Connect(function(dt: number)
	waited += dt
	if waited < CFG.Look then return end
	waited = 0
	local camera, on = workspace.CurrentCamera, workspace:GetAttribute("AmariaCloak") == true
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local chest = char and char:FindFirstChild("UpperTorso")
		local near = camera and chest and chest:IsA("BasePart") and chest.Transparency < 0.5 and (chest.Position - camera.CFrame.Position).Magnitude < CFG.Draw
		if on and char and near and player:GetAttribute("AmariaWish") then wear(player, char) else clear(player) end
	end
end)
Players.PlayerRemoving:Connect(clear)

local module = ReplicatedStorage:FindFirstChild("ClothSim")
local cloths = if module and module:IsA("ModuleScript") then require(module) :: any else nil
if cloths and cloths.After then table.insert(cloths.After, lay) else RunService.PreRender:Connect(lay) end
