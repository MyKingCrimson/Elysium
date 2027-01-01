-- Elysium: Ringbearers — limb damage (server)
-- Put this ModuleScript in ServerScriptService, named "LimbService".
-- CombatServer requires it: every clean or blocked hit calls LimbService.hit,
-- swings are slowed through LimbService.scaleAttack, and walk speed reads the
-- MoveMul attribute. GameServer calls LimbService.treat when a bandage heals.
-- The rules and numbers live in ReplicatedStorage.LimbData.
--
-- Hooks for other server scripts (traps, falls, healers, potions):
--   ServerStorage.DamageLimb:Invoke(character, regionId, amount, cause?)   cause: cut | pierce | blunt | claw | bite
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
local tracked = {} -- [character] = { limbs, lastHit, baseJump, hum }

local function twoHanded(char)
	local w = WEAPONS[char:GetAttribute("Weapon") or ""]
	return w and w.TwoHanded == true
end

-- Writes the limb table and its effects to the character's attributes.
local function publish(char, st)
	for _, id in ipairs(LIMB.Regions) do
		local l = st.limbs[id]
		local hp = math.floor(l.hp + 0.5)
		if char:GetAttribute("Limb_" .. id) ~= hp then char:SetAttribute("Limb_" .. id, hp) end
		local b = l.broken or nil
		if char:GetAttribute("LimbBroken_" .. id) ~= b then char:SetAttribute("LimbBroken_" .. id, b) end
	end
	local e = LIMB.effects(st.limbs, twoHanded(char))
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
	local st = { limbs = LIMB.newLimbs(), lastHit = -math.huge, hum = hum }
	if hum then st.baseJump = CFG.BaseJumpHeight or (hum.UseJumpPower and hum.JumpPower or hum.JumpHeight) end
	tracked[char] = st
	char:AddTag("LimbTracked") -- [ElysiumMagic] clients find bodies with limb health by this tag (InjuryFX)
	publish(char, st)
	char:GetAttributeChangedSignal("Weapon"):Connect(function()
		if tracked[char] then publish(char, st) end
	end)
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

-- A hit from attackerChar on targetChar. kind: "Light" | "Heavy".
-- Returns the region hit and whether it broke.
function S.hit(targetChar, attackerChar, atk, kind, chain, blocked)
	if not (targetChar and atk) then return nil end
	local st = tracked[targetChar] or S.track(targetChar)
	local region
	if blocked then
		-- the guard takes it on the arms: both for two-handers, else the weapon arm
		region = (twoHanded(targetChar) and math.random() < 0.5) and "LeftArm" or "RightArm"
	else
		local side = 0
		local tr = targetChar:FindFirstChild("HumanoidRootPart")
		local ar = attackerChar and attackerChar:FindFirstChild("HumanoidRootPart")
		if tr and ar then
			local x = tr.CFrame:PointToObjectSpace(ar.Position).X
			side = x > 0.75 and 1 or (x < -0.75 and -1 or 0)
		end
		region = LIMB.pickRegion(zoneOf(swingName(atk, chain)), side)
	end
	local broke = S.damage(targetChar, region, LIMB.hitDamage(atk, kind, blocked))
	-- [ElysiumMagic] what made the injury (cut, pierce, blunt), so clients can draw the right one (InjuryFX)
	local held = attackerChar and WEAPONS[attackerChar:GetAttribute("Weapon") or ""]
	local hurtBy = blocked and "blunt" or (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut"
	targetChar:SetAttribute("LimbHurt_" .. region, hurtBy)
	if not blocked then st.lastHit = os.clock() end
	return region, broke
end

-- A copy of an attack with its timing slowed by hurt arms.
function S.scaleAttack(char, atk)
	local mul = char:GetAttribute("SwingMul") or 1
	if mul <= 1.001 then return atk end
	local out = table.clone(atk)
	out.Windup = atk.Windup * mul
	out.Recovery = atk.Recovery * mul
	return out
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
		if hum and hum.Health > 0 and t - st.lastHit >= LIMB.CFG.RegenDelay
			and (char:GetAttribute("CombatState") or "idle") == "idle" then
			local changed = false
			for _, l in pairs(st.limbs) do
				if l.hp < LIMB.CFG.MaxHP then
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
local CAUSES = { cut = true, pierce = true, blunt = true, claw = true, bite = true }
bindable("DamageLimb", function(char, regionId, amount, cause)
	if typeof(char) ~= "Instance" or type(regionId) ~= "string" then return false end
	-- [ElysiumWounds] what made it: a creature names "claw" or "bite", so that clients draw the right marks (InjuryFX)
	if CAUSES[cause] and LIMB.Parts[regionId] then char:SetAttribute("LimbHurt_" .. regionId, cause) end
	return S.damage(char, regionId, tonumber(amount) or 0)
end)
bindable("HealLimbs", function(char, amount)
	if typeof(char) ~= "Instance" then return false end
	S.treat(char, amount and tonumber(amount) or nil)
	return true
end)

return S
