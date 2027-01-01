-- Purpose: everything the player sees of the lore systems: the Dialogue panel, in-world documents, the journal
--   (quests and standing), notices, talk prompts, NPC nameplates, walk-past barks, and hiding NPCs and objects that
--   are not part of this player's story yet. It only shows; the server decides everything (LoreRemote).
-- Dependencies: ElysiumUI / ElysiumTheme (design system), ReplicatedStorage.Lore.LoreUiConfig, the server's
--   LoreRemote payloads (all story text comes from there), WorldTime (bark time of day), ReplicatedStorage W_To attribute (weather), Locomotion + WeaponAnims (NPC idles).
-- Public API: none (StarterPlayerScripts LocalScript). Test hook: _G.LoreUI = { journal = fn(open) }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Lore = ReplicatedStorage:WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreUiConfig"))
local Life = require(Lore:WaitForChild("LifeShow"))
local remote = ReplicatedStorage:WaitForChild("LoreRemote")

local player = Players.LocalPlayer
local C = UI.Color
local S = UI.Space

local state = nil -- last "State" payload: { journal, hidden, gates }
local hiddenSet = {}

---------------------------------------------------------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------------------------------------------------------
local hudRoot = UI.screen("LoreHUD", 20)
local menuRoot, menuGui = UI.screen("LoreMenus", 30)
menuGui.Enabled = false

---------------------------------------------------------------------------------------------------------------------
-- Dialogue panel: bottom centre, at most 620 wide, hud-plate, 1px rule, 2px wine top rule (design system Dialogue)
---------------------------------------------------------------------------------------------------------------------
local dialog = UI.panel({
	Name = "Dialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.fromOffset(620, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = hudRoot,
}, { plate = true })
UI.topRule(dialog)
UI.padding(dialog, 14, 18)
UI.list(dialog, 0)
local who = UI.text("CardTitle", "", { LayoutOrder = 1, Parent = dialog })
local role = UI.text("Eyebrow", "", { LayoutOrder = 2, Parent = dialog })
local said = UI.text("Prose", "", {
	LayoutOrder = 3, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0),
	TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.25, Parent = dialog,
})
local replyBox = UI.new("Frame", {
	BackgroundTransparency = 1, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = dialog,
})
UI.padding(replyBox, 0)
UI.new("UIPadding", { PaddingTop = UDim.new(0, S.m), Parent = replyBox })
UI.list(replyBox, S.xs)

local replyButtons = {}
local current = nil -- the view on screen

local function choose(n)
	if not current then return end
	remote:FireServer("Pick", n)
end

local function clearReplies()
	for _, b in ipairs(replyButtons) do b:Destroy() end
	table.clear(replyButtons)
end

-- one reply row: its number, the line, and the tag after a spaced middle dot
local function replyRow(n, text, tag, onPick)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
		Size = UDim2.new(1, 0, 0, 30), LayoutOrder = n, Parent = replyBox,
	})
	UI.keycap(tostring(n), { Position = UDim2.fromOffset(0, 5), Parent = b })
	local line = text
	if tag then line = text .. '  <font color="#' .. C.InkSoft:ToHex() .. '">· ' .. tag .. "</font>" end
	local label = UI.text("Prose", line, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 1, 0), Parent = b })
	local function hover(on) label.TextColor3 = on and C.Wine or C.Ink end
	b.MouseEnter:Connect(function() hover(true) end)
	b.MouseLeave:Connect(function() hover(false) end)
	b.SelectionGained:Connect(function() hover(true) end)
	b.SelectionLost:Connect(function() hover(false) end)
	b.Activated:Connect(onPick)
	UI.selectable(b)
	table.insert(replyButtons, b)
	return b
end

local function showView(v)
	current = v
	clearReplies()
	who.Text = v.self and "" or UI.styleText("CardTitle", v.who)
	who.Visible = not v.self
	role.Text = UI.styleText("Eyebrow", v.role or "")
	role.Visible = not v.self and v.role ~= nil and v.role ~= ""
	said.FontFace = v.self and UI.Font.BodyItalic or UI.Font.Body
	said.TextColor3 = v.self and C.InkSoft or C.Ink
	said.Text = v.text
	if v.continue then
		replyRow(1, v.last and Config.Talk.LeaveText or Config.Talk.ContinueText, nil, function() choose(0) end)
	else
		for i, r in ipairs(v.replies) do
			replyRow(i, r.text, r.tag, function() choose(i) end)
		end
	end
	if not dialog.Visible then
		dialog.Visible = true
		UI.setOverlay("Dialogue", true)
	end
	if UI.isGamepad() and replyButtons[1] then UI.select(replyButtons[1]) end
