--!strict
-- Purpose: your group on the screen: who is in it and how they fare, a mark over each of them, invitations, the Group window (asking people in, leaving) and the warning of Behind You. The server decides everything.
-- Dependencies: GroupService (SkillRemote "group"; CardRemote "Group", "GroupAsk", "GroupSays"), GroupCards (CardRemote "Behind"), ProgressionConfig.Groups, ElysiumUI; MenuClient opens the window through _G.GroupUI.
-- Public API: _G.GroupUI.open(on).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local C = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("ProgressionConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, RIGHT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local CFG = {
	Row = 34, Wide = 210, Order = 7, -- the list at the edge of the screen: pixels at 1080p
	TouchTop = 232, TouchList = 1.4, -- on touch the bars stand in the upper left corner: below them
	MarkFar = 300, MarkHigh = 4.2, -- studs: how far the mark over a friend is seen, and how high it stands
	Window = { 440, 760 }, WindowOrder = 30, Line = 52,
	Warn = 2.5, -- seconds a warning stands
}

type Member = { id: number?, char: Model?, name: string, lead: boolean, going: boolean }
type State = { members: { Member }, share: number?, most: number }
type Row = { frame: any, name: any, fill: any, note: any, mark: any?, at: string, clean: { RBXScriptConnection } }
local state: State = { members = {}, most = C.Groups.Most }
local rows: { Row } = {}
local render: () -> ()

local function mine(m: Member): boolean return m.id == player.UserId end
local function charOf(m: Member): Model?
	if m.char then return m.char end
	local p = m.id and Players:GetPlayerByUserId(m.id)
	return p and p.Character or nil
end
local notice: any, noticed = nil, 0 -- a line in the window: notices would cover its corner
local function toast(words: string, bad: boolean?)
	if not (notice and notice.Visible) then return UI.toast("Group", words, nil, bad and "warn" or nil, 4) end
	noticed += 1
	local this = noticed
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(5, function() if noticed == this then notice.Text = "" end end)
end
-- asks the server; what it answers is the state as it stands now
local function ask(op: string, id: any?)
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("group", { op = op, id = id }) end)
		if not sent then return end
		if words then toast(words, not ok) end
		if now then
			state = now
			render()
		end
	end)
end

---------------------------------------------------------------------------
-- The others at the edge of the screen, and a mark over each of them
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("GroupHUD", CFG.Order)
local list = UI.new("Frame", { Name = "Friends", BackgroundTransparency = 1, Size = off(CFG.Wide, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = hudRoot })
UI.list(list, 4)
local listScale, cardScale, warnScale = UI.new("UIScale", { Parent = list }), UI.new("UIScale", {}), UI.new("UIScale", {})
-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end
local function place()
	local touch = UI.isTouch()
	local s = finger(hudRoot)
	listScale.Scale, cardScale.Scale, warnScale.Scale = math.min(s, CFG.TouchList), s, math.min(s, CFG.TouchList)
	list.AnchorPoint = V2(0, touch and 0 or 0.5)
	list.Position = touch and off(UI.Size.HudMargin, CFG.TouchTop) or U(0, UI.Size.HudMargin, 0.5, 0)
end

local function fare(row: Row, m: Member)
	local char = charOf(m)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local down = char and char:GetAttribute("CombatState") == "downed"
	local full = hum and math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1) or 0
	row.fill.Size = UDim2.fromScale(full, 1)
	row.note.Text = not hum and "Far away" or down and "Down" or hum.Health <= 0 and "Fallen" or m.going and "Leaving" or ""
	row.name.Size = U(1, row.note.Text == "" and -20 or -86, 0, 16)
	row.note.TextColor3 = (down or hum and hum.Health <= 0) and Col.WineOnSurface or Col.InkFaint
end
local function unwatch(row: Row)
	for _, c in ipairs(row.clean) do c:Disconnect() end
	table.clear(row.clean)
	if row.mark then
		row.mark:Destroy()
		row.mark = nil
	end
