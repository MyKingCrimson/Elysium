"""What perk cards change outside a fight: bandages, death, limbs, skinning, mining, the cold of the water, the player's own movement. Installed together with cards and abilities (patches_abilities.py)."""
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
A = ' -- [ElysiumCards]'
REQ = 'local CARDS = require(game:GetService("ServerScriptService"):WaitForChild("CardEffects"))' + A + '\n'
NEW = [(SPS + 'CardClient', 'LocalScript', P + 'client/CardClient.client.lua')]
PATCHES = [
    (SSS + 'GameServer', [
        ('local function useItem(player, list, i)\n', REQ + 'local function useItem(player, list, i)\n'),
        ('	invRemote:FireClient(player, "Used", s.id, use.over)\n', '	local over = CARDS.bandageTime(player, use.over)' + A + '\n	invRemote:FireClient(player, "Used", s.id, over)\n'),
        ('		local steps = math.max(1, math.floor(use.over / 0.25))\n', '		local steps = math.max(1, math.floor(over / 0.25))\n'),
        ('			task.wait(use.over / steps)\n', '			task.wait(over / steps)\n'),
        ('			if hum.Health < last - 0.01 then\n				notify(player, "The bandage slips.")\n', '			if hum.Health < last - 0.01 and not CARDS.unshaken(char) then' + A + '\n				notify(player, "The bandage slips.")\n'),
        ('	if not c then return end\n	local lost, names = {}, {}\n', '	if not c then return end\n	if CARDS.spared(player) then' + A + '\n		notify(player, "Beneath You: your bag stayed shut.")\n		return\n	end\n	local lost, names = {}, {}\n'),
    ]),
    (SSS + 'LimbService', [
        ('local S = {}\nlocal tracked = {}', REQ + 'local S = {}\nlocal tracked = {}'),
        ('	local e = LIMB.effects(st.limbs, twoHanded(char))\n', '''	local works = st.limbs''' + A + ''' a limb that broke a moment ago can still work
	for _, id in ipairs(LIMB.Regions) do
		local l = st.limbs[id]
		if l.broken and (l.worksUntil or 0) > os.clock() then
			if works == st.limbs then works = table.clone(st.limbs) end
			works[id] = { hp = LIMB.CFG.MaxHP, broken = false }
		end
		if l.wasBroken and not l.broken then CARDS.healed(char, id) end
		l.wasBroken = l.broken
	end
	local e = LIMB.effects(works, twoHanded(char))
'''),
        ('	if l.hp <= 0 and not l.broken then\n		l.broken = true\n		broke = true\n	end\n', '''	if l.hp <= 0 and not l.broken and not CARDS.breaks(char, regionId) then''' + A + '''
		l.hp = 1
	elseif l.hp <= 0 and not l.broken then
		l.broken = true
		broke = true
		local works = CARDS.stubborn(char, regionId)
		if works > 0 then
			l.worksUntil = os.clock() + works
			task.delay(works + 0.05, function() if tracked[char] == st then publish(char, st) end end)
		end
	end
'''),
    ]),
    (SSS + 'HuntingService', [
        ('local function nearestPlayer(pos, radius)\n', REQ + 'local function cowed(st, r)\n	return CARDS.cowed(r.player, st.root.Position, st.def.level, os.clock() - (st.angryAt or -math.huge))\nend\nlocal function nearestPlayer(pos, radius, st)\n'),
        ('		if d < radius and (not bd or d < bd) then best, bd = r, d end\n', '		if d < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end\n'),
        ('		if target and not (target.root.Parent and target.char.Parent) then target = nil end\n', '		if target and not (target.root.Parent and target.char.Parent) then target = nil end\n		if target and cowed(st, target) then' + A + ' Stare It Down\n			target, st.target = nil, nil\n			hum:MoveTo(pos)\n		end\n'),
        ('nearestPlayer(pos, def.aggro or 40)\n', 'nearestPlayer(pos, def.aggro or 40, st)\n'),
        ('	elseif r then\n		st.target = {', '	elseif r then\n		st.angryAt = os.clock()' + A + '\n		st.target = {'),
        ('	local dur = D.skinSeconds(knife.tier)\n', '	local dur = CARDS.skinTime(player, D.skinSeconds(knife.tier))' + A + '\n'),
        ('			if (root.Position - s.start).Magnitude > HK.SkinMove then', '			local steady = CARDS.steady(player, hum.Health < s.hp - 0.01)' + A + ' a blow does not end the work\n			if steady then s.start, s.hp = root.Position, math.min(s.hp, hum.Health) end\n			if (root.Position - s.start).Magnitude > HK.SkinMove then'),
        ('			if cs and cs ~= "idle" then return endSession(player, "cancel") end\n', '			if cs and cs ~= "idle" and not (steady and cs == "stunned") then return endSession(player, "cancel") end\n'),
        ('				cc.skinned[player] = true\n', '				cc.skinned[player] = true\n				PROG.skinned(player, cc.id)' + A + ' Know Your Prey\n'),
        ('-- the loot of one skin: { [itemId] = n }\n', 'local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService"))' + A + '\n-- the loot of one skin: { [itemId] = n }\n'),
    ]),
    (SSS + 'MiningService', [
        ('local M = {}\nlocal S, D, C, W\n', REQ + 'local M = {}\nlocal S, D, C, W\n'),
        ('	if state and state ~= "idle" then return nil, "Not while fighting." end\n', '	if state and state ~= "idle" and not (state == "stunned" and CARDS.steady(player, true)) then return nil, "Not while fighting." end' + A + '\n'),
        ('M.stop = stop\n', '''M.stop = stop

--''' + A[3:] + ''' Strike the Seam: a charged blow takes the vein down at once, for half of its ore. Stone Sense asks for the veins
JOBS.veins = function() return W and W.veins or {} end
JOBS.depleted = isDepleted
JOBS.strike = function(player, vein)
	local oreId, id = vein:GetAttribute("Ore"), vein:GetAttribute("VeinId")
	local ore = oreId and C.Ores[oreId]
	if not ore or isDepleted(player, id) then return false end
	if S.level(player, "Mining") < ore.lvl then
		S.notify(player, ("Needs Mining level %d."):format(ore.lvl))
		return false
	end
	local got = math.min(JOBS.half(C.Mining.Active.Yield), S.space(player, "Ore_" .. oreId))
	if got <= 0 then
		S.notify(player, "Your pack is full.")
		return false
	end
	if sessions[player] then stop(player, "") end
	S.add(player, "Ore_" .. oreId, got)
	S.addXP(player, "Mining", ore.xp * got)
	deplete(player, vein, prog(player, id))
	S.notify(player, ("Strike the Seam: %d %s."):format(got, ore.name or "ore"))
	return true
end
'''),
    ]),
    (RS + 'Diving.DiveRules', [
        ('	squeezed: number, -- studs too deep\n', '	hardy: number?,' + A + ' a card slows the cold down\n	squeezed: number, -- studs too deep\n'),
        ('* env.kit.cold * env.cold\n', '* env.kit.cold * env.cold * (s.hardy or 1)' + A + '\n'),
    ]),
    (SSS + 'DiveService', [
        ('	divers[player] = made\n', '	made.rules.hardy = char:GetAttribute("ColdMul")' + A + '\n	divers[player] = made\n'),
        ('		local s = d.rules\n', '		d.rules.hardy = d.char:GetAttribute("ColdMul")' + A + '\n		local s = d.rules\n'),
        ('			breath = s.breath, cold = s.cold,', '			hardy = s.hardy,' + A + '\n			breath = s.breath, cold = s.cold,'),
    ]),
    (RS + 'Diving.DiveClient', [
        ('a.breath, a.cold, a.greased, a.wort, a.vigor\n', 'a.breath, a.cold, a.greased, a.wort, a.vigor\n		rules.hardy = a.hardy' + A + '\n'),
    ]),
    (SSS + 'EquipmentService', [
        ('	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end\n', '	for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end\n	local cloak = false' + A + '\n	for _, worn in pairs(c.equipment) do if type(worn) == "table" and type(worn.id) == "string" and worn.id:find("Cloak") then cloak = true end end\n	char:SetAttribute("WornCloak", cloak or nil)\n'),
    ]),
    (SPS + 'ParkourClient', [
        ('local jumped, wantJump = false, 0', 'local MOVE = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Perks.Move' + A + '\nlocal keepUntil = 0 -- Keep the Speed: until then the speed of a slide or a swing does not fade\nlocal function hasCard(id) return player:GetAttribute("Card" .. id) == true end\nlocal jumped, wantJump = false, 0'),
        ('	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))\n', '	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))\n	if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end' + A + '\n'),
        ('		carryDir = slideDir\n', '		carryDir = slideDir\n		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end' + A + '\n'),
        ('		if time > 0.1 then leave(true) clearShown() end\n', '		if time > 0.1 then\n			leave(true)\n			clearShown()\n			if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end' + A + '\n		end\n'),
        ('or isWall(blocked) or not free() then\n		leave(true)\n', 'or isWall(blocked) or not free() then\n		leave(true)\n		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end' + A + '\n'),
        ('			carry = math.max(0, carry - CFG.Carry.Decay * dt)\n', '			if clock() >= keepUntil then carry = math.max(0, carry - CFG.Carry.Decay * dt) end' + A + '\n'),
        ('airDashes < CFG.AirDash.Charges then\n', 'airDashes < CFG.AirDash.Charges + (hasCard("TwiceInTheAir") and MOVE.dashes or 0) then' + A + '\n'),
        ('local function tryVault(fromAir)\n	local V = CFG.Vault\n', 'local function tryVault(fromAir, missed)' + A + ' missed: a hand that finds an edge a little out of reach\n	local V = CFG.Vault\n	if missed then\n		V = table.clone(V)\n		V.Reach += MOVE.reach\n		V.AirMax += MOVE.reach\n	end\n'),
        ('			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < 6 and tryVault(true) then return end\n', '			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < 6 and tryVault(true) then return end\n			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < -2 and hasCard("SecondHandhold") and tryVault(true, true) then return end' + A + '\n'),
    ]),
]
