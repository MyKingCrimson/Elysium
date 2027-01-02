--!strict
-- PROTOTYPE, test copies only: puts Elysium's own painted surfaces on walls, roofs, streets and land.
-- Dependencies: MaterialVariants "Painted_*" (base Plaster) in MaterialService, made by install_painted_textures.lua.
-- and "WS_*" (approved surfaces per place), made by install_world_surfaces.lua.
-- Use: client attribute Lighting.MistTex, 1 = painted, 0 = exactly as before. Colours read the same as before; only TINT and LIFT below touch a part's own colour, and 0 gives it back.
-- Lighting.WorldSurf: 1 = each place wears its own approved surfaces (WS_*), 0 = the older painted ones everywhere.
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")

local CFG = {
	Batch = 1500, -- parts per frame, so the switch never stalls the game
	Slice = 0.0015, -- seconds per frame for land that arrives
	MinSide = 1.2, -- studs; thinner trim keeps its plain colour
	Roots = { "CityShells", "RemakeVillages", "CityGatehouses", "Ruins", "Ground", "Forests", "ForestPilot", "OldWarWood", "HollowWood", "GoldenWood", "WorkingWood", "ElvenWood", "VineWood", "RoadFields" },
}
local PLAIN: { [Enum.Material]: boolean } = {
	[Enum.Material.SmoothPlastic] = true, [Enum.Material.Plastic] = true, [Enum.Material.Plaster] = true,
	[Enum.Material.Slate] = true, [Enum.Material.Cobblestone] = true, [Enum.Material.Marble] = true,
	[Enum.Material.Wood] = true, [Enum.Material.WoodPlanks] = true, [Enum.Material.Brick] = true, [Enum.Material.Concrete] = true,
}

-- older surface -> this place's approved one; whatever is not named keeps the older surface
local PLACES: { [string]: { [string]: string } } = {
	Lumengard = { stone_great = "army_stone", stone_great_b = "army_stone", stone_house = "king_stone", plaster = "king_stone", roof = "slate", paving = "setts", cloth = "canvas" },
	["Vessina Sangrata"] = { stone_great = "king_stone", stone_great_b = "king_stone", stone_house = "king_stone", plaster = "plaster_lime", roof = "slate", paving = "setts" },
	Auramvale = { stone_great = "king_stone", stone_great_b = "king_stone", stone_house = "king_stone", plaster = "plaster_lime", roof = "claytile", paving = "setts" },
	Brewham = { plaster = "plaster_lime", roof = "claytile" },
	Axholm = { roof = "shingle" },
	["East Orchard Hamlet"] = { roof = "thatch", roof_red = "claytile", timber = "boards" },
}
local TINT: { [string]: Color3 } = { thatch = Color3.fromRGB(255, 240, 205) } -- painted in its own colours, so the part goes nearly white under it
local LIFT: { [string]: number } = { shingle = 2.5 } -- painted dark, so a dark part is lightened by this much to end up the same

type Before = { material: Enum.Material, variant: string, root: string, k: string, colour: Color3 }
local before: { [BasePart]: Before } = {}
local have: { [string]: boolean } = {}
for _, v in MaterialService:GetChildren() do have[v.Name] = v:IsA("MaterialVariant") end

local function town(p: BasePart, h: number, s: number, v: number): string?
	local y = p.CFrame.UpVector.Y
	local where = (p.Parent :: Instance).Name
	if p:IsA("WedgePart") then
		if s < 0.2 and v > 0.45 then return "stone_house" end
		return "roof"
	end
	if h > 0.2 and h < 0.45 and s > 0.3 and where ~= "Ground" and where ~= "Glacis" then return nil end -- hanging vines and hedges are no stone
	if where == "Landmarks" and p.Size.Y <= 3 and p.Size.X <= 16 and p.Size.Z <= 14 and p.Size.X > 6 and s > 0.1 and (p.Size.Y > 2 or math.abs(y) < 0.98) then return "cloth" end -- tents and wagon covers
	if where == "Rooftops" and p.Size.Y > 10 then return "plaster" end -- these are the houses themselves
	if where == "Ground" or where == "Glacis" then return if h > 0.15 and h < 0.45 and s > 0.12 then "meadow" else "earth" end
	if where == "Streets" or where == "Street" or (p.Size.Y < 1.6 and math.abs(y) > 0.9) then
		if h > 0.1 and h < 0.14 and s > 0.5 then return nil end -- the golden road keeps its coins
		return "paving"
	end
	if h > 0.02 and h < 0.13 and s > 0.32 and v < 0.6 then
		return if p.Size.Y >= math.max(p.Size.X, p.Size.Z) then "timber" else "timber_lying" -- boards run along the beam
	end
	if where == "Walls" or where == "GatehouseFloor" then
		local q = p.Position // 40
		return if (q.X * 3 + q.Z * 5) % 3 == 0 then "stone_great_b" else "stone_great"
	end
	if s < 0.17 then return if math.max(p.Size.X, p.Size.Z) > 30 then "stone_great" else "stone_house" end
	if s < 0.55 and v > 0.42 then return "plaster" end
	return nil
