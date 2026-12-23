-- Runs the game's own SpellFX and WoundPieces on a stub body: every look on every cover and quality level, held and healed,
-- by itself and by a Mend. Checks for errors, leftovers and lost pieces. With DUMP it prints what is on the body, for render.html.
local fails = 0
local function check(ok, what) if not ok then fails += 1 if fails <= 20 then print("FAIL " .. what) end end end
local templates = Instance.new("Folder")
templates.Name = "WoundPieceMeshes"
local function install()
	for name, data in WoundPieceData do
		local part = Instance.new("MeshPart")
		part.Name = name
		part.Size = data.Size
		for _, b in data.Bones or {} do local bone = Instance.new("Bone") bone.Name = b[1] bone.CFrame = CFrame.Angles(0.4, 0.7, -1.1) bone.Parent = part end -- imported bones can come turned
		part.Parent = templates
	end
	templates.Parent = ReplicatedStorage
end
local SKIN, LINEN = Color3.fromRGB(184, 128, 94), Color3.fromRGB(165, 159, 148)
local COVER = { plate = Color3.fromRGB(143, 146, 153), leather = Color3.fromRGB(91, 63, 44), cloth = LINEN, mail = Color3.fromRGB(120, 122, 126) }
local BODY = { UpperTorso = { 0, 3.8, 2, 1.6, 1 }, LowerTorso = { 0, 2.8, 2, 0.4, 1 }, Head = { 0, 5.2, 1.2, 1.2, 1.2 }, LeftUpperArm = { -1.5, 4, 1, 1.2, 1 }, LeftLowerArm = { -1.5, 3, 1, 1, 1 }, LeftHand = { -1.5, 2.4, 1, 0.3, 1 },
	RightUpperArm = { 1.5, 4, 1, 1.2, 1 }, RightLowerArm = { 1.5, 3, 1, 1, 1 }, RightHand = { 1.5, 2.4, 1, 0.3, 1 }, LeftUpperLeg = { -0.5, 2, 1, 1.2, 1 }, LeftLowerLeg = { -0.5, 1, 1, 1, 1 }, RightUpperLeg = { 0.5, 2, 1, 1.2, 1 }, RightLowerLeg = { 0.5, 1, 1, 1, 1 },
	HumanoidRootPart = { 0, 3.6, 2, 2, 1 } }
local function body(cover)
	local char = Instance.new("Model")
	char.Name = "Body"
	for name, b in BODY do
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color, part.Transparency = name, vec(b[3], b[4], b[5]), CFrame.new(b[1], b[2], 0), SKIN, 0
		part.AssemblyLinearVelocity = vec(0, 0, 0)
		part.Parent = char
	end
	local humanoid = Instance.new("Humanoid") humanoid.Sit = false humanoid.Parent = char
	if cover == "garment" then
		for class, name in { Shirt = "ElysiumShirt", Pants = "ElysiumPants" } do local g = Instance.new(class) g.Name = name g.Color3 = LINEN g.Parent = char end
	elseif cover ~= "bare" then
		local armour = Instance.new("Model") armour.Name = "ElysiumArmor" armour.Parent = char
		for name, b in BODY do
			if name == "HumanoidRootPart" then continue end
			local piece = Instance.new("MeshPart")
			piece.Name, piece.Size, piece.CFrame, piece.Color, piece.Transparency = name .. "Piece", vec(b[3] + 0.2, b[4] + 0.1, b[5] + 0.3), CFrame.new(b[1], b[2], 0), COVER[cover], 0
			piece:SetAttribute("BodyPart", name) piece:SetAttribute("ArmorStyle", cover)
			piece.Parent = armour
		end
	end
	char.Parent = workspace
	return char
