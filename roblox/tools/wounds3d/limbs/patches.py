"""The places the limb wound link changes: (script, old lines, new lines). They fit on the scripts as install_weapon_styles.lua (PR 53) leaves them.
Every old text must stand in its script exactly once."""
W = ' -- [ElysiumLimbWounds]'
SS, RS = 'ServerScriptService.', 'ReplicatedStorage.'
PATCHES = [
(RS + 'LimbData', '''function L.wounded(limb)
''', '''-- [ElysiumLimbWounds] What a blow leaves behind, for the marks players see (InjuryFX): "cut" | "pierce" | "blunt" | "claw" | "bite".
-- A creature's attack names it itself (atk.Wound); for weapons it is how this blow was struck (the move's type), then the kind of weapon.
L.Causes = { cut = true, pierce = true, blunt = true, claw = true, bite = true }
function L.causeOf(atk, moveType, class)
	if L.Causes[atk.Wound] then return atk.Wound end
	local byClass = L.CFG.WoundKinds[class or "fists"]
	if byClass == "blunt" or moveType == "strike" or moveType == "blunt" then return "blunt" end -- a kick, a shove with the shaft, a mace
	if moveType == "thrust" then return "pierce" end
	if moveType == "slash" then return "cut" end
	return byClass or "cut"
end

-- [ElysiumLimbWounds] How bad a region looks: 1 healthy .. 4 broken.
function L.grade(hp, broken)
	return table.find(L.CFG.Thresholds, L.condition(hp, broken)) or 1
end

function L.wounded(limb)
'''),
(SS + 'LimbService', 'function S.hit(targetChar, attackerChar, atk, blow, rand)\n', 'function S.hit(targetChar, attackerChar, atk, blow, rand, moveType)' + W + ' moveType: "slash" | "thrust" | "strike" | "blunt"\n'),
(SS + 'LimbService', '''	targetChar:SetAttribute("LimbHurt_" .. region, (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut")
''', '''	-- [ElysiumLimbWounds] only a blow that made the region look worse leaves its own mark: a mace on a limb already cut does not turn the cut into a dent
	local seen = LIMB.grade(targetChar:GetAttribute("Limb_" .. region) or LIMB.CFG.MaxHP, targetChar:GetAttribute("LimbBroken_" .. region) == true)
	if LIMB.grade(math.floor(l.hp + 0.5), l.broken) > seen then
		targetChar:SetAttribute("LimbHurt_" .. region, LIMB.causeOf(atk, moveType, held and held.Class))
	end
'''),
(SS + 'CombatServer', 'LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil)', 'LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil, nil, move and move.type)'),
(SS + 'CombatServer', '''				applyDamage(t, c, att, atk)
				if t.state ~= "downed" and t.state ~= "dead" then
''', '''				applyDamage(t, c, att, atk)
				if atk.Wound and not t.unhurt then LIMBS.hit(t.char, att and att.char, { Damage = c, Wound = atk.Wound }) end''' + W + ''' bruises and marks, never wounds
				if t.state ~= "downed" and t.state ~= "dead" then
'''),
(SS + 'CreatureStrikes', "HyperArmor = n.armor == true, Zone = \"mid\", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,\n",
 "HyperArmor = n.armor == true, Zone = \"mid\", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,\n\t\t\tWound = n.wound," + W + "\n"),
(RS + 'CreatureData', 'rest: { number }, -- seconds before its next attack: least, most\n', 'rest: { number }, -- seconds before its next attack: least, most\n\twound: string?, -- the mark it leaves: "claw" | "bite" | "cut" | "pierce"; none: a bruise (LimbData.causeOf)\n'),
(RS + 'CreatureData', 'Leap = { kind = "light", ', 'Leap = { kind = "light", wound = "bite", '),
(RS + 'CreatureData', 'Reap = { kind = "heavy", ', 'Reap = { kind = "heavy", wound = "cut", '),
(RS + 'CreatureData', 'Lance = { kind = "light", ', 'Lance = { kind = "light", wound = "pierce", '),
(RS + 'CreatureData', 'Volley = { kind = "light", ', 'Volley = { kind = "light", wound = "pierce", '),
(RS + 'KoboldData', 'kind = "heavy", damage = 16,', 'kind = "heavy", wound = "claw", damage = 16,'),   # Clawdragger
(RS + 'KoboldData', 'kind = "heavy", damage = 14,', 'kind = "heavy", wound = "pierce", damage = 14,'), # Hornbearer
(RS + 'KoboldData', 'kind = "light", damage = 11,', 'kind = "light", wound = "pierce", damage = 11,'), # Lampbearer, one long stab
(RS + 'KoboldData', 'kind = "light", damage = 6,', 'kind = "light", wound = "bite", damage = 6,'),     # Young Kobold, mouth open
(RS + 'Skills.SkillConfig', 'attack = { Damage = 10, ', 'attack = { Wound = "pierce", Damage = 10, '), # boar, tusks
(RS + 'Skills.SkillConfig', 'attack = { Damage = 12, ', 'attack = { Wound = "bite", Damage = 12, '),   # wolf
(RS + 'Skills.SkillConfig', 'attack = { Damage = 22, ', 'attack = { Wound = "claw", Damage = 22, '),   # bear
(RS + 'Skills.SkillConfig', 'attack = { Damage = 26, ', 'attack = { Wound = "bite", Damage = 26, '),   # moonmarked wolf
(SS + 'HuntingService', 'Range = a.Range, Cone = a.Cone, Cost = 0,\n', 'Range = a.Range, Cone = a.Cone, Cost = 0, Wound = a.Wound,\n'),
(SS + 'BoulderHits', '{ Poise = def.poise })\n', '{ Poise = def.poise, Wound = if group == "Claw" then "claw" else "blunt" })' + W + '\n'),
(SS + 'DiveService', 'local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard\n', 'local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard\nlocal Limbs = require(ServerScriptService:WaitForChild("LimbService")) :: any' + W + '\n'),
(SS + 'DiveService', '''				d.human.Health -= EEL.Bite * d.human.MaxHealth
''', '''				d.human.Health -= EEL.Bite * d.human.MaxHealth
				Limbs.hit(d.char, nil, { Damage = EEL.Bite * 100, Wound = "bite" })''' + W + ''' the teeth show, nothing more
'''),
]
