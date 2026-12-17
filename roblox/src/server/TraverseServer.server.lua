--!strict
-- Purpose: starts the pole swing and grapple checks on the server.
-- Dependencies: ServerScriptService.TraverseService.
-- Public: none. Put this Script in ServerScriptService, named "TraverseServer".

require(script.Parent:WaitForChild("TraverseService")).start()
