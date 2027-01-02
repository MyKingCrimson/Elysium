--!strict
-- Purpose: puts the lore NPCs, townsfolk, quest objects and quest fights into the world. NPCs stand on their
--   people's body (RaceBodies) and are dressed like players (ArmorVisuals: drawn underarmour, armour, cloth).
--   Also runs the scene and foe checks, and the F2 admin hook ServerStorage.LoreAdmin.
-- Dependencies: LoreRegistry, LoreConditions, LoreCore, LoreConfig; RaceBodies, ArmorVisuals, EquipmentData;
--   QuestService, DialogueService; CombatServer's ServerStorage.SpawnDummy (quest foes); Workspace.ElysiumMap.Locations.
-- Public API: start(), spawnAt(id, position) -> Model? (admin), placePosition(placeId) -> Vector3?, activeFoes().
--   Tags: LoreNpc (attributes SpawnId, NpcName, NpcRole, Barks, Talks), LoreObject (ObjectId), LoreFoe (FoeId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Lore = ReplicatedStorage:WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Conditions = require(Lore:WaitForChild("LoreConditions")) :: any
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local RaceBodies = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any
local ArmorVisuals = require(ReplicatedStorage:WaitForChild("ArmorVisuals")) :: any
local ItemModels = require(ReplicatedStorage:WaitForChild("ItemModels")) :: any
local EquipmentData = require(ReplicatedStorage:WaitForChild("EquipmentData")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any
local Dialogue = require(ServerScriptService:WaitForChild("DialogueService")) :: any
local Hair = require(Lore:WaitForChild("NpcHair")) :: any

local N = {}
local CFG = Config.Npc
local WCFG = Config.World

local reg: any = nil
local folder: Folder
local placeCache: { [string]: Vector3 } = {}
local posts: { [string]: CFrame } = {}
local built: { [string]: Model | BasePart } = {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------------------------------------------------------
-- Where things stand
---------------------------------------------------------------------------------------------------------------------
local function groundAt(pos: Vector3): Vector3
	local ignore: { Instance } = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, CFG.GroundRayUp, 0), Vector3.new(0, -CFG.GroundRayDown, 0), groundParams)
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

-- A place's position (marker + offset), cached once found. nil while the map has no marker for it.
function N.placePosition(placeId: string): Vector3?
	if placeCache[placeId] then
		return placeCache[placeId]
	end
	local place = reg.places[placeId]
	if not place then
		return nil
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
		return post
	end
	local base = N.placePosition(placeId)
	if not base then
		return nil
	end
	local pos = groundAt(base + Vector3.new(offset[1], 0, offset[3]))
	return CFrame.new(pos + Vector3.new(0, offset[2], 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end


---------------------------------------------------------------------------------------------------------------------
-- Building a dressed rig
---------------------------------------------------------------------------------------------------------------------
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

local function quiet(hum: Humanoid)
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	pcall(function()
		(hum :: any).EvaluateStateMachine = false
	end)
end

-- Hair styles whose asset failed to load this server: never tried again.
local deadHair: { [string]: boolean } = {}

-- The hair style an NPC wears (NpcHair): its own look.hair, else one from its people's pool by its id; nil = bald.
local function hairStyleFor(id: string, race: string, look: any): string?
	local named = look and look.hair
	if named == false then
		return nil
	end
	if type(named) == "string" then
		return (Hair.styles[named] and not deadHair[named]) and named or nil
	end
	if Hair.none[race] then
		return nil
	end
	local pool = Hair.pools[race] or Hair.pools.default
	local live = {}
	for _, style in ipairs(pool) do
		if Hair.styles[style] and not deadHair[style] then
			table.insert(live, style)
		end
	end
	if #live == 0 then
		return nil
	end
	return live[hashOf(id .. ":hair") % #live + 1]
end

local function hasHair(rig: Model): boolean
	for _, c in ipairs(rig:GetChildren()) do
		if c:IsA("Accessory") and c.AccessoryType == Enum.AccessoryType.Hair then
			return true
		end
	end
	return false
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

-- Hangs a named person's own pieces (NpcOutfits.gear) on their body, over what they wear.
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
	return person, look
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

-- Builds and dresses a standing rig. Yields (the body description loads). nil on failure.
local function buildRig(id: string, race: string, worldLook: any, outfitId: string): Model?
	local person, look = personLook(id, worldLook)
	local clean = RaceBodies.cleanLook(race, look, true)
	if not (look and look.face) then
		clean.face = RaceBodies.rollFace(Random.new(hashOf(id)))
	end
	local style = hairStyleFor(id, race, look)
	local hair = style and { { AssetId = Hair.styles[style].id, AccessoryType = Enum.AccessoryType.Hair, IsLayered = false } } or {}
	local ok, rig = rigFrom(RaceBodies.describe(race, clean, hair))
	if not ok and style then
		-- a hair asset that will not load must not cost the NPC: build bald and drop the style
		deadHair[style] = true
		warn(("NpcService: hair %s (%d) failed on %s; built without hair"):format(style, Hair.styles[style].id, id))
		ok, rig = rigFrom(RaceBodies.describe(race, clean, {}))
	end
	if not ok then
		warn("NpcService: could not build " .. id .. ": " .. tostring(rig))
		return nil
	end
	if style and not hasHair(rig) then
		-- the description loaded but the hair did not (a removed asset): skip the style from now on
		deadHair[style] = true
		warn(("NpcService: hair %s (%d) did not load on %s"):format(style, Hair.styles[style].id, id))
	end
	if style then
		rig:SetAttribute("NpcHair", style)
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		quiet(hum)
	end
	RaceBodies.decorate(rig, race, clean)
	paintSkin(rig, person.tone)
	local okDress, err = pcall(ArmorVisuals.apply, rig, equipmentFor(outfitId), clean)
	if not okDress then
		warn("NpcService: dressing " .. id .. " failed: " .. tostring(err))
	end
	liftGoggles(rig, person.goggles)
	local shirt = rig:FindFirstChildOfClass("Shirt")
	if shirt and person.shirt then
		shirt.Color3 = person.shirt
	end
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
	local rig = buildRig(id, s.race, s.look, s.outfit)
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
type Job = { id: string, tries: number, run: (CFrame) -> Instance?, place: string, offset: { number }, yaw: number? }

local function jobs(): { Job }
	local list: { Job } = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(list, { id = id, tries = 0, place = s.place, offset = s.offset, yaw = s.face, run = function(cf)
			return makeSpawn(id, cf)
		end })
	end
	for _, e in ipairs(reg.extras) do
		table.insert(list, { id = e.id, tries = 0, place = e.place, offset = e.offset, yaw = e.face, run = function(cf)
			return makeExtra(e, cf)
		end })
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		table.insert(list, { id = id, tries = 0, place = o.place, offset = o.offset or { 0, 0, 0 }, run = function(cf)
			return makeObject(o, cf)
		end })
	end
	return list
end

local function runQueue(list: { Job })
	local waiting: { Job } = {}
	local made = 0
	for _, job in ipairs(list) do
		local cf = standAt(job.id, job.place, job.offset, job.yaw)
		if cf then
			local inst = job.run(cf)
			if inst then
				built[job.id] = inst :: any
			end
			made += 1
			if made % CFG.SpawnPerTick == 0 then
				task.wait(CFG.TickSeconds)
			end
		else
			job.tries += 1
			if job.tries <= CFG.RetryAnchorTimes then
				table.insert(waiting, job)
			else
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
type Group = { def: any, models: { Model }, alive: number, lastSeen: number, eligible: { [Player]: boolean } }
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
		if ctx and pos and at and (pos - at).Magnitude <= WCFG.FoeCreditRange and Conditions.eval(def.when, ctx) then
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
	local group: Group = { def = def, models = {}, alive = 0, lastSeen = os.clock(), eligible = eligible }
	groups[id] = group
	local count = def.count or 1
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2
		local spot = groundAt(at + Vector3.new(math.cos(a) * 4 * (count > 1 and 1 or 0), 0, math.sin(a) * 4 * (count > 1 and 1 or 0)))
		local ok, model = pcall(function()
			return hook:Invoke(spot + Vector3.new(0, 3, 0), { mode = WCFG.FoeMode, weapon = def.weapon or WCFG.FoeWeapon, respawn = false })
		end)
		if ok and model then
			local m = model :: Model
			local person, own = personLook(id, def.look)
			local look = RaceBodies.cleanLook(def.race or "Human", own, true)
			pcall(RaceBodies.decorate, m, def.race or "Human", look)
			paintSkin(m, person.tone)
			pcall(ArmorVisuals.apply, m, equipmentFor(def.outfit), look)
			hangGear(m, id)
			m.Name = def.name
			m:SetAttribute("FoeId", id)
			CollectionService:AddTag(m, "LoreFoe")
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayName = def.name
				group.alive += 1
				hum.Died:Connect(function()
					group.alive -= 1
					if group.alive <= 0 and groups[id] == group then
						endGroup(id, true)
					end
				end)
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
