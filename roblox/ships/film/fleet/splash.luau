-- The ship of a film scene and the water she throws up, for the page (water.js). Run from the folder that holds run/ (the sea) and ships/.
-- args: the scene's Lua table, first picture, how many, eye table -> lines "P rise dip slam dig fore way seconds height", then one binary block per picture (corners x y z nx ny nz u v a, sheets' picture, foam's picture)
local a = { ... }
local o = require("./" .. a[1]) local R = require("./washrun")(o)
local Sim = require("./ships/ShipSim")
local first, many = tonumber(a[2]), tonumber(a[3])
local wash = R.wash local w, water = wash.sheet, wash.window
print(("H %d %d %d %d %d %d %d"):format(w.corners, #w.faces, w.width, w.height, water.S, first, many))
local f = {} for _, t in w.faces do table.insert(f, (t[1] - 1) .. " " .. (t[2] - 1) .. " " .. (t[3] - 1)) end print("F " .. table.concat(f, " "))
local sheet, foam = buffer.create(w.width * w.height * 4), buffer.create(water.S * water.S * 4)
local c, n = math.cos(o.yaw), math.sin(o.yaw)
local spent = { 0, 0, 0 }
for i = first, first + many - 1 do
	local s = R.frame(i)
	local _, y0 = Sim.toWorld(s, 0, 0, 0) local _, bow = Sim.toWorld(s, 0, 0, -1) local _, right = Sim.toWorld(s, 1, 0, 0)
	local p = math.asin(bow - y0)
	print(("P %.4f %.5f %.5f %.3f %.3f %.3f %.3f %.4f"):format(y0, p, -math.asin(math.clamp((right - y0) / math.cos(p), -1, 1)), s.slam, s.dig, wash.fore, R.way, R.seconds(i)))
	local e = o.eye
	w:lay(s.x + c * e[1] - n * e[3], s.y + e[2], s.z - n * e[1] - c * e[3])
	local b = buffer.create(w.corners * 36)
	for k = 1, w.corners do
		local q = (k - 1) * 36
		for m, l in { w.x[k] - o.x, w.y[k], w.z[k] - o.z, w.nx[k], w.ny[k], w.nz[k], w.u[k], w.v[k], w.a[k] } do buffer.writef32(b, q + m * 4 - 4, l) end
	end
	w:paint(sheet) water:paint(foam, { 0.42, 0.66, 0.64 })
	print("B") print(buffer.tostring(b)) print(buffer.tostring(sheet)) print(buffer.tostring(foam))
end
