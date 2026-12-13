-- Elysium: Ringbearers — stables and horses (server)
-- Put this Script in ServerScriptService, named "MountServer" (it replaces the old one).
--
-- Every Ringbearer keeps a stable of up to HorseData.MaxHorses horses. The
-- Stablemaster in Hearthholm always has one horse for sale, rolled for you:
-- pay to reroll it, buy it if you like it. G calls your active horse (G again
-- beside it sends it away), E rides, Space gets off.
-- Horses, Silver Marks and the pity count are saved in a DataStore when the
-- place is published with API access; in an unpublished place they last for
-- the session.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme"))
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")

local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local RideStyles = require(ReplicatedStorage:WaitForChild("RideStyles"))
local Saddles = require(ReplicatedStorage:WaitForChild("SaddleData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")
local mountRemote = ReplicatedStorage:WaitForChild("MountRemote")
local stableFn = ReplicatedStorage:WaitForChild("StableRemote") -- RemoteFunction
local stableEvent = ReplicatedStorage:WaitForChild("StableEvent") -- RemoteEvent

local START_MARKS = 2500 -- playtest purse
local rng = Random.new()

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local store
pcall(function() store = DataStoreService:GetDataStore("ElysiumStable_v1") end)

local data = {} -- [player] = { marks, horses, active, offer, pity, rolls }
local dirty = {}

local function newData()
	local starter = H.roll(rng, { rarity = "common", breed = "Cob", free = true })
	starter.price = 120
	return { marks = START_MARKS, horses = { starter }, active = starter.id, offer = H.roll(rng), pity = 0, rolls = 0,
		style = RideStyles.Default, styles = { RideStyles.Default }, stylePity = 0, saddles = {}, saddlePity = 0 }
end

local function load(player)
	local d
	if store then
		local ok, saved = pcall(function() return store:GetAsync("u" .. player.UserId) end)
		if ok and type(saved) == "table" and saved.horses then d = saved end
	end
	d = d or newData()
	d.offer = d.offer or H.roll(rng)
	d.styles = d.styles or { RideStyles.Default }
	d.style = (d.style and RideStyles.Styles[d.style]) and d.style or RideStyles.Default
	d.stylePity = d.stylePity or 0
	d.saddles = d.saddles or {}
	d.saddlePity = d.saddlePity or 0
	if d.saddle and not (Saddles.Saddles[d.saddle] and table.find(d.saddles, d.saddle)) then d.saddle = nil end
	data[player] = d
	player:SetAttribute("Marks", d.marks)
	player:SetAttribute("RideStyle", d.style)
	if player.Character then player.Character:SetAttribute("RideStyle", d.style) end
end

local function save(player)
	local d = data[player]
	if not (store and d) then return end
	dirty[player] = nil
	pcall(function() store:SetAsync("u" .. player.UserId, d) end)
end

task.spawn(function()
	while true do
		task.wait(60)
		for p in pairs(dirty) do
			if p.Parent then save(p) end
		end
	end
end)

local function changed(player)
	dirty[player] = true
	local d = data[player]
	if d then
		player:SetAttribute("Marks", d.marks)
		player:SetAttribute("RideStyle", d.style)
		if player.Character then player.Character:SetAttribute("RideStyle", d.style) end
	end
end

local function find(d, id)
	for i, h in ipairs(d.horses) do
		if h.id == id then return h, i end
	end
end

---------------------------------------------------------------------------
-- Riding: summon the active horse
---------------------------------------------------------------------------
local horses = {} -- [player] = model
local lastCall = {}
local resting = {} -- [horseId] = os.clock() when it can be called again

local function riderOf(horse)
	local seat = horse:FindFirstChild("Saddle Seat")
	return seat and seat.Occupant
end

local function dismiss(player)
	local h = horses[player]
	horses[player] = nil
	if h then h:Destroy() end
end

local function groundBelow(pos, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position or pos
end

local function nameTag(horse, h)
	local head = horse:FindFirstChild("Head")
	if not head then return end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HorseTag"
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Parent = head
	-- text on the world: ink with the world halo. Rarity is not shown by colour alone.
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Size = UDim2.new(1, 0, 0, 22)
	Theme.worldLabel(n, "CardTitle")
	n.Text = h.name
	n.Parent = gui
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(0, 21)
	b.Size = UDim2.new(1, 0, 0, 16)
	Theme.worldLabel(b, "HudLabel")
	b.Text = string.upper(h.iconic and "Iconic · " .. H.Breeds[h.breed].name or H.Breeds[h.breed].name)
	b.Parent = gui
end

local function summon(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local d = data[player]
	if not d or not root or not hum or hum.Health <= 0 or hum.SeatPart then return end
	local h = find(d, d.active)
	if not h then
		stableEvent:FireClient(player, "Notice", "You have no horse. Buy one from the Stablemaster in Hearthholm.")
		return
	end
	local stats = H.derive(h)
	local now = os.clock()
	local cooldown = stats.loyal and 0.6 or 4
	if lastCall[player] and now - lastCall[player] < 0.6 then return end

	local current = horses[player]
	if current and current.Parent and not riderOf(current) then
		local dist = (current:GetPivot().Position - root.Position).Magnitude
		if dist < 12 then dismiss(player) lastCall[player] = now return end
	end
	if lastCall[player] and now - lastCall[player] < cooldown then
		stableEvent:FireClient(player, "Notice", ("%s is on the way. Try again in a moment."):format(h.name))
		return
	end
	if resting[h.id] and now < resting[h.id] then
		stableEvent:FireClient(player, "Notice", ("%s is hurt and resting (%ds)."):format(h.name, math.ceil(resting[h.id] - now)))
		return
	end
	lastCall[player] = now
	dismiss(player)

	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.1 then flatLook = Vector3.new(0, 0, -1) end
	flatLook = flatLook.Unit
	local side = flatLook:Cross(Vector3.yAxis) * 5
	local spot = groundBelow(root.Position + side, { char })

	local horse = template:Clone()
	local look = h.look
	local dd = data[player]
	if dd and dd.saddle and not h.iconic then
		look = table.clone(h.look)
		look.saddle = dd.saddle
	end
	Look.apply(horse, look, h.breed)
	local scale = horse:GetAttribute("Scale") or 1
	horse.Name = player.Name .. "'s Horse"
	horse:SetAttribute("Owner", player.UserId)
	horse:SetAttribute("HorseId", h.id)
	horse:SetAttribute("HorseName", h.name)
	horse:SetAttribute("Rarity", h.rarity)
	horse:SetAttribute("CanterSpeed", stats.canter)
	horse:SetAttribute("GallopSpeed", stats.gallop)
	horse:SetAttribute("StaminaSecs", stats.staminaSecs)
	horse:SetAttribute("RegenSecs", stats.regenSecs)
	horse:SetAttribute("AccelTime", stats.accelTime)
	horse:SetAttribute("TurnRate", stats.turnRate)
	horse:SetAttribute("Swimmer", stats.swimmer)
	horse:SetAttribute("Embers", h.look.embers or false)
	-- momentum (gameplay state the rider's client follows)
	horse:SetAttribute("TurnFalloff", stats.turnFalloff)
	horse:SetAttribute("BrakeDecel", stats.brake)
	horse:SetAttribute("JumpHeight", stats.jumpHeight)
	horse:SetAttribute("DashCooldown", stats.dashCooldown)
	horse:SetAttribute("Hush", stats.hush)
	horse:PivotTo(CFrame.lookAt(spot, spot + flatLook) * CFrame.new(0, 3.8 * scale, 0))
	nameTag(horse, h)
	horse.Parent = workspace
	CollectionService:AddTag(horse, "ElysiumHorse")
	horses[player] = horse
	pcall(function() horse.HumanoidRootPart:SetNetworkOwner(player) end)
	-- a round body slides over bumps and field edges instead of catching on them
	local hr = horse.HumanoidRootPart
	local d = math.min(hr.Size.X, hr.Size.Y, hr.Size.Z)
	hr.Shape = Enum.PartType.Ball
	hr.Size = Vector3.new(d, d, d)

	local hh = horse:FindFirstChildOfClass("Humanoid")
	hh.MaxHealth = stats.vitality
	hh.Health = stats.vitality
	hh.MaxSlopeAngle = stats.slope
	hh.WalkSpeed = stats.canter
	for _, s in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Seated }) do
		hh:SetStateEnabled(s, false)
	end
	-- damage reduction from traits: give back part of every hit
	local last = hh.Health
	hh.HealthChanged:Connect(function(hp)
		if hp < last and hp > 0 and stats.guard > 0 then
			local back = (last - hp) * stats.guard
			last = math.min(hh.MaxHealth, hp + back)
			hh.Health = last
			return
		end
		last = hp
	end)
	hh.Died:Connect(function()
		resting[h.id] = os.clock() + 45
		stableEvent:FireClient(player, "Notice", ("%s is down. It needs 45 seconds of rest."):format(h.name))
		task.wait(2)
		if horses[player] == horse then dismiss(player) else horse:Destroy() end
	end)

	local prompt = horse:FindFirstChild("RidePrompt", true)
	prompt.ObjectText = h.name
	prompt.Triggered:Connect(function(who)
		if who ~= player then return end
		local c = who.Character
		local ch = c and c:FindFirstChildOfClass("Humanoid")
		local seat = horse:FindFirstChild("Saddle Seat")
		if ch and ch.Health > 0 and seat and not seat.Occupant then seat:Sit(ch) end
	end)
	local seat = horse:FindFirstChild("Saddle Seat")
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
		if not seat.Occupant then hh:Move(Vector3.zero) end
	end)
end

-- Dash: the server keeps every cooldown. A horse with the world hush stills
-- the world round it (purely visual, on each nearby client) on its own longer cooldown.
local hushReady = {} -- [horseId] = time
local function dash(player)
	local horse = horses[player]
	if not (horse and horse.Parent) then return end
	local occ = riderOf(horse)
	if not (occ and occ.Parent == player.Character) then return end
	local now = workspace:GetServerTimeNow()
	if now < (horse:GetAttribute("DashReadyAt") or 0) then return end
	local M = H.Momentum
	horse:SetAttribute("DashUntil", now + M.dashTime)
	horse:SetAttribute("DashReadyAt", now + (horse:GetAttribute("DashCooldown") or M.dashCooldown))
	if horse:GetAttribute("Hush") then
		local id = horse:GetAttribute("HorseId")
		if now >= (hushReady[id] or 0) then
			hushReady[id] = now + M.hushCooldown
			local pos = horse:GetPivot().Position
			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r and (r.Position - pos).Magnitude <= M.hushRadius then
					stableEvent:FireClient(p, "Hush", pos)
				end
			end
		end
	end
end

mountRemote.OnServerEvent:Connect(function(player, action)
	if action == "Summon" then summon(player)
	elseif action == "Dash" then dash(player) end
end)

-- For the boss fight (not built yet): ServerStorage.StableGrant:Invoke(player, "Primordial")
-- puts a one-of-a-kind horse in the player's stable. Returns true or a reason.
local grant = game:GetService("ServerStorage"):FindFirstChild("StableGrant") or Instance.new("BindableFunction")
grant.Name = "StableGrant"
grant.OnInvoke = function(player, iconicId)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if not H.Iconic[iconicId] then return "No such horse." end
	for _, h in ipairs(d.horses) do
		if h.iconic == iconicId then return "Already owned." end
	end
	if #d.horses >= H.MaxHorses then return ("The stable is full (%d)."):format(H.MaxHorses) end
	local h = H.roll(rng, { rarity = "unique", iconic = iconicId, free = true })
	table.insert(d.horses, h)
	changed(player)
	save(player)
	stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(h.name))
	return true
