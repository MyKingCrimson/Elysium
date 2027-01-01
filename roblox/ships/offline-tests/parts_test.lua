-- Purpose: the ship parts that change a rule, on the server's own code. Run from roblox/ships: luau offline-tests/parts_test.lua
local ShipConfig = require("../ShipConfig")
local ShipWorld = require("../ShipWorld")
local Dmg = require("../ShipDamage")
local Deck = require("../DeckWash")
local Stand = require("./sea_standin")
local fails = 0
local function check(name, ok, note)
	print((ok and "ok    " or "FAIL  ") .. name .. "  " .. tostring(note or ""))
	if not ok then fails += 1 end
end
-- how far off two Jaegers may lie, side to side, for the lines to hold
local function reach(mine, hers)
	local far = 0
	for gap = 2, 70, 2 do
		local w = ShipWorld.new(Stand.make("rough"), function() return { x = 0, z = 1, strength = 1 } end, function() end)
		local a = w:spawn("Jaeger", 0, 0, 0, 100, { owner = "Ann", stats = mine })
		local b = w:spawn("Jaeger", ShipConfig.hull("Jaeger").beam + gap, 0, 0, 100, { owner = "Bo", stats = hers })
		a.helm, b.damage.crippled = "Ann", true
		if w:lash(a.id, b.id, "Ann") then far = gap end
	end
	return far
end
local plain, bridge, thorn, both = reach({}, {}), reach({ board = 1.7 }, {}), reach({}, { boarded = 0.5 }), reach({ board = 1.7 }, { boarded = 0.5 })
check("bridges reach further, thorns keep others off, together they nearly cancel", plain == 26 and bridge == 44 and thorn == 12 and both == 22, plain .. " " .. bridge .. " " .. thorn .. " " .. both)
local function burns(stats)
	local d = Dmg.new("Jaeger", stats)
	Dmg.hit(d, { amount = 1, burn = 8, kind = "fire" }, 1)
	return d.burning
end
check("wet hides halve a fire, a kettle feeds it", burns({}) == 8 and burns({ burn = 0.5 }) == 4 and math.abs(burns({ burn = 1.3 }) - 10.4) < 1e-6)
local function awash(shed)
	local g = Deck.new("Jaeger", 2, 3)
	g.shed = shed
	local s = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }
	for _ = 1, 30 do g:step(s, function() return g.floor[1] + g.rail + 3 end, 1 / 30) end
	local sum = 0
	for r = 1, g.rows do sum += g.deep[r] end
	return sum
end
check("a wave-board keeps water off the deck", awash(0.5) < awash(1) * 0.85, ("%.1f of %.1f"):format(awash(0.5), awash(1)))
print(fails == 0 and "ALL OK" or fails .. " FAILED")
