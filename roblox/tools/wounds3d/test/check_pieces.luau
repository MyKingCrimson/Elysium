if BETTER then SpellData.Fx.Mend.Sheets[9], SpellData.Fx.Mend.Sheets[10] = 9, 10 end
local ALL_IMAGES = {}
for name, cell in SpellData.Fx.Mend.Images do ALL_IMAGES[name] = cell end
for name, cell in SpellData.Fx.Mend.Better or {} do ALL_IMAGES["v3/" .. name] = cell end
-- Runs the game's own SpellFX and WoundPieces on a stub body: every look on every cover and quality level, held and healed,
-- by itself and by a Mend. Checks for errors, leftovers and lost pieces. With DUMP it prints what is on the body, for render.html.
local fails = 0
local function check(ok, what) if not ok then fails += 1 if fails <= 20 then print("FAIL " .. what) end end end
local templates = Instance.new("Folder")
templates.Name = "WoundPieceMeshes"
local function install(without)
	for name, data in WoundPieceData do
		if data.Set and data.Set == without then continue end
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
	LeftFoot = { -0.5, 0.3, 1, 0.3, 1 }, RightFoot = { 0.5, 0.3, 1, 0.3, 1 }, HumanoidRootPart = { 0, 3.6, 2, 2, 1 } }
-- The live bodies: parts overlap at the joints, which are AnimationConstraints, and an idle elbow is never quite straight. Joint heights are shares of each part.
local JOINTS = { { "UpperArm", "LowerArm", -0.286, 0.246, 18 }, { "LowerArm", "Hand", -0.476, 0.4, 0 }, { "UpperLeg", "LowerLeg", -0.33, 0.318, -4 }, { "LowerLeg", "Foot", -0.459, 0.4, 4 } }
local function jointed(char)
	for _, side in { "Left", "Right" } do
		for _, j in JOINTS do
			local on, own = char:FindFirstChild(side .. j[1]), char:FindFirstChild(side .. j[2])
			local joint = Instance.new("AnimationConstraint")
			joint.Attachment0, joint.Attachment1 = Instance.new("Attachment"), Instance.new("Attachment")
			joint.Attachment0.Position, joint.Attachment1.Position = vec(0, j[3] * on.Size.Y, 0), vec(0, j[4] * own.Size.Y, 0)
			joint.Attachment0.Parent, joint.Attachment1.Parent, joint.Parent = on, own, own
			own.CFrame = on.CFrame * CFrame.new(joint.Attachment0.Position) * CFrame.Angles(math.rad(j[5]), 0, 0) * CFrame.new(-joint.Attachment1.Position)
		end
	end
