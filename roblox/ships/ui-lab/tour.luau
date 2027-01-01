-- Purpose: walks through the ship's book like a player would and takes a picture of every page (run.py loads the lab first).
local L, C = LAB, LAB.c
local T = L.toasts
for _, id in { "ShipTimber", "SailCanvas", "WhaleBone", "WhaleSinew", "Bar_Iron", "WhaleOil", "Bar_Copper", "SeamPlate", "LeviathanRib" } do L.have[id] = 60 end
L.gold(9000)
L.Client.open("ship")
L.press("TO THE YARD") L.shot("01-first-ship", T)
assert(L.Client.act("buyShip", { id = "Jaeger" }), "buy")
L.gold(3000)
for _, id in { "RedLantern", "DrakeSkull" } do assert(L.Client.act("buyPart", { id = id }), id) assert(L.Client.act("fit", { id = id }), id) end
for _, id in { "HidePlating" } do L.parts[id] = 1 assert(L.Client.act("fit", { id = id }), id) end
L.parts.SilentTusk = 1 assert(L.Client.act("fit", { id = "SilentTusk" }), "tusk")
L.parts.StandingTooth = 1 L.parts.CoilKeel = 1
for _, k in { "Hull", "Hull", "Bows" } do assert(L.Client.act("upgrade", { key = k }), k) end
L.Client.act("hands", { n = 28 }) L.Client.act("buy", { id = "stores", n = 30 }) L.Client.act("buy", { id = "oil", n = 16 }) L.Client.act("buy", { id = "timber", n = 14 }) L.Client.act("buy", { id = "canvas", n = 8 })
L.gold(864) L.have.LeviathanRib = 0 L.have.Bar_Iron = 9
C.ships.Jaeger.hp, C.ships.Jaeger.sl = .82, .9
L.press("SHIP") L.shot("02-ship", T)
L.press("Slot_ram") L.shot("03-slot-ram", T)
L.press("CREW") L.shot("04-crew", T)
for id, o in L.Data.Officers do if o.harbour == "sirens_end" then WHO = WHO or id end end
L.gold(2000)
for _, id in L.Data.OfficerOrder do if L.Data.Officers[id].harbour == "sirens_end" and #WHO > 0 then FIRST = FIRST or id end end
L.press(L.Data.Officers[FIRST].name) L.shot("05-officer-ashore", T)
assert(L.Client.act("hire", { id = FIRST }), "hire")
for _, id in L.Data.OfficerOrder do
	if id ~= FIRST and not L.Company.officerAt(C, L.Data.Officers[id].post) then
		C.offs[id] = { ch = 0, since = 6 }
		if L.Company.quarters(C) and next(C.offs) then N = (N or 1) + 1 end
		if N == 5 then break end
	end
end
C.sound = 12
C.seen["region:orchard"], C.seen["region:cradle"], C.seen["region:bay"] = true, true, true
for _, id in { "hearthholm", "dalbry", "sirens_end" } do C.seen[id] = true end
L.gold(612)
L.press("CREW") L.shot("06-officer-aboard", T)
C.dread, C.lost = 34, 5
L.press("HOLD") L.shot("07-hold", T)
L.press("YARD") L.shot("08-yard", T)
C.deeds = { Caulking = 64, StemBands = 30, BoltRacks = 212, TakenBoards = 5, RunningGear = 71.4, DeckLamps = 44, LashedBarrels = 7, Grapnels = 2, StormLines = 33, SandBuckets = 1 }
C.ships.Jaeger.work = { Caulking = 2, StemBands = 3, BoltRacks = 1, TakenBoards = 1, RunningGear = 2, DeckLamps = 1, LashedBarrels = 1, StormLines = 1 }
L.press("WORKS") L.shot("15-works", T)
L.press("LOG") L.shot("09-log", T)
L.press("CREW") L.press("LISTEN") L.shot("10-chapter", T)
C.offs[FIRST].ch = 2 L.press("CLOSE") C.sound = 40
L.press("CREW") L.shot("11-crew-late", T)
if pcall(L.press, "LISTEN") then L.shot("12-choice", T) end
C.offs[FIRST].ch = 3 L.press("CREW")
L.Client.close()
-- at sea
C.lamp = true
L.place.harbour, L.place.night, L.place.deep = nil, true, 1
L.out({ id = 1, hp = .61, sl = .8, mast = true })
L.Client.open("ship") L.Client.close()
L.tell.OnClientEvent:Fire("State", { c = C, place = L.place, rate = 2, why = "Deep water, by night", gold = 612, have = L.have, parts = L.parts, out = { id = 1, hp = .61, sl = .8, mast = true }, mending = false, wages = 0, prayed = 0 })
L.tell.OnClientEvent:Fire("Tick", 57, 3.4, "Deep water, by night", 23, 17, 9, 6, 4, true, false, nil)
L.shot("13-at-sea", T)
L.Client.open("hold") L.shot("14-hold-at-sea", T)
