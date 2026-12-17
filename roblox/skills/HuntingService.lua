-- Elysium: Ringbearers — Hunting: creatures, kill credit, corpses and skinning (server)
-- Put this ModuleScript in ServerScriptService, named "HuntingService".
--
-- Creatures spawn in zones around map markers (SkillConfig.Zones) while a
-- player is near, by day, by night or only on a full moon (WorldTime). They
-- are CombatServer fighters (registered through ServerStorage.CombatNPC), so
-- every weapon and spell hits them and the damage ledger in SkillService
-- records who did what.
--
-- Kill: everyone who dealt >= KillShare of the creature's max HP gets the
-- creature's Hunting XP and their own skin of the corpse.
-- Corpse: lasts CorpseSeconds. Owners skin it alone for OwnerSeconds, then
-- PublicSkins more skins are open to anyone who has not skinned it.
-- Skinning: needs a skinning knife (Smithing) and the creature's hunting
-- level; 2-4 s, interrupted by moving, being hit or attacking. Gives Hunting
-- XP (kill XP x SkinXPShare) and a loot roll from SkillConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local H = {}
local S -- SkillService
local D, K, HK
local rng = Random.new()

local folder -- workspace.Creatures
local creatures = {} -- [model] = { id, def, zone, home, f-state, target, ... }
local corpses = {} -- [model] = corpse state
local zones = {} -- resolved zones
local sessions = {} -- [player] = skinning session

---------------------------------------------------------------------------
-- World queries
---------------------------------------------------------------------------
local map = workspace:FindFirstChild("ElysiumMap")
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
do
	local list = {}
	if map then
		for _, n in ipairs({ "Ground", "Terrain", "Roads", "Landmarks", "Fields" }) do
			local f = map:FindFirstChild(n)
			if f then table.insert(list, f) end
		end
	end
	table.insert(list, workspace.Terrain)
	local base = workspace:FindFirstChild("Baseplate")
	if base then table.insert(list, base) end
	ground.FilterDescendantsInstances = list
end

local function anchorPos(name)
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then return nil end
	return m:IsA("BasePart") and m.Position or m:GetPivot().Position
end

local function dropTo(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), ground)
	if not hit then return nil end
	if hit.Material == Enum.Material.Water then return nil end
	local water = map and map:FindFirstChild("Water")
	if water and hit.Instance:IsDescendantOf(water) then return nil end
	if hit.Normal.Y < 0.75 then return nil end -- too steep
	return hit.Position
end

local function worldState()
	local wt = ReplicatedStorage:FindFirstChild("WorldTime")
	if wt then
		local ok, WT = pcall(require, wt)
		if ok and WT and WT.state then
			local ok2, st = pcall(WT.state)
			if ok2 and st then return st.isDay, st.fullMoon and not st.isDay end
		end
	end
	local t = Lighting.ClockTime
	return t >= 6 and t < 18, false
end

local function activeNow(rule, isDay, fullMoonNight)
	if rule == "day" then return isDay end
	if rule == "night" then return not isDay end
	if rule == "fullmoon" then return fullMoonNight end
	return true
end

local function playerRoots()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then table.insert(out, { player = p, root = root, char = char }) end
	end
	return out
end

---------------------------------------------------------------------------
-- Combat link
---------------------------------------------------------------------------
local npcHook
local function combat(...)
	npcHook = npcHook or ServerStorage:FindFirstChild("CombatNPC")
	if not npcHook then return nil end
	local ok, res = pcall(npcHook.Invoke, npcHook, ...)
	if not ok then warn("HuntingService: CombatNPC " .. tostring((...)) .. " failed: " .. tostring(res)) return nil end
	return res
end

