-- Plays KeeperCrawl (the Keeper without a sleeper) and prints every frame for film.cjs. ARGS: scene, "check" (numbers, no frames).
local KC, KM = require({ __mod = "KeeperCrawl" }), require({ __mod = "KeeperMotion" })
local V, DT, pi = Vector3.new, 1 / 60, math.pi
local v = function(a) return a and V(a[1], a[2], a[3]) or nil end
local parts, names, seen = {}, {}, {}
for name, p in pairs(RIG) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), along = v(p.along), hinge = v(p.hinge), eye = p.eye, most = p.most, looks = v(p.looks), light = p.light, rise = v(p.rise), shut = v(p.shut), axis = v(p.axis), open = p.open } end
local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
local all = {} for name in pairs(parts) do table.insert(all, name) end table.sort(all) for _, name in ipairs(all) do visit(name) end
local quiet = ARGS[#ARGS] == "check"
local b = Body.new(nil) -- whoever is there
b.pos = V(0, -40, 0)
local state = KC.new(parts, 1)
local frames, marks, at, worst, slip, last = {}, {}, 0, {}, 0, {}
local pos, heading = V(0, 0, 0), 0
local function root() return CFrame.new(pos + V(0, 3, 0)) * CFrame.Angles(0, heading, 0) end
local up, near = false, nil -- near: studs to whom an attack is meant for, as it began
local function step(move, frame, look)
	at += DT
	local r = root()
	if frame == 1 and look then near = ((look - r.Position) * V(1, 0, 1)).Magnitude end
	local pose, s = KC.update(state, DT, { root = r, look = look, up = up, move = move, frame = frame, near = near })
	local out, world = {}, {}
	local function put(cf) local w, x, y, z = QuatOf(cf) for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.5f", n)) end end
	for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
	for _, name in ipairs(names) do
		local p, up = parts[name], parts[name].parent and parts[parts[name].parent]
		world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or r * CFrame.new(p.pivot)) * pose[name]
		assert(world[name].X == world[name].X, name .. " is not a number")
		put(world[name])
		if last[name] and not (parts[name].eye or parts[name].light) then
			local a = math.deg(math.abs((select(2, (last[name].Rotation:Inverse() * pose[name].Rotation):ToAxisAngle()))))
			local kind = name:gsub("%d.*$", ""):gsub("Left", ""):gsub("Right", "")
			if not worst[kind] or a > worst[kind][1] then worst[kind] = { a, at, name } end
		end
		last[name] = pose[name]
	end
	for _, leg in ipairs(state.legs) do -- does a standing foot stay where it stands?
		local tip = world[leg.far or leg.near] * (leg.tip - (leg.knee or leg.hip))
		if not leg.up and leg.stays then slip = math.max(slip, (tip - leg.foot).Magnitude) end
	end
	for _, n in ipairs({ 0, 0, 0 }) do table.insert(out, tostring(n)) end
	table.insert(frames, quiet and "" or "[" .. table.concat(out, ",") .. "]")
