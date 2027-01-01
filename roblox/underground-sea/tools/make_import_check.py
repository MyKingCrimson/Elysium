"""makes install/0_import_check.lua: measures the three imported files against the tables of scripts 14 and 18, then lays them in ServerStorage (or, with _G.BelowFetch = true, back into Workspace for those scripts)"""
import os; I=os.path.dirname(os.path.abspath(__file__))+'/../install/'
a=open(I+'14_library_winch.lua').read(); b=open(I+'18_living_roof.lua').read()
cut=lambda s,x,e:s[s.index(x):s.index(e,s.index(x))+len(e)]
T=cut(a,'local FILES = {','\n}\n')+cut(a,'local SURFACES = {','\n}\n')+cut(b,'local SHAPES','\n}\n')
open(I+'0_import_check.lua','w').write('''-- Import turn: after Below_Vault1.fbx, Below_Winch1.glb and Below_SurfacesE1.glb were imported into Workspace. Edit mode, makes no asset.
-- Measures every shape; only if all is right it moves them to ServerStorage.UndergroundSeaImports. _G.BelowFetch = true: brings them back to Workspace, for scripts 14 and 18 (they look only there).
local ServerStorage = game:GetService("ServerStorage")
'''+T+'''local fetch = _G.BelowFetch == true
_G.BelowFetch = nil
local box = ServerStorage:FindFirstChild("UndergroundSeaImports")
if fetch then
	local n = 0
	if box then
		for _, m in box:GetChildren() do m.Parent = workspace n += 1 end
		box.Parent = nil
	end
	return n .. " things back in Workspace"
end
local out, wrong, seen = {}, {}, {}
local function sorted(v) local t = { v.X, v.Y, v.Z } table.sort(t) return t end
local want = {} -- only the names these three files hold: the islands' own pieces have names of the same kind
for _, f in { "Below_Vault1", "Below_Winch1" } do for _, k in { "MarkO__", "MarkX__", "MarkY__" } do want[k .. f] = true end end
for _, m in SHAPES do want[m[1]] = true end
for _, list in FILES do for _, m in list do want[m[1] .. "__" .. m[2]] = true end end
for _, n in SURFACES do want["Surf__" .. n] = true end
local home = workspace:FindFirstChild("Below")
for _, d in workspace:GetDescendants() do
	local name = string.gsub(d.Name, "%.%d%d%d$", "")
	if want[name] and d:IsA("MeshPart") and not (home and d:IsDescendantOf(home)) then
		if seen[name] then table.insert(wrong, "twice: " .. name) end
		seen[name] = d
	end
end
local used = {}
local function file(name, list, tol, read)
	local o, x, y = seen["MarkO__" .. name], seen["MarkX__" .. name], seen["MarkY__" .. name]
	if not (o and x and y) then table.insert(wrong, name .. ": its marks are missing") return end
	for _, p in { o, x, y } do table.insert(used, p) end
	local s = (x.Position - o.Position).Magnitude / 40
	local ex, ez = (x.Position - o.Position).Unit, -(y.Position - o.Position).Unit
	local T = CFrame.fromMatrix(o.Position, ex, ez:Cross(ex), ez)
	local good = 0
	for _, m in list do
		local n, part, c, size = read(m)
		local p = seen[n]
		if not p then
			table.insert(wrong, "missing: " .. n)
		else
			table.insert(used, p)
			local rel = T:ToObjectSpace(p.CFrame)
			local a, b = sorted(p.Size / s / part), sorted(size)
			local off = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3]))
			local far = (rel.Position / s / part - c).Magnitude
			local most = tol(math.max(size.X, size.Y, size.Z))
			if off > most or far > most then table.insert(wrong, ("%s: size off %.2f, place off %.2f"):format(n, off, far)) else good += 1 end
		end
	end
	table.insert(out, ("%s: %d of %d right, came in %.4f times its size"):format(name, good, #list, s))
end
file("Below_Vault1", SHAPES, function(m) return m * 0.01 end, function(m) return m[1], m[2], Vector3.new(m[3], m[4], m[5]), Vector3.new(m[6], m[7], m[8]) end)
for name, list in FILES do
	file(name, list, function(m) return 0.06 + 0.004 * m end, function(m) return m[1] .. "__" .. m[2], 1, Vector3.new(m[3], m[4], m[5]), Vector3.new(m[6], m[7], m[8]) end)
end
for _, n in SURFACES do
	local p = seen["Surf__" .. n]
	local a = p and p:FindFirstChildOfClass("SurfaceAppearance")
	if not p then table.insert(wrong, "missing plate: " .. n)
	else
		table.insert(used, p)
		if not a and p.TextureID == "" then table.insert(wrong, "plate without a picture: " .. n) end
		table.insert(out, ("plate %s: colour %s, normal %s"):format(n, tostring(a and a.ColorMap ~= "" or p.TextureID ~= ""), tostring(a ~= nil and a.NormalMap ~= "")))
	end
end
local own = {} -- nothing else may hang in the imported things
for _, p in used do own[p] = true end
for _, p in used do
	local top = p
	while top.Parent and top.Parent ~= workspace do top = top.Parent end
	for _, d in top:GetDescendants() do
		if d:IsA("BasePart") and not own[d] then own[d] = true table.insert(wrong, "a stranger in " .. top.Name .. ": " .. d.Name) end
	end
end
if #wrong == 0 then
	box = box or Instance.new("Folder")
	box.Name, box.Parent = "UndergroundSeaImports", ServerStorage
	local tops, n = {}, 0
	for _, p in used do
		local top = p
		while top.Parent and top.Parent ~= workspace do top = top.Parent end
		tops[top] = true
	end
	for top in tops do
		for _, d in top:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
		if top:IsA("BasePart") then top.Anchored = true end
		top.Parent = box
		n += 1
	end
	table.insert(out, ("all right, %d shapes in %d things laid in ServerStorage.UndergroundSeaImports"):format(#used, n))
else
	table.insert(out, ("NOT MOVED, %d wrong:"):format(#wrong))
	for i, w in wrong do if i <= 25 then table.insert(out, w) end end
end
return table.concat(out, "\\n")
''')
