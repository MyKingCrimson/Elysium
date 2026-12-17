--!strict
-- Purpose: starts the lore services in a fixed order once GameServer has handed QuestService its profile functions.
-- Dependencies: QuestService, ReputationService, DialogueService, NpcService, FeudService (ServerScriptService ModuleScripts).
-- Public API: start(api): api = { current, notify, give, take } from GameServer (patch marker [ElysiumLore]).

local ServerScriptService = game:GetService("ServerScriptService")

local M = {}
local started = false

function M.start(api: any)
	if started then
		return
	end
	started = true
	local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any
	Quests.init(api)
	require(ServerScriptService:WaitForChild("ReputationService"))
	local Dialogue = require(ServerScriptService:WaitForChild("DialogueService")) :: any
	local Npcs = require(ServerScriptService:WaitForChild("NpcService")) :: any
	local Feuds = require(ServerScriptService:WaitForChild("FeudService")) :: any
	Quests.start()
	Dialogue.start()
	Npcs.start()
	Feuds.start()
end

return M
