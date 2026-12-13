-- Elysium skills installer: Strength, Dexterity, Magic Attunement, Hunting. Run in Studio (Edit mode),
-- after the combat, UI, equipment, fighting and craft installers (and the admin one, if used).
-- Writes:
--   ReplicatedStorage.Skills: SkillConfig, SkillData, CreatureModels (ModuleScripts)
--   ServerScriptService: SkillService, HuntingService, SpellService, SkillTests (ModuleScripts), SkillServer (Script)
--   StarterPlayerScripts: SkillsClient (LocalScript)
-- Patches (each once, marked [ElysiumSkills]; all-or-nothing per script):
--   CombatServer     damage hooks (STR/DEX/MAG scaling, shields, XP ledger), DEX attack and run
--                    speed, Strength poise, creature fighters and spell damage (ServerStorage.CombatNPC)
--   GameServer       skill XP in the character save, Strength carry bonus
--   EquipmentService skill gates on armour and body implants
--   ItemData         hunting materials (and the Trade Ledger hookup)
--   EquipmentClient  a Skills button in the character menu
--   ElysiumUI        icons for hides, meat, bones, horns, fangs, feathers, sinew, cores, knives
--   CraftConfig      the Skinning Knife smithing type (only if the craft install predates it)
--   CraftData        tool icon / model from the smithing type
-- Safe to rerun: modules are rewritten, patches are skipped when present.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

local folder = RS:FindFirstChild("Skills")
if folder and not folder:IsA("Folder") then folder:Destroy() folder = nil end
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Skills"
	folder.Parent = RS
end
put(folder, "ModuleScript", "SkillConfig", [==========[__SkillConfig__]==========])
put(folder, "ModuleScript", "SkillData", [==========[__SkillData__]==========])
put(folder, "ModuleScript", "CreatureModels", [==========[__CreatureModels__]==========])
put(SSS, "ModuleScript", "SkillService", [==========[__SkillService__]==========])
put(SSS, "ModuleScript", "HuntingService", [==========[__HuntingService__]==========])
put(SSS, "ModuleScript", "SpellService", [==========[__SpellService__]==========])
put(SSS, "ModuleScript", "SkillTests", [==========[__SkillTests__]==========])
put(SSS, "Script", "SkillServer", [==========[__SkillServer__]==========])
put(SPS, "LocalScript", "SkillsClient", [==========[__SkillsClient__]==========])

---------------------------------------------------------------------------
-- Patches
---------------------------------------------------------------------------
local MARK = "[ElysiumSkills]"

