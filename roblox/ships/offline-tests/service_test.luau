-- Purpose: the real ShipService and CompanyService on stand-ins (no Studio): buying, putting to sea, a voyage, paying, repairs, sinking, saving. Run: python3 offline-tests/run_service.py
local storage, server, sss = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name, note or "") if not ok then fails += 1 end end

local bag, purse = {}, 10000
local function hook(name, fn) local b = Instance.new("BindableFunction", server) b.Name = name rawset(b, "Invoke", function(_, ...) return fn(...) end) end
hook("CountItem", function(_, id) return bag[id] or 0 end)
hook("TakeItem", function(_, id, n) assert((bag[id] or 0) >= n, "took what is not there: " .. id) bag[id] -= n return n end)
hook("GiveItem", function(_, id, n) bag[id] = (bag[id] or 0) + n return 0 end)
MODS.CraftService = function() return { gold = function() return purse end, spendGold = function(_, n) if purse < n then return false end purse -= n return true end } end
local ShipService, CompanyService, Data = require(sss.ShipService), require(sss.CompanyService), require(storage.Ships.CompanyData)

local player = game:GetService("Players").LocalPlayer
player.UserId, player.Name = 7, "Ann"
rawset(game:GetService("Players"), "GetPlayers", function() return { player } end)
rawset(game:GetService("Players"), "GetPlayerByUserId", function(_, id) return id == 7 and player or nil end)
local char = Instance.new("Model", workspace)
local root = Instance.new("Part", char) root.Name = "HumanoidRootPart"
player.Character = char
rawset(player.Character, "PivotTo", function(_, cf) root.CFrame = cf end)
player.Parent = game:GetService("Players")
local heard = {}
local realNew = Instance.new
Instance.new = function(class, parent)
	local i = realNew(class, parent)
	if class:match("RemoteEvent$") then
		rawset(i, "FireClient", function(_, _, name, ...) heard[name] = (heard[name] or 0) + 1 if name == "Say" then heard.last = ... end end)
		rawset(i, "FireAllClients", function(_, name) heard[name] = (heard[name] or 0) + 1 end)
	end
	return i
end
local sheet = { name = "Ann" } -- the character's save table
CompanyService.init({ current = function() return sheet end, notify = function() end })
ShipService.start() CompanyService.start()
local function ask(what, args) CLOCK += 1 return storage.CompanyRemotes.Ask.OnServerInvoke(player, what, args) end
local function run(seconds) for _ = 1, seconds * 10 do CLOCK += 0.1 game:GetService("RunService").Heartbeat:Fire(0.1) end end
local h = Data.Harbours.sirens_end
root.CFrame = CFrame.new(h.x, 5, h.z)

