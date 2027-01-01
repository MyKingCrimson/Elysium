-- The nine sea animals alive on their roads: everybody sees them at the same place, nothing jumps, nothing breaks, they follow the road and stay in the water.
local RS = services.ReplicatedStorage
local Diving = make("ModuleScript", "Diving", RS)
Diving.Parent = RS
for _, n in { "DivePlaces", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving" } do place(n, Diving) end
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
