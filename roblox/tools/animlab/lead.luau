-- Running attacks as the server judges them: from which starting distances (studs, middle to middle) a player's attack out of a run
-- lands on somebody who stands still, on their own screen, on the server without and with the margin for the body's delay
-- (AnimConfig.Net.BodyDelay), and what somebody gains who cheats by standing still instead of lunging.
--   python3 run.py LUAU ROBLOX_DIR lead.luau
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, CFG = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("AnimConfig")
local RIG, V3 = KIN.stockRig(1), Vector3.new
local LATE = CFG.Net.BodyDelay * 60
print("weapon", "move", "lunge", "lead at the blow", "screen to", "server today to", "server new to", "standing still to", "with margin")
local function test(nm, set)
	local wdef = WEAPONS[nm]
	for _, move in ipairs(MOVESETS.moves(set)) do if move.kind == "sprint" then
		local clip = MOVESETS.clip(nm, wdef, set, move, 1)
		local gap = CFG.Step.GapOf[move.id] or CFG.Step.GapOf[move.src] or CFG.Step.Gap
		local trk = (clip.hit or clip).move or clip.move
		local at = function(f) return trk and CLIPS.track(trk, f) or 0 end
		local most = 0
		-- the body's place on the attacker's screen: the run-in (22 studs/s) ends as the wind-up slows it, then the clip's lunge up to the gap
		local function run(D, late, lead, still)
			local best = 99
			local function body(f) return if still then 0 else math.min(at(math.max(f, 0)), math.max(0, D - gap)) - (f < 0 and -f / 60 * 22 or 0) end
			local prev
			for f = clip.marks.HitStart, clip.marks.HitEnd, 0.125 do
				local pose, roll, yaw = CLIPS.sample(clip.hit or clip, f, {}) pose.yaw = yaw
				local base, tip, blade = KIN.striker(RIG, pose, wdef, move.src, roll)
				if base then
					if clip.type == "thrust" and blade and move.src ~= "Butt" then base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude) end
					local d = D - body(f - late)
					if lead then
						local l = math.clamp(at(f) - at(f - LATE), 0, CFG.Net.LeadMax) most = math.max(most, l)
						d -= math.min(l, math.max(0, d - gap))
					end
					local q0, q1 = V3(0, -2.7, -d), V3(0, 2.2, -d)
					best = math.min(best, KIN.segDist(base, tip, q0, q1) - 1.35)
					if prev then best = math.min(best, KIN.segDist(prev, tip, q0, q1) - 1.35) end
					prev = tip
				end
			end
			return best <= 0
		end
		local function far(...) local m = 0 for D = 2.5, 14, 0.1 do if run(D, ...) then m = D end end return m end
		print(nm, move.id, string.format("%.1f", at(clip.marks.HitEnd)), "", string.format("%.1f\t%.1f\t%.1f\t%.1f\t%.1f", far(0, false), far(LATE, false), far(LATE, true), far(0, false, true), far(0, true, true)), string.format("lead %.1f", most))
	end end
end
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then test(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then test("Fists", MOVESETS.Sets[id]) end end
