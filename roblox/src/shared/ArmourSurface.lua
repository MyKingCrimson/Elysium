--!strict
-- Purpose: where the front of a worn armour piece really is, so that damage lies on it instead of on its box.
-- Dependencies: ArmourSurfaceData and its parts 1 to 3, ArmourPaintData (written by tools/wounds3d/surface/bake.py and bake_paint.py from the armour's own meshes and textures).
-- Public API: ArmourSurface.of(piece, host) -> Surface?; surface.at(x, y) -> studs out from the middle of the host, or nil where the armour leaves it bare;
--   surface.near(x, y) -> the same, but where it is bare the nearest height; surface.lie(x, y) -> where to lay something flat: on it, or a little under a rim, a gem or the edge of the next plate; surface.skin(x, y) -> "metal" or "soft", and its colour there (nil = the dye of the item), or nil when unknown. x, y = studs from the host's middle, along its own X and Y.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Data = require(ReplicatedStorage:WaitForChild("ArmourSurfaceData"))
local Shapes1 = require(ReplicatedStorage:WaitForChild("ArmourSurfaceData1"))
local Shapes2 = require(ReplicatedStorage:WaitForChild("ArmourSurfaceData2"))
local Shapes3 = require(ReplicatedStorage:WaitForChild("ArmourSurfaceData3"))
local SHAPES: { { string } } = { Shapes1, Shapes2, Shapes3 } -- Data.Parts of them
local Paint = require(ReplicatedStorage:WaitForChild("ArmourPaintData"))

export type Surface = { at: (x: number, y: number) -> number?, near: (x: number, y: number) -> number, lie: (x: number, y: number) -> number, skin: (x: number, y: number) -> (string?, Color3?) }
type Shape = { nx: number, ny: number, mirrored: boolean, real: { boolean }, high: { number }, low: { number } }

local CFG = {
	Scale = "UnitScale", -- attribute ItemModels.wear puts on a worn model: the size it was made for
	Hinged = "_Visor",
	Swung = 0.98, -- cosine under which a mesh stands turned against its seat: a visor that is up
	Steep = 0.7, -- studs up per stud along: what is laid on armour climbs no steeper, so it runs in under a rim, a gem or the next plate instead of standing off beside it
	Kept = 48, -- shapes read out of the text and kept
}

local ArmourSurface = { config = CFG }

local read: { [string]: Shape } = {}
local order: { string } = {}

-- The heights of one model as numbers; cells the armour leaves bare take the height of the nearest one that is not.
local function shapeOf(key: string, part: string, scale: Vector3): Shape?
	local known = read[key]
	if known then return known end
	local mirrored = false
	local index = Data.Models[key]
	if not index and string.sub(key, -1) == "L" then
		index, mirrored = Data.Models[string.sub(key, 1, -2)], true
	end
	local grid = Data.Grid[part]
	if not index or not grid then return nil end
	local text, nx, ny = SHAPES[(index - 1) % Data.Parts + 1][(index - 1) // Data.Parts + 1], grid[1], grid[2]
	local real, high, any = table.create(nx * ny, false), table.create(nx * ny, 0), false
	for cell = 1, nx * ny do
		local sign = string.byte(text, cell)
		if sign ~= 32 then
			if sign > 92 then sign -= 1 end
			real[cell], high[cell], any = true, Data.Low + (sign - Data.First) * Data.Step, true
		end
	end
	if not any then return nil end
	-- outwards from the armour's edge, ring by ring
	local edge, filled = table.create(nx * ny), table.clone(real)
	for cell = 1, nx * ny do
		if real[cell] then table.insert(edge, cell) end
	end
	local at = 1
	while at <= #edge do
		local cell = edge[at]
		at += 1
		local cx = (cell - 1) % nx
		for _, step in { -1, 1, -nx, nx } do
			local other = cell + step
			if other < 1 or other > nx * ny or filled[other] or (step == -1 and cx == 0) or (step == 1 and cx == nx - 1) then continue end
			filled[other], high[other] = true, high[cell]
			table.insert(edge, other)
		end
	end
	-- the highest sheet that lies on or under the armour everywhere and is nowhere steeper than Steep: one sweep there, one back
	local low = table.clone(high)
	local dx, dy = CFG.Steep * scale.X / nx / scale.Z, CFG.Steep * scale.Y / ny / scale.Z
	local slant = math.sqrt(dx * dx + dy * dy)
	for sweep = 1, -1, -2 do
		for cell = if sweep == 1 then 1 else nx * ny, if sweep == 1 then nx * ny else 1, sweep do
			local cx, cy = (cell - 1) % nx + sweep, (cell - 1) // nx - sweep
			local inX, inY = cx - 2 * sweep >= 0 and cx - 2 * sweep < nx, cy >= 0 and cy < ny
			local best = low[cell]
			if inX then best = math.min(best, low[cell - sweep] + dx) end
			if inY then
				best = math.min(best, low[cell - sweep * nx] + dy)
				if inX then best = math.min(best, low[cell - sweep * nx - sweep] + slant) end
				if cx >= 0 and cx < nx then best = math.min(best, low[cell - sweep * nx + sweep] + slant) end
			end
			low[cell] = best
		end
	end
	local shape: Shape = { nx = nx, ny = ny, mirrored = mirrored, real = real, high = high, low = low }
	read[key] = shape
	table.insert(order, key)
	if #order > CFG.Kept then read[table.remove(order, 1) :: string] = nil end
	return shape
end

local function swung(model: Instance, host: BasePart): boolean
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") and string.find(piece.Name, CFG.Hinged, 1, true) then
			if host.CFrame:ToObjectSpace(piece.CFrame).YVector.Y < CFG.Swung then return true end
		end
	end
	return false
end

function ArmourSurface.of(piece: BasePart, host: BasePart): Surface?
	local model = piece.Parent
	local scale = model and model:GetAttribute(CFG.Scale)
	if not model or typeof(scale) ~= "Vector3" then return nil end
	local part = string.gsub(string.gsub(host.Name, "^Left", ""), "^Right", "")
	local open = Data.Models[model.Name .. "^"] ~= nil and swung(model, host)
	local shape = if open then shapeOf(model.Name .. "^", part, scale) else nil
	shape = shape or shapeOf(model.Name, part, scale)
	if not shape then return nil end
	local nx, ny, real = shape.nx, shape.ny, shape.real
	local function cell(x: number, y: number): (number, number) -- in cells from the middle of the first one
		local across = x / scale.X
		if shape.mirrored then across = -across end
		return math.clamp((across + 0.5) * nx - 0.5, 0, nx - 1), math.clamp((y / scale.Y + 0.5) * ny - 0.5, 0, ny - 1)
	end
	local function between(high: { number }, x: number, y: number): number
		local cx, cy = cell(x, y)
		local ix, iy = math.min(math.floor(cx), nx - 2), math.min(math.floor(cy), ny - 2)
		local kx, ky = cx - ix, cy - iy
		local first = iy * nx + ix + 1
		local low = high[first] + (high[first + 1] - high[first]) * kx
		local up = high[first + nx] + (high[first + nx + 1] - high[first + nx]) * kx
		return (low + (up - low) * ky) * scale.Z
	end
	local function near(x: number, y: number): number
		return between(shape.high, x, y)
	end
	return {
		near = near,
		lie = function(x: number, y: number): number
			return between(shape.low, x, y)
		end,
		skin = function(x: number, y: number): (string?, Color3?)
			local index = Paint.Models[model.Name .. (if open then "^" else "")]
			local flip = false
			if not index and string.sub(model.Name, -1) == "L" then
				index, flip = Paint.Models[string.sub(model.Name, 1, -2)], true
			end
			if not index then return nil, nil end
			local across = x / scale.X
			if flip then across = -across end
			local col = math.clamp(math.floor((across + 0.5) * Paint.Columns), 0, Paint.Columns - 1)
			local row = math.clamp(math.floor((y / scale.Y + 0.5) * Paint.Rows), 0, Paint.Rows - 1)
			local sign = string.byte(Paint.Cells[index], row * Paint.Columns + col + 1)
			if sign == 32 then return nil, nil end
			local number = (if sign > 92 then sign - 1 else sign) - Paint.First
			if number < 2 then return if number == 1 then "metal" else "soft", nil end
			return if number - 2 >= Paint.Soft then "metal" else "soft", Color3.fromHex(Paint.Colours[number - 1])
		end,
		at = function(x: number, y: number): number?
			if math.abs(x) > scale.X / 2 or math.abs(y) > scale.Y / 2 then return nil end -- past the armour's outline
			local cx, cy = cell(x, y)
			return if real[math.round(cy) * nx + math.round(cx) + 1] then near(x, y) else nil
		end,
	}
end

return ArmourSurface
