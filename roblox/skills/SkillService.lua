-- Elysium: Ringbearers — combat and gathering skills: XP, bonuses, gates, damage attribution (server)
-- Put this ModuleScript in ServerScriptService, named "SkillService".
--
-- GameServer owns the profile and calls in here ([ElysiumSkills] patches):
--   SKILLS.init(api)                 api = { current, sync, notify }
--   SKILLS.pack(c) / SKILLS.unpackInto(slot, raw)   the "skills" part of a character save
--   SKILLS.onPlay(player, c)         a character slot starts
--   SKILLS.carryMul(c)               carry limit multiplier (Strength)
-- The save is GameServer's session-locked profile, so skill XP is written with
-- the rest of the character (and the craft data) in one UpdateAsync.
--
-- CombatServer calls the damage hooks ([ElysiumSkills] patch) with its fighter
-- tables (f.char, f.player, f.weapon, f.creature, f.hum ...):
--   SKILLS.scaleAttack(f, atk) -> atk     DEX attack speed
--   SKILLS.outgoing(attacker, target, amount, atk) -> amount   STR / DEX / MAG damage
--   SKILLS.absorb(target, amount, attacker) -> amount          Aegis shields
--   SKILLS.damaged(target, attacker, before, after, requested, atk)   XP and kill credit
--   SKILLS.poiseMul(char)                 poise damage and knockback taken
--   SKILLS.use(f, deed, other)            a dodge or a broken guard ([ElysiumProgression])
-- [ElysiumProgression] fighting skills are STATS now (0 to 150, ProgressionService, c.build): fighting gives one combat XP,
-- the Combat Rating rises with it and the points go where the fighting was. level(), levels() and the <Skill>Level
-- attributes still answer for Strength, Dexterity, Magic, Light, Medium and Heavy. Hunting and Alchemy are jobs: their XP
-- lies in the player's account, shared by every character (c.skills.xp is that table).
-- Per character (c.skills): weapons = { [weapon] = xp } for every weapon used ([ElysiumMastery]; SKILLS.weaponLevel(player, weapon))
--
-- Phase 1 rules (the damage ledger):
--   * XP comes only from HP that was actually removed (before - after).
--     Overkill, damage a shield took, damage to invulnerable or dead targets: 0.
--   * Per target, XP-eligible damage is capped at its max HP for its whole life,
--     so healing a creature (or a dummy getting back up) never makes more XP.
--   * Only creatures and hostile NPCs give full XP. Players give 0. Dummies give
--     CombatXP.Dummy.Mult while the skill is below Dummy.UntilLevel.
--   * Targets far below the skill's level give less (CombatXP.LevelPenalty).
--   * Hybrid attacks split the XP by their tag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local K = D.K
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService")) -- [ElysiumProgression]

local S = { D = D, K = K, PROG = PROG }
local api = {}

-- the jobs kept here (Hunting, Alchemy); [ElysiumMastery] the levels at which attacks look adept and master
local ALL = K.Skills.Order
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADES = { { name = "adept" }, { name = "master" } }
do
	local mod = ReplicatedStorage:FindFirstChild("AnimConfig")
	local ok, cfg = pcall(function() return mod and require(mod) end)
	local from = ok and cfg and cfg.Mastery and cfg.Mastery.From or {}
	for i, g in ipairs(GRADES) do g.from = from[i + 1] or math.huge end
end

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local out = { xp = {}, weapons = {} } -- xp: the account's table takes its place when the slot starts
	for weapon in pairs(K.Mastery.Class) do -- [ElysiumMastery] weapons no longer in the game are dropped
		local v = type(raw.weapons) == "table" and tonumber(raw.weapons[weapon]) or 0
		if v == v and v > 0 then out.weapons[weapon] = v end
	end
	return out
end

function S.init(a)
	api = a
	PROG.init(a)
end
function S.pack(c)
	local k = c.skills or defaults(nil)
	return { weapons = k.weapons }
end
function S.unpackInto(slot, raw)
	slot.skills = defaults(raw and raw.skills)
end

function S.current(player)
	return api.current and api.current(player) or nil
end
function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.skills = c.skills or defaults(nil)
	return c.skills, c
