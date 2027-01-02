--!strict
-- Purpose: puts a mine into the world (model, hollow ground, water, ore, ladders) and knows who is inside which mine.
-- Dependencies: MineConfig, MineRules, Data (ReplicatedStorage.Mines); models in ServerStorage.MineModels; CraftWorld calls build.
-- Public: has(site), build(site, W, atPos?, rng) -> record?, watch(), siteAt(pos) -> in, near, ladders(list, origin) -> Folder; records, joins

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))

export type Record = {
	site: string, data: any, model: Model, origin: CFrame, pieces: { [string]: Model }, level: number, under: boolean,
	lo: Vector3, hi: Vector3, mouth: CFrame,
}

local P = {}
P.records = {} :: { [string]: Record }
P.joins = {} :: { [string]: any } -- filled by MineJoins: the ways to the sea below

local function models(): Instance?
	return ServerStorage:FindFirstChild("MineModels")
end

function P.has(site: string): boolean
	local m = models()
	return m ~= nil and m:FindFirstChild(site) ~= nil and folder:FindFirstChild("Data") ~= nil and (folder :: any).Data:FindFirstChild(site) ~= nil
end

local function cframe(p: { number }): CFrame -- { second, x, y, z, nine numbers of the turning }
	return CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
end
P.cframe = cframe

-- where the mine's own zero point comes to stand, if the map gave it a mouth. The map's part stands at the feet of the doorway and
-- its front looks out, so the first point of the mine's way lies on it. Quarter turns, and 4 studs sideways: the grain of the water.
function P.placed(site: string, W: any): CFrame?
	local cf: CFrame?
	local map = workspace:FindFirstChild("ElysiumMap")
	local places = map and map:FindFirstChild("Locations")
	local mark = places and places:FindFirstChild(site .. "Mouth")
	local spot = G.Spots[site]
	local ground = map and map:FindFirstChild("Ground")
	if spot and ground and ground:FindFirstChild("Mine_" .. site) then
		return CFrame.new(spot[1], spot[2], spot[3]) * CFrame.Angles(0, spot[4] * math.pi / 2, 0)
	end
	if mark and mark:IsA("BasePart") then
		local _, turn = mark.CFrame:ToOrientation()
		local way = CFrame.Angles(0, math.round(turn / (math.pi / 2)) * math.pi / 2 - math.pi / 2, 0) -- the mine runs along its own x, away from where the front looks
		local door = G.Door[site] or (require((folder :: any).Data[site]) :: any).mouth
		cf = CFrame.new(mark.Position) * way * CFrame.new(-door[1], -door[2], -door[3])
	elseif G.Places[site] then
		local q = G.Places[site]
		cf = CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0, (q[4] or 0) * math.pi / 2, 0)
	end
	if not cf then return nil end
	local _, yaw = cf:ToOrientation()
	local function snap(v: number): number return math.round(v / 4) * 4 end
	return CFrame.new(snap(cf.X), cf.Y, snap(cf.Z)) * CFrame.Angles(0, math.round(yaw / (math.pi / 2)) * math.pi / 2, 0)
end

local function fill(origin: CFrame, x: number, y: number, z: number, sx: number, sy: number, sz: number, what: Enum.Material)
	workspace.Terrain:FillBlock(origin * CFrame.new(x + sx / 2, y + sy / 2, z + sz / 2), Vector3.new(sx, sy, sz), what)
end

-- fills or empties the water of one basin between two heights
function P.water(rec: any, basin: any, low: number, high: number, wet: boolean)
	local b = basin.boxes
	for i = 1, #b, 6 do
		local y, h = R.slab(b[i + 1], b[i + 4], low, high)
		if y and h then fill(rec.origin, b[i], y, b[i + 2], b[i + 3], h, b[i + 5], wet and Enum.Material.Water or Enum.Material.Air) end
	end
end

