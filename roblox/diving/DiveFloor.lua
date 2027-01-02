--!strict
-- Purpose: the ground a diver sees and touches, anywhere in the sea: plain wedges in tiles round the eye, two to a triangle, taken from a pool. No editable mesh, so no device can refuse it.
-- Dependencies: DiveConfig.Floor, DiveGround, DiveSites, ElysiumTheme.Dive.Land, QualityService, Sea. Client only.
-- Public: start(parent), step(eye, shown, reach) (each frame; one tile is laid or a few are shown), shade(x, y, z, up, i) -> the colour of the ground and the name of its painted picture, y(x, z) -> the height of the facets, clear(), count() -> tiles laid, tiles shown, tiles still missing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Ground = require(here:WaitForChild("DiveGround")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local FLOOR = Config.Floor

local Floor = {}
type Tile = { model: Model, wedges: { WedgePart }, used: number, i: number, j: number, shown: boolean }
local parent: Instance
local tiles: { [string]: Tile } = {}
local spare: { Tile } = {}
local queue: { { i: number, j: number, far: number } } = {}
local cells, atI, atJ, atReach = 4, 1e9, 1e9, 0
local laid, visible, idle = 0, 0, 0
local painted = game:GetService("MaterialService"):FindFirstChild(FLOOR.Skin.sand) ~= nil

local function wedge(model: Model): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, true, false, true, false
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Sand, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- the colour of one facet, and the picture it wears: even, as if cut from one stone; steep ones darker, and grey where no daylight comes
local function shade(x: number, y: number, z: number, up: number, i: number): (Color3, string)
	local wander = FLOOR.Wander -- the border between two seas is a ragged one
	local region = Sea.region(x + math.noise(x / 90, z / 90, 3.1) * wander, z + math.noise(x / 90, z / 90, 8.4) * wander)
	local light = Theme.Dive.Land[region] or Theme.Dive.Land.orchard
	local tone = math.clamp(0.5 + 0.035 * (Ground.hash(x, z, i) - 0.5) + 0.3 * math.noise(x / 150, z / 150, 4.2) - 0.38 * math.clamp((0.93 - up) * 4, 0, 1), 0, 0.999) * (#light - 1)
	local k = math.floor(tone)
	local own = light[k + 1]:Lerp(light[k + 2], tone - k)
	local dark = math.clamp((-y - FLOOR.Dusk[1]) / (FLOOR.Dusk[2] - FLOOR.Dusk[1]), 0, 1)
	if dark > 0 then
		local night = Theme.Dive.Land.night
		own = own:Lerp(night[k + 1]:Lerp(night[k + 2], tone - k), dark)
	end
	if painted then
		own = Color3.new(math.min(own.R * FLOOR.Gain, 1), math.min(own.G * FLOOR.Gain, 1), math.min(own.B * FLOOR.Gain, 1))
	end
	return own, if region == "sunless" or dark > 0.5 then FLOOR.Skin.silt elseif FLOOR.Stony[region] then FLOOR.Skin.grit else FLOOR.Skin.sand
end

Floor.shade = shade

local THICK = FLOOR.Thick
local function facet(t: Tile, a: Vector3, b: Vector3, c: Vector3, i: number)
	local ab, ac, bc = b - a, c - a, c - b
	local ab2, ac2, bc2 = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if ab2 > ac2 and ab2 > bc2 then
		a, c = c, a
	elseif ac2 > bc2 and ac2 > ab2 then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up, back = bc:Cross(right).Unit, bc.Unit
	local high = math.abs(ab:Dot(up))
	local sink = right * (if right.Y > 0 then -THICK / 2 else THICK / 2) -- the top face runs through the corners, so that no gap opens between two facets
	local mid = (a + b + c) / 3
	local color, skin = shade(mid.X, mid.Y, mid.Z, math.abs(right.Y), i)
	local model = t.model
	local n = t.used
	for k = 1, 2 do
		local p = t.wedges[n + k]
		if not p then
			p = wedge(model)
			t.wedges[n + k] = p
		end
		p.Color = color
		if p.MaterialVariant ~= skin then
			p.MaterialVariant = skin
		end
		if k == 1 then
			p.Size = Vector3.new(THICK, high, math.abs(ab:Dot(back)))
			p.CFrame = CFrame.fromMatrix((a + b) / 2 + sink, right, up, back)
		else
			p.Size = Vector3.new(THICK, high, math.abs(ac:Dot(back)))
			p.CFrame = CFrame.fromMatrix((a + c) / 2 + sink, -right, up, -back)
		end
	end
	t.used = n + 2
end

local corners: { Vector3 } = {}
local function corner(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z)) - FLOOR.Under
end

-- The height of the facets themselves: between two corners they run straight where the land bends, so what lies flat on the ground has to ask for this.
local heights: { [string]: number } = {}
local many = 0
local function high(a: number, b: number, step: number): number
	local key = a .. "," .. b
	local y = heights[key]
	if not y then
		if many > 3000 then
			table.clear(heights)
			many = 0
		end
		y = corner(a * step, b * step)
		heights[key] = y
		many += 1
	end
	return y
end
function Floor.y(x: number, z: number): number
	local step = FLOOR.Tile / cells
	local a, b = math.floor(x / step), math.floor(z / step)
	local u, v = x / step - a, z / step - b
	local right, down = high(a + 1, b, step), high(a, b + 1, step)
	if u + v <= 1 then
		local o = high(a, b, step)
		return o + (right - o) * u + (down - o) * v
	end
	local o = high(a + 1, b + 1, step)
	return o + (down - o) * (1 - u) + (right - o) * (1 - v)
end

local function lay(i: number, j: number)
	local t = table.remove(spare)
	if not t then
		local model = Instance.new("Model")
		model.Name = "DiveFloor"
		t = { model = model, wedges = {}, used = 0, i = i, j = j, shown = false }
	end
	local tile = t :: Tile
	tile.i, tile.j, tile.used = i, j, 0
	local step, n = FLOOR.Tile / cells, cells + 1
	for b = 0, cells do
		for a = 0, cells do
			local x, z = i * FLOOR.Tile + a * step, j * FLOOR.Tile + b * step
			corners[b * n + a + 1] = Vector3.new(x, corner(x, z), z)
		end
	end
	for b = 0, cells - 1 do
		for a = 1, cells do
			local k = b * n + a
			facet(tile, corners[k], corners[k + n], corners[k + 1], 1)
			facet(tile, corners[k + 1], corners[k + n], corners[k + n + 1], 2)
		end
	end
	tiles[i .. "," .. j] = tile
	laid += 1
end

local function show(t: Tile, on: boolean)
	if t.shown ~= on then
		t.shown = on
		t.model.Parent = if on then parent else nil
		visible += if on then 1 else -1
	end
end

local function away(i: number, j: number, eye: Vector3): number -- studs from the eye to the nearest edge of a tile
	local s = FLOOR.Tile
	local dx, dz = math.max(i * s - eye.X, eye.X - (i + 1) * s, 0), math.max(j * s - eye.Z, eye.Z - (j + 1) * s, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function plan(eye: Vector3, reach: number)
	for key, t in tiles do
		if away(t.i, t.j, eye) > reach + FLOOR.Keep then
			show(t, false)
			tiles[key] = nil
			laid -= 1
			table.insert(spare, t)
		end
	end
	table.clear(queue)
	local r = math.ceil(reach / FLOOR.Tile)
	for j = atJ - r, atJ + r do
		for i = atI - r, atI + r do
			local far = away(i, j, eye)
			if far <= reach and not tiles[i .. "," .. j] then
				table.insert(queue, { i = i, j = j, far = far })
			end
		end
	end
	table.sort(queue, function(a, b)
		return a.far > b.far
	end) -- the nearest is taken from the end
end

function Floor.clear()
	for key, t in tiles do
		t.model:Destroy()
		tiles[key] = nil
	end
	for _, t in spare do
		t.model:Destroy()
	end
	table.clear(spare)
	table.clear(queue)
	laid, visible, atI = 0, 0, 1e9
end

function Floor.step(eye: Vector3, shown: boolean, reach: number)
	if not shown then
		if visible > 0 then
			local n = 0
			for _, t in tiles do
				if t.shown then
					show(t, false)
					n += 1
					if n >= FLOOR.Turns then
						break
					end
				end
			end
		elseif laid + #spare > 0 then
			idle += 1
			if idle > FLOOR.Rest then -- whoever goes ashore needs none of it
				Floor.clear()
			end
		end
		return
	end
	idle = 0
	local i, j = math.floor(eye.X / FLOOR.Tile), math.floor(eye.Z / FLOOR.Tile)
	if i ~= atI or j ~= atJ or math.abs(reach - atReach) > FLOOR.Slack then
		atI, atJ, atReach = i, j, reach
		plan(eye, reach + FLOOR.Slack)
	end
	local most = if laid - #queue < FLOOR.First then FLOOR.Rush else 1 -- who falls in from the air must not wait for the ground under them
	for _ = 1, most do
		local next_ = table.remove(queue)
		if not next_ then
			break
		end
		lay(next_.i, next_.j)
	end
	if visible < laid then
		local n = 0
		for _, t in tiles do
			if not t.shown then
				show(t, true)
				n += 1
				if n >= FLOOR.Turns then
					break
				end
			end
		end
	end
end

function Floor.count(): (number, number, number)
	return laid, visible, #queue
end

function Floor.start(under: Instance)
	parent = under
	cells = FLOOR.Cells[Quality.GetLevel()]
	Quality.OnChanged(function(level: number)
		if FLOOR.Cells[level] ~= cells then
			Floor.clear()
			table.clear(heights)
			many = 0
			cells = FLOOR.Cells[level]
		end
	end)
end

return Floor
