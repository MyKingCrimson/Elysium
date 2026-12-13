-- Elysium: Ringbearers — The Trade Ledger: cross-server order book market (server)
-- Put this ModuleScript in ServerScriptService, named "MarketService".
--
-- One order book per item id (grade included: "Sword_Steel@Fine" and
-- "Sword_Steel@Masterwork" are different books). A book is ONE DataStore key
-- (ElysiumMarketBooks_v1, "B_<item>") holding its orders, collection boxes,
-- 30 days of price history, its guide price, a short trade log and the ids of
-- every operation applied to it. Matching happens inside a single
-- UpdateAsync on that key, so a fill changes both orders in one atomic write
-- and two servers can never fill the same order. A MemoryStore lease
-- (ElysiumMarketLocks_v1) is taken around each write so servers queue
-- instead of fighting, and a MemoryStore sorted map (ElysiumMarketIndex_v1)
-- keeps each book's best bid / ask / guide for fast search.
--
-- Escrow and the player's save: placing an order first takes the items or
-- gold out of the pack and writes a "pending" step into the character's save
-- (session-locked, CraftService journal), and only then writes the book.
-- Every book write is keyed by an operation id: a retry, a crash or a second
-- server replaying the step gets the same answer and changes nothing twice.
-- Collecting works the same way the other direction.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local M = {}
local S, D, C, MC

local books, locks, index, logStore
local cache = {} -- [item] = { t, book }

function M.init(service)
	S = service
	D, C = S.D, S.C
	MC = C.Market
	books = S.dataStore(MC.Stores.Books)
	logStore = S.dataStore(MC.Stores.Log)
	locks = S.memoryMap(MC.Stores.Locks)
	index = S.memoryMap(MC.Stores.Index)
	S.onReplay("place", function(player, op) M.finishPlace(player, op) end)
	S.onReplay("collect", function(player, op) M.finishCollect(player, op) end)
end

local function day(t) return math.floor((t or os.time()) / 86400) end
local function bookKey(item) return "B_" .. item end

---------------------------------------------------------------------------
-- Tradeable items
---------------------------------------------------------------------------
function M.tradeable(id)
	if type(id) ~= "string" or #id > 44 then return false end
	local def = D.get(id)
	if not def then return false end
	if not D.category(id) then return false end
	return D.guideValue(id) > 0
end

local allIds
function M.allIds()
	if allIds then return allIds end
	allIds = {}
	for id in pairs(D.Items) do
		if M.tradeable(id) then table.insert(allIds, id) end
	end
	for _, f in ipairs(D.forgeables(nil)) do
		for _, g in ipairs(D.GradeOrder) do
			local id = D.withGrade(f.base, g)
			if M.tradeable(id) then table.insert(allIds, id) end
		end
	end
	-- (crafting framework) crafted items, one book per grade like forged items
	local okR, Recipes = pcall(function() return require(game:GetService("ReplicatedStorage").Craft.Recipes) end)
	if okR and Recipes then
		for _, rec in ipairs(Recipes.forSkill("Crafting")) do
			for _, g in ipairs(D.GradeOrder) do
				local id = Recipes.outputId(rec, g)
				if M.tradeable(id) then table.insert(allIds, id) end
			end
		end
	end
	-- raw goods first (what most people trade), then by value
	local rank = { ore = 1, gem = 2, bar = 3, material = 4, component = 5, scroll = 6, gear = 7 }
	table.sort(allIds, function(a, b)
		local ra, rb = rank[D.category(a)] or 9, rank[D.category(b)] or 9
		if ra ~= rb then return ra < rb end
		local va, vb = D.guideValue(a), D.guideValue(b)
		if va ~= vb then return va < vb end
		return a < b
	end)
	return allIds
end

---------------------------------------------------------------------------
-- Book mutation: lease + atomic UpdateAsync, retry-safe transforms
---------------------------------------------------------------------------
local function emptyBook(item)
	return { item = item, orders = {}, hist = {}, guide = D.guideValue(item), guideBase = D.guideValue(item), guideDay = day(), ops = {}, log = {}, v = 1 }
end

