-- Elysium: Ringbearers — race bodies, worn equipment and body upgrades (server)
-- Put this ModuleScript in ServerScriptService, named "EquipmentService".
-- GameServer requires it and hands it its profile functions (init), so the
-- character's save stays in one place.
--
-- Race bodies: characters spawn with LoadCharacterWithHumanoidDescription on
-- their people's body (RaceBodies). From the player's own avatar only the
-- hair is kept; it is fetched once when they join.
--
-- Equipment: c.equipment = { [slotId] = { id = itemId } | false }. Equipping
-- moves an item from the pack into its slot (whatever was there goes back
-- into the pack slot it came from); unequipping puts it in the first free
-- pack slot. Ring slot 1 always holds the Ringbearer Ring and cannot be
-- changed. Armor is drawn on the character by ArmorVisuals, and the totals
-- (items + set bonuses + body upgrades) are set as character attributes
-- Gear<Stat> (GearArmor, GearPoise, ...) for combat to read later.
--
-- Body upgrades: c.body (see BodyData). Nothing installs them yet except
-- ServerStorage.InstallBodyUpgrade:Invoke(player, regionId, slotId, upgradeId)
-- and RemoveBodyUpgrade.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local EQ = require(ReplicatedStorage:WaitForChild("EquipmentData"))
local BODY = require(ReplicatedStorage:WaitForChild("BodyData"))
local RACEBODY = require(ReplicatedStorage:WaitForChild("RaceBodies"))
local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) -- [ElysiumHair]
local FACEITEMS = require(ReplicatedStorage:WaitForChild("FaceItems")) -- [ElysiumFace]
local faceChanged = setmetatable({}, { __mode = "k" }) -- [ElysiumFace] player -> when a face item was last changed
local FACEROLLS = require(script.Parent:WaitForChild("FaceRolls")) -- [ElysiumRaces] makes FaceRollRemote
local VIS = require(ReplicatedStorage:WaitForChild("ArmorVisuals"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items
local WARD = require(script.Parent:WaitForChild("Wardrobe")) -- [Wardrobe] underarmour: owned, worn, worn out, mended
local WCFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) -- [Wardrobe]

local S = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
S.CFG = {
	-- worn gear counts toward the carry limit at this fraction of its weight
	-- (armor on the body is easier to carry than armor in a sack)
	WornWeightFactor = 0.5,
	-- Studio only: new characters get a test kit (and a Bag of Holding so it fits)
	DevKit = RunService:IsStudio(),
	DevKitItems = {
		"BagOfHolding",
		"WayfarerHood", "WayfarerJerkin", "WayfarerGloves",
		"WardenCoif", "WardenHauberk", "WardenBelt", "WardenCloak",
		"VanguardHelm", "VanguardCuirass", "VanguardGauntlets",
		"Gambeson", "IronBand", "OrchardRing", "SangrataSignet", "AshPendant", "HuntersCharm", "TravelCloak",
	},
	HairWait = 4, -- seconds a spawn waits for the avatar's hair to be fetched
	RigFolder = "RaceBodyRigs", -- ReplicatedStorage folder of preview bodies for character creation
}
local CFG = S.CFG

local api -- { current = fn(player) -> character table, sync = fn(player), notify = fn(player, text) }
local hairCache = {} -- [player] = list of hair accessory specs (false while fetching)

local remote = ReplicatedStorage:FindFirstChild("EquipmentRemote")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "EquipmentRemote"
	remote.Parent = ReplicatedStorage
end

---------------------------------------------------------------------------
-- Profile fields
---------------------------------------------------------------------------
-- Fill in a new character's look, equipment and body (and the Studio kit).
function S.newCharacter(c, look, player)
	c.look = RACEBODY.cleanLook(c.race, look) -- [ElysiumRaces] face from the server's roll
	c.look.face = FACEROLLS.take(player)
	c.equipment = EQ.newEquipment()
	c.body = BODY.newBody()
	c.wardrobe = {} -- [Wardrobe]
	if CFG.DevKit and c.inv then
		local items = table.clone(CFG.DevKitItems)
		for i, s in ipairs(c.inv.bag) do
			if #items == 0 then break end
			if not s then
				local id = table.remove(items, 1)
				if DEF[id] then c.inv.bag[i] = { id = id, count = 1 } end
			end
		end
	end
end

-- For GameServer's serialize / deserialize
function S.packEquipment(c)
	local out = EQ.pack(c.equipment)
	out.Wardrobe = WARD.pack(c) -- [Wardrobe] rides in the equipment table, so the save format keeps its shape
	return out
end
function S.packLook(c)
	return RACEBODY.cleanLook(c.race, c.look, true) -- [ElysiumRaces] every look field (ids and numbers)
end
function S.unpackInto(c, raw)
	c.look = RACEBODY.cleanLook(c.race, raw and raw.look, true) -- [ElysiumRaces] stored by the server
	c.equipment = raw and raw.equipment and EQ.unpack(raw.equipment) or EQ.newEquipment()
	c.body = BODY.unpack(raw and raw.body)
	WARD.unpack(c, raw and type(raw.equipment) == "table" and raw.equipment.Wardrobe) -- [Wardrobe] also moves old pack underarmour in
end

-- [Wardrobe] an underarmour coming to this character goes to its wardrobe. Returns how many did not fit, or nil when id is not underarmour.
function S.claimUnder(c, id, n)
	if not (c and WARD.isUnder(id)) then return nil end
	return WARD.claim(c, id, n)
end

local function ensure(c)
	if not c.equipment then c.equipment = EQ.newEquipment() end
	if not c.body then c.body = BODY.newBody() end
	if not c.look then c.look = RACEBODY.cleanLook(c.race, nil) end
end

-- Weight that counts toward the carry limit
function S.load(c)
	if not c then return 0 end
	ensure(c)
	return EQ.weight(c.equipment) * CFG.WornWeightFactor
end

function S.handles(def)
	return EQ.isEquipment(def)
end

---------------------------------------------------------------------------
-- Stats and visuals
---------------------------------------------------------------------------
local function totals(c)
	local t = EQ.totals(c.equipment)
	for k, v in pairs(BODY.totals(c.body)) do t[k] = (t[k] or 0) + v end
	return t
end

local function applyToCharacter(player)
	local c = api.current(player)
	local char = player.Character
	if not (c and char and char.Parent) then return end
	ensure(c)
	VIS.apply(char, c.equipment, c.look)
	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end
end

local function payload(c)
	return {
		equipment = c.equipment, look = c.look, race = c.race, body = c.body,
		totals = totals(c), name = c.name, cracks = c.cracks or 0,
		wardrobe = WARD.list(c), -- [Wardrobe]
	}
end

function S.sync(player)
	local c = api.current(player)
	if not c then return end
	ensure(c)
	remote:FireClient(player, "Sync", payload(c))
end

local function changed(player)
	applyToCharacter(player)
	api.sync(player) -- inventory (pack and carry weight)
	S.sync(player)
end

---------------------------------------------------------------------------
-- Equip / unequip
---------------------------------------------------------------------------
local function listOf(inv, name)
	if name == "bag" then return inv.bag end
	if name == "bar" then return inv.bar end
	return nil
end

local function validIndex(list, i)
	return typeof(i) == "number" and i == math.floor(i) and i >= 1 and i <= #list
end

-- Equip the item at list[i]; slotId optional (default: first free fitting
-- slot, else the first fitting one, swapping).
local function equipFrom(player, c, list, i, slotId)
	local s = list[i]
	local def = s and DEF[s.id]
	if not EQ.isEquipment(def) then return false end
	if WARD.isUnder(s.id) then -- [Wardrobe] underarmour is put on at a station, from the wardrobe
		local left = WARD.claim(c, s.id, s.count)
		if left > 0 then s.count = left else list[i] = false end
		api.notify(player, "Underarmour goes to your wardrobe. Change into it at a workbench or tailor.")
		return true
	end
	local target
	if slotId ~= nil then
		if not EQ.fits(def, slotId) then
			api.notify(player, slotId == "Ring1" and "The Ringbearer Ring cannot be taken off." or "That doesn't go there.")
			return false
		end
		target = slotId
	else
		local fitting = EQ.slotsFor(def)
		for _, id in ipairs(fitting) do
			if not c.equipment[id] then target = id break end
		end
		target = target or fitting[1]
	end
	if not target then return false end
	local old = c.equipment[target]
	c.equipment[target] = { id = s.id }
	list[i] = old and { id = old.id, count = 1 } or false
	return true
end

local function unequip(player, c, slotId)
	if slotId == "Ring1" then
		api.notify(player, "The Ringbearer Ring cannot be taken off.")
		return false
	end
	local e = c.equipment[slotId]
	if not e then return false end
	if slotId == WCFG.Slot then -- [Wardrobe] it stays on: it can only be changed for another at a station
		api.notify(player, "Your underarmour stays on. Change it at a workbench or tailor.")
		return false
	end
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if not s then
				list[i] = { id = e.id, count = 1 }
				c.equipment[slotId] = false
				return true
			end
		end
	end
	api.notify(player, "Your pack is full.")
	return false
end

-- From GameServer's "Use" (right-click / X / hotbar key on armor)
function S.use(player, list, i)
	local c = api.current(player)
	if not c then return end
	ensure(c)
	if equipFrom(player, c, list, i, nil) then changed(player) end
end

remote.OnServerEvent:Connect(function(player, action, a, b, cc)
	local c = api and api.current(player)
	if not c then return end
	ensure(c)
	if action == "Equip" then
		-- a, b = pack container ("bag"/"bar"), index; cc = slot id or nil
		local list = listOf(c.inv, a)
		if not (list and validIndex(list, b)) then return end
		if cc ~= nil and not EQ.SlotById[cc] then return end
		if equipFrom(player, c, list, b, cc) then changed(player) else S.sync(player) end
	elseif action == "Unequip" then
		if not EQ.SlotById[a] then return end
		if unequip(player, c, a) then changed(player) else S.sync(player) end
	elseif action == "Move" then
		-- between two equipment slots of the same type (ring 2 -> ring 4)
		local from, to = EQ.SlotById[a], EQ.SlotById[b]
		if not (from and to) or a == b or a == "Ring1" or b == "Ring1" then return end
		local e = c.equipment[a]
		if not (e and EQ.fits(DEF[e.id], b)) then return end
		c.equipment[a], c.equipment[b] = c.equipment[b], e
		changed(player)
	elseif action == "HideHair" then
		-- true / false, or nil for the helmet's default
		if a ~= nil and type(a) ~= "boolean" then return end
		c.look.hideHair = a
		applyToCharacter(player)
		S.sync(player)
	elseif action == "FaceItem" then
		-- [ElysiumFace] a = an item this character owns: on or off
		if type(a) ~= "string" or not FACEITEMS.owns(c.look, a) then return end
		local now = os.clock()
		if now - (faceChanged[player] or 0) < FACEITEMS.CFG.ChangeCooldown then return end
		faceChanged[player] = now
		S.changeFace(player, function(cur) cur.look.wears = FACEITEMS.toggle(cur.look, a) end)
	elseif action == "Request" then
		S.sync(player)
	elseif action == "WardrobeWear" or action == "WardrobeRepair" then
		-- [Wardrobe] a = the station part the player stands at; b = wardrobe index (0 = the worn piece, repair only)
		if not WARD.atStation(player, a) then
			api.notify(player, "Go to a workbench or tailor to change or mend underarmour.")
			S.sync(player)
			return
		end
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then
			api.notify(player, "You can't do that now.")
			return
		end
		local ok, msg
		if action == "WardrobeWear" then ok, msg = WARD.swap(c, b) else ok, msg = WARD.repair(c, b) end
		if msg then api.notify(player, msg) end
		if ok then changed(player) else S.sync(player) end
	end
end)

---------------------------------------------------------------------------
-- Race bodies
---------------------------------------------------------------------------
local function fetchHair(player)
	hairCache[player] = false
	local ok, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
	end)
	if not ok then
		ok, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(player.UserId) end)
	end
	hairCache[player] = (ok and desc) and RACEBODY.hairFrom(desc) or {}
	if ok and desc then desc:Destroy() end
