-- A way out to the open sea from every harbour and landing, for the largest hull of each size: a flood over the sea bed, wide enough for her beam.
-- Where it is shut at the lowest tide: how far the water must rise first, and for how much of the time it stands that high.
local P = require("./player")
local E, w = P.E, P.E.world
local RS = w:GetService("ReplicatedStorage")
local only, fine = ((...) or ""):match("^([%w_]*)/?(%d*)$") -- arg: "", a harbour's id, or "hearthholm/10" for cells of 10 studs
local S, N = tonumber(fine) or 20, 260 -- a square of 5,200 studs round each desk
E.run(function()
	local Waters, Berths, Conf = E.require(RS.Ships.ShipWaters), E.require(RS.Ships.HarbourBerths), E.require(RS.Ships.ShipConfig)
	local t, sea, bad = Waters.lowest(), Waters.upper, 0
	local OUT, HIGH, top = 20000, {}, t -- OUT: a place in the open sea whose level stands for the tide
	while sea.level(OUT, 0, top + 5) >= sea.level(OUT, 0, top) do top += 5 end
	print("TIDE", sea.level(OUT, 0, t), sea.level(OUT, 0, top), top - t, "s of rising")
	for _, p in Berths.Places do
		if p.closed or only ~= "" and only ~= p.id then continue end
		sea, N = Waters.of(p.desk[2]), if p.desk[2] < -1000 then 2600 // S else 5200 // S -- no tide below, and less to cross
		local x0, z0, deep = p.desk[1] - N * S / 2, p.desk[3] - N * S / 2, {}
		local low = deep
		local function sound(at, into) for j = 0, N - 1 do for i = 0, N - 1 do into[j * N + i] = sea.depth(x0 + (i + 0.5) * S, z0 + (j + 0.5) * S, at) end end return into end
		sound(t, low)
		for _, id in { "StormCutter", "Jaeger", "Deepmaw", "Bulwark" } do
			local hull = Conf.hull(id)
			local r = math.ceil((hull.beam / 2 + 4) / S)
			local function free(i, j)
				for a = -r, r do for b = -r, r do
					if a * a + b * b <= r * r and (deep[math.clamp(j + b, 0, N - 1) * N + math.clamp(i + a, 0, N - 1)]) < hull.draft + 1 then return false end
				end end
				return true
			end
			for k, b in p[Berths.class(id)] do
				deep = low
				local function way()
					local i, j = (b[1] - x0) // S, (b[2] - z0) // S
					local seen, list, n, out = { [j * N + i] = true }, { { i, j } }, 1, false
					local start = free(i, j)
					while n <= #list and not out do
						local c = list[n] n += 1
						for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local u, v = c[1] + d[1], c[2] + d[2]
							if u < 0 or v < 0 or u >= N or v >= N then out = true break end
							if not seen[v * N + u] and free(u, v) then seen[v * N + u] = true table.insert(list, { u, v }) end
						end
					end
					return out
				end
				local out = way()
				if not out then bad += 1 end
				if out then
					print("ok", p.name, id, k)
					continue
				end
				-- the tide is not equally high everywhere, so the sea is sounded again at real moments between the lowest and the highest
				local a, z = t, top
				if not HIGH[p.id] then HIGH[p.id] = sound(top, {}) end
				deep = HIGH[p.id]
				if not way() then print("SHUT at every tide", p.name, id) break end
				for _ = 1, 6 do
					local m = (a + z) / 2
					deep = sound(m, {})
					if way() then z = m else a = m end
				end
				local need, over, run, longest = sea.level(OUT, 0, z), 0, 0, 0
				for n = 0, 1439 do
					if sea.level(OUT, 0, t + n * 25) >= need then over += 1 run = 0 else run += 25 longest = math.max(longest, run) end
				end
				print("SHUT at low", p.name, id, k, ("opens when the open sea stands at %.1f (it goes from %.1f to %.1f): %d%% of the time, longest wait %d s"):format(need, sea.level(OUT, 0, t), sea.level(OUT, 0, top), over / 14.4, longest))
				break
			end
		end
	end
	print(bad == 0 and "WAYS: every one open at the lowest tide" or ("WAYS: %d shut"):format(bad))
end, P.server)
