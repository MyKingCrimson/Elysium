--!strict
-- Purpose: hangs a modelled creature on the character it sits on, as skinned meshes whose bones can be animated.
-- Dependencies: ReplicatedStorage.Creatures[id] (filed by roblox/install/install_creatures.lua). Server only: clients move the bones (KeeperClient).
-- Public: CreatureVisuals.attach(rig, id) -> Model (errors and leaves the rig as it was when it cannot), CreatureVisuals.list() -> { string }.
--
-- A creature template is a Model of skinned MeshParts with the attribute Rest (CFrame, measured from the rig's HumanoidRootPart).
-- Each mesh is welded to the root and never moves by itself. The movement is in its Bones; a bone that several meshes share gets the
-- same Transform in each. Attribute Detail (Near, Mid, Far) says for which distance a mesh is: only Near ones show at first, the client
-- swaps them at the model's attributes MidFrom and FarFrom (studs) and moves only the bones of what shows.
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

local function join(piece: BasePart, root: BasePart, rest: CFrame)
	local weld = Instance.new("Weld")
	weld.Name = "ToRoot"
	weld.Part0, weld.Part1, weld.C0 = root, piece, rest
	weld.Parent = piece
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
			local rest = piece:GetAttribute("Rest")
			assert(typeof(rest) == "CFrame", piece.Name .. " has no Rest")
			piece.CFrame = root.CFrame * rest
			local detail = piece:GetAttribute("Detail")
			piece.Transparency = if detail == nil or detail == "Near" then 0 else 1
			join(piece, root, rest)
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
