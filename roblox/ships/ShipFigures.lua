--!strict
-- Purpose: the bodies of the hired hands on a client: a copy of the dressed figure ShipSailors laid out, or plain pieces until it is there, all as parts that ride the joints of SailorPose.
-- Dependencies: SailorData, SailorPose, ElysiumTheme; ReplicatedStorage.ShipSailors (figures), ReplicatedStorage.LifePropModels (mallet, brush). Client only.
-- Public: ShipFigures.dressed(who) -> is the real figure there, .make(who, name, tool?) -> Figure { model, trim, parts, joints, rests, trims, trimJoints, trimRests, plain, tool? }, .Tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

export type Figure = {
	model: Model, trim: Folder, plain: boolean,
	parts: { BasePart }, joints: { string }, rests: { CFrame }, -- always drawn: limbs, hair, face
	trims: { BasePart }, trimJoints: { string }, trimRests: { CFrame }, -- belts, shoes, tools: near the camera only
	tool: { part: BasePart, both: boolean, at: CFrame }?,
}

local ShipFigures = {}
-- The world's own tools. Both are modelled with the grip at 0 and the head at -Y; at = the middle of the mesh in SailorPose.tool's space.
ShipFigures.Tools = {
	mallet = { model = "PropMallet", both = false, at = CFrame.new(0, 0.36, 0) * CFrame.Angles(math.pi, 0, 0) },
	brush = { model = "PropScrubBrush", both = true, at = CFrame.new(0, -0.78, 0) },
} :: { [string]: { model: string, both: boolean, at: CFrame } }

-- The stand-in for somebody whose figure is not there: { size, colour }.
local PLAIN: { [string]: { any } } = {
	LowerTorso = { Vector3.new(2, 0.4, 1), "Fog" }, UpperTorso = { Vector3.new(2, 1.6, 1), "InkSoft" }, Head = { Vector3.new(1.2, 1.2, 1.2), "Ink" },
	UpperArm = { Vector3.new(1, 1.2, 1), "InkSoft" }, LowerArm = { Vector3.new(0.95, 1.35, 0.95), "Ink" }, UpperLeg = { Vector3.new(1, 1.3, 1), "Fog" }, LowerLeg = { Vector3.new(0.95, 1.25, 0.95), "Fog" }, Foot = { Vector3.new(1, 0.3, 1.05), "Ink" },
}

-- The plan of a figure: what each of its descendants is, read once. Copies keep the order.
type Plan = { [number]: { joint: string, rest: CFrame, trim: boolean } }
local plans: { [string]: Plan } = {}

local whole: { [string]: Model } = {}
local function template(who: string): Model?
	if whole[who] and whole[who].Parent then
		return whole[who]
	end
	local folder = ReplicatedStorage:FindFirstChild("ShipSailors")
	local model = folder and folder:FindFirstChild(who) :: Model?
	if not model then
		return nil
	end
	local n = 0
	for _, d in model:GetDescendants() do
		n += d:IsA("BasePart") and d:GetAttribute("Rest") and 1 or 0
	end
	if n < (model:GetAttribute("Parts") or math.huge) then
		return nil -- still arriving
	end
	whole[who] = model
	return model
end

function ShipFigures.dressed(who: string): boolean
	return template(who) ~= nil
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function plain(who: string, f: Figure)
	local d = SailorData[who]
	for _, name in SailorPose.Pieces do
		local look = PLAIN[name] or PLAIN[string.sub(name, 1, -2)]
		local p = Instance.new("Part")
		p.Size, p.Color = Vector3.new(look[1].X * d.w, look[1].Y * d.h / 0.82, look[1].Z), Theme.Color[look[2]]
		p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Fabric, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		still(p)
		p.Parent = f.model
		local joint, at = SailorPose.hang(who, name)
		local m = d.parts[name]
		table.insert(f.parts, p)
		table.insert(f.joints, joint)
		table.insert(f.rests, CFrame.new(m[1] - at.X, m[2] - at.Y, m[3]))
	end
end

function ShipFigures.make(who: string, name: string, tool: string?): Figure
	local trim = Instance.new("Folder")
	trim.Name = "Trim"
	local source = template(who)
	local f: Figure = {
		model = source and source:Clone() or Instance.new("Model"), trim = trim, plain = source == nil,
		parts = {}, joints = {}, rests = {}, trims = {}, trimJoints = {}, trimRests = {}, tool = nil,
	}
	f.model.Name = name
	if source then
		local plan = plans[who]
		if not plan then
			plan = {}
			for i, d in source:GetDescendants() do
				if d:IsA("BasePart") then
					plan[i] = { joint = d:GetAttribute("Joint") :: string, rest = d:GetAttribute("Rest") :: CFrame, trim = d:GetAttribute("Trim") == true }
				end
			end
			plans[who] = plan
		end
		local all = f.model:GetDescendants()
		for i, is in plan do
			local p = all[i] :: BasePart
			table.insert(is.trim and f.trims or f.parts, p)
			table.insert(is.trim and f.trimJoints or f.joints, is.joint)
			table.insert(is.trim and f.trimRests or f.rests, is.rest)
			if is.trim then
				p.Parent = trim
			end
		end
	else
		plain(who, f)
	end
	local held = tool and ShipFigures.Tools[tool]
	local props = held and ReplicatedStorage:FindFirstChild("LifePropModels")
	local mesh = props and held and props:FindFirstChild(held.model)
	if mesh and held and mesh:IsA("BasePart") then
		local p = mesh:Clone()
		still(p)
		p.CastShadow = false
		p.Parent = trim
		f.tool = { part = p, both = held.both, at = held.at }
	end
	return f
end

return ShipFigures
