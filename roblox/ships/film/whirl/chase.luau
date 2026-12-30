-- Two ships round the great whirlpool on the game's own rules (ShipWorld, ShipCamera, ShipSplash): the Jaeger hunts a longship, dives down the wall to catch up, fires, and claws back up. For the sea thread's film. Needs film/whirl/ShipSplash.lua copied into ships/.
-- Run from the folder that holds run/ (the sea, SunlessOurs on) and ships/. args: t0 seconds behind(radians) [full] -> without "full" one line a second to judge the ride; with it: F lines (frame), S corners, B bolts, E spray.
local v = { ... } local t0, secs, behind, full = tonumber(v[1]), tonumber(v[2]), tonumber(v[3]), v[4] == "full"
local C, World, Whirl, Camera, Splash, Sim = require("./ships/ShipConfig"), require("./ships/ShipWorld"), require("./ships/ShipWhirl"), require("./ships/ShipCamera"), require("./ships/ShipSplash"), require("./ships/ShipSim")
local Gun = require("./ships/ShipGunnery")
local Sea, SC = require("./run/Sea"), require("./run/SeaConfig")
local ROUGH, WARM = 0.5, 8 -- the sea of the whirlpool; seconds they sail before the film starts
Sea.setClock(0, 1) Sea.setRough(ROUGH, ROUGH, 0, 1)
local W = SC.Whirls.upper
local clamp, smooth = math.clamp, function(a, b, x) local k = math.clamp((x - a) / (b - a), 0, 1) return k * k * (3 - 2 * k) end
local bolts = {}
local w = World.new(Whirl.over({ height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -900 end, current = Sea.current }, Sea.whirl),
	function() return { x = 0.94, z = 0.34, strength = 1 } end, function(n, a, b, _, _, _, _, shots)
		if n == "fired" then for _, s in shots do table.insert(bolts, { s = s, by = a.hull }) end end
	end)
w.whirls = function(x, z) return Whirl.at(SC, x, z) end
w:step(t0 - WARM)
local function put(hull, r, a)
	local x, z = W.x + r * math.cos(a), W.z + r * math.sin(a)
	local _, _, sx, sz = Sea.whirl(x, z, t0)
	local s = w:spawn(hull, x, z, math.atan2(-sx, -sz), t0 - WARM, { owner = hull })
	w:setHelm(s.id, hull) s.state.sail, s.input.sail, s.state.u = 3, 3, 30
	return s
end
-- where on the wall each wants to be, by the film's clock
local PLAN = {
	Jaeger = function(t) return 640 - 150 * smooth(-5, 1, t) + 220 * smooth(4.5, 9.5, t) end,
	Longship = function(t) return 600 + 30 * smooth(6, 12, t) end,
}
local _, _, sx0, sz0 = Sea.whirl(W.x + 600, W.z, t0)
local turn = sz0 > 0 and 1 or -1 -- which way round the water runs, as the angle grows
local hunter, prey = put("Jaeger", 640, v[5] and tonumber(v[5]) or 1), nil
prey = put("Longship", 610, (v[5] and tonumber(v[5]) or 1) + turn * behind)
local water = { Splash.new("Jaeger", 3), Splash.new("Longship", 3) }
local cam, look, frame = nil, { yaw = 0, pitch = 0 }, -48
if full then
	for i, s in water do local out = {} for _, f in s.faces do table.insert(out, (f[1] - 1) .. " " .. (f[2] - 1) .. " " .. (f[3] - 1)) end print("T " .. i .. " " .. table.concat(out, " ")) end
end
local FIELDS = { "x", "y", "z", "yaw", "pitch", "roll", "sail", "rudder", "u", "slam", "dig" }
local function between(a, b, k) local o = {} for _, f in FIELDS do o[f] = a[f] + (b[f] - a[f]) * k end return o end
local function copy(s) local o = {} for _, f in FIELDS do o[f] = s[f] end return o end
local function lay(from, to, battery, weapon) -- the gunner's aim, as the captains nobody steers lay theirs
	local s, yaw, pitch, gap = from.state, Gun.lay(from.state, to.state, weapon, 6)
	local a = s.yaw + yaw
	local x, y, z = Sim.toShip(s, s.x - math.sin(a) * gap, s.y + math.tan(pitch) * gap, s.z - math.cos(a) * gap) -- her deck leans with the wall, the aim is laid in her own space
	yaw, pitch = math.atan2(-x, -z), math.atan2(y, math.sqrt(x * x + z * z))
	return w:fire(from.id, from.hull, battery, yaw, pitch) ~= nil
