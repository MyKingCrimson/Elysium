--!strict
-- Purpose: the land's rough shape, seen from a ship, where the real land is not loaded: coarse ground, blocks for the buildings, and the great landmarks as they are.
-- Dependencies: SeaCoastData1 to 3 (baked from the map), SeaField, SeaConfig.Coast, SeaFixed, workspace.SeaFocus_<UserId> (SeaFocus). Client only.
-- Landmarks: copies in ReplicatedStorage.CoastLandmarks, each with the attribute Landmark of the real one (tag CoastLandmark) it stands in for.
-- Public: new(folder, level) -> coast; coast:step(dt, eye), coast:destroy(). One tile is made at a time, in thin slices.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AssetService = game:GetService("AssetService")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Field = require(shared:WaitForChild("SeaField"))
local SeaFixed = require((script.Parent :: any):WaitForChild("SeaFixed"))
local DATA = { require(shared:WaitForChild("SeaCoastData1")), require(shared:WaitForChild("SeaCoastData2")), require(shared:WaitForChild("SeaCoastData3")) }
local COAST = Config.Coast

local FORM = DATA[1]
local CELL, SIDE = FORM.Cell, FORM.Side
local WIDE = CELL * SIDE
local NONE = -1000 -- a corner too far inland to be stored

type Tile = { x: number, z: number, corners: string, blocks: string, part: MeshPart?, mesh: EditableMesh?, shown: number, want: boolean }

local digit: { [number]: number } = {}
for i = 1, #FORM.Alphabet do
	digit[string.byte(FORM.Alphabet, i)] = i - 1
end
local palette: { Color3 } = {}
for i = 1, #FORM.Palette, 6 do
	table.insert(palette, Color3.fromHex(string.sub(FORM.Palette, i, i + 5)))
end

local SeaCoast = {}
SeaCoast.__index = SeaCoast

-- Heights (studs) and colours of a tile's corners, row by row.
function SeaCoast.corners(text: string): ({ number }, { number })
	local heights, colours = {}, {}
	local at, missing = 1, string.byte("_")
	while at <= #text do
		local count = 1
		if string.byte(text, at) == 33 then -- "!": the next corner comes this often
			count = digit[string.byte(text, at + 1)] + 1
			at += 2
		end
		local a, b, c = string.byte(text, at, at + 2)
		at += 3
		local height = if a == missing and b == missing then NONE else (digit[a] * 64 + digit[b]) / 2 - FORM.Offset
		for _ = 1, count do
			table.insert(heights, height)
			table.insert(colours, digit[c] + 1)
		end
	end
	return heights, colours
end

