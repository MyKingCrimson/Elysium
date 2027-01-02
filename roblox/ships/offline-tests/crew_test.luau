-- Purpose: five fake players on one ship, on the real services: signing on, posts, orders, shares, overboard, a captain without a connection. Run: python3 offline-tests/run_service.py crew_test
local storage, server, sss, Players = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService"), game:GetService("Players")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name, note or "") if not ok then fails += 1 end end

local packs = {}
local function hook(name, fn) local b = Instance.new("BindableFunction", server) b.Name = name rawset(b, "Invoke", function(_, ...) return fn(...) end) end
hook("CountItem", function(p, id) return packs[p][id] or 0 end)
hook("TakeItem", function(p, id, n) packs[p][id] -= n return n end)
hook("GiveItem", function(p, id, n) packs[p][id] = (packs[p][id] or 0) + n return 0 end)
MODS.CraftService = function() return { gold = function() return 5000 end, spendGold = function() return true end } end
local ShipService, MusterService, CompanyService = require(sss.ShipService), require(sss.MusterService), require(sss.CompanyService)
local Muster, Data, ShipSim, ShipConfig = require(storage.Ships.Muster), require(storage.Ships.CompanyData), require(storage.Ships.ShipSim), require(storage.Ships.ShipConfig)

local heard, online, sheets = {}, {}, {}
local realNew = Instance.new
Instance.new = function(class, parent)
	local i = realNew(class, parent)
	if class:match("RemoteEvent$") then
		rawset(i, "FireClient", function(_, p, name, ...)
			local h = heard[p] or {} heard[p] = h
			h[name] = (h[name] or 0) + 1
			h["last_" .. tostring(name)] = { ... }
		end)
		rawset(i, "FireAllClients", function() end)
	end
	return i
end
local function join(id, name)
	local p = realNew("Player")
	rawset(p, "UserId", id) rawset(p, "Name", name) rawset(p, "DisplayName", name)
	local char = realNew("Model", workspace)
	local root = realNew("Part", char) root.Name = "HumanoidRootPart"
	rawset(char, "PivotTo", function(_, cf) root.CFrame = cf rawset(p, "ashore", cf.Position) end)
	p.Character = char
	p.Parent = Players
	packs[p], sheets[p] = {}, sheets[id] or { name = name }
	sheets[id] = sheets[p]
	table.insert(online, p)
	return p
end
rawset(Players, "GetPlayers", function() return online end)
rawset(Players, "GetPlayerByUserId", function(_, id) for _, p in online do if p.UserId == id then return p end end return nil end)
CompanyService.init({ current = function(p) return sheets[p] end })
ShipService.start() MusterService.start() CompanyService.start()

local ann, bo, cy, di, eve = join(1, "Ann"), join(2, "Bo"), join(3, "Cy"), join(4, "Di"), join(5, "Eve")
local h = Data.Harbours.sirens_end
for _, p in online do p.Character.HumanoidRootPart.CFrame = CFrame.new(h.x, 5, h.z) end
local function book(p, what, args) CLOCK += 1 return storage.CompanyRemotes.Ask.OnServerInvoke(p, what, args) end
local function ask(p, ...) CLOCK += 0.3 storage.ShipRemotes.Ask.OnServerEvent:Fire(p, ...) end
for id, n in Data.Ships.Jaeger.items do packs[ann][id] = n end
book(ann, "buyShip", { id = "Jaeger" }) book(ann, "hands", { n = 20 }) book(ann, "buy", { id = "stores", n = 20 }) book(ann, "buy", { id = "timber", n = 20 }) book(ann, "buy", { id = "oil", n = 20 })
book(ann, "launch")
local id, ship = next(ShipService.world().ships)
local m = MusterService.of(id)
check("the captain is on the roll of her own ship", m and m.captain == 1 and m.roll[1].rank == "captain")

local at = {} -- where each stands: a post
local function stand(p, post) at[p] = post end
local function follow()
	for p, post in at do
		if table.find(online, p) then
			local q = Muster.post("Jaeger", post)
			local x, y, z = ShipSim.toWorld(ship.state, q.x, q.y + 3, q.z)
			p.Character.HumanoidRootPart.CFrame = CFrame.new(x, y, z)
			storage.ShipRemotes.Rider.OnServerEvent:Fire(p, id, q.x, q.y + 3, q.z, 0)
		end
	end
