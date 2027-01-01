-- Elysium: AmariaLife installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[AmariaLifeInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.AmariaLife', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: where Amaria's corrupted live, how somebody slips one stage a night, what they leave behind: every number and item of it, and the rules that need no world.
-- Dependencies: none. ItemData merges Items (so the pack, F2 Give and GiveItem know them); AmariaPlaces (server) and AmariaPatches (client) read the rest.
-- Public: CFG, Places, Items, new(), night(state, roll), fallen(state), saved(state), burned(state), out(place, stage, clock), drops(id, stage, roll), kindOf(id, stage).
local AmariaLife = {}

export type State = {
	stage: number, -- 0: nobody, or somebody who only wishes (wish)
	wish: boolean,
	honest: boolean, -- lived openly: stops at II
	rest: number, -- nights until the next one may begin to wish
	patch: boolean, -- the lines of the last one still lie there
}
export type Place = { id: string, marker: string, name: string, family: string, night: { number }, signs: string }

AmariaLife.CFG = {
	Most = 4, -- the last stage
	Honest = 0.5, -- how many of them lived openly and stop at II
	Honest2 = 0.25, -- chance each night that one who stopped at II finds peace by themselves
	Rest = { Fallen = 2, Saved = 3 }, -- nights a place stays quiet
	Near = 220, Far = 300, -- studs: it stands there only while somebody is this near; beyond Far it is put away
	Unseen = 90, -- studs: it changes its stage, goes home and comes out only while nobody is this near
	EverySeconds = 2, -- how often the places look who is near
	Night = { 18, 6 }, -- III leaves its home only now, where its place says so
	-- I and II greet: they turn to you, and strike only if struck, if somebody strikes beside them, or if you stay close
	Greet = { Upto = 2, See = 16, Close = 7, Patience = 4, Forgive = 20 },
	-- what is left lying there, to be burned
	Patch = { Radius = 4.6, Gap = 1.5, Wide = 0.17, Edge = 0.30, Burn = 3.5, Hold = 2.5, Reach = 10, Draw = 120, Wine = Color3.fromHex("#3A0816"), Linen = Color3.fromHex("#CFC4B2"), Ash = Color3.fromHex("#4A4540") },
	-- on the cloak of whoever carries a wish: threads at these heights of the sheet (0 shoulders, 1 hem), how many by quality level, aslant, from where to where across; Rim and Linen where the cloth is dark (Dark: how bright) or red (Red: how much redder than green and blue)
	Cloak = { Kinds = { "Cape", "FoldedCape", "TornCape", "ScarfCape" }, Lines = { [0] = 3, 4, 4, 4 }, First = 0.26, Last = 0.86, Slant = 0.22, Ends = { { 0.07, 0.93 }, { 0.07, 0.64 }, { 0.10, 0.93 }, { 0.38, 0.93 } },
		Wide = 0.024, Thick = 0.02, Over = 0.045, Gather = 0.10, Spread = 0.38, Crease = 0.016, Fold = 0.28, Rim = 0.008, Dark = 0.36, Red = 0.22, BackLines = 3, BackEnds = { { -0.72, 0.72 }, { -0.72, 0.30 }, { -0.40, 0.72 } }, OverBack = 0.012, MostArmour = 0.45, Draw = 90, Look = 0.5,
		Wine = Color3.fromHex("#3A0816"), Linen = Color3.fromHex("#CFC4B2") },
	Sign = { Radius = 2.6 }, -- the same lines at their door, from the wish on; they cannot be burned
	Room = { Unseen = 60 }, -- what has changed inside the house: a marker of its own (the place's name with ".room": on the floor, its front to whoever comes in); set up and cleared while nobody is this near
	Stay = { Hold = 6, Reach = 8 }, -- "Stay a while": what saves somebody who only wishes
	Coins = { 3, 6, 10, 18 }, -- Path Coins by stage
	Keepsake = { 0, 0.35, 1, 1 }, Cloth = { 0, 0, 1, 2 }, Wish = { 0, 0, 0, 1 },
	Standing = { Saved = 30, Burned = 10, Returned = 40, HandedIn = 40 }, -- with the family's people, or the Inquisition
	Inquisition = { faction = "inquisition", marker = "amaria.inquisition" },
}
local CFG = AmariaLife.CFG

-- A place counts once the map has its marker (workspace.ElysiumMap.Locations). Never on the golden road, in a safe camp, or between Lumengard and the Wall.
AmariaLife.Places = {
	{ id = "Back", marker = "amaria.back", name = "Hearthholm, the lane by the graveyard", family = "hearthholm", night = { 3 }, signs = "The table inside is laid for two." },
	{ id = "Held", marker = "amaria.held", name = "Hearthholm, under the sealed keep", family = "hearthholm", night = {}, signs = "It is warm at this door, and there is morning light in the shutter." },
	{ id = "Seen", marker = "amaria.seen", name = "Aurumvale, the wards far from the golden road", family = "mafia", night = { 3 }, signs = "Every chair has been turned to face one spot." },
	{ id = "Known", marker = "amaria.known", name = "Lumengard, by the Inquisition's watch houses", family = "asthopholean", night = {}, signs = "Every drawer and every shutter stands open." },
	{ id = "Rest", marker = "amaria.rest", name = "Lumengard, the clerics' sleeping hall", family = "asthopholean", night = { 3 }, signs = "Every candle here has burned down, and nobody has slept." },
} :: { Place }

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local KEEPSAKE = { Back = "SecondBowl", Held = "MittensOnACord", Seen = "BlankMirror", Known = "NamedButton", Rest = "CandleEnd" }
local WISH = { Back = "WishBack", Held = "WishHeld", Seen = "WishSeen", Known = "WishKnown", Rest = "WishRest" }
AmariaLife.Keepsake, AmariaLife.Wish = KEEPSAKE, WISH

local function keepsake(name: string, icon: string, colour: string, of: string, desc: string): any
	return { name = name, kind = "material", rarity = "uncommon", stack = 1, weight = 0.3, icon = icon, iconColor = hex(colour), caption = "Keepsake", keepsakeOf = of, desc = desc }
end
local function wish(name: string, of: string, desc: string): any
	return { name = name, kind = "material", rarity = "legendary", stack = 1, weight = 0, icon = "charm", iconColor = hex("#5B1028"), caption = "Wish", wishOf = of, desc = desc }
end
AmariaLife.Items = {
	SecondBowl = keepsake("The Second Bowl", "loaf", "#A9825E", "Back", "Never chipped, never used, washed every day. Somebody in Hearthholm would know whose it was."),
	MittensOnACord = keepsake("Mittens on a Cord", "roll", "#8E7B6A", "Held", "Two mittens on one cord, so that neither could be lost without the other."),
	BlankMirror = keepsake("Blank Hand Mirror", "coin", "#B9B2A6", "Seen", "Held up so often that the silver has worn away. It shows whoever looks nothing at all."),
	NamedButton = keepsake("Coat Button", "coin", "#6E5A44", "Known", "Plain horn. On the inside, where nobody would ever have looked, there is a name."),
	CandleEnd = keepsake("Candle End", "horn", "#CDBD9A", "Rest", "It was set beside a bed every evening. The wick is still white."),
	LinedCloth = {
		name = "Lined Cloth", kind = "material", rarity = "rare", stack = 10, weight = 0.4, icon = "roll", iconColor = hex("#D9CDB8"), caption = "Material",
		desc = "Linen with dark red lines in it, straight and evenly spaced. They are not dyed, not woven, and they do not wash out.",
	},
	WishBack = wish("To Have Her Back", "Back", "It weighs nothing. Whoever carries it lays a second place at the table without noticing."),
	WishHeld = wish("To Be Held", "Held", "It weighs nothing, and it is warm."),
	WishSeen = wish("To Be Seen", "Seen", "It weighs nothing. Strangers look up as you pass."),
	WishKnown = wish("To Be Known", "Known", "It weighs nothing. You catch yourself about to say something you never told anybody."),
	WishRest = wish("To Rest", "Rest", "It weighs nothing. Your shadow is a little slower than you are."),
} :: { [string]: any }

function AmariaLife.kindOf(id: string, stage: number): string
	return "Amaria" .. id .. stage
end

function AmariaLife.new(): State
	return { stage = 0, wish = false, honest = false, rest = 0, patch = false }
end

-- One night has passed over a place, and nobody was fighting there. Returns what changed, nil if nothing did.
function AmariaLife.night(s: State, roll: () -> number): string?
	if s.stage == 0 and not s.wish then
		if s.rest > 0 then
			s.rest -= 1
			return nil
		end
		s.honest = roll() < CFG.Honest
		if s.patch then -- nobody burned the ground: the next one begins one stage further
			s.patch, s.stage = false, 1
			return "stage"
		end
		s.wish = true
		return "wish"
	elseif s.wish then
		s.wish, s.stage = false, 1
		return "stage"
	elseif s.stage == 2 and s.honest then
		if roll() >= CFG.Honest2 then return nil end
		s.stage, s.rest = 0, CFG.Rest.Saved
		return "peace"
	elseif s.stage < CFG.Most then
		s.stage += 1
		return if s.stage == CFG.Most then "last" else "stage"
	end
	return nil
end

function AmariaLife.fallen(s: State)
	s.stage, s.wish, s.rest, s.patch = 0, false, CFG.Rest.Fallen, true
end

function AmariaLife.saved(s: State): boolean
	if not s.wish then return false end
	s.wish, s.rest = false, CFG.Rest.Saved
	return true
end

function AmariaLife.burned(s: State): boolean
	if not s.patch then return false end
	s.patch = false
	return true
end

-- Is it to be met at this hour? Some leave their home only at night in stage III.
function AmariaLife.out(place: Place, stage: number, clock: number): boolean
	if stage < 1 then return false end
	if not table.find(place.night, stage) then return true end
	return clock >= CFG.Night[1] or clock < CFG.Night[2]
end

-- Only what the person owned, never anything of the body.
function AmariaLife.drops(id: string, stage: number, roll: () -> number): { { id: string, count: number } }
	local list = { { id = "PathCoin", count = CFG.Coins[stage] } }
	if roll() < CFG.Keepsake[stage] then table.insert(list, { id = KEEPSAKE[id], count = 1 }) end
	if CFG.Cloth[stage] > 0 then table.insert(list, { id = "LinedCloth", count = CFG.Cloth[stage] }) end
	if CFG.Wish[stage] > 0 then table.insert(list, { id = WISH[id], count = 1 }) end
	return list
end

return AmariaLife
]=] })
table.insert(NEW, { path = 'ServerScriptService.AmariaPlaces', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AmariaPatches', class = 'LocalScript', source = [=[
--!strict
-- Purpose: draws the still wine-red lines on the ground where one of Amaria's corrupted fell, or at their door, and lets them burn away. Looks only.
-- Dependencies: AmariaLife (sizes, colours), ObjectPool, QualityService, the tag AmariaPatch with the attributes AmariaPlaces sets (Radius, BurnAt).
-- Public: none. The same spot looks the same to everybody: every length follows from where it lies.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CFG = (require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any).CFG.Patch
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local LOOK = 0.5 -- seconds between two looks at which spots are near
local PIECE = 2.3 -- studs: a line follows the ground in pieces this long
local LOW, HIGH = 0.03, 0.06 -- studs over the ground: the pale edge, and the line on it
local HAIR = { [0] = false, true, true, true } -- per quality level: with the pale edge, or the line alone

type Stroke = { part: BasePart, along: number, long: number, colour: Color3, cf: CFrame }
type Spot = { part: BasePart, strokes: { Stroke }?, burnt: boolean }
local spots: { [Instance]: Spot } = {}
local rays = RaycastParams.new()
rays.FilterType, rays.IgnoreWater = Enum.RaycastFilterType.Exclude, true

local pool = POOL.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Material = "AmariaLine", true, Enum.Material.Fabric
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end, 240)

local function clear(spot: Spot)
	for _, stroke in spot.strokes or {} do pool:give(stroke.part) end
	spot.strokes = nil
end

local function ground(at: Vector3): Vector3?
	local hit = workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rays)
	return hit and hit.Position
