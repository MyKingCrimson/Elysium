-- Purpose: F2 tabs Travel and Stats, the free mouse in menus and the green vineyard rows. Built by build.mjs, edit installer.lua and src/ instead.
-- Command bar, Edit mode. Safe to run twice. It looks at every line it hangs on to first and changes nothing if one is missing.
-- Run it after the other installers that add F2 tabs; ships may come before or after. Needs weapon mastery (Skills.SkillConfig.Mastery).
local UNDO = false -- true takes everything out again

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerScripts = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")

local MODULES = {
	{ parent = ServerScriptService, name = "TravelService", class = "ModuleScript", source = [=[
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
}

-- the map's five great landmarks and the ruins carry technical names: only their titles stand here
local TITLES = { Arena = "The Arena", Tower = "The Tower", RingTree = "The Ring Tree", ClawRock = "The Claw Rock", Mother = "The Mother Tree" }
local WOODS = { "GoldenWood", "WorkingWood", "OldWarWood", "ElvenWood", "HollowWood", "VineWood" }
local WATER = { "Water", "WineSurface", "NewRiver", "TimberRiver", "Colum Falls" }
local HARBOURS = { "quay", "wharf", "beach" }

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

local function search(p: Place, reach: number): CFrame?
	local second: Vector3? = nil
	local r = p.inner
	while r <= p.inner + reach do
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
]=] },
	{ parent = PlayerScripts, name = "MenuMouse", class = "LocalScript", source = [=[
--!strict
-- Purpose: frees the mouse while one of the game's windows is open, also when Shift has locked it to the middle.
-- Dependencies: the names of the game's window ScreenGuis (below). Installed as StarterPlayerScripts.MenuMouse.
-- Public: none. Roblox's camera sets the lock anew every frame, so closing the window gives back what was there.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local WINDOWS = {
	"ElysiumMenu", "AdminMenu", "ElysiumInventory", "ElysiumEquipment", "ElysiumSkills", "ElysiumStyles", "ElysiumStable",
	"ElysiumWardrobe", "ElysiumLoot", "CraftMarket", "CraftBook", "CraftForge", "LoreHUD", "LoreMenus",
}
local EVERY = 0.1 -- seconds between two looks

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local open, wait = false, 0

local function shown(button: GuiButton): boolean
	if button.AbsoluteSize.X < 2 then
		return false
	end
	local at: Instance? = button
	while at and at:IsA("GuiObject") do
		if not at.Visible then
			return false
		end
		at = at.Parent
	end
	return true
end

local function anyOpen(): boolean
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		return true
	end
	for _, name in WINDOWS do
		local window = gui:FindFirstChild(name)
		if window and window:IsA("ScreenGui") and window.Enabled then
			for _, d in window:GetDescendants() do
				if d:IsA("GuiButton") and shown(d) then
					return true
				end
			end
		end
	end
	return false
end

RunService:BindToRenderStep("MenuMouse", Enum.RenderPriority.Last.Value, function(dt: number)
	wait -= dt
	if wait <= 0 then
		wait = EVERY
		open = anyOpen()
	end
	if open and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)
]=] },
}
-- find must stand exactly once in the script; put replaces it
local PATCHES = {
	{ script = "SkillService", mark = "function S.setWeaponXP(", find = "-- set XP directly (admin / tests)\n", before = [=[
-- [ElysiumStats] set one weapon's own XP directly (admin / tests)
function S.setWeaponXP(player, weapon, xp)
	local k = S.data(player)
	if not (k and K.Mastery.Class[weapon] and type(xp) == "number" and xp == xp) then return false end
	k.weapons = k.weapons or {}
	k.weapons[weapon] = xp > 0 and math.min(xp, D.xpForLevel("Weapon", K.Skills.MaxLevel)) or nil
	S.publish(player)
	return true
end

]=] },
	{ script = "AdminServer", mark = "-- [ElysiumStats] ", find = "local lastCall = {}\nlocal function invoke(", before = [=[
-- [ElysiumTravel] every named place of the map (TravelService finds them and a safe spot at each)
local function service(name)
	local m = game:GetService("ServerScriptService"):FindFirstChild(name)
	local ok, S = pcall(function() return m and require(m) end)
	return ok and S or nil
end
handlers.Travel = function(player, op, id)
	local T = service("TravelService")
	if not T then return { ok = false, msg = "Travel is not installed." } end
	if op == "list" then return { ok = true, groups = T.list() } end
	local ok, msg = T.go(player, id)
	return { ok = ok, msg = msg }
end -- [ElysiumTravel] end

-- [ElysiumStats] levels are set in the services that own them, so gates, recipes and minigames follow at once
local function setLevel(player, kind, id, level)
	level = math.clamp(math.floor(level), 1, 99)
	local S = service("SkillService")
	if kind == "craft" then
		local hook, C = ServerStorage:FindFirstChild("CraftDebug"), craftConfig()
		if not (hook and C and table.find(C.Skills.Order, id)) then return false end
		return hook:Invoke("level", player, id, level) == level
	elseif not S then return false
	elseif kind == "weapon" then return S.setWeaponXP(player, id, level > 1 and S.D.xpForLevel("Weapon", level) or 0)
	elseif kind == "skill" then return S.setXP(player, id, S.D.xpForLevel(id, level))
	end
	return false
end

-- learns a recipe, hands over what it takes, raises the skill when it is too low and brings you to a station
local function readyCraft(player, minigame, hard)
	local hook = ServerStorage:FindFirstChild("CraftDebug")
	local craft = ReplicatedStorage:FindFirstChild("Craft")
	local R = craft and craft:FindFirstChild("Recipes") and require(craft.Recipes)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (hook and R and root) then return { ok = false, msg = "Crafting is not ready (no character?)." } end
	local pick, best
	for _, rec in ipairs(R.all()) do
		if rec.minigame == minigame and not rec.bulkOnly and not rec.locked then
			local v = R.difficulty(rec, 99) * 1000 + (rec.hits or 0) * 100 + rec.levelReq
			if not hard then v = -v end
			if not best or v > best then pick, best = rec, v end
		end
	end
	local station, dist
	for _, d in ipairs(workspace:GetDescendants()) do
		if pick and d:IsA("ProximityPrompt") and table.find(pick.stations, d:GetAttribute("Station")) and d.Parent and d.Parent:IsA("BasePart") then
			local far = (d.Parent.Position - root.Position).Magnitude
			if not dist or far < dist then station, dist = d.Parent, far end
		end
	end
	if not station then return { ok = false, msg = "No station for it stands in the open world." } end
	local CS, grant = craftService(), ServerStorage:FindFirstChild("RecipeGrant")
	if not (CS and grant) then return { ok = false, msg = "Crafting is not installed." } end
	local need = math.max(pick.levelReq, hard and pick.skill == "Crafting" and 99 or 1)
	if CS.level(player, pick.skill) < need then setLevel(player, "craft", pick.skill, need) end
	if pick.also and CS.level(player, pick.also.skill) < pick.also.level then setLevel(player, "craft", pick.also.skill, pick.also.level) end
	grant:Invoke("learn", player, pick.id, "Admin")
	for id, n in pairs(R.inputs(pick)) do hook:Invoke("give", player, id, n) end
	if dist > 10 then
		local T = service("TravelService")
		if T then T.beside(player, station) end
	end
	return { ok = true, msg = ("%s: open the station and choose %s (%s %d)."):format(hard and "Hard" or "Easy", (ItemData.Items[R.previewId(pick)] or pick).name or pick.id, pick.skill, CS.level(player, pick.skill)) }
end

handlers.Stats = function(player, op, a)
	a = type(a) == "table" and a or {}
	local S, C = service("SkillService"), craftConfig()
	if not (S and S.data(player)) then return { ok = false, msg = "Play a character first." } end
	if op == "set" then
		local level = tonumber(a.level)
		if not level or level ~= level then return { ok = false, msg = "Type a level from 1 to 99." } end
		if type(a.id) ~= "string" or not setLevel(player, a.kind, a.id, level) then return { ok = false, msg = "That can't be set." } end
		return { ok = true, msg = ("%s is level %d."):format(a.id, math.clamp(math.floor(level), 1, 99)) }
	elseif op == "vigor" then
		local hook, n = ServerStorage:FindFirstChild("SetAttributePoints"), tonumber(a.level)
		if not hook or not n or n ~= n then return { ok = false, msg = "That can't be set." } end
		n = math.clamp(math.floor(n), 0, 99)
		return { ok = hook:Invoke(player, "Vigor", n) == true, msg = ("Vigor is %d."):format(n) }
	elseif op == "all" then
		local level = a.max == true and 99 or 1
		for _, id in ipairs(S.K.Skills.Order) do setLevel(player, "skill", id, level) end
		for _, id in ipairs(S.K.Skills.Weapons) do setLevel(player, "skill", id, level) end
		for id in pairs(S.K.Mastery.Class) do setLevel(player, "weapon", id, level) end
		for _, id in ipairs(C and C.Skills.Order or {}) do setLevel(player, "craft", id, level) end
		handlers.Stats(player, "vigor", { level = a.max == true and 99 or 0 })
		return { ok = true, msg = a.max == true and "Every skill is level 99." or "Every skill is level 1, as a new character." }
	elseif op == "craft" then
		return readyCraft(player, a.id, a.hard == true)
	end
	return { ok = false, msg = "Unknown request." }
end -- [ElysiumStats] end

]=] },
	{ script = "AdminClient", mark = "Size = UDim2.new(1, -48, 0, 72) }, window) -- [ElysiumTravel]", find = "Size = UDim2.new(1, -48, 0, 34) }, window)\n", put = "Size = UDim2.new(1, -48, 0, 72) }, window) -- [ElysiumTravel] two rows of tabs\n" },
	{ script = "AdminClient", mark = "FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)", find = "FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)", put = "FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)" },
	{ script = "AdminClient", mark = "UDim2.fromOffset(24, 168), Size = UDim2.new(1, -48, 1, -218)", find = "UDim2.fromOffset(24, 130), Size = UDim2.new(1, -48, 1, -180)", put = "UDim2.fromOffset(24, 168), Size = UDim2.new(1, -48, 1, -218)" },
	{ script = "AdminClient", mark = "-- [ElysiumStats] ", find = "\tshowTab(\"Items\")\n\tbuilt = true\n", before = [=[
	-- [ElysiumTravel] every place TravelService finds on the map is listed here by itself
	local travel = call("Travel", "list")
	if travel and travel.groups then
		local vl = scroller(addTab("Travel", 1), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		for _, group in ipairs(travel.groups) do
			order += 1
			label(string.upper(group.name), 13, C.WineOnSurface, UI.Font.LabelBold, vl, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 24) })
			for _, place in ipairs(group.places) do
				order += 1
				row(vl, place.name, nil, place.note, { { text = "Go", variant = "primary", onClick = function() call("Travel", "go", place.id) end } }, order)
			end
		end
	end -- [ElysiumTravel] end
	-- [ElysiumStats] every skill of SkillConfig and CraftConfig and every weapon of the mastery list is here by itself
	local okStats, skillData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Skills").SkillData) end)
	if okStats then
		local K = skillData.K
		local sl = scroller(addTab("Stats", 2), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		local function nextO() order += 1 return order end
		local function heading(text) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, sl, { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, 24) }) end
		row(sl, "All skills", nil, "SKILLS, WEAPONS, CRAFTS AND VIGOR AT ONCE", {
			{ text = "Back to start", width = 120, onClick = function() call("Stats", "all", { max = false }) end },
			{ text = "All to max", width = 104, variant = "primary", onClick = function() call("Stats", "all", { max = true }) end },
		}, nextO())
		heading("Mini games: brings you to a station with a recipe and what it takes")
		for _, m in ipairs({ { "forge", "Anvil", "SMITHING · HEAT, HAMMER, QUENCH" }, { "jewel", "Jeweller's bench", "SMITHING · FINE HAMMERING" }, { "rhythm", "Workbench", "CRAFTING · RHYTHM, HARDER AS YOUR LEVEL RISES" } }) do
			row(sl, m[2], nil, m[3], {
				{ text = "Easy", width = 70, onClick = function() call("Stats", "craft", { id = m[1] }) end },
				{ text = "Hard", width = 70, variant = "primary", onClick = function() call("Stats", "craft", { id = m[1], hard = true }) end },
			}, nextO())
		end
		local function levelRow(kind, id, name, attr, read)
			local function now() return read(player:GetAttribute(attr) or 0) end
			local box
			local function set(n) call("Stats", "set", { kind = kind, id = id, level = n }) end
			local buttons = {}
			for _, step in ipairs({ -10, -1, 1, 10 }) do
				table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(math.clamp(now() + step, 1, 99)) end })
			end
			local r = row(sl, name, nil, "LEVEL 1 TO 99, TYPE OR STEP", buttons, nextO())
			box = textBox(r, "1", 60, tostring(now()))
			box.AnchorPoint = Vector2.new(1, 0.5)
			box.Position = UDim2.new(1, -228, 0.5, 0)
			box.FocusLost:Connect(function()
				local n = tonumber(box.Text)
				if n and math.floor(n) ~= now() then set(n) end
				box.Text = tostring(now())
			end)
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(now()) end end)
		end
		local function same(v) return math.max(1, v) end
		heading("Skills")
		for _, id in ipairs(K.Skills.Order) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
		local vigor = {}
		for _, n in ipairs({ 0, 25, 50, 99 }) do table.insert(vigor, { text = tostring(n), width = 48, onClick = function() call("Stats", "vigor", { level = n }) end }) end
		row(sl, "Vigor", nil, "CARRY WEIGHT AND BREATH UNDER WATER", vigor, nextO())
		heading("Crafts")
		for _, id in ipairs(K.Skills.Others) do levelRow("craft", id, id, id .. "Level", same) end
		heading("Weapon classes")
		for _, id in ipairs(K.Skills.Weapons) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
		heading("Single weapons")
		local weapons = {}
		for id in pairs(K.Mastery.Class) do table.insert(weapons, id) end
		table.sort(weapons)
		for _, id in ipairs(weapons) do levelRow("weapon", id, (id:gsub("(%l)(%u)", "%1 %2")), "WeaponXP_" .. id, function(xp) return skillData.levelForXp("Weapon", xp) end) end
	end -- [ElysiumStats] end
]=] },
}

