--!strict
-- Purpose: paints the open land in patches (earth, trodden path, dry grass, moss) instead of one flat colour per facet.
-- A thin painted skin lies on the map's own ground wedges; the wedges stay below it, keep all collisions and take the mean colour, so nothing shows if the skin is missing.
-- Dependencies: ReplicatedStorage.MeadowMap (what lies where), MaterialVariants Painted_meadow and Painted_earth. Client only. Owner: art style thread.
-- Switch: client attribute Lighting.MeadowGround, 1 = on (default), 0 = the ground as it was.
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeadowMap: any = require(ReplicatedStorage:WaitForChild("MeadowMap"))

local CFG = {
	Cell = 360, -- studs per side of one piece of skin
	Step = 10, -- studs between painted points
	Lift = 0.12, -- above the wedge; layers closer than 0.06 flicker
	Settle = 1.5, -- seconds without a new wedge before a cell is made
	Smooth = 70, -- studs over which the light on neighbouring facets blends
	Slice = 0.002, -- seconds of painting per frame (a number of triangles said nothing about the time they take)
	Soil = 0.5, -- from this share on a triangle wears the soil surface, else the grass one
	Most = 18000, -- triangles in one piece (the engine takes 20,000)
	Reach = 1300, -- studs: painted within this distance, nearest first; beyond Reach + Slack a piece is put away and its wedges keep the mean colour
	Slack = 200,
	Full = 10, -- seconds until the next try when even the shortest reach has no room
	Least = 500, -- when the engine has no room for more meshes the reach shrinks, never below this
}
type Cell = { wedges: { [WedgePart]: boolean }, count: number, touched: number, dirty: boolean, meshes: { any }, building: boolean, cx: number, cz: number, rest: boolean }
local cells: { [string]: Cell } = {}
local painted: { [WedgePart]: Color3 } = {} -- the colour a wedge had
local folder = Instance.new("Folder")
folder.Name = "ClientMeadowGround"
folder.Parent = workspace

local function on(): boolean
	return (Lighting:GetAttribute("MeadowGround") or 1) > 0.5
end
local function near(p: Vector3): boolean
	for _, a in MeadowMap.AREAS do
		if (Vector3.new(p.X - a.x, 0, p.Z - a.z)).Magnitude < a.r + 60 then return true end
	end
	return false
end

-- the three corners of the wedge's side that looks up, turning so that its front is up
local function face(w: WedgePart): (Vector3, Vector3, Vector3, Vector3)
	local cf, h = w.CFrame, w.Size / 2
	local side = if cf.RightVector.Y >= 0 then 1 else -1
	local n = cf.RightVector * side
	local a, b, c = cf * Vector3.new(h.X * side, -h.Y, -h.Z), cf * Vector3.new(h.X * side, -h.Y, h.Z), cf * Vector3.new(h.X * side, h.Y, h.Z)
	if (b - a):Cross(c - a):Dot(n) < 0 then b, c = c, b end
	return a, b, c, n
end

local function clear(cell: Cell)
	for _, m in cell.meshes do
		m.part:Destroy()
		m.mesh:Destroy()
	end
	table.clear(cell.meshes)
end

local function newMesh(middle: Vector3)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then return nil end
	local spare = AssetService:CreateEditableMesh() -- the last room belongs to rivers and ships: this land took it all, and Vessina's river stood still
	if not spare then mesh:Destroy() return nil end
	spare:Destroy()
	return { mesh = mesh, middle = middle, triangles = 0 }
end

