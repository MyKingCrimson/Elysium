local LEAP, ANIMS = require({ __mod = "BoardLeap" }), require({ __mod = "WeaponAnims" })
local gap, rise = tonumber(ARGS[1]), tonumber(ARGS[2])
local b = Body.new(nil) b:setStance("Idle")
local st = LEAP.new(Vector3.new(-3.6, 3, 0), gap, rise, 3)
local out, last, worst = {}, {}, {}
local function show(s)
	b.root.CFrame = s.root
	for _, k in b.ORDER do b.joints[k].Transform = ANIMS.toJoint(b.joints[k], s.pose[k] or { 0, 0, 0 }) end
	b:solve()
	for _, right in { true, false } do
		local n = right and "R" or "L"
		if s.hands > 0 then local a, e = ANIMS.armTo(b.char, right, s["hand" .. n], b.parts.W.CFrame)
			local S, E, w = b.joints[n .. "S"], b.joints[n .. "E"], s.hands
			if a then S.Transform, E.Transform = S.Transform:Lerp(a, w), E.Transform:Lerp(e, w) end end
		local w = s["onFoot" .. n]
		if w > 0 then local h, k = ANIMS.legTo(b.char, right, s["foot" .. n], b.parts.R.CFrame, 0.1)
		if h then local H, K = b.joints[n .. "H"], b.joints[n .. "K"] H.Transform, K.Transform = H.Transform:Lerp(h, w), K.Transform:Lerp(k, w) end end
	end
	b:solve()
end
local done, s
for f = 0, 60 do
	for i = 1, 5 do
		if not done then s = LEAP.step(st, 1 / 120, { rail = Vector3.new(0, 2.2, 0), lip = Vector3.new(gap, 2.2 + rise, 0), into = Vector3.new(1, 0, 0), deck = rise }, 1) done = s.done
		if done then print2 = (f * 5 + i) / 120 end end
		show(s)
		for _, k in b.ORDER do local v = b.parts[k].CFrame.Position - s.root.Position if last[k] then local d = (v - last[k]).Magnitude if d > (worst[k] and worst[k][1] or 0) then worst[k] = { d, f, st.mode } end end last[k] = v end
	end
	local r = {}
	for _, key in b.ORDER do local cf = b.parts[key].CFrame local w, x, y, z = QuatOf(cf) for _, n in { cf.X, cf.Y, cf.Z, w, x, y, z } do table.insert(r, string.format("%.4f", n)) end end
	table.insert(out, '{"b":[' .. table.concat(r, ",") .. "]}")
end
local function hull(x, y, sg) return ("[%.2f,%.2f,0,0.4,2.2,16,\"#6a4a30\"],[%.2f,%.2f,0,8,0.2,16,\"#a07a50\"],[%.2f,%.2f,0,0.4,7,16,\"#4a3420\"]"):format(x, y + 1.1, x - sg * 4, y - .1, x, y - 3.5) end
if ARGS[3] == "json" then print('{"boxes":[' .. hull(0, 0, 1) .. "," .. hull(gap, rise, -1) .. '],"frames":[' .. table.concat(out, ",") .. "]}") else print("seconds", print2) for k, v in worst do print(k, string.format("%.3f %d %s", v[1], v[2], v[3])) end end
