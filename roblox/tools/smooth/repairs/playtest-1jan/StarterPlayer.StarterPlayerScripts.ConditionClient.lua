-- Elysium: Ringbearers — hit reactions, hurt animation and perception (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "ConditionClient".
--
-- For every character near the camera:
--   * hit reactions: a flinch shaped by the body region hit and the side the
--     blow came from, bigger for heavies and finishers, small through hyper
--     armor; recoil when parried, a beat when parrying, the arms giving when a
--     hit is blocked, a big stagger on a guard break, a fold when knocked back,
--     and a jolt when a limb breaks
--   * low-health idle: below 30% health the body hunches, the head drops,
--     breathing gets heavy and the free hand clutches the worst wound
--   * limps on hurt legs, broken arms hanging, a concussed sway
-- For your own character (perception, from the limb attributes LimbService sets):
--   * vision: the edges darken and blur as the eyes are hurt
--   * hearing: world sounds muffle (a SoundGroup with an equalizer), and you
--     sense enemies moving or attacking outside your view later and closer
--     (gilt markers at the screen edge, pointing where the noise is)
--   * low health: a red heartbeat pulse at the screen edges
--   * a call-out when one of your limbs breaks
-- Poses come from ReplicatedStorage.HitReactions and are written through
-- ReplicatedStorage.CharacterLayers, which CombatClient applies each frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local REACT = require(ReplicatedStorage:WaitForChild("HitReactions"))
local LIMB = require(ReplicatedStorage:WaitForChild("LimbData"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local remote = ReplicatedStorage:WaitForChild("CombatRemote")
local player = Players.LocalPlayer
local C = UI.Color

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	AnimateRange = 160, -- studs from the camera; further characters are left alone
	ScanEvery = 0.5, -- seconds between looking for new characters
	WeightRate = 6, -- how fast hurt poses fade in and out
	-- perception
	HearRange = 55, -- studs you sense noise outside your view at full hearing
	SprintLoud = 1.6, -- sprinting and attacking carry further
	AttackLoud = 1.8,
	MoveSpeedMin = 4, -- slower than this makes no noise
	MarkerRadius = Vector2.new(0.36, 0.34), -- share of the screen the markers circle at
	MaxMarkers = 8,
	VisionBlur = 10, -- blur at zero vision
	VisionDark = 0.85, -- edge darkness at zero vision
	VisionDesat = 0.55,
	MuffleHigh = -42, -- equalizer dB at zero hearing
	MuffleMid = -14,
	MuffleVolume = 0.35, -- world volume at zero hearing
	HeartbeatSlow = 1.05, -- seconds per beat at the low-health line...
	HeartbeatFast = 0.55, -- ...and near death
	ConcussionRoll = 2.4, -- camera roll in degrees when concussed
	CalloutTime = 2.6,
}

local showCallout -- defined with the perception UI below
local function approach(cur, target, rate, dt) return cur + (target - cur) * (1 - math.exp(-rate * dt)) end

---------------------------------------------------------------------------
-- Tracked characters
---------------------------------------------------------------------------
local chars = {} -- [model] = { reactions = {}, w = {...}, phase = 0, lastSpeed = 0 }

local function info(model)
	local i = chars[model]
	if not i then
		i = { reactions = {}, low = 0, clutch = 0, limpL = 0, limpR = 0, brokenL = 0, brokenR = 0, conc = 0, phase = 0, t = 0 }
		chars[model] = i
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				chars[model] = nil
				LAYERS.clear(model)
			end
		end)
		-- a limb that breaks jolts the body (every client sees the attribute)
		model.AttributeChanged:Connect(function(name)
			if name:sub(1, 11) == "LimbBroken_" and model:GetAttribute(name) == true then
				local region = name:sub(12)
				table.insert(i.reactions, { def = REACT.Event.Broke, t0 = os.clock(), scale = 1, mirror = false })
				if model == player.Character then
					showCallout(("Your %s is broken."):format(string.lower(LIMB.Names[region] or region)))
				end
			end
		end)
	end
	return i
end

local function isCharacter(m)
	return m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and m:FindFirstChild("UpperTorso") and m:FindFirstChild("HumanoidRootPart")
end

task.spawn(function()
	while true do
		for _, m in ipairs(workspace:GetChildren()) do
			if not chars[m] and isCharacter(m) then info(m) end
		end
		task.wait(CFG.ScanEvery)
	end
end)

---------------------------------------------------------------------------
-- Reactions
---------------------------------------------------------------------------
-- side: +1 when `from` stands on the target's right, -1 left
local function sideOf(target, from)
	local tr = target and target:FindFirstChild("HumanoidRootPart")
	local fr = typeof(from) == "Instance" and from:FindFirstChild("HumanoidRootPart")
	if not (tr and fr) then return 1 end
	return tr.CFrame:PointToObjectSpace(fr.Position).X >= 0 and 1 or -1
end

local function react(target, def, scale, mirror)
	if not (typeof(target) == "Instance" and target.Parent and def) then return end
	local i = info(target)
	-- a new flinch replaces older ones of the same kind so they don't stack up wildly
	for k = #i.reactions, 1, -1 do
		if i.reactions[k].def == def then table.remove(i.reactions, k) end
	end
	table.insert(i.reactions, { def = def, t0 = os.clock(), scale = scale or 1, mirror = mirror })
	if #i.reactions > 4 then table.remove(i.reactions, 1) end
end

remote.OnClientEvent:Connect(function(event, a, b, region, kind, finisher)
	if event == "Hit" then
		-- a = target, b = attacker, region = body region (LimbService)
		local def = REACT.Region[region or "Torso"] or REACT.Region.Torso
		local scale = (finisher or kind == "Heavy") and REACT.CFG.HeavyScale or 1
		if typeof(a) == "Instance" and a:GetAttribute("CombatState") == "windup" then
			scale *= REACT.CFG.ArmoredScale -- hyper armor: it barely moves them
		end
		react(a, def, scale, def.mirror and sideOf(a, b) < 0)
	elseif event == "Blocked" then
		react(a, REACT.Event.Blocked, 1, false)
	elseif event == "Parry" then
		-- a parried b
		react(a, REACT.Event.Parry, 1, false)
		react(b, REACT.Event.Parried, 1, false)
	elseif event == "GuardBreak" then
		react(a, REACT.Event.GuardBreak, 1, false)
	elseif event == "Pushed" then
		react(a, REACT.Event.Pushed, 1, false)
	end
end)

-- 0..1(+overshoot) envelope of a reaction at time t since it started
local function envelope(def, t)
	local a, h, d = def.attack or 0.05, def.hold or 0, def.decay or 0.35
	if t < a then return math.sin(t / a * math.pi / 2) end
	t -= a
	if t < h then return 1 end
	t -= h
	if t >= d then return nil end
	local u = t / d
	local fall = 1 - u * u * (3 - 2 * u)
	return fall - REACT.CFG.Overshoot * math.sin(u * math.pi) * u
end

local function addPose(dst, pose, w, mirror)
	if w == 0 or not pose then return end
	for key, v in pairs(pose) do
		local p = dst[key]
		if not p then p = { 0, 0, 0 } dst[key] = p end
		p[1] += v[1] * w
		p[2] += (mirror and -v[2] or v[2]) * w
		p[3] += (mirror and -v[3] or v[3]) * w
	end
end

---------------------------------------------------------------------------
-- Per-frame: build each character's layers
---------------------------------------------------------------------------
local function legRatio(m, id)
	local hp = m:GetAttribute("Limb_" .. id)
	if hp == nil then return 1, false end
	return hp / LIMB.CFG.MaxHP, m:GetAttribute("LimbBroken_" .. id) == true
end

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local now = os.clock()
	for m, i in pairs(chars) do
		local hum = m:FindFirstChildOfClass("Humanoid")
		local root = m:FindFirstChild("HumanoidRootPart")
		if not (hum and root) then continue end
		if hum.Health <= 0 or (root.Position - camPos).Magnitude > CFG.AnimateRange then
			if LAYERS.peek(m) then LAYERS.clear(m) end
			continue
		end
		local s = LAYERS.get(m)
		local add, over, overW = {}, {}, {}
		local drop = 0
		i.t += dt

		-- 1. reactions
		for k = #i.reactions, 1, -1 do
			local r = i.reactions[k]
			local e = envelope(r.def, now - r.t0)
			if not e then
				table.remove(i.reactions, k)
			else
				addPose(add, r.def.pose, e * r.scale, r.mirror)
				drop += (r.def.drop or 0) * math.max(e, 0) * r.scale
			end
		end

		-- 2. state of the body
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local still = 1 - math.clamp(speed / 8, 0, 1)
		local state = m:GetAttribute("CombatState") or "idle"
		local swinging = state == "windup" or state == "recovery"
		local w = WEAPONS[m:GetAttribute("Weapon") or ""]
		local leftFree = not (w and w.TwoHanded)
		local ratio = hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 1
		if state == "downed" then ratio = 1 end -- the downed pose is its own thing

		-- 3. low-health idle
		local lowT = math.clamp((REACT.CFG.LowHealth - ratio) / REACT.CFG.LowHealth, 0, 1)
		lowT = lowT > 0 and (0.45 + 0.55 * lowT) or 0
		i.low = approach(i.low, lowT, CFG.WeightRate * 0.5, dt)
		if i.low > 0.01 then
			local k = i.low * (0.45 + 0.55 * still) * (swinging and 0.35 or 1)
			addPose(add, REACT.LowHealthAdd, k, false)
			-- heavy breathing: faster and deeper the worse it gets
			local rate = REACT.CFG.BreathRate + (REACT.CFG.HurtBreathRate - REACT.CFG.BreathRate) * i.low
			i.breath = ((i.breath or 0) + dt * rate) % 1
			addPose(add, REACT.Breath, math.sin(i.breath * math.pi * 2) * (0.6 + 1.4 * i.low), false)
			-- near death: the body sways as if about to fall
			if ratio < REACT.CFG.CriticalHealth then
				local sway = math.sin(i.t * 0.9) * 4 * i.low * still
				addPose(add, { R = { 0, 0, 1 }, W = { 0, 0, -0.6 } }, sway, false)
			end
		end
		-- the free hand clutches the worst wound while standing hurt
		local clutchT = (i.low > 0.2 and leftFree and not swinging and state ~= "stunned") and (i.low * still) or 0
		i.clutch = approach(i.clutch, clutchT, CFG.WeightRate, dt)
		if i.clutch > 0.01 then
			local worst = LIMB.worst(m) or "Torso"
			local pose = REACT.Clutch[worst] or REACT.Clutch.Torso
			for key, p in pairs(pose) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.clutch * 0.85)
			end
		end

		-- 4. broken arms hang
		local _, lb = legRatio(m, "LeftArm")
		local _, rb = legRatio(m, "RightArm")
		i.brokenL = approach(i.brokenL, (lb and leftFree) and REACT.BrokenArmWeight or 0, CFG.WeightRate, dt)
		i.brokenR = approach(i.brokenR, (rb and not swinging and state == "idle") and REACT.BrokenWeaponArmWeight or 0, CFG.WeightRate, dt)
		if i.brokenL > 0.01 then
			for key, p in pairs(REACT.BrokenArm.LeftArm) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.brokenL)
			end
		end
		if i.brokenR > 0.01 then
			for key, p in pairs(REACT.BrokenArm.RightArm) do
				over[key] = p
				overW[key] = math.max(overW[key] or 0, i.brokenR)
			end
		end

		-- 5. limp on a hurt leg: the hips dip and roll toward it on its step
		local function limpSev(id)
			local r, b = legRatio(m, id)
			if b then return 1 end
			return math.clamp((REACT.CFG.LimpFrom - r) / REACT.CFG.LimpFrom, 0, 1) * 0.8
		end
		i.limpL = approach(i.limpL, limpSev("LeftLeg"), CFG.WeightRate, dt)
		i.limpR = approach(i.limpR, limpSev("RightLeg"), CFG.WeightRate, dt)
		local moving = 1 - still
		if (i.limpL > 0.01 or i.limpR > 0.01) and moving > 0.05 then
			local L = REACT.Limp
			i.phase = (i.phase + speed * dt / L.stride) % (math.pi * 2)
			local stepR = math.max(0, math.sin(i.phase)) -- weight on the right foot
			local stepL = math.max(0, -math.sin(i.phase))
			local dipR, dipL = stepR * i.limpR, stepL * i.limpL
			drop += (dipR + dipL) * L.drop * moving
			addPose(add, { R = { 0, 0, L.roll }, W = { 0, 0, -L.lean } }, (dipR - dipL) * moving, false)
			addPose(add, { RK = { -L.hurtKnee, 0, 0 } }, dipR * moving, false)
			addPose(add, { LK = { -L.hurtKnee, 0, 0 } }, dipL * moving, false)
		end

		-- 6. concussion sway
		i.conc = approach(i.conc, m:GetAttribute("Concussed") and 1 or 0, 2, dt)
		if i.conc > 0.01 then
			local c = REACT.Concussion
			local t = i.t * c.rate * math.pi * 2
			addPose(add, { N = { c.N[1] * math.sin(t * 0.7), c.N[2] * math.sin(t), c.N[3] * math.cos(t * 0.8) },
				W = { c.W[1] * math.sin(t * 0.6), c.W[2] * math.cos(t * 0.9), c.W[3] * math.sin(t * 0.5) } }, i.conc, false)
		end

		s.add, s.over, s.overW, s.drop = add, over, overW, drop
	end
