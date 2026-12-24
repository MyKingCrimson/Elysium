--!strict
-- Purpose: owns every character's lore state (quest stages, flags, standing, oaths) on the server: changes it
--   through LoreCore, carries out the side effects (items, gold, XP, documents, scenes, notices) and tells the
--   owning client what changed. The state lives in the character table (c.lore) so GameServer saves it.
-- Dependencies: ServerStorage.Lore (LoreCore, LoreRegistry, LoreConfig), GameServer (init api), CraftService
--   (gold), SkillService (XP), ServerStorage.GiveItem / TakeItem.
-- Public API: init(api), start(), state(player), race(player), mutate(player, fn), apply(player, effects, quest),
--   setFlag(player, flag), push(player), payload(player), signals Changed / Play (BindableEvents), onPlay(fn),
--   extraHidden(fn), pack(c), CFG.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Lore = game:GetService("ServerStorage"):WaitForChild("Lore")
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local Registry = require(Lore:WaitForChild("LoreRegistry")) :: any
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Feuds = require(Lore:WaitForChild("LoreFeuds")) :: any

local Q = {}
Q.CFG = Config.Quest

type Api = {
	current: (Player) -> any,
	notify: ((Player, string) -> ())?,
	give: ((Player, string, number) -> number)?,
	take: ((Player, string, number) -> number)?,
}

local api: Api? = nil
local reg: any = nil
local remote: RemoteEvent
local begun: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- character tables whose story has begun
local playHandler: ((Player, string, string) -> ())? = nil
local barksSent: { [Player]: string } = {} -- the bark set each client holds (LoreCore.barks key)
local hiddenExtra: ((Player) -> { string })? = nil

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
local function character(player: Player): any
	return api and api.current(player)
end

-- The character's people as a RaceData id (GameServer keeps it on c.race).
function Q.race(player: Player): string?
	local c = character(player)
	return c and c.race
end

-- The normalized state of the character being played, or nil (menu, no character).
function Q.state(player: Player): any
	local c = character(player)
	if not c then
		return nil
	end
	if type(c.lore) ~= "table" or c.lore.nf == nil then
		c.lore = Core.normalize(reg, c.lore)
	end
	return c.lore
end

-- What GameServer saves for a character table (ids and numbers only).
function Q.pack(c: any): any
	if type(c) ~= "table" or type(c.lore) ~= "table" then
		return nil
	end
	if c.lore.nf == nil then
		return c.lore -- never loaded this session: save it back unchanged
	end
	return Core.pack(c.lore)
end

---------------------------------------------------------------------------------------------------------------------
-- Telling the client
---------------------------------------------------------------------------------------------------------------------
function Q.payload(player: Player): any
	local st = Q.state(player)
	if not st then
		return nil
	end
	local race = Q.race(player)
	local hidden = Core.hidden(reg, st, race)
	if hiddenExtra then
		for _, id in ipairs(hiddenExtra(player)) do
			table.insert(hidden, id)
		end
	end
	local journal = Core.journal(reg, st, race)
	journal.feuds = Feuds.journal(reg, st, os.time())
	return {
		journal = journal,
		hidden = hidden,
		gates = Core.gates(reg, st, race),
	}
end

function Q.push(player: Player)
	local p = Q.payload(player)
	if p then
		remote:FireClient(player, "State", p)
		local places, key = Core.barks(reg, Q.state(player), Q.race(player))
		if barksSent[player] ~= key then
			barksSent[player] = key
			remote:FireClient(player, "Barks", places)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Side effects
---------------------------------------------------------------------------------------------------------------------
local function service(name: string): any
	local m = ServerScriptService:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, s = pcall(require, m)
	return ok and s or nil
end

local function giveItem(player: Player, id: string, count: number)
	local left = count
	if api and api.give then
		left = api.give(player, id, count)
	else
		local hook = ServerStorage:FindFirstChild("GiveItem")
		if hook then
			local ok, res = pcall(function()
				return (hook :: BindableFunction):Invoke(player, id, count)
			end)
			left = ok and tonumber(res) or count
		end
	end
	if left and left > 0 then
		remote:FireClient(player, "Notice", { kind = "packFull", item = id, count = left })
	end
end

local function takeItem(player: Player, id: string, count: number)
	if api and api.take then
		api.take(player, id, count)
		return
	end
	local hook = ServerStorage:FindFirstChild("TakeItem")
	if hook then
		pcall(function()
			(hook :: BindableFunction):Invoke(player, id, count)
		end)
	end
end

-- A faction that trusts a character enough gives its face item. Asked on every gain, so a character who stood this
-- high before the items existed gets it too; the hook says no when it is already owned.
local function giveFaceItem(player: Player, faction: string, tier: number)
	local reward = Config.FaceRewards[faction]
	local hook = ServerStorage:FindFirstChild("GrantFaceItem")
	if not (reward and hook) or tier < reward.tier then return end
	local ok, err = pcall(function()
		return (hook :: BindableFunction):Invoke(player, reward.item)
	end)
	if not ok then warn("QuestService: face item " .. reward.item .. ": " .. tostring(err)) end
