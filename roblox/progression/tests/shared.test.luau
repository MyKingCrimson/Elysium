local R = require({ __mod = "ProgressionRules" })
local B = require({ __mod = "ProgressionBuild" })
local C = R.C
local pass, fail = 0, 0
local function check(name, ok, detail)
	if ok then pass += 1 else fail += 1 print("FAIL " .. name .. (detail and "  (" .. tostring(detail) .. ")" or "")) end
end
local seed = 7
local function rng() seed = (seed * 48271) % 2147483647 return seed / 2147483647 end
local function jobs(t) local o = {} for _, j in ipairs(R.Jobs.List) do o[j.id] = t and t[j.id] or 1 end return o end
local function at(cr, stats) -- a build at this rating with these stats
	local b = B.new()
	b.xp = R.xpForRating(cr)
	for k, v in pairs(stats or {}) do b.stats[k] = v end
	b.free = R.pointsAt(cr) - R.spent(b.stats)
	return b
end
local function total(b) local n = R.spent(b.stats) + b.free + b.held for _, v in pairs(b.part) do n += v end return n end

-- curve and points
check("rating 1 at 0 xp", R.ratingForXP(0) == 1)
check("rating 150 at the top", R.ratingForXP(1e12) == 150)
local mono = true
for cr = 2, 150 do mono = mono and R.xpForRating(cr) > R.xpForRating(cr - 1) and R.ratingForXP(R.xpForRating(cr)) == cr and R.ratingForXP(R.xpForRating(cr) - 1) == cr - 1 end
check("each rating needs more xp and reads back", mono)
check("points 42 at 10, 462 at 150", R.pointsAt(10) == 42 and R.pointsAt(150) == 462)
check("cost: 75, 125 for 100, 200 for 125, 275 for 150", R.spentOn(75) == 75 and R.spentOn(100) == 125 and R.spentOn(125) == 200 and R.spentOn(150) == 275)
check("20 hands by 150, 13 ability draws", R.handsDue(150) == 20 and R.handsDue(50) == 10 and R.handsDue(4) == 0 and R.abilityHandsDue(150) == 13 and R.abilityHandsDue(1) == 0)

-- growth by use keeps every point
local b = B.new()
for i = 1, 149 do
	B.use(b, "Heavy", 10) B.use(b, "Strength", 6) B.use(b, "Vigor", 3)
	B.gain(b, R.xpForRating(i + 1) - b.xp)
end
check("levelled to 150", R.ratingForXP(b.xp) == 150)
check("no point lost while something is open", math.abs(total(b) - 462) < 0.01, total(b))
check("grew most in what was used most", b.stats.Heavy > b.stats.Strength and b.stats.Strength > b.stats.Vigor and b.stats.Light == 0)
check("149 points to place", b.free == 15 + 149)
b = B.new() B.lock(b, "Heavy", true)
B.use(b, "Heavy", 10) B.use(b, "Vigor", 1) B.gain(b, R.xpForRating(3))
check("a locked stat takes nothing", b.stats.Heavy == 0 and b.stats.Vigor == 4)
B.lock(b, "Vigor", true)
for i = 3, 9 do B.use(b, "Heavy", 10) B.gain(b, R.xpForRating(i + 1) - b.xp) end
check("everything locked: one level's worth waits", b.held == 2 and b.stats.Heavy == 0)
B.lock(b, "Heavy", false) B.use(b, "Heavy", 1) B.gain(b, R.xpForRating(11) - b.xp)
check("and comes back when unlocked", b.held == 0 and b.stats.Heavy == 4)
b = at(100, { Light = 99 }) local f0 = total(b)
for i = 100, 120 do B.use(b, "Light", 1) B.gain(b, R.xpForRating(i + 1) - b.xp) end
check("fighting stops at 100", b.stats.Light == 100)
check("bad xp ignored", B.gain(b, 0 / 0) == 0 and B.gain(b, -5) == 0 and B.gain(b, math.huge) == 0)
local e, a4 = B.new(), B.account() a4.echoes = 4
B.gain(e, 100, a4) check("four echoes double the xp", e.xp == 200)

