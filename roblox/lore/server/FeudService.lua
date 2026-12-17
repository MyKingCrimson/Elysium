--!strict
-- Purpose: feuds (faction PvP missions between sworn rivals) on the server: takes and drops feuds for the journal,
--   and counts a mark when a feud's holder downs a player sworn to one of its rival factions, off the Gilded Path.
-- Dependencies: QuestService (state, mutate, push, remote), LoreFeuds (rules), LoreConfig.Feud; CombatServer fires
--   ServerStorage.CombatDefeat (victimChar, attackerChar) when a fighter is downed (installer patch [ElysiumLore]).
-- Public API: start(), take(player, feudId) -> (ok, msg), drop(player) -> (ok, msg), credit(holder, victim) -> (ok, msg),
--   admin(player, args) (F2 Lore tab). LoreRemote client -> server: "Feud" feudId | "DropFeud".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local Lore = ReplicatedStorage:WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Feuds = require(Lore:WaitForChild("LoreFeuds")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any

local F = {}
local CFG = Config.Feud
local TCFG = Config.Talk

local seenVictim: { [Player]: { [number]: number } } = {} -- holder -> victim UserId -> os.clock() of the last mark
local markTimes: { [Player]: { number } } = {} -- holder -> os.clock() of marks in the last hour (capped by MarksPerHour)
local lastRequest: { [Player]: number } = {}

-- Same test as CombatServer's inNoPvP: inside any part tagged NoPvP (the Gilded Path).
local function inNoPvP(pos: Vector3): boolean
	for _, part in ipairs(CollectionService:GetTagged("NoPvP")) do
		if part:IsA("BasePart") then
			local p = part.CFrame:PointToObjectSpace(pos)
			local h = part.Size / 2
			if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function swornSet(player: Player): { [string]: boolean }
	local out = {}
	local st = Quests.state(player)
	for _, s in pairs(st and st.sw or {}) do
		out[s.f] = true
	end
	return out
end

local function tell(player: Player, text: string, ok: boolean?)
	Quests.remote():FireClient(player, "Notice", { kind = "text", text = text, ok = ok })
end

function F.take(player: Player, feudId: string): (boolean, string)
	local ok, msg = false, "Play a character first."
	Quests.mutate(player, function(st)
		ok, msg = Feuds.take(Quests.registry(), st, feudId, os.time())
	end)
	Quests.push(player)
	return ok, msg
end

function F.drop(player: Player): (boolean, string)
	local ok, msg = false, "Play a character first."
	Quests.mutate(player, function(st)
		ok, msg = Feuds.drop(Quests.registry(), st, os.time())
	end)
	Quests.push(player)
	return ok, msg
end

-- Counts a mark for holder after every server check. Returns (counted, why).
function F.credit(holder: Player, victim: Player): (boolean, string)
	if holder == victim then
		return false, "self"
	end
	local reg = Quests.registry()
	local st = Quests.state(holder)
	if not (st and Quests.state(victim)) then
		return false, "no character"
	end
	if not Feuds.counts(reg, st, swornSet(victim)) then
		return false, "not a sworn rival of the feud"
	end
	local a, b = rootOf(holder), rootOf(victim)
	if not (a and b) or inNoPvP(a.Position) or inNoPvP(b.Position) then
		return false, "on the Gilded Path"
	end
	local now = os.clock()
	local seen = seenVictim[holder] or {}
	seenVictim[holder] = seen
	if now - (seen[victim.UserId] or -1e9) < CFG.SameVictimMinutes * 60 then
		return false, "same victim too soon"
	end
	local times = markTimes[holder] or {}
	markTimes[holder] = times
	while times[1] and now - times[1] > 3600 do
		table.remove(times, 1)
	end
	if #times >= CFG.MarksPerHour then
		return false, "hourly cap"
	end
	seen[victim.UserId] = now
	table.insert(times, now)
	local feud
	Quests.mutate(holder, function(s, out, race)
		local _, f = Feuds.mark(reg, s, os.time(), race, out)
		feud = f
	end)
	if feud then
		tell(victim, string.format("%s marked you for %s.", holder.DisplayName, reg.factions[feud.faction].name))
	end
	return true, "counted"
end

-- F2 Lore tab: take, drop, or add a mark without a victim (testing the reward path).
function F.admin(player: Player, args: any): any
	local how = tostring(args.how)
	if how == "take" then
		local ok, msg = F.take(player, tostring(args.id))
		return { ok = ok, msg = msg }
	elseif how == "drop" then
		local ok, msg = F.drop(player)
		return { ok = ok, msg = msg }
	elseif how == "mark" then
		local st = Quests.state(player)
		if not (st and st.pm.id) then
			return { ok = false, msg = "Take a feud first (Swear to its faction, then Take)." }
		end
		local reg = Quests.registry()
		Quests.mutate(player, function(s, out, race)
			Feuds.mark(reg, s, os.time(), race, out)
		end)
		return { ok = true, msg = "Mark added." }
	elseif how == "cooldown" then
		Quests.mutate(player, function(s)
			s.pm.c = 0
		end)
		Quests.push(player)
		return { ok = true, msg = "Feud cooldown cleared." }
	end
	return { ok = false, msg = "Unknown feud tool." }
end

local function onDefeat(victimChar: any, attackerChar: any)
	if typeof(victimChar) ~= "Instance" or typeof(attackerChar) ~= "Instance" then
		return
	end
	local victim = Players:GetPlayerFromCharacter(victimChar)
	local holder = Players:GetPlayerFromCharacter(attackerChar)
	-- creatures, dummies and NPC fighters never count: both sides must be players
	if victim and holder then
		F.credit(holder, victim)
	end
end

local function onRemote(player: Player, action: any, a: any)
	if action ~= "Feud" and action ~= "DropFeud" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < TCFG.RequestGap then
		return
	end
	lastRequest[player] = now
	local ok, msg
	if action == "Feud" and type(a) == "string" and #a <= 64 then
		ok, msg = F.take(player, a)
	elseif action == "DropFeud" then
		ok, msg = F.drop(player)
	else
		return
	end
	tell(player, msg, ok)
end

function F.start()
	local ev = ServerStorage:FindFirstChild("CombatDefeat") :: BindableEvent?
	if not ev then
		local made = Instance.new("BindableEvent")
		made.Name = "CombatDefeat"
		made.Parent = ServerStorage
		ev = made
	end
	(ev :: BindableEvent).Event:Connect(onDefeat)
	Quests.remote().OnServerEvent:Connect(onRemote)
	Players.PlayerRemoving:Connect(function(p)
		seenVictim[p] = nil
		markTimes[p] = nil
		lastRequest[p] = nil
	end)
end

return F