end
local function watch(row: Row, m: Member)
	unwatch(row)
	local char = charOf(m)
	local owner = m.id and Players:GetPlayerByUserId(m.id)
	if owner then table.insert(row.clean, owner.CharacterAdded:Connect(function() watch(row, m) end)) end
	if char then
		-- the body may still be streaming in, or go and come back
		table.insert(row.clean, char.ChildAdded:Connect(function(x) if x:IsA("Humanoid") or x.Name == "HumanoidRootPart" then watch(row, m) end end))
		table.insert(row.clean, char:GetAttributeChangedSignal("CombatState"):Connect(function() fare(row, m) end))
		local hum, root = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
		if hum then table.insert(row.clean, hum.HealthChanged:Connect(function() fare(row, m) end)) end
		if root then
			local gui = UI.new("BillboardGui", { Name = "Friend", Size = off(180, 20), StudsOffsetWorldSpace = Vector3.new(0, CFG.MarkHigh, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = CFG.MarkFar, Adornee = root, Parent = hudGui })
			UI.halo(UI.text("Small", m.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTRE, TextColor3 = Col.Tide, TextTruncate = CUT, Parent = gui }))
			row.mark = gui
		end
	end
	fare(row, m)
end
local function newRow(i: number): Row
	local f = UI.panel({ Name = "Friend", Size = U(1, 0, 0, CFG.Row), LayoutOrder = i, Parent = list }, { plate = true })
	local name = UI.text("Small", "", { Position = off(10, 5), Size = U(1, -80, 0, 16), TextColor3 = Col.Ink, TextTruncate = CUT, Parent = f })
	local note = UI.text("Small", "", { Position = U(1, -80, 0, 5), Size = off(70, 16), TextXAlignment = RIGHT, Parent = f })
	local back = UI.new("Frame", { Position = U(0, 10, 1, -9), Size = U(1, -20, 0, 4), BackgroundColor3 = Col.Panel2, BorderSizePixel = 0, Parent = f })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.Health, BorderSizePixel = 0, Parent = back })
	return { frame = f, name = name, note = note, fill = fill, at = "", clean = {} }
end
local function shown(): boolean return #state.members > 1 and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("GroupHUD") end
local function renderHud()
	local n = 0
	for _, m in ipairs(state.members) do
		if not mine(m) then
			n += 1
			local row = rows[n] or newRow(n)
			rows[n] = row
			row.frame.Visible = true
			row.name.Text = m.name
			local at = ("%s/%s"):format(tostring(m.id or m.char), m.name)
			if row.at ~= at then
				row.at = at
				watch(row, m)
			else
				fare(row, m)
			end
		end
	end
	for i = n + 1, #rows do
		if rows[i].at ~= "" then unwatch(rows[i]) end
		rows[i].at = ""
		rows[i].frame.Visible = false
	end
	list.Visible = shown()
end

