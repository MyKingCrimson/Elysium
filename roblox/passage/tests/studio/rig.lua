-- TEST ONLY: a lift and a dark bend for the Passage service. Remove with workspace.Passages:ClearAllChildren().
local ways = workspace:FindFirstChild("Passages") or Instance.new("Folder")
ways.Name = "Passages" ways:ClearAllChildren()
local function part(parent, name, cf, size, color, more)
	local p = Instance.new("Part")
	p.Anchored, p.Name, p.CFrame, p.Size, p.Color, p.Material = true, name, cf, size, color, Enum.Material.Slate
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in more or {} do (p :: any)[k] = v end
	p.Parent = parent
	return p
end
local ROCK, WOOD = Color3.fromHex("#5d564f"), Color3.fromHex("#6b4a2e")
local function lamp(parent, cf)
	local l = part(parent, "Lamp", cf, Vector3.new(0.6, 0.9, 0.6), Color3.fromHex("#ffca7a"), { Material = Enum.Material.Neon, CanCollide = false })
	local g = Instance.new("PointLight") g.Range, g.Brightness, g.Color, g.Parent = 24, 1.2, Color3.fromHex("#ffca7a"), l
end
local function room(parent, cf, color, sizeX, sizeZ)
	part(parent, "Floor", cf * CFrame.new(0, -0.5, 0), Vector3.new(sizeX, 1, sizeZ), color)
	lamp(parent, cf * CFrame.new(0, 9, 0))
end
-- the bend: ten-stud cells, seven straight pieces of 40
local PTS = { { 0, 0 }, { 0, 40 }, { 40, 40 }, { 40, 80 }, { 80, 80 }, { 80, 120 }, { 120, 120 } }
local function bendCopy(folder, side, base)
	local m = Instance.new("Model") m.Name = side
	local root = part(m, "Base", base, Vector3.one, ROCK, { Transparency = 1, CanCollide = false, CanQuery = false })
	local path = Instance.new("Folder") path.Name = "Path" path.Parent = m
	local cells = {}
	for i, p in PTS do
		part(path, tostring(i), base * CFrame.new(p[1], 3, p[2]), Vector3.one, ROCK, { Transparency = 1, CanCollide = false, CanQuery = false })
		local q = PTS[i + 1]
		if q then for u = 0, 4 do cells[(p[1] + (q[1] - p[1]) * u / 4) .. "," .. (p[2] + (q[2] - p[2]) * u / 4)] = { p[1] + (q[1] - p[1]) * u / 4, p[2] + (q[2] - p[2]) * u / 4 } end end
	end
	local n = 0
	for key, c in cells do
		n += 1
		part(m, "Floor", base * CFrame.new(c[1], -0.5, c[2]), Vector3.new(10, 1, 10), ROCK)
		part(m, "Roof", base * CFrame.new(c[1], 11.5, c[2]), Vector3.new(10, 1, 10), ROCK)
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local k = (c[1] + d[1] * 10) .. "," .. (c[2] + d[2] * 10)
			local wayOut = (side == "A" and key == "0,0" and d[2] == -1) or (side == "B" and key == "120,120" and d[1] == 1)
			if not cells[k] and not wayOut then
				part(m, "Wall", base * CFrame.new(c[1] + d[1] * 5.5, 5.5, c[2] + d[2] * 5.5), if d[1] ~= 0 then Vector3.new(1, 11, 10) else Vector3.new(10, 11, 1), ROCK)
			end
		end
	end
	for _, p in PTS do lamp(m, base * CFrame.new(p[1], 9, p[2])) end
	if side == "A" then part(m, "Door", base * CFrame.new(0, 5.5, -5.5), Vector3.new(10, 11, 0.8), WOOD) else part(m, "Door", base * CFrame.new(125.5, 5.5, 120), Vector3.new(0.8, 11, 10), WOOD) end
	m.PrimaryPart = root m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic m.Parent = folder
	return m
end
local bend = Instance.new("Folder") bend.Name = "TestBend"
local A, B = CFrame.new(-5000, -200, 8200), CFrame.new(-4700, -2640, 8900) * CFrame.Angles(0, math.rad(90), 0)
bendCopy(bend, "A", A) bendCopy(bend, "B", B)
room(bend, A * CFrame.new(0, 0, -46), Color3.fromHex("#3f5a3a"), 40, 80)
room(bend, B * CFrame.new(166, 0, 120), Color3.fromHex("#3a4a6a"), 80, 40)
bend.Parent = ways
-- the lift: 130 studs of shaft, a window on the shaft
local lift = Instance.new("Folder") lift.Name = "HearthholmDelve"
local function cabin(side, cf)
	local m = Instance.new("Model") m.Name = side
	local box = part(m, "Box", cf * CFrame.new(0, 5, 0), Vector3.new(12, 10, 12), WOOD, { Transparency = 1, CanCollide = false, CanQuery = false })
	part(m, "Floor", cf * CFrame.new(0, -0.5, 0), Vector3.new(12, 1, 12), WOOD)
	part(m, "Roof", cf * CFrame.new(0, 10.5, 0), Vector3.new(12, 1, 12), WOOD)
	part(m, "Back", cf * CFrame.new(-6, 5, 0), Vector3.new(0.5, 10, 12), WOOD)
	part(m, "Side", cf * CFrame.new(0, 5, -6), Vector3.new(12, 10, 0.5), WOOD)
	part(m, "Rail", cf * CFrame.new(0, 2, 6), Vector3.new(12, 4, 0.5), WOOD)
	part(m, "Glass", cf * CFrame.new(0, 7, 6), Vector3.new(12, 6, 0.2), WOOD, { Transparency = 1 })
	part(m, "Shaft", cf * CFrame.new(0, 5, 14), Vector3.new(24, 60, 1), ROCK)
	part(m, "Door", cf * CFrame.new(6.4, 5, 0), Vector3.new(0.6, 10, 12), WOOD)
	lamp(m, cf * CFrame.new(0, 9, 0))
	local rings = Instance.new("Folder") rings.Name = "Rings" rings.Parent = m
	for i = -2, 2 do
		local r = Instance.new("Model") r.Name = "Ring"
		r.PrimaryPart = part(r, "Beam", cf * CFrame.new(0, i * 12, 13), Vector3.new(20, 1.5, 1.4), WOOD)
		if i % 1 == 0 then lamp(r, cf * CFrame.new(5, i * 12 + 2, 13)) end
		r.Parent = rings
	end
	local lever = part(m, "Handle", cf * CFrame.new(-4, 3, -5), Vector3.new(0.4, 3, 0.4), ROCK)
	local pr = Instance.new("ProximityPrompt") pr.Name, pr.ActionText, pr.ObjectText, pr.MaxActivationDistance, pr.Parent = "Lever", "Pull the lever", "Lift", 9, lever
	m.PrimaryPart = box m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic m.Parent = lift
	room(lift, cf * CFrame.new(28, 0, 0), if side == "A" then Color3.fromHex("#3f5a3a") else Color3.fromHex("#3a4a6a"), 42, 30)
end
cabin("A", CFrame.new(-5600, -100, 8200)) cabin("B", CFrame.new(-5600, -230, 8200))
lift.Parent = ways
print("PASSAGE RIG", #ways:GetDescendants())
