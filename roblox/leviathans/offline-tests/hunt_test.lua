-- Purpose: whole hunts, all five questions, the shelf, the carcass and the favour on the server's own code.
-- Run from roblox/leviathans: luau offline-tests/hunt_test.lua
local Config = require("../LeviathanConfig")
local Data = require("../LeviathanData")
local Hunt = require("../LeviathanHunt")
local Favour = require("../SeaFavour")
local Realms = require("../LeviathanRealms")
local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. (note and ("  [" .. tostring(note) .. "]") or ""))
	if not ok then fails += 1 end
end

-- a flat test sea: deep where x > -2000, shelf beyond
local function world()
	local w = { ships = {}, log = {}, waves = 0, most = 0, tide = "high", hurt = 0 }
	w.ctx = {
		height = function() return 0 end,
		deepness = function(x) return math.clamp((x + 2000) / 800, 0, 1) end,
		tide = function() return w.tide end,
		ship = function(id) local s = w.ships[id]; if not s then return nil, "gone" end; if s.sunk then return nil, "sunk" end; return s end,
		near = function(x, z, r) local o = {} for _, s in w.ships do if (s.x - x) ^ 2 + (s.z - z) ^ 2 <= r * r then table.insert(o, s) end end return o end,
		strike = function(id, hit) assert(hit.amount == hit.amount and hit.amount > 0); w.hurt += hit.amount; w.ships[id].hp -= hit.amount end,
		push = function(_, x, y, z) assert(x == x and y == y and z == z) end, hold = function() end,
		disturb = function(rec) assert(rec.t1 > rec.t0 and rec.radius > 0); w.waves += 1; w.most = math.max(w.most, w.waves); return w.waves end, calm = function() end,
		emit = function(name, _, ...) w.log[name] = w.log[name] or {}; table.insert(w.log[name], { ... }) end,
	}
	return w
end
local function ship(w, id, o)
	local s = { id = id, x = 0, z = 0, yaw = 0, speed = 30, noise = 0.65, hp = 1800 }
	for k, v in o or {} do s[k] = v end
	w.ships[id] = s
	return s
end
local function play(h, w, seconds, each)
	local t0 = h.t
	while h.t < t0 + seconds and not h.over do
		local t = h.t + 0.1
		for _, s in w.ships do s.x -= math.sin(s.yaw) * s.speed * 0.1; s.z -= math.cos(s.yaw) * s.speed * 0.1 end
		if each then each(t, h) end
		h:step(t)
	end
end
local function turnTo(s, yaw, rate) local d = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi; s.yaw += math.clamp(d, -rate * 0.1, rate * 0.1) end

for _, id in Data.Order do -- data
	local k = Data.Kinds[id]
	local hearts, seen = 0, {}
	for _, z in k.zones do if z.heart then hearts += 1 end; assert(not seen[z.id], z.id); seen[z.id] = true end
	check(id .. ": one heart, own region, gift known", hearts == 1 and Data.ofRegion(k.region) == k and Favour.Boons[k.gift] and Favour.Boons[k.gift].gift == id)
end

-- each question: the right answer lets go, sailing on does not
local good = {
	Kishar = function(_, h) if h.stage == "measure" then h:give() end end,
	Lotan = function(_, h) local s = h.seen; if h.stage == "measure" then turnTo(s, math.atan2(-(h.x - s.x), -(h.z - s.z)), 0.3) end end,
	Shaqum = function(_, h) if h.stage == "measure" then h.seen.noise, h.seen.speed = 0.4, 18 end end,
	Nuru = function(_, h) local s = h.seen; if h.stage == "measure" then turnTo(s, math.pi, 0.3) end end,
	Labbu = function(_, h) local s = h.seen; if h.stage == "measure" then turnTo(s, math.pi, 0.3) end end,
}
for _, id in Data.Order do
	local w = world(); local h = Hunt.new(w.ctx, id, ship(w, 1), 100, 7)
	play(h, w, 200, good[id])
	check(id .. ": the right answer and she lets go", h.over == "letgo", h.over or h.stage)
	w = world(); h = Hunt.new(w.ctx, id, ship(w, 1), 100, 7)
	play(h, w, 125)
	check(id .. ": sailing on as if nothing happened brings the hunt", h.over == nil and h.stage == "hunt", h.over or h.stage)
