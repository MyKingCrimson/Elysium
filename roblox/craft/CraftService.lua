-- Elysium: Ringbearers — crafting core: skills, gold, inventory helpers, save journal (server)
-- Put this ModuleScript in ServerScriptService, named "CraftService".
--
-- GameServer owns the profile and calls in here ([ElysiumCraft] patches):
--   CRAFT.init(api)            api = { current, sync, notify, addItem, save }
--   CRAFT.pack(c) / CRAFT.unpackInto(slot, raw)   the "craft" part of a character save
--   CRAFT.onPlay(player, c)    a character slot starts: replay any unfinished market step
--   CRAFT.lockedLoad / lockedSave   session-locked profile reads and writes
--
-- Per character (c.craft):
--   xp = { Mining =, Smithing = }   gold = number
--   pending = { [opId] = op }  market steps written to the save before they touch the market
--   orders = { [orderId] = bookItemId }   buys = { [itemId] = { t =, n = } }
--   book = { known = { [recipeId] = true }, new = { [recipeId] = true },
--            seen = { [baseItemId] = true }, flags = { [questFlag] = true } }   (crafting framework)
--   reserved = { id, recipe, inputs = { [itemId] = n }, station }   materials held by a single craft
--   bulkCur = { id, recipe, inputs, station }   materials taken by the bulk item in progress
--   box = { [stationKind] = { [itemId] = n } }   station collection boxes
-- reserved and bulkCur are journals: anything still in them when a character
-- loads (crash, disconnect mid-craft) is refunded once by RecipeService.
-- Every item or gold change that crosses into the market goes through the
-- journal: write the intent to the profile (session-locked save) first, then
-- do the idempotent market step, then clear the intent. A crash anywhere
-- replays the step on the next load and the market answers it the same way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local S = { D = D, C = C }
local api = {}

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
function S.init(a)
	api = a
end

local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local xp = type(raw.xp) == "table" and raw.xp or {}
	local out = {
		xp = { Mining = tonumber(xp.Mining) or 0, Smithing = tonumber(xp.Smithing) or 0, Crafting = tonumber(xp.Crafting) or 0 },
		gold = math.max(0, math.floor(tonumber(raw.gold) or C.Market.StartingGold)),
		pending = type(raw.pending) == "table" and raw.pending or {},
		orders = type(raw.orders) == "table" and raw.orders or {},
		buys = type(raw.buys) == "table" and raw.buys or {},
		applied = type(raw.applied) == "table" and raw.applied or {},
		book = type(raw.book) == "table" and raw.book or {},
		reserved = type(raw.reserved) == "table" and raw.reserved or nil,
		bulkCur = type(raw.bulkCur) == "table" and raw.bulkCur or nil,
		box = type(raw.box) == "table" and raw.box or {},
	}
	for _, k in ipairs({ "known", "new", "seen", "flags" }) do
		if type(out.book[k]) ~= "table" then out.book[k] = {} end
	end
	return out
end

function S.pack(c)
	local k = c.craft or defaults(nil)
	return { xp = k.xp, gold = k.gold, pending = k.pending, orders = k.orders, buys = k.buys, applied = k.applied,
		book = k.book, reserved = k.reserved, bulkCur = k.bulkCur, box = k.box }
end

function S.unpackInto(slot, raw)
	slot.craft = defaults(raw and raw.craft)
end

function S.current(player)
	return api.current and api.current(player) or nil
end

function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.craft = c.craft or defaults(nil)
	return c.craft, c
end

function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

function S.sync(player)
	if api.sync then api.sync(player) end
	S.publish(player)
end

-- Saves the profile now. Returns true when it is on disk (or when this
-- server runs without saving, as in an unpublished Studio place).
function S.save(player)
	if not api.save then return true end
	local ok, res = pcall(api.save, player)
	if not ok then return false end
	return res ~= false
end

-- owner key of the character playing: stable across servers, unique per slot life
function S.ownerKey(player)
	local _, c = S.data(player)
	if not c then return nil end
	local entry = c
	return ("u%d_%d"):format(player.UserId, entry.created or 0)
