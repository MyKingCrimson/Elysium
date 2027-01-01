-- the fallen: raising by hand, carrying, Broad Back and Where They Fell (RescueService), behind the real cards and stances and the stand-in fight of abilities.test.luau
local S, R = require({ __mod = "StanceService" }), require({ __mod = "RescueService" })
local B, Perks = require({ __mod = "BodyConfig" }).Rescue, require({ __mod = "PerkDeck" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
local placed = nil
CFrame.new = function(x, y, z) if type(x) == "number" then placed = { x, y, z } end return frame(vec()) end CFrame.Angles = function() return frame(vec()) end CF.__mul = function(a) return a end
local DRAWN = { -0.4, 1.15, 0.56 } if not BARE then MODS.LowStances = function() return { Carried = { at = DRAWN } } end svc.FindFirstChild = function(_, n) return n == "LowStances" and { __mod = n } or nil end end -- the drawn clips of the animation thread
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
local told = {}
CARDS.send = function(p, kind) told[kind] = (told[kind] or 0) + 1 end
FX.say = function() end
FX.raise = function(f, health) f.hum.Health, f.state = health, "idle" end
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local models, grouped = {}, true
require({ __mod = "CampModels" }).meadow = function() local m = { Destroy = function(s) s.gone = true end } table.insert(models, m) return m end
A.mates = function(f, g) return grouped and f ~= g and f.player ~= nil and g.player ~= nil and not f.stranger and not g.stranger end
Instance.new = function(class)
	local o = { class = class, Destroy = function(s) s.Parent, s.gone = nil, true end }
	for _, e in ipairs({ "PromptButtonHoldBegan", "PromptButtonHoldEnded", "Triggered" }) do local fns = {} o[e] = { Connect = function(_, fn) table.insert(fns, fn) end, fire = function(...) for _, fn in ipairs(fns) do fn(...) end end } end
	if class == "ProximityPrompt" then PROMPTS = PROMPTS or {} table.insert(PROMPTS, o) end
	return o
end
Vector2 = Vector2 or { new = function() end }
svc.AddTag = function() end
local function person(at, ...)
	local f, cards, attrs = man(at, "Sword"), {}, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	f.player = { Parent = true, Character = f.char, cards = cards, DisplayName = "x", IsA = function() return true end, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	f.cards, f.char.GetDescendants, f.root.Parent, f.char.FindFirstChildWhichIsA = cards, function() return {} end, f.char, function() return nil end
	H.spawned(f)
	return f
end
local function go(s) for _ = 1, math.ceil(s / 0.04 - 1e-6) do run(0.04) for _, f in ipairs(all) do if f.state ~= "dead" then H.tick(f) end end end end
local function fresh(...) all, PROMPTS, models, told, grouped = {}, {}, {}, {}, true T += 1e4 go(0.1) return person(vec(0, 3, 0), ...), person(vec(0, 3, 4)) end
local function fall(g) g.state, g.hum.Health = "downed", 1 go(0.1) return PROMPTS[#PROMPTS - 1], PROMPTS[#PROMPTS] end
local function hold(f, p, s) p.PromptButtonHoldBegan.fire(f.player) go(s) end
local function done(f, p) p.Triggered.fire(f.player) p.PromptButtonHoldEnded.fire(f.player) end

-- raising
local f, g = fresh() local raise, carry = fall(g)
check("two prompts on the body", raise.Name == "Raise" and carry.Name == "Carry" and #PROMPTS == 2 and raise.Parent == g.root)
hold(f, raise, 1) check("kneels beside them", S.of(f) == "crouch") done(f, raise) check("one second is no raising", g.state == "downed") check("and the hold is over", S.of(f) == nil)
hold(f, raise, B.Raise.time) done(f, raise) check("raised", g.state == "idle" and g.hum.Health == g.hum.MaxHealth * B.Raise.health) go(0.1) check("the prompts go", raise.gone and carry.gone)
f, g = fresh() raise = fall(g) done(f, raise) check("no raising without the hold", g.state == "downed")
f, g = fresh() raise = fall(g) hold(f, raise, 2) hurt(f, 5, man(vec(0, 3, 9), "Sword")) check("a blow breaks it off", told.LetGo == 1) go(2) done(f, raise) check("and nobody rises", g.state == "downed")
f, g = fresh() raise, carry = fall(g) f.stranger = true hold(f, raise, 5) done(f, raise) carry.Triggered.fire(f.player) check("not by a stranger", g.state == "downed" and R.carriedBy(g) == nil)
f, g = fresh() raise, carry = fall(g) f.root.CFrame = frame(vec(0, 3, 40)) f.root.Position = vec(0, 3, 40) hold(f, raise, 5) done(f, raise) check("not from afar", g.state == "downed")

-- carrying
f, g = fresh() raise, carry = fall(g) local free = H.speed(f, 10) placed = nil carry.Triggered.fire(f.player)
check("where the clips say, else the own number", placed ~= nil and placed[2] == (if BARE then B.Carry.at[2] else DRAWN[2]))
check("over the shoulder", R.carriedBy(g) == f and S.of(f) == "carry" and S.of(g) == "carried" and g.hum.PlatformStand and not carry.Enabled) go(1) check("and stays there", R.carriedBy(g) == f and S.of(g) == "carried")
check("slower", near(H.speed(f, 10), free * B.Carry.speed)) check("no running", not H.canSprint(f))
S.request(f.player, { want = "stand" }) check("the crouch key puts them down", R.carriedBy(g) == nil and not g.hum.PlatformStand and S.of(f) == nil and carry.Enabled and g.state == "downed")
for _, way in ipairs({ "stunned", "downed", "casting" }) do f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) f.state = way go(0.1) check("let go when " .. way, R.carriedBy(g) == nil) end
f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) f.blocking = true go(0.1) check("let go to guard", R.carriedBy(g) == nil)
f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) g.state = "idle" go(0.1) check("set down when they wake", R.carriedBy(g) == nil and S.of(g) == nil and carry.gone)
f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) grouped = false go(0.1) check("set down when the group ends", R.carriedBy(g) == nil)
f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) g.char.Parent = nil go(0.1) check("nothing left when they leave", S.of(f) == nil)
f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) f.char.Parent = nil all = { g } person(vec(0, 3, 90)) check("nor when the carrier leaves", R.carriedBy(g) == nil and not g.hum.PlatformStand)

