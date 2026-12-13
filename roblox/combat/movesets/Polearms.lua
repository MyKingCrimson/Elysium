-- Elysium: Ringbearers — polearm movesets
-- Child of ReplicatedStorage.Movesets.
--   Hoplite   dory and aspis: overhand thrusts over the shield rim, a braced lunge, the shove
--   Bo        Bojutsu staff: both ends strike, thrusts slide through the hands
-- (The infantry spear and the qiang are in Starters.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local LAND = { RH = { 38, 0, 0 }, RK = { -58, 0, 0 }, LH = { 26, 0, 0 }, LK = { -52, 0, 0 } }
local sets = {}

-------------------------------------------------------------------- HOPLITE
do
	-- left side and shield lead; the spear is held overhand at the ear
	local SIDE = { 0, -24, 0 }
	local LEGS = { RH = { -8, 0, 0 }, LH = { 22, 0, 0 }, RK = { -20, 0, 0 }, LK = { -26, 0, 0 } }
	local function hop(pose)
		pose.LS, pose.LE = pose.LS or { 46, 0, 16 }, pose.LE or { 92, 0, 0 }
		pose.R = pose.R or SIDE
		for k, v in pairs(LEGS) do pose[k] = pose[k] or v end
		return pose
	end
	-- overhand spear arm: shoulder x, elbow, and the spear's angle above horizontal
	local function over(x, e, elev, z)
		return { RS = { x, 0, z or 10 }, RE = { e, 0, 0 }, RW = { elev - x - e + 360, 0, 0 } }
	end
	local function overhand(id, f, a, b, extra, legsHit)
		local wind = hop(over(a[1], a[2], a[3], 18))
		wind.W = { 8, -22, 0 }
		local hit = hop(over(b[1], b[2], b[3], 2))
		hit.W = { -14, 16, 0 }
		for k, v in pairs(legsHit or T.Step.L) do hit[k] = v end
		local follow = hop(over(b[1] + 4, math.max(0, b[2] - 3), b[3] - 2, 0))
		follow.W = { -17, 20, 0 }
		for k, v in pairs(legsHit or T.Step.L) do follow[k] = v end
		local m = { id = id, type = "thrust", f = f, wind = wind, hit = hit, follow = follow }
		for k, v in pairs(extra or {}) do m[k] = v end
		return m
	end
	local function shove(id, f, reach, extra)
		local m = { id = id, type = "strike", src = "Shield", f = f,
			wind = hop(T.mirror and { RS = { 150, 0, 16 }, RE = { 100, 0, 0 }, RW = { 100, 0, 0 }, LS = { 30, 0, 4 }, LE = { 120, 0, 0 }, W = { -2, 18, 0 }, LK = { -34, 0, 0 }, RK = { -28, 0, 0 } }),
			hit = hop({ RS = { 140, 0, 20 }, RE = { 100, 0, 0 }, RW = { 110, 0, 0 }, LS = { 80 + reach, 0, 22 }, LE = { 40 - reach, 0, 0 }, W = { -16, -20, 0 }, LH = { 42, 0, 0 }, LK = { -38, 0, 0 }, RH = { -26, 0, 0 }, RK = { -6, 0, 0 } }),
		}
		m.follow = hop({ RS = { 138, 0, 20 }, RE = { 100, 0, 0 }, RW = { 112, 0, 0 }, LS = { 84 + reach, 0, 24 }, LE = { 34 - reach, 0, 0 }, W = { -18, -24, 0 }, LH = { 42, 0, 0 }, LK = { -38, 0, 0 }, RH = { -26, 0, 0 }, RK = { -6, 0, 0 } })
		for k, v in pairs(extra or {}) do m[k] = v end
		return m
	end
	table.insert(sets, {
		id = "Hoplite", name = "Dory and Aspis", origin = "The Greek hoplite and the push of the phalanx",
		desc = "Shield locked in front, spear overhand at the ear. Thrusts come down over the rim; the heavy is a braced underarm lunge and the chain ends in the shove.",
		Guard = hop({ RS = { 150, 0, 15 }, RE = { 95, 0, 0 }, RW = { 105, 0, 0 }, W = { 0, 6, 0 } }),
		Idle = { RS = { 12, 0, 18 }, RE = { 70, 0, 0 }, RW = { 8, 0, 0 }, LS = { 14, 0, -6 }, LE = { 60, 0, 0 }, W = { 2, 5, 0 } },
		Block = hop({ RS = { 140, 0, 20 }, RE = { 100, 0, 0 }, RW = { 110, 0, 0 }, LS = { 62, 0, 22 }, LE = { 96, 0, 0 }, W = { -8, 4, 0 },
			LH = { 26, 0, 0 }, LK = { -34, 0, 0 }, RK = { -28, 0, 0 }, N = { 6, 0, 0 } }),
		-- the rim of the aspis knocks the blow outward
		Parry = T.parry(
			hop({ RS = { 145, 0, 18 }, RE = { 98, 0, 0 }, RW = { 108, 0, 0 }, LS = { 82, 0, 38 }, LE = { 50, 0, 0 }, W = { -4, -16, 0 } }),
			hop({ RS = { 150, 0, 15 }, RE = { 95, 0, 0 }, RW = { 105, 0, 0 }, LS = { 54, 0, 20 }, LE = { 86, 0, 0 }, W = { -2, 2, 0 } })),
		Light = {
			overhand("Hoplite1", { 12, 4, 15 }, { 162, 112, -4 }, { 106, 8, -12 }, { lunge = 1.5, zone = "head" }),
			overhand("Hoplite2", { 12, 4, 15 }, { 158, 118, -10 }, { 92, 6, -22 }, { lunge = 2, zone = "mid" }, T.Step.deepL),
			shove("Hoplite3", { 13, 4, 16 }, 0, { lunge = 2, zone = "mid" }),
			-- flourish: othismos. One more stab, then the shield and the whole line go through them.
			shove("HopliteOthismos", { 17, 6, 36 }, 10, {
				lunge = 4, zone = "mid", knockback = { 48, 14 }, knockdown = true,
				pre = { { at = 0.5, pose = hop(over(110, 10, -14, 4)) } } }),
		},
		-- the braced lunge: spear dropped underarm, the rear leg driving
		Heavy = (function()
			local p = T.thrust(-20, 62, { e0 = 72, aim0 = 8, aim = 0, off = "shield", step = "deepL", lean = 22, tw = 26 })
			for _, pose in pairs(p) do hop(pose) end
			return T.move("HopliteLunge", "heavy", "thrust", { 26, 6, 30 }, p, { lunge = 5, zone = "mid", armor = true, charge = { max = 40, bonus = 0.4 } })
		end)(),
		Sprint = overhand("HopliteSprint", { 14, 6, 22 }, { 165, 115, -6 }, { 100, 4, -14 }, { lunge = 6, zone = "high" }, T.Step.deepL),
		Air = (function()
			local m = overhand("HopliteAir", { 12, 8, 22 }, { 170, 100, -50 }, { 96, 10, -62 }, { zone = "high" }, LAND)
			for k, v in pairs(T.Tuck) do m.wind[k] = v end
			return m
		end)(),
	})
end

------------------------------------------------------------------------- BO
do
	local RY = -26
	local function bo(poses)
		for _, p in pairs(poses) do p.R = { (p.R and p.R[1]) or 0, RY, 0 } end
		return poses
	end
	table.insert(sets, {
		id = "Bo", name = "Bo Staff", origin = "Okinawan and Japanese bojutsu",
		desc = "Held in thirds. The front end strikes down, the rear end comes up from below, thrusts slide through the lead hand, and the staff wheels overhead before the last blow.",
		Guard = { RS = { 34, 10, -16 }, RE = { 58, 0, 0 }, RW = { -38, 20, 0 }, W = { -2, 8, 0 }, R = { 0, RY, 0 },
			LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -22, 0, 0 }, RK = { -16, 0, 0 } },
		-- the staff planted upright like a walking stick
		Idle = { RS = { 16, 0, 16 }, RE = { 66, 0, 0 }, RW = { 8, 0, 0 }, LS = { 0, 0, -6 }, LE = { 15, 0, 0 }, W = { 2, 4, 0 } },
		-- held level across the body in both hands
		Block = { RS = { 62, 10, -6 }, RE = { 64, 0, 0 }, RW = { -70, 70, 0 }, W = { 2, 0, 0 }, R = { 0, -10, 0 },
			LH = { 14, 0, 0 }, RH = { -4, 0, 0 }, LK = { -24, 0, 0 }, RK = { -22, 0, 0 } },
		Parry = T.parry(
			{ RS = { 80, 10, 10 }, RE = { 40, 0, 0 }, RW = { -60, 50, 0 }, W = { 2, -20, 0 }, R = { 0, -14, 0 }, LH = { 14, 0, 0 }, RH = { -4, 0, 0 }, LK = { -24, 0, 0 }, RK = { -22, 0, 0 } },
			{ RS = { 44, 10, -14 }, RE = { 56, 0, 0 }, RW = { -44, 30, 0 }, W = { 0, 4, 0 }, R = { 0, RY, 0 }, LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -22, 0, 0 }, RK = { -16, 0, 0 } }),
		ParryBonus = 1,
		Light = {
			-- shomen-uchi: the front end comes straight down
			T.move("Bo1", "light", "blunt", { 11, 4, 14 }, bo(T.cut(152, 6, 68, -8, { off = "two", e0 = 50, tw = 10, lean = 14, step = "L" })), { lunge = 1.5, zone = "head" }),
			-- the rear end whips up from below
			T.move("Bo2", "light", "blunt", { 11, 4, 14 }, bo({
				wind = { RS = { 60, 0, 0 }, RE = { 30, 0, 0 }, RW = { -100, 0, 0 }, W = { -8, -30, 0 }, RK = { -26, 0, 0 }, LK = { -26, 0, 0 } },
				hit = { RS = { 20, 0, -30 }, RE = { 96, 0, 0 }, RW = { 40, 0, 0 }, W = { 6, 28, 0 }, RH = { 22, 0, 0 }, RK = { -20, 0, 0 } },
				follow = { RS = { 14, 0, -40 }, RE = { 106, 0, 0 }, RW = { 56, 0, 0 }, W = { 8, 36, 0 }, RH = { 22, 0, 0 }, RK = { -20, 0, 0 } },
			}), { src = "Butt", lunge = 1.5, zone = "head" }),
			-- tsuki: a thrust that slides through the front hand
			T.move("Bo3", "light", "thrust", { 12, 3, 15 }, T.pole({ -12, 62, -44 }, { 52, 0, -50 }, { sy = 10, wy = 20, ry = RY, step = "L", lean = 12 }), { lunge = 2, zone = "mid" }),
			-- a sweep at the knees
			T.move("Bo4", "light", "blunt", { 13, 5, 16 }, bo(T.cut(40, 84, 36, -46, { off = "two", e0 = 30, aim = -34, tw = 40, lean = 16, step = "low" })), { lunge = 1, zone = "low" }),
			-- flourish: the staff wheels once overhead and comes down with both hands at one end
			T.move("BoWheel", "finisher", "blunt", { 19, 6, 38 }, T.cut(178, 0, 60, -6, { off = "two", e0 = 30, aim = -10, tw = 8, lean0 = 12, lean = 28, step = "deep" }),
				{ lunge = 2.5, zone = "head", spin = 360, spinFrom = 0.25, knockback = { 32, 10 }, knockdown = true }),
		},
		-- a leaping slam, the staff bending the air
		Heavy = T.move("BoSlam", "heavy", "blunt", { 26, 6, 30 },
			T.cut(172, 8, 62, -4, { off = "two", e0 = 26, aim = -12, tw = 6, lean0 = 16, lean = 32, step = "low",
				wind = { RH = { 52, 0, 0 }, RK = { -92, 0, 0 }, LH = { 22, 0, 0 }, LK = { -62, 0, 0 } } }),
			{ lunge = 4, zone = "head", armor = true, charge = { max = 36, bonus = 0.4 } }),
		Sprint = T.move("BoSprint", "sprint", "thrust", { 13, 5, 20 },
			T.pole({ -18, 64, -40 }, { 58, 0, -56 }, { sy = 10, wy = 20, ry = RY, step = "deep", lean = 20 }), { lunge = 6.5, zone = "mid" }),
		Air = T.move("BoAir", "air", "blunt", { 12, 8, 22 },
			T.airborne(T.cut(170, 4, 64, -6, { off = "two", e0 = 28, aim = -16, tw = 6, lean = 28, step = "none" }), LAND), { zone = "head" }),
	})
end

return sets
