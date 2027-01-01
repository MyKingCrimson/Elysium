-- the job Sailing: SailingJob with the game's own ships, wrecks and dive rules (as the installer patches them) around a stand-in sea
local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL", name, detail) end end
local function near(a, b, e) return a and math.abs(a - b) <= (e or 0.001) end
local clock = 1000
os = { clock = function() return clock end, time = function() return 20000 * 86400 end }
local V = {} V.__index = V V.__mul = function(a, b) if type(a) == 'number' then a, b = b, a end return Vector3.new(a.X * b, a.Y * b, a.Z * b) end V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end }
Vector3.zero, Vector3.one = Vector3.new(), Vector3.new(1, 1, 1)
local CF = {} CF.__index = function() return function() return setmetatable({}, CF) end end CF.__mul = function(a) return a end -- the numbers under test need no frames
CFrame = setmetatable({}, CF)
Color3 = { fromHex = function(h) return { h } end, new = function(...) return { ... } end, fromRGB = function(...) return { ... } end }
Vector2 = { new = function(...) return { ... } end }
typeof, Enum = type, setmetatable({}, { __index = function(t) return t end })
-- people, cards, perks, levels
local people, LEVEL, got = {}, 100, {}
local function person(id)
	local p = { UserId = id, Parent = true, at = {}, perks = {}, cards = {}, used = {} }
	function p:GetAttribute(k) return self.at[k] end
	function p:SetAttribute(k, v) self.at[k] = v end
	people[id] = p
	return p
end
MODS.ProgressionService = function()
	return { jobPerk = function(p, n) return p.perks[n] == true end, awake = function(p, id) return p.cards[id] == true end,
		daily = function(p, n, spend) if not p.perks[n] or p.used[n] then return false end if spend then p.used[n] = true end return true end }
end
MODS.SkillService = function() return { level = function() return LEVEL end, addXP = function(p, job, n) check("the job is Sailing", job == "Sailing") got[p] = (got[p] or 0) + n end } end
local function signal() local s = { list = {} } function s:Connect(fn) table.insert(self.list, fn) end function s:fire(...) for _, fn in ipairs(self.list) do fn(...) end end return s end
local ships, crews, sent, REGION = {}, {}, nil, "orchard"
MODS.ShipService = function() return { Sunk = signal(), get = function(id) return ships[id] end, world = function() return { ships = ships } end, riderAt = function(p) return p.on end, send = function(...) sent = { ... } end } end
MODS.MusterService = function() return { of = function(id) return crews[id] end } end
MODS.LeviathanService = function() return { Slain = signal() } end
MODS.DiveService = function() return { spent = {} } end
MODS.InnerWater = function() return { region = function() return REGION end } end
local folder = { FindFirstChild = function(_, n) return MODS[n] and { __mod = n } or nil end, WaitForChild = function(_, n) return { __mod = n } end }
local services = {
	Players = { GetPlayerByUserId = function(_, id) return people[id] end },
	ReplicatedStorage = { WaitForChild = function() return folder end, FindFirstChild = function() return folder end },
	ServerScriptService = folder,
}
game = { GetService = function(_, n) return services[n] end }

local C = require({ __mod = "ProgressionConfig" })
local N = C.Jobs.Sailing
local J = require({ __mod = "SailingJob" })
local Sites, Items, Rules, Ship = require({ __mod = "DiveSites" }), require({ __mod = "DiveItems" }), require({ __mod = "DiveRules" }), require({ __mod = "ShipConfig" })
local sites, skills = Sites.Sites, require({ __mod = "SkillConfig" }).Skills or require({ __mod = "SkillConfig" })
local Deck = require({ __mod = "PerkDeck" })
local function effect(id) for _, c in ipairs(Deck.List) do if c.id == id then return c.effect or c.text end end return "" end
local function says(id, ...) local t = effect(id) for _, n in ipairs({ ... }) do check(id .. " says " .. n, t:find(tostring(n), 1, true) ~= nil, t) end end
local perkText = {}
for _, j in ipairs(require({ __mod = "JobPerks" }).List) do for _, p in ipairs(j.perks) do perkText[p[2][1]], perkText[p[3][1]] = p[2][2], p[3][2] end end
local function perkSays(name, n) check(name .. " says " .. n, perkText[name]:find(n, 1, true) ~= nil, perkText[name]) end
local hullOf = {} for id, h in pairs(Ship.Hulls) do hullOf[h.tier] = hullOf[h.tier] or id end

