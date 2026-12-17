--!strict
-- Purpose: server authority for spells: validates cast requests, runs cast time, cooldown and interruption, applies the result.
-- Dependencies: ReplicatedStorage.SpellData; ServerScriptService.LimbService (optional, for limb healing);
--   ServerScriptService.SpellService (optional, the skills system: mana cost, heal x SkillSpellEffect, Magic XP,
--   the ally you face as target). Mend is this one spell whichever key or system starts it.
-- Public: start(), cast(character, spellId, target?) -> (ok, reason), cancel(character), isCasting(character).
--   Remotes (ReplicatedStorage.MagicRemotes): Cast (client -> server: spellId, target?), Fx (server -> nearby clients).
--   Attributes: character "Casting" = spell id while casting, "CastMoveMul"; player "CD_<spell>" = server time it is ready.
--   Hook: ServerStorage.CastSpell:Invoke(character, spellId, target?) for admin tools and NPCs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local SpellData = require(ReplicatedStorage:WaitForChild("SpellData"))

type Spell = SpellData.Spell
type CastState = {
	spell: Spell,
	target: Model,
	token: number,
	health: number,
	conns: { RBXScriptConnection },
}

local Magic = {}

local casting: { [Model]: CastState } = {}
local readyAt: { [Model]: { [string]: number } } = {} -- per character: spell id -> os.clock() it is ready
local lastRequest: { [Player]: number } = {}
local castRemote: RemoteEvent
local fxRemote: UnreliableRemoteEvent
local started = false
local tokens = 0
local limbService: any = nil

local function limbs(): any
	if limbService == nil then
		local module = ServerScriptService:FindFirstChild("LimbService")
		local ok, result = pcall(function()
			return module and (require :: any)(module)
		end)
		limbService = ok and result or false
	end
	return limbService
end

local skillSpells: any = nil
-- The skills system's side of a spell (mana, Magic XP), or false where it is not installed.
local function skills(): any
	if skillSpells == nil then
		local module = ServerScriptService:FindFirstChild("SpellService")
		local ok, result = pcall(function()
			return module and (require :: any)(module)
		end)
		skillSpells = ok and type(result) == "table" and result.magicCheck and result or false
	end
	return skillSpells
end

local function humanoidOf(character: Model?): Humanoid?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then return humanoid end
	return nil
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Effects are cosmetic and lossy: unreliable, and only to players near the caster.
local function sendFx(phase: string, caster: Model, spell: Spell, target: Model?, mask: number?)
	local root = rootOf(caster)
	if not root then return end
	local origin = root.Position
	local range = SpellData.Net.FxRange
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local theirRoot = character and rootOf(character)
		if theirRoot and (theirRoot.Position - origin).Magnitude <= range then
			fxRemote:FireClient(player, phase, caster, spell.id, target, mask)
		end
	end
end

local function setCooldown(character: Model, spell: Spell, seconds: number)
	local list = readyAt[character]
	if not list then
		list = {}
		readyAt[character] = list
		character.AncestryChanged:Connect(function()
			if not character.Parent then readyAt[character] = nil end
		end)
	end
	list[spell.id] = os.clock() + seconds
	local player = Players:GetPlayerFromCharacter(character)
	if player then player:SetAttribute("CD_" .. spell.id, workspace:GetServerTimeNow() + seconds) end
end

local function endCast(character: Model): CastState?
	local state = casting[character]
	if not state then return nil end
	casting[character] = nil
	for _, conn in state.conns do
		conn:Disconnect()
	end
	if character.Parent then
		character:SetAttribute("Casting", nil)
		character:SetAttribute("CastMoveMul", nil)
	end
	return state
end

-- Two bits per region of LimbData.Regions (region i in bits 2i-2 and 2i-1): what the heal mended there.
-- 0 nothing to show, 1 a bruise went, 2 a wound closed, 3 a break mended.
local TIER = { healthy = 0, bruised = 1, wounded = 2, broken = 3 }

local function healLimbs(target: Model, amount: number): number
	local service = limbs()
	if not service then return 0 end
	local before = service.get(target)
	if not before then return 0 end
	local limbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))
	local was = {}
	for id, limb in before do
		was[id] = TIER[limbData.condition(limb.hp, limb.broken).id] or 0
	end
	service.treat(target, amount)
	local after = service.get(target)
	local mask = 0
	for index, id in limbData.Regions do
		local limb = after[id]
		local now = if limb then TIER[limbData.condition(limb.hp, limb.broken).id] or 0 else 0
		if (was[id] or 0) > now then
			mask += bit32.lshift(was[id], (index - 1) * 2)
		end
	end
	return mask
end