end

local function stroke(spot: Spot, from: Vector3, to: Vector3, wide: number, over: number, colour: Color3, along: number)
	local part = pool:take() :: BasePart
	local long = (to - from).Magnitude
	part.Size, part.Color = Vector3.new(wide, 0.02, long + 0.04), colour
	part.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, over, 0)
	part.Parent = workspace
	table.insert(spot.strokes :: { Stroke }, { part = part, along = along, long = long, colour = colour, cf = part.CFrame })
end

-- Straight lines beside each other, each one a little shorter or longer than the round they fill.
local function draw(spot: Spot)
	local at, radius = spot.part.Position, (spot.part:GetAttribute("Radius") :: number?) or CFG.Radius
	local chance = Random.new(math.floor(at.X * 7 + at.Z * 13))
	local yaw = CFrame.new(at) * CFrame.Angles(0, chance:NextNumber(0, math.pi), 0)
	local hair = HAIR[QualityService.GetLevel()]
	local ignore: { Instance } = {}
	for _, name in { "Creatures", "Loot" } do
		local folder = workspace:FindFirstChild(name)
		if folder then table.insert(ignore, folder) end
	end
	rays.FilterDescendantsInstances = ignore
	spot.strokes = {}
	local most = math.floor(radius / CFG.Gap)
	for line = -most, most do
		local x = line * CFG.Gap
		local half = math.sqrt(math.max(radius * radius - x * x, 1))
		local z0, z1 = -half * chance:NextNumber(0.72, 1.06), half * chance:NextNumber(0.72, 1.06)
		local count = math.max(1, math.ceil((z1 - z0) / PIECE))
		local last: Vector3? = nil
		for i = 0, count do
			local z = z0 + (z1 - z0) * i / count
			local here = ground(yaw * Vector3.new(x, 0, z))
			if last and here and math.abs(here.Y - last.Y) < 1.5 then -- over an edge the line breaks off
				local along = (z / radius + 1) / 2
				if hair then stroke(spot, last, here, CFG.Edge, LOW, CFG.Linen, along) end
				stroke(spot, last, here, CFG.Wide, HIGH, CFG.Wine, along)
			end
			last = here
		end
	end
	if #(spot.strokes :: { Stroke }) == 0 then spot.strokes = nil end -- its ground has not streamed in: again at the next look
