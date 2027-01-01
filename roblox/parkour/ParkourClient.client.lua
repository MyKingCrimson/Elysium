-- Elysium: Ringbearers — parkour movement (client)
-- LocalScript in StarterPlayerScripts, named "ParkourClient".
--
-- Simulates the local player's momentum moves and tells the server which one is
-- showing. Numbers: Parkour.Config. Poses: Locomotion (opts.parkour).
--
--   wall run     sprint, jump, and meet a wall at a shallow angle while holding forward
--   wall climb   jump at a wall you face while holding forward; a ledge within reach is pulled over
--   kick-off     jump while on a wall
--   air dash     jump again in the air, once per time off the ground (a kick-off gives it back)
--   slide        C (pad B) while sprinting; steer a little, jump out to keep the speed
--   vault        sprint into an edge: a step-over when low, a one-hand speed vault at the
--                waist, a two-hand kong at the chest; over it when thin, onto it when deep
--   roll         land hard while moving fast
--
-- One LinearVelocity on the root does all of it. In "plane" mode it holds the
-- flat speed and leaves gravity and the floor to the Humanoid (slide, carried
-- momentum); in "vector" mode it owns the whole velocity (wall run, climb, vault).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour"))
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local CFG = PARKOUR.Config
local SCALE = require(ReplicatedStorage:WaitForChild("WallScale")) -- [WallScale] what can be held on to
local SC = CFG.Scale
local LOCAL = PARKOUR.Local
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam"))
TRAVEL.Start()
local CLEAR = require(ReplicatedStorage:WaitForChild("ClearView"))
local INK = (THEME.Color and THEME.Color.Ink) or Color3.fromRGB(233, 227, 217)
local remote = ReplicatedStorage:WaitForChild("ParkourRemote")

local player = Players.LocalPlayer
local clock = os.clock
local UP = Vector3.yAxis
local BASE_FOV = 70 -- CombatClient's
local SPRINT_FOV = 6

local char, root, hum, drive, attach
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- state ---------------------------------------------------------------------
local state = nil -- nil | "wallrun" | "climb" | "scale" | "slide" | "vault"
local shown, shownUntil = nil, 0 -- what the pose shows; one-shots outlive the move
local t0 = 0
local carry = 0 -- flat speed above walking speed, kept while you keep moving
local carryDir = Vector3.zero
local airTime, wasGrounded, lastVy = 0, true, 0
local airDashes = 0
local dashHoldUntil = 0 -- clock time until which an air dash holds you level
local climbed = false -- one climb per time off the ground, until a kick-off
local lastWall, lastWallAt, lastNormal = nil, 0, Vector3.zero
local wall = nil -- { normal, tangent, side, part }
local vy = 0
local slideDir, slideSpeed = Vector3.zero, 0
local slideWanted = 0
local slideHeld = false
local vault = nil -- { from, to, dir, speed, time, peak }
local lastJumpAt = 0
local autoRotate, holding = true, false
local camRoll, fovExtra = 0, 0
local fovSprint: number? = nil -- the sprint's share of the widening, while this script sets the view
local camDip, camDipV = 0, 0
local MOVE = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Perks.Move -- [ElysiumCards]
local keepUntil = 0 -- Keep the Speed: until then the speed of a slide or a swing does not fade
local function hasCard(id) return player:GetAttribute("Card" .. id) == true end
local climbTime = CFG.Climb.Time -- [WallScale] a jump on the wall is a shorter run up it
local scaleVy, blockedFor = 0, 0 -- [WallScale] the fall the hands still have to stop; how long a low edge has been in the way
local good, goodAt, still, stillFor, easing = nil, 0, nil, 0, nil -- [WallScale] last free place, and a wedged body's way out
local jumped, wantJump = false, 0 -- left the ground by a jump; a jump asked for just before landing

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v) local m = v.Magnitude return m > 1e-4 and v / m or Vector3.zero, m end

local function ray(from, dir)
	local hit = workspace:Raycast(from, dir, rayParams)
	if not hit then return nil end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then return nil end
	return hit
end
local function isWall(hit)
	return hit ~= nil and math.abs(hit.Normal.Y) <= CFG.WallMaxTilt and not CollectionService:HasTag(hit.Instance, CFG.Tags.Never)
end

local function grounded()
	return hum.FloorMaterial ~= Enum.Material.Air
end
local holders = {} -- the systems that have the body now, by name (Parkour.Local.hold)
local function free()
	if next(holders) or not (hum and hum.Health > 0) or hum.SeatPart then return false end
	local phase = char:GetAttribute("CombatPhase")
	return phase == nil or CFG.Server.Phases[phase] == true
end

local function show(name, duration)
	if duration then shownUntil = clock() + duration else shownUntil = math.huge end
	if shown == name then return end
	shown = name
	LOCAL.state, LOCAL.since = name, clock()
	remote:FireServer(name)
end
local function clearShown()
	if shown == nil then return end
	shown = nil
	LOCAL.state, LOCAL.since = nil, clock()
	remote:FireServer(nil)
end

local function driveOff()
	if drive then drive.Enabled = false end
end
local function drivePlane(v)
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Vector3.xAxis
	drive.SecondaryTangentAxis = Vector3.zAxis
	drive.PlaneVelocity = Vector2.new(v.X, v.Z)
	drive.Enabled = true
end
local function driveVector(v)
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	drive.VectorVelocity = v
	drive.Enabled = true
