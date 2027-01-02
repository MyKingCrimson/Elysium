--!strict
-- Purpose: owns each character's ship's company on the server: saving (field `ship` of the character), harbours, putting to sea, mooring, the clock at sea, paying.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig, ShipSim, ShipWaters, HarbourBerths), ShipService, CraftService (gold), hooks GiveItem / TakeItem / CountItem, ShipWaters; optional LeviathanService, Leviathans.LeviathanItems, SeaFavourService.
-- Public: CompanyService.init({ current, notify }), .start(), .state(player) -> Company.C?, .place(player) -> Place, .push(player), .dread(player, by); hook ServerStorage.CompanyAdmin.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local Company = require(Ships:WaitForChild("Company")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any
local MusterService = require(ServerScriptService:WaitForChild("MusterService")) :: any

local R = Data.Rules
local POST = Data.Post -- the mooring post at a landing nobody has built up yet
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
local lostAway: { [number]: string } = {} -- user id -> the hull that went down while its captain had no connection
local budget: { [Player]: { left: number, at: number } } = {}
local met: { [Player]: { [string]: number } } = {} -- how often a deed against one and the same foe has counted this session
local fresh: { [Player]: number } = {} -- deeds counted since the captain's book was last sent
local IDLE = 8 -- seconds without a blow of the hammer until a player's repairs count as laid down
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

-- The harbour or landing somebody stands or lies at (HarbourBerths.Places), or nil.
local function pierAt(x: number, y: number, z: number): any
	return HarbourBerths.at(x, y, z)
end

-- Where a harbour's book lies: at its marker on the map, else on the ground at the spot the data names.
local function deskOf(p: any): Vector3
	local at = p.at and marker(p.at)
	if at then
		return at
	end
	local x, y, z = p.desk[1], p.desk[2], p.desk[3]
	local hit = p.post and workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -80, 0))
	return hit and hit.Position or Vector3.new(x, y, z)
end

local function isNight(): boolean
	local h = Lighting.ClockTime
	return h < 5.6 or h > 19
end

local function shipOf(player: Player): any
	local id = afloat[player]
	return id and ShipService.get(id) or nil
end

-- harbour: one with a yard (CompanyData.Harbours). pier: any place where a ship can be had and tied up, above or below; pierName: what it is called.
local function placeAt(x: number, y: number, z: number): any
	local sea, pier = ShipWaters.of(y), pierAt(x, y, z)
	local beasts = sea == ShipWaters.upper and optional("LeviathanService")
	local near: { any } = beasts and beasts.near and beasts.near(x, z, R.BeastRange) or {}
	return {
		deep = sea.deepness(x, z), shore = (sea.shore(x, z)), night = isNight(), beast = #near > 0,
		harbour = pier and Data.Harbours[pier.id] and pier.id or nil, pier = pier and pier.id or nil, pierName = pier and pier.name or nil,
	}
end

-- The ship counts when she is out and the captain is aboard; otherwise the captain's own two feet.
function Service.place(player: Player): any
	local ship = shipOf(player)
	if ship and ShipService.riderAt(player) == ship.id then
		return placeAt(ship.state.x, ship.state.y, ship.state.z)
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and placeAt(root.Position.X, root.Position.Y, root.Position.Z) or { deep = 0, shore = 0, night = false, harbour = nil, beast = false }
end

---------------------------------------------------------------------- what the client sees

local function view(player: Player, crewed: boolean?): any
	local c = Service.state(player)
	if not c then
		return nil
	end
	local place, stats, ship = Service.place(player), statsOf(player, c), shipOf(player)
	local rate, why = Company.dreadRate(c, place, stats)
	if crewed then
		-- one of the crew reads the captain's book, without the captain's purse and pack
		return {
			c = c, place = place, rate = rate, why = why, gold = 0, have = {}, parts = {}, crew = player.DisplayName,
			out = ship and { id = ship.id, hp = ship.damage.health / ship.damage.maxHealth, sl = ship.damage.sails / ship.damage.maxSails, mast = ship.damage.mast } or nil,
			mending = mending[player] ~= nil, wages = Company.wages(c), prayed = 0,
		}
	end
	-- nobody is on her and she lies at another harbour, on the other sea or far out: from a pier she can be called
	place.away = ship ~= nil and place.pier ~= nil and not ShipService.peopled(ship.id) and (pierAt(ship.state.x, ship.state.y, ship.state.z) or {}).id ~= place.pier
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