end)

---------------------------------------------------------------------------
-- Perception: your own character
---------------------------------------------------------------------------
local root = UI.screen("ElysiumCondition", 4)
root.Active = false

-- screen-edge gradients: one dark set (vision), one red set (low health)
local function edges(color)
	local set = {}
	for _, e in ipairs({
		{ UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.3, 0), 90 },
		{ UDim2.new(0, 0, 0.7, 0), UDim2.new(1, 0, 0.3, 0), -90 },
		{ UDim2.new(0, 0, 0, 0), UDim2.new(0.25, 0, 1, 0), 0 },
		{ UDim2.new(0.75, 0, 0, 0), UDim2.new(0.25, 0, 1, 0), 180 },
	}) do
		local f = UI.new("Frame", {
			Position = e[1], Size = e[2], BackgroundColor3 = color, BackgroundTransparency = 1,
			BorderSizePixel = 0, Active = false, Parent = root,
		})
		UI.new("UIGradient", {
			Rotation = e[3],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Parent = f,
		})
		table.insert(set, f)
	end
	return set
end
local darkEdges = edges(C.Black)
local redEdges = edges(Color3.fromHex("#4A1616")) -- wax-d: blood at the edge of sight
local function setEdges(set, alpha)
	for _, f in ipairs(set) do f.BackgroundTransparency = 1 - math.clamp(alpha, 0, 1) end