end
local function mark(text) table.insert(marks, string.format('[%d,"%s"]', #frames, text)) end
-- on its way: speed (studs a second) and turning (radians a second), both eased by hand
local pace, bend = 0, 0
local function go(seconds, speed, turn, look)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		pace += (speed - pace) * (1 - math.exp(-(speed > pace and 14 or 26) * DT))
		bend += (turn - bend) * (1 - math.exp(-6 * DT))
		heading += bend * DT
		pos += CFrame.Angles(0, heading, 0) * V(0, 0, -pace * DT)
		step(nil, nil, type(look) == "function" and look() or look)
	end
end
local function stand(z, x) b.pos, b.head = V(x or 0, 3, z), pi b.root.CFrame = CFrame.new(b.pos) * CFrame.Angles(0, pi, 0) b:solve() return function() return b.parts.N.CFrame.Position end end
local function attack(name, look) for f = 1, KC.Moves[name].frames + 8 do step(f <= KC.Moves[name].frames and name or nil, f, look()) end end
local S = {
	rest = function() go(9, 0, 0) end,
	crawl = function() -- quick bursts that stop dead: { seconds, studs a second, radians a second }
		go(0.6, 0, 0)
		for _, b in ipairs({ { 0.75, 8.5, 0 }, { 0.4, 0, 0 }, { 0.5, 7.5, 0.25 }, { 0.22, 0, 0 }, { 1.05, 9, -0.12 }, { 0.75, 0, 0 }, { 0.45, 7, 0 }, { 0.25, 0, 0 }, { 0.9, 9, 0 }, { 1.3, 0, 0 }, { 0.8, 8.5, 0 }, { 1.1, 0, 0 } }) do go(b[1], b[2], b[3]) end
	end,
	slow = function() go(0.4, 0, 0) go(5, 4, 0) go(1, 0, 0) end,
	turn = function() go(0.5, 0, 0) go(0.7, 7, 0) go(0.3, 0, 0) go(1.3, 6, 1.1) go(0.35, 0, 0) go(1.4, 6, -1.2) go(0.5, 0, 0) go(0.8, 8, 0) go(0.9, 0, 0) go(1.6, 0, 0.9) go(1, 0, 0) end,
	notice = function() local who = stand(-13, 5) go(0.6, 7, 0, V(0, 0, 90)) go(0.25, 0, 0, V(0, 0, 90)) go(0.55, 7, 0, V(0, 0, 90)) go(4, 0, 0, who) end,
	fight = function()
		local who = stand(-15.7)
		go(0.4, 0, 0, who) go(0.5, 7.5, 0, who) go(0.25, 0, 0, who) go(0.4, 7, 0, who) go(0.8, 0, 0, who)
		for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do
			if n == "Embrace" then who = stand(-16.7) end -- a step back, clear of its mouth
			up = true go(KC.RiseSeconds, 0, 0, who)
			mark(n) attack(n, who) up = false go(1.2, 0, 0, who)
		end
	end,
	flow = function() -- one breath: it crawls up, rolls up from the tail, three strikes one out of the other, pours down and is on its way
		local who = stand(-19.6)
		go(0.3, 0, 0, who) go(0.7, 8, 0, who) go(0.12, 0, 0, who) go(0.85, 7.5, 0, who)
		up = true go(KC.RiseSeconds + 0.1, 0, 0, who)
		who = stand(pos.Z - 7.6) -- as far as it stands off in the game
		for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do mark(n) for f = 1, n == "Embrace" and 140 or KC.Moves[n].next do step(n, f, who()) end end
		up = false go(0.35, 0, 0.8, who) go(1.4, 5, 1.5, who) go(0.8, 8.5, 0.3, who) go(0.3, 0, 0, who)
	end,
}
if ARGS[1] == "cost" then
	local alone, a = KM.new(parts), os.clock()
	for _ = 1, 20000 do KM.update(alone, DT, { mode = "fighting" }) end
	print(string.format("%.0f us of them KeeperMotion", (os.clock() - a) / 20000 * 1e6))
	local n, c = 20000, os.clock()
	for i = 1, n do KC.update(state, DT, { root = CFrame.new(0, 3, -i * 5 / 60) }) end
	print(string.format("%.0f us a frame", (os.clock() - c) / n * 1e6))
	return
end
S[ARGS[1]]()
if quiet then
	local l = {} for k, x in pairs(worst) do table.insert(l, { x[1], string.format("%s %.1f (%.2f s)", x[3], x[1], x[2]) }) end
	table.sort(l, function(a, c) return a[1] > c[1] end) for i, x in ipairs(l) do l[i] = x[2] end
	print("largest turn a frame: " .. table.concat(l, ", "))
	print(string.format("a standing foot is off by at most %.2f studs", slip))
	return
end
local pivots = {}
for name, p in pairs(parts) do table.insert(pivots, string.format('"%s":[%g,%g,%g]', name, p.pivot.X, p.pivot.Y, p.pivot.Z)) end
print(string.format('{"pivots":{%s},"names":["%s"],"marks":[%s],"frames":[%s]}', table.concat(pivots, ","), table.concat(names, '","'), table.concat(marks, ","), table.concat(frames, ",")))