end

local function carry(player: Player, out: { any })
	for _, o in ipairs(out) do
		local k = o.kind
		if k == "give" then
			giveItem(player, o.item, o.count)
		elseif k == "take" then
			takeItem(player, o.item, o.count)
		elseif k == "gold" then
			local craft = service("CraftService")
			if craft and o.amount > 0 then
				craft.addGold(player, o.amount)
			elseif craft and o.amount < 0 then
				craft.spendGold(player, -o.amount)
			end
			remote:FireClient(player, "Notice", { kind = "gold", amount = o.amount })
		elseif k == "xp" then
			local skills = service("SkillService")
			if skills then
				skills.addXP(player, o.skill, o.amount, "quest")
			end
		elseif k == "doc" then
			local doc = Registry.document(reg, o.quest, o.doc)
			if doc then
				remote:FireClient(player, "Doc", { head = doc.head, body = doc.body, foot = doc.foot })
			end
		elseif k == "play" then
			if playHandler then
				task.defer(playHandler, player, o.quest, o.node)
			end
		elseif k == "stage" then
			local q = reg.quests[o.quest]
			local stage = q.stages[reg.order[o.quest][o.stage]]
			local heading, objective = Core.stageText(reg, Q.state(player), Q.race(player), stage)
			remote:FireClient(player, "Notice", { kind = o.started and "questStarted" or "stage", title = q.title, heading = heading, objective = objective })
		elseif k == "done" then
			remote:FireClient(player, "Notice", { kind = "questDone", title = reg.quests[o.quest].title })
		elseif k == "rep" then
			local f = reg.factions[o.faction]
			local ladder = reg.tiers[f.tiers] or {}
			remote:FireClient(player, "Notice", { kind = "rep", name = f.name, delta = o.delta, tierName = ladder[o.tier], tierChanged = o.tierChanged, hidden = f.hidden })
			giveFaceItem(player, o.faction, o.tier)
		elseif k == "sworn" then
			remote:FireClient(player, "Notice", { kind = "sworn", name = reg.factions[o.faction].name })
		elseif k == "toast" then
			remote:FireClient(player, "Notice", { kind = "text", text = o.text })
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Changing state
---------------------------------------------------------------------------------------------------------------------
Q.Changed = Instance.new("BindableEvent") -- (player): after any change, once rules have run

-- Runs fn(state, out, race) on the character's state, then the one-time rules, then the side effects.
function Q.mutate(player: Player, fn: (any, { any }, string?) -> ()): boolean
	local st = Q.state(player)
	if not st then
		return false
	end
	local race = Q.race(player)
	local out = {}
	local flagsBefore = st.nf
	fn(st, out, race)
	Core.runRules(reg, st, race, out)
	carry(player, out)
	-- every stage, standing and reward change leaves an entry in out; plain flags change the count
	if #out > 0 or st.nf ~= flagsBefore then
		Q.push(player)
		Q.Changed:Fire(player)
	end
	return true
end

function Q.apply(player: Player, effects: any, quest: string): boolean
	return Q.mutate(player, function(st, out, race)
		Core.applyEffects(reg, st, effects, quest, race, out)
	end)
end

function Q.setFlag(player: Player, flag: string)
	local st = Q.state(player)
	if st and not st.f[flag] then
		Q.mutate(player, function(s)
			Core.setFlag(reg, s, flag)
		end)
	end
end

function Q.onPlay(fn: (Player, string, string) -> ())
	playHandler = fn
end

function Q.extraHidden(fn: (Player) -> { string })
	hiddenExtra = fn
end

function Q.registry(): any
	return reg
end

---------------------------------------------------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------------------------------------------------
-- A character spawned: start a new story, or just tell the client where it stands.
local function onCharacter(player: Player)
	local c = character(player)
	if not c then
		return
	end
	local st = Q.state(player)
	if next(st.q) == nil and not begun[c] then
		begun[c] = true
		Q.mutate(player, function(s, out)
			Core.begin(reg, s, out)
		end)
	else
		Q.push(player)
	end
end

function Q.init(a: Api)
	api = a
	reg = Registry.get(require(ReplicatedStorage:WaitForChild("Lore"):WaitForChild("LoreItems")) :: any)
	remote = ReplicatedStorage:FindFirstChild("LoreRemote") :: RemoteEvent
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "LoreRemote"
		remote.Parent = ReplicatedStorage
	end
end

function Q.start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			-- GameServer sets the playing slot before the body loads; give it a frame
			task.defer(onCharacter, player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(player) barksSent[player] = nil end)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
end

function Q.remote(): RemoteEvent
	return remote
end

return Q
