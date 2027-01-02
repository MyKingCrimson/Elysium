-- What a captain meets at the landings of the underground sea: the first boat ever, a ship left on the sea above, one left far out, one lost below, one shot to pieces, and two captains at one landing. arg: "1/3" = a share of the landings.
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
local part, parts = ((...) or "1/1"):match("(%d+)/(%d+)") part, parts = tonumber(part), tonumber(parts)
P.start()
local SSS = w:GetService("ServerScriptService")
local Waters, Berths, Conf, Ship, Company = P.need(RS.Ships.ShipWaters), P.need(RS.Ships.HarbourBerths), P.need(RS.Ships.ShipConfig), P.need(SSS.ShipService), nil
local function on(f) local r E.run(function() r = table.pack(f()) end, P.server) return table.unpack(r, 1, r.n) end
on(function() Company = E.require(SSS.CompanyService) E.now = Waters.lowest() - 1.8e9 - 5 end) E.play(2)
local me, bad, n = E.player, 0, 0
local function mine(who) return on(function() for _, s in Ship.world().ships do if s.owner == (who or me) and not s.damage.sinkingAt then return s end end end) end
local function check(ok, what, msg) n += 1 if not ok then bad += 1 print("FAIL", what, msg) end end
local Ask, Admin = RS.CompanyRemotes.Ask, RS.AdminRemote
local function desk(p) P.root().Parent:SetAttribute("Below", p.id:match("^below_(.+)")) P.root().Anchored = true P.go(V3.new(p.desk[1], p.desk[2] + 3, p.desk[3])) E.play(0.4) end
local function afloat(what, s, p, id) check(s ~= nil and Berths.at(s.state.x, s.state.y, s.state.z) == p and Waters.of(s.state.y).depth(s.state.x, s.state.z, s.state.t) - Conf.hull(id).draft > 2, what, "not afloat at " .. p.name) end
local up = Berths.Places[1]
for at, p in Berths.Places do
	if at % parts ~= part % parts or not p.id:match("^below_") then continue end
	-- 1 the first boat ever, bought here
	ask(Admin, "Ship", "clear", {}) desk(p) ask(Admin, "Company", "reset", {}) ask(Admin, "Currency", "Gold", 50000) E.play(0.3)
	local ok, msg = ask(Ask, "buyShip", { id = "Skiff" }) check(ok, p.name .. ", first boat bought", msg)
	ok, msg = ask(Ask, "launch") E.play(1) check(ok, p.name .. ", first boat called", msg) afloat(p.name .. ", first boat", mine(), p, "Skiff")
	check(not ask(Ask, "buyShip", { id = "Bulwark" }), p.name .. ", no great ship for sale here", "")
	-- asked again while she lies here
	desk(p) E.play(1) ok, msg = ask(Ask, "launch") check(not ok and msg:match("here already"), p.name .. ", called twice", msg)
	ask(Ask, "moor") E.play(0.6)
	-- 2 left on the sea above, far from any pier
	ask(Admin, "Company", "ship", { id = "Longship" }) P.root().Parent:SetAttribute("Below", nil) P.go(V3.new(up.desk[1], up.desk[2] + 3, up.desk[3])) E.play(0.4)
	ok, msg = ask(Ask, "launch") E.play(1) check(ok, p.name .. ", put to sea above", msg)
	desk(p) E.play(2.5)
	local _, _, book = ask(Ask, "open") check(book and book.place.away == true and book.place.pier == p.id, p.name .. ", the book offers to call her", book and book.place.pier)
	local was = mine() ok, msg = ask(Ask, "launch") E.play(1) check(ok, p.name .. ", called from the sea above", msg) afloat(p.name .. ", from above", mine(), p, "Longship")
	check(was and on(function() return Ship.get(was.id) end) == nil, p.name .. ", no second one left above", "")
	-- 3 left far out on this sea
	local s = mine() if s then desk(p) on(function() s.state.x, s.state.z = s.state.x + 2500, s.state.z + 1500 end) E.play(0.6) end
	desk(p) ok, msg = ask(Ask, "launch") E.play(1) check(ok, p.name .. ", called from far out", msg) afloat(p.name .. ", from far out", mine(), p, "Longship")
	-- 4 under fire she does not come
	s = mine() desk(p) on(function() s.state.x += 2500 s.damage.lastHit = s.state.t end) ok, msg = ask(Ask, "launch") check(not ok and msg:match("under fire"), p.name .. ", under fire", msg)
	-- 5 lost
	on(function() for _ = 1, 12 do Ship.damage(s.id, { amount = 4000, kind = "tail" }) end end) E.play(1)
	desk(p) E.play(45) ok, msg = ask(Ask, "launch") check(not ok and msg:match("bottom"), p.name .. ", lost", msg)
	ok, msg = ask(Ask, "raise") check(ok, p.name .. ", raised here", msg) ok, msg = ask(Ask, "repair") check(ok, p.name .. ", repaired here", msg)
	ok, msg = ask(Ask, "launch") E.play(1) check(ok, p.name .. ", called after raising", msg) afloat(p.name .. ", raised", mine(), p, "Longship")
	-- 6 another captain at the same landing
	local mate = on(function() return E.mate("Mate", 4242, V3.new(p.desk[1] + 4, p.desk[2] + 3, p.desk[3])) end) E.play(1)
	on(function() mate.Character:SetAttribute("Below", "x") local c = E.require(RS.Ships.Company).clean(nil) local real = Company.state Company.state = function(who) if who == mate then return c end return real(who) end do c.ships.Longship = { lv = {}, fit = {}, hp = 1, sl = 1, down = false, gift = {}, work = {} } for k in Conf.Upgrades do c.ships.Longship.lv[k] = 0 end c.ship = "Longship" end end)
	local mok, mmsg = on(function() return Ask.OnServerInvoke(mate, "launch") end) E.play(1)
	local a, b = mine(), mine(mate) check(mok and b ~= nil, p.name .. ", the second captain's ship", mmsg)
	if a and b then local d = math.sqrt((a.state.x - b.state.x) ^ 2 + (a.state.z - b.state.z) ^ 2) check(d > 60, p.name .. ", room between the two", d) end
	on(function() for id in table.clone(Ship.world().ships) do Ship.remove(id, "admin") end E.mateLeaves(mate) end) E.play(0.5)
	print("DONE", p.name, n, "checks", bad, "bad")
end
print(bad == 0 and "BELOW: all of it, " .. n .. " checks" or ("BELOW: %d of %d fail"):format(bad, n))
E.report()