local function patch(script, label, edits, append)
	if not script then
		table.insert(report, label .. " missing: NOT patched")
		return false
	end
	if script.Source:find(MARK, 1, true) then
		table.insert(report, label .. " already patched")
		return true
	end
	local src = script.Source:gsub("\r\n", "\n")
	for i, e in ipairs(edits) do
		if e.alt then -- several known versions of the script: use the first that matches
			for _, v in ipairs(e.alt) do
				if src:find(v[1], 1, true) then e = v break end
			end
			if e.alt then e = e.alt[1] end
		end
		local s, f = src:find(e[1], 1, true)
		if not s then
			table.insert(report, label .. " patch " .. i .. " did not match: NOT patched")
			return false
		end
		if src:find(e[1], f + 1, true) then
			table.insert(report, label .. " patch " .. i .. " matched twice: NOT patched")
			return false
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if append then src ..= append end
	script.Source = src
	table.insert(report, "patched " .. label .. " (" .. #src .. ")")
	return true
end

-- CombatServer ------------------------------------------------------------
patch(SSS:FindFirstChild("CombatServer"), "CombatServer", {
	{
		'require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))\n',
		'require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))\n'
			.. '-- [ElysiumSkills] Strength / Dexterity / Magic scaling, shields and the combat XP ledger\n'
			.. 'local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))\n'
			.. 'local function skillsCall(fn, fallback, ...)\n'
			.. '\tlocal ok, res = pcall(fn, ...)\n'
			.. '\tif not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end\n'
			.. '\treturn res\n'
			.. 'end\n',
	},
	{
		"local function styledWeapon(f)\n\treturn STYLES.resolve(",
		"local function styledWeapon(f)\n\tif f.customWeapon then return f.customWeapon end -- [ElysiumSkills] creatures\n\treturn STYLES.resolve(",
	},
	{
		'(w and w.WalkSpeed or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1)',
		'(f.walkSpeed or (w and w.WalkSpeed) or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1) * (f.char:GetAttribute("SkillRunMul") or 1)',
	},
	{
		'char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)\n',
		'char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)\n'
			.. '\tchar:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed\n',
	},
	{
		[[local function applyDamage(target, amount)
	if target.hum.Health - amount <= 0 then
		down(target)
	else
		target.hum:TakeDamage(amount)
	end
end]],
		[[-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
-- Creatures die at 0 instead of being downed.
local function applyDamage(target, amount, attacker, atk)
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
	amount = skillsCall(SKILLS.absorb, amount, target, amount, attacker)
	local before = target.hum.Health
	if amount > 0 then
		if before - amount <= 0 then
			if target.creature then target.hum.Health = 0 else down(target) end
		else
			target.hum:TakeDamage(amount)
		end
	end
	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)
end]],
	},
	{
		"applyDamage(target, atk.Damage * CFG.BlockChip)",
		"applyDamage(target, atk.Damage * CFG.BlockChip, attacker, atk)",
	},
	{
		"applyDamage(target, dmg)",
		"applyDamage(target, dmg, attacker, atk)",
	},
	{
		"f.poise = math.max(0, f.poise - amount)",
		"f.poise = math.max(0, f.poise - amount * SKILLS.poiseMul(f.char)) -- [ElysiumSkills] Strength poise",
	},
	{
		"local vel = dir * atk.Knockback + Vector3.new(0, atk.Lift, 0)",
		"local vel = (dir * atk.Knockback + Vector3.new(0, atk.Lift, 0)) * SKILLS.poiseMul(target.char) -- [ElysiumSkills]",
	},
	{
		"local atk = LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher))",
		"local atk = skillsCall(SKILLS.scaleAttack, nil, f, LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher))) or LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher)) -- [ElysiumSkills] DEX attack speed",
	},
	{
		'(char:GetAttribute("ResolveRegenMul") or 1)',
		'(char:GetAttribute("ResolveRegenMul") or 1) * (char:GetAttribute("SkillResolveMul") or 1)',
	},
}, [[

---------------------------------------------------------------------------
-- [ElysiumSkills] creatures and spells fight through the same fighters:
--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n }) -> true
--   ServerStorage.CombatNPC:Invoke("attack", model, "Light")
--   ServerStorage.CombatNPC:Invoke("state", model) -> combat state
--   ServerStorage.CombatNPC:Invoke("damage", attackerChar, targetChar, amount, atk) -> HP removed
--     (spells: atk = { Tag = { MAG = 100 }, Fire = true, Poise = n }; respects dodges,
--     blocks (chip), the Gilded Path's NoPvP and dummies' provocation)
---------------------------------------------------------------------------
do
	local npcHook = game:GetService("ServerStorage"):FindFirstChild("CombatNPC") or Instance.new("BindableFunction")
	npcHook.Name = "CombatNPC"
	npcHook.OnInvoke = function(action, a, b, c, d)
		if action == "register" then
			if not (typeof(a) == "Instance" and a:FindFirstChildOfClass("Humanoid") and a:FindFirstChild("HumanoidRootPart")) then return false end
			local f = fighters[a] or register(a, nil)
			local opts = b or {}
			f.creature = opts.creature
			f.customWeapon = opts.weapon
			f.walkSpeed = opts.walkSpeed
			f.weapon = opts.creature and "Creature" or f.weapon
			a:SetAttribute("Weapon", nil)
			updateSpeed(f)
			return true
		elseif action == "attack" then
			local f = fighters[a]
			if f and f.state == "idle" then attack(f, b or "Light") end
			return f and f.state or nil
		elseif action == "state" then
			local f = fighters[a]
			return f and f.state or nil
		elseif action == "damage" then
			local att, t = fighters[a], fighters[b]
			if not t or t.state == "dead" or t.state == "downed" or type(c) ~= "number" or c <= 0 then return 0 end
			if att and att.player and t.player and (inNoPvP(t.root.Position) or inNoPvP(att.root.Position)) then return 0 end
			local tn = now()
			if tn < t.iframesUntil then return 0 end
			if t.provoked and att and att.player then t.provoked[att] = tn + CFG.DummyEngageTime end
			local atk = type(d) == "table" and d or {}
			local before = t.hum.Health
			if t.blocking then
				applyDamage(t, c * CFG.BlockChip, att, atk)
				remote:FireAllClients("Blocked", t.char, (att and att.char) or t.char)
			else
				applyDamage(t, c, att, atk)
				if t.state ~= "downed" and t.state ~= "dead" then
					if (atk.Poise or 0) > 0 and damagePoise(t, atk.Poise) then
						t.guardBrokenUntil = tn + CFG.GuardBreakStun
						t.poise = CFG.MaxPoise
						stun(t, CFG.GuardBreakStun)
					end
				end
				remote:FireAllClients("Hit", t.char, (att and att.char) or t.char, nil, "Light", false)
			end
			return math.max(0, before - t.hum.Health)
		end
		return nil
	end
	npcHook.Parent = game:GetService("ServerStorage")
end
]])

