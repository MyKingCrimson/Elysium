-- job perks: JobPerkService with the game's own recipes, and the patched CraftFramework, BulkService and MiningService lines around it
local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL", name, detail) end end
-- time and tasks on a clock of our own
local clock, day, queue = 0, 20000, {}
os = { clock = function() return clock end, time = function() return day * 86400 + 5 end }
local function step(co, ...)
	local ok, wait = coroutine.resume(co, ...)
	if not ok then error(wait) end
	if coroutine.status(co) ~= "dead" then table.insert(queue, { at = clock + (wait or 0), co = co }) end
end
task = { spawn = function(fn, ...) step(coroutine.create(fn), ...) end, wait = function(t) coroutine.yield(t or 0.03) end,
	delay = function(t, fn) table.insert(queue, { at = clock + t, co = coroutine.create(fn) }) end }
local function run(seconds)
	local till = clock + seconds
	while true do
		local first
		for i, q in ipairs(queue) do if q.at <= till and (not first or q.at < queue[first].at) then first = i end end
		if not first then break end
		local q = table.remove(queue, first)
		clock = math.max(clock, q.at)
		step(q.co)
	end
	clock = till
end
local function signal() return { Connect = function() end } end
game = { GetService = function(_, n)
	if n == "Players" then return { PlayerRemoving = signal(), PlayerAdded = signal(), GetPlayers = function() return {} end } end
	return { WaitForChild = function(_, c)
		if c == "Progression" or c == "Craft" then return { WaitForChild = function(_, m) return { __mod = m } end } end
		if c == "Diving" then return nil end
		return { __mod = c }
	end, FindFirstChild = function() return nil end }
end, BindToClose = function() end }
typeof = type
warn = print

local C, B, R = require({ __mod = "ProgressionConfig" }), require({ __mod = "ProgressionBuild" }), require({ __mod = "ProgressionRules" })
local account = B.account()
local LEVEL = 100
MODS.ProgressionService = function()
	return { jobPerk = function(_, name) return B.hasJobPerk(account, name) end,
		daily = function(_, name, spend) return B.daily(account, name, os.time(), spend) end }
end
local J = require({ __mod = "JobPerkService" })
local player = { Attr = {}, Parent = true, Name = "Tester" }
function player:GetAttribute(k) return self.Attr[k] end
function player:SetAttribute(k, v) self.Attr[k] = v end
local where = {}
for _, j in ipairs(R.Jobs.List) do for _, p in ipairs(j.perks) do for i = 1, 2 do
	check("a perk name stands once: " .. p[1 + i][1], where[p[1 + i][1]] == nil)
	where[p[1 + i][1]] = { j.id, p[1], i }
end end end
local function only(...) -- the account holds just these
	account.perks, account.daily = {}, {}
	for _, name in ipairs({ ... }) do
		local w = where[name]
		check("chosen: " .. name, B.chooseJobPerk(account, { [w[1]] = LEVEL }, w[1], w[2], w[3]))
	end
end
local count = 0
for name in pairs(C.Jobs.Working) do
	count += 1
	check("works, so it exists in a live job: " .. name, where[name] and C.Jobs.Live[where[name][1]])
end
print(count .. " job perks work")

-- choosing
only("Good Basket")
check("the other of the pair is not held", not B.hasJobPerk(account, "Sharp Eye") and B.hasJobPerk(account, "Good Basket"))
check("no second choice at the same level", not B.chooseJobPerk(account, { Mining = 100 }, "Mining", 20, 1))
check("an unknown name is nobody's", not B.hasJobPerk(account, "Nonsense"))
only("First Light")
check("once a day: free, used, free tomorrow", B.daily(account, "First Light", os.time(), true) and not B.daily(account, "First Light", os.time()) and B.daily(account, "First Light", os.time() + 86400))
local saved = B.cleanAccount({ xp = {}, perks = account.perks, daily = { ["First Light"] = 20000, Junk = 5, Regrowth = "x" }, echoes = 0 })
check("the day is saved, junk is not", saved.daily["First Light"] == 20000 and saved.daily.Junk == nil and saved.daily.Regrowth == nil)