end

---------------------------------------------------------------------------
-- Skills and gold
---------------------------------------------------------------------------
function S.level(player, skill)
	local k = S.data(player)
	return k and D.levelForXp(k.xp[skill] or 0) or 1
end

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	player:SetAttribute("Gold", k.gold)
	for _, skill in ipairs(C.Skills.Order) do
		player:SetAttribute(skill .. "XP", k.xp[skill] or 0)
		player:SetAttribute(skill .. "Level", D.levelForXp(k.xp[skill] or 0))
	end
end

local craftEvent -- set by CraftServer
function S.setEvent(ev) craftEvent = ev end
function S.fire(player, ...)
	if craftEvent then craftEvent:FireClient(player, ...) end
end

function S.addXP(player, skill, amount)
	local k = S.data(player)
	if not (k and amount and amount > 0) then return end
	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min((k.xp[skill] or 0) + amount, D.xpForLevel(C.Skills.MaxLevel) * 1.0 + 200000000)
	local after = D.levelForXp(k.xp[skill])
	S.publish(player)
	S.fire(player, "XP", skill, amount, after)
	if after > before then
		S.notify(player, ("%s level %d."):format(skill, after))
		S.fire(player, "LevelUp", skill, after)
	end
end

function S.gold(player)
	local k = S.data(player)
	return k and k.gold or 0
end

function S.addGold(player, n)
	local k = S.data(player)
	n = math.floor(n or 0)
	if not k or n < 0 then return false end
	k.gold += n
	S.publish(player)
	return true
end

function S.spendGold(player, n)
	local k = S.data(player)
	n = math.floor(n or 0)
	if not k or n < 0 or k.gold < n then return false end
	k.gold -= n
	S.publish(player)
	return true
end

---------------------------------------------------------------------------
-- Inventory helpers (the same tables GameServer saves)
---------------------------------------------------------------------------
local function lists(c) return { c.inv.bar, c.inv.bag } end

function S.count(player, id)
	local _, c = S.data(player)
	if not c then return 0 end
	local n = 0
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += s.count end
		end
	end
	return n
end

-- how many of id would fit (stacks first, then empty pack slots)
function S.space(player, id)
	local _, c = S.data(player)
	local def = DEF[id]
	if not (c and def) then return 0 end
	local n = 0
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += math.max(0, def.stack - s.count) end
		end
	end
	for _, s in ipairs(c.inv.bag) do
		if not s then n += def.stack end
	end
	return n
end

-- space check for several items at once (each new stack takes a pack slot)
function S.fits(player, adds)
	local _, c = S.data(player)
	if not c then return false end
	local free = 0
	for _, s in ipairs(c.inv.bag) do if not s then free += 1 end end
	for id, n in pairs(adds) do
		local def = DEF[id]
		if not def then return false end
		local room = 0
		for _, list in ipairs(lists(c)) do
			for _, s in ipairs(list) do
				if s and s.id == id then room += math.max(0, def.stack - s.count) end
			end
		end
		local rest = math.max(0, n - room)
		free -= math.ceil(rest / def.stack)
	end
	return free >= 0
end

-- adds; returns how many did not fit. sync = false to batch.
function S.add(player, id, n, noSync)
	if not api.addItem then return n end
	local _, c = S.data(player)
	if not c then return n end
	-- GameServer.addItem syncs on every call; fine for our volumes
	return api.addItem(player, id, n)
end

-- removes exactly n of id or nothing; returns true when removed
function S.remove(player, id, n, noSync)
	local _, c = S.data(player)
	if not c or n <= 0 then return n == 0 end
	if S.count(player, id) < n then return false end
	local left = n
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i = #list, 1, -1 do
			local s = list[i]
			if left == 0 then break end
			if s and s.id == id then
				local take = math.min(left, s.count)
				s.count -= take
				left -= take
				if s.count <= 0 then
					list[i] = false
					if list == c.inv.bar and c.inv.active == i then c.inv.active = 0 end
				end
			end
		end
	end
	if not noSync then S.sync(player) end
	return true