end

-- They go like a thread on the embers: each piece turns to ash, thins out and is gone, from one side to the other.
local function burning(spot: Spot, seconds: number)
	local all = (seconds / CFG.Burn)
	for _, s in spot.strokes or {} do
		local t = math.clamp((all - s.along * 0.6) / 0.4, 0, 1)
		s.part.Color = s.colour:Lerp(CFG.Ash, math.min(t * 2, 1))
		s.part.Size = Vector3.new(math.max(s.part.Size.X * (if t > 0.5 then 0.9 else 1), 0.01), 0.02, s.long * (1 - t) + 0.01)
	end
	if all >= 1 then
		clear(spot)
		spot.burnt = true
	end
end

local function add(inst: Instance)
	if inst:IsA("BasePart") and not spots[inst] then spots[inst] = { part = inst, burnt = false } end
end

CollectionService:GetInstanceAddedSignal("AmariaPatch"):Connect(add)
CollectionService:GetInstanceRemovedSignal("AmariaPatch"):Connect(function(inst)
	local spot = spots[inst]
	if spot then clear(spot) end
	spots[inst] = nil
end)
for _, inst in CollectionService:GetTagged("AmariaPatch") do add(inst) end

local waited = 0
RunService.Heartbeat:Connect(function(dt: number)
	waited += dt
	local look = waited >= LOOK
	if look then waited = 0 end
	local camera = workspace.CurrentCamera
	for _, spot in spots do
		local burnAt = spot.part:GetAttribute("BurnAt") :: number?
		if burnAt and spot.strokes then burning(spot, workspace:GetServerTimeNow() - burnAt) end
		if not look or spot.burnt or not camera then continue end
		local far = (spot.part.Position - camera.CFrame.Position).Magnitude
		if spot.strokes and far > CFG.Draw * 1.1 then clear(spot) elseif not spot.strokes and not burnAt and far < CFG.Draw then draw(spot) end
	end
end)
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AmariaCloak', class = 'LocalScript', source = [=[
--!strict
-- Purpose: whoever carries one of Amaria's wishes has her still wine-red threads drawn through their cloak, for everybody to see; without a cloak on the back of what they wear. Looks only. Off until the workspace attribute AmariaCloak is true.
-- Dependencies: AmariaLife (CFG.Cloak), the character's player attribute AmariaWish (GameServer sets it as the pack changes), ClothSim.After (the cloth of this frame is laid), ObjectPool, QualityService.
-- Public: none. The lines lie on the cloth and go with every fold; they never move by themselves, glow or vibrate (that is a player's strike).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CFG = (require(ReplicatedStorage:WaitForChild("AmariaLife")) :: any).CFG.Cloak
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

type Worn = { char: Model, cloth: BasePart?, grid: { { Bone } }?, back: BasePart?, deep: number, parts: { BasePart }, tones: { Color3 }, side: number, n: number, rim: boolean, fold: Color3, fine: boolean }
local worn: { [Player]: Worn } = {}
local parts: { BasePart }, frames: { CFrame } = {}, {}

local pool = POOL.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Material, p.Color = "AmariaCloakLine", true, Enum.Material.Fabric, CFG.Wine
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end, 96)

