--!strict
-- Purpose: hangs a modelled creature on the character it sits on, as pieces that can be animated.
-- Dependencies: ReplicatedStorage.Creatures[id] (filed by roblox/install/install_creatures.lua). Server only: clients move the pieces (KeeperClient).
-- Public: CreatureVisuals.attach(rig, id) -> Model (errors and leaves the rig as it was when it cannot), CreatureVisuals.list() -> { string }.
--
-- A creature template is a Model of MeshParts named after their piece, with the attributes Pivot (Vector3), Rest (CFrame),
-- both measured from the rig's HumanoidRootPart, and ParentPiece (string; missing on the piece that hangs on the rig itself).
-- Every piece gets one Motor6D of its own name at its pivot. Its axes are the root's, so a Transform means the same on every piece.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureVisuals = {}

local CFG = {
	Folder = "Creatures",
	DefaultTag = "KeeperBody", -- a template's attribute BodyTag wins
}

local function template(id: string): Model?
	local folder = ReplicatedStorage:FindFirstChild(CFG.Folder)
	local found = folder and folder:FindFirstChild(id)
	return if found and found:IsA("Model") then found else nil
end

function CreatureVisuals.list(): { string }
	local ids = {}
	local folder = ReplicatedStorage:FindFirstChild(CFG.Folder)
	for _, child in if folder then folder:GetChildren() else {} do
		if child:IsA("Model") then table.insert(ids, child.Name) end
	end
	table.sort(ids)
	return ids
end

local function join(piece: BasePart, holder: BasePart, holderRest: CFrame)
	local at = CFrame.new(piece:GetAttribute("Pivot") :: Vector3)
	local motor = Instance.new("Motor6D")
	motor.Name = piece.Name
	motor.Part0, motor.Part1 = holder, piece
	motor.C0 = holderRest:Inverse() * at
	motor.C1 = (piece:GetAttribute("Rest") :: CFrame):Inverse() * at
	motor.Parent = piece
end

function CreatureVisuals.attach(rig: Model, id: string): Model
	local source = template(id)
	assert(source, "no creature " .. id)
	local root = rig:FindFirstChild("HumanoidRootPart")
	assert(root and root:IsA("BasePart"), rig.Name .. " has no root")
	local old = rig:FindFirstChild(id)
	local body = source:Clone()
	local ok, err = pcall(function()
		for _, piece in body:GetChildren() do
			if not piece:IsA("BasePart") then continue end
			-- weightless and untouchable: the sleeper moves, fights and is hit as if it were not there
			piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery, piece.Massless = false, false, false, false, true
			piece.CFrame = root.CFrame * (piece:GetAttribute("Rest") :: CFrame)
			local above = piece:GetAttribute("ParentPiece")
			if above then
				local holder = body:FindFirstChild(above :: string)
				assert(holder and holder:IsA("BasePart"), piece.Name .. " hangs on " .. tostring(above) .. ", which is missing")
				join(piece, holder, holder:GetAttribute("Rest") :: CFrame)
			else
				join(piece, root, CFrame.identity)
			end
		end
		body.Parent = rig
	end)
	if not ok then
		body:Destroy()
		error(err, 0)
	end
	if old then old:Destroy() end
	CollectionService:AddTag(body, (body:GetAttribute("BodyTag") or CFG.DefaultTag) :: string) -- last, so whoever listens finds it whole
	return body
end

return CreatureVisuals