end
local function face(dir)
	dir = flat(dir)
	if dir.Magnitude < 1e-3 then return end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
end
local function holdRotation(on)
	if on then
		if not holding then autoRotate = hum.AutoRotate end
		holding = true
		hum.AutoRotate = false
	elseif holding then
		holding = false
		hum.AutoRotate = autoRotate
	end
end

-- effects -------------------------------------------------------------------
local rings, ringAt = {}, 0
local fxFolder
local function ring(position, normal)
	if not CFG.Fx.Ring then return end
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "ParkourFx"
		fxFolder.Parent = workspace
	end
	ringAt = ringAt % 4 + 1
	local r = rings[ringAt]
	if not r then
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = INK
		p.Parent = fxFolder
		r = { part = p, t0 = 0, on = false }
		rings[ringAt] = r
	end
	-- a cylinder's axis is its X: lay that along the normal
	r.cf = CFrame.lookAt(position, position + normal) * CFrame.Angles(0, math.rad(90), 0)
	r.t0, r.on = clock(), true
end
local function stepRings()
	local now = clock()
	for _, r in ipairs(rings) do
		if r.on then
			local u = (now - r.t0) / CFG.Fx.RingTime
			if u >= 1 then
				r.on = false
				r.part.Transparency = 1
			else
				local e = 1 - (1 - u) * (1 - u)
				local d = 1 + (CFG.Fx.RingSize - 1) * e
				r.part.Size = Vector3.new(0.12, d, d)
				r.part.CFrame = r.cf
				r.part.Transparency = 0.45 + 0.55 * u
			end
		end
	end
end

local trails = {}
local function buildTrails()
	table.clear(trails)
	for _, name in ipairs({ "Right Arm", "Left Arm", "Right Leg", "Left Leg", "RightHand", "LeftHand", "RightFoot", "LeftFoot" }) do
		local part = char:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position = Vector3.new(0, -part.Size.Y / 2, 0)
			a1.Position = Vector3.new(0, -part.Size.Y / 2 + 0.5, 0)
			a0.Parent, a1.Parent = part, part
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Lifetime = CFG.Fx.TrailTime
			tr.Color = ColorSequence.new(INK)
			tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			tr.LightInfluence = 0
			tr.FaceCamera = true
			tr.Enabled = false
			tr.Parent = part
			table.insert(trails, tr)
		end
	end
end
local trailsOn = false
local function setTrails(on)
	if on == trailsOn then return end
	trailsOn = on
	for _, tr in ipairs(trails) do tr.Enabled = on end
end

-- leaving a move -------------------------------------------------------------
local function leave(keepSpeed)
	if state == "wallrun" or state == "climb" or state == "scale" or state == "vault" then holdRotation(false) end
	if wall then lastWall, lastWallAt, lastNormal = wall.part, clock(), wall.normal end
	state, wall, vault = nil, nil, nil
	driveOff()
	if keepSpeed then
		local dir, speed = unit(flat(root.AssemblyLinearVelocity))
		carry = math.clamp(speed - hum.WalkSpeed, 0, CFG.Carry.Max)
		carryDir = dir
	end
end

local function launch(velocity, pose, poseTime)
	leave(false)
	local dir, speed = unit(flat(velocity))
	speed = math.min(speed, CFG.MaxSpeed)
	root.AssemblyLinearVelocity = dir * speed + UP * velocity.Y
	carry = math.clamp(speed - hum.WalkSpeed, 0, CFG.Carry.Max)
	carryDir = dir
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	if pose then show(pose, poseTime) end
end

LOCAL.launch = function(velocity, pose, seconds)
	if not (root and hum) or typeof(velocity) ~= "Vector3" then return end
	if pose ~= nil and not PARKOUR.States[pose] then pose = nil end
	launch(velocity, pose, pose and (seconds or PARKOUR.PoseTime[pose] or 0.3))
	if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
	airDashes, climbed, dashHoldUntil = 0, false, 0
end
LOCAL.hold = function(on, owner)
	holders[owner or "other"] = on == true or nil
	if on == true and root and hum then
		dashHoldUntil = 0
		leave(false)
		clearShown()
		carry = 0
	end
end

LOCAL.dip = function(fall)
	camDipV += math.clamp((fall - CFG.Camera.DipFrom) * CFG.Camera.Dip, 0, 0.5) * CFG.Camera.DipRate * 3
end

-- starting moves --------------------------------------------------------------
local function wallFree(part, normal)
	return part ~= lastWall or clock() - lastWallAt > CFG.SameWallLock or (normal ~= nil and normal:Dot(lastNormal) < 0.5)
end

-- A flight of steps is run up, not vaulted: a tread lies before this edge, or the next riser follows it.
local function onStairs(face, top, above, pos, half, look)
	local rise = CFG.Vault.StepMin + 0.4
	local before = ray(Vector3.new(face.X, pos.Y, face.Z) - look * 0.4, -UP * (half + 0.5))
	local tread = before and before.Position.Y - (pos.Y - half) or 0
	if tread > 0.3 and above - tread < rise then return true end
	if above > rise then return false end
	local riser = ray(top + UP * 0.3, look * CFG.Vault.Reach)
	local next_ = isWall(riser) and ray(riser.Position + look * 0.3 + UP * rise, -UP * (rise + 0.3))
	return next_ and next_.Position.Y - top.Y < rise
