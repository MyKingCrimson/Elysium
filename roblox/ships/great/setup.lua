-- Elysium: sets up the Sovereign's bulwark and the Deepmaw in the PLAYTEST file, after their eight files were imported and after 1_install_ship_crews.lua.
-- Edit mode, command bar. MODE "check" changes nothing and says what is missing; "build" does it; "undo" takes both ships out again.
-- Built by roblox/ships/great/package.py. It adds two ships to ReplicatedStorage.ShipMeshes and never touches the ten that are there.
local MODE = "check"

local Storage, Backup = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local meshes = Storage:FindFirstChild("ShipMeshes")
assert(meshes, "no ReplicatedStorage.ShipMeshes: this is not the playtest file")
-- { model, piece, middle in ship space, size, turn (rows) or false, whose picture it wears, sail opens from and to, falls with the mast }
local PIECES: { { any } } = {
	--PIECES--
}
local MODELS = { "Bulwark", "BulwarkFits", "BulwarkFar", "BulwarkWreck", "Deepmaw", "DeepmawFits", "DeepmawFar", "DeepmawWreck" }
-- Unseen ground as the other ten have it. floors: x0, x1, z0, z1, top. ramps: middle x, width, foot z, foot y, head z, head y (where the drawn stairs are). sides: x0, x1, y0, y1, z0, z1.
local WALK = {
	Bulwark = {
		floors = {
			{ -41.6, 41.6, -102.3, 59, 31.5 }, { -34, 34, -136, -102.3, 47 }, { -39.6, 39.6, 59, 141, 50.2 }, { 27.2, 41.2, -93, 58, 44 }, { -41.2, -27.2, -93, 58, 44 },
			{ -23.2, 23.2, 45.1, 74.4, 87.9 }, { 23.2, 33.6, 53, 59, 87.9 }, { -33.6, -23.2, 53, 59, 87.9 }, -- the captain's gallery, and the landing at the head of each stair to it
		},
		ramps = { { 20.8, 10.8, 34.1, 31.5, 58.9, 50.2 }, { 20.2, 9.3, -80.6, 31.5, -102.3, 47 }, { 29.7, 7.7, 96.1, 50.2, 58.9, 87.9 } },
		sides = {
			{ 41.6, 42.4, -20.7, 57, -102.3, 59 }, { 34, 34.8, -20.7, 59, -136, -102.3 }, { 39.6, 40.4, -20.7, 62, 59, 141 }, { 34, 42, -20.7, 57, -102.7, -101.9 }, { 39.6, 42, -20.7, 57, 58.6, 59.4 },
			{ 23.2, 23.6, 87.9, 91, 45.1, 53 },
		},
		across = {
			{ -34, 34, -20.7, 59, -136.8, -136 }, { -39.6, 39.6, -20.7, 62, 141, 141.8 }, { -34, 34, 31.5, 46.2, -103.1, -102.3 }, { -39.6, 39.6, 31.5, 49.4, 59, 59.8 },
			{ -23.2, 23.2, 87.9, 91, 44.7, 45.1 }, { -25.6, 25.6, 50.2, 95, 74.4, 131 }, -- the keep is a wall, not a picture of one
		},
	},
	Deepmaw = {
		floors = { { -28.2, 28.2, -78, 52, 19.9 }, { -17, 17, -130, -78, 32.8 }, { -24, 24, 52, 135, 36.8 } },
		ramps = { { 16.9, 6.5, 36.4, 19.9, 52, 36.8 }, { 14.3, 6.5, -65, 19.9, -78, 32.8 } },
		sides = { { 28.2, 29, -15.9, 32, -78, 52 }, { 17, 17.8, -15.9, 45, -130, -78 }, { 24, 24.8, -15.9, 49, 52, 135 }, { 17, 28.6, -15.9, 32, -78.4, -77.6 }, { 24, 28.6, -15.9, 32, 51.6, 52.4 } },
		across = { { -17, 17, -15.9, 45, -130.8, -130 }, { -24, 24, -15.9, 49, 135, 135.8 }, { -17, 17, 19.9, 32, -78.8, -78 }, { -24, 24, 19.9, 36, 52, 52.8 } },
	},
}
-- Both ships go on sale and into F2 once they are whole.
local SALE = {
	{ "ShipConfig", '"Ironside", "Jaeger" }', '"Ironside", "Jaeger", "Bulwark", "Deepmaw" }' },
	{ "CompanyData", 'hulls = { "Skiff", "Coaster", "BellTender", "StormCutter" }', 'hulls = { "Skiff", "Coaster", "BellTender", "StormCutter", "Bulwark" }' },
	{ "CompanyData", 'hulls = { "Skiff", "Coaster", "BellTender", "Jaeger" }', 'hulls = { "Skiff", "Coaster", "BellTender", "Jaeger", "Deepmaw" }' },
}

