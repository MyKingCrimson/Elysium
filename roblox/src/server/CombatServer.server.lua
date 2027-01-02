-- Elysium: Ringbearers — combat (server)
-- Put this Script in ServerScriptService.
-- Server-authoritative: clients only send intents; every hit, block, parry,
-- dash, stagger and point of damage is decided here.
--
-- Animation overhaul: attacks are keyframed clips (ReplicatedStorage.Clips,
-- baked from the weapon's moveset in ReplicatedStorage.Movesets). The server
-- runs the same clip as the clients, frame by frame at 60 fps:
--   startup (anticipation)  ->  HitStart .. HitEnd (active)  ->  recovery
-- During the active frames it works out where the blade is from the clip
-- (ReplicatedStorage.Kinematics) and sweeps that segment against the other
-- fighters. No part ever has to touch anything. Targets are rewound by the
-- attacker's ping (lag compensation) and a defender's block, parry or dash is
-- back-dated by the defender's ping, so both sides get what they saw.
-- All timings live in ReplicatedStorage.AnimConfig and the moveset files.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local ACFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips"))
local MOVESETS = require(ReplicatedStorage:WaitForChild("Movesets"))
local MODELS = require(ReplicatedStorage:WaitForChild("WeaponModels"))
MODELS.ensure() -- part-built stand-ins for weapons without a mesh
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData")) -- how wide a blow is, how soon the next light one may land
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
local STRIKES = require(ServerScriptService:WaitForChild("CreatureStrikes")) -- [ElysiumCreatures]
-- what became of a creature's blow: Fire(creature, target, attack, "hit" | "blocked" | "parried" | "dodged") (CreatureService listens)
local struck = ServerStorage:FindFirstChild("CreatureStruck") or Instance.new("BindableEvent")
struck.Name = "CreatureStruck"
struck.Parent = ServerStorage
-- [ElysiumFight] limb damage and fist styles
local LIMBS = require(ServerScriptService:WaitForChild("LimbService"))
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
require(ServerScriptService:WaitForChild("StyleService"))
-- [ElysiumSkills] Strength / Dexterity / Magic scaling, shields and the combat XP ledger
local SKILLS
do
	local mod = ServerScriptService:FindFirstChild("SkillService")
	local ok, res = pcall(function() return mod and require(mod) end)
	if ok and res then
		SKILLS = res
	else
		-- a place without the skills system: plain numbers
		SKILLS = {
			outgoing = function(_, _, amount) return amount end,
			absorb = function(_, amount) return amount end,
			damaged = function() end,
			poiseMul = function() return 1 end,
			scaleAttack = function(_, atk) return atk end,
		}
	end
end
local function skillsCall(fn, fallback, ...)
	local ok, res = pcall(fn, ...)
	if not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end
	return res
end

local FPS = ACFG.FPS
local CFG = {
	MaxPoise = 100, PoiseRegen = 30, PoiseRegenDelay = 1.5,
	MaxResolve = 100, ResolveRegen = 22,
	WalkSpeed = 16, SprintBonus = 9,
	DefaultWeapon = "Sword",
	DummyEngageTime = 20, -- a training dummy fights back this long after you last swing at it
	DummyLeash = 40, -- and gives up once you are this far away
	DownedTime = 20, ReviveHealthRatio = 0.3,
	RingCracks = 5,
}

-- Tell colours from the design system: force is pale, a heavy is a warning.
local COLORS = {
	Light = ACFG.Hue.ink,
	Heavy = ACFG.Hue.alarm,
	Block = ACFG.Hue.inkSoft,
	Parry = ACFG.Hue.ink,
	Stunned = ACFG.Hue.wineSoft,
	Downed = ACFG.Hue.bg,
	Dodge = ACFG.Hue.inkFaint,
}

local remote = ReplicatedStorage:FindFirstChild("CombatRemote")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "CombatRemote"
	remote.Parent = ReplicatedStorage
end

-- [character Model] = state table
local fighters = {}
local pending = {} -- hits waiting out the defender's grace: { att, target, a, th, due }
local npcPushes = {} -- [fighter] = { dir, dist, frames, t0, last } keyframed slides for NPCs

local function now() return os.clock() end

-- Keyframed body motion of an NPC (lunges, slides, dashes): the root is moved
-- by exactly the studs the clip asks for this frame. No velocity, no impulse.
-- A ray stops it short of walls and of other bodies.
local nudgeParams = RaycastParams.new()
nudgeParams.FilterType = Enum.RaycastFilterType.Exclude
local function nudge(f, dir, dist)
	if dist <= 1e-4 or not f.root.Parent then return end
	nudgeParams.FilterDescendantsInstances = { f.char }
	local hit = workspace:Raycast(f.root.Position, dir * (dist + 1.3), nudgeParams)
	if hit then dist = math.min(dist, math.max(0, hit.Distance - 1.3)) end
	if dist > 0 then f.root.CFrame += dir * dist end
end

---------------------------------------------------------------------------
-- Network helpers. AnimConfig.Net.SimPing (seconds, round trip) delays
-- everything in both directions for latency tests (CombatTests sets it).
---------------------------------------------------------------------------
local function send(...)
	local d = ACFG.Net.SimPing / 2
	if d > 0 then
		local args = table.pack(...)
		task.delay(d, function() remote:FireAllClients(table.unpack(args, 1, args.n)) end)
	else
		remote:FireAllClients(...)
	end
end
local function sendTo(player, ...)
	local d = ACFG.Net.SimPing / 2
	if d > 0 then
		local args = table.pack(...)
		task.delay(d, function() remote:FireClient(player, table.unpack(args, 1, args.n)) end)
	else
		remote:FireClient(player, ...)
	end
end
-- round trip of a fighter in seconds (0 for NPCs; f.simPing lets tests give a bot a ping)
local function pingOf(f)
	if f.simPing then return f.simPing end
	if not f.player then return 0 end
	local ok, p = pcall(function() return f.player:GetNetworkPing() end)
	return ((ok and p) or 0) + ACFG.Net.SimPing
end
-- a defender's input is treated as pressed when they saw what they reacted to
local function backdate(f)
	return math.min(pingOf(f), ACFG.Net.DefenderGrace)
end

---------------------------------------------------------------------------
-- Tells (the old coloured outlines; AnimConfig.Outlines = false turns them off)
---------------------------------------------------------------------------
local function setTell(f, kind, duration)
	local hl = f.highlight
	if not hl then return end
	if kind and ACFG.Outlines then
		hl.FillColor = COLORS[kind]
		hl.OutlineColor = COLORS[kind]
		hl.Enabled = true
		f.tellToken += 1
		local token = f.tellToken
		if duration then
			task.delay(duration, function()
				if f.tellToken == token then hl.Enabled = false end
			end)
		end
	else
		f.tellToken += 1
		hl.Enabled = false
	end
end
local function flash(f, kind) setTell(f, kind, 0.15) end

---------------------------------------------------------------------------
-- Weapons in the hand
---------------------------------------------------------------------------
local SHIELD_C0 = CFrame.new(-0.15, -0.3, 0.3) * CFrame.Angles(math.rad(-134), 0, 0) * CFrame.new(0, 0, -0.5) -- strapped in front of the left forearm, face forward in the shield guard
local SHEATH_C0 = CFrame.new(-0.8, 0.15, -0.72) * CFrame.Angles(math.rad(121), 0, math.rad(17)) -- through the belt at the left, mouth forward where the right hand can draw

local function attach(char, model, name, part0, c0)
	model.Name = name
	local grip = model.PrimaryPart or model:FindFirstChild("Grip")
	if not (grip and part0) then model:Destroy() return end
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
			p.Anchored = false
		end
	end
	model:PivotTo(part0.CFrame * c0)
	local weld = Instance.new("Weld")
	weld.Name = "GripWeld"
	weld.Part0 = part0
	weld.Part1 = grip
	weld.C0 = c0
	weld.Parent = grip
	model.Parent = char
end

local function giveWeapon(char, name)
	for _, n in ipairs({ "EquippedWeapon", "OffHandWeapon" }) do
		local old = char:FindFirstChild(n)
		if old then old:Destroy() end
	end
	local def = WEAPONS[name]
	local folder = ReplicatedStorage:FindFirstChild("Weapons")
	if def and def.NoModel then
		char:SetAttribute("Weapon", name) -- bare hands: nothing to hold
		return
	end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local template = folder and folder:FindFirstChild((def and def.Model) or name)
	if not (hand and template) then return end
	local model = template:Clone()
	model:SetAttribute("WeaponName", name)
	local c0 = KIN.shown(def, hand.Size.Z) * (def and def.GripCF or CFrame.identity) * CFrame.Angles(0, math.rad(def and def.GripRoll or 0), 0)
	attach(char, model, "EquippedWeapon", hand, c0)
	local off = def and def.OffHand
	local offTemplate = off and folder:FindFirstChild(off.Model)
	if offTemplate then
		local m = offTemplate:Clone()
		m:SetAttribute("OffHand", off.Kind)
		if off.Kind == "shield" then
			attach(char, m, "OffHandWeapon", char:FindFirstChild("LeftLowerArm"), SHIELD_C0)
		elseif off.Kind == "sheath" then
			attach(char, m, "OffHandWeapon", char:FindFirstChild("LowerTorso"), SHEATH_C0)
		else
			attach(char, m, "OffHandWeapon", char:FindFirstChild("LeftHand"), c0)
		end
	end
	char:SetAttribute("Weapon", name)
end

---------------------------------------------------------------------------
-- Fighters
---------------------------------------------------------------------------
local updateSpeed, crackRing, toIdle, attack, blockStart, blockEnd, dodge -- defined below

-- the attribute other scripts read keeps its old values; CombatPhase has the detail
local LEGACY_STATE = { idle = "idle", windup = "windup", active = "windup", recovery = "recovery", parry = "recovery",
	dash = "idle", stunned = "stunned", knockdown = "stunned", getup = "stunned", downed = "downed", dead = "dead" }

local function setState(f, state)
	f.state = state
	if state ~= "idle" then f.lightDue = nil end -- a light blow that was waiting for its time is off
	local legacy = LEGACY_STATE[state] or state
	if f.char:GetAttribute("CombatState") ~= legacy then f.char:SetAttribute("CombatState", legacy) end
	f.char:SetAttribute("CombatPhase", state)
	if state ~= "idle" and state ~= "dash" and f.sprinting then
		f.sprinting = false
		f.char:SetAttribute("Sprinting", false)
	end
end

-- Build: the highest of Strength / Dexterity / Magic picks the dash and the movement flavour.
local BUILD_OF = { Strength = "STR", Dexterity = "DEX", Magic = "MAG" }
local function buildOf(f)
	local forced = f.char:GetAttribute("BuildOverride") or (f.player and f.player:GetAttribute("BuildOverride"))
	if forced == "STR" or forced == "DEX" or forced == "MAG" then return forced end
	local best, bestV, tie = ACFG.Dash.DefaultBuild, -1, false
	if ACFG.Dash.WeaponTagOverridesBuild then
		local tag = (WEAPONS[f.weapon] or {}).Tag or {}
		for _, k in ipairs({ "STR", "DEX", "MAG" }) do
			if (tag[k] or 0) > bestV then best, bestV = k, tag[k] end
		end
		return best
	end
	if not f.player then return f.build or best end
	for _, skill in ipairs({ "Dexterity", "Strength", "Magic" }) do
		local v = f.player:GetAttribute(skill .. "Level") or 1
		if v > bestV then best, bestV, tie = BUILD_OF[skill], v, false elseif v == bestV then tie = true end
	end
	if tie and bestV <= 1 then return ACFG.Dash.DefaultBuild end
	return best
end
local function publishBuild(f)
	local b = buildOf(f)
	if f.char:GetAttribute("Build") ~= b then f.char:SetAttribute("Build", b) end
	return b
end

-- WeaponLevel: how well the fighter knows the weapon in hand. Clients pick the look of its attacks from it
-- (AnimConfig.Mastery); damage, frames and hits never read it. The skills system says the level when it has
-- SKILLS.weaponLevel(player, weapon); WeaponLevelOverride (admin menu, tests) wins. None: a beginner.
local function publishWeaponLevel(f)
	local forced = f.char:GetAttribute("WeaponLevelOverride") or (f.player and f.player:GetAttribute("WeaponLevelOverride"))
	local level = forced or (f.player and SKILLS.weaponLevel and skillsCall(SKILLS.weaponLevel, 1, f.player, f.weapon)) or 1
	if f.char:GetAttribute("WeaponLevel") ~= level then f.char:SetAttribute("WeaponLevel", level) end
end

local function register(char, player)
	local hum = char:WaitForChild("Humanoid")
	local root = char:WaitForChild("HumanoidRootPart")
	hum.BreakJointsOnDeath = false
	hum.WalkSpeed = CFG.WalkSpeed

	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.55
	hl.Enabled = false
	hl.Parent = char

	local f = {
		char = char, hum = hum, root = root, player = player, highlight = hl,
		poise = CFG.MaxPoise, resolve = CFG.MaxResolve,
		state = "idle", -- idle | windup | active | recovery | parry | dash | stunned | knockdown | getup | downed | dead
		tellToken = 0,
		blocking = false, blockHeld = false, blockFrom = 0, parryAt = nil, parryReadyAt = 0,
		iStart = 0, iEnd = 0, armorFrom = 0, armorUntil = 0, immuneUntil = 0,
		dodgeReadyAt = 0, sprinting = false,
		chain = 0, chainExpires = 0, skillReadyAt = 0,
		poiseRegenAt = 0, guardBrokenUntil = 0,
		hist = {}, stuns = {}, scale = 1,
	}
	pcall(function() f.scale = char:GetScale() end)
	fighters[char] = f
	LIMBS.track(char) -- [ElysiumFight]
	-- any death that is not an execution (a fall, drowning, a trap, a reset)
	-- still cracks the ring; executions crack it in execute()
	hum.Died:Connect(function()
		if f.state ~= "dead" then
			f.atk = nil
			f.stateUntil = nil
			setState(f, "dead")
			crackRing(f)
		end
	end)
	char:SetAttribute("MaxPoise", CFG.MaxPoise)
	char:SetAttribute("MaxResolve", CFG.MaxResolve)
	char:SetAttribute("Poise", f.poise)
	char:SetAttribute("Resolve", f.resolve)
	char:SetAttribute("CombatState", "idle")
	char:SetAttribute("CombatPhase", "idle")
	f.weapon = CFG.DefaultWeapon
	giveWeapon(char, f.weapon)
	publishBuild(f)
	publishWeaponLevel(f)
	local onPlayer = {} -- connections on the player outlive the character: dropped with it below
	if player then
		for _, skill in ipairs({ "Strength", "Dexterity", "Magic" }) do
			table.insert(onPlayer, player:GetAttributeChangedSignal(skill .. "Level"):Connect(function()
				if fighters[char] == f then publishBuild(f) end
			end))
		end
		table.insert(onPlayer, player:GetAttributeChangedSignal("BuildOverride"):Connect(function()
			if fighters[char] == f then publishBuild(f) end
		end))
		table.insert(onPlayer, player:GetAttributeChangedSignal("WeaponLevelOverride"):Connect(function()
			if fighters[char] == f then publishWeaponLevel(f) end
		end))
		-- the weapon in hand or its class (light, medium, heavy) learned something
		table.insert(onPlayer, player.AttributeChanged:Connect(function(name)
			if fighters[char] == f and (name == "WeaponXP_" .. f.weapon or name == "LightLevel" or name == "MediumLevel" or name == "HeavyLevel") then
				publishWeaponLevel(f)
			end
		end))
	end
	char:GetAttributeChangedSignal("BuildOverride"):Connect(function() publishBuild(f) end)
	char:GetAttributeChangedSignal("WeaponLevelOverride"):Connect(function() publishWeaponLevel(f) end)

	char:GetAttributeChangedSignal("CarrySlow"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("MoveMul"):Connect(function() updateSpeed(f) end) -- [ElysiumFight]
	char:GetAttributeChangedSignal("SprintMul"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed
	char:GetAttributeChangedSignal("HeldMul"):Connect(function() updateSpeed(f) end) -- [ElysiumCreatures]
	char:GetAttributeChangedSignal("CastMoveMul"):Connect(function() updateSpeed(f) end) -- [ElysiumMagic] slowed while casting
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then
			fighters[char] = nil
			npcPushes[f] = nil
			for _, c in ipairs(onPlayer) do c:Disconnect() end
			table.clear(onPlayer)
		end
	end)
	return f
end

-- the held weapon as fought by this fighter (bare hands: in the chosen fist style)
local function styledWeapon(f)
	if f.customWeapon then return f.customWeapon end -- [ElysiumSkills] creatures
	return STYLES.resolve(f.weapon, f.char:GetAttribute("FightStyle")) or WEAPONS[f.weapon]
end
local function movesetOf(f)
	if f.customWeapon then return nil end
	return MOVESETS.forWeapon(WEAPONS[f.weapon], f.char:GetAttribute("FightStyle"))
end

local function attacking(f)
	return f.state == "windup" or f.state == "active" or f.state == "recovery"
end

local function cancelSwing(f, why)
	if f.atk then
		f.atk = nil
		send("SwingCancel", f.char, why)
	end
end

function updateSpeed(f)
	local s = f.state
	if s == "parry" then
		f.hum.WalkSpeed = ACFG.Parry.WhiffWalk
	elseif s == "stunned" or s == "downed" or s == "knockdown" or s == "getup" or s == "dead" or s == "dash" then
		f.hum.WalkSpeed = 0
	elseif f.blocking then
		f.hum.WalkSpeed = ACFG.Block.WalkSpeed
	else
		local w = WEAPONS[f.weapon]
		local speed = math.max(4, (f.walkSpeed or (w and w.WalkSpeed) or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1) * (f.char:GetAttribute("SkillRunMul") or 1) -- [ElysiumFight] hurt legs, [ElysiumSkills] Dexterity
			+ ((f.sprinting and s == "idle" and not f.char:GetAttribute("NoSprint")) and CFG.SprintBonus or 0)
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
		if f.sprinting and s == "idle" then speed *= f.char:GetAttribute("SprintMul") or 1 end -- a wounded leg
		if f.atk and not f.atk.freed then speed *= ACFG.Input.AttackMove end
		speed *= f.char:GetAttribute("HeldMul") or 1 -- [ElysiumCreatures] something sits on its back
		speed *= f.char:GetAttribute("CastMoveMul") or 1 -- [ElysiumMagic] set by MagicService while a spell is being cast
		f.hum.WalkSpeed = speed
	end
end

-- runs fn(f) once `seconds` have passed, unless the state changes first
local function after(f, seconds, fn)
	f.stateUntil = now() + seconds
	f.stateNext = fn
end

-- Keyframed slide (block push, stagger, knockback): the owner moves the body
-- along `dir` by `dist` studs over `frames`, easing out. No impulse is applied.
local function push(target, dir, dist, frames)
	if dist <= 0 then return end
	dist *= SKILLS.poiseMul(target.char) -- [ElysiumSkills] Strength holds its ground
	if target.player then
		sendTo(target.player, "Slide", dir * dist, frames)
	else
		npcPushes[target] = { dir = dir, dist = dist, frames = frames, t0 = now(), last = 0 }
	end
end

function toIdle(f)
	f.stateUntil, f.stateNext = nil, nil
	if f.state == "dead" or f.state == "downed" then return end
	if f.state == "stunned" then f.freedAt = now() end
	setState(f, "idle")
	setTell(f, nil)
	updateSpeed(f)
	local b = f.buffered
	f.buffered = nil
	if b and (b.sure or now() - b.at <= ACFG.Input.BufferFrames / FPS) then
		if b.action == "Block" then
			if f.blockHeld then blockStart(f) end
		elseif b.action == "Dodge" then
			dodge(f, b.fwd, b.side)
		else
			attack(f, b.action)
		end
	elseif f.blockHeld and f.player then
		blockStart(f, true) -- still holding the key: the guard comes back up (no fresh parry)
	end
end

-- Any stun: flinch, stagger, parried, guard broken. reaction names the clip clients play.
local function stun(f, duration, tell, reaction, dir)
	if f.state == "dead" then return end -- the blow that broke the guard also ended the fight
	local t = now()
	cancelSwing(f, "hit")
	f.chain = 0
	f.buffered = nil
	f.blocking = false
	f.parryAt = nil
	f.dash = nil
	setState(f, "stunned")
	setTell(f, tell or "Stunned", duration)
	updateSpeed(f)
	after(f, duration, toIdle)
	send("React", f.char, reaction or "flinch", duration, dir)
	-- stun-lock guard: too many stuns in a row buy a moment of super armour
	local G = ACFG.React.ComboGuard
	table.insert(f.stuns, t)
	while f.stuns[1] and t - f.stuns[1] > G.window do table.remove(f.stuns, 1) end
	if #f.stuns >= G.hits then
		f.stuns = {}
		f.immuneUntil = math.max(f.immuneUntil, t + duration + G.immunity)
	end
end

local function getUp(f)
	local R = ACFG.React
	local t = now()
	setState(f, "getup")
	f.iStart, f.iEnd = t, t + R.GetUpIFrames / FPS
	f.immuneUntil = t + R.Knockdown.getUp + R.StaggerImmunity
	f.stuns = {}
	send("React", f.char, "getup", R.Knockdown.getUp)
	after(f, R.Knockdown.getUp, toIdle)
end

local function knockdown(f, dir, dist)
	local K = ACFG.React.Knockdown
	cancelSwing(f, "hit")
	f.chain, f.buffered, f.blocking, f.parryAt, f.dash = 0, nil, false, nil, nil
	setState(f, "knockdown")
	setTell(f, "Stunned", K.fall + K.lie)
	updateSpeed(f)
	send("React", f.char, "knockdown", K.fall + K.lie, dir)
	if dist and dist > 0 then push(f, dir, dist, ACFG.frames(K.fall)) end
	after(f, K.fall + K.lie, getUp)
end

local function down(f)
	cancelSwing(f, "hit")
	f.blocking, f.parryAt, f.dash, f.buffered = false, nil, nil, nil
	f.hum.Health = 1
	setState(f, "downed")
	setTell(f, "Downed")
	updateSpeed(f)
	send("React", f.char, "downed", CFG.DownedTime)
	after(f, CFG.DownedTime, function()
		if f.state == "downed" and f.char.Parent then
			f.hum.Health = f.hum.MaxHealth * CFG.ReviveHealthRatio
			f.poise = CFG.MaxPoise
			f.state = "knockdown"
			getUp(f)
		end
	end)
end

function crackRing(f)
	if not f.player then return end
	local cracks = (f.player:GetAttribute("RingCracks") or 0) + 1
	f.player:SetAttribute("RingCracks", cracks)
	if cracks >= CFG.RingCracks then
		f.player:SetAttribute("RingCracks", 0)
		f.player:SetAttribute("RingShattered", (f.player:GetAttribute("RingShattered") or 0) + 1)
	end
end

local function execute(f)
	f.atk, f.stateUntil, f.stateNext = nil, nil, nil
	setState(f, "dead")
	crackRing(f)
	send("React", f.char, "death", ACFG.React.Death)
	f.hum.Health = 0
end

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
-- Creatures die at 0 instead of being downed.
local function applyDamage(target, amount, attacker, atk)
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
	amount = skillsCall(SKILLS.absorb, amount, target, amount, attacker)
	local before = target.hum.Health
	if amount > 0 then
		if before - amount <= 0 then
			if target.creature then
				target.hum.Health = 0
			elseif target.state ~= "downed" and target.state ~= "dead" then
				if target.yields then yield(target) else down(target) end
				local defeat = attacker and ServerStorage:FindFirstChild("CombatDefeat") -- [ElysiumLore] feuds
				if defeat then defeat:Fire(target.char, attacker.char) end
			end
		else
			target.hum:TakeDamage(amount)
		end
	end
	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)
end

local function damagePoise(f, amount)
	f.poise = math.max(0, f.poise - amount * SKILLS.poiseMul(f.char)) -- [ElysiumSkills] Strength poise
	f.poiseRegenAt = now() + CFG.PoiseRegenDelay
	return f.poise <= 0
end

-- [ElysiumFight] no player-vs-player hits inside parts tagged NoPvP (the Gilded Path);
-- dummies and mobs can still be hit there
local function inNoPvP(pos)
	for _, part in ipairs(CollectionService:GetTagged("NoPvP")) do
		if part:IsA("BasePart") then
			local p = part.CFrame:PointToObjectSpace(pos)
			local h = part.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then return true end
		end
	end
	return false
end

local function canHit(attacker, f)
	return f ~= attacker and f.char.Parent and f.state ~= "dead"
		and not (f.player and attacker.player and (inNoPvP(f.root.Position) or inNoPvP(attacker.root.Position)))
end

-- range and cone, for creatures (their attacks are not clips)
local function findTargets(attacker, range, cone)
	local results = {}
	local origin = attacker.root.Position
	local look = attacker.root.CFrame.LookVector
	for _, f in pairs(fighters) do
		if canHit(attacker, f) then
			local offset = f.root.Position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= range and (flat.Magnitude < 1 or flat.Unit:Dot(look) > cone) then
				table.insert(results, f)
			end
		end
	end
	return results
end

---------------------------------------------------------------------------
-- Lag compensation: where a fighter was a moment ago
---------------------------------------------------------------------------
local function record(f, t)
	local h = f.hist
	h[#h + 1] = { t, f.root.Position }
	local keep = ACFG.Net.History
	while h[2] and t - h[1][1] > keep do table.remove(h, 1) end
end
local function posAt(f, t)
	local h = f.hist
	for i = #h, 1, -1 do
		if h[i][1] <= t then
			local a, b = h[i], h[i + 1]
			if not b then return a[2] end
			local span = b[1] - a[1]
			return a[2]:Lerp(b[2], span > 0 and (t - a[1]) / span or 0)
		end
	end
	return (h[1] and h[1][2]) or f.root.Position
end

---------------------------------------------------------------------------
-- Resolving one hit. th = the moment the weapon met the target.
---------------------------------------------------------------------------
local HEAVY_KIND = { heavy = true, finisher = true, skill = true, air = true }
local WOUNDS = { heavy = "Heavy", air = "Heavy", skill = "Critical", finisher = "Ending" } -- the blows that may wound a limb (LimbData.CFG.Wound); the end of a light string too
local function legacyKind(kind) return (kind == "heavy" or kind == "skill") and "Heavy" or "Light" end

local function facing(target, attacker, arc)
	local off = attacker.root.Position - target.root.Position
	local flat = Vector3.new(off.X, 0, off.Z)
	if flat.Magnitude < 0.5 then return true, flat end
	return target.root.CFrame.LookVector:Dot(flat.Unit) >= arc, flat
end

local function hitStop(a, frames, attacker)
	-- the clip freezes on contact, on the server as on the clients
	if a and attacker.atk == a and not a.simple then a.t0 += frames / FPS end
end

local function resolveHit(attacker, target, a, th)
	if not (target.char.Parent and attacker.char.Parent) or target.state == "dead" then return end
	local atk, kind, move = a.atk, a.kind, a.move
	local t = now()
	local off = target.root.Position - attacker.root.Position
	local flat = Vector3.new(off.X, 0, off.Z)
	local dir = flat.Magnitude > 0.1 and flat.Unit or attacker.root.CFrame.LookVector
	local lk = legacyKind(kind)
	-- swinging at a training dummy (hit, blocked or dodged) makes it fight back
	if target.provoked and attacker.player then
		target.provoked[attacker] = t + CFG.DummyEngageTime
	end
	if target.state == "downed" then
		if lk == "Heavy" then execute(target) end
		return
	end
	-- i-frames (dash, get-up)
	if th >= target.iStart and th <= target.iEnd then
		send("Dodged", target.char, attacker.char)
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "dodged") end
		return
	end
	local P, B = ACFG.Parry, ACFG.Block
	local tdef = WEAPONS[target.weapon] or {}
	-- PARRY: the hit met the deflection inside its window
	if target.parryAt and not target.customWeapon then
		local tset = movesetOf(target)
		local window = ((target.parryFrames or P.Window) + (tdef.ParryBonus or (tset and tset.ParryBonus) or 0)) * (HEAVY_KIND[kind] and P.HeavyWindowMul or 1) / FPS
		if th >= target.parryAt and th <= target.parryAt + window and facing(target, attacker, P.Arc) then
			flash(target, "Parry")
			LIMBS.fought(target.char) LIMBS.fought(attacker.char)
			target.poise = math.min(CFG.MaxPoise, target.poise + P.PoiseRefund)
			-- the riposte window: the parrier is free at once
			target.blocking, target.parryAt = false, nil
			target.parryReadyAt = t
			target.stateUntil, target.stateNext = nil, nil
			if target.state == "parry" then setState(target, "idle") end
			setTell(target, nil)
			updateSpeed(target)
			send("Parry", target.char, attacker.char)
			if damagePoise(attacker, P.PoiseDamage) then
				attacker.guardBrokenUntil = t + B.GuardBreakStun
				attacker.poise = CFG.MaxPoise
				stun(attacker, B.GuardBreakStun, "Stunned", "guardbreak", -dir)
				send("GuardBreak", attacker.char)
			else
				-- long enough for the parrier's own weapon: a slow one must not lose the blow it has earned
				local first = tset and MOVESETS.move(tset, "Light", 1)
				local own = first and (MOVESETS.clip(target.weapon, tdef, tset, first).marks.HitStart + P.RiposteSpare) / FPS or 0
				stun(attacker, math.max(P.Stagger, own), "Stunned", "parried", -dir)
				push(attacker, -dir, ACFG.Recoil.Parry.Push.dist, ACFG.Recoil.Parry.Push.frames) -- a step back: the one who parried has made room
			end
			if a.creature then struck:Fire(attacker.char, target.char, a.creature, "parried") end
			return
		end
	end
	-- BLOCK: the guard was already up and faces the blow. A press too early for the tighter window of a heavy blow is a block, never a hole
	if target.blocking and th >= (target.parryAt or target.blockFrom) and facing(target, attacker, B.Arc) then
		local heavy = HEAVY_KIND[kind] == true
		applyDamage(target, atk.Damage * a.dmgMul * B.Chip, attacker, atk)
		LIMBS.fought(target.char) LIMBS.fought(attacker.char) -- a blocked blow never wounds, it only keeps the fight going
		send("Blocked", target.char, attacker.char, heavy, ACFG.Feel.HitStop.block, a.hits[target])
		if a.creature then struck:Fire(attacker.char, target.char, a.creature, "blocked") end
		hitStop(a, ACFG.Feel.HitStop.block, attacker)
		if not a.creature and not move.rehit then a.stopped = a.hits[target] end -- the blade springs back: nobody behind or beside is struck by what nobody sees
		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
		local broke = damagePoise(target, atk.Poise * (target.char:GetAttribute("GuardCostMul") or 1)) -- a hurt left arm holds the guard badly
		if (broke or target.resolve <= 0) and target.state ~= "downed" then
			-- guard break: poise or stamina ran out
			target.guardBrokenUntil = t + B.GuardBreakStun
			target.poise = CFG.MaxPoise
			stun(target, B.GuardBreakStun, "Stunned", "guardbreak", dir)
			send("GuardBreak", target.char)
			push(target, dir, B.PushHeavy.dist, B.PushHeavy.frames)
		elseif target.state ~= "downed" then
			local p = (heavy or atk.Finisher) and B.PushHeavy or B.PushLight
			push(target, dir, p.dist, p.frames)
		end
		return
	end
	-- CLEAN HIT
	local grounded = target.state == "knockdown"
	local parts = a.clip and a.clip.windows
	local more = parts ~= nil and a.hits[target] < parts[#parts][1] -- a critical of two strikes: the first one only holds him, throwing down and wounding is for the last
	local dmg = atk.Damage * a.dmgMul * (attacker.char:GetAttribute("HurtDamageMul") or 1) -- a hurt right arm strikes weaker
	if t < target.guardBrokenUntil then dmg *= B.GuardBreakBonus end
	if grounded then dmg *= ACFG.React.GroundedDamage end
	applyDamage(target, dmg, attacker, atk)
	local region = target.unhurt and "Torso" or LIMBS.hit(target.char, attacker.char, atk, not more and (a.ends and "Ending" or WOUNDS[kind]) or nil) -- [ElysiumFight]
	local reaction = "flinch"
	if target.state ~= "downed" and target.state ~= "dead" then
		-- super armour: an armoured wind-up, a shoulder charge, or stagger immunity
		local ta = target.atk
		local armored = (ta and ta.move and ta.move.armor and (target.state == "windup" or target.state == "active"))
			or (ta and ta.simple and ta.atk.HyperArmor and target.state == "windup")
			or (th >= target.armorFrom and th <= target.armorUntil)
			or t < target.immuneUntil
		if armored and not atk.Finisher and t >= target.immuneUntil then
			-- armour soaks the blow into the poise bar; at zero it breaks
			if damagePoise(target, atk.Poise * ACFG.React.ArmorPoise) then
				target.poise = CFG.MaxPoise * 0.5
				armored = false
			end
		elseif armored and atk.Finisher and t >= target.immuneUntil then
			armored = false -- the flourish breaks armour
		end
		if grounded then
			reaction = "grounded"
		elseif armored then
			reaction = "armor"
		elseif more then
			reaction = "stagger"
			stun(target, ACFG.React.Stagger, "Stunned", "stagger", dir)
		elseif move and move.knockdown and not target.noKnockdown then
			reaction = "knockdown"
			knockdown(target, dir, (atk.Knockback or 20) * 0.2)
		elseif atk.Knockback then
			reaction = "stagger"
			stun(target, atk.Stun or ACFG.React.Stagger, "Stunned", "stagger", dir)
			push(target, dir, atk.Knockback * 0.2, 14)
			send("Pushed", target.char, attacker.char)
		elseif HEAVY_KIND[kind] or kind == "sprint" or (move and move.knockdown) then
			reaction = "stagger"
			stun(target, ACFG.React.Stagger, "Stunned", "stagger", dir)
			push(target, dir, ACFG.React.StaggerPush.dist, ACFG.React.StaggerPush.frames)
		else
			stun(target, ACFG.React.Flinch, "Stunned", "flinch", dir) -- [ElysiumFight]
		end
	end
	local stop = ACFG.Feel.HitStop[kind] or ACFG.Feel.HitStop.light
	hitStop(a, stop, attacker)
	send("Hit", target.char, attacker.char, region, lk, atk.Finisher == true,
		{ kind = kind, reaction = reaction, stop = stop, charge = a.charge or 0, frame = a.hits[target] })
	if a.creature then struck:Fire(attacker.char, target.char, a.creature, "hit") end
end

local function queueHit(attacker, target, a, frame)
	a.hits[target] = frame
	local th = now()
	local grace = target.player and backdate(target) or (target.simPing and math.min(target.simPing, ACFG.Net.DefenderGrace)) or 0
	if grace > 0.001 then
		table.insert(pending, { att = attacker, target = target, a = a, th = th, due = th + grace + ACFG.Net.GraceJitter })
	else
		resolveHit(attacker, target, a, th)
	end
end

---------------------------------------------------------------------------
-- The sweep: the weapon's striking length, from the clip, against capsules
---------------------------------------------------------------------------
local scratch = {}
local function capsuleOf(target, pos)
	local s = target.scale or 1
	local body = target.hitBody
	if body then -- a body larger than its rig (SpawnDummy opts.hit)
		local mid = pos - target.root.CFrame.LookVector * body.back
		return mid - Vector3.new(0, body.below, 0), mid + Vector3.new(0, body.above, 0), body.radius
	end
	if target.hitHalf then -- creatures: from their size
		return pos - Vector3.new(0, target.hitHalf, 0), pos + Vector3.new(0, target.hitHalf, 0), target.hitRadius
	end
	if target.state == "knockdown" or target.state == "downed" then
		return pos - Vector3.new(0, 2.7 * s, 0), pos - Vector3.new(0, 1.4 * s, 0), 2.1 * s
	end
	local top = 1.2 -- for the arms of creatures: one shape round all of a person; blades ask gapTo
	if target.dash and target.dash.def.low then top = -0.5 end
	return pos - Vector3.new(0, 1.9 * s, 0), pos + Vector3.new(0, top * s, 0), 0.9 * s + BOXES.Margin
end

local function stanceOf(target)
	if target.state == "knockdown" or target.state == "downed" then return "lying" end
	return if target.dash and target.dash.def.low then "low" else "stand"
end

-- [ElysiumCreatures] how near the line p0 p1 comes to a fighter; 0 or less: it touches. One with several bodies (`bodies`) turns with its root.
local function gapTo(target, pos, p0, p1)
	local bodies = target.hitBodies
	if not bodies then
		if not (target.hitBody or target.hitHalf) then
			local stance = stanceOf(target)
			local at = if stance == "lying" then CFrame.new(pos) else target.root.CFrame.Rotation + pos
			return BOXES.bodyGap(KIN.segDist, at, target.scale or 1, stance, p0, p1)
		end
		local q0, q1, radius = capsuleOf(target, pos)
		return KIN.segDist(p0, p1, q0, q1) - radius
	end
	local cf, least = target.root.CFrame.Rotation + pos, math.huge
	for _, body in ipairs(bodies) do
		least = math.min(least, KIN.segDist(p0, p1, cf * body.from, cf * body.to) - body.radius)
	end
	return least
end

-- An attack out of a run: the attacker's own body reaches the server Net.BodyDelay late, so its lunge is still on the way when the blow
-- falls and a hit they see would miss. The place it strikes from is moved ahead by the part of the clip's own lunge that is
-- still on the way. Nothing here comes from the client, and it is never more than that lunge or Net.LeadMax.
local leadParams = RaycastParams.new()
leadParams.FilterType = Enum.RaycastFilterType.Exclude
local function fighterChars()
	local chars = {}
	for _, other in pairs(fighters) do table.insert(chars, other.char) end
	return chars
end
local function leadRoom(f, a, look)
	local track = (a.clip.hit or a.clip).move or a.clip.move
	local own = a.clip.settle ~= nil -- a blow with its own way of the body (WeaponStyles): its steps are as late as those of a run
	if not (f.player and (a.move.kind == "sprint" or own) and track) then return 0 end
	if not own and f.root.AssemblyLinearVelocity:Dot(look) < ACFG.Net.LeadSpeed then return 0 end -- it stands: nothing is on the way
	leadParams.FilterDescendantsInstances = fighterChars()
	local wall = workspace:Raycast(f.root.Position, look * (ACFG.Net.LeadMax + 1.3), leadParams)
	return wall and math.max(0, wall.Distance - 1.3) or ACFG.Net.LeadMax, track
end
-- never nearer to a target than the lunge itself would end (AnimConfig.Step)
local function leadTo(a, from, look, lead, pos)
	local gap = ACFG.stepGap(a.move, a.rig.body)
	local off = pos - from
	local ahead = off:Dot(look)
	local beside = (Vector3.new(off.X, 0, off.Z) - look * ahead).Magnitude
	if ahead <= 0 or beside >= gap then return lead end
	return math.min(lead, math.max(0, ahead - math.sqrt(gap * gap - beside * beside)))
end

-- A falling body is late as well, and a blow that lands on their screen would pass overhead. It is
-- moved down by the fall that is still on the way, never through the ground and never more than Net.DropMax.
local function dropRoom(f, a)
	if not f.player then return 0 end
	local late = ACFG.Net.BodyDelay
	local fall = workspace.Gravity * late * late / 2 - f.root.AssemblyLinearVelocity.Y * late
	if fall <= 0 then return 0 end
	leadParams.FilterDescendantsInstances = fighterChars()
	local stand = f.hum.HipHeight + f.root.Size.Y / 2
	local ground = workspace:Raycast(f.root.Position, Vector3.yAxis * -(ACFG.Net.DropMax + stand), leadParams)
	return math.min(fall, ACFG.Net.DropMax, ground and math.max(0, ground.Distance - stand) or math.huge)
end

-- Who has the hitboxes shown (F2, Tools: only an admin can set it) and stands near. Nil: nobody, the usual case.
local BOX_RANGE = 120
local function boxViewers(at)
	local near
	for _, f in pairs(fighters) do
		if f.player and f.player:GetAttribute("HitboxView") and (f.root.Position - at).Magnitude < BOX_RANGE then
			near = near or {}
			table.insert(near, f.player)
		end
	end
	return near
end

-- does `pos` stand so near in front of `from` that the blade begins beyond it (HitboxData.Close)
local function insideBlade(from, look, pos)
	local near, off = BOXES.Close, Vector3.new(pos.X - from.X, 0, pos.Z - from.Z)
	local far = off.Magnitude
	return far <= near.Range and (far < near.Same or off:Dot(look) >= far * near.Ahead)
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = a.aim or Vector3.new(look.X, 0, look.Z).Unit
	local path = clip.hit or clip -- a finished clip carries the path that wounds apart from what is shown
	local rig = a.rig
	local rootCF = if a.aim then CFrame.lookAt(f.root.Position, f.root.Position + look) else f.root.CFrame
	local reach = (a.wdef.Reach or 3) + 9
	-- who could be hit at all
	local cands
	for _, target in pairs(fighters) do
		if canHit(f, target) then
			local last = a.hits[target]
			if (not last or (move.rehit and f1 - last >= move.rehit))
				and (target.root.Position - rootCF.Position).Magnitude <= reach + 6 + (target.size or 0) then
				cands = cands or {}
				table.insert(cands, target)
			end
		end
	end
	local seen = boxViewers(rootCF.Position)
	if not (cands or seen) then return end
	cands = cands or {}
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
	if a.creature then -- [ElysiumKeeper] its arms, not a blade
		for _, target in ipairs(cands) do
			local q0, q1, radius = capsuleOf(target, rewind > 0.001 and posAt(target, t - rewind) or target.root.Position)
			local fr = a.strikes.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale, f.char)
			if fr then queueHit(f, target, a, fr) end
			if f.atk ~= a then return end -- parried
		end
		return
	end
	-- eight samples a frame: a great blade crosses its whole arc in a frame or two
	local steps = math.clamp(math.ceil((f1 - f0) * 8), 1, 32)
	local prevTip
	local wide = BOXES.radius(f.weapon, move.src)
	local room, track = leadRoom(f, a, look)
	local aside = track and room > 0 and a.clip.side
	local right = Vector3.new(-look.Z, 0, look.X)
	rootCF -= Vector3.yAxis * dropRoom(f, a)
	for i = 0, steps do
		local fr = f0 + (f1 - f0) * i / steps
		local pose, roll, yaw, _, sink = CLIPS.sample(path, fr, scratch)
		pose.yaw, pose.drop = yaw, clip.settle and sink * (rig.scale or 1) or nil -- (the old blows were made without their sinking)
		local base, tip, blade = KIN.striker(rig, pose, a.wdef, move.src, roll)
		pose.yaw, pose.drop = nil, nil
		if not base then return end
		-- a thrust wounds with everything ahead of the hand: a target that has
		-- stepped inside the point is still run onto the shaft
		if clip.type == "thrust" and blade and blade.grip and move.src ~= "Butt" then
			base = blade.grip.Position + blade.axis * math.min(0.5, (tip - blade.grip.Position).Magnitude)
		end
		local wb, wt = rootCF * base, rootCF * tip
		local late = fr - ACFG.Net.BodyDelay * FPS * a.rate
		local lead = room > 0 and math.clamp(CLIPS.track(track, fr) - CLIPS.track(track, late), 0, room) or 0
		local beside = aside and right * (CLIPS.track(aside, fr) - CLIPS.track(aside, late)) or Vector3.zero
		for idx = #cands, 1, -1 do
			local target = cands[idx]
			local pos = rewind > 0.001 and posAt(target, t - rewind) or target.root.Position
			pos -= beside
			local here = pos
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
			local gap = gapTo(target, pos, wb, wt) - wide
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) - wide end -- the path of the point between samples
			if gap > 0 and insideBlade(rootCF.Position, look, here) then gap = gapTo(target, here, rootCF.Position, wb) - wide end
			if gap <= 0 then
				table.remove(cands, idx)
				queueHit(f, target, a, fr)
				if a.stopped == fr then return end -- a guard has turned the blade
			end
		end
		prevTip = wt
		if seen and i == steps then for _, viewer in ipairs(seen) do sendTo(viewer, "Box", f.char, wb, wt, wide) end end
		if #cands == 0 and not seen then return end
	end
end

-- a critical of two blows wounds only in the frames of each of them
local function sweepWindows(f, a, f0, f1, t)
	for _, w in ipairs(a.clip.windows or { { f0, f1 } }) do
		local from, to = math.max(f0, w[1]), math.min(f1, w[2])
		local stopped = a.stopped and a.stopped >= w[1] and a.stopped <= w[2] -- by a guard, in this strike
		if to > from and not stopped then sweep(f, a, from, to, t) end
		if f.atk ~= a then return end -- parried
	end
end

---------------------------------------------------------------------------
-- Attacks
---------------------------------------------------------------------------
local function airborne(f)
	return f.hum.FloorMaterial == Enum.Material.Air or f.root.AssemblyLinearVelocity.Y > 20 -- (a jump, before the floor is known to be gone)
end
local function flatSpeed(f)
	local v = f.root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function endAttack(f)
	local a = f.atk
	f.atk = nil
	if a and a.kind == "finisher" then f.chain = 0 end
	f.chainExpires = now() + ACFG.Input.ChainResetFrames / FPS
	toIdle(f)
end

-- creatures: the old timed attack (wind-up, a range-and-cone check, recovery)
local function simpleAttack(f, kind)
	local weapon = f.customWeapon
	local base = weapon[kind] or weapon.Light
	if not base or f.resolve < (base.Cost or 0) then return false end
	local atk = base
	if kind == "Light" then
		f.chain += 1
		if weapon.Finisher and f.chain >= (weapon.Chain or 1) then
			atk = table.clone(base)
			for k, v in pairs(weapon.Finisher) do atk[k] = v end
			atk.Finisher = true
		end
	end
	f.resolve -= atk.Cost or 0
	local su, re = atk.Windup * FPS, atk.Recovery * FPS
	f.atk = { simple = true, atk = atk, kind = atk.Finisher and "finisher" or (kind == "Heavy" and "heavy" or "light"),
		t0 = now(), rate = 1, hits = {}, dmgMul = 1, lastFrame = 0, freed = true,
		clip = { len = su + 2 + re, marks = { HitStart = su, HitEnd = su + 2, Cancel = su + 2 + re } } }
	setState(f, "windup")
	setTell(f, kind, atk.Windup)
	send("Swing", f.char, f.weapon, kind, f.chain, atk.Windup, atk.Recovery)
	return true
end

-- [ElysiumKeeper] [ElysiumCreatures] a creature's own attacks (KeeperAttacks, CreatureStrikes), then the same steps as every other
local function creatureAttack(f, kind)
	local strikes = f.strikes or TENDRILS
	local c = strikes.start(kind, f.lastCreatureMove)
	if not c then return false end
	f.lastCreatureMove = c.id
	if c.aside and not f.player then -- both arms pass beside someone straight ahead: it turns a little, so that one meets them
		f.root.CFrame *= CFrame.Angles(0, if math.random() < 0.5 then c.aside else -c.aside, 0)
	end
	f.atk = { creature = c.id, strikes = strikes, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = f.customWeapon or WEAPONS[f.weapon],
		t0 = now(), rate = 1, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0 }
	f.lastAttackAt = f.atk.t0
	setState(f, "windup")
	setTell(f, legacyKind(c.kind), c.atk.Windup)
	updateSpeed(f)
	send("Swing", f.char, f.weapon, legacyKind(c.kind), 1, c.atk.Windup, c.atk.Recovery, { creature = c.id, rate = 1 })
	return true
end

function attack(f, kind)
	local t = now()
	-- whether they are in the air is the attacker's word, their body gets here later; the blow counts only once it was seen in the air
	local inAir = f.saysAir
	f.saysAir = nil
	if inAir == nil then inAir = airborne(f) end
	if f.blocking and f.state == "idle" and f.player and ACFG.Input.StrikeFromGuard
		and not (f.parryPressed and (t - f.parryPressed) * FPS < ACFG.Parry.HoldToBlockFrame) then -- the guard comes down for the blow
		f.blocking, f.parryAt, f.parryPressed = false, nil, nil
		setTell(f, nil)
		send("Guard", f.char, "off")
	end
	if f.state ~= "idle" or f.blocking then
		-- an input made too early is kept and fired when the fighter is free: for a moment, or for as long as it takes once their own blow is well on its way
		if f.player and (f.blocking or attacking(f) or f.state == "dash" or f.state == "parry" or f.state == "stunned") then
			local a = f.atk
			f.buffered = { action = kind, at = t,
				sure = attacking(f) and a ~= nil and not a.simple and (t - a.t0) * FPS * a.rate >= a.clip.marks.HitStart * ACFG.Input.KeepFrom }
		end
		return false
	end
	if f.strikes then return creatureAttack(f, kind) end -- [ElysiumCreatures]
	if f.customWeapon then return simpleAttack(f, kind) end
	local wdef = styledWeapon(f)
	if wdef and wdef.Creature then return creatureAttack(f, kind) end -- [ElysiumKeeper]
	local set = movesetOf(f)
	if not (wdef and set) then return false end
	local slot, index = kind, 1
	if kind == "Light" then
		if inAir and set.Air then
			slot = "Air"
		elseif t <= (f.dashAttackUntil or 0) or (f.sprinting and flatSpeed(f) >= ACFG.Input.SprintAttackSpeed) then
			slot = "Sprint"
		else
			if t > f.chainExpires then f.chain = 0 end
			index = f.chain % set.Chain + 1
		end
	elseif kind == "Heavy" then
		if inAir and set.Air then slot = "Air" end
	elseif kind == "Skill" then
		if not set.Skill or t < f.skillReadyAt then return false end
	else
		return false
	end
	local move = MOVESETS.move(set, slot, index)
	if not move then return false end
	-- numbers of the move on this weapon, sped by Dexterity. A wound never changes them
	local base = MOVESETS.attackOf(wdef, move)
	local atk = skillsCall(SKILLS.scaleAttack, nil, f, base) or base -- [ElysiumSkills] DEX attack speed
	if f.resolve < atk.Cost then return false end
	-- speed changes play the same clip faster or slower; startup never drops below the kind's floor
	local range = ACFG.Frames[move.kind]
	local rate = base.Windup / math.max(atk.Windup, 1e-3)
	rate = math.clamp(rate, 0.6, move.fastest or range and move.f[1] / range.startup[1] or 1.25)
	local clip = MOVESETS.clip(f.weapon, wdef, set, move)
	if kind == "Light" then -- quick strings, and between them a pause that nothing shortens (HitboxData.Strings)
		local wait = BOXES.wait(f.lightLast, t, clip.marks.HitStart / FPS / rate, f.weapon, slot == "Light" and index or nil, set.Chain)
		if wait > 0.001 then
			f.lightDue = t + wait
			return false
		end
		f.lightDue = nil
	end
	if slot == "Light" then f.chain = index else f.chain = 0 end
	if slot == "Skill" then f.skillReadyAt = t + ACFG.Input.SkillCooldown end
	f.dashAttackUntil = 0
	f.resolve -= atk.Cost
	local rig = KIN.rigOf(f.char)
	rig.scale = f.scale or 1
	local a = {
		move = move, clip = clip, atk = atk, kind = move.kind, slot = slot, wdef = wdef, set = set, rig = rig,
		t0 = t, rate = rate, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0,
		ends = slot == "Light" and (index >= set.Chain or BOXES.opens(f.weapon, index + 1, set.Chain)) or nil, -- the last blow of a string
		canCharge = move.charge ~= nil and clip.marks.ChargeAt ~= nil,
		unseen = slot == "Air" and not airborne(f) or nil,
	}
	if f.saysAim and t - f.saysAimAt < 1.5 and clip.marks.HitStart / rate < ACFG.Input.Aim.Late then a.aim = f.saysAim end -- their turn would get here after the blow
	f.atk = a
	f.lastAttackAt = t
	setState(f, "windup")
	setTell(f, legacyKind(move.kind), clip.startup / FPS / rate)
	updateSpeed(f)
	send("Swing", f.char, f.weapon, legacyKind(move.kind), index, clip.startup / FPS / rate, clip.recovery / FPS / rate,
		{ set = set.id, move = move.id, rate = rate, slot = slot })
	return true
end

local function releaseCharge(f, t)
	local a = f.atk
	local held = math.min((t - a.chargeT0) * FPS, a.move.charge.max)
	a.t0 += t - a.chargeT0
	a.charging = false
	a.charge = held / a.move.charge.max
	a.dmgMul = 1 + a.charge * (a.move.charge.bonus or 0)
	send("Charge", f.char, false, held)
end

local function stepAttack(f, t, dt)
	local a = f.atk
	local clip = a.clip
	if a.charging then
		if f.heavyHeld and (t - a.chargeT0) * FPS < a.move.charge.max then return end
		releaseCharge(f, t)
	end
	local frame = (t - a.t0) * FPS * a.rate
	local marks = clip.marks
	if a.unseen and airborne(f) then a.unseen = nil end
	-- a chargeable heavy holds at the top of its wind-up while the key is down
	if a.canCharge and not a.charged and frame >= marks.ChargeAt and f.state == "windup" then
		a.charged = true
		if f.heavyHeld then
			a.charging, a.chargeT0 = true, t
			a.t0 = t - marks.ChargeAt / FPS / a.rate
			send("Charge", f.char, true, 0)
			return
		end
	end
	if f.state == "windup" and frame >= marks.HitStart then
		setState(f, "active")
		a.lastFrame = marks.HitStart
		if a.slot == "Light" or a.kind == "sprint" or a.kind == "air" then
			f.lightLast = BOXES.last(t, f.weapon, a.slot == "Light" and f.chain or nil, a.set.Chain)
		end
	end
	if f.state == "active" then
		if a.simple then
			for _, target in ipairs(findTargets(f, a.atk.Range, a.atk.Cone)) do
				if not a.hits[target] then queueHit(f, target, a, frame) end
			end
		elseif not a.unseen then
			sweepWindows(f, a, a.lastFrame, math.min(frame, marks.HitEnd), t)
		end
		if f.atk ~= a then return end -- parried
		if frame >= marks.HitEnd then
			setState(f, "recovery")
			if a.kind == "finisher" then f.chain = 0 end
		end
	end
	if f.atk ~= a then return end
	if f.state == "recovery" then
		if not a.freed and frame >= marks.Cancel then
			a.freed = true
			updateSpeed(f)
			local b = f.buffered
			if b and b.action == "Dodge" then
				f.buffered = nil
				if not dodge(f, b.fwd, b.side) then f.buffered = b end
			elseif b and b.action == "Block" and f.blockHeld then
				blockStart(f)
			end
			if f.atk ~= a then return end -- out of it
		end
		if frame >= clip.len then
			endAttack(f)
			return
		end
	end
	-- NPCs: the lunge of the clip moves the body (players move their own)
	if not f.player and clip.move and not a.simple then
		local d = CLIPS.track(clip.move, frame) - CLIPS.track(clip.move, a.lastFrame)
		if math.abs(d) > 1e-3 then
			local look = f.root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude > 0.1 then
				if clip.settle and d > 0 then -- like a player: its step ends at the blow's own distance from whoever stands in the way
					for _, target in pairs(fighters) do
						if canHit(f, target) then d = leadTo(a, f.root.Position, look.Unit, d, target.root.Position) end
					end
				end
				nudge(f, look.Unit * math.sign(d), math.abs(d))
			end
		end
		local s = clip.side and CLIPS.track(clip.side, frame) - CLIPS.track(clip.side, a.lastFrame) or 0
		if math.abs(s) > 1e-3 then
			local right = f.root.CFrame.RightVector * Vector3.new(1, 0, 1)
			if right.Magnitude > 0.1 then nudge(f, right.Unit * math.sign(s), math.abs(s)) end
		end
	end
	a.lastFrame = frame
end

local function attackFrame(f)
	local a = f.atk
	if not a then return 0 end
	if a.charging then return a.clip.marks.ChargeAt end
	return (now() - a.t0) * FPS * a.rate
end

-- Feint: only a light, only early in its startup; the flourish is committed.
local function feint(f)
	local a = f.atk
	if not a or f.state ~= "windup" or a.kind ~= "light" or a.simple then return end
	if attackFrame(f) > a.clip.startup * ACFG.Input.FeintUntil then return end
	if f.resolve < ACFG.Input.FeintCost then return end
	f.resolve -= ACFG.Input.FeintCost
	cancelSwing(f, "feint")
	f.buffered = nil
	f.chainExpires = now() + ACFG.Input.ChainResetFrames / FPS
	toIdle(f)
end

-- Dash- or jump-cancel: only late in recovery, never in startup, and it costs resolve.
local function cancelAttack(f, why)
	local a = f.atk
	if not a or f.state ~= "recovery" then return false end
	if attackFrame(f) < a.clip.marks.Cancel then return false end
	if f.resolve < ACFG.Input.CancelCost then return false end
	f.resolve -= ACFG.Input.CancelCost
	cancelSwing(f, why or "cancel")
	f.buffered = nil
	f.chainExpires = now() + ACFG.Input.ChainResetFrames / FPS
	f.stateUntil, f.stateNext = nil, nil
	setState(f, "idle")
	setTell(f, nil)
	updateSpeed(f)
	return true
end

---------------------------------------------------------------------------
-- Block and parry
-- Pressing the key is a parry: a short deflection, active from the first
-- frame. Held past the window the guard stays up as a block. Let go early
-- (a tap) and the whole parry clip plays out with no guard: punishable.
---------------------------------------------------------------------------
function blockStart(f, noParry)
	local t = now()
	if f.state ~= "idle" then
		-- late in a recovery the guard comes up at once, like a dash; the price is the same
		local b = f.buffered
		local pressed = b and b.action == "Block" and b.at or t
		if f.player and f.state == "recovery" and cancelAttack(f, "guard") then
			noParry = noParry or t - pressed > ACFG.Input.BufferFrames / FPS -- a key held through the blow is no parry
		else
			if f.player and (attacking(f) or f.state == "dash" or f.state == "stunned") then f.buffered = { action = "Block", at = pressed } end
			return
		end
	end
	if f.blocking then return end
	local P = ACFG.Parry
	local pressed = t - backdate(f)
	f.blocking = true
	if f.sprinting then
		f.sprinting = false
		f.char:SetAttribute("Sprinting", false)
	end
	if not noParry and t >= f.parryReadyAt and not f.customWeapon then
		local tdef = WEAPONS[f.weapon] or {}
		f.parryFrames = if t - (f.freedAt or -math.huge) < P.StringFrames / FPS then P.StringWindow else P.Window
		local window = (f.parryFrames + (tdef.ParryBonus or 0)) / FPS
		f.parryAt = pressed
		f.parryPressed = t
		f.blockFrom = pressed + window -- the guard is a block from the end of the window
		f.parryReadyAt = t + (P.ClipFrames + P.CooldownFrames) / FPS
		send("Guard", f.char, "parry")
	else
		-- spamming the key gives no fresh parry: this press only raises the guard
		f.parryAt = nil
		f.parryPressed = nil
		f.blockFrom = pressed + ACFG.Block.RaiseFrames / FPS
		send("Guard", f.char, "block")
	end
	setTell(f, "Block")
	updateSpeed(f)
end

function blockEnd(f)
	if not f.blocking then return end
	local t = now()
	local P = ACFG.Parry
	f.blocking = false
	setTell(f, nil)
	if f.parryPressed and (t - f.parryPressed) * FPS < P.HoldToBlockFrame then
		-- a tapped parry that met nothing: the clip plays out, no guard, no moving
		local left = P.ClipFrames / FPS - (t - f.parryPressed)
		f.parryPressed = nil
		setState(f, "parry")
		updateSpeed(f)
		send("Guard", f.char, "whiff")
		after(f, math.max(0.05, left), function(ff)
			ff.parryAt = nil
			toIdle(ff)
		end)
		return
	end
	f.parryAt, f.parryPressed = nil, nil
	send("Guard", f.char, "off")
	updateSpeed(f)
	if f.player and f.buffered and f.state == "idle" then toIdle(f) end -- a click made with the guard still up
end

local function equip(f, name)
	if not WEAPONS[name] or WEAPONS[name].Creature or f.state ~= "idle" or f.blocking or name == f.weapon then return end
	f.weapon = name
	f.chain = 0
	giveWeapon(f.char, name)
	publishBuild(f)
	publishWeaponLevel(f)
	updateSpeed(f)
	send("Equip", f.char, name)
end

---------------------------------------------------------------------------
-- Dash (Phase 5). The build picks the kind; distance and i-frames are config.
---------------------------------------------------------------------------
local function dashKind(f, fwd, side)
	local build = publishBuild(f)
	if build == "STR" then return "charge" end
	if build == "MAG" then return "blink" end
	if fwd < -0.5 then return "backflip" end
	if f.sprinting and fwd > 0.5 then return "slide" end
	return "roll"
end

function dodge(f, fwd, side)
	local t = now()
	fwd, side = tonumber(fwd) or 0, tonumber(side) or 0
	if fwd ~= fwd or side ~= side then return false end
	local mag = math.sqrt(fwd * fwd + side * side)
	if mag < 0.1 then
		fwd, side = -1, 0 -- no direction held: away from where you face
	else
		fwd, side = fwd / mag, side / mag
	end
	if t < f.dodgeReadyAt then return false end
	local cancelling = f.state == "recovery"
	if cancelling and f.player and f.atk and not f.atk.simple and attackFrame(f) < f.atk.clip.marks.Cancel then -- kept until the recovery lets go
		f.buffered = { action = "Dodge", at = t, fwd = fwd, side = side, sure = true }
		return false
	end
	if f.state ~= "idle" and not cancelling then
		if f.player and (attacking(f) or f.state == "parry") then f.buffered = { action = "Dodge", at = t, fwd = fwd, side = side } end
		return false
	end
	local kind = dashKind(f, fwd, side)
	local def = ACFG.Dash.Kinds[kind]
	if f.resolve < def.cost + (cancelling and ACFG.Input.CancelCost or 0) then return false end
	if cancelling and not cancelAttack(f, "dash") then return false end
	f.resolve -= def.cost
	f.dodgeReadyAt = t + ACFG.Dash.Cooldown
	local seen = t - backdate(f)
	f.iStart, f.iEnd = seen + def.iframes[1] / FPS, seen + def.iframes[2] / FPS
	if def.armor then f.armorFrom, f.armorUntil = seen + def.armor[1] / FPS, seen + def.armor[2] / FPS end
	if f.blocking then
		f.blocking, f.parryAt, f.parryPressed = false, nil, nil
		send("Guard", f.char, "off")
	end
	local cf = f.root.CFrame
	local look, right = cf.LookVector, cf.RightVector
	local dir = Vector3.new(look.X * fwd + right.X * side, 0, look.Z * fwd + right.Z * side)
	dir = dir.Magnitude > 0.01 and dir.Unit or -look
	f.dash = { kind = kind, def = def, t0 = t, dir = dir, from = f.root.Position, bumped = {} }
	local wasSprinting = f.sprinting
	setState(f, "dash")
	f.sprinting = wasSprinting
	setTell(f, "Dodge", (def.iframes[2] - def.iframes[1]) / FPS)
	updateSpeed(f)
	send("Dash", f.char, kind, dir, def.frames, fwd, side)
	after(f, def.frames / FPS, function(ff)
		local d = ff.dash
		ff.dash = nil
		-- a dash can never carry further than its configured distance (plus slack for slopes and lag)
		if d and ff.player then
			local moved = (ff.root.Position - d.from) * Vector3.new(1, 0, 1)
			if moved.Magnitude > d.def.dist * 1.5 + 6 then
				ff.root.CFrame = CFrame.new(d.from + d.dir * d.def.dist) * ff.root.CFrame.Rotation
			end
		end
		ff.dashAttackUntil = now() + ACFG.Input.DashAttackFrames / FPS
		toIdle(ff)
	end)
	return true
end

-- STR shoulder charge: bumps small enemies out of the way
local function stepDash(f, t, dt)
	local d = f.dash
	if not d then return end
	local def = d.def
	local frame = (t - d.t0) * FPS
	-- NPCs: the server moves the body along the dash curve
	if not f.player then
		local u0, u1 = math.clamp((frame - dt * FPS) / def.frames, 0, 1), math.clamp(frame / def.frames, 0, 1)
		local step = (CLIPS.track(ACFG.Dash.Curve, u1) - CLIPS.track(ACFG.Dash.Curve, u0)) * def.dist * (f.char:GetAttribute("DashMul") or 1)
		nudge(f, d.dir, step)
	end
	local bump = def.bump
	if bump and frame >= def.armor[1] and frame <= def.armor[2] then
		for _, target in pairs(fighters) do
			if not d.bumped[target] and canHit(f, target) and target.state ~= "knockdown" and target.state ~= "downed" then
				local off = (target.root.Position - f.root.Position) * Vector3.new(1, 0, 1)
				local small = (target.scale or 1) <= bump.maxScale or target.char:GetAttribute("Small") == true
				if small and off.Magnitude <= bump.radius and (off.Magnitude < 0.5 or off.Unit:Dot(d.dir) > 0.2)
					and not (t >= target.iStart and t <= target.iEnd) then
					d.bumped[target] = true
					local away = off.Magnitude > 0.1 and off.Unit or d.dir
					damagePoise(target, bump.poise)
					stun(target, ACFG.React.Flinch, "Stunned", "stagger", away)
					push(target, away, bump.push * 0.2, 12)
					send("Hit", target.char, f.char, nil, "Light", false, { kind = "bump", reaction = "stagger", stop = 2 })
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Player intents
---------------------------------------------------------------------------
-- their own screen has shown it already: say that it is not so
local function refuse(player, what) sendTo(player, "Refused", what) end

local function handle(player, action, arg, arg2, aim)
	local f = player.Character and fighters[player.Character]
	if not f or f.state == "dead" then return end
	if f.char:GetAttribute("Lifted") and (action == "Light" or action == "Heavy" or action == "Skill" or action == "Dodge") then refuse(player, if action == "Dodge" then "Dodge" else "Swing") return end -- the wind has the body (MineBreath); a guard is still allowed
	if action == "Light" or action == "Heavy" or action == "Skill" then
		if action == "Heavy" then f.heavyHeld = arg == true end
		if type(arg2) == "boolean" then f.saysAir = arg2 end
		f.saysAim = nil
		if typeof(aim) == "Vector3" and aim.X == aim.X and aim.Z == aim.Z and math.abs(aim.X) < 10 and math.abs(aim.Z) < 10 then
			local flat = Vector3.new(aim.X, 0, aim.Z)
			if flat.Magnitude > 0.1 then f.saysAim, f.saysAimAt = flat.Unit, now() end
		end
		if not attack(f, action) and not f.buffered and not f.lightDue then refuse(player, "Swing") end
	elseif action == "HeavyRelease" then
		f.heavyHeld = false
	elseif action == "Feint" then
		local a = f.atk
		feint(f)
		if a and f.atk == a then refuse(player, "Feint") end
	elseif action == "JumpCancel" then
		if cancelAttack(f, "jump") then sendTo(player, "JumpOk") end
	elseif action == "BlockStart" then
		f.blockHeld = true
		f.lightDue = nil -- the guard instead of the blow that was waiting
		blockStart(f)
		if not f.blocking and not f.buffered then refuse(player, "Guard") end
	elseif action == "BlockEnd" then
		f.blockHeld = false
		if f.buffered and f.buffered.action == "Block" then f.buffered = nil end
		blockEnd(f)
	elseif action == "Dodge" then
		f.lightDue = nil
		if not dodge(f, arg, arg2) and not (f.buffered and f.buffered.action == "Dodge") then refuse(player, "Dodge") end
	elseif action == "Sprint" then
		local on = arg == true and f.state == "idle" and not f.blocking
		f.sprinting = on
		f.char:SetAttribute("Sprinting", on)
		updateSpeed(f)
	elseif action == "Equip" and typeof(arg) == "string" then
		-- with the inventory installed (GameServer), weapons equip through
		-- CombatEquip below so only carried weapons can be held
		if not player:GetAttribute("UsesInventory") then equip(f, arg) end
	end
end
remote.OnServerEvent:Connect(function(player, action, arg, arg2, aim)
	local d = ACFG.Net.SimPing / 2
	if d > 0 then task.delay(d, handle, player, action, arg, arg2, aim) else handle(player, action, arg, arg2, aim) end
end)

-- Hook for GameServer's inventory: ServerStorage.CombatEquip:Invoke(character, weaponName)
-- returns true once that character holds the weapon.
local equipHook = ServerStorage:FindFirstChild("CombatEquip") or Instance.new("BindableFunction")
equipHook.Name = "CombatEquip"
-- A swap asked for mid-swing, while blocking or while staggered is held
-- for up to EQUIP_BUFFER seconds and made as soon as the fighter is free,
-- instead of being dropped. A newer request replaces an older one.
local EQUIP_BUFFER = 1.5
equipHook.OnInvoke = function(char, name)
	local f = fighters[char]
	if not f or not WEAPONS[name] or WEAPONS[name].Creature then return false end
	if f.weapon == name then return true end
	f.equipToken = (f.equipToken or 0) + 1
	local token = f.equipToken
	local t0 = os.clock()
	while f.state ~= "idle" or f.blocking do
		if f.equipToken ~= token or not char.Parent or f.state == "dead" or f.state == "downed"
			or os.clock() - t0 > EQUIP_BUFFER then
			return false
		end
		task.wait(0.05)
	end
	if f.equipToken ~= token then return false end
	equip(f, name)
	return f.weapon == name
end
equipHook.Parent = ServerStorage

---------------------------------------------------------------------------
-- The frame loop
---------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	local t = now()
	for char, f in pairs(fighters) do
		if char.Parent then
			record(f, t)
			if f.atk and attacking(f) then stepAttack(f, t, dt) end
			if f.lightDue and t >= f.lightDue then
				f.lightDue = nil
				if f.state == "idle" and not f.blocking then attack(f, "Light") end
			end
			if f.buffered and f.blocking and f.player and f.state == "idle" and not (f.parryPressed and (t - f.parryPressed) * FPS < ACFG.Parry.HoldToBlockFrame) then
				local b = f.buffered -- a click made while the parry was still out
				f.buffered = nil
				if t - b.at <= ACFG.Input.BufferFrames / FPS and b.action ~= "Block" and b.action ~= "Dodge" then attack(f, b.action) end
			end
			if f.dash then stepDash(f, t, dt) end
			if f.stateUntil and t >= f.stateUntil then
				local fn = f.stateNext
				f.stateUntil, f.stateNext = nil, nil
				if fn then fn(f) end
			end
			-- resources
			if f.state ~= "downed" and f.state ~= "dead" then
				f.resolve = math.min(CFG.MaxResolve, f.resolve + CFG.ResolveRegen * (char:GetAttribute("SkillResolveMul") or 1) * dt) -- [ElysiumFight] [ElysiumSkills]
				if not f.blocking and t >= f.poiseRegenAt then
					f.poise = math.min(CFG.MaxPoise, f.poise + CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * dt) -- [ElysiumFight]
				end
			end
			local p, r = math.floor(f.poise), math.floor(f.resolve)
			if char:GetAttribute("Poise") ~= p then char:SetAttribute("Poise", p) end
			if char:GetAttribute("Resolve") ~= r then char:SetAttribute("Resolve", r) end
		end
	end
	-- hits whose defender has had their grace
	if #pending > 0 then
		local i = 1
		while i <= #pending do
			local h = pending[i]
			if t >= h.due then
				table.remove(pending, i)
				resolveHit(h.att, h.target, h.a, h.th)
			else
				i += 1
			end
		end
	end
	-- keyframed slides of NPCs
	for f, p in pairs(npcPushes) do
		local u = math.clamp((t - p.t0) * FPS / p.frames, 0, 1)
		local s = 1 - (1 - u) * (1 - u)
		nudge(f, p.dir, (s - p.last) * p.dist)
		p.last = s
		if u >= 1 or not f.root.Parent then npcPushes[f] = nil end
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		register(char, player)
	end)
