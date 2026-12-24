--!strict
-- Purpose: starts swimming and diving on the server.
-- Dependencies: ServerScriptService.DiveService (GameServer hands it the character functions).
-- Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("DiveService")).start()
