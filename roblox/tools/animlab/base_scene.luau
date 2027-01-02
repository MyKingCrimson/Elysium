-- Records one base-movement moment for stills: node run.cjs RUNTIME ROOT base_scene.luau Weapon what [frames]
-- what: strafe (left, in guard, walking pace), run, sprint, or a Parkour state (vault, vaultside, vaultstep, slide, roll, climb, airdash)
local DT = 1 / 60
local weapon, what = ARGS[1], ARGS[2]
if ARGS[4] then -- a row to try: "class:sx,sy,sz,e,wx,wy,wz"
	local class, list = ARGS[4]:match("^(%w+):(.+)$") local i = 0
	for n in list:gmatch("[^,]+") do i += 1 require({ __mod = "Locomotion" }).LongArm[what][class][i] = tonumber(n) end
end
local b = Body.new(weapon ~= "none" and weapon or nil)
b.loco.seed = 3
local frames = {}
local function run(n, vel, keep) for _ = 1, n do b:step(DT, vel) if keep then table.insert(frames, b:record()) end end end
if what == "strafe" then
	b.stance = "Guard" run(80, Vector3.new(-8, 0, 0)) run(tonumber(ARGS[3] or "40"), Vector3.new(-8, 0, 0), true)
elseif what:sub(1, 6) == "crouch" then
	-- crouch, crouchwalk, crouchleft, crouchback, crouchguard
	local how = weapon == "none" and "free" or "armed"
	if what == "crouchguard" then b.stance, how = "Guard", "guard" else b.stance = "Idle" end
	b.low = how
	local v = what == "crouchwalk" and Vector3.new(0, 0, -8) or what == "crouchleft" and Vector3.new(-8, 0, 0) or what == "crouchback" and Vector3.new(0, 0, 8) or Vector3.zero
	run(90, v) run(tonumber(ARGS[3] or "40"), v, true)
elseif what == "walk" then
	b.stance = "Idle" run(90, Vector3.new(0, 0, -8)) run(tonumber(ARGS[3] or "40"), Vector3.new(0, 0, -8), true)
elseif what == "stop" or what == "turn" then
	-- from a run: the key is let go (stop) or the other way is pressed (turn); the pace changes as a Humanoid's does
	b.stance = "Idle"
	local vel, want = Vector3.new(0, 0, -16), what == "stop" and Vector3.zero or Vector3.new(0, 0, 16)
	run(90, vel)
	for _ = 1, tonumber(ARGS[3] or "50") do
		local d = want - vel local m = d.Magnitude local st = 190 * DT
		vel = m <= st and want or vel + d * (st / m)
		b:step(DT, vel) table.insert(frames, b:record())
	end
elseif what == "landing" then
	b.stance = "Idle"
	local vel = Vector3.new(0, 0, -16)
	run(90, vel)
	b.grounded, b.vy = false, 50
	while true do b.vy -= 196.2 * DT b:step(DT, vel) if b.pos.Y <= 3 and b.vy < 0 then break end end
	b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.grounded, b.vy = true, nil
	run(tonumber(ARGS[3] or "50"), vel, true)
elseif what == "start" or what == "sprintstop" or what == "leap" then
	-- the change itself, at the game's own pace of speeding up (190 studs/s per s)
	b.stance = "Idle"
	local v = what == "sprintstop" and Vector3.new(0, 0, -25) or Vector3.zero
	b.sprinting = what == "sprintstop"
	run(100, v) table.insert(frames, b:record())
	local to = what == "start" and Vector3.new(0, 0, -16) or Vector3.zero
	if what == "leap" then b.grounded, b.vy = false, 50 end
	for _ = 1, tonumber(ARGS[3] or "60") do
		local d = to - v
		v = d.Magnitude <= 190 * DT and to or v + d.Unit * 190 * DT
		if not b.grounded then
			b.vy -= 196.2 * DT
			if b.pos.Y <= 3 and b.vy < 0 then b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.grounded, b.vy = true, nil end
		end
		b:step(DT, v) table.insert(frames, b:record())
	end
elseif what == "run" or what == "sprint" then
	b.stance, b.sprinting = "Idle", what == "sprint"
	local v = Vector3.new(0, 0, what == "sprint" and -25 or -16) run(90, v) run(tonumber(ARGS[3] or "40"), v, true)
else
	b.stance, b.sprinting = "Idle", true
	run(70, Vector3.new(0, 0, -25))
	b.parkour = what
	run(tonumber(ARGS[3] or "30"), Vector3.new(0, 0, what == "climb" and 0 or -25), true)
end
local wd = weapon ~= "none" and require({ __mod = "WeaponData" })[weapon] or {}
print(string.format('{"weapon":"%s","reach":%g,"butt":%g,"floor":%g,"frames":[%s]}', weapon, wd.Reach or 0, wd.Butt or 0.5, 0, table.concat(frames, ",")))
