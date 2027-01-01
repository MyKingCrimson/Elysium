--!strict
-- Purpose: the job Sailing (sailing and diving in one): what earns its XP, its permanent perks, and the sailing cards that need the sea. The ship and dive scripts each ask one small question here.
-- Dependencies: ProgressionService (perks, cards), ProgressionConfig.Jobs.Sailing (numbers), SkillService (XP). ShipService, MusterService, DiveService and LeviathanService are looked up when needed, so a place without them still runs.
-- Public API: start, launched(ship, harbour), moored(ship, harbour), page(player), beat(ship, place), stats(player, stats, shipId), wages(player, gold), boarded(player, shipId, before), found(player, site), atSea(player, x, z),
--   still(player), depth(player), bag(player, kind, share), pearls(player, kindId), rope(player) -> ok, words, guarded(player) -> share of damage taken.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local N = C.Jobs.Sailing

local J = {}
local random = Random.new()
function J.roll(): number return random:NextNumber() end -- the tests put their own here

local has = PROG.jobPerk
local found: { [string]: any } = {}
local function service(name: string): any
	if found[name] == nil then
		local m = ServerScriptService:FindFirstChild(name)
		if not m then return nil end
		found[name] = require(m) :: any
	end
	return found[name]
end
local function shared(folder: string, name: string): any
	local f = ReplicatedStorage:FindFirstChild(folder)
	local m = f and f:FindFirstChild(name)
	return m and require(m :: ModuleScript) :: any or nil
end

---------------------------------------------------------------------------
-- XP. Nothing is paid for time: a ship at anchor teaches nobody anything.
---------------------------------------------------------------------------
local function earn(player: Player, amount: number)
	if player.Parent and amount > 0 then service("SkillService").addXP(player, "Sailing", amount) end
end
-- a beginner on a great ship learns what a beginner can: the step of the ladder a level stands on
local function step(player: Player, opens: { number }, at: number): number
	local level, top = service("SkillService").level(player, "Sailing"), 1
	for i, from in ipairs(opens) do if level >= from then top = i end end
	return math.clamp(at, 1, top)
end

-- the same class of prize pays less each time, and is whole again after a rest
local tired: { [Player]: { [string]: { n: number, at: number } } } = setmetatable({}, { __mode = "k" }) :: any
local function fresh(player: Player, what: string): number
	local mine = tired[player] or {}
	tired[player] = mine
	local t = mine[what]
	if not t or os.clock() - t.at > N.Rest then
		t = { n = 0, at = 0 }
		mine[what] = t
	end
	t.n += 1
	t.at = os.clock()
	return math.max(N.Least, N.Again ^ (t.n - 1))
end

type Hand = { player: Player, served: number, captain: boolean }
local function crewOf(ship: any): { Hand }
	local out: { Hand } = {}
	local muster = service("MusterService")
	local m = muster and muster.of(ship.id)
	for id, sailor in pairs(m and m.roll or {}) do
		local p = Players:GetPlayerByUserId(id)
		if p then table.insert(out, { player = p, served = sailor.served, captain = m.captain == id }) end
	end
	if #out == 0 and ship.owner and ship.owner.Parent then table.insert(out, { player = ship.owner, served = math.huge, captain = true }) end
	return out
end
local function tier(hull: string): number
	local config = shared("Ships", "ShipConfig")
	return config and config.hull(hull).tier or 1
end

-- put to sea from a pier; brought home to one. A voyage counts the straight way between two piers, or the way out to the furthest point when she comes back to the same one.
function J.launched(ship: any, harbour: string?)
	ship.job = { from = harbour, x = ship.state.x, z = ship.state.z, far = 0, rough = 0, n = 0, at = os.clock() }
end
function J.beat(ship: any, place: any)
	local v = ship.job
	if not v then return end
	local far = math.sqrt((ship.state.x - v.x) ^ 2 + (ship.state.z - v.z) ^ 2)
	v.far = math.max(v.far, far)
	v.rough += place.deep + (place.night and 0.5 or 0)
	v.n += 1
	if v.n % N.LookEvery == 1 then
		for _, h in ipairs(crewOf(ship)) do J.atSea(h.player, ship.state.x, ship.state.z, true) end
	end
end
function J.moored(ship: any, harbour: string?)
	local v = ship.job
	ship.job = nil -- once
	if not v then return end
	local way = harbour ~= v.from and math.sqrt((ship.state.x - v.x) ^ 2 + (ship.state.z - v.z) ^ 2) or v.far
	if way < N.VoyageFrom then return end
	local wild = 1 + N.Rough * math.min(1, v.n > 0 and v.rough / v.n or 0)
	local time = math.max(1, os.clock() - v.at)
	for _, h in ipairs(crewOf(ship)) do
		if h.captain or h.served >= N.Serve then
			earn(h.player, way * N.Voyage[step(h.player, N.Ships, tier(ship.hull))] * wild * (h.captain and 1 or math.min(1, h.served / time)))
		end
	end