end

local function loadWith(player, desc)
	local ok = pcall(function() player:LoadCharacterWithHumanoidDescriptionAsync(desc) end)
	if not ok then
		ok = pcall(function() player:LoadCharacterWithHumanoidDescription(desc) end)
	end
	return ok
end

-- Replaces player:LoadCharacter() for a playing character.
function S.spawn(player)
	local c = api.current(player)
	if not (c and player.Parent) then return end
	ensure(c)
	local t0 = os.clock()
	while hairCache[player] == false and os.clock() - t0 < CFG.HairWait do task.wait(0.1) end
	local desc = RACEBODY.describe(c.race, c.look, hairCache[player] or {})
	if not loadWith(player, desc) then
		warn("EquipmentService: could not load the race body for " .. player.Name .. "; using the default character")
		player:LoadCharacter()
	end
end

-- Call from GameServer's CharacterAdded
function S.onCharacter(player, char)
	local c = api.current(player)
	if not c then return end
	ensure(c)
	local head = char:WaitForChild("Head", 10)
	char:WaitForChild("UpperTorso", 10)
	if not head then return end
	local function dress()
		if player.Character ~= char or not char.Parent then return end
		local cur = api.current(player)
		if not cur then return end
		RACEBODY.decorate(char, cur.race, cur.look)
		applyToCharacter(player)
	end
	-- a face decal added later by appearance loading goes too
	head.ChildAdded:Connect(function(d)
		if d:IsA("Decal") and d.Name:lower() == "face" then task.defer(function() d:Destroy() end) end
	end)
	-- hair arriving after the armor: hide it again if the helmet says so
	char.ChildAdded:Connect(function(d)
		if d:IsA("Accessory") then
			task.defer(function()
				local cur = api.current(player)
				if cur then VIS.setHairHidden(char, VIS.hairHidden(cur.equipment, cur.look, char)) end
			end)
		end
	end)
	-- [Wardrobe] damage taken wears the underarmour; it stops counting when it breaks
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local last = hum.Health
		hum.HealthChanged:Connect(function(h)
			local lost = last - h
			last = h
			local cur = api.current(player)
			if lost <= 0 or not cur or player.Character ~= char then return end
			local event = WARD.wear(cur, lost)
			if event == "broke" then
				api.notify(player, "Your underarmour has torn through. Mend it at a workbench or tailor.")
				changed(player)
			elseif event == "thin" then
				api.notify(player, "Your underarmour is wearing thin.")
				S.sync(player)
			elseif event == "step" then
				S.sync(player)
			end
		end)
	end
	task.wait(0.1)
	dress()
	-- once the appearance has finished loading the body may have rescaled
	local conn
	conn = player.CharacterAppearanceLoaded:Connect(function(loaded)
		if loaded == char then
			conn:Disconnect()
			dress()
		end
	end)
	task.delay(10, function() if conn.Connected then conn:Disconnect() end end)
	S.sync(player)
