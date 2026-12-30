-- A storm cutter in a gale: walk, run, a sea that throws you down the deck, a shroud to hold on to, run on. Args: rough speed heading t0 seconds
local SEA, SIMS, DK = require({ __mod = "Sea" }), require({ __mod = "ShipSim" }), require({ __mod = "ShipDeck" })
local rough, speed, a, T0, long = tonumber(ARGS[1] or 1.4), tonumber(ARGS[2] or 26), tonumber(ARGS[3] or 3.82), tonumber(ARGS[4] or 58), tonumber(ARGS[5] or 22)
SEA.setClock(0, 1) SEA.setRough(rough, rough, 0, 1)
local sea = { height = function(x, z, t) return (SEA.height(x, z, t)) end, ground = function() return -500 end }
local c, n = math.cos(a), math.sin(a)
local X0, Z0 = tonumber(ARGS[6] or -14848), tonumber(ARGS[7] or 1792) -- where she is at T0
local hull, early = "StormCutter", 12
local s = SIMS.new(hull, X0 - c * speed * early, Z0 + n * speed * early, a + math.pi * 1.5, T0 - early)
s.y = SEA.height(s.x, s.z, s.t)
local steps = 0
local function sail(count)
	for _ = 1, count do
		SIMS.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, 1 / 120)
		steps += 1
		local at = steps / 120 - early
		s.x, s.z, s.yaw, s.r, s.w, s.u = X0 + c * speed * at, Z0 - n * speed * at, a + math.pi * 1.5, 0, 0, speed
	end
end
sail((early - 2) * 120)
local P = Aboard.new(hull, -4.7, 23, 0)
local H = {}
for _, sd in { -1, 1 } do
	local rail = { { 23, 5.9, 7.6 }, { 14, 7.1, 7.0 }, { 5, 7.5, 6.8 }, { -3, 7.4, 6.8 }, { -7.4, 7.0, 6.9 }, { -9.7, 6.7, 6.8 }, { -12, 6.3, 7.1 }, { -14.2, 5.9, 7.1 }, { -17, 5.5, 7.5 }, { -25, 4, 8 } }
	for i = 1, #rail - 1 do local p, q = rail[i], rail[i + 1] table.insert(H, { ax = sd * p[2], ay = p[3], az = p[1], bx = sd * q[2], by = q[3], bz = q[1] }) end
	for _, z in { -5.9, -3.6, -1.35 } do table.insert(H, { ax = sd * 7.85, ay = 5.9, az = z, bx = sd * 6.9, by = 13, bz = z + (-5.9 - z) * 0.1 }) end
end
P.holds = H
-- what the player asks for: seconds, speed, heading (0 = to the bow, + to port), brace; or a place to walk to
local PLAN = SCENE_PLAN or {
	{ 0, 0, 0 }, { 0.8, 9, 0.02 }, { 3.0, 15, 0 }, { 5.2, 15, -0.75 }, { 6.15, 12, -0.1 }, { 6.9, 2, -0.3 }, { 9.0, 0, -1.2 }, { 10.2, 13, 1.35 },
	{ 11.1, 0, 1.5 }, { 12.6, 0, 1.5, true }, { 16.6, 0, 1.2 }, { 17.6, 13, 0.1 }, { 18.6, 0, 0 } }
local out, dbg = {}, {}
for f = -2 * 24, long * 24 - 1 do
	for sub = 1, 5 do
		sail(1)
		local t = f / 24 + sub / 120
		local now = PLAN[1]
		for _, p in PLAN do if t >= p[1] then now = p end end
		local ask = { x = -math.sin(now[3]) * now[2], z = -math.cos(now[3]) * now[2], yaw = now[3], brace = now[4], jump = now[5] }
		P:step(1 / 120, s, DK.felt(hull, s, sea), ask)
	end
	if f >= 0 then
		table.insert(out, string.format('{"b":%s,"s":[%.3f,%.4f,%.4f],"p":[%.2f,%.2f,%.3f,%.2f]}', P:record(s), s.y, s.pitch, s.roll, P.x, P.z, P.yaw, P.up))
		if f % 6 == 0 then local L = P.legs table.insert(dbg, string.format("%5.2f x %5.1f z %5.1f roll %4.0f rough %.2f lean %5.1f/%5.1f arms %.2f stag %.2f brace %.2f slide %.2f caught %.2f hold %.1f %.1f", f / 24, P.x, P.z, math.deg(s.roll), L.rough, L.tiltF, L.tiltR, L.arms, L.stag, L.brace, L.slide, L.caught, L.holdR, L.holdL)) end
	end
end
if ARGS[8] == "debug" then print(table.concat(dbg, "\n")) else print('{"frames":[' .. table.concat(out, ",") .. "]}") end