local function creatureWeapon(def)
	local a = def.attack
	if not a then
		-- passive animals still need a weapon table; they never swing it
		a = { Damage = 0, Windup = 1, Recovery = 1, Range = 0, Cone = 1, Poise = 0, Knockback = 0, Lift = 0, Stun = 0 }
	end
	return {
		Chain = 3, Creature = true,
		Light = { Windup = a.Windup, Recovery = a.Recovery, Damage = a.Damage, Poise = a.Poise, Range = a.Range, Cone = a.Cone, Cost = 0,
			HyperArmor = (def.level or 1) >= 30, Anim = {} },
		Finisher = { Windup = a.Windup * 1.2, Recovery = a.Recovery * 1.3, Knockback = a.Knockback or 20, Lift = a.Lift or 6, Stun = a.Stun or 0.4, Poise = (a.Poise or 10) * 1.4 },
	}
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------
local function pickCreature(zone, isDay, fullMoon)
	local total, list = 0, {}
	for id, w in pairs(zone.weights) do
		local def = K.Creatures[id]
		if def and activeNow(def.active, isDay, fullMoon) then
			total += w
			table.insert(list, { id, w })
		end
	end
	if total <= 0 then return nil end
	local r = rng:NextNumber() * total
	for _, e in ipairs(list) do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return list[#list][1]
end

function H.spawn(id, position, zone)
	local def = K.Creatures[id]
	if not def then return nil end
	local model = MODELS.build(id, def)
	model:PivotTo(CFrame.new(position + Vector3.new(0, 4, 0)) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
	model.Parent = folder
	pcall(function() model.PrimaryPart:SetNetworkOwner(nil) end)
	local ok = combat("register", model, { creature = id, weapon = creatureWeapon(def), walkSpeed = def.speed })
	if not ok then
		warn("HuntingService: CombatNPC is missing; " .. id .. " spawned without combat")
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local st = { id = id, def = def, zone = zone, home = position, model = model, hum = hum, root = model.PrimaryPart,
		nextWander = 0, fleeUntil = 0, target = nil, lastHurtBy = nil, born = os.clock() }
	creatures[model] = st
	if zone then zone.alive += 1 end
	hum.Died:Connect(function() H.onDeath(st) end)
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			if creatures[model] then
				creatures[model] = nil
				if zone then zone.alive -= 1 end
			end
		end
	end)
	return model
end

local function despawn(st)
	if creatures[st.model] then
		creatures[st.model] = nil
		if st.zone then st.zone.alive -= 1 end
	end
	st.model:Destroy()
end

local function tickZones()
	local isDay, fullMoon = worldState()
	local roots = playerRoots()
	local t = os.clock()
	for _, z in ipairs(zones) do
		local near = false
		for _, r in ipairs(roots) do
			local d = r.root.Position - z.center
			if Vector2.new(d.X, d.Z).Magnitude < z.ring[2] + HK.ActiveRadius then near = true break end
		end
		if near then
			z.lastNear = t
			if z.alive < z.cap and t >= z.nextSpawn then
				local id = pickCreature(z, isDay, fullMoon)
				if id then
					for _ = 1, 8 do
						local a = rng:NextNumber() * math.pi * 2
						local rad = z.ring[1] + rng:NextNumber() * (z.ring[2] - z.ring[1])
						local pos = dropTo(z.center.X + math.cos(a) * rad, z.center.Z + math.sin(a) * rad)
						if pos then
							H.spawn(id, pos, z)
							break
						end
					end
				end
				z.nextSpawn = t + rng:NextNumber(HK.RespawnSeconds[1], HK.RespawnSeconds[2]) / math.max(1, z.cap - z.alive)
			end
		elseif z.lastNear and t - z.lastNear > HK.DespawnIdle then
			z.lastNear = nil
			for _, st in pairs(creatures) do
				if st.zone == z then despawn(st) end
			end
		end
	end
	-- creatures out of their hours slip away when nobody is close
	for _, st in pairs(creatures) do
		if st.zone and not activeNow(st.def.active, isDay, fullMoon) and st.hum.Health > 0 then
			local close = false
			for _, r in ipairs(roots) do
				if (r.root.Position - st.root.Position).Magnitude < 120 then close = true break end
			end
			if not close then despawn(st) end
		end
	end
end

---------------------------------------------------------------------------
-- Behaviour
---------------------------------------------------------------------------
local function nearestPlayer(pos, radius)
	local best, bd
	for _, r in ipairs(playerRoots()) do
		local d = (r.root.Position - pos).Magnitude
		if d < radius and (not bd or d < bd) then best, bd = r, d end
	end
	return best, bd
end

local function stepCreature(st, t)
	local hum, root, def = st.hum, st.root, st.def
	if not (hum and root and root.Parent) or hum.Health <= 0 then return end
	local cstate = st.model:GetAttribute("CombatState")
	if cstate == "stunned" or cstate == "downed" or cstate == "windup" or cstate == "recovery" then return end
	local pos = root.Position
	local fromHome = (pos - st.home) * Vector3.new(1, 0, 1)

	if def.behaviour == "flee" then
		local near, d = nearestPlayer(pos, 20)
		if near or t < st.fleeUntil then
			local from = (near and near.root.Position) or st.fleeFrom or pos
			if near then st.fleeFrom = near.root.Position end
			if near and d < 20 then st.fleeUntil = math.max(st.fleeUntil, t + 3) end
			local away = (pos - from) * Vector3.new(1, 0, 1)
			if away.Magnitude < 0.1 then away = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) end
			hum.WalkSpeed = def.speed
			hum:MoveTo(pos + away.Unit * 24)
			return
		end
	else
		-- defend: only the last attacker; hostile: anyone in aggro range
		local target = st.target
		if target and not (target.root.Parent and target.char.Parent) then target = nil end
		if def.behaviour == "hostile" and not target then
			local near = nearestPlayer(pos, def.aggro or 40)
			if near then target = near end
		end
		if target then
			local dist = (target.root.Position - pos).Magnitude
			if dist > HK.Aggro.Leash or fromHome.Magnitude > HK.Aggro.Leash * 1.6 then
				st.target = nil
				hum:MoveTo(st.home)
				return
			end
			st.target = target
			hum.WalkSpeed = def.speed
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
			if dist > reach then
				hum:MoveTo(target.root.Position)
			else
				hum:MoveTo(pos)
				local look = Vector3.new(target.root.Position.X, pos.Y, target.root.Position.Z)
				if (look - pos).Magnitude > 0.1 then root.CFrame = CFrame.lookAt(pos, look) end
				if def.attack and cstate == "idle" and t >= (st.nextAttack or 0) then
					st.nextAttack = t + (def.attack.Windup + def.attack.Recovery) + rng:NextNumber(0.3, 0.9)
					task.spawn(combat, "attack", st.model, "Light")
				end
			end
			return
		end
	end
	-- wander near home
	if t >= st.nextWander then
		st.nextWander = t + rng:NextNumber(5, 11)
		hum.WalkSpeed = def.speed * 0.35
		local a = rng:NextNumber() * math.pi * 2
		local goal = st.home + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(6, 28)
		hum:MoveTo(goal)
	end