end

-- Preview bodies for the character creation screen (default skin, no hair)
local function buildRigs()
	local folder = ReplicatedStorage:FindFirstChild(CFG.RigFolder) or Instance.new("Folder")
	folder.Name = CFG.RigFolder
	folder:ClearAllChildren()
	for id in pairs(RACEBODY.Races) do
		local desc = RACEBODY.describe(id, nil, nil)
		local ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
		end)
		if not ok then
			ok, rig = pcall(function()
				return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
			end)
		end
		if ok and rig then
			rig.Name = id
			for _, d in ipairs(rig:GetDescendants()) do
				if d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
			end
			RACEBODY.decorate(rig, id, nil)
			local hum = rig:FindFirstChildOfClass("Humanoid")
			if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
			rig.Parent = folder
		else
			warn("EquipmentService: could not build the " .. id .. " preview body: " .. tostring(rig))
		end
	end
	folder.Parent = ReplicatedStorage
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
function S.init(a)
	api = a
	Players.PlayerAdded:Connect(function(p) task.spawn(fetchHair, p) end)
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(fetchHair, p) end
	Players.PlayerRemoving:Connect(function(p) hairCache[p] = nil end)
	task.spawn(buildRigs)

	-- hooks for other server scripts
	local function bindable(name, fn)
		local b = ServerStorage:FindFirstChild(name) or Instance.new("BindableFunction")
		b.Name = name
		b.OnInvoke = fn
		b.Parent = ServerStorage
	end
	-- [ElysiumHair] F2 menu (and later a barber): styleId from HairData, "Bald", or "Own" for the avatar's hair
	bindable("SetHair", function(player, styleId, dye)
		local c = api.current(player)
		if not c then return false, "Play a character first." end
		ensure(c)
		if styleId ~= "Own" and not HAIR.isStyle(styleId) then return false, "Unknown hairstyle." end
		c.look.hair = styleId ~= "Own" and styleId or nil
		c.look.hairDye = dye
		c.look = RACEBODY.cleanLook(c.race, c.look, true)
		if player.Character then
			RACEBODY.decorate(player.Character, c.race, c.look)
			applyToCharacter(player)
		end
		S.sync(player)
		return true, styleId == "Own" and "Your own hair is back the next time you spawn." or "Hair changed."
	end)
	-- [ElysiumFace] change(character) edits c.look; false = nothing to do
	local function changeFace(player, change)
		local c = api.current(player)
		if not c then return false, "Play a character first." end
		ensure(c)
		if change(c) == false then return false, "Nothing changed." end
		c.look = RACEBODY.cleanLook(c.race, c.look, true)
		if player.Character then RACEBODY.wearFace(player.Character, c.race, c.look) applyToCharacter(player) end
		S.sync(player)
		return true, "Done."
	end
	S.changeFace = changeFace
	-- an item earned in the world (quests, standing): true the first time
	bindable("GrantFaceItem", function(player, id)
		local wear = FACEITEMS.WearById[id]
		if not wear then return false, "Unknown face item." end
		local new = changeFace(player, function(c) return FACEITEMS.earn(c.look, id) end)
		if new then api.notify(player, wear.name .. " earned. Put it on under Face items in the equipment menu.") end
		return new, if new then wear.name .. " earned." else "Already owned."
	end)
	-- F2 menu (and later a barber): a beard id, "None", or a face item id (earned if need be, then put on or taken off)
	bindable("SetFace", function(player, id, dye)
		if id ~= "None" and not FACEITEMS.BeardById[id] and not FACEITEMS.WearById[id] then return false, "Unknown beard or face item." end
		return changeFace(player, function(c)
			if FACEITEMS.WearById[id] then
				FACEITEMS.earn(c.look, id)
				c.look.wears = FACEITEMS.toggle(c.look, id)
			else
				c.look.beard = if id == "None" then nil else id
				c.look.beardDye = dye
			end
			return true
		end)
	end)
	-- install an upgrade in a body slot: returns ok, reason
	bindable("InstallBodyUpgrade", function(player, regionId, slotId, upgradeId, rank)
		local c = api.current(player)
		if not c then return false, "Not playing." end
		ensure(c)
		local ok, why = BODY.canInstall(upgradeId, regionId, slotId, c.race)
		if not ok then return false, why end
		local u = BODY.Upgrades[upgradeId]
		c.body[regionId] = c.body[regionId] or {}
		c.body[regionId][slotId] = { id = upgradeId, rank = math.clamp(tonumber(rank) or 1, 1, u.maxRank or 1) }
		changed(player)
		return true
	end)
	bindable("RemoveBodyUpgrade", function(player, regionId, slotId)
		local c = api.current(player)
		if not (c and c.body and c.body[regionId]) then return false end
		c.body[regionId][slotId] = nil
		if next(c.body[regionId]) == nil then c.body[regionId] = nil end
		changed(player)
		return true
	end)
	-- put an item straight into a slot (quest rewards, tests); the item does not need to be in the pack
	bindable("ForceEquip", function(player, slotId, itemId)
		local c = api.current(player)
		local def = DEF[itemId]
		if not (c and def and EQ.fits(def, slotId)) or slotId == "Ring1" then return false end
		ensure(c)
		c.equipment[slotId] = { id = itemId }
		changed(player)
		return true
	end)
end

return S
