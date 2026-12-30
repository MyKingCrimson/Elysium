-- A ship in the great whirlpool on the game's own rules (ShipWorld) and the sea's own water. Run from the folder that holds run/ (the sea, SunlessOurs on) and ships/.
-- args: hull r angle plan sail t0 seconds [load] -> a line for each 1/24 s: t x y z yaw pitch roll r foam sail rudder health event
local v = { ... }
local C, World, Whirl = require("./ships/ShipConfig"), require("./ships/ShipWorld"), require("./ships/ShipWhirl")
local Sea, SC = require("./run/Sea"), require("./run/SeaConfig")
local ROUGH = 0.5
Sea.setClock(0, 1) Sea.setRough(ROUGH, ROUGH, 0, 1)
local W = SC.Whirls.upper
local hull, r0, a, plan, sail, t0, secs = v[1], tonumber(v[2]), tonumber(v[3]), v[4], tonumber(v[5]), tonumber(v[6]), tonumber(v[7])
local event = ""
local w = World.new(Whirl.over({ height = function(x, z, t) return (Sea.height(x, z, t)) end, ground = function() return -900 end, current = Sea.current }, Sea.whirl),
	function() return { x = 0.94, z = 0.34, strength = 1 } end, function(n, _, k) if n ~= "spawned" then event ..= n .. (n == "ring" and k or "") .. "+" end end)
w.whirls = function(x, z) return Whirl.at(SC, x, z) end
w:step(t0)
local along = plan == "in" and 0.5 or plan == "down" and 1 or 0
local s = w:spawn(hull, W.x + r0 * math.cos(a), W.z + r0 * math.sin(a), math.atan2(math.sin(a), -math.cos(a)) + along, t0, { owner = "A" })
w:setHelm(s.id, "A")
s.state.sail, s.input.sail, s.state.u = sail, sail, C.Hulls[hull].speed * C.Sails[sail].speed
s.hands.load = tonumber(v[8] or 0)
local n = 0
for i = 0, secs * 30 do
	if not w.ships[s.id] then break end
	local st = s.state
	local r, f, sx, sz = Sea.whirl(st.x, st.z, st.t)
	if i * 24 >= n * 30 then
		n += 1
		print(string.format("%.3f %.2f %.2f %.2f %.4f %.4f %.4f %.1f %.2f %.2f %.2f %.3f %s", st.t, st.x, st.y, st.z, st.yaw, st.pitch, st.roll, r or 9999, f, st.sail, st.rudder, s.damage.health / s.damage.maxHealth, event == "" and "-" or event))
		event = ""
	end
	if r and plan ~= "adrift" then
		local want = plan == "good" and Whirl.course(sx, sz, f) or plan == "straight" and math.atan2(-(st.x - W.x), -(st.z - W.z)) or st.yaw
		if plan == "in" then want = math.atan2(-(sx - sz * 0.45), -(sz + sx * 0.45)) end
		if plan == "down" then want = math.atan2(-(sx - sz * 1.6), -(sz + sx * 1.6)) end
		s.input.rudder = math.clamp(-Whirl.near(want, st.yaw) * 3, -1, 1)
		s.input.sail = sail
	end
	w:step(w.t + 1 / 30 * 1.0001)
end