end)
for _, player in ipairs(Players:GetPlayers()) do
	if player.Character then register(player.Character, player) end
	player.CharacterAdded:Connect(function(char) register(char, player) end)
end

---------------------------------------------------------------------------
-- Training dummy and admin-spawned NPCs: a dummy stands at its post until a
-- player swings at it, then walks to that player and attacks, so parry, dodge
-- and feint can be practiced alone. It drops the fight after
-- CFG.DummyEngageTime seconds without being swung at, or when the player
-- leaves CFG.DummyLeash studs.
---------------------------------------------------------------------------
-- [ElysiumAdmin] NPC looks for admin-spawned modes
local SKIN = { "#f3d4b5", "#e0b48c", "#c68c5f", "#9a643f", "#6b4228", "#4a2e1d" }
local CLOTH = {
	wanderer = { "#6b5a40", "#4f5d3a", "#7a6a52", "#5a4632", "#3f4a52" },
	bandit = { "#3a1f1c", "#2a2420", "#4a2a20", "#1f1b18" },
}
local function npcLook(mode)
	local d = Instance.new("HumanoidDescription")
	local cloth = CLOTH[mode]
	if not cloth then return d end
	local skin = Color3.fromHex(SKIN[math.random(#SKIN)])
	local top = Color3.fromHex(cloth[math.random(#cloth)])
	local legs = Color3.fromHex(cloth[math.random(#cloth)])
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = top, legs, legs
	return d
end

local dummyWeaponIndex = 0
local function spawnDummy(position, opts) -- [ElysiumAdmin] opts: mode (training|passive|wanderer|bandit), weapon, respawn, build
	opts = opts or {}
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(npcLook(opts.mode), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("Could not create training dummy: " .. tostring(model))
		return
	end
	model.Name = "Training Dummy"
	-- clients animate it procedurally (ReplicatedStorage.Locomotion)
	local stock = model:FindFirstChild("Animate")
	if stock then stock:Destroy() end
	model:PivotTo(CFrame.new(position))
	model.Parent = workspace
	local f = register(model, nil)
	f.provoked = {} -- [player fighter] = engaged until (now())
	f.build = opts.build
	f.noKnockdown = opts.knockdown == false
	f.yields = opts.yields == true
	if opts.hit then
		f.unhurt = true -- blows land on the creature: the body it sits on takes no wounds
		f.hitBody = { radius = opts.hit.radius or 1.35, below = opts.hit.below or 2.7, above = opts.hit.above or 2.2, back = opts.hit.back or 0 }
	end
	pcall(function() f.root:SetNetworkOwner(nil) end)
	if opts.weapon and WEAPONS[opts.weapon] then
		f.weapon = opts.weapon
	else
		dummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1
		f.weapon = WEAPONS.Order[dummyWeaponIndex]
	end
	giveWeapon(model, f.weapon)
	publishBuild(f)
	publishWeaponLevel(f)
	updateSpeed(f)
	local title = ({ passive = "Punching Bag", wanderer = "Wanderer", bandit = "Bandit" })[opts.mode] or "Training Dummy"
	model.Name = title
	model:SetAttribute("NpcMode", opts.mode or "training")
	f.hum.DisplayName = title .. " (" .. f.weapon .. ")"

	f.hum.Died:Connect(function()
		task.wait(3)
		model:Destroy()
		if opts.respawn ~= false then spawnDummy(position, opts) end
	end)

	if opts.mode == "passive" then
		f.hum.WalkSpeed = 0
		f.hum.JumpPower = 0
		f.hum.JumpHeight = 0
		f.hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if f.hum.WalkSpeed ~= 0 then f.hum.WalkSpeed = 0 end
		end)
		return model
	end
	local wanderAt = 0
	task.spawn(function()
		while model.Parent and f.state ~= "dead" do
			task.wait(0.25)
			local nearest, dist
			local t = now()
			if opts.mode == "bandit" then
				-- hostile: anyone close enough is fair game
				for _, pl in ipairs(Players:GetPlayers()) do
					local pf = pl.Character and fighters[pl.Character]
					if pf and pf.state ~= "dead" and pf.state ~= "downed"
						and (pf.root.Position - f.root.Position).Magnitude < 30 then
						f.provoked[pf] = t + CFG.DummyEngageTime
					end
				end
			end
			for pf, untilT in pairs(f.provoked) do
				local alive = pf.char.Parent and pf.state ~= "dead"
				local d = alive and (pf.root.Position - f.root.Position).Magnitude
				if not alive or t > untilT or d > CFG.DummyLeash then
					f.provoked[pf] = nil
				elseif not dist or d < dist then
					nearest, dist = pf, d
				end
			end
			if not nearest and f.state == "idle" then
				-- nobody engaged: walk back to the post and wait
				local off = f.root.Position - position
				if opts.mode == "wanderer" then
					if t >= wanderAt then
						wanderAt = t + 3 + math.random() * 5
						local a = math.random() * math.pi * 2
						local r = 4 + math.random() * 16
						f.hum:MoveTo(position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
					end
				elseif Vector3.new(off.X, 0, off.Z).Magnitude > 3 then
					f.hum:MoveTo(position)
				end
			end
			if nearest and dist < CFG.DummyLeash and f.state == "idle" then
				local target = nearest.root.Position
				f.root.CFrame = CFrame.lookAt(f.root.Position, Vector3.new(target.X, f.root.Position.Y, target.Z))
				local reach = math.max(3.5, (WEAPONS[f.weapon].Reach or 3) + 1.5)
				if dist > reach then
					if f.blocking then blockEnd(f) end
					f.hum:MoveTo(target)
				else
					f.hum:MoveTo(f.root.Position)
					if not f.blocking then
						local roll = math.random()
						local beast = WEAPONS[f.weapon].Creature -- [ElysiumKeeper] no guard, one attack at a time
						if beast then roll *= 0.7 end
						if roll < 0.2 then
							attack(f, "Heavy")
						elseif roll < 0.7 then
							-- a light combo: sometimes one hit, sometimes the full chain
							local hits = beast and 1 or math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
							for _ = 1, hits do
								if not attack(f, "Light") then break end
								repeat task.wait(0.05) until not attacking(f)
								if f.state ~= "idle" or not model.Parent then break end
								-- keep facing the target between hits
								local tp = nearest.root.Position
								f.root.CFrame = CFrame.lookAt(f.root.Position, Vector3.new(tp.X, f.root.Position.Y, tp.Z))
							end
						elseif roll < 0.85 then
							blockStart(f)
							task.delay(0.8, function() blockEnd(f) end)
						end
						task.wait(1.6 + math.random() * 0.8)
					end
				end
			end
		end
	end)
	return model
end

local spawnPoint = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
local base = spawnPoint and spawnPoint.Position or Vector3.new(0, 5, 0)
spawnDummy(base + Vector3.new(0, 3, -25))

-- [ElysiumAdmin] for AdminServer and other scripts:
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false,
--     knockdown = false,  -- blows that would floor it only stagger it
--     yields = true,      -- at 0 health it leaves the fight unharmed (attribute Yielded) instead of being downed
--     hit = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },  -- its body for blades, studs from the HumanoidRootPart
--   }) -> model
local dummyHook = ServerStorage:FindFirstChild("SpawnDummy") or Instance.new("BindableFunction")
dummyHook.Name = "SpawnDummy"
dummyHook.OnInvoke = function(position, opts) return spawnDummy(position, opts) end
dummyHook.Parent = ServerStorage

---------------------------------------------------------------------------
-- [ElysiumSkills] creatures and spells fight through the same fighters:
--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n, strikes = kind, hit = body }) -> true
--     (strikes: a kind of CreatureData; "attack" then takes the name of one of its attacks. hit: as for SpawnDummy; instead of it, for a large
--     creature, bodies = { { from, to, radius } }: capsules in the axes of its root, and size = studs from the root to the farthest of them)
--   ServerStorage.CombatNPC:Invoke("attack", model, "Light")
--   ServerStorage.CombatNPC:Invoke("state", model) -> combat state
--   ServerStorage.CombatNPC:Invoke("damage", attackerChar, targetChar, amount, atk) -> HP removed
--     (spells: atk = { Tag = { MAG = 100 }, Fire = true, Poise = n }; respects dodges,
--     blocks (chip), the Gilded Path's NoPvP and dummies' provocation)
---------------------------------------------------------------------------
do
	local npcHook = ServerStorage:FindFirstChild("CombatNPC") or Instance.new("BindableFunction")
	npcHook.Name = "CombatNPC"
	npcHook.OnInvoke = function(action, a, b, c, d)
		if action == "register" then
			if not (typeof(a) == "Instance" and a:FindFirstChildOfClass("Humanoid") and a:FindFirstChild("HumanoidRootPart")) then return false end
			local f = fighters[a] or register(a, nil)
			local opts = b or {}
			f.creature = opts.creature
			f.customWeapon = opts.weapon
			f.walkSpeed = opts.walkSpeed
			f.weapon = opts.creature and "Creature" or f.weapon
			a:SetAttribute("Weapon", nil)
			if opts.creature then
				-- creatures are hit as a capsule the size of their body
				for _, n in ipairs({ "EquippedWeapon", "OffHandWeapon" }) do
					local m = a:FindFirstChild(n)
					if m then m:Destroy() end
				end
				local size = a:GetExtentsSize()
				f.hitRadius = math.max(0.8, math.min(size.X, size.Z) / 2 + 0.35)
				f.hitHalf = math.max(0.5, size.Y / 2)
				local okS, s = pcall(function() return a:GetScale() end)
				f.scale = okS and s or 1
			end
			if opts.strikes then -- [ElysiumCreatures] a creature of CreatureData: its attacks by name
				f.strikes = STRIKES.of(opts.strikes)
				f.hitBody, f.unhurt, f.noKnockdown = opts.hit, true, true
				f.hitBodies, f.size = opts.bodies, opts.size
			end
			updateSpeed(f)
			return true
		elseif action == "attack" then
			local f = fighters[a]
			if f and f.state == "idle" then attack(f, b or "Light") end
			return f and (LEGACY_STATE[f.state] or f.state) or nil
		elseif action == "state" then
			local f = fighters[a]
			return f and (LEGACY_STATE[f.state] or f.state) or nil
		elseif action == "damage" then
			local att, t = fighters[a], fighters[b]
			if not t or t.state == "dead" or t.state == "downed" or type(c) ~= "number" or c <= 0 then return 0 end
			if att and att.player and t.player and (inNoPvP(t.root.Position) or inNoPvP(att.root.Position)) then return 0 end
			local tn = now()
			if tn >= t.iStart and tn <= t.iEnd then return 0 end
			if t.provoked and att and att.player then t.provoked[att] = tn + CFG.DummyEngageTime end
			local atk = type(d) == "table" and d or {}
			local before = t.hum.Health
			if t.blocking and tn >= t.blockFrom then
				applyDamage(t, c * ACFG.Block.Chip, att, atk)
				send("Blocked", t.char, (att and att.char) or t.char, false, ACFG.Feel.HitStop.block)
			else
				applyDamage(t, c, att, atk)
				if t.state ~= "downed" and t.state ~= "dead" then
					if (atk.Poise or 0) > 0 and damagePoise(t, atk.Poise) then
						t.guardBrokenUntil = tn + ACFG.Block.GuardBreakStun
						t.poise = CFG.MaxPoise
						stun(t, ACFG.Block.GuardBreakStun, "Stunned", "guardbreak")
						send("GuardBreak", t.char)
					end
				end
				send("Hit", t.char, (att and att.char) or t.char, nil, "Light", false, { kind = "spell", reaction = "flinch", stop = 0 })
			end
			return math.max(0, before - t.hum.Health)
		end
		return nil
	end
	npcHook.Parent = ServerStorage
end

---------------------------------------------------------------------------
-- Test hook (CombatTests, Studio only): drive fighters directly.
--   ServerStorage.CombatTest:Invoke("spawn", position, { weapon, build, ping }) -> model (no AI)
--   ("attack", model, kind) -> bool   ("block", model, on)   ("dodge", model, fwd, side) -> bool
--   ("info", model) -> { state, frame, poise, resolve, health, move }
---------------------------------------------------------------------------
if RunService:IsStudio() then
	local hook = ServerStorage:FindFirstChild("CombatTest") or Instance.new("BindableFunction")
	hook.Name = "CombatTest"
	hook.OnInvoke = function(action, a, b, c)
		if action == "spawn" then
			local opts = b or {}
			local model = spawnDummy(a, { mode = "passive", weapon = opts.weapon, respawn = false, build = opts.build })
			local f = model and fighters[model]
			if f then
				f.simPing = opts.ping
				f.provoked = nil
				f.hum.DisplayName = "Test " .. tostring(opts.weapon)
			end
			return model
		end
		local f = fighters[a]
		if not f then return nil end
		if action == "attack" then
			f.heavyHeld = c == true
			return attack(f, b or "Light")
		elseif action == "release" then
			f.heavyHeld = false
		elseif action == "block" then
			f.blockHeld = b == true
			if b then blockStart(f, c == true) else blockEnd(f) end
		elseif action == "dodge" then
			return dodge(f, b or -1, c or 0)
		elseif action == "feint" then
			feint(f)
		elseif action == "set" then
			for k, v in pairs(b or {}) do f[k] = v end
		elseif action == "info" then
			return { state = f.state, frame = attackFrame(f), poise = f.poise, resolve = f.resolve, health = f.hum.Health,
				move = f.atk and f.atk.move and f.atk.move.id, chain = f.chain, blocking = f.blocking, immune = now() < f.immuneUntil }
		end
		return true
	end
	hook.Parent = ServerStorage
end
