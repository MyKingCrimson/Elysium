-- 19_one_vault.lua: the living roof after the first look in the game (tools/ceiling.py builds this). Edit mode; nothing is uploaded; safe to run again.
-- 1 one vault: the far air is no longer black, a breath of light brings the folds out of the rock; 2 colonies cut by other rock fade; 3 pinpoints, each with its own breath;
-- 4 the Hearth Spur: one great colony in the opening, fire and lamps in the cave half as strong, greyer rock with a larger pattern, the shelf no longer stands in the view.
-- Needs 18_living_roof.lua in the file. Undo: _G.BelowUndo = true, then run again.
--@BASE
local undo = _G.BelowUndo == true
local force = _G.BelowForce == true -- only when somebody has read the changed script and wants it replaced
_G.BelowUndo, _G.BelowForce = nil, nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local lib, home = ServerStorage:FindFirstChild("BelowLibrary"), workspace:FindFirstChild("Below")
assert(lib and home and home:FindFirstChild("Below_HearthSpur"), "the underground sea is not in this file")
local OLD = { BelowVault = [==[
@OLDVAULT]==], BelowVaultData = [==[
@OLDDATA]==], BelowRoof = [==[
@OLDROOF]==] }
local NEW = { BelowVault = [==[
@NEWVAULT]==], BelowVaultData = [==[
@NEWDATA]==], BelowRoof = [==[
@NEWROOF]==] }
local BLOCKS = { { [==[
@OLDBLOCK]==], [==[
@NEWBLOCK]==] }, { [==[
@OLDMIST]==], [==[
@NEWMIST]==] } }
for _, b in BLOCKS do b[1], b[2] = trim(b[1]), trim(b[2]) end
local function swap(s: string, a: string, b: string): (string, boolean)
	local i, j = string.find(s, a, 1, true)
	if not i then return s, false end
	return string.sub(s, 1, i - 1) .. b .. string.sub(s, j + 1), true
end

-- what this script changes on things in the world is remembered on them, so it can be taken back and run again
local spur = home.Below_HearthSpur
local function before(d: Instance, key: string, now: any)
	if d:GetAttribute("Vault_" .. key) == nil then d:SetAttribute("Vault_" .. key, now) end
	return d:GetAttribute("Vault_" .. key)
end
local MS = game:GetService("MaterialService")
local kept = lib:FindFirstChild("VaultKept")

if undo then
	local data = RS.Below.Source
	for _, b in BLOCKS do data = swap(data, b[2], b[1]) end
	RS.Below.Source = data
	for name, src in OLD do RS[name].Source = trim(src) .. "\n" end
	for _, d in spur:GetDescendants() do
		local bright, place = d:GetAttribute("Vault_Brightness"), d:GetAttribute("Vault_CFrame")
		if bright then d.Brightness = bright d:SetAttribute("Vault_Brightness", nil) end
		if place then d.CFrame = place d:SetAttribute("Vault_CFrame", nil) end
		if d:GetAttribute("Vault_Color") then
			d.Material, d.MaterialVariant, d.Color = Enum.Material[d:GetAttribute("Vault_Material")], d:GetAttribute("Vault_Variant"), d:GetAttribute("Vault_Color")
			for _, k in { "Color", "Material", "Variant" } do d:SetAttribute("Vault_" .. k, nil) end
			local a = kept and kept:FindFirstChild(d:GetAttribute("Vault_Skin") or "")
			if a then
				local c = a:Clone()
				c.Name = "SurfaceAppearance"
				c.Parent = d
			end
			d:SetAttribute("Vault_Skin", nil)
		end
		if d:GetAttribute("Vault_Tint") then d.Color = d:GetAttribute("Vault_Tint") d:SetAttribute("Vault_Tint", nil) end
	end
	local v = MS:FindFirstChild("BelowBeds")
	if v then v.Parent = nil end
	if kept then kept.Parent = nil end
	log("taken back: the roof and the Hearth Spur are as 18 left them")
	return done("OneVault")
end

-- first look, then touch: whoever changed one of these scripts since 18 is not overwritten
local data = RS.Below.Source
local already, other = 0, {}
for name, src in NEW do
	local s = RS:FindFirstChild(name)
	assert(s, name .. " is missing: run 18_living_roof.lua first")
	local now = trim(s.Source)
	if now == trim(src) then already += 1
	elseif now ~= trim(OLD[name]) then table.insert(other, name) end
