-- Elysium: Ringbearers — mining, smithing and market wiring (server)
-- Put this Script in ServerScriptService, named "CraftServer".
--
-- Builds the crafting world, then answers the clients:
--   ReplicatedStorage.CraftRemote (RemoteFunction)  requests with an answer
--   ReplicatedStorage.CraftEvent  (RemoteEvent)     mining input, server pushes
-- Every request is rate limited and checked on the server (range, station,
-- level, materials, gold). The client never decides a roll or a result.
--
-- Studio/test hook: ServerStorage.CraftDebug:Invoke(cmd, ...)  (see bottom)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local PPS = game:GetService("ProximityPromptService")

local S = require(SSS:WaitForChild("CraftService"))
local W = require(SSS:WaitForChild("CraftWorld"))
local MINE = require(SSS:WaitForChild("MiningService"))
local SMITH = require(SSS:WaitForChild("SmithingService"))
local MARKET = require(SSS:WaitForChild("MarketService"))
-- the shared crafting framework (recipe book, discovery, single and bulk craft)
local RECIPES = require(SSS:WaitForChild("RecipeService"))
local FRAME = require(SSS:WaitForChild("CraftFramework"))
local BULK = require(SSS:WaitForChild("BulkService"))
local D, C = S.D, S.C

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if r and r.ClassName ~= class then r:Destroy() r = nil end
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local craftRemote = remote("RemoteFunction", "CraftRemote")
local craftEvent = remote("RemoteEvent", "CraftEvent")
S.setEvent(craftEvent)

MINE.init(S, W)
SMITH.init(S)
MARKET.init(S)
RECIPES.init(S)
FRAME.init(S, RECIPES, SMITH)
BULK.init(S, RECIPES, FRAME)

local report = W.build()
for _, line in ipairs(report) do print("[CraftWorld] " .. line) end
ReplicatedStorage:SetAttribute("CraftReady", true)

---------------------------------------------------------------------------
-- Rate limiting (token bucket per player)
---------------------------------------------------------------------------
local buckets = {}
local function allow(player, cost)
	local b = buckets[player]
	local t = os.clock()
	if not b then
		b = { tokens = 20, t = t }
		buckets[player] = b
	end
	b.tokens = math.min(20, b.tokens + (t - b.t) * 12)
	b.t = t
	if b.tokens < (cost or 1) then return false end
	b.tokens -= (cost or 1)
	return true
end

local function nearMarket(player, kind)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	local markets = workspace:FindFirstChild("CraftWorld") and workspace.CraftWorld:FindFirstChild("Markets")
	if not markets then return false end
	for _, m in ipairs(markets:GetChildren()) do
		for _, p in ipairs(m:GetChildren()) do
			local pr = p:IsA("BasePart") and p:FindFirstChildOfClass("ProximityPrompt")
			if pr and pr:GetAttribute(kind or "Market") and (p.Position - root.Position).Magnitude < 16 then return true end
		end
	end
	return false
end

---------------------------------------------------------------------------
-- Prompts and clicks
---------------------------------------------------------------------------
local function veinOf(inst)
	if typeof(inst) ~= "Instance" then return nil end
	if inst:IsA("Model") and inst:GetAttribute("VeinId") then return inst end
	local m = inst:FindFirstAncestorOfClass("Model")
	if m and m:GetAttribute("VeinId") then return m end
	return nil
end

PPS.PromptTriggered:Connect(function(prompt, player)
	local part = prompt.Parent
	if prompt:GetAttribute("Station") then
		craftEvent:FireClient(player, "OpenStation", part, prompt:GetAttribute("Station"))
	elseif prompt:GetAttribute("Supplier") then
		craftEvent:FireClient(player, "OpenSupplier", part)
	elseif prompt:GetAttribute("Market") then
		craftEvent:FireClient(player, "OpenMarket", part)
	elseif prompt:GetAttribute("Merchant") then
		craftEvent:FireClient(player, "OpenMerchant", part)
	elseif prompt:GetAttribute("Teacher") then
		local res = RECIPES.talk(player, prompt:GetAttribute("Teacher"))
		if res then craftEvent:FireClient(player, "Dialogue", res) end
	elseif part and part:GetAttribute("CaveEntrance") then
		MINE.enterCave(player, part:GetAttribute("CaveEntrance"))
	elseif part and part:GetAttribute("CaveExit") then
		MINE.leaveCave(player, part:GetAttribute("CaveExit"))
	else
		local vein = veinOf(part)
		if vein then MINE.start(player, vein) end
	end
end)

