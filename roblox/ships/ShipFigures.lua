--!strict
-- Purpose: the bodies of the hired hands on a client: a copy of the dressed figure ShipSailors laid out, or plain pieces until it is there, all as parts that ride the joints of SailorPose.
-- Dependencies: SailorData, SailorPose, ShipBody, ElysiumTheme; ReplicatedStorage.ShipSailors (figures), ReplicatedStorage.LifePropModels (mallet, brush). Client only.
-- Public: ShipFigures.dressed(who) -> is the real figure there, .make(who, name, tool?) -> Figure { model, trim, parts, joints, rests, trims, trimJoints, trimRests, plain, tool? }, .give(figure) (kept for the next who needs one; never use it afterwards), .Tools.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

export type Figure = {
	model: Model, trim: Folder, plain: boolean,
	parts: { BasePart }, joints: { string }, rests: { CFrame }, -- always drawn: limbs, head, hair
	trims: { BasePart }, trimJoints: { string }, trimRests: { CFrame }, -- belts, shoes, eyes, tools: near the camera only
	limbs: { { part: BasePart, joint: string, rest: CFrame } }, -- one for each joint: these are moved, everything else hangs on them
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

local SMALL = 0.75 -- studs: a piece thinner than this both ways is drawn near by only
local ARRIVE = 5 -- seconds a figure whose parts are all there may still wait for its clothes, meshes and pictures

local whole: { [string]: Model } = {}
local began: { [string]: number } = {} -- when all the parts of somebody had arrived
local function template(who: string): Model?
	if whole[who] and whole[who].Parent then
		return whole[who]
	end
	local folder = ReplicatedStorage:FindFirstChild("ShipSailors")
	local model = folder and folder:FindFirstChild(who) :: Model?
	if not model then
		return nil
	end
	local all, n = model:GetDescendants(), 0
	for _, d in all do
		n += d:IsA("BasePart") and d:GetAttribute("Rest") and 1 or 0
	end
	if n < (model:GetAttribute("Parts") or math.huge) then
		return nil -- still arriving
	end
	began[who] = began[who] or workspace:GetServerTimeNow()
	if #all < (model:GetAttribute("All") or 0) and workspace:GetServerTimeNow() - began[who] < ARRIVE then
		return nil -- the parts are there, what they wear is not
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

-- Eyes, lips, hair ties: nothing of them is left to see where belts and shoes are put away, so they go with them. Hands stay: an arm would end in a stump.
local function small(p: BasePart): boolean
	local s = p.Size
	local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
	return not p.CastShadow and middle < SMALL and string.find(p.Name, "Hand$") == nil
end

-- Bodies put aside: a crew that shrinks, grows or changes ships takes them from here. Making one costs a copy of two dozen parts with their pictures.
local KEEP = 32
local spare: { [string]: { any } } = {}
local kept = 0

function ShipFigures.give(f: any)
	f.model.Parent, f.trim.Parent = nil, nil
	if f.plain or kept >= KEEP then
		f.model:Destroy()
		f.trim:Destroy()
		return
	end
	kept += 1
	spare[f.key] = spare[f.key] or {}
	table.insert(spare[f.key], f)
end

local function again(key: string, name: string): Figure?
	local list = spare[key]
	local f = list and table.remove(list)
	if not f then
		return nil
	end
	kept -= 1
	f.model.Name = name
	return f
end

local build: (who: string, name: string, tool: string?) -> Figure
function ShipFigures.make(who: string, name: string, tool: string?): Figure
	local key = who .. (tool or "")
	local f: any = again(key, name)
	if not f then
		f = build(who, name, tool)
		f.key = key
	end
	return f
end

function build(who: string, name: string, tool: string?): Figure
	local trim = Instance.new("Folder")
	trim.Name = "Trim"
	local source = template(who)
	local f: Figure = {
		model = source and source:Clone() or Instance.new("Model"), trim = trim, plain = source == nil,
		parts = {}, joints = {}, rests = {}, trims = {}, trimJoints = {}, trimRests = {}, limbs = {}, tool = nil,
	}
	f.model.Name = name
	if source then
		-- each copy is read by what its parts say of themselves. Never by their place in a list: what arrives late moves every place behind it
		for _, d in f.model:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			local joint, rest = d:GetAttribute("Joint"), d:GetAttribute("Rest")
			if type(joint) ~= "string" or typeof(rest) ~= "CFrame" then
				d.Transparency = 1 -- belongs to nobody's body: it would stay behind in the middle of the world
			elseif d:GetAttribute("Trim") == true or small(d) then
				table.insert(f.trims, d)
				table.insert(f.trimJoints, joint)
				table.insert(f.trimRests, rest)
				d.Parent = trim
			else
				table.insert(f.parts, d)
				table.insert(f.joints, joint)
				table.insert(f.rests, rest)
			end
		end
	else
		plain(who, f)
	end
	-- the first piece of each joint carries the others of it: hair rides the head, a shoe the foot
	local first: { [string]: any } = {}
	local function hangs(parts: { BasePart }, joints: { string }, rests: { CFrame })
		for n, p in parts do
			local limb = first[joints[n]]
			if limb then
				ShipBody.weld(p, limb.part, limb.rest:Inverse() * rests[n])
			else
				limb = { part = p, joint = joints[n], rest = rests[n] }
				first[joints[n]] = limb
				table.insert(f.limbs, limb)
			end
		end
	end
	hangs(f.parts, f.joints, f.rests)
	hangs(f.trims, f.trimJoints, f.trimRests)
	local hum = f.model:FindFirstChildOfClass("Humanoid")
	if hum then -- only because drawn clothes need one: it may not think, walk, fall or die
		hum.EvaluateStateMachine = false
		for _, state in Enum.HumanoidStateType:GetEnumItems() do
			if state ~= Enum.HumanoidStateType.None and state ~= Enum.HumanoidStateType.Physics then
				hum:SetStateEnabled(state, false)
			end
		end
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
