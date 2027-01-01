--!strict
-- Purpose: Amaria's corrupted in the world: five places, one person each, one stage a night. Shows them while somebody is near, lets I and II greet, leaves the patch that must be burned.
-- Dependencies: AmariaLife (numbers, items, rules), CreatureMinds.Hunter and the World CreatureService hands over, WorldTime, LootService, ReputationService, the hooks TakeItem and CountItem, InventoryRemote (notices), map markers.
-- Public: start(world, hunter), by CreatureMinds; state() for tests; ServerStorage.AmariaPlaces:Invoke(action, player?) -> { ok, msg } for the F2 menu.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local LIFE = require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any
local CFG = LIFE.CFG
local GREET, PATCH = CFG.Greet, CFG.Patch

local AmariaPlaces = {}
local World: any, Hunter: any, Time: any = nil, nil, nil
local homes: { [string]: any } = {} -- by wish: { place, at, turn, state, beast, stage (the beast's), health, ground, sign, room (where its signs stand), set (those signs), tried (during F2's night: changes before your eyes) }
local running = false

---------------------------------------------------------------------------
-- What it needs of others. Each may be missing in a test place; then only that part stays out.
---------------------------------------------------------------------------
local function service(name: string): any
	local found = script.Parent:FindFirstChild(name)
	if not found then return nil end
	local ok, made = pcall(require, found)
	return if ok then made else nil
end

local function hook(name: string, ...: any): any
	local found = ServerStorage:FindFirstChild(name)
	return if found and found:IsA("BindableFunction") then found:Invoke(...) else nil
end

local function tell(player: Player?, text: string)
	local remote = ReplicatedStorage:FindFirstChild("InventoryRemote")
	if not (remote and remote:IsA("RemoteEvent")) then return end
	if player then remote:FireClient(player, "Notice", text) else remote:FireAllClients("Notice", text) end
end

local function standing(player: Player, faction: string, amount: number)
	local reputation = service("ReputationService")
	if reputation then reputation.add(player, faction, amount) end
end

local function marker(name: string): CFrame?
	local map = workspace:FindFirstChild("ElysiumMap")
	local places = map and map:FindFirstChild("Locations")
	local found = places and places:FindFirstChild(name)
	return if found and (found:IsA("BasePart") or found:IsA("Model")) then found:GetPivot() else nil
end

local function near(player: Player, at: Vector3, within: number): boolean
	local root = World.fair(player.Character)
	return root ~= nil and (root.Position - at).Magnitude <= within
end

---------------------------------------------------------------------------
-- Spots: an invisible part that carries a prompt and tells clients what to draw (AmariaPatches)
---------------------------------------------------------------------------
local function spot(name: string, at: Vector3, tag: string?, radius: number?): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = name, Vector3.new(1, 1, 1), 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	part:SetAttribute("Radius", radius)
	part.Parent = workspace
	if tag then CollectionService:AddTag(part, tag) end
	return part
end

local function prompt(part: Part, title: string, action: string, hold: number, reach: number, done: (Player) -> ()): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ObjectText, p.ActionText, p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight = title, action, hold, reach, false
	p.Triggered:Connect(function(player: Player)
		if near(player, part.Position, reach + 4) then done(player) end -- 4: for what lag moves somebody
	end)
	p.Parent = part
	return p
end

local function burn(home: any, player: Player)
	local part = home.ground
	if not part or not LIFE.burned(home.state) then return end
	home.ground = nil
	part:ClearAllChildren()
	part:SetAttribute("BurnAt", workspace:GetServerTimeNow())
	task.delay(PATCH.Burn + 1, function() part:Destroy() end)
	standing(player, CFG.Inquisition.faction, CFG.Standing.Burned)
	tell(player, "The lines burn without smoke. The ground is only ground again.")
end

local function layPatch(home: any, at: Vector3)
	if home.ground then home.ground:Destroy() end
	local part = spot("AmariaPatch", at, "AmariaPatch", PATCH.Radius)
	home.ground = part
	prompt(part, "Wine-red lines", "Burn", PATCH.Hold, PATCH.Reach, function(player) burn(home, player) end)
end

local function stay(home: any, player: Player)
	if not LIFE.saved(home.state) then return end
	standing(player, home.place.family, CFG.Standing.Saved)
	tell(player, "You sat and listened for a while. In the morning the lines at the door are gone.")
	AmariaPlaces.look(home)
end

-- The lines at their door, from the first wish on, and the way in for who wants to help.
local function sign(home: any)
	local s = home.state
	local wanted = s.wish or s.stage > 0
	if home.sign and (not wanted or home.signWish ~= s.wish) then
		home.sign:Destroy()
		home.sign = nil
	end
	if home.sign or not wanted then return end
	home.sign, home.signWish = spot("AmariaSign", home.at, "AmariaPatch", CFG.Sign.Radius), s.wish
	if s.wish then
		prompt(home.sign, home.place.signs, "Stay a while", CFG.Stay.Hold, CFG.Stay.Reach, function(player) stay(home, player) end)
	end
