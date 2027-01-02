--!strict
-- Purpose: several people on one ship: signing on, posts, the captain's orders, the lookout, the wind on the sails, somebody overboard, a captain who loses the connection, shares.
-- Dependencies: ShipService (its tables .ask, .muster, .company), ReplicatedStorage.Ships (Muster, ShipConfig, CompanyData, ShipWaters, HarbourBerths); optional LeviathanService; hooks GiveItem, SpawnLootBag.
-- Public: MusterService.start(), .of(shipId) -> muster?, .serving(player) -> ship?, sailor?, .crew(ship) -> { Player } aboard, .effects(ship), .refresh(ship), .share(ship, items), .say(ship, title, text, warn), .stand(player, post) and .over(player) for F2.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Ships = ReplicatedStorage:WaitForChild("Ships")
local Muster = require(Ships:WaitForChild("Muster")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipWaters = require(Ships:WaitForChild("ShipWaters")) :: any
local HarbourBerths = require(Ships:WaitForChild("HarbourBerths")) :: any
local ShipGuard = require(Ships:WaitForChild("ShipGuard")) :: any
local ShipService = require(ServerScriptService:WaitForChild("ShipService")) :: any

local R = Muster.Rules
local BEAT = 0.5 -- seconds between two looks at every crewed ship

type Crewed = { m: any, trim: number, haulAt: number, haulBy: number?, seen: { [string]: number }, called: { [string]: number }, water: { [number]: number }, acting: number?, warned: boolean? }

local Service = {}
local guard = ShipGuard.new("MusterService")
local crewed: { [number]: Crewed } = {}
local ask, on = ShipService.ask, ShipService.muster

---------------------------------------------------------------------- who is where

local function byId(userId: number): Player?
	return Players:GetPlayerByUserId(userId)
end

local function isAboard(shipId: number): (number) -> boolean
	return function(userId: number): boolean
		local p = byId(userId)
		return p ~= nil and (ShipService.riderAt(p)) == shipId
	end
end

function Service.of(shipId: number): any
	local c = crewed[shipId]
	return c and c.m or nil
end

-- The ship somebody stands on, if they are on her roll.
function Service.serving(player: Player): (any, any)
	local id = ShipService.riderAt(player)
	local c = id and crewed[id]
	local sailor = c and c.m.roll[player.UserId]
	return sailor and ShipService.get(id) or nil, sailor
end

function Service.crew(ship: any): { Player }
	local out = {}
	local c = crewed[ship.id]
	local aboard = isAboard(ship.id)
	for userId in c and c.m.roll or {} do
		if aboard(userId) then
			table.insert(out, byId(userId) :: Player)
		end
	end
	return out
end

function Service.say(ship: any, title: string, text: string, warn: boolean?)
	for _, p in Service.crew(ship) do
		ShipService.send(p, "word", title, text, warn == true)
	end
end

-- The whole roll, for those aboard. Sent when it changes and to whoever comes aboard.
local function describe(shipId: number): any
	local c = crewed[shipId]
	local roll, asks = {}, {}
	for userId, s in c.m.roll do
		table.insert(roll, { id = userId, name = s.name, rank = s.rank })
	end
	table.sort(roll, function(a, b)
		return a.rank == "captain" and b.rank ~= "captain" or a.rank == b.rank and a.id < b.id or a.rank == "mate" and b.rank == "hand"
	end)
	for userId, a in c.m.asks do
		table.insert(asks, { id = userId, name = a.name })
	end
	local at = {}
	for id, userId in c.m.at do
		at[id] = userId
	end
	return { ship = shipId, captain = c.m.captain, roll = roll, asks = asks, at = at }
end

local function publish(ship: any)
	local c = crewed[ship.id]
	if not c then
		return
	end
	local d = describe(ship.id)
	for _, p in Players:GetPlayers() do
		if (ShipService.riderAt(p)) == ship.id then
			ShipService.send(p, "muster", d)
		end
	end
	ShipService.tell(ship, "posts", ship.id, d.at) -- so that everyone in sight sees the hands step aside
end

---------------------------------------------------------------------- what posts do to the ship

function Service.effects(ship: any)
	local c = crewed[ship.id]
	if c then
		Muster.effects(c.m, ship.hands, c.trim)
	end
end

function Service.refresh(ship: any)
	local refresh = ShipService.company.refresh
	if not refresh or not refresh(ship) then
		-- a ship without a company: every post is worked, only the trim counts
		ship.hands.speed, ship.hands.accel = nil, nil
		Service.effects(ship)
	end
end

-- After any change of posts: the world's weapons, the crew's effect, everybody's picture.
local function changed(ship: any)
	local c = crewed[ship.id]
	if not c then
		return
	end
	local posts = {}
	for id, userId in c.m.at do
		for _, battery in Muster.Posts[id].batteries or {} do
			posts[battery] = byId(userId)
		end
	end
	ship.posts = posts
	if not c.m.at.sails then
		c.trim, c.haulBy = 1, nil
	end
	Service.refresh(ship)
	publish(ship)
end

local function syncCrew(ship: any, c: Crewed)
	table.clear(ship.crew)
	for userId in c.m.roll do
		local p = byId(userId)
		if p then
			ship.crew[p] = true
		end
	end
end

-- A player at the repairs has the hammer in hand: the same attributes the forge uses.
local function tools(player: Player?, on_: boolean)
	local char = player and player.Character
	if char then
		char:SetAttribute("CraftPhase", on_ and "hammer" or nil)
		char:SetAttribute("CraftTool", on_ and "Hammer" or nil)
		char:SetAttribute("CraftAction", on_ and "Forge" or nil)
	end
end

local function leavePost(ship: any, userId: number): string?
	local c = crewed[ship.id]
	local id = c and Muster.leave(c.m, userId)
	if not id then
		return nil
	end
	local p = byId(userId)
	if id == "mend" then
		tools(p, false)
	end
	if id == "helm" and p and ship.helm == p then
		ShipService.freeHelm(ship)
	end
	changed(ship)
	return id
end

---------------------------------------------------------------------- hooks of ShipService

function on.spawned(ship)
	if ship.owner then
		local now = ship.state.t
		crewed[ship.id] = { m = Muster.new(ship.owner.UserId, ship.owner.DisplayName), trim = 1, haulAt = now + R.Haul[1], seen = {}, called = {}, water = {} }
		ship.crew[ship.owner] = true
	end
end

on.say = Service.say
-- Is anybody up there to call out what the water does?
function on.lookout(ship): boolean
	local c = crewed[ship.id]
	return c ~= nil and (c.m.at.watch ~= nil or (ship.hands.count or 0) > 0)
end

-- Nobody is dropped into the sea because she is tied up or goes home: whoever is aboard stands on the pier.
function on.removed(ship, why: string)
	if crewed[ship.id] and (why == "moored" or why == "harbour") then
		local pier = ShipService.company.pier
		local at: Vector3? = pier and pier(ship.state.x, ship.state.z, ship.state.y) or nil
		if at then
			local n = 0
			for _, p in Players:GetPlayers() do
				if (ShipService.riderAt(p)) == ship.id and p.Character then
					n += 1
					p.Character:PivotTo(CFrame.new(at + Vector3.new(3 * math.cos(n), 4, 3 * math.sin(n))))
				end
			end
		end
	end
	crewed[ship.id] = nil
end

-- May this player take the wheel? A captain always may, also out of a mate's hands.
function on.mayHelm(player: Player, ship, at: any): (boolean, string?)
	local c = crewed[ship.id]
	if not c then
		return true, nil
	end
	local ok, why = Muster.mayTake(c.m, ship.hull, "helm", player.UserId, at.x, at.z)
	if ok and ship.helm and ship.helm ~= player then
		ShipService.freeHelm(ship)
	end
	return ok, why
end

function on.helm(ship, player: Player?)
	local c = crewed[ship.id]
	if not c then
		return
	end
	if player then
		Muster.take(c.m, "helm", player.UserId)
	else
		c.m.at.helm = nil
	end
	changed(ship)
end

-- Somebody came aboard (ship) or is off the deck (nil).
function on.rider(player: Player, shipId: number?, before: number?)
	if before and before ~= shipId and crewed[before] then
		local ship, c = ShipService.get(before), crewed[before]
		if ship then
			leavePost(ship, player.UserId)
			if c.m.roll[player.UserId] then
				c.water[player.UserId] = ship.state.t -- perhaps only a step onto the pier: the next beat looks
			end
		end
		ShipService.send(player, "muster", nil)
		if ShipService.company.ashore then
			ShipService.company.ashore(player)
		end
	end
	if shipId and crewed[shipId] then
		local c = crewed[shipId]
		if c.water[player.UserId] == -1 then
			Service.say(ShipService.get(shipId), player.DisplayName .. " is back aboard", "Wet through and in one piece.")
		end
		c.water[player.UserId] = nil
		ShipService.send(player, "muster", describe(shipId))
		if c.m.roll[player.UserId] and ShipService.company.aboard then
			ShipService.company.aboard(player)
		end
	end
end

-- Dead on the deck: the post is free, the place on the roll stays.
function on.fallen(player: Player, ship)
	if ship and crewed[ship.id] then
		leavePost(ship, player.UserId)
	end
end

-- The connection is gone. A captain's ship stays under whoever is left aboard, for a while.
function on.left(player: Player)
	for shipId, c in crewed do
		local ship = ShipService.get(shipId)
		if ship and c.m.roll[player.UserId] then
			c.water[player.UserId], ship.crew[player] = nil, nil
			leavePost(ship, player.UserId)
			if c.m.captain == player.UserId then
				local aboard = isAboard(shipId)
				local who = Muster.acting(c.m, function(userId)
					return userId ~= player.UserId and aboard(userId)
				end)
				if who then
					c.acting, c.warned = who, false
					ship.keep = ship.state.t + R.Orphan
					Service.say(ship, "The captain is gone", c.m.roll[who].name .. " has the ship until they are back.", true)
					publish(ship)
				end
			end
		end
	end
end

function on.back(player: Player, ship)
	local c = crewed[ship.id]
	if c then
		c.acting, ship.keep = nil, nil
		ship.crew[player] = true
		Service.say(ship, "The captain is back", "She is " .. player.DisplayName .. "'s again.")
		publish(ship)
	end
end

-- The captain wants a volley from bows a player holds: the order goes to the gunner. After a few in vain the hands take over again.
function on.loose(ship, battery: string)
	local c = crewed[ship.id]
	local holder = ship.posts and ship.posts[battery]
	if not c or not holder then
		return
	end
	local id = Muster.postOf(c.m, holder.UserId)
	if id and Muster.unheard(c.m, id, ship.state.t) then
		leavePost(ship, holder.UserId)
		ShipService.send(holder, "word", "The hands take over", "The captain called and nobody loosed.", true)
	else
		ShipService.send(holder, "order", "loose")
	end
end

function on.fired(ship, battery: string)
	local c = crewed[ship.id]
	for id, post in c and Muster.Posts or {} do
		if table.find(post.batteries or {}, battery) then
			c.m.deaf[id] = nil
		end
	end
end

-- The captain sets the sails or calls the brace: whoever works them hears it.
function on.orders(ship, sail: number, sailBefore: number)
	local c = crewed[ship.id]
	local p = c and c.m.at.sails and byId(c.m.at.sails)
	if p and sail ~= sailBefore then
		ShipService.send(p, "order", "sail", ShipConfig.stageName(ship.hull, sail))
	end
end

---------------------------------------------------------------------- what clients ask

local function here(player: Player): (any, Crewed?, Vector3?)
	local id, at = ShipService.riderAt(player)
	if not id or not crewed[id] then
		return nil, nil, nil
	end
	return ShipService.get(id), crewed[id], at
end

function ask.post(player: Player, id: any)
	local ship, c, at = here(player)
	if not ship or not c or not at then
		return false, "not aboard"
	elseif id == "helm" then
		return ShipService.takeHelm(player, ship.id)
	elseif ship.damage.sinkingAt then
		return false, "sinking"
	end
	local ok, why = Muster.mayTake(c.m, ship.hull, id, player.UserId, at.X, at.Z)
	if not ok then
		return false, why
	end
	if ship.helm == player then
		ShipService.freeHelm(ship)
	end
	leavePost(ship, player.UserId)
	Muster.take(c.m, id, player.UserId)
	if id == "mend" then
		tools(player, true)
	end
	c.haulAt = ship.state.t + Muster.nextHaul(math.random())
	changed(ship)
	return true, nil
end

function ask.unpost(player: Player)
	local ship = here(player)
	if ship then
		leavePost(ship, player.UserId)
	end
	return true, nil
end

function ask.sign(player: Player)
	local ship, c = here(player)
	if not ship or not c then
		return false, "not aboard"
	end
	local ok, why = Muster.ask(c.m, player.UserId, player.DisplayName, ship.state.t)
	if ok then
		publish(ship)
		for _, p in Service.crew(ship) do
			if Muster.commands(c.m, p.UserId) then
				ShipService.send(p, "signing", player.UserId, player.DisplayName)
			end
		end
	end
	return ok, why
end

function ask.answer(player: Player, userId: any, yes: any)
	local ship, c = here(player)
	if not ship or not c or not Muster.answer(c.m, player.UserId, userId, yes == true, ship.state.t) then
		return false, "nothing to answer"
	end
	syncCrew(ship, c)
	publish(ship)
	local p = byId(userId)
	if p then
		if yes == true then
			Service.say(ship, p.DisplayName .. " signs on", "One more name on the roll.")
			if ShipService.company.aboard then
				ShipService.company.aboard(p)
			end
		else
			ShipService.send(p, "word", "Not on this ship", "The captain has all the hands they want.", true)
		end
	end
	return true, nil
end

function ask.rank(player: Player, userId: any, rank: any)
	local ship, c = here(player)
	if not ship or not c or not Muster.rank(c.m, player.UserId, userId, rank) then
		return false, "the captain's to say"
	end
	local p = byId(userId)
	if p and ship.helm == p and rank == "hand" then
		ShipService.freeHelm(ship)
	end
	changed(ship)
	if p then
		ShipService.send(p, "word", rank == "mate" and "You are mate" or "You are one of the crew", rank == "mate" and "The wheel and the lantern are yours, too." or "The wheel is the captain's.")
	end
	return true, nil
end

function ask.dismiss(player: Player, userId: any)
	local ship, c = here(player)
	local p = type(userId) == "number" and byId(userId) or nil
	if ship and p and ship.helm == p and c and c.m.captain == player.UserId then
		ShipService.freeHelm(ship)
	end
	if not ship or not c or not Muster.dismiss(c.m, player.UserId, userId) then
		return false, "the captain's to say"
	end
	syncCrew(ship, c)
	changed(ship)
	if p then
		ShipService.send(p, "word", "You are off the roll", "Whatever you earn aboard is no longer shared with you.", true)
		if ShipService.company.ashore then
			ShipService.company.ashore(p)
		end
	end
	return true, nil
end

-- The captain sends somebody to a post. They answer by going there.
function ask.call(player: Player, userId: any, post: any)
	local ship, c = here(player)
	local p = type(userId) == "number" and byId(userId) or nil
	if not ship or not c or not p or not Muster.commands(c.m, player.UserId) or not c.m.roll[userId] or type(post) ~= "string" or not Muster.post(ship.hull, post) then
		return false, "the captain's to say"
	end
	ShipService.send(p, "order", "post", post)
	return true, nil
end

function ask.haul(player: Player)
	local ship, c = here(player)
	if not ship or not c or c.m.at.sails ~= player.UserId or not c.haulBy then
		return false, nil
	end
	c.haulBy, c.trim = nil, 1
	c.haulAt = ship.state.t + Muster.nextHaul(math.random())
	Service.refresh(ship)
	ShipService.send(player, "order", "hauled")
	return true, nil
end

function ask.stroke(player: Player)
	local ship, c = here(player)
	local stroke = ShipService.company.stroke
	if not ship or not c or c.m.at.mend ~= player.UserId or not stroke then
		return false, nil
	end
	local ok, why = stroke(ship)
	local char = player.Character
	if ok and char then
		-- the smith's hammer stroke, seen by everyone (CraftAnim plays it from these attributes)
		char:SetAttribute("CraftSwing", (char:GetAttribute("CraftSwing") or 0) + 1)
	end
	if not ok and why then
		ShipService.send(player, "word", "Nothing to mend now", why)
	end
	return true, nil
end

---------------------------------------------------------------------- the lookout

local function optional(name: string): any
	local m = ServerScriptService:FindFirstChild(name)
	return m and require(m) or nil
end

-- Everything there is to call out, whoever holds the post.
local function sights(ship: any): { any }
	local h = Lighting.ClockTime
	local far = (h < 5.6 or h > 19) and R.SightDark or R.Sight
	local x, z, list = ship.state.x, ship.state.z, {}
	for _, s in ShipService.near(x, z, far, ship.state.y) do
		if s.id ~= ship.id then
			table.insert(list, { key = "s" .. s.id, name = ShipConfig.hull(s.hull).name, x = s.x, z = s.z, ship = s.id })
		end
	end
	local water = ShipWaters.of(ship.state.y)
	local beasts = water == ShipWaters.upper and optional("LeviathanService")
	for _, b in beasts and beasts.near and beasts.near(x, z, far) or {} do
		if b.x and b.z then
			table.insert(list, { key = "b" .. tostring(b.id), name = b.up and "Something great above the water" or "A shadow under the water", x = b.x, z = b.z, warn = true })
		end
	end
	for _, p in HarbourBerths.Places do
		if (p.desk[1] - x) ^ 2 + (p.desk[3] - z) ^ 2 < far * far and ShipWaters.of(p.desk[2]) == water then
			table.insert(list, { key = "h" .. p.id, name = p.name, x = p.desk[1], z = p.desk[3] })
		end
	end
	return list
end

local function callOut(ship: any, c: Crewed, s: any, by: string?)
	c.called[s.key] = ship.state.t
	local where = Muster.bearing(ship.state.yaw, s.x - ship.state.x, s.z - ship.state.z)
	for _, p in Service.crew(ship) do
		ShipService.send(p, "sighted", s.key, s.name, s.x, s.z, where, by, s.warn == true, s.ship)
	end
end

function ask.sight(player: Player, yaw: any)
	local ship, c = here(player)
	if not ship or not c or c.m.at.watch ~= player.UserId or type(yaw) ~= "number" or yaw ~= yaw then
		return false, nil
	end
	local best, close = nil, R.Aim
	for _, s in sights(ship) do
		local a = math.atan2(-(s.x - ship.state.x), -(s.z - ship.state.z)) - yaw
		local off = math.abs((a + math.pi) % (2 * math.pi) - math.pi)
		if off < close then
			best, close = s, off
		end
	end
	if not best then
		return false, "nothing there"
	end
	callOut(ship, c, best, player.DisplayName)
	return true, nil
end

-- The hired lookout, or the next pair of eyes when a player at the post says nothing.
local function watch(ship: any, c: Crewed)
	if (ship.hands.count or 1) <= 0 or #Service.crew(ship) == 0 then
		return
	end
	local need, now = c.m.at.watch and R.SightLate or R.SightEvery, ship.state.t
	local there = {}
	for _, s in sights(ship) do
		there[s.key] = true
		c.seen[s.key] = c.seen[s.key] or now
		if now - c.seen[s.key] >= need and not c.called[s.key] then
			callOut(ship, c, s, nil)
		end
	end
	for key in c.seen do
		if not there[key] then
			c.seen[key], c.called[key] = nil, nil
		end
	end
end

---------------------------------------------------------------------- the beat

local function wind(ship: any, c: Crewed)
	local now = ship.state.t
	local userId = c.m.at.sails
	if not userId then
		return
	end
	if c.haulBy then
		if now > c.haulBy and c.trim == 1 then
			if (ship.hands.count or 0) > 0 then
				-- there are hands enough to do it for them, a little late
				c.haulBy, c.haulAt = nil, now + Muster.nextHaul(math.random())
				ShipService.send(byId(userId), "order", "hauled", "late")
			else
				c.trim = R.HaulLoss
				Service.refresh(ship)
			end
		end
	elseif now > c.haulAt and ship.state.sail > 0.6 then
		c.haulBy = now + R.HaulTime
		ShipService.send(byId(userId), "order", "haul", R.HaulTime)
	end
end

local function overboard(ship: any, c: Crewed)
	for userId, since in c.water do
		local p = byId(userId)
		local root = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not p or not root then
			c.water[userId] = nil
			continue
		end
		local at = root.Position
		local gone = (at.X - ship.state.x) ^ 2 + (at.Z - ship.state.z) ^ 2 > R.Overboard ^ 2
		if gone then
			c.water[userId] = nil
		elseif since ~= -1 and ship.state.t - since > 1 then
			local sea = ShipWaters.of(at.Y)
			if sea.depth(at.X, at.Z, ship.state.t) > 5 and at.Y < sea.height(at.X, at.Z, ship.state.t) + 3 then
				c.water[userId] = -1 -- in the water, and told
				local where = Muster.bearing(ship.state.yaw, at.X - ship.state.x, at.Z - ship.state.z)
				for _, mate in Service.crew(ship) do
					ShipService.send(mate, "overboard", userId, p.DisplayName, where, (root.Parent :: Instance):GetAttribute("SeaDive") == true)
				end
			else
				c.water[userId] = nil -- on a pier or another deck
			end
		end
	end
end

local function orphan(ship: any, c: Crewed)
	if not ship.keep then
		return
	end
	local left = ship.keep - ship.state.t
	if #Service.crew(ship) == 0 then
		ship.keep = 0
	elseif left < R.OrphanWarn and not c.warned then
		c.warned = true
		Service.say(ship, "She makes for harbour", "The captain has not come back. In a minute she is taken in.", true)
	end
end

local function one(shipId: number, c: Crewed, ship: any, dt: number)
	local aboard = isAboard(shipId)
	local asked = next(c.m.asks) ~= nil
	Muster.serve(c.m, aboard, ship.state.t, dt)
	if asked and next(c.m.asks) == nil then
		publish(ship)
	end
	for id, userId in table.clone(c.m.at) do
		local p = byId(userId)
		local on_, at = nil, nil
		if p then
			on_, at = ShipService.riderAt(p)
		end
		local place = Muster.post(ship.hull, id)
		local stage = id == "mend" and ShipDeck.stage(ship.hull) or nil
		local over = stage and at and math.abs(at.X - stage.x) < 4 and math.abs(at.Z - stage.z) < stage.length -- at work on the plank over the side
		if on_ ~= shipId or not at or not over and (at.X - place.x) ^ 2 + (at.Z - place.z) ^ 2 > R.Leash ^ 2 then
			leavePost(ship, userId)
		end
	end
	wind(ship, c)
	watch(ship, c)
	overboard(ship, c)
	orphan(ship, c)
end

local function beat(dt: number)
	for shipId, c in table.clone(crewed) do
		local ship = ShipService.get(shipId)
		if ship and not ship.damage.sinkingAt then
			guard:run("crew " .. shipId, one, shipId, c, ship, dt) -- a fault in one crew holds up that one only
		end
	end
end

---------------------------------------------------------------------- shares

local function hook(name: string, ...: any): any
	local b = ServerStorage:FindFirstChild(name)
	if not b or not b:IsA("BindableFunction") then
		return nil
	end
	local r = table.pack(pcall(b.Invoke, b, ...))
	if not r[1] then
		warn("MusterService: " .. name .. " failed:", r[2])
		return nil
	end
	return r[2]
end

-- Spoils for everyone who earned them. What does not fit into a pack lies at that player's feet.
function Service.share(ship: any, items: { [string]: number })
	local c = crewed[ship.id]
	local parts = c and Muster.split(c.m, items, ship.state.t, function(userId)
		return byId(userId) ~= nil
	end) or {}
	for userId, mine in parts do
		local p = byId(userId) :: Player
		local over = {}
		for id, n in mine do
			local left = hook("GiveItem", p, id, n) or 0
			if left > 0 then
				table.insert(over, { id = id, count = left })
			end
		end
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if #over > 0 and root then
			hook("SpawnLootBag", root.Position, over)
		end
		ShipService.send(p, "share", mine)
	end
end
on.share = Service.share

---------------------------------------------------------------------- F2 and start

-- F2: puts the player at a post, wherever they stand on deck.
function Service.stand(player: Player, id: string): string
	local ship, c = here(player)
	if not ship or not c then
		return "Stand on your own ship first."
	end
	local place = Muster.post(ship.hull, id)
	if not place then
		return "She has no such post."
	end
	ShipService.place(player, ship.id, place.x, place.y, place.z)
	c.m.roll[player.UserId] = c.m.roll[player.UserId] or { rank = "hand", name = player.DisplayName, served = 0, seen = ship.state.t }
	return Muster.Posts[id].name .. ": press E there."
end

-- F2: over the side with this player.
function Service.over(player: Player): string
	local ship, _, at = here(player)
	local char = player.Character
	if not ship or not at or not char then
		return "Stand on a ship first."
	end
	local side = at.X < 0 and -1 or 1
	local x, y, z = ShipService.toWorld(ship.id, side * (ShipConfig.hull(ship.hull).beam / 2 + 14), at.Y + 6, at.Z)
	char:PivotTo(CFrame.new(x, y, z))
	return "Over the side. Climb back aboard."
end

function Service.start()
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= BEAT then
			beat(since)
			since = 0
		end
	end)
end

return Service
