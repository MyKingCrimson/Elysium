-- Limb wounds by chance (LimbData, LimbService): python3 limb_test.py LUAU
local LIMB = require({ __mod = "LimbData" })
local S = require({ __mod = "LimbService" })
local function who(at) local m = body(nil) m:FindFirstChild("HumanoidRootPart").CFrame = CFrame.new(at) m:FindFirstChild("Humanoid").UseJumpPower = false m:FindFirstChild("Humanoid").JumpHeight = 7 S.track(m) return m end
local ATK = { Damage = 12, Anim = { "Sword2" } }
local function wounds(m) local n = 0 for _, l in S.get(m) do if LIMB.wounded(l) then n += 1 end end return n end
local function always() return 0 end
local function trunk() local n = 0 return function() n += 1 return n == 1 and 0 or 0.4 end end -- wounds, and not the head

-- an ordinary light blow bruises, whatever the dice say, and costs nothing
local a, b = who(Vector3.new(0, 3, 0)), who(Vector3.new(0, 3, -4))
for _ = 1, 40 do S.hit(b, a, ATK, nil, math.random) end
assert(wounds(b) == 0, "ordinary blows never wound")
for _, k in { "HurtDamageMul", "GuardCostMul", "SprintMul", "DashMul", "PoiseRegenMul", "Hearing", "Vision", "MoveMul", "JumpMul" } do assert(b:GetAttribute(k) == 1, k) end
assert(LIMB.worst(b), "but they show")

-- two in a fight at most, never the same place twice
for _ = 1, 20 do S.hit(b, a, ATK, "Critical", always) end
assert(wounds(b) == LIMB.CFG.Wound.Most, "two at most: " .. wounds(b))

-- each part costs what it should, and nothing touches the timing of a swing
for id, want in { RightArm = { "HurtDamageMul", 0.9 }, LeftArm = { "GuardCostMul", 1.25 }, LeftLeg = { "SprintMul", 0.88 }, RightLeg = { "DashMul", 0.85 }, Torso = { "PoiseRegenMul", 0.75 }, Core = { "PoiseRegenMul", 0.75 }, Head = { "Hearing", 0.45 }, Eyes = { "Vision", 0.45 } } do
	local c = who(Vector3.new(0, 3, 0)) S.damage(c, id, 70)
	assert(math.abs(c:GetAttribute(want[1]) - want[2]) < 0.002, id .. " " .. tostring(c:GetAttribute(want[1])))
	assert(c:GetAttribute("SwingMul") == nil and c:GetAttribute("StunMul") == nil and #LIMB.effectLines(id, 30, false) > 0)
	S.treat(c, 100) assert(wounds(c) == 0, "a bandage closes it")
end

-- a failed roll raises the next chance; blocked blows only keep the fight going
assert(math.abs(LIMB.woundChance("Ending", 0, 2) - 0.3) < 1e-9 and LIMB.woundChance("Heavy", 2, 9) == 0 and LIMB.woundChance(nil, 0, 9) == 0)

-- the head clears after eight seconds of fighting, the rest once the fight is over
local c = who(Vector3.new(0, 3, 0)) local HEAD = { Damage = 12, Anim = { "Fist1" } }
local seen repeat c = who(Vector3.new(0, 3, 0)) seen = S.hit(c, a, HEAD, "Critical", (function() local n = 0 return function() n += 1 return n == 1 and 0 or 0.3 end end)()) until seen == "Head"
assert(c:GetAttribute("Hearing") < 0.5)
run(7, function() S.fought(c) end) assert(c:GetAttribute("Hearing") < 0.5, "still dazed")
run(1.5, function() S.fought(c) end) assert(c:GetAttribute("Hearing") == 1, "it has passed")
local d = who(Vector3.new(0, 3, 0)) S.hit(d, a, ATK, "Heavy", trunk()) assert(wounds(d) == 1)
run(9, nil) assert(wounds(d) == 1) run(1.5, nil) assert(wounds(d) == 0, "closed ten seconds after the fight")
S.hit(d, a, ATK, "Heavy", always) S.hit(d, a, ATK, "Heavy", always) assert(wounds(d) == 2, "a new fight, two again")

-- how often it happens: whole duels of strings, heavies and criticals, against the numbers given to the user
local n, any = 0, 0
local DUELS = 1500
for _ = 1, DUELS do
	local v = who(Vector3.new(0, 3, 0))
	for _ = 1, 10 do local r = math.random() S.hit(v, a, ATK, if r < 0.6 then nil elseif r < 0.82 then "Ending" elseif r < 0.96 then "Heavy" else "Critical", math.random) end
	local w = wounds(v) n += w any += w > 0 and 1 or 0
end
print(string.format("a fighter struck ten times carries %.2f wounds, %d%% carry none", n / DUELS, 100 - 100 * any / DUELS))
print("limbs: all ok")
