--!strict
-- Purpose: starts the ships and their companies on the server.
-- Dependencies: ServerScriptService (ShipService, MusterService, CompanyService).
-- Public: none.
local ServerScriptService = game:GetService("ServerScriptService")
require(ServerScriptService:WaitForChild("ShipService")).start()
require(ServerScriptService:WaitForChild("MusterService")).start()
require(ServerScriptService:WaitForChild("CompanyService")).start()
