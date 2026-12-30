-- Elysium: Ringbearers — the shared crafting framework: bulk craft queue (server)
-- Put this ModuleScript in ServerScriptService, named "BulkService".
--
-- Passive crafting for every skill (Crafting and Smithing alike), online only:
--   * the player picks a quantity (up to what the materials allow) at a station
--     and walks off; the queue runs on the server while they mine, fight, ride
--   * materials are taken per item as it starts (journal c.craft.bulkCur);
--     time per item = the recipe's baseCraftTime
--   * each item rolls its own grade from a bell curve (Recipes.rollBulk);
--     Mythic never comes from bulk; xp = RecipeConfig.Bulk.XPShare of single craft
--     (bulk-only recipes, RecipeConfig.BulkOnly: full xp, no single craft at all)
--   * finished items go to the pack, or the station's collection box when it is full
--   * no offline crafting: leaving stops the queue; finished items stay,
--     the item in progress and every unstarted item are refunded / never taken
--   * AFK: the client reports the time of its last input; at AFK_WARN a warning,
--     at AFK_CUTOFF the queue pauses (item in progress refunded) and the profile
--     is saved before any idle kick can land. "Resume queue" restarts it.
--     Bulk crafting never counts as input: it can't keep anyone from the idle kick.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local Recipes = require(Craft:WaitForChild("Recipes"))
local B = Recipes.R.Bulk

local Q = {}
local S, D, C, RS, F

local queues = {} -- [player] = queue
local lastInput = {} -- [player] = os.clock() of the last input the client reported
local warned = {}

function Q.init(service, recipeService, framework)
	S, RS, F = service, recipeService, framework
	D, C = S.D, S.C
	S.onPlayHook(function(player, c)
		local q = queues[player]
		if q and q.c ~= c then Q.stop(player, "slot") queues[player] = nil end
	end)
end

---------------------------------------------------------------------------
-- Activity (AFK)
---------------------------------------------------------------------------
-- idleSeconds = seconds since the client's last UserInputService input
function Q.activity(player, idleSeconds)
	idleSeconds = tonumber(idleSeconds)
	if not idleSeconds or idleSeconds ~= idleSeconds then return end
	local t = os.clock() - math.clamp(idleSeconds, 0, 3600)
	-- reports only move the clock forward (a stale packet can't undo newer input)
	if not lastInput[player] or t > lastInput[player] then lastInput[player] = t end
	if os.clock() - lastInput[player] < B.AFK_WARN then warned[player] = nil end
end
-- any request from the client means someone pressed something
function Q.touch(player) Q.activity(player, 0) end

function Q.idle(player)
	return os.clock() - (lastInput[player] or os.clock())
end

---------------------------------------------------------------------------
-- State for the client's queue panel
---------------------------------------------------------------------------
local function snapshot(q)
	if not q then return nil end
	local rec = Recipes.get(q.rid)
	local cur = q.cur and { elapsed = os.clock() - q.cur.t0, dur = q.cur.dur } or nil
	return {
		recipe = q.rid, gem = q.gem, total = q.total, done = q.done, state = q.state, reason = q.reason,
		item = rec and Recipes.itemName(Recipes.previewId(rec, q.gem)) or q.rid, cur = cur,
		station = q.station, boxed = q.boxed, grades = q.grades, xp = q.xp,
	}
end
function Q.state(player) return snapshot(queues[player]) end
local function push(player)
	S.fire(player, "BulkState", snapshot(queues[player]))
end

---------------------------------------------------------------------------
-- The loop
---------------------------------------------------------------------------
local function stillOurs(player, q)
	return queues[player] == q and q.state == "running" and player.Parent ~= nil and select(2, S.data(player)) == q.c
end

local function run(player, q)
	local rec = Recipes.get(q.rid)
	local rng = Random.new()
	local lastPush = 0
	while stillOurs(player, q) and q.done < q.total do
		if Q.idle(player) >= B.AFK_CUTOFF then Q.stop(player, "afk") return end
		local inputs = Recipes.inputs(rec, q.gem)
		local k = S.data(player)
		local lvl = S.level(player, rec.skill)
		if Recipes.lacking(rec, q.gem, function(s) return S.level(player, s) end) then Q.stop(player, "level") return end
		-- materials are consumed per item as it starts (journal in the save)
		if not S.removeAll(player, inputs) then Q.stop(player, "materials") return end
		k.bulkCur = { id = S.newOpId(), recipe = q.rid, gem = q.gem, inputs = inputs, station = q.station, t = os.time() }
		local journalId = k.bulkCur.id
		q.cur = { t0 = os.clock(), dur = rec.baseCraftTime }
		push(player)
		while stillOurs(player, q) and os.clock() - q.cur.t0 < q.cur.dur do
			task.wait(0.25)
			if os.clock() - lastPush >= B.ProgressEvery * 4 then lastPush = os.clock() push(player) end
		end
		if not stillOurs(player, q) then return end -- stop() already refunded the journal
		if not (k.bulkCur and k.bulkCur.id == journalId) then Q.stop(player, "error") return end
		-- finished: independent grade roll, journal cleared in the same step the item is given
		local grade = rec.graded and Recipes.rollBulk(rec, lvl, rng, q.gem) or nil
		local outId = Recipes.outputId(rec, grade, q.gem)
		k.bulkCur = nil
		q.cur = nil
		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)
		q.boxed += boxed
		q.done += 1
		if grade then q.grades[grade] = (q.grades[grade] or 0) + 1 end
		q.xp += Recipes.award(rec, q.gem, Recipes.bulkXPShare(rec), function(skill, xp) S.addXP(player, skill, xp) end)
		S.fire(player, "BulkItem", outId, grade, q.done, q.total)
	end
	if queues[player] == q and q.state == "running" then
		q.state = "done"
		q.reason = nil
		push(player)
		S.notify(player, ("Bulk craft finished: %d %s."):format(q.done, Recipes.itemName(Recipes.previewId(rec, q.gem))))
	end
