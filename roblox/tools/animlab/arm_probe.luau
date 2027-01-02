-- Tries one weapon-arm row in one move and says where the weapon lies: node run.cjs RUNTIME ROOT arm_probe.luau Weapon move class "sx,sy,sz,e,wx,wy,wz" [frames]
local DT = 1 / 60
local WD, LOCO = require({ __mod = "WeaponData" }), require({ __mod = "Locomotion" })
local w, mv, class = ARGS[1], ARGS[2], ARGS[3]
if ARGS[4] and ARGS[4] ~= "-" then local r = {} for n in ARGS[4]:gmatch("[^,]+") do table.insert(r, tonumber(n)) end local t = LOCO.LongArm[mv] for i = 1, 7 do t[class][i] = r[i] end end
local wd = WD[w]
local b = Body.new(w) b.stance, b.sprinting, b.loco.seed = "Idle", true, 3
local speed = mv == "climb" and 0 or 25
for _ = 1, 70 do b:step(DT, Vector3.new(0, 0, -25)) end
b.parkour = mv
local n = tonumber(ARGS[5] or "30")
local headMin, low, ahead = 9, 9, 9
for f = 1, n do
	b:step(DT, Vector3.new(0, 0, -speed))
	if f > 5 then
		local head = b.parts.N.CFrame
		for i = 0, 16 do
			local p = b.grip.CFrame * Vector3.new(0, -(wd.Butt or 0.5) + (wd.Reach + (wd.Butt or 0.5)) * i / 16, 0)
			local l = head:PointToObjectSpace(p)
			local d = math.max(math.abs(l.X), math.abs(l.Y), math.abs(l.Z)) - 0.6
			headMin = math.min(headMin, d) low = math.min(low, p.Y - (b.pos.Y - 3)) ahead = math.min(ahead, b.root.CFrame:PointToObjectSpace(p).Z)
		end
	end
	if f == math.floor(n / 2) then
		local R = b.root.CFrame
		local h, t, u = R:PointToObjectSpace(b.grip.CFrame.Position), R:PointToObjectSpace(b.grip.CFrame * Vector3.new(0, wd.Reach, 0)), R:PointToObjectSpace(b.grip.CFrame * Vector3.new(0, -(wd.Butt or 0.5), 0))
		local d = b.grip.CFrame.UpVector local hw = b.grip.CFrame.Position
		print(string.format("world: point %.2f %.2f %.2f (x right, y up, -z ahead)  hand height %.1f  chest at %.1f  root look %.2f %.2f %.2f", d.X, d.Y, d.Z, hw.Y - (b.pos.Y - 3), b.parts.W.CFrame.Y - (b.pos.Y - 3), R.LookVector.X, R.LookVector.Y, R.LookVector.Z))
		print(string.format("hand %.1f %.1f %.1f  tip %.1f %.1f %.1f  butt %.1f %.1f %.1f (x right, y up, -z ahead)", h.X, h.Y, h.Z, t.X, t.Y, t.Z, u.X, u.Y, u.Z))
	end
end
print(string.format("nearest to head %.2f  lowest %.2f  furthest ahead %.2f", headMin, low, -ahead))
