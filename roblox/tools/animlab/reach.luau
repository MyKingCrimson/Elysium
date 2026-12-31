-- Blows with the body itself: how far in front of the attacker's middle the sole, knuckles, knee or elbow stand while the blow counts,
-- and how deep that goes into somebody who stands where the step ends (AnimConfig.Step). Below 0 = short of the body.
--   python3 run.py LUAU ROBLOX_DIR reach.luau [body scale, 0.8 = dwarf]
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, CFG = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("AnimConfig")
local RIG, FRONT = KIN.stockRig(tonumber(ARGS[1]) or 1), 0.55 -- half a chest
local GIRTH = { Foot = 0.3, Fist = 0.12 } -- the sole and the knuckles stand this much in front of the point that wounds
print("move", "strikes with", "furthest", "step ends", "too deep", "hits by (below 0 = lands)", "kind")
local seen = {}
local function test(nm, set)
	local wdef = WEAPONS[nm]
	for _, move in ipairs(MOVESETS.moves(set)) do
		local clip = MOVESETS.clip(nm, wdef, set, move, 1)
		if not seen[move.id] and move.src and move.src ~= "Butt" and not tostring(move.src):find("Blade") and clip.marks and clip.marks.HitStart then
			local far, best = 0, 9
			local gap = CFG.stepGap(move, RIG.body)
			for f = clip.marks.HitStart, clip.marks.HitEnd + (move.kind == "sprint" and 6 or 0), 0.25 do
				local pose, roll, yaw = CLIPS.sample(clip.hit or clip, f, {}) pose.yaw = yaw
				local base, tip, blade = KIN.striker(RIG, pose, wdef, move.src, roll)
				if base and f <= clip.marks.HitEnd then best = math.min(best, KIN.segDist(base, tip, Vector3.new(0, -2.7, -gap), Vector3.new(0, 2.2, -gap)) - 1.35) end
				if base and not blade then far = math.max(far, -tip.Z) end
			end
			if far > 0 then
				seen[move.id] = true
				print(move.id, move.src, string.format("%.2f\t%.2f\t%.2f", far, gap, far - gap + FRONT + (GIRTH[move.src:match("Foot") or move.src:match("Fist")] or 0)), string.format("%.2f", best), move.kind)
			end
		end
	end
end
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then test(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then test("Fists", MOVESETS.Sets[id]) end end
