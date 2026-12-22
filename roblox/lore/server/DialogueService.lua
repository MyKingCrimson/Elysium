--!strict
-- Purpose: conversations on the server: which node a player sees, which replies they may pick, what each pick does.
--   The client only shows what it is sent and answers with the number of a shown reply.
-- Dependencies: QuestService (state, effects), LoreCore (views and choices), LoreConfig.Talk, ReputationService (oaths).
-- Public API: start(), talk(player, spawnId, model), useObject(player, objectId, part), play(player, quest, node),
--   busy(player). Remote ReplicatedStorage.LoreRemote, client -> server: "Pick" n | "Close" | "Swear" factionId |
--   "Hello"; server -> client: "Show" view | "End" | "Doc" doc | "State" payload | "Notice" data.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Lore = game:GetService("ServerStorage"):WaitForChild("Lore")
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Life = require(ServerScriptService:WaitForChild("LifeService")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any
local Reputation = require(ServerScriptService:WaitForChild("ReputationService")) :: any

local D = {}
local CFG = Config.Talk

type Session = {
	quest: string,
	node: string,
	view: any,
	spawnId: string?,
	anchor: BasePart?, -- the NPC's root or the object part: the player must stay near it
}

local sessions: { [Player]: Session } = {}
local queued: { [Player]: { { quest: string, node: string } } } = {}
local lastRequest: { [Player]: number } = {}
local remote: RemoteEvent

local function root(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function tooFar(player: Player, anchor: BasePart?): boolean
	if not anchor or not anchor.Parent then
		return false
	end
	local r = root(player)
	return r == nil or (r.Position - anchor.Position).Magnitude > CFG.Range
end

local function send(player: Player, s: Session)
	local v = s.view
	remote:FireClient(player, "Show", {
		who = v.who, role = v.role, self = v.self, text = v.text, replies = v.replies,
		continue = v.continue, last = v.last, spawnId = s.spawnId,
	})
end

-- A creature moves differently while somebody talks to it (NpcService sets KeeperState on its rig).
local function showSpeaking(anchor: BasePart?)
	local rig = anchor and anchor.Parent
	if not rig then
		return
	end
	local speaking = false
	for _, s in pairs(sessions) do
		speaking = speaking or s.anchor == anchor
	end
	if rig:IsA("Model") then
		Life.hold(rig, speaking) -- somebody on their way stops for a talk
	end
	if rig:GetAttribute("KeeperState") then
		rig:SetAttribute("KeeperState", speaking and "speaking" or "still")
	end
end

local function finish(player: Player)
	local s = sessions[player]
	if s then
		sessions[player] = nil
		showSpeaking(s.anchor)
		remote:FireClient(player, "End")
	end
	local q = queued[player]
	if q and #q > 0 then
		local nextPlay = table.remove(q, 1)
		task.defer(D.play, player, nextPlay.quest, nextPlay.node)
	end
end

-- Shows a node in the player's session (applying its own effects), or ends the talk if it does not exist.
local function show(player: Player, s: Session, quest: string, nodeId: string?)
	if not nodeId then
		finish(player)
		return
	end
	local view
	Quests.mutate(player, function(st, out, race)
		view = Core.enter(Quests.registry(), st, race, quest, nodeId, out)
	end)
	if not view or sessions[player] ~= s then
		if sessions[player] == s then
			finish(player)
		end
		return
	end
	-- rules run after the node's effects may have changed what the replies show
	local st = Quests.state(player)
	view = Core.view(Quests.registry(), st, Quests.race(player), quest, nodeId) or view
	s.quest, s.node, s.view = quest, nodeId, view
	send(player, s)
end

local function open(player: Player, quest: string, nodeId: string, spawnId: string?, anchor: BasePart?)
	local s: Session = { quest = quest, node = nodeId, view = nil, spawnId = spawnId, anchor = anchor }
	sessions[player] = s
	showSpeaking(anchor)
	show(player, s, quest, nodeId)
end

function D.busy(player: Player): boolean
	return sessions[player] ~= nil
end

-- A scene or a follow-up (after a fight, a rule): plays now, or after the current talk.
function D.play(player: Player, quest: string, nodeId: string)
	if not player.Parent or not Quests.state(player) then
		return
	end
	if sessions[player] then
		queued[player] = queued[player] or {}
		table.insert(queued[player], { quest = quest, node = nodeId })
		return
	end
	open(player, quest, nodeId, nil, nil)
end

local function faceTo(model: Model?, player: Player)
	if not (CFG.TurnToFace and model and model.PrimaryPart) then
		return
	end
	local r = root(player)
	if not r then
		return
	end
	local from = model.PrimaryPart.Position
	local to = Vector3.new(r.Position.X, from.Y, r.Position.Z)
	if (to - from).Magnitude > 0.5 then
		model:PivotTo(CFrame.lookAt(from, to) * (model.PrimaryPart.CFrame:ToObjectSpace(model:GetPivot())))
	end
end

-- The player triggered an NPC's prompt (server-side Triggered: the engine checked the distance).
function D.talk(player: Player, spawnId: string, model: Model?)
	if sessions[player] then
		return
	end
	local st = Quests.state(player)
	if not st then
		return
	end
	local reg = Quests.registry()
	local race = Quests.race(player)
	for _, id in ipairs(Core.hidden(reg, st, race)) do
		if id == spawnId then
			return
		end
	end
	Quests.setFlag(player, Config.Quest.TalkedFlagPrefix .. spawnId)
	local quest, nodeId = Core.greetingFor(reg, Quests.state(player), race, spawnId)
	if not (quest and nodeId) then
		local spawn = reg.spawns[spawnId]
		remote:FireClient(player, "Notice", { kind = "text", text = string.format(CFG.NothingToSay, spawn and spawn.name or "They") })
		return
	end
	local spawn = reg.spawns[spawnId]
	if spawn.creatureGreeting and model and model:GetAttribute("KeeperState") then
		quest, nodeId = spawn.quest, spawn.creatureGreeting
	end
	faceTo(model, player)
	open(player, quest, nodeId, spawnId, model and model.PrimaryPart or nil)
end

function D.useObject(player: Player, objectId: string, part: BasePart?)
	if sessions[player] then
		return
	end
	local st = Quests.state(player)
	local reg = Quests.registry()
	local o = reg.objects[objectId]
	if not (st and o) then
		return
	end
	for _, id in ipairs(Core.hidden(reg, st, Quests.race(player))) do
		if id == objectId then
			return
		end
	end
	Quests.mutate(player, function(s, out, race)
		if o.once then
			Core.setFlag(reg, s, "used_" .. objectId)
		end
		if o.doc then
			table.insert(out, { kind = "doc", quest = o.quest, doc = o.doc })
		end
		if o.effects then
			Core.applyEffects(reg, s, o.effects, o.quest, race, out)
		end
		if o.toast then
			table.insert(out, { kind = "toast", text = o.toast })
		end
	end)
	if o.node then
		open(player, o.quest, o.node, nil, part)
	end
end

local function pick(player: Player, n: any)
	local s = sessions[player]
	if not s or type(n) ~= "number" or n ~= math.floor(n) then
		return
	end
	if n < 0 or n > #s.view.replies or (n == 0 and not s.view.continue) or (n > 0 and s.view.continue) then
		return
	end
	if tooFar(player, s.anchor) then
		finish(player)
		return
	end
	local nextNode
	Quests.mutate(player, function(st, out, race)
		nextNode = Core.choose(Quests.registry(), st, race, s.quest, s.node, s.view, n, out)
	end)
	if sessions[player] == s then
		show(player, s, s.quest, nextNode)
	end
end

local function onRemote(player: Player, action: any, a: any)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < CFG.RequestGap then
		return
	end
	lastRequest[player] = now
	if action == "Pick" then
		pick(player, a)
	elseif action == "Close" then
		local s = sessions[player]
		if s then
			-- closing never skips a node's outcome: effects were applied when it was shown
			finish(player)
		end
	elseif action == "Swear" and type(a) == "string" then
		local ok, msg = Reputation.swear(player, a)
		remote:FireClient(player, "Notice", { kind = "text", text = msg, ok = ok })
	elseif action == "Hello" then
		Quests.push(player)
	end
end

function D.start()
	remote = Quests.remote()
	remote.OnServerEvent:Connect(onRemote)
	Quests.onPlay(D.play)
	Players.PlayerRemoving:Connect(function(p)
		local s = sessions[p]
		sessions[p] = nil
		queued[p] = nil
		if s then
			showSpeaking(s.anchor)
		end
		lastRequest[p] = nil
	end)
	-- a death or a respawn ends the talk
	local function hook(p: Player)
		p.CharacterAdded:Connect(function()
			local s = sessions[p]
			if s then
				sessions[p] = nil
				showSpeaking(s.anchor)
				remote:FireClient(p, "End")
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
end

return D