end
function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

local event -- RemoteEvent (SkillServer sets it)
function S.setEvent(ev) event = ev end
function S.fire(player, ...)
	if event and player and player.Parent then event:FireClient(player, ...) end
end

---------------------------------------------------------------------------
-- Levels, XP, published attributes
---------------------------------------------------------------------------
-- a stat's value (never below 1) or a job's level
function S.level(player, skill)
	if PROG.R.stat(skill) then return PROG.level(player, skill) end
	local k = S.data(player)
	return k and D.levelForXp(skill, k.xp[skill] or 0) or 1
end

local FIGHTING = { "Strength", "Dexterity", "Magic", "Light", "Medium", "Heavy" }
function S.levels(player)
	local out = {}
	for _, skill in ipairs(FIGHTING) do out[skill] = PROG.level(player, skill) end
	for _, skill in ipairs(ALL) do out[skill] = S.level(player, skill) end
	return out
end

-- the numbers combat, magic and movement read from the character
S.applyBonuses = PROG.apply

-- [ElysiumMastery] how well this character knows a weapon: its own level and its class level together
function S.weaponLevel(player, weapon)
	local k = S.data(player)
	if not k then return 1 end
	local own = D.levelForXp("Weapon", k.weapons and k.weapons[weapon] or 0)
	local class = K.Mastery.Class[weapon]
	return class and D.mastery(own, math.min(PROG.level(player, class), K.Skills.MaxLevel)) or own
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
	PROG.publish(player)
end

local pending = {} -- [player] = { [skill] = xp } for batched popups
local function popup(player, skill, amount)
	local p = pending[player] or {}
	pending[player] = p
	p[skill] = (p[skill] or 0) + amount
end
-- [ElysiumProgression] combat XP: the rating rises with it, and stat says where the points go (nil: told before)
function S.addCombatXP(player, stat, amount)
	if not (type(amount) == "number" and amount > 0 and amount == amount) then return 0 end
	if stat then PROG.use(player, stat, amount) end
	if PROG.award(player, amount) <= 0 then return 0 end
	popup(player, "Combat", amount)
	return amount
end
function S.addXP(player, skill, amount, why)
	if PROG.R.stat(skill) then
		-- a cast that hit nothing teaches where the points go, not more: only enemies of the world give combat XP
		if why == "cast" then
			if PROG.inFight(player) then PROG.use(player, skill, amount) end
			return 0
		end
		return S.addCombatXP(player, skill, amount)
	end
	local k = S.data(player)
	if not (k and type(amount) == "number" and amount > 0 and amount == amount and k.xp[skill]) then return 0 end
	amount *= PROG.jobBonus(player, skill)
	local before = D.levelForXp(skill, k.xp[skill])
	local cap = D.xpForLevel(skill, K.Skills.MaxLevel) + 200000000
	k.xp[skill] = math.min(k.xp[skill] + amount, cap)
	local after = D.levelForXp(skill, k.xp[skill])
	popup(player, skill, amount)
	player:SetAttribute(skill .. "XP", math.floor(k.xp[skill]))
	if after ~= before then
		player:SetAttribute(skill .. "Level", after)
		PROG.jobChanged(player)
		S.notify(player, ("%s level %d."):format(K.Skills.Names[skill] or skill, after))
		S.fire(player, "LevelUp", skill, after)
	end
	return amount
end

-- [ElysiumMastery] one hit with a weapon: the weapon learns
function S.addWeaponXP(player, weapon, base, factor)
	local k = S.data(player)
	local class = K.Mastery.Class[weapon]
	if not (k and class and type(base) == "number" and base > 0 and base == base) then return end
	k.weapons = k.weapons or {}
	local before = S.weaponLevel(player, weapon)
	local had = k.weapons[weapon] or 0
	local cap = D.xpForLevel("Weapon", K.Skills.MaxLevel)
	k.weapons[weapon] = math.min(had + base * factor(D.levelForXp("Weapon", had)), cap)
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

