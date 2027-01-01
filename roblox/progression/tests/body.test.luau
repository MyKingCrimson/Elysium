-- crouching, sitting, crawling, fear, blinding, stamina and falls (StanceService, FearService, StaminaService), behind the real cards and abilities and the stand-in fight of abilities.test.luau
local S, FEAR, STAM = require({ __mod = "StanceService" }), require({ __mod = "FearService" }), require({ __mod = "StaminaService" })
Vector2 = Vector2 or { new = function() end } svc.AddTag = function() end -- the prompts on the fallen (rescue.test.luau tries them)
do local make = Instance.new Instance.new = function(class, ...) local o = make(class, ...) local e = { Connect = function() end } if class == "ProximityPrompt" then o = { PromptButtonHoldBegan = e, PromptButtonHoldEnded = e, Triggered = e, Destroy = function() end } end return o end end
local B, Perks = require({ __mod = "BodyConfig" }), require({ __mod = "PerkDeck" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local Light = svc
Light.ClockTime = 12
local told = {}
CARDS.send = function(p, kind, d) table.insert(told, { p, kind, d }) end
local function last(p, kind) for i = #told, 1, -1 do if told[i][1] == p and told[i][2] == kind then return told[i][3] end end return nil end
local mates = {}
A.mates = function(f, g) return mates[f] and mates[g] or false end
local function person(f, ...)
	local cards, at = {}, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	local p = { Parent = true, Character = f.char, cards = cards, at = at, IsA = function() return true end, GetAttribute = function(_, k) return at[k] end, SetAttribute = function(_, k, v) at[k] = v end, GetAttributeChangedSignal = function() return { Connect = function() end } end }
	f.player, f.cards = p, cards
	f.char.FindFirstChildWhichIsA = function() return f.lamp and { Enabled = true } or nil end
	H.spawned(f)
	return p
end
local REGEN = 22
local function go(seconds, each)
	for _ = 1, math.ceil(seconds / 0.02 - 1e-6) do
		run(0.02)
		for _, f in ipairs(all) do
			if each then each(f, 0.02) end
			if f.state ~= "dead" then H.tick(f) end
			if f.state ~= "dead" and f.state ~= "downed" then f.resolve = math.min(100, f.resolve + REGEN * H.regen(f) * 0.02) end
		end
	end
end
local function fresh(...)
	all, log, told, mates, sent = {}, {}, {}, {}, {}
	T += 1000
	A.step()
	local f = man(vec(0, 0, 0), "Sword")
	person(f, ...)
	return f
end
local function other(at, ...) local g = man(at, "Sword") if ... ~= nil then person(g, ...) end return g end
local function at(f, k) return f.char:GetAttribute(k) end
local function want(f, w) T += 0.3 return S.request(f.player, { want = w }) end
local tried = {}
local function says(id, ...) tried[id] = true local words = " " .. Perks.ById[id].effect:gsub("[%%%.,]", " ") .. " " for _, n in ipairs({ ... }) do check(id .. ": its text names " .. n, words:find(" " .. n .. " ", 1, true) ~= nil, words) end end

---------------------------------------------------------------- crouching
local f = fresh()
check("crouches", want(f, "crouch") and at(f, "Stance") == "crouch" and near(H.speed(f, 16), 8)) check("noticed later", at(f, "Notice") == 0.7 and at(f, "NoticeWild") == 0.7)
go(1) check("stays so", at(f, "Stance") == "crouch") check("not twice at once", not S.request(f.player, { want = "nonsense" }) and not S.request(f.player, 5))
f.blocking = true go(0.1) check("keeps the guard up low", at(f, "Stance") == "crouch" and near(H.speed(f, 6), 6)) f.blocking = false
for name, set in pairs({ attack = function() f.atk = {} end, run = function() f.sprinting = true end, fall = function() f.state = "knockdown" end, vault = function() f.char:SetAttribute("Parkour", "vault") end, dash = function() f.dash = {} end, seat = function() f.hum.Sit = true end }) do
	f = fresh() want(f, "crouch") set() go(0.1) check(name .. " ends it", at(f, "Stance") == nil and at(f, "Notice") == nil)
end
f = fresh() want(f, "crouch") check("the sprint key stands up", H.canSprint(f) and at(f, "Stance") == nil) f.air = true check("not in the air", not want(f, "crouch")) f = fresh() f.char:SetAttribute("Swim", "top") check("not in the water", not want(f, "crouch"))
says("SameWind", "half") f = fresh("SameWind") want(f, "crouch") check("animals from half the distance", at(f, "NoticeWild") == 0.5 and at(f, "Notice") == 0.7)

says("QuietCasting") f = fresh("QuietCasting") local g = other(vec(0, 0, 20), "ToughStart") everyone = { f.player, g.player }
g.char.FindFirstChild = function(_, k) return k == "HumanoidRootPart" and g.root or nil end
local function seen(kind) local n = 0 for _, e in ipairs(sent) do if e[1] == kind then n += 1 end end return n end
f.char.FindFirstChild = function(_, k) return k == "HumanoidRootPart" and f.root or nil end
local one = function() sent = {} A.setReady(f, "EmberBolt", 0) cast(f, "EmberBolt", 0.3) run(1.5) return seen("Charge"), seen("Sign") end
local c, s = one() check("standing: both see it charge", c == 2 and s == 2, c .. " " .. s) want(f, "crouch") c, s = one() check("crouching: only the caster", c == 1, c) check("the sign that says how to answer stays", s == 2, s)
f.cards.QuietCasting = nil c = one() check("only with the card", c == 2) everyone = {}

says("Braced", 15) f = fresh("Braced") want(f, "crouch") f.blocking = true
g = other(vec(0, 0, 4)) g.creature = "Boar" g.root.AssemblyLinearVelocity = vec(0, 0, -18) go(0.1) check("a boar goes down", got(g, "down")) check("the guard stays low", at(f, "Stance") == "crouch")
log = {} g.state = "idle" go(5) check("once in 15 s", not got(g, "down")) g.state = "idle" go(10.2) check("then again", got(g, "down"))
f = fresh("Braced") f.blocking = true g = other(vec(0, 0, 4)) g.sprinting = true g.root.AssemblyLinearVelocity = vec(0, 0, -25) go(0.1) check("not standing", not got(g, "down")) f.blocking = false want(f, "crouch") f.blocking = true go(0.1) check("a sprinting enemy", got(g, "down"))
f = fresh("Braced") want(f, "crouch") f.blocking = true g = other(vec(0, 0, 4)) g.sprinting = true g.root.AssemblyLinearVelocity = vec(0, 0, 25) go(0.1) check("not one who runs away", not got(g, "down"))
f = fresh("Braced") want(f, "crouch") f.blocking = true g = other(vec(0, 0, 4)) g.hum.Sit = true g.hum.SeatPart = { Parent = { GetAttribute = function() return 40 end }, FindFirstChild = function() return nil end } g.root.AssemblyLinearVelocity = vec(0, 0, -40) go(0.1) check("a rider loses the saddle", got(g, "down") and g.hum.Sit == false)

---------------------------------------------------------------- sitting
f = fresh() f.hum.Health, f.resolve = 50, 0 check("sits", want(f, "sit") and H.speed(f, 16) == 0) go(10.1) check("1 health a second", near(f.hum.Health, 60, 1.01), f.hum.Health)
says("ShortRest") f = fresh("ShortRest") f.hum.Health = 50 check("twice the stamina only while sitting", H.regen(f) == 1) want(f, "sit") check("twice the stamina", H.regen(f) == 2) go(10.1) check("twice the health", near(f.hum.Health, 70, 2.01), f.hum.Health)
says("WarmCompany", 10, 25) f = fresh() g = other(vec(0, 0, 8), "WarmCompany") f.hum.Health = 50 want(f, "sit") go(10.1) local plain = f.hum.Health - 50 mates = { [f] = true, [g] = true } f.hum.Health = 50 go(10) check("a friend near: 25% faster", near((f.hum.Health - 50) / plain, 1.25, 0.13), f.hum.Health) g.root.CFrame = frame(vec(0, 0, 12)) f.hum.Health = 50 go(10) check("not from 12 studs", near(f.hum.Health - 50, 10, 1.01))
f = fresh() g = other(vec(0, 0, 3), "ToughStart") want(f, "sit") FX.hurt(f, 5, g) go(0.1) check("a blow ends the rest", at(f, "Stance") == nil) check("no sitting in a fight", not want(f, "sit")) check("but crouching", want(f, "crouch"))

---------------------------------------------------------------- down
says("Crawl", 5) f = fresh("Crawl") f.state = "downed" go(0.1) check("crawls", at(f, "Stance") == "crawl" and H.crawl(f) == 4) check("up 5 s sooner", H.downTime(f, 20) == 15) f.state = "idle" go(0.1) check("up again", at(f, "Stance") == nil)
f = fresh() f.state = "downed" go(0.1) check("without the card: as before", at(f, "Stance") == nil and H.crawl(f) == 0 and H.downTime(f, 20) == 20)

---------------------------------------------------------------- fear
local function keeper(way) local k = man(vec(0, 0, way), "Sword") k.creature = "Keeper" return k end
f = fresh() local k = keeper(30) go(0.6) check("it warns first", last(f.player, "Dread") and not at(f, "Afraid")) go(1) check("then you run", at(f, "Afraid") == "run" and last(f.player, "Flee").time > 1.3 and H.noGuard(f)) go(1.5) check("it ends", at(f, "Afraid") == nil) told = {} go(20) check("not again soon", last(f.player, "Dread") == nil)
f = fresh() keeper(30) go(0.6) f.blocking = true go(1.1) check("a raised guard keeps it out", at(f, "Afraid") == nil and last(f.player, "Firm")) f = fresh() keeper(60) go(2) check("not from afar", last(f.player, "Dread") == nil) f = fresh() walls = function(a, b) return b end keeper(30) go(2) walls = nil check("not through a wall", last(f.player, "Dread") == nil)
local function long(...) local p = fresh(...) local by = other(vec(0, 0, 90)) return p, by end
local function time(p, by) local t = T if not FEAR.frighten(p, by, 2) then return 0 end while A.has(p, "Fear") and T - t < 9 do go(0.02) end return T - t end
says("NoNameForIt", 20) f, g = long("NoNameForIt") FEAR.frighten(f, g, 2) check("slower by 20%, no running", at(f, "Afraid") == "slow" and near(H.speed(f, 10), 8) and last(f.player, "Flee") == nil and not H.noGuard(f))
says("HardStareBack", 20, 3) f, g = long("HardStareBack") FEAR.frighten(f, g, 1) go(1.3) check("slowed back", near(H.speed(g, 10), 8)) go(3.1) check("for 3 s", near(H.speed(g, 10), 10))
says("SteadyCompany", 20, 25) f, g = long() local usual = time(f, g) check("2 s are 2 s", near(usual, 2, 0.15), usual) f, g = long() local h = other(vec(15, 0, 0), "SteadyCompany") mates = { [f] = true, [h] = true } check("a friend near: 25% shorter", near(time(f, g) / usual, 0.75, 0.05)) h.root.CFrame = frame(vec(25, 0, 0)) check("20 studs", near(time(f, g), usual, 0.1))
f, g = long() Light.ClockTime = 23 check("longer in the dark", near(time(f, g) / usual, 1.25, 0.05)) f.lamp = true check("not with a light", near(time(f, g), usual, 0.1)) Light.ClockTime = 12
do local old = FX.of FX.of = function(c) for _, x in ipairs(all) do if x.char == c then return x end end return nil end
f, g = long() g.creature = "FeralDrake" check("a roar warns who is near", FEAR.around(g.char, 1e3, 1.6) == 1) check("not again at once", FEAR.around(g.char, 1e3, 1.6) == 0) go(1.1) check("then the fear", at(f, "Afraid") ~= nil)
f, g = long() g.creature = "FeralDrake" check("not from afar", FEAR.around(g.char, 0.5, 1.6) == 0) check("an unknown body does nothing", FEAR.around({}, 75, 1.6) == 0) FX.of = old end
f, g = long("ColdShoulder") check("Cold Shoulder: 30% shorter", near(time(f, g) / usual, 0.7, 0.05)) f, g = long("ItSaidNo") check("It Said No", time(f, g) == 0) f, g = long() cast(f, "Refuse") run(0.1) check("Refuse", not FEAR.frighten(f, g, 2)) f, g = long() FEAR.frighten(f, g, 5) cast(f, "SteadyBreath") run(0.3) check("Steady Breath ends it", at(f, "Afraid") == nil)

---------------------------------------------------------------- blinding
local function struck(id, does, ...)
	local a = fresh("ToughStart") local b = other(vec(0, 0, 6), ...) b.does = does
	A.setReady(a, id, 0) cast(a, id, FULL) run(1.4) return last(b.player, "Blind"), b
end
local bright, darkest for id in pairs(C.Abilities.Castable) do local d = Deck.ById[id] if d.magic and d.damage > 0 and d.answer == "R" and d.kind == "C" and d.cost <= 40 then if d.group == "Storm" and (not bright or id < bright) then bright = id end if d.group == "Ash" and (not darkest or id < darkest) then darkest = id end end end
local d = struck(bright, nil, "ToughStart") check("a full storm spell dazzles", d and d.kind == "Bright" and d.time == 1, bright) check("not when parried", struck(bright, "parry", "ToughStart") == nil) d = struck(darkest, nil, "ToughStart") check("a full one of ash darkens", d and d.kind == "Dark", darkest) check("fire does not", struck("EmberBolt", nil, "ToughStart") == nil)
says("EyesFront") check("Eyes Front: neither", struck(bright, nil, "EyesFront") == nil and struck(darkest, nil, "EyesFront") == nil) says("NightEyes") check("Night Eyes: twice as long", struck(bright, nil, "NightEyes").time == 2 and struck(darkest, nil, "NightEyes").time == 1) check("its screen is told", table.find(C.Perks.OnClient, "NightEyes") ~= nil)
do local a = fresh("ToughStart") local b = other(vec(0, 0, 6), "ToughStart") cast(a, bright, 0.3) run(1.4) check("a quick one only hurts", b.hum.Health < 100 and last(b.player, "Blind") == nil) end

---------------------------------------------------------------- running
local function sprint(seconds, p) p.sprinting = true p.root.AssemblyLinearVelocity = vec(0, 0, 25) p.resolve = 100 go(seconds) return 100 - p.resolve end
f = fresh() check("2 a second", near(sprint(10, f), 20, 0.1)) go(31) check("the last 20 stay", near(f.resolve, 20, 3) or not f.sprinting) check("then you walk", f.sprinting == false)
f = fresh() sprint(39, f) check("about 40 s", f.sprinting) go(1.2) check("and no longer", not f.sprinting and at(f, "Winded") and not H.canSprint(f)) go(0.9) check("soon again", H.canSprint(f) and not at(f, "Winded"), f.resolve)
f = fresh() g = other(vec(0, 0, -5), "ToughStart") FX.hurt(f, 1, g) check("4 in a fight", near(sprint(5, f), 20, 0.1))
says("LongRoad", "half") f = fresh("LongRoad") check("half", near(sprint(10, f), 10, 0.1)) f = fresh("LongRoad") g = other(vec(0, 0, -5), "ToughStart") FX.hurt(f, 1, g) check("not in a fight", near(sprint(5, f), 20, 0.1))
says("RunnersHeart", 4, 40) f = fresh("RunnersHeart") g = other(vec(0, 0, -5), "ToughStart") FX.hurt(f, 1, g) check("4 s free", near(sprint(5, f), 4, 0.2), 100 - f.resolve) f = fresh("RunnersHeart") g = other(vec(0, 0, 5), "ToughStart") FX.hurt(f, 1, g) check("only away from them", near(sprint(5, f), 20, 0.1))
says("TheRoadRemembers", 20) f = fresh("TheRoadRemembers") g = other(vec(15, 0, 0), "ToughStart") check("free", sprint(10, f) == 0) check("for those near", sprint(10, g) == 0) g.root.CFrame = frame(vec(30, 0, 0)) go(1) check("not from 30 studs", near(sprint(5, g), 10, 0.5))
says("ClimbersArms", 30) local function climb(p, pose) p.resolve = 100 p.char:SetAttribute("Parkour", pose) H.tick(p) local was = 100 - p.resolve p.char:SetAttribute("Parkour", nil) H.tick(p) return was end
f = fresh() check("a climb costs 5", climb(f, "climb") == 5 and climb(f, "wallrun") == 5 and climb(f, "slide") == 0 and climb(f, "airdash") == 0) f = fresh("ClimbersArms") check("30% less", near(climb(f, "climb"), 3.5))
f = fresh() f.char:SetAttribute("Parkour", "scale") f.resolve = 50 go(5) check("hanging still gives 2 a second back", near(f.resolve, 60, 0.1)) f.resolve = 50 f.root.AssemblyLinearVelocity = vec(0, 5, 0) go(5) check("3 a second while it goes up", near(f.resolve, 35, 0.1)) f.root.AssemblyLinearVelocity = vec(3, 0, 0) go(2) check("sideways too", near(f.resolve, 29, 0.1)) go(12) check("then the arms give in", at(f, "Winded") == true) f.root.AssemblyLinearVelocity = vec() go(3) check("hanging helps no more", f.resolve < 1) f.char:SetAttribute("Parkour", nil) go(2) check("and come back", at(f, "Winded") == nil)
f = fresh() f.char:SetAttribute("Parkour", "scale") f.resolve = 95 local lowest, up = 95, 0 for _ = 1, 4 do f.root.AssemblyLinearVelocity = vec(0, 7, 0) go(8) up += 56 lowest = math.min(lowest, f.resolve) f.root.AssemblyLinearVelocity = vec() go(4) end check("224 studs with three rests", up >= 224 and lowest > 10 and at(f, "Winded") == nil)

---------------------------------------------------------------- falls
local function fall(p, studs, o)
	o = o or {}
	local y, v = studs, 0
	p.hum.Health, p.air = 100, true
	p.root.CFrame, p.root.AssemblyLinearVelocity = frame(vec(0, y, 0)), vec() go(0.1)
	while y > 0 do v += 196.2 * 0.02 y -= v * 0.02 p.root.CFrame, p.root.AssemblyLinearVelocity = frame(vec(0, math.max(0, y), 0)), vec(0, -v, 0) go(0.02) end
	p.air = false p.root.AssemblyLinearVelocity = vec()
	if o.roll then p.char:SetAttribute("Parkour", "roll") end if o.swim then p.char:SetAttribute("Swim", "top") end
	go(0.3) p.char:SetAttribute("Parkour", nil) p.char:SetAttribute("Swim", nil)
	return 100 - p.hum.Health
end
for studs, hurt in pairs({ [10] = 0, [25] = 0, [30] = 0, [40] = 10, [60] = 30, [80] = 50 }) do f = fresh() local was = fall(f, studs) check(studs .. " studs: " .. hurt, near(was, hurt, 1.5), was) end
f = fresh() check("a roll halves it", near(fall(f, 80, { roll = true }), 25, 1)) check("water is free", fall(f, 80, { swim = true }) == 0) fall(f, 160) check("a deep one leaves you lying", f.state == "downed")
says("TuckAndRoll", 60) f = fresh("TuckAndRoll") check("rolled from 60: nothing", fall(f, 58, { roll = true }) == 0) check("without the roll it hurts", fall(f, 58) > 20) check("higher: half", near(fall(f, 90, { roll = true }), 30, 1))
f = fresh() for i = 0, 200 do f.root.CFrame, f.root.AssemblyLinearVelocity = frame(vec(0, 200 - i, 0)), vec(0, -25, 0) go(0.04) end f.root.AssemblyLinearVelocity = vec() go(0.3) check("a fast lift is no fall", f.hum.Health == 100)
f = fresh() for i = 0, 100 do f.root.CFrame, f.root.AssemblyLinearVelocity = frame(vec(0, 100 - i, 0)), vec(0, -12, 0) go(0.04) end f.root.AssemblyLinearVelocity = vec() go(0.3) check("nor a hill you walk down", f.hum.Health == 100)
f = fresh() f.char:SetAttribute("Traverse", "swing") check("nor a rope", fall(f, 80) == 0)

---------------------------------------------------------------- lying low, loud plate, listening, thrown weapons while running
local ray = workspace.Raycast
local function ground(colour, kind) workspace.Raycast = function(_, from, way) if way.Y > -1 then return nil end return { Position = from + way, Material = "Plastic", Instance = { IsA = function(_, c) return c == "BasePart" end, GetAttribute = function(_, k) return k == "Ground" and kind or nil end, Color = { ToHSV = function() return colour[1] / 360, colour[2], colour[3] end } } } end end
local GREEN, STONE = { 95, 0.4, 0.5 }, { 95, 0.05, 0.5 }
says("LieLow", 15) ground(GREEN) f = fresh("LieLow") check("sitting down on grass is lying down", want(f, "sit") and at(f, "Stance") == "lie" and at(f, "Veil") == 15 and H.speed(f, 16) == 0) check("hardly noticed", at(f, "Notice") == 0.3 and at(f, "NoticeWild") == 0.3)
g = other(vec(0, 0, 20), "ToughStart") f.hum.Health = 50 go(10.1) check("it rests you too", near(f.hum.Health, 60, 1.01)) check("it stays", at(f, "Veil") == 15)
want(f, "stand") check("up again: seen again", at(f, "Veil") == nil and at(f, "Notice") == nil and at(f, "Stance") == nil)
want(f, "sit") FX.hurt(f, 5, g) go(0.1) check("a blow ends it", at(f, "Veil") == nil and at(f, "Stance") == nil)
f = fresh("LieLow") ground(STONE) want(f, "sit") check("on stone you sit", at(f, "Stance") == "sit" and at(f, "Veil") == nil) f = fresh("LieLow") ground(STONE, "Grass") want(f, "sit") check("ground marked as grass", at(f, "Stance") == "lie") f = fresh() ground(GREEN) want(f, "sit") check("only with the card", at(f, "Stance") == "sit") workspace.Raycast = ray
says("QuietPlate") f = fresh() f.char:SetAttribute("WornPlate", 4) want(f, "crouch") check("plate gives a crouched body away", at(f, "Loud") and at(f, "Notice") == 0.85 and at(f, "NoticeWild") == 0.85) want(f, "stand") check("only while it crouches", at(f, "Loud") == nil) f = fresh("QuietPlate") f.char:SetAttribute("WornPlate", 4) want(f, "crouch") check("not with the card", at(f, "Loud") == nil and at(f, "Notice") == 0.7) f = fresh() f.char:SetAttribute("WornPlate", 2) want(f, "crouch") check("two pieces are quiet", at(f, "Loud") == nil)
says("QuietRoom", 3, 20) f = fresh("QuietRoom") g = other(vec(0, 0, 15), "ToughStart") go(4) local function hears() local d for _, e in ipairs(told) do if e[1] == f.player and e[2] == "See" and e[3].what == "QuietRoom" then d = e[3].list end end return d and #d or 0 end
check("nobody hides", hears() == 0) want(g, "crouch") go(1) check("a crouched player", hears() == 1) want(g, "stand") go(1) check("gone when they stand", hears() == 0) A.mod(g, "TheCloakStays", 5, { attr = "Veil", value = 0 }) go(1) check("an unseen one", hears() == 1) f.root.AssemblyLinearVelocity = vec(0, 0, 10) go(1) check("not while walking", hears() == 0)
f = fresh("QuietRoom") g = other(vec(0, 0, 25), "ToughStart") want(g, "crouch") go(4) check("20 studs", hears() == 0) g.root.CFrame = frame(vec(0, 0, 10)) mates = { [f] = true, [g] = true }
says("ArrowHabit", 5) local function thrown(way, set, ...)
	local a = fresh("PocketFullOfKnives") local b = other(vec(0, 0, 12), ...) b.root.CFrame = frame(vec(0, 0, 12), way) b.sprinting = true b.resolve = 100 if set then set(b) end
	local was = b.resolve A.blow({ f = a, id = "PocketFullOfKnives", def = { id = "PocketFullOfKnives", group = "Card", magic = false, answer = "P" }, deed = { thrown = true }, power = 1 }, b, { damage = 4, poise = 3, answer = "R" })
	return 100 - b.hum.Health, was - b.resolve
end
local AT, AWAY = vec(0, 0, -1), vec(0, 0, 1)
local hurt, paid = thrown(AT, nil, "ArrowHabit") check("caught in front", hurt == 0 and paid == 5, hurt .. " " .. paid) check("not from behind", thrown(AWAY, nil, "ArrowHabit") > 0) check("only with the card", thrown(AT, nil, "ToughStart") > 0) check("only while running", thrown(AT, function(b) b.sprinting = false end, "ArrowHabit") > 0) check("not without stamina", thrown(AT, function(b) b.resolve = 3 end, "ArrowHabit") > 0)

---------------------------------------------------------------- numbers changed while playing
check("F2 makes running dearer", select(1, B.tune("Run", 5)) and B.value("Run") == 5) f = fresh() check("at once", near(sprint(4, f), 20, 0.1)) B.tune("Run", 1e9) check("never past its most", B.value("Run") == 20) B.tune("Run", nil) check("as built", B.value("Run") == 2 and B.Stamina.Run == 2) check("nonsense is refused", not B.tune("Nope", 1) and not B.tune("Run", 0 / 0)) B.tune("FallFree", 50) check("falls too", B.fallHurt(60) == 10) B.tune("FallFree", nil)
B.tune("CrouchSpeed", 0.8) f = fresh() want(f, "crouch") check("crouched walk", near(H.speed(f, 10), 8)) B.tune("CrouchSpeed", nil)
for _, row in ipairs(B.Tune) do local v = B.value(row.id) check(row.id .. " lies between its ends", type(v) == "number" and v >= row.least and v <= row.most) end
for _, id in ipairs({ "Braced", "QuietCasting", "ShortRest", "WarmCompany", "Crawl", "SameWind", "NoNameForIt", "HardStareBack", "SteadyCompany", "EyesFront", "NightEyes", "LongRoad", "RunnersHeart", "TheRoadRemembers", "ClimbersArms", "TuckAndRoll", "LieLow", "QuietPlate", "QuietRoom", "ArrowHabit" }) do check(id .. " works and is tested", C.Perks.Working[id] and tried[id]) end
print(("body: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end
