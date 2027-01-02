local RIG, ANIMS = require({ __mod = "RigClimb" }), require({ __mod = "WeaponAnims" })
local L = RIG.ladder(Vector3.new(7.65, 5.73, -5.94), Vector3.new(7.95, 5.67, -1.35), Vector3.new(.81, 58.05, -4.03))
local b = Body.new(nil) b:setStance("Idle")
local st = RIG.new(L, Vector3.new(5.6, 6.51, 0.6), -math.pi / 2)
local out, worst, last = {}, {}, {}
local T = tonumber(ARGS[1] or 9)
function show(b, s)
	b.root.CFrame = s.root
	for _, k in b.ORDER do b.joints[k].Transform = ANIMS.toJoint(b.joints[k], s.pose[k] or { 0, 0, 0 }) end
	b:solve()
	for _, right in { true, false } do
		local n = right and "R" or "L"
		local a, e = ANIMS.armTo(b.char, right, s["hand" .. n], b.parts.W.CFrame)
		local S, E, w = b.joints[n .. "S"], b.joints[n .. "E"], s["onHand" .. n]
		if a then S.Transform, E.Transform = S.Transform:Lerp(a, w), E.Transform:Lerp(e, w) end
		local h, k = ANIMS.legTo(b.char, right, s["foot" .. n], b.parts.R.CFrame, 0.55)
		w = s["onFoot" .. n]
		if h then local H, K = b.joints[n .. "H"], b.joints[n .. "K"] H.Transform, K.Transform = H.Transform:Lerp(h, w), K.Transform:Lerp(k, w) end
	end
	b:solve()
end
for f = 0, T * 24 do
	local t = f / 24
	local s
	for i = 1, 5 do
		s = RIG.step(st, 1 / 120, { climb = (t < 1.2 or t > 5.4) and 0 or 1, look = t > 6 and t < 7.6, slide = t > 7.8, off = t > 10, roll = 0 })
		show(b, s)
		for _, k in b.ORDER do local cf = b.parts[k].CFrame local v = cf.Position if last[k] then local d = (v - last[k]).Magnitude if d > (worst[k] and worst[k][1] or 0) then worst[k] = { d, t } end end last[k] = v end
	end
	local r = {}
	for _, key in b.ORDER do local cf = b.parts[key].CFrame local w, x, y, z = QuatOf(cf) for _, n in { cf.X, cf.Y, cf.Z, w, x, y, z } do table.insert(r, string.format("%.4f", n)) end end
	table.insert(out, '{"b":[' .. table.concat(r, ",") .. "]}")
end
local bx = {}
local function rope(p, q, w) for i = 0, 200 do local m = p:Lerp(q, i / 200) table.insert(bx, ("[%.2f,%.2f,%.2f,%.2f,0.3,%.2f,\"#4a3a28\"]"):format(m.X, m.Y, m.Z, w, w)) end end
rope(Vector3.new(7.65, 5.73, -5.94), L.top, .12) rope(Vector3.new(7.84, 5.69, -3.65), L.top, .12) rope(Vector3.new(7.95, 5.67, -1.35), L.top, .12)
for i = 1, 37 do local s = i * 1.35 local c = L.foot + L.up * s table.insert(bx, ("[%.2f,%.2f,%.2f,0.1,0.1,%.2f,\"#6a5a40\"]"):format(c.X, c.Y, c.Z, 2 * L.half * (1 - s / L.long))) end
table.insert(bx, '[2,3.4,-3,10,0.2,14,"#a07a50"]') table.insert(bx, '[7.4,4.6,2,0.4,2.2,14,"#6a4a30"]')
if ARGS[2] == "json" then print('{"boxes":[' .. table.concat(bx, ",") .. '],"frames":[' .. table.concat(out, ",") .. "]}") else for k, v in worst do print(k, string.format("%.3f at %.2f", v[1], v[2])) end print("last", st.ladder.last, st.s) end
