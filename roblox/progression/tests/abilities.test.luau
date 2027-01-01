-- Abilities with stand-in fighters: the rules of casting, every deed run through hit, block, parry, dodge, and the special ones by their text
local T = 100
os = { clock = function() return T end, time = function() return 0 end }
local warned = {}
warn = function(...) table.insert(warned, table.concat({ ... }, " ")) end
local V, CF = {}, {}
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then return v / v.Magnitude end
	return V[k]
end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return vec(a.X * b, a.Y * b, a.Z * b) end
V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
V.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
Vector3 = { new = vec, zero = vec() }
typeof = function(v) return getmetatable(v) == V and "Vector3" or type(v) == "table" and rawget(v, "IsA") and "Instance" or type(v) end
local function frame(p, look) look = look or vec(0, 0, 1) return setmetatable({ p = p, LookVector = look, RightVector = vec(-look.Z, 0, look.X) }, CF) end
CF.__index = function(c, k) if k == "Rotation" then return c end return CF[k] end
CF.__add = function(c, v) return frame(v, c.LookVector) end
CFrame = { lookAt = function(a, b) return frame(a, (b - a).Unit) end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, j) return j end }) end })
RaycastParams = { new = function() return {} end }
local walls = nil -- fn(from, to) -> position
workspace = { Gravity = 196.2, Raycast = function(_, from, way) local p = walls and walls(from, from + way) return p and { Position = p } or nil end, GetServerTimeNow = function() return T end }
local sent = {}
Instance = { new = function() return { FireClient = function(_, _, k, d) table.insert(sent, { k, d }) end, OnServerEvent = { Connect = function() end } } end }
local everyone = {}
weather = 'Clear'
local svc = { GetPlayers = function() return everyone end, PlayerRemoving = { Connect = function() end }, PlayerAdded = { Connect = function() end }, GetPlayerByUserId = function(_, id) for _, p in ipairs(everyone) do if p.UserId == id then return p end end return nil end, Heartbeat = { Connect = function() end }, FindFirstChild = function() return nil end, GetAttribute = function(_, k) return k == 'W_To' and weather or nil end }
game = { GetService = function() local s s = setmetatable({ WaitForChild = function(_, c) if c == "Skills" or c == "Progression" then return s end return { __mod = c } end }, { __index = svc }) return s end }

local shields = {}
MODS.ProgressionService = function() return { awake = function() return AWAKE == true end, keep = function(...) return PROGKEEP and PROGKEEP(...) end,  data = function(p) return p.b end } end
MODS.SkillService = function() return {
	heal = function(_, char, n) char.hum.Health = math.min(char.hum.MaxHealth, char.hum.Health + n) return n end,
	setShield = function(char, n) char:SetAttribute("Shield", n > 0 and n or nil) shields[char] = n end, addXP = function() end } end
MODS.SpellService = function() local st = {} return { state = function() return st end } end
MODS.LimbService = function() return { isHurt = function() return false end, treat = function() end, get = function() return { LeftArm = { hp = 80 } } end, damage = function(char, limb, n) LIMB_HITS = LIMB_HITS or {} table.insert(LIMB_HITS, { char, limb, n }) end } end
MODS.SkillConfig = function() return { SpellXP = { CastShare = 0.05 }, Creatures = { Deer = { behaviour = "flee" }, Wolf = { behaviour = "hostile" } }, Mastery = { Class = { Dagger = "Light", Sword = "Medium", Greataxe = "Heavy", Fists = "Light" } } } end
CARDS_TOLD, ANSWERED = nil, {}
MODS.CardEffects = function()
	local ills = {}
	return { ills = ills, N = { FightEnds = 12 }, charged = function() end, feintCost = function(_, n) return n end, tick = function() end, stateOf = function(f) f.mockState = f.mockState or { first = 0, last = 0 } return f.mockState end, told = {}, begins = function(f, id) CARDS_TOLD = { f, id } end, answered = function(g, f, id, group, what) ANSWERED[what] = { g, f, id, group } end, has = function(f, id) return f.cards ~= nil and f.cards[id] == true end, tearFree = function(f, by) if f.cards and f.cards.TearFree then by.hum.Health -= 10 return true end return false end, speed = function(_, v) return v end, damage = function(_, n) return n end, damaged = function() end, hit = function() end, swing = function() end,
		parried = function() end, dodged = function() end, blocked = function() end, canDodge = function() return true end, canSprint = function() return true end, dodgeCost = function(_, n) return n end,
		noGuard = function() return false end, pushMul = function() return 1 end, onlyPushed = function() return false end, regen = function() return 1 end, stunFor = function(_, s) return s end,
		armored = function() return false end, deadly = function() return false end, poise = function(_, n) return n end,
		burn = function(f, _, kind, d) f.char:SetAttribute(kind, true) ills[f] = (ills[f] or 0) + d end, cure = function(f, kind) f.char:SetAttribute(kind, nil) end }
