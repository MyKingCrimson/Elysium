-- What mark a blow leaves (LimbData.causeOf, LimbService.hit): python3 test.py LUAU WORKTREE_OF_PR_53 SCRIPTS
local LIMB = require({ __mod = "LimbData" })
local S = require({ __mod = "LimbService" })
local WEAPONS = require({ __mod = "WeaponData" })
local function who(weapon) local m = body(nil) m:FindFirstChild("HumanoidRootPart").CFrame = CFrame.new(0, 3, 0) m:FindFirstChild("Humanoid").UseJumpPower = false m:FindFirstChild("Humanoid").JumpHeight = 7 m:SetAttribute("Weapon", weapon) S.track(m) return m end
local function held(class) for id, d in WEAPONS do if type(d) == "table" and d.Class == class then return id end end error("no weapon of class " .. class) end
local LEG = { Damage = 20, Anim = { "x" } }
LIMB.Zones.mid = { LeftLeg = 1 } -- every blow lands on one leg
local function mark(m) return m:GetAttribute("LimbHurt_LeftLeg") end
local function grade(m) return LIMB.grade(m:GetAttribute("Limb_LeftLeg"), m:GetAttribute("LimbBroken_LeftLeg") == true) end
local function yes() return 0 end

-- by weapon and by how it struck
for _, c in { { "sword", "slash", "cut" }, { "sword", "thrust", "pierce" }, { "dagger", "slash", "cut" }, { "dagger", "strike", "blunt" }, { "spear", "thrust", "pierce" }, { "spear", "slash", "cut" }, { "mace", "slash", "blunt" }, { "fists", "strike", "blunt" }, { "greatsword", nil, "cut" }, { "dagger", nil, "pierce" } } do
	local b = who(nil) S.hit(b, who(held(c[1])), LEG, nil, yes, c[2])
	assert(mark(b) == c[3] and grade(b) == 2, c[1] .. " " .. tostring(c[2]) .. " -> " .. tostring(mark(b)))
end
-- a creature names its own; a name nobody knows is ignored
local b = who(nil) S.hit(b, who(nil), { Damage = 20, Wound = "claw" }, nil, yes, "blunt") assert(mark(b) == "claw")
b = who(nil) S.hit(b, nil, { Damage = 11, Wound = "bite" }) assert(mark(b) == "bite" and grade(b) == 2, "an eel's bite shows") -- no attacker
b = who(nil) S.hit(b, who(nil), { Damage = 20, Wound = "lava" }, nil, yes) assert(mark(b) == "blunt")

-- a blow too light to show leaves no name; the blow that makes it show does
b = who(nil) S.hit(b, who(held("sword")), { Damage = 4 }, nil, yes, "slash") assert(mark(b) == nil and grade(b) == 1)
S.hit(b, who(nil), { Damage = 20, Wound = "claw" }, nil, yes) assert(mark(b) == "claw")
-- a later bruise doesn't redraw it, a wound does, and a bruise on a wound doesn't
S.hit(b, who(held("mace")), LEG, nil, yes, "blunt") assert(mark(b) == "claw" and grade(b) == 2)
S.hit(b, who(held("sword")), LEG, "Heavy", yes, "slash") assert(mark(b) == "cut" and grade(b) == 3 and b:GetAttribute("Limb_LeftLeg") == 30)
S.hit(b, who(nil), { Damage = 30, Wound = "bite" }, nil, yes) assert(mark(b) == "cut" and grade(b) == 3)
-- it closes to a shallow mark of the same kind, heals, and the next blow starts anew
run(11.5, nil) assert(grade(b) == 2 and mark(b) == "cut")
S.treat(b, nil) assert(grade(b) == 1)
S.hit(b, who(nil), { Damage = 20, Wound = "bite" }, nil, yes) assert(mark(b) == "bite")
-- broken through the hook, still named by what broke it
b = who(nil) S.damage(b, "LeftLeg", 100) assert(grade(b) == 4)
print("causes: all ok")
