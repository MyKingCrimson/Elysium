--!strict
-- TravelCam: a wider, lower camera while roaming; the normal camera as soon as you fight or are hit.
-- Dependencies: ElysiumUI (settings TravelCamera, ReducedMotion), the default Roblox camera, attributes CombatState, CombatPhase, Parkour, Sprinting, Traverse.
-- API: TravelCam.Start() once; TravelCam.step(dt, char, root, hum) every frame, after the movement camera and before grass, sky and the head-injury sway.
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
if UI.Settings.TravelCamera == nil then UI.Settings.TravelCamera = true end

local CFG = {
	Back = 15, -- studs further back than the player's own zoom
	Up = 4.2, -- camera and aim rise together, so the figure stands lower in the picture
	SprintBack = 8, -- less while sprinting, so running keeps its speed
	ParkourHold = 0.6, -- seconds after a wall run, vault or climb before the view moves sideways again
	Side = 5, -- figure left of the middle, the road and the place get the middle
	Fov = 55, -- narrower lens: far places grow against the figure (normal 70)
	Pitch = -1.5, -- the view drifts to this many degrees below the horizon (negative = above) while walking without steering
	LookUp = 0.42, LookMax = 9, LookFar = 700, -- the view rises a little towards tall things straight ahead
	InTime = 2.4, OutTime = 0.45, -- seconds, slow to open, quick when a fight begins
	FightHold = 8, -- seconds after the last fighting move
	MinZoom = 7, -- closer than this the player wants to be close
	Roof = 45, -- something overhead this near = indoors or in a cave: normal camera
	Skin = 1, -- distance kept from walls
}
-- values can be tried live: Lighting attributes TC_Back, TC_Up, TC_Side, TC_Fov ... ; TravelCam = 0 turns all of it off
local function v(k: string): number
	local a = Lighting:GetAttribute("TC_" .. k)
	return if type(a) == "number" then a else (CFG :: any)[k]
end

local w, lastFight, lastTouch, lastRoof, roof, tall = 0, -99, -99, 0, false, 0
local health = math.huge
local lens = nil :: number? -- the lens the rest of the game wants; ours lies on top only while the frame is drawn
local back, side, up, room, lastParkour = CFG.Back, CFG.Side, CFG.Up, 1, -99
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- only the player's OWN fighting closes the view, so the camera never gives away somebody hiding nearby
local QUIET = { [""] = true, idle = true, none = true, sprint = true, run = true, walk = true, dash = true }
local function fighting(char: Model): boolean
	local s, p = char:GetAttribute("CombatState"), char:GetAttribute("CombatPhase")
	return (s ~= nil and not QUIET[string.lower(tostring(s))]) or (p ~= nil and not QUIET[string.lower(tostring(p))])
end

local TravelCam = {}
function TravelCam.step(dt: number, char: Model, root: BasePart, hum: Humanoid)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	-- own fighting, or being hit by anyone, brings the normal camera back at once
	if fighting(char) or hum.Health < health then lastFight = now end
	health = hum.Health
	if now - lastRoof > 0.3 then
		lastRoof = now
		local seat = hum.SeatPart
		params.FilterDescendantsInstances = { char, seat and (seat:FindFirstAncestorWhichIsA("Model") or seat) or char } -- the horse is no wall either
		roof = workspace:Raycast(root.Position, Vector3.yAxis * v("Roof"), params) ~= nil
		-- how high does the world stand straight ahead? four rays, about three times a second
		local flat = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
		tall = 0
		if w > 0 and flat.Magnitude > 0.1 then
			for _, deg in { 26, 20, 14, 8 } do
				local a = math.rad(deg)
				if workspace:Raycast(root.Position + Vector3.yAxis * 3, (flat.Unit * math.cos(a) + Vector3.yAxis * math.sin(a)) * v("LookFar"), params) then
					tall = deg
					break
				end
			end
		end
	end
	local zoom = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	local on = UI.Settings.TravelCamera and Lighting:GetAttribute("TravelCam") ~= 0 and cam.CameraType == Enum.CameraType.Custom and hum.Health > 0
		and zoom > v("MinZoom") and not roof and now - lastFight > v("FightHold")
	local goal = if on then 1 else 0
	w += math.clamp(goal - w, -dt / v("OutTime"), dt / v("InTime"))
	-- lens: whatever the game itself set stays the base, ours comes on top
	local e = w * w * (3 - 2 * w)
	if cam.CameraType ~= Enum.CameraType.Custom then w = 0 end -- a scene or menu holds the camera
	if e <= 0 or w == 0 then return end
	lens = cam.FieldOfView
	cam.FieldOfView = lens + (v("Fov") - 70) * e
	-- parts of the offset follow what the player does; all of them ease, nothing jumps
	local parkour, hook = char:GetAttribute("Parkour") ~= nil, char:GetAttribute("Traverse") ~= nil
	if parkour then lastParkour = now end
	local busy = now - lastParkour < v("ParkourHold")
	local k = 1 - math.exp(-dt * 5)
	back += ((if char:GetAttribute("Sprinting") == true then v("SprintBack") else v("Back")) - back) * k
	side += ((if busy or hook then 0 else v("Side")) - side) * k
	up += ((if hook then 0 else v("Up")) - up) * k
	local cf = cam.CFrame
	-- the view drifts to the horizon while walking and not steering
	if not UI.Settings.ReducedMotion and not busy and not hook and now - lastTouch > 2 and hum.MoveDirection.Magnitude > 0.1 then
		local off = math.clamp(math.max(-v("Pitch"), tall * v("LookUp")), -9, v("LookMax")) - math.deg(math.asin(cf.LookVector.Y))
		cf *= CFrame.Angles(math.rad(math.clamp(off, -14 * dt, 14 * dt) * math.min(1, math.abs(off) / 6) * e), 0, 0)
	end
	-- only our own offset is added, so the landing dip and other camera moves stay
	local focus = cam.Focus.Position
	local extra = -cf.LookVector * back * e + cf.RightVector * side * e + Vector3.yAxis * up * e
	local dir = cf.Position + extra - focus
	local hit = workspace:Spherecast(focus, 0.6, dir, params)
	local free = if hit then math.clamp((hit.Distance - v("Skin")) / dir.Magnitude, 0.05, 1) else 1
	room = if free < room then free else room + (free - room) * (1 - math.exp(-dt * 3)) -- in at once, out gently
	-- shorter than the game's own camera only if a wall really demands it
	-- (a wall just behind the player must not pull the view in at the moment it begins to open)
	cam.CFrame = CFrame.new(cf.Position:Lerp(focus + dir * room, math.min(1, e * 8))) * cf.Rotation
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
		if lens and cam then cam.FieldOfView = lens end
		lens = nil
	end)
end

return TravelCam
