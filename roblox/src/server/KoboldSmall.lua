--!strict
-- Purpose: makes the small kobolds out of the full grown ones: their bodies, from the templates in ReplicatedStorage.Creatures, and where what they strike with is.
-- Dependencies: KoboldData (Small, size, template), KoboldReach, ReplicatedStorage.Creatures.
-- Public: bodies(), once before the first one is spawned; reach(kind) -> the rows CreatureStrikes reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("KoboldData")) :: any
local REACH = require(script.Parent:WaitForChild("KoboldReach")) :: any

local KoboldSmall = {}

-- No new meshes: the same ones, scaled with their bones. Rest is where a mesh lies, seen from the spot on the ground under the kobold.
function KoboldSmall.bodies()
	local folder = ReplicatedStorage:FindFirstChild("Creatures")
	if not folder then return end
	for _, def in DATA.Kinds do
		if not def.template or folder:FindFirstChild(def.body) then continue end
		local whole = folder:FindFirstChild(def.template)
		if not (whole and whole:IsA("Model")) then continue end
		local model = whole:Clone()
		model:ScaleTo(whole:GetScale() * def.size)
		for _, piece in model:GetDescendants() do
			if def.tint and piece:IsA("SurfaceAppearance") then piece.Color = def.tint end
			local rest = piece:GetAttribute("Rest")
			if not (piece:IsA("BasePart") and typeof(rest) == "CFrame") then continue end
			local near = rest.Rotation + rest.Position * def.size
			piece:SetAttribute("Rest", near)
			piece.CFrame = near
		end
		model.Name = def.body
		model:SetAttribute("DisplayName", def.body)
		model:SetAttribute("MidFrom", DATA.Small.MidFrom)
		model:SetAttribute("FarFrom", DATA.Small.FarFrom)
		model.Parent = folder
	end
end

function KoboldSmall.reach(kind: string): any
	local rows, size = REACH[DATA.Who[kind]], DATA.Kinds[kind].size
	if not size then return rows end
	local small = {}
	for id, attack in rows do
		local near = {}
		for at, pictures in attack.near do
			near[at] = {}
			for i, lines in pictures do
				near[at][i] = {}
				for n, line in lines do
					local row = table.clone(line)
					for k, x in row do row[k] = x * size end
					near[at][i][n] = row
				end
			end
		end
		small[id] = { hit = attack.hit, free = attack.free, frames = attack.frames, near = near }
	end
	return small
end

return KoboldSmall
