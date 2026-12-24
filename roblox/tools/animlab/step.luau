-- Which attacks lose their hit because the step now ends before the opponent (AnimConfig.Step)? One line for each that does, with the starting distance / sideways offset : studs short.
--   python3 run.py LUAU ROBLOX_DIR step.luau
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData")
local RIG, V3 = KIN.stockRig(1), Vector3.new
local function test(nm, set)
	local wdef = WEAPONS[nm]
	for _, move in ipairs(MOVESETS.moves(set)) do
		local clip = MOVESETS.clip(nm, wdef, set, move, 1)
		local ST = R_('AnimConfig').Step local NEAR = ST.GapOf[move.id] or ST.GapOf[move.src] or ST.Gap
		local function run(D, stop, side)
			local mv, last, prev, best = 0, 0, nil, 99
			for f = 0, clip.marks.HitEnd, 0.25 do
				local now = clip.move and CLIPS.track(clip.move, f) or 0
				local d = now - last last = now
				if d > 0 then d = math.min(d, math.max(0, D - stop - mv)) end
				mv = mv + d
				if f >= clip.marks.HitStart then
					local pose, roll, yaw = CLIPS.sample(clip.hit or clip, f, {})
					pose.yaw = yaw
					local base, tip, blade = KIN.striker(RIG, pose, wdef, move.src, roll)
					if base then
						if clip.type == "thrust" and blade and move.src ~= "Butt" then base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude) end
						local q0, q1 = V3(side, -2.7, -(D - mv)), V3(side, 2.2, -(D - mv))
						best = math.min(best, KIN.segDist(base, tip, q0, q1) - 1.35)
						if prev then best = math.min(best, KIN.segDist(prev, tip, q0, q1) - 1.35) end
						prev = tip
					end
				end
			end
			return best, mv
		end
		local bad, lost = {}, 0
		for D = 2, 14, 0.5 do for _, s in ipairs({ -0.75, 0, 0.75 }) do
			local o = run(D, 1.8, s) local n, m = run(D, NEAR, s)
			if o <= 0 and n > 0 then lost += 1 table.insert(bad, string.format("%.1f/%.2f:%.2f", D, s, n)) end
		end end
		if lost > 0 then print(table.concat({ nm, move.id, move.kind, lost, table.concat(bad, " ") }, "\t")) end
	end
end
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then test(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then test("Fists", MOVESETS.Sets[id]) end end
