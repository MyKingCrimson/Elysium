"""Loot bag patches onto the live scripts: (script path in the place, [(anchor, replacement)]).
Each anchor must appear exactly once; a script that already holds MARKER is left alone."""
MARKER = "[ElysiumLoot]"

GAME_SERVER = [
("""local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	local pouch = Instance.new("Part")
	pouch.Name = "LootPouch"
	pouch.Size = Vector3.new(1.4, 1, 1.4)
	pouch.Shape = Enum.PartType.Ball
	pouch.Color = Color3.fromHex("#8a6a44")
	pouch.Material = Enum.Material.Fabric
	pouch.Anchored = false
	pouch.CanCollide = true
	pouch.CFrame = CFrame.new(position + Vector3.new(0, 1.5, 0))
	pouch.Parent = workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take"
	prompt.ObjectText = ownerName .. "'s pouch"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pouch
	prompt.Triggered:Connect(function(player)
		if not current(player) then return end
		local left = {}
		for _, it in ipairs(items) do
			local rest = addItem(player, it.id, it.count)
			if rest > 0 then table.insert(left, { id = it.id, count = rest }) end
		end
		items = left
		if #items == 0 then
			pouch:Destroy()
		else
			notify(player, "Your pack is full.")
		end
	end)
	task.delay(ITEMS.DeathLoss.PouchSeconds, function()
		if pouch.Parent then pouch:Destroy() end
	end)
end
""",
"""-- [ElysiumLoot] the pouch is a loot bag (LootService): anyone near can open it and take what fits
local LOOT = require(game:GetService("ServerScriptService"):WaitForChild("LootService"))
LOOT.init({ current = current, inventory = inventory, sync = sync, notify = notify })
local function dropPouch(position, items, ownerName)
	if #items == 0 then return end
	LOOT.spawn(position, items, ownerName, "Death")
end
"""),
("""	elseif action == "Sort" then
		sortBag(inv)
		sync(player)""",
"""	elseif action == "Drop" then
		-- [ElysiumLoot] a, b = container, index; cc = how many (nil drops the stack). It lands in a bag on the ground.
		local list = container(inv, a)
		if not (list and validIndex(list, b) and list[b]) then return end
		local char = player.Character
		local state = char and char:GetAttribute("CombatState")
		if state and state ~= "idle" then
			notify(player, "You can't do that now.")
			return
		end
		local def = DEF[list[b].id]
		local held = list == inv.bar and b == inv.active and def and def.kind == "weapon"
		if held and not c.proficiencies.Fist then
			notify(player, "Hold another weapon first. You have not learned to fight barehanded.")
			sync(player)
			return
		end
		local ok, msg = LOOT.drop(player, list, b, cc)
		if msg then notify(player, msg) end
		if ok and held and not list[b] then holster(player, c) end
		sync(player)
	elseif action == "Sort" then
		sortBag(inv)
		sync(player)"""),
]

INVENTORY_CLIENT = [
("""local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")""",
"""-- [ElysiumLoot] drop the picked stack into a bag on the ground
local dropButton = UI.button("Drop", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")
UI.selectable(dropButton)
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 4, Size = UDim2.fromOffset(96, 32), Parent = actions }, "ghost")"""),
("""		list = { { "LMB", "Drag or pick" }, { "RMB", "Use or hold" }, { "B", "Close" } }""",
"""		list = { { "LMB", "Drag or pick" }, { "RMB", "Use or hold" }, { "Drag out", "Drop" }, { "B", "Close" } } -- [ElysiumLoot]"""),
("""cancelButton.Activated:Connect(function() setPicked(nil) end)""",
"""cancelButton.Activated:Connect(function() setPicked(nil) end)
dropButton.Activated:Connect(function() -- [ElysiumLoot]
	local e = picked
	setPicked(nil)
	if e and slotData(e) then remote:FireServer("Drop", e.container, e.index) end
end)"""),
("""	local target = slotAt(UserInputService:GetMouseLocation())
	if target and target ~= d.from then
		remote:FireServer("Move", d.from.container, d.from.index, target.container, target.index)
	end""",
"""	local m = UserInputService:GetMouseLocation()
	local target = slotAt(m)
	if target and target ~= d.from then
		remote:FireServer("Move", d.from.container, d.from.index, target.container, target.index)
	elseif not target then
		-- [ElysiumLoot] let go outside the inventory panel: drop it on the ground
		local p, s = panel.AbsolutePosition, panel.AbsoluteSize
		local inside = m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
		if not inside then remote:FireServer("Drop", d.from.container, d.from.index) end
	end"""),
]

# v2 (Dec 15): letting go of a dragged item over the world dropped it, and the
# same click closed the inventory. The close waits a moment and skips a drop.
INVENTORY_CLIENT += [
("""dim.Activated:Connect(function() setOpen(false) end)""",
"""local droppedAt = 0 -- [ElysiumLoot] when an item was last dragged out and dropped
dim.Activated:Connect(function()
	-- deferred: the drag's own mouse-up runs first and marks a drop
	task.defer(function()
		if os.clock() - droppedAt < 0.5 then return end
		setOpen(false)
	end)
end)"""),
("""		if not inside then remote:FireServer("Drop", d.from.container, d.from.index) end""",
"""		if not inside then
			droppedAt = os.clock()
			remote:FireServer("Drop", d.from.container, d.from.index)
		end"""),
]

ADMIN_SERVER = [
("""local lastCall = {}
local function invoke(player, action, a, b)""",
"""-- [ElysiumLoot] a bag of a few random items on the ground ahead, for testing drops and looting
handlers.LootBag = function(player)
	local hook = ServerStorage:FindFirstChild("SpawnLootBag")
	if not hook then return { ok = false, msg = "Loot bags are not installed." } end
	local pos = spotFor(player, 1, 1, 6)
	if not pos then return { ok = false, msg = "You have no character." } end
	local id = hook:Invoke(pos)
	return { ok = id ~= nil, msg = id and "A loot bag lies ahead of you." or "Could not make a bag." }
end

local lastCall = {}
local function invoke(player, action, a, b)"""),
]

ADMIN_CLIENT = [
("""	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)""",
"""	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
	-- [ElysiumLoot] a bag of random items on the ground, to test dropping and looting
	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)"""),
]

PATCHES = [
	("ServerScriptService.GameServer", GAME_SERVER),
	("StarterPlayer.StarterPlayerScripts.InventoryClient", INVENTORY_CLIENT),
	("ServerScriptService.AdminServer", ADMIN_SERVER),
	("StarterPlayer.StarterPlayerScripts.AdminClient", ADMIN_CLIENT),
]

# new scripts: (place path, class, repo file)
NEW = [
	("ReplicatedStorage.LootConfig", "ModuleScript", "roblox/src/shared/LootConfig.lua"),
	("ServerScriptService.LootService", "ModuleScript", "roblox/src/server/LootService.lua"),
	("StarterPlayer.StarterPlayerScripts.LootClient", "LocalScript", "roblox/src/client/LootClient.client.lua"),
]
