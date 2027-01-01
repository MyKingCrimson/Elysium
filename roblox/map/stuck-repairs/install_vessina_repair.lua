-- Vessina: what you see is what carries you. Edit mode, PLAYTEST FILE ONLY. No uploads, nothing is deleted.
-- Takes away the unseen landings of ElysiumMap.StuckMends that the new ground replaces (they wait in ServerStorage.VessinaLandingsAway, undo brings them back); FallRescue and StuckPlaces are not touched.
-- Needs ServerStorage.VessinaRepairData1..n (ModuleScripts). MODE "check" only counts, "build" repairs, "undo" puts every changed part back and removes the new ones.
local MODE = MODE or "check"
assert(string.find(string.lower(game.Name), "playtest"), "not the playtest file, nothing done")
local SS, MS = game:GetService("ServerStorage"), game:GetService("MaterialService")
local map = workspace.ElysiumMap
local TAG = "VR_Old"
local roots = { "VessinaHarbour", "WineRiverNew", "Vineyards", "Ground", "CityShells" }
local mends = map:FindFirstChild("StuckMends")
if MODE == "undo" then
	local back, floors = 0, 0
	local away = SS:FindFirstChild("VessinaLandingsAway")
	if away then
		assert(mends, "ElysiumMap.StuckMends is gone, nothing undone")
		for _, p in away:GetChildren() do
			p.Parent = mends
			floors += 1
		end
		away:Destroy()
	end
	for _, r in roots do
		for _, p in map[r]:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute(TAG) ~= nil then
				p.CanCollide = p:GetAttribute(TAG)
				p.CanQuery = p:GetAttribute("VR_Query")
				if p:GetAttribute("VR_Size") then
					p.Size, p.CFrame = p:GetAttribute("VR_Size"), p:GetAttribute("VR_CFrame")
				end
				for _, a in { TAG, "VR_Query", "VR_Size", "VR_CFrame" } do
					p:SetAttribute(a, nil)
				end
				back += 1
			end
		end
	end
	for _, r in { "VessinaHarbour", "Ground" } do
		if map[r]:FindFirstChild("VessinaRepair") then
			map[r].VessinaRepair:Destroy()
		end
	end
	return back .. " parts are as they were, the new ones are gone, " .. floors .. " landings are back"
end
for _, r in { "VessinaHarbour", "Ground" } do
	assert(not map[r]:FindFirstChild("VessinaRepair"), "the repair stands already, undo it first")
end
assert(not SS:FindFirstChild("VessinaLandingsAway"), "landings of an earlier run are still put away, undo first")
local ops, looks, adds, lands = {}, {}, {}, {}
for i = 1, 99 do
	local m = SS:FindFirstChild("VessinaRepairData" .. i)
	if not m then
		break
	end
	for line in require(m):gmatch("[^\n]+") do
		local f = line:split("|")
		table.insert(f[1] == "O" and ops or f[1] == "L" and looks or f[1] == "M" and lands or adds, f)
	end