end
for _ = 0, (secs + WARM) * 30 do
	local t = w.t - t0
	for _, q in { hunter, prey } do
		local st = q.state
		local r, _, sx, sz = Sea.whirl(st.x, st.z, st.t)
		if r then
			local o = clamp((PLAN[q.hull](t) - r) / 60 + 0.15, -0.6, 0.55)
			q.input.rudder = clamp(-Whirl.near(math.atan2(-(sx + sz * o), -(sz - sx * o)), st.yaw) * 3, -1, 1)
		end
	end
	if t > 9 then
		local off = Whirl.near(math.atan2(-(prey.state.x - hunter.state.x), -(prey.state.z - hunter.state.z)), hunter.state.yaw)
		lay(hunter, prey, off > 0 and "port" or "starboard", "RibBow")
		if t > 10 then lay(prey, hunter, "swivel", "RailBow") end
	end
	local old, was = { copy(hunter.state), copy(prey.state) }, w.t
	w:step(w.t + 1 / 30 + 1e-4)
	if not w.ships[hunter.id] or not w.ships[prey.id] then print("lost at " .. t) break end
	while t0 + frame / 24 <= w.t do
		local at = t0 + frame / 24 local now = frame / 24
		if at < was then frame += 1 continue end
		local k = (at - was) / (w.t - was)
		local a, b = between(old[1], hunter.state, k), between(old[2], prey.state, k)
		if not cam then cam = Camera.new(a.yaw, a.y) end
		local dx, dz = b.x - a.x, b.z - a.z
		local off = Whirl.near(math.atan2(-dx, -dz), a.yaw)
		local height = function(x, z) return (Sea.height(x, z, at)) end
		local R, P = { Sea.whirl(a.x, a.z, at) }, { Sea.whirl(b.x, b.z, at) }
		look.yaw = clamp(off, -1.7, 1.7) * 0.8 * smooth(4, 9, now) * (1 - smooth(16.5, 20.5, now)) -- the captain looks up the wall at her, then ahead again
		look.pitch = -0.2 + 0.3 * smooth(4, 9, now) * (1 - smooth(13, 17, now))
		local x, y, z, yaw, pitch, roll, fov = Camera.frame(cam, at, 1 / 24, { pose = a, hull = "Jaeger", sail = a.sail, look = look, aiming = false, foe = b, aspect = 16 / 9, sea = height, whirl = R[1] })
		water[1]:step(a, height, at, 1 / 24) water[2]:step(b, height, at, 1 / 24)
		if frame >= 0 and frame < secs * 24 then
			if full then
				local l = { ("F %d %.3f %.2f %.2f %.2f %.5f %.5f %.5f %.2f"):format(frame, at, x, y, z, yaw, pitch, roll, fov) }
				for i, s in { a, b } do table.insert(l, ("%.2f %.2f %.2f %.5f %.5f %.5f %.2f %.3f %.2f %.3f %.3f %.3f %.3f %.3f"):format(s.x, s.y, s.z, s.yaw, s.pitch, s.roll, s.sail, s.rudder, s.u, water[i].port, water[i].star, water[i].wash, s.slam, s.dig)) end
				print(table.concat(l, " "))
				for i, m in water do
					m:lay() local o, c = {}, i == 1 and a or b
					for n = 1, m.corners do o[n] = ("%.1f %.1f %.1f %.3f %.2f %.2f"):format(m.x[n] - c.x, m.y[n] - c.y, m.z3[n] - c.z, m.u[n], m.v[n], m.a[n]) end
					print("S " .. frame .. " " .. i .. " " .. table.concat(o, " "))
					for _, e in m.events do print(("E %d %.3f %.2f %.2f %.2f %.2f %.2f %.2f %.3f %d"):format(i, now, e.x, e.y, e.z, e.vx, e.vy, e.vz, e.share, e.mist and 1 or 0)) end
				end
			elseif frame % 24 == 0 then
				print(("%2d hunter r %4.0f y %5.0f u %3.0f roll %4.0f pitch %4.0f | prey r %4.0f y %5.0f roll %4.0f | apart %4.0f bearing %4.0f foam %.2f %.2f health %.2f %.2f bolts %d"):format(now, R[1] or 9999, a.y, a.u, math.deg(a.roll), math.deg(a.pitch), P[1] or 9999, b.y, math.deg(b.roll), math.sqrt(dx * dx + dz * dz), math.deg(off), R[2], P[2], hunter.damage.health / hunter.damage.maxHealth, prey.damage.health / prey.damage.maxHealth, #bolts))
			end
		end
		frame += 1
	end
end
if full then for _, q in bolts do local s = q.s if s then print(("B %s %.3f %.2f %.2f %.2f %.2f %.2f %.2f %.1f"):format(q.by, s.born - t0, s.x, s.y, s.z, s.vx, s.vy, s.vz, s.g)) end end end
