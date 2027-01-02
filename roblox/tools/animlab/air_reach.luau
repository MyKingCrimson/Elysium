--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, BOX = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("HitboxData")
local RIG = KIN.stockRig(1)
local function each(nm, set, move)
	if not move then return end
	local wdef = WEAPONS[nm]
	local clip = MOVESETS.clip(nm, wdef, set, move, 1)
	local su, e = clip.marks.HitStart, clip.marks.HitEnd
	local out, first, last, n = {}, nil, nil, 0
	for press = 0, 29 do
		local hit = false
		for _, dist in { 3, 4.5 } do -- a standing foe this far off at the contact
			local there = CFrame.new(0, 0, -dist) * CFrame.Angles(0, math.pi, 0)
			local b0, t0
			for f = su, e, 0.5 do
				local T = (press + f) / 60
				local y = math.max(0, 50 * T - 98.1 * T * T)
				local pose, roll, yaw, _, drop = CLIPS.sample(clip, f, {}) pose.yaw = yaw pose.drop = drop
				local b, t = KIN.striker(RIG, pose, wdef, move.src, roll)
				if b then b += Vector3.new(0, y, 0) t += Vector3.new(0, y, 0)
					if b0 then for s = 0, 4 do if BOX.bodyGap(KIN.segDist, there, 1, "stand", b0:Lerp(b, s / 4), t0:Lerp(t, s / 4)) <= BOX.radius(nm, move.src) then hit = true end end end
					b0, t0 = b, t end
			end
		end
		if hit then n += 1 end
		out[press + 1] = hit and "#" or "."
	end
	print(("%-11s hit %2d-%2d  "):format(nm, su, e), table.concat(out), ("%d%%"):format(n / 30 * 100))
end
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then local s = MOVESETS.forWeapon(WEAPONS[nm]) each(nm, s, s.Air) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then each("Fists", MOVESETS.Sets[id], MOVESETS.Sets[id].Air) end end
