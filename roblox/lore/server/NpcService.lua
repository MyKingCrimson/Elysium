--!strict
-- Purpose: puts the lore NPCs, townsfolk, quest objects and quest fights into the world. NPCs stand on their
--   people's body (RaceBodies) and are dressed like players (ArmorVisuals: drawn underarmour, armour, cloth).
--   Also runs the scene and foe checks, and the F2 admin hook ServerStorage.LoreAdmin.
-- Dependencies: LoreRegistry, LoreConditions, LoreCore, LoreConfig; RaceBodies, ArmorVisuals, EquipmentData;
--   QuestService, DialogueService; CombatServer's ServerStorage.SpawnDummy (quest foes); Workspace.ElysiumMap.Locations.
-- Public API: start(), spawnAt(id, position) -> Model? (admin), placePosition(placeId) -> Vector3?, activeFoes().
--   Tags: LoreNpc (attributes SpawnId, NpcName, NpcRole, Barks, Talks), LoreObject (ObjectId), LoreFoe (FoeId; WalksIn when it comes from afar).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Lore = game:GetService("ServerStorage"):WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Conditions = require(Lore:WaitForChild("LoreConditions")) :: any
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local RaceBodies = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any
local RaceAssetIds = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any
local ArmorVisuals = require(ReplicatedStorage:WaitForChild("ArmorVisuals")) :: any
local ItemModels = require(ReplicatedStorage:WaitForChild("ItemModels")) :: any
local EquipmentData = require(ReplicatedStorage:WaitForChild("EquipmentData")) :: any
local BodyCloth = require(ReplicatedStorage:WaitForChild("BodyCloth")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any
local Dialogue = require(ServerScriptService:WaitForChild("DialogueService")) :: any
local Life = require(ServerScriptService:WaitForChild("LifeService")) :: any
local Hair = require(Lore:WaitForChild("NpcHair")) :: any
local HairData = require(ReplicatedStorage:WaitForChild("HairData")) :: any

local N = {}
local CFG = Config.Npc
local WCFG = Config.World

local reg: any = nil
local folder: Folder
local placeCache: { [string]: Vector3 } = {}
local exactPlace: { [string]: boolean } = {} -- places the map marks itself, by place id
local posts: { [string]: CFrame } = {}
local built: { [string]: Model | BasePart } = {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------------------------------------------------------
-- Where things stand
---------------------------------------------------------------------------------------------------------------------
local function groundAt(pos: Vector3, exact: boolean?, rayUp: number?): Vector3
	local ignore: { Instance } = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, rayUp or (exact and CFG.ExactRayUp) or CFG.GroundRayUp, 0), Vector3.new(0, -CFG.GroundRayDown, 0), groundParams)
	return hit and hit.Position or pos
end

local function anchorPosition(name: string): Vector3?
	local map = workspace:FindFirstChild("ElysiumMap")
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then
		return nil
	end
	if m:IsA("BasePart") then
		return m.Position
	end
	if m:IsA("Model") then
		return m:GetPivot().Position
	end
	return nil
end

-- Is the village still the one with the hill over its marker (Config.Npc.Interim)?
local function oldVillage(): boolean
	local map = workspace:FindFirstChild("ElysiumMap")
	local villages = map and map:FindFirstChild("RemakeVillages")
	local village = villages and villages:FindFirstChild(CFG.Interim.Village)
	return village ~= nil and village:FindFirstChild(CFG.Interim.Part) ~= nil
end

-- Which places the map marks itself: conditions `marked` / `notMarked` read it.
local function readMarks()
	local new = false
	for id in pairs(reg.places) do
		if not reg.marked[id] and anchorPosition(id) then
			reg.marked[id], new = true, true
		end
	end
	if new then
		for _, player in ipairs(Players:GetPlayers()) do
			Quests.push(player) -- what they see may change over with it
		end
	end
end

-- A place's position, cached once found: the marker named like the place id itself ("hearthholm.crypt") when the map
-- has one, else a town marker + offset. nil while the map has neither.
function N.placePosition(placeId: string): Vector3?
	if placeCache[placeId] then
		return placeCache[placeId]
	end
	local place = reg.places[placeId]
	if not place then
		return nil
	end
	local spot = anchorPosition(placeId)
	if spot then
		placeCache[placeId], exactPlace[placeId] = spot, true
		return spot
	end
	local spare = oldVillage() and CFG.Interim.Places[placeId]
	if spare then
		local pos = Vector3.new(spare[1], spare[2], spare[3])
		placeCache[placeId], exactPlace[placeId] = pos, true
		return pos
	end
	for _, name in ipairs(place.anchors) do
		local p = anchorPosition(name)
		if p then
			local o = place.offset
			local pos = p + Vector3.new(o[1], o[2], o[3])
			placeCache[placeId] = pos
			return pos
		end
	end
	return nil
end

-- A post stands an NPC on the bottom face of its part, facing the part's front. NpcId may be the spawn id ("smith")
-- or one word of the NPC's name ("brannock"), any case: the map names people, the data names roles.
local function addPost(part: Instance)
	local id = part:GetAttribute("NpcId")
	if type(id) == "string" and part:IsA("BasePart") then
		posts[string.lower(id)] = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
	end
end

local function readPosts()
	for _, part in ipairs(CollectionService:GetTagged(CFG.PostTag)) do
		addPost(part)
	end
end

local function postFor(id: string): CFrame?
	local s = reg and reg.spawns[id]
	if s and s.post == false then
		return nil
	end
	local direct = posts[string.lower(id)]
	if direct then
		return direct
	end
	for word in string.gmatch(string.lower(s and s.name or ""), "%a+") do
		if posts[word] then
			return posts[word]
		end
	end
	return nil
end

