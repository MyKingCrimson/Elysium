-- Elysium: Mastery installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[MasteryInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
	Names = { Strength = "Strength",]=], [=[
	-- [ElysiumMastery] weapon classes level like skills, but stay out of Order (and so out of the HUD list)
	Weapons = { "Light", "Medium", "Heavy" },
	Names = { Light = "Light Weapons", Medium = "Medium Weapons", Heavy = "Heavy Weapons", Strength = "Strength",]=] }, { [=[
	Speed = { Hunting = 1.3]=], [=[
	Speed = { Weapon = 2, Hunting = 1.3]=] }, { [=[
-- In PvP the damage bonuses apply at this share (1 = full) (proposed)
]=], [=[
---------------------------------------------------------------------------
-- [ElysiumMastery] WEAPON LEVELS
-- Every weapon has its own level, from hitting with it (curve: Speed.Weapon), and trains the class it belongs to.
-- A fighter's level with a weapon = Own x that weapon's level + (1 - Own) x its class level. It picks the look of
-- the attacks (AnimConfig.Mastery: adept, master) and nothing else: no damage, frames or reach.
---------------------------------------------------------------------------
K.Mastery = {
	Own = 0.5, -- (proposed)
	Class = { -- (proposed)
		Dagger = "Light", Karambit = "Light", Rapier = "Light", Kali = "Light", TwinBlades = "Light", Fists = "Light",
		Sword = "Medium", Katana = "Medium", Sabre = "Medium", Longsword = "Medium", Gladius = "Medium", Spear = "Medium",
		Qiang = "Medium", Hoplite = "Medium", Bo = "Medium", VikingAxe = "Medium", Mace = "Medium", Moonglaive = "Medium",
		Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",
	},
}
-- In PvP the damage bonuses apply at this share (1 = full) (proposed)
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillData', hunks = { { [=[
-- XP needed to reach level l in this skill
]=], [=[
-- [ElysiumMastery] a fighter's level with a weapon, from its own level and its class level
function D.mastery(ownLevel, classLevel)
	local own = K.Mastery.Own
	return math.floor(own * ownLevel + (1 - own) * classLevel)
end

-- XP needed to reach level l in this skill
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillService', hunks = { { [=[
-- Per character (c.skills): xp = { Strength =, Dexterity =, Magic =, Hunting = }
]=], [=[
-- Per character (c.skills): xp = { Strength =, Dexterity =, Magic =, Hunting =, Light =, Medium =, Heavy = },
-- weapons = { [weapon] = xp } for every weapon used ([ElysiumMastery]; SKILLS.weaponLevel(player, weapon) reads both)
]=] }, { [=[
local S = { D = D, K = K }
local api = {}
]=], [=[
local S = { D = D, K = K }
local api = {}

-- [ElysiumMastery] every skill with XP, and the levels at which attacks look adept and master
local ALL = table.clone(K.Skills.Order)
for _, class in ipairs(K.Skills.Weapons) do table.insert(ALL, class) end
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADES = { { name = "adept" }, { name = "master" } }
do
	local mod = ReplicatedStorage:FindFirstChild("AnimConfig")
	local ok, cfg = pcall(function() return mod and require(mod) end)
	local from = ok and cfg and cfg.Mastery and cfg.Mastery.From or {}
	for i, g in ipairs(GRADES) do g.from = from[i + 1] or math.huge end
end
]=] }, { [=[
	local out = { xp = {} }
	for _, skill in ipairs(K.Skills.Order) do
		local v = tonumber(xp[skill]) or 0
		out.xp[skill] = (v == v and v >= 0) and v or 0 -- drop NaN / negatives
	end
	return out
]=], [=[
	local out = { xp = {}, weapons = {} }
	for _, skill in ipairs(ALL) do
		local v = tonumber(xp[skill]) or 0
		out.xp[skill] = (v == v and v >= 0) and v or 0 -- drop NaN / negatives
	end
	for weapon in pairs(K.Mastery.Class) do -- [ElysiumMastery] weapons no longer in the game are dropped
		local v = type(raw.weapons) == "table" and tonumber(raw.weapons[weapon]) or 0
		if v == v and v > 0 then out.weapons[weapon] = v end
	end
	return out
]=] }, { [=[
	return { xp = k.xp }
]=], [=[
	return { xp = k.xp, weapons = k.weapons }
]=] }, { [=[
	local out = {}
	local k = S.data(player)
	for _, skill in ipairs(K.Skills.Order) do
]=], [=[
	local out = {}
	local k = S.data(player)
	for _, skill in ipairs(ALL) do
]=] }, { [=[
function S.publish(player)
	local k = S.data(player)
	if not k then return end
	for _, skill in ipairs(K.Skills.Order) do
		local xp = k.xp[skill] or 0
		player:SetAttribute(skill .. "XP", math.floor(xp))
		player:SetAttribute(skill .. "Level", D.levelForXp(skill, xp))
	end
]=], [=[
-- [ElysiumMastery] how well this character knows a weapon: its own level and its class level together
function S.weaponLevel(player, weapon)
	local k = S.data(player)
	if not k then return 1 end
	local own = D.levelForXp("Weapon", k.weapons and k.weapons[weapon] or 0)
	local class = K.Mastery.Class[weapon]
	return class and D.mastery(own, D.levelForXp(class, k.xp[class] or 0)) or own
end

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	for _, skill in ipairs(ALL) do
		local xp = k.xp[skill] or 0
		player:SetAttribute(skill .. "XP", math.floor(xp))
		player:SetAttribute(skill .. "Level", D.levelForXp(skill, xp))
	end
	for weapon in pairs(K.Mastery.Class) do
		local xp = k.weapons and k.weapons[weapon]
		player:SetAttribute("WeaponXP_" .. weapon, xp and math.floor(xp) or nil)
	end
]=] }, { [=[
-- set XP directly (admin / tests)
]=], [=[
-- [ElysiumMastery] one hit with a weapon: the weapon learns, and so does its class
function S.addWeaponXP(player, weapon, base, factor)
	local k = S.data(player)
	local class = K.Mastery.Class[weapon]
	if not (k and class and type(base) == "number" and base > 0 and base == base) then return end
	k.weapons = k.weapons or {}
	local before = S.weaponLevel(player, weapon)
	local had = k.weapons[weapon] or 0
	local cap = D.xpForLevel("Weapon", K.Skills.MaxLevel)
	k.weapons[weapon] = math.min(had + base * factor(D.levelForXp("Weapon", had)), cap)
	S.addXP(player, class, base * factor(D.levelForXp(class, k.xp[class] or 0)), "combat")
	if math.floor(had) ~= math.floor(k.weapons[weapon]) then
		player:SetAttribute("WeaponXP_" .. weapon, math.floor(k.weapons[weapon]))
	end
	local after = S.weaponLevel(player, weapon)
	for _, g in ipairs(GRADES) do
		if before < g.from and after >= g.from then
			local def = WEAPONS[weapon]
			S.notify(player, ("%s: you now fight as %s %s."):format(def and def.Name or weapon, g.name == "adept" and "an" or "a", g.name))
		end
	end
end

-- set XP directly (admin / tests)
]=] }, { [=[
	local player = attacker.player
	for skill, share in pairs(shares) do
		local lvl = S.level(player, skill)
		local m = mult
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then m = 0 end
		local xp = eligible * share * K.CombatXP.XPPerDamage * m * D.levelPenalty(lvl, tLevel)
]=], [=[
	local player = attacker.player
	local function factor(lvl) -- what a target is worth to a skill of this level
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then return 0 end
		return mult * D.levelPenalty(lvl, tLevel)
	end
	if not (atk and atk.Tag) then S.addWeaponXP(player, attacker.weapon, eligible * K.CombatXP.XPPerDamage, factor) end -- [ElysiumMastery] spells train no weapon
	for skill, share in pairs(shares) do
		local xp = eligible * share * K.CombatXP.XPPerDamage * factor(S.level(player, skill))
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillTests', hunks = { { [=[
	local saved = table.clone(k.xp)
]=], [=[
	local saved, savedWeapons = table.clone(k.xp), table.clone(k.weapons or {}) -- [ElysiumMastery]
]=] }, { [=[
	for skill, v in pairs(saved) do k.xp[skill] = v end
]=], [=[
	for skill, v in pairs(saved) do k.xp[skill] = v end
	k.weapons = savedWeapons
]=] }, { [=[
		-- 2. healing loop: a creature healed back to full gives nothing more
]=], [=[
		-- [ElysiumMastery] weapon levels
		k.weapons = {}
		for _, class in ipairs(K.Skills.Weapons) do setLevel(class, 1) end
		local wm, wh = fakeModel("Deer", 100, {})
		table.insert(made, wm)
		local prey = { char = wm, hum = wh, creature = "Deer" }
		hit(prey, "Katana", 100, 60)
		check("a katana hit trains the katana and Medium only", near(k.weapons.Katana or 0, 40 * rate) and near(xpOf("Medium"), 40 * rate)
			and xpOf("Light") == 0 and xpOf("Heavy") == 0 and next(k.weapons, "Katana") == nil and next(k.weapons) == "Katana")
		x0 = xpOf("Medium")
		hit(prey, "Katana", 60, 40, 20, { Tag = { MAG = 100 } })
		check("a spell trains no weapon", xpOf("Medium") == x0 and near(k.weapons.Katana, 40 * rate))
		hit({ char = wm, hum = wh, player = { Name = "Other", Parent = Players } }, "Katana", 40, 0)
		check("PvP trains no weapon", xpOf("Medium") == x0)
		setLevel("Medium", 40)
		k.weapons.Katana = D.xpForLevel("Weapon", 20)
		check("weapon 20 and class 40 make mastery 30", S.weaponLevel(player, "Katana") == 30, tostring(S.weaponLevel(player, "Katana")))
		check("another medium weapon starts from the class", S.weaponLevel(player, "Sabre") == 20 and S.weaponLevel(player, "Dagger") == 1)
		local covered = true
		for id, def in pairs(require(game:GetService("ReplicatedStorage").WeaponData)) do
			if type(def) == "table" and def.Moveset and not K.Mastery.Class[id] then covered = false end
		end
		check("every weapon has a class", covered)
		for _, class in ipairs(K.Skills.Weapons) do setLevel(class, 1) end

		-- 2. healing loop: a creature healed back to full gives nothing more
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.SkillsClient', hunks = { { [=[
for i, skill in ipairs(K.Skills.Others) do cards[skill] = card(10 + i, skill) end
]=], [=[
for i, skill in ipairs(K.Skills.Others) do cards[skill] = card(10 + i, skill) end
-- [ElysiumMastery] one card per weapon class, with the weapons of that class you have used
for i, class in ipairs(K.Skills.Weapons) do cards[class] = card(20 + i, K.Skills.Names[class]) end
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADE_FROM = require(ReplicatedStorage:WaitForChild("AnimConfig")).Mastery.From
local function weaponLines(class, classLevel)
	local used = {}
	for weapon, of in pairs(K.Mastery.Class) do
		local xp = of == class and player:GetAttribute("WeaponXP_" .. weapon)
		if xp then
			local own = D.levelForXp("Weapon", xp)
			local all = D.mastery(own, classLevel)
			local look = all >= GRADE_FROM[3] and "master" or all >= GRADE_FROM[2] and ("adept, master at %d"):format(GRADE_FROM[3]) or ("adept at %d"):format(GRADE_FROM[2])
			table.insert(used, { own = own, text = ("%s: weapon level %d, mastery %d (%s)"):format(WEAPONS[weapon] and WEAPONS[weapon].Name or weapon, own, all, look) })
		end
	end
	if #used == 0 then return "Fight with one of these weapons to learn it." end
	table.sort(used, function(a, b) return a.own > b.own or (a.own == b.own and a.text < b.text) end)
	for i, u in ipairs(used) do used[i] = u.text end
	return table.concat(used, "\n")
end
]=] }, { [=[
	local t = {}
	if snap and snap.knife then
]=], [=[
	for _, class in ipairs(K.Skills.Weapons) do -- [ElysiumMastery]
		local cdata = cards[class]
		local xp = player:GetAttribute(class .. "XP") or 0
		local p, l = D.progress(class, xp)
		cdata.lvl.Text = tostring(l)
		cdata.fill.Size = UDim2.fromScale(p, 1)
		cdata.xp.Text = l < K.Skills.MaxLevel and ("%s / %s XP"):format(fmt(xp), fmt(D.xpForLevel(class, l + 1))) or (fmt(xp) .. " XP  ·  max level")
		cdata.lines.Text = weaponLines(class, l)
	end
	local t = {}
	if snap and snap.knife then
]=] }, { [=[
for _, skill in ipairs(K.Skills.Others) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
]=], [=[
for _, skill in ipairs(K.Skills.Others) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
for _, class in ipairs(K.Skills.Weapons) do -- [ElysiumMastery]
	player:GetAttributeChangedSignal(class .. "XP"):Connect(refreshWindow)
end
for weapon in pairs(K.Mastery.Class) do
	player:GetAttributeChangedSignal("WeaponXP_" .. weapon):Connect(refreshWindow)
end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
-- [ElysiumMagic] spells go through the real spell service, so cast time and cooldown apply
]=], [=[
-- [ElysiumCombat] shows your attacks as a fighter of this level would make them (nil = your own level). Looks only
handlers.WeaponLevel = function(player, level)
	if level ~= nil and (type(level) ~= "number" or level ~= level) then return { ok = false, msg = "Unknown level." } end
	player:SetAttribute("WeaponLevelOverride", level and math.clamp(math.floor(level), 1, 99) or nil)
	return { ok = true, msg = if level then "Attacks shown at weapon level " .. player:GetAttribute("WeaponLevelOverride") .. "." else "Attacks shown at your own level." }
end

-- [ElysiumMagic] spells go through the real spell service, so cast time and cooldown apply
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
	local tl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, tools)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tl)
]=], [=[
	local tl = scroller(tools, { Size = UDim2.fromScale(1, 1) }) -- more tools than fit the window
]=] }, { [=[
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
]=], [=[
	-- [ElysiumCombat] the attack animations of each weapon mastery grade (AnimConfig.Mastery)
	row(tl, "Weapon mastery look", nil, "SHOW YOUR ATTACKS AS A BEGINNER, ADEPT OR MASTER", {
		{ text = "Own", width = 64, onClick = function() call("WeaponLevel") end },
		{ text = "Beginner", width = 84, onClick = function() call("WeaponLevel", 1) end },
		{ text = "Adept", width = 74, onClick = function() call("WeaponLevel", 30) end },
		{ text = "Master", width = 74, onClick = function() call("WeaponLevel", 65) end },
	}, 4)
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("MasteryInstallBackup") or Instance.new("Folder")
backup.Name = "MasteryInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("MasteryInstallReport") or Instance.new("StringValue")
rv.Name = "MasteryInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[MasteryInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

