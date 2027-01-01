--!strict
-- Purpose: burning oil on the server: takes the casks ships drop, tells every screen once, burns swimmers and tells the ships which hull stands in fire.
-- Dependencies: OilStore, OilField, OilConfig, Sea + SeaConfig (whirlpool, water height), ShipService (required late, only for the hulls).
-- Public: start(), spill(x, z, casks, shipId?, dirX?, dirZ?) -> id?, why; heat(x, z) -> 0..1; count(); clear(); events Touched(shipId, share, x, z) twice a second, Spilled(x, z, seconds).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local modules = ReplicatedStorage:WaitForChild("OilFire") :: any
local Config = require(modules:WaitForChild("OilConfig")) :: any
local OilField = require(modules:WaitForChild("OilField")) :: any
local OilStore = require(modules:WaitForChild("OilStore")) :: any
local HARM, NET = Config.Harm, Config.Net

local OilService = {}
local touched, spilled = Instance.new("BindableEvent"), Instance.new("BindableEvent")
OilService.Touched = touched.Event
OilService.Spilled = spilled.Event

local folder: Folder
local store: any
local Sea: any, whirls: { any } = nil, {}
local Ships: any = nil
local started = false

local function now(): number
	return workspace:GetServerTimeNow()
end

-- The whirlpool that carries oil which burst here; nil on open water.
local function whirlAt(x: number, z: number): any
	for _, w in whirls do
		if (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then
			return w
		end
	end
	return nil
end

-- One attribute per patch: the engine sends only what changed, and gives the whole list to whoever joins later.
local function changed(id: number, p: any)
	folder:SetAttribute(NET.Prefix .. id, if p then OilField.pack(p) else nil)
end

function OilService.spill(x: number, z: number, casks: number, shipId: number?, dirX: number?, dirZ: number?): (number?, string?)
	if not started then
		return nil, "not started"
	end
	local t = now()
	local id, why = store:spill(x, z, casks, shipId or 0, dirX or 0, dirZ or 0, t)
	if id then
		spilled:Fire(x, z, OilField.left(store.list[id], t))
	end
	return id, why
end

function OilService.heat(x: number, z: number): number
	return if started and store.count > 0 then store:heat(x, z, math.floor(now() / HARM.Tick) * HARM.Tick) else 0
end

function OilService.count(): number
	return if started then store.count else 0
end

function OilService.clear()
	if started then
		store:sweep(math.huge)
	end
end

local function burnSwimmers(t: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character.PrimaryPart
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and human and human.Health > 0) then
			continue
		end
		local at = root.Position
		local heat = store:heat(at.X, at.Z, t)
		if heat <= 0 then
			continue
		end
		-- whoever stands on a deck is above the flames' feet; the hull takes the fire for him
		local y = if Sea then Sea.height(at.X, at.Z, now()) else at.Y
		if at.Y < y + HARM.Above and at.Y > y - HARM.Below then
			human:TakeDamage(HARM.Swimmer * HARM.Tick * heat)
		end
	end
end

local lengths: { [string]: number } = {}
local function hullLength(hull: string): number
	local long = lengths[hull]
	if not long then
		long = (require(ReplicatedStorage.Ships.ShipConfig) :: any).hull(hull).length
		lengths[hull] = long
	end
	return long
end

local points: { number } = {}
local function burnHulls(t: number)
	local seen: { [number]: boolean } = {}
	for _, p in store.list do
		local c = store:pools(p, t)
		for _, ship in Ships.near(c.x, c.z, c.far + HARM.HullReach) do
			if seen[ship.id] then
				continue
			end
			seen[ship.id] = true
			local x, _, z, yaw = Ships.pose(ship.id)
			if not x then
				continue
			end
			local half = hullLength(ship.hull) / 2
			local fx, fz = -math.sin(yaw), -math.cos(yaw)
			table.clear(points)
			for i = 1, HARM.Points do
				local along = (i - 1) / (HARM.Points - 1) * 2 - 1
				table.insert(points, x + fx * half * along)
				table.insert(points, z + fz * half * along)
			end
			local share, hx, hz = store:hull(points, t)
			if share > 0 then
				touched:Fire(ship.id, share, hx, hz)
			end
		end
	end
end

-- Runs only while something burns: the first cask starts it, the last one to go out ends it.
local running = false
local function watch()
	if running then
		return
	end
	running = true
	while store.count > 0 do
		local t = math.floor(now() / HARM.Tick) * HARM.Tick
		store:sweep(t)
		if store.count > 0 then
			burnSwimmers(t)
			if Ships then
				burnHulls(t)
			end
		end
		task.wait(HARM.Tick)
	end
	running = false
end

-- Late and safe: neither the sea nor the ships need to be there for the fire to work.
local function meet()
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	if config then
		local water = require(config) :: any
		for _, w in if water.SunlessOurs and water.Whirls then water.Whirls else {} do -- a whirlpool that is not in the sea carries nothing
			table.insert(whirls, w)
		end
	end
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	Sea = sea and require(sea) :: any
	local ships = ServerScriptService:WaitForChild("ShipService", 30)
	if not ships then
		return
	end
	Ships = require(ships) :: any
	Ships.OilDropped:Connect(function(x: number, z: number, _depth: number, _seconds: number, shipId: number)
		local ship = Ships.get(shipId)
		local dx, dz = 0, 0
		if ship and math.abs(ship.state.u or 0) > HARM.Under then
			dx, dz = -math.sin(ship.state.yaw), -math.cos(ship.state.yaw)
		end
		OilService.spill(x, z, 1, shipId, dx, dz)
	end)
end

-- For the admin menu: a cask bursts in front of whoever asks, or all fires go out.
local function admin(player: Player, what: string): (boolean, string)
	if what == "clear" then
		OilService.clear()
		return true, "All burning oil is out"
	end
	local root = player.Character and player.Character.PrimaryPart
	if not root then
		return false, "No character"
	end
	local look = root.CFrame.LookVector
	local at = root.Position + Vector3.new(look.X, 0, look.Z) * HARM.Admin
	local id, why = OilService.spill(at.X, at.Z, 1, nil, look.X, look.Z)
	return id ~= nil, if id then "A cask of whale oil burns before you" else why or "refused"
end

function OilService.start()
	if started then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = NET.Folder
	store = OilStore.new(whirlAt, function(id, p)
		changed(id, p)
		if p then
			task.defer(watch)
		end
	end)
	started = true
	folder.Parent = ReplicatedStorage
	local hook = Instance.new("BindableFunction")
	hook.Name = "OilAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	task.spawn(meet)
end

return OilService