-- ropes and rungs are climbed on hidden trusses
function P.ladders(list: { { number } }, origin: CFrame): Folder
	local ladders = Instance.new("Folder")
	ladders.Name = "Ladders"
	for _, c in ipairs(list) do
		local t = Instance.new("TrussPart")
		local h = math.max(2, math.floor(c[4] / 2) * 2)
		t.Size = Vector3.new(2, h, 2)
		t.CFrame = origin * CFrame.new(c[1], c[2] + h / 2, c[3])
		t.Anchored, t.Transparency, t.CastShadow = true, 1, false
		t.Parent = ladders
	end
	return ladders
end

function P.build(site: any, W: any, gridOrigin: Vector3?, rng: Random): Record?
	local id = site.id
	if not P.has(id) then return nil end
	local data = require((folder :: any).Data[id]) :: any
	local placed = P.placed(id, W)
	local lo, hi = R.bounds(data.air)
	local origin = placed
	if not origin then
		if not gridOrigin then return nil end
		local y = math.max(G.Below, G.Deep - lo[2])
		origin = CFrame.new(math.round(gridOrigin.X / 4) * 4, math.ceil(y / 4) * 4, math.round(gridOrigin.Z / 4) * 4)
	end
	local o = origin :: CFrame
	if o.Y + lo[2] < workspace.FallenPartsDestroyHeight + 20 then
		warn(("[Mines] %s would reach down to %d, but the world ends at %d: not built"):format(id, o.Y + lo[2], workspace.FallenPartsDestroyHeight))
		return nil
	end

	-- the ground gives way before the model stands in it
	if placed then
		local a = data.air
		for i = 1, #a, 6 do fill(o, a[i], a[i + 1], a[i + 2], a[i + 3], a[i + 4], a[i + 5], Enum.Material.Air) end
	end

	local model = ((models() :: Instance):FindFirstChild(id) :: Model):Clone()
	model.WorldPivot = CFrame.identity
	model:PivotTo(o)
	model:SetAttribute("Site", id)
	model:SetAttribute("Origin", o)
	model:SetAttribute("Placed", placed ~= nil)
	-- a mine arrives on a player's machine as one: loaded piece by piece, a floor can still be missing where somebody already walks
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	local pieces: { [string]: Model } = {}
	local box = model:FindFirstChild("Pieces")
	for _, p in ipairs(box and box:GetChildren() or {}) do
		local poses = data.poses[p.Name]
		if p:IsA("Model") and poses then
			p:PivotTo(o * cframe(poses[1]))
			pieces[p.Name] = p
		end
	end
	local rec: Record = {
		site = id, data = data, model = model, origin = o, pieces = pieces, level = 0, under = placed ~= nil,
		lo = Vector3.new(lo[1], lo[2], lo[3]), hi = Vector3.new(hi[1], hi[2], hi[3]),
		mouth = o * CFrame.new(data.mouth[1], data.mouth[2] + 3, data.mouth[3]),
	}
	for _, basin in ipairs(data.water) do P.water(rec, basin, -1e4, basin.level, true) end

	P.ladders(data.climb, o).Parent = model

	local home = workspace:FindFirstChild("Mines")
	if not home then
		home = Instance.new("Folder")
		home.Name = "Mines"
		home.Parent = workspace
	end
	local old = home:FindFirstChild(id)
	if old then old:Destroy() end
	model.Parent = home

	for _, v in ipairs(data.veins) do
		local at = Vector3.new(v.at[1], v.at[2] - (v.hang and 0 or 0.4), v.at[3])
		local cf = o * CFrame.lookAt(at, at + Vector3.new(v.face[1], 0, v.face[2]))
		W.makeVein(id, v.ore, rng:NextNumber() < W.activeShare and "active" or "static", v.zone, cf, rng, v.hang, v.hang and "Wall" or "Face") -- the last word: PR 54's vein shapes, a small one in a wall or a full one facing the way
	end
	P.records[id] = rec
	return rec
end

