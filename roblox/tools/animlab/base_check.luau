-- Base movement, measured: how soon the body answers a key, how long it needs to settle, how far planted feet slide
-- in each of the eight directions, how a jump reads, how long a weapon takes to reach its carry.
-- node run.cjs RUNTIME ROOT base_check.luau [Weapon]      (python3 run.py LUAU ROOT base_check.luau works too)
local DT, ACC = 1 / 60, 190 -- a Humanoid gains and loses about 190 studs/s of pace each second
local WEAPONS = ARGS[1] and { ARGS[1] } or { "none", "Dagger", "Sword", "Katana", "Greatsword", "Spear", "Bo", "TwinBlades", "Gladius", "VikingAxe" }
local DIRS = { { "forward", 0, -1 }, { "fwd-right", 0.707, -0.707 }, { "right", 1, 0 }, { "back-right", 0.707, 0.707 }, { "back", 0, 1 }, { "back-left", -0.707, 0.707 }, { "left", -1, 0 }, { "fwd-left", -0.707, -0.707 } }
local FEET = { "RA", "LA" }
local SHOW = { "R", "W", "N", "RE", "RW", "LE", "LW", "RA", "LA" }
local function body(weapon, stance)
	local b = Body.new(weapon ~= "none" and weapon or nil)
	b.stance = stance or "Idle"
	if ARGS[2] == "crouch" then b.low = b.stance == "Guard" and "guard" or weapon == "none" and "free" or "armed" end -- the same checks in a crouch
	b.loco.seed = 3 -- the same idle every run
	return b
end
local function snap(b)
	local s = {}
	for _, k in ipairs(SHOW) do s[k] = b.root.CFrame:PointToObjectSpace(b.parts[k].CFrame.Position) end
	return s
end
-- how far the body is from a remembered picture of itself (studs, the part that moved most; root space)
local function apart(b, s)
	local m = 0
	for _, k in ipairs(SHOW) do m = math.max(m, (b.root.CFrame:PointToObjectSpace(b.parts[k].CFrame.Position) - s[k]).Magnitude) end
	return m
end
local function toward(vel, want) local d = want - vel local m = d.Magnitude local s = ACC * DT return m <= s and want or vel + d * (s / m) end
local function sole(b, k) local cf = b.parts[k].CFrame local low = 1e9
	for sx = -1, 1, 2 do for sz = -1, 1, 2 do low = math.min(low, (cf * Vector3.new(sx * 0.5, -0.15, sz * 0.5)).Y) end end
	return low - (b.pos.Y - 3) end

local out = {}
local function row(...) table.insert(out, table.concat({ ... }, "\t")) end