end

-- a creature hurt by a player: prey bolts, defenders turn on the attacker
local function onHurt(target, attacker)
	local st = creatures[target.char]
	if not st then return end
	local r = attacker.char and attacker.char:FindFirstChild("HumanoidRootPart")
	if st.def.behaviour == "flee" then
		st.fleeUntil = os.clock() + 5
		st.fleeFrom = r and r.Position
	elseif r then
		st.target = { player = attacker.player, root = r, char = attacker.char }
	end
end

---------------------------------------------------------------------------
-- Death, corpses, kill credit
---------------------------------------------------------------------------
local function ownersOf(model, def)
	local l = S.ledger(model)
	local owners = {}
	if not l then return owners, l end
	for player, dealt in pairs(l.dealt) do
		if player.Parent and dealt >= HK.KillShare * l.maxHp - 1e-6 then owners[player] = true end
	end
	return owners, l
end
H.ownersOf = ownersOf

function H.onDeath(st)
	local model, def = st.model, st.def
	if corpses[model] then return end
	local owners, l = ownersOf(model, def)
	local scorched = false
	if HK.Scorch.Enabled and l and l.last and l.last.fire and l.last.killed and l.last.overkill >= HK.Scorch.OverkillShare * l.maxHp then
		scorched = true
	end
	for player in pairs(owners) do
		S.addXP(player, "Hunting", def.xp, "kill")
		S.fire(player, "Kill", def.name, def.xp)
	end
	-- the corpse: still, on its side, with a skinning prompt
	creatures[model] = nil
	if st.zone then st.zone.alive -= 1 end
	local root = model.PrimaryPart
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
		end
	end
	if root then
		local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0), ground)
		local y = hit and hit.Position.Y or root.Position.Y
		local cf = CFrame.new(root.Position.X, y + root.Size.X * 0.5, root.Position.Z) * (root.CFrame - root.Position) * CFrame.Angles(0, 0, math.pi / 2)
		model:PivotTo(cf)
	end
	model:SetAttribute("Corpse", true)
	model:SetAttribute("Scorched", scorched or nil)
	local c = { model = model, def = def, id = st.id, owners = owners, skinned = {}, publicLeft = HK.PublicSkins, t0 = os.clock(), scorched = scorched }
	if next(owners) == nil then c.t0 = os.clock() - HK.OwnerSeconds end -- nobody earned it: open at once
	corpses[model] = c
	local list = {}
	for p in pairs(owners) do table.insert(list, p.Name) end
	model:SetAttribute("Owners", table.concat(list, ","))
	model:SetAttribute("OpenAt", workspace:GetServerTimeNow() + math.max(0, HK.OwnerSeconds - (os.clock() - c.t0)))
	if root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SkinPrompt"
		prompt.ActionText = "Skin"
		prompt.ObjectText = def.name .. (scorched and " (scorched)" or "")
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = HK.SkinRange
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = root
		prompt.Triggered:Connect(function(player) H.startSkin(player, model) end)
	end
	task.delay(HK.CorpseSeconds, function()
		corpses[model] = nil
		if model.Parent then model:Destroy() end
	end)
