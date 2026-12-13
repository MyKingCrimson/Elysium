-- Elysium: Ringbearers — smelting, forging, jewelling, repairs and the supplier (server)
-- Put this ModuleScript in ServerScriptService, named "SmithingService".
--
-- Stations are prompts in workspace.CraftWorld.Stations (attribute Station =
-- Furnace | Anvil | Jeweller | GreatFurnace | CrimsonForge). Every request
-- names the station part; the server checks the player stands at it.
--
-- Forging: the server rolls a seed, both sides build the same timeline from
-- it (CraftData.forgePlan), the client plays the minigame and sends back its
-- raw inputs (bellows presses, hammer taps with time and mark position, the
-- quench release). The server re-scores them, checks the run took at least
-- as long as its timeline in real time, rolls the grade and only then takes
-- the materials and gives the item.

local M = {}
local S, D, C

local smelting = {} -- [player] = { alive }
local forging = {} -- [player] = { plan, started, typeId, matId, gemId, station }

function M.init(service)
	S = service
	D, C = S.D, S.C
end

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return nil end
	return root, hum, char
end

-- the station kind the part belongs to, if the player is close enough
local function atStation(player, part)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return nil end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	local kind = prompt and prompt:GetAttribute("Station")
	if not kind then return nil end
	local root = rootOf(player)
	if not root or (root.Position - part.Position).Magnitude > 12 then return nil end
	return kind, prompt:GetAttribute("City")
end
M.atStation = atStation

local function stationDoes(kind)
	local st = C.Smithing.Stations[kind]
	return st and st.does
end

local function setAction(player, action, phase, tool)
	local char = player.Character
	if not char then return end
	char:SetAttribute("CraftAction", action)
	char:SetAttribute("CraftPhase", phase)
	char:SetAttribute("CraftTool", tool)
end

local function swing(player)
	local char = player.Character
	if char then char:SetAttribute("CraftSwing", (char:GetAttribute("CraftSwing") or 0) + 1) end
end
M.setAction, M.swing = setAction, swing

-- (crafting framework) what others see while a forge minigame runs: the phases on
-- the plan's timeline. alive() returns false once the run ended.
function M.animatePlan(player, plan, alive)
	setAction(player, plan.heat and "Forge" or "Forge", plan.heat and "heat" or "hammer", plan.heat and "Tongs" or "Hammer")
	task.spawn(function()
		local t0 = os.clock()
		if plan.heat then task.wait(plan.heat.t1) end
		if not alive() then return end
		if #plan.beats > 0 then
			setAction(player, "Forge", "hammer", "Hammer")
			for _, b in ipairs(plan.beats) do
				local wait = b.t - (os.clock() - t0) - 0.25
				if wait > 0 then task.wait(wait) end
				if not alive() then return end
				swing(player)
			end
		end
		if plan.quench then
			task.wait(math.max(0, plan.quench.t0 - (os.clock() - t0)))
			if not alive() then return end
			setAction(player, "Forge", "quench", "Tongs")
		end
	end)
end

---------------------------------------------------------------------------
-- Smelting (furnaces): batch, server-timed
---------------------------------------------------------------------------
function M.smeltAllowed(kind, barId)
	local r = C.Smithing.Smelt[barId]
	if not r then return false, "Unknown recipe." end
	if r.disabled then return false, r.note or "Not available yet." end
	if stationDoes(kind) ~= "smelt" then return false, "Use a furnace." end
	if r.station and r.station ~= kind then
		return false, ("%s can only be made at the %s."):format(C.Materials[barId].name, (C.Smithing.Stations[r.station] or {}).name or r.station)
	end
	return true
end

function M.stopSmelt(player)
	local s = smelting[player]
	if s then s.alive = false end
	smelting[player] = nil
	setAction(player, nil, nil, nil)
end

function M.smelt(player, part, barId, qty)
	local kind = atStation(player, part)
	if not kind then return false, "Stand at a furnace." end
	if typeof(barId) ~= "string" then return false, "Unknown recipe." end
	local ok, msg = M.smeltAllowed(kind, barId)
	if not ok then return false, msg end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, C.Smithing.SmeltBatchMax)
	local r = C.Smithing.Smelt[barId]
	if S.level(player, "Smithing") < r.lvl then return false, ("You need Smithing %d."):format(r.lvl) end
	for id, n in pairs(r.inputs) do
		if S.count(player, id) < n then return false, "You don't have the materials." end
	end
	M.stopSmelt(player)
	forging[player] = nil
	local s = { alive = true }
	smelting[player] = s
	setAction(player, "Smelt", "smelt", nil)
	task.spawn(function()
		local made = 0
		local rng = Random.new()
		for _ = 1, qty do
			task.wait(C.Smithing.SmeltSeconds)
			if not (s.alive and smelting[player] == s) then return end
			if not atStation(player, part) then S.notify(player, "You stepped away from the furnace.") break end
			if not S.removeAll(player, r.inputs) then S.notify(player, "You ran out of materials.") break end
			if S.space(player, "Bar_" .. barId) <= 0 then
				for id, n in pairs(r.inputs) do S.add(player, id, n) end
				S.notify(player, "Your pack is full.")
				break
			end
			S.add(player, "Bar_" .. barId, 1)
			made += 1
			swing(player)
			S.addXP(player, "Smithing", r.xp)
			if r.residue and rng:NextNumber() < C.Smithing.IronResidueChance then
				S.add(player, "IronResidue", 1)
			end
			S.fire(player, "Smelted", barId, made)
		end
		if smelting[player] == s then M.stopSmelt(player) end
		S.fire(player, "SmeltDone", barId, made)
	end)
	return true