-- GameServer --------------------------------------------------------------
patch(SSS:FindFirstChild("GameServer"), "GameServer", {
	{
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n',
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n'
			.. '-- [ElysiumSkills] Strength, Dexterity, Magic Attunement, Hunting\n'
			.. 'local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))\n',
	},
	{
		"styles = c.styles, -- [ElysiumFight]\n",
		"styles = c.styles, -- [ElysiumFight]\n\t\t\t\tskills = SKILLS.pack(c), -- [ElysiumSkills]\n",
	},
	{
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n",
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n\t\t\tSKILLS.unpackInto(profile.slots[i], c) -- [ElysiumSkills]\n",
	},
	{
		"\tentry.slot = slot\n",
		"\tentry.slot = slot\n\tSKILLS.onPlay(player, c) -- [ElysiumSkills] skill levels and bonuses\n",
	},
	{
		"local capacity = ITEMS.Carry.Base + (a.Strength or 0) * ITEMS.Carry.PerStrength\n",
		"local capacity = ITEMS.Carry.Base -- [ElysiumSkills] old Strength stat retired; the Strength skill sets carry now\n",
	},
	{
		"+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus\n",
		"+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus\n\tcapacity *= SKILLS.carryMul(c) -- [ElysiumSkills] Strength skill\n",
	},
}, [[

-- [ElysiumSkills] hand the skills service the profile functions
SKILLS.init({ current = current, sync = sync, notify = notify })
]])

-- EquipmentService ----------------------------------------------------------
patch(SSS:FindFirstChild("EquipmentService"), "EquipmentService", {
	{
		"\tif not EQ.isEquipment(def) then return false end\n",
		[[	if not EQ.isEquipment(def) then return false end
	do -- [ElysiumSkills] skill gates (heavy armour, robes, implants)
		local mod = game:GetService("ServerScriptService"):FindFirstChild("SkillService")
		local okS, SK = false, nil
		if mod then okS, SK = pcall(require, mod) end
		if okS and SK then
			local ok, why = SK.canWear(player, s.id, def)
			if not ok then
				api.notify(player, why)
				return false
			end
		end
	end
]],
	},
	{
		"\t\tif not ok then return false, why end\n\t\tlocal u = BODY.Upgrades[upgradeId]\n",
		[[		if not ok then return false, why end
		do -- [ElysiumSkills] implants that need skill levels
			local mod = game:GetService("ServerScriptService"):FindFirstChild("SkillService")
			local okS, SK = false, nil
			if mod then okS, SK = pcall(require, mod) end
			if okS and SK then
				local ok2, why2 = SK.canInstallImplant(player, upgradeId)
				if not ok2 then return false, why2 end
			end
		end
		local u = BODY.Upgrades[upgradeId]
]],
	},
})

