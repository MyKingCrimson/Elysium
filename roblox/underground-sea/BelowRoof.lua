--!strict
-- Purpose: the roof of the sea under the continent: stars and hanging rock round the camera, real distance, no loop of their own.
-- Dependencies: ReplicatedStorage.Below (.Roof), ReplicatedStorage.BelowRoofMeshes (StarsColdA/B, StarsWarmA/B, ToothA/B/C).
-- Public: BelowRoof.show(at: Vector3) keeps the roof round this point (call it as often as you like), BelowRoof.hide().
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any

local ROOF = Below.Roof or {
	Height = -1560, -- the plane of the stars
	Tile = 2000, -- one mesh covers this square
	Reach = 2, -- tiles in each direction: 5 by 5
	TeethEvery = 1400, -- one hanging mass in each square of this size, where chance allows
	TeethReach = 4,
	TeethChance = 0.45,
	KeepFree = 1100, -- no hanging mass this near an island's middle
	Cold = Color3.fromRGB(150, 190, 215),
	Warm = Color3.fromRGB(255, 190, 120),
	Rock = Color3.fromRGB(16, 21, 24),
}

local BelowRoof = {}
local folder: Folder? = nil
local free: { [string]: { BasePart } } = {}
local used: { [string]: { name: string, part: BasePart } } = {}
local lastCell: string? = nil

local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end

local function take(name: string): BasePart?
	local pool = free[name]
	if pool and #pool > 0 then return table.remove(pool) end
	local meshes = RS:FindFirstChild("BelowRoofMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source then return nil end
	local part = source:Clone() :: BasePart
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	local star = string.sub(name, 1, 5) == "Stars"
	part.Material = star and Enum.Material.Neon or Enum.Material.Slate
	part.Color = if not star then ROOF.Rock elseif string.find(name, "Cold") then ROOF.Cold else ROOF.Warm
	return part
end

local function place(wanted: { [string]: boolean }, key: string, name: string, cf: CFrame)
	wanted[key] = true
	if used[key] then return end
	local part = take(name)
	if not part then return end
	part.CFrame = cf
	part.Parent = folder
	used[key] = { name = name, part = part }
end

local function clearOfIslands(x: number, z: number): boolean
	for _, island in Below.Islands do
		local d = Vector3.new(x - island.arrive.X, 0, z - island.arrive.Z)
		if d.Magnitude < ROOF.KeepFree then return false end
	end
	return true
end

function BelowRoof.show(at: Vector3)
	local cx, cz = math.round(at.X / ROOF.Tile), math.round(at.Z / ROOF.Tile)
	local tx, tz = math.round(at.X / ROOF.TeethEvery), math.round(at.Z / ROOF.TeethEvery)
	local cell = `{cx},{cz},{tx},{tz}`
	if cell == lastCell then return end -- nothing to do until the next square
	lastCell = cell
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "BelowRoof"
		f.Parent = workspace
		folder = f
	end
	local wanted: { [string]: boolean } = {}
	for i = cx - ROOF.Reach, cx + ROOF.Reach do
		for j = cz - ROOF.Reach, cz + ROOF.Reach do
			local kind = if chance(i, j, 1) < 0.5 then "A" else "B"
			local turn = CFrame.Angles(0, math.floor(chance(i, j, 2) * 4) * math.pi / 2, 0)
			local cf = CFrame.new(i * ROOF.Tile, ROOF.Height, j * ROOF.Tile) * turn
			place(wanted, `c{i},{j}`, "StarsCold" .. kind, cf)
			place(wanted, `w{i},{j}`, "StarsWarm" .. kind, cf)
		end
	end
	for i = tx - ROOF.TeethReach, tx + ROOF.TeethReach do
		for j = tz - ROOF.TeethReach, tz + ROOF.TeethReach do
			if chance(i, j, 3) > ROOF.TeethChance then continue end
			local x = (i + chance(i, j, 4) - 0.5) * ROOF.TeethEvery
			local z = (j + chance(i, j, 5) - 0.5) * ROOF.TeethEvery
			if not clearOfIslands(x, z) then continue end
			local name = ({ "ToothA", "ToothB", "ToothC" })[1 + math.floor(chance(i, j, 6) * 3)]
			local part = RS:FindFirstChild("BelowRoofMeshes") and RS.BelowRoofMeshes:FindFirstChild(name)
			local half = if part then (part :: BasePart).Size.Y / 2 else 0
			place(wanted, `t{i},{j}`, name, CFrame.new(x, ROOF.Height + 80 - half, z) * CFrame.Angles(0, chance(i, j, 7) * 6.28, 0))
		end
	end
	for key, u in used do
		if not wanted[key] then
			u.part.Parent = nil
			free[u.name] = free[u.name] or {}
			table.insert(free[u.name], u.part)
			used[key] = nil
		end
	end
end

function BelowRoof.hide()
	for _, u in used do u.part:Destroy() end
	for _, pool in free do
		for _, part in pool do part:Destroy() end
	end
	table.clear(used)
	table.clear(free)
	lastCell = nil
	if folder then folder:Destroy() end
	folder = nil
end

return BelowRoof