local function ship(id, hull, owner, hands)
	local s = { id = id, hull = hull, owner = owner, state = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }, damage = {} }
	ships[id] = s
	local roll = {}
	if owner then roll[owner.UserId] = { served = 1e6 } end
	for p, served in pairs(hands or {}) do roll[p.UserId] = { served = served } end
	crews[id] = { captain = owner and owner.UserId, roll = roll, at = {} }
	return s
end
local function paid(p) local n = got[p] or 0 got[p] = nil return n end

-- the skill exists
local listed = false for _, id in ipairs(skills.Order or {}) do listed = listed or id == "Sailing" end
check("SkillService will take it", listed and skills.Names.Sailing == "Sailing")

-- voyages
local cap, mate, late = person(1), person(2), person(3)
local big = hullOf[5]
local function voyage(hull, to, dist, deep)
	local s = ship(1, hull, cap, { [mate] = 300, [late] = 5 })
	J.launched(s, "a")
	for i = 1, 600 do s.state.x = dist * i / 600 clock += 1 J.beat(s, { deep = deep or 0, night = false }) end
	J.moored(s, to)
	return s
end
local s = voyage(big, "b", 6000)
check("the captain's voyage", near(paid(cap), 6000 * N.Voyage[5], 1), got[cap])
check("half the time aboard, half of it", near(paid(mate), 3000 * N.Voyage[5], 1))
check("who came aboard for the harbour gets nothing", paid(late) == 0)
J.moored(s, "b") check("paid once", paid(cap) == 0)
voyage(big, "b", 6000, 1) check("deep water pays more", near(paid(cap), 6000 * N.Voyage[5] * 1.5, 20))
voyage(big, "b", 900) check("a hop round the pier is no voyage", paid(cap) == 0) 
LEVEL = 1 voyage(big, "b", 6000) check("a beginner on a great ship learns as a beginner", near(paid(cap), 6000 * N.Voyage[1], 1)) LEVEL = 100
s = ship(1, big, cap) J.launched(s, "a") for i = 1, 600 do clock += 1 J.beat(s, { deep = 1, night = true }) end J.moored(s, "b") check("nothing at anchor", paid(cap) == 0)
s = ship(1, big, cap) J.launched(s, "a") for i = 1, 600 do s.state.x = i <= 300 and i * 10 or (600 - i) * 10 J.beat(s, { deep = 0 }) end J.moored(s, "a") check("home to the same pier: the furthest point", near(paid(cap), 3000 * N.Voyage[5], 1))
J.page(cap) check("a new page", paid(cap) == N.Page) J.moored(ship(9, big, cap), "a") check("a ship that was never launched", paid(cap) == 0)