local ok, line, view = ask("open") check("the book opens at the harbour", ok and view.place.harbour == "sirens_end" and view.c.ship == nil)
ok, line = ask("buyShip", { id = "Jaeger" }) check("no ship without the timber", not ok and purse == 10000, line)
for id, n in Data.Ships.Jaeger.items do bag[id] = n end
ok, line = ask("buyShip", { id = "Jaeger" }) check("a Jaeger is bought and paid", ok and purse == 10000 - Data.Ships.Jaeger.gold and bag.ShipTimber == 0, line)
ok = ask("buyShip", { id = "Titan" }) check("an unknown hull is refused", not ok)
ask("hands", { n = 28 }) ask("buy", { id = "stores", n = 20 }) ask("buy", { id = "oil", n = 10 }) ask("buy", { id = "timber", n = 14 }) ask("buy", { id = "canvas", n = 6 })
check("crew and hold", sheet.ship.hands == 28 and sheet.ship.hold.stores == 20)
local before = purse
for _, bad in { -5, 0 / 0, math.huge, "x", 1e9 } do ask("buy", { id = "stores", n = bad }) ask("hands", { n = bad }) end
check("nonsense amounts neither pay nor give", purse <= before and sheet.ship.hold.stores <= 80 and sheet.ship.hands == 28, purse .. " g")
sheet.ship.hold.stores = 20
bag.Bar_Iron, bag.WhaleOil, bag.WhaleBone, bag.WhaleSinew = 10, 10, 6, 6
local g = purse ok, line = ask("buyPart", { id = "RedLantern" }) check("a part is made and handed over", ok and bag.RedLantern == 1 and purse == g - 95, line)
ok = ask("fit", { id = "RedLantern" }) check("and fitted", ok and bag.RedLantern == 0)
ok, line = ask("launch") check("she puts to sea", ok, line)
local id, ship = next(ShipService.world().ships)
check("with her fitted parts and hands", ship and ship.fit[1] == "RedLantern" and ShipService.handsOn(id) == 28)
ok, line = ask("launch") check("only once", not ok, line)
ok, line = ask("fit", { id = "RedLantern" }) check("no work on her while she is out", not ok, line)
-- go aboard and sail
local wheel = require(storage.Ships.ShipDeck).wheel("Jaeger")
local function follow() local x, y, z = require(storage.Ships.ShipSim).toWorld(ship.state, wheel.x, wheel.y + 3, wheel.z) root.CFrame = CFrame.new(x, y, z) storage.ShipRemotes.Rider.OnServerEvent:Fire(player, id, wheel.x, wheel.y + 3, wheel.z, 0) end
follow() storage.ShipRemotes.Ask.OnServerEvent:Fire(player, "helm", id)
check("the wheel is hers to take", ship.helm == player)
ask("lamp", {}) check("the lantern burns", sheet.ship.lamp and ship.lit ~= nil)
for _ = 1, 280 do follow() storage.ShipRemotes.Input.OnServerEvent:Fire(player, 3, 0, false, CLOCK) run(1) end
check("a voyage uses stores and oil", sheet.ship.hold.stores < 20 and sheet.ship.hold.oil < 10, ("stores %d, oil %d, dread %.0f, %.0f studs out"):format(sheet.ship.hold.stores, sheet.ship.hold.oil, sheet.ship.dread, math.sqrt((ship.state.x - h.x) ^ 2 + (ship.state.z - h.z) ^ 2)))
check("new waters go into the log", sheet.ship.sound >= 1, sheet.ship.sound)
check("one small message a second, not the whole book", heard.Tick >= 250 and (heard.State or 0) < 40, heard.Tick .. " ticks, " .. (heard.State or 0) .. " books")
do -- small works: deeds count on the server, once for each foe
	local company, c = ShipService.company, sheet.ship
	local foe, friend = { id = 901 }, { id = 902, owner = { UserId = 55 } }
	c.deeds = {}
	for _ = 1, 5 do company.deed(ship, "StemBands", 1, foe) end
	check("the same ship rammed five times counts once", c.deeds.StemBands == 1)
	company.deed(ship, "StemBands", 1, friend) friend = { id = 903, owner = { UserId = 55 } } company.deed(ship, "StemBands", 1, friend)
	check("a friend in a new ship does not count again", c.deeds.StemBands == 2)
	for _ = 1, 60 do company.deed(ship, "BoltRacks", 1, foe) end
	check("twenty-five bolts into one ship, no more", c.deeds.BoltRacks == 25)
	local says = heard.Say or 0
	company.deed(ship, "StemBands", 1, { id = 904 })
	check("the third earns the first step and the captain hears it", c.deeds.StemBands == 3 and (heard.Say or 0) > says, heard.last)
	check("a ship without a captain earns nothing", pcall(company.deed, nil, "StemBands", 1) and pcall(company.deed, { id = 77 }, "StemBands", 1))
	local okWork, whyWork = ask("work", { id = "StemBands" })
	check("not fitted while she is out", not okWork, whyWork)
	ship.damage.burning = 2 run(1) ship.damage.burning = 0 run(2)
	check("a fire outlived", c.deeds.SandBuckets == 1)
	server.CompanyAdmin.OnInvoke("works", player, {})
	check("the admin menu puts every small work on her, drawn and felt", table.find(ship.fit, "Work_Grapnels1") ~= nil and ship.stats.reload ~= nil and ship.stats.reload < 1)
	for _ = 1, 3 do server.CompanyAdmin.OnInvoke("works", player, {}) end
	check("and takes them off again", table.find(ship.fit, "Work_Grapnels1") == nil and next(c.deeds) == nil)