end
local function run(seconds) for _ = 1, seconds * 10 do CLOCK += 0.1 follow() game:GetService("RunService").Heartbeat:Fire(0.1) end end
local function walk(p, post) stand(p, post) storage.ShipRemotes.Rider.OnServerEvent:Fire(p, nil) CLOCK += 0.2 follow() end
for _, p in online do stand(p, "helm") end
follow()

ask(ann, "helm", id) check("the captain takes the wheel", ship.helm == ann)
ask(bo, "helm", id) check("a stranger does not", ship.helm == ann and heard[bo].last_refused[2] == "not crew", heard[bo].last_refused[2])
walk(bo, "port") ask(bo, "post", "port") check("nor any post before signing on", m.at.port == nil, heard[bo].last_refused[2])
for _, p in { bo, cy, di } do ask(p, "sign") end
check("the captain is asked", heard[ann].signing == 3)
ask(bo, "answer", 3, true) check("only the captain or a mate answers", m.roll[3] == nil)
for _, n in { 2, 3, 4 } do ask(ann, "answer", n, true) end
check("three sign on", m.roll[2] and m.roll[3] and m.roll[4] and ship.crew[bo] == true)
ask(eve, "sign") ask(ann, "answer", 5, false) ask(eve, "sign") check("a refused stranger waits before asking again", m.roll[5] == nil and heard[eve].last_refused[2] == "refused")

-- the posts, with the same effect as hired hands
walk(cy, "sails") walk(di, "mend") walk(bo, "port")
local before = { speed = ship.hands.speed, reload = ship.hands.reload }
ask(bo, "post", "port") ask(cy, "post", "sails") ask(di, "post", "mend")
check("three posts are held", m.at.port == 2 and m.at.sails == 3 and m.at.mend == 4)
check("and she sails and loads exactly as before", math.abs(ship.hands.speed - before.speed) < 1e-9 and ship.hands.reload_port == before.reload, ("%.3f, %.3f"):format(ship.hands.speed, ship.hands.reload_port))
check("everyone in sight sees who stands where", heard[eve].last_posts and heard[eve].last_posts[2].port == 2)
ask(cy, "post", "port") check("nobody takes a post out of another's hands", m.at.port == 2 and m.at.sails == 3)

-- few hands: players make up for them
local full = ship.hands.speed
sheets[ann].ship.hands = 2 run(1.5)
check("with players aloft and at the bows two hands are enough", math.abs(ship.hands.speed - full) < 0.01 and ship.hands.reload_port < ship.hands.reload, ("reload %.2f at Bo's bows, %.2f at the empty ones"):format(ship.hands.reload_port, ship.hands.reload))
ask(cy, "unpost") check("without them she is slow", ship.hands.speed < full * 0.75, ship.hands.speed)
ask(cy, "post", "sails") sheets[ann].ship.hands = 20 run(1.2)

