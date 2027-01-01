--!strict
-- Purpose: the water that stands inside a mine, said in the words of Sea, so that swimmers there have the same strokes, breath, cold and pressure as in the open sea.
-- Dependencies: Sea; Mines.Data.<Site>.water; workspace.Mines.<Site> or the copies in workspace.Passages.<Site> (attributes Origin, Water<n> = where basin n stands now, set by MineWorks); player attribute InCave.
-- Public: into(player?, position?) chooses the water for the calls that follow (nothing = the sea); pool() -> surface?; wet(player, position) -> surface?;
--   covers, height, level, bed, current, region as in Sea.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	Edge = 1, -- studs round a cell of the water's grid that still count as in it: the rock stands a little inside the grid
	Over = 14, -- this high above the water it is known already: whoever falls in is caught at the surface
	Rung = 3.2, -- this near to an open ladder the hands take it
	Region = "bay", -- still, sheltered water: how fast the cold climbs
}

local Inner = {}
local top: number?, floor = nil, 0
local data: { [string]: any } = {}

local function dataOf(site: string): any
	local found = data[site]
	if found == nil then
		local home = ReplicatedStorage:FindFirstChild("Mines")
		local all = home and home:FindFirstChild("Data")
		local m = all and all:FindFirstChild(site)
		found = m and (require :: any)(m) or false
		data[site] = found
	end
	return found
end

-- the surface and the floor of the mine's water at this place
local function find(player: Player, p: Vector3): (number?, number)
	local site = player:GetAttribute("InCave")
	local d = type(site) == "string" and dataOf(site)
	if not d or not d.water or #d.water == 0 then return nil, 0 end
	local all = workspace:FindFirstChild("Mines")
	local model = all and all:FindFirstChild(site :: string)
	if not model then -- a way between two mines stands twice: the copy this place lies in is the near one
		local ways, far = workspace:FindFirstChild("Passages"), math.huge
		local way = ways and ways:FindFirstChild(site :: string)
		for _, copy in way and way:GetChildren() or {} do
			local at = copy:GetAttribute("Origin")
			local d = typeof(at) == "CFrame" and ((at :: CFrame).Position - p).Magnitude or math.huge
			if d < far then model, far = copy, d end
		end
	end
	local origin = model and model:GetAttribute("Origin")
	if not model or typeof(origin) ~= "CFrame" then return nil, 0 end
	local q = (origin :: CFrame):PointToObjectSpace(p)
	local e = CFG.Edge
	local rungs = model:FindFirstChild("Ladders")
	for _, t in rungs and rungs:GetChildren() or {} do -- a rope ladder that hangs in the water: whoever is at it climbs and does not swim
		if t.CanCollide and p.Y > t.Position.Y - t.Size.Y / 2 - 1 and (Vector3.new(p.X, 0, p.Z) - Vector3.new(t.Position.X, 0, t.Position.Z)).Magnitude < CFG.Rung then return nil, 0 end
	end
	for n, basin in d.water do
		local now = model:GetAttribute("Water" .. n)
		local level = if type(now) == "number" then now else basin.level
		if q.Y > level + CFG.Over or basin.dry and level <= basin.dry + 0.5 then continue end
		local b, low, high, inside = basin.boxes, math.huge, -math.huge, false
		for i = 1, #b, 6 do
			if q.X > b[i] - e and q.X < b[i] + b[i + 3] + e and q.Z > b[i + 2] - e and q.Z < b[i + 2] + b[i + 5] + e then
				local from, to = b[i + 1], b[i + 1] + b[i + 4]
				if from < level then
					low, high = math.min(low, from), math.max(high, to)
					inside = inside or q.Y > from - 3 and q.Y < to + e
				end
			end
		end
		-- in the water, or over an open pool of it; a dry hall under or beside the water is neither
		if inside or high >= level - 0.5 and high > -math.huge and q.Y >= level then
			local y = (origin :: CFrame).Y
			return level + y, low + y
		end
	end
	return nil, 0
end

function Inner.into(player: Player?, p: Vector3?)
	top = nil
	if player and p and player:GetAttribute("InCave") then top, floor = find(player, p) end
end

function Inner.pool(): number? return top end

function Inner.wet(player: Player, p: Vector3): number?
	local y = find(player, p)
	return y and p.Y < y and y or nil
end

function Inner.covers(x: number, z: number): boolean return top ~= nil or Sea.covers(x, z) end
function Inner.height(x: number, z: number, now: number): number return top or Sea.height(x, z, now) end
function Inner.level(x: number, z: number, now: number): number return top or Sea.level(x, z, now) end
function Inner.bed(x: number, z: number): number return if top then floor else Sea.bed(x, z) end
function Inner.region(x: number, z: number): string return if top then CFG.Region else Sea.region(x, z) end
function Inner.current(x: number, z: number, now: number): (number, number)
	if top then return 0, 0 end
	return Sea.current(x, z, now)
end

return Inner