end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
function Q.start(player, part, rid, gemId, qty)
	local kind = F.station(player, part)
	if not kind then return false, "Stand at a crafting station." end
	if typeof(rid) ~= "string" then return false, "Unknown recipe." end
	if gemId ~= nil and typeof(gemId) ~= "string" then return false, "That gem can't be set here." end
	local q0 = queues[player]
	if q0 and q0.state == "running" then return false, "A bulk craft is already running. Cancel it first." end
	local rec, inputs = F.check(player, kind, rid, gemId)
	if not rec then return false, inputs end
	local can = F.maxCraftable(player, inputs)
	qty = math.floor(tonumber(qty) or 1)
	if qty ~= qty then qty = 1 end
	qty = math.clamp(qty, 1, math.min(B.MaxQuantity, math.max(1, can)))
	if can < 1 then return false, "You don't have the materials." end
	local _, c = S.data(player)
	local q = { rid = rid, gem = gemId, total = qty, done = 0, state = "running", station = kind, c = c,
		boxed = 0, grades = {}, xp = 0 }
	queues[player] = q
	Q.touch(player)
	warned[player] = nil
	task.spawn(run, player, q)
	return true, snapshot(q)
end

-- reason: "cancel" | "afk" | "leave" | "materials" | "level" | "slot" | "error"
function Q.stop(player, reason)
	local q = queues[player]
	if not q then return false end
	local wasRunning = q.state == "running"
	local refundCur = reason ~= "afk" or B.RefundInProgressOnAfk
	if reason == "cancel" and not B.RefundInProgressOnCancel then refundCur = false end
	if refundCur and q.c and q.c.craft and q.c.craft.bulkCur then
		RS.refundJournal(player, q.c, "bulkCur")
	end
	q.cur = nil
	q.reason = reason
	if reason == "afk" then
		q.state = "paused"
		S.notify(player, "Bulk crafting stopped: you were idle. Press Resume queue when you're back.")
		S.fire(player, "AfkStopped")
		-- everything is saved before any idle kick can happen
		task.spawn(function() S.save(player) end)
	elseif reason == "materials" then
		q.state = "stopped"
		S.notify(player, "Bulk craft stopped: you ran out of materials.")
	elseif reason == "level" then
		q.state = "stopped"
	else
		q.state = "stopped"
	end
	if wasRunning and player.Parent then push(player) end
	return true
end

function Q.cancel(player)
	local q = queues[player]
	if not q then return false, "No bulk craft is running." end
	if q.state == "running" then Q.stop(player, "cancel") end
	local left = q.total - q.done
	queues[player] = nil
	push(player)
	return true, left
end

function Q.resume(player)
	local q = queues[player]
	if not (q and q.state == "paused") then return false, "Nothing to resume." end
	local rec = Recipes.get(q.rid)
	if not rec then return false, "Unknown recipe." end
	if select(2, S.data(player)) ~= q.c then return false, "That queue belonged to another character." end
	local can = F.maxCraftable(player, Recipes.inputs(rec, q.gem))
	if can < 1 then return false, "You don't have the materials." end
	Q.touch(player)
	warned[player] = nil
	q.total = q.done + math.min(q.total - q.done, can)
	q.state = "running"
	q.reason = nil
	task.spawn(run, player, q)
	push(player)
	return true, snapshot(q)
end

function Q.clear(player)
	local q = queues[player]
	if q and q.state ~= "running" then queues[player] = nil push(player) end
	return true
end

---------------------------------------------------------------------------
-- AFK watch: warn, then cut off
---------------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(1)
		for player, q in pairs(queues) do
			if q.state == "running" and player.Parent then
				local idle = Q.idle(player)
				if idle >= B.AFK_CUTOFF then
					Q.stop(player, "afk")
				elseif idle >= B.AFK_WARN and not warned[player] then
					warned[player] = true
					S.fire(player, "AfkWarn", math.floor(B.AFK_CUTOFF - idle))
				end
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(p) lastInput[p] = os.clock() end)
for _, p in ipairs(Players:GetPlayers()) do lastInput[p] = lastInput[p] or os.clock() end

Players.PlayerRemoving:Connect(function(player)
	-- no offline crafting: finished items are already in the save; the item in
	-- progress is refunded (here, or on the next load if the save came first)
	if queues[player] then Q.stop(player, "leave") end
	queues[player] = nil
	lastInput[player] = nil
	warned[player] = nil
end)

game:BindToClose(function()
	for player, q in pairs(queues) do
		if q.state == "running" then pcall(Q.stop, player, "leave") end
	end
end)

return Q
