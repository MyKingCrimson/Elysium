--!strict
-- Purpose: starts the Passage service.
-- Dependencies: ServerScriptService.PassageService.
-- Public: none. Put this Script in ServerScriptService, named "PassageServer".

require(script.Parent:WaitForChild("PassageService")).start()