end
local LOOKS = {}
for _, cause in { "cut", "pierce", "blunt" } do for tier = 1, 3 do table.insert(LOOKS, cause .. tier) end end
local REGIONS = { "Head", "Eyes", "Torso", "Core", "LeftArm", "RightLeg" }
local function fxParts() local f = workspace:FindFirstChild("ElysiumFx") or workspace:FindFirstChild("SpellFX") if f then return #f._kids end local n = 0 for _, k in workspace._kids do if k.ClassName == "Folder" then n += #k._kids end end return n end
-- a mesh in a left-handed frame is inside out: only its far side is drawn (seen in Studio, Dec 22)
local function mirrored()
	for _, f in workspace._kids do
		if f.ClassName ~= "Folder" then continue end
		for _, part in f:GetDescendants() do
			local weld = part.ClassName == "MeshPart" and part:FindFirstChild("Hold")
			if weld and weld.Part0 and weld.C0.XVector:Cross(weld.C0.YVector):Dot(weld.C0.ZVector) < 0.9 then return part.Name end
		end
	end
	return nil
end
-- first person: the camera hides the body, and what lies on it must go too (seen in Studio, Dec 22)
local function unhidden(char)
	local function set(v) for _, p in char:GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier = v end end end
	local function stray(v)
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, part in f:GetDescendants() do
				if (part:IsA("BasePart") or part:IsA("Decal")) and part.LocalTransparencyModifier ~= v then return part.Name end
			end
		end
		return nil
	end
	set(1)
	local left = stray(1)
	set(0)
	return left or stray(0)
end
local function sweep(label, level)
	quality = level
	local most, runs, least = 0, 0, 99
	for _, cover in { "bare", "garment", "plate", "mail", "leather", "cloth" } do
		local char = body(cover)
		for _, region in REGIONS do
			for _, look in LOOKS do
				local where = string.format("%s q%d %s %s %s", label, level, cover, region, look)
				local drop = SpellFX.hold(char, region, look, 5)
				check(drop ~= nil, where .. " shows nothing")
				check(not mirrored(), where .. " is inside out: " .. tostring(mirrored()))
				check(not unhidden(char), where .. " stays in view in first person: " .. tostring(unhidden(char)))
				local n = fxParts()
				most = math.max(most, n) least = math.min(least, n)
				if drop then drop() end
				check(fxParts() == 0, where .. " leaves " .. fxParts() .. " parts when dropped")
				if level % 2 == 1 then
					local took = SpellFX.mend(char, region, look, 0, SpellFX.holdShare(), 5)
					check(took ~= nil and took > 0.5 and took < 3, where .. " takes " .. tostring(took))
					for _ = 1, math.ceil((took or 0) * 30) + 40 do tick(1 / 30) end
					check(fxParts() == 0, where .. " leaves " .. fxParts() .. " parts when healed")
				end
				runs += 1
			end
		end
		char.Parent = nil
	end
	print(string.format("%s, level %d: %d looks, %d to %d parts on the body for one injury", label, level, runs, least, most))
end
-- A broken arm or leg mending (LimbMend): the limb goes see-through, everything grows in it, and it comes back exactly as it was.
local mendMeshes = Instance.new("Folder")
mendMeshes.Name = "MendPieceMeshes"
local function installMend()
	for name, data in MendPieceData do
		local part = Instance.new("MeshPart")
		part.Name, part.Size, part.CFrame = name, data.Size, CFrame.new()
		part.Parent = mendMeshes
	end
	mendMeshes.Parent = ReplicatedStorage
