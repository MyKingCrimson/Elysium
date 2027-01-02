-- Elysium: puts the large ship parts and the small works into ReplicatedStorage.ShipMeshes.<hull>Fits of the PLAYTEST file. Edit mode, command bar.
-- After the two great ships are in and the 24 files were imported. MODE "check" changes nothing and says what is missing; "build" does it; "undo" takes the pieces out again.
-- Built by roblox/ships/fits/package.py. It never touches a piece that it did not bring.
local MODE = "check"

local Storage, Backup = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local meshes = Storage:FindFirstChild("ShipMeshes")
assert(meshes, "no ReplicatedStorage.ShipMeshes: this is not the playtest file")
local MARK = "ShipParts"
-- { file, piece, middle in ship space, size, whose picture it wears }
local PIECES: { { any } } = {
	--PIECES--
}
local function home(file: string): string -- JaegerWorks and JaegerParts both go into JaegerFits
	return (file:gsub("Works$", "Fits"):gsub("Parts$", "Fits"))
end

if MODE == "undo" then
	local gone = 0
	for _, m in meshes:GetChildren() do
		for _, p in m:GetChildren() do
			if p:GetAttribute(MARK) then
				p:Destroy()
				gone += 1
			end
		end
	end
	print(("[ShipParts] undone: %d pieces out"):format(gone))
	return
end

local wrong: { string }, bring: { [string]: Instance }, need: { [string]: { [string]: boolean } }, order: { string } = {}, {}, {}, {}
local function note(text: string, ...)
	table.insert(wrong, text:format(...))
end
for _, p in PIECES do
	if not need[p[1]] then
		need[p[1]] = {}
		table.insert(order, p[1])
	end
	need[p[1]][p[2]] = true
end

-- 1. the imported files, wherever the importer put them
for _, place in { workspace, Backup, Storage } do
	for _, m in place:GetDescendants() do
		local known = need[m.Name] and (m:IsA("Model") or m:IsA("Folder")) and not m:IsDescendantOf(meshes) and m:FindFirstChildWhichIsA("MeshPart", true)
		if known and not (bring[m.Name] and m:IsDescendantOf(bring[m.Name])) then
			if bring[m.Name] then
				note("%s was imported twice: delete one", m.Name)
			end
			bring[m.Name] = m
		end
	end
end
for _, name in order do
	if not bring[name] then
		note("%s.glb is not imported", name)
	end
	if not meshes:FindFirstChild(home(name)) then
		note("no %s in ShipMeshes: the two great ships go in first", home(name))
	end
end

-- 2. every piece there once, in its right size, turned the way the importer turns them all, and not in the game yet
local found: { [string]: { [string]: MeshPart } }, facing: { [string]: CFrame } = {}, {}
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
local function picture(from: { string }): any
	local m = meshes:FindFirstChild(from[1])
	local p = m and m:FindFirstChild(from[2])
	return p and (p.TextureID ~= "" or p:FindFirstChildWhichIsA("SurfaceAppearance")) and p or nil
end
for _, p in PIECES do
	local part, at = found[p[1]] and found[p[1]][p[2]], meshes:FindFirstChild(home(p[1]))
	if found[p[1]] and not part then
		note("%s lacks %s", p[1], p[2])
	elseif part then
		local off = part.Size - Vector3.new(p[4][1], p[4][2], p[4][3])
		if math.max(math.abs(off.X), math.abs(off.Y), math.abs(off.Z)) > 0.1 then
			note("%s.%s measures %s instead of %s: import in studs, scale 1", p[1], p[2], tostring(part.Size), table.concat(p[4], ", "))
		end
	end
	if at and at:FindFirstChild(p[2]) then
		note("%s.%s is in the game already: run undo first", at.Name, p[2])
	end
	if not picture(p[5]) then
		note("no picture for %s.%s at %s.%s", p[1], p[2], p[5][1], p[5][2])
	end
end
if #wrong > 0 then
	for i = 1, math.min(#wrong, 25) do
		warn("[ShipParts] " .. wrong[i])
	end
	error(("[ShipParts] %d things are not right, nothing was changed"):format(#wrong), 0)
end
print(("[ShipParts] all %d pieces there, sizes right, pictures found"):format(#PIECES))
if MODE ~= "build" then
	return
end

-- 3. into the game
for _, p in PIECES do
	local part, from = found[p[1]][p[2]]:Clone(), picture(p[5])
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Size = Vector3.new(p[4][1], p[4][2], p[4][3])
	part.CFrame = CFrame.new(p[3][1], p[3][2], p[3][3]) * facing[p[1]]
	part.TextureID = from.TextureID
	local skin = from:FindFirstChildWhichIsA("SurfaceAppearance")
	if skin and not part:FindFirstChildWhichIsA("SurfaceAppearance") then
		skin:Clone().Parent = part
	end
	part:SetAttribute(MARK, true)
	part.Parent = meshes[home(p[1])]
end
for _, m in bring do
	m:Destroy() -- the importer's copy
end
print("[ShipParts] done: parts and small works of all twelve ships are in ShipMeshes")