for _, vein in pairs(W.veins) do
	local cd = vein.PrimaryPart and vein.PrimaryPart:FindFirstChildOfClass("ClickDetector")
	if cd then
		cd.MouseClick:Connect(function(player)
			-- active veins are struck through CraftEvent (with the point); a
			-- click only starts the minigame when none is running
			local s = MINE.session(player)
			if not (s and s.vein == vein) then MINE.start(player, vein) end
		end)
	end
end

---------------------------------------------------------------------------
-- Events from clients (mining input)
---------------------------------------------------------------------------
craftEvent.OnServerEvent:Connect(function(player, action, a, b, c)
	if action == "MineHit" then
		MINE.hit(player, a, b, c) -- own rate limit inside; c = when the player struck [MiningJuice]
		return
	end
	if not allow(player) then return end
	if action == "Activity" then -- seconds since the client's last input (bulk craft AFK cutoff)
		BULK.activity(player, a)
		return
	end
	if action == "MineStart" then
		local vein = typeof(a) == "Instance" and veinOf(a) or nil
		if vein then MINE.start(player, vein) end
	elseif action == "MineStop" then
		MINE.stop(player, "")
	end
end)

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local handlers = {}

function handlers.State(player)
	local k = S.data(player)
	local veins = {}
	for _, e in ipairs(MINE.snapshot(player)) do table.insert(veins, e) end
	return {
		gold = k and k.gold or 0,
		xp = k and k.xp or {},
		depleted = veins,
		repair = (SMITH.repairQuote(player)),
	}
end

-- Smelting and forging now go through the recipe book (known recipes, single or
-- bulk craft); the old direct requests are closed so nothing skips the book.
local function useBook() return false, "Use the recipe book at the station." end
handlers.Smelt = useBook
handlers.ForgeBegin = useBook
handlers.ForgeFinish = useBook
handlers.StopSmelt = function(p) SMITH.stopSmelt(p) return true end
handlers.ForgeCancel = function(p) SMITH.cancel(p) FRAME.cancel(p) return true end

-- the crafting framework
handlers.BookState = function(p)
	return true, {
		book = RECIPES.state(p), boxes = RECIPES.boxCounts(p), queue = BULK.state(p),
		levels = { Crafting = S.level(p, "Crafting"), Smithing = S.level(p, "Smithing") },
	}
end
handlers.BookSeen = function(p, rid)
	if rid ~= "*" and typeof(rid) ~= "string" then return false end
	RECIPES.markSeen(p, rid)
	return true
end
handlers.CraftBegin = function(p, part, rid, gem) return FRAME.begin(p, part, rid, gem) end
handlers.CraftFinish = function(p, inputs) return FRAME.finish(p, inputs) end
handlers.CraftCancel = function(p) return FRAME.cancel(p, "Craft cancelled: materials returned.") end
handlers.BulkStart = function(p, part, rid, gem, qty) return BULK.start(p, part, rid, gem, qty) end
handlers.BulkCancel = function(p) return BULK.cancel(p) end
handlers.BulkResume = function(p) return BULK.resume(p) end
handlers.BulkClear = function(p) return BULK.clear(p) end
handlers.BoxCollect = function(p, part)
	local kind = FRAME.station(p, part)
	if not kind then return false, "Stand at the station." end
	return RECIPES.collect(p, kind)
end
handlers.RepairQuote = function(p) return true, (SMITH.repairQuote(p)) end
handlers.Repair = function(p, part) return SMITH.repair(p, part) end
handlers.BuyComp = function(p, part, id, n) return SMITH.buyComponent(p, part, id, n) end

local function market(fn, kind)
	return function(p, ...)
		if not nearMarket(p, kind) then return false, "Go to a market hall to use " .. C.Market.Name .. "." end
		return fn(p, ...)
	end
end
handlers.MarketSearch = market(function(p, q) return true, MARKET.search(q) end)
handlers.MarketDetail = market(function(p, id) local d = MARKET.detail(p, id) return d ~= nil, d end)
handlers.MarketPlace = market(function(p, id, side, qty, price) return MARKET.place(p, id, side, qty, price) end)
handlers.MarketCancel = market(function(p, id) return MARKET.cancel(p, id) end)
handlers.MarketCollect = market(function(p, id)
	if id == nil then return MARKET.collectAll(p) end
	return MARKET.collect(p, id)
end)
handlers.MarketMine = market(function(p) return true, MARKET.mine(p) end)
handlers.MerchantQuote = market(function(p, id)
	if not MARKET.tradeable(id) then return false, "The merchant isn't interested." end
	return true, { each = math.floor(MARKET.guide(id) * C.Market.NpcBuyRatio), have = MARKET.tradeCount(p, id) }
end, "Merchant")
handlers.MerchantSell = market(function(p, id, qty) return MARKET.merchantSell(p, id, qty) end, "Merchant")

