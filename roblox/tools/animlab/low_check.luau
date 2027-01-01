-- The crouch with every kind of weapon: lowest point of the weapon above the ground, and how far a standing foot
-- slides, still and walking in four directions.   node run.cjs RUNTIME ROOT low_check.luau
local DT = 1 / 60
local WD = require({ __mod = "WeaponData" })
for _, w in ipairs({ "none", "Dagger", "Sword", "Katana", "Greatsword", "Spear", "Bo", "TwinBlades", "Gladius", "Hoplite" }) do
	for _, how in ipairs({ "carry", "guard" }) do
		local line = {}
		for _, dir in ipairs({ { "still", 0, 0 }, { "forward", 0, -1 }, { "left", -1, 0 }, { "back", 0, 1 } }) do
			local b = Body.new(w ~= "none" and w or nil) b.loco.seed = 3
			b.stance = how == "guard" and "Guard" or "Idle"
			b.low = how == "guard" and "guard" or w == "none" and "free" or "armed"
			local vel = Vector3.new(dir[2], 0, dir[3]) * 8
			for _ = 1, 90 do b:step(DT, vel) end
			local low, slid, went, last = 9, 0, 0, {}
			for _ = 1, 120 do
				b:step(DT, vel)
				if w ~= "none" then
					local wd = WD[w]
					for i = 0, 10 do low = math.min(low, (b.grip.CFrame * Vector3.new(0, -(wd.Butt or 0.5) + (wd.Reach + (wd.Butt or 0.5)) * i / 10, 0)).Y - (b.pos.Y - 3)) end
				end
				for _, k in ipairs({ "RA", "LA" }) do
					local p = b.parts[k].CFrame.Position
					if last[k] and p.Y - (b.pos.Y - 3) < 0.22 then slid += ((p - last[k]) * Vector3.new(1, 0, 1)).Magnitude end
					last[k] = p
				end
				went += vel.Magnitude * DT * 2
			end
			table.insert(line, string.format("%s %s%s", dir[1], w ~= "none" and string.format("weapon %.1f up, ", low) or "", went > 0 and string.format("slide %.0f%%", slid / went * 100) or string.format("feet drift %.2f", slid)))
		end
		print(w, how, table.concat(line, " | "))
	end
end
