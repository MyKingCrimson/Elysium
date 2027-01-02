-- A ship of a film scene on the game's own floating code and the water round her (ShipWash), picture by picture. Both the sea's film (dump_*.luau) and splash.luau run this same file, so both see the same water.
-- run(o) -> { frame(f) -> state, wash, time, way }. o: x z yaw v t rough id level pace = { normal, slow, from, to } (steps of 1/120 s per picture, the pictures that are slowed down)
local Sea = require("./run/Sea") local Sim = require("./ships/ShipSim") local Wash = require("./ships/ShipWash") local Oars = require("./ships/ShipConfig").Oars
local dt, EARLY = 1 / 120, 6
return function(o)
	Sea.setClock(0, 1) Sea.setRough(o.rough, o.rough, 0, 1)
	local yaw, c, n = o.yaw + math.pi * 1.5, math.cos(o.yaw), math.sin(o.yaw)
	local s = Sim.new(o.id, o.x - c * o.v * (EARLY + 6), o.z + n * o.v * (EARLY + 6), yaw, o.t - EARLY - 6)
	s.y = Sea.height(s.x, s.z, s.t)
	local plain = { height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -500 end }
	local wash = Wash.new(o.id, o.level or 3)
	wash.sheet.windX, wash.sheet.windZ = c * 6 - n * 2, -n * 6 - c * 2
	local hull = require("./ships/ShipConfig").Hulls[o.id]
	-- the drawn sea near by, as the game's client has it: worked out on a lattice, straight lines between
	local L, known, now = 4, {}, 0
	local function corner(i, j)
		local key = i * 65536 + j
		local q = known[key]
		if not q then
			q = { t = -1 } known[key] = q
			q.place = Sea.place(i * L, j * L)
		end
		if q.t ~= now then
			q.t = now
			local X, Z = i * L, j * L
			local rx, rz, y, ox, oz = X, Z, 0, 0, 0
			for _ = 1, 4 do y, ox, oz = Sea.surface(q.place, rx, rz, now, 16) rx, rz = X - ox, Z - oz end
			q.y, q.rx, q.rz = y, rx - X, rz - Z
		end
		return q
	end
	local function sea(x, z)
		local a, b = x / L, z / L
		local i, j = math.floor(a), math.floor(b)
		local u, v = a - i, b - j
		local p, q, r, w = corner(i, j), corner(i + 1, j), corner(i, j + 1), corner(i + 1, j + 1)
		local A, B, C, D = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
		return p.y * A + q.y * B + r.y * C + w.y * D, x + p.rx * A + q.rx * B + r.rx * C + w.rx * D, z + p.rz * A + q.rz * B + r.rz * C + w.rz * D
	end
	local way, steps = -o.v * (EARLY + 6), -(EARLY + 6) * 120
	local function step()
		Sim.step(s, { sail = 1, rudder = 0, brace = false }, plain, { x = c, z = -n, strength = 0.5 }, dt)
		steps += 1
		if steps <= 0 then way = o.v * steps * dt s.u = o.v else way += s.u * dt s.u += (o.v - s.u) * 0.9 * dt end
		s.x, s.z, s.yaw, s.r, s.w = o.x + c * way, o.z - n * way, yaw, 0, 0
	end
	local function oars()
		if not (o.row and hull.bank) then return end
		local set = hull.bank
		local t = steps * dt + o.rowAt
		local u, w = (t / Oars.Round) % 1, ((t - dt) / Oars.Round) % 1
		if u < w then
			for k, lock in set.locks do for side = -1, 1, 2 do if k % 2 == (side > 0 and 0 or 1) then
				local bx, _, bz = Sim.toWorld(s, side * (lock.x + set.Blade * math.cos(set.Ahead)), 0, lock.z - set.Blade * math.sin(set.Ahead))
				wash:dip(bx, (sea(bx, bz)), bz, 1)
			end end end
		end
	end
	local function go(k) for _ = 1, k do step() oars() end now = s.t wash:step(s, sea, k * dt) end
	local at = nil
	local pace = o.pace or { 4, 4, 0, 0 }
	local R = { wash = wash, s = s, sea = sea }
	function R.seconds(f) local a, b = math.clamp(f, 0, pace[3]) + math.max(f - pace[4], 0), math.clamp(f, pace[3], pace[4]) - pace[3] return (a * pace[1] + b * pace[2]) * dt end
	function R.frame(f)
		if not at then
			for _ = 1, 720 do step() end
			for _ = 1, EARLY * 60 do go(2) end
			at = 0
		end
		while at < f do
			at += 1
			local k = (at > pace[3] and at <= pace[4]) and pace[2] or pace[1]
			while k > 0 do go(math.min(k, 2)) k -= 2 end
		end
		R.way = way
		return s
	end
	return R
end
