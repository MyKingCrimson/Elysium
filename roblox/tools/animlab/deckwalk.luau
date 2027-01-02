-- A storm cutter in a gale: walk, run, a sea that throws you down the deck, a shroud to hold on to, run on. Args: rough speed heading t0 seconds
RaycastParams = RaycastParams or { new = function() return {} end }
local SEA, SIMS, DK = require({ __mod = "Sea" }), require({ __mod = "ShipSim" }), require({ __mod = "ShipDeck" })
local rough, speed, a, T0, long = tonumber(ARGS[1] or 1.4), tonumber(ARGS[2] or 26), tonumber(ARGS[3] or 3.82), tonumber(ARGS[4] or 58), tonumber(ARGS[5] or 22)
SEA.setClock(0, 1) SEA.setRough(rough, rough, 0, 1)
local sea = { height = function(x, z, t) return (SEA.height(x, z, t)) end, ground = function() return -500 end }
local c, n = math.cos(a), math.sin(a)
local X0, Z0 = tonumber(ARGS[6] or -14848), tonumber(ARGS[7] or 1792) -- where she is at T0
local hull, early = "StormCutter", 12
local s = SIMS.new(hull, X0 - c * speed * early, Z0 + n * speed * early, a + math.pi * 1.5, T0 - early)
s.y = SEA.height(s.x, s.z, s.t)
local steps, way = 0, 0
local function sail(count) -- as film's splash.luau: held at her speed until the scene, then the sea may check her
	for _ = 1, count do
		SIMS.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, 1 / 120)
		steps += 1
		local at = steps / 120 - early
		if steps < early * 120 then s.u = speed else way += s.u / 120 s.u += (speed - s.u) * 0.9 / 120 at = way / speed end
		s.x, s.z, s.yaw, s.r, s.w = X0 + c * speed * at, Z0 - n * speed * at, a + math.pi * 1.5, 0, 0
	end
end
sail((early - 2) * 120)
local P = Aboard.new(hull, -1.6, 16.6, 0.2)
local H = require({ __mod = "DeckStand" }).HOLDS[hull]
P.holds = H
-- what the player asks for: from second, the way (places on the planks, run through in turn), speed, where to face when there (0 = the bow, + to port), brace, jump; and where the camera looks
local PLAN = {
	{ 0, face = 0.2, brace = true, look = 0.62 }, { 2.0, way = { { -4.2, 17.4 }, { -2.8, 14.6 }, { -1.6, 16.2 } }, speed = 8, face = 0.2, look = 0.6 }, { 3.6, face = -0.1, look = 0.05 }, { 4.5, face = -0.1, look = -0.1 },
	{ 6.3, way = { { 4.9, 10 }, { 4.9, 0 }, { 5.85, -3.6 } }, speed = 16, face = -0.5, look = 0.05 }, { 8.3, way = { { 5.85, -3.6 } }, speed = 8, face = -0.6, look = -0.15 },
	{ 10.6, way = { { 0.6, -3.2 } }, speed = 10, face = -0.9, look = -1.0 }, { 11.35, way = { { 40, -3 } }, speed = 17, look = -1.45 }, { 11.72, way = { { 40, -3 } }, speed = 17, jump = 56, look = -1.45 } }
local out, dbg = {}, {}
local look, lookV, over = 0.62, 0, false
for f = -2 * 24, long * 24 - 1 do
	if f >= 0 then
		table.insert(out, string.format('{"b":%s,"s":[%.3f,%.4f,%.4f],"p":[%.3f,%.3f,%.3f,%.3f,%.4f,%.2f]}', P:record(s), s.y, s.pitch, s.roll, P.x, P.z, P.yaw, P.up, look, P.legs.sliding and 1 or 0))
		if f % 6 == 0 then local L = P.legs table.insert(dbg, string.format("%5.2f x %5.1f z %5.1f roll %4.0f rough %.2f lean %5.1f/%5.1f arms %.2f stag %.2f brace %.2f slide %.2f caught %.2f hold %.1f %.1f", f / 24, P.x, P.z, math.deg(s.roll), L.rough, L.tiltF, L.tiltR, L.arms, L.stag, L.brace, L.slide, L.caught, L.holdR, L.holdL)) end
	end
	for sub = 1, 5 do
		sail(1)
		local t = f / 24 + sub / 120
		local now = PLAN[1]
		for _, p in PLAN do if t >= p[1] then now = p end end
		local ask = { x = 0, z = 0, yaw = now.face or P.yaw, brace = now.brace, over = now.jump ~= nil, jump = now.jump and not over and now.jump or nil }
		if now.way then
			now.at = now.at or 1
			local spot = now.way[now.at]
			local dx, dz = spot[1] - P.x, spot[2] - P.z
			local far, last = math.sqrt(dx * dx + dz * dz), now.at == #now.way
			if far < 1.3 and not last then now.at += 1 end
			if far > (last and 0.9 or 0) and not now.done then ask.x, ask.z, ask.yaw = dx / far * now.speed, dz / far * now.speed, math.atan2(-dx, -dz) else now.done = true end
		end
		over = over or ask.jump ~= nil
		local to = PLAN[1].look
		for _, p in PLAN do if t >= p[1] - 0.25 and p.look then to = p.look end end
		lookV += (16 * (to - look) - 8 * lookV) / 120
		look += lookV / 120
		P:step(1 / 120, s, DK.felt(hull, s, sea), ask)
	end
end
if ARGS[8] == "debug" then print(table.concat(dbg, "\n")) else print('{"frames":[' .. table.concat(out, ",") .. "]}") end