local function once(s: string, what: string): boolean
	local at = string.find(s, what, 1, true)
	return at ~= nil and not string.find(s, what, at + 1, true)
end

local function sell(from: number, to: number): { { any } } -- what the scripts will read, every line found before anything is written
	local made, order = {}, {}
	for _, s in SALE do
		local m = Storage.Ships:FindFirstChild(s[1])
		assert(m, "missing script Ships." .. s[1])
		local src = made[m] or m.Source
		if not string.find(src, s[to], 1, true) then
			assert(once(src, s[from]), "the list of ships in " .. s[1] .. " has changed")
			local a, b = string.find(src, s[from], 1, true)
			src = string.sub(src, 1, a - 1) .. s[to] .. string.sub(src, b + 1)
		end
		if not made[m] then
			table.insert(order, m)
		end
		made[m] = src
	end
	local out = {}
	for _, m in order do
		table.insert(out, { m, made[m] })
	end
	return out
end

if MODE == "undo" then
	local scripts = sell(3, 2)
	for _, s in scripts do
		s[1].Source = s[2]
	end
	local gone = 0
	for _, name in MODELS do
		local m = meshes:FindFirstChild(name)
		if m and m:GetAttribute("GreatShips") then
			m:Destroy()
			gone += 1
		end
	end
	print(("[GreatShips] undone: %d models out, neither ship for sale"):format(gone))
	return
end

assert(string.find(Storage.Ships.ShipConfig.Source, "\tDeepmaw = {\n", 1, true), "run 1_install_ship_crews.lua first")
local scripts = sell(2, 3)
local wrong, bring = {}, {}
local function note(text: string, ...)
	table.insert(wrong, text:format(...))
end

-- 1. the imported models: whatever holds the pieces of one file, wherever the importer put it, but not what is in use already
local need: { [string]: { [string]: boolean } } = {}
for _, p in PIECES do
	need[p[1]] = need[p[1]] or {}
	need[p[1]][p[2]] = true
end
for _, name in MODELS do
	if meshes:FindFirstChild(name) then
		note("%s is in ShipMeshes already", name)
	end
	for _, place in { workspace, Backup, Storage } do
		for _, m in place:GetDescendants() do
			if m.Name == name and (m:IsA("Model") or m:IsA("Folder")) and not m:IsDescendantOf(meshes) and not (bring[name] and m:IsDescendantOf(bring[name])) and m:FindFirstChildWhichIsA("MeshPart", true) then
				if bring[name] then
					note("%s was imported twice: delete one", name)
				end
				bring[name] = m
			end
		end
	end
	if not bring[name] then
		note("%s.glb is not imported", name)
	end
end

-- 2. every piece there once, in its right size, and turned the way the importer turns them all
local found: { [string]: { [string]: MeshPart } }, facing = {}, {}
for name, m in bring do
	found[name] = {}
	for _, p in m:GetDescendants() do
		if p:IsA("MeshPart") then
			if not need[name][p.Name] then
				note("%s holds an unknown piece %s", name, p.Name)
			elseif found[name][p.Name] then
				note("%s holds %s twice", name, p.Name)
			end
			found[name][p.Name] = p
			local r = p.CFrame.Rotation
			facing[name] = facing[name] or r
			if (r.LookVector - facing[name].LookVector).Magnitude > 0.01 or (r.UpVector - Vector3.yAxis).Magnitude > 0.01 or math.abs(math.abs(r.LookVector.Z) - 1) > 0.01 then
				note("%s.%s lies turned: import again with the up and front axes untouched", name, p.Name)
			end
		end
	end
end
for _, p in PIECES do
	local part = found[p[1]] and found[p[1]][p[2]]
	if found[p[1]] and not part then
		note("%s lacks %s", p[1], p[2])
	elseif part then
		local want = Vector3.new(p[4][1], p[4][2], p[4][3])
		local off = part.Size - want
		if math.max(math.abs(off.X), math.abs(off.Y), math.abs(off.Z)) > 0.1 then
			note("%s.%s measures %s instead of %s: import in studs, scale 1", p[1], p[2], tostring(part.Size), tostring(want))
		end
	end
	local from = found[p[6][1]] and found[p[6][1]][p[6][2]] or meshes:FindFirstChild(p[6][1]) and meshes[p[6][1]]:FindFirstChild(p[6][2])
	if bring[p[1]] and not (from and (from.TextureID ~= "" or from:FindFirstChildWhichIsA("SurfaceAppearance"))) then
		note("no picture for %s.%s at %s.%s", p[1], p[2], p[6][1], p[6][2])
	end
