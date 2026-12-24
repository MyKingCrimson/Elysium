-- Purpose: sails a Jaeger through the Orchard's Sea in heavy weather and over one great wave; prints every film frame. Offline only.
-- Run from roblox/ships: luau film/run_sail.lua > sail.txt . Same ShipSim as the game.
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local realSea = require("./real_sea")
local X0, Z0 = -15500, 2000
local ROGUE = { x = 0, z = 1740, dx = 0, dz = -1, t0 = 104, t1 = 190, radius = 440, height = 150, speed = 30 }
local sea = realSea(X0, Z0, 1.05, ROGUE)
local DT = ShipConfig.Sim.Step
local wind = { x = 0.35, z = 0.937, strength = 1.1 }
sea.print()
local s = ShipSim.new("Jaeger", 0, 0, math.pi, 100)
local input = { sail = 3, rudder = 0, brace = false }
for _ = 1, 12 / DT do ShipSim.step(s, input, sea, wind, DT) end
for i = 0, 36 / DT do
	local t = i * DT
	input.sail = (t < 3.5 or t > 20) and 3 or 1.4 -- the lowest sails are rolled up before the climb
	input.brace = t > 14.5 and t < 19
	-- bow on to the great wave, then the wheel over and back once it has passed
	local want = math.pi
	if t > 25 and t < 30.5 then want = math.pi + 0.6 elseif t >= 30.5 then want = math.pi + 0.15 end
	local off = (want - s.yaw + math.pi) % (2 * math.pi) - math.pi
	input.rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1)
	ShipSim.step(s, input, sea, wind, DT)
	print(string.format("F %.4f %.3f %.3f %.3f %.5f %.5f %.5f %.3f %.3f %.3f %.3f %.2f %.2f", s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.sail, s.rudder, s.slam, s.wet, s.brace))
end
