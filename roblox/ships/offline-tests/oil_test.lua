-- Purpose: casks of whale oil and the burning sea, on the server's own code. Run from roblox/ships: luau offline-tests/oil_test.lua
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local ShipWorld = require("../ShipWorld")
local ShipCaptain = require("../ShipCaptain")
local Gun = require("../ShipGunnery")
local Stand = require("./sea_standin")

local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. (note and ("  [" .. note .. "]") or ""))
	if not ok then fails += 1 end
end
local DT, O = ShipConfig.Sim.Step, ShipConfig.Combat.Oil
local rough = Stand.make("rough")
local function wind() return { x = 0.3, z = 0.95, strength = 1 } end

local touchAt = 0
-- a stand-in for the oil thread's fire: round fields, hottest in the middle. Touched twice a second, as agreed.
local function world()
	touchAt = 0
	local log, fields = {}, {}
	local w
	w = ShipWorld.new(rough, wind, function(name, ...)
		log[name] = log[name] or {}
		table.insert(log[name], { ... })
		if name == "splash" then
			local x, z, shot, t = ...
			if ShipConfig.weapon(shot.weapon).lasts then table.insert(fields, { x = x, z = z, r = 75, born = t }) end
		end
	end)
	w.heat = function(x, z)
		local hot = 0
		for _, f in fields do
			local r = f.born and f.r * math.clamp((w.t - f.born) / 5, 0.2, 1) or f.r -- a cask's oil spreads for some seconds
			local d = math.sqrt((x - f.x) ^ 2 + (z - f.z) ^ 2) / r
			hot = math.max(hot, d < 1 and math.min(1.4 - d, 1) or 0)
		end
		return hot
	end
	return w, log, fields
end

local function burn(w)
	for id, ship in w.ships do
		local s, hull, n, sum, bx, bz, worst = ship.state, ShipConfig.hull(ship.hull), 0, 0, 0, 0, 0
		for i = -4, 4 do
			local x, _, z = ShipSim.toWorld(s, 0, 0, i * hull.length * 0.11)
			local h = w.heat(x, z)
			n += 1
			sum += h > 0.3 and 1 or 0
			if h > worst then worst, bx, bz = h, x, z end
		end
		if sum > 0 then w:scorch(id, sum / n, bx, bz) end
	end
end
local function run(w, seconds, each)
	local t = w.t or 100
	for _ = 1, math.round(seconds / DT) do
		t += DT
		if each then each(t) end
		w:step(t + 1e-4)
		if t > touchAt then touchAt = t + O.Every; burn(w) end
	end
end

for _, id in ShipConfig.HullOrder do -- the barrel: which side it leaves by, a second in the air, clear of the hull
	local hull = ShipConfig.hull(id)
	if hull.batteries.aft then
		local note, good = "", true
		for name, off in { stern = 0, starboard = 0.9, port = -0.9 } do
			local w, log = world()
			local a = w:spawn(id, 0, 0, 0.4, 100, { owner = "Ann" })
			w:setHelm(a.id, "Ann")
			w:input(a.id, "Ann", 2, 0, false)
			run(w, 12)
			local t0 = w.t
			local shots, why = w:fire(a.id, "Ann", "aft", math.pi + off, 0)
			good = good and shots ~= nil and log.splash == nil
			run(w, 3)
			local s = log.splash and log.splash[1]
			if not s then good = false; print(id, name, why) continue end
			local took, sx, _, sz = s[4] - t0, ShipSim.toShip(shots and a.state, s[1], a.state.y, s[2])
			-- where the hull was when it fell: a second of her way back from now
			local back = (w.t - s[4]) * a.state.u
			sz -= back
			local out = name == "stern" and sz > hull.length * 0.42 or name == "port" and sx < -hull.beam * 0.5 or name == "starboard" and sx > hull.beam * 0.5
			good = good and took > 0.45 and took < 1.8 and out and s[5] == a.id
			note ..= ("%s %.1f s  "):format(name, took)
		end
		check(id .. " rolls a cask over the stern and either side", good, note)
	end
end
check("a skiff carries none", ShipConfig.hull("Skiff").batteries.aft == nil)

do -- the sight at the wheel is the flight on the server
	local w = world()
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	run(w, 2)
	local pts = {}
	local n = Gun.preview(a.state, "aft", math.pi + 0.9, 0, rough.height, pts, function(x, y, z) return { x, y, z } end)
	local shot = Gun.volley(a.state, "aft", math.pi + 0.9, 0, 5)[1]
	local x, _, z = Gun.at(shot, shot.born + (n - 1) * 0.06)
	check("the line shown is the way it falls", math.abs(pts[n][1] - x) + math.abs(pts[n][3] - z) < 0.01)
	w:fire(a.id, nil, "aft", math.pi, 0)
	local _, why = w:fire(a.id, nil, "aft", math.pi, 0)
	check("the next one takes its time", why == "loading" and ShipConfig.weapon("OilCask").reload == 6, why)
end

