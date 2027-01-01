-- Elysium: the werewolf as a broad, hairy human (built by install/build_install_werewolf.py).
-- Run in Edit mode in Elysium Remake.rbxl. No imports. One picture: upload Race2_Werewolf_Hair.png (sideburns) and put its id
-- in HAIR_ID; with 0 the werewolf simply has no sideburns, and the script can run again later with the id.
-- Ears, tail, ruff and forearm fur stay in the data and in ReplicatedStorage.RaceParts: they show on a character with the
-- attribute ElysiumForm = "Beast". Saved characters keep all their choices. Patches RaceLookData and RaceBodies, checks
-- everything first and changes nothing if a place looks different. A second run changes nothing.
local HAIR_ID = 0
local RS = game:GetService("ReplicatedStorage")
local EDITS = {
	{ "RaceLookData", [==[
		Werewolf = {
			build = "The tallest people, heavy-shouldered",
			scale = { Height = 1.14, Width = 1.12, Depth = 1.1, Head = 1, BodyType = 0.5, Proportion = 0.15 },
			skins = {
				{ name = "Weathered", color = Color3.fromHex("#d7a983") },
				{ name = "Tanned", color = Color3.fromHex("#b07a52") },
				{ name = "Bark", color = Color3.fromHex("#8a5a3a") },
				{ name = "Peat", color = Color3.fromHex("#5e3e29"), deep = true },
				{ name = "Frost", color = Color3.fromHex("#d9cbbd") },
				{ name = "Fair", color = Color3.fromHex("#efcdb2") },
				{ name = "Olive", color = Color3.fromHex("#c0986a") },
				{ name = "Loam", color = Color3.fromHex("#4a3022"), deep = true },
				{ name = "Night", color = Color3.fromHex("#35251d"), deep = true },
				{ name = "Ash", color = Color3.fromHex("#9c9288") },
			},
			face = "Keen",
			eyes = {
				{ name = "Amber", color = Color3.fromHex("#d8a028") },
				{ name = "Gold", color = Color3.fromHex("#c2a040") },
				{ name = "Moon", color = Color3.fromHex("#c8d0c0") },
				{ name = "Ember", color = Color3.fromHex("#c2601e") },
			},
			brows = {
				{ name = "Grey wolf", color = Color3.fromHex("#6b5a48") },
				{ name = "Black", color = Color3.fromHex("#2a2420") },
				{ name = "Red", color = Color3.fromHex("#8a4a24") },
				{ name = "White", color = Color3.fromHex("#d8d0c0") },
				{ name = "Brown", color = Color3.fromHex("#5a3e28") },
			},
			marks = {
				{ name = "Fur", color = Color3.fromHex("#ffffff") },
			},
			partDyes = {
				{ name = "Fur", color = Color3.fromHex("#6b5a48") },
			},
			furFromBrow = true,
			faces = {
				{ layer = "Marks", name = "Race2_Werewolf_Marks", tint = "brow" },
				{ layer = "Brows", name = "BrowsHeavy", tint = "brow", style = true },
				{ layer = "Iris", name = "Iris_round", own = "Iris_own", tint = "eye", style = true },
				{ layer = "Face", name = "Face_Werewolf", style = true, toned = true },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					shapes = {
						{
							shape = "Ears_Wolf",
							name = "Wolf",
							meshes = {
								{ name = "RacePart_Ears_Wolf_Hair", channel = "hair", size = { 1.2454, 0.7139, 0.2985 }, offset = { 0, 0.703, 0.0091 } },
							},
						},
					},
				},
				{
					slot = "Tail",
					anchor = "Waist",
					shapes = {
						{
							shape = "Tail_Wolf",
							name = "Brush",
							meshes = {
								{ name = "RacePart_Tail_Wolf_Hair", channel = "hair", size = { 1.0155, 2.2476, 1.1896 }, offset = { -0.2886, -0.9492, 0.4599 } },
							},
						},
					},
				},
				{
					slot = "Ruff",
					anchor = "Head",
					optional = true,
					shapes = {
						{
							shape = "Ruff_Mane",
							name = "Mane",
							meshes = {
								{ name = "RacePart_Ruff_Mane_Hair", channel = "hair", size = { 2.1128, 1.1954, 1.5599 }, offset = { 0, -0.4023, 0.0554 } },
							},
						},
					},
				},
				{
					slot = "Cuffs",
					anchor = "LowerArms",
					optional = true,
					shapes = {
						{
							shape = "Cuffs_Fur",
							name = "Crest",
							meshes = {
								{ name = "RacePart_Cuffs_Fur_Hair", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { -0.4443, 0.0425, 0.4478 }, on = "LeftLowerArm" },
								{ name = "RacePart_Cuffs_Fur_Hair_R", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { 0.4443, 0.0425, 0.4478 }, on = "RightLowerArm" },
							},
						},
					},
				},
			},
		},
]==],
[==[
		Werewolf = {
			build = "Broad-shouldered and hairy",
			scale = { Height = 1.04, Width = 1.16, Depth = 1.12, Head = 1, BodyType = 0.5, Proportion = 0.15 },
			skins = {
				{ name = "Weathered", color = Color3.fromHex("#d7a983") },
				{ name = "Tanned", color = Color3.fromHex("#b07a52") },
				{ name = "Bark", color = Color3.fromHex("#8a5a3a") },
				{ name = "Peat", color = Color3.fromHex("#5e3e29"), deep = true },
				{ name = "Frost", color = Color3.fromHex("#d9cbbd") },
				{ name = "Fair", color = Color3.fromHex("#efcdb2") },
				{ name = "Olive", color = Color3.fromHex("#c0986a") },
				{ name = "Loam", color = Color3.fromHex("#4a3022"), deep = true },
				{ name = "Night", color = Color3.fromHex("#35251d"), deep = true },
				{ name = "Ash", color = Color3.fromHex("#9c9288") },
			},
			face = "Keen",
			eyes = {
				{ name = "Amber", color = Color3.fromHex("#d8a028") },
				{ name = "Gold", color = Color3.fromHex("#c2a040") },
				{ name = "Moon", color = Color3.fromHex("#c8d0c0") },
				{ name = "Ember", color = Color3.fromHex("#c2601e") },
			},
			brows = {
				{ name = "Grey", color = Color3.fromHex("#6b5a48") },
				{ name = "Black", color = Color3.fromHex("#2a2420") },
				{ name = "Red", color = Color3.fromHex("#8a4a24") },
				{ name = "White", color = Color3.fromHex("#d8d0c0") },
				{ name = "Brown", color = Color3.fromHex("#5a3e28") },
			},
			marks = {
				{ name = "Hair", color = Color3.fromHex("#ffffff") },
			},
			partDyes = {
				{ name = "Hair", color = Color3.fromHex("#6b5a48") },
			},
			furFromBrow = true,
			faces = {
				{ layer = "Marks", name = "Race2_Werewolf_Hair", tint = "brow" },
				{ layer = "Brows", name = "BrowsHeavy", tint = "brow", style = true },
				{ layer = "Iris", name = "Iris_round", own = "Iris_own", tint = "eye", style = true },
				{ layer = "Face", name = "Face", style = true, toned = true },
			},
			slots = {
				{
					slot = "Ears",
					anchor = "Head",
					form = "Beast",
					shapes = {
						{
							shape = "Ears_Wolf",
							name = "Wolf",
							meshes = {
								{ name = "RacePart_Ears_Wolf_Hair", channel = "hair", size = { 1.2454, 0.7139, 0.2985 }, offset = { 0, 0.703, 0.0091 } },
							},
						},
					},
				},
				{
					slot = "Tail",
					anchor = "Waist",
					form = "Beast",
					shapes = {
						{
							shape = "Tail_Wolf",
							name = "Brush",
							meshes = {
								{ name = "RacePart_Tail_Wolf_Hair", channel = "hair", size = { 1.0155, 2.2476, 1.1896 }, offset = { -0.2886, -0.9492, 0.4599 } },
							},
						},
					},
				},
				{
					slot = "Ruff",
					anchor = "Head",
					form = "Beast",
					shapes = {
						{
							shape = "Ruff_Mane",
							name = "Mane",
							meshes = {
								{ name = "RacePart_Ruff_Mane_Hair", channel = "hair", size = { 2.1128, 1.1954, 1.5599 }, offset = { 0, -0.4023, 0.0554 } },
							},
						},
					},
				},
				{
					slot = "Cuffs",
					anchor = "LowerArms",
					form = "Beast",
					shapes = {
						{
							shape = "Cuffs_Fur",
							name = "Crest",
							meshes = {
								{ name = "RacePart_Cuffs_Fur_Hair", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { -0.4443, 0.0425, 0.4478 }, on = "LeftLowerArm" },
								{ name = "RacePart_Cuffs_Fur_Hair_R", channel = "hair", size = { 0.5321, 1.045, 0.5155 }, offset = { 0.4443, 0.0425, 0.4478 }, on = "RightLowerArm" },
							},
						},
					},
				},
			},
		},
]==] },
	{ "RaceBodies", [==[
	ClothColliderSlots = { Tail = true },
]==],
[==[
	FormAttr = "ElysiumForm", -- on the character: slots with form = "Beast" show only while it holds that name
	ClothColliderSlots = { Tail = true },
]==] },
	{ "RaceBodies", [==[
		local shape = slot.shapes[l.parts[i]]
]==],
[==[
		if slot.form and slot.form ~= char:GetAttribute(CFG.FormAttr) then continue end -- a werewolf's wolf parts wait for its beast form
		local shape = slot.shapes[l.parts[i]]
]==] },
	{ "RaceBodies", [==[
		if shown(f, l) and imageId(imageName(r, l, f)) == 0 then return false end
]==],
[==[
		if f.layer ~= "Marks" and shown(f, l) and imageId(imageName(r, l, f)) == 0 then return false end -- a face is whole without its markings
]==] },
	{ "RaceBodies", [==[
		if shown(f, l) then faceDecal(head, f.layer, imageName(r, l, f), layerColor(r, l, f.tint)) end
]==],
[==[
		if shown(f, l) and imageId(imageName(r, l, f)) ~= 0 then faceDecal(head, f.layer, imageName(r, l, f), layerColor(r, l, f.tint)) end
]==] },
}
local function stop(why) error("[ElysiumWerewolf] stopped, nothing changed: " .. why, 0) end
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
if HAIR_ID ~= 0 then
	local ids = RS:FindFirstChild("RaceAssetIds") or stop("no RaceAssetIds")
	local src = string.gsub(string.gsub(ids.Source, "\r", ""), '\n[ \t]*%["Race2_Werewolf_Hair"%] = %d+,', "")
	local a, b = string.find(src, '\n[ \t]*%["Face2_Steady_Face"%] = %d+,')
	if not a then stop("RaceAssetIds looks different") end
	ids.Source = string.sub(src, 1, b) .. string.format('\n\t\t["Race2_Werewolf_Hair"] = %d,', HAIR_ID) .. string.sub(src, b + 1)
end
if changed > 0 then
	for m, src in pairs(source) do m.Source = src end
end
print(("[ElysiumWerewolf] installed, %d of %d places changed"):format(changed, #EDITS))
