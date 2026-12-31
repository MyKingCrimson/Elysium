-- The game's ground round the mines: cuts the opening of each mine out of it. Run once in Studio (command bar or loadstring), after arrange_mines.
-- The ground is made of plates 6 studs thick. A plate that reaches into an opening is put away in ServerStorage.MineGroundBackup, and what
-- lies outside the opening is laid again with plates of the same make, colour and tags. The mine's own turf closes the ground up to there.
-- UNDO = true puts every plate back. ONLY = "EmeraldCave" does one mine.
local UNDO, ONLY = false, nil
local SPOTS = { -- from tools/mines/sites.py
	EmeraldCave = { at = { -6456, 119, -540, 2 }, outline = { -54, 47, -50, 47 }, old = "EmeraldCave" },
	SapphireCave = { at = { 2480, 48, 2260, 1 }, outline = { -37, 44, -36, 36 } },
	CoalCave = { at = { -11812, 116.5, -4224, 1 }, outline = { -58, 60, -58, 58 } },
	LeadCave = { at = { -6160, 98, -2460, 1 }, outline = { -150, 190, -66, 76 } },
	AmethystCave = { at = { -5252, 172, 4912, 2 }, outline = { 148, 212, -18, 54 } },
	RubyCave = { at = { -6332, 155, 3740, 1 }, outline = { -68, 80, -80, 80 } },
	HearthholmDelve = { at = { -6460, 75, 4560, 0 }, outline = { -78, 44, -34, 57 } },
}

-- places where the mine goes on from a passage of the map: pieces that close it are put away, open ones stand in for them
local DOORS = {
	HearthholmDelve = {
		home = { "HearthholmBlueHour", "Look" },
		swap = { -- the open pieces lie in ServerStorage.MineImport or MineModels (from HB_mine__earth_open.glb): middle and size as the map gave them
			{ old = "HB_mine__earth", new = "HB_mine__earth_open", at = Vector3.new(-6514.44, 139.59, 4653.19), size = Vector3.new(96.78, 26.34, 81.62) },
			{ old = "HB_mine__plain", new = "HB_mine__plain_open", at = Vector3.new(-6516.22, 135.32, 4669), size = Vector3.new(7.28, 11, 86) },
		},
		stop = { folder = { "HearthholmBlueHour", "Solid" }, at = Vector3.new(-6518, 135.4, 4615) }, -- the unseen block at the passage's end
	},
}

local CollectionService, ServerStorage = game:GetService("CollectionService"), game:GetService("ServerStorage")
local map = workspace:WaitForChild("ElysiumMap")
local ground = map:WaitForChild("Ground")
local THICK = 6

