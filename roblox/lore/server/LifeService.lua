--!strict
-- Purpose: the daily life of towns, server side: which town's plan runs, when people run from the rain, and where their
--   rigs stand (for talk prompts, streaming and players who arrive). Every client works out the same spot by itself
--   from the shared clock (ReplicatedStorage.Lore.LifePath) and draws the walking (LifeShow); no positions are sent for that.
-- Dependencies: ReplicatedStorage.Lore (LifePath, LifeData, LifeMaps, LoreUiConfig), WorldTime, WeatherData. NpcService builds the people.
-- Public API: start(hooks), tick() (NpcService calls it once a second): hooks = { marked = fn(placeId) -> boolean, rig = fn(npcId) -> Model? }; hold(model, on): a talk
--   keeps somebody where they are; planned(id): has a day plan; spot("town/spot") -> CFrame?. Tag LifeMover + attribute LifeId: a wagon or animal of the map that follows a plan.
--   Attributes it sets: rig LifeId, LifeHoldFrom, LifeHoldTo; ReplicatedStorage Life_<town>, LifeRainFrom, LifeRainTo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Lore")
local Path = require(Shared:WaitForChild("LifePath")) :: any
local Data = require(Shared:WaitForChild("LifeData")) :: any
local Maps = require(Shared:WaitForChild("LifeMaps")) :: any
local CFG = (require(Shared:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData")) :: any

local S = {}

type Hooks = { marked: (string) -> boolean, rig: (string) -> Model? }
local hooks: Hooks? = nil
local movers: { [string]: any } = {}
local waitingTowns: { [string]: any } = {}
local placed: { [Model]: string } = {} -- where a rig was last put: spot and act, so a standing one is not touched again

local function clockAt(t: number): (number, number)
	local s = WorldTime.state(t)
	return s.cycle, s.pos
end

local function wet(name: any): boolean
	local w = WeatherData.States[name]
	return w ~= nil and w.Rain > 0
end

-- Rain is one stretch from the first shower to the last, also when it grows into a storm in between.
local function readRain()
	local to, start, len = ReplicatedStorage:GetAttribute("W_To"), ReplicatedStorage:GetAttribute("W_Start"), ReplicatedStorage:GetAttribute("W_Len")
	local from, stop = ReplicatedStorage:GetAttribute("LifeRainFrom"), ReplicatedStorage:GetAttribute("LifeRainTo")
	local falling = from ~= nil and stop == nil
	local at = (tonumber(start) or WorldTime.serverNow()) + (tonumber(len) or 0) * 0.5
	if wet(to) and not falling then
		ReplicatedStorage:SetAttribute("LifeRainFrom", at) -- first: an end before the start does not count
		ReplicatedStorage:SetAttribute("LifeRainTo", nil)
	elseif falling and not wet(to) then
		ReplicatedStorage:SetAttribute("LifeRainTo", at)
	end
end

local function rain(): any
	local from = ReplicatedStorage:GetAttribute("LifeRainFrom")
	local to = ReplicatedStorage:GetAttribute("LifeRainTo")
	return from and { from = from, to = if to and to >= from then to else nil } or nil
end

local function openTowns()
	for town, def in pairs(waitingTowns) do
		if (hooks :: Hooks).marked(def.needs) then
			waitingTowns[town] = nil
			local compiled = Path.compile(Path.graph(Maps[town]), def.people, { cycle = WorldTime.CycleSeconds, posFromClock = WorldTime.posFromClock }, Maps[town].graze)
			local problems = Path.problems(compiled)
			for _, msg in ipairs(problems) do
				warn("LifeService: " .. town .. ": " .. msg)
			end
			if #problems == 0 then -- a broken plan leaves everybody standing at their old place
				for id, m in pairs(compiled) do
					movers[id] = m
				end
				ReplicatedStorage:SetAttribute("Life_" .. town, true)
			end
		end
	end
end

local function near(p: Vector3): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character.PrimaryPart
		if root and (root.Position - p).Magnitude < CFG.ServerRange then
			return true
		end
	end
	return false
end

-- Height of a rig's pivot above its soles; wagons and animals have their pivot on the ground.
local function lift(model: Model): number
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hum and root and hum.HipHeight + root.Size.Y / 2 or 0
end

local function put(id: string, model: Model, now: number)
	local t = Path.held(now, model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo"))
	local w = Path.now(movers[id], t, clockAt, rain())
	local pos = Vector3.new(w.x, w.y, w.z)
	local key = w.spot .. "/" .. w.act
	if placed[model] == key and (not w.moving or not near(pos)) then
		return
	end
	placed[model] = key
	local talking = model:GetAttribute("LifeHoldFrom") ~= nil and model:GetAttribute("LifeHoldTo") == nil
	if talking then
		return -- DialogueService has turned them to the player
	end
	pos += Vector3.new(0, lift(model), 0)
	model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(w.dx, 0, w.dz)))
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("ProximityPrompt") then
			p.Enabled = not w.inside
		end
	end
end

function S.tick()
	if not hooks then
		return
	end
	debug.profilebegin("LifeService")
	openTowns()
	local now = WorldTime.serverNow()
	for id in pairs(movers) do
		local rig = (hooks :: Hooks).rig(id)
		if rig and rig.Parent then
			if not rig:GetAttribute("LifeId") then
				rig:SetAttribute("LifeId", id)
			end
			put(id, rig, now)
		end
	end
	for _, m in ipairs(CollectionService:GetTagged("LifeMover")) do
		local id = m:GetAttribute("LifeId")
		if id and movers[id] and m:IsA("Model") then
			put(id, m, now)
		end
	end
	debug.profileend()
end

function S.hold(model: Model, on: boolean)
	if not model:GetAttribute("LifeId") and not Data.standing[model:GetAttribute("SpawnId") or ""] then
		return
	end
	local now = WorldTime.serverNow()
	local from, to = model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo")
	if on and (from == nil or to ~= nil) then
		local at = Path.held(now, from, to)
		model:SetAttribute("LifeHoldTo", nil)
		model:SetAttribute("LifeHoldFrom", at)
	elseif not on and from ~= nil and to == nil then
		model:SetAttribute("LifeHoldTo", now)
		placed[model] = nil
	end
end

-- Does somebody have a day to walk (LifeData), in a town that is awake or still waits for its marker?
function S.planned(id: string): boolean
	for _, def in pairs(Data.towns) do
		if def.people[id] then
			return true
		end
	end
	return false
end

-- A spot of LifeMaps by "town/spot", on its floor and turned as the map says.
function S.spot(name: string): CFrame?
	local town, id = string.match(name, "^([%w_]+)/([%w_]+)$")
	for _, s in ipairs(town and Maps[town] and Maps[town].spots or {}) do
		if s.id == id then
			return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
		end
	end
	return nil
end

function S.start(h: Hooks)
	for town, def in pairs(Data.towns) do
		if Maps[town] then
			waitingTowns[town] = def
		end
	end
	if next(waitingTowns) == nil then
		return
	end
	hooks = h
	readRain()
	ReplicatedStorage:GetAttributeChangedSignal("W_Start"):Connect(function()
		task.defer(readRain) -- the weather service writes its attributes one after the other
	end)
	CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m)
		placed[m :: Model] = nil
	end)
	CollectionService:GetInstanceRemovedSignal("LifeMover"):Connect(function(m)
		placed[m :: Model] = nil
	end)
end

return S