local function clear(player: Player)
	local w = worn[player]
	if not w then return end
	worn[player] = nil
	for _, part in w.parts do pool:give(part) end
end

-- The cloak's points, row by row from the shoulders down, as ClothSim moves them.
local function gridOf(cloth: BasePart): { { Bone } }?
	local grid: { { Bone } } = {}
	for _, bone in cloth:GetDescendants() do
		if not bone:IsA("Bone") then continue end
		local c, r = string.match(bone.Name, "^C(%d+)_(%d+)$")
		if c and r then
			local row = tonumber(r) :: number
			grid[row] = grid[row] or {}
			grid[row][tonumber(c) :: number] = bone
		end
	end
	return if #grid >= 2 and #grid[1] >= 2 then grid else nil
end

local function cloakOf(char: Model): BasePart?
	for _, kind in CFG.Kinds do
		for _, cloth in CollectionService:GetTagged("ElysiumCloth") do
			if cloth:IsA("BasePart") and cloth:GetAttribute("ClothKind") == kind and cloth:IsDescendantOf(char) then return cloth end
		end
	end
	return nil
end

-- How far the armour on their back stands out behind the middle of the chest.
local function depthOf(char: Model, chest: BasePart): number
	local deep = chest.Size.Z / 2
	local armour = char:FindFirstChild("ElysiumArmor")
	for _, piece in if armour then armour:GetDescendants() else {} do
		if piece:IsA("BasePart") and piece:GetAttribute("BodyPart") == "UpperTorso" then
			deep = math.max(deep, math.min(chest.CFrame:PointToObjectSpace(piece.Position).Z + piece.Size.Z / 2, chest.Size.Z / 2 + CFG.MostArmour))
		end
	end
	return deep
