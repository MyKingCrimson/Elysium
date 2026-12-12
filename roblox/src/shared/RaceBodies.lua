-- Elysium: Ringbearers — race base bodies (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "RaceBodies".
--
-- Every new character spawns on its people's preset body: its own height,
-- build, head size, skin tones and eye colour. From the player's Roblox
-- avatar only the hair is kept (GameServer -> EquipmentService fetches it);
-- clothing, faces, other accessories and body parts are all dropped.
--
-- Scale reference (world scale standard): a Human is about 5.5 studs tall
-- (1.8 m, so 1 m = 3 studs). Doors are 8 studs, so the tallest people
-- (Werewolf, about 6.3 studs) must stay under about 7 studs with hair.
--
-- The scales go straight into a HumanoidDescription. Roblox applies script-
-- set scales as given (UseAvatarSettings stays off), but the place's Avatar
-- Settings must not force one character height (Game Settings > Avatar >
-- Scale: leave "scale to a fixed height" off), or every people would end up
-- the same size.

local RaceBodies = {}

---------------------------------------------------------------------------
-- CONFIG: tune here
---------------------------------------------------------------------------
RaceBodies.CFG = {
	-- 1.0 body height scale ~ 5.5 studs with the default blocky R15 body
	StudsPerHeightScale = 5.5,
	-- the face drawn on every body (the avatar's face is dropped)
	EyeSize = Vector3.new(0.16, 0.2, 0.06), -- fraction of the head's size
	EyeSpacing = 0.21, -- fraction of the head's width from the centre
	EyeHeight = 0.06, -- fraction of the head's height above the centre
	BrowColor = Color3.fromHex("#2a211a"),
	FaceDepth = 0.48, -- how far forward the face sits (0.5 = the head's front edge)
	-- hair: which accessory types from the avatar count as hair
	HairTypes = { "Hair" },
}

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- The peoples' bodies. Order matches RaceData.Order.
--   scale: HumanoidDescription scales (Height, Width, Depth, Head,
--          BodyType 0-1 = blocky to realistic, Proportion 0-1 = wide to slender)
--   skins: the swatches offered at character creation (first = default)
--   eyes:  eye colour; browDrop tilts the brows (werewolf scowl)
---------------------------------------------------------------------------
RaceBodies.Races = {
	Human = {
		scale = { Height = 1.0, Width = 1.0, Depth = 1.0, Head = 1.0, BodyType = 0.0, Proportion = 0.0 },
		skins = {
			{ name = "Fair", color = hex("#f1d3b8") },
			{ name = "Light", color = hex("#e2b48f") },
			{ name = "Olive", color = hex("#c79a6e") },
			{ name = "Tan", color = hex("#a87650") },
			{ name = "Brown", color = hex("#7c5233") },
			{ name = "Deep", color = hex("#4e321f") },
		},
		eyes = hex("#3b2a1e"),
		build = "Medium height, even build",
	},
	Dwarf = {
		scale = { Height = 0.8, Width = 1.25, Depth = 1.2, Head = 1.1, BodyType = 0.0, Proportion = 0.0 },
		skins = {
			{ name = "Ruddy", color = hex("#e0a98a") },
			{ name = "Weathered", color = hex("#c58f6c") },
			{ name = "Copper", color = hex("#a86a45") },
			{ name = "Umber", color = hex("#7a4c30") },
			{ name = "Stone", color = hex("#9a8f86") },
		},
		eyes = hex("#1e1712"),
		build = "Short and broad, a head under a Human",
	},
	Vampire = {
		scale = { Height = 1.05, Width = 0.88, Depth = 0.9, Head = 0.97, BodyType = 0.25, Proportion = 0.6 },
		skins = {
			{ name = "Bone", color = hex("#efe6dc") },
			{ name = "Ashen", color = hex("#d8d2cf") },
			{ name = "Grave", color = hex("#c3c0c6") },
			{ name = "Dusk", color = hex("#a49a9c") },
			{ name = "Nightborn", color = hex("#6e6264") },
		},
		eyes = hex("#b3221e"),
		build = "Tall and slender",
	},
	Werewolf = {
		scale = { Height = 1.14, Width = 1.12, Depth = 1.1, Head = 1.0, BodyType = 0.5, Proportion = 0.15 },
		skins = {
			{ name = "Weathered", color = hex("#d7a983") },
			{ name = "Tanned", color = hex("#b07a52") },
			{ name = "Bark", color = hex("#8a5a3a") },
			{ name = "Peat", color = hex("#5e3e29") },
			{ name = "Frost", color = hex("#d9cbbd") },
		},
		eyes = hex("#d8a028"),
		browDrop = 12,
		build = "The tallest people, heavy-shouldered",
	},
}

function RaceBodies.get(raceId)
	return RaceBodies.Races[raceId] or RaceBodies.Races.Human
end

-- Height in studs, for UI ("about 6.3 studs / 2.1 m")
function RaceBodies.heightStuds(raceId)
	return RaceBodies.get(raceId).scale.Height * RaceBodies.CFG.StudsPerHeightScale
end

function RaceBodies.skinColor(raceId, skinIndex)
	local r = RaceBodies.get(raceId)
	local s = r.skins[skinIndex or 1] or r.skins[1]
	return s.color
end

-- A look table as saved on the character: { skin = index, hideHair = bool|nil }
function RaceBodies.cleanLook(raceId, look)
	local r = RaceBodies.get(raceId)
	local out = { skin = 1 }
	if type(look) == "table" then
		local s = tonumber(look.skin)
		if s and s == math.floor(s) and s >= 1 and s <= #r.skins then out.skin = s end
		if type(look.hideHair) == "boolean" then out.hideHair = look.hideHair end
	end
	return out
end

---------------------------------------------------------------------------
-- HumanoidDescription for a body. hair = list of accessory specs from the
-- player's avatar ({ AssetId=, AccessoryType=, IsLayered=, Order=, ... },
-- as HumanoidDescription:GetAccessories returns them), already filtered to hair.
---------------------------------------------------------------------------
function RaceBodies.describe(raceId, look, hair)
	local r = RaceBodies.get(raceId)
	local skin = RaceBodies.skinColor(raceId, look and look.skin)
	local d = Instance.new("HumanoidDescription")
	-- default blocky body parts, no clothing, no face (one is drawn instead)
	for _, prop in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face",
		"Shirt", "Pants", "GraphicTShirt" }) do
		d[prop] = 0
	end
	for _, prop in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		d[prop] = skin
	end
	d.HeightScale = r.scale.Height
	d.WidthScale = r.scale.Width
	d.DepthScale = r.scale.Depth
	d.HeadScale = r.scale.Head
	d.BodyTypeScale = r.scale.BodyType
	d.ProportionScale = r.scale.Proportion
	pcall(function() d.UseAvatarSettings = false end)
	if hair and #hair > 0 then
		local ok = pcall(function() d:SetAccessories(hair, true) end)
		if not ok then
			-- older API: rigid hair only
			local ids = {}
			for _, a in ipairs(hair) do
				if not a.IsLayered then table.insert(ids, tostring(a.AssetId)) end
			end
			d.HairAccessory = table.concat(ids, ",")
		end
	end
	return d
