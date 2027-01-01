-- What hurts must be seen: random places in burning oil, the harm there against the brightness of the drawn net at that very place. Usage: luau --codegen fair.luau
local Field = require("../src/shared/OilField")
local Sheet = require("../src/shared/OilSheet")
local v = vector.create
local TONES = { dark = v(0.012, 0.007, 0.008), sheen = v(1, 0.23, 0.07), lantern = v(0.17, 0.1, 0.045), first = v(0.03, 0.03, 0.10), young = v(1, 0.4, 0.07), hot = v(1, 0.5, 0.12), oil = v(0.95, 0.2, 0.025), low = v(0.3, 0.03, 0.006) }
local SEEN = 0.3 -- a corner colour (red) from which the veins of fire stand out from black water
for level = 0, 3 do
	local hurt, blind, strong, safe, seen = 0, 0, 0, 0, 0
	for _, id in { 3, 8, 21, 34 } do
		for _, moving in { 0, 1 } do
			local p = Field.new(id, 0, 0, 0, moving, 0, 1, 0)
			local sheet = Sheet.new(level, TONES)
			local view = { x = 0, y = 60, z = -200, lx = 0, lz = 1, tan = 0.7, wide = 1.78 }
			for f = 0, 50 * 15 do
				local t = f / 15
				local row = { id = id, patch = p, n = 7, dist = 200, x = 0, z = 0 }
				sheet:step(1 / 15, t, { row }, view, function() return 0 end, {})
				if t == 4 or t == 12 or t == 30 or t == 50 then
					local slot
					for _, s in sheet.slots do if s.open then slot = s end end
					for _, q in sheet.faces do
						local A, B, C = slot.at[q[1]], slot.at[q[2]], slot.at[q[3]]
						local area = vector.magnitude(vector.cross(B - A, C - A)) / 2
						for i = 1, 3 do
							local a, b = math.random(), math.random()
							if a + b > 1 then a, b = 1 - a, 1 - b end
							local at = A + (B - A) * a + (C - A) * b
							local tone = slot.tone[q[1]] + (slot.tone[q[2]] - slot.tone[q[1]]) * a + (slot.tone[q[3]] - slot.tone[q[1]]) * b
							local h, bright = Field.heat(p, at.x, at.z, t), if at.y < 0 then 0 else tone.x
							if h > 0.02 then
								hurt += area
								if bright < SEEN then blind += area if h > 0.15 then strong += area end end
							elseif bright >= SEEN then safe += area end
							if bright >= SEEN then seen += area end
						end
					end
				end
			end
		end
	end
	assert(blind / hurt < 0.04, "water that hurts looks black")
	print(string.format("level %d: %.1f%% of the water that hurts looks black (%.1f%% in strong fire), %.1f%% of the seen fire does not hurt; hurts %.0f, seen %.0f", level, blind / hurt * 100, strong / hurt * 100, safe / seen * 100, hurt, seen))
end
