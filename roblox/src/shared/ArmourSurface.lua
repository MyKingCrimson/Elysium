--!strict
-- Purpose: where the front of a worn armour piece really is, so that damage lies on it instead of on its box.
-- Dependencies: ArmourSurfaceData, ArmourPaintData (written by tools/wounds3d/surface/bake.py and bake_paint.py from the armour's own meshes and textures).
-- Public API: ArmourSurface.of(piece, host) -> Surface?; surface.at(x, y) -> studs out from the middle of the host, or nil where the armour leaves it bare;
--   surface.near(x, y) -> the same, but where it is bare the nearest height; surface.skin(x, y) -> "metal" or "soft", and its colour there (nil = the dye of the item), or nil when unknown. x, y = studs from the host's middle, along its own X and Y.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Data = require(ReplicatedStorage:WaitForChild("ArmourSurfaceData"))
local Paint = require(ReplicatedStorage:WaitForChild("ArmourPaintData"))

export type Surface = { at: (x: number, y: number) -> number?, near: (x: number, y: number) -> number, skin: (x: number, y: number) -> (string?, Color3?) }
type Shape = { nx: number, ny: number, mirrored: boolean, real: { boolean }, high: { number } }

local CFG = {
	Scale = "UnitScale", -- attribute ItemModels.wear puts on a worn model: the size it was made for
	Hinged = "_Visor",
	Swung = 0.98, -- cosine under which a mesh stands turned against its seat: a visor that is up
	Kept = 48, -- shapes read out of the text and kept
}

local ArmourSurface = { config = CFG }

local read: { [string]: Shape } = {}
local order: { string } = {}

-- The heights of one model as numbers; cells the armour leaves bare take the height of the nearest one that is not.
local function shapeOf(key: string, part: string): Shape?
	local known = read[key]
	if known then return known end
	local mirrored = false
	local index = Data.Models[key]
	if not index and string.sub(key, -1) == "L" then
		index, mirrored = Data.Models[string.sub(key, 1, -2)], true
	end
	local grid = Data.Grid[part]
	if not index or not grid then return nil end
	local text, nx, ny = Data.Shapes[index], grid[1], grid[2]
	local real, high, any = table.create(nx * ny, false), table.create(nx * ny, 0), false
	for cell = 1, nx * ny do
		local sign = string.byte(text, cell)
		if sign ~= 32 then
			if sign > 92 then sign -= 1 end
			real[cell], high[cell], any = true, Data.Low + (sign - Data.First) * Data.Step, true
		end
	end
	if not any then return nil end
	for cell = 1, nx * ny do
		if real[cell] then continue end
		local cx, cy = (cell - 1) % nx, (cell - 1) // nx
		local least = math.huge
		for other = 1, nx * ny do
			if real[other] then
				local dx, dy = (other - 1) % nx - cx, (other - 1) // nx - cy
				if dx * dx + dy * dy < least then
					least = dx * dx + dy * dy
					high[cell] = high[other]
				end
			end
		end
	end
	local shape: Shape = { nx = nx, ny = ny, mirrored = mirrored, real = real, high = high }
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
	local shape = if open then shapeOf(model.Name .. "^", part) else nil
	shape = shape or shapeOf(model.Name, part)
	if not shape then return nil end
	local nx, ny, high, real = shape.nx, shape.ny, shape.high, shape.real
	local function cell(x: number, y: number): (number, number) -- in cells from the middle of the first one
		local across = x / scale.X
		if shape.mirrored then across = -across end
		return math.clamp((across + 0.5) * nx - 0.5, 0, nx - 1), math.clamp((y / scale.Y + 0.5) * ny - 0.5, 0, ny - 1)
	end
	local function near(x: number, y: number): number
		local cx, cy = cell(x, y)
		local ix, iy = math.min(math.floor(cx), nx - 2), math.min(math.floor(cy), ny - 2)
		local kx, ky = cx - ix, cy - iy
		local first = iy * nx + ix + 1
		local low = high[first] + (high[first + 1] - high[first]) * kx
		local up = high[first + nx] + (high[first + nx + 1] - high[first + nx]) * kx
		return (low + (up - low) * ky) * scale.Z
	end
	return {
		near = near,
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
			local cx, cy = cell(x, y)
			return if real[math.round(cy) * nx + math.round(cx) + 1] then near(x, y) else nil
		end,
	}
end

return ArmourSurface
