-- Grass coverage audit (Edit mode, command-bar loader). Loads a copy of GrassSystem with
-- Grass.probe, samples every settlement, biome region and forest, and shows where grass grows,
-- why it does not, which parts block it, and any grass on raised surfaces (roofs, decks, walls).
-- Changes nothing in the place: the temporary module folder is removed at the end.
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local tmp = Instance.new("Folder")
tmp.Name = "GrassAuditTmp"
tmp.Parent = RS
local m = Instance.new("ModuleScript")
m.Name = "GrassSystem"
m.Source = GRASS_SOURCE
m.Parent = tmp
local ok, Grass = pcall(require, m)
if not ok then tmp:Destroy() error("GrassSystem copy failed: " .. tostring(Grass)) end

local SITES = SITES_TABLE
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.RespectCanCollide = true
rp.IgnoreWater = true

local function name(inst)
	if not inst then return "?" end
	local s = inst:GetFullName():gsub("^Workspace%.", "")
	return #s > 70 and ("..." .. s:sub(-67)) or s
end

local groundFolders = {}
do
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, n in { "Ground", "Terrain" } do
		local f = map and map:FindFirstChild(n)
		if f then table.insert(groundFolders, f) end
	end
end
-- the map's own ground slabs may lie over terrain or older ground: not a roof
local function inGroundFolder(inst)
	for _, f in groundFolders do
		if inst and inst:IsDescendantOf(f) then return true end
	end
	return false
end

local lines, totals = {}, { n = 0, grow = 0, raised = 0 }
local worstBlock = {} -- [part name] = misses where the spot looks like it should grow (green, not ground)
local raisedAt = {}
local function audit(site, pts)
	local c = { n = 0, grow = 0, raised = 0 }
	local why, blockers = {}, {}
	for _, p in pts do
		local grows, reason, inst, pos = Grass.probe(p.X, p.Y)
		c.n += 1
		if grows then
			c.grow += 1
			-- raised: another solid surface within 40 studs under the grassy one
			local below = workspace:Raycast(pos - Vector3.new(0, 0.3, 0), Vector3.new(0, -40, 0), rp)
			if below and below.Instance ~= inst and pos.Y - below.Position.Y > 2.5 and not inGroundFolder(inst) then
				c.raised += 1
				local k = name(inst)
				raisedAt[k] = (raisedAt[k] or 0) + 1
			end
		else
			why[reason] = (why[reason] or 0) + 1
			if reason == "notground" or reason == "covered" then
				local k = reason .. " " .. name(inst)
				blockers[k] = (blockers[k] or 0) + 1
				worstBlock[k] = (worstBlock[k] or 0) + 1
			end
		end
	end
	totals.n += c.n
	totals.grow += c.grow
	totals.raised += c.raised
	local ws = {}
	for k, v in why do table.insert(ws, k .. " " .. math.floor(v * 100 / c.n + 0.5) .. "%") end
	table.sort(ws)
	table.insert(lines, string.format("%-22s grow %3d%%  raised %d  | %s", site,
		math.floor(c.grow * 100 / math.max(1, c.n) + 0.5), c.raised, table.concat(ws, ", ")))
	local bl = {}
	for k, v in blockers do table.insert(bl, { k, v }) end
	table.sort(bl, function(a, b) return a[2] > b[2] end)
	for i = 1, math.min(2, #bl) do table.insert(lines, "      " .. bl[i][1] .. " x" .. bl[i][2]) end
end

local rng = Random.new(17)
local function disc(x, z, r, n)
	local t = {}
	for _ = 1, n do
		local a, d = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * r
		table.insert(t, Vector2.new(x + math.cos(a) * d, z + math.sin(a) * d))
	end
	return t
end
local t0 = os.clock()
for _, s in SITES do audit(s[1], disc(s[2], s[3], s[4], s[5])) end
-- forests: spots 3-12 studs from trees of the map's tree folders
local map = workspace:FindFirstChild("ElysiumMap")
for _, fname in { "ForestPilot", "Forest", "Nature", "Trees", "Woods" } do
	local f = map and map:FindFirstChild(fname)
	if f then
		local trees = {}
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and #trees < 4000 then table.insert(trees, d.Position) end
		end
		local pts = {}
		for i = 1, math.min(800, #trees) do
			local p = trees[rng:NextInteger(1, #trees)]
			local a, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(3, 12)
			table.insert(pts, Vector2.new(p.X + math.cos(a) * d, p.Z + math.sin(a) * d))
		end
		if #pts > 0 then audit("forest " .. fname, pts) end
	end
end
table.insert(lines, 1, string.format("GRASS AUDIT  %d spots, grow %d%%, raised %d, %.1f s", totals.n,
	math.floor(totals.grow * 100 / math.max(1, totals.n) + 0.5), totals.raised, os.clock() - t0))
local wb = {}
for k, v in worstBlock do table.insert(wb, { k, v }) end
table.sort(wb, function(a, b) return a[2] > b[2] end)
table.insert(lines, "TOP BLOCKERS (green but not ground / covered):")
for i = 1, math.min(8, #wb) do table.insert(lines, "  " .. wb[i][1] .. " x" .. wb[i][2]) end
local rb = {}
for k, v in raisedAt do table.insert(rb, { k, v }) end
table.sort(rb, function(a, b) return a[2] > b[2] end)
table.insert(lines, "GRASS ON RAISED SURFACES:")
for i = 1, math.min(8, #rb) do table.insert(lines, "  " .. rb[i][1] .. " x" .. rb[i][2]) end
tmp:Destroy()

local text = table.concat(lines, "\n")
local old = CoreGui:FindFirstChild("GrassAudit")
if old then old:Destroy() end
local g = Instance.new("ScreenGui")
g.Name = "GrassAudit"
local sf = Instance.new("ScrollingFrame")
sf.Size = UDim2.new(0.62, 0, 0.8, 0)
sf.Position = UDim2.new(0.01, 0, 0.1, 0)
sf.BackgroundColor3 = Color3.new(0.08, 0.08, 0.1)
sf.CanvasSize = UDim2.new(0, 0, 0, #lines * 15 + 20)
sf.Parent = g
local l = Instance.new("TextLabel")
l.Size = UDim2.new(1, -10, 0, #lines * 15 + 10)
l.BackgroundTransparency = 1
l.TextColor3 = Color3.new(0.95, 0.93, 0.85)
l.Font = Enum.Font.Code
l.TextSize = 13
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextYAlignment = Enum.TextYAlignment.Top
l.Text = text
l.Parent = sf
g.Parent = CoreGui
print(text)
return true
