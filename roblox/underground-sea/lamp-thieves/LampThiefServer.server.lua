--!strict
-- Purpose: starts the lamp thieves. Dependencies: LampThiefService, ShipService (started by its own script). Public: none.
require(game:GetService("ServerScriptService"):WaitForChild("LampThiefService")).start()
