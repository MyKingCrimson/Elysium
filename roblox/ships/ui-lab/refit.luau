-- Purpose: the book while a Jaeger is fitted out at Siren's End, one page per part, then an officer and the first page of their story (film/night). STAGE is set by the caller.
local L, C, T = LAB, LAB.c, LAB.toasts
for _, id in { "ShipTimber", "SailCanvas", "WhaleBone", "WhaleSinew", "Bar_Iron", "WhaleOil", "LeviathanHide" } do L.have[id] = 60 end
L.gold(9000)
L.Client.open("ship")
assert(L.Client.act("buyShip", { id = "Jaeger" }), "buy")
L.Client.act("hands", { n = 28 }) L.Client.act("buy", { id = "stores", n = 17 }) L.Client.act("buy", { id = "oil", n = 13 }) L.Client.act("buy", { id = "timber", n = 9 }) L.Client.act("buy", { id = "canvas", n = 4 })
L.gold(1460)
L.press("SHIP") L.shot("refit_0", T)
for i, id in { "DrakeSkull", "RedLantern", "HidePlating" } do
	assert(L.Client.act("buyPart", { id = id }), id) assert(L.Client.act("fit", { id = id }), id)
	L.press("SHIP") L.shot("refit_" .. i, T)
end
local who
for id, o in L.Data.Officers do if o.name == "Ashka Drune" then who = id end end
L.gold(865) assert(L.Client.act("hire", { id = who }), "hire")
C.sound = 12 C.seen["region:orchard"], C.seen["region:cradle"], C.seen["region:bay"] = true, true, true
for _, id in { "hearthholm", "dalbry", "sirens_end" } do C.seen[id] = true end

L.press("CREW") L.press("Ashka Drune") L.shot("refit_4", T)
L.press("LISTEN") L.shot("refit_5", T)