end

local blur = Lighting:FindFirstChild("ConditionBlur") or Instance.new("BlurEffect")
blur.Name = "ConditionBlur"
blur.Size = 0
blur.Parent = Lighting
local cc = Lighting:FindFirstChild("ConditionColor") or Instance.new("ColorCorrectionEffect")
cc.Name = "ConditionColor"
cc.Parent = Lighting

-- hearing: world sounds go through a muffling group
local group = SoundService:FindFirstChild("PerceptionWorld") or Instance.new("SoundGroup")
group.Name = "PerceptionWorld"
group.Parent = SoundService
local eq = group:FindFirstChildOfClass("EqualizerSoundEffect") or Instance.new("EqualizerSoundEffect")
eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0
eq.Parent = group
local function adopt(d)
	if d:IsA("Sound") and d.SoundGroup == nil then d.SoundGroup = group end
end
for _, d in ipairs(workspace:GetDescendants()) do adopt(d) end
require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals")).now("Sound", adopt)

-- noise markers at the screen edge: pale ink for a sound, alarm for a wind-up
local markers = {}
for k = 1, CFG.MaxMarkers do
	local d = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), Rotation = 45,
		BackgroundColor3 = C.Ink, BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, Parent = root,
	})
	UI.stroke(d, C.Black, 1, 0.4)
	local tail = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 18), BackgroundColor3 = C.InkSoft,
		BorderSizePixel = 0, BackgroundTransparency = 1, Visible = false, Parent = root,
	})
	markers[k] = { dot = d, tail = tail }
