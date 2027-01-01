"""The perk cards you use yourself, and the capstones, mixed cards and weapon cards that were still missing (CardDeeds). Goes on top of install_abilities.lua,
which is in the playtest file since Jan 1. Every anchor fits both that file and the combat thread's joined scripts (PR 53), in either order."""
NAME, OUT = 'Card deeds', 'install_card_deeds.lua'
P = 'roblox/progression/'
SSS, RS, SPS = 'ServerScriptService.', 'ReplicatedStorage.', 'StarterPlayer.StarterPlayerScripts.'
FOLDER = RS + 'Progression.'
T = ' -- [ElysiumDeeds]'
NEW = [
    (SSS + 'CardDeeds', 'ModuleScript', P + 'server/CardDeeds.lua'),
    (SSS + 'CardEffects', 'ModuleScript', P + 'server/CardEffects.lua'),
    (SSS + 'AbilityService', 'ModuleScript', P + 'server/AbilityService.lua'),
    (SSS + 'ProgressionService', 'ModuleScript', P + 'server/ProgressionService.lua'),
    (SSS + 'SkillService', 'ModuleScript', 'roblox/skills/SkillService.lua'),
    (FOLDER + 'ProgressionConfig', 'ModuleScript', P + 'shared/ProgressionConfig.lua'),
    (FOLDER + 'ProgressionBuild', 'ModuleScript', P + 'shared/ProgressionBuild.lua'),
    (FOLDER + 'AbilityFX', 'ModuleScript', P + 'client/AbilityFX.lua'),
    (SPS + 'AbilityClient', 'LocalScript', P + 'client/AbilityClient.client.lua'),
    (SPS + 'CardClient', 'LocalScript', P + 'client/CardClient.client.lua'),
    (SSS + 'GroupService', 'ModuleScript', P + 'server/GroupService.lua'),
    (SSS + 'GroupCards', 'ModuleScript', P + 'server/GroupCards.lua'),
    (FOLDER + 'ProgressionAdmin', 'ModuleScript', P + 'shared/ProgressionAdmin.lua'),
    (SPS + 'GroupClient', 'LocalScript', P + 'client/GroupClient.client.lua'),
    (SSS + 'SailingJob', 'ModuleScript', P + 'server/SailingJob.lua'),
    (SPS + 'JobPerkClient', 'LocalScript', P + 'client/JobPerkClient.client.lua'),
    (SPS + 'CardKeyClient', 'LocalScript', P + 'client/CardKeyClient.client.lua'),
]
J = ' -- [ElysiumJobPerks]'
GR = ' -- [ElysiumGroups]'
SAIL = 'local SAILING = require(ServerScriptService:WaitForChild("SailingJob")) :: any' + J + '\n'
# DiveService also carries these lines in the diving thread's own sources: without SailingJob nothing changes there
DIVE_SAIL = '''local job = game:GetService("ServerScriptService"):FindFirstChild("SailingJob") -- [ElysiumJobPerks]
local SAILING = if job then require(job) :: any else setmetatable({}, { __index = function() return function() return nil end end }) :: any
'''
# the float of a lift bladder, cut out of liftUp so that the Lift Bag can use it
LIFT_OLD = '''	local p, now = d.root.Position, SeaClock.now()
	local part = plain(Vector3.new(2.4, 2.4, 2.4), CFrame.new(p), Theme.Dive.Bladder, "Ball", folder)
	part.Name = "DiveLift"
	local l: Lift = { part = part, x = p.X, z = p.Z, y0 = p.Y, t0 = now, id = id, count = count }
	part:SetAttribute("Y0", p.Y)
	part:SetAttribute("T0", now)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "Take", ("%s x%d"):format(Items.Items[id].name, count)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Finds.Hold, LIFT.Reach, false
	prompt.Parent = part
	prompt.Triggered:Connect(function(who) -- goes with the part
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if l.count <= 0 or not root or ((root :: BasePart).Position - part.Position).Magnitude > LIFT.Reach + 8 then
			return
		end
		local had = l.count
		l.count = 0
		local left = hook("GiveItem", who, id, had)
		l.count = if type(left) == "number" then left else had
		if l.count <= 0 then
			endLift(l)
		end
	end)
	table.insert(lifts, l)
	return true, nil
end
'''
RAISE = '-- [ElysiumJobPerks] ties a bladder to something and lets go\nfunction raise(d: Diver, id: string, count: number)\n' + LIFT_OLD.replace('	return true, nil\nend\n', 'end\n') + '\n'
def _bandage(what):
    return ('hum.Health = math.min(hum.MaxHealth, hum.Health + %s)\n' % what,
            'if not CARDS.medicine(char, %s, function(n) if hum.Health > 0 then hum.Health = math.min(hum.MaxHealth, hum.Health + n) end end) then hum.Health = math.min(hum.MaxHealth, hum.Health + %s) end%s\n' % (what, what, T))
