-- Elysium: Ringbearers — limb damage (server)
-- Put this ModuleScript in ServerScriptService, named "LimbService".
-- CombatServer requires it: every clean hit calls LimbService.hit, a blocked or
-- parried one LimbService.fought, and it reads what a wound costs from the
-- character's attributes. GameServer calls LimbService.treat when a bandage heals.
-- The rules and numbers live in ReplicatedStorage.LimbData.
--
-- Hooks for other server scripts (traps, falls, healers, potions):
--   ServerStorage.DamageLimb:Invoke(character, regionId, amount)
--   ServerStorage.HealLimbs:Invoke(character, amount or nil)   -- nil heals fully

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local STYLES_OK, STYLES = pcall(function() return require(ReplicatedStorage:WaitForChild("FightingStyles", 5)) end)

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	Tick = 0.25, -- seconds between regen / attribute updates
	BaseJumpHeight = nil, -- nil: read from the Humanoid (JumpHeight, or JumpPower if it uses that) when tracked
}

local S = {}
local tracked = {} -- [character] = { limbs, lastHit, baseJump, hum, wounds, misses, had }: the last three belong to the fight that is going on

-- Writes the limb table and its effects to the character's attributes.
local function publish(char, st)
	for _, id in ipairs(LIMB.Regions) do
		local l = st.limbs[id]
		local hp = math.floor(l.hp + 0.5)
		if char:GetAttribute("Limb_" .. id) ~= hp then char:SetAttribute("Limb_" .. id, hp) end
		local b = l.broken or nil
		if char:GetAttribute("LimbBroken_" .. id) ~= b then char:SetAttribute("LimbBroken_" .. id, b) end
	end
	local e = LIMB.effects(st.limbs)
	for k, v in pairs(e) do
		if type(v) == "number" then v = math.floor(v * 1000 + 0.5) / 1000 end
		if char:GetAttribute(k) ~= v then char:SetAttribute(k, v) end
	end
	for _, k in ipairs({ "NoSprint", "Concussed" }) do
		if e[k] == nil and char:GetAttribute(k) ~= nil then char:SetAttribute(k, nil) end
	end
	local hum = st.hum
	if hum and hum.Parent and st.baseJump then
		if hum.UseJumpPower then
			hum.JumpPower = st.baseJump * e.JumpMul
		else
			hum.JumpHeight = st.baseJump * e.JumpMul
		end
	end
end

function S.track(char)
	if tracked[char] then return tracked[char] end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local st = { limbs = LIMB.newLimbs(), lastHit = -math.huge, hum = hum, wounds = 0, misses = 0, had = {} }
	if hum then st.baseJump = CFG.BaseJumpHeight or (hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) end
	tracked[char] = st
	char:AddTag("LimbTracked") -- [ElysiumMagic] clients find bodies with limb health by this tag (InjuryFX)
	publish(char, st)
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then tracked[char] = nil end
	end)
	return st
end

function S.get(char)
	local st = tracked[char]
	return st and st.limbs
end

-- Damage one region directly. Returns true if it broke on this hit.
function S.damage(char, regionId, amount)
	local st = tracked[char] or S.track(char)
	local l = st.limbs[regionId]
	if not l or amount <= 0 then return false end
	st.lastHit = os.clock()
	l.hp = math.max(0, l.hp - amount)
	local broke = false
	if l.hp <= 0 and not l.broken then
		l.broken = true
		broke = true
	end
	publish(char, st)
	return broke
end

