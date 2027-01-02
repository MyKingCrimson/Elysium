-- Elysium playtest: the imported pieces of the Elven, Old War and Vine Woods go on one shelf, ReplicatedStorage.WoodPieces.<Elven|OldWar|Vine>, each with its picture. Builds nothing in the world.
-- Edit mode, Play stopped. MODE "check" looks and changes nothing. MODE "place" does it, one wood at a time: a wood is all or nothing. MODE "undo" parks the shelf in ServerStorage, "place" brings it back. Safe to run twice.
-- WOODS = { "Elven" } does only that one. PIC = { elven_atlas = "rbxassetid://...", ... } : the ids just uploaded, names as in IMPORT.md. Made by roblox/models/woods_import/make.py.
local MODE: string = MODE or "check"
local WOODS: { string } = WOODS or { "Elven", "OldWar", "Vine" }
local PIC: { [string]: string } = PIC or {}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local RS = game:GetService("ReplicatedStorage")
local WOOD = { ["elven-shapes-v1"] = "Elven", ["elven-shapes-far-v1"] = "Elven", ["war-1-arms-and-banners"] = "OldWar", ["war-2-ruins-and-wagons"] = "OldWar", ["war-3-plants"] = "OldWar", ["vine-1-fruit-and-plants"] = "Vine", ["vine-2-vines-and-houses"] = "Vine" }
-- uploaded in December with the trees (group 5); "stone" is read from the stones that stand in the world
local KNOWN = { leaves_silver = "rbxassetid://128929107039380", oak_bark3 = "rbxassetid://77600653297472", leaves_green = "rbxassetid://115140827429403", leaves_plane = "rbxassetid://136939686117554", leaves_green3 = "rbxassetid://115140827429403", leaves_plane3 = "rbxassetid://136939686117554" }
local CUT = { leaves_silver = true, leaves_green = true, leaves_plane = true, leaves_green3 = true, leaves_plane3 = true, leaf_wine = true, vine_monstera = true, war_cloth = true } -- pictures with holes in them
-- file, mesh, shape, level, picture, both sides, glows, size x y z, middle x y z
local ROWS = [[
@@ROWS@@
]]
local shelf = RS:FindFirstChild("WoodPieces")
local SS = game:GetService("ServerStorage")
if MODE == "undo" then -- parked, not thrown away: a second import would be a second upload
	if shelf then shelf.Parent = SS end
	return "undone: shelf parked in ServerStorage: " .. tostring(shelf ~= nil)
end
if not shelf and MODE == "place" then
	shelf = SS:FindFirstChild("WoodPieces")
	if shelf then shelf.Parent = RS end
end
local do_: { [string]: boolean } = {}
for _, w in WOODS do do_[w] = true end
for k, id in KNOWN do PIC[k] = PIC[k] or id end
if not PIC.stone then
	for _, d: any in workspace:GetDescendants() do
		if (d.Name == "Boulder" or d.Name == "BankStone") and d:IsA("MeshPart") then
			local s: any = d:FindFirstChildWhichIsA("SurfaceAppearance")
			if s and s.ColorMap ~= "" then PIC.stone = s.ColorMap break end
		end
	end
end
-- 1. look
type Row = { file: string, mesh: string, shape: string, level: string, pic: string, both: boolean, glow: boolean, size: Vector3, mid: Vector3 }
local rows: { [string]: { Row } }, faults: { [string]: { string } }, parts: { [any]: any } = {}, {}, {}
for w in do_ do rows[w], faults[w] = {}, {} end
for l in string.gmatch(ROWS, "[^\n]+") do
	local q = string.split(l, ",")
	local w = WOOD[q[1]]
	if not do_[w] then continue end
	local function num(i: number): number return tonumber(q[i]) :: number end
	table.insert(rows[w], { file = q[1], mesh = q[2], shape = q[3], level = q[4], pic = q[5], both = q[6] == "1", glow = q[7] == "1", size = Vector3.new(num(8), num(9), num(10)), mid = Vector3.new(num(11), num(12), num(13)) })
