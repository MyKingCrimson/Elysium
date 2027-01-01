-- The nine sea animals alive on their roads: everybody sees them at the same place, nothing jumps, nothing breaks, they follow the road and stay in the water.
local RS = services.ReplicatedStorage
local Diving = make("ModuleScript", "Diving", RS)
Diving.Parent = RS
local TIDE = function(t) return -15 + 15 * math.sin(t / 900) end
place("Sea", RS, { level = function(_, _, t) return TIDE(t) end })
for _, n in { "DivePlaces", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows" } do place(n, Diving) end
local Places, Moves, Animal, Will, Living = lib("DivePlaces"), lib("SeaAnimalMoves"), lib("SeaAnimal"), lib("SeaAnimalWill"), lib("SeaAnimalLiving")
local T0 = 1798830000 -- the game's clock counts from 1970
for _, kind in Animal.Kinds do
	local w, share = Will.Kinds[kind], 0
	for _, h in w.hurry do share += h[2] end
	check(share < 0.9, kind .. " never swims backwards")
	for _, h in w.hold do for _, c in h[1] do check(Moves[kind].chains[c], kind .. " has " .. c) end end
	for _, c in (w.loose or { chains = {} }).chains do check(Moves[kind].chains[c], kind .. " has " .. c) end
	for _, c in (w.stroke or { chains = {} }).chains do check(Moves[kind].chains[c], kind .. " has " .. c) end
end
local count, frames, worst, still = 0, 0, {}, {}
for _, place in Places.List do
	for i, a in place.animals do
		count += 1
		check(a.road and #a.road >= 8, place.id .. ": a road for each")
		local pts = {}
		for k, p in a.road do pts[k] = place.cf * p check(pts[k].Y < -8 and Vector3.new(p.X, 0, p.Z).Magnitude < 150, ("%s: %s swims under water, inside its place: %.0f"):format(place.id, a.kind, pts[k].Y)) end
		local road = Living.road(pts, true)
		local seed = i * 7.3 + place.id:byte() * 1.9
		local one, two = Living.new(a.kind, seed, a.size), Living.new(a.kind, seed, a.size)
		local last, was, fast, bend = nil, nil, 0, 0
		local low, high = math.huge, -math.huge
		local n = 24 * 60
		local long = Animal.seconds(a.kind)
		for f = 0, n do
			local t = T0 + f / 60
			local act = f / 60 - 12
			local eye = if f / 60 > 17 then pts[1] + Vector3.new(0, 4, 0) else nil
			local where, by = one:step(road, t, 1 / 60, eye, if act > 0 and act < long then act else nil, Animal)
			frames += 1
			local p = where.Position
			check(p.X == p.X, a.kind .. " is somewhere")
			if last and not (act > -0.1 and act < long + 0.1) then
				local step = (p - last).Magnitude * 60
				if f / 60 < 17 then check(step < Will.Kinds[a.kind].pace * (if Will.Kinds[a.kind].rest then 5.5 else 2.6) + 4, ("%s %s does not jump: %.1f studs a second"):format(place.id, a.kind, step)) end
				for b, q in by do for k = 1, 3 do fast = math.max(fast, math.abs(q[k] - was[b][k])) end end
			end
			for _, q in by do for k = 1, 3 do bend = math.max(bend, math.abs(q[k])) end end
			last, was = p, by and table.clone(by)
			for b, q in by do was[b] = table.clone(q) end
			if f == 9 * 60 then -- somebody who comes now, and looks seldom
				for g = 1, 30 do two:step(road, t - 3 + g / 10, 1 / 10) end
				local there, other = two:step(road, t, 0)
				check((there.Position - p).Magnitude < 1.5, ("%s %s is at the same place for both: %.2f"):format(place.id, a.kind, (there.Position - p).Magnitude))
			end
		end
		check(fast < 12, ("%s %s: no bone jumps: %.1f degrees in a picture"):format(place.id, a.kind, fast))
		worst[a.kind] = math.max(worst[a.kind] or 0, fast)
	end
end
check(count == 23, "animals in all places: " .. count)
for k, w in worst do print(("  %s: a bone turns at most %.1f degrees in a picture"):format(k, w)) end
-- on film it stands at the told spot at the told second
local road = Living.road({ Vector3.new(-60, 0, 0), Vector3.new(-20, 0, 0), Vector3.new(20, 0, 0), Vector3.new(60, 0, 0) }, false)
local life = Living.new("thresher", 3, 1)
life:tow(4, 60, 5.5)
for f = 0, 165 do life:step(road, f / 30, 1 / 30) end
check(math.abs(life.at - 60) < 0.5, ("in the middle of the picture: %.2f"):format(life.at))

-- their blows: the limb is at its quickest while the hitbox is on, whoever is in its way is struck, whoever is not is left alone
local Blows = lib("SeaAnimalBlows")
local done = {}
for _, place in Places.List do
	for i, a in place.animals do
		local hit, seed = Blows.Kinds[a.kind], Blows.seed(place, i)
		check(hit and hit.from < hit.to and hit.to < Animal.seconds(a.kind), a.kind .. " has a hitbox")
		local long = -1 -- seconds into the blow or until it
		local t0 = T0 - long
		t0 = T0 if true then for k = 1, 9000 do local x = Blows.act(i, seed, t0, a.kind) if x >= 0 and x < 0.06 then break end t0 += 0.05 end end
		check(math.abs(Blows.act(i, seed, t0 + 1) - 1) < 0.2, "the clock of its blows")
		t0 -= Blows.act(i, seed, t0)
		local life, road = Living.new(a.kind, seed, a.size), Blows.road(place, i)
		local best, when, spot, still, last = 0, 0, nil, 0, nil
		for f = -60, math.floor(Animal.seconds(a.kind) * 120) do
			local act = f / 120
			local where, by = life:step(road, t0 + act, 0, nil, if act > 0 then act else nil, Animal)
			local lines = Animal.points(a.kind, by, hit.line)
			local line = lines.fore or lines.back or lines.clubL or lines.whipL
			local p = where * (line[#line] * a.size)
			if last then
				local v = (p - last).Magnitude * 120
				if act > 0.3 and v > best then best, when, spot = v, act, p end
				if f < 0 then still = math.max(still, v) end
			end
			last = p
		end
		check(when > hit.from - 0.05 and when < hit.to + 0.05, ("%s %s strikes at %.2f s, its hitbox is on from %.2f to %.2f"):format(place.id, a.kind, when, hit.from, hit.to))
		check(best > still * 1.5, ("%s: a blow is quicker than swimming: %.0f against %.0f"):format(a.kind, best, still))
		local bodies = { { at = spot, up = Vector3.new(0, 1, 0) }, { at = spot + Vector3.new(0, 40, 0), up = Vector3.new(0, 1, 0) } }
		local got = {}
		for k = 0, 25 do
			local r = Blows.touch(place, i, t0 + k * 0.2 - 0.2, t0 + k * 0.2, bodies)
			for _, n in r or {} do got[n] = true end
			check(r == nil or k * 0.2 >= hit.from - 1e-3 and (k - 1) * 0.2 <= hit.to + 1e-3, "on only while it lands")
		end
		check(got[1] and not got[2], a.kind .. " strikes whoever is in its way and nobody else")
		if not done[a.kind] then done[a.kind] = true print(("  %s: quickest at %.2f s with %.0f studs a second (swimming %.0f)"):format(a.kind, when, best, still)) end
	end
end

-- the tide goes out: nobody swims in the air; whales and seals come up to breathe, and strike nobody meanwhile
for _, place in Places.List do
	for i, a in place.animals do
		local seed, road, will = Blows.seed(place, i), Blows.road(place, i), Will.Kinds[a.kind]
		local life, last, up, most = Living.new(a.kind, seed, a.size), nil, 0, 0
		for f = 0, 20 * 150 do
			local t = T0 + 900 * 4.2 + f / 20
			local where = life:step(road, t, 1 / 20, nil, nil, Animal)
			local back = where.Position.Y + will.high * a.size - TIDE(t)
			local air = if road.open then Living.air(a.kind, seed, t) else 0
			if air == 0 then check(back < -0.5, ("%s %s: %.1f studs out of the water"):format(place.id, a.kind, back)) end
			if air == 1 then up += 1 check(math.abs(back - will.air[4] - (will.air[4] * (a.size - 1))) < 1.5, ("%s breathes: %.1f"):format(a.kind, back)) end
			if air > 0 then local x = Blows.act(i, seed, t, a.kind) check(x <= 0 or x > 5 or Living.air(a.kind, seed, t - x) == 0 and Living.air(a.kind, seed, t - x + 5) == 0, "no blow on the way up") end
			if last then most = math.max(most, (where.Position - last.Position).Magnitude * 20) end
			last = where
		end
		check(not (road.open and will.air) or up > 40, a.kind .. " comes up")
		check(most < 60, ("%s %s never jumps: %.0f studs a second"):format(place.id, a.kind, most))
		if road.open then print(("  %s %s %d: at the surface %.0f s of 150, fastest %.0f"):format(place.id, a.kind, i, up / 20, most)) end
	end
end
