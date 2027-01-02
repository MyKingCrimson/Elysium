--!strict
-- Purpose: the modelled look of ore veins, mine gear, smithy stations, stalls and loot bags. The old plain parts stay as unseen boxes for collision, clicks and mining spots.
-- Dependencies: meshes in ServerStorage.WorkplaceMeshes (install_workplaces.lua files them; each keeps its place in the attribute "Rel"). VeinLook.lua plays the breaking stages on each player's machine.
-- Public API: CFG, ready(name), put(name, origin, parent, opts?) -> MeshPart?, tint(mesh, color), veil(model, names), clear(model, names), span(oreId) -> number, vein(model, rock, oreId, origin, kind?) -> BasePart?

local ServerStorage = game:GetService("ServerStorage")

export type Options = { scale: (number | Vector3)?, tint: Color3?, name: string?, shadow: boolean?, query: boolean?, each: ((MeshPart, string) -> ())? }

local WorkplaceModels = {}

WorkplaceModels.CFG = {
	Folder = "WorkplaceMeshes",
	-- model -> its meshes; the first one is what put() returns
	Meshes = {
		LootBag = { "LootBag", "LootBag_Cord" },
		Furnace = { "Furnace", "Furnace_Glow", "Furnace_Heart" },
		Crucible = { "Crucible", "Crucible_Glow" },
	} :: { [string]: { string } },
	-- meshes that shine by themselves: Neon in this colour, no pictures
	Shine = { Furnace_Glow = Color3.fromHex("#c8501a"), Furnace_Heart = Color3.fromHex("#ffc060"), Crucible_Glow = Color3.fromHex("#ffb040") } :: { [string]: Color3 },
	-- a vein is "Vein<Ore>" and these pieces, all on one origin (item-textures/ores/README.md)
	-- ores with a light in their foot that shines through them; what light cannot pass has none, and gold only gleams
	Fire = { Amethyst = true, Sapphire = true, Emerald = true, Ruby = true, Platinum = true, Diamond = true, Mithral = true, Adamante = true, GlacialObsidian = true } :: { [string]: boolean },
	Pieces = { "A", "B", "C", "Glow", "Crack", "Reach", "Loose", "Broken" },
	-- the light in the gap, by ore: full strength; VeinLook dims it while the vein is whole
	VeinGlow = {
		Coal = Color3.fromHex("#c2562a"),
		Copper = Color3.fromHex("#ff9a54"),
		CopperWall = Color3.fromHex("#ff9a54"),
		CopperWallShort = Color3.fromHex("#ff9a54"),
		Iron = Color3.fromHex("#ff6a3c"),
		IronWall = Color3.fromHex("#ff6a3c"),
		Lead = Color3.fromHex("#9fb4d8"),
		Silver = Color3.fromHex("#dce8ff"),
		ColdIron = Color3.fromHex("#7fc8ff"),
		Gold = Color3.fromHex("#ffc24a"),
		Amethyst = Color3.fromHex("#b070ff"),
		Sapphire = Color3.fromHex("#4e8cff"),
		Obsidian = Color3.fromHex("#9a5cff"),
		Emerald = Color3.fromHex("#4dffa0"),
		Ruby = Color3.fromHex("#ff4a62"),
		Platinum = Color3.fromHex("#e6f2ff"),
		Diamond = Color3.fromHex("#d8f6ff"),
		Mithral = Color3.fromHex("#a6e8ff"),
		Adamante = Color3.fromHex("#58f09a"),
		GlacialObsidian = Color3.fromHex("#5ac8ff"),
	} :: { [string]: Color3 },
	BoxShare = 0.8, -- the unseen box of a vein is this share of its stone, so mining spots sit in the ore and not in the air
	BoxTall = 5.5, -- and never taller than a pickaxe reaches
	Sink = 0.3, -- the box starts this far under the ground
	Headroom = 0.5, -- studs left between a vein and the roof
	WallTall = 4.2, -- a vein without a seam of its own is at most this tall in a wall
	WallOut = 2, -- and stands this far out of it
	Smallest = 0.45, -- a vein in a low cave shrinks to fit, but never below this
	Sack = Color3.fromHex("#c79e6a"),
	DeathSack = Color3.fromHex("#8c6450"),
	Crimson = Color3.fromHex("#b0645f"), -- the Crimson Forge's stone
	GreatBrick = Color3.fromHex("#9a8278"),
	-- the F2 menu's list
	Props = {
		Furnace = "Furnace", SmithAnvil = "Anvil", Crucible = "Crucible and mould", QuenchTrough = "Quench trough", ToolRack = "Tool rack", Workbench = "Workbench", JewellerBench = "Jeweller's bench",
		SupplyStall = "Supplier's stall", MineCart = "Mine cart", MineFrame = "Pit props", MineCrate = "Mine crate", MineLantern = "Mine lantern", MineTorch = "Wall torch", LootBag = "Loot bag",
	} :: { [string]: string },
	Hang = { MineLantern = 6, MineTorch = 5 } :: { [string]: number }, -- studs above the ground when spawned on their own
}
local CFG = WorkplaceModels.CFG