end

---------------------------------------------------------------------------
-- Forging (anvil, jeweller's bench)
---------------------------------------------------------------------------
local function recipeCheck(player, kind, typeId, matId, gemId)
	local T = C.Smithing.Types[typeId]
	if not T then return nil, "Unknown recipe." end
	if T.station ~= kind then return nil, "Use the " .. C.Smithing.Stations[T.station].name .. "." end
	if typeof(matId) ~= "string" or not table.find(T.metals, matId) then return nil, "That can't be made from this." end
	if gemId ~= nil and (typeof(gemId) ~= "string" or not T.gems or not (C.Materials[gemId] and C.Materials[gemId].gem)) then return nil, "That gem can't be set here." end
	local smelt = C.Smithing.Smelt[matId]
	if smelt and smelt.disabled then return nil, "That material can't be made yet." end
	local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId, gemId)
	if S.level(player, "Smithing") < lvl then return nil, ("You need Smithing %d."):format(lvl) end
	local inputs, out = D.forgeInputs(typeId, matId, gemId)
	for id, n in pairs(inputs) do
		if S.count(player, id) < n then return nil, "You don't have the materials." end
	end
	local outId = T.cut and ("Gem_" .. matId) or nil
	return { T = T, lvl = lvl, inputs = inputs, out = out, outId = outId }
end

function M.forgeBegin(player, part, typeId, matId, gemId)
	local kind = atStation(player, part)
	if not kind then return false, "Stand at an anvil or a jeweller's bench." end
	local stDoes = stationDoes(kind)
	if stDoes ~= "forge" and stDoes ~= "jewel" then return false, "Not at this station." end
	if typeof(typeId) ~= "string" then return false, "Unknown recipe." end
	local r, msg = recipeCheck(player, kind, typeId, matId, gemId)
	if not r then return false, msg end
	M.stopSmelt(player)
	local seed = Random.new():NextInteger(1, 2 ^ 30)
	local jewel = stDoes == "jewel" and C.Smithing.Minigame.JewelHammerOnly
	local plan = D.forgePlan(seed, r.T.hits, jewel)
	local f = { plan = plan, started = os.clock(), typeId = typeId, matId = matId, gemId = gemId, part = part, kind = kind, lvl = r.lvl }
	forging[player] = f
	-- what others see: the phases on the same timeline
	setAction(player, "Forge", jewel and "hammer" or "heat", "Hammer")
	task.spawn(function()
		if plan.heat then task.wait(plan.heat.t1) end
		if forging[player] ~= f then return end
		setAction(player, "Forge", "hammer", "Hammer")
		local t0 = os.clock() - f.started
		for _, b in ipairs(plan.beats) do
			local wait = b.t - (os.clock() - f.started) - 0.25
			if wait > 0 then task.wait(wait) end
			if forging[player] ~= f then return end
			swing(player)
		end
		if plan.quench then
			task.wait(math.max(0, plan.quench.t0 - (os.clock() - f.started)))
			if forging[player] ~= f then return end
			setAction(player, "Forge", "quench", "Tongs")
		end
	end)
	return true, { seed = seed, hits = r.T.hits, jewel = jewel, lvl = r.lvl, length = plan.length }
end