end

-- removes a whole recipe's inputs atomically ({ [id] = n })
function S.removeAll(player, inputs)
	for id, n in pairs(inputs) do
		if S.count(player, id) < n then return false, id end
	end
	for id, n in pairs(inputs) do S.remove(player, id, n, true) end
	S.sync(player)
	return true
end

-- best pickaxe the player carries that they can use: slot table, def, pick info
function S.findPickaxe(player, oreId)
	local _, c = S.data(player)
	if not c then return nil end
	local level = S.level(player, "Mining")
	local best
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local pick = def and D.pickaxeOf(def)
			if pick and (pick.minLevel or 1) <= level then
				local dur = s.dur or pick.durability
				if dur > 0 and (not oreId or D.canMine(oreId, level, pick)) then
					if not best or pick.tier > best.pick.tier then best = { slot = s, def = def, pick = pick } end
				end
			end
		end
	end
	return best
end

-- the highest-tier pickaxe carried (any wear), for the model on the back
function S.carriedPick(player)
	local _, c = S.data(player)
	if not c then return nil end
	local bestId, bestTier
	for _, list in ipairs(lists(c)) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local pick = def and D.pickaxeOf(def)
			if pick and (not bestTier or pick.tier > bestTier) then bestId, bestTier = s.id, pick.tier end
		end
	end
	return bestId
end

-- uses durability on a carried tool slot; returns remaining
function S.wear(slotTable, def, amount)
	local pick = D.pickaxeOf(def)
	local max = pick and pick.durability or 500
	slotTable.dur = math.max(0, (slotTable.dur or max) - amount)
	return slotTable.dur, max
end

---------------------------------------------------------------------------
-- Journal (pending steps) and op ids
---------------------------------------------------------------------------
function S.newOpId()
	return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 20)
end

function S.addPending(player, op)
	local k = S.data(player)
	k.pending[op.id] = op
end

function S.clearPending(player, opId)
	local k = S.data(player)
	if k then k.pending[opId] = nil end
end

-- applied op ids (so a replayed collection is never paid twice); kept 30 days
function S.markApplied(player, opId)
	local k = S.data(player)
	k.applied[opId] = os.time()
	local cutoff = os.time() - C.Market.OpKeepDays * 86400
	for id, t in pairs(k.applied) do
		if t < cutoff then k.applied[id] = nil end
	end
end
function S.wasApplied(player, opId)
	local k = S.data(player)
	return k and k.applied[opId] ~= nil
end

local replayHandlers = {}
function S.onReplay(kind, fn) replayHandlers[kind] = fn end

local playHooks = {}
-- fn(player, c) runs when a character slot starts playing (refund journals, discovery)
function S.onPlayHook(fn) table.insert(playHooks, fn) end

function S.onPlay(player, c)
	c.craft = c.craft or defaults(nil)
	S.publish(player)
	for _, fn in ipairs(playHooks) do
		local ok, err = pcall(fn, player, c)
		if not ok then warn("CraftService: play hook failed: " .. tostring(err)) end
	end
	task.spawn(function()
		task.wait(1)
		S.replay(player)
	end)
end

function S.replay(player)
	local k = S.data(player)
	if not k then return end
	for id, op in pairs(k.pending) do
		local h = replayHandlers[op.kind]
		if h then
			local ok, err = pcall(h, player, op)
			if not ok then warn("CraftService: replay " .. tostring(op.kind) .. " failed: " .. tostring(err)) end
		end
	end
end

---------------------------------------------------------------------------
-- Session-locked profile load / save (used by GameServer)
---------------------------------------------------------------------------
S.Lock = { StaleSeconds = 600, Retries = 6, RetryWait = 3 }