local function meshesOf(name: string): { string }
	local listed = CFG.Meshes[name]
	if listed then return listed end
	local names = { name }
	if string.sub(name, 1, 4) == "Vein" then
		for _, piece in ipairs(CFG.Pieces) do table.insert(names, name .. "_" .. piece) end
	end
	return names
end

local function stored(name: string): MeshPart?
	local folder = ServerStorage:FindFirstChild(CFG.Folder)
	local mesh = folder and (folder:FindFirstChild(name) or folder:FindFirstChild(name .. "_Tint"))
	return if mesh and mesh:IsA("MeshPart") then mesh else nil
end

-- True when every mesh of the model is in the place; callers keep the plain parts otherwise.
function WorkplaceModels.ready(name: string): boolean
	for _, mesh in ipairs(meshesOf(name)) do
		if not stored(mesh) then return false end
	end
	return true
end

function WorkplaceModels.tint(mesh: BasePart, color: Color3)
	mesh.Color = color -- shown where SurfaceAppearance is not drawn (lowest quality), and read by debris and sparkles
	local surface = mesh:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.Color = color end
end

-- Stands a model with its origin (on the ground, in the middle) at `origin`. Looks only: no collision, no touch.
function WorkplaceModels.put(name: string, origin: CFrame, parent: Instance, opts: Options?): MeshPart?
	if not WorkplaceModels.ready(name) then return nil end
	local o: Options = opts or {}
	local scale: Vector3 = if typeof(o.scale) == "Vector3" then o.scale elseif o.scale then Vector3.one * (o.scale :: number) else Vector3.one
	local first: MeshPart?
	for _, meshName in ipairs(meshesOf(name)) do
		local copy = (stored(meshName) :: MeshPart):Clone()
		local rel = copy:GetAttribute("Rel") :: CFrame
		copy.Size *= scale
		copy.CFrame = origin * CFrame.new(rel.Position * scale) * rel.Rotation
		copy.Anchored, copy.CanCollide, copy.CanTouch = true, false, false
		copy.CastShadow, copy.CanQuery = o.shadow == true, o.query == true
		local shine = CFG.Shine[meshName]
		if shine then
			copy.Material, copy.Color, copy.CastShadow = Enum.Material.Neon, shine, false
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface:Destroy() end
		end
		if not first then
			first = copy
			copy.Name = o.name or "Look"
			if o.tint then WorkplaceModels.tint(copy, o.tint) end
		end
		if o.each then o.each(copy, meshName) end
		copy.Parent = parent
	end
	return first
end

local function each(model: Instance, names: { string }, act: (BasePart) -> ())
	for _, d in ipairs(model:GetChildren()) do
		if d:IsA("BasePart") and not d:IsA("MeshPart") and table.find(names, d.Name) then act(d) end
	end
end

-- The named plain parts keep their place and their collision but are no longer seen.
function WorkplaceModels.veil(model: Instance, names: { string })
	each(model, names, function(p)
		p.Transparency = 1
		p.CastShadow = false
	end)
end

function WorkplaceModels.clear(model: Instance, names: { string })
	each(model, names, function(p) p:Destroy() end)
end

-- How far apart two veins of this ore have to stand; 0 while its meshes are not in the place.
function WorkplaceModels.span(oreId: string): number
	local stone = if WorkplaceModels.ready("Vein" .. oreId) then stored("Vein" .. oreId) else nil
	return if stone then math.max(stone.Size.X, stone.Size.Z) else 0
end

