-- Walks and sails under the living ceiling, frame by frame: how fast does a colony's shine change because of its own rock, and how often does it go and come back within three seconds?
local P = require("./player")
local E, w = P.E, P.E.world
local RS = w:GetService("ReplicatedStorage")
P.start()
E.run(function()
	local Below, V = E.require(RS.Below), E.require(RS.BelowVault)
	local ROOF, Data = Below.Roof, E.require(RS.BelowVaultData)
	local vault = V.new(ROOF, Data)
	local function play(name, from, over, rate, x, z, dx, dz, speed, seconds)
		local st, blink, fast, gone = {}, 0, 0, 0
		local since, t = 1e9, 0
		local list
		for frame = 0, seconds * 30 do
			t = frame / 30
			local ex, ez = x + dx * speed * t, z + dz * speed * t
			since += speed / 30
			local again = since >= 25
			if again then since = 0 list = vault:fields(ex, ez) end
			for k = 1, 2 do local f = list[k] -- the two whole fields of quality 2
				if f.id == 7 then continue end
				for p in Data[f.kind].pockets do
					local id = f.id * 100 + p
					local s = st[id]
					if again or not s then
						local g = ROOF.Own.Left + (1 - ROOF.Own.Left) * math.clamp((vault:own(f, Data[f.kind].marks[p], ex, -2990, ez) - from) / over, 0, 1)
						if not s then s = { is = g, goal = g, hist = {} } st[id] = s end
						s.goal = g
					end
					local step = math.clamp(s.goal - s.is, -rate / 30, rate / 30)
					s.is += step fast = math.max(fast, math.abs(step) * 30)
					-- a blink: 0.35 down and up again, or up and down, within three seconds
					table.insert(s.hist, s.is) if #s.hist > 90 then table.remove(s.hist, 1) end
					if not s.rest or t > s.rest then
						local a, lo, hi, b = s.hist[1], 9, -9, s.is for _, v in s.hist do lo = math.min(lo, v) hi = math.max(hi, v) end
						if math.min(a, b) - lo > 0.35 or hi - math.max(a, b) > 0.35 then blink += 1 s.rest = t + 3 end
					end
				end
			end
		end
		return blink, fast
	end
	for _, way in { { "beach on foot", -5960, 4150, 0, 1, 16, 50 }, { "along on foot", -6400, 4600, 1, 0, 16, 60 }, { "out by ship", -5700, 5000, 0, 1, 40, 60 } } do
		local tag, x, z, dx, dz, speed, sec = table.unpack(way)
		for _, o in { { "as it is", 0.6, 0.2, 7.2 }, { "slower", 0.6, 0.2, 0.4 }, { "wider", 0.45, 0.45, 7.2 }, { "wider+slower", 0.45, 0.45, 0.4 }, { "slower still", 0.6, 0.2, 0.25 } } do
			local blink, fast = play(o[1], o[2], o[3], o[4], x, z, dx, dz, speed, sec)
			print(("BLINK %-14s %-13s %3d in %d s, fastest %.2f a second"):format(tag, o[1], blink, sec, fast))
		end
	end
end, P.client)