-- The swing name an attack plays on chain step `chain` (for its height zone).
local function swingName(atk, chain)
	local list = atk.Anim
	if type(list) ~= "table" or #list == 0 then return nil end
	return list[((math.max(chain or 1, 1) - 1) % #list) + 1]
end

local function zoneOf(name)
	if not name then return "mid" end
	if STYLES_OK and STYLES and STYLES.zoneOf then
		local z = STYLES.zoneOf(name)
		if z then return z end
	end
	return LIMB.SwingZones[name] or "mid"
end

-- The fight goes on for this character: a blow was given, taken, blocked or parried.
function S.fought(char)
	local st = tracked[char]
	if st then st.lastHit = os.clock() end
end

-- A clean hit from attackerChar on targetChar. blow: what may wound ("Ending" |
-- "Heavy" | "Critical", nil for any other). Returns the region hit and whether
-- the blow wounded it. rand: for the tests.
function S.hit(targetChar, attackerChar, atk, blow, rand)
	if not (targetChar and atk) then return nil end
	local st = tracked[targetChar] or S.track(targetChar)
	local side = 0
	local tr = targetChar:FindFirstChild("HumanoidRootPart")
	local ar = attackerChar and attackerChar:FindFirstChild("HumanoidRootPart")
	if tr and ar then
		local x = tr.CFrame:PointToObjectSpace(ar.Position).X
		side = x > 0.75 and 1 or (x < -0.75 and -1 or 0)
	end
	local W = LIMB.CFG.Wound
	local zone = zoneOf(swingName(atk, 1))
	local chance = LIMB.woundChance(blow, st.wounds, st.misses)
	local wounds = chance > 0 and (rand or math.random)() < chance
	local region = LIMB.pickRegion(zone, side, rand, wounds and st.had or nil)
	if not region then wounds, region = false, LIMB.pickRegion(zone, side, rand) end
	local l = st.limbs[region]
	st.lastHit = os.clock()
	if attackerChar then S.fought(attackerChar) end
	if wounds then
		st.wounds, st.misses, st.had[region] = st.wounds + 1, 0, true
		if not l.broken then l.hp = math.min(l.hp, W.At) end
		if region == "Head" or region == "Eyes" then l.passes = st.lastHit + W.HeadTime end
	else
		if chance > 0 then st.misses += 1 end
		if l.hp > W.Closed then l.hp = math.max(W.Closed, l.hp - LIMB.bruise(atk)) end
	end
	-- [ElysiumMagic] what made the injury (cut, pierce, blunt), so clients can draw the right one (InjuryFX)
	local held = attackerChar and WEAPONS[attackerChar:GetAttribute("Weapon") or ""]
	targetChar:SetAttribute("LimbHurt_" .. region, (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut")
	publish(targetChar, st)
	return region, wounds
end

function S.isHurt(char)
	local st = tracked[char]
	if not st then return false end
	for _, l in pairs(st.limbs) do
		if l.hp < LIMB.CFG.MaxHP - 0.5 then return true end
	end
	return false
end

-- Bandages and healing: restores `amount` HP spread over the worst regions
-- first. nil heals everything.
function S.treat(char, amount)
	local st = tracked[char]
	if not st then return end
	if amount == nil then
		st.limbs = LIMB.newLimbs()
		publish(char, st)
		return
	end
	local left = amount * LIMB.CFG.TreatRatio
	while left > 0.01 do
		local worst, hp = nil, LIMB.CFG.MaxHP
		for id, l in pairs(st.limbs) do
			if l.hp < hp - 0.01 then worst, hp = id, l.hp end
		end
		if not worst then break end
		local l = st.limbs[worst]
		local give = math.min(left, LIMB.CFG.MaxHP - l.hp, 25)
		l.hp += give
		left -= give
		if l.broken and l.hp >= LIMB.CFG.BrokenUntil then l.broken = false end
	end
	publish(char, st)
end

-- Out-of-combat regeneration
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < CFG.Tick then return end
	local step = acc
	acc = 0
	local t = os.clock()
	for char, st in pairs(tracked) do
		local hum = st.hum
		local eased = false
		for _, id in ipairs({ "Head", "Eyes" }) do -- a dazed head clears while the fight goes on
			local l = st.limbs[id]
			if l.passes and t >= l.passes then
				l.passes = nil
				if not l.broken and l.hp < LIMB.CFG.Wound.Closed then l.hp, eased = LIMB.CFG.Wound.Closed, true end
			end
		end
		if eased then publish(char, st) end
		if hum and hum.Health > 0 and t - st.lastHit >= LIMB.CFG.RegenDelay
			and (char:GetAttribute("CombatState") or "idle") == "idle" then
			local changed = false
			if st.wounds > 0 or st.misses > 0 then st.wounds, st.misses, st.had = 0, 0, {} end -- the fight is over
			for _, l in pairs(st.limbs) do
				if l.hp < LIMB.CFG.MaxHP then
					if not l.broken and LIMB.wounded(l) then l.hp = LIMB.CFG.Wound.Closed end
					l.hp = math.min(LIMB.CFG.MaxHP, l.hp + (l.broken and LIMB.CFG.BrokenRegenRate or LIMB.CFG.RegenRate) * step)
					if l.broken and l.hp >= LIMB.CFG.BrokenUntil then l.broken = false end
					changed = true
				end
			end
			if changed then publish(char, st) end
		end
	end
end)

-- Hooks
local function bindable(name, fn)
	local b = ServerStorage:FindFirstChild(name) or Instance.new("BindableFunction")
	b.Name = name
	b.OnInvoke = fn
	b.Parent = ServerStorage
end
bindable("DamageLimb", function(char, regionId, amount)
	if typeof(char) ~= "Instance" or type(regionId) ~= "string" then return false end
	return S.damage(char, regionId, tonumber(amount) or 0)
end)
bindable("HealLimbs", function(char, amount)
	if typeof(char) ~= "Instance" then return false end
	S.treat(char, amount and tonumber(amount) or nil)
	return true
end)

return S