-- [ElysiumStats] set one weapon's own XP directly (admin / tests)
function S.setWeaponXP(player, weapon, xp)
	local k = S.data(player)
	if not (k and K.Mastery.Class[weapon] and type(xp) == "number" and xp == xp) then return false end
	k.weapons = k.weapons or {}
	k.weapons[weapon] = xp > 0 and math.min(xp, D.xpForLevel("Weapon", K.Skills.MaxLevel)) or nil
	S.publish(player)
	return true
end

-- set XP directly (admin / tests)
function S.setXP(player, skill, xp)
	if type(xp) ~= "number" then return false end
	local stat = PROG.R.stat(skill)
	if stat then return (PROG.admin(player, "stat", { id = stat, level = D.levelForXp(skill, xp) })) end
	local k = S.data(player)
	if not (k and k.xp[skill]) then return false end
	k.xp[skill] = math.max(0, xp)
	PROG.jobChanged(player)
	S.publish(player)
	if api.sync then api.sync(player) end
	return true
end

task.spawn(function()
	while true do
		task.wait(K.CombatXP.PopupEvery)
		for player, p in pairs(pending) do
			pending[player] = nil
			if player.Parent then
				for skill, amount in pairs(p) do S.fire(player, "XP", skill, amount) end
			end
		end
	end
end)

function S.onPlay(player, c)
	c.skills = c.skills or defaults(nil)
	PROG.onPlay(player, c) -- the build, the shared jobs, hands of cards that are owed
	S.publish(player)
end

