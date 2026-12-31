-- Elysium: Ringbearers — mining (server)
-- Put this ModuleScript in ServerScriptService, named "MiningService".
--
-- The server owns every roll, the loot, the xp and the pickaxe wear. The
-- client only says "start on this vein", "stop", and, on active veins,
-- "I struck here" (a world point). Each is checked: rate, range, the point
-- lies on the rock, the pickaxe and level allow the ore.
--
-- Veins are shared world objects; depletion is per player (each player has
-- their own progress and respawn timer on every vein, kept for the server's
-- life, so rejoining the same server does not reset them).
--
--   static  click once: the character swings on a rhythm, each swing rolls
--           success from level + pickaxe vs the ore. Stops when the vein
--           crumbles (moves on to the next static vein in range), the pack is
--           full, the pickaxe needs repair, or after MaxSessionMinutes.
--   active  the vein has hit points and a glowing soft spot that drifts on
--           the surface. Striking the spot = big damage x combo, the spot
--           jumps; striking elsewhere = weak hit, combo resets.

local Players = game:GetService("Players")

local M = {}
local S, D, C, W

local sessions = {} -- [player] = session
local progress = {} -- [userId] = { [veinId] = { mined, yield, hp, maxHp, untilT } }
local lastServer = {}

local function now() return workspace:GetServerTimeNow() end

function M.init(service, world)
	S, W = service, world
	D, C = S.D, S.C
end

local function prog(player, veinId)
	local p = progress[player.UserId]
	if not p then
		p = {}
		progress[player.UserId] = p
	end
	local v = p[veinId]
	if not v then
		v = {}
		p[veinId] = v
	end
	return v
end

local function isDepleted(player, veinId)
	local v = progress[player.UserId] and progress[player.UserId][veinId]
	return v and v.untilT and v.untilT > now() or false
end
M.isDepleted = isDepleted