-- x, z (studs from the tile's corner), width, depth, top, colour of every block.
function SeaCoast.blocks(text: string): { { number } }
	local out, half = {}, CELL / 2
	for at = 1, #text, 7 do
		local x, z, w, d, a, b, c = string.byte(text, at, at + 6)
		table.insert(out, { digit[x] * half, digit[z] * half, digit[w] * half, digit[d] * half, (digit[a] * 64 + digit[b]) / 2 - FORM.Offset, digit[c] + 1 })
	end
	return out
end

function SeaCoast.new(folder: Instance, level: number): any
	local tiles: { Tile } = {}
	for _, data in DATA do
		for _, t in data.Tiles do
			table.insert(tiles, { x = FORM.X0 + t[1] * WIDE, z = FORM.Z0 + t[2] * WIDE, corners = t[3], blocks = t[4], part = nil, mesh = nil, shown = 0, want = false })
		end
	end
	local store, marks = ReplicatedStorage:FindFirstChild("CoastLandmarks"), {}
	for _, copy in if store then store:GetChildren() else {} do
		if copy:IsA("BasePart") then
			table.insert(marks, copy:Clone())
		end
	end
	return setmetatable({ marks = marks, folder = folder, reach = COAST.Reach[level], tiles = tiles, live = {}, due = 0, busy = false, rest = 0, gone = false }, SeaCoast)
end

local function build(tile: Tile): (EditableMesh?, MeshPart?)
	local stop = os.clock() + COAST.Slice
	local function breathe()
		if os.clock() > stop then
			task.wait()
			stop = os.clock() + COAST.Slice
		end
	end
	local ok, made = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not made then
		return nil, nil
	end
	local mesh = made :: EditableMesh
	local paint: { [number]: number } = {}
	local function facet(a: number, b: number, c: number, pa: Vector3, pb: Vector3, pc: Vector3, colour: number)
		local face = mesh:AddTriangle(a, b, c)
		local normal = mesh:AddNormal((pb - pa):Cross(pc - pa).Unit)
		paint[colour] = paint[colour] or mesh:AddColor(palette[colour], 1)
		mesh:SetFaceNormals(face, { normal, normal, normal })
		mesh:SetFaceColors(face, { paint[colour], paint[colour], paint[colour] })
	end
	local heights, colours = SeaCoast.corners(tile.corners)
	local row, half = SIDE + 1, WIDE / 2
	local ids: { [number]: number }, places: { [number]: Vector3 } = {}, {}
	local function corner(i: number): number
		if not ids[i] then
			places[i] = Vector3.new(((i - 1) % row) * CELL - half, heights[i], ((i - 1) // row) * CELL - half)
			ids[i] = mesh:AddVertex(places[i])
		end
		return ids[i]
	end
	local function ground(a: number, b: number, c: number)
		local low, high = math.min(heights[a], heights[b], heights[c]), math.max(heights[a], heights[b], heights[c])
		if low == NONE or high < COAST.Dry then
			return
		end
		local ia, ib, ic = corner(a), corner(b), corner(c)
		local top = if heights[a] == high then a elseif heights[b] == high then b else c
		facet(ia, ib, ic, places[a], places[b], places[c], colours[top])
	end
	for z = 0, SIDE - 1 do
		for x = 0, SIDE - 1 do
			local a = z * row + x + 1
			local b, c, d = a + 1, a + row, a + row + 1
			if (x + z) % 2 == 0 then
				ground(a, c, b)
				ground(b, c, d)
			else
				ground(a, c, d)
				ground(a, d, b)
			end
		end
		breathe()
	end
	for _, block in SeaCoast.blocks(tile.blocks) do
		local x0, z0, top, colour = block[1] - half, block[2] - half, block[5], block[6]
		local x1, z1 = x0 + block[3], z0 + block[4]
		local foot = heights[math.floor(block[2] / CELL) * row + math.floor(block[1] / CELL) + 1]
		foot = math.max(if foot == NONE then top - COAST.Deep else foot, -COAST.Deep) - COAST.Deep
		local p = {
			Vector3.new(x0, foot, z0), Vector3.new(x1, foot, z0), Vector3.new(x1, foot, z1), Vector3.new(x0, foot, z1),
			Vector3.new(x0, top, z0), Vector3.new(x1, top, z0), Vector3.new(x1, top, z1), Vector3.new(x0, top, z1),
		}
		local v = {}
		for i, place in p do
			v[i] = mesh:AddVertex(place)
		end
		local function side(a: number, b: number, c: number, d: number)
			facet(v[a], v[b], v[c], p[a], p[b], p[c], colour)
			facet(v[a], v[c], v[d], p[a], p[c], p[d], colour)
		end
		side(5, 8, 7, 6) -- the top, then the four walls
		side(1, 5, 6, 2)
		side(2, 6, 7, 3)
		side(3, 7, 8, 4)
		side(4, 8, 5, 1)
		breathe()
	end
	if next(paint) == nil then
		mesh:Destroy()
		return nil, nil
	end
	return SeaFixed.finish(mesh, {})
end

local function put(tile: Tile)
	if tile.part then
		tile.part:Destroy()
	end
	if tile.mesh then
		tile.mesh:Destroy()
	end
	tile.part, tile.mesh, tile.shown = nil, nil, 0
end

-- Nearest and farthest distance from a place to a tile.
local function span(tile: Tile, x: number, z: number): (number, number)
	local dx, dz = math.abs(x - tile.x - WIDE / 2), math.abs(z - tile.z - WIDE / 2)
	local nx, nz, fx, fz = math.max(dx - WIDE / 2, 0), math.max(dz - WIDE / 2, 0), dx + WIDE / 2, dz + WIDE / 2
	return math.sqrt(nx * nx + nz * nz), math.sqrt(fx * fx + fz * fz)
end

-- The middle of what is loaded: the ship's focus part, else the character.
local function middle(eye: Vector3): Vector3
	local player = Players.LocalPlayer
	local focus = workspace:FindFirstChild("SeaFocus_" .. player.UserId)
	local root = focus or (player.Character and player.Character:FindFirstChild("HumanoidRootPart"))
	return if root and root:IsA("BasePart") then root.Position else eye
end

-- A landmark's copy stands exactly where the real one does, so it is there only while the real one is not.
local function raise(self: any, sailing: boolean, eye: Vector3)
	local real = {}
	for _, part in CollectionService:GetTagged("CoastLandmark") do
		if part:IsDescendantOf(workspace) then
			real[part:GetAttribute("Landmark")] = true
		end
	end
	for _, copy: BasePart in self.marks do
		local there = sailing and not real[copy:GetAttribute("Landmark")] and (copy.Position - eye).Magnitude < self.reach
		local parent = if there then self.folder else nil
		if copy.Parent ~= parent then
			copy.Parent = parent
		end
	end
end

local function look(self: any, eye: Vector3)
	local sailing = eye.Y > COAST.Under and Field.shore(eye.X, eye.Z) > COAST.From
	raise(self, sailing, eye)
	local at = middle(eye)
	local first: Tile?, least = nil, math.huge
	for _, tile: Tile in self.tiles do
		local near = span(tile, eye.X, eye.Z)
		local _, far = span(tile, at.X, at.Z)
		-- two distances each way, so a tile on the border does not come and go
		local slack = if tile.want then COAST.Slack else 0
		tile.want = sailing and near < self.reach + slack and far > COAST.Loaded - COAST.Overlap - slack
		if tile.want and not tile.part and near < least then
			first, least = tile, near
		end
	end
	if not first or self.busy or os.clock() < self.rest then
		return
	end
	self.busy = true
	task.spawn(function()
		local tile = first :: Tile
		local mesh, part = build(tile)
		self.busy = false
		if not mesh or not part then
			self.rest = os.clock() + COAST.Again -- no room for it now
			return
		end
		tile.mesh, tile.part = mesh, part
		if self.gone then
			put(tile)
			return
		end
		part.Name, part.Material, part.Transparency = "Coast", Enum.Material.SmoothPlastic, 1
		part.CFrame = CFrame.new(tile.x + WIDE / 2, 0, tile.z + WIDE / 2)
		part.Parent = self.folder
		self.live[tile] = true
	end)
end

function SeaCoast.step(self: any, dt: number, eye: Vector3)
	self.due -= dt
	if self.due <= 0 then
		self.due = COAST.Look
		look(self, eye)
	end
	for tile: Tile in self.live do
		local goal = if tile.want then 1 else 0
		if tile.shown ~= goal and tile.part then
			tile.shown = math.clamp(tile.shown + (if goal == 1 then dt else -dt) / COAST.Fade, 0, 1)
			tile.part.Transparency = 1 - tile.shown
		elseif goal == 0 then
			put(tile)
			self.live[tile] = nil
		end
	end
end

function SeaCoast.destroy(self: any)
	self.gone = true
	for tile in self.live do
		put(tile)
	end
	table.clear(self.live)
	for _, copy in self.marks do
		copy:Destroy()
	end
end

return SeaCoast
