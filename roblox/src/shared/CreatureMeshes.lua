--!strict
-- Purpose: the skinned meshes of one creature on this client: which of its shapes and details show, their bones, tint and fade. They may stream in later, or go.
-- Dependencies: QualityService, CreatureEyeLights. Meshes as roblox/install/install_creatures.lua files them (attributes Detail, Shape, Rest; the model's MidFrom, FarFrom).
-- Public: new(model, known, glow?) -> view; choose(view, dist); pose(view, pose); place(view, root, origin); shape(view, { [shape]: true }?); tint(view, dark); fade(view, fade); drop(view).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local LIGHTS = require(ReplicatedStorage:WaitForChild("CreatureEyeLights")) :: any

local CFG = {
	-- the lighter meshes come this much nearer on the lower quality levels; and a body changes back only when it is this much closer again
	Detail = { [0] = 0.5, [1] = 0.75, [2] = 1, [3] = 1 }, Keep = 0.9,
	Glow = 3, -- EmissiveStrength of the points of light in its eyes; the engine shows nothing of it in this place, so CreatureEyeLights draws them
}
local NONE = {}
local DETAILS = { "Near", "Mid", "Far" }

type Look = { inst: BasePart | SurfaceAppearance, color: Color3, glow: number? } -- glow: its lights, drawn in its emissive mask
export type Set = { bones: { [string]: { Bone } }, pieces: { BasePart } }
export type Shape = { sets: { [string]: Set }, detail: string }
export type View = {
	model: Model, known: { [string]: any }, shapes: { [string]: Shape }, on: { [string]: boolean }?,
	glow: number, lights: any, tints: { Look }, dark: number, faded: number, links: { RBXScriptConnection },
}

local CreatureMeshes = {}

local function shapeOf(view: View, mesh: Instance?): (Shape, string)
	local name = (mesh and mesh:GetAttribute("Shape") or "") :: string
	local shape = view.shapes[name]
	if not shape then
		shape = { sets = {}, detail = "Near" }
		for _, detail in DETAILS do shape.sets[detail] = { bones = {}, pieces = {} } end
		view.shapes[name] = shape
	end
	return shape, name
end

local function setOf(view: View, mesh: Instance?): Set
	local shape = shapeOf(view, mesh)
	local detail = mesh and mesh:GetAttribute("Detail")
	return shape.sets[if type(detail) == "string" and shape.sets[detail] then detail else "Near"]
end

local function shows(view: View, name: string): boolean
	local on = view.on
	return on == nil or name == "" or on[name] == true
end

-- What shows now has the transparency of the moment, everything else is hidden.
local function reveal(view: View, name: string)
	local shape = view.shapes[name]
	for detail, set in shape.sets do
		local seen = if detail == shape.detail and shows(view, name) then view.faded else 1
		for _, part in set.pieces do part.Transparency = seen end
	end
end

local function take(view: View, inst: Instance)
	if inst:IsA("Bone") then
		if view.known[inst.Name] then
			local bones = setOf(view, inst:FindFirstAncestorWhichIsA("BasePart")).bones
			bones[inst.Name] = bones[inst.Name] or {}
			table.insert(bones[inst.Name], inst)
		end
	elseif inst:IsA("BasePart") then
		local shape, name = shapeOf(view, inst)
		local set = setOf(view, inst)
		table.insert(set.pieces, inst)
		table.insert(view.tints, { inst = inst, color = inst.Color })
		inst.Transparency = if set == shape.sets[shape.detail] and shows(view, name) then view.faded else 1
	elseif inst:IsA("SurfaceAppearance") then
		local glow = if inst.EmissiveMaskContent ~= Content.none then view.glow else nil
		if glow then inst.EmissiveStrength = glow * (1 - view.dark) end
		table.insert(view.tints, { inst = inst, color = inst.Color, glow = glow })
	end
end

local function lose(view: View, inst: Instance)
	if not (inst:IsA("Bone") or inst:IsA("BasePart") or inst:IsA("SurfaceAppearance")) then return end
	for _, shape in view.shapes do
		for _, set in shape.sets do
			for _, list in { set.pieces :: { any }, set.bones[inst.Name] or {} :: { any } } do
				local at = table.find(list, inst)
				if at then table.remove(list, at) end
			end
		end
	end
	for i = #view.tints, 1, -1 do
		if view.tints[i].inst == inst then table.remove(view.tints, i) end
	end
end

-- known: the names of the bones that will be moved. glow: how strongly its lights shine.
function CreatureMeshes.new(model: Model, known: { [string]: any }, glow: number?): View
	local view: View = { model = model, known = known, shapes = {}, on = nil, glow = glow or CFG.Glow, lights = LIGHTS.new(known), tints = {}, dark = 0, faded = 0, links = {} }
	for _, inst in model:GetDescendants() do take(view, inst) end
	table.insert(view.links, model.DescendantAdded:Connect(function(inst) take(view, inst) end))
	table.insert(view.links, model.DescendantRemoving:Connect(function(inst) lose(view, inst) end))
	return view
end

-- The meshes for this distance; a set that has not arrived is passed over for the next finer, or any that has.
function CreatureMeshes.choose(view: View, dist: number)
	local scale = CFG.Detail[QualityService.GetLevel()] or 1
	local model = view.model
	local from = { 0, (model:GetAttribute("MidFrom") or math.huge) :: number, (model:GetAttribute("FarFrom") or math.huge) :: number }
	for name, shape in view.shapes do
		local wanted = 1
		for i = 2, 3 do
			local keep = if i <= (table.find(DETAILS, shape.detail) or 1) then CFG.Keep else 1
			if dist > from[i] * scale * keep then wanted = i end
		end
		-- a set is whole once it has as many meshes as the fullest one: never a body without its head
		local all = 0
		for _, set in shape.sets do all = math.max(all, #set.pieces) end
		while wanted > 1 and #shape.sets[DETAILS[wanted]].pieces < all do wanted -= 1 end
		while wanted < 3 and #shape.sets[DETAILS[wanted]].pieces < all do wanted += 1 end
		if shape.detail ~= DETAILS[wanted] then
			shape.detail = DETAILS[wanted]
			reveal(view, name)
		end
	end
end

-- Every bone rests with the axes of the creature, so the pose is its Transform as it is. Only the meshes that show are moved.
function CreatureMeshes.pose(view: View, pose: { [string]: CFrame })
	local eyes: { [string]: { Bone } } = NONE
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		local bones = shape.sets[shape.detail].bones
		for bone, list in bones do
			local cf = pose[bone]
			if cf then
				for _, one in list do one.Transform = cf end
			end
		end
		if bones.Light1 then eyes = bones end
	end
	if view.lights then LIGHTS.draw(view.lights, eyes, pose, math.max(view.dark, view.faded)) end
end

-- Puts the meshes where this client sees the creature: `origin` is the point its model was made about. The server's own place of the root stays as it is.
function CreatureMeshes.place(view: View, root: BasePart, origin: CFrame)
	local off = root.CFrame:Inverse() * origin
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		for _, piece in shape.sets[shape.detail].pieces do
			local weld, rest = piece:FindFirstChild("ToRoot"), piece:GetAttribute("Rest")
			if weld and weld:IsA("Weld") and typeof(rest) == "CFrame" then weld.C0 = off * rest end
		end
	end
end

-- Which shapes show (nil: all of them).
function CreatureMeshes.shape(view: View, on: { [string]: boolean }?)
	if view.on == on then return end
	view.on = on
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.tint(view: View, dark: number)
	if view.dark == dark then return end
	view.dark = dark
	for _, look in view.tints do
		local inst = look.inst :: any
		inst.Color = look.color:Lerp(Color3.new(), dark)
		if look.glow then inst.EmissiveStrength = look.glow * (1 - dark) end
	end
end

function CreatureMeshes.fade(view: View, faded: number)
	if view.faded == faded then return end
	view.faded = faded
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.drop(view: View)
	for _, link in view.links do link:Disconnect() end
	table.clear(view.links)
	if view.lights then LIGHTS.drop(view.lights) end
end

return CreatureMeshes