-- carrying
only()
local w = J.weights(player)
check("nothing chosen: full weight", w("Ore_Iron", {}) == 1 and w("DeerHide", { icon = "hide" }) == 1 and J.weights(nil)("Ore_Iron", {}) == 1)
only("Good Basket", "Light Bundle")
w = J.weights(player)
check("ore 15% lighter, hides and meat 25%, bars and bones not", w("Ore_Iron", {}) == 0.85 and w("DeerHide", { icon = "hide" }) == 0.75 and w("RawBoar", { icon = "meat" }) == 0.75 and w("Bar_Iron", {}) == 1 and w("Bone", { icon = "bone" }) == 1)

-- mining
local CC = require({ __mod = "CraftConfig" })
local A = CC.Mining.Active
check("no perk, no extra ore", #J.vein(player, 4, A, 3) == 0)
only("First Light")
local l = J.vein(player, 4, A)
check("First Light fills the vein up to the most it can hold", #l == 1 and 4 + l[1][2] == A.Yield[2] + A.BonusRolls, l[1] and l[1][2])
check("the second vein of the day is a plain one", #J.vein(player, 4, A) == 0)
day += 1
check("tomorrow again, never less than one", J.vein(player, 99, A)[1][2] == 1)
only("Double Strike")
check("one ore for each critical hit, none without crits", J.vein(player, 4, A, 3)[1][2] == 3 and #J.vein(player, 4, A) == 0 and #J.vein(player, 4, A, 0) == 0)
local mt = { __sub = function(a, b) return { Magnitude = math.abs(a.x - b.x) } end }
local folder = { list = {} }
function folder:GetChildren() return self.list end
local function vein(ore, x)
	local v = { ore = ore, Parent = folder, pos = setmetatable({ x = x }, mt) }
	function v:GetAttribute(k) return k == "Ore" and self.ore or nil end
	function v:GetPivot() return { Position = self.pos } end
	table.insert(folder.list, v)
	return v
end
local here, near, gold, far = vein("Iron", 0), vein("Iron", 20), vein("Gold", 5), vein("Iron", 60)
J.veinGone(player, here, function() return false end)
check("without the perk nothing is shown", player.Attr.NextVein == nil)
only("Follow the Vein")
J.veinGone(player, here, function() return false end)
check("the nearest of the same ore", player.Attr.NextVein == near.pos and player.Attr.NextVeinOre == "Iron")
J.veinGone(player, here, function(v) return v == near end)
check("a worked-out one is passed over", player.Attr.NextVein == far.pos)
J.veinGone(player, gold, function() return false end)
check("none left: the mark goes", player.Attr.NextVein == nil)
do -- Strike the Seam and Stone Sense
	local V = {}
	V.__index = function(v, k) return k == "Magnitude" and math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) or V[k] end
	local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
	V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
	V.__mul = function(a, b) return type(b) == "number" and vec(a.X * b, a.Y * b, a.Z * b) or vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
	function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
	Vector3 = { new = vec }
	local rock, gone, awake, taken = {}, {}, { StrikeTheSeam = true }, {}
	for i, z in ipairs({ 5, 8, 20, 30, 35, 38, 39, 60, -4 }) do rock[i] = { Parent = true, PrimaryPart = { Size = vec(3, 0, 0) }, GetAttribute = function() return i end, GetPivot = function() return { Position = vec(0, 0, z) } end } end
	check("no mines yet: nothing", not J.seam(player, vec(0, 0, 0), vec(0, 0, 1)) and #J.nearVeins(player, vec(0, 0, 0), 40) == 0)
	J.veins, J.depleted, J.strike = function() return rock end, function(_, i) return gone[i] == true end, function(_, v) table.insert(taken, v) return true end
	local P = require({ __mod = "ProgressionService" }) local was = P.awake P.awake = function(_, id) return awake[id] == true end
	check("Strike the Seam takes the one in front", J.seam(player, vec(0, 0, 0), vec(0, 0, 1)) and taken[1] == rock[1]) gone[1] = true check("a worked-out one is passed over", J.seam(player, vec(0, 0, 0), vec(0, 0, 1)) and taken[2] == rock[2]) gone[2] = true check("too far", not J.seam(player, vec(0, 0, 0), vec(0, 0, 1)))
	awake.StrikeTheSeam = nil check("only with the card", not J.seam(player, vec(0, 0, 0), vec(0, 0, -1))) P.awake = was
	gone = {} local seen = J.nearVeins(player, vec(0, 0, 0), 40) check("Stone Sense: the nearest six", #seen == 6 and seen[1] == rock[9] and seen[6] == rock[5])
	check("half of the ore", J.half({ 6, 10 }) == 4 and J.half({ 1, 1 }) == 1)
end

-- the forge, through the patched CraftFramework
local D, Recipes = require({ __mod = "CraftData" }), require({ __mod = "Recipes" })
local pack, craft, toasts = {}, { xp = {}, book = { best = {} } }, {}
local char = { craft = craft }
local S = { D = D, C = CC }
function S.onPlayHook() end
function S.data() return craft, char end
function S.level() return LEVEL end
function S.count(_, id) return pack[id] or 0 end
function S.removeAll(_, need)
	for id, n in pairs(need) do if (pack[id] or 0) < n then return false end end
	for id, n in pairs(need) do pack[id] -= n end
	return true
end
local ops = 0
function S.newOpId() ops += 1 return "op" .. ops end
function S.notify(_, t) table.insert(toasts, t) end
function S.fire() end
function S.addXP() end
function S.save() end
local made = {}
local RS = { knows = function() return true end, discover = function() end }
function RS.giveOrBox(_, _, _, id, n) pack[id] = (pack[id] or 0) + n made[id] = (made[id] or 0) + n return 0 end
function RS.refundJournal(p, _, field)
	local j = craft[field]
	craft[field] = nil
	if j then for id, n in pairs(j.inputs) do pack[id] = (pack[id] or 0) + n end end
end
local SMITH = { setAction = function() end, animatePlan = function() end }
local station = "Anvil"
function SMITH.atStation() return station end
function SMITH.scoreInputs(_, plan, inputs) return D.forgeScore(plan, { presses = {}, hits = inputs.hits or {}, release = nil }) end
local F = require({ __mod = "CraftFramework" })
F.init(S, RS, SMITH)
local sword
for _, rec in ipairs(Recipes.forSkill("Smithing")) do if rec.graded and rec.minigame == "forge" and rec.hits >= 3 then sword = rec break end end
station = sword.stations[1]
local function forge(rec, hits)
	pack = table.clone(Recipes.inputs(rec))
	local ok, info = F.begin(player, nil, rec.id)
	assert(ok, info)
	run(info.length + 0.1)
	local done, out = F.finish(player, { hits = hits or {} })
	assert(done, out)
	return out
end
only()
local cold = forge(sword).score
only("Warm Hammer")
local warm = forge(sword).score
check("Warm Hammer: the first beat counts though nothing was struck", warm > cold and cold == 0, cold .. " to " .. warm)
local plan = D.forgePlan(7, 4, false)
local all = {}
for i, b in ipairs(plan.beats) do all[i] = { b.t, b.x } end
check("a perfect run is the same with it", D.hammerScore(plan, J.beats(player, plan, { hits = all }).hits) == 1)
check("only one beat is given", math.abs(D.hammerScore(plan, J.beats(player, plan, {}).hits) - 0.25) < 1e-9 and #J.beats(player, plan, { hits = "x" }).hits == 1)
check("a smelt has no beat to give", J.beats(player, D.forgePlan(7, 0, false), all) == all)

local O = CC.Smithing.Grades.Order
only()
local book = {}
check("without Steady Grade a bad day is a bad day", J.grade(player, book, sword, "Masterwork", O) == "Masterwork" and J.grade(player, book, sword, "Poor", O) == "Poor")
check("the best is remembered for everyone", book.grades[sword.id] == 5)
only("Steady Grade")
check("Steady Grade: one below the best at worst", J.grade(player, book, sword, "Poor", O) == "Superior" and J.grade(player, book, sword, "Mythic", O) == "Mythic")
check("it does not climb by itself", J.grade(player, { grades = { [sword.id] = 3 } }, sword, "Poor", O) == "Common")
check("clothing and first pieces are untouched", J.grade(player, book, { id = "x", skill = "Crafting" }, "Poor", O) == "Poor" and J.grade(player, {}, sword, "Poor", O) == "Poor" and J.grade(player, book, sword, nil, O) == nil)
craft.book.grades = { [sword.id] = 4 }
check("and in the forge itself", table.find(O, forge(sword).grade) >= 3)

-- bulk, through the patched BulkService
local Q = require({ __mod = "BulkService" })
Q.init(S, RS, F)
local steel, bandage = Recipes.get("Smithing:Bar_Steel"), Recipes.get("Crafting:Bandage")
local function got(id) -- of any grade
	local n = 0
	for k, v in pairs(made) do if k == id or string.sub(k, 1, #id + 1) == id .. "@" then n += v end end
	return n
end
local function bulk(rec, n, times)
	station = rec.stations[1]
	pack = {}
	for id, k in pairs(Recipes.inputs(rec)) do pack[id] = k * n end
	made = {}
	local ok, why = Q.start(player, nil, rec.id, nil, n)
	assert(ok, why)
	local from = clock
	while Q.state(player).state == "running" do Q.touch(player) run(0.25) if clock - from > 5000 then break end end
	local took = clock - from
	Q.clear(player)
	return took, got(rec.outputItem)
end
only()
local t0, bars = bulk(steel, 10)
check("ten bars, no coal back", bars == 10 and made.Ore_Coal == nil, bars)
only("Full Furnace")
local t1 = bulk(steel, 10)
check("Full Furnace: 10 bars in the time of 7", math.abs(t1 / t0 - 0.7) < 0.05, t1 / t0)
only("Coal Saver")
local rolls = 0
J.roll = function() rolls += 1 return rolls % 4 == 0 and 0.1 or 0.9 end
local _, again = bulk(steel, 10)
check("Coal Saver: a quarter of 20 coal comes back", again == 10 and made.Ore_Coal == 5, made.Ore_Coal)
check("only smelting", J.coal(player, sword, { Ore_Coal = 8 }) == 0)
only()
local b0 = bulk(bandage, 20)
only("Many Hands")
local b1, wraps = bulk(bandage, 20)
check("Many Hands: five in the time of one", math.abs(b1 / b0 - 0.2) < 0.1 and wraps == 20 * bandage.outputQty, b1 / b0)

-- Never Empty
only()
station, pack = bandage.stations[1], {}
check("no materials, no bandage", not Q.start(player, nil, bandage.id, nil, 1))
only("Never Empty")
made = {}
check("Never Empty: with empty hands, once", (Q.start(player, nil, bandage.id, nil, 5)) and Q.state(player).total == 1)
run(60)
Q.clear(player)
check("one batch, nothing left over", got("Bandage") == bandage.outputQty and pack.Comp_ClothWrap == 0)
check("the second time it asks for cloth", not Q.start(player, nil, bandage.id, nil, 1))
day += 1
pack = table.clone(Recipes.inputs(bandage))
check("with materials in the pack the day is kept", (Q.start(player, nil, bandage.id, nil, 1)) and B.daily(account, "Never Empty", os.time()))
run(60)
Q.clear(player)
station, pack = sword.stations[1], {}
check("never a sword", not F.begin(player, nil, sword.id) and B.daily(account, "Never Empty", os.time()))

-- hunting
J.roll = function() return 0.1 end
only()
check("a plain skin", next(J.skin(player, {})) == nil)
only("Nothing Wasted")
check("sinew or bone with every animal", J.skin(player, { Sinew = 1 }).Sinew == 2)
J.roll = function() return 0.9 end
check("the other half is bone", J.skin(player, {}).Bone == 1)

-- alchemy
only()
check("flowers grow back in their time", J.regrow(player, "a", 100) == 100)
only("Regrowth")
check("30% sooner", J.regrow(player, "a", 100) == 70)
only("Gentle Fingers")
J.roll = function() return 0.1 end
check("Gentle Fingers: it stands again at once, but only once", J.regrow(player, "a", 100) == C.Jobs.Perks.PickAgain and J.regrow(player, "a", 100) == 100)
J.roll = function() return 0.5 end
check("four in five are plain", J.regrow(player, "b", 100) == 100)
local flowers = require({ __mod = "AlchemyFlowers" })
flowers = flowers.Flowers or flowers
only("Garden of One")
local id = J.bloom(player, flowers, LEVEL)
check("Garden of One: a rare bloom nobody hunts them for", id and flowers[id].rare and not flowers[id].inquisition, id)
check("once a day", J.bloom(player, flowers, LEVEL) == nil)
day += 1
check("too low for every bloom: the day is kept", J.bloom(player, flowers, 1) == nil and B.daily(account, "Garden of One", os.time()))

print(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end
