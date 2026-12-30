--!strict
-- Purpose: starts the burning oil on the server.  Dependencies: OilService.  Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("OilService") :: any).start()
