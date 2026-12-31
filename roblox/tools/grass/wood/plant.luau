local map = workspace:FindFirstChild("ElysiumMap")
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
if not map or not map:FindFirstChild("Ground") then return "stopped, nothing changed: no ElysiumMap.Ground" end
if not map:FindFirstChild("WindingWays") then return "stopped, nothing changed: the winding paths (step 2 of the woods repairs) come first" end
local starter = game:GetService("StarterPlayer").StarterPlayerScripts

-- one model of every kind to copy: tree groups from the store of clean ones, the rest from what stands in the woods
local store = SS:FindFirstChild("ForestClumps2")
local want, kinds = {}, {}
for line in string.gmatch(ROWS, "[^\n]+") do want[string.match(line, "^[^,]+")] = true end
for n in want do
	local m = store and store:FindFirstChild(n)
	if m and m:FindFirstChild("Trunk") then kinds[n] = m end
end
for _, s in { "OldWarWood", "HollowWood", "VineWood", "ElvenWood", "GoldenWood", "WorkingWood", "TimberRiver", "RoadFields", "Forests", "WoodDetail" } do
	local f = map:FindFirstChild(s)
	if f then
		for _, d in f:GetDescendants() do
			if want[d.Name] and not kinds[d.Name] and (d:IsA("MeshPart") or d:IsA("Model") and d:FindFirstChild("Trunk") or d.Name == "Sunbeam" and d:FindFirstChildOfClass("Beam")) then kinds[d.Name] = d end
		end
	end
end
local missing = {}
for n in want do if not kinds[n] then table.insert(missing, n) end end
if #missing > 0 then return "stopped, nothing changed: no model to copy for " .. table.concat(missing, ", ") end

-- the wood's own grass: warmer, lower, with open leaf floor between
local meadow = RS:FindFirstChild("GrassMeadow")
local text = meadow and meadow.Source
if not text then return "stopped, nothing changed: no GrassMeadow" end
for i, e in GRASS do
	local a, b = string.find(text, e[1], 1, true)
	if a then text = string.sub(text, 1, a - 1) .. e[2] .. string.sub(text, b + 1)
	elseif not string.find(text, e[2], 1, true) then return "stopped, nothing changed: line " .. i .. " of the forest grass is not the known one" end
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances = { map.Ground }
local function land(x, z) return workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1500, 0), rays) end

local own = map:FindFirstChild("OldWarWoodStretch")
if own then own:Destroy() end
-- what stands there already: no tree grows into another
local trunks = {}
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and (d.Name == "Trunk" or string.match(d.Name, "^WarTree") or string.match(d.Name, "Birch")) then
		local p = d.Position
		if math.abs(p.X + 6905) < 420 and math.abs(p.Z + 2095) < 420 then table.insert(trunks, p) end
	end
end

local home = Instance.new("Folder")
home.Name = "OldWarWoodStretch"
local F = {}
for _, n in { "Wood", "Look", "Plants", "Walk", "Light" } do F[n] = Instance.new("Folder") F[n].Name, F[n].Parent = n, home end
local made, parts, skipped, off = {}, 0, 0, 0

