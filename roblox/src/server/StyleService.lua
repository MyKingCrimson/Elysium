-- Elysium: Ringbearers — fighting styles (server)
-- Put this ModuleScript in ServerScriptService, named "StyleService".
-- GameServer calls StyleService.init({ current = ..., notify = ... }) so the
-- chosen styles are saved with the character (c.styles = { [weapon] = styleId }).
-- CombatServer requires it too; it sets the character attribute FightStyle
-- to the held weapon's style whenever the weapon or the choice changes.
--
-- Learning a style: ServerStorage.SetProficiency:Invoke(player, "Style:Destreza", true)
-- (the same hook as the fist style). In Studio every style is unlocked.
--
-- Client remote: ReplicatedStorage.StyleRemote (RemoteFunction)
--   "Get"                     -> { weapons = {...}, chosen = {...}, known = {...} }
--   "Choose", weapon, styleId -> ok, message

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
local CFG = {
	ChooseCooldown = 0.5, -- seconds between changes
	OnlyWhenIdle = true, -- no switching style mid-swing
}

local S = {}
local hooks = { current = function() return nil end, notify = function() end }
local sessionChoices = {} -- [player] = { [weapon] = id } when there is no saved character
local lastChoose = {}
local isStudio = RunService:IsStudio()

local remote = ReplicatedStorage:FindFirstChild("StyleRemote")
if not remote then
	remote = Instance.new("RemoteFunction")
	remote.Name = "StyleRemote"
	remote.Parent = ReplicatedStorage
end

local function choicesOf(player)
	local c = hooks.current(player)
	if c then
		c.styles = type(c.styles) == "table" and c.styles or {}
		return c.styles, c.proficiencies or {}
	end
	sessionChoices[player] = sessionChoices[player] or {}
	-- without GameServer (combat-only places) everyone may use bare hands
	return sessionChoices[player], { Fist = true }
end

-- Sets FightStyle on the character for the weapon it holds.
function S.apply(player)
	local char = player and player.Character
	if not char then return end
	local weapon = char:GetAttribute("Weapon")
	local chosen, profs = choicesOf(player)
	local id = weapon and chosen[weapon]
	if id and not STYLES.knows(profs, id, isStudio) then id = nil end
	local s = id and STYLES.ById[id]
	local value = (s and not s.base and s.weapon == weapon) and id or nil
	if char:GetAttribute(STYLES.CFG.Attribute) ~= value then
		char:SetAttribute(STYLES.CFG.Attribute, value)
	end
end

function S.init(h)
	for k, v in pairs(h or {}) do hooks[k] = v end
	for _, p in ipairs(Players:GetPlayers()) do S.apply(p) end
end

local function watch(player, char)
	char:GetAttributeChangedSignal("Weapon"):Connect(function() S.apply(player) end)
	S.apply(player)
end
local function onPlayer(player)
	player.CharacterAdded:Connect(function(char) watch(player, char) end)
	if player.Character then watch(player, player.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end
Players.PlayerRemoving:Connect(function(p)
	sessionChoices[p] = nil
	lastChoose[p] = nil
end)

remote.OnServerInvoke = function(player, action, weapon, styleId)
	local chosen, profs = choicesOf(player)
	if action == "Get" then
		local known = {}
		for id in pairs(STYLES.ById) do
			if STYLES.knows(profs, id, isStudio) then known[id] = true end
		end
		local out = {}
		for w, id in pairs(chosen) do out[w] = id end
		return { chosen = out, known = known }
	elseif action == "Choose" then
		if type(weapon) ~= "string" or type(styleId) ~= "string" then return false, "No such style." end
		local s = STYLES.ById[styleId]
		if not s or s.weapon ~= weapon then return false, "No such style." end
		if not STYLES.knows(profs, styleId, isStudio) then
			return false, s.weapon == "Fists" and "You need the fist style first." or "You have not learned that style."
		end
		local t = os.clock()
		if t - (lastChoose[player] or 0) < CFG.ChooseCooldown then return false, "Wait a moment." end
		local char = player.Character
		if CFG.OnlyWhenIdle and char and (char:GetAttribute("CombatState") or "idle") ~= "idle" then
			return false, "Not in the middle of a fight."
		end
		lastChoose[player] = t
		chosen[weapon] = (not s.base) and styleId or nil
		S.apply(player)
		return true, ("%s: %s"):format(weapon, s.name)
	end
	return false, "Unknown request."
end

return S