end
local fits = 0
for _, b in BLOCKS do
	local n, ok = swap(data, b[1], b[2])
	if ok then data = n fits += 1
	elseif string.find(data, b[2], 1, true) then fits += 1
	else table.insert(other, "Below (" .. string.sub(trim(b[1]), 1, 30) .. ")") end
end
if #other > 0 and not (force and fits == #BLOCKS) then
	log("NOTHING CHANGED. Somebody has changed these since 18: " .. table.concat(other, ", ") .. ". Send this line to the underground sea; don't force it.")
	return done("OneVault")
end
for name, src in NEW do assert(loadstring(src, name)) end
assert(loadstring(data, "Below"))
for name, src in NEW do RS[name].Source = trim(src) .. "\n" end
RS.Below.Source = data
log(("roof: 3 scripts and %d lines of Below written (%d were there already)"):format(fits, already))

-- the cave: fire and lamps half as strong
local lights = 0
for _, l in spur:GetDescendants() do
	if l:IsA("PointLight") then
		local p = l:FindFirstAncestorWhichIsA("BasePart")
		local at = p and p.Position
		if at and math.abs(at.X + 5990) < 110 and at.Z > 3840 and at.Z < 4130 and at.Y < -2880 then
			l.Brightness = before(l, "Brightness", l.Brightness) * 0.5
			lights += 1
		end
	end
end
log(lights .. " lights in the cave at half their strength")

-- its rock: grey beds laid by the world's measure, far larger than the boards it had
local beds = lib.Surfaces:FindFirstChild("rock_beds")
local from = beds and beds:FindFirstChildOfClass("SurfaceAppearance")
local band = lib.Surfaces:FindFirstChild("band")
local was = band and band:FindFirstChildOfClass("SurfaceAppearance")
if from and was then
	local v = MS:FindFirstChild("BelowBeds") or Instance.new("MaterialVariant")
	v.Name, v.BaseMaterial, v.StudsPerTile, v.MaterialPattern = "BelowBeds", Enum.Material.Slate, 120, Enum.MaterialPattern.Organic
	v.ColorMap, v.NormalMap = from.ColorMap, from.NormalMap
	v.Parent = MS
	if not kept then
		kept = Instance.new("Folder")
		kept.Name, kept.Parent = "VaultKept", lib
	end
	local rocks, feet = 0, 0
	for _, p in spur:GetDescendants() do
		if not p:IsA("MeshPart") then continue end
		local a = p:FindFirstChildOfClass("SurfaceAppearance")
		if string.find(p.Name, "__rock$") and a then
			rocks += 1
			if not p:GetAttribute("Vault_Color") then
				p:SetAttribute("Vault_Color", p.Color)
				p:SetAttribute("Vault_Material", p.Material.Name)
				p:SetAttribute("Vault_Variant", p.MaterialVariant)
				local key = "Skin" .. #kept:GetChildren() + 1
				for _, k in kept:GetChildren() do if k.ColorMap == a.ColorMap and k.Color == a.Color then key = k.Name end end
				if not kept:FindFirstChild(key) then
					local c = a:Clone()
					c.Name, c.Parent = key, kept
				end
				p:SetAttribute("Vault_Skin", key)
			end
			a.Parent = nil
			p.TextureID, p.Material, p.MaterialVariant, p.Color = "", Enum.Material.Slate, "BelowBeds", Color3.fromRGB(206, 200, 192)
		elseif string.find(p.Name, "__shore$") and a then
			before(a, "Tint", a.Color)
			a.Color = Color3.fromRGB(168, 176, 182)
			feet += 1
		end
	end
	log(("grey beds on %d rocks, %d feet greyer; %g studs a tile, asked 120"):format(rocks, feet, v.StudsPerTile))
else
	log("the picture rock_beds or band is missing: the rock stays as it is")
end

-- the shelf stood in the middle of the first view: against the western wall with it
local moved = 0
for _, p in spur:GetDescendants() do
	if p:IsA("BasePart") and string.find(p.Name, "^OldShelf") then
		p.CFrame = (before(p, "CFrame", p.CFrame) :: CFrame) + Vector3.new(-20, 0, 0)
		moved += 1
	end
end
log(moved .. " parts of the shelf out of the view")
log("one vault laid")
return done("OneVault")
