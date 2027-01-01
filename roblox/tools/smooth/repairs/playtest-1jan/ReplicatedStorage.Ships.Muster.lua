--!strict
-- Purpose: people as a ship's crew: which posts a deck has, who may hold them, who is signed on, what an empty or a held post does, and how spoils are shared. Pure rules, no instances.
-- Dependencies: ShipConfig, ShipDeck.
-- Public: .Posts, .Order, .Rules, .list(hullId), .post(hullId, id), .name(hullId, id), .new(captain), .mayTake, .take, .leave, .postOf, .ask, .answer, .rank, .dismiss, .effects, .serve, .split, .bearing.
--
-- One rule runs through all of it: a post held by a player does exactly what it does with hired hands on it.
-- The hands step aside when a player comes and step back in when the player goes, falls overboard or loses the connection.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(script.Parent:WaitForChild("ShipDeck")) :: any

local clamp, floor, abs, max = math.clamp, math.floor, math.abs, math.max

export type Who = any -- a player's user id
export type Post = { name: string, hired: string, does: string, batteries: { string }?, mate: boolean? }
export type Place = { id: string, x: number, y: number, z: number, yaw: number }
export type Sailor = { rank: string, name: string, served: number, seen: number }
export type Muster = {
	captain: Who?, roll: { [Who]: Sailor }, at: { [string]: Who }, asks: { [Who]: { name: string, at: number } }, refused: { [Who]: number },
	deaf: { [string]: { n: number, at: number } }, owed: { [string]: { [Who]: number } },
}

local Muster = {}

Muster.Rules = {
	Reach = 7, -- studs from a post's place within which it is taken
	Leash = 13, -- and how far its holder may step away before the hands take over again
	AskEvery = 60, -- seconds after a refusal before the same player may ask again
	AskLives = 45, -- a question nobody answers goes away
	Serve = 30, -- seconds aboard before somebody has a share
	Grace = 90, -- and how long after going over the side the share still stands
	CaptainShares = 2, -- the captain pays the hands, the stores and the yard
	Deaf = 2, DeafEvery = 4, -- orders to loose, this many seconds apart, that a gunner may let pass before the hands take the bows back
	Orphan = 300, OrphanWarn = 60, -- a ship whose captain lost the connection sails on this long with the crew aboard
	Haul = { 24, 44 }, HaulTime = 9, HaulLoss = 0.9, -- the wind shifts every so often; time to answer it; what a flogging sail leaves of her way
	Stroke = 2.6, -- seconds one blow of the hammer keeps the repairs going
	Sight = 1500, SightDark = 900, -- studs a lookout sees, by day and by night
	SightEvery = 6, -- seconds the hired lookout needs to be sure
	SightLate = 18, -- and what it takes them behind a player who does not call out
	MarkLives = 25, Aim = math.rad(9), -- a mark stays this long; how closely a player has to look at the thing
	Overboard = 1200, -- studs astern at which the deck stops looking for somebody
	MostAboard = 12,
}

Muster.Order = { "helm", "sails", "port", "starboard", "fore", "oil", "mend", "watch" }
Muster.Posts = {
	helm = { name = "The wheel", hired = "Nobody", does = "Steers, sets sail, calls the brace.", mate = true },
	sails = { name = "Sails", hired = "The hands aloft", does = "Hauls when the wind shifts, so she keeps her way." },
	port = { name = "Port bows", hired = "The port gunners", does = "Aims and looses the bows to port.", batteries = { "port" } },
	starboard = { name = "Starboard bows", hired = "The starboard gunners", does = "Aims and looses the bows to starboard.", batteries = { "starboard" } },
	fore = { name = "The bow", hired = "The harpooner", does = "Throws the harpoon or looses the rail bow, and cuts the line.", batteries = { "fore", "swivel" } },
	oil = { name = "Oil casks", hired = "The oil hand", does = "Lights the casks and rolls them over the stern or either rail.", batteries = { "aft" } },
	mend = { name = "Repairs", hired = "The carpenter's hands", does = "Mends hull, sails and mast with what is in the hold." },
	watch = { name = "Lookout", hired = "The lookout", does = "Calls out ships, beasts and harbours, and marks them for everyone aboard." },
} :: { [string]: Post }

