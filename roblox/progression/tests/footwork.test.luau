-- FootworkCards behind the real cards and the stand-in fight of abilities.test.luau
local N, Perks = require({ __mod = "BodyConfig" }).Footwork, require({ __mod = "PerkDeck" })
svc.ClockTime = 12
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end }, { __index = FX }))
local blinded = {}
CARDS.send = function(p, kind) if kind == "Blind" then blinded[p] = true end end
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
local mates = {}
A.mates = function(f, g) return f ~= g and mates[f] and mates[g] or false end
local function person(at, weapon, ...)
	local f, cards, attrs = man(at, weapon), {}, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	f.player = { Parent = true, Character = f.char, cards = cards, IsA = function() return true end, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }
	f.cards, f.char.FindFirstChildWhichIsA = cards, function() return nil end
	H.spawned(f) f.resolve = 50
	return f
end
local function go(s) for _ = 1, math.ceil(s / 0.04 - 1e-6) do run(0.04) for _, f in ipairs(all) do H.tick(f) end end end
local function duel(weapon, ...) all, blinded, mates, walls = {}, {}, {}, nil T += 1e4 return person(vec(0, 3, 0), weapon, ...), person(vec(0, 3, 4), "Sword") end
local function swing(f, hits) f.atk, f.state = { kind = "heavy", hits = hits or {} }, "recovery" go(0.08) f.atk, f.state = nil, "idle" go(0.08) end
local base = (function() local f = duel("Greataxe") swing(f) return f.resolve end)()

local f, g = duel("Greataxe", "FollowTheWeight") swing(f) check("stamina back after a miss", near(f.resolve - base, N.Weight, 0.5), f.resolve - base)
f, g = duel("Greataxe", "FollowTheWeight") swing(f, { [g] = 1 }) check("not after a hit", near(f.resolve, base, 0.5)) f, g = duel("Dagger", "FollowTheWeight") swing(f) check("not with a dagger", near(f.resolve, base, 0.5))
f, g = duel("Greataxe", "DustCloud") swing(f) check("dust in the eyes", blinded[g.player] and not blinded[f.player]) blinded = {} go(2) swing(f) check("15 seconds", not blinded[g.player]) go(N.Dust.wait) swing(f) check("then again", blinded[g.player])

f, g = duel("Greataxe", "WindUp") local plain = H.speed(f, 10) f.atk, f.state = { kind = "heavy", hits = {}, charging = true }, "windup" check("full speed while charging", near(H.speed(f, 10 * N.AttackMove), plain)) f.atk.charging = false check("not after", near(H.speed(f, 4), plain * 0.4))
f, g = duel("Greataxe", "LetThemFlinch") f.atk, f.state = { kind = "heavy", hits = {}, charging = true }, "windup" local a = f.atk go(0.2) check("nobody flinched", not a.flinched) g.blocking = true go(0.1) check("a guard too early", a.flinched)
local with = H.damage(g, 10, f, {}, a, false) a.flinched = nil check("20% more", near(with / H.damage(g, 10, f, {}, a, false), 1 + N.Flinch.more))
f, g = duel("Greataxe", "LetThemFlinch") g.blocking = true f.atk, f.state = { kind = "heavy", hits = {}, charging = true }, "windup" a = f.atk go(0.3) check("a guard that was up already is no flinch", not a.flinched)

f, g = duel("Sword", "HalfSword") g.char:SetAttribute("GearArmor", 60) local G = require({ __mod = "GearConfig" }) a = { kind = "heavy", hits = {} } with = H.damage(g, 10, f, {}, a, false) local less = H.poise(g, 10, f, a, false) f.cards.HalfSword = nil
local stops = G.guard(60) check("a fifth of the armour", stops > 0 and near(with / H.damage(g, 10, f, {}, a, false), (1 - stops * 0.8) / (1 - stops))) check("less poise", near(less / H.poise(g, 10, f, a, false), 1 - N.Half.poise))
f, g = duel("Greataxe", "TowerAndGate") a = { kind = "spell", ability = "EmberBolt", magic = true } check("spells on the guard", near(H.poise(f, 10, g, a, true), 6)) check("not without a guard", near(H.poise(f, 10, g, a, false), 10))

-- slipping away: a fighter in between, then a wall
f, g = duel("Sword", "SlipAway", "Gone") g.root.Position = vec(0, 3, 12) local other = person(vec(0, 3, 6), "Sword") mates = { [f] = true, [other] = true } other.root.Position = vec(4, 3, 6) f.dash = {} go(0.2) other.root.Position = vec(0, 3, 6) go(0.4) f.dash = nil check("behind a fighter", f.resolve >= 50 + N.Slip.stamina) check("and gone", f.char:GetAttribute("Veil") == 0) go(1.6) check("for a moment", f.char:GetAttribute("Veil") == nil)
f, g = duel("Sword", "SlipAway") g.root.Position = vec(0, 3, 12) f.dash = {} go(0.6) check("not in the open", f.resolve < 55)
f, g = duel("Sword", "SlipAway") g.root.Position = vec(0, 3, 12) f.dash = {} go(0.1) walls = function(from) return from end go(0.5) walls = nil check("behind a wall", f.resolve >= 50 + N.Slip.stamina and f.char:GetAttribute("Veil") == nil)

f, g = duel("Sword", "Needlework") g.hum.Health, f.hum.Health = 40, 50 CARDS.medicine(f.char, 10, function() end) check("not a stranger", g.hum.Health == 40) mates = { [f] = true, [g] = true } CARDS.medicine(f.char, 10, function() end) check("half for a friend", g.hum.Health == 45)
local texts = { FollowTheWeight = { N.Weight }, DustCloud = { N.Dust.studs, N.Dust.wait }, LetThemFlinch = { N.Flinch.studs, 20 }, HalfSword = { 20, 25 }, TowerAndGate = { 40 }, SlipAway = { N.Slip.stamina, N.Slip.wait }, Gone = { N.Gone.time, N.Gone.wait }, Needlework = { N.Needle.studs }, LoyalHorse = { 25 }, WindUp = {} }
for id, numbers in pairs(texts) do check(id .. " works", C.Perks.Working[id]) for _, n in ipairs(numbers) do check(id .. ": its text names " .. n, Perks.ById[id].effect:find(tostring(n), 1, true)) end end
print(("footwork: %d passed, %d failed"):format(pass, fail)) assert(#warned == 0, warned[1])
if fail > 0 then error("failed") end