end
if #wrong > 0 then
	for i = 1, math.min(#wrong, 25) do
		warn("[GreatShips] " .. wrong[i])
	end
	error(("[GreatShips] %d things are not right, nothing was changed"):format(#wrong), 0)
end
print(("[GreatShips] all %d pieces there, sizes right, pictures found"):format(#PIECES))
if MODE ~= "build" then
	return
end

-- 3. both ships
local THIN = { "Fin", "Furled", "Hide", "HullPaint", "FarHull", "Spines", "Mouth", "NearArm", "Sail", "WreckAft", "WreckFore" } -- the Deepmaw's hide, one sheet thick and seen from both sides
local made: { [string]: Model } = {}
local byHand = 0
for _, name in MODELS do
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("GreatShips", true)
	made[name] = m
end
for _, p in PIECES do
	local part, from = found[p[1]][p[2]]:Clone(), found[p[6][1]] and found[p[6][1]][p[6][2]] or meshes[p[6][1]][p[6][2]]
	local c, t = p[3], p[5] or { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Size = Vector3.new(p[4][1], p[4][2], p[4][3])
	part.CFrame = CFrame.new(c[1], c[2], c[3], t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9]) * facing[p[1]]
	part.TextureID = from.TextureID
	local skin = from:FindFirstChildWhichIsA("SurfaceAppearance")
	if skin and not part:FindFirstChildWhichIsA("SurfaceAppearance") then
		skin:Clone().Parent = part
	end
	local thin = string.find(p[2], "^Sail") ~= nil
	for _, w in string.find(p[1], "^Deepmaw") and THIN or {} do
		thin = thin or string.find(p[2], w, 1, true) ~= nil
	end
	if thin and not pcall(function()
		part.DoubleSided = true
	end) then
		byHand += 1
	end
	if p[7] then
		part:SetAttribute("OpensFrom", p[7][1])
		part:SetAttribute("OpensTo", p[7][2])
	end
	if p[8] then
		part:SetAttribute("Falls", true)
	end
	part.Parent = made[p[1]]
end
for hull, w in WALK do
	local function put(class: string, name: string, size: Vector3, cf: CFrame, ground: boolean)
		local b = Instance.new(class)
		b.Name, b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = name, true, true, ground, false
		b.Transparency, b.CastShadow, b.Material = 1, false, Enum.Material.Wood
		b.Size, b.CFrame = size, cf
		b:SetAttribute("Walk", true)
		b.Parent = made[hull]
	end
	local function box(q: { number })
		put("Part", "WalkSide", Vector3.new(q[2] - q[1], q[4] - q[3], q[6] - q[5]), CFrame.new((q[1] + q[2]) / 2, (q[3] + q[4]) / 2, (q[5] + q[6]) / 2), false)
	end
	for _, f in w.floors do
		put("Part", "WalkFloor", Vector3.new(f[2] - f[1], 0.8, f[4] - f[3]), CFrame.new((f[1] + f[2]) / 2, f[5] - 0.4, (f[3] + f[4]) / 2), true)
	end
	for side = -1, 1, 2 do
		for _, r in w.ramps do -- a wedge is high at its +Z end
			put("WedgePart", "WalkRamp", Vector3.new(r[2], r[6] - r[4], math.abs(r[5] - r[3])), CFrame.new(side * r[1], (r[4] + r[6]) / 2, (r[3] + r[5]) / 2) * CFrame.Angles(0, r[5] > r[3] and 0 or math.pi, 0), true)
		end
		for _, q in w.sides do
			box(side > 0 and q or { -q[2], -q[1], q[3], q[4], q[5], q[6] })
		end
	end
	for _, q in w.across do
		box(q)
	end
end
for _, name in MODELS do
	made[name].Parent = meshes
	bring[name]:Destroy() -- the importer's copy
end
for _, s in scripts do
	s[1].Source = s[2]
end
print("[GreatShips] done: the Sovereign's bulwark and the Deepmaw are in ShipMeshes, for sale and in F2")
if byHand > 0 then
	warn(("[GreatShips] DoubleSided could not be set by script on %d sheets of hide: select them and tick it in Properties"):format(byHand))
end
