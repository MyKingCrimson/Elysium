--!strict
-- Purpose: owns each character's favour with the sea goddess on the server: deeds, boons, skills, saving (field `sea` of the character).
-- Dependencies: ReplicatedStorage.Leviathans (SeaFavour, LeviathanConfig); SeaService and ShipService for skills; LeviathanService hands in its share.
-- Public: init({ current, notify }), state(player), deed(player, name), get(player) -> { [stat] = mult }, carry(player, id, on), use(player, id) -> ok, why,
--   bless(player) -> names, blessing[player] = server time until which she holds them,
--   earn(player, kindId, how), realm[player] = the leviathan in whose waters they are (LeviathanService keeps it),
--   pass(player, kindId, seconds?) -> seconds left, offer(player) -> ok, why, describe(player), setTier(player, i), onSkill[key] = fn(player, shipRecord) -> boolean, signal Skill (player, key, shipId), signal Changed (player).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local folder = ReplicatedStorage:WaitForChild("Leviathans")
local Config = require(folder:WaitForChild("LeviathanConfig")) :: any
local Favour = require(folder:WaitForChild("SeaFavour")) :: any

local Service = {}
local skill, changed = Instance.new("BindableEvent"), Instance.new("BindableEvent")
Service.Skill = skill.Event -- the ships listen for "gust" and "mend"
Service.Changed = changed.Event

local game_: { current: (Player) -> any, notify: (Player, string) -> () }? = nil
local cleaned: { [Player]: any } = {} -- the character table whose `sea` was checked, so a loaded save is cleaned once
Service.blessing = {} :: { [Player]: number }
Service.realm = {} :: { [Player]: string }
local ready: { [Player]: { [string]: number } } = {}

function Service.init(host: any)
	game_ = host
end

function Service.state(player: Player): any
	local c = game_ and game_.current(player)
	if not c then
		return nil
	end
	if cleaned[player] ~= c then
		c.sea = Favour.clean(c.sea)
		cleaned[player], ready[player] = c, nil
	end
	return c.sea
end

local function say(player: Player, text: string)
	if game_ then
		game_.notify(player, text)
	end
end
Service.say = say

local function stepName(state: any): string
	return (Favour.tierInfo(state))
end

function Service.deed(player: Player, name: string): number
	local state = Service.state(player)
	if not state then
		return 0
	end
	local was = Favour.tier(state)
	local got = Favour.deed(state, name, os.time())
	local now = Favour.tier(state)
	if now ~= was then
		say(player, (now > was and "The sea thinks better of you: %s." or "The sea thinks less of you: %s."):format(stepName(state)))
	end
	if now > was and Favour.owed(state) then
		say(player, "She wants to see you. Dive in deep water, away from every hunt.")
	end
	changed:Fire(player)
	return got
end

-- What a leviathan gives by itself when a hunt ends "letgo" or "slain".
function Service.earn(player: Player, kindId: string, how: string)
	local state = Service.state(player)
	local name = state and Favour.earn(state, kindId, how)
	if name then
		say(player, ("%s: %s. Carry it from the sea's favour."):format(kindId, name))
	end
	if state then
		changed:Fire(player)
	end
end

function Service.get(player: Player): { [string]: number }
	local state = Service.state(player)
	local got = state and Favour.get(state, Service.realm[player]) or {}
	if (Service.blessing[player] or 0) > workspace:GetServerTimeNow() then
		got.breath, got.cold, got.press = 0, 0, 0 -- in her keeping nobody drowns
	end
	return got
end

function Service.owed(player: Player): boolean
	local state = Service.state(player)
	return state ~= nil and Favour.owed(state)
end

-- What she is about to give, for the words on the screen.
function Service.preview(player: Player): { string }
	local state = Service.state(player)
	return state and Favour.bless(Favour.clean(state)) or {}
end

function Service.touch(player: Player)
	changed:Fire(player)
end

function Service.bless(player: Player): { string }
	local state = Service.state(player)
	local names = state and Favour.bless(state) or {}
	changed:Fire(player)
	return names
end

-- Her leave to dive at the place that leviathan holds. With seconds it is given, without it is only read.
function Service.pass(player: Player, kindId: string, seconds: number?): number
	local state = Service.state(player)
	return state and Favour.pass(state, string.lower(kindId), os.time(), seconds) or 0
end

function Service.carry(player: Player, id: string, on: boolean): (boolean, string?)
	local state = Service.state(player)
	if not state then
		return false, "Play a character first."
	end
	local ok, why = Favour.carry(state, id, on)
	if ok then
		changed:Fire(player)
	end
	return ok, why