-- the Strength carry bonus (GameServer's carry limit x this), and what cards add on top
function S.carryMul(c)
	return PROG.carry(c)
end

---------------------------------------------------------------------------
-- Gates
---------------------------------------------------------------------------
-- [ElysiumProgression] owner's ruling Dec 31: armour is never locked by a skill; weight is what it costs
function S.canWear() return true end
function S.canInstallImplant(player, upgradeId)
	local u = K.Gates.Implants[upgradeId]
	if not (u and u.skill) then return true end
	return D.meetsGate(u.skill, S.levels(player))
end

---------------------------------------------------------------------------
-- Combat hooks
---------------------------------------------------------------------------
-- the item def in the active hotbar slot (forged weapons carry their metal)
function S.heldDef(player)
	local c = S.current(player)
	local inv = c and c.inv
	local s = inv and inv.active and inv.active > 0 and inv.bar[inv.active]
	return s and DEF[s.id] or nil, s and s.id
end

-- scaling tag of an attack: atk.Tag (spells), or the fighter's weapon
function S.tagOf(f, atk)
	if atk and atk.Tag then return atk.Tag end
	if not f or f.creature then return nil end
	local def = f.player and S.heldDef(f.player) or nil
	return D.weaponTag(f.weapon, def)
end

-- what kind of target f is for XP: creature | hostile | dummy | player | neutral
function S.classify(f)
	if not f then return "neutral" end
	if f.player then return "player" end
	if f.creature then return "creature" end
	local char = f.char
	local mode = char and char:GetAttribute("NpcMode")
	if char and (char:GetAttribute("Hostile") == true or mode == "bandit") then return "hostile" end
	if f.provoked or mode == "training" or mode == "passive" or mode == "wanderer"
		or (char and char.Name == "Training Dummy") then
		return "dummy"
	end
	return "neutral"
end
local function hostileSource(f)
	local k = S.classify(f)
	return k == "creature" or k == "hostile"
end
S.hostileSource = hostileSource

-- attacks keep their timing: a parry window must not depend on the attacker's stats
function S.scaleAttack(_, atk) return atk end

-- weapon class of a blow, and the share of it that a silver or gold blade deals as magic
local function classOf(f, atk)
	if atk and atk.Tag then
		if (atk.Tag.MAG or 0) > 0 then return "Spell", 0 end
	end
	if not f or f.creature then return nil, 0 end
	local weapon = f.weapon
	if weapon == "Fists" then return "Fists", 0 end
	local tag = D.weaponTag(weapon, f.player and S.heldDef(f.player) or nil)
	local total = 0
	for _, v in pairs(tag or {}) do total += v end
	return K.Mastery.Class[weapon], total > 0 and (tag.MAG or 0) / total or 0
end

function S.outgoing(attacker, target, amount, atk)
	if not (attacker and attacker.player and type(amount) == "number") then return amount end
	local class, magic = classOf(attacker, atk)
	if not class then return amount end
	return amount * PROG.damage(attacker.player, class, magic, target ~= nil and target.player ~= nil)
end

function S.poiseMul(char)
	if not char then return 1 end
	local mul = char:GetAttribute("SkillPoiseMul") or 1
	local more = (char:GetAttribute("PlatePoise") or 0) * (char:GetAttribute("WornPlate") or 0) + (char:GetAttribute("BareChest") and char:GetAttribute("BarePoise") or 0) -- [ElysiumCards]
	return more > 0 and 1 / (1 / mul + more / 100) or mul
end

---------------------------------------------------------------------------
-- Shields (Aegis) and wound pools (heal XP)
---------------------------------------------------------------------------
local shields = setmetatable({}, { __mode = "k" }) -- [char] = { hp, untilT, caster }
local wounds = setmetatable({}, { __mode = "k" }) -- [char] = hostile damage not yet healed for XP

function S.setShield(char, hp, duration, caster)
	shields[char] = { hp = hp, untilT = os.clock() + duration, caster = caster }
	char:SetAttribute("Shield", math.floor(hp))
	task.delay(duration, function()
		local s = shields[char]
		if s and os.clock() >= s.untilT - 0.01 then
			shields[char] = nil
			if char.Parent then char:SetAttribute("Shield", nil) end
		end
	end)
end

function S.absorb(target, amount, attacker)
	local char = target and target.char
	local s = char and shields[char]
	if not s or os.clock() > s.untilT or amount <= 0 then return amount, 0 end
	local took = math.min(s.hp, amount)
	s.hp -= took
	if s.hp <= 0.001 then
		shields[char] = nil
		char:SetAttribute("Shield", nil)
	else
		char:SetAttribute("Shield", math.floor(s.hp))
	end
	-- the caster learns from shield points that stopped hostile damage
	if took > 0 and s.caster and s.caster.Parent and hostileSource(attacker) then
		S.addXP(s.caster, "Magic", took * K.SpellXP.ShieldXPPerPoint, "shield")
	end
	return amount - took, took
end

-- heal a character; XP for the healer from hostile wounds only. Returns healed, xp
-- late: healing that a card had put off (S.medicine, set by AbilityService)
function S.heal(healer, char, amount, late)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local receiver = Players:GetPlayerFromCharacter(char)
	if healer and receiver and receiver ~= healer and PROG.awake(receiver, "ColdShoulder") then return 0, 0 end -- [ElysiumCards]
	if not late and S.medicine and S.medicine(char, amount, function(n) S.heal(healer, char, n, true) end) then return 0, 0 end -- [ElysiumCards] Late Medicine
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, before + amount * (char:GetAttribute("SkillHealMul") or 1))
	local healed = hum.Health - before
	local pool = wounds[char] or 0
	local eligible = math.min(healed, pool)
	wounds[char] = pool - eligible
	local xp = 0
	if eligible > 0 and healer then
		xp = S.addXP(healer, "Magic", eligible * K.SpellXP.HealXPPerPoint, "heal")
	end
	return healed, xp
end
function S.wounds(char) return wounds[char] or 0 end

---------------------------------------------------------------------------
-- The damage ledger
---------------------------------------------------------------------------
local ledgers = setmetatable({}, { __mode = "k" }) -- [target char] = ledger
-- ledger = { maxHp, credited (XP-eligible total), dealt = { [player] = effective }, last = {fire, overkill, player} }
local function ledgerOf(f)
	local l = ledgers[f.char]
	if not l then
		l = { maxHp = f.hum.MaxHealth, credited = 0, dealt = {}, last = nil }
		ledgers[f.char] = l
	end
	return l
end
function S.ledger(char) return ledgers[char] end

local function targetInfo(f)
	local kind = S.classify(f)
	if kind == "creature" then
		local c = K.Creatures[f.creature]
		return kind, c and c.xpMult or 1, c and c.level or 1
	elseif kind == "hostile" then
		return kind, K.CombatXP.HostileNpcMult, (f.char:GetAttribute("Level") or K.CombatXP.HostileNpcLevel)
	elseif kind == "dummy" then
		return kind, K.CombatXP.Dummy.Mult, K.CombatXP.Dummy.Level
	end
	return kind, 0, 1
