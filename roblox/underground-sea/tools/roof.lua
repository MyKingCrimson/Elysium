-- 18_living_roof.lua: the roof of hanging rock that is lit by what lives on it, and moves (tools/roof.py builds this). Edit mode; safe to run again.
-- First import Below_Vault1.fbx (one file, 119 shapes, no pictures; as separate parts, anywhere in Workspace). This script checks every shape and files it.
-- It may run before or after 14 to 16 and the sea's installer: Below, BelowServer and BelowClient are changed only at their marked lines.
-- Undo: _G.BelowUndo = true, then run again.
--@BASE
local Starter = game:GetService("StarterPlayer").StarterPlayerScripts
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local NEW = {
	BelowVault = [==[@VAULT]==],
	BelowVaultData = [==[@DATA]==],
	BelowCliffGlow = [==[@CLIFF]==],
}
local ROOF = [==[@ROOFLUA]==]
local BLOCK = [==[@BLOCK]==]
local CLIENT = { -- old text, new text
	{ [==[@OLD1]==], [==[@NEW1]==] },
	{ [==[@OLD2]==], [==[@NEW2]==] },
}
local CALLS = { [==[@OLD3]==], [==[@NEW3]==] } -- the row of the F2 menu
local SERVER = { [==[@OLD4]==], [==[@NEW4]==] }
local SHAPES = { -- name, how much of its true size the file holds, where its middle lies, its true size
@SHAPES}
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local data = assert(RS:FindFirstChild("Below"), "no Below")
local roof = assert(RS:FindFirstChild("BelowRoof"), "no BelowRoof")
local client = assert(Starter:FindFirstChild("BelowClient"), "no BelowClient")
local server = assert(game:GetService("ServerScriptService"):FindFirstChild("BelowServer", true), "no BelowServer")
local function trim(s) return (string.gsub(string.gsub(s, "^\n", ""), "\n$", "")) end
local function swap(src, old, new, what)
	old, new = trim(old), trim(new)
	local is, was = string.find(src, new, 1, true), string.find(src, old, 1, true)
	if is and (not was or #new > #old) then return src end -- done already (the longer text may hold the shorter one)
	local a = assert(string.find(src, old, 1, true), "line not found: " .. what)
	assert(not string.find(src, old, a + 1, true), "line found twice: " .. what)
	return src:sub(1, a - 1) .. new .. src:sub(a + #old)
end
local function block(src, new) -- the part Roof = { ... } of Below
	local a = assert(string.find(src, "\n\tRoof = {", 1, true), "no Roof in Below")
	local _, b = string.find(src, "\n\t},", a, true)
	return src:sub(1, a) .. trim(new) .. src:sub(assert(b) + 1), src:sub(a + 1, b)
end
local kept = lib:FindFirstChild("RoofKept")
local d, c, v = data.Source:gsub("\r\n", "\n"), (client.Source:gsub("\r\n", "\n")), (server.Source:gsub("\r\n", "\n"))
if undo then
	if not kept then log("nothing to take back") return done("LivingRoof") end
	data.Source = swap(block(d, kept.Block.Value), CALLS[2], CALLS[1], "F2 row")
	server.Source = swap(v, SERVER[2], SERVER[1], "server")
	for i, p in CLIENT do c = swap(c, p[2], p[1], "client " .. i) end
	client.Source, roof.Source = c, kept.Roof.Value
	for name in NEW do local s = RS:FindFirstChild(name) if s then s.Parent = nil end end
	kept.Parent = nil
	local shelf = RS:FindFirstChild("BelowVaultMeshes")
	if shelf then shelf.Parent = lib end -- kept: the shapes need no second upload
	log("the old roof is back")
	return done("LivingRoof")
end
-- the shapes: measured against the table, turned back the way they were drawn, and filed where the client can copy them
local shelf = RS:FindFirstChild("BelowVaultMeshes") or lib:FindFirstChild("BelowVaultMeshes") or Instance.new("Folder")
shelf.Name = "BelowVaultMeshes"
local seen = {}
for _, p in workspace:GetDescendants() do
	if p:IsA("MeshPart") and (string.find(p.Name, "^Vault") or string.find(p.Name, "^Mark%a__Below_Vault1")) then seen[(string.gsub(p.Name, "%.%d%d%d$", ""))] = p end
end
local O, X, Y = seen.MarkO__Below_Vault1, seen.MarkX__Below_Vault1, seen.MarkY__Below_Vault1
local wrong, missing, filed, took = {}, {}, 0, {}
if O and X and Y then
	local s = (X.Position - O.Position).Magnitude / 40
	local ex, ez = (X.Position - O.Position).Unit, -(Y.Position - O.Position).Unit
	local T = CFrame.fromMatrix(O.Position, ex, ez:Cross(ex), ez)
	log(("the file came in at %.4f times its size"):format(s))
	for _, m in SHAPES do
		local name, part, cx, cy, cz, sx, sy, sz = table.unpack(m)
		local p = seen[name]
		if p then
			local rel = T:ToObjectSpace(p.CFrame)
			local at, size = rel.Position / s / part, p.Size / s / part
			local full, most = Vector3.new(sx, sy, sz), math.max(sx, sy, sz)
			local far, off = (at - Vector3.new(cx, cy, cz)).Magnitude, (size - full).Magnitude
			local r = rel.RightVector
			if far > most * 0.01 or off > most * 0.01 then
				table.insert(wrong, ("%s: place off %.3f, size off %.3f of %.1f"):format(name, far, off, most))
			elseif math.abs(rel.UpVector.Y) < 0.999 or math.abs(r.X) < 0.999 then
				table.insert(wrong, name .. ": turned on its side")
			else
				local q = p:Clone()
				q.Name, q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery, q.CastShadow = name, true, false, false, false, false
				q.Material, q.Color, q.TextureID = Enum.Material.Neon, Color3.new(1, 1, 1), ""
				for _, x in q:GetChildren() do x:Destroy() end
				-- always drawn whole: the engine's own coarser version would eat the small lights
				q:ApplyMesh(game:GetService("AssetService"):CreateMeshPartAsync(q.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }))
				q.Size, q.DoubleSided = p.Size / s, true
				q.CFrame = CFrame.identity
				q:SetAttribute("Full", full)
				q:SetAttribute("Offset", Vector3.new(cx, cy, cz))
				q:SetAttribute("Turn", CFrame.fromMatrix(Vector3.zero, Vector3.new(math.round(r.X), 0, 0), Vector3.new(0, math.round(rel.UpVector.Y), 0), Vector3.new(0, 0, math.round(r.X) * math.round(rel.UpVector.Y))))
				local was = shelf:FindFirstChild(name)
				if was then was:Destroy() end
				q.Parent = shelf
				table.insert(took, p)
				filed += 1
			end
		end
	end
end
for _, m in SHAPES do if not shelf:FindFirstChild(m[1]) then table.insert(missing, m[1]) end end
log(("shapes filed now %d, wrong %d, missing %d"):format(filed, #wrong, #missing))
for i, w in wrong do if i <= 20 then log("WRONG " .. w) end end
if #missing > 0 then
	log("nothing else changed; import Below_Vault1.fbx and run this again. Missing: " .. table.concat(missing, ", ", 1, math.min(#missing, 12)))
	return done("LivingRoof")
end
if #took > 0 then -- the imported copies go; an emptied shell goes with them
	local tops = {}
	for _, p in { O, X, Y } do table.insert(took, p) end
	for _, p in took do
		local top = p
		while top.Parent and top.Parent ~= workspace do top = top.Parent end
		tops[top] = true
		p.Parent = nil
	end
	for top in tops do
		local left = top:IsA("BasePart")
		for _, x in top:GetDescendants() do if x:IsA("BasePart") then left = true end end
		if not left then top.Parent = nil end
	end
end
shelf.Parent = RS
-- all changes are made in the air first: if a line is missing, nothing is touched
local newData, oldBlock = block(d, BLOCK)
newData = swap(newData, CALLS[1], CALLS[2], "F2 row")
v = swap(v, SERVER[1], SERVER[2], "server")
for i, p in CLIENT do c = swap(c, p[1], p[2], "client " .. i) end
for name, src in { Below = newData, BelowClient = c, BelowServer = v, BelowRoof = ROOF, BelowVault = NEW.BelowVault, BelowVaultData = NEW.BelowVaultData, BelowCliffGlow = NEW.BelowCliffGlow } do
	local f, e = loadstring(src, name)
	assert(f, e)
end
if not kept then
	kept = Instance.new("Folder")
	kept.Name = "RoofKept"
	for name, text in { Block = oldBlock, Roof = roof.Source } do
		local v = Instance.new("StringValue")
		v.Name, v.Value, v.Parent = name, text, kept
	end
	kept.Parent = lib
end
for name, src in NEW do
	local s = RS:FindFirstChild(name) or Instance.new("ModuleScript")
	s.Name, s.Source, s.Parent = name, trim(src) .. "\n", RS
end
data.Source, client.Source, server.Source, roof.Source = newData, c, v, trim(ROOF) .. "\n"
log("living roof laid: 7 scripts")
return done("LivingRoof")
