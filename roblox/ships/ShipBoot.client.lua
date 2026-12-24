--!strict
-- Purpose: starts the ships and their crews' book on the client.
-- Dependencies: ReplicatedStorage.Ships (ShipClient, CompanyClient, MusterClient).
-- Public: none.
local Ships = game:GetService("ReplicatedStorage"):WaitForChild("Ships")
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
