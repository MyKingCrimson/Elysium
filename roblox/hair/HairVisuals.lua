--!strict
-- Purpose: puts a modelled hairstyle on a character's head, dyes it, and hides or trims it under helms (server and previews).
-- Dependencies: ReplicatedStorage.HairData, HairCaps (generated), HairMeshes (imported MeshParts). Reads the character's
--   attribute ElysiumHairCap, which ArmorVisuals sets before it calls setHidden: "cap" = only the hair below the brow band.
-- Public API: wear(char, styleId, dye, skin) -> boolean, clear(char), isWorn(char), setHidden(char, hidden), dropAvatarHair(char).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HairData = require(ReplicatedStorage:WaitForChild("HairData")) :: any
local HairCaps = require(ReplicatedStorage:WaitForChild("HairCaps")) :: any
local CFG = HairData.CFG

local HairVisuals = {}

local function vector(a: { number }): Vector3
	return Vector3.new(a[1], a[2], a[3])
end

local function colorOf(channel: string, dye: Color3, skin: Color3): Color3
	if channel == "Tie" then return CFG.TieColor end
	if channel == "Stubble" then return dye:Lerp(skin, CFG.StubbleSkin) end
	return dye
end

function HairVisuals.clear(char: Model)
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
end

function HairVisuals.isWorn(char: Model): boolean
	return char:FindFirstChild(CFG.ModelName) ~= nil
end

-- The avatar's own hair goes when a modelled style (or a bald head) is chosen.
function HairVisuals.dropAvatarHair(char: Model)
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then acc:Destroy() end
	end
end

-- One hair mesh on the head. pivot: where it swings from; nil for hair that sits still.
local function hang(head: BasePart, template: BasePart, shape: any, pivotAt: { number }?, color: Color3): BasePart
	local scale = head.Size.Y / CFG.HeadHeight
	local p = template:Clone()
	p.Size = vector(shape.size) * scale
	p.Color = color
	p.Material = shape.channel == "Tie" and Enum.Material.Metal or Enum.Material.SmoothPlastic
	p.Anchored, p.Massless = false, true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	local rest = CFrame.new(vector(shape.offset) * scale)
	local pivot = CFrame.new(pivotAt and vector(pivotAt) * scale or rest.Position)
	local swings = shape.channel == "Swing"
	local weld = Instance.new("Weld")
	weld.Name = swings and CFG.SwingWeld or "HairWeld"
	weld.Part0, weld.Part1 = head, p
	weld.C0 = pivot
	weld.C1 = (pivot:Inverse() * rest * CFG.Turn):Inverse()
	p.CFrame = head.CFrame * rest * CFG.Turn
	weld.Parent = p
	if swings then CollectionService:AddTag(p, CFG.SwingTag) end
	return p
end

-- Shows what the headgear leaves in sight. The trimmed mesh exists only while an open helm is worn.
local function refresh(char: Model, model: Model)
	local styleId = model:GetAttribute("Style") :: string
	local hidden = model:GetAttribute("Hidden") == true
	local cap = not hidden and char:GetAttribute(CFG.CapAttribute) == "cap" and HairCaps[styleId] or nil
	local capName = CFG.CapPrefix .. styleId
	local trimmed = model:FindFirstChild(capName)
	if trimmed and not (cap and cap.size) then
		trimmed:Destroy()
	elseif cap and cap.size and not trimmed then
		local head, folder = char:FindFirstChild("Head") :: BasePart?, ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
		local template = folder and folder:FindFirstChild(capName)
		if head and template and template:IsA("BasePart") then
			hang(head, template, cap, nil, model:GetAttribute("Dye") :: Color3).Parent = model
		end
	end
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= capName then
			local shown = not hidden and (not cap or cap.keep[string.match(p.Name, "_(%a+)$")])
			p.Transparency = shown and 0 or 1
		end
	end
end

function HairVisuals.setHidden(char: Model, hidden: boolean)
	local model = char:FindFirstChild(CFG.ModelName)
	if not (model and model:IsA("Model")) then return end
	model:SetAttribute("Hidden", hidden)
	refresh(char, model)
end

-- Replaces the hair the character wears. False when the style has no mesh in the place (the head stays bare).
function HairVisuals.wear(char: Model, styleId: string, dye: Color3, skin: Color3): boolean
	HairVisuals.clear(char)
	local style = HairData.ById[styleId]
	local head = char:FindFirstChild("Head") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CFG.MeshFolder)
	if not (style and head and folder) then return false end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	model:SetAttribute("Style", styleId)
	model:SetAttribute("Dye", dye)
	for _, shape in ipairs(style.meshes) do
		local template = folder:FindFirstChild("Hair_" .. styleId .. "_" .. shape.channel)
		if template and template:IsA("BasePart") then
			hang(head, template, shape, style.pivot, colorOf(shape.channel, dye, skin)).Parent = model
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return false
	end
	refresh(char, model)
	model.Parent = char
	return true
end

return HairVisuals
