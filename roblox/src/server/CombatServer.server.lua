-- Elysium: Ringbearers — Milestone 1 combat prototype (server)
-- Put this Script in ServerScriptService.
-- Server-authoritative: the client only sends intents; all hits, parries,
-- poise and damage are decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
-- [ElysiumFight] limb damage and fighting styles
local LIMBS = require(game:GetService("ServerScriptService"):WaitForChild("LimbService"))
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))
-- the held weapon as fought in the fighter's chosen style (FightStyle attribute)
local function styledWeapon(f)
	return STYLES.resolve(f.weapon, f.char:GetAttribute("FightStyle")) or WEAPONS[f.weapon]
end

local CFG = {
	MaxPoise = 100, PoiseRegen = 30, PoiseRegenDelay = 1.5,
	MaxResolve = 100, ResolveRegen = 22,
	WalkSpeed = 16, BlockWalkSpeed = 8, SprintBonus = 9,
	DefaultWeapon = "Sword",
	ChainReset = 0.7, ChainEndRecovery = 0.6,
	ParryWindow = 0.2, ParryPoiseDamage = 40, ParryRefund = 20, ParryStagger = 0.6, ParryLockout = 0.5,
	BlockChip = 0.2,
	HitStun = 0.35,
	DodgeIFrames = 0.3, DodgeCooldown = 1.5, DodgeCost = 20,
	FeintCost = 15, FeintWindowRatio = 0.7,
	CancelCost = 10, -- extra resolve to dash- or jump-cancel a wind-up or recovery
	DummyEngageTime = 20, -- a training dummy fights back this long after you last swing at it
	DummyLeash = 40, -- and gives up once you are this far away
	GuardBreakStun = 1.2, GuardBreakBonus = 1.5,
	DownedTime = 20, ReviveHealthRatio = 0.3,
	RingCracks = 5,
}

local COLORS = {
	-- an effect's hue says what it is (design system, "Effects"): pale ink is
	-- physical force, alarm is danger, wine is blood
	Light = Theme.Color.Ink,
	Heavy = Theme.Color.Alarm,
	Block = Theme.Color.InkSoft,
	Parry = Theme.Color.Ink,
	Stunned = Theme.Color.WineSoft,
	Downed = Theme.Color.Bg,
	Dodge = Theme.Color.InkFaint,
}

local remote = ReplicatedStorage:FindFirstChild("CombatRemote")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "CombatRemote"
	remote.Parent = ReplicatedStorage
end

-- [character Model] = state table
local fighters = {}

local function now() return os.clock() end

local function setTell(f, kind, duration)
	local hl = f.highlight
	if not hl then return end
	if kind then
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

local function flash(f, kind)
	setTell(f, kind, 0.15)
end

-- Grip sits in the palm; the weapon's +Y (blade) points forward out of the fist.
local GRIP_OFFSET = CFrame.new(0, -0.25, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

local function giveWeapon(char, name)
	local old = char:FindFirstChild("EquippedWeapon")
	if old then old:Destroy() end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local folder = ReplicatedStorage:FindFirstChild("Weapons")
	local template = folder and folder:FindFirstChild(name)
	if WEAPONS[name] and WEAPONS[name].NoModel then
		-- bare hands: nothing to hold
		char:SetAttribute("Weapon", name)
		return
	end
	if not (hand and template) then return end
	local model = template:Clone()
	model.Name = "EquippedWeapon"
	model:SetAttribute("WeaponName", name)
	local grip = model.PrimaryPart or model:FindFirstChild("Grip")
	model:PivotTo(hand.CFrame * GRIP_OFFSET)
	local weld = Instance.new("Weld")
	weld.Name = "GripWeld"
	weld.Part0 = hand
	weld.Part1 = grip
	weld.C0 = GRIP_OFFSET
	weld.Parent = grip
	model.Parent = char
	char:SetAttribute("Weapon", name)
end

local updateSpeed -- defined below
local crackRing -- defined below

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
		state = "idle", -- idle | windup | recovery | stunned | downed
		attackToken = 0, tellToken = 0,
		attackKind = nil, windupStart = 0,
		blocking = false, blockStart = 0, parryLockUntil = 0,
		iframesUntil = 0, dodgeReadyAt = 0, sprinting = false,
		chain = 0, lastAttackAt = 0,
		poiseRegenAt = 0, guardBrokenUntil = 0,
	}
	fighters[char] = f
	LIMBS.track(char) -- [ElysiumFight]
	-- any death that is not an execution (a fall, drowning, a trap, a reset)
	-- still cracks the ring; executions crack it in execute()
	hum.Died:Connect(function()
		if f.state ~= "dead" then
			f.attackToken += 1
			f.state = "dead"
			char:SetAttribute("CombatState", "dead")
			crackRing(f)
		end
	end)
	char:SetAttribute("MaxPoise", CFG.MaxPoise)
	char:SetAttribute("MaxResolve", CFG.MaxResolve)
	char:SetAttribute("Poise", f.poise)
	char:SetAttribute("Resolve", f.resolve)
	char:SetAttribute("CombatState", "idle")
	f.weapon = CFG.DefaultWeapon
	giveWeapon(char, f.weapon)

	char:GetAttributeChangedSignal("CarrySlow"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("MoveMul"):Connect(function() updateSpeed(f) end) -- [ElysiumFight]
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then fighters[char] = nil end
	end)
	return f
