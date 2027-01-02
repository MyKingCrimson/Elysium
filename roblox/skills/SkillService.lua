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
-- Per character (c.skills): xp = { Strength =, Dexterity =, Magic =, Hunting =, Light =, Medium =, Heavy = },
-- weapons = { [weapon] = xp } for every weapon used ([ElysiumMastery]; SKILLS.weaponLevel(player, weapon) reads both)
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
local RunService = game:GetService("RunService")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local K = D.K
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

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

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local xp = type(raw.xp) == "table" and raw.xp or {}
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
end

function S.init(a) api = a end
function S.pack(c)
	local k = c.skills or defaults(nil)
	return { xp = k.xp, weapons = k.weapons }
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
function S.level(player, skill)
	local k = S.data(player)
	return k and D.levelForXp(skill, k.xp[skill] or 0) or 1
end

function S.levels(player)
	local out = {}
	local k = S.data(player)
	for _, skill in ipairs(ALL) do
		out[skill] = k and D.levelForXp(skill, k.xp[skill] or 0) or 1
	end
	return out
end

-- the multipliers the combat code reads from the character (attributes replicate,
-- so the client shows the same numbers)
local function applyBonuses(player)
	local char = player.Character
	if not char then return end
	local L = S.levels(player)
	local function set(name, v)
		v = math.floor(v * 10000 + 0.5) / 10000
		if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end
	end
	set("SkillRunMul", 1 + D.bonus("Dexterity", "RunSpeed", L.Dexterity))
	set("SkillResolveMul", 1 + D.bonus("Dexterity", "Stamina", L.Dexterity))
	set("SkillPoiseMul", 1 / (1 + D.bonus("Strength", "Poise", L.Strength)))
	set("SkillSpellCost", 1 - D.bonus("Magic", "Cost", L.Magic))
	set("SkillSpellEffect", 1 + D.bonus("Magic", "Effect", L.Magic))
end
S.applyBonuses = applyBonuses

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
	applyBonuses(player)
end

local pending = {} -- [player] = { [skill] = xp } for batched popups
local carryDirty = {}
function S.addXP(player, skill, amount, why)
	local k = S.data(player)
	if not (k and type(amount) == "number" and amount > 0 and amount == amount and k.xp[skill]) then return 0 end
	local before = D.levelForXp(skill, k.xp[skill])
	local cap = D.xpForLevel(skill, K.Skills.MaxLevel) + 200000000
	k.xp[skill] = math.min(k.xp[skill] + amount, cap)
	local after = D.levelForXp(skill, k.xp[skill])
	local p = pending[player] or {}
	pending[player] = p
	p[skill] = (p[skill] or 0) + amount
	player:SetAttribute(skill .. "XP", math.floor(k.xp[skill]))
	if after ~= before then
		player:SetAttribute(skill .. "Level", after)
		applyBonuses(player)
		S.notify(player, ("%s level %d."):format(K.Skills.Names[skill] or skill, after))
		S.fire(player, "LevelUp", skill, after)
		if skill == "Strength" and api.sync then carryDirty[player] = true end
	end
	return amount
end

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
function S.setXP(player, skill, xp)
	local k = S.data(player)
	if not (k and k.xp[skill] and type(xp) == "number") then return false end
	k.xp[skill] = math.max(0, xp)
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
		for player in pairs(carryDirty) do
			carryDirty[player] = nil
			if player.Parent and api.sync then pcall(api.sync, player) end
		end
	end
end)

function S.onPlay(player, c)
	c.skills = c.skills or defaults(nil)
	S.publish(player)
end

-- the Strength carry bonus (GameServer's carry limit x this)
function S.carryMul(c)
	local k = c and c.skills
	if not k then return 1 end
	return 1 + D.bonus("Strength", "Carry", D.levelForXp("Strength", k.xp.Strength or 0))
end

---------------------------------------------------------------------------
-- Gates
---------------------------------------------------------------------------
function S.canWear(player, id, def)
	local gate = D.gateFor(id, def or DEF[id])
	if not gate then return true end
	return D.meetsGate(gate, S.levels(player))
end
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

local function isPlayerFighter(f) return f and f.player ~= nil end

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

function S.scaleAttack(f, atk)
	if not (f and f.player and atk) then return atk end
	local shares = D.shares(S.tagOf(f, atk))
	local dex = shares and shares.Dexterity
	if not dex then return atk end
	local mul = 1 + dex * D.bonus("Dexterity", "AttackSpeed", S.level(f.player, "Dexterity"))
	if mul <= 1.0001 then return atk end
	local out = table.clone(atk)
	out.Windup = atk.Windup / mul
	out.Recovery = atk.Recovery / mul
	return out
end

function S.outgoing(attacker, target, amount, atk)
	if not (attacker and attacker.player and type(amount) == "number") then return amount end
	local shares = D.shares(S.tagOf(attacker, atk))
	if not shares then return amount end
	local pvp = target and target.player ~= nil
	return amount * D.damageMul(shares, S.levels(attacker.player), pvp)
end

function S.poiseMul(char)
	return char and char:GetAttribute("SkillPoiseMul") or 1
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
function S.heal(healer, char, amount)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, before + amount)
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

local creatureListeners = {}
function S.onCreatureDamaged(fn) table.insert(creatureListeners, fn) end

function S.damaged(target, attacker, before, after, requested, atk)
	if not (target and target.hum) then return end
	local eff = math.max(0, (before or 0) - math.max(after or 0, 0))
	if before <= 0 then eff = 0 end -- already dead
	-- players hurt by hostile NPCs and creatures build a wound pool (heal XP)
	if target.player and eff > 0 and hostileSource(attacker) then
		wounds[target.char] = (wounds[target.char] or 0) + eff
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
	local shares = D.shares(S.tagOf(attacker, atk))
	if not shares then return end
	local player = attacker.player
	local function factor(lvl) -- what a target is worth to a skill of this level
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then return 0 end
		return mult * D.levelPenalty(lvl, tLevel)
	end
	if not (atk and atk.Tag) then S.addWeaponXP(player, attacker.weapon, eligible * K.CombatXP.XPPerDamage, factor) end -- [ElysiumMastery] spells train no weapon
	for skill, share in pairs(shares) do
		local xp = eligible * share * K.CombatXP.XPPerDamage * factor(S.level(player, skill))
		if xp > 0 then S.addXP(player, skill, xp, "combat") end
	end
end

Players.PlayerRemoving:Connect(function(p)
	pending[p] = nil
	carryDirty[p] = nil
end)

return S
