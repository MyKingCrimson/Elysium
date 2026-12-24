-- [ElysiumStats] set one weapon's own XP directly (admin / tests)
function S.setWeaponXP(player, weapon, xp)
	local k = S.data(player)
	if not (k and K.Mastery.Class[weapon] and type(xp) == "number" and xp == xp) then return false end
	k.weapons = k.weapons or {}
	k.weapons[weapon] = xp > 0 and math.min(xp, D.xpForLevel("Weapon", K.Skills.MaxLevel)) or nil
	S.publish(player)
	return true
end

