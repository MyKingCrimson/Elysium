-- Plays MorayMotion and prints every frame for keeper/film.cjs. ARGS: scene (rest, strike, up, behind, lamp, all) | check (many aims: numbers only).
local MO, RIG = require({ __mod = "MorayMotion" }), require({ __mod = "MorayRig" })
local V, DT = Vector3.new, 1 / 60
local names, seen = {}, {}
local function visit(name) if seen[name] then return end seen[name] = true local up = RIG.Parts[name].parent if up then visit(up) end table.insert(names, name) end
local all = {} for name in pairs(RIG.Parts) do table.insert(all, name) end table.sort(all) for _, name in ipairs(all) do visit(name) end
local quiet = ARGS[1] == "check"
local state, clock = MO.new(RIG.Parts, 3), nil
local frames, marks, last, speed = {}, {}, {}, {}
local worst = { turn = 0, bend = 0, jump = 0, low = 9, mouth = 0, wide = 0 }
local at = ""
local world
local function step(input)
	if clock then input.since = clock clock += DT if clock * 60 > MO.Strike.frames + 1 then clock = nil end end
	local pose = MO.update(state, DT, input)
	local out = {} world = {}
	for _ = 1, 15 do for _, n in ipairs({ 0, -40, 0, 1, 0, 0, 0 }) do table.insert(out, tostring(n)) end end
	for _, name in ipairs(names) do
		local p = RIG.Parts[name]
		local up = p.parent and RIG.Parts[p.parent]
		world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or CFrame.new(p.pivot)) * pose[name]
		assert(world[name].X == world[name].X, name .. " is not a number")
		local w, x, y, z = QuatOf(world[name])
		for _, n in ipairs({ world[name].X, world[name].Y, world[name].Z, w, x, y, z }) do table.insert(out, string.format("%.4f", n)) end
		if name ~= "Jaw" and name ~= "Root" then
			local bend = math.deg(math.abs((select(2, pose[name]:ToAxisAngle()))))
			if name ~= "Body1" and bend > worst.bend then worst.bend, worst.bendAt = bend, at .. " " .. name end
		end
		local spot = world[name].Position
		if last[name] then
			local v = spot - last[name]
			if speed[name] then local j = (v - speed[name]).Magnitude if j > worst.jump then worst.jump, worst.jumpAt = j, at .. " " .. name end end
			speed[name] = v
		end
		last[name] = spot
		if p.parent and last[p.parent] and spot.Y > 0 and last[p.parent].Y <= 0 then -- where it crosses the opening: how far from its middle
			local a = last[p.parent] local u = -a.Y / (spot.Y - a.Y) local c = a:Lerp(spot, u) worst.wide = math.max(worst.wide, V(c.X, 0, c.Z).Magnitude) end
		if spot.Y > 0.95 or name == "Head" and spot.Y > 0 then worst.low = math.min(worst.low, name == "Head" and state.shy.x < 0.05 and (world[name] * V(0, 0, -1.9)).Y or 9) end
	end
	table.insert(frames, quiet and "" or "[" .. table.concat(out, ",") .. "]")
end
local function mark(text) at = text table.insert(marks, string.format('[%d,"%s"]', #frames, text)) end
local function go(n, input) for _ = 1, n do step(table.clone(input)) end end
local function snout() return world.Head * V(0, -0.1, -1.85) end
local function strike(aim, reach, name)
	mark(name or "Strikes") clock = 0
	local input = { aim = aim.Unit, reach = reach, look = aim }
	go(MO.Strike.hit, input)
	local miss = (snout() - aim.Unit * reach).Magnitude
	if reach > 4 and reach < 12.5 and miss > worst.mouth then worst.mouth, worst.mouthAt = miss, at end
	go(MO.Strike.frames - MO.Strike.hit + 4, input)
end
local S = {
	rest = function() mark("Looks out of its burrow") go(240, {}) mark("Follows a diver") for i = 1, 300 do local a = i / 300 * 2.4 step({ look = V(9 * math.sin(a), 4, -9 * math.cos(a)) }) end end,
	strike = function() go(70, { look = V(0, 4, -12) }) strike(V(0, 4, -11.5), 12, "Warning and strike") go(60, { look = V(0, 4, -12) }) end,
	up = function() go(40, { look = V(0, 9, -5) }) strike(V(0, 9, -5), 10.5, "Strikes upward") go(40, {}) end,
	behind = function() go(40, { look = V(0, 3, -9) }) strike(V(3, 3, 9), 10, "The diver is behind it") go(40, {}) end,
	lamp = function() mark("A lamp") go(50, { look = V(0, 4, -9) }) clock = 0 go(34, { aim = V(0, 4, -9).Unit, reach = 10 }) go(80, { aim = V(0, 4, -9).Unit, reach = 10, lamp = true }) mark("The lamp is gone") go(200, { look = V(0, 4, -9) }) end,
}
S.all = function() S.rest() S.strike() S.up() S.behind() S.lamp() end
S.check = function() for _, e in ipairs({ 0, 0.15, 0.4, 0.8, 1.2, 1.5 }) do for _, r in ipairs({ 4, 7, 10, 13 }) do for y = 0, 3 do
	strike(CFrame.Angles(0, y * 1.7, 0) * V(0, math.sin(e), -math.cos(e)), r, string.format("up %.2f far %d turn %d", e, r, y)) go(20 + 9 * y, {}) end end end S.lamp() end
S[ARGS[1]]()
if quiet then for k, x in pairs(worst) do print(k, x) end local t = os.clock() for i = 1, 6000 do MO.update(state, DT, { since = i % 128 / 60, aim = V(0, 0.3, -1).Unit, reach = 12 }) end print("us a frame", (os.clock() - t) / 6000 * 1e6) return end
local piv = {} for _, n in ipairs(names) do local p = RIG.Parts[n].pivot table.insert(piv, string.format('"%s":[%g,%g,%g]', n, p.X, p.Y, p.Z)) end
print(string.format('{"names":["%s"],"groups":[{"model":"Moray","copies":1,"names":["%s"],"pivots":{%s}}],"marks":[%s],"frames":[%s]}', table.concat(names, '","'), table.concat(names, '","'), table.concat(piv, ","), table.concat(marks, ","), table.concat(frames, ",")))
