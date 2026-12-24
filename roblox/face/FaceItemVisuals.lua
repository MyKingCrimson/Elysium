--!strict
-- Purpose: puts a beard and face items on a character's head, and fits them to the armour worn (server and previews).
-- Dependencies: ReplicatedStorage.FaceItems, ReplicatedStorage.FaceItemMeshes (imported MeshParts).
-- Public API: wear(char, look, dye, skin), clear(char), fit(char, overPlate, hidden, openHelm).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FaceItems = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any
local CFG = FaceItems.CFG

local Visuals = {}

-- finish or channel -> how a mesh is drawn; the colour of a face item lies in its vertex colours, so its part is white
local WHITE = Color3.new(1, 1, 1)
local METAL = { Tie = true, Metal = true }

local function vector(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function add(model: Model, head: BasePart, folder: Instance, name: string, shape: any, color: Color3)
	local template = folder:FindFirstChild(name)
	if not (template and template:IsA("BasePart")) then return end
	local scale = head.Size.Y / CFG.HeadHeight
	local p = template:Clone()
	p.Size = vector(shape.size) * scale
	p.Color = color
	p.Material = if METAL[shape.channel] then Enum.Material.Metal else Enum.Material.SmoothPlastic
	p.Transparency = if shape.channel == "Glass" then CFG.GlassClear else 0
	p.Anchored, p.Massless = false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	local rest = CFrame.new(vector(shape.offset) * scale) * CFG.Turn
	p.CFrame = head.CFrame * rest
	local weld = Instance.new("Weld")
	weld.Name = "FaceItemWeld"
	weld.Part0, weld.Part1, weld.C0 = head, p, rest
	weld.Parent = p
	p.Parent = model
end

local function build(char: Model, model: Model, look: any, dye: Color3, skin: Color3)
	local head = char:FindFirstChild("Head") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
	if not (head and folder) then return end
	local shows = FaceItems.shows(look)
	local beard = look.beard and FaceItems.BeardById[look.beard]
	if beard then
		local over = {}
		if char:GetAttribute(CFG.PlateAttr) == true then
			for _, shape in ipairs(beard.plate or {}) do over[shape.channel] = shape end
		end
		for _, shape in ipairs(beard.meshes) do
			local channel = shape.channel
			if if channel == "Lip" then shows.lip else shows.beard then
				local color = if channel == "Tie" then CFG.TieColor elseif channel == "Stubble" then skin else dye
				add(model, head, folder, "Beard_" .. beard.id .. "_" .. channel .. (if over[channel] then "Plate" else ""), over[channel] or shape, color)
			end
		end
	end
	for _, id in ipairs(shows.wears) do
		for _, shape in ipairs(FaceItems.WearById[id].meshes) do
			add(model, head, folder, "Wear_" .. id .. "_" .. shape.channel, shape, WHITE)
		end
	end
end

-- A people's own circlet lies where a brow item goes: it hides while one is worn.
local function hideCrown(char: Model, hide: boolean)
	local parts = char:FindFirstChild(CFG.RaceParts)
	for _, p in ipairs(parts and parts:GetChildren() or {}) do
		if p:IsA("BasePart") and p:GetAttribute("RaceSlot") == CFG.CrownSlot and (hide or p:GetAttribute("UnderFaceItem")) then
			p:SetAttribute("UnderFaceItem", hide or nil)
			p.Transparency = if hide or char:GetAttribute(CFG.HeadCoveredAttr) == true then 1 else 0
		end
	end
end

function Visuals.clear(char: Model)
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
end

-- Replaces what the character wears on its face. look: a cleaned look (beard, wears).
function Visuals.wear(char: Model, look: any, dye: Color3, skin: Color3)
	Visuals.clear(char)
	hideCrown(char, FaceItems.wearsAt(look, "brow"))
	if not look.beard and #(look.wears or {}) == 0 then return end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	-- kept on the model, so fit() can build it again without knowing the look
	model:SetAttribute("Beard", look.beard)
	model:SetAttribute("Wears", table.concat(look.wears or {}, ","))
	model:SetAttribute("Dye", dye)
	model:SetAttribute("Skin", skin)
	build(char, model, look, dye, skin)
	model.Parent = char
end

-- openHelm: an open helm or a diadem lies where brow items go, so only those hide.
local function setHidden(char: Model, hidden: boolean, openHelm: boolean?)
	local model = char:FindFirstChild(CFG.ModelName)
	if not model then return end
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then
			local item = openHelm and FaceItems.WearById[string.match(p.Name, "^Wear_(%w+)_") or ""]
			local covered = hidden or (item and item.where == "brow")
			p.Transparency = if covered then 1 elseif string.match(p.Name, "_Glass$") then CFG.GlassClear else 0
		end
	end
end

-- Called whenever the armour changes. overPlate: a chestpiece is worn; hidden: a closed helm is; openHelm: an open one is.
function Visuals.fit(char: Model, overPlate: boolean, hidden: boolean, openHelm: boolean?)
	if (char:GetAttribute(CFG.PlateAttr) == true) ~= overPlate then
		char:SetAttribute(CFG.PlateAttr, overPlate)
		local model = char:FindFirstChild(CFG.ModelName)
		local beard = model and FaceItems.BeardById[model:GetAttribute("Beard")]
		if model and beard and beard.plate then
			local wears = string.split(model:GetAttribute("Wears"), ",")
			if wears[1] == "" then wears = {} end
			Visuals.wear(char, { beard = beard.id, wears = wears }, model:GetAttribute("Dye"), model:GetAttribute("Skin"))
		end
	end
	setHidden(char, hidden, openHelm)
end

return Visuals
