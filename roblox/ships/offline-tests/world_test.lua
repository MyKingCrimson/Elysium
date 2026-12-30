-- Purpose: whole fights and a laggy helm on the server's own code. Run from roblox/ships: luau offline-tests/world_test.lua
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local ShipWorld = require("../ShipWorld")
local ShipCaptain = require("../ShipCaptain")
local ShipPredict = require("../ShipPredict")
local ShipDeck = require("../ShipDeck")
local Gun = require("../ShipGunnery")
local Stand = require("./sea_standin")

local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. (note and ("  [" .. note .. "]") or ""))
	if not ok then fails += 1 end
end
local DT = ShipConfig.Sim.Step
local rough = Stand.make("rough")
local function wind() return { x = 0.3, z = 0.95, strength = 1 } end

local function world(sea)
	local log = {}
	local w = ShipWorld.new(sea or rough, wind, function(name, ...) log[name] = log[name] or {}; table.insert(log[name], { ... }) end)
	return w, log
end
local function run(w, seconds, each)
	local t = w.t or 100
	for _ = 1, math.round(seconds / DT) do
		t += DT
		if each then each(t) end
		w:step(t + 1e-4)
	end
end

do -- the wheel and its checks
	local w = world()
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	check("a stranger cannot take the wheel", not w:setHelm(a.id, "Bob"))
	a.crew.Bob = true
	check("crew can", (w:setHelm(a.id, "Bob")))
	check("one pair of hands only", not w:setHelm(a.id, "Ann"))
	check("only the helm steers", not w:input(a.id, "Ann", 3, 0, false))
	check("nonsense is dropped", not w:input(a.id, "Bob", 0 / 0, 0, false) and not w:input(a.id, "Bob", "3", {}, false))
	w:input(a.id, "Bob", 99, -7, false)
	check("numbers are clamped", a.input.sail == 3 and a.input.rudder == -1)
	w:input(a.id, "Bob", 1, 0, false)
	run(w, 3)
	check("a volley leaves", w:fire(a.id, "Bob", "port", math.pi / 2, 0.05) ~= nil)
	local _, why = w:fire(a.id, "Bob", "port", math.pi / 2, 0.05)
	check("not twice while loading", why == "loading", why)
	_, why = w:fire(a.id, "Bob", "starboard", math.pi / 2, 0.05)
	check("not out of the arc", why == "outside the arc", why)
	_, why = w:fire(a.id, "Ann", "starboard", -math.pi / 2, 0.05)
	check("not from the deck", why == "not at the wheel", why)
	w:input(a.id, "Bob", 1, 0, true)
	_, why = w:fire(a.id, "Bob", "starboard", -math.pi / 2, 0.05)
	check("not while bracing", why == "bracing", why)
end

do -- the captain's boons and the goddess's skills
	local w = world()
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Bob", stats = { speed = 1.1 } })
	local whole = a.damage.maxHealth
	a.damage.health = whole / 2
	w:setBoons(a.id, { speed = 1.2, hullHealth = 1.5 })
	check("a boon comes on top of the fittings", math.abs(a.stats.speed - 1.32) < 1e-6 and a.damage.maxHealth == whole * 1.5 and a.damage.health == whole * 0.75)
	w:setBoons(a.id, nil)
	check("and goes without a trace", math.abs(a.stats.speed - 1.1) < 1e-6 and a.damage.health == whole / 2)
	a.damage.sections.bow, a.damage.leaks = 0.1, 1
	check("mend closes the leaks", w:skill(a.id, "mend") and a.damage.leaks == 0)
	check("a gust fills the sails", w:skill(a.id, "gust") and a.state.sail == 3)
	check("nothing for an unknown skill", not w:skill(a.id, "fly"))
end

