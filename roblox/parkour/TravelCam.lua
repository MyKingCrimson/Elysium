--!strict
-- TravelCam: a wider, lower camera while roaming; the normal camera as soon as you fight or are hit.
-- Dependencies: ElysiumUI (settings TravelCamera, ReducedMotion), the default Roblox camera, attributes CombatState, CombatPhase, Parkour, Sprinting, Traverse.
-- API: Start() once; step(dt, char, root, hum) by ParkourClient, last in its camera step (before the head-injury sway);
--      lens() / setLens(value) = the field of view the rest of the game wants, for code that writes it while a frame is drawn (MountClient).
-- Off until Lighting has the attribute TravelCam = 1.
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
if UI.Settings.TravelCamera == nil then UI.Settings.TravelCamera = true end

local CFG = {
	Back = 15, -- studs further back than the player's own zoom
	SprintBack = 10, -- a little less while sprinting, so running keeps its speed
	Up = 4.2, -- camera and aim rise together, so the figure stands lower in the picture
	Side = 5, -- figure left of the middle, the road and the place get the middle
	Fov = 55, -- narrower lens: far places grow against the figure (normal 70)
	-- the player's own zoom decides how much of this is laid on: nothing when close, less when already far
	ZoomFrom = 5, ZoomFull = 10, ZoomLess = 20, ZoomNone = 45,
	-- how fast each thing settles (seconds until nearly there); all of them start and stop softly
	OpenOver = 3.5, OpenTime = 2.8, FightTime = 0.8, CloseTime = 2.2, OffsetTime = 3, -- (OpenOver: the seconds over which the goal itself moves, so the opening starts from nothing)
	WalkFirst = 2, MoveFrom = 5, -- seconds on the move (faster than MoveFrom studs/s, also on a horse) before the view opens; standing takes the count back at half speed
	FightHold = 8, -- quiet seconds after a fight before it may open again
	Roof = 45, RoofHold = 1.2, -- something overhead this near and this long = indoors; a branch or gate in passing changes nothing
	ParkourHold = 1.2, -- seconds after a wall run, vault or climb before the view moves sideways again
	-- while it opens, the view rises a little towards the horizon or tall things ahead: one movement, once, and any steering ends it
	Pitch = -1.5, LookUp = 0.42, LookMax = 9, LookFar = 700,
	LookMost = 10, -- degrees at most
	LookLow = -32, LookHigh = 14, -- a view steeper than this was chosen on purpose and stays
	Skin = 1, Thin = 2.5, -- distance kept from walls; posts thinner than this never move the camera
	Probe = 0.6, Wide = 2.4, -- the wide probe draws the view in gently before a wall is reached, the narrow one is the limit
	Ahead = 0.35, AheadMost = 0.4, -- on the move or while the view turns, the walls of this many seconds from now draw it in by up to this share
	WallSoft = 6, WallHard = 22, WallOut = 3.2, -- how quickly each of them moves it, and the seconds in which it goes back
	ZoomRate = 6, -- the player's zoom is followed softly
	-- a tree never pushes the view to and fro: its trunk turns see-through while it stands in the way
	TreeFade = 0.75, TreeIn = 14, TreeOut = 5, TreeNear = 9, -- how see-through, how quickly (per second), and how near a trunk behind you already counts
}
-- values can be tried live: Lighting attributes TC_Back, TC_Up, TC_Side, TC_Fov ... 
local function v(k: string): number
	local a = Lighting:GetAttribute("TC_" .. k)
	return if type(a) == "number" then a else (CFG :: any)[k]
end

-- a value on a critically damped spring: moves off softly, arrives softly, never swings past, never jumps when the goal changes
type Glide = { x: number, v: number }
local function glide(g: Glide, goal: number, seconds: number, dt: number): number
	local rate = 5.8 / math.max(seconds, 0.05)
	local off = g.x - goal
	local push = (g.v + rate * off) * dt
	local fade = math.exp(-rate * dt)
	g.x, g.v = goal + (off + push) * fade, (g.v - rate * push) * fade
	return g.x