-- prizes
J.start() J.start()
local SS, LS = require({ __mod = "ShipService" }), require({ __mod = "LeviathanService" })
check("listens once", #SS.Sunk.list == 1 and #LS.Slain.list == 1)
paid(mate) paid(late) crews[1].roll[2], crews[1].roll[3] = { served = 300 }, { served = 5 }
SS.Sunk:fire(7, big, 0, 0, 1) local a, b = paid(cap), paid(mate) check("the same for each, none for who just came", a == N.Sunk[5] and a == b and paid(late) == 0, a)
SS.Sunk:fire(7, big, 0, 0, 1) check("the second of a class pays less", near(paid(cap), N.Sunk[5] * 0.75, 1)) SS.Sunk:fire(7, hullOf[1], 0, 0, 1) check("another class in full", paid(cap) == N.Sunk[1])
for _ = 1, 20 do SS.Sunk:fire(7, big, 0, 0, 1) end paid(cap) SS.Sunk:fire(7, big, 0, 0, 1) check("never under the least", near(paid(cap), N.Sunk[5] * N.Least, 1)) clock += N.Rest + 1 SS.Sunk:fire(7, big, 0, 0, 1) check("whole after a rest", paid(cap) == N.Sunk[5]) paid(mate)
SS.Sunk:fire(7, big, 0, 0, nil) check("sunk by nobody", paid(cap) == 0) cap.on = 1 LS.Slain:fire({ captain = cap, kind = "Lotan" }) check("a leviathan", paid(cap) == N.Beast[5] and paid(mate) == N.Beast[5]) cap.on = nil LS.Slain:fire({ captain = cap, kind = "Labbu" }) check("without a ship", paid(cap) == N.Beast[5])

-- ships: perks and cards
perkSays("Trim Sails", "10%") perkSays("Good Pay", "20%") perkSays("Slow Breath", "15%") perkSays("Sharp Glass", "25%") perkSays("Pearl Hand", "1 in 8") perkSays("Wreck Rights", "Once a day")
check("nothing chosen, nothing changed", J.stats(cap, {}, 1).turn == nil and J.wages(cap, 55) == 55 and J.still(cap) == nil and J.depth(cap) == 1 and J.guarded(cap) == 1)
cap.perks = { ["Trim Sails"] = true, ["Good Pay"] = true } check("turns 10% faster", near(J.stats(cap, { turn = 1.2 }, 1).turn, 1.32)) check("20% less", J.wages(cap, 55) == 44 and J.wages(cap, 0) == 0)
says("SingThemOn", 40, "post") mate.cards.SingThemOn = true check("not at a post", J.stats(cap, {}, 1).dread == nil) crews[1].at.helm = 2 check("40% slower", near(J.stats(cap, { dread = 1.5 }, 1).dread, 0.9))
says("FirstAboard", 10, 6) late.cards.FirstAboard = true ship(2, big, person(4)) J.boarded(late, 2, 1) check("10% less", near(J.guarded(late), 0.9)) clock += 6.1 check("6 seconds", J.guarded(late) == 1) J.boarded(late, 2) check("not by hopping off and on", J.guarded(late) == 1) clock += 20
crews[2].roll[3] = { served = 1 } J.boarded(late, 2) check("not your own crew's ship", J.guarded(late) == 1) ship(3, big, late) J.boarded(late, 3) check("nor your own", J.guarded(late) == 1) ships[4] = { id = 4, hull = big } J.boarded(late, 4) J.boarded(late, nil) J.boarded(late, 99) check("nor nobody's", J.guarded(late) == 1)
says("SafetyLine", 60, 2) check("every 2 minutes", C.Perks.Keyed.SafetyLine.wait == 120)
local function swim(p, x, z) local at = { SeaSwim = true } p.Character = { at = at, GetAttribute = function(_, k) return at[k] end, FindFirstChild = function() return { Position = Vector3.new(x, 0, z) } end } end
ships, crews = {}, {} ship(1, big, cap) local half = Ship.Hulls[big].beam / 2
swim(mate, half + 30, 0) check("not your ship", not J.rope(mate) and sent == nil) swim(cap, half + 30, 5) check("back on deck", J.rope(cap) and sent[2] == "board" and sent[3] == 1 and sent[4] > 0 and sent[4] < half) sent = nil
swim(cap, half + 61, 0) check("61 studs", not J.rope(cap)) cap.Character.at.SeaSwim = nil swim(cap, -half - 20, 0) check("the side you are on", J.rope(cap) and sent[4] < 0) cap.Character.at.SeaSwim = nil check("only overboard", not J.rope(cap)) swim(cap, half + 5, 0) ships[1].damage.sinkingAt = 1 check("not a sinking one", not J.rope(cap))

-- diving
local d = person(5)
d.perks["Slow Breath"] = true
local function env(depth, effort, press) return { under = true, wet = true, depth = depth, effort = effort, region = "orchard", night = false, byShip = false, kit = { press = 0, cold = 1, pry = 1 }, breath = 1, cold = 1, press = press or 1, extra = 0 } end
local function last(still, effort) local st, t = Rules.new(0), 0 st.still = still while st.breath > 0 and t < 1000 do Rules.step(st, env(5, effort), 0.05) t += 0.05 end return t end
check("15% longer while still", near(last(J.still(d), 0) / last(nil, 0), 1.15, 0.005)) check("not while swimming", last(J.still(d), 1) == last(nil, 1))
says("UsedToTheDeep", 30) d.cards.UsedToTheDeep = true check("30% deeper", near(Rules.limit({ press = 0 }, J.depth(d)) / Rules.limit({ press = 0 }, 1), 1.3))
says("SwimInIron") check("plate pulls, the card takes it away", Rules.drift(20, 0.3, 200, 0) < Rules.drift(20, 0.3, 0, 0)) local out = false for _, id in ipairs(C.Perks.OnClient) do out = out or id == "SwimInIron" end check("the diver's own screen knows it", out)
check("no bag", not J.bag(d, Sites.Kinds.bell, 0)) d.perks["Lift Bag"] = true check("heavy goes up", J.bag(d, Sites.Kinds.bell, 0) and J.bag(d, Sites.Kinds.iron, 0)) check("a pearl stays with you", not J.bag(d, Sites.Kinds.clam, 0)) check("a full pack sends it up", J.bag(d, Sites.Kinds.red, 0.95) and not J.bag(d, Sites.Kinds.red, 0.5)) check("never what the sea would keep", not J.bag(d, Sites.Kinds.clam, 0.95) and not J.bag(d, Sites.Kinds.chest, 0.95) and not J.bag(d, Sites.Kinds.name, 0.95))
d.perks["Pearl Hand"] = true J.roll = function() return 0.1 end check("a pearl", J.pearls(d, "clam")[1][1] == "SeaPearl" and J.pearls(d, "dark_clam")[1][1] == "BlackPearl" and J.pearls(d, "bell") == nil) J.roll = function() return 0.125 end check("1 in 8", J.pearls(d, "clam") == nil) check("the black pearl exists", Items.Items.BlackPearl)
for i, depth in ipairs({ 10, 40, 100, 200 }) do J.found(d, { floor = -depth }) check("a find at " .. depth, paid(d) == N.Finds[i]) end LEVEL = 1 J.found(d, { floor = -200 }) check("a beginner's find", paid(d) == N.Finds[1]) LEVEL = 100

-- marks
local function first(region) for _, x in ipairs(sites) do if x.region == region then return x end end end
J.atSea(d, 0, 0) check("no mark without the perk", d.at.RichWreck == nil)
d.perks["Wreck Rights"] = true REGION = "nowhere" clock += 10 J.atSea(d, 0, 0) check("a sea without wrecks keeps the day", d.at.RichWreck == nil and not d.used["Wreck Rights"])
local region = nil for _, x in ipairs(sites) do for _, f in ipairs(x.finds) do if N.Wrecks[f.kind] then region = region or x.region end end end
REGION = region clock += 10 J.atSea(d, 0, 0) local at, name = d.at.RichWreck, d.at.RichWreckName check("the richest wreck, with its name", at and type(name) == "string", name) check("once a day", d.used["Wreck Rights"])
local spent = require({ __mod = "DiveService" }).spent for _, x in ipairs(sites) do if x.name == name then check("in these waters", x.region == region) for i in ipairs(x.finds) do spent[x.id .. ":" .. i] = 2 end end end
d.used, d.at = {}, {} clock += 10 J.atSea(d, 0, 0) check("an empty one is not the richest", d.at.RichWreckName ~= name, d.at.RichWreckName)
says("WhereItSank", 300) d.cards.WhereItSank = true local w = nil for _, x in ipairs(sites) do for _, f in ipairs(x.finds) do if N.Wrecks[f.kind] then w = w or x end end end
d.at = {} clock += 10 J.atSea(d, w.x + 10, w.z) check("not while swimming", d.at.NearWreck == nil) J.atSea(d, w.x + 10, w.z, true) check("near the ship", d.at.NearWreck and d.at.NearWreckName) J.atSea(d, w.x + 1e5, w.z, true) check("gone when it is far", d.at.NearWreck == nil and d.at.NearWreckName == nil)

-- hours: a captain under way 55% of the time on a middling ship of the best tier the level teaches, half of it in deep water
local R = require({ __mod = "ProgressionRules" })
local speed = {} for _, h in pairs(Ship.Hulls) do speed[h.tier] = speed[h.tier] or {} table.insert(speed[h.tier], h.speed) end
for t, l in pairs(speed) do table.sort(l) speed[t] = l[math.ceil(#l / 2)] end
local target = { { 10, 8e3 }, { 30, 20e3 }, { 50, 50e3 }, { 70, 120e3 }, { 85, 190e3 }, { 95, 220e3 } }
for _, t in ipairs(target) do
	local k = 1 for i, from in ipairs(N.Ships) do if t[1] >= from then k = i end end
	local hour = speed[k] * 0.8 * 3600 * 0.55 * N.Voyage[k] * 1.25
	local depth = 1 for i, from in ipairs(N.Depths) do if t[1] >= from then depth = i end end
	print(("level %d: %d XP an hour sailing, goal %d; or %d finds an hour"):format(t[1], hour, t[2], t[2] / N.Finds[depth]))
	check("hours at level " .. t[1], hour > t[2] * 0.5 and hour < t[2] * 1.4, hour)
end
for _, n in ipairs({ "Trim Sails", "Good Pay", "Slow Breath", "Sharp Glass", "Lift Bag", "Pearl Hand", "Wreck Rights" }) do check(n .. " is marked Working", C.Jobs.Working[n]) end
print(pass .. " passed, " .. fail .. " failed")
if fail > 0 then error("failed") end