end

---------------------------------------------------------------------------
-- Skinning
---------------------------------------------------------------------------
local function bestKnife(player)
	local c = S.current(player)
	if not (c and c.inv) then return nil end
	local best
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local k = def and D.knifeOf(def)
			if k and (not best or k.tier > best.tier) then best = k end
		end
	end
	return best
end
H.bestKnife = bestKnife

-- the loot of one skin: { [itemId] = n }
function H.roll(creatureId, huntLevel, knife, scorched, r)
	r = r or rng
	local def = K.Creatures[creatureId]
	local out = {}
	local function add(id, n)
		if n > 0 then out[id] = (out[id] or 0) + n end
	end
	local extraPool, extraW = {}, 0
	for _, e in ipairs(def.loot or {}) do
		local id, lo, hi, chance = e[1], e[2], e[3], e[4]
		if r:NextNumber() < chance then add(id, r:NextInteger(math.max(lo, 1), math.max(hi, 1))) end
		if not (def.hide and def.hide[id]) then
			table.insert(extraPool, { id, chance })
			extraW += chance
		end
	end
	-- extra parts from Hunting level and the knife
	local yb = D.bonus("Hunting", "Yield", huntLevel)
	local extra = (knife and knife.yield or 0) + math.floor(yb + r:NextNumber())
	for _ = 1, extra do
		if extraW <= 0 then break end
		local x = r:NextNumber() * extraW
		for _, e in ipairs(extraPool) do
			x -= e[2]
			if x <= 0 then add(e[1], 1) break end
		end
	end
	-- rare parts
	local rb = D.bonus("Hunting", "Rare", huntLevel)
	for _, e in ipairs(def.rare or {}) do
		if r:NextNumber() < e[2] * (1 + rb) * (knife and knife.rare or 1) then add(e[1], 1) end
	end
	-- a scorched hide
	if scorched and def.hide then
		for id in pairs(def.hide) do
			if out[id] then
				add("ScorchedHide", out[id])
				out[id] = nil
			end
		end
	end
	return out
end

local function fits(player, adds)
	local c = S.current(player)
	if not (c and c.inv) then return false end
	local free = 0
	for _, s in ipairs(c.inv.bag) do if not s then free += 1 end end
	for id, n in pairs(adds) do
		local def = DEF[id]
		if not def then return false end
		local room = 0
		for _, list in ipairs({ c.inv.bar, c.inv.bag }) do
			for _, s in ipairs(list) do
				if s and s.id == id then room += math.max(0, (def.stack or 1) - s.count) end
			end
		end
		free -= math.ceil(math.max(0, n - room) / (def.stack or 1))
	end
	return free >= 0
end

local function give(player, id, n)
	local hook = ServerStorage:FindFirstChild("GiveItem")
	if not hook then return n end
	local ok, left = pcall(hook.Invoke, hook, player, id, n)
	return ok and (left or 0) or n
end

local function endSession(player, why)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	local char = player.Character
	if char then char:SetAttribute("Skinning", nil) end
	if why then S.fire(player, "SkinEnd", why) end
end

-- ok, reason
function H.canSkin(player, model)
	local c = corpses[model]
	if not c then return false, "There is nothing left to skin." end
	if c.skinned[player] then return false, "You have already skinned this." end
	local open = os.clock() - c.t0 >= HK.OwnerSeconds
	if not c.owners[player] then
		if not open then
			return false, ("Another hunter's kill. Open to all in %d s."):format(math.ceil(HK.OwnerSeconds - (os.clock() - c.t0)))
		end
		if c.publicLeft <= 0 then return false, "Someone else has already taken what was left." end
	end
	local lvl = S.level(player, "Hunting")
	if lvl < c.def.huntLvl then return false, ("Needs Hunting level %d to skin a %s."):format(c.def.huntLvl, c.def.name:lower()) end
	local knife = bestKnife(player)
	if not knife then return false, "You need a skinning knife (forged at an anvil)." end
	return true, nil, knife, not c.owners[player]