end
local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local open: Glide = { x = 0, v = 0 }
local aim, backTo = 0, CFG.Back -- the goal of `open` on its way to 1; how far back it stands while roaming
local back: Glide = { x = CFG.Back, v = 0 }
local side: Glide = { x = CFG.Side, v = 0 }
local up: Glide = { x = CFG.Up, v = 0 }
local turn: Glide = { x = 0, v = 0 } -- degrees a second the view is rising or sinking by itself
local lastFight, lastTouch, lastParkour, walkedFor, nextLook = -99, -99, -99, 0, 0
local roof, roofSince, tall = false, 0, 0
local health = math.huge
local room: Glide = { x = 1, v = 0 } -- share of the way back that no wall takes
local lastPitch = nil :: number?
local lastLook, swing = Vector3.zAxis, 0 -- how fast the view turns sideways, smoothed (radians a second)
local lens, shown = nil :: number?, 0 -- the lens the rest of the game wants; ours lies on top only while the frame is drawn
local zoom = CFG.ZoomFull
local rise, risen = 0, 0 -- degrees the view rises over this opening, and how far it had opened at the last frame
local running = false -- the view is open or on its way
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- only the player's OWN fighting closes the view, so the camera never gives away somebody hiding nearby
local QUIET = { [""] = true, idle = true, none = true, sprint = true, run = true, walk = true, dash = true }
local function fighting(char: Model): boolean
	local s, p = char:GetAttribute("CombatState"), char:GetAttribute("CombatPhase")
	return (s ~= nil and not QUIET[string.lower(tostring(s))]) or (p ~= nil and not QUIET[string.lower(tostring(p))])
end

local trunks: { [BasePart]: { seen: number, fade: number } } = {}
local near = OverlapParams.new()
near.FilterType = Enum.RaycastFilterType.Exclude
local nextNear = 0
local function inTheWay(part: BasePart)
	local t = trunks[part]
	if t then t.seen = os.clock() else trunks[part] = { seen = os.clock(), fade = 0 } end
end
local function fadeTrunks(dt: number, now: number)
	for part, t in trunks do
		local goal = if now - t.seen < 0.25 and part.Parent then CFG.TreeFade else 0
		t.fade += (goal - t.fade) * (1 - math.exp(-dt * (if goal > 0 then CFG.TreeIn else CFG.TreeOut)))
		if goal == 0 and t.fade < 0.02 then
			part.LocalTransparencyModifier = 0
			trunks[part] = nil
		else
			part.LocalTransparencyModifier = t.fade
		end
	end
end

-- how much of the way back is free; thin things and trees are looked past
local function freeWay(from: Vector3, way: Vector3, radius: number): number
	local start, left = from, way
	for _ = 1, 4 do
		local hit = workspace:Spherecast(start, radius, left, params)
		if not hit then return 1 end
		local size = (hit.Instance :: BasePart).Size
		local tree = hit.Instance.Name == "Trunk"
		if tree then
			inTheWay(hit.Instance :: BasePart)
		elseif hit.Instance:IsA("Terrain") or math.min(size.X, size.Z) >= CFG.Thin or math.max(size.X, size.Z) >= CFG.Thin * 2 then
			return math.clamp(((start - from).Magnitude + hit.Distance - v("Skin")) / way.Magnitude, 0.05, 1)
		end
		local past = hit.Distance + 1.5
		if past >= left.Magnitude then return 1 end
		start += left.Unit * past
		left -= left.Unit * past
	end
	return 1
end

