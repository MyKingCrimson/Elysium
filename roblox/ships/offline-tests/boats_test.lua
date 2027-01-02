-- Purpose: the boats of class one and the ships of class two: their boards stay above the sea they lie in, oars dip when they pull, rower and tiller hands meet the wood, no mast to lose on a skiff. Run from roblox/ships: luau -O2 offline-tests/boats_test.lua
-- Dependencies: ../film/real_sea (the sea thread's own code, see README). Public: none; prints ALL OK or stops with an error.
local C, Sim, Deck, Damage, Muster = require("../ShipConfig"), require("../ShipSim"), require("../ShipDeck"), require("../ShipDamage"), require("../Muster")
local realSea = require("../film/real_sea")
local DT, fails = C.Sim.Step, 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name .. "  " .. (note or "")) if not ok then fails += 1 end end
local BOATS = { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship" }

for _, id in BOATS do
	local h = C.hull(id)
	for _, place in { { "a working day on the shelf", -15500, 2000, 0.6 }, { "a rough sea", -15500, 2000, 1.5 }, { "a storm", -20000, -6000, 1.5 } } do
		local sea = realSea(place[2], place[3], place[4], nil)
		local wet, all, worst = 0, 0, 0
		for _, yaw in { 0, 1.6, 3.1 } do
			local s = Sim.new(id, 0, 0, yaw, 100)
			for i = 1, 60 / DT do
				Sim.step(s, { sail = 2, rudder = 0, brace = false }, sea, { x = 0.35, z = 0.937, strength = 1 }, DT)
				if i > 150 and i % 5 == 0 then
					for _, f in Deck.floors(id) do
						for _, p in { { f.x0, f.z0 }, { f.x1, f.z0 }, { 0, (f.z0 + f.z1) / 2 }, { f.x0, f.z1 }, { f.x1, f.z1 } } do
							local x, y, z = Sim.toWorld(s, p[1] * 0.85, f.y, p[2] * 0.95)
							local over = sea.height(x, z, s.t) - y
							all += 1
							if over > 0 then wet += 1 worst = math.max(worst, over) end
						end
					end
				end
			end
		end
		check(("%s: the sea stays out of her on %s"):format(id, place[1]), wet / all < (place[1] == "a storm" and 0.12 or place[1] == "a rough sea" and 0.06 or 0.005), ("%.2f%% of the time a corner of the deck is under, at most %.1f studs"):format(100 * wet / all, worst))
	end
	-- everyone stands on the deck, and nobody inside anybody else
	local seen = {}
	for _, p in Muster.list(id) do
		local on = false
		for _, f in Deck.floors(id) do on = on or p.x >= f.x0 and p.x <= f.x1 and p.z >= f.z0 and p.z <= f.z1 end
		check(("  %s stands on a deck"):format(p.id), on)
		for _, q in seen do check(("  %s and %s have room"):format(p.id, q.id), (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 > 9) end
		table.insert(seen, p)
	end
end

do -- the stroke
	local lock = C.hull("Skiff").oarlock
	local reach, low, high = 8.9, math.huge, -math.huge -- studs from the lock to the tip of the blade
	local R = C.Oars.Round
	for t = 0, R, 0.05 do
		local sweep, dip = Deck.stroke(t, 3, 0, 1)
		local tip = lock.y - reach * math.sin(dip)
		if t > 0.12 * R and t < 0.4 * R then low = math.min(low, tip) check("  the blade is in the water while it goes astern", tip < 0.1, ("%.2f"):format(tip)) end
		if t > 0.54 * R and t < 0.96 * R then high = math.max(high, tip) check("  and clear of it on the way back", tip > 0.8, ("%.2f"):format(tip)) end
		local g = Deck.grip("Skiff", Muster.post("Skiff", "helm"), 1, 1, t, 3, 0)
		check("  the hands stay within reach", g[1][1] < 0 and g[2][1] > 0 and g[1][3] < -0.2 and g[1][3] > -3.1 and g[1][2] > 1.6 and g[1][2] < 3.4, ("%.2f %.2f %.2f"):format(g[1][1], g[1][2], g[1][3]))
	end
	local _, port = Deck.stroke(0.6, 3, 1, -1) local _, starboard = Deck.stroke(0.6, 3, 1, 1)
	check("the oar on the outside of a turn does the work", port > starboard, ("%.2f %.2f"):format(port, starboard))
end
do -- a bank of oars: rowers of a longship
	local Crew = { row = 0 }
	local h = C.hull("Longship")
	local bank = h.bank
	for n, lock in bank.locks do
		for side = -1, 1, 2 do
			local seat = { x = side * (lock.x - bank.Inboard + 0.6), y = h.deck, z = lock.z - bank.Seat, yaw = math.pi, oar = n }
			for t = 0, C.Oars.Round, 0.1 do
				for sail = 0, 3 do
					local g = Deck.grip("Longship", seat, 1, 1, t, sail, 0)
					for i = 1, 2 do
						local x, y, z = g[i][1], g[i][2], g[i][3]
						if not (math.abs(x) < 1.6 and y > 1.6 and y < 4.4 and z < 0.5 and z > -3.2) then Crew.row += 1 Crew.far = ("oar %d hand %d at %.2f %.2f %.2f"):format(n, i, x, y, z) end
					end
					local sweep, dip = Deck.stroke(t, Deck.bankPull(sail), 0, side, bank)
					local tip = lock.y - 17.5 * math.sin(dip)
					if sail > 1 and (sweep ~= 0 or tip < 0.4) then Crew.row += 1 Crew.far = "the oars rest above the water under half sail and more" end
				end
			end
		end
	end
	check("every rower of the longship reaches the loom", Crew.row == 0, Crew.far)
end
do -- no mast, no cloth
	local d = Damage.new("Skiff")
	Damage.hit(d, { amount = 60, sail = 500, kind = "bolt", side = 1 } :: any, 1)
	check("a skiff has no mast to lose and no cloth to tear", d.mast and d.sails == d.maxSails and d.health < d.maxHealth * C.Combat.MastHealth + 61)
	check("she is not shown slower for it", (function() local s = Sim.new("Skiff", 0, 0, 0, 0) for _ = 1, 600 do Sim.step(s, { sail = 3, rudder = 0, brace = false }, { height = function() return 0 end, ground = function() return -200 end }, { x = 0, z = 1, strength = 1 }, DT) end return s.u > 23 end)())
end
print(fails == 0 and "ALL OK" or fails .. " FAILED") if fails > 0 then error("failed") end
