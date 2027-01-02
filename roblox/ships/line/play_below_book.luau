-- The ship's book at a landing below, clicked as a player does: no ship yet, look at the skiff, buy her, put to sea; then a ship left on the sea above: "Call her here"; then a sunk one: raise.
local P = require("./player")
local E, w, ask = P.E, P.E.world, P.ask
local RS, V3 = w:GetService("ReplicatedStorage"), E.lib.Vector3
P.start()
local Ship, Berths, Book = P.need(w:GetService("ServerScriptService").ShipService), P.need(RS.Ships.HarbourBerths), nil
E.run(function() Book = E.require(RS.Ships.CompanyClient) end, P.client)
local Ask, Admin, me = RS.CompanyRemotes.Ask, RS.AdminRemote, E.player
local function at(p, below) P.root().Parent:SetAttribute("Below", below) P.root().Anchored = true P.go(V3.new(p.desk[1], p.desk[2] + 3, p.desk[3])) E.play(0.5) end
local function mine() local out E.run(function() for _, s in Ship.world().ships do if s.owner == me then out = s end end end, P.server) return out end
local function open(tab) E.run(function() Book.close() Book.open(tab) end, P.client) E.play(1) end
local function words() local out = {} for _, d in me.PlayerGui:GetDescendants() do if (d:IsA("TextLabel") or d:IsA("TextButton")) and d:FindFirstAncestor("Page") and d.Text ~= "" then table.insert(out, d.Text) end end return table.concat(out, " | ") end
local bad = 0
local function check(what, ok) print((if ok then "ok    " else "FAULT ") .. what) if not ok then bad += 1 end end
local low for _, p in Berths.Places do if p.id == "below_FallsIsle" then low = p end end
at(low, "FallsIsle") ask(Admin, "Company", "reset", {}) ask(Admin, "Currency", "Gold", 50000) E.play(0.5)
open("ship") print(words()) check("no ship: a way to the skiff", P.click("Look at the skiff")) E.play(0.5) print(words())
check("bought", P.click("Buy her")) E.play(1) open("ship") check("put to sea", P.click("Put to sea")) E.play(1.5) check("she is there", mine() ~= nil)
at(low, "FallsIsle") E.play(1) open("ship") check("tied up", P.click("Tie her up")) E.play(1) check("she is in", mine() == nil)
at(Berths.Places[1], nil) ask(Ask, "launch") E.play(1) at(low, "FallsIsle") E.play(2) open("ship") E.play(2) print(words())
local was = mine() check("called from the sea above", was ~= nil and P.click("Call her here")) E.play(1.5) local now = mine() check("she is here", now ~= nil and now.state.y < -2000)
E.run(function() for _ = 1, 12 do Ship.damage(now.id, { amount = 4000, kind = "tail" }) end end, P.server) E.play(1) at(low, "FallsIsle") E.play(45)
open("yard") print(words()) open("ship") print(words()) check("raised", P.click("Raise her.*")) E.play(1) open("yard") print(words()) check("patched", P.click("Make her whole.*")) E.play(1)
open("ship") check("put to sea again", P.click("Put to sea")) E.play(1.5) check("she is there again", mine() ~= nil)
print("BOOK BELOW:", bad, "faults") E.report()
