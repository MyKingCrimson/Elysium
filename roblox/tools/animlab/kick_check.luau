-- How hard each part is kicked, in every change of movement: the largest change of its velocity (a vector, in the body's own space,
-- studs/s) within one frame. Unlike smooth_check it does not take a limb that was already swinging for one that jumps.
--   python3 run.py LUAU ROOT kick_check.luau [Weapon] [Guard]
-- "gait" = the largest kick of the same part in the steady walk or run around the change; over = how many times that; order = the frame in
-- which hips, chest, head, arm, hand have done half of what they turn; late = frames until the last of them rests.
local DT, ACC = 1 / 60, 190
local weapon, stance = ARGS[1] and ARGS[1] ~= "none" and ARGS[1] or nil, ARGS[2] or "Idle"
local PARTS = { "R", "W", "N", "RW", "LW", "RA", "LA" }
local F, B, S, O = Vector3.new(0, 0, -16), Vector3.new(0, 0, 16), Vector3.new(16, 0, 0), Vector3.zero
local function toward(vel, want) local d = want - vel local m = d.Magnitude local s = ACC * DT return m <= s and want or vel + d * (s / m) end
local function at(b) local o = {} for _, k in ipairs(PARTS) do o[k] = b.root.CFrame:PointToObjectSpace(b.parts[k].CFrame.Position) end return o end
local function new() local b = Body.new(weapon) b.stance, b.loco.seed = stance, 3 return b end
local function kicks(shots, from, to)
	local m, when = {}, {}
	for _, k in ipairs(PARTS) do m[k] = 0
		for f = math.max(from, 3), to do
			local a = ((shots[f][k] - shots[f - 1][k]) - (shots[f - 1][k] - shots[f - 2][k])).Magnitude / DT
			if a > m[k] then m[k], when[k] = a, f end
		end
	end
	return m, when
end
local function run(name, v0, v1, air)
	local b, vel, shots = new(), O, {}
	b.sprinting = air == "sprint"
	for f = 1, 150 do vel = toward(vel, v0) b:step(DT, vel) table.insert(shots, at(b)) end
	local from = #shots + 1
	if air == "jump" then
		b.grounded, b.vy = false, 50
		while true do b.vy -= 196.2 * DT b:step(DT, vel) if b.pos.Y <= 3 and b.vy < 0 then break end table.insert(shots, at(b)) end
		local up = #shots
		b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) b.grounded, b.vy = true, nil
		for _ = 1, 110 do b:step(DT, vel) table.insert(shots, at(b)) end
		return { { name .. ", take-off", shots, from, up }, { name .. ", landing", shots, up + 1, #shots } }
	end
	for _ = 1, 110 do vel = toward(vel, v1) b:step(DT, vel) table.insert(shots, at(b)) end
	return { { name, shots, from, #shots } }
end
local function show(list)
	for _, c in ipairs(list) do
		local name, shots, a, z = c[1], c[2], c[3], c[4]
		local g0, g1 = kicks(shots, 90, 150), kicks(shots, #shots - 45, #shots)
		local m, when = kicks(shots, a, math.min(z, a + 50))
		local line = {}
		for _, k in ipairs(PARTS) do local g = math.max(g0[k], g1[k], 0.4) table.insert(line, string.format("%s %.1f/%.1f@%d", k, m[k], g, (when[k] or a) - a + 1)) end
		print(string.format("%-24s %s", name, table.concat(line, "  ")))
	end
end
show(run("start forward", O, F)) show(run("start sideways", O, S)) show(run("start backwards", O, B))
show(run("stop from a walk", F, O)) show(run("stop from a sprint", Vector3.new(0, 0, -25), O, "sprint"))
show(run("turn about", F, B)) show(run("turn to the side", F, S))
show(run("jump, standing", O, O, "jump")) show(run("jump, running", F, F, "jump"))