end
local function land(h: number, s: number, v: number): string?
	if h > 0.15 and h < 0.45 and s > 0.12 then return "meadow" end
	if s < 0.10 then return if v > 0.8 then nil else "cliff" end -- dark soils sit near 0.16, so a higher limit would mix rock and soil tile by tile
	if h < 0.15 then return "earth" end
	return nil
end
local MESHES: { [string]: string } = { Trunk = "bark", ClawRock1 = "cliff", ClawRock = "cliff", Mother = "cliff" }
local TOWNS: { [string]: boolean } = { CityShells = true, RemakeVillages = true, CityGatehouses = true, Ruins = true }
local SKIP: { [string]: boolean } = { Villager = true, Tree = true, Dog = true, Cat = true, Hen = true, Water = true, Smoke = true }
local function choose(p: BasePart, root: string): string?
	if SKIP[p.Name] or SKIP[(p.Parent :: Instance).Name] then return nil end
	if p:IsA("MeshPart") then
		-- modelled pieces: only trunks and rocks that carry no picture of their own
		if p.TextureID ~= "" or p.Material ~= Enum.Material.SmoothPlastic then return nil end
		return MESHES[p.Name]
	end
	if root ~= "Ground" and not TOWNS[root] then return nil end
	if p.Transparency > 0.3 or not PLAIN[p.Material] then return nil end
	local size = p.Size
	if size.X + size.Y + size.Z - math.min(size.X, size.Y, size.Z) - math.max(size.X, size.Y, size.Z) < CFG.MinSide then return nil end
	local h, s, v = p.Color:ToHSV()
	if root == "Ground" then
		-- dark steep triangles of the lowlands are bare rock, not soil: without this they stand as black patches on green hills. High mountains keep their dark look
		if v < 0.27 and s < 0.2 and p.Position.Y < 300 then
			local thin = if size.X <= size.Y and size.X <= size.Z then p.CFrame.RightVector elseif size.Y <= size.Z then p.CFrame.UpVector else p.CFrame.LookVector
			if math.abs(thin.Y) < 0.8 then return "steep" end
		end
		return land(h, s, v)
	end
	if root == "Ruins" then return "stone_great" end
	return town(p, h, s, v)
end

local function placeOf(p: BasePart, root: string): string?
	local at: Instance? = p
	while at and at.Parent do
		local up = at.Parent :: Instance
		if up.Name == root then return at.Name end
		at = up
	end
	return nil
end
local function variant(p: BasePart, root: string, k: string): string
	if TOWNS[root] and (Lighting:GetAttribute("WorldSurf") or 0) > 0.5 then
		local place = placeOf(p, root)
		local list = place and PLACES[place]
		local own = list and list[k]
		if list and k == "roof" and list.roof_red and p.Color:ToHSV() < 0.09 then own = list.roof_red end -- red roofs stay tiled and red
		if own and have["WS_" .. own] then return "WS_" .. own end
	end
	if k == "steep" then
		if Lighting:GetAttribute("WorldRock") == 0 then return "" end
		local c = p.Position // 60
		return "WS_rock_ravine_" .. (if (c.X * 3 + c.Y * 7 + c.Z * 5) % 2 == 0 then "a" else "b") -- the large slate: big slopes show no repeat
	end
	if k == "cliff" and (p.Position.X + 6072) ^ 2 + (p.Position.Z - 3728) ^ 2 >= 420 ^ 2 and have.WS_rock_pass_a and Lighting:GetAttribute("WorldRock") ~= 0 then
		local q = p.Position
		local kind = if (q.X - 4480) ^ 2 + (q.Z + 3450) ^ 2 < 1200 ^ 2 then "sea" else "pass"
		local c = q // 60
		return "WS_rock_" .. kind .. (if (c.X * 3 + c.Y * 7 + c.Z * 5) % 2 == 0 then "_a" else "_b")
	end
	return "Painted_" .. k