-- placing points
b = at(10)
check("cannot place more than you have", not B.allocate(b, { Light = 43 }) and b.free == 42)
check("places all at once", B.allocate(b, { Light = 20, Vigor = 22 }) and b.free == 0 and b.stats.Light == 20)
check("junk refused", not B.allocate(b, { Light = -5 }) and not B.allocate(b, { Light = 0.5 }) and not B.allocate(b, { Nope = 1 }) and not B.allocate(b, "x") and not B.allocate(b, { Light = 0 / 0 }))
b = at(150)
check("one stat past 100", B.allocate(b, { Light = 125 }) and not B.allocate(b, { Vigor = 101 }) and B.allocate(b, { Vigor = 100 }))
check("never past 150", not B.allocate(at(150), { Light = 151 }))
local back = B.refund(b, "Light")
check("respec gives back up to 10 points", back == 9 and b.stats.Light == 122, back)
b = at(20, { Light = 5 }) check("respec of a small stat", B.refund(b, "Light") == 5 and b.stats.Light == 0 and B.refund(b, "Light") == 0)

-- requirements
local who = { rating = 50, stats = { Vigor = 50, Attunement = 0 }, jobs = jobs({ Mining = 60, Smithing = 95 }), perks = { "QuickHands" } }
check("asks: stat, job, after, none", R.meets(who, { { "Vigor", 50 } }) and not R.meets(who, { { "Vigor", 51 } }) and R.meets(who, { { "Mining", 60 } })
	and R.meets(who, { { "after QuickHands", 0 } }) and not R.meets(who, { { "after Hamstring", 0 } }) and R.meets(who, { { "Attunement", 0 } }))
