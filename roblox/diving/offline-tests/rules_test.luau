-- The numbers of diving, checked the way a player would feel them.
do local set = make("Folder", "Diving") for _, n in { "DiveConfig", "DiveGround", "DiveRules", "DiveMove", "DivePlaces", "DivePlaceFinds", "InnerWater", "DiveSites", "DiveItems" } do place(n, set) end end
local Config, Rules, Move, Sites, Items = lib("DiveConfig"), lib("DiveRules"), lib("DiveMove"), lib("DiveSites"), lib("DiveItems")
local function env(over)
	local e = { under = true, wet = true, depth = 10, effort = 1, region = "orchard", night = false, byShip = false, kit = Rules.kit(function() return false end), breath = 1, cold = 1, press = 1, extra = 0 }
	for k, v in over or {} do e[k] = v end
	return e
end
local function lasts(over, vigor)
	local s, e, t, harm = Rules.new(vigor or 0), env(over), 0, 0
	while s.breath > 0 and t < 1000 do Rules.step(s, e, 0.1) t += 0.1 end
	return t
end
local easy, hard, deep = lasts({}), lasts({ effort = 2 }), lasts({ depth = 98 })
check(easy > 50 and easy < 58, "a quiet swim lasts about 55 s: " .. easy)
check(hard < easy * 0.55, "strong strokes halve it")
check(math.abs(deep / easy - 0.5) < 0.06, "28 studs past the limit doubles the use")
check(lasts({ breath = 0.8 }) > easy * 1.2, "the goddess's boon lengthens it")
local skins = Rules.kit(function(id) return id == "SaltDrakeSkins" end)
check(Rules.limit(skins, 1) == 130, "salt-drake skins: 60 deeper")
check(Rules.limit(skins, 0.8) > 160, "the boon divides the pressure")
do -- drowning takes about eleven seconds, and stops at the surface
	local s, e, hp, t = Rules.new(0), env(), 1, 0
	s.breath = 0
	while hp > 0 do hp -= Rules.step(s, e, 0.1) t += 0.1 end
	check(t > 9 and t < 13, "drowning takes " .. t)
	e.under = false
	check(Rules.step(s, e, 0.1) == 0 and s.breath > 0, "the first breath stops it")
end
do -- cold: the north is dangerous, the reefs are not; land warms
	local function cold(region) local s, e, t = Rules.new(0), env({ under = false, depth = 0, region = region }), 0 while s.cold < 1 and t < 3000 do Rules.step(s, e, 0.5) t += 0.5 end return t end
	check(cold("north") < 120 and cold("reefs") > 800, "north against reefs")
	local s = Rules.new(0) s.cold = 1
	for _ = 1, 72 do Rules.step(s, env({ wet = false, under = false }), 1) end
	check(s.cold == 0, "warm again on land")
end
check(Rules.band(0) == 1 and Rules.band(45) == 2 and Rules.band(120) == 3 and Rules.band(300) == 4, "four waters")
check(Rules.drift(5, 0, 0, 0) > 0 and Rules.drift(80, 0, 0, 0) < 0 and Rules.drift(5, 0, 40, 0) < -3, "light floats, deep sinks, plate sinks")
check(Rules.drift(5, 0, 0, 3) < Rules.drift(5, 0, 0, 0) - 4, "too much taken pulls down")

---- moving
local function sea(over) local e = { y = -1.1, surface = 0, level = 0, slope = 0, slopeX = 0, slopeZ = 0, cx = 0, cz = 0, hx = 0, hz = 0, floor = -300, load = 0, armour = 0, extra = 0, speed = 1, stone = false } for k, v in over or {} do e[k] = v end return e end
local function inp(over) local i = { x = 0, y = 0, z = 0, strong = false, kick = false, down = false } for k, v in over or {} do i[k] = v end return i end
local function run(s, i, e, seconds, each)
	local x, z = 0, 0
	for n = 1, seconds * 60 do
		local vx, vy, vz = Move.step(s, i, e, 1 / 60)
		check(vx == vx and vy == vy and vz == vz, "NaN")
		x += vx / 60 e.y += vy / 60 z += vz / 60
		if each then each(n / 60) end
		i.kick = false
	end
	return x, z