end

local function endView()
	current = nil
	clearReplies()
	dialog.Visible = false
	UI.setOverlay("Dialogue", false)
	if UI.isGamepad() then UI.clearSelection() end
end

---------------------------------------------------------------------------------------------------------------------
-- Documents: a Vellum sheet in the hand face (the world's voice)
---------------------------------------------------------------------------------------------------------------------
local V = UI.Vellum
local docSheet = UI.new("Frame", {
	Name = "Document", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47),
	Size = UDim2.fromOffset(520, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = V.Surface,
	BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(docSheet, V.Rule)
UI.padding(docSheet, 26, 30)
UI.list(docSheet, S.m)
local docHead = UI.text("Eyebrow", "", { LayoutOrder = 1, TextColor3 = V.InkFaint, Parent = docSheet })
local docBody = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = docSheet })
UI.list(docBody, S.s)
local docFoot = UI.text("Signature", "", { LayoutOrder = 3, TextColor3 = V.InkSoft, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = docSheet })
local docClose = UI.button("Put it down", function() end, { LayoutOrder = 4, Size = UDim2.fromOffset(160, 34), Parent = docSheet }, "primary") -- wine fill: the ghost button's light ink cannot be read on Vellum
local docQueue = {}

local function closeDoc()
	docSheet.Visible = false
	UI.setOverlay("LoreDocument", false)
	if #docQueue > 0 then
		local d = table.remove(docQueue, 1)
		task.defer(function() _G.__loreShowDoc(d) end)
	end
end
docClose.Activated:Connect(closeDoc)

local function showDoc(d)
	if docSheet.Visible then
		table.insert(docQueue, d)
		return
	end
	docHead.Text = UI.styleText("Eyebrow", d.head)
	for _, c in ipairs(docBody:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	for i, para in ipairs(d.body or {}) do
		UI.text("Document", para, {
			LayoutOrder = i, TextColor3 = V.Ink, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0), TextYAlignment = Enum.TextYAlignment.Top, Parent = docBody,
		})
	end
	docFoot.Text = d.foot or ""
	docFoot.Visible = d.foot ~= nil
	docSheet.Visible = true
	UI.setOverlay("LoreDocument", true)
	if UI.isGamepad() then UI.select(docClose) end
end
_G.__loreShowDoc = showDoc

---------------------------------------------------------------------------------------------------------------------
-- Notices (the one toast service)
---------------------------------------------------------------------------------------------------------------------
local function notice(n)
	local k = n.kind
	if k == "questStarted" then
		UI.toast("Quest", "New quest: " .. n.title, n.objective, "hope", 6)
	elseif k == "stage" then
		UI.toast("Quest", n.title .. ": " .. n.heading, n.objective, nil, 6)
	elseif k == "questDone" then
		UI.toast("Quest", "Quest complete", n.title, "hope", 6)
	elseif k == "rep" then
		local sign = n.delta > 0 and "+" or ""
		local detail = n.tierChanged and ("You are now " .. n.tierName .. ".") or (sign .. n.delta .. " standing")
		UI.toast("Standing", n.name, detail, n.delta < 0 and "warn" or nil, 4)
	elseif k == "sworn" then
		UI.toast("Oath", "Oath sworn", n.name, "hope", 5)
	elseif k == "gold" then
		UI.toast("Purse", (n.amount > 0 and "+" or "") .. n.amount .. " gold", nil, nil, 3)
	elseif k == "packFull" then
		UI.toast("Pack", "Your pack is full", tostring(n.count) .. " left behind: make room and ask again.", "warn", 5)
	elseif k == "text" then
		UI.toast("Notice", n.text, nil, n.ok == false and "warn" or nil, 4)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Journal: quests and standing (docked panel)
---------------------------------------------------------------------------------------------------------------------
local journal = UI.panel({ Name = "Journal", Size = UDim2.fromOffset(Config.Journal.Width, Config.Journal.Height), Parent = menuRoot })
local jDock = UI.dock(journal, "right", Config.Journal.Width, Config.Journal.Height)
journal.Visible = false
UI.padding(journal, 18, 22)
UI.text("WindowTitle", "Journal", { Size = UDim2.new(1, -40, 0, 28), Parent = journal })
local jClose = UI.button("Close", function() end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(80, 28), Parent = journal })
local tabRow = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 30), Parent = journal })
UI.list(tabRow, S.s, Enum.FillDirection.Horizontal)
local pages = {}
local function page(name)
	local p = UI.new("ScrollingFrame", {
		Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 1, -80), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.Rule, Visible = false, Parent = journal,
	})
	UI.list(p, S.s)
	pages[name] = p
	return p
