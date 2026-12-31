-- ProgressionService + SkillService together with stand-in players: saving, moving over, fighting, requests, admin
local function signal() return { Connect = function() return { Disconnect = function() end } end } end
local function inst(name, attrs)
	local a = attrs or {}
	return { Name = name, Attr = a, Parent = true,
		GetAttribute = function(_, k) return a[k] end, SetAttribute = function(_, k, v) a[k] = v end,
		FindFirstChild = function() return nil end, FindFirstChildOfClass = function(s, c) return c == "Humanoid" and s.Hum or nil end }
end
local realOs, ahead = os, 0
os = { clock = function() return realOs.clock() + ahead end, time = realOs.time }
local plainScript = mkScript
mkScript = function(name)
	local s = plainScript(name)
	s.Parent.Parent = { FindFirstChild = function() return nil end }
	return s
end
local any
any = setmetatable({}, { __index = function() return any end })
Enum = any
game = { GetService = function(_, n)
	if n == "Players" then return { PlayerRemoving = signal(), GetPlayers = function() return {} end } end
	if n == "CollectionService" then return { GetTagged = function() return {} end } end
	return { WaitForChild = function(_, c)
		if c == "Progression" or c == "Skills" then return { WaitForChild = function(_, m) return { __mod = m } end } end
		return { __mod = c }
	end, FindFirstChild = function(_, c) return nil end }
end }
task = { spawn = function() end, defer = function() end, delay = function() end, wait = function() end }
MODS.ItemData = function() return { Items = {} } end
MODS.WeaponData = function() return { Katana = { Name = "Katana" } } end
local slot, account, gold = nil, nil, 1000
MODS.CraftService = function()
	return { data = function() slot.craft = slot.craft or { xp = {} } return slot.craft end,
		spendGold = function(_, n) if gold < n then return false end gold -= n return true end }
end
local S = require({ __mod = "SkillService" })
local P = S.PROG
local R, B, C, K = P.R, P.B, P.R.C, S.K
local pass, fail = 0, 0
local function check(name, ok, detail)
	if ok then pass += 1 else fail += 1 print("FAIL " .. name .. (detail ~= nil and "  (" .. tostring(detail) .. ")" or "")) end
end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end

check("GameServer opens the playtest store, never the live one", require({ __mod = "StoreProbe" }) == "ElysiumProfiles_Playtest_v2", require({ __mod = "StoreProbe" }))
local player = inst("Tester")
local pushes = {}
player.Character = inst("Tester", { CombatState = "idle" })
player.Character.Hum = { Health = 50, MaxHealth = 100 }
S.setEvent({ FireClient = function(_, _, what, ...) table.insert(pushes, { what, ... }) end })
P.setPush(S.fire)
S.init({ current = function() return slot end, account = function() return account end, sync = function() end, notify = function() end })

-- an old save: two characters, one with a job higher than the other
local X = S.D.xpForLevel
local raw = { version = 1, slots = {
	{ skills = { xp = { Strength = X("Strength", 40), Light = X("Light", 20), Hunting = X("Hunting", 30) } }, craft = { xp = { Mining = X("Mining", 12), Smithing = 0 } } },
	{ skills = { xp = { Magic = X("Magic", 60) } }, craft = { xp = { Mining = X("Mining", 55) } } }, 0 } }
local function profileOf(r) local p = { slots = {} } for i = 1, 3 do local c = r.slots[i] p.slots[i] = type(c) == "table" and { created = i, skills = {}, craft = { xp = c.craft and c.craft.xp or {} } } or false if p.slots[i] then S.unpackInto(p.slots[i], c) end end P.load(p, r) return p end
local prof = profileOf(raw)
account = prof.account
check("jobs: the best of every slot", S.D.levelForXp("Mining", account.xp.Mining) == 55 and S.D.levelForXp("Hunting", account.xp.Hunting) == 30)
check("fighting levels became stats", prof.slots[1].build.stats.Strength >= 38 and prof.slots[2].build.stats.Attunement >= 55, prof.slots[1].build.stats.Strength)
slot = prof.slots[2]
S.onPlay(player, slot)
check("both slots use one table of job XP", slot.craft.xp == account.xp and slot.skills.xp == account.xp)
check("levels are published", player.Attr.MagicLevel == slot.build.stats.Attunement and player.Attr.CombatRating == R.ratingForXP(slot.build.xp) and player.Attr.HuntingLevel == 30)
check("old names still answer", S.level(player, "Magic") == slot.build.stats.Attunement and S.levels(player).Hunting == 30)

