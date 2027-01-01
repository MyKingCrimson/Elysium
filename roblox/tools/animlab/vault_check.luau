-- Vaulting, sliding, rolling and the carry at a run with every kind of weapon in the hands: does the weapon pass through
-- the body that carries it, and how low does it hang? Own body only: the wall under a vault is not known here.
-- node run.cjs RUNTIME ROOT vault_check.luau [Weapon]
local DT = 1 / 60
local WEAPONS = ARGS[1] and { ARGS[1] } or { "Dagger", "Sword", "Rapier", "Katana", "Mace", "Longsword", "Greatsword", "Greataxe", "Spear", "Bo", "TwinBlades", "Kali", "Gladius", "VikingAxe", "Hoplite" }
local MOVES = { { "run", 1.0, 16 }, { "sprint", 1.0, 25 }, { "jump", 0.5, 25 }, { "vaultstep", 0.22, 25 }, { "vaultside", 0.3, 25 }, { "vault", 0.36, 25 }, { "slide", 0.6, 28 }, { "roll", 0.45, 22 }, { "climb", 0.6, 0 }, { "airdash", 0.35, 30 } }
local HALF = { R = Vector3.new(1, 0.2, 0.5), W = Vector3.new(1, 0.8, 0.5), N = Vector3.new(0.6, 0.6, 0.6),
	LS = Vector3.new(0.5, 0.6, 0.5), LE = Vector3.new(0.5, 0.6, 0.5), RS = Vector3.new(0.5, 0.6, 0.5),
	RH = Vector3.new(0.5, 0.6, 0.5), RK = Vector3.new(0.5, 0.6, 0.5), RA = Vector3.new(0.5, 0.15, 0.5),
	LH = Vector3.new(0.5, 0.6, 0.5), LK = Vector3.new(0.5, 0.6, 0.5), LA = Vector3.new(0.5, 0.15, 0.5) }
local NAME = { R = "hips", W = "chest", N = "head", LS = "left upper arm", LE = "left forearm", RS = "right upper arm", RH = "right thigh", RK = "right shin", RA = "right foot", LH = "left thigh", LK = "left shin", LA = "left foot" }
local WD = require({ __mod = "WeaponData" })
local out = {}
for _, weapon in ipairs(WEAPONS) do
	local wd = WD[weapon]
	for _, mv in ipairs(MOVES) do
		local b = Body.new(weapon)
		b.stance, b.sprinting = "Idle", true
		b.loco.seed = 3
		local vel = Vector3.new(0, 0, -(mv[3] > 0 and math.min(mv[3], 25) or 0))
		for _ = 1, 70 do b:step(DT, vel) end
		local worst, where, bad, n, low = 0, "", 0, 0, 9
		local pk = mv[1] ~= "run" and mv[1] ~= "sprint" and mv[1] ~= "jump" and mv[1] or nil
		if mv[1] == "run" then b.sprinting = false vel = Vector3.new(0, 0, -16) for _ = 1, 50 do b:step(DT, vel) end end
		if mv[1] == "jump" then b.grounded, b.vy = false, 50 end
		b.parkour = pk
		vel = Vector3.new(0, 0, -mv[3])
		for f = 1, math.floor(mv[2] * 60 + 0.5) + 14 do
			if f > mv[2] * 60 then b.parkour = nil if mv[1] == "jump" then b.grounded, b.vy = true, nil b.pos = Vector3.new(b.pos.X, 3, b.pos.Z) end end
			if b.vy then b.vy -= 196.2 * DT end
			b:step(DT, vel)
			n += 1
			local deep, part = 0, nil
			local function probe(grip, skip)
				local reach, butt = wd.Reach or 3, wd.Butt or 0.5
				for i = 0, 16 do
					local along = -butt + (reach + butt) * i / 16
					if math.abs(along) > 0.45 then
						local p = grip * Vector3.new(0, along, 0)
						low = math.min(low, p.Y - (b.pos.Y - 3))
						for key, half in pairs(HALF) do
							if not skip[key] then
								local l = b.parts[key].CFrame:PointToObjectSpace(p)
								local d = math.min(half.X - math.abs(l.X), half.Y - math.abs(l.Y), half.Z - math.abs(l.Z))
								if d > deep then deep, part = d, key end
							end
						end
					end
				end
			end
			if b.grip then probe(b.grip.CFrame, { RS = true }) end
			local off = wd.OffHand
			if off and off.Kind == "weapon" then
				local KIN = require({ __mod = "Kinematics" })
				probe(b.parts.LW.CFrame * KIN.shown(wd, 1) * CFrame.Angles(0, math.rad(wd.GripRoll or 0), 0), { LS = true, LE = true })
			end
			if deep > 0.12 then bad += 1 end
			if deep > worst then worst, where = deep, NAME[part] end
		end
		table.insert(out, string.format("%s\t%s\t%s\tthrough %.2f (%s)\t%d of %d frames\tlowest %.2f", weapon, wd.Carry or "-", mv[1], worst, where, bad, n, low))
	end
end
print(table.concat(out, "\n"))