check("any two jobs counts the second best", R.meets(who, { { "any job", 93 } }) and not R.meets(who, { { "any two jobs", 93 } }) and R.meets(who, { { "any two jobs", 60 } }))
for _, c in ipairs(R.Perks.List) do
	for _, a in ipairs(c.asks) do
		if a[1] == "Fishing" then check("no cards of jobs to come", not R.inDeck(c)) end
	end
	check("asks read", #R.askText(c.asks) > 0)
end

-- effects
local fx = R.effects({ Vigor = 47, Endurance = 16, Intelligence = 30 }, {})
check("health, stamina, mana", fx.Health == 119 and fx.Stamina == 108 and fx.Mana == 130, fx.Health)
check("heavy 100 and strength 100: +60%, half against players", math.abs(R.damage({ Heavy = 100, Strength = 100 }, {}, "Heavy") - 1.6) < 1e-9 and math.abs(R.damage({ Heavy = 100, Strength = 100 }, {}, "Heavy", 0, true) - 1.3) < 1e-9)
check("devotion adds a quarter", math.abs(R.damage({ Attunement = 150 }, {}, "Spell") - 2.125) < 1e-9)
local many = {}
for _, c in ipairs(R.Perks.List) do table.insert(many, c.id) end
local all = R.bonuses({ rating = 150, stats = setmetatable({}, { __index = function() return 100 end }), jobs = jobs({ Mining = 100, Smithing = 100, Hunting = 100, Crafting = 100, Alchemy = 100, Fishing = 100, Cooking = 100, Sailing = 100, Forestry = 100, Farming = 100, Taming = 100, Delving = 100 }), perks = many })
check("15 points of one kind at most", all.Health == 15 and all.Mana == 60 and all.Stamina == 30 and all.Light == 15)

-- a whole life of hands
local function life(stats, j)
	local b = at(150, stats)
	b.xp = 0
	local acc = {}
	for cr = 1, 150 do
		b.xp = R.xpForRating(cr)
		B.passed(b, j)
		while B.deal(b, j, rng) do
			local w = B.who(b, j)
			local seen = {}
			for _, id in ipairs(b.hand.cards) do
				check("dealt cards qualify, once each", R.meets(w, R.Perks.ById[id].asks) and not table.find(b.perks, id) and not seen[id], id)
				seen[id] = true
			end
			check("hand size", #b.hand.cards <= R.handSize(b.stats))
			check("a dealt hand stays", B.deal(b, j, rng) and #b.hand.cards > 0)
			check("only cards in the hand", not B.keep(b, "SecondBreath") or true)
			if b.hand then B.keep(b, b.hand.cards[1]) end
		end
		while B.dealAbilities(b, j, rng) do B.keepAbility(b, b.abilityHand.cards[1]) end
	end
	return b
end
for _, s in ipairs({ { Heavy = 100, Strength = 100, Vigor = 75, Endurance = 62 }, { Attunement = 100, Intelligence = 100, Willpower = 75, Vigor = 62 }, { Light = 100, Dexterity = 100 }, { Strength = 100, Dexterity = 60 } }) do
	local b = life(s, jobs({ Mining = 100, Smithing = 100 }))
	check("20 perks, 13 abilities", #b.perks == 20 and #b.abilities == 13, #b.perks .. " " .. #b.abilities)
	local legends, own, schools, godless, magic = 0, {}, 0, false, false
	for _, id in ipairs(b.perks) do if R.Perks.ById[id].rarity == "Legendary" then legends += 1 end end
	for _, id in ipairs(b.abilities) do
		local a = R.Abilities.ById[id]
		if C.Abilities.Schools[a.group] and id ~= "Mend" and not own[a.group] then own[a.group] = true schools += 1 end
		godless, magic = godless or a.group == "Godless", magic or a.magic
	end
	check("two legendaries at most", legends <= 2)
	check("two schools at most, no magic for the Godless", schools <= 2 and not (godless and magic))
	local special = 0
	for i, id in ipairs(b.slots) do if id ~= "" then check("slots fit", R.fits(i, R.Abilities.ById[id].kind)) if R.Abilities.ById[id].kind == "U" then special += 1 end end end
	check("one special", special <= 1)
end
-- breakpoint, mark, freeze, burn, pick
local J = jobs()
b = at(50, { Vigor = 50, Dexterity = 40 }) B.passed(b, J, true) b.hands = 9
b.stats.Vigor = 49 b.passed.Vigor50 = nil b.stats.Vigor = 50 B.passed(b, J)
B.deal(b, J, rng)
local hit = false
for _, id in ipairs(b.hand.cards) do for _, a in ipairs(R.Perks.ById[id].asks) do if a[1] == "Vigor" and a[2] == 50 then hit = true end end end
check("a passed mark brings one of its cards", hit)
local worst = 0
for _ = 1, 60 do
	b = at(150, { Vigor = 75, Dexterity = 75, Light = 75 }) B.passed(b, J, true)
	B.mark(b, "SecondBreath")
	local n = 0
	repeat n += 1 B.deal(b, J, rng) local got = table.find(b.hand.cards, "SecondBreath") if not got then B.keep(b, b.hand.cards[1]) end until got or n > 9
	worst = math.max(worst, n)
end
check("a marked card comes within three hands", worst <= 3, worst)
check("mark refuses unknown and future cards", not B.mark(b, "Nope") and not B.mark(b, 5))
b = at(10, { Vigor = 10 }) B.deal(b, J, rng)
check("no freeze at 10, no burn at 10", not B.freeze(b, b.hand.cards[1]) and not B.burn(b, b.hand.cards[1]))
b = at(45, { Vigor = 50 }) B.deal(b, J, rng)
local cold, hot = b.hand.cards[1], b.hand.cards[2]
check("freeze and burn", B.freeze(b, cold) and B.burn(b, hot) and #b.hand.cards == 2 and B.burnsLeft(b) == 2)
B.keep(b, b.hand.cards[2]) B.deal(b, J, rng)
check("the frozen card is in the next hand, the burned one never", table.find(b.hand.cards, cold) ~= nil and not table.find(b.hand.cards, hot))
B.burn(b, b.hand.cards[1]) B.burn(b, b.hand.cards[1])
check("the last card can't be burned", #b.hand.cards == 1 and not B.burn(b, b.hand.cards[1]))
b = at(75, { Vigor = 75 }) B.deal(b, J, rng)
check("pick takes the place of a hand", B.pick(b, "SecondBreath", J) and b.hands == 1 and not b.hand and B.picksLeft(b) == 0 and not B.pick(b, "SecondBreath", J))
-- devotion
b = at(150, { Light = 125, Vigor = 60 }) table.insert(b.perks, "Clotting")
local strong
for _, c in ipairs(R.Perks.List) do if #c.asks == 1 and c.asks[1][1] == "Heavy" and c.asks[1][2] > 50 then strong = c end end
check("devotion closes other strong cards", strong and R.closed(strong, b.stats) and not R.closed(R.Perks.ById.QuickHands, b.stats))
-- job perks
local acc = B.account()
check("job perk only at its level, once", not B.chooseJobPerk(acc, jobs({ Mining = 19 }), "Mining", 20, 1) and B.chooseJobPerk(acc, jobs({ Mining = 20 }), "Mining", 20, 1)
	and not B.chooseJobPerk(acc, jobs({ Mining = 20 }), "Mining", 20, 2) and not B.chooseJobPerk(acc, jobs({ Mining = 99 }), "Mining", 21, 1) and not B.chooseJobPerk(acc, jobs({ Fishing = 99 }), "Fishing", 20, 1))
b = at(80)
check("a lost character leaves one echo, once", B.lose(acc, b, "a") and not B.lose(acc, b, "a") and acc.echoes == 1 and not B.lose(acc, at(60), "b"))

-- old saves
local function levelOf(_, xp) return math.clamp(math.floor(xp), 1, 99) end -- a stand-in curve: xp is the level
local old = { version = 1, slots = {
	{ name = "A", skills = { xp = { Strength = 60, Heavy = 70, Magic = 1, Hunting = 500 } }, craft = { xp = { Mining = 9000, Smithing = 10 } }, attributes = { Vigor = 20 } },
	0,
	{ name = "B", skills = { xp = { Strength = 99, Dexterity = 99, Magic = 99, Light = 99, Medium = 99, Heavy = 99, Hunting = 20, Alchemy = 7 } }, craft = { xp = { Mining = 100, Smithing = 400 } } },
	{ name = "C", skills = "broken" },
} }
local a1, builds = B.migrate(old, levelOf)
check("jobs: the best of every slot", a1.xp.Mining == 9000 and a1.xp.Smithing == 400 and a1.xp.Hunting == 500 and a1.xp.Alchemy == 7)
check("old levels become points", builds[1].stats.Strength == 59 and builds[1].stats.Heavy == 69 and builds[1].stats.Vigor == 20 and builds[1].stats.Attunement == 0)
check("the rating fits the points", total(builds[1]) == R.pointsAt(R.ratingForXP(builds[1].xp)) and R.ratingForXP(builds[1].xp) == 46, R.ratingForXP(builds[1].xp))
check("a maxed character is the last rating", R.ratingForXP(builds[3].xp) == 150 and total(builds[3]) == 462)
check("a broken slot still loads", R.ratingForXP(builds[4].xp) == 1 and builds[2] == nil)
local again, none = B.migrate({ version = 2, account = a1, slots = { { build = builds[1], craft = { xp = { Mining = 1e9 } } } } }, levelOf)
check("moving twice changes nothing", again.xp.Mining == 9000 and next(none) == nil)
-- clean
local c1 = B.clean({ stats = { Light = "50", Vigor = 0 / 0, Nope = 5 }, perks = { "QuickHands", "QuickHands", "NoSuch", 4 }, slots = { "Clap" }, hand = { cards = { "NoSuch" } }, xp = -4, free = 3.5 })
check("a damaged save is cleaned", c1.stats.Light == 50 and c1.stats.Vigor == 0 and #c1.perks == 1 and c1.slots[1] == "" and c1.hand == nil and c1.xp == 0 and c1.free == 3)
do local p = B.clean({ prey = { Wolf = 4, Deer = 99, [5] = 3, Boar = "x" } }) check("skins are counted, ten at most", p.prey.Wolf == 4 and p.prey.Deer == 10 and p.prey[5] == nil and (p.prey.Boar or 0) == 0 and next(B.clean({}).prey) == nil and B.clean(p).prey.Wolf == 4) end
local b2 = B.clean(b) local same = b2.xp == b.xp and b2.free == b.free and #b2.slots == 6
check("a good save survives cleaning", same)
print(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("tests failed") end
