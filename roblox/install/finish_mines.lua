-- Purpose: last touches on the seven mines after arrange_mines.lua and fit_ground.lua, found by walking them in Studio on Dec 31.
-- Needs: ServerStorage.MineModels, ServerStorage.MineGroundBackup, workspace.ElysiumMap. Run once in Edit (a second run changes nothing).
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local models = ServerStorage:WaitForChild("MineModels")
local kept = ServerStorage:WaitForChild("MineGroundBackup")
local map = workspace:WaitForChild("ElysiumMap")

-- 1. the turf wears what the land around it wears in the game (MeadowGround paints the land while playing), and grass grows on it
local TURF = {
	HearthholmDelve = { 92, 102, 64, "Painted_meadow" }, SapphireCave = { 92, 90, 60, "Painted_meadow" },
	RubyCave = { 101, 111, 70, "Painted_meadow" }, CoalCave = { 73, 92, 61, "Painted_meadow" }, EmeraldCave = { 70, 80, 48, "Painted_meadow" }, LeadCave = { 76, 83, 53, "Painted_meadow" }, AmethystCave = { 250, 244, 239, "WS_rock_pass_a" },
}
local function grows(p: BasePart)
	p:SetAttribute("Ground", "Grass")
	CollectionService:AddTag(p, "GrassGround")
end
for site, t in pairs(TURF) do
	for _, p in ipairs(models[site]:GetDescendants()) do
		if p:IsA("MeshPart") and p.Name:match("^Turf") then
			p.Color, p.Material, p.MaterialVariant = Color3.fromRGB(t[1], t[2], t[3]), Enum.Material.Plaster, t[4]
			if t[4] == "Painted_meadow" then grows(p) else p:SetAttribute("Ground", "Rock") end
		end
	end
end
for _, p in ipairs(models:GetDescendants()) do -- leaves carry their own dark colours
	if p:IsA("MeshPart") and p.Name:match("^Foliage_") then p.Color, p.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic end
end

-- 2. unseen floors where the ground of the model is too thin to stand on
local function unseen(parent: Instance, name: string, size: Vector3, cf: CFrame)
	if parent:FindFirstChild(name) then return end
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanTouch, p.CastShadow = name, size, cf, 1, true, false, false
	p.Parent = parent
end
unseen(models.LeadCave, "Patch", Vector3.new(5, 1, 12), CFrame.new(64.6, -4.45, 6) * CFrame.Angles(0, 0, -0.05))
local grate = models.CoalCave.Pieces:FindFirstChild("grate")
local bars = grate and grate:FindFirstChildWhichIsA("MeshPart")
if grate and bars then
	unseen(grate, "Patch", Vector3.new(math.max(bars.Size.X, 0.3), bars.Size.Y, bars.Size.Z), bars.CFrame)
	grate.Patch:SetAttribute("Solid", true)
end

-- fallen rock covers the raw corners of the quarry road in front of the Lead Cave
local lead, origin = models.LeadCave, CFrame.new()
local SCREE = { { -64, 4, -18, 1.6, "c0" }, { -60, 3, -16, 1.2, "c14" }, { -66, 9, -21, 1.6, "c9" }, { -61, 10, -20, 1.4, "c18" }, { -64, 15, -22, 1.3, "c21" }, { -57, 5, -20, 1.4, "c17" }, { -68, 4, -15, 0.8, "c4" }, { -55, 2.6, -16, 0.7, "c20" }, { -60, 16, -23, 1.0, "c12" }, { -62, 3, 18, 1.2, "c14" }, { -66, 4, 20, 1.5, "c0" }, { -58, 4, 20, 1.2, "c9" }, { -62, 10, 23, 1.4, "c18" } }
if not lead:FindFirstChild("Scree") then
	local folder = Instance.new("Folder")
	folder.Name = "Scree"
	for i, r in ipairs(SCREE) do
		local p = lead.Pieces[r[5]]["Move_" .. r[5] .. "_rockd"]:Clone()
		p.Name, p.Size, p.CanCollide, p.CanQuery, p.CastShadow, p.Anchored = "Scree", p.Size * r[4], true, true, true, true
		p.CFrame = origin * CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(i * 0.7, i * 1.9, i * 0.4)
		p.Parent = folder
	end
	folder.Parent = lead
end

-- both sides of every rock sheet are drawn: a few faces look the other way and would be holes into the sky
for _, p in ipairs(models:GetDescendants()) do
	if p:IsA("MeshPart") and (p.Name:match("^Rock") or p.Name:match("^Floor") or p.Name:match("^Land") or p.Name:match("^Turf") or p.Name:match("^CoalFace")) then p.DoubleSided = true end
end