local function rootOf(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return nil end
	return root, hum, char
end

-- distance from the character to the rock's surface (approx: box)
local function distToVein(root, vein)
	local rock = vein.PrimaryPart
	if not rock then return math.huge end
	local lp = rock.CFrame:PointToObjectSpace(root.Position)
	local h = rock.Size / 2
	local c = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
	return (lp - c).Magnitude
end
M.distToVein = distToVein

local function stageOf(fraction)
	if fraction >= 0.75 then return 3 end
	if fraction >= 0.5 then return 2 end
	if fraction >= 0.2 then return 1 end
	return 0
end

local function setAction(char, action, toolId)
	if not char then return end
	char:SetAttribute("CraftAction", action)
	char:SetAttribute("CraftTool", toolId)
end

local function swing(char, aim)
	local n = (char:GetAttribute("CraftSwing") or 0) + 1
	char:SetAttribute("CraftSwing", n)
	if aim then char:SetAttribute("CraftAim", aim) end
end

local function deplete(player, vein, v)
	local o = C.Ores[vein:GetAttribute("Ore")]
	local respawn = o.respawn * (vein:GetAttribute("Mode") == "static" and C.Mining.Static.RespawnMult or 1)
	v.untilT = now() + respawn
	v.mined, v.yield, v.hp, v.maxHp = nil, nil, nil, nil
	local id = vein:GetAttribute("VeinId")
	S.fire(player, "VeinState", vein, "crumble", 3, respawn)
	task.delay(respawn, function()
		if player.Parent and progress[player.UserId] and progress[player.UserId][id] == v and v.untilT and v.untilT <= now() + 0.05 then
			v.untilT = nil
			S.fire(player, "VeinState", vein, "regrow", 0, 0)
		end
	end)
end

local function stop(player, reason)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	s.alive = false
	local _, _, char = rootOf(player)
	setAction(player.Character, nil, nil)
	S.fire(player, "MineEnd", reason)
end
M.stop = stop

-- common checks; returns pick info or nil, message
local function check(player, vein)
	if typeof(vein) ~= "Instance" or not vein:IsA("Model") or not vein:IsDescendantOf(workspace) then return nil, "No vein there." end
	local oreId = vein:GetAttribute("Ore")
	if not (oreId and C.Ores[oreId]) then return nil, "No vein there." end
	local root, hum, char = rootOf(player)
	if not root then return nil, "" end
	if not S.current(player) then return nil, "" end
	if distToVein(root, vein) > C.Mining.Range then return nil, "Too far from the vein." end
	local state = char:GetAttribute("CombatState")
	if state and state ~= "idle" then return nil, "Not while fighting." end
	if hum.SeatPart then return nil, "Get down first." end
	if isDepleted(player, vein:GetAttribute("VeinId")) then return nil, "This vein is worked out for now." end
	local level = S.level(player, "Mining")
	local best = S.findPickaxe(player, oreId)
	if not best then
		local any = S.findPickaxe(player, nil)
		if any then
			local ok, msg = D.canMine(oreId, level, any.pick)
			return nil, ok and "Your pickaxe needs repair." or msg
		end
		local ok, msg = D.canMine(oreId, level, { tier = 99, magic = true })
		if not ok then return nil, msg end
		return nil, "You need a pickaxe (or yours needs repair)."
	end
	local ok, msg = D.canMine(oreId, level, best.pick)
	if not ok then return nil, msg end
	if S.space(player, "Ore_" .. oreId) <= 0 then return nil, "Your pack is full." end
	return best
end

---------------------------------------------------------------------------
-- Static (AFK) veins
---------------------------------------------------------------------------
local function nextStatic(player, from)
	local root = rootOf(player)
	if not root then return nil end
	local best, bd
	for _, v in ipairs(from.Parent:GetChildren()) do
		if v ~= from and v:GetAttribute("Mode") == "static" and not isDepleted(player, v:GetAttribute("VeinId")) then
			local d = (v:GetPivot().Position - root.Position).Magnitude
			if d <= C.Mining.AutoMoveRange and (not bd or d < bd) then
				local oreId = v:GetAttribute("Ore")
				local pick = S.findPickaxe(player, oreId)
				if pick and S.space(player, "Ore_" .. oreId) > 0 then best, bd = v, d end
			end
		end
	end
	return best
end

local function runStatic(player, s)
	local St = C.Mining.Static
	local started = os.clock()
	while s.alive and sessions[player] == s do
		local vein = s.vein
		local best, msg = check(player, vein)
		if not best then stop(player, msg) return end
		if os.clock() - started > St.MaxSessionMinutes * 60 then
			stop(player, "Your arms ache. Click the vein to carry on.")
			return
		end
		local oreId = vein:GetAttribute("Ore")
		local interval = D.staticInterval(best.pick)
		local _, _, char = rootOf(player)
		setAction(char, "MineStatic", best.slot.id)
		swing(char, vein:GetPivot().Position)
		task.wait(interval * 0.45) -- wind-up to contact
		if not (s.alive and sessions[player] == s) then return end
		best = S.findPickaxe(player, oreId)
		if not best then stop(player, "Your pickaxe needs repair.") return end
		local level = S.level(player, "Mining")
		local chance = D.staticChance(oreId, level, best.pick)
		local dur = S.wear(best.slot, best.def, 1)
		local success = s.rng:NextNumber() < chance
		local v = prog(player, vein:GetAttribute("VeinId"))
		v.yield = v.yield or s.rng:NextInteger(St.Yield[1], St.Yield[2])
		v.mined = v.mined or 0
		if success then
			local left = S.add(player, "Ore_" .. oreId, 1)
			if left > 0 then stop(player, "Your pack is full.") return end
			v.mined += 1
			S.addXP(player, "Mining", C.Ores[oreId].xp * St.XPRatio)
			s.ores += 1
		end
		S.fire(player, "MineSwing", vein, success, stageOf(v.mined / v.yield), dur)
		if dur <= 0 then stop(player, "Your pickaxe needs repair.") return end
		if v.mined >= v.yield then
			deplete(player, vein, v)
			local nxt = nextStatic(player, vein)
			if not nxt then stop(player, "The vein is worked out.") return end
			s.vein = nxt
			S.fire(player, "MineMove", nxt)
			-- walk to it (server MoveTo works on player characters too)
			local root, hum = rootOf(player)
			if hum then
				local target = nxt:GetPivot().Position
				local dir = (root.Position - target) * Vector3.new(1, 0, 1)
				local stand = target + (dir.Magnitude > 0.1 and dir.Unit or Vector3.new(1, 0, 0)) * (nxt.PrimaryPart.Size.Magnitude / 2 + 2)
				hum:MoveTo(stand)
				local t0 = os.clock()
				while os.clock() - t0 < 4 and distToVein(root, nxt) > C.Mining.Range - 3 do task.wait(0.2) end
			end
		end
		task.wait(interval * 0.55)
	end
end

---------------------------------------------------------------------------
-- Active (minigame) veins
---------------------------------------------------------------------------
-- a point on the rock's surface, in the rock's local space, on the side facing
-- `toward` (a local direction to the player) and no lower than mid-height, so the
-- spot is always where a strike can reach it
local function surfacePoint(rock, rng, near, toward)
	local h = rock.Size / 2
	local A = C.Mining.Active
	for _ = 1, 24 do
		local dir
		if near then
			dir = (near + Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() - 0.5, rng:NextNumber() - 0.5) * A.SpotDrift).Unit
		else
			dir = Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() * 0.9 - 0.1, rng:NextNumber() - 0.5).Unit
		end
		-- box surface along dir
		local tx = dir.X ~= 0 and h.X / math.abs(dir.X) or math.huge
		local ty = dir.Y ~= 0 and h.Y / math.abs(dir.Y) or math.huge
		local tz = dir.Z ~= 0 and h.Z / math.abs(dir.Z) or math.huge
		local t = math.min(tx, ty, tz)
		local p = dir * t
		local facing = not toward or p.Unit:Dot(toward) >= A.SpotFacing
		if p.Y > -h.Y * A.SpotMinHeight and facing then return p end
	end
	-- fallback: the middle of the face toward the player
	if toward then
		local f = Vector3.new(toward.X, 0, toward.Z)
		if f.Magnitude > 0.01 then
			f = f.Unit
			local tx = f.X ~= 0 and h.X / math.abs(f.X) or math.huge
			local tz = f.Z ~= 0 and h.Z / math.abs(f.Z) or math.huge
			return f * math.min(tx, tz) + Vector3.new(0, h.Y * 0.3, 0)
		end
	end
	return Vector3.new(0, h.Y, 0)
