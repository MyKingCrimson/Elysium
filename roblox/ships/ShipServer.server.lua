--!strict
-- Purpose: starts the ships and their companies on the server.
-- Dependencies: ServerScriptService (ShipService, CompanyService).
-- Public: none.
local ServerScriptService = game:GetService("ServerScriptService")
require(ServerScriptService:WaitForChild("ShipService")).start()
require(ServerScriptService:WaitForChild("CompanyService")).start()
