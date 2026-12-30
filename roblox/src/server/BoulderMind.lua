--!strict
-- Purpose: the lives of the boulder crabs: puts one at each of BoulderSites when the server starts, lets one wake now and then at dawn, sees it to the sea. What it leaves behind stays.
-- Dependencies: BoulderData, BoulderSites, BoulderWay, BoulderClips.Info, WorldTime (DayStarted), CreatureService's World, BoulderHits (what it does to whoever stands in its way); the templates ReplicatedStorage.Creatures.<kind>Husk and <kind>Solid (install_boulder_bodies.lua).
-- Public: start(world); think, beat, died, gone as every mind of CreatureMinds; wake(site?) -> name?; ServerStorage.WakeBoulder:Invoke(site?) does the same for tools.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DATA = require(ReplicatedStorage:WaitForChild("BoulderData")) :: any
local SITES = require(ReplicatedStorage:WaitForChild("BoulderSites")) :: any
local WAY = require(ReplicatedStorage:WaitForChild("BoulderWay")) :: any
local INFO = (require(ReplicatedStorage:WaitForChild("BoulderClips")) :: any).Info
local HITS = require(script.Parent:WaitForChild("BoulderHits")) :: any

local LIFE = DATA.Life
local TRIES, EVERY = 20, 3 -- how often, and seconds between, it looks whether the rest of the game stands

local BoulderMind = {}
local World: any = nil
local sleepers: { [string]: any } = {} -- by site
local husks: { [string]: Model } = {} -- what lies there, broken or whole

local function part(kind: string, what: string, at: CFrame): Model?
	local templates = ReplicatedStorage:FindFirstChild("Creatures")
	local template = templates and templates:FindFirstChild(kind .. what)
	if not (template and template:IsA("Model")) then return nil end
	local made = template:Clone()
	for _, piece in made:GetChildren() do
		local rest = piece:GetAttribute("Rest")
		if piece:IsA("BasePart") and typeof(rest) == "CFrame" then
			piece.CFrame, piece.Anchored = at * rest, true
		end
	end
	return made
end

-- The stone round it, and what people stand on while it sleeps.
local function bed(b: any, at: CFrame, site: string?)
	local home = b.model.Parent.Parent
	local husk, solid = part(b.kind, "Husk", at), part(b.kind, "Solid", at)
	if husk then
		husk.Name = "BoulderHusk"
		husk:SetAttribute("Who", DATA.Who[b.kind])
		husk:SetAttribute("Site", site)
		husk:SetAttribute("Lies", at)
		husk.Parent = home
		CollectionService:AddTag(husk, "BoulderHusk")
	end
	if solid then
		solid.Name = "BoulderSolid"
		solid.Parent = home
	end
	b.own.husk, b.own.solid = husk, solid
	if site then
		if husks[site] then husks[site]:Destroy() end
		husks[site] = husk :: any
	end
end

local function lie(b: any, at: CFrame, site: string?)
	World.carry(b, true)
	b.hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- nobody is told that this is no boulder
	b.root.CFrame = at * b.lift
	b.own.at = at
	bed(b, at, site)
	World.show(b, "asleep")
end

local function place(site: string): boolean
	local spot = SITES.Places[site]
	local templates = ReplicatedStorage:FindFirstChild("Creatures")
	if not (templates and templates:FindFirstChild(spot.kind)) then return false end -- its body is not in this place
	local at = WAY.of(site):lies()
	local b = World.bear(spot.kind, at)
	if not b then return false end
	b.own.site = site
	b.model:SetAttribute("Site", site)
	sleepers[site] = b
	lie(b, at, site)
	return true
end

local function placeAll()
	for site in SITES.Places do
		for _ = 1, TRIES do
			if sleepers[site] or place(site) then break end
			task.wait(EVERY)
		end
	end
end

local function rouse(b: any)
	local own = b.own
	if b.mode ~= "asleep" then return end
	World.show(b, "waking")
	if own.husk then own.husk:SetAttribute("Broke", workspace:GetServerTimeNow()) end
	task.delay(INFO[DATA.Who[b.kind]].cracks, function()
		if own.solid then own.solid:Destroy() end
		own.solid = nil
	end)