end

-- A pale hair of linen under the thread wherever the cloth is red or dark; without a cloak always, for a shirt's colour is in its picture.
local function colourOf(cloth: BasePart): Color3
	local surface = cloth:FindFirstChildOfClass("SurfaceAppearance")
	return if surface then surface.Color else cloth.Color
end
local function needsRim(c: Color3): boolean
	return 0.3 * c.R + 0.59 * c.G + 0.11 * c.B < CFG.Dark or c.R - math.max(c.G, c.B) > CFG.Red
end

local function wear(player: Player, char: Model)
	local cloth = cloakOf(char)
	local chest = char:FindFirstChild("UpperTorso")
	local was = worn[player]
	if was and was.char == char and was.cloth == cloth then return end
	clear(player)
	if not (chest and chest:IsA("BasePart")) then return end
	local colour = if cloth then colourOf(cloth) else CFG.Wine
	worn[player] = { char = char, cloth = cloth, grid = if cloth then gridOf(cloth) else nil, back = chest, deep = depthOf(char, chest), parts = {}, tones = {}, side = 0, n = 0,
		rim = cloth == nil or needsRim(colour), fold = if cloth then colour:Lerp(Color3.new(), CFG.Fold) else CFG.Wine, fine = true }
end

local function put(w: Worn, a: Vector3, b: Vector3, out: Vector3, wide: number, thick: number, colour: Color3)
	w.n += 1
	local part = w.parts[w.n]
	local long = (b - a).Magnitude
	if not part then
		part = pool:take() :: BasePart
		part.Parent = workspace
		w.parts[w.n] = part
	end
	if w.tones[w.n] ~= colour then part.Color, w.tones[w.n] = colour, colour end
	if math.abs(part.Size.Z - long) > 0.02 or math.abs(part.Size.X - wide) > 0.002 then part.Size = Vector3.new(wide, thick, long) end -- cloth hardly stretches: its size is set once in a while only
	table.insert(parts, part)
	table.insert(frames, CFrame.lookAt((a + b) / 2, b, out))
end

-- One stretch of a thread, and the pale hair along its upper side.
local function thread(w: Worn, a: Vector3, b: Vector3, out: Vector3)
	put(w, a, b + (b - a).Unit * 0.01, out, CFG.Wide, CFG.Thick, CFG.Wine)
	if not w.rim then return end
	local aside = out:Cross(b - a).Unit * CFG.Rim / 2
	if aside.Y < 0 then aside = -aside end
	aside -= out * 0.006
	put(w, a + aside, b + aside, out, CFG.Wide + CFG.Rim, CFG.Thick, CFG.Linen)
