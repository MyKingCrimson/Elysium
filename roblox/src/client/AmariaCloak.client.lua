--!strict
-- Purpose: whoever carries one of Amaria's wishes has her still wine-red threads drawn through their cloak, for everybody to see; without a cloak on the back of what they wear. Looks only. Off until the workspace attribute AmariaCloak is true.
-- Dependencies: AmariaLife (CFG.Cloak), the character's player attribute AmariaWish (GameServer sets it as the pack changes), ClothSim.After (the cloth of this frame is laid), ObjectPool, QualityService.
-- Public: none. The lines lie on the cloth and go with every fold; they never move by themselves, glow or vibrate (that is a player's strike).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CFG = (require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any).CFG.Cloak
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Worn = { char: Model, cloth: BasePart?, grid: { { Bone } }?, back: BasePart?, deep: number, parts: { BasePart }, tones: { Color3 }, side: number, n: number, rim: boolean, fold: Color3, fine: boolean }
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

-- A pale hair of linen under the thread wherever the cloth is red or dark; without a cloak always, for a shirt's colour is in its picture.
local function colourOf(cloth: BasePart): Color3
	local surface = cloth:FindFirstChildOfClass("SurfaceAppearance")
	return if surface then surface.Color else cloth.Color
end
local function needsRim(c: Color3): boolean
	return 0.3 * c.R + 0.59 * c.G + 0.11 * c.B < CFG.Dark or c.R - math.max(c.G, c.B) > CFG.Red
end

local function wear(player: Player, char: Model)
	local cloth = cloakOf(char)
	local chest = char:FindFirstChild("UpperTorso")
	local was = worn[player]
	if was and was.char == char and was.cloth == cloth then return end
	clear(player)
	if not (chest and chest:IsA("BasePart")) then return end
	local colour = if cloth then colourOf(cloth) else CFG.Wine
	worn[player] = { char = char, cloth = cloth, grid = if cloth then gridOf(cloth) else nil, back = chest, deep = depthOf(char, chest), parts = {}, tones = {}, side = 0, n = 0,
		rim = cloth == nil or needsRim(colour), fold = if cloth then colour:Lerp(Color3.new(), CFG.Fold) else CFG.Wine, fine = true }
end

local function put(w: Worn, a: Vector3, b: Vector3, out: Vector3, wide: number, thick: number, colour: Color3)
	w.n += 1
	local part = w.parts[w.n]
	local long = (b - a).Magnitude
	if not part then
		part = pool:take() :: BasePart
		part.Parent = workspace
		w.parts[w.n] = part
	end
	if w.tones[w.n] ~= colour then part.Color, w.tones[w.n] = colour, colour end
	if math.abs(part.Size.Z - long) > 0.02 or math.abs(part.Size.X - wide) > 0.002 then part.Size = Vector3.new(wide, thick, long) end -- cloth hardly stretches: its size is set once in a while only
	table.insert(parts, part)
	table.insert(frames, CFrame.lookAt((a + b) / 2, b, out))
end

-- One stretch of a thread, and the pale hair along its upper side.
local function thread(w: Worn, a: Vector3, b: Vector3, out: Vector3)
	put(w, a, b + (b - a).Unit * 0.01, out, CFG.Wide, CFG.Thick, CFG.Wine)
	if not w.rim then return end
	local aside = out:Cross(b - a).Unit * CFG.Rim / 2
	if aside.Y < 0 then aside = -aside end
	aside -= out * 0.006
	put(w, a + aside, b + aside, out, CFG.Wide + CFG.Rim, CFG.Thick, CFG.Linen)
end

-- Where the thread goes in or comes out it pulls at the cloth: two short creases that spread from there. way: on, past its end.
local function pucker(w: Worn, at: Vector3, way: Vector3, out: Vector3)
	if not w.fine then return end
	local on = way.Unit
	local across = out:Cross(on).Unit * CFG.Spread
	local low = at - out * 0.008
	for side = -1, 1, 2 do
		put(w, low, low + (on + across * side).Unit * CFG.Gather, out, CFG.Crease, CFG.Thick, w.fold)
	end
end

-- Straight across the sheet, a little aslant, evenly spaced from the shoulders to the hem; some stop short of its edge.
local function onCloth(w: Worn, grid: { { Bone } }, lines: number)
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
	for line = 1, lines do
		local middle = CFG.First + (CFG.Last - CFG.First) * (line - 1) / (lines - 1)
		local ends = CFG.Ends[line]
		local last: Vector3? = nil
		for step = 0, cols - 1 do
			local u = ends[1] + (ends[2] - ends[1]) * step / (cols - 1)
			local v = middle + CFG.Slant * (u - 0.5)
			local here = at(u, v)
			local out = (at(u + 0.1, v) - at(u - 0.1, v)):Cross(at(u, v + 0.06) - at(u, v - 0.06))
			out = if out.Magnitude > 1e-5 then out.Unit * w.side else Vector3.yAxis
			here += out * CFG.Over
			if last and (here - last).Magnitude > 0.01 then
				thread(w, last, here, out)
				if step == 1 then pucker(w, last, last - here, out) end
				if step == cols - 1 then pucker(w, here, here - last, out) end
			end
			last = here
		end
	end
end

-- Flat on the back, ending before its edges.
local function onBack(w: Worn)
	local chest = w.back :: BasePart
	local half, tall, z = chest.Size.X / 2, chest.Size.Y, w.deep + CFG.OverBack
	local out = -chest.CFrame.LookVector
	for line = 1, CFG.BackLines do
		local ends = CFG.BackEnds[line]
		local y = tall * (0.30 - 0.60 * (line - 1) / (CFG.BackLines - 1))
		local a = chest.CFrame * Vector3.new(half * ends[1], y + half * ends[1] * CFG.Slant, z)
		local b = chest.CFrame * Vector3.new(half * ends[2], y + half * ends[2] * CFG.Slant, z)
		thread(w, a, b, out)
		pucker(w, a, a - b, out)
		pucker(w, b, b - a, out)
	end
end

local function lay()
	if not next(worn) then return end
	table.clear(parts)
	table.clear(frames)
	local level = QualityService.GetLevel()
	local lines = CFG.Lines[level] or CFG.Lines[1]
	for player, w in worn do
		if not w.char.Parent or not (w.back and w.back.Parent) or (w.cloth and not w.cloth.Parent) then
			clear(player)
			continue
		end
		w.n, w.fine = 0, level > 0
		if w.grid then onCloth(w, w.grid, lines) else onBack(w) end
		for i = #w.parts, w.n + 1, -1 do
			pool:give(w.parts[i])
			w.parts[i], w.tones[i] = nil, nil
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
