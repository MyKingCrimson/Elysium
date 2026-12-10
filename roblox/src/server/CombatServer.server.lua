-- Elysium: Ringbearers — Milestone 1 combat prototype (server)
-- Put this Script in ServerScriptService.
-- Server-authoritative: the client only sends intents; all hits, parries,
-- poise and damage are decided here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))

local CFG = {
	MaxPoise = 100, PoiseRegen = 30, PoiseRegenDelay = 1.5,
	MaxResolve = 100, ResolveRegen = 22,
	WalkSpeed = 16, BlockWalkSpeed = 8,
	DefaultWeapon = "Sword",
	ChainReset = 1.0, ChainEndRecovery = 0.6,
	ParryWindow = 0.2, ParryPoiseDamage = 40, ParryRefund = 20, ParryStagger = 0.6, ParryLockout = 0.5,
	BlockChip = 0.2,
	HitStun = 0.35,
	DodgeIFrames = 0.3, DodgeCooldown = 1.5, DodgeCost = 20,
	FeintCost = 15, FeintWindowRatio = 0.7,
	GuardBreakStun = 1.2, GuardBreakBonus = 1.5,
	DownedTime = 20, ReviveHealthRatio = 0.3,
	RingCracks = 5,
}

local COLORS = {
	Light = Color3.fromRGB(255, 220, 60),
	Heavy = Color3.fromRGB(255, 60, 40),
	Block = Color3.fromRGB(80, 150, 255),
	Parry = Color3.fromRGB(255, 255, 255),
	Stunned = Color3.fromRGB(170, 80, 255),
	Downed = Color3.fromRGB(40, 40, 40),
	Dodge = Color3.fromRGB(120, 255, 160),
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
		iframesUntil = 0, dodgeReadyAt = 0,
		chain = 0, lastAttackAt = 0,
		poiseRegenAt = 0, guardBrokenUntil = 0,
	}
	fighters[char] = f
	char:SetAttribute("MaxPoise", CFG.MaxPoise)
	char:SetAttribute("MaxResolve", CFG.MaxResolve)
	char:SetAttribute("Poise", f.poise)
	char:SetAttribute("Resolve", f.resolve)
	char:SetAttribute("CombatState", "idle")
	f.weapon = CFG.DefaultWeapon
	giveWeapon(char, f.weapon)

	char.AncestryChanged:Connect(function(_, parent)
		if not parent then fighters[char] = nil end
	end)
	return f
end

local function setState(f, state)
	f.state = state
	f.char:SetAttribute("CombatState", state)
end

local function cancelSwing(f)
	if f.state == "windup" or f.state == "recovery" then
		remote:FireAllClients("SwingCancel", f.char)
	end
end

local function updateSpeed(f)
	if f.state == "stunned" or f.state == "downed" then
		f.hum.WalkSpeed = 0
	elseif f.blocking then
		f.hum.WalkSpeed = CFG.BlockWalkSpeed
	else
		local w = WEAPONS[f.weapon]
		f.hum.WalkSpeed = w and w.WalkSpeed or CFG.WalkSpeed
	end
end

local function stun(f, duration, kind)
	cancelSwing(f)
	f.attackToken += 1 -- cancels any wind-up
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

local function crackRing(f)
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

local function findTargets(attacker, range, cone)
	local results = {}
	local origin = attacker.root.Position
	local look = attacker.root.CFrame.LookVector
	for char, f in pairs(fighters) do
		if f ~= attacker and char.Parent and f.state ~= "dead" then
			local offset = f.root.Position - origin
			local flat = Vector3.new(offset.X, 0, offset.Z)
			if flat.Magnitude <= range and (flat.Magnitude < 1 or flat.Unit:Dot(look) > cone) then
				table.insert(results, f)
			end
		end
	end
	return results
end

local function resolveHit(attacker, kind)
	local atk = WEAPONS[attacker.weapon][kind]
	for _, target in ipairs(findTargets(attacker, atk.Range, atk.Cone)) do
		local t = now()
		if target.state == "downed" then
			if kind == "Heavy" then execute(target) end
		elseif t < target.iframesUntil then
			-- dodged
		elseif target.blocking and t - target.blockStart <= CFG.ParryWindow then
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
			if damagePoise(target, atk.Poise) then
				target.guardBrokenUntil = t + CFG.GuardBreakStun
				target.poise = CFG.MaxPoise
				stun(target, CFG.GuardBreakStun)
				remote:FireAllClients("GuardBreak", target.char)
			end
		else
			local dmg = atk.Damage
			if t < target.guardBrokenUntil then dmg *= CFG.GuardBreakBonus end
			applyDamage(target, dmg)
			if target.state ~= "downed" then
				local tw = WEAPONS[target.weapon]
				local armored = target.state == "windup" and tw and tw[target.attackKind] and tw[target.attackKind].HyperArmor
				if not armored then stun(target, CFG.HitStun) end
			end
			remote:FireAllClients("Hit", target.char)
		end
	end
