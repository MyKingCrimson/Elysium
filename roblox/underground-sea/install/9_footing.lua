-- 9_footing.lua: run after the islands. Studio cuts a hollow piece (hull, tunnel, spiral) into convex blocks that fill its inside,
-- so nobody could stand on the deck or walk the tube. Those skins stop colliding; plain invisible shapes in Below_X.Footing carry people instead.
-- Needs: workspace.Below, ReplicatedStorage.BelowWaysTmp (only while installing). Safe to run again. Undo: delete the Footing folders, CanCollide = true on SOFT.
local AS = game:GetService("AssetService")
local WAYS = loadstring(game.ReplicatedStorage.BelowWaysTmp.Source)()
local SOFT = { MarketCog__palette = 1, MarketCoaster__palette = 1, MarketHall__palette = 1, MarketHall__rope = 1, MarketHall__woodrust = 1,
	MarketCog__woodtar = 1, MarketCoaster__woodteal = 1, MarketOpen__woodpale = 1, SpineCog__woodtar = 1, Tube__rock = 1, MastStair__rope = 1,
	MouthLip__rock = 1 }
local HULL = { MarketCog__woodtar = "MarketCog__wood", MarketCoaster__woodteal = "MarketCoaster__wood", MarketOpen__woodpale = "MarketOpen__wood" }
local out = {}

local function plain(p: BasePart, name: string, folder: Instance)
	p.Name, p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow, p.Transparency = name, true, false, true, true, false, 1
	p.Material, p.Parent = Enum.Material.Slate, folder
end

for _, isle in workspace.Below:GetChildren() do
	local old = isle:FindFirstChild("Footing")
	if old then old.Parent = nil end
	local foot = Instance.new("Folder")
	foot.Name = "Footing"
	local soft, hulls = 0, {}
	for _, d in isle:GetDescendants() do
		if d:IsA("MeshPart") then
			local thinRope = d.Name:match("__rope$") ~= nil
			if (SOFT[d.Name] or thinRope) and d.CanCollide then d.CanCollide = false soft += 1 end
			if HULL[d.Name] then hulls[d] = true end
		end
	end
	-- a ship's hull: the convex shape of its skin, squashed so that its top is the deck
	local pr = RaycastParams.new()
	pr.FilterType, pr.RespectCanCollide = Enum.RaycastFilterType.Include, true
	local deck, n = {}, 0
	for _, row in WAYS do
		if isle.Name == "Below_" .. row[1] then
			for _, way in row[2] do
				for i = 2, #way do
					local p = Vector3.new(unpack(way[i]))
					for h in hulls do
						local l = h.CFrame:PointToObjectSpace(p)
						if not deck[h] and math.abs(l.X) < h.Size.X * .3 and math.abs(l.Z) < h.Size.Z * .42 and math.abs(l.Y) < h.Size.Y then deck[h] = l.Y end
					end
				end
			end
		end
	end
	local byMesh = {}
	for h, y in deck do byMesh[h.Name] = math.min(byMesh[h.Name] or 1e9, y) end
	for h in hulls do
		local y = byMesh[h.Name]
		if y then
			local q = AS:CreateMeshPartAsync(h.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.Hull, RenderFidelity = Enum.RenderFidelity.Performance })
			local bottom = -h.Size.Y / 2
			local tall = y - .7 - bottom
			q.Size = Vector3.new(h.Size.X * .94, tall, h.Size.Z * .96)
			q.CFrame = h.CFrame * CFrame.new(0, bottom + tall / 2, 0)
			plain(q, "Hull", foot)
			n += 1
		end
	end
	-- the lava tube: two rows of walls and a lid along its middle
	if isle.Name == "Below_BurningShore" then
		for _, row in WAYS do
			for _, way in (row[1] == "BurningShore") and row[2] or {} do
				if way[1] == "back through the tube" then
					for i = 3, #way - 2 do
						local a, b = Vector3.new(unpack(way[i])), Vector3.new(unpack(way[i + 1]))
						local mid = CFrame.lookAt((a + b) / 2, b)
						local long = (b - a).Magnitude + 3
						local atForge = (mid.Position - Vector3.new(10360, -2985, -5496)).Magnitude < 16 -- the way out has to stay open
						for _, s in if atForge then {} else { { 11, 7, 2, 18 }, { -11, 7, 2, 18 } } do
							local w = Instance.new("Part")
							w.Size, w.CFrame = Vector3.new(s[3], s[4], long), mid * CFrame.new(s[1], s[2], 0)
							plain(w, "TubeWall", foot)
							n += 1
						end
					end
				end
			end
		end
	end
	if n > 0 then foot.Parent = isle end
	out[#out + 1] = isle.Name .. ": " .. soft .. " skins soft, " .. n .. " footings"
end
return table.concat(out, "\n")
