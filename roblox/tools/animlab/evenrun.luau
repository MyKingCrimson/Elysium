--!nocheck
-- Even running: physics in whole steps of 1/240 s, pictures at 60 a second with a clock that wobbles, ground with folds and plate edges.
-- Prints in how many pictures the speed jumps by more than a quarter, for the bare engine and with TravelCam's `steady`.
-- python3 run.py LUAU ROOT evenrun.luau
local now, G = 0, 196.2
local before = function() end -- what the module does just before physics
os = { clock = function() return now end }
local lit = { TravelCam = 0, TC_Steady = 0 }
local function attrs(t) return { GetAttribute = function(_, k) return t[k] end } end
Enum = setmetatable({ RenderPriority = { Camera = { Value = 200 } } }, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. n end }) end })
RaycastParams = { new = function() return {} end }
local cam = { FieldOfView = 70, CameraType = "CameraTypeCustom", Focus = {} }
workspace = { CurrentCamera = cam, Raycast = function() end, Spherecast = function() end }
game = { GetService = function(_, n)
	if n == "Lighting" then return attrs(lit) elseif n == "RunService" then
		local none = { Connect = function() end }
		return { BindToRenderStep = function() end, Heartbeat = none, PreSimulation = { Connect = function(_, f) before = f end } }
	elseif n == "UserInputService" then return { InputChanged = { Connect = function() end } }
	else return { WaitForChild = function(_, k) return { __mod = k } end } end end }
local real = require
require = function(m) if m.__mod == "ElysiumUI" then return { Settings = { TravelCamera = true } } elseif m.__mod == "ClearView" then return { mark = function() end } end return real(m) end
local TC = real({ __mod = "TravelCam" })
TC.Start()
local seed = 7
local function rnd() seed = (seed * 16807) % 2147483647 return seed / 2147483647 end
local function bell() return math.sqrt(-2 * math.log(math.max(rnd(), 1e-9))) * math.cos(6.2832 * rnd()) end
-- ground like the fields: a fold every 8 to 25 studs, slopes to 25 degrees, plate edges of 0.3 to 0.7 studs
local folds = {}
do local x, y = 0, 0
	while x < 6000 do
		local long, m = 8 + 17 * rnd(), math.tan(math.rad((rnd() * 2 - 1) * 25)) - y * 0.004
		local edge = rnd() < 0.12 and (rnd() < 0.5 and -1 or 1) * (0.3 + 0.4 * rnd()) or 0
		table.insert(folds, { x = x, y = y + edge, m = m, to = x + long }) x += long y += edge + m * long
	end end
