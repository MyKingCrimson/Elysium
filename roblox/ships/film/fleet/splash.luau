-- The ship of a film scene and the water she throws up, for the page (water.js). Run from the folder that holds run/ (the sea) and ships/.
-- With "flow" as the fourth argument also the game's own, cheaper water (HullWater), thirty steps a second: its corners follow each picture's block.
-- args: the scene's Lua table, first picture, how many, eye table -> lines "P rise dip slam dig fore way seconds height", then one binary block per picture (corners x y z nx ny nz u v a, sheets' picture, foam's picture)
local a = { ... }
local o = require("./" .. a[1]) local R = require("./washrun")(o)
local Sim = require("./ships/ShipSim")
local first, many = tonumber(a[2]), tonumber(a[3])
local wash = R.wash local w, water = wash.sheet, wash.window
-- the waves beside her go into the same list of corners as the sheet: u >= 10 marks them, .a is how white they are
local flow, fnow = a[4] == "flow" and require("./ships/HullWater").new(o.id, o.level or 3), nil
if flow then
	local owed, plain = 0, wash.step
	local put = {} local dips = wash.dip
	wash.dip = function(self, ...) dips(self, ...) flow:dip(...) end
	wash.step = function(self, s, sea, dt)
		plain(self, s, sea, dt) owed += dt
		if owed < 1 / 30 - 1e-6 then return end
		flow.windX, flow.windZ = wash.sheet.windX, wash.sheet.windZ
		flow:sea(s, function(x, z) local y, rx, rz = sea(x, z) return y, rx, rz, 0.2, 0.4, 0.4 end, owed)
		flow:fly({ X = s.x + math.cos(o.yaw) * o.eye[1] - math.sin(o.yaw) * o.eye[3], Y = s.y + o.eye[2], Z = s.z - math.sin(o.yaw) * o.eye[1] - math.cos(o.yaw) * o.eye[3] }, owed)
		owed = 0 fnow = { s.x, s.y, s.z }
	end
end
local total, faces = w.corners, table.clone(w.faces)
for _, v in wash.waves do for _, t in v.faces do table.insert(faces, { t[1] + total, t[2] + total, t[3] + total }) end total += v.corners end
print(("H %d %d %d %d %d %d %d %d"):format(total, #faces, w.width, w.height, water.S, first, many, w.corners))
local f = {} for _, t in faces do table.insert(f, (t[1] - 1) .. " " .. (t[2] - 1) .. " " .. (t[3] - 1)) end print("F " .. table.concat(f, " "))
local nl, nb, nd = 0, 0, 0
if flow then
	local lace, body = {}, {}
	local function add(into, list, by) for _, f in list do for q = 1, 3 do table.insert(into, f[q] - 1 + by) end end end
	add(lace, flow.foam.faces, 0) nl = flow.foam.corners
	for _, g in flow.groups do add(lace, g.faces, nl) nl += g.corners if g ~= flow.spill then add(body, g.faces, nb) nb += g.corners end end
	local drops = {} add(drops, flow.drops.faces, 0) nd = flow.drops.corners
	print(("W %d %d %d"):format(nl, nb, nd)) print("F " .. table.concat(lace, " ")) print("F " .. table.concat(body, " ")) print("F " .. table.concat(drops, " "))
end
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
	local b = buffer.create(total * 44)
	for k = 1, w.corners do
		local q = (k - 1) * 44
		for m, l in { w.x[k] - o.x, w.y[k], w.z[k] - o.z, w.nx[k], w.ny[k], w.nz[k], w.u[k], w.v[k], w.a[k] } do buffer.writef32(b, q + m * 4 - 4, l) end
	end
	local o2 = w.corners
	for _, v in wash.waves do
		v:lay()
		for k = 1, v.corners do
			local q = (o2 + k - 1) * 44
			for m, l in { v.x[k] - o.x, v.y[k], v.z[k] - o.z, v.nx[k], v.ny[k], v.nz[k], 10 + math.floor(v.u[k] / v.gap + 0.5) + math.min(v.much[k], 0.99), v.v[k], v.white[k], v.rim[k], v.age[k] } do buffer.writef32(b, q + m * 4 - 4, l) end
		end
		o2 += v.corners
	end
	w:paint(sheet) water:paint(foam, { 0.42, 0.66, 0.64 })
	print("B") print(buffer.tostring(b)) print(buffer.tostring(sheet)) print(buffer.tostring(foam))
	if flow then
		local b, q = buffer.create(nl * 44 + nb * 20 + nd * 28), 0
		local function put(v) buffer.writef32(b, q, v) q += 4 end
		local x, y, z = fnow[1] - o.x, fnow[2], fnow[3] - o.z
		local function place(v) put(v.x + x) put(v.y + y) put(v.z + z) end
		local g = flow.foam
		for k = 1, g.corners do place(g.at[k]) local n = g.normal[k] put(n.x) put(n.y) put(n.z) put(g.u[k]) put(g.v[k]) put(g.a[k]) put(g.b[k]) put(1) end
		for _, g in flow.groups do for k = 1, g.corners do place(g.at[k]) put(0) put(1) put(0) put(g.u[k]) put(g.v[k]) put(g.awake and g.a[k] or 0) put(0) put(g.w[k]) end end
		for _, g in flow.groups do if g ~= flow.spill then for k = 1, g.corners do place(g.at[k]) put(g.awake and g.b[k] or 0) put(g.s[k]) end end end
		g = flow.drops
		for k = 1, g.corners do place(g.at[k]) put(g.u[k]) put(g.v[k]) put(g.a[k]) put(g.w[k]) end
		print(buffer.tostring(b))
	end
end
