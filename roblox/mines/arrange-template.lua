-- Elysium mines, step 2: turns the seven imported models into the game's mines. Run in Studio (Edit mode). Safe to run again.
-- Before: import the glb files with the 3D Importer (as they are, scale 1, "Import only as a model" on) and put the seven
-- models, named like their files (HearthholmDelve, LeadCave, ...), into ServerStorage.MineImport.
-- After: ServerStorage.MineModels.<Site>, with surfaces, collisions and moving pieces. Mines that are not imported yet are skipped.
local PARTS = {
--PARTS--
}
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Mines")
local source = ServerStorage:FindFirstChild("MineImport")
if not (folder and source) then
	warn("[mines] run install_mines.lua first and put the imported models into ServerStorage.MineImport")
	return
end
local G = require(folder:FindFirstChild("MineConfig"))
local SOLID = { exact = Enum.CollisionFidelity.PreciseConvexDecomposition, hull = Enum.CollisionFidelity.Hull, none = Enum.CollisionFidelity.Box }
local home = ServerStorage:FindFirstChild("MineModels")
if not home then
	home = Instance.new("Folder")
	home.Name = "MineModels"
	home.Parent = ServerStorage
end
local function rgb(c) return Color3.fromRGB(c[1], c[2], c[3]) end

for site, list in pairs(PARTS) do
	local raw = source:FindFirstChild(site)
	if raw then
		local look = require(folder:FindFirstChild("Data"):FindFirstChild(site)).look
		local byName = {}
		for _, d in ipairs(raw:GetDescendants()) do
			if d:IsA("MeshPart") then byName[(d.Name:gsub("%.%d+$", ""))] = d end
		end
		local model = Instance.new("Model")
		model.Name = site
		local pieces = Instance.new("Folder")
		pieces.Name = "Pieces"
		pieces.Parent = model
		local missing, soft, resized = {}, {}, 0
		for _, q in ipairs(list) do
			local name, mat, move = q[1], q[2], q[9]
			local found = byName[name]
			if not found then
				table.insert(missing, name)
			else
				local s = G.Surfaces[mat]
				local p = found:Clone()
				p:ClearAllChildren() -- no pictures from the importer: the surface comes from the game's materials
				local size = Vector3.new(math.max(q[6], 0.05), math.max(q[7], 0.05), math.max(q[8], 0.05))
				if (p.Size - size).Magnitude > 0.05 then resized = resized + 1 end
				p.Name = name
				p.Size = size
				p.CFrame = CFrame.new(q[3], q[4], q[5]) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
				p.Anchored, p.CanTouch, p.Massless = true, false, false
				p.Color = rgb(type(s.colour) == "string" and look[s.colour] or s.colour)
				p.Material = Enum.Material[s.material]
				local stone = s.own == "MineRock" and mat ~= "CoalFace" and look.stone
				if stone and MaterialService:FindFirstChild(stone, true) then
					p.MaterialVariant, p.Color = stone, rgb(look.tint)
				elseif mat == "Floor" and look.ground then
					p.Material = Enum.Material[look.ground] -- a floor of its own kind, plain Roblox sand in the Ruby Cave
				elseif s.own and MaterialService:FindFirstChild(s.own, true) then
					p.MaterialVariant = s.own
					if s.tint then p.Color = rgb(s.tint) end
				end
				local picture = s.picture and ServerStorage:FindFirstChild(s.picture)
				if picture then -- hewn wood: the picture lies along every single beam
					local own = picture:Clone()
					if s.tint then own.Color = rgb(s.tint) end
					own.Parent = p
				end
				p.Reflectance = s.shine or 0
				-- the property alone does not change the real collision: the mesh has to be made with it
				local render = s.fine and Enum.RenderFidelity.Precise or Enum.RenderFidelity.Automatic -- rock pieces must meet without cracks
				local ok, made = pcall(function()
					return AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = SOLID[s.solid], RenderFidelity = render })
				end)
				if ok then
					p:ApplyMesh(made)
					p.Size = size
				else
					table.insert(soft, name)
				end
				p.CanCollide = s.solid ~= "none"
				p.CanQuery = p.CanCollide
				p.CastShadow = p.CanCollide
				if move then
					local m = pieces:FindFirstChild(move)
					if not m then
						m = Instance.new("Model")
						m.Name = move
						m.WorldPivot = CFrame.new()
						m.Parent = pieces
					end
					p:SetAttribute("Solid", p.CanCollide or nil)
					p.Parent = m
				else
					p.Parent = model
				end
			end
		end
		model.WorldPivot = CFrame.new()
		local old = home:FindFirstChild(site)
		if old then old:Destroy() end
		model.Parent = home
		print(("[mines] %s: %d parts%s%s"):format(site, #list - #missing, resized > 0 and (", " .. resized .. " had another size (import scale?)") or "", #missing > 0 and (", MISSING " .. table.concat(missing, " ")) or ""))
		if #soft > 0 then warn("[mines] " .. site .. ": no exact collision for " .. table.concat(soft, " ")) end
	else
		print("[mines] " .. site .. " is not imported yet")
	end
end