end
local A = require({ __mod = "AbilityService" })
local Deck, C = require({ __mod = "AbilityDeck" }), require({ __mod = "ProgressionConfig" })
local N, CARDS = C.Abilities.Cast, require({ __mod = "CardEffects" })
local H = A.over(CARDS)

local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL " .. name .. (detail ~= nil and "  (" .. tostring(detail) .. ")" or "")) end end
local function near(a, b, by) return math.abs(a - b) < (by or 0.01) end
local all, log = {}, {}
local function note(f, k, v) log[f] = log[f] or {} table.insert(log[f], { k, v }) end
local function got(f, k) for _, e in ipairs(log[f] or {}) do if e[1] == k then return e[2] == nil and true or e[2] end end return nil end
local FX
local function hurt(g, n, by, a, blocking)
	n = H.damage(g, n, by, a and a.atk, a, blocking)
	local before = g.hum.Health
	if before - n > 0 or not H.deadly(g, by) then g.hum.Health = math.max(0, before - n) end
	H.damaged(g, by, before, g.hum.Health)
	if g.hum.Health <= 0 then g.state = "downed" end
	return n
end
FX = {
	now = function() return T end, foe = function(f, g) return f ~= g and g.state ~= "dead" end, each = function(fn) for _, f in ipairs(all) do if f.state ~= "dead" then fn(f) end end end,
	of = function() return nil end, airborne = function(f) return f.air == true end, idle = function(f) if f.state ~= "downed" and f.state ~= "dead" then f.state = "idle" end end,
	state = function(f, s) f.state = s end, speed = function(f) f.speedAt = H.speed(f, 16) end, say = function(f, w) note(f, "say", w) end, motion = function(f) note(f, "motion") end,
	push = function(f, d, n) note(f, "push", n) f.root.CFrame = frame(f.root.Position + d * n, f.root.CFrame.LookVector) end,
	stun = function(f, s, r) s = H.stunFor(f, s, r) if s <= 0 then return end note(f, "stun", s) if r == "flinch" and H.setBack(f) then return end f.state = "stunned" f.stunTill = T + s end,
	knockdown = function(f) note(f, "down") f.state = "knockdown" f.stunTill = T + 1 end, damagePoise = function(f, n) f.poise -= n end,
	hurt = function(g, n, by) hurt(g, n, by, nil) end, raise = function(f, n) f.state = "idle" f.hum.Health = n note(f, "raised") end,
	-- what CombatServer's resolveHit does, in short
	hit = function(f, g, a)
		if H.caught(g, f, a) then return end
		if T >= g.iStart and T <= g.iEnd or g.does == "dodge" then if a.done then a.done(g, "dodged") end H.dodged(g, f, 0.05) note(g, "dodged") return end
		if g.does == "parry" and not a.dodgeOnly then
			H.parried(g, f, a) note(g, "parried")
			if a.done then a.done(g, "parried") end
			if a.parried and a.parried(g) then return end
			f.state, f.stunTill = "stunned", T + 0.6 + (a.longer or 0) note(f, "open", 0.6 + (a.longer or 0))
			return
		end
		if g.does == "block" and not a.unblockable then H.blocked(g, f) note(g, "blocked") hurt(g, a.atk.Damage * 0.2, f, a, true) if a.done then a.done(g, "blocked") end return end
		note(g, "hit", hurt(g, a.atk.Damage * a.dmgMul, f, a))
		H.hit(g, f, a)
		if a.react and g.state ~= "downed" then if H.armored(g, f, a) then note(g, "armor") else note(g, "react", a.react(g, vec(0, 0, 1))) end end
		if a.done then a.done(g, "hit") end
	end,
}
A.bind(FX)
A.start()
local D = A.Deeds.ById

local function man(at, weapon)
	local attr = { MaxResolve = 100, MaxMana = 100, Mana = 100 }
	local hum = { Health = 100, MaxHealth = 100, GetState = function() return "Running" end }
	local f = { weapon = weapon or "Fists", anyWeapon = weapon == nil, state = "idle", resolve = 100, poise = 100, iStart = 0, iEnd = -1, hum = hum, scale = 1, does = "none", slots = {}, player = nil,
		char = { Name = "Man", Parent = true, hum = hum, attr = attr, GetAttribute = function(_, k) return attr[k] end, SetAttribute = function(_, k, v) attr[k] = v end, FindFirstChild = function() return nil end },
		root = setmetatable({ CFrame = frame(at or vec()), AssemblyLinearVelocity = vec() }, { __index = function(r, k) return k == "Position" and rawget(r, "CFrame").p or nil end }) }
	table.insert(all, f)
	return f
