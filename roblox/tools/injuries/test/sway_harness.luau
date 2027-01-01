-- Stand-in engine for check_sway.py: just enough of CFrame, Camera and the render steps.
type V = any
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
	return nil
end
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
local f32 = function(x) local b = buffer.create(4) buffer.writef32(b, 0, x) return buffer.readf32(b, 0) end

local CF = {}
local CFrame = {}
local function make(p, m) return setmetatable({ p = p, m = m }, CF) end
local function mul(a, b)
	local r = {}
	for i = 0, 2 do for j = 0, 2 do
		r[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[j + 4] + a[i * 3 + 3] * b[j + 7]
	end end
	return r
end
CF.__index = function(c, k)
	if k == "Position" then return vec(c.p[1], c.p[2], c.p[3]) end
	if k == "LookVector" then return vec(-c.m[3], -c.m[6], -c.m[9]) end
	return CF[k]
end
CF.__mul = function(a, b)
	local m, p = a.m, b.p
	return make({ a.p[1] + m[1] * p[1] + m[2] * p[2] + m[3] * p[3], a.p[2] + m[4] * p[1] + m[5] * p[2] + m[6] * p[3], a.p[3] + m[7] * p[1] + m[8] * p[2] + m[9] * p[3] }, mul(m, b.m))
end
function CF.Inverse(c)
	local m = c.m
	local t = { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] }
	local p = c.p
	return make({ -(t[1] * p[1] + t[2] * p[2] + t[3] * p[3]), -(t[4] * p[1] + t[5] * p[2] + t[6] * p[3]), -(t[7] * p[1] + t[8] * p[2] + t[9] * p[3]) }, t)
end
function CFrame.Angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return make({ 0, 0, 0 }, mul(mul({ 1, 0, 0, 0, cx, -sx, 0, sx, cx }, { cy, 0, sy, 0, 1, 0, -sy, 0, cy }), { cz, -sz, 0, sz, cz, 0, 0, 0, 1 }))
end
local function look(pitch, yaw, at) local c = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) c.p = at or { 0, 0, 0 } return c end
local function pitchOf(c) return math.asin(math.clamp(c.LookVector.Y, -1, 1)) end
local function yawOf(c) return math.atan2(-c.LookVector.X, -c.LookVector.Z) end

