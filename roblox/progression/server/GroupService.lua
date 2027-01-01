--!strict
-- Purpose: groups of players: who belongs together, invitations, leaving, and how much friends hurt each other. Knows nothing of fights but what it is told.
-- Dependencies: ProgressionConfig.Groups (numbers), ReputationService (sworn rivals; asked for when needed), CardEffects (is somebody in a fight; a way to tell a player's screen).
-- Public API: of(key) -> Group?, members(key), size(key), mates(a, b), share(a, b) -> 0..1, request(player, { op, id }) -> ok, message, state, state(player), drop(key), step(), admin(player, how).
--   A key is a Player, or the model of a dummy that the admin menu put into a group. The first of a group leads it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local CFG = C.Groups

type Key = any
type Group = { members: { Key }, going: { [Key]: string } } -- going: who leaves as soon as their fight is over, and the words the others read then
type Dict = { [string]: any }

local G = {}
local groups: { [Key]: Group } = {}
local invites: { [Player]: { [Player]: number } } = {} -- to whom, from whom, until when
local asked: { [Player]: { at: number, who: { [Player]: number } } } = {}
local goers = 0

local function cards(): any return require(ServerScriptService:WaitForChild("CardEffects")) end -- asked for late: it needs the combat modules
local function isPlayer(key: Key): boolean return typeof(key) == "Instance" and key:IsA("Player") end
local function nameOf(key: Key): string
	if not isPlayer(key) then return key.Name end
	return key:GetAttribute("CharacterName") or key.DisplayName
end
local function say(key: Key, words: string) if isPlayer(key) then cards().send(key, "GroupSays", { text = words }) end end
local function inFight(key: Key): boolean return cards().fighting(key) end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
function G.of(key: Key): Group? return groups[key] end
function G.members(key: Key): { Key }
	local g = groups[key]
	return g and g.members or {}
end
function G.size(key: Key): number return #G.members(key) end
function G.mates(a: Key, b: Key): boolean return a ~= b and groups[a] ~= nil and groups[a] == groups[b] end
-- what a blow from a to b is worth between friends; strangers: all of it
function G.shareAt(size: number): number
	local s = CFG.Share
	return s.two + (s.full - s.two) * math.clamp((size - 2) / math.max(1, CFG.Most - 2), 0, 1)
end
function G.share(a: Key, b: Key): number
	if not G.mates(a, b) then return 1 end
	return G.shareAt(#groups[a].members)
end

function G.state(player: Player): Dict
	local g, list = groups[player], {}
	for i, key in ipairs(g and g.members or {}) do
		list[i] = { id = isPlayer(key) and key.UserId or nil, char = not isPlayer(key) and key or nil, name = nameOf(key), lead = i == 1, going = (g :: Group).going[key] ~= nil }
	end
	return { members = list, share = g and G.shareAt(#list) or nil, most = CFG.Most }
end

---------------------------------------------------------------------------
-- Changing
---------------------------------------------------------------------------
local function tell(g: Group)
	for _, key in ipairs(g.members) do if isPlayer(key) then cards().send(key, "Group", G.state(key)) end end
end
-- out of the group now. words: what the others read
function G.drop(key: Key, words: string?)
	local g = groups[key]
	if not g then return end
	groups[key] = nil
	if g.going[key] then goers -= 1 end
	g.going[key] = nil
	table.remove(g.members, table.find(g.members, key) :: number)
	if isPlayer(key) then cards().send(key, "Group", { members = {}, most = CFG.Most }) end
	if words then for _, other in ipairs(g.members) do say(other, words) end end
	local players = 0
	for _, other in ipairs(g.members) do if isPlayer(other) then players += 1 end end
	if #g.members < 2 or players == 0 then
		for _, other in ipairs(table.clone(g.members)) do
			if g.going[other] then goers -= 1 end
			groups[other] = nil
			if isPlayer(other) then cards().send(other, "Group", { members = {}, most = CFG.Most }) end
		end
		g.members, g.going = {}, {}
		return
	end
	tell(g)
end
-- at once, or after the fight: nobody turns into a stranger between two blows
local function goes(key: Key, words: string): boolean
	local g = groups[key] :: Group
	if not inFight(key) then
		G.drop(key, words)
		return true
	end
	if not g.going[key] then goers += 1 end
	g.going[key] = words
	tell(g)
	return false
end
function G.step()
	if goers <= 0 then return end
	for key, g in pairs(table.clone(groups)) do
		local words = g.going[key]
		if words and not inFight(key) then G.drop(key, words) end
	end
end

local function rivals(a: Player, b: Player): boolean
	local service = ServerScriptService:FindFirstChild("ReputationService")
	if not service then return false end
	local ok, hostile = pcall(function(): boolean return (require(service) :: any).hostile(a, b) end)
	return ok and hostile == true
end
local function playing(p: Player): boolean return p.Parent ~= nil and p:GetAttribute("CharacterName") ~= nil end
local function join(key: Key, lead: Player)
	local g: Group = groups[lead] or { members = { lead }, going = {} }
	groups[lead], groups[key] = g, g
	table.insert(g.members, key)
	tell(g)
end

---------------------------------------------------------------------------
-- What a player may ask for
---------------------------------------------------------------------------
-- why `to` can't join the group of `from` now, or nil. The same things are asked when the invitation goes out and when it is accepted
local function against(from: Player, to: Player): string?
	local g = groups[from]
	if not playing(to) or not playing(from) then return "They are not here." end
	if g and g.members[1] ~= from then return "Only the one who leads can ask people in." end
	if g and #g.members >= CFG.Most then return ("A group holds %d."):format(CFG.Most) end
	if groups[to] then return nameOf(to) .. " already has a group." end
	if inFight(from) or inFight(to) then return "Not during a fight." end
	if rivals(from, to) then return "You are sworn to rivals." end
	return nil
end
local actions: { [string]: (Player, any) -> (boolean, string?) } = {}
function actions.state() return true end
function actions.ask(player, id)
	local to = type(id) == "number" and Players:GetPlayerByUserId(id) or nil
	if not to or to == player then return false, "They are not here." end
	local why, t = against(player, to), os.clock()
	if why then return false, why end
	local a = asked[player] or { at = -math.huge, who = setmetatable({}, { __mode = "k" }) :: any }
	asked[player] = a
	if t - a.at < CFG.Invite.every or t < (a.who[to] or 0) then return false, "Give them a moment." end
	a.at, a.who[to] = t, t + CFG.Invite.time
	invites[to] = invites[to] or {}
	invites[to][player] = t + CFG.Invite.time
	cards().send(to, "GroupAsk", { id = player.UserId, name = nameOf(player), time = CFG.Invite.time, size = math.max(1, G.size(player)) })
	return true, "You asked " .. nameOf(to) .. "."
end
local function invitation(player: Player, id: any): Player?
	local from = type(id) == "number" and Players:GetPlayerByUserId(id) or nil
	local till = from and invites[player] and invites[player][from]
	if not (from and till) then return nil end
	invites[player][from] = nil
	return till > os.clock() and from or nil
end
function actions.accept(player, id)
	local from = invitation(player, id)
	if not from then return false, "That invitation is over." end
	local why = against(from, player)
	if why then return false, groups[player] and "You already have a group." or why end
	for _, other in ipairs(G.members(from)) do say(other, nameOf(player) .. " joins your group.") end
	if not groups[from] then say(from, nameOf(player) .. " joins your group.") end
	join(player, from)
	return true
end
function actions.decline(player, id)
	local from = invitation(player, id)
	if not from then return true end
	if asked[from] then asked[from].who[player] = os.clock() + CFG.Invite.again end
	say(from, nameOf(player) .. " would rather not.")
	return true
end
function actions.leave(player)
	if not groups[player] then return false end
	return true, goes(player, nameOf(player) .. " left the group.") and "You left the group." or "You leave the group once this fight is over."
end
function actions.stay(player) -- thought better of it, before the fight was over
	local g = groups[player]
	if not (g and g.going[player]) or g.going[player] ~= nameOf(player) .. " left the group." then return false end
	g.going[player] = nil
	goers -= 1
	tell(g)
	return true
end
-- id: a user id, or the place in the list for somebody without one
function actions.remove(player, id)
	local g = groups[player]
	if not g or g.members[1] ~= player then return false end
	local who: Key = type(id) == "number" and id > 0 and Players:GetPlayerByUserId(id) or nil
	if type(id) == "string" then
		local key = g.members[tonumber(id) or 0]
		who = key and not isPlayer(key) and key or nil
	end
	if not who or who == player or groups[who] ~= g then return false end
	local name = nameOf(who)
	local now = goes(who, name .. " is no longer in your group.")
	say(who, now and "You are no longer in the group." or "You are out of the group once this fight is over.")
	return true, not now and name .. " goes once this fight is over." or nil
end

function G.request(player: Player, a: any): (boolean, string?, Dict?)
	local fn = type(a) == "table" and type(a.op) == "string" and actions[a.op]
	if not fn then return false, nil, nil end
	local ok, words = fn(player, a.id)
	return ok, words, G.state(player)
end

---------------------------------------------------------------------------
-- Admin (F2): groups can be tried alone, with dummies as friends
---------------------------------------------------------------------------
function G.admin(player: Player, how: any): (boolean, string)
	if how == "leave" then
		if not groups[player] then return false, "You have no group." end
		G.drop(player)
		return true, "You left the group."
	elseif how ~= "dummy" then
		return false, "That can't be set."
	end
	if groups[player] and groups[player].members[1] ~= player then return false, "Only the one who leads can do that." end
	if G.size(player) >= CFG.Most then return false, ("A group holds %d."):format(CFG.Most) end
	local char = cards().nearestDummy(player, function(key: Key): boolean return groups[key] == nil end)
	if not char then return false, "No dummy or creature near you." end
	join(char, player)
	char.Destroying:Once(function() G.drop(char) end)
	return true, ("%s is in your group of %d."):format(char.Name, G.size(player))
end

---------------------------------------------------------------------------
-- Who comes and goes
---------------------------------------------------------------------------
local function watch(p: Player)
	p:GetAttributeChangedSignal("CharacterName"):Connect(function()
		if groups[p] and p:GetAttribute("CharacterName") == nil then G.drop(p, p.DisplayName .. " left the group.") end -- back to the list of characters
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerRemoving:Connect(function(p: Player)
	G.drop(p, nameOf(p) .. " left the group.")
	invites[p], asked[p] = nil, nil
	for _, from in pairs(invites) do from[p] = nil end
end)

return G
