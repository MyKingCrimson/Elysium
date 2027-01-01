-- One yardstick for stiffness, over the base movements and the low clips.
--   node run.cjs RUNTIME ROOT smooth_check.luau [Weapon]
-- For every change (a key, a stop, a landing, a clip) it follows hands, feet, head and chest in the body's own space:
--   build    frames the quickest part needs from 10% to 80% of its top speed (under 4 = it jumps)
--   jolt     the largest change of speed in one frame, as a share of the top speed (over 0.45 = a jolt)
--   spread   frames between the first and the last part to get going (under 3 = all at once)
--   settle   frames from the first part at rest to the last one (under 4 = it stops dead)
--   (a change that begins in motion, a stop or a turn, is measured against how fast each part was going in the frame before it:
--   an arm that was swinging already has not jumped)
--   answer   frames from the key until anything has moved (must stay 1 or 2)
-- and for every hold: frozen = the longest run of frames in which nothing moves at all (over 12 = a statue).
local DT, ACC = 1 / 60, 190
local haveLow, LOW = pcall(require, { __mod = "LowStances" }) -- only the low clips need it; the blows run without
local weapon = ARGS[1] and ARGS[1] ~= "none" and ARGS[1] or nil
local PARTS = { "RW", "LW", "RA", "LA", "N", "W" }
local function toward(vel, want) local d = want - vel local m = d.Magnitude local s = ACC * DT return m <= s and want or vel + d * (s / m) end
local TURN = { "W", "N", "RS", "RE", "LS", "LE", "RH", "RK", "LH", "LK" }
local function shot(b, world)
	local s = { turn = {} }
	for _, k in ipairs(TURN) do s.turn[k] = world and b.parts[k].CFrame or b.root.CFrame:ToObjectSpace(b.parts[k].CFrame) end
	for _, k in ipairs(PARTS) do
		local p = k == "TIP" and (b.grip.CFrame * Vector3.new(0, b.wdef.Reach or 1, 0)) or b.parts[k].CFrame.Position
		s[k] = world and p or b.root.CFrame:PointToObjectSpace(p)
	end
	return s
end
-- speeds[k][f] in studs a second
local function speeds(shots)
	local v = {}
	for _, k in ipairs(PARTS) do v[k] = {} for f = 2, #shots do v[k][f - 1] = (shots[f][k] - shots[f - 1][k]).Magnitude / DT end end
	return v
