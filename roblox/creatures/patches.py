"""The creatures of CreatureData in the game: how they think, fight and move. (Their bodies come with install_creatures.lua.)
Installer: python3 roblox/loot/build_install.py --set creatures. Run it after install_keeper.lua: it builds on its creatureAttack."""
NAME = 'CreatureLife'
OUT = 'install_creature_life.lua'
SHARED = ['MotionMath', 'StrikeFlow', 'EyeCluster', 'ClingerMotion', 'ClingerRig', 'CreatureData', 'CreatureMeshes', 'CreaturePoses']
NEW = [('ReplicatedStorage.' + n, 'ModuleScript', 'roblox/src/shared/%s.lua' % n) for n in SHARED] + [
	('ServerScriptService.CreatureStrikes', 'ModuleScript', 'roblox/src/server/CreatureStrikes.lua'),
	('ServerScriptService.CreatureMinds', 'ModuleScript', 'roblox/src/server/CreatureMinds.lua'),
	('ServerScriptService.CreatureService', 'ModuleScript', 'roblox/src/server/CreatureService.lua'),
	('ServerScriptService.CreatureServer', 'Script', 'roblox/src/server/CreatureServer.server.lua'),
	('StarterPlayer.StarterPlayerScripts.CreatureClient', 'LocalScript', 'roblox/src/client/CreatureClient.client.lua'),
	('StarterPlayer.StarterPlayerScripts.KeeperClient', 'LocalScript', 'roblox/src/client/KeeperClient.client.lua'), # it shares CreatureMeshes
]
SERVER = [
(r'''local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
''',
r'''local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
local STRIKES = require(ServerScriptService:WaitForChild("CreatureStrikes")) -- [ElysiumCreatures]
-- what became of a creature's blow: Fire(creature, target, attack, "hit" | "blocked" | "parried" | "dodged") (CreatureService listens)
local struck = ServerStorage:FindFirstChild("CreatureStruck") or Instance.new("BindableEvent")
struck.Name = "CreatureStruck"
struck.Parent = ServerStorage
'''),
(r'''	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
''',
r'''	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
	char:GetAttributeChangedSignal("HeldMul"):Connect(function() updateSpeed(f) end) -- [ElysiumCreatures]
'''),
(r'''		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
''',
r'''		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
		speed *= f.char:GetAttribute("HeldMul") or 1 -- [ElysiumCreatures] something sits on its back
'''),
(r'''		send("Dodged", target.char, attacker.char)
''',
r'''		send("Dodged", target.char, attacker.char)
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end
'''),
(r'''			end
			return
''',
r'''			end
			if a.creature then struck:Fire(attacker.char, target.char, a.creature, "parried") end
			return
'''),
(r'''		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block)
''',
r'''		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block)
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "blocked") end
'''),
(r'''		{ kind = kind, reaction = reaction, stop = stop, charge = a.charge or 0 })
''',
r'''		{ kind = kind, reaction = reaction, stop = stop, charge = a.charge or 0 })
	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end
'''),
(r'''			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
''',
r'''			local fr = a.strikes.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
'''),
(r'''-- [ElysiumKeeper] the FieldKeeper: its own three attacks (KeeperAttacks), then the same steps as every other
''',
r'''-- [ElysiumKeeper] [ElysiumCreatures] a creature's own attacks (KeeperAttacks, CreatureStrikes), then the same steps as every other
'''),
(r'''	local c = TENDRILS.start(kind, f.lastCreatureMove)
''',
r'''	local strikes = f.strikes or TENDRILS
	local c = strikes.start(kind, f.lastCreatureMove)
	if not c then return false end
'''),
(r'''	f.atk = { creature = c.id, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = WEAPONS[f.weapon],
''',
r'''	f.atk = { creature = c.id, strikes = strikes, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = f.customWeapon or WEAPONS[f.weapon],
'''),
(r'''	end
	if f.customWeapon then return simpleAttack(f, kind) end
''',
r'''	end
	if f.strikes then return creatureAttack(f, kind) end -- [ElysiumCreatures]
	if f.customWeapon then return simpleAttack(f, kind) end
'''),
(r'''--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n }) -> true
''',
r'''--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n, strikes = kind, hit = body }) -> true
--     (strikes: a kind of CreatureData; "attack" then takes the name of one of its attacks. hit: as for SpawnDummy)
'''),
(r'''				f.scale = okS and s or 1
''',
r'''				f.scale = okS and s or 1
			end
			if opts.strikes then -- [ElysiumCreatures] a creature of CreatureData: its attacks by name
				f.strikes = STRIKES.of(opts.strikes)
				f.hitBody, f.unhurt, f.noKnockdown = opts.hit, true, true
'''),
]
CLIENT = [
(r'''	if not (char and char.Parent and info) then return end
''',
r'''	if not (char and char.Parent and info) or info.creature then return end -- [ElysiumCreatures] creatures move by KeeperClient and CreatureClient
'''),
]
ADMIN = [
(r'''
-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
''',
r'''
-- [ElysiumCreatures] every creature of CreatureData, hostile or calm
local function creatureEntities()
	local list = {}
	local data = ReplicatedStorage:FindFirstChild("CreatureData")
	if not (data and ServerStorage:FindFirstChild("SpawnCreature")) then return list end
	local DATA = require(data)
	for _, kind in ipairs(DATA.Order) do
		local def = DATA.Kinds[kind]
		table.insert(list, { id = "creature:" .. kind, name = def.name, desc = "Hostile. " .. def.desc })
		table.insert(list, { id = "creature:" .. kind .. ":calm", name = def.name .. " (calm)", desc = "The same, but it hunts nobody." })
	end
	return list
end
-- [ElysiumCreatures] end
-- [ElysiumLore] lore NPCs, quest objects and townsfolk join the NPC list; the Lore tab reads loreCatalog
'''),
(r'''	local list = table.clone(ENTITIES)
''',
r'''	local list = table.clone(ENTITIES)
	for _, e in ipairs(creatureEntities()) do table.insert(list, e) end -- [ElysiumCreatures]
'''),
(r'''
handlers.SpawnEntity = function(player, opts)
''',
r'''
-- [ElysiumCreatures] id: "creature:Clinger" or "creature:Clinger:calm"
local function spawnCreatures(player, id, n)
	local hook = ServerStorage:FindFirstChild("SpawnCreature")
	if not hook then return { ok = false, msg = "The creatures are not installed." } end
	local parts = string.split(id, ":")
	local made = 0
	for i = 1, n do
		local pos = spotFor(player, i, n, 12)
		if not pos then return { ok = false, msg = "You have no character." } end
		local ok, model = pcall(function() return hook:Invoke(parts[2], pos + Vector3.new(0, 3, 0), { calm = parts[3] == "calm" }) end)
		if ok and model then
			mark(model, player)
			made += 1
		elseif not ok then
			warn("Admin spawn:", model)
		end
	end
	if made == 0 then return { ok = false, msg = "Nothing spawned: there are too many already, or its body is not in the game (see the output)." } end
	return { ok = true, msg = ("Spawned %d %s."):format(made, made == 1 and "creature" or "creatures") }
end
-- [ElysiumCreatures] end

handlers.SpawnEntity = function(player, opts)
'''),
(r'''	local n = count(opts.count)
	if kind == "horse" then
''',
r'''	local n = count(opts.count)
	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
	if kind == "horse" then
'''),
]
PATCHES = [('ServerScriptService.CombatServer', SERVER), ('StarterPlayer.StarterPlayerScripts.CombatClient', CLIENT), ('ServerScriptService.AdminServer', ADMIN)]
