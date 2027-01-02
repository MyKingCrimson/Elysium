--!strict
-- Purpose: starts the ships and their companies on the server.
-- Dependencies: ServerScriptService (ShipService, MusterService, CompanyService, ShipSailors).
-- Public: none.
local ServerScriptService = game:GetService("ServerScriptService")
require(ServerScriptService:WaitForChild("ShipService")).start()
require(ServerScriptService:WaitForChild("MusterService")).start()
require(ServerScriptService:WaitForChild("CompanyService")).start()
task.spawn(require(ServerScriptService:WaitForChild("ShipSailors")).start) -- the hired hands' bodies: they take their time, nothing waits for them