---------------------------------------------------------------------------
-- An invitation
---------------------------------------------------------------------------
type Invite = { id: number, name: string, size: number }
local invites: { Invite } = {}
local KEYS = "GroupAnswer"
local card = UI.panel({ Name = "Invitation", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(320, 124), Visible = false, Parent = hudRoot }, { plate = true })
UI.padding(card, 14, 16)
cardScale.Parent = card
local cardTitle = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = CUT, Parent = card })
local cardNote = UI.text("Small", "", { Position = off(0, 23), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local keys = {}
local showCard: () -> ()
local function answer(yes: boolean)
	local i = table.remove(invites, 1)
	showCard()
	if i then ask(yes and "accept" or "decline", i.id) end
end
UI.button("Join", function() answer(true) end, { Position = off(0, 52), Size = off(138, 44), Parent = card }, "primary")
UI.button("Not now", function() answer(false) end, { Position = off(150, 52), Size = off(138, 44), Parent = card })
for i, letter in ipairs({ "Y", "N" }) do keys[i] = UI.keycap(letter, { AnchorPoint = V2(1, 0), Position = off(i == 1 and 138 or 288, 44), ZIndex = 3, Parent = card }) end
local bound = false
function showCard()
	local i = invites[1]
	card.Visible = i ~= nil
	if i then
		cardTitle.Text = i.name .. " asks you along"
		cardNote.Text = i.size > 1 and ("Their group has %d people."):format(i.size) or "The two of you would be a group."
		if UI.isGamepad() then cardNote.Text = "Answer in the menu, under Group." end
		for _, k in ipairs(keys) do k.Visible = not (UI.isTouch() or UI.isGamepad()) end
	end
	-- the two keys belong to the card while it stands
	if i and not bound then
		bound = true
		ContextActionService:BindActionAtPriority(KEYS, function(_, press: Enum.UserInputState, input: InputObject)
			if UI.anyOverlay("GroupHUD") then return Enum.ContextActionResult.Pass end
			if press == Enum.UserInputState.Begin then answer(input.KeyCode == Enum.KeyCode.Y) end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Y, Enum.KeyCode.N)
	elseif not i and bound then
		bound = false
		ContextActionService:UnbindAction(KEYS)
	end
end
local function invited(d: any)
	for _, i in ipairs(invites) do if i.id == d.id then return end end
	local one: Invite = { id = d.id, name = d.name, size = d.size or 1 }
	table.insert(invites, one)
	showCard()
	render()
	task.delay(d.time or C.Groups.Invite.time, function()
		local at = table.find(invites, one)
		if not at then return end
		table.remove(invites, at)
		showCard()
		render()
	end)
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumGroup", CFG.WindowOrder)
gui.Enabled = false
local window = UI.panel({ Name = "Group", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
UI.text("WindowTitle", "Group", { Size = U(1, -100, 0, 28), Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local function fit()
	local s = finger(root)
	local cam = workspace.CurrentCamera
	local own = root:FindFirstChildOfClass("UIScale")
	local high = (cam and cam.ViewportSize.Y or 1080) / (own and own.Scale or 1) / s
	windowScale.Scale = s
	window.Size = off(CFG.Window[1], math.min(CFG.Window[2], high - 2 * UI.Size.HudMargin / s))
end
notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Visible = false, Parent = window })
local open = false
local setOpen: (boolean) -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 54), Size = U(1, 0, 1, -54), CanvasSize = U(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Rule, Parent = window,
})
UI.list(page, 6)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = page }) -- room for the edges

