-- Elysium: the werewolf's snout, and its ruff with pointed locks
-- (built by install/build_install_snout.py). Edit mode in Elysium Remake.rbxl, after
-- importing wolf_snout.fbx (3D Importer, three meshes, no pictures). Moves the meshes into ReplicatedStorage.RaceParts and
-- patches RaceLookData and RaceBodies. Checks everything first and changes nothing if something is missing or different.
-- A second run changes nothing. Every werewolf wears it; the creator offers it as a part that can be left off.
-- MARKS_ID: the uploaded Race2_Werewolf_Marks.png (fur strokes round the snout). 0 keeps the picture that is there.
local MARKS_ID = 0
local RS = game:GetService("ReplicatedStorage")
local MESHES = { RacePart_Muzzle_Wolf_Hair = Vector3.new(1.06, 0.83, 0.6593), RacePart_Muzzle_Wolf_Fang = Vector3.new(0.262, 0.105, 0.0346), RacePart_Ruff_Mane_Hair = Vector3.new(2.1128, 1.1633, 1.5664) }
local EDITS = {
	{ "RaceLookData", [==[
bloom = Color3.fromHex("#d08aa0") },
]==],
[==[
bloom = Color3.fromHex("#d08aa0"), fang = Color3.fromHex("#e9dfc6") },
]==] },
	{ "RaceLookData", [==[
								{ name = "RacePart_Cuffs_Fur_Hair_R", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { 0.4443, 0.0425, 0.4478 }, on = "RightLowerArm" },
							},
						},
					},
				},
]==],
[==[
								{ name = "RacePart_Cuffs_Fur_Hair_R", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { 0.4443, 0.0425, 0.4478 }, on = "RightLowerArm" },
							},
						},
					},
				},
				{
					slot = "Muzzle",
					anchor = "Head",
					optional = true,
					shapes = {
						{
							shape = "Muzzle_Wolf",
							name = "Snout",
							meshes = {
								{ name = "RacePart_Muzzle_Wolf_Hair", channel = "hair", size = { 1.06, 0.83, 0.6593 }, offset = { 0, -0.265, -0.7096 } },
								{ name = "RacePart_Muzzle_Wolf_Fang", channel = "fang", size = { 0.262, 0.105, 0.0346 }, offset = { 0, -0.3475, -0.8959 } },
							},
						},
					},
				},
]==] },
	{ "RaceLookData", [==[
{ name = "RacePart_Ruff_Mane_Hair", channel = "hair", size = { 2.1128, 1.1954, 1.5599 }, offset = { 0, -0.4023, 0.0554 } }]==],
[==[
{ name = "RacePart_Ruff_Mane_Hair", channel = "hair", size = { 2.1128, 1.1633, 1.5664 }, offset = { 0, -0.4184, 0.0587 } }]==] },
	{ "RaceBodies", [==[
	HideWhenCovered = { Tusks = true, Ruff = true },
]==],
[==[
	HideWhenCovered = { Tusks = "Tusks", Ruff = "Ruff", Muzzle = "Tusks" }, -- slot -> the covered key that hides it: a mask over the mouth hides a snout too
]==] },
	{ "RaceBodies", [==[
m.on or (if CFG.HideWhenCovered[slot.slot] then slot.slot else nil))]==],
[==[
m.on or CFG.HideWhenCovered[slot.slot])]==] },
}
local function stop(why) error("[ElysiumSnout] stopped, nothing changed: " .. why, 0) end
local folder = RS:FindFirstChild("RaceParts") or stop("no RaceParts")
local found = {}
local fang = workspace:FindFirstChild("RacePart_Muzzle_Wolf_Fang", true)
local import = fang and fang.Parent -- the new ruff has the name of the old one, so the import goes first
for name, size in pairs(MESHES) do
	local p = import and import:FindFirstChild(name) or folder:FindFirstChild(name)
	if not (p and p:IsA("MeshPart")) then stop("import wolf_snout.fbx first, missing " .. name) end
	if (p.Size.Unit - size.Unit).Magnitude > 0.03 then stop("wrong proportions (import axes?): " .. name) end
	found[name] = p
end
local source, changed = {}, 0
for i, e in ipairs(EDITS) do
	local m = RS:FindFirstChild(e[1]) or stop("no " .. e[1])
	local src = source[m] or string.gsub(m.Source, "\r", "")
	if not string.find(src, e[3], 1, true) then
		local a, b = string.find(src, e[2], 1, true)
		if not (a and b) then stop(("place %d in %s looks different"):format(i, e[1])) end
		src = string.sub(src, 1, a - 1) .. e[3] .. string.sub(src, b + 1)
		changed += 1
	end
	source[m] = src
end
for name, p in pairs(found) do
	local top, old = p.Parent, folder:FindFirstChild(name)
	if old and old ~= p then old:Destroy() end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = folder
	if top ~= folder and top ~= workspace and #top:GetChildren() == 0 then top:Destroy() end
end
if MARKS_ID ~= 0 then
	local ids = RS:FindFirstChild("RaceAssetIds")
	if ids then ids.Source = string.gsub(ids.Source, '(%["Race2_Werewolf_Marks"%] = )%d+', "%1" .. string.format("%d", MARKS_ID)) end
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumSnout] installed, %d of %d places changed"):format(changed, #EDITS))