end
local questsPage, standingPage, feudsPage = page("Quests"), page("Standing"), page("Feuds")
local tabButtons = {}
local function showPage(name)
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, b in pairs(tabButtons) do
		b.BackgroundTransparency = n == name and 0 or 1
		b.Label.TextColor3 = n == name and C.OnWine or C.InkSoft
	end
end
for i, name in ipairs({ "Quests", "Standing", "Feuds" }) do
	local b = UI.button(name, function() showPage(name) end, { LayoutOrder = i, Size = UDim2.fromOffset(120, 28), Parent = tabRow })
	tabButtons[name] = b
end

local function clear(frame)
	for _, c in ipairs(frame:GetChildren()) do
		if not c:IsA("UIListLayout") then c:Destroy() end
	end
end

local function fillQuests(j)
	clear(questsPage)
	if #j.quests == 0 then
		UI.text("Lede", "Nothing yet. The road will find you.", { Parent = questsPage })
		return
	end
	local order = 0
	for pass = 1, 2 do -- open quests first, then the finished ones
		for _, q in ipairs(j.quests) do
			if (pass == 1) == (not q.done) then
				order += 1
				local card = UI.panel({ LayoutOrder = order, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = questsPage }, { raised = true })
				UI.padding(card, 12, 14)
				UI.list(card, 2)
				UI.text("Eyebrow", q.done and "Done" or "Open", { LayoutOrder = 1, Parent = card, TextColor3 = q.done and C.InkFaint or C.Gold })
				UI.text("CardTitle", q.title, { LayoutOrder = 2, Parent = card })
				if not q.done then
					UI.text("Prose", q.heading, { LayoutOrder = 3, Parent = card })
					UI.text("Small", q.objective, { LayoutOrder = 4, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
				end
				if #q.log > 0 then
					UI.text("Small", table.concat(q.log, "  ·  "), { LayoutOrder = 5, TextColor3 = C.InkFaint, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
				end
			end
		end
	end
end

local function fillStanding(j)
	clear(standingPage)
	local byBloc = {}
	for _, s in ipairs(j.standing) do
		byBloc[s.bloc] = byBloc[s.bloc] or {}
		table.insert(byBloc[s.bloc], s)
	end
	local order = 0
	for _, b in ipairs(j.blocs) do
		local rows = byBloc[b.id]
		if rows then
			order += 1
			UI.text("Eyebrow", b.name, { LayoutOrder = order, Parent = standingPage })
			for _, s in ipairs(rows) do
				order += 1
				local row = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -6, 0, 46), Parent = standingPage })
				UI.text("Prose", s.name, { Size = UDim2.new(1, -120, 0, 22), Parent = row })
				UI.text("Small", s.tierName .. (s.sworn and "  ·  sworn" or ""), { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -120, 0, 18), TextColor3 = s.sworn and C.Gold or C.InkSoft, Parent = row })
				local track = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, -120, 0, 3), Parent = row })
				UI.new("Frame", { BackgroundColor3 = s.tier >= 4 and C.Verdigris or (s.tier <= 2 and C.Alarm or C.InkSoft), BorderSizePixel = 0, Size = UDim2.fromScale(s.progress, 1), Parent = track })
				if s.canSwear and not s.sworn then
					UI.button("Swear", function() remote:FireServer("Swear", s.id) end, {
						AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = row,
					})
				end
			end
		end
	end
end