-- Every rank may hold any post; the wheel, the lantern and the orders to mend belong to captain and mate.
Muster.Ranks = { captain = "Captain", mate = "Mate", hand = "Crew" } :: { [string]: string }

---------------------------------------------------------------------- places on deck

local lists: { [string]: { Place } } = {}

-- Every place by hand, clear of what stands on her deck; a hull without an entry goes by the general rule below. A rower sits with the face to the stern.
local PLACES: { [string]: { { any } } } = {
	Skiff = { { "helm", 0, -0.8, math.pi }, { "mend", 0, 4.4, 0 } },
	Coaster = { { "helm", 0, 16, 0 }, { "sails", 1.6, -2.2, 0 }, { "fore", 0, -15.2, 0 }, { "mend", -4.6, 1.4, math.pi / 2 }, { "watch", 4.4, -5.6, -0.6 } },
	BellTender = { { "helm", -1.8, 18.6, 0 }, { "sails", 1.8, -10.4, 0 }, { "fore", 0, -17.4, 0 }, { "mend", -6.6, 3.2, math.pi / 2 }, { "watch", 6.2, -11, -0.6 } },
	StormCutter = { { "helm", 0, 29.3, 0 }, { "sails", 1.9, -3, 0 }, { "fore", 0, -17.6, 0 }, { "mend", -4.7, 5, math.pi / 2 }, { "watch", 4.2, -12.5, -0.6 } },
	Lifter = { { "helm", 0, 33.8, 0 }, { "sails", 15.6, -20.6, 0 }, { "fore", 0, -27.6, 0 }, { "mend", -17.6, 2, math.pi / 2 }, { "watch", 9.5, -28.6, -0.4 } },
	Cog = { { "helm", 0, 42.2, 0 }, { "sails", 2.8, 3, 0 }, { "fore", 0, -42.4, 0 }, { "mend", -11.4, 10.4, math.pi / 2 }, { "watch", 3.4, -35.5, -0.6 } },
	Longship = { { "helm", 2.7, 36, 0 }, { "sails", 1.8, 4.6, 0 }, { "fore", 0, -38, 0 }, { "mend", -0.6, -9, math.pi / 2 }, { "watch", 1.4, -32.6, -0.6 } },
	WhiteOak = { { "helm", 0, 41.2, 0 }, { "sails", 3.6, -12.6, 0 }, { "port", -14.2, 14, math.pi / 2 }, { "starboard", 14.2, 14, -math.pi / 2 }, { "fore", 0, -48.4, 0 }, { "mend", -7.8, 2, math.pi / 2 }, { "watch", 5.4, -38, -0.6 } },
	Ironside = { { "helm", 0, 49.1, 0 }, { "sails", 4, 14.6, 0 }, { "port", -13.6, -7.8, math.pi / 2 }, { "starboard", 13.6, -7.8, -math.pi / 2 }, { "fore", 0, -61, 0 }, { "oil", 3.4, 72.6, math.pi }, { "mend", -8.6, 24, math.pi / 2 }, { "watch", -6.6, 42.4, 0.3 } },
	Jaeger = { { "helm", 0, 49.3, 0 }, { "sails", 4.4, 5.4, 0 }, { "port", -16, 3.4, math.pi / 2 }, { "starboard", 16, 14.6, -math.pi / 2 }, { "fore", 0, -59, 0 }, { "oil", 12.8, 70, math.pi }, { "mend", -9.4, 20, math.pi / 2 }, { "watch", 6, -52, -0.5 } },
	Bulwark = { { "helm", 0, 55.9, 0 }, { "sails", 7.6, 13.4, 0 }, { "port", -33.5, -19.8, math.pi / 2 }, { "starboard", 33.5, -19.8, -math.pi / 2 }, { "fore", 7.8, -107.4, 0 }, { "oil", 33.4, 128, math.pi }, { "mend", -21, -7, math.pi / 2 }, { "watch", 33.4, -50, -0.6 } },
	Drakewing = { { "helm", 0, 63.9, 0 }, { "sails", 5.6, -51.6, 0 }, { "port", -23.2, -17, math.pi / 2 }, { "starboard", 23.2, 37.4, -math.pi / 2 }, { "fore", 11.7, -88.4, 0 }, { "oil", 10, 130, math.pi }, { "mend", -15.4, -11.6, math.pi / 2 }, { "watch", -10, -83.6, 0.5 } },
}