local order = 0
local function nextO(): number order += 1 return order end
local function prose(kind: string, words: string) UI.text(kind, words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
-- one line: a name, a word under it, and what you can do about it
local function line(name: string, note: string?, button: string?, act: (() -> ())?, primary: boolean?): any
	local f = UI.panel({ Size = U(1, -8, 0, CFG.Line), LayoutOrder = nextO(), Parent = page }, { raised = true })
	local wide = button and -140 or -24
	UI.text("CardTitle", name, { Position = off(12, note and 7 or 16), Size = U(1, wide, 0, 20), TextTruncate = CUT, Parent = f })
	if note then UI.text("Small", note, { Position = off(12, 28), Size = U(1, wide, 0, 16), TextTruncate = CUT, Parent = f }) end
	if button and act then UI.button(button, act, { AnchorPoint = V2(1, 0.5), Position = U(1, -4, 0.5, 0), Size = off(116, 44), Parent = f }, primary and "primary" or nil) end
	return f
end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function percent(n: number): string
	local p = n * 100
	return (p % 1 == 0 and "%d%%" or "%.1f%%"):format(p)
end

local function others(): { Player }
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near, out = {}, {}
	local inGroup = {}
	for _, m in ipairs(state.members) do if m.id then inGroup[m.id] = true end end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and not inGroup[p.UserId] and p:GetAttribute("CharacterName") then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			near[p] = root ~= nil and r ~= nil and (r.Position - root.Position).Magnitude <= C.Groups.Near
			table.insert(out, p)
		end
	end
	table.sort(out, function(a, b)
		if near[a] ~= near[b] then return near[a] end
		return tostring(a:GetAttribute("CharacterName")):lower() < tostring(b:GetAttribute("CharacterName")):lower()
	end)
	return out
end

local function renderWindow()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local n, lead = #state.members, false
	for _, i in ipairs(invites) do
		line(i.name .. " asks you along", nil, "Join", function()
			table.remove(invites, table.find(invites, i) or 1)
			showCard()
			ask("accept", i.id)
		end, true)
	end
	if n > 1 then
		local going = false
		heading(("%d of %d"):format(n, state.most))
		for at, m in ipairs(state.members) do
			if mine(m) then lead, going = m.lead, m.going end
		end
		for at, m in ipairs(state.members) do
			local note = m.going and "Goes once this fight is over" or m.lead and "Leads the group" or nil
			line(mine(m) and m.name .. " (you)" or m.name, note, lead and not mine(m) and not m.going and "Remove" or nil, function() ask("remove", m.id or tostring(at)) end)
		end
		prose("Small", (state.share or 1) < 1 and ("Blows between you do %s of their damage. The bigger the group, the more they do: everything in a group of %d."):format(percent(state.share or 1), state.most)
			or "In a group this big, blows between you do all of their damage.")
		UI.button(going and "Stay after all" or "Leave the group", function() ask(going and "stay" or "leave") end, { Size = off(190, 44), LayoutOrder = nextO(), Parent = page })
	else
		prose("Lede", ("Up to %d people can travel and fight as one group. Blows between you do less, and some perk cards work only with friends beside you."):format(state.most))
	end
	if n <= 1 or lead and n < state.most then
		heading("Ask somebody along")
		local found = others()
		for _, p in ipairs(found) do line(tostring(p:GetAttribute("CharacterName")), nil, "Ask", function() ask("ask", p.UserId) end) end
		if #found == 0 then prose("Small", "Nobody else is awake in this world.") end
	elseif n > 1 and not lead then
		prose("Small", "Only the one who leads can ask people along.")
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Group")) then return end
	open = on
	notice.Visible, notice.Text = on, ""
	UI.setOverlay("Group", on)
	if on then
		gui.Enabled = true
		fit()
		renderWindow()
		dock.show()
		ask("state")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
_G.GroupUI = { open = function(on: any) setOpen(on ~= false) end }
-- people come and go while the window stands
Players.PlayerAdded:Connect(function(p)
	p:GetAttributeChangedSignal("CharacterName"):Connect(renderWindow)
end)
Players.PlayerRemoving:Connect(function() task.defer(renderWindow) end)
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)

---------------------------------------------------------------------------
-- Behind You
---------------------------------------------------------------------------
local warning = UI.text("CardTitle", "", { Name = "Warning", AnchorPoint = V2(0.5, 1), Position = U(0.5, 0, 0.68, 0), Size = off(420, 26), TextXAlignment = CENTRE, TextColor3 = Col.WineOnSurface, Visible = false, Parent = hudRoot })
UI.halo(warning)
warnScale.Parent = warning
local warned = 0
local function behind(d: any)
	local name = nil
	for _, m in ipairs(state.members) do if d.char and charOf(m) == d.char then name = m.name end end
	if d.char and not name then return end
	warned += 1
	local this = warned
	warning.Text = name and "Somebody is behind " .. name or "Somebody is behind you"
	warning.Visible = true
	local tone = C.Perks.Sight
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = tone.tone, tone.volume, tone.speed, hudGui
	s:Play()
	task.delay(CFG.Warn, function()
		s:Destroy()
		if warned == this then warning.Visible = false end
	end)
end

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
function render()
	place()
	renderHud()
	renderWindow()
end
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if type(d) ~= "table" then return end
	if kind == "Group" then
		state = d
		render()
	elseif kind == "GroupAsk" then
		invited(d)
	elseif kind == "GroupSays" then
		toast(d.text)
	elseif kind == "Behind" then
		behind(d)
	end
end)
UI.InputModeChanged:Connect(function()
	place()
	showCard()
end)
UI.OverlayChanged:Connect(function() list.Visible = shown() end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if player:GetAttribute("CharacterName") == nil then
		table.clear(invites)
		showCard()
		setOpen(false)
	end
	renderHud()
end)
render()
ask("state")
