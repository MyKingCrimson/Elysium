-- Groups of players: the group itself (GroupService), what friends do to each other, and the cards that need a group (GroupCards), with the real cards, abilities and combat stand-ins behind them
local G = require({ __mod = "GroupService" })
local Perks = require({ __mod = "PerkDeck" })
local CD, GC = A.CardDeeds, require({ __mod = "GroupCards" })
task = { delay = function(s, fn) A.later(s, fn) end, defer = function(fn) fn() end, spawn = function(fn) fn() end }
CARDS.bind(setmetatable({ maxPoise = 100, night = function() return false end, fire = function() return false end, rise = function() return true end, finish = function() end,
	foe = function(f, g) return FX.foe(f, g) and not H.gentle(g, f) end }, { __index = FX }))
-- the share as CombatServer's applyDamage and resolveHit use it
local plainHurt = hurt
hurt = function(g, n, by, a, blocking) return plainHurt(g, by and by ~= g and n * H.groupShare(g, by) or n, by, a, blocking) end
FX.hurt = function(g, n, by) hurt(g, n, by, nil) end
local plainHit = FX.hit
FX.hit = function(f, g, a)
	if H.gentle(g, f) then a.react = function() FX.stun(g, 0.3, "flinch") return "flinch" end end
	plainHit(f, g, a)
end
local told = {}
FX.of = function(char) for _, f in ipairs(all) do if f.char == char then return f end end return nil end
CARDS.send = function(p, kind, d) table.insert(told, { p, kind, d }) end
local function last(p, kind) for i = #told, 1, -1 do if told[i][1] == p and told[i][2] == kind then return told[i][3] end end return nil end
local Z, ids = vec(0, 0, 1), 0
local function person(f, name, ...)
	ids += 1
	local at, cards = { CharacterName = name }, {}
	for _, id in ipairs({ ... }) do cards[id] = true end
	local p = { UserId = ids, DisplayName = name, Parent = true, Character = f.char, at = at, cards = cards, IsA = function(_, c) return c == "Player" end, GetAttribute = function(_, k) return at[k] end, SetAttribute = function(_, k, v) at[k] = v end,
		GetAttributeChangedSignal = function() return { Connect = function() end } end }
	f.player, f.cards = p, cards
	table.insert(everyone, p)
	CARDS.spawned(f)
	return p
end
-- n people in a row along x, 3 studs apart, all in one group when grouped
local function party(n, grouped, ...)
	for _, p in ipairs(everyone) do G.drop(p) end
	all, log, everyone, told = {}, {}, {}, {}
	T += 1000
	A.step()
	local out = {}
	for i = 1, n do out[i] = man(vec((i - 1) * 3, 0, 0), "Sword") person(out[i], "P" .. i, ...) end
	if grouped then for i = 2, n do
		T += 3
		assert(G.request(out[1].player, { op = "ask", id = out[i].player.UserId }))
		assert(G.request(out[i].player, { op = "accept", id = out[1].player.UserId }))
	end end
	T += 20
	return out
end
local function go(seconds) for _ = 1, math.ceil(seconds / 0.02) do run(0.02) for _, f in ipairs(all) do if f.state ~= "dead" then H.tick(f) end end end end
local function swing(f, g, o)
	o = o or {}
	local a = { slot = "Light", kind = o.kind or "light", move = { id = "m" }, charge = 0, dmgMul = 1, hits = {}, atk = { Damage = 20, Poise = 10 }, set = { Chain = 4 } }
	H.swing(f, a)
	local before = g.hum.Health
	FX.hit(f, g, a)
	return before - g.hum.Health
end
local tried = {}
local function text(id) tried[id] = true return Perks.ById[id].effect end
local function says(id, ...) local words = " " .. text(id):gsub("[%%%.,]", " ") .. " " for _, n in ipairs({ ... }) do check(id .. ": its text names " .. n, words:find(" " .. n .. " ", 1, true) ~= nil, words) end end
local function req(f, op, id) return G.request(f.player, { op = op, id = id }) end