end

do -- noise shortens the shadow
	local function shadow(noise) local w = world(); local h = Hunt.new(w.ctx, "Lotan", ship(w, 1, { noise = noise }), 0, 3); play(h, w, 200, function(t, hh) if hh.stage == "measure" and not w.at then w.at = t end end); return w.at end
	local loud, soft = shadow(0.9), shadow(0.4)
	check("a loud ship is found sooner", loud < soft - 10, ("%.0f s against %.0f s"):format(loud, soft))
end

for _, id in Data.Order do -- a whole fight: one Jaeger, middling aim, lines, then the heart
	local w = world(); local s = ship(w, 1, { speed = 26, hp = 1e9 }); local h = Hunt.new(w.ctx, id, s, 100, 11)
	h:step(100.1); h:force("hunt")
	local order = {}
	for _, z in h.order do table.insert(order, z) end
	local n, worst, started = 0, 0, h.t
	play(h, w, 1500, function(t, hh)
		s.yaw += 0.008
		n += 1
		for _, z in hh:zones() do assert(z.x == z.x and z.y == z.y and z.z == z.z) end
		worst = math.max(worst, math.sqrt((hh.x - s.x) ^ 2 + (hh.z - s.z) ^ 2))
		if n % 130 < 90 then hh:pull() end
		if n % 10 == 0 then -- about 30 a second on whatever is open, outer parts first
			for _, z in order do if hh:open(z) then hh:hit(z, 30, "bolt"); break end end
		end
		if hh.stage == "carcass" then hh.over = "x" end
	end)
	check(id .. ": can be killed by one good ship", h.stage == "carcass", ("%.1f min, %d blows, %d damage dealt to a circling ship, never more than %d studs off, %d waves"):format((h.t - started) / 60, #(w.log.blow or {}), w.hurt, worst, w.most))
	check(id .. ": every blow is told before it lands", #(w.log.windup or {}) >= #(w.log.blow or {}))
end

do -- a dodge works: the place is fixed when the blow is told
	local function hurt(dodge)
		local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 40 }); local h = Hunt.new(w.ctx, "Lotan", s, 0, 5); h:step(0.1); h:force("hunt")
		play(h, w, 240, function(_, hh) if dodge then s.speed += math.clamp((hh.blow and 6 or 50) - s.speed, -2.5, 2.5); s.yaw += hh.blow and 0.03 or 0 end end)
		return w.hurt
	end
	local still, moving = hurt(false), hurt(true)
	check("turning and shortening sail avoids much of it", moving < still * 0.7, ("%d against %d"):format(moving, still))
end

do -- burning oil
	local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 45 }); local h = Hunt.new(w.ctx, "Lotan", s, 0, 5); h:step(0.1); h:force("hunt"); play(h, w, 20); h:lure(h.x, h.z, 30); w.hurt = 0; play(h, w, 28)
	check("oil on the water keeps her busy", w.hurt == 0 and #w.log.windup > 3, w.hurt)
end

do -- shut heart, broken limb, nonsense amounts
	local w = world(); local h = Hunt.new(w.ctx, "Lotan", ship(w, 1), 0, 5); h:step(0.1); h:force("hunt")
	for _ = 1, 400 do h:hit("heart", 4000, "bolt") end
	check("a shut heart never dies", h.stage == "hunt" and h.zone.heart.hp >= 1)
	check("nonsense hits do nothing", h:hit("heart", 0 / 0, "bolt") == 0 and h:hit("heart", -5, "bolt") == 0 and h:hit("nothing", 50, "bolt") == 0)
	local _, r = h:hit("limb1R", 300, "bolt"); check("a limb breaks", r == "broke"); local a, r2 = h:hit("limb1R", 300, "bolt"); check("and only once", r2 == "broken" and a == 0)
end
do -- firing first
	local w = world(); local h = Hunt.new(w.ctx, "Shaqum", ship(w, 1), 0, 5); play(h, w, 40); local was = h.stage; h:hit("feeler3", 34, "bolt")
	check("firing first starts the hunt", was == "shadow" and h.stage == "hunt")
end
do -- the shelf
	local w = world(); local s = ship(w, 1, { x = -1700, yaw = math.pi / 2, speed = 40 }); local h = Hunt.new(w.ctx, "Lotan", s, 0, 5); h:step(0.1); h:force("hunt"); local far = 0
	play(h, w, 60, function() if s.x < -2300 then s.speed = 0 end; far = math.min(far, h.x) end)
	check("she does not follow onto the shelf", far > -1960 and not h.over, math.floor(far)); w.tide = "ebb"; play(h, w, 1); check("the tide turns and she gives up", h.over == "escaped")
	w = world(); h = Hunt.new(w.ctx, "Kishar", ship(w, 1, { x = -2400, speed = 0 }), 0, 5); play(h, w, 400); check("or after four minutes", h.over == "escaped", h.t)
end
do -- taken, gone
	local w = world(); local s = ship(w, 1); local h = Hunt.new(w.ctx, "Nuru", s, 0, 5); play(h, w, 5); s.sunk = true; play(h, w, 1); check("a sunk ship is taken", h.over == "taken")
	w = world(); ship(w, 1); h = Hunt.new(w.ctx, "Nuru", w.ships[1], 0, 5); w.ships[1] = nil; play(h, w, 1); check("a ship that left is lost, not taken", h.over == "lost")
end
do -- the rite
	local w = world(); local h = Hunt.new(w.ctx, "Kishar", ship(w, 1), 0, 5); check("nothing to cut on a living one", h:cut("a") == nil and not h:words("a") and not h:heart("sea")); h:force("carcass")
	check("words before the first cut", h:words("a") and not h:words("b")); local waste = 0
	for _ = 1, 12 do local n, w2 = h:cut("a"); if n and w2 then waste += 1 end end
	check("eight shares, three of them waste", h.cuts == 8 and waste == 3); check("one heart, one choice", h:heart("sea") and not h:heart("house")); h:step(0.2); check("then the sea closes", h.over == "slain")
	h = Hunt.new(w.ctx, "Kishar", w.ships[1], 0, 5); h:force("carcass"); h:cut("a"); check("no words after a cut", not h:words("a")); play(h, w, 481); check("eight minutes, then she sinks", h.over == "slain" and h.t < 482, h.t)
end
do -- favour
	local s = Favour.new(); check("everyone begins unmet", Favour.tierInfo(s) == "Unmet"); check("no boon yet", not Favour.carry(s, "follow", true))
	Favour.deed(s, "letgo"); check("one leviathan met and left alive: not refused", Favour.tierInfo(s) == "Not refused", s.p)
	check("no boon before her blessing", Favour.owed(s) and not Favour.carry(s, "follow", true)); check("she names what she gives", #Favour.bless(s) == 6 and not Favour.owed(s))
	check("carry", Favour.carry(s, "follow", true) and Favour.get(s).speed == 1.06)
	for _, d in { "slain", "words", "heart" } do Favour.deed(s, d) end; check("a rite with the heart given back: acknowledged", Favour.tierInfo(s) == "Acknowledged", s.p); check("a new step, a new blessing", Favour.owed(s) and #Favour.bless(s) > 0)
	Favour.carry(s, "tight", true); Favour.carry(s, "climb", true); check("three quiet boons at most", not Favour.carry(s, "berth", true)); check("skills count apart", Favour.carry(s, "mend", true) and Favour.carry(s, "breath", true) and not Favour.carry(s, "blue", true))
	check("no gift without the heart", not Favour.carry(s, "thunder", true)); Favour.giveGift(s, "thunder"); check("gift", Favour.carry(s, "thunder", true))
	local back = Favour.clean(s); check("saves and loads the same", back.p == s.p and #back.on == #s.on and back.g.thunder)
	check("offerings once in twenty minutes", Favour.deed(s, "offering", 5000) == 15 and Favour.deed(s, "offering", 5100) == 0)
	local names = 0; for i = 1, 9 do names += Favour.deed(s, "name_returned", 90000 + i) end; check("six returned names an hour count", names == 60 and Favour.deed(s, "name_returned", 94000) == 10, names)
	Favour.add(s, -70); Favour.add(s, -900); check("what falls out of reach is laid down, the gift stays", #s.on == 1 and s.on[1] == "thunder", table.concat(s.on, ","))
	local bad = Favour.clean({ p = 0 / 0, on = { "ninth", 4, "zzz" }, g = { follow = true, thunder = 1 }, s = { storm = "x" }, r = 3, m = 9 }); check("bad saves are cleaned", bad.p == 0 and #bad.on == 0 and bad.g.thunder and not bad.g.follow and bad.m == nil)
end
do -- realms: apart from each other, hearts inside, lanes between
	for i, id in Realms.Order do
		local r = Realms.List[id]
		for _, h in r.hearts do assert(Realms.inside(id, h[1], h[2]) > 0, id) end
		for j = i + 1, #Realms.Order do
			local lane, other = math.huge, Realms.Order[j]
			for _, w in r.waters do for k = 0, 20 do local x, z = w[1] + (w[3] - w[1]) * k / 20, w[2] + (w[4] - w[2]) * k / 20; lane = math.min(lane, -Realms.inside(other, x, z) - w[5]) end end
			assert(lane > 1200, id .. Realms.Order[j] .. lane)
		end
	end
	check("five realms, an open lane between any two", Realms.at(-17000, 1900) == "Kishar" and Realms.at(0, 0) == nil and Realms.heart("Labbu", 25600, -2400) and not Realms.heart("Lotan", -23800, 4600))
	local near = math.huge
	for _, id in Realms.Order do for _, w in Realms.List[id].waters do for k = 0, 40 do near = math.min(near, -Realms.sovereign(w[1] + (w[3] - w[1]) * k / 40, w[2] + (w[4] - w[2]) * k / 40) - w[5]) end end; local h = Realms.List[id].hold; assert(Realms.sovereign(h[1], h[2]) < 0, id) end
	check("the sea around StormWall is his: no realm and no guarded place in it", near > 1200 and Realms.sovereign(-17223, -5500) > 0 and Realms.sovereign(-13173, -6282) < 0, near)
	local P = Realms.Passage
	for x = -40000, 40000, 250 do
		local best, was, z = 0, -1, -14000
		local function at(z_) return Realms.passage(x, z_) end
		while true do -- a ship at her best speed, straight north, as long as the sea lets her
			local _, _, push = at(z); if push * P.Over >= 1 then break end
			assert(push >= was - 1e-9, "the push only grows"); was = push; z = z - 20; assert(z > -23000, "a way through at " .. x)
		end
		local ice, veil, _, dx, dz = at(z); assert(ice == 1 and veil == 1, "sees out at " .. x .. " " .. veil); assert(dz > .9 and math.abs(dx * dx + dz * dz - 1) < 1e-9); best = z
	end
	local ice, veil, push = Realms.passage(0, -15000); check("the northern passage: no way through or round, the veil shut before the ship stops, calm near the coast", ice == 0 and veil == 0 and push == 0)
	for _, id in Realms.Order do if id ~= "Shaqum" then for _, w in Realms.List[id].waters do local _, _, a = Realms.passage(w[1], w[2] - w[5]); assert(a == 0, id) end end end
	local w = world(); w.ctx.sovereign = function(_, z) return z - 0 end; local h = Hunt.new(w.ctx, "Lotan", ship(w, 1, { hp = 1e9, z = -900, speed = 0 }), 0, 5); h:step(0.1); h:force("hunt"); play(h, w, 20); assert(h.over == nil); assert(h.z <= 0, h.z)
	w.ships[1].z = 40; play(h, w, 12); check("she yields when the ship reaches his water, and does not enter it", h.over == "yielded" and h.z <= 0, h.z)
end
do -- past her border she turns back; a hunt begun in the open sea has no border
	local function flee(inside) local w = world(); w.ctx.realm = function(_, _, z) return z + (inside and 500 or -500) end; local h = Hunt.new(w.ctx, "Lotan", ship(w, 1, { hp = 1e9, speed = 46 }), 0, 5); h:step(0.1); h:force("hunt"); play(h, w, 200); return h end
	local h = flee(true); check("over the border and away: she turns back", h.over == "escaped", ("%.0f s"):format(h.t)); check("in the open sea she keeps coming", flee(false).over == nil)
end
do -- what each of them gives
	local n = {}; for _, b in Favour.List do if b.whose then n[b.whose] = (n[b.whose] or "") .. b.kind .. " " end end
	for _, id in Data.Order do check(id .. " gives a leave, a trophy and a gift", n[id] == "leave trophy gift ", n[id]) end
	local s = Favour.new(); check("nothing before a hunt", not Favour.carry(s, "runner", true)); check("let go: her leave, without the goddess", Favour.earn(s, "Lotan", "letgo") == "Storm runner" and Favour.earn(s, "Lotan", "letgo") == nil and Favour.carry(s, "runner", true))
	check("stronger in her waters", Favour.get(s).speed == 1.04 and math.abs(Favour.get(s, "Lotan").speed - 1.04 * 1.08) < 1e-6 and Favour.get(s, "Kishar").speed == 1.04)
	Favour.earn(s, "Kishar", "letgo"); check("one leave at a time", not Favour.carry(s, "firm", true))
	check("killed: her leave is gone, the trophy is there", Favour.earn(s, "Lotan", "slain") == "Thunder hand" and #s.on == 0 and Favour.carry(s, "hand", true) and Favour.carry(s, "firm", true) and not Favour.carry(s, "runner", true))
	local back = Favour.clean(s); check("saved and loaded", back.g.hand and back.g.firm and not back.g.runner and #back.on == 2); check("the goddess does not name them", #Favour.bless(s) == 0)
end
do -- what a blow touches: every blow of every one against ships and swimmers round the told place
	local Hitbox = require("../LeviathanHitbox")
	local function strike(id, a, dx, dz, who) -- one blow told on a ship at rest 700 ahead of her; the victim lies dx, dz from the place
		local w = world(); local s = ship(w, 1, { x = 4000, speed = 0, hp = 1e9, length = 110, beam = 26 })
		local h = Hunt.new(w.ctx, id, s, 0, 5); h:step(0.1); h:force("hunt"); h.nextBlow = 1e9
		local own = a.id == "drink" or a.id == "stones"
		h.x, h.z = s.x, s.z + (own and 0 or 700)
		local shape = { id = a.id, x = s.x, z = s.z, ax = 0, az = -1, yaw = 0, hx = h.x, hz = h.z, turn = h.yaw }
		h.blow = { def = a, x = s.x, z = s.z, at = h.t + 1, shape = shape, sx = h.x, sz = h.z, syaw = h.yaw }
		local hits, most, wounds, deep, shoved = 0, 0, 0, 0, 0
		w.ctx.strike = function(_, hit) hits += 1; most = math.max(most, hit.amount) end
		w.ctx.wound = function(key, amount, x, y, z) assert(amount >= 0 and amount <= Config.Contact.BodyMost and x == x and y == y and z == z); if key == "deep" then deep += 1 elseif amount > 0 then wounds += 1 else shoved += 1 end end
		if who then
			w.ships[1].x += 20000; w.ctx.ship = function() return s end
			w.ctx.bodies = function() return { { key = "swimmer", x = 4000 + dx, y = -2, z = s.z + dz }, { key = "deep", x = 4000 + dx, y = -900, z = s.z + dz } } end
		else
			s.x += dx; s.z += dz
		end
		local t = h.t
		while h.t < t + 3 do
			if own then h.x, h.z = shape.x, shape.z end
			h:step(h.t + 0.1)
		end
		return hits, most, wounds, deep, shoved
	end
	do -- the body that lives: same ram, its own boxes; and never told while she is still on her way up
		Hitbox.Live.Lotan = true
		local ram for _, a in Data.Kinds.Lotan.attacks do ram = a.id == "ram" and a or ram end
		local n, most = strike("Lotan", ram, 0, 0); local _, _, wounds, deep = strike("Lotan", ram, 0, 0, true); local off = strike("Lotan", ram, ram.reach * 1.1 + 330, 0)
		check("Lotan alive, ram: one hit on the place, one wound, none beside or below", n == 1 and wounds == 1 and deep == 0 and off == 0, ("%d, %d, %d, %d"):format(n, wounds, deep, off))
		local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 20 }); local h = Hunt.new(w.ctx, "Lotan", s, 0, 5); h:step(0.1); h:force("measure"); local up, least, told, before = h.t, 1e9, 0, w.ctx.emit
		w.ctx.emit = function(e, hh, what, ...) if e == "windup" and what == "ram" then told += 1; least = math.min(least, hh.t - up); up = hh.t + 3.4 end return before(e, hh, what, ...) end
		h:force("hunt"); for _ = 1, 3000 do if h.over then break end h:step(h.t + 0.1) end
		check("Lotan alive: the ram waits until she is up again", told > 1 and least >= Config.Living.Up - 0.2, ("%d rams, least wait %.1f s"):format(told, least))
		for _, a in Data.Kinds.Lotan.attacks do if a.id ~= "ram" then
			local n1 = strike("Lotan", a, 0, 0); local rest, _, w1, d1 = strike("Lotan", a, a.id == "coil" and 60 or 0, 0, true); local o1 = strike("Lotan", a, a.reach * 1.1 + 330, 0)
			check("Lotan alive, " .. a.id .. ": one hit on the place, one wound, none beside or below", n1 == 1 and w1 == 1 and d1 == 0 and o1 == 0, ("%d, %d, %d, %d"):format(n1, w1, d1, o1))
		end end
		do
			local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 20 }); local h = Hunt.new(w.ctx, "Lotan", s, 0, 9); h:step(0.1); h:force("measure"); local free, least, told, before = h.t + Config.Living.Up, 1e9, {}, w.ctx.emit
			w.ctx.emit = function(e, hh, what, ...) if e == "windup" then told[what] = (told[what] or 0) + 1; least = math.min(least, hh.t - free) elseif e == "blow" then free = hh.t + (Config.Living.Free.Lotan[what] or Config.Living.Back) end return before(e, hh, what, ...) end
			h:force("hunt"); for _ = 1, 4000 do if h.over then break end h:step(h.t + 0.1) end
			check("Lotan alive: four blows, none told before she is free again", told.ram and told.tail and told.coil and told.bolt and least >= -0.2, ("%d, %d, %d, %d told, least %.1f s"):format(told.ram or 0, told.tail or 0, told.coil or 0, told.bolt or 0, least))
		end
		Hitbox.Live.Lotan = nil
	end
	do -- the worm in his holes: never swims, each blow from the hole where the players see him
		Hitbox.Live.Shaqum = true
		local k = Data.Kinds.Shaqum
		for _, a in k.attacks do
			local mid = a.id == "feelers" and 45 or 0
			local n = strike("Shaqum", a, 0, 0); local _, _, wounds, deep = strike("Shaqum", a, mid, 0, true); local off = strike("Shaqum", a, a.reach * 1.1 + 330, 0)
			check("Shaqum alive, " .. a.id .. ": one hit on the place, one wound, none beside or below", n == 1 and wounds == 1 and deep == 0 and off == 0, ("%d, %d, %d, %d"):format(n, wounds, deep, off))
		end
		local told, least, holes, swum, far, bad = {}, 1e9, 0, 0, 0, 0
		for seed = 1, 4 do
			local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 24 }); local h = Hunt.new(w.ctx, "Shaqum", s, 0, seed); h:step(0.1); h:force("measure")
			local before, moved, lx, lz = w.ctx.emit, h.t, h.x, h.z
			w.ctx.emit = function(e, hh, what, ...)
				if e == "moved" then holes += 1; moved = hh.t; lx, lz = hh.x, hh.z elseif e == "windup" then told[what] = (told[what] or 0) + 1; least = math.min(least, hh.t - moved) end
				return before(e, hh, what, ...)
			end
			h:force("hunt")
			for i = 1, 3000 do
				if h.over then break end
				s.yaw += 0.004; s.x -= math.sin(s.yaw) * s.speed * 0.1; s.z -= math.cos(s.yaw) * s.speed * 0.1
				h:step(h.t + 0.1)
				if h.t ~= moved then swum = math.max(swum, math.sqrt((h.x - lx) ^ 2 + (h.z - lz) ^ 2)) end
				far = math.max(far, math.sqrt((h.x - s.x) ^ 2 + (h.z - s.z) ^ 2))
				if h.x ~= h.x or h.yaw ~= h.yaw or h.depth ~= h.depth then bad += 1 end
			end
		end
		check("Shaqum alive: three blows, never one before he is up, and he does not swim in between", told.sickles and told.breach and told.feelers and least >= Config.Living.Hole - 0.2 and swum < 1 and bad == 0 and far < 2600, ("%d, %d, %d told, least wait %.1f s, %d holes, swum %.0f, furthest %.0f"):format(told.sickles or 0, told.breach or 0, told.feelers or 0, least, holes, swum, far))
		Hitbox.Live.Shaqum = nil
	end
	for _, who in { "Kishar", "Nuru" } do -- the shore that walks, the lantern that drifts: three blows, none before she is up, the body where its blow needs it, no jumps
		Hitbox.Live[who] = true
		local k = Data.Kinds[who]
		for _, a in k.attacks do
			local n = strike(who, a, 0, 0); local off = strike(who, a, a.reach * 1.1 + 700, 0); local solid = Hitbox.solid(who, a.id)
			local _, _, wounds, deep = strike(who, a, 0, 0, true)
			check(who .. " alive, " .. a.id .. ": one hit on the place, none beside", n == 1 and off == 0 and (wounds == 1 or not solid) and (deep == 0 or solid), ("%d, %d, %d, %d"):format(n, off, wounds, deep))
		end
		local function each(t) for _, a in k.attacks do if not t[a.id] then return false end end return true end
		local told, least, jump, off, near_, far, bad = {}, 1e9, 0, 0, 1e9, 0, 0
		for seed = 1, 4 do
			local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 24 }); local h = Hunt.new(w.ctx, who, s, 0, seed); h:step(0.1); h:force("measure")
			local before, up, lx, lz = w.ctx.emit, h.t, h.x, h.z
			w.ctx.emit = function(e, hh, what, x, z, ...)
				if e == "windup" then told[what] = (told[what] or 0) + 1; least = math.min(least, hh.t - up)
				elseif e == "blow" and k.strides.land[what] then
					local l, a = k.strides.land[what], hh.yaw
					off = math.max(off, math.sqrt((hh.x - math.sin(a) * l[1] - math.cos(a) * l[2] - x) ^ 2 + (hh.z - math.cos(a) * l[1] + math.sin(a) * l[2] - z) ^ 2))
				end
				return before(e, hh, what, x, z, ...)
			end
			h:force("hunt")
			for i = 1, 3000 do
				if h.over then break end
				s.yaw += 0.004; s.x -= math.sin(s.yaw) * s.speed * 0.1; s.z -= math.cos(s.yaw) * s.speed * 0.1
				h:step(h.t + 0.1)
				jump = math.max(jump, math.sqrt((h.x - lx) ^ 2 + (h.z - lz) ^ 2)); lx, lz = h.x, h.z
				if i > 100 then local d = math.sqrt((h.x - s.x) ^ 2 + (h.z - s.z) ^ 2); near_ = math.min(near_, d); far = math.max(far, d) end
				if h.x ~= h.x or h.yaw ~= h.yaw or h.depth ~= h.depth then bad += 1 end
			end
		end
		check(who .. " alive: three blows, each from where her body needs to stand, never before she is up, no jumps", each(told) and least >= Config.Living.Up - 0.2 and jump < 27 and off < 25 and bad == 0 and far < 2600, ("%d, %d, %d told, least wait %.1f s, biggest step %.0f, off %.0f, between %.0f and %.0f studs"):format(told[k.attacks[1].id] or 0, told[k.attacks[2].id] or 0, told[k.attacks[3].id] or 0, least, jump, off, near_, far))
		Hitbox.Live[who] = nil
	end
	do -- the ring of rocks: stands still, or goes down and comes up ahead of the ship; legs only where they reach; none before she is open
		Hitbox.Live.Labbu = true
		local k, turned = Data.Kinds.Labbu, false
		for _, a in k.attacks do
			local mid = a.id == "stones" and 420 or a.id == "feeler" and 21 or 0
			local n = strike("Labbu", a, mid, 0); local off = strike("Labbu", a, a.reach * 1.1 + 400, 0); local _, _, wounds, deep = strike("Labbu", a, mid, 0, true)
			check("Labbu alive, " .. a.id .. ": one hit on the place, none beside", n == 1 and off == 0 and wounds == 1 and deep == 0, ("%d, %d, %d, %d"):format(n, off, wounds, deep))
		end
		local told, least, swum, moves, reach, bad = {}, 1e9, 0, 0, { 1e9, 0 }, 0
		for seed = 1, 6 do
			local w = world(); local s = ship(w, 1, { hp = 1e9, speed = seed % 2 == 0 and 12 or 24 }); local h = Hunt.new(w.ctx, "Labbu", s, 0, seed); h:step(0.1); h:force("measure")
			local before, up, need, lx, lz = w.ctx.emit, h.t, Config.Living.Up, h.x, h.z
			w.ctx.emit = function(e, hh, what, x, z, ...)
				if e == "moved" then moves += 1; up, need = hh.t, Config.Living.Leap; lx, lz = hh.x, hh.z
				elseif e == "windup" then told[what] = (told[what] or 0) + 1; least = math.min(least, hh.t - up - need)
					if what == "feeler" then local d = math.sqrt((x - hh.x) ^ 2 + (z - hh.z) ^ 2); reach[1], reach[2] = math.min(reach[1], d), math.max(reach[2], d) end end
				return before(e, hh, what, x, z, ...)
			end
			if seed > 4 then h:force("hunt"); up = h.t - 0.1 end
			for i = 1, 3000 do
				if h.over then break end
				if i == 100 then h:force("hunt") end
				s.yaw += 0.006; s.x -= math.sin(s.yaw) * s.speed * 0.1; s.z -= math.cos(s.yaw) * s.speed * 0.1
				h:step(h.t + 0.1)
				if h.x ~= lx or h.z ~= lz then swum += 1; lx, lz = h.x, h.z end
				if h.x ~= h.x or h.depth ~= h.depth then bad += 1 end
			end
		end
		check("Labbu alive: three blows, never before she is open, legs where they reach, and she never slides", told.stones and told.drink and told.feeler and least > -0.2 and swum == 0 and moves > 0 and bad == 0 and reach[1] >= 650 and reach[2] <= 740, ("%d, %d, %d told, %.1f s to spare, %d new places, %d slides, legs %.0f to %.0f"):format(told.stones or 0, told.drink or 0, told.feeler or 0, least, moves, swum, reach[1], reach[2]))
		Hitbox.Live.Labbu = nil
	end
	for _, id in Data.Order do for _, a in Data.Kinds[id].attacks do
		local mid = a.id == "stones" and 0.6 * a.reach or 0 -- the ring closes round its middle, not on it
		local n, most = strike(id, a, mid, 0)
		local rest, _, wounds, deep = strike(id, a, (a.id == "coil" or a.id == "feelers") and 45 or mid, 0, true) -- these two close on both sides of a hull
		local off = strike(id, a, a.reach * 1.1 + 330, 0)
		check(("%s, %s: one hit on the place, one wound for a swimmer, none beside or far below"):format(id, a.id), n == 1 and rest == 0 and wounds == 1 and deep == 0 and off == 0, ("%d hit of %d, %d wounds, %d deep, %d beside"):format(n, most, wounds, deep, off))
		if (a.wave or a.splash) and Hitbox.solid(id, a.id) and a.id ~= "drink" then
			local wet, _, cut, _, shoved = 0, 0, 0, 0, 0
			for _, d in { 0.3, 0.6, 0.9 } do local h1, _, w1, _, s1 = strike(id, a, d * a.reach, 0, true); wet += h1; cut += w1; shoved += s1; if w1 + s1 ~= 1 then cut = 99 end end
			check(id .. ", " .. a.id .. ": every swimmer in the ring is either struck once or only shoved by the water", cut < 99, cut .. " struck, " .. shoved .. " shoved")
		end
		check(id .. ", " .. a.id .. ": known shape or water", Hitbox.solid(id, a.id) or a.wave ~= nil)
	end end
	-- the limb breaks while it is on its way down
	local w = world(); local s = ship(w, 1, { hp = 1e9, speed = 0 }); local h = Hunt.new(w.ctx, "Kishar", s, 0, 5); h:step(0.1); h:force("hunt")
	local claw; for _, a in Data.Kinds.Kishar.attacks do if a.id == "claw" then claw = a end end
	h.blow = { def = claw, x = s.x, z = s.z, at = h.t + 0.4, shape = { id = "claw", x = s.x, z = s.z, ax = 0, az = -1, yaw = 0, hx = 0, hz = 700, turn = 0 } }; h:step(h.t + 0.12)
	local open = h.contact ~= nil
	for _, z in h.order do if h.zone[z].def.group == "claw" and h.blow then h:hit(z, 9999, "bolt") end end
	w.hurt = 0; play(h, w, 2); check("a claw broken on its way down strikes nobody", open and w.hurt == 0, w.hurt)
end
print(fails == 0 and "ALL OK" or (fails .. " FAILED"))
if fails > 0 then error("tests failed") end