-- fire: the gunner looses, the captain calls
local side = math.pi / 2
local n = #ShipService.world().shots
ask(ann, "fire", "port", side, 0.05) check("the captain's volley to port becomes an order", #ShipService.world().shots == n and heard[bo].last_order[1] == "loose")
ask(bo, "fire", "port", side, 0.05) check("Bo looses", #ShipService.world().shots == n + 7)
ask(bo, "fire", "starboard", -side, 0.05) check("but only at his own bows", #ShipService.world().shots == n + 7)
ask(ann, "fire", "starboard", -side, 0.05) check("the captain has the others with the hired hands", #ShipService.world().shots == n + 14)
for _ = 1, 4 do run(5) ask(ann, "fire", "port", side, 0.05) end
check("a gunner who sleeps is relieved", m.at.port == nil and heard[bo].last_word[1] == "The hands take over")
run(6) n = #ShipService.world().shots ask(ann, "fire", "port", side, 0.05) check("and the captain has those bows again", #ShipService.world().shots > n)

-- sails: the wind shifts
storage.ShipRemotes.Input.OnServerEvent:Fire(ann, 2, 0, false, CLOCK)
check("the captain's sail order reaches the one at the sails", heard[cy].last_order[1] == "sail", heard[cy].last_order[2])
local hauls = 0
for _ = 1, 60 do run(1) if heard[cy].last_order[1] == "haul" then hauls += 1 ask(cy, "haul") end end
check("the wind shifts now and then, and a haul answers it", hauls >= 1 and hauls <= 3 and math.abs(ship.hands.speed - full) < 0.02, hauls)
sheets[ann].ship.hands = 0
for _ = 1, 60 do run(1) end check("alone aloft and asleep: a tenth of her way is lost", ship.hands.speed < full * 0.93, ship.hands.speed)
ask(cy, "haul") check("until they haul", ship.hands.speed > full * 0.98) 
-- repairs by hand, with not one hired hand aboard
storage.ShipRemotes.Input.OnServerEvent:Fire(ann, 0, 0, false, CLOCK)
ShipService.world():strike(id, { amount = ship.damage.maxHealth * 0.5, kind = "tail", x = ship.state.x, y = 0, z = ship.state.z })
run(14) local hp, wood = ship.damage.health, sheets[ann].ship.hold.timber
run(5) check("nothing mends itself", ship.damage.health <= hp)
for _ = 1, 24 do ask(di, "stroke") run(0.9) end
local stage = require(storage.Ships.ShipDeck).stage("Jaeger")
check("while she is mended a plank hangs over the side", stage ~= nil and ship.mending)
if stage then
	local rider = storage.ShipRemotes.Rider.OnServerEvent
	at[di] = nil
	for k = 0, 10 do CLOCK += 0.3 local q = Muster.post("Jaeger", "mend") local f = k / 10
		local x, y, z = q.x + (stage.x - q.x) * f, q.y + 3 + (stage.y - q.y) * f, q.z + (stage.z - q.z) * f
		local wx, wy, wz = ShipSim.toWorld(ship.state, x, y, z) di.Character.HumanoidRootPart.CFrame = CFrame.new(wx, wy, wz) rider:Fire(di, id, x, y, z, 0) end
	game:GetService("RunService").Heartbeat:Fire(1.1) game:GetService("RunService").Heartbeat:Fire(1.1)
	check("Di on the plank keeps the post", m.at.mend == 4)
	local on_, seat = ShipService.riderAt(di) check("and still rides the ship", on_ == id and seat and math.abs(seat.X - stage.x) < 0.1, seat and seat.X)
	at[di] = "mend" CLOCK += 1 follow()
end
local gained = (ship.damage.health - hp) / ship.damage.maxHealth
check("Di's hammer mends at the pace of a full crew", gained > 0.2 and gained <= 0.45 and sheets[ann].ship.hold.timber < wood, ("%.0f%% in %.0f s, %d timber"):format(gained * 100, 24 * 1.2, wood - sheets[ann].ship.hold.timber))
run(4) hp = ship.damage.health run(12) check("and stops when it is laid down", ship.damage.health <= hp)

sheets[ann].ship.hands = 20
-- the lookout
local foe = ShipService.spawn("Coaster", Vector3.new(ship.state.x - 600, 0, ship.state.z), 0, {})
foe.still = true
run(8) check("the hired lookout calls out a sail to everyone aboard", heard[ann].sighted and heard[cy].last_sighted[2] == ShipConfig.hull("Coaster").name, heard[cy].last_sighted and heard[cy].last_sighted[5])
local calls = heard[ann].sighted
walk(bo, "watch") ask(bo, "post", "watch")
ask(bo, "sight", math.pi / 2) check("Bo at the lookout calls it himself", heard[ann].sighted == calls + 1 and heard[ann].last_sighted[6] == "Bo", heard[ann].last_sighted[6])
ask(bo, "sight", -math.pi / 2) check("and not what isn't there", heard[ann].sighted == calls + 1)

-- shares
local got = {}
MusterService.share(ship, { ShipTimber = 12, WhaleOil = 1 }) for _, p in { ann, bo, cy, di, eve } do got[p] = (packs[p].ShipTimber or 0) .. "/" .. (packs[p].WhaleOil or 0) end
check("twelve timbers: the captain two parts, the crew one each, the stranger none", (packs[bo].ShipTimber or 0) + (packs[cy].ShipTimber or 0) + (packs[di].ShipTimber or 0) == 7 and packs[eve].ShipTimber == nil, table.concat({ got[ann], got[bo], got[cy], got[di], got[eve] }, "  "))
for _ = 1, 4 do MusterService.share(ship, { WhaleOil = 1 }) end
check("single things go round: five flasks, everybody has had one", packs[ann].WhaleOil == 2 and packs[bo].WhaleOil == 1 and packs[cy].WhaleOil == 1 and packs[di].WhaleOil == 1)

-- the book
local ok, line, v = book(cy, "open") check("the crew reads the captain's book, not the captain's purse", ok and v.crew == "Ann" and v.gold == 0 and v.c == sheets[ann].ship)
ok, line = book(cy, "buy", { id = "stores", n = 1 }) check("and orders nothing from it", not ok, line)
ok, line = book(cy, "lamp", {}) check("not even the lantern", not ok and not sheets[ann].ship.lamp)
ask(ann, "rank", 3, "mate") ok, line = book(cy, "lamp", {}) check("a mate does", ok and sheets[ann].ship.lamp == true, line)
check("everyone aboard gets the same tick", heard[cy].Tick and heard[di].Tick and not (heard[eve] or {}).Tick)

-- the wheel between captain and mate
ask(ann, "leave") walk(cy, "helm") ask(cy, "helm", id) check("the mate takes the wheel", ship.helm == cy and m.at.helm == 3 and m.at.sails == nil)
ask(ann, "helm", id) check("the captain takes it back", ship.helm == ann and m.at.helm == 1)

-- overboard
at[di] = nil local x, _, z = ship.state.x + 60, 0, ship.state.z
di.Character.HumanoidRootPart.CFrame = CFrame.new(x, require(storage.Sea).height(x, z, CLOCK) - 1, z) storage.ShipRemotes.Rider.OnServerEvent:Fire(di, nil)
check("overboard: the hands take the post", m.at.mend == nil)
for _ = 1, 20 do run(0.1) di.Character.HumanoidRootPart.CFrame = CFrame.new(x, require(storage.Sea).height(x, z, CLOCK) - 1, z) end -- afloat
check("and the crew hears of it", heard[ann].last_overboard and heard[ann].last_overboard[2] == "Di", heard[ann].last_overboard and heard[ann].last_overboard[3])
walk(di, "mend") check("back aboard, still on the roll", m.roll[4] ~= nil and heard[ann].last_word[1] == "Di is back aboard")

-- the captain's connection is gone
sheets[1] = sheets[ann]
table.remove(online, table.find(online, ann)) ann.Parent = nil Players.PlayerRemoving:Fire(ann) run(3)
check("the captain is gone, the mate has the ship", ShipService.get(id) ~= nil and ship.helm == nil and heard[cy].last_word[1] == "The captain is gone")
ask(cy, "helm", id) check("and steers her", ship.helm == cy) run(120)
check("two minutes later she still sails", ShipService.get(id) ~= nil)
local ann2 = join(1, "Ann") at[ann] = nil ann2.Character.HumanoidRootPart.CFrame = CFrame.new(ship.state.x, 20, ship.state.z)
Players.PlayerAdded:Fire(ann2) run(2)
check("back within five minutes: her ship, her book, her crew", ship.owner == ann2 and ship.keep == nil and heard[ann2].Tick ~= nil and m.captain == 1)
stand(ann2, "helm") follow() ask(ann2, "helm", id) check("and her wheel", ship.helm == ann2)
table.remove(online, table.find(online, ann2)) at[ann2] = nil Players.PlayerRemoving:Fire(ann2) run(310)
check("not back: after five minutes she is taken in", ShipService.get(id) == nil)

print(fails == 0 and "ALL OK" or fails .. " FAILED")