-- Whose company somebody serves in just now, if it is not their own: the captain, and whether they are mate there.
local function captainOf(player: Player): (Player?, boolean)
	local ship, sailor = MusterService.serving(player)
	local captain = ship and captains[ship.id]
	if captain and captain ~= player then
		return captain, sailor.rank == "mate"
	end
	return nil, false
end

function Service.push(player: Player)
	local captain = captainOf(player)
	local v = captain and view(captain, true) or not captain and view(player)
	if v then
		tell:FireClient(player, "State", v)
	end
end

local function say(player: Player, title: string, text: string, warn: boolean?)
	tell:FireClient(player, "Say", title, text, warn == true)
end

-- What happens to the ship is everybody's business who sails on her.
local function sayAll(player: Player, title: string, text: string, warn: boolean?)
	say(player, title, text, warn)
	local ship = shipOf(player)
	for _, p in ship and MusterService.crew(ship) or {} do
		if p ~= player then
			say(p, title, text, warn)
		end
	end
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
				local voices = {}
				for id in c.offs do
					if Data.Voices[id] and Data.Voices[id][e.band] then
						table.insert(voices, id)
					end
				end
				if #voices > 0 then
					local id = voices[math.random(#voices)]
					sayAll(player, Data.Officers[id].name, Data.Voices[id][e.band], e.band >= 3)
				else
					sayAll(player, Data.Bands[e.band].name, lines[math.random(#lines)], e.band >= 3)
				end
			end
			tell:FireClient(player, "Band", e.band)
		elseif e.kind == "hungry" then
			sayAll(player, "The stores are gone", "They look at the empty barrels, and then at you.", true)
		elseif e.kind == "low" then
			sayAll(player, "Three barrels left", "Bread and water for a little while yet.")
		elseif e.kind == "dark" then
			sayAll(player, "The lantern is out", "There is no oil left to feed it.", true)
		elseif e.kind == "lost" then
			sayAll(player, e.hands == 1 and "A hand is lost" or e.hands .. " hands are lost", c.hands .. " still stand.", true)
		elseif e.kind == "steadied" then
			sayAll(player, Data.Officers[e.officer].name .. " stands between you", "It was close. It will not work twice on this voyage.", true)
		elseif e.kind == "break" then
			sayAll(player, "They will not go on", e.hands .. " take the boat. For a while nobody answers the wheel.", true)
			if ship then
				local who = ship.helm
				local world = ShipService.world()
				ShipService.freeHelm(ship)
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
		MusterService.effects(ship)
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

local do_: { [string]: (Player, any, any, any, Player?) -> (boolean, string?) } = {}

-- The harbour nearest to a place, in the same sea, that has room for her; hullId nil: the nearest at all.
local function nearestPier(x: number, y: number, z: number, hullId: string?): (any, number)
	local best, far, water = nil :: any, math.huge, ShipWaters.of(y)
	for _, p in HarbourBerths.Places do
		local d = (p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2
		if d < far and ShipWaters.of(p.desk[2]) == water and (not hullId or #HarbourBerths.berths(p, hullId) > 0) then
			best, far = p, d
		end
	end
	return best, math.sqrt(far)
end

-- "Hearthholm wharf lies 800 studs to the north."
local function wayTo(p: any, x: number, z: number): string
	local d = math.sqrt((p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2)
	return ("%s lies %d studs to the %s."):format(p.name, math.round(d / 10) * 10, HarbourBerths.whence(x, z, p.desk[1], p.desk[3]))
end

local bringIn: (player: Player, c: any, ship: any) -> (boolean, string?) -- below, beside what it is made of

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
			local was = ship.book
			if was and was ~= c then
				-- the crew sailed on without them: what they used is used
				c.hold.oil, c.hands = math.min(c.hold.oil, was.hold.oil), math.min(c.hands, was.hands)
			end
			ship.book = c
		end
	end
end

-- " The sand across the bay lies dry ...": how long until she can leave a harbour with a bar. Asked of the sea itself, so it falls silent where a channel is dug.
local function barred(pier: any, hullId: string): string
	local bar = pier.bar
	if not bar then
		return ""
	end
	local sea, now, need = ShipWaters.of(pier.desk[2]), workspace:GetServerTimeNow(), ShipConfig.hull(hullId).draft + R.BarClear
	for wait_ = 0, R.BarLook, R.BarStep do
		if sea.depth(bar[1], bar[2], now + wait_) >= need then
			return if wait_ == 0 then "" else (" A sand bar closes this bay until the water rises: about %d min."):format(math.ceil(wait_ / 60))
		end
	end
	return " A sand bar closes this bay to a ship of her draught."
end

function do_.launch(player, c, _, place)
	local h = Company.hulk(c)
	adopt(player, c)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pier = root and pierAt(root.Position.X, root.Position.Y, root.Position.Z)
	if not h then
		return false, "You have no ship yet. A yard will sell you one."
	elseif not root then
		return false, "Not now."
	elseif not pier then
		local near = nearestPier(root.Position.X, root.Position.Y, root.Position.Z)
		return false, near and wayTo(near, root.Position.X, root.Position.Z) or "No harbour near here."
	end
	-- still out somewhere, on this sea or the other: with nobody aboard the hands bring her in first
	local out = shipOf(player)
	if out then
		if pierAt(out.state.x, out.state.y, out.state.z) == pier then
			return false, "She is here already. " .. ShipService.lies(player, out) .. "."
		elseif ShipService.peopled(out.id) then
			return false, "She is at sea, and there are people aboard her."
		end
		local ok, why = bringIn(player, c, out)
		if not ok then
			return false, why
		end
	end
	if h.down then
		return false, "She lies on the bottom. Raise her first."
	elseif h.hp <= ShipConfig.Combat.Crippled then
		return false, "She would not reach the harbour mouth. Have her repaired."
	end
	local at, yaw = ShipService.berth(c.ship, pier, root.Position)
	local before = ""
	if not at then
		-- she does not fit in here at all (the great ones in Vessina's walled basin): the next harbour takes her
		local other = nearestPier(root.Position.X, root.Position.Y, root.Position.Z, c.ship)
		if other then
			before = ("She is too long for %s and waits at %s. "):format(pier.name, other.name)
			at, yaw = ShipService.berth(c.ship, other, nil)
		end
	end
	if not at then
		return false, ("%s has no water that carries her."):format(pier.name)
	end
	local ship = ShipService.spawn(c.ship, at, yaw, {
		owner = player, stats = Company.stats(c), hp = h.hp, sl = h.sl,
		spend = spender(player, c), fit = Company.fitted(c),
	})
	ShipService.sails(player, ship)
	afloat[player], captains[ship.id], ship.book = ship.id, player, c
	c.away = 0
	ShipService.boons(ship.id)
	trim(player, c)
	ShipService.show(player, ship)
	local where, far = ShipService.lies(player, ship)
	local rowed = before == "" and far > R.RowFrom
	if rowed then
		ShipService.rowOut(player, ship)
	end
	return true, before .. where .. (if rowed then ", in the deep water. Your hands row you out to her." else ". Climb her side.") .. (if pier.closed and before == "" then " These walls have no way out to the sea: for a voyage, launch at another harbour." else "") .. (if before == "" then barred(pier, c.ship) else "")
end

-- A deed for the small works. The same foe counts once (bolts a few times more), so that two friends cannot earn anything off each other all evening.
local function deed(player: Player, c: any, work: string, by: number, foe: any?)
	if foe then
		local list = met[player] or {}
		met[player] = list
		local key = work .. ":" .. (foe.owner and "p" .. foe.owner.UserId or foe.id)
		if (list[key] or 0) >= (work == "BoltRacks" and R.WorkHits or 1) then
			return
		end
		list[key] = (list[key] or 0) + 1
	end
	local step = Company.deed(c, work, by)
	if by == 1 then
		fresh[player] = fresh[player] or os.clock()
	end
	if step then
		say(player, Data.Works[work].name, "Earned by what you did out here. Any yard can fit it.")
		fresh[player] = 0
	end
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
	deed(player, c, "LashedBarrels", 1)
	local wages, bank = Company.wages(c), craft()
	local paid = wages == 0 or bank ~= nil and bank.spendGold(player, wages)
	local left = Company.dock(c, paid)
	if paid then
		say(player, "The hands are paid", wages .. " gold. The voyage goes into the log.")
	else
		say(player, "You cannot pay them", left .. " hands walk down the pier and do not look back.", true)
	end
end

-- The captain drowned or swam ashore, and she lies out there with nobody on her.
function bringIn(player: Player, c: any, ship: any): (boolean, string?)
	if ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "She is under fire out there. Nobody can bring her in yet."
	elseif ship.damage.sinkingAt or ship.gone then
		return false, "She is going down. Nobody can reach her."
	end
	settle(player, c, ship)
	ShipService.remove(ship.id, "moored")
	return true, nil
end

function do_.moor(player, c, _, place)
	local ship = shipOf(player)
	if not ship then
		return false, "She is not at sea."
	elseif place.pier and not ShipService.peopled(ship.id) then
		local ok, why = bringIn(player, c, ship)
		if not ok then
			return false, why
		end
		return true, "Your hands have brought her in."
	elseif not place.pier or (pierAt(ship.state.x, ship.state.y, ship.state.z) or {}).id ~= place.pier then
		local near = nearestPier(ship.state.x, ship.state.y, ship.state.z)
		return false, "Bring her to a pier first. " .. (near and wayTo(near, ship.state.x, ship.state.z) or "")
	elseif math.abs(ship.state.u) > R.MoorSpeed then
		return false, "Take the way off her first."
	elseif ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "Not in the middle of a fight."
	end
	settle(player, c, ship)
	local home = pierAt(ship.state.x, ship.state.y, ship.state.z)
	local out = (ship.state.x - home.desk[1]) ^ 2 + (ship.state.z - home.desk[3]) ^ 2 > R.RowFrom ^ 2
	ShipService.remove(ship.id, "moored")
	return true, out and "She is tied up. Her boat has set you ashore." or "She is tied up."
end

---------------------------------------------------------------------- repairs and prayers at sea

-- by: the mate, when the order is theirs
function do_.mend(player, c, _, _, by)
	local ship = shipOf(player)
	if not ship or ShipService.riderAt(by or player) ~= ship.id then
		return false, "Not from here."
	elseif mending[player] then
		mending[player] = nil
		return true, nil
	elseif ship.state.t - ship.damage.lastHit < R.MendQuiet then
		return false, "Not while they are shooting at you."
	end
	local d = ship.damage
	local m = MusterService.of(ship.id)
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, statsOf(player, c), m ~= nil and m.at.mend ~= nil)
	if not job then
		return false, why
	end
	mending[player] = { done = 0, paid = 0, stroke = os.clock() }
	local holder = m and m.at.mend and Players:GetPlayerByUserId(m.at.mend)
	if holder and holder ~= (by or player) then
		ShipService.send(holder, "order", "mend")
	end
	return true, holder and "The word goes to the repairs. Keep her slow." or "Hands to repairs. Keep her slow."
end

-- A player's hammer at the repairs. It starts the work by itself; the hold and the rules are the same as for the hands.
local function stroke(ship: any): (boolean, string?)
	local player = captains[ship.id]
	local c = player and Service.state(player)
	if not c then
		return false, nil
	end
	local m = mending[player]
	if not m then
		if ship.state.t - ship.damage.lastHit < R.MendQuiet then
			return false, "Not while they are shooting at you."
		end
		local d = ship.damage
		local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, statsOf(player, c), true)
		if not job then
			return false, why
		end
		m = { done = 0, paid = 0, own = true }
		mending[player] = m
	end
	m.stroke = os.clock()
	return true, nil
end

-- what simply passes: minutes under full sail, minutes in the dark, fires gone out
local function deedBeat(player: Player, c: any, ship: any, place: any, dt: number)
	if place.harbour == nil and ship.input.sail >= ShipConfig.MostSail and math.abs(ship.state.u) > R.MoorSpeed then
		deed(player, c, "RunningGear", dt / 60)
	end
	if place.harbour == nil and place.night then
		deed(player, c, "DeckLamps", dt / 60)
	end
	local burns = ship.damage.burning > 0
	if ship.ablaze and not burns then
		deed(player, c, "SandBuckets", 1)
	end
	ship.ablaze = burns
	if fresh[player] and os.clock() - fresh[player] > R.WorkTell then
		fresh[player] = nil
		Service.push(player)
	end
end

local function mendBeat(player: Player, c: any, ship: any, dt: number)
	local m = mending[player]
	if not m then
		return
	end
	local d = ship.damage
	if ship.state.t - d.lastHit < R.MendQuiet or d.sinkingAt then
		mending[player] = nil
		sayAll(player, "The repairs stop", "All hands to their posts.", true)
		return
	end
	local crew = MusterService.of(ship.id)
	local manned = crew ~= nil and crew.at.mend ~= nil
	local idle = os.clock() - (m.stroke or 0)
	if manned and idle > IDLE or not manned and m.own then
		mending[player] = nil -- the hammer was laid down; the captain's order would keep the hands at it
		return
	elseif manned and idle > Muster.Rules.Stroke then
		return
	end
	m.done += ship.input.sail > 1 and dt * 0.4 or dt -- under more than battle sail the hands are busy aloft
	if m.done < Company.mendSeconds(c, manned) then
		return
	end
	m.done = 0
	local stats = statsOf(player, c)
	local job, why = Company.mendCost(c, d.health / d.maxHealth, d.sails / d.maxSails, d.mast, stats, manned)
	if not job then
		mending[player] = nil
		sayAll(player, "The repairs are done", why or "")
		return
	end
	m.paid += job.timber -- a good shipwright gets more than one step out of a baulk
	while m.paid >= 1 and c.hold.timber > 0 do
		m.paid -= 1
		c.hold.timber -= 1
	end
	c.hold.canvas -= job.canvas
	ShipService.world():patch(ship.id, job.hull, job.sails, job.mast)
	deed(player, c, "Caulking", 1)
	if job.mast then
		sayAll(player, "A new mast stands", "It is shorter than the old one, and nobody says so.")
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
local ASHORE = { pickShip = true, raise = true, repair = true, upgrade = true, fit = true, unfit = true, work = true }

local MATE = { lamp = true, mend = true } -- what a mate may order on the captain's ship

local function act(from: Player, what: any, args: any): (boolean, string?)
	if type(what) ~= "string" or not allowed(from) then
		return false, "Not now."
	end
	-- aboard somebody else's ship the book is the captain's
	local captain, mate = captainOf(from)
	local player = captain or from
	if captain and not (mate and MATE[what]) then
		return false, mate and "That is the captain's to say." or "The captain or the mate says that."
	end
	local c = Service.state(player)
	if not c then
		return false, "Not now."
	end
	args = type(args) == "table" and args or {}
	local place = Service.place(player)
	local own = do_[what]
	if own then
		return own(player, c, args, place, from)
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
	local function book(): any
		local captain = captainOf(player)
		return captain and view(captain, true) or not captain and view(player) or nil
	end
	if what == "open" then
		return true, nil, allowed(player) and book() or nil
	end
	local ok, line = act(player, what, args)
	return ok, line, book()
end

---------------------------------------------------------------------- the clock at sea

local REGION = "region:"
-- Captains whose connection came back while a crew kept the ship, and those whose ship did not wait for them.
local function returns()
	for id, ship in ShipService.world().ships do
		if ship.owner and not ship.left and not captains[id] and ship.owner.Parent then
			local c = Service.state(ship.owner)
			if c then
				adopt(ship.owner, c)
				trim(ship.owner, c)
				Service.push(ship.owner)
			end
		end
	end
	if next(lostAway) == nil then
		return
	end
	for _, player in Players:GetPlayers() do
		local c = lostAway[player.UserId] and Service.state(player)
		if c then
			if c.ship == lostAway[player.UserId] then
				Company.sunk(c)
				say(player, "She is gone", "She went down while you were away.", true)
			end
			lostAway[player.UserId] = nil
		end
	end
end

local function beat(dt: number)
	returns()
	for player, id in afloat do
		local c, ship = Service.state(player), ShipService.get(id)
		if c and ship and not ship.damage.sinkingAt then
			local place, stats = placeAt(ship.state.x, ship.state.y, ship.state.z), statsOf(player, c)
			local out = Company.tick(c, place, dt, stats)
			local h, d = Company.hulk(c), ship.damage
			if h then
				h.hp, h.sl = d.health / d.maxHealth, d.sails / d.maxSails -- so that every save, also a sudden one, knows how she is
			end
			mendBeat(player, c, ship, dt)
			deedBeat(player, c, ship, place, dt)
			ship.mending = mending[player] ~= nil
			local region = (ShipWaters.of(ship.state.y).region(ship.state.x, ship.state.z))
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
			local function tick(to: Player, at: any)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, at.harbour, Company.quarters(c), at.pier, at.pierName)
			end
			tick(player, if ShipService.riderAt(player) == ship.id then place else Service.place(player)) -- ashore, the book is about the pier under the captain's own feet
			for _, p in MusterService.crew(ship) do
				if p ~= player then
					tick(p, place)
				end
			end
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
	h.stroke = stroke
	h.aboard, h.ashore = Service.push, Service.push -- the book in their hands: the captain's, or their own again
	function h.refresh(ship): boolean
		local player = captains[ship.id]
		local c = player and Service.state(player)
		if c then
			trim(player, c)
		end
		return c ~= nil
	end
	-- where somebody stands dry at the nearest harbour of her sea
	function h.pier(x: number, z: number, y: number?): Vector3?
		local p = nearestPier(x, y or 0, z)
		return p and deskOf(p) or nil
	end
	function h.deed(ship, work, by, foe)
		local player = ship and captains[ship.id]
		local c = player and Service.state(player)
		if c then
			deed(player, c, work, by, foe)
		end
	end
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
			say(player, "She is gone", "The hold and half the hands with her. Any harbour or landing can raise the hull.", true)
			Service.push(player)
		elseif not player and ship.owner and ship.book then
			lostAway[ship.owner.UserId] = ship.hull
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

-- A place the map has built nothing at yet: a mooring post with a lamp, so that one sees from the slope where the boats come in.
local function mooringPost(at: Vector3, parent: Instance)
	local function piece(name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, CFrame.new(at) * cf, colour, material
		p.Anchored, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false
		p.Parent = parent
		return p
	end
	piece("Post", Vector3.new(1.1, 13, 1.1), CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0.3, 0.03), POST.Wood, Enum.Material.Wood)
	piece("Arm", Vector3.new(3.4, 0.45, 0.5), CFrame.new(1.2, 7.9, 0), POST.Wood, Enum.Material.Wood)
	piece("Rope", Vector3.new(1.6, 1.1, 1.6), CFrame.new(0, 2.2, 0), POST.Rope, Enum.Material.Fabric)
	local lamp = piece("Lamp", Vector3.new(0.8, 1.1, 0.8), CFrame.new(2.5, 6.9, 0), POST.Light, Enum.Material.Neon)
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = POST.Light, 26, 1.1, false
	light.Parent = lamp
end

-- The ship's book opens at every harbour, pier and landing; where the harbour lies under a town, in the town too.
local function posts()
	local folder = Instance.new("Folder")
	folder.Name = "ShipHarbours"
	local function desk(id: string, name: string, at: Vector3)
		local p = Instance.new("Part")
		p.Name = id
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
		p.Size, p.Position = Vector3.new(2, 4, 2), at + Vector3.new(0, 2, 0)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText = "HarbourPrompt", "Your ship", name
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight = R.Desk, false
		prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
		prompt.Triggered:Connect(function(player)
			tell:FireClient(player, "Open")
		end)
		prompt.Parent = p
		p.Parent = folder
	end
	for _, place in HarbourBerths.Places do
		local at = deskOf(place)
		if place.post then
			mooringPost(at, folder)
		end
		desk(place.id, place.name, at)
		local town = place.town and marker(place.town[1])
		if town then
			desk(place.id, place.name, town)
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
function admin.works(_, c)
	local h = Company.hulk(c)
	local step = ((h.work.Caulking or 0) + 1) % 4
	for id, w in Data.Works do
		h.work[id], c.deeds[id] = step > 0 and step or nil, step > 0 and w.need[step] or nil
	end
	return step > 0 and ("Every small work at step %d."):format(step) or "Every small work is gone."
end
function admin.deeds(_, c)
	for id, w in Data.Works do
		local next_ = w.need[math.min(3, Company.earned(c, id) + 1)]
		c.deeds[id] = next_
	end
	return "The next step of every small work is earned. Pay for it at a yard."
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
	return why or ok and "She lies ahead." or "Not possible."
end
function admin.nohands(_, c)
	c.hands = 0
	return "Not a hired hand aboard. Players at the posts make up for them."
end
function admin.post(player, _, args)
	return MusterService.stand(player, args.id)
end
function admin.over(player, _)
	return MusterService.over(player)
end
function admin.prize(player, _)
	local ship = MusterService.serving(player)
	if not ship then
		return "Stand on a ship as one of her crew first."
	end
	MusterService.share(ship, { ShipTimber = 6, SailCanvas = 4, WhaleOil = 3 })
	return "Six timber, four sailcloth, three oil: shared out."
end
function admin.reset(player, _)
	if shipOf(player) then
		ShipService.remove(afloat[player], "admin")
	end
	host.current(player).ship = Company.new()
	cleaned[player] = nil
	return "No ship, no crew, no debts."
end

local CREW = { post = true, over = true, prize = true } -- these also work on somebody else's ship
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
	elseif not CREW[op] and op ~= "ship" and op ~= "reset" and not c.ship then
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
		afloat[player], mending[player], budget[player], cleaned[player], whisperAt[player], met[player], fresh[player] = nil, nil, nil, nil, nil, nil, nil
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