end
S.targetInfo = targetInfo

local USE, RATE = PROG.R.C.Use, PROG.R.C.Rating
local creatureListeners = {}
function S.onCreatureDamaged(fn) table.insert(creatureListeners, fn) end

function S.damaged(target, attacker, before, after, requested, atk)
	if not (target and target.hum) then return end
	local eff = math.max(0, (before or 0) - math.max(after or 0, 0))
	if before <= 0 then eff = 0 end -- already dead
	-- players hurt by hostile NPCs and creatures build a wound pool (heal XP), and learn to take it
	if target.player and eff > 0 and hostileSource(attacker) then
		wounds[target.char] = (wounds[target.char] or 0) + eff
		PROG.fight(target.player)
		PROG.use(target.player, "Vigor", eff * USE.Taken)
	end
	if not (attacker and attacker.player) then return end
	local l = ledgerOf(target)
	l.dealt[attacker.player] = (l.dealt[attacker.player] or 0) + eff
	l.last = { player = attacker.player, fire = atk and atk.Fire == true, overkill = math.max(0, (requested or 0) - (before or 0)), killed = (after or 1) <= 0 }
	if target.creature then
		for _, fn in ipairs(creatureListeners) do task.spawn(fn, target, attacker, eff, l) end
	end
	-- XP
	local kind, mult, tLevel = targetInfo(target)
	if mult <= 0 or eff <= 0 then return end
	local eligible = math.min(eff, math.max(0, l.maxHp - l.credited))
	if eligible <= 0 then return end
	l.credited += eligible
	local class = classOf(attacker, atk)
	if not class then return end
	local player = attacker.player
	local function factor(lvl) -- what a target is worth to a skill of this level
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then return 0 end
		return mult * D.levelPenalty(lvl, tLevel)
	end
	if class ~= "Spell" then S.addWeaponXP(player, attacker.weapon, eligible * K.CombatXP.XPPerDamage, factor) end -- [ElysiumMastery] spells train no weapon
	-- [ElysiumProgression] one combat XP for the blow; what it was made of decides where the points go
	local xp = eligible * K.CombatXP.XPPerDamage * factor(math.max(1, PROG.rating(player) * RATE.CreatureScale))
	if xp <= 0 then return end
	if kind ~= "dummy" then PROG.fight(player) end
	if class == "Spell" then
		PROG.use(player, "Attunement", xp * USE.Spell)
	else
		if class ~= "Fists" then PROG.use(player, class, xp * USE.Class) end
		local swing = attacker.atk and attacker.atk.kind
		if swing == "heavy" or swing == "finisher" or swing == "skill" or swing == "air" or class == "Heavy" then
			PROG.use(player, "Strength", xp * USE.Heavy)
		else
			PROG.use(player, "Dexterity", xp * USE.Light)
		end
		PROG.use(player, "Endurance", (atk and atk.Cost or 0) * USE.Stamina)
	end
	local hum = attacker.hum
	if l.last.killed and hum and hum.Health < hum.MaxHealth * 0.25 then
		PROG.use(player, "Willpower", l.maxHp * USE.LastQuarter * mult)
	end
	S.addCombatXP(player, nil, xp)
end

-- [ElysiumProgression] deeds without damage. deed: "dodge" (f slipped a blow of other), "guard" (f broke other's guard),
-- "block" (f held a blow of other; amount = stamina it cost)
function S.use(f, deed, other, amount)
	if not (f and f.player and hostileSource(other)) then return end
	PROG.fight(f.player)
	if deed == "dodge" then
		PROG.use(f.player, "Dexterity", USE.Dodge)
	elseif deed == "guard" then
		PROG.use(f.player, "Strength", USE.GuardBreak)
	elseif deed == "block" then
		PROG.use(f.player, "Endurance", (amount or 0) * USE.Stamina)
	end
end

Players.PlayerRemoving:Connect(function(p)
	pending[p] = nil
end)

return S
