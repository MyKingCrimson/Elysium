--!strict
-- Purpose: starts the ships and their crews' book on the client.
-- Dependencies: ReplicatedStorage.Ships (ShipClient, CompanyClient, MusterClient).
-- Public: none.
local Ships = game:GetService("ReplicatedStorage"):WaitForChild("Ships")
-- Every module must have arrived before the first require: a require that fails once stays failed for the whole visit.
for _, name in { "ShipConfig", "ShipSim", "ShipGunnery", "ShipDamage", "ShipWorld", "ShipCaptain", "ShipDeck", "ShipPredict", "ShipCamera", "ShipFire", "ShipLine", "SailorData", "SailorPose", "ShipBody", "CrewWatch", "ShipRopes", "ShipCrew", "ShipHands", "ShipView", "ShipGuard", "ShipLoad", "ShipControls", "ShipFleet", "ShipFooting", "ShipHelm", "ShipHud", "ShipEvents", "ShipClient", "Muster", "CompanyData", "Company", "ShipItems", "ShipStation", "MusterClient", "CompanyClient" } do
	Ships:WaitForChild(name)
end
local ShipClient = require(Ships:WaitForChild("ShipClient")) :: any
local CompanyClient = require(Ships:WaitForChild("CompanyClient")) :: any
local MusterClient = require(Ships:WaitForChild("MusterClient")) :: any
ShipClient.company = CompanyClient
ShipClient.signing = MusterClient.signing
function ShipClient.changed()
	MusterClient.changed()
	CompanyClient.refresh() -- the page of posts, if it is open
end
ShipClient.start()
CompanyClient.start()
MusterClient.start()
