-- Scripted scenes. ARGS[1] = scene name; prints JSON { weapon, off, fps, frames, marks }.
local scene = ARGS[1]
local weapon = ARGS[2]
if weapon == "" or weapon == "none" then weapon = nil end
local FPS = 60
local b = Body.new(weapon)
local frames, marks = {}, {}
local DT = 1 / FPS
local vel = Vector3.zero
local function run(n, fn)
	for i = 1, n do
		if fn then fn(i / n, i) end
		b:step(DT, vel)
		table.insert(frames, b:record())
	end
end
local function mark(s) table.insert(marks, string.format('[%d,"%s"]', #frames, s)) end
-- the player's speed changes the way a Humanoid's does: quickly, not at once
local function go(speed, dir, n, sprint)
	b.sprinting = sprint
	local want = (dir or Vector3.new(0, 0, -1)) * speed
	run(n, function() local d = want - vel local m = d.Magnitude local s = 190 * DT vel = m <= s and want or vel + d * (s / m) end)
end
local S = {}
S.gait = function() -- idle, walk, run, sprint, stop
	b.stance = "Idle"
	run(40) mark("idle") run(80) mark("walk") go(8, nil, 110) mark("run") go(16, nil, 100) mark("sprint") go(25, nil, 100, true) mark("stop") go(0, nil, 50)
end
S.walk = function() b.stance = "Idle" go(8, nil, 60) frames = {} go(8, nil, 120) end
S.run = function() b.stance = "Idle" go(16, nil, 60) frames = {} go(16, nil, 120) end
S.sprint = function() b.stance = "Idle" go(25, nil, 60, true) frames = {} go(25, nil, 120, true) end
S.idle = function() b.stance = "Idle" run(60) frames = {} run(600) end
S.strafe = function() go(12, Vector3.new(1, 0, 0), 70) go(12, Vector3.new(-1, 0, 0), 70) go(9, Vector3.new(0, 0, 1), 70) go(12, Vector3.new(0.7, 0, -0.7), 70) go(0, nil, 30) end
S.turn = function() b.stance = "Idle" go(16, nil, 70)
	mark("turn") run(1, function() b.head = math.pi end) go(16, Vector3.new(0, 0, 1), 80)
	run(90, function(u) local a = math.pi + u * math.pi * 1.5 b.head = a vel = CFrame.Angles(0, a, 0).LookVector * 16 end) end
S.combo = function()
	run(30)
	local n = #b.set.Light
	for i = 1, n do
		mark("light " .. i)
		b:attack("Light", i)
		run(b.clip.len - 1)
	end
	run(20) mark("heavy") b:attack("Heavy") run(b.clip.len) run(30)
end
S.move = function() run(20) b:attack(ARGS[3], tonumber(ARGS[4] or "1")) run(b.clip.len) run(20) end
S.react = function()
	run(20)
	for _, r in ipairs({ { "stagger", 0.55, 40 }, { "knockdown", 1.0, 60 }, { "getup", 0.6, 50 }, { "death", 1.3, 100 } }) do mark(r[1]) b:react(r[1], r[2]) run(r[3]) end
end
S.dash = function()
	for _, d in ipairs({ { "roll", 1, 0, 26, 16 }, { "roll", 0, 1, 26, 16 }, { "charge", 1, 0, 20, 11 }, { "slide", 1, 0, 30, 19 }, { "backflip", -1, 0, 28, 13 } }) do
		run(25) mark(d[1])
		require({ __mod = "Locomotion" }).dash(b.loco, d[4] / 60, d[1], d[2], d[3])
		local dir, last = Vector3.new(d[3], 0, -d[2]), 0
		run(d[4], function(u) local s = require({ __mod = "Clips" }).track(require({ __mod = "AnimConfig" }).Dash.Curve, u) vel = dir * ((s - last) * d[5] / DT) last = s end)
		vel = Vector3.zero
	end
	run(30)
end
S.jump = function() b.stance = "Idle" go(16, nil, 50) b.vy = 50 b.grounded = false
	run(400, function() if b.grounded then return end b.vy -= 196 * DT if b.pos.Y <= 3 and b.vy < 0 then b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.vy = 0 b.grounded = true end end)
end
S.parkour = function() for _, p in ipairs({ "wallrunR", "climb", "kick", "airdash", "slide", "vault", "vaultside", "vaultstep", "roll", "swing", "hang", "perch", "reel" }) do mark(p) b.parkour = p run(40) b.parkour = nil run(12) end end
S[scene]()
local o = b.wdef and b.wdef.OffHand
print(string.format('{"weapon":"%s","off":"%s","marks":[%s],"frames":[%s]}', b.wdef and b.wdef.Model or "", o and o.Model or "", table.concat(marks, ","), table.concat(frames, ",")))