PATCHES = [
    (SSS + 'CombatServer', [
        # Quicker Still
        ('	if not a or f.state ~= "windup" or a.kind ~= "light" or a.simple then return end\n', '	if not a or f.state ~= "windup" or a.kind ~= "light" and not card("feintable", false, f, a) or a.simple then return end' + T + '\n'),
        # Past the Limit
        ('		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max then return end\n', '		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max + card("chargeMore", 0, f) then return end' + T + '\n'),
        # Turn With It, Full Load
        ('	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]\n', '	if t < f.dodgeReadyAt or not card("canDodge", true, f) then return false end -- [ElysiumCards]\n'
         '	if f.atk and f.atk.charging and card("turnWith", false, f, f.root.CFrame.LookVector * fwd + f.root.CFrame.RightVector * side, ACFG.Dash.Kinds.roll.cost) then' + T + ' the raised blow stays raised\n		f.dodgeReadyAt = t + ACFG.Dash.Cooldown\n		return true\n	end\n'),
        ('	local kind = dashKind(f, fwd, side)\n', '	local kind = dashKind(f, fwd, side)\n	kind = card("dashKind", kind, f, kind)' + T + '\n'),
        ('	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }\n', '	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }\n	card("dashed", nil, f)' + T + '\n'),
        # Pommel Strike, Belt Grab
        ('		card("drop", false, f) -- [ElysiumAbilities]\n		blockStart(f)\n', '		card("drop", false, f) -- [ElysiumAbilities]\n		if card("guardKey", false, f) then return end' + T + ' the key struck with the hilt\n		blockStart(f)\n'),
        # Come Back Here: a thrown weapon can't be drawn
        ('	if f.weapon == name then return true end\n', '	if f.weapon == name then return true end\n	if not card("canHold", true, f, name) then return false end' + T + '\n'),
        # groups: friends hurt each other for a share, a heavy blow of theirs only makes you flinch and can't finish you
        ('	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)\n', '	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)\n	if attacker and attacker ~= target then amount *= card("groupShare", 1, target, attacker) end' + GR + '\n'),
        ('	if target.state == "downed" then\n		if lk == "Heavy" then\n', '	if target.state == "downed" then\n		if lk == "Heavy" and not card("gentle", false, target, attacker) then' + GR + '\n'),
        ('		elseif a.react then -- [ElysiumAbilities]', '		elseif card("gentle", false, target, attacker) then' + GR + ' a blow of a friend\n			stun(target, ACFG.React.Flinch, "Stunned", "flinch", dir)\n		elseif a.react then -- [ElysiumAbilities]'),
        ('			if damagePoise(target, atk.Poise * ACFG.React.ArmorPoise) then\n', '			if damagePoise(target, atk.Poise * ACFG.React.ArmorPoise * card("groupShare", 1, target, attacker)) then' + GR + '\n'),
        ('		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)\n', '		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise * card("groupShare", 1, target, attacker))' + GR + '\n'),
        ('			if not d.bumped[target] and canHit(f, target) and target.state ~= "knockdown"', '			if not d.bumped[target] and canHit(f, target) and not card("gentle", false, target, f) and target.state ~= "knockdown"'),
        ('CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * dt', 'CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * card("poiseRegen", 1, f) * dt'),
        ('		foe = function(f, g) return canHit(f, g) and ', '		foe = function(f, g) return canHit(f, g) and not card("gentle", false, g, f) and '),
        # what the cards may do here
        ('		of = function(char) return fighters[char] end,\n', '''		of = function(char) return fighters[char] end,
		-- [ElysiumDeeds] a weapon in the hand, a shield gone for a while, the numbers of the heavy blow
		hold = function(f, name) equip(f, name) end,
		shield = function(f, on)
			local off = f.char:FindFirstChild("OffHandWeapon")
			if on then giveWeapon(f.char, f.weapon) elseif off then off:Destroy() end
		end,
		heavy = function(f)
			local set, wdef = movesetOf(f), styledWeapon(f)
			local move = set and wdef and MOVESETS.move(set, "Heavy", 1)
			return move and MOVESETS.attackOf(wdef, move)
		end,
'''),
    ]),
    (SPS + 'MenuClient', [
        ('{ "Journal", "journal" }, { "Characters", "tomenu" }', '{ "Journal", "journal" }, { "Group", "group" }, { "Characters", "tomenu" }'),
        ('			elseif e[2] == "tomenu" then\n', '			elseif e[2] == "group" then' + GR + '\n				closeMenu()\n				if _G.GroupUI then task.delay(0.2, _G.GroupUI.open, true) end\n			elseif e[2] == "tomenu" then\n'),
    ]),
    (SPS + 'MenuMouse', [
        ('"LoreHUD", "LoreMenus",\n', '"LoreHUD", "LoreMenus",\n	"ElysiumGroup",' + GR + '\n'),
    ]),
    (SPS + 'CombatClient', [
        ('(t - p.holdT0) * FPS >= clip.charge.max) then\n', '(t - p.holdT0) * FPS >= clip.charge.max + (r.char:GetAttribute("ChargeMore") or 0)) then' + T + '\n'),
    ]),
    (SSS + 'GameServer', [
        ('	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end\n', '	if char:GetAttribute("CarrySlow") ~= slow then char:SetAttribute("CarrySlow", slow) end\n	char:SetAttribute("Load", math.floor(load / math.max(1, capacity) * 100) / 100)' + T + '\n'),
        _bandage('use.heal'), _bandage('per'),
    ]),
    (RS + 'ControlsData', [
        ('		{ text = "Journal: quests and standing",', '		{ text = "Your group: ask people in, leave", kb = { "Menu, then Group" }, pad = { "Menu, then Group" } },' + GR + '\n		{ text = "An invitation into a group: yes, no", kb = { K.Y, K.N }, pad = { "Menu, then Group" } },\n		{ text = "Journal: quests and standing",'),
        ('		{ text = "The ability in your support slot; while it is empty,', '		{ text = "The cards you use yourself: tap for the chosen one, hold for the next (gamepad: with LT)", kb = { K.Tab }, pad = { K.ButtonY, K.DPadRight } },' + T + '\n		{ text = "The ability in your support slot; while it is empty,'),
    ]),
    # ---- the job Sailing: XP, seven perks, six cards (SailingJob)
    (RS + 'Skills.SkillConfig', [
        ('	Order = { "Hunting", "Alchemy" },', '	Order = { "Hunting", "Alchemy", "Sailing" },'),
        ('Alchemy = "Alchemy" },', 'Alchemy = "Alchemy", Sailing = "Sailing" },'),
    ]),
    (SSS + 'CompanyService', [
        ('local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any\n', 'local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any\n' + SAIL),
        ('	stats.oil = (stats.oil or 1) * (boons.oil or 1)\n	return stats\n', '	stats.oil = (stats.oil or 1) * (boons.oil or 1)\n	return SAILING.stats(player, stats, afloat[player])' + J + '\n'),
        ('wages = Company.wages(c), prayed = 0,', 'wages = SAILING.wages(player, Company.wages(c)), prayed = 0,' + J),
        ('wages = Company.wages(c), prayed = math.max', 'wages = SAILING.wages(player, Company.wages(c)), prayed = math.max'),
        ('	local wages, bank = Company.wages(c), craft()\n', '	local wages, bank = SAILING.wages(player, Company.wages(c)), craft()' + J + '\n'),
        ('		owner = player, stats = Company.stats(c), hp', '		owner = player, stats = SAILING.stats(player, Company.stats(c)), hp'),
        ('	afloat[player], captains[ship.id], ship.book = ship.id, player, c\n	c.away = 0\n', '	afloat[player], captains[ship.id], ship.book = ship.id, player, c\n	SAILING.launched(ship, place.harbour)' + J + '\n	c.away = 0\n'),
        ('	settle(player, c, ship)\n	ShipService.remove', '	SAILING.moored(ship, place.harbour)' + J + '\n	settle(player, c, ship)\n	ShipService.remove'),
        ('			mendBeat(player, c, ship, dt)\n', '			mendBeat(player, c, ship, dt)\n			SAILING.beat(ship, place)' + J + '\n'),
        ('"You have not sailed these waters before.")\n', '"You have not sailed these waters before.")\n				SAILING.page(player)' + J + '\n'),
        ('"A new page in the log.")\n', '"A new page in the log.")\n				SAILING.page(player)' + J + '\n'),
        ('	local paid, short = pay(player, cost)\n	if not paid then\n		return false, short\n', '	if what == "hands" then cost.gold = SAILING.wages(player, cost.gold) end' + J + '\n	local paid, short = pay(player, cost)\n	if not paid then\n		return false, short\n'),
        ('what == "choose") then\n		ShipService.world():refit(ship.id, Company.stats(c),', 'what == "choose") then\n		ShipService.world():refit(ship.id, SAILING.stats(player, Company.stats(c)),'),
        ('	local ship = shipOf(player)\n	if ship then\n		ShipService.world():refit(ship.id, Company.stats(c),', '	local ship = shipOf(player)\n	if ship then\n		ShipService.world():refit(ship.id, SAILING.stats(player, Company.stats(c)),'),
        ('	watchShips()\n	watchBeasts()\n', '	watchShips()\n	watchBeasts()\n	SAILING.start()' + J + '\n'),
    ]),
    (SSS + 'MusterService', [
        ('function on.rider(player: Player, shipId: number?, before: number?)\n', 'function on.rider(player: Player, shipId: number?, before: number?)\n	require(ServerScriptService:WaitForChild("SailingJob")).boarded(player, shipId, before)' + J + '\n'),
    ]),
    (RS + 'Ships.CompanyClient', [
        ('	return Company.quote(view.c, what, args, view.place.harbour, view.place)\n', '''	local cost, why = Company.quote(view.c, what, args, view.place.harbour, view.place)
	if cost and what == "hands" then cost.gold = hire(cost.gold) end
	return cost, why
'''),
        ('local function quote(what: string, args: any): (any, string?)\n', '''-- [ElysiumJobPerks] Good Pay: the server asks the same price
local function hire(gold: number): number
	local share = game:GetService("Players").LocalPlayer:GetAttribute("GoodPay")
	return share and math.ceil(gold * share) or gold
end

local function quote(what: string, args: any): (any, string?)
'''),
        ('("Hire one  ·  %d g"):format(each)', '("Hire one  ·  %d g"):format(hire(each))'),
        ('("Hire %d  ·  %d g"):format(all, all * each)', '("Hire %d  ·  %d g"):format(all, hire(all * each))'),
    ]),
    (SSS + 'DiveService', [
        ('local Items = require(set:WaitForChild("DiveItems")) :: any\n', 'local Items = require(set:WaitForChild("DiveItems")) :: any\n' + DIVE_SAIL),
        ('local lifts: { Lift } = {}\n', 'local lifts: { Lift } = {}\nService.spent = spent' + J + ' what the wrecks still hold\nlocal raise: (Diver, string, number) -> ()\n'),
        ('	made.rules.breath = Rules.full(made.rules)\n', '	made.rules.still = SAILING.still(player)' + J + '\n	made.rules.breath = Rules.full(made.rules)\n'),
        ('gives.cold or 1, gives.press or 1\n', 'gives.cold or 1, (gives.press or 1) * (SAILING.depth(player) or 1)' + J + '\n	d.rules.still = SAILING.still(player)\n	SAILING.atSea(player, d.root.Position.X, d.root.Position.Z)\n'),
        ('			lungs = s.lungs,\n', '			lungs = s.lungs, still = s.still,\n'),
        ('	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice\n	if not hand(player, kind.items) then\n', '''	a.finds[index] = nil -- claimed before anything can yield: nobody gets it twice
	-- [ElysiumJobPerks] Lift Bag: what is heavy goes up by itself, the rest into the pack
	local sent = #lifts < LIFT.Most and d.under and SAILING.bag(player, kind, d.char:GetAttribute("CarryShare"))
	if sent then
		for _, item in kind.items do
			if rng:NextNumber() <= (item[4] or 1) then
				local count = rng:NextInteger(item[2], item[3])
				if count > 0 and Items.Finds[item[1]] and #lifts < LIFT.Most then
					raise(d, item[1], count)
				elseif count > 0 then
					hand(player, { { item[1], count, count, 1 } })
				end
			end
		end
	end
	local pearls = SAILING.pearls(player, kindId)
	if not sent and not hand(player, kind.items) then
'''),
        ('	model:Destroy()\n	spent[a.site.id', '	if pearls then hand(player, pearls) end\n	SAILING.found(player, a.site)' + J + '\n	model:Destroy()\n	spent[a.site.id'),
        ('local function liftUp(player: Player, d: Diver): (boolean, string?)\n', RAISE + 'local function liftUp(player: Player, d: Diver): (boolean, string?)\n'),
        (LIFT_OLD, '	raise(d, id, count)\n	return true, nil\nend\n'),
    ]),
    (RS + 'Diving.DiveRules', [
        ('	lungs: number?, --', '	still: number?, -- [ElysiumJobPerks] a perk makes still lungs use less\n	lungs: number?, --'),
        ('elseif env.effort >= 1 then B.Swim else B.Idle\n', 'elseif env.effort >= 1 then B.Swim else B.Idle * (s.still or 1)' + J + '\n'),
    ]),
    (RS + 'Diving.DiveClient', [
        ('		rules.hardy = a.hardy -- [ElysiumCards]\n', '		rules.hardy = a.hardy -- [ElysiumCards]\n		rules.still = a.still' + J + '\n'),
        ('	env.armour = tonumber(char:GetAttribute("GearArmor")) or 0\n', '	env.armour = player:GetAttribute("CardSwimInIron") and 0 or tonumber(char:GetAttribute("GearArmor")) or 0' + J + '\n'),
    ]),
    (RS + 'Diving.DiveLook', [
        ('	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight\n', '	sight *= game:GetService("Players").LocalPlayer:GetAttribute("SharpGlass") or 1' + J + '\n	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = fog, from, sight\n'),
    ]),
]
EITHER = []
