-- ShipPredict old (ShipPredictOld) and new side by side on the same words of a server that is far away: how far from the truth, how rough to the eye. One ship steered by somebody else, one by me.
local P = require("./player")
local E, w, server, ask = P.E, P.E.world, P.server, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local S, at
E.run(function() S = E.require(RS.Sea) for x = -30000, 30000, 1500 do for z = -30000, 30000, 1500 do if not at and S.depth(x, z, 1.8e9) > 60 and S.depth(x - 900, z, 1.8e9) > 60 and S.depth(x, z - 900, 1.8e9) > 60 and S.depth(x + 600, z + 600, 1.8e9) > 60 then at = { x, z } end end end end, server)
P.go(V3.new(at[1], 5, at[2])) ask(RS.AdminRemote, "Ship", "sail", { id = "Ironside" }) E.play(3)
E.run(function()
	local M = RS.Ships local Sim, New, Old, Client = E.require(M.ShipSim), E.require(M.ShipPredict), E.require(M.ShipPredictOld), E.require(M.ShipClient)
	local sea, wind = Client.ship().predict.sea, Client.ship().predict.wind
	local DT, F = 1 / 30, { "x", "y", "z", "yaw", "pitch", "roll" }
	local function case(hull, delay, jitter, loss, steering, pushes, seconds)
		local seed = 77 local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648 return seed / 2147483648 end
		local t0 = math.round(1.8e9 / DT) * DT
		local truth = Sim.new(hull, at[1], at[2], 0.4, t0) truth.sail = 0
		local i0 = { sail = 0, rudder = 0, brace = false }
		for _ = 1, 240 do Sim.step(truth, i0, sea, wind(), DT) end
		local cs = {} for n, C in { old = Old, new = New } do local s = Sim.new(hull, 0, 0, 0, 0) Sim.unpack(s, Sim.pack(truth)) cs[n] = { p = C.new(s, sea, wind), err = {}, acc = {}, yerr = {}, last = nil, vel = nil } end
		local mail, up, last = {}, {}, 0
		local now, start, seen, prev = truth.t, truth.t, nil, nil
		local mine = { sail = 1, rudder = 0, brace = false } local has, stamp = { sail = 1, rudder = 0, brace = false }, truth.t
		local nextState, nextIn, nextTurn, truthPrev = now, now, now, Sim.pack(truth) local TA = {} local tl, tv
		local lastWord = 0
		for f = 1, seconds * 60 do
			now += 1 / 60
			if now > nextTurn then nextTurn = now + 1.5 + rnd() * 3 mine = { sail = if rnd() < 0.2 then 0.3 else 1, rudder = ({ -1, -0.5, 0, 0, 0.6, 1 })[1 + rnd() * 6 // 1], brace = false } end
			if steering then if now > nextIn then nextIn = now + 1 / 15 table.insert(up, { now + delay + rnd() * jitter, mine, now }) end
			else has = mine stamp = now end
			for k = #up, 1, -1 do if up[k][1] <= now then if up[k][3] > stamp then has, stamp = up[k][2], up[k][3] end table.remove(up, k) end end
			while truth.t < now do truthPrev = Sim.pack(truth) Sim.step(truth, has, sea, wind(), DT) if pushes and rnd() < 1 / 120 then truth.w += (rnd() - 0.5) * 14 truth.vr += (rnd() - 0.5) * 0.5 end end
			if now > nextState then nextState = now + 0.1 if rnd() > loss then table.insert(mail, { now + delay + rnd() * jitter, Sim.pack(truth), has, truth.t - stamp }) end end
			for k = 1, #mail do local m = mail[k] if m and m[1] <= now and not m.done then m.done = true if m[2][1] >= lastWord then lastWord = m[2][1]
				for _, c in cs do local i = m[3] if not steering then c.p:steer(i.sail, i.rudder, i.brace) end c.p:server(table.clone(m[2]), nil, if steering then math.max(m[4], 0) else 0, steering) end end end end
			for k = #mail, 1, -1 do if mail[k].done then table.remove(mail, k) end end
			local a = math.clamp(1 - (truth.t - now) / DT, 0, 1) local T = {} for n, k in F do T[k] = truthPrev[n + 1] + (truth[k] - truthPrev[n + 1]) * a end
			for _, c in cs do
				if steering then c.p:steer(mine.sail, mine.rudder, mine.brace) end
				local q = table.clone(c.p:frame(now, 1 / 60))
				if f > 120 then table.insert(c.err, math.sqrt((q.x - T.x) ^ 2 + (q.z - T.z) ^ 2)) table.insert(c.yerr, math.abs(q.y - T.y) + 60 * math.abs(q.pitch - T.pitch) + 20 * math.abs(q.roll - T.roll) + 60 * math.abs(q.yaw - T.yaw)) end
				if c.last then local v = { q.x - c.last.x, q.y - c.last.y, q.z - c.last.z, (q.yaw - c.last.yaw) * 60 } if c.vel and f > 120 then local b = 0 for n = 1, 4 do b = math.max(b, math.abs(v[n] - c.vel[n])) end table.insert(c.acc, b) end c.vel = v end
				c.last = q
			end
			if tl then local v = { T.x - tl.x, T.y - tl.y, T.z - tl.z, (T.yaw - tl.yaw) * 60 } if tv and f > 120 then local b = 0 for n = 1, 4 do b = math.max(b, math.abs(v[n] - tv[n])) end table.insert(TA, b) end tv = v end tl = T
		end
		local function q(l, p) table.sort(l) return l[math.max(1, #l * p // 1)] end
		print(("LAG %s %d ms +-%d loss %d%% %s %s | truth jerk %.3f/%.3f"):format(hull, delay * 1000, jitter * 1000, loss * 100, steering and "MINE" or "another's", pushes and "hit" or "", q(TA, 0.99), TA[#TA]))
		for n, c in cs do print(("   %s off by %.2f, 95%% %.2f, most %.2f | lean and turn %.2f, most %.2f | jerk 99%% %.3f most %.3f | jumps %d replays %s added %s"):format(n, q(c.err, 0.5), q(c.err, 0.95), c.err[#c.err], q(c.yerr, 0.5), c.yerr[#c.yerr], q(c.acc, 0.99), c.acc[#c.acc], c.p.jumps, tostring(c.p.replays), tostring(c.p.added))) end
	end
	for _, h in { "Skiff", "Cog" } do case(h, 0.05, 0.02, 0.02, false, true, 60) case(h, 0.1, 0.03, 0.05, false, true, 60) case(h, 0.15, 0.05, 0.05, false, true, 60) case(h, 0.25, 0.1, 0.15, false, true, 60) end
end, P.client)
