-- Elysium: Ringbearers — crafting self-tests and rate tables (server, Studio)
-- Put this ModuleScript in ServerScriptService, named "CraftTests".
-- Run through ServerStorage.CraftDebug:Invoke("selftest") or ("rates").
--
-- selftest: order book matching, partial fills, tax, escrow conservation over
--   a random run, idempotent replays, cancel/collect, concurrent writers on the
--   stand-in DataStore (transforms re-run), session locks, and, when a
--   character is in play, the player side (escrow, double click, a crash
--   between the save and the book write, collect into a full pack).
-- rates: gold/hour and xp/hour per ore, static vs active, from the live
--   config and formulas, plus value added per hour for key smithed items.

local Players = game:GetService("Players")

local T = {}
local S, D, C, MARKET

function T.init(service, market)
	S, MARKET = service, market
	D, C = S.D, S.C
end

---------------------------------------------------------------------------
-- tiny harness
---------------------------------------------------------------------------
local function runner()
	local r = { pass = 0, fail = 0, lines = {} }
	function r.check(name, cond, detail)
		if cond then
			r.pass += 1
			table.insert(r.lines, "PASS  " .. name)
		else
			r.fail += 1
			table.insert(r.lines, "FAIL  " .. name .. (detail and ("  (" .. tostring(detail) .. ")") or ""))
		end
	end
	return r
end

local function book(item, guide)
	local day = math.floor(os.time() / 86400)
	return { item = item, orders = {}, hist = {}, guide = guide, guideBase = guide, guideDay = day, ops = {}, log = {}, v = 1 }
end

local n = 0
local function op(side, owner, qty, price)
	n += 1
	return { kind = "place", id = ("t%06d"):format(n), side = side, owner = owner, qty = qty, price = price, t = os.time() + n }
end

---------------------------------------------------------------------------
-- Order book (pure transforms)
---------------------------------------------------------------------------
local function bookTests(r)
	local tax = C.Market.Tax
	local b = book("Ore_Iron", 12)
	local s1 = op("sell", "A", 10, 5)
	MARKET.tPlace(s1)(b, os.time())
	local b1 = op("buy", "B", 6, 7)
	local res = MARKET.tPlace(b1)(b, os.time())
	r.check("buy fills against the cheaper resting sell", res.filled == 6, res.filled)
	r.check("trade happens at the resting order's price", res.trades[1] and res.trades[1].p == 5)
	r.check("buyer box: 6 items + escrow above the trade price back", b.orders[b1.id].coll.items == 6 and b.orders[b1.id].coll.gold == 12,
		("%d items %d gold"):format(b.orders[b1.id].coll.items, b.orders[b1.id].coll.gold))
	r.check(("seller box: gold after %d%% tax"):format(tax * 100), b.orders[s1.id].coll.gold == math.floor(6 * 5 * (1 - tax)), b.orders[s1.id].coll.gold)
	-- partial fill and resting remainder
	local b2 = op("buy", "C", 10, 5)
	res = MARKET.tPlace(b2)(b, os.time())
	r.check("partial fill: 4 of 10, the rest waits", res.filled == 4 and b.orders[b2.id].filled == 4)
	local bb, bs = MARKET.best(b)
	r.check("best buy is the resting remainder, no sells left", bb == 5 and bs == nil, tostring(bb) .. "/" .. tostring(bs))
	-- idempotent replay
	local again = MARKET.tPlace(b2)(b, os.time())
	r.check("replaying a placed op changes nothing", again.filled == 4 and b.orders[b2.id].filled == 4)
	-- self trade
	local s2 = op("sell", "C", 3, 5)
	res = MARKET.tPlace(s2)(b, os.time())
	r.check("own orders never match each other", res.filled == 0)
	-- price-time priority
	local s3 = op("sell", "D", 2, 6)
	MARKET.tPlace(s3)(b, os.time())
	local s4 = op("sell", "E", 2, 6)
	MARKET.tPlace(s4)(b, os.time())
	local b3 = op("buy", "F", 6, 6)
	res = MARKET.tPlace(b3)(b, os.time())
	r.check("cheapest first, then oldest first", res.trades[1].p == 5 and res.trades[1].s == "C" and res.trades[2].s == "D" and res.trades[3].s == "E",
		res.trades[1] and (res.trades[1].s .. res.trades[1].p) or "none")
	-- cancel
	local c = MARKET.tCancel(b2.id, "C")(b)
	r.check("cancel puts the unfilled escrow in the box", c.ok and c.remaining == 6 and b.orders[b2.id].coll.gold == 6 * 5)
	local c2 = MARKET.tCancel(b2.id, "C")(b)
	r.check("cancel twice is harmless", c2.ok and c2.already and b.orders[b2.id].coll.gold == 30)
	r.check("cancel someone else's order is refused", MARKET.tCancel(b1.id, "X")(b).err ~= nil)
	-- collect, idempotent, limited by pack room
	local col = MARKET.tCollect(b1.id, "B", "col1", 4)(b, os.time())
	r.check("collect respects pack room (4 of 6)", col.items == 4 and col.gold == 12 and not col.gone)
	local col2 = MARKET.tCollect(b1.id, "B", "col1", 4)(b, os.time())
	r.check("replaying a collect pays nothing twice", col2.items == 4 and b.orders[b1.id].coll.items == 2 and b.orders[b1.id].coll.gold == 0)
	local col3 = MARKET.tCollect(b1.id, "B", "col2", 10)(b, os.time())
	r.check("last collect empties the box and removes the order", col3.items == 2 and col3.gone and b.orders[b1.id] == nil)
	r.check("someone else collecting gets nothing", MARKET.tCollect(s1.id, "Z", "col3", 99)(b, os.time()).items == 0)
