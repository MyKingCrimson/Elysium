-- Elysium: Ringbearers — starts the spell service (server)
-- Put this Script in ServerScriptService, named "MagicServer".
-- The service itself is ServerScriptService.MagicService (ModuleScript).
local ServerScriptService = game:GetService("ServerScriptService")
require(ServerScriptService:WaitForChild("MagicService")).start()
