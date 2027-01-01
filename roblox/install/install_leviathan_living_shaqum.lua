-- Elysium: Shaqum's pieces with the finer skeleton (built by roblox/leviathans/model/lowpoly/build_living.py).
-- Run in Edit mode, playtest file, AFTER install_leviathans.lua, install_leviathan_moves.lua and the import of the 9 Lev_Shaqum_*.fbx. All or nothing: if one piece is missing or wrong, nothing changes.
local ROWS = { -- file, piece, detail, size in studs, bones, colour of what shines
	{ "Lev_Shaqum_Head", "Head", "Near", { 1037.14, 601.44, 888.99 }, 61 },
	{ "Lev_Shaqum_HeadMid", "Head", "Mid", { 1037.04, 602.44, 888.77 }, 61 },
	{ "Lev_Shaqum_HeadFar", "Head", "Far", { 1036.9, 603.64, 907.95 }, 61 },
	{ "Lev_Shaqum_Front", "Front", "Near", { 636.25, 235.14, 1516.81 }, 43 },
	{ "Lev_Shaqum_FrontMid", "Front", "Mid", { 636.25, 237, 1516.9 }, 43 },
	{ "Lev_Shaqum_FrontFar", "Front", "Far", { 636.25, 244, 1517.01 }, 43 },
	{ "Lev_Shaqum_Middle", "Middle", "Near", { 638.48, 225.77, 1842.41 }, 56 },
	{ "Lev_Shaqum_MiddleMid", "Middle", "Mid", { 638.48, 228.21, 1846.15 }, 56 },
	{ "Lev_Shaqum_MiddleFar", "Middle", "Far", { 638.48, 228.21, 1846.15 }, 56 },
}
local RS = game:GetService("ReplicatedStorage")
local home = RS:FindFirstChild("Leviathans")
assert(home and home:FindFirstChild("LeviathanLiving") and home:FindFirstChild("LeviathanRigShaqum") and home:FindFirstChild("LeviathanBoxesLive"), "install_leviathans.lua and install_leviathan_moves.lua first")
local store = RS:FindFirstChild("LeviathanMeshes")
assert(store, "LeviathanMeshes is not in this place")
local found, twice = {}, {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and string.sub(d.Name, 1, 11) == "Lev_Shaqum_" then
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
folder.Name = "Shaqum"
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
local old = store:FindFirstChild("Shaqum")
if old then
	old.Parent = nil
end
folder.Parent = store
print("[LeviathanLiving] Shaqum lives: " .. #folder:GetChildren() .. " pieces")
