-- Purpose: sails a Jaeger through the storm swell with scripted helm inputs and prints every film frame. Offline only.
-- Run from roblox/ships: luau film/run_sail.lua > sail.txt . Same ShipSim as the game.
local ShipConfig = require("../ShipConfig")
local ShipSim = require("../ShipSim")
local realSea = require("./real_sea")
local sea = realSea(-15500, 2000, 1.5)
local DT = ShipConfig.Sim.Step
local wind = { x = 0.35, z = 0.937, strength = 1.1 }
sea.print()
local s = ShipSim.new("Jaeger", 0, 0, math.pi, 100)
local input = { sail = 1, rudder = 0, brace = false }
for _ = 1, 12 / DT do ShipSim.step(s, input, sea, wind, DT) end
local t0
for i = 0, 32 / DT do
	local t = i * DT
	input.sail = t < 3.2 and 1 or 3
	-- the helm keeps her on the light, then puts the wheel hard over and back
	local want = math.pi
	if t > 18 and t < 23.5 then want = math.pi + 0.75 elseif t >= 23.5 then want = math.pi + 0.12 end
	local off = (want - s.yaw + math.pi) % (2 * math.pi) - math.pi
	input.rudder = math.clamp(-(off * 2.4 - s.r * 2.2), -1, 1)
	ShipSim.step(s, input, sea, wind, DT)
	print(string.format("F %.4f %.3f %.3f %.3f %.5f %.5f %.5f %.3f %.3f %.3f %.3f %.2f", s.t, s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.u, s.sail, s.rudder, s.slam, s.wet))
end

