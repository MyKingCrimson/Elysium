-- Hauling out of the water over edges of different heights, then running or stopping. Args: rise (edge over the water), run 0/1
local EDGE, POSE, ANIMS = require({ __mod = "WaterEdge" }), require({ __mod = "SwimPose" }), require({ __mod = "WeaponAnims" })
local rise, run = tonumber(ARGS[1] or 2.8), tonumber(ARGS[2] or 1)
PHASE = ARGS[3]
local w = Swimmer.new(Vector3.new(0, 0, 8), 0)
w.surface = function() return 0 end
w.ground = function(x, z) return z < 0 and math.abs(x) < 8 and rise or -9 end
local out = {}
for f = 0, 71 do
	for _ = 1, 5 do
		w:step(1 / 120, { x = 0, z = -1, strong = true, stop = run == 0 and w.dry, climb = w.pos.Z < 2.6 })
	end
	table.insert(out, w:record())
end
print('{"boxes":[[0,' .. rise / 2 - 5 .. ',-20,16,' .. rise + 10 .. ',40,"#8d8a84"],[0,-3,0,60,6,60,"#3f8f96",0.5]],"frames":[' .. table.concat(out, ",") .. "]}")