end

-- What has changed inside the house (ServerStorage.AmariaSigns, filed by install_amaria_signs): there from the first wish on, set up and cleared only while nobody is in the room.
local function room(home: any)
	local s = home.state
	local wanted = s.wish or s.stage > 0
	if not home.room or wanted == (home.set ~= nil) then return end
	local _, far = World.nearest(home.room.Position, CFG.Room.Unseen)
	if far < CFG.Room.Unseen and not home.tried then return end
	if home.set then
		home.set:Destroy()
		home.set = nil
		return
	end
	local kept = ServerStorage:FindFirstChild("AmariaSigns")
	local set = kept and kept:FindFirstChild(home.place.id)
	if not set then return end
	home.set = set:Clone()
	home.set:PivotTo(home.room)
	home.set.Parent = workspace
end

---------------------------------------------------------------------------
-- What I and II do before they strike; III and IV are the Hunter's from the start
---------------------------------------------------------------------------
local Greeter: any = nil -- the Hunter's table with its own think, made in start

local function rouse(b: any, now: number)
	b.own.roused, b.own.closeSince, b.calm, b.own.calmAt = true, nil, false, now + GREET.Forgive
end

local function greet(b: any, now: number)
	local own = b.own
	if own.greets == nil then own.greets, own.wholeAt = true, b.hum.Health end
	if own.roused then
		if b.prey then own.calmAt = now + GREET.Forgive elseif now >= own.calmAt and b.mode == "roam" then own.roused, own.wholeAt = false, b.hum.Health end
		Hunter.think(b, now)
		return
	end
	if b.hum.Health < own.wholeAt then
		rouse(b, now)
		Hunter.think(b, now)
		return
	end
	b.calm = true
	local char, far = World.nearest(b.root.Position, GREET.See)
	if not char then
		own.closeSince = nil
		Hunter.think(b, now)
		return
	end
	local state = char:GetAttribute("CombatState")
	if far <= GREET.Close then own.closeSince = own.closeSince or now else own.closeSince = nil end
	if state == "windup" or state == "active" or own.closeSince and now - own.closeSince >= GREET.Patience then
		rouse(b, now)
	else -- it stands and looks at who has come
		own.goal = nil
		if b.mode ~= "roam" then World.show(b, "roam") end
		World.halt(b)
		World.face(b, (World.fair(char) :: BasePart).Position)
	end
end

local function fell(home: any, b: any)
	home.beast, home.health = nil, nil
	local stage, at = home.stage, World.origin(b).Position -- the one that fell, should its next stage be due already
	LIFE.fallen(home.state)
	local loot = service("LootService")
	if loot then loot.spawn(at, LIFE.drops(home.place.id, stage, math.random), b.def.name, "Drop") end
	layPatch(home, at)
	sign(home)
end

---------------------------------------------------------------------------
-- Who stands where
---------------------------------------------------------------------------
local function putAway(home: any)
	local b = home.beast
	if not b then return end
	home.beast, home.health = nil, b.hum.Health / b.hum.MaxHealth
	b.model:Destroy()
end

local function fighting(home: any): boolean
	local b = home.beast
	return b ~= nil and b.prey ~= nil
end

function AmariaPlaces.look(home: any)
	local stage = home.state.stage
	local b = home.beast
	if b and not b.model.Parent then home.beast, b = nil, nil end -- cleared from F2
	local _, far = World.nearest(if b then b.root.Position else home.at, CFG.Far)
	local out = LIFE.out(home.place, stage, Time.clock())
	local unseen = far > CFG.Unseen or home.tried -- nobody watches it turn into something else
	if b and not fighting(home) and unseen and (home.stage ~= stage or far >= CFG.Far or not out) then
		putAway(home)
		b = nil
	end
	sign(home)
	room(home)
	if b or not out or not unseen or far > CFG.Near then return end
	local made = World.bear(LIFE.kindOf(home.place.id, stage), CFrame.new(home.at) * home.turn)
	if not made then return end -- too many creatures already: the next look tries again
	if home.stage ~= stage then home.health = nil end
	if stage <= GREET.Upto then made.mind, made.calm = Greeter, true end
	made.hum.Died:Connect(function() -- goes with the model
		if home.beast == made then fell(home, made) end
	end)
	if home.health then made.hum.Health = made.hum.MaxHealth * home.health end
	home.beast, home.stage = made, stage
end

local function nightFalls()
	for _, home in homes do
		if fighting(home) then continue end -- nobody moves up a stage during a fight
		local was = home.state.patch
		local change = LIFE.night(home.state, math.random)
		if was and not home.state.patch and home.ground then
			home.ground:Destroy()
			home.ground = nil
		end
		if change == "last" then tell(nil, ("The birds have gone quiet. %s."):format(home.place.name)) end
		AmariaPlaces.look(home)
	end