-- the corners of the side of a plate that looks up, in order round it (the broadest one from above: on a steep slope a plate's edge can look up more)
local FACES = {
	Block = { { 1, 2, 4, 3 }, { 5, 7, 8, 6 }, { 1, 5, 6, 2 }, { 3, 4, 8, 7 }, { 1, 3, 7, 5 }, { 2, 6, 8, 4 } },
	Wedge = { { 1, 2, 4, 3 }, { 3, 4, 8, 7 }, { 1, 7, 8, 2 }, { 1, 3, 7 }, { 2, 8, 4 } },
}
local function upper(p)
	local c = {}
	for i = 0, 7 do
		local v = Vector3.new(i % 2 - 0.5, i // 4 - 0.5, i // 2 % 2 - 0.5)
		c[i + 1] = p.CFrame * Vector3.new(v.X * p.Size.X, v.Y * p.Size.Y, v.Z * p.Size.Z)
	end
	local best, most = nil, 0.5
	for _, f in ipairs(p:IsA("WedgePart") and FACES.Wedge or FACES.Block) do
		local n = (c[f[2]] - c[f[1]]):Cross(c[f[3]] - c[f[1]]).Unit
		local mid = Vector3.zero
		for _, k in ipairs(f) do mid += c[k] / #f end
		if n:Dot(mid - p.Position) < 0 then n = -n end
		local seen = 0
		for i = 2, #f - 1 do seen += (c[f[i]] - c[f[1]]):Cross(c[f[i + 1]] - c[f[1]]).Magnitude / 2 * n.Y end
		if seen > most then best, most = f, seen end
	end
	if not best then return nil end
	local out = {}
	for _, k in ipairs(best) do table.insert(out, c[k]) end
	return out
end

-- the part of a plate on one side of a line: keeps what has side(v) >= 0
local function half(poly, side)
	local out = {}
	for i, a in ipairs(poly) do
		local b = poly[i % #poly + 1]
		local s, t = side(a), side(b)
		if s >= 0 then table.insert(out, a) end
		if (s > 0 and t < 0) or (s < 0 and t > 0) then table.insert(out, a:Lerp(b, s / (s - t))) end
	end
	return #out >= 3 and out or nil
end

local function area(a, b, c) return (b - a):Cross(c - a).Magnitude / 2 end

-- a triangle of ground: two wedges lying on their side, their upper faces in one plane with the plate they come from
local function lay(a, b, c, like, into)
	if area(a, b, c) < 0.3 then return 0 end
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab >= ac and ab >= bc then a, b, c = c, a, b elseif ac >= ab and ac >= bc then a, b, c = b, c, a end -- a stands opposite the longest side bc
	local n = (b - a):Cross(c - a).Unit
	if n.Y < 0 then n, b, c = -n, c, b end
	local along = (c - b).Unit
	local foot = b + along * (a - b):Dot(along)
	local up = (a - foot)
	local made = 0
	for _, q in ipairs({ b, c }) do
		local long, tall = (q - foot).Magnitude, up.Magnitude
		if long > 0.05 and tall > 0.05 then
			local back = (foot - q).Unit -- the wedge's high end lies at the foot
			local y = up.Unit
			local x = y:Cross(back)
			local mid = (q + a) / 2 - n * (THICK / 2)
			local w
			if like:IsA("WedgePart") then w = like:Clone() else
				w = Instance.new("WedgePart")
				for _, k in ipairs({ "Name", "Color", "Material", "MaterialVariant", "Anchored", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "Transparency", "Reflectance", "TopSurface", "BottomSurface" }) do pcall(function() w[k] = like[k] end) end
				for k, v in pairs(like:GetAttributes()) do w:SetAttribute(k, v) end
				for _, t in ipairs(CollectionService:GetTags(like)) do CollectionService:AddTag(w, t) end
			end
			w.Size = Vector3.new(THICK, tall, long)
			w.CFrame = CFrame.fromMatrix(mid, x, y, back)
			w.Parent = into
			made += 1
		end
	end
	return made
end

local kept = ServerStorage:FindFirstChild("MineGroundBackup") or Instance.new("Folder")
kept.Name = "MineGroundBackup"
kept.Parent = ServerStorage

local function undo(id)
	local mine, box = ground:FindFirstChild("Mine_" .. id), kept:FindFirstChild(id)
	if mine then mine:Destroy() end
	for _, p in ipairs(CollectionService:GetTagged("MineDoor_" .. id)) do p:Destroy() end
	if not box then return 0 end
	local n = 0
	for _, slot in ipairs(box:GetChildren()) do
		local home = slot.Home.Value
		for _, p in ipairs(slot:GetChildren()) do
			if p ~= slot.Home then p.Parent = home n += 1 end
		end
	end
	box:Destroy()
	return n
end

local function away(p, box, slots)
	local home = p.Parent
	local slot = slots[home]
	if not slot then
		slot = Instance.new("Folder")
		slot.Name = home.Name
		local v = Instance.new("ObjectValue")
		v.Name, v.Value, v.Parent = "Home", home, slot
		slot.Parent = box
		slots[home] = slot
	end
	p.Parent = slot
end

local function under(path)
	local at = map
	for _, n in ipairs(path) do at = at and at:FindFirstChild(n) end
	return at
end

-- opens the map's passage into the mine; all of it or nothing, a half open door shows the void behind it
local function door(id, box, slots)
	local d = DOORS[id]
	if not d then return true end
	local look, solid = under(d.home), under(d.stop.folder)
	local models, fresh = ServerStorage:FindFirstChild("MineModels"), ServerStorage:FindFirstChild("MineImport")
	local pairs_, stop = {}, nil
	for _, s in ipairs(d.swap) do
		local old, new = look and look:FindFirstChild(s.old), (models and models:FindFirstChild(s.new, true)) or (fresh and fresh:FindFirstChild(s.new, true))
		if new and new:IsA("Model") then new = new:FindFirstChildWhichIsA("MeshPart", true) end -- the importer wraps the mesh in a model
		if not (old and new) then warn("[fit] " .. id .. ": the passage stays shut, missing " .. (old and s.new or s.old)) return false end
		table.insert(pairs_, { s, old, new })
	end
	for _, p in ipairs(solid and solid:GetChildren() or {}) do
		if p:IsA("BasePart") and (p.Position - d.stop.at).Magnitude < 1 then stop = p end
	end
	if not stop then warn("[fit] " .. id .. ": the block at the passage's end was not found, look whether the way is free") end
	for _, q in ipairs(pairs_) do
		local s, old, new = q[1], q[2], q[3]:Clone()
		for _, k in ipairs({ "Color", "Material", "MaterialVariant", "Anchored", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "Transparency", "Reflectance" }) do pcall(function() new[k] = old[k] end) end
		for _, c in ipairs(old:GetChildren()) do if c:IsA("SurfaceAppearance") then c:Clone().Parent = new end end
		for k, v in pairs(old:GetAttributes()) do new:SetAttribute(k, v) end
		for _, t in ipairs(CollectionService:GetTags(old)) do CollectionService:AddTag(new, t) end
		CollectionService:AddTag(new, "MineDoor_" .. id)
		new.Size, new.CFrame, new.Parent = s.size, CFrame.new(s.at), look
		away(old, box, slots)
	end
	if stop then away(stop, box, slots) end
	return true
end

for id, s in pairs(SPOTS) do
	if ONLY and ONLY ~= id then continue end
	local back = undo(id)
	if UNDO then print(("[fit] %s: %d plates back in their place"):format(id, back)) continue end
	local o = CFrame.new(s.at[1], s.at[2], s.at[3]) * CFrame.Angles(0, s.at[4] * math.pi / 2, 0)
	local x0, x1, z0, z1 = s.outline[1], s.outline[2], s.outline[3], s.outline[4]
	local box, slots, new = Instance.new("Folder"), {}, Instance.new("Folder")
	box.Name, new.Name = id, "Mine_" .. id
	box.Parent = kept
	local out, made, sum, all, most, like = 0, 0, Vector3.zero, 0, 0, nil
	local mid = o * Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	local reach = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 2
	for _, p in ipairs(ground:GetDescendants()) do
		if not p:IsA("BasePart") or p:IsA("MeshPart") then continue end
		local d = p.Position - mid
		if math.sqrt(d.X * d.X + d.Z * d.Z) > reach + p.Size.Magnitude / 2 then continue end
		local face = upper(p)
		if not face then continue end
		local poly = {}
		for i, v in ipairs(face) do poly[i] = o:PointToObjectSpace(v) end
		-- the four strips round the opening, one after another; what is left lies in it
		local rest, strips = poly, {}
		for _, side in ipairs({ function(v) return x0 - v.X end, function(v) return v.X - x1 end, function(v) return z0 - v.Z end, function(v) return v.Z - z1 end }) do
			if not rest then break end
			local a = half(rest, side)
			if a then table.insert(strips, a) end
			rest = half(rest, function(v) return -side(v) end)
		end
		if not rest then continue end
		local inside = 0
		for i = 2, #rest - 1 do inside += area(rest[1], rest[i], rest[i + 1]) end
		if inside < 0.5 then continue end
		for _, q in ipairs(strips) do
			for i = 2, #q - 1 do made += lay(o * q[1], o * q[i], o * q[i + 1], p, new) end
		end
		sum += Vector3.new(p.Color.R, p.Color.G, p.Color.B) * inside
		all += inside
		if inside > most then most, like = inside, p end
		away(p, box, slots)
		out += 1
	end
	if s.old then -- the entrance that stood here, its ground meshes in the gap included
		local e = map:FindFirstChild("CaveEntrances")
		e = e and e:FindFirstChild(s.old)
		if e then away(e, box, slots) else print("[fit] " .. id .. ": the old entrance " .. s.old .. " is not there") end
	end
	local entrance = map:FindFirstChild("CaveEntrances") and map.CaveEntrances:FindFirstChild(id)
	for _, n in ipairs({ "WayIn", "WayBack" }) do -- a standing entrance stays; only its jump into the old cave goes, one walks on now
		local jump = entrance and entrance:FindFirstChild(n)
		if jump then away(jump, box, slots) end
	end
	if door(id, box, slots) and DOORS[id] then print("[fit] " .. id .. ": the passage of the map is open into the mine") end
	new.Parent = ground
	-- the mine's turf takes the colour and the make of the ground it replaces, so the same grass grows on it
	local models = ServerStorage:FindFirstChild("MineModels")
	local model = models and models:FindFirstChild(id)
	if model and like then
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:match("^Turf") then
				p.Color, p.Material, p.MaterialVariant = Color3.new(sum.X / all, sum.Y / all, sum.Z / all), like.Material, like.MaterialVariant
				for k, v in pairs(like:GetAttributes()) do p:SetAttribute(k, v) end
				for _, t in ipairs(CollectionService:GetTags(like)) do CollectionService:AddTag(p, t) end
			end
		end
	end
	-- what else stands in the opening: nothing of it is touched, it is only named
	local others, seen = {}, 0
	for _, p in ipairs(workspace:GetPartBoundsInBox(o * CFrame.new((x0 + x1) / 2, 20, (z0 + z1) / 2), Vector3.new(x1 - x0, 120, z1 - z0))) do
		if not p:IsDescendantOf(ground) and p.Transparency < 1 then
			local k = p.Parent and p.Parent:GetFullName() or p.Name
			if not others[k] then others[k] = 0 end
			others[k] += 1
			seen += 1
		end
	end
	print(("[fit] %s: %d plates put away, %d laid, %d other things in the opening"):format(id, out, made, seen))
	for k, n in pairs(others) do print(("[fit]    %d in %s"):format(n, k)) end
end
