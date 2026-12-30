--!strict
-- Purpose: the modelled look of ore veins, mine gear, smithy stations, stalls and loot bags. The old plain parts stay as unseen boxes for collision, clicks and mining spots.
-- Dependencies: meshes in ServerStorage.WorkplaceMeshes (install_workplaces.lua files them; each keeps its place in the attribute "Rel").
-- Public API: CFG, ready(name), put(name, origin, parent, opts?) -> MeshPart?, tint(mesh, color), veil(model, names), clear(model, names), vein(model, rock, oreId, isGem, color, seed) -> BasePart?

local ServerStorage = game:GetService("ServerStorage")

export type Options = { scale: (number | Vector3)?, tint: Color3?, name: string?, shadow: boolean?, query: boolean? }

local WorkplaceModels = {}

WorkplaceModels.CFG = {
	Folder = "WorkplaceMeshes",
	-- model -> its meshes; the first one is what put() returns
	Meshes = {
		LootBag = { "LootBag", "LootBag_Cord" },
	} :: { [string]: { string } },
	-- which growth stands on the rock, by ore; every ore not named here is a metal, or a gem if the config says so
	Growth = { Coal = "Coal", Obsidian = "Glass", GlacialObsidian = "Glass" } :: { [string]: string },
	Tinted = { Metal = true, Gem = true, Glass = true } :: { [string]: boolean },
	-- the menu colour is too pale or too dark on these two
	GrowthTint = { GlacialObsidian = Color3.fromHex("#3f9bdc"), Obsidian = Color3.fromHex("#4a3d58") } :: { [string]: Color3 },
	RockTint = { GlacialObsidian = Color3.fromHex("#e6f4ff"), Obsidian = Color3.fromHex("#8a8088") } :: { [string]: Color3 },
	RockSize = Vector3.new(4.3, 3.1, 4.1), -- the unseen box a vein's stone is modelled round: a wider box gives a wider stone
	RockSink = 0.32, -- the box's middle stands this share of its height above the ground
	Sack = Color3.fromHex("#c79e6a"),
	DeathSack = Color3.fromHex("#8c6450"),
	Crimson = Color3.fromHex("#b0645f"), -- the Crimson Forge's brick
	GreatBrick = Color3.fromHex("#9a8278"),
}
local CFG = WorkplaceModels.CFG

local function meshesOf(name: string): { string }
	return CFG.Meshes[name] or { name }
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
		if not first then
			first = copy
			copy.Name = o.name or "Look"
			if o.tint then WorkplaceModels.tint(copy, o.tint) end
		end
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

-- One stone and one growth of ore over a vein's box; returns the growth. The box stays PrimaryPart, so cracks, spots and prompts work as before.
function WorkplaceModels.vein(model: Model, rock: BasePart, oreId: string, isGem: boolean, color: Color3, seed: number): BasePart?
	local growth = CFG.Growth[oreId] or (if isGem then "Gem" else "Metal")
	local kind = if seed % 2 == 1 then "A" else "B"
	local stoneName, oreName = "VeinRock" .. kind, "Ore" .. growth .. kind
	if not (WorkplaceModels.ready(stoneName) and WorkplaceModels.ready(oreName)) then return nil end
	WorkplaceModels.clear(model, { "Base", "Crystal" })
	WorkplaceModels.veil(model, { "Rock" })
	local scale = rock.Size / CFG.RockSize
	local ground = rock.CFrame * CFrame.new(0, -rock.Size.Y * CFG.RockSink, 0)
	WorkplaceModels.put(stoneName, ground, model, { scale = scale, tint = CFG.RockTint[oreId], name = "Stone", shadow = true, query = true })
	return WorkplaceModels.put(oreName, ground, model, {
		scale = scale, query = true, name = "Crystal", tint = if CFG.Tinted[growth] then CFG.GrowthTint[oreId] or color else nil,
	})
end

return WorkplaceModels
