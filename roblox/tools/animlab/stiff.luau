--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData")
local RIG = KIN.stockRig(1)
local J = { "R", "W", "N", "RS", "RE", "LS", "LE", "RH", "LH", "RK", "LK" }
local function each(nm, set)
	local wdef = WEAPONS[nm]
	for _, move in ipairs(MOVESETS.moves(set)) do
		local clip = MOVESETS.clip(nm, wdef, set, move, 1)
		local su, e, n = clip.marks.HitStart, clip.marks.HitEnd, math.floor(clip.len)
		local tips, poses, mvs = {}, {}, {}
		for f = 0, n do
			local pose, roll, yaw, _, drop = CLIPS.sample(clip, f, {})
			pose.yaw = yaw pose.drop = clip.tracks and drop or 0
			local mv = CLIPS.track(clip.move, f)
			local b, t = KIN.striker(RIG, pose, wdef, move.src, roll)
			tips[f] = (t or Vector3.zero) + Vector3.new(0, 0, -mv)
			poses[f], mvs[f] = pose, mv
		end
		local v, top, topAt = {}, 0, 0
		for f = 1, n do v[f] = (tips[f] - tips[f - 1]).Magnitude if v[f] > top and f <= e + 4 and f >= su - 12 then top, topAt = v[f], f end end
		local inHit = 0 for f = su, e do inHit = math.max(inHit, v[math.max(f, 1)] or 0) end
		-- frames from 30 percent of the top speed to the top: how the blow gathers speed
		local g = topAt while g > 1 and v[g - 1] >= 0.3 * top do g -= 1 end
		-- body: how far trunk and hips go in the whole move, and frames where nothing moves
		local range, still, run = {}, 0, 0
		for _, k in J do local lo, hi = { 999, 999, 999 }, { -999, -999, -999 }
			for f = 0, n do local a = poses[f][k] if a then for i = 1, 3 do lo[i] = math.min(lo[i], a[i]) hi[i] = math.max(hi[i], a[i]) end end end
			local m = 0 for i = 1, 3 do m = math.max(m, hi[i] - lo[i]) end range[k] = m end
		local jump, where = 0, ""
		for f = 1, n do local most = 0 for _, k in J do local a, b = poses[f - 1][k], poses[f][k] if a and b then for i = 1, 3 do most = math.max(most, math.abs(a[i] - b[i])) end end end
			if most < 0.25 then run += 1 still = math.max(still, run) else run = 0 end
			if most > jump then jump, where = most, f - su end end
		local early = (tips[math.min(4, n)] - tips[0]).Magnitude -- what the eye gets in the first 4 frames
		local wind = 0 for f = 0, su do wind = math.max(wind, (tips[f] - tips[0]).Magnitude) end
		print(table.concat({ nm, move.name or "?", move.kind or clip.kind or "?", move.type, su, e, n, string.format("%.2f", top), topAt - su, string.format("%.2f", inHit / math.max(top, 0.01)), topAt - g + 1, string.format("%.0f", range.W), string.format("%.0f", math.max(range.RH, range.LH)), still, string.format("%.0f", jump), where, string.format("%.2f", early), string.format("%.1f", wind), string.format("%.1f", mvs[n] or 0), MOVESETS.Sets and set.name or "" }, "\t"))
	end
end
print("w\tmove\tkind\ttype\thit\tend\tlen\ttop\ttopAt\tinHit\tgather\twaist\thips\tstill\tjump\tjumpAt\tearly\twind\tstep\tset")
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then each(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then each("Fists", MOVESETS.Sets[id]) end end