end

function Service.offer(player: Player): (boolean, string?)
	local take = ServerStorage:FindFirstChild("TakeItem") :: BindableFunction?
	if not take or not Service.state(player) then
		return false, "Play a character first."
	end
	for _, id in Config.Offerings do
		if take:Invoke(player, id, 1) == 1 then
			local got = Service.deed(player, "offering")
			say(player, got > 0 and "The water closes over it without a ring." or "She has had enough from you for now.")
			return true, nil
		end
	end
	return false, "You carry nothing the sea would want: a coin, bread or oil."
end

---------------------------------------------------------------------- skills

-- The ship whose wheel the player holds, or the one they own when nobody steers.
local function shipOf(player: Player): any
	local m = ServerScriptService:FindFirstChild("ShipService")
	if not m then
		return nil
	end
	local ships = (require(m) :: any)
	local id = ships.riderAt(player)
	if not id then
		return nil
	end
	for _, s in ships.near(0, 0, 1e6) do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function sea(): any
	local m = ServerScriptService:FindFirstChild("SeaService")
	return m and require(m) or nil
end

local function disturb(record: any, seconds: number): boolean
	local s = sea()
	record.t0 = workspace:GetServerTimeNow()
	record.t1 = record.t0 + seconds
	return s ~= nil and s.disturb(record) ~= nil
end

Service.onSkill = {
	calm = function(_player, ship)
		return disturb({ kind = "hush", x = ship.x, z = ship.z, radius = 260, strength = 1 }, 22)
	end,
	wave = function(_player, ship)
		local fx, fz = -math.sin(ship.yaw), -math.cos(ship.yaw)
		return disturb({ kind = "rogue", x = ship.x + fx * 110, z = ship.z + fz * 110, radius = 45, height = 26, dirX = fx, dirZ = fz, speed = 62, span = 260 }, 14)
	end,
	ring = function(_player, ship)
		local bx, bz = math.sin(ship.yaw), math.cos(ship.yaw)
		return disturb({ kind = "hollow", x = ship.x + bx * 210, z = ship.z + bz * 210, radius = 120, height = 18, spin = 1.6 }, 14)
	end,
} :: { [string]: (Player, any) -> boolean }

function Service.use(player: Player, id: string): (boolean, string?)
	local state = Service.state(player)
	local boon = Favour.Boons[id]
	if not state or not boon or not boon.skill or not table.find(state.on, id) then
		return false, "You do not carry that."
	end
	local mine = ready[player] or {}
	ready[player] = mine
	local now = os.clock()
	if (mine[id] or 0) > now then
		return false, ("Not yet: %d seconds."):format(math.ceil(mine[id] - now))
	end
	local ship = shipOf(player)
	if not ship and boon.skill ~= "carry" and boon.skill ~= "light" then -- both are for someone in the water
		return false, "Stand on your ship."
	end
	local fn = Service.onSkill[boon.skill]
	if fn and not fn(player, ship) then
		return false, "The sea does not answer here."
	end
	mine[id] = now + boon.wait
	skill:Fire(player, boon.skill, ship and ship.id)
	return true, nil
end

---------------------------------------------------------------------- for the panel and F2

function Service.describe(player: Player): any
	local state = Service.state(player)
	if not state then
		return nil
	end
	local name, after = Favour.tierInfo(state)
	local list, now = {}, os.clock()
	for _, b in Favour.List do
		local ok, why = Favour.can(state, b.id)
		table.insert(list, { id = b.id, can = ok, why = why, on = table.find(state.on, b.id) ~= nil, wait = math.max(0, ((ready[player] or {})[b.id] or 0) - now) })
	end
	return { step = name, owed = Favour.owed(state), points = state.p, after = after, list = list, mark = state.m, slain = state.r }
end

function Service.setTier(player: Player, i: number): boolean
	local state = Service.state(player)
	local t = Config.Favour.Tiers[i]
	if not state or not t then
		return false
	end
	state.b = math.max(state.b, i) -- the F2 menu gives the step with its boons; the blessing has its own button
	Favour.add(state, (i == 1 and Config.Favour.Low or i == Config.Favour.Unmet and 1 or t.from + 1) - state.p)
	changed:Fire(player)
	return true
end

Players.PlayerRemoving:Connect(function(player)
	cleaned[player], ready[player], Service.blessing[player], Service.realm[player] = nil, nil, nil, nil
end)

return Service