end
-- hurt, then mended
local w = ShipService.world()
w:strike(id, { amount = ship.damage.maxHealth * 0.55, kind = "tail", x = ship.state.x, y = 0, z = ship.state.z })
check("the blow costs hands", sheet.ship.hands < 28, sheet.ship.hands)
ok, line = ask("mend") check("no repairs under fire", not ok, line)
storage.ShipRemotes.Input.OnServerEvent:Fire(player, 0, 0, false, CLOCK)
for _ = 1, 40 do follow() run(1) end
local hurt, wood = ship.damage.health / ship.damage.maxHealth, sheet.ship.hold.timber
ok, line = ask("mend") check("hands to repairs", ok, line)
for _ = 1, 90 do follow() storage.ShipRemotes.Input.OnServerEvent:Fire(player, 0, 0, false, CLOCK) run(1) end
local now = ship.damage.health / ship.damage.maxHealth
check("repairs at sea stop at seven tenths and eat timber", now > hurt and now <= 0.705 and sheet.ship.hold.timber < wood, ("%.2f to %.2f, timber %d to %d"):format(hurt, now, wood, sheet.ship.hold.timber))
ok, line = ask("moor") check("no mooring out at sea", not ok, line)
ship.state.x, ship.state.z, ship.state.u, ship.state.v = h.x + 120, h.z, 0, 0
storage.ShipRemotes.Input.OnServerEvent:Fire(player, 0, 0, false, CLOCK) follow() ship.state.u = 0
before = purse ok, line = ask("moor") check("home, tied up, the hands are paid", ok and purse < before and next(w.ships) == nil, line)
check("the save knows her wounds", math.abs(sheet.ship.ships.Jaeger.hp - now) < 0.03, sheet.ship.ships.Jaeger.hp)
root.CFrame = CFrame.new(h.x, 5, h.z)
-- left out there: the captain is ashore again and nobody is on her
ask("launch") id, ship = next(w.ships) ship.state.x += 900 ship.damage.lastHit = ship.state.t
ok, line = ask("moor") check("nobody brings her in under fire", not ok and w.ships[id] ~= nil, line)
ship.damage.lastHit = -1000 ok, line = ask("moor") check("her hands bring her in", ok and next(w.ships) == nil, line)
-- sunk
ask("launch") id, ship = next(w.ships) check("out again", ship ~= nil) follow()
sheet.ship.hands = 28
local hands = sheet.ship.hands
w:strike(id, { amount = 1e6, kind = "tail", x = ship.state.x, y = 0, z = ship.state.z }) run(60)
check("sunk: hull down, hold gone, half the hands", sheet.ship.ships.Jaeger.down and sheet.ship.hold.oil == 0 and sheet.ship.hands >= 5 and sheet.ship.hands <= 14 and next(w.ships) == nil, sheet.ship.hands)
check("parts stay on the wreck's papers", sheet.ship.ships.Jaeger.fit.lantern == "RedLantern")
root.CFrame = CFrame.new(h.x, 5, h.z)
ok, line = ask("launch") check("she cannot sail from the bottom", not ok, line)
ok, line = ask("raise") check("any harbour raises her", ok and not sheet.ship.ships.Jaeger.down, line)
-- the F2 tools, every one
local admin = server.CompanyAdmin.OnInvoke
for _, t in { { "ship", { id = "Coaster" } }, { "fill" }, { "level" }, { "dread", { by = 25 } }, { "log" }, { "launch" }, { "officer", { id = "Wick" } }, { "chapter", { id = "Wick" } }, { "officer", { id = "wick" } }, { "reset" } } do
	CLOCK += 1 local r = admin(t[1], player, t[2]) print("      F2 " .. t[1], r.ok, r.msg)