end

-- Wakes the one that sleeps there; without a name, any of them.
function BoulderMind.wake(site: string?): string?
	local names = {}
	for name, b in sleepers do
		if b.mode == "asleep" and (site == nil or name == site) then table.insert(names, name) end
	end
	if #names == 0 then return nil end
	local name = names[math.random(#names)]
	rouse(sleepers[name])
	return name
end

-- One from the F2 menu. Where one of its kind sleeps already, that one wakes instead.
local function arrive(b: any)
	for site, other in sleepers do
		if other.kind == b.kind and other.mode == "asleep" and (other.root.Position - b.root.Position).Magnitude < LIFE.Same then
			rouse(other)
			b.own.over = true
			b.model:Destroy()
			return
		end
	end
	lie(b, World.origin(b), nil)
	b.own.wakeAt = if b.calm then math.huge else os.clock() + LIFE.Menu
end

local function leave(b: any)
	local site = b.own.site
	local who = DATA.Who[b.kind]
	local way = if site then WAY.of(site) else WAY.ahead(who, b.own.at)
	if b.own.husk then b.own.husk:SetAttribute("Left", workspace:GetServerTimeNow() + LIFE.Set) end
	World.show(b, "walking")
	b.own.way = way
	World.fly(b, LIFE.Set + way:seconds(), function(seconds) return way:at(way:gone(seconds - LIFE.Set)) end, function()
		b.own.over = true
		b.model:Destroy()
	end)
end

function BoulderMind.think(b: any, now: number)
	local mode, frames = b.mode, INFO[DATA.Who[b.kind]].frames
	if mode == "roam" then
		if not b.own.site then arrive(b) end
		return
	end
	if b.hum.Health < b.hum.MaxHealth then b.hum.Health = math.min(b.hum.MaxHealth, b.hum.Health + b.hum.MaxHealth * math.min(now - (b.own.seen or now), 1) / LIFE.Heal) end
	b.own.seen = now
	local due = b.since + (if mode == "waking" then frames.Wake else frames.Idle) / 60
	if mode == "asleep" then
		if b.own.wakeAt and now >= b.own.wakeAt then rouse(b) end
	elseif now < due then
		b.thinkAt = math.min(b.thinkAt, due) -- on time, also when nobody is near
	elseif mode == "waking" then
		World.show(b, "idle")
	else
		leave(b)
	end
end

-- Its claws, the bursting rock and its feet, against whoever stands there.
function BoulderMind.beat(b: any, now: number)
	local since = now - b.since
	if b.mode == "waking" then
		HITS.beat(World, b, nil, nil, since)
	elseif b.mode == "walking" and b.own.way then
		HITS.beat(World, b, b.own.way, b.own.way:gone(since - LIFE.Set), since - LIFE.Set)
	end
end

function BoulderMind.died(b: any)
	b.own.over = true
end

-- It is taken away. One that had set out is gone for good; a sleeper lies there again after a while.
function BoulderMind.gone(b: any)
	local own, site = b.own, b.own.site
	if own.solid then own.solid:Destroy() end
	own.solid = nil
	local slept = b.mode == "asleep"
	if own.husk and (slept or not site) then
		own.husk:Destroy()
		if site then husks[site] = nil end
	end
	if site and sleepers[site] == b then
		sleepers[site] = nil
		if slept and not own.over then
			task.delay(LIFE.Again, function()
				if not sleepers[site] then place(site) end
			end)
		end
	end
end

function BoulderMind.start(world: any)
	World = world
	task.spawn(placeAll)
	local hook = Instance.new("BindableFunction")
	hook.Name = "WakeBoulder"
	hook.OnInvoke = BoulderMind.wake
	hook.Parent = ServerStorage
	local clock = ReplicatedStorage:FindFirstChild("WorldTime")
	if clock then
		(require(clock) :: any).on("DayStarted", function()
			if math.random() < LIFE.Dawn then BoulderMind.wake() end
		end)
	end
end

return BoulderMind
