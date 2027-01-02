--!strict
-- Purpose: draws the reef eel (a moray): its skinned mesh stands in the middle of its burrow and moves by MorayMotion; the server says only when, where to and how far it strikes.
-- Dependencies: MorayMotion, MorayRig (animation thread), DiveConfig.Eel, QualityService; ReplicatedStorage.DiveMeshes.Moray and .Moray_Mid (MeshParts with bones). Client only.
-- Public: new(burrow, folder) -> eel; step(eel, dt, now, eye, lampNear) ; drop(eel). The burrow is the server's part "DiveEel" with the attributes Warned, Aim, Reach.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Motion = require(ReplicatedStorage:WaitForChild("MorayMotion")) :: any
local Rig = require(ReplicatedStorage:WaitForChild("MorayRig")) :: any
local EEL = Config.Eel
local LASTS = Motion.Strike.frames / 60

local DiveEel = {}

export type Eel = { burrow: BasePart, folder: Instance, state: any, name: string?, mesh: MeshPart?, bones: { [string]: Bone }, wait: number }

function DiveEel.new(burrow: BasePart, folder: Instance): Eel
	return { burrow = burrow, folder = folder, state = Motion.new(Rig.Parts, burrow.Position.X + burrow.Position.Z), bones = {}, wait = 0 }
end

function DiveEel.drop(e: Eel)
	if e.mesh then
		e.mesh:Destroy()
	end
	e.mesh, e.name = nil, nil
	table.clear(e.bones)
end

-- The nearer mesh or the lighter one. The models may not be there yet: then nothing is drawn, and the bite's warning on the HUD still tells.
local function choose(e: Eel, far: number)
	local near = far < EEL.Fine[Quality.GetLevel()] * (if e.name == "Moray" then 1.1 else 1)
	local name = if near then "Moray" else "Moray_Mid"
	if name == e.name then
		return
	end
	local meshes = ReplicatedStorage:FindFirstChild("DiveMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source or not source:IsA("MeshPart") then
		return
	end
	DiveEel.drop(e)
	local mesh = source:Clone()
	mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = true, false, false, false
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then
			e.bones[bone.Name] = bone
		end
	end
	local root = e.bones.Root
	-- upright, its Root in the middle of the opening; this part is never turned, the movement turns by itself
	mesh.CFrame = CFrame.new(e.burrow.Position) * (if root then root.CFrame:Inverse() else CFrame.new())
	mesh.Parent = e.folder
	e.mesh, e.name = mesh, name
end

function DiveEel.step(e: Eel, dt: number, now: number, eye: Vector3, nearest: Vector3?, lamp: boolean)
	local far = (e.burrow.Position - eye).Magnitude
	if far > EEL.Drawn then
		if e.mesh then
			DiveEel.drop(e)
		end
		return
	end
	e.wait -= dt
	if e.wait <= 0 then
		e.wait = 0.5
		choose(e, far)
	end
	if not e.mesh then
		return
	end
	local warned = e.burrow:GetAttribute("Warned")
	local since: number? = if type(warned) == "number" and warned > 0 then now - warned else nil
	if since and (since < 0 or since > LASTS) then
		since = nil
	end
	local pose = Motion.update(e.state, dt, {
		since = since, aim = e.burrow:GetAttribute("Aim"), reach = e.burrow:GetAttribute("Reach"),
		look = nearest and nearest - e.burrow.Position, lamp = lamp,
	})
	for name, turn in pose do
		local bone = e.bones[name]
		if bone then
			bone.Transform = turn
		end
	end
end

return DiveEel