local function floorAt(hullId: string, x: number, z: number): number
	for _, f in ShipDeck.floors(hullId) do
		if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
			return f.y
		end
	end
	return ShipConfig.hull(hullId).deck
end

-- The posts of a hull and where one stands to hold them. yaw is where the holder faces, like ship yaw: 0 is the bow.
function Muster.list(hullId: string): { Place }
	local list = lists[hullId]
	if list then
		return list
	end
	list = {}
	local hull = ShipConfig.hull(hullId)
	local floors = ShipDeck.floors(hullId)
	local bow, stern, half = floors[1].z0, floors[1].z1, floors[1].x1
	for _, f in floors do
		bow, stern = math.min(bow, f.z0), max(stern, f.z1)
	end
	local function add(id: string, x: number, z: number, yaw: number)
		table.insert(list, { id = id, x = x, y = floorAt(hullId, x, z), z = z, yaw = yaw })
	end
	if PLACES[hullId] then
		for _, p in PLACES[hullId] do
			add(p[1], p[2], p[3], p[4])
		end
		lists[hullId] = list
		return list
	end
	local wheel = ShipDeck.wheel(hullId)
	table.insert(list, { id = "helm", x = wheel.x, y = wheel.y, z = wheel.z, yaw = 0 })
	add("sails", hull.beam * 0.14, hull.mast.z + hull.length * 0.05, 0)
	if hull.batteries.port then
		add("port", -half * 0.74, 0, math.pi / 2)
		add("starboard", half * 0.74, 0, -math.pi / 2)
	end
	if hull.batteries.fore or hull.batteries.swivel then
		add("fore", 0, bow + hull.length * 0.05, 0)
	end
	if hull.batteries.aft then
		add("oil", 0, stern - 3, math.pi)
	end
	add("mend", -half * 0.6, hull.mast.z + hull.length * 0.11, math.pi / 2)
	if hull.length > 40 then
		add("watch", half * 0.4, bow + hull.length * 0.16, 0)
	end
	lists[hullId] = list
	return list
end

-- What a post is called on this ship.
function Muster.name(hullId: string, id: string): string
	return id == "helm" and ShipConfig.helmName(hullId) or Muster.Posts[id].name
end

function Muster.post(hullId: string, id: string): Place?
	for _, p in Muster.list(hullId) do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- the post somebody at x, z on deck could take
function Muster.nearest(hullId: string, x: number, z: number, reach: number): Place?
	local best, far = nil :: Place?, reach
	for _, p in Muster.list(hullId) do
		local d = math.sqrt((p.x - x) ^ 2 + (p.z - z) ^ 2)
		if d <= far then
			best, far = p, d
		end
	end
	return best
end

---------------------------------------------------------------------- the roll

function Muster.new(captain: Who?, name: string?): Muster
	local m: Muster = { captain = captain, roll = {}, at = {}, asks = {}, refused = {}, deaf = {}, owed = {} }
	if captain then
		m.roll[captain] = { rank = "captain", name = name or "", served = 0, seen = 0 }
	end
	return m
end

function Muster.postOf(m: Muster, who: Who): string?
	for id, holder in m.at do
		if holder == who then
			return id
		end
	end
	return nil
end

-- Who gives the orders: captain or mate.
function Muster.commands(m: Muster, who: Who): boolean
	local s = m.roll[who]
	return s ~= nil and s.rank ~= "hand"