end

local function setState(f, state)
	f.state = state
	f.char:SetAttribute("CombatState", state)
	if state ~= "idle" and f.sprinting then
		f.sprinting = false
		f.char:SetAttribute("Sprinting", false)
	end
end

local function cancelSwing(f)
	if f.state == "windup" or f.state == "recovery" then
		remote:FireAllClients("SwingCancel", f.char)
	end
end

function updateSpeed(f)
	if f.state == "stunned" or f.state == "downed" then
		f.hum.WalkSpeed = 0
	elseif f.blocking then
		f.hum.WalkSpeed = CFG.BlockWalkSpeed
	else
		local w = WEAPONS[f.weapon]
		f.hum.WalkSpeed = math.max(4, (w and w.WalkSpeed or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1) -- [ElysiumFight] hurt legs
			+ ((f.sprinting and f.state == "idle" and not f.char:GetAttribute("NoSprint")) and CFG.SprintBonus or 0)
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
	end
end

local function stun(f, duration, kind)
	cancelSwing(f)
	f.attackToken += 1 -- cancels any wind-up
	f.chain = 0
	f.buffered = nil
	f.blocking = false
	setState(f, "stunned")
	setTell(f, kind or "Stunned", duration)
	updateSpeed(f)
	local token = f.attackToken
	task.delay(duration, function()
		if f.attackToken == token and f.state == "stunned" then
			setState(f, "idle")
			updateSpeed(f)
		end
	end)
end

local function down(f)
	cancelSwing(f)
	f.attackToken += 1
	f.blocking = false
	f.hum.Health = 1
	setState(f, "downed")
	setTell(f, "Downed")
	updateSpeed(f)
	f.hum.PlatformStand = true
	local token = f.attackToken
	task.delay(CFG.DownedTime, function()
		if f.attackToken == token and f.state == "downed" and f.char.Parent then
			f.hum.PlatformStand = false
			f.hum.Health = f.hum.MaxHealth * CFG.ReviveHealthRatio
			f.poise = CFG.MaxPoise
			setState(f, "idle")
			setTell(f, nil)
			updateSpeed(f)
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
	f.attackToken += 1
	setState(f, "dead")
	crackRing(f)
	f.hum.Health = 0
end

local function applyDamage(target, amount)
	if target.hum.Health - amount <= 0 then
		down(target)
	else
		target.hum:TakeDamage(amount)
	end
end

local function damagePoise(f, amount)
	f.poise = math.max(0, f.poise - amount)
	f.poiseRegenAt = now() + CFG.PoiseRegenDelay
	return f.poise <= 0
end

-- [ElysiumFight] no player-vs-player hits inside parts tagged NoPvP (the Gilded Path);
-- dummies and mobs can still be hit there
local CollectionService = game:GetService("CollectionService")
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

local function findTargets(attacker, range, cone)
	local results = {}
	local origin = attacker.root.Position
	local look = attacker.root.CFrame.LookVector
	for char, f in pairs(fighters) do
		if f ~= attacker and char.Parent and f.state ~= "dead"
			and not (f.player and attacker.player and (inNoPvP(f.root.Position) or inNoPvP(attacker.root.Position))) then -- [ElysiumFight]
			local offset = f.root.Position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= range and (flat.Magnitude < 1 or flat.Unit:Dot(look) > cone) then
				table.insert(results, f)
			end
		end
	end
	return results
end

-- The last hit of a light chain is the finisher: Light values with the
-- weapon's Finisher values on top.
local function getAttack(weapon, kind, finisher)
	local atk = weapon[kind]
	if not (finisher and weapon.Finisher) then return atk end
	local merged = table.clone(atk)
	for k, v in pairs(weapon.Finisher) do merged[k] = v end
	merged.Finisher = true
	return merged
end

-- Pushes a fighter away from the attacker. Players own their character's
-- physics, so their client applies the push; the server pushes NPCs.
local function knockback(attacker, target, atk)
	local offset = target.root.Position - attacker.root.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local dir = flat.Magnitude > 0.1 and flat.Unit or attacker.root.CFrame.LookVector
	local vel = dir * atk.Knockback + Vector3.new(0, atk.Lift, 0)
	if target.player then
		remote:FireClient(target.player, "Knockback", vel)
	else
		local root = target.root
		local start = now()
		local first = true
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if now() - start > 0.18 or not root.Parent then
				conn:Disconnect()
				return
			end
			local y = first and vel.Y or root.AssemblyLinearVelocity.Y
			first = false
			root.AssemblyLinearVelocity = Vector3.new(vel.X, y, vel.Z)
		end)
	end
	remote:FireAllClients("Pushed", target.char, attacker.char)
end

local function resolveHit(attacker, kind, atk)
	for _, target in ipairs(findTargets(attacker, atk.Range, atk.Cone)) do
		local t = now()
		-- swinging at a training dummy (hit, blocked or dodged) makes it fight back
		if target.provoked and attacker.player then
			target.provoked[attacker] = t + CFG.DummyEngageTime
		end
		if target.state == "downed" then
			if kind == "Heavy" then execute(target) end
		elseif t < target.iframesUntil then
			-- dodged
		elseif target.blocking and t - target.blockStart <= (WEAPONS[target.weapon].ParryWindow or CFG.ParryWindow) then
			-- PARRY
			flash(target, "Parry")
			target.poise = math.min(CFG.MaxPoise, target.poise + CFG.ParryRefund)
			target.blocking = false
			if damagePoise(attacker, CFG.ParryPoiseDamage) then
				attacker.guardBrokenUntil = t + CFG.GuardBreakStun
				attacker.poise = CFG.MaxPoise
				stun(attacker, CFG.GuardBreakStun)
			else
				stun(attacker, CFG.ParryStagger)
			end
			remote:FireAllClients("Parry", target.char, attacker.char)
			return -- a parry stops the swing
		elseif target.blocking then
			applyDamage(target, atk.Damage * CFG.BlockChip)
			LIMBS.hit(target.char, attacker.char, atk, kind, attacker.chain, true) -- [ElysiumFight]
			remote:FireAllClients("Blocked", target.char, attacker.char)
			if damagePoise(target, atk.Poise) then
				target.guardBrokenUntil = t + CFG.GuardBreakStun
				target.poise = CFG.MaxPoise
				stun(target, CFG.GuardBreakStun)
				remote:FireAllClients("GuardBreak", target.char)
			end
			-- a blocked finisher still shoves the defender out of range
			if atk.Finisher and target.state ~= "downed" then knockback(attacker, target, atk) end
		else
			local dmg = atk.Damage
			if t < target.guardBrokenUntil then dmg *= CFG.GuardBreakBonus end
			applyDamage(target, dmg)
			local limbRegion = LIMBS.hit(target.char, attacker.char, atk, kind, attacker.chain, false) -- [ElysiumFight]
			if target.state ~= "downed" then
				if atk.Finisher then
					-- the finisher breaks hyper armor and sends the target flying
					stun(target, atk.Stun)
					knockback(attacker, target, atk)
				else
					local tw = WEAPONS[target.weapon]
					local armored = target.state == "windup" and tw and tw[target.attackKind] and tw[target.attackKind].HyperArmor
					if not armored then stun(target, CFG.HitStun * (target.char:GetAttribute("StunMul") or 1)) end -- [ElysiumFight]
				end
			end
			remote:FireAllClients("Hit", target.char, attacker.char, limbRegion, kind, atk.Finisher == true) -- [ElysiumFight]
		end
	end
end

local attack
function attack(f, kind)
	local weapon = styledWeapon(f) -- [ElysiumFight] fighting style
	if (f.state == "windup" or f.state == "recovery") and f.player then
		-- buffer a click made during a swing so combos flow without perfect timing
		f.buffered, f.bufferedAt = kind, now()
		return
	end
	if f.state ~= "idle" or f.blocking then return end
	if f.resolve < weapon[kind].Cost then return end
	local t = now()
	if kind == "Light" then
		-- the next light must come soon after the last one recovers
		if t > (f.chainExpires or 0) then f.chain = 0 end
		f.chain += 1
	else
		f.chain = 0
	end
	local finisher = kind == "Light" and f.chain >= weapon.Chain
	local atk = LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher)) -- [ElysiumFight] hurt arms
	f.lastAttackAt = t
	f.resolve -= atk.Cost
	f.attackToken += 1
	local token = f.attackToken
	f.attackKind = kind
	f.windupStart = t
	setState(f, "windup")
	setTell(f, kind, atk.Windup)
	local recoveryTime = atk.Recovery
	if finisher then recoveryTime = math.max(recoveryTime, CFG.ChainEndRecovery) end
	remote:FireAllClients("Swing", f.char, f.weapon, kind, f.chain, atk.Windup, recoveryTime)

	task.delay(atk.Windup, function()
		if f.attackToken ~= token or f.state ~= "windup" then return end
		resolveHit(f, kind, atk)
		if f.attackToken ~= token then return end -- got parried
		setState(f, "recovery")
		local recovery = recoveryTime
		if finisher then f.chain = 0 end
		task.delay(recovery, function()
			if f.attackToken == token and f.state == "recovery" then
				setState(f, "idle")
				f.chainExpires = now() + CFG.ChainReset
				local buffered = f.buffered
				f.buffered = nil
				if buffered and now() - f.bufferedAt < 0.8 then attack(f, buffered) end
			end
		end)
	end)
