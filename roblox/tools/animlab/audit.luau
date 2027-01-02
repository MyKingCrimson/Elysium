-- Scores every attack: what it can hit and when, and how clean the motion is.
-- One line per move, tab separated. Run on the old and the new sources and compare.
--!nocheck
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData")
local names = {}
for _, n in ipairs(WEAPONS.All) do table.insert(names, n) end
local function each(nm, set)
	local wdef = WEAPONS[nm]
	for _, move in ipairs(MOVESETS.moves(set)) do
		local r = scoreMove(KIN, CLIPS, nm, wdef, move, MOVESETS.clip(nm, wdef, set, move, tonumber(ARGS[2] or "1")))
		print(table.concat({ nm, r.move, r.kind, r.type, r.cover, string.format("%.1f\t%.1f\t%.2f\t%.0f\t%s\t%d\t%.2f\t%.2f\t%.2f",
			r.edge, r.thrust, r.reach, r.pop, r.popAt, r.through, r.dip, r.skate, r.float), table.concat(r.hits, ","), table.concat(r.look, ",") }, "\t"))
	end
end
for _, nm in ipairs(names) do if not ARGS[1] or ARGS[1] == nm then each(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
if not ARGS[1] or ARGS[1] == "Fists" then for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then each("Fists", MOVESETS.Sets[id]) end end end
