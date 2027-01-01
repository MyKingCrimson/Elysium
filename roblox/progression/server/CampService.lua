--!strict
-- Purpose: camps: a fire anybody lights while they sit, what it gives, and the cards that need one (Warm Hands, Camp Hammer, Borrowed Edge, Trophy on the Wall, Hothouse, Banner, The Table Is Set).
-- Dependencies: CampConfig, CampModels, StanceService (who sits), CardEffects, CardDeeds (the card key), GearService (mending), ProgressionService (what a character keeps), AbilityService (handed in by bind), ServerStorage hooks CountItem, TakeItem, GiveItem.
-- Public API: bind(A), over(hooks) -> hooks, make(player) -> ok, words; near(position, studs) -> camp; admin(player). Fires stand in workspace.Camps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }
type Camp = { owner: Player, at: Vector3, model: Model, usedAt: number, trophy: any, out: boolean?, pot: boolean? }

local M = {}
local A: any
local has = CARDS.has
local camps: { Camp } = {}
local banners: { [Player]: { at: Vector3, model: Model, till: number, owner: Fighter } } = {}
local truces: { { at: Vector3, till: number, model: Model } } = {}
local litAt: { [Player]: number } = {}
local edges: { [Player]: { weapon: string, till: number } } = {}
local told: { [Player]: { [string]: number } } = {} -- until when somebody knows a kind of creature (Trophy on the Wall)
local rests: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any

local function hook(name: string, player: Player, ...): any
	local b = ServerStorage:FindFirstChild(name) :: any
	if not b then return nil end
	local ok, res = pcall(b.Invoke, b, player, ...)
	return ok and res or nil
end
local function say(f: Fighter, words: string): boolean
	A.FX.say(f, words)
	return false
end
local function sits(f: Fighter): boolean
	local stance = STANCE.of(f)
	return stance == "sit" or stance == "lie"
end
local function today(): number return math.floor(os.time() / 86400) end
local function progress(): any return require(ServerScriptService:WaitForChild("ProgressionService")) end

---------------------------------------------------------------------------
-- The fire
---------------------------------------------------------------------------
function M.near(at: Vector3, studs: number): Camp?
	local best, least = nil, studs
	for _, c in ipairs(camps) do
		local far = (c.at - at).Magnitude
		if far <= least then best, least = c, far end
	end
	return best
end
local function own(f: Fighter): Camp?
	for _, c in ipairs(camps) do if c.owner == f.player and (c.at - f.root.Position).Magnitude <= N.Warm.studs then return c end end
	return nil
end
local function out(c: Camp)
	if c.out then return end
	c.out = true
	c.model:Destroy()
	local i = table.find(camps, c)
	if i then table.remove(camps, i) end
end
local function watch(c: Camp)
	A.later(N.Look, function()
		if c.out then return end
		A.FX.each(function(f: Fighter) if f.player and (f.root.Position - c.at).Magnitude <= N.Keep then c.usedAt = A.now() end end)
		if A.now() - c.usedAt >= N.Alone and not progress().jobPerk(c.owner, "Home Fire") then out(c) else watch(c) end
	end)
end
-- level, solid ground that nobody has a use for; anything that floats or moves is no ground
local function place(f: Fighter): (Vector3?, string?)
	local ahead = f.root.Position + A.flat(f.root.CFrame.LookVector).Unit * N.Ahead
	if A.wall(f.root.Position, ahead) then return nil, "There is no room for a fire here." end
	local hit = A.wall(ahead + Vector3.new(0, 2, 0), ahead - Vector3.new(0, 7, 0))
	if not hit or hit.Normal.Y < N.Steep or hit.Instance.Anchored == false then return nil, "A fire needs level ground." end
	if hit.Material == Enum.Material.Water then return nil, "A fire needs dry ground." end
	if M.near(hit.Position, N.Apart) then return nil, "There is a camp close by already." end
	for _, p in ipairs(workspace:GetPartBoundsInRadius(hit.Position, N.Clear)) do
		if p:FindFirstChildWhichIsA("ProximityPrompt") then return nil, "Not so close to other people's work." end
	end
	return hit.Position, nil