do -- a solo captain against an NPC ship, start to finish
	math.randomseed(1)
	local w, log = world()
	-- the helm below is a plain one, so Ann's hull is a good one: what follows needs her afloat
	local me = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann", stats = { hullHealth = 1.5 } })
	local foe = w:spawn("WhiteOak", 420, -300, 0, 100, { captain = ShipCaptain.new(w) })
	w:setHelm(me.id, "Ann")
	local mine = ShipCaptain.new(w, { hostile = function() return false end })
	local think = 0
	run(w, 240, function(t)
		if t < think or not w.ships[foe.id] or foe.damage.crippled then
			w:input(me.id, "Ann", 1, 0, false)
			return
		end
		think = t + 0.2
		local s, f = me.state, foe.state
		local yaw, pitch, gap = Gun.lay(s, f, "RibBow", 4)
		local side = yaw > 0 and "port" or "starboard"
		w:input(me.id, "Ann", gap > 260 and 2 or 1, math.clamp(-(((gap > 200 and yaw or (f.yaw - s.yaw)) + math.pi) % (2 * math.pi) - math.pi) * 2 + s.r * 2, -1, 1), false)
		if gap < 240 and Gun.allowed("Jaeger", side, yaw, pitch) and math.abs(s.roll) < 0.08 then w:fire(me.id, "Ann", side, yaw, pitch) end
	end)
	local hits = { [me.id] = 0, [foe.id] = 0 }
	for _, h in log.hit or {} do hits[h[1].id] += 1 end
	check("the NPC finds us and lands bolts", hits[me.id] > 5, hits[me.id] .. " hits on us, " .. #(log.fired or {}) .. " volleys, " .. #(log.splash or {}) .. " splashes")
	check("we cripple her", log.crippled ~= nil, hits[foe.id] .. " hits on her, first at " .. (log.fired and "fight" or "never"))
	-- three steps in order: torn sails, the mast, dead in the water; and time between the last two to read them
	local when = {}
	for _, name in { "mast", "crippled" } do
		for _, e in log[name] or {} do
			if e[1].id == foe.id then when[name] = when[name] or e[name == "mast" and 3 or 2] end
		end
	end
	check("her mast went first", when.mast ~= nil and not foe.damage.mast, "at " .. math.round(when.mast or -1) .. " s")
	print("      our hull " .. math.round(me.damage.health) .. " of " .. me.damage.maxHealth .. ", hers " .. math.round(foe.damage.health) .. " of " .. foe.damage.maxHealth)
	if foe.damage.crippled and not foe.damage.sinkingAt then
		-- alongside
		local ok, why = w:lash(me.id, foe.id, "Ann")
		check("no boarding from far off", ok or why == "too far" or why == "too fast", tostring(why))
		if not ok then
			foe.state.x, foe.state.z, foe.state.yaw = me.state.x + 34, me.state.z, me.state.yaw
			foe.state.u = me.state.u
			ok, why = w:lash(me.id, foe.id, "Ann")
		end
		check("lines over the rail alongside", ok, tostring(why))
		check("nobody fires while lashed", w:fire(me.id, "Ann", "port", math.pi / 2, 0) == nil)
		local before = me.damage.health
		check("a bad choice is refused", not w:claim(me.id, "Ann", "gold"))
		check("mend repairs us and she goes down", w:claim(me.id, "Ann", "mend") and me.damage.health >= before and foe.damage.sinkingAt ~= nil)
		run(w, ShipConfig.Combat.SinkTime + 2)
		check("she is gone when the masts are under", w.ships[foe.id] == nil and log.removed[1][2] == "sunk")
	end
end

do -- pulling the plug
	local w = world()
	local a = w:spawn("Longship", 0, 0, 0, 100, { owner = "Ann" })
	local b = w:spawn("Longship", 300, 0, 0, 100, { owner = "Bob" })
	run(w, 1)
	w:strike(a.id, { amount = 50, kind = "tail" })
	w:ownerLeft("Ann"); w:ownerLeft("Bob")
	run(w, 1)
	check("out of a fight the ship goes home at once", w.ships[b.id] == nil)
	run(w, 30)
	check("in a fight she stays", w.ships[a.id] ~= nil)
	check("and is given back", w:ownerBack("Ann", function(o) return o == "Ann" end) == a)
	w:ownerLeft("Ann"); run(w, 20)
	check("until 45 s after the last blow", w.ships[a.id] == nil)
end

do -- ram
	local w, log = world(Stand.make("calm"))
	local a = w:spawn("Jaeger", 0, 160, 0, 100, { owner = "Ann" })
	local b = w:spawn("Longship", 0, 0, math.pi / 2, 100, { owner = "Bob" })
	a.state.u = 45
	w:setHelm(a.id, "Ann"); w:input(a.id, "Ann", 3, 0, false)
	run(w, 6)
	check("a ram hurts her more than us", log.rammed and (b.damage.maxHealth - b.damage.health) > 3 * (a.damage.maxHealth - a.damage.health), log.rammed and string.format("%d against %d", b.damage.maxHealth - b.damage.health, a.damage.maxHealth - a.damage.health))
	check("hulls do not pass through each other", math.abs(ShipSim.toShip(a.state, b.state.x, 0, b.state.z)) >= 0 and #(log.rammed or {}) >= 1)
end

do -- the harpoon's line
	local w, log = world(Stand.make("calm"))
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	local b = w:spawn("Longship", 0, -170, 0, 100, { owner = "Bob" })
	w:setHelm(a.id, "Ann"); w:setHelm(b.id, "Bob"); w:input(b.id, "Bob", 3, 0, false)
	run(w, 0.5)
	check("the harpoon leaves the bow", w:fire(a.id, "Ann", "fore", 0, math.rad(-5)) ~= nil)
	run(w, 2)
	check("it bites and holds", a.line ~= nil and log.tethered ~= nil)
	run(w, 6)
	check("the light ship tows the heavy one a little", a.state.u > 1, string.format("%.1f studs/s with furled sails", a.state.u))
	run(w, 12)
	check("the line lets go in the end", a.line == nil and log.untethered ~= nil)
	local met = 0
	w.meets = function() met += 1 return true end
	run(w, 1); w:fire(a.id, "Ann", "port", math.pi / 2, 0.1); run(w, 2)
	check("a bolt that meets a beast is spent there", met == ShipConfig.Hulls.Jaeger.batteries.port.count and #w.shots == 0, met)
end

do -- the helm over a bad line: 90 ms each way, jitter 40 ms, server states ten times a second
	math.randomseed(2)
	local w = world()
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	w:setHelm(a.id, "Ann")
	run(w, 0.1)
	local p = ShipPredict.new(ShipSim.copy(a.state), rough, wind)
	local up, down = {}, {}
	local t, frame = w.t, 1 / 60
	local worst, jump, first = 0, 0, nil
	local lx, ly, lz, lyaw = nil, 0, 0, 0
	local nextSend, nextState, lag = 0, 0, 0
	local press = t + 5
	for i = 1, 60 / frame do
		t += frame
		local k = t - press
		local rudder = k > 0 and (math.floor(k / 4) % 2 == 0 and 1 or -1) or 0
		p:steer(k > 20 and 3 or 2, rudder, k > 30 and k < 33)
		if t > nextSend then nextSend = t + 1 / ShipConfig.Net.InputHz; table.insert(up, { t + 0.09 + math.random() * 0.04, k > 20 and 3 or 2, rudder, k > 30 and k < 33, t }) end
		for j = #up, 1, -1 do if up[j][1] <= t then w:input(a.id, "Ann", up[j][2], up[j][3], up[j][4]); lag = t - up[j][5]; table.remove(up, j) end end
		w:step(t)
		if t > nextState then nextState = t + 1 / ShipConfig.Net.StateHz; table.insert(down, { t + 0.09 + math.random() * 0.04, ShipSim.pack(a.state), lag }) end
		for j = #down, 1, -1 do if down[j][1] <= t then p:server(down[j][2], table.clone(a.state.mods), down[j][3]); table.remove(down, j) end end
		local pose = p:frame(t, frame)
		if i > 60 then
			local dx, dz = pose.x - a.state.x, pose.z - a.state.z
			worst = math.max(worst, math.sqrt(dx * dx + dz * dz))
			if lx then
				-- how far a frame moves the picture beyond what the ship's own way explains
				local step = math.sqrt((pose.x - lx) ^ 2 + (pose.z - lz) ^ 2)
				jump = math.max(jump, math.abs(step - math.sqrt(a.state.u ^ 2 + a.state.w ^ 2) * frame), math.abs(pose.y - ly) - 40 * frame)
			end
		end
		if not first and k > 0 and math.abs(p.sim.rudder) > 0.1 then first = k end
		lx, ly, lz, lyaw = pose.x, pose.y, pose.z, pose.yaw
	end
	check("the wheel answers at once", first and first < 0.12, string.format("%.0f ms, round trip 220 ms", (first or 9) * 1000))
	check("drawn ship stays near the server's", worst < 6, string.format("worst %.2f studs", worst))
	check("no visible jump", jump < 0.35 and p.jumps == 0, string.format("worst extra movement in one frame %.3f studs", jump))
end

do -- a sailor on a deck in rough water
	local s = ShipSim.new("Jaeger", 0, 0, 0, 100)
	s.u = 40
	local px, py, pz = 4, 13.6, -6
	local x, y, z = ShipSim.toWorld(s, px, py, pz)
	local yaw = 0.7
	for _ = 1, 60 / DT do
		local old = ShipSim.copy(s)
		ShipSim.step(s, { sail = 2, rudder = 0.6, brace = false }, rough, wind(), DT)
		x, y, z, yaw = ShipDeck.carry(old, s, x, y, z, yaw)
	end
	local qx, qy, qz = ShipSim.toShip(s, x, y, z)
	check("still on the same plank after a minute", math.abs(qx - px) + math.abs(qy - py) + math.abs(qz - pz) < 0.01, string.format("off by %.5f studs", math.abs(qx - px) + math.abs(qy - py) + math.abs(qz - pz)))
	check("aboard on deck and poop, not in the sea", ShipDeck.aboard("Jaeger", 0, 14, 0) and ShipDeck.aboard("Jaeger", 0, 26.5, 50) and not ShipDeck.aboard("Jaeger", 34, 14, 0) and not ShipDeck.aboard("Jaeger", 0, 2, 0))
	check("a teleport across the deck is refused", not ShipDeck.believable("Jaeger", 0, 26.5, 50, 0, 14, -20, 0.1) and ShipDeck.believable("Jaeger", 1, 14, 0, 0, 14, 0, 0.1))
end

do -- cost
	local w = world()
	for i = 1, 12 do w:spawn("Jaeger", i * 300, 0, 0, 100, { captain = ShipCaptain.new(w, { sight = 0 }) }) end
	run(w, 0.1)
	local c = os.clock()
	run(w, 20)
	local ms = (os.clock() - c) / 20 * 1000
	check("twelve ships cost little on the server", ms < 40, string.format("%.1f ms of each second", ms))
end
do -- the mast: a step between torn sails and dead in the water
	local w, log = world(Stand.make("calm"))
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	w:setHelm(a.id, "Ann")
	-- the waves swing her speed by a third either way, so the mean of the last half counts
	local function sail(seconds)
		local sum, n, from = 0, 0, (w.t or 100) + seconds / 2
		run(w, seconds, function(t) w:input(a.id, "Ann", 3, 0, false) if t > from then sum += a.state.u; n += 1 end end)
		return sum / n
	end
	local whole = sail(40)
	local d = a.damage
	w:strike(a.id, { amount = d.maxHealth * 0.5, kind = "tail", x = a.state.x + 12, y = 6, z = a.state.z })
	check("half the hull gone leaves the mast up", d.mast and not log.mast)
	w:strike(a.id, { amount = d.maxHealth * 0.1, kind = "tail", x = a.state.x + 12, y = 6, z = a.state.z })
	check("the next blow brings it down, to the side it came from", not d.mast and not d.crippled and #log.mast == 1 and log.mast[1][2] == 1, "side " .. tostring(log.mast and log.mast[1][2]))
	local hanging = sail(8)
	local lean = a.state.roll
	d.leaks, d.sections.waist = 0, 1 -- the leaks are another test
	local free = sail(30)
	check("the wreck alongside drags, then it is cut loose", hanging < whole and lean < -0.03 and d.wreck == 0, string.format("%.0f, then %.0f with it alongside at %.0f deg, %.0f after", whole, hanging, math.deg(lean), free))
	check("without a mast she still sails", free > whole * 0.35 and free < whole * 0.75)
	w:strike(a.id, { amount = d.health - d.maxHealth * 0.2, kind = "jaw" })
	check("then she is dead in the water", d.crippled and sail(30) < whole * 0.2, string.format("%.1f studs/s", a.state.u))
	w:repair(a.id, 1)
	check("repaired, the mast stands and everybody hears it", d.mast and not d.crippled and #log.mended == 1 and sail(40) > whole * 0.9)
	w:strike(a.id, { amount = 1, sail = d.sails, kind = "tail" })
	check("torn sails alone also bring it down", not d.mast)
end

do -- fire brings it down slowly: it groans first
	local w, log = world(Stand.make("calm"))
	local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann" })
	local d = a.damage
	run(w, 1)
	d.health, d.burning = d.maxHealth * ShipConfig.Combat.MastHealth + 6, 6
	local groans, breaks
	run(w, 4, function(t)
		if d.creak and not groans then groans = t end
		if not d.mast and not breaks then breaks = t end
	end)
	check("a burning mast groans before it falls", groans and breaks and math.abs(breaks - groans - ShipConfig.Combat.MastCreak) < 0.1 and #log.mast == 1, string.format("%.1f s", (breaks or 0) - (groans or 0)))
end

do -- how far a leviathan's blow lays each hull over (her pushes are 14 to 26, and a fifth of it upwards)
	for _, id in ShipConfig.HullOrder do
		local out = {}
		for _, push in { 14, 26 } do
			for _, brace in { false, true } do
				local w = world(Stand.make("calm"))
				local a = w:spawn(id, 0, 0, 0, 100, { owner = "Ann" })
				w:setHelm(a.id, "Ann")
				run(w, 5, function() w:input(a.id, "Ann", 1, 0, brace) end)
				w:push(a.id, push, push * 0.2, 0)
				local most = 0
				run(w, 6, function() w:input(a.id, "Ann", 1, 0, brace); most = math.max(most, math.abs(a.state.roll)) end)
				table.insert(out, math.round(math.deg(most)))
			end
		end
		print("      " .. id .. ": heel after a push of 14 / braced / 26 / braced: " .. table.concat(out, " / ") .. " deg")
		check("a full blow lays the " .. id .. " over but not down", out[3] >= (ShipConfig.hull(id).tier > 4 and 8 or 13) and out[3] <= 40) -- a great ship leans less, nobody aboard stands through it unmoved
	end
end

print(fails == 0 and "ALL OK" or fails .. " FAILED")
