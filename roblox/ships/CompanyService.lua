--!strict
-- Purpose: owns each character's ship's company on the server: saving (field `ship` of the character), harbours, putting to sea, mooring, the clock at sea, paying.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig, ShipSim), ShipService, CraftService (gold), hooks GiveItem / TakeItem / CountItem, ReplicatedStorage.Sea; optional LeviathanService, Leviathans.LeviathanItems, SeaFavourService.
-- Public: CompanyService.init({ current, notify }), .start(), .state(player) -> Company.C?, .place(player) -> Place, .push(player), .dread(player, by); hook ServerStorage.CompanyAdmin.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local Company = require(Ships:WaitForChild("Company")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local R = Data.Rules
local ASKS = 6 -- requests a second, per player
local HAVE = { "ShipTimber", "SailCanvas", "WhaleBone", "WhaleSinew", "WhaleOil", "Bar_Iron", "Bar_Copper", "Bar_Lead", "Bar_Silver", "Bandage", "Ration", "PathCoin",
	"LeviathanRib", "LeviathanFin", "LeviathanVertebra", "LeviathanSinew", "LeviathanTusk", "LeviathanHide", "SeamPlate", "BogOak", "CopperSheathing", "ShipsBell" }

local Service = {}
local host: any = nil
local ask: RemoteFunction
local tell: RemoteEvent
local cleaned: { [Player]: any } = {}
local afloat: { [Player]: number } = {} -- the ship each captain has at sea
local captains: { [number]: Player } = {}
local mending: { [Player]: { done: number, paid: number } } = {}
local budget: { [Player]: { left: number, at: number } } = {}
local whisperAt: { [Player]: number } = {}

---------------------------------------------------------------------- state

function Service.init(h: any)
	host = h
end

function Service.state(player: Player): any
	local c = host and host.current(player)
	if not c then
		return nil
	end
	if cleaned[player] ~= c then
		c.ship = Company.clean(c.ship)
		cleaned[player] = c
	end
	return c.ship
end

local function hook(name: string, ...: any): any
	local b = ServerStorage:FindFirstChild(name)
	return b and b:IsA("BindableFunction") and b:Invoke(...) or nil
end

local function craft(): any
	local m = ServerScriptService:FindFirstChild("CraftService")
	return m and require(m) or nil
end

local function optional(name: string): any
	local m = ServerScriptService:FindFirstChild(name)
	return m and require(m) or nil
end

-- Parts, officers and the sea goddess's favour. The boons on ShipConfig.Stats reach the hull through ShipService; here they count for the crew.
local function statsOf(player: Player, c: any): { [string]: number }
	local stats = Company.stats(c)
	local favour = optional("SeaFavourService")
	local boons = favour and favour.get(player) or {}
	for _, stat in Data.CompanyStats do
		if boons[stat] then
			stats[stat] = (stats[stat] or 1) * boons[stat]
		end
	end
	stats.oil = (stats.oil or 1) * (boons.oil or 1)
	return stats
end

---------------------------------------------------------------------- where a captain is

local function marker(name: string): Vector3?
	local map = workspace:FindFirstChild("ElysiumMap")
	local all = map and map:FindFirstChild("Locations")
	local m = all and all:FindFirstChild(name)
	return m and m:IsA("PVInstance") and m:GetPivot().Position or nil
end

local function harbourAt(x: number, z: number): string?
	for id, h in Data.Harbours do
		local at = marker(h.at)
		local hx, hz = at and at.X or h.x, at and at.Z or h.z
		if (x - hx) ^ 2 + (z - hz) ^ 2 < R.Reach * R.Reach then
			return id
		end
	end
	return nil
end

local function isNight(): boolean
	local h = Lighting.ClockTime
	return h < 5.6 or h > 19
end

local function shipOf(player: Player): any
	local id = afloat[player]
	return id and ShipService.get(id) or nil
end

local function placeAt(x: number, z: number): any
	local beasts = optional("LeviathanService")
	local near: { any } = beasts and beasts.near and beasts.near(x, z, R.BeastRange) or {}
	return {
		deep = Sea.deepness(x, z), shore = (Sea.shore(x, z)), night = isNight(), harbour = harbourAt(x, z), beast = #near > 0,
	}
end

-- The ship counts when she is out and the captain is aboard; otherwise the captain's own two feet.
function Service.place(player: Player): any
	local ship = shipOf(player)
	if ship and ShipService.riderAt(player) == ship.id then
		return placeAt(ship.state.x, ship.state.z)
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and placeAt(root.Position.X, root.Position.Z) or { deep = 0, shore = 0, night = false, harbour = nil, beast = false }
end

---------------------------------------------------------------------- what the client sees

local function view(player: Player): any
	local c = Service.state(player)
	if not c then
		return nil
	end
	local place, stats, ship = Service.place(player), statsOf(player, c), shipOf(player)
	local rate, why = Company.dreadRate(c, place, stats)
	local have = {}
	for _, id in HAVE do
		have[id] = hook("CountItem", player, id) or 0
	end
	local parts = {}
	for id in Data.Parts do
		parts[id] = hook("CountItem", player, id) or 0
	end
	for id in Company.greatParts() do
		parts[id] = hook("CountItem", player, id) or 0
	end
	local gold = craft()
	return {
		c = c, place = place, rate = rate, why = why, gold = gold and gold.gold(player) or 0, have = have, parts = parts,
		out = ship and { id = ship.id, hp = ship.damage.health / ship.damage.maxHealth, sl = ship.damage.sails / ship.damage.maxSails, mast = ship.damage.mast } or nil,
		mending = mending[player] ~= nil, wages = Company.wages(c), prayed = math.max(0, R.PetitionEvery - (os.time() - c.prayed)),
	}
end

function Service.push(player: Player)
	local v = view(player)
	if v then
		tell:FireClient(player, "State", v)
	end
end

local function say(player: Player, title: string, text: string, warn: boolean?)
	tell:FireClient(player, "Say", title, text, warn == true)
end

-- What follows from one beat of the clock, a blow or a prayer.
local function report(player: Player, c: any, out: { any })
	local ship = shipOf(player)
	for _, e in out do
		if e.kind == "band" or e.kind == "calmer" then
			local lines = e.kind == "band" and Data.Whispers[e.band]
			local now = os.clock()
			if lines and now - (whisperAt[player] or -1000) > R.Whisper then
				whisperAt[player] = now
				say(player, Data.Bands[e.band].name, lines[math.random(#lines)], e.band >= 3)
			end
			tell:FireClient(player, "Band", e.band)
		elseif e.kind == "hungry" then
			say(player, "The stores are gone", "They look at the empty barrels, and then at you.", true)
		elseif e.kind == "low" then
			say(player, "Three barrels left", "Bread and water for a little while yet.")
		elseif e.kind == "dark" then
			say(player, "The lantern is out", "There is no oil left to feed it.", true)
		elseif e.kind == "lost" then
			say(player, e.hands == 1 and "A hand is lost" or e.hands .. " hands are lost", c.hands .. " still stand.", true)
		elseif e.kind == "steadied" then
			say(player, Data.Officers[e.officer].name .. " stands between you", "It was close. It will not work twice on this voyage.", true)
		elseif e.kind == "break" then
			say(player, "They will not go on", e.hands .. " take the boat. For a while nobody answers the wheel.", true)
			if ship then
				local who = ship.helm
				local world = ShipService.world()
				world:setHelm(ship.id, nil)
				ship.input.sail, ship.input.rudder = 0, 0
				world:hold(ship.id, "crew", 0.85, e.seconds)
				tell:FireClient(who or player, "Break", e.seconds)
			end
		end
	end
end

local function trim(player: Player, c: any)
	local ship = shipOf(player)
	if ship then
		Company.crew(c, ship.hands).count = c.hands
		ship.lit = c.lamp and R.NoiseLit or nil
	end
end

---------------------------------------------------------------------- paying: all or nothing, without a yield between look and take

local function pay(player: Player, cost: any): (boolean, string?)
	local bank = craft()
	if cost.gold > 0 and (not bank or bank.gold(player) < cost.gold) then
		return false, "You are short of gold."
	end
	for id, n in cost.items do
		if (hook("CountItem", player, id) or 0) < n then
			return false, "You lack what it takes."
		end
	end
	if cost.gold > 0 and not bank.spendGold(player, cost.gold) then
		return false, "You are short of gold."
	end
	for id, n in cost.items do
		hook("TakeItem", player, id, n)
	end
	return true, nil
end

-- "give:<item>" lines hand a part over. A full pack leaves it on the ground beside the player, never nowhere.
local function deliver(player: Player, line: string?): string?
	local id = line and line:match("^give:(.+)$")
	if not id then
		return line
	end
	local over = hook("GiveItem", player, id, 1) or 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if over > 0 and root then
		hook("SpawnLootBag", root.Position, { { id = id, count = 1 } })
		return "Your pack is full. It lies at your feet."
	end
	return nil
end

---------------------------------------------------------------------- putting to sea and coming home

local do_: { [string]: (Player, any, any, any) -> (boolean, string?) } = {}

-- The nearest water deep enough for her, straight out from where the captain stands.
local function berth(player: Player, hullId: string): (Vector3?, number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, 0
	end
	local hull, p, t = ShipConfig.hull(hullId), root.Position, workspace:GetServerTimeNow()
	local _, ox, oz = Sea.shore(p.X, p.Z)
	for gap = hull.length * 0.55, R.Reach, 14 do
		local x, z = p.X + ox * gap, p.Z + oz * gap
		if Sea.depth(x, z, t) > hull.draft + 4 and #ShipService.near(x, z, hull.length) == 0 then
			return Vector3.new(x, 0, z), math.atan2(-ox, -oz)
		end
	end
	return nil, 0
end

local function spender(player: Player, c: any): (string) -> boolean
	return function(weapon: string): boolean
		local ok = Company.spend(c, weapon, statsOf(player, c))
		if not ok then
			say(player, "No oil", "The hold has none left for that.", true)
		end
		return ok
	end
end

-- Back within a minute after the connection was lost: the ship still lies there and is theirs again (ShipWorld.ownerBack).
local function adopt(player: Player, c: any)
	for id, ship in ShipService.world().ships do
		if ship.owner == player and ship.hull == c.ship and not captains[id] and not ship.damage.sinkingAt then
			afloat[player], captains[id] = id, player
			ship.spend = spender(player, c)
		end
	end
end

function do_.launch(player, c, _, place)
	local h = Company.hulk(c)
	adopt(player, c)
	if not place.harbour or not h then
		return false, "You have no ship here."
	elseif shipOf(player) then
		return false, "She is at sea already."
	elseif h.down then
		return false, "She lies on the bottom. Raise her first."
	elseif h.hp <= ShipConfig.Combat.Crippled then
		return false, "She would not reach the harbour mouth. Have her repaired."
	end
	local at, yaw = berth(player, c.ship)
	if not at then
		return false, "There is no free water deep enough for her here."
	end
	local ship = ShipService.spawn(c.ship, at, yaw, {
		owner = player, stats = Company.stats(c), hp = h.hp, sl = h.sl,
		spend = spender(player, c), fit = Company.fitted(c),
	})
	afloat[player], captains[ship.id] = ship.id, player
	c.away = 0
	ShipService.boons(ship.id)
	trim(player, c)
	return true, "She lies off the pier. Go aboard."
end

-- Tied up: what she is worth now is what she will be worth next time, and the crew is paid.
local function settle(player: Player, c: any, ship: any)
	local h, d = Company.hulk(c), ship.damage
	if h then
		h.hp, h.sl = d.health / d.maxHealth, d.sails / d.maxSails
	end
	if c.away < R.Voyage then
		return
	end
	c.sound += 1 -- a voyage worth a page
	local wages, bank = Company.wages(c), craft()
	local paid = wages == 0 or bank ~= nil and bank.spendGold(player, wages)
	local left = Company.dock(c, paid)
	if paid then
		say(player, "The hands are paid", wages .. " gold. The voyage goes into the log.")
	else
		say(player, "You cannot pay them", left .. " hands walk down the pier and do not look back.", true)
	end
end

function do_.moor(player, c, _, place)
	local ship = shipOf(player)
	if not ship then
		return false, "She is not at sea."
	elseif not place.harbour or harbourAt(ship.state.x, ship.state.z) ~= place.harbour then
		return false, "Bring her to the pier first."
	elseif math.abs(ship.state.u) > R.MoorSpeed then
		return false, "Take the way off her first."
	elseif ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "Not in the middle of a fight."
	end
	settle(player, c, ship)
	ShipService.remove(ship.id, "moored")
	return true, "She is tied up."
end

---------------------------------------------------------------------- repairs and prayers at sea

function do_.mend(player, c)
	local ship = shipOf(player)
	if not ship or ShipService.riderAt(player) ~= ship.id then
		return false, "Not from here."
	elseif mending[player] then
		mending[player] = nil
		return true, nil
	elseif ship.state.t - ship.damage.lastHit < R.MendQuiet then
		return false, "Not while they are shooting at you."
	end
	local d = ship.damage
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, statsOf(player, c))
	if not job then
		return false, why
	end
	mending[player] = { done = 0, paid = 0 }
	return true, "Hands to repairs. Keep her slow."
end

local function mendBeat(player: Player, c: any, ship: any, dt: number)
	local m = mending[player]
	if not m then
		return
	end
	local d = ship.damage
	if ship.state.t - d.lastHit < R.MendQuiet or d.sinkingAt then
		mending[player] = nil
		say(player, "The repairs stop", "All hands to their posts.", true)
		return
	end
	m.done += ship.input.sail > 1 and dt * 0.4 or dt -- under more than battle sail the hands are busy aloft
	if m.done < Company.mendSeconds(c) then
		return
	end
	m.done = 0
	local stats = statsOf(player, c)
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, stats)
	if not job then
		mending[player] = nil
		say(player, "The repairs are done", why or "")
		return
	end
	m.paid += job.timber -- a good shipwright gets more than one step out of a baulk
	while m.paid >= 1 and c.hold.timber > 0 do
		m.paid -= 1
		c.hold.timber -= 1
	end
	c.hold.canvas -= job.canvas
	ShipService.world():patch(ship.id, job.hull, job.sails, job.mast)
	if job.mast then
		say(player, "A new mast stands", "It is shorter than the old one, and nobody says so.")
	end
end

function do_.petition(player, c, _, place)
	local ship = shipOf(player)
	if not ship or place.harbour then
		return false, "She listens out there, and nowhere else."
	end
	local ok, why = Company.petition(c, os.time())
	if not ok then
		return false, why
	elseif (hook("CountItem", player, "PathCoin") or 0) < 1 then
		return false, "It takes a Path Coin, a fish and your name. You have no coin."
	end
	hook("TakeItem", player, "PathCoin", 1)
	local out = {}
	Company.petitioned(c, os.time(), statsOf(player, c), out)
	report(player, c, out)
	return true, "Coin, fish and name. The water closes over all three."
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

-- These change what a ship at sea is made of: only with her tied up.
local ASHORE = { pickShip = true, raise = true, repair = true, upgrade = true, fit = true, unfit = true }

local function act(player: Player, what: any, args: any): (boolean, string?)
	local c = Service.state(player)
	if not c or type(what) ~= "string" or not allowed(player) then
		return false, "Not now."
	end
	args = type(args) == "table" and args or {}
	local place = Service.place(player)
	local own = do_[what]
	if own then
		return own(player, c, args, place)
	end
	if ASHORE[what] and shipOf(player) then
		return false, "Tie her up first."
	end
	local cost, why = Company.quote(c, what, args, place.harbour, place)
	if not cost then
		return false, why
	end
	local paid, short = pay(player, cost)
	if not paid then
		return false, short
	end
	local line = deliver(player, Company.apply(c, what, args, place.harbour))
	local ship = shipOf(player)
	if ship and (what == "hire" or what == "dismiss" or what == "story" or what == "choose") then
		ShipService.world():refit(ship.id, Company.stats(c), Company.fitted(c))
	end
	trim(player, c)
	return true, line
end

local function onAsk(player: Player, what: any, args: any): (boolean, string?, any)
	if what == "open" then
		return true, nil, allowed(player) and view(player) or nil
	end
	local ok, line = act(player, what, args)
	return ok, line, view(player)
end

---------------------------------------------------------------------- the clock at sea

local REGION = "region:"
local function beat(dt: number)
	for player, id in afloat do
		local c, ship = Service.state(player), ShipService.get(id)
		if c and ship and not ship.damage.sinkingAt then
			local place, stats = placeAt(ship.state.x, ship.state.z), statsOf(player, c)
			local out = Company.tick(c, place, dt, stats)
			local h, d = Company.hulk(c), ship.damage
			if h then
				h.hp, h.sl = d.health / d.maxHealth, d.sails / d.maxSails -- so that every save, also a sudden one, knows how she is
			end
			mendBeat(player, c, ship, dt)
			ship.mending = mending[player] ~= nil
			local region = (Sea.region(ship.state.x, ship.state.z))
			if region and Company.see(c, REGION .. region) then
				table.insert(out, { kind = "log" })
				say(player, "A new page in the log", "You have not sailed these waters before.")
			end
			if place.harbour and Company.see(c, place.harbour) then
				say(player, Data.Harbours[place.harbour].name, "A new page in the log.")
			end
			report(player, c, out)
			trim(player, c)
			local rate, why = Company.dreadRate(c, place, stats)
			tell:FireClient(player, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, place.harbour)
		end
	end
end

function Service.dread(player: Player, by: number)
	local c = Service.state(player)
	if c then
		local out = {}
		Company.addDread(c, by, out)
		report(player, c, out)
	end
end

local function watchShips()
	local h = ShipService.company
	function h.struck(ship, share)
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			local out = {}
			Company.struck(c, share, statsOf(player, c), out)
			report(player, c, out)
		end
	end
	function h.sunk(ship)
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			Company.sunk(c)
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			say(player, "She is gone", "The hold and half the hands with her. Any harbour can raise the hull.", true)
			Service.push(player)
		end
	end
	function h.removed(ship)
		local player = captains[ship.id]
		if player then
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			if player.Parent then
				Service.push(player)
			end
		end
	end
end

local function watchBeasts()
	local beasts = optional("LeviathanService")
	if not beasts then
		return
	end
	if beasts.Stage then
		beasts.Stage:Connect(function(_, stage, player)
			if stage == "mark" and player and afloat[player] then
				Service.dread(player, 12)
			end
		end)
	end
	if beasts.Ended then
		beasts.Ended:Connect(function(_, how, player)
			if player and how == "letgo" then
				Service.dread(player, -15)
			elseif player and how == "slain" then
				Service.dread(player, R.Killed)
			end
		end)
	end
end

---------------------------------------------------------------------- the harbour master's post

local function posts()
	local folder = Instance.new("Folder")
	folder.Name = "ShipHarbours"
	for id, h in Data.Harbours do
		local at = marker(h.at)
		if at then
			local p = Instance.new("Part")
			p.Name = id
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
			p.Size, p.Position = Vector3.new(2, 4, 2), at + Vector3.new(0, 2, 0)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText = "HarbourPrompt", "Your ship", h.name
			prompt.MaxActivationDistance, prompt.RequiresLineOfSight = R.Desk, false
			prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
			prompt.Triggered:Connect(function(player)
				tell:FireClient(player, "Open")
			end)
			prompt.Parent = p
			p.Parent = folder
		end
	end
	folder.Parent = workspace
end

---------------------------------------------------------------------- F2: ServerStorage.CompanyAdmin:Invoke(op, player, args) -> { ok, msg } or the catalog

local admin: { [string]: (Player, any, any) -> string } = {}
function admin.ship(_, c, args)
	if not c.ships[args.id] then
		Company.apply(c, "buyShip", { id = args.id }, nil)
	end
	c.ship = args.id
	return ShipConfig.hull(args.id).name .. " is yours."
end
function admin.officer(_, c, args)
	local def = Data.Officers[args.id]
	local there = Company.officerAt(c, def.post)
	if there and there ~= args.id then
		c.past[there], c.offs[there] = c.offs[there], nil
	end
	c.gone[args.id] = nil
	c.offs[args.id] = c.offs[args.id] or { ch = 0, path = nil, since = c.sound }
	return def.name .. " is aboard."
end
function admin.chapter(_, c, args)
	local o = c.offs[args.id]
	if not o then
		return "Not aboard."
	end
	o.path = nil
	o.ch = (o.ch + 1) % (#Data.Officers[args.id].chapters + 1)
	return ("Chapter %d."):format(o.ch)
end
function admin.fill(_, c)
	c.hands = Company.quarters(c)
	local each = math.floor(Company.room(c) / 4)
	for id in c.hold do
		c.hold[id] = each
	end
	return "Hold and berths are full."
end
function admin.level(_, c)
	local h = Company.hulk(c)
	for key, up in ShipConfig.Upgrades do
		h.lv[key] = (h.lv[key] or 0) >= up.levels and 0 or up.levels
	end
	return h.lv.Hull > 0 and "Every upgrade is done." or "Every upgrade is gone."
end
function admin.dread(player, c, args)
	Service.dread(player, args.by or 25)
	return ("Dread %d."):format(c.dread)
end
function admin.log(_, c)
	c.sound += 5
	return "Five more pages in the log."
end
function admin.launch(player, c, _)
	local ok, why = do_.launch(player, c, {}, { harbour = "sirens_end" })
	return ok and "She lies ahead." or why or "Not possible."
end
function admin.reset(player, _)
	if shipOf(player) then
		ShipService.remove(afloat[player], "admin")
	end
	host.current(player).ship = Company.new()
	cleaned[player] = nil
	return "No ship, no crew, no debts."
end

local function onAdmin(op: string, player: Player, args: any): any
	if op == "catalog" then
		local officers = {}
		for _, id in Data.OfficerOrder do
			local o = Data.Officers[id]
			table.insert(officers, { id = id, name = o.name, post = Data.Posts[o.post].name })
		end
		return { officers = officers, hulls = ShipConfig.HullOrder }
	end
	local c, fn = Service.state(player), admin[op]
	args = type(args) == "table" and args or {}
	if not c or not fn then
		return { ok = false, msg = "Play a character first." }
	elseif op == "ship" and not Data.Ships[args.id] or (op == "officer" or op == "chapter") and not Data.Officers[args.id] then
		return { ok = false, msg = "No such thing." }
	elseif op ~= "ship" and op ~= "reset" and not c.ship then
		return { ok = false, msg = "Take a ship first." }
	end
	local msg = fn(player, c, args)
	local ship = shipOf(player)
	if ship then
		ShipService.world():refit(ship.id, Company.stats(c), Company.fitted(c))
	end
	trim(player, c)
	Service.push(player)
	return { ok = true, msg = msg }
end

function Service.start()
	if tell then
		return
	end
	local beasts = ReplicatedStorage:FindFirstChild("Leviathans")
	local items = beasts and beasts:FindFirstChild("LeviathanItems")
	if items then
		local I = require(items) :: any
		Company.learn(I.Fittings, I.Items)
	end
	local folder = Instance.new("Folder")
	folder.Name = "CompanyRemotes"
	ask = Instance.new("RemoteFunction")
	ask.Name = "Ask"
	ask.OnServerInvoke = onAsk
	ask.Parent = folder
	tell = Instance.new("RemoteEvent")
	tell.Name = "Tell"
	tell.Parent = folder
	folder.Parent = ReplicatedStorage
	watchShips()
	watchBeasts()
	posts()
	local bind = Instance.new("BindableFunction")
	bind.Name = "CompanyAdmin"
	bind.OnInvoke = onAdmin
	bind.Parent = ServerStorage
	Players.PlayerRemoving:Connect(function(player)
		local id = afloat[player]
		if id then
			captains[id] = nil
		end
		afloat[player], mending[player], budget[player], cleaned[player], whisperAt[player] = nil, nil, nil, nil, nil
	end)
	local since: number = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= 1 / R.TickHz then
			beat(since)
			since = 0
		end
	end)
end

return Service