craftRemote.OnServerInvoke = function(player, action, ...)
	if type(action) ~= "string" or not handlers[action] then return false, "Unknown request." end
	if not allow(player, action:find("^Market") and 2 or 1) then return false, "Slow down." end
	if not S.current(player) then return false, "Play a character first." end
	BULK.touch(player) -- a request means someone pressed something
	local res = table.pack(pcall(handlers[action], player, ...))
	if not res[1] then
		warn("CraftServer: " .. action .. " failed: " .. tostring(res[2]))
		return false, "Something went wrong."
	end
	return table.unpack(res, 2, res.n)
end

Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)

-- quests and other systems grant recipes through this hook:
--   ServerStorage.RecipeGrant:Invoke("quest", player, questId)  sets the flag, learns its recipes
--   ("learn", player, recipeId | { ids }, sourceText)            ("knows", player, recipeId)
local grantHook = ServerStorage:FindFirstChild("RecipeGrant") or Instance.new("BindableFunction")
grantHook.Name = "RecipeGrant"
grantHook.Parent = ServerStorage
grantHook.OnInvoke = function(cmd, player, a, b)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then return false end
	if cmd == "quest" then return RECIPES.grantQuest(player, a)
	elseif cmd == "learn" then return RECIPES.learn(player, type(a) == "table" and a or { a }, b or "Learned")
	elseif cmd == "forget" then RECIPES.forget(player, type(a) == "table" and a or { a }) return true
	elseif cmd == "knows" then return RECIPES.knows(player, a)
	end
	return false
end

