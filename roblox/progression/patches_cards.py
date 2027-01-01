"""What the perk cards change in the live scripts, on top of patches.py (which is in the playtest file since Dec 31).
Each call into CardEffects goes through CombatServer's own skillsCall, so a fault in a card can never stop a fight.
Agreed with the combat thread: no wind-up, recovery, rate or pause is touched. Anchors must fit both the playtest file and PR 53."""
NAME = 'Cards'
OUT = 'install_cards.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
NEW = [
    (SSS + 'CardEffects', 'ModuleScript', P + 'server/CardEffects.lua'),
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (SSS + 'SkillService', 'ModuleScript', 'roblox/skills/SkillService.lua'),
    (FOLDER + 'ProgressionConfig', 'ModuleScript', P + 'shared/ProgressionConfig.lua'),
    (FOLDER + 'ProgressionRules', 'ModuleScript', P + 'shared/ProgressionRules.lua'),
]
T = ' -- [ElysiumCards]'
PATCHES = [
    (SSS + 'CombatServer', [
        # the module, and a stand-in for a place without it
        ('''local function skillsCall(fn, fallback, ...)
	local ok, res = pcall(fn, ...)
	if not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end
	return res
end
''', '''local function skillsCall(fn, fallback, ...)
	local ok, res = pcall(fn, ...)
	if not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end
	return res
end
-- [ElysiumCards] what perk cards do (CardEffects). card(name, fallback, ...) asks it; without the module every answer is the fallback
local CARDS
do
	local mod = ServerScriptService:FindFirstChild("CardEffects")
	local ok, res = pcall(function() return mod and require(mod) end)
	if ok and res then CARDS = res elseif not ok then warn("[ElysiumCards] " .. tostring(res)) end
end
local function card(name, fallback, ...)
	if not CARDS then return fallback end
	return skillsCall(CARDS[name], fallback, ...)
end
'''),
        ('''			setState(f, "dead")
			crackRing(f)
		end
	end)
''', '''			setState(f, "dead")
			crackRing(f)
			card("died", nil, f)''' + T + '''
		end
	end)
'''),
        ('	giveWeapon(char, f.weapon)\n	publishBuild(f)\n	publishWeaponLevel(f)\n	local onPlayer', '	giveWeapon(char, f.weapon)\n	publishBuild(f)\n	publishWeaponLevel(f)\n	card("spawned", nil, f)' + T + '\n	local onPlayer'),
        ('		f.hum.WalkSpeed = ACFG.Block.WalkSpeed\n', '		f.hum.WalkSpeed = card("speed", ACFG.Block.WalkSpeed, f, card("blockSpeed", ACFG.Block.WalkSpeed, f, ACFG.Block.WalkSpeed, CFG.WalkSpeed))' + T + '\n'),
        ('set by MagicService while a spell is being cast\n		f.hum.WalkSpeed = speed\n', 'set by MagicService while a spell is being cast\n		f.hum.WalkSpeed = card("speed", speed, f, speed)' + T + '\n'),
        ('	cancelSwing(f, "hit")\n	f.chain = 0\n	f.buffered = nil\n	f.blocking = false\n',
         '	duration = card("stunFor", duration, f, duration, reaction)' + T + ' 0: the card keeps them on their feet\n	if duration <= 0 then return end\n'
         '	cancelSwing(f, "hit")\n	f.chain = 0\n	f.buffered = nil\n	f.blocking = false\n'),
        # damage
        ('local function applyDamage(target, amount, attacker, atk)\n	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)\n',
         'local function applyDamage(target, amount, attacker, atk, swing, guarded)' + T + ' swing: the running attack; guarded: it met a guard\n'
         '	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)\n'
         '	if not (atk and atk.Ill) then amount = card("damage", amount, target, amount, attacker, atk, swing, guarded) end' + T + '\n'),
        ('''		if before - amount <= 0 then
			if target.creature then
				target.hum.Health = 0
''', '''		if before - amount <= 0 and card("deadly", false, target, attacker) then''' + T + '''
			-- the card keeps them up for a moment: CardEffects ends it
		elseif before - amount <= 0 then
			if target.creature then
				target.hum.Health = 0
				if before > 0 then card("beaten", nil, target, attacker, swing) end''' + T + '''
'''),
        ('				if target.yields then yield(target) else down(target) end\n', '				if target.yields then yield(target) else down(target) end\n				card("beaten", nil, target, attacker, swing)' + T + '\n'),
        ('	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)\n',
         '	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)\n	card("damaged", nil, target, attacker, before, target.hum.Health)' + T + '\n'),
        # one hit
        ('		if lk == "Heavy" then execute(target) end\n', '		if lk == "Heavy" then\n			execute(target)\n			card("died", nil, target, attacker)' + T + '\n		end\n'),
        ('		send("Dodged", target.char, attacker.char)\n', '		send("Dodged", target.char, attacker.char)\n		card("dodged", nil, target, attacker, th - target.iStart)' + T + '\n'),
        ('			flash(target, "Parry")\n', '			flash(target, "Parry")\n			card("parried", nil, target, attacker, a)' + T + '\n'),
        ('		applyDamage(target, atk.Damage * a.dmgMul * B.Chip, attacker, atk)\n', '		applyDamage(target, atk.Damage * a.dmgMul * B.Chip, attacker, atk, a, true)' + T + '\n		card("blocked", nil, target, attacker)\n'),
        ('			send("GuardBreak", target.char)\n			if SKILLS.use', '			send("GuardBreak", target.char)\n			card("guardBroken", nil, target, attacker)' + T + '\n			if SKILLS.use'),
        ('	applyDamage(target, dmg, attacker, atk)\n	local region = target.unhurt', '	applyDamage(target, dmg, attacker, atk, a)' + T + '\n	local region, broke = target.unhurt'),
        ('	local reaction = "flinch"\n	if target.state ~= "downed"', '	card("hit", nil, target, attacker, a, broke)' + T + '\n	local reaction = "flinch"\n	if target.state ~= "downed"'),
        ('			or t < target.immuneUntil\n', '			or t < target.immuneUntil\n		local bound = not atk.Finisher and card("armored", false, target, attacker, a)' + T + ' a blow the card shrugs off\n'),
        ('			reaction = "grounded"\n		elseif armored then\n', '			reaction = "grounded"\n		elseif armored or bound then' + T + '\n'),
        ('		elseif move and move.knockdown and not target.noKnockdown then\n', '		elseif move and move.knockdown and not target.noKnockdown and card("onlyPushed", false, target, dir) then' + T + '\n			reaction = "armor"\n		elseif move and move.knockdown and not target.noKnockdown then\n'),
        ('			push(target, dir, B.PushHeavy.dist, B.PushHeavy.frames)\n', '			push(target, dir, B.PushHeavy.dist * card("pushMul", 1, target), B.PushHeavy.frames)' + T + '\n'),
        ('			push(target, dir, p.dist, p.frames)\n', '			push(target, dir, p.dist * card("pushMul", 1, target), p.frames)' + T + '\n'),
        # swinging
        ('	send("Swing", f.char, f.weapon, legacyKind(move.kind), index,', '	card("swing", nil, f, a)' + T + '\n	send("Swing", f.char, f.weapon, legacyKind(move.kind), index,'),
        ('	a.dmgMul = 1 + a.charge * (a.move.charge.bonus or 0)\n', '	a.dmgMul = 1 + a.charge * (a.move.charge.bonus or 0)\n	card("charged", nil, f, a)' + T + '\n'),
        ('	if f.resolve < ACFG.Input.FeintCost then return end\n	f.resolve -= ACFG.Input.FeintCost\n', '	local price = card("feintCost", ACFG.Input.FeintCost, f, ACFG.Input.FeintCost)' + T + '\n	if f.resolve < price then return end\n	f.resolve -= price\n	card("feinted", nil, f)\n'),
        ('	if f.state ~= "idle" or f.blocking then\n		-- an input made', '	if kind == "Heavy" and f.blocking and f.state == "idle" and card("stance", false, f) then return false end' + T + '\n	if f.state ~= "idle" or f.blocking then\n		-- an input made'),
        # held blows: the raised weapon waits while the key is down, once per chain, for at most what the card allows; it is seen by everyone
        ('	local a = f.atk\n	local clip = a.clip\n	if a.charging then\n', '''	local a = f.atk
	local clip = a.clip
	if a.heldAt then''' + T + ''' a blow held back
		if t - a.heldAt < ((a.slot == "Heavy" and f.heavyHeld or a.slot == "Light" and f.lightHeld) and a.holdFor or a.holdLeast or 0) then return end
		a.t0 = t - a.heldFrame / FPS / a.rate
		a.heldAt = nil
		send("Charge", f.char, false, 0)
	end
	if a.charging then
'''),
        ('	if a.charging then return a.clip.marks.ChargeAt end\n', '	if a.charging then return a.clip.marks.ChargeAt end\n	if a.heldAt then return a.heldFrame end' + T + '\n'),
        ('	if action == "Light" or action == "Heavy" or action == "Skill" then\n		if action == "Heavy" then f.heavyHeld = arg == true end\n',
         '	if f.state == "knockdown" and (action == "Light" or action == "Heavy" or action == "Dodge") and card("rise", false, f, action) then return end' + T + '\n'
         '	if action == "LightRelease" then f.lightHeld = false return end\n'
         '	if action == "Light" or action == "Heavy" or action == "Skill" then\n		if action == "Heavy" then f.heavyHeld = arg == true end\n		if action == "Light" then f.lightHeld = arg == true end\n'),
        # guard
        ('	setTell(f, "Block")\n	updateSpeed(f)\nend\n', '	if card("noGuard", false, f) then f.blockFrom = math.huge end' + T + ' a parry still counts, the guard behind it holds nothing\n	card("guardUp", nil, f)\n	setTell(f, "Block")\n	updateSpeed(f)\nend\n'),
        # dodging, sprinting, drawing
        ('	if t < f.dodgeReadyAt then return false end\n', '	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end' + T + '\n'),
        ('	if f.resolve < def.cost + (cancelling', '	local price = card("dodgeCost", def.cost, f, def.cost)' + T + '\n	if f.resolve < price + (cancelling'),
        ('	f.resolve -= def.cost\n', '	f.resolve -= card("dodgeCost", price, f, def.cost, true)' + T + '\n'),
        ('		local on = arg == true and f.state == "idle" and not f.blocking\n', '		local on = arg == true and f.state == "idle" and not f.blocking and card("canSprint", true, f)' + T + '\n'),
        ('	send("Equip", f.char, name)\n', '	card("drew", nil, f)' + T + '\n	send("Equip", f.char, name)\n'),
        # the loop
        ('			if f.dash then stepDash(f, t, dt) end\n', '			if f.dash then stepDash(f, t, dt) end\n			card("tick", nil, f)' + T + '\n'),
        ('(char:GetAttribute("SkillResolveMul") or 1) * dt)', '(char:GetAttribute("SkillResolveMul") or 1) * card("regen", 1, f) * dt)'),
        ('				queueHit(f, target, a, fr)\n', '				card("touched", nil, f, target, a, pos, wb, wt)' + T + '\n				queueHit(f, target, a, fr)\n'),
        ('	f.weapon = name\n	f.chain = 0\n', '	local before = f.weapon' + T + '\n	f.weapon = name\n	f.chain = card("swapped", 0, f, before, f.chain)\n'),
        # what the cards may do to a fight
        ('---------------------------------------------------------------------------\n-- The frame loop\n', '''-- [ElysiumCards] what CardEffects may do here
if CARDS then
	CARDS.bind({
		now = now, stun = function(f, seconds, reaction, dir) stun(f, seconds, "Stunned", reaction, dir.Magnitude > 0.1 and dir.Unit or nil) end,
		knockdown = knockdown, push = push, damagePoise = damagePoise, speed = updateSpeed, maxPoise = CFG.MaxPoise,
		each = function(fn) for _, f in pairs(fighters) do if f.char.Parent and f.state ~= "dead" then fn(f) end end end,
		-- up from the ground at once; the fall itself is never cut short
		rise = function(f)
			if f.state ~= "knockdown" or not f.stateUntil or f.stateUntil - now() > ACFG.React.Knockdown.lie then return false end
			f.stateUntil, f.stateNext = nil, nil
			getUp(f)
			return true
		end,
		airborne = airborne, hit = function(f, g, a) queueHit(f, g, a, 0) end,
		-- a fire to hold a blade in: a furnace or forge, or a part that burns
		fire = function(at, reach)
			for _, part in ipairs(workspace:GetPartBoundsInRadius(at, reach)) do
				local prompt = part:FindFirstChildWhichIsA("ProximityPrompt", true)
				local station = prompt and prompt:GetAttribute("Station")
				if station == "Furnace" or station == "GreatFurnace" or station == "CrimsonForge" or part:FindFirstChildWhichIsA("Fire") then return true end
				local p = part:FindFirstChildWhichIsA("ParticleEmitter", true)
				if p and (p.Name:find("Fire") or p.Name:find("Flame")) then return true end
			end
			return false
		end,
		night = function() local hour = game:GetService("Lighting").ClockTime return hour < 6 or hour > 18.5 end,
		foe = function(f, g) return canHit(f, g) and (g.player ~= nil or not SKILLS.classify or SKILLS.classify(g) ~= "neutral") end,
		hurt = function(f, amount, by, atk) if f.char.Parent and f.state ~= "dead" and f.state ~= "downed" then applyDamage(f, amount, by, atk) end end,
		finish = function(f, by)
			if f.creature then f.hum.Health = 0 else down(f) end
			card("beaten", nil, f, by)
		end,
		say = function(f, words) if f.player and SKILLS.notify then SKILLS.notify(f.player, words) end end,
	})
end

---------------------------------------------------------------------------
-- The frame loop
'''),
    ]),
    (SSS + 'SpellService', [
        ('t - st.lastCast >= K.Mana.RegenDelay then', 't - st.lastCast >= K.Mana.RegenDelay - (char:GetAttribute("SkillManaSooner") or 0) then' + T),
    ]),
]
# lines that differ between the playtest file and the combat thread's PR 53: (script, one of these anchors, its text)
_HIT = '	if f.state == "windup" and frame >= marks.HitStart then\n		setState(f, "active")\n		a.lastFrame = marks.HitStart\n'
def _held(opens): return '''	if f.state == "windup" and not a.asked and not a.simple and frame >= marks.HitStart - 8 and frame < marks.HitStart then''' + T + ''' may it wait here?
		a.asked = true
		if a.slot == "Heavy" and f.heavyHeld or a.slot == "Light" and f.lightHeld then
			local most = card("hold", 0, f, a, ''' + opens + ''')
			if most > 0 then
				a.heldAt, a.holdFor, a.heldFrame = t, most, frame
				send("Charge", f.char, true, 0, frame)
				return
			end
		end
	end
'''
EITHER = [
    (SSS + 'CombatServer', [
        (_HIT + '	end\n', _held('f.chain > 1') + _HIT + '	end\n'),
        (_HIT + '		if a.slot == "Light"', _held('BOXES.opens(f.weapon, f.chain, a.set.Chain)') + _HIT + '		if a.slot == "Light"'),
    ]),
    (SSS + 'CombatServer', [
        ('		local window = (P.Window + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0)) * (', '		local window = card("parryFrames", P.Window, target, P.Window + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * ('),
        ('		local window = ((target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0)) * (', '		local window = card("parryFrames", P.Window, target, (target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0), attacker, a) * ('),
    ]),
    (SSS + 'CombatServer', [
        ('		local window = (P.Window + (tdef.ParryBonus or 0)) / FPS\n', '		local window = card("parryFrames", P.Window, f, P.Window + (tdef.ParryBonus or 0)) / FPS' + T + '\n'),
        ('		local window = (f.parryFrames + (tdef.ParryBonus or 0)) / FPS\n', '		local window = card("parryFrames", P.Window, f, f.parryFrames + (tdef.ParryBonus or 0)) / FPS' + T + '\n'),
    ]),
    (SSS + 'CombatServer', [
        ('		local broke = damagePoise(target, atk.Poise)\n', '		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true))' + T + '\n'),
        ('		local broke = damagePoise(target, atk.Poise * (target.char:GetAttribute("GuardCostMul") or 1))', '		local broke = damagePoise(target, card("poise", atk.Poise, target, atk.Poise, attacker, a, true) * (target.char:GetAttribute("GuardCostMul") or 1))'),
    ]),
]
