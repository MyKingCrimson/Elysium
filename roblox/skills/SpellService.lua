-- Elysium: Ringbearers — placeholder spells, mana and Magic Attunement XP (server)
-- Put this ModuleScript in ServerScriptService, named "SpellService".
--
-- There is no spell system yet, so three placeholder spells stand in for one
-- (SkillConfig.Spells): Ember Bolt (damage, fire), Mend (heal) and Aegis
-- (shield). They exist so Magic Attunement can be levelled and tested:
--   * spell damage goes through CombatServer (ServerStorage.CombatNPC "damage"),
--     so it is scaled, shielded and recorded by the same damage ledger as weapons
--   * mana cost x SkillSpellCost, heals / shields / durations x SkillSpellEffect
--   * every successful cast gives CastShare x base cost as flat XP, at most once
--     per CastCooldown per spell
--   * heals give XP only for wounds hostile NPCs or creatures dealt (SkillService.heal)
--   * shields give XP only for hostile damage they absorb (SkillService.absorb)
-- The client sends only "cast <spellId> <aim direction>"; the server picks the target.
-- Spells with via = "Magic" (Mend) are not run here: MagicService runs them (cast time, effect, limbs)
-- and asks this module for the mana and the XP (magicCheck, magicLanded, allyAhead).

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local SP = {}
local S, K, D
local state = {} -- [player] = { cd = { [spell] = t }, xpAt = { [spell] = t }, lastCast = t }

local function now() return os.clock() end

local function combat(...)
	local hook = ServerStorage:FindFirstChild("CombatNPC")
	if not hook then return nil end
	local ok, res = pcall(hook.Invoke, hook, ...)
	if not ok then warn("SpellService: CombatNPC failed: " .. tostring(res)) return nil end
	return res
end

local function stOf(player)
	local s = state[player]
	if not s then
		s = { cd = {}, xpAt = {}, lastCast = -math.huge }
		state[player] = s
	end
	return s
end

function SP.initCharacter(player, char)
	char:SetAttribute("MaxMana", K.Mana.Max)
	char:SetAttribute("Mana", K.Mana.Max)
end

-- every Humanoid model a bolt could hit: characters, dummies, NPCs, creatures
local function candidates()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(out, p.Character) end
	end
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(m) then table.insert(out, m) end
	end
	local cf = workspace:FindFirstChild("Creatures")
	if cf then
		for _, m in ipairs(cf:GetChildren()) do
			if m:IsA("Model") and not m:GetAttribute("Corpse") then table.insert(out, m) end
		end
	end
	return out
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

-- nearest live model in front within range and cone, with line of sight
local function pickTarget(char, dir, range, cone, wantPlayer)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local best, bd
	for _, m in ipairs(candidates()) do
		if m ~= char then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			local isPlayer = Players:GetPlayerFromCharacter(m) ~= nil
			if hum and r and hum.Health > 0 and (wantPlayer == nil or wantPlayer == isPlayer) then
				local off = r.Position - origin
				local d = off.Magnitude
				if d <= range and d > 0.1 and off.Unit:Dot(dir) >= cone then
					losParams.FilterDescendantsInstances = { char, m }
					local hit = workspace:Raycast(origin, off, losParams)
					if not hit or (hit.Instance and not hit.Instance.CanCollide) then
						if not bd or d < bd then best, bd = m, d end
					end
				end
			end
		end
	end
	return best
end

local function magicService()
	local module = game:GetService("ServerScriptService"):FindFirstChild("MagicService")
	local ok, result = pcall(function() return module and require(module) end)
	return ok and result or nil
end