end
local function body(cover)
	local char = Instance.new("Model")
	char.Name = "Body"
	for name, b in BODY do
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame, part.Color, part.Transparency = name, vec(b[3], b[4], b[5]), CFrame.new(b[1], b[2], 0), SKIN, 0
		part.AssemblyLinearVelocity = vec(0, 0, 0)
		part.Parent = char
	end
	jointed(char)
	local humanoid = Instance.new("Humanoid") humanoid.Sit = false humanoid.Parent = char
	if cover == "garment" then
		for class, name in { Shirt = "ElysiumShirt", Pants = "ElysiumPants" } do local g = Instance.new(class) g.Name = name g.Color3 = LINEN g.Parent = char end
	elseif type(cover) == "table" then -- a real set, seated as ItemModels.wear does it
		local armour = Instance.new("Model") armour.Name = "ElysiumArmor" armour.Parent = char
		local PAD = { Head = 0.025, UpperTorso = 0.04, UpperArm = 0.075, LowerArm = 0.035, Hand = 0.025, UpperLeg = 0.02, LowerLeg = 0.035, Foot = 0.025 }
		for _, worn in cover.pieces do
			local host = char:FindFirstChild(worn.part)
			local scale = host.Size + vec(1, 1, 1) * (2 * PAD[string.gsub(string.gsub(worn.part, "Left", ""), "Right", "")])
			local model = Instance.new("Model") model.Name = worn.name model:SetAttribute("UnitScale", scale)
			for _, m in worn.meshes do
				local piece = Instance.new("MeshPart")
				piece.Name, piece.Size, piece.Color, piece.Transparency = m[1], m[2] * scale, COVER[cover.style], 0
				piece.CFrame = host.CFrame * CFrame.new(m[3] * scale)
				piece:SetAttribute("BodyPart", worn.part) piece:SetAttribute("ArmorStyle", cover.style) piece:SetAttribute("ArmorColor", COVER[cover.style])
				piece.Parent = model
			end
			model.Parent = armour
		end
	elseif cover ~= "bare" then
		local armour = Instance.new("Model") armour.Name = "ElysiumArmor" armour.Parent = char
		for name, b in BODY do
			if name == "HumanoidRootPart" then continue end
			local piece = Instance.new("MeshPart")
			piece.Name, piece.Size, piece.CFrame, piece.Color, piece.Transparency = name .. "Piece", vec(b[3] + 0.2, b[4] + 0.1, b[5] + 0.3), char:FindFirstChild(name).CFrame, COVER[cover], 0
			piece:SetAttribute("BodyPart", name) piece:SetAttribute("ArmorStyle", cover)
			if string.find(name, "Hand") then -- a gauntlet: fixed to the hand, but it reaches up the forearm
				piece.Size, piece.CFrame = vec(b[3] + 0.26, 0.9, b[5] + 0.36), piece.CFrame * CFrame.new(0, 0.32, 0)
			end
			piece.Parent = armour
		end
		local belt = Instance.new("Part")
		belt.Name, belt.Size, belt.CFrame, belt.Color, belt.Transparency = "BeltPiece", vec(2.4, 0.2, 1.4), CFrame.new(0, 2.86, 0), COVER.leather, 0
		belt:SetAttribute("BodyPart", "LowerTorso") belt:SetAttribute("ArmorSlot", "Belt") belt:SetAttribute("InjuryLook", "none")
		belt.Parent = armour
	end
	char.Parent = workspace
	return char