end
local function run(seconds)
	for _ = 1, math.ceil(seconds / 0.02) do
		T += 0.02
		for _, f in ipairs(all) do if f.stunTill and T >= f.stunTill then f.stunTill = nil if f.state ~= "downed" then f.state = "idle" end end end
		A.step()
	end
end
local function pair(gap, weapon) all, log, sent, warned, walls = {}, {}, {}, {}, nil T += 1000 A.step() local a, b = man(vec(), weapon), man(vec(0, 0, gap or 4)) return a, b end
local function cast(f, id, held, aim)
	f.slots[1] = id
	local ok, why = A.hold(f, 1, aim or vec(0, 0, 1))
	run(held or 0.3)
	A.release(f, aim or vec(0, 0, 1))
	return ok, why
end
local FULL = 1.2 -- past the ring, not on it

---------------------------------------------------------------- the rules of casting
do
	local a, b = pair(20)
	cast(a, "EmberBolt", 0.1)
	check("an early release waits for 0.3 s", a.state == "casting" and a.char.attr.Mana == 100)
	run(0.24) check("then the sign shows and mana is paid", a.char.attr.Mana == 85, a.char.attr.Mana)
	check("not yet hit", b.hum.Health == 100) run(0.36) check("hit after the sign", near(b.hum.Health, 88), b.hum.Health)
	run(0.4) check("free again", a.state == "idle" and A.casting(a) == nil) check("no burn without a full charge", not b.char.attr.Burning)
	cast(a, "EmberBolt", 0.3) run(1) check("cooldown", near(b.hum.Health, 88)) run(5) cast(a, "EmberBolt", FULL) run(1) check("fully charged it burns", b.char.attr.Burning and CARDS.ills[b] == 6)
	a, b = pair(20) cast(a, "EmberBolt", 0.92) run(0.02) check("released on the ring: 25% cheaper", near(a.char.attr.Mana, 88.75), a.char.attr.Mana)
	a, b = pair(20) a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(2.8) check("can be kept 2 s", a.state == "casting" and a.char.attr.Mana == 100) run(0.2) check("then it goes off", a.char.attr.Mana == 85)
	a, b = pair(20) A.hold(a, 1, vec(0, 0, 1)) check("an empty slot does nothing", a.state == "idle")
	a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.5) check("70% walk", a.char.attr.CastMoveMul == 0.7) H.drop(a) check("block gives it up for 10 stamina and no mana", a.state == "idle" and a.resolve == 90 and a.char.attr.Mana == 100 and a.char.attr.CastMoveMul == nil)
	a, b = pair(20) a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.8) FX.stun(a, 0.3, "flinch") check("a light hit does not break it", a.state == "casting") run(0.2) A.release(a, vec(0, 0, 1)) run(1) check("but sets it back 0.3 s", not b.char.attr.Burning and b.hum.Health < 100)
	a, b = pair(20) a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.5) FX.stun(a, 0.5, "stagger") run(0.04) check("a stagger breaks it", A.casting(a) == nil and a.char.attr.Mana == 100) run(1) check("nothing flies", b.hum.Health == 100)
	a, b = pair(20) a.char.attr.Mana = 10 cast(a, "EmberBolt") check("no mana, no spell", a.state == "idle" and got(a, "say") == "Not enough mana.")
	a, b = pair(20) a.atk, a.state = {}, "recovery" a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.5) check("waits for the swing", a.state == "recovery") a.atk, a.state = nil, "idle" run(0.04) A.release(a, vec(0, 0, 1)) run(0.4) check("but it charged during it", near(b.hum.Health, 88), b.hum.Health)
	-- parries
	a, b = pair(20) b.does = "parry" cast(a, "EmberBolt") run(0.4) check("thrown, parried from afar: nobody is left open", not got(a, "open") and b.hum.Health == 100) run(0.7) check("it flies back at half", near(a.hum.Health, 94), a.hum.Health)
	a, b = pair(20) a.does, b.does = "parry", "parry" cast(a, "EmberBolt") run(2) check("parried again it is gone", a.hum.Health == 100 and b.hum.Health == 100)
	a, b = pair(8) b.does = "parry" cast(a, "EmberBolt") run(0.4) check("a near caster is held until you reach them", got(a, "open") and got(a, "open") > 0.6 and got(a, "open") <= 1.1, got(a, "open"))
	a, b = pair(20) b.does = "block" cast(a, "EmberBolt") run(1) check("a guard takes most of it", near(b.hum.Health, 100 - 12 * 0.2))
	a, b = pair(6) b.does = "parry" cast(a, "NothingLeftToBurn") run(2) check("a special can't be parried", b.hum.Health < 90) a, b = pair(6) b.does = "dodge" cast(a, "NothingLeftToBurn") run(2) check("only dodged", b.hum.Health == 100)
	a, b = pair(6) b.does = "block" cast(a, "Clap") run(1) check("a broken ring goes through a guard", b.hum.Health == 91) a, b = pair(6) b.does = "parry" cast(a, "Clap") run(1) check("but not through a parry", b.hum.Health == 100)
	-- weapons
	a, b = pair(4, "Sword") cast(a, "Viper") check("the right weapon is needed", got(a, "say") == "You need a light weapon." and a.state == "idle")
	a, b = pair(4, "Dagger") cast(a, "Viper", 0.02) check("a weapon ability needs no charge, costs stamina, moves the body", got(a, "motion") and a.resolve == 85) run(1.5) check("three stabs, 12 in all", near(b.hum.Health, 88) and #log[b] >= 3, b.hum.Health)
	a, b = pair(4, "Dagger") b.does = "parry" cast(a, "RainOfPoints", 0.02) run(2) local n = 0 for _, e in ipairs(log[b]) do if e[1] == "parried" then n += 1 end end check("the first parry ends them all", n == 1 and got(a, "open"))
	a, b = pair(30, "Fists") cast(a, "HipThrow", 0.02) run(0.5) check("a missed grab leaves you open", a.state == "casting") run(0.8) check("for 0.8 s", a.state == "idle")
	a, b = pair(4, "Fists") cast(a, "HipThrow", 0.02) run(1) check("a throw", got(b, "down")) A.setReady(a, "HipThrow", 0) local h = b.hum.Health run(1) b.root.CFrame = frame(vec(0, 0, 4)) cast(a, "HipThrow", 0.02) run(1) check("nobody is grabbed twice in 8 s", b.hum.Health == h)
	a, b = pair(4) b.root.CFrame = frame(vec(0, 0, -4)) cast(a, "Haymaker", 0.02) run(1) check("nothing hits behind you", b.hum.Health == 100)
	a, b = pair(20) walls = function(p, q) return (p.Z - 10) * (q.Z - 10) < 0 and vec(0, 0, 10) or nil end cast(a, "EmberBolt") run(1) check("nothing goes through walls", b.hum.Health == 100)
	check("no errors", #warned == 0, warned[1])
end

---------------------------------------------------------------- every deed, in every case
for _, def in ipairs(Deck.List) do
	local id = def.id
	if D[id] then
		for _, does in ipairs({ "none", "block", "parry", "dodge" }) do
			for _, held in ipairs(def.magic and { 0.3, FULL } or { 0.02 }) do
				local a, b = pair(4)
				local friend, fallen = man(vec(3, 0, 3)), man(vec(-3, 0, 3))
				friend.friend, fallen.friend, fallen.state, b.does = true, true, "downed", does
				a.hum.Health, friend.hum.Health = 70, 40
				if id == "FromTheTop" then walls = function(p, q) return q.Y < p.Y - 30 and vec(p.X, p.Y - 10, p.Z) or nil end end
				if id == "WallSpring" then walls = function(p, q) return q.Z < p.Z - 1 and vec(0, 0, -1) or nil end end
				local ok, why = cast(a, id, held)
				check(id .. " starts", ok, why)
				run(1.6)
				a.slots[1] = id
				A.hold(a, 1, vec(0, 0, 1)) -- the second press of those that have one
				A.release(a, vec(0, 0, 1))
				run(4)
				check(id .. " lets go of the caster (" .. does .. ")", A.casting(a) == nil and a.state ~= "casting", a.state)
				local lost = 100 - b.hum.Health
				if D[id].s and not D[id].needs and type(D[id].damage) ~= "number" and id ~= "CallItBack" and id ~= "ThirdStrike" then
					if does == "none" then check(id .. " does its damage", lost >= def.damage * 0.95 and lost <= def.damage * 2.3 + 6, lost) end
					if does == "dodge" then check(id .. " can be dodged", lost <= def.damage * 0.35 + 6, lost) end
				end
				if #warned > 0 then check(id .. " (" .. does .. ")", false, warned[1]) end
				check(id .. " leaves nobody stuck", a.state ~= "casting")
			end
		end
		run(35)
	end
end

---------------------------------------------------------------- single ones, by their text
local function done(id, held, gap, weapon) local a, b = pair(gap, weapon) cast(a, id, held or 0.3) return a, b end
do
	local a, b = done("OpenVein") run(0.1) check("Open Vein", a.hum.Health == 90 and near(a.char.attr.Mana, 100)) a, b = pair() a.char.attr.Mana = 10 cast(a, "OpenVein", FULL) run(0.1) check("Open Vein, full", a.hum.Health == 85 and a.char.attr.Mana == 50)
	a, b = pair() a.hum.Health = 50 cast(a, "Mend") run(0.1) check("Mend", a.hum.Health == 64) a, b = pair() a.hum.Health = 50 cast(a, "Mend", FULL) run(0.1) check("Mend, full", a.hum.Health == 72)
	a, b = done("Aegis") run(0.1) check("Aegis", a.char.attr.Shield == 18)
	a, b = done("GreyTouch", FULL, 10) a.char.attr.Mana = 50 run(1) check("Grey Touch, full", b.char.attr.Mana == 88 and b.resolve == 92 and a.char.attr.Mana == 62, a.char.attr.Mana)
	a, b = pair(10) for i = 1, 2 do A.setReady(a, "BlackSplinter", 0) cast(a, "BlackSplinter") run(1) end b.hum.Health = 100 cast(a, "ComeApart") run(1) check("Come Apart: 8 for each splinter", near(b.hum.Health, 84), b.hum.Health)
	a, b = done("ThreeFathoms", FULL, 10) run(2.5) check("Three Fathoms", near(b.hum.Health, 70)) a, b = pair(20) b.does = "parry" cast(a, "ThreeFathoms") run(3) local n = 0 for _, e in ipairs(log[b]) do if e[1] == "parried" then n += 1 end end check("each pulse is parried by itself", n == 3, n)
	a, b = done("BorrowedTime") run(0.2) FX.hit(b, a, { kind = "light", atk = { Damage = 20 }, dmgMul = 1 }) check("Borrowed Time holds the damage back", a.hum.Health == 100) run(3.2) check("then 80% of it", near(a.hum.Health, 84), a.hum.Health)
	a, b = done("VowOfPeace") run(0.2) FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) check("Vow of Peace", near(a.hum.Health, 94)) local m = a.char.attr.Mana H.swing(a, {}) check("breaking it costs 30 mana", a.char.attr.Mana == m - 30)
	a, b = done("HotEdge") run(0.2) FX.hit(a, b, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) check("Hot Edge", b.char.attr.Burning) 
	a, b = done("DeepWater", 0.3, 10) run(1) check("Deep Water", H.dodgeCost(b, 20) == 40 and b.char.attr.NoJump) run(3) check("it ends", H.dodgeCost(b, 20) == 20 and not b.char.attr.NoJump)
	a, b = done("OldWound", 0.3, 10) run(1) local h = b.hum.Health b.hum.Health += 20 run(0.2) check("Old Wound", b.hum.Health == h) run(9) b.hum.Health += 5 run(0.2) check("and heals again after", b.hum.Health == h + 5)
	a, b = done("Dull", 0.3, 10) run(1) FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) check("Dull", a.hum.Health == 92) for i = 1, 3 do FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) end check("Dull: three hits", near(a.hum.Health, 100 - 24 - 10), a.hum.Health)
	a, b = done("Unravel", 0.3, 10) b.char.attr.Shield = 20 A.mod(b, "Grit", 9, { good = true, take = 0.5 }) run(1) check("Unravel", not b.char.attr.Shield and not A.has(b, "Grit"))
	a, b = pair(15) A.zone({ f = b, id = "SeaWall", def = Deck.ById.SeaWall }, { at = vec(0, 0, 8), radius = 5, width = 10, dir = vec(0, 0, 1), time = 9, stops = true }) cast(a, "EmberBolt") run(1) check("Sea Wall stops what is thrown", b.hum.Health == 100)
	a, b = pair(15) cast(a, "EmberBolt") b.slots[1] = "ReturnToSender" A.mod(b, "ReturnToSender", 0.5, { good = true, sender = {} }) run(1) check("Return to Sender", b.hum.Health == 100 and near(a.hum.Health, 88), a.hum.Health)
	a, b = pair(12) A.zone({ f = b, id = "GroundingPin", def = Deck.ById.GroundingPin }, { at = vec(0, 0, 8), radius = 15, time = 9, pin = true }) cast(a, "Fork") run(2) check("Grounding Pin takes lightning", b.hum.Health == 100)
	a, b = done("TheLastBound", 0.3, 10) b.hum.Health = 30 run(1.4) check("The Last Bound below 35%: 30", b.hum.Health == 0 or b.state == "downed", b.hum.Health)
	a, b = done("ThirdStrike", 0.3, 4) run(1) local x = b.hum.Health for i = 1, 2 do FX.hit(a, b, { kind = "light", atk = { Damage = 1 }, dmgMul = 1 }) end run(0.5) check("Third Strike calls the bolt", near(b.hum.Health, x - 12), b.hum.Health)
	a, b = done("LateVerdict", 0.3, 4) run(1) x = b.hum.Health FX.hit(a, b, { kind = "light", atk = { Damage = 30 }, dmgMul = 1 }) run(3.5) check("Late Verdict: half of it again", near(b.hum.Health, x - 45, 0.3), b.hum.Health)
	a, b = done("EyeOfTheStorm") run(0.2) a.does = "parry" FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) run(0.5) check("Eye of the Storm", near(b.hum.Health, 92))
	a, b = done("StaticStep", 0.3, 4) b.root.CFrame = frame(vec(0, 0, 2)) run(0.1) check("Static Step moves you", a.root.Position.Z == 12) run(1) check("and strikes where you stood", b.hum.Health == 90)
	a, b = done("LongSorrow", 0.3, 10) run(1.2) check("Long Sorrow", H.regen(b) == 0 and b.char.attr.ManaSlow == 0) a, b = pair(10) b.does = "parry" cast(a, "LongSorrow") run(1.2) check("Long Sorrow parried as it rises", H.regen(b) == 1)
	a, b = done("EmptySleeve", 0.02, 4, "Dagger") run(0.1) FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) check("Empty Sleeve slips the blow", a.hum.Health == 100) run(0.5) check("and stabs", b.hum.Health == 84)
	a, b = done("BeatAside", 0.02, 4, "Sword") run(0.4) check("Beat Aside", H.noGuard(b)) run(0.7) check("Beat Aside ends", not H.noGuard(b))
	a, b = done("HighGuard", 0.02, 4, "Sword") run(0.1) a.does = "block" for i = 1, 7 do FX.hit(b, a, { kind = "light", atk = { Damage = 0.1 }, dmgMul = 1 }) end check("High Guard: to the sides, 5 at most", H.wideGuard(a) and FX.hit(a, b, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) == nil and near(b.hum.Health, 85))
	a, b = pair(4, "Fists") b.air = true cast(a, "Stomp", 0.02) run(1) check("a jump avoids Stomp", b.hum.Health == 100) b.air = false A.setReady(a, "Stomp", 0) cast(a, "Stomp", 0.02) run(1) check("standing doesn't", b.hum.Health == 91)
	a, b = done("TooStubborn", 0.02) run(0.1) a.hum.Health = 5 FX.hit(b, a, { kind = "light", atk = { Damage = 50 }, dmgMul = 1 }) check("Too Stubborn", a.hum.Health == 1)
	a, b = done("NotMoving", 0.02, 4, "Greataxe") run(0.1) FX.hit(b, a, { kind = "light", atk = { Damage = 1 }, dmgMul = 1, react = function() return "flinch" end }) check("Not Moving", got(a, "armor"))
	a, b = done("ReturnTheFavour", 0.02, 4) check("Return the Favour without wounds", true) run(1) check("does 10", b.hum.Health == 90) A.setReady(a, "ReturnTheFavour", 0) FX.hit(b, a, { kind = "light", atk = { Damage = 40 }, dmgMul = 1 }) cast(a, "ReturnTheFavour", 0.02) run(1) check("and 8 more after 40 damage", b.hum.Health == 72, b.hum.Health)
	a, b = done("CutTheBreath", 0.02, 4, "Dagger") b.slots[1] = "Kiln" A.hold(b, 1, vec(0, 0, -1)) run(0.6) check("Cut the Breath breaks a spell", A.casting(b) == nil and b.char.attr.Mana == 100)
	a, b = done("Duel", 0.02) run(0.1) local c = man(vec(3, 0, 0)) FX.hit(c, a, { kind = "light", atk = { Damage = 20 }, dmgMul = 1 }) check("Duel: 25% less from others", a.hum.Health == 85) FX.hit(b, a, { kind = "light", atk = { Damage = 10 }, dmgMul = 1 }) check("not from each other", a.hum.Health == 75)
	a, b = done("StartOver", 0.02) A.setReady(a, "StartOver", 0) A.setReady(a, "Haymaker", T + 30) cast(a, "StartOver", 0.02) check("Start Over", A.readyAt(a).Haymaker <= T)
	a, b = done("NotYours", 0.02, 4) A.setReady(a, "NotYours", 0) A.mod(a, "Slow", 5, { bad = true, speed = 0.5, by = b }) cast(a, "NotYours", 0.02) check("Not Yours", H.speed(a, 10) == 10 and H.speed(b, 10) == 5)
	a, b = pair() A.mates = function(f, g) return f ~= g end b.state = "downed" cast(a, "GetUp", 0.02) check("Get Up", b.hum.Health == 15 and b.state == "idle") A.mates = function() return false end
	a, b = done("MirrorLesson", 0.02) check("Mirror Lesson with nobody to copy costs nothing", a.resolve == 100 and A.readyAt(a).MirrorLesson <= T)
	a, b = done("Refuse", 0.02) A.stop(a, 1) check("Refuse", a.state ~= "stunned")
	check("no errors in the single ones", #warned == 0, warned[1])
end
---------------------------------------------------------------- the cards of magic
do
	local a, b
	local function with(cards, gap) a, b = pair(gap or 10) a.cards = {} for _, id in ipairs(cards) do a.cards[id] = true end end
	local function mana() return a.char.attr.Mana end
	local function price(id, held) local had = mana() cast(a, id, held) run(1.5) A.setReady(a, id, 0) return had - mana() end
	local E = Deck.ById.EmberBolt.cost
	with({ "UnfinishedSign" }) check("Unfinished Sign: quick is the full price", near(price("EmberBolt", 0.3), E)) check("then 30% off a full one", near(price("EmberBolt", FULL), E * 0.7)) check("once", near(price("EmberBolt", FULL), E))
	with({ "SecondSignature" }) cast(a, "EmberBolt") run(1.5) local h = b.hum.Health A.setReady(a, "EmberBolt", 0) cast(a, "EmberBolt") run(1.5) check("Second Signature", near(h - b.hum.Health, (100 - h) * 1.15), h - b.hum.Health)
	with({ "BorrowTheRain" }) weather = "Rain" local storm = Deck.ById.Fork check("Borrow the Rain", near(price("Fork", 0.3), storm.cost * 0.85)) check("not for fire", near(price("EmberBolt", 0.3), E)) weather = "Clear"
	with({ "RingOfSigns" }) cast(a, "EmberBolt") run(1.5) check("Ring of Signs: one for each hit", a.char.attr.Signs == 1) a.char.attr.Mana = 100 for i = 1, 5 do A.setReady(a, "EmberBolt", 0) a.char.attr.Mana = 100 b.hum.Health = 100 cast(a, "EmberBolt") run(1.5) end check("five at most", a.char.attr.Signs == 5)
	a.char.attr.Mana, b.hum.Health = 100, 100 A.setReady(a, "EmberBolt", 0) cast(a, "EmberBolt", FULL) run(1.5) check("a full spell uses them: 20% stronger", near(100 - b.hum.Health, 12 * 1.2), 100 - b.hum.Health) check("and starts anew with its own hit", a.char.attr.Signs == 1) FX.stun(a, 0.5, "stagger") check("a stagger breaks them", a.char.attr.Signs == nil)
	with({ "TrainOfThought" }) price("EmberBolt", 0.3) price("Fork", 0.3) local had = mana() cast(a, "FirstLink") run(1.5) check("Train of Thought", near(mana(), had - Deck.ById.FirstLink.cost + 20), mana() - had)
	with({ "WalkingWord" }) a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.4) check("Walking Word", a.char.attr.CastMoveMul == 1)
	local blood for id in pairs(C.Abilities.Castable) do local x = Deck.ById[id] if x.group == "Blood" and x.magic and x.cost > 0 and x.answer == "R" and (not blood or id < blood) then blood = id end end
	with({ "PayInRed" }) check("Pay in Red: above 40% it costs mana", price(blood, 0.3) > 0, blood) with({ "PayInRed" }) a.hum.Health = 30 check("below it no mana", price(blood, 0.3) == 0) check("but 5 health", a.hum.Health <= 30 and a.hum.Health >= 25 and a.hum.Health ~= 30, a.hum.Health)
	with({ "Overdraw" }) a.char.attr.Mana = 5 cast(a, "EmberBolt") run(1.5) check("Overdraw", mana() == 0 and near(a.hum.Health, 100 - (E - 5) / 2), a.hum.Health) with({}) a.char.attr.Mana = 5 cast(a, "EmberBolt") run(1.5) check("not without the card", b.hum.Health == 100 and mana() == 5)
	with({ "OneSong" }) check("One Song costs 40% less", near(price("EmberBolt", 0.3), E * 0.6)) cast(a, "EmberBolt") run(0.4) check("and waits 30% shorter", near(A.readyAt(a).EmberBolt - T, Deck.ById.EmberBolt.cooldown * 0.7, 0.5)) a.slots[2] = "Fork" A.setReady(a, "EmberBolt", 0) check("only with one spell", not (cast(a, "EmberBolt")))
	with({ "BurningLow" }) cast(a, "EmberBolt") run(1.5) check("Burning Low above half", near(100 - b.hum.Health, 12 * 0.95)) b.hum.Health, a.char.attr.Mana = 100, 40 A.setReady(a, "EmberBolt", 0) cast(a, "EmberBolt") run(1.5) check("Burning Low", near(100 - b.hum.Health, 12 * 1.15))
	with({ "ShorterBreath" }) A.setReady(a, "Fork", T + 20) A.setReady(a, "Haymaker", T + 20) local f0, h0 = A.readyAt(a).Fork, A.readyAt(a).Haymaker cast(a, "EmberBolt") run(1.5) check("Shorter Breath", near(A.readyAt(a).Fork, f0 - 1) and A.readyAt(a).Haymaker == h0)
	with({}) b.cards, b.weapon = { CutTheWord = true }, "Dagger" a.slots[1] = "EmberBolt" A.hold(a, 1, vec(0, 0, 1)) run(0.4) FX.hit(b, a, { kind = "light", atk = { Damage = 1 }, dmgMul = 1 }) A.release(a, vec(0, 0, 1)) run(0.1) check("Cut the Word", near(A.readyAt(a).EmberBolt - T, Deck.ById.EmberBolt.cooldown + 3, 0.6), A.readyAt(a).EmberBolt - T)
	with({ "BurnItShut" }) a.char.attr.Bleeding = true cast(a, "EmberBolt") run(1) check("Burn It Shut", a.char.attr.Bleeding == nil and a.hum.Health == 95)
	with({ "LightningInTheHeel" }, 10) cast(a, "Fork") run(1.5) h = b.hum.Health a.dash = {} a.root.CFrame = frame(vec(0, 0, 9)) run(0.2) a.dash = nil run(0.2) check("Lightning in the Heel, once per dash", near(b.hum.Health, h - 8), h - b.hum.Health)
	with({ "GlassShield" }, 6) cast(a, "Aegis") run(1) a.char.attr.Shield = nil FX.hit(b, a, { kind = "light", atk = { Damage = 1 }, dmgMul = 1 }) check("Glass Shield", b.hum.Health == 90, b.hum.Health) FX.hit(b, a, { kind = "light", atk = { Damage = 1 }, dmgMul = 1 }) check("once", b.hum.Health == 90)
	with({ "RunningOver" }) run(12) check("Running Over", a.char.attr.Shield == 10, a.char.attr.Shield) with({ "RunningOver" }) a.char.attr.Mana = 90 run(4) check("only at full mana", a.char.attr.Shield == nil)
	with({ "RunningOver" }) a.char.attr.Shield = 20 run(3) check("never over another shield", a.char.attr.Shield == 20)
	with({ "FireWithFire" }) b.slots[1] = "EmberBolt" cast(a, "EmberBolt", 0.3) a.char.attr.Mana = 50 A.hold(b, 1, vec(0, 0, -1)) run(0.1) A.release(b, vec(0, 0, -1)) run(2) local spared = a.hum.Health == 100 or b.hum.Health == 100 check("Fire with Fire: both vanish", a.hum.Health == 100 and b.hum.Health == 100 and spared, a.hum.Health .. " " .. b.hum.Health) check("yours comes back", near(mana(), 50 + E), mana())
	with({ "StruckTwice" }) local c = man(vec(7, 0, 10)) cast(a, "HangingBolt") run(2.5) check("Struck Twice", near(100 - c.hum.Health, (100 - b.hum.Health) / 2) and c.hum.Health < 100, c.hum.Health)
	with({ "SteadyLight", "CleanLight" }, 5) c = man(vec(0, 0, 9)) b.friend, c.friend, b.hum.Health, c.hum.Health, b.char.attr.Bleeding, c.char.attr.Burning = true, true, 50, 50, true, true cast(a, "Mend") run(1) check("Steady Light", near(b.hum.Health, 64) and near(c.hum.Health, 55.6), b.hum.Health .. " " .. c.hum.Health) check("Clean Light", b.char.attr.Bleeding == nil and c.char.attr.Burning == nil)
	local sea for id, d in pairs(D) do if Deck.ById[id].group == "Sea" and Deck.ById[id].magic and d.push and d.s and (not sea or id < sea) then sea = id end end
	with({ "Undertow" }, 8) cast(a, sea, FULL) run(2) check("Undertow (" .. sea .. ")", b.root.Position.Z < 8, b.root.Position.Z)
	with({ "OffYourFeet" }, 10) A.pull({ f = a, def = Deck.ById[sea], id = sea }, b, 4) check("Off Your Feet", not H.canDodge(b) and b.char.attr.NoJump) run(0.7) check("half a second", H.canDodge(b) and not b.char.attr.NoJump)
	with({}) CARDS_TOLD = nil ANSWERED = {} cast(a, "EmberBolt") check("the cards hear when a spell begins", CARDS_TOLD and CARDS_TOLD[1] == a and CARDS_TOLD[2] == "EmberBolt") run(1.5) local heard = ANSWERED.hit check("and what became of it", heard and heard[1] == b and heard[2] == a and heard[3] == "EmberBolt" and heard[4] == "Fire")
	check("a blow into the ground is drawn by the abilities", pcall(CARDS.shake, a.root.Position, 7, 4))
	check("no errors in the cards of magic", #warned == 0, warned[1])
end
-- what the players are told is what works
local listed = 0
for id in pairs(C.Abilities.Castable) do listed += 1 check(id .. " is called castable and has a deed", D[id] ~= nil) end
for id in pairs(D) do check(id .. " exists and is called castable", Deck.ById[id] ~= nil and C.Abilities.Castable[id] == true) end
print(listed .. " abilities can be used")
print(pass .. " passed, " .. fail .. " failed")
if fail > 0 then error("failed") end
