-- Does the weapon you see follow the path it hits along?  python3 run.py LUAU ROOT follow.luau GRADE
-- For every blow, over the frames in which it can hit: degrees between the shown weapon and the hit path
-- (root mean square, a frame and a half early or late allowed), and the worst frame. Prints those over 15.
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData")
local RIG = KIN.stockRig(1)
local all, count, bad = 0, 0, {}
for _, nm in ipairs(WEAPONS.All) do
	local wdef = WEAPONS[nm]
	local set = MOVESETS.forWeapon(wdef)
	for _, move in ipairs(MOVESETS.moves(set)) do
		local clip = MOVESETS.clip(nm, wdef, set, move, tonumber(ARGS[1] or "1"))
		if move.type ~= "strike" and not wdef.NoModel and clip.hit then
			local arm = move.src == "L" and "L" or "R"
			local w = arm == "L" and wdef.OffHand and wdef.OffHand.Weapon or wdef
			local function axis(c, f)
				local p, _, ya = CLIPS.sample(c, f, {})
				p.yaw = ya
				return KIN.blade(RIG, p, w, arm, 0).axis
			end
			local su, e = clip.marks.HitStart, clip.marks.HitEnd
			local sum, n, worst, at = 0, 0, 0, 0
			for f = su, e, 0.5 do
				local a, best = axis(clip, f), 180
				for g = math.max(su, f - 1.5), math.min(e, f + 1.5), 0.25 do best = math.min(best, KIN.angle(a, axis(clip.hit, g))) end
				sum += best * best n += 1
				if best > worst then worst, at = best, f end
			end
			local off = math.sqrt(sum / n)
			all += off count += 1
			if off > 15 then table.insert(bad, { off, string.format("%.0f\t%s %s %s %s, worst %.0f at frame %g", off, nm, move.id, move.kind, move.type, worst, at) }) end
		end
	end
end
table.sort(bad, function(a, b) return a[1] > b[1] end)
print(string.format("%d blows, %.1f degrees off the hit path on average, %d over 15", count, all / count, #bad))
for _, b in ipairs(bad) do print(b[2]) end