end
assert(#ops > 0 and #adds > 0, "data is missing")
local function nums(s)
	local o = s:split(",")
	for i, v in o do
		o[i] = assert(tonumber(v), s)
	end
	return o
end
local function v3(s)
	return Vector3.new(table.unpack(nums(s)))
end
local function cf(p, q)
	local a, b = nums(p), nums(q)
	return CFrame.new(a[1], a[2], a[3], b[1], b[2], b[3], b[4])
end
-- find the parts: by group, name, place and size
local cell = {}
local function id(r, n, x, z)
	return r .. "|" .. n .. "|" .. x .. "|" .. z
end
for _, r in roots do
	for _, p in map[r]:GetDescendants() do
		if p:IsA("BasePart") then
			local k = id(r, p.Name, math.floor(p.CFrame.Position.X), math.floor(p.CFrame.Position.Z))
			cell[k] = cell[k] or {}
			table.insert(cell[k], p)
		end
	end
end
local taken = {}
local function find(r, n, p, s, free)
	p, s = v3(p), v3(s)
	for a = -1, 1 do
		for b = -1, 1 do
			for _, q in cell[id(r, n, math.floor(p.X) + a, math.floor(p.Z) + b)] or {} do
				if not (free and taken[q]) and (q.CFrame.Position - p).Magnitude < 0.05 and (q.Size - s).Magnitude < 0.05 then
					if free then
						taken[q] = true
					end
					return q
				end
			end
		end
	end
	return nil
end
local missing, parts, likes = {}, {}, {}
for i, f in ops do
	parts[i] = find(f[2], f[3], f[4], f[5], true)
	if not parts[i] then
		table.insert(missing, f[2] .. " " .. f[3] .. " " .. f[4])
	end
end
for i, f in looks do
	likes[i] = find(f[2], f[3], f[4], f[5])
	if not likes[i] then
		table.insert(missing, "look " .. f[4])
	end
end
local gone, left = {}, 0 -- landings our ground replaces
if mends then
	local at = {}
	for _, p in mends:GetChildren() do
		if p:IsA("BasePart") then
			left += 1
			local k = id("M", "", math.floor(p.CFrame.Position.X), math.floor(p.CFrame.Position.Z))
			at[k] = at[k] or {}
			table.insert(at[k], p)
		end
	end
	local used = {}
	for _, f in lands do
		local p, s, hit = v3(f[2]), v3(f[3]), nil
		for a = -1, 1 do
			for b = -1, 1 do
				for _, q in at[id("M", "", math.floor(p.X) + a, math.floor(p.Z) + b)] or {} do
					if not hit and not used[q] and (q.CFrame.Position - p).Magnitude < 0.05 and (q.Size - s).Magnitude < 0.05 then
						hit = q
					end
				end
			end
		end
		if hit then
			used[hit] = true
			table.insert(gone, hit)
		else
			table.insert(missing, "landing " .. f[2])
		end
	end
	left -= #gone
end
local head = #ops .. " parts to change, " .. #adds .. " new, " .. #gone .. " landings to put away, " .. left .. " landings stay, " .. #missing .. " not found"
if #missing > 0 then
	return head .. ": " .. table.concat(missing, "; ", 1, math.min(8, #missing)) .. " -> nothing done"
end
if MODE ~= "build" then
	return head
end
for i, f in ops do
	local p = parts[i]
	p:SetAttribute(TAG, p.CanCollide)
	p:SetAttribute("VR_Query", p.CanQuery)
	p.CanCollide = f[6] == "1"
	if f[6] == "1" then
		p.CanQuery = true
	elseif p.Transparency > 0.9 then
		p.CanQuery = false -- a camera or climbing ray must not stop at a block that is no longer there
	end
	if f[7] then
		p:SetAttribute("VR_Size", p.Size)
		p:SetAttribute("VR_CFrame", p.CFrame)
		p.Size, p.CFrame = v3(f[9]), cf(f[7], f[8])
	end
end
local pale
for _, v in MS:GetDescendants() do
	if v:IsA("MaterialVariant") and v.Name == "ElyStonePale" then
		pale = v
	end
end
local home, folder = {}, {}
for _, r in { "VessinaHarbour", "Ground" } do
	home[r] = Instance.new("Folder")
	home[r].Name = "VessinaRepair"
end
local seen = { land = true, earth = true, step = true }
for _, f in adds do
	local kind, like = f[2], likes[tonumber(f[4])]
	local p
	if kind == "land" and like and like:IsA("WedgePart") then
		p = like:Clone()
		for _, c in p:GetChildren() do
			c:Destroy()
		end
	else
		p = Instance.new(f[3] == "W" and "WedgePart" or "Part")
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if like then
			p.Material, p.MaterialVariant, p.Color = like.Material, like.MaterialVariant, like.Color
		end
	end
	p.Name = kind == "land" and p.Name or "Vessina_" .. kind
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, true
	p.CastShadow = false
	p.Size, p.CFrame = v3(f[7]), cf(f[5], f[6])
	if kind == "step" then
		p.Color = Color3.fromRGB(154, 139, 125)
		if pale then
			p.Material, p.MaterialVariant = pale.BaseMaterial, pale.Name
		end
	elseif not seen[kind] then
		p.Transparency = 1
	end
	if not folder[kind] then
		local w = Instance.new("Folder")
		w.Name = kind
		w.Parent = (kind == "land" or kind == "earth") and home.Ground or home.VessinaHarbour
		folder[kind] = w
	end
	p.Parent = folder[kind]
end
for r, h in home do
	h.Parent = map[r]
end
if #gone > 0 then
	local away = Instance.new("Folder")
	away.Name = "VessinaLandingsAway"
	for _, p in gone do
		p.Parent = away
	end
	away.Parent = SS
end
return head .. ": built" .. (pale and "" or " (pale stone variant not found, steps are plain)")
