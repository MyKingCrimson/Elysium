-- Tries a weapon-arm row in the crouch: node run.cjs RUNTIME ROOT crouch_probe.luau Weapon class "sx,sy,sz,e,wx,wy,wz" [walk]
local DT = 1 / 60
local WD, LOW = require({ __mod = "WeaponData" }), require({ __mod = "LowStances" })
local w, class = ARGS[1], ARGS[2]
if ARGS[3] and ARGS[3] ~= "-" then local r = {} for n in ARGS[3]:gmatch("[^,]+") do table.insert(r, tonumber(n)) end LOW.Crouch.long[class] = { { r[1], r[2], r[3] }, { r[4], 0, 0 }, { r[5], r[6], r[7] } } end
local wd = WD[w]
local b = Body.new(w) b.stance, b.loco.seed, b.low = "Idle", 3, "armed"
local vel = ARGS[4] and Vector3.new(0, 0, -8) or Vector3.zero
for _ = 1, 90 do b:step(DT, vel) end
local headMin, low, thr = 9, 9, 0
local KEYS = { R = Vector3.new(1, 0.2, 0.5), W = Vector3.new(1, 0.8, 0.5), RH = Vector3.new(0.5, 0.6, 0.5), RK = Vector3.new(0.5, 0.6, 0.5), LH = Vector3.new(0.5, 0.6, 0.5), LK = Vector3.new(0.5, 0.6, 0.5), RA = Vector3.new(0.5, 0.15, 0.5), LA = Vector3.new(0.5, 0.15, 0.5) }
for f = 1, 60 do
	b:step(DT, vel)
	for i = 0, 16 do
		local along = -(wd.Butt or 0.5) + (wd.Reach + (wd.Butt or 0.5)) * i / 16
		local p = b.grip.CFrame * Vector3.new(0, along, 0)
		local l = b.parts.N.CFrame:PointToObjectSpace(p)
		headMin = math.min(headMin, math.max(math.abs(l.X), math.abs(l.Y), math.abs(l.Z)) - 0.6) low = math.min(low, p.Y - (b.pos.Y - 3))
		if math.abs(along) > 0.45 then for k, h in pairs(KEYS) do local q = b.parts[k].CFrame:PointToObjectSpace(p) thr = math.max(thr, math.min(h.X - math.abs(q.X), h.Y - math.abs(q.Y), h.Z - math.abs(q.Z))) end end
	end
end
local R = b.root.CFrame
local d, h, t = b.grip.CFrame.UpVector, R:PointToObjectSpace(b.grip.CFrame.Position), R:PointToObjectSpace(b.grip.CFrame * Vector3.new(0, wd.Reach, 0))
print(string.format("point %.2f %.2f %.2f  hand %.1f %.1f %.1f  tip %.1f %.1f %.1f | head %.2f  lowest %.2f  through body %.2f", d.X, d.Y, d.Z, h.X, h.Y, h.Z, t.X, t.Y, t.Z, headMin, low, thr))