end

-- Where the thread goes in or comes out it pulls at the cloth: two short creases that spread from there. way: on, past its end.
local function pucker(w: Worn, at: Vector3, way: Vector3, out: Vector3)
	if not w.fine then return end
	local on = way.Unit
	local across = out:Cross(on).Unit * CFG.Spread
	local low = at - out * 0.008
	for side = -1, 1, 2 do
		put(w, low, low + (on + across * side).Unit * CFG.Gather, out, CFG.Crease, CFG.Thick, w.fold)
	end
end

-- Straight across the sheet, a little aslant, evenly spaced from the shoulders to the hem; some stop short of its edge.
local function onCloth(w: Worn, grid: { { Bone } }, lines: number)
	local rows, cols = #grid, #grid[1]
	local function at(u: number, v: number): Vector3
		local c, r = math.clamp(u, 0, 1) * (cols - 1), math.clamp(v, 0, 1) * (rows - 1)
		local i, j = math.min(math.floor(c), cols - 2), math.min(math.floor(r), rows - 2)
		local top = grid[j + 1][i + 1].WorldPosition:Lerp(grid[j + 1][i + 2].WorldPosition, c - i)
		return top:Lerp(grid[j + 2][i + 1].WorldPosition:Lerp(grid[j + 2][i + 2].WorldPosition, c - i), r - j)
	end
	if w.side == 0 then -- which way is outward, once: the points keep their order however the cloak flies
		local way = (at(1, 0) - at(0, 0)):Cross(at(0.5, 0.2) - at(0.5, 0))
		w.side = if way:Dot((w.back :: BasePart).CFrame.LookVector) > 0 then -1 else 1
	end
	for line = 1, lines do
		local middle = CFG.First + (CFG.Last - CFG.First) * (line - 1) / (lines - 1)
		local ends = CFG.Ends[line]
		local last: Vector3? = nil
		for step = 0, cols - 1 do
			local u = ends[1] + (ends[2] - ends[1]) * step / (cols - 1)
			local v = middle + CFG.Slant * (u - 0.5)
			local here = at(u, v)
			local out = (at(u + 0.1, v) - at(u - 0.1, v)):Cross(at(u, v + 0.06) - at(u, v - 0.06))
			out = if out.Magnitude > 1e-5 then out.Unit * w.side else Vector3.yAxis
			here += out * CFG.Over
			if last and (here - last).Magnitude > 0.01 then
				thread(w, last, here, out)
				if step == 1 then pucker(w, last, last - here, out) end
				if step == cols - 1 then pucker(w, here, here - last, out) end
			end
			last = here
		end
	end
end

-- Flat on the back, ending before its edges.
local function onBack(w: Worn)
	local chest = w.back :: BasePart
	local half, tall, z = chest.Size.X / 2, chest.Size.Y, w.deep + CFG.OverBack
	local out = -chest.CFrame.LookVector
	for line = 1, CFG.BackLines do
		local ends = CFG.BackEnds[line]
		local y = tall * (0.30 - 0.60 * (line - 1) / (CFG.BackLines - 1))
		local a = chest.CFrame * Vector3.new(half * ends[1], y + half * ends[1] * CFG.Slant, z)
		local b = chest.CFrame * Vector3.new(half * ends[2], y + half * ends[2] * CFG.Slant, z)
		thread(w, a, b, out)
		pucker(w, a, a - b, out)
		pucker(w, b, b - a, out)
	end
end

local function lay()
	if not next(worn) then return end
	table.clear(parts)
	table.clear(frames)
	local level = QualityService.GetLevel()
	local lines = CFG.Lines[level] or CFG.Lines[1]
	for player, w in worn do
		if not w.char.Parent or not (w.back and w.back.Parent) or (w.cloth and not w.cloth.Parent) then
			clear(player)
			continue
		end
		w.n, w.fine = 0, level > 0
		if w.grid then onCloth(w, w.grid, lines) else onBack(w) end
		for i = #w.parts, w.n + 1, -1 do
			pool:give(w.parts[i])
			w.parts[i], w.tones[i] = nil, nil
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local waited = CFG.Look
RunService.Heartbeat:Connect(function(dt: number)
	waited += dt
	if waited < CFG.Look then return end
	waited = 0
	local camera, on = workspace.CurrentCamera, workspace:GetAttribute("AmariaCloak") == true
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local chest = char and char:FindFirstChild("UpperTorso")
		local near = camera and chest and chest:IsA("BasePart") and chest.Transparency < 0.5 and (chest.Position - camera.CFrame.Position).Magnitude < CFG.Draw
		if on and char and near and player:GetAttribute("AmariaWish") then wear(player, char) else clear(player) end
	end
end)
Players.PlayerRemoving:Connect(clear)