local function cleanList(list, n, width)
	if type(list) ~= "table" then return {} end
	local out = {}
	for i = 1, math.min(#list, n) do
		local e = list[i]
		if width == 0 then
			if type(e) == "number" and e == e then table.insert(out, e) end
		elseif type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number" and e[1] == e[1] and e[2] == e[2] then
			table.insert(out, { e[1], e[2] })
		end
	end
	return out
end

function M.forgeFinish(player, inputs)
	local f = forging[player]
	forging[player] = nil
	setAction(player, nil, nil, nil)
	if not f then return false, "Nothing on the anvil." end
	if type(inputs) ~= "table" then return false, "The work was spoiled." end
	local Mg = C.Smithing.Minigame
	local elapsed = os.clock() - f.started
	if elapsed < f.plan.length - Mg.Slack then return false, "Too quick: the work was spoiled." end
	if elapsed > Mg.MaxSeconds then return false, "The metal went cold." end
	if not atStation(player, f.part) then return false, "You walked away from the work." end
	local score, parts = M.scoreInputs(player, f.plan, inputs)
	return M.finishForged(player, f, score, parts)
end

-- (crafting framework) re-scores a forge run's raw inputs on the server:
-- sanitizes times and counts, caps machine-perfect taps. Returns score 0-100, parts.
function M.scoreInputs(player, plan, inputs)
	if type(inputs) ~= "table" then inputs = {} end
	local f = { plan = plan }
	-- sanitize: times within the run, bounded counts
	local L = f.plan.length + 1
	local presses = {}
	for _, p in ipairs(cleanList(inputs.presses, 200, 2)) do
		local a, b = math.clamp(p[1], 0, L), math.clamp(p[2], 0, L)
		if b > a then table.insert(presses, { a, b }) end
	end
	local hits = {}
	for _, h in ipairs(cleanList(inputs.hits, #f.plan.beats + 6, 2)) do
		table.insert(hits, { math.clamp(h[1], 0, L), math.clamp(h[2], 0, 1) })
	end
	local release = type(inputs.release) == "number" and inputs.release == inputs.release and math.clamp(inputs.release, 0, L) or nil
	local score, parts = D.forgeScore(f.plan, { presses = presses, hits = hits, release = release })
	-- robotic input guard: every tap within 10 ms of its beat is not human
	local robotic = #hits >= 4
	for _, h in ipairs(hits) do
		local nearest = math.huge
		for _, b in ipairs(f.plan.beats) do nearest = math.min(nearest, math.abs(h[1] - b.t)) end
		if nearest > 0.01 then robotic = false break end
	end
	if robotic then
		score = math.min(score, 85)
		warn(("SmithingService: %s sent machine-perfect taps; score capped"):format(player.Name))
	end
	return score, parts
end

function M.finishForged(player, f, score, parts)
	-- recheck the recipe now (materials may have moved since the start)
	local r, msg = recipeCheck(player, f.kind, f.typeId, f.matId, f.gemId)
	if not r then return false, msg end
	local level = S.level(player, "Smithing")
	local outId, grade
	if r.T.cut or r.T.ungraded then
		outId = r.outId
	else
		local noise = Random.new():NextNumber() * 2 - 1
		grade = D.gradeFor(score, level, r.lvl, noise)
		local base = f.typeId .. "_" .. f.matId .. (f.gemId and ("_" .. f.gemId) or "")
		outId = D.withGrade(base, grade)
	end
	-- take the inputs first: the slots they free count as room for the result
	if not S.removeAll(player, r.inputs) then return false, "You don't have the materials." end
	if not S.fits(player, { [outId] = r.out }) then
		for id, n in pairs(r.inputs) do S.add(player, id, n) end -- the same items, into the room they left
		return false, "Your pack is full."
	end
	local left = S.add(player, outId, r.out)
	S.addXP(player, "Smithing", r.T.cut and C.Ores[f.matId].xp * 0.6 or D.forgeXP(f.typeId, f.matId, f.gemId))
	return true, { id = outId, count = r.out - left, grade = grade, score = math.floor(score + 0.5), parts = parts }
end

function M.cancel(player)
	forging[player] = nil
	M.stopSmelt(player)
end

---------------------------------------------------------------------------
-- Repairs (gold sink) and the supplier
---------------------------------------------------------------------------
function M.repairQuote(player)
	local _, c = S.data(player)
	if not c then return 0, {} end
	local total, list = 0, {}
	for _, l in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(l) do
			local def = s and D.get(s.id)
			local pick = def and D.pickaxeOf(def)
			if pick and s.dur and s.dur < pick.durability then
				local tier = C.Mining.Pickaxes[pick.tier]
				local cost = math.ceil((pick.durability - s.dur) * (tier and tier.repairGold or 0.1))
				total += cost
				table.insert(list, { slot = s, cost = cost })
			end
		end
	end
	return total, list
end

function M.repair(player, part)
	local kind = atStation(player, part)
	if kind ~= "Anvil" then return false, "Repairs are done at an anvil." end
	local total, list = M.repairQuote(player)
	if total <= 0 then return false, "Nothing needs repair." end
	if not S.spendGold(player, total) then return false, ("Repairs cost %d gold."):format(total) end
	for _, e in ipairs(list) do e.slot.dur = nil end
	S.sync(player)
	return true, total
end

function M.buyComponent(player, part, compId, qty)
	if typeof(part) ~= "Instance" then return false, "Visit a smithy supplier." end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	local root = rootOf(player)
	if not (prompt and prompt:GetAttribute("Supplier") and root and (root.Position - part.Position).Magnitude < 12) then
		return false, "Visit a smithy supplier."
	end
	if typeof(compId) ~= "string" then return false, "Not sold here." end
	local comp, id = C.Components[compId], "Comp_" .. compId
	if not comp and C.SupplierTools[compId] then
		comp, id = { price = C.SupplierTools[compId] }, compId -- a starter tool
	end
	if not comp then return false, "Not sold here." end
	qty = math.clamp(math.floor(tonumber(qty) or 1), 1, 50)
	if S.space(player, id) < qty then return false, "Your pack is full." end
	if not S.spendGold(player, comp.price * qty) then return false, "Not enough gold." end
	S.add(player, id, qty)
	return true
end

function M.forging(player) return forging[player] end

game:GetService("Players").PlayerRemoving:Connect(function(p)
	forging[p] = nil
	if smelting[p] then smelting[p].alive = false end
	smelting[p] = nil
end)

return M