end

local function feint(f)
	if f.state ~= "windup" or f.attackKind ~= "Light" then return end
	if f.chain >= styledWeapon(f).Chain then return end -- the finisher cannot be feinted
	if now() - f.windupStart > styledWeapon(f).Light.Windup * CFG.FeintWindowRatio then return end
	if f.resolve < CFG.FeintCost then return end
	f.resolve -= CFG.FeintCost
	cancelSwing(f)
	f.buffered = nil
	f.attackToken += 1
	setTell(f, nil)
	setState(f, "idle")
end

-- Dash- or jump-cancel: drop a wind-up or recovery straight into movement.
-- The finisher's wind-up is committed, like with feints.
local function cancelAttack(f)
	if f.state == "windup" then
		if f.attackKind == "Light" and f.chain >= styledWeapon(f).Chain then return false end
	elseif f.state ~= "recovery" then
		return false
	end
	if f.resolve < CFG.CancelCost then return false end
	f.resolve -= CFG.CancelCost
	cancelSwing(f)
	f.buffered = nil
	f.attackToken += 1
	setTell(f, nil)
	setState(f, "idle")
	f.chainExpires = now() + CFG.ChainReset
	return true
end

local function blockStart(f)
	if f.state ~= "idle" then return end
	local t = now()
	f.blocking = true
	if f.sprinting then
		f.sprinting = false
		f.char:SetAttribute("Sprinting", false)
	end
	-- spamming block does not give fresh parry windows
	f.blockStart = (t >= f.parryLockUntil) and t or -math.huge
	f.parryLockUntil = t + CFG.ParryLockout
	setTell(f, "Block")
	updateSpeed(f)
