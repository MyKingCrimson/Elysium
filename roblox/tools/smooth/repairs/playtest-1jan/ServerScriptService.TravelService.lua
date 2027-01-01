--!strict
-- Purpose: takes a player to a named place of the map and sets them down safely (used by the F2 menu's Travel tab).
-- Dependencies: Workspace.ElysiumMap (Locations and the folders in the lists below), CityGateEntry tags, SeaConfig, Diving, DiveAdmin.
-- Public: list() -> { { name, places = { { id, name, note } } } }; go(player, id) -> ok, message; spot(id) -> CFrame?
-- Names and positions are read from the map itself, so a new Location, ruin or cave shows up by itself.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Travel = {}

local CONFIG = {
	instanceZ = 20000, -- the inside of the cities lies beyond this line; places there are reached through the gate
	turns = 16, -- directions tried on every ring
	step = 14, -- studs between two rings
	reach = 260, -- studs searched outward from a place's edge
	stepUp = 1.6, -- studs the ground may differ under a person's surroundings
	body = Vector3.new(4, 5, 4), -- room a person needs
	stream = 8, -- seconds the map gets to load before the player is set down
	hold = 0.6, -- seconds held still after the move
	waterSpare = 1, -- studs above high water
	gateBack = 46, -- studs in front of a city gate's trigger
	eye = 5,
	rise = 70, -- a spot lies at most this far above or below the foot of the place it shows
	caveRise = 35,
	beachRise = 60,
	far = 700, -- studs searched when nothing nearer will do (places in the sea or in a swamp)
	slice = 0.004, -- seconds of a server frame the search for safe spots may take; the rest waits for the next frame
}

-- the map's five great landmarks and the ruins carry technical names: only their titles stand here
local TITLES = { Arena = "The Arena", Tower = "The Tower", RingTree = "The Ring Tree", ClawRock = "The Claw Rock", Mother = "The Mother Tree" }
local WOODS = { "GoldenWood", "WorkingWood", "OldWarWood", "ElvenWood", "HollowWood", "VineWood" }
local WATER = { "Water", "WineSurface", "NewRiver", "TimberRiver", "Colum Falls" }
local HARBOURS = { "quay", "wharf", "beach", "harbour" }

type Place = { id: string, name: string, note: string, at: Vector3, inner: number, exact: boolean?, look: Vector3?, own: Instance?, reach: number?, rise: number?, hook: { any }? }

local map = workspace:WaitForChild("ElysiumMap")
local groups: { { name: string, places: { Place } } }? = nil
local byId: { [string]: Place } = {}
local found: { [string]: CFrame | false } = {}

local function spaced(name: string): string
	return (name:gsub("(%l)(%u)", "%1 %2"):gsub("_", " "))
end

local function titled(id: string): string
	return (spaced(id):gsub("%.", ": "):gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------
-- The places
---------------------------------------------------------------------------
local function build()
	local cities: { Place }, marks: { Place }, woods: { Place }, caves: { Place }, shores: { Place }, stops: { Place }, dives: { Place } = {}, {}, {}, {}, {}, {}, {}
	local function add(list: { Place }, p: Place)
		if not byId[p.id] then
			byId[p.id] = p
			table.insert(list, p)
		end
	end
	for _, l in map.Locations:GetChildren() do
		if l:IsA("BasePart") and l.Position.Z < CONFIG.instanceZ then
			local kind = l:GetAttribute("Kind")
			if kind == "city" then
				local gates = {}
				for _, t in CollectionService:GetTagged("CityGateEntry") do
					if t:IsA("BasePart") and t:IsDescendantOf(workspace) and t:GetAttribute("City") == l.Name then
						table.insert(gates, t)
					end
				end
				table.sort(gates, function(a, b) return tostring(a:GetAttribute("Gate")) < tostring(b:GetAttribute("Gate")) end)
				for i, t in gates do
					local out = flat(t.Position - l.Position).Unit
					add(cities, { id = l.Name .. "#" .. i, name = l.Name .. (if #gates > 1 then ", gate " .. i else ""), note = "CITY · AT THE GATE, WALK IN", at = t.Position + out * CONFIG.gateBack, inner = 0, look = t.Position })
				end
			elseif kind == "village" then
				add(cities, { id = l.Name, name = l.Name, note = "VILLAGE", at = l.Position, inner = 0 })
			elseif kind == "landmark" then
				add(marks, { id = l.Name, name = l.Name, note = "LANDMARK", at = l.Position, inner = 40, look = l.Position, rise = CONFIG.rise })
			else
				local shore = false
				for _, word in HARBOURS do
					shore = shore or l.Name:sub(-#word) == word
				end
				add(if shore then shores else stops, { id = l.Name, name = titled(l.Name), note = if shore then "HARBOUR OR BAY" else "ALONG THE WAY", at = l.Position, inner = 0, exact = true })
			end
		end
	end
	for _, folder in { map:FindFirstChild("GreatFive"), map:FindFirstChild("Ruins") } do
		for _, m in folder:GetChildren() do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				local name = TITLES[m.Name] or (m:GetAttribute("Kind") and titled(m:GetAttribute("Kind") :: string)) or titled(m.Name)
				add(marks, { id = m.Name, name = name, note = "LANDMARK", rise = CONFIG.rise, at = cf.Position - Vector3.new(0, size.Y / 2, 0), inner = math.max(size.X, size.Z) / 2 + math.clamp(size.Y * 0.5, 15, 70), look = cf.Position, own = m })
			end
		end
	end
	for _, name in WOODS do
		local wood = map:FindFirstChild(name)
		local sum, n = Vector3.zero, 0
		for _, d in if wood then wood:GetDescendants() else {} do
			if d:HasTag("WindTree") and (d:IsA("BasePart") or d:IsA("Model")) then
				sum += (d :: PVInstance):GetPivot().Position
				n += 1
			end
		end
		if n > 0 then
			add(woods, { id = name, name = spaced(name), note = ("WOOD · %d TREES"):format(n), at = sum / n, inner = 0 })
		end
	end
	for _, cave in map.CaveEntrances:GetChildren() do
		local part = cave:FindFirstChildWhichIsA("BasePart", true)
		if part then
			local cf = if cave:IsA("Model") then cave:GetPivot() else part.CFrame
			add(caves, { id = cave.Name, name = spaced(cave.Name), note = "CAVE MOUTH", rise = CONFIG.caveRise, at = cf.Position, inner = 24, look = cf.Position, own = cave })
		end
	end
	local sea = ReplicatedStorage:FindFirstChild("SeaConfig")
	for _, beach in if sea then (require(sea) :: any).Beaches else {} do
		add(shores, { id = beach.id, name = beach.name, note = "TIDAL BEACH · ON THE DRY SHORE", at = Vector3.new(beach.x, 0, beach.z), inner = 0, reach = beach.r, rise = CONFIG.beachRise, look = Vector3.new(beach.x, 0, beach.z) })
	end
	local diving = ReplicatedStorage:FindFirstChild("Diving")
	for _, site in if diving then (require(diving) :: any).Sites.Sites else {} do
		add(dives, { id = site.id, name = site.name, note = "DIVE PLACE · ABOVE THE WATER", at = Vector3.zero, inner = 0, hook = { "DiveAdmin", "site" } })
	end
	local all = {
		{ name = "Cities and villages", places = cities }, { name = "Great landmarks", places = marks }, { name = "Woods", places = woods },
		{ name = "Caves", places = caves }, { name = "Harbours and beaches", places = shores }, { name = "Dive places", places = dives }, { name = "Along the way", places = stops },
	}
	for _, g in all do
		table.sort(g.places, function(a, b) return a.name < b.name end)
	end
	groups = all
end

---------------------------------------------------------------------------
-- A safe spot
---------------------------------------------------------------------------
local solid = RaycastParams.new()
solid.RespectCanCollide = true
solid.IgnoreWater = false

local wet = RaycastParams.new()
wet.FilterType = Enum.RaycastFilterType.Include
wet.IgnoreWater = true

local function prepare()
	local people = {}
	for _, p in game:GetService("Players"):GetPlayers() do
		table.insert(people, p.Character)
	end
	solid.FilterDescendantsInstances = people
	local waters = {}
	for _, name in WATER do
		table.insert(waters, map:FindFirstChild(name))
	end
	wet.FilterDescendantsInstances = waters
end

-- the highest the sea comes; ground below it is no place to stand
local highWater = 0
do
	local sea = ReplicatedStorage:FindFirstChild("SeaConfig")
	local tide = sea and (require(sea) :: any).Tide
	if type(tide) == "table" then
		highWater = tonumber(tide.High) or 0
	end
end

-- the ground at x, z if a person can stand there under the open sky (or under branches), else nil
local function stand(x: number, z: number, near: number?): Vector3?
	local top = (near or 1100) + 60
	local hit = workspace:Raycast(Vector3.new(x, top + (if near then 0 else 900), z), Vector3.new(0, -3000, 0), solid)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.85 then
		return nil
	end
	local ground = hit.Position
	if near and math.abs(ground.Y - near) > 12 then
		return nil
	end
	if not near and ground.Y < highWater + CONFIG.waterSpare then
		return nil
	end
	-- a roof or a wall's top is no ground: the land must be right under the feet
	local part = hit.Instance
	if not near and part ~= workspace.Terrain then
		local land = part:IsDescendantOf(map.Ground) or part:IsDescendantOf(map.Roads)
		if not land then
			local under = workspace:Raycast(ground - Vector3.new(0, 0.1, 0), Vector3.new(0, -40, 0), solid)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { map.Ground, map.Roads, workspace.Terrain }
			local earth = workspace:Raycast(ground + Vector3.new(0, 3, 0), Vector3.new(0, -3 - CONFIG.stepUp, 0), params)
			if not earth or (under and under.Position.Y < earth.Position.Y - 4) then
				return nil
			end
		end
	end
	local water = workspace:Raycast(ground + Vector3.new(0, 60, 0), Vector3.new(0, -64, 0), wet)
	if water and water.Position.Y > ground.Y - 0.4 and not water.Instance.CanCollide then
		return nil
	end
	for i = 0, 7 do
		local a = i * math.pi / 4
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		if workspace:Raycast(ground + Vector3.new(0, 3, 0), d * CONFIG.body.X, solid) then
			return nil
		end
		local side = workspace:Raycast(ground + d * 3 + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), solid)
		if not side or math.abs(side.Position.Y - ground.Y) > CONFIG.stepUp then
			return nil
		end
	end
	if workspace:Blockcast(CFrame.new(ground + Vector3.new(0, 13, 0)), CONFIG.body, Vector3.new(0, -9.5, 0), solid) then
		return nil
	end
	return ground
end

local function facing(ground: Vector3, look: Vector3?): CFrame
	local at = ground + Vector3.new(0, 3.2, 0)
	if look and flat(look - at).Magnitude > 4 then
		return CFrame.lookAt(at, Vector3.new(look.X, at.Y, look.Z))
	end
	local best, far = Vector3.zAxis, -1
	for i = 0, 11 do
		local a = i * math.pi / 6
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local hit = workspace:Raycast(at, d * 300, solid)
		local dist = if hit then hit.Distance else 300
		if dist > far then
			best, far = d, dist
		end
	end
	return CFrame.lookAt(at, at + best)
end

-- true when nothing but the place itself stands between the eye and it
local function sees(ground: Vector3, p: Place): boolean
	if not p.look then
		return true
	end
	local eye = ground + Vector3.new(0, CONFIG.eye, 0)
	local hit = workspace:Raycast(eye, (p.look - eye) * 0.98, solid)
	return hit == nil or (p.own ~= nil and hit.Instance:IsDescendantOf(p.own)) or (hit.Position - p.look).Magnitude < 60
end

-- the first list looks for a spot at every place on the map: spread over frames, so nobody's game stops
local sliceAt = 0
local function breathe()
	if os.clock() - sliceAt > CONFIG.slice then
		task.wait()
		sliceAt = os.clock()
	end
end

local function search(p: Place, reach: number): CFrame?
	local second: Vector3? = nil
	local r = p.inner
	while r <= p.inner + reach do
		breathe()
		for i = 0, if r < 1 then 0 else CONFIG.turns - 1 do
			local a = i / CONFIG.turns * math.pi * 2
			local ground = stand(p.at.X + math.cos(a) * r, p.at.Z + math.sin(a) * r, if p.exact then p.at.Y else nil)
			if ground and (not p.rise or math.abs(ground.Y - p.at.Y) <= p.rise) then
				if sees(ground, p) then
					return facing(ground, p.look)
				end
				second = second or ground
			end
		end
		r += if r < 20 then 5 else CONFIG.step
	end
	return if second then facing(second, p.look) else nil
end

function Travel.spot(id: string): CFrame?
	if not groups then
		build()
	end
	local p = byId[id]
	if not p or p.hook then
		return nil
	end
	if found[id] == nil then
		prepare()
		found[id] = search(p, p.reach or CONFIG.reach) or search(p, CONFIG.far) or false
	end
	return found[id] or nil
end

-- sets a player down within reach of a part (a crafting station), facing it
function Travel.beside(player: Player, part: BasePart): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return false
	end
	prepare()
	local spot: Vector3? = nil
	for _, r in { 5, 6.5, 8 } do
		for i = 0, 15 do
			local a = i * math.pi / 8
			local from = part.Position + Vector3.new(math.cos(a) * r, 2, math.sin(a) * r)
			local hit = workspace:Raycast(from, Vector3.new(0, -8, 0), solid)
			local wall = workspace:Raycast(part.Position + Vector3.new(0, 2, 0), from - part.Position - Vector3.new(0, 2, 0), solid)
			if hit and hit.Normal.Y > 0.85 and (not wall or wall.Instance:IsDescendantOf(part.Parent :: Instance)) and not workspace:Blockcast(CFrame.new(hit.Position + Vector3.new(0, 7, 0)), Vector3.new(2.5, 4, 2.5), Vector3.new(0, -4, 0), solid) then
				spot = hit.Position
				break
			end
		end
		if spot then
			break
		end
	end
	if not spot then
		return false
	end
	if hum.SeatPart then
		hum.Sit = false
		task.wait(0.4)
	end
	pcall(function() player:RequestStreamAroundAsync(spot, CONFIG.stream) end)
	char:PivotTo(facing(spot, part.Position))
	return true
end

---------------------------------------------------------------------------
-- Public
---------------------------------------------------------------------------
function Travel.list()
	if not groups then
		build()
	end
	local out = {}
	for _, g in groups :: any do
		local places = {}
		for _, p in g.places do
			if not p.hook and not Travel.spot(p.id) then
				continue -- no safe spot: left out
			end
			table.insert(places, { id = p.id, name = p.name, note = p.note })
		end
		if #places > 0 then
			table.insert(out, { name = g.name, places = places })
		end
	end
	return out
end

local moving: { [Player]: boolean } = {}
game:GetService("Players").PlayerRemoving:Connect(function(p) moving[p] = nil end)

local function travel(player: Player, p: Place): (boolean, string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and root and hum and hum.Health > 0) then
		return false, "You have no living character."
	end
	if hum.SeatPart then
		hum.Sit = false
		task.wait(0.4)
	end
	if p.hook then
		local hook = ServerStorage:FindFirstChild(p.hook[1])
		if not hook then
			return false, "That place is not installed."
		end
		player:SetAttribute("InCave", nil)
		local a, b = (hook :: BindableFunction):Invoke(p.hook[2], player, p.id)
		if type(a) == "table" then
			return a.ok == true, tostring(a.msg)
		end
		return a == true, tostring(b)
	end
	local cf = Travel.spot(p.id)
	if not cf then
		return false, ("No safe place to stand was found at %s."):format(p.name)
	end
	pcall(function() player:RequestStreamAroundAsync(cf.Position, CONFIG.stream) end)
	if not (char.Parent and root.Parent and hum.Health > 0) then
		return false, "You have no living character."
	end
	player:SetAttribute("InCave", nil)
	local was = root.Anchored
	root.Anchored = true
	char:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	task.wait(CONFIG.hold)
	if root.Parent then
		root.Anchored = was
	end
	return true, ("You are at %s."):format(p.name)
end

function Travel.go(player: Player, id: any): (boolean, string)
	Travel.list()
	local p = if type(id) == "string" then byId[id] else nil
	if not p then
		return false, "No such place."
	end
	if moving[player] then
		return false, "You are already on your way."
	end
	moving[player] = true
	local ran, ok, msg = pcall(travel, player, p)
	moving[player] = nil
	if not ran then
		warn("TravelService:", ok)
		return false, "The journey failed."
	end
	return ok :: boolean, msg :: string
end

return Travel
