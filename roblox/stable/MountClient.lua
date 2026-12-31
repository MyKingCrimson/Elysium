-- Elysium: Ringbearers - horse mount (client)
-- Steers the horse you ride (it is simulated on your machine, by the stats the
-- server put on it) and animates every horse near the camera:
--   HorseGait  legs, body, head, ears and idle habits, blended by speed
--   HorseHair  mane, tail and forelock springs
--   HorseFX    hoofprints, footsteps and the iconic horses' effects
-- Riding has momentum: the horse builds speed by its acceleration, eases off
-- by its braking, slides to a halt when let go at speed, can't spin round at a
-- gallop, and loses turn rate as it speeds up (TurnFalloff). G calls the
-- horse, Left Ctrl toggles the gallop, F dashes, Space jumps, X gets off.
-- It reads the ground ahead and rises over slopes and bumps instead of
-- running into them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("MountRemote")
local stableEvent = ReplicatedStorage:WaitForChild("StableEvent")
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
local Gait = require(ReplicatedStorage:WaitForChild("HorseGait"))
local Hair = require(ReplicatedStorage:WaitForChild("HorseHair"))
local FX = require(ReplicatedStorage:WaitForChild("HorseFX"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local MOM = H.Momentum

local CANTER, GALLOP = 26, 44
local CONFIG = {
	reverseAngle = 120,   -- asking to go back the way it came, past this angle, brakes first
	reverseBelow = 8,     -- ...until it is slower than this (studs/s)
	pushOff = 12,         -- studs/s it steps off at from a standstill
	accelScale = 5,       -- AccelTime x this = seconds from a walk to full gallop
	stopBelow = 15,       -- under this speed (a trot) it stops within a step or two...
	stopDecel = 70,       -- ...at this many studs/s^2
	backKey = Enum.KeyCode.C,  -- held at a standstill: rein-back (proposed key)
	backSpeed = 3.5,      -- studs/s stepping back (proposed)
	grip = true,          -- planted: velocity follows the heading exactly, no sideways drift
	-- terrain: look ahead and climb before the body meets the slope
	lookAhead = 0.14,     -- seconds of travel to look ahead (at least lookMin studs)
	lookMin = 2,
	climbMax = 1.3,       -- fastest climb, as a share of ground speed
	-- jumping
	jumpHeight = 7.5,     -- studs (clears a fence with a rider)
	jumpCooldown = 0.9,
	jumpStamina = 0.05,
	takeoff = 0.12,       -- seconds of crouch before it leaves the ground
	-- wind when galloping
	windFrom = 0.55,      -- share of the way from canter to gallop speed where the wind starts
	windRate = 60,        -- streaks per second at full speed
	fovBoost = 7,         -- extra field of view at full gallop
}
local TESTING = RunService:IsStudio()
local galloping = false
local wantDash = false
local wantJump = false

-- Space jumps, X gets off and F / R3 charge while mounted (bound only while riding, above
-- block on F and the regrow spell on R3, so riding never also blocks or casts)
local mounted = false
local function onRideKey(name, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
	if name == "HorseJump" then wantJump = true
	elseif name == "HorseCharge" then wantDash = true
	elseif name == "HorseDismount" then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false hum.Jump = true end -- the landing is set up by the Seated handler at the end

	end
	return Enum.ContextActionResult.Sink
end
local function setMounted(on)
	if on == mounted then return end
	mounted = on
	if on then
		ContextActionService:BindActionAtPriority("HorseJump", onRideKey, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		ContextActionService:BindActionAtPriority("HorseDismount", onRideKey, false, 3000, Enum.KeyCode.X, Enum.KeyCode.ButtonB)
		ContextActionService:BindActionAtPriority("HorseCharge", onRideKey, false, 3000, Enum.KeyCode.F, Enum.KeyCode.ButtonR3)
	else
		ContextActionService:UnbindAction("HorseJump")
		ContextActionService:UnbindAction("HorseDismount")
		ContextActionService:UnbindAction("HorseCharge")
	end
end

-- ground probe
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(pos, horse, depth)
	local skip = { horse }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then table.insert(skip, pl.Character) end
	end
	groundParams.FilterDescendantsInstances = skip
	return workspace:Raycast(pos, Vector3.new(0, -depth, 0), groundParams)
end

-- wind streaks rushing past the camera at a gallop (local rider only)
local windPart = Instance.new("Part")
windPart.Name = "RideWind"
windPart.Anchored, windPart.CanCollide, windPart.CanQuery, windPart.CanTouch = true, false, false, false
windPart.Transparency = 1
windPart.Size = Vector3.new(26, 14, 1)
local wind = Instance.new("ParticleEmitter")
wind.Texture = "rbxasset://textures/particles/smoke_main.dds"
wind.Color = ColorSequence.new(Color3.fromRGB(235, 240, 245))
wind.LightEmission = 0.4
wind.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
wind.Size = NumberSequence.new(0.1)
wind.Squash = NumberSequence.new(2.6)
wind.Orientation = Enum.ParticleOrientation.VelocityParallel
wind.Lifetime = NumberRange.new(0.35, 0.6)
wind.Speed = NumberRange.new(24, 34)
wind.EmissionDirection = Enum.NormalId.Back
wind.Shape = Enum.ParticleEmitterShape.Box
wind.Rate = 0
wind.Parent = windPart
local fovSet, fovBase = nil, nil

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.N then -- [ElysiumControls] G is the Mend spell
		remote:FireServer("Summon")
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.ButtonL3 then
		galloping = not galloping
	end
end)

Gait.Footfall:Connect(FX.footfall)
stableEvent.OnClientEvent:Connect(function(kind, a)
	if kind == "Hush" and typeof(a) == "Vector3" then FX.hush(a) end
end)

CollectionService:GetInstanceRemovedSignal("ElysiumHorse"):Connect(function(h)
	Gait.forget(h)
	Hair.forget(h)
end)

local function ridden()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:GetAttribute("MountSeat") then
		return seat.Parent, seat.Parent:FindFirstChildOfClass("Humanoid")
	end
end

---------------------------------------------------------------------------
-- the riding bar
---------------------------------------------------------------------------
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local rideRoot, rideGui = UI.screen("ElysiumRide", 6)
rideGui.Enabled = false
local rideBox = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(300, 58), Parent = rideRoot })
local rideName = UI.text("Label", "", { Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = rideBox })
local staminaBar = UI.bar(UI.Color.Stamina, 7, { Position = UDim2.fromOffset(0, 22), Parent = rideBox })
local healthBar = UI.bar(UI.Color.Health, 5, { Position = UDim2.fromOffset(0, 34), Parent = rideBox })
local dashBar = UI.bar(UI.Color.Ink, 3, { Position = UDim2.fromOffset(0, 44), Parent = rideBox })

local ride = {}
local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 1e-3 and v.Unit or Vector3.new(0, 0, -1)
end

local function steer(dt)
	local horse, hh = ridden()
	setMounted(horse ~= nil and hh ~= nil)
	if not (horse and hh) then
		galloping = false
		wantDash = false
		wantJump = false
		wind.Rate = 0
		local cam = workspace.CurrentCamera
		if fovSet and math.abs(TRAVEL.lens() - fovSet) < 0.5 then TRAVEL.setLens(fovBase) end
		fovSet = nil
		rideGui.Enabled = false
		ride.on = false
		if ride.horse and not ride.horse.Parent then ride = {} end
		if ride.horse then ride.stamina = math.min(1, (ride.stamina or 1) + dt / 8) end
		return
	end
	local hroot = horse:FindFirstChild("HumanoidRootPart")
	local cs = horse:GetAttribute("CanterSpeed") or CANTER
	local gs = horse:GetAttribute("GallopSpeed") or GALLOP
	local accel = horse:GetAttribute("AccelTime") or 0.8
	local turn = horse:GetAttribute("TurnRate") or 260
	local falloff = horse:GetAttribute("TurnFalloff") or MOM.turnFalloff
	local brake = horse:GetAttribute("BrakeDecel") or MOM.brake
	local stamSecs = horse:GetAttribute("StaminaSecs") or 12
	local regenSecs = horse:GetAttribute("RegenSecs") or 10
	if ride.horse ~= horse or not ride.on then
		local keep = ride.horse == horse
		ride = { horse = horse, on = true, speed = keep and ride.speed or 0, stamina = keep and ride.stamina or 1, winded = keep and ride.winded or false,
			facing = flat(hroot.CFrame.LookVector), dir = flat(hroot.CFrame.LookVector) }
		rideName.Text = string.upper(horse:GetAttribute("HorseName") or "Horse")
	end
	rideGui.Enabled = true

	local cam = workspace.CurrentCamera
	local mv = controls:GetMoveVector()
	-- Studio test hook: a "TestMove" Vector3 attribute on the player stands in for the stick
	if TESTING then
		local t = player:GetAttribute("TestMove")
		if typeof(t) == "Vector3" then mv = t end
		if player:GetAttribute("TestGallop") ~= nil then galloping = player:GetAttribute("TestGallop") end
		if player:GetAttribute("TestDash") then player:SetAttribute("TestDash", nil) wantDash = true end
		if player:GetAttribute("TestJump") then player:SetAttribute("TestJump", nil) wantJump = true end
	end
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
	local dir = (look.Magnitude > 0 and look.Unit or Vector3.zero) * -mv.Z + (right.Magnitude > 0 and right.Unit or Vector3.zero) * mv.X
	if dir.Magnitude > 1 then dir = dir.Unit end
	local moving = dir.Magnitude > 0.05

	-- dash: asked of the server, which keeps the cooldown
	if wantDash then
		wantDash = false
		if moving and not ride.winded then remote:FireServer("Dash") end
	end
	local now = workspace:GetServerTimeNow()
	local dashing = now < (horse:GetAttribute("DashUntil") or 0)
	local ready = horse:GetAttribute("DashReadyAt") or 0
	local cd = horse:GetAttribute("DashCooldown") or MOM.dashCooldown
	dashBar.set(math.clamp(1 - (ready - now) / cd, 0, 1))
	if dashing and not ride.dashed then
		ride.dashed = true
		ride.stamina -= MOM.dashStamina
	elseif not dashing then
		ride.dashed = false
	end

	-- stamina
	local wantGallop = galloping and moving and not ride.winded
	if (wantGallop and ride.speed > cs + 1) or dashing then
		ride.stamina -= dt / stamSecs
	else
		ride.stamina += dt / regenSecs
	end
	ride.stamina = math.clamp(ride.stamina, 0, 1)
	if ride.stamina <= 0 and not ride.winded then
		ride.winded = true
		galloping = false
	elseif ride.winded and ride.stamina >= 0.33 then
		ride.winded = false
	end
	horse:SetAttribute("Winded", ride.winded or ride.stamina < 0.15)
	staminaBar.set(ride.stamina)
	staminaBar.fill.BackgroundColor3 = ride.winded and UI.Color.Alarm or UI.Color.Stamina
	healthBar.set(hh.MaxHealth > 0 and hh.Health / hh.MaxHealth or 0)

	-- where the rider asks to go, and how far that is from where it's heading
	local want = moving and dir.Unit or ride.facing
	local f = ride.facing
	local ang = math.atan2(f:Cross(want).Y, f:Dot(want))
	local reversing = moving and math.abs(math.deg(ang)) > CONFIG.reverseAngle and ride.speed > CONFIG.reverseBelow

	-- speed with momentum
	local top = (wantGallop and gs or cs) * (dashing and MOM.dashBoost or 1)
	local target = (moving and not reversing) and top or 0
	local halting = false
	if target > ride.speed then
		if ride.speed < CONFIG.pushOff then ride.speed = math.min(target, CONFIG.pushOff) end
		-- strong off the mark, easing as it nears top speed
		local a = gs / (accel * CONFIG.accelScale) * (1 - 0.55 * (ride.speed / math.max(top, 1)) ^ 2) * (dashing and 3 or 1)
		ride.speed = math.min(target, ride.speed + a * dt)
	else
		-- let go at speed: weight back, a sliding halt
		-- only a real gallop ends in a sliding halt
		halting = (not moving or reversing) and ride.speed > (cs + gs) / 2
		local b = brake * (halting and MOM.haltBrake or 1)
		if target > 0 then b *= 0.6 end -- just easing to a slower gait
		if ride.speed < CONFIG.stopBelow and target == 0 then b = math.max(b, CONFIG.stopDecel) end
		ride.speed = math.max(target, ride.speed - b * dt)
	end
	horse:SetAttribute("Halting", halting)

	-- turning: at its own rate, less and less of it as speed builds
	local frac = math.clamp(ride.speed / math.max(gs, 1), 0, 1)
	local rate = math.rad(turn) * (1 - falloff * frac ^ 1.5)
	if TESTING then horse:SetAttribute("RideSpeed", ride.speed) horse:SetAttribute("RideTurn", math.deg(rate)) end
	if moving and not reversing then
		local step = rate * dt
		ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
	elseif reversing then
		-- still turning a little while it brakes
		local step = rate * 0.4 * dt
		ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
	end
	local ws = ride.speed
	if hh:GetState() == Enum.HumanoidStateType.Swimming and not horse:GetAttribute("Swimmer") then ws *= 0.55 end

	-- standing on something?
	local hip = hh.HipHeight + hroot.Size.Y / 2
	local here = groundAt(hroot.Position, horse, hip + 1.2)
	local onGround = here ~= nil
	-- jump: a short crouch, then up
	local clock = os.clock()
	if wantJump then
		wantJump = false
		if onGround and not ride.jumpAt and clock >= (ride.jumpReady or 0) and not ride.winded and hh:GetState() ~= Enum.HumanoidStateType.Swimming then
			ride.jumpAt = clock + CONFIG.takeoff
			ride.jumpReady = clock + CONFIG.jumpCooldown
			horse:SetAttribute("JumpCue", clock)
			ride.stamina = math.max(0, ride.stamina - CONFIG.jumpStamina)
		end
	end
	local launched = false
	if ride.jumpAt and clock >= ride.jumpAt then
		ride.jumpAt = nil
		launched = true
		local size = horse:GetAttribute("Size") or 1
		local vUp = math.sqrt(2 * workspace.Gravity * (horse:GetAttribute("JumpHeight") or CONFIG.jumpHeight) * math.sqrt(size))
		hh:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = hroot.AssemblyLinearVelocity
		hroot.AssemblyLinearVelocity = Vector3.new(v.X, vUp, v.Z)
	end
	ride.airborne = not onGround
	if ws > 0.3 then
		hh.WalkSpeed = ws
		hh:Move(ride.facing, false)
		if CONFIG.grip then
			-- the body points where it goes and the ground carries it there: no skating sideways
			hh.AutoRotate = false
			local v = hroot.AssemblyLinearVelocity
			local vy = v.Y
			-- the ground ahead: rise over slopes and bumps before the body meets them
			if onGround and not launched then
				local look = math.max(CONFIG.lookMin, ws * CONFIG.lookAhead)
				local ahead = groundAt(hroot.Position + ride.facing * look + Vector3.new(0, hip, 0), horse, hip * 2 + 4)
				if ahead then
					local rise = ahead.Position.Y - here.Position.Y
					local slope = math.deg(math.atan2(rise, look))
					if rise > 0.05 and slope <= hh.MaxSlopeAngle then
						local want = (ahead.Position.Y + hip - hroot.Position.Y) / (look / math.max(ws, 1))
						vy = math.max(vy, math.min(want, ws * CONFIG.climbMax))
					end
				end
			end
			hroot.AssemblyLinearVelocity = Vector3.new(ride.facing.X * ws, vy, ride.facing.Z * ws)
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		end
	else
		ride.speed = 0
		-- rein-back: from a standstill, hold the key and it steps straight back, still facing forward
		local backKey = UserInputService:IsKeyDown(CONFIG.backKey) and not UserInputService:GetFocusedTextBox()
		if TESTING and player:GetAttribute("TestBack") then backKey = true end
		local backing = backKey and not moving and onGround and not launched and hh:GetState() ~= Enum.HumanoidStateType.Swimming
		if backing then
			hh.AutoRotate = false
			hh.WalkSpeed = CONFIG.backSpeed
			hh:Move(-ride.facing, false)
			local v = hroot.AssemblyLinearVelocity
			hroot.AssemblyLinearVelocity = Vector3.new(-ride.facing.X * CONFIG.backSpeed, v.Y, -ride.facing.Z * CONFIG.backSpeed)
			hroot.AssemblyAngularVelocity = Vector3.zero
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		else
			hh:Move(Vector3.zero, false)
		end
		if CONFIG.grip and not launched and not backing then
			local v = hroot.AssemblyLinearVelocity
			hroot.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
			hroot.AssemblyAngularVelocity = Vector3.zero
		end
		if not moving then ride.facing = flat(hroot.CFrame.LookVector) end
		-- turning on the spot when asked from a standstill
		if moving then
			local step = math.rad(turn) * 0.5 * dt
			ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		end
	end

	-- wind at a gallop: streaks rushing past and a slightly wider view
	local cam2 = workspace.CurrentCamera
	local g = math.clamp((ride.speed - cs) / math.max(gs - cs, 1), 0, 1)
	local k = math.min(1, math.clamp((g - CONFIG.windFrom) / (1 - CONFIG.windFrom), 0, 1) + (dashing and 0.5 or 0))
	windPart.Parent = k > 0 and cam2 or nil
	if k > 0 then
		windPart.CFrame = CFrame.lookAt(cam2.CFrame.Position + ride.facing * 16, cam2.CFrame.Position + ride.facing * 32)
		wind.Speed = NumberRange.new(ride.speed * 0.5, ride.speed * 0.7)
	end
	wind.Rate = CONFIG.windRate * k
	-- only nudge the field of view if nothing else has changed it since we last did
	local lens = TRAVEL.lens()
	if not fovSet or math.abs(lens - fovSet) > 0.5 then fovBase = lens end
	local fovWant = fovBase + CONFIG.fovBoost * k
	TRAVEL.setLens(lens + (fovWant - lens) * (1 - math.exp(-3 * dt)))
	fovSet = TRAVEL.lens()
end

-- the aura attachment is looked up once per horse, not searched for every frame;
-- a horse still streaming in is looked at again after a moment
local auraCache = setmetatable({}, { __mode = "k" }) -- [horse] = attachment or retry time
local function auraOf(h, t)
	local a = auraCache[h]
	if typeof(a) == "Instance" then
		if a.Parent then return a end
	elseif a and t < a then
		return nil
	end
	local found = h:FindFirstChild("Aura", true)
	auraCache[h] = found or (t + 2)
	return found
end

RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(steer, dt)
	if not ok and TESTING and player:GetAttribute("MountError") ~= err then
		player:SetAttribute("MountError", err)
		warn("[MountClient] " .. tostring(err))
	end
	local camPos = workspace.CurrentCamera.CFrame.Position
	local t = os.clock()
	for _, h in ipairs(CollectionService:GetTagged("ElysiumHorse")) do
		if h:IsDescendantOf(workspace) then
			local pivot = h:GetPivot().Position
			local dist = (pivot - camPos).Magnitude
			Gait.step(h, dt, dist)
			Hair.step(h, dt, dist)
			FX.step(h, dt, dist)
			-- the Horsemen's aura breathes slowly
			local aura = dist < 150 and auraOf(h, t)
			if aura and aura:IsA("Attachment") then
				local light = aura:FindFirstChildOfClass("PointLight")
				if light then light.Brightness = (aura:GetAttribute("Pulse") or 0.55) * (0.7 + 0.3 * math.sin(t * 1.3)) end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- [ElysiumBugfix] getting off: the rider used to keep the horse's full speed and the jump,
-- inside the horse's own body, and was flung about at a gallop. Now they land on the clear side
-- of the horse with a share of its speed, the horse does not collide with them for a moment,
-- and the riderless horse slows down.
---------------------------------------------------------------------------
local DISMOUNT = {
	carry = 0.3, -- share of the horse's speed the rider keeps
	maxCarry = 16, -- studs per second at most (a running step)
	hop = 9, -- small upward step off the saddle, studs per second
	side = 3.4, -- studs from the horse's centre line to where the rider lands
	ghost = 0.6, -- seconds the horse does not collide with its rider
	horseKeep = 0.35, -- share of its speed the riderless horse keeps
}
local dismountParams = RaycastParams.new()
dismountParams.FilterType = Enum.RaycastFilterType.Exclude
local function landBeside(char, hum, horse)
	local root = char:FindFirstChild("HumanoidRootPart")
	local hroot = horse:FindFirstChild("HumanoidRootPart")
	if not (root and hroot) then return end
	dismountParams.FilterDescendantsInstances = { char, horse }
	local hv = hroot.AssemblyLinearVelocity
	local flatV = Vector3.new(hv.X, 0, hv.Z)
	local ghosted = {}
	for _, p in ipairs(horse:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			p.CanCollide = false
			table.insert(ghosted, p)
		end
	end
	task.delay(DISMOUNT.ghost, function()
		for _, p in ipairs(ghosted) do
			if p.Parent then p.CanCollide = true end
		end
	end)
	-- the side with room to stand: left first (the near side, as riders do), else right
	local right = hroot.CFrame.RightVector * Vector3.new(1, 0, 1)
	right = right.Magnitude > 0.01 and right.Unit or Vector3.xAxis
	local spot
	for _, dir in ipairs({ -right, right }) do
		if not workspace:Raycast(hroot.Position, dir * (DISMOUNT.side + 1), dismountParams) then
			spot = hroot.Position + dir * DISMOUNT.side
			break
		end
	end
	spot = spot or (hroot.Position + Vector3.new(0, 3, 0))
	local floor = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), dismountParams)
	local hip = hum.HipHeight + root.Size.Y / 2
	if floor then spot = Vector3.new(spot.X, floor.Position.Y + hip + 0.2, spot.Z) end
	local face = flatV.Magnitude > 1 and flatV.Unit or flat(hroot.CFrame.LookVector)
	root.CFrame = CFrame.lookAt(spot, spot + face)
	local carry = flatV.Magnitude > 0.1 and flatV.Unit * math.min(flatV.Magnitude * DISMOUNT.carry, DISMOUNT.maxCarry) or Vector3.zero
	root.AssemblyLinearVelocity = carry + Vector3.new(0, DISMOUNT.hop, 0)
	root.AssemblyAngularVelocity = Vector3.zero
	-- the horse coasts to a stop instead of running on at a gallop
	hroot.AssemblyLinearVelocity = Vector3.new(hv.X * DISMOUNT.horseKeep, hv.Y, hv.Z * DISMOUNT.horseKeep)
	local hh = horse:FindFirstChildOfClass("Humanoid")
	if hh then hh:Move(Vector3.zero) end
end
local function watchSeat(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	local horse = nil
	hum.Seated:Connect(function(active, seat)
		if active then
			horse = seat and seat:GetAttribute("MountSeat") and seat.Parent or nil
			return
		end
		local was = horse
		horse = nil
		if not (was and was.Parent) or hum.Health <= 0 then return end
		-- after the jump that broke the seat weld has been applied, so it cannot add to the landing
		RunService.Heartbeat:Wait()
		pcall(landBeside, char, hum, was)
	end)
end
player.CharacterAdded:Connect(watchSeat)
if player.Character then task.spawn(watchSeat, player.Character) end
