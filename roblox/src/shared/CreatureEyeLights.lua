--!strict
-- Purpose: the cold lights in a creature's eyes, as small round points that shine by night too: one for each joint with `light` and `rise` (see EyeCluster), on this client only.
-- Dependencies: ObjectPool, ElysiumTheme.
-- Public: new(known) -> lights? (nil where nothing has eyes); draw(lights, bones, pose, clear): bones as CreatureMeshes keeps them, of the meshes that show; drop(lights).
-- The emissive masks of the models show nothing in this place (seen in Studio, whatever their strength), so the points carry the warning.
-- Each hangs on an attachment of the mesh itself: a point laid down in the world would trail a frame behind a creature that runs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Size = 8, Least = 0.4, -- how wide a point and its haze are at full light, against how far the light rises in its eye; and the share of that at its faintest
	Core = 0.42, Haze = 0.82, -- the bright middle, in shares of the whole; how clear the haze round it is
	Bright = 2.5, -- over 1 the bloom of the sky takes it up
	Front = 0.45, -- how far before the floor of its eye it stands, in shares of its size
	Dark = 0.03, -- less light than this is none
	Far = 160, -- studs
	Most = 60, -- kept ready in the pool
}

type Lamp = { name: string, size: number, rise: number, holder: Attachment?, gui: BillboardGui? }
export type Lights = { lamps: { Lamp } }

local function round(share: number, clear: number): Frame
	local dot = Instance.new("Frame")
	dot.AnchorPoint, dot.Position, dot.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(share, share)
	dot.BackgroundColor3, dot.BackgroundTransparency, dot.BorderSizePixel = Theme.Color.Ink, clear, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot
	return dot
end

local pool = POOL.new(function(): Instance
	local holder = Instance.new("Attachment")
	holder.Name = "EyeLight"
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.LightInfluence, gui.Brightness, gui.MaxDistance = "Point", 0, CFG.Bright, CFG.Far
	round(1, CFG.Haze).Parent = gui
	round(CFG.Core, 0).Parent = gui
	gui.Parent = holder
	return holder
end, CFG.Most)

local CreatureEyeLights = {}

local function out(lamp: Lamp)
	local holder = lamp.holder
	if not holder then return end
	if holder:IsDescendantOf(game) then pool:give(holder) else holder:Destroy() end -- gone with its mesh, it can't be used again
	lamp.holder, lamp.gui = nil, nil
end

function CreatureEyeLights.new(known: { [string]: any }): Lights?
	local lamps: { Lamp } = {}
	for name, part in known do
		if type(part) == "table" and part.light and part.rise then table.insert(lamps, { name = name, size = CFG.Size * part.rise.Magnitude, rise = part.rise.Magnitude, holder = nil, gui = nil }) end
	end
	return if #lamps > 0 then { lamps = lamps } else nil
end

-- clear: 0, or up to 1 as the creature fades or darkens away.
function CreatureEyeLights.draw(lights: Lights, bones: { [string]: { Bone } }, pose: { [string]: CFrame }, clear: number)
	for _, lamp in lights.lamps do
		local at, bone = pose[lamp.name], bones[lamp.name] and bones[lamp.name][1]
		local lit = if at then math.min(at.Position.Magnitude / lamp.rise, 1) * (1 - clear) else 0
		local mesh = bone and bone:FindFirstAncestorWhichIsA("BasePart")
		if lit < CFG.Dark or not bone or not mesh then
			out(lamp)
			continue
		end
		local holder = lamp.holder
		if holder and not holder:IsDescendantOf(game) then
			out(lamp)
			holder = nil
		end
		if not holder then
			holder = pool:take() :: Attachment
			lamp.holder, lamp.gui = holder, holder:FindFirstChildOfClass("BillboardGui")
		end
		if holder.Parent ~= mesh then holder.Parent = mesh end
		holder.CFrame = mesh.CFrame:ToObjectSpace(bone.TransformedWorldCFrame)
		local gui = lamp.gui :: BillboardGui
		local size = lamp.size * (CFG.Least + (1 - CFG.Least) * lit)
		gui.Size = UDim2.fromScale(size, size)
		gui.StudsOffset = Vector3.new(0, 0, CFG.Front * size)
		gui.Brightness = CFG.Bright * lit
	end
end

function CreatureEyeLights.drop(lights: Lights)
	for _, lamp in lights.lamps do out(lamp) end
end

return CreatureEyeLights
