--!nocheck
-- The roaming camera without Roblox: a made-up walk, 60 and 30 fps. Prints how fast it moves at most (studs/s, degrees of lens/s, jumps).
-- python3 run.py LUAU ROOT travelcam.luau   (TravelCam is loaded through MODS like the game's modules)
local now, dt = 0, 1 / 60
os = { clock = function() return now end }
local function attrs(t) return { list = t, GetAttribute = function(s, k) return s.list[k] end, FindFirstChild = function() end, SetAttribute = function() end } end
local lighting, beat = attrs({ TravelCam = 1 }), nil
local inputs = { InputChanged = { Connect = function() end }, MouseBehavior = 0 }
Enum = setmetatable({ RenderPriority = { Camera = { Value = 200 } } }, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. n end }) end })
RaycastParams = { new = function() return {} end }
local before = nil
local wall, over = nil, false -- wall = distance behind the head
local cam = { FieldOfView = 70, CameraType = "CameraTypeCustom", Focus = {} }
workspace = { CurrentCamera = cam,
	Raycast = function(_, _, dir) if dir.X == 0 and dir.Z == 0 then return over and { Distance = 30, Instance = { Name = "Roof", Size = Vector3.new(20, 20, 20), IsA = function() return false end } } or nil end return nil end,
	Spherecast = function(_, from, radius, dir)
		if not wall then return nil end
		local w = wall - radius
		if dir.Magnitude < w then return nil end
		return { Distance = w, Instance = { Size = Vector3.new(20, 20, 20), IsA = function() return false end } }
	end }
game = { GetService = function(_, n)
	if n == "Lighting" then return lighting elseif n == "UserInputService" then return inputs
	elseif n == "RunService" then return { PreSimulation = { Connect = function() end }, Heartbeat = { Connect = function(_, f) beat = f end }, BindToRenderStep = function(_, _, _, f) before = f end }
	else return { WaitForChild = function(_, k) return { __mod = k } end } end end }
local settings = { TravelCamera = true, ReducedMotion = false }
local real = require
require = function(m) if m.__mod == "ElysiumUI" then return { Settings = settings } elseif m.__mod == "ClearView" then return { mark = function() end } end return real(m) end
local TC = real({ __mod = "TravelCam" })
TC.Start()
local char = attrs({})
local root = { Position = Vector3.new(0, 3, 0), AssemblyLinearVelocity = Vector3.zero }
local hum = { Health = 100 }
local pitch, zoom, last, lastFov = -12, 12.5, nil, 70
local worst, worstJerk, lastV = 0, 0, 0
local off, high, down = 0, 0, 0
local function frame()
	now += dt
	cam.Focus = CFrame.new(0, 5, 0)
	cam.CFrame = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.new(0, 0, zoom)
	if wall and zoom > wall then cam.CFrame = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.new(0, 0, wall - 1) end
	TC.step(dt, char, root, hum)
	local d = (cam.CFrame.Position - Vector3.new(0, 5, 0)).Magnitude
	local eye = cam.CFrame
	local to = eye:PointToObjectSpace(cam.Focus.Position) -- where the figure's head is in the picture
	off = math.max(off, math.abs(math.deg(math.atan2(to.X, -to.Z)))) high = math.deg(math.atan2(to.Y, -to.Z)) down = math.deg(math.asin(eye.LookVector.Y))
	local fov = cam.FieldOfView
	if last then
		local speed = (d - last) / dt
		worst = math.max(worst, math.abs(speed))
		worstJerk = math.max(worstJerk, math.abs(speed - lastV))
		lastV = speed
	end
	last, lastFov = d, fov
	beat() before()
	pitch = math.deg(math.asin(cam.CFrame.LookVector.Y)) -- Roblox's camera keeps the look it finds
	assert(math.abs(cam.FieldOfView - 70) < 0.01, "the lens was not given back")
end
local function play(name, seconds, each)
	worst, worstJerk, off = 0, 0, 0
	local t0, least, most = now, 1e9, 0
	while now - t0 < seconds do
		if each then each(now - t0) end
		frame()
		least, most = math.min(least, last), math.max(most, last)
	end
	print(string.format("%-34s ends %5.1f studs, lens %4.1f, pitch %5.1f | range %4.1f-%4.1f | fastest %5.1f studs/s, biggest change in one frame %5.2f | figure off the middle %4.1f to the side, %5.1f up; looks %5.1f", name, last, lastFov, pitch, least, most, worst, worstJerk, off, high, down))
end
local function go(speed) root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed) end
for _, fps in ipairs({ 60, 30 }) do
	dt = 1 / fps
	print(fps .. " fps")
	hum.Health, over, wall, pitch, zoom = 100, false, nil, -12, 12.5
	char.list = { CombatPhase = "windup" } go(0) play("(a fight first)", 0.5) char.list = {} play("standing after a fight", 10)
	play("short steps, half a second each", 8, function(t) go((t % 1.5) < 0.5 and 16 or 0) end)
	go(16) play("walking 2 s", 2) play("walking 5 s", 5) play("walking 15 s", 15)
	pitch = -20 play("looked down, walking on 10 s", 10) pitch = -12 play("and back", 1)
	play("stop and go", 12, function(t) go((t % 3) < 1.5 and 16 or 0) end)
	char.list = { Sprinting = true } go(22) play("sprint 4 s", 4) char.list = {} go(16) play("walk again 4 s", 4)
	play("sprint on and off", 8, function(t) char.list = { Sprinting = (t % 2) < 1 } end) char.list = {}
	play("under an arch (0.8 s)", 3, function(t) over = t < 0.8 end) over = false
	play("a wall comes to 14 studs", 3, function(t) wall = 40 - t * 9 end) play("held at it", 1) wall = nil play("and gone", 4)
	play("wall appears at once", 1.5, function() wall = 14 end) wall = nil play("and gone", 5)
	play("the wheel: 12.5 to 4 studs", 2, function(t) zoom = 12.5 - 8.5 * math.min(t / 0.5, 1) end) play("wheel to 40", 3, function(t) zoom = 4 + 36 * math.min(t, 1) end) zoom = 12.5 play("wheel back", 3)
	hum.Health = 90 play("hit: first 0.3 s", 0.3) play("to 1 s", 0.7) play("next 6 s", 6) hum.Health = 80 play("hit again: 7 s", 7) play("walking on 8 s", 8)
	over = true play("into a house 4 s", 4) play("staying 4 s", 4) over = false
	settings.TravelCamera = false play("switched off", 3)
	-- the fight view works without the wide one
	hum.Health = 60
	local function shift() local c = cam.CFrame.Position return string.format("right %.2f, up %.2f", c.X, c.Y - 5 - math.sin(math.rad(-pitch)) * zoom) end
	play("wide view off, a fight: 0.4 s", 0.4) print("   ", shift()) play("to 1.5 s", 1.1) print("   ", shift())
	wall = 9 play("a wall at 9 studs", 2) wall = nil play("and gone", 3)
	play("fight over, 9 s", 9) print("   ", shift()) settings.TravelCamera = true
end