-- Feuds: faction PvP missions of the factions this character is sworn to (the server checks every mark)
local function fillFeuds(j)
	clear(feudsPage)
	local list = j.feuds or {}
	if #list == 0 then
		UI.text("Lede", "No feuds. Swear an oath to a faction (Standing) and its quarrels become yours.", { TextWrapped = true, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage })
		return
	end
	UI.text("Small", "A mark is a player sworn to a rival faction, brought down by you. Never on the Gilded Path, never an unsworn traveller.",
		{ LayoutOrder = 0, TextColor3 = C.InkFaint, TextWrapped = true, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage })
	for i, f in ipairs(list) do
		local card = UI.panel({ LayoutOrder = i, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage }, { raised = true })
		UI.padding(card, 12, 14)
		UI.list(card, 2)
		UI.text("Eyebrow", f.giver .. "  ·  against " .. f.against, { LayoutOrder = 1, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), TextColor3 = f.active and C.Gold or C.InkSoft, Parent = card })
		UI.text("CardTitle", f.title, { LayoutOrder = 2, Parent = card })
		UI.text("Small", f.brief, { LayoutOrder = 3, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), Parent = card })
		local status = f.active and string.format("Marks %d of %d", f.n, f.marks)
			or (f.waitMinutes > 0 and string.format("%d marks  ·  no work for %d minutes", f.marks, f.waitMinutes) or string.format("%d marks", f.marks))
		local foot = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 32), Parent = card })
		UI.text("HudValue", status, { Size = UDim2.new(1, -110, 1, 0), Parent = foot })
		if f.active then
			UI.button("Drop", function() remote:FireServer("DropFeud") end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = foot })
		elseif f.canTake then
			UI.button("Take", function() remote:FireServer("Feud", f.id) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = foot })
		end
	end
end

local journalOpen = false
local function setJournal(on)
	journalOpen = on
	UI.setOverlay("Journal", on)
	if on then
		menuGui.Enabled = true
		jDock.show()
	else
		jDock.hide()
		task.delay(UI.dur(UI.Motion.Panel), function()
			if not journalOpen then menuGui.Enabled = false end
		end)
	end
	if on and state then
		fillQuests(state.journal)
		fillStanding(state.journal)
		fillFeuds(state.journal)
		if not (pages.Quests.Visible or pages.Standing.Visible or pages.Feuds.Visible) then showPage("Quests") end
		if UI.isGamepad() then UI.select(tabButtons.Quests) end
	end
end
jClose.Activated:Connect(function() setJournal(false) end)
_G.LoreUI = { journal = setJournal }

-- touch (and gamepad pointer) entry: a small Journal button on the right edge
local jButton = UI.button("Journal", function() setJournal(not journalOpen) end, {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -UI.Size.HudMargin, 0.42, 0), Size = UDim2.fromOffset(96, 32),
	Visible = UI.isTouch(), Parent = hudRoot,
})
UI.InputModeChanged:Connect(function() jButton.Visible = UI.isTouch() end)

---------------------------------------------------------------------------------------------------------------------
-- Hiding what is not part of this player's story yet
---------------------------------------------------------------------------------------------------------------------
local wasOn = setmetatable({}, { __mode = "k" }) -- fires and lights that were on when they were hidden
local function setShown(inst, shown)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Smoke") then
			if not shown and d.Enabled then
				wasOn[d], d.Enabled = true, false
			elseif shown and wasOn[d] then
				wasOn[d], d.Enabled = nil, true
			end
		elseif d:IsA("BasePart") then
			d.LocalTransparencyModifier = shown and 0 or 1
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = shown
		elseif d:IsA("BillboardGui") then
			d.Enabled = shown
		elseif d:IsA("Decal") then
			-- decals have no Enabled; the face shell's decals follow the local modifier
			d.LocalTransparencyModifier = shown and 0 or 1
		end
	end
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = shown and 0 or 1
		for _, p in ipairs(inst:GetChildren()) do
			if p:IsA("ProximityPrompt") then p.Enabled = shown end
		end
	end
end

local function idOf(inst)
	return inst:GetAttribute("SpawnId") or inst:GetAttribute("ObjectId")
end

local function refreshHidden()
	for _, tag in ipairs({ "LoreNpc", "LoreObject" }) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			local id = idOf(inst)
			if id then setShown(inst, not hiddenSet[id] and not Life.inside(inst)) end
		end
	end
	for _, tag in ipairs(Config.Life.StoryTags) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do setShown(inst, not hiddenSet[tag]) end
	end
	Life.freed(hiddenSet[Config.Life.FreedTag] == true)
end