local TravelCam = {}
function TravelCam.step(dt: number, char: Model, root: BasePart, hum: Humanoid)
	local cam = workspace.CurrentCamera
	if not cam then return end
	dt = math.min(dt, 0.1)
	local now = os.clock()
	if next(trunks) then fadeTrunks(dt, now) end
	local moving = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > v("MoveFrom")
	-- own fighting, or being hit by anyone, brings the normal camera back
	if fighting(char) or hum.Health < health then lastFight = now end
	health = hum.Health
	local calm = now - lastFight > v("FightHold")
	walkedFor = if calm then math.clamp(walkedFor + (if moving then dt else -dt / 2), 0, v("WalkFirst")) else 0

	if now >= nextLook then
		nextLook = now + 0.3
		local seat = hum.SeatPart
		params.FilterDescendantsInstances = { char, seat and (seat:FindFirstAncestorWhichIsA("Model") or seat) or char } -- the horse is no wall either
		local covered = workspace:Raycast(root.Position, Vector3.yAxis * v("Roof"), params) ~= nil
		if covered == roof then roofSince = now elseif now - roofSince > v("RoofHold") then roof, roofSince = covered, now end
		-- how high does the world stand straight ahead? four rays, about three times a second
		local flat = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		tall = 0
		if walkedFor > 0 and not running and flat.Magnitude > 0.1 then -- only wanted at the moment the view opens
			for _, deg in { 26, 20, 14, 8 } do
				local a = math.rad(deg)
				if workspace:Raycast(root.Position + Vector3.yAxis * 3, (flat.Unit * math.cos(a) + Vector3.yAxis * math.sin(a)) * v("LookFar"), params) then
					tall = deg
					break
				end
			end
		end
	end

	if cam.CameraType ~= Enum.CameraType.Custom then -- a scene or menu holds the camera
		open.x, open.v, aim, turn.x, turn.v, lastPitch, running, walkedFor = 0, 0, 0, 0, 0, nil, false, 0
		return
	end
	-- it takes a walk to open, but standing still does not close it
	local may = UI.Settings.TravelCamera and Lighting:GetAttribute("TravelCam") == 1 and hum.Health > 0 and calm and not roof
	local on = may and (running or walkedFor >= v("WalkFirst"))
	if on and not running then
		-- a view steeper than LookLow or LookHigh was chosen on purpose and stays
		local pitch = math.deg(math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1)))
		local to = math.clamp(math.max(-v("Pitch"), tall * v("LookUp")), 0, v("LookMax"))
		rise = if UI.Settings.ReducedMotion or pitch < v("LookLow") or pitch > v("LookHigh") then 0 else math.clamp(to - pitch, -v("LookMost"), v("LookMost"))
	end
	running = on == true
	local settle = if on then v("OpenTime") elseif calm then v("CloseTime") else v("FightTime")
	aim = if on then math.min(1, math.max(aim, open.x) + dt / v("OpenOver")) else 0
	local e = math.clamp(glide(open, aim, settle, dt), 0, 1)
	local ownZoom = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	if e < 0.001 then
		lastPitch, zoom, risen, room.x, room.v = nil, ownZoom, 0, 1, 0
		return
	end
	zoom += (ownZoom - zoom) * (1 - math.exp(-dt * v("ZoomRate")))
	e *= smooth(v("ZoomFrom"), v("ZoomFull"), zoom)
	local far = e * (1 - smooth(v("ZoomLess"), v("ZoomNone"), zoom))
	-- trunks just behind the player, before the default camera is stopped by one
	if now >= nextNear then
		nextNear = now + 0.1
		near.FilterDescendantsInstances = { char }
		local back = -cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		for _, part in workspace:GetPartBoundsInRadius(root.Position + back * 4, v("TreeNear"), near) do
			if part.Name == "Trunk" and part.CanCollide then
				local to = (part.Position - root.Position) * Vector3.new(1, 0, 1)
				local along = to:Dot(back)
				if along > 0 and (to - back * along).Magnitude < v("TreeNear") / 2 then inTheWay(part) end
			end
		end
	end
	lens = cam.FieldOfView
	cam.FieldOfView += (v("Fov") - 70) * e
	shown = cam.FieldOfView

	local parkour, hook = char:GetAttribute("Parkour") ~= nil, char:GetAttribute("Traverse") ~= nil
	if parkour then lastParkour = now end
	local busy = hook or now - lastParkour < v("ParkourHold")
	local time = v("OffsetTime")
	if moving then backTo = if char:GetAttribute("Sprinting") == true then v("SprintBack") else v("Back") end -- stopping moves nothing
	glide(back, backTo, time, dt)
	glide(side, if busy then 0 else v("Side"), time, dt)
	glide(up, if hook then 0 else v("Up"), time, dt)

	-- the view rises with the opening and only then; whoever steers has it to themselves
	local cf = cam.CFrame
	local pitch = math.deg(math.asin(math.clamp(cf.LookVector.Y, -1, 1)))
	if lastPitch and math.abs(pitch - lastPitch) > 0.05 then lastTouch = now end
	if now - lastTouch < 0.1 or busy then rise = 0 end
	glide(turn, if on then rise * math.max(0, open.x - risen) / dt else 0, 0.3, dt)
	risen = open.x
	if math.abs(turn.x) > 0.01 then
		cf *= CFrame.Angles(math.rad(turn.x * dt), 0, 0)
		pitch += turn.x * dt
	end
	lastPitch = pitch

	-- only our own offset is added, so the landing dip and other camera moves stay
	local focus = cam.Focus.Position
	local dir = cf.Position - focus - cf.LookVector * back.x * far + cf.RightVector * side.x * e + Vector3.yAxis * up.x * e
	local limit, soft = freeWay(focus, dir, v("Probe")), freeWay(focus, dir, v("Wide"))
	-- round a corner the wall comes from the side: look where the camera will stand in a moment
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	swing += (math.clamp(lastLook:Angle(look, Vector3.yAxis) / math.max(dt, 1 / 240), -4, 4) - swing) * (1 - math.exp(-dt * 10))
	lastLook = look
	local ahead = v("Ahead")
	local step = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * ahead
	if math.abs(swing) > 0.3 or step.Magnitude > 1.5 then
		if step.Magnitude < 0.1 or not workspace:Raycast(focus, step, params) then
			local later = freeWay(focus + step, CFrame.Angles(0, swing * ahead, 0) * dir, v("Probe"))
			soft = math.min(soft, math.max(later, 1 - v("AheadMost")))
		end
	end
	local free = math.min(limit, soft)
	if free < room.x then
		room.x += (free - room.x) * (1 - math.exp(-dt * v(if limit < room.x then "WallHard" else "WallSoft")))
		room.v = 0
	else
		glide(room, free, v("WallOut"), dt)
	end
	-- the wall check fades in with the view: with a wall right behind, nothing jumps when it starts to open
	cam.CFrame = CFrame.new(cf.Position:Lerp(focus + dir * room.x, smooth(0, 0.2, e))) * cf.Rotation
end

function TravelCam.lens(): number
	return lens or workspace.CurrentCamera.FieldOfView
end

function TravelCam.setLens(value: number)
	local cam = workspace.CurrentCamera
	if lens then
		cam.FieldOfView += value - lens
		lens, shown = value, cam.FieldOfView
	else
		cam.FieldOfView = value
	end
end

local started = false
function TravelCam.Start()
	if started then return end
	started = true
	UserInputService.InputChanged:Connect(function(i)
		local steering = i.UserInputType == Enum.UserInputType.Touch or i.KeyCode == Enum.KeyCode.Thumbstick2
			or (i.UserInputType == Enum.UserInputType.MouseMovement and UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default)
		if steering and i.Delta.Magnitude > 0.2 then lastTouch = os.clock() end
	end)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if lens and cam and cam.FieldOfView == shown then cam.FieldOfView = lens end -- (else a tween set a new one since: that one counts)
		lens = nil
	end)
end

return TravelCam