end
local function light(f: Fighter, at: Vector3)
	local player = f.player
	for i = #camps, 1, -1 do if camps[i].owner == player then out(camps[i]) end end
	if #camps >= N.Most then
		local oldest = camps[1]
		for _, c in ipairs(camps) do if c.usedAt < oldest.usedAt then oldest = c end end
		out(oldest)
	end
	local c: Camp = { owner = player, at = at, model = MODELS.fire(at, false), usedAt = A.now(), trophy = nil }
	table.insert(camps, c)
	watch(c)
	local flower = progress().keep(player, "flower")
	if flower then M.grow(c, flower) end
end
function M.make(player: Player): (boolean, string?)
	local f = A and player.Character and A.of(player.Character)
	if not f or not sits(f) then return false, "Sit down first." end
	if CARDS.fighting(player) then return false, "Not in a fight." end
	if A.now() - (litAt[player] or -math.huge) < N.Every then return false, "Wait a moment before the next fire." end
	local at, words = place(f)
	if not at then return false, words end
	if not has(f, "WarmHands") and (hook("TakeItem", player, N.Price.id, N.Price.n) or 0) < N.Price.n then return false, ("You need %s for a fire."):format(N.Price.name) end
	litAt[player] = A.now()
	light(f, at)
	return true, nil
end

-- how many times as fast somebody who sits is healed
local function comfort(f: Fighter): number
	local more = M.near(f.root.Position, N.Warm.studs) and N.Warm.more or 1
	for _, b in pairs(banners) do
		if b.till > A.now() and (b.at - f.root.Position).Magnitude <= N.Banner.studs and (b.owner == f or A.mates(b.owner, f)) then return more * N.Banner.more end
	end
	return more
end
local function truce(f: Fighter): boolean
	for i = #truces, 1, -1 do
		local t = truces[i]
		if t.till > A.now() and (t.at - f.root.Position).Magnitude <= N.Truce.studs then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- The cards
---------------------------------------------------------------------------
local function catalogue(): any
	local alchemy = ReplicatedStorage:FindFirstChild("Alchemy")
	local list = alchemy and alchemy:FindFirstChild("AlchemyFlowers")
	return list and require(list) or nil
end
function M.grow(c: Camp, id: string)
	local list = catalogue()
	local def = list and list[id]
	if c.pot or not def then return end
	c.pot = true
	MODELS.pot(c.model, c.at, id, def.parts)
end
local function cards(KEYED: { [string]: (Fighter, Vector3) -> boolean })
	function KEYED.CampHammer(f: Fighter): boolean
		if not f.player or not M.near(f.root.Position, N.Warm.studs) then return say(f, "You need a campfire.") end
		if (require(ServerScriptService:WaitForChild("GearService")) :: any).campMend(f.player, N.Hammer) then return true end
		return say(f, "Nothing here is worn that far.")
	end
	function KEYED.BorrowedEdge(f: Fighter): boolean
		if not M.near(f.root.Position, N.Warm.studs) then return say(f, "You need a campfire.") end
		local best, least = nil, N.Edge.studs
		for _, g in ipairs(A.friends(f, N.Edge.studs)) do
			local far = (g.root.Position - f.root.Position).Magnitude
			if g ~= f and g.player and g.weapon ~= "Fists" and far <= least then best, least = g, far end
		end
		if not best then return say(f, "Nobody near holds a weapon.") end
		edges[best.player] = { weapon = best.weapon, till = A.now() + N.Edge.time }
		A.show(best.root.Position, "Spark", { target = best.char, id = "BorrowedEdge" })
		A.FX.say(best, "Your weapon has been sharpened.")
		return true
	end
	function KEYED.TrophyOnTheWall(f: Fighter): boolean
		local c = own(f)
		if not c then return say(f, "You need your own campfire.") end
		if c.trophy then return say(f, "Something hangs here already.") end
		for _, t in ipairs(N.Trophy.Of) do
			if (hook("CountItem", f.player, t.id) or 0) > 0 then
				c.trophy = t
				local spot = A.floor(c.at + Vector3.new(N.Trophy.away, 0, 0))
				if math.abs(spot.Y - c.at.Y) > N.Trophy.step then spot = c.at + Vector3.new(N.Trophy.away, 0, 0) end
				MODELS.post(c.model, spot, c.at, t.piece)
				return true
			end
		end
		return say(f, "You need a rare piece of a wolf or a bear.")
	end
	function KEYED.Hothouse(f: Fighter): boolean
		local c = own(f)
		if not c then return say(f, "You need your own campfire.") end
		local keep = progress().keep
		local flower = keep(f.player, "flower")
		if not flower then
			for _, id in ipairs((catalogue() or { Order = {} }).Order) do
				if (hook("TakeItem", f.player, id, 1) or 0) > 0 then
					keep(f.player, "flower", id)
					keep(f.player, "flowerDay", today())
					M.grow(c, id)
					return true
				end
			end
			return say(f, "You need a flower to plant.")
		end
		if (keep(f.player, "flowerDay") or 0) >= today() then return say(f, "It has not grown back yet.") end
		if hook("GiveItem", f.player, flower, 1) ~= 0 then return say(f, "Your bag is full.") end
		keep(f.player, "flowerDay", today())
		return true
	end
	function KEYED.Banner(f: Fighter): boolean
		if CARDS.fighting(f.player) then return say(f, "Not in a fight.") end
		local old = banners[f.player]
		if old then old.model:Destroy() end
		local b = { at = A.floor(f.root.Position + f.root.CFrame.LookVector * 2), till = A.now() + N.Banner.time, owner = f } :: any
		b.model = MODELS.banner(b.at, f.root.Position)
		banners[f.player] = b
		A.later(N.Banner.time, function()
			b.model:Destroy()
			for p, x in pairs(banners) do if x == b then banners[p] = nil end end
		end)
		return true
	end
	function KEYED.TheTableIsSet(f: Fighter): boolean
		if CARDS.fighting(f.player) then return say(f, "Not in a fight.") end
		local keep = progress().keep
		if (keep(f.player, "truceDay") or 0) >= today() then return say(f, "Once a day.") end
		local at = A.floor(f.root.Position + f.root.CFrame.LookVector * 3)
		keep(f.player, "truceDay", today())
		local t = { at = at, till = A.now() + N.Truce.time, model = MODELS.fire(at, true) }
		table.insert(truces, t)
		A.later(N.Truce.time, function()
			t.model:Destroy()
			local i = table.find(truces, t)
			if i then table.remove(truces, i) end
		end)
		return true
	end