---------------------------------------------------------------------------------------------------------------------
-- Quest gates: the server says which of the map's gates (tag QuestGate, attribute GateId) this player may pass. The gate
-- swings open and stops blocking on this client only; for everybody else it stays shut.
---------------------------------------------------------------------------------------------------------------------
local openGates = {} -- [gate id] = true
local gateState = {} -- [instance] = { open, closed = CFrame, hinge = CFrame, angle = NumberValue, solid = { parts } }

local function gateParts(inst)
	local parts = {}
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if inst:IsA("BasePart") then table.insert(parts, inst) end
	return parts
end

local function gateRecord(inst)
	local g = gateState[inst]
	if g then return g end
	local cf, size
	if inst:IsA("Model") then cf, size = inst:GetBoundingBox() else cf, size = inst.CFrame, inst.Size end
	-- the hinge stands at one end of the gate's wider side
	local out = size.X >= size.Z and Vector3.new(-size.X / 2, 0, 0) or Vector3.new(0, 0, -size.Z / 2)
	g = { open = false, closed = inst:GetPivot(), hinge = cf * CFrame.new(out), angle = Instance.new("NumberValue"), solid = {} }
	g.angle.Changed:Connect(function(degrees)
		inst:PivotTo(g.hinge * CFrame.Angles(0, math.rad(degrees), 0) * g.hinge:Inverse() * g.closed)
	end)
	gateState[inst] = g
	return g
end

local function setGate(inst, open, atOnce)
	local g = gateRecord(inst)
	if g.open == open then return end
	g.open = open
	if open then
		for _, p in ipairs(gateParts(inst)) do
			if p.CanCollide then
				table.insert(g.solid, p)
				p.CanCollide = false
			end
		end
	else
		for _, p in ipairs(g.solid) do p.CanCollide = true end
		g.solid = {}
	end
	local degrees = open and Config.Gate.SwingDegrees or 0
	if atOnce then g.angle.Value = degrees else UI.tween(g.angle, Config.Gate.SwingSeconds, { Value = degrees }) end
end

local function refreshGates()
	for _, inst in ipairs(CollectionService:GetTagged("QuestGate")) do
		setGate(inst, openGates[inst:GetAttribute("GateId") or ""] == true)
	end
end
CollectionService:GetInstanceAddedSignal("QuestGate"):Connect(function(inst)
	if openGates[inst:GetAttribute("GateId") or ""] then
		task.defer(setGate, inst, true, true) -- it streamed in after it was unlocked
	end
end)
CollectionService:GetInstanceRemovedSignal("QuestGate"):Connect(function(inst)
	local g = gateState[inst]
	if g then
		-- shut it again first: the same instance can stream back in, and its closed pose is read then
		setGate(inst, false, true)
		inst:PivotTo(g.closed)
		g.angle:Destroy()
		gateState[inst] = nil
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Foes that walk in from afar (attribute WalksIn) come into sight gradually: their start can be seen from their goal.
---------------------------------------------------------------------------------------------------------------------
local function fadeIn(model)
	if not model:GetAttribute("WalksIn") then return end
	local shown = Instance.new("NumberValue")
	local parts = {}
	local function add(d)
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(parts, d)
			d.LocalTransparencyModifier = 1 - shown.Value
		end
	end
	for _, d in ipairs(model:GetDescendants()) do add(d) end
	local late = model.DescendantAdded:Connect(add) -- armour and hair can arrive after the body
	shown.Changed:Connect(function(v)
		for _, p in ipairs(parts) do p.LocalTransparencyModifier = 1 - v end
	end)
	UI.tween(shown, Config.WalkIn.FadeSeconds, { Value = 1 })
	task.delay(Config.WalkIn.FadeSeconds + 0.2, function()
		late:Disconnect()
		for _, p in ipairs(parts) do p.LocalTransparencyModifier = 0 end
		shown:Destroy()
	end)
end
CollectionService:GetInstanceAddedSignal("LoreFoe"):Connect(fadeIn)

---------------------------------------------------------------------------------------------------------------------
-- Nameplates and talk prompts (world labels; the engine culls them by MaxDistance)
---------------------------------------------------------------------------------------------------------------------
local function nameplate(model)
	local head = model:FindFirstChild("ElysiumHeadShell") or model:FindFirstChild("Head")
	if not head or model:FindFirstChild("LoreNameplate", true) then return end
	local bb = UI.new("BillboardGui", {
		Name = "LoreNameplate", Adornee = head, Size = UDim2.fromOffset(220, 40), StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0),
		MaxDistance = Config.Npc.NameplateRange, AlwaysOnTop = false, LightInfluence = 0, Parent = head,
	})
	local n = UI.text("CardTitle", model:GetAttribute("NpcName") or model.Name, { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Parent = bb })
	UI.worldLabel(n, "CardTitle")
	local r = model:GetAttribute("NpcRole")
	if r and r ~= "" then
		local rl = UI.text("Flag", r, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = bb })
		UI.worldLabel(rl, "Flag")
	end
	if hiddenSet[idOf(model) or ""] then bb.Enabled = false end