local function finish(character: Model, token: number)
	local state = casting[character]
	if not state or state.token ~= token then return end
	endCast(character)
	local spell, target = state.spell, state.target
	local casterRoot = rootOf(character)
	local humanoid = humanoidOf(target)
	local targetRoot = target.Parent and rootOf(target)
	-- the target may have died or walked off during the cast: the spell fizzles on a short cooldown
	local inRange = casterRoot and targetRoot and (targetRoot.Position - casterRoot.Position).Magnitude <= spell.Range + 4
	if not (humanoidOf(character) and humanoid and inRange) then
		setCooldown(character, spell, spell.InterruptCooldown)
		sendFx("Cancel", character, spell)
		return
	end
	local player = Players:GetPlayerFromCharacter(character)
	local skill = skills()
	if player and skill then
		-- mana is paid as the spell lands, and the heal goes through the skills system for its XP and bonus
		skill.magicLanded(player, spell.id, target, spell.Heal)
	else
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + spell.Heal)
	end
	local mask = healLimbs(target, spell.LimbHeal)
	setCooldown(character, spell, spell.Cooldown)
	sendFx("Release", character, spell, target, mask)
end

function Magic.isCasting(character: Model): boolean
	return casting[character] ~= nil
end

-- Breaks a cast in progress (a hit, a stun, death). Safe to call when not casting.
function Magic.cancel(character: Model)
	local state = endCast(character)
	if not state then return end
	setCooldown(character, state.spell, state.spell.InterruptCooldown)
	sendFx("Cancel", character, state.spell)
end

-- Starts a cast for any character (player or NPC). All rules are checked here.
function Magic.cast(character: Model, spellId: string, target: Model?): (boolean, string?)
	local spell = SpellData.Spells[spellId]
	if not spell then return false, "Unknown spell." end
	local humanoid = humanoidOf(character)
	local root = rootOf(character)
	if not humanoid or not root then return false, "No living character." end
	if casting[character] then return false, "Already casting." end
	local state = character:GetAttribute("CombatState")
	if state ~= nil and state ~= "idle" then return false, "Busy." end
	local list = readyAt[character]
	if list and (list[spellId] or 0) > os.clock() then return false, "Not ready." end
	local player = Players:GetPlayerFromCharacter(character)
	local skill = skills()
	if player and skill then
		local ok, why = skill.magicCheck(player, spellId)
		if not ok then return false, why end
	end

	local aim = target or character
	if aim ~= character then
		local theirRoot = humanoidOf(aim) and rootOf(aim)
		if not theirRoot then return false, "No living target." end
		if (theirRoot.Position - root.Position).Magnitude > spell.Range then return false, "Too far." end
	end

	tokens += 1
	local token = tokens
	local cast: CastState = { spell = spell, target = aim, token = token, health = humanoid.Health, conns = {} }
	casting[character] = cast
	character:SetAttribute("Casting", spell.id)
	character:SetAttribute("CastMoveMul", spell.CastMoveMul)
	-- being hurt breaks the cast; so does starting any combat action
	table.insert(cast.conns, humanoid.HealthChanged:Connect(function(health)
		if health < cast.health - 0.5 then
			Magic.cancel(character)
		else
			cast.health = health
		end
	end))
	table.insert(cast.conns, character:GetAttributeChangedSignal("CombatState"):Connect(function()
		local now = character:GetAttribute("CombatState")
		if now ~= nil and now ~= "idle" then Magic.cancel(character) end
	end))
	table.insert(cast.conns, character.AncestryChanged:Connect(function()
		if not character.Parent then endCast(character) end
	end))
	sendFx("Start", character, spell, aim)
	task.delay(spell.Cast, finish, character, token)
	return true, nil
end

local function onCastRequest(player: Player, spellId: unknown, target: unknown)
	local now = os.clock()
	if now - (lastRequest[player] or 0) < SpellData.Net.MinGap then return end
	lastRequest[player] = now
	if type(spellId) ~= "string" or not SpellData.KnownByAll[spellId] then return end
	local character = player.Character
	if not character then return end
	local aim: Model? = nil
	if typeof(target) == "Instance" and target:IsA("Model") and target ~= character then
		if not target:IsDescendantOf(workspace) then return end
		aim = target
	end
	local skill = skills()
	if not aim and skill then aim = skill.allyAhead(player, spellId) end
	Magic.cast(character, spellId, aim)
end

function Magic.start()
	if started then return end
	started = true
	local folder: Instance = ReplicatedStorage:FindFirstChild(SpellData.Net.Folder) or Instance.new("Folder")
	folder.Name = SpellData.Net.Folder
	folder.Parent = ReplicatedStorage
	castRemote = (folder:FindFirstChild("Cast") or Instance.new("RemoteEvent")) :: RemoteEvent
	castRemote.Name = "Cast"
	castRemote.Parent = folder
	fxRemote = (folder:FindFirstChild("Fx") or Instance.new("UnreliableRemoteEvent")) :: UnreliableRemoteEvent
	fxRemote.Name = "Fx"
	fxRemote.Parent = folder
	castRemote.OnServerEvent:Connect(onCastRequest)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)

	local hook = ServerStorage:FindFirstChild("CastSpell") or Instance.new("BindableFunction")
	hook.Name = "CastSpell";
	(hook :: BindableFunction).OnInvoke = function(character: unknown, spellId: unknown, target: unknown): (boolean, string?)
		if typeof(character) ~= "Instance" or not character:IsA("Model") or type(spellId) ~= "string" then
			return false, "Bad arguments."
		end
		local aim = if typeof(target) == "Instance" and target:IsA("Model") then target else nil
		return Magic.cast(character, spellId, aim)
	end
	hook.Parent = ServerStorage
end

return Magic
