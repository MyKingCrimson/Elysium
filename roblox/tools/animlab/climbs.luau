-- Every set of shrouds of every hull, up, lookout, slide and down again on a ship that lies still: the largest jump of the body, hands and feet per 1/120 s.
-- "track" prints the body's middle instead, for clear_climb.py.
local RIG = require({ __mod = "RigClimb" })
local track = ARGS[1] == "track"
local DT = 1 / 120
for _, hull in { "StormCutter", "Longship", "Cog", "WhiteOak", "Jaeger", "Bulwark", "Deepmaw" } do
	for n, l in RIG.ladders(hull) do
		local w = l.wall or l
		local e = l.entry
		local rope = l.foot + l.along * l.gate
		local start = if l.wall then l.wall.foot + Vector3.new(-l.side * 2.4, 3, 0) else Vector3.new(rope.X - l.side * 1.7, if hull == "StormCutter" then 6.51 else rope.Y + 2.9, rope.Z + 1.6 * e)
		local s = RIG.new(l, start, if l.wall then -l.side * math.pi / 2 else 0, Vector3.zero)
		local last, worst, modes, t, done = {}, {}, {}, 0, false
		local was = ""
		while not done and t < 40 do
			t += DT
			local up = t < 16
			local shape = RIG.step(s, DT, { climb = if up then 1 elseif t > 17.5 and s.s <= l.first + 0.1 then -1 else 0, fast = t > 1, look = s.ladder == l and s.s > l.last - 0.1 and t > 10 and t < 15, slide = t > 17 and s.mode ~= "wall", off = t > 17.5 and s.s <= l.first + 0.1, roll = 0 })
			if s.mode ~= was then was = s.mode table.insert(modes, string.format("%s@%.1f", was, t)) end
			if track then print(string.format("%s %d %s %.3f %.3f %.3f %.3f", hull, n, s.mode, shape.root.X, shape.root.Y, shape.root.Z, t)) end
			for k, v in { root = shape.root.Position, handR = shape.handR, handL = shape.handL, footR = shape.footR, footL = shape.footL } do
				local on = if k == "root" then 1 else shape["on" .. string.upper(string.sub(k, 1, 1)) .. string.sub(k, 2)]
				if last[k] and on > 0.5 then local d = (v - last[k]).Magnitude if d > (worst[k] and worst[k][1] or 0) then worst[k] = { d, t, s.mode } end end
				last[k] = if on > 0.5 then v else nil
			end
			done = shape.done
		end
		if not track then
			local o = {}
			for k, v in worst do table.insert(o, string.format("%s %.2f@%.1f%s", k, v[1], v[2], v[3])) end
			print(hull, n, done and "done" or "NOT DONE", string.format("%.1f..%.1f", l.first, l.last), table.concat(modes, " "), "|", table.concat(o, "  "))
		end
	end
end