end

local function onNpc(model)
	if model:GetAttribute("Talks") then nameplate(model) end
	local id = idOf(model)
	if id and hiddenSet[id] or Life.inside(model) then setShown(model, false) end
end
-- somebody going indoors or coming out fades over a moment
Life.start(function(model, visible)
	if hiddenSet[idOf(model) or ""] then return end
	local shown = Instance.new("NumberValue")
	setShown(model, true)
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then table.insert(parts, d) end
	end
	shown.Value = visible and 0 or 1
	local function paint(v) for _, p in ipairs(parts) do p.LocalTransparencyModifier = 1 - v end end
	paint(shown.Value)
	shown.Changed:Connect(paint)
	UI.tween(shown, Config.WalkIn.FadeSeconds, { Value = visible and 1 or 0 })
	task.delay(Config.WalkIn.FadeSeconds + 0.1, function()
		shown:Destroy()
		if model.Parent then setShown(model, not Life.inside(model) and not hiddenSet[idOf(model) or ""]) end
	end)
end)
CollectionService:GetInstanceAddedSignal("LoreNpc"):Connect(function(m) task.defer(onNpc, m) end)
for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do task.defer(onNpc, m) end
CollectionService:GetInstanceAddedSignal("LoreObject"):Connect(function(o)
	local id = idOf(o)
	if id and hiddenSet[id] then task.defer(setShown, o, false) end
end)

for _, tag in ipairs(Config.Life.StoryTags) do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(o)
		if hiddenSet[tag] then task.defer(setShown, o, false) end
	end)
end

-- custom ProximityPrompt look: key cap + action · object, in the interface voice
local promptGuis = {}
ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or not prompt.Parent then return end
	local bb = UI.new("BillboardGui", {
		Name = "LorePrompt", Adornee = prompt.Parent, AlwaysOnTop = true, Size = UDim2.fromOffset(240, 34),
		StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0), LightInfluence = 0, Parent = player:WaitForChild("PlayerGui"),
	})
	local plate = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Parent = bb }, { plate = true })
	UI.padding(plate, 0, 8)
	UI.list(plate, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
	local key = inputType == Enum.ProximityPromptInputType.Gamepad and "X" or (inputType == Enum.ProximityPromptInputType.Touch and "Tap" or "E")
	UI.keycap(key, { LayoutOrder = 1, Parent = plate })
	UI.text("HudValue", prompt.ActionText .. "  ·  " .. prompt.ObjectText, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), Parent = plate })
	if inputType == Enum.ProximityPromptInputType.Touch then
		local tap = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), Parent = bb })
		bb.Active = true
		tap.Activated:Connect(function()
			prompt:InputHoldBegin()
			prompt:InputHoldEnd()
		end)
	end
	promptGuis[prompt] = bb
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	local bb = promptGuis[prompt]
	if bb then
		bb:Destroy()
		promptGuis[prompt] = nil
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Walk-past barks: the nearest talking-or-not NPC with a bark place says one line now and then (client only)
---------------------------------------------------------------------------------------------------------------------
local BC = Config.Barks
local spokenAt = {} -- [model] = os.clock()
local barkLines = {} -- [place] = { { text, time?, weather?, by?, never? } }: "Barks" payload, only lines this character may hear now
local usedLines = {} -- [text] = true (no repeats in a session; reset when a place runs out)
local lastBark = 0

local function timeOfDay()
	local ok, WorldTime = pcall(function() return require(ReplicatedStorage:FindFirstChild("WorldTime")) end)
	if not ok or not WorldTime then return nil end
	local h = WorldTime.clock()
	if h >= BC.DawnHours[1] and h < BC.DawnHours[2] then return "dawn" end
	if h >= BC.DuskHours[1] and h < BC.DuskHours[2] then return "dusk" end
	if h >= BC.NightFrom or h < BC.DawnHours[1] then return "night" end
	return "day"
