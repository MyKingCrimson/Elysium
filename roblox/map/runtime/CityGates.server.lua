--!strict
-- Elysium: city gates (Script in ServerScriptService).
--
-- The major cities are not in the overworld. The overworld holds a shell of each one (walls,
-- gatehouses, rooftops), and the detailed city waits in ServerStorage.CityInstances. When a
-- player steps into an overworld gate they are moved into that city's gatehouse, which always
-- stands in Workspace (far away, in its own space) with its inner doors shut. While they wait,
-- the server copies the city into Workspace (one district per frame) and streams it to them;
-- then the doors open. Walking back to the gatehouse's outer doors returns them to the
-- overworld. A city nobody is in is removed again after a few minutes.
--
-- Map parts this script reads (made by tools/build_place.luau):
--   tag CityGateEntry  overworld trigger, attributes City, Gate
--   tag CityGateExit   gatehouse trigger, attributes City, Gate, ReturnPos, ReturnLook
--   Workspace.ElysiumMap.CityGatehouses.<City>.<Gate>.Arrive / .Inner  (invisible parts)
--   ServerStorage.CityInstances.<City>  (a Model; its PointsOfInterest folder holds markers)

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local CONFIG = {
	minWait = 2.5, -- seconds in the gatehouse at least, so the doors opening reads as an event
	unloadAfter = 180, -- seconds a city may stand empty before it is removed
	cooldown = 3, -- seconds before the same player can use a gate again
	fade = 0.45,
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

type CityState = { model: Model?, loading: boolean, inside: { [Player]: boolean }, emptySince: number? }
local cities: { [string]: CityState } = {}
local busy: { [Player]: boolean } = {}
local readyAt: { [Player]: number } = {}
local where: { [Player]: string } = {}

local function cityState(name: string): CityState
	local s = cities[name]
	if not s then
		s = { model = nil, loading = false, inside = {}, emptySince = nil }
		cities[name] = s
	end
	return s
end

-- copy the city in one district at a time, so the server never stalls on 20k parts at once
local function loadCity(name: string): Model?
	local s = cityState(name)
	while s.loading do
		task.wait(0.1)
	end
	if s.model and s.model.Parent then
		return s.model
	end
	local src = store:FindFirstChild(name)
	if not src then
		warn("[CityGates] no city instance named", name)
		return nil
	end
	s.loading = true
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = live
	for _, child in ipairs(src:GetChildren()) do
		child:Clone().Parent = m
		task.wait()
	end
	s.model = m
	s.loading = false
	return m
end

local function pointsOfInterest(name: string)
	local list = {}
	local src = store:FindFirstChild(name)
	local f = src and src:FindFirstChild("PointsOfInterest")
	if f then
		for _, p in ipairs(f:GetChildren()) do
			if p:IsA("BasePart") then
				table.insert(list, {
					name = p.Name,
					pos = p.Position,
					radius = p:GetAttribute("Radius") or 60,
					blurb = p:GetAttribute("Blurb") or "",
				})
			end
		end
	end
	return list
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

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") and hum and hum.Health > 0 then
		return hrp
	end
	return nil
end

-- stream the destination to the player first, then move them, held still for a moment
local function moveTo(player: Player, cf: CFrame): boolean
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 8)
	end)
	local hrp = rootOf(player)
	if not hrp then
		return false
	end
	local char = player.Character :: Model
	hrp.Anchored = true
	char:PivotTo(cf + Vector3.new(0, 3, 0))
	task.delay(0.6, function()
		if hrp.Parent then
			hrp.Anchored = false
		end
	end)
	return true
end

local function canUse(player: Player): boolean
	return not busy[player] and os.clock() >= (readyAt[player] or 0) and rootOf(player) ~= nil
end

local function enter(player: Player, trigger: BasePart)
	if not canUse(player) then
		return
	end
	local city = trigger:GetAttribute("City") :: string?
	local gate = trigger:GetAttribute("Gate") :: string?
	if not city or not gate then
		return
	end
	local arrive = gatePart(city, gate, "Arrive")
	local inner = gatePart(city, gate, "Inner")
	if not arrive or not inner then
		warn("[CityGates] gatehouse missing for", city, gate)
		return
	end
	busy[player] = true
	local t0 = os.clock()
	event:FireClient(player, "fadeOut", city)
	task.wait(CONFIG.fade)
	if not moveTo(player, arrive.CFrame) then
		busy[player] = nil
		event:FireClient(player, "abort", city)
		return
	end
	event:FireClient(player, "gatehouse", city, gate)
	-- count the player as inside from now on: a city that has stood empty for almost
	-- CONFIG.unloadAfter could otherwise be unloaded while they wait for the doors
	local s = cityState(city)
	s.inside[player] = true
	s.emptySince = nil
	where[player] = city
	loadCity(city)
	pcall(function()
		player:RequestStreamAroundAsync(inner.Position, 10)
	end)
	local left = CONFIG.minWait - (os.clock() - t0)
	if left > 0 then
		task.wait(left)
	end
	if player.Parent then
		event:FireClient(player, "open", city, gate, pointsOfInterest(city))
	end
	busy[player] = nil
	readyAt[player] = os.clock() + CONFIG.cooldown
end

local function leave(player: Player, trigger: BasePart)
	if not canUse(player) then
		return
	end
	local city = trigger:GetAttribute("City") :: string?
	local pos = trigger:GetAttribute("ReturnPos") :: Vector3?
	local look = trigger:GetAttribute("ReturnLook") :: Vector3?
	if not city or not pos then
		return
	end
	busy[player] = true
	event:FireClient(player, "fadeOut", city)
	task.wait(CONFIG.fade)
	local ok = moveTo(player, CFrame.lookAt(pos, pos + (look or Vector3.new(0, 0, 1))))
	event:FireClient(player, ok and "left" or "abort", city)
	if ok then
		local s = cityState(city)
		s.inside[player] = nil
		where[player] = nil
	end
	busy[player] = nil
	readyAt[player] = os.clock() + CONFIG.cooldown
end

local function hook(tag: string, fn: (Player, BasePart) -> ())
	local function connect(inst: Instance)
		if not inst:IsA("BasePart") then
			return
		end
		inst.Touched:Connect(function(hit)
			local char = hit.Parent
			local player = char and Players:GetPlayerFromCharacter(char)
			if player and not busy[player] then
				task.spawn(fn, player, inst)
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
end
local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		if not busy[player] then
			forget(player)
			event:FireClient(player, "reset")
		end
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do -- anyone who joined before this script ran
	watch(player)
end
Players.PlayerRemoving:Connect(function(player)
	forget(player)
	busy[player] = nil
	readyAt[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(15)
		for name, s in pairs(cities) do
			for p in pairs(s.inside) do
				if not p.Parent or where[p] ~= name then
					s.inside[p] = nil
				end
			end
			if s.model and not s.loading and next(s.inside) == nil then
				s.emptySince = s.emptySince or os.clock()
				if os.clock() - (s.emptySince :: number) > CONFIG.unloadAfter then
					s.model:Destroy()
					s.model = nil
					s.emptySince = nil
				end
			else
				s.emptySince = nil
			end
		end
	end
end)
