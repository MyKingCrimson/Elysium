-- Elysium: Ringbearers — the shared crafting framework: single craft (server)
-- Put this ModuleScript in ServerScriptService, named "CraftFramework".
--
-- Single craft, every skill:
--   1 materials are reserved (taken from the pack into a journal in the save)
--   2 the skill's minigame plays: Crafting = rhythm (RhythmMap), Smithing =
--     the forging minigame (heat / hammer / quench; furnaces heat + quench;
--     the jeweller's bench hammer only)
--   3 the server re-scores the raw inputs (the client only sends timestamps)
--   4 the grade is rolled from the score (main factor) + a small level bonus
--   5 the item is made (pack, else the station's collection box) and revealed
-- Cancel, disconnect, a stale run or a rejected run refunds the reservation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Craft = ReplicatedStorage:WaitForChild("Craft")
local Recipes = require(Craft:WaitForChild("Recipes"))
local RM = require(Craft:WaitForChild("RhythmMap"))
local R = Recipes.R

local F = {}
local S, D, C, RS, SMITH

local active = {} -- [player] = run

function F.init(service, recipeService, smithing)
	S, RS, SMITH = service, recipeService, smithing
	D, C = S.D, S.C
	S.onPlayHook(function(player, c)
		-- a character slot (re)starts: any run from the previous slot is over
		local a = active[player]
		if a and a.c ~= c then F.cancel(player, "Your craft was cancelled.") end
	end)
end

-- the station a request names, if the player stands at it: kind, city
function F.station(player, part)
	return SMITH.atStation(player, part)
end

-- checks shared by single and bulk craft; returns rec, inputs, level | nil, message
function F.check(player, kind, rid, gemId)
	local rec = Recipes.get(rid)
	if not rec then return nil, "Unknown recipe." end
	if not RS.knows(player, rid) then return nil, "You haven't learned that recipe." end
	if not table.find(rec.stations, kind) then
		local st = C.Smithing.Stations[rec.station]
		if rec.locked then
			return nil, ("This can only be made at the %s."):format(st and st.name or rec.station)
		end
		return nil, ("Use a %s."):format((st and st.name or rec.station):lower())
	end
	if gemId ~= nil then
		if not Recipes.gemAllowed(rec, gemId) then return nil, "That gem can't be set here." end
		if not RS.knows(player, "Smithing:Gem_" .. gemId) then return nil, "Learn to cut that gem first." end
	end
	local lvl = S.level(player, rec.skill)
	local skill, req = Recipes.lacking(rec, gemId, function(s) return S.level(player, s) end)
	if skill then return nil, ("You need %s %d."):format(skill, req) end
	return rec, Recipes.inputs(rec, gemId), lvl
end

-- how many the materials allow
function F.maxCraftable(player, inputs)
	local n = math.huge
	for id, need in pairs(inputs) do n = math.min(n, math.floor(S.count(player, id) / need)) end
	return n == math.huge and 0 or n
end

---------------------------------------------------------------------------
-- Single craft
---------------------------------------------------------------------------
function F.begin(player, part, rid, gemId)
	local kind = F.station(player, part)
	if not kind then return false, "Stand at a crafting station." end
	if typeof(rid) ~= "string" then return false, "Unknown recipe." end
	if gemId ~= nil and typeof(gemId) ~= "string" then return false, "That gem can't be set here." end
	local rec, inputs, lvl = F.check(player, kind, rid, gemId)
	if not rec then return false, inputs end
	if rec.bulkOnly then return false, "This is made in bulk: use Craft." end
	if active[player] then F.cancel(player) end
	local k, c = S.data(player)
	if k.reserved then RS.refundJournal(player, c, "reserved") end
	-- 1 reserve the materials (journal first: a crash from here refunds on the next load)
	for id, n in pairs(inputs) do
		if S.count(player, id) < n then return false, "You don't have the materials." end
	end
	if not S.removeAll(player, inputs) then return false, "You don't have the materials." end
	k.reserved = { id = S.newOpId(), recipe = rid, gem = gemId, inputs = inputs, station = kind, t = os.time() }
	-- 2 the minigame, from a seed only the server picked
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local run = { rec = rec, gem = gemId, seed = seed, started = os.clock(), part = part, kind = kind, c = c, level = lvl, op = k.reserved.id }
	local info = { recipe = rid, gem = gemId, seed = seed, minigame = rec.minigame }
	if rec.minigame == "rhythm" then
		local diff = Recipes.difficulty(rec, lvl, gemId)
		run.map = RM.build(seed, Recipes.rhythmParams(diff))
		run.length = run.map.length
		run.maxLate = R.Rhythm.MaxLate
		info.difficulty = diff
		-- hands at the bench while the rhythm plays (the smelting stance; real art later)
		SMITH.setAction(player, "Smelt", "smelt", nil)
	else
		local jewel = rec.minigame == "jewel"
		run.plan = D.forgePlan(seed, rec.minigame == "smelt" and 0 or rec.hits, jewel)
		run.length = run.plan.length
		run.maxLate = math.max(5, C.Smithing.Minigame.MaxSeconds - run.length)
		info.hits = rec.minigame == "smelt" and 0 or rec.hits
		info.jewel = jewel
		info.difficulty = Recipes.difficulty(rec, lvl, gemId)
		SMITH.animatePlan(player, run.plan, function() return active[player] == run end)
	end
	info.length = run.length
	active[player] = run
	-- a run nobody finishes is refunded
	task.delay(run.length + run.maxLate + R.Single.TimeoutSlack, function()
		if active[player] == run then F.cancel(player, "The craft went stale; your materials were returned.") end
	end)
	return true, info
end

local function clearAnim(player)
	if SMITH.setAction then SMITH.setAction(player, nil, nil, nil) end
end

local function reject(player, run, msg)
	if R.Single.RefundRejected then RS.refundJournal(player, run.c, "reserved") end
	return false, msg .. (R.Single.RefundRejected and " Your materials were returned." or "")
end

function F.finish(player, inputs)
	local run = active[player]
	active[player] = nil
	clearAnim(player)
	if not run then return false, "Nothing is being crafted." end
	local k, c = S.data(player)
	if c ~= run.c or not (k.reserved and k.reserved.id == run.op) then return false, "That craft was already settled." end
	local elapsed = os.clock() - run.started
	local slack = run.rec.minigame == "rhythm" and R.Rhythm.Slack or C.Smithing.Minigame.Slack
	if elapsed < run.length - slack then return reject(player, run, "Too quick: the work was spoiled.") end
	if elapsed > run.length + run.maxLate then return reject(player, run, "You took too long.") end
	if not F.station(player, run.part) then return reject(player, run, "You walked away from the work.") end
	if type(inputs) ~= "table" then return reject(player, run, "The work was spoiled.") end
	-- 3 the server's score
	local score, extra
	if run.map then
		local clean, bad = RM.clean(run.map, inputs)
		if bad > math.max(12, #run.map.notes) then return reject(player, run, "Impossible input: the work was spoiled.") end
		local res, why = RM.score(run.map, clean)
		if not res then return reject(player, run, why == "spam" and "Too much input: the work was spoiled." or "The work was spoiled.") end
		if res.robotic then warn(("CraftFramework: %s sent machine-perfect input; score capped"):format(player.Name)) end
		score = res.score
		extra = { accuracy = res.accuracy, maxCombo = res.maxCombo, notes = res.notes, counts = res.counts }
	else
		local parts
		score, parts = SMITH.scoreInputs(player, run.plan, inputs)
		extra = { parts = parts }
	end
	-- 4 the grade
	local rec = run.rec
	local lvl = S.level(player, rec.skill)
	local grade
	if rec.graded then
		grade = D.gradeFor(score, lvl, Recipes.levelReq(rec, run.gem), Random.new():NextNumber() * 2 - 1)
	end
	-- 5 the item: the journal is cleared in the same step the item is given
	local outId = Recipes.outputId(rec, grade, run.gem)
	k.reserved = nil
	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
	Recipes.award(rec, run.gem, 1, function(skill, xp) S.addXP(player, skill, xp) end)
	RS.discover(player)
	local out = { id = outId, count = rec.outputQty, boxed = boxed, grade = grade, score = math.floor(score + 0.5), recipe = rec.id }
	-- personal best per recipe (kept in the book, so it saves with it)
	if run.map and k.book then
		k.book.best = type(k.book.best) == "table" and k.book.best or {}
		local prev = tonumber(k.book.best[rec.id]) or 0
		if out.score > prev then k.book.best[rec.id] = out.score end
		out.best, out.prevBest = math.max(prev, out.score), prev
	end
	for kk, v in pairs(extra) do out[kk] = v end
	return true, out
end

function F.cancel(player, note)
	local run = active[player]
	active[player] = nil
	clearAnim(player)
	if run then
		RS.refundJournal(player, run.c, "reserved", note)
	else
		local _, c = S.data(player)
		if c then RS.refundJournal(player, c, "reserved", note) end
	end
	return true
end

function F.running(player) return active[player] ~= nil end

Players.PlayerRemoving:Connect(function(player)
	local run = active[player]
	active[player] = nil
	-- the journal is in the save either way: refund now (if the save comes after
	-- this) or on the next load (if it came first). Never both: refundJournal clears it.
	if run and S then RS.refundJournal(player, run.c, "reserved") end
end)

return F