end

local function weatherIs(word)
	local w = string.lower(tostring(ReplicatedStorage:GetAttribute("W_To") or ""))
	return string.find(w, word, 1, true) ~= nil
end

-- What this person may say: their own lines, and those that fit anybody of the place.
local function linesOf(place, id)
	local list = {}
	for _, b in ipairs(barkLines[place] or {}) do
		if (b.by == nil or table.find(b.by, id)) and not (b.never and table.find(b.never, id)) then table.insert(list, b) end
	end
	return list
end

local function pickLine(place, id)
	local list = linesOf(place, id)
	local tod = timeOfDay()
	local options = {}
	for _, b in ipairs(list) do
		local ok = not usedLines[b.text] and (b.time == nil or b.time == tod) and (b.weather == nil or weatherIs(b.weather))
		if ok then table.insert(options, b.text) end
	end
	if #options == 0 then
		for _, b in ipairs(list) do usedLines[b.text] = nil end -- they have run out: cycle again
		return nil
	end
	return options[math.random(1, #options)]
end

local function bubble(model, text)
	local head = model:FindFirstChild("ElysiumHeadShell") or model:FindFirstChild("Head")
	if not head then return end
	local bb = UI.new("BillboardGui", {
		Name = "LoreBark", Adornee = head, Size = UDim2.fromOffset(300, 30), StudsOffsetWorldSpace = Vector3.new(0, 3.3, 0),
		MaxDistance = BC.Range * 3, LightInfluence = 0, Parent = head,
	})
	local l = UI.text("Lede", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Parent = bb })
	UI.worldLabel(l, "Lede")
	l.TextTransparency = 1
	UI.tween(l, UI.Motion.Panel, { TextTransparency = 0 })
	task.delay(BC.ShowSeconds, function()
		if bb.Parent then
			UI.tween(l, UI.Motion.Panel, { TextTransparency = 1 })
			task.delay(UI.Motion.Panel, function() bb:Destroy() end)
		end
	end)
end

local function barkTick()
	if current or not state then return end
	local now = os.clock()
	if now - lastBark < BC.GlobalGap then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local best, bestD = nil, BC.Range
	for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do
		local place = m:GetAttribute("Barks")
		local pp = place and m.PrimaryPart or (place and m:FindFirstChild("HumanoidRootPart"))
		if pp and not hiddenSet[idOf(m) or ""] and not Life.inside(m) and now - (spokenAt[m] or -1e9) > BC.PerNpcGap then
			local d = (pp.Position - root.Position).Magnitude
			if d < bestD then best, bestD = m, d end
		end
	end
	if not best then return end
	local text = pickLine(best:GetAttribute("Barks"), idOf(best))
	if not text then -- a while of silence, and whoever is next to them gets a word in
		spokenAt[best] = now + BC.RunOutGap - BC.PerNpcGap
		return
	end
	usedLines[text] = true
	spokenAt[best] = now
	lastBark = now
	bubble(best, text)
	Life.greet(best)
end
CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m) spokenAt[m] = nil end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 1 / BC.CheckHz then
		acc = 0
		barkTick()
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Idles: the nearest NPCs breathe, shift their weight and look about (the same movement layer that players stand in;
-- CombatClient only poses fighters and players, so lore NPCs were statues). Pose is local to this client.
---------------------------------------------------------------------------------------------------------------------
local IC = Config.Idle
local okLoco, LOCO = pcall(function() return require(ReplicatedStorage:WaitForChild("Locomotion", 10)) end)
local okAnim, ANIM = pcall(function() return require(ReplicatedStorage:WaitForChild("WeaponAnims", 10)) end)
local idleOn = okLoco and okAnim and LOCO ~= nil and ANIM ~= nil
local idleRigs = {} -- [model] = { joints, loco, root, opts } for the posed set only
local idleRefresh = 0

local function stopIdle(m)
	local r = idleRigs[m]
	if not r then return end
	idleRigs[m] = nil
	for _, joint in pairs(r.joints) do
		if joint.Parent then joint.Transform = CFrame.identity end
	end
end