end

-- [WallScale] up onto what WallScale found: first up, then in, so the knees clear the edge
local function pullOver(to, points)
	local look = unit(flat(to - root.Position))
	if look.Magnitude == 0 then look = unit(flat(root.CFrame.LookVector)) end
	local length, from = 0, root.Position
	points = points or { to }
	for _, p in ipairs(points) do length += (p - from).Magnitude from = p end
	leave(false)
	state, t0 = "vault", clock()
	local time = points[2] and math.max(SC.Time, length / 16) or SC.Time
	vault = { from = root.Position, to = to, dir = look, speed = hum.WalkSpeed * 0.6, time = time, points = points[2] and points, length = length, late = true }
	holdRotation(true)
	show("vault", time + 0.08)
	return true
end

local function tryVault(fromAir, missed) -- [ElysiumCards] missed: a hand that finds an edge a little out of reach
	local V = CFG.Vault
	if missed then
		V = table.clone(V)
		V.Reach += MOVE.reach
		V.AirMax += MOVE.reach
	end
	local look = unit(flat(root.CFrame.LookVector))
	if look.Magnitude == 0 then return false end
	local pos = root.Position
	local half = root.Size.Y / 2 + hum.HipHeight -- centre to feet
	local front = ray(pos - UP * (fromAir and 0 or half * 0.45), look * V.Reach)
	if not isWall(front) and not fromAir then front = ray(pos - UP * (half - V.StepMin * 0.6), look * V.Reach) end -- a low obstacle
	if not isWall(front) then return false end
	local maxAbove = fromAir and V.AirMax or (V.GroundMax - half)
	local topFrom = Vector3.new(front.Position.X, pos.Y + maxAbove + 0.5, front.Position.Z) + look * 0.6
	if ray(pos, UP * (maxAbove + 0.5)) then return false end -- a ceiling over you
	local top = ray(topFrom, -UP * (maxAbove + 0.5 + half))
	if not top or top.Normal.Y < 0.7 or CollectionService:HasTag(top.Instance, CFG.Tags.Never) then return false end
	local above = top.Position.Y - (pos.Y - half) -- edge height over the feet
	if above < (fromAir and V.MinHeight or V.StepMin) then return false end
	if not fromAir and above > V.GroundMax then return false end
	if ray(top.Position + UP * 0.2, UP * (half * 2 + 0.5)) then return false end -- no room to stand
	if not fromAir and onStairs(front.Position, top.Position, above, pos, half, look) then return false end
	local speed = math.max(flat(root.AssemblyLinearVelocity).Magnitude, hum.WalkSpeed)
	local plan
	if fromAir then
		-- a mantle: pulled up onto the top
		plan = { name = "vault", to = top.Position + UP * (half + 0.15) + look * V.Forward, time = V.Time, speed = speed * V.ExitKeep }
	else
		local name = above < V.StepMax and "vaultstep" or (above < V.SideMax and speed >= V.SideSpeed) and "vaultside" or "vault"
		-- how deep is it? Walk along the top until it ends.
		local edge = Vector3.new(front.Position.X, top.Position.Y + 0.6, front.Position.Z) + look * 0.6
		local depth = nil
		for d = 1, V.MaxDepth do
			if ray(edge, look * d) then break end -- something stands on it
			if not ray(edge + look * d, -UP * 1.5) then depth = d break end
		end
		local clear = V.Clear[name]
		if depth and not ray(edge + look * depth, look * (V.Past + 1)) then
			-- over it: an arc whose top clears the edge, let go beyond the far side
			local to = Vector3.new(edge.X, top.Position.Y + clear - 0.5, edge.Z) + look * (depth + V.Past)
			plan = { name = name, to = to, peak = math.max(pos.Y + 0.3, top.Position.Y + clear), speed = speed * V.GroundKeep, exitUp = -3 }
		else
			-- too deep to clear: up onto it, without stopping
			plan = { name = name, to = top.Position + UP * (half + 0.15) + look * V.Forward, speed = speed * V.GroundKeep }
		end
		plan.time = math.clamp(flat(plan.to - pos).Magnitude / speed, V.MinTime[name], V.MaxTime)
	end
	leave(false)
	state, t0 = "vault", clock()
	vault = { from = pos, to = plan.to, dir = look, speed = plan.speed, time = plan.time, peak = plan.peak, exitUp = plan.exitUp }
	holdRotation(true)
	show(plan.name, plan.time + 0.08)
	return true
end

-- [WallScale] on a ladder or in the water the Humanoid moves the body itself
local function elsewhere()
	local now = hum:GetState()
	return now == Enum.HumanoidStateType.Climbing or now == Enum.HumanoidStateType.Swimming
end

