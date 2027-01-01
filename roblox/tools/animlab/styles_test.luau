-- The blows of WeaponStyles as the game plays them (Clips, Kinematics): where point, hands and feet are in every half frame. styles_test.py compares them with the films.
local KIN, CLIPS, MOVESETS, WEAPONS, BOX = require({ __mod = "Kinematics" }), require({ __mod = "Clips" }), require({ __mod = "Movesets" }), require({ __mod = "WeaponData" }), require({ __mod = "HitboxData" })
local weapon = ARGS[1]
local wdef = WEAPONS[weapon]
local set, rig = MOVESETS.forWeapon(wdef), KIN.stockRig(1)
for _, problem in ipairs(MOVESETS.validate()) do if string.find(problem, set.id, 1, true) then print("PROBLEM " .. problem) end end
for _, move in ipairs(MOVESETS.moves(set)) do
	if move.motion then
		local clip = MOVESETS.clip(weapon, wdef, set, move)
		print(string.format("@%s %d %d %d %s", move.id, clip.startup, clip.active, clip.len, clip.type))
		for f = 0, clip.len, 0.5 do
			local pose, roll, yaw, _, drop = CLIPS.sample(clip, f, {})
			pose.yaw, pose.drop = yaw, drop
			local at = Vector3.new(CLIPS.track(clip.side, f), 0, -CLIPS.track(clip.move, f))
			local out = { f }
			local grip = KIN.part(rig, pose, "RW") * KIN.shown(wdef, 1) * CFrame.Angles(0, math.rad((wdef.GripRoll or 0) + roll), 0) * (CLIPS.carried(clip, f, "slip") or CFrame.identity)
			for _, v in ipairs({ grip * Vector3.new(0, wdef.Reach, 0), grip * Vector3.new(0.5, 0, 0), KIN.part(rig, pose, "LW").Position, KIN.part(rig, pose, "RA").Position, KIN.part(rig, pose, "LA").Position, KIN.part(rig, pose, "N").Position }) do
				v += at
				for _, n in ipairs({ v.X, v.Y, v.Z }) do table.insert(out, string.format("%.3f", n)) end
			end
			print(table.concat(out, " "))
		end
	end
end
