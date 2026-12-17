-- Elysium: Ringbearers — recipe knowledge and unlocks, collection boxes, refunds (server)
-- Put this ModuleScript in ServerScriptService, named "RecipeService".
--
-- Per character, saved permanently in c.craft.book (CraftService packs it):
--   known  recipes learned          new    recipes not yet looked at ("new" badge)
--   seen   base items ever obtained (component discovery)   flags  quest flags
-- Unlock sources: starter, recipe scroll (read from the pack), quest grant,
-- NPC dialogue (level / quest flag), component discovery (first time an item
-- is obtained, every recipe paired with it unlocks).
--
-- Also the station collection boxes (items that did not fit the pack) and the
-- refund of materials held in a journal (single craft reservation, bulk item
-- in progress). Journals are cleared in the same step that gives the items
-- back, so a refund happens exactly once whichever runs first: this code or
-- the next load after a crash.
--
-- GameServer calls RS.onInventory(player, c) after every inventory change and
-- RS.useScroll(player, list, i) when a scroll is used ([ElysiumRecipe] patch).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local Recipes = require(Craft:WaitForChild("Recipes"))
-- [Wardrobe] underarmour goes to the character's wardrobe; looked up on first use (absent in the offline tests)
local ward
local function wardrobe()
	if ward == nil then
		local ok, w = pcall(function()
			return require(game:GetService("ServerScriptService"):FindFirstChild("Wardrobe", true))
		end)
		ward = ok and w or false
	end
	return ward or nil
end
local R = Recipes.R

local RS = { Recipes = Recipes }
local S, D, C

function RS.init(service)
	S = service
	D, C = S.D, S.C
	S.onPlayHook(function(player, c) RS.onPlay(player, c) end)
end

local function book(player)
	local k, c = S.data(player)
	return k and k.book, k, c
end

---------------------------------------------------------------------------
-- Knowledge
---------------------------------------------------------------------------
function RS.knows(player, rid)
	local b = book(player)
	return b ~= nil and b.known[rid] == true
end