end

local function blockEnd(f)
	if not f.blocking then return end
	f.blocking = false
	setTell(f, nil)
	updateSpeed(f)
end

local function equip(f, name)
	if not WEAPONS[name] or f.state ~= "idle" or f.blocking or name == f.weapon then return end
	f.weapon = name
	f.chain = 0
	giveWeapon(f.char, name)
	updateSpeed(f)
	remote:FireAllClients("Equip", f.char, name)
end

local function dodge(f)
	local t = now()
	if t < f.dodgeReadyAt then return false end
	local cancelling = f.state == "windup" or f.state == "recovery"
	if f.state ~= "idle" and not cancelling then return false end
	if f.resolve < CFG.DodgeCost + (cancelling and CFG.CancelCost or 0) then return false end
	if cancelling and not cancelAttack(f) then return false end
	f.resolve -= CFG.DodgeCost
	f.dodgeReadyAt = t + CFG.DodgeCooldown
	f.iframesUntil = t + CFG.DodgeIFrames
	f.blocking = false
	setTell(f, "Dodge", CFG.DodgeIFrames)
	updateSpeed(f)
	remote:FireAllClients("Dash", f.char)
	return true
end

remote.OnServerEvent:Connect(function(player, action, arg)
	local f = player.Character and fighters[player.Character]
	if not f then return end
	if action == "Light" or action == "Heavy" then
		attack(f, action)
	elseif action == "Feint" then
		feint(f)
	elseif action == "JumpCancel" then
		cancelAttack(f)
	elseif action == "BlockStart" then
		blockStart(f)
	elseif action == "BlockEnd" then
		blockEnd(f)
	elseif action == "Dodge" then
		if dodge(f) then remote:FireClient(player, "DodgeOk") end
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
end)