end

---------------------------------------------------------------------------
function M.bind(api: any)
	A = api
	A.comfort = comfort
	function A.lit(at: Vector3): boolean return M.near(at, N.Light) ~= nil end
	cards(A.CardDeeds.Keyed)
end

-- sitting by a trophy: after a moment you know what you may meet
local function learn(f: Fighter)
	local s = rests[f]
	if not s then
		s = { lookAt = 0 }
		rests[f] = s
	end
	local t = A.now()
	if t < s.lookAt then return end
	s.lookAt = t + 1
	local c = sits(f) and M.near(f.root.Position, N.Warm.studs) or nil
	if not (c and c.trophy) then
		s.since = nil
		return
	end
	s.since = s.since or t
	if t - s.since < N.Trophy.rest then return end
	local known = told[f.player] or {}
	told[f.player] = known
	local new = false
	for kind in pairs(c.trophy.kinds) do
		if (known[kind] or 0) < t then new = true end
		known[kind] = t + N.Trophy.time
	end
	if new then A.FX.say(f, ("For an hour %s do you less harm."):format(c.trophy.name)) end
end

function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		if f.player and #camps > 0 then learn(f) end
	end
	function o.gentle(f: Fighter, by: Fighter): boolean return hooks.gentle(f, by) or #truces > 0 and (truce(f) or truce(by)) end
	function o.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		if #truces > 0 and by and by ~= f and (truce(f) or truce(by)) then return 0 end
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if not by or by == f then return amount end
		local edge = by.player and f.creature and a and not a.ability and edges[by.player]
		if edge and edge.till > A.now() and edge.weapon == by.weapon then amount *= 1 + N.Edge.more end
		local known = f.player and by.creature and told[f.player]
		if known and (known[by.creature] or 0) > A.now() then amount *= 1 - N.Trophy.less end
		return amount
	end
	return o
end

-- F2, tab Fighter, row Camp: a fire in front of you, without coal and without sitting
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	if not f then return false, "Play a character first." end
	local at, words = place(f)
	if not at then return false, words or "" end
	light(f, at)
	return true, "A fire. Sit down by it: hold C."
end

Players.PlayerRemoving:Connect(function(player: Player)
	for i = #camps, 1, -1 do if camps[i].owner == player then out(camps[i]) end end
	local b = banners[player]
	if b then b.model:Destroy() end
	banners[player], litAt[player], edges[player], told[player] = nil, nil, nil, nil
end)

return M
