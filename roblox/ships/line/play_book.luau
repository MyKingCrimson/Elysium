-- At every harbour and landing, with every hull, as a player does it: launched from the book at the desk, tied up again from aboard or from ashore, and the same hull by F2. arg: "1/4/low" = a share of the places and the tide.
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
local part, parts, tide, only = ((...) or "1/1/low"):match("(%d+)/(%d+)/(%a+)/?([%a_]*)")
part, parts = tonumber(part), tonumber(parts)
P.start()
local Waters, Berths, Conf, Ship = P.need(RS.Ships.ShipWaters), P.need(RS.Ships.HarbourBerths), P.need(RS.Ships.ShipConfig), P.need(w:GetService("ServerScriptService").ShipService)
E.run(function()
	local Sea = E.require(RS.Sea)
	local t, best = Waters.lowest(), nil
	if tide == "high" then
		local most = -1e9
		for i = 0, 400 do local y = Sea.level(20000, 0, t + i * 90) if y > most then most, best = y, t + i * 90 end end
		t = best
	end
	print("TIDE", tide, Sea.level(20000, 0, t))
	E.now = t - 1.8e9 - 5
end, P.server)
E.play(2)
local HULLS = { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship", "WhiteOak", "Ironside", "Jaeger", "Bulwark", "Deepmaw" } -- the last two come into the book with their models
local player, bad, n = w:GetService("Players"):GetPlayers()[1], 0, 0
local function mine() local out E.run(function() for _, s in Ship.world().ships do if s.owner == player then out = s end end end, P.server) return out end
local function check(ok, what, msg) n += 1 if not ok then bad += 1 print("FAIL", what, msg) end end
local Ask = RS.CompanyRemotes.Ask
local function desk(p, stand) -- at the desk; stand: held there, where the stand-in has no ground
	P.root().Parent:SetAttribute("Below", p.id:match("^below_(.+)")) -- as the way down sets it: without it the seas below kill
	P.root().Anchored = stand == true
	P.go(V3.new(p.desk[1], p.desk[2] + 3, p.desk[3]))
end
for at, p in Berths.Places do
	if at % parts ~= part % parts or only ~= "" and p.id ~= only then continue end
	for k, id in HULLS do
		local what = p.name .. ", " .. id .. ", " .. tide
		desk(p, true) E.play(0.3)
		ask(RS.AdminRemote, "Company", "reset", {}) local r = ask(RS.AdminRemote, "Company", "ship", { id = id })
		if not (r and r.ok) then check(false, what, "no ship given: " .. tostring(r and r.msg)) continue end
		E.play(0.6)
		desk(p)
		local ok, msg = ask(Ask, "launch") E.play(1.2)
		local s = mine()
		local depth = s and Waters.of(s.state.y).depth(s.state.x, s.state.z, s.state.t) - Conf.hull(id).draft or -1
		local here = s and Berths.at(s.state.x, s.state.y, s.state.z)
		check(ok and s ~= nil and depth > 2 and (here == p or not s or #Berths.berths(p, id) == 0) and msg:match("studs to the") ~= nil, what .. ", book", tostring(msg) .. " | under her " .. depth .. " at " .. tostring(here and here.name))
		if k == 1 or k == #HULLS then print("SAYS", what, msg) end
		if not s then continue end
		local root = P.root().Position
		local far = math.sqrt((root.X - s.state.x) ^ 2 + (root.Z - s.state.z) ^ 2)
		if msg:match("row you") then check(far < Conf.hull(id).length, what .. ", rowed out", "still " .. far .. " away") end
		E.play(0.6)
		local ashore = k % 2 == 0
		if ashore then P.tap("Space") desk(p, true) E.play(1.5) end
		if here == p then
			local ok2, msg2 = ask(Ask, "moor") E.play(1.2)
			check(ok2 and mine() == nil, what .. (ashore and ", tied up from ashore" or ", tied up from aboard"), msg2)
			local q = P.root().Position
			if not ashore and tostring(msg2):match("ashore") then check(math.sqrt((q.X - p.desk[1]) ^ 2 + (q.Z - p.desk[3]) ^ 2) < 60, what .. ", set ashore", tostring(q)) end
		end
		ask(RS.AdminRemote, "Ship", "clear", {}) E.play(0.3)
		desk(p) E.play(0.2)
		local f = ask(RS.AdminRemote, "Ship", k % 2 == 0 and "spawn" or "sail", { id = id }) E.play(0.8)
		local g = mine()
		check(f and f.ok and g ~= nil and Waters.of(g.state.y).depth(g.state.x, g.state.z, g.state.t) - Conf.hull(id).draft > 2, what .. ", F2", f and f.msg)
		ask(RS.AdminRemote, "Ship", "clear", {}) E.play(0.3)
	end
	print("DONE", p.name, n, "checks", bad, "bad")
end
print(bad == 0 and "BOOK: all of it, " .. n .. " checks" or ("BOOK: %d of %d fail"):format(bad, n))
E.report()