do -- what the fire costs
	local function lie(id, share, seconds, opt)
		local w, log = world()
		w.heat = function() return 0 end
		local a = w:spawn(id, 0, 0, 0, 100, { owner = "Ann" })
		w:setHelm(a.id, "Ann")
		w:input(a.id, "Ann", 0, 0, opt == "brace")
		w.rain = opt == "wet" and 1 or 0
		run(w, 1)
		local till, at = w.t + seconds, 0
		run(w, seconds + 12, function(t)
			if t < till and t > at then at = t + O.Every; w:scorch(a.id, share, a.state.x, a.state.z) end
		end)
		return 1 - a.damage.health / a.damage.maxHealth, log, a
	end
	local whole, log = lie("Jaeger", 1, 10)
	local part, wet, braced = lie("Jaeger", 0.25, 10), lie("Jaeger", 1, 10, "wet"), lie("Jaeger", 1, 10, "brace")
	check("ten seconds in the fire hurt badly and do not sink her", whole > 0.3 and whole < 0.6, ("%.0f%%"):format(whole * 100))
	check("a quarter of her in it hurts far less", part < whole * 0.4, ("%.0f%%"):format(part * 100))
	check("a wet deck and braced hands both help", wet < whole * 0.7 and braced < whole * 0.8, ("wet %.0f%%, braced %.0f%%"):format(wet * 100, braced * 100))
	check("the crew calls it out once", #(log.scorched or {}) == 1)
	local brush = lie("Skiff", 0.3, 1)
	check("a skiff that brushes it lives", brush < 0.6, ("%.0f%%"):format(brush * 100))
	local long, _, ship = lie("Longship", 1, 60)
	check("staying in it sinks a ship", long >= 1 and ship.damage.sinkingAt ~= nil)
	local w = world()
	local a = w:spawn("Coaster", 0, 0, 0, 100, {})
	run(w, 1)
	check("nonsense does nothing", w:scorch(99, 1, 0, 0) == 0 and w:scorch(a.id, 0 / 0, 0, 0) == 0 and w:scorch(a.id, 0, 0, 0) == 0)
end

do -- whose fire it was
	local w, log = world()
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	local b = w:spawn("Coaster", 0, 260, 0, 100, { owner = "Bob" })
	run(w, 1)
	w:fire(a.id, nil, "aft", math.pi, 0)
	run(w, 3)
	local c = log.splash[1]
	b.state.x, b.state.z = c[1], c[2]
	run(w, 40, function() b.state.x, b.state.z = c[1], c[2] end)
	check("who burns in a cask's oil is its captain's prize", log.sinking and log.sinking[1][1] == b and log.sinking[1][2] == a.id)
end

do -- captains and fire
	for _, wall in { { gap = 44, z = -330, r = 26 }, { gap = 100, z = -420, r = 75 } } do
	local touched, went = 0, 0
	for k = 1, 8 do
		math.randomseed(k)
		local w, _, fields = world()
		local a = w:spawn("WhiteOak", 0, 0, 0, 100, { captain = ShipCaptain.new(w, { casks = 0, home = { x = 0, z = -600, radius = 300 } }) })
		local prey = w:spawn("Longship", (k - 4.5) * 40, -800, 0, 100, { owner = "Ann" })
		prey.still = true
		for i = -2, 2 do table.insert(fields, { x = (k - 4.5) * 12 + i * wall.gap, z = wall.z, r = wall.r }) end
		run(w, 40)
		touched += a.scorchedAt and 1 or 0
		went += a.state.z < -400 and 1 or 0
	end
	check("a captain sails round a wall of fire " .. wall.gap * 4 + wall.r * 2 .. " studs wide and still reaches her prey", touched <= 1 and went >= 7, ("%d of 8 touched it, %d got past"):format(touched, went))
	end

	local n, own, theirs, most = 0, 0, 0, 0
	for k = 1, 8 do
		math.randomseed(k)
		local w, log = world()
		local hunter = w:spawn("Jaeger", 0, 0, 0, 100, { captain = ShipCaptain.new(w) })
		local prey = w:spawn("Longship", 60 - k * 14, 260, 0, 100, { owner = "Ann", stats = { hullHealth = 6 } })
		w:setHelm(prey.id, "Ann")
		local scorch = w.scorch
		w.scorch = function(self, id, share, x, z)
			if id == hunter.id then own += share * O.Every else theirs += share * O.Every end
			return scorch(self, id, share, x, z)
		end
		run(w, 90, function()
			-- she follows the hunter and does not look out for fire: that is where a cask belongs
			local dx, dz = hunter.state.x - prey.state.x, hunter.state.z - prey.state.z
			local turn = (math.atan2(-dx, -dz) - prey.state.yaw + math.pi) % (2 * math.pi) - math.pi
			w:input(prey.id, "Ann", 3, math.clamp(-turn * 2, -1, 1), false)
		end)
		local mine = 0
		for _, f in log.fired or {} do mine += f[2] == "aft" and 1 or 0 end
		n, most = n + mine, math.max(most, mine)
	end
	check("a captain with someone in her wake rolls casks, no more than she has", n >= 8 and most <= 4, n .. " casks in 8 fights")
	check("and her fire burns the other far more than herself", theirs > 2 and theirs > own * 3, ("whole hull in fire: prey %.1f s, hunter %.1f s"):format(theirs, own))
end

print(fails == 0 and "ALL OK" or fails .. " FAILED")
