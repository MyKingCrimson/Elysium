"""python3 build_bodies.py   Leviathans.json (from fbx.py) -> roblox/install/install_leviathan_bodies.lua"""
import json,pathlib
H=pathlib.Path(__file__).resolve().parent; D=json.load(open(H/'Leviathans.json')); rows=''
for w,v in D.items():
    for p in v['pieces']: rows+='\t{ "%s", "%s", "%s", "%s", { %s }, %d%s },\n'%(p['mesh'],w.title(),p['piece'],p['detail'],', '.join('%g'%x for x in p['size']),p['bones'],', { %s }'%', '.join('%g'%c for c in p['colour']) if 'colour' in p else '')
out='''-- Elysium: files the imported leviathan meshes (built by roblox/leviathans/model/lowpoly/build_bodies.py).
-- Run in Edit mode after importing the Lev_*.fbx files. Takes them out of Workspace into ReplicatedStorage.LeviathanMeshes. A leviathan that is not whole is named and stays out. Safe to run again.
local ROWS = { -- file, leviathan, piece, detail, size in studs, bones, colour of what shines
'''+rows+'''}
local RS = game:GetService("ReplicatedStorage")
local found = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and string.sub(d.Name, 1, 4) == "Lev_" then
		found[string.gsub(d.Name, "%.%d+$", "")] = d
	end
end
local function sorted(a, b, c)
	local t = { a, b, c }
	table.sort(t)
	return t
end
local store = RS:FindFirstChild("LeviathanMeshes") or Instance.new("Folder")
store.Name, store.Parent = "LeviathanMeshes", RS
local wrong, whole = {}, {}
for _, r in ROWS do
	local mesh = found[r[1]]
	local kept = store:FindFirstChild(r[2]) and store[r[2]]:FindFirstChild(r[1])
	whole[r[2]] = whole[r[2]] == nil and true or whole[r[2]]
	if mesh then
		local root = false
		for _, d in mesh:GetDescendants() do
			root = root or (d:IsA("Bone") and d.Name == "Root")
		end
		local is, want, off = sorted(mesh.Size.X, mesh.Size.Y, mesh.Size.Z), sorted(r[5][1], r[5][2], r[5][3]), 0
		for i = 1, 3 do
			off = math.max(off, math.abs(is[i] - want[i]) / math.max(want[i], 20))
		end
		if not root then
			table.insert(wrong, r[1] .. " has no bone Root")
			whole[r[2]] = false
		elseif off > 0.05 then
			table.insert(wrong, ("%s is %.0f x %.0f x %.0f studs, not %.0f x %.0f x %.0f"):format(r[1], is[1], is[2], is[3], want[1], want[2], want[3]))
			whole[r[2]] = false
		end
	elseif not kept then
		table.insert(wrong, r[1] .. " is missing")
		whole[r[2]] = false
	end
end
local n = 0
for _, r in ROWS do
	local mesh = found[r[1]]
	if mesh and whole[r[2]] then
		local folder = store:FindFirstChild(r[2]) or Instance.new("Folder")
		folder.Name, folder.Parent = r[2], store
		local old = folder:FindFirstChild(r[1])
		if old then
			old.Parent = nil
		end
		local holder = mesh.Parent
		mesh.Name, mesh.Anchored, mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = r[1], true, false, false, false
		mesh:SetAttribute("Piece", r[3])
		mesh:SetAttribute("Detail", r[4])
		mesh:SetAttribute("Colour", r[7] and Color3.new(r[7][1], r[7][2], r[7][3]) or nil) -- a light without a colour is not shown
		mesh.Parent = folder
		if holder and holder ~= workspace and holder:IsA("Model") and not holder:FindFirstChildWhichIsA("BasePart", true) then
			holder.Parent = nil -- the empty shell the importer made round it
		end
		n += 1
	end
end
for _, d in store:GetDescendants() do
	if d:IsA("MeshPart") then
		(d :: any).DoubleSided = true -- fins, hangings and throats are single skins: seen from inside they would be holes
	end
end
for kind, ok in whole do
	print("[LeviathanBodies] " .. kind .. (ok and ": whole" or ": NOT whole, left in Workspace"))
end
for _, w in wrong do
	warn("[LeviathanBodies] " .. w)
end
print("[LeviathanBodies] filed " .. n .. " of " .. #ROWS)
'''
p=H.parents[2]/'install'/'install_leviathan_bodies.lua'; p.write_text(out); print(p,len(out))