-- Hook for GameServer's inventory: ServerStorage.CombatEquip:Invoke(character, weaponName)
-- returns true once that character holds the weapon.
local equipHook = game:GetService("ServerStorage"):FindFirstChild("CombatEquip") or Instance.new("BindableFunction")
equipHook.Name = "CombatEquip"
-- A swap asked for mid-swing, while blocking or while staggered is held
-- for up to EQUIP_BUFFER seconds and made as soon as the fighter is free,
-- instead of being dropped. A newer request replaces an older one.
local EQUIP_BUFFER = 1.5
equipHook.OnInvoke = function(char, name)
	local f = fighters[char]
	if not f or not WEAPONS[name] then return false end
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
equipHook.Parent = game:GetService("ServerStorage")

-- Resource regen
RunService.Heartbeat:Connect(function(dt)
	local t = now()
	for char, f in pairs(fighters) do
		if f.state ~= "downed" and f.state ~= "dead" then
			f.resolve = math.min(CFG.MaxResolve, f.resolve + CFG.ResolveRegen * (char:GetAttribute("ResolveRegenMul") or 1) * dt) -- [ElysiumFight]
			if not f.blocking and t >= f.poiseRegenAt then
				f.poise = math.min(CFG.MaxPoise, f.poise + CFG.PoiseRegen * (char:GetAttribute("PoiseRegenMul") or 1) * dt) -- [ElysiumFight]
			end
		end
		local p, r = math.floor(f.poise), math.floor(f.resolve)
		if char:GetAttribute("Poise") ~= p then char:SetAttribute("Poise", p) end
		if char:GetAttribute("Resolve") ~= r then char:SetAttribute("Resolve", r) end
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
-- Training dummy: stands at its post until a player swings at it, then
-- walks to that player and attacks, so parry, dodge and feint can be
-- practiced alone. It drops the fight after CFG.DummyEngageTime seconds
-- without being swung at, or when the player leaves CFG.DummyLeash studs.
---------------------------------------------------------------------------
local dummyWeaponIndex = 0
local function spawnDummy(position)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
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
	pcall(function() f.root:SetNetworkOwner(nil) end)
	dummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1
	f.weapon = WEAPONS.Order[dummyWeaponIndex]
	giveWeapon(model, f.weapon)
	updateSpeed(f)
	f.hum.DisplayName = "Training Dummy (" .. f.weapon .. ")"

	f.hum.Died:Connect(function()
		task.wait(3)
		model:Destroy()
		spawnDummy(position)
	end)

	task.spawn(function()
		while model.Parent and f.state ~= "dead" do
			task.wait(0.25)
			local nearest, dist
			local t = now()
			for pf, untilT in pairs(f.provoked) do
				local alive = pf.char.Parent and pf.state ~= "dead"
				local d = alive and (pf.root.Position - f.root.Position).Magnitude
				if not alive or t > untilT or d > CFG.DummyLeash then
					f.provoked[pf] = nil
				elseif not dist or d < dist then
					nearest, dist = pf, d
				end
			end
			if not nearest then
				-- nobody engaged: walk back to the post and wait
				local off = f.root.Position - position
				if Vector3.new(off.X, 0, off.Z).Magnitude > 3 then
					f.hum:MoveTo(position)
				end
			end
			if nearest and dist < CFG.DummyLeash and f.state ~= "downed" and f.state ~= "stunned" then
				local target = nearest.root.Position
				f.root.CFrame = CFrame.lookAt(f.root.Position, Vector3.new(target.X, f.root.Position.Y, target.Z))
				local reach = math.max(4, WEAPONS[f.weapon].Light.Range - 1.5)
				if dist > reach then
					f.hum:MoveTo(target)
				else
					f.hum:MoveTo(f.root.Position)
					if f.state == "idle" then
						local roll = math.random()
						if roll < 0.2 then
							attack(f, "Heavy")
						elseif roll < 0.7 then
							-- a light combo: sometimes one hit, sometimes the full chain
							local hits = math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
							for _ = 1, hits do
								attack(f, "Light")
								if f.state ~= "windup" then break end
								repeat task.wait(0.05) until f.state ~= "windup" and f.state ~= "recovery"
								if f.state ~= "idle" or not model.Parent then break end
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
end

local spawnPoint = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
local base = spawnPoint and spawnPoint.Position or Vector3.new(0, 5, 0)
spawnDummy(base + Vector3.new(0, 3, -25))