for line in string.gmatch(ROWS, "[^\n]+") do
	local r = string.split(line, ",")
	local name, x, z, size, yaw, lx, lz, lean, solid, tint, folder, lay, up, side = r[1], tonumber(r[2]), tonumber(r[3]), tonumber(r[4]), tonumber(r[5]), tonumber(r[6]), tonumber(r[7]), tonumber(r[8]), tonumber(r[9]), tonumber(r[10]), r[11], r[12] == "1", tonumber(r[13]), tonumber(r[14])
	local hit = land(x, z)
	if not hit then off += 1 continue end
	local at = hit.Position
	local from = kinds[name]
	if name == "Sunbeam" then
		local c = Instance.new("Part")
		c.Name, c.Size, c.Anchored, c.Transparency = "SunPatch", Vector3.one, true, 1
		c.CanCollide, c.CanQuery, c.CanTouch, c.CastShadow = false, false, false, false
		c.CFrame = CFrame.lookAt(at + SUN * 21, at)
		c:SetAttribute("Foot", at)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = c, c
		a.Position, b.Position = c.CFrame:PointToObjectSpace(at + SUN * 44), c.CFrame:PointToObjectSpace(at)
		local beam = from:FindFirstChildOfClass("Beam"):Clone()
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Parent = c
		local lamp = Instance.new("SpotLight")
		lamp.Face, lamp.Angle, lamp.Range, lamp.Shadows = Enum.NormalId.Front, 44, 34, false
		lamp.Brightness, lamp.Color = 2.6, Color3.fromRGB(255, 208, 140)
		lamp.Parent = c
		c.Parent = F.Light
		parts += 1
		continue
	end
	local tree = from:IsA("Model")
	local blocked = false
	if tree or name == "Birch" then
		local room = if size > 34 then 8 else 4
		for _, t in trunks do if (t.X - x) ^ 2 + (t.Z - z) ^ 2 < room * room then blocked = true break end end
	end
	if blocked then skipped += 1 continue end
	local c = from:Clone()
	local body = if tree then c:FindFirstChild("Trunk") else c
	local k = if tree then size / body.Size.Y else size / body.Size.X -- trees by their height, the rest by their width
	local turn = CFrame.Angles(0, yaw, 0)
	local tip = if lean > 0 then CFrame.fromAxisAngle(Vector3.yAxis:Cross(Vector3.new(lx, 0, lz)).Unit, lean) else CFrame.identity
	if lay and hit.Normal.Y < 0.999 then tip = CFrame.fromAxisAngle(Vector3.yAxis:Cross(hit.Normal).Unit, math.acos(math.clamp(hit.Normal.Y, -1, 1))) end
	local sink = if tree or name == "Birch" then 0.6 elseif name == "FallenLog" then 1 elseif name == "MossRock" then 1.2 * k elseif name == "BankStone" then 0.2 elseif lay then 0.02 else 0.15
	if tree then
		c:ScaleTo(c:GetScale() * k)
		c:PivotTo(CFrame.new(at) * tip * turn * CFrame.new(0, body.Size.Y / 2 - sink, 0) * body.CFrame:Inverse() * c:GetPivot())
		if math.abs(side) >= 46 then c:SetAttribute("FarAt", 260) end -- the rows behind go over to their light far shapes early
		local leaves = c:FindFirstChild("Leaves")
		if leaves then local q = leaves.Color leaves.Color = Color3.new(math.min(1, q.R * tint), math.min(1, q.G * tint), math.min(1, q.B * tint)) end
	else
		c.Size = body.Size * k
		c.CFrame = CFrame.new(at + Vector3.new(0, up, 0)) * tip * turn * CFrame.new(0, c.Size.Y / 2 - sink, 0)
	end
	for _, q in if tree then c:GetDescendants() else { c } do
		if q:IsA("BasePart") then
			q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery = true, false, false, false
			q.CastShadow = folder ~= "Plants" and math.abs(side) < 46
			parts += 1
		end
	end
	c.Parent = F[folder]
	made[name] = (made[name] or 0) + 1
	if solid > 0 then -- what a player bumps into
		local w = Instance.new("Part")
		w.Name, w.Anchored, w.CanTouch, w.Transparency, w.CastShadow = "Walk", true, false, 1, false
		if name == "FallenLog" then
			w.Size = Vector3.new(c.Size.X * 0.86, c.Size.Y * 0.5, c.Size.Z * 0.5)
			w.CFrame = CFrame.new(at) * tip * turn * CFrame.new(0, w.Size.Y / 2 - 0.6, 0)
		else
			w.Size = Vector3.new(solid, 22, solid)
			w.CFrame = CFrame.new(at) * tip * CFrame.new(0, 10, 0)
		end
		w.Parent = F.Walk
		parts += 1
	end
end
home.Parent = map
if meadow.Source ~= text then
	if not SS:FindFirstChild("StretchBefore") then local b = meadow:Clone() b.Name = "StretchBefore" b.Parent = SS end
	meadow.Source = text
end
local old = starter:FindFirstChild("WoodLight")
if old then old:Destroy() end
local s = Instance.new("LocalScript")
s.Name, s.Source, s.Parent = "WoodLight", LIGHT, starter
local list = {}
for n, c in made do table.insert(list, n .. " " .. c) end
table.sort(list)
return "stretch in: " .. parts .. " parts, " .. skipped .. " trees left out where one stands already, " .. off .. " off the ground; " .. table.concat(list, ", ")
