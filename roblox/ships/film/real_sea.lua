-- Purpose: the sea thread's real waves turned into the film's axes (the film sails towards +Z). Offline only.
-- Dependencies: a copy of /mnt/project-files/sea/code-offline as film/sea/ (not committed; the code lives in roblox/sea).
-- Public: make(x0, z0, rough) -> a Sea for ShipSim, with print() of the wave list for the renderer.
local Sea = require("./sea/Sea")
local Config = require("./sea/SeaConfig")
return function(x0, z0, rough)
	Sea.setClock(0, 1)
	Sea.setRough(rough, rough, 0, 1)
	-- film (x, z) lies at world (x0 - z, z0 + x)
	local function level(t) return Sea.level(x0, z0, t) end
	local sea = {
		height = function(x, z, t) return Sea.height(x0 - z, z0 + x, t) - level(t) end,
		ground = function() return -300 end,
	}
	function sea.print()
		local id, index = Sea.region(x0, z0)
		local region = Config.Regions[index]
		local n = #region.waves
		for j, w in region.waves do
			local k = 2 * math.pi / w.L
			local turns = math.floor(math.sqrt(Config.Gravity * k) * Config.Wrap / (2 * math.pi) + 0.5)
			local dx, dz = math.cos(math.rad(w.dir)), math.sin(math.rad(w.dir))
			local ph = (index * 2.39 + j * 1.71) % (2 * math.pi) + k * (dx * x0 + dz * z0)
			local q = w.Q / (k * w.A * n) * math.min(1, k * w.A * n)
			print(string.format("W %.9f %.5f %.7f %.7f %.9f %.5f %.6f", k, w.A * rough, dz, -dx, turns * 2 * math.pi / Config.Wrap, q, ph % (2 * math.pi)))
		end
	end
	return sea
end