end

-- Keep only the hair from an avatar's description.
function RaceBodies.hairFrom(avatarDescription)
	local out = {}
	if not avatarDescription then return out end
	local ok, list = pcall(function() return avatarDescription:GetAccessories(true) end)
	if ok and list then
		for _, a in ipairs(list) do
			local t = a.AccessoryType
			local name = typeof(t) == "EnumItem" and t.Name or tostring(t)
			if table.find(RaceBodies.CFG.HairTypes, name) then table.insert(out, a) end
		end
	else
		for id in string.gmatch(avatarDescription.HairAccessory or "", "%d+") do
			table.insert(out, { AssetId = tonumber(id), AccessoryType = Enum.AccessoryType.Hair, IsLayered = false })
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Decorate a spawned body (server on the real character, client on a
-- preview clone): skin colour on every part, the drawn face, and nothing
-- else from the avatar. Safe to call again (it replaces what it made).
---------------------------------------------------------------------------
local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}
RaceBodies.BodyParts = BODY_PARTS

local function weldTo(part, target, offset)
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.CFrame = target.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = part
	w.Parent = part
	part.Parent = target.Parent and target.Parent:FindFirstChild("ElysiumFace") or target
end

function RaceBodies.decorate(char, raceId, look)
	local r = RaceBodies.get(raceId)
	local skin = RaceBodies.skinColor(raceId, look and look.skin)
	for _, name in ipairs(BODY_PARTS) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then p.Color = skin end
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end
	-- the avatar's face decal goes
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") and d.Name:lower() == "face" then d:Destroy() end
	end
	local old = char:FindFirstChild("ElysiumFace")
	if old then old:Destroy() end
	local face = Instance.new("Model")
	face.Name = "ElysiumFace"
	face.Parent = char
	local C = RaceBodies.CFG
	local s = head.Size
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name = side < 0 and "EyeL" or "EyeR"
		eye.Size = Vector3.new(s.X * C.EyeSize.X, s.Y * C.EyeSize.Y, s.Z * C.EyeSize.Z)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = r.eyes
		eye.TopSurface = Enum.SurfaceType.Smooth
		eye.BottomSurface = Enum.SurfaceType.Smooth
		eye:SetAttribute("BodyRegion", "Eyes")
		weldTo(eye, head, CFrame.new(side * s.X * C.EyeSpacing, s.Y * C.EyeHeight, -s.Z * C.FaceDepth))
		local brow = Instance.new("Part")
		brow.Name = side < 0 and "BrowL" or "BrowR"
		brow.Size = Vector3.new(s.X * 0.22, s.Y * 0.05, s.Z * 0.05)
		brow.Material = Enum.Material.SmoothPlastic
		brow.Color = C.BrowColor
		weldTo(brow, head, CFrame.new(side * s.X * C.EyeSpacing, s.Y * (C.EyeHeight + 0.17), -s.Z * (C.FaceDepth - 0.005))
			* CFrame.Angles(0, 0, math.rad(side * (r.browDrop or 0))))
	end
end

return RaceBodies
