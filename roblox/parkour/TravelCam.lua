--!strict
-- TravelCam: a wider, lower camera while roaming; the normal camera as soon as you fight or are hit.
-- The figure stands in the middle, always (the user's word, Dec 24). In a fight the view swings up a little and back round the figure, so the opponent's weapon can be read over the shoulder.
-- Dependencies: ClearView (trees never push the view), ElysiumUI (settings TravelCamera, ReducedMotion), the default Roblox camera, attributes CombatState, CombatPhase, Parkour, Sprinting, Traverse.
-- API: Start() once; step(dt, char, root, hum) by ParkourClient, last in its camera step (before the head-injury sway);
--      lens() / setLens(value) = the field of view the rest of the game wants, for code that writes it while a frame is drawn (MountClient).
-- Off until Lighting has the attribute TravelCam = 1.
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CLEAR = require(ReplicatedStorage:WaitForChild("ClearView")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
if UI.Settings.TravelCamera == nil then UI.Settings.TravelCamera = true end

local CFG = {
	Back = 15, -- studs further back than the player's own zoom
	SprintBack = 10, -- a little less while sprinting, so running keeps its speed
	Up = 4.2, -- camera and aim rise together, so the figure stands lower in the picture
	Side = 0, -- studs to the side: none, the figure stays in the middle
	Fov = 55, -- narrower lens: far places grow against the figure (normal 70)
	-- the player's own zoom decides how much of this is laid on: nothing when close, less when already far
	ZoomFrom = 5, ZoomFull = 10, ZoomLess = 20, ZoomNone = 45,
	-- how fast each thing settles (seconds until nearly there); all of them start and stop softly
	OpenOver = 3.5, OpenTime = 2.8, FightTime = 0.8, CloseTime = 2.2, OffsetTime = 3, -- (OpenOver: the seconds over which the goal itself moves, so the opening starts from nothing)
	FightTilt = 12, FightBack = 2, -- in a fight: degrees the view swings up round the figure and looks down more, and studs further back
	TiltLow = -60, TiltFull = -20, TiltFade = -5, TiltHigh = 25, -- between the middle two (degrees up) all of it; none for whoever looks steeply down, or up at something tall
	FightSide = 0, FightUp = 0, FightIn = 1.2, FightOut = 2.6, -- studs aside and up without turning (both take the figure out of the middle), and the seconds it takes to go there and back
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
	Shoulder = 0.9, -- in a passage: distance kept between the shoulder view and the wall beside or the ceiling above, before the view has to come closer
	WallSoft = 6, WallHard = 22, WallOut = 3.2, -- how quickly each of them moves it, and the seconds in which it goes back
	ZoomRate = 6, -- the player's zoom is followed softly
	-- even running (see `steady`); TC_Steady = 0 shows the bare engine for comparison
	Steady = 1, PhysicsRate = 240, -- Roblox moves bodies in whole steps of 1/240 s, so 3, 4 or 5 of them fall into a picture
	SteadyFrom = 4, SteadyMost = 0.35, -- from this speed on, and never more studs than this
	RiseRate = 12, RiseAir = 40, RiseMost = 0.8, -- how closely the view follows height on the ground and in a jump, and the studs it may trail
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
local guard: Glide = { x = 0, v = 0 } -- how far it stands over the shoulder, 0 to 1
local turn: Glide = { x = 0, v = 0 } -- degrees a second the view is rising or sinking by itself
local lastFight, lastTouch, lastParkour, walkedFor, nextLook = -99, -99, -99, 0, 0
local roof, roofSince, tall = false, 0, 0
local health = math.huge
local room: Glide = { x = 1, v = 0 } -- share of the way back that no wall takes
local beside: Glide = { x = 1, v = 0 } -- share of the way to the side, and up, that no wall or ceiling takes
local above: Glide = { x = 1, v = 0 }
local lastPitch = nil :: number?
local lastLook, swing = Vector3.zAxis, 0 -- how fast the view turns sideways, smoothed (radians a second)
local tilted, tiltAxis = 0, Vector3.xAxis -- our own look down, taken off again before Roblox's camera reads the look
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

-- a wall, a rock, the ground: something that moves the view (not a person, a post or a tree)
local function solid(part: BasePart): boolean
	local size = part.Size
	return part.Name ~= "Trunk" and (part:IsA("Terrain") or math.min(size.X, size.Z) >= CFG.Thin or math.max(size.X, size.Z) >= CFG.Thin * 2)
end

-- how much of the way back is free; thin things and trees are looked past
local function freeWay(from: Vector3, way: Vector3, radius: number): number
	local start, left = from, way
	for _ = 1, 4 do
		local hit = workspace:Spherecast(start, radius, left, params)
		if not hit then return 1 end
		local part = hit.Instance :: BasePart
		if part.Name == "Trunk" then
			CLEAR.mark(part)
		elseif solid(part) then
			return math.clamp(((start - from).Magnitude + hit.Distance - v("Skin")) / way.Magnitude, 0.05, 1)
		end
		local past = hit.Distance + 1.5
		if past >= left.Magnitude then return 1 end
		start += left.Unit * past
		left -= left.Unit * past
	end
	return 1
end

-- How much of a step sideways or up is free, with a little room to spare; quickly in, slowly out. used: what the view already
-- takes of that way. Second result: the room between the view and that wall.
local function freeStep(g: Glide, from: Vector3, way: Vector3, used: number, dt: number): (number, number)
	local long = way.Magnitude
	if long < 0.05 then return g.x, math.huge end
	local keep = v("Shoulder")
	local hit = workspace:Raycast(from, way.Unit * (used + long + v("Wide")), params)
	if hit and not solid(hit.Instance :: BasePart) then hit = nil end
	local free = if hit then math.clamp((hit.Distance - used - keep) / long, 0, 1) else 1
	if free < g.x then
		g.x += (free - g.x) * (1 - math.exp(-dt * v("WallSoft")))
		g.v = 0
	else
		glide(g, free, v("WallOut"), dt)
	end
	return g.x, if hit then hit.Distance - used - g.x * long else math.huge
end

-- Even running. The engine moves the body in whole physics steps, but a picture lasts no whole number of them: at 60 a
-- second the run advances by 3, 4 or 5 steps, a jitter of 25 to 33 % that the camera copies. The missing (or surplus)
-- part of a step is laid on again, on the shown body and the view alike. Only looks: the root part, its speed and
-- everything the server sees stay as they are. Heights are followed softly, so plate edges and folds in the ground don't knock the view.
local owed, even = 0, 1 / 60 -- seconds the shown world is ahead of the physics; how long a picture lasts, smoothed
local lastPos, lastVel = nil :: Vector3?, Vector3.zero
local rise0, riseV = 0, 0
local stuck = 0 -- pictures in a row without a move although the body has speed: it pushes against something
-- The body is shown a little aside from its root. Characters have Motor6Ds or Roblox's newer AnimationConstraints (the
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
-- Root: the whole figure goes aside for the picture alone and is back in its place before the next physics step, so speed, hits and
-- the server never see it (Dec 24 in Studio: today's joints obey neither an attachment nor a pose set this late in the frame)
local WAYS = { "C0", "Attachment", "Transform", "Root", "none" }
local rootAside, rootTrue, rootShown = nil :: BasePart?, CFrame.identity, CFrame.identity
local function rootBack()
	local r = rootAside
	if not r then return end
	rootAside = nil
	if not r.Parent then return end
	local at = r.CFrame
	r.CFrame = if at == rootShown then rootTrue else at + (rootTrue.Position - rootShown.Position) -- (moved by someone since: their word counts)
end
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
local hipsRest, hipsSet = CFrame.identity, nil :: CFrame?
local way, wayTried, wayWorked, wayKept = 1, 0, 0, false
local asideNow = Vector3.zero

local function readHips(): CFrame
	if WAYS[way] == "C0" then return hips.C0 end
	return if WAYS[way] == "Attachment" then hips.Attachment0.CFrame else hips.Transform
end
local function writeHips(cf: CFrame)
	if WAYS[way] == "C0" then
		hips.C0 = cf
	elseif WAYS[way] == "Attachment" then
		hips.Attachment0.CFrame = cf
	else
		hips.Transform = cf
	end
end
-- a way that suits this kind of joint
local function nextWay(char: Model, root: BasePart, from: number)
	way, wayTried, wayWorked, wayKept, hipsSet = from, 0, 0, false, nil
	local kind = if hips and hips:IsA("Motor6D") then 1 elseif hips and hips:IsA("AnimationConstraint") and hips.Attachment0 and hips.Attachment0.Parent == root then 2 else 4
	if way < kind or (kind == 1 and way == 2) then way = if kind == 1 and way == 2 then 3 else kind end
	char:SetAttribute("SteadyBy", WAYS[way]) -- to be read while testing
end

-- returns whether the body follows
local function showBody(char: Model, root: BasePart, by: Vector3): boolean
	if hipsOf ~= char or not (hips and hips.Parent) then
		hipsOf, asideNow = char, Vector3.zero
		low = char:FindFirstChild("LowerTorso") :: BasePart?
		hips = low and low:FindFirstChild("Root")
		nextWay(char, root, 1)
	end
	if WAYS[way] == "none" then return false end
	local still = by.Magnitude < 0.004
	if WAYS[way] == "Root" then
		rootBack()
		if still then return true end
		local before = (low :: BasePart).Position
		rootAside, rootTrue = root, root.CFrame
		root.CFrame = rootTrue + by
		rootShown = root.CFrame
		if not wayKept and by.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - before - by).Magnitude < by.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				wayKept = wayWorked >= 4
				if not wayKept then
					rootBack()
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
		return true
	end
	if still and not hipsSet then return true end
	-- whoever else sets the joint's rest wins; the pose of an animated joint is new every frame anyway
	local now = readHips()
	if not hipsSet or now ~= hipsSet then hipsRest = now end
	local was = (low :: BasePart).Position
	if still then
		writeHips(hipsRest)
		hipsSet, asideNow = nil, Vector3.zero
		return true
	end
	local lay = root.CFrame:VectorToObjectSpace(by)
	if WAYS[way] == "Transform" then
		local rest = if hips:IsA("Motor6D") then hips.C0 else hips.Attachment0.CFrame
		lay = rest:VectorToObjectSpace(lay)
	end
	writeHips(CFrame.new(lay) * hipsRest)
	hipsSet = readHips()
	if not wayKept then
		local want = if WAYS[way] == "Transform" and hipsRest == now then by else by - asideNow
		if want.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - was - want).Magnitude < want.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				if wayWorked >= 4 then
					wayKept = true
				else
					writeHips(hipsRest)
					asideNow = Vector3.zero
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
	end
	asideNow = by
	return true
end

local function steady(dt: number, cam: Camera, char: Model, root: BasePart, hum: Humanoid)
	local pos, vel, was = root.Position, root.AssemblyLinearVelocity, lastPos
	lastPos = pos
	local own = v("Steady") > 0 and cam.CameraType == Enum.CameraType.Custom and hum.Health > 0 and not hum.SeatPart and not root.Anchored
	if not own or hipsOf ~= char or not was or (pos - was).Magnitude > 6 then -- a new body, a seat, a scene, a leap through space
		owed, rise0, riseV, lastVel = 0, pos.Y, 0, vel
		showBody(char, root, Vector3.zero)
		return
	end
	-- a hitch is shown as what it is, the small wobble of the clock is not
	local odd = math.abs(dt - even) > even * 0.35
	even += (dt - even) * (if odd then 0.25 else 0.08)
	local mean, moved = (vel + lastVel) / 2, pos - was
	lastVel = vel
	local speed, by = mean.Magnitude, Vector3.zero
	if speed > v("SteadyFrom") then
		local took = moved:Dot(mean) / (speed * speed) -- seconds of physics in this step
		local aside = (moved - mean * took).Magnitude
		stuck = if moved.Magnitude < 0.01 then stuck + 1 else 0
		if stuck > 1 or math.abs(took - dt) > 0.01 or aside > 0.35 * moved.Magnitude + 0.02 then
			took = if odd then dt else even -- pushed, stopped or set down by something else: nothing to even out
		else
			local rate = v("PhysicsRate")
			took = math.round(took * rate) / rate
		end
		owed = (owed + (if odd then dt else even) - took) * math.exp(-1.5 * dt)
		owed = math.clamp(owed, -0.014, 0.014)
		by = vel * owed
		if by.Magnitude > v("SteadyMost") then by = by.Unit * v("SteadyMost") end
	else
		owed *= math.exp(-12 * dt)
		by = vel * owed
	end
	if not showBody(char, root, by) then by = Vector3.zero end -- never one without the other
	-- height: runs up a slope without trailing, takes a fold or an edge as a soft curve
	local y, most = pos.Y + by.Y, v("RiseMost")
	local w = v("RiseRate") + (v("RiseAir") - v("RiseRate")) * smooth(15, 35, math.abs(vel.Y))
	local h = dt / 4
	for _ = 1, 4 do
		local off = y - rise0
		riseV += w * w * off * h
		rise0 += (riseV + 2 * w * off) * h
	end
	rise0 = math.clamp(rise0, y - most, y + most)
	cam.CFrame += Vector3.new(by.X, rise0 - pos.Y, by.Z)
end

local TravelCam = {}
local place
function TravelCam.step(dt: number, char: Model, root: BasePart, hum: Humanoid)
	local cam = workspace.CurrentCamera
	if not cam then return end
	rootBack() -- (normally long done)
	place(dt, char, root, hum)
	steady(math.clamp(dt, 1e-3, 0.1), cam, char, root, hum)
end

function place(dt: number, char: Model, root: BasePart, hum: Humanoid) -- where the view stands
	local cam = workspace.CurrentCamera
	if not cam then return end
	dt = math.min(dt, 0.1)
	local now = os.clock()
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
		guard.x, guard.v = 0, 0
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
	local g = math.clamp(glide(guard, if calm or hum.Health <= 0 then 0 else 1, if calm then v("FightOut") else v("FightIn"), dt), 0, 1)
	local ownZoom = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	if e < 0.001 and g < 0.001 then
		lastPitch, zoom, risen, room.x, room.v = nil, ownZoom, 0, 1, 0
		beside.x, beside.v, above.x, above.v = 1, 0, 1, 0
		return
	end
	zoom += (ownZoom - zoom) * (1 - math.exp(-dt * v("ZoomRate")))
	local close = smooth(v("ZoomFrom"), v("ZoomFull"), zoom)
	e *= close
	g *= close
	local far = e * (1 - smooth(v("ZoomLess"), v("ZoomNone"), zoom))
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
	-- in a doorway, a passage or under a low ceiling the view gives up its place over the shoulder first and comes closer only after that
	local overSide = cf.RightVector * (side.x * e + v("FightSide") * g)
	local overUp = Vector3.yAxis * (up.x * e + v("FightUp") * g)
	local base = cf.Position - focus - cf.LookVector * (back.x * far + v("FightBack") * g)
	local level = Vector3.new(base.X, 0, base.Z).Magnitude
	local tilt = v("FightTilt") * g * math.clamp((pitch - v("TiltLow")) / (v("TiltFull") - v("TiltLow")), 0, 1) * math.clamp((v("TiltHigh") - pitch) / (v("TiltHigh") - v("TiltFade")), 0, 1)
	local climb = level * math.sin(math.rad(tilt)) -- how much higher the swing brings the view
	local upShare, upRoom = freeStep(above, focus, overUp + Vector3.yAxis * climb, math.max(0, base.Y), dt)
	overUp *= upShare
	tilt *= upShare
	local sideShare, sideRoom = freeStep(beside, focus, overSide, 0, dt)
	overSide *= sideShare
	local wide = math.clamp(math.min(upRoom, sideRoom) - 0.2, v("Probe"), v("Wide")) -- (a wall the view runs along is no wall in its way)
	tilted, tiltAxis = math.rad(tilt), cf.RightVector
	local swung = CFrame.fromAxisAngle(tiltAxis, -tilted)
	local dir = swung * base + overSide + overUp
	local limit, soft = freeWay(focus, dir, v("Probe")), freeWay(focus, dir, wide)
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
	cam.CFrame = CFrame.new(cf.Position:Lerp(focus + dir * room.x, smooth(0, 0.2, math.max(e, g)))) * swung * cf.Rotation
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
	RunService.PreSimulation:Connect(rootBack)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if lens and cam and cam.FieldOfView == shown then cam.FieldOfView = lens end -- (else a tween set a new one since: that one counts)
		lens = nil
	end)
	-- Roblox's camera starts each frame from the look it finds, so our own look down comes off just before it runs; until then
	-- everything that aims by the view (hook, hands on things) sees what the player sees
	RunService:BindToRenderStep("TravelCamOff", Enum.RenderPriority.Camera.Value - 1, function()
		if tilted == 0 then return end
		local cam = workspace.CurrentCamera
		if cam and cam.CameraType == Enum.CameraType.Custom then
			cam.CFrame = CFrame.new(cam.CFrame.Position) * CFrame.fromAxisAngle(tiltAxis, tilted) * cam.CFrame.Rotation -- (turned from outside, so a shake or sway on top of it stays whole)
		end
		tilted = 0
	end)
end

return TravelCam