local function find(name)
	for _, place in ipairs({ ServerScriptService, PlayerScripts, ReplicatedStorage, game:GetService("StarterPlayer"), game:GetService("StarterGui") }) do
		for _, d in ipairs(place:GetDescendants()) do
			if d:IsA("LuaSourceContainer") and d.Name == name then return d end
		end
	end
	return nil
end
local function count(text, piece)
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, piece, at, true)
		if not a then return n end
		n, at = n + 1, b + 1
	end
end
local function swap(text, from, to)
	local a, b = string.find(text, from, 1, true)
	return string.sub(text, 1, a - 1) .. to .. string.sub(text, b + 1)
end

-- 1. look at everything first
local new, faults, done = {}, {}, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.script)
	if not s then
		table.insert(faults, p.script .. " is not in this place")
	else
		local text = new[s] or string.gsub(s.Source, "\r", "")
		local put = p.put or (p.before .. p.find)
		if UNDO then
			if count(text, put) == 1 then text = swap(text, put, p.find) done += 1 end
		elseif count(text, p.mark) == 0 then
			local n = count(text, p.find)
			if n == 1 then
				text = swap(text, p.find, put)
				done += 1
			else
				table.insert(faults, ("%s: this line stands %d times instead of once: %s"):format(p.script, n, string.sub(p.find, 1, 60)))
			end
		end
		new[s] = text
	end