local function tryWalls()
	if elsewhere() then return false end
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local dir, speed = unit(flat(vel))
	local move = hum.MoveDirection
	if move.Magnitude < 0.5 then return false end
	local look = unit(flat(root.CFrame.LookVector))
	-- climb: a wall straight ahead
	local rough -- [WallScale] a face the single feeler misses: tilted, rough, or beside the middle
	if not climbed and not (char and char:GetAttribute("Heavier")) then -- [ElysiumAbilities]
		local hit = ray(pos, look * CFG.Climb.Reach)
		if isWall(hit) and wallFree(hit.Instance, hit.Normal) and -hit.Normal:Dot(look) >= CFG.Climb.Facing and move:Dot(-hit.Normal) > 0.4 then
			leave(false)
			state, t0, climbed, climbTime = "climb", clock(), true, CFG.Climb.Time
			wall = { normal = unit(flat(hit.Normal)), part = hit.Instance }
			holdRotation(true)
			show("climb")
			return true
		end
	end
	-- [WallScale] the run up is spent, or the face is no smooth wall: hands on it
	if not (char and char:GetAttribute("Heavier")) then
		rough = SCALE.hold(ray, pos, look)
		if rough and wallFree(rough.part, rough.normal) and -rough.flat:Dot(look) >= SC.Facing and -rough.flat:Dot(move) > 0.4 then
			local up = vel.Y
			leave(false)
			wall = { normal = rough.flat, part = rough.part, hold = rough }
			holdRotation(true)
			if climbed or up < -20 then
				state, t0, scaleVy = "scale", clock(), math.min(up, 0)
				show("scale")
			else
				state, t0, climbed, climbTime = "climb", clock(), true, CFG.Climb.Time
				show("climb")
			end
			return true
		end
	end
	-- wall run: a wall to one side, and you moving along it
	if speed >= CFG.MinSpeed then
		local right = root.CFrame.RightVector
		for side = 1, -1, -2 do
			local hit = ray(pos, right * side * CFG.WallCheck)
			if isWall(hit) and wallFree(hit.Instance, hit.Normal) then
				local n = unit(flat(hit.Normal))
				local tangent = n:Cross(UP)
				if tangent:Dot(dir) < 0 then tangent = -tangent end
				if tangent:Dot(dir) >= CFG.WallRun.Along and tangent:Dot(move) > 0.2 then
					-- the body turns to run along the wall, so the side is taken from the run's
					-- direction, not from where the body faced when the wall was found
					-- (locked on or backing past a wall, the body's right can be the wall's left)
					local wallSide = if (-n):Dot(tangent:Cross(UP)) > 0 then 1 else -1
					leave(false)
					state, t0 = "wallrun", clock()
					wall = { normal = n, tangent = tangent, side = wallSide, part = hit.Instance, speed = math.clamp(speed, CFG.WallRun.Speed, CFG.MaxSpeed) }
					vy = math.max(CFG.WallRun.Lift, math.min(vel.Y, CFG.WallRun.Lift * 2))
					holdRotation(true)
					show(wallSide > 0 and "wallrunR" or "wallrunL")
					return true
				end
			end
		end
	end
	return false
end

local function startSlide()
	if char:GetAttribute("Stance") then return false end -- [WallScale] crouched, sitting or crawling already
	local dir, speed = unit(flat(root.AssemblyLinearVelocity))
	if not PARKOUR.fastEnough(root, hum) or not grounded() or not free() then return false end
	leave(false)
	state, t0 = "slide", clock()
	slideDir, slideSpeed = dir, math.min(speed + CFG.Slide.Boost, CFG.MaxSpeed)
	slideWanted = 0
	show("slide")
	return true
end

-- a plain jump, made here when the Humanoid itself would refuse it (just off an edge, just landed)
local function plainJump()
	if hum.JumpPower <= 0 and hum.JumpHeight <= 0 or not hum:GetStateEnabled(Enum.HumanoidStateType.Jumping) then return end
	jumped = true
	hum:ChangeState(Enum.HumanoidStateType.Jumping)
end

-- jump: kick-off, air dash, or out of a slide -----------------------------------
local function onJump()
	if not (root and hum) or not free() then return end
	if state == "wallrun" then
		local W = CFG.WallRun
		local n, along, part = wall.normal, wall.tangent * wall.speed * W.KickKeep, wall.part
		ring(root.Position - n * 1.2, n)
		launch(along + n * W.KickOut + UP * W.KickUp, "kick", PARKOUR.PoseTime.kick)
		lastWall, lastWallAt, lastNormal = part, clock(), n
		airDashes, climbed = 0, false
	elseif state == "scale" and hum.MoveDirection:Dot(-wall.normal) > 0.3 and not char:GetAttribute("Winded") then -- [WallScale] up the wall in one leap
		state, t0, climbTime = "climb", clock() - CFG.Climb.Time * 0.3, CFG.Climb.Time * 0.3 + SC.Lunge
		show("climb")
	elseif state == "climb" or state == "scale" then
		local n, part = wall.normal, wall.part
		ring(root.Position - n * 1.2, n)
		launch(n * CFG.Climb.KickOut + UP * CFG.Climb.KickUp, "kick", PARKOUR.PoseTime.kick)
		face(n)
		lastWall, lastWallAt, lastNormal = part, clock(), n
		airDashes, climbed = 0, false
	elseif state == "slide" then
		local v = slideDir * math.min(slideSpeed + CFG.Slide.JumpBoost, CFG.MaxSpeed)
		leave(false)
		carry = math.clamp(v.Magnitude - hum.WalkSpeed, 0, CFG.Carry.Max)
		carryDir = slideDir
		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
		clearShown() -- the Humanoid makes the jump itself
	elseif state == nil and not grounded() and not jumped and airTime > 0 and airTime <= CFG.EdgeGrace then
		plainJump() -- the edge was only just behind you
	elseif state == nil and not grounded() and airTime > 0.12 and airDashes < CFG.AirDash.Charges + (hasCard("TwiceInTheAir") and MOVE.dashes or 0) then -- [ElysiumCards]
		airDashes += 1
		local A = CFG.AirDash
		local dir = unit(flat(hum.MoveDirection))
		if dir.Magnitude == 0 then dir = unit(flat(root.CFrame.LookVector)) end
		local speed = math.max(flat(root.AssemblyLinearVelocity).Magnitude, A.Speed)
		ring(root.Position, -dir)
		local rise = math.max(root.AssemblyLinearVelocity.Y, A.Up)
		launch(dir * speed + UP * rise, "airdash", A.PoseTime)
		dashHoldUntil = clock() + A.Hold
	elseif state == nil and not grounded() then
		wantJump = clock()
	end
