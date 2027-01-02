-- A ship in the great whirlpool on the game's own rules (ShipWorld) and the sea's own water. Run from the folder that holds run/ (the sea, SunlessOurs on) and ships/.
-- args: which(1 caught, 2 friend) r angle - - t0 seconds -> a coaster caught at r on a Jaeger's harpoon line, a line for each 1/24 s: t x y z yaw pitch roll r foam sail rudder health event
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
local function put(hull, r)
	local s = w:spawn(hull, W.x + r * math.cos(a), W.z + r * math.sin(a), math.atan2(math.sin(a), -math.cos(a)), t0, { owner = hull })
	w:setHelm(s.id, hull) s.state.sail, s.input.sail, s.state.u = 3, 3, 30
	return s
end
local caught, friend = put("Coaster", r0), put("Jaeger", r0 + 120)
local which, n = tonumber(v[1]), 0
for i = 0, secs * 30 do
	local s = which == 1 and caught or friend
	if not w.ships[s.id] then break end
	if not friend.line and i > 30 and w.ships[caught.id] and not caught.gone then
		w:tether(friend.id, caught.id, function() return 1 end, function() return caught.state.x, caught.state.z end, true)
	end
	local st = s.state
	if i * 24 >= n * 30 then
		n += 1
		local r, f = Sea.whirl(st.x, st.z, st.t)
		print(string.format("%.3f %.2f %.2f %.2f %.4f %.4f %.4f %.1f %.2f %.2f %.2f %.3f %s", st.t, st.x, st.y, st.z, st.yaw, st.pitch, st.roll, r or 9999, f, st.sail, st.rudder, s.damage.health / s.damage.maxHealth, friend.line and "line" or "-"))
	end
	for _, q in { caught, friend } do
		local r, f, sx, sz = Sea.whirl(q.state.x, q.state.z, q.state.t)
		if r then q.input.rudder = math.clamp(-Whirl.near(Whirl.course(sx, sz, f), q.state.yaw) * 3, -1, 1) end
	end
	w:step(w.t + 1 / 30 * 1.0001)
end