end

local function settle(place: any, at: CFrame, inside: CFrame?)
	local old = homes[place.id]
	if old then
		putAway(old)
		for _, key in { "ground", "sign", "door", "set" } do
			if old[key] then old[key]:Destroy() end
		end
	end
	local look = at.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local home: any = { place = place, at = World.ground(at.Position, 6) or at.Position, turn = CFrame.Angles(0, yaw, 0), state = LIFE.new(), room = inside }
	homes[place.id] = home
	home.door = spot("AmariaDoor", home.at + CFrame.Angles(0, yaw, 0).LookVector * -6)
	prompt(home.door, "The family", "Return a keepsake", 1, 7, function(player)
		local id = LIFE.Keepsake[place.id]
		if (hook("TakeItem", player, id, 1) or 0) < 1 then return tell(player, "You have nothing of theirs.") end
		standing(player, place.family, CFG.Standing.Returned)
		tell(player, "It is taken from your hand, and nobody says anything for a while.")
	end)
end

local function inquisition()
	local at = marker(CFG.Inquisition.marker)
	if not at then return end
	prompt(spot("AmariaBurnBox", at.Position), "The Inquisition", "Hand in a keepsake", 1, 7, function(player)
		for _, id in LIFE.Keepsake do
			if (hook("TakeItem", player, id, 1) or 0) < 1 then continue end
			standing(player, CFG.Inquisition.faction, CFG.Standing.HandedIn)
			return tell(player, "It goes into the fire, and the name of the place into the book.")
		end
		tell(player, "You have nothing that needs burning.")
	end)
end

local function run()
	if running then return end
	running = true
	task.spawn(function()
		while next(homes) do
			for _, home in homes do AmariaPlaces.look(home) end
			task.wait(CFG.EverySeconds)
		end
		running = false
	end)
end

---------------------------------------------------------------------------
-- For tests and the F2 menu
---------------------------------------------------------------------------
function AmariaPlaces.state(): { [string]: any }
	return homes
end

local function report(): string
	local lines = {}
	for _, place in LIFE.Places do
		local home = homes[place.id]
		local s = home and home.state
		table.insert(lines, place.id .. ": " .. (if not s then "no marker in this map" elseif s.stage > 0 then "stage " .. s.stage elseif s.wish then "somebody wishes" elseif s.patch then "fallen, ground not burned" else "nobody"))
	end
	return table.concat(lines, " · ")
end

local function admin(action: string, player: Player?): { ok: boolean, msg: string }
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local what, id = string.match(action, "^(%a+):?(%a*)$")
	if what == "state" then return { ok = true, msg = report() } end
	if what == "night" then
		for _, home in homes do home.tried = true end
		nightFalls()
		for _, home in homes do home.tried = nil end
		return { ok = true, msg = "A night has passed. " .. report() }
	end
	if not (root and root:IsA("BasePart")) then return { ok = false, msg = "You have no character." } end
	for _, place in LIFE.Places do
		if place.id ~= id then continue end
		if what == "here" then
			local beside = root.CFrame * CFrame.new(14, 0, -18) -- the room's things stand there, their front to you
			settle(place, root.CFrame * CFrame.new(0, 0, -30), CFrame.new(World.ground(beside.Position, 6) or beside.Position) * CFrame.Angles(0, math.atan2(root.CFrame.LookVector.X, root.CFrame.LookVector.Z), 0))
			homes[id].state.wish, homes[id].tried = true, true
			run()
			AmariaPlaces.look(homes[id])
			homes[id].tried = nil
			return { ok = true, msg = "Somebody wishes, 30 studs ahead of you. Use 'a night passes' to go on." }
		elseif what == "go" then
			local home = homes[id]
			if not home then return { ok = false, msg = "This map has no marker " .. place.marker .. " yet. Use 'here'." } end
			root.CFrame = CFrame.lookAt(home.at + Vector3.new(0, 4, 24), home.at + Vector3.new(0, 4, 0))
			return { ok = true, msg = place.name }
		end
	end
	return { ok = false, msg = "Unknown request." }
end

function AmariaPlaces.start(world: any, hunter: any)
	World, Hunter = world, hunter
	Greeter = table.clone(hunter)
	Greeter.think = greet
	Time = require(ReplicatedStorage:WaitForChild("WorldTime"))
	local found = Instance.new("BindableFunction")
	found.Name, found.OnInvoke, found.Parent = "AmariaPlaces", admin, ServerStorage
	Time.on("NightStarted", nightFalls)
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("CraftReady") do ReplicatedStorage:GetAttributeChangedSignal("CraftReady"):Wait() end -- the map stands
		for _, place in LIFE.Places do
			local at = marker(place.marker)
			if at then settle(place, at, marker(place.marker .. ".room")) end
		end
		inquisition()
		run()
	end)
end

return AmariaPlaces
