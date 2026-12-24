-- Cleans the still poses of every moveset (Guard, Idle, Block, Parry): prints the arm angles that keep the arms and
-- the weapon out of the body and both hands on a two-handed weapon. ARGS[1] = one moveset. See stances.py.
local R_ = function(n) return require({ __mod = n }) end
local KIN, MOVESETS, WEAPONS = R_("Kinematics"), R_("Movesets"), R_("WeaponData")
local byName = {}
for _, nm in ipairs(WEAPONS.All) do byName[WEAPONS[nm].Moveset] = byName[WEAPONS[nm].Moveset] or nm end
for _, id in ipairs(MOVESETS.Order) do
	local set = MOVESETS.Sets[id]
	if not ARGS[1] or ARGS[1] == "" or ARGS[1] == id then
		local wdef = WEAPONS[byName[id] or "Fists"]
		for _, at in ipairs({ { "Guard" }, { "Idle" }, { "Block" }, { "Parry", "deflect" }, { "Parry", "settle" } }) do
			local pose = set[at[1]]
			if pose and at[2] then pose = pose[at[2]] end
			if pose then
				local relaxed = at[1] == "Idle"
				local two = wdef.TwoHanded and not relaxed
				local function try(seed)
					local p = {}
					for k, v in pairs(pose) do p[k] = table.clone(v) end
					local orig = KIN.blade(KIN.stockRig(1), p, wdef, "R", 0)
					if seed then for k, v in pairs(seed) do p[k] = table.clone(v) end end
					local c = Unclip(KIN, { [0] = p }, 0, { wdef = wdef, keep = function() return relaxed and 0 or 0.35 end, hold = not relaxed, iters = 8,
						loose = two and -0.15 or nil, reg = two and 0.002 or nil, soft = relaxed and 0.15 or nil, axis = orig.axis })
					return p, c
				end
				local p, c = try()
				if two then -- the hands of a two-handed weapon stand well in front: tried from several arms
					for _, x in ipairs({ 20, 50, 80 }) do for _, z in ipairs({ -45, -20, 10 }) do for _, e in ipairs({ 30, 70 }) do
						local q, d = try({ RS = { x, 0, z }, RE = { e, 0, 0 }, RW = { -50 - x + 20, 0, 0 } })
						if d < c - 0.02 then p, c = q, d end
					end end end
				end
				if c > 0.03 then print(string.format("# %s %s %s left %.3f", id, at[1], at[2] or "", c)) end
				local t = {}
				for _, k in ipairs({ "RS", "RE", "RW", "LS", "LE", "LW" }) do
					local v = p[k]
					if v and (math.abs(v[1]) + math.abs(v[2]) + math.abs(v[3])) > 0.5 then table.insert(t, string.format('"%s":[%d,%d,%d]', k, math.round(v[1]), math.round(v[2]), math.round(v[3]))) end
				end
				print(string.format('{"set":"%s","pose":"%s","key":"%s","arms":{%s}}', id, at[1], at[2] or "", table.concat(t, ",")))
			end
		end
	end
end
