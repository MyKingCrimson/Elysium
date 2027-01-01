-- Carrier and carried together through the weld of RescueService.pickUp:
--   node run.cjs RUNTIME ROOT pair_check.luau [x y z] [json]
-- x y z = BodyConfig.Stance.Carry.at (default 0.2 1.75 0.25). Prints how the two bodies lie on each other;
-- with "json" as the last argument prints a recording of both for stills.cjs (second body as panel.pair).
local DT = 1 / 60
local LOW = require({ __mod = "LowStances" })
local at = { tonumber(ARGS[1]) or 0.2, tonumber(ARGS[2]) or 1.75, tonumber(ARGS[3]) or 0.25 }
local OVER = CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-90), 0, 0)
local a, b = Body.new(nil), Body.new(nil)
a.stance, b.stance, a.over = "Idle", "Idle", "carrying"
for _ = 1, 30 do b:step(DT, Vector3.zero) end
b:play(LOW.clip("carried", b:stancePose()), nil, 6)
local v = Vector3.new(0, 0, -16 * LOW.Carrying.pace)
for _ = 1, 90 do a:step(DT, v) b:step(DT, Vector3.zero) end
local HALF = { R = Vector3.new(1, 0.2, 0.5), W = Vector3.new(1, 0.8, 0.5), N = Vector3.new(0.6, 0.6, 0.6) }
local LIMB = Vector3.new(0.5, 0.6, 0.5)
local function inside(part, half, p) local q = part.CFrame:PointToObjectSpace(p) return math.min(half.X - math.abs(q.X), half.Y - math.abs(q.Y), half.Z - math.abs(q.Z)) end
local limbWhere, each = "", {}
local deep, where, gapMin, gapMax, low, limbDeep = 0, "", 9, -9, 9, 0
local fa, fb = {}, {}
for f = 1, 60 do
	a:step(DT, v) b:step(DT, Vector3.zero)
	local T = a.root.CFrame * OVER * b.root.CFrame:Inverse()
	local ground = a.pos.Y - 3
	for key, part in pairs(b.parts) do
		local cf = T * part.CFrame
		local half = HALF[key] or LIMB
		for sx = -1, 1, 0.5 do for sy = -1, 1, 0.5 do for sz = -1, 1, 0.5 do
			local p = cf * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
			low = math.min(low, p.Y - ground)
			for k2, h2 in pairs(HALF) do
				local d = inside(a.parts[k2], h2, p)
				if HALF[key] and d > deep then deep, where = d, key .. " in carrier's " .. k2 end
				if not HALF[key] and d > limbDeep then limbDeep, limbWhere = d, key .. " in " .. k2 end
				if d > (each[key .. ">" .. k2] or 0.05) then each[key .. ">" .. k2] = d end
			end
		end end end
	end
	-- the belly (underside of the carried lower torso, which faces down) over the top of the carrier's upper torso
	local belly = (T * b.parts.R.CFrame * Vector3.new(0, 0, -0.5)).Y
	local top = (a.parts.W.CFrame * Vector3.new(0, 0.8, 0.3)).Y
	gapMin, gapMax = math.min(gapMin, belly - top), math.max(gapMax, belly - top)
	if ARGS[#ARGS] == "json" then
		table.insert(fa, a:record())
		local out = {}
		for _, key in ipairs({ "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }) do
			local cf = T * b.parts[key].CFrame
			local w, x, y, z = QuatOf(cf)
			table.insert(out, string.format("%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f", cf.X, cf.Y, cf.Z, w, x, y, z))
		end
		table.insert(fb, "[" .. table.concat(out, ",") .. "]")
	end
end
if ARGS[#ARGS] == "each" then for k, d in pairs(each) do print(string.format("  %s %.2f", k, d)) end end
if ARGS[#ARGS] == "json" then
	print(string.format('{"weapon":"none","reach":0,"butt":0.5,"floor":0,"marks":[],"frames":[%s],"pair":[%s]}', table.concat(fa, ","), table.concat(fb, ",")))
else
	print(string.format("weld at %.2f %.2f %.2f: belly over the carrier's shoulders %.2f to %.2f studs (0 = resting, below 0 = inside); torso or head deepest inside the carrier %.2f (%s); limbs deepest inside %.2f (%s); lowest point of the carried %.2f over the ground",
		at[1], at[2], at[3], gapMin, gapMax, deep, where, limbDeep, limbWhere, low))
end
