-- Purpose: sails a Jaeger through the Orchard's Sea in heavy weather and over one great wave; prints every film frame. Offline only.
-- Run from roblox/ships: luau film/run_sail.lua > sail.txt . Same ShipSim as the game.
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local realSea = require("./real_sea")
local X0, Z0 = -15500, 2000
local ROGUE = { z = 1200, t0 = 104, t1 = 190, radius = 240, height = 105, speed = 30 }
local sea = realSea(X0, Z0, 1.0, ROGUE)
local DT = ShipConfig.Sim.Step
local wind = { x = 0.35, z = 0.937, strength = 1.1 }
sea.print()
local s = ShipSim.new("Jaeger", 0, 0, math.pi, 100)
local input = { sail = 1, rudder = 0, brace = false }
for _ = 1, 12 / DT do ShipSim.step(s, input, sea, wind, DT) end
for i = 0, 32 / DT do
	local t = i * DT
	input.sail = t < 1.5 and 1 or 3
	input.brace = t > 11.6 and t < 15.5
	-- bow on to the great wave, then the wheel over and back once it has passed
	local want = math.pi
	if t > 20.5 and t < 26 then want = math.pi + 0.6 elseif t >= 26 then want = math.pi + 0.15 end
	local off = (want - s.yaw + math.pi) % (2 * math.pi) - math.pi
	input.rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1)
	ShipSim.step(s, input, sea, wind, DT)
	print(string.format("F %.4f %.3f %.3f %.3f %.5f %.5f %.5f %.3f %.3f %.3f %.3f %.2f %.2f", s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.sail, s.rudder, s.slam, s.wet, s.brace))
end
