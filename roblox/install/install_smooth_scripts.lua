-- Edit mode, command bar. Replaces two scripts, only where the place still holds the version this was made from.
-- One undo step. The old sources are kept in ServerStorage.SmoothBackup.
local JOBS = {
	{ "ServerScriptService/CityGates", [===[
--!strict
-- Elysium: city gates v2 (Script in ServerScriptService).
--
-- The major cities are not in the overworld. The overworld holds a shell of each one (walls,
-- barbicans, rooftops), and the detailed city waits in ServerStorage.CityInstances. Each gate's
-- barbican courtyard exists twice, identically: once in the overworld and once in the city's own
-- space. Crossing the trigger in the dark outer gate arch moves you to the same spot, facing the
-- same way, in the city's copy, so the hop cannot be seen: no fade, no loading screen.
--
-- v2 (map remake, 2026-12):
--   * Prefetch: a city starts loading when anyone comes within CONFIG.prefetch studs of one of its
--     gates, so it is normally ready before they reach the arch. If it is not ready yet, the
--     player still crosses; only the inner gate stays shut until it is.
--   * Mounted: a rider goes through on their horse. The whole horse is moved, the rider stays in
--     the saddle. A horse touching the trigger counts as its rider touching it.
--   * Any number of players: each player crosses on their own the moment they reach the arch; the
--     city copy is shared, so groups arrive together and nobody waits on anybody.
--   * Same relative transfer on the way out, and a player must step clear of a trigger before it
--     can fire for them again, so nobody bounces back and forth.
--
-- Map parts this script reads (the barbican pair must match: trigger and Arrive at the same
-- place in their own copy of the courtyard, with the same orientation):
--   tag CityGateEntry  overworld trigger across the courtyard (outer gate open), attributes City, Gate
--   tag CityGateExit   trigger at the same spot of the city's copy, attributes City, Gate, Twin = true
--                      (ReturnPos/ReturnLook kept as a fallback for old maps)
--   Workspace.ElysiumMap.CityGatehouses.<City>.<Gate>.Arrive / .Inner  (invisible parts)
--   ServerStorage.CityInstances.<City>  (a Model; its PointsOfInterest folder holds markers)

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CONFIG = {
	prefetch = 450, -- studs from a gate at which its city starts loading
	keepNear = 700, -- a city is not unloaded while anyone is this close to one of its gates
	unloadAfter = 180, -- seconds a city may stand empty (and nobody near) before it is removed
	rearm = 18, -- studs a player must move away from a trigger before it can fire for them again
	settle = 0.35, -- seconds the moved character/horse is held anchored so physics cannot fling it (fallback only)
	prestream = 160, -- [ElysiumBugfix] studs from a trigger at which the far courtyard is streamed to that player
	restream = 8, -- seconds before the same far courtyard is streamed again for the same player
	hopWait = 1.5, -- seconds the server waits for the client to move itself before moving it the old way
	partsPerStep = 600, -- parts copied per frame while loading a city
}

local remote = ReplicatedStorage:FindFirstChild("CityGateEvent") :: RemoteEvent?
if not remote then
	local r = Instance.new("RemoteEvent")
	r.Name = "CityGateEvent"
	r.Parent = ReplicatedStorage
	remote = r
end
local event = remote :: RemoteEvent

local store = ServerStorage:WaitForChild("CityInstances")
local mapRoot = workspace:WaitForChild("ElysiumMap")
local gatehouses = mapRoot:WaitForChild("CityGatehouses")
local live = workspace:FindFirstChild("LiveCities") or Instance.new("Folder")
live.Name = "LiveCities"
live.Parent = workspace

type CityState = { model: Model?, loading: boolean, ready: boolean, inside: { [Player]: boolean }, emptySince: number?, waiters: { Player } }
local cities: { [string]: CityState } = {}
local busy: { [Player]: boolean } = {}
local disarmed: { [Player]: { [BasePart]: boolean } } = {}
local where: { [Player]: string } = {}

local function cityState(name: string): CityState
	local s = cities[name]
	if not s then
		s = { model = nil, loading = false, ready = false, inside = {}, emptySince = nil, waiters = {} }
		cities[name] = s
	end
	return s
end

local function pointsOfInterest(name: string)
	local list = {}
	local src = store:FindFirstChild(name)
	local f = src and src:FindFirstChild("PointsOfInterest")
	if f then
		for _, p in ipairs(f:GetChildren()) do
			if p:IsA("BasePart") then
				table.insert(list, { name = p.Name, pos = p.Position, radius = p:GetAttribute("Radius") or 60, blurb = p:GetAttribute("Blurb") or "" })
			end
		end
	end
	return list
end

local function openFor(player: Player, city: string, gate: string)
	if player.Parent then
		event:FireClient(player, "open", city, gate, pointsOfInterest(city))
	end
end

-- copy the city in a few hundred parts per frame, so the server never stalls; anyone already
-- waiting behind an inner gate gets it opened the moment the copy is complete
local function loadCity(name: string)
	local s = cityState(name)
	if s.loading or (s.model and s.model.Parent) then
		return
	end
	local src = store:FindFirstChild(name)
	if not src then
		warn("[CityGates] no city instance named", name)
		return
	end
	s.loading, s.ready = true, false
	task.spawn(function()
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = live
		local budget = CONFIG.partsPerStep
		local function copy(child: Instance)
			local c = child:Clone()
			c.Parent = m
			budget -= 1 + #child:GetDescendants()
			if budget <= 0 then
				budget = CONFIG.partsPerStep
				task.wait()
			end
		end
		for _, child in ipairs(src:GetChildren()) do
			-- a district too big for one step goes in by its own children
			if #child:GetDescendants() > CONFIG.partsPerStep * 2 and (child:IsA("Model") or child:IsA("Folder")) then
				local holder = child:Clone()
				holder:ClearAllChildren()
				holder.Parent = m
				for _, g in ipairs(child:GetChildren()) do
					local c = g:Clone()
					c.Parent = holder
					budget -= 1 + #g:GetDescendants()
					if budget <= 0 then
						budget = CONFIG.partsPerStep
						task.wait()
					end
				end
			else
				copy(child)
			end
		end
		s.model, s.loading, s.ready = m, false, true
		local waiting = s.waiters
		s.waiters = {}
		for _, p in ipairs(waiting) do
			openFor(p, name, (p:GetAttribute("CityGate") :: string?) or "")
		end
	end)
end

local function gatePart(city: string, gate: string, child: string): BasePart?
	local c = gatehouses:FindFirstChild(city)
	local g = c and c:FindFirstChild(gate)
	local p = g and g:FindFirstChild(child)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

local function alive(player: Player): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 then
		return char, hrp, hum
	end
	return nil, nil, nil
end

-- the horse (or any mount) a player is riding: the model that holds the seat they sit in
local function mountOf(hum: Humanoid): Model?
	local seat = hum.SeatPart
	if not seat then
		return nil
	end
	local m = seat:FindFirstAncestorWhichIsA("Model")
	if m and m ~= hum.Parent and m:IsDescendantOf(workspace) then
		return m
	end
	return nil
end

-- who touched this: a character part, or any part of a horse somebody is riding
local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorWhichIsA("Model")
	while model do
		local p = Players:GetPlayerFromCharacter(model)
		if p then
			return p
		end
		local seat = model:FindFirstChild("Saddle Seat") or model:FindFirstChildWhichIsA("VehicleSeat") or model:FindFirstChildWhichIsA("Seat")
		if seat and seat:IsA("Seat") or seat and seat:IsA("VehicleSeat") then
			local occ = (seat :: any).Occupant :: Humanoid?
			if occ then
				return Players:GetPlayerFromCharacter(occ.Parent)
			end
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- the old move, done by the server: anchors for CONFIG.settle, so it shows as a short stop.
-- Only used when the client did not move itself in time.
local function serverMove(player: Player, from: CFrame, to: CFrame): boolean
	local char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	local mount = mountOf(hum)
	local mover: PVInstance = mount or char
	local root = (mount and (mount.PrimaryPart or mount:FindFirstChildWhichIsA("BasePart"))) or hrp
	local vel = root.AssemblyLinearVelocity
	local wasAnchored = (root :: BasePart).Anchored
	root.Anchored = true
	mover:PivotTo(to * from:ToObjectSpace(mover:GetPivot()))
	task.delay(CONFIG.settle, function()
		if root.Parent then
			root.Anchored = wasAnchored
			root.AssemblyLinearVelocity = (to.Rotation * from.Rotation:Inverse()) * vel
			if mount and root:CanSetNetworkOwnership() then
				root:SetNetworkOwner(player)
			end
		end
	end)
	return true
end

-- [ElysiumBugfix] seamless crossing: the player's client owns its character and horse, so it moves
-- them itself in one frame, keeps their speed and turns the camera with them: no stop, no drop,
-- no visible hop. The far courtyard is normally streamed already (see prestream below). The
-- server only checks that the move happened and falls back to moving them itself.
local function transfer(player: Player, from: CFrame, to: CFrame): boolean
	local char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	local delta = to * from:Inverse()
	pcall(function()
		player:RequestStreamAroundAsync(delta * hrp.Position, 1)
	end)
	char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	event:FireClient(player, "hop", delta)
	local deadline = os.clock() + CONFIG.hopWait
	while os.clock() < deadline do
		task.wait(0.1)
		local _, root = alive(player)
		if not root then
			return false
		end
		if (root.Position - to.Position).Magnitude < (root.Position - from.Position).Magnitude then
			return true
		end
	end
	return serverMove(player, from, to)
end

local function disarm(player: Player, trigger: BasePart)
	local d = disarmed[player]
	if not d then
		d = {}
		disarmed[player] = d
	end
	d[trigger] = true
end

local function counterpart(tag: string, city: string, gate: string): BasePart?
	for _, t in ipairs(CollectionService:GetTagged(tag)) do
		if t:IsA("BasePart") and t:IsDescendantOf(workspace) and t:GetAttribute("City") == city and t:GetAttribute("Gate") == gate then
			return t
		end
	end
	return nil
end

local function enter(player: Player, trigger: BasePart)
	local city = trigger:GetAttribute("City") :: string?
	local gate = trigger:GetAttribute("Gate") :: string?
	if not city or not gate then
		return
	end
	local arrive = gatePart(city, gate, "Arrive")
	if not arrive then
		warn("[CityGates] gatehouse missing for", city, gate)
		return
	end
	busy[player] = true
	loadCity(city) -- normally already loaded by the prefetch
	local s = cityState(city)
	-- count the player as inside from now on, so the city cannot unload under them
	s.inside[player] = true
	s.emptySince = nil
	where[player] = city
	player:SetAttribute("CityGate", gate)
	event:FireClient(player, "gatehouse", city, gate, s.ready)
	local exitTrigger = counterpart("CityGateExit", city, gate)
	-- v2 maps put the entry and exit triggers at the same spot of the twin courtyards, so the pair is
	-- the reference; older maps only have the Arrive marker, which still works (with a visible hop)
	if transfer(player, trigger.CFrame, exitTrigger and exitTrigger:GetAttribute("Twin") and exitTrigger.CFrame or arrive.CFrame) then
		if exitTrigger then
			disarm(player, exitTrigger) -- they arrive standing in the exit arch
		end
		if s.ready then
			openFor(player, city, gate)
		else
			table.insert(s.waiters, player)
		end
	else
		s.inside[player] = nil
		where[player] = nil
		event:FireClient(player, "abort", city)
	end
	busy[player] = nil
end

local function leave(player: Player, trigger: BasePart)
	local city = trigger:GetAttribute("City") :: string?
	local gate = trigger:GetAttribute("Gate") :: string?
	if not city then
		return
	end
	local entry = gate and counterpart("CityGateEntry", city, gate)
	local to: CFrame
	if entry then
		to = entry.CFrame
	else
		local pos = trigger:GetAttribute("ReturnPos") :: Vector3?
		if not pos then
			return
		end
		local look = (trigger:GetAttribute("ReturnLook") :: Vector3?) or Vector3.new(0, 0, 1)
		to = CFrame.lookAt(pos, pos + look)
	end
	busy[player] = true
	if transfer(player, trigger.CFrame, to) then
		if entry then
			disarm(player, entry)
		end
		cityState(city).inside[player] = nil
		where[player] = nil
		player:SetAttribute("CityGate", nil)
		event:FireClient(player, "left", city)
	end
	busy[player] = nil
end

local function hook(tag: string, fn: (Player, BasePart) -> ())
	local function connect(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		inst.CanTouch = true
		inst.Touched:Connect(function(hit)
			local player = playerFromHit(hit)
			if player and not busy[player] and not (disarmed[player] and disarmed[player][inst]) then
				busy[player] = true
				task.spawn(function()
					busy[player] = nil
					fn(player, inst)
				end)
			end
		end)
	end
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		connect(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(connect)
end
hook("CityGateEntry", enter)
hook("CityGateExit", leave)

-- a player who dies inside a city respawns in the overworld, so they are no longer in it
local function forget(player: Player)
	local city = where[player]
	if city then
		cityState(city).inside[player] = nil
		where[player] = nil
	end
	player:SetAttribute("CityGate", nil)
end
local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		if not busy[player] then
			forget(player)
			disarmed[player] = nil
			event:FireClient(player, "reset")
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end
Players.PlayerRemoving:Connect(function(player)
	forget(player)
	busy[player] = nil
	disarmed[player] = nil
end)

-- once a second: prefetch cities people are riding toward, re-arm triggers people have stepped
-- away from; every 15 s unload cities nobody is in or near
local entries: { [string]: { BasePart } } = {}
local function indexEntries()
	entries = {}
	for _, t in ipairs(CollectionService:GetTagged("CityGateEntry")) do
		local c = t:IsA("BasePart") and t:IsDescendantOf(workspace) and t:GetAttribute("City") :: string?
		if c then
			entries[c] = entries[c] or {}
			table.insert(entries[c], t :: BasePart)
		end
	end
end
indexEntries()
CollectionService:GetInstanceAddedSignal("CityGateEntry"):Connect(indexEntries)

local nearCity: { [string]: number } = {}

-- [ElysiumBugfix] stream the far courtyard to anyone walking up to a gate, so the crossing never
-- waits for it (entries lead into a loaded city, exits lead back to the overworld)
local streamed: { [Player]: { [BasePart]: number } } = {}
Players.PlayerRemoving:Connect(function(p)
	streamed[p] = nil
end)
local function prestreamAll(positions: { [Player]: Vector3 })
	local now = os.clock()
	for _, tag in ipairs({ "CityGateEntry", "CityGateExit" }) do
		for _, t in ipairs(CollectionService:GetTagged(tag)) do
			if t:IsA("BasePart") and t:IsDescendantOf(workspace) then
				for p, pos in pairs(positions) do
					if (pos - t.Position).Magnitude < CONFIG.prestream then
						local city, gate = t:GetAttribute("City") :: string?, t:GetAttribute("Gate") :: string?
						local other = city and gate and counterpart(tag == "CityGateEntry" and "CityGateExit" or "CityGateEntry", city, gate)
						local mine = streamed[p] or {}
						streamed[p] = mine
						if other and now - (mine[t] or -math.huge) > CONFIG.restream then
							mine[t] = now
							local target = other.Position
							task.spawn(function()
								pcall(function()
									p:RequestStreamAroundAsync(target, 5)
								end)
							end)
						end
					end
				end
			end
		end
	end
end
task.spawn(function()
	local tick = 0
	while true do
		task.wait(1)
		tick += 1
		local positions = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local _, hrp = alive(p)
			if hrp then
				positions[p] = hrp.Position
			end
		end
		for city, list in pairs(entries) do
			local best = math.huge
			for _, t in ipairs(list) do
				for _, pos in pairs(positions) do
					local d = (pos - t.Position).Magnitude
					if d < best then
						best = d
					end
				end
			end
			if best < CONFIG.keepNear then
				nearCity[city] = os.clock()
			end
			if best < CONFIG.prefetch then
				loadCity(city)
			end
		end
		prestreamAll(positions)
		for p, d in pairs(disarmed) do
			local pos = positions[p]
			for t in pairs(d) do
				if not t.Parent or not pos or (pos - t.Position).Magnitude > CONFIG.rearm + t.Size.Magnitude / 2 then
					d[t] = nil
				end
			end
		end
		if tick % 15 == 0 then
			for name, s in pairs(cities) do
				for p in pairs(s.inside) do
					local gone = not p.Parent or where[p] ~= name
					-- somebody moved out of the city some other way (an admin teleport, a respawn elsewhere):
					-- they no longer hold the city loaded, and their client gets the overworld light back
					if not gone and not busy[p] and s.model and positions[p] then
						local gate = p:GetAttribute("CityGate") :: string?
						local arrive = gate and gatePart(name, gate, "Arrive")
						if arrive and (positions[p] - arrive.Position).Magnitude > 4000 then
							gone = true
							where[p] = nil
							p:SetAttribute("CityGate", nil)
							event:FireClient(p, "reset")
						end
					end
					if gone then
						s.inside[p] = nil
					end
				end
				local near = nearCity[name] and os.clock() - nearCity[name] < 15
				if s.model and not s.loading and next(s.inside) == nil and not near then
					s.emptySince = s.emptySince or os.clock()
					if os.clock() - (s.emptySince :: number) > CONFIG.unloadAfter then
						s.model:Destroy()
						s.model, s.ready, s.emptySince = nil, false, nil
					end
				else
					s.emptySince = nil
				end
			end
		end
	end
end)
]===], [===[
--!strict
-- Elysium: city gates v2 (Script in ServerScriptService).
--
-- The major cities are not in the overworld. The overworld holds a shell of each one (walls,
-- barbicans, rooftops), and the detailed city waits in ServerStorage.CityInstances. Each gate's
-- barbican courtyard exists twice, identically: once in the overworld and once in the city's own
-- space. Crossing the trigger in the dark outer gate arch moves you to the same spot, facing the
-- same way, in the city's copy, so the hop cannot be seen: no fade, no loading screen.
--
-- v2 (map remake, 2026-12):
--   * Prefetch: a city starts loading when anyone comes within CONFIG.prefetch studs of one of its
--     gates, so it is normally ready before they reach the arch. If it is not ready yet, the
--     player still crosses; only the inner gate stays shut until it is.
--   * Mounted: a rider goes through on their horse. The whole horse is moved, the rider stays in
--     the saddle. A horse touching the trigger counts as its rider touching it.
--   * Any number of players: each player crosses on their own the moment they reach the arch; the
--     city copy is shared, so groups arrive together and nobody waits on anybody.
--   * Same relative transfer on the way out, and a player must step clear of a trigger before it
--     can fire for them again, so nobody bounces back and forth.
--
-- Map parts this script reads (the barbican pair must match: trigger and Arrive at the same
-- place in their own copy of the courtyard, with the same orientation):
--   tag CityGateEntry  overworld trigger across the courtyard (outer gate open), attributes City, Gate
--   tag CityGateExit   trigger at the same spot of the city's copy, attributes City, Gate, Twin = true
--                      (ReturnPos/ReturnLook kept as a fallback for old maps)
--   Workspace.ElysiumMap.CityGatehouses.<City>.<Gate>.Arrive / .Inner  (invisible parts)
--   ServerStorage.CityInstances.<City>  (a Model; its PointsOfInterest folder holds markers)

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CONFIG = {
	prefetch = 450, -- studs from a gate at which its city starts loading
	keepNear = 700, -- a city is not unloaded while anyone is this close to one of its gates
	unloadAfter = 180, -- seconds a city may stand empty (and nobody near) before it is removed
	rearm = 18, -- studs a player must move away from a trigger before it can fire for them again
	settle = 0.35, -- seconds the moved character/horse is held anchored so physics cannot fling it (fallback only)
	prestream = 160, -- [ElysiumBugfix] studs from a trigger at which the far courtyard is streamed to that player
	restream = 8, -- seconds before the same far courtyard is streamed again for the same player
	hopWait = 1.5, -- seconds the server waits for the client to move itself before moving it the old way
	partsPerStep = 600, -- parts copied per frame while loading a city
	partsPerUnload = 400, -- parts taken away per frame while unloading one
}

local remote = ReplicatedStorage:FindFirstChild("CityGateEvent") :: RemoteEvent?
if not remote then
	local r = Instance.new("RemoteEvent")
	r.Name = "CityGateEvent"
	r.Parent = ReplicatedStorage
	remote = r
end
local event = remote :: RemoteEvent

local store = ServerStorage:WaitForChild("CityInstances")
local mapRoot = workspace:WaitForChild("ElysiumMap")
local gatehouses = mapRoot:WaitForChild("CityGatehouses")
local live = workspace:FindFirstChild("LiveCities") or Instance.new("Folder")
live.Name = "LiveCities"
live.Parent = workspace

type CityState = { model: Model?, loading: boolean, ready: boolean, inside: { [Player]: boolean }, emptySince: number?, waiters: { Player } }
local cities: { [string]: CityState } = {}
local busy: { [Player]: boolean } = {}
local disarmed: { [Player]: { [BasePart]: boolean } } = {}
local where: { [Player]: string } = {}

local function cityState(name: string): CityState
	local s = cities[name]
	if not s then
		s = { model = nil, loading = false, ready = false, inside = {}, emptySince = nil, waiters = {} }
		cities[name] = s
	end
	return s
end

local function pointsOfInterest(name: string)
	local list = {}
	local src = store:FindFirstChild(name)
	local f = src and src:FindFirstChild("PointsOfInterest")
	if f then
		for _, p in ipairs(f:GetChildren()) do
			if p:IsA("BasePart") then
				table.insert(list, { name = p.Name, pos = p.Position, radius = p:GetAttribute("Radius") or 60, blurb = p:GetAttribute("Blurb") or "" })
			end
		end
	end
	return list
end

local function openFor(player: Player, city: string, gate: string)
	if player.Parent then
		event:FireClient(player, "open", city, gate, pointsOfInterest(city))
	end
end

-- copy the city in a few hundred parts per frame, so the server never stalls; anyone already
-- waiting behind an inner gate gets it opened the moment the copy is complete
local function loadCity(name: string)
	local s = cityState(name)
	if s.loading or (s.model and s.model.Parent) then
		return
	end
	local src = store:FindFirstChild(name)
	if not src then
		warn("[CityGates] no city instance named", name)
		return
	end
	s.loading, s.ready = true, false
	task.spawn(function()
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = live
		local budget = CONFIG.partsPerStep
		local function copy(child: Instance)
			local c = child:Clone()
			c.Parent = m
			budget -= 1 + #child:GetDescendants()
			if budget <= 0 then
				budget = CONFIG.partsPerStep
				task.wait()
			end
		end
		for _, child in ipairs(src:GetChildren()) do
			-- a district too big for one step goes in by its own children
			if #child:GetDescendants() > CONFIG.partsPerStep * 2 and (child:IsA("Model") or child:IsA("Folder")) then
				local holder = child:Clone()
				holder:ClearAllChildren()
				holder.Parent = m
				for _, g in ipairs(child:GetChildren()) do
					local c = g:Clone()
					c.Parent = holder
					budget -= 1 + #g:GetDescendants()
					if budget <= 0 then
						budget = CONFIG.partsPerStep
						task.wait()
					end
				end
			else
				copy(child)
			end
		end
		s.model, s.loading, s.ready = m, false, true
		local waiting = s.waiters
		s.waiters = {}
		for _, p in ipairs(waiting) do
			openFor(p, name, (p:GetAttribute("CityGate") :: string?) or "")
		end
	end)
end

-- take an empty city away in pieces: Vessina alone is 53,000 objects, and destroying them in one frame
-- stops the server for everyone. It counts as loading meanwhile, so nobody loads a second copy into it.
local function unloadCity(name: string)
	local s = cityState(name)
	local model = s.model
	if s.loading or not model then
		return
	end
	s.model, s.loading, s.ready, s.emptySince = nil, true, false, nil
	task.spawn(function()
		local budget = CONFIG.partsPerUnload
		local function take(inst: Instance)
			local size = 1 + #inst:GetDescendants()
			if size > CONFIG.partsPerUnload then
				for _, child in ipairs(inst:GetChildren()) do
					take(child)
				end
				size = 1
			end
			inst:Destroy()
			budget -= size
			if budget <= 0 then
				budget = CONFIG.partsPerUnload
				task.wait()
			end
		end
		take(model)
		s.loading = false
		if next(s.inside) or #s.waiters > 0 then
			loadCity(name) -- somebody came in while it was being taken away
		end
	end)
end

local function gatePart(city: string, gate: string, child: string): BasePart?
	local c = gatehouses:FindFirstChild(city)
	local g = c and c:FindFirstChild(gate)
	local p = g and g:FindFirstChild(child)
	if p and p:IsA("BasePart") then
		return p
	end
	return nil
end

local function alive(player: Player): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char and hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 then
		return char, hrp, hum
	end
	return nil, nil, nil
end

-- the horse (or any mount) a player is riding: the model that holds the seat they sit in
local function mountOf(hum: Humanoid): Model?
	local seat = hum.SeatPart
	if not seat then
		return nil
	end
	local m = seat:FindFirstAncestorWhichIsA("Model")
	if m and m ~= hum.Parent and m:IsDescendantOf(workspace) then
		return m
	end
	return nil
end

-- who touched this: a character part, or any part of a horse somebody is riding
local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorWhichIsA("Model")
	while model do
		local p = Players:GetPlayerFromCharacter(model)
		if p then
			return p
		end
		local seat = model:FindFirstChild("Saddle Seat") or model:FindFirstChildWhichIsA("VehicleSeat") or model:FindFirstChildWhichIsA("Seat")
		if seat and seat:IsA("Seat") or seat and seat:IsA("VehicleSeat") then
			local occ = (seat :: any).Occupant :: Humanoid?
			if occ then
				return Players:GetPlayerFromCharacter(occ.Parent)
			end
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- the old move, done by the server: anchors for CONFIG.settle, so it shows as a short stop.
-- Only used when the client did not move itself in time.
local function serverMove(player: Player, from: CFrame, to: CFrame): boolean
	local char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	local mount = mountOf(hum)
	local mover: PVInstance = mount or char
	local root = (mount and (mount.PrimaryPart or mount:FindFirstChildWhichIsA("BasePart"))) or hrp
	local vel = root.AssemblyLinearVelocity
	local wasAnchored = (root :: BasePart).Anchored
	root.Anchored = true
	mover:PivotTo(to * from:ToObjectSpace(mover:GetPivot()))
	task.delay(CONFIG.settle, function()
		if root.Parent then
			root.Anchored = wasAnchored
			root.AssemblyLinearVelocity = (to.Rotation * from.Rotation:Inverse()) * vel
			if mount and root:CanSetNetworkOwnership() then
				root:SetNetworkOwner(player)
			end
		end
	end)
	return true
end

-- [ElysiumBugfix] seamless crossing: the player's client owns its character and horse, so it moves
-- them itself in one frame, keeps their speed and turns the camera with them: no stop, no drop,
-- no visible hop. The far courtyard is normally streamed already (see prestream below). The
-- server only checks that the move happened and falls back to moving them itself.
local function transfer(player: Player, from: CFrame, to: CFrame): boolean
	local char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	local delta = to * from:Inverse()
	pcall(function()
		player:RequestStreamAroundAsync(delta * hrp.Position, 1)
	end)
	char, hrp, hum = alive(player)
	if not (char and hrp and hum) then
		return false
	end
	event:FireClient(player, "hop", delta)
	local deadline = os.clock() + CONFIG.hopWait
	while os.clock() < deadline do
		task.wait(0.1)
		local _, root = alive(player)
		if not root then
			return false
		end
		if (root.Position - to.Position).Magnitude < (root.Position - from.Position).Magnitude then
			return true
		end
	end
	return serverMove(player, from, to)
end

local function disarm(player: Player, trigger: BasePart)
	local d = disarmed[player]
	if not d then
		d = {}
		disarmed[player] = d
	end
	d[trigger] = true
end

local function counterpart(tag: string, city: string, gate: string): BasePart?
	for _, t in ipairs(CollectionService:GetTagged(tag)) do
		if t:IsA("BasePart") and t:IsDescendantOf(workspace) and t:GetAttribute("City") == city and t:GetAttribute("Gate") == gate then
			return t
		end
	end
	return nil
end

local function enter(player: Player, trigger: BasePart)
	local city = trigger:GetAttribute("City") :: string?
	local gate = trigger:GetAttribute("Gate") :: string?
	if not city or not gate then
		return
	end
	local arrive = gatePart(city, gate, "Arrive")
	if not arrive then
		warn("[CityGates] gatehouse missing for", city, gate)
		return
	end
	busy[player] = true
	loadCity(city) -- normally already loaded by the prefetch
	local s = cityState(city)
	-- count the player as inside from now on, so the city cannot unload under them
	s.inside[player] = true
	s.emptySince = nil
	where[player] = city
	player:SetAttribute("CityGate", gate)
	event:FireClient(player, "gatehouse", city, gate, s.ready)
	local exitTrigger = counterpart("CityGateExit", city, gate)
	-- v2 maps put the entry and exit triggers at the same spot of the twin courtyards, so the pair is
	-- the reference; older maps only have the Arrive marker, which still works (with a visible hop)
	if transfer(player, trigger.CFrame, exitTrigger and exitTrigger:GetAttribute("Twin") and exitTrigger.CFrame or arrive.CFrame) then
		if exitTrigger then
			disarm(player, exitTrigger) -- they arrive standing in the exit arch
		end
		if s.ready then
			openFor(player, city, gate)
		else
			table.insert(s.waiters, player)
		end
	else
		s.inside[player] = nil
		where[player] = nil
		event:FireClient(player, "abort", city)
	end
	busy[player] = nil
end

local function leave(player: Player, trigger: BasePart)
	local city = trigger:GetAttribute("City") :: string?
	local gate = trigger:GetAttribute("Gate") :: string?
	if not city then
		return
	end
	local entry = gate and counterpart("CityGateEntry", city, gate)
	local to: CFrame
	if entry then
		to = entry.CFrame
	else
		local pos = trigger:GetAttribute("ReturnPos") :: Vector3?
		if not pos then
			return
		end
		local look = (trigger:GetAttribute("ReturnLook") :: Vector3?) or Vector3.new(0, 0, 1)
		to = CFrame.lookAt(pos, pos + look)
	end
	busy[player] = true
	if transfer(player, trigger.CFrame, to) then
		if entry then
			disarm(player, entry)
		end
		cityState(city).inside[player] = nil
		where[player] = nil
		player:SetAttribute("CityGate", nil)
		event:FireClient(player, "left", city)
	end
	busy[player] = nil
end

local function hook(tag: string, fn: (Player, BasePart) -> ())
	local function connect(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		inst.CanTouch = true
		inst.Touched:Connect(function(hit)
			local player = playerFromHit(hit)
			if player and not busy[player] and not (disarmed[player] and disarmed[player][inst]) then
				busy[player] = true
				task.spawn(function()
					busy[player] = nil
					fn(player, inst)
				end)
			end
		end)
	end
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		connect(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(connect)
end
hook("CityGateEntry", enter)
hook("CityGateExit", leave)

-- a player who dies inside a city respawns in the overworld, so they are no longer in it
local function forget(player: Player)
	local city = where[player]
	if city then
		cityState(city).inside[player] = nil
		where[player] = nil
	end
	player:SetAttribute("CityGate", nil)
end
local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		if not busy[player] then
			forget(player)
			disarmed[player] = nil
			event:FireClient(player, "reset")
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end
Players.PlayerRemoving:Connect(function(player)
	forget(player)
	busy[player] = nil
	disarmed[player] = nil
end)

-- once a second: prefetch cities people are riding toward, re-arm triggers people have stepped
-- away from; every 15 s unload cities nobody is in or near
local entries: { [string]: { BasePart } } = {}
local function indexEntries()
	entries = {}
	for _, t in ipairs(CollectionService:GetTagged("CityGateEntry")) do
		local c = t:IsA("BasePart") and t:IsDescendantOf(workspace) and t:GetAttribute("City") :: string?
		if c then
			entries[c] = entries[c] or {}
			table.insert(entries[c], t :: BasePart)
		end
	end
end
indexEntries()
CollectionService:GetInstanceAddedSignal("CityGateEntry"):Connect(indexEntries)

local nearCity: { [string]: number } = {}

-- [ElysiumBugfix] stream the far courtyard to anyone walking up to a gate, so the crossing never
-- waits for it (entries lead into a loaded city, exits lead back to the overworld)
local streamed: { [Player]: { [BasePart]: number } } = {}
Players.PlayerRemoving:Connect(function(p)
	streamed[p] = nil
end)
local function prestreamAll(positions: { [Player]: Vector3 })
	local now = os.clock()
	for _, tag in ipairs({ "CityGateEntry", "CityGateExit" }) do
		for _, t in ipairs(CollectionService:GetTagged(tag)) do
			if t:IsA("BasePart") and t:IsDescendantOf(workspace) then
				for p, pos in pairs(positions) do
					if (pos - t.Position).Magnitude < CONFIG.prestream then
						local city, gate = t:GetAttribute("City") :: string?, t:GetAttribute("Gate") :: string?
						local other = city and gate and counterpart(tag == "CityGateEntry" and "CityGateExit" or "CityGateEntry", city, gate)
						local mine = streamed[p] or {}
						streamed[p] = mine
						if other and now - (mine[t] or -math.huge) > CONFIG.restream then
							mine[t] = now
							local target = other.Position
							task.spawn(function()
								pcall(function()
									p:RequestStreamAroundAsync(target, 5)
								end)
							end)
						end
					end
				end
			end
		end
	end
end
task.spawn(function()
	local tick = 0
	while true do
		task.wait(1)
		tick += 1
		local positions = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local _, hrp = alive(p)
			if hrp then
				positions[p] = hrp.Position
			end
		end
		for city, list in pairs(entries) do
			local best = math.huge
			for _, t in ipairs(list) do
				for _, pos in pairs(positions) do
					local d = (pos - t.Position).Magnitude
					if d < best then
						best = d
					end
				end
			end
			if best < CONFIG.keepNear then
				nearCity[city] = os.clock()
			end
			if best < CONFIG.prefetch then
				loadCity(city)
			end
		end
		prestreamAll(positions)
		for p, d in pairs(disarmed) do
			local pos = positions[p]
			for t in pairs(d) do
				if not t.Parent or not pos or (pos - t.Position).Magnitude > CONFIG.rearm + t.Size.Magnitude / 2 then
					d[t] = nil
				end
			end
		end
		if tick % 15 == 0 then
			for name, s in pairs(cities) do
				for p in pairs(s.inside) do
					local gone = not p.Parent or where[p] ~= name
					-- somebody moved out of the city some other way (an admin teleport, a respawn elsewhere):
					-- they no longer hold the city loaded, and their client gets the overworld light back
					if not gone and not busy[p] and s.model and positions[p] then
						local gate = p:GetAttribute("CityGate") :: string?
						local arrive = gate and gatePart(name, gate, "Arrive")
						if arrive and (positions[p] - arrive.Position).Magnitude > 4000 then
							gone = true
							where[p] = nil
							p:SetAttribute("CityGate", nil)
							event:FireClient(p, "reset")
						end
					end
					if gone then
						s.inside[p] = nil
					end
				end
				local near = nearCity[name] and os.clock() - nearCity[name] < 15
				if s.model and not s.loading and next(s.inside) == nil and not near then
					s.emptySince = s.emptySince or os.clock()
					if os.clock() - (s.emptySince :: number) > CONFIG.unloadAfter then
						unloadCity(name)
					end
				else
					s.emptySince = nil
				end
			end
		end
	end
end)
]===] },
	{ "StarterPlayer/StarterPlayerScripts/ForestLOD", [===[
-- Swaps forest clumps (tag ForestClump) for their simple far versions (ReplicatedStorage.ForestFar) with distance.
-- Both versions are shown for a short cross-fade, and the two distances overlap, so a tree never flickers at the edge.
-- Landmarks (ReplicatedStorage.ForestLandmarks, the elder oaks) show their far version even where the map is not streamed in.
-- If many cross-fades at once cost frames, set fade = 0: trees then switch at once, each at its own distance (jitter).
-- A clump that streams out keeps its far version standing. Everything here is local to this player.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local CONFIG = { toFar = 420, toNear = 370, fade = 0.7, jitter = 40, perFrame = 250 }

local folder = game:GetService("ReplicatedStorage"):WaitForChild("ForestFar")
local holder = Instance.new("Folder")
holder.Name = "ForestFarLocal"
holder.Parent = workspace

local list, index, fading = {}, {}, {}

local function apply(e)
	-- the near version fades in fully before the far one leaves, so the crown is never see-through
	local near = 1 - math.clamp(e.f * 2 - 1, 0, 1)
	local far = math.clamp(e.f * 2, 0, 1)
	if e.model then
		for _, p in ipairs(if e.deep then e.model:GetDescendants() else e.model:GetChildren()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 - near end
		end
	end
	if e.far then
		e.far.LocalTransparencyModifier = 1 - far
		if e.f <= 0 then e.far.Parent = nil elseif e.far.Parent == nil then e.far.Parent = holder end
	end
end

local function entry(name, pivot, scale, farAt)
	local key = string.format("%s/%d/%d", name, math.round(pivot.X), math.round(pivot.Z))
	if index[key] then return index[key] end
	local tpl = folder:FindFirstChild(name)
	if not tpl then return nil end
	local far = tpl:Clone()
	far.Size = tpl.Size * scale
	far.CFrame = pivot * CFrame.new(tpl.Position * scale)
	local toFar = (farAt or CONFIG.toFar) - (math.round(pivot.X) * 7 + math.round(pivot.Z) * 13) % (CONFIG.jitter + 1)
	local e = { far = far, at = pivot.Position, f = 1, goal = 1, toFar = toFar, toNear = toFar - (CONFIG.toFar - CONFIG.toNear) }
	index[key] = e
	list[#list + 1] = e
	return e
end

local function add(m)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then return end
	local pivot = m:GetPivot()
	local name = m:GetAttribute("FarName") or m.Name
	local known = #list
	local e = entry(name, pivot, m:GetScale(), m:GetAttribute("FarAt"))
	if not e then return end
	e.model = m
	e.deep = m:GetAttribute("FarName") ~= nil -- a landmark hides its chest too, or it hangs in the air far away
	local cam = workspace.CurrentCamera
	if #list > known and cam and (cam.CFrame.Position - e.at).Magnitude < e.toFar then e.f, e.goal = 0, 0 end
	m.ChildAdded:Connect(function() task.defer(function() if e.model == m then apply(e) end end) end) -- parts can stream in after their model
	apply(e)
end

local function landmark(v)
	local e = entry(v:GetAttribute("FarName"), v.Value, 1, v:GetAttribute("FarAt"))
	if e then apply(e) end
end
local marks = game:GetService("ReplicatedStorage"):FindFirstChild("ForestLandmarks")
if marks then for _, v in ipairs(marks:GetChildren()) do landmark(v) end end

CollectionService:GetInstanceAddedSignal("ForestClump"):Connect(function(m) task.defer(add, m) end)
CollectionService:GetInstanceRemovedSignal("ForestClump"):Connect(function(m)
	for _, e in ipairs(list) do
		if e.model == m then e.model = nil e.f, e.goal = 1, 1 fading[e] = nil apply(e) break end
	end
end)
for _, m in ipairs(CollectionService:GetTagged("ForestClump")) do add(m) end

local cursor = 0
RunService.Heartbeat:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam or #list == 0 then return end
	local eye = cam.CFrame.Position
	for _ = 1, math.min(CONFIG.perFrame, #list) do
		cursor = cursor % #list + 1
		local e = list[cursor]
		if e.model then
			local d = (e.at - eye).Magnitude
			local goal = d > e.toFar and 1 or d < e.toNear and 0 or e.goal
			if goal ~= e.goal then e.goal = goal fading[e] = true end
		end
	end
	for e in pairs(fading) do
		local step = CONFIG.fade > 0 and dt / CONFIG.fade or 1
		e.f = e.goal > e.f and math.min(e.goal, e.f + step) or math.max(e.goal, e.f - step)
		apply(e)
		if e.f == e.goal then fading[e] = nil end
	end
end)
]===], [===[
-- Swaps forest clumps (tag ForestClump) for their simple far versions (ReplicatedStorage.ForestFar) with distance.
-- Both versions are shown for a short cross-fade, and the two distances overlap, so a tree never flickers at the edge.
-- Landmarks (ReplicatedStorage.ForestLandmarks, the elder oaks) show their far version even where the map is not streamed in.
-- If many cross-fades at once cost frames, set fade = 0: trees then switch at once, each at its own distance (jitter).
-- A clump that streams out keeps its far version standing. Everything here is local to this player.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local CONFIG = { toFar = 420, toNear = 370, fade = 0.7, jitter = 40, perFrame = 250 }

local folder = game:GetService("ReplicatedStorage"):WaitForChild("ForestFar")
local holder = Instance.new("Folder")
holder.Name = "ForestFarLocal"
holder.Parent = workspace

local list, index, fading = {}, {}, {}
local byModel = {} -- [model] = its entry, so a clump that streams out is found without searching all 11,000

local function apply(e)
	-- the near version fades in fully before the far one leaves, so the crown is never see-through
	local near = 1 - math.clamp(e.f * 2 - 1, 0, 1)
	local far = math.clamp(e.f * 2, 0, 1)
	if e.model then
		for _, p in ipairs(if e.deep then e.model:GetDescendants() else e.model:GetChildren()) do
			if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 - near end
		end
	end
	if e.far then
		e.far.LocalTransparencyModifier = 1 - far
		if e.f <= 0 then e.far.Parent = nil elseif e.far.Parent == nil then e.far.Parent = holder end
	end
end

local function entry(name, pivot, scale, farAt)
	local key = string.format("%s/%d/%d", name, math.round(pivot.X), math.round(pivot.Z))
	if index[key] then return index[key] end
	local tpl = folder:FindFirstChild(name)
	if not tpl then return nil end
	local far = tpl:Clone()
	far.Size = tpl.Size * scale
	far.CFrame = pivot * CFrame.new(tpl.Position * scale)
	local toFar = (farAt or CONFIG.toFar) - (math.round(pivot.X) * 7 + math.round(pivot.Z) * 13) % (CONFIG.jitter + 1)
	local e = { far = far, at = pivot.Position, f = 1, goal = 1, toFar = toFar, toNear = toFar - (CONFIG.toFar - CONFIG.toNear) }
	index[key] = e
	list[#list + 1] = e
	return e
end

local function add(m)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then return end
	local pivot = m:GetPivot()
	local name = m:GetAttribute("FarName") or m.Name
	local known = #list
	local e = entry(name, pivot, m:GetScale(), m:GetAttribute("FarAt"))
	if not e then return end
	if e.model then byModel[e.model] = nil end
	e.model = m
	byModel[m] = e
	e.deep = m:GetAttribute("FarName") ~= nil -- a landmark hides its chest too, or it hangs in the air far away
	local cam = workspace.CurrentCamera
	if #list > known and cam and (cam.CFrame.Position - e.at).Magnitude < e.toFar then e.f, e.goal = 0, 0 end
	m.ChildAdded:Connect(function() task.defer(function() if e.model == m then apply(e) end end) end) -- parts can stream in after their model
	apply(e)
end

local function landmark(v)
	local e = entry(v:GetAttribute("FarName"), v.Value, 1, v:GetAttribute("FarAt"))
	if e then apply(e) end
end
local marks = game:GetService("ReplicatedStorage"):FindFirstChild("ForestLandmarks")
if marks then for _, v in ipairs(marks:GetChildren()) do landmark(v) end end

CollectionService:GetInstanceAddedSignal("ForestClump"):Connect(function(m) task.defer(add, m) end)
CollectionService:GetInstanceRemovedSignal("ForestClump"):Connect(function(m)
	local e = byModel[m]
	if not e then return end
	byModel[m] = nil
	e.model = nil e.f, e.goal = 1, 1 fading[e] = nil apply(e)
end)
for _, m in ipairs(CollectionService:GetTagged("ForestClump")) do add(m) end

local cursor = 0
RunService.Heartbeat:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam or #list == 0 then return end
	local eye = cam.CFrame.Position
	for _ = 1, math.min(CONFIG.perFrame, #list) do
		cursor = cursor % #list + 1
		local e = list[cursor]
		if e.model then
			local d = (e.at - eye).Magnitude
			local goal = d > e.toFar and 1 or d < e.toNear and 0 or e.goal
			if goal ~= e.goal then e.goal = goal fading[e] = true end
		end
	end
	for e in pairs(fading) do
		local step = CONFIG.fade > 0 and dt / CONFIG.fade or 1
		e.f = e.goal > e.f and math.min(e.goal, e.f + step) or math.max(e.goal, e.f - step)
		apply(e)
		if e.f == e.goal then fading[e] = nil end
	end
end)
]===] },
}
local CH, store = game:GetService("ChangeHistoryService"), game:GetService("ServerStorage")
local rec = CH:TryBeginRecording("Smooth scripts")
local keep = store:FindFirstChild("SmoothBackup") or Instance.new("Folder")
keep.Name = "SmoothBackup"
keep.Parent = store
for _, job in JOBS do
	local at: any = game
	for name in string.gmatch(job[1], "[^/]+") do at = at and at:FindFirstChild(name) end
	local now = at and string.gsub(at.Source, "\r\n", "\n")
	if not at then print("SMOOTH missing", job[1])
	elseif now == job[3] then print("SMOOTH already in", job[1])
	elseif now ~= job[2] then print("SMOOTH left alone, the place holds another version:", job[1])
	else
		local old = Instance.new("StringValue")
		old.Name, old.Value, old.Parent = at.Name, at.Source, keep
		at.Source = job[3]
		print("SMOOTH installed", job[1])
	end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
