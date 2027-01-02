-- Scripted scenes. ARGS[1] = scene name; prints JSON { weapon, off, fps, frames, marks }.
local scene = ARGS[1]
local weapon = ARGS[2]
if weapon == "" or weapon == "none" then weapon = nil end
local FPS = 60
local b = Body.new(weapon)
b.load = tonumber(ARGS[3] or "") -- heavy armour, 0 to 1 (a move's name for S.move)
local frames, marks, cams = {}, {}, {}
local camYaw, camOn = 0, nil -- the game's own camera, behind the player and slow to follow: view it with "cam":1
local DT = 1 / FPS
local vel = Vector3.zero
local foe, foeFrames = nil, {} -- the other fighter of S.duel
local function run(n, fn)
	for i = 1, n do
		if fn then fn(i / n, i) end
		b:step(DT, vel)
		table.insert(frames, b:record())
		if foe then foe:step(DT) table.insert(foeFrames, foe:record()) end
		local off = ((camOn or b.head) - camYaw + math.pi) % (2 * math.pi) - math.pi
		camYaw += off * (1 - math.exp(-2.2 * DT))
		table.insert(cams, string.format("[%.3f,%.3f,%.3f,%.4f]", b.pos.X, b.pos.Y + 1.5, b.pos.Z, camYaw))
	end
end
local function mark(s) table.insert(marks, string.format('[%d,"%s"]', #frames, s)) end
-- the player's speed changes the way a Humanoid's does: quickly, not at once
local function go(speed, dir, n, sprint)
	b.sprinting = sprint
	local want = (dir or Vector3.new(0, 0, -1)) * speed
	run(n, function() local d = want - vel local m = d.Magnitude local s = 190 * DT vel = m <= s and want or vel + d * (s / m) end)
end
-- Boxes to draw: x, y, z of the middle, then the size. render.cjs reads them from the record.
local props = {}
local function box(x, y, z, sx, sy, sz) table.insert(props, string.format("[%g,%g,%g,%g,%g,%g]", x, y, z, sx, sy, sz)) end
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
	mark("turn") local n = 0 local want = Vector3.new(0, 0, 16)
	run(80, function() n += 1 b.head = math.pi * math.min(1, n / 10) local d = want - vel local m = d.Magnitude vel = m <= 190 * DT and want or vel + d * (190 * DT / m) end) -- (a Humanoid turns round in about a sixth of a second)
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
-- Two fighters. ARGS[3] = the other's weapon, ARGS[4] = the exchange, for instance "Light1:hit Light2:block Heavy:parry Skill:miss":
-- each blow of b and what the other one does. The blow meets the body where its weapon first touches it, then both stand still for the
-- game's own hit-stop.
S.duel = function()
	local KIN, CLIPS, SETS, FEEL = require({ __mod = "Kinematics" }), require({ __mod = "Clips" }), require({ __mod = "Movesets" }), require({ __mod = "AnimConfig" }).Feel
	local rig = KIN.stockRig(1)
	foe = Body.new(ARGS[3])
	foe.head = math.pi
	local gap = tonumber(ARGS[5] or "7")
	local function touches() -- does the weapon pass within reach of the other's body this frame?
		local f = (b.t - b.t0) * 60
		local pose, roll, yaw = CLIPS.sample(b.clip, f, {})
		pose.yaw = yaw
		local base, tip = KIN.striker(rig, pose, b.wdef, b.move.src, roll)
		if not base then return false end
		for i = 0, 8 do
			local p = b.root.CFrame * base:Lerp(tip, i / 8)
			local dy = p.Y - math.clamp(p.Y, foe.pos.Y - 2.7, foe.pos.Y + 2.2)
			if Vector3.new(p.X - foe.pos.X, dy, p.Z - foe.pos.Z).Magnitude < 1.35 then return true end
		end
		return false
	end
	local function place(d) foe.pos = Vector3.new(b.pos.X, 3, b.pos.Z - d) end
	place(gap) run(1) foe.loco = b.loco and foe.loco
	run(40)
	for slot, i, what in string.gmatch(ARGS[4], "(%a+)(%d*):(%a+)") do
		local move = SETS.move(b.set, slot, tonumber(i) or 1)
		mark(move.id)
		b:attack(slot, tonumber(i) or 1)
		local clip = b.clip
		local parryAt = what == "parry" and clip.marks.HitStart - 5
		if what == "block" then foe:setStance("Block") end
		local met = false
		for f = 1, clip.len do
			if parryAt == f then foe:play(SETS.parryClip(foe.set), nil, 3) end
			run(1)
			-- an attack stops short of the opponent's middle
			if foe.pos.Z > b.pos.Z - 3 then b.pos = Vector3.new(b.pos.X, b.pos.Y, foe.pos.Z + 3) end
			if not met and what ~= "miss" and b.clip and f >= clip.marks.HitStart and f <= clip.marks.HitEnd + 1 and touches() then
				met = true
				local stop = what == "hit" and FEEL.HitStop[move.kind] or FEEL.HitStop[what] or 3
				for _ = 1, stop do
					table.insert(frames, frames[#frames]) table.insert(foeFrames, foeFrames[#foeFrames]) table.insert(cams, cams[#cams])
				end
				if what == "hit" then foe:react("stagger", move.kind == "light" and 0.4 or 0.6)
				elseif what == "parry" then b:react("stagger", 0.7) for _ = 1, 42 do run(1) end break end
			end
		end
		if what == "block" then foe:setStance("Guard") end
	end
	run(40)
end
S.move = function() run(20) b:attack(ARGS[3], tonumber(ARGS[4] or "1")) run(b.clip.len) run(20) end
-- the blow out of a sprint or out of a jump (the button 8 frames after the take-off), against somebody who stands still. ARGS[4] = how far off he stands at the button
local function against(dist) foe = Body.new("Sword") foe.head = math.pi foe.pos = Vector3.new(b.pos.X, 3, b.pos.Z - dist) foeFrames = {} frames = {} cams = {} end
S.parried = function() -- what a parried attacker shows in the game today: the blow drags for a moment and fades (without the small pose laid on top)
	run(20) against(tonumber(ARGS[4] or "6")) run(4) mark("today") b:attack("Skill")
	local hit = b.clip.marks.HitStart
	for i = 1, hit do if i == hit - 5 then foe:play(require({ __mod = "Movesets" }).parryClip(foe.set), nil, 3) end run(1) end
	local f = (b.t - b.t0) * 60 b.rate = 0.35 b.t0 = b.t - f / 60 / 0.35
	run(13) b:fade(10) b.clip, b.move, b.rate = nil, nil, 1 run(50)
end
-- a blow that steel stops. ARGS: weapon, "", "Light2"|"Heavy"|"Skill", block|parry, new|old, distance. The blow meets the body where its weapon first touches it
S.stopped = function()
	local R_ = function(n) return require({ __mod = n }) end
	local KIN, CLIPS, SETS, CFG, BOX, REC = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("AnimConfig"), R_("HitboxData"), R_("Recoil")
	local slot, i = string.match(ARGS[4], "(%a+)(%d*)") local what, new = ARGS[5], ARGS[6] == "new"
	local rig = KIN.stockRig(1)
	run(10) against(tonumber(ARGS[7] or "") or 2.4 + (b.wdef.Reach or 3) * 0.72)
	if what == "block" then foe:setStance("Block") end
	run(14) mark(SETS.move(b.set, slot, tonumber(i) or 1).id)
	b:attack(slot, tonumber(i) or 1)
	local clip, met = b.clip, nil
	local guardUp = SETS.parryClip(foe.set)
	for f = 1, clip.len do
		if what == "parry" and f == clip.marks.HitStart - 5 then foe:play(guardUp, nil, 3) end
		run(1)
		local near = CFG.stepGap(b.move, CFG.Step.Body)
		if b.pos.Z < foe.pos.Z + near then b.pos = Vector3.new(b.pos.X, b.pos.Y, foe.pos.Z + near) end
		if f >= clip.marks.HitStart - 0.5 and f <= clip.marks.HitEnd + 1 then
			for q = f - 0.75, f, 0.25 do
				local pose, roll, yaw = CLIPS.sample(clip, q, {}) pose.yaw = yaw
				local from, to = KIN.striker(rig, pose, b.wdef, b.move.src, roll)
				if from and BOX.bodyGap(KIN.segDist, foe.root.CFrame, 1, "stand", b.root.CFrame * from, b.root.CFrame * to) <= BOX.radius(b.wname, b.move.src) then met = q break end
			end
			if met then break end
		end
	end
	if not met then mark("MISSED") met = clip.marks.HitStart end
	mark("met")
	if what == "block" then
		if new then foe.flinch = { def = R_("HitReactions").Event.Blocked, t0 = foe.t } end
		b.t0 = b.t - met / 60
		if new then b.bounce = REC.start(clip, met, b.wdef, b.move, CFG.Recoil.Block.Tip) end
		for _ = 1, CFG.Feel.HitStop.block do b.t0 += 1 / 60 run(1) end
		run(math.floor(clip.len - met))
	else
		foe:fade(CFG.Keying.BlendOut) foe.clip = nil
		if new then b.bounce = REC.start(clip, met, b.wdef, b.move, CFG.Recoil.Parry.Tip) b.bounce.t0, b.bounce.total = b.t, 40
			foe.flinch = { def = R_("HitReactions").Event.Parry, t0 = foe.t }
			local P, gone = CFG.Recoil.Parry.Push, 0
			run(P.frames, function(u) local to = P.dist * (1 - (1 - u) ^ 2) b.pos += Vector3.new(0, 0, to - gone) gone = to end)
		else b.rate = 0.35 b.t0 = b.t - met / 60 / 0.35 run(13) b:fade(10) b.clip, b.move, b.rate = nil, nil, 1 end
		run(50)
	end
	run(20)
end
S.runin = function() go(25, nil, 60, true) against(tonumber(ARGS[4] or "9")) run(3) mark("old") b:attack("Sprint") vel = Vector3.zero run(b.clip.len) end
S.jumpin = function() go(12, nil, 40) against(tonumber(ARGS[4] or "9")) b.vy, b.grounded = 50, false
	local function fall() if not b.grounded then b.vy -= 196.2 * DT if b.pos.Y <= 3.05 and b.vy < 0 then b.grounded, b.vy, vel, b.pos = true, 0, Vector3.zero, Vector3.new(b.pos.X, 3, b.pos.Z) end end end
	run(8, fall) mark("old") b:attack("Air") run(b.clip.len, fall) end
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
-- turning on the spot, and steps of every length to a stop
S.spot = function() b.stance = "Idle" run(20) local a = 0
	for _, turn in ipairs({ 40, -90, 170 }) do local from = a a += math.rad(turn) run(10, function(u) b.head = from + (a - from) * u end) run(45) end
	local ahead = CFrame.Angles(0, a, 0).LookVector for _, d in ipairs({ { 16, 9 }, { 25, 20 }, { 6, 30 } }) do go(d[1], ahead, d[2]) go(0, nil, 45) end end
-- ground that is not flat: a ramp up, a landing, stairs down, stairs up, a ramp down (along -Z), props to match
local function hills(b, own)
	local list = own or { { "ramp", 10, 6, 0, 3.4 }, { "flat", 6 }, { "stairs", 8, 1.2, 3.4, 0 }, { "flat", 6 }, { "stairs", 8, 1.2, 0, 3.4 }, { "flat", 6 }, { "ramp", 10, 6, 3.4, 0 } }
	local z, h, segs = 8, 0, {}
	for _, e in ipairs(list) do
		local to = e[1] == "flat" and h or e[5]
		table.insert(segs, { e[1], z, z + e[2], h, to }) z += e[2] h = to
	end
	for _, g in ipairs(segs) do
		if g[1] == "stairs" then for i = 0, 7 do local y = g[4] + (g[5] - g[4]) * (g[5] > g[4] and i + 1 or i) / 8 if y > 0 then box(0, y / 2, -(g[2] + (i + 0.5) * (g[3] - g[2]) / 8), 8, y, (g[3] - g[2]) / 8) end end
		elseif g[4] == g[5] then if g[4] > 0 then box(0, g[4] / 2, -(g[2] + g[3]) / 2, 8, g[4], g[3] - g[2]) end
		else local n = 40 for i = 0, n - 1 do local y = g[4] + (g[5] - g[4]) * (i + 0.5) / n box(0, y / 2, -(g[2] + (i + 0.5) * (g[3] - g[2]) / n), 8, y, (g[3] - g[2]) / n) end end
	end
	b.floor = function(x, zz)
		local d = -zz
		for _, g in ipairs(segs) do
			if d >= g[2] and d < g[3] then
				local u = (d - g[2]) / (g[3] - g[2])
				if g[1] == "stairs" then local i = math.floor(u * 8) return g[4] + (g[5] - g[4]) * (g[5] > g[4] and i + 1 or i) / 8, Vector3.new(0, 1, 0) end
				local k = (g[5] - g[4]) / (g[3] - g[2]) local m = math.sqrt(1 + k * k)
				return g[4] + (g[5] - g[4]) * u, Vector3.new(0, 1 / m, k / m)
			end
		end
		return 0, Vector3.new(0, 1, 0)
	end
end
S.hills = function() b.stance = "Idle" hills(b) go(8, nil, 40) go(tonumber(ARGS[3] or "16"), nil, ARGS[3] and math.floor(4200 / tonumber(ARGS[3])) or 262) go(0, nil, 30) end
-- the map's worst: city stairs (steps 1.5 high, 3.1 deep) and an elven path of 44 degrees
S.steep = function() b.stance = "Idle" hills(b, { { "stairs", 24.8, 1.5, 0, 12 }, { "flat", 8 }, { "stairs", 24.8, 1.5, 12, 0 }, { "flat", 8 }, { "ramp", 12, 1, 0, 11.6 }, { "flat", 8 }, { "ramp", 12, 1, 11.6, 0 } }) go(8, nil, 40) go(16, nil, 400) go(0, nil, 30) end
S.hillstand = function() b.stance = "Idle" hills(b) b.pos = Vector3.new(0, 4.7, -13) run(60) b.pos = Vector3.new(0, 5, -28.5) run(60) end
S.hop = function() b.stance = "Idle" run(20) for _, v in ipairs({ 50, 50 }) do b.vy = v b.grounded = false
	run(75, function() if b.grounded then return end b.vy -= 196 * DT if b.pos.Y <= 3 and b.vy < 0 then b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.vy = 0 b.grounded = true end end) end end
S.jump = function() b.stance = "Idle" go(16, nil, 50) b.vy = 50 b.grounded = false
	run(400, function() if b.grounded then return end b.vy -= 196 * DT if b.pos.Y <= 3 and b.vy < 0 then b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.vy = 0 b.grounded = true end end)
end
-- carried up by warm air and set down again (attribute Lifted, the Diamond Cave's breath)
S.lifted = function() b.stance = ARGS[3] == "guard" and "Guard" or "Idle" run(30) mark("taken") b.lifted, b.grounded, b.vy = true, false, 17
	run(130, function(u) b.vy += (34 - b.vy) * 0.08 end) mark("carried") vel = Vector3.new(0, 0, -22) run(40, function() b.vy += (0 - b.vy) * 0.2 end)
	mark("set down") vel = Vector3.zero run(400, function() if b.grounded then return end b.vy += (-(b.pos.Y > 12 and 40 or 7) - b.vy) * 0.2 if b.pos.Y <= 3 then b.pos, b.vy, b.grounded, b.lifted = Vector3.new(b.pos.X, 3, b.pos.Z), 0, true, nil mark("down") end end)
end
S.parkour = function() for _, p in ipairs({ "wallrunR", "climb", "kick", "airdash", "slide", "vault", "vaultside", "vaultstep", "roll", "swing", "hang", "perch", "reel" }) do mark(p) b.parkour = p run(40) b.parkour = nil run(12) end end
local CL, AC, LO = require({ __mod = "Clips" }), require({ __mod = "AnimConfig" }), require({ __mod = "Locomotion" })
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
-- one dash the way CombatClient moves the body: eased distance, steps while it lasts
local function dash(kind, f, s, name)
	local d = AC.Dash.Kinds[kind]
	mark(name or kind)
	LO.dash(b.loco, d.frames / FPS, kind, f, s)
	local dir = CFrame.Angles(0, b.head, 0):VectorToWorldSpace(Vector3.new(s, 0, -f))
	local last = 0
	run(d.frames, function(u, i)
		local x
		if d.teleportAt then x = i >= d.teleportAt and 1 or 0 else x = CL.track(AC.Dash.Curve, u) end
		vel = dir * ((x - last) * d.dist / DT) last = x
	end)
	vel = Vector3.zero
end
S.dashes = function()
	for _, d in ipairs({ { "roll", 1, 0, "Roll" }, { "roll", 0, 1, "Side-hop right" }, { "roll", 0, -1, "Side-hop left" }, { "backflip", -1, 0, "Backflip" }, { "charge", 1, 0, "Shoulder charge" }, { "blink", 1, 0, "Blink step" } }) do
		mark("") run(26) dash(d[1], d[2], d[3], d[4]) run(24)
	end
	mark("") go(25, nil, 55, true) dash("slide", 1, 0, "Slide") go(0, nil, 40)
end
S.dashends = function() -- every dash out of a run and a sprint, into a run, a sprint and a stand, in and out of a fight
	for _, stance in ipairs({ "Guard", "Idle" }) do
		for _, d in ipairs({ { "charge", 1, 0 }, { "roll", 1, 0 }, { "roll", 0, 1 }, { "roll", 0, -1 }, { "backflip", -1, 0 }, { "slide", 1, 0 } }) do
			for _, after in ipairs({ { 0 }, { 16 }, { 25, true } }) do
				b.stance = stance mark("") go(16, nil, 30, after[2])
				dash(d[1], d[2], d[3], stance .. " " .. d[1] .. d[3] .. " to " .. after[1])
				go(after[1], nil, 40, after[2])
			end
		end
	end
end
S.cloak = function() -- what a cloak is judged by; the last part is meant for wind (cloth/offline-tests/run.py)
	b.stance = "Idle"
	run(30) mark("Standing") run(50) mark("Walk") go(8, nil, 110) mark("Run") go(16, nil, 120) mark("Sprint") go(25, nil, 110, true) mark("Stop") go(0, nil, 70)
	dash("charge", 1, 0, "Dash") mark("") run(40) dash("roll", 1, 0, "Roll") mark("") run(40)
	b.stance = nil
	for i = 1, 3 do mark("Attack") b:attack("Light", i) run(b.clip.len - 1) end
	mark("") run(40) b.stance = "Idle"
	local function round(turn, n, speed, on, sprint) -- turns on the way, as fast as a player throws the camera about
		local from = b.head
		run(n, function(u) b.head = from + turn * u vel = CFrame.Angles(0, b.head, 0).LookVector * speed end)
		go(speed, CFrame.Angles(0, b.head, 0).LookVector, on, sprint)
	end
	go(25, nil, 40, true) mark("Sharp turn") round(math.pi / 2, 8, 25, 40, true) mark("Back the other way") round(-math.pi, 12, 16, 45) mark("Turning on the spot") go(0, nil, 20) round(math.pi, 24, 0, 40) round(-math.pi / 2, 24, 0, 40)
	mark("Standing in the wind") run(240)
end
-- a course: three vaults, a wall run, the kick-off, an air dash, a landing roll, a slide, a run up a wall
local function air(vx, vy, vz, n, pk, g, stop)
	for i = 1, n do
		run(1, function() b.vy = vy b.grounded = false b.parkour = type(pk) == "function" and pk(i) or type(pk) == "string" and pk or nil vel = Vector3.new(vx, 0, vz) end)
		vy -= (g or 196) * DT
		if stop and b.pos.Y <= stop and vy < 0 then b.pos = Vector3.new(b.pos.X, stop, b.pos.Z) break end
	end
	b.vy = nil
	return vy
end
local function vault(kind, name, high, deep, speed)
	local Z = b.pos.Z - 14 -- the near face
	box(0, high / 2, Z - deep / 2, 9, high, deep)
	while b.pos.Z > Z + 2.6 do go(speed, nil, 1, true) end
	mark(name)
	local VC = { vaultstep = 2.2, vaultside = 2.0, vault = 1.9 }
	local MT = { vaultstep = 0.14, vaultside = 0.22, vault = 0.28 }
	local a, z = b.pos.Z, Z - deep - 1.3
	local T = math.clamp((a - z) / speed, MT[kind], 0.5)
	local n = math.floor(T * FPS + 0.5)
	local y0, top = 3, high + VC[kind]
	for i = 1, n do
		run(1, function() b.parkour = kind b.grounded = false
			local function at(u) return y0 + (math.max(top, y0) - y0) * math.sin(math.pi * u) end
			b.vy = (at(i / n) - at((i - 1) / n)) / DT vel = Vector3.new(0, 0, (z - a) / T) end)
	end
	b.parkour, b.vy, b.grounded = nil, nil, true
	b.pos = Vector3.new(b.pos.X, 3, b.pos.Z)
	vel = Vector3.new(0, 0, -speed)
	mark("") go(speed, nil, 22, true)
end
local function wallRun(side)
	local z = b.pos.Z
	box(side * 2.45, 6, z - 34, 2, 12, 60)
	go(26, nil, 10, true)
	run(4, function() b.vy = 42 b.grounded = false vel = Vector3.new(0, 0, -28) end)
	mark("Wall run")
	local vy = air(0, 5, -30, 62, side > 0 and "wallrunR" or "wallrunL", 13)
	mark("Kick-off")
	vy = air(-22 * side, 30, -27, 24, "kick", 120)
	mark("Air dash")
	air(-4 * side, 10, -38, 21, "airdash", 30)
	mark("") air(-2 * side, -10, -30, 60, nil, 196, 3)
	mark("Landing roll")
	b.grounded = true
	run(27, function() b.parkour = "roll" vel = Vector3.new(0, 0, -24) end)
	b.parkour = nil
	mark("") go(24, nil, 20, true)
end
-- the way a player runs about: the stick points somewhere, the Humanoid turns and gathers speed by itself
local function steer(angle, speed, n, sprint)
	b.sprinting = sprint
	run(n, function(u)
		local a = type(angle) == "function" and angle(u) or angle
		if speed > 0 then
			local off = (a - b.head + math.pi) % (2 * math.pi) - math.pi
			b.head += math.clamp(off, -18 * DT, 18 * DT)
		end
		local want = CFrame.Angles(0, a, 0).LookVector * speed
		local d = want - vel
		local m = d.Magnitude
		vel = m <= 190 * DT and want or vel + d * (190 * DT / m)
		if not b.grounded then
			b.vy -= 196 * DT
			if b.pos.Y + b.vy * DT <= 3 and b.vy < 0 then b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.vy = nil b.grounded = true end
		end
	end)
end
local function jump() b.vy = 50 b.grounded = false end
S.free = function()
	b.stance = "Idle"
	steer(0, 0, 40)
	mark("Off from a stand") steer(0, 16, 55)
	mark("Weaving") steer(function(u) return 0.9 * math.sin(u * math.pi * 4) end, 16, 150)
	mark("Sprint") steer(0, 25, 75, true)
	mark("Sharp turn") steer(math.pi, 25, 70, true)
	mark("Leap") jump() steer(math.pi, 25, 55, true)
	mark("And again") jump() steer(math.pi, 25, 60, true)
	mark("Stop") steer(math.pi, 0, 55)
	mark("Jump from a stand") jump() steer(math.pi, 0, 60)
	mark("Turning round") steer(math.pi / 2, 16, 14) steer(math.pi / 2, 0, 40)
	mark("Walk") steer(math.pi / 2, 8, 100) steer(math.pi / 2, 0, 45)
end
S.traverse = function()
	b.stance = "Idle" b.sprinting = true
	go(26, nil, 45, true)
	vault("vaultstep", "Step-over", 1.6, 1.2, 26)
	vault("vaultside", "Speed vault", 3, 1.6, 26)
	vault("vault", "Two-hand vault", 4.4, 2.2, 24)
	wallRun(-1)
	mark("Slide") for i = 1, 60 do run(1, function() b.parkour = "slide" vel = Vector3.new(0, 0, -(30 - 11 * i / 60)) end) end
	b.parkour = nil mark("") go(24, nil, 30, true)
	local z = b.pos.Z - 10
	box(0, 8, z - 1, 12, 16, 2)
	while b.pos.Z > z + 1.35 do go(24, nil, 1, true) end
	mark("Run up the wall") vel = Vector3.zero
	run(38, function(u) b.parkour = "climb" b.grounded = false b.vy = 24 * (1 - u) vel = Vector3.zero end)
	mark("Kick back") air(0, 34, 30, 60, function(i) return i <= 18 and "kick" or nil end, 196, 3)
	b.grounded, b.sprinting = true, false
	mark("") go(0, nil, 40)
end
S[scene]()
local o = b.wdef and b.wdef.OffHand
print(string.format('{"weapon":"%s","off":"%s","kind":"%s","two":%s,"props":[%s],"marks":[%s],"cams":[%s],"frames":[%s]%s}', b.wdef and b.wdef.Model or "", o and o.Model or "", o and o.Kind or "", tostring(b.wdef ~= nil and b.wdef.LeftHand ~= nil), table.concat(props, ","), table.concat(marks, ","), table.concat(cams, ","), table.concat(frames, ","),
	foe and string.format(',"foe":{"weapon":"%s","off":"%s","frames":[%s]}', foe.wdef and foe.wdef.Model or "", foe.wdef and foe.wdef.OffHand and foe.wdef.OffHand.Model or "", table.concat(foeFrames, ",")) or ""))