end

local function newSpot(s)
	local rock = s.vein.PrimaryPart
	local oreId = s.vein:GetAttribute("Ore")
	-- which way the player is, in the rock's space
	local toward
	local root = rootOf(s.player)
	if root then
		local d = rock.CFrame:VectorToObjectSpace(root.Position - rock.Position)
		if d.Magnitude > 0.1 then toward = d.Unit end
	end
	local a = surfacePoint(rock, s.rng, nil, toward)
	local b = surfacePoint(rock, s.rng, a.Unit, toward)
	s.spot = { a = a, b = b, t0 = now(), dur = D.spotMoveSeconds(s.combo, oreId), r = D.spotRadius(s.combo, oreId) }
	s.prevSpot = nil
	S.fire(s.player, "Spot", s.vein, s.spot, s.combo, s.v.hp, s.v.maxHp)
end

-- [MiningJuice] the heat of the last vein you broke, for the next one
local carry = {} -- [player] = { tier, at }
local function carried(player)
	local c = carry[player]
	carry[player] = nil
	local J = C.Mining.Active.Juice
	if not c or os.clock() - c.at > J.CarrySeconds then return 0 end
	return J.Heat[math.max(1, c.tier)].combo -- one step cooler (Heat is 1-based, tiers 0-based)
end
game:GetService("Players").PlayerRemoving:Connect(function(p) carry[p] = nil end)

