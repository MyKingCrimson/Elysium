-- Plays ClingerMotion and prints every frame for tools/keeper/film.cjs. ARGS: scene, "check" (numbers, no frames).
local CM = require({ __mod = "ClingerMotion" })
local MM = require({ __mod = "MotionMath" })
local LAY = require({ __mod = "StooperMotion" }).lay
local ANIM, LO, CL, AC = require({ __mod = "WeaponAnims" }), require({ __mod = "Locomotion" }), require({ __mod = "Clips" }), require({ __mod = "AnimConfig" })
local V, DT, pi = Vector3.new, 1 / 60, math.pi
local v = function(a) return a and V(a[1], a[2], a[3]) or nil end
local parts, names, seen = {}, {}, {}
for name, p in pairs(RIG) do parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), eye = p.eye, most = p.most, looks = v(p.looks), light = p.light, rise = v(p.rise) } end
local function visit(name) if seen[name] then return end seen[name] = true if parts[name].parent then visit(parts[name].parent) end table.insert(names, name) end
local all = {} for name in pairs(parts) do table.insert(all, name) end table.sort(all) for _, name in ipairs(all) do visit(name) end
local quiet = ARGS[#ARGS] == "check"

local b = Body.new(nil) -- whoever it meets
local frames, show, feds, glow, marks, at = {}, {}, {}, {}, {}, 0
local worst, slip, reach, sink = {}, {}, {}, {}
local function note(t, key, size) if not t[key] or size > t[key][1] then t[key] = { size, at } end end
local function yaw(a) return CFrame.Angles(0, a, 0) end

local beasts = {}
local function beast(seed, root) local o = { s = CM.new(parts, seed), root = root, last = {}, input = {} } table.insert(beasts, o) return o end
local function record(pearl)
	at += DT
	local out, sizes, fat = {}, {}, {}
	local function put(cf) local w, x, y, z = QuatOf(cf) for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.5f", n)) end end
	for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
	for i, o in ipairs(beasts) do
		o.input.root = o.root
		local pose, ball, full = CM.update(o.s, DT, o.input)
		local world = {}
		for _, name in ipairs(names) do
			local p = parts[name]
			local up = p.parent and parts[p.parent]
			world[name] = (up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or o.root * CFrame.new(p.pivot)) * pose[name]
			assert(world[name].X == world[name].X, name .. " is not a number")
			put(world[name])
			if o.last[name] and name ~= "Rolled" then note(worst, name:gsub("%d", ""):gsub("Left", ""):gsub("Right", ""), math.deg(math.abs((select(2, (o.last[name].Rotation:Inverse() * pose[name].Rotation):ToAxisAngle()))))) end
			o.last[name] = pose[name]
		end
		if ball == 0 and not o.input.curl and o.input.mode ~= "leaping" and o.s.air == 0 and o.s.curl == 0 then
			local on = o.input.on or CFrame.new()
			o.tips = o.tips or {}
			for _, leg in ipairs(o.s.legs) do
				local tip = on:Inverse() * (world[leg.name] * (leg.tip - leg.hip))
				if o.tips[leg.name] and not leg.up and o.tips[leg.name][2] == false then note(slip, "foot slides", (tip - o.tips[leg.name][1]).Magnitude) end
				o.tips[leg.name] = { tip, leg.up }
				note(reach, "leg slides out", pose[leg.name].Position.Magnitude)
			end
		else o.tips = nil end
		if o.floor ~= false and ball == 0 then for _, n in ipairs({ "Front", "Tail", "Middle" }) do
			for _, q in ipairs(n == "Front" and { V(0, 0.09, -0.97), V(0.6, 0.12, -0.7) } or n == "Tail" and { V(0, 0.09, 1.05), V(0.55, 0.12, 0.72) } or { V(0.7, 0.12, 0), V(0, 0.09, 0) }) do note(sink, n .. " under the floor", -(world[n] * (q - parts[n].pivot)).Y) end end end
		o.world = world
		table.insert(sizes, string.format("%.3f", ball))
		table.insert(fat, string.format("%.2f", full))
	end
	table.insert(show, "[" .. table.concat(sizes, ",") .. "]")
	table.insert(feds, "[" .. table.concat(fat, ",") .. "]")
	local g = pearl or { 0, V() }
	table.insert(glow, string.format("[%.3f,%.3f,%.3f,%.3f,%.3f]", g[1], g[2].X, g[2].Y, g[2].Z, g[3] or 0))
	for _ = 1, 3 do table.insert(out, "0") end
	table.insert(frames, quiet and "" or "[" .. table.concat(out, ",") .. "]")
end
local function mark(text) table.insert(marks, string.format('[%d,"%s"]', #frames, text)) end
local function run(seconds, fn) for i = 1, math.floor(seconds * 60 + 0.5) do record(fn and fn(i * DT, i * DT / seconds)) end end

-- on its way: short dashes that stop dead. steps: { wait, studs, seconds, turn (radians, spread over the dash) }
local function course(o, steps) o.steps, o.k, o.clock, o.done = steps, 1, 0, 0 end
local function go(o)
	local st = o.steps and o.steps[o.k]
	if not st then return end
	o.clock += DT
	local u = math.clamp((o.clock - st[1]) / st[3], 0, 1)
	local function d(x) -- distance share: speed rises over the first fifth, falls over the last seventh
		local a, z = 0.2, 0.15
		local top = 1 / (1 - a / 2 - z / 2)
		if x < a then return top * x * x / (2 * a) elseif x <= 1 - z then return top * (x - a / 2) end
		return 1 - top * (1 - x) ^ 2 / (2 * z)
	end
	local s = d(u) -- quick off the mark, hard to a stop
	local step = s - o.done
	o.done = s
	o.root = o.root * yaw(st[4] * step / 2) * CFrame.new(0, 0, -st[2] * step) * yaw(st[4] * step / 2)
	if u >= 1 then o.k += 1 o.clock, o.done = 0, 0 end
end

-- a person asleep on their feet, as the other castes hold theirs
local sleep = { t = 0, free = 0 }
local function dream(dt)
	sleep.t += dt
	local breath = 0.5 - 0.5 * math.cos(2 * pi * sleep.t / 4.6)
	sleep.breath = breath
	local upright = 1 - MM.between(sleep.free, 0.4, 2.9)
	local nod = sleep.nod or 0
	local s = { W = { -5 + 2 * breath * upright, 0, 0 }, N = { -17 - 2 * breath * upright - 3 * nod, 4, 3 }, RS = { 6, 0, 3 + 1.8 * breath * upright }, LS = { 7, 0, -3 - 1.8 * breath * upright }, RE = { 7, 0, 0 }, LE = { 7, 0, 0 },
		RW = { 14 * (sleep.finger or 0), 0, 0 }, LW = { 0, 0, 0 }, RH = { 0, 0, 2 }, LH = { 0, 0, -2 }, RK = { 0, 0, 0 }, LK = { 0, 0, 0 }, RA = { 0, 0, -2 }, LA = { 0, 0, 2 }, hips = CFrame.new(0, -0.03 * (1 - breath) * upright, 0), chest = V() }
	s.W[1] *= upright s.N[1] += 5 * (1 - upright)
	LAY(s, "Middle", sleep.free, breath)
	for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
	local frame = b.joints.R.C0.Rotation
	b.joints.R.Transform = frame:Inverse() * s.hips * frame
	b.joints.W.Transform = b.joints.W.Transform * CFrame.new(b.joints.W.C0.Rotation:Inverse() * s.chest)
	for _, key in ipairs({ "N", "RS", "LS" }) do b.joints[key].Transform = ANIM.offset(b.joints[key], s.chest * -1) * b.joints[key].Transform end
	b:solve()
end
local LOW = 0
local function onBack() return CM.onBack(b.parts.W.CFrame, b.parts.R.CFrame, LOW) end
local function hold(o, mode)
	local root, ground = onBack()
	if not o.input.on then CM.carry(o.s, CFrame.new(), b.parts.W.CFrame) end
	o.root, o.input.ground, o.input.on, o.input.mode = root, ground, b.parts.W.CFrame, mode
	o.input.head = root:Inverse() * b.parts.N.CFrame
	o.floor = false
end
-- what hits them in the back throws the chest forward, the head lags behind and then nods, the arms fly; on top of whatever the body does
local function jolt(t)
	local p, late = MM.pulse(t, 0.09, 0.5), MM.pulse(t - 0.13, 0.12, 0.45)
	local add = { R = { -7 * p, 0, 0 }, W = { -30 * p, 0, 0 }, N = { 24 * p - 26 * late, 0, 0 }, RS = { -26 * p + 34 * late, 0, 16 * p }, LS = { -26 * p + 34 * late, 0, -16 * p }, RE = { 26 * p, 0, 0 }, LE = { 26 * p, 0, 0 } }
	for key, a in pairs(add) do b.joints[key].Transform = b.joints[key].Transform * ANIM.toJoint(b.joints[key], a) end
	b:solve()
end
local function away() b.pos = V(0, -40, 0) b.root.CFrame = CFrame.new(0, -40, 0) b:solve() end

-- a ball thrown off: it flies, hops lower and lower, and rolls out. Its middle and its turn over time.
local function thrown(from, vel, spin)
	local o = { p = from.Position, v = vel, turn = from.Rotation, w = spin, still = 0 }
	function o.step()
		o.v += V(0, -60 * DT, 0)
		o.p += o.v * DT
		if o.p.Y < 0.5 then
			o.p = V(o.p.X, 0.5, o.p.Z)
			if o.v.Y < -2 then o.v = V(o.v.X * 0.8, -o.v.Y * 0.38, o.v.Z * 0.8) else o.v = V(o.v.X, 0, o.v.Z) end
		end
		return o.p
	end
	return o
end

local ROLLED = { fight = 16.210, letgo = 5.533 } -- radians each ball rolls in all (printed by check), so it ends the right way up
local SCENES = {}
function SCENES.rest()
	away()
	beast(3, yaw(0.5))
	run(9)
end
function SCENES.skitter()
	away()
	local a, c, d = beast(1, CFrame.new(-5.5, 0, 1.8) * yaw(-1.3)), beast(2, CFrame.new(-7, 0, -1.2) * yaw(-1.5)), beast(5, CFrame.new(-8, 0, 6.4) * yaw(-1.4))
	course(a, { { 0.5, 4.6, 0.75, 0.3 }, { 0.75, 1.3, 0.3, -0.9 }, { 0.5, 4.8, 0.8, 1.0 }, { 1.0, 0.6, 0.25, -1.2 }, { 0.35, 6.5, 0.95, 0.4 } })
	course(c, { { 0.8, 5.6, 0.95, 0.4 }, { 0.6, 2.4, 0.5, -0.7 }, { 1.1, 4.2, 0.7, 0.6 }, { 0.5, 5, 0.75, -0.5 } })
	course(d, { { 0.2, 3.6, 0.6, -0.4 }, { 0.9, 4.4, 0.7, 0.6 }, { 0.4, 1, 0.3, -0.5 }, { 0.8, 5, 0.85, 0.7 }, { 0.6, 4.6, 0.75, -0.5 } })
	run(8, function() for _, o in ipairs(beasts) do go(o) end end)
end
function SCENES.notice()
	b.stance = "Idle"
	b.pos, b.head = V(-9, 3, -4.5), -pi / 2
	for _ = 1, 30 do b:step(DT, V()) end
	local o = beast(4, CFrame.new(0, 0, 2) * yaw(0.4))
	run(7, function(t)
		local speed = 6 * MM.between(t, 0, 0.4) * (1 - MM.between(t, 2.3, 2.8))
		b:step(DT, V(speed, 0, 0))
		if t > 1.1 then
			o.input.mode = "alert"
			o.input.look = o.root:PointToObjectSpace(b.parts.N.CFrame.Position)
			-- it turns after them a little at a time, stopping dead in between
			local to = o.input.look
			local off = math.atan2(-to.X, -to.Z)
			if t > 2 and not o.turning and math.abs(off) > 0.35 and t > (o.nextTurn or 0) then o.turning = { t, off } end
			if o.turning then
				local n = o.turning
				local u, w = MM.between(t, n[1], n[1] + 0.3), MM.between(t - DT, n[1], n[1] + 0.3)
				o.root *= yaw(n[2] * (u - w))
				if t > n[1] + 0.3 then o.turning, o.nextTurn = nil, t + 0.6 end
			end
		end
	end)
end
-- someone walks past; it leaps onto their back, slows them, and a roll throws it off
function SCENES.fight()
	LOW = 0.35
	b.stance = "Idle"
	b.pos, b.head = V(0, 3, 6), 0
	for _ = 1, 30 do b:step(DT, V()) end
	local o = beast(6, CFrame.new(1.8, 0, 3.6) * yaw(0.2))
	local LP = CM.Leap
	local start, landed = 0.7, nil
	mark("Someone walks past")
	run(start + LP.Land, function(t)
		b:step(DT, V(0, 0, -5.2 * MM.between(t, 0, 0.3)))
		if t < start then
			o.input.mode = "alert"
			o.input.look = o.root:PointToObjectSpace(b.parts.N.CFrame.Position)
		else
			local since = t - start
			if not o.input.since then mark("It shrinks lower and lower, and leaps") o.from = o.root end
			o.input.mode, o.input.since = "leaping", since
			local root = onBack()
			-- it turns to them while it shrinks
			local to = root.Position - o.from.Position
			local face = CFrame.new(o.from.Position) * yaw(math.atan2(-to.X, -to.Z))
			local aim = o.from:Lerp(face, MM.between(since, 0, LP.Aim))
			o.root = CM.leap(aim, root, since)
		end
	end)
	mark("It holds on and slows them")
	run(2.9, function(t)
		-- a stumble of two quick steps, then slow
		b:step(DT, V(0, 0, -5.2 - 4 * MM.pulse(t, 0.08, 0.4) + 3 * MM.between(t, 0.2, 0.6)))
		jolt(t)
		hold(o, "holding")
	end)
	mark("A roll shakes it off")
	local d = AC.Dash.Kinds.roll
	LO.dash(b.loco, d.frames / 60, "roll", 1, 0)
	local last, ball = 0, nil
	local f = 0
	run(4.6, function(t)
		f += 1
		local vel = V()
		if f <= d.frames then
			local x = CL.track(AC.Dash.Curve, f / d.frames)
			vel = V(0, 0, -(x - last) * d.dist / DT)
			last = x
		else
			vel = V(0, 0, -3 * (1 - MM.between(t, d.frames / 60, d.frames / 60 + 0.5)))
			b.head = -2.6 * MM.between(t, 0.75, 1.35) -- and they look round for it
		end
		b:step(DT, vel)
		if not ball then
			hold(o, "holding")
			if t > 0.02 then
				ball = thrown(o.root * CFrame.new(0, 0.5, 0), V(3.4, 12, 7), 0)
				ball.turn = o.root.Rotation
				ball.t = 0
				o.input = { curl = true }
			end
		else
			ball.t += DT
			local p = ball.step()
			-- it tumbles, rolls as far as it goes, and comes to rest the right way up
			if p.Y <= 0.501 then local k = math.exp(-1.7 * DT) ball.v = V(ball.v.X * k, ball.v.Y, ball.v.Z * k) end
			local flat = V(ball.v.X, 0, ball.v.Z)
			ball.way = ball.way or flat.Unit
			ball.rolled = (ball.rolled or 0) + math.max(flat.Magnitude / 0.5 * DT, 0)
			local axis = V(0, 1, 0):Cross(ball.way)
			local face = yaw(math.atan2(-ball.way.X, -ball.way.Z))
			-- turn so that at the end of the roll it is upright: count back from the full distance
			local turn = CFrame.fromAxisAngle(axis, ball.rolled - ROLLED.fight) * face.Rotation
			local u = MM.between(ball.t, 0, 0.3)
			o.root = CFrame.new(p) * ball.turn:Lerp(turn.Rotation, u) * CFrame.new(0, -0.5, 0)
			if ball.t > 3 then o.input = { curl = false, mode = nil } end
			if quiet and f == math.floor(4.6 * 60) then print("rolled", ball.rolled) end
		end
	end)
end
-- from the ground up the legs and the back of someone who already sleeps, feeding, and letting go
local WALL = CFrame.fromMatrix(V(0, 0, 0.5), V(1, 0, 0), V(0, 0, 1))
local function wall(s) -- studs from the foot of the legs: below 0 on the ground behind them
	local C = 0.8
	if s <= -C then return CFrame.new(0, 0, 0.5 - s) end
	if s >= C then return WALL * CFrame.new(0, 0, -s) end
	local u = (s + C) / (2 * C) -- round the corner
	local a, c, z = V(0, 0, 0.5 + C), V(0, 0, 0.5), V(0, C, 0.5)
	local p = a:Lerp(c, u):Lerp(c:Lerp(z, u), u)
	return CFrame.new(p) * CFrame.Angles(math.atan2(u, 1 - u), 0, 0)
end
local TOP -- where on the legs' plane its place on the back is
local function climber(o, s)
	-- the last part of the way passes over into its place on the chest, which leans
	local w = MM.between(s, TOP - 1.6, TOP)
	local seat, chest = onBack()
	o.root = wall(s):Lerp(seat, w)
	local inv = o.root:Inverse()
	if w > 0.5 and not o.input.on then CM.carry(o.s, CFrame.new(), b.parts.W.CFrame) o.tips = nil end
	o.input.on = if w > 0.5 then b.parts.W.CFrame else nil
	o.input.ground = function(a) return (inv * wall(s + a)):Lerp(chest(a), w) end
	o.floor = false
end
local PLATES = 7
local function fed(o, t) -- the dull light: at the tips of the two feelers, then down its back from plate to plate
	local a = t % 2.6
	sleep.nod = MM.pulse(a - 0.2, 0.25, 0.7)
	sleep.finger = (math.floor(t / 2.6) % 3 == 1) and MM.swell(a, 1.3, 1.45, 1.5, 2) or 0
	local tip = o.input.head and b.parts.N.CFrame * V(0, -0.1, 0.72)
	local x = math.clamp((a - 0.85) / 1.1, 0, 1) * PLATES
	local plate = math.floor(x) + MM.between(x % 1, 0.45, 1) -- it waits a moment on each
	local back = o.root * V(0, 0.62 - 0.012 * (plate - 3) ^ 2, -0.95 + 1.9 * plate / PLATES)
	local down = MM.between(a, 0.7, 0.95)
	return { MM.swell(a, 0.2, 0.5, 1.7, 2.05), tip:Lerp(back, down), 0.36 * (1 - down) + 0.12 * down }
end
local function asleep() b.pos = V(0, 3, 0) for _ = 1, 2 do dream(DT) end TOP = onBack().Position.Y end
function SCENES.hold() -- it holds on to someone who walks, seen from the side
	LOW = 0.35
	b.stance = "Idle"
	b.pos, b.head = V(0, 3, 0), 0
	for _ = 1, 40 do b:step(DT, V(0, 0, -2.6)) end
	local o = beast(6, CFrame.new())
	for _ = 1, 30 do b:step(DT, V(0, 0, -2.6)) hold(o, "holding") o.input.root = o.root CM.update(o.s, DT, o.input) end
	run(4, function()
		b:step(DT, V(0, 0, -2.6))
		b.joints.RS.Transform = b.joints.RS.Transform * ANIM.toJoint(b.joints.RS, { 24, 0, 0 }) -- the near arm held forward, or it hides what there is to see
		b:solve()
		hold(o, "holding")
	end)
end
function SCENES.climb()
	asleep()
	local o = beast(7, wall(-4.4))
	local s, clock = -4.4, 0
	local ways = { { 0.7, 2.3, 0.45 }, { 0.8, 1.7, 0.6 }, { 0.6, 1.8, 0.7 }, { 0.8, TOP + 4.4 - 5.8, 0.75 } }
	run(9.5, function(t)
		dream(DT)
		local go, from = -4.4, 0
		for _, w in ipairs(ways) do go += w[2] * MM.between(t, from + w[1], from + w[1] + w[3]) from += w[1] + w[3] end
		climber(o, go)
		o.input.breath = sleep.breath
		if t > from + 0.5 then hold(o, "feeding") else o.input.mode = nil end
	end)
end
function SCENES.feed()
	asleep()
	local o = beast(7, CFrame.new())
	for _ = 1, 240 do dream(DT) hold(o, "feeding") o.input.root = o.root CM.update(o.s, DT, o.input) end
	run(13, function(t)
		dream(DT)
		o.input.breath = sleep.breath
		hold(o, "feeding")
		return fed(o, t)
	end)
end
function SCENES.letgo()
	asleep()
	local o = beast(7, CFrame.new())
	for _ = 1, 240 do dream(DT) hold(o, "feeding") o.input.root = o.root CM.update(o.s, DT, o.input) end
	local ball
	run(12, function(t)
		sleep.free = math.max(0, t - 2.3) * 1.05
		dream(DT)
		if t < 1.2 then hold(o, "feeding") elseif t < 2.2 then hold(o, "holding") -- the feelers come off first
		elseif t < 6 then
			if not ball then ball = thrown(o.root * CFrame.new(0, 0.5, 0), V(0, 2.5, 3.2), 0) ball.turn = o.root.Rotation ball.t, ball.rolled = 0, 0 end
			o.input = { curl = true, fed = true } -- it has fed: the fed ball takes over in the tumble and swells on the way down
			ball.t += DT
			local p = ball.step()
			if p.Y <= 0.501 then ball.v = V(0, ball.v.Y, ball.v.Z * math.exp(-1.3 * DT)) end
			local wide = (CM.Radius.Fed - CM.Radius.Thin) * MM.smooth(o.s.fed) -- so much higher the bigger ball lies
			ball.rolled += ball.v.Z / (0.5 + wide) * DT
			local turn = CFrame.fromAxisAngle(V(1, 0, 0), ball.rolled - ROLLED.letgo) * yaw(pi)
			o.root = CFrame.new(p + V(0, wide, 0)) * ball.turn:Lerp(turn, MM.between(ball.t, 0, 0.35)) * CFrame.new(0, -0.5, 0)
		else
			o.input = {}
			local flat = o.root.Position
			if flat.Y > 0 then o.root += V(0, -math.min(flat.Y, 0.35 * DT), 0) end -- it unrolls down onto its feet
			if not o.steps then course(o, { { 1.3, 1.6, 0.55, 0.3 }, { 0.7, 3, 0.75, -0.5 }, { 0.6, 3.4, 0.85, 0.4 }, { 0.5, 6, 1.5, 0.2 } }) end
			go(o)
		end
	end)
	if quiet then print("rolled", ball.rolled) end
end

if ARGS[1] == "cost" then
	local o = CM.new(parts, 1)
	for _, case in ipairs({ { "at rest", 0 }, { "running", 6 } }) do
		local n, c, root = 20000, os.clock(), CFrame.new()
		for i = 1, n do root *= CFrame.new(0, 0, -case[2] / 60) CM.update(o, DT, { root = root }) end
		print(string.format("%s: %.0f us a frame", case[1], (os.clock() - c) / n * 1e6))
	end
	return
end
SCENES[ARGS[1]]()
if quiet then
	for title, t in pairs({ ["degrees a frame"] = worst, ["studs"] = slip, ["studs "] = reach, ["studs  "] = sink }) do
		local l = {} for k, x in pairs(t) do table.insert(l, string.format("%s %.3f (%.1f s)", k, x[1], x[2])) end table.sort(l)
		print(title .. ": " .. table.concat(l, ", "))
	end
	return
end
local n, p = {}, {}
for _, name in ipairs(names) do table.insert(n, '"' .. name .. '"') local q = parts[name].pivot table.insert(p, string.format('"%s":[%g,%g,%g]', name, q.X, q.Y, q.Z)) end
print('{"model":"Clinger","men":1,"halo":0.9,"copies":' .. #beasts .. ',"names":[' .. table.concat(n, ",") .. '],"pivots":{' .. table.concat(p, ",") .. '},"marks":[' .. table.concat(marks, ",") .. '],"show":[' .. table.concat(show, ",") .. '],"fed":[' .. table.concat(feds, ",") .. '],"glow":[' .. table.concat(glow, ",") .. '],"frames":[' .. table.concat(frames, ",") .. "]}")