end

UserInputService.JumpRequest:Connect(function()
	local now = clock()
	local fresh = now - lastJumpAt > CFG.JumpGap
	lastJumpAt = now
	if fresh then onJump() end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == CFG.Slide.Key or input.KeyCode == CFG.Slide.Pad then
		if input.KeyCode ~= CFG.Slide.Key and not PARKOUR.padSlides(root, hum) then return end -- the pad button dodges instead
		slideHeld = true
		if not (root and hum) then return end
		if state == "scale" then -- [WallScale] let go
			lastWall, lastWallAt, lastNormal = wall.part, clock(), wall.normal
			leave(false)
			clearShown()
			slideHeld = false
			return
		end
		if not startSlide() and not grounded() then slideWanted = clock() end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == CFG.Slide.Key or input.KeyCode == CFG.Slide.Pad then
		slideHeld = false
	end
end)

-- per-frame simulation -------------------------------------------------------------
-- how fast to close in on a wall (below 0: back off) so the body keeps its distance
local function pull(hit, standOff)
	local stick = CFG.WallRun.Stick
	return math.clamp(((root.Position - hit.Position):Dot(hit.Normal) - standOff) * 12, -stick, stick)
end
local function stepWallRun(dt, now)
	local W = CFG.WallRun
	local hit = ray(root.Position, -wall.normal * (CFG.WallCheck + 0.8))
	vy -= W.Gravity * dt
	if not isWall(hit) or now - t0 > W.MaxTime or vy < W.MaxFall or grounded() and now - t0 > 0.15
		or hum.MoveDirection:Dot(wall.tangent) < 0.1 or not free() then
		-- the top of the wall may be within reach: go over it
		if not (isWall(hit)) and tryVault(true) then return end
		leave(true)
		clearShown()
		return
	end
	-- follow a wall that bends
	local n = unit(flat(hit.Normal))
	local tangent = n:Cross(UP)
	if tangent:Dot(wall.tangent) < 0 then tangent = -tangent end
	wall.normal, wall.tangent, wall.part = n, tangent, hit.Instance
	driveVector(tangent * wall.speed + UP * vy - n * pull(hit, W.StandOff))
	face(tangent)
end

local function stepClimb(dt, now)
	local C = CFG.Climb
	if wall.part and CollectionService:HasTag(wall.part, CFG.Tags.Climbable) then t0 = math.max(t0, now - C.Time * 0.5) end
	local u = (now - t0) / climbTime
	local hit = ray(root.Position, -wall.normal * (C.Reach + 0.6))
	if tryVault(true) then return end
	local pushing = hum.MoveDirection:Dot(-wall.normal) >= 0.2
	local held = free() and pushing and SCALE.hold(ray, root.Position, -wall.normal, C.Reach + 0.6) -- [WallScale]
	if held then
		local most = math.min(SC.Edge, 1 + C.Speed * (1 - u * u) * 0.3)
		local top = SCALE.over(ray, root.Position, -wall.normal, root.Size.Y / 2 + hum.HipHeight, u < 0.6 and most or SC.Edge)
		if top then pullOver(top.to) return end
		local lid = ray(root.Position, UP * 2.6)
		if u >= 0.8 or lid then -- the run is spent: climb on by hand
			wall.hold, wall.normal, wall.part = held, held.flat, held.part
			state, t0, scaleVy = "scale", now, 0
			show("scale")
			return
		end
		driveVector(UP * (C.Speed * (1 - u * u)) - held.flat * math.clamp((held.gap - C.StandOff) * 12, -6, 6))
		face(-held.flat)
		return
	end
	if u >= 1 or not isWall(hit) or not pushing or not free() then
		leave(false)
		clearShown()
		return
	end
	driveVector(UP * (C.Speed * (1 - u * u)) - wall.normal * pull(hit, C.StandOff))
	face(-wall.normal)
end