-- MagicService: may this player start the spell? (mana; its own cooldown and rules are MagicService's)
function SP.magicCheck(player, spellId)
	local spell = K.Spells[spellId]
	if not (spell and spell.via == "Magic") then return true end
	local char = player.Character
	if not char then return false end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	if (char:GetAttribute("Mana") or 0) < cost then return false, "Not enough mana." end
	return true
end

-- MagicService: the spell landed. Pays the mana, heals through the skill (bonus and XP), gives the cast XP.
function SP.magicLanded(player, spellId, target, heal)
	local spell = K.Spells[spellId]
	local char = player.Character
	if not (spell and char) then return 0 end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	char:SetAttribute("Mana", math.max(0, (char:GetAttribute("Mana") or 0) - cost))
	local healed = 0
	if heal and heal > 0 and target then
		healed = S.heal(player, target, heal * (char:GetAttribute("SkillSpellEffect") or 1))
	end
	local st = stOf(player)
	local t = now()
	st.lastCast = t
	if t - (st.xpAt[spellId] or -math.huge) >= K.SpellXP.CastCooldown then
		st.xpAt[spellId] = t
		S.addXP(player, "Magic", spell.cost * K.SpellXP.CastShare, "cast")
	end
	return healed
end

-- MagicService: the ally player in front of the caster within the spell's range, or nil (the caster then).
function SP.allyAhead(player, spellId, dir)
	local spell = K.Spells[spellId]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (spell and root) then return nil end
	return pickTarget(char, dir or root.CFrame.LookVector, spell.range or 28, 0.8, true)
end

-- returns ok, reason
function SP.cast(player, spellId, aim)
	local spell = K.Spells[spellId]
	if not spell then return false, "No such spell." end
	if spell.via == "Magic" then
		local magic = magicService()
		local char = player.Character
		if not (magic and char) then return false, "Not ready." end
		local dir = typeof(aim) == "Vector3" and aim.Magnitude > 0.5 and aim.Magnitude < 2 and aim == aim and aim.Unit or nil
		return magic.cast(char, spellId, SP.allyAhead(player, spellId, dir))
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return false end
	local cs = char:GetAttribute("CombatState")
	if cs and cs ~= "idle" then return false, "Busy." end
	if char:GetAttribute("Skinning") then return false end
	local st = stOf(player)
	local t = now()
	if t < (st.cd[spellId] or 0) then return false, "Not ready." end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	local mana = char:GetAttribute("Mana") or 0
	if mana < cost then return false, "Not enough mana." end
	local effect = char:GetAttribute("SkillSpellEffect") or 1

	-- aim: the client's camera direction, flattened a little toward the character's facing
	local dir = root.CFrame.LookVector
	if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 and aim.Magnitude < 2 and aim == aim then
		dir = aim.Unit
	end

	local result = { spell = spellId }
	if spell.kind == "damage" then
		local target = pickTarget(char, dir, spell.range, spell.cone, nil)
		result.from = root.Position + Vector3.new(0, 1.5, 0)
		if target then
			local r = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
			result.to = r and r.Position or (result.from + dir * spell.range)
			result.target = target
			local atk = { Tag = spell.tag, Fire = spell.fire == true, Poise = spell.poise or 0, Damage = spell.damage, Spell = spellId }
			result.dealt = combat("damage", char, target, spell.damage, atk) or 0
		else
			result.to = result.from + dir * spell.range
		end
	elseif spell.kind == "heal" then
		local target = pickTarget(char, dir, spell.range, 0.8, true) or char
		local healed, xp = S.heal(player, target, spell.heal * effect)
		result.target, result.healed, result.xp = target, healed, xp
	elseif spell.kind == "shield" then
		S.setShield(char, spell.shield * effect, spell.duration * effect, player)
		result.target = char
	end

	char:SetAttribute("Mana", math.max(0, mana - cost))
	st.cd[spellId] = t + spell.cooldown
	st.lastCast = t
	-- flat cast XP, rate limited per spell
	if t - (st.xpAt[spellId] or -math.huge) >= K.SpellXP.CastCooldown then
		st.xpAt[spellId] = t
		S.addXP(player, "Magic", spell.cost * K.SpellXP.CastShare, "cast")
	end
	return true, result
end

function SP.state(player) return stOf(player) end
-- tests: forget cooldowns and refill mana
function SP.reset(player)
	state[player] = nil
	local char = player.Character
	if char then char:SetAttribute("Mana", char:GetAttribute("MaxMana") or K.Mana.Max) end
end

function SP.init(service)
	S = service
	K, D = S.K, S.D
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then return end
		local step = acc
		acc = 0
		local t = now()
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			if char and char:GetAttribute("MaxMana") then
				local st = state[p]
				if not st or t - st.lastCast >= K.Mana.RegenDelay then
					local m, mx = char:GetAttribute("Mana") or 0, char:GetAttribute("MaxMana")
					if m < mx then char:SetAttribute("Mana", math.min(mx, m + K.Mana.Regen * step)) end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) state[p] = nil end)
end

return SP
