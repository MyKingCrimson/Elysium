--!strict
-- Purpose: starts the ships and their crews' book on the client.
-- Dependencies: ReplicatedStorage.Ships (ShipClient, CompanyClient).
-- Public: none.
local Ships = game:GetService("ReplicatedStorage"):WaitForChild("Ships")
local ShipClient = require(Ships:WaitForChild("ShipClient")) :: any
local CompanyClient = require(Ships:WaitForChild("CompanyClient")) :: any
ShipClient.company = CompanyClient
ShipClient.start()
CompanyClient.start()