end
local skills = ReplicatedStorage:FindFirstChild("Skills")
local config = skills and skills:FindFirstChild("SkillConfig")
if not UNDO and not (config and string.find(config.Source, "Mastery", 1, true)) then
	table.insert(faults, "SkillConfig has no weapon mastery: install the skills first")
end
if #faults > 0 then
	error("[PlaytestTools] nothing changed:\n" .. table.concat(faults, "\n"), 0)
end

-- 2. change
for s, text in pairs(new) do
	if s.Source ~= text then s.Source = text end
end
for _, m in ipairs(MODULES) do
	local s = m.parent:FindFirstChild(m.name)
	if UNDO then
		if s then s.Parent = nil end
	else
		s = s or Instance.new(m.class)
		s.Name, s.Source = m.name, m.source
		s.Parent = m.parent
	end
end

-- 3. The vineyard rows near Vessina carry their own dark greens in the mesh, so the part colour on top of them must be light.
local vines = 0
local map = workspace:FindFirstChild("ElysiumMap")
for _, d in ipairs(map and map:GetDescendants() or {}) do
	if d.Name == "VineRow2" and d:IsA("MeshPart") then
		local was = d:GetAttribute("VineWas")
		if UNDO and was then
			d.Color = was
			d:SetAttribute("VineWas", nil)
			vines += 1
		elseif not UNDO and not was then
			d:SetAttribute("VineWas", d.Color)
			d.Color = if d.Color.G > d.Color.R then Color3.fromRGB(255, 255, 225) else Color3.fromRGB(255, 222, 205)
			vines += 1
		end
	end
end
print(("[PlaytestTools] %s: %d changes in scripts, %d vine rows"):format(UNDO and "taken out" or "installed", done, vines))