-- [WallScale] hand over hand: toward the wall is up, away from it down, sideways along it; no key, and you hang there
local function stepScale(dt, now)
	local half = root.Size.Y / 2 + hum.HipHeight
	local pos, n = root.Position, wall.normal
	local move = flat(hum.MoveDirection)
	local held = SCALE.hold(ray, pos, -n, SC.Reach + 0.6 + (wall.lean or 0))
	local up, side = move:Dot(-n), move:Dot(n:Cross(UP))
	if math.abs(up) < 0.25 then up = 0 end
	if math.abs(side) < 0.25 then side = 0 end
	if not free() then leave(false) clearShown() return end
	if side ~= 0 then
		local way = n:Cross(UP) * (side > 0 and 1 or -1)
		local inner = SCALE.hold(ray, pos, way, 1.7)
		if inner then
			held = inner -- an inner corner: on to the next wall
		elseif not held then
			held = SCALE.hold(ray, pos - n * 2.2 + way * 0.6, -way, 3.4) -- an outer corner: round it
			if held then held.gap = SC.StandOff end
		end
	end
	if up > 0 then
		local top = SCALE.over(ray, pos, -n, half, SC.Edge)
		if top then pullOver(top.to) return end
		local lip = held and SCALE.around(ray, pos, held, half)
		if lip then
			if #lip == 3 then pullOver(lip[3], lip) else wall.lip = lip end
			if state ~= "scale" then return end
		end
	end
	if wall.lip then -- out from under the lip and up its face
		local to = wall.lip[1]
		local d = to - pos
		if d.Magnitude < 0.4 then table.remove(wall.lip, 1) if not wall.lip[1] then wall.lip = nil end end
		if up <= 0 or now - (wall.lipAt or now) > 1.5 then wall.lip = nil end
		wall.lipAt = wall.lip and (wall.lipAt or now) or nil
		if wall.lip then driveVector(unit(d) * SC.Up * 1.3) return end
	end
	if not held or (grounded() and up <= 0 and now - t0 > 0.15) then
		if not held and tryVault(true) then return end
		lastWall, lastWallAt = nil, 0
		leave(false)
		clearShown()
		return
	end
	local turn = 1 - math.exp(-12 * dt)
	wall.normal, wall.part, wall.hold = unit(n:Lerp(held.flat, turn)), held.part, held
	if char:GetAttribute("Winded") then up, side = -SC.Winded / SC.Down, 0 end
	scaleVy = math.min(0, scaleVy + SC.Catch * dt)
	-- a ledge the feelers pass by can still catch the shoulders: no way up for a moment, and the body leans out round it
	local risen = (pos.Y - (wall.y or pos.Y - 1)) / math.max(dt, 1 / 240)
	wall.y = pos.Y
	wall.lean = math.clamp((wall.lean or 0) + (up > 0 and now - t0 > 0.15 and risen < SC.Up * up * 0.35 and 9 or -3) * dt, 0, SC.LeanMost)
	driveVector(SCALE.step(held, up, side, SC.StandOff + wall.lean) + UP * scaleVy)
	face(-wall.normal)
end

-- [WallScale] a body that is wedged is eased to the nearest place it fits. Nobody stays stuck.
local probe, over
local function fits(p)
	if not probe then
		probe = Instance.new("Part")
		probe.Size = Vector3.new(1.7, 4.4, 1.7)
		probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CanTouch, probe.Transparency = true, false, false, false, 1
		over = OverlapParams.new()
		over.FilterType = Enum.RaycastFilterType.Exclude
		over.RespectCanCollide = true
		over.MaxParts = 1
	end
	over.FilterDescendantsInstances = { char, probe }
	probe.CFrame = CFrame.new(p + UP * 0.2)
	probe.Parent = workspace
	local found = workspace:GetPartsInPart(probe, over)
	probe.Parent = nil
	return #found == 0
end
local function stepWedged(dt, now)
	local E = SC.Ease
	local pos = root.Position
	if easing then
		local u = math.min(1, (now - easing.at) / E.Time)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = root.CFrame.Rotation + easing.from:Lerp(easing.to, u)
		if u >= 1 then easing = nil end
		return
	end
	if next(holders) or hum.SeatPart or root.Anchored or elsewhere() then stillFor = 0 return end
	local onGround = grounded()
	if onGround and now - goodAt > 0.3 and (not good or (good - pos).Magnitude > 2) and not SCALE.shut(ray, pos) then good, goodAt = pos, now end
	if not still or (pos - still).Magnitude > E.Still then still, stillFor = pos, 0 return end
	if (onGround or state == "scale") and (hum.MoveDirection.Magnitude < 0.5 or state == "scale" and hum.MoveDirection:Dot(-wall.normal) < 0.25) then stillFor = 0 return end
	stillFor += dt
	if stillFor < (onGround and E.Push or E.After) then return end
	stillFor = 0
	if onGround and not SCALE.shut(ray, pos) then return end
	local to = SCALE.free(fits, ray, pos, good)
	if to then
		leave(false)
		clearShown()
		easing = { from = pos, to = to, at = now }
	end
end

local function stepSlide(dt, now)
	local S = CFG.Slide
	local time = now - t0
	if not grounded() then
		if time > 0.1 then
			leave(true)
			clearShown()
			if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
		end
		return
	end
	local floor = ray(root.Position, -UP * (root.Size.Y / 2 + hum.HipHeight + 1.5))
	local downhill = 0
	if floor then downhill = slideDir:Dot(flat(floor.Normal)) end
	slideSpeed = math.min(slideSpeed + (S.Slope * downhill - S.Friction) * dt, CFG.MaxSpeed)
	local move = flat(hum.MoveDirection)
	if move.Magnitude > 0.3 then
		local turn = slideDir:Cross(move.Unit).Y
		local a = math.clamp(turn, -1, 1) * S.Steer * dt
		slideDir = unit(CFrame.Angles(0, a, 0):VectorToWorldSpace(slideDir))
	end
	local blocked = ray(root.Position, slideDir * 2.2)
	if slideSpeed < S.EndSpeed or (time > S.MaxTime and downhill <= 0.05) or (not slideHeld and time > S.MinTime)
		or isWall(blocked) or not free() then
		leave(true)
		if hasCard("KeepTheSpeed") then keepUntil = clock() + MOVE.keep end -- [ElysiumCards]
		clearShown()
		return
	end
	drivePlane(slideDir * slideSpeed)