end

function Muster.mayTake(m: Muster, hullId: string, id: any, who: Who, x: number, z: number): (boolean, string?)
	local place = type(id) == "string" and Muster.post(hullId, id) or nil
	if not place then
		return false, "no such post"
	elseif not m.roll[who] then
		return false, "not crew"
	elseif Muster.Posts[id].mate and not Muster.commands(m, who) then
		return false, "mate only"
	elseif (place.x - x) ^ 2 + (place.z - z) ^ 2 > Muster.Rules.Reach ^ 2 then
		return false, "too far"
	end
	local holder = m.at[id]
	-- nobody takes a post out of another's hands, except the captain the wheel
	if holder and holder ~= who and not (id == "helm" and who == m.captain) then
		return false, "taken"
	end
	return true, nil
end

-- Returns the post left behind and whoever had to make room.
function Muster.take(m: Muster, id: string, who: Who): (string?, Who?)
	local before, out = Muster.postOf(m, who), m.at[id]
	if before then
		m.at[before] = nil
	end
	m.at[id] = who
	m.deaf[id] = nil
	return before ~= id and before or nil, out ~= who and out or nil
end

function Muster.leave(m: Muster, who: Who): string?
	local id = Muster.postOf(m, who)
	if id then
		m.at[id], m.deaf[id] = nil, nil
	end
	return id
end

-- Somebody aboard wants to sign on.
function Muster.ask(m: Muster, who: Who, name: string, now: number): (boolean, string?)
	local R = Muster.Rules
	local n = 0
	for _ in m.roll do
		n += 1
	end
	if m.roll[who] then
		return false, "already crew"
	elseif not m.captain then
		return false, "no captain"
	elseif m.asks[who] and now - m.asks[who].at < R.AskLives then
		return false, "asked"
	elseif m.refused[who] and now - m.refused[who] < R.AskEvery then
		return false, "refused"
	elseif n >= R.MostAboard then
		return false, "full"
	end
	m.asks[who] = { name = name, at = now }
	return true, nil
end

function Muster.answer(m: Muster, by: Who, who: Who, yes: boolean, now: number): boolean
	local a = m.asks[who]
	if not a or not Muster.commands(m, by) then
		return false
	end
	m.asks[who] = nil
	if yes then
		m.roll[who] = { rank = "hand", name = a.name, served = 0, seen = now }
	else
		m.refused[who] = now
	end
	return true
end

function Muster.rank(m: Muster, by: Who, who: Who, rank: any): boolean
	local s = m.roll[who]
	if by ~= m.captain or by == who or not s or rank ~= "mate" and rank ~= "hand" then
		return false
	end
	s.rank = rank
	if rank == "hand" and m.at.helm == who then
		m.at.helm = nil
	end
	return true
end

-- Struck off: by the captain, or by themselves. What they have earned so far is lost with the name only if the captain is not the one who does it.
function Muster.dismiss(m: Muster, by: Who, who: Who): boolean
	if who == m.captain or not m.roll[who] or by ~= who and by ~= m.captain then
		return false
	end
	Muster.leave(m, who)
	m.roll[who] = nil
	for _, owed in m.owed do
		owed[who] = nil
	end
	return true
end

-- The captain's connection is gone: a mate has the ship, or else whoever has served longest.
function Muster.acting(m: Muster, aboard: (Who) -> boolean): Who?
	local best, most = nil :: Who?, -1
	for who, s in m.roll do
		if who ~= m.captain and aboard(who) then
			local worth = s.served + (s.rank == "mate" and 1e6 or 0)
			if worth > most then
				best, most = who, worth
			end
		end
	end
	if best then
		m.roll[best].rank = "mate"
	end
	return best
end

---------------------------------------------------------------------- what a post does