-- learns recipes; returns the ids that were new. quiet = no toast (starter set)
function RS.learn(player, rids, sourceText, quiet)
	local b = book(player)
	if not b then return {} end
	local fresh = {}
	for _, rid in ipairs(rids) do
		if Recipes.get(rid) and not b.known[rid] then
			b.known[rid] = true
			if not quiet then b.new[rid] = true end
			table.insert(fresh, rid)
		end
	end
	if #fresh > 0 and not quiet then
		local names = {}
		for i, rid in ipairs(fresh) do
			if i > 4 then table.insert(names, ("and %d more"):format(#fresh - 4)) break end
			table.insert(names, Recipes.itemName(Recipes.get(rid).outputItem))
		end
		S.fire(player, "RecipesLearned", fresh, table.concat(names, ", "), sourceText)
	end
	return fresh
end

function RS.forget(player, rids)
	local b = book(player)
	if not b then return end
	for _, rid in ipairs(rids) do b.known[rid] = nil b.new[rid] = nil end
end

function RS.markSeen(player, rid)
	local b = book(player)
	if not b then return end
	if rid == "*" then b.new = {} else b.new[rid] = nil end
end

function RS.flag(player, name)
	local b = book(player)
	return b ~= nil and b.flags[name] == true
end

-- the client's view of the book
function RS.state(player)
	local b = book(player)
	if not b then return nil end
	return { known = b.known, new = b.new, flags = b.flags, best = type(b.best) == "table" and b.best or {} }
end

---------------------------------------------------------------------------
-- Component discovery: the first time a player obtains an item
---------------------------------------------------------------------------
local function scan(player, c, quiet)
	local b = c and c.craft and c.craft.book
	if not b then return end
	local fresh = {}
	local function see(id)
		local base = Recipes.baseItemOf(id)
		if base and not b.seen[base] then
			b.seen[base] = true
			local list = Recipes.pairedWith(base)
			if list then for _, rid in ipairs(list) do table.insert(fresh, rid) end end
		end
	end
	for _, list in ipairs({ c.inv and c.inv.bar or {}, c.inv and c.inv.bag or {} }) do
		for _, s in ipairs(list) do
			if s and s.id then see(s.id) end
		end
	end
	if type(c.equipment) == "table" then
		for _, v in pairs(c.equipment) do
			if type(v) == "string" then see(v) elseif type(v) == "table" and type(v.id) == "string" then see(v.id) end
		end
	end
	if #fresh > 0 then RS.learn(player, fresh, "Discovered", quiet) end
end

-- after every inventory change (GameServer sync); cheap: a pass over ~35 slots
function RS.onInventory(player, c)
	if not (S and c and c.craft) then return end
	local cur = select(2, S.data(player))
	if cur ~= c then return end
	scan(player, c, false)
end

function RS.discover(player)
	local _, _, c = book(player)
	if c then scan(player, c, false) end
end

---------------------------------------------------------------------------
-- Character starts playing: starter recipes, refund journals, first scan
---------------------------------------------------------------------------
function RS.onPlay(player, c)
	local k = c.craft
	local starters = {}
	for _, rec in ipairs(Recipes.all()) do
		for _, src in ipairs(rec.unlockSources) do
			if src.type == "starter" then table.insert(starters, rec.id) end
		end
	end
	for _, rid in ipairs(starters) do k.book.known[rid] = true end
	-- anything a crash or a disconnect left in a journal goes back once
	if k.reserved then RS.refundJournal(player, c, "reserved", "Your unfinished craft was refunded.") end
	if k.bulkCur then RS.refundJournal(player, c, "bulkCur", "The bulk item in progress was refunded.") end
	task.defer(function()
		if select(2, S.data(player)) == c then scan(player, c, false) S.publish(player) end
	end)
end

---------------------------------------------------------------------------
-- Giving items: the pack first, then the station's collection box
---------------------------------------------------------------------------
-- adds to a character that may not be the one playing (a slot switched mid-craft)
local function addInto(player, c, id, n)
	local w = wardrobe()
	if w and w.isUnder(id) then return w.claim(c, id, n) end -- [Wardrobe] underarmour never goes in the pack (the wardrobe, else the box)
	if select(2, S.data(player)) == c then return S.add(player, id, n) end
	local def = D.get(id)
	if not def then return n end
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(list) do
			if n == 0 then break end
			if s and s.id == id and s.count < def.stack then
				local m = math.min(n, def.stack - s.count)
				s.count += m
				n -= m
			end
		end
	end
	for i, s in ipairs(c.inv.bag) do
		if n == 0 then break end
		if not s then
			local m = math.min(n, def.stack)
			c.inv.bag[i] = { id = id, count = m }
			n -= m
		end
	end
	return n
end

local function boxPut(c, station, id, n)
	if n <= 0 then return end
	c.craft.box[station] = c.craft.box[station] or {}
	local b = c.craft.box[station]
	b[id] = (b[id] or 0) + n
end

-- returns how many went to the box
function RS.giveOrBox(player, c, station, id, n)
	local left = addInto(player, c, id, n)
	if left > 0 then
		boxPut(c, station or "Workbench", id, left)
		if select(2, S.data(player)) == c then
			S.notify(player, ("Your pack is full: %d %s went to the %s's collection box."):format(left, Recipes.itemName(id),
				((C.Smithing.Stations[station or ""] or {}).name or "station"):lower()))
		end
	end
	return left
end

-- gives a journal's inputs back and clears the journal in the same step
function RS.refundJournal(player, c, field, note)
	local k = c and c.craft
	local j = k and k[field]
	if not j then return false end
	k[field] = nil
	local boxed = 0
	if type(j.inputs) == "table" then
		for id, n in pairs(j.inputs) do
			if type(id) == "string" and type(n) == "number" and n > 0 and D.get(id) then
				boxed += RS.giveOrBox(player, c, j.station, id, math.floor(n))
			end
		end
	end
	if note and select(2, S.data(player)) == c then S.notify(player, note) end
	return true, boxed
end

function RS.boxCounts(player)
	local k = S.data(player)
	local out = {}
	if not k then return out end
	for station, b in pairs(k.box) do
		local n = 0
		for _, m in pairs(b) do n += m end
		if n > 0 then out[station] = n end
	end
	return out
end

-- moves a station's box into the pack, as far as it fits
function RS.collect(player, station)
	local k, c = S.data(player)
	if not k then return false, "Play a character first." end
	local b = k.box[station]
	if not b or next(b) == nil then return false, "The collection box is empty." end
	local moved = 0
	for id, n in pairs(b) do
		if D.get(id) then
			local left = S.add(player, id, n)
			moved += n - left
			b[id] = left > 0 and left or nil
		else
			b[id] = nil
		end
	end
	if next(b) == nil then k.box[station] = nil end
	if moved == 0 then return false, "Your pack is full." end
	return true, moved
end

---------------------------------------------------------------------------
-- Recipe scrolls (tradeable; consumed on use)
---------------------------------------------------------------------------
function RS.useScroll(player, list, i)
	if not S then return false end
	local s = list[i]
	local def = s and D.get(s.id)
	local teaches = def and def.scroll and def.scroll.teaches
	if not teaches then return false end
	local b = book(player)
	if not b then return false end
	local any = false
	for _, rid in ipairs(teaches) do if not b.known[rid] then any = true end end
	if not any then
		S.notify(player, "You already know everything this scroll teaches.")
		return true
	end
	if R.Unlock.ScrollConsumed then
		s.count -= 1
		if s.count <= 0 then list[i] = false end
	end
	RS.learn(player, teaches, "Read " .. (def.name or "a scroll"))
	S.sync(player)
	return true
end

---------------------------------------------------------------------------
-- NPC teachers (dialogue reveals hidden recipes)
---------------------------------------------------------------------------
function RS.talk(player, npcId)
	local T = R.Teachers[npcId]
	if not T then return nil end
	local b = book(player)
	if not b then return nil end
	local taught, missing = {}, {}
	for _, e in ipairs(T.teaches) do
		local rec = Recipes.get(e.recipe)
		if rec and not b.known[e.recipe] then
			local lvl = S.level(player, e.skill or rec.skill)
			if lvl >= (e.level or 0) and (not e.flag or b.flags[e.flag]) then
				table.insert(taught, e.recipe)
			else
				local need = {}
				if lvl < (e.level or 0) then table.insert(need, ("%s %d"):format(e.skill or rec.skill, e.level)) end
				if e.flag and not b.flags[e.flag] then
					local q = R.Quests[e.flag]
					table.insert(need, q and q.name or "a quest")
				end
				table.insert(missing, { recipe = e.recipe, need = table.concat(need, " and ") })
			end
		end
	end
	local fresh = RS.learn(player, taught, "Taught by the " .. T.name:lower())
	local lines = { T.greeting }
	if #fresh > 0 then
		table.insert(lines, "Watch closely. There: now you know it.")
	elseif #missing > 0 then
		table.insert(lines, T.notYet)
	else
		table.insert(lines, "I have nothing more to teach you.")
	end
	return { name = T.name, title = T.title, lines = lines, taught = fresh, missing = missing }
end

---------------------------------------------------------------------------
-- Quests (no quest system yet: ServerStorage.RecipeGrant answers ("quest", player, id))
---------------------------------------------------------------------------
function RS.grantQuest(player, questId)
	local q = R.Quests[questId]
	local b = book(player)
	if not (q and b) then return false end
	b.flags[questId] = true
	RS.learn(player, q.grants or {}, "Quest reward: " .. q.name)
	return true
end


return RS