end
grant.Parent = game:GetService("ServerStorage")

---------------------------------------------------------------------------
-- The Stablemaster
---------------------------------------------------------------------------
local function rollOffer(d)
	d.rolls += 1
	d.pity += 1
	local opts = {}
	if d.pity >= H.Pity then
		opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary"
	end
	local horse = H.roll(rng, opts)
	if horse.rarity == "legendary" or horse.rarity == "unique" then d.pity = 0 end
	d.offer = horse
	return horse
end

local function view(player)
	local d = data[player]
	if not d then return nil end
	return {
		marks = d.marks,
		horses = d.horses,
		active = d.active,
		offer = d.offer,
		pityLeft = math.max(1, H.Pity - d.pity),
		style = d.style,
		styles = d.styles,
		stylePityLeft = math.max(1, RideStyles.Pity - d.stylePity),
		saddle = d.saddle,
		saddles = d.saddles,
		saddlePityLeft = math.max(1, Saddles.Pity - d.saddlePity),
		rolls = d.rolls,
		out = horses[player] ~= nil,
	}
end

local function cleanName(player, text)
	if type(text) ~= "string" then return nil end
	text = text:gsub("[^%a%s'%-]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
	if #text < 2 or #text > 16 then return nil end
	local ok, result = pcall(function()
		local f = TextService:FilterStringAsync(text, player.UserId)
		return f:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then return nil end
	return result
end

local busy = {}
local function handle(player, action, arg)
	local d = data[player]
	if not d then return { ok = false, msg = "Still loading." } end
	if busy[player] then return { ok = false, msg = "" } end
	busy[player] = true
	local result = { ok = true }
	local ok, err = pcall(function()
		if action == "Get" then
			-- nothing to change
		elseif action == "Reroll" then
			if d.marks < H.RollCost then
				result = { ok = false, msg = ("A reroll costs %d Marks."):format(H.RollCost) }
			else
				d.marks -= H.RollCost
				local h = rollOffer(d)
				result.rolled = h.rarity
				changed(player)
			end
		elseif action == "Buy" then
			local h = d.offer
			if not h then
				result = { ok = false, msg = "Nothing for sale." }
			elseif #d.horses >= H.MaxHorses then
				result = { ok = false, msg = ("Your stable is full (%d). Sell a horse first."):format(H.MaxHorses) }
			elseif d.marks < h.price then
				result = { ok = false, msg = ("You need %d more Marks."):format(h.price - d.marks) }
			else
				d.marks -= h.price
				table.insert(d.horses, h)
				if not find(d, d.active) then d.active = h.id end
				d.offer = H.roll(rng)
				result.msg = ("%s is yours."):format(h.name)
				result.bought = h.id
				changed(player)
			end
		elseif action == "SetActive" then
			if find(d, arg) then
				d.active = arg
				dismiss(player)
				result.msg = ("%s is now the horse you call with G."):format((find(d, arg)).name)
				changed(player)
			end
		elseif action == "Sell" then
			local h, i = find(d, arg)
			if h then
				if #d.horses <= 1 then
					result = { ok = false, msg = "Keep at least one horse." }
				else
					local refund = math.max(25, math.floor(h.price * 0.4 / 5 + 0.5) * 5)
					table.remove(d.horses, i)
					d.marks += refund
					if d.active == h.id then
						d.active = d.horses[1].id
						dismiss(player)
					end
					result.msg = ("Sold %s for %d Marks."):format(h.name, refund)
					changed(player)
				end
			end
		elseif action == "RollStyle" then
			if d.marks < RideStyles.RollCost then
				result = { ok = false, msg = ("A new riding style costs %d Marks."):format(RideStyles.RollCost) }
			else
				d.marks -= RideStyles.RollCost
				d.stylePity += 1
				local opts = {}
				if d.stylePity >= RideStyles.Pity then opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary" end
				local id = RideStyles.roll(rng, opts)
				local st = RideStyles.Styles[id]
				if st.rarity == "legendary" or st.rarity == "unique" then d.stylePity = 0 end
				result.rolledStyle = id
				result.rolled = st.rarity
				if table.find(d.styles, id) then
					d.marks += 10
					result.msg = ("%s again. You already ride this way (10 Marks back)."):format(st.name)
				else
					table.insert(d.styles, id)
					d.style = id
					result.msg = ("New riding style: %s."):format(st.name)
				end
				changed(player)
			end
		elseif action == "RollSaddle" then
			if d.marks < Saddles.RollCost then
				result = { ok = false, msg = ("A saddle roll costs %d Marks."):format(Saddles.RollCost) }
			else
				d.marks -= Saddles.RollCost
				d.saddlePity += 1
				local opts = {}
				if d.saddlePity >= Saddles.Pity then opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary" end
				local id = Saddles.roll(rng, opts)
				local sd = Saddles.Saddles[id]
				if sd.rarity == "legendary" or sd.rarity == "unique" then d.saddlePity = 0 end
				result.rolledSaddle = id
				result.rolled = sd.rarity
				if table.find(d.saddles, id) then
					d.marks += Saddles.DupeRefund
					result.msg = ("%s again. You already own it (%d Marks back)."):format(sd.name, Saddles.DupeRefund)
				else
					table.insert(d.saddles, id)
					d.saddle = id
					result.msg = ("New saddle: %s. It goes on your horse the next time you call it."):format(sd.name)
				end
				changed(player)
			end
		elseif action == "SetSaddle" then
			-- a saddle you own, or "" for the plain tack
			if arg == "" or arg == nil then
				d.saddle = nil
				result.msg = "Back to the plain saddle."
				changed(player)
			elseif type(arg) == "string" and table.find(d.saddles, arg) then
				d.saddle = arg
				result.msg = ("Saddle: %s. It goes on your horse the next time you call it."):format(Saddles.Saddles[arg].name)
				changed(player)
			end
		elseif action == "SetStyle" then
			if type(arg) == "string" and table.find(d.styles, arg) then
				d.style = arg
				result.msg = ("You now ride in the %s."):format(RideStyles.Styles[arg].name)
				changed(player)
			end
		elseif action == "Rename" then
			local h = find(d, type(arg) == "table" and arg.id)
			local name = h and cleanName(player, arg.name)
			if h and name and not h.iconic then
				h.name = name
				if horses[player] and horses[player]:GetAttribute("HorseId") == h.id then dismiss(player) end
				changed(player)
			elseif h and h.iconic then
				result = { ok = false, msg = "An iconic horse keeps its name." }
			else
				result = { ok = false, msg = "Names are 2 to 16 letters." }
			end
		end
	end)
	busy[player] = nil
	if not ok then
		warn("Stable:", err)
		result = { ok = false, msg = "Something went wrong." }
	end
	result.state = view(player)
	return result
end
stableFn.OnServerInvoke = handle

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onPlayer(p)
	load(p)
	p.CharacterRemoving:Connect(function() dismiss(p) end)
	p.CharacterAdded:Connect(function(ch)
		local d = data[p]
		ch:SetAttribute("RideStyle", d and d.style or RideStyles.Default)
	end)
	if p.Character then p.Character:SetAttribute("RideStyle", p:GetAttribute("RideStyle")) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(p)
	dismiss(p)
	save(p)
	data[p] = nil
	dirty[p] = nil
	lastCall[p] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do save(p) end
end)

-- the Stablemaster's prompt opens the stable on that player's screen
local function hookPrompt(prompt)
	prompt.Triggered:Connect(function(who) stableEvent:FireClient(who, "Open") end)
end
for _, p in ipairs(CollectionService:GetTagged("StablePrompt")) do hookPrompt(p) end
CollectionService:GetInstanceAddedSignal("StablePrompt"):Connect(hookPrompt)

-- for testing in Studio: ServerStorage.StableDebug:Invoke("offer", { rarity = "unique", iconic = "Emberhoof" })
local ServerStorage = game:GetService("ServerStorage")
local dbg = ServerStorage:FindFirstChild("StableDebug") or Instance.new("BindableFunction")
dbg.Name = "StableDebug"
dbg.Parent = ServerStorage
dbg.OnInvoke = function(cmd, opts)
	local p = Players:GetPlayers()[1]
	local d = p and data[p]
	if not d then return "no player" end
	if cmd == "offer" then
		d.offer = H.roll(rng, opts)
		d.marks = math.max(d.marks, 9000)
		changed(p)
		return d.offer.name
	elseif cmd == "open" then
		stableEvent:FireClient(p, "Open")
		return "open"
	elseif cmd == "summon" then
		summon(p)
		local h = horses[p]
		if h and opts and opts.sit then
			task.wait(0.5)
			h:FindFirstChild("Saddle Seat"):Sit(p.Character:FindFirstChildOfClass("Humanoid"))
		end
		return tostring(h and h:GetAttribute("HorseName"))
	elseif cmd == "close" then
		stableEvent:FireClient(p, "Close")
		return "close"
	elseif cmd == "do" then
		local r = handle(p, opts.action, opts.arg == "offer" and d.offer.id or (opts.arg == "last" and d.horses[#d.horses].id or opts.arg))
		return tostring(r.ok) .. " " .. tostring(r.msg) .. " horses=" .. #d.horses .. " marks=" .. d.marks
	elseif cmd == "saddle" then
		-- give and wear a saddle: StableDebug:Invoke("saddle", "TourneyWar"); "" takes it off
		if opts == "" then d.saddle = nil changed(p) return "plain" end
		if Saddles.Saddles[opts] and Saddles.Saddles[opts].rarity ~= "iconic" then
			if not table.find(d.saddles, opts) then table.insert(d.saddles, opts) end
			d.saddle = opts
			changed(p)
		end
		return tostring(d.saddle)
	elseif cmd == "style" then
		-- give and wear a style: StableDebug:Invoke("style", "lowline")
		if RideStyles.Styles[opts] then
			if not table.find(d.styles, opts) then table.insert(d.styles, opts) end
			d.style = opts
			changed(p)
		end
		return d.style
	elseif cmd == "stats" then
		local h = find(d, d.active)
		return h and game:GetService("HttpService"):JSONEncode(H.derive(h)) or "none"
	end
end

-- [ElysiumAdmin] for AdminServer: ServerStorage.StableAdmin:Invoke("give", player, horse) -> true or a reason
local adminHook = ServerStorage:FindFirstChild("StableAdmin") or Instance.new("BindableFunction")
adminHook.Name = "StableAdmin"
adminHook.OnInvoke = function(cmd, player, horse)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if cmd == "give" then
		if type(horse) ~= "table" or not horse.id or not H.Breeds[horse.breed] then return "Not a horse." end
		if #d.horses >= H.MaxHorses then return ("The stable is full (%d). Sell a horse first."):format(H.MaxHorses) end
		table.insert(d.horses, horse)
		if not find(d, d.active) then d.active = horse.id end
		changed(player)
		stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(horse.name))
		return true
	elseif cmd == "marks" then
		d.marks = math.max(0, d.marks + math.floor(tonumber(horse) or 0))
		changed(player)
		return d.marks
	end
	return "Unknown command."
end
adminHook.Parent = ServerStorage