end
local turn: { [string]: number }, said = {}, {}
for w, list in rows do
	local bad = faults[w]
	local missing: { [string]: boolean } = {}
	local files: { [string]: { Row } } = {}
	for _, r in list do
		files[r.file] = files[r.file] or {}
		table.insert(files[r.file], r)
		if not PIC[r.pic] and not missing[r.pic] then missing[r.pic] = true table.insert(bad, "picture " .. r.pic .. " is missing") end
	end
	for name, rs in files do
		local file = workspace:FindFirstChild(name)
		if not file then table.insert(bad, name .. " is not in Workspace") continue end
		local by: { [string]: any } = {}
		for _, d in file:GetDescendants() do if d:IsA("MeshPart") then by[d.Name] = d end end
		-- the import may have shrunk or grown the whole file: one factor for all of it is fine, the sizes are set below
		local factor, wrong, lost = nil, 0, 0
		for _, r in rs do
			local p = by[r.mesh]
			if not p then lost += 1 if lost <= 3 then table.insert(bad, name .. ": no mesh " .. r.mesh) end continue end
			parts[r] = p
			local f = p.Size.Magnitude / r.size.Magnitude
			factor = factor or f
			if math.abs(f / factor - 1) > 0.02 or (p.Size / f - r.size).Magnitude > 0.06 + r.size.Magnitude * 0.01 then
				wrong += 1
				if wrong <= 3 then table.insert(bad, string.format("%s: %s has another shape than it should", name, r.mesh)) end
			end
		end
		if lost > 3 then table.insert(bad, string.format("%s: %d meshes missing", name, lost)) end
		if wrong > 3 then table.insert(bad, string.format("%s: %d meshes of another shape", name, wrong)) end
		if factor and wrong == 0 and lost == 0 then
			local a = rs[1]
			local straight, round = 0, 0
			for _, r in rs do
				local gap, want = (parts[r].Position - parts[a].Position) / factor, r.mid - a.mid
				straight = math.max(straight, (gap - want).Magnitude)
				round = math.max(round, (gap - Vector3.new(-want.X, want.Y, -want.Z)).Magnitude)
			end
			turn[name] = if straight <= round then 0 else math.pi
			if math.min(straight, round) > 0.25 then table.insert(bad, string.format("%s: meshes stand %.2f from their places; were they moved?", name, math.min(straight, round))) end
			table.insert(said, string.format("%s: %d meshes, %.4g times, %s", name, #rs, factor, if turn[name] == 0 then "straight" else "turned round"))
		end
	end
end
-- 2. place
for _, w in WOODS do
	local bad = faults[w]
	local have = shelf and shelf:FindFirstChild(w)
	if #bad > 0 then
		if have and #have:GetChildren() == #rows[w] then table.insert(said, w .. ": already on the shelf") else table.insert(said, w .. ": NOTHING CHANGED, " .. table.concat(bad, "; ")) end
		continue
	end
	if MODE ~= "place" then table.insert(said, w .. ": ready for MODE \"place\", " .. #rows[w] .. " meshes") continue end
	if not shelf then
		shelf = Instance.new("Folder")
		shelf.Name = "WoodPieces"
		shelf.Parent = RS
	end
	if have then have:Destroy() end
	local home = Instance.new("Folder")
	home.Name = w
	for _, r in rows[w] do
		local p = parts[r]
		for _, c in p:GetChildren() do c:Destroy() end
		local back = CFrame.Angles(0, -turn[r.file], 0) * p.CFrame.Rotation -- however the import turned the mesh, it stands as it was made
		p.Size = r.size
		p.CFrame = CFrame.new(r.mid) * back
		p.PivotOffset = p.CFrame:Inverse() -- so PivotTo(place) puts the shape's own foot on the place
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.DoubleSided, p.Color, p.Transparency = r.both, Color3.new(1, 1, 1), 0
		p.Material, p.MaterialVariant = Enum.Material.SmoothPlastic, ""
		p.CollisionFidelity, p.RenderFidelity = Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise
		if CUT[r.pic] then
			local s: any = Instance.new("SurfaceAppearance")
			s.Name, s.AlphaMode, s.ColorMap = "Look", Enum.AlphaMode.Transparency, PIC[r.pic]
			s.Parent = p
			p.TextureID = ""
		else
			p.TextureID = PIC[r.pic]
		end
		p:SetAttribute("Shape", r.shape)
		p:SetAttribute("Level", r.level)
		p:SetAttribute("Middle", r.mid)
		if r.glow then p:SetAttribute("Glow", true) end
		p.Parent = home
	end
	home.Parent = shelf
	local files: { [string]: boolean } = {}
	for _, r in rows[w] do files[r.file] = true end
	for name in files do
		local left = workspace:FindFirstChild(name)
		if left then left:Destroy() end
	end
	table.insert(said, string.format("%s: on the shelf, %d meshes", w, #rows[w]))
end
return table.concat(said, "\n")
