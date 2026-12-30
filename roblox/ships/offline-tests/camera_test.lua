-- Purpose: the camera at the wheel after a hit: both ships stay in the picture while ours turns and rolls. Run from roblox/ships: luau offline-tests/camera_test.lua
local ShipCamera = require("../ShipCamera")
local ShipConfig = require("../ShipConfig")

local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. (note and ("  [" .. note .. "]") or ""))
	if not ok then fails += 1 end
end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- We sail at 40 studs/s and turn; the foe lies abeam and keeps her course. Returns the worst place of each ship in the picture (1 = the edge).
local function film(turn, opts)
	local dt, now = 1 / 60, 10
	local me = { x = 0, y = 0, z = 0, yaw = 0, roll = 0 }
	local foe = { x = opts.x or -190, z = opts.z or -60 }
	local look = { yaw = opts.look or math.rad(70), pitch = -0.12 }
	local cam = ShipCamera.new(0, 0)
	local view = { pose = me, hull = "Jaeger", sail = 2, look = look, aiming = false, foe = foe, aspect = opts.aspect or 16 / 9, sea = function() return 0 end }
	local worstFoe, worstMe, jolt, last = 0, 0, 0, nil
	for i = 1, 60 * 6 do
		now += dt
		me.yaw += turn * dt
		me.x -= math.sin(me.yaw) * 40 * dt
		me.z -= math.cos(me.yaw) * 40 * dt
		foe.z -= 34 * dt
		me.roll = 0.25 * math.sin(now * 1.3)
		if i == 60 and not opts.quiet then ShipCamera.fight(cam, now, 2); ShipCamera.struck(cam, now, -1, 1) end
		if opts.hand then ShipCamera.touched(cam, now) end
		local x, y, z, yaw, _, _, fov = ShipCamera.frame(cam, now, dt, view)
		local half = math.atan(math.tan(math.rad(fov) / 2) * view.aspect)
		local function at(p) return math.abs(math.tan(math.clamp(wrap(math.atan2(-(p.x - x), -(p.z - z)) - yaw), -1.5, 1.5)) / math.tan(half)) end
		if i > 90 and i < 60 + 180 then
			worstFoe, worstMe = math.max(worstFoe, at(foe)), math.max(worstMe, at(me))
		end
		if last then jolt = math.max(jolt, math.abs(wrap(yaw - last))) end
		last = yaw
	end
	return worstFoe, worstMe, math.deg(jolt) * 60, look.yaw
end

for _, turn in { -0.3, 0, 0.3 } do
	local was = film(turn, { quiet = true })
	local foe, me, speed = film(turn, {})
	check(string.format("turning %+.1f rad/s: both ships in the picture", turn), foe < 0.95 and me < 0.95, string.format("foe at %.2f of the half width (%.2f without help), we at %.2f, camera turns at most %.0f deg/s", foe, was, me, speed))
end
local foe, me = film(-0.3, { aspect = 4 / 3 })
check("also on a narrow screen", foe < 0.98 and me < 0.95, string.format("%.2f, %.2f", foe, me))
local _, _, _, free = film(0.3, { hand = true })
check("a moving hand is never fought", math.abs(free - math.rad(70)) < 1e-6)
local _, _, _, back = film(0, { z = 260, x = 0, look = 0 })
check("no half turn for a foe behind us", math.abs(back) < 1e-6)

-- a tall sea ahead for four seconds, then gone
do
	local now, cam, high = 0, ShipCamera.new(0, 0), 0
	local view = { pose = { x = 0, y = 0, z = 0, yaw = 0, roll = 0 }, hull = "Jaeger", sail = 2, look = { yaw = 0, pitch = 0 }, aiming = false, foe = nil, aspect = 16 / 9, sea = function(_, z) return z < -100 and high or 0 end }
	local far, fastest, last, gone, aside = 0, 0, 0, 0, 0
	local rest = select(2, ShipCamera.frame(ShipCamera.new(0, 0), 0, 1 / 60, view))
	for i = 1, 60 * 14 do
		now += 1 / 60
		high = i < 240 and 20 or 0
		local x, y = ShipCamera.frame(cam, now, 1 / 60, view)
		aside = math.max(aside, math.abs(x))
		x = y - rest
		far, fastest = math.max(far, math.abs(x)), math.max(fastest, math.abs(x - last) * 60)
		last = x
		if i == 300 then gone = math.abs(x) end
	end
	check("rises above a wave the sails hide, never to the side, and comes down slowly", aside < 1e-6 and far > 15 and fastest < 45 and gone > 9 and math.abs(last) < 2, string.format("%.0f studs, %.0f a second at most, still %.0f after one second", far, fastest, gone))
end

-- down the slope of a whirlpool: the camera rises with the falling bow, looks down with it, stays in the middle, and comes back when she is out
do
	local cam = ShipCamera.new(0, 0)
	local pose = { x = 0, y = 0, z = 0, yaw = 0, roll = 0, pitch = -0.3 }
	local view = { pose = pose, hull = "Jaeger", sail = 2, look = { yaw = 0, pitch = -0.2 }, aiming = false, foe = nil, aspect = 16 / 9, sea = function() return -100 end, whirl = 700 }
	local x0, y0 = ShipCamera.frame(cam, 0, 1 / 60, view)
	local aside, fastest, last, y, pitch = math.abs(x0), 0, y0, 0, 0
	for i = 1, 60 * 5 do
		local x
		x, y, _, _, pitch = ShipCamera.frame(cam, i / 60, 1 / 60, view)
		aside, fastest, last = math.max(aside, math.abs(x)), math.max(fastest, math.abs(y - last) * 60), y
	end
	check("on the slope it leans with the ship, in the middle, without haste", aside < 1e-6 and y - y0 > 30 and pitch < -0.55 and fastest < 60, string.format("%.0f studs higher, %.2f rad down, %.0f a second", y - y0, pitch, fastest))
	view.whirl, pose.pitch = nil, 0
	for i = 1, 60 * 6 do _, y, _, _, pitch = ShipCamera.frame(cam, 5 + i / 60, 1 / 60, view) end
	check("and stands as before when she is clear", math.abs(y - y0) < 1.5 and math.abs(pitch + 0.2) < 0.01)
end

-- a hull with a tower behind her wheel: the tower's face never tips through the camera, however she pitches
for _, id in { "Bulwark", "Drakewing" } do
	local eye, least = ShipConfig.hull(id).eye, math.huge
	for deg = -20, 20, 2 do
		local a = math.rad(deg)
		local pose = { x = 0, y = 0, z = 0, yaw = 0, roll = 0, pitch = a }
		local _, _, z = ShipCamera.frame(ShipCamera.new(0, 0), 0, 1 / 60, { pose = pose, hull = id, sail = 2, look = { yaw = 0, pitch = -0.2 }, aiming = false, foe = nil, aspect = 16 / 9, sea = function() return -100 end })
		least = math.min(least, eye.back * math.cos(a) + eye.up * math.sin(a) - z + 6)
	end
	check(id .. ": what stands behind her wheel never tips through the camera", least > 0, string.format("%.1f studs to spare", least))
end

print(fails == 0 and "ALL OK" or fails .. " FAILED")
