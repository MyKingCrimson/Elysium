-- Run: luau offline-tests/whirl_table.lua (from roblox/ships). Who gets out of the great whirlpool, by ship, distance and way of sailing: 12 starting sides each.
local C = require("../ShipConfig") local Sim = require("../ShipSim") local Whirl = require("../ShipWhirl")
local Sea, Water = require("./sea_standin"), require("./whirl_water")
local flat = { height = function() return 0 end }
local function run(kind, load)
	local sea = Water.over(kind and Sea.make(kind) or flat, 0, 0) sea = Whirl.over(sea, sea.whirl)
	local wind = { x = 0, z = 1, strength = 1 }
	local function go(id, r0, a, plan)
		local s = Sim.new(id, r0 * math.cos(a), r0 * math.sin(a), 0, 0)
		s.yaw = math.atan2(math.sin(a), -math.cos(a)) s.sail = 2 s.u = C.Hulls[id].speed * C.Sails[2].speed s.y = sea.height(s.x, s.z, 0) s.mods.load = load
		local lost = 0
		for i = 1, 200 * 30 do
			local r, f, sx, sz = sea.whirl(s.x, s.z, s.t)
			if not r or r > 1600 and r > r0 + 300 then return "out", i / 30, lost end
			if r < C.Whirl.Throat then return "lost", i / 30, lost end
			local want, sail = plan(sx, sz, f)
			local fx, fz = Sim.forward(s.yaw)
			lost += Whirl.strain(r, f, math.abs(fx * sz - fz * sx), sail, 0) / 30
			Sim.step(s, { sail = sail, rudder = math.clamp(-Whirl.near(want, s.yaw) * 3, -1, 1), brace = false }, sea, wind, 1 / 30)
		end
		return "still", 200, lost
	end
	local plans = {
		{ "straight out, full", function(sx, sz) return math.atan2(-sz, sx), 3 end },
		{ "slanting, half   ", function(sx, sz, f) return Whirl.course(sx, sz, f), 2 end },
		{ "slanting, full   ", function(sx, sz, f) return Whirl.course(sx, sz, f), 3 end },
		{ "slanting, every  ", function(sx, sz, f) return Whirl.course(sx, sz, f), 4 end },
	}
	print("== " .. (kind or "flat") .. " load " .. load)
	for _, id in C.HullOrder do for _, p in plans do
		local line = string.format("%-9s %s", id, p[1])
		for _, r0 in { 1300, 1100, 900, 750, 600, 480, 380, 280 } do
			local ok, tt, dmg = 0, 0, 0
			for k = 0, 11 do local res, t, l = go(id, r0, k * math.pi / 6, p[2]) if res == "out" then ok += 1 tt += t dmg += l end end
			line ..= string.format("  %d:%d/12 %3.0fs %2.0f%%", r0, ok, ok > 0 and tt / ok or 0, ok > 0 and dmg / ok * 100 or 0)
		end
		print(line)
	end end
end
run(nil, 0) run("rough", 0) run("rough", 1)
