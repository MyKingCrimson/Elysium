--!strict
-- Purpose: starts the leviathans on the server.
-- Dependencies: ServerScriptService.LeviathanService (which waits for the sea, the ships and the favour).
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("LeviathanService")).start()