-- the best pickaxe each character carries, so every client can draw it on their back
task.spawn(function()
	while true do
		task.wait(1)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			if char then
				local id = S.carriedPick(p)
				if char:GetAttribute("CarriedPick") ~= id then char:SetAttribute("CarriedPick", id) end
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Debug / test hook (server scripts and Studio MCP only)
--   ServerStorage.CraftDebug:Invoke("give", player, id, n)
--   ("gold", player, n) ("xp", player, skill, xp) ("level", player, skill, level)
--   ("report") world build report     ("rates") gold/xp per hour table
--   ("selftest") runs the market and lock tests on stand-in stores
---------------------------------------------------------------------------
local debugHook = ServerStorage:FindFirstChild("CraftDebug") or Instance.new("BindableFunction")
debugHook.Name = "CraftDebug"
debugHook.Parent = ServerStorage
debugHook.OnInvoke = function(cmd, ...)
	local args = { ... }
	if cmd == "give" then return S.add(args[1], args[2], args[3] or 1)
	elseif cmd == "gold" then return S.addGold(args[1], args[2])
	elseif cmd == "xp" then S.addXP(args[1], args[2], args[3]) return S.level(args[1], args[2])
	elseif cmd == "level" then
		local k = S.data(args[1])
		k.xp[args[2]] = D.xpForLevel(args[3])
		S.publish(args[1])
		return S.level(args[1], args[2])
	elseif cmd == "report" then return table.concat(report or {}, "\n")
	elseif cmd == "selftest" or cmd == "rates" then
		local tests = SSS:FindFirstChild("CraftTests")
		if not tests then return "CraftTests is not installed." end
		local T = require(tests)
		T.init(S, MARKET)
		if cmd == "selftest" then return T.selftest() end
		return (T.rates())
	elseif cmd == "inv" then
		local _, c = S.data(args[1])
		if not c then return "no character" end
		local out = {}
		for _, name in ipairs({ "bar", "bag" }) do
			for i, s in ipairs(c.inv[name]) do
				if s then table.insert(out, ("%s%d %s x%d%s"):format(name, i, s.id, s.count, s.dur and (" dur " .. s.dur) or "")) end
			end
		end
		return table.concat(out, ", ") .. (" | gold %d"):format(S.gold(args[1]))
	elseif cmd == "player" then
		-- first player with a character in play (for MCP tests)
		for _, p in ipairs(Players:GetPlayers()) do
			if S.current(p) then return p end
		end
		return nil
	elseif cmd == "enter" then MINE.enterCave(args[1], args[2]) return args[1].Character and args[1].Character:GetPivot().Position
	elseif cmd == "leave" then MINE.leaveCave(args[1], args[2]) return args[1].Character and args[1].Character:GetPivot().Position
	elseif cmd == "juice" then -- [MiningJuice] strike the nearest active vein on its spot: once as the ring closes, once halfway between
		local p = args[1]
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local s = MINE._session(p)
		if not (root and s and s.spot) then return "start a session first (spots 1)" end
		local J = C.Mining.Active.Juice
		local out = {}
		for _, want in ipairs({ "close", "half" }) do
			local spot = s.spot
			local P = J.RingPeriod
			local now = workspace:GetServerTimeNow()
			local k = math.max(1, math.ceil((now - spot.t0) / P + 0.6))
			local at = spot.t0 + k * P + (want == "half" and P / 2 or 0)
			task.wait(math.max(0, at - workspace:GetServerTimeNow()) + 0.05)
			s.lastHit = 0
			local before = s.perfects
			local point = s.vein.PrimaryPart.CFrame * D.spotAt(spot, at)
			MINE.hit(p, s.vein, point, at)
			table.insert(out, ("%s: perfect=%s combo=%d"):format(want, tostring(s.perfects > before), s.combo))
			if not MINE._session(p) then table.insert(out, "vein broke") break end
		end
		table.insert(out, ("heatOf 0,3,6,10 = %d %d %d %d; ringOff early = %s"):format(D.heatOf(0), D.heatOf(3), D.heatOf(6), D.heatOf(10), tostring(D.ringOff({ t0 = 0 }, 0.1))))
		return table.concat(out, " | ")
	elseif cmd == "spots" then
		-- start an active session on the nearest active vein, roll n spots, report how many face the player
		local p, n = args[1], args[2] or 40
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not root then return "no character" end
		local best, bd
		for _, v in pairs(W.veins) do
			if v:GetAttribute("Mode") == "active" and v.PrimaryPart then
				local d = (v.PrimaryPart.Position - root.Position).Magnitude
				if not bd or d < bd then best, bd = v, d end
			end
		end
		if not best then return "no active vein" end
		root.CFrame = CFrame.new(best.PrimaryPart.Position + Vector3.new(0, 0, 6), best.PrimaryPart.Position)
		task.wait(0.3)
		MINE.start(p, best)
		task.wait(0.2)
		if not MINE._session(p) then return "session did not start (pickaxe/level?) at " .. best:GetFullName() end
		local rock = best.PrimaryPart
		local toward = rock.CFrame:VectorToObjectSpace(root.Position - rock.Position).Unit
		local facing, low, minDot = 0, 0, 1
		for _ = 1, n do
			local s = MINE._newSpot(p)
			local d = s.a.Unit:Dot(toward)
			minDot = math.min(minDot, d)
			if d >= C.Mining.Active.SpotFacing - 0.01 then facing += 1 end
			if s.a.Y < -rock.Size.Y / 2 * C.Mining.Active.SpotMinHeight - 0.01 then low += 1 end
		end
		return ("%s: %d/%d spots face the player (min dot %.2f), %d too low"):format(best:GetAttribute("Ore"), facing, n, minDot, low)
	elseif cmd == "cave" then
		local cave = W.caves[args[1]]
		if not cave then return "no cave" end
		local o = { "origin " .. tostring(cave.origin) }
		for _, cav in ipairs(cave.cavs) do
			local d = cav.dbg or {}
			table.insert(o, ("zone %d%s c=%s R=%.0f noHit=%d noFloor=%d steep=%d blocked=%d"):format(cav.zone, cav.grotto and " grotto" or "", tostring(cav.center), cav.R, d.noHit or 0, d.noFloor or 0, d.wallSteep or 0, d.blocked or 0))
		end
		return table.concat(o, "\n")
	elseif cmd == "modules" then return { S = S, W = W, MINE = MINE, SMITH = SMITH, MARKET = MARKET, RECIPES = RECIPES, FRAME = FRAME, BULK = BULK }
	elseif cmd == "learnall" then
		local all = {}
		for _, rec in ipairs(RECIPES.Recipes.all()) do table.insert(all, rec.id) end
		return #RECIPES.learn(args[1], all, "Admin")
	elseif cmd == "forgetall" then
		local all = {}
		for _, rec in ipairs(RECIPES.Recipes.all()) do table.insert(all, rec.id) end
		RECIPES.forget(args[1], all)
		return true
	elseif cmd == "quest" then return RECIPES.grantQuest(args[1], args[2])
	elseif cmd == "idle" then -- pretend the player has been idle this many seconds (AFK tests)
		BULK.activity(args[1], args[2])
		return BULK.idle(args[1])

	end
	return nil
end