-- ItemData ----------------------------------------------------------------
patch(RS:FindFirstChild("ItemData"), "ItemData", {
	{ "\nreturn {\n\tItems = Items,", [[

-- [ElysiumSkills] hunting materials (hides, meat, bones, horns, fangs, feathers, sinew, rare parts)
do
	local skills = script.Parent:FindFirstChild("Skills")
	local data = skills and skills:FindFirstChild("SkillData")
	if data then require(data).install(Items) end
end

return {
	Items = Items,]] },
})

-- EquipmentClient -----------------------------------------------------------
patch(SPS:FindFirstChild("EquipmentClient"), "EquipmentClient", {
	{
		'end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")\n',
		'end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")\n'
			.. '-- [ElysiumSkills] opens the Skills window (SkillsClient)\n'
			.. 'UI.button("Skills", function()\n'
			.. '\tlocal sc = player.PlayerScripts:FindFirstChild("SkillsClient")\n'
			.. '\tlocal hook = sc and sc:FindFirstChild("ToggleSkills")\n'
			.. '\tif hook then hook:Fire() end\n'
			.. 'end, { LayoutOrder = 11, Size = UDim2.fromOffset(120, 38), Parent = tabRow }, "ghost")\n',
	},
})

-- ElysiumUI icons -----------------------------------------------------------
patch(RS:FindFirstChild("ElysiumUI"), "ElysiumUI", {
	{
		'\telseif shape == "loaf" then\n',
		[[	elseif shape == "hide" then -- [ElysiumSkills] hunting icons
		local h = part(Vector2.new(0.5, 0.52), Vector2.new(0.56, 0.5), c, 8, 10)
		part(Vector2.new(0.26, 0.3), Vector2.new(0.14, 0.14), c, 30, 4)
		part(Vector2.new(0.74, 0.3), Vector2.new(0.14, 0.14), c, -30, 4)
		part(Vector2.new(0.28, 0.74), Vector2.new(0.14, 0.14), c, -20, 4)
		part(Vector2.new(0.72, 0.74), Vector2.new(0.14, 0.14), c, 20, 4)
		UI.stroke(h, c:Lerp(Color3.new(0, 0, 0), 0.35), 1)
	elseif shape == "meat" then
		local m = part(Vector2.new(0.55, 0.45), Vector2.new(0.42, 0.34), c, -25, 99)
		UI.stroke(m, c:Lerp(Color3.new(1, 1, 1), 0.35), 1)
		part(Vector2.new(0.33, 0.66), Vector2.new(0.08, 0.26), Color3.fromHex("#efe6d6"), -45, 3)
	elseif shape == "bone" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.09, 0.5), c, 45, 3)
		for _, p in ipairs({ { 0.3, 0.3 }, { 0.36, 0.24 }, { 0.7, 0.7 }, { 0.64, 0.76 } }) do
			local k = part(Vector2.new(p[1], p[2]), Vector2.new(0.12, 0.12), c, 0, 99)
			UI.new("UIAspectRatioConstraint", { Parent = k })
		end
	elseif shape == "horn" then
		part(Vector2.new(0.45, 0.6), Vector2.new(0.12, 0.4), c, 20, 4)
		part(Vector2.new(0.56, 0.36), Vector2.new(0.09, 0.3), c, 45, 4)
		part(Vector2.new(0.38, 0.34), Vector2.new(0.07, 0.22), c, -25, 4)
	elseif shape == "fang" then
		for i = 0, 2 do
			part(Vector2.new(0.32 + i * 0.18, 0.52), Vector2.new(0.1, 0.34), c, (i - 1) * 12, 6)
		end
	elseif shape == "feather" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.04, 0.66), UI.Color.Muted, 35, 2)
		part(Vector2.new(0.55, 0.44), Vector2.new(0.2, 0.46), c, 35, 99)
	elseif shape == "sinew" then
		for i = 0, 2 do
			part(Vector2.new(0.5, 0.36 + i * 0.14), Vector2.new(0.6, 0.05), c, -10 + i * 10, 3)
		end
	elseif shape == "core" then
		local o = part(Vector2.new(0.5, 0.52), Vector2.new(0.4, 0.4), c, 45, 6)
		UI.new("UIAspectRatioConstraint", { Parent = o })
		UI.stroke(o, c:Lerp(Color3.new(1, 1, 1), 0.5), 2)
	elseif shape == "knife" then
		part(Vector2.new(0.36, 0.66), Vector2.new(0.08, 0.3), UI.Color.Muted, 40, 2)
		part(Vector2.new(0.6, 0.4), Vector2.new(0.12, 0.42), c, 40, 6)
	elseif shape == "loaf" then
]],
	},
})