-------------------------------------------------- the group
local p = party(9)
local ok, words = req(p[1], "ask", p[2].player.UserId)
check("an invitation goes out", ok and last(p[2].player, "GroupAsk").name == "P1", words)
check("nobody is in a group yet", G.size(p[1].player) == 0)
check("not twice at once", not req(p[1], "ask", p[2].player.UserId))
check("only the one who was asked can accept", not req(p[3], "accept", p[1].player.UserId))
ok = req(p[2], "accept", p[1].player.UserId)
check("accepted: two", ok and G.size(p[1].player) == 2 and G.mates(p[1].player, p[2].player))
check("once only", not req(p[2], "accept", p[1].player.UserId))
check("both screens know", #last(p[1].player, "Group").members == 2 and #last(p[2].player, "Group").members == 2 and last(p[2].player, "Group").members[1].lead)
T += 3 check("only the leader asks", not req(p[2], "ask", p[3].player.UserId))
for i = 3, 8 do T += 3 req(p[1], "ask", p[i].player.UserId) T += 1 req(p[i], "accept", p[1].player.UserId) end
check("eight", G.size(p[1].player) == 8) T += 3
ok, words = req(p[1], "ask", p[9].player.UserId) check("never nine", not ok and words == "A group holds 8.", words)
check("a member can't remove", not req(p[2], "remove", p[3].player.UserId) and G.size(p[1].player) == 8)
check("the leader can", req(p[1], "remove", p[3].player.UserId) and G.size(p[1].player) == 7 and G.size(p[3].player) == 0 and #last(p[3].player, "Group").members == 0)
req(p[1], "leave") check("the next one leads", G.size(p[2].player) == 6 and G.members(p[2].player)[1] == p[2].player)
p = party(2, true) req(p[1], "leave") check("one alone is no group", G.size(p[2].player) == 0)
p = party(3) req(p[1], "ask", p[2].player.UserId) T += 31 check("30 s", not req(p[2], "accept", p[1].player.UserId))
req(p[1], "ask", p[2].player.UserId) T += 3 req(p[2], "decline", p[1].player.UserId) check("told politely", last(p[1].player, "GroupSays").text == "P2 would rather not.") check("and not asked again at once", not req(p[1], "ask", p[2].player.UserId)) T += 21 check("later again", req(p[1], "ask", p[2].player.UserId))
T += 3 req(p[3], "ask", p[2].player.UserId) req(p[2], "accept", p[3].player.UserId) ok, words = req(p[2], "accept", p[1].player.UserId) check("one group at a time", not ok and words == "You already have a group." and G.size(p[1].player) == 0, words)
check("nonsense is refused", not G.request(p[1].player, "x") and not G.request(p[1].player, { op = {} }) and not req(p[1], "ask", "1") and not req(p[1], "ask", 0 / 0) and not req(p[1], "remove", 3) and not req(p[1], "ask", p[1].player.UserId) and not req(p[1], "admin"))
-- fights
p = party(3) swing(p[1], p[2]) check("not during a fight", not req(p[1], "ask", p[2].player.UserId)) check("nor somebody who fights", not req(p[3], "ask", p[2].player.UserId)) T += 13 check("after it", req(p[1], "ask", p[2].player.UserId))
p = party(3, true) swing(p[3], p[1]) ok, words = req(p[1], "leave") check("leaving waits for the end of the fight", ok and words == "You leave the group once this fight is over." and G.mates(p[1].player, p[2].player), words)
go(2) check("still a friend", H.gentle(p[1], p[2])) check("the screen says so", last(p[2].player, "Group").members[1].going) go(12) check("then gone", G.size(p[1].player) == 0 and G.size(p[2].player) == 2 and not H.gentle(p[1], p[2]))
p = party(3, true) swing(p[3], p[1]) req(p[1], "leave") check("stays after all", req(p[1], "stay")) go(14) check("still there", G.size(p[1].player) == 3)
p = party(3, true) swing(p[3], p[2]) req(p[1], "remove", p[2].player.UserId) check("who was sent away can't stay", not req(p[2], "stay")) go(14) check("sent away", G.size(p[2].player) == 0)
p = party(3, true) swing(p[3], p[2]) G.drop(p[2].player) check("gone from the server: at once", G.size(p[1].player) == 2)

-------------------------------------------------- what friends do to each other
for n, share in pairs({ [2] = 0.25, [3] = 0.375, [4] = 0.5, [5] = 0.625, [6] = 0.75, [7] = 0.875, [8] = 1 }) do
	p = party(n, true)
	check(("a group of %d: %g of the damage"):format(n, share), near(swing(p[1], p[2]), 20 * share)) check("of the poise too", near(H.poise(p[2], 10, p[1], { kind = "light" }), 10 * share)) check("and of a wound", near(CARDS.woundChance(p[1].char, p[2].char, "Heavy", 0.4), 0.4 * share) and near(CARDS.share(p[1].char, p[2].char), share))
end
p = party(3) check("strangers: all of it", near(swing(p[1], p[2]), 20) and H.groupShare(p[1], p[1]) == 1 and H.groupShare(p[1], nil) == 1 and CARDS.share(nil, p[1].char) == 1)
p = party(2, true) local foe = man(vec(0, 0, 3), "Sword") foe.cards = {} check("an enemy as ever", near(swing(p[1], foe), 20) and near(swing(foe, p[1]), 20))
-- abilities: a friend is hurt a little, and nothing holds or throws them
local Abilities = Deck.ById
local checked, scratched = 0, 0
for id, def in pairs(Abilities) do
	if C.Abilities.Castable[id] and def.damage > 0 and def.answer ~= "N" then
		p = party(2, true) p[2].root.CFrame = frame(vec(0, 0, 3)) p[1].anyWeapon = true
		A.use(p[1], id, Z, true) go(2.5)
		local bad = {}
		for k, m in pairs(A.modsOf(p[2])) do if m.bad and m.till > T then table.insert(bad, k) end end
		checked += 1
		if p[2].hum.Health < 100 then scratched += 1 end
		if got(p[2], "down") or got(p[2], "push") or #bad > 0 or p[2].hum.Health < 75 then check(id .. " does a friend no more than a scratch", false, table.concat(bad, " ") .. " " .. tostring(p[2].hum.Health) .. " " .. tostring(got(p[2], "push")) .. tostring(got(p[2], "down"))) end
	end
end
check("abilities tried on a friend", checked > 90 and scratched > 60, scratched)
p = party(8, true) p[2].root.CFrame = frame(vec(0, 0, 3)) for i = 3, 8 do p[i].root.CFrame = frame(vec(0, 0, -50 - i)) end A.use(p[1], "Headbutt", Z) go(0.5) check("in a group of eight it is a real blow", got(p[2], "stun") ~= nil and p[2].hum.Health < 95, p[2].hum.Health)
p = party(2, true) p[2].root.CFrame = frame(vec(0, 0, 3)) foe = man(vec(0, 0, 9)) check("aiming goes past a friend", A.aimed(p[1], Z, 30, 0.5) == foe and A.aimed(p[1], Z, 30, 0.5, "friend") == p[2]) swing(p[1], p[2]) check("a slip of the blade doesn't end a friendship", A.friendly(p[1], p[2]))
p[2].state = "downed" check("Get Up reaches a fallen friend", A.aimed(p[1], Z, 20, 0.3, "fallen") == p[2]) p = party(2) p[2].root.CFrame = frame(vec(0, 0, 3)) p[2].state = "downed" check("not a stranger", A.aimed(p[1], Z, 20, 0.3, "fallen") == nil)

-------------------------------------------------- cards
local function with(n, who, ...) local q = party(n, true) for _, id in ipairs({ ... }) do q[who].cards[id] = true end return q end
says("NeverAlone", 25, "15") p = with(3, 1, "NeverAlone") p[3].root.CFrame = frame(vec(0, 0, 60)) go(0.6) check("both regain poise faster", near(H.poiseRegen(p[1]), 1.15) and near(H.poiseRegen(p[2]), 1.15)) check("not from afar", H.poiseRegen(p[3]) == 1) p[2].root.CFrame = frame(vec(0, 0, 26)) go(0.6) check("25 studs", H.poiseRegen(p[1]) == 1) p = party(2) p[1].cards.NeverAlone = true go(0.6) check("only with a group", H.poiseRegen(p[1]) == 1)
says("BadCompany", 8) p = with(3, 2, "BadCompany") foe = man(vec(0, 0, 90)) H.beaten(p[1], foe) check("everyone sees who did it", last(p[3].player, "See").list[1] == foe.char and last(p[1].player, "See").what == "BadCompany") told = {} go(8.1) check("8 s", last(p[3].player, "See") and #last(p[3].player, "See").list == 0) told = {} H.beaten(p[1], p[3]) check("never a friend", last(p[2].player, "See") == nil) p[2].cards = {} H.beaten(p[1], foe) check("somebody has to have the card", last(p[2].player, "See") == nil)
says("LastOneUp", "15") p = with(3, 1, "LastOneUp") foe = man(vec(0, 0, 3), "Sword") foe.cards = {} check("not while others stand", near(swing(foe, p[1]), 20)) p[2].state = "downed" check("nor with one", near(swing(foe, p[1]), 20)) p[3].state = "downed" check("15% less", near(swing(foe, p[1]), 17)) p = party(1) p[1].cards.LastOneUp = true foe = man(vec(0, 0, 3), "Sword") foe.cards = {} check("alone is not last", near(swing(foe, p[1]), 20))
says("LoneWolf", 60, 4) p = with(2, 1, "LoneWolf") foe = man(vec(0, 0, 3), "Sword") foe.cards = {} check("with a friend 4% less", near(swing(p[1], foe), 19.2)) p[2].root.CFrame = frame(vec(0, 0, 61)) check("without 4% more", near(swing(p[1], foe), 20.8)) p = party(1) p[1].cards.LoneWolf = true foe = man(vec(0, 0, 3), "Sword") foe.cards = {} check("no group at all too", near(swing(p[1], foe), 20.8))
says("BattleCry", 20, 45) p = with(3, 1, "BattleCry") p[3].root.CFrame = frame(vec(0, 0, 21)) for _, f in ipairs(p) do f.resolve = 50 end check("20 stamina for who hears it", CD.use(p[1], "BattleCry", Z) and p[1].resolve == 70 and p[2].resolve == 70 and p[3].resolve == 50) check("45 s", C.Perks.Keyed.BattleCry.wait == 45 and not CD.use(p[1], "BattleCry", Z))
says("PointThemOut", 10, 60) p = with(2, 1, "PointThemOut") check("nobody there", not CD.use(p[1], "PointThemOut", Z)) foe = man(vec(0, 0, 40)) check("marked", CD.use(p[1], "PointThemOut", Z) and last(p[2].player, "See").list[1] == foe.char and last(p[1].player, "See").list[1] == foe.char) check("60 s", C.Perks.Keyed.PointThemOut.wait == 60) go(9.8) check("10 s", #last(p[2].player, "See").list == 1) go(0.4) check("then gone", #last(p[2].player, "See").list == 0)
says("TradingPlaces", 15) p = with(2, 1, "TradingPlaces") p[2].root.CFrame = frame(vec(0, 0, 3), -Z) p[1].state, p[1].dash = "dash", { dir = Z, from = vec() } go(0.04) check("they change places", near(p[1].root.Position.Z, 3) and near(p[2].root.Position.Z, 0) and p[1].dash.from.Z == 3, p[1].root.Position.Z)
p[1].dash = { dir = -Z, from = vec() } go(0.04) check("15 s", near(p[1].root.Position.Z, 3)) go(15) check("then again", near(p[1].root.Position.Z, 0)) p = with(2, 1, "TradingPlaces") foe = man(vec(0, 0, 3)) p[1].state, p[1].dash = "dash", { dir = Z, from = vec() } go(0.04) check("never with an enemy, nor somebody beside the way", p[1].root.Position.Z == 0)
says("BehindYou", 30) p = with(2, 1, "BehindYou") foe = man(vec(3, 0, -40)) foe.creature = "Wolf" go(0.6) check("not at 40 studs", last(p[1].player, "Behind") == nil) foe.root.CFrame = frame(vec(3, 0, -28)) go(0.6) check("both are warned", last(p[1].player, "Behind").char == p[2].char and last(p[2].player, "Behind") ~= nil) told = {} go(3) check("once", last(p[2].player, "Behind") == nil)
p = with(2, 1, "BehindYou") foe = man(vec(3, 0, 20)) foe.creature = "Wolf" go(0.6) check("not in front", last(p[2].player, "Behind") == nil) foe.root.CFrame = frame(vec(3, 0, -20)) foe.creature = "Deer" go(0.6) check("a deer is no enemy", last(p[2].player, "Behind") == nil) local other = man(vec(3, 0, -20)) person(other, "X") go(0.6) check("a stranger with empty hands is none", last(p[2].player, "Behind") == nil) other.weapon = "Sword" go(0.6) check("with a sword they are", last(p[2].player, "Behind") ~= nil)
says("SharedBurden", 15) p = with(3, 1, "SharedBurden") LIMB_HITS = {} check("the wound goes to who carries it", not CARDS.breaks(p[2].char, "LeftArm") and LIMB_HITS[1][1] == p[1].char and LIMB_HITS[1][2] == "LeftArm" and LIMB_HITS[1][3] == 80, LIMB_HITS[1] and LIMB_HITS[1][3]) check("once in a fight", CARDS.breaks(p[2].char, "LeftArm")) T += 13 check("the next fight", not CARDS.breaks(p[2].char, "LeftArm")) T += 13 check("not their own", CARDS.breaks(p[1].char, "LeftArm")) p[1].root.CFrame = frame(vec(0, 0, 30)) check("15 studs", CARDS.breaks(p[2].char, "LeftArm"))
says("InOneVoice", 1) p = with(2, 1, "InOneVoice") foe = man(vec(1, 0, 20)) for i = 1, 2 do p[i].slots = { "EmberBolt" } p[i].player.b = nil end local cost = Abilities.EmberBolt.cost
local function spell(f) A.hold(f, 1, Z) go(0.3) A.release(f, Z) go(0.05) end
spell(p[1]) check("one alone pays all", near(p[1].char.attr.Mana, 100 - cost), p[1].char.attr.Mana) spell(p[2]) check("both pay half", near(p[1].char.attr.Mana, 100 - cost / 2) and near(p[2].char.attr.Mana, 100 - cost / 2), p[1].char.attr.Mana)
p = with(2, 1, "InOneVoice") foe = man(vec(1, 0, 20)) for i = 1, 2 do p[i].slots = { "EmberBolt" } end spell(p[1]) go(1) spell(p[2]) check("within a second", near(p[2].char.attr.Mana, 100 - cost))
says("UpYouGo", 14) p = with(2, 1, "UpYouGo") p[2].root.CFrame = frame(vec(0, 0, 4)) sent = {} workspace.Gravity = 196 check("up they go", CD.use(p[1], "UpYouGo", Z)) go(0.5) local upward, forward for _, s in ipairs(sent) do if s[1] == "Move" then if s[2].up > 0 then upward = s[2].up else forward = s[2].dist end end end
check("high enough for 14 studs", upward and upward ^ 2 / (2 * 196) >= 14 and upward ^ 2 / (2 * 196) < 17, upward) check("then forward onto the ledge", forward == 5) p = party(2) p[1].cards.UpYouGo = true p[2].root.CFrame = frame(vec(0, 0, 4)) check("only your own group", not CD.use(p[1], "UpYouGo", Z))
-- the admin menu: a dummy as a friend
p = party(1) local dummy = man(vec(0, 0, 4)) dummy.char.Destroying = { Once = function(_, fn) dummy.gone = fn end } dummy.char.IsA = function() return false end dummy.char.Name = "Dummy"
check("F2: a dummy joins", G.admin(p[1].player, "dummy") and G.size(p[1].player) == 2 and H.gentle(dummy, p[1]) and near(swing(p[1], dummy), 5)) check("its name is on the screen", last(p[1].player, "Group").members[2].name == "Dummy") check("nobody left to join", not G.admin(p[1].player, "dummy")) T += 20 check("removed by its place in the list", req(p[1], "remove", "2") and G.size(p[1].player) == 0) G.admin(p[1].player, "dummy") dummy.gone() check("destroyed: gone", G.size(p[1].player) == 0)
local n = 0
for id in pairs(tried) do n += 1 check(id .. " is marked Working", C.Perks.Working[id] == true) end
check("no errors", #warned == 0, warned[1])
print(("%d cards, %d abilities on a friend, %d passed, %d failed"):format(n, checked, pass, fail))
if fail > 0 then error("failed") end