for _, weapon in ipairs(WEAPONS) do
	-- 1. start from a stand: frames until something has moved 0.12 studs (seen), until a foot is off the ground, until the pace is 90% ----------
	for _, mode in ipairs({ "rest", "guard" }) do
		for _, d in ipairs({ DIRS[1], DIRS[3], DIRS[5] }) do
			local b = body(weapon, mode == "rest" and "Idle" or "Guard")
			local vel = Vector3.zero
			for _ = 1, 90 do b:step(DT, vel) end
			local s0 = snap(b)
			-- the idle itself moves: what it does in the same frames without a key
			local still = 0
			local seen, lift, hipMove
			local want = Vector3.new(d[2], 0, d[3]) * 16
			for f = 1, 40 do
				vel = toward(vel, want)
				b:step(DT, vel)
				local a = apart(b, s0)
				if not seen and a > 0.12 then seen = f end
				if not lift and math.max(sole(b, "RA"), sole(b, "LA")) > 0.1 then lift = f end
			end
			row("start", weapon, mode, d[1], "seen " .. tostring(seen), "foot up " .. tostring(lift))
		end
	end
	-- 2. stop from a run and from a sprint: frames until nothing moves more than 0.01 studs a frame ----------
	for _, sp in ipairs({ 16, 25 }) do
		local b = body(weapon)
		local vel = Vector3.zero
		b.sprinting = sp > 20
		for _ = 1, 100 do vel = toward(vel, Vector3.new(0, 0, -sp)) b:step(DT, vel) end
		local last, quietAt, calm, feetAt = snap(b), nil, 0, nil
		for f = 1, 120 do
			vel = toward(vel, Vector3.zero)
			b:step(DT, vel)
			local a = apart(b, last) last = snap(b)
			if a < 0.012 then calm += 1 if calm == 6 and not quietAt then quietAt = f - 5 end else calm = 0 quietAt = quietAt end
			if not feetAt and vel.Magnitude == 0 and sole(b, "RA") < 0.04 and sole(b, "LA") < 0.04 then feetAt = f end
		end
		row("stop", weapon, "from " .. sp, "both feet down " .. tostring(feetAt), "still " .. tostring(quietAt))
	end
	-- 3. eight directions at a walk, a run and locked-on pace: share of the way a standing foot slides ----------
	for _, sp in ipairs(ARGS[3] and { tonumber(ARGS[3]) } or { 8, 12, 16 }) do
		for _, d in ipairs(DIRS) do
			local b = body(weapon, "Guard")
			local vel, want = Vector3.zero, Vector3.new(d[2], 0, d[3]) * sp
			for _ = 1, 80 do vel = toward(vel, want) b:step(DT, vel) end
			-- (as feet.py counts it: the lowest corner of a standing sole, which a rolling foot keeps in place)
			local function corners(k) local cf, o = b.parts[k].CFrame, {}
				for sx = -1, 1, 2 do for sz = -1, 1, 2 do table.insert(o, cf * Vector3.new(sx * 0.5, -0.15, sz * 0.5)) end end return o end
			local prev, slide, way, clear, under = {}, 0, 0, 0, 0
			local floor = b.pos.Y - 3
			for _, k in ipairs(FEET) do prev[k] = corners(k) end
			local turns, lastPhase = 0, b.loco.phase
			for _ = 1, 180 do
				b:step(DT, vel)
				turns += (b.loco.phase - lastPhase) % (2 * math.pi) lastPhase = b.loco.phase
				way += sp * DT
				local best
				for _, k in ipairs(FEET) do
					local c = corners(k)
					local i, low = 1, 1e9
					for n = 1, 4 do if c[n].Y < low then i, low = n, c[n].Y end end
					under = math.min(under, low - floor)
					if low - floor < 0.06 and prev[k][i].Y - floor < 0.08 then
						local m = Vector3.new(c[i].X - prev[k][i].X, 0, c[i].Z - prev[k][i].Z).Magnitude
						best = best and math.min(best, m) or m
					end
					prev[k] = c
				end
				slide += best or 0
				clear = math.max(clear, math.max(sole(b, "RA"), sole(b, "LA")))
			end
			row("slide", weapon, "pace " .. sp, d[1], string.format("%.1f%%", slide / way * 100), string.format("lift %.2f", clear), string.format("sinks %.2f", -under), string.format("%.1f steps a second", turns / (2 * math.pi) / 3 * 2))
		end
	end
	-- 4. reversal: run forward, then the key the other way; frames until the stride goes the new way ----------
	for _, pair in ipairs({ { 1, 5 }, { 7, 3 }, { 1, 3 } }) do
		local b = body(weapon, "Guard")
		local a, z = DIRS[pair[1]], DIRS[pair[2]]
		local vel = Vector3.zero
		for _ = 1, 90 do vel = toward(vel, Vector3.new(a[2], 0, a[3]) * 14) b:step(DT, vel) end
		local at
		local last, jerk = snap(b), 0
		for f = 1, 60 do
			vel = toward(vel, Vector3.new(z[2], 0, z[3]) * 14)
			b:step(DT, vel)
			local g = b.loco.gait
			if not at and g.alongX * z[2] + g.alongZ * z[3] > 0.9 then at = f end
			jerk = math.max(jerk, apart(b, last)) last = snap(b)
		end
		row("reverse", weapon, a[1] .. " to " .. z[1], "stride follows " .. tostring(at), string.format("fastest part %.2f studs a frame", jerk))
	end
	-- 5. jump on the run and from a stand: frames until the legs show the jump, and from touch-down until the stride is back ----------
	for _, sp in ipairs({ 0, 16 }) do
		local b = body(weapon)
		local vel = Vector3.zero
		for _ = 1, 90 do vel = toward(vel, Vector3.new(0, 0, -sp)) b:step(DT, vel) end
		local s0 = snap(b)
		b.grounded, b.vy = false, 50
		local shown, f = nil, 0
		while true do
			f += 1
			b.vy -= 196.2 * DT
			b:step(DT, vel)
			if not shown and b.loco.air > 0.5 then shown = f end
			if b.pos.Y <= 3 and b.vy < 0 then break end
		end
		local airFrames = f
		b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.grounded, b.vy = true, nil
		local back, deepest, settle = nil, 0, nil
		for g = 1, 70 do
			b:step(DT, vel)
			deepest = math.max(deepest, b.weights.land or 0)
			if not back and b.loco.air < 0.1 and b.weights.legs > 0.9 then back = g end
			if not settle and g > 3 and (b.weights.land or 0) < 0.05 then settle = g end
		end
		row("jump", weapon, sp == 0 and "standing" or "running", "air pose " .. tostring(shown), "in the air " .. airFrames, "legs back " .. tostring(back), string.format("knees give %.2f", deepest), "risen " .. tostring(settle))
	end
	-- 6. the weapon: guard to carry when the sprint begins, carry back to guard when it ends, guard to rest ----------
	if weapon ~= "none" then
		local b = body(weapon, "Guard")
		local vel = Vector3.zero
		for _ = 1, 60 do b:step(DT, vel) end
		b.sprinting = true
		local up
		for f = 1, 90 do vel = toward(vel, Vector3.new(0, 0, -25)) b:step(DT, vel) if not up and b.carryW > 0.9 then up = f end end
		b.sprinting = false
		local down
		for f = 1, 90 do vel = toward(vel, Vector3.new(0, 0, -12)) b:step(DT, vel) if not down and b.carryW < 0.1 then down = f end end
		row("carry", weapon, "to the carry " .. tostring(up), "back to guard " .. tostring(down))
	end
end
print(table.concat(out, "\n"))