end

function H.startSkin(player, model)
	if sessions[player] then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0 and model.PrimaryPart) then return false end
	if (root.Position - model.PrimaryPart.Position).Magnitude > HK.SkinRange + 2 then return false end
	if char:GetAttribute("CombatState") and char:GetAttribute("CombatState") ~= "idle" then
		S.notify(player, "You can't skin in the middle of a fight.")
		return false
	end
	local ok, why, knife, public = H.canSkin(player, model)
	if not ok then
		S.notify(player, why)
		return false
	end
	local c = corpses[model]
	local lvl = S.level(player, "Hunting")
	local loot = H.roll(c.id, lvl, knife, c.scorched)
	if not fits(player, loot) then
		S.notify(player, "Your pack is too full to skin this.")
		return false
	end
	local dur = D.skinSeconds(knife.tier)
	local s = { model = model, start = root.Position, hp = hum.Health, t0 = os.clock(), dur = dur, loot = loot, public = public }
	sessions[player] = s
	char:SetAttribute("Skinning", workspace:GetServerTimeNow() + dur)
	S.fire(player, "SkinStart", dur, c.def.name)
	task.spawn(function()
		while sessions[player] == s do
			task.wait(0.1)
			if sessions[player] ~= s then return end
			local cc = corpses[model]
			local alive = char.Parent and hum.Health > 0
			if not (cc and model.Parent and alive) then return endSession(player, "cancel") end
			if (root.Position - s.start).Magnitude > HK.SkinMove then return endSession(player, "moved") end
			if hum.Health < s.hp - 0.01 then return endSession(player, "hit") end
			s.hp = math.max(s.hp, hum.Health)
			local cs = char:GetAttribute("CombatState")
			if cs and cs ~= "idle" then return endSession(player, "cancel") end
			if os.clock() - s.t0 >= s.dur then
				-- done: rights may have changed while skinning (another public skin)
				if cc.skinned[player] or (s.public and cc.publicLeft <= 0) then return endSession(player, "taken") end
				cc.skinned[player] = true
				if s.public then cc.publicLeft -= 1 end
				local got = {}
				for id, n in pairs(s.loot) do
					local left = give(player, id, n)
					if n - left > 0 then table.insert(got, { id = id, n = n - left }) end
				end
				S.addXP(player, "Hunting", cc.def.xp * HK.SkinXPShare, "skin")
				endSession(player, nil)
				S.fire(player, "SkinDone", got, cc.def.xp * HK.SkinXPShare)
				return
			end
		end
	end)
	return true
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
function H.zones() return zones end
function H.creatures() return creatures end
function H.corpses() return corpses end

function H.init(service)
	S = service
	D, K = S.D, S.K
	HK = K.Hunting
	folder = workspace:FindFirstChild("Creatures") or Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = workspace
	local report = {}
	for _, z in ipairs(K.Zones) do
		local p = anchorPos(z.anchor)
		if p then
			table.insert(zones, { id = z.id, anchor = z.anchor, center = p, ring = z.ring, cap = z.cap, weights = z.weights,
				biome = z.biome, alive = 0, nextSpawn = 0 })
		else
			table.insert(report, "zone " .. z.id .. ": marker '" .. z.anchor .. "' not found, skipped")
		end
	end
	if #zones == 0 then
		-- no map markers (a bare test place): one mixed zone around the spawn
		local sp = workspace:FindFirstChild("HearthholmSpawn", true) or workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		local c = sp and sp.Position or Vector3.zero
		table.insert(zones, { id = "TestMeadow", anchor = "spawn", center = c, ring = { 60, 160 }, cap = 6,
			weights = { Hare = 3, Grouse = 2, Deer = 2, Boar = 1, Wolf = 1 }, biome = "test", alive = 0, nextSpawn = 0 })
		table.insert(report, "no zone markers found: made TestMeadow around the spawn")
	end
	S.onCreatureDamaged(function(target, attacker) onHurt(target, attacker) end)
	task.spawn(function()
		while true do
			local ok, err = pcall(tickZones)
			if not ok then warn("HuntingService: zone tick failed: " .. tostring(err)) end
			task.wait(HK.TickSeconds)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(HK.Aggro.Check)
			local t = os.clock()
			for _, st in pairs(creatures) do
				local ok, err = pcall(stepCreature, st, t)
				if not ok then warn("HuntingService: creature step failed: " .. tostring(err)) end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) sessions[p] = nil end)
	return report
end

return H