local Enum = { RenderPriority = { Camera = { Value = 200 } }, CameraType = { Custom = "Custom", Scriptable = "Scriptable" } }
local steps = {}
local RunService = {}
function RunService:BindToRenderStep(name, at, fn) table.insert(steps, { name = name, at = at, fn = fn, n = #steps }) end
RunService.RenderStepped = { Connect = function(_, fn) RunService:BindToRenderStep("RenderStepped", 2000, fn) end }
local function newCamera(type)
	local held = look(0, 0)
	return setmetatable({ CameraType = type }, {
		__index = function(_, k) return if k == "CFrame" then held else nil end,
		__newindex = function(_, k, v)
			assert(k == "CFrame")
			local m, p = {}, {}
			for i, x in v.m do m[i] = f32(x) end -- the engine keeps single precision
			for i, x in v.p do p[i] = f32(x) end
			held = make(p, m)
		end,
	})
end
local char = {}
local player = { Character = char }
local workspace = { CurrentCamera = newCamera("Custom") }
local chars = { [char] = { conc = 0 } }
local CFG = { ConcussionRoll = 2.4 }

--@SWAY@

local camShake = 0
--@SHAKE@

-- One run. opt: mouse(frame) -> pitch, yaw turned; after(cam, frame) = other scripts; early = they run before the sway
local LIMIT = math.rad(80)
local function run(opt)
	local cam = newCamera(opt.type or "Custom")
	workspace.CurrentCamera = cam
	if swayed then swayed = nil end
	swayT = opt.t0 or 0
	camShake = 0
	if shaken then shaken = nil end
	local wantP, wantY, worst, spread = opt.pitch or 0, 0, 0, 0
	cam.CFrame = look(wantP, wantY)
	local all = table.clone(steps)
	if opt.after then table.insert(all, { at = 202, n = if opt.early then -1 else 99, fn = function() opt.after(cam, opt.frame) end }) end
	table.insert(all, { at = 200, n = 0, fn = function()
		if cam.CameraType == "Scriptable" then return end
		local dp, dy = 0, 0
		if opt.mouse then dp, dy = opt.mouse(opt.frame) end
		wantP, wantY = math.clamp(wantP + dp, -LIMIT, LIMIT), wantY + dy
		local now = cam.CFrame
		cam.CFrame = look(math.clamp(pitchOf(now) + dp, -LIMIT, LIMIT), yawOf(now) + dy, { opt.frame * 0.1, 0, 0 })
	end })
	table.sort(all, function(a, b) return if a.at == b.at then a.n < b.n else a.at < b.at end)
	for frame = 1, opt.frames or 3600 do
		opt.frame = frame
		local concussed = frame < (opt.stop or math.huge)
		chars[char].conc += ((if concussed and not opt.well then 1 else 0) - chars[char].conc) * (1 - math.exp(-2 / 60))
		if opt.strike and frame % 20 == 0 and frame < (opt.frames or 3600) - 60 then camShake = 1.2 end -- the hardest strike, three a second
		for _, s in all do s.fn(1 / 60) end
		local dp = math.deg(pitchOf(cam.CFrame) - wantP)
		local dy = math.deg(math.atan2(math.sin(yawOf(cam.CFrame) - wantY), math.cos(yawOf(cam.CFrame) - wantY)))
		worst = math.max(worst, math.abs(dp), math.abs(dy))
		spread = math.max(spread, math.abs(dp))
	end
	chars[char].conc = 0
	return worst, spread, math.deg(pitchOf(cam.CFrame) - wantP), math.deg(yawOf(cam.CFrame) - wantY)
end

local function check(name, ok, text) print((if ok then "ok   " else "FAIL ") .. name .. ": " .. text) end
local worst, spread = run({ pitch = math.rad(-12) })
check("standing still for a minute", worst < 1.1, ("camera is at most %.2f degrees off the look"):format(worst))
check("the sway is still there", spread > 0.8, ("%.2f degrees up and down"):format(spread))
worst = run({ mouse = function(f) return math.sin(f / 40) * 0.01, 0.02 end })
check("turning with the mouse", worst < 1.1, ("%.2f degrees off"):format(worst))
for _, early in { false, true } do
	worst = run({ early = early, after = function(cam) cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(10)) end })
	check("wall run roll " .. (if early then "before" else "after") .. " the sway", worst < 1.3, ("%.2f degrees off"):format(worst))
end
local shakeP, shakeY = 0, 0
worst = run({ frames = 1800, after = function(cam, f)
	local a = if f % 2 == 0 then 0.01 else -0.01
	cam.CFrame = cam.CFrame * CFrame.Angles(a, a, 0)
end })
check("a mining shake every frame", worst < 2.5, ("%.2f degrees off, 0.8 of it the shake itself"):format(worst))
local _, _, endP, endY = run({ frames = 1500, stop = 700 })
check("after the concussion ends", math.abs(endP) < 0.03 and math.abs(endY) < 0.03, ("%.3f and %.3f degrees off"):format(endP, endY))
worst = run({ type = "Scriptable" })
check("a fixed cutscene camera", worst < 1.1, ("%.2f degrees off"):format(worst))
math.randomseed(7)
worst, _, endP, endY = run({ strike = true, well = true })
check("mining without a head injury", worst < 0.75 and math.abs(endP) < 0.01 and math.abs(endY) < 0.01, ("%.2f degrees off while striking, %.3f and %.3f after"):format(worst, endP, endY))
worst, spread = run({ strike = true, well = true, frames = 90 })
check("the shake is still there", spread > 0.3, ("%.2f degrees"):format(spread))
worst, _, endP, endY = run({ strike = true, stop = 2400 })
check("mining with a head injury that ends", worst < 1.7 and math.abs(endP) < 0.01 and math.abs(endY) < 0.01, ("%.2f degrees off while striking, %.3f and %.3f after"):format(worst, endP, endY))