-- hands: ship.hands as Company.crew filled it. short: 0 with half her hands or more, 1 with nobody. trim: 1, or less while a sail flogs.
-- A player at a post is worth all the hands who would stand there; fear still runs through the whole ship.
function Muster.effects(m: Muster, hands: { [string]: number }, trim: number)
	if m.at.sails then
		hands.speed = (hands.speed or 1) / (hands.short or 1) * trim
		hands.accel = (hands.accel or 1) / (hands.short or 1) * trim
	end
	local band = hands.reloadBand or 1
	for id, post in Muster.Posts do
		for _, battery in post.batteries or {} do
			hands["reload_" .. battery] = m.at[id] and band or nil
		end
	end
end

-- An order to loose that nobody follows. True: the hands take the post back.
function Muster.unheard(m: Muster, id: string, now: number): boolean
	local R = Muster.Rules
	local d = m.deaf[id]
	if not d then
		m.deaf[id] = { n = 1, at = now }
		return false
	elseif now - d.at < R.DeafEvery then
		return false
	end
	d.n, d.at = d.n + 1, now
	return d.n > R.Deaf
end

---------------------------------------------------------------------- shares

-- Once a beat: who is aboard earns their share.
function Muster.serve(m: Muster, aboard: (Who) -> boolean, now: number, dt: number)
	for who, s in m.roll do
		if aboard(who) then
			s.served += dt
			s.seen = now
		end
	end
	for who, a in m.asks do
		if now - a.at > Muster.Rules.AskLives or not aboard(who) then
			m.asks[who] = nil
		end
	end
end

-- { who = shares }: everyone signed on who has served, aboard or gone over the side only just now. The captain counts wherever they stand; nobody counts without a connection (present).
function Muster.shares(m: Muster, now: number, present: ((Who) -> boolean)?): ({ [Who]: number }, number)
	local R = Muster.Rules
	local out, total = {}, 0
	for who, s in m.roll do
		local n = who == m.captain and R.CaptainShares or s.served >= R.Serve and now - s.seen <= R.Grace and 1 or 0
		if n > 0 and (not present or present(who)) then
			out[who] = n
			total += n
		end
	end
	return out, total
end

-- Splits { item = count } to the last piece. What a share is short of today it is owed the next time, so nobody is passed over for ever.
function Muster.split(m: Muster, items: { [string]: number }, now: number, present: ((Who) -> boolean)?): { [Who]: { [string]: number } }
	local shares, total = Muster.shares(m, now, present)
	local out: { [Who]: { [string]: number } } = {}
	if total == 0 then
		return out
	end
	local who = {}
	for w in shares do
		table.insert(who, w)
	end
	table.sort(who, function(a, b)
		return m.roll[a].served == m.roll[b].served and tostring(a) < tostring(b) or m.roll[a].served > m.roll[b].served
	end)
	for id, n in items do
		local owed = m.owed[id] or {}
		m.owed[id] = owed
		for _, w in who do
			owed[w] = (owed[w] or 0) + n * shares[w] / total
		end
		for _ = 1, floor(n) do
			local best = who[1]
			for _, w in who do
				if owed[w] > owed[best] + 1e-9 then
					best = w
				end
			end
			owed[best] -= 1
			out[best] = out[best] or {}
			out[best][id] = (out[best][id] or 0) + 1
		end
	end
	return out
end

---------------------------------------------------------------------- words

-- Where something lies, as a lookout says it. yaw: the ship's; dx, dz: from the ship to the thing.
function Muster.bearing(yaw: number, dx: number, dz: number): string
	local a = (math.atan2(-dx, -dz) - yaw + math.pi) % (2 * math.pi) - math.pi -- 0 ahead, positive to port
	local side = a > 0 and "port" or "starboard"
	local off = abs(math.deg(a))
	if off < 12 then
		return "dead ahead"
	elseif off < 60 then
		return "off the " .. side .. " bow"
	elseif off < 120 then
		return "to " .. side
	elseif off < 168 then
		return "off the " .. side .. " quarter"
	end
	return "astern"
end

-- How long until the wind shifts again.
function Muster.nextHaul(k: number): number
	local h = Muster.Rules.Haul
	return h[1] + (h[2] - h[1]) * clamp(k, 0, 1)
end

return Muster