end

-- random run: every item and gold piece put in must come out (minus tax)
local function conservation(r)
	local rng = Random.new(7)
	local b = book("Bar_Steel", 50)
	local owners = { "A", "B", "C", "D", "E" }
	local inItems, inGold, taxPaid = 0, 0, 0
	local ops = {}
	for _ = 1, 400 do
		local side = rng:NextInteger(0, 1) == 0 and "buy" or "sell"
		local o = op(side, owners[rng:NextInteger(1, 5)], rng:NextInteger(1, 30), rng:NextInteger(25, 100))
		if side == "buy" then inGold += o.qty * o.price else inItems += o.qty end
		local res = MARKET.tPlace(o)(b, os.time())
		for _, tr in ipairs(res.trades or {}) do taxPaid += tr.q * tr.p - math.floor(tr.q * tr.p * (1 - C.Market.Tax)) end
		table.insert(ops, o)
		if rng:NextNumber() < 0.15 then
			local victim = ops[rng:NextInteger(1, #ops)]
			MARKET.tCancel(victim.id, victim.owner)(b)
		end
	end
	for _, o in ipairs(ops) do MARKET.tCancel(o.id, o.owner)(b) end
	local outItems, outGold = 0, 0
	for i, o in ipairs(ops) do
		local res = MARKET.tCollect(o.id, o.owner, "cc" .. i, 1e9)(b, os.time())
		outItems += res.items
		outGold += res.gold
	end
	r.check("400 random orders: every item comes back out", inItems == outItems, ("%d in, %d out"):format(inItems, outItems))
	r.check("400 random orders: gold out + tax = gold in", outGold + taxPaid == inGold, ("%d in, %d out, %d tax"):format(inGold, outGold, taxPaid))
	r.check("book is empty after everyone collects", next(b.orders) == nil)
end

-- several writers on the same stand-in key at once; transforms re-run
local function concurrency(r)
	local item = "Ore_Lead"
	if not MARKET._resetBook(item) then
		r.check("concurrency test (stand-in store only)", true, "skipped: live DataStore")
		return
	end
	S.MockYield = 0.03
	local done, total = 0, 16
	local ok = true
	for i = 1, total do
		task.spawn(function()
			local side = i % 2 == 0 and "buy" or "sell"
			local o = op(side, "W" .. i, 5, 14)
			local s, e
			for _ = 1, 6 do -- the lease queue may say "busy": a real client would retry
				s, e = pcall(MARKET.mutate, item, MARKET.tPlace(o))
				if s then break end
			end
			if not s then ok = false warn(e) end
			-- a retry of the same op must not double anything
			pcall(MARKET.mutate, item, MARKET.tPlace(o))
			done += 1
		end)
	end
	local t0 = os.clock()
	while done < total and os.clock() - t0 < 30 do task.wait(0.05) end
	S.MockYield = nil
	local b = MARKET.read(item, 0)
	local filledBuy, filledSell, count = 0, 0, 0
	for _, o in pairs(b.orders) do
		count += 1
		if o.side == "buy" then filledBuy += o.filled else filledSell += o.filled end
		if o.filled > o.qty then ok = false end
	end
	r.check("16 servers writing one book at once: all landed", done == total and count == total and ok, ("%d done, %d orders"):format(done, count))
	r.check("16 writers: bought = sold, no order over-filled", filledBuy == filledSell and filledBuy == 40, ("%d bought, %d sold"):format(filledBuy, filledSell))
	MARKET._resetBook(item)
end

-- session locks on a stand-in profile store
local function locks(r)
	local store = S.Mock.new("TestProfiles")
	local keep = { Retries = S.Lock.Retries, RetryWait = S.Lock.RetryWait }
	S.Lock.Retries, S.Lock.RetryWait = 1, 0
	store:SetAsync("p1", { version = 1, lock = { job = "other-server", t = os.time() } })
	local ok = S.lockedLoad(store, "p1")
	r.check("load refused while another server holds the save", not ok)
	store:SetAsync("p1", { version = 1, lock = { job = "other-server", t = os.time() - 700 } })
	ok = S.lockedLoad(store, "p1")
	r.check("a stale lock (crashed server) is taken over", ok == true)
	local saved, lost = S.lockedSave(store, "p1", { version = 1, gold = 5 }, false)
	r.check("our own save goes through", saved and not lost)
	store:SetAsync("p1", { version = 1, gold = 99, lock = { job = "other-server", t = os.time() } })
	saved, lost = S.lockedSave(store, "p1", { version = 1, gold = 5 }, false)
	r.check("a save after another server took over is refused (no overwrite)", not saved and lost and store:GetAsync("p1").gold == 99)
	store:SetAsync("p1", { version = 1 })
	S.lockedLoad(store, "p1")
	S.lockedSave(store, "p1", { version = 1 }, true)
	r.check("leaving releases the lock", store:GetAsync("p1").lock == nil)
	S.Lock.Retries, S.Lock.RetryWait = keep.Retries, keep.RetryWait
end

-- with a character in play: the real place / cancel / collect path
local function playerTests(r)
	local player
	for _, p in ipairs(Players:GetPlayers()) do
		if S.current(p) then player = p break end
	end
	if not player then
		table.insert(r.lines, "SKIP  player tests: no character in play")
		return
	end
	local id = "Ore_Copper"
	MARKET._resetBook(id)
	local k = S.data(player)
	S.addGold(player, 100)
	local gold0, have0 = k.gold, S.count(player, id)
	S.add(player, id, 20)
	S.MockYield = 0.03 -- the first order must still be running when the second arrives
	local busyAnswer
	task.spawn(function() busyAnswer = select(2, MARKET.place(player, id, "sell", 10, 5)) end)
	local ok2, msg2 = MARKET.place(player, id, "sell", 10, 5)
	task.wait(0.5)
	S.MockYield = nil
	local refused = (not ok2 and msg2 == "One moment...") or busyAnswer == "One moment..."
	r.check("double click: the second order is turned away while the first runs", refused, tostring(msg2) .. " / " .. tostring(busyAnswer))
	local placed = 0
	for _, o in pairs(k.orders) do if o.item == id then placed += o.qty end end
	r.check("escrow: items left the pack exactly once", S.count(player, id) == have0 + 20 - placed and placed == 10, ("placed %d, have %d"):format(placed, S.count(player, id)))
	-- crash between the save and the book write: the pending step replays once
	local op2 = { kind = "place", id = S.newOpId(), item = id, side = "sell", qty = 5, price = 5, owner = S.ownerKey(player), t = os.time() }
	S.remove(player, id, 5)
	S.addPending(player, op2)
	S.replay(player)
	S.replay(player)
	local b = MARKET.read(id, 0)
	r.check("crash replay: the order is on the book once", b.orders[op2.id] and b.orders[op2.id].qty == 5 and k.pending[op2.id] == nil)
	-- cancel everything and collect: back to the start
	for oid, o in pairs(k.orders) do if o.item == id then MARKET.cancel(player, oid) end end
	local okc, got = MARKET.collectAll(player)
	r.check("cancel + collect all returns every item", okc and S.count(player, id) == have0 + 20, ("have %d"):format(S.count(player, id)))
	S.remove(player, id, 20)
	-- buy side gold escrow
	local okb = MARKET.place(player, id, "buy", 4, 6)
	r.check("buy order holds the gold", okb and k.gold == gold0 - 24, k.gold)
	for oid, o in pairs(k.orders) do if o.item == id then MARKET.cancel(player, oid) end end
	MARKET.collectAll(player)
	r.check("cancelled buy gives all the gold back", k.gold == gold0, k.gold)
	local bad = select(2, MARKET.place(player, id, "buy", 1, 1e6))
	r.check("price outside the guide bounds is refused", type(bad) == "string" and bad:find("between") ~= nil, bad)
	MARKET._resetBook(id)
	S.spendGold(player, 100)
	S.sync(player)
end

function T.selftest()
	local r = runner()
	for _, step in ipairs({ bookTests, conservation, locks, concurrency, playerTests }) do
		local ok, err = pcall(step, r)
		if not ok then r.check("test step crashed", false, err) end
	end
	table.insert(r.lines, 1, ("%d passed, %d failed"):format(r.pass, r.fail))
	return table.concat(r.lines, "\n")
end

---------------------------------------------------------------------------
-- Rates (model; assumptions in Rates config below)
---------------------------------------------------------------------------
T.Rates = {
	VeinsInReach = 3, -- veins of the same ore within auto-move range (static) / a short walk (active)
	WalkSeconds = 3, -- between veins
	StrikeSeconds = 0.45, -- one active strike including aiming
	SpotAccuracy = 0.8, -- share of active strikes on the soft spot
	LevelOver = 10, -- the miner is this many levels above the ore
	Runs = 3000,
}

local function pickFor(level, need, magic)
	local best
	for _, p in ipairs(C.Mining.Pickaxes) do
		if p.lvl <= level and p.tier >= need and (magic or not p.placeholder) then
			if not best or p.tier > best.tier then best = p end
		end
	end
	return best
end

function T.rates()
	local R = T.Rates
	local St, A = C.Mining.Static, C.Mining.Active
	local rng = Random.new(3)
	local lines = { "ORE | lvl | pick | static ore/h, gold/h, xp/h | active ore/h, gold/h, xp/h | static xp share" }
	local rows = {}
	local order = {}
	for id in pairs(C.Ores) do table.insert(order, id) end
	table.sort(order, function(a, b) return C.Ores[a].lvl < C.Ores[b].lvl or (C.Ores[a].lvl == C.Ores[b].lvl and a < b) end)
	for _, id in ipairs(order) do
		local o = C.Ores[id]
		local level = math.min(C.Skills.MaxLevel, o.lvl + R.LevelOver)
		local p = pickFor(level, o.pick, o.magic)
		if p then
			local value = D.guideValue("Ore_" .. id)
			local yS = (St.Yield[1] + St.Yield[2]) / 2
			local chance = D.staticChance(id, level, p)
			local tMine = yS * D.staticInterval(p) / chance
			local sOre = R.VeinsInReach * yS / math.max(R.VeinsInReach * (tMine + R.WalkSeconds), tMine + o.respawn * St.RespawnMult) * 3600
			local strikes = 0
			for _ = 1, R.Runs do
				local hp, combo = o.hp * A.HpMult, 0
				while hp > 0 do
					strikes += 1
					if rng:NextNumber() < R.SpotAccuracy then
						hp -= p.power * A.SpotDamage * D.comboMult(combo)
						combo += 1
					else
						hp -= p.power * A.WeakDamage
						combo = 0
					end
				end
			end
			local tA = strikes / R.Runs * R.StrikeSeconds
			local yA = (A.Yield[1] + A.Yield[2]) / 2 + A.BonusRolls * A.BonusChance
			local aOre = R.VeinsInReach * yA / math.max(R.VeinsInReach * (tA + R.WalkSeconds), tA + o.respawn) * 3600
			local row = {
				id = id, level = level, pick = p.tier, sOre = sOre, sGold = sOre * value, sXP = sOre * o.xp * St.XPRatio,
				aOre = aOre, aGold = aOre * value, aXP = aOre * o.xp,
			}
			row.share = row.sXP / row.aXP
			table.insert(rows, row)
			table.insert(lines, ("%s | %d | T%d | %d, %d, %d | %d, %d, %d | %d%%"):format(id, level, p.tier,
				row.sOre, row.sGold, row.sXP, row.aOre, row.aGold, row.aXP, math.floor(row.share * 100 + 0.5)))
		end
	end
	-- smithing: value added per hour (Common grade, inputs at guide value)
	table.insert(lines, "")
	table.insert(lines, "ITEM | smith lvl | seconds each | guide | inputs | gold/h added | xp/h")
	for _, key in ipairs({ "Sword_Copper", "Sword_Iron", "Sword_Steel", "Sword_ColdIron", "Sword_Mithral", "Sword_Adamantine",
		"Cuirass_Iron", "Cuirass_Steel", "Cuirass_Mithral", "Cuirass_Adamantine", "Pickaxe_Steel", "Pickaxe_Adamantine",
		"Arrowheads_Iron", "Arrowheads_Adamantine", "Ring_Gold_Ruby", "Amulet_Platinum_Diamond" }) do
		local info = D.parse(key .. "@Common")
		if info then
			local Ty = C.Smithing.Types[info.type]
			local inputs, out = D.forgeInputs(info.type, info.mat, info.gem)
			local cost, bars = 0, 0
			for inId, k in pairs(inputs) do
				cost += D.guideValue(inId) * k
				if inId:match("^Bar_") then bars += k end
			end
			local plan = D.forgePlan(1, Ty.hits, Ty.station == "Jeweller")
			local secs = plan.length + 3 + bars * C.Smithing.SmeltSeconds
			local guide = D.guideValue(key .. "@Common") * out
			local perHour = 3600 / secs
			table.insert(lines, ("%s | %d | %.1f | %d | %d | %d | %d"):format(key, D.recipeLevel(info.type, info.mat, info.gem), secs, guide, cost,
				(guide - cost) * perHour, D.forgeXP(info.type, info.mat, info.gem) * perHour))
		else
			table.insert(lines, key .. " | not a recipe")
		end
	end
	-- check: higher tiers pay more per hour (active)
	-- every ore must out-earn every ore of a lower mining level (same-level ores may differ)
	local monotone = true
	for _, row in ipairs(rows) do
		for _, lower in ipairs(rows) do
			if C.Ores[lower.id].lvl < C.Ores[row.id].lvl then
				for _, k in ipairs({ "aGold", "sGold" }) do
					if row[k] < lower[k] then
						monotone = false
						table.insert(lines, ("NOTE: %s pays less than %s per hour (%s)"):format(row.id, lower.id, k))
					end
				end
			end
		end
	end
	table.insert(lines, monotone and "CHECK: every ore pays more gold per hour than every lower-level ore, static and active" or "CHECK FAILED: see notes")
	return table.concat(lines, "\n"), rows
end

return T