local function startActive(player, vein, best)
	local A = C.Mining.Active
	local oreId = vein:GetAttribute("Ore")
	local v = prog(player, vein:GetAttribute("VeinId"))
	v.maxHp = v.maxHp or C.Ores[oreId].hp * A.HpMult
	v.hp = v.hp or v.maxHp
	local s = { player = player, vein = vein, mode = "active", alive = true, combo = carried(player), lastHit = 0, lastAct = os.clock(),
		v = v, rng = Random.new(), ores = 0, perfects = 0, crits = 0, best = 0, lastPerfect = false, lag = nil } -- [MiningJuice]
	sessions[player] = s
	local _, _, char = rootOf(player)
	setAction(char, "MineActive", best.slot.id)
	newSpot(s)
	task.spawn(function()
		while s.alive and sessions[player] == s do
			task.wait(0.5)
			if os.clock() - s.lastAct > A.IdleReset then stop(player, "") return end
			local root = rootOf(player)
			if not root or distToVein(root, vein) > C.Mining.Range + 2 then stop(player, "") return end
		end
	end)
end

local function breakActive(player, s) -- [MiningJuice] every bonus is a line of the tally the player watches count up
	local A = C.Mining.Active
	local J = A.Juice
	local vein = s.vein
	local oreId = vein:GetAttribute("Ore")
	local zone = vein:GetAttribute("Zone") or 1
	local level = S.level(player, "Mining")
	local tier = D.heatOf(s.best)
	local H = J.Heat[tier + 1]
	local lines = {}
	local base = s.rng:NextInteger(A.Yield[1], A.Yield[2])
	table.insert(lines, { "Ore", base, "ore" })
	local luck = 0
	local gems = {}
	local tbl = C.Mining.VeinYieldGemTable[zone]
	local function gemRoll()
		if not (tbl and #tbl > 0) then return end
		local w = {}
		for _, e in ipairs(tbl) do
			if level >= C.Ores[e[1]].lvl then w[e[1]] = e[2] end
		end
		if next(w) then
			local g = W.weightedPick(w, s.rng)
			gems[g] = (gems[g] or 0) + 1
		end
	end
	for _ = 1, A.BonusRolls do
		if s.rng:NextNumber() < A.BonusChance then luck += 1 end
		if s.rng:NextNumber() < A.GemChance then gemRoll() end
	end
	if luck > 0 then table.insert(lines, { "Lucky strikes", luck, "luck" }) end
	if H.ore > 0 then table.insert(lines, { H.name .. " heat", H.ore, "heat" }) end
	local fromPerfects = math.floor(s.perfects / J.PerfectsPerOre)
	if fromPerfects > 0 then table.insert(lines, { ("%d perfect strikes"):format(s.perfects), fromPerfects, "perfect" }) end
	if s.lastPerfect and J.FinishOre > 0 then table.insert(lines, { "Perfect finish", J.FinishOre, "perfect" }) end
	if H.gem then gemRoll() end
	local n = 0
	for _, l in ipairs(lines) do n += l[2] end
	local room = S.space(player, "Ore_" .. oreId)
	local got = math.min(n, room)
	if got > 0 then S.add(player, "Ore_" .. oreId, got) end
	local xp = C.Ores[oreId].xp * got * H.xp
	S.addXP(player, "Mining", xp)
	local loot = { { "Ore_" .. oreId, got } }
	for g, k in pairs(gems) do
		local left = S.add(player, "Ore_" .. g, k)
		if k - left > 0 then
			S.addXP(player, "Mining", C.Ores[g].xp * 0.5 * (k - left))
			xp += C.Ores[g].xp * 0.5 * (k - left)
			table.insert(loot, { "Ore_" .. g, k - left })
		end
	end
	if got < n then S.notify(player, "Your pack is full: some ore was left behind.") end
	s.ores += got
	deplete(player, vein, s.v)
	carry[player] = { tier = tier, at = os.clock() }
	S.fire(player, "ActiveBreak", vein, loot, { lines = lines, total = got, xp = xp, heat = tier, best = s.best, perfects = s.perfects, crits = s.crits })
	stop(player, "")
end

function M.hit(player, vein, point, ct) -- [MiningJuice] ct = when the player struck, by the server clock as they saw it
	local s = sessions[player]
	local A = C.Mining.Active
	local J = A.Juice
	if not (s and s.mode == "active" and s.vein == vein) then return end
	if typeof(point) ~= "Vector3" then return end
	local t = os.clock()
	if t - s.lastHit < A.ClickInterval then return end -- rate limit
	local root = rootOf(player)
	if not root or distToVein(root, vein) > C.Mining.Range + 1.5 then stop(player, "Too far from the vein.") return end
	local rock = vein.PrimaryPart
	local lp = rock.CFrame:PointToObjectSpace(point)
	local h = rock.Size / 2 + Vector3.new(2.5, 2.5, 2.5) -- strikes aimed along the click ray land just off the surface
	if math.abs(lp.X) > h.X or math.abs(lp.Y) > h.Y or math.abs(lp.Z) > h.Z then return end -- not on this rock
	local oreId = vein:GetAttribute("Ore")
	local best = S.findPickaxe(player, oreId)
	if not best then stop(player, "Your pickaxe needs repair.") return end
	s.lastHit, s.lastAct = t, t
	-- when the strike happened: the player's own time, trusted only near their usual delay and inside the lag window
	local st = now()
	local times
	if type(ct) == "number" and ct == ct then
		local delay = st - ct
		if delay >= -0.05 and delay <= A.LagWindow then
			if not s.lag then s.lag = math.max(0, delay) end
			if math.abs(delay - s.lag) > J.LagJitter then delay = s.lag + math.clamp(delay - s.lag, -J.LagJitter, J.LagJitter) end
			s.lag = s.lag * 0.8 + math.max(0, delay) * 0.2
			times = { st - delay }
		end
	end
	if not times then -- an older client: the spot test over the whole lag window, never a perfect
		times = {}
		for k = 0, 7 do table.insert(times, st - A.LagWindow * k / 7) end
	end
	local onSpot, spotHit, at = false, nil, st
	for _, spot in ipairs({ s.spot, s.prevSpot }) do
		if spot and not onSpot then
			for _, tt in ipairs(times) do
				if tt >= spot.t0 - 0.05 and (not spot.until_ or tt <= spot.until_) then
					local sp = D.spotAt(spot, tt)
					if (lp - sp).Magnitude <= spot.r + A.Tolerance then onSpot, spotHit, at = true, spot, tt break end
				end
			end
		end
	end
	local power = best.pick.power
	local dmg
	local perfect, crit = false, false
	if onSpot then
		perfect = #times == 1 and D.ringOff(spotHit, at) <= J.Perfect
		crit = s.rng:NextNumber() < D.critChance(S.level(player, "Mining"), D.heatOf(s.combo))
		dmg = power * A.SpotDamage * D.comboMult(s.combo)
		if perfect then dmg *= J.PerfectMult s.perfects += 1 end
		if crit then dmg *= J.CritMult s.crits += 1 end
		s.combo += perfect and J.PerfectCombo or 1
		s.best = math.max(s.best, s.combo)
	else
		dmg = power * A.WeakDamage
		s.combo = 0
	end
	s.lastPerfect = perfect
	s.v.hp = math.max(0, s.v.hp - dmg)
	local dur = S.wear(best.slot, best.def, A.DurPerClick)
	local char = player.Character
	swing(char, point)
	S.fire(player, "SpotHit", vein, onSpot, s.combo, dmg, s.v.hp, s.v.maxHp, dur, stageOf(1 - s.v.hp / s.v.maxHp),
		{ perfect = perfect, crit = crit, heat = D.heatOf(s.combo), at = point })
	if s.v.hp <= 0 then
		breakActive(player, s)
		return
	end
	if onSpot then
		-- the old spot stays valid for the lag window so a late strike still counts
		local old = s.spot
		old.until_ = st + 0.05
		newSpot(s)
		s.prevSpot = old
	end
	if dur <= 0 then stop(player, "Your pickaxe needs repair.") end
end

---------------------------------------------------------------------------
-- Entry points
---------------------------------------------------------------------------
function M.start(player, vein)
	local cur = sessions[player]
	if cur and cur.vein == vein then return end
	if cur then stop(player, "") end
	local best, msg = check(player, vein)
	if not best then
		if msg and msg ~= "" then S.notify(player, msg) end
		S.fire(player, "MineEnd", msg)
		return
	end
	if vein:GetAttribute("Mode") == "active" then
		startActive(player, vein, best)
	else
		local s = { player = player, vein = vein, mode = "static", alive = true, rng = Random.new(), ores = 0 }
		sessions[player] = s
		S.fire(player, "MineStart", vein, "static")
		task.spawn(runStatic, player, s)
	end
end

function M.session(player) return sessions[player] end

-- what a player sees on every vein when they join (depleted ones)
function M.snapshot(player)
	local out = {}
	local p = progress[player.UserId]
	if not p then return out end
	for id, v in pairs(p) do
		if v.untilT and v.untilT > now() then
			local vein = W.veins[id]
			if vein then table.insert(out, { vein, v.untilT - now() }) end
		end
	end
	return out
end

-- hazard zones (volcanic heat near obsidian)
task.spawn(function()
	while true do
		task.wait(1)
		if W and #W.hazards > 0 then
			for _, p in ipairs(Players:GetPlayers()) do
				local root, hum = rootOf(p)
				if root then
					for _, hz in ipairs(W.hazards) do
						if (root.Position - hz.pos).Magnitude < hz.radius then
							hum:TakeDamage(hz.dps)
							if (p:GetAttribute("HazardNoticeAt") or 0) < os.time() - 20 then
								p:SetAttribute("HazardNoticeAt", os.time())
								S.notify(p, hz.label .. ": you are burning slowly here.")
							end
							break
						end
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	if sessions[p] then sessions[p].alive = false end
	sessions[p] = nil
end)

-- cave doors
function M.enterCave(player, siteId)
	local cave = W.caves[siteId]
	local root, hum, char = rootOf(player)
	if not (cave and root) then return end
	if cave.minLevel and S.level(player, "Mining") < cave.minLevel then
		S.notify(player, ("You need Mining %d to find your way in here."):format(cave.minLevel))
		return
	end
	if player:GetAttribute("CaveMoving") then return end
	player:SetAttribute("CaveMoving", true)
	if hum.SeatPart then hum.Sit = false task.wait(0.1) end
	stop(player, "")
	S.fire(player, "CaveFade", cave.name)
	task.wait(0.45)
	if char.Parent then
		player:SetAttribute("InCave", siteId) -- before the move, so the client never treats the cave as open sea
		char:PivotTo(cave.inside)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	player:SetAttribute("CaveMoving", nil)
end
function M.leaveCave(player, siteId)
	local cave = W.caves[siteId]
	local root, _, char = rootOf(player)
	if not (cave and root) then return end
	if player:GetAttribute("CaveMoving") then return end
	player:SetAttribute("CaveMoving", true)
	stop(player, "")
	S.fire(player, "CaveFade", "")
	task.wait(0.45)
	if char.Parent then
		char:PivotTo(cave.entrance)
		root.AssemblyLinearVelocity = Vector3.zero
		player:SetAttribute("InCave", nil)
	end
	player:SetAttribute("CaveMoving", nil)
end

-- test hooks (CraftDebug only)
function M._session(player) return sessions[player] end
function M._newSpot(player) local s = sessions[player] if s and s.mode == "active" then newSpot(s) return s.spot end end

return M
