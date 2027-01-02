--!strict
-- Purpose: owns every ship on the server: runs ShipWorld on the clock, checks what clients ask, tells those in range.
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck, ShipWaters, HarbourBerths), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts) (the height says which sea), .near(x, z, r, y?) (y: in the sea of that height), .berth(hullId, place, from) -> where she can lie there, .lies(player, ship) -> in words, .rowOut(player, ship), .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .sails(player, ship) (theirs from now on, the one before goes home), .peopled(id) (anybody aboard?), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipWorld = require(Ships:WaitForChild("ShipWorld")) :: any
local ShipCaptain = require(Ships:WaitForChild("ShipCaptain")) :: any
local ShipDamage = require(Ships:WaitForChild("ShipDamage")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local SeaConfig = require(ReplicatedStorage:WaitForChild("SeaConfig")) :: any

local Net = ShipConfig.Net
local HELM_REACH = 9 -- studs in ship space from the wheel
local ASKS = 8 -- requests a second, per player, besides the input stream
local NORTH_EDGE = 20000 -- the sea's southern edge for ships (SEA-CONTRACT)

local ShipService = {}
local oil = Instance.new("BindableEvent")
local sunk = Instance.new("BindableEvent")
ShipService.OilDropped = oil.Event -- (x, z, depth, seconds, shipId), when a cask bursts on the water
ShipService.Sunk = sunk.Event -- (shipId, hullId, x, z, byShipId?)
-- CompanyService puts its functions in here: struck(ship, share), sunk(ship), removed(ship, why), claimed(ship, prey, choice), deed(ship, work, by, foe?). Empty: ships without a company.
ShipService.company = {} :: { [string]: (...any) -> any }
-- MusterService does the same for a crew of players: spawned, removed, mayHelm, helm, rider, left, back, loose, fired, orders.
ShipService.muster = {} :: { [string]: (...any) -> ...any }

-- The place a whirlpool leads to puts `taken` in here. While it is empty the ship is lost and the sea gives the crew back.
ShipService.whirl = {} :: { [string]: (...any) -> any }

local upper = ShipWaters.upper
local windNow = { x = 0, z = -1, strength = 1 }
local world: any
local guard = ShipGuard.new("ShipService")
local remotes: { [string]: any } = {}
local aboard: { [Player]: { ship: number, x: number, y: number, z: number, at: number } } = {}
local budget: { [Player]: { left: number, at: number } } = {}
local stamp: { [number]: number } = {} -- ship id -> how old the helm's last input was on arrival
local lastHitBy: { [number]: number } = {}
local whirlAt: (number, number) -> any

-- The prevailing wind is the same number on every machine (attributes set by WeatherService); gusts are only for the eye.
local function wind(): any
	local a = math.rad(ReplicatedStorage:GetAttribute("W_WindAngle") or 20)
	windNow.x, windNow.z = math.cos(a), math.sin(a)
	return windNow
end

local function remote(class: string, name: string, folder: Instance): any
	local r = Instance.new(class)
	r.Name = name
	r.Parent = folder
	remotes[name] = r
	return r
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- the name ShipWorld knows a sea by: nil for the one under the sky
local function nameOf(water: any): string?
	return if water == upper then nil else water.id
end

local function eachNear(ship: any, fn: (Player) -> ())
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local dx, dz = root.Position.X - ship.state.x, root.Position.Z - ship.state.z
			if dx * dx + dz * dz < Net.Interest * Net.Interest and nameOf(ShipWaters.of(root.Position.Y)) == ship.water then
				fn(player)
			end
		end
	end
end

local function tell(ship: any, name: string, ...)
	local args = table.pack(...)
	eachNear(ship, function(player)
		remotes.Event:FireClient(player, name, table.unpack(args, 1, args.n))
	end)
end

-- all that can be seen of her, in one number: the damage, 64 lantern lit, 128 hands at repairs, from 256 on the new planks (0..7), 2048 at anchor
local function seen(ship: any): number
	return ShipDamage.flags(ship.damage) + ((ship.lit or ship.captain) and 64 or 0) + (ship.mending and 128 or 0) + 256 * (ship.planks or 0) + (ship.held and 2048 or 0)
end

local function describe(ship: any): { [string]: any }
	local d = ship.damage
	return {
		id = ship.id, hull = ship.hull, owner = ship.owner and ship.owner.UserId or 0, helm = ship.helm and ship.helm.UserId or 0,
		npc = ship.captain ~= nil, health = d.health, maxHealth = d.maxHealth, sinkingAt = d.sinkingAt, flags = seen(ship), state = ShipSim.pack(ship.state), fit = ship.fit,
	}
end

---------------------------------------------------------------------- what the world tells us

local function give(player: Player, id: string, n: number)
	local hook = ServerStorage:FindFirstChild("GiveItem") :: BindableFunction?
	if hook then
		local ok, why = pcall(function()
			return hook:Invoke(player, id, n)
		end)
		if not ok then
			warn("ShipService: salvage not given:", why)
		end
	end
end

local function company(name: string, ...)
	local fn = ShipService.company[name]
	if fn then
		fn(...)
	end
end

local function muster(name: string, ...): ...any
	local fn = ShipService.muster[name]
	if fn then
		return fn(...)
	end
	return nil
end

-- one player only
function ShipService.send(player: Player?, name: string, ...)
	if player then
		remotes.Event:FireClient(player, name, ...)
	end
end
ShipService.tell = tell -- everyone in sight of the ship

local on: { [string]: (...any) -> () } = {}
function on.struck(ship, share)
	company("struck", ship, share)
end
function on.spawned(ship)
	remotes.Event:FireAllClients("spawned", describe(ship))
	muster("spawned", ship)
end
local giveBack: (any) -> () -- below, with the whirlpool
function on.removed(ship, why)
	giveBack(ship)
	muster("removed", ship, why)
	company("removed", ship, why)
	stamp[ship.id], lastHitBy[ship.id] = nil, nil
	for player, a in aboard do
		if a.ship == ship.id then
			aboard[player] = nil
		end
	end
	remotes.Event:FireAllClients("removed", ship.id, why)
end
function on.refit(ship)
	remotes.Event:FireAllClients("fitted", ship.id, ship.fit)
end
-- a volley is one message: every client works out the same bolts from the ship's pose and the seed
function on.fired(ship, battery, yaw, pitch, seed, weapon, _shots, reload)
	muster("fired", ship, battery)
	tell(ship, "fired", ship.id, battery, yaw, pitch, seed, weapon, ShipSim.pack(ship.state), reload)
end
function on.hit(ship, section, x, y, z, taken, shot, t, from)
	lastHitBy[ship.id] = from
	company("deed", ShipService.get(from), "BoltRacks", 1, ship)
	tell(ship, "hit", ship.id, section, x, y, z, math.round(taken), shot.weapon, shot.born, from)
end
-- each client sees its own splash; a cask bursts here, on the water, and its oil starts to burn
function on.splash(x, z, shot, t, from, water)
	local lasts = ShipConfig.weapon(shot.weapon).lasts
	if lasts and not water then -- the seas below are black and still: the oil sinks away in them
		oil:Fire(x, z, math.max(0, Sea.depth(x, z, t)), lasts, from)
	end
end
function on.scorched(ship, x, z)
	tell(ship, "scorched", ship.id, x, z)
end
function on.rammed(a, b, closing)
	tell(a, "rammed", a.id, b.id, math.round(closing))
	company("deed", a, "StemBands", 1, b)
end
function on.wave(ship, taken)
	tell(ship, "wave", ship.id, math.round(taken))
	company("deed", ship, "StormLines", 1)
end
function on.mast(ship, side, t)
	tell(ship, "mast", ship.id, side, t)
end
function on.mended(ship)
	tell(ship, "mended", ship.id, seen(ship), ship.state.t)
end
function on.crippled(ship)
	tell(ship, "crippled", ship.id)
end
function on.sinking(ship, by)
	tell(ship, "sinking", ship.id, ship.damage.sinkingAt)
	company("deed", ShipService.get(by or lastHitBy[ship.id]), "TakenBoards", 1, ship)
	company("sunk", ship)
	sunk:Fire(ship.id, ship.hull, ship.state.x, ship.state.z, by or lastHitBy[ship.id])
end
function on.tethered(ship, target)
	tell(ship, "tethered", ship.id, target, ship.line ~= nil and ship.line.ship == true)
end
function on.untethered(ship, target, cut)
	tell(ship, "untethered", ship.id, target, cut)
end
-- what the lookout and the hands call out in a great whirlpool: { title, text }, by how far in she is
local CALLS = {
	{ "The water runs one way", "Birds, foam and driftwood, all to the same side. Something ahead is drinking the sea." },
	{ "She's in the race", "Never show the stream her side. Slant out along it, with every sail that holds." },
	{ "Black water", "Her timbers are working. Brace on the white, gain on the dark." },
}
local function call(ship, title: string, text: string, warn: boolean?)
	if ShipService.muster.say then
		ShipService.muster.say(ship, title, text, warn)
	end
end
function on.ring(ship, ring, was)
	if ring > was and CALLS[ring] then
		call(ship, CALLS[ring][1], CALLS[ring][2], ring > 1)
	elseif ring == 0 then
		call(ship, "Clear of it", "The stream lets go of her. Look to her seams.")
	end
end
function on.lull(ship)
	if ShipService.muster.lookout and ShipService.muster.lookout(ship) then
		call(ship, "Dark water", "The pull slackens. Gain what you can.")
	end
end
function on.wreck(ship, _taken, x, z)
	tell(ship, "wreck", ship.id, x, z)
end
local lostCrew: { [number]: { Player } } = {}
function on.taken(ship, whole, keeps)
	local players = {}
	for player, a in aboard do
		if a.ship == ship.id then
			table.insert(players, player)
		end
	end
	tell(ship, "taken", ship.id, ship.gone)
	if ShipService.whirl.taken and ShipService.whirl.taken(ship, players, whole, keeps) then
		return
	end
	lostCrew[ship.id] = players
	company("sunk", ship)
	sunk:Fire(ship.id, ship.hull, ship.state.x, ship.state.z, lastHitBy[ship.id])
end
-- Nobody drowns by the brim alone: the crew comes up outside the stream, in open water, with what they carry.
function giveBack(ship)
	local players = lostCrew[ship.id]
	lostCrew[ship.id] = nil
	local w = players and world.whirls(ship.state.x, ship.state.z)
	if not players or not w then
		return
	end
	local a = math.atan2(ship.state.z - w.z, ship.state.x - w.x)
	local far = w.reach + 80
	for i, player in players do
		if player.Parent and player.Character and rootOf(player) then
			local b = a + i * 0.005
			local x, z = w.x + far * math.cos(b), w.z + far * math.sin(b)
			player.Character:PivotTo(CFrame.new(x, Sea.height(x, z, ship.state.t) + 2, z))
		end
	end
end
function on.lashed(a, b)
	tell(a, "lashed", a.id, b.id)
end
function on.unlashed(a, b)
	tell(a, "unlashed", a.id, b and b.id)
end
function on.claimed(a, b, choice)
	tell(a, "claimed", a.id, b.id, choice)
	company("claimed", a, b, choice)
	company("deed", a, "Grapnels", 1, b)
	if choice == "salvage" and a.owner then
		local tier = ShipConfig.hull(b.hull).tier
		local spoils = { WhaleOil = 1 + tier, Bar_Iron = 2 * tier, SailCanvas = 2 * tier, ShipTimber = 3 * tier }
		if ShipService.muster.share then
			ShipService.muster.share(a, spoils) -- everyone on the roll has a part in it
		else
			for id, n in spoils do
				give(a.owner, id, n)
			end
		end
	end
end

---------------------------------------------------------------------- leviathans

-- Bolts also meet parts tagged LeviathanZone (attributes LeviathanId and Zone). The beast decides what the hit does.
local zones = RaycastParams.new()
zones.FilterType = Enum.RaycastFilterType.Include
local KIND = { tether = "harpoon", volley = "bolt", swivel = "bolt", lob = "fire", drop = "fire" }

local function leviathans(): any
	local m = ServerScriptService:FindFirstChild("LeviathanService")
	return m and require(m) or nil
end

local function meets(p: any, t0: number, t1: number, from: number): boolean
	local ship = world.ships[from]
	if #zones.FilterDescendantsInstances == 0 or not ship then
		return false
	end
	local a, b = Vector3.new(ShipGunnery.at(p, t0)), Vector3.new(ShipGunnery.at(p, t1))
	local hit = workspace:Raycast(a, b - a, zones)
	local service = hit and leviathans()
	if not hit or not service then
		return false
	end
	local w = ShipConfig.weapon(p.weapon)
	local part = hit.Instance
	local id, zone = part:GetAttribute("LeviathanId"), part:GetAttribute("Zone")
	service.hit(id, zone, w.damage * (ship.stats.damage or 1), w.burn and "fire" or KIND[w.kind], from, p.by or ship.helm or ship.owner)
	if w.hold then
		world:tether(from, id, function()
			return service.pull(id)
		end, function()
			if not part.Parent then
				return nil, nil
			end
			return part.Position.X, part.Position.Z
		end)
	end
	return true
end

local function watchZones()
	local function refresh()
		zones.FilterDescendantsInstances = CollectionService:GetTagged("LeviathanZone")
	end
	CollectionService:GetInstanceAddedSignal("LeviathanZone"):Connect(refresh)
	CollectionService:GetInstanceRemovedSignal("LeviathanZone"):Connect(refresh)
	refresh()
end

---------------------------------------------------------------------- what clients ask

local function allowed(player: Player): boolean
	local b = budget[player]
	local now = os.clock()
	if not b then
		b = { left = ASKS, at = now }
		budget[player] = b
	end
	b.left = math.min(ASKS, b.left + (now - b.at) * ASKS)
	b.at = now
	if b.left < 1 then
		return false
	end
	b.left -= 1
	return true
end

local function shipOf(player: Player): any
	local a = aboard[player]
	return a and world.ships[a.ship] or nil
end

-- The sea goddess's favour: only the captain's counts, that is the owner, or whoever steers a ship without one.
local function seaFavour(): any
	local m = ServerScriptService:FindFirstChild("SeaFavourService")
	return m and require(m) or nil
end
local function refreshBoons(ship: any)
	local captain, favour = ship.owner or ship.helm, seaFavour()
	if captain and favour then
		world:setBoons(ship.id, favour.get(captain))
		tell(ship, "boons", ship.id, ship.damage.maxHealth)
	end
end
function ShipService.boons(id: number)
	local ship = world.ships[id]
	if ship then
		refreshBoons(ship)
	end
end
local function watchFavour()
	local favour = seaFavour()
	if not favour then
		return
	end
	favour.Changed:Connect(function(player)
		for _, ship in world.ships do
			if (ship.owner or ship.helm) == player then
				refreshBoons(ship)
			end
		end
	end)
	favour.Skill:Connect(function(player, key, shipId)
		local ship = world.ships[shipId]
		if ship and (ship.owner or ship.helm) == player then
			world:skill(shipId, key)
		end
	end)
end

local function dead(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health <= 0
end

function ShipService.takeHelm(player: Player, id: number): (boolean, string?)
	local ship = world.ships[id]
	local a = not dead(player) and aboard[player]
	if not ship or not a or a.ship ~= id then
		return false, "not aboard"
	end
	local w = ShipDeck.wheel(ship.hull)
	if (Vector3.new(a.x, a.y, a.z) - Vector3.new(w.x, a.y, w.z)).Magnitude > HELM_REACH then
		return false, "too far from the wheel"
	end
	if ShipService.muster.mayHelm then
		local may, whyNot = ShipService.muster.mayHelm(player, ship, a)
		if not may then
			return false, whyNot
		end
	end
	local ok, why = world:setHelm(id, player)
	if ok then
		refreshBoons(ship)
		tell(ship, "helm", id, player.UserId)
		muster("helm", ship, player)
	end
	return ok, why
end

function ShipService.freeHelm(ship: any)
	if ship.helm then
		world:setHelm(ship.id, nil)
		tell(ship, "helm", ship.id, 0)
		muster("helm", ship, nil)
	end
end

local ask: { [string]: (Player, ...any) -> (boolean, string?) } = {}
ShipService.ask = ask
function ask.helm(player, id)
	return ShipService.takeHelm(player, id)
end
function ask.leave(player)
	for _, ship in world.ships do -- wherever they stand now
		if ship.helm == player then
			ShipService.freeHelm(ship)
		end
	end
	return true, nil
end
function ask.fire(player, battery, yaw, pitch, weapon)
	local ship = shipOf(player)
	if not ship then
		return false, "not aboard"
	end
	local shots, why = world:fire(ship.id, player, battery, yaw, pitch, weapon)
	if why == "held" then
		muster("loose", ship, battery)
		return true, nil
	end
	return shots ~= nil, why
end
function ask.cut(player)
	local ship = shipOf(player)
	if ship and ship.line and (ship.helm == player or ship.owner == player or ship.posts and ship.posts.fore == player) then
		world:untether(ship.id, true)
	end
	return true, nil
end
function ask.lash(player, targetId)
	local ship = shipOf(player)
	if not ship or type(targetId) ~= "number" then
		return false, "not aboard"
	end
	return world:lash(ship.id, targetId, player)
end
function ask.claim(player, choice)
	local ship = shipOf(player)
	if not ship or type(choice) ~= "string" then
		return false, "not aboard"
	end
	return world:claim(ship.id, player, choice)
end
function ask.list(player)
	for _, ship in world.ships do
		remotes.Event:FireClient(player, "spawned", describe(ship))
	end
	return true, nil
end

local function onAsk(player: Player, what: any, ...)
	local fn = type(what) == "string" and ask[what]
	if not fn or not allowed(player) then
		return
	end
	local ok, why = fn(player, ...)
	if not ok and why then
		remotes.Event:FireClient(player, "refused", what, why)
	end
end

local function onInput(player: Player, sail: any, rudder: any, brace: any, at: any)
	local ship = shipOf(player)
	local before = ship and ship.input.sail
	if ship and world:input(ship.id, player, sail, rudder, brace) and type(at) == "number" and at == at then
		stamp[ship.id] = math.clamp(workspace:GetServerTimeNow() - at, 0, 1)
		if ship.input.sail ~= before then
			muster("orders", ship, ship.input.sail, before)
		end
	end
end

-- Off every deck: the wheel and the post are free for somebody else.
local function ashore(player: Player)
	local was = aboard[player]
	if not was then
		return
	end
	local ship = world.ships[was.ship]
	if ship and ship.helm == player then
		ShipService.freeHelm(ship)
	end
	aboard[player] = nil
	muster("rider", player, nil, was.ship)
end

-- The dead hold no wheel and no post; and whoever's body is gone stands on no deck, whatever their own machine last said.
local function bodies()
	for player, a in aboard do
		if not rootOf(player) then
			ashore(player)
		elseif dead(player) then
			local ship = world.ships[a.ship]
			if ship and ship.helm == player then
				ShipService.freeHelm(ship)
			end
			muster("fallen", player, ship)
		end
	end
end

-- A sailor's place on the deck, in ship space. The client carries its own body; here it is only checked and passed on.
local function onRider(player: Player, id: any, x: any, y: any, z: any, yaw: any)
	if id == nil then
		ashore(player)
		return
	end
	local ship = type(id) == "number" and world.ships[id]
	if not ship or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" or type(yaw) ~= "number" or yaw ~= yaw then
		return
	end
	local now = os.clock()
	local a = aboard[player]
	if a and a.ship == id then
		if not ShipDeck.believable(ship.hull, x, y, z, a.x, a.y, a.z, now - a.at) then
			return
		end
	elseif not ShipDeck.aboard(ship.hull, x, y, z) then
		return
	else
		-- coming aboard: the body must really be there, within what lag can explain
		local root = rootOf(player)
		local px, _, pz = ShipSim.toWorld(ship.state, x, y, z)
		if not root or nameOf(ShipWaters.of(root.Position.Y)) ~= ship.water or (Vector3.new(px, 0, pz) - root.Position * Vector3.new(1, 0, 1)).Magnitude > 40 then
			return
		end
	end
	aboard[player] = { ship = id, x = x, y = y, z = z, at = now }
	if not a or a.ship ~= id then
		muster("rider", player, id, a and a.ship)
	end
	eachNear(ship, function(other)
		if other ~= player then
			remotes.Rider:FireClient(other, player.UserId, id, x, y, z, yaw)
		end
	end)
end

---------------------------------------------------------------------- the clock

local sinceState = 0
local sweep: () -> () -- below, with the ships that sail
local function beat(dt: number)
	guard:run("the ships' clock", world.step, world, workspace:GetServerTimeNow())
	sinceState += dt
	if sinceState < 1 / Net.StateHz then
		return
	end
	sinceState = 0
	guard:run("bodies", bodies)
	guard:run("strays", sweep)
	world.rain = ReplicatedStorage:GetAttribute("W_Wet") or 0
	for id, ship in world.ships do
		if ship.state.z > NORTH_EDGE then
			ship.state.z = NORTH_EDGE
			ship.state.u *= 0.5
		end
		local d, m, i = ship.damage, ship.state.mods, ship.input
		local packed, flags = ShipSim.pack(ship.state), seen(ship)
		eachNear(ship, function(player)
			remotes.State:FireClient(player, id, packed, stamp[id] or 0, d.health, d.sails / d.maxSails, d.openUntil, m.sails, m.speed, m.turn, m.drag, m.list, m.accel or 1, m.slope or 1, m.load or 0, i.sail, i.rudder, i.brace, flags)
		end)
	end
end

---------------------------------------------------------------------- for other systems

export type SpawnOpts = { owner: Player?, npc: boolean?, stats: { [string]: number }?, home: any?, hp: number?, sl: number?, spend: ((string) -> boolean)?, fit: { string }? }
function ShipService.spawn(hullId: string, position: Vector3, yaw: number, opts: SpawnOpts?): any
	local o: any = opts or {}
	local captain = o.npc and ShipCaptain.new(world, { home = o.home }) or nil
	local water = ShipWaters.of(position.Y)
	return world:spawn(hullId, position.X, position.Z, yaw, workspace:GetServerTimeNow(), { sea = water.hull, water = nameOf(water), owner = o.owner, captain = captain, stats = o.stats, hp = o.hp, sl = o.sl, spend = o.spend, fit = o.fit, held = o.owner ~= nil and not o.npc })
end

-- y: any height in the sea that is meant; without it the one under the sky
function ShipService.near(x: number, z: number, radius: number, y: number?): { any }
	return world:near(x, z, radius, y and nameOf(ShipWaters.of(y)) or nil)
end

-- Where a ship can lie at a harbour: the nearest of its places that carries her and is free, and if every one is taken, free water near it. Never nil as long as the harbour has water for her at all.
local openWater: (number, number, number, any) -> (number?, number, number, number)
function ShipService.berth(hullId: string, place: any, from: Vector3?): (Vector3?, number)
	local hull, y = ShipConfig.hull(hullId), place.desk[2]
	local own = nameOf(ShipWaters.of(y))
	local list = HarbourBerths.berths(place, hullId)
	local best, near = nil :: any, math.huge
	for n, b in list do
		if #world:near(b[1], b[2], hull.length * 0.6 + 8, own) == 0 then
			local class = HarbourBerths.class(hullId)
			local wide = table.find(place[class], b) == nil and 1e4 or 0 -- a place for a larger ship only when her own are taken
			local d = wide + (from and math.sqrt((b[1] - from.X) ^ 2 + (b[2] - from.Z) ^ 2) or n)
			if d < near then
				best, near = b, d
			end
		end
	end
	if best then
		return Vector3.new(best[1], y, best[2]), best[3]
	elseif #list == 0 then
		return nil, 0
	end
	local last = list[#list]
	local run, x, z, yaw = openWater(last[1], y, last[2], hull)
	return run and Vector3.new(x, y, z) or Vector3.new(last[1], y, last[2]), run and yaw or last[3]
end

-- "She lies 340 studs to the south": where a ship is, seen from a player.
function ShipService.lies(player: Player, ship: any): (string, number)
	local root = rootOf(player)
	if not root then
		return "She lies off the pier", 0
	end
	local p, s = root.Position, ship.state
	local far = math.max(10, math.round(math.sqrt((s.x - p.X) ^ 2 + (s.z - p.Z) ^ 2) / 10) * 10)
	return ("She lies %d studs to the %s"):format(far, HarbourBerths.whence(p.X, p.Z, s.x, s.z)), far
end

-- The mark over her, for her captain only, until they are aboard.
function ShipService.show(player: Player, ship: any)
	remotes.Event:FireClient(player, "yours", ship.id, ShipConfig.hull(ship.hull).name)
end

function ShipService.pose(id: number): (number?, number?, number?, number?, number?, number?)
	local ship = world.ships[id]
	if not ship then
		return nil, nil, nil, nil, nil, nil
	end
	local s = ship.state
	return s.x, s.y, s.z, s.yaw, s.pitch, s.roll
end

function ShipService.toShip(id: number, x: number, y: number, z: number): (number, number, number)
	return ShipSim.toShip(world.ships[id].state, x, y, z)
end

function ShipService.toWorld(id: number, x: number, y: number, z: number): (number, number, number)
	return ShipSim.toWorld(world.ships[id].state, x, y, z)
end

function ShipService.damage(id: number, hit: any): any
	return world:strike(id, hit)
end

function ShipService.push(id: number, ix: number, iy: number, iz: number, x: number?, _y: number?, z: number?)
	world:push(id, ix, iy, iz, x, z)
end

function ShipService.hold(id: number, holder: any, slow: number, seconds: number)
	world:hold(id, holder, slow, seconds)
end

function ShipService.release(id: number, holder: any)
	world:release(id, holder)
end

function ShipService.untether(id: number, cut: boolean?)
	world:untether(id, cut == true)
end

function ShipService.get(id: number): any
	return world and world.ships[id] or nil
end

function ShipService.remove(id: number, why: string)
	world:remove(id, why)
end

function ShipService.world(): any
	return world
end

-- How many hands work this ship; nil for one without a company of its own.
function ShipService.handsOn(id: number): number?
	local ship = world and world.ships[id]
	return ship and ship.hands.count or nil
end

-- Out of the water over the side (the diving thread plays the climb): checks, then the climber's own client sets them on the deck.
function ShipService.board(player: Player, id: number, side: number): (boolean, string?)
	local ship, root = world and world.ships[id], rootOf(player)
	if not ship or not root or ship.damage.sinkingAt then
		return false, "no ship"
	end
	local at = root.Position
	local x, _, z = ShipSim.toShip(ship.state, at.X, at.Y, at.Z)
	local hull = ShipConfig.hull(ship.hull)
	if math.abs(x) > hull.beam / 2 + ShipConfig.Net.ClimbReach or math.abs(z) > hull.length / 2 + ShipConfig.Net.ClimbReach then
		return false, "too far"
	elseif ShipSim.speed(ship.state) > ShipConfig.Net.ClimbSpeed then
		return false, "too fast"
	end
	local px, py, pz = ShipDeck.side(ship.hull, side, z)
	remotes.Event:FireClient(player, "board", id, px, py, pz)
	return true, nil
end

-- F2: sets a player who is aboard at another place on her deck (feet). Known here at once, so that the first key there counts.
function ShipService.place(player: Player, id: number, x: number, y: number, z: number)
	if aboard[player] and aboard[player].ship == id then
		aboard[player] = { ship = id, x = x, y = y + 3, z = z, at = os.clock() }
	end
	remotes.Event:FireClient(player, "board", id, x, y, z)
end

-- Which ship a player stands on and where, for hit checks between two sailors on one deck.
function ShipService.riderAt(player: Player): (number?, Vector3?)
	local a = aboard[player]
	if not a then
		return nil, nil
	end
	return a.ship, Vector3.new(a.x, a.y, a.z)
end

-- F2 "Sail": open water with a long clear run and the wind on the quarter, near the player or else off SAIL.Home.
local SAIL = {
	Home = { x = -9700, z = -1500 }, -- the water off Wine Sands
	Rings = { 0, 120, 200, 320, 500, 700, 1000, 1400 }, -- studs from the start
	OffWind = 115, -- degrees between the bow and the wind's eye: about the best point of sailing
	Clear = 6, Run = 900, Enough = 600, -- studs: water under the keel, how far ahead is looked, how much is enough
	Tries = 8, Every = 0.5, -- until the player's own machine says they stand on deck
}
-- In the sea of the height cy, and deep enough at dead low tide too, so that she does not sit down where she was put.
function openWater(cx: number, cy: number, cz: number, hull: any): (number?, number, number, number)
	local sea, t = ShipWaters.of(cy), ShipWaters.lowest()
	local own = nameOf(sea)
	local w = wind()
	local bestRun, bestX, bestZ, bestYaw = nil :: number?, 0, 0, 0
	local function deep(x: number, z: number): boolean
		return z < NORTH_EDGE and sea.covers(x, z) and sea.depth(x, z, t) > hull.draft + SAIL.Clear
	end
	for _, r in SAIL.Rings do
		for i = 0, r == 0 and 0 or 11 do
			local x, z = cx + r * math.cos(i * math.pi / 6), cz + r * math.sin(i * math.pi / 6)
			-- she must float over her whole length and lie clear of other ships
			if deep(x, z) and #world:near(x, z, hull.length * 1.5, own) == 0 then
				for side = -1, 1, 2 do
					local a = math.atan2(-w.z, -w.x) + side * math.rad(SAIL.OffWind)
					local fx, fz = math.cos(a), math.sin(a)
					local run = 0
					if deep(x - fx * hull.length * 0.6, z - fz * hull.length * 0.6) then
						while run < SAIL.Run and deep(x + fx * (run + 50), z + fz * (run + 50)) do
							run += 50
						end
					end
					if run > (bestRun or hull.length) then
						bestRun, bestX, bestZ, bestYaw = run, x, z, math.atan2(-fx, -fz)
					end
				end
			end
		end
		if bestRun and bestRun >= SAIL.Enough then
			break
		end
	end
	return bestRun, bestX, bestZ, bestYaw
end

-- The whirlpool a place lies in, from the sea's own table.
function whirlAt(x: number, z: number): any
	return ShipWhirl.at(SeaConfig, x, z)
end

local function others(id: number, player: Player?): boolean
	for who, a in aboard do
		if a.ship == id and who ~= player then
			return true
		end
	end
	return false
end

-- Is any player on her deck?
function ShipService.peopled(id: number): boolean
	return others(id, nil)
end

-- One captain, one ship: whoever makes sail in a new one leaves the old one to the harbour. With others aboard it stays theirs until the last of them has left (strays).
function ShipService.sails(player: Player, new: any)
	for id, ship in table.clone(world.ships) do
		if ship ~= new and ship.owner == player and ship.sailed and not ship.damage.sinkingAt and not ship.gone then
			if others(id, player) then
				ship.stray = true
				if aboard[player] and aboard[player].ship == id then
					ashore(player) -- their wheel and post are free; their own machine says so if they still stand there
				end
			else
				world:remove(id, "harbour")
			end
		end
	end
	new.sailed, new.stray = true, nil
end

-- Ships whose captain sails another one by now: home as soon as nobody is aboard.
local function strays()
	for id, ship in table.clone(world.ships) do
		if ship.stray and not ship.helm and not others(id, nil) then
			world:remove(id, "harbour")
		end
	end
end
sweep = strays

-- Rowed out: a player is set down behind her wheel. Tried a few times, because her deck may still be on its way to their screen.
function ShipService.rowOut(player: Player, ship: any)
	local w = ShipDeck.wheel(ship.hull)
	local px, py, pz = w.x, w.y, w.z + 1.4
	task.spawn(function()
		for _ = 1, SAIL.Tries do
			local a, body, char = aboard[player], rootOf(player), player.Character
			if a and a.ship == ship.id or not body or not char or not world.ships[ship.id] then
				return
			end
			local wx, wy, wz = ShipSim.toWorld(ship.state, px, py + 4, pz)
			char:PivotTo(CFrame.new(wx, wy, wz) * CFrame.Angles(0, ship.state.yaw, 0))
			remotes.Event:FireClient(player, "board", ship.id, px, py, pz)
			task.wait(SAIL.Every)
		end
	end)
end

local function setSail(player: Player, root: BasePart, id: string): any
	local hull, p = ShipConfig.hull(id), root.Position
	local run, x, z, yaw = nil :: number?, 0, 0, 0
	local y = p.Y
	-- at a harbour or a landing: one of its own places
	local place = HarbourBerths.at(p.X, p.Y, p.Z)
	local at, turn = nil :: Vector3?, 0
	if place then
		at, turn = ShipService.berth(id, place, p)
	end
	if at then
		run, x, z, yaw = 1, at.X, at.Z, turn
	else
		run, x, z, yaw = openWater(p.X, p.Y, p.Z, hull)
	end
	if not run then
		y = 0
		run, x, z, yaw = openWater(SAIL.Home.x, 0, SAIL.Home.z, hull)
	end
	if not run then
		return { ok = false, msg = "No open water found, not even off Wine Sands." }
	end
	local ship = ShipService.spawn(id, Vector3.new(x, y, z), yaw, { owner = player })
	ShipService.sails(player, ship)
	ShipService.rowOut(player, ship)
	return { ok = true, msg = ("%s: you are aboard. Press E at %s, then %s."):format(hull.name, string.lower(ShipConfig.helmName(id)), hull.rowed and "row" or "make sail") }
end

-- F2 menu: ServerStorage.ShipAdmin:Invoke("catalog" | "spawn" | "sail" | "whirl" | "hit" | "mend" | "clear", player, args) -> { ok, msg } or the list
local function admin(op: string, player: Player, args: any): any
	if op == "catalog" then
		local list = {}
		for _, id in ShipConfig.HullOrder do
			local h = ShipConfig.hull(id)
			table.insert(list, { id = id, name = h.name, length = h.length, tier = h.tier })
		end
		return list
	end
	local root = rootOf(player)
	if not root then
		return { ok = false, msg = "You have no character." }
	end
	local p = root.Position
	if op == "sail" then
		local id = type(args) == "table" and args.id
		if not ShipConfig.Hulls[id] then
			return { ok = false, msg = "No such ship." }
		end
		return setSail(player, root, id)
	elseif op == "spawn" then
		local id = type(args) == "table" and args.id
		if not ShipConfig.Hulls[id] then
			return { ok = false, msg = "No such ship." }
		end
		local look = root.CFrame.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		local hull = ShipConfig.hull(id)
		local water, t = ShipWaters.of(p.Y), ShipWaters.lowest()
		local function lay(x: number, z: number, turn: number): any
			return ShipService.spawn(id, Vector3.new(x, p.Y, z), turn, { owner = not args.foe and player or nil, npc = args.foe, home = args.foe and { x = x, z = z, radius = 400 } or nil })
		end
		local name, least = hull.name .. (args.foe and " (foe)" or ""), hull.draft + SAIL.Clear
		local function told(ship: any, before: string): any
			local where = ShipService.lies(player, ship)
			ShipService.show(player, ship)
			return { ok = true, msg = ("%s%s. %s."):format(before, name, where) }
		end
		-- at a harbour or a landing: one of its own places
		local place = not args.foe and HarbourBerths.at(p.X, p.Y, p.Z)
		local berth, turned = nil :: Vector3?, 0
		if place then
			berth, turned = ShipService.berth(id, place, p)
		end
		if berth then
			return told(lay(berth.X, berth.Z, turned), "")
		end
		-- the first place ahead with water under the keel and no other ship on it
		local way = Vector3.new(look.X, 0, look.Z).Unit
		for gap = hull.length * 0.7 + (args.foe and 200 or 0), 900, 20 do
			local at = p + way * gap
			if water.depth(at.X, at.Z, t) > least and #world:near(at.X, at.Z, hull.length * 0.75, nameOf(water)) == 0 then
				return told(lay(at.X, at.Z, yaw + math.pi / 2), "")
			end
		end
		-- none there: the nearest water that carries her at any tide, whichever way
		local run, x, z, turn = openWater(p.X, p.Y, p.Z, hull)
		if run then
			return told(lay(x, z, turn), "No water deep enough ahead. ")
		end
		-- none at all: the harbour that lies nearest
		local nearest, far = nil :: any, math.huge
		for _, h in HarbourBerths.Places do
			local d = (h.desk[1] - p.X) ^ 2 + (h.desk[3] - p.Z) ^ 2
			if d < far and ShipWaters.of(h.desk[2]) == water and #HarbourBerths.berths(h, id) > 0 then
				nearest, far = h, d
			end
		end
		if nearest and not args.foe then
			local there, way = ShipService.berth(id, nearest, nil)
			if there then
				return told(lay(there.X, there.Z, way), ("No sea near here. At %s: "):format(nearest.name))
			end
		end
		return { ok = false, msg = ("No sea near here carries her: she needs %d studs under her."):format(math.ceil(least)) }
	end
	local ship = shipOf(player)
	if op == "clear" then
		local n = 0
		for id in table.clone(world.ships) do
			world:remove(id, "admin")
			n += 1
		end
		return { ok = true, msg = ("Removed %d ships."):format(n) }
	elseif not ship then
		return { ok = false, msg = "Stand on a ship first." }
	elseif op == "hit" then
		world:strike(ship.id, { amount = ship.damage.maxHealth * 0.25, kind = "tail", x = p.X, y = p.Y, z = p.Z })
		return { ok = true, msg = "A quarter of her hull is gone." }
	elseif op == "mast" then
		-- tear her sails down to where the mast gives way
		local d = ship.damage
		world:strike(ship.id, { amount = 1, sail = d.sails, kind = "tail", x = p.X, y = p.Y, z = p.Z })
		return { ok = true, msg = d.crippled and "She is already dead in the water." or "Her main mast comes down." }
	elseif op == "whirl" and ship.water then
		return { ok = false, msg = "The great whirlpool turns in the sea above, not in this one." }
	elseif op == "whirl" then
		-- on the stream, 1,100 studs from the middle, with way on her
		local w = SeaConfig.SunlessOurs and SeaConfig.Whirls and SeaConfig.Whirls.upper
		if not w then
			return { ok = false, msg = "There is no whirlpool in this sea yet." }
		end
		local s = ship.state
		s.x, s.z = w.x + 1100, w.z
		s.yaw, s.pitch, s.roll, s.r, s.w = math.pi, 0, 0, 0, 0
		s.y, s.u, s.vy = Sea.height(s.x, s.z, s.t), 25, 0
		return { ok = true, msg = "She lies in the great whirlpool. Good luck." }
	elseif op == "mend" then
		world:repair(ship.id, 1)
		return { ok = true, msg = "She is whole again." }
	end
	return { ok = false, msg = "Unknown ship tool." }
end

-- The burning sea (OilService) says which hull lies in the fire; what that costs her is decided here. Without it nothing on the water burns.
local function watchFire()
	local module = ServerScriptService:WaitForChild("OilService", 30)
	if not module then
		return
	end
	local fire = require(module) :: any
	world.heat = fire.heat
	fire.Touched:Connect(function(id: number, share: number, x: number, z: number)
		world:scorch(id, share, x, z)
	end)
end

function ShipService.start()
	if world then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShipRemotes"
	remote("RemoteEvent", "Ask", folder)
	remote("RemoteEvent", "Event", folder)
	remote("UnreliableRemoteEvent", "Input", folder)
	remote("UnreliableRemoteEvent", "State", folder)
	remote("UnreliableRemoteEvent", "Rider", folder)
	world = ShipWorld.new(upper.hull, wind, function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	world.meets = meets
	world.guard = guard
	world.whirls = whirlAt
	watchZones()
	watchFavour()
	remotes.Ask.OnServerEvent:Connect(onAsk)
	remotes.Input.OnServerEvent:Connect(onInput)
	remotes.Rider.OnServerEvent:Connect(onRider)
	folder.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player)
		for _, ship in world.ships do
			if ship.helm == player then
				ShipService.freeHelm(ship)
			end
		end
		world:ownerLeft(player)
		muster("left", player)
		aboard[player], budget[player] = nil, nil
	end)
	Players.PlayerAdded:Connect(function(player)
		local ship = world:ownerBack(player, function(old)
			return old ~= nil and old.UserId == player.UserId
		end)
		if ship then
			muster("back", player, ship)
		end
	end)
	local hook = Instance.new("BindableFunction")
	hook.Name = "ShipAdmin"
	hook.OnInvoke = admin
	hook.Parent = ServerStorage
	task.spawn(watchFire)
	RunService.Heartbeat:Connect(beat)
end

return ShipService