-- returns ok, raw (data table or nil) | false, reason
function S.lockedLoad(store, key)
	local jobId = game.JobId ~= "" and game.JobId or ("studio-" .. tostring(RunService:IsStudio()))
	for attempt = 1, S.Lock.Retries do
		local blocked
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				blocked = nil
				old = type(old) == "table" and old or nil
				local lock = old and old.lock
				if lock and lock.job ~= jobId and os.time() - (lock.t or 0) < S.Lock.StaleSeconds then
					blocked = lock
					return nil -- cancel: another server holds this save
				end
				old = old or { version = 1 }
				old.lock = { job = jobId, t = os.time() }
				return old
			end)
		end)
		if ok and not blocked then return true, result end
		if not ok then warn("CraftService: locked load error " .. tostring(result)) end
		task.wait(S.Lock.RetryWait)
	end
	return false, "Your save is still open on another server. Rejoin in a minute."
end

-- returns ok, lost (lost = another server took the lock: stop saving)
function S.lockedSave(store, key, data, release)
	local jobId = game.JobId ~= "" and game.JobId or ("studio-" .. tostring(RunService:IsStudio()))
	local lost = false
	local ok, err = pcall(function()
		store:UpdateAsync(key, function(old)
			lost = false
			local lock = type(old) == "table" and old.lock
			if lock and lock.job ~= jobId and os.time() - (lock.t or 0) < S.Lock.StaleSeconds then
				lost = true
				return nil
			end
			data.lock = (not release) and { job = jobId, t = os.time() } or nil
			return data
		end)
	end)
	if not ok then warn("CraftService: save error " .. tostring(err)) end
	return ok and not lost, lost
end

---------------------------------------------------------------------------
-- Stores: real DataStore / MemoryStore when the place can use them, else an
-- in-memory stand-in with the same calls (unpublished Studio places).
-- The stand-in re-runs UpdateAsync transforms when the key changed in
-- between, like the real thing, so the market's retry-safety gets tested.
---------------------------------------------------------------------------
local Mock = {}
Mock.__index = Mock
local mockData = {}
function Mock.new(name)
	mockData[name] = mockData[name] or {}
	return setmetatable({ name = name, data = mockData[name], versions = {}, mock = true }, Mock)
end
local function deep(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in pairs(v) do o[k] = deep(x) end
	return o
end
function Mock:GetAsync(key) return deep(self.data[key]) end
function Mock:SetAsync(key, v) self.data[key] = deep(v) self.versions[key] = (self.versions[key] or 0) + 1 end
function Mock:RemoveAsync(key) local v = self.data[key] self.data[key] = nil return v end
function Mock:UpdateAsync(key, fn, _expiry)
	for _ = 1, 20 do
		local ver = self.versions[key] or 0
		local new = fn(deep(self.data[key]))
		if S.MockYield then task.wait(S.MockYield) end -- tests: let other writers interleave
		if (self.versions[key] or 0) == ver then
			if new == nil then return nil end
			self.data[key] = deep(new)
			self.versions[key] = ver + 1
			return deep(new)
		end
	end
	error("mock UpdateAsync: too much contention")
end
-- sorted map / hash map stand-ins
function Mock:GetRangeAsync() local out = {} for k, v in pairs(self.data) do table.insert(out, { key = k, value = deep(v) }) end return out end

S.Mock = Mock

local storeCache = {}
function S.dataStore(name)
	if storeCache[name] then return storeCache[name] end
	local st
	local ok, res = pcall(function()
		local s = game:GetService("DataStoreService"):GetDataStore(name)
		s:GetAsync("__probe") -- fails in unpublished places
		return s
	end)
	if ok then st = res else st = Mock.new(name) warn("CraftService: DataStore " .. name .. " unavailable, using an in-memory stand-in") end
	storeCache[name] = st
	return st
end

function S.memoryMap(name)
	local key = "mem:" .. name
	if storeCache[key] then return storeCache[key] end
	local st
	local ok, res = pcall(function()
		local m = game:GetService("MemoryStoreService"):GetSortedMap(name)
		m:GetAsync("__probe")
		return m
	end)
	if ok then st = res else st = Mock.new(key) end
	storeCache[key] = st
	return st
end

function S.isMock(store) return type(store) == "table" and store.mock == true end

return S
