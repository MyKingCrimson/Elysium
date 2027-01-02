-- Every harbour and landing, every hull, at the lowest and the highest tide: does she float where she is put, does she stay there, and can she sail out? With the game's own sea, rock and ship code.
-- Prints one table row per harbour for the report.
local P = require("./player")
local E, w = P.E, P.E.world
local RS = w:GetService("ReplicatedStorage")
local part, parts = ((...) or "1/1"):match("(%d+)/(%d+)") -- a share of the places, to run side by side
part, parts = tonumber(part), tonumber(parts)
local bad, rows = 0, {}
local function all()
	local Ships = RS.Ships
	local Waters, Berths, Conf, World, Sim, Sea = E.require(Ships.ShipWaters), E.require(Ships.HarbourBerths), E.require(Ships.ShipConfig), E.require(Ships.ShipWorld), E.require(Ships.ShipSim), E.require(RS.Sea)
	local low = Waters.lowest()
	local high, most = low, -1e9
	for i = 0, 400 do local y = Sea.level(20000, 0, low + i * 90) if y > most then most, high = y, low + i * 90 end end
	print(("TIDE low %.1f high %.1f"):format(Sea.level(20000, 0, low), most))
	local hulls = {}
	for id in Conf.Hulls do table.insert(hulls, id) end
	table.sort(hulls, function(a, b) return Conf.hull(a).draft < Conf.hull(b).draft end)
	local wind = { x = 0.94, z = 0.34, strength = 1 }
	for at, p in Berths.Places do
		if at % parts ~= part % parts then continue end
		local sea = Waters.of(p.desk[2])
		local cells = {}
		for _, id in hulls do
			local hull, list = Conf.hull(id), Berths.berths(p, id)
			if #list == 0 then
				table.insert(cells, id .. " no room")
				continue
			end
			local first = list[1]
			local far = math.sqrt((first[1] - p.desk[1]) ^ 2 + (first[2] - p.desk[3]) ^ 2)
			local worst = 1e9
			for n, t in if sea == Waters.upper then { low, high } else { low } do
				for k, b in list do
					local own = Berths.class(id)
					if not table.find(p[own], b) then continue end
					worst = math.min(worst, sea.depth(b[1], b[2], t) - hull.draft)
					if k > 1 and hull.draft ~= 21.7 and id ~= "Jaeger" and id ~= "Longship" then continue end -- the other places: the largest of each size
					local W = World.new(Waters.upper.hull, function() return wind end, function() end)
					local s = W:spawn(id, b[1], b[2], b[3], t, { owner = "me", sea = sea.hull, water = sea ~= Waters.upper and sea.id or nil, held = true })
					local ground = 0
					local function go(seconds) for i = 1, seconds * 30 do W:step(t + (W.ticks or 0) / 30) W.ticks = (W.ticks or 0) + 1 if s.state.aground then ground += 1 end end end
					go(40)
					local drift = math.sqrt((s.state.x - b[1]) ^ 2 + (s.state.z - b[2]) ^ 2)
					local still = ground
					s.owner = "me" W:setHelm(s.id, "me") W:input(s.id, "me", 2, 0, false) go(25)
					local way = math.sqrt((s.state.x - b[1]) ^ 2 + (s.state.z - b[2]) ^ 2)
					local ok = still == 0 and drift < 12 and (way > 50 or hull.rowed) and s.damage.health / s.damage.maxHealth > 0.97
					if not ok then bad += 1 end
					if not ok or ground > 0 then print(("%s %s %s tide, place %d: aground %d steps lying, %d sailing, drifts %.0f, makes %.0f, health %.2f, under her %.1f"):format(ok and "note" or "FAIL", p.name, id .. (n == 1 and " low" or " high"), k, still, ground - still, drift, way, s.damage.health / s.damage.maxHealth, sea.depth(b[1], b[2], t) - hull.draft)) end
				end
			end
			table.insert(cells, ("%s %d/%.1f"):format(id, far, worst))
		end
		table.insert(rows, p.name .. " | " .. table.concat(cells, " | "))
	end
end
E.run(all, P.server)
for _, r in rows do print("ROW " .. r) end
print(bad == 0 and "HARBOURS: all of them float, lie still and sail out" or ("HARBOURS: %d fail"):format(bad))