local at = 1
local function ground(x) while folds[at].to < x do at += 1 end while folds[at].x > x do at -= 1 end return folds[at].y + folds[at].m * (x - folds[at].x) end
local KIND = "constraint" -- the joints of the body: constraint, motor, late (an attachment that is not obeyed), deaf (nothing but the root itself moves the body: what Studio showed on Dec 24)
local function run(name, on, wobble, speedAt, fps, flat, hitch, jumps)
	seed, at, lit.TC_Steady = 11, 1, on
	local root = setmetatable({ Anchored = false, Parent = true, CFrame = CFrame.new(0, 3, 0), AssemblyLinearVelocity = Vector3.zero }, { __index = function(r, k) return k == "Position" and r.CFrame.Position or nil end })
	local motor = KIND == "motor"
	local joint = { C0 = CFrame.identity, Transform = CFrame.identity, Parent = true, IsA = function(_, c) return c == (motor and "Motor6D" or "AnimationConstraint") end }
	if not motor then joint.Attachment0 = { CFrame = CFrame.identity, Parent = root } end
	local function shift() if KIND == "deaf" then return Vector3.zero end return (motor and joint.C0 or KIND == "late" and CFrame.identity or joint.Attachment0.CFrame).Position + joint.Transform.Position end
	local low = setmetatable({ FindFirstChild = function() return joint end }, { __index = function(_, k) if k == "Position" then return root.Position + shift() end return nil end })
	local how
	local char = { GetAttribute = function() end, SetAttribute = function(_, _, v) how = v end, FindFirstChild = function() return low end }
	local hum = { Health = 100 }
	local x, y, vx, vy, left, t = 0, 3 + (flat and 0 or ground(0)), 0, 0, 0, 0
	local pc, pb, sc, sb, svy
	local cJump, bJump, n, kick, far, foot = 0, 0, 0, 0, 0, 0
	for f = 1, 1007 + 60 do
		before()
		if (root.Position - Vector3.new(x, y, 0)).Magnitude > 1e-4 and f > 1 then error("the root is not back in its place before physics") end
		local dt = math.clamp(1 / fps + bell() * wobble, 0.004, 0.06)
		if hitch and f % 200 == 0 then dt += 0.03 end
		t += dt now += dt left += dt
		if jumps and f % 150 == 0 then vy = 50 end
		while left >= 1 / 240 do
			left -= 1 / 240
			vx += math.clamp(speedAt(t) - vx, -0.6, 0.6) x += vx / 240
			local floor = 3 + (flat and 0 or ground(x))
			if y - floor > 0.35 or vy > 20 then vy -= G / 240 else local m = flat and 0 or folds[at].m; vy += (900 * (floor - y) + 60 * (m * vx - vy)) / 240 end -- the humanoid's springy legs
			y += vy / 240
		end
		root.CFrame = CFrame.new(x, y, 0) root.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
		joint.Transform = CFrame.identity -- the pose is written anew every frame
		cam.Focus = CFrame.new(x, y + 2, 0) cam.CFrame = CFrame.new(x - 12, y + 5, 0)
		TC.step(dt, char, root, hum)
		local c, b = cam.CFrame.Position + Vector3.new(12, -5, 0), root.Position + shift()
		if f > 60 and pc then
			-- how it reads on the screen: pictures come evenly, so the way per picture counts
			local vc, vb = (c - pc).Magnitude, (b - pb).Magnitude
			if sc and sc > 0.05 then if math.abs(vc / sc - 1) > 0.25 then cJump += 1 end if math.abs(vb / sb - 1) > 0.25 then bJump += 1 end n += 1 end
			local cy = (c.Y - pc.Y) * fps
			if svy then kick = math.max(kick, math.abs(cy - svy)) end
			svy, sc, sb = cy, vc, vb
			far = math.max(far, (b - c).Magnitude) foot = math.max(foot, shift().Magnitude)
		end
		pc, pb = c, b
	end
	print(string.format("%-30s %-6s jumps over 25%%: view %4d, body %4d of %4d | biggest kick up or down %5.1f studs/s | body aside from its root at most %.2f, off its place in the picture %.2f, by %s", name, on == 1 and "steady" or "bare", cJump, bJump, n, kick, foot, far, how))
end
local go = function() return 25 end
for on = 0, 1 do
	run("sprint, flat", on, 0.0015, go, 60, true)
	run("sprint, field", on, 0.0015, go, 60)
	run("sprint, field, rough clock", on, 0.003, go, 60)
	run("sprint, field, 144 fps", on, 0.0007, go, 144)
	run("sprint, field, 30 fps", on, 0.003, go, 30)
	run("sprint, field, hitches", on, 0.0015, go, 60, false, true)
	run("sprint and jump", on, 0.0015, go, 60, false, false, true)
	run("stop and go", on, 0.0015, function(t) return t % 2 < 1.2 and 25 or 0 end, 60)
end
KIND = "motor" run("older joints", 1, 0.0015, go, 60)
KIND = "late" run("attachment not obeyed", 1, 0.0015, go, 60)
KIND = "deaf" run("only the root moves it", 1, 0.0015, go, 60) run("the same, rough clock", 1, 0.003, go, 60)