-- CraftConfig: the Skinning Knife smithing type ------------------------------
local craftFolder = RS:FindFirstChild("Craft")
local craftConfig = craftFolder and craftFolder:FindFirstChild("CraftConfig")
if craftConfig and craftConfig.Source:find("SkinningKnife", 1, true) then
	table.insert(report, "CraftConfig already has SkinningKnife")
else
	patch(craftConfig, "CraftConfig", {
		{
			'\t\tGem = { name = "Cut", station = "Jeweller"',
			[[		-- [ElysiumSkills] Hunting's tool: better metal, more parts, faster skinning, more rare parts (SkillConfig.Knives)
		SkinningKnife = { name = "Skinning Knife", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 1, hits = 4, kind = "tool", tool = "SkinningKnife",
			icon = "knife", metals = { "Copper", "Iron", "Steel", "ColdIron", "Obsidian", "Mithral", "Adamantine" }, base = { Weight = 0.6 },
			note = "Skins game for Hunting: better metal gives more parts, faster skinning and more rare parts." },
		Gem = { name = "Cut", station = "Jeweller"]],
		},
		{
			"C.SupplierTools = { [\"Pickaxe_Copper@Common\"] = 30 }",
			"C.SupplierTools = { [\"Pickaxe_Copper@Common\"] = 30, [\"SkinningKnife_Copper@Common\"] = 20 } -- a starter knife so anyone can hunt (proposed)",
		},
	})
end

-- CraftData: tool icon from the type ----------------------------------------
local craftData = craftFolder and craftFolder:FindFirstChild("CraftData")
patch(craftData, "CraftData", {
	{
		'def.icon = T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")',
		'def.icon = T.icon or (T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")) -- [ElysiumSkills] T.icon',
	},
})

-- CraftClient: the top-right skills panel lists the new skills too ---------
patch(SPS:FindFirstChild("CraftClient"), "CraftClient", {
	{
		'local hudRoot = UI.screen("CraftHUD", 4)\n',
		[[-- [ElysiumSkills] combat and hunting skills join the gathering skills in this panel
local SKILL_CFG, SKILL_DATA
do
	local f = game:GetService("ReplicatedStorage"):FindFirstChild("Skills")
	local okC, rc = pcall(function() return require(f.SkillConfig) end)
	local okD, rd = pcall(function() return require(f.SkillData) end)
	if okC and okD then SKILL_CFG, SKILL_DATA = rc, rd end
end
local HUD_SKILLS = table.clone(C.Skills.Order)
if SKILL_CFG then for _, s in ipairs(SKILL_CFG.Skills.Order) do table.insert(HUD_SKILLS, s) end end
local HUD_EXTRA = 34 * (#HUD_SKILLS - #C.Skills.Order)
local function isNewSkill(s) return SKILL_CFG ~= nil and table.find(SKILL_CFG.Skills.Order, s) ~= nil end
local hudRoot = UI.screen("CraftHUD", 4)
]],
	},
	{ alt = {
		{ "Size = UDim2.fromOffset(230, 104), Visible = false, Parent = hudRoot,",
			"Size = UDim2.fromOffset(230, 104 + HUD_EXTRA), Visible = false, Parent = hudRoot," },
		{ "Size = UDim2.fromOffset(230, 36 + 34 * #C.Skills.Order), Visible = false, Parent = hudRoot,",
			"Size = UDim2.fromOffset(230, 36 + 34 * #HUD_SKILLS), Visible = false, Parent = hudRoot," },
	} },
	{
		"for i, skill in ipairs(C.Skills.Order) do\n\tlocal y = 24 + (i - 1) * 34\n\tlocal name = UI.text(\"Label\", skill, {",
		"for i, skill in ipairs(HUD_SKILLS) do\n\tlocal y = 24 + (i - 1) * 34\n\tlocal name = UI.text(\"Label\", (isNewSkill(skill) and SKILL_CFG.Skills.Names[skill]) or skill, {",
	},
	{
		"\t\tlocal l = D.levelForXp(xp)\n\t\tb.lvl.Text = tostring(l)\n\t\tlocal a, z = D.xpForLevel(l), D.xpForLevel(l + 1)\n\t\tb.fill.Size = UDim2.fromScale(l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1), 1)\n",
		[[		local l, frac
		if isNewSkill(skill) then
			frac, l = SKILL_DATA.progress(skill, xp) -- [ElysiumSkills] own curve (Hunting is 1.3x)
		else
			l = D.levelForXp(xp)
			local a, z = D.xpForLevel(l), D.xpForLevel(l + 1)
			frac = l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1)
		end
		b.lvl.Text = tostring(l)
		b.fill.Size = UDim2.fromScale(frac, 1)
]],
	},
	{ alt = {
		{ 'for _, a in ipairs({ "Gold", "MiningXP", "SmithingXP", "CharacterName" }) do\n',
			'local HUD_WATCH = { "Gold", "MiningXP", "SmithingXP", "CharacterName" }\nfor _, s in ipairs(HUD_SKILLS) do table.insert(HUD_WATCH, s .. "XP") end -- [ElysiumSkills]\nfor _, a in ipairs(HUD_WATCH) do\n' },
		{ 'for _, skill in ipairs(C.Skills.Order) do table.insert(watched, skill .. "XP") end\n',
			'for _, skill in ipairs(HUD_SKILLS) do table.insert(watched, skill .. "XP") end -- [ElysiumSkills]\n' },
	} },
	{ alt = {
		{ "Position = UDim2.new(1, -24, 0, 280), Size = UDim2.fromOffset(260, 20),",
			"Position = UDim2.new(1, -24, 0, 280 + HUD_EXTRA), Size = UDim2.fromOffset(260, 20)," },
		{ "Position = UDim2.new(1, -24, 0, 214 + 34 * #C.Skills.Order), Size",
			"Position = UDim2.new(1, -24, 0, 214 + 34 * #HUD_SKILLS), Size" },
	} },
	{ alt = {
		{ "{ Position = UDim2.new(1, -24, 0, 236), TextTransparency = 1 }",
			"{ Position = UDim2.new(1, -24, 0, 236 + HUD_EXTRA), TextTransparency = 1 }" },
		{ "{ Position = UDim2.new(1, -24, 0, 170 + 34 * #C.Skills.Order), TextTransparency = 1 }",
			"{ Position = UDim2.new(1, -24, 0, 170 + 34 * #HUD_SKILLS), TextTransparency = 1 }" },
	} },
})

return table.concat(report, "\n")
