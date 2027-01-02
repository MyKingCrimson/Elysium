--!nocheck
-- The fight view beside walls, in passages, under ceilings: where does it end, and is it inside a wall?
-- python3 run.py LUAU ROOT room.luau
local now, dt = 0, 1 / 60
os = { clock = function() return now end }
local function attrs(t) return { list = t, GetAttribute = function(s, k) return s.list[k] end, FindFirstChild = function() end, SetAttribute = function() end } end
local lighting, beat = attrs({ TravelCam = 1 }), nil
local inputs = { InputChanged = { Connect = function() end }, MouseBehavior = 0 }
Enum = setmetatable({ RenderPriority = { Camera = { Value = 200 } } }, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. n end }) end })
RaycastParams = { new = function() return {} end }
local before = nil
local wall, over = nil, false
local boxes = {} -- min, max
local function inside(p, r) for _, b in boxes do if p.X > b[1].X - r and p.X < b[2].X + r and p.Y > b[1].Y - r and p.Y < b[2].Y + r and p.Z > b[1].Z - r and p.Z < b[2].Z + r then return b end end end
local function sweep(from, r, dir) -- marches; like Roblox it does not see what it starts in
	local n = math.ceil(dir.Magnitude / 0.05) local skip = inside(from, r)
	for i = 0, n do local p = from + dir * (i / n) local b = inside(p, r)
		if b and b ~= skip then return { Distance = dir.Magnitude * i / n, Instance = { Name = "Wall", Size = b[2] - b[1], IsA = function() return false end } } end end
end
local cam = { FieldOfView = 70, CameraType = "CameraTypeCustom", Focus = {} }
workspace = { CurrentCamera = cam, Raycast = function(_, f, d) return sweep(f, 0.01, d) end, Spherecast = function(_, f, r, d) return sweep(f, r, d) end }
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
	local own = sweep(Vector3.new(0,5,0), 0.2, cam.CFrame.Position - Vector3.new(0,5,0)) if own then local z = math.max(0.5, own.Distance - 0.5) cam.CFrame = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.new(0, 0, z) end
	if false then cam.CFrame = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.new(0, 0, wall - 1) end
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
local V = Vector3.new
local function box(x0,y0,z0,x1,y1,z1) table.insert(boxes, { V(x0,y0,z0), V(x1,y1,z1) }) end
local function room(name, set)
	boxes = {} hum.Health = 100 char.list = {} play("rest", 12) hum.Health -= 1
	set() char.list = { CombatPhase = "windup" } play(name, 3)
	local p = cam.CFrame.Position
	print(string.format("    view: right %.2f, height over head %.2f, back %.2f, in a wall: %s", p.X, p.Y - 5, p.Z, tostring(inside(p, 0.2) ~= nil)))
end
settings.TravelCamera = false
room("open field", function() end)
room("wall 2 studs to the right", function() box(2,0,-30,4,20,30) end)
room("passage 6 wide", function() box(3,0,-30,5,20,30) box(-5,0,-30,-3,20,30) end)
room("low ceiling, 2 over the head", function() box(-30,7,-30,30,9,30) end)
room("doorway just passed, wall behind", function() box(2,0,1,30,20,2.5) box(-30,0,1,-2,20,2.5) box(-2,8,1,2,20,2.5) end)
room("low wall behind (4 high)", function() box(-30,0,6,30,4,8) end)
room("small room 12 x 12 x 9", function() box(6,0,-30,8,20,30) box(-8,0,-30,-6,20,30) box(-30,0,6,30,20,8) box(-30,9,-30,30,11,30) end)
room("closet: wall 1 right, 3 behind", function() box(1,0,-30,3,20,30) box(-30,0,3,30,20,5) end)