local function prune(book, t)
	local cutoff = t - MC.OpKeepDays * 86400
	for id, op in pairs(book.ops) do
		if op.t < cutoff then book.ops[id] = nil end
	end
	local oldest = day(t) - MC.HistoryDays
	for d in pairs(book.hist) do
		if tonumber(d) < oldest then book.hist[d] = nil end
	end
	while #book.log > MC.LogSize do table.remove(book.log, 1) end
end

local function acquire(key)
	local token = HttpService:GenerateGUID(false)
	for _ = 1, 30 do
		local ok, res = pcall(function()
			return locks:UpdateAsync(key, function(old)
				if old ~= nil and old ~= token then return nil end
				return token
			end, MC.LockSeconds)
		end)
		if ok and res == token then return token end
		task.wait(0.12 + math.random() * 0.1)
	end
	return nil
end

local function release(key, token)
	-- clear our own lease (a stale one expires by itself after LockSeconds)
	pcall(function()
		if locks:GetAsync(key) == token then locks:RemoveAsync(key) end
	end)
end

-- fn(book, t) -> result (must only read/write book: it can run more than once)
function M.mutate(item, fn)
	local key = bookKey(item)
	local token = acquire("L_" .. item)
	if not token then error("The Trade Ledger is busy. Try again.") end
	local result
	local ok, err = pcall(function()
		local t = os.time()
		local saved = books:UpdateAsync(key, function(old)
			local book = type(old) == "table" and old or emptyBook(item)
			result = fn(book, t)
			prune(book, t)
			return book
		end)
		cache[item] = { t = os.clock(), book = saved }
	end)
	release("L_" .. item, token)
	if not ok then error(err) end
	M.reindex(item)
	return result
end

function M.read(item, maxAge)
	local c = cache[item]
	if c and os.clock() - c.t < (maxAge or 5) then return c.book end
	local ok, book = pcall(function() return books:GetAsync(bookKey(item)) end)
	if not ok then return c and c.book or nil end
	book = type(book) == "table" and book or emptyBook(item)
	cache[item] = { t = os.clock(), book = book }
	return book
end

local function best(book)
	local bb, bs, depthB, depthS = nil, nil, 0, 0
	for _, o in pairs(book.orders) do
		if not o.cancelled and o.filled < o.qty then
			if o.side == "buy" then
				if not bb or o.price > bb then bb = o.price end
				depthB += o.qty - o.filled
			else
				if not bs or o.price < bs then bs = o.price end
				depthS += o.qty - o.filled
			end
		end
	end
	return bb, bs, depthB, depthS
end
M.best = best

function M.reindex(item)
	local book = cache[item] and cache[item].book
	if not book then return end
	local bb, bs = best(book)
	local v = 0
	local h = book.hist[tostring(day())]
	if h then v = h.v end
	pcall(function()
		index:SetAsync(item, { bb = bb or 0, bs = bs or 0, g = book.guide, v = v }, MC.IndexSeconds)
	end)
end

local idxCache = {}
function M.indexOf(item)
	local c = idxCache[item]
	if c and os.clock() - c.t < 20 then return c.v end
	local ok, v = pcall(function() return index:GetAsync(item) end)
	v = ok and v or nil
	idxCache[item] = { t = os.clock(), v = v }
	return v
end

function M.guide(item)
	local book = cache[item] and cache[item].book
	if book then return book.guide end
	local i = M.indexOf(item)
	if i and i.g and i.g > 0 then return i.g end
	return D.guideValue(item)
end

-- guide: volume-weighted average of the last GuideDays days with trades,
-- moving at most GuideStep from the day's opening guide (anti-spike)
local function updateGuide(book, t)
	local today = day(t)
	if book.guideDay ~= today then
		book.guideBase = book.guide
		book.guideDay = today
	end
	local vol, gold = 0, 0
	for d = today - MC.GuideDays + 1, today do
		local h = book.hist[tostring(d)]
		if h then vol += h.v gold += h.g end
	end
	if vol <= 0 then return end
	local target = gold / vol
	local lo, hi = book.guideBase * (1 - MC.GuideStep), book.guideBase * (1 + MC.GuideStep)
	book.guide = math.max(1, math.floor(math.clamp(target, lo, hi) + 0.5))
