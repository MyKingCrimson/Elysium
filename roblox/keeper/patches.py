"""The FieldKeeper in the game: its motion, its three attacks, and the body it sits on.
Installer: python3 roblox/loot/build_install.py --set keeper. Run it only with the final model: KeeperRig must be made from
the same file (tools/keeper/rig.py). The CombatServer part also carries the SpawnDummy options hit, knockdown and yields."""
NAME = 'Keeper'
OUT = 'install_keeper.lua'
NEW = [
	('ReplicatedStorage.MotionMath', 'ModuleScript', 'roblox/src/shared/MotionMath.lua'),
	('ReplicatedStorage.EyeCluster', 'ModuleScript', 'roblox/src/shared/EyeCluster.lua'),
	('ReplicatedStorage.CreatureMeshes', 'ModuleScript', 'roblox/src/shared/CreatureMeshes.lua'),
	('ReplicatedStorage.KeeperMotion', 'ModuleScript', 'roblox/src/shared/KeeperMotion.lua'),
	('ReplicatedStorage.KeeperRig', 'ModuleScript', 'roblox/src/shared/KeeperRig.lua'),
	('ReplicatedStorage.KeeperAttacks', 'ModuleScript', 'roblox/src/shared/KeeperAttacks.lua'),
	('StarterPlayer.StarterPlayerScripts.KeeperClient', 'LocalScript', 'roblox/src/client/KeeperClient.client.lua'),
]
SERVER = [
(r'''local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
''',
r'''local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
'''),
(r'''local function stun(f, duration, tell, reaction, dir)
''',
r'''local function stun(f, duration, tell, reaction, dir)
	if f.state == "dead" then return end -- the blow that broke the guard also ended the fight
'''),
(r'''
-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
''',
r'''
-- A fighter that yields (SpawnDummy opts.yields) is out of the fight at 0 health:
-- not downed, not executed, no death; whoever spawned it plays the ending and removes it.
local function yield(f)
	cancelSwing(f, "hit")
	f.blocking, f.parryAt, f.dash, f.buffered, f.stateUntil, f.stateNext = false, nil, nil, nil, nil, nil
	f.hum.Health = 1
	f.hum:MoveTo(f.root.Position)
	setState(f, "dead")
	setTell(f, nil)
	updateSpeed(f)
	f.char:SetAttribute("Yielded", true)
end

-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
'''),
(r'''			elseif target.state ~= "downed" then
				down(target)
''',
r'''			elseif target.state ~= "downed" and target.state ~= "dead" then
				if target.yields then yield(target) else down(target) end
'''),
(r'''		LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) -- [ElysiumFight]
''',
r'''		if not target.unhurt then LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) end -- [ElysiumFight]
'''),
(r'''	local region = LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
''',
r'''	local region = target.unhurt and "Torso" or LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
'''),
(r'''		elseif move and move.knockdown then
''',
r'''		elseif move and move.knockdown and not target.noKnockdown then
'''),
(r'''		elseif HEAVY_KIND[kind] or kind == "sprint" then
''',
r'''		elseif HEAVY_KIND[kind] or kind == "sprint" or (move and move.knockdown) then
'''),
(r'''	local s = target.scale or 1
''',
r'''	local s = target.scale or 1
	local body = target.hitBody
	if body then -- a body larger than its rig (SpawnDummy opts.hit)
		local mid = pos - target.root.CFrame.LookVector * body.back
		return mid - Vector3.new(0, body.below, 0), mid + Vector3.new(0, body.above, 0), body.radius
	end
'''),
(r'''	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
''',
r'''	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
	if a.creature then -- [ElysiumKeeper] its arms, not a blade
		for _, target in ipairs(cands) do
			local q0, q1, radius = capsuleOf(target, rewind > 0.001 and posAt(target, t - rewind) or target.root.Position)
			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
			if fr then queueHit(f, target, a, fr) end
			if f.atk ~= a then return end -- parried
		end
		return
	end
'''),
(r'''
function attack(f, kind)
''',
r'''
-- [ElysiumKeeper] the FieldKeeper: its own three attacks (KeeperAttacks), then the same steps as every other
local function creatureAttack(f, kind)
	local c = TENDRILS.start(kind, f.lastCreatureMove)
	f.lastCreatureMove = c.id
	if c.aside and not f.player then -- both arms pass beside someone straight ahead: it turns a little, so that one meets them
		f.root.CFrame *= CFrame.Angles(0, if math.random() < 0.5 then c.aside else -c.aside, 0)
	end
	f.atk = { creature = c.id, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = WEAPONS[f.weapon],
		t0 = now(), rate = 1, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0 }
	f.lastAttackAt = f.atk.t0
	setState(f, "windup")
	setTell(f, legacyKind(c.kind), c.atk.Windup)
	updateSpeed(f)
	send("Swing", f.char, f.weapon, legacyKind(c.kind), 1, c.atk.Windup, c.atk.Recovery, { creature = c.id, rate = 1 })
	return true
end

function attack(f, kind)
'''),
(r'''	local wdef = styledWeapon(f)
''',
r'''	local wdef = styledWeapon(f)
	if wdef and wdef.Creature then return creatureAttack(f, kind) end -- [ElysiumKeeper]
'''),
(r'''	if not WEAPONS[name] or f.state ~= "idle" or f.blocking or name == f.weapon then return end
''',
r'''	if not WEAPONS[name] or WEAPONS[name].Creature or f.state ~= "idle" or f.blocking or name == f.weapon then return end
'''),
(r'''	if not f or not WEAPONS[name] then return false end
''',
r'''	if not f or not WEAPONS[name] or WEAPONS[name].Creature then return false end
'''),
(r'''	f.build = opts.build
''',
r'''	f.build = opts.build
	f.noKnockdown = opts.knockdown == false
	f.yields = opts.yields == true
	if opts.hit then
		f.unhurt = true -- blows land on the creature: the body it sits on takes no wounds
		f.hitBody = { radius = opts.hit.radius or 1.35, below = opts.hit.below or 2.7, above = opts.hit.above or 2.2, back = opts.hit.back or 0 }
	end
'''),
(r'''						local roll = math.random()
''',
r'''						local roll = math.random()
						local beast = WEAPONS[f.weapon].Creature -- [ElysiumKeeper] no guard, one attack at a time
						if beast then roll *= 0.7 end
'''),
(r'''							local hits = math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
''',
r'''							local hits = beast and 1 or math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
'''),
(r'''--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false }) -> model
''',
r'''--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false,
--     knockdown = false,  -- blows that would floor it only stagger it
--     yields = true,      -- at 0 health it leaves the fight unharmed (attribute Yielded) instead of being downed
--     hit = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },  -- its body for blades, studs from the HumanoidRootPart
--   }) -> model
'''),
]
WEAPONS = [
(r'''		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },
''',
r'''		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },

	-- [ElysiumKeeper] The long arms of the FieldKeeper. Creature: nobody can hold it, it is no item and in no list. No moveset:
	-- its motion is KeeperMotion, its hits KeeperAttacks. Numbers are a first proposal, not tuned in a fight.
	KeeperTendrils = { Name = "Long arms", Class = "creature", Carry = "none", NoModel = true, Creature = true, Id = "KeeperTendrils",
		Reach = 3.3, Butt = 0, EdgeMode = "blunt", Edge = Z, WalkSpeed = 8, ParryBonus = 0, Chain = 1, Tag = {},
		Damage = 11, Poise = 16, HeavyDamage = 20, HeavyPoise = 45, Stun = 0.65,
		Attacks = {
			Lash = { kind = "light", damage = 11, poise = 16, stun = 0.65 }, -- straight out
			Sweep = { kind = "light", damage = 9, poise = 20, stun = 0.65 }, -- round at hip height
			Embrace = { kind = "heavy", damage = 20, poise = 45, stun = 0.75, knockback = 30, armor = true }, -- both arms; light blows do not stop it
		} },
'''),
]
LAYERS = [
(r'''--             Kept apart from add and drop, which ConditionClient rebuilds every frame
''',
r'''--             Kept apart from add and drop, which ConditionClient rebuilds every frame
--   puppet    [ElysiumKeeper] the whole body held by something else (KeeperClient): s.puppet = { angles = {[key] = {x, y, z}},
--             drop, legs = 0..1 (how much of the legs it holds; the rest walks) }. Wins over every other layer
'''),
(r'''
-- Called by CombatClient for each joint after it has built  movement * combat.
''',
r'''
-- [ElysiumKeeper] A joint of a body that is held (see puppet above).
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
function L.hold(puppet, key, joint, cf)
	local held = ANIM.toJoint(joint, puppet.angles[key] or { 0, 0, 0 })
	if LEGS[key] then return cf:Lerp(held, puppet.legs) end
	if key == "R" then return ANIM.offset(joint, Vector3.new(0, -puppet.drop, 0)) * held end
	return held
end

-- Called by CombatClient for each joint after it has built  movement * combat.
'''),
(r'''	if not s then return cf end
''',
r'''	if not s then return cf end
	local puppet = s.puppet
	if puppet then -- [ElysiumKeeper]
		puppet.seen = os.clock()
		return L.hold(puppet, key, joint, cf)
	end
'''),
]
PATCHES = [('ServerScriptService.CombatServer', SERVER), ('ReplicatedStorage.WeaponData', WEAPONS), ('ReplicatedStorage.CharacterLayers', LAYERS)]