-- the cards
f, g = fresh("BroadBack") free = H.speed(f, 10) raise, carry = fall(g) carry.Triggered.fire(f.player) check("Broad Back: not slower, and runs", near(H.speed(f, 10), free) and H.canSprint(f) and R.carriedBy(g) == f)
local text = Perks.ById.WhereTheyFell.effect for _, n in ipairs({ B.Meadow.studs, B.Meadow.time }) do check("Where They Fell: its text names " .. n, text:find(tostring(n))) end
f, g = fresh("WhereTheyFell") raise = fall(g) go(0.2) check("flowers", #models == 1 and not models[1].gone) check("twice as fast", near(raise.HoldDuration, B.Raise.time / 2))
check("no stagger among them", H.onlyPushed(f, vec(0, 0, 1)) == true) f.root.Position = vec(0, 3, 60) f.root.CFrame = frame(vec(0, 3, 60)) go(0.6) check("but outside", not H.onlyPushed(f, vec(0, 0, 1)))
go(B.Meadow.time) check("they wither", models[1].gone and near(raise.HoldDuration, B.Raise.time)) f, g = fresh() fall(g) check("none without the card", #models == 0)
do local BODY = require({ __mod = "BodyConfig" }) f, g = fresh() raise, carry = fall(g) carry.Triggered.fire(f.player) BODY.On.fallen = 0 go(0.1) check("switched off: set down, no prompts", R.carriedBy(g) == nil and raise.gone and g.state == "downed") BODY.On.fallen = 1 end
for _, id in ipairs({ "BroadBack", "WhereTheyFell" }) do check(id .. " works", C.Perks.Working[id]) end
print(("rescue: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end