end
-- F2 "Sail": from anywhere to the wheel of each hull, wind on the quarter
for _, id in require(storage.Ships.ShipConfig).HullOrder do
	CLOCK += 1 local r = server.ShipAdmin.OnInvoke("sail", player, { id = id })
	local newest for _, s in w.ships do if not newest or s.id > newest.id then newest = s end end
	local a = math.rad(storage:GetAttribute("W_WindAngle") or 20)
	local st = newest and newest.state
	local off = st and math.deg(math.acos(-(math.cos(a) * -math.sin(st.yaw) + math.sin(a) * -math.cos(st.yaw))))
	check("F2 sail " .. id, r.ok and newest and newest.hull == id and newest.helm == nil and newest.owner == player and (math.abs(off - 115) < 3 or require(storage.Ships.HarbourBerths).at(newest.state.x, 0, newest.state.z) ~= nil), r.msg .. " " .. tostring(off))
	local own = 0 for _, s in w.ships do if s.owner == player then own += 1 end end
	check("  one captain, one ship", own == 1, own)
	ship = newest
	if not ship then continue end
	local wheel = require(storage.Ships.ShipDeck).wheel(id)
	local function stand() local x, y, z = require(storage.Ships.ShipSim).toWorld(ship.state, 0, wheel.y + 3, wheel.z + 1.4) root.CFrame = CFrame.new(x, y, z) storage.ShipRemotes.Rider.OnServerEvent:Fire(player, ship.id, 0, wheel.y + 3, wheel.z + 1.4, 0) end
	stand() CLOCK += 1 storage.ShipRemotes.Ask.OnServerEvent:Fire(player, "helm", ship.id)
	check("  the wheel is free", ship.helm == player)
	for _ = 1, 25 do stand() storage.ShipRemotes.Input.OnServerEvent:Fire(player, 3, 0, false, CLOCK) run(1) end
	check("  and she makes way", ship.state.u > require(storage.Ships.ShipConfig).hull(id).speed * 0.5, ("%.0f studs/s"):format(ship.state.u))
end
do -- a cask over the starboard rail of the last of them, and the fire's answer
	local fell = {}
	ShipService.OilDropped:Connect(function(x, z, depth, seconds, from) table.insert(fell, { x = x, z = z, depth = depth, seconds = seconds, from = from, t = CLOCK }) end)
	local t0 = CLOCK
	storage.ShipRemotes.Input.OnServerEvent:Fire(player, 1, 0, false, CLOCK)
	storage.ShipRemotes.Ask.OnServerEvent:Fire(player, "fire", "aft", -math.rad(135), 0)
	check("a cask leaves and its oil is not on the water yet", #fell == 0 and (heard.fired or 0) > 0)
	run(3)
	local c = fell[1]
	check("it bursts on the water about a second later", #fell == 1 and c.from == ship.id and c.seconds == 180 and c.t - t0 > 0.3 and c.t - t0 < 2, c and ("%.1f s"):format(c.t - t0))
	local was = ship.damage.health
	require(sss.OilService).Touched:Fire(ship.id, 0.5, ship.state.x, ship.state.z)
	check("the burning sea hurts her and she burns", ship.damage.health < was and ship.damage.burning > 3 and heard.scorched ~= nil)
end
do -- somebody else is aboard when the captain makes sail in another: she stays until they have left
	local mate = {} for k, v in player do mate[k] = v end
	mate.Name, mate.UserId = "Bo", 4711
	mate.Character = player.Character
	local old, w0 = ship, require(storage.Ships.ShipDeck).wheel(ship.hull)
	root.CFrame = CFrame.new(require(storage.Ships.ShipSim).toWorld(old.state, 0, w0.y + 3, w0.z + 1.4))
	storage.ShipRemotes.Rider.OnServerEvent:Fire(mate, old.id, 0, w0.y + 3, w0.z + 1.4, 0) run(1)
	check("a mate is on her deck", ShipService.riderAt(mate) == old.id)
	CLOCK += 1 server.ShipAdmin.OnInvoke("sail", player, { id = "Coaster" }) run(2)
	check("she stays while the mate is aboard", w.ships[old.id] ~= nil, ("stray %s, peopled %s, left %s"):format(tostring(old.stray), tostring(ShipService.peopled(old.id)), tostring(old.left)))
	storage.ShipRemotes.Rider.OnServerEvent:Fire(mate, nil) run(2)
	check("and goes home once the mate has left", w.ships[old.id] == nil, ("peopled %s, helm %s"):format(tostring(ShipService.peopled(old.id)), tostring(old.helm)))
end
server.ShipAdmin.OnInvoke("clear", player)
check("reset leaves nothing", next(sheet.ship.ships) == nil and next(w.ships) == nil)
-- an old save, or a broken one
for _, junk in { { ship = "Ark", hands = -3, hold = "x" }, "x", { ship = "Jaeger" }, {} } do sheet = { ship = junk } local r = { pcall(ask, "open") } check("a broken save still opens", r[1] and r[2] == true, r[1] and "" or r[2]) end
print(fails == 0 and "ALL OK" or fails .. " FAILED")
