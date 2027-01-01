"""python3 build_living.py NEW/Leviathans.json Lotan   -> roblox/install/install_leviathan_living_<who>.lua: swaps one leviathan's pieces for those with the finer skeleton. Colours of what shines come from the old list; lights that are never shown are left out (and need no upload)."""
import json,pathlib,sys
H=pathlib.Path(__file__).resolve().parent; W=sys.argv[2]; new=json.load(open(sys.argv[1]))[W.lower()]['pieces']; old={p['mesh']:p for p in next(v for k,v in json.load(open(H/'Leviathans.json')).items() if k.lower()==W.lower())['pieces']}
rows=''; files=[]
for p in new:
    c=old[p['mesh']].get('colour')
    if p['detail']=='Glow' and not c: continue
    files.append(p['mesh']); rows+='\t{ "%s", "%s", "%s", { %s }, %d%s },\n'%(p['mesh'],p['piece'],p['detail'],', '.join('%g'%x for x in p['size']),p['bones'],', { %s }'%', '.join('%g'%x for x in c) if c else '')
out='''-- Elysium: %(W)s's pieces with the finer skeleton (built by roblox/leviathans/model/lowpoly/build_living.py).
-- Run in Edit mode, playtest file, AFTER install_leviathans.lua, install_leviathan_moves.lua and the import of the %(n)d Lev_%(W)s_*.fbx. All or nothing: if one piece is missing or wrong, nothing changes.
local ROWS = { -- file, piece, detail, size in studs, bones, colour of what shines
%(rows)s}
local RS = game:GetService("ReplicatedStorage")
local home = RS:FindFirstChild("Leviathans")
assert(home and home:FindFirstChild("LeviathanLiving") and home:FindFirstChild("LeviathanRig%(W)s") and home:FindFirstChild("LeviathanBoxesLive"), "install_leviathans.lua and install_leviathan_moves.lua first")
local store = RS:FindFirstChild("LeviathanMeshes")
assert(store, "LeviathanMeshes is not in this place")
local found, twice = {}, {}
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and string.sub(d.Name, 1, %(k)d) == "Lev_%(W)s_" then
		local name = string.gsub(d.Name, "%%.%%d+$", "")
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
			table.insert(wrong, ("%%s has %%d bones, not %%d%%s"):format(r[1], bones, r[5], root and "" or ", and no Root"))
		elseif off > 0.05 then
			table.insert(wrong, ("%%s is %%.0f x %%.0f x %%.0f studs, not %%.0f x %%.0f x %%.0f"):format(r[1], is[1], is[2], is[3], want[1], want[2], want[3]))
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
folder.Name = "%(W)s"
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
local old = store:FindFirstChild("%(W)s")
if old then
	old.Parent = nil
end
folder.Parent = store
print("[LeviathanLiving] %(W)s lives: " .. #folder:GetChildren() .. " pieces")
'''%dict(W=W,rows=rows,n=len(files),k=5+len(W))
p=H.parents[2]/'install'/f'install_leviathan_living_{W.lower()}.lua'; p.write_text(out); print(p,len(out),len(files)); print('\n'.join(files))