-- The CFrame an entry stands at: its NpcPost if the map has one, else place + offset on the ground.
local function standAt(id: string, placeId: string, offset: { number }, yaw: number?): CFrame?
	local post = postFor(id)
	if post then
		local nudge = oldVillage() and CFG.Interim.Nudge[id]
		local at = post.Position + (if nudge then Vector3.new(nudge[1], nudge[2], nudge[3]) else Vector3.zero)
		return post.Rotation + groundAt(at, true, CFG.PostRayUp)
	end
	local base = N.placePosition(placeId)
	if not base then
		return nil
	end
	local pos = groundAt(base + Vector3.new(offset[1], 0, offset[3]), exactPlace[placeId])
	return CFrame.new(pos + Vector3.new(0, offset[2], 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

-- Where townsfolk stand while daily life is switched off.
local function restAt(name: string): CFrame?
	local cf = Life.spot(name)
	return cf and cf.Rotation + groundAt(cf.Position, true) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Building a dressed rig
---------------------------------------------------------------------------------------------------------------------
local DRAWN_LEG = 6.5 -- a leg of the figure long cloth is drawn for, in heights of its lower torso (models/items/mannequin.py)
local SLIM = Vector3.new(0.88, 1, 0.86) -- how much of the standard waist the female body has, across and from front to back (RaceTorsoData, the lower torso's top row)
local SLIM_BACK = 0.02 -- and how far its middle lies behind the standard one, in depths of the lower torso
local HEM_AIR = 0.12 -- how far a hem stays above the ground, in the same measure

local function hashOf(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	return h
end

local function equipmentFor(outfitId: string): any
	local eq = EquipmentData.newEquipment()
	for slotId in pairs(eq) do
		if slotId ~= "Ring1" then
			eq[slotId] = false
		end
	end
	local outfit = reg.outfits[outfitId] or {}
	for slot, itemId in pairs(outfit) do
		local def = EquipmentData.Items[itemId]
		if def and eq[slot] ~= nil then
			eq[slot] = { id = itemId }
		elseif not def then
			warn(string.format("NpcService: outfit %s names %s, which is not in EquipmentData (slot left empty)", outfitId, itemId))
		end
	end
	return eq
end

-- Dresses a body like a player, without the Ringbearer's ring: only players wear one, and ArmorVisuals always adds it.
local function dress(rig: Model, eq: any, look: any)
	ArmorVisuals.apply(rig, eq, look)
	local worn = rig:FindFirstChild(ArmorVisuals.CFG.ModelName)
	for _, name in ipairs({ "Ring1", "Ring1Gem" }) do
		local p = worn and worn:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
end

local function quiet(hum: Humanoid)
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	pcall(function()
		(hum :: any).EvaluateStateMachine = false
	end)
end

-- The hair of an NPC: its own look.hair (a HairData style, false = bald), else one from its people's pool by its id.
local function hairStyleFor(id: string, race: string, look: any): string
	local named = look and look.hair
	if type(named) == "string" and HairData.isStyle(named) then
		return named
	end
	local pool = Hair.pools[race] or Hair.pools.default
	if named == false or #pool == 0 then
		return HairData.BALD
	end
	return pool[hashOf(id .. ":hair") % #pool + 1]
end

-- An NPC owns every face item its data names (players earn theirs).
local function npcLook(race: string, look: any): any
	local raw = table.clone(look or {})
	raw.earned = raw.wears
	return RaceBodies.cleanLook(race, raw, true)
end

-- Puts every limb where its joints hold it. Outside the world no joint moves a limb, so a tall or short body still has
-- its feet at an average person's height: what is fastened there would slip as soon as the body enters the world.
local function assemble(rig: Model)
	local joints: { [BasePart]: { { part: BasePart, rel: CFrame } } } = {}
	local function join(a: Instance?, b: Instance?, rel: CFrame)
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			joints[a] = joints[a] or {}
			table.insert(joints[a], { part = b, rel = rel })
			joints[b] = joints[b] or {}
			table.insert(joints[b], { part = a, rel = rel:Inverse() })
		end
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") then
			join(d.Part0, d.Part1, d.C0 * d.C1:Inverse())
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			join(d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame * d.Attachment1.CFrame:Inverse())
		end
	end
	local root = rig:FindFirstChild("HumanoidRootPart")
	local open: { BasePart } = if root and root:IsA("BasePart") then { root } else {}
	local done: { [BasePart]: boolean } = {}
	for _, first in ipairs(open) do
		done[first] = true
	end
	while #open > 0 do
		local part = table.remove(open) :: BasePart
		for _, j in ipairs(joints[part] or {}) do
			if not done[j.part] then
				done[j.part] = true
				j.part.CFrame = part.CFrame * j.rel
				table.insert(open, j.part)
			end
		end
	end
end

local function rigFrom(desc: HumanoidDescription): (boolean, any)
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	if ok and rig then
		assemble(rig)
	end
	return ok and rig ~= nil, rig
end

-- A long skirt hangs on a Weld the client may turn (Locomotion.skirt), and its wearer takes shorter steps.
local function loosenSkirt(rig: Model, model: Model, part: BasePart)
	model.Name = "NpcSkirt"
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			local rest = part.CFrame:ToObjectSpace(mesh.CFrame)
			for _, fixed in ipairs(mesh:GetChildren()) do
				if fixed:IsA("JointInstance") or fixed:IsA("WeldConstraint") then
					fixed:Destroy()
				end
			end
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1, weld.C0 = "SkirtWeld", part, mesh, rest
			weld:SetAttribute("Rest", rest)
			weld.Parent = mesh
		end
	end
	rig:SetAttribute("LongSkirt", true)
end

-- Skirts and aprons are drawn for a figure with longer legs than a character has: shortened from the top, so the hem
-- keeps its place on the leg and never sinks into the ground.
local function hem(rig: Model, model: Model, part: BasePart)
	local foot = rig:FindFirstChild("LeftFoot") :: BasePart?
	if part.Name ~= "LowerTorso" or not foot then
		return
	end
	local function height(p: BasePart): number
		return part.CFrame:PointToObjectSpace(p.Position).Y
	end
	local ground = height(foot) - foot.Size.Y / 2
	local share = math.min((-part.Size.Y / 2 - ground) / (part.Size.Y * DRAWN_LEG), 1)
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			local top = height(mesh) + mesh.Size.Y / 2
			local long = math.min(mesh.Size.Y * share, top - ground - part.Size.Y * HEM_AIR)
			mesh.CFrame += part.CFrame.UpVector * ((mesh.Size.Y - long) / 2)
			mesh.Size = Vector3.new(mesh.Size.X, long, mesh.Size.Z)
		end
	end
end

-- Belts and aprons are cut for the standard torso; round the slimmer waist of the female body (RaceTorsoData) they are drawn in, or they stand off it like a hoop.
local function snug(rig: Model, piece: any, model: Model, part: BasePart)
	if piece.skirt or part.Name ~= "LowerTorso" or not rig:GetAttribute(RaceBodies.CFG.TorsoAttr) then
		return
	end
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			-- a mesh lies square to the body, at most half a turn round: its x stays x and its z stays z
			local own = part.CFrame:ToObjectSpace(mesh.CFrame)
			mesh.Size *= SLIM
			mesh.CFrame = part.CFrame * (CFrame.new(own.Position * SLIM + Vector3.new(0, 0, part.Size.Z * SLIM_BACK)) * own.Rotation)
		end
	end
end

-- Cloth in another shade than it was painted: the factor of the piece on its own colours.
local function shade(piece: any, model: Model)
	for _, d in ipairs(if piece.tint then model:GetDescendants() else {}) do
		if d:IsA("SurfaceAppearance") then
			d.Color = piece.tint
		end
	end
end

-- The same cloth cut for legs that sit or work: unseen until LifeShow takes one instead of the straight one.
local function hangCuts(rig: Model, piece: any, part: BasePart)
	for _, cut in ipairs(piece.cuts or {}) do
		local name = piece.model .. "_" .. cut
		local model = ItemModels.available(name) and ItemModels.wear(name, part) or nil
		if model then
			snug(rig, piece, model, part)
			shade(piece, model)
			model.Name = "NpcGear"
			model:SetAttribute("Cut", cut)
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then d.Transparency = 1 end
			end
			model.Parent = rig
		end
	end
end

-- Hangs somebody's own pieces (NpcOutfits.gear) on their body, over what they wear.
local function hangGear(rig: Model, id: string)
	for _, piece in ipairs(reg.gear[id] or {}) do
		local part = rig:FindFirstChild(piece.part)
		local ok, model = pcall(function()
			return part and ItemModels.available(piece.model) and ItemModels.wear(piece.model, part) or nil
		end)
		if ok and model then
			model.Name = "NpcGear"
			if piece.part == "Head" then -- a hat's shadow would paint the face and the hands two skins
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") then d.CastShadow = false end
				end
			end
			if piece.skirt or piece.apron then
				hem(rig, model, part)
			end
			snug(rig, piece, model, part)
			shade(piece, model)
			if piece.cuts then
				model:SetAttribute("Cut", "") -- the straight cut
				hangCuts(rig, piece, part)
			end
			model.Parent = rig
			if piece.skirt then
				loosenSkirt(rig, model, part)
			elseif piece.apron then
				rig:SetAttribute("LongSkirt", true)
			end
		elseif not ok then
			warn("NpcService: gear " .. piece.model .. " failed on " .. id .. ": " .. tostring(model))
		end
	end
end

-- A named person's look: what NpcOutfits.people fixes wins over the spawn's own look.
local function personLook(id: string, worldLook: any): (any, any)
	local person = reg.people[id] or {}
	local look = table.clone(worldLook or {})
	for key, value in pairs(person) do
		look[key] = value
	end
	if reg.gear[id] and reg.people[id] then
		look.body = nil -- the named people's pieces are cut for the standard torso; on the slimmer one straps and cords would float
	end
	return person, look
end

-- Draws a townsperson's own shirt and trousers (NpcOutfits.drawn) in place of the outfit's, as far as the pictures are uploaded.
-- Without trousers of their own, ordinary people get plain cloth (NpcOutfits.plain) instead of the quilted hose of the outfit;
-- a shirt that is not uploaded yet is stood in for by one of the game's own (NpcOutfits.spare).
local function drawOwn(rig: Model, id: string, outfitId: string)
	local own = reg.drawn[id] or {}
	local sheets = ReplicatedStorage:FindFirstChild("OutfitSheets") -- [sheet name] = asset id
	local ids = if sheets and sheets:IsA("ModuleScript") then require(sheets) :: any else {}
	local function sheetOf(name: string?): number?
		return if name then BodyCloth.CFG.Sheets[name] or ids[name] else nil
	end
	local lower = own
	local plain = reg.plain
	if plain.legs and not sheetOf(own.legs) then
		local ordinary = plain.outfits[outfitId] and hashOf(id .. ":legs") % plain.common + 1
		lower = plain.legs[plain.who[id] or ordinary or 0] or own
	end
	local shirt, shirtDye = own.shirt, own.shirtDye
	local spare = if shirt and not sheetOf(shirt) then reg.spare[shirt] else nil
	if spare then
		shirt, shirtDye = spare.sheet, shirtDye or spare.dye
	end
	for _, layer in ipairs({ { "Shirt", "ShirtTemplate", shirt, shirtDye }, { "Pants", "PantsTemplate", lower.legs, lower.legsDye } }) do
		local sheet = sheetOf(layer[3])
		local cloth = rig:FindFirstChildOfClass(layer[1]) :: any
		if cloth and sheet and sheet ~= 0 then
			cloth[layer[2]] = BodyCloth.CFG.AssetPrefix .. sheet
			cloth.Color3 = layer[4] or BodyCloth.CFG.NoTint
		end
	end
end

-- look.size = { height, width, depth, head } against their own people's: a child, a stout cook.
local function resize(desc: HumanoidDescription, size: { number }?)
	if size then
		desc.HeightScale *= size[1]
		desc.WidthScale *= size[2]
		desc.DepthScale *= size[3]
		desc.HeadScale *= size[4]
	end
end

-- Paints a skin tone no people has over a body.
local function paintSkin(rig: Model, tone: Color3?)
	local colors = tone and rig:FindFirstChildOfClass("BodyColors")
	if tone and colors then
		for _, part in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do
			(colors :: any)[part .. "Color3"] = tone
		end
	end
	for _, part in ipairs(tone and rig:GetChildren() or {}) do
		if tone and part:IsA("BasePart") then
			part.Color = tone
		end
	end
end

-- Pushes the forge goggles up onto the brow: they turn about the middle of the head.
local function liftGoggles(rig: Model, degrees: number?)
	for _, weld in ipairs(degrees and rig:GetDescendants() or {}) do
		if degrees and weld:IsA("Weld") and weld.Name == "FaceItemWeld" and weld.Part1
			and string.match(weld.Part1.Name, "^Wear_ForgeGoggles") then
			weld.C0 = CFrame.Angles(math.rad(degrees), 0, 0) * weld.C0
		end
	end
end

-- A creature's body on a rig: ReplicatedStorage.CreatureVisuals.attach(rig, id) hangs ReplicatedStorage.Creatures[id] on
-- it and shows the attribute KeeperState ("still" | "speaking" | "fighting" | "letting_go"). false while the place does
-- not have both: the caller then dresses the rig as before.
local function hasCreature(id: string?): boolean
	local creatures = ReplicatedStorage:FindFirstChild("Creatures")
	return id ~= nil and creatures ~= nil and creatures:FindFirstChild(id) ~= nil and ReplicatedStorage:FindFirstChild("CreatureVisuals") ~= nil
end

local function wearCreature(rig: Model, id: string?, state: string): boolean
	if not hasCreature(id) then
		return false
	end
	rig:SetAttribute("KeeperState", state)
	local ok, err = pcall(function()
		(require(ReplicatedStorage:FindFirstChild("CreatureVisuals") :: any) :: any).attach(rig, id)
	end)
	if not ok then
		rig:SetAttribute("KeeperState", nil)
		warn("NpcService: creature " .. tostring(id) .. " failed: " .. tostring(err))
	end
	return ok
end

-- look.iris = a colour of eyes the people's palette lacks (a wood elf's default reads as blind white); look.brows = the brows of another face; look.calm = the face whose mouth they get while they do something solemn (LifeShow fades it in).
local function ownFace(rig: Model, look: any)
	local function image(face: string, layer: string): string?
		local id = RaceAssetIds.Faces["Face_" .. face .. "_" .. layer]
		return if id then "rbxassetid://" .. id else nil
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if not d:IsA("Decal") then
			continue
		end
		if look.iris and d.Name == RaceBodies.CFG.FacePrefix .. "Iris" then
			d.Color3 = look.iris
		elseif look.brows and d.Name == RaceBodies.CFG.FacePrefix .. "Brows" then
			d.Texture = image(look.brows, "Brows") or d.Texture
		elseif look.calm and d.Name == RaceBodies.CFG.FacePrefix .. "Mouth" and image(look.calm, "Mouth") then
			local second = d:Clone()
			second.Texture, second.Transparency = image(look.calm, "Mouth") :: string, 1
			d:SetAttribute("Calm", false)
			second:SetAttribute("Calm", true)
			second.Parent = d.Parent
			rig:SetAttribute("CalmMouth", true)
		end
	end
end

-- look.tusks = how long an orc child's tusks are against a grown one's: they shrink toward their root in the lip.
local function youngTusks(rig: Model, share: number?)
	for _, p in ipairs(share and rig:GetDescendants() or {}) do
		local held = share and p:IsA("BasePart") and string.find(p.Name, "Tusks", 1, true) and p:FindFirstChildOfClass("Weld")
		if share and held then
			local was = p.Size
			p.Size = was * Vector3.new(1, share, share)
			held.C0 *= CFrame.new(0, (share - 1) * was.Y / 2, (1 - share) * was.Z / 2)
		end
	end
end

-- Builds and dresses a standing rig. Yields (the body description loads). nil on failure.
local function buildRig(id: string, race: string, worldLook: any, outfitId: string, creature: string?): Model?
	local person, look = personLook(id, worldLook)
	local clean = npcLook(race, look)
	if not (look and look.face) then
		clean.face = RaceBodies.rollFace(Random.new(hashOf(id)))
	end
	clean.hair = hairStyleFor(id, race, look)
	if not (look and look.brow) then
		-- hair follows the brows (HairData.MATCH_BROWS), so a varied brow colour varies the hair with it
		clean.brow = hashOf(id .. ":brow") % #RaceBodies.get(race).brows + 1
	end
	local desc = RaceBodies.describe(race, clean, nil)
	resize(desc, look.size)
	local ok, rig = rigFrom(desc)
	if not ok then
		warn("NpcService: could not build " .. id .. ": " .. tostring(rig))
		return nil
	end
	rig:SetAttribute("NpcHair", clean.hair)
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		quiet(hum)
	end
	if not wearCreature(rig, creature, "still") then
		RaceBodies.decorate(rig, race, clean)
		paintSkin(rig, look and look.tone)
		local okDress, err = pcall(dress, rig, equipmentFor(outfitId), clean)
		if not okDress then
			warn("NpcService: dressing " .. id .. " failed: " .. tostring(err))
		end
	end
	liftGoggles(rig, person.goggles)
	local shirt = rig:FindFirstChildOfClass("Shirt")
	if shirt and person.shirt then
		shirt.Color3 = person.shirt
	end
	youngTusks(rig, look and look.tusks)
	if look and (look.brows or look.calm or look.iris) then
		ownFace(rig, look)
	end
	drawOwn(rig, id, outfitId)
	hangGear(rig, id)
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return rig
end

local function placeRig(rig: Model, cf: CFrame)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if root then
		root.Anchored = true
		rig.PrimaryPart = root
		local lift = (hum and hum.HipHeight or 2) + root.Size.Y / 2
		rig:PivotTo(cf + Vector3.new(0, lift, 0))
	else
		rig:PivotTo(cf)
	end
end

local function addPrompt(parent: Instance, action: string, objectText: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = objectText
	p.MaxActivationDistance = Config.Talk.PromptRange
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Config.Talk.Key
	p.Style = Enum.ProximityPromptStyle.Custom
	p.HoldDuration = 0
	p.Parent = parent
	return p
end

local function tagNpc(rig: Model, id: string, name: string, role: string, barks: string?, talks: boolean)
	rig.Name = name
	rig:SetAttribute("SpawnId", id)
	rig:SetAttribute("NpcName", name)
	rig:SetAttribute("NpcRole", role)
	rig:SetAttribute("Barks", barks)
	rig:SetAttribute("Talks", talks)
	CollectionService:AddTag(rig, "LoreNpc")
end

-- A talking lore NPC (a world spawn) at cf.
local function makeSpawn(id: string, cf: CFrame): Model?
	local s = reg.spawns[id]
	if not s then
		return nil
	end
	local rig = buildRig(id, s.race, s.look, s.outfit, s.creature)
	if not rig then
		return nil
	end
	tagNpc(rig, id, s.name, s.role, s.barks, true)
	placeRig(rig, cf)
	local root = rig.PrimaryPart
	if root then
		local prompt = addPrompt(root, "Talk", s.name)
		prompt.Triggered:Connect(function(player)
			Dialogue.talk(player, id, rig)
		end)
	end
	rig.Parent = folder
	return rig
end

local function makeExtra(e: any, cf: CFrame): Model?
	local rig = buildRig(e.id, e.race or "Human", e.look, e.outfit)
	if not rig then
		return nil
	end
	tagNpc(rig, e.id, e.name, e.role, e.barks, false)
	rig:SetAttribute("Act", e.act) -- what they do where they stand; a day plan (LifeData) wins
	rig:SetAttribute("Hush", e.hush)
	placeRig(rig, cf)
	rig.Parent = folder
	return rig
end

local function makeObject(o: any, cf: CFrame): Instance?
	local anchor: BasePart
	local holder: Instance
	if o.rig then
		local rig = buildRig(o.id, o.rig.race or "Human", o.rig.look, o.rig.outfit)
		if not rig then
			return nil
		end
		tagNpc(rig, o.id, o.name, "", nil, false)
		placeRig(rig, cf)
		anchor = rig.PrimaryPart :: BasePart
		holder = rig
	else
		local part = Instance.new("Part")
		part.Name = o.id
		part.Size = Vector3.new(1, 1, 1)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.CFrame = cf + Vector3.new(0, 1, 0)
		anchor = part
		holder = part
	end
	holder:SetAttribute("ObjectId", o.id)
	CollectionService:AddTag(holder, "LoreObject")
	local prompt = addPrompt(anchor, o.prompt, o.name)
	prompt.Triggered:Connect(function(player)
		Dialogue.useObject(player, o.id, anchor)
	end)
	holder.Parent = folder
	return holder
end

---------------------------------------------------------------------------------------------------------------------
-- Start-up queue: a few rigs per tick, retried while the map's markers stream in
---------------------------------------------------------------------------------------------------------------------
type Job = { id: string, tries: number, run: (CFrame) -> Instance?, place: string, offset: { number }, yaw: number?, needs: string?, rest: string?, city: string? }

-- Whoever belongs to a state of the map that is not here yet (the rooms under the keep) waits for its marker, or they stand twice.
local function jobs(): { Job }
	local list: { Job } = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(list, { id = id, tries = 0, place = s.place, offset = s.offset, yaw = s.face, needs = s.onlyWhen and s.onlyWhen.marked, run = function(cf)
			return makeSpawn(id, cf)
		end })
	end
	for _, e in ipairs(reg.extras) do
		local own = e.needs == nil or e.offset[1] ~= 0 or e.offset[3] ~= 0 or Life.planned(e.id)
		if not own and not e.rest then
			continue -- daily life is switched off: only its plan knows where they are
		end
		table.insert(list, { id = e.id, tries = 0, place = e.place, offset = e.offset, yaw = e.face, needs = e.needs, rest = not own and e.rest or nil, city = e.city, run = function(cf)
			return makeExtra(e, cf)
		end })
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		table.insert(list, { id = id, tries = 0, place = o.place, offset = o.offset or { 0, 0, 0 }, needs = o.when and o.when.marked, run = function(cf)
			return makeObject(o, cf)
		end })
	end
	return list
end

-- People of a walkable city come and go with its copy: without it they would stand in the empty sky, and nobody could see them.
local cityPeople: { [Instance]: string } = {}
local function withTheirCity()
	local live = workspace:FindFirstChild("LiveCities")
	for inst, city in pairs(cityPeople) do
		local there = live == nil or live:FindFirstChild(city) ~= nil
		if there ~= (inst.Parent ~= nil) then
			inst.Parent = there and folder or nil
		end
	end
end

local function runQueue(list: { Job })
	local waiting: { Job } = {}
	local made = 0
	for _, job in ipairs(list) do
		local ready = job.needs == nil or reg.marked[job.needs]
		local cf: CFrame? = nil
		if ready then
			cf = if job.rest then restAt(job.rest) else standAt(job.id, job.place, job.offset, job.yaw)
		end
		if cf then
			local inst = job.run(cf)
			if inst then
				built[job.id] = inst :: any
				if job.city then
					cityPeople[inst] = job.city
				end
			end
			made += 1
			if made % CFG.SpawnPerTick == 0 then
				task.wait(CFG.TickSeconds)
			end
		else
			job.tries += 1
			if job.tries <= CFG.RetryAnchorTimes then
				table.insert(waiting, job)
			elseif ready and #reg.places[job.place].anchors > 0 then -- places without a fallback simply wait for a later map
				warn(string.format("NpcService: no map marker for %s (place %s); placed by F2 only", job.id, job.place))
			end
		end
	end
	if #waiting > 0 then
		task.delay(CFG.RetryAnchorSeconds, runQueue, waiting)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Quest fights
---------------------------------------------------------------------------------------------------------------------
type Group = { def: any, models: { Model }, alive: number, lastSeen: number, eligible: { [Player]: boolean }, from: Vector3?, walkers: { [Model]: Walker } }
type Walker = { home: Vector3, last: Vector3, still: number } -- a foe on its way to its place
local groups: { [string]: Group } = {}

local function ctxFor(player: Player): any
	local st = Quests.state(player)
	return st and Core.context(Quests.registry(), st, Quests.race(player))
end

local function playerPos(player: Player): Vector3?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.Position
end

local function credit(group: Group)
	local def = group.def
	local at = N.placePosition(def.place)
	for _, player in ipairs(Players:GetPlayers()) do
		local ctx = ctxFor(player)
		local pos = playerPos(player)
		local near = pos and (at and (pos - at).Magnitude <= WCFG.FoeCreditRange or group.from and (pos - group.from).Magnitude <= WCFG.FoeCreditRange)
		if ctx and near and Conditions.eval(def.when, ctx) then
			if def.onDefeat then
				Quests.apply(player, def.onDefeat, def.quest)
			end
			if def.play then
				Dialogue.play(player, def.quest, def.play)
			end
		end
	end
end

local function endGroup(id: string, won: boolean)
	local group = groups[id]
	if not group then
		return
	end
	groups[id] = nil
	if won then
		credit(group)
	else
		for _, m in ipairs(group.models) do
			if m.Parent then
				m:Destroy()
			end
		end
	end
	for player in pairs(group.eligible) do
		if player.Parent then
			Quests.push(player)
		end
	end
end

local function spawnGroup(id: string, at: Vector3, eligible: { [Player]: boolean }): boolean
	local def = reg.foes[id]
	local hook = ServerStorage:FindFirstChild("SpawnDummy") :: BindableFunction?
	if not hook then
		warn("NpcService: CombatServer has no SpawnDummy hook; quest foe " .. id .. " cannot fight")
		return false
	end
	local group: Group = { def = def, models = {}, alive = 0, lastSeen = os.clock(), eligible = eligible, from = def.from and N.placePosition(def.from), walkers = {} }
	groups[id] = group
	local count = def.count or 1
	-- SpawnDummy gives an unknown weapon a random one, so a creature's own weapon is asked for only once it exists
	local asCreature = hasCreature(def.creature)
	local weapon = def.weapon or WCFG.FoeWeapon
	if asCreature and def.creatureWeapon and (require(ReplicatedStorage:WaitForChild("WeaponData")) :: any)[def.creatureWeapon] then
		weapon = def.creatureWeapon
	end
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2
		local ring = Vector3.new(math.cos(a), 0, math.sin(a)) * (count > 1 and 4 or 0)
		local spot = groundAt(at + ring, exactPlace[def.place])
		local ok, model = pcall(function()
			return hook:Invoke(spot + Vector3.new(0, 3, 0), { mode = WCFG.FoeMode, weapon = weapon, respawn = false,
				knockdown = not asCreature, yields = asCreature or nil, hit = asCreature and WCFG.CreatureHit[def.creature] or nil })
		end)
		if ok and model then
			local m = model :: Model
			if group.from then
				-- CombatServer walks a fighter with no opponent back to the spot it was made for: made at its place and
				-- set down here, it comes walking in
				m:PivotTo(m:GetPivot().Rotation + groundAt(group.from + ring) + Vector3.new(0, 3, 0))
				m:SetAttribute("WalksIn", true) -- the clients let it come out of the haze (LoreClient)
				group.walkers[m] = { home = spot + Vector3.new(0, 3, 0), last = m:GetPivot().Position, still = 0 }
			end
			local person, own = personLook(id, def.look)
			local look = npcLook(def.race or "Human", own)
			local creature = wearCreature(m, def.creature, "fighting")
			if not creature then
				pcall(RaceBodies.decorate, m, def.race or "Human", look)
				paintSkin(m, person.tone)
				pcall(dress, m, equipmentFor(def.outfit), look)
				hangGear(m, id)
			end
			m.Name = def.name
			m:SetAttribute("FoeId", id)
			CollectionService:AddTag(m, "LoreFoe")
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayName = def.name
				group.alive += 1
				local beaten = false
				local function fall()
					if beaten then
						return
					end
					beaten = true
					if creature then
						m:SetAttribute("KeeperState", "letting_go")
						task.delay(WCFG.CreatureLinger, m.Destroy, m)
					end
					group.alive -= 1
					if group.alive <= 0 and groups[id] == group then
						endGroup(id, true)
					end
				end
				hum.Died:Connect(fall)
				if asCreature then
					-- a creature is not killed: CombatServer takes it out of the fight at 1 health and marks it so
					m:GetAttributeChangedSignal("Yielded"):Connect(function()
						if m:GetAttribute("Yielded") then
							fall()
						end
					end)
				end
			end
			table.insert(group.models, m)
		end
	end
	if group.alive == 0 then
		groups[id] = nil
		return false
	end
	for player in pairs(eligible) do
		Quests.push(player) -- hides the peaceful twin (def.hides) for them
	end
	return true
end

-- Foes walking in go straight and can hang on a tree or a wall. One that stands still with nobody near is set down at
-- its place, so the fight can always be finished. Called at CheckHz.
local function helpWalkers(group: Group)
	for m, w in pairs(group.walkers) do
		local pos = m.Parent and m:GetPivot().Position
		if not pos or (pos - w.home).Magnitude <= WCFG.FoeArrived then
			group.walkers[m] = nil
			continue
		end
		local near = false
		for _, player in ipairs(Players:GetPlayers()) do
			local p = playerPos(player)
			near = near or p ~= nil and (p - pos).Magnitude <= WCFG.FoeStuckClear
		end
		w.still = if near or (pos - w.last).Magnitude > 2 then 0 else w.still + 1 / WCFG.CheckHz
		w.last = pos
		if w.still >= WCFG.FoeStuckSeconds then
			m:PivotTo(m:GetPivot().Rotation + w.home)
			group.walkers[m] = nil
		end
	end
end

-- Spawn ids the player must not see because a fight of theirs is on.
local function hiddenByFights(player: Player): { string }
	local out = {}
	for _, g in pairs(groups) do
		if g.def.hides and g.eligible[player] then
			table.insert(out, g.def.hides)
		end
	end
	return out
end

function N.activeFoes(): { string }
	local out = {}
	for id in pairs(groups) do
		table.insert(out, id)
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The world check: scenes and foe triggers (CheckHz, one throttled Heartbeat; no shared Scheduler exists yet)
---------------------------------------------------------------------------------------------------------------------
local function check()
	readMarks()
	withTheirCity()
	Life.tick()
	local quest = Config.Quest
	local now = os.clock()
	local wanted: { [string]: { [Player]: boolean } } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local pos = playerPos(player)
		local st = Quests.state(player)
		if pos and st then
			local ctx = Core.context(Quests.registry(), st, Quests.race(player))
			if not Dialogue.busy(player) then
				for _, sc in ipairs(reg.scenes) do
					local flag = quest.SceneFlagPrefix .. sc.id
					local at = not st.f[flag] and N.placePosition(sc.place)
					if at and (pos - at).Magnitude <= (sc.radius or WCFG.SceneRadius) and Conditions.eval(sc.when, ctx) then
						Quests.setFlag(player, flag)
						Dialogue.play(player, sc.quest, sc.node)
						break
					end
				end
			end
			for _, id in ipairs(reg.foeOrder) do
				local def = reg.foes[id]
				local at = N.placePosition(def.place)
				if at and (pos - at).Magnitude <= WCFG.FoeTriggerRange and Conditions.eval(def.when, ctx) then
					wanted[id] = wanted[id] or {}
					wanted[id][player] = true
				end
			end
		end
	end
	for id, eligible in pairs(wanted) do
		local g = groups[id]
		if g then
			g.lastSeen = now
			for p in pairs(eligible) do
				if not g.eligible[p] then
					g.eligible[p] = true
					Quests.push(p)
				end
			end
		else
			local at = N.placePosition(reg.foes[id].place)
			if at then
				spawnGroup(id, at, eligible)
			end
		end
	end
	for id, g in pairs(groups) do
		helpWalkers(g)
		if not wanted[id] and now - g.lastSeen > WCFG.FoeDespawnSeconds then
			endGroup(id, false)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- F2 admin hook: ServerStorage.LoreAdmin:Invoke(op, player, args) -> { ok, msg }
---------------------------------------------------------------------------------------------------------------------
local function front(player: Player, dist: number): CFrame?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return nil
	end
	local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local pos = groundAt(r.Position + look.Unit * dist)
	return CFrame.lookAt(pos, Vector3.new(r.Position.X, pos.Y, r.Position.Z))
end

local function markAdmin(inst: Instance, player: Player)
	CollectionService:AddTag(inst, "AdminSpawned")
	inst:SetAttribute("SpawnedBy", player.UserId)
end

function N.spawnAt(id: string, player: Player): (boolean, string)
	local cf = front(player, 8)
	if not cf then
		return false, "You have no character."
	end
	local inst: Instance? = nil
	if reg.spawns[id] then
		inst = makeSpawn(id, cf)
	elseif reg.objects[id] then
		inst = makeObject(reg.objects[id], cf)
	else
		for _, e in ipairs(reg.extras) do
			if e.id == id then
				inst = makeExtra(e, cf)
			end
		end
	end
	if not inst then
		return false, "Could not spawn " .. id .. " (see the output)."
	end
	markAdmin(inst, player)
	return true, "Spawned " .. ((inst :: any):GetAttribute("NpcName") or id) .. "."
end

local function adminFoe(player: Player, id: string): (boolean, string)
	if not reg.foes[id] then
		return false, "Unknown quest foe."
	end
	if groups[id] then
		endGroup(id, false)
	end
	local cf = front(player, 14)
	if not cf then
		return false, "You have no character."
	end
	local ok = spawnGroup(id, cf.Position, { [player] = true })
	if ok then
		for _, m in ipairs(groups[id].models) do
			markAdmin(m, player)
		end
	end
	return ok, ok and ("Spawned " .. reg.foes[id].name .. ". Beat it to test the reward (only counts if your quest is at that point).") or "Could not spawn it."
end

local function adminStage(player: Player, quest: string, how: string): (boolean, string)
	local q = reg.quests[quest]
	if not q then
		return false, "Unknown quest."
	end
	local msg = ""
	Quests.mutate(player, function(st, out)
		local cur = st.q[quest]
		local idx = cur and reg.order[quest][cur.s] or 0
		if how == "reset" then
			st.q[quest] = nil
			msg = q.title .. ": reset."
			return
		end
		if how == "done" then
			Core.setStage(reg, st, quest, q.stages[#q.stages].id, true, out)
			st.q[quest].d = true
			msg = q.title .. ": marked done."
			return
		end
		local to = math.clamp(idx + (how == "back" and -1 or 1), 1, #q.stages)
		Core.setStage(reg, st, quest, q.stages[to].id, true, out)
		msg = q.title .. ": " .. q.stages[to].title .. "."
	end)
	Quests.push(player)
	return true, msg
end

local function catalog(): any
	local quests, factions, foes, npcs = {}, {}, {}, {}
	for _, id in ipairs(reg.questOrder) do
		table.insert(quests, { id = id, title = reg.quests[id].title, region = reg.quests[id].region })
	end
	for _, id in ipairs(reg.factionOrder) do
		table.insert(factions, { id = id, name = reg.factions[id].name, bloc = reg.factions[id].bloc })
	end
	for _, id in ipairs(reg.foeOrder) do
		table.insert(foes, { id = id, name = reg.foes[id].name, quest = reg.foes[id].quest })
	end
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(npcs, { id = id, name = s.name, desc = (s.role ~= "" and s.role or "Lore NPC") .. " · " .. tostring(s.quest) })
	end
	for _, e in ipairs(reg.extras) do
		table.insert(npcs, { id = e.id, name = e.name, desc = e.role .. " · townsfolk (barks only)" })
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		table.insert(npcs, { id = id, name = o.name, desc = "Quest object · " .. o.prompt .. " · " .. o.quest })
	end
	local feuds = {}
	for _, id in ipairs(reg.feudOrder) do
		local f = reg.feuds[id]
		table.insert(feuds, { id = id, title = f.title, faction = reg.factions[f.faction].name, marks = f.marks })
	end
	return { quests = quests, factions = factions, foes = foes, npcs = npcs, feuds = feuds }
end

local function admin(op: string, player: Player, args: any): any
	if op == "catalog" then
		return catalog()
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return { ok = false, msg = "No player." }
	end
	args = type(args) == "table" and args or {}
	if op == "spawn" then
		local ok, msg = N.spawnAt(tostring(args.id), player)
		return { ok = ok, msg = msg }
	elseif op == "foe" then
		local ok, msg = adminFoe(player, tostring(args.id))
		return { ok = ok, msg = msg }
	end
	if not Quests.state(player) then
		return { ok = false, msg = "Play a character first." }
	end
	if op == "stage" then
		local ok, msg = adminStage(player, tostring(args.quest), tostring(args.how))
		return { ok = ok, msg = msg }
	elseif op == "rep" then
		local f = reg.factions[tostring(args.faction)]
		local amount = math.clamp(math.floor(tonumber(args.amount) or 0), -10000, 10000)
		if not f or amount == 0 then
			return { ok = false, msg = "Pick a faction and an amount." }
		end
		Quests.mutate(player, function(st, out, race)
			Core.addRep(reg, st, f.id, amount, race, out)
		end)
		local race = Quests.race(player)
		local st = Quests.state(player)
		local t = Core.tier(reg, st, f.id, race)
		return { ok = true, msg = string.format("%s: %d (%s).", f.name, Core.points(reg, st, f.id, race), (reg.tiers[f.tiers] or {})[t] or "") }
	elseif op == "swear" then
		local ok, msg = false, ""
		Quests.mutate(player, function(st, out, race)
			ok, msg = Core.swear(reg, st, tostring(args.faction), race, os.time() + 10 ^ 7, out) -- admin: no cooldown
		end)
		return { ok = ok, msg = msg }
	elseif op == "feud" then
		local Feuds = require(ServerScriptService:WaitForChild("FeudService")) :: any
		return Feuds.admin(player, args)
	elseif op == "resetAll" then
		Quests.mutate(player, function(st)
			st.q, st.f, st.r, st.sw, st.pm, st.nf = {}, {}, {}, {}, { n = 0, t = 0, c = 0 }, 0
		end)
		Quests.push(player)
		return { ok = true, msg = "Your character's quests, flags and standing are cleared. Respawn to meet the Carriage again." }
	end
	return { ok = false, msg = "Unknown lore tool." }
end

---------------------------------------------------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------------------------------------------------
function N.start()
	reg = Quests.registry()
	folder = workspace:FindFirstChild(CFG.Folder) :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = CFG.Folder
		folder.Parent = workspace
	end
	readMarks()
	readPosts()
	CollectionService:GetInstanceAddedSignal(CFG.PostTag):Connect(addPost)
	Quests.extraHidden(hiddenByFights)

	local hook = ServerStorage:FindFirstChild("LoreAdmin") :: BindableFunction?
	if not hook then
		hook = Instance.new("BindableFunction")
		hook.Name = "LoreAdmin"
		hook.Parent = ServerStorage
	end
	(hook :: BindableFunction).OnInvoke = admin

	task.spawn(runQueue, jobs())
	Life.start({
		marked = function(id)
			return reg.marked[id] == true
		end,
		rig = function(id)
			local rig = built[id]
			return rig and rig:IsA("Model") and rig or nil
		end,
	})

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 1 / WCFG.CheckHz then
			acc = 0
			check()
		end
	end)
end

return N