end
local function wait(seconds) for _ = 1, math.ceil(seconds * 30) do tick(1 / 30) end end
local function hiddenPart(char) for _, p in char:GetDescendants() do if (p:IsA("BasePart") or p:IsA("Decal")) and p.LocalTransparencyModifier ~= 0 then return p.Name end end return nil end
local function limbs()
	local kinds = { "bare", "garment", "plate", "mail", "leather", "cloth" }
	local function around() -- the old blocks (no meshes yet) and the new limb: both must leave nothing
		for level = 0, 3 do
			quality = level
			local most = 0
			for _, cover in kinds do
				for _, region in { "LeftArm", "RightLeg", "Head", "Torso", "Core" } do
					local char = body(cover)
					local where = string.format("mending q%d %s %s", level, cover, region)
					if region == "LeftArm" or region == "RightLeg" then SpellFX.regrow(char, region, 0.1) else SpellFX.mend(char, region, 3) end
					for _ = 1, 24 do
						wait(0.12)
						most = math.max(most, fxParts())
						check(not mirrored(), where .. " is inside out: " .. tostring(mirrored()))
					end
					wait(2.5)
					check(fxParts() == 0, where .. " leaves " .. fxParts() .. " parts")
					check(not hiddenPart(char), where .. " leaves hidden " .. tostring(hiddenPart(char)))
					check(next(moved) == nil, where .. " leaves the limb bent")
					char.Parent = nil
				end
			end
			print(string.format("broken regions, level %d: up to %d parts", level, most))
		end
	end
	around()
	installMend()
	check(LimbMend.ready(), "the mend meshes are found")
	around()
	quality = 3
	-- halfway: see-through skin, armour out of the way, hand and the rest untouched
	local char = body("plate")
	local lower, hand = char:FindFirstChild("LeftLowerArm"), char:FindFirstChild("LeftHand")
	local plate, chest = char:FindFirstChild("ElysiumArmor"):FindFirstChild("LeftLowerArmPiece"), char:FindFirstChild("UpperTorso")
	local trim = Instance.new("Decal") trim.Parent = plate
	SpellFX.regrow(char, "LeftArm", 0)
	wait(1)
	check(math.abs(lower.LocalTransparencyModifier - 0.84) < 0.01 and plate.LocalTransparencyModifier > 0.99 and trim.LocalTransparencyModifier > 0.99, "the limb is see-through, its armour and trim out of the way")
	check(hand.LocalTransparencyModifier == 0 and chest.LocalTransparencyModifier == 0, "the hand and the body stay")
	SpellFX.regrow(char, "LeftArm", 0) -- a second Mend on the same limb must not start over it
	wait(3)
	check(not hiddenPart(char) and trim.LocalTransparencyModifier == 0 and fxParts() == 0, "a second call on the same limb leaves nothing")
	-- first person: the camera hides the body meanwhile, and shows it again later
	local function camera(v) for _, p in char:GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier = v end end end
	SpellFX.regrow(char, "LeftArm", 0)
	wait(1) camera(1) wait(0.2)
	check(lower.LocalTransparencyModifier == 1, "first person keeps the limb hidden")
	for _, f in workspace._kids do if f.ClassName == "Folder" then for _, p in f:GetDescendants() do if p:IsA("BasePart") then check(p.LocalTransparencyModifier == 1, p.Name .. " stays in view in first person") end end end end
	wait(3)
	check(lower.LocalTransparencyModifier == 1 and plate.LocalTransparencyModifier == 1, "and it is still hidden after")
	camera(0)
	SpellFX.regrow(char, "LeftArm", 0)
	wait(0.6) camera(1) wait(0.4) camera(0) wait(3)
	check(not hiddenPart(char) and fxParts() == 0, "in and out of first person gives the limb back")
	-- the armour comes off, the limb goes, the player leaves
	SpellFX.regrow(char, "LeftArm", 0)
	wait(1) plate.Parent = nil wait(3)
	check(plate.LocalTransparencyModifier == 0 and fxParts() == 0, "armour taken off meanwhile is given back too")
	SpellFX.regrow(char, "LeftArm", 0) SpellFX.regrow(char, "RightLeg", 0)
	wait(1) char.Parent = nil wait(0.1)
	check(fxParts() == 0 and not hiddenPart(char) and next(moved) == nil, "a player who leaves leaves nothing")
	char = body("cloth")
	SpellFX.regrow(char, "LeftArm", 0)
	wait(1) char:FindFirstChild("LeftLowerArm").Parent = nil wait(0.1)
	check(fxParts() == 0 and not hiddenPart(char) and next(moved) == nil, "a limb that goes gives the rest back")
	char.Parent = nil
	-- a crowd: all limbs at once, twice; the second time makes nothing new
	local crowd = {}
	for i = 1, 10 do crowd[i] = body("leather") end
	local made
	for round = 1, 2 do
		for _, c in crowd do for _, region in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do SpellFX.regrow(c, region, 0) end end
		wait(1)
		local n = fxParts()
		wait(3)
		check(fxParts() == 0, "a crowd leaves nothing")
		print(string.format("forty limbs at once: %d parts, %d kept in the pools", n, LimbMend.pooled()))
		if round == 2 then check(LimbMend.pooled() == made, "the pools do not grow") end
		made = LimbMend.pooled()
	end
	for _, c in crowd do c.Parent = nil end