local function topOf(name: string): number
	local top = 0
	for _, meshName in ipairs(meshesOf(name)) do
		local mesh = stored(meshName) :: MeshPart
		top = math.max(top, (mesh:GetAttribute("Rel") :: CFrame).Position.Y + mesh.Size.Y / 2)
	end
	return top
end

-- A whole vein over its box; returns the light in its gap. origin = the ground under its middle (for "CopperWall" and the
-- like, given as `kind`: on the wall's plane, looking out of the wall). kind "Wall" picks the right look for a wall by itself, "Face" keeps a floor vein looking along `origin`. The box stays PrimaryPart, so prompts, reach and
-- spots work as before; only its size follows the model. What each player sees of the breaking is VeinLook's.
function WorkplaceModels.vein(model: Model, rock: BasePart, oreId: string, origin: CFrame, kind: string?): BasePart?
	local wall = kind == "Wall"
	if wall then -- ore in a cave wall: its own seam where there is one, otherwise the vein itself, smaller and half sunk into the rock
		kind = if WorkplaceModels.ready("Vein" .. oreId .. "Wall") then oreId .. "Wall" else nil
	elseif kind == "Face" then -- stands on the floor and looks where it is told
		kind = nil
	end
	local name = "Vein" .. (kind or oreId)
	if not WorkplaceModels.ready(name) then return nil end
	WorkplaceModels.clear(model, { "Base", "Crystal" })
	WorkplaceModels.veil(model, { "Rock" })
	local scale, tall = 1, topOf(name)
	if wall and not kind then
		local stone = stored(name) :: MeshPart
		local rel = (stone:GetAttribute("Rel") :: CFrame).Position
		scale = math.min(CFG.Smallest, CFG.WallTall / tall)
		origin *= CFrame.new(-rel.X * scale, -tall * scale / 2, -CFG.WallOut - (rel.Z - stone.Size.Z / 2) * scale)
	elseif not kind then
		local roof = workspace:Raycast(origin.Position + Vector3.yAxis, Vector3.yAxis * tall)
		if roof then scale = math.clamp((roof.Position.Y - origin.Position.Y - CFG.Headroom) / tall, CFG.Smallest, 1) end
	end
	local stone = stored(name) :: MeshPart
	local middle = (stone:GetAttribute("Rel") :: CFrame).Position * scale
	local size = Vector3.new(stone.Size.X * CFG.BoxShare, math.min(tall, CFG.BoxTall), stone.Size.Z * CFG.BoxShare) * Vector3.new(scale, if kind then 1 else scale, scale)
	rock.Size = size
	rock.CFrame = origin * CFrame.new(middle.X, if kind then middle.Y else size.Y / 2 - CFG.Sink, middle.Z)
	if wall or kind then -- chips and fallen pieces lie on the ground below, not in the air
		local ground = workspace:Raycast((origin * CFrame.new(0, 0, -CFG.WallOut - 1)).Position, Vector3.yAxis * -20)
		if ground then model:SetAttribute("Floor", ground.Position.Y) end
	else
		model:SetAttribute("Floor", origin.Position.Y) -- the rock itself reaches below the ground
	end
	local glow = CFG.VeinGlow[kind or oreId]
	local light: BasePart?
	WorkplaceModels.put(name, origin, model, { scale = scale, shadow = true, query = true, name = "Stone", each = function(copy: MeshPart, meshName: string)
		local piece = string.sub(meshName, #name + 2)
		copy:SetAttribute("Piece", if piece == "" then "Stone" else piece)
		if #piece == 1 then copy.Name = "Crystal" elseif piece ~= "" then copy.Name = piece end
		if piece == "Glow" then
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface then surface:Destroy() end
			copy.Material, copy.Color, copy.CastShadow, copy.CanQuery = Enum.Material.Neon, glow, false, false
			light = copy
		elseif piece == "Crack" or piece == "Reach" or piece == "Loose" then
			copy.Transparency, copy.CanQuery, copy.CastShadow = 1, false, false -- VeinLook opens them; the picture they share comes from the installer
		elseif piece == "Broken" then
			copy.Transparency, copy.CanQuery = 1, false
		end
	end })
	model:SetAttribute("Shine", glow)
	if CFG.Fire[kind or oreId] then
		model:SetAttribute("Fire", true)
	elseif light then
		light.Transparency = 1 -- shown by VeinLook once the vein cracks open
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the stages need all of its meshes at once
	return light
end

return WorkplaceModels