end
local LOOKS = {}
for _, cause in { "cut", "pierce", "blunt", "claw", "bite" } do for tier = 1, 3 do table.insert(LOOKS, cause .. tier) end end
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
	local function cloth(on) -- as ClothWear hangs it: no BodyPart, only a weld
		local c, weld = Instance.new("MeshPart"), Instance.new("WeldConstraint")
		c.Size, c.CFrame, c.Transparency = vec(1, 1, 0.1), char:FindFirstChild(on).CFrame, 0
		weld.Part0 = char:FindFirstChild(on) weld.Parent = c
		c:SetAttribute("ClothKind", "Test") c.Parent = char:FindFirstChild("ElysiumArmor")
		return c
	end
	local cloak, cape = cloth("LeftUpperArm"), cloth("UpperTorso")
	SpellFX.regrow(char, "LeftArm", 0)
	wait(1)
	check(math.abs(lower.LocalTransparencyModifier - 0.95) < 0.01 and plate.LocalTransparencyModifier > 0.99 and trim.LocalTransparencyModifier > 0.99, "the limb is see-through, its armour and trim out of the way")
	check(char:FindFirstChild("ElysiumArmor"):FindFirstChild("LeftHandPiece").LocalTransparencyModifier > 0.99, "the gauntlet goes with the armour of the arm")
	check(cloak.LocalTransparencyModifier > 0.99 and cape.LocalTransparencyModifier == 0, "a cloak over that arm goes too, a cape on the back stays")
	check(hand.LocalTransparencyModifier == 0 and chest.LocalTransparencyModifier == 0, "the hand and the body stay")
	SpellFX.regrow(char, "LeftArm", 0) -- a second Mend on the same limb must not start over it
	wait(0.85) -- 1.85 s: snapped straight
	do
		local ups, spots, tops = {}, {}, 0
		local upper = char:FindFirstChild("LeftUpperArm")
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, p in f:GetDescendants() do
				local weld = p.Transparency ~= 1 and p:FindFirstChild("Hold")
				if not weld then continue end
				local at = upper.CFrame:ToObjectSpace(weld.Part0.CFrame * weld.C0)
				if p.Name == "MendBand" then table.insert(ups, at.YVector.Y) if at.ZVector.Z < -0.9 then table.insert(spots, at.Position.Y) end end
				if p.Name == "MendCord" or p.Name == "MendBoneEnd" then tops = math.max(tops, at.Position.Y + math.abs(at.YVector.Y) * p.Size.Y / 2) end
			end
		end
		check(#ups == 12, "three bands of four sides, not " .. #ups)
		for _, y in ups do check(y > 0.999, "the bands lie parallel once the arm is straight: " .. y) end
		table.sort(spots)
		check(#spots == 3 and math.abs((spots[3] - spots[2]) - (spots[2] - spots[1])) < 0.06, "the gaps between the bands are even: " .. table.concat(spots, " "))
		check(tops <= upper.Size.Y / 2 - 0.1, "cords and bone stay inside the shoulder: " .. tops)
	end
	wait(2.2)
	check(not hiddenPart(char) and trim.LocalTransparencyModifier == 0 and fxParts() == 0, "a second call on the same limb leaves nothing")
	-- broken chest and hips: the bands reach round both sides and keep clear of the belt
	for _, waist in { false, true } do
		WAIST = waist
		SpellFX.mend(char, "Torso", 3) SpellFX.mend(char, "Core", 3)
		wait(1.6)
		local left, right, hips = 0, 0, 0
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, p in f:GetDescendants() do
				local weld = p.Name == "MendBand" and p.Transparency < 1 and p:FindFirstChild("Hold")
				if not weld then continue end
				if weld.C0.ZVector.X < -0.9 then left += 1 elseif weld.C0.ZVector.X > 0.9 then right += 1 end
				if weld.Part0.Name == "LowerTorso" then
					hips += 1
					check((weld.Part0.CFrame * weld.C0).Position.Y + p.Size.Y / 2 <= 2.76, "a hip band lies on the belt")
				end
			end
		end
		check(left == 8 and right == 8 and hips == 5, string.format("trunk bands round the sides: %d left, %d right, %d on the hips", left, right, hips))
		wait(2)
		check(fxParts() == 0, "trunk bands leave nothing")
	end
	WAIST = false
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
-- Many at once: InjuryFX and a Mend for everybody. Nothing may be built all in one frame, nothing may be lost, and no wound may blink out while its closing waits.
local function crowds()
	quality = 3
	check(BuildQueue.waiting() == 0, "nothing waits at the start")
	local made = 0 -- parts made or taken into view this frame
	local tagged, watch = {}, nil
	local function parts() return fxParts() end
	InjuryFX.start()
	for _ = 1, 260 do tick(1 / 60) end -- the pools fill while nothing happens
	local ready = LimbMend.pooled() + WoundPieces.pooled()
	check(ready > 100, "pools are filled ahead: " .. ready)
	for i = 1, 14 do
		local char = body(({ "bare", "garment", "plate", "leather" })[i % 4 + 1])
		for _, region in LimbData.Regions do
			char:SetAttribute("Limb_" .. region, 40) char:SetAttribute("LimbHurt_" .. region, "cut")
		end
		tagged[i] = char
		InjuryFX._track(char)
	end
	local worst, frames, before = 0, 0, parts()
	for _ = 1, 200 do
		tick(1 / 60)
		local now = parts()
		if now > before then frames += 1 end
		worst = math.max(worst, now - before)
		before = now
	end
	local all = parts()
	print(string.format("14 hurt bodies come near: %d parts over %d frames, at most %d in one", all, frames, worst))
	check(worst <= 8, "at most two regions a frame: " .. worst)
	check(BuildQueue.waiting() == 0, "and all of them come")
	-- eight heal by themselves (24 effects are the most at once): the number on the bodies never drops before the closing marks stand there
	for i = 1, 8 do local char = tagged[i] for _, region in { "Torso", "Head", "LeftArm" } do char:SetAttribute("Limb_" .. region, 100) end end
	worst, before = 0, parts()
	for _ = 1, 24 do
		tick(1 / 60)
		local now = parts()
		check(now >= all - 1, "a wound blinks out: " .. now .. " of " .. all)
		worst = math.max(worst, now - before)
		before = now
	end
	print(string.format("24 wounds close at once: at most %d parts more in one frame", worst))
	for _ = 1, 300 do tick(1 / 60) end
	-- nine healers mend every limb
	for _, char in tagged do for _, region in LimbData.Regions do char:SetAttribute("Limb_" .. region, 100) end end
	for _ = 1, 300 do tick(1 / 60) end
	check(parts() == 0, "healed bodies wear nothing: " .. parts())
	worst, before = 0, 0
	for i = 1, 9 do for _, region in { "LeftArm", "RightArm" } do SpellFX.regrow(tagged[i], region, 0) end end
	for _ = 1, 40 do
		tick(1 / 60)
		worst = math.max(worst, parts() - before)
		before = parts()
	end
	print(string.format("18 limbs mend at once: %d parts, at most %d more in one frame", before, worst))
	check(worst <= 96, "at most two limbs a frame: " .. worst)
	for _ = 1, 400 do tick(1 / 60) end
	check(parts() == 0 and next(moved) == nil, "and nothing is left")
	for _, char in tagged do check(not hiddenPart(char), "no limb stays hidden") end
	-- into the sea and out again: the marks are made anew, dry ones look as before
	do
		local char = tagged[1] -- a drawn garment
		local function shade() for _, f in workspace._kids do if f.ClassName == "Folder" then for _, p in f:GetDescendants() do if string.find(p.Name, "Edge") then return p.Color.R, p.Reflectance end end end end return 0, 0 end
		for _, other in tagged do if other ~= char then InjuryFX._untrack(other) end end
		char:SetAttribute("LimbHurt_Torso", "claw") char:SetAttribute("Limb_Torso", 40)
		for _ = 1, 90 do tick(1 / 60) end
		local dry = shade()
		char:SetAttribute("SeaSwim", true) char:SetAttribute("Swim", "under")
		for _ = 1, 90 do tick(1 / 60) end
		local under, matte = shade()
		char:SetAttribute("SeaSwim", nil) char:SetAttribute("Swim", nil)
		for _ = 1, 90 do tick(1 / 60) end
		local soaked, shine = shade()
		for _ = 1, 46 * 60 do tick(1 / 60) end
		local again, dull = shade()
		check(dry > under and under > soaked and shine > 0 and matte == 0 and again == dry and dull == 0, string.format("wet edges: dry %.2f, under %.2f, soaked %.2f, dried %.2f", dry, under, soaked, again))
		char:SetAttribute("Limb_Torso", 100)
		for _ = 1, 300 do tick(1 / 60) end
	end
	-- armour goes on, its visor up, and off again: the marks lie on what is worn, on the skin, on what is worn
	do
		local char = body("bare")
		tagged[#tagged + 1] = char
		InjuryFX._track(char)
		char:SetAttribute("LimbHurt_Torso", "blunt") char:SetAttribute("Limb_Torso", 40)
		char:SetAttribute("LimbHurt_Eyes", "blunt") char:SetAttribute("Limb_Eyes", 40)
		local host = char:FindFirstChild("UpperTorso")
		local function furthest()
			local most, count = 0, 0
			for _, f in workspace._kids do
				for _, part in f.ClassName == "Folder" and f:GetDescendants() or {} do
					local weld = part:FindFirstChild("Hold")
					if weld and weld.Part0 == host and part.Transparency < 1 or part.Name == "FxCard" and weld and weld.Part0 == host then most, count = math.max(most, -weld.C0.Position.Z - host.Size.Z / 2), count + 1 end
				end
			end
			return most, count
		end
		for _ = 1, 130 do tick(1 / 60) end
		local bare, some = furthest()
		local armour = Instance.new("Model") armour.Name = "ElysiumArmor"
		local scale = host.Size + vec(0.08, 0.08, 0.08)
		local model = Instance.new("Model") model.Name = "SteelTorso" model:SetAttribute("UnitScale", scale) model.Parent = armour
		local plate = Instance.new("MeshPart") plate.Name = "SteelTorso" plate.Size = vec(1.1, 1, 1.3) * scale plate.Transparency = 0 plate.Color = COVER.plate plate.CFrame = host.CFrame
		plate:SetAttribute("ArmorStyle", "plate") plate:SetAttribute("BodyPart", "UpperTorso") plate.Parent = model
		armour.Parent = char
		for _ = 1, 60 do tick(1 / 60) end
		local worn = furthest()
		local eyes = InjuryFX._held(char, "Eyes")
		char:SetAttribute("FaceCoverOpen", true)
		for _ = 1, 60 do tick(1 / 60) end
		check(eyes and InjuryFX._held(char, "Eyes") and InjuryFX._held(char, "Eyes") ~= eyes, "a visor swung up lays the face anew")
		armour.Parent = nil
		for _ = 1, 60 do tick(1 / 60) end
		local off = furthest()
		print(string.format("marks stand %.3f studs off the chest bare, %.3f with a breastplate on, %.3f once it is off", bare, worn, off))
		check(some > 0 and bare < 0.09 and worn > 0.1 and math.abs(off - bare) < 0.02, "marks follow armour on and off")
	end
	-- gone while waiting
	for _, char in tagged do for _, region in { "LeftArm", "RightLeg" } do SpellFX.regrow(char, region, 0) end char:SetAttribute("Limb_Torso", 40) char.Parent = nil InjuryFX._untrack(char) end
	for _ = 1, 60 do tick(1 / 60) end
	check(parts() == 0 and BuildQueue.waiting() == 0, "who leaves while waiting leaves nothing: " .. parts() .. ", " .. BuildQueue.waiting())
	InjuryFX.stop()
end
if not DUMP then
	sweep("drawings only", 3)
	install("Creature")
	sweep("without the creatures' meshes", 3)
	for _, kid in templates:GetChildren() do kid.Parent = nil end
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
	tick(1 / 30) tick(1 / 30) -- it waits its turn in BuildQueue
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
	crowds()
	print(string.format("pieces check: %d failures", fails))
elseif DUMP == "wounds" or DUMP == "creature" or DUMP == "dressed" then
	install()
	quality = 3
	local function hex(c) return string.format("[%.4f,%.4f,%.4f]", c.R, c.G, c.B) end
	local function mat(c) local p, x, y, z = c.Position, c.XVector, c.YVector, c.ZVector
		return string.format("[%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,0,%.4f,%.4f,%.4f,1]", x.X, x.Y, x.Z, y.X, y.Y, y.Z, z.X, z.Y, z.Z, p.X, p.Y, p.Z) end
	local function on(host) -- which body part it is fixed to, for surface/gaps.py
		return string.format(',"part":"%s","host":%s,"size":[%.3f,%.3f,%.3f]', host.Name, mat(host.CFrame), host.Size.X, host.Size.Y, host.Size.Z)
	end
	local function show(char, since)
		local rows = {}
		for _, f in workspace._kids do
			if f.ClassName ~= "Folder" then continue end
			for _, part in f:GetDescendants() do
				if part.Name == "FxCard" and part.Parent then -- a drawing: which cell of which sheet, for creature.html
					for _, face in part:GetChildren() do
						if face.ClassName ~= "Texture" or face.Transparency >= 1 then continue end
						for image, cell in ALL_IMAGES do
							if face.Texture == "rbxassetid://" .. SpellData.Fx.Mend.Sheets[cell[1]] and face:GetAttribute("Col") == cell[2] and face:GetAttribute("Row") == cell[3] then
								local weld = part:FindFirstChild("Hold")
								table.insert(rows, string.format('{"n":"card","img":"%s","m":%s,"s":[%.4f,%.4f,%.4f],"c":%s,"o":%.3f,"uv":[%.4f,%.4f,%.4f,%.4f]%s}', image, mat(weld.Part0.CFrame * weld.C0), part.Size.X, part.Size.Y, part.Size.Z, hex(face.Color3), 1 - face.Transparency,
									face.OffsetStudsU / face.StudsPerTileU * 4 - cell[2], part.Size.X / face.StudsPerTileU * 4, face.OffsetStudsV / face.StudsPerTileV * 4 - cell[3], part.Size.Y / face.StudsPerTileV * 4, on(weld.Part0)))
							end
						end
					end
				end
				if (part.ClassName ~= "MeshPart" and part.Name ~= "Needle") or part.Transparency >= 1 then continue end
				local weld = part:FindFirstChild("Hold")
				local at = weld.Part0.CFrame * weld.C0
				local bones = {}
				for _, b in part._kids do if b.ClassName == "Bone" then local t = b.CFrame.Rotation * b.Transform.Position table.insert(bones, string.format('"%s":[%.4f,%.4f]', b.Name, t.Y, t.Z)) end end
				local light = part:FindFirstChild("Light")
				table.insert(rows, string.format('{"n":"%s","m":%s,"s":[%.4f,%.4f,%.4f],"c":%s,"o":%.3f,"neon":%s,"mat":"%s","b":{%s},"l":%.3f,"r":%.3f%s}', part.Name, mat(at), part.Size.X, part.Size.Y, part.Size.Z, hex(part.Color), 1 - part.Transparency,
					tostring(part.Material == "Material.Neon"), part.Material, table.concat(bones, ","), light and light.Brightness or 0, part.Reflectance or 0, on(weld.Part0)))
			end
		end
		print("@" .. string.format('{"t":%.3f,"p":[%s]}', since, table.concat(rows, ",")))
	end
	if DUMP == "dressed" then
		local covers = table.clone(DRESSED)
		table.insert(covers, 1, "bare") table.insert(covers, 1, "dark")
		for _, cover in covers do
			SKIN = if cover == "dark" then Color3.fromRGB(62, 42, 34) else Color3.fromRGB(184, 128, 94)
			for _, look in { "cut2", "cut3", "pierce2", "pierce3", "claw3", "bite3", "blunt1", "blunt2", "blunt3" } do
				for seed = 5, if type(cover) == "table" then 5 else 6 do
					local char = body(if cover == "dark" then "bare" else cover)
					print(string.format('#{"cover":"%s","cause":"%s","wet":"%s"}', if type(cover) == "table" then cover.name else cover, look, if seed == 5 then "dry" else "seed" .. seed))
					local drops = {}
					for _, region in { "Head", "Torso", "LeftArm", "RightLeg", "Eyes", "Core" } do table.insert(drops, SpellFX.hold(char, region, look, seed) or function() end) end
					show(char, -1)
					for _, drop in drops do drop() end
					char.Parent = nil
				end
			end
		end
		return
	end
	if DUMP == "creature" then
		-- what claws and teeth leave, on every surface, dry and wet, open and as it closes
		local sets = {}
		for _, cause in { "claw", "bite" } do
			for _, cover in { "bare", "dark", "garment", "leather", "mail", "plate" } do table.insert(sets, { cover, cause, "dry" }) end
			for _, cover in { "bare", "garment", "leather" } do for _, wet in { "under", "soaked" } do table.insert(sets, { cover, cause, wet }) end end
		end
		for _, wet in { "dry", "under", "soaked" } do table.insert(sets, { "garment", "cut", wet }) end
		for _, set in sets do
			local cover, cause, wet = set[1], set[2], set[3]
			SKIN = if cover == "dark" then Color3.fromRGB(62, 42, 34) else Color3.fromRGB(184, 128, 94)
			local char = body(if cover == "dark" then "bare" else cover)
			SpellFX.setWet(char, if wet == "dry" then nil else wet)
			print(string.format('#{"cover":"%s","cause":"%s","wet":"%s"}', cover, cause, wet))
			local tiers = { Torso = 3, LeftArm = 2, RightLeg = 2, RightArm = 1, Head = 1 }
			local drops = {}
			for region, tier in tiers do table.insert(drops, SpellFX.hold(char, region, cause .. tier, 5)) end
			show(char, -1)
			for _, drop in drops do drop() end
			for region, tier in tiers do SpellFX.mend(char, region, cause .. tier, 0, SpellFX.holdShare(), 5) end
			strandsLand(char, 0.3)
			for i = 1, 78 do tick(1 / 30) if i % 3 == 0 then show(char, i / 30 - 0.3) end end
			for _ = 1, 30 do tick(1 / 30) end
			char.Parent = nil
		end
		return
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
					local limb = if key == "LE" then "LeftLowerArm" else "RightLowerLeg"
					local at = rest[char:FindFirstChild(limb)] * char:FindFirstChild(limb):FindFirstChildOfClass("AnimationConstraint").Attachment1.Position
					local turn = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(a[3])) * CFrame.new(-at)
					for p, frame in rest do local on = p:GetAttribute("BodyPart") or p.Name if on == limb or on == (if key == "LE" then "LeftHand" else "RightFoot") then p.CFrame = turn * frame end end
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
