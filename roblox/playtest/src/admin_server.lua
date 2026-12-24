-- [ElysiumTravel] every named place of the map (TravelService finds them and a safe spot at each)
local function service(name)
	local m = game:GetService("ServerScriptService"):FindFirstChild(name)
	local ok, S = pcall(function() return m and require(m) end)
	return ok and S or nil
end
handlers.Travel = function(player, op, id)
	local T = service("TravelService")
	if not T then return { ok = false, msg = "Travel is not installed." } end
	if op == "list" then return { ok = true, groups = T.list() } end
	local ok, msg = T.go(player, id)
	return { ok = ok, msg = msg }
end -- [ElysiumTravel] end

-- [ElysiumStats] levels are set in the services that own them, so gates, recipes and minigames follow at once
local function setLevel(player, kind, id, level)
	level = math.clamp(math.floor(level), 1, 99)
	local S = service("SkillService")
	if kind == "craft" then
		local hook, C = ServerStorage:FindFirstChild("CraftDebug"), craftConfig()
		if not (hook and C and table.find(C.Skills.Order, id)) then return false end
		return hook:Invoke("level", player, id, level) == level
	elseif not S then return false
	elseif kind == "weapon" then return S.setWeaponXP(player, id, level > 1 and S.D.xpForLevel("Weapon", level) or 0)
	elseif kind == "skill" then return S.setXP(player, id, S.D.xpForLevel(id, level))
	end
	return false
end

-- learns a recipe, hands over what it takes, raises the skill when it is too low and brings you to a station
local function readyCraft(player, minigame, hard)
	local hook = ServerStorage:FindFirstChild("CraftDebug")
	local craft = ReplicatedStorage:FindFirstChild("Craft")
	local R = craft and craft:FindFirstChild("Recipes") and require(craft.Recipes)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (hook and R and root) then return { ok = false, msg = "Crafting is not ready (no character?)." } end
	local pick, best
	for _, rec in ipairs(R.all()) do
		if rec.minigame == minigame and not rec.bulkOnly and not rec.locked then
			local v = R.difficulty(rec, 99) * 1000 + (rec.hits or 0) * 100 + rec.levelReq
			if not hard then v = -v end
			if not best or v > best then pick, best = rec, v end
		end
	end
	local station, dist
	for _, d in ipairs(workspace:GetDescendants()) do
		if pick and d:IsA("ProximityPrompt") and table.find(pick.stations, d:GetAttribute("Station")) and d.Parent and d.Parent:IsA("BasePart") then
			local far = (d.Parent.Position - root.Position).Magnitude
			if not dist or far < dist then station, dist = d.Parent, far end
		end
	end
	if not station then return { ok = false, msg = "No station for it stands in the open world." } end
	local CS, grant = craftService(), ServerStorage:FindFirstChild("RecipeGrant")
	if not (CS and grant) then return { ok = false, msg = "Crafting is not installed." } end
	local need = math.max(pick.levelReq, hard and pick.skill == "Crafting" and 99 or 1)
	if CS.level(player, pick.skill) < need then setLevel(player, "craft", pick.skill, need) end
	if pick.also and CS.level(player, pick.also.skill) < pick.also.level then setLevel(player, "craft", pick.also.skill, pick.also.level) end
	grant:Invoke("learn", player, pick.id, "Admin")
	for id, n in pairs(R.inputs(pick)) do hook:Invoke("give", player, id, n) end
	if dist > 10 then
		local T = service("TravelService")
		if T then T.beside(player, station) end
	end
	return { ok = true, msg = ("%s: open the station and choose %s (%s %d)."):format(hard and "Hard" or "Easy", (ItemData.Items[R.previewId(pick)] or pick).name or pick.id, pick.skill, CS.level(player, pick.skill)) }
end

handlers.Stats = function(player, op, a)
	a = type(a) == "table" and a or {}
	local S, C = service("SkillService"), craftConfig()
	if not (S and S.data(player)) then return { ok = false, msg = "Play a character first." } end
	if op == "set" then
		local level = tonumber(a.level)
		if not level or level ~= level then return { ok = false, msg = "Type a level from 1 to 99." } end
		if type(a.id) ~= "string" or not setLevel(player, a.kind, a.id, level) then return { ok = false, msg = "That can't be set." } end
		return { ok = true, msg = ("%s is level %d."):format(a.id, math.clamp(math.floor(level), 1, 99)) }
	elseif op == "vigor" then
		local hook, n = ServerStorage:FindFirstChild("SetAttributePoints"), tonumber(a.level)
		if not hook or not n or n ~= n then return { ok = false, msg = "That can't be set." } end
		n = math.clamp(math.floor(n), 0, 99)
		return { ok = hook:Invoke(player, "Vigor", n) == true, msg = ("Vigor is %d."):format(n) }
	elseif op == "all" then
		local level = a.max == true and 99 or 1
		for _, id in ipairs(S.K.Skills.Order) do setLevel(player, "skill", id, level) end
		for _, id in ipairs(S.K.Skills.Weapons) do setLevel(player, "skill", id, level) end
		for id in pairs(S.K.Mastery.Class) do setLevel(player, "weapon", id, level) end
		for _, id in ipairs(C and C.Skills.Order or {}) do setLevel(player, "craft", id, level) end
		handlers.Stats(player, "vigor", { level = a.max == true and 99 or 0 })
		return { ok = true, msg = a.max == true and "Every skill is level 99." or "Every skill is level 1, as a new character." }
	elseif op == "craft" then
		return readyCraft(player, a.id, a.hard == true)
	end
	return { ok = false, msg = "Unknown request." }
end -- [ElysiumStats] end