end
do local s, e = Move.new(), sea() run(s, inp(), e, 8) check(math.abs(e.y + 1.1) < 0.4 and s.mode == "tread", "treads at the surface: " .. e.y) end
do local s, e = Move.new(), sea() local x = run(s, inp({ x = 1 }), e, 6) check(x / 6 > 9 and x / 6 < 14 and s.mode == "breast", "breaststroke " .. x / 6) end
do local s, e = Move.new(), sea() local x = run(s, inp({ x = 1, strong = true }), e, 6) check(x / 6 > 14 and s.mode == "crawl", "crawl " .. x / 6) end
do -- down, down, and a fast way up that ends in a leap
	local s, e = Move.new(), sea()
	run(s, inp({ y = -1, down = true }), e, 4)
	check(e.y < -35, "four seconds of diving: " .. e.y)
	local out = false
	run(s, inp({ y = 1, strong = true }), e, 6, function() out = out or s.out end)
	check(out, "rises out of the water")
end
do local s, e = Move.new(), sea({ y = -20, armour = 40 }) run(s, inp(), e, 5) check(e.y < -34, "plate sinks: " .. e.y) end
do local s, e = Move.new(), sea({ y = -3, stone = true }) s.plunge = 0.5 run(s, inp(), e, 5) check(e.y < -75, "the stone goes down: " .. e.y) end
do local s, e = Move.new(), sea({ y = -30, floor = -40 }) run(s, inp({ y = -1 }), e, 5) check(e.y > -39 and e.y < -37, "stops above the floor: " .. e.y) end
do -- a crest rolls the swimmer at the surface and passes over a diver
	local s, e = Move.new(), sea({ y = 14, surface = 16, slope = 0.5, slopeX = 1 }) Move.step(s, inp(), e, 1 / 60) check(s.mode == "tumble", "rolled")
	local d, f = Move.new(), sea({ y = 0, surface = 16, slope = 0.5, slopeX = 1 }) Move.step(d, inp(), f, 1 / 60) check(d.mode ~= "tumble", "passes overhead")
end
do -- what a leviathan hears: open to everybody, and longer for the careful
	local G = lib("DiveConfig").Guard
	local function until_(inside, safe, effort, lamp, from) local h, t = from or 0, 0 while h < 1 and t < 600 do h = Rules.heard(h, inside, safe, effort, lamp, 0.2) t += 0.2 end return t end
	local calm, wild = until_(true, false, 1, false), until_(true, false, 2, true)
	check(calm > 60 and calm < 90, "a calm swimmer has over a minute: " .. calm) check(wild > 12 and wild < 30, "a wild one with a lamp has not: " .. wild)
	check(until_(true, false, 0, false) == until_(false, false, 2, true) and until_(true, false, 0, true) >= 600, "whoever lies still or is elsewhere is not found")
	check(until_(true, true, 2, true) >= 600, "nor who breathes under a roof") check(Rules.heard(1, true, false, 0, false, 40) == 0, "she forgets")
	check(G.Stirs < G.Turns and G.Turns < 1 and G.Bite < 1 and G.Aims < G.Warns, "warned twice, and one blow alone kills nobody in full health")
	check(lib("DiveConfig").Move.Strong * G.Aims > G.Wide, "strong strokes get out from under the blow")
	for _, site in Sites.Sites do if site.guard then check(Sites.inside(site, site.x, site.z) and not Sites.inside(site, site.x + site.radius, site.z), site.id) for _, find in site.finds do local x, z = Sites.place(site, find.x, find.z) check(Sites.inside(site, x, z), "every find lies where she hears") end end end
end
do -- whoever comes from behind the lid is brought round to the opening
	local front = Vector3.new(0, 0, 1)
	local behind, before = Move.facing(Vector3.new(0.5, 0, -6), Vector3.zero, 0, front), Move.facing(Vector3.new(0, 0, 6), Vector3.zero, 0, front)
	check(math.abs(behind) <= lib("DiveConfig").Move.Take.Front + 1e-6 and math.abs(before) < 1e-6, "takes it from the front")