end

local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function stepVault(dt, now)
	local u = math.clamp((now - t0) / vault.time, 0, 1)
	if u >= 1 or not free() then
		local v = vault
		leave(false)
		root.AssemblyLinearVelocity = v.dir * v.speed + UP * (v.exitUp or 0)
		carry = math.clamp(v.speed - hum.WalkSpeed, 0, CFG.Carry.Max)
		carryDir = v.dir
		airDashes, climbed = 0, false
		if slideHeld then slideWanted = now end -- held through the vault: slide out of the landing
		return
	end
	-- the way forward keeps the speed of the run; the height eases in and out
	local u2 = math.min(1, u + dt / vault.time)
	local y
	if vault.points then -- [WallScale] round a lip: along the corners of the way
		local left, a = vault.length * u2, vault.from
		local p = vault.to
		for _, b in ipairs(vault.points) do
			local d = (b - a).Magnitude
			if left <= d then p = a:Lerp(b, left / math.max(d, 1e-3)) break end
			left -= d
			a = b
		end
		driveVector((p - root.Position) / math.max(dt, 1 / 240))
		face(vault.dir)
		return
	elseif vault.late then -- [WallScale] up first, then in
		y = vault.from.Y + (vault.to.Y - vault.from.Y) * smooth(u2 / 0.7)
	elseif vault.peak then
		-- an arc: up to the top over the near edge, down beyond the far one
		if u2 < 0.55 then
			y = vault.from.Y + (vault.peak - vault.from.Y) * smooth(u2 / 0.55)
		else
			local k = (u2 - 0.55) / 0.45
			y = vault.peak + (vault.to.Y - vault.peak) * k * k
		end
	else
		y = vault.from.Y + (vault.to.Y - vault.from.Y) * smooth(u2 / 0.85)
	end
	local ux = vault.late and smooth((u2 - 0.3) / 0.7) or u2 -- [WallScale]
	local target = Vector3.new(
		vault.from.X + (vault.to.X - vault.from.X) * ux,
		y,
		vault.from.Z + (vault.to.Z - vault.from.Z) * ux)
	local v = (target - root.Position) / math.max(dt, 1 / 240)
	if v.Magnitude > 90 then v = v.Unit * 90 end
	driveVector(v)
	face(vault.dir)
end

local function stepFree(dt, now)
	local isGrounded = grounded()
	local vel = root.AssemblyLinearVelocity
	if isGrounded then
		if not wasGrounded then
			-- landed
			local fall = -lastVy
			local speed = flat(vel).Magnitude
			if state == nil and fall >= CFG.Roll.Fall and speed >= CFG.MinSpeed * 0.6 and free() then
				carry = math.clamp(speed * CFG.Roll.Keep - hum.WalkSpeed, 0, CFG.Carry.Max)
				carryDir = unit(flat(vel))
				show("roll", CFG.Roll.Time)
			end
			if slideWanted > 0 and (slideHeld or now - slideWanted <= CFG.SlideBuffer) then startSlide() end
			slideWanted = 0
			LOCAL.dip(fall)
			if state == nil and now - wantJump <= CFG.JumpBuffer and free() then plainJump() end
			wantJump = 0
			lastVy = 0
		else
			jumped = false
		end
		airTime, airDashes, climbed = 0, 0, false
		dashHoldUntil = 0
	else
		airTime += dt
		if vel.Y > 12 then jumped = true end
		if now < dashHoldUntil and vel.Y < 0 and state == nil and not next(holders) then
			-- air dash: hold height while it lasts
			vel = Vector3.new(vel.X, 0, vel.Z)
			root.AssemblyLinearVelocity = vel
		end
		lastVy = vel.Y
	end
	wasGrounded = isGrounded
	if state then return end

	if free() then
		if not isGrounded and airTime > 0.08 then
			if tryWalls() then return end
			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < 6 and tryVault(true) then return end
			if hum.MoveDirection.Magnitude > 0.5 and vel.Y < -2 and hasCard("SecondHandhold") and tryVault(true, true) then return end -- [ElysiumCards]
		elseif isGrounded and char:GetAttribute("Sprinting") == true and flat(vel).Magnitude >= CFG.Vault.MinSpeed
			and hum.MoveDirection.Magnitude > 0.5 then
			if tryVault(false) then return end
		elseif isGrounded and hum.MoveDirection.Magnitude > 0.5 and flat(vel).Magnitude < SC.Mantle.Slow and not char:GetAttribute("Stance") then
			-- [WallScale] walked into a low edge: step or climb onto it, no sprint needed
			blockedFor += dt
			if blockedFor > SC.Mantle.After and tryVault(false) then blockedFor = 0 return end
		end
		if not isGrounded or flat(vel).Magnitude >= SC.Mantle.Slow then blockedFor = 0 end
	else
		carry = 0
	end

	-- carried momentum
	if carry > CFG.Carry.StopBelow then
		local move = flat(hum.MoveDirection)
		if isGrounded then
			if clock() >= keepUntil then carry = math.max(0, carry - CFG.Carry.Decay * dt) end -- [ElysiumCards]
			if move.Magnitude < 0.2 then carry = 0 end
		end
		if move.Magnitude > 0.2 then
			carryDir = unit(carryDir:Lerp(move.Unit, 1 - math.exp(-(isGrounded and 10 or 2.5) * dt)))
		end
		local ahead = ray(root.Position, carryDir * 2)
		if isWall(ahead) then carry = 0 end
		if carry > CFG.Carry.StopBelow and carryDir.Magnitude > 0 then
			drivePlane(carryDir * (hum.WalkSpeed + carry))
		else
			carry = 0
			driveOff()
		end
	else
		carry = 0
		driveOff()
	end
