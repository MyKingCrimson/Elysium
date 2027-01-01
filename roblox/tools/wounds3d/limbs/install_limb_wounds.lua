local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these lines out again
-- Limb wounds and the marks players see: a creature's claws and teeth name their own mark, a thrust leaves another than a cut, a mark is not redrawn by a later bruise.
-- Comes after install_weapon_styles.lua. No uploads. Edit mode only.
local patches = {
{"ReplicatedStorage.LimbData",[=[
function L.wounded(limb)
]=],[=[
-- [ElysiumLimbWounds] What a blow leaves behind, for the marks players see (InjuryFX): "cut" | "pierce" | "blunt" | "claw" | "bite".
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
]=]},
{"ServerScriptService.LimbService",[=[
function S.hit(targetChar, attackerChar, atk, blow, rand)
]=],[=[
function S.hit(targetChar, attackerChar, atk, blow, rand, moveType) -- [ElysiumLimbWounds] moveType: "slash" | "thrust" | "strike" | "blunt"
]=]},
{"ServerScriptService.LimbService",[=[
	targetChar:SetAttribute("LimbHurt_" .. region, (LIMB.CFG.WoundKinds and LIMB.CFG.WoundKinds[held and held.Class or "fists"]) or "cut")
]=],[=[
	-- [ElysiumLimbWounds] only a blow that made the region look worse leaves its own mark: a mace on a limb already cut does not turn the cut into a dent
	local seen = LIMB.grade(targetChar:GetAttribute("Limb_" .. region) or LIMB.CFG.MaxHP, targetChar:GetAttribute("LimbBroken_" .. region) == true)
	if LIMB.grade(math.floor(l.hp + 0.5), l.broken) > seen then
		targetChar:SetAttribute("LimbHurt_" .. region, LIMB.causeOf(atk, moveType, held and held.Class))
	end
]=]},
{"ServerScriptService.CombatServer",[=[
LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil)]=],[=[
LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil, nil, move and move.type)]=]},
{"ServerScriptService.CombatServer",[=[
				applyDamage(t, c, att, atk)
				if t.state ~= "downed" and t.state ~= "dead" then
]=],[=[
				applyDamage(t, c, att, atk)
				if atk.Wound and not t.unhurt then LIMBS.hit(t.char, att and att.char, { Damage = c, Wound = atk.Wound }) end -- [ElysiumLimbWounds] bruises and marks, never wounds
				if t.state ~= "downed" and t.state ~= "dead" then
]=]},
{"ServerScriptService.CreatureStrikes",[=[
HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
]=],[=[
HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = n.reach[2], Cone = 0.35,
			Wound = n.wound, -- [ElysiumLimbWounds]
]=]},
{"ReplicatedStorage.CreatureData",[=[
rest: { number }, -- seconds before its next attack: least, most
]=],[=[
rest: { number }, -- seconds before its next attack: least, most
	wound: string?, -- the mark it leaves: "claw" | "bite" | "cut" | "pierce"; none: a bruise (LimbData.causeOf)
]=]},
{"ReplicatedStorage.CreatureData",[=[
Leap = { kind = "light", ]=],[=[
Leap = { kind = "light", wound = "bite", ]=]},
{"ReplicatedStorage.CreatureData",[=[
Reap = { kind = "heavy", ]=],[=[
Reap = { kind = "heavy", wound = "cut", ]=]},
{"ReplicatedStorage.CreatureData",[=[
Lance = { kind = "light", ]=],[=[
Lance = { kind = "light", wound = "pierce", ]=]},
{"ReplicatedStorage.CreatureData",[=[
Volley = { kind = "light", ]=],[=[
Volley = { kind = "light", wound = "pierce", ]=]},
{"ReplicatedStorage.KoboldData",[=[
kind = "heavy", damage = 16,]=],[=[
kind = "heavy", wound = "claw", damage = 16,]=]},
{"ReplicatedStorage.KoboldData",[=[
kind = "heavy", damage = 14,]=],[=[
kind = "heavy", wound = "pierce", damage = 14,]=]},
{"ReplicatedStorage.KoboldData",[=[
kind = "light", damage = 11,]=],[=[
kind = "light", wound = "pierce", damage = 11,]=]},
{"ReplicatedStorage.KoboldData",[=[
kind = "light", damage = 6,]=],[=[
kind = "light", wound = "bite", damage = 6,]=]},
{"ReplicatedStorage.Skills.SkillConfig",[=[
attack = { Damage = 10, ]=],[=[
attack = { Wound = "pierce", Damage = 10, ]=]},
{"ReplicatedStorage.Skills.SkillConfig",[=[
attack = { Damage = 12, ]=],[=[
attack = { Wound = "bite", Damage = 12, ]=]},
{"ReplicatedStorage.Skills.SkillConfig",[=[
attack = { Damage = 22, ]=],[=[
attack = { Wound = "claw", Damage = 22, ]=]},
{"ReplicatedStorage.Skills.SkillConfig",[=[
attack = { Damage = 26, ]=],[=[
attack = { Wound = "bite", Damage = 26, ]=]},
{"ServerScriptService.HuntingService",[=[
Range = a.Range, Cone = a.Cone, Cost = 0,
]=],[=[
Range = a.Range, Cone = a.Cone, Cost = 0, Wound = a.Wound,
]=]},
{"ServerScriptService.BoulderHits",[=[
{ Poise = def.poise })
]=],[=[
{ Poise = def.poise, Wound = if group == "Claw" then "claw" else "blunt" }) -- [ElysiumLimbWounds]
]=]},
{"ServerScriptService.DiveService",[=[
local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard
]=],[=[
local NET, MOVE, LIFT, EEL, GUARD = Config.Net, Config.Move, Config.Lift, Config.Eel, Config.Guard
local Limbs = require(ServerScriptService:WaitForChild("LimbService")) :: any -- [ElysiumLimbWounds]
]=]},
{"ServerScriptService.DiveService",[=[
				d.human.Health -= EEL.Bite * d.human.MaxHealth
]=],[=[
				d.human.Health -= EEL.Bite * d.human.MaxHealth
				Limbs.hit(d.char, nil, { Damage = EEL.Bite * 100, Wound = "bite" }) -- [ElysiumLimbWounds] the teeth show, nothing more
]=]}}
local function find(path)
	local at: any = game
	for _, name in string.split(path, ".") do at = at and at:FindFirstChild(name) end
	return at
end
local function count(text, what)
	local n, at = 0, 1
	while true do
		local from, to = string.find(text, what, at, true)
		if not from then return n end
		n += 1
		at = to + 1
	end
end
local lines, order, was, now = {}, {}, {}, {}
local bad, already = 0, 0
for i = 1, #patches do
	local p = patches[if MODE == "undo" then #patches + 1 - i else i]
	local path, old, new = p[1], p[2], p[3]
	if MODE == "undo" then old, new = new, old end
	local at = find(path)
	if at and not now[path] then
		was[path] = at.Source
		now[path] = (string.gsub(at.Source, "\r", ""))
		table.insert(order, path)
	end
	local text = now[path] or ""
	local longer, shorter = p[3], p[2]
	local has = count(text, longer) -- the new lines can hold the old ones, so look for the new first
	if MODE ~= "undo" and has == 1 then already += 1
	elseif MODE == "undo" and has == 0 and count(text, shorter) == 1 then already += 1
	elseif count(text, old) == 1 then
		local from, to = string.find(text, old, 1, true)
		now[path] = string.sub(text, 1, from - 1) .. new .. string.sub(text, to + 1)
	else
		bad += 1
		table.insert(lines, "DOES NOT FIT " .. path .. ": " .. string.sub(string.gsub(old, "%s+", " "), 1, 70))
	end
end
if bad > 0 then
	table.insert(lines, 1, "NOTHING CHANGED, " .. bad .. " places do not fit (is install_weapon_styles.lua in?)")
elseif MODE == "check" then
	table.insert(lines, "everything fits: " .. #patches .. " places in " .. #order .. " scripts, " .. already .. " already done")
else
	local n = 0
	for _, path in order do
		if now[path] ~= (string.gsub(was[path], "\r", "")) then
			local at = find(path)
			at.Source = now[path]
			assert((string.gsub(at.Source, "\r", "")) == now[path], path)
			n += 1
		end
	end
	table.insert(lines, MODE .. ": " .. n .. " scripts changed, " .. already .. " places already done")
end
print(table.concat(lines, "\n"))
return table.concat(lines, "\n")
