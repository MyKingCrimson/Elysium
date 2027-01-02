--!strict
-- Purpose: the ways from the mines down to the sea below and from one mine to another. Each is one bend that stands twice, at the mine (A) and at its other end (B);
--   the Passage service moves people between the two where nobody can see it, so there is no loading screen.
-- Dependencies: MineConfig (Joins), MineRules, MinePlace (records, joins), PassageService; models in ServerStorage.MineModels.
-- Public: build() -> { string } (one line for each way: that it stands, or why not)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules")) :: any
local P = require(SSS:WaitForChild("MinePlace")) :: any

local J = {}

local function marker(name: string, cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size = name, cf, size
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	return p
end

local function copy(id: string, side: string, at: CFrame, data: any): (Model, { [string]: Model })
	local model = ((ServerStorage :: any).MineModels:FindFirstChild(id) :: Model):Clone()
	model.Name = side
	model.WorldPivot = CFrame.identity
	model:PivotTo(at)
	model:SetAttribute("Origin", at)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base = marker("Base", at, Vector3.one)
	base.Parent = model
	model.PrimaryPart = base
	local line = Instance.new("Folder")
	line.Name = "Path"
	for i, q in ipairs(data.path) do marker(tostring(i), at * CFrame.new(q[1], q[2], q[3]), Vector3.one * 0.2).Parent = line end
	line.Parent = model
	local pieces: { [string]: Model } = {}
	local box = model:FindFirstChild("Pieces")
	for _, p in ipairs(box and box:GetChildren() or {}) do
		local poses = data.poses[p.Name]
		if p:IsA("Model") and poses then
			p:PivotTo(at * P.cframe(poses[1]))
			pieces[p.Name] = p
		end
	end
	if #data.climb > 0 then P.ladders(data.climb, at).Parent = model end
	-- the end nobody ever reaches in this copy is shut
	local last = data.path[#data.path]
	local x = side == "A" and last[1] + 1 or -1
	local q = side == "A" and last or data.path[1]
	local wall = marker("Shut", at * CFrame.new(x, q[2] + 5, q[3]), Vector3.new(2, 18, 18))
	wall.CanCollide, wall.CanQuery, wall.Transparency, wall.Material = true, true, 0, Enum.Material.Rock
	wall.Color = Color3.fromRGB(30, 33, 35)
	wall.Parent = model
	-- lamps that always burn: they are seen from both sides of the join
	local lamp = G.Light.Lamp
	local glass = Color3.fromRGB(lamp.colour[1], lamp.colour[2], lamp.colour[3])
	for i, l in ipairs(data.lamps) do
		local g = marker("Lamp" .. i, at * CFrame.new(l[1], l[2], l[3]) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.1, 0.74, 0.74))
		g.Shape, g.Material, g.Color, g.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, l[5] and Color3.fromRGB(l[5][1], l[5][2], l[5][3]) or glass, l[5] and 1 or 0 -- with a colour of its own it comes out of stone or mushrooms, without a lamp
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = g.Color, lamp.range, lamp.power * l[4], false
		light.Parent = g
		g.Parent = model
	end
	return model, pieces
end

local function hollow(at: CFrame, a: { number })
	for i = 1, #a, 6 do
		workspace.Terrain:FillBlock(at * CFrame.new(a[i] + a[i + 3] / 2, a[i + 1] + a[i + 4] / 2, a[i + 2] + a[i + 5] / 2), Vector3.new(a[i + 3], a[i + 4], a[i + 5]), Enum.Material.Air)
	end
end

local function one(id: string, join: any): string
	local rec = P.records[join.mine]
	if not rec then return id .. ": " .. join.mine .. " does not stand" end
	if not rec.under then return id .. ": waits until " .. join.mine .. " has its mouth on the map" end
	if not P.has(id) then return id .. ": its model is not in ServerStorage.MineModels" end
	local service = SSS:FindFirstChild("PassageService")
	if not service then return id .. ": the Passage service is not installed" end
	local data = require((folder :: any).Data[id]) :: any
	local to = join.to
	local other = to and P.records[to.mine]
	if to and not (other and other.under) then return id .. ": waits until " .. to.mine .. " has its mouth on the map" end
	local a = rec.origin * CFrame.new(join.at[1], join.at[2], join.at[3]) * CFrame.Angles(0, join.turn * math.pi / 2, 0)
	local last = data.path[#data.path]
	local out: CFrame -- where the way comes out, looking on
	if to then
		out = other.origin * CFrame.new(to.at[1], to.at[2], to.at[3]) * CFrame.Angles(0, (to.turn + 2) * math.pi / 2, 0)
	else
		out = CFrame.new(join.sea[1], join.sea[2], join.sea[3]) * (join.seaTurn and CFrame.Angles(0, join.seaTurn * math.pi / 2, 0) or a.Rotation)
	end
	local b = out * CFrame.new(-last[1], -last[2], -last[3])
	local lowest = math.min(a.Y, b.Y, b.Y + last[2]) - 60
	if workspace.FallenPartsDestroyHeight > lowest then
		return ("%s: Workspace.FallenPartsDestroyHeight is %d, it has to be under %d first"):format(id, workspace.FallenPartsDestroyHeight, lowest)
	end
	local all = workspace:FindFirstChild("Passages")
	if not all then
		all = Instance.new("Folder")
		all.Name = "Passages"
		all.Parent = workspace
	end
	local old = all:FindFirstChild(id)
	if old then old:Destroy() end
	local home = Instance.new("Folder")
	home.Name = id
	local recs = {}
	for side, at in pairs({ A = a, B = b }) do
		hollow(at, data.air)
		local model, pieces = copy(id, side, at, data)
		recs[side] = { site = id, data = data, model = model, origin = at, pieces = pieces }
		for _, basin in ipairs(data.water) do P.water(recs[side], basin, -1e4, basin.level, true) end
		model.Parent = home
	end
	home.Parent = all
	local ok = (require(service) :: any).register(id, home, { kind = "Bend", width = to and G.Join.Width or nil })
	if not ok then
		home:Destroy()
		return id .. ": the Passage service refused it"
	end
	P.joins[id] = { mine = join.mine, to = to and to.mine, recs = recs, data = data, path = data.path, length = R.pathLength(data.path, 1, #data.path), copies = { A = a, B = b } }
	return id .. " stands"
end

function J.build(): { string }
	local said = {}
	for id, join in pairs(G.Joins) do
		local ok, line = pcall(one, id, join)
		table.insert(said, ok and line or id .. ": " .. tostring(line))
	end
	table.sort(said)
	return said
end

return J