local module = ReplicatedStorage:FindFirstChild("ClothSim")
local cloths = if module and module:IsA("ModuleScript") then require(module) :: any else nil
if cloths and cloths.After then table.insert(cloths.After, lay) else RunService.PreRender:Connect(lay) end
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureService', hunks = { { [=[
	MINDS.start(World)
]=], [=[
	MINDS.start(World)
	;(require(script.Parent:WaitForChild("AmariaPlaces")) :: any).start(World, MINDS.Hunter) -- [ElysiumAmariaLife]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[
-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
]=], [=[
-- [ElysiumAmariaLife] what Amaria's corrupted leave behind
do
	local m = script.Parent:WaitForChild("AmariaLife", 5)
	local ok, L = pcall(require, m)
	if ok and type(L) == "table" then
		for id, def in pairs(L.Items) do Items[id] = def end
	end
end

-- [ElysiumLore] quest items (ReplicatedStorage.Lore.LoreItems)
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
	local DATA = require(data)
	for _, kind in ipairs(DATA.Order) do
]=], [=[
	local DATA = require(data)
	if ServerStorage:FindFirstChild("AmariaPlaces") then -- [ElysiumAmariaLife]
		local LIFE = require(ReplicatedStorage:WaitForChild("AmariaLife"))
		table.insert(list, { id = "amaria:night", name = "Amaria: a night passes", desc = "Every place of hers goes one night on, before your eyes." })
		table.insert(list, { id = "amaria:state", name = "Amaria: how they are", desc = "The stage of each place." })
		for _, place in ipairs(LIFE.Places) do
			local wish = LIFE.Items[LIFE.Wish[place.id]].name
			table.insert(list, { id = "amaria:here:" .. place.id, name = wish .. ": begin here", desc = "Somebody wishes, 30 studs ahead of you." })
			table.insert(list, { id = "amaria:go:" .. place.id, name = wish .. ": go there", desc = place.name })
		end
	end
	for _, kind in ipairs(DATA.Order) do
]=] }, { [=[
	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
]=], [=[
	if type(kind) == "string" and string.sub(kind, 1, 9) == "creature:" then return spawnCreatures(player, kind, n) end -- [ElysiumCreatures]
	if type(kind) == "string" and string.sub(kind, 1, 7) == "amaria:" then -- [ElysiumAmariaLife]
		local hook = ServerStorage:FindFirstChild("AmariaPlaces")
		if not hook then return { ok = false, msg = "Amaria's corrupted have no places here." } end
		return hook:Invoke(string.sub(kind, 8), player)
	end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
	applyCarry(player)
	RECIPES.onInventory(player, c)]=], [=[
	do -- [ElysiumAmariaLife] who carries one of Amaria's wishes: AmariaCloak draws her lines on their cloak
		local wish = nil
		for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
			for _, s in ipairs(list) do
				local def = s and DEF[s.id]
				if def and def.wishOf then wish = def.wishOf end
			end
		end
		if player:GetAttribute("AmariaWish") ~= wish then player:SetAttribute("AmariaWish", wish) end
	end
	applyCarry(player)
	RECIPES.onInventory(player, c)]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothSim', hunks = { { [=[
local ClothSim = {}
]=], [=[
local ClothSim = {}
ClothSim.After = {} :: { () -> () } -- [ElysiumAmariaLife] called each frame once every cloth is laid: for what lies on a cloth
]=] }, { [=[
			simulated += 1
		end
	end
end
]=], [=[
			simulated += 1
		end
	end
	for _, after in ClothSim.After do after() end -- [ElysiumAmariaLife]
end
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			if not at and h[3] then continue end -- a line only some files have
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("AmariaLifeInstallBackup") or Instance.new("Folder")
backup.Name = "AmariaLifeInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("AmariaLifeInstallReport") or Instance.new("StringValue")
rv.Name = "AmariaLifeInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[AmariaLifeInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