end
if not DUMP then
	sweep("drawings only", 3)
	install()
	for level = 0, 3 do sweep("pieces", level) end
	-- a strap over the usual place: the tear moves off it, and is healed where it was held
	local char = body("leather")
	local function tear() for _, f in workspace._kids do if f.ClassName == "Folder" then for _, p in f:GetDescendants() do if p.Name == "TornLeatherEdge" then return p:FindFirstChild("Hold").C0.Position end end end end return nil end
	local drop = SpellFX.hold(char, "Torso", "cut2", 5)
	local usual = tear()
	drop()
	local strap = Instance.new("Part")
	strap.Name, strap.Size, strap.Color, strap.Transparency = "Strap", vec(0.25, 0.25, 0.1), COVER.leather, 0
	strap.CFrame = CFrame.new(usual.X, 3.8 + usual.Y, -0.75)
	strap:SetAttribute("BodyPart", "UpperTorso") strap:SetAttribute("ArmorStyle", "leather")
	strap.Parent = char:FindFirstChild("ElysiumArmor")
	drop = SpellFX.hold(char, "Torso", "cut2", 5)
	local moved = tear()
	drop()
	check(moved and (moved - usual).Magnitude > 0.25, "a tear stays off a strap")
	strap.CFrame = CFrame.new(moved.X, 3.8 + moved.Y, -0.75) -- a hood that turned meanwhile
	SpellFX.mend(char, "Torso", "cut2", 0, SpellFX.holdShare(), 5)
	tick(1 / 30)
	check(tear() and (tear() - moved).Magnitude < 1e-3, "and is healed where it was")
	for _ = 1, 120 do tick(1 / 30) end
	check(fxParts() == 0, "nothing left of it")
	-- a body with a waist: every point of a tear lies as far in as the skin does there; armour hides the waist
	local function points()
		local out = {}
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, p in f:GetDescendants() do
				if p.ClassName ~= "MeshPart" or not p.Parent then continue end
				for _, b in p._kids do if b.ClassName == "Bone" then out[p.Name .. b.Name] = p:FindFirstChild("Hold").C0 * (b.CFrame * b.Transform).Position end end
			end
		end
		return out
	end
	for _, cover in { "garment", "plate" } do
		local char2 = body(cover)
		WAIST = false
		local let = SpellFX.hold(char2, "Core", "cut2", 5)
		local flat = points()
		let()
		WAIST = true
		let = SpellFX.hold(char2, "Core", "cut2", 5)
		local shaped, seen, worst = points(), 0, 0
		for name, at in shaped do
			seen += 1
			local want = if cover == "plate" then 0 else RaceBodies.sunk({ Name = "UpperTorso" }, "Front", at.X / 2, at.Y / 1.6)
			worst = math.max(worst, math.abs(at.Z - flat[name].Z - want))
		end
		let()
		check(seen > 10 and worst < 0.01, cover .. ": the tear follows the waist, off by " .. worst .. " at most over " .. seen)
		char2.Parent = nil
	end
	limbs()
	print(string.format("pieces check: %d failures", fails))
