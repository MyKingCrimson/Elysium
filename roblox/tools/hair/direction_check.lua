-- Purpose: shows whether Studio imported the hair, beard and face item meshes back to front, and sets CFG.Turn to match.
--   Studio, EDIT mode, after install_hair.lua and install_face.lua. SET = nil puts two test heads near the camera, each with a red
--   nose on the face side: LEFT as the files landed, RIGHT turned half round. The right head shows its face, hair behind it: nothing to
--   do. The LEFT head looks right instead (hair hides the right one's face): run again with SET = "as imported". SET removes the heads.
-- Dependencies: ReplicatedStorage.HairData, HairShapes, HairMeshes, FaceItems, FaceItemShapes, FaceItemMeshes. Report: printed.

local SET: string? = nil -- nil = look, "turned" (what the installers write), "as imported"

local RS = game:GetService("ReplicatedStorage")
local NAME = "ElysiumDirectionCheck"
local HEAD_AT = { Vector3.new(-2, 0, -8), Vector3.new(2, 0, -8) } -- from the camera
local LINES = { ["turned"] = "Turn = CFrame.Angles(0, math.pi, 0),", ["as imported"] = "Turn = CFrame.identity," }

local old = workspace:FindFirstChild(NAME)
if old then old:Destroy() end

if SET then
	local want = assert(LINES[SET], "direction_check: SET must be nil, \"turned\" or \"as imported\"")
	local plan = {}
	for _, name in ipairs({ "HairData", "FaceItems" }) do -- first look, then write: both or none
		local module = RS:FindFirstChild(name)
		assert(module, "direction_check: no " .. name)
		local from, to
		for _, line in pairs(LINES) do
			local a, b = string.find(module.Source, line, 1, true)
			if a then from, to = a, b end
		end
		assert(from, "direction_check: no Turn line in " .. name .. "; nothing written")
		table.insert(plan, { module, string.sub(module.Source, 1, from - 1) .. want .. string.sub(module.Source, to + 1) })
	end
	for _, p in ipairs(plan) do
		p[1].Source = p[2]
		print("direction_check: " .. p[1].Name .. " is now " .. SET)
	end
	return
end

local function row(list, id)
	for _, r in ipairs(list) do
		if r.id == id then return r end
	end
	error("direction_check: no " .. id)
end
local face = require(RS.FaceItemShapes:Clone())
local PIECES = {
	{ RS.HairMeshes, "Hair_HighTail_", row(require(RS.HairShapes:Clone()).Styles, "HighTail").meshes },
	{ RS.FaceItemMeshes, "Wear_ForgeGoggles_", row(face.Wears, "ForgeGoggles").meshes },
	{ RS.FaceItemMeshes, "Beard_Smith_", row(face.Beards, "Smith").meshes },
}
local holder = Instance.new("Model")
holder.Name = NAME
local function block(name, size, color, at)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.CFrame, p.Anchored = name, size, color, at, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = holder
end
local camera = workspace.CurrentCamera.CFrame
for i, from in ipairs(HEAD_AT) do
	-- three quarters toward the camera, so the face and the back of the hair both show
	local at = CFrame.new(camera:PointToWorldSpace(from)) * (camera - camera.Position) * CFrame.Angles(0, math.rad(125), 0)
	local turn = if i == 1 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	block("Head", Vector3.new(1.2, 1.2, 1.2), Color3.new(0.8, 0.7, 0.6), at)
	block("Nose", Vector3.new(0.15, 0.15, 0.5), Color3.new(1, 0, 0), at * CFrame.new(0, -0.1, -0.8))
	for _, piece in ipairs(PIECES) do
		for _, shape in ipairs(piece[3]) do
			local template = piece[1]:FindFirstChild(piece[2] .. shape.channel)
			assert(template, "direction_check: mesh missing: " .. piece[2] .. shape.channel)
			local p = template:Clone()
			p.Size, p.Anchored = Vector3.new(table.unpack(shape.size)), true
			p.CFrame = at * CFrame.new(table.unpack(shape.offset)) * turn
			p.Parent = holder
		end
	end
end
holder.Parent = workspace
print("direction_check: LEFT as imported, RIGHT turned (what the installers use now). The red nose is the face.")