-- saved and loaded again: nothing changes
local packed = { version = 2, account = P.packAccount(prof), slots = { { build = prof.slots[1].build, skills = S.pack(prof.slots[1]) }, { build = slot.build, skills = S.pack(slot) }, 0 } }
local again = profileOf(packed)
check("a second load keeps the build and the jobs", again.slots[2].build.xp == slot.build.xp and again.slots[2].build.stats.Attunement == slot.build.stats.Attunement and again.account.xp.Mining == account.xp.Mining and #again.slots[2].build.hand.cards == #slot.build.hand.cards)

-- a new fighter
slot = { created = 9, name = "New" }
S.onPlay(player, slot)
check("a new character plays with 15 points and the shared jobs", slot.build.free == 15 and slot.craft.xp == account.xp)
local rate = K.CombatXP.XPPerDamage
local function foe(kind, hp) local m = inst(kind, {}) return { char = m, hum = { Health = hp, MaxHealth = hp }, creature = kind } end
local me = { player = player, char = player.Character, hum = player.Character.Hum, weapon = "Katana", atk = { kind = "light" } }
S.damaged(foe("Deer", 100), me, 100, 60, 40, { Cost = 8 })
check("a hit gives combat XP once", near(slot.build.xp, 40 * rate), slot.build.xp)
check("and leans to Medium, Dexterity, Endurance", slot.build.use.Medium > slot.build.use.Dexterity and slot.build.use.Endurance > 0 and slot.build.use.Strength == nil)
local other = { player = inst("Other"), char = inst("Other"), hum = { Health = 100, MaxHealth = 100 } }
local before = slot.build.xp
S.damaged(other, me, 100, 0, 100, {})
check("players give nothing", slot.build.xp == before)
check("casting gives nothing by itself, but tells where points go", S.addXP(player, "Magic", 10, "cast") == 0 and slot.build.xp == before and slot.build.use.Attunement == 10)
S.addCombatXP(player, nil, R.xpForRating(5) - slot.build.xp)
check("rating 5: a perk hand and an ability hand are dealt", R.ratingForXP(slot.build.xp) == 5 and #slot.build.hand.cards == 3 and #slot.build.abilityHand.cards == 3)
check("8 points by use, 4 to place", slot.build.free == 19, slot.build.free)
local last = pushes[#pushes]
check("the screens hear of it", last[1] == "Progress" and last[3].level == 5 and last[2].rating == 5)

-- requests
local function ask(...) return P.request(player, ...) end
check("fighting blocks a respec", (ask("respec", "Medium")) == false)
local ok = ask("place", { Vigor = 10, Strength = 9 })
check("points are placed", ok and slot.build.stats.Vigor == 10 and slot.build.free == 0)
check("more than there are is refused", ask("place", { Vigor = 1 }) == false)
check("a broken request changes nothing", ask("place", { Vigor = -5, Strength = 0 / 0 }) == false and ask("place", "x") == false and ask("lock", nil) == false and ask("equip", 5) == false and ask("jobPerk", {}) == false and ask("keep", {}) == false)
check("max health follows Vigor, health keeps its share", near(player.Character.Hum.MaxHealth, 100 + 10 * C.Stats.Per.Health) and near(player.Character.Hum.Health / player.Character.Hum.MaxHealth, 0.5, 0.02))
check("Vigor feeds the carry limit and breath", slot.attributes.Vigor == 10)
local card = slot.build.hand.cards[1]
check("a card that was not dealt can't be kept", ask("keep", "nope") == false and #slot.build.perks == 0)
check("a dealt card can", (ask("keep", card)) == true and slot.build.perks[1] == card and slot.build.hand == nil)
check("lock and unlock", (ask("lock", { "Medium", true })) == true and slot.build.locks.Medium == true)
local ability = slot.build.abilityHand.cards[1]
check("an ability is learned and sits in a slot", (ask("keepAbility", ability)) == true and slot.build.abilities[1] == ability)
check("unknown requests are not handled", not P.handles("admin") and not P.handles(nil) and P.handles("place"))

-- respec, out of the fight
ahead = 60
local vigor, free = slot.build.stats.Vigor, slot.build.free
check("a respec gives 10 points back for gold", (ask("respec", "Vigor")) == true and slot.build.stats.Vigor == vigor - 10 and slot.build.free == free + 10 and gold < 1000, gold)
gold = 0
check("no gold, no respec", (ask("respec", "Strength")) == false and slot.build.stats.Strength == 9)
ahead = 0

-- jobs
local mined = account.xp.Hunting
S.addXP(player, "Hunting", 1000, "kill")
check("a job rises for every character", account.xp.Hunting >= mined + 1000 and prof.slots[1].craft.xp ~= nil)

-- damage: at 0 nothing, at 100 class + stat
local plain = S.outgoing({ player = inst("x"), weapon = "Katana" }, nil, 100, {})
P.admin(player, "reset", {})
check("a new fighter hits plainly", near(S.outgoing(me, nil, 100, {}), 100))
P.admin(player, "stat", { id = "Medium", level = 100 })
local pve, pvp = S.outgoing(me, nil, 100, {}), S.outgoing(me, other, 100, {})
check("Medium 100 hits harder, half as much against players", pve > 125 and near(pvp - 100, (pve - 100) / 2, 0.1), pve)
check("creatures don't scale", S.outgoing({ creature = "Wolf" }, me, 10, {}) == 10)

-- admin: every card, ability and stat can be set
local all = true
for _, c in ipairs(R.Perks.List) do all = all and P.admin(player, "perk", { id = c.id }) end
check("every card can be given", all and #slot.build.perks == #R.Perks.List)
for _, c in ipairs(R.Perks.List) do P.admin(player, "perk", { id = c.id }) end
check("and taken", #slot.build.perks == 0)
for _, a in ipairs(R.Abilities.List) do all = all and P.admin(player, "ability", { id = a.id }) end
check("every ability can be given", all and #slot.build.abilities == #R.Abilities.List)
for _, id in ipairs(C.Stats.Order) do all = all and P.admin(player, "stat", { id = id, level = 77 }) and slot.build.stats[id] == 77 end
check("every stat can be set", all)
P.admin(player, "rating", { level = 80 })
check("a rating can be set", R.ratingForXP(slot.build.xp) == 80 and player.Attr.CombatRating == 80)
slot.build.hand = nil
P.admin(player, "hand")
check("a hand can be dealt", slot.build.hand ~= nil and #slot.build.hand.cards == 5)
check("nonsense is refused", P.admin(player, "stat", { id = "Luck", level = 5 }) == false and P.admin(player, "boom", nil) == false and P.admin(player, "rating", { level = 0 / 0 }) == false)

-- the ring shatters
local jobsBefore = account.xp.Mining
P.onLost(player, slot)
P.onLost(player, slot)
check("a lost life of rating 80 leaves one Echo, jobs stay", account.echoes == 1 and account.xp.Mining == jobsBefore)

print(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end