elseif DUMP == "wounds" then
	install()
	quality = 3
	local function hex(c) return string.format("[%.4f,%.4f,%.4f]", c.R, c.G, c.B) end
	local function mat(c) local p, x, y, z = c.Position, c.XVector, c.YVector, c.ZVector
		return string.format("[%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,1]", x.X, x.Y, x.Z, y.X, y.Y, y.Z, z.X, z.Y, z.Z, p.X, p.Y, p.Z) end
	local function show(char, since)
		local rows = {}
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, part in f:GetDescendants() do
				if (part.ClassName ~= "MeshPart" and part.Name ~= "Needle") or part.Transparency >= 1 then continue end
				local weld = part:FindFirstChild("Hold")
				local at = weld.Part0.CFrame * weld.C0
				local bones = {}
				for _, b in part._kids do if b.ClassName == "Bone" then local t = b.CFrame.Rotation * b.Transform.Position table.insert(bones, string.format('"%s":[%.4f,%.4f]', b.Name, t.Y, t.Z)) end end
				local light = part:FindFirstChild("Light")
				table.insert(rows, string.format('{"n":"%s","m":%s,"s":[%.4f,%.4f,%.4f],"c":%s,"o":%.3f,"neon":%s,"mat":"%s","b":{%s},"l":%.3f}', part.Name, mat(at), part.Size.X, part.Size.Y, part.Size.Z, hex(part.Color), 1 - part.Transparency,
					tostring(part.Material == "Material.Neon"), part.Material, table.concat(bones, ","), light and light.Brightness or 0))
			end
		end
		print("@" .. string.format('{"t":%.3f,"p":[%s]}', since, table.concat(rows, ",")))
	end
	for _, cover in { "bare", "garment", "leather", "plate" } do
		local char = body(cover)
		print('#{"cover":"' .. cover .. '"}')
		local set = { Torso = "cut2", LeftArm = "cut2", RightLeg = "pierce3", Head = "cut1", Core = "blunt2" }
		local drops = {}
		for region, look in set do table.insert(drops, SpellFX.hold(char, region, look, 5)) end
		show(char, -1)
		for _, drop in drops do drop() end
		for region, look in set do SpellFX.mend(char, region, look, 0, SpellFX.holdShare(), 5) end
		strandsLand(char, 0.3)
		for i = 1, 78 do tick(1 / 30) show(char, i / 30 - 0.3) end
		for _ = 1, 30 do tick(1 / 30) end
		char.Parent = nil
	end
else
	install()
	installMend()
	quality = 3
	local function mat(c) local p, x, y, z = c.Position, c.XVector, c.YVector, c.ZVector
		return string.format("[%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,1]", x.X, x.Y, x.Z, y.X, y.Y, y.Z, z.X, z.Y, z.Z, p.X, p.Y, p.Z) end
	local function row(part, at)
		local light = part:FindFirstChild("Light")
		return string.format('{"n":"%s","k":"%s","m":%s,"s":[%.4f,%.4f,%.4f],"c":[%.4f,%.4f,%.4f],"o":%.3f,"neon":%s,"l":%.3f}', part.Name, part.ClassName, mat(at), part.Size.X, part.Size.Y, part.Size.Z, part.Color.R, part.Color.G, part.Color.B,
			(1 - part.Transparency) * (1 - part.LocalTransparencyModifier), tostring(part.Material == "Material.Neon"), light and light.Brightness or 0)
	end
	for _, cover in { "bare", "plate" } do
		local char = body(cover)
		local rest = {}
		for _, p in char:GetDescendants() do if p:IsA("BasePart") then rest[p] = p.CFrame end end
		print('#{"cover":"' .. cover .. '"}')
		SpellFX.regrow(char, "LeftArm", 0) SpellFX.regrow(char, "RightLeg", 0)
		SpellFX.mend(char, "Torso", 3) SpellFX.mend(char, "Core", 3) strandsLand(char, 0)
		for i = 0, 90 do
			-- what CharacterLayers would do with the angles: the lower part turns in the joint
			for _, add in moved do
				for key, a in add do
					local limb, low, last = if key == "LE" then "LeftLowerArm" else "RightLowerLeg", 0, 0
					local at = rest[char:FindFirstChild(limb)].Position + vec(0, char:FindFirstChild(limb).Size.Y / 2, 0)
					local turn = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(a[3])) * CFrame.new(-at)
					for p, frame in rest do local on = p:GetAttribute("BodyPart") or p.Name if on == limb or (key == "LE" and on == "LeftHand") then p.CFrame = turn * frame end end
				end
			end
			local rows = {}
			for p in rest do if p.Name ~= "HumanoidRootPart" then table.insert(rows, row(p, p.CFrame)) end end
			for _, f in workspace._kids do
				if f.ClassName ~= "Folder" then continue end
				for _, p in f:GetDescendants() do
					local weld = p:IsA("BasePart") and p:FindFirstChild("Hold")
					if weld and (p.Transparency < 1 or p:FindFirstChild("Light")) then table.insert(rows, row(p, weld.Part0.CFrame * weld.C0)) end
				end
			end
			print("@" .. string.format('{"t":%.3f,"p":[%s]}', i / 30, table.concat(rows, ",")))
			tick(1 / 30)
		end
		char.Parent = nil
	end
end