end

local function on(): boolean return (Lighting:GetAttribute("MistTex") or 0) > 0.5 end
local function dress(p: BasePart, b: Before)
	p.Color = b.colour
	local look = variant(p, b.root, b.k)
	if have[look] then
		p.Material, p.MaterialVariant = Enum.Material.Plaster, look
		local own = string.sub(look, 4)
		local lift = LIFT[own]
		if b.k == "steep" then
			p.Color = Color3.fromRGB(214, 220, 196)
		elseif string.sub(own, 1, 5) == "rock_" then
			local top = math.max(b.colour.R, b.colour.G, b.colour.B, 0.01)
			p.Color = Color3.new(b.colour.R / top, b.colour.G / top, b.colour.B / top):Lerp(Color3.new(1, 1, 1), 0.4)
		elseif TINT[own] then
			p.Color = TINT[own]
		elseif lift then
			p.Color = Color3.new(math.min(b.colour.R * lift, 1), math.min(b.colour.G * lift, 1), math.min(b.colour.B * lift, 1))
		end
	else
		p.Material, p.MaterialVariant, p.Color = b.material, b.variant, b.colour
	end
end
local function paint(p: BasePart, root: string)
	if before[p] then return end
	local k = choose(p, root)
	if not k then return end
	local b: Before = { material = p.Material, variant = p.MaterialVariant, root = root, k = k, colour = p.Color }
	before[p] = b
	dress(p, b)
end

local queue: { { BasePart | string } } = {}
local map = workspace:WaitForChild("ElysiumMap")
local function add(root: string, d: Instance) if d:IsA("BasePart") then table.insert(queue, { d, root }) end end
for _, root in CFG.Roots do
	local f = map:FindFirstChild(root) or map:WaitForChild(root, 30)
	if f then
		require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).parts(20, f, function(d) if on() then add(root, d) end end)
		f.DescendantRemoving:Connect(function(d) before[d :: BasePart] = nil end)
	end
end
local run = 0
local function switch()
	run += 1
	local mine = run
	table.clear(queue)
	if on() then
		for _, root in CFG.Roots do
			local f = map:FindFirstChild(root)
			if f then for _, d in f:GetDescendants() do add(root, d) end end
		end
	else
		local i = 0
		for p, b in before do
			if p.Parent then
				-- the meadow script may have set Plaster itself; the old surface still comes back
				p.Material, p.MaterialVariant = b.material, b.variant
				if TOWNS[b.root] or b.k == "cliff" or b.k == "steep" then p.Color = b.colour end
			end
			i += 1
			if i % CFG.Batch == 0 then task.wait() if mine ~= run then return end end
		end
		table.clear(before)
	end
end
Lighting:GetAttributeChangedSignal("MistTex"):Connect(switch)
Lighting:GetAttributeChangedSignal("WorldSurf"):Connect(function()
	local n = 0
	for p, b in table.clone(before) do -- a copy, because parts stream in and out while this waits
		if TOWNS[b.root] and p.Parent and before[p] then dress(p, b) end
		n += 1
		if n % CFG.Batch == 0 then task.wait() end
	end
end)
switch()
game:GetService("RunService").Heartbeat:Connect(function()
	if #queue == 0 then return end
	local stop = os.clock() + CFG.Slice
	for i = 1, math.min(CFG.Batch, #queue) do
		local e = table.remove(queue) :: any
		if e[1].Parent then paint(e[1], e[2]) end
		if i % 20 == 0 and os.clock() > stop then break end
	end
	Lighting:SetAttribute("MistTexLeft", #queue)
end)
