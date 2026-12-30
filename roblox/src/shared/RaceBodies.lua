--!strict
-- Elysium: Ringbearers. Race base bodies (shared: server on real characters, client on previews).
-- Depends on: RaceLookData (generated race data), RaceAssetIds (face image ids), RaceTorsoData, ReplicatedStorage.RaceParts
--   (MeshParts for race parts and the female torso, imported from roblox/assets/races/parts and bodies). RaceData holds names and blurbs.
-- API: get, heightStuds, skinColor, cleanLook, rollFace, describe, hairFrom, decorate, partFrame, setCovered, sunk, BodyParts, Races,
--   FaceStyles, FaceById, GradeWeights, FaceExtras, ExtraColors, CFG.
--
-- Every people is the blocky R15 body with the STANDARD Roblox head, so the player's own Roblox hair
-- sits as it does on their avatar (owner's rule, Dec 14). From the avatar only the hair is kept.
-- A people is told apart by its scales, skin range, a stack of face decals (markings, brows, iris and
-- the undyed face over them), and mesh race parts (ears, horns, tusks, tails, fur, grafts, branches).
-- Missing face images or meshes never break a body: it falls back to the old drawn eyes and simply
-- leaves out a part whose mesh is not in the place yet.
--
-- Scale reference: a Human is about 5.5 studs tall (1 m = 3 studs). Doors are 8 studs. The place's
-- Avatar Settings must not force one character height, or every people would be the same size.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local DATA = require(ReplicatedStorage:WaitForChild("RaceLookData")) :: any
local SUNK = require(ReplicatedStorage:WaitForChild("RaceTorsoData")) :: any
local IDS = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any

local RaceBodies = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
RaceBodies.CFG = {
	StudsPerHeightScale = 5.5, -- 1.0 body height scale with the blocky R15 body
	HairTypes = { "Hair" }, -- avatar accessory types that count as hair
	PartsFolder = "RaceParts", -- ReplicatedStorage folder of race part MeshParts
	PartsModel = "ElysiumRaceParts", -- model under the character holding the welded parts
	FacePrefix = "ElysiumFace_", -- face decals on the head are named this plus the layer
	HeadRefHeight = 1.2, -- head height the part meshes were made for
	-- order of the face decals, bottom to top (ZIndex)
	FaceOrder = { "Marks", "Brows", "Iris", "Face", "Extra1", "Extra2" },
	MaxExtras = 2, -- face extras (scars, paint, piercings) a player may pick
	-- shared with gear (ArmorVisuals, cloth): race-part slots a full helm hides (attribute
	-- HideUnderHelm on each part), and slots cloth drapes over (CollectionService tag)
	HideUnderHelm = { Ears = true, Horns = true, Circlet = true, Graft = true, Growth = true, Ruff = true },
	-- what setCovered can cover: forearms, slots hidden by some armour only (tusks: masks over the mouth; ruff:
	-- collars and shoulder caps), Tail (changes its pose)
	-- and Torso (a chest piece: the body under it takes the shape armour is fitted to)
	CoverKeys = { "LeftLowerArm", "RightLowerArm", "Tusks", "Ruff", "Tail", "Torso", "OpenCap", "OpenCrown", "Graft" },
	-- slots that stay in sight although the helmet hides the hair, and the cover key that says so:
	-- OpenCap = the ears are free, OpenCrown = nothing stands where the horns grow
	ShowUnderOpenCap = { Ears = "OpenCap", Horns = "OpenCrown", Growth = "OpenCrown", Graft = "OpenCrown" },
	HideWhenCovered = { Tusks = true, Ruff = true },
	FormAttr = "ElysiumForm", -- on the character: slots with form = "Beast" show only while it holds that name
	ClothColliderSlots = { Tail = true },
	-- parts on a limb hide while armour covers that body part (attribute HideUnder on each part);
	-- setCovered leaves a character attribute, this plus the body part, so rebuilt parts follow it
	CoveredAttr = "ElysiumCovered_",
	ArmRefSize = Vector3.new(1, 1.05, 1), -- the forearm the arm parts were made for
	BeardLayer = "Race2_Dwarf_Marks", -- the painted beard: never on a female body
	-- the Dec 22 import landed half a turn round; applied about each mesh's own centre
	MeshTurn = CFrame.Angles(0, math.pi, 0),
	ClothColliderTag = "ClothCollider",
	HeadCoveredAttr = "ElysiumHeadCovered", -- character attribute set by ArmorVisuals
	-- Since Roblox's dynamic head migration, Head = 0 spawns a dynamic MeshPart head with a baked
	-- face, and decals on it follow its UV atlas. The drawn faces need the classic head, so a
	-- classic-shaped shell (SpecialMesh Head) is welded over it and the dynamic head is hidden.
	HeadShell = {
		Name = "ElysiumHeadShell",
		Holder = "ElysiumHead", -- [ElysiumHead] a model around it: the engine stretches loose parts right under a scaled body when it enters the world
		MeshScale = 1.2, -- classic head mesh scale that draws a head HeadRefHeight studs tall
		PartSize = Vector3.new(2, 1, 1), -- classic head part box at that scale
	},
	-- Invisible eye targets over the drawn eyes, so the body X-ray menu can still pick and light
	-- the Eyes region (it reads parts with BodyRegion = "Eyes" in the ElysiumFace model).
	-- Fractions of the visible head size, measured from the face images (eye centres at 32% and
	-- 68% across, just under the middle; eye about 18% x 10%).
	EyeTargets = {
		Across = 0.181,
		Up = -0.015,
		Depth = 0.46,
		Size = Vector3.new(0.18, 0.1, 0.04),
	},
	-- Male and Female have the same size, joints and hits (owner's rule, Dec 22); torso = the meshes in PartsFolder
	-- that give the female body its shape (Body_Female_UpperTorso and so on; a short, broad people has a wider waist). Saved by id.
	BodyTypes = {
		{ id = "Male", name = "Male" },
		{ id = "Female", name = "Female", torso = "Body_Female_", torsoFor = { Dwarf = "Body_FemaleStout_", Werewolf = "Body_FemaleBroad_" } },
	},
	DefaultBodyType = "Male",
	TorsoAttr = "ElysiumTorso", -- character attribute: name start of the torso meshes this body wears
	TorsoParts = { "UpperTorso", "LowerTorso" },
	MetalChannels = { gold = true, iron = true },
	-- face styles are rolled (Gakuran-style), never picked: grade weights come from RaceLookData
	FaceRerolls = 5, -- rerolls a player gets while making a character (the first roll is free)
	FaceImagePrefix = "Face2_", -- pictures of a rolled face: Face2_<face id>_<layer name>
	ExtraImagePrefix = "Extra2_",
	DeepSuffix = "_deep", -- the darker-lined face picture, for skins with deep = true
	-- brows (and fur, beard) are darkened in steps until they stand out from the skin
	BrowContrast = 1.45,
	BrowStep = 0.05,
	BrowDarkest = 0.3,
	-- [ElysiumFaceGuard] FaceGuard (client) shows the first of these that is not the own face while a picture does not load
	StandInFaces = { "Steady", "Gentle" },
	StandInAttr = "StandIn", -- + layer: picture id
	StandInColorAttr = "StandInColor", -- + layer: its dye
	FaceTag = "ElysiumDrawnFace", -- [ElysiumFaceBake] on every drawn head, for FaceBake and FaceGuard
	LitEye = 235 / 255, -- faces with lit = true lift the eye colour until its strongest channel is this
	-- fallback face (old drawn eyes and brows) while the face images are not uploaded
	Fallback = {
		EyeSize = Vector3.new(0.16, 0.2, 0.06), -- fraction of the head's size
		EyeSpacing = 0.21,
		EyeHeight = 0.06,
		FaceDepth = 0.48,
	},
}
local CFG = RaceBodies.CFG

---------------------------------------------------------------------------
-- Races: the generated data, plus the old fields callers read (scale, skins, build, eyes)
---------------------------------------------------------------------------
RaceBodies.FaceStyles = DATA.FaceStyles :: { any } -- { id, name, grade, ownEyes?, noIris?, lit? }
RaceBodies.GradeWeights = DATA.GradeWeights :: { [string]: number } -- roll weight per grade
RaceBodies.FaceExtras = DATA.FaceExtras :: { any } -- { id, name, dyed? }, picked freely
RaceBodies.ExtraColors = DATA.ExtraColors :: { any } -- { name, color }
RaceBodies.FaceById = {} :: { [string]: any }
for _, st in ipairs(RaceBodies.FaceStyles) do RaceBodies.FaceById[st.id] = st end
local bodyById: { [string]: any } = {}
for _, bt in ipairs(CFG.BodyTypes) do bodyById[bt.id] = bt end
local extraIds: { [string]: boolean } = {}
for _, e in ipairs(RaceBodies.FaceExtras) do extraIds[e.id] = true end
RaceBodies.Races = {} :: { [string]: any }
for id, r in pairs(DATA.Races) do
	local view = table.clone(r)
	view.eyeColor = r.eyes[1].color
	RaceBodies.Races[id] = view
end

function RaceBodies.get(raceId: string?): any
	return RaceBodies.Races[raceId or "Human"] or RaceBodies.Races.Human
end

-- Height in studs, for UI ("about 6.3 studs / 2.1 m")
function RaceBodies.heightStuds(raceId: string?): number
	return RaceBodies.get(raceId).scale.Height * CFG.StudsPerHeightScale
end

local function pick(list: { any }?, index: number?): Color3?
	if not list or #list == 0 then return nil end
	local e = list[index or 1] or list[1]
	return e.color
end

function RaceBodies.skinColor(raceId: string?, skinIndex: number?): Color3
	return pick(RaceBodies.get(raceId).skins, skinIndex) :: Color3
end

---------------------------------------------------------------------------
-- Look: what the player chose, saved on the character. Ids and numbers only.
--   skin, eye, brow, mark, part: palette indices (1 = default)
--   face: face style id (saved by id, so new styles never shift old saves); only the server
--     sets it (rollFace). extras: up to CFG.MaxExtras { id = extra id, color = ExtraColors index }
--   marks: false hides the markings; body: body type id. Numbers are the builds of before Dec 22 (Lean, Regular,
--     Large), which are gone: those characters keep the standard body
--   parts: shape index per race-part slot (0 = off, only for optional slots; missing = the slot's default)
--   hideHair: helmet rule override (EquipmentService)
---------------------------------------------------------------------------
local function index(v: any, max: number, default: number, allowZero: boolean?): number
	local n = tonumber(v)
	if n and n == math.floor(n) and n <= max and (n >= 1 or (allowZero and n == 0)) then return n end
	return default
end

local function defaultFace(r: any): string
	return RaceBodies.FaceById[r.face] and r.face or RaceBodies.FaceStyles[1].id
end

-- trusted: true for looks the server stored or rolled itself. A client's face is never trusted:
-- it becomes the people's default face, and the server puts its own roll in afterwards.
function RaceBodies.cleanLook(raceId: string?, look: any, trusted: boolean?): any
	local r = RaceBodies.get(raceId)
	local raw = type(look) == "table" and look or {}
	local face = (trusted and type(raw.face) == "string" and RaceBodies.FaceById[raw.face]) and raw.face or defaultFace(r)
	local out: any = {
		face = face,
		skin = index(raw.skin, #r.skins, 1),
		eye = index(raw.eye, #r.eyes, 1),
		brow = index(raw.brow, #r.brows, 1),
		mark = index(raw.mark, #r.marks, 1),
		part = index(raw.part, r.partDyes and #r.partDyes or 1, 1),
		body = if type(raw.body) == "string" and bodyById[raw.body] then raw.body else CFG.DefaultBodyType,
		parts = {},
	}
	if raw.marks == false then out.marks = false end
	local rawParts = type(raw.parts) == "table" and raw.parts or {}
	for i, slot in ipairs(r.slots or {}) do
		out.parts[i] = index(rawParts[i], #slot.shapes, slot.default or 1, slot.optional == true)
	end
	if type(raw.hideHair) == "boolean" then out.hideHair = raw.hideHair end
	out.extras = {}
	if type(raw.extras) == "table" then
		for i = 1, CFG.MaxExtras do
			local e = raw.extras[i]
			if type(e) == "table" and type(e.id) == "string" and extraIds[e.id] then
				table.insert(out.extras, { id = e.id, color = index(e.color, #RaceBodies.ExtraColors, 1) })
			end
		end
	end
	return out
end

-- Server only: roll a face style. Each grade has a weight (GradeWeights), split evenly between
-- the styles of that grade. rng: a Random (tests pass their own). Returns a face style id.
function RaceBodies.rollFace(rng: Random?): string
	local roll = rng or Random.new()
	local total = 0
	local byGrade: { [string]: { string } } = {}
	for _, st in ipairs(RaceBodies.FaceStyles) do
		if not byGrade[st.grade] then
			byGrade[st.grade] = {}
			total += RaceBodies.GradeWeights[st.grade] or 0
		end
		table.insert(byGrade[st.grade], st.id)
	end
	local at = roll:NextNumber() * total
	for grade, list in pairs(byGrade) do
		at -= RaceBodies.GradeWeights[grade] or 0
		if at < 0 then return list[roll:NextInteger(1, #list)] end
	end
	return RaceBodies.FaceStyles[1].id
end

---------------------------------------------------------------------------
-- HumanoidDescription for a body. hair = accessory specs from the player's avatar, already
-- filtered to hair (hairFrom). Head = 0 keeps the standard Roblox head.
---------------------------------------------------------------------------
function RaceBodies.describe(raceId: string?, look: any, hair: { any }?): HumanoidDescription
	local r = RaceBodies.get(raceId)
	local l = RaceBodies.cleanLook(raceId, look, true) -- shows a stored look as it is
	local skin = RaceBodies.skinColor(raceId, l.skin)
	local d = Instance.new("HumanoidDescription")
	for _, prop in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face", "Shirt", "Pants", "GraphicTShirt" }) do
		(d :: any)[prop] = 0
	end
	for _, prop in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		(d :: any)[prop] = skin
	end
	d.HeightScale = r.scale.Height
	d.WidthScale = r.scale.Width
	d.DepthScale = r.scale.Depth
	d.HeadScale = r.scale.Head
	d.BodyTypeScale = r.scale.BodyType
	d.ProportionScale = r.scale.Proportion
	pcall(function() (d :: any).UseAvatarSettings = false end)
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
function RaceBodies.hairFrom(avatarDescription: HumanoidDescription?): { any }
	local out = {}
	if not avatarDescription then return out end
	local ok, list = pcall(function() return avatarDescription:GetAccessories(true) end)
	if ok and list then
		for _, a in ipairs(list) do
			local t = a.AccessoryType
			local name = typeof(t) == "EnumItem" and t.Name or tostring(t)
			if table.find(CFG.HairTypes, name) then table.insert(out, a) end
		end
	else
		for id in string.gmatch(avatarDescription.HairAccessory or "", "%d+") do
			table.insert(out, { AssetId = tonumber(id), AccessoryType = Enum.AccessoryType.Hair, IsLayered = false })
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Decorate a spawned body: skin colour, face decals, race parts. Safe to call again:
-- it replaces what it made.
---------------------------------------------------------------------------
local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}
RaceBodies.BodyParts = BODY_PARTS

local function quiet(p: BasePart)
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
end

local function weld(p: BasePart, target: BasePart, cf: CFrame, parent: Instance)
	quiet(p)
	p.CFrame = cf
	local w = Instance.new("Weld") -- [ElysiumHead] fixed offset: a WeldConstraint takes its offset later, when the rig has already moved the head
	w.Part0, w.Part1, w.C0 = target, p, target.CFrame:ToObjectSpace(cf)
	w.Parent = p
	p.Parent = parent
end

local function clearFace(head: BasePart, char: Model)
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") and (d.Name:lower() == "face" or d.Name:sub(1, #CFG.FacePrefix) == CFG.FacePrefix) then d:Destroy() end
	end
	for _, name in ipairs({ "ElysiumFace", CFG.HeadShell.Holder, CFG.HeadShell.Name }) do
		local old = char:FindFirstChild(name)
		if old then old:Destroy() end
	end
	if head:IsA("MeshPart") then head.Transparency = 0 end -- faceSurface hides it again
end

-- The surface the face is drawn on: the head itself when it is classic, else a classic shell
-- welded over the dynamic head (which is hidden; its hair attachments still carry the hair).
local function faceSurface(char: Model, head: BasePart, skin: Color3): BasePart
	if not head:IsA("MeshPart") then return head end
	local H = CFG.HeadShell
	local s = head.Size.Y / CFG.HeadRefHeight
	local shell = Instance.new("Part")
	shell.Name = H.Name
	shell.Size = H.PartSize * s
	shell.Color = skin
	shell.Material = Enum.Material.SmoothPlastic
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.one * H.MeshScale -- [ElysiumHead] a Head mesh grows with its part already; times s drew it s twice
	mesh.Parent = shell
	local holder = Instance.new("Model") -- [ElysiumHead]
	holder.Name = H.Holder
	weld(shell, head, head.CFrame, holder)
	shell.CastShadow = true
	holder.Parent = char
	head.Transparency = 1
	head.TextureID = "" -- the baked dynamic face would show through X-ray views
	for _, d in ipairs(head:GetChildren()) do
		if d:IsA("Decal") then d:Destroy() end
	end
	return shell
end

-- invisible eye targets over the drawn eyes (see CFG.EyeTargets)
local function eyeTargets(char: Model, surface: BasePart, r: any, l: any)
	local E = CFG.EyeTargets
	local face = Instance.new("Model")
	face.Name = "ElysiumFace"
	face.Parent = char
	local d = surface.Size.Y * (surface == char:FindFirstChild("Head") and 1 or CFG.HeadShell.MeshScale)
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name = side < 0 and "EyeL" or "EyeR"
		eye.Size = E.Size * d
		eye.Transparency = 1
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = pick(r.eyes, l.eye) :: Color3
		eye:SetAttribute("BodyRegion", "Eyes")
		weld(eye, surface, surface.CFrame * CFrame.new(side * E.Across * d, E.Up * d, -E.Depth * d), face)
	end
end

local function luminance(c: Color3): number
	local function linear(v: number): number
		return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * linear(c.R) + 0.7152 * linear(c.G) + 0.0722 * linear(c.B)
end

-- A brow close to the skin colour vanishes on the face, so it is darkened until it shows.
local function browColor(r: any, l: any): Color3
	local brow = pick(r.brows, l.brow) :: Color3
	local skin = luminance(pick(r.skins, l.skin) :: Color3)
	local k = 1
	local out = brow
	while k > CFG.BrowDarkest do
		out = Color3.new(brow.R * k, brow.G * k, brow.B * k)
		local b = luminance(out)
		if (math.max(b, skin) + 0.05) / (math.min(b, skin) + 0.05) >= CFG.BrowContrast then break end
		k -= CFG.BrowStep
	end
	return out
end

local function eyeColor(r: any, l: any): Color3
	local eye = pick(r.eyes, l.eye) :: Color3
	if not RaceBodies.FaceById[l.face].lit then return eye end
	local k = math.max(1, CFG.LitEye / math.max(eye.R, eye.G, eye.B, 0.01))
	return Color3.new(math.min(1, eye.R * k), math.min(1, eye.G * k), math.min(1, eye.B * k))
end

-- the tint of a face layer from the look
local function layerColor(r: any, l: any, tint: string?): Color3
	if tint == "eye" then return eyeColor(r, l) end
	if tint == "brow" then return browColor(r, l) end
	if tint == "mark" then return pick(r.marks, l.mark) :: Color3 end
	return Color3.new(1, 1, 1)
end

-- The image name of a layer. A style layer names a picture of the rolled face; faces with eyes of
-- their own use f.own, and dark skins the deep-toned picture.
local function imageName(r: any, l: any, f: any): string
	if not f.style then return f.name end
	local st = RaceBodies.FaceById[l.face]
	local name = CFG.FaceImagePrefix .. st.id .. "_" .. ((st.ownEyes and f.own) or f.name)
	local skin = r.skins[l.skin] or r.skins[1]
	return if f.toned and skin.deep then name .. CFG.DeepSuffix else name
end

-- the asset id of a picture (0 = not uploaded); some names share one picture
local function imageId(name: string): number
	return IDS.Faces[DATA.ImageAlias[name] or name] or 0
end

-- the layers a look shows
local function shown(f: any, l: any): boolean
	if f.layer == "Iris" and RaceBodies.FaceById[l.face].noIris then return false end
	if f.name == CFG.BeardLayer and l.body == "Female" then return false end
	return not (f.layer == "Marks" and l.marks == false)
end

local function hasImages(r: any, l: any): boolean
	for _, f in ipairs(r.faces or {}) do
		if f.layer ~= "Marks" and shown(f, l) and imageId(imageName(r, l, f)) == 0 then return false end -- a face is whole without its markings
	end
	for _, e in ipairs(l.extras or {}) do
		if imageId(CFG.ExtraImagePrefix .. e.id) == 0 then return false end
	end
	return r.faces ~= nil and #r.faces > 0
end

local function faceDecal(head: BasePart, layer: string, image: string, color: Color3)
	local d = Instance.new("Decal")
	d.Name = CFG.FacePrefix .. layer
	d.Face = Enum.NormalId.Front
	d.Texture = "rbxassetid://" .. tostring(imageId(image))
	d.Color3 = color
	d.ZIndex = table.find(CFG.FaceOrder, layer) or #CFG.FaceOrder
	d.Parent = head
end

local function faceDecals(head: BasePart, r: any, l: any)
	for _, f in ipairs(r.faces) do
		if shown(f, l) and imageId(imageName(r, l, f)) ~= 0 then faceDecal(head, f.layer, imageName(r, l, f), layerColor(r, l, f.tint)) end
	end
end

-- the picked extras: one Decal each, above the face, dyed from ExtraColors
local function extraDecals(head: BasePart, l: any)
	for i, e in ipairs(l.extras or {}) do
		local color = (RaceBodies.ExtraColors[e.color] or RaceBodies.ExtraColors[1]).color
		faceDecal(head, "Extra" .. i, CFG.ExtraImagePrefix .. e.id, color)
	end
end

-- [ElysiumFaceGuard] writes the stand-in face on the head, so that a client can show it without knowing the look
local function standInFace(head: BasePart, r: any, l: any)
	local other = table.clone(l)
	other.face = if l.face == CFG.StandInFaces[1] then CFG.StandInFaces[2] else CFG.StandInFaces[1]
	for _, f in ipairs(r.faces) do
		local id = if f.style then imageId(imageName(r, other, f)) else 0
		if id ~= 0 then
			head:SetAttribute(CFG.StandInAttr .. f.layer, id)
			head:SetAttribute(CFG.StandInColorAttr .. f.layer, layerColor(r, other, f.tint))
		end
	end
end

-- The old face: two eye parts and two brow parts, used until the images are uploaded
local function fallbackFace(char: Model, head: BasePart, r: any, l: any)
	local face = Instance.new("Model")
	face.Name = "ElysiumFace"
	face.Parent = char
	local F, s = CFG.Fallback, head.Size
	for _, side in ipairs({ -1, 1 }) do
		local eye = Instance.new("Part")
		eye.Name = side < 0 and "EyeL" or "EyeR"
		eye.Size = Vector3.new(s.X * F.EyeSize.X, s.Y * F.EyeSize.Y, s.Z * F.EyeSize.Z)
		eye.Material = Enum.Material.SmoothPlastic
		eye.Color = pick(r.eyes, l.eye) :: Color3
		eye:SetAttribute("BodyRegion", "Eyes")
		weld(eye, head, head.CFrame * CFrame.new(side * s.X * F.EyeSpacing, s.Y * F.EyeHeight, -s.Z * F.FaceDepth), face)
		local brow = Instance.new("Part")
		brow.Name = side < 0 and "BrowL" or "BrowR"
		brow.Size = Vector3.new(s.X * 0.22, s.Y * 0.05, s.Z * 0.05)
		brow.Material = Enum.Material.SmoothPlastic
		brow.Color = pick(r.brows, l.brow) :: Color3
		weld(brow, head, head.CFrame * CFrame.new(side * s.X * F.EyeSpacing, s.Y * (F.EyeHeight + 0.17), -s.Z * (F.FaceDepth - 0.005)), face)
	end
end

-- The dye of a mesh; its vertex colours shade it (dark roots, ear hollows, horn rings).
local function channelColor(r: any, l: any, skin: Color3, channel: string): Color3
	if channel == "skin" then return skin end
	if channel == "hair" then return pick(r.brows, l.brow) :: Color3 end
	if channel == "part" then return pick(r.partDyes, l.part) or skin end
	return DATA.Fixed[channel] or Color3.new(1, 1, 1)
end

local function bodyHeightScale(char: Model): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	local v = hum and hum:FindFirstChild("BodyHeightScale")
	return (v and v:IsA("NumberValue")) and v.Value or 1
end

-- Where the parts of a slot sit on this body: the frame their offsets count from, the scale of sizes and
-- offsets, and the body part they are welded to. on = the forearm, for slots on the arms. Nil while that
-- body part is not there (yet).
function RaceBodies.partFrame(char: Model, slot: any, on: string?): (CFrame?, Vector3?, BasePart?)
	local waist = slot.anchor == "Waist"
	local limb = if waist then "LowerTorso" elseif slot.anchor == "Head" then "Head" else on or "LeftLowerArm"
	local body = char:FindFirstChild(limb)
	if not (body and body:IsA("BasePart")) then return nil end
	if waist then
		return body.CFrame * CFrame.new(0, -body.Size.Y / 2, body.Size.Z / 2), Vector3.one * bodyHeightScale(char), body
	elseif limb == "Head" then
		return body.CFrame, Vector3.one * (body.Size.Y / CFG.HeadRefHeight), body
	end
	return body.CFrame, body.Size / CFG.ArmRefSize, body
end

-- Is this race part under a helmet or under armour?
local function isCovered(char: Model, p: Instance): boolean
	if p:GetAttribute("UnderFaceItem") == true then return true end -- a face item is worn over it
	if p:GetAttribute("HideUnderHelm") == true and char:GetAttribute(CFG.HeadCoveredAttr) == true then
		local key = CFG.ShowUnderOpenCap[p:GetAttribute("RaceSlot")]
		if not (key and char:GetAttribute(CFG.CoveredAttr .. key) == true) then return true end
	end
	local under = p:GetAttribute("HideUnder")
	return under ~= nil and char:GetAttribute(CFG.CoveredAttr .. under) == true
end

-- The other pose of a race part, by mesh name: open <-> hanging under a cape or coat skirt.
local OTHER_POSE: { [string]: { slot: any, mesh: any, covered: boolean } } = {}
for _, r in DATA.Races :: any do
	for _, slot in r.slots or {} do
		for _, shape in slot.shapes do
			for i, hung in shape.covered or {} do
				if hung.name == shape.meshes[i].name then continue end -- this channel looks the same in both
				OTHER_POSE[shape.meshes[i].name] = { slot = slot, mesh = hung, covered = true }
				OTHER_POSE[hung.name] = { slot = slot, mesh = shape.meshes[i], covered = false }
			end
		end
	end
end

local function template(name: string): BasePart?
	local folder = ReplicatedStorage:FindFirstChild(CFG.PartsFolder)
	local t = folder and folder:FindFirstChild(name)
	return if t and t:IsA("BasePart") then t else nil
end

local function racePart(char: Model, slot: any, m: any, source: BasePart, color: Color3, holder: Instance)
	local base, scale, body = RaceBodies.partFrame(char, slot, m.on)
	if not (base and scale and body) then return end
	local p = source:Clone()
	p.Size = Vector3.new(m.size[1], m.size[2], m.size[3]) * scale
	p.Color = color
	p.Material = CFG.MetalChannels[m.channel] and Enum.Material.Metal or Enum.Material.SmoothPlastic
	p:SetAttribute("RaceSlot", slot.slot)
	p:SetAttribute("HideUnderHelm", CFG.HideUnderHelm[slot.slot] == true)
	p:SetAttribute("HideUnder", m.on or (if CFG.HideWhenCovered[slot.slot] then slot.slot else nil))
	p.Transparency = if isCovered(char, p) then 1 else 0
	if CFG.ClothColliderSlots[slot.slot] then CollectionService:AddTag(p, CFG.ClothColliderTag) end
	weld(p, body, base * CFrame.new(Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * scale) * CFG.MeshTurn, holder)
end

-- Give the torso the shape of the body type. The parts keep their size, joints and attachments, so armour, wounds
-- and hits find the same body, and drawn clothes fit: the meshes carry the classic clothing layout. A mesh that is
-- not in the place leaves the standard torso. There is no way back on the same body: build a new one for Male.
-- Under a chest piece (Torso covered) every people has the one shape the armour is fitted to.
local FITTED: { [string]: string } = {} -- a people's own cut -> the cut armour is made for
for _, bt in ipairs(CFG.BodyTypes) do
	for _, own in bt.torsoFor or {} do FITTED[own] = bt.torso end
end

local torsoMesh: { [string]: string } = {} -- MeshId -> name of the torso mesh, filled as they are met

local function shapeTorso(char: Model)
	local prefix = char:GetAttribute(CFG.TorsoAttr)
	if type(prefix) ~= "string" then return end
	if char:GetAttribute(CFG.CoveredAttr .. "Torso") == true then prefix = FITTED[prefix] or prefix end
	for _, name in ipairs(CFG.TorsoParts) do
		local p, source = char:FindFirstChild(name), template(prefix .. name)
		if not (p and p:IsA("MeshPart") and source and source:IsA("MeshPart")) or p.MeshId == source.MeshId then continue end
		local size = p.Size
		local ok, why = pcall(p.ApplyMesh, p, source)
		if not ok then warn("[RaceBodies] " .. name .. " keeps its shape: " .. tostring(why)) end
		p.Size = size
	end
end

-- How far the surface you see lies inside the box of a body part, in studs; 0 for every part that is a plain box.
-- face: "Front", "Back", "Left" or "Right". x, y: shares of that face from its middle, -0.5 to 0.5; y goes up, x along
-- the part's X, on the Left and Right along its Z (so the back is positive). Read from the part's own mesh, so it also
-- works for NPCs, dummies and copies.
function RaceBodies.sunk(part: BasePart, face: string, x: number, y: number): number
	if not (part:IsA("MeshPart") and table.find(CFG.TorsoParts, part.Name)) then return 0 end
	local mesh = part.MeshId
	local name = torsoMesh[mesh]
	if not name then
		for known in SUNK do
			local t = template(known)
			if t and t:IsA("MeshPart") and t.MeshId == mesh then
				name = known
				torsoMesh[mesh] = known
				break
			end
		end
		if not name then return 0 end
	end
	local side = face == "Left" or face == "Right"
	local rows = SUNK[name][if side then "Side" else face]
	local function at(row: { number }): number
		local c = math.clamp(x + 0.5, 0, 1) * (#row - 1) + 1
		local i = math.min(math.floor(c), #row - 1)
		return row[i] + (row[i + 1] - row[i]) * (c - i)
	end
	local r = math.clamp(y + 0.5, 0, 1) * (#rows - 1) + 1
	local i = math.min(math.floor(r), #rows - 1)
	local low = at(rows[i])
	return (low + (at(rows[i + 1]) - low) * (r - i)) * (if side then part.Size.X else part.Size.Z)
end

-- Tell a body what armour covers now ({ LeftLowerArm = true, RightLowerArm = true, Tail = true }; what is left out is
-- open). Race parts on covered forearms hide, Tusks and Ruff hide those slots. Tail = a cape or coat skirt hangs over it: a tail with a second pose
-- changes to it, as a new part in the same slot. OpenCap = the helmet leaves the ears free, OpenCrown the
-- horns. Call it after
-- ElysiumHeadCovered is set. Graft = a brow band or brim lies over the antler's temple brace: its lower end goes.
function RaceBodies.setCovered(char: Model, covered: { [string]: boolean })
	for _, name in ipairs(CFG.CoverKeys) do
		char:SetAttribute(CFG.CoveredAttr .. name, covered[name] == true)
	end
	shapeTorso(char)
	local holder = char:FindFirstChild(CFG.PartsModel)
	if not holder then return end
	for _, p in ipairs(holder:GetChildren()) do
		if not p:IsA("BasePart") then continue end
		if p:GetAttribute("HideUnder") or p:GetAttribute("HideUnderHelm") then p.Transparency = if isCovered(char, p) then 1 else 0 end
		local other = OTHER_POSE[p.Name]
		if other and other.covered == (covered[other.slot.slot] == true) then
			local t = template(other.mesh.name)
			if t then
				racePart(char, other.slot, other.mesh, t, p.Color, holder)
				p:Destroy()
			end
		end
	end
end

local function raceParts(char: Model, r: any, l: any, skin: Color3)
	local old = char:FindFirstChild(CFG.PartsModel)
	if old then old:Destroy() end
	if not (ReplicatedStorage:FindFirstChild(CFG.PartsFolder) and r.slots and #r.slots > 0) then return end
	local holder = Instance.new("Model")
	holder.Name = CFG.PartsModel
	holder.Parent = char
	for i, slot in ipairs(r.slots) do
		if slot.form and slot.form ~= char:GetAttribute(CFG.FormAttr) then continue end -- a werewolf's wolf parts wait for its beast form
		local shape = slot.shapes[l.parts[i]]
		local hung = shape and shape.covered and char:GetAttribute(CFG.CoveredAttr .. slot.slot) == true
		for j, m in ipairs(shape and (if hung then shape.covered else shape.meshes) or {}) do
			local t = template(m.name)
			if hung and not t then -- the second pose is not in the place yet
				m = shape.meshes[j]
				t = template(m.name)
			end
			if t then racePart(char, slot, m, t, channelColor(r, l, skin, m.channel), holder) end
		end
	end
end

function RaceBodies.decorate(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	local l = RaceBodies.cleanLook(raceId, look, true) -- shows a stored look as it is
	local skin = RaceBodies.skinColor(raceId, l.skin)
	for _, name in ipairs(BODY_PARTS) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then p.Color = skin end
	end
	local bt = bodyById[l.body]
	char:SetAttribute(CFG.TorsoAttr, (bt.torsoFor and bt.torsoFor[raceId or ""]) or bt.torso)
	shapeTorso(char)
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end
	clearFace(head, char)
	if hasImages(r, l) then
		local surface = faceSurface(char, head, skin)
		faceDecals(surface, r, l)
		extraDecals(surface, l)
		standInFace(surface, r, l) -- [ElysiumFaceGuard]
		CollectionService:AddTag(surface, CFG.FaceTag) -- [ElysiumFaceBake]
		eyeTargets(char, surface, r, l)
	else
		fallbackFace(char, head, r, l)
	end
	raceParts(char, r, l, skin)
end

return RaceBodies
