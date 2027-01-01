-- From a vault or a slide straight into a blow: how far the weapon's point moves in one frame, at most, in the frames
-- around the change. A jump of the weapon shows as one frame far above its neighbours.  node run.cjs RUNTIME ROOT into_blow.luau
local DT = 1 / 60
local WD = require({ __mod = "WeaponData" })
for _, w in ipairs({ "Greatsword", "Spear", "Bo", "Sword" }) do
	for _, mv in ipairs({ { "vault", 22 }, { "slide", 30 }, { "vaultstep", 13 } }) do
		local b = Body.new(w) b.stance, b.sprinting, b.loco.seed = "Idle", true, 3
		local vel = Vector3.new(0, 0, -25)
		for _ = 1, 70 do b:step(DT, vel) end
		b.parkour = mv[1]
		local last, worst, at, list = nil, 0, 0, {}
		local function tip() return b.root.CFrame:PointToObjectSpace(b.grip.CFrame * Vector3.new(0, WD[w].Reach, 0)) end
		for f = 1, mv[2] + 24 do
			if f == mv[2] + 1 then b.parkour = nil b.stance = "Guard" b:attack("Light", 1) end
			b:step(DT, f > mv[2] and Vector3.new(0, 0, -8) or vel)
			local p = tip()
			if last and f >= mv[2] - 2 and f <= mv[2] + 12 then
				local d = (p - last).Magnitude
				table.insert(list, string.format("%.1f", d))
				if d > worst then worst, at = d, f - mv[2] end
			end
			last = p
		end
		print(w, mv[1], string.format("fastest %.1f studs in a frame, %d frames after the change", worst, at), table.concat(list, " "))
	end
end
