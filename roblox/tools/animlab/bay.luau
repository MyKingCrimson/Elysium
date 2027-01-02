-- One uncut stretch at the Long Strand (sea viewer): up from a leap overboard, a crawl to a stone quay, out over its edge, a run, a flat dive off the end, crawl, feet find ground, wade, run.
local SEA, GROUND = require({ __mod = "Sea" }), require({ __mod = "Strand" })
local ROUGH = 0.3
SEA.setClock(0, 1) SEA.setRough(ROUGH, ROUGH, 0, 1)
local T0, long = tonumber(ARGS[1] or 1300), tonumber(ARGS[2] or 17)
local QX0, QX1, QZ, QW, TOP = -9790, -9738, -1500, 5, 2.9 -- the quay
local w = Swimmer.new(Vector3.new(-9838, 3, -1500), -math.pi / 2)
w.surface = function(x, z, t) return (SEA.height(x, z, T0 + t)) end
w.ground = function(x, z) if x > QX0 and x < QX1 and math.abs(z - QZ) < QW then return TOP end return GROUND(x, z) end
w.how, w.lie, w.vel, PHASE = "flat", 1.9, Vector3.new(17, -20, 0), 3.14
local out, look, drops = {}, -math.pi / 2, {}
for f = 0, long * 24 - 1 do
	for _ = 1, 5 do
		local x = w.pos.X
		local climbing = x > QX0 - 2.7 and x < QX0
		local bend = x > -9660 and 0.35 or 0
		w:step(1 / 120, { x = math.cos(bend), z = -math.sin(bend), strong = true, climb = climbing, speed = 21 })
	end
	local s, g = w.surface(w.pos.X, w.pos.Z, w.time), w.ground(w.pos.X, w.pos.Z)
	local r = w:record()
	table.insert(out, r:sub(1, -2) .. (',"s":%.3f,"g":%.3f,"n":%d}'):format(s, g, #w.steps))
end
local st = {}
for _, q in w.steps do table.insert(st, ("[%.3f,%.2f,%.2f,%.2f,%.2f]"):format(q[1], q[2], q[3], q[4], q[5])) end
print(('{"quay":[%d,%d,%d,%d,%.1f],"steps":[%s],"frames":[%s]}'):format(QX0, QX1, QZ, QW, TOP, table.concat(st, ","), table.concat(out, ",")))
