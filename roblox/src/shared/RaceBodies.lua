--!strict
-- Elysium: Ringbearers. Race base bodies (shared: server on real characters, client on previews).
-- Depends on: RaceLookData (generated race data), RaceAssetIds (face image ids), ReplicatedStorage.RaceParts
--   (MeshParts for race parts, imported from roblox/assets/races/parts). RaceData holds names and blurbs.
-- API: get, heightStuds, skinColor, cleanLook, rollFace, describe, hairFrom, decorate, BodyParts, Races,
--   FaceStyles, FaceById, GradeWeights, FaceExtras, ExtraColors, CFG.
--
-- Every people is the blocky R15 body with the STANDARD Roblox head, so the player's own Roblox hair
-- sits as it does on their avatar (owner's rule, Dec 14). From the avatar only the hair is kept.
-- A people is told apart by its scales, skin range, a stack of face decals (shade, markings, brows,
-- eyes, mouth), each dyed from the look, and small mesh race parts (ears, horns, tusks, tails...).
-- Missing face images or meshes never break a body: it falls back to the old drawn eyes and simply
-- leaves out a part whose mesh is not in the place yet.
--
-- Scale reference: a Human is about 5.5 studs tall (1 m = 3 studs). Doors are 8 studs. The place's
-- Avatar Settings must not force one character height, or every people would be the same size.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local DATA = require(ReplicatedStorage:WaitForChild("RaceLookData")) :: any
local IDS = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any
local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) :: any -- [ElysiumHair]
local HAIRVIS = require(ReplicatedStorage:WaitForChild("HairVisuals")) :: any -- [ElysiumHair]
local FACEITEMS = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any -- [ElysiumFace]
local FACEVIS = require(ReplicatedStorage:WaitForChild("FaceItemVisuals")) :: any -- [ElysiumFace]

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
	FaceOrder = { "Shade", "MarksUnder", "Brows", "Whites", "Iris", "Shine", "Mouth", "MarksOver", "Extra1", "Extra2" },
	MaxExtras = 2, -- face extras (scars, paint, piercings) a player may pick
	-- shared with gear (ArmorVisuals, cloth): race-part slots a full helm hides (attribute
	-- HideUnderHelm on each part), and slots cloth drapes over (CollectionService tag)
	HideUnderHelm = { Ears = true, Horns = true, Circlet = true, Graft = true, Growth = true },
	ClothColliderSlots = { Tail = true },
	-- Head parts that sit where a player's Roblox hair sits grow by this much while the body wears
	-- hair, so horns and antlers still show above a big hairstyle (seen buried at 1.0 in Play).
	HairClearance = { Horns = 1.35, Graft = 1.2, Growth = 1.2 },
	-- Studio's OBJ importer turned the race meshes half a circle about Y (ram horns curled
	-- forward in Play); every race mesh is turned back by this about its own centre.
	MeshTurn = CFrame.Angles(0, math.pi, 0),
	-- The ear designs swept their tips forward. The imported ear meshes are already mirrored
	-- front to back, so they skip MeshTurn and are mirrored about the ear root (z, head units)
	-- instead; beads and gems hanging at the root keep their place.
	EarMirror = {
		Shapes = { Ears_Long = true, Ears_Droop = true, Ears_Orc = true },
		RootZ = 0.06,
		KeepChannels = { bead = true, gem = true },
	},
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
	-- Fractions of the visible head size, measured from the face images (eye centres at 31% and
	-- 69% across, 45% down; eye 14% x 6.4%).
	EyeTargets = {
		Across = 0.1875,
		Up = 0.053,
		Depth = 0.46,
		Size = Vector3.new(0.14, 0.07, 0.04),
	},
	-- body types on top of each people's own scale
	BodyTypes = {
		{ name = "Lean", width = -0.08, depth = -0.06 },
		{ name = "Regular", width = 0, depth = 0 },
		{ name = "Large", width = 0.1, depth = 0.08 },
	},
	DefaultBodyType = 2,
	-- part channels: how dark the "dark" variants are, how pale fur tips are
	DarkenBy = 0.22,
	TipLighten = 0.6,
	MetalChannels = { gold = true, iron = true },
	-- face styles are rolled (Gakuran-style), never picked: grade weights come from RaceLookData
	FaceRerolls = 5, -- rerolls a player gets while making a character (the first roll is free)
	FaceImagePrefix = "Face_", -- shared face style images are named Face_<style id>_<layer name>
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
RaceBodies.FaceStyles = DATA.FaceStyles :: { any } -- { id, name, grade, eyes?, share? }
RaceBodies.GradeWeights = DATA.GradeWeights :: { [string]: number } -- roll weight per grade
RaceBodies.FaceExtras = DATA.FaceExtras :: { any } -- { id, name }, picked freely
RaceBodies.ExtraColors = DATA.ExtraColors :: { any } -- { name, color }
RaceBodies.FaceById = {} :: { [string]: any }
for _, st in ipairs(RaceBodies.FaceStyles) do RaceBodies.FaceById[st.id] = st end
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
--   marks: false hides the markings; body: body type index
--   parts: shape index per race-part slot (0 = off, only for optional slots)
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
		body = index(raw.body, #CFG.BodyTypes, CFG.DefaultBodyType),
		parts = {},
	}
	if raw.marks == false then out.marks = false end
	local rawParts = type(raw.parts) == "table" and raw.parts or {}
	for i, slot in ipairs(r.slots or {}) do
		out.parts[i] = index(rawParts[i], #slot.shapes, 1, slot.optional == true)
	end
	if type(raw.hideHair) == "boolean" then out.hideHair = raw.hideHair end
	-- [ElysiumHair] hair: a HairData style id, "Bald", or nil for the avatar's own hair; hairDye: HairData.Dyes index
	if HAIR.isStyle(raw.hair) then out.hair = raw.hair end
	out.hairDye = index(raw.hairDye, #HAIR.Dyes, HAIR.MATCH_BROWS)
	FACEITEMS.clean(raw, out, #HAIR.Dyes, trusted) -- [ElysiumFace] beard, beardDye, wears, earned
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
	local bt = CFG.BodyTypes[l.body]
	local d = Instance.new("HumanoidDescription")
	for _, prop in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Face", "Shirt", "Pants", "GraphicTShirt" }) do
		(d :: any)[prop] = 0
	end
	for _, prop in ipairs({ "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }) do
		(d :: any)[prop] = skin
	end
	d.HeightScale = r.scale.Height
	d.WidthScale = r.scale.Width + bt.width
	d.DepthScale = r.scale.Depth + bt.depth
	d.HeadScale = r.scale.Head
	d.BodyTypeScale = r.scale.BodyType
	d.ProportionScale = r.scale.Proportion
	pcall(function() (d :: any).UseAvatarSettings = false end)
	if hair and #hair > 0 and not l.hair then -- [ElysiumHair] a modelled style replaces the avatar's hair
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

-- the tint of a face layer from the look
local function layerColor(r: any, l: any, tint: string?): Color3
	if tint == "eye" then return pick(r.eyes, l.eye) :: Color3 end
	if tint == "brow" then return pick(r.brows, l.brow) :: Color3 end
	if tint == "mark" then return pick(r.marks, l.mark) :: Color3 end
	if tint == "lip" then return r.lip or Color3.new(1, 1, 1) end
	return Color3.new(1, 1, 1)
end

-- the image name of a layer: a face style layer names the shared image of the chosen style.
-- Special eyes replace the people's pupil; brows and mouth may be the base style's (share).
local function imageName(f: any, l: any): string
	if not f.style then return f.name end
	local st = RaceBodies.FaceById[l.face]
	local name = f.name
	if st.eyes and f.layer == "Iris" then name = "Iris_" .. st.eyes end
	if st.eyes and f.layer == "Whites" then name = "Whites" end
	local id = (st.share and (f.layer == "Brows" or f.layer == "Mouth")) and st.share or st.id
	return CFG.FaceImagePrefix .. id .. "_" .. name
end

-- the layers a look shows: eye whites of a people without them only come with special eyes
local function shown(f: any, l: any): boolean
	if l.beard and f.name == "Race2_Dwarf_Marks" then return false end -- [ElysiumFace] a modelled beard replaces the painted one
	if f.eyesOnly and not RaceBodies.FaceById[l.face].eyes then return false end
	local isMark = f.layer == "MarksUnder" or f.layer == "MarksOver"
	return not (isMark and l.marks == false)
end

local function hasImages(r: any, l: any): boolean
	for _, f in ipairs(r.faces or {}) do
		if shown(f, l) and (IDS.Faces[imageName(f, l)] or 0) == 0 then return false end
	end
	for _, e in ipairs(l.extras or {}) do
		if (IDS.Faces["Extra_" .. e.id] or 0) == 0 then return false end
	end
	return r.faces ~= nil and #r.faces > 0
end

local function faceDecals(head: BasePart, r: any, l: any)
	for _, f in ipairs(r.faces) do
		if shown(f, l) then
			local d = Instance.new("Decal")
			d.Name = CFG.FacePrefix .. f.layer
			d.Face = Enum.NormalId.Front
			d.Texture = "rbxassetid://" .. tostring(IDS.Faces[imageName(f, l)])
			d.Color3 = layerColor(r, l, f.tint)
			d.ZIndex = table.find(CFG.FaceOrder, f.layer) or 1
			d.Parent = head
		end
	end
end

-- the picked extras: one Decal each, above the face, dyed from ExtraColors
local function extraDecals(head: BasePart, l: any)
	for i, e in ipairs(l.extras or {}) do
		local d = Instance.new("Decal")
		d.Name = CFG.FacePrefix .. "Extra" .. i
		d.Face = Enum.NormalId.Front
		d.Texture = "rbxassetid://" .. tostring(IDS.Faces["Extra_" .. e.id])
		d.Color3 = (RaceBodies.ExtraColors[e.color] or RaceBodies.ExtraColors[1]).color
		d.ZIndex = table.find(CFG.FaceOrder, "Extra" .. i) or #CFG.FaceOrder
		d.Parent = head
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

local function channelColor(r: any, l: any, skin: Color3, channel: string): Color3
	local black, white = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
	local dye = pick(r.partDyes, l.part) or skin
	local fur = pick(r.brows, l.brow) :: Color3
	if channel == "skin" then return skin end
	if channel == "skinDark" then return skin:Lerp(black, CFG.DarkenBy) end
	if channel == "hair" then return fur end
	if channel == "hairTip" then return fur:Lerp(white, CFG.TipLighten) end
	if channel == "part" then return dye end
	if channel == "partDark" then return dye:Lerp(black, CFG.DarkenBy) end
	return DATA.Fixed[channel] or white
end

local function bodyHeightScale(char: Model): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	local v = hum and hum:FindFirstChild("BodyHeightScale")
	return (v and v:IsA("NumberValue")) and v.Value or 1
end

-- does the body wear Roblox hair (the avatar's hair accessories)?
local function wearsHair(char: Model): boolean
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") then
			local ok, t = pcall(function() return (acc :: any).AccessoryType end)
			if ok and t == Enum.AccessoryType.Hair then return true end
		end
	end
	return false
end

local function raceParts(char: Model, r: any, l: any, skin: Color3)
	local old = char:FindFirstChild(CFG.PartsModel)
	if old then old:Destroy() end
	local folder = ReplicatedStorage:FindFirstChild(CFG.PartsFolder)
	local head = char:FindFirstChild("Head") :: BasePart?
	local waist = char:FindFirstChild("LowerTorso") :: BasePart?
	if not (folder and r.slots and #r.slots > 0) then return end
	local hair = wearsHair(char)
	local holder = Instance.new("Model")
	holder.Name = CFG.PartsModel
	holder.Parent = char
	for i, slot in ipairs(r.slots) do
		local shape = slot.shapes[l.parts[i] or 1]
		local anchor = slot.anchor == "Waist" and waist or head
		if shape and anchor then
			local scale, base
			if slot.anchor == "Waist" then
				scale = bodyHeightScale(char)
				base = anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, anchor.Size.Z / 2)
			else
				scale = anchor.Size.Y / CFG.HeadRefHeight * (hair and CFG.HairClearance[slot.slot] or 1)
				base = anchor.CFrame
			end
			local mirror = CFG.EarMirror.Shapes[shape.shape] == true
			for _, m in ipairs(shape.meshes) do
				local oz, turn = m.offset[3], CFG.MeshTurn
				if mirror and not CFG.EarMirror.KeepChannels[m.channel] then
					oz, turn = 2 * CFG.EarMirror.RootZ - oz, CFrame.identity
				end
				local template = folder:FindFirstChild(m.name)
				if template and template:IsA("BasePart") then
					local p = template:Clone()
					p.Size = Vector3.new(m.size[1], m.size[2], m.size[3]) * scale
					p.Color = channelColor(r, l, skin, m.channel)
					p.Material = CFG.MetalChannels[m.channel] and Enum.Material.Metal or Enum.Material.SmoothPlastic
					p:SetAttribute("RaceSlot", slot.slot)
					p:SetAttribute("HideUnderHelm", CFG.HideUnderHelm[slot.slot] == true)
					-- ArmorVisuals sets ElysiumHeadCovered under hoods and helms; rebuilt parts follow it
					if CFG.HideUnderHelm[slot.slot] and char:GetAttribute(CFG.HeadCoveredAttr) == true then p.Transparency = 1 end
					if CFG.ClothColliderSlots[slot.slot] then CollectionService:AddTag(p, CFG.ClothColliderTag) end
					weld(p, anchor, base * CFrame.new(Vector3.new(m.offset[1], m.offset[2], oz) * scale) * turn, holder)
				end
			end
		end
	end
end

-- [ElysiumFace] The beard and face items of a look, on a body that is already decorated.
function RaceBodies.wearFace(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	FACEVIS.wear(char, look, HAIR.dye(look.beardDye, pick(r.brows, look.brow) :: Color3), RaceBodies.skinColor(raceId, look.skin))
end

function RaceBodies.decorate(char: Model, raceId: string?, look: any)
	local r = RaceBodies.get(raceId)
	local l = RaceBodies.cleanLook(raceId, look, true) -- shows a stored look as it is
	local skin = RaceBodies.skinColor(raceId, l.skin)
	for _, name in ipairs(BODY_PARTS) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then p.Color = skin end
	end
	local head = char:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then return end
	clearFace(head, char)
	if hasImages(r, l) then
		local surface = faceSurface(char, head, skin)
		faceDecals(surface, r, l)
		extraDecals(surface, l)
		eyeTargets(char, surface, r, l)
	else
		fallbackFace(char, head, r, l)
	end
	HAIRVIS.clear(char) -- [ElysiumHair]
	if l.hair then
		HAIRVIS.dropAvatarHair(char)
		HAIRVIS.wear(char, l.hair, HAIR.dye(l.hairDye, pick(r.brows, l.brow) :: Color3), skin)
	end
	raceParts(char, r, l, skin)
	RaceBodies.wearFace(char, raceId, l) -- [ElysiumFace]
end

return RaceBodies
