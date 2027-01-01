--!strict
-- Purpose: picks the water somebody has to do with: the sea under the sky, one of the seas under the ground (Sea.at), or the water that stands inside a mine, all said in the words of Sea, so that the strokes, breath, cold and pressure are the same everywhere.
-- Dependencies: Sea; Mines.Data.<Site>.water; workspace.Mines.<Site> and the two copies in workspace.Passages.<Site> (attributes Origin, Water<n> = where basin n stands now, set by MineWorks); player attribute InCave.
-- Public: into(player?, position?) chooses the water for the calls that follow (nothing = the sea); pool() -> surface? (a mine's); below() -> "under" | "core"? (a sea under the ground); wet(player, position) -> surface?;
--   covers (false as well in a dry mine), height, level, depth, bed, current, region as in Sea.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	Edge = 1, -- studs round a cell of the water's grid that still count as in it: the rock stands a little inside the grid
	Under = 3, -- and this far under its floor
	Over = 14, -- this high above the water it is known already: whoever falls in is caught at the surface
	Below = -1500, -- under this height the sea under the sky ends
	Rung = 3.2, -- studs: whoever is this near a ladder that hangs in the water climbs it and doesn't swim
	Region = "bay", -- still, sheltered water: how fast the cold climbs
}

local Inner = {}
local top: number?, floor = nil, 0
local sea, dry = Sea, false -- the open water that was chosen; whether there is none here
local data: { [string]: any } = {}
local bounds: { [any]: { number } } = {}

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

-- the box round all the water of one place, so that most questions end after six comparisons
local function rim(d: any): { number }
	local r = bounds[d]
	if not r then
		r = { math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge }
		for _, basin in d.water do
			local b = basin.boxes
			for i = 1, #b, 6 do
				for axis = 0, 2 do
					r[axis + 1] = math.min(r[axis + 1], b[i + axis])
					r[axis + 4] = math.max(r[axis + 4], b[i + axis] + b[i + axis + 3])
				end
			end
		end
		bounds[d] = r
	end
	return r
end

-- the surface and the floor of the water in one standing model at this place; the third is true for whoever is at a ladder of it
local function look(site: string, model: Instance?, p: Vector3): (number?, number, boolean?)
	local origin = model and model:GetAttribute("Origin")
	local d = typeof(origin) == "CFrame" and dataOf(site)
	if not model or not d or not d.water or #d.water == 0 then return nil, 0 end
	local q = (origin :: CFrame):PointToObjectSpace(p)
	local e, r = CFG.Edge, rim(d)
	if q.X < r[1] - e or q.X > r[4] + e or q.Z < r[3] - e or q.Z > r[6] + e or q.Y < r[2] - CFG.Under or q.Y > r[5] + CFG.Over then return nil, 0 end
	local rungs = model:FindFirstChild("Ladders")
	for _, t in rungs and rungs:GetChildren() or {} do
		local at = (t :: BasePart).Position
		if (t :: BasePart).CanCollide and p.Y > at.Y - (t :: BasePart).Size.Y / 2 - 1 and (p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2 < CFG.Rung ^ 2 then return nil, 0, true end
	end
	for n, basin in d.water do
		local now = model:GetAttribute("Water" .. n)
		local level = if type(now) == "number" then now else basin.level
		if q.Y > level + CFG.Over or type(basin.dry) == "number" and level <= basin.dry + 0.5 then continue end
		local b, low, high, inside = basin.boxes, math.huge, -math.huge, false
		for i = 1, #b, 6 do
			if q.X > b[i] - e and q.X < b[i] + b[i + 3] + e and q.Z > b[i + 2] - e and q.Z < b[i + 2] + b[i + 5] + e then
				local from, to = b[i + 1], b[i + 1] + b[i + 4]
				if from < level then
					low, high = math.min(low, from), math.max(high, to)
					inside = inside or q.Y > from - CFG.Under and q.Y < to + e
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

-- The mine the player is in, then the ways between the mines: each of those stands twice, and its first steps still count as the mine behind it
-- (InCave also comes up to half a second late), so the place itself says which water it is.
local function find(player: Player, p: Vector3): (number?, number)
	local site = player:GetAttribute("InCave")
	local all = workspace:FindFirstChild("Mines")
	if type(site) == "string" then
		local y, low, climbs = look(site, all and all:FindFirstChild(site), p)
		if y or climbs then return y, low end
	end
	local ways = workspace:FindFirstChild("Passages")
	for _, way in ways and ways:GetChildren() or {} do
		for _, copy in way:GetChildren() do
			local y, low, climbs = look(way.Name, copy, p)
			if y or climbs then return y, low end
		end
	end
	return nil, 0
end

function Inner.into(player: Player?, p: Vector3?)
	top, sea, dry = nil, Sea, false
	if not p then return end
	local cave = player and player:GetAttribute("InCave")
	if player and cave then
		top, floor = find(player, p)
		if top then return end
	end
	if p.Y > CFG.Below then
		dry = cave ~= nil
	elseif Sea.at then
		sea = Sea.at(p.Y)
		dry = type(cave) == "string" and cave ~= "Below" -- in a mine as deep as that
	else
		dry = true -- an older sea knows nothing of the waters below: there the engine's own swimming stands
	end
end

function Inner.below(): string? return if top == nil and sea ~= Sea then sea.id else nil end

function Inner.pool(): number? return top end

function Inner.wet(player: Player, p: Vector3): number?
	local y = find(player, p)
	return y and p.Y < y and y or nil
end

function Inner.covers(x: number, z: number): boolean return top ~= nil or not dry and sea.covers(x, z) end
function Inner.height(x: number, z: number, now: number): number return top or sea.height(x, z, now) end
function Inner.level(x: number, z: number, now: number): number return top or sea.level(x, z, now) end
function Inner.depth(x: number, z: number, now: number): number return if top then top - floor else sea.depth(x, z, now) end
function Inner.bed(x: number, z: number): number return if top then floor else sea.bed(x, z) end
function Inner.region(x: number, z: number): string return if top then CFG.Region else sea.region(x, z) end
function Inner.current(x: number, z: number, now: number): (number, number)
	if top then return 0, 0 end
	return sea.current(x, z, now)
end

return Inner