end
-- a harbour or a sea that was never seen before: a page in the log
function J.page(player: Player) earn(player, N.Page) end

-- a ship taken or sunk, a leviathan brought down: everybody aboard who had a part in it, the same for each
local function prize(ship: any, kind: string, hull: string?, list: { number })
	for _, h in ipairs(crewOf(ship)) do
		if h.captain or h.served >= N.Serve then
			earn(h.player, list[step(h.player, N.Ships, hull and tier(hull) or #list)] * fresh(h.player, kind .. (hull or "")))
		end
	end
end

---------------------------------------------------------------------------
-- Ships: Trim Sails, Good Pay, Sing Them On, First Aboard, Safety Line
---------------------------------------------------------------------------
-- stats: the multipliers of a ship or her company, made new for this question
function J.stats(captain: Player, stats: { [string]: number }, shipId: number?): { [string]: number }
	if has(captain, "Trim Sails") then stats.turn = (stats.turn or 1) * N.TrimSails end
	local muster = shipId and service("MusterService")
	local m = muster and muster.of(shipId)
	for _, id in pairs(m and m.at or {}) do
		local p = Players:GetPlayerByUserId(id)
		if p and PROG.awake(p, "SingThemOn") then
			stats.dread = (stats.dread or 1) * N.SingThemOn
			break -- one voice is enough
		end
	end
	return stats
end
function J.wages(captain: Player, gold: number): number
	return has(captain, "Good Pay") and math.ceil(gold * N.GoodPay) or gold
end

local guards: { [Player]: { till: number, again: number } } = setmetatable({}, { __mode = "k" }) :: any
-- before: the ship they stood on until now, or nil out of the water or off a pier
function J.boarded(player: Player, shipId: number?, _before: number?)
	local ships, muster = service("ShipService"), service("MusterService")
	local ship = shipId and ships and ships.get(shipId)
	if not ship or ship.owner == player or not PROG.awake(player, "FirstAboard") then return end
	local m = muster and muster.of(shipId)
	if m and m.roll[player.UserId] then return end
	if not ship.owner and not ship.captain then return end -- nobody's ship
	local g, t = guards[player], os.clock()
	if g and t < g.again then return end
	guards[player] = { till = t + N.FirstAboard.time, again = t + N.FirstAboard.every }
end
function J.guarded(player: Player?): number
	local g = player and guards[player]
	return g and os.clock() < g.till and 1 - N.FirstAboard.less or 1
end

function J.rope(player: Player): (boolean, string?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ships, muster = service("ShipService"), service("MusterService")
	if not (char and root and ships and muster) or not char:GetAttribute("SeaSwim") then return false, "You are not overboard." end
	local deck, sim, config = shared("Ships", "ShipDeck"), shared("Ships", "ShipSim"), shared("Ships", "ShipConfig")
	local at = root.Position
	local best, near = nil, math.huge
	for _, ship in pairs(ships.world().ships) do
		local m = muster.of(ship.id)
		if (ship.owner == player or m and m.roll[player.UserId]) and not ship.damage.sinkingAt then
			local hull = config.hull(ship.hull)
			local x, _, z = sim.toShip(ship.state, at.X, at.Y, at.Z)
			local gap = math.sqrt(math.max(0, math.abs(x) - hull.beam / 2) ^ 2 + math.max(0, math.abs(z) - hull.length / 2) ^ 2)
			if gap <= N.Rope and gap < near then best, near = { ship = ship, side = x < 0 and -1 or 1, z = math.clamp(z, -hull.length * 0.35, hull.length * 0.35) }, gap end
		end
	end
	if not best then return false, "Your ship is too far." end
	local px, py, pz = deck.side(best.ship.hull, best.side, best.z)
	ships.send(player, "board", best.ship.id, px, py, pz)
	return true, nil
end

---------------------------------------------------------------------------
-- Diving: Slow Breath, Used to the Deep, Lift Bag, Pearl Hand
---------------------------------------------------------------------------
-- how fast still lungs use their air, as a share of the usual; how much less the deep presses
function J.still(player: Player): number? return has(player, "Slow Breath") and 1 / N.SlowBreath or nil end
function J.depth(player: Player): number return PROG.awake(player, "UsedToTheDeep") and 1 / N.UsedToTheDeep or 1 end

-- true: this find goes up by itself. kind: DiveSites.Kinds row; share: how full the pack is, 0 to 1
function J.bag(player: Player, kind: any, share: number?): boolean
	if not has(player, "Lift Bag") then return false end
	local items = shared("Diving", "DiveItems")
	local weight, floats = 0, true
	for _, i in ipairs(kind.items) do
		floats = floats and items and items.Finds[i[1]] == true
		local def = items and items.Items[i[1]]
		weight += (def and def.weight or 0) * (i[2] + i[3]) / 2 * (i[4] or 1)
	end
	-- a pack without room: only if nothing of it has to go into the pack, or it would be lost
	if (share or 0) >= N.LiftBag.full then return floats end
	return weight >= N.LiftBag.weight
end
function J.pearls(player: Player, kindId: string): { any }?
	local pearl = N.PearlHand.shells[kindId]
	if pearl and has(player, "Pearl Hand") and J.roll() < N.PearlHand.chance then return { { pearl, 1, 1, 1 } } end
	return nil
end
-- something was taken from the sea floor
function J.found(player: Player, site: any)
	local config = shared("Diving", "DiveConfig")
	local band = 1
	for i, b in ipairs(config and config.Bands or {}) do if -site.floor >= b.from then band = i end end
	earn(player, N.Finds[step(player, N.Depths, band)])
end

---------------------------------------------------------------------------
-- Wreck Rights (once a day the richest wreck of these waters), Where It Sank (wrecks near the ship). JobPerkClient draws the mark.
---------------------------------------------------------------------------
local function wreck(site: any): boolean
	for _, f in ipairs(site.finds) do if N.Wrecks[f.kind] then return true end end
	return false
end
-- gold still lying there
local function worth(site: any): number
	local sites, items, dive = shared("Diving", "DiveSites"), shared("Diving", "DiveItems"), service("DiveService")
	local gold = 0
	for i, f in ipairs(site.finds) do
		if not (dive and dive.spent and dive.spent[site.id .. ":" .. i]) then
			for _, it in ipairs(sites.Kinds[f.kind].items) do gold += (items.Value[it[1]] or 0) * (it[2] + it[3]) / 2 * (it[4] or 1) end
		end
	end
	return gold
end
local function mark(player: Player, site: any?, name: string)
	local at = site and Vector3.new(site.x, site.floor, site.z) or nil
	if player:GetAttribute(name) ~= at then
		player:SetAttribute(name .. "Name", site and site.name or nil)
		player:SetAttribute(name, at)
	end
end
local looked: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
function J.atSea(player: Player, x: number, z: number, aboard: boolean?)
	local t = os.clock()
	if not aboard and t < (looked[player] or 0) then return end
	looked[player] = t + N.Look
	local sites = shared("Diving", "DiveSites")
	if not sites then return end
	if PROG.daily(player, "Wreck Rights") then
		local sea = shared("Diving", "InnerWater") or nil
		local region = sea and (sea.region(x, z)) or nil
		local best, most = nil, 0
		for _, s in ipairs(sites.Sites) do
			if s.region == region and wreck(s) then
				local gold = worth(s)
				if gold > most then best, most = s, gold end
			end
		end
		if best then -- a sea without one doesn't use up the day
			PROG.daily(player, "Wreck Rights", true)
			mark(player, best, "RichWreck")
		end
	end
	if aboard then
		local best, near = nil, N.WhereItSank
		if PROG.awake(player, "WhereItSank") then
			for _, s in ipairs(sites.Sites) do
				local gap = math.sqrt((s.x - x) ^ 2 + (s.z - z) ^ 2)
				if gap <= near and wreck(s) then best, near = s, gap end
			end
		end
		mark(player, best, "NearWreck")
	end
end

---------------------------------------------------------------------------
-- GameServer may start the ship scripts more than once: this listens once.
---------------------------------------------------------------------------
local started = false
function J.start()
	if started then return end
	started = true
	local ships, beasts = service("ShipService"), service("LeviathanService")
	if ships and ships.Sunk then
		ships.Sunk:Connect(function(_, hull, _, _, by)
			local ship = by and ships.get(by)
			if ship then prize(ship, "Ship ", hull, N.Sunk) end
		end)
	end
	if beasts and beasts.Slain then
		beasts.Slain:Connect(function(record)
			local captain = record.captain
			local id = captain and ships and ships.riderAt(captain)
			local ship = id and ships.get(id)
			if ship then prize(ship, "Beast " .. tostring(record.kind), nil, N.Beast)
			elseif captain then earn(captain, N.Beast[step(captain, N.Ships, #N.Beast)] * fresh(captain, "Beast " .. tostring(record.kind))) end
		end)
	end
end

return J