function P.localOf(rec: Record, pos: Vector3): Vector3
	return rec.origin:PointToObjectSpace(pos)
end

-- the mine this point is in; in the deep grid everything round the model counts, there is nothing else there
function P.siteAt(pos: Vector3): (string?, string?)
	for id, join in pairs(P.joins) do
		for side, cf in pairs(join.copies) do
			local q = cf:PointToObjectSpace(pos)
			if R.inside(join.data.air, q.X, q.Y, q.Z) then
				-- up to the first corner the mine can still be seen, so it stays awake
				local s = R.nearestOn(join.path, q.X, q.Y, q.Z)
				if side == "A" and s < G.Join.Keep then return join.mine, join.mine end
				if join.to and side == "B" and s > join.length - G.Join.Keep then return join.to, join.to end
				return id, id
			elseif join.to then -- the hewn doorway before it
				local far = join.path[#join.path]
				local x, y, z = q.X, q.Y, q.Z
				if side == "B" then x, y, z = far[1] - q.X, q.Y - far[2], q.Z - far[3] end
				if x > -G.Join.Sleeve and x <= 0 and y > -1.5 and y < 11 and math.abs(z) < 6 then
					local mine = side == "A" and join.mine or join.to
					return mine, mine
				end
			end
		end
	end
	local near: string?
	for id, rec in pairs(P.records) do
		local q = rec.origin:PointToObjectSpace(pos)
		local lo, hi = rec.lo, rec.hi
		local away = math.max(lo.X - q.X, q.X - hi.X, lo.Y - q.Y, q.Y - hi.Y, lo.Z - q.Z, q.Z - hi.Z)
		if away < G.Near then
			near = id
			if not rec.under then return id, id end
			if away < 0 and R.inside(rec.data.air, q.X, q.Y, q.Z) then return id, id end
		end
	end
	return nil, near
end

-- tells every player's machine which mine they are in (InCave) and which one is near enough to wake (NearMine)
function P.watch()
	local mine: { [Player]: string } = {}
	local kept: { [Player]: Model } = {} -- the mine that stays loaded for them while they are in it or near it
	Players.PlayerRemoving:Connect(function(p) mine[p], kept[p] = nil, nil end)
	local function keep(player: Player, near: string?)
		local rec = near and P.records[near]
		local model = rec and rec.model
		if kept[player] == model then return end
		if kept[player] then kept[player]:RemovePersistentPlayer(player) end
		kept[player] = model
		if model then model:AddPersistentPlayer(player) end
	end
	task.spawn(function()
		while next(P.records) do
			for _, player in ipairs(Players:GetPlayers()) do
				local root = player.Character and player.Character.PrimaryPart
				if root then
					local id, near = P.siteAt(root.Position)
					local low = root.Position.Y < G.Join.Under
					if id then -- on a way down the mark comes at its top: the sea's guard kills whoever is deep without it, and it may look first
						local char = player.Character :: Model
						local sea = G.Joins[id] and G.Joins[id].sea
						if (sea or root.Position.Y < -300) and not char:GetAttribute("Below") then char:SetAttribute("Below", "Way") end
						if root.Position.Y > -200 and not sea and char:GetAttribute("Below") then char:SetAttribute("Below", nil) end
					elseif low and mine[player] then
						mine[player] = nil
						player:SetAttribute("InCave", "Below") -- no weather and no open sea under the continent
					elseif not low and not mine[player] and player:GetAttribute("InCave") == "Below" then
						player:SetAttribute("InCave", nil)
					end
					if player:GetAttribute("NearMine") ~= near then player:SetAttribute("NearMine", near) end
					keep(player, near)
					if id and mine[player] ~= id then
						mine[player] = id
						player:SetAttribute("InCave", id)
					elseif not id and mine[player] then
						if player:GetAttribute("InCave") == mine[player] then player:SetAttribute("InCave", nil) end
						mine[player] = nil
					end
				end
			end
			task.wait(G.Tick)
		end
	end)
end

return P