end

-- call-out when a limb breaks
local callout = UI.text("Heading", "", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(700, 34),
	TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Danger, TextStrokeTransparency = 0.4,
	TextTransparency = 1, TextStrokeColor3 = C.Black, Parent = root,
})
local calloutToken = 0
showCallout = function(text)
	calloutToken += 1
	local token = calloutToken
	callout.Text = text
	callout.TextTransparency = 0
	callout.TextStrokeTransparency = 0.4
	task.delay(CFG.CalloutTime, function()
		if calloutToken ~= token then return end
		UI.tween(callout, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
	end)
end

local vision, hearing, beat = 1, 1, 0
RunService.RenderStepped:Connect(function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local alive = hum and hum.Health > 0
	local targetV = alive and (char:GetAttribute("Vision") or 1) or 1
	local targetH = alive and (char:GetAttribute("Hearing") or 1) or 1
	vision = approach(vision, targetV, 3, dt)
	hearing = approach(hearing, targetH, 3, dt)

	-- vision
	local lossV = 1 - vision
	setEdges(darkEdges, lossV * CFG.VisionDark)
	blur.Size = lossV * CFG.VisionBlur
	blur.Enabled = blur.Size > 0.1
	cc.Saturation = -lossV * CFG.VisionDesat

	-- low health heartbeat
	local ratio = (alive and hum.MaxHealth > 0) and hum.Health / hum.MaxHealth or 1
	local low = math.clamp((REACT.CFG.LowHealth - ratio) / REACT.CFG.LowHealth, 0, 1)
	if low > 0 then
		local period = CFG.HeartbeatSlow + (CFG.HeartbeatFast - CFG.HeartbeatSlow) * low
		beat = (beat + dt / period) % 1
		-- lub-dub: two quick pulses per beat
		local p = math.max(math.exp(-((beat - 0.08) / 0.06) ^ 2), 0.7 * math.exp(-((beat - 0.3) / 0.06) ^ 2))
		setEdges(redEdges, (0.25 + 0.45 * low) * (0.55 + 0.45 * p))
		cc.TintColor = Color3.new(1, 1 - 0.12 * low, 1 - 0.12 * low)
	else
		setEdges(redEdges, 0)
		cc.TintColor = Color3.new(1, 1, 1)
	end

	-- hearing: muffle the world
	local lossH = 1 - hearing
	eq.HighGain = CFG.MuffleHigh * lossH
	eq.MidGain = CFG.MuffleMid * lossH
	group.Volume = 1 - (1 - CFG.MuffleVolume) * lossH

	-- hearing: sense noise outside your view
	local cam = workspace.CurrentCamera
	local used = 0
	local myRoot = char and char:FindFirstChild("HumanoidRootPart")
	if cam and myRoot and alive then
		for m in pairs(chars) do
			if used >= CFG.MaxMarkers then break end
			local r = m ~= char and m:FindFirstChild("HumanoidRootPart")
			local h = r and m:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				local vel = r.AssemblyLinearVelocity
				local spd = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local st = m:GetAttribute("CombatState")
				local loud = 0
				if spd > CFG.MoveSpeedMin then loud = m:GetAttribute("Sprinting") and CFG.SprintLoud or 1 end
				if st == "windup" or st == "recovery" then loud = math.max(loud, CFG.AttackLoud) end
				local dist = (r.Position - myRoot.Position).Magnitude
				local range = CFG.HearRange * hearing * loud
				if loud > 0 and dist < range then
					local _, onScreen = cam:WorldToViewportPoint(r.Position)
					local d = cam.CFrame:PointToObjectSpace(r.Position)
					if not onScreen or d.Z > 0 then
						used += 1
						local ang = math.atan2(d.X, -d.Z)
						local cx = 0.5 + math.sin(ang) * CFG.MarkerRadius.X
						local cy = 0.5 - math.cos(ang) * CFG.MarkerRadius.Y
						local alpha = math.clamp(1 - dist / range, 0, 1) * (0.35 + 0.65 * hearing)
						local mk = markers[used]
						mk.dot.Visible, mk.tail.Visible = true, true
						mk.dot.Position = UDim2.fromScale(cx, cy)
						mk.dot.BackgroundTransparency = 1 - alpha
						mk.dot.BackgroundColor3 = (st == "windup") and C.Alarm or C.Ink
						mk.tail.Position = UDim2.new(cx, -math.sin(ang) * 14, cy, math.cos(ang) * 14)
						mk.tail.Rotation = math.deg(ang)
						mk.tail.BackgroundTransparency = 1 - alpha * 0.8
					end
				end
			end
		end
	end
	for k = used + 1, CFG.MaxMarkers do
		markers[k].dot.Visible, markers[k].tail.Visible = false, false
	end
end)

-- concussion: the camera sways gently round where the player looks. Roblox's camera
-- script starts each frame from the look the camera has, so the sway of the last frame
-- comes off before it runs; left on, the pitch adds up until the camera points straight
-- up or down.
local swayT = 0
local swayed: { cam: Camera, clean: CFrame, shown: CFrame, offset: CFrame }? = nil

RunService:BindToRenderStep("ElysiumConcussionOff", Enum.RenderPriority.Camera.Value - 1, function()
	local last = swayed
	swayed = nil
	if not last or workspace.CurrentCamera ~= last.cam then return end
	local cam = last.cam
	local now = cam.CFrame
	if (now.LookVector - last.shown.LookVector).Magnitude < 1e-3 and (now.Position - last.shown.Position).Magnitude < 1e-3 then
		cam.CFrame = last.clean -- a roll put on after the sway (wall run) is redone every frame
	elseif cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CFrame = now * last.offset:Inverse() -- a shake or a city gate moved it since: keep that move
	end
end)

RunService:BindToRenderStep("ElysiumConcussion", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local char = player.Character
	local cam = workspace.CurrentCamera
	if not (char and cam) then return end
	local i = chars[char]
	local c = i and i.conc or 0
	if c < 0.01 then return end
	swayT += dt
	local roll = math.sin(swayT * 0.8) * CFG.ConcussionRoll * c
	local pitch = math.sin(swayT * 0.53) * CFG.ConcussionRoll * 0.4 * c
	local clean, offset = cam.CFrame, CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
	cam.CFrame = clean * offset
	swayed = { cam = cam, clean = clean, shown = cam.CFrame, offset = offset }
end)

player.CharacterAdded:Connect(function(char)
	vision, hearing = 1, 1
	task.defer(function() if char.Parent then info(char) end end)
end)