end

local function attack(f, kind)
	local weapon = WEAPONS[f.weapon]
	local atk = weapon[kind]
	if f.state ~= "idle" or f.blocking then return end
	if f.resolve < atk.Cost then return end
	local t = now()
	if kind == "Light" then
		if t - f.lastAttackAt > CFG.ChainReset then f.chain = 0 end
		f.chain += 1
	else
		f.chain = 0
	end
	f.lastAttackAt = t
	f.resolve -= atk.Cost
	f.attackToken += 1
	local token = f.attackToken
	f.attackKind = kind
	f.windupStart = t
	setState(f, "windup")
	setTell(f, kind, atk.Windup)
	local recoveryTime = atk.Recovery
	if kind == "Light" and f.chain >= weapon.Chain then recoveryTime = math.max(recoveryTime, CFG.ChainEndRecovery) end
	remote:FireAllClients("Swing", f.char, f.weapon, kind, f.chain, atk.Windup, recoveryTime)

	task.delay(atk.Windup, function()
		if f.attackToken ~= token or f.state ~= "windup" then return end
		resolveHit(f, kind)
		if f.attackToken ~= token then return end -- got parried
		setState(f, "recovery")
		local recovery = recoveryTime
		if kind == "Light" and f.chain >= weapon.Chain then f.chain = 0 end
		task.delay(recovery, function()
			if f.attackToken == token and f.state == "recovery" then setState(f, "idle") end
		end)
	end)
end

local function feint(f)
	if f.state ~= "windup" or f.attackKind ~= "Light" then return end
	if now() - f.windupStart > WEAPONS[f.weapon].Light.Windup * CFG.FeintWindowRatio then return end
	if f.resolve < CFG.FeintCost then return end
	f.resolve -= CFG.FeintCost
	cancelSwing(f)
	f.attackToken += 1
	setTell(f, nil)
	setState(f, "idle")
end

local function blockStart(f)
	if f.state ~= "idle" then return end
	local t = now()
	f.blocking = true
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
	if f.state ~= "idle" and f.state ~= "recovery" then return false end
	if t < f.dodgeReadyAt or f.resolve < CFG.DodgeCost then return false end
	f.resolve -= CFG.DodgeCost
	f.dodgeReadyAt = t + CFG.DodgeCooldown
	f.iframesUntil = t + CFG.DodgeIFrames
	f.blocking = false
	setTell(f, "Dodge", CFG.DodgeIFrames)
	updateSpeed(f)
	return true
end

remote.OnServerEvent:Connect(function(player, action, arg)
	local f = player.Character and fighters[player.Character]
	if not f then return end
	if action == "Light" or action == "Heavy" then
		attack(f, action)
	elseif action == "Feint" then
		feint(f)
	elseif action == "BlockStart" then
		blockStart(f)
	elseif action == "BlockEnd" then
		blockEnd(f)
	elseif action == "Dodge" then
		if dodge(f) then remote:FireClient(player, "DodgeOk") end
	elseif action == "Equip" and typeof(arg) == "string" then
		equip(f, arg)
	end
end)

-- Resource regen
RunService.Heartbeat:Connect(function(dt)
	local t = now()
	for char, f in pairs(fighters) do
		if f.state ~= "downed" and f.state ~= "dead" then
			f.resolve = math.min(CFG.MaxResolve, f.resolve + CFG.ResolveRegen * dt)
			if not f.blocking and t >= f.poiseRegenAt then
				f.poise = math.min(CFG.MaxPoise, f.poise + CFG.PoiseRegen * dt)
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
-- Training dummy: walks to the nearest player and attacks, so parry,
-- dodge and feint can be practiced alone.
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
	model:PivotTo(CFrame.new(position))
	model.Parent = workspace
	local f = register(model, nil)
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
			for _, p in ipairs(Players:GetPlayers()) do
				local pf = p.Character and fighters[p.Character]
				if pf and pf.state ~= "dead" then
					local d = (pf.root.Position - f.root.Position).Magnitude
					if not dist or d < dist then nearest, dist = pf, d end
				end
			end
			if nearest and dist < 40 and f.state ~= "downed" and f.state ~= "stunned" then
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
							attack(f, "Light")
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
spawnDummy(base + Vector3.new(0, 3, -15))