end
for _, side in { 0, 1.1, 2.4, -2 } do -- both hands at a find: head down over it, still, then upright with what it lifted
	local s, e, find = Move.new(), sea({ y = -36, floor = -42 }), Vector3.new(6 * math.cos(side), -41, 6 * math.sin(side))
	local x, z, i = 0, 0, inp()
	local yaw, nearest = Move.facing(Vector3.new(0, e.y, 0), find, s.yaw), math.huge
	local function hands(seconds, lift)
		for _ = 1, 60 * seconds do
			Move.take(s, i, Vector3.new(x, e.y, z), find, yaw, lift)
			local vx, vy, vz = Move.step(s, i, e, 1 / 60)
			x += vx / 60 e.y += vy / 60 z += vz / 60
			if e.y < find.Y + 3 then nearest = math.min(nearest, math.sqrt((x - find.X) ^ 2 + (z - find.Z) ^ 2)) end
		end
	end
	hands(5, 0)
	local high, lies = e.y, s.pitch
	check(s.mode == "take", "takes")
	check(e.y > find.Y + 1, "above it, not in the floor")
	local away = math.sqrt((x - find.X) ^ 2 + (z - find.Z) ^ 2)
	check(away < 3 and away > 1.8, "an arm's length away: " .. away)
	check(nearest > 1.6, "never drifts into it: " .. nearest)
	check(math.sqrt(s.vx ^ 2 + s.vy ^ 2 + s.vz ^ 2) < 1.5, "still while the hands work")
	hands(1.5, 1)
	check(e.y > high + 0.5 and math.abs(s.pitch) < math.abs(lies) - 0.15, "comes upright as it lifts")
end
do -- a swimmer rides the swell up and down, and does not hang over the trough
	local s, e = Move.new(), sea()
	local worst = 0
	for n = 1, 60 * 24 do
		e.surface = 20 * math.sin(n / 60 * 2 * math.pi / 8)
		local _, vy = Move.step(s, inp({ x = 1, strong = true }), e, 1 / 60)
		e.y += vy / 60
		if n > 60 then worst = math.max(worst, math.abs(e.surface - e.y - 0.3)) end
		check(not s.out, "a rising crest is no leap")
	end
	check(worst < 0.8, "rides the swell: " .. worst)
end

---- sites and things
local guards, free = {}, 0
for _, site in Sites.Sites do
	if site.guard then check(not guards[site.guard], "one place each") guards[site.guard] = true else free += 1 end
	for _, find in site.finds do
		local kind = Sites.Kinds[find.kind]
		check(kind, "kind " .. find.kind)
		check(find.kind ~= "hoard" or site.guard, "hoards only where she keeps them")
		check(find.x ^ 2 + find.z ^ 2 < (site.radius * 0.72) ^ 2, "find on level ground " .. site.id)
		for _, item in kind.items do check(Items.Items[item[1]] or KNOWN[item[1]], "item " .. item[1]) end
	end
	local x, z = Sites.place(site, 0, 0)
	check(math.abs(Sites.floor(x, z, 0) - site.floor) < 1e-6, "floor levelled")
end
check(free == 3, "three places are open")
for _, r in Items.Recipes do
	check(Items.Items[r.output] or KNOWN[r.output], r.output)
	for _, m in r.materials do check(Items.Items[m[1]] or KNOWN[m[1]], "material " .. m[1]) end
end
for id in Items.Items do check((Items.Value[id] or 0) > 0, "value of " .. id) end

-- told to turn back, a diver who then swims straight up gets to the air; and the word comes long before the chest burns
for _, kit in { env({}).kit, skins } do for _, goal in { 25, 60, 110, 178 } do
	local s, e, y, told, turnedAt = Rules.new(0), env({ kit = kit }), 0, false, 0
	for _ = 1, 4000 do
		told = told or s.breath < Rules.way(s, e) * Config.Breath.Turn.Share + Config.Breath.Turn.Spare
		if told and turnedAt == 0 then turnedAt = y end
		y = if told then y - Config.Move.Under * Rules.speed(s) * 0.1 else math.min(goal, y + Config.Move.Under * 0.1)
		if y <= 0 then break end
		e.depth = y Rules.step(s, e, 0.1)
		check(s.breath > 0, ("alive on the way up from %d"):format(turnedAt))
	end
	check(told, "told")
end end

do -- a blow under water: the body comes upright, turned to the look and tipped after it, whatever way it lay
	local s = Move.new()
	local env = { y = -30, surface = 0, level = 0, slope = 0, slopeX = 0, slopeZ = -1, cx = 0, cz = 0, hx = 0, hz = 0, floor = -400, load = 0, armour = 0, extra = 0, speed = 1, stone = false }
	for _ = 1, 120 do Move.step(s, { x = 0, y = 0, z = -1, strong = false, kick = false, down = false }, env, 1 / 60) end
	check(s.pitch > 1.2, "a swimmer lies along the way")
	for _ = 1, 20 do Move.step(s, { x = 0, y = 0, z = -1, strong = false, kick = false, down = false, strike = 1, tip = -0.4 }, env, 1 / 60) end
	check(s.mode == "fight" and math.abs(s.pitch - 0.4) < 0.08 and math.abs(s.yaw - 1) < 0.08, "a blow goes where the look goes")
end