end

RunService.Heartbeat:Connect(function(dt)
	if not (char and root and hum and drive) or not root.Parent then return end
	if hum.Health <= 0 then
		-- nothing drives a body that has died
		if drive.Enabled or state then leave(false) clearShown() carry = 0 end
		return
	end
	dt = math.min(dt, 0.1)
	local now = clock()
	if state == "wallrun" then stepWallRun(dt, now)
	elseif state == "climb" then stepClimb(dt, now)
	elseif state == "scale" then stepScale(dt, now) -- [WallScale]
	elseif state == "slide" then stepSlide(dt, now)
	elseif state == "vault" then stepVault(dt, now) end
	stepFree(dt, now)
	stepWedged(dt, now) -- [WallScale]
	if shown and state == nil and (now >= shownUntil or shownUntil == math.huge) then clearShown() end
	local speed = root.AssemblyLinearVelocity.Magnitude
	LOCAL.speed, LOCAL.busy = flat(root.AssemblyLinearVelocity).Magnitude, state ~= nil
	setTrails(speed >= CFG.Fx.TrailFrom)
	stepRings()
end)

-- camera: wider at speed, tilted on a wall ------------------------------------------
-- Before the head-injury sway (ConditionClient, + 2) and the mining shake (+ 5): those take themselves off again next
-- frame, and find the look they had only when nothing moves the camera after them.
RunService:BindToRenderStep("ParkourCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local cam = workspace.CurrentCamera
	if not (cam and root and root.Parent) then return end
	local C = CFG.Camera
	local speed = flat(root.AssemblyLinearVelocity).Magnitude
	local k = 1 - math.exp(-C.Smooth * dt)
	local wantFov = C.Fov * math.clamp((speed - C.FovFrom) / (C.FovTo - C.FovFrom), 0, 1)
	local wasWide = fovExtra > 0.05 or fovSprint ~= nil
	fovExtra += (wantFov - fovExtra) * k
	-- CombatClient owns the base and eases its own sprint widening. While the speed widening lies on top this has
	-- to ease that part too: switched on at once it jumps by all of SPRINT_FOV in one frame.
	local sprintTo = char:GetAttribute("Sprinting") == true and SPRINT_FOV or 0
	if fovExtra > 0.05 or fovSprint and math.abs(fovSprint - sprintTo) > 0.05 then
		fovSprint = fovSprint or math.clamp(cam.FieldOfView - BASE_FOV, 0, SPRINT_FOV)
		fovSprint += (sprintTo - fovSprint) * k
		cam.FieldOfView = BASE_FOV + fovSprint + fovExtra
	elseif wasWide then
		fovSprint = nil
		cam.FieldOfView = BASE_FOV + sprintTo
	end
	local wantRoll = 0
	if state == "wallrun" and wall then wantRoll = -wall.side * C.Roll end
	camRoll += (wantRoll - camRoll) * k
	if math.abs(camRoll) > 0.05 then
		cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(camRoll))
	end
	-- the landing is felt in the eye too, softly and once
	if camDip ~= 0 or camDipV ~= 0 then
		local h = math.min(dt, 0.05) / 4
		for _ = 1, 4 do
			camDipV -= (C.DipRate * C.DipRate * camDip + 2 * C.DipDamp * C.DipRate * camDipV) * h
			camDip += camDipV * h
		end
		camDip = math.min(camDip, C.DipMost)
		if math.abs(camDip) < 0.002 and math.abs(camDipV) < 0.02 then camDip, camDipV = 0, 0 end
		if cam.CameraType == Enum.CameraType.Custom then cam.CFrame -= UP * camDip end
	end
	TRAVEL.step(dt, char, root, hum) -- the wide view while roaming comes last
	CLEAR.step(dt, char, root) -- then nothing green may hide the player
end)

-- character ---------------------------------------------------------------------
local function onCharacter(c)
	char, root, hum, drive = c, nil, nil, nil
	state, wall, vault, shown = nil, nil, nil, nil
	LOCAL.state = nil
	carry, airTime, airDashes, climbed, wasGrounded = 0, 0, 0, false, true
	table.clear(holders)
	local r = c:WaitForChild("HumanoidRootPart", 10)
	local h = c:WaitForChild("Humanoid", 10)
	if not (r and h) or player.Character ~= c then return end
	attach = Instance.new("Attachment")
	attach.Name = "ParkourAttachment"
	attach.Parent = r
	local lv = Instance.new("LinearVelocity")
	lv.Name = "ParkourDrive"
	lv.Attachment0 = attach
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 1e6
	lv.Enabled = false
	lv.Parent = r
	rayParams.FilterDescendantsInstances = { c }
	root, hum, drive = r, h, lv
	autoRotate, holding = h.AutoRotate, false
	trailsOn = false
	task.defer(buildTrails)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end