end

---------------------------------------------------------------------------
-- Book transforms (pure on the book)
---------------------------------------------------------------------------
local function sortedOpp(book, side, limit, owner)
	local out = {}
	for _, o in pairs(book.orders) do
		if o.side ~= side and not o.cancelled and o.filled < o.qty and o.owner ~= owner then
			if (side == "buy" and o.price <= limit) or (side == "sell" and o.price >= limit) then
				table.insert(out, o)
			end
		end
	end
	table.sort(out, function(a, b)
		if a.price ~= b.price then
			if side == "buy" then return a.price < b.price end
			return a.price > b.price
		end
		if a.t ~= b.t then return a.t < b.t end
		return a.id < b.id
	end)
	return out
end

local function countOrders(book)
	local n = 0
	for _ in pairs(book.orders) do n += 1 end
	return n
end

function M.tPlace(op)
	return function(book, t)
		if book.ops[op.id] then return book.ops[op.id].r end
		local r
		if countOrders(book) >= MC.MaxOrdersPerBook then
			r = { err = "This item's ledger is full. Try again later." }
			book.ops[op.id] = { t = t, r = r }
			return r
		end
		local order = { id = op.id, side = op.side, owner = op.owner, price = op.price, qty = op.qty, filled = 0, t = op.t, coll = { items = 0, gold = 0 } }
		local trades = {}
		for _, o in ipairs(sortedOpp(book, op.side, op.price, op.owner)) do
			local remaining = order.qty - order.filled
			if remaining <= 0 then break end
			local n = math.min(remaining, o.qty - o.filled)
			local price = o.price -- the resting order's price
			o.filled += n
			order.filled += n
			local buyer, seller = order, o
			if op.side == "sell" then buyer, seller = o, order end
			seller.coll.gold += math.floor(n * price * (1 - MC.Tax))
			buyer.coll.items += n
			buyer.coll.gold += (buyer.price - price) * n -- escrow above the trade price comes back
			local dk = tostring(day(t))
			local h = book.hist[dk] or { v = 0, g = 0 }
			h.v += n
			h.g += n * price
			book.hist[dk] = h
			local tr = { t = t, q = n, p = price, b = buyer.owner, s = seller.owner, bo = buyer.id, so = seller.id }
			table.insert(book.log, tr)
			table.insert(trades, tr)
		end
		book.orders[order.id] = order
		if #trades > 0 then updateGuide(book, t) end
		r = { ok = true, filled = order.filled, trades = trades }
		book.ops[op.id] = { t = t, r = { ok = true, filled = order.filled, n = #trades } }
		return r
	end
end

function M.tCancel(orderId, owner)
	return function(book)
		local o = book.orders[orderId]
		if not o then return { err = "No such order." } end
		if o.owner ~= owner then return { err = "Not your order." } end
		if o.cancelled or o.filled >= o.qty then return { ok = true, already = true } end
		local remaining = o.qty - o.filled
		if o.side == "sell" then o.coll.items += remaining else o.coll.gold += remaining * o.price end
		o.cancelled = true
		return { ok = true, remaining = remaining, side = o.side }
	end
end

function M.tCollect(orderId, owner, opId, maxItems)
	return function(book, t)
		if book.ops[opId] then return book.ops[opId].r end
		local o = book.orders[orderId]
		local r
		if not o or o.owner ~= owner then
			r = { items = 0, gold = 0, gone = true }
		else
			local items = math.min(o.coll.items, math.max(0, maxItems))
			local gold = o.coll.gold
			o.coll.items -= items
			o.coll.gold = 0
			local done = (o.cancelled or o.filled >= o.qty) and o.coll.items == 0 and o.coll.gold == 0
			if done then book.orders[orderId] = nil end
			r = { items = items, gold = gold, gone = done }
		end
		book.ops[opId] = { t = t, r = r }
		return r
	end
end

---------------------------------------------------------------------------
-- Player side
---------------------------------------------------------------------------
local function owner(player) return S.ownerKey(player) end

-- full-durability count for tools; plain count otherwise
local function tradeCount(player, id)
	local _, c = S.data(player)
	if not c then return 0 end
	local def = D.get(id)
	local n = 0
	for _, l in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(l) do
			if s and s.id == id and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end
		end
	end
	return n
end
M.tradeCount = tradeCount

local function removeTradeable(player, id, n)
	local _, c = S.data(player)
	if tradeCount(player, id) < n then return false end
	local left = n
	for _, l in ipairs({ c.inv.bag, c.inv.bar }) do
		for i = #l, 1, -1 do
			local s = l[i]
			if left == 0 then break end
			if s and s.id == id and not s.dur then
				local take = math.min(left, s.count)
				s.count -= take
				left -= take
				if s.count <= 0 then
					l[i] = false
					if l == c.inv.bar and c.inv.active == i then c.inv.active = 0 end
				end
			end
		end
	end
	return left == 0
end

local function buyLimitLeft(player, id)
	local k = S.data(player)
	local cat = D.category(id) or "gear"
	local limit = MC.BuyLimits[cat] or 100
	local b = k.buys[id]
	if not b or os.time() - b.t > MC.BuyLimitHours * 3600 then return limit, limit end
	return math.max(0, limit - b.n), limit
end
M.buyLimitLeft = buyLimitLeft

local function useBuyLimit(player, id, n)
	local k = S.data(player)
	local b = k.buys[id]
	if not b or os.time() - b.t > MC.BuyLimitHours * 3600 then
		b = { t = os.time(), n = 0 }
		k.buys[id] = b
	end
	b.n = math.max(0, b.n + n)
end

function M.priceBounds(id)
	local g = M.guide(id)
	return math.max(1, math.floor(g * MC.PriceMin)), math.max(1, math.ceil(g * MC.PriceMax)), g
end

local function orderCount(player)
	local k = S.data(player)
	local n = 0
	for _ in pairs(k.orders) do n += 1 end
	for _, op in pairs(k.pending) do if op.kind == "place" then n += 1 end end
	return n
end

local busy = {} -- [player] = true while a market call runs (double-click guard)

local function guarded(player, fn)
	if busy[player] then return false, "One moment..." end
	busy[player] = true
	local res = table.pack(pcall(fn))
	busy[player] = nil
	if not res[1] then
		warn("MarketService: " .. tostring(res[2]))
		return false, tostring(res[2]):gsub("^.-:%d+: ", "")
	end
	return table.unpack(res, 2, res.n)
end

-- step 3 of placing: write the book, then settle the journal
function M.finishPlace(player, op)
	local ok, r = pcall(M.mutate, op.item, M.tPlace(op))
	if not ok then return false, "The Trade Ledger did not answer. Your order is kept and will be placed when it does." end
	local k = S.data(player)
	if not k or not k.pending[op.id] then return true, r end
	if r.err then
		-- refused: give the escrow back
		if op.side == "sell" then
			if not S.fits(player, { [op.item] = op.qty }) then return false, "Make room in your pack to take back your goods." end
			S.add(player, op.item, op.qty)
		else
			S.addGold(player, op.qty * op.price)
			useBuyLimit(player, op.item, -op.qty)
		end
		S.clearPending(player, op.id)
		S.save(player)
		S.sync(player)
		return false, r.err
	end
	k.orders[op.id] = { item = op.item, side = op.side, qty = op.qty, price = op.price, t = op.t }
	S.clearPending(player, op.id)
	task.spawn(S.save, player)
	if r.trades and #r.trades > 0 then
		pcall(function() logStore:SetAsync("T_" .. op.id, { item = op.item, trades = r.trades }) end)
		for _, tr in ipairs(r.trades) do
			print(("[TradeLedger] %s x%d @ %d  buyer %s  seller %s"):format(op.item, tr.q, tr.p, tr.b, tr.s))
		end
	end
	return true, r
end

function M.place(player, id, side, qty, price)
	return guarded(player, function()
		if not M.tradeable(id) then return false, "That can't be traded." end
		if side ~= "buy" and side ~= "sell" then return false, "Buy or sell?" end
		qty = math.floor(tonumber(qty) or 0)
		price = math.floor(tonumber(price) or 0)
		if qty < 1 or qty > MC.MaxQuantity then return false, "Choose a quantity." end
		local lo, hi = M.priceBounds(id)
		if price < lo or price > hi then return false, ("Price must be between %d and %d gold."):format(lo, hi) end
		if orderCount(player) >= MC.MaxOrdersPerCharacter then return false, "You have too many open orders." end
		local k = S.data(player)
		if not k then return false, "Play a character first." end
		local own = owner(player)
		-- escrow
		if side == "sell" then
			if tradeCount(player, id) < qty then
				return false, D.pickaxeOf(D.get(id) or {}) and "You don't have that many in full repair." or "You don't have that many."
			end
			removeTradeable(player, id, qty)
		else
			local left = buyLimitLeft(player, id)
			if qty > left then return false, ("Buy limit: %d more in the next %d hours."):format(left, MC.BuyLimitHours) end
			if not S.spendGold(player, qty * price) then return false, "Not enough gold." end
			useBuyLimit(player, id, qty)
		end
		local op = { kind = "place", id = S.newOpId(), item = id, side = side, qty = qty, price = price, owner = own, t = os.time() }
		S.addPending(player, op)
		if not S.save(player) then
			-- nothing reached the market: undo in memory (the next good save overwrites)
			S.clearPending(player, op.id)
			if side == "sell" then S.add(player, id, qty) else S.addGold(player, qty * price) useBuyLimit(player, id, -qty) end
			S.sync(player)
			return false, "Could not save. Nothing was placed."
		end
		S.sync(player)
		return M.finishPlace(player, op)
	end)
end

function M.cancel(player, orderId)
	return guarded(player, function()
		local k = S.data(player)
		local o = k and type(orderId) == "string" and k.orders[orderId]
		if not o then return false, "No such order." end
		local r = M.mutate(o.item, M.tCancel(orderId, owner(player)))
		if r.err then return false, r.err end
		if o.side == "buy" and r.remaining then useBuyLimit(player, o.item, -r.remaining) end
		return true, r
	end)
end

-- step 3 of collecting
function M.finishCollect(player, op)
	local k = S.data(player)
	if not k or not k.pending[op.id] then return true end
	local ok, r = pcall(M.mutate, op.item, M.tCollect(op.orderId, owner(player), op.id, op.maxItems))
	if not ok then return false, "The Trade Ledger did not answer. Try again." end
	if S.wasApplied(player, op.id) then
		S.clearPending(player, op.id)
		return true, r
	end
	if r.items > 0 and not S.fits(player, { [op.item] = r.items }) then
		return false, "Make room in your pack to collect." -- stays pending; the book remembers the answer
	end
	if r.items > 0 then S.add(player, op.item, r.items) end
	if r.gold > 0 then S.addGold(player, r.gold) end
	S.markApplied(player, op.id)
	S.clearPending(player, op.id)
	if r.gone then k.orders[op.orderId] = nil end
	S.save(player)
	S.sync(player)
	return true, r
end

function M.collect(player, orderId)
	return guarded(player, function()
		local k = S.data(player)
		local o = k and type(orderId) == "string" and k.orders[orderId]
		if not o then return false, "No such order." end
		for _, p in pairs(k.pending) do
			if p.kind == "collect" and p.orderId == orderId then return M.finishCollect(player, p) end
		end
		local room = S.space(player, o.item)
		local op = { kind = "collect", id = S.newOpId(), item = o.item, orderId = orderId, maxItems = room }
		S.addPending(player, op)
		if not S.save(player) then
			S.clearPending(player, op.id)
			return false, "Could not save. Try again."
		end
		return M.finishCollect(player, op)
	end)
end

function M.collectAll(player)
	local k = S.data(player)
	if not k then return false end
	local got = { items = 0, gold = 0 }
	local ids = {}
	for id in pairs(k.orders) do table.insert(ids, id) end
	for _, id in ipairs(ids) do
		local ok, r = M.collect(player, id)
		if ok and type(r) == "table" then
			got.items += r.items or 0
			got.gold += r.gold or 0
		end
	end
	return true, got
end

-- the player's orders with live status
function M.mine(player)
	local k = S.data(player)
	if not k then return {} end
	local out = {}
	for id, o in pairs(k.orders) do
		local book = M.read(o.item, 4)
		local bo = book and book.orders[id]
		table.insert(out, {
			id = id, item = o.item, side = o.side, qty = o.qty, price = o.price, t = o.t,
			filled = bo and bo.filled or o.qty, cancelled = bo and bo.cancelled or false,
			collItems = bo and bo.coll.items or 0, collGold = bo and bo.coll.gold or 0, gone = bo == nil,
		})
	end
	for _, op in pairs(k.pending) do
		if op.kind == "place" then
			table.insert(out, { id = op.id, item = op.item, side = op.side, qty = op.qty, price = op.price, t = op.t, pending = true, filled = 0, collItems = 0, collGold = 0 })
		end
	end
	table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
	return out
end

-- detail for one item: guide, best prices, depth, history, bounds, limit
function M.detail(player, id)
	if not M.tradeable(id) then return nil end
	local book = M.read(id, 4)
	local bb, bs, db, ds = best(book)
	local hist = {}
	local today = day()
	for d = today - MC.HistoryDays + 1, today do
		local h = book.hist[tostring(d)]
		table.insert(hist, { d = d, p = h and h.v > 0 and math.floor(h.g / h.v + 0.5) or 0, v = h and h.v or 0 })
	end
	local lo, hi, g = M.priceBounds(id)
	local left, limit = buyLimitLeft(player, id)
	local def = D.get(id)
	local log = {}
	for i = math.max(1, #(book.log or {}) - 7), #(book.log or {}) do
		local tr = book.log[i]
		table.insert(log, 1, { t = tr.t, q = tr.q, p = tr.p }) -- newest first, no owners
	end
	return {
		id = id, name = def.name, guide = book.guide or g, bestBuy = bb, bestSell = bs, depthBuy = db, depthSell = ds,
		history = hist, min = lo, max = hi, limitLeft = left, limit = limit, have = tradeCount(player, id),
		npc = math.floor(M.guide(id) * MC.NpcBuyRatio), log = log,
	}
end

function M.search(query)
	query = type(query) == "string" and query:lower():sub(1, 40) or ""
	local out = {}
	for _, id in ipairs(M.allIds()) do
		local def = D.get(id)
		if query == "" or def.name:lower():find(query, 1, true) or id:lower():find(query, 1, true) then
			local i = M.indexOf(id)
			table.insert(out, { id = id, name = def.name, guide = (i and i.g and i.g > 0) and i.g or D.guideValue(id), bb = i and i.bb or 0, bs = i and i.bs or 0, rarity = def.rarity })
			if #out >= 40 then break end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- NPC merchant: buys at a low share of guide (price floor), never sells
---------------------------------------------------------------------------
function M.merchantSell(player, id, qty)
	return guarded(player, function()
		if not M.tradeable(id) then return false, "The merchant isn't interested." end
		qty = math.floor(tonumber(qty) or 0)
		if qty < 1 then return false, "How many?" end
		if tradeCount(player, id) < qty then return false, "You don't have that many." end
		local each = math.floor(M.guide(id) * MC.NpcBuyRatio)
		if each < 1 then return false, "The merchant isn't interested." end
		removeTradeable(player, id, qty)
		S.addGold(player, each * qty)
		S.sync(player)
		return true, each * qty
	end)
end

-- tests only (CraftTests): wipe one book from the stand-in stores
function M._resetBook(item)
	if not S.isMock(books) then return false end
	books:RemoveAsync(bookKey(item))
	cache[item] = nil
	return true
end
M._guarded = guarded

Players.PlayerRemoving:Connect(function(p) busy[p] = nil end)

-- retry unfinished steps every so often (market was down, pack was full)
task.spawn(function()
	while true do
		task.wait(45)
		for _, p in ipairs(Players:GetPlayers()) do
			local k = S.data(p)
			if k and next(k.pending) then task.spawn(S.replay, p) end
		end
	end
end)

return M