end
local rows = {}
local FEET = { RA = true, LA = true } -- a foot that meets the ground stops in one frame in every step: the jolt of a stride is no flaw (kick_check.luau compares it with the steady gait)
local function measure(name, shots, base, wantSettle, lim)
	lim = lim or { build = 4, jolt = 0.45, spread = 3, settle = 4 }
	local low = string.find(name, "clip") or string.find(name, "crouch")
	-- base: the speeds of the same parts before the change (a walk already moves), taken off so only the change counts
	local v = speeds(shots)
	local n = #shots - 1
	local top, topKey = 0, nil
	local peak = {}
	for _, k in ipairs(PARTS) do peak[k] = 0 for f = 1, n do local s = math.abs(v[k][f] - (base and base[k] or 0)) v[k][f] = s peak[k] = math.max(peak[k], s) end if peak[k] > top and (low or not FEET[k]) then top, topKey = peak[k], k end end
	if top < 0.3 then table.insert(rows, { name, "nothing moves" }) return end
	local f10, f80, jolt, answer, joltAt
	for f = 1, n do
		local s = v[topKey][f]
		if not f10 and s > 0.1 * top then f10 = f end
		if not f80 and s > 0.8 * top then f80 = f end
		local j = f > 1 and math.abs(s - v[topKey][f - 1]) / top or s / top
		if lim.skip and f >= lim.skip[1] and f <= lim.skip[2] then j = 0 end -- a blow is meant to be sudden while it strikes
		if not jolt or j > jolt then jolt, joltAt = j, f end
	end
	-- which part turns when: degrees a second of each part in the body's own space
	local first, last, restFirst, restLast = 1e9, 0, 1e9, 0
	local tv, tpeak, ttop = {}, {}, 0
	for _, k in ipairs(TURN) do
		tv[k], tpeak[k] = {}, 0
		for f = 1, n do
			local d = shots[f].turn[k]:ToObjectSpace(shots[f + 1].turn[k])
			local _, angle = d:ToAxisAngle()
			tv[k][f] = math.deg(math.abs(angle)) / DT
			tpeak[k] = math.max(tpeak[k], tv[k][f])
		end
		ttop = math.max(ttop, tpeak[k])
	end
	for _, k in ipairs(TURN) do
		if tpeak[k] > 0.25 * ttop and tpeak[k] > 20 then
			for f = 1, n do if tv[k][f] > 0.3 * tpeak[k] then first, last = math.min(first, f), math.max(last, f) break end end
			local rest = 0
			for f = n, 1, -1 do if tv[k][f] > math.max(0.08 * tpeak[k], 6) then rest = f break end end
			restFirst, restLast = math.min(restFirst, rest), math.max(restLast, rest)
		end
	end
	if last == 0 then first, restFirst = 0, 0 end
	for f = 1, n do local any = false for _, k in ipairs(PARTS) do if v[k][f] > 0.2 then any = true end end if any then answer = f break end end
	local build, spread, settle = f80 - f10 + 1, last - first, restLast - restFirst
	local fails = {}
	if build < lim.build then table.insert(fails, "jumps") end
	if jolt > lim.jolt then table.insert(fails, "jolt") end
	if spread < lim.spread then table.insert(fails, "all at once") end
	if wantSettle and settle < lim.settle then table.insert(fails, "stops dead") end
	table.insert(rows, { name, string.format("answer %d", answer or -1), string.format("build %d", build), string.format("jolt %.2f at frame %d", jolt, joltAt), string.format("spread %d", spread), string.format("settle %d", settle), string.format("top %s %.1f", topKey, top), #fails > 0 and "FAILS: " .. table.concat(fails, ", ") or "ok" })
end
local function frozen(name, shots)
	local v, run, worst, moved = speeds(shots), 0, 0, 0
	for f = 1, #shots - 1 do
		local m = 0
		for _, k in ipairs(PARTS) do m = math.max(m, v[k][f]) end
		moved = math.max(moved, m)
		if m < 0.02 then run += 1 worst = math.max(worst, run) else run = 0 end
	end
	table.insert(rows, { name, string.format("frozen %d of %d frames", worst, #shots - 1), string.format("liveliest %.2f studs/s", moved), worst > 12 and "FAILS: a statue" or "ok" })
end
local function new(stance) local b = Body.new(weapon) b.stance = stance or "Idle" b.loco.seed = 3 return b end
local function walk(b, vel, want, n, shots) for _ = 1, n do vel = toward(vel, want) b:step(DT, vel) if shots then table.insert(shots, shot(b)) end end return vel end
local function baseOf(b, vel) -- speeds of the parts in the frame before the change
	local s = { shot(b) } for _ = 1, 40 do b:step(DT, vel) table.insert(s, shot(b)) end
	do local v, m = speeds(s), {} for _, k in ipairs(PARTS) do m[k] = v[k][40] end return m end
end

-- the blows of a weapon: node run.cjs RUNTIME ROOT smooth_check.luau Weapon blows [grade] ---------------------------
-- The point of the weapon is followed too. From the first frame to the strike (wind-up) the speed must build and the
-- joints go in turn; the strike itself (HitStart - 2 .. HitEnd) is left out of the jolt; after it the body must settle.
-- "frozen" counts the longest run of frames in which nothing moves: a pause pose should still breathe.
if ARGS[2] == "blows" then
	local MV = require({ __mod = "Movesets" })
	table.insert(PARTS, "TIP")
	local b = Body.new(weapon) b.grade = tonumber(ARGS[3] or "1") b.loco.seed = 3
	for _ = 1, 50 do b:step(DT, Vector3.zero) end
	for _, m in ipairs(MV.moves(b.set)) do
		b:attack(m.slot, m.index)
		local hs, he, len = b.clip.marks.HitStart or 0, b.clip.marks.HitEnd or 0, b.clip.len
		local shots = { shot(b) }
		for _ = 1, len + 24 do b:step(DT, Vector3.zero) table.insert(shots, shot(b)) end
		measure(m.id, shots, nil, true, { build = 3, jolt = 0.45, spread = 3, settle = 4, skip = { hs - 2, he } })
		local whole = {} for f = 1, len do whole[f] = shots[f] end
		frozen(m.id .. ": pauses", whole)
		for _ = 1, 20 do b:step(DT, Vector3.zero) end
	end
	for _, r in ipairs(rows) do print(table.concat(r, "\t")) end
	return
end

-- base movements -----------------------------------------------------------------------------------------------
for _, c in ipairs({ { "start walking", Vector3.zero, Vector3.new(0, 0, -16) }, { "start sideways", Vector3.zero, Vector3.new(16, 0, 0) }, { "start backwards", Vector3.zero, Vector3.new(0, 0, 16) } }) do
	local b = new() local vel = walk(b, Vector3.zero, c[2], 60)
	local shots = { shot(b) } walk(b, vel, c[3], 45, shots)
	measure(c[1], shots)
end
do
	local b = new() local vel = walk(b, Vector3.zero, Vector3.new(0, 0, -16), 90)
	local still = baseOf(b, vel)
	local shots = { shot(b) } walk(b, vel, Vector3.zero, 70, shots)
	measure("stop from a walk", shots, still, true)
	b = new() b.sprinting = true vel = walk(b, Vector3.zero, Vector3.new(0, 0, -25), 120)
	still = baseOf(b, vel)
	shots = { shot(b) } walk(b, vel, Vector3.zero, 80, shots)
	measure("stop from a sprint", shots, still, true)
	b = new() vel = walk(b, Vector3.zero, Vector3.new(0, 0, -16), 90)
	local base = baseOf(b, vel)
	shots = { shot(b) } walk(b, vel, Vector3.new(0, 0, 16), 60, shots)
	measure("turn about", shots, base, true)
	b = new() vel = walk(b, Vector3.zero, Vector3.new(0, 0, -16), 90)
	base = baseOf(b, vel)
	shots = { shot(b) } walk(b, vel, Vector3.new(16, 0, 0), 60, shots)
	measure("turn to the side", shots, base, true)
end
for _, sp in ipairs({ 0, 16 }) do
	local b = new() local vel = walk(b, Vector3.zero, Vector3.new(0, 0, -sp), 90)
	local base = sp > 0 and baseOf(b, vel) or nil
	local shots = { shot(b) }
	b.grounded, b.vy = false, 50
	while true do b.vy -= 196.2 * DT b:step(DT, vel) table.insert(shots, shot(b)) if b.pos.Y <= 3 and b.vy < 0 then break end end
	measure(sp == 0 and "jump, standing: take-off" or "jump, running: take-off", shots, base)
	b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.grounded, b.vy = true, nil
	shots = { shot(b) } for _ = 1, 70 do b:step(DT, vel) table.insert(shots, shot(b)) end
	measure(sp == 0 and "jump, standing: landing" or "jump, running: landing", shots, base, true)
end
do
	local b = new() walk(b, Vector3.zero, Vector3.zero, 60)
	b.low = weapon and "armed" or "free"
	local shots = { shot(b) } walk(b, Vector3.zero, Vector3.zero, 50, shots)
	-- the crouch must be down in about 0.12 s: the answer to the key comes before a smoother curve, so it has its own limit
	local QUICK = { build = 3, jolt = 0.5, spread = 2, settle = 4 }
	measure("crouch: going down", shots, nil, true, QUICK)
	b.low = nil
	shots = { shot(b) } walk(b, Vector3.zero, Vector3.zero, 50, shots)
	measure("crouch: standing up", shots, nil, true, QUICK)
end
-- the low clips ---------------------------------------------------------------------------------------------------
for _, name in ipairs({ "sitdown", "situp", "liedown", "crawl", "flinch", "lift" }) do
	local b = new() walk(b, Vector3.zero, Vector3.zero, 40)
	if name == "situp" then b:play(LOW.clip("sitdown", b:stancePose()), nil, 6) walk(b, Vector3.zero, Vector3.zero, 90) end
	if name == "crawl" then b:play(LOW.clip("liedown", b:stancePose()), nil, 6) walk(b, Vector3.zero, Vector3.zero, 100) end
	local c = LOW.clip(name, b:stancePose())
	b:play(c, nil, 6)
	local shots = { shot(b, true) } for _ = 1, c.len + 30 do b:step(DT, Vector3.zero) table.insert(shots, shot(b, true)) end
	measure("clip " .. name, shots, nil, name ~= "crawl")
	if name ~= "crawl" then
		local inside = {} for f = 8, c.len - 4 do table.insert(inside, shots[f]) end
		frozen("clip " .. name .. ": inside the clip", inside)
	end
end
-- holds -----------------------------------------------------------------------------------------------------------
local function hold(name, prepare)
	local b = new() walk(b, Vector3.zero, Vector3.zero, 40) prepare(b) walk(b, Vector3.zero, Vector3.zero, 150)
	local shots = { shot(b, true) } for _ = 1, 180 do b:step(DT, Vector3.zero) table.insert(shots, shot(b, true)) end
	frozen("hold: " .. name, shots)
end
hold("standing", function() end)
hold("guard", function(b) b.stance = "Guard" end)
hold("crouched", function(b) b.low = weapon and "armed" or "free" end)
hold("sitting", function(b) b:play(LOW.clip("sitdown", b:stancePose()), nil, 6) end)
hold("lying", function(b) b:play(LOW.clip("liedown", b:stancePose()), nil, 6) end)
hold("carried", function(b) b:play(LOW.clip("carried", b:stancePose()), nil, 6) end)
hold("flat, out cold", function(b) b:play(LOW.clip("flat", b:stancePose()), nil, 6) end)
hold("after the lift", function(b) b:play(LOW.clip("lift", b:stancePose()), nil, 6) end)
for _, r in ipairs(rows) do print(table.concat(r, "\t")) end