local function finish(m: any, variant: string)
	if m.triangles == 0 then m.mesh:Destroy() return nil end
	-- a finished mesh of fixed size only costs the memory it uses
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(m.mesh), { FixedSize = true })
	if slimmed and slim then m.mesh:Destroy() m.mesh = slim end
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(m.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	if not ok then
		warn("[MeadowGround] " .. tostring(part))
		m.mesh:Destroy()
		return nil
	end
	local lo, hi = m.lo, m.hi
	part.Name = "MeadowSkin"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.Plaster
	if MaterialService:FindFirstChild(variant) then part.MaterialVariant = variant end
	part.CFrame = CFrame.new(m.middle) -- a mesh keeps its own zero point; adding the middle of its box lifted uneven cells by up to 12 studs
	return { mesh = m.mesh, part = part }
end

local stop = 0
local function breathe()
	if os.clock() < stop then return end
	task.wait()
	stop = os.clock() + CFG.Slice
end

local function build(cell: Cell): boolean -- false = no room for its mesh
	cell.building, cell.dirty = true, false
	local list = {}
	for w in cell.wedges do if w.Parent then table.insert(list, w) end end
	if #list == 0 then clear(cell) cell.building = false return true end
	-- blended light: every facet's direction, weighed by distance, wedges of this cell and what lies round it
	local mid, normal, sum = {}, {}, Vector3.zero
	for i, w in list do
		local a, b, c, n = face(w)
		mid[i], normal[i] = (a + b + c) / 3, n
		sum += mid[i]
	end
	local others, facing = table.clone(mid), table.clone(normal)
	-- only the pieces round this one: going through all land ever met made each new piece slower than the last
	for dx = -1, 1 do for dz = -1, 1 do
		local o = cells[(cell.cx + dx) .. "," .. (cell.cz + dz)]
		if o and o ~= cell then
			for w in o.wedges do
				local p = w.Position
				if (p - sum / #list).Magnitude < CFG.Cell then
					local a, b, c, n = face(w)
					table.insert(others, (a + b + c) / 3)
					table.insert(facing, n)
				end
			end
		end
	end end
	local origin = sum / #list
	local skins: { [string]: any }, full = {}, false -- a mesh is asked for when its first triangle comes: most pieces have no bare soil
	for i, w in list do
		breathe()
		local a, b, c, n = face(w)
		if n.Y < 0.2 then continue end
		local base = painted[w] or w.Color
		painted[w] = base
		-- facets close enough to matter for the light of this one
		local reach, close = w.Size.Magnitude / 2 + CFG.Smooth, {}
		for k, p in others do if (p - mid[i]).Magnitude < reach then table.insert(close, k) end end
		local steps = math.max(1, math.ceil(math.max((b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude) / CFG.Step))
		local point: { [number]: any } = {}
		local r0, g0, b0 = 0, 0, 0
		local count = 0
		local function at(u: number, v: number)
			local key = u * 1000 + v
			local q = point[key]
			if q then return q end
			local p = a + (b - a) * (u / steps) + (c - a) * (v / steps)
			local r, g, bl, k = MeadowMap.colour(p.X, p.Z)
			local col = base:Lerp(Color3.new(r, g, bl), k)
			r0 += col.R g0 += col.G b0 += col.B count += 1
			local light = n * 0.001
			for _, o in close do
				local d = (others[o] - p).Magnitude
				if d < CFG.Smooth then light += facing[o] * (1 - d / CFG.Smooth) end
			end
			local kind, strength = MeadowMap.at(p.X, p.Z)
			q = { p = p + n * CFG.Lift - origin, c = col, n = light.Unit, soil = if kind == "earth" or kind == "path" then strength else 0, ids = {} }
			point[key] = q
			return q
		end
		local function tri(p1, p2, p3)
			local kind = if (p1.soil + p2.soil + p3.soil) / 3 > CFG.Soil then "Painted_earth" else "Painted_meadow"
			local m = skins[kind]
			if not m then
				m = if full then nil else newMesh(origin)
				if not m then full = true return end
				skins[kind] = m
			end
			if m.triangles >= CFG.Most then return end
			local mesh = m.mesh
			for _, q in { p1, p2, p3 } do
				if not q.ids[mesh] then q.ids[mesh] = { mesh:AddVertex(q.p), mesh:AddNormal(q.n), mesh:AddColor(q.c, 1) } end
				m.lo = if m.lo then m.lo:Min(q.p) else q.p
				m.hi = if m.hi then m.hi:Max(q.p) else q.p
			end
			local i1, i2, i3 = p1.ids[mesh], p2.ids[mesh], p3.ids[mesh]
			local id = mesh:AddTriangle(i1[1], i2[1], i3[1])
			mesh:SetFaceNormals(id, { i1[2], i2[2], i3[2] })
			mesh:SetFaceColors(id, { i1[3], i2[3], i3[3] })
			m.triangles += 1
			breathe()
		end
		for u = 0, steps - 1 do
			for v = 0, steps - 1 - u do
				tri(at(u, v), at(u + 1, v), at(u, v + 1))
				if u + v < steps - 1 then tri(at(u + 1, v), at(u + 1, v + 1), at(u, v + 1)) end
			end
		end
		if full then break end
		w:SetAttribute("MeadowSkin", true) -- the look's own repaint leaves it alone from now on
		if w.Parent and count > 0 then w.Color = Color3.new(r0 / count, g0 / count, b0 / count) end
	end
	if full then
		for _, m in skins do m.mesh:Destroy() end
		cell.building = false
		return false
	end
	local done = {}
	for kind, m in skins do
		local skin = finish(m, kind)
		if skin then table.insert(done, skin) end
	end
	clear(cell)
	if not on() then
		for _, m in done do m.part:Destroy() m.mesh:Destroy() end
		cell.building = false
		return true
	end
	for _, m in done do m.part.Parent = folder table.insert(cell.meshes, m) end
	cell.building = false
	return true
end

local function keyOf(p: Vector3): string
	return math.floor(p.X / CFG.Cell) .. "," .. math.floor(p.Z / CFG.Cell)
end
local function add(d: Instance)
	if not d:IsA("WedgePart") or not near(d.Position) then return end
	local key = keyOf(d.Position)
	local cell = cells[key]
	if not cell then
		cell = { wedges = {}, count = 0, touched = 0, dirty = true, meshes = {}, building = false, cx = math.floor(d.Position.X / CFG.Cell), cz = math.floor(d.Position.Z / CFG.Cell), rest = false }
		cells[key] = cell
	end
	if cell.wedges[d] then return end
	cell.wedges[d], cell.touched, cell.dirty = true, os.clock(), true
end
local function drop(d: Instance)
	if not d:IsA("WedgePart") then return end
	local cell = cells[keyOf(d.Position)]
	if cell and cell.wedges[d] then
		cell.wedges[d], cell.touched, cell.dirty = nil, os.clock(), true
	end
	painted[d] = nil
end

local ground = workspace:WaitForChild("ElysiumMap"):WaitForChild("Ground")
require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).parts(25, ground, add)
ground.DescendantRemoving:Connect(drop)
for _, d in ground:GetDescendants() do add(d) end
Lighting:GetAttributeChangedSignal("MeadowGround"):Connect(function()
	for _, cell in cells do
		if on() then cell.dirty = true else clear(cell) end
	end
	if not on() then for w, c in painted do w:SetAttribute("MeadowSkin", nil) if w.Parent then w.Color = c end end table.clear(painted) end
end)
local reach = CFG.Reach
local held = 0 -- no new try before this moment
while true do -- one cell at a time, and only after its ground has arrived and got its last colour
	task.wait(0.5)
	if on() then
		local eye = workspace.CurrentCamera.CFrame.Position
		local best: Cell?, bestKey, near, farthest = nil, nil, math.huge, 0
		for key, cell in cells do
			local d = Vector2.new((cell.cx + 0.5) * CFG.Cell - eye.X, (cell.cz + 0.5) * CFG.Cell - eye.Z).Magnitude
			if next(cell.wedges) == nil then clear(cell) cells[key] = nil continue end
			if cell.rest and d < reach then cell.rest, cell.dirty = false, true end
			if not cell.rest and d > reach + CFG.Slack then cell.rest = true clear(cell) end
			if cell.rest then continue end
			if #cell.meshes > 0 then farthest = math.max(farthest, d) end
			if cell.dirty and d < near and os.clock() - cell.touched > CFG.Settle then best, bestKey, near = cell, key, d end
		end
		if best and os.clock() > held then
			if build(best) then
				Lighting:SetAttribute("MeadowLeft", bestKey)
			else -- no room: what lies farthest makes way, this piece is tried again
				best.dirty, best.touched = true, os.clock()
				reach = math.max(CFG.Least, math.min(reach, farthest) - CFG.Slack - 50)
				if reach <= CFG.Least then held = os.clock() + CFG.Full end -- nothing left to put away: painting it again every second only cost frames
			end
		end
	end
end
