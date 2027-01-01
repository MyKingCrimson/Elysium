-- Elysium: Lotan's pieces with the finer skeleton (built by roblox/leviathans/model/lowpoly/build_living.py).
-- Run in Edit mode, playtest file, AFTER install_leviathans.lua, install_leviathan_moves.lua and the import of the 23 Lev_Lotan_*.fbx. All or nothing: if one piece is missing or wrong, nothing changes.
local ROWS = { -- file, piece, detail, size in studs, bones, colour of what shines
	{ "Lev_Lotan_Body1", "Body1", "Near", { 1273.16, 710.93, 1161.94 }, 41 },
	{ "Lev_Lotan_Body1Mid", "Body1", "Mid", { 1270.01, 711.39, 1161.14 }, 41 },
	{ "Lev_Lotan_Body1Far", "Body1", "Far", { 1286, 702.71, 1138.19 }, 41 },
	{ "Lev_Lotan_Body2", "Body2", "Near", { 1148.75, 622.03, 1125.6 }, 62 },
	{ "Lev_Lotan_Body2Mid", "Body2", "Mid", { 1146.21, 620.06, 1124.08 }, 62 },
	{ "Lev_Lotan_Body2Far", "Body2", "Far", { 1163.04, 620.44, 1124.17 }, 62 },
	{ "Lev_Lotan_Body3", "Body3", "Near", { 764.74, 458.69, 1407.33 }, 58 },
	{ "Lev_Lotan_Body3Mid", "Body3", "Mid", { 760.91, 458.82, 1405.74 }, 58 },
	{ "Lev_Lotan_Body3Far", "Body3", "Far", { 771, 447.36, 1426.96 }, 58 },
	{ "Lev_Lotan_Body4", "Body4", "Near", { 368.59, 425.1, 1447.98 }, 53 },
	{ "Lev_Lotan_Body4Mid", "Body4", "Mid", { 368.92, 425.15, 1447.97 }, 53 },
	{ "Lev_Lotan_Body4Far", "Body4", "Far", { 368.42, 417.38, 1441.1 }, 53 },
	{ "Lev_Lotan_Body5", "Body5", "Near", { 150.35, 274.03, 2010.23 }, 54 },
	{ "Lev_Lotan_Body5Mid", "Body5", "Mid", { 151.22, 273.74, 2010.23 }, 54 },
	{ "Lev_Lotan_Body5Far", "Body5", "Far", { 146.53, 263.55, 2010.45 }, 54 },
	{ "Lev_Lotan_Head", "Head", "Near", { 301.2, 380.73, 551.65 }, 13 },
	{ "Lev_Lotan_HeadMid", "Head", "Mid", { 301.38, 380.52, 552.4 }, 13 },
	{ "Lev_Lotan_HeadFar", "Head", "Far", { 302.24, 383.23, 551.84 }, 13 },
	{ "Lev_Lotan_Jaw", "Jaw", "Near", { 407.42, 688.2, 455.17 }, 22 },
	{ "Lev_Lotan_JawMid", "Jaw", "Mid", { 407.42, 688.62, 455.01 }, 22 },
	{ "Lev_Lotan_JawFar", "Jaw", "Far", { 409.04, 690.84, 464.46 }, 22 },
	{ "Lev_Lotan_Body5Glow", "Body5", "Glow", { 133.59, 38.15, 517.03 }, 46, { 0.58, 0.61, 0.74 } },
	{ "Lev_Lotan_HeadGlow", "Head", "Glow", { 144.3, 12.07, 8.77 }, 5, { 0.72, 0.66, 1 } },
}
local RS = game:GetService("ReplicatedStorage")
local home = RS:FindFirstChild("Leviathans")
assert(home and home:FindFirstChild("LeviathanLiving") and home:FindFirstChild("LeviathanRigLotan") and home:FindFirstChild("LeviathanBoxesLive"), "install_leviathans.lua and install_leviathan_moves.lua first")
local store = RS:FindFirstChild("LeviathanMeshes")
assert(store, "LeviathanMeshes is not in this place")
local found, twice = {}, {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and string.sub(d.Name, 1, 10) == "Lev_Lotan_" then
		local name = string.gsub(d.Name, "%.%d+$", "")
		twice[name] = found[name] ~= nil
		found[name] = d
	end
end
local function sorted(v)
	local t = { v[1], v[2], v[3] }
	table.sort(t)
	return t
end
local wrong = {}
for _, r in ROWS do
	local mesh = found[r[1]]
	if not mesh then
		table.insert(wrong, r[1] .. " is missing")
	elseif twice[r[1]] then
		table.insert(wrong, r[1] .. " is there twice")
	else
		local root, bones = false, 0
		for _, d in mesh:GetDescendants() do
			if d:IsA("Bone") then
				bones += 1
				root = root or d.Name == "Root"
			end
		end
		local is, want, off = sorted({ mesh.Size.X, mesh.Size.Y, mesh.Size.Z }), sorted(r[4]), 0
		for i = 1, 3 do
			off = math.max(off, math.abs(is[i] - want[i]) / math.max(want[i], 20))
		end
		if not root or bones < r[5] - 2 then -- the importer leaves out a joint that hardly holds anything (S22 and A07L3 of Body2Far: one point each at under one percent)
			table.insert(wrong, ("%s has %d bones, not %d%s"):format(r[1], bones, r[5], root and "" or ", and no Root"))
		elseif off > 0.05 then
			table.insert(wrong, ("%s is %.0f x %.0f x %.0f studs, not %.0f x %.0f x %.0f"):format(r[1], is[1], is[2], is[3], want[1], want[2], want[3]))
		end
	end
end
if #wrong > 0 then
	for _, w in wrong do
		warn("[LeviathanLiving] " .. w)
	end
	print("[LeviathanLiving] nothing changed")
	return
end
local folder = Instance.new("Folder")
folder.Name = "Lotan"
for _, r in ROWS do
	local mesh = found[r[1]]
	local holder = mesh.Parent
	mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery, mesh.DoubleSided = r[1], true, false, false, false, true
	mesh:SetAttribute("Piece", r[2])
	mesh:SetAttribute("Detail", r[3])
	mesh:SetAttribute("Colour", r[6] and Color3.new(r[6][1], r[6][2], r[6][3]) or nil)
	mesh.Parent = folder
	if holder and holder ~= workspace and holder:IsA("Model") and not holder:FindFirstChildWhichIsA("BasePart", true) then
		holder.Parent = nil -- the empty shell the importer made round it
	end
end
folder:SetAttribute("Living", true)
local old = store:FindFirstChild("Lotan")
if old then
	old.Parent = nil
end
folder.Parent = store
print("[LeviathanLiving] Lotan lives: " .. #folder:GetChildren() .. " pieces")