-- 3. the ground round an opening is one sheet with a hole or a hollow in it. Roblox's own collision closes the hole with an unseen lid,
-- so the sheet itself is not solid: every triangle of it gets two thin unseen wedges instead
for _, site in ipairs({ "HearthholmDelve", "SapphireCave", "CoalCave", "AmethystCave", "EmeraldCave" }) do
	local sheet = models[site]:FindFirstChild("Turf_93")
	local ok, mesh = pcall(function() return AssetService:CreateEditableMeshAsync(sheet.MeshContent, { FixedSize = true }) end)
	if sheet and ok and not models[site]:FindFirstChild("Ridge") then
		local folder = Instance.new("Folder")
		folder.Name = "Ridge"
		folder:SetAttribute("GrassGround", sheet:GetAttribute("Ground") == "Grass" or nil)
		local scale = sheet.Size / sheet.MeshSize
		for _, face in ipairs(mesh:GetFaces()) do
			local v = mesh:GetFaceVertices(face)
			local a, b, c = sheet.CFrame * (mesh:GetPosition(v[1]) * scale), sheet.CFrame * (mesh:GetPosition(v[2]) * scale), sheet.CFrame * (mesh:GetPosition(v[3]) * scale)
			local ab, ac, bc = b - a, c - a, c - b -- a becomes the corner across from the longest side
			if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then a, b = b, a end
			ab, ac, bc = b - a, c - a, c - b
			if ac:Cross(ab).Magnitude > 0.05 then
				local right = ac:Cross(ab).Unit
				local up, back = bc:Cross(right).Unit, bc.Unit
				local height = math.max(math.abs(ab:Dot(up)), 0.05)
				for _, w in ipairs({ { (a + b) / 2, right, up, back, math.abs(ab:Dot(back)) }, { (a + c) / 2, -right, up, -back, math.abs(ac:Dot(back)) } }) do
					local p = Instance.new("WedgePart")
					p.Size, p.CFrame = Vector3.new(0.3, height, math.max(w[5], 0.05)), CFrame.fromMatrix(w[1], w[2], w[3], w[4])
					p.Transparency, p.Anchored, p.CanTouch, p.CastShadow = 1, true, false, false
					p.Material = folder:GetAttribute("GrassGround") and Enum.Material.Grass or Enum.Material.Rock
					if folder:GetAttribute("GrassGround") then grows(p) end
					p.Parent = folder
				end
			end
		end
		mesh:Destroy()
		sheet.CanCollide, sheet.CanQuery = false, false
		sheet:SetAttribute("Solid", nil)
		folder.Parent = models[site]
	end
end

-- 4. the birches of the Sapphire Cave stand round the mouth: their hull closed it
local bark = models.SapphireCave:FindFirstChild("Bark_birch_01")
if bark and bark.CollisionFidelity ~= Enum.CollisionFidelity.PreciseConvexDecomposition then
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(bark.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition, RenderFidelity = Enum.RenderFidelity.Precise })
	end)
	if ok then bark:ApplyMesh(made) else warn("[finish] the birches keep their hull: " .. tostring(made)) end
end

-- 5. what stands in the ways goes to the backup, with its old home noted
local function away(thing: Instance, id: string)
	local home = Instance.new("ObjectValue")
	home.Name, home.Value, home.Parent = "Home", thing.Parent, thing
	local f = kept:FindFirstChild(id) or Instance.new("Folder")
	f.Name, f.Parent = id, kept
	thing.Parent = f
end
local approach = { { -72, 35, 156 }, { -68, 34.8, 156 }, { -65, 34.6, 155.9 }, { -62, 34.4, 155.8 }, { -58, 33.9, 155.3 }, { -52.7, 33.1, 153.2 }, { -49.5, 32.5, 150.9 }, { -46, 31.5, 146.4 }, { -44.5, 30.7, 142.7 } }
local o = CFrame.new(-5252, 172, 4912) * CFrame.Angles(0, math.pi, 0)
for _, w in ipairs(approach) do -- unseen steps of the old Amethyst entrance hang over the new way
	local c = o * CFrame.new(w[1], w[2], w[3])
	for _, p in ipairs(workspace:GetPartBoundsInBox(c * CFrame.new(0, 4, 0), Vector3.new(7, 5, 7))) do
		if p.Name == "Walk" and p.Transparency == 1 and p:IsDescendantOf(map) and p.Position.Y > c.Y + 1.2 then away(p, "AmethystCave") end
	end
end
-- 6. Ruby's standing entrance keeps its shape and takes the meadow's own surface (undo: WasMaterial, WasColor)
local old = map:FindFirstChild("CaveEntrances") and map.CaveEntrances:FindFirstChild("RubyCave")
for _, p in ipairs(old and old:GetDescendants() or {}) do
	if p:IsA("MeshPart") and p.Name:find("^CV_ruby_R") and not p:GetAttribute("WasMaterial") then
		p:SetAttribute("WasMaterial", p.Material.Name)
		p:SetAttribute("WasColor", p.Color)
		p.Material, p.MaterialVariant, p.Color = Enum.Material.Plaster, "Painted_meadow", Color3.fromRGB(168, 162, 138)
		p:SetAttribute("Ground", "Grass")
		p:AddTag("GrassGround")
	end
end
print("[finish] the seven mines are finished")