local function startIdle(m, root)
	local r = { joints = {}, loco = LOCO.new(), root = root, opts = { armed = "none" } }
	for key, j in pairs(ANIM.Joints) do
		local part = m:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then r.joints[key] = joint end
	end
	-- each NPC starts at its own point of the breathing and look cycles, so a crowd never moves in step
	r.loco.time = (#(m:GetAttribute("SpawnId") or m.Name) * 7.31 + root.Position.X * 0.37) % 60
	idleRigs[m] = r
end

local function refreshIdle()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local near = {}
	for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do
		local root = m:FindFirstChild("HumanoidRootPart")
		-- fighters (a Weapon attribute) belong to CombatClient
		if root and m.Parent and not hiddenSet[idOf(m) or ""] and not Life.inside(m) and m:GetAttribute("Weapon") == nil then
			local d = (root.Position - eye).Magnitude
			if d < (Life.low(m) and IC.LowRange or IC.Range) then table.insert(near, { m = m, root = root, d = d }) end
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	local keep = {}
	for i = 1, math.min(#near, IC.Max) do
		local e = near[i]
		keep[e.m] = true
		if not idleRigs[e.m] then startIdle(e.m, e.root) end
	end
	for m in pairs(idleRigs) do
		if not keep[m] then stopIdle(m) end
	end
end

if idleOn then
	CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m) idleRigs[m] = nil end)
	RunService.Heartbeat:Connect(function(dt)
		idleRefresh += dt
		if idleRefresh >= IC.RefreshSeconds then
			idleRefresh = 0
			refreshIdle()
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		for m, r in pairs(idleRigs) do
			if not r.root.Parent then
				idleRigs[m] = nil
				continue
			end
			local pose, drop = LOCO.update(r.loco, dt, Life.body(m) or r.root, true, r.opts)
			drop = Life.pose(m, pose, drop, dt, r.loco.phase)
			for key, joint in pairs(r.joints) do
				local a = pose[key]
				local cf = a and ANIM.toJoint(joint, a) or CFrame.identity
				if key == "R" and drop and drop ~= 0 then cf = ANIM.offset(joint, Vector3.new(0, -drop, 0)) * cf end
				joint.Transform = cf
			end
			if LOCO.skirt and not Life.loose(m) then LOCO.skirt(m, r.joints, dt) end
		end
	end)
else
	warn("LoreClient: Locomotion or WeaponAnims missing; NPCs stand without idles")
end

---------------------------------------------------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------------------------------------------------
local NUMBER_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
UserInputService.InputBegan:Connect(function(input, processed)
	if docSheet.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
		closeDoc()
		return
	end
	if current then
		local n = NUMBER_KEYS[input.KeyCode]
		if n then
			if current.continue then
				if n == 1 then choose(0) end
			elseif current.replies[n] then
				choose(n)
			end
			return
		end
		if current.continue and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			choose(0)
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			remote:FireServer("Close")
			return
		end
	end
	if UserInputService:GetFocusedTextBox() then return end
	-- the journal key is checked before `processed`: the default camera claims O (zoom out), which marks it processed
	if UI.keyIs(input, Config.Journal.Letter) or (Config.Journal.GamepadKey and input.KeyCode == Config.Journal.GamepadKey) then
		setJournal(not journalOpen)
		return
	end
	-- B closes the journal on a pad (it is opened from the pause menu: Menu, then Journal)
	if journalOpen and input.KeyCode == Enum.KeyCode.ButtonB then
		setJournal(false)
		return
	end
	if processed then return end
	if journalOpen and input.KeyCode == Enum.KeyCode.Escape then
		setJournal(false)
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Server messages
---------------------------------------------------------------------------------------------------------------------
remote.OnClientEvent:Connect(function(kind, data)
	if kind == "Show" then
		showView(data)
	elseif kind == "End" then
		endView()
	elseif kind == "Doc" then
		showDoc(data)
	elseif kind == "Notice" then
		notice(data)
	elseif kind == "Barks" then
		barkLines = data
	elseif kind == "State" then
		state = data
		hiddenSet = {}
		for _, id in ipairs(data.hidden or {}) do hiddenSet[id] = true end
		refreshHidden()
		openGates = {}
		for _, id in ipairs(data.gates or {}) do openGates[id] = true end
		refreshGates()
		if journalOpen then
			fillQuests(data.journal)
			fillStanding(data.journal)
			fillFeuds(data.journal)
		end
	end
end)
remote:FireServer("Hello")
